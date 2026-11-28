# Syncthing. Person-scoped: a user file imports it (see modules/users/jsm/default.nix),
# so it runs for that person only. Folders/devices stay in its web UI
# (http://127.0.0.1:8384): runtime state, not config worth pinning.
{
  # Host side: open the sync/discovery ports.
  nixos.modules.jsm.networking.firewall = {
    allowedTCPPorts = [ 22000 ];
    allowedUDPPorts = [
      22000
      21027
    ];
  };

  # User side: the service itself.
  # A default, so a host can switch it off for someone with a plain `= false`.
  homeManager.modules.jsm =
    { lib, ... }:
    {
      services.syncthing.enable = lib.mkDefault true;
    };
}
