# arch-linux

Personal Arch Linux dotfiles, declarative package management, and manual Arch Wiki install notes.

Untouched Arch defaults (`/etc/pacman.conf`, `/etc/mkinitcpio.conf`, `/etc/default/grub`, `/etc/skel/.bashrc`, etc.) are intentionally not tracked — configs are added only when customized.

For hardware specs, disk layout, and manual install steps, see [`docs/install-notes.md`](docs/install-notes.md).

## Repository Layout

```text
.
├── bootstrap                     # Partition, pacstrap, and configure a fresh Arch ISO install
├── setup                         # Enable SDDM/Tailscale SSH, timers (TRIM/paccache/reflector), nftables, sysctl hardening
├── install                       # Symlink home/ into ~ using GNU Stow
├── home/                         # Files symlinked directly into ~
│   └── .config/hypr/
│       ├── hyprland.lua          # Loads /usr/share/hypr/hyprland.lua + custom.lua
│       ├── custom.lua            # Custom Hyprland overrides & autostart
│       └── hypridle.conf         # Lock screen and turn off displays on idle/sleep
├── packages/
│   ├── common/                   # Shared package lists (pacstrap, base, desktop, plasma, hyprland, amd, proxmox-vm)
│   ├── hosts/
│   │   ├── arch/                 # common.conf (selected common lists) + host-specific lists (e.g. host)
│   │   └── arch-vm/              # common.conf (no hyprland) + host-specific lists
│   ├── lib.sh                    # Shared host list resolver
│   ├── install                   # Bootstrap paru-bin if needed, install & mark packages for $(uname -n) explicit
│   ├── analyze                   # Audit installed packages vs host lists (add / demote / skip)
│   └── clean                     # Remove orphaned packages
└── docs/
    └── install-notes.md          # Hardware profile, disk layout, and manual install runbook
```

## Usage

### 1. Bootstrap a fresh machine (Arch live ISO)

From the Arch live ISO (directly or over SSH):

```bash
curl -4fsSL https://raw.githubusercontent.com/syhner/arch-linux/main/bootstrap -o bootstrap
bash bootstrap --no-encrypt /dev/sda arch-vm # Proxmox VM
bash bootstrap --encrypt /dev/nvme0n1 arch   # Bare metal (with LUKS2 encryption)
```

### 2. Install packages & link dotfiles

After rebooting (or on an existing install after cloning this repo), run:

```bash
# Install packages (bootstraps paru-bin if needed, includes stow) and mark them explicit
./packages/install

# Enable SDDM, configure Tailscale SSH (default tag:workstation), block inbound LAN via nftables, and apply sysctl hardening
./setup

# Symlink home/ directly into ~ (custom.lua starts hyprpolkitagent in Hyprland)
./install
```

Both `./packages/install` and `./packages/analyze` default to the current hostname (`$(uname -n)`) and accept an optional `[host]` argument to target another host group.

Because `./install` creates symlinks directly into this repo, editing `~/.config/hypr/custom.lua` updates the repo immediately — just `git diff` and commit.

> If a target file already exists in `~` as a regular file, GNU Stow will refuse to overwrite it. Remove or back up the existing file first, then re-run `./install`.

### 3. Keep packages clean

After installing or experimenting with packages, run:

```bash
# Interactively add new explicit packages to a group or demote them to dependencies
./packages/analyze

# Remove any orphaned dependencies
./packages/clean
```
