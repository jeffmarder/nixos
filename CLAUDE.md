# CLAUDE.md

NixOS + Home Manager config for all of Jeff's machines. Read `README.md` first:
it explains the layout, users, roles, automatic updates, encryption and the
install flow. This file is how to *work* in the repo.

## Structure rules

Plain NixOS modules, explicit imports, one file per subject. A reader who
knows NixOS from its manual should understand any file without learning
anything repo-specific.

- Four words: base, role, user, host. `base/` is what every machine gets
  (added by `flake.nix`; `base/default.nix` lists its files). A role is one
  file in `roles/`. A user is `users/<name>.nix` or `users/<name>/`. A host is
  `hosts/<name>/default.nix` + `hardware.nix`, and a line in the host list in
  `flake.nix`. Every host runs the same nixpkgs (stable, 26.11);
  a package wanted newer is `pkgs.unstable.<name>`.
- A host imports roles and users by path, `imports = [
  ../../roles/laptop.nix ../../users/jsm ... ]`, ordered what it is / who
  uses it / what it's for, and adds its own settings. Importing is enabling:
  no `enable` flags for roles. Each host sets its own `system.stateVersion`
  (the release it was installed with; never bumped on upgrades).
- Packages are ordinary Nix lists, no generated or text-file lists. For
  everyone on a host: `environment.systemPackages` (base, roles, hosts). For
  one person: `home.packages` in their user file. Home Manager
  `programs.<app>` only when the app is also configured there.
- Every module is an ordinary NixOS module. The Home Manager side goes in the
  same file: `home-manager.sharedModules = [ { ... } ]` for everyone on the
  host (base, roles), `home-manager.users.<name>` for one person. Use the outer
  `pkgs` inside them (useGlobalPkgs); write a `{ config, ... }:` function only
  when it needs Home Manager's own `config`.
- Add to the file the subject belongs in; a new file only for a new subject
  (and add it to `base/default.nix`, or import it from the host or user).
  Don't make a file or option per app.
- What's Jeff's (his apps, Plasma, networks, ...) lives in `users/jsm/`
  and goes wherever `jsm` does.
- Options (`my.*`) only for real per-host knobs; values a host may override
  get `lib.mkDefault`. A list that isn't per-host is a `let` (e.g. Wi-Fi
  networks in `users/jsm/network.nix`).
- `inputs` reaches every module via `specialArgs` (the only extra
  argument); an input's NixOS module is imported by the file that uses it
  (Home Manager: `base/home.nix`, Stylix: `base/theme.nix`).
- Software nixpkgs lacks, or a fixed nixpkgs package: `packages/<name>.nix`,
  added to the overlay in `packages/default.nix`, used as `pkgs.<name>`, and
  listed in flake.nix `packages` if it's worth building alone.
- Shell scripts longer than a few lines: a `.sh` file next to the module
  (`builtins.readFile`), settings passed as environment variables
  (`runtimeEnv` for writeShellApplication, `environment` for systemd units),
  not Nix string interpolation.
- Accounts are plain NixOS (`users.users.<name>`; admin = `wheel`). Core only
  sets what every account shares.
- Apps that rewrite their own config: `my.mutableConfig.<dir> = "config/<dir>"`
  (writable symlink into the repo). Don't manage them read-only.
- `just` recipes: only for what isn't one standard command; give each a
  `# doc comment` and `[group(...)]` (look = read-only; change; encryption;
  secrets). Add `[confirm(...)]` to
  anything with real consequences.
- Say no to extras: a menu, a dashboard, a helper tool or a second way to do
  something needs Jeff's explicit ask. He removed `sys` and Argus
  (2026-11-29). He asked for back (2026-12-03): the inventory, as plain
  text (`just show|compare|has`, `inventory.nix`), and a second channel
  (stable 26.11 + `pkgs.unstable`).

## Checking a change

On a NixOS machine with the repo at `~/nixos`:

```sh
nix flake check --no-build              # evaluates every host
nix fmt                                  # nixfmt + statix + deadnix (they edit: review the diff)
just why <option> <host>                 # which files set an option, final value
nix build .#nixosConfigurations.<host>.config.system.build.toplevel   # real build
```

- `--no-build` skips the format/lint check; `nix flake check` (or `just
  check`) checks formatting and runs the behavioral VM tests on a Linux KVM builder.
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
- Can't test interactively here: GUI apps, pkexec/polkit prompts, real
  hardware. Say so and give Jeff exact commands to run.

## Preferences

- Jeff is learning Nix with this repo (2026-12-09): keep it idiomatic, the
  way the NixOS manual and an experienced user would write it, and don't
  add layers that hide Nix from him. Answer "what's on X / how is X set up"
  in plain words (`just show|compare|has|why`), and point to the file and
  line so he can read it. Explain any repo mechanism by what it does for him.
- Commit and push only when asked. End commit messages with the
  Co-Authored-By trailer.
  If a push is rejected, `git pull --rebase` (Jeff also pushes from the VM),
  re-run `nix flake check`, then push.
- Repo: `~/nixos` (`my.flakePath`), public on GitHub (`jeffmarder/nixos`).
- Terminal: kitty only. Shell: zsh + starship (`base/starship.toml`; its
  gruvbox palette is the fallback if Stylix is off).
- Colors: Dracula via Stylix (`base/theme.nix`), opt-in targets
  only (`autoEnable = false`); Plasma/SDDM/GTK/Qt keep the plasma.nix look.
  The prompt's `color_*` names are mapped there: add new ones in both files.
- Plasma settings: Jeff's live in `users/jsm/plasma.nix` via
  plasma-manager; take values from his real KDE files, not guesses.
- Disk: LUKS2 with a passphrase at boot on every machine; no LVM. TPM
  recipes exist but aren't the default.
- Backups: Vorta, configured in its GUI (option B); `roles/productivity.nix`
  handles autostart and `wait-for-repo`.
- Automatic updates: plain `system.autoUpgrade` (`base/updates.nix`): every
  machine builds `main` from GitHub nightly, for the next boot. Inputs move
  only when Jeff runs `nix flake update` and pushes. The custom
  `published`-branch pipeline was removed on purpose (2026-12-09): don't
  rebuild it.
- Keep `README.md` current when behavior changes; its TODO list is the
  single list of open work.

## Helping with this machine

When Jeff asks for help with the computer itself ("my Wi-Fi drops after
suspend", "add Obsidian", "why is the fan loud"), not with developing this repo:

- Answer in plain language: short, concrete, a one-line explanation for any
  jargon.
- Investigate before answering: `journalctl`, `systemctl`, `rg` in the repo,
  `just why <option>`, `nix eval`. Don't guess what's
  installed or configured; look.
- When something broke, start from what changed: `nixos-rebuild
  list-generations`, `nvd diff` between generations, `git log`, and
  `journalctl -u nixos-upgrade` (the last automatic update).
- Change the system only through this repo: edit, `nix flake check --no-build`,
  build as yourself (`nix build --no-link
  .#nixosConfigurations.$(uname -n).config.system.build.toplevel`). No
  imperative installs (nix-env, nix profile, flatpak install, editing /etc)
  except to diagnose.
- Applying needs Jeff's sudo password, which you don't have: build
  (`just diff`), then ask him to run `just try` (until the next reboot) or
  `just switch` (permanent) himself, e.g. `! just try` in the prompt.
  `just revert` undoes a try, `just rollback` goes back a generation.
- Low-risk additions Jeff asked for (an app, a CLI tool, a font): build, have
  him `just switch`, confirm it's there. Anything that could break the
  session or the next boot (desktop, display, input, networking, audio, boot,
  disks, users, services, kernel): build, have him `just try`, check it
  yourself, tell Jeff what to look at, and ask "keep it?". Keep: `just
  switch`. Not right: `just revert`. If a switch went wrong: `just rollback`
  and say what happened.
- Ask first for commits, pushes, sudo, deleting data, and anything Jeff didn't
  ask for.
- Can't be fixed from here (hardware, an upstream bug, a missing package)? Say
  so and suggest the next step. A problem left open goes in README's Open TODOs
  (host, date seen, what was tried); a lasting preference in Preferences above;
  a lesson in Lessons learned.
- Verify before claiming; a check that didn't run didn't pass; never present a
  guess as fact; say plainly when something is degraded or skipped; "done"
  means everything Jeff raised.

## Permissions

Interactive Claude sessions in this repo use `.claude/settings.json` (allow
read/build; always ask for try, switch, revert, rollback, commit, push, sudo,
`rm -rf`, `git reset --hard`, `nix eval` and web fetches; never read SSH/GPG/sops keys, `.env` or
`/run/secrets`). The security model is in README "Security"; keep it true.

## Lessons learned

- Root never evaluates `~/nixos` (Nix's libgit2 refuses a repo owned by
  another user): `nh` and `nixos-rebuild --sudo` build as you and only
  activate as root; the nightly update builds from GitHub. Don't run
  `sudo nixos-rebuild --flake ~/nixos`, and don't add a git safe.directory.
- pkexec on NixOS 26.11: the setuid wrapper is opt-in
  (`security.polkit.enablePkexecWrapper`, on in `base/desktop.nix`). Programs
  started through it get `PATH=/usr/bin:/bin:...`, empty on NixOS: wrap them
  with a real PATH and call `/run/wrappers/bin/pkexec` by path (see the
  btrfs-assistant fix in `packages/btrfs-assistant.nix`).
- Root in disguise: the `podman` group (root's podman socket), `libvirtd`,
  `docker`, and Nix `trusted-users`. Nobody joins `podman`/`docker`
  (rootless needs no group); `libvirtd` is admins only; `trusted-users` stays root only (deploys build
  on the target instead). The boot menu editor stays off.
- Just recipe arguments go through `quote()`: a bare `{{ arg }}` is pasted
  into the shell, so an argument could run commands.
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
- Activation scripts run with a near-empty PATH. Anything that depends on
  it gets a wrong answer without failing: `kbuildsycoca6` silently dropped
  apps with `TryExec` (kitty), so pins went generic after every switch.
  Give such steps the session's PATH (see `rebuildSycoca` in `base/desktop.nix`).
- `nix flake check --no-build` doesn't fully evaluate hosts (it only sees
  that each toplevel is a derivation): a broken `.override` inside a service
  passed it. Force everything with `nix eval --raw
  .#nixosConfigurations.<h>.config.system.build.toplevel.drvPath`.
- Overriding a nixpkgs package that a NixOS module calls `.override` on:
  use `prev.<pkg>.overrideAttrs` in the overlay, not a `callPackage`
  wrapper, or the module's override hits the wrapper (fw-fanctrl).
- Don't take package metadata on trust: the Vocalinux "Flatpak" didn't exist
  and Brother re-packed the QL-1100 RPM; verify sources and hashes.
