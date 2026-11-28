# nixos

All my machines, declared. NixOS + Home Manager, flake-parts, dendritic layout.

| Host        | Machine                                          | Status            |
| ----------- | ------------------------------------------------ | ----------------- |
| `vm`        | libvirt/QEMU guest, laptop stack minus GPU stuff | test bed          |
| `fw13`      | Framework 13, Ryzen AI 9 HX 370                  | replacing Arch    |
| `fwdesktop` | Framework Desktop, Ryzen AI Max+ 395, 128 GB     | planned           |
| `family`    | shared family PC, currently Arch                 | planned           |

## How to read this repo

Three layers, each a plain list you can read top to bottom:

```
host    = traits + users + roles + host settings    modules/hosts/<name>/default.nix
user    = an account + that person's own setup      modules/users/<name>.nix
role    = a bundle of features                      modules/roles/*.nix
feature = one app/concern, system + user side       modules/features/**/*.nix
```

Plus `core` (modules/core/, every host gets it) and **traits**: what kind of
machine (`laptop`, `vm-guest`), as opposed to roles: what it's used for.

Roles: `workstation` (generic desktop, anyone's), `personal` (my machines only:
NetBird, Mullvad, label printer, voice typing), `productivity`, `dev`,
`gaming`, `ai`, `media`. A host can also import single features (`family` takes
just `office` instead of all of `productivity`).

**To see what a machine actually has**, don't read files, ask the config:

```sh
just aspects fw13            # every feature/role/trait it ends up with
just show fw13               # + enabled services, programs, all packages (system & home)
just compare fw13 fwdesktop  # exactly how two machines differ
just why services.openssh.enable fw13   # which files set it, final value
just drift                   # app-written changes in ./config not yet committed
```

These are computed from the evaluated config (`modules/flake/inventory.nix`),
so they can't go stale the way notes or a mental model do.

## Layout

```
flake.nix                 inputs only; outputs = every file under ./modules
modules/
  flake/                  plumbing: hosts -> nixosConfigurations, aspects view, inventory
  meta/me.nix             facts used everywhere: repo path, timezone, locale
  core/                   every host: nix, boot, users, network, ssh, secrets, shell, cli, HM
  features/<area>/        one concern per file (plasma, kitty, steam, framework, disk...)
  users/                  people: jsm/ (admin; default.nix + plasma.nix), guest.nix (template)
  roles/                  workstation, personal, productivity, dev, gaming, ai, media
  traits/                 laptop, vm-guest
  hosts/<name>/           default.nix (the manifest) + _hardware.nix
config/                   writable app configs, symlinked into ~/.config (nvim, zed)
secrets/                  sops-encrypted secrets (see secrets/README.md)
justfile                  everyday commands
```

Every `.nix` file under `modules/` is loaded automatically
([import-tree](https://github.com/vic/import-tree)); files or dirs starting
with `_` are skipped (used for plain NixOS modules like `_hardware.nix`).
Moving or renaming a file never breaks anything: names come from what the file
defines, not where it lives.

## Dendritic in one example

A feature file defines named **aspects** for one or more module classes:

```nix
# modules/features/terminals/kitty.nix
{ config, ... }: {
  flake.modules.nixos.kitty.home-manager.sharedModules = [ config.aspects.homeManager.kitty ];
  flake.modules.homeManager.kitty.programs.kitty = { enable = true; settings = { ... }; };
}
```

Roles and hosts import aspects by name from `config.aspects.<class>.<name>`
(a de-duplicated view of `flake.modules`). Importing the NixOS half of a feature
brings its Home Manager half along, so a host never wires the two up by hand.

**Importing is enabling.** There are no `roles.gaming.enable` flags; a host
lists what it has. Options exist only for real per-host knobs:
`my.disk.device`, `my.framework.chargeLimit`, `my.localLlm.backend`.

## Users

A user file defines the account (`my.users.<name>`: full name, admin or not,
SSH keys, extra groups) and that person's own Home Manager config. Add a person
to a host by importing them. Two kinds of user-level config:

- **Shared**: Home Manager parts of the host's features (shell, terminals,
  Plasma settings) apply to *everyone* on that host.
- **Personal**: what's in their user file(s) applies only to them, on every
  host they're on. Mine: git identity, SSH hosts, syncthing, ControlD
  functions (`users/jsm/default.nix`) and my whole Plasma setup: theme, fonts,
  touchpad, panel and app menu, KRunner (`users/jsm/plasma.nix`).

A person can be one file (`guest.nix`) or a folder whose files all add to
the same aspect (`jsm/`).

Per-host, per-person tweaks go in the host file:
`home-manager.users.jsm.services.syncthing.enable = false;`

New person: copy `modules/users/guest.nix` to `modules/users/<name>.nix`, edit
the name, import `<name>` on the hosts they use.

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

## Everyday

**`sys`** (or "System" in the app menu, or bare `just`) opens a menu of
everything below: a status header (updates, restart pending, repo state), a
searchable list of recipes by group, prompts for their arguments. `sys switch`
etc. runs a recipe directly from any folder. The menu reads the justfile, so
new recipes appear in it automatically.

```sh
just switch          # apply this machine's config (shows a diff first)
just try             # activate it only until the next reboot; keep: switch, undo: revert
just revert          # undo a try (back to the saved system)
just rollback        # back to the previous generation
just diff fw13       # build any host and see what would change
just update          # bump all inputs (nixpkgs etc.), show diff, then `just switch`
just update-status   # automatic updates: last run, restart pending?, next run
just deploy fwdesktop
just vm fw13         # boot any host's config in a throwaway VM
```

Rolling back: pick an older generation in the boot menu, or
`sudo nixos-rebuild switch --rollback`.

### Automatic updates

Every machine updates itself like a Chromebook (`modules/core/auto-upgrade.nix`).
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

Scaffolding recipes create the file, stage it (flakes only see files git
knows about), and print the one line you still add by hand:

```sh
just new-feature dev rust        # modules/features/dev/rust.nix
just new-user alice "Alice Smith"
just new-host laptop2
just search obsidian             # nixpkgs (pinned) + Flathub
just has firefox                 # which hosts/users have it, and what adds it
```

- **An app to a role**: add it to the relevant feature file, or create
  `modules/features/<area>/<app>.nix` and list it in a role.
- **A role**: `modules/roles/<role>.nix` importing features; add it to hosts.
- **A person**: copy `modules/users/guest.nix` (see Users above).
- **A host**: copy `modules/hosts/vm/`, edit the import list and settings.
  It shows up as `nixosConfigurations.<dirname>` automatically.

## Argus (AI sysadmin)

"Argus" in the app menu (or `argus`) opens your AI sysadmin: ask for anything
in plain language ("add Obsidian", "why is the fan loud", "what changed in
last night's update?"). It works in this repo (`features/ai/argus.nix`,
instructions in `_argus-role.md`):

- Starts in auto mode (`my.argus.autonomy = "auto"`): in Claude Code it
  approves what it judges safe; OpenCode allows commands by default. Either
  way it always asks before commit, push, `sudo`, `rm -rf`, `git reset
  --hard`, and never reads SSH/GPG/sops keys or `.env` files. `"careful"`
  pre-approves only reading logs/services/the inventory and verifying builds.
- Applies changes itself, passwordless but narrow: `nixos-try` activates
  `~/nixos` until the next reboot, `nixos-apply` makes it permanent,
  `nixos-revert` undoes a try, `nixos-rollback` goes to the previous
  generation. A polkit rule allows exactly those units for Argus's users
  when logged in locally; `just try|switch|revert|rollback` use them too.
  Low-risk additions (an app) are applied directly; anything that could break
  the session or boot is tried first, and Argus asks "keep it?".
- Keeps a notebook that follows you across machines, outside this repo:
  `~/Documents/Argus/notebook.md` (what you prefer, numbered open tickets,
  a log of what changed and what was diagnosed; host-tagged when it
  matters) plus `hosts/<host>.md` for machine-specific notes. It's backed up
  by Vorta; share `~/Documents/Argus` between your machines in Syncthing
  once. `argus open` or "tickets" in `sys` lists open tickets.
- Asks first for commits, pushes, sudo and anything you didn't ask for.
- Daily check-up (and after a boot that applied an update): headless,
  read-only, report in `~/.local/state/argus/reports`, a notification only
  when something needs attention ("Talk to Argus" opens it with the report).
  It also reads what each automatic update changed and warned about
  (`/var/lib/auto-upgrade/changes.txt`, `warnings.txt`).
- `argus check --force`, `argus last`, `argus review [report]`, `argus open`.

Enabled per host by the `personal` role, for the host's admins
(`my.argus.users`). Sign in once per machine (run `argus`). Pick the agent
with `my.argus.harness` and optionally `my.argus.model`; only the selected
one is installed:

| harness | role | check-up (read-only) | auto | careful |
| --- | --- | --- | --- | --- |
| `claude` (default) | system prompt | `dontAsk` + allowlist | auto mode (judged) | auto-accept edits |
| `codex` | developer instructions | `exec --sandbox read-only` | `--approve-for-me` (judged) | `approval_policy = untrusted` |
| `opencode` | agent prompt | deny-by-default agent | allow + always-ask list | ask |
| `qwen` | system prompt | allowlist, rest refused | `auto` (judged) | `auto-edit` |
| `gemini` | first message | allowlist, rest refused | `auto_edit` + allowlist | `default` + allowlist |
| `copilot` | first message | `-p` + allowlist | `--assisted-approval` (judged) | allowlist, rest asks |
| `cursor` | first message | `--mode plan` | (asks) | (asks) |

Goose, Crush and Amp aren't supported: none has a read-only unattended mode
that can still run commands.

## Dev projects

Each project carries its own `flake.nix` with the tools it needs (a dev
shell), and direnv loads it on `cd` (nix-direnv, configured in
`core/shell.nix`, caches it). Nothing is installed system-wide; each project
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

Every real machine is encrypted (`features/system/disk.nix`): LUKS2 over the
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
| Recovery key | only if TPM unlock breaks | every machine, stored in Bitwarden |

TPM unlock is bound to Secure Boot (PCR 7): firmware updates don't break it,
but booting anything unsigned falls back to the passphrase. So per machine,
in this order:

1. Install (disko asks for the passphrase).
2. Turn on Secure Boot (`features/system/secure-boot.nix`).
3. `just recovery-key`: it's printed once; put it in Bitwarden.
4. `just enroll-tpm pin` (laptop) or `just enroll-tpm` (desktop).

`just encryption-status` lists what's enrolled. Re-running `just enroll-tpm`
replaces the old TPM enrollment.

## Installing

How it works: boot the NixOS installer but **don't use its installer**. From a
terminal, with this repo in hand:

1. **disko** reads the host's disk layout from this flake
   (`features/system/disk.nix`), then wipes, partitions, formats and mounts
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
  configured (`features/ai/assistants.nix`), but the installer doesn't, and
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
just aspects                 # what this machine is made of
just show | less             # everything on it
# edit something (e.g. add a package to a feature), then:
just switch                  # shows the diff, applies it
```

Roll back any time: pick an older generation in the boot menu.

Optional rehearsals: pass the label printer through (VM details → Add Hardware
→ USB Host Device) and print a test label; set up secrets with the VM's host
key (`secrets/README.md`); try `secure-boot` with the `secboot` firmware.

### Real hardware (fw13, fwdesktop)

Same flow, booted from a USB stick, with these differences:

- Before step 4: set `my.disk.device` to the `/dev/disk/by-id/...` path (`ls -l
  /dev/disk/by-id/`), and paste the useful parts of
  `nixos-generate-config --no-filesystems --show-hardware-config` into the
  host's `_hardware.nix`. Commit those.
- disko will ask for the LUKS passphrase (that's the disk encryption password
  you type at boot until TPM2 unlock is set up).
- Secrets on first boot: pre-create the SSH host key in `/mnt` and rekey
  before `nixos-install` (`secrets/README.md`).
- Back up the old system first: disko destroys the disk.
- After first boot: Secure Boot, a recovery key and TPM unlock, in that order
  (see Disk encryption above).
- Restore `~/.ssh` (your keys, incl. the one rsync.net/Vorta uses) before
  restoring anything else from backup: keep a copy of that key in Bitwarden.

## Open TODOs

- [ ] `my.disk.device`: switch to `/dev/disk/by-id/...` paths on real hardware
- [ ] Secrets: create age key + `secrets/common.yaml` (ControlD resolver, Wi-Fi passwords), move user password into sops
- [ ] Wi-Fi: list networks in `features/network/wifi.nix`
- [ ] Secure Boot + TPM2 on fw13 and fwdesktop
- [x] Brother QL-1100 label printer: packaged + CUPS queue (features/desktop/label-printer.nix)
- [ ] Label printer: set `my.labelPrinter.deviceUri` if `lpinfo -v` shows a serial-specific URI
- [ ] family: hardware (`fastfetch`), disk, real accounts for family members
- [ ] Borg: declarative `services.borgbackup.jobs` (template in features/productivity/backup.nix)
- [ ] Plasma: import shortcuts/panels with `rc2nix` from the Arch install
- [ ] fwdesktop: verify ROCm on gfx1151 vs. Vulkan; remote builder + binary cache for fw13
- [ ] Argus as its own project (decided 2026-11-27; planning in `~/Work/argus`,
  start with its `docs/sprints/handoff.md`). A generic flake any NixOS config
  can adopt, plus a desktop app with the Iris orb from daedalus. Built for
  Jeff first; maybe public later; never upstream. Not a container: Argus
  acts on the host, and its safety is the narrow units, git and try/keep.
  This repo's part, phase by phase:
  - [ ] Phase 1: `~/Work/argus` exports `nixosModules.repo`
    (`nixos-from-repo`, the try/apply/revert/rollback units, the polkit
    rule). `core/nixos-from-repo.nix` and the units in
    `features/ai/argus.nix` move there; `auto-upgrade.nix`, `just` and
    `sys` use the module (copied from `a343c29`).
  - [ ] Phase 2: `homeManagerModules`/`nixosModules.argus` (the `argus`
    command, harness launchers, the one permission list, check-ups, the
    notebook, generic prompts). `features/ai/argus.nix` shrinks to an aspect
    that sets options and adds Jeff's bits: the `just` commands, the Vorta
    and drift checks, the personal half of `_argus-role.md`.
  - [ ] Phase 3: the tools MCP server (answers from the pinned nixpkgs,
    permissions enforced in one place). Phase 4: the desktop app (Electron,
    ACP, a Keep button). Nothing to change here beyond the input bump.
  - [ ] While developing: `--override-input argus path:/home/jsm/Work/argus`.
