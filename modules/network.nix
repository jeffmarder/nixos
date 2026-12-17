{ config, lib, ... }:

let
  network = config.my.network;
  # Without the private mesh there is no intended remote login path.
  ssh = network.ssh.enable && network.netbird.enable;
in
{
  networking.networkmanager.enable = true;
  services.netbird = lib.mkIf network.netbird.enable {
    enable = true;
    ui.enable = true;
  };
  services.mullvad-vpn = lib.mkIf network.mullvad.enable {
    enable = true;
    gui.enable = true;
  };
  networking.firewall.interfaces = lib.mkIf ssh {
    ${config.services.netbird.clients.default.interface}.allowedTCPPorts = config.services.openssh.ports;
  };
  services.openssh = lib.mkIf ssh {
    enable = true;
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
}
