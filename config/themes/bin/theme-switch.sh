#!/bin/bash
# theme-switch.sh — dispatcher de temas por sesión (i3/X11 vs SwayFX/Wayland).
# Mantiene intacto el flujo X11 y agrega los applyers Wayland.

THEMES_DIR="$HOME/.config/themes"
CURRENT_LINK="$THEMES_DIR/current/theme"
THEME_NAME="$1"

if [ -z "$THEME_NAME" ]; then
    echo "Uso: theme-switch.sh <nombre-del-tema>"
    echo "Temas disponibles:"
    ls -1 "$THEMES_DIR/themes/"
    exit 1
fi

THEME_DIR="$THEMES_DIR/themes/$THEME_NAME"

if [ ! -d "$THEME_DIR" ]; then
    notify-send -u critical "Theme Switcher" "Tema '$THEME_NAME' no encontrado"
    exit 1
fi

# Evita que el indicador de PowerSaver bloquee los applyers
rm -f "$THEMES_DIR/state/powersaver_active"

# Actualizar symlink
rm -f "$CURRENT_LINK"
ln -s "$THEME_DIR" "$CURRENT_LINK"

if [ "${XDG_SESSION_TYPE:-}" = "wayland" ] || [ -n "${SWAYSOCK:-}" ]; then
    APPLYER_DIR="$THEMES_DIR/applyers-wayland"
    APPS=(
        "apply-wallpaper.sh"
        "apply-waybar.sh"
        "apply-swaync.sh"
        "apply-gtklock.sh"
        "apply-fuzzel.sh"
        "apply-wofi.sh"
        "apply-sway.sh"
    )
else
    APPLYER_DIR="$THEMES_DIR/applyers"
    APPS=(
        "apply-wallpaper.sh"
        "apply-lockscreen.sh"
        "apply-polybar.sh"
        "apply-picom.sh"
        "apply-dunst.sh"
        "apply-rofi.sh"
        "apply-conky.sh"
        "apply-i3.sh"
    )
fi

for app in "${APPS[@]}"; do
    APPLYER="$APPLYER_DIR/$app"
    if [ -f "$APPLYER" ]; then
        if [ "$app" = "apply-lockscreen.sh" ]; then
            bash "$APPLYER" "$THEME_DIR" >/dev/null 2>&1 &
        else
            bash "$APPLYER" "$THEME_DIR"
        fi
    fi
done

# Applyers compartidos (funcionan igual en X11 y Wayland)
bash "$THEMES_DIR/applyers/apply-gtk.sh" "$THEME_DIR" 2>/dev/null
bash "$THEMES_DIR/applyers/apply-alacritty.sh" "$THEME_DIR" 2>/dev/null
bash "$THEMES_DIR/applyers/apply-btop.sh" "$THEME_DIR" 2>/dev/null
bash "$THEMES_DIR/applyers/apply-cava.sh" "$THEME_DIR" 2>/dev/null
bash "$THEMES_DIR/applyers/apply-opencode.sh" "$THEME_DIR" 2>/dev/null
bash "$THEMES_DIR/applyers/apply-nvim.sh" "$THEME_DIR" 2>/dev/null

timeout 2 notify-send -i preferences-desktop-theme "Theme Switcher" "Tema cambiado a: ${THEME_NAME^}" >/dev/null 2>&1 || true
