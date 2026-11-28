# `nixos-from-repo build|test|switch|boot`: build ~/nixos as the repo's
# owner, then (for test/switch/boot) activate the result as root.
#
# Root never reads the repo: it only activates a finished system from the
# Nix store. So no git safe.directory exception is needed, and no file in the
# repo (flake.lock, result links) can end up owned by root. Used by the
# nightly update (core/auto-upgrade.nix) and Argus's nixos-try/nixos-apply.
#
#   build   print the built system's store path
#   test    activate it until the next reboot (no boot entry)
#   switch  make it the system now and on every boot
#   boot    make it the system from the next boot on
{ config, ... }:
let
  inherit (config.my) flakePath;
in
{
  flake.modules.nixos.core =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      options.my.nixosFromRepo = lib.mkOption {
        type = lib.types.package;
        readOnly = true;
        description = "Builds ~/nixos as its owner, activates as root.";
        default = pkgs.writeShellApplication {
          name = "nixos-from-repo";
          runtimeInputs = [
            pkgs.coreutils
            pkgs.getent
            pkgs.util-linux # setpriv
            config.nix.package
          ];
          text = ''
            action=''${1:?usage: nixos-from-repo build|test|switch|boot}
            case "$action" in build | test | switch | boot) ;; *)
              echo "nixos-from-repo: unknown action '$action' (build|test|switch|boot)" >&2; exit 2 ;;
            esac
            repo="''${NIXOS_FROM_REPO:-${flakePath}}"
            host="''${NIXOS_FROM_REPO_HOST:-${config.networking.hostName}}"

            # Build as whoever owns the repo (their git, their files).
            owner=$(stat -c %U "$repo")
            home=$(getent passwd "$owner" | cut -d: -f6)
            as_owner() {
              if [ "$(id -un)" = "$owner" ]; then "$@"; else
                setpriv --reuid="$owner" --regid="$(id -g "$owner")" --init-groups env HOME="$home" "$@"
              fi
            }
            system=$(as_owner nix build --no-link --print-out-paths \
              "$repo#nixosConfigurations.$host.config.system.build.toplevel")
            echo "built: $system"

            case "$action" in
              build) ;;
              test) "$system/bin/switch-to-configuration" test ;;
              switch | boot)
                nix-env --profile /nix/var/nix/profiles/system --set "$system"
                "$system/bin/switch-to-configuration" "$action" ;;
            esac
          '';
        };
      };
    };
}
