{ lib, pkgs, ... }:

{
  boot.kernelPackages = pkgs.linuxPackages_latest;

  services.scx-loader = {
    enable = true;
    config.default_sched = "scx_lavd";
  };

  specialisation.lts.configuration = {
    boot.kernelPackages = lib.mkForce pkgs.linuxPackages;
    services.scx-loader.enable = lib.mkForce false;
  };
}
