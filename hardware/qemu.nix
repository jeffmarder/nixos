{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ./storage.nix
  ];

  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;
}
