# Flake-level plumbing: supported systems, `flake.modules.*`, formatter, dev shell.
{ inputs, ... }:
{
  imports = [ inputs.flake-parts.flakeModules.modules ];

  systems = [ "x86_64-linux" ];

  perSystem =
    { pkgs, system, ... }:
    {
      # pkgs for `nix build .#<package>` etc.; same unfree policy as the hosts.
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };

      formatter = pkgs.nixfmt-tree;

      # `nix develop` (or direnv) inside this repo gives you the tools to manage it.
      devShells.default = pkgs.mkShell {
        packages = with pkgs; [
          just # task runner (see ./justfile)
          nh # nicer nixos-rebuild with diffs
          nvd # diff two system generations
          jq
          sops # edit encrypted secrets
          age
          ssh-to-age # turn ssh keys into age keys for sops
          nixfmt-tree
          nixd # Nix language server
        ];
      };
    };
}
