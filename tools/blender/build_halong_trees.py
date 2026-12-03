"""Ha Long -- FICUSUL DE CARST CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco
dus pe golf, aceeasi specie, aceleasi fisiere, aceleasi gabarite ca in valul 3 din oct 2026).

  halong/plants/karst_ficus_a.glb   ficus de stanca, 6,0 m, coroana ~4,9 m, aplecat spre +X
  halong/plants/karst_ficus_b.glb   varianta mica, 4,6 m, coroana ~4,1 m, aplecat spre -X

Inlocuieste cele doua ficusuri din perne `foliage_pillow` ale lui `build_halong_road.py`
(care pastreaza bambusul, tufa de creasta si restul kitului). Fisierele, inaltimile si
latimile coroanelor raman cele vechi: Track22.tscn (generat de tools/gen_halong_route.py)
le aseaza ca noduri la scara 1,0-2,6, inclusiv agatate pe fata turnurilor (`AgatG*`), deci
un gabarit schimbat ar muta coroana in stanca sau peste sosea.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `HlFicus_*_Trunk`   trunchi + radacini + brate, pe atlas (pista n-are clasa de scoarta)
  `HlFicus_*_Crown`   masa de departe (perne); WorldProp o ascunde pe arborii pusi ca nod
  `HlFicus_*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `HlFicus_*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Prefixul `HlFicus_` (nu `Ficus_`): nodurile vechi erau `Ficus_Wood` / `Ficus_Leaf`, iar
numele generice de nod se repeta intre kituri (lectia valului 1).

SPECIA (decizia coordonatorului): ficus care creste DIN stanca. Trunchi scurt si noduros,
facut din radacini aeriene sudate (de aceea canelurile rasucite si crestele cenusii), aplecat
in afara, cu radacini care se intind pe piatra. Coroana COMPACTA si deasa, rotunjita
neregulat, verde inchis de jungla umeda. E arbore de MASA, nu de aer: pernele se ating,
coroana e inchisa de jur imprejur, iar un miez continuu (`core_blob`) tine pata inchisa si
de departe, pe ceata golfului (lectia Fiordland din valul 1).

Aplecarea: varful trunchiului iese spre +X (a) / -X (b), dar coroana ramane aproape
centrata pe baza (deplasare <= 0,3 m): `AgatG*` sunt rotiti dupa sensul cursei, nu dupa
normala peretelui, deci o coroana aplecata mult ar intra in turn pe jumatate din ei.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_halong_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = WOOD                    # 9: scoarta (ca in kitul vechi, `Ficus_Wood`)
BARK_RIDGE = CONCRETE          # 8: crestele cenusii-calde ale radacinilor sudate
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul (ca `Ficus_Leaf` vechi)

AO_TREE = dict(gradient="vertical", samples=20, dist=3.0, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe crestete). Verde inchis si saturat de
# jungla umeda; sclipirile verde-galbui, frunza lucioasa de ficus in soare.
FICUS_CARDS = ("447C34", "82B44E")

# Miezul: tonul punctelor din umbra (vezi `_post`). Cu tenta lui Jodhpur (0,62 / 0,62 /
# 0,52) iesea pe captura (8, 45, 0): mai inchis si mai saturat decat punctele din umbra
# (~20, 57, 14), o gaura aproape neagra in coroanele agatate pe turn. Masurat si urcat.
CORE_TINT = (0.72, 0.95, 0.62)

CARD_AREA = {}

clear_built()


def build_ficus(variant):
    a = variant == "a"
    H = 6.0 if a else 4.6
    kh = H / 6.0
    kw = 1.0 if a else 0.80                 # latimea coroanei: 4,9 / 4,1 m
    rnd = _lcg(511 if a else 547)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    sgn = 1.0 if a else -1.0
    lean = sgn * (0.55 if a else 0.65)      # varful trunchiului iese in afara
    th = 2.55 * kh                          # trunchiul se desface aici
    head = Vector((lean, 0.10 * sgn, th))

    # trunchi: radacini sudate, rasucite, cu o cocoasa (curba in S scurta)
    twisted_trunk(tr, [(0.0, 0.0, 0.0), (lean * 0.15, 0.04, th * 0.30),
                       (lean * 0.60, 0.09, th * 0.68), tuple(head)],
                  [0.50 * kh, 0.40 * kh, 0.34 * kh, 0.30 * kh], BARK, BARK_RIDGE,
                  segments=10, flutes=5, depth=0.22, turns=0.45, crest=0.62,
                  phase=0.4 if a else 1.7)
    # radacinile care se prind de piatra: degete culcate pe sol. Scurte (reach 1,6): pe
    # `AgatG*` (scara 2,3, pe fata turnului) radacinile lungi ieseau gheare in aer.
    root_flare(tr, 0.50 * kh, 5, BARK, seed=17 if a else 23, height=0.80 * kh,
               reach=1.6, thick=0.18 * kh, segments=6, toe=True)
    # radacini aeriene: din bratul de jos, coboara pe langa trunchi pana la sol
    for k in range(3):
        ang = 2.0 * math.pi * (k + 0.2) / 3.0 + rnd() * 0.4
        top = head * 0.92 + Vector((math.cos(ang) * 0.55, math.sin(ang) * 0.5, 0.15))
        foot = Vector((math.cos(ang) * 0.75 * kh, math.sin(ang) * 0.7 * kh, 0.0))
        mid = top.lerp(foot, 0.55) + Vector((math.cos(ang) * 0.12, math.sin(ang) * 0.12, 0.0))
        limb(tr, [top, mid, foot], 0.075 * kh, 0.05 * kh, BARK, segments=5, cap_end=False)

    # coroana: dom compact si inchis, pe care pernele se ating
    ccx, ccy = lean * 0.45, 0.10 * sgn      # centrul coroanei, aproape de baza
    z0 = th + 1.15 * kh                     # cota inelului de jos
    pads = []
    n_lo = 7
    for i in range(n_lo):
        ang = 2.0 * math.pi * i / n_lo + rnd() * 0.35
        r = 1.40 * kw * (0.88 + rnd() * 0.20)
        ax = 1.12 * kw * (0.90 + rnd() * 0.20)
        pads.append((ccx + math.cos(ang) * r, ccy + math.sin(ang) * r * 0.86,
                     z0 + (rnd() - 0.5) * 0.35 * kh, ax, ax * (0.88 + rnd() * 0.18),
                     0.78 * kh, 0.58 * kh))
    n_up = 4
    for i in range(n_up):
        ang = 2.0 * math.pi * (i + 0.5) / n_up + rnd() * 0.4
        r = 0.80 * kw * (0.85 + rnd() * 0.25)
        ax = 1.05 * kw * (0.90 + rnd() * 0.18)
        pads.append((ccx + math.cos(ang) * r, ccy + math.sin(ang) * r,
                     z0 + 0.95 * kh + rnd() * 0.20 * kh, ax, ax * 0.95, 0.72 * kh, 0.50 * kh))
    # crestetul, usor intr-o parte (rotunjit NEREGULAT, nu glob perfect)
    pads.append((ccx + sgn * 0.25, ccy - 0.15, H - 0.70 * kh, 1.05 * kw, 0.95 * kw,
                 0.66 * kh, 0.55 * kh))

    # brate: din cap spre fiecare perna (doar spre burta ei)
    knots = []
    for i in range(4):
        ang = 2.0 * math.pi * i / 4 + 0.4 + rnd() * 0.5
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        knot = head + d * (0.85 * kw) + Vector((0.0, 0.0, 0.75 * kh))
        limb(tr, [head - Vector((0, 0, 0.25)), head + d * 0.4 + Vector((0, 0, 0.35 * kh)), knot],
             0.17 * kh, 0.10 * kh, BARK, segments=6)
        knots.append(knot)
    for p in pads:
        pv = Vector((p[0], p[1], 0.0))
        kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
        end = Vector((p[0], p[1], p[2] - p[6] * 0.4))
        limb(tr, [kn, kn.lerp(end, 0.85)], 0.07 * kh, 0.035 * kh, BARK, segments=4)

    for i, p in enumerate(pads):
        pad_mass(cr, p, GREEN, seg=8, seed=140 + i + (0 if a else 30), lobe=0.16)
    # miez continuu: tine masa inchisa de departe (cardurile din spate sunt taiate)
    zc = z0 + 0.55 * kh
    core_blob(co, (ccx, ccy, zc), 1.95 * kw, 1.85 * kw, 1.30 * kh, GREEN)

    count = 380 if a else 300
    size = (0.50, 0.70) if a else (0.45, 0.62)
    made = sf_leaf_cards(lv, pads, GREEN, count, FICUS_CARDS[0], accent_hex=FICUS_CARDS[1],
                         seed=600 + (0 if a else 50), size=size, shell=(0.82, 1.08),
                         spray=0.06, below=0.40, accent=0.22, radial=0.35, shade_lo=0.46)
    s_avg = (size[0] + size[1]) * 0.5
    CARD_AREA["karst_ficus_" + variant] = (made, made * s_avg * s_avg)
    print("  karst_ficus_%s: %d perne, %d carduri" % (variant, len(pads), made))
    nm = "HlFicus_" + variant.upper()
    return (tr.to_object(nm + "_Trunk"), cr.to_object(nm + "_Crown"),
            co.to_object(nm + "_Core"), lv.to_object(nm + "_Leaves"))


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                d.color = (v * CORE_TINT[0], v * CORE_TINT[1], v * CORE_TINT[2], 1.0)


def _emit_tree(variant, budget):
    clear_built()
    emit_sf(list(build_ficus(variant)), "plants/karst_ficus_%s.glb" % variant, AO_TREE,
            smooth=SMOOTH_TREE, budget=budget, post=_post,
            blend="halong_karst_ficus_%s.blend" % variant, kit="halong")


_emit_tree("a", 2400)
_emit_tree("b", 2000)

for nm, (n, area) in CARD_AREA.items():
    print("  %-14s %4d carduri, %.0f m2 de carduri (in spatiul modelului)" % (nm, n, area))
if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
