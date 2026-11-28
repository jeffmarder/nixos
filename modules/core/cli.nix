# Command-line basics every machine gets.
{
  nixos.modules.core =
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
    };

  homeManager.modules.core =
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
