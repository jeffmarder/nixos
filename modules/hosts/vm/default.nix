# vm: a libvirt guest running the laptop's software stack, for trying changes safely.
#
#   just vm            # fastest: boot this config in QEMU, no install (throwaway disk)
#   or install it into a virt-manager VM (64G+ virtio disk, UEFI firmware) to
#   rehearse the real thing: disko, nixos-install, secrets, secure boot.
{ config, ... }:
{
  configurations.nixos.vm.channel = "unstable"; # newest everything; stable is the default
  configurations.nixos.vm.module = {
    imports = with config.aspects.nixos; [
      # what kind of machine
      core
      disk
      vm-guest
      # who uses it
      jsm
      # what I do on it (gaming/media/local AI skipped: no GPU in a VM)
      workstation
      personal
      productivity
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
