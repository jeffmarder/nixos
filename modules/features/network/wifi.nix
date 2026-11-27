# My Wi-Fi networks, declared: a reinstalled machine joins them with no setup.
# Networks marked `controld` resolve DNS through ControlD over TLS (what the
# old `controld-on` did by hand). Mullvad overrides DNS while connected.
#
# Passwords and the ControlD resolver live in secrets/common.yaml:
#
#   controld-dns: 76.76.2.22#<resolver-id>.dns.controld.com
#   wifi:
#     home: <password>          # one key per network below
#
# Networks you join by hand still work as usual (NetworkManager keeps those in
# /etc). If one of them is declared here later, delete the old copy in
# System Settings so it isn't listed twice.
{
  flake.modules.nixos.wifi =
    { config, lib, ... }:
    let
      networks = config.my.wifi.networks;
      pskVar = name: "WIFI_PSK_" + lib.toUpper (lib.replaceStrings [ "-" ] [ "_" ] name);
    in
    {
      options.my.wifi.networks = lib.mkOption {
        description = "Wi-Fi networks by short name (also the secret key: wifi/<name>).";
        default = { };
        example = {
          home = {
            ssid = "MyHomeWifi";
            controld = true;
          };
        };
        type = lib.types.attrsOf (
          lib.types.submodule (
            { name, ... }:
            {
              options = {
                ssid = lib.mkOption {
                  type = lib.types.str;
                  default = name;
                };
                controld = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                  description = "Use ControlD (DNS over TLS) on this network.";
                };
              };
            }
          )
        );
      };

      config = lib.mkMerge [
        {
          # TODO: add networks (short name = key under `wifi:` in secrets/common.yaml).
          my.wifi.networks = {
            # home = { ssid = "TODO"; controld = true; };
          };
        }

        # The resolver is readable by admins, so `controld-on` can use it on other networks.
        (lib.mkIf config.my.secrets.enable {
          sops.secrets.controld-dns = {
            group = "wheel";
            mode = "0440";
          };
        })

        (lib.mkIf (networks != { }) {
          assertions = [
            {
              assertion = config.my.secrets.enable;
              message = "my.wifi.networks needs secrets/common.yaml with the Wi-Fi passwords (see secrets/README.md).";
            }
          ];

          sops.secrets = lib.mapAttrs' (n: _: lib.nameValuePair "wifi/${n}" { }) networks;

          # One env file for NetworkManager, filled in from the individual secrets.
          sops.templates."networkmanager.env".content = lib.concatLines (
            [ "CONTROLD_DNS=${config.sops.placeholder.controld-dns}" ]
            ++ lib.mapAttrsToList (n: _: "${pskVar n}=${config.sops.placeholder."wifi/${n}"}") networks
          );

          networking.networkmanager.ensureProfiles = {
            environmentFiles = [ config.sops.templates."networkmanager.env".path ];
            profiles = lib.mapAttrs (n: net: {
              connection = {
                id = net.ssid;
                type = "wifi";
              }
              // lib.optionalAttrs net.controld { dns-over-tls = 2; }; # 2 = yes
              wifi = {
                inherit (net) ssid;
                mode = "infrastructure";
              };
              wifi-security = {
                key-mgmt = "wpa-psk";
                psk = "$" + pskVar n;
              };
              ipv4 = {
                method = "auto";
              }
              // lib.optionalAttrs net.controld {
                dns = "$CONTROLD_DNS";
                ignore-auto-dns = true;
              };
              ipv6 = {
                method = "auto";
              }
              // lib.optionalAttrs net.controld { ignore-auto-dns = true; };
            }) networks;
          };
        })
      ];
    };
}
