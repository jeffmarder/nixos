# Apps that are mine rather than any machine's: installed for me on every host
# I'm on (including the family PC), not for other users.
{
  flake.modules.homeManager.jsm =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        bitwarden-desktop
        # "System" in the app menu: the `sys` menu (modules/core/sys.nix) in kitty.
        (makeDesktopItem {
          name = "sys";
          desktopName = "System";
          genericName = "NixOS configuration";
          comment = "Update, inspect and change this machine's configuration";
          exec = "kitty --title System sys";
          icon = "nix-snowflake";
          categories = [ "System" ];
        })
      ];
    };
}
