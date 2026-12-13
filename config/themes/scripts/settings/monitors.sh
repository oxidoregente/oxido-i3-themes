#!/bin/bash
# 🖥️  Monitor settings
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="$SCRIPT_DIR"
[ -f "$SCRIPT_DIR/../../scripts/rofi-builder.sh" ] && source "$SCRIPT_DIR/../../scripts/rofi-builder.sh"

THEMES_BIN="$(cd "$DIR/../../bin" 2>/dev/null && pwd || echo "$HOME/.config/themes/bin")"
MON="$THEMES_BIN/monitor-manager.sh"

has() { command -v "$1" >/dev/null 2>&1; }

status_line() {
    local outs
    outs=$(xrandr --query | awk '/ connected/{printf "%s%s", (n?", ":""), $1; n=1} END{print ""}')
    echo "${outs:-ninguno}"
}

while true; do
    cur=$(status_line)
    gui_label="${L_MON_GUI:-🖥️  Abrir arandr (GUI)}"
    if ! has arandr; then gui_label="${gui_label}  [no instalado]"; fi
    auto_label="${L_MON_AUTO:-🪄  Detectar automáticamente}"
    if has autorandr; then auto_label="${auto_label} (autorandr)"; else auto_label="${auto_label} (xrandr)"; fi

    choice=$(cat <<EOF | rofi -dmenu -p "${L_MONITORS:-Pantallas}" -theme-str "$ROFI_THEME_MAIN" -i
${L_MON_INFO:-📺  Conectados}: ${cur}
$auto_label
${L_MON_EXTEND_R:-➡️  Extender a la derecha}
${L_MON_EXTEND_L:-⬅️  Extender a la izquierda}
${L_MON_DUP:-🪞  Duplicar}
${L_MON_INT:-💻  Solo pantalla interna}
${L_MON_EXT:-🖥️  Solo monitor externo}
${L_MON_PRIMARY:-⭐  Elegir pantalla principal}
${L_MON_SAVE:-💾  Guardar perfil actual}
${L_MON_PROFILES:-📂  Cargar perfil guardado}
$gui_label
$L_BACK
EOF
)
    case "$choice" in
        *"$L_MON_AUTO"*|*"Detectar automáticamente"*) "$MON" auto ;;
        *"$L_MON_EXTEND_R"*|*"Extender a la derecha"*) "$MON" extend-right ;;
        *"$L_MON_EXTEND_L"*|*"Extender a la izquierda"*) "$MON" extend-left ;;
        *"$L_MON_DUP"*|*"Duplicar"*) "$MON" duplicate ;;
        *"$L_MON_INT"*|*"Solo pantalla interna"*) "$MON" internal ;;
        *"$L_MON_EXT"*|*"Solo monitor externo"*) "$MON" external ;;
        *"$L_MON_PRIMARY"*|*"Elegir pantalla principal"*) "$MON" primary ;;
        *"$L_MON_SAVE"*|*"Guardar perfil actual"*) "$MON" save ;;
        *"$L_MON_PROFILES"*|*"Cargar perfil guardado"*) "$MON" profiles ;;
        *"$L_MON_GUI"*|*"Abrir arandr"*) "$MON" gui ;;
        *"$L_BACK"*) exec "$THEMES_BIN/rofi-settings.sh" ;;
        *) exec "$THEMES_BIN/rofi-settings.sh" ;;
    esac
done
