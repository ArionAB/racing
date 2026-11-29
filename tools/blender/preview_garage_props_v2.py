"""Randari de control pentru build_garage_props_v2.py, din obiectele construite
in ACEEASI sesiune (ruleaza dupa build, run_build pastreaza scena intre scripturi).

    PREVIEW_OUT=<dir> D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_garage_props_v2.py \
        preview_garage_props_v2.py

Fata pieselor e spre -Y in Blender (= +Z in Godot), deci camera de 3/4 sta pe
-Y: azimut -60 (dreapta-fata) — azimutul implicit din preview.py (35) ar fi
aratat spatele. Lampa se randeaza si de dedesubt, ca sa se vada Glow-ul.
Randarea ruleaza pe GPU: lacatul comun D:/GameDev/.render_lock se ia din shell.
"""

import os
import bpy

exec(compile(open(os.path.join(os.path.dirname(__file__), "preview.py")).read(),
             "preview.py", "exec"), globals())

OUT = os.environ.get("PREVIEW_OUT")
if not OUT:
    raise SystemExit("PREVIEW_OUT nesetat")
os.makedirs(OUT, exist_ok=True)

GROUPS = [
    ("garage_shelving", ["GarageShelving"]),
    ("garage_tool_chest", ["GarageToolChest"]),
    ("garage_jerrycan", ["GarageJerrycan"]),
    ("garage_tire_rack", ["GarageTireRack"]),
    ("garage_door_frame", ["GarageDoorFrame"]),
    ("garage_ceiling_lamp", ["GarageLamp", "Glow"]),
    ("garage_turntable", ["GarageTurntable"]),
    ("garage_poster_frame", ["GaragePosterFrame"]),
    ("garage_workbench_wall", ["GaragePegboard"]),
]

objs = {o.name: o for o in bpy.data.objects if o.type == "MESH"}


def show_only(names):
    for o in objs.values():
        o.hide_render = o.name not in names


for fname, names in GROUPS:
    show_only(names)
    sel = [objs[n] for n in names]
    shot(sel, os.path.join(OUT, fname + ".png"), azimuth=-60.0, elevation=18.0)
    print("randat", fname)

show_only(["GarageLamp", "Glow"])
shot([objs["GarageLamp"], objs["Glow"]], os.path.join(OUT, "garage_ceiling_lamp_below.png"),
     azimuth=-60.0, elevation=-30.0, ground=False)
show_only(["GarageTurntable"])
shot([objs["GarageTurntable"]], os.path.join(OUT, "garage_turntable_top.png"),
     azimuth=-90.0, elevation=40.0)

# Randul comun: piesele una langa alta pe X, la scara reala, lampa atarnata
# de o "grinda" imaginara la 2.6 m ca sa nu intre in podea.
lineup = ["GarageDoorFrame", "GarageShelving", "GarageToolChest", "GarageJerrycan",
          "GarageTireRack", "GarageTurntable", "GaragePosterFrame", "GaragePegboard",
          "GarageLamp"]
x = 0.0
for n in lineup:
    o = objs[n]
    xs = [v.co.x for v in o.data.vertices]
    w = max(xs) - min(xs)
    o.location = (x - min(xs), 0.0, 0.0)
    if n in ("GaragePosterFrame", "GaragePegboard"):
        o.location.z = 0.6
    if n == "GarageLamp":
        o.location.z = 2.6
        objs["Glow"].location = o.location
    x += w + 0.5
show_only(lineup + ["Glow"])
shot([objs[n] for n in lineup] + [objs["Glow"]], os.path.join(OUT, "garage_props_v2_lineup.png"),
     azimuth=-75.0, elevation=12.0, res=(1920, 720), margin=1.05)
print("== preview_garage_props_v2: gata ==")
