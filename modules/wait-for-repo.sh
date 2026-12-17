host_file="$HOME/.config/personal/backup-host"
if ! read -r host < "$host_file" || [[ -z "$host" || "$host" == -* ]]; then
  echo "wait-for-repo: missing or invalid backup host" >&2
  exit 1
fi

until (( SECONDS >= 120 )); do
  nc -z -w 3 "$host" 22 2>/dev/null && exit 0
  sleep 3
done
exit 1
