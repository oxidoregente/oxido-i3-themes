#!/bin/bash
# 🔒  Bloqueo automático por inactividad (minutos)
BACK_TO="${1:-$HOME/.config/themes/bin/rofi-settings.sh}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$SCRIPT_DIR/../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../scripts/rofi-builder.sh"
[ -f "$SCRIPT_DIR/../../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../../scripts/rofi-builder.sh"

CONF="$HOME/.config/themes/power.conf"
bash "$HOME/.config/themes/bin/power-manager.sh" ensure >/dev/null 2>&1 || true

CURRENT=$(grep -E '^LOCK_TIMEOUT_MIN=' "$CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
[ -z "$CURRENT" ] && CURRENT=8
if [ "$CURRENT" = "0" ]; then
    CURRENT_LABEL="Desactivado"
else
    CURRENT_LABEL="${CURRENT} min"
fi

choices=$(printf "1 minuto\n2 minutos\n5 minutos\n8 minutos\n10 minutos\n15 minutos\n30 minutos\nDesactivar\n%s\n" "$L_BACK" \
    | rofi -dmenu -p "  🔒  Bloqueo automático: ${CURRENT_LABEL}" \
    -theme-str "$ROFI_THEME_SUB" -i)

[ -z "$choices" ] && exec "$BACK_TO"
[[ "$choices" == *"$L_BACK"* ]] && exec "$BACK_TO"

case "$choices" in
    *Desactivar*) VAL=0; LABEL="Desactivado" ;;
    *"30 minutos"*) VAL=30; LABEL="30 min" ;;
    *"15 minutos"*) VAL=15; LABEL="15 min" ;;
    *"10 minutos"*) VAL=10; LABEL="10 min" ;;
    *"8 minutos"*) VAL=8; LABEL="8 min" ;;
    *"5 minutos"*) VAL=5; LABEL="5 min" ;;
    *"2 minutos"*) VAL=2; LABEL="2 min" ;;
    *"1 minuto"*) VAL=1; LABEL="1 min" ;;
    *) exec "$BACK_TO" ;;
esac

if grep -qE '^LOCK_TIMEOUT_MIN=' "$CONF" 2>/dev/null; then
    sed -i "s/^LOCK_TIMEOUT_MIN=.*/LOCK_TIMEOUT_MIN=$VAL/" "$CONF"
else
    printf '\nLOCK_TIMEOUT_MIN=%s\n' "$VAL" >> "$CONF"
fi

# Si hay audio/fullscreen, idle-guard mantiene xautolock detenido; al terminar,
# power-manager arranca con el nuevo valor. Si no, se aplica ahora mismo.
bash "$HOME/.config/themes/bin/power-manager.sh" reload >/dev/null 2>&1 || true

timeout 2 notify-send -u low "🔒  Bloqueo automático" "$LABEL de inactividad" >/dev/null 2>&1 || true
exec "$BACK_TO"
