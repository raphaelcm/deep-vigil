#!/bin/sh
# Renders every art direction at two zooms, composes the side-by-side, and runs the benchmark.
# Usage (from the repo root): game/art_lab/capture.sh [godot binary]
set -e
G="${1:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT="game/art_lab/shots"
mkdir -p "$OUT"
for d in floodlight phosphor dither; do
  "$G" --path game "res://art_lab/dir_$d.tscn" -- --shot="$PWD/$OUT/${d}_close.jpg" --zoom=11
  "$G" --path game "res://art_lab/dir_$d.tscn" -- --shot="$PWD/$OUT/${d}_game_zoom.jpg" --zoom=20
done
"$G" --headless --path game --script res://art_lab/compose.gd -- "$PWD/$OUT/side_by_side.jpg" \
  "$PWD/$OUT/floodlight_close.jpg" "$PWD/$OUT/phosphor_close.jpg" "$PWD/$OUT/dither_close.jpg"
"$G" --headless --path game --script res://art_lab/compose.gd -- "$PWD/$OUT/side_by_side_game_zoom.jpg" \
  "$PWD/$OUT/floodlight_game_zoom.jpg" "$PWD/$OUT/phosphor_game_zoom.jpg" "$PWD/$OUT/dither_game_zoom.jpg"
for d in floodlight phosphor dither; do
  "$G" --path game --resolution 1920x1080 "res://art_lab/dir_$d.tscn" -- --bench=600 --full | grep ART_BENCH
done
