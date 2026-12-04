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
  updates/         nightly updates; try/apply/revert/rollback
roles/             one file per role
users/             people: jsm/ (me, my whole setup), guest.nix (template)
hosts/<name>/      default.nix (the machine) + hardware.nix
packages/          software nixpkgs doesn't have or needs fixing (an overlay: pkgs.<name>)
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
- **Writable, tracked in git**: apps that rewrite their own config.
  `my.mutableConfig.<dir> = "config/<dir>"` symlinks `~/.config/<dir>` into this
  repo. Edits show up in `git status` (`just drift`): commit or revert. nvim, zed.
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
just update          # bump all inputs (nixpkgs etc.), show diff, then `just switch`
just update-status   # automatic updates: last run, restart pending?, next run
just deploy fwdesktop # switch another machine over SSH (it builds; asks for its sudo password)
just vm fw13         # boot any host's config in a throwaway VM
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

Every machine updates itself like a Chromebook (`base/updates`).
The rule is simple: **the machine runs what's in `~/nixos`.**

- Every night around 04:00 (or at the next boot/wake if it was off) it does
  what `just update` does: refreshes `flake.lock` in the repo to the latest
  versions, then builds the system, at idle priority, on AC power only for
  laptops.
- The new system becomes the default for the **next boot**; nothing changes
  in a running session. A notification says "Restart to finish updating".
- `git status` then shows `flake.lock` modified. Commit it whenever you like.
- If the build fails, `flake.lock` is put back and nothing changes (admins get
  a notification).
- Like `just switch`, it builds the files as they are, uncommitted edits
  included.
- `just update-status` shows the last run, whether a restart is pending, and
  the next run.

Two machines each update their own `flake.lock`. If `git pull` complains
about it, `git checkout flake.lock` and pull; the next update catches up.
Turn it off per host with `my.autoUpgrade.enable = false`; change the time
with `my.autoUpgrade.dates`.

### Add things

```sh
just search obsidian             # nixpkgs (pinned) + Flathub
just new-role music "Music production"
just new-user alice "Alice Smith"
just new-host laptop2
```

- **An app**: add it to the role it belongs to (`roles/<role>.nix`), to
  `base/apps.nix` for every machine, or to `users/jsm/apps.nix` for me only.
- **A role**: `just new-role`, then add its name to hosts' imports.
- **A person**: `just new-user`, then add `users.<name>` to hosts' imports.
- **A host**: `just new-host`, then add it to the host table in `flake.nix`.

The `new-*` recipes stage the new file: flakes only see files git knows about.

Before committing: `just fmt` formats and lints (nixfmt; statix for
anti-patterns; deadnix for unused code). The linters fix what they find, so
look at `git diff` afterwards. `just check` evaluates every host and fails if
a file isn't formatted or linted.

## Help with the machine

For help with the computer ("add Obsidian", "why is the fan loud", "what
changed in last night's update?"), start your agent in this repo: `claude`
(or `codex`, `opencode`) in `~/nixos`. CLAUDE.md's "Helping with this
machine" tells it how to work: investigate first, change only through the
repo, try anything risky and ask "keep it?". It applies changes itself,
passwordless but narrow: `nixos-try` activates `~/nixos` until the next
reboot, `nixos-apply` makes it permanent, `nixos-revert` undoes a try,
`nixos-rollback` goes to the previous generation (`base/updates`). A polkit
rule allows exactly those units for admins logged in locally; `just
try|switch|revert|rollback` use them too. Claude's permissions here are in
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

How it works: boot the NixOS installer but **don't use its installer**. From a
terminal, with this repo in hand:

1. **disko** reads the host's disk layout from this flake
   (`base/disk.nix`), then wipes, partitions, formats and mounts
   the disk at `/mnt`. This replaces the installer's partitioning step.
2. **nixos-install** builds the host's whole config (system + Home Manager)
   onto `/mnt`, including the bootloader.
3. Reboot into the finished system. Nothing is configured by hand afterwards.

Flakes only see files git tracks: commit (or at least `git add -A`) before
using the repo anywhere.

### Trying it in a VM (host `vm`)

**1. Create the VM** (virt-manager on the current machine):

- New VM → local install media → the NixOS ISO (graphical or minimal).
- Memory 8192 MB, 4 CPUs. Disk: **80 GB**, the config expects it at `/dev/vda`.
- Tick **Customize configuration before install**, then:
  - Overview → Firmware: **UEFI** (the plain `OVMF_CODE` one, *not* `secboot`;
    systemd-boot isn't signed until Secure Boot is set up).
  - Disk → bus **VirtIO** (that's what makes it `/dev/vda`).
  - Video → **Virtio**. Optional: Display Spice → OpenGL on, Listen type None,
    for smoother Plasma.
- Begin installation.

**2. In the live system**, open a terminal (on the graphical ISO, close the
installer window if it opens):

```sh
passwd                       # set a password for the `nixos` user (for SSH)
sudo systemctl start sshd
ip -4 addr                   # note the 192.168.122.x address
lsblk                        # confirm the disk is vda
```

**3. Get the repo** (it's on GitHub: `jeffmarder/nixos`):

```sh
git clone https://github.com/jeffmarder/nixos ~/nixos
```

If the repo is private, either sign in first (`nix-shell -p gh`, then
`gh auth login`, then `gh repo clone jeffmarder/nixos ~/nixos`), or copy it
from another machine over SSH: `scp -r ~/nixos nixos@192.168.122.x:`.

**4. Partition and install**, back in the VM:

```sh
cd ~/nixos
export NIX_CONFIG="experimental-features = nix-command flakes"
# wipes /dev/vda, creates ESP + btrfs subvolumes, mounts them at /mnt
sudo --preserve-env=NIX_CONFIG nix run github:nix-community/disko/latest -- \
  --mode destroy,format,mount --flake .#vm
findmnt -R /mnt              # optional: see what disko mounted
# builds and installs everything (several GB of downloads; takes a while)
sudo nixos-install --flake .#vm --no-root-passwd \
  --option extra-substituters https://cache.numtide.com \
  --option extra-trusted-public-keys niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=
sudo poweroff
```

- `--no-root-passwd`: root has no password; `jsm` is an admin and uses sudo.
- The `--option` lines add numtide's binary cache. The installed system has it
  configured (`roles/ai.nix`), but the installer doesn't, and
  without it the AI tools get built from source, which can fail when an
  upstream download server refuses connections.
- If the install stops partway, fix the problem and run the same
  `nixos-install` again: it resumes. After a reboot of the live system,
  remount first with disko's `--mode mount` (mounts only, doesn't wipe).

**5. First boot**: remove the ISO (VM details → SATA CDROM → disconnect), start
the VM, and log in as `jsm` with password `changeme`. Then:

```sh
passwd                       # pick a real password
```

**6. Put the repo where the config expects it**: `~/nixos` (`my.flakePath`,
used by `nh`, automatic updates and the writable nvim/zed configs):

```sh
git clone https://github.com/jeffmarder/nixos ~/nixos   # (or gh repo clone, if private)
```

**7. Look around and make a change**, in the VM:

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

- Before step 4: on a machine with more than one disk slot, set
  `my.disk.device` to its `/dev/disk/by-id/...` path (`ls -l /dev/disk/by-id/`;
  fw13 has one slot and keeps `/dev/nvme0n1`), and paste the useful parts of
  `nixos-generate-config --no-filesystems --show-hardware-config` into the
  host's `hardware.nix`. Commit those.
- disko will ask for the LUKS passphrase (that's the disk encryption password
  you type at boot until TPM2 unlock is set up).
- Wi-Fi: connect by hand in the installer, and again on first boot (or
  tether a phone over USB).
- Back up the old system first: disko destroys the disk.
- After first boot: copy `~/.ssh` (my keys, incl. the one rsync.net/Vorta
  uses) to the new machine, then `just register-host`: the machine can read
  secrets, and the declared Wi-Fi takes over.
- Then Secure Boot, a recovery key and TPM unlock, in that order (see Disk
  encryption above).

## Open TODOs

- [ ] Move to NixOS 27.05 before 26.11 support ends (2027-06-30): change the three `26.11`s in `flake.nix` (nixpkgs, home-manager, stylix), `just update`, build, try
- [ ] `my.disk.device`: `/dev/disk/by-id/...` on machines with more than one disk slot (fwdesktop; family?). fw13 keeps `/dev/nvme0n1` (one slot)
- [x] Wi-Fi: Lucky and TCC (WPA3) declared in `users/jsm/network.nix`, both via ControlD; passwords in secrets (2026-11-29)
- [ ] Secrets: decide whether account passwords move into sops (then `passwd` changes get reset on switch)
- [ ] Secure Boot + TPM2 on fw13 and fwdesktop
- [x] Brother QL-1100 label printer: packaged + CUPS queue (users/jsm/label-printer.nix)
- [ ] Label printer: set `my.labelPrinter.deviceUri` if `lpinfo -v` shows a serial-specific URI
- [ ] family: hardware (`fastfetch`), disk, real accounts for family members
- [x] Plasma: panels, and my one custom shortcut (Alt = Vocalinux toggle), are in `users/jsm/plasma.nix` (2026-11-29)
- [ ] fwdesktop: verify ROCm on gfx1151 vs. Vulkan; remote builder + binary cache for fw13
