#!/bin/bash
set -euo pipefail
state_dir="$HOME/.local/state/digifly-browser"
mkdir -p "$state_dir"
exec 9>"$state_dir/session.lock"
flock -n 9 || exit 0
exec > >(tee -a "$state_dir/session.log") 2>&1
children=()
cleanup() {
  if (("${#children[@]}")); then
    kill "${children[@]}" 2>/dev/null || true
    wait || true
  fi
}
trap cleanup EXIT
trap 'exit 0' TERM INT
if [[ -n ${DIGIFLY_PERSISTENT_WORKSPACE:-} ]]; then
  for ((i=0; i<60; i++)); do
    [[ -w $(dirname "$DIGIFLY_PERSISTENT_WORKSPACE") ]] && break
    sleep 1
  done
  /usr/local/bin/digifly-prepare-workspace activate
fi
display_size=${DIGIFLY_DISPLAY_SIZE:-1920x1080}
if [[ ! $display_size =~ ^[1-9][0-9]{2,3}x[1-9][0-9]{2,3}$ ]]; then
  printf 'Set DIGIFLY_DISPLAY_SIZE to WIDTHxHEIGHT.\n' >&2
  exit 2
fi
printf 'Starting DigiFly Workstation at %s on display %s, HTTP port 6080\n' "$display_size" "$DISPLAY"
Xvfb "$DISPLAY" -screen 0 "${display_size}x24" -nolisten tcp &
display_pid=$!
children+=("$display_pid")
until xdpyinfo -display "$DISPLAY" >/dev/null 2>&1; do
  kill -0 "$display_pid"
  sleep 0.2
done
openbox &
children+=("$!")
x11vnc -display "$DISPLAY" -listen 127.0.0.1 -rfbport 5900 -forever -shared -nopw -noxdamage &
children+=("$!")
websockify --web /opt/digifly-web 6080 127.0.0.1:5900 &
children+=("$!")
python - <<'PYTHON'
from PySide6.QtCore import QSettings
settings = QSettings("Digifly", "Digifly Workstation")
for key in ("neuron_python", "arbor_python", "bmtk_python"):
    if not settings.contains(key):
        settings.setValue(key, "/opt/digifly-venv/bin/python")
settings.sync()
PYTHON
digifly-workstation &
children+=("$!")
status=0
wait -n "${children[@]}" || status=$?
printf 'A DigiFly desktop process exited with status %d\n' "$status"
exit "$status"
