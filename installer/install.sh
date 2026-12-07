# install-host: install one of this flake's hosts from the installer ISO
# (installer/default.nix). Settings: REPO (the repo copy on the ISO), REV
# (its commit), HOSTS (the flake's hosts).
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run it as root: sudo install-host" >&2; exit 1; }
export NIX_CONFIG="experimental-features = nix-command flakes"
work=/tmp/nixos

echo "This machine: $(cat /sys/class/dmi/id/sys_vendor 2>/dev/null) $(cat /sys/class/dmi/id/product_name 2>/dev/null)"
echo
lsblk -d -o NAME,SIZE,MODEL,TRAN | grep -v -E '^(loop|sr|zram)'
echo

if ! getent hosts cache.nixos.org >/dev/null; then
  echo "No internet connection. Connect first (Wi-Fi: nmtui), then run this again." >&2
  exit 1
fi

# A writable copy, so a new machine's settings (my.disk.device,
# hardware.nix) can be edited before installing.
if [ -d "$work" ]; then
  echo "Using $work (left from an earlier run; delete it to start from the ISO's copy)."
else
  cp -r "$REPO" "$work"
  chmod -R u+w "$work"
  echo "Repo copy: commit $REV, in $work."
fi
echo

echo "Which machine is this?"
for h in $HOSTS; do
  desc=$(head -1 "$work/hosts/$h/default.nix" 2>/dev/null | sed 's/^# *//')
  echo "  $h  ${desc#"$h: "}"
done
read -rp "Host: " host
case " $HOSTS " in *" $host "*) ;; *) echo "No host called '$host'." >&2; exit 1 ;; esac

echo "Reading $host's config..."
disk=$(nix eval --raw "path:$work#nixosConfigurations.$host.config.my.disk.device")
if [ ! -b "$disk" ]; then
  echo "$host installs to $disk, which this machine doesn't have." >&2
  echo "Set my.disk.device in $work/hosts/$host/default.nix (see ls -l /dev/disk/by-id/) and run this again." >&2
  exit 1
fi

echo
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS "$disk"
echo
echo "This ERASES $disk and installs $host on it."
read -rp "Type the host name ($host) to go ahead: " answer
[ "$answer" = "$host" ] || { echo "Stopped; nothing changed."; exit 1; }

# disko: wipe, partition, encrypt (asks for the disk passphrase), mount at /mnt.
disko --mode destroy,format,mount --yes-wipe-all-disks --flake "path:$work#$host"

# Build and install everything (several GB of downloads). If it stops
# partway, fix the cause and run the same command again: it resumes.
nixos-install --flake "path:$work#$host" --no-root-passwd

echo "Choose the login password for jsm on the installed system."
nixos-enter --root /mnt -- /nix/var/nix/profiles/system/sw/bin/passwd jsm || {
  echo "Password setup did not finish. Before rebooting, run:" >&2
  echo "sudo nixos-enter --root /mnt -- /nix/var/nix/profiles/system/sw/bin/passwd jsm" >&2
  exit 1
}

cat <<DONE

$host is installed. Next:
  1. poweroff, remove the stick, boot; unlock the disk with the passphrase.
  2. Log in as jsm with the password you just set.
  3. Clone the repo to ~/nixos, copy ~/.ssh from another machine,
     then: just register-host   (README "Installing", after first boot)
DONE
