#!/bin/bash
# 💤  Apagar pantalla después de bloquear (segundos)
BACK_TO="${1:-$HOME/.config/themes/bin/rofi-settings.sh}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$SCRIPT_DIR/../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../scripts/rofi-builder.sh"
[ -f "$SCRIPT_DIR/../../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../../scripts/rofi-builder.sh"

CONF="$HOME/.config/themes/power.conf"
bash "$HOME/.config/themes/bin/power-manager.sh" ensure >/dev/null 2>&1 || true

CURRENT=$(grep -E '^SCREEN_OFF_DELAY=' "$CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
[ -z "$CURRENT" ] && CURRENT=30
if [ "$CURRENT" = "0" ]; then
    CURRENT_LABEL="Nunca"
elif [ "$CURRENT" -lt 60 ] 2>/dev/null; then
    CURRENT_LABEL="${CURRENT}s"
else
    CURRENT_LABEL="$((CURRENT / 60)) min"
fi

choices=$(printf "5 segundos\n10 segundos\n15 segundos\n30 segundos\n1 minuto\n2 minutos\nNunca (no apagar)\n%s\n" "$L_BACK" \
    | rofi -dmenu -p "  💤  Apagar pantalla: ${CURRENT_LABEL}" \
    -theme-str "$ROFI_THEME_SUB" -i)

[ -z "$choices" ] && exec "$BACK_TO"
[[ "$choices" == *"$L_BACK"* ]] && exec "$BACK_TO"

case "$choices" in
    *"Nunca"*) VAL=0; LABEL="Nunca" ;;
    *"2 minutos"*) VAL=120; LABEL="2 min" ;;
    *"1 minuto"*) VAL=60; LABEL="1 min" ;;
    *"30 segundos"*) VAL=30; LABEL="30 s" ;;
    *"15 segundos"*) VAL=15; LABEL="15 s" ;;
    *"10 segundos"*) VAL=10; LABEL="10 s" ;;
    *"5 segundos"*) VAL=5; LABEL="5 s" ;;
    *) exec "$BACK_TO" ;;
esac

if grep -qE '^SCREEN_OFF_DELAY=' "$CONF" 2>/dev/null; then
    sed -i "s/^SCREEN_OFF_DELAY=.*/SCREEN_OFF_DELAY=$VAL/" "$CONF"
else
    printf '\nSCREEN_OFF_DELAY=%s\n' "$VAL" >> "$CONF"
fi

timeout 2 notify-send -u low "💤  Pantalla" "Apagar tras bloquear: $LABEL" >/dev/null 2>&1 || true
exec "$BACK_TO"
