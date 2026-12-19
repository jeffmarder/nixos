vm:

let
  # Disko's installer VM creates /tmp/secret.key with this public test value.
  # Keep unattended unlock confined to the test, including its initrd.
  test = vm.extendModules {
    modules = [
      ({ config, lib, pkgs, ... }: {
        disko.devices.disk.main.content.partitions.root.content = {
          askPassword = lib.mkForce false;
          settings.keyFile = "/tmp/secret.key";
        };

        disko.tests.extraConfig = { config, ... }:
          let
            inherit (config.home-manager.users.${config.my.identity.username}.home) activationPackage;
            closure = pkgs.closureInfo { rootPaths = [ activationPackage ]; };
          in {
            boot.initrd.secrets."/tmp/secret.key" = pkgs.writeText "disko-test-key" "secretsecret";
            systemd.defaultUnit = lib.mkForce "multi-user.target";
            systemd.services.flatpak-managed-install.enable = false;

            # Disko shares the store over 9p. Home Manager needs a writable
            # store and its generation registered in the installed guest.
            fileSystems."/nix/.ro-store" = {
              device = "nix-store";
              fsType = "9p";
              options = [ "trans=virtio" "version=9p2000.L" "cache=loose" "ro" ];
              neededForBoot = true;
            };
            fileSystems."/nix/store" = lib.mkOverride 40 {
              overlay = {
                lowerdir = [ "/nix/.ro-store" ];
                upperdir = "/nix/.rw-store/upper";
                workdir = "/nix/.rw-store/work";
              };
            };
            system.activationScripts.registerHome = ''
              ${config.nix.package}/bin/nix-store --load-db < ${closure}/registration
            '';
          };

        disko.tests.extraChecks = ''
          machine.succeed("test -d /sys/firmware/efi")
          machine.succeed("cryptsetup status cryptroot | grep -q LUKS")
          for mount, subvol in [("/", "@root"), ("/nix", "@nix"), ("/home", "@home"), ("/home/.snapshots", "@home-snapshots")]:
              machine.succeed(f"findmnt -n -M {mount} -t btrfs -o FSROOT | grep -Fx /{subvol}")
          machine.wait_for_unit("home-manager-${config.my.identity.username}.service")
          machine.wait_for_unit("multi-user.target")
          machine.succeed("systemctl is-active snapper-timeline.timer")
          home = ${builtins.toJSON config.users.users.${config.my.identity.username}.home}
          for path in ["VMs", ".local/share/libvirt/images", ".local/share/containers"]:
              machine.succeed(f"btrfs subvolume show {home}/{path}")
        '';
      })
    ];
  };
in
test.config.system.build.installTest
