# Command-line basics every machine gets.
{ config, ... }:
let
  top = config;
in
{
  flake.modules.nixos.core =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        vim
        wget
        curl
        unzip
        zip
        pciutils
        usbutils
        tcpdump
        nmap
        dnsutils # dig
        whois
        lsof
        rsync
        file
        bc
        dos2unix
      ];
      home-manager.sharedModules = [ top.aspects.homeManager.cli ];
    };

  flake.modules.homeManager.cli =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        fd
        ripgrep
        jq
        fastfetch
        tree
        just
      ];

      programs = {
        bat.enable = true;
        eza.enable = true;
        fzf.enable = true;
        htop.enable = true;
        lazygit.enable = true;

        # Identity is per person (modules/users/<name>.nix).
        git = {
          enable = true;
          settings = {
            init.defaultBranch = "main";
            pull.rebase = true;
          };
        };
      };
    };
}
