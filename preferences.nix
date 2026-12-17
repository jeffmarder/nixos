{ lib, ... }:

let
  powerProfile = lib.mkOption {
    type = lib.types.enum [ "power-saver" "balanced" "performance" ];
  };
  optionalString = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
  };
in
{
  options.my = {
    identity = {
      username = lib.mkOption { type = lib.types.nonEmptyStr; };
      name = lib.mkOption { type = lib.types.nonEmptyStr; };
      email = lib.mkOption { type = lib.types.nonEmptyStr; };
    };

    core = {
      shell = lib.mkOption { type = lib.types.enum [ "zsh" "bash" ]; };
      editor = lib.mkOption { type = lib.types.enum [ "helix" ]; };
    };

    graphical = {
      environment = lib.mkOption { type = lib.types.enum [ "plasma" ]; };
      terminal = lib.mkOption { type = lib.types.enum [ "kitty" "ghostty" ]; };
      browser = lib.mkOption { type = lib.types.enum [ "vivaldi" "firefox" ]; };
      font.family = lib.mkOption { type = lib.types.str; };
      font.size = lib.mkOption { type = lib.types.ints.positive; };
    };

    when.laptop = {
      touchpad = {
        clickMethod = lib.mkOption { type = lib.types.enum [ "buttonAreas" "clickfinger" ]; };
        naturalScroll = lib.mkOption { type = lib.types.bool; };
        tapToClick = lib.mkOption { type = lib.types.bool; };
      };
      power = {
        ac = powerProfile;
        battery = powerProfile;
        suspendOnAC = lib.mkOption { type = lib.types.bool; };
        chargeLimit = lib.mkOption {
          type = lib.types.nullOr (lib.types.ints.between 50 100);
          default = null;
          description = "Battery charge limit in percent on supported hardware.";
        };
      };
    };

    device = {
      type = lib.mkOption { type = lib.types.enum [ "laptop" "desktop" "vm" ]; };
      touchpadId = optionalString;
      fingerprint.enable = lib.mkEnableOption "fingerprint authentication";
      localInference.enable = lib.mkEnableOption "local inference on Vulkan-capable hardware";

      display = {
        connector = optionalString;
        resolution = optionalString;
        scale = lib.mkOption {
          type = lib.types.nullOr (lib.types.addCheck lib.types.number (n: n > 0));
          default = null;
          description = "Wayland display scale factor, for example 1.7 for 170%.";
        };
      };
    };

    features = {
      development.enable = lib.mkEnableOption "development tools, coding agents and containers";
      virtualization.enable = lib.mkEnableOption "desktop virtual machines";
      productivity.enable = lib.mkEnableOption "office, books, notes and backups";
      media.enable = lib.mkEnableOption "image and video editing";
      gaming.enable = lib.mkEnableOption "gaming";
    };

    network = {
      netbird.enable = lib.mkEnableOption "NetBird";
      mullvad.enable = lib.mkEnableOption "Mullvad VPN";
      ssh.enable = lib.mkEnableOption "the SSH server over NetBird";
    };

    system = {
      bluetooth.enable = lib.mkEnableOption "Bluetooth";
      printing.enable = lib.mkEnableOption "printing and printer discovery";
      snapshots.enable = lib.mkEnableOption "hourly home snapshots";
    };
  };
}
