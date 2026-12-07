# The service holds the same lock as Try/Switch/Revert/Rollback.
if [[ -e /run/nixos-trial/before ]]; then
  echo "A trial is open. Deferring the published update."
  exit 0
fi
work="$RUNTIME_DIRECTORY/build"
install -d -m 0700 -o nixos-updater "$work"
runuser -u nixos-updater -- env HOME=/var/lib/nixos-updater \
  build-published "$work" 2>&1 | tee "$STATE_DIRECTORY/last-build.log"

[[ ! -e "$work/held" ]] || exit 0
system=$(readlink "$work/system")
[[ "$system" == "/nix/store/${system##*/}" ]] || { echo "Invalid build output: $system" >&2; exit 1; }
revision=$(runuser -u nixos-updater -- cat "$work/revision")
[[ "$revision" =~ ^[0-9a-f]{40}$ ]] || { echo "Invalid published Git revision" >&2; exit 1; }
nixos-activate boot "${system##*/}"
printf '%s %s\n' "$revision" "$system" > "$STATE_DIRECTORY/last-stage.new"
mv -T "$STATE_DIRECTORY/last-stage.new" "$STATE_DIRECTORY/last-stage"
rm -f "$STATE_DIRECTORY/held-revision"
printf '%s\n' "$revision" > "$STATE_DIRECTORY/published-revision.new"
mv -T "$STATE_DIRECTORY/published-revision.new" "$STATE_DIRECTORY/published-revision"
nvd diff "$(realpath -e /run/current-system)" "$system" > "$STATE_DIRECTORY/changes.txt" 2>&1 || true
grep -iE 'warning|deprecat|obsolete|renamed' "$STATE_DIRECTORY/last-build.log" \
  | sort -u > "$STATE_DIRECTORY/warnings.txt" || true
date --iso-8601=seconds > "$STATE_DIRECTORY/last-success"
