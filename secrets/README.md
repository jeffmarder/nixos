# Secrets (sops-nix)

Encrypted YAML files live here and are safe to commit. Each value is encrypted
for a list of keys (`.sops.yaml`): my SSH key, so I can edit, and each host's,
so it can decrypt at boot. Decrypted values land in `/run/secrets/<name>` (RAM,
root-only by default). They never go into the Nix store or git in plain text.

## Editing

`sops secrets/common.yaml` opens the file decrypted in $EDITOR and encrypts
it again on save (`sops` comes with this repo's dev shell: direnv loads it
when you `cd` here, or run `nix develop`). It unlocks with my SSH key, `~/.ssh/id_ed25519` (the one I
copy to every machine; sops asks for its passphrase if it has one). Every host decrypts `common.yaml` at activation, so a secret
the config declares must exist in the file, or the build fails.

## What goes in common.yaml

```yaml
controld-dns: 76.76.2.22#<resolver-id>.dns.controld.com   # from the old ~/.zshrc
wifi:
  home: <wifi password>        # one key per network in users/jsm/network.nix
```

Add matching entries to `networks` in `users/jsm/network.nix`
(name = key under `wifi:`).

## Adding a host

A machine decrypts with its own SSH host key (created at install). On the
new machine, after connecting to Wi-Fi by hand once and copying my SSH keys
to `~/.ssh`:

```sh
cd ~/nixos && just register-host
```

It adds the machine's key to `.sops.yaml`, re-encrypts the secrets for it
(unlocking with my SSH key), commits, pushes and switches. From then on the
declared Wi-Fi and other secrets work there; delete the hand-made Wi-Fi
connection in System Settings. Safe to run again.

Optional, to have secrets work on the very first boot: create the host key
in the installer before `nixos-install`, register its public key from
another machine, and rekey:

```sh
ssh-keygen -t ed25519 -N "" -f /mnt/etc/ssh/ssh_host_ed25519_key
```

## Using a secret in a module

```nix
sops.secrets.borg-passphrase = { };                 # key in common.yaml
services.borgbackup.jobs.home.encryption.passCommand =
  "cat ${config.sops.secrets.borg-passphrase.path}";
```

Options: `owner`, `mode`, `restartUnits`, `sopsFile` (per-host file),
and `sops.templates` to render a whole config file with secrets substituted in.

## Candidates

- user password hash (`hashedPasswordFile`, then `users.mutableUsers = false`)
- NetBird setup key, Borg passphrase, API tokens for services
