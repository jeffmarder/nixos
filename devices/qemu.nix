{ lib, modulesPath, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
  ];

  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;

  my = {
    device.type = "vm";
    device.disk = "/dev/vda";

    # The rehearsal guest has neither GPU passthrough nor nested KVM.
    features.gaming.enable = lib.mkForce false;
    features.virtualization.enable = lib.mkForce false;
  };
}
