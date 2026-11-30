# The nightly update (default.nix). Runs as root, in the repo ($REPO).
cd "$REPO"

# Update flake.lock as the repo's owner, so the file stays theirs.
owner=$(stat -c %U .)
home=$(getent passwd "$owner" | cut -d: -f6)
as_owner() {
  setpriv --reuid="$owner" --regid="$(id -g "$owner")" --init-groups \
    env HOME="$home" "$@"
}

# The owner reads (root never opens files in the repo), root writes
# into its own state directory (the owner can't).
as_owner cat flake.lock > "$STATE_DIRECTORY/flake.lock.before"
undo() {
  as_owner cp "$STATE_DIRECTORY/flake.lock.before" flake.lock
  echo "Update failed; flake.lock restored, nothing changed." >&2
  exit 1
}

as_owner nix flake update || undo
set -o pipefail
nixos-from-repo boot 2>&1 | tee "$STATE_DIRECTORY/last-build.log" || undo

# For the record (and agents helping with the machine): what changed in
# this update, and what the build warned about (renamed/deprecated options).
nvd diff "$(readlink -f /run/current-system)" "$(readlink -f /nix/var/nix/profiles/system)" \
  > "$STATE_DIRECTORY/changes.txt" 2>&1 || true
grep -iE 'warning|deprecat|obsolete|renamed' "$STATE_DIRECTORY/last-build.log" \
  | sort -u > "$STATE_DIRECTORY/warnings.txt" || true

date --iso-8601=seconds > "$STATE_DIRECTORY/last-success"
