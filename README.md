# My NixOS configuration

I use one [configuration](configuration.nix) on a Framework 13, a Framework
Desktop and a QEMU guest. All three use Plasma, Kitty, Zsh and Helix by
default.

[Philosophy](#philosophy) · [How it works](#how-it-works) ·
[Where things are](#where-things-are) · [Conventions](#conventions) ·
[Reminders](#reminders) · [More detail](#more-detail)

## Philosophy

I keep three things separate.

- **What I want.** I want tap-to-click off on every touchpad I use. I set
  that once in [configuration.nix](configuration.nix).
- **What my hardware supports.** The [Framework 13 device file](devices/framework-13.nix)
  identifies the built-in touchpad. Its identifier stays with the laptop.
- **How my chosen software implements it.** [Plasma](modules/plasma.nix)
  writes `TapToClick` for that particular touchpad in `kcminputrc`.
  [GNOME](modules/gnome.nix) sets `tap-to-click` for touchpads in dconf.

If I replace the laptop, I still want tap-to-click off. If I switch
desktops, it's still the same touchpad. If I change my mind, I edit
one line and the change follows me across all four desktops.

Someone who knows NixOS should already know how to use this system.
I build it from the mechanisms NixOS and Home Manager already provide.
Before adding one of my own, I ask what it lets me express that the
existing tools can't express clearly. If I can't say, I leave it out.

## How it works

For each build, the [flake](flake.nix) combines three modules.

| Part | What it holds | Example |
| --- | --- | --- |
| [configuration.nix](configuration.nix) | The account, Home Manager, shared programs and my preferences | `my.touchpad.tapToClick = false` |
| A [device](devices/) | Its ID, hardware module, disk and capabilities | `my.device.capabilities.battery = true` |
| An [environment](environments/) | A desktop module, a terminal module and a tag | Plasma with Kitty, tagged `plasma` |

Each pairing is a flake output. The device ID is the hostname, so a device
keeps its hostname when I change desktops.

| Device | Plasma with Kitty | Other builds |
| --- | --- | --- |
| [Framework 13](devices/framework-13.nix) | `fw13` or `fw13-plasma` | `fw13-gnome`, `fw13-cosmic`, `fw13-hyprland`, `fw13-ghostty`, `fw13-boot-menu` |
| [Framework Desktop](devices/framework-desktop.nix) | `fwdesktop` or `fwdesktop-plasma` | `fwdesktop-boot-menu` |
| [QEMU guest](devices/qemu.nix) | `vm` or `vm-plasma` | `vm-gnome` |

Preferences live under `my.*` as typed options. A desktop module reads
the preference and the device's capabilities and writes the setting in
its own format. When a device lacks the hardware, the setting is skipped:
no touchpad settings without a touchpad, no power profiles without a
battery, no local inference without Vulkan support.

The QEMU guest is a rehearsal for the install and for trying desktops.
The flake passes `rehearsal = true` to it, and
[configuration.nix](configuration.nix) leaves gaming and VM hosting out.

[Home Manager](https://github.com/nix-community/home-manager) runs as part
of the NixOS switch. There is no separate home rebuild.

## Where things are

```
flake.nix            inputs and the list of builds
configuration.nix    imports, the account and every my.* preference
devices/             one file per machine
environments/        desktop and terminal pairings, and the boot menu
modules/             everything else, one topic per file
packages/            my own packages
tests/               flake checks and shell tests
docs/                longer write-ups
```

| To change | Start here |
| --- | --- |
| A preference such as touchpad, power, browser, font size or display scale | [configuration.nix](configuration.nix) |
| Shell, editor or Git | [core.nix](modules/core.nix), [helix.toml](modules/helix.toml) |
| Browser, fonts, audio or Flatpaks | [graphical.nix](modules/graphical.nix) |
| A desktop | [plasma.nix](modules/plasma.nix), [gnome.nix](modules/gnome.nix), [cosmic.nix](modules/cosmic.nix), [hyprland.nix](modules/hyprland.nix) |
| A terminal | [kitty.nix](modules/kitty.nix), [ghostty.nix](modules/ghostty.nix) |
| Development tools and containers | [development.nix](modules/development.nix) |
| Desktop applications | [productivity.nix](modules/productivity.nix), [media.nix](modules/media.nix) |
| Games, VM hosting | [gaming.nix](modules/gaming.nix), [virtualization.nix](modules/virtualization.nix) |
| Ollama and llama.cpp | [local-inference.nix](modules/local-inference.nix) |
| Networking, VPN or SSH access | [network.nix](modules/network.nix) |
| Kernel, boot or disk layout | [boot.nix](modules/boot.nix), [storage.nix](modules/storage.nix) |
| Home snapshots | [snapshots.nix](modules/snapshots.nix) |
| What a device can declare | [device.nix](modules/device.nix) |

I use two of my own applications here. Dotwork is a QR code designer,
installed in [media.nix](modules/media.nix). Rewind browses and restores
files from home snapshots, set up in [snapshots.nix](modules/snapshots.nix).
[packages/](packages/) also holds `wait-for-repo`, a small script I use
with Vorta.

To see the final value of a setting and the file that supplied it, I ask
`config` and then `options`.

```sh
nix eval --raw .#nixosConfigurations.fw13-ghostty.config.my.terminal.command
nix eval --json .#nixosConfigurations.fw13-ghostty.options.my.terminal.command.definitionsWithLocations
```

## Conventions

- **Preferences are set once.** Every `my.*` value is assigned in
  [configuration.nix](configuration.nix). When a value differs by device,
  the condition sits next to the choice, as `my.display.scale` does.
- **Devices state facts.** A device file says what the hardware is and
  can do. It holds no preferences. Every option a device can declare is in
  [device.nix](modules/device.nix).
- **An import for a set, an option for a shared value.** When I want a
  whole group of tools, I write a module and import it, like
  [gaming.nix](modules/gaming.nix). Removing the import removes the group.
  When several programs share one value, like the terminal font size,
  I add a typed option under `my`.
- **One program, one place.** The NixOS and Home Manager settings for a
  program sit together in the same module.
- **Packages are installed system-wide.** A program is either an entry in
  `environment.systemPackages` or a Home Manager `programs` block that
  configures it and installs it. There are no `home.packages` lists.
- **An environment is a pairing.** Each file in [environments/](environments/)
  imports one desktop and one terminal and sets one tag. The tag shows up
  in the generation name, such as `plasma-ghostty`.
- **Scripts and data stay in their own files.** Shell, Lua and TOML sit
  beside the module that uses them, so they can be read and tested alone.
- **Inputs follow one nixpkgs.** Flake inputs that take nixpkgs use mine.
- **Nothing secret or personal in the store or in Git.** The Nix store is
  readable by local users. Keys, tokens and private host names stay outside the
  checkout.
- **A new file needs `git add` before Nix can see it.** The flake only
  evaluates tracked files.

## Reminders

### Rebuild

```sh
nh os switch . -H fw13        # build, activate and make it the boot default
nh os boot . -H fw13          # use it from the next boot
nh os build . -H fw13         # build only
```

`nixos-version --configuration-revision` prints the commit of the running
system. A `-dirty` suffix means the build included uncommitted changes.
Without `nh`, use `nix run .#nh -- os switch . -H fw13`.

### Changing the configuration

**Add a package.** Add its name to the `environment.systemPackages` list in
the module that fits, usually [development.nix](modules/development.nix),
[productivity.nix](modules/productivity.nix) or [media.nix](modules/media.nix).
To find the package that provides a command:

```sh
nix-locate --whole-name --at-root '/bin/rg'
```

**Add a Flatpak.** Add its application ID to `services.flatpak.packages`
in [graphical.nix](modules/graphical.nix).
[nix-flatpak](https://github.com/gmodena/nix-flatpak) installs it from
Flathub when the system is activated. Removing the ID uninstalls it.
Flatpaks I install by hand with `flatpak install` are left alone.

```nix
services.flatpak.packages = [ "org.example.App" ];
```

**Add a program with settings.** Use its Home Manager module inside the
`home-manager.users` block of the module that fits. The `programs.kitty`
block in [kitty.nix](modules/kitty.nix) is a short example.

**Add a shared preference.** Declare a typed option under `options.my` in
the module that owns the topic, set it in the `my` block of
[configuration.nix](configuration.nix), and read `config.my.…` wherever a
program needs it. `my.terminal.font.size` is the model: declared in
[graphical.nix](modules/graphical.nix), read by Kitty and Ghostty. Check
the result before rebuilding:

```sh
nix eval .#nixosConfigurations.fw13.config.my.terminal.font.size
```

**Add a device.** Create a file in [devices/](devices/) that sets
`my.device.id`, the disk in `disko.devices.disk.main.device` and whatever
it supports from [device.nix](modules/device.nix). In [flake.nix](flake.nix),
add a `build { device = …; }` line and the outputs for it. Add a display
scale for the new ID in [configuration.nix](configuration.nix) if it
needs one.

**Add an environment.** Create a file in [environments/](environments/)
that imports a desktop module and a terminal module and sets
`system.nixos.tags`. Add an output in [flake.nix](flake.nix). To offer it
at boot, add an entry in [boot-menu.nix](environments/boot-menu.nix).

### Trying things safely

**Preview a desktop in a disposable VM.** Nothing on the host changes, and
shutting down the guest discards everything.

```sh
nix build .#nixosConfigurations.vm-gnome.config.system.build.vm
./result/bin/run-vm-vm
```

**Try another desktop on real hardware.** This adds GNOME, COSMIC, Hyprland
and Ghostty entries to the next boot menu. They share one home directory.
`nh os boot . -H fw13` goes back to the usual entries.

```sh
nh os boot . -H fw13-boot-menu       # or fwdesktop-boot-menu
```

**Build without switching.**

```sh
nix build --no-link .#nixosConfigurations.fw13-gnome.config.system.build.toplevel
```

**Run the checks.** The full suite includes two VM tests and needs KVM.

```sh
nix flake check
nix build --no-link .#checks.x86_64-linux.preferences    # one check
```

### Recovery and upkeep

**Boot an earlier system.** Pick an older generation in systemd-boot.
The boot menu keeps 15. Each generation also has an `(lts)` entry with
the LTS kernel, a text unlock prompt and the kernel's default scheduler.
`nh os rollback` returns to the previous generation.

**Restore a file from a home snapshot.** Open Rewind, or copy the file
out of a snapshot by hand. Snapshots cover `/home` only.

```sh
snapper -c home list
ls /home/.snapshots/<number>/snapshot/
```

**Clean up.** `nh clean` runs weekly. It keeps the last ten generations
and anything from the past week, then collects garbage. To run it now:

```sh
nh clean all --keep 10 --keep-since 7d
```

**Start Ollama.** It never starts on its own.

```sh
sudo systemctl start ollama
```

**Edit or use secrets.** The second command runs with every variable in
the file set.

```sh
sops edit ~/.config/personal/environment.enc.yaml
with-secrets 'test -n "$EXAMPLE_TOKEN" && echo available'
```

**Run a prebuilt binary.** Wheels from uv, npm binaries and downloaded
tools run as they are, because [nix-ld](https://github.com/nix-community/nix-ld)
provides the loader and common libraries they expect. If one reports a
missing library, add the package to `programs.nix-ld.libraries` in
[configuration.nix](configuration.nix).

## More detail

| Topic | Where |
| --- | --- |
| Kernels, the boot menu, Hyprland shortcuts, GNOME, Ghostty, local inference | [docs/desktops.md](docs/desktops.md) |
| Disk layout, Btrfs subvolumes, snapshot retention and exclusions | [docs/storage.md](docs/storage.md) |
| Account settings, SSH access and private environment variables | [docs/account.md](docs/account.md) |
| Previewing a desktop and rehearsing the encrypted install in a VM | [docs/install.md](docs/install.md) |
| Every check and how to run it | [docs/checks.md](docs/checks.md) |

If you're using this as a starting point, review
[the account settings](docs/account.md) and
[the target disk](docs/storage.md) first. Formatting a disk with Disko
destroys its contents.
