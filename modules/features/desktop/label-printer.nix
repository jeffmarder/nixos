# Brother QL-1100 label printer: driver + a ready-made CUPS queue.
#
# The queue is created by NixOS (hardware.printers), so a fresh install prints
# labels with no setup. Find the exact USB URI with the printer plugged in:
#   lpinfo -v | grep -i brother        (as root)
# and set `my.labelPrinter.deviceUri` on the host if the default doesn't match.
#
# Test without the printer: `nix build .#brother-ql1100` builds the driver.
{
  flake.modules.nixos.label-printer =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my.labelPrinter;
      driver = pkgs.callPackage ./_brother-ql1100.nix { };
    in
    {
      options.my.labelPrinter = {
        name = lib.mkOption {
          type = lib.types.str;
          default = "Brother_QL-1100";
        };
        deviceUri = lib.mkOption {
          type = lib.types.str;
          default = "usb://Brother/QL-1100";
          example = "usb://Brother/QL-1100?serial=000G0Z123456";
        };
        pageSize = lib.mkOption {
          type = lib.types.str;
          default = "29x90";
          description = "Default label, as named in the PPD (e.g. 62X1, 102x152, DT102x51).";
        };
      };

      config = {
        services.printing = {
          enable = true;
          drivers = [ driver ];
        };

        # Brother's binaries read /opt/brother/PTouch/<model>/inf/* directly.
        systemd.tmpfiles.rules = [
          "L+ /opt/brother/PTouch/${driver.model} - - - - ${driver}/opt/brother/PTouch/${driver.model}"
        ];

        hardware.printers = {
          ensurePrinters = [
            {
              inherit (cfg) name deviceUri;
              description = "Brother QL-1100 label printer";
              model = driver.ppd;
              ppdOptions.PageSize = cfg.pageSize;
            }
          ];
        };

        environment.systemPackages = [ driver ]; # brpapertoollpr_ql1100 (custom label sizes)
      };
    };

  # `nix build .#brother-ql1100`
  perSystem =
    { pkgs, ... }:
    {
      packages.brother-ql1100 = pkgs.callPackage ./_brother-ql1100.nix { };
    };
}
