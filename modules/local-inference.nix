{ config, lib, pkgs, ... }:

let
  features = config.my.features;
  # Disabling coding tools should leave local models available to desktop apps.
  needsInference = features.development.enable || features.productivity.enable;
in
{
  config = lib.mkIf (config.my.device.localInference.enable && needsInference) {
    services.ollama = {
      enable = true;
      package = pkgs.ollama-vulkan;
      host = "127.0.0.1";
      openFirewall = false;
    };
    environment.systemPackages = [ pkgs.llama-cpp-vulkan ];
  };
}
