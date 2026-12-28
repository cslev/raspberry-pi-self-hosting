# Part 1 — Hardware, encrypted storage and host safety nets

![A whole digital life of services, one Pi, under 15W.](hero.webp)

> Blog post: [How I Run My Entire Digital Life on a Raspberry Pi: The Ultimate Self-Hosting Series](https://cslev.vip/blog/raspberry-pi-self-hosting-part-1/)

## What this sets up
A Raspberry Pi 5 with an NVMe SSD encrypted with LUKS, unlocked automatically at boot by a key file on a USB stick and mounted at `/mnt/storage`. Swap, `~/.cache`, `/var/log` and the APT cache/lists are moved off the SD card onto the encrypted SSD. earlyoom, reboot-on-panic and the hardware watchdog protect the host when it runs out of memory or freezes.

There are no containers in this part, only host configuration.

## Files
| File | Goes to (on the Pi) | Notes |
|------|---------------------|-------|
| [host/etc/fstab.snippet](host/etc/fstab.snippet) | `/etc/fstab` | Append. USB key mount, the decrypted SSD mount and the four bind mounts. Replace the `PARTUUID` with yours. |
| [host/etc/crypttab.snippet](host/etc/crypttab.snippet) | `/etc/crypttab` | Append. Replace the `UUID` with your LUKS UUID. |
| [host/etc/dphys-swapfile.snippet](host/etc/dphys-swapfile.snippet) | `/etc/dphys-swapfile` | Edit the existing (commented-out) lines. |
| [host/etc/systemd/system/dphys-swapfile.service.d/override.conf](host/etc/systemd/system/dphys-swapfile.service.d/override.conf) | same path | Created by `systemctl edit dphys-swapfile`. |
| [host/etc/sysctl.d/99-swap.conf](host/etc/sysctl.d/99-swap.conf) | same path | `vm.swappiness=10`. |
| [host/etc/sysctl.d/90-reboot-on-panic.conf](host/etc/sysctl.d/90-reboot-on-panic.conf) | same path | Reboot 10 s after a kernel panic or oops. |
| [host/etc/default/earlyoom.snippet](host/etc/default/earlyoom.snippet) | `/etc/default/earlyoom` | Replace the `EARLYOOM_ARGS` line. |
| [host/etc/watchdog.conf.snippet](host/etc/watchdog.conf.snippet) | `/etc/watchdog.conf` | Replace the commented-out `max-load-1` line. |

## Prerequisites
- Raspberry Pi 5 with an NVMe HAT and SSD (the post uses a Geekworm X1005) and Raspberry Pi OS.
- A USB stick formatted as ext4, to hold the decryption key.

## Configure
1. Encrypt the SSD and create the filesystem (this wipes the disk):
   `apt install cryptsetup`, `cryptsetup luksFormat /dev/nvme0n1`, `cryptsetup luksOpen /dev/nvme0n1 crypt_2TB`, `mkfs.ext4 /dev/mapper/crypt_2TB -n storage`.
2. Create the mount points (`mkdir -p /mnt/storage /mnt/usbkey`), mount the USB stick at `/mnt/usbkey`, get its `PARTUUID` with `blkid /dev/sda1`, and add the first line of `fstab.snippet` to `/etc/fstab`. Test with `mount -a`.
3. Create the key file and add it to LUKS:
   `dd if=/dev/urandom of=/mnt/usbkey/key bs=4096 count=1`, `chmod 400 /mnt/usbkey/key`, `cryptsetup luksAddKey /dev/nvme0n1 /mnt/usbkey/key`.
4. Get the LUKS UUID (`cryptsetup luksDump /dev/nvme0n1 | grep UUID`) and add `crypttab.snippet` to `/etc/crypttab`. crypttab only unlocks the drive, so also add the `/dev/mapper/crypt_2TB` line from `fstab.snippet` to `/etc/fstab` to mount it at `/mnt/storage`. Neither line uses `nofail` on purpose: without the USB key, the boot stops at the passphrase prompt instead of running everything off the SD card. The mount uses `noexec`, so nothing on the drive can be started as a program: scripts still run as `bash script.sh`, but anything started as `./script.sh` or from cron must live elsewhere (Part 16 clones its firewall scripts to `/opt` for this reason). Test with `cryptdisks_start crypt_2TB` and `mount /mnt/storage`, then reboot.
5. `chown pi:pi -R /mnt/storage`.
6. Swap (check `swapon --show` first; this assumes the stock `dphys-swapfile` setup):
   `dphys-swapfile swapoff`, apply `dphys-swapfile.snippet`, confirm with `grep -E '^#?CONF_(SWAPFILE|SWAPSIZE|MAXSWAP)=' /etc/dphys-swapfile` that both lines are uncommented, then `mkdir -p /mnt/storage/swap`, `dphys-swapfile setup`, `dphys-swapfile swapon`, `rm -f /var/swap`.
   Add the systemd override and `99-swap.conf`, reboot, and check `swapon --show` lists `/mnt/storage/swap/swapfile`.
7. Bind mounts: create `/mnt/storage/pi-home-cache`, `pi-var-log`, `pi-apt-cache` and `pi-apt-lists`, copy the existing content first (`rsync -aXS /var/log/ /mnt/storage/pi-var-log/`, same for `/var/cache/apt/` and `/var/lib/apt/`), then add the bind lines from `fstab.snippet`. After a reboot, verify with `findmnt /home/pi/.cache /var/log /var/cache/apt /var/lib/apt`.
8. earlyoom: `apt install earlyoom`, apply `earlyoom.snippet`, `systemctl restart earlyoom`, and check the last startup block in `journalctl -u earlyoom`.
9. Reboot on panic: add `90-reboot-on-panic.conf`, run `sysctl --system`.
10. Watchdog: `apt install watchdog`, `systemctl enable --now watchdog`, apply `watchdog.conf.snippet`, `systemctl restart watchdog`. The journal should show `load=24,18,12`. Never `kill -9` the watchdog process.
