#!/usr/bin/env bash
# Copy Gate1 art into res:// for the Godot project.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$ROOT/game/assets/gate1/icons"
cp -f "$ROOT/assets/gate1/ICON_MAGRADO_HEAD.png" "$ROOT/game/assets/gate1/"
cp -f "$ROOT/assets/gate1/PILOT_TETTA_v2.png" "$ROOT/game/assets/gate1/"
cp -f "$ROOT/assets/gate1/icons/"*.png "$ROOT/game/assets/gate1/icons/"
echo "Assets copied to game/assets/gate1/"