{ lib, pkgs, ... }:

{
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 15;
  };
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.plymouth.enable = true;

  services.scx-loader = {
    enable = true;
    config.default_sched = "scx_lavd";
  };

  specialisation.lts.configuration = {
    boot.kernelPackages = lib.mkForce pkgs.linuxPackages;
    boot.plymouth.enable = lib.mkForce false;
    services.scx-loader.enable = lib.mkForce false;
  };
}
