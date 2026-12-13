#!/bin/bash
# lock.sh — pantalla de bloqueo X11 con i3lock-color.
# Estilo: ~/.config/themes/lockscreen.conf (glass | ring)
# Apagado: ~/.config/themes/power.conf (SCREEN_OFF_DELAY segundos)
set -u

notify_safe() {
    timeout 2 notify-send "$@" >/dev/null 2>&1 || true
}

if ! command -v i3lock-color &>/dev/null; then
    notify_safe -u critical "Lock Screen" "Error: i3lock-color no está instalado"
    exit 1
fi

# Evitar doble instancia (xautolock/xss-lock/manual).
if pgrep -x i3lock-color >/dev/null 2>&1 || pgrep -x i3lock >/dev/null 2>&1; then
    exit 0
fi

mkdir -p "$HOME/.cache/lockscreen"
printf '%s lock.sh: start pid=%s display=%s\n' "$(date '+%F %T')" "$$" "${DISPLAY:-}" >> "$HOME/.cache/lockscreen/lock.log"

THEME_DIR=$(readlink -f "$HOME/.config/themes/current/theme" 2>/dev/null)
[ -d "${THEME_DIR:-}" ] || THEME_DIR="$HOME/.config/themes/themes/retro-82"

POWER_CONF="$HOME/.config/themes/power.conf"
LOCK_CONF="$HOME/.config/themes/lockscreen.conf"

SCREEN_OFF_DELAY=$(grep -E '^SCREEN_OFF_DELAY=' "$POWER_CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
case "$SCREEN_OFF_DELAY" in ''|*[!0-9]*) SCREEN_OFF_DELAY=30 ;; esac

STYLE=$(grep -E '^STYLE=' "$LOCK_CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
[ -z "$STYLE" ] && STYLE=glass

get_color() {
    local key="$1" fallback="$2" val
    val=$(grep -E "^[[:space:]]*${key}[[:space:]]*=" "$THEME_DIR/polybar/colors.ini" 2>/dev/null | head -1 | cut -d= -f2- | tr -d ' "#\r')
    [ -z "$val" ] && val=$(grep -E "^[[:space:]]*${key}[[:space:]]*=" "$THEME_DIR/polybar/config.ini" 2>/dev/null | head -1 | cut -d= -f2- | tr -d ' "#\r')
    echo "${val:-$fallback}"
}

read_hex() {
    local c
    c=$(get_color "$1" "$2")
    c="${c#\#}"
    echo "${c:0:6}"
}

BG=$(read_hex "background" "05182e")
FG=$(read_hex "foreground" "f6dcac")
PRIMARY=$(read_hex "primary" "faa968")
SECONDARY=$(read_hex "secondary" "8cbfb8")
ALERT=$(read_hex "alert" "f85525")
GREEN=$(read_hex "green" "8cbfb8")
DISABLED=$(read_hex "disabled" "435162")

# Fondo generado por apply-lockscreen.sh (se regenera al cambiar tema o estilo)
BG_IMG="$HOME/.cache/lockscreen/background.png"
if [ ! -f "$BG_IMG" ] || [ "$THEME_DIR/unlock.png" -nt "$BG_IMG" ] || [ "$LOCK_CONF" -nt "$BG_IMG" ]; then
    bash "$HOME/.config/themes/applyers/apply-lockscreen.sh" "$THEME_DIR" >/dev/null 2>&1 || true
fi
[ -f "$BG_IMG" ] || BG_IMG="$THEME_DIR/unlock.png"

# Idioma para el formato de fecha
lang=$(grep '^LANG=' "$HOME/.config/themes/lang/active_lang.env" 2>/dev/null | cut -d'"' -f2)
[ -z "$lang" ] && lang="es"
if [ "$lang" = "en" ]; then
    LC_TIME="en_US.utf8"
    DATE_FMT="%A, %B %-d"
else
    LC_TIME="es_VE.utf8"
    DATE_FMT="%A, %-d de %B"
fi

COMMON=(
    -n
    --ignore-empty-password
    --clock
    --force-clock
    --time-str="%H:%M"
    --date-str="$DATE_FMT"
    --time-font="JetBrainsMono Nerd Font Mono"
    --date-font="JetBrainsMono Nerd Font Mono"
    --verif-font="JetBrainsMono Nerd Font Mono"
    --wrong-font="JetBrainsMono Nerd Font Mono"
    --layout-font="JetBrainsMono Nerd Font Mono"
    --time-size=60
    --date-size=20
    --verif-size=13
    --wrong-size=13
    --time-color="${FG}ff"
    --date-color="${SECONDARY}ff"
    --verif-color="${SECONDARY}ff"
    --wrong-color="${ALERT}ff"
    --layout-color="${SECONDARY}ff"
    --modif-color="${ALERT}ff"
    --time-pos="x+w/2:y+h/2-110"
    --date-pos="x+w/2:y+h/2-65"
    --status-pos="x+w/2:y+h/2+125"
    --verif-pos="x+w/2-180:y+h/2+125"
    --wrong-pos="x+w/2-180:y+h/2+125"
    --verif-align=1
    --wrong-align=1
    --layout-pos="x+w/2:y+h/2+155"
    --modif-pos="x+w/2:y+h/2+155"
    --verif-text="Verificando…"
    --wrong-text="Contraseña incorrecta"
    --noinput-text=""
    --pass-media-keys
    --pass-screen-keys
    --pass-power-keys
)

if [ -f "$BG_IMG" ]; then
    IMG_ARGS=(--image "$BG_IMG" --fill)
else
    IMG_ARGS=(-c "${BG}ff")
fi

if [ "$STYLE" = "glass" ]; then
    # La tarjeta está dibujada en el fondo. El indicador es una línea
    # con puntos que aparecen al escribir (feedback de caracteres).
    LC_TIME=$LC_TIME i3lock-color "${COMMON[@]}" \
        --bar-indicator \
        --bar-orientation=horizontal \
        --bar-direction=1 \
        --bar-count=28 \
        --bar-total-width=360 \
        --bar-pos="x+w/2-180:y+h/2+58" \
        --bar-base-width=2 \
        --bar-max-height=7 \
        --bar-step=7 \
        --bar-periodic-step=1 \
        --bar-color="${PRIMARY}35" \
        --keyhl-color="${PRIMARY}ff" \
        --bshl-color="${ALERT}ff" \
        --ringver-color="${GREEN}ff" \
        --ringwrong-color="${ALERT}ff" \
        "${IMG_ARGS[@]}" \
        2>/dev/null &
else
    # Estilo clásico: anillo debajo del reloj/fecha.
    LC_TIME=$LC_TIME i3lock-color "${COMMON[@]}" \
        --indicator \
        --radius=100 \
        --ring-width=5 \
        --line-color="${BG}00" \
        --inside-color="${BG}cc" \
        --ring-color="${PRIMARY}ff" \
        --insidever-color="${GREEN}33" \
        --ringver-color="${GREEN}ff" \
        --insidewrong-color="${ALERT}33" \
        --ringwrong-color="${ALERT}ff" \
        --keyhl-color="${GREEN}ff" \
        --bshl-color="${ALERT}ff" \
        --separator-color="${DISABLED}88" \
        --ind-pos="x+w/2:y+h/2+60" \
        "${IMG_ARGS[@]}" \
        2>/dev/null &
fi

LOCK_PID=$!

# Apagar pantalla mientras está bloqueado.
# Usamos timeout DPMS + un bucle de respaldo que fuerza apagado cuando
# no hay actividad real (evita que el redraw del reloj lo impida).
if [ "$SCREEN_OFF_DELAY" -gt 0 ] 2>/dev/null; then
    mkdir -p "$HOME/.cache/lockscreen"
    printf '%s lock.sh: arm off delay=%s display=%s\n' "$(date '+%F %T')" "$SCREEN_OFF_DELAY" "${DISPLAY:-}" >> "$HOME/.cache/lockscreen/lock.log"
    xset +dpms 2>/dev/null || true
    xset dpms 0 0 "$SCREEN_OFF_DELAY" 2>/dev/null || true
    (
        while kill -0 "$LOCK_PID" 2>/dev/null; do
            sleep 10
            kill -0 "$LOCK_PID" 2>/dev/null || break
            idle_ms=$(xssstate -i 2>/dev/null || echo 0)
            case "$idle_ms" in ''|*[!0-9]*) idle_ms=0 ;; esac
            delay_ms=$(( SCREEN_OFF_DELAY * 1000 ))
            printf '%s lock.sh: tick idle_ms=%s delay_ms=%s\n' "$(date '+%F %T')" "$idle_ms" "$delay_ms" >> "$HOME/.cache/lockscreen/lock.log"
            if [ "$idle_ms" -ge "$delay_ms" ]; then
                xset dpms force off 2>/dev/null || true
                printf '%s lock.sh: force off\n' "$(date '+%F %T')" >> "$HOME/.cache/lockscreen/lock.log"
            fi
        done
    ) &
    OFF_PID=$!
fi

wait "$LOCK_PID"
RC=$?

# Restaurar política DPMS normal (sin apagado automático fuera del lock).
[ -n "${OFF_PID:-}" ] && kill "$OFF_PID" 2>/dev/null || true
xset s off 2>/dev/null || true
xset dpms 0 0 0 2>/dev/null || true

if [ "$RC" -ne 0 ]; then
    mkdir -p "$HOME/.cache/lockscreen"
    printf '%s lock.sh: i3lock-color exit=%s display=%s style=%s\n' "$(date '+%F %T')" "$RC" "${DISPLAY:-}" "$STYLE" >> "$HOME/.cache/lockscreen/lock.log"
fi
exit "$RC"
