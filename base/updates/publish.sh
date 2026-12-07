# Publish committed intent. Only the private integration worktree may be
# merged or modified. The remote's published branch moves after validation.
set -euo pipefail
action=${1:?expected publish, continue, resolve or refresh}
shift
ref=refs/heads/published
die() { echo "$*" >&2; exit 1; }

validate() {
  local sha=$1 build_host=$2 source hosts host
  # Validate the exact commit even if another process edits the worktree.
  source=$(python3 -c 'from pathlib import Path; print("git+" + Path.cwd().as_uri())')
  source+="?rev=$sha"
  git cat-file -e "$sha:flake.lock"
  nix flake check --no-update-lock-file "$source"
  hosts=$(nix eval --no-update-lock-file --raw "$source#nixosConfigurations" \
    --apply 'hosts: builtins.concatStringsSep "\n" (builtins.attrNames hosts)')
  [[ -n "$hosts" ]] || die "The candidate defines no hosts."
  while IFS= read -r host; do
    echo "Evaluating $host"
    nix eval --no-update-lock-file --raw "$source#nixosConfigurations.$host.config.system.build.toplevel.drvPath"
    echo
  done <<< "$hosts"
  if [[ -n "$build_host" ]]; then
    grep -Fxq -- "$build_host" <<< "$hosts" || die "Unknown build host: $build_host"
    nix build --no-link --no-update-lock-file "$source#nixosConfigurations.$build_host.config.system.build.toplevel"
  fi
}

advance() {
  local base=$1 candidate=$2
  if [[ -n "$base" ]]; then git merge-base --is-ancestor "$base" "$candidate" || die "Candidate would replace shared history."; fi
  # The lease also protects the first publication, when the branch is absent.
  git push --force-with-lease="$ref:$base" origin "$candidate:$ref"
}

if [[ "$action" == refresh ]]; then
  remote=${1:-${PUBLISHED_REPO:-$(git remote get-url origin)}}
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  git clone --quiet --single-branch --branch published -- "$remote" "$tmp/release"
  cd "$tmp/release"
  base=$(git rev-parse HEAD)
  nix flake update
  if git diff --quiet -- flake.lock; then echo "Inputs already current."; exit 0; fi
  git add -- flake.lock
  git commit -m 'Refresh published flake inputs'
  candidate=$(git rev-parse HEAD)
  validate "$candidate" "${2:-}"
  advance "$base" "$candidate"
  exit
fi

state=$(git rev-parse --path-format=absolute --git-common-dir)/nixos-publication
mkdir -p "$state"
exec 9>"$state/lock"
flock -n 9 || die "Another publication operation is in progress."
review=$state/review
case "$action" in
  publish)
    [[ ! -e "$review" ]] || die "A candidate is pending in $review. Use just publish-continue."
    if [[ -n "$(git status --porcelain)" ]]; then
      echo "Publishing committed HEAD only. These checkout edits stay local:"
      git status --short
    fi
    git worktree add --detach "$review" HEAD
    ;;
  resume)
    id=${1:-}
    if [[ -z "$id" ]]; then
      for saved in "$state"/deferred.*; do
        [[ ! -d "$saved/review" ]] || echo "${saved##*/}"
      done
      exit 0
    fi
    [[ "$id" =~ ^deferred\.[A-Za-z0-9]+$ && -d "$state/$id/review" ]] || die "Unknown deferred publication."
    [[ ! -e "$review" ]] || die "Defer or finish the current publication first."
    git worktree move "$state/$id/review" "$review"
    rmdir "$state/$id"
    echo "Restored $id. Resolve any conflicts, then run just publish-continue."
    exit ;;
  continue|resolve|defer) [[ -d "$review" ]] || die "No pending publication." ;;
  *) die "Unknown publication operation: $action" ;;
esac
if [[ "$action" == defer ]]; then
  saved=$(mktemp -d "$state/deferred.XXXXXX")
  git worktree move "$review" "$saved/review"
  echo "Saved the entire integration, including unresolved edits, in $saved/review. Resume with just publish-resume ${saved##*/}."
  exit
fi
cd "$review"

if [[ "$action" == resolve ]]; then
  path=${1:?supply a conflicted path}
  choice=${2:?choose shared, local, manual or later}
  git ls-files -u -- ":(literal)$path" | grep . >/dev/null || die "No unresolved conflict at $path"
  case "$choice" in
    later) echo "Both versions are preserved in $review."; exit ;;
    manual) echo "Edit $review/$path, then git -C '$review' add the resolved path."; exit ;;
    host/*|role/*|user/jsm|base)
      case "$path" in roles/*.packages|base/apps.packages|users/jsm/apps.packages|hosts/*/packages) ;;
        *) die "Only package additions can be moved into another scope." ;;
      esac
      dest=$(bash lib/edit-packages.sh path unused "$choice")
      [[ "$dest" != "$path" && -z "$(git ls-files -u -- "$dest")" ]] || die "Choose a different, uncontested scope."
      # A scoped package list can add an item to the shared configuration.
      # Deleting an inherited package needs its owning module.
      names() {
        if git cat-file -e ":$1:$path" 2>/dev/null; then
          git show ":$1:$path" | awk '{sub(/#.*/, ""); if (NF) print $1}' | LC_ALL=C sort -u
        fi
      }
      names 1 > "$state/base-packages"
      names 2 > "$state/local-packages"
      names 3 > "$state/shared-packages"
      removed=$(LC_ALL=C comm -23 "$state/base-packages" "$state/local-packages")
      [[ -z "$removed" ]] || die "Resolve local removals in the owning scope."
      additions=$(LC_ALL=C comm -23 "$state/local-packages" "$state/base-packages" | LC_ALL=C comm -23 - "$state/shared-packages")
      [[ -n "$additions" ]] || die "There are no local package additions to move."
      while IFS= read -r name; do bash lib/edit-packages.sh add "$name" "$choice"; done <<< "$additions"
      git add -- "$dest"
      stage=3; side=--theirs ;;
    local) stage=2; side=--ours ;;
    shared) stage=3; side=--theirs ;;
    *) die "Choose shared, local, a package scope, manual or later." ;;
  esac
  if git cat-file -e ":$stage:$path" 2>/dev/null; then
    git --literal-pathspecs checkout "$side" -- "$path"
    git --literal-pathspecs add -- "$path"
  else
    git --literal-pathspecs rm -- "$path"
  fi
  exit
fi

conflicts() {
  git diff --name-only --diff-filter=U
  die "Publication paused in $review. Use just resolve PATH shared|local|manual|later, then just publish-continue."
}
if git rev-parse -q --verify MERGE_HEAD >/dev/null; then
  [[ -z "$(git ls-files -u)" ]] || conflicts
  git commit --no-edit
fi
[[ -z "$(git status --porcelain)" ]] || die "Review and commit pending edits in $review first."
base=""
if git ls-remote --exit-code --heads origin "$ref" >/dev/null; then
  git fetch --no-tags origin "+$ref:refs/nixos/publication-base"
  base=$(git rev-parse refs/nixos/publication-base)
  git merge --no-edit "$base" || conflicts
else
  [[ $? == 2 ]] || die "Cannot read the published branch."
fi
candidate=$(git rev-parse HEAD)
validate "$candidate" "${1:-}"
echo "Validated $candidate"
if [[ -n "$base" ]]; then git diff --stat "$base" "$candidate"; else git show --stat --oneline HEAD; fi
if [[ "$base" != "$candidate" ]]; then
  read -r -p "Publish this revision? [y/N] " answer
  [[ "$answer" == y || "$answer" == Y ]] || die "Deferred. Use just publish-continue to resume."
  advance "$base" "$candidate" || die "Publication failed. Use just publish-continue to integrate and revalidate."
fi
cd "$state"
git -C "$review" worktree remove "$review"
