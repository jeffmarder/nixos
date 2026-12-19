# Hardware, boot and desktops

Both machines use [nixos-hardware](https://github.com/NixOS/nixos-hardware).
The [laptop](../devices/framework-13.nix) has a
fingerprint reader and separate power profiles for AC and battery.
I choose 170% scaling for its internal display and 200% for the desktop
in `my.display.scale` in [configuration.nix](../configuration.nix). The device
files identify the displays by connector or resolution. At Plasma login,
the [display script](../modules/display.sh) applies the scale only if exactly
one active screen matches. [Hyprland](#hyprland) uses its own monitor rule.

I set `my.localInference.enable` once in [configuration.nix](../configuration.nix).
[Ollama and llama.cpp](../modules/local-inference.nix) run on every device
that declares Vulkan inference support, which is both Frameworks and not
the QEMU guest. Ollama listens on localhost and leaves the firewall alone.
It never starts on its own. I start it with `sudo systemctl start ollama`
and it stays up until I stop it or reboot.

I can see what I requested, which devices report support and where
Ollama is enabled with

```sh
nix eval --offline --json .#nixosConfigurations --apply '
  builtins.mapAttrs (_: system: let c = system.config; in {
    requested = c.my.localInference.enable;
    supported = c.my.device.capabilities.vulkanInference;
    enabled = c.services.ollama.enable;
  })'
```

Each standalone build has two kernel choices per generation.

| systemd-boot entry | Kernel | Scheduler | Disk unlock |
| --- | --- | --- | --- |
| Default | Latest stable in the pinned nixpkgs | LAVD | Plymouth |
| `(lts)` | LTS | Kernel default | Text prompt |

I enabled Plymouth after the laptop switched graphics drivers halfway
through the disk password prompt. The screen would flash and the cursor
would jump. The default `bgrt` theme fixed that for me.

## Trying another environment at boot

On either Framework I can add [boot entries](../environments/boot-menu.nix)
to the next boot menu without switching the running session.

```sh
nh os boot . -H fw13-boot-menu       # or fwdesktop-boot-menu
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
`nh os boot . -H fw13` (or `fwdesktop`) restores the usual two entries for the next
generation. Earlier generations keep their own entries.

The terminal column shows my configured terminal. COSMIC also ships its
own terminal. The [COSMIC module](../modules/cosmic.nix) uses its own greeter
and applies my touchpad preferences.

## Hyprland

I use Super + Return for a terminal and Super + Space for the app launcher.
The [Hyprland module](../modules/hyprland.nix) sets up SDDM, Waybar, Fuzzel,
Mako notifications and Hyprlock. The bar and [wallpaper](../modules/night-ridge.svg)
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

The [Lua configuration](../modules/hyprland.lua) has the window and media
bindings. On the laptop I use a three-finger horizontal swipe for workspaces.
The internal display uses the requested scale with Hyprland's scale checks
disabled. External displays use automatic scaling. Check sharpness and
pointer alignment on the laptop before relying on fractional scaling.

## GNOME on the laptop and in the rehearsal guest

`fw13-gnome` and `vm-gnome` use the same [GNOME environment](../environments/gnome.nix).
The usual `vm` target still uses Plasma. I can build both systems without
switching the machine I'm on.

```sh
nix build --no-link .#nixosConfigurations.vm.config.system.build.toplevel
nix build --no-link .#nixosConfigurations.vm-gnome.config.system.build.toplevel
```

The [GNOME module](../modules/gnome.nix) uses GDM and dynamic workspaces.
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

## Trying Ghostty

I use Kitty by default. The [Ghostty build](../environments/plasma-ghostty.nix)
pairs Plasma with Ghostty. I can also add it as a
[boot option](../environments/boot-menu.nix) and keep Kitty as the default.

| Command | Effect |
| --- | --- |
| `nh os switch . -H fw13-ghostty` | Switch to Ghostty |
| `nh os switch . -H fw13` | Return to Plasma and Kitty with the usual LTS fallback |

