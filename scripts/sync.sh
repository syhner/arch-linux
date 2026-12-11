#!/usr/bin/env bash
set -euo pipefail

# Sync tracked Arch Linux configs, dotfiles, package lists, and enabled services
# into this repository.
#
# Usage:
#   ./scripts/sync.sh                 # Run locally on the Arch Linux machine
#   ./scripts/sync.sh --host arch     # Pull remotely over SSH (e.g. from macOS)

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
REMOTE_HOST=""

usage() {
    cat <<'EOF'
Usage: sync.sh [--host <ssh-host>]

Pulls allowlisted /etc configs, tracked dotfiles, pacman/AUR package lists,
and enabled systemd units into this repository.

Options:
  --host <ssh-host>   Pull from a remote Arch host via SSH (e.g. --host arch)
  -h, --help          Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --host)
            [[ $# -ge 2 ]] || { echo "Error: --host requires an argument" >&2; exit 1; }
            REMOTE_HOST="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

SSH_CONTROL_PATH=""
SSH_OPTS=()

cleanup() {
    if [[ -n "$SSH_CONTROL_PATH" && -S "$SSH_CONTROL_PATH" ]]; then
        ssh -S "$SSH_CONTROL_PATH" -O exit "$REMOTE_HOST" >/dev/null 2>&1 || true
    fi
    if [[ -n "$SSH_CONTROL_PATH" ]]; then
        rm -f "$SSH_CONTROL_PATH"
    fi
}
trap cleanup EXIT

init_ssh() {
    SSH_CONTROL_PATH="$(mktemp -u "${TMPDIR:-/tmp}/arch-sync-ssh.XXXXXX")"
    SSH_OPTS=(-o "ControlMaster=auto" -o "ControlPath=${SSH_CONTROL_PATH}" -o "ControlPersist=60")
    # Open the multiplexed master connection once (single password prompt if no SSH key)
    ssh "${SSH_OPTS[@]}" -MNf "$REMOTE_HOST"
}

run_cmd() {
    if [[ -n "$REMOTE_HOST" ]]; then
        ssh "${SSH_OPTS[@]}" "$REMOTE_HOST" "$1"
    else
        bash -c "$1"
    fi
}

# Fetch a single file (returns 1 if missing on source without aborting)
fetch_file() {
    local src="$1"
    local dst="${REPO_ROOT}/${2}"
    local tmp
    tmp="$(mktemp)"

    if run_cmd "test -f ${src} && cat ${src}" > "$tmp"; then
        mkdir -p "$(dirname -- "$dst")"
        mv "$tmp" "$dst"
        printf '  [ok] %s\n' "$2"
    else
        rm -f "$tmp"
        printf '  [skip] %s (not found at %s)\n' "$2" "$src"
    fi
}

# Fetch command output to a repo file
fetch_cmd() {
    local cmd="$1"
    local dst="${REPO_ROOT}/${2}"
    local tmp
    tmp="$(mktemp)"

    if run_cmd "$cmd" > "$tmp"; then
        mkdir -p "$(dirname -- "$dst")"
        mv "$tmp" "$dst"
        printf '  [ok] %s\n' "$2"
    else
        rm -f "$tmp"
        printf '  [warn] failed to generate %s\n' "$2" >&2
    fi
}

if [[ -n "$REMOTE_HOST" ]]; then
    echo "Syncing from remote host: ${REMOTE_HOST}"
    init_ssh
else
    if [[ ! -f /etc/arch-release ]]; then
        echo "Error: Not running on Arch Linux. Use --host <ssh-host> to pull remotely." >&2
        exit 1
    fi
    echo "Syncing from local Arch Linux host..."
fi

echo "==> System configs (allowlisted /etc files)"
# Explicitly allowlisted to avoid ever copying secrets (/etc/shadow, keys, Wi-Fi creds, etc.)
ETC_FILES=(
    "/etc/mkinitcpio.conf:system/etc/mkinitcpio.conf"
    "/etc/default/grub:system/etc/default/grub"
    "/etc/pacman.conf:system/etc/pacman.conf"
    "/etc/locale.conf:system/etc/locale.conf"
    "/etc/locale.gen:system/etc/locale.gen"
    "/etc/vconsole.conf:system/etc/vconsole.conf"
    "/etc/hostname:system/etc/hostname"
    "/etc/hosts:system/etc/hosts"
    "/etc/fstab:system/etc/fstab.example"
)

for entry in "${ETC_FILES[@]}"; do
    src="${entry%%:*}"
    dst="${entry#*:}"
    fetch_file "$src" "$dst"
done

echo "==> Dotfiles"
DOTFILES=(
    "\$HOME/.config/hypr/hyprland.lua:dotfiles/hypr/.config/hypr/hyprland.lua"
    "\$HOME/.bashrc:dotfiles/bash/.bashrc"
    "\$HOME/.bash_profile:dotfiles/bash/.bash_profile"
)

for entry in "${DOTFILES[@]}"; do
    src="${entry%%:*}"
    dst="${entry#*:}"
    fetch_file "$src" "$dst"
done

echo "==> Package lists & enabled systemd units"
fetch_cmd "pacman -Qqen | sort" "packages/pacman.txt"
fetch_cmd "pacman -Qqem | sort || true" "packages/aur.txt"
fetch_cmd "systemctl list-unit-files --state=enabled --no-pager --no-legend | awk '{print \$1}' | sort" "packages/services-system.txt"
fetch_cmd "systemctl --user list-unit-files --state=enabled --no-pager --no-legend | awk '{print \$1}' | sort" "packages/services-user.txt"

echo ""
echo "Sync complete. Review changes with: git -C \"${REPO_ROOT}\" diff"
