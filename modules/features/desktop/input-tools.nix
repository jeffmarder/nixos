# Voice typing (Vocalinux) and the typing/clipboard tools it and scripts use.
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.input-tools =
    { pkgs, ... }:
    {
      imports = [ top.aspects.nixos.flatpak ];
      services.flatpak.packages = [ "com.vocalinux.Vocalinux" ];

      programs.ydotool.enable = true; # runs ydotoold; members of `ydotool` can use it
      my.userGroups = [ "ydotool" ];
      environment.systemPackages = with pkgs; [
        wtype
        wl-clipboard
        xclip
      ];
    };
}
