{ config, modulesPath, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
  ];

  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;

  disko.devices.disk.main.device = "/dev/vda";

  my.device.id = "vm";

  # Only the disposable preview uses a RAM disk and automatic login.
  virtualisation.vmVariant = {
    disabledModules = [ ../modules/snapshots.nix ];
    systemd.services.flatpak-managed-install.enable = false;
    virtualisation = {
      memorySize = 4096;
      cores = 4;
      diskImage = null;
    };
    services.displayManager.autoLogin = {
      enable = true;
      user = config.my.identity.username;
    };
  };
}
