# AppImages: run them directly (`./thing.AppImage`) via binfmt, and manage
# them (menu entries, updates) with Gear Lever.
{
  flake.modules.nixos.appimage =
    { pkgs, ... }:
    {
      programs.appimage = {
        enable = true;
        binfmt = true;
      };
      environment.systemPackages = [ pkgs.gearlever ];
    };
}
