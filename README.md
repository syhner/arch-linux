# arch-linux

Personal Arch Linux dotfiles, explicit package list, and manual Arch Wiki install notes.

Untouched Arch defaults (`/etc/pacman.conf`, `/etc/mkinitcpio.conf`, `/etc/default/grub`, `/etc/skel/.bashrc`, etc.) are intentionally not tracked — configs are added only when customized.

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

For hardware specs, disk layout, and manual install steps, see [`docs/install-notes.md`](docs/install-notes.md).

## Repository Layout

```text
.
├── docs/
│   └── install-notes.md          # Hardware profile, disk layout, and manual install runbook
├── dotfiles/                     # GNU Stow-compatible user configs
│   └── hypr/                     # ~/.config/hypr/hyprland.lua
├── packages/
│   └── pacman.txt                # Explicit official packages (pacman -Qqen)
└── scripts/
    └── sync.sh                   # Pull tracked dotfiles & package list (local or via SSH)
```

## Usage

### Sync from your Arch machine

On Arch:

```bash
./scripts/sync.sh
```

Or remotely over SSH (e.g. from macOS):

```bash
./scripts/sync.sh --host arch
```

### Restore on a fresh Arch base install

1. Install packages:
   ```bash
   sudo pacman -Syu --needed - < packages/pacman.txt
   ```
2. Enable services:
   ```bash
   sudo systemctl enable NetworkManager sddm sshd
   systemctl --user enable hyprpolkitagent
   ```
3. Link dotfiles (using GNU Stow, or copy/symlink manually):
   ```bash
   stow --dir=dotfiles --target="$HOME" hypr
   ```
