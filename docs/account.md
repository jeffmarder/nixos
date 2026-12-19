# Account, SSH and secrets

## Account and SSH

Set `my.identity` in [configuration.nix](../configuration.nix) before installing.
The username is the login and Home Manager account. Git uses the name
and email for commits. All three values are public. Changing the username
later requires migrating the account and home directory.

Set login passwords separately. Back up existing dotfiles before the first
switch and check `git config --show-origin --get user.email` for conflicting
Git settings. I keep the backup hostname in `~/.config/personal/backup-host`
and manage `~/.ssh/config` by hand.

The [SSH server](../modules/network.nix) accepts keys and the firewall opens
SSH only on the NetBird interface. Disabling NetBird disables the server.
Before relying on remote access, enroll the machine in NetBird, check the
peer policy and install an authorized public key for the regular account.
Root login over SSH is disabled.

## Private environment variables

[Secrets](../modules/secrets.nix) installs [age](https://github.com/FiloSottile/age)
and [SOPS](https://getsops.io/docs/). No key or secrets file is needed
to build or log in. The [Nix store](https://nix.dev/manual/nix/2.33/store/secrets.html)
is readable by local users. Keep plaintext out of Nix expressions, the
checkout and command history.

For first setup, create a key only if you don't already have one. These
commands assume the default Linux configuration directory.

```sh
install -d -m 700 ~/.config/sops/age ~/.config/personal
age-keygen -o ~/.config/sops/age/keys.txt
sops edit --age "$(age-keygen -y ~/.config/sops/age/keys.txt)" ~/.config/personal/environment.enc.yaml
```

In the editor replace the sample content with a flat mapping of variable
names to quoted strings. Start with a harmless test value.

```yaml
EXAMPLE_TOKEN: "test-only"
```

In a new interactive shell, pass one quoted command to the alias.

```sh
with-secrets 'test -n "$EXAMPLE_TOKEN" && echo available'
```

The command and its children receive **all** variables in that file.
Use trusted commands. Ordinary shells, services and desktop apps do not
automatically receive the values. To limit a command to a smaller set,
use a separate encrypted file with `sops exec-env`.

Edit later with `sops edit ~/.config/personal/environment.enc.yaml`.
Back up the private key securely and separately from the encrypted file.
On a new device restore the encrypted file and provision a matching age
key through a secure channel. Keep the key readable only by its owner.
The encrypted file still exposes variable names. Keep it outside Git.
