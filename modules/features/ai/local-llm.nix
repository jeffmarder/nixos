# Local inference server (Ollama) + llama.cpp, for machines with a real GPU.
#
#   my.localLlm.backend = "vulkan";  # safest on Strix Halo today
#   my.localLlm.backend = "rocm";    # faster when ROCm supports your GPU (gfx1151)
{
  flake.modules.nixos.local-llm =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my.localLlm;
      rocm = cfg.backend == "rocm";
    in
    {
      options.my.localLlm = {
        backend = lib.mkOption {
          type = lib.types.enum [
            "vulkan"
            "rocm"
          ];
          default = "vulkan";
        };
        listenOnNetwork = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Serve Ollama to other machines (e.g. the laptop over NetBird).";
        };
      };

      config = {
        services.ollama = {
          enable = true;
          package = if rocm then pkgs.ollama-rocm else pkgs.ollama-vulkan;
          host = if cfg.listenOnNetwork then "0.0.0.0" else "127.0.0.1";
          openFirewall = cfg.listenOnNetwork;
        };
        environment.systemPackages = [
          (if rocm then pkgs.llama-cpp-rocm else pkgs.llama-cpp-vulkan)
        ];
      };
    };
}
