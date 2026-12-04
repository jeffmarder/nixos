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
    @git status --short config/ && git diff --stat config/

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
    file="users/$name.nix"
    [[ ! -e "$file" && ! -e "users/$name" ]] || { echo "$file already exists" >&2; exit 1; }
    cat > "$file" <<EOF
    # $full. A host that imports this file gets their account.
    { pkgs, ... }:
    {
      users.users.$name = {
        isNormalUser = true;
        description = "$full";
        extraGroups = [ "networkmanager" ]; # + "wheel" for an admin
        # openssh.authorizedKeys.keys = [ "ssh-ed25519 AAAA..." ];
        initialPassword = "changeme"; # first boot only; then change it with passwd
      };

      # Only for $full, on every host they're on.
      home-manager.users.$name = {
        home.packages = with pkgs; [ ];
      };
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

# Build a host and show what would change, without activating
[group('change')]
diff h=host:
    nh os build . --hostname {{ quote(h) }}

# Build and activate this machine (now and on next boot), passwordless
[group('change')]
switch:
    nh os build .
    @echo "Applying..."
    @systemctl start nixos-apply && echo "Applied." || { journalctl -u nixos-apply -n 40 --no-pager; exit 1; }

# Try this machine's config until the next reboot (keep: switch, undo: revert)
[group('change')]
try:
    nh os build .
    @echo "Trying (until the next reboot)..."
    @systemctl start nixos-try && echo "Active until reboot. Keep it: just switch. Undo: just revert." \
      || { journalctl -u nixos-try -n 40 --no-pager; exit 1; }

# Undo a tried change: back to the saved system
[group('change')]
revert:
    systemctl start nixos-revert && echo "Reverted to the saved system."

# Go back to the previous generation
[group('change')]
[confirm('Switch back to the previous generation?')]
rollback:
    systemctl start nixos-rollback && echo "Rolled back."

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

# Switch another machine over SSH (it builds; asks for its sudo password): just deploy fwdesktop
[group('change')]
[confirm('Build on that machine and switch it over SSH?')]
deploy h:
    nixos-rebuild switch --flake {{ quote(".#" + h) }} --build-host {{ quote(h) }} --target-host {{ quote(h) }} --sudo --ask-sudo-password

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
