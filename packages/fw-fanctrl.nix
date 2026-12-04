# fw-fanctrl with smoother fan speed changes (fw-fanctrl-smooth-speed.patch,
# also used on the Gentoo install):
#
# - Upstream follows min(moving average, current temperature), so the fan
#   drops the instant the temperature dips and surges again with bursty loads.
#   Follow the moving average both ways instead (the instant temperature
#   above 98 °C).
# - Change speed by at most +10 / -5 percent per update (+25 above 98 °C), so
#   it eases instead of jumping.
#
# Applied with overrideAttrs on nixpkgs' package (packages/default.nix), not
# callPackage: the NixOS module calls `.override { framework-tool = ...; }`
# on it, which must still reach the original.
old: {
  patches = (old.patches or [ ]) ++ [ ./fw-fanctrl-smooth-speed.patch ];
}
