# Home Manager, built as part of the system: one switch updates both.
#
# Two ways to configure a user's home, both from ordinary NixOS modules:
#   home-manager.sharedModules = [ { ... } ];   everyone on the host (base/, roles/)
#   home-manager.users.<name> = { ... };        one person (users/<name>)
{ inputs, ... }:
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    # If Home Manager would overwrite an existing file, move it aside instead of failing.
    backupFileExtension = "hm-backup";

    sharedModules = [
      (
        {
          config,
          lib,
          osConfig,
          ...
        }:
        {
          # Anyone can declare their own KDE settings (programs.plasma.*); inert until they do.
          imports = [ inputs.plasma-manager.homeModules.plasma-manager ];

          # Apps that rewrite their own config:
          #   my.mutableConfig.nvim = "config/nvim";
          # makes ~/.config/nvim a symlink to <repo>/config/nvim. The app writes
          # freely, the files stay in git, and `git status config/` shows
          # what it changed: commit it or `git checkout` it. Apps that only read
          # their config get real Home Manager modules instead.
          options.my.mutableConfig = lib.mkOption {
            description = "~/.config/<name> -> symlink to <repo>/<path>, writable by the app.";
            type = lib.types.attrsOf lib.types.str;
            default = { };
          };

          config = {
            xdg.configFile = lib.mapAttrs (_: path: {
              source = config.lib.file.mkOutOfStoreSymlink "${osConfig.my.flakePath}/${path}";
            }) config.my.mutableConfig;

            # Same as the machine's (hosts/<name>/default.nix).
            home.stateVersion = lib.mkDefault osConfig.system.stateVersion;
            programs.home-manager.enable = true;
            xdg.enable = true;
          };
        }
      )
    ];
  };
}
