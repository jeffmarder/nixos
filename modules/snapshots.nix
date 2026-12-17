{ config, inputs, lib, pkgs, ... }:

{
  imports = [ inputs.rewind.nixosModules.default ];

  options.my.system.snapshots.enable = lib.mkEnableOption "hourly home snapshots";

  config = lib.mkIf config.my.system.snapshots.enable {
    # Browse and restore earlier versions of files from the home snapshots.
    programs.rewind.enable = true;

    systemd.services.home-subvolumes = {
      description = "Keep VM disks and container storage outside home snapshots";
      wantedBy = [ "multi-user.target" ];
      # Skip scheduled snapshots if the guard fails. Otherwise a VM disk
      # or container store could quietly become part of every home snapshot.
      requiredBy = [ "snapper-timeline.service" ];
      before = [ "snapper-timeline.service" "systemd-user-sessions.service" ];
      unitConfig.RequiresMountsFor = config.users.users.${config.my.identity.username}.home;
      serviceConfig = {
        Type = "oneshot";
        User = config.my.identity.username;
      };
      path = [ pkgs.btrfs-progs pkgs.coreutils ];
      script = builtins.readFile ./home-subvolumes.sh;
    };

    services.snapper = {
      snapshotRootOnBoot = false;
      configs.home = {
        SUBVOLUME = "/home";
        ALLOW_USERS = [ config.my.identity.username ];
        TIMELINE_CREATE = true;
        TIMELINE_CLEANUP = true;
        TIMELINE_LIMIT_HOURLY = 10;
        TIMELINE_LIMIT_DAILY = 7;
        TIMELINE_LIMIT_WEEKLY = 4;
        TIMELINE_LIMIT_MONTHLY = 3;
        TIMELINE_LIMIT_YEARLY = 0;
      };
    };
  };
}
