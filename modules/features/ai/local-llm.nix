# Local AI: Ollama (model server) + llama.cpp + Open WebUI (ChatGPT-style web
# app), for machines with a real GPU.
#
#   my.localLlm.backend = "vulkan";       # safest on Strix Halo today
#   my.localLlm.backend = "rocm";         # faster when ROCm supports the GPU (gfx1151)
#   my.localLlm.serveOverNetbird = true;  # reachable from my other machines
#
# Neither Ollama nor Open WebUI is ever reachable from the LAN or public Wi-Fi:
# with serveOverNetbird their ports open on the NetBird interface only (Ollama
# has no authentication at all). From the laptop: http://<desktop's NetBird
# name>:8080 for Open WebUI, OLLAMA_HOST=http://<name>:11434 for the Ollama API.
#
# Open WebUI's license isn't free, so it has no prebuilt binary: the first
# build (and each update) compiles it locally.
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
      bindTo = if cfg.serveOverNetbird then "0.0.0.0" else "127.0.0.1";
      netbirdInterface = config.services.netbird.clients.default.interface or "wt0";
      ports = {
        ollama = 11434;
        webui = 8080;
      };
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
        serveOverNetbird = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Make Ollama and Open WebUI reachable over NetBird (only).";
        };
        webui = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Run Open WebUI in front of Ollama.";
        };
      };

      config = lib.mkMerge [
        {
          services.ollama = {
            enable = true;
            package = if rocm then pkgs.ollama-rocm else pkgs.ollama-vulkan;
            host = bindTo;
            port = ports.ollama;
            openFirewall = false; # never on every interface; see below
          };
          environment.systemPackages = [
            (if rocm then pkgs.llama-cpp-rocm else pkgs.llama-cpp-vulkan)
          ];
        }

        (lib.mkIf cfg.webui {
          services.open-webui = {
            enable = true;
            host = bindTo;
            port = ports.webui;
            openFirewall = false;
            # Accounts are on; the first account created becomes the admin.
            environment = {
              OLLAMA_BASE_URL = "http://127.0.0.1:${toString ports.ollama}";
              WEBUI_AUTH = "True";
              ANONYMIZED_TELEMETRY = "False";
              DO_NOT_TRACK = "True";
              SCARF_NO_ANALYTICS = "True";
            };
            # Login sessions are signed with WEBUI_SECRET_KEY, which otherwise
            # falls back to a well-known default. Use a random per-machine key.
            environmentFile = "/var/lib/open-webui-key/env";
          };

          # Creates that key once, on first start; it never leaves this machine.
          systemd.services.open-webui-key = {
            description = "Generate Open WebUI's session signing key";
            wantedBy = [ "open-webui.service" ];
            before = [ "open-webui.service" ];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              StateDirectory = "open-webui-key";
              StateDirectoryMode = "0700";
              UMask = "0077";
            };
            script = ''
              f="$STATE_DIRECTORY/env"
              [ -s "$f" ] || echo "WEBUI_SECRET_KEY=$(${pkgs.openssl}/bin/openssl rand -hex 32)" > "$f"
            '';
          };
          systemd.services.open-webui = {
            requires = [ "open-webui-key.service" ];
            after = [ "open-webui-key.service" ];
          };
        })

        (lib.mkIf cfg.serveOverNetbird {
          assertions = [
            {
              assertion = config.services.netbird.enable;
              message = "my.localLlm.serveOverNetbird needs NetBird (the `netbird` feature).";
            }
          ];
          networking.firewall.interfaces.${netbirdInterface}.allowedTCPPorts = [
            ports.ollama
          ]
          ++ lib.optional cfg.webui ports.webui;
        })
      ];
    };
}
