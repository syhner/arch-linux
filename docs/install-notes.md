# Arch Linux Manual Install Notes

Runbook for this manual (non-`archinstall`) Arch Linux installation, recorded directly from the live host so the setup can be reproduced or audited later.

## Hardware Profile

| Component | Details |
| --- | --- |
| System | AZW SER mini PC (`SE1`, BIOS `GPT.4xx.SERM1.V102.P8C0M0C15.09.BL`) |
| CPU | AMD Ryzen AI 9 HX 470 (24 threads, `x86_64`) |
| GPU | AMD Radeon 890M (integrated Strix Point) |
| Primary NVMe (Arch) | `/dev/nvme0n1` — Micron/Crucial E100 500 GB NVMe (`465.8 GiB`) |
| Secondary NVMe | `/dev/nvme1n1` — Micron/Crucial P310 1 TB NVMe (separate Proxmox/LVM drive, untouched) |
| Networking | Intel Wi-Fi 6 AX200 + Aquantia AQtion AQC113 10GbE |
| Audio | AMD Ryzen HD Audio / PipeWire + WirePlumber |

## Disk & Partition Layout (`/dev/nvme0n1`, GPT)

| Partition | Size | Type / FS | Mount Point |
| --- | --- | --- | --- |
| `/dev/nvme0n1p1` | 1 GiB | FAT32 (EFI System Partition) | `/boot` |
| `/dev/nvme0n1p2` | 4 GiB | Linux swap | `[SWAP]` |
| `/dev/nvme0n1p3` | 460.8 GiB | ext4 | `/` |

See [`system/etc/fstab.example`](../system/etc/fstab.example) for the generated mount options (UUIDs are machine-specific).

## Manual Install Summary (Arch Wiki Flow)

1. **Partition, format, and mount**
   ```bash
   mkfs.fat -F 32 /dev/nvme0n1p1
   mkswap /dev/nvme0n1p2
   mkfs.ext4 /dev/nvme0n1p3

   mount /dev/nvme0n1p3 /mnt
   mount --mkdir /dev/nvme0n1p1 /mnt/boot
   swapon /dev/nvme0n1p2
   ```

2. **Install base system and generate fstab**
   ```bash
   pacstrap -K /mnt base linux linux-firmware base-devel vim git networkmanager grub efibootmgr man-db
   genfstab -U /mnt >> /mnt/etc/fstab
   arch-chroot /mnt
   ```

3. **Time zone, localization, and initramfs**
   ```bash
   ln -sf /usr/share/zoneinfo/Europe/London /etc/localtime
   hwclock --systohc

   # Uncomment en_GB.UTF-8 UTF-8 in /etc/locale.gen
   locale-gen
   echo 'LANG=en_GB.UTF-8' > /etc/locale.conf

   mkinitcpio -P
   ```

4. **Bootloader (UEFI GRUB)**
   ```bash
   grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB
   grub-mkconfig -o /boot/grub/grub.cfg
   ```

5. **User & sudo**
   ```bash
   passwd
   useradd -m -G wheel siraj
   passwd siraj
   EDITOR=vim visudo   # uncomment %wheel ALL=(ALL:ALL) ALL
   ```

6. **Enable core system services**
   ```bash
   systemctl enable NetworkManager.service sddm.service sshd.service
   ```

7. **Desktop stack (SDDM + KDE Plasma + Hyprland)**
   - Display manager: `sddm`
   - Full DE: `plasma-meta`, `konsole`
   - Hyprland Wayland session: `hyprland`, `hypridle`, `hyprlauncher`, `hyprlock`, `hyprpaper`, `hyprpolkitagent`, `waybar`, `mako`, `cliphist`, `wl-clipboard`, `xdg-desktop-portal-hyprland`, `qt5-wayland`, `qt6-wayland`
   - Terminals & utilities: `kitty`, `ghostty`, `thunar`, `thunar-archive-plugin`, `tumbler`, `gvfs`, `firefox`, `fastfetch`, `ttf-jetbrains-mono-nerd`
   - User unit enabled: `systemctl --user enable hyprpolkitagent.service` (PipeWire/WirePlumber sockets enabled by default)

   Full package list: [`packages/pacman.txt`](../packages/pacman.txt).

## Post-Install Follow-Ups

A few small things noticed on the live system that are easy wins when you're next on the machine:

- **Set a static hostname** (currently unset, falling back to transient `archiso`):
  ```bash
  sudo hostnamectl set-hostname arch
  ```
- **Install AMD microcode** (`mkinitcpio.conf` already includes the `microcode` hook):
  ```bash
  sudo pacman -S amd-ucode
  sudo grub-mkconfig -o /boot/grub/grub.cfg
  ```
- **Enable NTP clock sync** (currently inactive in `timedatectl`):
  ```bash
  sudo timedatectl set-ntp true
  ```
- **Set up passwordless SSH from macOS** so `./scripts/sync.sh --host arch` works with no prompt:
  ```bash
  ssh-copy-id arch
  ```
