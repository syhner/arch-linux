# arch-linux

Personal Arch Linux dotfiles, declarative package management, and manual Arch Wiki install notes.

Untouched Arch defaults (`/etc/pacman.conf`, `/etc/mkinitcpio.conf`, `/etc/default/grub`, `/etc/skel/.bashrc`, etc.) are intentionally not tracked — configs are added only when customized.

## Stack Overview

| Layer | Choice |
| --- | --- |
| Distro / Kernel | Arch Linux (`linux` + `linux-firmware`) |
| AUR Helper | `paru` (`paru-bin`) |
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
├── install                       # Symlink home/ into ~ using GNU Stow
├── home/                         # Files symlinked directly into ~
│   └── .config/hypr/
│       ├── hyprland.lua          # Loads /usr/share/hypr/hyprland.lua + custom.lua
│       └── custom.lua            # Custom Hyprland overrides & autostart
├── packages/
│   ├── group/
│   │   ├── base                  # Shared core & CLI packages
│   │   ├── desktop               # Shared GUI / Hyprland / Plasma packages
│   │   └── arch/                 # Per-host groups (symlinks to base/desktop + host)
│   ├── install                   # Bootstrap paru-bin if needed, install & mark packages for $(uname -n) explicit
│   ├── analyze                   # Audit installed packages vs host groups (add / demote / skip)
│   └── clean                     # Remove orphaned packages
└── docs/
    └── install-notes.md          # Hardware profile, disk layout, and manual install runbook
```

## Usage

### 1. Install packages & link dotfiles

Clone this repo on your Arch machine, then run:

```bash
# Install packages (bootstraps paru-bin if needed, includes stow) and mark them explicit
./packages/install

# Enable services
sudo systemctl enable NetworkManager sddm systemd-timesyncd

# Symlink home/ directly into ~ (custom.lua starts hyprpolkitagent in Hyprland)
./install
```

Both `./packages/install` and `./packages/analyze` default to the current hostname (`$(uname -n)`) and accept an optional `[host]` argument to target another host group.

Because `./install` creates symlinks directly into this repo, editing `~/.config/hypr/custom.lua` updates the repo immediately — just `git diff` and commit.

> If a target file already exists in `~` as a regular file, GNU Stow will refuse to overwrite it. Remove or back up the existing file first, then re-run `./install`.

### 2. Keep packages clean

After installing or experimenting with packages, run:

```bash
# Interactively add new explicit packages to a group or demote them to dependencies
./packages/analyze

# Remove any orphaned dependencies
./packages/clean
```
