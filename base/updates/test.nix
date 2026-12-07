# Run on a Linux KVM builder: nix build .#checks.x86_64-linux.published-updates
{
  pkgs,
  justfile,
  inventory,
}:
pkgs.testers.runNixOSTest {
  name = "published-updates";
  nodes.machine = {
    imports = [ ./default.nix ];
    my.autoUpgrade = {
      repository = "git://127.0.0.1/release";
      dates = "2099-01-01";
      onBattery = true;
    };
    virtualisation = {
      useBootLoader = true;
      useEFIBoot = true;
      writableStore = true;
      memorySize = 2048;
      diskSize = 4096;
    };
    boot.loader.systemd-boot.enable = true;
    boot.loader.grub.enable = false;
    nix = {
      enable = true;
      settings.experimental-features = [
        "nix-command"
        "flakes"
      ];
      settings.substituters = pkgs.lib.mkForce [ ];
    };
    specialisation = {
      published.configuration.environment.etc.intent.text = "published";
      experiment.configuration.environment.etc.intent.text = "experiment";
    };
    systemd.services.fixture-git.serviceConfig.ExecStart =
      "${pkgs.git}/bin/git daemon --reuseaddr --export-all --base-path=/srv/updates --listen=127.0.0.1 /srv/updates";
    environment.systemPackages = [
      pkgs.git
      pkgs.nvd
      pkgs.just
      pkgs.python3
    ];
    environment.etc."fixture/justfile".source = justfile;
    environment.etc."fixture/inventory.py".source = inventory;
    environment.etc."fixture/preview.sh".source = ./preview.sh;
    environment.etc."fixture/setup.sh".source = ./test-setup.sh;
  };
  testScript = builtins.readFile ./test.py;
}
