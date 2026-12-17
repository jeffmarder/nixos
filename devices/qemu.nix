{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
  ];

  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;

  my.device = {
    type = "vm";
    disk = "/dev/vda";
  };
}
