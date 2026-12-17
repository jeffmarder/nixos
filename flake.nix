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
    rewind = {
      url = "github:jeffmarder/rewind";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dotwork = {
      url = "github:jeffmarder/dotwork";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }@inputs:
    let
      device = name: module: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [
          home-manager.nixosModules.home-manager
          ./base.nix
          ./environment.nix
          ./modules
          module
          {
            my.device.id = name;
            networking.hostName = nixpkgs.lib.mkDefault name;
          }
        ];
      };
      fw13 = device "fw13" ./devices/framework-13.nix;
      fwdesktop = device "fwdesktop" ./devices/framework-desktop.nix;
      vm = device "vm" {
        imports = [ ./devices/qemu.nix ];
        my.policy.rehearsal = true;
      };
    in
    {
      nixosConfigurations = {
        inherit fw13 fwdesktop vm;
        vm-gnome = vm.extendModules { modules = [ ./experiments/gnome.nix ]; };
        fw13-ghostty = fw13.extendModules { modules = [ ./experiments/ghostty.nix ]; };
        fw13-experiments = fw13.extendModules { modules = [ ./experiments/fw13.nix ]; };
      };

      packages.x86_64-linux =
        let pkgs = nixpkgs.legacyPackages.x86_64-linux;
        in (import ./packages { inherit inputs pkgs; }) // {
          inherit (pkgs) nh;
          experiment = pkgs.writeShellApplication {
            name = "experiment";
            runtimeInputs = [ pkgs.python3 pkgs.util-linux pkgs.kdePackages.kconfig pkgs.git ];
            text = ''
              export PLAYGROUND_OBSERVE=${./experiments/observe.nix}
              exec python3 ${./experiments/experiment.py} "$@"
            '';
          };
        };
      checks.x86_64-linux = import ./tests { inherit fw13 fwdesktop vm; };
    };
}
