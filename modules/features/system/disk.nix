# Declarative disk layout (disko): GPT -> ESP + [LUKS] -> btrfs subvolumes.
#
# Same layout you have on Arch, minus the LVM layer, plus a separate @nix.
# Hosts set `my.disk.device` (and `my.disk.encrypt = false` for throwaway VMs).
#
# Install:  sudo nix run github:nix-community/disko -- --mode destroy,format,mount --flake .#<host>
#           sudo nixos-install --flake .#<host>
# TPM2 unlock after first boot (password stays as fallback):
#           sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=0+7 /dev/disk/by-partlabel/disk-main-root
{ inputs, ... }:
{
  flake.modules.nixos.disk =
    { config, lib, ... }:
    let
      cfg = config.my.disk;
      opts = [
        "compress=zstd:3"
        "noatime"
      ];
      btrfs = {
        type = "btrfs";
        extraArgs = [
          "-f"
          "-L"
          "nixos"
        ];
        subvolumes = {
          "@root" = {
            mountpoint = "/";
            mountOptions = opts;
          };
          "@home" = {
            mountpoint = "/home";
            mountOptions = opts;
          };
          "@home-snapshots" = {
            mountpoint = "/home/.snapshots";
            mountOptions = opts;
          };
          "@nix" = {
            mountpoint = "/nix";
            mountOptions = opts;
          };
          "@log" = {
            mountpoint = "/var/log";
            mountOptions = opts;
          };
        };
      };
    in
    {
      imports = [ inputs.disko.nixosModules.disko ];

      options.my.disk = {
        device = lib.mkOption {
          type = lib.types.str;
          example = "/dev/nvme0n1";
          description = "Whole disk to install on. Prefer a /dev/disk/by-id/ path.";
        };
        encrypt = lib.mkOption {
          type = lib.types.bool;
          default = true;
        };
      };

      config = {
        disko.devices.disk.main = {
          type = "disk";
          inherit (cfg) device;
          content = {
            type = "gpt";
            partitions = {
              ESP = {
                size = "1G";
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
                content =
                  if cfg.encrypt then
                    {
                      type = "luks";
                      name = "cryptroot";
                      settings = {
                        allowDiscards = true;
                        crypttabExtraOpts = [ "tpm2-device=auto" ];
                      };
                      content = btrfs;
                    }
                  else
                    btrfs;
              };
            };
          };
        };

        services.btrfs.autoScrub = {
          enable = true;
          fileSystems = [ "/" ];
        };
        services.fstrim.enable = true;

        # NixOS generations already roll back the system, so only /home gets snapshots.
        services.snapper.configs.home = {
          SUBVOLUME = "/home";
          ALLOW_GROUPS = [ "wheel" ];
          TIMELINE_CREATE = true;
          TIMELINE_CLEANUP = true;
          TIMELINE_LIMIT_HOURLY = "10";
          TIMELINE_LIMIT_DAILY = "7";
          TIMELINE_LIMIT_WEEKLY = "4";
          TIMELINE_LIMIT_MONTHLY = "3";
          TIMELINE_LIMIT_YEARLY = "0";
        };
      };
    };
}
