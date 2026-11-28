# nixos

All my machines, declared. NixOS + Home Manager, flake-parts, dendritic layout.

| Host        | Machine                                          | Status            |
| ----------- | ------------------------------------------------ | ----------------- |
| `vm`        | libvirt/QEMU guest, laptop stack minus GPU stuff | test bed          |
| `fw13`      | Framework 13, Ryzen AI 9 HX 370                  | replacing Arch    |
| `fwdesktop` | Framework Desktop, Ryzen AI Max+ 395, 128 GB     | planned           |
| `family`    | shared family PC, currently Arch                 | planned           |

## How to read this repo

A host file says what the machine is, who uses it and what it's for. This is
all of `modules/hosts/fw13/default.nix` that matters:

```nix
imports = with config.nixos.modules; [
  laptop framework                 # what it is
  jsm                              # who uses it
  productivity dev gaming ai media # what it's for
];
my.framework.chargeLimit = 80;     # + whatever is specific to this machine
```

Three words:

- **host**: one machine. `modules/hosts/<name>/default.nix`, plus its
  `_hardware.nix`.
- **role**: something a machine is or is for. Listed with a one-line
  description in `modules/roles.nix`; its files are in `modules/<role>`
  (a single file or a folder). `core` (`modules/core/`) is the role every host
  gets without listing it: Nix, boot, disk, users, network, shell, the Plasma
  desktop.
- **user**: a person, with everything that's theirs. `modules/users/<name>`.

Roles: `laptop`, `framework`, `vm-guest`, `productivity`, `dev`, `gaming`,
`ai`, `local-llm`, `media`, `secure-boot`.

To see how a role is set up, open its folder. To check what a machine ended up
with, or where a package comes from:

```sh
just show fw13               # users, enabled services and programs, all packages
just compare fw13 fwdesktop  # how two machines differ
just has firefox             # which hosts/users have it, and which file adds it
just why services.openssh.enable fw13   # which files set an option, final value
just drift                   # app-written changes in ./config not yet committed
```

## Layout

```
flake.nix                 inputs; outputs = every file under ./modules
modules/
  roles.nix               the list of roles, one line each
  core/                   every host: nix, boot, disk, users, network, ssh, secrets, shell, HM
    desktop/              Plasma, audio, fonts, browsers, Flatpak, kitty, theme, ...
  <role>.nix, <role>/     each other role: laptop, framework, dev/, gaming/, productivity/, ...
  users/                  people: jsm/ (me, my whole setup), guest.nix (template)
  hosts/<name>/           default.nix (the host) + _hardware.nix
  flake/                  plumbing: hosts -> systems (per-host channel), inventory,
                          formatter, me.nix (repo path, timezone, locale)
config/                   writable app configs, symlinked into ~/.config (nvim, zed)
secrets/                  sops-encrypted secrets (see secrets/README.md)
justfile                  everyday commands
```

## The dendritic pattern

This repo follows [the dendritic pattern](https://github.com/mightyiam/dendritic):

- Every `.nix` file under `modules/` is a flake-parts module, loaded
  automatically ([import-tree](https://github.com/vic/import-tree)). Files or
  folders starting with `_` are skipped (`_hardware.nix`), and so are
  `*.pkg.nix` files (packages, used with `callPackage`).
- A file implements one thing, for every kind of config it touches: the system
  side in `nixos.modules.<role>`, the per-user side in
  `homeManager.modules.<role>`. Several files add to the same role, so a host
  lists a handful of names, not every app.

```nix
# modules/gaming/steam.nix
{
  nixos.modules.gaming = { pkgs, ... }: {
    programs.steam.enable = true;
    environment.systemPackages = [ pkgs.mangohud ];
  };
}
```

A role's Home Manager side comes along for every user on a host with that
role (`modules/roles.nix` wires it), so nothing is wired up by hand. Because
roles are declared options, a typo like `nixos.modules.gamign` is an error,
not a new empty role.

**Importing is enabling.** There are no `enable` flags for roles; a host lists
what it has. Options exist only for real per-host knobs: `my.disk.device`,
`my.framework.chargeLimit`, `my.localLlm.backend`. Hosts override anything a
role sets (roles use `lib.mkDefault` for values meant to be overridden).

## Users

A user is a folder (or one file) under `modules/users/`. It declares
`nixos.modules.<name>` (the account as plain NixOS `users.users.<name>`, in
`wheel` if they're an admin, plus anything system-side that's theirs) and
`homeManager.modules.<name>` (their own Home Manager config, for them only).
Add a person to a host by listing them in its imports.

- **Shared**: the Home Manager side of the host's roles (shell, terminal,
  editors) applies to *everyone* on that host.
- **Theirs**: what's in their user folder applies only to them, on every host
  they're on. Mine (`users/jsm/`): git identity, SSH hosts, Syncthing,
  ControlD functions, apps, my whole Plasma setup (`plasma.nix`), and the
  system parts that are mine: NetBird, Wi-Fi networks, Mullvad, the label
  printer, voice typing, Argus. They come with me to the family PC too.

Per-host, per-person tweaks go in the host file, e.g.
`home-manager.users.jsm.services.syncthing.enable = false;`

New person: `just new-user alice "Alice Smith"`, then add `alice` to the
hosts they use.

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
starship prompt, set once in `modules/core/desktop/theme.nix` with
[Stylix](https://github.com/nix-community/stylix). It's opt-in per app:
Plasma, SDDM and GTK/Qt apps keep the look from `plasma.nix`; Neovim (LazyVim)
picks its own colors. Without Stylix, the prompt falls back to the gruvbox
palette in `core/_starship.toml`.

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

### Stable or unstable (per host)

Each host picks a channel in its host file:
`configurations.nixos.<host>.channel = "stable" | "unstable"` (default
stable). `fw13`, `fwdesktop` and `vm` run unstable; `family` runs stable.

- **unstable**: rolling, close to Arch (usually days to a couple of weeks
  behind, since packages must build and pass NixOS's tests first). Updates
  more often fail to build after upstream renames something; the old system
  keeps running until the config is fixed.
- **stable** (currently `nixos-26.11`): only security and bug fixes between
  releases. New versions and setting changes arrive twice a year (May and
  November), when the stable URLs in `flake.nix` are bumped by hand. That
  bump is the one manual step; the old release stops getting fixes about a
  month after the new one is out.

Each channel brings its own Home Manager (`home-manager` /
`home-manager-stable`). The other inputs follow unstable; they only supply
modules and a few tools. `nix eval .#inventory.<host>` shows `channel`.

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
knows about), and say what's next:

```sh
just new-feature dev rust        # modules/dev/rust.nix: every host with `dev` gets it
just new-user alice "Alice Smith"
just new-host laptop2
just search obsidian             # nixpkgs (pinned) + Flathub
just has firefox                 # which hosts/users have it, and what adds it
```

- **An app to a role**: add it to one of the role's files, or a new file in
  its folder (`just new-feature`). Nothing else to wire up.
- **A role**: a line in `modules/roles.nix`, then files that write
  `nixos.modules.<role>` in `modules/<role>`; list it on hosts.
- **A person**: `just new-user` (see Users above).
- **A host**: copy `modules/hosts/vm/`, edit the import list and settings.
  It shows up as `nixosConfigurations.<dirname>` automatically.

Before committing: `just fmt` formats and lints (nixfmt; statix for
anti-patterns; deadnix for unused code). The linters fix what they find, so
look at `git diff` afterwards. `just check` evaluates every host and fails if
a file isn't formatted or linted.

## Help with the machine, and Argus check-ups

For help with the computer ("add Obsidian", "why is the fan loud", "what
changed in last night's update?"), start your agent in this repo: `claude`
(or `codex`, `opencode`) in `~/nixos`. CLAUDE.md's "Helping with this
machine" tells it how to work: investigate first, change only through the
repo, try anything risky and ask "keep it?". It applies changes itself,
passwordless but narrow: `nixos-try` activates `~/nixos` until the next
reboot, `nixos-apply` makes it permanent, `nixos-revert` undoes a try,
`nixos-rollback` goes to the previous generation. A polkit rule allows
exactly those units for `my.argus.users` when logged in locally; `just
try|switch|revert|rollback` use them too. Claude's permissions here are in
`.claude/settings.json`: it always asks before commit, push, `sudo`, `rm -rf`,
`git reset --hard`, and never reads SSH/GPG/sops keys or `.env` files.

Open problems go in the TODO list below, so every machine and agent sees them.

**Argus** (`modules/users/jsm/argus.nix`, part of `jsm`, for the host's
admins) is the automatic part:

- A daily check-up (and one after a boot that applied an update): headless,
  read-only, report in `~/.local/state/argus/reports`. It looks at failed
  services, new journal errors, disk space, what the last automatic update
  changed and warned about (`/var/lib/auto-upgrade/changes.txt`,
  `warnings.txt`), Vorta backups, the repo's state and a tried change still
  active. Known issues come from the TODO list.
- A notification only when something needs attention. Clicking it opens
  kitty here with the agent and the report.
- `argus check --force` (or `just checkup`), `argus last`, `argus review
  [report]`.

Pick the check-up agent with `my.argus.harness` and optionally
`my.argus.model`; only the selected one is installed by this feature. Sign in
once per machine by running it.

| harness | check-up (read-only) |
| --- | --- |
| `claude` (default) | `-p --permission-mode dontAsk` + allowlist |
| `codex` | `exec --sandbox read-only`, `approval_policy = never` |
| `opencode` | deny-by-default `argus-check` agent |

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

Every real machine is encrypted (`modules/core/disk.nix`): LUKS2 over the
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
2. Turn on Secure Boot (`modules/secure-boot.nix`).
3. `just recovery-key`: it's printed once; put it in Bitwarden.
4. `just enroll-tpm pin` (laptop) or `just enroll-tpm` (desktop).

`just encryption-status` lists what's enrolled. Re-running `just enroll-tpm`
replaces the old TPM enrollment.

## Installing

How it works: boot the NixOS installer but **don't use its installer**. From a
terminal, with this repo in hand:

1. **disko** reads the host's disk layout from this flake
   (`modules/core/disk.nix`), then wipes, partitions, formats and mounts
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
  configured (`modules/ai.nix`), but the installer doesn't, and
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
just show | less             # everything on it
# edit something (e.g. add a package to a role), then:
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

- [ ] `home-manager-stable`: switch to `release-26.11` once Home Manager branches it (still on master, 2026-11-28); do it before master moves to 27.05
- [ ] `stylix-stable`: switch to `release-26.11` once Stylix branches it (still on master, 2026-11-28). Until Stylix and Home Manager master move to 27.05, unstable hosts warn about mismatched versions (expected)
- [ ] Stable channel: bump `nixpkgs-stable` / `home-manager-stable` to 27.05 when it's released (~May 2027; 26.11 support ends ~June 2027)
- [ ] `my.disk.device`: switch to `/dev/disk/by-id/...` paths on real hardware
- [ ] Secrets: create age key + `secrets/common.yaml` (ControlD resolver, Wi-Fi passwords), move user password into sops
- [ ] Wi-Fi: list networks in `modules/users/jsm/wifi.nix`
- [ ] Secure Boot + TPM2 on fw13 and fwdesktop
- [x] Brother QL-1100 label printer: packaged + CUPS queue (modules/users/jsm/label-printer.nix)
- [ ] Label printer: set `my.labelPrinter.deviceUri` if `lpinfo -v` shows a serial-specific URI
- [ ] family: hardware (`fastfetch`), disk, real accounts for family members
- [ ] Borg: declarative `services.borgbackup.jobs` (template in modules/productivity/backup.nix)
- [ ] Plasma: import shortcuts/panels with `rc2nix` from the Arch install
- [ ] fwdesktop: verify ROCm on gfx1151 vs. Vulkan; remote builder + binary cache for fw13
