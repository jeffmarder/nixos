# Me. Import `jsm` on a host to give me an account there.
#
# The Home Manager part is mine alone (other users on the same host don't get
# it): identity, SSH hosts, and syncthing, which syncs *my* files wherever I log in.
{ config, ... }:
let
  top = config;
  name = "jsm";
in
{
  flake.modules.nixos.jsm = {
    imports = [ top.aspects.nixos.syncthing ]; # opens its ports on the host

    my.users.${name} = {
      fullName = "Jeff Marder";
      admin = true;
      sshKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHZrLDl6fils03RQJFdDSeK3pHJFnkK5fNakODN5kN5m"
      ];
    };

    home-manager.users.${name}.imports = [ top.aspects.homeManager.jsm ];
  };

  flake.modules.homeManager.jsm = {
    imports = [ top.aspects.homeManager.syncthing ];

    # ControlD DNS-over-TLS on any NetworkManager connection (declared networks
    # in features/network/wifi.nix get it automatically). The resolver comes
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
