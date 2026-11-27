# Plain NixOS module (the leading `_` keeps import-tree from loading it as a
# flake-parts module). Filesystems come from disko, so this only holds what
# `nixos-generate-config --no-filesystems --show-hardware-config` reports.
# Regenerate on the real machine during install and paste the relevant bits.
{
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "thunderbolt"
    "usb_storage"
    "sd_mod"
  ];
  boot.kernelModules = [ "kvm-amd" ];
  hardware.enableRedistributableFirmware = true; # MT7925 Wi-Fi, GPU firmware
}
