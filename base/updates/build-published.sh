# Runs as nixos-updater, in an empty private directory. Only the explicitly
# published branch is eligible. Resolve it once, then name its commit in Nix.
cd "$1"
git init --quiet --bare release.git
git -C release.git fetch --no-tags --depth=1 "$PUBLISHED_REPO" refs/heads/published:refs/heads/published
revision=$(git -C release.git rev-parse --verify 'refs/heads/published^{commit}')
if [[ "$revision" == "$(cat /var/lib/auto-upgrade/held-revision 2>/dev/null || true)" ]]; then
  echo "Skipping rolled-back release $revision until a new revision is published."
  touch held
  exit 0
fi
git -C release.git cat-file -e "$revision:flake.lock" || { echo "Published commit $revision has no flake.lock" >&2; exit 1; }
echo "Building published commit $revision for $HOST_NAME"
nix build --no-update-lock-file --out-link system \
  "git+file://$PWD/release.git?ref=published&rev=$revision&shallow=1#nixosConfigurations.$HOST_NAME.config.system.build.toplevel"
echo "$revision" > revision
