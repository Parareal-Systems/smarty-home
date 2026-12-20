# Copies $FILES from /from (the NAS, read-only) to /to (a folder of Home
# Assistant's /config): at the start, whenever Home Assistant's pod starts
# (its init container touches /to/.started) and every $EVERY seconds.
# Never deletes: an empty folder on the NAS changes nothing.
FROM="${FROM:-/from}"; TO="${TO:-/to}"
trap 'exit 0' TERM INT

sync_files() {
  found=0; copied=0; failed=0
  for f in "$FROM"/$FILES; do
    [ -f "$f" ] || continue
    found=$((found+1)); to="$TO/${f##*/}"
    cmp -s "$f" "$to" && continue
    # Into place only when it is whole: a browser may be loading the old one
    if cp "$f" "$to.new" && cmp -s "$f" "$to.new" && chmod 644 "$to.new" && mv "$to.new" "$to"; then
      copied=$((copied+1)); echo "copied ${f##*/}"
    else
      failed=$((failed+1)); rm -f "$to.new"; echo "could not copy ${f##*/}"
    fi
  done
  echo "$(date '+%F %T') $found files on the NAS, $copied copied, $failed failed"
  [ "$found" -gt 0 ] && [ "$failed" -eq 0 ]
}

last=0; seen=none
while :; do
  now=$(date +%s); started=$(stat -c %Y "$TO/.started" 2>/dev/null || echo none)
  if [ $((now-last)) -ge "$EVERY" ] || [ "$started" != "$seen" ]; then
    # After a failure: again in ten minutes
    if sync_files; then last=$now; seen=$started; else sleep "${RETRY:-600}" & wait $!; fi
  fi
  sleep "${PAUSE:-30}" & wait $!
done
