"""Statuile care scuipa foc din templul vertical (Track24, F; brief angkor.md §11.3).

  angkor/kit/fire_kala_head.glb   capul kala din nisele zidului (S2, S4)
  angkor/kit/fire_singha.glb      leul-gardian de pe contraforturile dinspre atrium (S1, S3)

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_angkor_fire_statues.py

CONTRACTUL (din `FireStatueHazard`): originea = nodul hazardului, la talpa statuii, pe cota drumului
statuii; fata spre drum pe +Y Blender (= -Z Godot, directia jetului); GURA in (0, +0,75, +1,9) —
acolo `FireStatueHazard` pune flacara de veghe si limba de foc (`mouth_height` 1,9, 0,75 in fata
nodului). In gura sta vasul de bronz (jarul), sub flacara.

  * capul kala sta in NISA (zidul are o scobitura de 4,45 m lata, 6,5 m inalta, 3 m adanca; nodul e
    la 0,94 m in spatele fetei zidului): amprenta x +-1,9, y -2,0 .. +1,0, cota 0 .. 4,6. Kala n-are
    maxilar de jos — sub buza de sus e gura goala, cu mainile care tin pervazul pe care sta vasul;
  * leul (singha) sta pe contrafort (cutia de 2,6 m a machetei, cu cornisa de 3,5): amprenta x +-0,95,
    y -0,95 .. +1,0, inalt ~3,3 m, cu gura deschisa (maxilarul de jos lasat) si vasul pe limba.
  Ambele: cu cel mult 1,0 m spre drum, adica in spatele balustradei (nodul e la 2 m de margine).

SCULPTURA E SIMPLIFICATA (decizia dezvoltatorului, kit §1.1): forme mari lizibile de la 30 m (ochi
bulbucati, colti, coama), nu portrete. Nicio figura umana, nicio aluzie la Buddha (brief §8).

NODURI: <Piesa>_Stone (clasa angkor_sandstone), _Bronze (LARCH_RUST 27, ca bronzul gongului din
templul din B), _Soot (VOLCANIC_BLACK: gatul afumat si pupilele), _Lichen.
"""

import math
import os
from mathutils import Vector, Matrix

_here = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_here, "angkor_shapes.py"), encoding="utf-8").read())

ST = ANK_STONE
BRONZE = LARCH_RUST
SOOT = VOLCANIC_BLACK
I3 = Matrix.Identity(3)
MOUTH = Vector((0.0, 0.75, 1.9))

AO_ST = dict(samples=24, dist=0.8, gradient="vertical", low=0.55, high=1.0, power=0.9, floor=0.3,
             strength=1.2, z_range=(0.0, 4.6))


def E(b, c, r, slot=ST, seg=12, rings=8):
    ellipsoid(b, Vector(c), r, slot, I3, seg, rings)


def H(b, pts, slot=ST):
    hull(b, [Vector(p) for p in pts], slot)


def bar(b, x0, x1, y0, y1, z0, z1, slot=ST):
    H(b, [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)], slot)


def fang(b, x, y, z_root, z_tip, r=0.09, slot=ST):
    """Colt: piramida cu baza in z_root si varful in z_tip (in jos sau in sus)."""
    H(b, [(x - r, y - r * 0.8, z_root), (x + r, y - r * 0.8, z_root), (x - r, y + r * 0.8, z_root),
          (x + r, y + r * 0.8, z_root), (x, y + r * 0.2, z_tip)], slot)


def brazier(B, z_floor, rad=0.42):
    """Vasul de jar sub flacara de veghe: picior, cupa evazata, buza."""
    B.frustum((MOUTH.x, MOUTH.y, z_floor + 0.06), rad * 0.45, rad * 0.55, 0.12, BRONZE, segments=10)
    B.frustum((MOUTH.x, MOUTH.y, z_floor + 0.22), rad * 0.62, rad, 0.2, BRONZE, segments=12)
    B.torus((MOUTH.x, MOUTH.y, z_floor + 0.33), rad * 0.97, 0.04, BRONZE, major_seg=12, minor_seg=5)


# =============================================================================
# 1. capul kala (nisa din zid)
# =============================================================================

def build_kala():
    S, Br, Sd, Li = Builder(), Builder(), Builder(), Builder()
    # soclul nisei si placa din spate (lipita de peretele afumat)
    bar(S, -1.95, 1.95, -2.0, 0.95, 0.0, 0.28)
    bar(S, -1.75, 1.75, -2.0, -0.6, 0.28, 4.0)
    # fruntea si fata de sus: o masa lata, usor bombata, de la buza de sus (2,05) pana la 3,75
    H(S, [p for sx in (-1, 1) for p in ((sx * 1.55, -0.6, 2.0), (sx * 1.45, 0.45, 2.05), (sx * 1.2, 0.72, 2.5),
                                         (sx * 1.3, 0.55, 3.3), (sx * 1.0, 0.35, 3.8), (sx * 1.55, -0.6, 3.75))])
    # obrajii / falcile laterale, coborand pe langa gura pana la maini
    for sx in (-1, 1):
        H(S, [(sx * 1.0, -0.6, 0.9), (sx * 1.7, -0.6, 0.9), (sx * 1.05, 0.55, 1.2), (sx * 1.65, 0.35, 1.1),
              (sx * 1.0, 0.6, 2.2), (sx * 1.6, 0.4, 2.3), (sx * 1.0, -0.6, 2.3), (sx * 1.7, -0.6, 2.4)])
    # sprancenele: doua arcuri groase, incruntate (coborate spre nas)
    for sx in (-1, 1):
        H(S, [(sx * 0.15, 0.78, 2.95), (sx * 1.15, 0.72, 3.2), (sx * 0.15, 0.95, 3.12), (sx * 1.15, 0.85, 3.38),
              (sx * 0.15, 0.6, 3.15), (sx * 1.15, 0.5, 3.42)])
    # ochii bulbucati, cu pupile negre
    for sx in (-1, 1):
        E(S, (sx * 0.62, 0.66, 2.72), (0.34, 0.3, 0.27), seg=14, rings=9)
        E(Sd, (sx * 0.62, 0.93, 2.72), (0.12, 0.06, 0.12), SOOT, seg=10, rings=6)
    # nasul lat, cu narile evazate
    H(S, [(-0.3, 0.6, 2.95), (0.3, 0.6, 2.95), (-0.5, 0.7, 2.3), (0.5, 0.7, 2.3), (-0.42, 1.05, 2.35),
          (0.42, 1.05, 2.35), (-0.18, 1.0, 2.7), (0.18, 1.0, 2.7)])
    for sx in (-1, 1):
        E(S, (sx * 0.42, 0.95, 2.36), (0.17, 0.15, 0.13), seg=10, rings=6)
    # buza de sus: arc lat peste gura, cu coltii in jos
    for i in range(6):
        xa, xb = -1.1 + 2.2 * i / 6, -1.1 + 2.2 * (i + 1) / 6
        za = 2.02 + 0.12 * (abs(xa) / 1.1) ** 2
        zb = 2.02 + 0.12 * (abs(xb) / 1.1) ** 2
        H(S, [(xa, 0.55, za), (xb, 0.55, zb), (xa, 0.98, za + 0.06), (xb, 0.98, zb + 0.06),
              (xa, 0.55, za + 0.3), (xb, 0.55, zb + 0.3), (xa, 0.9, za + 0.3), (xb, 0.9, zb + 0.3)])
    for x, ln in ((-0.85, 0.55), (-0.4, 0.3), (0.4, 0.3), (0.85, 0.55)):
        fang(S, x, 0.85, 2.05, 2.05 - ln, r=0.1 if abs(x) > 0.6 else 0.08)
    for x in (-0.15, 0.15):
        bar(S, x - 0.11, x + 0.11, 0.78, 0.92, 1.92, 2.05)
    # gatul (gura goala): placa afumata in spate, pervazul (limba) pe care sta vasul
    bar(Sd, -1.0, 1.0, -0.62, -0.58, 0.9, 2.1, SOOT)
    H(S, [(-0.95, -0.6, 1.05), (0.95, -0.6, 1.05), (-0.85, 1.0, 1.08), (0.85, 1.0, 1.08),
          (-0.95, -0.6, 1.3), (0.95, -0.6, 1.3), (-0.8, 0.95, 1.3), (0.8, 0.95, 1.3)])
    brazier(Br, 1.3, rad=0.4)
    # mainile care tin pervazul: palma pe dedesubt, degete gheare in fata
    for sx in (-1, 1):
        H(S, [(sx * 0.5, 0.2, 0.55), (sx * 1.3, 0.2, 0.55), (sx * 0.5, 0.95, 0.75), (sx * 1.25, 0.9, 0.75),
              (sx * 0.55, 0.2, 1.05), (sx * 1.3, 0.2, 1.05), (sx * 0.55, 0.95, 1.05), (sx * 1.2, 0.9, 1.05)])
        for k in range(3):
            x = sx * (0.62 + 0.22 * k)
            fang(S, x, 1.02, 1.0, 0.68, r=0.08)
        bar(S, sx * 1.25, sx * 1.75, -0.6, 0.2, 0.28, 1.0)
    # coroana: banda in trepte peste frunte si trei flacari ascutite
    bar(S, -1.5, 1.5, -0.6, 0.38, 3.72, 3.98)
    bar(S, -1.25, 1.25, -0.6, 0.3, 3.98, 4.15)
    for x, h in ((-0.85, 0.45), (0.0, 0.62), (0.85, 0.45)):
        H(S, [(x - 0.3, -0.5, 4.15), (x + 0.3, -0.5, 4.15), (x - 0.3, 0.22, 4.15), (x + 0.3, 0.22, 4.15),
              (x, -0.1, 4.15 + h)])
        E(S, (x, 0.24, 3.86), (0.12, 0.06, 0.12), seg=10, rings=6)
    # buclele coamei pe margine (cercuri de piatra in relief)
    for k in range(9):
        a = math.radians(-100 + 200 * k / 8)
        E(S, (1.62 * math.sin(a), -0.45, 2.55 + 1.15 * math.cos(a)), (0.24, 0.22, 0.24), seg=10, rings=6)
    # funinginea: limbi negre urcand din gura pe buza si pe frunte
    for x in (-0.55, 0.0, 0.55):
        streak(Sd, (x, 0.99, 2.7), 0.0, 0.22, 0.55, 0.02, SOOT)
    # lichen pe coroana si pe soclu
    rnd = lcg(5)
    for _ in range(10):
        lichen_spot(Li, (-1.6 + 3.2 * rnd(), -1.8 + 2.6 * rnd(), 0.285), 0.12 + 0.1 * rnd(), 0.08, 0.02,
                    ANK_LICHEN_GREEN if rnd() < 0.5 else ANK_LICHEN_ORANGE, seed=int(rnd() * 99))
    for _ in range(6):
        lichen_spot(Li, (-1.3 + 2.6 * rnd(), -0.5 + 0.8 * rnd(), 3.985), 0.1 + 0.08 * rnd(), 0.07, 0.02,
                    ANK_LICHEN_ORANGE, seed=int(rnd() * 99))
    return [S.to_object("Kala_Stone"), Br.to_object("Kala_Bronze"), Sd.to_object("Kala_Soot"),
            Li.to_object("Kala_Lichen")]


# =============================================================================
# 2. leul-gardian (singha), pe contrafort
# =============================================================================

def build_singha():
    S, Br, Sd, Li = Builder(), Builder(), Builder(), Builder()
    # soclul cu muluri de lotus
    bar(S, -0.92, 0.92, -0.92, 0.92, 0.0, 0.32)
    bar(S, -0.85, 0.85, -0.85, 0.85, 0.32, 0.42)
    bar(S, -0.95, 0.95, -0.95, 0.95, 0.42, 0.55)
    # trupul: crupa jos in spate, pieptul ridicat
    E(S, (0.0, -0.4, 0.95), (0.72, 0.55, 0.48), seg=14, rings=9)
    E(S, (0.0, 0.0, 1.45), (0.58, 0.5, 0.72), seg=14, rings=9)
    # labele din spate, strinse sub crupa
    for sx in (-1, 1):
        E(S, (sx * 0.55, -0.25, 0.78), (0.24, 0.5, 0.26), seg=10, rings=7)
        H(S, [(sx * 0.42, 0.05, 0.55), (sx * 0.72, 0.05, 0.55), (sx * 0.42, 0.35, 0.55), (sx * 0.72, 0.35, 0.55),
              (sx * 0.47, 0.1, 0.72), (sx * 0.68, 0.1, 0.72)])
    # picioarele din fata, drepte, cu laba lata si gheare
    for sx in (-1, 1):
        x = sx * 0.3
        H(S, [(x - 0.15, 0.28, 0.6), (x + 0.15, 0.28, 0.6), (x - 0.15, 0.55, 0.6), (x + 0.15, 0.55, 0.6),
              (x - 0.17, 0.2, 1.55), (x + 0.17, 0.2, 1.55), (x - 0.17, 0.48, 1.5), (x + 0.17, 0.48, 1.5)])
        H(S, [(x - 0.2, 0.25, 0.55), (x + 0.2, 0.25, 0.55), (x - 0.2, 0.8, 0.55), (x + 0.2, 0.8, 0.55),
              (x - 0.17, 0.3, 0.75), (x + 0.17, 0.3, 0.75), (x - 0.16, 0.72, 0.7), (x + 0.16, 0.72, 0.7)])
        for k in (-1, 0, 1):
            E(S, (x + 0.12 * k, 0.8, 0.6), (0.06, 0.07, 0.05), seg=8, rings=5)      # degetele
    # coama: un guler mare in jurul capului, cu bucle
    E(S, (0.0, 0.18, 2.25), (0.86, 0.42, 0.82), seg=16, rings=10)
    for k in range(12):
        a = math.radians(360.0 * k / 12)
        E(S, (0.82 * math.sin(a), 0.3, 2.25 + 0.78 * math.cos(a)), (0.2, 0.18, 0.2), seg=10, rings=6)
    # capul: craniul, fruntea incruntata, ochii bulbucati, urechile
    E(S, (0.0, 0.45, 2.42), (0.5, 0.45, 0.42), seg=14, rings=9)
    H(S, [(-0.45, 0.7, 2.6), (0.45, 0.7, 2.6), (-0.4, 0.88, 2.55), (0.4, 0.88, 2.55),
          (-0.42, 0.62, 2.82), (0.42, 0.62, 2.82), (-0.2, 0.8, 2.75), (0.2, 0.8, 2.75)])
    for sx in (-1, 1):
        E(S, (sx * 0.24, 0.83, 2.45), (0.14, 0.11, 0.12), seg=12, rings=7)
        E(Sd, (sx * 0.24, 0.935, 2.45), (0.055, 0.03, 0.055), SOOT, seg=8, rings=5)
        H(S, [(sx * 0.32, 0.3, 2.72), (sx * 0.52, 0.3, 2.72), (sx * 0.4, 0.45, 2.72), (sx * 0.44, 0.35, 3.0)])
    # botul: falca de sus cu nasul, coltii in jos
    H(S, [(-0.34, 0.6, 1.98), (0.34, 0.6, 1.98), (-0.3, 1.0, 2.02), (0.3, 1.0, 2.02),
          (-0.34, 0.6, 2.34), (0.34, 0.6, 2.34), (-0.22, 1.0, 2.3), (0.22, 1.0, 2.3)])
    E(S, (0.0, 1.0, 2.25), (0.16, 0.08, 0.1), seg=10, rings=6)
    for x in (-0.22, 0.22):
        fang(S, x, 0.93, 2.0, 1.76, r=0.06)
    # maxilarul de jos, lasat (gura deschisa larg), cu limba pe care sta vasul
    H(S, [(-0.3, 0.5, 1.45), (0.3, 0.5, 1.45), (-0.25, 0.98, 1.5), (0.25, 0.98, 1.5),
          (-0.3, 0.5, 1.62), (0.3, 0.5, 1.62), (-0.25, 0.96, 1.62), (0.25, 0.96, 1.62)])
    for x in (-0.19, 0.19):
        fang(S, x, 0.92, 1.62, 1.82, r=0.05)
    bar(Sd, -0.28, 0.28, 0.5, 0.54, 1.62, 2.0, SOOT)          # gatul afumat
    brazier(Br, 1.62, rad=0.24)
    # coada incolacita pe soclu, in spate
    for k in range(6):
        a = math.radians(200 + 30 * k)
        E(S, (0.55 * math.cos(a), -0.5 + 0.35 * math.sin(a) * 0.5, 0.6 + 0.04 * k), (0.12, 0.12, 0.1),
          seg=8, rings=5)
    rnd = lcg(8)
    for _ in range(8):
        lichen_spot(Li, (-0.85 + 1.7 * rnd(), -0.85 + 1.7 * rnd(), 0.555), 0.1 + 0.08 * rnd(), 0.07, 0.02,
                    ANK_LICHEN_GREEN if rnd() < 0.5 else ANK_LICHEN_ORANGE, seed=int(rnd() * 99))
    streak(Sd, (0.0, 1.0, 2.55), 0.0, 0.18, 0.35, 0.015, SOOT)
    return [S.to_object("Singha_Stone"), Br.to_object("Singha_Bronze"), Sd.to_object("Singha_Soot"),
            Li.to_object("Singha_Lichen")]


def check_mouth(objs, name):
    """Gura trebuie sa fie GOALA in jurul flacarii: niciun varf de piatra in sfera de 0,25 m din
    jurul punctului in care hazardul aprinde flacara (0, 0,75, 1,9)."""
    bad = 0
    for o in objs:
        if not o.name.endswith("_Stone"):
            continue
        for v in o.data.vertices:
            if (v.co - MOUTH).length < 0.25:
                bad += 1
    print("  %s: varfuri de piatra in gura (sfera 0,25 m): %d" % (name, bad))


for build, path, name in ((build_kala, "kit/fire_kala_head.glb", "kala"),
                          (build_singha, "kit/fire_singha.glb", "singha")):
    objs = build()
    check_mouth(objs, name)
    emit_angkor(objs, path, AO_ST, bevel=0.02, bevels={"_Lichen": 0.0, "_Soot": 0.0},
                smooth_angle=50.0, anchor=(0.0, 0.0))
    clear_built()
report_angkor()
