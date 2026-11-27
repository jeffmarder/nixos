# Secrets via sops-nix. See secrets/README.md for the workflow.
#
# Each host decrypts with its own SSH host key (converted to age), so there is
# no extra key file to copy around. Secrets are decrypted at activation into
# /run/secrets/<name> (tmpfs, never in the Nix store).
#
# Secrets switch on by themselves once secrets/common.yaml exists (and is
# tracked by git). Features that need a secret check `config.my.secrets.enable`.
{ inputs, ... }:
let
  commonFile = ../../secrets/common.yaml;
  haveSecrets = builtins.pathExists commonFile;
in
{
  flake.modules.nixos.core =
    { lib, ... }:
    {
      imports = [ inputs.sops-nix.nixosModules.sops ];

      options.my.secrets.enable = lib.mkOption {
        type = lib.types.bool;
        default = haveSecrets;
        readOnly = true;
        description = "True once secrets/common.yaml exists.";
      };

      config = {
        sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
        sops.defaultSopsFile = lib.mkIf haveSecrets commonFile;
        # Declare secrets in the feature that uses them, e.g. features/network/wifi.nix.
      };
    };
}
