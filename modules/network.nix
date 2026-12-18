{ config, lib, ... }:

let
  inherit (config.services) netbird openssh;
in
{
  networking.networkmanager.enable = true;
  services.netbird = {
    enable = true;
    ui.enable = true;
  };
  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };

  # Without the private mesh there is no intended remote login path.
  services.openssh = {
    enable = netbird.enable;
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
  networking.firewall.interfaces = lib.mkIf (netbird.enable && openssh.enable) {
    ${netbird.clients.default.interface}.allowedTCPPorts = openssh.ports;
  };
}
