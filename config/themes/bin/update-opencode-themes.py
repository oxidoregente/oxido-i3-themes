#!/usr/bin/env python3
"""Regenera todos los temas V2 de OpenCode desde las paletas de i3-themes."""

import os
import sys

BIN_DIR = os.path.dirname(os.path.abspath(__file__))
if BIN_DIR not in sys.path:
    sys.path.insert(0, BIN_DIR)

from opencode_theme import (  # noqa: E402
    DEFAULT_OPENCODE_DIR,
    DEFAULT_THEMES_DIR,
    generate_all,
)


def main() -> int:
    themes_dir = os.environ.get("THEMES_DIR", DEFAULT_THEMES_DIR)
    opencode_dir = os.environ.get("OPENCODE_DIR", DEFAULT_OPENCODE_DIR)

    print("Sincronizando temas OpenCode V2...")
    count = generate_all(themes_dir, opencode_dir)
    print(f"Temas OpenCode actualizados: {count}")
    return 0 if count else 1


if __name__ == "__main__":
    sys.exit(main())
