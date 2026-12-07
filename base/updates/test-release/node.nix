{ pkgs, lib, ... }: {
  imports = [ ./base/updates ];
  my.autoUpgrade = {
    repository = "git://author/releases.git";
    dates = "2099-01-01";
    onBattery = true;
  };
  virtualisation = {
    useBootLoader = true;
    useEFIBoot = true;
    # The EFI backing image fits its initial closure exactly. Grow both the
    # partition and the filesystem for the derivations evaluated in the guest.
    fileSystems."/".autoResize = true;
    diskSize = 16384;
    memorySize = 4096;
    cores = 3;
    sharedDirectories.releases = {
      source = builtins.readFile ./share-path;
      target = "/mnt/export";
    };
  };
  nix = {
    enable = true;
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      substituters = lib.mkForce [ "file:///mnt/export/cache" ];
      require-sigs = false; # disposable offline guest, read-only cache prepared by test
    };
  };
  boot.growPartition = true;
  boot.loader.systemd-boot.enable = true;
  boot.loader.grub.enable = false;
  users.users.jsm = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };
  security.sudo.wheelNeedsPassword = true;
  networking.firewall.allowedTCPPorts = [ 9418 ];
  systemd.services.fixture-git = {
    after = [ "mnt-export.mount" ];
    serviceConfig.ExecStart = "${pkgs.git}/bin/git daemon --reuseaddr --export-all --enable=receive-pack --base-path=/srv /srv";
  };
  environment.etc."nixos-preferences/zed/settings.json".text =
    builtins.readFile ./config/zed/settings.json;
  environment.systemPackages = [
    pkgs.just
    pkgs.git
    pkgs.nvd
    pkgs.python3
    pkgs.nixos-install-tools
  ]
  ++ import ./lib/read-packages.nix pkgs ./roles/dev.packages;
}
