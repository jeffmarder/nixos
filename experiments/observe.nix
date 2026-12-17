# Read only the native outputs used in a review.
systems:
let
  home = c: c.home-manager.users.${c.my.identity.username};
  inspect = system:
    let
      c = system.config;
      files = (home c).programs.plasma.configFile;
      gnome = (system.extendModules {
        modules = [ { my.graphical.environment = system.pkgs.lib.mkForce "gnome"; } ];
      }).config;
      groups = files.kcminputrc or {};
      id = systems.fw13.config.my.device.touchpadId;
    in {
      animation = files.kdeglobals.KDE.AnimationDurationFactor.value;
      scrolling = groups."Libinput/${id}".NaturalScroll.value or null;
      gnome = (home gnome).dconf.settings."org/gnome/desktop/peripherals/touchpad".natural-scroll or null;
      ed = builtins.elem system.pkgs.ed (home c).home.packages;
    };
in {
  laptop = inspect systems.fw13;
  desktop = inspect systems.fwdesktop;
  vm = inspect systems.vm;
}
