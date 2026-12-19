{
  description = "One configuration, many devices";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    rewind = {
      url = "github:jeffmarder/rewind";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=v0.8.0";
    dotwork = {
      url = "github:jeffmarder/dotwork";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    let
      build = { device, rehearsal ? false }: environment: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs rehearsal; };
        modules = [ ./configuration.nix device environment ];
      };

      laptop = build { device = ./devices/framework-13.nix; };
      desktop = build { device = ./devices/framework-desktop.nix; };
      guest = build { device = ./devices/qemu.nix; rehearsal = true; };

      systems = rec {
        fw13-plasma = laptop ./environments/plasma.nix;
        fw13-gnome = laptop ./environments/gnome.nix;
        fw13-cosmic = laptop ./environments/cosmic.nix;
        fw13-hyprland = laptop ./environments/hyprland.nix;
        fw13-ghostty = laptop ./environments/plasma-ghostty.nix;
        fwdesktop-plasma = desktop ./environments/plasma.nix;
        vm-plasma = guest ./environments/plasma.nix;
        vm-gnome = guest ./environments/gnome.nix;

        fw13-boot-menu = fw13-plasma.extendModules {
          modules = [ ./environments/boot-menu.nix ];
        };

        fwdesktop-boot-menu = fwdesktop-plasma.extendModules {
          modules = [ ./environments/boot-menu.nix ];
        };

        fw13 = fw13-plasma;
        fwdesktop = fwdesktop-plasma;
        vm = vm-plasma;
      };
    in
    {
      nixosConfigurations = systems;

      packages.x86_64-linux =
        let pkgs = nixpkgs.legacyPackages.x86_64-linux;
        in (import ./packages { inherit inputs pkgs; }) // {
          inherit (pkgs) nh;
        };
      checks.x86_64-linux = import ./tests systems;
    };
}
