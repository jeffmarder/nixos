# The installer ISO: `just iso`, write it to a USB stick, boot it, then
#   sudo install-host
# pick a host, confirm its disk: disko partitions it, nixos-install installs
# that host's config. Same steps as README "Installing", automated.
#
# Built from flake.nix `packages` (not a host: never updated or deployed).
# Carries a copy of this repo as it was when the ISO was built; rebuild the
# ISO to pick up later changes. No secrets on it: a lost stick gives away
# nothing (Wi-Fi in the installer: nmtui).
{
  lib,
  pkgs,
  modulesPath,
  inputs,
  ...
}:
let
  hosts = inputs.self.nixosConfigurations;
  # Every cache any host trusts (e.g. numtide's, roles/ai.nix), so installs
  # download what the machines would instead of building it.
  fromHosts =
    setting:
    lib.unique (lib.concatMap (h: h.config.nix.settings.${setting} or [ ]) (lib.attrValues hosts));

  install-host = pkgs.writeShellApplication {
    name = "install-host";
    runtimeInputs = with pkgs; [
      coreutils
      util-linux # lsblk
      gnugrep
      inputs.disko.packages.${pkgs.stdenv.hostPlatform.system}.disko
      nixos-install-tools
    ];
    runtimeEnv = {
      REPO = "${inputs.self}";
      REV = inputs.self.shortRev or inputs.self.dirtyShortRev or "unknown";
      HOSTS = lib.concatStringsSep " " (lib.attrNames hosts);
    };
    text = builtins.readFile ./install.sh;
  };
in
{
  # Minimal console installer, latest kernel (new AMD hardware), no ZFS.
  imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-minimal-new-kernel-no-zfs.nix" ];

  nixpkgs.hostPlatform = "x86_64-linux";
  image.baseName = lib.mkForce "nixos-installer-${inputs.self.shortRev or "dirty"}";

  environment.systemPackages = [
    install-host
    pkgs.git
  ];

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    extra-substituters = fromHosts "substituters" ++ fromHosts "extra-substituters";
    extra-trusted-public-keys =
      fromHosts "trusted-public-keys" ++ fromHosts "extra-trusted-public-keys";
  };

  # Install from another machine: `ssh nixos@<address>` with my key (sshd
  # runs on the installer; it has no passwords).
  users.users.nixos.openssh.authorizedKeys.keys =
    hosts.fw13.config.users.users.jsm.openssh.authorizedKeys.keys;

  services.getty.helpLine = lib.mkAfter ''

    To install one of my machines:  sudo install-host
  '';
}
