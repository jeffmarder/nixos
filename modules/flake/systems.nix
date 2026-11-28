# Flake-level plumbing: supported systems, `flake.modules.*`, formatter, dev shell.
{ inputs, ... }:
{
  imports = [
    inputs.flake-parts.flakeModules.modules
    inputs.treefmt-nix.flakeModule
  ];

  systems = [ "x86_64-linux" ];

  perSystem =
    { pkgs, system, ... }:
    {
      # pkgs for `nix build .#<package>` etc.; same unfree policy as the hosts.
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };

      # `nix fmt` formats and lints; `nix flake check` (without --no-build)
      # fails if a file isn't formatted or a lint would change it.
      #   nixfmt   the official formatter
      #   statix   anti-patterns (`x = x;` instead of inherit, useless parens, ...)
      #   deadnix  unused let bindings and function arguments
      # statix and deadnix fix what they find, so review `git diff` after `nix fmt`.
      treefmt = {
        projectRootFile = "flake.nix";
        programs = {
          nixfmt.enable = true;
          statix.enable = true;
          deadnix.enable = true;
        };
      };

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
          nixd # Nix language server
        ];
      };
    };
}
