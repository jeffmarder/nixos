# Mullvad privacy VPN (daemon + GUI).
{
  nixos.modules.jsm = {
    services.mullvad-vpn = {
      enable = true;
      gui.enable = true;
    };
  };
}
