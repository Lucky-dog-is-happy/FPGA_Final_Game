#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path_to_mario.nes>"
  exit 1
fi

NES_ROM="$1"
if [[ ! -f "$NES_ROM" ]]; then
  echo "Error: ROM file not found: $NES_ROM" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJ_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
VIVADO_BIN="/opt/Xilinx/Vivado/2023.2/bin/vivado"

if [[ ! -x "$VIVADO_BIN" ]]; then
  echo "Error: Vivado not found at $VIVADO_BIN" >&2
  exit 1
fi

echo "[1/3] Converting ROM to BRAM .mem files..."
python3 "$PROJ_ROOT/scripts/nes2mem.py" "$NES_ROM"

echo "[2/3] Building bitstream with Vivado 2023.2..."
(cd "$PROJ_ROOT" && "$VIVADO_BIN" -mode batch -nojournal -nolog -source "$PROJ_ROOT/build.tcl")

echo "[3/3] Archiving official ROM bitstream to bitstreams/..."
mkdir -p "$PROJ_ROOT/bitstreams"
cp -f "$PROJ_ROOT/output/a7_nes_top.bit" "$PROJ_ROOT/bitstreams/03_nes_mario_official.bit"
cp -f "$PROJ_ROOT/output/a7_nes_top.bin" "$PROJ_ROOT/bitstreams/03_nes_mario_official.bin"

echo "Done! Archived:"
echo "  $PROJ_ROOT/bitstreams/03_nes_mario_official.bit"
echo "  $PROJ_ROOT/bitstreams/03_nes_mario_official.bin"
