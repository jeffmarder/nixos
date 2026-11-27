# Lets prebuilt Linux binaries run on NixOS (Mason LSPs, uv-managed Pythons,
# mise downloads, JetBrains IDEs, random release tarballs). The pragmatic
# escape hatch; without it you'd hit "No such file or directory" on ld-linux.
{
  flake.modules.nixos.nix-ld = {
    programs.nix-ld.enable = true;
  };
}
