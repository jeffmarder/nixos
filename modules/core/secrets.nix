# Secrets via sops-nix. See secrets/README.md for the workflow.
#
# Each host decrypts with its own SSH host key (converted to age), so there is
# no extra key file to copy around. Secrets are decrypted at activation into
# /run/secrets/<name> (tmpfs, never in the Nix store).
{ inputs, ... }:
{
  nixos.modules.core = {
    imports = [ inputs.sops-nix.nixosModules.sops ];

    sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    sops.defaultSopsFile = ../../secrets/common.yaml;
    # Declare secrets in the file that uses them, e.g. modules/users/jsm/wifi.nix.
  };
}
