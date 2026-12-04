#!/usr/bin/env bash
# Build the installer ISO (installer/default.nix) into iso/, which git ignores.
#   installer/build-iso.sh     (or: just iso)
# Uses Nix if this machine has it, otherwise podman with the nixos/nix image
# (e.g. from Gentoo or Arch). Builds from git, so only tracked files (what's
# on GitHub, plus uncommitted edits to them) end up on the ISO, never
# untracked local files. Secrets stay encrypted; still, don't publish the ISO.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
out=$repo/iso
mkdir -p "$out"
build='nix build --no-link --print-out-paths --extra-experimental-features "nix-command flakes"'

if command -v nix >/dev/null; then
  iso=$(eval "$build" "git+file://$repo#installer-iso")
  cp -f "$iso"/iso/*.iso "$out/"
else
  command -v podman >/dev/null || { echo "Needs Nix or podman." >&2; exit 1; }
  # A named volume keeps /nix between runs, so rebuilds are quick.
  podman run --rm -v nix:/nix -v "$repo":/src:ro -v "$out":/out docker.io/nixos/nix \
    sh -c "iso=\$($build git+file:///src#installer-iso) && cp -f \$iso/iso/*.iso /out/"
fi
chmod u+w "$out"/*.iso

echo "ISO in $out:"
ls -lh "$out"
echo "Write it to a USB stick with ISO Image Writer (erases the stick). Boot it, then: sudo install-host"
