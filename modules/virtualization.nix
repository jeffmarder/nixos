{ config, lib, ... }:

{
  options.my.virtualization.enable = lib.mkEnableOption "hosting virtual machines";

  config = lib.mkIf config.my.virtualization.enable {
    virtualisation.libvirtd.enable = true;
    programs.virt-manager.enable = true;
    users.users.${config.my.identity.username}.extraGroups = [ "libvirtd" ];
  };
}
