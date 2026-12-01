"""Serengeti -- ARBORII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco
dus pe savana, aceleasi specii si aceleasi siluete ca in kitul din sep 2026).

  serengeti/plants/acacia_umbrella_{a,b,c}.glb  acacii-umbrela 7 / 8,5 / 10 m
  serengeti/plants/fever_tree.glb               acacia galbena 10 m (buza, Lerai)
  serengeti/plants/fig_tree.glb                 smochin de padure de ceata, 13 m

Inlocuieste cele cinci coroane din bulgari ale lui `build_serengeti_plants.py` (care
pastreaza baobabul, copacul uscat, euforbia si flamingii: n-au frunzis de punctat).
Fisierele, inaltimile si latimile coroanelor raman cele vechi, fiindca generatoarele
de decor (tools/gen_decor_ser_*.gd) scaleaza dupa ele (MODEL_H / CROWN_R).

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   trunchi + brate, pe atlas (in joc: clasa `bark` / `bark_fever`)
  `*_Crown`   masa de departe (perne turtite); WorldProp o ascunde pe arborii pusi ca nod
  `*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Lichenii smochinului stau in nodul trunchiului, ca in kitul vechi: iau scoarta, deci se
citesc fire de radacini aeriene. Pe atlas (FOAM_WHITE curat) ieseau turturi albi.

Numele nodurilor smochinului incep cu `SerFig_`, nu cu `Fig_`: `fig_tree.glb` exista
si pe Stromboli (Fig_Trunk / Fig_Canopy), iar maparile din world_prop.gd cheie pe
STEM de fisier — numele de nod diferite le tin despartite.

Ce face acacia lizibila de la 40 m ramane SILUETA (brief §0.1): coroana plata, lata
cat inaltimea, pe un trunchi subtire care se desface in 3-4 brate abia sub ea. Pernele
sunt turtite si asezate pe aceeasi cota; dedesubtul plat si intunecat se vede de pe
sosea (camera e SUB coroana), deci `below` e mai mare decat la chiparos.

Umbra e tot identitatea acaciei, dar cardurile n-o arunca (shaderul le strange in pasa de
umbra). O arunca MIEZUL: lentile rotunde (11 laturi) la 0,86 din fiecare perna, care se ating intre ele, deci umbra pe iarba ramane o
umbrela plata din pete, nu o linie.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_serengeti_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK_DARK = LOG_DARK           # 28: acacia, eticheta de slot (in joc clasa `bark`)
BARK = WOOD                    # 9: smochinul
BARK_YELLOW = SAND_LIGHT       # 0: scoarta galben-verde a acaciei-febra (semnul speciei)
OLIVE = CACTUS_GREEN           # 12: masa de departe si miezul acaciilor
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul smochinului
LICHEN = FOAM_WHITE            # 22

AO_TREE = dict(gradient="vertical", samples=20, dist=4.0, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe crestete). Coroana acaciei e OLIV INCHIS,
# mai intunecata decat iarba (referinta ref_A: (69,68,26) / (105,105,31) pe captura,
# vezi SLOT_REMAP_BY_MODEL si VERTEX_DIM_BY_MODEL din world_prop.gd, unde coroana veche
# era adusa acolo din slot). Sclipirile sunt galben-oliv, praful uscat de pe crestete.
ACACIA_CARDS = ("4B5522", "7B7B36")
# Acacia-febra: verde mai deschis si mai galbui (traieste langa apa), coroana rara.
FEVER_CARDS = ("6F8538", "B4B25A")
# Smochinul de ceata: verde adanc, sclipiri verde-galbui.
FIG_CARDS = ("3B6630", "7E9E46")

clear_built()


# ---------------------------------------------------------------------------
# Acacia-umbrela
# ---------------------------------------------------------------------------

def build_acacia(variant):
    """Trei inaltimi, aceeasi silueta: un V larg pe un bat, cu o umbrela plata deasupra.

    Coroana: un strat principal de perne turtite pe aceeasi cota (crestetul PLAT, semnatura
    umbrelei), marginea usor lasata; pe b si c un al doilea etaj mai mic, mai jos si intr-o
    parte — straturile acaciei tortilis, care se vad de pe sosea ca doua palarii."""
    H = (7.0, 8.5, 10.0)[variant]
    k = H / 8.5
    rnd = _lcg(101 + variant * 37)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    split_z = H * 0.56
    lean = (rnd() - 0.5) * 0.8
    tr.taper_sweep([(0.0, 0.0, 0.0), (lean * 0.3, 0.0, split_z * 0.5), (lean, 0.0, split_z)],
                   [0.30 + variant * 0.03, 0.24, 0.19], BARK_DARK, segments=7)
    root_flare(tr, 0.30 + variant * 0.03, 4, BARK_DARK, seed=11 + variant, height=0.45,
               reach=1.5, thick=0.13, segments=5)

    # perne: strat principal (centru + inel), cota crestetului ~H
    Rc = H * 0.64
    top = H - 0.55 * k
    pads = [(lean, 0.0, top, 1.55 * k, 1.45 * k, 0.36 * k, 0.20 * k)]
    n = 7 + variant
    for i in range(n):
        a = 2.0 * math.pi * i / n + rnd() * 0.45
        r = Rc * (0.50 + rnd() * 0.22)
        ax = (1.25 + rnd() * 0.40) * k
        z = top - (0.05 + rnd() * 0.15) * k - (r / Rc) * 0.20 * k
        pads.append((lean + math.cos(a) * r, math.sin(a) * r, z, ax, ax * (0.85 + rnd() * 0.2),
                     (0.30 + rnd() * 0.08) * k, (0.17 + rnd() * 0.05) * k))
    # etajul al doilea (b, c): 2-3 perne mai jos, pe o parte
    if variant > 0:
        side = rnd() * 2.0 * math.pi
        for j in range(variant + 1):
            a = side + (j - variant * 0.5) * 0.55
            r = Rc * (0.62 + rnd() * 0.12)
            ax = (1.10 + rnd() * 0.30) * k
            pads.append((lean + math.cos(a) * r, math.sin(a) * r, top - 1.55 * k - rnd() * 0.3 * k,
                         ax, ax * 0.9, 0.28 * k, 0.16 * k))

    # brate: 3-4 din punctul de despartire, spre inelul de perne; crengi spre fiecare perna
    arms = 3 + variant % 2
    knots = []
    for i in range(arms):
        a = 2.0 * math.pi * i / arms + rnd() * 0.6
        d = Vector((math.cos(a), math.sin(a), 0.0))
        knot = d * (Rc * 0.30) + Vector((lean, 0.0, H * 0.80))
        tr.taper_sweep([Vector((lean, 0.0, split_z - 0.1)),
                        d * (Rc * 0.12) + Vector((lean, 0.0, split_z + H * 0.11)), knot],
                       [0.17, 0.12, 0.08], BARK_DARK, segments=5)
        knots.append(knot)
    for p in pads:
        pv = Vector((p[0], p[1], 0.0))
        kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
        end = Vector((p[0], p[1], p[2] - p[6] * 0.5))
        limb(tr, [kn, kn.lerp(end, 0.5) + Vector((0, 0, 0.15 * k)), kn.lerp(end, 0.85)],
             0.07, 0.035, BARK_DARK, segments=4)

    for i, p in enumerate(pads):
        pad_mass(cr, p, OLIVE, seg=8, seed=60 + i + variant * 20, lobe=0.14)
    core_lens(co, pads, OLIVE, shrink=0.86, seg=11)
    # Aria cardurilor e costul (pixeli rasterizati, apoi `discard`), nu triunghiurile:
    # 400-520 de carduri = ~370-730 m2 pe arbore, in plaja artarilor Kyoto (432 m2).
    # Prima runda (560-800, pana la 1.100 m2) dubla timpul GPU pe Serengeti.
    count = (400, 470, 520)[variant]
    made = sf_leaf_cards(lv, pads, OLIVE, count, ACACIA_CARDS[0], accent_hex=ACACIA_CARDS[1],
                         seed=200 + variant, size=(1.00 * k, 1.35 * k), shell=(0.80, 1.08),
                         spray=0.07, below=0.35, accent=0.24, radial=0.12, shade_lo=0.42)
    print("  acacia %s: %d perne, %d carduri" % ("abc"[variant], len(pads), made))
    nm = "Acacia_" + "ABC"[variant]
    return (tr.to_object(nm + "_Trunk"), cr.to_object(nm + "_Crown"),
            co.to_object(nm + "_Core"), lv.to_object(nm + "_Leaves"))


# ---------------------------------------------------------------------------
# Acacia-febra (Vachellia xanthophloea)
# ---------------------------------------------------------------------------

def build_fever_tree():
    """Trunchiul PALID galben-verde e semnul speciei (de aceea se numeste "fever tree").
    Coroana e mai rara si mai inalta decat umbrela: perne mai mici, cu goluri intre ele,
    prin care se vad bratele galbene."""
    H = 10.0
    rnd = _lcg(307)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    head = Vector((0.35, 0.1, H * 0.68))
    tr.taper_sweep([(0.0, 0.0, 0.0), (0.15, 0.0, H * 0.45), tuple(head)],
                   [0.34, 0.24, 0.17], BARK_YELLOW, segments=7)
    root_flare(tr, 0.34, 4, BARK_YELLOW, seed=31, height=0.5, reach=1.45, thick=0.14,
               segments=5)
    pads = [(head.x, head.y, H * 0.93, 1.25, 1.15, 0.55, 0.35)]
    knots = []
    for i in range(4):
        a = 2.0 * math.pi * i / 4 + rnd() * 0.5
        d = Vector((math.cos(a), math.sin(a), 0.0))
        knot = head + d * 2.2 + Vector((0.0, 0.0, H * 0.17))
        tr.taper_sweep([head - Vector((0, 0, 0.3)), head + d * 1.1 + Vector((0, 0, H * 0.10)), knot],
                       [0.14, 0.10, 0.06], BARK_YELLOW, segments=5)
        knots.append(knot)
        for j in range(2):
            aa = a + (j - 0.5) * 0.75
            r = 2.7 + rnd() * 0.8
            ax = 1.05 + rnd() * 0.30
            pads.append((head.x + math.cos(aa) * r, head.y + math.sin(aa) * r,
                         H * (0.86 + rnd() * 0.07), ax, ax * 0.9, 0.48, 0.30))
    for p in pads:
        pv = Vector((p[0], p[1], 0.0))
        kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
        end = Vector((p[0], p[1], p[2] - p[6] * 0.5))
        limb(tr, [kn, kn.lerp(end, 0.85)], 0.055, 0.03, BARK_YELLOW, segments=4)
    for i, p in enumerate(pads):
        pad_mass(cr, p, OLIVE, seg=8, seed=90 + i, lobe=0.14)
    core_lens(co, pads, OLIVE, shrink=0.72, seg=7)
    made = sf_leaf_cards(lv, pads, OLIVE, 380, FEVER_CARDS[0], accent_hex=FEVER_CARDS[1],
                         seed=310, size=(0.90, 1.20), shell=(0.80, 1.10), spray=0.12,
                         below=0.40, accent=0.26, radial=0.15, shade_lo=0.45)
    print("  fever_tree: %d perne, %d carduri" % (len(pads), made))
    return (tr.to_object("Fever_Trunk"), cr.to_object("Fever_Crown"),
            co.to_object("Fever_Core"), lv.to_object("Fever_Leaves"))


# ---------------------------------------------------------------------------
# Smochinul padurii de ceata
# ---------------------------------------------------------------------------

def build_fig_tree():
    """Inversul acaciei — VOLUM, nu silueta: pe POI D drumul trece prin padure, la 3-4 m
    de trunchiuri. Trunchi gros cu contraforti, doua etaje de perne care fac un dom lat,
    licheni care atarna de sub coroana (identitatea padurii de ceata)."""
    H = 13.0
    rnd = _lcg(409)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    tr.taper_sweep([(0.0, 0.0, 0.0), (0.0, 0.0, 2.0), (0.2, 0.0, H * 0.48)],
                   [0.95, 0.70, 0.45], BARK, segments=9)
    root_flare(tr, 0.95, 5, BARK, seed=41, height=1.5, reach=1.9, thick=0.34, segments=6,
               toe=True)
    pads, knots = [], []
    for i in range(5):
        a = 2.0 * math.pi * i / 5 + rnd() * 0.3
        d = Vector((math.cos(a), math.sin(a), 0.0))
        knot = d * 2.6 + Vector((0.2, 0.0, H * 0.66))
        tr.taper_sweep([Vector((0.2, 0.0, H * 0.44)), d * 1.2 + Vector((0.2, 0.0, H * 0.56)), knot],
                       [0.30, 0.20, 0.11], BARK, segments=6)
        knots.append(knot)
    # etajul de jos, lat (dom), si cel de sus
    for (z, r, n, ax0, azu, azd) in ((H * 0.70, 3.9, 7, 1.85, 1.15, 0.85),
                                     (H * 0.87, 2.2, 5, 1.70, 1.05, 0.80)):
        for i in range(n):
            a = 2.0 * math.pi * i / n + rnd() * 0.5
            rr = r * (0.80 + rnd() * 0.30)
            ax = ax0 * (0.88 + rnd() * 0.25)
            pads.append((0.2 + math.cos(a) * rr, math.sin(a) * rr, z - rnd() * 0.6,
                         ax, ax * (0.9 + rnd() * 0.15), azu, azd))
    pads.append((0.2, 0.0, H * 0.93, 1.9, 1.8, 0.95, 0.80))
    for p in pads:
        pv = Vector((p[0], p[1], 0.0))
        kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
        end = Vector((p[0], p[1], p[2] - p[6] * 0.5))
        limb(tr, [kn, kn.lerp(end, 0.8)], 0.10, 0.05, BARK, segments=5)
    for i, p in enumerate(pads):
        pad_mass(cr, p, GREEN, seg=8, seed=120 + i, lobe=0.16)
    core_blob(co, (0.2, 0.0, H * 0.78), 4.3, 4.3, 2.5, GREEN)
    made = sf_leaf_cards(lv, pads, GREEN, 520, FIG_CARDS[0], accent_hex=FIG_CARDS[1],
                         seed=420, size=(1.00, 1.35), shell=(0.82, 1.08), spray=0.06,
                         below=0.35, accent=0.22, radial=0.40, shade_lo=0.48)
    # licheni: fire care atarna de sub coroana
    rnd3 = _lcg(457)
    for i in range(10):
        a = 2.0 * math.pi * i / 10 + rnd3() * 0.4
        r = 2.0 + rnd3() * 2.6
        top = Vector((0.2 + math.cos(a) * r, math.sin(a) * r, H * 0.64 - rnd3() * 0.8))
        ln = 1.3 + rnd3() * 1.6
        tr.taper_sweep([top, top + Vector((0.1, 0.0, -ln * 0.5)), top + Vector((0.0, 0.1, -ln))],
                       [0.10, 0.07, 0.02], LICHEN, segments=4)
    print("  fig_tree: %d perne, %d carduri" % (len(pads), made))
    return (tr.to_object("SerFig_Trunk"), cr.to_object("SerFig_Crown"),
            co.to_object("SerFig_Core"), lv.to_object("SerFig_Leaves"))


def _emit_tree(fn, name, budget):
    clear_built()
    emit_sf(list(fn()), "plants/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE, budget=budget,
            post=card_post, blend="ser_%s.blend" % name, kit="serengeti")


for v in range(3):
    _emit_tree(lambda v=v: build_acacia(v), "acacia_umbrella_" + "abc"[v], 3000)
_emit_tree(build_fever_tree, "fever_tree", 2000)
_emit_tree(build_fig_tree, "fig_tree", 3600)

if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
