# My networks: Wi-Fi, ControlD DNS, NetBird, Mullvad, Syncthing.
{ config, lib, ... }:
let
  # My Wi-Fi networks, declared: a reinstalled machine joins them with no
  # setup. The name is also the password's key under `wifi:` in
  # secrets/common.yaml; `controld = true` resolves DNS through ControlD over
  # TLS (Mullvad overrides DNS while connected); `security = "sae"` for WPA3
  # networks (default: WPA2, "wpa-psk").
  #
  # Networks joined by hand still work as usual (NetworkManager keeps those
  # in /etc). If one of them is declared here later, delete the old copy in
  # System Settings so it isn't listed twice.
  networks = {
    lucky = {
      ssid = "Lucky";
      controld = true;
    };
    tcc = {
      ssid = "TCC";
      controld = true;
      security = "sae"; # WPA3
    };
  };

  pskVar = name: "WIFI_PSK_" + lib.toUpper (lib.replaceStrings [ "-" ] [ "_" ] name);
  usesControld = net: net.controld or false;
in
{
  # ---- Wi-Fi + ControlD -------------------------------------------------------
  #
  # secrets/common.yaml:
  #   controld-dns: 76.76.2.22#<resolver-id>.dns.controld.com
  #   wifi:
  #     home: <password>

  sops.secrets = {
    # Readable by admins, so `controld-on` (below) can use it on other networks.
    controld-dns = {
      group = "wheel";
      mode = "0440";
    };
  }
  // lib.mapAttrs' (n: _: lib.nameValuePair "wifi/${n}" { }) networks;

  # One env file for NetworkManager, filled in from the individual secrets.
  sops.templates = lib.mkIf (networks != { }) {
    "networkmanager.env".content = lib.concatLines (
      [ "CONTROLD_DNS=${config.sops.placeholder.controld-dns}" ]
      ++ lib.mapAttrsToList (n: _: "${pskVar n}=${config.sops.placeholder."wifi/${n}"}") networks
    );
  };

  networking.networkmanager.ensureProfiles = lib.mkIf (networks != { }) {
    environmentFiles = [ config.sops.templates."networkmanager.env".path ];
    profiles = lib.mapAttrs (
      n: net:
      let
        ssid = net.ssid or n;
      in
      {
        connection = {
          id = ssid;
          type = "wifi";
        }
        // lib.optionalAttrs (usesControld net) { dns-over-tls = 2; }; # 2 = yes
        wifi = {
          inherit ssid;
          mode = "infrastructure";
        };
        wifi-security = {
          key-mgmt = net.security or "wpa-psk";
          psk = "$" + pskVar n;
        };
        ipv4 = {
          method = "auto";
        }
        // lib.optionalAttrs (usesControld net) {
          dns = "$CONTROLD_DNS";
          ignore-auto-dns = true;
        };
        ipv6 = {
          method = "auto";
        }
        // lib.optionalAttrs (usesControld net) { ignore-auto-dns = true; };
      }
    ) networks;
  };

  # ControlD on any other connection, by hand: `controld-on <connection>`.
  home-manager.users.jsm.programs.zsh.initContent = ''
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

  # ---- NetBird: private mesh between my machines (incl. the family PC, for remote help)

  services.netbird = {
    enable = true;
    ui.enable = true;
  };
  # Once secrets hold a setup key, NetBird can log in unattended:
  # sops.secrets.netbird-setup-key = { };
  # services.netbird.clients.default.login.setupKeyFile = config.sops.secrets.netbird-setup-key.path;

  # ---- Mullvad: privacy VPN (daemon + GUI) ------------------------------------

  services.mullvad-vpn = {
    enable = true;
    gui.enable = true;
  };

  # ---- Syncthing --------------------------------------------------------------
  # Runs for me only. Folders and devices stay in its web UI
  # (http://127.0.0.1:8384): runtime state, not config worth pinning. A host
  # can turn it off with a plain `= false`.

  home-manager.users.jsm.services.syncthing.enable = lib.mkDefault true;
  networking.firewall = lib.mkIf config.home-manager.users.jsm.services.syncthing.enable {
    allowedTCPPorts = [ 22000 ];
    allowedUDPPorts = [
      22000
      21027
    ];
  };
}
