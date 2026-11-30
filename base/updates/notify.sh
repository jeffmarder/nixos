state="${XDG_STATE_HOME:-$HOME/.local/state}/update-notifier"
mkdir -p "$state"

current=$(readlink -f /run/current-system)
next=$(readlink -f /nix/var/nix/profiles/system)
tried=$(cat /var/lib/nixos-apply/tried 2>/dev/null || true) # a change being tried (just try)
if [ "$current" != "$next" ] && [ "$current" != "$tried" ] && [ "$(cat "$state/ready" 2>/dev/null)" != "$next" ]; then
  notify-send --app-name="System update" --icon=system-software-update \
    "Update ready" "Restart your computer to finish updating."
  echo "$next" > "$state/ready"
fi

if id -nG | grep -qw wheel && systemctl is-failed --quiet auto-upgrade.service; then
  when=$(systemctl show auto-upgrade.service -p ExecMainExitTimestamp --value)
  if [ "$(cat "$state/failed" 2>/dev/null)" != "$when" ]; then
    notify-send --app-name="System update" --icon=dialog-warning \
      "Automatic update failed" "Nothing changed. Details: just update-status"
    echo "$when" > "$state/failed"
  fi
fi
