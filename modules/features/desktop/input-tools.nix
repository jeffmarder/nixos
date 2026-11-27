# Voice typing (Vocalinux) and the typing/clipboard tools it and scripts use.
#
# Vocalinux isn't on Flathub or in nixpkgs; _vocalinux.nix packages it.
# Test the build alone: `nix build .#vocalinux`.
{
  flake.modules.nixos.input-tools =
    { pkgs, ... }:
    {
      programs.ydotool.enable = true; # runs ydotoold; members of `ydotool` can use it
      my.userGroups = [ "ydotool" ];
      environment.systemPackages = with pkgs; [
        (callPackage ./_vocalinux.nix { })
        wtype
        wl-clipboard
        xclip
      ];
    };

  # `nix build .#vocalinux`
  perSystem =
    { pkgs, ... }:
    {
      packages.vocalinux = pkgs.callPackage ./_vocalinux.nix { };
    };
}
