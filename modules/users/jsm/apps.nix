# Apps that are mine rather than any machine's: installed for me on every host
# I'm on (including the family PC), not for other users.
{
  flake.modules.homeManager.jsm =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        bitwarden-desktop
      ];
    };
}
