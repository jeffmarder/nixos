# Declarative Flatpaks, for apps nixpkgs doesn't have. Features add their own
# apps to `services.flatpak.packages` (e.g. notes.nix adds Logseq); this file
# just turns Flatpak on. With uninstallUnmanaged, the listed apps are the
# *only* ones: something installed from Discover is removed on the next switch.
{ inputs, ... }:
{
  flake.modules.nixos.flatpak = {
    imports = [ inputs.nix-flatpak.nixosModules.nix-flatpak ];

    services.flatpak = {
      enable = true;
      uninstallUnmanaged = true;
      update.auto = {
        enable = true;
        onCalendar = "weekly";
      };
    };
  };
}
