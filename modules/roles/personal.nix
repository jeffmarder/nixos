# Role: my own machines (not the family PC): my private network, my Wi-Fi
# networks, privacy VPN, label printer, voice typing, Argus (automatic check-ups).
{ config, ... }:
{
  flake.modules.nixos.personal.imports = with config.aspects.nixos; [
    netbird
    wifi
    mullvad
    label-printer
    input-tools
    argus
  ];
}
