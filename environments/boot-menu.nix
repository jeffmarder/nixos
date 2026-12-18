let
  entry = environment: {
    configuration = {
      disabledModules = [ ./plasma.nix ];
      imports = [ environment ];
    };
  };
in
{
  specialisation = {
    ghostty = entry ./plasma-ghostty.nix;
    gnome = entry ./gnome.nix;
    cosmic = entry ./cosmic.nix;
    hyprland = entry ./hyprland.nix;
  };
}
