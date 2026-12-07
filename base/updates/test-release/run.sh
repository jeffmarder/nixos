# Run from the repository root in nix develop, with KVM. All Git remotes
# and user accounts are disposable; the guests can fetch the cached release.
set -euo pipefail
src=$PWD
fixture=$src/base/updates/test-release
tmp=$(mktemp -d)
trap 'chmod -R u+w "$tmp"; rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/repo/base/updates" "$tmp/repo/lib" "$tmp/repo/roles" "$tmp/repo/config/zed" "$tmp/export" "$tmp/run"
pin=$(nix eval --impure --raw --expr '(builtins.getFlake (toString ./.)).inputs.nixpkgs.outPath')
cd "$tmp/repo"
cp "$src"/base/updates/{activate.sh,auto-upgrade.sh,build-published.sh,default.nix,notify.sh,preview.sh,publish.sh} base/updates/
cp "$src"/lib/{read-packages.nix,edit-packages.sh,preferences.py} lib/
cp "$src/justfile" "$fixture/node.nix" .
printf %s "$tmp/export" > share-path
# Use synthetic preferences even when the caller has local application edits.
setting() { printf '{\n  "ui_font_size": %s\n}\n' "$1" > config/zed/settings.json; }
setting 16
touch roles/dev.packages
python3 -c 'import sys; from pathlib import Path; print(Path(sys.argv[1]).read_text().replace("@PIN@", sys.argv[2]))' "$fixture/flake.nix.in" "$pin" > flake.nix
git init -q -b published
git config user.name Fixture
git config user.email fixture@example.invalid
git add .
nix flake lock
git add flake.lock
git commit -qm 'Initial release'
git bundle create "$tmp/export/seed.bundle" published
nix build --out-link "$tmp/driver" .#driver
# Prebuild on the test runner; guests still evaluate and build their own Git
# input with the real resolver. This keeps the guest network self-contained.
just add hello role/dev
setting 18
for host in author receiver; do
  nix build --out-link "$tmp/$host" ".#nixosConfigurations.$host.config.system.build.toplevel"
  realpath -e "$tmp/$host" >> "$tmp/export/systems"
  nix copy --to "file://$tmp/export/cache?compression=zstd" "$tmp/$host"
done
cd "$tmp/run"
"$tmp/driver/bin/nixos-test-driver" --test-script "$fixture/test.py"
