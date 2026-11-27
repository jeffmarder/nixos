# Secrets (sops-nix)

Encrypted YAML files live here and are safe to commit. Each value is encrypted
for a list of age keys (`.sops.yaml`): mine, so I can edit, and each host's,
so it can decrypt at boot. Decrypted values land in `/run/secrets/<name>` (RAM,
root-only by default). They never go into the Nix store or git in plain text.

## One-time setup (on whatever machine you edit from)

```sh
nix develop                                 # sops, age, ssh-to-age
mkdir -p ~/.config/sops/age
age-keygen -o ~/.config/sops/age/keys.txt   # BACK THIS UP (password manager)
age-keygen -y ~/.config/sops/age/keys.txt   # public key -> &jsm in .sops.yaml
just secrets                                # creates secrets/common.yaml, opens $EDITOR
```

Secrets turn on by themselves once `secrets/common.yaml` exists and is
tracked by git (`git add secrets/common.yaml`).

## What goes in common.yaml

```yaml
controld-dns: 76.76.2.22#<resolver-id>.dns.controld.com   # from the old ~/.zshrc
wifi:
  home: <wifi password>        # one key per network in features/network/wifi.nix
```

Add matching entries to `my.wifi.networks` in `modules/features/network/wifi.nix`
(short name = key under `wifi:`).

## Adding a host

The host decrypts with its SSH host key, converted to an age key:

```sh
ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub   # on the host (or via ssh-keyscan)
```

Add it to `.sops.yaml`, then `just rekey`, commit, switch.

To have secrets work on the very first boot, create the host key in the
installer before `nixos-install` and rekey with it:

```sh
ssh-keygen -t ed25519 -N "" -f /mnt/etc/ssh/ssh_host_ed25519_key
```

## Using a secret in a feature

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
