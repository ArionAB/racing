"""Machu Picchu -- QUENUALUL CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco
dus in padurea de nori din Anzi, aceeasi specie si aceleasi cote ca in kitul din PR #386).

  machupicchu/plants/polylepis_a.glb   quenual de 4,2 m, o tulpina
  machupicchu/plants/polylepis_b.glb   quenual de 6,8 m, doua tulpini din aceeasi baza

Inlocuieste cele doua coroane din bulgari ale lui `build_machupicchu_forest.py` (care
pastreaza feriga arborescenta, bromelia, orhideele, bambusul, bolovanii si tabara: n-au
frunzis de punctat, iar `tree_fern` si `bamboo_clump` au acelasi stem si in alte kituri).
Fisierele, inaltimile si latimile coroanelor raman cele vechi (a: 2,55 x 3,01 x 4,19 m;
b: 4,71 x 4,37 x 6,80 m): generatoarele de decor (tools/gen_decor_mp_*.gd) scaleaza dupa
ele (MODEL_H, BASE_R).

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   tulpinile rasucite + crengile, pe atlas (ruginiu, creste mai deschise)
  `*_Crown`   masa de departe (perne); WorldProp o ascunde pe arborii pusi ca nod
  `*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Numele de nod incep cu `Polylepis_A_` / `Polylepis_B_` (stem-ul nu exista in alt kit).

Specia (decizia coordonatorului, dec 2026): Polylepis, quenua, arborele de mare altitudine
al Anzilor. Arbore MIC si NODUROS: tulpini RASUCITE, adesea mai multe, si scoarta ROSIATICA
care se exfoliaza in foi — scoarta e semnul speciei si se vede de la volan, deci corpul e pe
LARCH_RUST si crestele canelurilor rasucite (fibra care se cojeste) pe TILE_TERRACOTTA,
mai deschis. Coroana JOASA (incepe aproape de furca), DEASA si NEREGULATA, din smocuri mici;
verde inchis spre gri-verde (frunze mici, argintii dedesubt — de aici sclipirile gri-verzi).
E arbore de padure de ceata: pernele se ating si coroana e inchisa de jur imprejur (lectia
Fiordland), dar conturul e framantat de perne de marimi si cote diferite, nu un glob.

Bugetul e ARIA cardurilor, nu triunghiurile (arborii pusi ca nod se coc fara LOD pe
distanta). Build-ul o tipareste per arbore. Pe Machu Picchu cantareste dublu: pe langa
cele 176 de noduri, ~2.850 de quenuali stau in stoluri (FlockProp, fundul vaii), iar cei
de pana la 70 m de sosea poarta si ei cardurile. Prima runda (a 129 m2, b 246 m2, carduri
de 0,52-0,72 / 0,62-0,86 m) urca mediana GPU cu 72% cu carduri pe tot stolul; aici
cardurile sunt mai mici (frunza quenualului e marunta), cu ~30% mai putina arie.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_machupicchu_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = LARCH_RUST              # 27: scoarta rosiatica a quenualului (ca in kitul vechi)
BARK_PEEL = TILE_TERRACOTTA    # 23: crestele rasucite, foile care se cojesc (mai deschise)
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul (ca frunzisul vechi)

AO_TREE = dict(gradient="vertical", samples=20, dist=2.5, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe crestete), culoare ABSOLUTA (sRGB hex).
# Verde inchis spre gri-verde; sclipirile sunt dosul argintiu al frunzelor mici.
CARDS = ("4E7A3E", "98AE7E")

# Miezul: `card_post` il coace la AO x CORE_SHADE (umbra calda a artarilor), prea inchis
# pe verde (lectia Jodhpur/Fiordland: iese ca lespezi negre printre puncte). Aici tenta e
# verde-neutra, tonul punctelor din umbra.
CORE_TINT = (0.60, 0.64, 0.50)

# Masa de departe (`*_Crown`): pe arborii pusi ca nod e ascunsa, dar stolurile de pe fundul
# vaii o poarta pe exemplarele de peste 70 m de sosea (FlockProp.stipple_near_m). Pe slotul
# 21 iesea mai verde decat cardurile vecine: (57, 98, 50) fata de (57, 88, 46), masurat pe
# captura la frac 0,30. Tenta o trage spre gri-verdele cardurilor.
# Coordonator, runda 6: (1.0, 0.90, 0.92) potrivea doar culoarea FRUNZEI (masurat pe 0.30:
# carduri (62,114,47), masa (60,118,47)), dar un arbore cu carduri are si goluri si carduri
# in umbra, deci citeste mai inchis decat o masa plina de aceeasi culoare: in vale cele doua
# jumatati pareau specii diferite. Tenta e in lumina LINIARA (0,70 liniar ~ 0,85 pe ecran).
CROWN_TINT = (0.70, 0.63, 0.64)

clear_built()

CARD_AREA = {}


def _card_area(obj):
    return sum(p.area for p in obj.data.polygons)


def _fit(pads, half_x, half_y, cx, cy, margin):
    """Intinde pernele pe X / Y (pozitie si semi-axe) ca marginea coroanei, cu tot cu
    cardurile (`margin` = cat ies cardurile peste elipsoid), sa cada pe cotele GLB-ului
    vechi. Z nu se atinge: inaltimea se potriveste din desen."""
    ext_x = max(abs(p[0] - cx) + p[3] * 1.08 for p in pads)
    ext_y = max(abs(p[1] - cy) + p[4] * 1.08 for p in pads)
    sx = (half_x - margin) / ext_x
    sy = (half_y - margin) / ext_y
    return [(cx + (x - cx) * sx, cy + (y - cy) * sy, z, ax * sx, ay * sy, azu, azd)
            for (x, y, z, ax, ay, azu, azd) in pads]


def _crown_pads(rnd, cx, cy, rings, top):
    """Perne pe inele: (z, raza, numar, semi-axa, az_sus, az_jos, faza). Marimile si cotele
    variaza mult (0,75..1,2 din semi-axa, +-0,25 m) — asta framanta conturul."""
    pads = []
    for (z, r, n, ax0, azu, azd, ph) in rings:
        for i in range(n):
            a = 2.0 * math.pi * (i + ph) / n + (rnd() - 0.5) * 0.5
            rr = r * (0.85 + rnd() * 0.30)
            ax = ax0 * (0.75 + rnd() * 0.45)
            pads.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr,
                         z + (rnd() - 0.5) * 0.5, ax, ax * (0.85 + rnd() * 0.25),
                         azu * (0.85 + rnd() * 0.3), azd))
    pads += top
    return pads


def _limbs_to_pads(tr, pads, knots, r0, r1):
    for p in pads:
        pv = Vector((p[0], p[1], 0.0))
        kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
        end = Vector((p[0], p[1], p[2] - p[6] * 0.4))
        mid = kn.lerp(end, 0.5) + Vector((0.0, 0.0, 0.12))
        limb(tr, [kn, mid, kn.lerp(end, 0.85)], r0, r1, BARK, segments=4)


# `twisted_trunk`: `segments` trebuie sa fie cel putin de 3-4 ori `flutes`. La 9 laturi pe 4
# caneluri varfurile vecine cad in faza aproape opusa (160 de grade), media pe fata iese ~0
# si NICIO fata nu trece pragul de creasta: prima rulare a iesit toata pe LARCH_RUST.


def _knotty_arms(tr, fork, dirs, reach, rise, r):
    """Brate scurte si cotite din furca: fiecare se rasuceste (cotul iese intr-o parte),
    cum creste quenualul batut de vant."""
    knots = []
    for k, a in enumerate(dirs):
        d = Vector((math.cos(a), math.sin(a), 0.0))
        side = Vector((-d.y, d.x, 0.0)) * (0.18 if k % 2 else -0.18)
        elbow = fork + d * (reach * 0.45) + side + Vector((0.0, 0.0, rise * 0.45))
        knot = fork + d * reach - side * 0.5 + Vector((0.0, 0.0, rise))
        twisted_trunk(tr, [tuple(fork - Vector((0, 0, 0.08))), tuple(elbow), tuple(knot)],
                      [r, r * 0.78, r * 0.55], BARK, BARK_PEEL, segments=8, flutes=2,
                      depth=0.16, turns=0.8, crest=0.45, flat_start=False, phase=k * 1.3)
        knots.append(knot)
    return knots


def _cards(lv, pads, count, seed, size):
    return sf_leaf_cards(lv, pads, GREEN, count, CARDS[0], accent_hex=CARDS[1], seed=seed,
                         size=size, shell=(0.82, 1.08), spray=0.10, below=0.40,
                         accent=0.20, radial=0.35, shade_lo=0.44)


# ---------------------------------------------------------------------------
# Polylepis A: o tulpina, 4,2 m
# ---------------------------------------------------------------------------

def build_polylepis_a():
    """O tulpina groasa, RASUCITA (caneluri in spirala, aplecata si cotita), radacini la
    vedere pe stanca, un ciot. Se desface la ~2 m in 3 brate scurte. Coroana joasa:
    inel jos de 6 perne, inel sus de 4, crestet din doua perne decalate."""
    rnd = _lcg(5101)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    fork = Vector((0.16, -0.06, 2.05))
    twisted_trunk(tr, [(0.0, 0.0, 0.0), (0.10, 0.05, 0.55), (0.24, 0.02, 1.10),
                       (0.22, -0.10, 1.60), tuple(fork)],
                  [0.20, 0.17, 0.155, 0.14, 0.13], BARK, BARK_PEEL, segments=12, flutes=3,
                  depth=0.20, turns=1.2, crest=0.45)
    root_flare(tr, 0.20, 4, BARK, seed=51, height=0.40, reach=2.0, thick=0.09, segments=5)
    # ciot: o creanga rupta, jos pe tulpina
    base = Vector((0.18, 0.04, 1.05))
    d = Vector((-0.6, 0.7, 0.45)).normalized()
    tr.taper_sweep([base, base + d * 0.38], [0.07, 0.05], BARK, segments=5)
    knots = _knotty_arms(tr, fork, (0.4, 2.5, 4.4), 0.62, 0.70, 0.10)

    cx, cy = 0.10, -0.03
    pads = _crown_pads(rnd, cx, cy,
                       ((2.70, 0.95, 6, 0.62, 0.42, 0.34, 0.0),
                        (3.30, 0.55, 4, 0.58, 0.40, 0.30, 0.5)),
                       [(cx + 0.12, cy - 0.08, 3.72, 0.50, 0.46, 0.34, 0.28),
                        (cx - 0.22, cy + 0.20, 3.60, 0.42, 0.40, 0.30, 0.24)])
    # cotele quenualului vechi: coroana 2,55 x 3,01 m (Blender X x Y)
    pads = _fit(pads, 1.275, 1.50, cx, cy, 0.04)
    _limbs_to_pads(tr, pads, knots, 0.05, 0.025)
    for i, p in enumerate(pads):
        pad_mass(cr, p, GREEN, seg=8, seed=520 + i, lobe=0.16)
    core_lens(co, pads, GREEN, shrink=0.82, seg=11)
    made = _cards(lv, pads, 360, 530, (0.44, 0.60))
    print("  polylepis_a: %d perne, %d carduri" % (len(pads), made))
    objs = (tr.to_object("Polylepis_A_Trunk"), cr.to_object("Polylepis_A_Crown"),
            co.to_object("Polylepis_A_Core"), lv.to_object("Polylepis_A_Leaves"))
    CARD_AREA["polylepis_a"] = (made, _card_area(objs[3]))
    return objs


# ---------------------------------------------------------------------------
# Polylepis B: doua tulpini din aceeasi baza, 6,8 m
# ---------------------------------------------------------------------------

def build_polylepis_b():
    """Doua tulpini rasucite care pleaca din aceeasi talpa si se departeaza (quenualul
    batran creste in tufa). Fiecare isi poarta bratele; coroanele lor se unesc intr-o
    singura masa joasa si framantata, cu crestetul mai sus deasupra tulpinii mari."""
    rnd = _lcg(5207)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    fork1 = Vector((0.80, 0.05, 3.40))
    twisted_trunk(tr, [(0.04, 0.0, 0.0), (0.18, 0.08, 0.90), (0.48, -0.06, 1.80),
                       (0.72, 0.12, 2.65), tuple(fork1)],
                  [0.22, 0.20, 0.175, 0.155, 0.14], BARK, BARK_PEEL, segments=12, flutes=3,
                  depth=0.20, turns=1.3, crest=0.45)
    fork2 = Vector((-0.78, 0.42, 2.85))
    twisted_trunk(tr, [(-0.04, 0.02, 0.0), (-0.22, 0.14, 0.80), (-0.50, 0.36, 1.60),
                       (-0.72, 0.34, 2.30), tuple(fork2)],
                  [0.19, 0.17, 0.15, 0.13, 0.12], BARK, BARK_PEEL, segments=12, flutes=3,
                  depth=0.20, turns=-1.1, crest=0.45, phase=1.1)
    root_flare(tr, 0.27, 5, BARK, seed=57, height=0.48, reach=1.85, thick=0.11, segments=5)
    knots = _knotty_arms(tr, fork1, (0.2, 1.6, 4.9), 0.85, 0.95, 0.11)
    knots += _knotty_arms(tr, fork2, (2.3, 3.4, 4.3), 0.80, 0.85, 0.095)

    cx, cy = 0.02, 0.18
    pads = _crown_pads(rnd, cx, cy,
                       ((3.85, 1.65, 9, 0.80, 0.50, 0.40, 0.0),
                        (5.10, 1.05, 6, 0.80, 0.52, 0.40, 0.5)),
                       [(0.55, 0.05, 6.23, 0.72, 0.66, 0.46, 0.36),
                        (-0.40, 0.42, 5.90, 0.66, 0.60, 0.42, 0.34),
                        (0.95, 0.55, 5.70, 0.58, 0.54, 0.40, 0.30)])
    # cotele quenualului vechi: coroana 4,71 x 4,37 m (Blender X x Y)
    pads = _fit(pads, 2.355, 2.185, cx, cy, 0.05)
    _limbs_to_pads(tr, pads, knots, 0.06, 0.03)
    for i, p in enumerate(pads):
        pad_mass(cr, p, GREEN, seg=8, seed=560 + i, lobe=0.16)
    core_lens(co, pads, GREEN, shrink=0.82, seg=11)
    made = _cards(lv, pads, 480, 570, (0.52, 0.72))
    print("  polylepis_b: %d perne, %d carduri" % (len(pads), made))
    objs = (tr.to_object("Polylepis_B_Trunk"), cr.to_object("Polylepis_B_Crown"),
            co.to_object("Polylepis_B_Core"), lv.to_object("Polylepis_B_Leaves"))
    CARD_AREA["polylepis_b"] = (made, _card_area(objs[3]))
    return objs


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                d.color = (v * CORE_TINT[0], v * CORE_TINT[1], v * CORE_TINT[2], 1.0)
        elif o.name.endswith("_Crown"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                c = d.color
                d.color = (c[0] * CROWN_TINT[0], c[1] * CROWN_TINT[1], c[2] * CROWN_TINT[2], 1.0)


def _emit_tree(fn, name, budget):
    clear_built()
    emit_sf(list(fn()), "plants/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE, budget=budget,
            post=_post, blend="machupicchu_%s.blend" % name, kit="machupicchu")


_emit_tree(build_polylepis_a, "polylepis_a", 2400)
_emit_tree(build_polylepis_b, "polylepis_b", 3200)

for nm, (n, area) in CARD_AREA.items():
    print("  %-12s %4d carduri, %.0f m2 de carduri" % (nm, n, area))
if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
