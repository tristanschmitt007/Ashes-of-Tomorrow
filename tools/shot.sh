#!/bin/bash
# usage: tools/shot.sh out.png [--map=.. --at=x,y --hour=h --zoom=z --weather=w --win=name --do="expr;expr"]
cd "$(dirname "$0")/.."
out=$1; shift
xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- --test=shot --out="$out" "$@" 2>&1 | grep -v -E "ALSA|alsa|audio_driver|dummy driver|^$|OpenGL API|Godot Engine v" | head -${LINES_MAX:-40}
