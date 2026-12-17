{ config, inputs, ... }:

{
  nixpkgs.hostPlatform = "x86_64-linux";
  nixpkgs.config.allowUnfree = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  programs.nh.enable = true;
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
      imports = [ inputs.plasma-manager.homeModules.plasma-manager ];
      home.stateVersion = "26.11";
      xdg.enable = true;
    };
  };
}
