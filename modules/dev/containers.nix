# Containers: rootless podman, with a `docker` CLI alias for tools that expect it.
{
  nixos.modules.dev =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      virtualisation.podman = {
        enable = true;
        dockerCompat = true; # `docker` -> podman
        defaultNetwork.settings.dns_enabled = true;
      };
      environment.systemPackages = [ pkgs.podman-compose ];
      # Every account on the host (podman socket access).
      users.groups.podman.members = lib.attrNames (
        lib.filterAttrs (_: u: u.isNormalUser) config.users.users
      );

      # Rootless podman keeps images per user, which podman's own autoPrune
      # (root only) never sees. Weekly, each user drops dangling images (old
      # layers left behind by rebuilds/pulls). Tagged images and containers stay.
      systemd.user.services.podman-image-prune = {
        description = "Remove dangling podman images";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${pkgs.podman}/bin/podman image prune --force";
        };
      };
      systemd.user.timers.podman-image-prune = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "weekly";
          Persistent = true;
        };
      };
    };
}
