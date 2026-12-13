#!/bin/bash
# Toggle PowerSaver Mode — desactiva picom/conky, fondo sólido y polybar mínima.
# oxido-i3-themes
set -u

LOCKFILE="/tmp/powersaver-toggle.lock"
STATE_DIR="$HOME/.config/themes/state"
STATE_FILE="$STATE_DIR/powersaver_active"
PREV_THEME_FILE="$STATE_DIR/powersaver_prev_theme"
PREV_PROFILE_FILE="$STATE_DIR/powersaver_prev_profile"
CURRENT_LINK="$HOME/.config/themes/current/theme"
PS_THEME="$HOME/.config/themes/themes/dracula-powersaver"
DEFAULT_THEME="retro-82"

mkdir -p "$STATE_DIR"

# Source language
[ -f "$HOME/.config/themes/lang/active_lang.env" ] && source "$HOME/.config/themes/lang/active_lang.env"
[ -z "${LANG:-}" ] && LANG="es"
[ -f "$HOME/.config/themes/lang/${LANG}.sh" ] && source "$HOME/.config/themes/lang/${LANG}.sh"

notify() {
    local title="$1" body="$2"
    if pgrep -x dunst >/dev/null 2>&1; then
        timeout 2 dunstify -a "oxido_system" -u low \
            -h string:x-dunst-stack-tag:powersaver -i "" "$title" "$body" >/dev/null 2>&1 || true
    else
        timeout 2 notify-send -u low "$title" "$body" >/dev/null 2>&1 || true
    fi
}

start_notifications() {
    if ! pgrep -x dunst >/dev/null 2>&1; then
        pkill -x dunst 2>/dev/null || true
        sleep 0.2
        dunst >/dev/null 2>&1 9>&- &
        disown 2>/dev/null || true
    fi
}

set_wallpaper() {
    local theme_dir="$1"
    command -v nitrogen &>/dev/null || return 0
    if [ -f "$theme_dir/backgrounds/wallpaper.jpg" ]; then
        nitrogen --set-zoom-fill "$theme_dir/backgrounds/wallpaper.jpg" 2>/dev/null || true
    elif [ -f "$theme_dir/backgrounds/wallpaper.png" ]; then
        nitrogen --set-zoom-fill "$theme_dir/backgrounds/wallpaper.png" 2>/dev/null || true
    else
        convert -size 1920x1080 xc:'#1a1a2e' /tmp/powersaver_bg.png 2>/dev/null || true
        [ -f /tmp/powersaver_bg.png ] && nitrogen --set-zoom-fill /tmp/powersaver_bg.png 2>/dev/null || true
    fi
}

apply_lockscreen() {
    local theme_dir="$1"
    [ -d "$theme_dir" ] || return 0
    bash "$HOME/.config/themes/applyers/apply-lockscreen.sh" "$theme_dir" >/dev/null 2>&1 9>&- &
    disown 2>/dev/null || true
}

kill_compositors() {
    killall -q picom conky 2>/dev/null || true
    local timeout=8
    while [ "$timeout" -gt 0 ] && { pgrep -x picom >/dev/null || pgrep -x conky >/dev/null; }; do
        sleep 0.1
        timeout=$((timeout - 1))
    done
    pgrep -x picom >/dev/null && pkill -9 -x picom 2>/dev/null || true
    pgrep -x conky >/dev/null && pkill -9 -x conky 2>/dev/null || true
}

apply_powersaver_theme() {
    [ -d "$PS_THEME" ] || return 1

    rm -f "$CURRENT_LINK"
    ln -s "$PS_THEME" "$CURRENT_LINK"

    cp "$PS_THEME/polybar/config.ini" "$HOME/.config/polybar/config.ini" 2>/dev/null || true
    cp "$PS_THEME/i3/colors.conf" "$HOME/.config/i3/colors.conf" 2>/dev/null || true
    cp "$PS_THEME/dunst/dunstrc" "$HOME/.config/dunst/dunstrc" 2>/dev/null || true
    cp "$PS_THEME/rofi/config.rasi" "$HOME/.config/rofi/config.rasi" 2>/dev/null || true

    start_notifications
    set_wallpaper "$PS_THEME"
    apply_lockscreen "$PS_THEME"
    ~/.config/polybar/launch.sh 9>&- 2>/dev/null || polybar-msg cmd restart 2>/dev/null || true
}

restore_normal_theme() {
    local orig="$1"
    if [ -z "$orig" ] || [ "$orig" = "dracula-powersaver" ] || [ ! -d "$HOME/.config/themes/themes/$orig" ]; then
        orig="$DEFAULT_THEME"
    fi
    if [ -d "$HOME/.config/themes/themes/$orig" ]; then
        bash "$HOME/.config/themes/bin/theme-switch.sh" "$orig" 9>&-
        return $?
    fi

    # Último recurso: volver a arrancar compositores y barra.
    if command -v picom &>/dev/null; then
        picom --config "$HOME/.config/picom/picom.conf" -b 2>/dev/null 9>&- &
        disown 2>/dev/null || true
    fi
    if [ -f "$HOME/.config/themes/conky-enabled" ]; then
        conky -c "$HOME/.config/conky/conky.conf" 2>/dev/null 9>&- &
        disown 2>/dev/null || true
    fi
    ~/.config/polybar/launch.sh 9>&- 2>/dev/null || polybar-msg cmd restart 2>/dev/null || true
}

# ─── MODO RESTORE (re-aplicar powersaver desde startup) ───
if [ "${1:-}" = "--restore" ]; then
    [ -f "$STATE_FILE" ] || exit 0
    kill_compositors
    apply_powersaver_theme || true
    exit 0
fi

# ─── TOGGLE ───
# El lock se toma solo en el toggle real; --restore no debe competir.
# Los procesos hijos deben cerrar fd 9 (ver 9>&- en dunst/polybar/picom/conky).
exec 9>"$LOCKFILE"
if ! flock -n 9; then
    exit 0
fi

if [ -f "$STATE_FILE" ]; then
    # SALIR DEL MODO AHORRO → restaurar tema original
    rm -f "$STATE_FILE"

    ORIG_THEME=""
    [ -f "$PREV_THEME_FILE" ] && ORIG_THEME=$(cat "$PREV_THEME_FILE")
    rm -f "$PREV_THEME_FILE"

    ORIG_CPU=""
    [ -f "$PREV_PROFILE_FILE" ] && ORIG_CPU=$(cat "$PREV_PROFILE_FILE")
    rm -f "$PREV_PROFILE_FILE"

    restore_normal_theme "$ORIG_THEME" || true

    if [ -n "$ORIG_CPU" ]; then
        bash "$HOME/.config/themes/scripts/set-power-profile.sh" set "$ORIG_CPU" >/dev/null 2>&1 || true
    fi

    notify "PowerSaver" "${L_PS_OFF:-☀ PowerSaver desactivado}"
else
    # ENTRAR EN MODO AHORRO (verificar el tema antes de tocar el estado)
    if [ ! -d "$PS_THEME" ]; then
        notify "PowerSaver" "No se encontró el tema dracula-powersaver"
        exit 1
    fi

    touch "$STATE_FILE"

    # Guardar tema actual antes de cambiarlo
    if [ -L "$CURRENT_LINK" ]; then
        ORIG_THEME_DIR=$(readlink -f "$CURRENT_LINK")
        ORIG_NAME=$(basename "$ORIG_THEME_DIR")
        if [ -d "$HOME/.config/themes/themes/$ORIG_NAME" ] && [ "$ORIG_NAME" != "dracula-powersaver" ]; then
            echo "$ORIG_NAME" > "$PREV_THEME_FILE"
        fi
    fi

    # Guardar perfil de CPU actual y poner ahorro
    bash "$HOME/.config/themes/scripts/set-power-profile.sh" get > "$PREV_PROFILE_FILE" 2>/dev/null || true
    bash "$HOME/.config/themes/scripts/set-power-profile.sh" set power-saver >/dev/null 2>&1 || true

    # Matar picom y conky de forma elegante
    kill_compositors

    # Aplicar tema powersaver (incluye polybar, dunst, wallpaper y lock screen)
    apply_powersaver_theme || true

    notify "PowerSaver" "${L_PS_ON:-🌙 PowerSaver activado}"
fi
