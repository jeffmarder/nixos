# Me, with everything that's mine. A host that imports `users.jsm` gets my account
# and my setup; other people on the host get none of it.
{
  imports = [
    ./apps.nix # my apps, voice typing
    ./plasma.nix # my KDE Plasma setup
    ./network.nix # Wi-Fi, ControlD, NetBird, Mullvad, Syncthing
    ./label-printer.nix # Brother QL-1100
  ];

  users.users.jsm = {
    isNormalUser = true;
    description = "Jeff Marder";
    extraGroups = [
      "wheel" # admin: sudo, and changes to the system
      "networkmanager"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHZrLDl6fils03RQJFdDSeK3pHJFnkK5fNakODN5kN5m"
    ];
  };

  # Only in the throwaway VM of `just vm <host>`: a password to log in with
  # (real machines get theirs at install; see base/boot.nix for the VM's size).
  virtualisation.vmVariant.users.users.jsm.initialPassword = "test";

  home-manager.users.jsm = {
    programs.git.settings.user = {
      name = "Jeff Marder";
      email = "jeffmarder@fastmail.com";
    };

    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
      # Keys are raw ssh_config directives.
      settings = {
        prism-dev = {
          HostName = "ovh-vps-1";
          User = "jsm";
          IdentityFile = "~/.ssh/id_ed25519";
        };
        forgejo = {
          HostName = "git";
          User = "git";
          IdentityFile = "~/.ssh/id_ed25519";
        };
        "*".AddKeysToAgent = "yes";
      };
    };
  };
}
