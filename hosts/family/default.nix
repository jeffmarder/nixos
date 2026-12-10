# family: the shared family PC (currently Arch). Basic productivity + games.
#
# Everyone else is a non-admin user: they can use it, not break it, and any
# bad change rolls back from the boot menu. I'm the admin; NetBird lets me
# fix it remotely.
#
# TODO before install: hardware (run `fastfetch` there), disk device, real users.
{
  imports = [
    ./hardware.nix

    # Who uses it
    ../../users/jsm # admin
    ../../users/guest.nix # the family (add people: copy users/guest.nix)

    # What it's for
    ../../roles/productivity.nix
    ../../roles/gaming.nix
  ];

  my.disk.device = "/dev/nvme0n1"; # TODO: real device (by-id)

  # My Syncthing's web page has no password, and others log in here: they
  # could use it to share my folders to their own devices.
  home-manager.users.jsm.services.syncthing.enable = false;

  # The NixOS release this machine was first installed with; never changed
  # afterwards (see hosts/fw13/default.nix). TODO: set at install.
  system.stateVersion = "26.11";
}
