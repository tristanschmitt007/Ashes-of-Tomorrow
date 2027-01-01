#!/bin/bash
# usage: [RES=1280x720] [FPS=20] tools/film.sh out.mp4 <seconds> <sprite> "<steps>" [the options of tools/shot.sh]      (the steps: tests/shot.gd, _film)
cd "$(dirname "$0")/.."
out=$1; sec=$2; who=$3; steps=$4; shift 4; RES=${RES:-1280x720}; FPS=${FPS:-20}; d=$(mktemp -d)
xvfb-run -a -s "-screen 0 ${RES}x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution $RES --fixed-fps $FPS -- --test=shot --out="$d/f" --film=$sec:$FPS:$who --steps="$steps" --nohud=1 "$@" 2>&1 | grep -v cpu-note | grep -E "FILM|SCRIPT|Parse" | head
ffmpeg -y -loglevel error -framerate $FPS -i "$d/f_%04d.jpg" -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart "$out" && ls -la "$out"
rm -r "${d:?}"
