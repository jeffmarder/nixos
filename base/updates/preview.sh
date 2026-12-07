# Called by just from the experimental flake's checkout, as the caller.
set -euo pipefail
action=${1:?expected try or apply}
case "$action" in try|apply) ;; *) exit 2 ;; esac
root=$(mktemp -d)
trap 'rm -f "$root/system"; rmdir "$root"' EXIT
if [[ "$action" == apply && -e /run/nixos-trial/before ]]; then
  system=$(realpath -e /run/nixos-trial/tried) || { echo "Incomplete trial. Use just revert." >&2; exit 1; }
  nix-store --realise "$system" --add-root "$root/system" >/dev/null
else
  nix build --no-update-lock-file --out-link "$root/system" ".#nixosConfigurations.$(uname -n).config.system.build.toplevel"
  system=$(realpath -e "$root/system")
fi
echo "Preview: $system"
nvd diff /run/current-system "$system"
read -r -p "Activate this exact system ($action)? [y/N] " answer
[[ "$answer" == y || "$answer" == Y ]] || { echo "Cancelled."; exit 1; }
unit=$(systemd-escape --template="nixos-$action@.service" "${system##*/}")
systemctl start "$unit" || { journalctl -u "$unit" -n 40 --no-pager >&2; exit 1; }
