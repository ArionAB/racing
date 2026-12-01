"""Jodhpur -- ARBORII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco dus in
desertul Thar, aceleasi doua specii ca in kitul din sep 2026).

  jodhpur/plants/neem_tree.glb     neem 7 m, coroana lata ~7,8 x 8,6 m
  jodhpur/plants/khejri_tree.glb   khejri 6 m, coroana rara ~7,0 x 7,3 m

Inlocuieste cele doua coroane din bulgari ale lui `build_jodhpur_nature.py` (care pastreaza
stancile, euforbia si candelele: n-au frunzis de punctat). Fisierele, inaltimile si
latimile coroanelor raman cele vechi: generatoarele de decor (tools/gen_decor_jod_*.gd)
asaza si scaleaza dupa ele (neem mic 0,55 intre case, sloturi de 1,6 m).

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   trunchi + brate, pe atlas (WOOD / LOG_DARK, ca in kitul vechi)
  `*_Crown`   masa de departe (perne turtite); WorldProp o ascunde pe arborii pusi ca nod
  `*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Numele de nod incep cu `Neem_` / `Khejri_`: kitul vechi avea `Trunk` / `Crown` goale, nume
pe care le au si fagii din Fiordland (maparea cheie pe stem, dar prefixele de nod raman unice).

Doua specii, doua siluete opuse (decizia coordonatorului, dec 2026):
  - KHEJRI (Prosopis cineraria, copacul Tharului): trunchi noduros, rasucit si APLECAT,
    coroana RARA si neregulata din cateva perne mici despartite de goluri largi prin care
    se vad crengile; verde-gri prafuit, sters de soare. Nu un glob plin.
  - NEEM, copacul de piata: trunchi scurt si gros care se desface jos in 4 brate, coroana
    LATA, rotunjita si DEASA (doua inele de perne + crestet), verde mediu spre inchis, care
    face umbra. Volum, nu silueta rara.

Bugetul e ARIA cardurilor, nu triunghiurile (arborii pusi ca nod se coc fara LOD pe
distanta). Build-ul o tipareste per arbore.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_jodhpur_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = WOOD                    # 9: scoarta din kitul vechi (wood_weathered), bratele
BARK_DARK = LOG_DARK           # 28: doar fibrele rasucite de pe creste (minoritare: un
                               # trunchi intreg pe 28 iesea negru sub bratele maro)
OLIVE = CACTUS_GREEN           # 12: masa de departe si miezul khejri-ului
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul neem-ului

AO_TREE = dict(gradient="vertical", samples=20, dist=3.5, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe crestete), culoare ABSOLUTA (sRGB hex).
# Khejri: verde-gri prafuit, sters de soare; sclipirile sunt praful palid de pe crestete.
KHEJRI_CARDS = ("6C7752", "A7AA7E")
# Neem: verde mediu spre inchis, sclipiri verde-galbui.
NEEM_CARDS = ("477A34", "88AA4C")

clear_built()

CARD_AREA = {}


def _card_area(obj):
    return sum(p.area for p in obj.data.polygons)


def _fit(pads, sx, sy, z0, sz):
    """Intinde pernele pe latime (X, Y) si pe inaltime fata de cota `z0`: cotele GLB-ului
    vechi (generatoarele de decor scaleaza dupa ele) se potrivesc aici, nu in desen."""
    return [(x * sx, y * sy, z0 + (z - z0) * sz, ax * sx, ay * sy, azu * sz, azd * sz)
            for (x, y, z, ax, ay, azu, azd) in pads]


# ---------------------------------------------------------------------------
# Khejri
# ---------------------------------------------------------------------------

def build_khejri():
    """Trunchi scurt, rasucit si aplecat spre +X, care se desface jos in 3 brate cu cate
    un cot; din ele crengi subtiri spre fiecare perna. Coroana: 7 perne MICI si turtite
    (un crestet, un inel de 5 si o perna mai joasa pe partea aplecarii), la cote diferite,
    cu goluri largi intre ele. Cardurile sunt mai mici decat la neem: frunzisul khejri-ului
    e din foliole marunte, deci punctele se citesc fine si rare."""
    H = 6.0
    rnd = _lcg(617)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    fork = Vector((0.55, 0.10, 1.70))
    twisted_trunk(tr, [(0.0, 0.0, 0.0), (0.10, 0.04, 0.55), (0.32, 0.10, 1.15), tuple(fork)],
                  [0.30, 0.25, 0.23, 0.22], BARK, BARK_DARK, segments=8, flutes=4,
                  depth=0.20, turns=0.9, crest=0.55)
    root_flare(tr, 0.30, 4, BARK, seed=61, height=0.45, reach=1.55, thick=0.12,
               segments=5)
    # cioturi (nodurile): crengi taiate, scurte, pe trunchi
    for (z, a, ln) in ((0.85, 2.4, 0.32), (1.30, -0.9, 0.26)):
        base = Vector((0.10 + z * 0.25, 0.06, z))
        d = Vector((math.cos(a), math.sin(a), 0.35)).normalized()
        tr.taper_sweep([base, base + d * ln], [0.11, 0.08], BARK, segments=5)

    cx, cy = 0.30, 0.0            # centrul coroanei (aplecata spre +X fata de talpa)
    pads = [(cx + 0.15, cy + 0.10, 5.30, 0.92, 0.84, 0.40, 0.26)]
    n = 5
    for i in range(n):
        a = 2.0 * math.pi * i / n + 0.35 + (rnd() - 0.5) * 0.35
        r = 2.30 * (0.92 + rnd() * 0.14)
        ax = 0.86 + rnd() * 0.18
        z = 4.45 + rnd() * 0.55
        pads.append((cx + math.cos(a) * r, cy + math.sin(a) * r, z, ax, ax * (0.82 + rnd() * 0.2),
                     0.38 + rnd() * 0.06, 0.24 + rnd() * 0.04))
    # perna joasa pe partea aplecarii: rupe simetria inelului
    pads.append((cx + 1.55, cy - 1.05, 3.95, 0.78, 0.70, 0.34, 0.22))
    # cotele khejri-ului vechi: 6,1 m inaltime, coroana 7,0 x 7,3 m (Blender X x Y)
    pads = _fit(pads, 1.0, 1.10, 1.70, 1.08)

    # brate: 3 din furca, fiecare cu un cot, spre grupuri de perne
    arm_dirs = (0.55, 2.55, 4.40)
    knots = []
    for k, a in enumerate(arm_dirs):
        d = Vector((math.cos(a), math.sin(a), 0.0))
        elbow = fork + d * 0.85 + Vector((0.0, 0.0, 0.95 + 0.2 * k))
        side = Vector((-d.y, d.x, 0.0)) * (0.25 if k % 2 else -0.25)
        knot = fork + d * 1.55 + side + Vector((0.0, 0.0, 1.95 + 0.15 * k))
        tr.taper_sweep([fork - Vector((0, 0, 0.12)), elbow, knot], [0.17, 0.12, 0.08],
                       BARK, segments=6)
        knots.append(knot)
    # conducatorul din mijloc, spre crestet
    lead = Vector((pads[0][0], pads[0][1], pads[0][2] - 0.3))
    tr.taper_sweep([fork, fork.lerp(lead, 0.5) + Vector((-0.2, 0.1, 0.0)), lead],
                   [0.13, 0.09, 0.05], BARK, segments=5)
    for p in pads[1:]:
        pv = Vector((p[0], p[1], 0.0))
        kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
        end = Vector((p[0], p[1], p[2] - p[6] * 0.4))
        mid = kn.lerp(end, 0.5) + Vector((0.0, 0.0, 0.18))
        limb(tr, [kn, mid, kn.lerp(end, 0.9)], 0.065, 0.03, BARK, segments=4)

    for i, p in enumerate(pads):
        pad_mass(cr, p, OLIVE, seg=8, seed=640 + i, lobe=0.16)
    core_lens(co, pads, OLIVE, shrink=0.80, seg=11)
    made = sf_leaf_cards(lv, pads, OLIVE, 300, KHEJRI_CARDS[0], accent_hex=KHEJRI_CARDS[1],
                         seed=650, size=(0.62, 0.86), shell=(0.80, 1.12), spray=0.14,
                         below=0.30, accent=0.26, radial=0.12, shade_lo=0.50)
    print("  khejri: %d perne, %d carduri" % (len(pads), made))
    objs = (tr.to_object("Khejri_Trunk"), cr.to_object("Khejri_Crown"),
            co.to_object("Khejri_Core"), lv.to_object("Khejri_Leaves"))
    CARD_AREA["khejri_tree"] = (made, _card_area(objs[3]))
    return objs


# ---------------------------------------------------------------------------
# Neem
# ---------------------------------------------------------------------------

def build_neem():
    """Trunchi scurt si gros (canelurile drepte ale scoartei), contraforturi joase, furca
    la ~1,8 m in 4 brate groase in V. Coroana: un inel jos de 7 perne pline, un inel sus de
    5 si un crestet, care se ating si se intrepatrund — dom lat, fara goluri de cer, cu
    marginea din smocuri."""
    H = 7.0
    rnd = _lcg(733)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    fork = Vector((0.05, 0.0, 1.85))
    twisted_trunk(tr, [(0.0, 0.0, 0.0), (0.0, 0.0, 0.9), tuple(fork)], [0.50, 0.42, 0.38],
                  BARK, BARK_DARK, segments=10, flutes=6, depth=0.07, turns=0.15, crest=0.70)
    root_flare(tr, 0.50, 5, BARK, seed=71, height=0.70, reach=1.55, thick=0.20,
               segments=6, toe=True)
    knots = []
    for i in range(4):
        a = 2.0 * math.pi * i / 4 + 0.4 + (rnd() - 0.5) * 0.4
        d = Vector((math.cos(a), math.sin(a), 0.0))
        knot = fork + d * 1.45 + Vector((0.0, 0.0, 1.45 + rnd() * 0.3))
        tr.taper_sweep([fork - Vector((0, 0, 0.15)), fork + d * 0.65 + Vector((0, 0, 0.75)), knot],
                       [0.27, 0.20, 0.13], BARK, segments=7)
        knots.append(knot)

    pads = []
    for (z, r, n, ax0, azu, azd, ph) in ((3.70, 2.00, 7, 1.30, 0.95, 0.70, 0.0),
                                         (4.95, 1.30, 5, 1.30, 0.90, 0.62, 0.5)):
        for i in range(n):
            a = 2.0 * math.pi * (i + ph) / n + (rnd() - 0.5) * 0.4
            rr = r * (0.92 + rnd() * 0.13)
            ax = ax0 * (0.90 + rnd() * 0.18)
            pads.append((math.cos(a) * rr, math.sin(a) * rr * 1.08, z - rnd() * 0.25,
                         ax, ax * (0.92 + rnd() * 0.14), azu, azd))
    pads.append((0.0, 0.0, 5.75, 1.30, 1.25, 0.75, 0.50))
    # cotele neem-ului vechi: 7,0 m inaltime, coroana 7,8 x 8,6 m (Blender X x Y)
    pads = _fit(pads, 1.15, 1.32, 1.85, 1.09)
    for p in pads:
        pv = Vector((p[0], p[1], 0.0))
        kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
        end = Vector((p[0], p[1], p[2] - p[6] * 0.5))
        limb(tr, [kn, kn.lerp(end, 0.8)], 0.09, 0.045, BARK, segments=5)

    for i, p in enumerate(pads):
        pad_mass(cr, p, GREEN, seg=8, seed=760 + i, lobe=0.16)
    # Miezul pe perne (lentile), nu un glob: globul care umplea domul iesea PRINTRE perne
    # (la raza inelului de jos crestetul lui trecea peste pernele inelului) si de sus se
    # vedea ca o pata intunecata in mijlocul coroanei. Pernele se intrepatrund, deci
    # lentilele se ating si umbra pe trotuar ramane un disc plin.
    core_lens(co, pads, GREEN, shrink=0.78, seg=11)
    made = sf_leaf_cards(lv, pads, GREEN, 460, NEEM_CARDS[0], accent_hex=NEEM_CARDS[1],
                         seed=780, size=(0.85, 1.15), shell=(0.82, 1.08), spray=0.06,
                         below=0.35, accent=0.22, radial=0.40, shade_lo=0.44)
    print("  neem: %d perne, %d carduri" % (len(pads), made))
    objs = (tr.to_object("Neem_Trunk"), cr.to_object("Neem_Crown"),
            co.to_object("Neem_Core"), lv.to_object("Neem_Leaves"))
    CARD_AREA["neem_tree"] = (made, _card_area(objs[3]))
    return objs


# Miezul: `card_post` il coace la AO x CORE_SHADE (0,50 / 0,38 / 0,38), umbra calda a
# artarilor. Pe neem (verde inchis, care se vede printre puncte) iesea pe captura
# o gaura aproape neagra in mijlocul coroanei: (19, 40, 14) fata de punctele din umbra
# (~33, 68, 27). Aici tenta lui e verde-neutra si de ~1,6 ori mai deschisa, adica tonul
# punctelor din umbra. Noaptea (dusk = 1) miezul neluminat ramane sub punctele luminate de
# felinare: verificat pe captura, nu iese ca pata.
CORE_TINT = (0.62, 0.62, 0.52)


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                d.color = (v * CORE_TINT[0], v * CORE_TINT[1], v * CORE_TINT[2], 1.0)


def _emit_tree(fn, name, budget):
    clear_built()
    emit_sf(list(fn()), "plants/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE, budget=budget,
            post=_post, blend="jodhpur_%s.blend" % name, kit="jodhpur")


_emit_tree(build_neem, "neem_tree", 2600)
_emit_tree(build_khejri, "khejri_tree", 1800)

for nm, (n, area) in CARD_AREA.items():
    print("  %-12s %4d carduri, %.0f m2 de carduri" % (nm, n, area))
if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
