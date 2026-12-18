systems:

let
  inherit (systems) fw13 fwdesktop vm;
  inherit (fw13.pkgs) lib;
  devices = [ fw13 fwdesktop vm ];
  gnomeGuest = systems.vm-gnome;
  gnomeDevices = [
    systems.fw13-gnome
    (fwdesktop.extendModules {
      modules = [ { disabledModules = [ ../environments/plasma.nix ]; } ../environments/gnome.nix ];
    })
    gnomeGuest
  ];
  hasLine = file: line: builtins.elem line (lib.splitString "\n" file.text);
  hasPackage = home: name: builtins.any (pkg: (pkg.pname or "") == name) home.home.packages;
  personal = system: system.config.home-manager.users.${system.config.my.identity.username};
  displayCommand = home: builtins.head home.systemd.user.services.display-scale.Service.ExecStart;
  fw13Home = personal fw13;
  fw13WithoutChargeControl = fw13.extendModules {
    modules = [ { my.device.capabilities.chargeControl = lib.mkForce false; } ];
  };
  fwdesktopHome = personal fwdesktop;
  withoutDevelopment = fwdesktop.extendModules {
    modules = [ { disabledModules = [ ../modules/development.nix ]; } ];
  };
  withoutProductivity = fwdesktop.extendModules {
    modules = [ { disabledModules = [ ../modules/productivity.nix ]; } ];
  };
  withoutMedia = fwdesktop.extendModules {
    modules = [ { disabledModules = [ ../modules/media.nix ]; } ];
  };
  hasLlama = system: builtins.elem system.pkgs.llama-cpp-vulkan system.config.environment.systemPackages;
  trial = systems.fw13-boot-menu.extendModules {
    modules = [
      ({ lib, ... }: {
        my.touchpad.tapToClick = lib.mkForce true;
        my.touchpad.naturalScroll = lib.mkForce false;
        my.power.suspendOnAC = lib.mkForce true;
        my.power.battery = lib.mkForce "balanced";
        my.power.chargeLimit = lib.mkForce 90;
      })
    ];
  };
  trialHome = personal trial;
  ghostty = trial.config.specialisation.ghostty.configuration;
  gnomeBoot = trial.config.specialisation.gnome.configuration;
  ghosttyHome = ghostty.home-manager.users.${ghostty.my.identity.username};
in
{
  touchpad =
    let
      check = system: id:
        let
          withPad = id != null;
          inherit (system.config.my.device.capabilities) battery backlight;
          configured = environment: personal (system.extendModules {
            modules = [
              { my.device.touchpadId = lib.mkForce id; }
              { disabledModules = [ ../environments/plasma.nix ]; }
              environment
            ];
          });
          plasma = personal (system.extendModules {
            modules = [ { my.device.touchpadId = lib.mkForce id; } ];
          });
          files = plasma.programs.plasma.configFile;
          gnome = (configured ../environments/gnome.nix).dconf.settings;
          hypr = configured ../environments/hyprland.nix;
          lua = hypr.xdg.configFile."hypr/hyprland.lua".text;
          cosmic = (configured ../environments/cosmic.nix).xdg.configFile;
          path = "cosmic/com.system76.CosmicComp/v1/input_touchpad";
        in
        assert (files.kcminputrc."Libinput/test-pad".NaturalScroll.value or false) == withPad;
        assert !(files ? kcminputrc."Libinput/${fw13.config.my.device.touchpadId}");
        assert (gnome ? "org/gnome/desktop/peripherals/touchpad") == withPad;
        assert (gnome."org/gnome/desktop/peripherals/touchpad".natural-scroll or false) == withPad;
        assert lib.hasInfix "natural_scroll = true" lua == withPad;
        assert lib.hasInfix "hl.gesture" lua == withPad;
        assert (cosmic ? ${path}) == withPad;
        assert !withPad || lib.hasInfix "natural_scroll: Some(true)" cosmic.${path}.text;
        assert (gnome ? "org/gnome/settings-daemon/plugins/power") == battery;
        assert hasPackage hypr "brightnessctl" == backlight;
        assert lib.hasInfix "XF86MonBrightnessUp" lua == backlight;
        assert builtins.elem "battery" hypr.programs.waybar.settings.mainBar.modules-right == battery;
        true;
      noBacklight = fw13.extendModules {
        modules = [ { my.device.capabilities.backlight = lib.mkForce false; } ];
      };
    in
    assert check fwdesktop "test-pad";
    assert check noBacklight null;
    fw13.pkgs.runCommand "touchpad-check" { } "touch $out";

  desktop-entries =
    let
      entries = trial.config.specialisation;
      cosmic = entries.cosmic.configuration;
      hypr = entries.hyprland.configuration;
      home = c: c.home-manager.users.${c.my.identity.username};
      lua = (home hypr).xdg.configFile."hypr/hyprland.lua";
      matches = tag: system: entry:
        let c = system.config;
        in c.networking.hostName == fw13.config.networking.hostName
          && entry.networking.hostName == c.networking.hostName
          && c.system.nixos.tags == [ tag ]
          && entry.system.nixos.tags == [ tag ]
          && c.services.displayManager.sessionData.sessionNames == entry.services.displayManager.sessionData.sessionNames
          && builtins.length c.services.displayManager.sessionData.sessionNames == 1
          && c.my.terminal.command == entry.my.terminal.command
          && c.environment.sessionVariables.TERMINAL == c.my.terminal.command
          && entry.environment.sessionVariables.TERMINAL == c.my.terminal.command
          && c.my.terminal.desktopFile == entry.my.terminal.desktopFile;
      shared = c:
        c.fileSystems."/home".options == trial.config.fileSystems."/home".options
        && c.my.graphical.browser == trial.config.my.graphical.browser
        && c.my.terminal.command == trial.config.my.terminal.command
        && c.my.effective.chargeLimit == trial.config.my.effective.chargeLimit
        && !c.services.desktopManager.plasma6.enable
        && !((home c).programs.plasma.enable or false)
        && !((home c).systemd.user.services ? display-scale);
    in
    assert matches "gnome" systems.fw13-gnome gnomeBoot;
    assert matches "cosmic" systems.fw13-cosmic cosmic;
    assert matches "hyprland" systems.fw13-hyprland hypr;
    assert matches "plasma-ghostty" systems.fw13-ghostty ghostty;
    assert builtins.all shared [ gnomeBoot cosmic hypr ];
    assert lib.hasInfix "natural_scroll: Some(false)" (home cosmic).xdg.configFile."cosmic/com.system76.CosmicComp/v1/input_touchpad".text;
    assert cosmic.services.desktopManager.cosmic.enable && cosmic.services.displayManager.cosmic-greeter.enable;
    assert !cosmic.services.displayManager.sddm.enable && !cosmic.services.displayManager.gdm.enable;
    assert hypr.programs.hyprland.enable && hypr.services.displayManager.sddm.enable;
    assert !hypr.services.displayManager.gdm.enable && !hypr.services.displayManager.cosmic-greeter.enable;
    assert hypr.services.displayManager.defaultSession == "hyprland";
    assert (home hypr).programs.waybar.enable && (home hypr).services.hyprpolkitagent.enable;
    assert lib.hasInfix ''local browser = "${hypr.my.graphical.browser}"'' lua.text;
    assert lib.hasInfix ''local terminal = "${hypr.my.terminal.command}"'' lua.text;
    assert lib.hasInfix "XF86MonBrightnessUp" lua.text;
    assert lib.hasInfix "natural_scroll = false" lua.text && lib.hasInfix "tap_to_click = true" lua.text;
    assert builtins.all (c: !(home c).programs.waybar.enable) [ trial.config gnomeBoot cosmic ];
    fw13.pkgs.runCommand "desktop-entries-check" { } ''
      export HOME="$TMPDIR" XDG_RUNTIME_DIR="$TMPDIR"
      cp ${lua.source} hyprland.lua
      ${hypr.programs.hyprland.package}/bin/Hyprland --verify-config -c "$PWD/hyprland.lua"
      touch "$out"
    '';

  laptop =
    let
      plasma = system: (personal system).programs.plasma.configFile;
      touchpad = system: (plasma system).kcminputrc."Libinput/${system.config.my.device.touchpadId}";
      power = system: (plasma system).powerdevilrc;
      charge = system: system.config.systemd.services.framework-charge-limit.serviceConfig.ExecStart;
      request = { my.power.chargeLimit = { value = 80; allowOmission = true; }; };
      limited = fw13.extendModules { modules = [ request ]; };
      unsupported = fw13WithoutChargeControl.extendModules { modules = [ request ]; };
      exact = fw13WithoutChargeControl.extendModules {
        modules = [ { my.power.chargeLimit = lib.mkForce 80; } ];
      };
      rule = fw13.extendModules {
        modules = [ ({ config, ... }: {
          my.power.chargeLimit = lib.mkForce {
            value = if config.my.device.capabilities.battery then 85 else 95;
          };
        }) ];
      };
      chargeWarning = system: builtins.any (lib.hasInfix "charge control") system.config.warnings;
    in
    assert fw13.config.my.device.capabilities.battery;
    assert !fwdesktop.config.my.device.capabilities.battery && !vm.config.my.device.capabilities.battery;
    assert (touchpad fw13).ClickMethod.value == 2;
    assert (touchpad fw13).NaturalScroll.value == fw13.config.my.touchpad.naturalScroll;
    assert !(touchpad trial).NaturalScroll.value;
    assert !(touchpad fw13).TapToClick.value && (touchpad trial).TapToClick.value;
    assert (power fw13)."AC/Performance".PowerProfile.value == "balanced";
    assert (power fw13)."AC/SuspendAndShutdown".AutoSuspendAction.value == 0;
    assert (power fw13)."Battery/Performance".PowerProfile.value == "power-saver";
    assert (power trial)."Battery/Performance".PowerProfile.value == "balanced";
    assert (power trial)."AC/SuspendAndShutdown".AutoSuspendAction.value == 1;
    assert fw13.config.my.power.chargeLimit == null;
    assert fw13.config.my.effective.chargeLimit == null;
    assert !(fw13.config.systemd.services ? framework-charge-limit);
    assert lib.hasSuffix "--charge-limit 80" (charge limited);
    assert lib.hasSuffix "--charge-limit 90" (charge trial);
    assert lib.hasSuffix "--charge-limit 85" (charge rule);
    assert unsupported.config.my.effective.chargeLimit == null;
    assert unsupported.config.my.power.chargeLimit.value == 80;
    assert !(unsupported.config.systemd.services ? framework-charge-limit);
    assert chargeWarning unsupported && !(chargeWarning limited);
    assert unsupported.config.system.build.toplevel.type == "derivation";
    assert power unsupported == power fw13 && touchpad unsupported == touchpad fw13;
    assert unsupported.config.services.power-profiles-daemon.enable && unsupported.config.services.upower.enable;
    assert !(chargeWarning fw13) && !(chargeWarning fw13WithoutChargeControl);
    assert builtins.any (a: !a.assertion && lib.hasInfix "charge control" a.message) exact.config.assertions;
    assert !(builtins.tryEval exact.config.system.build.toplevel.type).success;
    assert builtins.all (system:
      !(chargeWarning system)
      && ((power system)."AC/Performance".PowerProfile.value or null) == null
      && ((power system)."Battery/Performance".PowerProfile.value or null) == null
      && ((power system)."AC/SuspendAndShutdown".AutoSuspendAction.value or null) == null
      && !((plasma system) ? kcminputrc."Libinput/${fw13.config.my.device.touchpadId}")
      && !(system.config.systemd.services ? framework-charge-limit)
    ) [ fwdesktop vm ];
    fw13.pkgs.runCommand "laptop-check" { } "touch $out";

  boot =
    assert builtins.all (system:
      let
        inherit (system.config) boot services;
        lts = system.config.specialisation.lts.configuration;
      in boot.kernelPackages.kernel.version == system.pkgs.linuxPackages_latest.kernel.version
        && system.config.system.nixos.tags == [ "plasma" ]
        && lts.system.nixos.tags == [ "plasma" ]
        && boot.plymouth.enable && boot.plymouth.theme == "bgrt"
        && builtins.elem "splash" boot.kernelParams
        && builtins.elem "sysinit.target" boot.initrd.systemd.services.plymouth-start.wantedBy
        && services.scx-loader.enable
        && services.scx-loader.config.default_sched == "scx_lavd"
        && lts.boot.kernelPackages.kernel.version == system.pkgs.linuxPackages.kernel.version
        && !lts.boot.plymouth.enable && !(builtins.elem "splash" lts.boot.kernelParams)
        && !lts.services.scx-loader.enable
        && !(lts.systemd.services ? scx_loader)
    ) devices;
    fw13.pkgs.runCommand "boot-check" { } "touch $out";

  gnome =
    let
      check = original: system:
        let
          c = system.config;
          home = personal system;
          settings = home.dconf.settings;
          shell = settings."org/gnome/shell";
          enabled = map (id: id.value) shell.enabled-extensions.value;
          extensions = with system.pkgs.gnomeExtensions; [
            clipboard-indicator appindicator blur-my-shell
          ];
          inherit (c.my.device) touchpadId capabilities;
        in c.services.desktopManager.gnome.enable && c.services.displayManager.gdm.enable
          && !c.services.desktopManager.plasma6.enable && !c.services.displayManager.sddm.enable
          && !(home.programs.plasma.enable or false) && !(home.systemd.user.services ? display-scale)
          && c.environment.sessionVariables.GNOME_SHELL_SLOWDOWN_FACTOR == "0.85"
          && settings."org/gnome/desktop/interface".cursor-theme == "Adwaita"
          && settings."org/gnome/desktop/interface".icon-theme == "Adwaita"
          && builtins.elem system.pkgs.adwaita-icon-theme c.environment.systemPackages
          && settings."org/gnome/mutter".dynamic-workspaces
          && settings."org/gnome/shell/extensions/clipboard-indicator".cache-only-favorites
          && !shell.disable-user-extensions
          && builtins.all (ext: builtins.elem ext home.home.packages
            && builtins.elem ext.extensionUuid enabled) extensions
          && (settings ? "org/gnome/desktop/peripherals/touchpad") == (touchpadId != null)
          && (settings ? "org/gnome/settings-daemon/plugins/power") == capabilities.battery
          && c.virtualisation.podman.enable && home.programs.vscodium.enable
          && c.programs.steam.enable == original.config.programs.steam.enable
          && c.virtualisation.libvirtd.enable == original.config.virtualisation.libvirtd.enable
          && c.services.ollama.enable == c.my.localInference.enable
          && hasPackage home "kitty" && hasPackage home "dotwork";
      unsupported = systems.fw13-gnome.extendModules {
        modules = [ { my.device.capabilities.chargeControl = lib.mkForce false; } ];
      };
      laptopSettings = (personal (builtins.head gnomeDevices)).dconf.settings;
      trialSettings = gnomeBoot.home-manager.users.${gnomeBoot.my.identity.username}.dconf.settings;
      touchpad = laptopSettings."org/gnome/desktop/peripherals/touchpad";
    in
    assert unsupported.config.my.effective.chargeLimit == null;
    assert !(unsupported.config.systemd.services ? framework-charge-limit);
    assert check fw13WithoutChargeControl unsupported;
    assert builtins.all lib.id (lib.zipListsWith check devices gnomeDevices);
    assert gnomeBoot.my.effective.chargeLimit == trial.config.my.effective.chargeLimit;
    assert lib.hasSuffix "--charge-limit ${toString gnomeBoot.my.effective.chargeLimit}"
      gnomeBoot.systemd.services.framework-charge-limit.serviceConfig.ExecStart;
    assert touchpad.natural-scroll == fw13.config.my.touchpad.naturalScroll;
    assert !trialSettings."org/gnome/desktop/peripherals/touchpad".natural-scroll;
    assert !touchpad.tap-to-click && touchpad.click-method == "fingers";
    assert laptopSettings."org/gnome/settings-daemon/plugins/power".sleep-inactive-ac-type == "nothing";
    assert trialSettings."org/gnome/desktop/peripherals/touchpad".tap-to-click;
    assert trialSettings."org/gnome/settings-daemon/plugins/power".sleep-inactive-ac-type == "suspend";
    assert gnomeGuest.config.services.qemuGuest.enable && gnomeGuest.config.services.spice-vdagentd.enable;
    assert builtins.all (system:
      system.config.services.displayManager.sddm.enable && !system.config.services.displayManager.gdm.enable
      && !system.config.services.desktopManager.gnome.enable
      && !(system.config.environment.sessionVariables ? GNOME_SHELL_SLOWDOWN_FACTOR)
      && !((personal system).dconf.settings ? "org/gnome/shell")
      && !((personal system).dconf.settings ? "org/gnome/desktop/interface")
    ) devices;
    vm.pkgs.runCommand "gnome-check" { } ''
      icons=${vm.pkgs.adwaita-icon-theme}/share/icons/Adwaita
      test -s "$icons/cursors/left_ptr"
      test -s "$icons/scalable/places/folder.svg"
      touch "$out"
    '';

  browser-defaults =
    let
      defaultBrowser = (personal vm).programs.plasma.configFile.kdeglobals.General.BrowserApplication.value;
      alternate = if vm.config.my.graphical.browser == "firefox" then "vivaldi" else "firefox";
      alternateDesktop = if alternate == "firefox" then "firefox.desktop" else "vivaldi-stable.desktop";
      otherBrowser = gnomeGuest.extendModules {
        modules = [ { my.graphical.browser = lib.mkForce alternate; } ];
      };
    in
    assert vm.config.environment.sessionVariables.BROWSER == vm.config.my.graphical.browser;
    assert otherBrowser.config.environment.sessionVariables.BROWSER == alternate;
    assert !(fw13Home.xdg.configFile ? "mimeapps.list");
    fw13.pkgs.runCommand "browser-defaults-check" { } ''
      export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/home/.config"
      mkdir -p "$XDG_CONFIG_HOME"
      file="$XDG_CONFIG_HOME/mimeapps.list"
      printf '%s\n' '[Default Applications]' 'text/html=old.desktop' \
        'x-scheme-handler/example=example.desktop' > "$file"
      run() { "$@"; }
      for pass in 1 2; do
        ${fw13Home.home.activation.browserDefaults.data}
        grep -Fx 'x-scheme-handler/example=example.desktop' "$file"
        for key in text/html x-scheme-handler/http x-scheme-handler/https; do
          grep -Fx "$key=${fw13Home.programs.plasma.configFile.kdeglobals.General.BrowserApplication.value}" "$file"
        done
      done
      export XDG_CURRENT_DESKTOP=GNOME LC_ALL=C
      export PATH="${vm.pkgs.vivaldi}/bin:${vm.config.programs.firefox.package}/bin:$PATH"
      export XDG_DATA_DIRS="${vm.pkgs.vivaldi}/share:${vm.config.programs.firefox.package}/share"
      check_browser() {
        for key in text/html x-scheme-handler/http x-scheme-handler/https; do
          actual=$(${fw13.pkgs.glib.bin}/bin/gio mime "$key")
          [[ "''${actual%%$'\n'*}" == *": $1" ]] || { echo "$actual"; exit 1; }
        done
        grep -Fx 'x-scheme-handler/example=example.desktop' "$file"
      }
      ${(personal gnomeGuest).home.activation.browserDefaults.data}
      check_browser ${defaultBrowser}
      ${(personal otherBrowser).home.activation.browserDefaults.data}
      check_browser ${alternateDesktop}
      ${(personal vm).home.activation.browserDefaults.data}
      check_browser ${defaultBrowser}
      touch "$out"
    '';

  plasma =
    assert builtins.all (system:
      let
        home = personal system;
        plasma = home.programs.plasma;
        general = plasma.configFile.kdeglobals.General;
        animation = plasma.configFile.kdeglobals.KDE.AnimationDurationFactor;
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
        && !animation.persistent && builtins.isFloat animation.value && animation.value >= 0
        && animation.value == fw13Home.programs.plasma.configFile.kdeglobals.KDE.AnimationDurationFactor.value
        && dolphin.HomeUrl.value == home.home.homeDirectory
        && !dolphin.RememberOpenedTabs.value && !dolphin.GlobalViewProps.value
        && dolphin.DynamicView.value
        && rendering.enable && rendering.configFile.rendering.enable
        && general.XftAntialias.value == rendering.antialiasing
        && general.XftHintStyle.value == "hint${rendering.hinting}"
        && general.XftSubPixel.value == rendering.subpixelRendering
        && lib.hasPrefix "Noto Sans,9," general.smallestReadableFont.value
        && !konsole.ShowPopups.value && !konsole.ShowBadges.value && !konsole.ShowInHistory.value
    ) devices;
    fw13.pkgs.runCommand "plasma-check" { } "touch $out";

  plasma-environments =
    let
      group = "Libinput/${fw13.config.my.device.touchpadId}";
      observe = system:
        let
          home = personal system;
          files = home.programs.plasma.configFile;
          desktops = files.kwinrc.Desktops;
          dolphin = files.dolphinrc.General;
        in {
          number = desktops.Number.value;
          rows = desktops.Rows.value;
          tabs = dolphin.RememberOpenedTabs.value;
          dynamic = dolphin.DynamicView.value;
          display = displayCommand home;
          scrolling = files.kcminputrc."${group}".NaturalScroll.value or null;
          battery = files.powerdevilrc."Battery/Performance".PowerProfile.value or null;
        };
      grid = number: { config, ... }: {
        home-manager.users.${config.my.identity.username}.programs.plasma = {
          kwin.virtualDesktops = {
            number = lib.mkForce number;
            rows = lib.mkForce 3;
          };
          # Independently chosen, even though it matches the initial shared value.
          configFile.dolphinrc.General.DynamicView = lib.mkForce true;
        };
      };
      check = device:
        let
          original = observe device;
          inherit (device.config.my.device) touchpadId capabilities;
          inherit (device.config.my) power touchpad;
          withGrid = base: number: observe (base.extendModules { modules = [ (grid number) ]; });
          changed = device.extendModules {
            modules = [ ({ config, ... }: {
              my.touchpad.naturalScroll = lib.mkForce (!touchpad.naturalScroll);
              home-manager.users.${config.my.identity.username}.programs.plasma.configFile.dolphinrc.General = {
                RememberOpenedTabs = lib.mkForce (!original.tabs);
                # Simulate editing the shared setting while leaving local mkForce choices in effect.
                DynamicView = lib.mkOverride 90 (!original.dynamic);
              };
            }) ];
          };
          expected = original // {
            tabs = !original.tabs;
            dynamic = !original.dynamic;
            scrolling = if touchpadId != null then !touchpad.naturalScroll else null;
          };
        in
        assert original.number == 4 && original.rows == 1;
        assert original.scrolling == (if touchpadId != null then touchpad.naturalScroll else null);
        assert original.battery == (if capabilities.battery then power.battery else null);
        assert withGrid device 9 == original // { number = 9; rows = 3; };
        assert withGrid device 12 == original // { number = 12; rows = 3; };
        assert observe changed == expected;
        assert withGrid changed 9 == expected // { number = 9; rows = 3; dynamic = original.dynamic; };
        true;
    in
    assert builtins.all check [ fw13 fwdesktop ];
    fw13.pkgs.runCommand "plasma-environments-check" { } "touch $out";

  ssh =
    let
      withoutNetbird = fw13.extendModules {
        modules = [ { services.netbird.enable = lib.mkForce false; } ];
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
    assert builtins.all (system: !((personal system).home.file ? ".ssh/config")) devices;
    assert !withoutNetbird.config.services.openssh.enable;
    fw13.pkgs.runCommand "ssh-check" { } "touch $out";

  fonts =
    let
      rule = { config, rehearsal, ... }: {
        my.terminal.font.size = lib.mkForce (
          if rehearsal || config.my.display.scale == null then 12 else 13
        );
      };
      sizeWith = modules: (fw13.extendModules { inherit modules; }).config.my.terminal.font.size;
      noScale = { my.display.scale = lib.mkForce null; };
      rejected = module: !(builtins.tryEval (sizeWith [ module ])).success;
      adapted = fw13.extendModules { modules = [ rule ]; };
      adaptedHome = personal adapted;
      adaptedGhostty = personal (systems.fw13-ghostty.extendModules { modules = [ rule ]; });
      largerFont = personal (fw13.extendModules {
        modules = [ ({ config, ... }: {
          home-manager.users.${config.my.identity.username}.programs.plasma.fonts.general.pointSize = lib.mkForce 14;
        }) ];
      });
      kittySize = home: size: hasLine home.xdg.configFile."kitty/kitty.conf" "font_size ${toString size}";
      ghosttySize = home: size: hasLine home.xdg.configFile."ghostty/config" "font-size = ${toString size}";
    in
    assert largerFont.programs.plasma.fonts.general.pointSize == 14;
    assert kittySize trialHome fw13.config.my.terminal.font.size;
    assert ghosttySize ghosttyHome fw13.config.my.terminal.font.size;
    assert kittySize adaptedHome 13 && ghosttySize adaptedGhostty 13;
    assert kittySize (personal (vm.extendModules { modules = [ rule ]; })) 12;
    assert sizeWith [ noScale ] == fw13.config.my.terminal.font.size;
    assert sizeWith [ rule noScale ] == 12;
    assert (adapted.extendModules { specialArgs.rehearsal = true; }).config.my.terminal.font.size == 12;
    assert sizeWith [ { my.terminal.font.size = lib.mkForce 12; } ] == 12;
    assert rejected { my.terminal.font.size = lib.mkForce 0; };
    assert rejected ({ rehearsal, ... }: {
      my.terminal.font.size = lib.mkForce (if rehearsal then 11 else 0);
    });
    assert rejected ({ config, ... }: {
      my.terminal.font.size = lib.mkForce (if config.my.display.scale == null then 11 else "large");
    });
    assert adaptedHome.programs.plasma.fonts.general.pointSize == fw13Home.programs.plasma.fonts.general.pointSize;
    assert builtins.all (system: kittySize (personal system) system.config.my.terminal.font.size) devices;
    assert !(trialHome.xdg.configFile ? "ghostty/config");
    fw13.pkgs.runCommand "font-check" { } "touch $out";

  secrets = import ./secrets.nix {
    inherit (fw13) pkgs;
    command = fw13Home.programs.zsh.shellAliases.with-secrets;
  };

  install = import ./install.nix vm;
  home-snapshot = import ./home-snapshot.nix { pkgs = fw13.pkgs; };

  # Build the generated scripts so ShellCheck sees each device's JSON rule.
  display-scale = fw13.pkgs.runCommand "check-display-scale" { } ''
    test -x ${displayCommand fw13Home}
    test -x ${displayCommand fwdesktopHome}
    touch "$out"
  '';

  workflows =
    let
      withoutGaming = fw13.extendModules {
        modules = [ { disabledModules = [ ../modules/gaming.nix ]; } ];
      };
      otherGuest = vm.extendModules {
        specialArgs.rehearsal = false;
      };
      gamingOnly = vm.extendModules {
        modules = [ ../modules/gaming.nix ];
      };
      checkWorkflows = system: gaming: hosting:
        let
          c = system.config;
          home = personal system;
          groups = c.users.users.${c.my.identity.username}.extraGroups;
        in c.programs.steam.enable == gaming
          && c.programs.gamemode.enable == gaming
          && hasPackage home "mangohud" == gaming
          && c.virtualisation.libvirtd.enable == hosting
          && c.programs.virt-manager.enable == hosting
          && builtins.elem "libvirtd" groups == hosting;
    in
    assert checkWorkflows withoutGaming false true;
    assert checkWorkflows vm false false;
    assert checkWorkflows gamingOnly true false;
    assert builtins.all (system: checkWorkflows system true true) [ fw13 fwdesktop otherGuest ];
    assert builtins.all (system:
      let home = personal system;
      in system.config.virtualisation.podman.enable && home.programs.vscodium.enable
        && home.programs.herdr.enable
        && home.programs.herdr.settings.terminal.default_shell == system.config.my.core.shell
        && home.home.file ? ".local/bin/wait-for-repo"
        && hasPackage home "dotwork"
    ) devices;
    assert builtins.all (system:
      let home = personal system;
      in home.programs.zsh.enable && home.programs.git.enable && hasPackage home "ripgrep"
        && home.programs.helix.enable && home.programs.helix.settings == fw13Home.programs.helix.settings
        && home.home.sessionVariables.EDITOR == "hx" && home.home.sessionVariables.VISUAL == "hx"
    ) (devices ++ [ withoutDevelopment ]);
    assert !withoutDevelopment.config.virtualisation.podman.enable;
    assert !(personal withoutDevelopment).programs.vscodium.enable;
    assert !(personal withoutDevelopment).programs.herdr.enable;
    assert (personal withoutProductivity).programs.herdr.enable;
    assert hasPackage (personal withoutProductivity) "dotwork";
    assert !(hasPackage (personal withoutMedia) "dotwork");
    assert builtins.all (system: system.config.services.ollama.enable && hasLlama system)
      [ fwdesktop withoutDevelopment withoutProductivity ];
    fw13.pkgs.runCommand "workflow-check" { } "touch $out";

  local-inference =
    let
      optIn = system: system.extendModules {
        modules = [ ({ config, ... }: {
          my.localInference.enable = lib.mkForce (
            builtins.elem config.my.device.id [ "fwdesktop" "fw13" ]
          );
        }) ];
      };
      unsupported = fwdesktop.extendModules {
        modules = [ { my.device.capabilities.vulkanInference = lib.mkForce false; } ];
      };
      enabled = system:
        let ollama = system.config.services.ollama;
        in system.config.my.localInference.enable
          && ollama.enable && ollama.package == system.pkgs.ollama-vulkan
          && ollama.host == "127.0.0.1" && !ollama.openFirewall && hasLlama system;
      disabled = system:
        !system.config.my.localInference.enable
        && !system.config.services.ollama.enable && !hasLlama system;
    in
    assert fw13.config.my.device.capabilities.vulkanInference;
    assert fwdesktop.config.my.device.capabilities.vulkanInference;
    assert builtins.all disabled [ fw13 vm (optIn vm) ];
    assert builtins.all enabled [ fwdesktop (optIn fwdesktop) (optIn fw13) ];
    assert unsupported.config.my.localInference.enable;
    assert builtins.any (a: !a.assertion && lib.hasInfix "my.device.capabilities.vulkanInference" a.message)
      unsupported.config.assertions;
    assert !(builtins.tryEval unsupported.config.system.build.toplevel.type).success;
    fw13.pkgs.runCommand "local-inference-check" { } "touch $out";

  vm =
    let
      guest = vm.config;
      home = personal vm;
    in
    assert builtins.all (system:
      let
        installed = system.config;
        preview = installed.virtualisation.vmVariant;
      in !installed.services.displayManager.autoLogin.enable
        && installed.disko.devices.disk.main.content.partitions.root.content.askPassword
        && installed.boot.initrd.luks.devices.cryptroot.keyFile == null
        && preview.services.displayManager.autoLogin.enable
        && preview.services.displayManager.autoLogin.user == installed.my.identity.username
        && preview.fileSystems."/".fsType == "tmpfs"
        && preview.boot.initrd.luks.devices == { }
        && !(preview.systemd.services ? home-subvolumes)
        && preview.virtualisation.cores == 4 && preview.virtualisation.memorySize == 4096
    ) [ vm gnomeGuest ];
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
    assert fw13.config.disko.devices.disk.main.device == "/dev/nvme0n1";
    assert fwdesktop.config.disko.devices.disk.main.device == "/dev/disk/by-id/INSTALL-TARGET";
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
        && machine.config.programs.rewind.enable
        && builtins.elem machine.config.programs.rewind.package machine.config.services.dbus.packages
        && builtins.elem machine.config.programs.rewind.package machine.config.systemd.packages
        && machine.config.boot.initrd.luks.devices ? cryptroot
        && machine.config.fileSystems."/home/.snapshots".fsType == "btrfs"
        && machine.config.fileSystems."/nix".fsType == "btrfs"
    ) devices;
    fw13.pkgs.runCommand "storage-check" { } "touch $out";

  preferences =
    assert builtins.all (system:
      let flathub = system.config.systemd.services.flathub;
      in !(builtins.elem "network-online.target" flathub.after)
        && flathub.serviceConfig.Restart == "on-failure"
    ) devices;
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
    assert fw13.config.programs.nix-index.enable;
    assert fw13.config.programs.nix-index.enableZshIntegration;
    assert !(fw13Home.home.file ? ".oh-my-zsh");
    assert map (system: system.config.networking.hostName) devices == [ "fw13" "fwdesktop" "vm" ];
    assert trial.config.networking.hostName == fw13.config.networking.hostName;
    assert ghostty.networking.hostName == fw13.config.networking.hostName;
    assert fw13Home.programs.plasma.fonts.general.pointSize == 11;
    assert fwdesktopHome.programs.plasma.fonts.general.pointSize == 11;
    assert displayCommand fw13Home != displayCommand fwdesktopHome;
    assert fw13.config.services.fprintd.enable;
    assert builtins.all (system: system.config.hardware.bluetooth.enable) devices;
    assert fw13.config.my.display.scale == 1.7 && fwdesktop.config.my.display.scale == 2.0;
    assert vm.config.my.display.scale == null;
    assert ghostty.my.display.scale == fw13.config.my.display.scale;
    assert !(fw13.config.specialisation ? ghostty);
    assert !(fw13.config.specialisation ? gnome);
    assert trial.config.services.desktopManager.plasma6.enable;
    assert ghostty.services.desktopManager.plasma6.enable;
    assert gnomeBoot.services.desktopManager.gnome.enable && gnomeBoot.services.displayManager.gdm.enable;
    assert !gnomeBoot.services.displayManager.sddm.enable && !gnomeBoot.services.desktopManager.plasma6.enable;
    assert gnomeBoot.my.terminal.command == trial.config.my.terminal.command;
    assert gnomeBoot.my.graphical.browser == trial.config.my.graphical.browser;
    assert trial.config.specialisation ? lts;
    assert trial.config.my.terminal.command == "kitty";
    assert ghostty.my.terminal.command == "ghostty";
    assert fw13Home.systemd.user.services ? display-scale;
    assert ghosttyHome.programs.plasma.configFile.kdeglobals.General.TerminalApplication.value == "ghostty";
    fw13.pkgs.runCommand "environment-check" { } "touch $out";
}
