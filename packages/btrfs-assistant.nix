# Btrfs Assistant, fixed to work from the app menu on NixOS. It must run as
# root; its launcher gets there through pkexec. On top of nixpkgs:
#
# - pkexec resets PATH to /usr/bin:/bin:..., empty on NixOS, so it couldn't
#   find findmnt/btrfs and quit silently. Give it a real PATH.
# - Call the setuid pkexec by its fixed path (/run/wrappers/bin), not the
#   store copy, which can't be setuid ("pkexec must be setuid root").
# - Started as a normal user (`btrfs-assistant` in a terminal), hand off to
#   the launcher, so it asks for the password instead of refusing.
# - As root, pkexec drops the session bus, so Qt autolaunched a root D-Bus
#   session with portals, kwallet and AT-SPI that outlived the app (the root
#   portal then logged "Failed to connect to PipeWire" every 5 s). Run it in
#   its own session (setsid) on a private bus, and stop whatever is left in
#   that session when it exits: xdg-desktop-portal-kde and ksecretd don't
#   quit when the bus goes.
#
# Needs `security.polkit.enablePkexecWrapper` (base/desktop.nix). Same store
# path layout, so the package's polkit rule still matches. Worth sending upstream.
{
  lib,
  btrfs-assistant,
  writeText,
  makeWrapper,
  coreutils,
  diffutils,
  util-linux,
  btrfs-progs,
  dbus,
  procps,
}:
let
  # Sourced by the wrapper (so $0/"$@" are the wrapper's), root only.
  privateSession = writeText "btrfs-assistant-private-session" ''
    if [ -z "''${BTRFS_ASSISTANT_PRIVATE_SESSION:-}" ]; then
      export BTRFS_ASSISTANT_PRIVATE_SESSION=1
      ${util-linux}/bin/setsid ${dbus}/bin/dbus-run-session \
        --config-file=/etc/dbus-1/session.conf -- "$0" "$@" &
      sid=$!
      rc=0
      wait "$sid" || rc=$?
      ${procps}/bin/pkill -s "$sid" || true
      exit "$rc"
    fi
  '';
in
btrfs-assistant.overrideAttrs (old: {
  postPatch = (old.postPatch or "") + ''
    substituteInPlace src/btrfs-assistant-launcher \
      --replace-fail 'command="pkexec ' 'command="/run/wrappers/bin/pkexec '
  '';
  nativeBuildInputs = old.nativeBuildInputs ++ [ makeWrapper ];
  postFixup = (old.postFixup or "") + ''
    wrapProgram $out/bin/btrfs-assistant \
      --run '[ "$(${coreutils}/bin/id -u)" = 0 ] || exec '"$out"'/bin/btrfs-assistant-launcher "$@"' \
      --run 'source ${privateSession}' \
      --prefix PATH : ${
        lib.makeBinPath [
          coreutils
          diffutils
          util-linux
          btrfs-progs
        ]
      }
  '';
})
