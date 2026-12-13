#!/bin/bash
THEME_DIR="$1"
POWERSAVER_FLAG="$HOME/.config/themes/state/powersaver_active"

# Transform @include paths relativas a absolutas al copiar
# En runtime: @include "../../../animations/" -> @include "$HOME/.config/themes/animations/"
sed "s|@include \"../../../animations/|@include \"$HOME/.config/themes/animations/|g" \
    "$THEME_DIR/picom/picom.conf" > ~/.config/picom/picom.conf

# Difuminar transparencias (barras, rofi, terminales) en todas las variantes de tema.
if ! grep -qE '^[[:space:]]*blur-background[[:space:]]*=' ~/.config/picom/picom.conf; then
    {
        echo ''
        echo '# oxido-i3-themes: difuminado de superficies transparentes'
        echo 'blur-background = true;'
        echo 'blur-background-frame = true;'
    } >> ~/.config/picom/picom.conf
fi

[ -f "$POWERSAVER_FLAG" ] && exit 0

killall -q picom 2>/dev/null
for _ in $(seq 1 10); do
    pgrep -u $UID -x picom >/dev/null || break
    sleep 0.3
done
picom --config ~/.config/picom/picom.conf &
disown
