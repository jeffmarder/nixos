#!/usr/bin/env bash
# Test the guard without mounting filesystems or touching the caller's home.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp
paths=("$HOME/VMs" "$HOME/.local/share/libvirt/images" "$HOME/.local/share/containers")

btrfs() {
  [[ "$1 $2 $3" == "subvolume create -p" ]] || exit 2
  mkdir -p "$4"
  touch "$4/.mock-subvolume"
  echo "$4" >> "$tmp/created"
}
stat() {
  if [[ -f "${!#}/.mock-subvolume" ]]; then
    if [[ "$1" == -f ]]; then echo btrfs; else echo 256; fi
  else
    command stat "$@"
  fi
}
( source modules/home-subvolumes.sh )
( source modules/home-subvolumes.sh )
[[ $(wc -l < "$tmp/created") == 3 ]]
for dir in "${paths[@]}"; do
  rm "$dir/.mock-subvolume"
  echo existing > "$dir/data"
  if ( source modules/home-subvolumes.sh ) 2>"$tmp/error"; then exit 1; fi
  grep -Fq "$dir" "$tmp/error"
  [[ $(cat "$dir/data") == existing ]]
  touch "$dir/.mock-subvolume"
done
mv "$HOME/VMs" "$tmp/other"
ln -s "$tmp/other" "$HOME/VMs"
if ( source modules/home-subvolumes.sh ) 2>"$tmp/error"; then exit 1; fi
echo 'Creation, repeated runs, existing data and symlink checks passed'
