# Logseq. The Flatpak is Logseq's own build; nixpkgs' package depends on an
# end-of-life Electron that nixpkgs refuses to build (marked insecure).
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.notes = {
    imports = [ top.aspects.nixos.flatpak ];
    services.flatpak.packages = [ "com.logseq.Logseq" ];
  };
}
