#!/bin/bash
# apply-opencode.sh: Aplica el tema de opencode según el tema activo
# Uso: apply-opencode.sh <ruta-al-tema>
#
# OpenCode V2 guarda la selección en ~/.config/opencode/cli.json
# (theme.name). V1 usaba ~/.config/opencode/tui.json; el generador
# mantiene ese fallback si cli.json no existe.

THEME_DIR="${1:-}"
THEMES_DIR="$HOME/.config/themes"
GENERATOR="$THEMES_DIR/bin/opencode_theme.py"

if [ -z "$THEME_DIR" ] || [ ! -d "$THEME_DIR" ]; then
    echo "apply-opencode: falta la ruta del tema" >&2
    exit 1
fi

if [ ! -f "$GENERATOR" ]; then
    echo "apply-opencode: no se encontró $GENERATOR" >&2
    exit 1
fi

exec python3 "$GENERATOR" --theme-dir "$THEME_DIR" --apply
