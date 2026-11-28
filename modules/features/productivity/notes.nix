# Note apps: Logseq and Obsidian.
# Logseq: the Flatpak is Logseq's own build; nixpkgs' package depends on an
# end-of-life Electron that nixpkgs refuses to build (marked insecure).
# Obsidian: from nixpkgs (unfree, allowed in core/nix.nix).
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.notes =
    { pkgs, ... }:
    {
      imports = [ top.aspects.nixos.flatpak ];
      services.flatpak.packages = [ "com.logseq.Logseq" ];
      environment.systemPackages = [ pkgs.obsidian ];
    };
}
