{ inputs, pkgs }:

{
  dotwork = inputs.dotwork.packages.${pkgs.stdenv.hostPlatform.system}.default;
  wait-for-repo = pkgs.callPackage ./wait-for-repo/package.nix { };
}
