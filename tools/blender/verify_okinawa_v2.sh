#!/usr/bin/env bash
# Verifica kitul Okinawa v2 fata de docs/asset_briefs/okinawa_kit_v2.md.
# Pe tiparul verify_monumentvalley.sh: o rulare, un verdict, exceptiile DECLARATE.
# `verify_okinawa.sh` ramane al kitului vechi (Track08) si NU se atinge.
#
#     bash tools/blender/verify_okinawa_v2.sh
#
# Verdictul verde NU e livrare (memoria harnasul-de-kit-nu-vede-forma-nici-
# culoarea): piesa se accepta doar dupa comparatia alaturata decupare | randare
# (`preview_okinawa.py --compare <nume>`), vazuta de coordonator.
#
# Exceptii, fiecare cu motivul:
#   --origin=assembly            piesele au mai multe noduri pe rol (lac / olane /
#                                mortar / calcar / aur); offsetul de origine e
#                                calculat o data pe ansamblu, ansamblul atinge solul.
#   --allow-car-slots=Gate_Gold  ornamentele aurii sunt CAR_YELLOW (16), puncte mici
#                                (kit §0, tabelul de sloturi).
# Garzi suplimentare (nu le face verify_glb.py):
#   - scala/rotatia aplicate pe nodurile radacina (memoria scala-glb-neaplicata-
#     la-radacina)
#   - golul portii, masurat ca GOL (measure_gap.py): lateral >= 14,0 m pe banda
#     0,15-2,0 m, inaltime libera >= 6,0 m pe tot golul (contract §1.1)

set -u
cd "$(dirname "$0")/../.." || exit 1
ROOT="assets/models/okinawa"

fail=0
check() {  # check <cale> <buget> [flag...]
  local f="$ROOT/$1"; local budget="$2"; shift 2
  if [ ! -f "$f" ]; then
    printf "%-34s LIPSESTE\n" "$(basename "$f")"; fail=1; return
  fi
  local out verdict tris
  out=$(python tools/blender/verify_glb.py "$f" "$budget" "$@" 2>&1)
  verdict=$(printf '%s' "$out" | grep -o "VERDICT: [A-Z]*" | head -1)
  tris=$(printf '%s' "$out" | grep -o "TOTAL: [0-9]* tris" | grep -o "[0-9]*")
  printf "%-34s %-14s %7s tris\n" "$(basename "$f")" "${verdict:-FARA VERDICT}" "${tris:-?}"
  printf '%s' "$out" | grep -q "VERDICT: OK" || { fail=1; printf '%s\n' "$out" | grep "!!"; }
  # scala aplicata pe radacini
  python - "$f" <<'PY' || fail=1
import sys, os
sys.path.insert(0, os.path.join("tools", "blender"))
from verify_glb import load_glb
g = load_glb(sys.argv[1])[0]
kids = {c for n in g["nodes"] for c in n.get("children", [])}
bad = []
for i, n in enumerate(g["nodes"]):
    if i in kids:
        continue
    s = n.get("scale", [1, 1, 1])
    r = n.get("rotation", [0, 0, 0, 1])
    if any(abs(v - 1) > 1e-4 for v in s) or any(abs(r[k]) > 1e-4 for k in range(3)):
        bad.append((n.get("name"), s, r))
if bad:
    print("   !! scala/rotatie neaplicata pe radacina:", bad)
    sys.exit(1)
PY
}

gap_check() {  # gap_check <cale> <lat_min> <inalt_min>
  local f="$ROOT/$1"
  [ -f "$f" ] || { printf "%-34s GOL: LIPSESTE\n" "$(basename "$f")"; fail=1; return; }
  local out
  out=$(python tools/blender/measure_gap.py "$f" --band=0.15,2.0 --need="$3" 2>&1)
  local gap clear util
  gap=$(printf '%s' "$out" | awk '$1=="gap"{print $2}')
  clear=$(printf '%s' "$out" | awk '$1=="clear_min"{print $2}')
  util=$(printf '%s' "$out" | awk '$1=="usable_gap"{print $2}')
  if python -c "import sys; g,c,u=float('${gap:-0}'),float('${clear:-0}'),float('${util:-0}'); sys.exit(0 if g>=$2 and c>=$3 and u>=$2 else 1)"; then
    printf "%-34s GOL: OK   lateral %s m (>= %s), inaltime libera %s m (>= %s), gol util %s m\n" \
      "$(basename "$f")" "$gap" "$2" "$clear" "$3" "$util"
  else
    printf "%-34s GOL: SUB CONTRACT   lateral %s (>= %s), inaltime libera %s (>= %s), gol util %s\n" \
      "$(basename "$f")" "${gap:-?}" "$2" "${clear:-?}" "$3" "${util:-?}"
    fail=1
  fi
}

echo "== pilotul (kit §3, val 0): poarta =="
check "structures/ryukyu_gate.glb" 40000 --origin=assembly --allow-car-slots=Gate_Gold
gap_check "structures/ryukyu_gate.glb" 14.0 6.0

echo
echo "== val 1, ok-c: plantele =="
# origine la baza trunchiului (bougainvillea: la baza zidului), nu centrata pe bbox: --origin=assembly.
# bougainvillea: FLAMINGO_PINK=31 pe flori (kit §0, tabelul de sloturi) -> --allow-slots=31.
# Fukugi si pinul Ryukyu cu coroana punctata (dec 2026, build_okinawa_trees.py): patru
# noduri (Trunk / Crown / Core / Leaves), originea la baza trunchiului -> --origin=assembly.
# Costul real e ARIA cardurilor (fukugi ~80-120 m2, pinul ~360 m2), nu triunghiurile, si
# se masoara cu ProbePerf.
for v in a b c; do check "plants/fukugi_tree_$v.glb" 1500 --origin=assembly; done
check "plants/ryukyu_pine.glb" 4000 --origin=assembly
# Banianul punctat (dec 2026, build_okinawa_banyan.py): fisier nou, doar Track20; trunchiul
# (tulpini, crengi, radacini aeriene) e pe clasa `bark`, cu UV-uri cubice reale.
check "plants/banyan_tree.glb" 5500 --origin=assembly --class-parts=OkiBanyan_Trunk
check "plants/cycad.glb" 6500 --origin=assembly
check "plants/fan_palm.glb" 4000 --origin=assembly
check "plants/bougainvillea.glb" 3500 --origin=assembly --allow-slots=31
echo

echo "== val 1, ok-b: coasta =="
# --origin=assembly: piesele au mai multe noduri (calcar / iarba / tencuiala / metal);
# offsetul de origine e calculat o data pe ansamblu, ansamblul atinge solul.
check "rocks/notch_rock_a.glb" 2500 --origin=assembly
check "rocks/notch_rock_b.glb" 2500 --origin=assembly
check "rocks/notch_rock_c.glb" 2500 --origin=assembly
check "rocks/heart_rock.glb" 2500 --origin=assembly
check "rocks/limestone_cliff_module.glb" 3000 --origin=assembly
check "rocks/limestone_cliff_module_b.glb" 3000 --origin=assembly
check "buildings/cape_lighthouse.glb" 6000 --origin=assembly
check "structures/coral_stone_wall.glb" 1000 --origin=assembly

echo "== val 1, ok-a: castelul =="
# palatul: 6 noduri, aurul e CAR_YELLOW (--allow-car-slots), ansamblu pe sol
check "buildings/ryukyu_palace.glb" 80000 --origin=assembly --allow-car-slots=Palace_Gold
# zidurile: origine = mijlocul corzii (keep_xy), baza pe sol; doua radacini la curb
check "structures/gusuku_wall_curve.glb" 20000 --origin=assembly
check "structures/gusuku_wall_straight.glb" 12000 --origin=assembly
check "structures/gusuku_arch_gate.glb" 12000 --origin=assembly

echo
echo "== val 2, ok-e: vapoare, animale, fundal =="
# vapoarele: originea la LINIA APEI (coca coboara sub z=0); coca feribotului/vasului e CAR_BLUE (15)
check "vehicles/island_ferry.glb" 6000 --origin=waterline --allow-car-slots=Ferry_Hull
check "vehicles/coastal_freighter.glb" 6000 --origin=waterline --allow-car-slots=Freighter_Hull
check "vehicles/fishing_boat.glb" 4000 --origin=waterline --allow-car-slots=Boat_Stripe
# contractul feribotului (cod: LiftBridgeHazard): lungime 28, latime 8, varf 11,0 +- 0,5, pescaj 2, prova pe -Z Godot
if python tools/blender/measure_okinawa_vessels.py island_ferry >/tmp/ferry_m.txt 2>&1; then
  printf "%-34s CONTRACT: OK   %s
" "island_ferry.glb" "$(grep -E 'varf peste apa' /tmp/ferry_m.txt | sed 's/ *(.*//;s/  */ /g')"
else
  printf "%-34s CONTRACT: SUB CONTRACT
" "island_ferry.glb"; cat /tmp/ferry_m.txt; fail=1
fi
# animalele: doua poze statice; ciocul starcului e CAR_YELLOW (Pose_* poarta slotul); Pose_Fly e ridicata -> assembly
check "animals/water_buffalo.glb" 3000 --origin=assembly
check "animals/egret.glb" 1500 --origin=assembly --allow-car-slots=Pose_
# fundalul: 4 siluete, nod copil direct al radacinii, baza pe sol
check "effects/okinawa_horizon.glb" 3000 --origin=assembly
echo

echo
echo "== val 2, ok-d: satul si portul =="
# --origin=assembly: piesele au mai multe noduri (olane / mortar / tencuiala / lemn / corali);
# originea e centrul curtii pe XY, baza la Z=0. Cheiul: --origin=waterline (linia apei la Y=0
# in Godot, geometria o incaleca). concrete_house_b: FLAMINGO_PINK=31 pe tencuiala (--allow-slots=31).
# Fata (+Y Blender): tools/blender/measure_front.py (usile/ferestrele = nodul *_Wood, slot 28).
for v in a b c; do check "buildings/ryukyu_house_$v.glb" 32000 --origin=assembly; done
check "buildings/concrete_house_a.glb" 6000 --origin=assembly
check "buildings/concrete_house_b.glb" 5000 --origin=assembly --allow-slots=31
check "structures/harbour_quay.glb" 2500 --origin=waterline
check "structures/bus_stop_shelter.glb" 8000 --origin=assembly
check "props/vending_machine.glb" 1500 --origin=assembly
check "props/convex_mirror.glb" 1500 --origin=assembly --allow-slots=30
check "props/fishing_net_rack.glb" 1500 --origin=assembly
for f in buildings/ryukyu_house_a buildings/ryukyu_house_b buildings/ryukyu_house_c          buildings/concrete_house_a buildings/concrete_house_b; do
  out=$(python tools/blender/measure_front.py "$ROOT/$f.glb" 2>&1)
  printf "%-34s %s
" "$(basename "$f").glb" "$(printf '%s' "$out" | tail -1)"
  printf '%s' "$out" | grep -q "FATA: +Y" || fail=1
done

if [ "$fail" -eq 0 ]; then echo "VERDICT KIT: OK"; else echo "VERDICT KIT: PROBLEME"; fi
exit "$fail"
