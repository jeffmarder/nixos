# AI coding assistants and desktop apps.
#
# The CLIs come from numtide/llm-agents.nix, which tracks upstream releases
# daily (nixpkgs can lag by weeks for these).
{ config, inputs, ... }:
let
  top = config;
in
{
  flake.modules.nixos.assistants = {
    # Prebuilt binaries from llm-agents' cache instead of building locally.
    nix.settings = {
      extra-substituters = [ "https://cache.numtide.com" ];
      extra-trusted-public-keys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
    };
    home-manager.sharedModules = [ top.aspects.homeManager.assistants ];
  };

  flake.modules.homeManager.assistants =
    { pkgs, ... }:
    let
      agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      home.packages = [
        # CLIs
        agents.claude-code
        agents.codex
        agents.opencode
        agents.ccusage
        agents.herdr
        # desktop apps (were AUR on Arch)
        agents.claude-desktop
        agents.chatgpt
        agents.grok-bot
        agents.herdr-app
        pkgs.lmstudio
      ];
    };
}
