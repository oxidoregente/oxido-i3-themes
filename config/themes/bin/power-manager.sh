#!/bin/bash
# power-manager.sh — aplica la política de bloqueo/apagado de oxido-i3-themes.
# Fuente de verdad: ~/.config/themes/power.conf
# Uso: power-manager.sh {start|reload|stop|ensure|status}
#
# - start:  arranca xautolock con la configuración actual (se usa al iniciar sesión).
# - reload: respeta el estado de idle-guard (audio/fullscreen) antes de arrancar.
# - stop:   detiene xautolock (lo usa idle-guard cuando hay audio/fullscreen).
# - ensure: crea power.conf si no existe.
# - status: muestra los valores efectivos.
set -u

THEMES_DIR="$HOME/.config/themes"
CONF="$THEMES_DIR/power.conf"
STATE_DIR="$THEMES_DIR/state"
IDLE_STATE="/tmp/idle-guard.state"
LOCKER="$THEMES_DIR/bin/lock.sh"

mkdir -p "$STATE_DIR"

ensure_conf() {
    [ -f "$CONF" ] && return 0
    cat > "$CONF" <<'EOF'
# oxido-i3-themes — política de bloqueo y apagado
# Minutos de inactividad antes de bloquear (0 = desactivado)
LOCK_TIMEOUT_MIN=8
# Segundos después de bloquear para apagar la pantalla (0 = nunca)
SCREEN_OFF_DELAY=30
EOF
}

load_conf() {
    ensure_conf
    LOCK_TIMEOUT_MIN=$(grep -E '^LOCK_TIMEOUT_MIN=' "$CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
    SCREEN_OFF_DELAY=$(grep -E '^SCREEN_OFF_DELAY=' "$CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
    case "$LOCK_TIMEOUT_MIN" in ''|*[!0-9]*) LOCK_TIMEOUT_MIN=8 ;; esac
    case "$SCREEN_OFF_DELAY" in ''|*[!0-9]*) SCREEN_OFF_DELAY=30 ;; esac
}

xautolock_pid() {
    pgrep -x xautolock 2>/dev/null | head -1
}

stop_xautolock() {
    pkill -x xautolock 2>/dev/null || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        pgrep -x xautolock >/dev/null 2>&1 || return 0
        sleep 0.1
    done
    pkill -9 -x xautolock 2>/dev/null || true
}

apply_dpms() {
    # El apagado de pantalla lo controla lock.sh después de bloquear.
    # Desactivamos el timer automático de X para que no apague antes de tiempo.
    xset s off 2>/dev/null || true
    xset dpms 0 0 0 2>/dev/null || true
}

start_xautolock() {
    apply_dpms

    if [ "$LOCK_TIMEOUT_MIN" -le 0 ] 2>/dev/null; then
        stop_xautolock
        return 0
    fi

    if [ ! -x "$LOCKER" ]; then
        echo "power-manager: no existe $LOCKER" >&2
        return 1
    fi

    stop_xautolock
    xautolock -time "$LOCK_TIMEOUT_MIN" -locker "$LOCKER" -detectsleep >/dev/null 2>&1 &
    disown 2>/dev/null || true
}

case "${1:-start}" in
    start)
        load_conf
        start_xautolock
        echo "enabled" > "$IDLE_STATE"
        ;;
    reload)
        load_conf
        apply_dpms
        if [ "$(cat "$IDLE_STATE" 2>/dev/null)" = "disabled" ]; then
            stop_xautolock
        else
            start_xautolock
            echo "enabled" > "$IDLE_STATE"
        fi
        ;;
    stop)
        stop_xautolock
        echo "disabled" > "$IDLE_STATE"
        ;;
    ensure)
        ensure_conf
        ;;
    status)
        load_conf
        printf 'LOCK_TIMEOUT_MIN=%s\nSCREEN_OFF_DELAY=%s\nXAUTOLOCK_PID=%s\nIDLE_STATE=%s\n' \
            "$LOCK_TIMEOUT_MIN" "$SCREEN_OFF_DELAY" "$(xautolock_pid)" "$(cat "$IDLE_STATE" 2>/dev/null)"
        ;;
    *)
        echo "Uso: $0 {start|reload|stop|ensure|status}" >&2
        exit 2
        ;;
esac
