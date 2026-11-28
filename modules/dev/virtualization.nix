# libvirt + virt-manager (where the `vm` host gets installed for testing).
{
  nixos.modules.dev =
    { config, lib, ... }:
    {
      virtualisation.libvirtd = {
        enable = true;
        qemu.swtpm.enable = true; # TPM for Windows 11 / Secure Boot guests
      };
      programs.virt-manager.enable = true;
      # Every account on the host can manage VMs.
      users.groups.libvirtd.members = lib.attrNames (
        lib.filterAttrs (_: u: u.isNormalUser) config.users.users
      );
    };
}
