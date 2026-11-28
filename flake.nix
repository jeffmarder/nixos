{
  description = "jsm's machines: NixOS + Home Manager, dendritic layout";

  inputs = {
    # Two channels; each host picks one (`configurations.nixos.<host>.channel`,
    # modules/flake/hosts.nix). Other inputs follow unstable: they only supply
    # modules and a few tools, so that's fine for stable hosts too.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Bump both stable URLs at each release (YY.05 / YY.11; old one is
    # supported ~1 month after the next is out).
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Flake plumbing: every file under ./modules is a flake-parts module.
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";
    # `nix fmt` / `just check`: nixfmt + statix + deadnix (modules/flake/systems.nix).
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager-stable = {
      # TODO: release-26.11 once Home Manager branches it (master is 26.11 until then).
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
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
    # One color scheme for kitty, Helix and CLI tools (features/desktop/theme.nix).
    # Paired per channel like Home Manager (modules/flake/hosts.nix).
    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };
    stylix-stable = {
      # TODO: release-26.11 once Stylix branches it (master until then).
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs-stable";
      inputs.flake-parts.follows = "flake-parts";
    };
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nix-flatpak.url = "github:gmodena/nix-flatpak";
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Fast-moving AI CLIs (claude-code, codex, opencode, ...), updated daily.
    llm-agents.url = "github:numtide/llm-agents.nix";
  };

  # Every .nix file under ./modules is a flake-parts module, except files or
  # folders starting with `_` and `*.pkg.nix` (packages, used via callPackage).
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (
      inputs.import-tree.filterNot (inputs.nixpkgs.lib.hasSuffix ".pkg.nix") ./modules
    );
}
