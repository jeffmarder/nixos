# publish.sh publish [HOST] | refresh [REMOTE [HOST]]
#
# Every machine builds the `published` branch overnight (auto-upgrade.sh).
# This is the only way commits get there, and only after every host's
# configuration evaluates (and HOST, if given, fully builds):
#   publish  the last commit of this checkout, merged with what's published
#   refresh  what's published plus `nix flake update` (newer nixpkgs etc.),
#            in a throwaway clone; fwdesktop runs it weekly as jsm
set -euo pipefail
action=${1:?expected publish or refresh}
branch=published
die() { echo "$*" >&2; exit 1; }

# Check one commit, never the working tree: the flake checks (formatting and
# the VM tests; cached until what they test changes), then every host's whole
# system (`flake check` alone misses some errors, see CLAUDE.md).
validate() {
  local source="git+file://$PWD?rev=$1" build_host=$2 hosts host
  nix flake check --no-update-lock-file "$source"
  hosts=$(nix eval --raw --no-update-lock-file "$source#nixosConfigurations" \
    --apply 'hosts: builtins.concatStringsSep "\n" (builtins.attrNames hosts)')
  for host in $hosts; do
    echo "Checking $host"
    nix eval --raw --no-update-lock-file "$source#nixosConfigurations.$host.config.system.build.toplevel.drvPath" >/dev/null
  done
  if [[ -n "$build_host" ]]; then
    grep -qx -- "$build_host" <<< "$hosts" || die "Unknown host: $build_host"
    nix build --no-link --no-update-lock-file "$source#nixosConfigurations.$build_host.config.system.build.toplevel"
  fi
}

case "$action" in
  refresh)
    remote=${2:-${PUBLISHED_REPO:-$(git remote get-url origin)}}
    tmp=$(mktemp -d)
    trap 'rm -rf -- "$tmp"' EXIT
    git clone --quiet --branch "$branch" -- "$remote" "$tmp"
    cd "$tmp"
    nix flake update
    if git diff --quiet -- flake.lock; then echo "Inputs already current."; exit 0; fi
    git commit --quiet -m 'Update flake inputs' -- flake.lock
    validate "$(git rev-parse HEAD)" "${3:-}"
    # Not a fast-forward (someone published meanwhile): refused; next week's run retries.
    git push --quiet origin "HEAD:refs/heads/$branch"
    echo "Published the input update."
    ;;

  publish)
    git diff --quiet HEAD -- || echo "Uncommitted edits stay here; publishing the last commit."
    base=""
    if git ls-remote --exit-code --heads origin "$branch" >/dev/null; then
      git fetch --quiet origin "refs/heads/$branch"
      base=$(git rev-parse FETCH_HEAD)
      if ! git merge-base --is-ancestor "$base" HEAD; then
        echo "Merging what's already published (e.g. the weekly input update) into this branch."
        git merge --no-edit "$base" ||
          die "The merge has conflicts. Settle them as in any Git merge (git status), commit, then run just publish again."
      fi
    else
      [[ $? == 2 ]] || die "Can't reach origin."
      echo "No published branch yet: this will be the first release."
    fi
    candidate=$(git rev-parse HEAD)
    [[ "$candidate" != "$base" ]] || { echo "Already published."; exit 0; }
    validate "$candidate" "${2:-}"
    echo
    echo "Every host checks out. Publishing $(git log -1 --format='%h %s' "$candidate") changes:"
    if [[ -n "$base" ]]; then git diff --stat "$base" "$candidate"; else git show --stat --format= "$candidate"; fi
    read -r -p "Publish to every machine? [y/N] " answer
    [[ "$answer" == [yY] ]] || die "Not published."
    git push --quiet origin "$candidate:refs/heads/$branch" ||
      die "Someone published meanwhile. Run just publish again."
    echo "Published. Machines stage it at their next nightly update (now: just update)."
    ;;

  *) die "Unknown action: $action" ;;
esac
