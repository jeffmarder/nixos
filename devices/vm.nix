{ lib, ... }:

{
  my = {
    device.disk = "/dev/vda";

    # The rehearsal guest has neither GPU passthrough nor nested KVM.
    features.gaming.enable = lib.mkForce false;
    features.virtualization.enable = lib.mkForce false;
  };
}
