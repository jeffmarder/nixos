# Capture only the two declared boolean preferences. Missing keys keep their
# declaration; defaults and session data are never inferred from a KDE dump.
set -euo pipefail
file=users/jsm/plasma-preferences.json
tmp=$(mktemp "$file.XXXXXX")
trap 'rm -f "$tmp"' EXIT
values=$(cat "$file")
for pair in dolphinrc:RememberOpenedTabs krunnerrc:RetainPriorSearch; do
  key=${pair#*:}
  value=$(kreadconfig6 --file "${pair%:*}" --group General --key "$key" --default missing)
  case "$value" in
    missing) continue ;;
    true|false) values=$(jq --arg key "$key" --argjson val "$value" '.[$key] = $val' <<< "$values") ;;
    *) echo "Unexpected boolean for $key" >&2; exit 1 ;;
  esac
done
printf '%s\n' "$values" > "$tmp"
mv "$tmp" "$file"
git diff -- "$file"
