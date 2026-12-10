# Run `just` to list recipes. `h` defaults to this machine's hostname.

set shell := ["bash", "-euo", "pipefail", "-c"]

host := `uname -n`

# Bare `just`: list the recipes
[private]
default:
    @just --list --unsorted

# ---- look ------------------------------------------------------------------

# What's on a machine: accounts, open ports, services, apps, per person
[group('look')]
show h=host:
    @nix eval --raw {{ quote(".#inventory.show." + h) }}

# Only the differences between two machines: just compare fw13 vm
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

# Search nixpkgs (your pinned version) and Flathub: just search obsidian
[group('look')]
search term:
    @NIXPKGS_ALLOW_UNFREE=1 nix search --impure --inputs-from . nixpkgs {{ quote(term) }} 2> >(grep -v 'evaluation warning' >&2)
    @if command -v flatpak >/dev/null; then echo "--- Flathub"; flatpak search {{ quote(term) }}; fi

# ---- change ----------------------------------------------------------------
# switch/try/rollback ask for your sudo password: they change the system.

# Build a host and show what would change, without activating
[group('change')]
diff h=host:
    nh os build . --hostname {{ quote(h) }}

# Build this machine's config, show what changes, apply it for good
[group('change')]
switch:
    nh os switch --ask .

# Same, but only until the next reboot (keep: switch, undo: revert)
[group('change')]
try:
    nh os test --ask .

# Undo a try: activate the saved system again
[group('change')]
[confirm('Undo the try and go back to the saved system?')]
revert:
    sudo /nix/var/nix/profiles/system/bin/switch-to-configuration test

# Go back to the previous generation
[group('change')]
[confirm('Switch back to the previous generation?')]
rollback:
    sudo nixos-rebuild switch --rollback

# Switch another machine over SSH (it builds; asks for its sudo password): just deploy fwdesktop
[group('change')]
[confirm('Build on that machine and switch it over SSH?')]
deploy h:
    nixos-rebuild switch --flake {{ quote(".#" + h) }} --target-host {{ quote(h) }} --build-host {{ quote(h) }} --sudo --ask-sudo-password

# Boot a host's config in a throwaway QEMU VM: just vm fw13
[group('change')]
vm h="vm":
    nixos-rebuild build-vm --flake {{ quote(".#" + h) }}
    {{ quote("./result/bin/run-" + h + "-vm") }}

# Build the installer ISO into iso/ (git-ignored): boot it, then `sudo install-host`
[group('change')]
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

# ---- secrets ---------------------------------------------------------------
# Edit them with: sops secrets/common.yaml   (secrets/README.md)

# Re-encrypt all secrets after adding a key to .sops.yaml
[group('secrets')]
[confirm('Re-encrypt every secrets file for the keys in .sops.yaml?')]
rekey:
    for f in secrets/*.yaml; do sops updatekeys -y "$f"; done

# On a new machine, once ~/.ssh has my keys: let it read secrets, commit, push, switch
[group('secrets')]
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
