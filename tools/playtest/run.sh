#!/bin/bash
# Plays the home island on a virtual screen: fixed views plus scripted controls (see play.gd), and reports engine errors.
# Usage: tools/playtest/run.sh [out_dir] [parts...]    (set GODOT to the Godot 4.7 binary if it is not on PATH)
# Parts: views walking hotbar fishing shops shack bench boat touch (default: all).
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
OUT="${1:-/tmp/island-play}"
shift
LOG=$(timeout 900 xvfb-run -a -s "-screen 0 1280x800x24" "$GODOT" --path . --rendering-driver opengl3 --resolution 1152x720 \
	-s res://tools/playtest/play.gd -- "$OUT" "$@" 2>&1)
PROBLEMS=$(echo "$LOG" | grep -E "SCRIPT ERROR|SHADER ERROR|^ERROR|FAIL" -A1 | grep -v "audio_driver_alsa\|status < 0\|^--$")
echo "$LOG" | grep -E "^play:"
if [ -n "$PROBLEMS" ]; then echo "$PROBLEMS"; echo "PLAYTEST FAIL"; exit 1; fi
echo "PLAYTEST PASS"
