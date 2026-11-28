# Ported from ~/.dotfiles/helix. Immutable. Colors come from the `theme`
# feature (Stylix) on workstations.
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.helix.home-manager.sharedModules = [ top.aspects.homeManager.helix ];

  flake.modules.homeManager.helix =
    { pkgs, ... }:
    {
      programs.helix = {
        enable = true;
        extraPackages = with pkgs; [
          nixd
          nixfmt
          bash-language-server
          marksman
        ];
        settings = {
          editor = {
            line-number = "relative";
            auto-save = {
              focus-lost = true;
              after-delay = {
                enable = true;
                timeout = 300000;
              };
            };
            statusline = {
              left = [
                "mode"
                "spinner"
                "version-control"
                "spacer"
                "separator"
                "file-name"
                "read-only-indicator"
                "file-modification-indicator"
              ];
              center = [ ];
              right = [
                "diagnostics"
                "workspace-diagnostics"
                "position"
                "total-line-numbers"
                "position-percentage"
                "file-encoding"
                "file-line-ending"
                "file-type"
                "register"
                "selections"
              ];
              separator = "│";
            };
          };
        };
      };
    };
}
