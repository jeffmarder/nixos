{ config, inputs, lib, ... }:

let
  subvolume = mountpoint: {
    inherit mountpoint;
    mountOptions = [ "compress=zstd:3" "noatime" ];
  };
in
{
  imports = [ inputs.disko.nixosModules.disko ];

  options.my.device.disk = lib.mkOption {
    type = lib.types.str;
    default = "/dev/disk/by-id/INSTALL-TARGET";
    description = "Whole disk for a fresh installation. Set the verified device path before provisioning.";
  };

  config = {
    boot.loader.systemd-boot = {
      enable = true;
      configurationLimit = 15;
    };
    boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "usb_storage" "sd_mod" "usbhid" ];
    hardware.enableRedistributableFirmware = true;
    zramSwap.enable = true;

    disko.devices.disk.main = {
      type = "disk";
      device = config.my.device.disk;
      content = {
        type = "gpt";
        partitions = {
          ESP = {
            size = "2G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
            };
          };

          root = {
            size = "100%";
            content = {
              type = "luks";
              name = "cryptroot";
              askPassword = true;
              content = {
                type = "btrfs";
                subvolumes = {
                  "@root" = subvolume "/";
                  "@nix" = subvolume "/nix";
                  "@home" = subvolume "/home";
                  "@home-snapshots" = subvolume "/home/.snapshots";
                };
              };
            };
          };
        };
      };
    };

    services.btrfs.autoScrub = {
      enable = true;
      fileSystems = [ "/" ];
    };
  };
}
