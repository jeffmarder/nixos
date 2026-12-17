# Run as the account owner before login and before each Snapper timeline job.
set -eu
umask 077

for path in "$HOME/VMs" "$HOME/.local/share/libvirt/images" "$HOME/.local/share/containers"; do
  if [[ ! -e "$path" && ! -L "$path" ]]; then
    btrfs subvolume create -p "$path"
  fi

  # On Btrfs, inode 256 identifies the root of a subvolume.
  if [[ ! -d "$path" || -L "$path" || $(stat -f -c %T "$path") != btrfs || $(stat -c %i "$path") != 256 ]]; then
    echo "Expected a Btrfs subvolume at $path. Preserve existing data and migrate it before enabling snapshots." >&2
    exit 1
  fi
done
