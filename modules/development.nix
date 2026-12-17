{ config, inputs, lib, pkgs, ... }:

let
  agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  config = lib.mkIf config.my.features.development.enable {
    virtualisation.podman.enable = true;

    home-manager.users.${config.my.identity.username} = {
      home.packages = with pkgs; [
        distrobox podman-compose skopeo gh lazygit just uv nodejs pnpm
        clojure babashka beamPackages.elixir zed-editor
        agents.claude-code agents.codex agents.opencode agents.ccusage
      ];
      programs = {
        direnv.enable = true;
        herdr = {
          enable = true;
          package = agents.herdr;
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
