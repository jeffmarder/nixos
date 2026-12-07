# Just edits a registered list. The normal preview and publish steps validate it.
set -euo pipefail
action=$1 name=$2 scope=$3
[[ "$name" =~ ^[a-zA-Z0-9_+-]+(\.[a-zA-Z0-9_+-]+)*$ ]] || { echo "Invalid package name: $name" >&2; exit 2; }
case "$scope" in
  base) file=base/apps.packages ;;
  role/dev|role/gaming|role/productivity) file="roles/${scope#role/}.packages" ;;
  user/jsm) file=users/jsm/apps.packages ;;
  host/*)
    host=${scope#host/}
    [[ "$host" =~ ^[a-z0-9-]+$ && -f "hosts/$host/default.nix" ]] || { echo "Unknown host: $host" >&2; exit 2; }
    file="hosts/$host/packages" ;;
  *) echo "Choose base, role/dev, role/gaming, role/productivity, user/jsm or host/NAME." >&2; exit 2 ;;
esac
if [[ "$action" == path ]]; then echo "$file"; exit; fi
exec 9>"$(git rev-parse --git-path package-list.lock)"
flock 9
[[ ! -L "$file" ]] || { echo "Refusing a symlinked package list." >&2; exit 1; }
tmp=$(mktemp "${file}.XXXXXX")
trap 'rm -f "$tmp"' EXIT
if [[ -f "$file" ]]; then cp -p -- "$file" "$tmp"; fi
case "$action" in
  add)
    if awk -v n="$name" '{sub(/#.*/, ""); if ($1 == n) found=1} END {exit !found}' "$tmp"; then echo "Already in $scope."; exit; fi
    # Also support hand-edited lists without a trailing newline.
    if [[ -s "$tmp" && -n "$(tail -c1 "$tmp")" ]]; then echo >> "$tmp"; fi
    echo "$name" >> "$tmp" ;;
  remove)
    [[ -f "$file" ]] || { echo "$scope has no package list." >&2; exit 1; }
    awk -v n="$name" '{line=$0; sub(/#.*/, ""); if ($1 == n) found=1; else print line} END {exit !found}' "$file" > "$tmp" ||
      { echo "$name is not listed in $scope." >&2; exit 1; } ;;
  *) exit 2 ;;
esac
mv -T "$tmp" "$file"
git add --intent-to-add -- "$file"
echo "Edited $file. Other scopes may also supply $name. Inspect with just has $name."
