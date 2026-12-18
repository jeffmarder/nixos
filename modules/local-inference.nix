{ config, lib, pkgs, ... }:

{
  options.my.localInference.enable = lib.mkEnableOption "local inference";
  options.my.device.capabilities.vulkanInference = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Whether this device supports the Vulkan inference backend.";
  };

  config = lib.mkIf config.my.localInference.enable {
    assertions = [
      {
        assertion = config.my.device.capabilities.vulkanInference;
        message = ''
          Local inference was requested on ${config.my.device.id}, but my.device.capabilities.vulkanInference is false.
          Remove this device from the local inference list in configuration.nix or verify Vulkan support and declare it in the device module.
        '';
      }
    ];

    services.ollama = {
      enable = true;
      package = pkgs.ollama-vulkan;
      host = "127.0.0.1";
      openFirewall = false;
    };
    environment.systemPackages = [ pkgs.llama-cpp-vulkan ];
  };
}
