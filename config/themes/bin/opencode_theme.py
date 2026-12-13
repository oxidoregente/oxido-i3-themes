#!/usr/bin/env python3
"""Genera y aplica temas de OpenCode V2 a partir de una paleta de oxido-i3-themes.

Uso:
    opencode_theme.py --theme-dir ~/.config/themes/themes/nord --apply
    opencode_theme.py --all
    opencode_theme.py --set nord

Los temas se escriben en ~/.config/opencode/themes/<tema>.json con el formato
V2 (base + dark/light). La selección se guarda en cli.json (OpenCode V2) o,
si sólo existe tui.json, en tui.json (OpenCode V1).
"""

from __future__ import annotations

import argparse
import colorsys
import configparser
import json
import os
import re
import sys
import tempfile

DEFAULT_THEMES_DIR = os.path.expanduser("~/.config/themes/themes")
DEFAULT_OPENCODE_DIR = os.path.expanduser("~/.config/opencode")
THEME_SCHEMA = "https://opencode.ai/theme.json"
CLI_SCHEMA = "https://opencode.ai/v2/cli.json"
TUI_SCHEMA = "https://opencode.ai/tui.json"

FALLBACK_PALETTE = {
    "background": "#1a1b26",
    "background-alt": "#16161e",
    "foreground": "#c0caf5",
    "primary": "#7aa2f7",
    "secondary": "#73daca",
    "alert": "#f7768e",
    "disabled": "#565f89",
    "green": "#9ece6a",
    "yellow": "#e0af68",
    "pink": "#bb9af7",
}


# ── Utilidades de color ──────────────────────────────────────────────────────

def clamp(value: float, low: float = 0.0, high: float = 1.0) -> float:
    return max(low, min(high, value))


def hex_to_rgb(value: str) -> tuple[int, int, int]:
    value = value.strip().lstrip("#")
    if len(value) == 3:
        value = "".join(char * 2 for char in value)
    if len(value) == 8:
        value = value[:6]
    if len(value) != 6:
        raise ValueError(f"Color inválido: {value!r}")
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4))


def rgb_to_hex(rgb: tuple[float, float, float]) -> str:
    channels = (max(0, min(255, round(channel))) for channel in rgb)
    return "#{:02x}{:02x}{:02x}".format(*channels)


def blend(first: str, second: str, amount: float) -> str:
    """Mezcla two colores. amount=0 devuelve el primero, amount=1 el segundo."""
    left = hex_to_rgb(first)
    right = hex_to_rgb(second)
    return rgb_to_hex(tuple(a + (b - a) * amount for a, b in zip(left, right)))


def luminance(value: str) -> float:
    red, green, blue = (channel / 255 for channel in hex_to_rgb(value))
    return 0.299 * red + 0.587 * green + 0.114 * blue


def with_lightness(value: str, lightness: float) -> str:
    red, green, blue = (channel / 255 for channel in hex_to_rgb(value))
    hue, _, saturation = colorsys.rgb_to_hls(red, green, blue)
    rgb = colorsys.hls_to_rgb(hue, clamp(lightness), clamp(saturation))
    return rgb_to_hex(tuple(channel * 255 for channel in rgb))


def hue_scale(anchor: str, mode: str) -> dict[str, str]:
    """Genera una escala de 100 a 900 preservando tono y saturación."""
    red, green, blue = (channel / 255 for channel in hex_to_rgb(anchor))
    _, lightness, _ = colorsys.rgb_to_hls(red, green, blue)

    if mode == "dark":
        base = clamp(lightness, 0.38, 0.72)
        targets = [
            base + 0.22, base, base - 0.10, base - 0.19, base - 0.28,
            base - 0.37, base - 0.46, base - 0.54, base - 0.61,
        ]
    else:
        base = clamp(lightness, 0.28, 0.52)
        targets = [
            base - 0.13, base, base + 0.10, base + 0.18, base + 0.26,
            base + 0.33, base + 0.40, base + 0.46, base + 0.51,
        ]

    return {
        str((index + 1) * 100): with_lightness(anchor, target)
        for index, target in enumerate(targets)
    }


def gray_scale(palette: dict[str, str], mode: str) -> dict[str, str]:
    background = palette["background"]
    foreground = palette["foreground"]
    background_alt = palette["background-alt"]

    if mode == "dark":
        return {
            "100": blend(foreground, "#ffffff", 0.55),
            "200": foreground,
            "300": blend(foreground, background, 0.28),
            "400": blend(foreground, background, 0.46),
            "500": blend(background, foreground, 0.28),
            "600": blend(background, foreground, 0.14),
            "700": background_alt,
            "800": background,
            "900": blend(background, "#000000", 0.45),
        }

    return {
        "100": blend(foreground, "#000000", 0.45),
        "200": foreground,
        "300": blend(foreground, background, 0.28),
        "400": blend(foreground, background, 0.50),
        "500": blend(background, foreground, 0.22),
        "600": blend(background, foreground, 0.12),
        "700": background_alt,
        "800": background,
        "900": blend(background, "#ffffff", 0.55),
    }


# ── Paleta y tema OpenCode V2 ────────────────────────────────────────────────

def load_palette(theme_dir: str) -> dict[str, str]:
    """Lee [colors] de polybar/colors.ini (o config.ini como fallback)."""
    palette = dict(FALLBACK_PALETTE)
    candidates = [
        os.path.join(theme_dir, "polybar", "colors.ini"),
        os.path.join(theme_dir, "polybar", "config.ini"),
    ]

    for candidate in candidates:
        if not os.path.isfile(candidate):
            continue

        parser = configparser.ConfigParser(interpolation=None)
        try:
            parser.read(candidate)
        except configparser.Error:
            continue

        if "colors" not in parser:
            continue

        for key, raw_value in parser["colors"].items():
            match = re.search(r"#[0-9a-fA-F]{3,8}\b", raw_value)
            if not match:
                continue
            try:
                hex_to_rgb(match.group(0))
            except ValueError:
                continue
            palette[key] = match.group(0)

        break

    return palette


def build_hues(palette: dict[str, str], mode: str) -> dict:
    orange = blend(palette["yellow"], palette["alert"], 0.35)
    return {
        "gray": gray_scale(palette, mode),
        "red": hue_scale(palette["alert"], mode),
        "orange": hue_scale(orange, mode),
        "yellow": hue_scale(palette["yellow"], mode),
        "green": hue_scale(palette["green"], mode),
        "cyan": hue_scale(palette["secondary"], mode),
        "blue": hue_scale(palette["primary"], mode),
        "purple": hue_scale(palette["pink"], mode),
        "accent": "$hue.purple",
        "interactive": "$hue.blue",
        "neutral": "$hue.gray",
    }


def build_base(palette: dict[str, str]) -> dict:
    scrollbar = blend(palette["foreground"], palette["background"], 0.55)

    return {
        "categorical": ["blue", "purple", "green", "yellow", "red"],
        "text": {
            "base": "$hue.neutral.200",
            "muted": "$hue.neutral.400",
            "action": {
                "primary": {
                    "base": "$text.base",
                    "$disabled": "$hue.neutral.400",
                    "$focused": "$hue.neutral.800",
                    "$selected": "$hue.interactive.200",
                },
                "secondary": {
                    "base": "$text.muted",
                    "$hovered": "$text.base",
                },
                "destructive": {
                    "base": "$hue.neutral.800",
                    "$disabled": "$hue.neutral.400",
                },
            },
            "formfield": {
                "base": "$hue.neutral.200",
                "$hovered": "$hue.interactive.200",
                "$focused": "$hue.interactive.200",
                "$pressed": "$hue.interactive.200",
                "$disabled": "$hue.neutral.400",
                "$selected": "$hue.interactive.200",
            },
            "feedback": {
                "error": {"base": "$hue.red.200"},
                "warning": {"base": "$hue.yellow.200"},
                "success": {"base": "$hue.green.200"},
                "info": {"base": "$hue.cyan.200"},
            },
        },
        "background": {
            "base": "$hue.neutral.800",
            "raised": {
                "base": "$hue.neutral.700",
                "high": "$hue.neutral.600",
                "max": "$hue.neutral.500",
            },
            "action": {
                "primary": {
                    "base": "transparent",
                    "$hovered": "$hue.neutral.700",
                    "$focused": "$hue.interactive.200",
                    "$selected": "transparent",
                },
                "secondary": {"base": "transparent"},
                "destructive": {"base": "$hue.red.200"},
            },
            "formfield": {"base": "$background.base"},
            "feedback": {
                "error": {"base": "$background.base"},
                "warning": {"base": "$background.base"},
                "success": {"base": "$background.base"},
                "info": {"base": "$background.base"},
            },
        },
        "border": {"base": palette["disabled"]},
        "scrollbar": {"base": scrollbar},
        "diff": {
            "text": {
                "added": "$hue.green.200",
                "removed": "$hue.red.200",
                "context": "$hue.neutral.400",
                "hunkHeader": "$hue.cyan.200",
            },
            "background": {
                "added": "$hue.green.800",
                "removed": "$hue.red.800",
                "context": "$hue.neutral.700",
            },
            "highlight": {
                "added": "$hue.green.100",
                "removed": "$hue.red.100",
            },
            "lineNumber": {
                "text": "$hue.neutral.400",
                "background": {
                    "added": "$hue.green.900",
                    "removed": "$hue.red.900",
                },
            },
        },
        "syntax": {
            "comment": "$hue.neutral.400",
            "keyword": "$hue.accent.200",
            "function": "$hue.interactive.200",
            "variable": "$hue.red.200",
            "string": "$hue.green.200",
            "number": "$hue.yellow.200",
            "type": "$hue.cyan.200",
            "operator": "$hue.cyan.200",
            "punctuation": "$hue.neutral.200",
        },
        "markdown": {
            "text": "$hue.neutral.200",
            "heading": "$hue.accent.200",
            "link": "$hue.interactive.200",
            "linkText": "$hue.cyan.200",
            "code": "$hue.green.200",
            "blockQuote": "$hue.neutral.400",
            "emphasis": "$hue.yellow.200",
            "strong": "$hue.accent.200",
            "horizontalRule": "$hue.neutral.400",
            "listItem": "$hue.interactive.200",
            "listEnumeration": "$hue.cyan.200",
            "image": "$hue.interactive.200",
            "imageText": "$hue.cyan.200",
            "codeBlock": "$hue.neutral.200",
        },
        "@dialog": {
            "background": {
                "base": "$background.raised.base",
                "action": {
                    "primary": {
                        "$hovered": "$background.raised.high",
                    }
                },
            }
        },
    }


def build_theme(palette: dict[str, str]) -> tuple[dict, str]:
    mode = "light" if luminance(palette["background"]) > 0.5 else "dark"
    theme = {
        "$schema": THEME_SCHEMA,
        "base": build_base(palette),
        mode: {"hue": build_hues(palette, mode)},
    }
    return theme, mode


# ── Persistencia ─────────────────────────────────────────────────────────────

def atomic_write_json(path: str, data: dict) -> None:
    directory = os.path.dirname(path) or "."
    os.makedirs(directory, exist_ok=True)
    descriptor, temporary = tempfile.mkstemp(
        dir=directory, prefix=".opencode-theme-", suffix=".tmp", text=True
    )
    try:
        with os.fdopen(descriptor, "w", encoding="utf-8") as handle:
            json.dump(data, handle, indent=2, ensure_ascii=False)
            handle.write("\n")
        os.replace(temporary, path)
    except BaseException:
        try:
            os.unlink(temporary)
        except OSError:
            pass
        raise


def read_json(path: str) -> dict:
    if not os.path.isfile(path):
        return {}
    with open(path, encoding="utf-8") as handle:
        content = handle.read()
    if not content.strip():
        return {}
    try:
        data = json.loads(content)
    except json.JSONDecodeError as error:
        raise RuntimeError(f"No se pudo leer {path}: {error}") from error
    if not isinstance(data, dict):
        raise RuntimeError(f"{path} no contiene un objeto JSON")
    return data


def write_theme(theme_dir: str, opencode_dir: str) -> tuple[str, str]:
    # Resolver symlinks (p. ej. ~/.config/themes/current/theme) para que el
    # nombre del tema sea el de la carpeta real y no "theme".
    name = os.path.basename(os.path.realpath(theme_dir))
    palette = load_palette(theme_dir)
    theme, mode = build_theme(palette)
    path = os.path.join(opencode_dir, "themes", f"{name}.json")
    atomic_write_json(path, theme)
    return name, mode


def apply_theme(name: str, mode: str, opencode_dir: str) -> str:
    cli_config = os.path.join(opencode_dir, "cli.json")
    tui_config = os.path.join(opencode_dir, "tui.json")

    # V2 usa cli.json. Si no existe pero sí tui.json, se mantiene V1.
    if os.path.exists(cli_config) or not os.path.exists(tui_config):
        path = cli_config
        schema = CLI_SCHEMA
        is_v2 = True
    else:
        path = tui_config
        schema = TUI_SCHEMA
        is_v2 = False

    config = read_json(path)
    config.setdefault("$schema", schema)

    if is_v2:
        theme = config.get("theme")
        if not isinstance(theme, dict):
            theme = {}
        theme["name"] = name
        theme["mode"] = mode
        config["theme"] = theme
    else:
        config["theme"] = name

    atomic_write_json(path, config)
    return path


def generate_all(themes_dir: str, opencode_dir: str) -> int:
    generated = 0
    if not os.path.isdir(themes_dir):
        print(f"No existe el directorio de temas: {themes_dir}", file=sys.stderr)
        return 0

    for name in sorted(os.listdir(themes_dir)):
        theme_dir = os.path.join(themes_dir, name)
        if not os.path.isdir(theme_dir):
            continue
        if not os.path.isfile(os.path.join(theme_dir, "polybar", "colors.ini")):
            continue
        write_theme(theme_dir, opencode_dir)
        print(f"  OpenCode: {name}")
        generated += 1

    return generated


# ── CLI ──────────────────────────────────────────────────────────────────────

def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Genera temas V2 de OpenCode desde oxido-i3-themes."
    )
    parser.add_argument("--themes-dir", default=DEFAULT_THEMES_DIR)
    parser.add_argument("--opencode-dir", default=DEFAULT_OPENCODE_DIR)
    parser.add_argument("--theme-dir", help="Genera un único tema desde esta carpeta")
    parser.add_argument("--all", action="store_true", help="Genera todos los temas")
    parser.add_argument("--apply", action="store_true", help="Activa el tema generado")
    parser.add_argument("--set", dest="set_theme", help="Activa un tema ya generado")
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    if args.theme_dir:
        name, mode = write_theme(args.theme_dir, args.opencode_dir)
        print(f"Tema OpenCode generado: {name}")
        if args.apply:
            path = apply_theme(name, mode, args.opencode_dir)
            print(f"Tema activo: {name} ({mode}) → {path}")
        return 0

    if args.set_theme:
        theme_path = os.path.join(
            args.opencode_dir, "themes", f"{args.set_theme}.json"
        )
        if not os.path.isfile(theme_path):
            print(f"No existe el tema: {theme_path}", file=sys.stderr)
            return 1
        palette = load_palette(os.path.join(args.themes_dir, args.set_theme))
        mode = "light" if luminance(palette["background"]) > 0.5 else "dark"
        path = apply_theme(args.set_theme, mode, args.opencode_dir)
        print(f"Tema activo: {args.set_theme} ({mode}) → {path}")
        return 0

    if args.all:
        count = generate_all(args.themes_dir, args.opencode_dir)
        print(f"Temas OpenCode generados: {count}")
        return 0

    print("Indicá --theme-dir, --all o --set <tema>.", file=sys.stderr)
    return 2


if __name__ == "__main__":
    try:
        sys.exit(main())
    except RuntimeError as error:
        print(f"opencode_theme: {error}", file=sys.stderr)
        sys.exit(1)
