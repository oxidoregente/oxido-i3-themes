#!/bin/bash
# idle-guard.sh — Suspende bloqueo/apagado automático mientras haya audio activo
# o una ventana en pantalla completa (video, llamadas, música, juegos).
# Cada 15 s comprueba: audio (PipeWire) y fullscreen (i3 tree).
# Estado: /tmp/idle-guard.state = "enabled" | "disabled"
#
# La política de tiempos vive en ~/.config/themes/power.conf y la aplica
# power-manager.sh. Este script solo la pausa o la reanuda.
set -u

LOCKFILE="/tmp/idle-guard.lock"
STATE_FILE="/tmp/idle-guard.state"
INTERVAL=15
POWER_MANAGER="$HOME/.config/themes/bin/power-manager.sh"

lockfile_clean() {
    if [ -d "$LOCKFILE" ]; then
        LOCK_PID=$(cat "$LOCKFILE/pid" 2>/dev/null || echo 0)
        if [ "$LOCK_PID" -gt 0 ] 2>/dev/null && kill -0 "$LOCK_PID" 2>/dev/null; then
            exit 0
        fi
        rm -rf "$LOCKFILE"
    fi
}

lockfile_create() {
    lockfile_clean
    mkdir "$LOCKFILE" 2>/dev/null || exit 0
    echo "$$" > "$LOCKFILE/pid"
}

lockfile_create
trap 'rm -rf "$LOCKFILE"' EXIT

audio_active() {
    pw-dump 2>/dev/null | /usr/bin/python3 -c '
import sys, json
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(1)
for o in data:
    if o.get("type") != "PipeWire:Interface:Node":
        continue
    props = o.get("info", {}).get("props", {})
    if props.get("media.class") == "Stream/Output/Audio" and o.get("info", {}).get("state") == "running":
        sys.exit(0)
sys.exit(1)
'
}

fullscreen_active() {
    i3-msg -t get_tree 2>/dev/null | /usr/bin/python3 -c '
import sys, json
try:
    t = json.load(sys.stdin)
except Exception:
    sys.exit(1)
def f(n):
    if n.get("fullscreen_mode", 0) == 1 and n.get("type") in ("con", "floating_con"):
        return True
    return any(f(c) for c in n.get("nodes", []) + n.get("floating_nodes", []))
sys.exit(0 if f(t) else 1)
'
}

disable() {
    bash "$POWER_MANAGER" stop 2>/dev/null || true
    echo "disabled" > "$STATE_FILE"
}

enable() {
    bash "$POWER_MANAGER" start 2>/dev/null || true
    echo "enabled" > "$STATE_FILE"
}

lock_active() {
    pgrep -x i3lock-color >/dev/null 2>&1 || pgrep -x i3lock >/dev/null 2>&1
}

# Al arrancar, reconcilia procesos y estado (por si /tmp quedó de otra sesión).
if lock_active; then
    STATE="locked"
elif audio_active || fullscreen_active; then
    disable
    STATE="disabled"
else
    enable
    STATE="enabled"
fi

while true; do
    if lock_active; then
        # No tocar DPMS/xautolock mientras la pantalla está bloqueada.
        STATE="locked"
    elif audio_active || fullscreen_active; then
        if [ "$STATE" != "disabled" ]; then
            disable
            STATE="disabled"
        fi
    else
        if [ "$STATE" != "enabled" ]; then
            enable
            STATE="enabled"
        fi
    fi
    sleep "$INTERVAL"
done
