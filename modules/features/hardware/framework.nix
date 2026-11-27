# Framework hardware (laptop and desktop): firmware updates, framework_tool,
# optional battery charge limit (replaces charge-limit.service from Arch).
#
# Device-specific tuning (kernel params, audio, suspend quirks) comes from the
# nixos-hardware module each host imports alongside this.
{
  flake.modules.nixos.framework =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my.framework;
    in
    {
      options.my.framework.chargeLimit = lib.mkOption {
        type = lib.types.nullOr (lib.types.ints.between 50 100);
        default = null;
        example = 80;
        description = "Stop charging at this percentage. null = firmware default.";
      };

      config = {
        services.fwupd.enable = true; # `fwupdmgr update` for BIOS/EC/SSD firmware
        environment.systemPackages = [ pkgs.framework-tool ];

        systemd.services.charge-limit = lib.mkIf (cfg.chargeLimit != null) {
          description = "Set Framework battery charge limit";
          wantedBy = [ "multi-user.target" ];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = "${lib.getExe pkgs.framework-tool} --charge-limit ${toString cfg.chargeLimit}";
          };
        };
      };
    };
}
