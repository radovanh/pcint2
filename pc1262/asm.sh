#!/bin/sh
# Build pcint2.hex and pcint2.bin with sc61box's assembler (tools/asm61860.py).
# SC61BOX = path to a sc61box checkout (default: ../../sc61box next to this repository).
# PY = Python with typer installed (sc61box: "uv run python").
SC61BOX=${SC61BOX:-"$(dirname "$0")/../../sc61box"}
PY=${PY:-python}
cd "$(dirname "$0")" || exit 1
PYTHONIOENCODING=utf-8 "$PY" "$SC61BOX/tools/asm61860.py" pcint2.asm pcint2.hex && "$PY" hex2bin.py
