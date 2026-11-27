# NetBird: private mesh between my machines (incl. the family PC, for remote help).
{
  flake.modules.nixos.netbird = {
    services.netbird = {
      enable = true;
      ui.enable = true;
    };
    # After secrets exist, NetBird can log in unattended:
    # sops.secrets.netbird-setup-key = { };
    # services.netbird.clients.default.login.setupKeyFile = config.sops.secrets.netbird-setup-key.path;
  };
}
