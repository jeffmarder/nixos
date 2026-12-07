# Same derivation transfer as nixos-rebuild --build-host. Hold a GC root on
# the target while the administrator reviews and applies that exact output.
set -euo pipefail
host=$1
[[ "$host" =~ ^[a-z0-9][a-z0-9-]*$ ]] || { echo "Invalid host" >&2; exit 2; }
drv=$(nix eval --no-update-lock-file --raw ".#nixosConfigurations.$host.config.system.build.toplevel.drvPath")
[[ "$drv" =~ ^/nix/store/[a-z0-9]{32}-nixos-system-[A-Za-z0-9.+_-]+\.drv$ ]] || exit 1
nix-copy-closure --to "$host" "$drv"
# Pass only the validated derivation as a remote argument. Keep the tty for
# confirmation and the usual remote sudo prompt.
remote=$(cat <<'REMOTE'
set -euo pipefail
tmp=$(mktemp -d)
cleanup() { rm -f "$tmp/system"; rmdir "$tmp"; }
trap cleanup EXIT
nix build --out-link "$tmp/system" "$1^out"
system=$(realpath -e "$tmp/system")
echo "Preview: $system"
nvd diff /run/current-system "$system"
read -r -p "Switch this host to the previewed system? [y/N] " answer
[[ "$answer" == y || "$answer" == Y ]] || exit 1
unit=$(systemd-escape --template=nixos-apply@.service "${system##*/}")
sudo systemctl start "$unit"
REMOTE
)
# The configured remote login shell is zsh, which accepts bash's %q quoting.
printf -v quoted '%q' "$remote"
ssh -t "$host" "bash -c $quoted bash '$drv'"
