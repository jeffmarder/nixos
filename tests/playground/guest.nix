{ config, lib, pkgs, ... }:
{
  my.identity = {
    username = lib.mkForce "tester";
    name = lib.mkForce "Test User";
    email = lib.mkForce "test@example.invalid";
  };
  my.system.snapshots.enable = lib.mkForce false;
  my.network = {
    mullvad.enable = lib.mkForce false;
    netbird.enable = lib.mkForce false;
    ssh.enable = lib.mkForce false;
  };
  systemd.services.flathub.enable = false;
  services.btrfs.autoScrub.enable = lib.mkForce false;
  services.displayManager.autoLogin = { enable = true; user = "tester"; };
  services.displayManager.defaultSession = "plasma";
  services.displayManager.sddm.autoLogin.relogin = true;
  specialisation = lib.mkForce {};
  boot.initrd.luks.devices = lib.mkForce {};
  boot.initrd.kernelModules = [ "9p" "9pnet_virtio" "virtio_blk" "virtio_gpu" ];
  boot.plymouth.enable = lib.mkForce false;
  boot.kernelParams = [ "console=tty0" "console=ttyS0" ];
  fileSystems = lib.mkForce {
    "/" = { device = "/dev/vda"; fsType = "btrfs"; };
    "/nix/store" = {
      device = "store"; fsType = "9p"; neededForBoot = true;
      options = [ "trans=virtio" "version=9p2000.L" "msize=262144" "cache=loose" "ro" ];
    };
  };
  systemd.services.lab = {
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.bash}/bin/bash --norc -i";
      StandardInput = "tty-force";
      StandardOutput = "tty";
      StandardError = "tty";
      TTYPath = "/dev/ttyS1";
      Restart = "always";
      TimeoutStopSec = "2s";
    };
    environment.PATH = lib.mkForce "/run/current-system/sw/bin";
  };
  environment.systemPackages = [ pkgs.kdePackages.kconfig pkgs.kdePackages.qttools pkgs.kdePackages.kcmutils ];
  systemd.services.lab-register = {
    wantedBy = [ "multi-user.target" ];
    before = [ "home-manager-tester.service" "display-manager.service" ];
    serviceConfig.Type = "oneshot";
    script = let
      closure = pkgs.closureInfo { rootPaths = [ config.home-manager.users.tester.home.activationPackage ]; };
    in ''
      ${config.nix.package}/bin/nix-store --load-db < ${closure}/registration
    '';
  };
}
