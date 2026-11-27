# libvirt + virt-manager (where the `vm` host gets installed for testing).
{
  flake.modules.nixos.virtualization = {
    virtualisation.libvirtd = {
      enable = true;
      qemu.swtpm.enable = true; # TPM for Windows 11 / Secure Boot guests
    };
    programs.virt-manager.enable = true;
    my.userGroups = [ "libvirtd" ];
  };
}
