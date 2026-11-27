# Home Manager runs as part of the NixOS build: one `nh os switch` updates both.
#
# Every NixOS aspect can carry a Home Manager aspect of the same name. Roles
# pull them in with `home-manager.sharedModules`, so a host never has to wire
# the two halves together by hand.
{ inputs, config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.core = {
    imports = [ inputs.home-manager.nixosModules.home-manager ];

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      # If HM would overwrite an existing file, move it aside instead of failing.
      backupFileExtension = "hm-backup";
      sharedModules = [ top.aspects.homeManager.core ];
    };
  };

  flake.modules.homeManager.core =
    { lib, ... }:
    {
      home.stateVersion = lib.mkDefault "26.11";
      programs.home-manager.enable = true;
      xdg.enable = true;
    };
}
