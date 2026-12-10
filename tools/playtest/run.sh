#!/bin/bash
# Renders the playtest views on a virtual screen and reports engine errors.
# Usage: tools/playtest/run.sh [out_dir]    (set GODOT to the Godot 4.7 binary if it is not on PATH)
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
OUT="${1:-/tmp/bellwater-views}"
LOG=$(timeout 600 xvfb-run -a -s "-screen 0 1280x800x24" "$GODOT" --path . --rendering-driver opengl3 --resolution 1152x720 \
	-s res://tools/playtest/views.gd -- "$OUT" 2>&1)
PROBLEMS=$(echo "$LOG" | grep -E "SCRIPT ERROR|SHADER ERROR|^ERROR|FAIL" | grep -v "audio_driver_alsa\|status < 0")
# Nothing may stand on the pier ramps or the wharf paths.
WALKWAYS=$(python3 -I tools/clear_walkways.py --check)
PROBLEMS=$(printf "%s\n%s" "$PROBLEMS" "$WALKWAYS" | sed '/^$/d')
echo "$LOG" | grep -E "^(views|controls):"
if [ -n "$PROBLEMS" ]; then echo "$PROBLEMS"; echo "PLAYTEST FAIL"; exit 1; fi
echo "PLAYTEST PASS"
