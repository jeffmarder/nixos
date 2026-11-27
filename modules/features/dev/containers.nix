# Containers: rootless podman, with a `docker` CLI alias for tools that expect it.
{
  flake.modules.nixos.containers =
    { pkgs, ... }:
    {
      virtualisation.podman = {
        enable = true;
        dockerCompat = true; # `docker` -> podman
        defaultNetwork.settings.dns_enabled = true;
      };
      environment.systemPackages = [ pkgs.podman-compose ];
      my.userGroups = [ "podman" ];
    };
}
