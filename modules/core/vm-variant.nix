# Settings used only by `nixos-rebuild build-vm` (`just vm <host>`), which boots
# any host's config in QEMU with a throwaway disk. Real installs ignore this.
{
  flake.modules.nixos.core = {
    virtualisation.vmVariant.virtualisation = {
      memorySize = 8192;
      cores = 4;
      diskSize = 32768;
      qemu.options = [ "-vga virtio" ];
    };
  };
}
