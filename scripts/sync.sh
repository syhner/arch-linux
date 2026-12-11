#!/usr/bin/env bash
set -euo pipefail

# Sync tracked dotfiles and explicit pacman package list into this repo.
#
# Usage:
#   ./scripts/sync.sh                 # Run locally on Arch Linux
#   ./scripts/sync.sh --host arch     # Pull remotely over SSH

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
REMOTE_HOST=""

if [[ "${1:-}" == "--host" ]]; then
    [[ $# -eq 2 ]] || { echo "Usage: $0 [--host <ssh-host>]" >&2; exit 1; }
    REMOTE_HOST="$2"
elif [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    echo "Usage: $0 [--host <ssh-host>]"
    exit 0
elif [[ $# -gt 0 ]]; then
    echo "Usage: $0 [--host <ssh-host>]" >&2
    exit 1
fi

SSH_CONTROL_PATH=""
SSH_OPTS=()

cleanup() {
    if [[ -n "$SSH_CONTROL_PATH" && -S "$SSH_CONTROL_PATH" ]]; then
        ssh -S "$SSH_CONTROL_PATH" -O exit "$REMOTE_HOST" >/dev/null 2>&1 || true
    fi
    rm -f "$SSH_CONTROL_PATH" 2>/dev/null || true
}
trap cleanup EXIT

run_cmd() {
    if [[ -n "$REMOTE_HOST" ]]; then
        ssh "${SSH_OPTS[@]}" "$REMOTE_HOST" "$1"
    else
        bash -c "$1"
    fi
}

fetch() {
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
        printf '  [skip] %s\n' "$2"
    fi
}

if [[ -n "$REMOTE_HOST" ]]; then
    echo "Syncing from ${REMOTE_HOST}..."
    SSH_CONTROL_PATH="$(mktemp -u "${TMPDIR:-/tmp}/arch-sync-ssh.XXXXXX")"
    SSH_OPTS=(-o "ControlMaster=auto" -o "ControlPath=${SSH_CONTROL_PATH}" -o "ControlPersist=60")
    ssh "${SSH_OPTS[@]}" -MNf "$REMOTE_HOST"
elif [[ ! -f /etc/arch-release ]]; then
    echo "Error: Not on Arch Linux. Use --host <ssh-host> to pull remotely." >&2
    exit 1
fi

# Add files here as you customize them (leave untouched Arch defaults out of git)
FILES=(
    "\$HOME/.config/hypr/hyprland.lua:dotfiles/hypr/.config/hypr/hyprland.lua"
)

for entry in "${FILES[@]}"; do
    src="${entry%%:*}"
    dst="${entry#*:}"
    fetch "test -f ${src} && cat ${src}" "$dst"
done

fetch "pacman -Qqen | sort" "packages/pacman.txt"

echo "Done. Review with: git -C \"${REPO_ROOT}\" diff"
