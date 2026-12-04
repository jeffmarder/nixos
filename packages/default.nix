# Software nixpkgs doesn't have, or needs fixing. An overlay: every host gets
# these as pkgs.<name> (base/nix.nix), and `nix build .#<name>` builds one alone.
final: prev: {
  vocalinux = final.callPackage ./vocalinux.nix { };
  brother-ql1100 = final.callPackage ./brother-ql1100.nix { };
  wait-for-repo = final.callPackage ./wait-for-repo.nix { };
  btrfs-assistant = final.callPackage ./btrfs-assistant.nix { inherit (prev) btrfs-assistant; };
  fw-fanctrl = prev.fw-fanctrl.overrideAttrs (import ./fw-fanctrl.nix);
  rewind = final.callPackage ./rewind.nix { };
}
