# My NixOS configuration

I use one [configuration](configuration.nix) on a Framework 13, a Framework
Desktop and a QEMU guest. For each build, the [flake](flake.nix) combines
it with a [device](devices/) and an [environment](environments/).

I keep three things separate.

- **What I want.** I want tap-to-click off on every touchpad I use. I set
  that once in [configuration.nix](configuration.nix).
- **What my hardware supports.** The [Framework 13 device module](devices/framework-13.nix)
  identifies the built-in touchpad. Its identifier stays with the laptop.
- **How my chosen software implements it.** [Plasma](modules/plasma.nix)
  writes `TapToClick` for that particular touchpad in `kcminputrc`.
  [GNOME](modules/gnome.nix) sets `tap-to-click` for touchpads in dconf.

If I replace the laptop, I still want tap-to-click off. If I switch
desktops, it's still the same touchpad. If I change my mind, I edit
one line and the change follows me across all four desktops.

All three devices use Plasma, Kitty, Zsh and Helix by default.

[Rebuild](#rebuild) · [Storage and snapshots](#storage-and-snapshots) ·
[Preview a desktop](#preview-a-desktop) · [Install in a VM](#install-in-a-vm) · [Checks](#checks)

## Rebuild

From the root of the checkout, I use `nh os switch . -H fw13` to rebuild
the laptop. [Home Manager](https://github.com/nix-community/home-manager)
runs as part of the NixOS switch.

The name after `-H` selects a flake output. Each device keeps its hostname
when I change desktops.

| Device | Plasma with Kitty | Other builds |
| --- | --- | --- |
| [Framework 13](devices/framework-13.nix) | `fw13` or `fw13-plasma` | `fw13-gnome`, `fw13-cosmic`, `fw13-hyprland`, `fw13-ghostty` |
| [Framework Desktop](devices/framework-desktop.nix) | `fwdesktop` or `fwdesktop-plasma` | — |
| [QEMU guest](devices/qemu.nix) | `vm` or `vm-plasma` | `vm-gnome` |

For example, `nh os boot . -H fw13-gnome` makes GNOME the default on the
next laptop boot. To choose among desktops at boot, I use
[`fw13-boot-menu`](#trying-another-environment-at-boot).

The generation description includes the environment tag, such as
`gnome` or `plasma-ghostty`. To identify the configuration commit of
the running system, use `nixos-version --configuration-revision`.
A `-dirty` suffix means the build included uncommitted changes.
The commit alone cannot reproduce those changes. A copy without Git
metadata may have no revision.

If `nh` isn't installed yet, the flake provides it. On the laptop I'd run
`nix run .#nh -- os switch . -H fw13`.

If you're using this as a starting point, review [the account settings](#account-and-ssh)
and [the target disk](#storage-and-snapshots) first.

## How I decide where a setting belongs

Someone who knows NixOS should already know how to use this system.
I build it by combining the mechanisms NixOS and Home Manager already
provide. Before adding one of my own, I ask what it lets me express
that the existing tools can't express clearly. If I can't say, I leave it out.

1. Where else should this change follow me? Kitty and Ghostty share a
   font size. Plasma owns its workspace layout on every machine.
2. What needs to change on another device? Usually nothing. When it
   does, I write the condition alongside the choice in the module.
3. What am I willing to accept if the hardware or software can't do it? I can allow a
   missing charge limit with a warning. I want an error if I request
   local inference on a machine without the required backend.

I use an import when I want a whole set of tools and settings.
For example, [gaming.nix](modules/gaming.nix) enables Steam, GameMode
and 32-bit graphics and adds MangoHud to my home profile. I can remove
all four choices by deleting one import in [configuration.nix](configuration.nix).
For a preference several programs share, like terminal font size, I use
a typed option.

## Where things live

Most of what I change is in [modules/](modules/). I keep the NixOS and
Home Manager settings for a given program together. Adding a development tool is usually one line in
[development.nix](modules/development.nix).

I use the development, productivity and media modules on every machine.
The flake passes `rehearsal` through `specialArgs` so it's available
when Nix resolves imports. In [configuration.nix](configuration.nix) I
leave gaming and VM hosting out of the rehearsal guest. I can check
that it still gets Podman by inspecting the actual service options.

```sh
nix eval --offline --json .#nixosConfigurations.vm.config --apply 'c: {
  steam = c.programs.steam.enable;
  hosting = c.virtualisation.libvirtd.enable;
  podman = c.virtualisation.podman.enable;
}'
```

The [flake](flake.nix) combines three modules for each build.

- [configuration.nix](configuration.nix) sets up the account, Home Manager,
  shared programs and preferences.
- A [device](devices/) declares its ID, hardware support and capabilities.
  Its ID is the default hostname.
- An [environment](environments/) imports a desktop and a terminal.
  The [boot menu](environments/boot-menu.nix) reuses those same files.

I set `my.touchpad` once. When a device declares `my.device.touchpadId`,
Plasma, GNOME, COSMIC and Hyprland each apply those preferences in their
own format. Hyprland also enables workspace swipes. A desktop with a
touchpad gets the same settings.

[Power management](modules/power.nix) uses `my.power` on devices that declare
a battery. Charge control and backlight control are separate capabilities.
The [Framework 13 module](devices/framework-13.nix) runs `framework-tool`
only when I request a charge limit.

Kitty and Ghostty share `my.terminal.font.size`. I set it to 11 everywhere.
Changing it leaves the Plasma fonts alone. If I wanted a different size
on devices with a configured display scale, I could use `config.my.display.scale`
inside the `my` block in `configuration.nix`.

```nix
terminal.font.size = if config.my.display.scale == null then 12 else 13;
```

Either way, I can check the size the terminal gets before rebuilding.

```sh
nix eval --offline .#nixosConfigurations.fw13.config.my.terminal.font.size
```

| To change | Start here |
| --- | --- |
| Shell, editor or Git | [core.nix](modules/core.nix), [helix.toml](modules/helix.toml) |
| Browser, Plasma or display scaling | [graphical.nix](modules/graphical.nix), [plasma.nix](modules/plasma.nix), [display.nix](modules/display.nix) |
| Development tools, containers or VMs | [development.nix](modules/development.nix), [virtualization.nix](modules/virtualization.nix) |
| Desktop applications | [productivity.nix](modules/productivity.nix), [media.nix](modules/media.nix) |
| Networking, VPNs or SSH access | [network.nix](modules/network.nix) |
| Kernel, boot or disk layout | [boot.nix](modules/boot.nix), [storage.nix](modules/storage.nix) |

The [graphical module](modules/graphical.nix) checks for the Flathub remote
at boot. If it's missing, the service tries to add it and retries after a
minute on failure. I install and remove individual Flatpaks by hand.

I use two of my own applications here. [Dotwork](modules/media.nix) is
a QR code designer. Home Manager installs it alongside GIMP and Inkscape.
[Rewind](modules/snapshots.nix) lets me browse and restore files from
home snapshots. Its NixOS module also sets up the system service it needs.

[packages/](packages/) pulls in Dotwork from its flake and packages
`wait-for-repo`, a small script I use with Vorta. I can build either
without rebuilding the system.

```sh
nix build .#dotwork
nix build .#wait-for-repo
```

### Where did a setting come from?

I use `config` to see the final value and `options` to find the files
that supplied it. For example, these commands show which terminal the
Ghostty build uses and trace the choice to [ghostty.nix](modules/ghostty.nix).

```sh
nix eval --raw .#nixosConfigurations.fw13-ghostty.config.my.terminal.command
nix eval --json .#nixosConfigurations.fw13-ghostty.options.my.terminal.command.definitionsWithLocations
```

At login, `BROWSER` and `TERMINAL` follow the selected browser and terminal
for programs that read those variables.

### Which package provides a command?

When I type a missing command in Zsh or Bash, the shell looks it up in
the [prebuilt index](https://github.com/nix-community/nix-index-database).
I can also look up an installed command. For example, this finds the
package that provides `rg`.

```sh
nix-locate --whole-name --at-root '/bin/rg'
```

## Hardware and boot

Both machines use [nixos-hardware](https://github.com/NixOS/nixos-hardware).
The [laptop](devices/framework-13.nix) has a
fingerprint reader and separate power profiles for AC and battery.
I choose 170% scaling for its internal display and 200% for the desktop
in `my.display.scale` in [configuration.nix](configuration.nix). The device
files identify the displays by connector or resolution. At Plasma login,
the [display script](modules/display.sh) applies the scale only if exactly
one active screen matches. [Hyprland](#hyprland) uses its own monitor rule.

I leave `my.power.chargeLimit` unset. The laptop stopped
charging at 80% and didn't resume. With the option unset, NixOS sends
no charge-limit command, including any reset of an earlier limit.

I can test an optional 80% limit on a laptop without charge control.
The effective limit becomes `null` and the warnings explain why.
A plain `80` would require support.

```sh
nix eval --offline --json .#nixosConfigurations.fw13 --apply '
  system: let
    trial = system.extendModules {
      modules = [ ({ lib, ... }: {
        my.device.capabilities.chargeControl = lib.mkForce false;
        my.power.chargeLimit = { value = 80; allowOmission = true; };
      }) ];
    };
    c = trial.config;
  in {
    request = c.my.power.chargeLimit;
    supported = c.my.device.capabilities.chargeControl;
    effective = c.my.effective.chargeLimit;
    inherit (c) warnings;
  }'
```

Both Frameworks declare Vulkan inference support. I run
[Ollama and llama.cpp](modules/local-inference.nix) only on the desktop.
Ollama listens on localhost and leaves the firewall alone. To opt the
laptop in too, I'd change the list in `my.localInference.enable`
in [configuration.nix](configuration.nix) to `[ "fwdesktop" "fw13" ]`.
Every environment on a device uses the same device ID.

I can see which devices I've opted in, which report support and where
Ollama is enabled with

```sh
nix eval --offline --json .#nixosConfigurations --apply '
  builtins.mapAttrs (_: system: let c = system.config; in {
    requested = c.my.localInference.enable;
    supported = c.my.device.capabilities.vulkanInference;
    enabled = c.services.ollama.enable;
  })'
```

Requesting inference without declared support fails the NixOS system
evaluation. Reading individual options alone doesn't run that assertion.

Each standalone build has two kernel choices per generation.

| systemd-boot entry | Kernel | Scheduler | Disk unlock |
| --- | --- | --- | --- |
| Default | Latest stable in the pinned nixpkgs | LAVD | Plymouth |
| `(lts)` | LTS | Kernel default | Text prompt |

I enabled Plymouth after the laptop switched graphics drivers halfway
through the disk password prompt. The screen would flash and the cursor
would jump. The default `bgrt` theme fixed that for me.

### Trying another environment at boot

On the Framework 13 I can add [boot entries](environments/boot-menu.nix)
to the next boot menu without switching the running session.

```sh
nh os boot . -H fw13-boot-menu
```

After rebooting I choose an entry from the new generation in systemd-boot.
All six entries share a home directory. Settings written by one desktop
can still be there when I switch back.

| Entry | Desktop | Terminal | Kernel |
| --- | --- | --- | --- |
| Default | Plasma | Kitty | Latest stable |
| `(gnome)` | GNOME | Kitty | Latest stable |
| `(cosmic)` | COSMIC | Kitty | Latest stable |
| `(hyprland)` | Hyprland | Kitty | Latest stable |
| `(ghostty)` | Plasma | Ghostty | Latest stable |
| `(lts)` | Plasma | Kitty | LTS |

To go back to Plasma I reboot and choose the default entry. From there,
`nh os boot . -H fw13` restores the usual two entries for the next
generation. Earlier generations keep their own entries.

The terminal column shows my configured terminal. COSMIC also ships its
own terminal. The [COSMIC module](modules/cosmic.nix) uses its own greeter
and applies my touchpad preferences.

### Hyprland

I use Super + Return for a terminal and Super + Space for the app launcher.
The [Hyprland module](modules/hyprland.nix) sets up SDDM, Waybar, Fuzzel,
Mako notifications and Hyprlock. The bar and [wallpaper](modules/night-ridge.svg)
use the colors from Kitty. The idle timeout for locking is ten minutes.

| Shortcut | Action |
| --- | --- |
| Super + B / E | Open the preferred browser / Dolphin |
| Super + H / J / K / L | Focus left / down / up / right |
| Super + Shift + H / J / K / L | Move the window in that direction |
| Super + 1–9 / 0 | Switch to workspace 1–9 / 10 |
| Super + Shift + number | Move the window to that workspace |
| Super + Shift + S / Super + S | Send a window to the scratchpad / toggle it |
| Super + F / V / Q | Toggle fullscreen / toggle floating / close |
| Super + left / right drag | Move / resize |
| Print | Copy a selected region to the clipboard |
| Super + Escape / Super + Shift + Escape | Lock / end the session |

The [Lua configuration](modules/hyprland.lua) has the window and media
bindings. On the laptop I use a three-finger horizontal swipe for workspaces.
The internal display uses the requested scale with Hyprland's scale checks
disabled. External displays use automatic scaling. Check sharpness and
pointer alignment on the laptop before relying on fractional scaling.

### GNOME on the laptop and in the rehearsal guest

`fw13-gnome` and `vm-gnome` use the same [GNOME environment](environments/gnome.nix).
The usual `vm` target still uses Plasma. I can build both systems without
switching the machine I'm on.

```sh
nix build --no-link .#nixosConfigurations.vm.config.system.build.toplevel
nix build --no-link .#nixosConfigurations.vm-gnome.config.system.build.toplevel
```

The [GNOME module](modules/gnome.nix) uses GDM and dynamic workspaces.
It installs and enables Clipboard Indicator, AppIndicator support for
tray icons and Blur my Shell. Only clipboard favorites persist across
sessions. I set [GNOME Shell's animation duration factor](https://github.com/GNOME/gnome-shell/blob/51.1/js/ui/environment.js#L395-L400)
to 0.85. GNOME sets the cursor and icon themes to Adwaita because Plasma
can leave Breeze selected in the shared dconf settings.

All four desktops use `my.graphical.browser`. The browser check runs the
Home Manager activation code in a temporary home and asks GIO which
application handles HTML, HTTP and HTTPS. It also switches browsers
and checks that an unrelated URL handler survives.

GNOME applies the touchpad settings when the device declares a touchpad
and the AC idle suspend preference when it declares a battery. Plasma
also selects separate AC and battery performance profiles. GNOME installs
Kitty without assigning a launch shortcut.

### Trying Ghostty

I use Kitty by default. The [Ghostty build](environments/plasma-ghostty.nix)
pairs Plasma with Ghostty. I can also add it as a
[boot option](environments/boot-menu.nix) and keep Kitty as the default.

| Command | Effect |
| --- | --- |
| `nh os switch . -H fw13-ghostty` | Switch to Ghostty |
| `nh os switch . -H fw13` | Return to Plasma and Kitty with the usual LTS fallback |

## Storage and snapshots

**Formatting a disk with [Disko](https://github.com/nix-community/disko)
destroys its contents.** Check the target and your backups before a fresh
install. The laptop configuration already points at `/dev/nvme0n1`.
The VM uses `/dev/vda`. Before installing on the desktop, set
`disko.devices.disk.main.device` in [its device module](devices/framework-desktop.nix)
to the verified disk path. The shared default is a placeholder.

[storage.nix](modules/storage.nix) creates a 2 GiB EFI partition and
uses the rest of the disk for Btrfs inside LUKS. Swap uses zram.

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

### Snapshot exclusions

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

## Account and SSH

Set `my.identity` in [configuration.nix](configuration.nix) before installing.
The username is the login and Home Manager account. Git uses the name
and email for commits. All three values are public. Changing the username
later requires migrating the account and home directory.

Set login passwords separately. Back up existing dotfiles before the first
switch and check `git config --show-origin --get user.email` for conflicting
Git settings. I keep the backup hostname in `~/.config/personal/backup-host`
and manage `~/.ssh/config` by hand.

The [SSH server](modules/network.nix) accepts keys and the firewall opens
SSH only on the NetBird interface. Disabling NetBird disables the server.
Before relying on remote access, enroll the machine in NetBird, check the
peer policy and install an authorized public key for the regular account.
Root login over SSH is disabled.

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
guest discards its changes. The preview skips Btrfs snapshots and Flathub
setup. These settings apply only to the [QEMU preview](devices/qemu.nix).
The installed guest still requires a disk passphrase and a normal login.

## Install in a VM

I use [the VM target](devices/qemu.nix) in virt-manager to test the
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
  devices environments modules packages tests README.md /mnt/etc/nixos/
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
nix build --no-link .#checks.x86_64-linux.desktop-entries
nix build --no-link .#checks.x86_64-linux.preferences
nix build --no-link .#checks.x86_64-linux.workflows
nix build --no-link .#checks.x86_64-linux.local-inference
nix build --no-link .#checks.x86_64-linux.laptop
nix build --no-link .#checks.x86_64-linux.touchpad
nix eval --json .#nixosConfigurations.vm.config.my
nix eval --json .#nixosConfigurations.fw13.config.my
nix eval --json .#nixosConfigurations.fwdesktop.config.my
nix build --no-link .#checks.x86_64-linux.boot
nix build --no-link .#checks.x86_64-linux.browser-defaults
nix build --no-link .#checks.x86_64-linux.gnome
nix build --no-link .#checks.x86_64-linux.display-scale
nix build --no-link .#checks.x86_64-linux.secrets
nix build --no-link .#nixosConfigurations.fw13.config.system.build.toplevel
nix build --no-link .#nixosConfigurations.fwdesktop.config.system.build.toplevel
```

The [checks](tests/default.nix) also cover a desktop with a touchpad and
a battery-powered device without a touchpad or backlight control.
Run the full suite with `nix flake check`. To run the VM checks individually
on a KVM-capable builder, use

```sh
nix build --no-link -L .#checks.x86_64-linux.home-snapshot
nix build --no-link -L .#checks.x86_64-linux.install
```

The [installation test](tests/install.nix) uses Disko to format a disposable
disk and boot the installed system under UEFI. It checks LUKS, Btrfs mounts,
Home Manager activation, the snapshot timer and all three snapshot exclusions.
It uses a public test key, a shared Nix store and a text-mode boot. The
[manual rehearsal](#install-in-a-vm) also covers the passphrase prompt,
installer commands and graphical login.
