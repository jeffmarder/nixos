# Bootloader, kernel, boot splash, swap. Secure Boot is a role (roles/secure-boot.nix).
{ lib, pkgs, ... }:
{
  boot = {
    loader = {
      systemd-boot = {
        enable = lib.mkDefault true;
        configurationLimit = 15;
        # No editing the kernel command line at the boot menu: `init=/bin/sh`
        # there would be a root shell for anyone at the keyboard.
        editor = false;
      };
      efi.canTouchEfiVariables = true;
    };
    # New AMD hardware (Strix Point / Strix Halo, MT7925 Wi-Fi) wants recent kernels.
    kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

    # Graphical boot: firmware logo + spinner (Plymouth's "bgrt" theme) instead
    # of scrolling text, and a graphical prompt for the disk password.
    # Press Esc during boot to see the messages.
    plymouth.enable = true;
    consoleLogLevel = 3;
    kernelParams = [
      "quiet"
      "udev.log_level=3"
      "systemd.show_status=auto"
    ];
  };

  # Compressed swap in RAM; no swap on disk (see disk.nix).
  zramSwap = {
    enable = true;
    memoryPercent = 50;
    algorithm = "zstd";
  };

  # Only for `just vm <host>` (nixos-rebuild build-vm): boots any host's config
  # in QEMU with a throwaway disk. Real installs ignore this.
  virtualisation.vmVariant.virtualisation = {
    memorySize = 8192;
    cores = 4;
    diskSize = 32768;
    qemu.options = [ "-vga virtio" ];
  };
}
