# Mullvad privacy VPN (daemon + GUI).
{
  flake.modules.nixos.mullvad = {
    services.mullvad-vpn = {
      enable = true;
      gui.enable = true;
    };
  };
}
