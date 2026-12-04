# fw13: Framework Laptop 13, Ryzen AI 9 HX 370 (Strix Point). Daily driver.
{
  config,
  inputs,
  roles,
  users,
  ...
}:
let
  # [ temperature speed ] pairs -> fw-fanctrl's speedCurve points
  curve = map (p: {
    temp = builtins.elemAt p 0;
    speed = builtins.elemAt p 1;
  });
in
{
  imports = with roles; [
    ./hardware.nix
    inputs.nixos-hardware.nixosModules.framework-amd-ai-300-series

    laptop
    framework
    # secure-boot  # phase 2, after first boot

    users.jsm

    productivity
    dev
    gaming
    ai
    media
  ];

  my.disk.device = "/dev/nvme0n1"; # one NVMe slot: always the installed SSD, whichever it is
  my.framework.chargeLimit = 80;
  services.fprintd.enable = true; # fingerprint reader

  # Quieter fans than the firmware's own curve, and smoother speed changes
  # (patched fw-fanctrl: packages/fw-fanctrl.nix). My two curves below; the
  # built-in ones, quiet to loud: laziest, lazy, medium, agile, very-agile
  # (also deaf, aeolus). Switch any time: `fw-fanctrl use medium`;
  # `fw-fanctrl reset` goes back to the default. `fw-fanctrl pause`/`resume`
  # hands the fans to the firmware and back; if the service stops, the
  # firmware takes over too.
  hardware.fw-fanctrl = {
    enable = true;
    settings = {
      defaultStrategy = "quiet";
      strategyOnDischarging = "quiet-battery";
      strategies = {
        # Always a whisper (15%), climbing gently from 50 °C.
        quiet = {
          fanSpeedUpdateFrequency = 5;
          movingAverageInterval = 30;
          speedCurve = curve [
            [
              0
              15
            ]
            [
              50
              15
            ]
            [
              60
              20
            ]
            [
              70
              30
            ]
            [
              80
              40
            ]
            [
              90
              52
            ]
            [
              95
              60
            ]
            [
              98
              68
            ]
            [
              100
              100
            ]
          ];
        };
        # On battery: off until 45 °C, then like quiet but lower.
        quiet-battery = {
          fanSpeedUpdateFrequency = 5;
          movingAverageInterval = 40;
          speedCurve = curve [
            [
              0
              0
            ]
            [
              45
              0
            ]
            [
              60
              15
            ]
            [
              70
              25
            ]
            [
              80
              35
            ]
            [
              90
              48
            ]
            [
              95
              55
            ]
            [
              98
              64
            ]
            [
              100
              100
            ]
          ];
        };
      };
    };
  };

  # SSH in from my other machines, over NetBird only (sshd itself: base/network.nix).
  networking.firewall.interfaces.${config.services.netbird.clients.default.interface}.allowedTCPPorts =
    [ 22 ];
}
