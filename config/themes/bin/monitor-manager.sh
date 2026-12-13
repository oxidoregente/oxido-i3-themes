#!/bin/bash
# monitor-manager.sh — gestión de monitores para i3/X11 (Linux Mint)
# Acciones: auto|save|profiles|gui|internal|external|duplicate|extend-right|extend-left|primary
set -u

THEMES_DIR="$HOME/.config/themes"
[ -f "$THEMES_DIR/lang/active_lang.env" ] && source "$THEMES_DIR/lang/active_lang.env"
[ -z "${LANG:-}" ] && LANG="es"
[ -f "$THEMES_DIR/lang/${LANG}.sh" ] && source "$THEMES_DIR/lang/${LANG}.sh"

notify() { timeout 2 notify-send "$@" >/dev/null 2>&1 || true; }

has() { command -v "$1" >/dev/null 2>&1; }

connected_outputs() {
    xrandr --query | awk '/ connected/{print $1}'
}

disconnected_outputs() {
    xrandr --query | awk '/ disconnected/{print $1}'
}

primary_output() {
    xrandr --query | awk '/ connected primary/{print $1; exit}'
}

internal_output() {
    xrandr --query | awk '/ connected/{print $1}' | grep -E '^(eDP|LVDS|DSI)' | head -1
}

external_outputs() {
    xrandr --query | awk '/ connected/{print $1}' | grep -Ev '^(eDP|LVDS|DSI)'
}

first_external() {
    external_outputs | head -1
}

pick_profile() {
    has autorandr || { notify "Pantallas" "autorandr no está instalado"; return 1; }
    local profiles
    profiles=$(autorandr --list 2>/dev/null)
    [ -n "$profiles" ] || { notify "Pantallas" "No hay perfiles guardados"; return 1; }
    local choice
    choice=$(printf '%s\n' "$profiles" | rofi -dmenu -i -p "Perfil" -theme "$HOME/.config/rofi/config.rasi" 2>/dev/null)
    [ -n "$choice" ] || return 0
    autorandr --load "$choice" 2>/dev/null && notify "Pantallas" "Perfil aplicado: $choice" || notify "Pantallas" "No se pudo aplicar: $choice"
}

save_profile() {
    has autorandr || { notify "Pantallas" "autorandr no está instalado"; return 1; }
    local name
    name=$(printf '' | rofi -dmenu -p "Nombre del perfil" -theme "$HOME/.config/rofi/config.rasi" 2>/dev/null)
    [ -n "$name" ] || return 0
    # sanitizar
    name=$(echo "$name" | tr ' ' '-' | tr -cd '[:alnum:]._-' )
    [ -n "$name" ] || return 1
    autorandr --save "$name" --force 2>/dev/null && notify "Pantallas" "Perfil guardado: $name" || notify "Pantallas" "No se pudo guardar"
}

auto_detect() {
    if has autorandr; then
        autorandr --change --default default 2>/dev/null || autorandr --change 2>/dev/null || xrandr --auto
    else
        xrandr --auto
    fi
    notify "Pantallas" "Configuración automática aplicada"
}

layout_internal() {
    local int ext
    int=$(internal_output); [ -n "$int" ] || int=$(connected_outputs | head -1)
    [ -n "$int" ] || return 1
    local cmd=(xrandr --output "$int" --primary --auto)
    while IFS= read -r out; do [ -n "$out" ] && cmd+=(--output "$out" --off); done < <(external_outputs)
    "${cmd[@]}" 2>/dev/null
}

layout_external() {
    local ext int
    ext=$(first_external)
    int=$(internal_output)
    if [ -z "$ext" ]; then notify "Pantallas" "No hay monitor externo conectado"; return 1; fi
    local cmd=(xrandr --output "$ext" --primary --auto)
    [ -n "$int" ] && cmd+=(--output "$int" --off)
    "${cmd[@]}" 2>/dev/null
}

layout_duplicate() {
    local int ext
    int=$(internal_output); [ -n "$int" ] || int=$(connected_outputs | head -1)
    ext=$(first_external)
    if [ -z "$ext" ]; then notify "Pantallas" "No hay monitor externo conectado"; return 1; fi
    # usar resolución común: preferir la del interno
    local mode
    mode=$(xrandr --query | awk -v m="$int" '$1==m{f=1;next} f&&/^[[:space:]]+[0-9]/{gsub(/^[[:space:]]+/,""); print $1; exit}')
    [ -n "$mode" ] || mode="1920x1080"
    xrandr --output "$int" --primary --mode "$mode" --output "$ext" --mode "$mode" --same-as "$int" 2>/dev/null \
        || xrandr --output "$int" --primary --auto --output "$ext" --auto --same-as "$int" 2>/dev/null
}

layout_extend() {
    local dir="$1" int ext
    int=$(internal_output); [ -n "$int" ] || int=$(connected_outputs | head -1)
    ext=$(first_external)
    if [ -z "$ext" ]; then notify "Pantallas" "No hay monitor externo conectado"; return 1; fi
    if [ "$dir" = "right" ]; then
        xrandr --output "$int" --primary --auto --output "$ext" --auto --right-of "$int" 2>/dev/null
    else
        xrandr --output "$int" --primary --auto --output "$ext" --auto --left-of "$int" 2>/dev/null
    fi
}

set_primary() {
    local outputs choice
    outputs=$(connected_outputs)
    [ -n "$outputs" ] || return 1
    choice=$(printf '%s\n' "$outputs" | rofi -dmenu -i -p "Principal" -theme "$HOME/.config/rofi/config.rasi" 2>/dev/null)
    [ -n "$choice" ] || return 0
    xrandr --output "$choice" --primary 2>/dev/null && notify "Pantallas" "Principal: $choice"
}

open_gui() {
    if has arandr; then
        arandr >/dev/null 2>&1 &
        disown 2>/dev/null || true
    else
        notify "Pantallas" "arandr no está instalado (sudo apt install arandr)"
    fi
}

case "${1:-}" in
    auto) auto_detect ;;
    save) save_profile ;;
    profiles) pick_profile ;;
    gui) open_gui ;;
    internal) layout_internal ;;
    external) layout_external ;;
    duplicate) layout_duplicate ;;
    extend-right) layout_extend right ;;
    extend-left) layout_extend left ;;
    primary) set_primary ;;
    *) echo "Uso: $0 {auto|save|profiles|gui|internal|external|duplicate|extend-right|extend-left|primary}" >&2; exit 1 ;;
 esac
