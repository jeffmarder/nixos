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
imports = with roles; [
  ./hardware.nix
  laptop          # roles/laptop.nix
  framework
  users.jsm       # users/jsm/
  productivity
  dev
  ...
];
my.framework.chargeLimit = 80;   # + whatever is specific to this machine
```

`roles.<name>` is `roles/<name>.nix` and `users.<name>` is `users/<name>`
(`flake.nix` hands every host both sets), so a misspelled name is an error,
not a silently wrong path. Open the file to see what it brings. Every `.nix` file is an ordinary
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
just repl fw13                          # explore the evaluated config
```

## Layout

```
flake.nix          inputs, and the list of hosts
base/              every machine (default.nix lists its files)
  updates/         nightly updates, publish; try/switch/revert/rollback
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
(`base/updates/auto-upgrade.sh`, ...), so they get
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
- **flake.nix** builds each host from `base/` + `hosts/<name>/` and passes
  every module `inputs`, `roles` and `users` (`{ inputs, roles, ... }:`). Every host runs the same
  nixpkgs: stable NixOS (26.11; security and bug fixes, a new release
  every May and November). A package wanted newer comes from unstable:
  `pkgs.unstable.<name>` instead of `pkgs.<name>`.

## Users

A user is a file or folder under `users/`, an ordinary NixOS module: the
account (`users.users.<name>`, in `wheel` if they're an admin), anything
system-side that's theirs, and their own Home Manager config
(`home-manager.users.<name>`). A host gets the person by importing `users.<name>`.

- **Shared**: the Home Manager side of `base/` and the host's roles (shell,
  terminal, editors) applies to *everyone* on that host.
- **Theirs**: what's in their user file applies only to them, on every host
  they're on. Mine (`users/jsm/`): git identity, SSH hosts, apps, my whole
  Plasma setup (`plasma.nix`), my networks (Wi-Fi, ControlD, NetBird,
  Mullvad, Syncthing), the label printer, voice typing. They come with
  me to the family PC too, except Syncthing (see Security).

Per-host, per-person tweaks go in the host file, e.g.
`home-manager.users.jsm.services.syncthing.enable = false;`

New person: `just new-user alice "Alice Smith"`, then add `users.alice` to
the hosts they use.

## Immutable vs. mutable config

- **Immutable** (Home Manager module, read-only in the Nix store): apps that only
  read config. zsh, starship, git, ssh, kitty, helix, mpv, direnv.
- **Managed but writable**: KDE via plasma-manager, per person. Declared keys
  are reapplied on every switch; anything else you change in System Settings
  sticks. The panel layout is the exception: it's rebuilt from the
  declaration when that changes.
- **Writable, tracked in git** (nvim, zed): apps that change their own
  settings. Their `~/.config/<app>` folder is a link to `config/<app>` in this
  repo, so the app saves its settings straight into the repo; `just drift`
  shows what it changed: commit to keep it everywhere, `git checkout` to undo.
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
just switch          # apply this machine's config (shows a diff first)
just try             # activate it only until the next reboot; keep: switch, undo: revert
just revert          # undo a try (back to the saved system)
just rollback        # back to the previous generation
just diff fw13       # build any host and see what would change
just update          # get the published version now (ready at next restart)
just update-status   # automatic updates: last run, restart pending?, next run
just deploy fwdesktop # switch another machine over SSH (it builds; asks for its sudo password)
just vm fw13         # boot any host's config in a throwaway VM
```

What's on a machine, without reading Nix (computed from its real config, `inventory.nix`):

```sh
just show fw13            # accounts, open ports, services, apps, Flatpaks, packages, per person
just compare fw13 vm      # only the differences between two machines
just has steam            # which machines have it, and which file adds it
just why services.openssh.enable   # which files set an option, and its final value
```

switch/try/revert/rollback need no password for an admin at the keyboard
(`base/updates`; see Security).
Rolling back also works from the boot menu: pick an older generation.
Bare `just` lists every recipe.

Lost or broke a file in your home folder? Snapper snapshots `/home` hourly
(kept: 10 hourly, 7 daily, 4 weekly, 3 monthly); **Rewind** (app menu, or
right-click a file or folder in Dolphin) browses those versions and restores
one. My own app, packaged in `packages/rewind.nix`.

### Automatic updates

Every machine updates itself like a Chromebook (`base/updates`). It runs
**what's on the `published` branch on GitHub**, never what's in a checkout,
so a half-finished edit on one machine can't reach the others.

- Every night around 04:00 (or at the next boot/wake if it was off), each
  machine fetches `published` and builds it, at idle priority, on AC power
  only for laptops. `just update` does the same now.
- The new system becomes the default for the **next boot**; nothing changes
  in a running session. A notification says "Restart to finish updating".
- If the build fails, nothing changes (admins get a notification).
- `just update-status` shows what's running, what's waiting for the next
  boot, the last run and the next one (`just update-status online` also asks
  GitHub what's published).
- Rolled back a nightly update (`just rollback`, or the boot menu)? That
  version isn't staged again; the next published commit is.
- During a `just try` the nightly run waits, so it can't undercut the trial.

Newer nixpkgs and other inputs come from one machine: once a week the
Framework Desktop runs `just refresh` for me (`nixos-publish-inputs`, a
timer in my session; `journalctl --user -u nixos-publish-inputs`). It
updates `flake.lock` in a throwaway clone of `published`, checks every host
and publishes the result. Until that machine exists, run `just refresh` by
hand now and then. Change the time per host with `my.autoUpgrade.dates`, or
turn updates off with `my.autoUpgrade.enable = false`.

### Publish a change

1. Edit, then `just try` (until the next reboot) or `just switch`. This
   machine only.
2. Commit as usual.
3. `just publish` (or `just publish vm` to also fully build the `vm` host).
   It merges in what's already published (usually the weekly input update),
   checks every host's configuration, shows what changes and asks. Then every
   machine picks it up that night.

If the merge has conflicts, `just publish` stops in an ordinary Git merge:
fix the files, commit, run `just publish` again. If a host doesn't check
out, nothing is published. To undo a change everywhere: `git revert` it
and publish.

### Add things

```sh
just search obsidian             # nixpkgs (pinned) + Flathub
just new-role music "Music production"
just new-user alice "Alice Smith"
just new-host laptop2
```

- **An app**: `just add NAME SCOPE` (or `just remove`). SCOPE is `base`
  (every machine), `role/dev` (any role with a `.packages` list),
  `user/jsm` (me only) or `host/NAME` (one machine). The lists are plain
  text, one nixpkgs name per line (`kdePackages.kate`, `unstable.NAME`); a
  misspelled name fails the build and names the file and line. Apps that need
  settings or overrides (Vivaldi, Steam) stay in the role's `.nix` file.
- **A Flatpak** (only for what nixpkgs lacks): add it to
  `services.flatpak.packages` in the role it belongs to.
- **A role**: `just new-role`, then add its name to hosts' imports.
- **A person**: `just new-user`, then add `users.<name>` to hosts' imports.
- **A host**: `just new-host`, then add it to the host table in `flake.nix`.

The `new-*` recipes stage the new file: flakes only see files git knows about.

Before committing: `just fmt` formats and lints (nixfmt; statix for
anti-patterns; deadnix for unused code). The linters fix what they find, so
look at `git diff` afterwards. `just check` evaluates every host, checks formatting
and lint, and runs the behavioral VM tests on a Linux builder with KVM.

## Help with the machine

For help with the computer ("add Obsidian", "why is the fan loud", "what
changed in last night's update?"), start your agent in this repo: `claude`
(or `codex`, `opencode`) in `~/nixos`. CLAUDE.md's "Helping with this
machine" tells it how to work: investigate first, change only through the
repo, try anything risky and ask "keep it?". It applies changes itself,
passwordless but narrow: `just try|switch|revert|rollback` start four
system units that only activate a system already built from `~/nixos`
(`base/updates`), and a polkit rule allows exactly those for admins logged
in locally. If one fails, it prints the unit's log. Claude's permissions here are in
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
  no root, and its port is open only on fwdesktop and vm, where fail2ban
  bans addresses that keep failing (never NetBird addresses). Local AI (Ollama, Open WebUI) is
  reachable only over NetBird. Syncthing's port is open, but only devices I
  approve can connect. Its web page has no password, so it's off on the
  family PC, where other people log in.
- **Root** has no password and can't log in, locally or over SSH; admins
  use sudo.
- **My account is effectively root on my own machines**, on purpose (like
  passwordless sudo): at the keyboard an admin applies `~/nixos` without a
  password, so whatever can edit that repo can change the system; every
  change is a git diff and undoable from the boot menu. Over SSH, root takes
  the sudo password (the no-password rule is local only, Nix trusts only
  root, nobody is in `podman`), with one exception: on hosts with the `dev`
  role, admins are in `libvirtd` (for VMs without a password prompt), which
  is root-equivalent.
- **Everyone else** (family, guest): no admin rights, can't apply, can't sudo.
- **Updates**: every machine builds whatever is on the `published` branch
  on GitHub, so pushing there is root on all of them. Protect the GitHub
  account like a root password (2FA, SSH keys).
- **Software comes from**: nixpkgs, the flake inputs pinned in `flake.lock`,
  and the binary caches in `nix.settings` (cache.nixos.org; numtide's on
  hosts with the `ai` role). A cache's key can vouch for any package, so each
  one is trusted like nixpkgs itself.
- **Agents** (Claude Code): `.claude/settings.json` lets them read, build
  and revert a try; applying a change (try, apply, rollback), commits,
  pushes, sudo and fetching web pages ask me first.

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

`just check` also runs two VM tests (Linux with KVM): `machine-policy`
(admin and guest rights, SSH exposure, laptop power, Home Manager) and
`published-updates` (nightly staging, try/switch/revert/rollback, a failed
update, booting the staged system). One alone:
`nix build .#checks.x86_64-linux.published-updates`. `just publish` itself
is tested by `bash base/updates/test-publish.sh` (in `nix develop`).

## Open TODOs

- [ ] Automatic updates need a `published` branch: run `just publish` once, then check
  `just update` + `just update-status` on each machine. When fwdesktop is up: check its weekly
  `nixos-publish-inputs` can push to GitHub without a prompt (SSH key, no passphrase prompt)

- [ ] Updates: have machines refuse a `published` commit I didn't sign (git verify-commit
  in `base/updates/build-published.sh`), so a GitHub compromise alone can't take them over
- [ ] Move to NixOS 27.05 before 26.11 support ends (2027-06-30): change the three `26.11`s in `flake.nix` (nixpkgs, home-manager, stylix), `nix flake update`, build, try, `just publish`
- [ ] `my.disk.device`: `/dev/disk/by-id/...` on machines with more than one disk slot (fwdesktop; family?). fw13 keeps `/dev/nvme0n1` (one slot)
- [x] Wi-Fi: Lucky and TCC (WPA3) declared in `users/jsm/network.nix`, both via ControlD; passwords in secrets (2026-11-29)
- [ ] Secrets: decide whether account passwords move into sops (then `passwd` changes get reset on switch)
- [ ] Secure Boot + TPM2 on fw13 and fwdesktop
- [x] Brother QL-1100 label printer: packaged + CUPS queue (users/jsm/label-printer.nix)
- [ ] Label printer: set `my.labelPrinter.deviceUri` if `lpinfo -v` shows a serial-specific URI
- [ ] family: hardware (`fastfetch`), disk, real accounts for family members
- [x] Plasma: panels, and my one custom shortcut (Alt = Vocalinux toggle), are in `users/jsm/plasma.nix` (2026-11-29)
- [ ] fwdesktop: verify ROCm on gfx1151 vs. Vulkan; remote builder + binary cache for fw13
