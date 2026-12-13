#!/bin/bash
# ⚡  Power settings: PowerSaver, autolock, screen-off, lid
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$SCRIPT_DIR"
[ -f "$SCRIPT_DIR/../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../scripts/rofi-builder.sh"
[ -f "$SCRIPT_DIR/../../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../../scripts/rofi-builder.sh"

THEMES_BIN="$(cd "$DIR/../bin" 2>/dev/null && pwd || echo "$HOME/.config/themes/bin")"

PW_SAVER="$HOME/.config/themes/state/powersaver_active"
POWER_CONF="$HOME/.config/themes/power.conf"
bash "$HOME/.config/themes/bin/power-manager.sh" ensure >/dev/null 2>&1 || true

CURRENT_LID=$(grep "^HandleLidSwitch" /etc/systemd/logind.conf.d/lid-override.conf 2>/dev/null | cut -d= -f2)
[ -z "$CURRENT_LID" ] && CURRENT_LID=$(grep "^HandleLidSwitch=" /etc/systemd/logind.conf 2>/dev/null | cut -d= -f2)
[ -z "$CURRENT_LID" ] && CURRENT_LID="suspend"

CURRENT_LOCK=$(grep -E '^LOCK_TIMEOUT_MIN=' "$POWER_CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
[ -z "$CURRENT_LOCK" ] && CURRENT_LOCK=8
if [ "$CURRENT_LOCK" = "0" ]; then
    LOCK_LABEL="Desactivado"
else
    LOCK_LABEL="${CURRENT_LOCK} min"
fi

CURRENT_OFF=$(grep -E '^SCREEN_OFF_DELAY=' "$POWER_CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
[ -z "$CURRENT_OFF" ] && CURRENT_OFF=30
if [ "$CURRENT_OFF" = "0" ]; then
    OFF_LABEL="Nunca"
elif [ "$CURRENT_OFF" -lt 60 ] 2>/dev/null; then
    OFF_LABEL="${CURRENT_OFF} s"
else
    OFF_LABEL="$((CURRENT_OFF / 60)) min"
fi

ps_status() {
    if [ -f "$PW_SAVER" ]; then echo "$L_BAT_ACTIVE"; else echo "OFF"; fi
}

SCREEN_OFF_LABEL="${L_SCREEN_OFF:-💤  Apagar pantalla tras bloquear}"

while true; do
    choice=$(cat <<EOF | rofi -dmenu -p "$L_POWER" -theme-str "$ROFI_THEME_MAIN" -i
$L_PS: $(ps_status)
$L_POWER_PROFILE: $(bash "$HOME/.config/themes/scripts/set-power-profile.sh" get 2>/dev/null || echo "—") ▸
$L_AUTOLOCK: ${LOCK_LABEL} ▸
${SCREEN_OFF_LABEL}: ${OFF_LABEL} ▸
$L_LID: ${CURRENT_LID} ▸
$L_BACK
EOF
    )
    case "$choice" in
        *"$L_PS"*)
            ~/.config/themes/scripts/toggle-powersaver.sh ;;
        *"$L_POWER_PROFILE"*)
            exec "$DIR/power-profile.sh" "$DIR/power.sh" ;;
        *"$L_AUTOLOCK"*)
            exec "$DIR/autolock.sh" "$DIR/power.sh" ;;
        *"$SCREEN_OFF_LABEL"*)
            exec "$DIR/dpms.sh" "$DIR/power.sh" ;;
        *"$L_LID"*)
            exec "$DIR/lid.sh" "$DIR/power.sh" ;;
        *"$L_BACK"*)
            exec "$THEMES_BIN/rofi-settings.sh" ;;
        *) exec ~/.config/themes/bin/rofi-settings.sh ;;
    esac
done
