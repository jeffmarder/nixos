{ config, ... }:
{
  specialisation.playground.configuration.imports = [ (import ./playground.nix config) ];
  specialisation.ghostty.configuration.imports = [ ./ghostty.nix ];
  specialisation.gnome.configuration.imports = [ ./gnome.nix ];
}
