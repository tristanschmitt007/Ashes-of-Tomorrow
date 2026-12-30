#!/bin/bash
# usage: [RES=2560x1440] tools/shot.sh out.png [--map=.. --at=x,y --hour=h --zoom=z --weather=w --win=name --do="expr;expr"]
cd "$(dirname "$0")/.."
out=$1; shift
RES=${RES:-1600x900}
xvfb-run -a -s "-screen 0 ${RES}x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution $RES -- --test=shot --out="$out" "$@" 2>&1 | grep -v -E "ALSA|alsa|audio_driver|dummy driver|^$|OpenGL API|Godot Engine v" | head -${LINES_MAX:-40}
