#!/bin/bash
# Copy the converter's two files here from its project folder:  ./ascii/sync.sh <folder with asciiwall.py and fractals.py>
set -euo pipefail
src="${1:?usage: ascii/sync.sh <folder with asciiwall.py and fractals.py>}"
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
for f in asciiwall.py fractals.py; do
    [ -f "$src/$f" ] || { echo "missing: $src/$f" >&2; exit 1; }
    cp "$src/$f" "$here/$f"
done
echo "copied asciiwall.py and fractals.py into $here"
