{ config, lib, pkgs, ... }:

{
  config = lib.mkIf config.my.features.development.enable {
    virtualisation.podman.enable = true;

    home-manager.users.${config.my.identity.username} = {
      home.packages = with pkgs; [
        distrobox podman-compose skopeo gh lazygit just uv nodejs pnpm
        clojure babashka beamPackages.elixir zed-editor
        claude-code codex opencode ccusage
      ];
      programs = {
        direnv.enable = true;
        herdr = {
          enable = true;
          mutableSettings = true;
          settings = {
            onboarding = false;
            terminal.default_shell = config.my.core.shell;
            keys.prefix = "ctrl+a";
            ui.toast.delivery = "off";
            ui.sound.enabled = false;
            experimental.pane_history = false;
          };
        };
        vscodium = {
          enable = true;
          profiles.default.mutableUserSettings = true;
          profiles.default.userSettings = {
            "editor.cursorBlinking" = "solid";
            "editor.cursorStyle" = "block";
          };
        };
      };
    };
  };
}
