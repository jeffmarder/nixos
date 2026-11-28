# Voice typing (Vocalinux) and the typing/clipboard tools it and scripts use.
#
# Vocalinux isn't on Flathub or in nixpkgs; vocalinux.pkg.nix packages it.
# Test the build alone: `nix build .#vocalinux`.
{
  nixos.modules.jsm =
    { pkgs, ... }:
    {
      programs.ydotool.enable = true; # runs ydotoold; members of `ydotool` can use it
      users.users.jsm.extraGroups = [ "ydotool" ]; # me only, not everyone on the host
      environment.systemPackages = with pkgs; [
        (callPackage ./vocalinux.pkg.nix { })
        wtype
        wl-clipboard
        xclip
      ];
    };

  # `nix build .#vocalinux`
  perSystem =
    { pkgs, ... }:
    {
      packages.vocalinux = pkgs.callPackage ./vocalinux.pkg.nix { };
    };
}
