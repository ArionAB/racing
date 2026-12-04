"""Okinawa -- ARBORII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco dus pe
insula, aceleasi specii si aceleasi cote ca in kitul v2 din `build_okinawa_plants.py`).

  okinawa/plants/fukugi_tree_a.glb   fukugi 7,1 m, coroana 2,8 m
  okinawa/plants/fukugi_tree_b.glb   fukugi 8,5 m, mai zvelt, varf ascutit
  okinawa/plants/fukugi_tree_c.glb   fukugi 5,4 m, plin, o masa laterala spre +X
  okinawa/plants/ryukyu_pine.glb     pinul Ryukyu 9,3 m, coroana ~9 x 6,9 m

Inlocuieste frunzisul din ciorchini al lui `build_okinawa_plants.py` (care pastreaza
cicada, palmierul-evantai si bougainvillea: n-au coroana de punctat). Fisierele,
inaltimile si latimile raman cele vechi: generatoarele de decor (tools/gen_decor_ok_*.gd)
si covorul (`TrackDecor._build_oki_carpet`) scaleaza dupa ele.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   trunchiul, pe atlas (WOOD / LOG_DARK, ca in kitul vechi)
  `*_Crown`   masa de departe (perne); WorldProp o ascunde pe arborii pusi ca nod
  `*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Nodurile au prefixul speciei si al variantei (`Fukugi_A_`, `RyukyuPine_`): numele
vechi (`Fukugi_Leaves`, `Pine_Bark`) erau generice, iar `Pine_*` e si pinul niwaki
de la Kyoto.

Specia (decizia coordonatorului, dec 2026):
  - FUKUGI (Garcinia subelliptica), arborele-paravan plantat in randuri in jurul caselor:
    coroana DEASA, inalta, oval-columnara, care incepe jos; frunza groasa, verde FOARTE
    inchis si lucios. E arborele-zid: pernele se ating pe fiecare etaj si de la un etaj la
    altul, coroana e inchisa de jur imprejur si are un miez continuu (lentile suprapuse pe
    verticala), ca sa nu se vada prin ea (lectia Fiordland). Variantele difera prin
    inaltime si latime, cum difera in kitul vechi.
  - PINUL RYUKYU (Pinus luchuensis): aici aerul E specia -- trunchi inalt, usor curbat,
    crengi orizontale cu ETAJE plate de ace, despartite, crestet turtit (pin-umbrela);
    verde inchis spre albastrui. Etajele sunt perne turtite (ca la chiparosul San
    Francisco), fiecare cu miezul ei (lentile), ca de departe sa ramana o silueta
    lizibila, nu puncte risipite.

Bugetul e ARIA cardurilor, nu triunghiurile: arborii pusi ca nod se coc fara LOD pe
distanta, iar Okinawa are ~815 de fukugi (371 noduri, 194 in stoluri, ~250 in covor) si
~183 de pini. Build-ul tipareste aria per arbore.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_okinawa_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = WOOD                    # 9: baza ciotului fukugi, crestele scoartei de pin
BARK_D = LOG_DARK              # 28: scoarta inchisa
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul (ca frunzisul vechi)

AO_TREE = dict(gradient="vertical", samples=20, dist=2.0, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile), culoare ABSOLUTA (sRGB hex). Fukugi: verde foarte
# inchis, iar frunza groasa e LUCIOASA, deci sclipirile sunt luciul de pe crestete (verde
# mai deschis, nu galben: runda 1, 2B5128 / 6E9A4A, iesea cu ~12% peste coroana veche pe
# captura si cu pete lime pe crestete). Pinul: verde inchis spre albastrui, sclipiri
# gri-verzi (runda 1, 2E5546, iesea cu 15% prea deschis pe coasta, frac 0,51).
FUKUGI_CARDS = ("264A25", "5C8A46")
PINE_CARDS = ("25463D", "62846F")

# Miezul: `card_post` il coace la AO x CORE_SHADE (umbra calda a artarilor), prea inchis
# pe verde (lectia Jodhpur/Fiordland). Tonul punctelor din umbra, verde-neutru. Runda 2
# (0,52 / 0,58 / 0,44) iesea pe partea umbrita a randului de fukugi ca blocuri aproape
# negre intre carduri (frac 0,15).
CORE_TINT = {"Fukugi": (0.62, 0.68, 0.52), "RyukyuPine": (0.60, 0.66, 0.60)}
# Masa de departe: pe arborii pusi ca nod si in covor e ascunsa; o poarta doar
# exemplarele de stol de peste `FlockProp.stipple_near_m` (azi niciunul pe Okinawa).
# Liniar; trage slotul 21 spre tonul arborelui cu carduri (mai inchis decat frunza).
CROWN_TINT = {"Fukugi": (0.50, 0.52, 0.50), "RyukyuPine": (0.52, 0.55, 0.58)}

clear_built()

CARD_AREA = {}


def _card_area(obj):
    return sum(p.area for p in obj.data.polygons)


# ---------------------------------------------------------------------------
# Fukugi
# ---------------------------------------------------------------------------

def _stub(b, h=1.25, r0=0.20):
    """Ciotul de trunchi (ca in kitul vechi): ~0,8 m se vad sub frunzis, restul intra in
    el. Baza WOOD, partea umbrita LOG_DARK. Primele puncte au acelasi xy (primul inel al
    unui sweep inclinat intra sub sol)."""
    b.taper_sweep([(0, 0, 0.0), (0, 0, 0.30), (0.02, 0.0, 0.62)],
                  [r0 * 1.15, r0 * 0.9, r0 * 0.8], BARK, segments=7)
    b.taper_sweep([(0.02, 0.0, 0.62), (0.04, 0.02, 1.0), (0.04, 0.03, h)],
                  [r0 * 0.85, r0 * 0.7, r0 * 0.55], BARK_D, segments=7)


FUKUGI = {
    # H = varful coroanei (cu tot cu carduri), hx / hy = semi-latimile coroanei (X / Y
    # Blender), z0 = unde incepe frunzisul. Cotele kitului vechi (verify_glb pe v2):
    # a 7,07 m, 2,77 x 2,67; b 8,51 m, 2,93 x 2,83; c 5,42 m, 2,59 x 2,04 (masa +X).
    "a": dict(H=7.07, hx=1.38, hy=1.34, z0=0.80, tip="round", seed=11, cards=230,
              cx=0.0),
    "b": dict(H=8.51, hx=1.46, hy=1.42, z0=0.83, tip="sharp", seed=23, cards=260,
              cx=0.0, top_adj=0.16),
    "c": dict(H=5.42, hx=1.10, hy=1.02, z0=0.74, tip="round", seed=37, cards=190,
              cx=0.0),
}
FUKUGI_CARD_SIZE = (0.58, 0.78)
FUKUGI_LEVEL = 0.62            # pasul dintre etajele de perne (m)
# Pinul: scara pe orizontala a etajelor, potrivita pe cotele vechi (prima rulare iesea
# 10,4 x 7,8 m fata de 9,1 x 6,9).
PINE_XY = 0.87


def _fukugi_profile(t, tip):
    """Raza relativa a coroanei la fractia t (0 = baza frunzisului, 1 = varf). Oval-
    columnar: plin de jos (incepe la 0,9), cel mai lat pe la o treime, apoi aproape drept,
    rotunjit (a, c) sau ascutit (b) sus."""
    base = 0.86 + 0.14 * math.sin(math.pi * min(1.0, t / 0.70) * 0.5)
    if tip == "round":
        top = math.sqrt(max(0.0, 1.0 - max(0.0, (t - 0.72) / 0.30) ** 2))
    else:
        top = max(0.0, 1.0 - max(0.0, (t - 0.55) / 0.47) ** 1.35)
    return base * top


def _fukugi_pads(spec, rnd):
    """Perne pe etaje: pe fiecare etaj un inel de perne care se ating (decalat cu o
    jumatate de pas fata de etajul de dedesubt, ca tiglele) plus o perna in mijloc. Raza
    inelului urmeaza profilul. Intoarce (perne, etaje) -- etajele sunt (z, raza) pentru
    miez."""
    H, z0 = spec["H"], spec["z0"]
    tip = spec["tip"]
    # varful pernelor de sus si marginea cardurilor stau sub H / in hx, hy
    margin = FUKUGI_CARD_SIZE[1] * 0.45
    top_c = H - margin - 0.30 + spec.get("top_adj", 0.0)
    bot_c = z0 + 0.40
    n = max(3, int(round((top_c - bot_c) / FUKUGI_LEVEL)) + 1)
    pads, levels = [], []
    R = 1.0                                   # in unitati relative, intinse la sfarsit
    for i in range(n):
        t = i / (n - 1)
        z = bot_c + (top_c - bot_c) * t + (rnd() - 0.5) * 0.10
        r = R * _fukugi_profile(t, tip)
        levels.append((z, r))
        if r < 0.22:
            ax = 0.30 + 0.10 * rnd()
            pads.append((0.0, 0.0, z, ax, ax * 0.95, 0.42, 0.30))
            continue
        k = 5 if r > 0.62 else 4
        ph = (i % 2) * 0.5 + rnd() * 0.25
        ax = r * 0.62 * (0.92 + rnd() * 0.16)
        ring = max(0.0, r - ax * 0.80)
        for j in range(k):
            a = 2.0 * math.pi * (j + ph) / k
            s = 0.88 + rnd() * 0.24
            pads.append((math.cos(a) * ring, math.sin(a) * ring, z + (rnd() - 0.5) * 0.12,
                         ax * s, ax * s * (0.88 + rnd() * 0.2), 0.40 + rnd() * 0.08,
                         0.32 + rnd() * 0.06))
        pads.append((0.0, 0.0, z + 0.05, ax * 0.9, ax * 0.9, 0.42, 0.34))
    return pads, levels


def _stretch(pads, sx, sy, dx=0.0):
    """Intinde pe X / Y pozitiile si semi-axele pernelor (Z ramane in metri)."""
    return [(dx + x * sx, y * sy, z, ax * sx, ay * sy, azu, azd)
            for (x, y, z, ax, ay, azu, azd) in pads]


def core_column(b, rings, slot, top, bottom, seg=10, lobes=0, lobe=0.0):
    """MIEZUL fukugi: un stalp de revolutie prin inelele (cx, cy, z, rx, ry), inchis cu un
    varf sus (`top`) si unul jos (`bottom`). 2 x seg x inele triunghiuri. Opac si ieftin:
    el tine masa de departe si arunca umbra arborelui-zid."""
    bm = b.bm
    verts, loops = [], []
    for i, (cx, cy, z, rx, ry) in enumerate(rings):
        ring = []
        for k in range(seg):
            a = 2.0 * math.pi * k / seg
            m = 1.0 + lobe * math.cos(lobes * a + i * 1.7)
            ring.append(bm.verts.new((cx + math.cos(a) * rx * m, cy + math.sin(a) * ry * m, z)))
        loops.append(ring)
        verts += ring
    c0, c1 = rings[0], rings[-1]
    vb = bm.verts.new((c0[0], c0[1], bottom))
    vt = bm.verts.new((c1[0], c1[1], top))
    verts += [vb, vt]
    for i in range(len(loops) - 1):
        lo, hi = loops[i], loops[i + 1]
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((lo[k], lo[j], hi[j], hi[k]))
    for k in range(seg):
        j = (k + 1) % seg
        bm.faces.new((vb, loops[0][j], loops[0][k]))
        bm.faces.new((vt, loops[-1][k], loops[-1][j]))
    return b._tag(verts, slot)


def build_fukugi(variant):
    spec = FUKUGI[variant]
    rnd = _lcg(spec["seed"] * 97 + 5)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    _stub(tr, r0=0.20 if variant != "b" else 0.18)
    pads, levels = _fukugi_pads(spec, rnd)
    # semi-latimea in unitati relative: centrul pernei + 1,08 x semi-axa (coaja cardurilor)
    # cat ies cardurile (si stropii) peste coaja de 1,08: masurat pe prima rulare
    margin = 0.10
    ex = max(abs(p[0]) + p[3] * 1.08 for p in pads)
    ey = max(abs(p[1]) + p[4] * 1.08 for p in pads)
    hx, hy = spec["hx"], spec["hy"]
    if variant == "c":
        # masa laterala spre +X la ~2,4 m (asimetria din kitul vechi): coroana principala
        # e mai ingusta, iar perna laterala duce marginea +X la 1,52 m
        sx, sy = (hx - margin) / ex, (hy - margin) / ey
        pads = _stretch(pads, sx, sy, dx=0.0)
        side = []
        for j, (dy, dz) in enumerate(((0.0, 0.0), (0.30, 0.35), (-0.28, -0.30),
                                      (0.05, 0.62))):
            ax = 0.48 + 0.06 * rnd()
            side.append((1.52 - margin - ax * 1.08 + 0.02 * j, dy, 2.40 + dz,
                         ax, ax * 0.9, 0.40, 0.32))
        pads += side
        levels_xy = [(0.0, 0.0, z, r * sx, r * sy) for (z, r) in levels]
    else:
        sx, sy = (hx - margin) / ex, (hy - margin) / ey
        pads = _stretch(pads, sx, sy)
        levels_xy = [(0.0, 0.0, z, r * sx, r * sy) for (z, r) in levels]
    # MIEZUL: un STALP continuu care urmeaza profilul (un inel pe fiecare etaj, la ~0,8 din
    # raza lui), nu lentile: lentilele suprapuse se strang la jumatate intre etaje si
    # lasau prin coroana dungi de cer. Pe c, masa laterala isi are lentilele ei.
    core_column(co, [(x, y, z, max(0.15, rx * 0.80), max(0.15, ry * 0.80))
                     for (x, y, z, rx, ry) in levels_xy if rx > 0.0 and z < 50.0],
                GREEN, top=spec["H"] - 0.75, bottom=spec["z0"] + 0.15)
    if variant == "c":
        core_lens(co, side, GREEN, shrink=0.80, seg=11)
    # MASA DE DEPARTE: acelasi stalp, la marginea pernelor, cu smocuri pe contur (pe
    # fiecare perna ar fi ~2.200 de triunghiuri pentru o infatisare pe care azi n-o
    # poarta niciun fukugi: toate stolurile lor stau la sub 70 m de sosea).
    core_column(cr, [(x, y, z, max(0.12, rx * 1.12), max(0.12, ry * 1.12)) for (x, y, z, rx, ry) in levels_xy],
                GREEN, top=spec["H"] - 0.10, bottom=spec["z0"], seg=14, lobes=5, lobe=0.10)
    if variant == "c":
        for i, p in enumerate(side):
            pad_mass(cr, p, GREEN, seg=7, seed=300 + i, lobe=0.12)
    made = sf_leaf_cards(lv, pads, GREEN, spec["cards"], FUKUGI_CARDS[0],
                         accent_hex=FUKUGI_CARDS[1], seed=spec["seed"] * 3,
                         size=FUKUGI_CARD_SIZE, shell=(0.84, 1.08), spray=0.05,
                         below=0.30, accent=0.22, radial=0.45, shade_lo=0.40)
    print("  fukugi %s: %d perne, %d etaje, %d carduri" % (variant, len(pads), len(levels),
                                                          made))
    nm = "Fukugi_" + variant.upper()
    objs = (tr.to_object(nm + "_Trunk"), cr.to_object(nm + "_Crown"),
            co.to_object(nm + "_Core"), lv.to_object(nm + "_Leaves"))
    CARD_AREA["fukugi_" + variant] = (made, _card_area(objs[3]))
    return objs


# ---------------------------------------------------------------------------
# Pinul Ryukyu
# ---------------------------------------------------------------------------

def _tier(cx, cy, z, w, d, n, rnd, flat=0.30):
    """Un ETAJ plat de ace: o perna mare in mijloc si `n` perne in jur, toate pe aceeasi
    cota (crestet turtit, burta mai plata), care se ating -- o tava, nu un nor."""
    pads = [(cx, cy, z, w * 0.42, d * 0.42, flat, flat * 0.62)]
    for i in range(n):
        a = 2.0 * math.pi * i / n + rnd() * 0.5
        rx, ry = w * 0.30 * (0.9 + rnd() * 0.2), d * 0.30 * (0.9 + rnd() * 0.2)
        ax = w * 0.27 * (0.85 + rnd() * 0.3)
        pads.append((cx + math.cos(a) * rx, cy + math.sin(a) * ry, z + (rnd() - 0.5) * 0.12,
                     ax, ax * (d / w) * (0.9 + rnd() * 0.2), flat * (0.85 + rnd() * 0.3),
                     flat * 0.55))
    return pads


def build_pine():
    """Trunchi inalt, usor curbat (S lung, aplecat spre +X), canelat putin (scoarta in
    placi); cinci crengi ORIZONTALE care ies din trunchi pe cote diferite si poarta cate
    un etaj plat; crestetul e o umbrela lata si turtita. Intre etaje se vede cerul si
    trunchiul -- asta e specia. Cotele kitului vechi: 9,28 m, coroana X -4,9..4,2,
    Y -3,9..3,0 (Blender), de la ~4 m in sus."""
    rnd = _lcg(7307)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    spine = [(0.0, 0.0, 0.0), (0.15, 0.05, 1.4), (0.45, 0.05, 2.8), (0.55, -0.05, 4.2),
             (0.40, 0.0, 5.6), (0.30, 0.10, 6.9), (0.40, 0.10, 8.1)]
    radii = [0.60, 0.50, 0.42, 0.35, 0.28, 0.22, 0.16]
    twisted_trunk(tr, spine, radii, BARK_D, BARK, segments=15, flutes=5, depth=0.10,
                  turns=0.25, crest=0.45)
    root_flare(tr, 0.60, 4, BARK_D, seed=61, height=0.65, reach=1.6, thick=0.22,
               segments=5)

    def sp(z):
        """Punctul de pe axa trunchiului la cota z (interpolat liniar)."""
        for i in range(1, len(spine)):
            if spine[i][2] >= z:
                a, b = Vector(spine[i - 1]), Vector(spine[i])
                return a.lerp(b, (z - a.z) / max(b.z - a.z, 1e-6))
        return Vector(spine[-1])

    # (cota la trunchi, capatul crengii x, y, cota etajului, latime, adancime, perne)
    k = PINE_XY
    tiers = [
        (3.9, (-3.30 * k, 0.50 * k), 4.45, 3.0 * k, 2.5 * k, 5),   # creanga lunga, joasa, -X
        (4.6, (3.00 * k, -0.70 * k), 5.05, 2.6 * k, 2.3 * k, 4),   # dreapta
        (5.3, (0.40 * k, 2.30 * k), 5.85, 2.6 * k, 2.2 * k, 4),    # spate (+Y Blender)
        (6.0, (-1.30 * k, -2.50 * k), 6.50, 2.5 * k, 2.2 * k, 4),  # fata
        (6.9, (2.40 * k, 1.20 * k), 7.20, 2.3 * k, 2.0 * k, 4),    # dreapta-spate, sus
    ]
    pads, core_pads = [], []
    for (zt, (ex, ey), zp, w, d, n) in tiers:
        root = sp(zt)
        end = Vector((ex, ey, zp - 0.30))
        mid = root.lerp(end, 0.5) + Vector((0.0, 0.0, 0.10))
        limb(tr, [root, mid, end], 0.15, 0.07, BARK_D, segments=6)
        # doua crengute care se desfac sub etaj, ca sa-l tina de jur imprejur
        for s in (-1.0, 1.0):
            side = Vector((-(end.y - root.y), end.x - root.x, 0.0)).normalized() * (w * 0.28 * s)
            limb(tr, [root.lerp(end, 0.65), end + side + Vector((0, 0, 0.12))], 0.07, 0.035,
                 BARK_D, segments=4)
        t = _tier(ex, ey, zp, w, d, n, rnd)
        pads += t
        core_pads += t
    # crestetul: umbrela lata si turtita, din doua inele, pe varful trunchiului
    top = Vector(spine[-1])
    for s in (-1.0, 1.0):
        for k in range(2):
            a = 0.6 + k * 2.2 + (0.0 if s > 0 else 1.1)
            d = Vector((math.cos(a), math.sin(a), 0.0))
            limb(tr, [top - Vector((0, 0, 0.5)), top + d * 1.4 * k + Vector((0, 0, 0.15))], 0.10,
                 0.05, BARK_D, segments=5)
    crown = _tier(top.x, top.y, 8.55, 4.6 * k, 4.0 * k, 6, rnd, flat=0.36)
    crown.append((top.x + 0.2, top.y - 0.1, 8.85, 1.25 * k, 1.10 * k, 0.32, 0.20))
    pads += crown
    core_pads += crown
    core_lens(co, core_pads, GREEN, shrink=0.86, seg=11)
    for i, p in enumerate(pads):
        pad_mass(cr, p, GREEN, seg=7, seed=700 + i, lobe=0.14)
    made = sf_leaf_cards(lv, pads, GREEN, 380, PINE_CARDS[0], accent_hex=PINE_CARDS[1],
                         seed=731, size=(0.85, 1.15), shell=(0.82, 1.08), spray=0.08,
                         below=0.25, accent=0.22, radial=0.12, shade_lo=0.42)
    print("  ryukyu_pine: %d perne, %d carduri" % (len(pads), made))
    objs = (tr.to_object("RyukyuPine_Trunk"), cr.to_object("RyukyuPine_Crown"),
            co.to_object("RyukyuPine_Core"), lv.to_object("RyukyuPine_Leaves"))
    CARD_AREA["ryukyu_pine"] = (made, _card_area(objs[3]))
    return objs


def _post(objs):
    card_post(objs)
    for o in objs:
        sp = o.name.split("_")[0]
        if o.name.endswith("_Core"):
            tint = CORE_TINT[sp]
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                d.color = (v * tint[0], v * tint[1], v * tint[2], 1.0)
        elif o.name.endswith("_Crown"):
            tint = CROWN_TINT[sp]
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                c = d.color
                d.color = (c[0] * tint[0], c[1] * tint[1], c[2] * tint[2], 1.0)


def _emit_tree(fn, name, budget):
    clear_built()
    emit_sf(list(fn()), "plants/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE, budget=budget,
            post=_post, blend="okinawa_%s.blend" % name, kit="okinawa")


for v in "abc":
    _emit_tree(lambda v=v: build_fukugi(v), "fukugi_tree_" + v, 3000)
_emit_tree(build_pine, "ryukyu_pine", 4000)

for nm, (n, area) in CARD_AREA.items():
    print("  %-14s %4d carduri, %.0f m2 de carduri" % (nm, n, area))
if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
