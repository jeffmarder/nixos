# Runs as a QEMU/KVM (libvirt) guest.
{ modulesPath, ... }:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];
  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true; # clipboard + auto-resize in virt-manager
}
