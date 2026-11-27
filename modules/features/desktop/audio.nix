{
  flake.modules.nixos.audio = {
    security.rtkit.enable = true;
    services.pulseaudio.enable = false;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      # JACK apps: run them through `pw-jack` (global JACK support is deprecated).
      wireplumber.enable = true;
    };
  };
}
