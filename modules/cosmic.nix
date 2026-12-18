{ config, lib, ... }:

let
  inherit (config.my) device identity touchpad;
  clickMethod = { buttonAreas = "ButtonAreas"; clickfinger = "Clickfinger"; }.${touchpad.clickMethod};
in
{
  services.desktopManager.cosmic.enable = true;
  services.displayManager.cosmic-greeter.enable = true;

  home-manager.users.${identity.username}.xdg.configFile = lib.mkIf (device.touchpadId != null) {
    "cosmic/com.system76.CosmicComp/v1/input_touchpad".text = ''
      (
        state: Enabled,
        click_method: Some(${clickMethod}),
        disable_while_typing: Some(true),
        scroll_config: Some((
          method: None,
          natural_scroll: Some(${lib.boolToString touchpad.naturalScroll}),
          scroll_button: None,
          scroll_factor: None,
        )),
        tap_config: Some((
          enabled: ${lib.boolToString touchpad.tapToClick},
          button_map: Some(LeftRightMiddle),
          drag: true,
          drag_lock: false,
        )),
      )
    '';
  };
}
