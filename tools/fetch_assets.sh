#!/bin/bash
# Downloads the CC0 textures (ambientCG) and models (Poly Haven) that aren't stored in git.
cd "$(dirname "$0")/.."
python3 tools/fetch_assets.py
