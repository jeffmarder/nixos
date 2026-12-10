# vm: a libvirt guest running the laptop's software stack, for trying changes safely.
#
#   just vm            # fastest: boot this config in QEMU, no install (throwaway disk)
#   or install it into a virt-manager VM (80 GB virtio disk, UEFI firmware) to
#   rehearse the real thing: disko, nixos-install, secrets, secure boot.
{
  imports = [
    # What it is
    ../../roles/vm-guest.nix

    # Who uses it
    ../../users/jsm

    # What it's for. No gaming, media or local AI: no GPU in a VM.
    ../../roles/productivity.nix
    ../../roles/dev.nix
    ../../roles/ai.nix
  ];

  my.disk = {
    device = "/dev/vda";
    encrypt = false;
  };
  services.openssh.openFirewall = true;

  # The NixOS release this machine was first installed with; never changed
  # afterwards (see hosts/fw13/default.nix).
  system.stateVersion = "26.11";
}
