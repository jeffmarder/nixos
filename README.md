# One environment, many devices

***You don't want the same computer twice. You want to feel at home on both.***

**I manage one computing environment. Each machine is a physical
manifestation of that environment, adapted to the device and how I use it.**

I used to ask how to keep my computers in sync. Every difference raised
another question. Had I forgotten to change something on the laptop? Did I
prefer it that way? Was I still trying it out?

Now I start with how I like to work. [environment.nix](environment.nix)
describes what follows me everywhere. Each [device file](devices/) records
the adaptations I want to keep. An [experiment](experiments/) gives me
somewhere to live with a change while I decide.

[Install in a VM](#install-in-a-vm) · [Switch an existing system](#using-a-provisioned-device)

## What should feel the same?

I want to open my editor and read comfortably on either screen. Copying
the same scale to both displays would defeat the purpose.

- **Reproducibility** asks whether I can build the same result again from
  the same inputs.
- **Convergence** asks whether switching brings each device into the state
  I declared for it.
- **Coherence** asks whether I feel at home when I move from one to the other.

Coherence is the goal. I choose 11 pt type once and let each device set its
own scale. That's **intentional drift**. A rebuild should preserve it.

| Preference | Shared default | [Laptop](devices/fw13.nix) | [Desktop](devices/fwdesktop.nix) |
| --- | --- | --- | --- |
| Plasma and terminal font size | 11 pt | Inherited | Inherited |
| Display scale | Device choice | 170% | 200% (provisional) |
| Preferred editor | Helix | Inherited | Inherited |
| Coding agents | Part of development | Inherited | Inherited |
| Local inference | Device choice | Off | On |

[Display scaling](modules/display.nix) runs when the Plasma Wayland session
starts. The laptop targets its internal panel. The desktop targets a single
active 3840×2160 output. Missing or ambiguous matches leave the layout alone.

## What belongs in core?

**If all I had was an SSH session, what would I still want on every machine?**

[Core](modules/core.nix) is always present. It provides my login shell,
editor, Git and everyday command-line tools. I choose
the shell and editor side by side in [environment.nix](environment.nix).
Helix sets `EDITOR` and `VISUAL` to `hx` and retains my
[editor settings](modules/helix.toml) even with development disabled.

Kitty belongs to the graphical desktop. The [SSH server](modules/network.nix)
is a separate network choice. The firewall allows remote SSH only through
the NetBird interface. Disabling NetBird also disables the SSH server.
Before relying on remote access, enroll the device in NetBird, allow the
connection in the peer policy and provision an authorized SSH public key.

## What belongs to a workflow?

[Development](modules/development.nix) adds VSCodium, Podman and my coding
tools. I group applications by what I use them for. A general-purpose chat
client would belong to [productivity](modules/productivity.nix).

Claude Code, Codex, OpenCode, ccusage and Herdr use the same nixpkgs
revision as the rest of the system. I prefer cached builds and a single
update cycle for these tools.

The desktop opts into [local inference](modules/local-inference.nix) with
`my.device.localInference.enable = true`. That supplies Vulkan builds of
Ollama and llama.cpp when development, productivity or both are enabled.
Ollama listens on loopback. Each client chooses whether to use it.

## Where does a change belong?

| Place | Question |
| --- | --- |
| `environment.nix` | What do I use, and which preferences should follow me? |
| `modules/` | How do I like each thing configured? |
| `packages/` | How do I build my own tools? |
| `devices/` | What's different on this device, and why? |
| `hardware/` | What does the physical machine require to work? |
| `experiments/` | What am I still deciding? |

When in doubt, ask **if I replaced this application tomorrow, would I still
care about this setting?**

I would still care about the font size if I replaced Kitty. It belongs in
the environment. Plasma, [Kitty](modules/kitty.nix) and
[Ghostty](modules/ghostty.nix) all read it. The Kitty module owns the
package, Dracula theme, steady cursor and silent bell. Touchpad behavior
belongs to the [laptop](hardware/framework-13.nix).

[preferences.nix](preferences.nix) defines the vocabulary. NixOS resolves
the environment, device and selected experiment together. Each module
reads those choices directly.

For example, follow `my.features.gaming.enable` to [gaming.nix](modules/gaming.nix).
One condition enables Steam and GameMode in NixOS and adds MangoHud to my
Home Manager packages. I can see the whole choice in one file.

[modules/default.nix](modules/default.nix) lists each module once.
[base.nix](base.nix) connects Home Manager to my account.
Application settings and personal packages go under
`home-manager.users.${config.my.identity.username}` in the module that owns them.

This organization borrows from the [dendritic pattern](https://github.com/mightyiam/dendritic)
using ordinary [NixOS modules](https://nix.dev/tutorials/module-system/deep-dive.html)
and [Home Manager](https://github.com/nix-community/home-manager).

## Install in a VM

Use the `vm` target to rehearse a fresh NixOS install in virt-manager.
It shares the Framework disk layout, Plasma desktop and Home Manager
settings. The procedure still needs a complete guest boot test.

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
nix shell nixpkgs#git -c git clone "$repo" /tmp/environment
cd /tmp/environment
```

<details>
<summary>Using a source ISO instead of Git</summary>

Attach the configuration ISO labeled `NIXCONFIG` as a second CD drive.
Keep the installer ISO attached. In the guest root shell, skip the clone
commands and run these instead.

```sh
mkdir -p /run/nixconfig
mount -o ro /dev/disk/by-label/NIXCONFIG /run/nixconfig
cp -r /run/nixconfig /tmp/environment
cd /tmp/environment
```

</details>

### 2. Check the target before touching the disk

```sh
test -d /sys/firmware/efi && echo 'Booted in UEFI mode'
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS,MODEL
nix eval .#nixosConfigurations.vm.config.my.device.disk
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
cp -r flake.nix flake.lock base.nix environment.nix preferences.nix \
  devices experiments hardware modules tests README.md /mnt/etc/nixos/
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

The switch uses the installed copy. For ongoing work, clone the repository
into your home directory and run future switches from that checkout.
Home Manager runs as part of the system switch.

## Using a provisioned device

From the checkout, select the target in [flake.nix](flake.nix).
One NixOS switch applies system and personal settings together.

| Device | Command |
| --- | --- |
| Framework 13 | `nh os switch . -H fw13` |
| Framework Desktop | `nh os switch . -H fwdesktop` |
| QEMU guest | `nh os switch . -H vm` |

Without `nh` on the path, use `nix run .#nh -- os switch . -H fw13`
on the provisioned laptop. The target supplies the default hostname.
Set `networking.hostName` in a device module to override it. To add a
device, register its hardware and device modules in the flake.

## Trying a change

For a quick app trial, the [desktop module](modules/desktop.nix) adds
[Flathub](https://flathub.org/setup/NixOS) system-wide. Check it with
`flatpak remotes --system`. I install and remove individual Flatpak apps
manually. A rebuild leaves those choices alone.

I use System Settings for occasional adjustments to unmanaged preferences.
If I keep making the same change on several devices, I move it into the
shared configuration.

For a trial I want to keep in Git, I use a separate module. The
[Ghostty experiment](experiments/ghostty.nix) changes one preference.

```nix
{ lib, ... }:

{
  my.desktop.terminal = lib.mkForce "ghostty";
}
```

I can commit the trial while both everyday targets still use Kitty.
On the provisioned laptop, choose how to try it.

| Command | Effect |
| --- | --- |
| `nh os switch . -H fw13-ghostty` | Use Ghostty now |
| `nh os switch . -H fw13-experiments` | Keep Kitty and offer Ghostty at boot |
| `nh os switch . -H fw13` | Return to the everyday configuration |

The [boot specialisation](experiments/fw13.nix) imports the same experiment.
Only the experimental target adds Ghostty to the boot menu. For larger
changes to shared code, use a separate Git branch.

The trial uses `lib.mkForce` because the environment already chooses Kitty.
The desktop can opt into inference with plain `true` because the shared
environment leaves that decision to each device.

## Devices and storage

The [Framework 13](hardware/framework-13.nix) uses the Ryzen AI 300 profile
for the HX 370. The [Framework Desktop](hardware/framework-desktop.nix) uses
the Ryzen AI Max 300 profile. Both import [nixos-hardware](https://github.com/NixOS/nixos-hardware)
modules. Both [Frameworks](hardware/framework.nix) use the latest stable
kernel in the pinned nixpkgs and start LAVD through `scx-loader` at boot.
Plymouth shows the graphical disk unlock prompt with its `bgrt` theme.
For a text prompt, choose the same generation's `(lts)` entry in
systemd-boot. It uses the LTS kernel and its default scheduler.

The laptop alone sets the charge limit, fingerprint reader,
touchpad and power profiles.

The [QEMU guest](hardware/qemu.nix) rehearses the same encrypted install.
Its [device file](devices/vm.nix) selects a VirtIO disk and disables
gaming and nested virtualization. The guest controls its own display scale.

[Disko](https://github.com/nix-community/disko) describes a **fresh install**.
Formatting destroys data. The Framework targets keep the
[storage module's](hardware/storage.nix) unassigned disk placeholder.
The VM targets `/dev/vda` and is **only for a disposable guest**.
For physical hardware, supply a verified whole-disk
path in the installation configuration and check backups before provisioning.
The layout uses a 2 GiB EFI partition, a LUKS container for the remaining
space and compressed swap in RAM.

| Btrfs subvolume | Mount | Purpose |
| --- | --- | --- |
| `@root` | `/` | System state including logs and service data |
| `@nix` | `/nix` | Nix store and profiles |
| `@home` | `/home` | Personal files |
| `@home-snapshots` | `/home/.snapshots` | [Snapper](modules/snapshots.nix) history |

Use an earlier NixOS generation to recover a working system configuration.
Snapper covers only home, with retention limits of 10 hourly, 7 daily,
4 weekly and 3 monthly snapshots. [Btrfs snapshots](https://btrfs.readthedocs.io/en/latest/btrfs-subvolume.html)
exclude nested subvolumes. Back up valuable service data under `/var/lib`
separately and keep an independent copy of personal files off the disk.

### What stays out of home snapshots?

On each device, [home-subvolumes](modules/home-subvolumes.sh) creates
nested Btrfs subvolumes as the account owner. Keep large writable images in
these locations.

| Path | Contents outside the snapshot |
| --- | --- |
| `~/VMs` | VM disks created by hand and by project scripts |
| `~/.local/share/libvirt/images` | Per-user libvirt disk images |
| `~/.local/share/containers` | Rootless Podman storage, including images, writable layers and named volumes |

The [snapshot service](modules/snapshots.nix) requires a successful
subvolume check before each scheduled snapshot. An existing ordinary
directory or symlink blocks the job. Preserve its data before migrating it
and check `journalctl -u home-subvolumes` for failures. Manual snapshots
bypass the guard. Images stored elsewhere under home are still included.

## Identity and credentials

The three fields under `my.identity` in [environment.nix](environment.nix)
are public. [Base](base.nix) uses the username for the login and Home
Manager and the name for the account description. [Core](modules/core.nix)
uses the name and email for Git commits. Review these fields before using
this checkout. Changing a username on an installed system requires a
separate account and home directory migration.

Provision login credentials separately before first boot. Back up existing
dotfiles before activation and check for conflicting Git settings with
`git config --show-origin --get user.email`. I manage `~/.ssh/config`
manually on each device. Keep keys outside the checkout and the backup
hostname in `~/.config/personal/backup-host`.

NetworkManager remembers Wi-Fi connections locally. Joining a network on
one device does not publish the network name or share its password.

## Private environment variables

[Secrets](modules/secrets.nix) installs [age](https://github.com/FiloSottile/age)
and [SOPS](https://getsops.io/docs/). No key or secrets file is needed
to build or log in. The [Nix store](https://nix.dev/manual/nix/2.33/store/secrets.html)
is readable by local users. Keep plaintext out of Nix expressions, the
checkout and command history.

For first setup, create a key only if you don't already have one. These
commands assume the default Linux configuration directory.

```sh
install -d -m 700 ~/.config/sops/age ~/.config/personal
age-keygen -o ~/.config/sops/age/keys.txt
sops edit --age "$(age-keygen -y ~/.config/sops/age/keys.txt)" ~/.config/personal/environment.enc.yaml
```

In the editor replace the sample content with a flat mapping of variable
names to quoted strings. Start with a harmless test value.

```yaml
EXAMPLE_TOKEN: "test-only"
```

In a new interactive shell, pass one quoted command to the alias.

```sh
with-secrets 'test -n "$EXAMPLE_TOKEN" && echo available'
```

The command and its children receive **all** variables in that file.
Use trusted commands. Ordinary shells, services and desktop apps do not
automatically receive the values. To limit a command to a smaller set,
use a separate encrypted file with `sops exec-env`.

Edit later with `sops edit ~/.config/personal/environment.enc.yaml`.
Back up the private key securely and separately from the encrypted file.
On a new device restore the encrypted file and provision a matching age
key through a secure channel. Keep the key readable only by its owner.
The encrypted file still exposes variable names. Keep it outside Git.

## Checks

Run the local shell tests from the repository root.

```sh
bash tests/display.sh
bash tests/home-subvolumes.sh
bash tests/wait-for-repo.sh
```

Use an x86-64 Linux test environment with Git and Nix flakes enabled.
Add new source files to Git before evaluating. Keep credentials, private
identifiers and build links out of Git.

```sh
nix flake check --no-build
nix eval --json .#nixosConfigurations.vm.config.my
nix eval --json .#nixosConfigurations.fw13.config.my
nix eval --json .#nixosConfigurations.fwdesktop.config.my
nix build --no-link .#checks.x86_64-linux.display-scale
nix build --no-link .#checks.x86_64-linux.secrets
nix build --no-link .#nixosConfigurations.fw13.config.system.build.toplevel
nix build --no-link .#nixosConfigurations.fwdesktop.config.system.build.toplevel
```

The [checks](tests/default.nix) cover font propagation, SSH firewall rules,
device adaptations, package and service changes, and storage. Run the
disposable Btrfs VM test separately with
`nix build --no-link .#checks.x86_64-linux.home-snapshot`.
