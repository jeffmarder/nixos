# Secure Boot via lanzaboote (signed UKIs, replaces plain systemd-boot).
#
# Enable it AFTER the first successful boot, never during install:
#   1. sudo sbctl create-keys                      (keys land in /var/lib/sbctl)
#   2. add `secure-boot` to the host's imports, `just switch`
#   3. sudo sbctl verify                            (everything signed?)
#   4. firmware setup: Secure Boot -> erase keys / "Setup Mode", reboot
#   5. sudo sbctl enroll-keys --microsoft           (keep MS keys for firmware/OPROMs)
#   6. reboot, enable Secure Boot in firmware; `bootctl status` shows it on
#   7. then TPM2 unlock (see features/system/disk.nix): PCR 7 = Secure Boot state
{ inputs, ... }:
{
  flake.modules.nixos.secure-boot =
    { lib, pkgs, ... }:
    {
      imports = [ inputs.lanzaboote.nixosModules.lanzaboote ];

      boot.loader.systemd-boot.enable = lib.mkForce false;
      boot.lanzaboote = {
        enable = true;
        pkiBundle = "/var/lib/sbctl";
      };
      environment.systemPackages = [ pkgs.sbctl ];
    };
}
