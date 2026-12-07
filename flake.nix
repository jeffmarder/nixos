{
  description = "Jeff's machines: NixOS + Home Manager";

  inputs = {
    # Stable NixOS: security and bug fixes only, a new release every May and
    # November (change the three 26.11s below together). An update that fails
    # to build changes nothing (base/updates).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # Rolling, like Arch: for the few packages wanted newer, as
    # pkgs.unstable.<name> (base/nix.nix).
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    # One color scheme for the terminal, editors and CLI tools (base/theme.nix).
    stylix = {
      url = "github:nix-community/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nix-flatpak.url = "github:gmodena/nix-flatpak";
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Fast-moving AI CLIs (claude-code, codex, opencode, ...), updated daily.
    llm-agents.url = "github:numtide/llm-agents.nix";
    # `nix fmt`: nixfmt + statix + deadnix (treefmt.nix).
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, ... }@inputs:
    let
      inherit (nixpkgs) lib;

      readPackages = import ./lib/read-packages.nix;

      # Every module in a folder, by name: roles.laptop = ./roles/laptop.nix,
      # users.jsm = ./users/jsm. Hosts import roles and users by these names.
      byName =
        dir:
        lib.mapAttrs'
          (file: _: {
            name = lib.removeSuffix ".nix" file;
            value = dir + "/${file}";
          })
          (
            lib.filterAttrs (file: kind: kind == "directory" || lib.hasSuffix ".nix" file) (
              builtins.readDir dir
            )
          );

      # A host is base/ (what every machine gets) plus hosts/<name>/.
      host =
        name:
        lib.nixosSystem {
          specialArgs = {
            inherit inputs readPackages;
            roles = byName ./roles;
            users = byName ./users;
          };
          modules = [
            inputs.home-manager.nixosModules.home-manager
            inputs.stylix.nixosModules.stylix
            ./base
            ./hosts/${name}
            (
              { pkgs, ... }:
              let
                list = ./hosts + "/${name}/packages";
              in
              {
                networking.hostName = lib.mkDefault name;
                system.configurationRevision = self.rev or null;
                environment.systemPackages = lib.optionals (builtins.pathExists list) (readPackages pkgs list);
              }
            )
          ];
        };

      pkgs = import nixpkgs {
        system = "x86_64-linux";
        config.allowUnfree = true;
        overlays = [ (import ./packages) ];
      };
      treefmt = inputs.treefmt-nix.lib.evalModule pkgs ./treefmt.nix;
    in
    {
      nixosConfigurations = lib.genAttrs [
        "fw13" # Framework 13, daily driver
        "fwdesktop" # Framework Desktop: local LLMs, games
        "family" # the family PC
        "vm" # test bed
      ] host;

      # Software nixpkgs doesn't have (packages/): `nix build .#vocalinux`.
      packages.x86_64-linux = {
        inherit (pkgs)
          vocalinux
          brother-ql1100
          wait-for-repo
          rewind
          ;
        # Installer ISO (installer/): installer/build-iso.sh or `just iso`. Includes tracked local edits.
        # Keep the installer image for personal use.
        installer-iso =
          (lib.nixosSystem {
            specialArgs = { inherit inputs; };
            modules = [ ./installer ];
          }).config.system.build.isoImage;
      };

      # `just show|compare|has`: what is on each machine, as text or structured sections (inventory.nix).
      inventory = import ./inventory.nix {
        inherit lib;
        hosts = self.nixosConfigurations;
        src = self;
      };

      formatter.x86_64-linux = treefmt.config.build.wrapper;
      checks.x86_64-linux = {
        formatting = treefmt.config.build.check self;
        machine-policy = import ./tests/machine-policy.nix { inherit pkgs inputs; };
        published-updates = import ./base/updates/test.nix {
          inherit pkgs;
          justfile = ./justfile;
          inventory = ./lib/inventory.py;
        };
      };

      # `nix develop` (or direnv) in this repo: the tools to manage it.
      devShells.x86_64-linux.default = pkgs.mkShell {
        packages = with pkgs; [
          just # task runner (./justfile)
          nh # nixos-rebuild with readable diffs
          nvd # diff two system generations
          jq
          python3
          sops # edit encrypted secrets
          age
          ssh-to-age # turn SSH host keys into age keys for sops
          yq-go # edit .sops.yaml (just register-host)
          nixd # Nix language server
        ];
      };
    };
}
