# One nixpkgs attribute path per line. Keep comments alongside the packages.
pkgs: file:
let
  inherit (pkgs) lib;
  resolve =
    index: line:
    let
      name = lib.trim (lib.head (lib.splitString "#" line));
      pkg = lib.attrByPath (lib.splitString "." name) null pkgs;
    in
    lib.optional (name != "") (
      if lib.isDerivation pkg then
        pkg
      else
        throw "${toString file}:${toString index}: unknown package or non-package attribute '${name}'"
    );
in
lib.concatLists (lib.imap1 resolve (lib.splitString "\n" (builtins.readFile file)))
