{
  flake.modules.nixos.fonts =
    { pkgs, ... }:
    {
      fonts = {
        packages = with pkgs; [
          noto-fonts
          noto-fonts-cjk-sans
          noto-fonts-color-emoji
          jetbrains-mono
          nerd-fonts.jetbrains-mono
        ];
        fontconfig.defaultFonts.monospace = [ "JetBrains Mono" ];
      };
    };
}
