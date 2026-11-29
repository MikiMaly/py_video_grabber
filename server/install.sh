#!/bin/bash
# Instalace / aktualizace UVD v serverovém režimu na Debianu 13.
# Spouštět jako root ze zkopírované složky repa:  sudo bash server/install.sh
# Předpoklad: sdílená složka připojená v /srv/uvd s podsložkami videa/ a tmp/,
# vlastník www-data (uid 33). Existující /var/lib/uvd/config.yaml nepřepisuje.
set -euo pipefail
SRC=$(cd "$(dirname "$0")/.." && pwd)

DEBIAN_FRONTEND=noninteractive apt-get install -y -qq python3-venv ffmpeg nodejs curl >/dev/null

# kód a venv patří rootovi → služba (www-data) je nemůže přepsat
install -d -m 755 /opt/uvd /opt/uvd/app
install -m 644 "$SRC"/grabber.py "$SRC"/webapp.py "$SRC"/site_resolvers.py /opt/uvd/app/
install -m 755 "$SRC"/server/update-ytdlp.sh /opt/uvd/update-ytdlp.sh
[ -x /opt/uvd/venv/bin/python ] || python3 -m venv /opt/uvd/venv
/opt/uvd/venv/bin/pip install -q --disable-pip-version-check -U pip
/opt/uvd/venv/bin/pip install -q --disable-pip-version-check -U \
  "yt-dlp[default]" fastapi uvicorn pydantic PyYAML "curl_cffi>=0.10,<0.15"

# data: sticky bit → www-data si vytvoří settings.json a stav fronty, ale
# config.yaml (root) nesmaže ani nepřepíše
install -d -o root -g www-data -m 1770 /var/lib/uvd
install -d -o www-data -g www-data -m 750 /var/lib/uvd/cache
[ -f /var/lib/uvd/config.yaml ] || install -o root -g www-data -m 640 "$SRC"/server/config.yaml /var/lib/uvd/config.yaml

install -m 644 "$SRC"/server/uvd.service "$SRC"/server/uvd-update.service "$SRC"/server/uvd-update.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable -q uvd.service uvd-update.timer
systemctl restart uvd.service
systemctl start uvd-update.timer
/opt/uvd/venv/bin/python -c 'from yt_dlp.version import __version__; print(__version__)' > /var/lib/uvd/ytdlp-running-version

sleep 2
systemctl is-active uvd.service
curl -fsS --max-time 5 -o /dev/null -w "UI: HTTP %{http_code}\n" http://127.0.0.1:8080/
