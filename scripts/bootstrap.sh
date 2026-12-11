#!/usr/bin/env bash
set -euo pipefail

# Post-install bootstrap script for Arch Linux.
# Installs packages, links dotfiles, enables systemd services, and optionally
# applies tracked /etc configs.
#
# Usage:
#   ./scripts/bootstrap.sh --all
#   ./scripts/bootstrap.sh --packages --dotfiles --services
#   ./scripts/bootstrap.sh --system --dry-run

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

DO_PACKAGES=0
DO_DOTFILES=0
DO_SERVICES=0
DO_SYSTEM=0
DRY_RUN=0

usage() {
    cat <<'EOF'
Usage: bootstrap.sh [OPTIONS]

Reproduce this Arch Linux environment on a fresh base install.

Steps (choose one or more, or --all):
  --all         Run packages, dotfiles, services, and system config steps
  --packages    Install official packages (packages/pacman.txt) and AUR packages (packages/aur.txt)
  --dotfiles    Symlink dotfiles/ into $HOME (uses GNU Stow if installed, else direct symlinks)
  --services    Enable system and user units from packages/services-*.txt
  --system      Copy tracked system/etc/ files to /etc and rebuild locale/initramfs/grub as needed

Modifiers:
  --dry-run     Print actions without making changes
  -h, --help    Show this help message
EOF
}

if [[ $# -eq 0 ]]; then
    usage
    exit 0
fi

while [[ $# -gt 0 ]]; do
    case "$1" in
        --all)
            DO_PACKAGES=1
            DO_DOTFILES=1
            DO_SERVICES=1
            DO_SYSTEM=1
            shift
            ;;
        --packages) DO_PACKAGES=1; shift ;;
        --dotfiles) DO_DOTFILES=1; shift ;;
        --services) DO_SERVICES=1; shift ;;
        --system)   DO_SYSTEM=1; shift ;;
        --dry-run)  DRY_RUN=1; shift ;;
        -h|--help)  usage; exit 0 ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

run() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run]'
        printf ' %q' "$@"
        printf '\n'
    else
        "$@"
    fi
}

require_arch() {
    if [[ "$DRY_RUN" -eq 0 && ! -f /etc/arch-release ]]; then
        echo "Error: bootstrap.sh must be run on Arch Linux (use --dry-run to preview elsewhere)." >&2
        exit 1
    fi
}

install_packages() {
    echo "==> Installing official pacman packages"
    local pkg_file="${REPO_ROOT}/packages/pacman.txt"
    if [[ -s "$pkg_file" ]]; then
        mapfile -t pkgs < <(grep -Ev '^\s*(#|$)' "$pkg_file")
        if [[ ${#pkgs[@]} -gt 0 ]]; then
            run sudo pacman -Syu --needed "${pkgs[@]}"
        fi
    else
        echo "  No official packages listed in packages/pacman.txt"
    fi

    local aur_file="${REPO_ROOT}/packages/aur.txt"
    if [[ -s "$aur_file" ]]; then
        mapfile -t aur_pkgs < <(grep -Ev '^\s*(#|$)' "$aur_file")
        if [[ ${#aur_pkgs[@]} -gt 0 ]]; then
            echo "==> Installing AUR packages"
            if command -v paru >/dev/null 2>&1; then
                run paru -S --needed "${aur_pkgs[@]}"
            elif command -v yay >/dev/null 2>&1; then
                run yay -S --needed "${aur_pkgs[@]}"
            else
                echo "  Warning: AUR packages listed, but neither paru nor yay is installed." >&2
                echo "  Install an AUR helper first, then re-run --packages." >&2
            fi
        fi
    fi
}

link_dotfiles() {
    echo "==> Linking dotfiles into ${HOME}"
    local dotfiles_dir="${REPO_ROOT}/dotfiles"
    if [[ ! -d "$dotfiles_dir" ]]; then
        echo "  No dotfiles/ directory found"
        return
    fi

    if command -v stow >/dev/null 2>&1; then
        local pkg
        for pkg in "${dotfiles_dir}"/*/; do
            [[ -d "$pkg" ]] || continue
            pkg="$(basename -- "$pkg")"
            echo "  stow: ${pkg}"
            run stow --dir="$dotfiles_dir" --target="$HOME" --restow "$pkg"
        done
        return
    fi

    echo "  GNU Stow not found; creating symlinks directly (existing files backed up with .bak)"
    local pkg_dir src rel dst
    for pkg_dir in "${dotfiles_dir}"/*/; do
        [[ -d "$pkg_dir" ]] || continue
        while IFS= read -r -d '' src; do
            rel="${src#"${pkg_dir}"}"
            dst="${HOME}/${rel}"
            run mkdir -p "$(dirname -- "$dst")"
            if [[ -e "$dst" && ! -L "$dst" ]]; then
                run mv "$dst" "${dst}.bak"
            fi
            run ln -sfn "$src" "$dst"
            echo "  linked: ~/${rel}"
        done < <(find "$pkg_dir" -type f -print0)
    done
}

enable_services() {
    echo "==> Enabling system systemd units"
    local sys_file="${REPO_ROOT}/packages/services-system.txt"
    if [[ -s "$sys_file" ]]; then
        while IFS= read -r unit; do
            [[ -z "$unit" || "$unit" == \#* ]] && continue
            # Skip template units (e.g. getty@.service) and static targets
            if [[ "$unit" == *@.* || "$unit" == *.target ]]; then
                echo "  [skip] ${unit}"
                continue
            fi
            run sudo systemctl enable "$unit"
        done < "$sys_file"
    fi

    echo "==> Enabling user systemd units"
    local user_file="${REPO_ROOT}/packages/services-user.txt"
    if [[ -s "$user_file" ]]; then
        while IFS= read -r unit; do
            [[ -z "$unit" || "$unit" == \#* ]] && continue
            if [[ "$unit" == *@.* || "$unit" == *.target ]]; then
                echo "  [skip] ${unit}"
                continue
            fi
            run systemctl --user enable "$unit"
        done < "$user_file"
    fi
}

apply_system_configs() {
    echo "==> Applying tracked /etc configs"
    local etc_dir="${REPO_ROOT}/system/etc"
    if [[ ! -d "$etc_dir" ]]; then
        echo "  No system/etc directory found"
        return
    fi

    local rebuild_locale=0
    local rebuild_initramfs=0
    local rebuild_grub=0

    while IFS= read -r -d '' src; do
        local rel="${src#"${etc_dir}/"}"
        # Never overwrite /etc/fstab automatically; fstab.example is reference only
        if [[ "$rel" == "fstab.example" || "$rel" == "fstab" ]]; then
            echo "  [skip] /etc/${rel} (machine-specific; review manually)"
            continue
        fi
        local dst="/etc/${rel}"
        if [[ -f "$dst" ]] && cmp -s "$src" "$dst"; then
            echo "  [unchanged] ${dst}"
            continue
        fi
        run sudo install -Dm644 "$src" "$dst"
        echo "  [installed] ${dst}"

        case "$rel" in
            locale.gen)      rebuild_locale=1 ;;
            mkinitcpio.conf) rebuild_initramfs=1 ;;
            default/grub)    rebuild_grub=1 ;;
        esac
    done < <(find "$etc_dir" -type f -print0)

    if [[ "$rebuild_locale" -eq 1 ]]; then
        echo "==> Regenerating locales"
        run sudo locale-gen
    fi
    if [[ "$rebuild_initramfs" -eq 1 ]]; then
        echo "==> Rebuilding initramfs"
        run sudo mkinitcpio -P
    fi
    if [[ "$rebuild_grub" -eq 1 ]]; then
        echo "==> Regenerating GRUB config"
        run sudo grub-mkconfig -o /boot/grub/grub.cfg
    fi
}

require_arch

[[ "$DO_PACKAGES" -eq 1 ]] && install_packages
[[ "$DO_SYSTEM" -eq 1 ]]   && apply_system_configs
[[ "$DO_SERVICES" -eq 1 ]] && enable_services
[[ "$DO_DOTFILES" -eq 1 ]] && link_dotfiles

echo ""
echo "Bootstrap finished."
