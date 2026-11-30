# What every machine gets (flake.nix adds it to each host).
{
  imports = [
    ./nix.nix # Nix itself, this repo's location
    ./boot.nix # bootloader, kernel, boot splash, zram
    ./disk.nix # disk layout, encryption, snapshots
    ./network.nix # NetworkManager, DNS, firewall, SSH
    ./locale.nix # time zone, language, keyboard
    ./users.nix # what every account shares
    ./secrets.nix # sops-nix
    ./home.nix # Home Manager, for every user
    ./shell.nix # zsh, prompt, command-line tools
    ./desktop.nix # Plasma, audio, Bluetooth, printing, fonts, Flatpak
    ./apps.nix # browsers, terminal, players, KDE utilities
    ./theme.nix # one color scheme (Stylix)
    ./updates # nightly updates; try/apply/revert/rollback
    ./cleanup.nix # housekeeping, all in one place
  ];
}
