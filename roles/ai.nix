# AI assistants: CLIs and desktop apps.
#
# The CLIs come from numtide/llm-agents.nix, which tracks upstream releases
# daily (nixpkgs can lag by weeks for these).
{ inputs, pkgs, ... }:
let
  agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  # Prebuilt binaries from llm-agents' cache instead of building locally.
  nix.settings = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
  };

  home-manager.sharedModules = [
    {
      # Terminal workspace for agents. Personal settings go in the user's
      # file (programs.herdr.settings; mine: users/jsm/apps.nix).
      programs.herdr = {
        enable = true;
        package = agents.herdr;
      };

      home.packages = [
        # CLIs
        agents.claude-code
        agents.codex
        agents.opencode
        agents.ccusage
        # desktop apps (were AUR on Arch)
        agents.claude-desktop
        agents.chatgpt
        agents.grok-bot
        agents.herdr-app
        pkgs.lmstudio
      ];
    }
  ];
}
