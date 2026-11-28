# CLAUDE.md

NixOS + Home Manager config for all of Jeff's machines. Read `README.md` first:
it explains the layout, users, roles, automatic updates, encryption and the
install flow. This file is how to *work* in the repo.

## Structure rules

- Dendritic flake-parts: every `.nix` file under `modules/` is a flake-parts
  module, loaded automatically by import-tree. Files/dirs starting with `_`
  are skipped (plain NixOS modules or packages, e.g. `_hardware.nix`,
  `_brother-ql1100.nix`), referenced by path.
- A file defines aspects: `flake.modules.nixos.<name>` and/or
  `flake.modules.homeManager.<name>`. Several files may add to one aspect
  (`core`, `jsm`).
- Import aspects only via `config.aspects.<class>.<name>` (de-duplicated and
  recorded in `my.aspects`), never `config.flake.modules...` directly.
- A NixOS aspect brings its Home Manager half with
  `home-manager.sharedModules = [ top.aspects.homeManager.<name> ]`
  (applies to every user on the host). Person-specific config lives in
  `modules/users/<name>/` and attaches via `home-manager.users.<name>`.
- Layers: host (`modules/hosts/<h>/default.nix`) = traits + users + roles +
  host settings. Roles only import features. Importing is enabling: no
  `enable` flags for roles/features.
- Options (`my.*`) only for real per-host knobs. Values a host may override
  get `lib.mkDefault`.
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
nix fmt                                  # nixfmt-tree
nix eval --json .#inventory.<host>       # what a host ends up with
nix eval --json .#lib.whereIs.<host> --apply 'f: f "<pkg>"'
nix build .#nixosConfigurations.<host>.config.system.build.toplevel   # real build
```

- New files must be `git add`ed (intent-to-add is enough) or flakes won't
  see them.
- Before using an option, check it exists in the pinned nixpkgs/Home Manager
  (`nix eval .#nixosConfigurations.<h>.options...`). Several changed in 26.11
  (e.g. `boot.initrd.verbose`, `services.journald.extraConfig` removed;
  `programs.ssh.matchBlocks` -> `programs.ssh.settings`).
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
- Terminal: kitty only. Shell: zsh + starship (gruvbox, `core/_starship.toml`).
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

## Argus

`features/ai/argus.nix` is the AI sysadmin (role: `_argus-role.md`, check-up:
`_argus-check.md`). Seven harnesses (claude, codex, opencode, gemini, copilot,
qwen, cursor; table in README) get their rules from one list of command
prefixes: change permissions there,
never in only one harness (`askCmds` = always ask; `secretPaths` = never
read; `my.argus.autonomy` = auto | careful). Check-ups stay read-only (no apply/rollback);
the help desk may start `nixos-try|nixos-apply|nixos-revert|nixos-rollback`.
Argus's notebook is per user, outside the repo (`~/Documents/Argus`, never
committed): read it for open tickets, preferences and history.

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
  btrfs-assistant override in `features/desktop/plasma.nix`).
- Home Manager's git config is read-only, so `gh auth setup-git` can't write
  to it: GitHub HTTPS auth goes through `programs.gh.gitCredentialHelper`.
- Unfree packages (Open WebUI, JetBrains IDEs, the QL-1100 driver) have no
  binary cache: they build/download locally.
- The installer doesn't know the numtide cache (llm-agents): pass it to
  `nixos-install` with `--option` (see README).
- Agent CLIs: list-type options (Gemini/Qwen `--allowed-tools`, Copilot
  `--allow-tool`) swallow following arguments; pass one `--flag=value` per
  item. Test harness flags against the real binaries (unauthenticated runs
  should fail at sign-in, not at argument parsing).
- Don't take package metadata on trust: the Vocalinux "Flatpak" didn't exist
  and Brother re-packed the QL-1100 RPM; verify sources and hashes.
