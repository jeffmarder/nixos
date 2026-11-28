# Home Manager runs as part of the NixOS build: one `nh os switch` updates both.
#
# Every role has a Home Manager side (`homeManager.modules.<role>`) that comes
# along for every user on the host (modules/roles.nix); a user file attaches
# that person's own (`homeManager.modules.<name>`).
#
# The Home Manager NixOS module itself is added in modules/flake/hosts.nix,
# matching the host's channel (master for unstable, the release for stable).
{ inputs, ... }:
{
  nixos.modules.core = {
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      # If HM would overwrite an existing file, move it aside instead of failing.
      backupFileExtension = "hm-backup";
    };
  };

  homeManager.modules.core =
    { lib, ... }:
    {
      # plasma-manager for everyone: anyone can declare their own KDE settings
      # (programs.plasma.*) in their user file. Inert until they do.
      imports = [ inputs.plasma-manager.homeModules.plasma-manager ];

      home.stateVersion = lib.mkDefault "26.11";
      programs.home-manager.enable = true;
      xdg.enable = true;
    };
}
