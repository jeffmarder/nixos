# `nix fmt` formats and lints; `nix flake check` fails if it would change a file.
#   nixfmt   the official formatter
#   statix   anti-patterns (`x = x;` instead of inherit, useless parens, ...)
#   deadnix  unused let bindings and function arguments
# statix and deadnix fix what they find, so review `git diff` after `nix fmt`.
{
  projectRootFile = "flake.nix";
  programs = {
    nixfmt.enable = true;
    statix.enable = true;
    deadnix.enable = true;
  };
}
