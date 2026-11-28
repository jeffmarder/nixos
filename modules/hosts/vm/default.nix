# vm: a libvirt guest running the laptop's software stack, for trying changes safely.
#
#   just vm            # fastest: boot this config in QEMU, no install (throwaway disk)
#   or install it into a virt-manager VM (64G+ virtio disk, UEFI firmware) to
#   rehearse the real thing: disko, nixos-install, secrets, secure boot.
{ config, ... }:
{
  nixos.configurations.vm.channel = "unstable"; # newest everything; stable is the default
  nixos.configurations.vm.module = {
    imports = with config.nixos.modules; [
      vm-guest # what it is
      jsm # who uses it
      productivity # what it's for (gaming, media, local AI skipped: no GPU in a VM)
      dev
      ai
    ];

    # ---- host-specific settings ----------------------------------------
    my.disk = {
      device = "/dev/vda";
      encrypt = false;
    };
    services.openssh.openFirewall = true;
  };
}
