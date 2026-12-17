{
  description = "One environment, many devices";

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
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    llm-agents.url = "github:numtide/llm-agents.nix";
  };

  outputs =
    { nixpkgs, home-manager, ... }@inputs:
    let
      device = name: hardware: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [
          home-manager.nixosModules.home-manager
          ./base.nix
          ./preferences.nix
          ./environment.nix
          ./modules
          hardware
          ./devices/${name}.nix
          { networking.hostName = nixpkgs.lib.mkDefault name; }
        ];
      };
      fw13 = device "fw13" ./hardware/framework-13.nix;
      fwdesktop = device "fwdesktop" ./hardware/framework-desktop.nix;
      vm = device "vm" ./hardware/qemu.nix;
    in
    {
      nixosConfigurations = {
        inherit fw13 fwdesktop vm;
        fw13-ghostty = fw13.extendModules { modules = [ ./experiments/ghostty.nix ]; };
        fw13-experiments = fw13.extendModules { modules = [ ./experiments/fw13.nix ]; };
      };

      packages.x86_64-linux.nh = nixpkgs.legacyPackages.x86_64-linux.nh;
      checks.x86_64-linux = import ./tests { inherit fw13 fwdesktop vm; };
    };
}
