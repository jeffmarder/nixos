{ config, ... }:

{
  virtualisation.libvirtd.enable = true;
  programs.virt-manager.enable = true;
  users.users.${config.my.identity.username}.extraGroups = [ "libvirtd" ];
}
