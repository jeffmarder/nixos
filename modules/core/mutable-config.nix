# The "let it go" escape hatch for apps that rewrite their own config.
#
#   my.mutableConfig.nvim = "config/nvim";
#
# makes ~/.config/nvim a symlink to <repo>/config/nvim. The app can write to it
# freely, the files still live in git, and `git status` shows when the app
# changed something. Commit it or `git checkout` it.
#
# Use real Home Manager modules (immutable, read-only in the store) for apps
# that only read their config: shell, git, terminals, helix, ...
{ config, ... }:
let
  inherit (config.my) flakePath;
in
{
  flake.modules.homeManager.core =
    { config, lib, ... }:
    {
      options.my.mutableConfig = lib.mkOption {
        description = "~/.config/<name> -> symlink to <repo>/<path>, writable by the app.";
        type = lib.types.attrsOf lib.types.str;
        default = { };
      };

      config.xdg.configFile = lib.mapAttrs (_: path: {
        source = config.lib.file.mkOutOfStoreSymlink "${flakePath}/${path}";
      }) config.my.mutableConfig;
    };
}
