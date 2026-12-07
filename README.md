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
  updates/         validate, publish, stage for next boot, try/switch/revert/rollback
roles/             one file per role
users/             people: jsm/ (me, my whole setup), guest.nix (template)
hosts/<name>/      default.nix (the machine) + hardware.nix
packages/          software nixpkgs doesn't have or needs fixing (an overlay: pkgs.<name>)
inventory.nix      declared inventory: just show / compare / has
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
- **Writable native files** (Neovim and Zed) link to `config/<app>`
  in the editing checkout. `just drift` shows edits. For Zed, close the app,
  run `just adopt zed` and select font-size, cursor-blink or Vim-mode changes.
  Hunks that include other edits stay local. Review with
  `git diff --cached` before committing. Leave private URLs, credentials,
  caches and session state out of the selected hunks.
- The dev role carries its Zed settings in
  `/etc/nixos-preferences/zed/settings.json`. After a switch or reboot,
  `just sync-zed` delivers them to your writable checkout on request.
  Once it has a baseline, it takes an uncontested incoming change and keeps
  a local-only edit. If both changed, or the first delivery differs from the
  live file, it defers. `just drift` compares the files. Choose
  `just sync-zed shared` or `just sync-zed local`. Replaced contents and the
  last delivered file are in `~/.local/state/nixos-preferences/zed/`.
  Neovim continues to follow the editing checkout.
- After changing Dolphin's “remember opened tabs” or KRunner's “retain prior
  search” setting, run `just capture plasma` as Jeff in his Plasma session.
  It reads those two booleans with KDE's own tool and shows the data-file diff.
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
just update          # stage the published revision for the next boot
just update-status   # automatic updates: last run, restart pending?, next run
just deploy fwdesktop # switch another machine over SSH (it builds; asks for its sudo password)
just vm fw13         # boot any host's config in a throwaway VM
```

What's on a machine, without reading Nix (computed from its real config, `inventory.nix`):

```sh
just show fw13            # accounts, open ports, services, apps, Flatpaks, packages, per person
just compare fw13 vm      # only the differences between two machines
just show fw13 --json
just compare fw13 fwdesktop --json
just has steam            # which machines have it, and which file adds it
just why services.openssh.enable   # which files set an option, and its final value
```

Show and Compare describe the configuration in this checkout. In JSON,
`declared` holds each section's items. Compare returns one entry per host,
in argument order, with the items unique to that host under `onlyDeclared`.
On the queried NixOS machine, `runtime.running` and `runtime.nextBoot`
identify the active system and the system selected for the next boot.
Remote hosts have `runtime: null`. Run the command on the host to see its
paths. A temporary trial can make these paths differ.

switch/try/revert/rollback need no password for an admin at the keyboard
(`base/updates`; see Security).
Rolling back also works from the boot menu: pick an older generation.
Bare `just` lists every recipe.

Lost or broke a file in your home folder? Snapper snapshots `/home` hourly
(kept: 10 hourly, 7 daily, 4 weekly, 3 monthly); **Rewind** (app menu, or
right-click a file or folder in Dolphin) browses those versions and restores
one. My own app, packaged in `packages/rewind.nix`.

### Automatic updates

The Git branch `published` identifies the reviewed release. The running
system and the system queued for boot each have their own immutable Nix
store path. Your editing checkout can be on any branch.

Every night around 04:00, each consumer fetches the branch once, checks
for its committed lockfile and builds that SHA as the unprivileged
`nixos-updater` user. It stages a successful build for the **next boot**.
A failed fetch or build leaves the boot target alone. The timer catches up
after sleep and waits for AC power on laptops. `just update` runs the same
job. `just update-status` shows the checkout, running and queued systems,
last staged revision, trial and timer. Add `online` to inspect the current remote ref. Configure the remote, calendar or
enablement under `my.autoUpgrade`.

Try, Switch, Revert, Rollback and staging share one lock. Try remembers the
running system before activating the exact store path in the preview.
Switch during a trial keeps that build. Revert restores the previous
running system and preserves any queued update. The timer defers during a
trial. Rollback changes the system generation. Rolling back a staged release
holds that SHA until a new release arrives. To undo the intent for everyone,
revert the relevant configuration commit and publish the result.

### Publish a change

1. Edit on your branch. For example, `just add hello role/dev`, then
   `just try`. Keep the local trial with `just switch` or end it with
   `just revert`. Neither action distributes the change.
2. Review the diff, stage the intended files and make an ordinary Git commit.
3. Run `just publish`, or `just publish vm` to also build the VM host's full
   system. The publisher opens a separate Git worktree, merges in the current
   release, runs the flake checks and forces the system derivation of **every
   host** at the exact candidate SHA. Confirm after validation. A concurrent
   advance of the remote branch requires integration and fresh validation.
4. Consumers receive the release on their next successful update and boot.

Publication uses your checkout's `origin`. A Git conflict pauses publication
in the worktree printed by the command. Use `just resolve PATH shared`,
`local`, `manual` or `later`. Run `just publish-continue` when ready.
For a conflicting package addition, `just resolve PATH host/fw13` (or a
supported role) keeps the shared list and puts local additions in that scope.
`just publish-defer` parks the
whole worktree, including manual edits, and frees the publisher for another
candidate. List parked candidates with `just publish-resume` and restore one
with `just publish-resume ID`. The release branch advances only after validation.

**One-time rollout.** Create the initial release with `just publish`.
Consumers fetch the public repository over HTTPS without credentials.
If a host overrides the remote to use SSH, give `nixos-updater` a read-only
deploy key and verified `known_hosts` in `/var/lib/nixos-updater/.ssh/`.
Use the previously installed generation's activation procedure once to install
the new systemd units. Missing
credentials or a missing release fail visibly in `just update-status`.

The Framework Desktop is the designated lockfile publisher. Its weekly
`nixos-publish-inputs.timer` runs in Jeff's user systemd manager, catching
up when his session starts. It needs his noninteractive Git write access.
It clones the published release into a temporary directory, updates the
lockfile, validates the resulting commit and advances the release if the
remote still points at its starting commit. Inspect with
`journalctl --user -u nixos-publish-inputs`. Before that planned machine
is online, `just refresh` performs the same operation manually.

### Add things

```sh
just search obsidian             # nixpkgs (pinned) + Flathub
just new-role music "Music production"
just new-user alice "Alice Smith"
just new-host laptop2
```

- **A package**: `just add NAME SCOPE` or `just remove NAME SCOPE`. The
  supported scopes are `base`, `role/dev`, `role/gaming`, `role/productivity`,
  `user/jsm` (Home Manager) and `host/NAME`. Lists contain ordinary
  nixpkgs attribute names, one per line, including `kdePackages.kate` and
  `unstable.NAME`. A new host list is marked intent-to-add so the flake sees
  it. Invalid names fail evaluation with the file and line. Packages supplied
  by other scopes or NixOS modules remain independently declared. Overrides,
  Firefox integration and service settings live in Nix.
- **A Flatpak**: try a user installation first. `just adopt-tool flatpak APP
  role/productivity` (or `role/gaming`) records an installed stable Flathub
  app as a system app. `just adopt-tool remove-flatpak APP SCOPE` removes
  the declaration. The existing nix-flatpak policy manages the system
  installation. Review the separate user installation after migration.
- **A uv tool**: `just adopt-tool uv ruff user/jsm` reads its local receipt.
  A bare request with a matching nixpkgs attribute can become a Nix package,
  taking its version from the flake lock. The existing uv installation stays
  yours. Extras, paths, version or Python requests need a project dev shell
  or an explicit package expression.
- **Services and other preferences**: inspect with `just why` and keep
  enabling services in their normal NixOS modules. Firewall rules, groups
  and credentials often belong to the same change. Use `gsettings get SCHEMA
  KEY` when inspecting a specific GSettings preference.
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
passwordless through the named local-wheel activation units. Use the
`just try|switch|revert|rollback` recipes. Inspect the journal of the unit
printed on failure. Claude's permissions here are in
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
3. Set the target jsm login password at the installer prompt, then reboot.
   Additional new users start password-locked until an administrator runs
   `sudo passwd USER`. Existing machines keep their current passwords.
   Run `passwd` on any account still using the previous default.

### The installer ISO

```sh
installer/build-iso.sh       # or: just iso. Writes iso/nixos-installer-<commit>.iso
```

- `iso/` is git-ignored. The ISO holds a copy of this repo (tracked files
  only, including local edits) and my public SSH key. Secrets stay encrypted.
  Keep the installer image for personal use.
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

The `machine-policy` VM check exercises administrator and guest permissions,
SSH exposure from another machine, laptop power management and Home Manager.
The `published-updates` check exercises exact-path activation, trial reversion,
failed updates and booting the queued generation. Run either individually with
`nix build .#checks.x86_64-linux.machine-policy` or
`nix build .#checks.x86_64-linux.published-updates`.

The publication tests use disposable Git repositories. From the repository
root in `nix develop`, run `bash base/updates/test-publish.sh`. On Linux with
KVM, `bash base/updates/test-release/run.sh` exercises publication and
next-boot delivery between two disposable EFI machines.

## Open TODOs

- [ ] Roll out the published branch and verify each consumer stages it. Verify the
  Framework Desktop’s weekly publisher with its noninteractive Git credentials when it is online.

- [ ] Move to NixOS 27.05 before 26.11 support ends (2027-06-30): change the three `26.11`s in `flake.nix` (nixpkgs, home-manager, stylix), refresh candidate inputs, build, try
- [ ] `my.disk.device`: `/dev/disk/by-id/...` on machines with more than one disk slot (fwdesktop; family?). fw13 keeps `/dev/nvme0n1` (one slot)
- [x] Wi-Fi: Lucky and TCC (WPA3) declared in `users/jsm/network.nix`, both via ControlD; passwords in secrets (2026-11-29)
- [ ] Secrets: decide whether account passwords move into sops (then `passwd` changes get reset on switch)
- [ ] Secure Boot + TPM2 on fw13 and fwdesktop
- [x] Brother QL-1100 label printer: packaged + CUPS queue (users/jsm/label-printer.nix)
- [ ] Label printer: set `my.labelPrinter.deviceUri` if `lpinfo -v` shows a serial-specific URI
- [ ] family: hardware (`fastfetch`), disk, real accounts for family members
- [x] Plasma: panels, and my one custom shortcut (Alt = Vocalinux toggle), are in `users/jsm/plasma.nix` (2026-11-29)
- [ ] fwdesktop: verify ROCm on gfx1151 vs. Vulkan; remote builder + binary cache for fw13
