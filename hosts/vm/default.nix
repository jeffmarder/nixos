# vm: a libvirt guest running the laptop's software stack, for trying changes safely.
#
#   just vm            # fastest: boot this config in QEMU, no install (throwaway disk)
#   or install it into a virt-manager VM (64G+ virtio disk, UEFI firmware) to
#   rehearse the real thing: disko, nixos-install, secrets, secure boot.
{ roles, users, ... }:
{
  imports = with roles; [
    vm-guest

    users.jsm

    # No gaming, media or local AI: no GPU in a VM.
    productivity
    dev
    ai
  ];

  my.disk = {
    device = "/dev/vda";
    encrypt = false;
  };
  services.openssh.openFirewall = true;
}
