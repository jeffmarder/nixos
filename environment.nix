{ config, ... }:

let
  inherit (config.my) device policy;
in
{
  hardware.bluetooth.enable = true;

  my = {
    identity = {
      username = "jsm";
      name = "Jeff Marder";
      email = "jeffmarder@fastmail.com";
    };

    core = {
      shell = "zsh";
      editor = "helix";
    };

    when.laptop = {
      touchpad = {
        clickMethod = "clickfinger";
        naturalScroll = true;
        tapToClick = false;
      };
      power = {
        ac = "balanced";
        battery = "power-saver";
        suspendOnAC = false;
        chargeLimit = {
          value = 80;
          allowOmission = true;
        };
      };
    };

    graphical = {
      environment = "plasma";
      browser = "vivaldi";
      terminal = "kitty";
    };

    plasma = {
      font.family = "Noto Sans";
      font.size = 11;
    };

    terminal.font.size = 11;

    display.scale = {
      fw13 = 1.7;
      fwdesktop = 2.0;
    }.${device.id} or null;

    gaming.enable = !policy.rehearsal;
    localInference.enable = builtins.elem device.id [ "fwdesktop" ];
    virtualization.enable = !policy.rehearsal;

    network = {
      netbird.enable = true;
      mullvad.enable = true;
      ssh.enable = true;
    };

    system = {
      printing.enable = true;
      snapshots.enable = true;
    };
  };
}
