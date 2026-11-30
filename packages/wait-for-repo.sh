# Usage: wait-for-repo [REPO]   (Vorta provides REPO as $repo_url)
url="${1:-${repo_url:-}}"
timeout="${WAIT_FOR_REPO_TIMEOUT:-120}"
if [ -z "$url" ]; then
  echo "wait-for-repo: no repo given (run it from Vorta, or pass the repo URL)" >&2
  exit 1
fi

host="" port=22 path=""
case "$url" in
  ssh://*)
    rest="${url#ssh://}"; rest="${rest#*@}"; hostport="${rest%%/*}"
    host="${hostport%%:*}"
    if [ "$hostport" != "$host" ]; then port="${hostport##*:}"; fi ;;
  /*) path="$url" ;;
  *:*) rest="${url#*@}"; host="${rest%%:*}" ;;
  *) exit 0 ;;
esac

end=$(( $(date +%s) + timeout ))
while [ "$(date +%s)" -lt "$end" ]; do
  if [ -n "$path" ]; then
    [ -e "$path" ] && exit 0
  else
    nc -z -w 3 "$host" "$port" 2>/dev/null && exit 0
  fi
  sleep 3
done
echo "wait-for-repo: $url not reachable after ${timeout}s" >&2
exit 1
