# Run `just` to list recipes. `h` defaults to this machine's hostname.

set shell := ["bash", "-euo", "pipefail", "-c"]

host := `uname -n`

# Bare `just`: the `sys` menu when it's installed and interactive, else the list
[private]
default:
    #!/usr/bin/env bash
    if command -v sys >/dev/null && [ -t 0 ]; then exec sys; else just --list --unsorted; fi

# ---- understand ------------------------------------------------------------

# Everything on a host: aspects, enabled services/programs, packages
[group('look')]
show h=host:
    nix eval --json .#inventory.{{ h }} | jq

# Just the aspects (features, roles, traits) a host ends up with
[group('look')]
aspects h=host:
    @nix eval --json .#inventory.{{ h }}.aspects | jq -r '.[]' | column

# How two hosts differ: just compare fw13 fwdesktop
[group('look')]
compare a b:
    @diff --color=always -u \
      <(nix eval --json .#inventory.{{ a }} | jq 'del(.host)') \
      <(nix eval --json .#inventory.{{ b }} | jq 'del(.host)') || true

# Which files set an option, and its final value: just why services.openssh.enable
[group('look')]
why option h=host:
    @nix eval --json .#nixosConfigurations.{{ h }}.options.{{ option }}.files \
      | jq -r '.[]' | sed -E 's|^/nix/store/[^/]+-source/||'
    @echo "= $(nix eval --json .#nixosConfigurations.{{ h }}.config.{{ option }})"

# Explore a host's config interactively (try: config.services.<TAB>)
[group('tools')]
repl h=host:
    nix repl .#nixosConfigurations.{{ h }}

# Uncommitted changes apps made to their writable configs in ./config
[group('look')]
drift:
    @git status --short config/ && git diff --stat config/

# Which hosts/users have a package, and what adds it: just has firefox [host]
[group('look')]
has pkg h="":
    #!/usr/bin/env bash
    set -euo pipefail
    pkg={{ quote(pkg) }}
    [[ "$pkg" =~ ^[A-Za-z0-9._+-]+$ ]] || { echo "not a package name: $pkg" >&2; exit 1; }
    hosts={{ quote(h) }}
    [[ -n "$hosts" ]] || hosts=$(nix eval --json .#nixosConfigurations --apply builtins.attrNames | jq -r '.[]')
    for host in $hosts; do
      nix eval --json ".#lib.whereIs.$host" --apply "f: f \"$pkg\"" | jq -r --arg h "$host" --arg pkg "$pkg" '
        def where: sub("^/nix/store/[^/]+-source/"; "")
          | sub(", via option flake\\.modules\\.[^.]+\\.(?<a>.*)$"; "  (aspect \(.a))")
          | if startswith("nixos/") then "nixpkgs: " + . + "  (enabled by a NixOS option)" else . end;
        if (.system + .home + .homePrograms + .flatpaks | length) == 0 then "\($h): -"
        else "\($h):",
          (.system[] | "  system   <- \(where)"),
          (.homePrograms[] as $u | "  home     <- user \($u): programs.\($pkg).enable"),
          ((.home - .homePrograms)[] | "  home     <- user \(.)"),
          (.flatpaks[] | "  flatpak  <- \(.)")
        end'
    done
    echo "files mentioning '$pkg':"
    grep -rlw --include='*.nix' --exclude-dir=flake -- "$pkg" modules | sed 's/^/  /' || echo "  (none)"

# Search nixpkgs (your pinned version) and Flathub: just search obsidian
[group('look')]
search term:
    @NIXPKGS_ALLOW_UNFREE=1 nix search --impure --inputs-from . nixpkgs {{ quote(term) }} 2> >(grep -v 'evaluation warning' >&2)
    @if command -v flatpak >/dev/null; then echo "--- Flathub"; flatpak search {{ quote(term) }}; fi

# ---- argus -----------------------------------------------------------------

# Run an Argus check-up now and show the report
[group('argus')]
checkup:
    argus check --force && argus last

# Work through the latest check-up report with the agent
[group('argus')]
review:
    argus review

# ---- create ----------------------------------------------------------------

# New person: just new-user alice "Alice Smith"   (then import `alice` on a host)
[group('create')]
new-user name fullname=name:
    #!/usr/bin/env bash
    set -euo pipefail
    name={{ quote(name) }}; full={{ quote(fullname) }}
    [[ "$name" =~ ^[a-z_][a-z0-9_-]*$ ]] || { echo "invalid username: $name (lowercase, digits, - _)" >&2; exit 1; }
    [[ "$full" != *'"'* && "$full" != *'\'* ]] || { echo "full name can't contain \" or \\" >&2; exit 1; }
    file="modules/users/$name.nix"
    just _check-new "$name" "$file"
    cat > "$file" <<EOF
    # $full. Import \`$name\` on a host to give them an account there.
    { config, ... }:
    let
      top = config;
    in
    {
      flake.modules.nixos.$name = {
        my.users.$name = {
          fullName = "$full";
          # admin = true; # can sudo and change the system
          # sshKeys = [ "ssh-ed25519 AAAA..." ];
        };
        home-manager.users.$name.imports = [ top.aspects.homeManager.$name ];
      };

      # Only for $full, on every host they're on.
      flake.modules.homeManager.$name =
        { pkgs, ... }:
        {
          # home.packages = with pkgs; [ ];
        };
    }
    EOF
    just _created "$file" "add \`$name\` to a host's imports, under '# who uses it'"

# New feature: just new-feature dev rust   (then add `rust` to a role or host)
[group('create')]
new-feature area name:
    #!/usr/bin/env bash
    set -euo pipefail
    area={{ quote(area) }}; name={{ quote(name) }}
    [[ "$area" =~ ^[a-z][a-z0-9-]*$ && "$name" =~ ^[a-z][a-z0-9-]*$ ]] || { echo "use lowercase names: just new-feature <area> <name>" >&2; exit 1; }
    file="modules/features/$area/$name.nix"
    just _check-new "$name" "$file"
    mkdir -p "modules/features/$area"
    cat > "$file" <<EOF
    # $name: TODO one line on what this is.
    { config, ... }:
    let
      top = config;
    in
    {
      # System side: packages for everyone, services, firewall, groups (my.userGroups).
      flake.modules.nixos.$name =
        { pkgs, ... }:
        {
          environment.systemPackages = with pkgs; [
          ];
          # Brings the Home Manager side along. Delete this line and the block
          # below if the feature has no per-user config.
          home-manager.sharedModules = [ top.aspects.homeManager.$name ];
        };

      # User side, for every user on the host: programs.<app> config, dotfiles.
      flake.modules.homeManager.$name =
        { pkgs, ... }:
        {
          # programs.<app>.enable = true;
        };
    }
    EOF
    just _created "$file" "add \`$name\` to a role in modules/roles/ (or a host's imports)"

# New host: just new-host laptop2   (then fill in hardware + disk)
[group('create')]
new-host name:
    #!/usr/bin/env bash
    set -euo pipefail
    name={{ quote(name) }}
    [[ "$name" =~ ^[a-z][a-z0-9-]*$ ]] || { echo "invalid hostname: $name (lowercase, digits, -)" >&2; exit 1; }
    dir="modules/hosts/$name"
    [[ ! -e "$dir" ]] || { echo "$dir already exists" >&2; exit 1; }
    mkdir -p "$dir"
    cat > "$dir/default.nix" <<EOF
    # $name: TODO what machine this is.
    { config, ... }:
    {
      configurations.nixos.$name.module = {
        imports =
          with config.aspects.nixos;
          [
            # what kind of machine (+ laptop, framework, ...)
            core
            disk
            # who uses it
            jsm
            # what it's for
            workstation
          ]
          ++ [ ./_hardware.nix ];

        # ---- host-specific settings ----------------------------------------
        my.disk.device = "/dev/disk/by-id/TODO";
      };
    }
    EOF
    cat > "$dir/_hardware.nix" <<EOF
    # Replace with the relevant parts of, on the machine itself:
    #   nixos-generate-config --no-filesystems --show-hardware-config
    {
      hardware.enableRedistributableFirmware = true;
    }
    EOF
    git add --intent-to-add "$dir/default.nix" "$dir/_hardware.nix"
    echo "created $dir/default.nix and $dir/_hardware.nix"
    echo "next: fill in _hardware.nix and my.disk.device, adjust imports, then: just diff $name"

# (helper) refuse to overwrite a file or reuse an aspect name
_check-new name file:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ ! -e {{ quote(file) }} ]] || { echo {{ quote(file) }} already exists >&2; exit 1; }
    if grep -rqE 'flake\.modules\.(nixos|homeManager)\.{{ name }}([ .=]|$)' modules; then
      echo "'{{ name }}' is already an aspect (a feature, role or user); pick another name" >&2; exit 1
    fi

# (helper) stage a new file so the flake can see it, and say what's next
_created file next:
    @git add --intent-to-add {{ quote(file) }}
    @echo created {{ quote(file) }}
    @echo next: {{ quote(next) }}

# ---- change ----------------------------------------------------------------

# Build a host and show what would change, without activating
[group('change')]
diff h=host:
    nh os build . --hostname {{ h }}

# Build and activate this machine (now and on next boot)
[group('change')]
switch:
    #!/usr/bin/env bash
    set -euo pipefail
    if systemctl cat nixos-apply.service >/dev/null 2>&1; then
      # Passwordless (Argus hosts): show what changes, then apply via nixos-apply.
      nh os build .
      echo "Applying..."
      if systemctl start nixos-apply; then echo "Applied."; else
        journalctl -u nixos-apply -n 40 --no-pager; exit 1; fi
    else
      nh os switch .
    fi

# Try this machine's config until the next reboot (passwordless on Argus hosts)
[group('change')]
try:
    #!/usr/bin/env bash
    set -euo pipefail
    if systemctl cat nixos-try.service >/dev/null 2>&1; then
      nh os build .
      echo "Trying (until the next reboot)..."
      if systemctl start nixos-try; then
        echo "Active until reboot. Keep it: just switch. Undo: just revert."
      else
        journalctl -u nixos-try -n 40 --no-pager; exit 1
      fi
    else
      nh os test .
    fi

# Undo a tried change: back to the saved system (passwordless on Argus hosts)
[group('change')]
revert:
    #!/usr/bin/env bash
    if systemctl cat nixos-revert.service >/dev/null 2>&1; then
      systemctl start nixos-revert && echo "Reverted to the saved system."
    else
      sudo /nix/var/nix/profiles/system/bin/switch-to-configuration test
    fi

# Go back to the previous generation (passwordless on Argus hosts)
[group('change')]
[confirm('Switch back to the previous generation?')]
rollback:
    #!/usr/bin/env bash
    if systemctl cat nixos-rollback.service >/dev/null 2>&1; then
      systemctl start nixos-rollback && echo "Rolled back."
    else
      sudo nixos-rebuild switch --rollback
    fi

# Update all flake inputs, then show what changed
[group('change')]
update:
    nix flake update
    just diff

# Automatic updates: last run, restart pending?, next run
[group('look')]
update-status:
    #!/usr/bin/env bash
    echo "last successful update: $(cat /var/lib/auto-upgrade/last-success 2>/dev/null || echo never)"
    if [ "$(readlink -f /run/current-system)" != "$(readlink -f /nix/var/nix/profiles/system)" ]; then
      echo "restart pending:        yes, restart to finish updating"
    else
      echo "restart pending:        no"
    fi
    git diff --quiet flake.lock && echo "flake.lock:             committed" \
      || echo "flake.lock:             updated, not committed yet (git commit flake.lock)"
    systemctl list-timers auto-upgrade.timer --no-pager | head -2
    if systemctl is-failed --quiet auto-upgrade.service; then
      echo; echo "LAST RUN FAILED (nothing changed):"
      journalctl -u auto-upgrade.service -n 25 --no-pager
    fi

# Build here, activate on another machine over SSH: just deploy fwdesktop
[group('change')]
[confirm('Build here and switch that machine over SSH?')]
deploy h:
    nixos-rebuild switch --flake .#{{ h }} --target-host {{ h }} --sudo

# Boot a host's config in a throwaway QEMU VM: just vm fw13
[group('change')]
vm h="vm":
    nixos-rebuild build-vm --flake .#{{ h }}
    ./result/bin/run-{{ h }}-vm

# ---- disk encryption -------------------------------------------------------

# Which unlock methods this machine's disk has (passphrase, TPM, recovery key)
[group('encryption')]
encryption-status:
    sudo systemd-cryptenroll /dev/disk/by-partlabel/disk-main-root

# Unlock via the TPM, tied to Secure Boot. With a PIN: just enroll-tpm pin
[group('encryption')]
[confirm('Replace the TPM unlock enrollment on this disk?')]
enroll-tpm pin="":
    #!/usr/bin/env bash
    set -euo pipefail
    if ! bootctl status 2>/dev/null | grep -q 'Secure Boot: enabled'; then
      echo "Turn on Secure Boot first (features/system/secure-boot.nix): the TPM" >&2
      echo "binding relies on it to refuse unlocking for untrusted boots." >&2
      exit 1
    fi
    args=(--wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs=7)
    [ {{ quote(pin) }} = pin ] && args+=(--tpm2-with-pin=yes)
    sudo systemd-cryptenroll "${args[@]}" /dev/disk/by-partlabel/disk-main-root

# Create a recovery key. It's printed once: store it in Bitwarden.
[group('encryption')]
recovery-key:
    sudo systemd-cryptenroll --recovery-key /dev/disk/by-partlabel/disk-main-root

# ---- maintain --------------------------------------------------------------

# Evaluate every host and run checks (formatting and lint included)
[group('tools')]
check:
    nix flake check

# Format and lint all Nix files (nixfmt, statix, deadnix); review the diff after
[group('tools')]
fmt:
    nix fmt

# Edit encrypted secrets
[group('tools')]
secrets file="secrets/common.yaml":
    sops {{ file }}

# Re-encrypt all secrets after adding a key to .sops.yaml
[group('tools')]
[confirm('Re-encrypt every secrets file for the keys in .sops.yaml?')]
rekey:
    for f in secrets/*.yaml; do sops updatekeys -y "$f"; done
