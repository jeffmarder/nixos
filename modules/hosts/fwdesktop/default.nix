# fwdesktop: Framework Desktop, Ryzen AI Max+ 395 (Strix Halo), Radeon 8060S, 128 GB.
# Local LLM box, gaming, and later a build server / binary cache for fw13.
#
# Currently Fedora 45 KDE, hostname jsm-desktop, 2 TB NVMe (btrfs, ~1.3 TB used),
# LG 4K 27" over Wi-Fi (wlp192s0). Before installing:
#   - back up /home (disko wipes the disk)
#   - dnf + Flatpak apps: ported (brew: nothing needed)
#   - display scaling is per-machine KDE state; set it in System Settings
{ config, inputs, ... }:
{
  configurations.nixos.fwdesktop.channel = "unstable"; # newest everything; stable is the default
  configurations.nixos.fwdesktop.module = {
    imports =
      with config.aspects.nixos;
      [
        # what kind of machine
        core
        disk
        framework
        # who uses it
        jsm
        # what I do on it
        workstation
        personal
        productivity
        dev
        gaming
        ai
        local-llm
        media
        # secure-boot   # phase 2, after first boot
      ]
      ++ [
        inputs.nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
        ./_hardware.nix
      ];

    # ---- host-specific settings ----------------------------------------
    my.disk.device = "/dev/nvme0n1"; # TODO: use the /dev/disk/by-id/nvme-... path
    my.localLlm = {
      backend = "vulkan";
      serveOverNetbird = true; # Ollama + Open WebUI reachable from my machines, nowhere else
    };

    # Let the iGPU map most of the 128 GB as GTT memory for large models.
    # 27648000 pages x 4 KiB ~= 105 GiB. Leave BIOS UMA "dedicated" VRAM small.
    boot.kernelParams = [
      "ttm.pages_limit=27648000"
      "ttm.page_pool_size=27648000"
    ];

    services.openssh.openFirewall = true; # remote deploys: just deploy fwdesktop

    # LACT: GPU monitoring and control GUI (clocks, temps, usage, power
    # profile, e.g. "compute" while running models). Its settings stay in the
    # app (/etc/lact/config.yaml), not here, so the GUI can save them.
    # Overclocking/undervolting (hardware.amdgpu.overdrive) is left off: the
    # iGPU's power limits are managed by the firmware.
    services.lact.enable = true;
  };
}
