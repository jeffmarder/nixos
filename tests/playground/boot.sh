#!/usr/bin/env bash
set -euo pipefail
[[ $(stat -c '%u:%a' .) == "$UID:700" && $3 =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
case "$1:$2" in
  normal:original|normal:trial|normal:isolated|writable:trial|replay:fresh|private:isolated|private:missing) ;;
  *) exit 2 ;;
esac
umask 077
sys=$(cat "$1.out")
disk=$2
[[ $sys == /nix/store/* && -f $sys/kernel ]] || exit 2
overlay=off
test ! -L "$disk.raw"
if ! test -e "$disk.raw"; then
  [[ $disk != trial && $disk != isolated ]] || exit 2
  (set -C; : > "$disk.raw")
  truncate -s 6G "$disk.raw"
  mkfs.btrfs -q "$disk.raw"
elif [[ $disk == original ]]; then
  overlay=on
fi
[[ -f $disk.raw && $(stat -c %h "$disk.raw") == 1 ]] || exit 2
mkdir "$3"
cd "$3"
mkfifo cmd.in cmd.out mon.in mon.out
cat cmd.out > reply &
cat mon.out > screenlog &
exec qemu-system-x86_64 -name plasma-proof -accel kvm -cpu host -smp 4 -m 6144 -display "${LAB_DISPLAY:-none}" -nic none -vga none -device virtio-vga -usb -device usb-tablet -no-reboot \
  -serial file:boot.log -serial pipe:cmd -monitor pipe:mon \
  -drive file="../$disk.raw",if=virtio,format=raw,snapshot="$overlay" \
  -virtfs local,path=/nix/store,security_model=none,mount_tag=store,readonly=on \
  -kernel "$sys/kernel" -initrd "$sys/initrd" -append "$(cat "$sys/kernel-params") init=$sys/init"
