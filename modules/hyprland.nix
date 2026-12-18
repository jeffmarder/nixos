{ config, lib, pkgs, ... }:

let
  inherit (config.my) device graphical identity;
  inherit (config.my.when.laptop) touchpad;
  laptop = device.type == "laptop";
  scale = config.my.display.scale;
  wallpaper = pkgs.runCommand "night-ridge.png" { nativeBuildInputs = [ pkgs.librsvg ]; } ''
    rsvg-convert ${./night-ridge.svg} > "$out"
  '';
in
{
  config = lib.mkIf (graphical.environment == "hyprland") {
    programs.hyprland.enable = true;
    programs.hyprlock.enable = true;
    services.displayManager = {
      sddm.enable = true;
      sddm.wayland.enable = true;
      defaultSession = "hyprland";
    };

    home-manager.users.${identity.username} = {
      home.packages = with pkgs; [
        kdePackages.dolphin grim slurp swaybg pavucontrol playerctl wireplumber
      ] ++ lib.optional laptop pkgs.brightnessctl;

      wayland.windowManager.hyprland = {
        enable = true;
        package = null;
        portalPackage = null;
        configType = "lua";
        systemd.enable = true;
        extraConfig = ''
          local terminal = "${graphical.terminal}"
          local browser = "${graphical.browser}"
          local wallpaper = "${wallpaper}"
          hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
          ${lib.optionalString (device.display.connector != null && scale != null) ''
            -- Keep the requested fractional scale even when it gives non-integral logical dimensions.
            hl.config({ debug = { disable_scale_checks = true } })
            hl.monitor({ output = "${device.display.connector}", mode = "preferred", position = "auto", scale = ${builtins.toJSON scale} })
          ''}
          ${lib.optionalString laptop ''
            hl.config({ input = { touchpad = {
              natural_scroll = ${lib.boolToString touchpad.naturalScroll},
              tap_to_click = ${lib.boolToString touchpad.tapToClick},
              clickfinger_behavior = ${lib.boolToString (touchpad.clickMethod == "clickfinger")},
            } } })
            hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
            hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { repeating = true })
            hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { repeating = true })
          ''}
        '' + builtins.readFile ./hyprland.lua;
      };

      services.hyprpolkitagent.enable = true;
      services.mako = {
        enable = true;
        settings = {
          background-color = "#21222cf2";
          text-color = "#f8f8f2";
          border-color = "#bd93f9";
          border-radius = 12;
          default-timeout = 5000;
        };
      };
      programs.fuzzel = {
        enable = true;
        settings = {
          main = {
            terminal = "${graphical.terminal} -e";
            font = "JetBrains Mono:size=12";
            prompt = "› ";
            lines = 8;
          };
          colors = {
            background = "21222cf5";
            text = "f8f8f2ff";
            match = "8be9fdff";
            selection = "44475aff";
            selection-text = "f8f8f2ff";
            selection-match = "ff79c6ff";
            border = "bd93f9ff";
          };
          border = { width = 2; radius = 14; };
        };
      };
      programs.waybar = {
        enable = true;
        systemd.enable = true;
        settings.mainBar = {
          layer = "top";
          height = 34;
          modules-left = [ "custom/launch" "hyprland/workspaces" "hyprland/window" ];
          modules-center = [ "clock" ];
          modules-right = [ "tray" "network" "pulseaudio" ] ++ lib.optional laptop "battery" ++ [ "custom/lock" ];
          "custom/launch" = { format = "◆"; on-click = "fuzzel"; tooltip-format = "Launch  •  Super + Space"; };
          "hyprland/workspaces".persistent-workspaces."*" = 4;
          "hyprland/window".max-length = 32;
          clock = { format = "{:%a  %d %b   %H:%M}"; tooltip-format = "<tt>{calendar}</tt>"; };
          network = { format-wifi = "{essid}  {signalStrength}%"; format-ethernet = "LAN"; format-disconnected = "offline"; max-length = 18; };
          pulseaudio = { format = "vol {volume}%"; format-muted = "muted"; on-click = "pavucontrol"; };
          battery = { format = "bat {capacity}%"; format-charging = "+ {capacity}%"; states.critical = 15; };
          "custom/lock" = { format = "lock"; on-click = "loginctl lock-session"; };
        };
        style = ''
          * { font: 12px "JetBrains Mono"; min-height: 0; }
          window#waybar { background: rgba(26, 27, 38, 0.94); color: #f8f8f2; }
          #custom-launch, #custom-lock, #clock, #tray, #network, #pulseaudio, #battery, #window { padding: 0 10px; }
          #workspaces button { color: #a6accd; padding: 0 8px; border: 0; border-radius: 7px; margin: 4px 1px; }
          #workspaces button.active { background: #bd93f9; color: #21222c; }
          #workspaces button.urgent, #battery.critical { background: #ff5555; color: #21222c; }
          #custom-launch, #network { color: #8be9fd; }
          #custom-lock, #pulseaudio { color: #ff79c6; }
          #battery.charging { color: #50fa7b; }
          #clock { font-weight: bold; }
          #window { color: #a6accd; }
        '';
      };

      xdg.configFile."hypr/hypridle.conf".text = ''
        general {
          lock_cmd = pidof hyprlock || hyprlock
          before_sleep_cmd = loginctl lock-session
        }
        listener {
          timeout = 600
          on-timeout = loginctl lock-session
        }
      '';
      xdg.configFile."hypr/hyprlock.conf".text = ''
        background {
          monitor =
          path = ${wallpaper}
          blur_passes = 3
        }
        input-field {
          monitor =
          size = 300, 54
          outline_thickness = 2
          outer_color = rgb(bd93f9)
          inner_color = rgb(21222c)
          font_color = rgb(f8f8f2)
          placeholder_text = Password
        }
      '';
    };
  };
}
