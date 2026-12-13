#!/bin/bash
# 🎨  Estilo de la pantalla de bloqueo: tarjeta glass o anillo clásico.
BACK_TO="${1:-$HOME/.config/themes/scripts/settings/appearance.sh}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$SCRIPT_DIR/../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../scripts/rofi-builder.sh"
[ -f "$SCRIPT_DIR/../../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../../scripts/rofi-builder.sh"

CONF="$HOME/.config/themes/lockscreen.conf"
THEME_DIR=$(readlink -f "$HOME/.config/themes/current/theme" 2>/dev/null)

CURRENT=$(grep -E '^STYLE=' "$CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
[ -z "$CURRENT" ] && CURRENT=glass
case "$CURRENT" in
    ring) CURRENT_LABEL="${L_LOCK_STYLE_RING:-Anillo clásico}" ;;
    *)    CURRENT_LABEL="${L_LOCK_STYLE_GLASS:-Tarjeta glass}" ;;
esac

choice=$(printf '%s\n%s\n%s\n%s\n' \
    "${L_LOCK_STYLE_GLASS:-Tarjeta glass (recomendado)}" \
    "${L_LOCK_STYLE_RING:-Anillo clásico}" \
    "${L_CURRENT:-Actual}: $CURRENT_LABEL" \
    "$L_BACK" | rofi -dmenu -p "  🎨  ${L_LOCK_STYLE:-Estilo de bloqueo}" \
    -theme-str "$ROFI_THEME_SUB" -i)

[ -z "$choice" ] && exec "$BACK_TO"
[[ "$choice" == *"$L_BACK"* ]] && exec "$BACK_TO"
[[ "$choice" == *"$L_CURRENT"* ]] && exec "$BACK_TO"

case "$choice" in
    *"${L_LOCK_STYLE_RING:-Anillo clásico}"*) STYLE=ring ;;
    *) STYLE=glass ;;
esac

if grep -qE '^STYLE=' "$CONF" 2>/dev/null; then
    sed -i "s/^STYLE=.*/STYLE=$STYLE/" "$CONF"
else
    printf '\nSTYLE=%s\n' "$STYLE" >> "$CONF"
fi

if [ -n "$THEME_DIR" ] && [ -d "$THEME_DIR" ]; then
    bash "$HOME/.config/themes/applyers/apply-lockscreen.sh" "$THEME_DIR" >/dev/null 2>&1 || true
fi

LABEL="${L_LOCK_STYLE_GLASS:-Tarjeta glass}"
[ "$STYLE" = "ring" ] && LABEL="${L_LOCK_STYLE_RING:-Anillo clásico}"
timeout 2 notify-send -u low "🔒  ${L_LOCKSCREEN:-Pantalla de bloqueo}" "${L_LOCK_STYLE:-Estilo}: $LABEL" >/dev/null 2>&1 || true
exec "$BACK_TO"
