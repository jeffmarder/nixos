# Run `just` to list recipes. `h` defaults to this machine's hostname.

set shell := ["bash", "-euo", "pipefail", "-c"]

host := `uname -n`

# Bare `just`: list the recipes
[private]
default:
    @just --list --unsorted

# ---- understand ------------------------------------------------------------

# Everything on a machine, from its real config: just show fw13
[group('look')]
show h=host:
    @nix eval --raw {{ quote(".#inventory.show." + h) }}

# How two machines differ: just compare fw13 fwdesktop
[group('look')]
compare a b=host:
    #!/usr/bin/env bash
    set -euo pipefail
    a={{ quote(a) }}; b={{ quote(b) }}
    la=$(nix eval --raw ".#inventory.list.$a" | sort); lb=$(nix eval --raw ".#inventory.list.$b" | sort)
    echo "Only on $a:"; comm -23 <(echo "$la") <(echo "$lb") | sed 's/^/  /'
    echo; echo "Only on $b:"; comm -13 <(echo "$la") <(echo "$lb") | sed 's/^/  /'

# Which machines have a program, and which file adds it: just has rewind
[group('look')]
has pkg:
    #!/usr/bin/env bash
    set -euo pipefail
    pkg={{ quote(pkg) }}
    [[ "$pkg" =~ ^[A-Za-z0-9._+-]+$ ]] || { echo "not a package name: $pkg" >&2; exit 1; }
    nix eval --raw .#inventory.has --apply "f: f \"$pkg\""

# Which files set an option, and its final value: just why services.openssh.enable
[group('look')]
why option h=host:
    @nix eval --json {{ quote(".#nixosConfigurations." + h + ".options." + option + ".files") }} \
      | jq -r '.[]' | sed -E 's|^/nix/store/[^/]+-source/||'
    @echo "= $(nix eval --json {{ quote(".#nixosConfigurations." + h + ".config." + option) }})"

# Explore a host's config interactively (try: config.services.<TAB>)
[group('tools')]
repl h=host:
    nix repl {{ quote(".#nixosConfigurations." + h) }}

# Uncommitted changes apps made to their writable configs in ./config
[group('look')]
drift:
    @git status --short config/
    @git diff --stat HEAD -- config/
    @if test -f /etc/nixos-preferences/zed/settings.json; then diff -q /etc/nixos-preferences/zed/settings.json config/zed/settings.json || test "$?" = 1; fi

# Select tracked Zed preference hunks to stage
[group('change')]
adopt app:
    @test {{ quote(app) }} = zed || { echo "Supported writable preference: zed" >&2; exit 2; }
    python3 lib/preferences.py adopt

# Deliver the running system's Zed settings, deferring competing edits by default
[group('change')]
sync-zed choice="later":
    python3 lib/preferences.py {{ quote(choice) }}

# Capture supported KDE preferences from this account
[group('change')]
capture app:
    @test {{ quote(app) }} = plasma || { echo "Supported capture: plasma" >&2; exit 2; }
    bash users/jsm/capture-plasma.sh

# Adopt an installed stable Flathub app or a bare uv tool into one scope
[group('change')]
adopt-tool kind name scope:
    python3 lib/adopt-tool.py {{ quote(kind) }} {{ quote(name) }} {{ quote(scope) }}


# Search nixpkgs (your pinned version) and Flathub: just search obsidian
[group('look')]
search term:
    @NIXPKGS_ALLOW_UNFREE=1 nix search --impure --inputs-from . nixpkgs {{ quote(term) }} 2> >(grep -v 'evaluation warning' >&2)
    @if command -v flatpak >/dev/null; then echo "--- Flathub"; flatpak search {{ quote(term) }}; fi

# ---- create ----------------------------------------------------------------

# New person: just new-user alice "Alice Smith"   (then add users.alice to a host)
[group('create')]
new-user name fullname=name:
    #!/usr/bin/env bash
    set -euo pipefail
    name={{ quote(name) }}; full={{ quote(fullname) }}
    [[ "$name" =~ ^[a-z_][a-z0-9_-]*$ ]] || { echo "invalid username: $name (lowercase, digits, - _)" >&2; exit 1; }
    [[ "$full" != *'"'* && "$full" != *'\'* ]] || { echo "full name can't contain \" or \\" >&2; exit 1; }
    [[ "$full" != *'${'* && "$full" != *[[:cntrl:]]* ]] || { echo "Use a single-line literal name." >&2; exit 1; }
    file="users/$name.nix"
    [[ ! -e "$file" && ! -e "users/$name" ]] || { echo "$file already exists" >&2; exit 1; }
    cat > "$file" <<EOF
    # $full. A host that imports this file gets their account.
    {
      users.users.$name = {
        isNormalUser = true;
        description = "$full";
        extraGroups = [ "networkmanager" ]; # + "wheel" for an admin
        # openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAA..." ];
      };

      # Only for $full, on every host they're on.
      home-manager.users.$name = { };
    }
    EOF
    just _created "$file" "add users.$name to a host's imports"

# New role: just new-role music "Music production"   (then add it to hosts' imports)
[group('create')]
new-role name description:
    #!/usr/bin/env bash
    set -euo pipefail
    name={{ quote(name) }}; desc={{ quote(description) }}
    [[ "$name" =~ ^[a-z][a-z0-9-]*$ ]] || { echo "use a lowercase name: just new-role <name> <description>" >&2; exit 1; }
    file="roles/$name.nix"
    [[ ! -e "$file" ]] || { echo "$file already exists" >&2; exit 1; }
    cat > "$file" <<EOF
    # $desc.
    { pkgs, ... }:
    {
      # System side: packages for everyone, services, firewall, groups.
      environment.systemPackages = with pkgs; [
      ];

      # Every user's side (programs.<app>, dotfiles). Delete if not needed.
      home-manager.sharedModules = [
        {
          # programs.<app>.enable = true;
        }
      ];
    }
    EOF
    just _created "$file" "add $name to the imports of the hosts that should have it"

# New host: just new-host laptop2   (then fill in hardware + disk)
[group('create')]
new-host name:
    #!/usr/bin/env bash
    set -euo pipefail
    name={{ quote(name) }}
    [[ "$name" =~ ^[a-z][a-z0-9-]*$ ]] || { echo "invalid hostname: $name (lowercase, digits, -)" >&2; exit 1; }
    dir="hosts/$name"
    [[ ! -e "$dir" ]] || { echo "$dir already exists" >&2; exit 1; }
    mkdir -p "$dir"
    cat > "$dir/default.nix" <<EOF
    # $name: TODO what machine this is.
    { roles, users, ... }:
    {
      imports = with roles; [
        ./hardware.nix

        # what it is (roles/: laptop, framework, vm-guest, ...)

        users.jsm

        productivity
      ];

      my.disk.device = "/dev/disk/by-id/TODO";
    }
    EOF
    cat > "$dir/hardware.nix" <<EOF
    # Replace with the relevant parts of, on the machine itself:
    #   nixos-generate-config --no-filesystems --show-hardware-config
    {
      hardware.enableRedistributableFirmware = true;
    }
    EOF
    git add --intent-to-add "$dir/default.nix" "$dir/hardware.nix"
    echo "created $dir/default.nix and $dir/hardware.nix"
    echo "next: add \"$name\" to the host list in flake.nix,"
    echo "      fill in hardware.nix and my.disk.device, adjust imports, then: just diff $name"

# (helper) stage a new file so the flake can see it, and say what's next
_created file next:
    @git add --intent-to-add {{ quote(file) }}
    @echo created {{ quote(file) }}
    @echo next: {{ quote(next) }}

# ---- change ----------------------------------------------------------------

# Add a nixpkgs package to one scope (edit only)
[group('change')]
add name scope:
    bash lib/edit-packages.sh add {{ quote(name) }} {{ quote(scope) }}

# Remove a package from one scope (edit only)
[group('change')]
remove name scope:
    bash lib/edit-packages.sh remove {{ quote(name) }} {{ quote(scope) }}

# Integrate committed HEAD, validate every host, optionally build one, then confirm publication
[group('change')]
publish build_host="":
    bash base/updates/publish.sh publish {{ quote(build_host) }}

# Set a pending publication aside, preserving its entire worktree
[group('change')]
publish-defer:
    bash base/updates/publish.sh defer

# List deferred candidates, or restore one for review
[group('change')]
publish-resume id="":
    bash base/updates/publish.sh resume {{ quote(id) }}

# Revalidate the current candidate after resolving a conflict
[group('change')]
publish-continue build_host="":
    bash base/updates/publish.sh continue {{ quote(build_host) }}

# Resolve one publication conflict, or defer it and keep both versions
[group('change')]
resolve path choice:
    bash base/updates/publish.sh resolve {{ quote(path) }} {{ quote(choice) }}

# Refresh only published inputs in an isolated clone, validate, then publish
[group('change')]
[confirm('Update and publish the shared lockfile if validation succeeds?')]
refresh:
    bash base/updates/publish.sh refresh

# Build a host and show what would change, without activating
[group('change')]
diff h=host:
    nh os build . --hostname {{ quote(h) }}

# Preview a system and keep that exact build (during a trial, keep the tried system)
[group('change')]
switch:
    bash base/updates/preview.sh apply

# Preview and temporarily activate this checkout; keep with switch, undo with revert
[group('change')]
try:
    bash base/updates/preview.sh try

# Restore what was running before Try, preserving the queued boot generation
[group('change')]
[confirm('Restore the system running before Try?')]
revert:
    systemctl start nixos-revert

# Go back to the previous generation
[group('change')]
[confirm('Switch back to the previous generation?')]
rollback:
    systemctl start nixos-rollback && echo "Rolled back."

# Stage the published commit for the next boot
[group('change')]
[confirm('Fetch the published commit and stage it for the next boot?')]
update:
    systemctl start auto-upgrade

# Show the published update, running and queued systems, and any active trial
[group('look')]
update-status mode="offline":
    #!/usr/bin/env bash
    set -eu
    mode={{ quote(mode) }}
    if [[ "$mode" == online ]]; then
      remote=$(git ls-remote --heads origin refs/heads/published)
      echo "published on origin:    ${remote:-no published branch}"
    elif [[ "$mode" != offline ]]; then echo "Choose offline or online." >&2; exit 2; fi
    if [[ -f /var/lib/auto-upgrade/held-revision ]]; then
      echo "rolled-back revision:   $(cat /var/lib/auto-upgrade/held-revision)"
    fi
    echo "local checkout:         $(git rev-parse --short HEAD)$(git diff --quiet HEAD -- || echo ' (edited)')"
    echo "running revision:       $(/run/current-system/sw/bin/nixos-version --configuration-revision 2>/dev/null || echo 'local or unknown')"
    echo "last successful update: $(cat /var/lib/auto-upgrade/last-success 2>/dev/null || echo never)"
    echo "last staged revision:   $(cat /var/lib/auto-upgrade/published-revision 2>/dev/null || echo unknown)"
    echo "running:                $(realpath -e /run/current-system)"
    echo "queued for next boot:   $(realpath -e /nix/var/nix/profiles/system)"
    if [[ -e /run/nixos-trial/before ]]; then
      echo "trial:                  $(readlink /run/nixos-trial/tried || echo incomplete)"
      echo "revert will restore:    $(readlink /run/nixos-trial/before)"
    fi
    systemctl list-timers auto-upgrade.timer --no-pager
    if systemctl is-failed --quiet auto-upgrade.service; then
      journalctl -u auto-upgrade.service -n 25 --no-pager
      exit 1
    fi

# Switch another machine over SSH (it builds; asks for its sudo password): just deploy fwdesktop
[group('change')]
[confirm('Build on that machine and switch it over SSH?')]
deploy h:
    bash base/updates/deploy.sh {{ quote(h) }}

# Boot a host's config in a throwaway QEMU VM: just vm fw13
[group('change')]
vm h="vm":
    nixos-rebuild build-vm --flake {{ quote(".#" + h) }}
    {{ quote("./result/bin/run-" + h + "-vm") }}

# Build the installer ISO into iso/ (git-ignored): boot it, then `sudo install-host`
[group('create')]
iso:
    installer/build-iso.sh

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
      echo "Turn on Secure Boot first (roles/secure-boot.nix): the TPM" >&2
      echo "binding relies on it to refuse unlocking for untrusted boots." >&2
      exit 1
    fi
    args=(--wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs=7)
    [ {{ quote(pin) }} = pin ] && args+=(--tpm2-with-pin=yes)
    sudo systemd-cryptenroll "${args[@]}" /dev/disk/by-partlabel/disk-main-root

# Create a recovery key. It's printed once: store it in 1Password.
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
    sops {{ quote(file) }}

# Re-encrypt all secrets after adding a key to .sops.yaml
[group('tools')]
[confirm('Re-encrypt every secrets file for the keys in .sops.yaml?')]
rekey:
    for f in secrets/*.yaml; do sops updatekeys -y "$f"; done

# On a new machine, once ~/.ssh has my keys: let it read secrets, commit, push, switch
[group('create')]
[confirm('Register this machine for secrets, re-encrypt, commit, push and switch?')]
register-host:
    #!/usr/bin/env bash
    set -euo pipefail
    # The tools (sops, ssh-to-age, yq) come from the dev shell.
    command -v yq >/dev/null || exec nix develop --command just --yes register-host
    name=$(uname -n)
    [ -r ~/.ssh/id_ed25519.pub ] || { echo "Copy your SSH keys to ~/.ssh first (id_ed25519 and .pub)." >&2; exit 1; }
    me=$(cut -d' ' -f1,2 ~/.ssh/id_ed25519.pub)
    grep -qF "$me" .sops.yaml || { echo "~/.ssh/id_ed25519 isn't one of the keys in .sops.yaml, so it can't unlock the secrets." >&2; exit 1; }
    key=$(ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub)
    if grep -q "$key" .sops.yaml; then
      echo "$name is already in .sops.yaml."
    else
      KEY=$key NAME=$name yq -i '.creation_rules[0].key_groups[0].age += [strenv(KEY)] | .creation_rules[0].key_groups[0].age[-1] line_comment = strenv(NAME)' .sops.yaml
      echo "Added $name to .sops.yaml."
    fi
    for f in secrets/*.yaml; do sops updatekeys -y "$f"; done
    git add .sops.yaml secrets/
    git diff --cached --quiet || git commit -m "Secrets: register $name"
    git push || { git pull --rebase && git push; }
    just switch
