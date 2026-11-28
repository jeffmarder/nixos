# Me, with my whole setup. Import `jsm` on a host to give me an account there.
#
# Everything in modules/users/jsm/ comes along: my account, my Home Manager
# config (identity, SSH hosts, Syncthing, Plasma, apps) and the system parts
# that are mine (NetBird, Wi-Fi networks, Mullvad, label printer, voice
# typing, Argus). Other users on the same host get none of my Home Manager
# config.
{ lib, config, ... }:
let
  name = "jsm";
in
{
  options.nixos.modules.${name} = lib.mkOption {
    type = lib.types.deferredModule;
    description = "Jeff: account, home setup and his own services.";
  };
  options.homeManager.modules.${name} = lib.mkOption {
    type = lib.types.deferredModule;
    description = "Jeff's Home Manager config, for his account only.";
  };

  config.nixos.modules.${name} = {
    users.users.${name} = {
      isNormalUser = true;
      description = "Jeff Marder";
      extraGroups = [
        "wheel" # admin: sudo, and changes to the system
        "networkmanager"
      ];
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHZrLDl6fils03RQJFdDSeK3pHJFnkK5fNakODN5kN5m"
      ];
      initialPassword = "changeme"; # first boot only; then `passwd`
    };

    home-manager.users.${name}.imports = [ config.homeManager.modules.${name} ];
  };

  config.homeManager.modules.${name} = {
    # ControlD DNS-over-TLS on any NetworkManager connection (declared networks
    # in wifi.nix get it automatically). The resolver comes
    # from secrets, so it isn't in this repo.
    programs.zsh.initContent = ''
      controld-on() {
        local dns
        dns=$(cat /run/secrets/controld-dns 2>/dev/null) || { echo "controld-dns secret not available (see secrets/README.md)" >&2; return 1; }
        nmcli connection modify "$1" \
          ipv4.dns "$dns" \
          ipv4.ignore-auto-dns yes ipv6.ignore-auto-dns yes \
          connection.dns-over-tls yes &&
        nmcli connection up "$1"
      }
      controld-off() {
        nmcli connection modify "$1" \
          ipv4.dns "" \
          ipv4.ignore-auto-dns no ipv6.ignore-auto-dns no \
          connection.dns-over-tls default &&
        nmcli connection up "$1"
      }
      _nm_connections() { compadd -- ''${(f)"$(nmcli -g NAME connection show)"} }
      compdef _nm_connections controld-on controld-off
    '';

    programs.git.settings.user = {
      name = "Jeff Marder";
      email = "jeffmarder@fastmail.com";
    };

    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
      # Keys are raw ssh_config directives.
      settings = {
        prism-dev = {
          HostName = "ovh-vps-1";
          User = name;
          IdentityFile = "~/.ssh/id_ed25519";
        };
        forgejo = {
          HostName = "git";
          User = "git";
          IdentityFile = "~/.ssh/id_ed25519";
        };
        "*".AddKeysToAgent = "yes";
      };
    };
  };
}
