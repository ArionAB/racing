#!/usr/bin/env bash
# ProbePerf in previzualizarea de telefon, de N ori, sub lacatul de GPU comun.
#
#   bash tools/perf_locked.sh <worktree> <pista> <out_prefix> [rulari=3] [argumente ProbePerf...]
#
# <pista> e POZITIA din GameState.TRACK_SCENES. Scrie <out_prefix>_<i>.txt si tipareste
# rezumatul fiecarei rulari. Cifrele se folosesc A/B (aceeasi pista, inainte si dupa).
# O rulare "la rece" are GPU-ul umflat (masurat: 1,27 ms medie / 3,62 varf fata de 0,77 /
# 1,01 la cald, aceeasi pista, aceleasi asset-uri), deci scriptul face intai o rulare de
# INCALZIRE pe care o arunca. Compara mediana rularilor ramase. `--attrib` da 0 pe decorul copt in buffere
# (DecorManual): A/B-ul se face schimband asset-urile, nu stingand noduri.
set -u
WT="$1"; TRACK="$2"; OUT="$3"; RUNS="${4:-3}"; shift 3; [ $# -gt 0 ] && shift
GODOT="${GODOT:-/d/GameDev/Godot_v4.7-stable_win64_console.exe}"
LOCK=/d/GameDev/.render_lock
until mkdir "$LOCK" 2>/dev/null; do sleep 5; done
trap 'rmdir "$LOCK" 2>/dev/null' EXIT
mkdir -p "$(dirname "$OUT")"
timeout 900 "$GODOT" --path "$WT" res://tools/ProbePerf.tscn -- --track="$TRACK" --mobile --phone-shadow "$@" > "${OUT}_incalzire.txt" 2>&1
for i in $(seq 1 "$RUNS"); do
  timeout 900 "$GODOT" --path "$WT" res://tools/ProbePerf.tscn -- --track="$TRACK" --mobile --phone-shadow "$@" > "${OUT}_$i.txt" 2>&1
  echo "rularea $i: $(grep -m1 '^ProbePerf: pista' "${OUT}_$i.txt" | tr -d '\r')"
  grep -E "^\s+--- (desene|tri:|gpu ms)" "${OUT}_$i.txt" | tr -d '\r'
done
