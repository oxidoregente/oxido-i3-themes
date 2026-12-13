# Parches locales

## i3lock-color-sequential-chars.patch

Hace que el indicador `--bar-indicator` de i3lock-color muestre segmentos
secuenciales según `input_position` (un bloque por carácter escrito), en vez
del efecto aleatorio tipo visualizador.

Base: i3lock-color 2.13.c.5 (commit e6c0caf9).

Aplicar:
```bash
cd ~/Documentos/i3lock-color
git apply /ruta/a/i3lock-color-sequential-chars.patch
mkdir -p build && cd build && cmake .. && make -j"$(nproc)"
cp i3lock ~/.local/bin/i3lock-color
```

Nota: `~/.config/themes/bin/lock.sh` usa `i3lock-color` desde PATH; el binario
parcheado se instala en `~/.local/bin/i3lock-color` para no tocar el del sistema.
