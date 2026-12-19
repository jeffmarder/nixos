# Preview and install in a VM

## Preview a desktop

I can try Plasma or GNOME in a disposable QEMU guest without changing
the host's boot menu. Run one of these pairs from a graphical session.

```sh
nix build .#nixosConfigurations.vm.config.system.build.vm
./result/bin/run-vm-vm
```

```sh
nix build .#nixosConfigurations.vm-gnome.config.system.build.vm
./result/bin/run-vm-vm
```

Each preview uses four virtual CPUs, 4 GiB of RAM and a temporary root
filesystem. It logs into the desktop automatically. Shutting down the
guest discards its changes. The preview skips Btrfs snapshots and Flatpak
setup. These settings apply only to the [QEMU preview](../devices/qemu.nix).
The installed guest still requires a disk passphrase and a normal login.

## Install in a VM

I use [the VM target](../devices/qemu.nix) in virt-manager to test the
encrypted install. It uses the same boot settings and disk layout as the
Frameworks. The guest handles its own display scale. I leave Steam
and libvirt hosting out of this rehearsal. The steps below still need
an end-to-end test on a fresh guest.

Create an x86-64 guest with UEFI, Secure Boot off, a network connection
and **one new, empty VirtIO disk**. I suggest 128 GiB of sparse storage,
16 GiB of RAM, four virtual CPUs and a SPICE display. Boot the
[NixOS installer ISO](https://nixos.org/download/) and open a terminal.
Run the following commands **inside the guest**. Stop if any step fails.

### 1. Open the configuration

Start a root shell for the installation. Keep this shell open through step 4.

```sh
sudo -i
export NIX_CONFIG='experimental-features = nix-command flakes'
```

If you already cloned the repo, change into its root directory. Otherwise,
use the HTTPS clone URL for the public repository. Keep credentials out of
the URL. Review the source before running its installation scripts as root.

```sh
read -r -p 'Repository URL: ' repo
nix shell nixpkgs#git -c git clone "$repo" /tmp/nixos
cd /tmp/nixos
```

<details>
<summary>Using a source ISO instead of Git</summary>

Attach the configuration ISO labeled `NIXCONFIG` as a second CD drive.
Keep the installer ISO attached. In the guest root shell, skip the clone
commands and run these instead.

```sh
mkdir -p /run/nixconfig
mount -o ro /dev/disk/by-label/NIXCONFIG /run/nixconfig
cp -r /run/nixconfig /tmp/nixos
cd /tmp/nixos
```

</details>

### 2. Check the target before touching the disk

```sh
test -d /sys/firmware/efi && echo 'Booted in UEFI mode'
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL
nix eval .#nixosConfigurations.vm.config.disko.devices.disk.main.device
nix eval .#nixosConfigurations.vm.config.system.build.toplevel.drvPath
nix build --out-link /tmp/vm-layout .#nixosConfigurations.vm.config.system.build.formatMount
```

Expect the UEFI message, `/dev/vda` as the configured disk and a system
derivation path ending in `.drv`. The build prepares the
[Disko script](https://github.com/nix-community/disko) from the locked
inputs. It leaves the disk untouched.

### 3. Format and mount the guest disk

**This step can destroy data.** Proceed only if `/dev/vda` is the empty
guest disk you just created. If the name, size or contents differ, stop
and check the VM's disk settings. Never run this step on the host.

```sh
/tmp/vm-layout/bin/disko-format-mount
findmnt -R /mnt
```

Choose a LUKS passphrase when prompted. Verify that the mount tree includes
`/mnt`, `/mnt/boot`, `/mnt/nix`, `/mnt/home` and `/mnt/home/.snapshots`.
If a later step fails, keep these mounts and fix the error before retrying
the install. Do not repeat formatting.

### 4. Install and set both login passwords

```sh
account=$(nix eval --raw .#nixosConfigurations.vm.config.my.identity.username)
echo "$account"
nixos-install --flake .#vm
```

Set the root password when asked. After the install succeeds, set the
password for the regular account printed above. This is the account used
for Plasma and sudo. The LUKS passphrase unlocks the disk at boot.

```sh
nixos-enter --root /mnt -- /nix/var/nix/profiles/system/sw/bin/passwd "$account"
```

Keep a copy of the public configuration for the first rebuild. The
installer's temporary directory disappears on reboot.

```sh
mkdir -p /mnt/etc/nixos
cp -r flake.nix flake.lock configuration.nix \
  devices environments modules packages tests docs README.md /mnt/etc/nixos/
poweroff
```

### 5. Boot the installed system

Eject the ISOs, start the guest and unlock the disk. Log into Plasma as
the regular user. Open Kitty and check the installation.

```sh
systemctl --failed
systemctl status "home-manager-$USER.service" --no-pager
sudo snapper -c home list
cd /etc/nixos
nh os switch . -H vm
```

The first switch uses the installed copy. For ongoing work, clone the
repository into your home directory and switch from that checkout.
