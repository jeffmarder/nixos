# CLAUDE.md

NixOS + Home Manager config for all of Jeff's machines. Read `README.md` first:
it explains the layout, users, roles, automatic updates, encryption and the
install flow. This file is how to *work* in the repo.

## Structure rules

Follows [the dendritic pattern](https://github.com/mightyiam/dendritic)
closely; veer off only with a reason you can state.

- Every `.nix` file under `modules/` is a flake-parts module, loaded
  automatically by import-tree. Skipped: files/dirs starting with `_` (plain
  NixOS modules such as `_hardware.nix`) and `*.pkg.nix` (callPackage
  packages), both referenced by path.
- Three words: host, role, user. A host (`modules/hosts/<h>/default.nix`)
  imports roles and users from `config.nixos.modules` and adds its own
  settings. Roles are declared, with a description, in `modules/roles.nix`;
  their files are in `modules/<role>` (`core`: `modules/core/`, added to
  every host by `modules/flake/hosts.nix`). Users declare their own
  `nixos.modules.<name>`/`homeManager.modules.<name>` in `modules/users/<name>`.
- Files add to a role (`nixos.modules.<role>`, `homeManager.modules.<role>`);
  don't create a named module per app (the pattern's "name proliferation"
  anti-pattern). A role's Home Manager side reaches every user on the host
  automatically; nothing calls `home-manager.sharedModules` by hand. A module
  only one feature needs stays a local `let` value in that file (e.g. Argus's
  Home Manager side).
- What's Jeff's (his apps, Plasma, Syncthing, NetBird, Argus, ...) lives in
  `modules/users/jsm/` and goes wherever `jsm` does.
- Importing is enabling: no `enable` flags for roles or features.
- Options (`my.*`) are NixOS options, only for real per-host knobs; there is
  no repo-level `my`. Values a host may override get `lib.mkDefault`.
- Accounts are plain NixOS (`users.users.<name>` in the person's file; admin =
  `wheel`), no wrapper. Core only sets what every account shares.
- No `specialArgs`: use `inputs`/`config` from the outer flake-parts scope
  (alias it `top` when the inner module also takes `config`).
- Apps that rewrite their own config: `my.mutableConfig.<dir> = "config/<dir>"`
  (writable symlink into the repo). Don't manage them read-only.
- `just` recipes: give each a `# doc comment` and `[group(...)]` (look =
  read-only output, paged by `sys`; change; create; tools; encryption). Add
  `[confirm(...)]` to anything with real consequences. The `sys` menu
  (`modules/core/sys.nix`) reads the justfile, so new recipes appear there
  automatically.

## Checking a change

On a NixOS machine with the repo at `~/nixos`:

```sh
nix flake check --no-build              # evaluates every host
nix fmt                                  # nixfmt + statix + deadnix (they edit: review the diff)
nix eval --json .#inventory.<host>       # what a host ends up with
nix eval --json .#lib.whereIs.<host> --apply 'f: f "<pkg>"'
nix build .#nixosConfigurations.<host>.config.system.build.toplevel   # real build
```

- `--no-build` skips the format/lint check; `nix flake check` (or `just
  check`) builds it and fails on anything `nix fmt` would change.
- New files must be `git add`ed (intent-to-add is enough) or flakes won't
  see them.
- Before using an option, check it exists in the pinned nixpkgs/Home Manager
  (`nix eval .#nixosConfigurations.<h>.options...`). Several changed in 26.11
  (e.g. `boot.initrd.verbose`, `services.journald.extraConfig` removed;
  `programs.ssh.matchBlocks` -> `programs.ssh.settings`).
- Hosts differ in channel (`configurations.nixos.<host>.channel`): an option
  or package must exist in both stable and unstable if a shared role uses
  it. `nix flake check` evaluates every host, so it catches this.
- Build anything new and small (packages, scripts, generated files) and
  inspect the output, not just evaluate. `writeShellApplication` runs
  shellcheck at build time.
- Without NixOS (e.g. from Arch): rootless podman with `docker.io/nixos/nix`,
  a named volume for `/nix`, the repo mounted at `/src`, and `path:/src#...`
  flake refs (no git tracking needed). The image lacks `sed`, `cmp`,
  `column`, `hostname`.
- Can't test interactively here: GUI apps, pkexec/polkit prompts, the `sys`
  TUI, real hardware. Say so and give Jeff exact commands to run.

## Preferences

- Commit and push only when asked. End commit messages with the
  Co-Authored-By trailer.
  If a push is rejected, `git pull --rebase` (Jeff also pushes from the VM),
  re-run `nix flake check`, then push.
- Repo: `~/nixos` (`my.flakePath`), private on GitHub (`jeffmarder/nixos`).
- Terminal: kitty only. Shell: zsh + starship (`core/_starship.toml`; its
  gruvbox palette is the fallback if Stylix is off).
- Colors: Dracula via Stylix (`modules/core/desktop/theme.nix`), opt-in targets
  only (`autoEnable = false`); Plasma/SDDM/GTK/Qt keep the plasma.nix look.
  The prompt's `color_*` names are mapped there: add new ones in both files.
- Plasma settings: Jeff's live in `modules/users/jsm/plasma.nix` via
  plasma-manager; take values from his real KDE files, not guesses.
- Disk: LUKS2 with a passphrase at boot on every machine; no LVM. TPM
  recipes exist but aren't the default.
- Backups: Vorta, configured in its GUI (option B); the backup feature
  handles autostart and `wait-for-repo`.
- Automatic updates build `~/nixos` as it is and update its `flake.lock` in
  place, applied at next boot (`core/auto-upgrade.nix`).
- Keep `README.md` current when behavior changes; its TODO list is the
  single list of open work.

## Helping with this machine

When Jeff asks for help with the computer itself ("my Wi-Fi drops after
suspend", "add Obsidian", "why is the fan loud"), not with developing this repo:

- Answer in plain language: short, concrete, a one-line explanation for any
  jargon.
- Investigate before answering: `journalctl`, `systemctl`, `just show` /
  `just has <pkg>` / `just why <option>`, the config itself. Don't guess what's
  installed or configured; look.
- When something broke, start from what changed: `nixos-rebuild
  list-generations`, `nvd diff` between generations, `git log`, and
  `/var/lib/auto-upgrade/changes.txt` / `warnings.txt` (what the last automatic
  update changed and warned about).
- Change the system only through this repo: edit, `nix flake check --no-build`,
  build as yourself (`nix build --no-link
  .#nixosConfigurations.$(uname -n).config.system.build.toplevel`). No
  imperative installs (nix-env, nix profile, flatpak install, editing /etc)
  except to diagnose.
- Applying needs no password (hosts with `argus`): `systemctl start nixos-try`
  activates the repo until the next reboot (no boot entry), `nixos-apply` makes
  it permanent, `nixos-revert` undoes a try, `nixos-rollback` goes back a
  generation. Results: `journalctl -u <unit> -n 50`,
  `/var/lib/nixos-apply/last.log`; `/var/lib/nixos-apply/tried` = the system
  being tried.
- Low-risk additions Jeff asked for (an app, a CLI tool, a font): build, apply,
  confirm it's there. Anything that could break the session or the next boot
  (desktop, display, input, networking, audio, boot, disks, users, services,
  kernel): build, **try**, check it yourself, tell Jeff what to look at, and
  ask "keep it?". Keep: apply. Not right: revert. If an apply went wrong:
  rollback and say what happened.
- Ask first for commits, pushes, sudo, deleting data, and anything Jeff didn't
  ask for.
- Can't be fixed from here (hardware, an upstream bug, a missing package)? Say
  so and suggest the next step. A problem left open goes in README's Open TODOs
  (host, date seen, what was tried); a lasting preference in Preferences above;
  a lesson in Lessons learned.
- Verify before claiming; a check that didn't run didn't pass; never present a
  guess as fact; say plainly when something is degraded or skipped; "done"
  means everything Jeff raised.

## Argus (automatic check-ups)

`modules/users/jsm/argus.nix` (part of `jsm`): a daily read-only check-up (and
one after a boot that applied an update) by `my.argus.harness` = claude |
codex | opencode, prompt `_argus-check.md`, reports in
`~/.local/state/argus/reports`. It notifies only when something needs
attention; clicking opens kitty here with the agent and the report (`argus
review`). Known issues come from README's Open TODOs. Check-ups stay read-only
(no apply/rollback). The module also defines the passwordless
`nixos-try|apply|revert|rollback` units and their polkit rule.

Permissions: interactive Claude sessions in this repo use
`.claude/settings.json` (allow read/build/try/apply; always ask for commit,
push, sudo, `rm -rf`, `git reset --hard`; never read SSH/GPG/sops keys or
`.env`). The check-up's read-only command list is in `argus.nix`; keep the
read-only commands in both.

## Lessons learned

- Root never builds ~/nixos (Nix's libgit2 refuses a repo owned by another
  user, and root shouldn't read user-controlled files anyway): anything that
  rebuilds as root goes through `nixos-from-repo` (core), which builds as the
  repo's owner and only activates the store path as root. Don't reintroduce
  `nixos-rebuild --flake ~/nixos` in a root unit or a git safe.directory.
- pkexec on NixOS 26.11: the setuid wrapper is opt-in
  (`security.polkit.enablePkexecWrapper`, on in the plasma feature). Programs
  started through it get `PATH=/usr/bin:/bin:...`, empty on NixOS: wrap them
  with a real PATH and call `/run/wrappers/bin/pkexec` by path (see the
  btrfs-assistant override in `modules/core/desktop/plasma.nix`).
- Home Manager's git config is read-only, so `gh auth setup-git` can't write
  to it: GitHub HTTPS auth goes through `programs.gh.gitCredentialHelper`.
- Unfree packages (Open WebUI, JetBrains IDEs, the QL-1100 driver) have no
  binary cache: they build/download locally.
- The installer doesn't know the numtide cache (llm-agents): pass it to
  `nixos-install` with `--option` (see README).
- Agent CLIs: test harness flags against the real binaries (unauthenticated
  runs should fail at sign-in, not at argument parsing). List-type options in
  some CLIs (Gemini/Qwen `--allowed-tools`, Copilot `--allow-tool`) swallow
  following arguments; pass one `--flag=value` per item.
- Stylix: no import-from-derivation. Take schemes from Stylix's
  `tinted-schemes` input, not `pkgs.base16-schemes` (evaluation would have to
  build it, and `--no-build` fails); its YAML parser chokes on indented
  comments (Dracula), so such schemes go inline as an attrset.
- Don't take package metadata on trust: the Vocalinux "Flatpak" didn't exist
  and Brother re-packed the QL-1100 RPM; verify sources and hashes.
