#!/usr/bin/env bash
# O captura cu camera REALA de joc (--gamecam), sub lacatul de GPU comun.
#
#   bash tools/gamecam_capture.sh <worktree> <pista> <frac> <out.png> [argumente snapshot...]
#
# <pista> e POZITIA din GameState.TRACK_SCENES (ca la Snapshot), nu numarul scenei.
# Snapshot NU merge headless (cere fereastra), iar capturile se fac SERIAL: lacatul
# D:/GameDev/.render_lock e comun tuturor sesiunilor si agentilor (mai multe randari
# simultane isi fura GPU-ul si esueaza TACUT). Generalizeaza tools/angkor_capture.sh.
set -u
WT="$1"; TRACK="$2"; FRAC="$3"; OUT="$4"; shift 4
GODOT="${GODOT:-/d/GameDev/Godot_v4.7-stable_win64_console.exe}"
LOCK=/d/GameDev/.render_lock
until mkdir "$LOCK" 2>/dev/null; do sleep 5; done
trap 'rmdir "$LOCK" 2>/dev/null' EXIT
LOG=$(timeout 300 "$GODOT" --path "$WT" res://tools/Snapshot.tscn -- --track="$TRACK" --frac="$FRAC" --gamecam "$@" 2>&1)
SRC=$(printf '%s\n' "$LOG" | sed -n 's/^SNAPSHOT: //p' | tail -1 | tr -d '\r')
if [ -z "$SRC" ] || [ ! -f "$SRC" ]; then
  printf '%s\n' "$LOG" | tail -20
  echo "CAPTURA ESUATA (pista $TRACK, frac $FRAC)"
  exit 1
fi
mkdir -p "$(dirname "$OUT")"
cp "$SRC" "$OUT"
printf '%s\n' "$LOG" | grep "^snapshot: pista" | head -1
echo "captura: $OUT"
