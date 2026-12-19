# Storage and snapshots

**Formatting a disk with [Disko](https://github.com/nix-community/disko)
destroys its contents.** Check the target and your backups before a fresh
install. The laptop configuration already points at `/dev/nvme0n1`.
The VM uses `/dev/vda`. Before installing on the desktop, set
`disko.devices.disk.main.device` in [its device module](../devices/framework-desktop.nix)
to the verified disk path. The shared default is a placeholder.

[storage.nix](../modules/storage.nix) creates a 2 GiB EFI partition and
uses the rest of the disk for Btrfs inside LUKS. Swap uses zram.

| Btrfs subvolume | Mount | Purpose |
| --- | --- | --- |
| `@root` | `/` | System state including logs and service data |
| `@nix` | `/nix` | Nix store and profiles |
| `@home` | `/home` | Personal files |
| `@home-snapshots` | `/home/.snapshots` | [Snapper](../modules/snapshots.nix) history |

Use an earlier NixOS generation to recover a working system configuration.
Snapper covers only home, with retention limits of 10 hourly, 7 daily,
4 weekly and 3 monthly snapshots. [Btrfs snapshots](https://btrfs.readthedocs.io/en/latest/btrfs-subvolume.html)
exclude nested subvolumes. Back up valuable service data under `/var/lib`
separately and keep an independent copy of personal files off the disk.

## Snapshot exclusions

On each device, [home-subvolumes](../modules/home-subvolumes.sh) creates
nested Btrfs subvolumes as the account owner. Keep large writable images in
these locations.

| Path | Contents outside the snapshot |
| --- | --- |
| `~/VMs` | VM disks created by hand and by project scripts |
| `~/.local/share/libvirt/images` | Per-user libvirt disk images |
| `~/.local/share/containers` | Rootless Podman storage, including images, writable layers and named volumes |

The [snapshot service](../modules/snapshots.nix) requires a successful
subvolume check before each scheduled snapshot. An existing ordinary
directory or symlink blocks the job. Preserve its data before migrating it
and check `journalctl -u home-subvolumes` for failures. Manual snapshots
bypass the guard. Images stored elsewhere under home are still included.
