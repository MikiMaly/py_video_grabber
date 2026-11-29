#!/bin/sh
# Aktualizace yt-dlp ve venv (weby se mění, starý yt-dlp přestane stahovat).
# Službu restartuje jen když je nová verze a nic se zrovna nestahuje; jinak to
# zkusí při dalším běhu časovače. Fronta restart přežije.
set -eu
VENV=/opt/uvd/venv
RUNNING=/var/lib/uvd/ytdlp-running-version

ver() { "$VENV/bin/python" -c 'from yt_dlp.version import __version__; print(__version__)'; }

"$VENV/bin/pip" install -q --disable-pip-version-check -U "yt-dlp[default]"
new=$(ver)
old=$(cat "$RUNNING" 2>/dev/null || echo "")
[ "$new" = "$old" ] && exit 0

active=$(curl -fsS --max-time 5 http://127.0.0.1:8080/api/state \
  | "$VENV/bin/python" -c 'import json,sys; print(json.load(sys.stdin)["stats"]["active"])' 2>/dev/null || echo 0)
if [ "$active" = "0" ]; then
  systemctl restart uvd.service
  echo "$new" > "$RUNNING"
  echo "yt-dlp $old -> $new, služba restartována"
else
  echo "yt-dlp $new nainstalován, restart odložen (běží $active stahování)"
fi
