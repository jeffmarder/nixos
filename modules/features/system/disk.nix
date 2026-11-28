# Declarative disk layout (disko): GPT -> ESP + [LUKS] -> btrfs subvolumes.
#
# Same layout you have on Arch, minus the LVM layer, plus a separate @nix.
# Hosts set `my.disk.device` (and `my.disk.encrypt = false` for throwaway VMs).
#
# Encryption: LUKS2 over the whole root partition (system, /home, /nix, logs);
# only the boot partition (ESP) is plain. No disk swap (zram only), so nothing
# unencrypted is ever swapped out. Unlock methods, after installing:
#   just recovery-key       print a recovery key once; keep it in Bitwarden
#   just enroll-tpm [pin]   unlock via TPM (bound to Secure Boot, PCR 7), optional PIN
#   just encryption-status  what's enrolled
# The passphrase from install always stays as a fallback. See README "Disk encryption".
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
