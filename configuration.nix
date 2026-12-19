{ config, inputs, lib, rehearsal, ... }:

let
  inherit (config.my) device;
in
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    ./modules/graphical.nix

    ./modules/device.nix
    ./modules/display.nix
    ./modules/power.nix

    ./modules/core.nix
    ./modules/secrets.nix
    ./modules/development.nix
    ./modules/productivity.nix
    ./modules/local-inference.nix
    ./modules/media.nix

    ./modules/boot.nix
    ./modules/storage.nix
    ./modules/network.nix
    ./modules/snapshots.nix
    ./modules/printing.nix
  ] ++ lib.optionals (!rehearsal) [
    ./modules/gaming.nix
    ./modules/virtualization.nix
  ];

  options.my = {
    identity = {
      username = lib.mkOption { type = lib.types.nonEmptyStr; };
      name = lib.mkOption { type = lib.types.nonEmptyStr; };
      email = lib.mkOption { type = lib.types.nonEmptyStr; };
    };

    touchpad = {
      clickMethod = lib.mkOption { type = lib.types.enum [ "buttonAreas" "clickfinger" ]; };
      naturalScroll = lib.mkOption { type = lib.types.bool; };
      tapToClick = lib.mkOption { type = lib.types.bool; };
    };
  };

  config = {
    networking.hostName = lib.mkDefault config.my.device.id;
    nixpkgs.hostPlatform = "x86_64-linux";
    nixpkgs.config.allowUnfree = true;
    nix.settings.experimental-features = [ "nix-command" "flakes" ];
    programs.nh = {
      enable = true;
      clean = {
        enable = true;
        extraArgs = "--keep 10 --keep-since 7d";
      };
    };
    # Prebuilt binaries from uv, npm and downloads expect a loader at the usual path.
    programs.nix-ld.enable = true;
    system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;
    system.stateVersion = "26.11";

    users.users.${config.my.identity.username} = {
      isNormalUser = true;
      description = config.my.identity.name;
      extraGroups = [ "wheel" "networkmanager" ];
    };

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      users.${config.my.identity.username} = {
        home.stateVersion = "26.11";
        xdg.enable = true;
      };
    };

    hardware.bluetooth.enable = true;

    my = {
      identity = {
        username = "jsm";
        name = "Jeff Marder";
        email = "jeffmarder@fastmail.com";
      };

      core.shell = "zsh";

      touchpad = {
        clickMethod = "clickfinger";
        naturalScroll = true;
        tapToClick = false;
      };
      power = {
        ac = "balanced";
        battery = "power-saver";
        suspendOnAC = false;
      };

      graphical.browser = "vivaldi";
      terminal.font.size = 11;

      display.scale = {
        fw13 = 1.7;
        fwdesktop = 2.0;
      }.${device.id} or null;

      localInference.enable = true;
    };
  };
}
