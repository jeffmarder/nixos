{ fw13, fwdesktop, vm }:

let
  inherit (fw13.pkgs) lib;
  devices = [ fw13 fwdesktop vm ];
  hasLine = file: line: builtins.elem line (lib.splitString "\n" file.text);
  hasPackage = home: name: builtins.any (pkg: (pkg.pname or "") == name) home.home.packages;
  personal = system: system.config.home-manager.users.${system.config.my.identity.username};
  displayCommand = home: builtins.head home.systemd.user.services.display-scale.Service.ExecStart;
  fw13Home = personal fw13;
  fwdesktopHome = personal fwdesktop;
  reduced = fw13.extendModules {
    modules = [
      ({ lib, ... }: {
        my.features.gaming.enable = lib.mkForce false;
        my.features.development.enable = lib.mkForce false;
        my.features.productivity.enable = lib.mkForce false;
        my.features.media.enable = lib.mkForce false;
        my.features.virtualization.enable = lib.mkForce false;
      })
    ];
  };
  reducedHome = personal reduced;
  withoutDevelopment = fwdesktop.extendModules {
    modules = [ ({ lib, ... }: { my.features.development.enable = lib.mkForce false; }) ];
  };
  withoutProductivity = fwdesktop.extendModules {
    modules = [ ({ lib, ... }: { my.features.productivity.enable = lib.mkForce false; }) ];
  };
  withoutEither = withoutDevelopment.extendModules {
    modules = [ ({ lib, ... }: { my.features.productivity.enable = lib.mkForce false; }) ];
  };
  hasLlama = system: builtins.elem system.pkgs.llama-cpp-vulkan system.config.environment.systemPackages;
  trial = fw13.extendModules {
    modules = [
      ../experiments/fw13.nix
      ({ lib, ... }: { my.desktop.font.size = lib.mkForce 14; })
    ];
  };
  trialHome = personal trial;
  ghostty = trial.config.specialisation.ghostty.configuration;
  ghosttyHome = ghostty.home-manager.users.${ghostty.my.identity.username};
in
{
  plasma =
    assert builtins.all (system:
      let
        home = personal system;
        plasma = home.programs.plasma;
        general = plasma.configFile.kdeglobals.General;
        rendering = home.fonts.fontconfig;
        konsole = plasma.configFile.plasmanotifyrc."Applications/org.kde.konsole";
        kwin = plasma.configFile.kwinrc;
        dolphin = plasma.configFile.dolphinrc.General;
        installed = map (pkg: pkg.pname or "") system.config.environment.systemPackages;
      in !system.config.programs.kde-pim.enable
        && lib.intersectLists installed [ "discover" "kmail" "kontact" "merkuro" "ktnef" ] == [ ]
        && lib.hasInfix "plasma-apply-lookandfeel -a org.kde.breezetwilight.desktop"
          plasma.startup.startupScript.apply_themes.text
        && kwin.Desktops.Number.value == 4 && kwin.Desktops.Rows.value == 1
        && kwin."Effect-overview".BorderActivate.value == 9
        && !plasma.configFile.klaunchrc.FeedbackStyle.BusyCursor.value
        && plasma.configFile.kdeglobals.KDE.AnimationDurationFactor.value == 0.75
        && dolphin.HomeUrl.value == home.home.homeDirectory
        && !dolphin.RememberOpenedTabs.value && !dolphin.GlobalViewProps.value
        && dolphin.DynamicView.value
        && rendering.enable && rendering.configFile.rendering.enable
        && general.XftAntialias.value == rendering.antialiasing
        && general.XftHintStyle.value == "hint${rendering.hinting}"
        && general.XftSubPixel.value == rendering.subpixelRendering
        && lib.hasPrefix "${system.config.my.desktop.font.family},9," general.smallestReadableFont.value
        && !konsole.ShowPopups.value && !konsole.ShowBadges.value && !konsole.ShowInHistory.value
    ) devices;
    fw13.pkgs.runCommand "plasma-check" { } "touch $out";

  ssh =
    let
      withoutNetbird = fw13.extendModules {
        modules = [ ({ lib, ... }: { my.network.netbird.enable = lib.mkForce false; }) ];
      };
      renamed = fw13.extendModules {
        modules = [ {
          services.netbird.clients.default.interface = "mesh0";
          services.openssh.ports = [ 2222 ];
        } ];
      };
      netbirdOnly = system:
        let
          inherit (system.config.services) openssh netbird;
          firewall = system.config.networking.firewall;
          allowedOn = port: lib.filterAttrs (_: rule: builtins.elem port rule.allowedTCPPorts)
            firewall.interfaces;
        in openssh.enable && firewall.enable && !openssh.openFirewall
          && firewall.trustedInterfaces == [ "lo" ]
          && builtins.all (port:
            !(builtins.elem port firewall.allowedTCPPorts)
            && builtins.attrNames (allowedOn port) == [ netbird.clients.default.interface ]
          ) openssh.ports;
    in
    assert builtins.all netbirdOnly (devices ++ [ renamed ]);
    assert !withoutNetbird.config.services.openssh.enable;
    fw13.pkgs.runCommand "ssh-check" { } "touch $out";

  fonts =
    assert trialHome.programs.plasma.fonts.general.pointSize == 14;
    assert hasLine trialHome.xdg.configFile."kitty/kitty.conf" "font_size 14";
    assert hasLine ghosttyHome.xdg.configFile."ghostty/config" "font-size = 14";
    assert !(trialHome.xdg.configFile ? "ghostty/config");
    fw13.pkgs.runCommand "font-check" { } "touch $out";

  secrets = import ./secrets.nix {
    inherit (fw13) pkgs;
    command = fw13Home.programs.zsh.shellAliases.with-secrets;
  };

  home-snapshot = import ./home-snapshot.nix { pkgs = fw13.pkgs; };

  # Build the generated scripts so ShellCheck sees each device's JSON rule.
  display-scale = fw13.pkgs.runCommand "check-display-scale" { } ''
    test -x ${displayCommand fw13Home}
    test -x ${displayCommand fwdesktopHome}
    touch "$out"
  '';

  vm =
    let
      guest = vm.config;
      home = personal vm;
    in
    assert guest.services.qemuGuest.enable && guest.services.spice-vdagentd.enable;
    assert builtins.elem "virtio_blk" guest.boot.initrd.availableKernelModules;
    assert guest.disko.devices.disk.main.device == "/dev/vda";
    assert !(guest.systemd.services ? framework-charge-limit);
    assert !(home.systemd.user.services ? display-scale);
    assert !guest.programs.steam.enable && !guest.virtualisation.libvirtd.enable;
    assert guest.virtualisation.podman.enable && home.programs.vscodium.enable;
    assert home.programs.plasma.enable && hasPackage home "kitty";
    vm.pkgs.runCommand "vm-check" { } "touch $out";

  storage =
    assert builtins.all (machine:
      let
        guard = machine.config.systemd.services.home-subvolumes;
        snapper = machine.config.services.snapper;
      in guard.serviceConfig.User == machine.config.my.identity.username
        && builtins.elem "snapper-timeline.service" guard.requiredBy
        && builtins.elem "snapper-timeline.service" guard.before
        && builtins.attrNames snapper.configs == [ "home" ]
        && !snapper.snapshotRootOnBoot
        && snapper.configs.home.SUBVOLUME == "/home"
        && machine.config.boot.initrd.luks.devices ? cryptroot
        && machine.config.fileSystems."/home/.snapshots".fsType == "btrfs"
        && machine.config.fileSystems."/nix".fsType == "btrfs"
    ) devices;
    fw13.pkgs.runCommand "storage-check" { } "touch $out";

  preferences =
    assert builtins.all (system:
      let
        identity = system.config.my.identity;
        home = personal system;
      in home.home.username == identity.username
        && system.config.users.users.${identity.username}.description == identity.name
        && home.programs.git.settings.user.name == identity.name
        && home.programs.git.settings.user.email == identity.email
    ) devices;
    assert fw13.config.programs.nh.enable && fwdesktop.config.programs.nh.enable;
    assert hasPackage fw13Home "kitty";
    assert fw13Home.xdg.configFile ? "kitty/kitty.conf";
    assert hasPackage ghosttyHome "ghostty";
    assert !(hasPackage ghosttyHome "kitty");
    assert !(ghosttyHome.xdg.configFile ? "kitty/kitty.conf");
    assert fw13Home.programs.zsh.oh-my-zsh.enable;
    assert !(fw13Home.home.file ? ".oh-my-zsh");
    assert trial.config.networking.hostName == fw13.config.networking.hostName;
    assert ghostty.networking.hostName == fw13.config.networking.hostName;
    assert fw13Home.programs.plasma.fonts.general.pointSize == fw13.config.my.desktop.font.size;
    assert fwdesktopHome.programs.plasma.fonts.general.pointSize == fwdesktop.config.my.desktop.font.size;
    assert displayCommand fw13Home != displayCommand fwdesktopHome;
    assert fw13.config.services.fprintd.enable == fw13.config.my.device.fingerprint.enable;
    # The essentials stay available with every optional workflow disabled.
    assert reducedHome.programs.zsh.enable && reducedHome.programs.git.enable;
    assert reducedHome.home.file ? ".ssh/config";
    assert hasPackage reducedHome "ripgrep";
    assert reducedHome.programs.helix.enable;
    assert reducedHome.home.sessionVariables.EDITOR == "hx";
    assert reducedHome.home.sessionVariables.VISUAL == "hx";
    assert reducedHome.programs.helix.settings == fw13Home.programs.helix.settings;
    assert fw13Home.programs.herdr.settings.terminal.default_shell == fw13.config.my.core.shell;

    assert fw13Home.programs.herdr.enable && !reducedHome.programs.herdr.enable;
    assert !(personal withoutDevelopment).programs.herdr.enable;
    assert (personal withoutProductivity).programs.herdr.enable;
    assert builtins.all (system: system.config.services.ollama.enable && hasLlama system)
      [ fwdesktop withoutDevelopment withoutProductivity ];
    assert builtins.all (system: !system.config.services.ollama.enable && !hasLlama system)
      [ fw13 vm withoutEither ];
    assert !fwdesktop.config.services.ollama.openFirewall;
    assert fwdesktop.config.services.ollama.host == "127.0.0.1";
    assert fw13.config.programs.steam.enable && hasPackage fw13Home "mangohud";
    assert !reduced.config.programs.steam.enable && !(hasPackage reducedHome "mangohud");
    assert fw13.config.virtualisation.podman.enable && fw13Home.programs.vscodium.enable;
    assert !reduced.config.virtualisation.podman.enable && !reducedHome.programs.vscodium.enable;
    assert fw13.config.virtualisation.libvirtd.enable;
    assert !reduced.config.virtualisation.libvirtd.enable;
    assert !(builtins.elem "libvirtd" reduced.config.users.users.${reduced.config.my.identity.username}.extraGroups);
    assert fw13.config.specialisation == { };
    assert trial.config.my.desktop.terminal == "kitty";
    assert ghostty.my.desktop.terminal == "ghostty";
    assert fw13Home.systemd.user.services ? display-scale;
    assert ghosttyHome.programs.plasma.configFile.kdeglobals.General.TerminalApplication.value == "ghostty";
    fw13.pkgs.runCommand "environment-check" { } "touch $out";
}
