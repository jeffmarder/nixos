# nixos

All my machines, declared. NixOS + Home Manager, in plain NixOS modules.

| Host        | Machine                                          | Status         |
| ----------- | ------------------------------------------------ | -------------- |
| `vm`        | libvirt/QEMU guest, laptop stack minus GPU stuff | test bed       |
| `fw13`      | Framework 13, Ryzen AI 9 HX 370                  | replacing Arch |
| `fwdesktop` | Framework Desktop, Ryzen AI Max+ 395, 128 GB     | planned        |
| `family`    | shared family PC, currently Arch                 | planned        |

## How to read this repo

Start with a host. `hosts/fw13/default.nix` says everything about that machine:

```nix
imports = [
  ./hardware.nix
  ../../roles/laptop.nix
  ../../roles/framework.nix
  ../../users/jsm
  ../../roles/productivity.nix
  ../../roles/dev.nix
  ...
];
my.framework.chargeLimit = 80;   # + whatever is specific to this machine
```

Each import is a file path (`../..` is the top of the repo); a path that
doesn't exist is an error. Open the file to see what it brings. Every `.nix` file is an ordinary
NixOS module, the kind every NixOS example on the internet shows; nothing is
loaded that a host doesn't import (plus `base/`, which every host gets).

Four words:

- **base**: what every machine gets: Nix, boot, disk, network, the Plasma
  desktop, shell, updates. `base/`, one file per subject, listed in
  `base/default.nix`.
- **role**: something a machine is or is for. One file each in `roles/`:
  `laptop`, `framework`, `vm-guest`, `productivity`, `dev`, `gaming`, `ai`,
  `local-llm`, `media`, `secure-boot`.
- **user**: a person, with everything that's theirs. `users/<name>`.
- **host**: one machine. `hosts/<name>/`, listed in `flake.nix`.

Where does something come from? Search for it: `rg firefox` finds the file.
For an option set in several places, or by nixpkgs itself:

```sh
just why services.openssh.enable fw13   # which files set an option, final value
nix repl .#nixosConfigurations.fw13     # explore the evaluated config
```

## Layout

```
flake.nix          inputs, and the list of hosts
base/              every machine (default.nix lists its files)
roles/             one file per role
users/             people: jsm/ (me, my whole setup), guest.nix (template)
hosts/<name>/      default.nix (the machine) + hardware.nix
packages/          software nixpkgs doesn't have or needs fixing (an overlay: pkgs.<name>)
inventory.nix      what's on each machine as text: just show / compare / has
installer/         the installer ISO: build-iso.sh -> iso/ (git-ignored), install-host
config/            writable app configs, symlinked into ~/.config (nvim, zed)
secrets/           sops-encrypted secrets (see secrets/README.md)
justfile           everyday commands
```

Shell scripts are `.sh` files next to the module that installs them
(`installer/install.sh`, `packages/wait-for-repo.sh`), so they get
syntax highlighting and shellcheck like any script; Nix passes them their
settings as environment variables.

## How it fits together

- **Importing is enabling.** A host imports what it has; there are no
  `enable` flags for roles. Options (`my.*`) exist only for real per-host
  knobs: `my.disk.device`, `my.framework.chargeLimit`, `my.localLlm.backend`.
  Roles use `lib.mkDefault` for values a host may override.
- **System and home side by side.** A role or user file is a NixOS module
  that configures Home Manager too, so one file holds one subject:

  ```nix
  # roles/gaming.nix (excerpt)
  { pkgs, ... }:
  {
    programs.steam.enable = true;                  # the system
    environment.systemPackages = [ pkgs.mangohud ];
    home-manager.sharedModules = [ { ... } ];      # every user on the host
  }
  ```

  `home-manager.sharedModules` reaches everyone on the host;
  `home-manager.users.<name>` reaches one person.
- **flake.nix** builds each host from `base/` + `hosts/<name>/` and lets
  every module ask for `inputs` (`{ inputs, ... }:`). Every host runs the same
  nixpkgs: stable NixOS (26.11; security and bug fixes, a new release
  every May and November). A package wanted newer comes from unstable:
  `pkgs.unstable.<name>` instead of `pkgs.<name>`. Each host file ends with
  `system.stateVersion`: the release that machine was installed with, which
  stays put when the system moves to a newer one.

## Users

A user is a file or folder under `users/`, an ordinary NixOS module: the
account (`users.users.<name>`, in `wheel` if they're an admin), anything
system-side that's theirs, and their own Home Manager config
(`home-manager.users.<name>`). A host gets the person by importing their file.

- **Shared**: the Home Manager side of `base/` and the host's roles (shell,
  terminal, editors) applies to *everyone* on that host.
- **Theirs**: what's in their user file applies only to them, on every host
  they're on. Mine (`users/jsm/`): git identity, SSH hosts, apps, my whole
  Plasma setup (`plasma.nix`), my networks (Wi-Fi, ControlD, NetBird,
  Mullvad, Syncthing), the label printer, voice typing. They come with
  me to the family PC too, except Syncthing (see Security).

Per-host, per-person tweaks go in the host file, e.g.
`home-manager.users.jsm.services.syncthing.enable = false;`

New person: copy `users/guest.nix` to `users/alice.nix`, change the names,
`git add` it, then add `../../users/alice.nix` to the imports of the hosts
they use.

## Immutable vs. mutable config

- **Immutable** (Home Manager module, read-only in the Nix store): apps that only
  read config. zsh, starship, git, ssh, kitty, helix, mpv, direnv.
- **Managed but writable**: KDE via plasma-manager, per person. Declared keys
  are reapplied on every switch; anything else you change in System Settings
  sticks. The panel layout is the exception: it's rebuilt from the
  declaration when that changes.
- **Writable, tracked in git** (nvim, zed): apps that change their own
  settings. Their `~/.config/<app>` folder is a link to `config/<app>` in this
  repo, so the app saves its settings straight into the repo; `git status
  config/` shows what it changed: commit to keep it everywhere, `git checkout` to undo.
  To add an app: copy its `~/.config/<app>` folder to `config/<app>`, then add
  `my.mutableConfig.<app> = "config/<app>";` in the file that installs it
  (see `roles/dev.nix`).
- **Not managed**: browser profiles, IDE settings, Steam, app state. Back these up.

**Colors**: one scheme (Dracula) for kitty, Helix, bat, fzf, lazygit and the
starship prompt, set once in `base/theme.nix` with
[Stylix](https://github.com/nix-community/stylix). It's opt-in per app:
Plasma, SDDM and GTK/Qt apps keep Plasma's own look; Neovim (LazyVim)
picks its own colors. Without Stylix, the prompt falls back to the gruvbox
palette in `base/starship.toml`.

## Everyday

```sh
just switch          # build this machine's config, show what changes, apply it
just try             # same, but only until the next reboot; keep: switch, undo: revert
just revert          # undo a try (back to the saved system)
just rollback        # back to the previous generation
just diff fw13       # build any host and see what would change
just deploy fwdesktop # switch another machine over SSH (it builds; asks for its sudo password)
just vm fw13         # boot any host's config in a throwaway VM
```

These are thin wrappers around the standard tools, which work just as well:
`just switch` is `nh os switch .` (itself `nixos-rebuild switch --flake .`
plus a readable diff), `just try` is `nh os test .`, `just rollback` is
`sudo nixos-rebuild switch --rollback`. Anything that changes the system
asks for your sudo password.

What's on a machine, without reading Nix (computed from its real config, `inventory.nix`):

```sh
just show fw13            # accounts, open ports, services, apps, Flatpaks, packages, per person
just compare fw13 vm      # only the differences between two machines
just has steam            # which machines have it, and which file adds it
just why services.openssh.enable   # which files set an option, and its final value
```

Rolling back also works from the boot menu: pick an older generation.
Bare `just` lists every recipe.

Lost or broke a file in your home folder? Snapper snapshots `/home` hourly
(kept: 10 hourly, 7 daily, 4 weekly, 3 monthly); **Rewind** (app menu, or
right-click a file or folder in Dolphin) browses those versions and restores
one. My own app, packaged in `packages/rewind.nix`.

### Automatic updates

Every machine updates itself with NixOS's own `system.autoUpgrade`
(`base/updates.nix`). It builds **the `main` branch of this repo on
GitHub**, never what's in a checkout, so an uncommitted edit on one machine
can't reach the others.

- Every night around 04:00 (or at the next boot/wake if it was off), each
  machine fetches `main` and builds it; laptops only on AC power.
- The new system becomes the default for the **next boot**; nothing changes
  in a running session.
- If the build fails, nothing changes.
- `systemctl status nixos-upgrade` shows the last run, `journalctl -u
  nixos-upgrade` its log, `systemctl list-timers nixos-upgrade` the next
  run; `sudo systemctl start nixos-upgrade` runs it now.
- Change the time per host with `system.autoUpgrade.dates`, or turn updates
  off with `system.autoUpgrade.enable = false`.

### Send a change to every machine

1. Edit, then `just try` (until the next reboot) or `just switch`. This
   machine only.
2. `nix flake check` (formatting, lint, every host evaluates), commit.
3. `git push`. Every machine picks it up that night.

To undo a change everywhere: `git revert` it and push.

**Newer software** (nixpkgs and the other inputs) arrives only when
`flake.lock` changes; nothing does that automatically. Every week or two:

```sh
nix flake update     # move flake.lock to the newest nixpkgs etc.
just switch          # build it, look at the diff, live with it for a bit
git commit -am "Update flake inputs" && git push
```

### Add things

`just search obsidian` searches nixpkgs (the pinned version) and Flathub.

- **An app**: add its nixpkgs name (`just search`) to a package list, in
  the file for who should get it:
  - every machine: `environment.systemPackages` in `base/apps.nix`
  - machines with a role: the same list in `roles/<role>.nix`
  - one machine: `environment.systemPackages = [ pkgs.NAME ];` in
    `hosts/<name>/default.nix`
  - me only: `home.packages` in `users/jsm/apps.nix`

  A misspelled name fails the build. For a newer version than stable has:
  `unstable.NAME`. An app that Home Manager can also configure is turned on
  with `programs.<app>.enable` instead (kitty, helix, git).
- **A Flatpak** (only for what nixpkgs lacks): add it to
  `services.flatpak.packages` in the role it belongs to.
- **A role**: a new file in `roles/` (copy a small one, e.g.
  `roles/media.nix`), then add it to hosts' imports.
- **A person**: copy `users/guest.nix`, then add the file to hosts' imports.
- **A host**: copy a `hosts/<name>/` folder, set its disk, hardware and
  `system.stateVersion`, and add its name to the host list in `flake.nix`.

`git add` a new file before building: flakes only see files git knows about.

Before committing: `nix fmt` formats and lints (nixfmt; statix for
anti-patterns; deadnix for unused code). The linters fix what they find, so
look at `git diff` afterwards. `nix flake check` evaluates every host, checks
formatting and lint, and runs the VM test on a Linux builder with KVM.

## Help with the machine

For help with the computer ("add Obsidian", "why is the fan loud", "what
changed in last night's update?"), start your agent in this repo: `claude`
(or `codex`, `opencode`) in `~/nixos`. CLAUDE.md's "Helping with this
machine" tells it how to work: investigate first, change only through the
repo, build the change, and hand you the command to apply it (`just try` or
`just switch`: they need your sudo password, which an agent doesn't have).
Claude's permissions here are in
`.claude/settings.json`: it always asks before commit, push, `sudo`, `rm -rf`,
`git reset --hard`, and never reads SSH/GPG/sops keys or `.env` files.

Open problems go in the TODO list below, so every machine and agent sees them.

## Dev projects

Each project carries its own `flake.nix` with the tools it needs (a dev
shell), and direnv loads it on `cd` (nix-direnv, configured in
`base/shell.nix`, caches it). Nothing is installed system-wide; each project
pins its own versions in its `flake.lock`. Example: `~/Work/daedalus`.

```sh
# .envrc in the project (works on machines without Nix too)
if has nix; then
  use flake
fi
dotenv        # optional: load .env
```

The flake lists tools only (JDK, Node, uv, ...); dependencies stay with the
project's own lockfiles (deps.edn, pnpm-lock.yaml, uv.lock). `direnv allow`
once per project; `nix flake update` in the project bumps its tools.

## Disk encryption

Every real machine is encrypted (`base/disk.nix`): LUKS2 over the
whole root partition (system, `/home`, `/nix`, logs). Only the small boot
partition is plain, and there's no disk swap (zram only), so nothing
unencrypted ever reaches the disk. The `vm` host is the exception
(`my.disk.encrypt = false`, to keep test installs simple).

How a machine unlocks at boot:

| Method | Day to day | Use on |
| --- | --- | --- |
| Passphrase (set during install) | type it at every boot (graphical prompt) | always kept as the fallback |
| TPM2 + PIN | short PIN; the TPM locks out guessing | fw13 |
| TPM2 only | no prompt, straight to the login screen | fwdesktop (also makes remote reboots work) |
| Recovery key | only if TPM unlock breaks | every machine, stored in 1Password |

TPM unlock is bound to Secure Boot (PCR 7): firmware updates don't break it,
but booting anything unsigned falls back to the passphrase. TPM-only unlock
keeps a pulled disk locked, but someone holding the whole machine has known
ways in (e.g. swapping in a fake root partition the TPM unlocks for). That's
acceptable for a desktop at home, not for a laptop, hence the PIN on fw13. So per machine,
in this order:

1. Install (disko asks for the passphrase).
2. Turn on Secure Boot (`roles/secure-boot.nix`).
3. `just recovery-key`: it's printed once; put it in 1Password.
4. `just enroll-tpm pin` (laptop) or `just enroll-tpm` (desktop).

`just encryption-status` lists what's enrolled. Re-running `just enroll-tpm`
replaces the old TPM enrollment.

## Security

What protects what, so the trade-offs are choices, not accidents:

- **Disk**: encrypted everywhere (above). Until Secure Boot is on, someone
  with the machine could tamper with the plain boot partition and catch the
  passphrase; Secure Boot is phase 2 of every install.
- **Boot**: the boot menu can't edit the kernel command line (that would be
  a root shell for anyone at the keyboard).
- **Network**: inbound is closed by default. SSH is key-only, admins only,
  no root. Its port is open to every network only on fwdesktop and vm,
  where fail2ban bans addresses that keep failing (never NetBird
  addresses); fw13 accepts SSH over NetBird only. Local AI (Ollama, Open WebUI) is
  reachable only over NetBird. Syncthing's port is open, but only devices I
  approve can connect. Its web page has no password, so it's off on the
  family PC, where other people log in.
- **Root** has no password and can't log in, locally or over SSH; admins
  use sudo.
- **Admins** change the system with sudo and their password; nothing
  applies a config without it. Nix trusts only root and nobody is in
  `podman`, with one exception: on hosts with the `dev` role, admins are in
  `libvirtd` (for VMs without a password prompt), which is root-equivalent.
- **Everyone else** (family, guest): no admin rights, can't apply, can't sudo.
- **Updates**: every machine builds whatever is on the `main` branch on
  GitHub, so pushing there is root on all of them. Protect the GitHub
  account like a root password (2FA, SSH keys). `system.autoUpgrade`
  doesn't check commit signatures, so this is the trust the setup rests on.
- **Software comes from**: nixpkgs, the flake inputs pinned in `flake.lock`,
  and the binary caches in `nix.settings` (cache.nixos.org; numtide's on
  hosts with the `ai` role). A cache's key can vouch for any package, so each
  one is trusted like nixpkgs itself.
- **Agents** (Claude Code): `.claude/settings.json` lets them read, build
  a change; commits, pushes, sudo and fetching web pages ask me first, and
  applying a change needs my sudo password.

## Installing

How it works: boot this repo's installer ISO and run `sudo install-host`. It
asks which host this machine is, then:

1. **disko** reads the host's disk layout from this flake
   (`base/disk.nix`), then wipes, partitions, encrypts, formats and mounts
   the disk at `/mnt`.
2. **nixos-install** builds the host's whole config (system + Home Manager)
   onto `/mnt`, including the bootloader.
3. It asks for jsm's login password, then you reboot into the finished
   system. Other accounts start locked until an admin runs `sudo passwd NAME`.

### The installer ISO

```sh
installer/build-iso.sh       # or: just iso. Writes iso/nixos-installer-<commit>.iso
```

- `iso/` is git-ignored. The ISO holds a copy of this repo (tracked files,
  with any uncommitted edits) and my public SSH key. Secrets stay encrypted.
- Works with Nix or, without it (Gentoo, Arch), with podman.
- It carries the repo as it was when built. Rebuild it to install newer
  config, or edit the copy on the running stick (`/tmp/nixos`) before
  installing.
- Write it to a USB stick with ISO Image Writer (erases the stick).

On the stick: connect (Wi-Fi: `nmtui`), then `sudo install-host`. It lists
the hosts, shows the disk it will erase, and wants the host name typed to go
ahead; disko asks for the disk passphrase (what you type at every boot).
To drive it from another machine instead: `ssh nixos@<address>` (my key works).

If the install stops partway (download error, power), fix the cause and
resume without wiping:

```sh
sudo disko --mode mount --flake path:/tmp/nixos#<host>
sudo nixos-install --flake path:/tmp/nixos#<host> --no-root-passwd
sudo nixos-enter --root /mnt -- /nix/var/nix/profiles/system/sw/bin/passwd jsm
```

### Trying it in a VM (host `vm`)

**1. Create the VM** (virt-manager on the current machine):

- New VM → local install media → the installer ISO (`iso/`).
- Memory 8192 MB, 4 CPUs. Disk: **80 GB**, the config expects it at `/dev/vda`.
- Tick **Customize configuration before install**, then:
  - Overview → Firmware: **UEFI** (the plain `OVMF_CODE` one, *not* `secboot`;
    systemd-boot isn't signed until Secure Boot is set up).
  - Disk → bus **VirtIO** (that's what makes it `/dev/vda`).
  - Video → **Virtio**. Optional: Display Spice → OpenGL on, Listen type None,
    for smoother Plasma.
- Begin installation.

**2. Install**: `sudo install-host`, pick `vm`, then `sudo poweroff`.

**3. First boot**: remove the ISO (VM details → SATA CDROM → disconnect), start
the VM, and log in as `jsm` with the password set during installation.

**4. Put the repo where the config expects it**: `~/nixos` (`my.flakePath`,
used by `nh` and the writable nvim/zed configs):

```sh
git clone https://github.com/jeffmarder/nixos ~/nixos
```

**5. Look around and make a change**, in the VM:

```sh
cd ~/nixos
# edit something (e.g. add a package to a role), then:
just switch                  # shows the diff, applies it
```

Roll back any time: pick an older generation in the boot menu.

Optional rehearsals: pass the label printer through (VM details → Add Hardware
→ USB Host Device) and print a test label; set up secrets with the VM's host
key (`secrets/README.md`); try `secure-boot` with the `secboot` firmware.

### Real hardware (fw13, fwdesktop)

Same flow, booted from a USB stick, with these differences:

- A new machine, or one with more than one disk slot: before
  `install-host`, set `my.disk.device` to its `/dev/disk/by-id/...` path
  (`ls -l /dev/disk/by-id/`; fw13 has one slot and keeps `/dev/nvme0n1`), and
  paste the useful parts of
  `nixos-generate-config --no-filesystems --show-hardware-config` into the
  host's `hardware.nix`: in the repo before building the ISO, or in
  `/tmp/nixos` on the stick (then copy them back into the repo and commit;
  the stick forgets them).
- Back up the old system first: disko destroys the disk.
- After first boot: copy `~/.ssh` (my keys, incl. the one rsync.net/Vorta
  uses) to the new machine, then `just register-host`: the machine can read
  secrets, and the declared Wi-Fi takes over.
- Then Secure Boot, a recovery key and TPM unlock, in that order (see Disk
  encryption above).

`nix flake check` also runs a VM test (Linux with KVM): `machine-policy`
(admin and guest rights, SSH exposure, laptop power, Home Manager). Alone:
`nix build .#checks.x86_64-linux.machine-policy`.

## Open TODOs

- [ ] Automatic updates: after the first install, check `systemctl status nixos-upgrade` the next morning
- [ ] Move to NixOS 27.05 before 26.11 support ends (2027-06-30): change the three `26.11`s in `flake.nix` (nixpkgs, home-manager, stylix; not `system.stateVersion` in the host files), `nix flake update`, build, try, commit, push
- [ ] `my.disk.device`: `/dev/disk/by-id/...` on machines with more than one disk slot (fwdesktop; family?). fw13 keeps `/dev/nvme0n1` (one slot)
- [x] Wi-Fi: Lucky and TCC (WPA3) declared in `users/jsm/network.nix`, both via ControlD; passwords in secrets (2026-11-29)
- [ ] Secrets: decide whether account passwords move into sops (then `passwd` changes get reset on switch)
- [ ] Secure Boot + TPM2 on fw13 and fwdesktop
- [x] Brother QL-1100 label printer: packaged + CUPS queue (users/jsm/label-printer.nix)
- [ ] Label printer: set `my.labelPrinter.deviceUri` if `lpinfo -v` shows a serial-specific URI
- [ ] family: hardware (`fastfetch`), disk, real accounts for family members
- [x] Plasma: panels, and my one custom shortcut (Alt = Vocalinux toggle), are in `users/jsm/plasma.nix` (2026-11-29)
- [ ] fwdesktop: verify ROCm on gfx1151 vs. Vulkan; remote builder + binary cache for fw13
