#!/bin/bash
# apply-lockscreen.sh — fondo de bloqueo difuminado y tarjeta glass opcional.
# Uso: apply-lockscreen.sh [ruta-al-tema]
# Salida: ~/.cache/lockscreen/background.png
set -u

THEME_DIR="${1:-$(readlink -f "$HOME/.config/themes/current/theme" 2>/dev/null)}"
[ -d "${THEME_DIR:-}" ] || exit 1

CONF="$HOME/.config/themes/lockscreen.conf"
STYLE=$(grep -E '^STYLE=' "$CONF" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d '[:space:]')
[ -z "$STYLE" ] && STYLE=glass

COLORS="$THEME_DIR/polybar/colors.ini"
[ -f "$COLORS" ] || COLORS="$THEME_DIR/polybar/config.ini"

get_color() {
    local key="$1" fallback="$2" val
    val=$(grep -E "^[[:space:]]*${key}[[:space:]]*=" "$COLORS" 2>/dev/null | head -1 | cut -d= -f2- | tr -d ' "#\r')
    [ -n "$val" ] && echo "$val" || echo "$fallback"
}

norm_hex() {
    local c="$1"
    c="${c#\#}"
    c="${c:0:6}"
    if [ "${#c}" -eq 3 ]; then
        c="${c:0:1}${c:0:1}${c:1:1}${c:1:1}${c:2:1}${c:2:1}"
    fi
    echo "$c"
}

hex_rgb() {
    local h="$1"
    [ "${#h}" -eq 6 ] || { echo "0,0,0"; return; }
    printf '%d,%d,%d' "0x${h:0:2}" "0x${h:2:2}" "0x${h:4:2}"
}

BG=$(norm_hex "$(get_color background 05182e)")
BGA=$(norm_hex "$(get_color background-alt 435162)")
FG=$(norm_hex "$(get_color foreground f6dcac)")
PRIMARY=$(norm_hex "$(get_color primary faa968)")
SECONDARY=$(norm_hex "$(get_color secondary 8cbfb8)")

SRC="$THEME_DIR/unlock.png"
if [ ! -f "$SRC" ]; then
    SRC=$(find "$THEME_DIR/backgrounds" -maxdepth 1 -type f \
        \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.jpeg' -o -iname '*.webp' \) \
        2>/dev/null | head -1)
fi
[ -f "${SRC:-}" ] || exit 0

CACHE_DIR="$HOME/.cache/lockscreen"
mkdir -p "$CACHE_DIR"
OUT="$CACHE_DIR/background.png"
BASE="$CACHE_DIR/base.png"
CANVAS="$CACHE_DIR/canvas.png"
SHADOW="$CACHE_DIR/shadow.png"

SCREEN_W=1920
SCREEN_H=1080
if command -v xdpyinfo >/dev/null 2>&1 && [ -n "${DISPLAY:-}" ]; then
    DIM=$(xdpyinfo 2>/dev/null | awk '/dimensions:/ {print $2; exit}')
    case "$DIM" in
        *x*)
            SCREEN_W=${DIM%x*}
            SCREEN_H=${DIM#*x}
            ;;
    esac
fi
case "$SCREEN_W" in ''|*[!0-9]*) SCREEN_W=1920 ;; esac
case "$SCREEN_H" in ''|*[!0-9]*) SCREEN_H=1080 ;; esac

if command -v convert >/dev/null 2>&1; then
    convert "$SRC" \
        -resize "${SCREEN_W}x${SCREEN_H}^" -gravity center -extent "${SCREEN_W}x${SCREEN_H}" \
        -blur 0x14 -brightness-contrast -18x0 \
        -fill black -colorize 18% \
        "$BASE" 2>/dev/null || cp "$SRC" "$BASE"
else
    cp "$SRC" "$BASE"
fi

if [ "$STYLE" = "glass" ] && command -v convert >/dev/null 2>&1; then
    CARD_W=480
    CARD_H=195
    CARD_X=$(( (SCREEN_W - CARD_W) / 2 ))
    CARD_Y=$(( SCREEN_H / 2 - 40 ))
    FIELD_W=360
    FIELD_H=50
    FIELD_X=$(( (SCREEN_W - FIELD_W) / 2 ))
    FIELD_Y=$(( CARD_Y + 50 ))
    LABEL_Y=$(( CARD_Y + 38 ))
    PILL_W=130
    PILL_H=30
    PILL_X=$(( CARD_X + CARD_W - 34 - PILL_W ))
    PILL_Y=$(( CARD_Y + CARD_H - 28 - PILL_H ))

    convert -size "${SCREEN_W}x${SCREEN_H}" xc:none \
        -fill "rgba(0,0,0,0.55)" \
        -draw "roundrectangle $((CARD_X + 5)),$((CARD_Y + 12)) $((CARD_X + CARD_W + 5)),$((CARD_Y + CARD_H + 12)) 24,24" \
        -blur 0x18 "$SHADOW" 2>/dev/null || true

    if [ -f "$SHADOW" ]; then
        convert "$BASE" "$SHADOW" -compose over -composite "$CANVAS" 2>/dev/null || cp "$BASE" "$CANVAS"
    else
        cp "$BASE" "$CANVAS"
    fi

    FONT=$(fc-match -f '%{file}' 'JetBrainsMono Nerd Font Mono' 2>/dev/null | head -1)
    [ -n "$FONT" ] || FONT="DejaVu-Sans"

    convert "$CANVAS" \
        -fill "rgba($(hex_rgb "$BG"),0.72)" \
        -stroke "rgba($(hex_rgb "$PRIMARY"),0.55)" -strokewidth 1.5 \
        -draw "roundrectangle $CARD_X,$CARD_Y $((CARD_X + CARD_W)),$((CARD_Y + CARD_H)) 22,22" \
        -fill "rgba($(hex_rgb "$BGA"),0.85)" \
        -stroke "rgba($(hex_rgb "$PRIMARY"),0.35)" -strokewidth 1 \
        -draw "roundrectangle $FIELD_X,$FIELD_Y $((FIELD_X + FIELD_W)),$((FIELD_Y + FIELD_H)) 12,12" \
        -fill "rgba($(hex_rgb "$PRIMARY"),0.90)" \
        -stroke "rgba($(hex_rgb "$PRIMARY"),0.90)" -strokewidth 1 \
        -draw "roundrectangle $PILL_X,$PILL_Y $((PILL_X + PILL_W)),$((PILL_Y + PILL_H)) 10,10" \
        -stroke none \
        -gravity northwest \
        -font "$FONT" -fill "#$SECONDARY" -pointsize 13 \
        -annotate "+${FIELD_X}+${LABEL_Y}" "Contraseña" \
        -font "$FONT" -fill "#$BG" -pointsize 12 \
        -annotate "+$((PILL_X + 49))+$((PILL_Y + 9))" "Enter" \
        "$OUT" 2>/dev/null || cp "$CANVAS" "$OUT"
else
    cp "$BASE" "$OUT"
fi

# Compatibilidad con el flujo anterior de lock.png
LOCK_DIR="$HOME/.config/themes/current/lock"
mkdir -p "$LOCK_DIR"
cp "$OUT" "$LOCK_DIR/lock.png" 2>/dev/null || true
