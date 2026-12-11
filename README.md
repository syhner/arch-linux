# arch-linux

Personal Arch Linux system configs, package manifests, dotfiles, and sync/bootstrap scripts from a manual Arch Wiki installation.

## Stack Overview

| Layer | Choice |
| --- | --- |
| Distro / Kernel | Arch Linux (`linux` + `linux-firmware`) |
| Bootloader | GRUB (UEFI, `/boot`) |
| Filesystem | ext4 `/` + 1 GiB FAT32 `/boot` + 4 GiB swap |
| Display Manager | SDDM |
| Desktop / WM | Hyprland (Lua config) + KDE Plasma |
| Wayland Ecosystem | `waybar`, `mako`, `hyprpaper`, `hypridle`, `hyprlock`, `hyprlauncher`, `hyprpolkitagent`, `cliphist` |
| Terminals | `kitty`, `ghostty`, `konsole` |
| Networking / Audio | NetworkManager / PipeWire + WirePlumber |
| Locale / Timezone | `en_GB.UTF-8` / `Europe/London` |

For hardware specs, partition layout, and the manual install steps, see [`docs/install-notes.md`](docs/install-notes.md).

## Repository Layout

```text
.
├── docs/
│   └── install-notes.md          # Hardware profile, disk layout, and manual install runbook
├── dotfiles/                     # GNU Stow-compatible user configs
│   ├── bash/                     # ~/.bashrc, ~/.bash_profile
│   └── hypr/                     # ~/.config/hypr/hyprland.lua
├── packages/
│   ├── pacman.txt                # Explicit official packages (pacman -Qqen)
│   ├── aur.txt                   # Foreign / AUR packages (pacman -Qqem)
│   ├── services-system.txt       # Enabled system systemd units
│   └── services-user.txt         # Enabled user systemd units
├── scripts/
│   ├── bootstrap.sh              # Reproducible post-install setup on a fresh Arch base
│   └── sync.sh                   # Pull live configs/packages locally or over SSH
└── system/
    └── etc/                      # Tracked /etc configs (+ reference fstab.example)
```

## Usage

### 1. Sync changes from your live Arch machine

Run directly on the Arch machine:

```bash
./scripts/sync.sh
```

Or pull remotely over SSH (e.g., from macOS with `Host arch` in `~/.ssh/config`):

```bash
./scripts/sync.sh --host arch
```

Then review and commit:

```bash
git status
git diff
```

### 2. Bootstrap a fresh Arch base install

After completing the base install (`pacstrap`, bootloader, user creation), clone this repo and run:

```bash
# Preview everything first
./scripts/bootstrap.sh --all --dry-run

# Apply everything (or pick individual flags: --packages, --system, --services, --dotfiles)
./scripts/bootstrap.sh --all
```

> `bootstrap.sh --dotfiles` uses **GNU Stow** if installed, and otherwise creates symlinks directly (backing up any existing non-symlink files as `*.bak`).

## Security & Exclusions

`scripts/sync.sh` uses an explicit allowlist of config paths so machine-specific or sensitive files are never pulled into Git:
- No `/etc/shadow`, `/etc/gshadow`, `/etc/sudoers`, or `/etc/machine-id`
- No SSH/GPG private keys, Wi-Fi credentials, or shell history
- `/etc/fstab` is stored only as a reference (`system/etc/fstab.example`) and skipped by `bootstrap.sh`
