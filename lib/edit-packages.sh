# just add|remove NAME SCOPE: edit one package list (one nixpkgs name per
# line, read by lib/read-packages.nix). Only edits: just try/switch apply it.
set -euo pipefail
action=$1 name=$2 scope=$3
die() { echo "$*" >&2; exit 2; }
[[ "$name" =~ ^[a-zA-Z0-9_+-]+(\.[a-zA-Z0-9_+-]+)*$ ]] || die "Invalid package name: $name"
lists=""
for list in roles/*.packages; do lists+="role/$(basename "$list" .packages) "; done
case "$scope" in
  base) file=base/apps.packages ;;
  user/jsm) file=users/jsm/apps.packages ;;
  role/*)
    file="roles/${scope#role/}.packages"
    [[ "$scope" =~ ^role/[a-z0-9-]+$ && -f "$file" ]] || die "No package list for $scope. Roles with one: $lists" ;;
  host/*)
    host=${scope#host/}
    [[ "$host" =~ ^[a-z0-9-]+$ && -f "hosts/$host/default.nix" ]] || die "Unknown host: $host"
    file="hosts/$host/packages" ;;
  *) die "Choose base, user/jsm, host/NAME or one of: $lists" ;;
esac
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
    [[ -f "$file" ]] || die "$scope has no package list."
    awk -v n="$name" '{line=$0; sub(/#.*/, ""); if ($1 == n) found=1; else print line} END {exit !found}' "$file" > "$tmp" ||
      { echo "$name is not listed in $scope." >&2; exit 1; } ;;
  *) exit 2 ;;
esac
mv -T "$tmp" "$file"
git add --intent-to-add -- "$file"
echo "Edited $file. Other scopes may also supply $name. Inspect with just has $name."
