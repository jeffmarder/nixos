{ config, lib, pkgs, ... }:

let
  inherit (config.my) device localInference;
in
{
  options.my.localInference.enable = lib.mkEnableOption "local inference on devices that support it";

  config = lib.mkIf (localInference.enable && device.capabilities.vulkanInference) {
    services.ollama = {
      enable = true;
      package = pkgs.ollama-vulkan;
      host = "127.0.0.1";
      openFirewall = false;
    };
    # I start Ollama by hand with `systemctl start ollama`.
    systemd.services.ollama.wantedBy = lib.mkForce [ ];
    environment.systemPackages = [ pkgs.llama-cpp-vulkan ];
  };
}
