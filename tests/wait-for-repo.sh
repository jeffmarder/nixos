#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp/home
dest=$HOME/.config/personal
mkdir -p "$dest"
echo example.invalid > "$dest/backup-host"

# Simulate one failed connection and a retry without making a network request.
nc() {
  [[ "$*" == "-z -w 3 example.invalid 22" ]] || exit 2
  attempts=$((attempts + 1))
  (( attempts == 2 ))
}
sleep() { [[ "$1" == 3 ]]; }
attempts=0
( source packages/wait-for-repo/wait-for-repo.sh )
rm "$dest/backup-host"
if ( source packages/wait-for-repo/wait-for-repo.sh ) 2>/dev/null; then exit 1; fi
echo 'Backup host retry and missing-file checks passed'
