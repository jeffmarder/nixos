{
  flake.modules.nixos.office =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        libreoffice-qt
        hunspell
        hunspellDicts.en_US
        calibre
        libation # Audible library manager
        thunderbird
      ];
    };
}
