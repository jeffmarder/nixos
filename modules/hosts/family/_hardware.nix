# Placeholder until the real hardware is known: replace with the output of
# `nixos-generate-config --no-filesystems --show-hardware-config`, plus a
# nixos-hardware module or GPU settings (e.g. NVIDIA) in default.nix if needed.
{
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usb_storage"
    "sd_mod"
  ];
  hardware.enableRedistributableFirmware = true;
}
