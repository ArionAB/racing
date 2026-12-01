"""Stromboli -- ARBORII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco dus
pe flancul vulcanului, aceleasi specii si acelasi gabarit ca in kitul de panta din aug 2026).

  stromboli/trees/olive_tree.glb  maslinul batran de insula, doua variante (A ~3,7 m,
                                  B ~5,1 m), ca in `build_olive_tree.py`
  stromboli/trees/fig_tree.glb    smochinul mediteranean, ~4,2 m, lat de ~4,8 m

Inlocuieste coroanele din bulgari ale lui `build_olive_tree.py` (maslinul) si
`build_slope_plants.py` (smochinul; acela pastreaza opuntia, caperele, ginestra si
trestia: n-au frunzis de punctat). Fisierele, inaltimile si latimile raman cele vechi:
scatter-ul din `track_decor.gd` (SCATTER_STROMBOLI) si cele 7 noduri din Track11.tscn
le folosesc asa cum sunt.

Arborele punctat are patru noduri pe varianta (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   trunchi + brate (in joc: clasa `bark`, ca trunchiurile vechi)
  `*_Crown`   masa de departe; WorldProp / covorul o ascund (arborii sunt mereu aproape)
  `*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)

NUMELE. Maslinul: `StrOlive_A_*` / `StrOlive_B_*`. Smochinul: `StrFig_*` -- stem-ul
`fig_tree` e si smochinul Serengeti (`SerFig_*`), iar maparile din world_prop.gd cheie pe
STEM de fisier si potrivesc pe prefix de nod; numele vechi (`Olive_Trunk_`, `Fig_Trunk`,
`Fig_Canopy`, `Olive_Canopy_`) sunt prefixe globale in STROMBOLI_CLASSES.

Maslinul: trunchi SCURT, gros, rasucit (`twisted_trunk`, cu doua tulpini secundare tot
rasucite), cu noduri; coroana rotunjita si usor rara, din smocuri mici, cu cateva goluri
prin care se vad crengile. Frunza marunta -> carduri mici (puncte mici). Culoarea: pe
ecran coroana veche e GALBEN-OLIV (clasa `macchia_dry`, slotul 13 = DRY_VEGETATION,
„tufa arsa de soare”): familia ramane, cu sclipiri argintii pe crestete.
Dungile deschise de pe crestele trunchiului sunt in VERTEX COLOR (`_post`), nu doar in
slot: clasa `bark` e triplanara si sterge sloturile, dar inmulteste culoarea de varf.

Smochinul: jos si LAT, mai multe tulpini din aceeasi talpa, coroana deasa si bombata care
coboara aproape de sol, perne care se ating; frunza mare -> carduri mari.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_stromboli_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = WOOD                    # 9: brate, contraforti, smochinul (in joc: clasa `bark`)
GROOVE = LOG_DARK              # 28: santurile trunchiului de maslin
CREST = CONCRETE               # 8: crestele rasucite (gri cald, nu albastrui in umbra)
OLIVE_MASS = DRY_VEGETATION    # 13: masa de departe / miezul maslinului (slotul vechi)
FIG_MASS = TROPICAL_GREEN      # 21: masa de departe / miezul smochinului (slotul vechi)

AO_TREE = dict(gradient="vertical", samples=20, dist=3.0, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (frunza, sclipirile de pe crestete). Potrivite pe captura „inainte”:
# maslinul vechi iesea pe ecran (167, 135, 59) in soare, smochinul (67-87, 106-127, 56-72).
OLIVE_CARDS = ("A88B43", "B8B48C")
FIG_CARDS = ("74A444", "AEC85E")
# Miezul, dupa `card_post` (tonul punctelor din umbra, nu CORE_SHADE-ul rosu al artarilor).
OLIVE_CORE_TINT = (0.72, 0.64, 0.40)
FIG_CORE_TINT = (0.42, 0.60, 0.36)
# Dungile trunchiului de maslin: inmultitorul culorii de varf pe fiecare fel de fata.
TRUNK_TONE = {CREST: 1.0, GROOVE: 0.38, BARK: 0.74}

CARD_AREA = {}

clear_built()


def _burl(b, at, r, slot, seed):
    """Nod (umflatura) pe trunchi: un bolovan mic, turtit pe axa trunchiului."""
    b.boulder(tuple(at), (r * 2.0, r * 2.0, r * 1.5), slot, seed=seed, segments=6, rings=3,
              deviation=0.18)


# ---------------------------------------------------------------------------
# Maslinul
# ---------------------------------------------------------------------------

def build_olive(variant):
    """A: ~3,7 m, coroana ~3,2 m; B: ~5,1 m, coroana ~5,3 m (gabaritul vechi).

    Trunchiul principal e scurt si gros, se apleaca si se rasuceste, apoi se desface in
    doua-trei tulpini (tot rasucite) care duc coroana. Coroana: un dom rotunjit din smocuri
    mici, pe trei etaje + crestet, cu cateva locuri lasate goale (se vad crengile)."""
    big = variant == 1
    H = 5.05 if big else 3.72
    k = H / 5.05
    kw = 1.28 if big else 1.0   # B e mai LATA decat inalta (gabaritul vechi: 5,6 x 4,7 m)
    rnd = _lcg(701 + variant * 53)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()

    # --- trunchiul: scurt, gros, aplecat si rasucit ------------------------------
    split_z = 1.45 * k
    r0 = 0.40 * k
    lean = Vector((0.32 * k, 0.12 * k, 0.0))
    path, radii = [], []
    n = 8
    for i in range(n):
        u = i / (n - 1.0)
        kink = Vector((0.10 * k * math.sin(u * math.pi * 2.1), 0.08 * k * math.sin(u * math.pi * 1.3 + 0.7), 0.0))
        path.append(lean * (u ** 1.3) + kink * (1.0 - 0.3 * u) + Vector((0.0, 0.0, split_z * u)))
        radii.append(r0 * (1.0 - 0.30 * u) * (1.0 + 0.08 * math.sin(u * 8.0)))
    twisted_trunk(tr, path, radii, GROOVE, CREST, segments=12, flutes=3, depth=0.26,
                  turns=0.9, crest=0.10, phase=0.6 + variant)
    root_flare(tr, r0, 4, BARK, seed=71 + variant, height=0.45 * k, reach=1.7, thick=0.17 * k,
               segments=5, toe=True)
    # noduri (umflaturi) pe trunchi: lemnul batran de maslin e plin de ele
    for j in range(3 if big else 2):
        u = 0.25 + 0.25 * j + rnd() * 0.1
        i = min(n - 2, int(u * (n - 1)))
        p = path[i].lerp(path[i + 1], u * (n - 1) - i)
        a = rnd() * 2.0 * math.pi
        rr = radii[i] * 0.85
        _burl(tr, p + Vector((math.cos(a) * rr, math.sin(a) * rr, 0.0)), radii[i] * 0.45,
              GROOVE, seed=90 + j + variant * 7)

    # --- tulpinile secundare: 3 (B) / 2 (A), rasucite, din capul trunchiului --------
    head = path[-1]
    crown_c = Vector((head.x * 0.6, head.y * 0.6, 0.0))
    stems = 3 if big else 2
    tops = []
    for s in range(stems):
        a = 2.0 * math.pi * s / stems + 0.5 + rnd() * 0.5
        d = Vector((math.cos(a), math.sin(a), 0.0))
        top = crown_c + d * (0.95 * k) + Vector((0.0, 0.0, 3.05 * k + rnd() * 0.25 * k))
        sp = [head - Vector((0, 0, 0.15 * k)), head.lerp(top, 0.45) + d * (0.25 * k), top]
        twisted_trunk(tr, sp, [radii[-1] * 0.72, radii[-1] * 0.55, radii[-1] * 0.36], GROOVE,
                      CREST, segments=9, flutes=3, depth=0.20, turns=0.8, crest=0.05,
                      phase=1.7 * s, flat_start=False)
        tops.append(top)

    # --- smocurile: dom rotunjit, usor rar ---------------------------------------
    # (cx, cy, cz, ax, ay, az_sus, az_jos)
    zc = 3.55 * k          # centrul domului
    R = 1.55 * k * kw      # raza orizontala a domului (centrele smocurilor)
    pads = [(crown_c.x, crown_c.y, zc + 1.0 * k, 0.62 * k, 0.58 * k, 0.40 * k, 0.30 * k)]
    rings = ((zc + 0.55 * k, R * 0.62, 5 if big else 4),
             (zc - 0.02 * k, R * 1.00, 8 if big else 6),
             (zc - 0.62 * k, R * 0.78, 6 if big else 5))
    # goluri: in etajul de mijloc unul (A) sau doua (B) smocuri lipsa, in cel de jos
    # unul -- prin ele se vad crengile (coroana „usor rara”, nu glob plin)
    for ri, (z, r, m) in enumerate(rings):
        off = rnd() * 2.0 * math.pi
        first = int(rnd() * m)
        skip = set()
        if ri == 1:
            skip = {first, (first + m // 2) % m} if big else {first}
        elif ri == 2:
            skip = {first}
        for i in range(m):
            if i in skip:
                continue
            a = off + 2.0 * math.pi * i / m + (rnd() - 0.5) * 0.35
            rr = r * (0.88 + rnd() * 0.22)
            ax = (0.56 + rnd() * 0.16) * k * (1.0 + (kw - 1.0) * 0.4)
            pads.append((crown_c.x + math.cos(a) * rr, crown_c.y + math.sin(a) * rr * 0.92,
                         z + (rnd() - 0.5) * 0.25 * k, ax, ax * (0.85 + rnd() * 0.2),
                         0.40 * k, 0.30 * k))

    # --- crengi: de la varful tulpinilor spre fiecare smoc --------------------------
    for p in pads:
        pv = Vector((p[0], p[1], p[2] - p[6] * 0.5))
        kn = min(tops, key=lambda q: (q - pv).length)
        mid = kn.lerp(pv, 0.5) + Vector((0.0, 0.0, 0.10 * k))
        limb(tr, [kn, mid, kn.lerp(pv, 0.85)], 0.075 * k, 0.03 * k, BARK, segments=5)

    for i, p in enumerate(pads):
        pad_mass(cr, p, OLIVE_MASS, seg=8, seed=500 + i + variant * 40, lobe=0.16)
    core_lens(co, pads, OLIVE_MASS, shrink=0.80, seg=9)
    count = 400 if big else 280
    size = (0.48, 0.66) if big else (0.42, 0.58)
    made = sf_leaf_cards(lv, pads, OLIVE_MASS, count, OLIVE_CARDS[0],
                         accent_hex=OLIVE_CARDS[1], seed=730 + variant, size=size,
                         shell=(0.80, 1.08), spray=0.08, below=0.35, accent=0.15,
                         radial=0.35, shade_lo=0.46)
    mean = (size[0] + size[1]) * 0.5
    nm = "StrOlive_" + "AB"[variant]
    CARD_AREA[nm] = (made, made * mean * mean)
    print("  %s: %d smocuri, %d carduri" % (nm, len(pads), made))
    return [tr.to_object(nm + "_Trunk"), cr.to_object(nm + "_Crown"),
            co.to_object(nm + "_Core"), lv.to_object(nm + "_Leaves")]


# ---------------------------------------------------------------------------
# Smochinul
# ---------------------------------------------------------------------------

def build_fig():
    """Arbore de masa, jos si lat: patru tulpini netede din aceeasi talpa, care se
    desfac in evantai; coroana un dom bombat din perne mari care se ating si care coboara
    pana la ~1,2 m de sol (pe margini atarna aproape de pamant)."""
    H = 4.15
    rnd = _lcg(907)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    cx, cy = 0.25, 0.10                 # centrul coroanei (usor decalat, ca vechiul GLB)

    # --- tulpinile: din aceeasi talpa, in evantai --------------------------------
    tops = []
    for s in range(4):
        a = 2.0 * math.pi * s / 4 + 0.35 + (rnd() - 0.5) * 0.4
        d = Vector((math.cos(a), math.sin(a), 0.0))
        base = d * 0.12
        top = Vector((cx, cy, 0.0)) + d * (1.00 + rnd() * 0.20) + Vector((0, 0, 2.30 + rnd() * 0.3))
        mid = base.lerp(top, 0.45) + Vector((0, 0, 0.15)) - d * 0.15
        tr.taper_sweep([base, mid, top], [0.17, 0.13, 0.08], BARK, segments=7)
        tops.append(top)
    root_flare(tr, 0.30, 5, BARK, seed=93, height=0.40, reach=1.8, thick=0.14, segments=5,
               toe=True)

    # --- coroana: dom des, perne mari care se ating ------------------------------
    pads = [(cx, cy, 3.55, 0.90, 0.86, 0.50, 0.42)]
    for (z, r, m, ax0, azu, azd) in ((3.10, 0.85, 5, 0.82, 0.48, 0.42),
                                     (2.45, 1.42, 7, 0.82, 0.50, 0.46),
                                     (1.72, 1.52, 7, 0.76, 0.44, 0.40)):
        off = rnd() * 2.0 * math.pi
        for i in range(m):
            a = off + 2.0 * math.pi * i / m + (rnd() - 0.5) * 0.3
            rr = r * (0.92 + rnd() * 0.14)
            ax = ax0 * (0.92 + rnd() * 0.18)
            pads.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr, z + (rnd() - 0.5) * 0.2,
                         ax, ax * (0.9 + rnd() * 0.15), azu, azd))
    for p in pads:
        pv = Vector((p[0], p[1], p[2] - p[6] * 0.5))
        kn = min(tops, key=lambda q: (q - pv).length)
        limb(tr, [kn, kn.lerp(pv, 0.5) + Vector((0, 0, 0.12)), kn.lerp(pv, 0.85)], 0.07, 0.03,
             BARK, segments=5)
    for i, p in enumerate(pads):
        pad_mass(cr, p, FIG_MASS, seg=8, seed=600 + i, lobe=0.12)
    core_blob(co, (cx, cy, 2.60), 1.55, 1.50, 1.00, FIG_MASS)
    core_lens(co, pads[-7:], FIG_MASS, shrink=0.72, seg=9)
    count = 190
    size = (0.85, 1.15)
    made = sf_leaf_cards(lv, pads, FIG_MASS, count, FIG_CARDS[0], accent_hex=FIG_CARDS[1],
                         seed=930, size=size, shell=(0.82, 1.06), spray=0.04, below=0.50,
                         accent=0.20, radial=0.45, shade_lo=0.48)
    mean = (size[0] + size[1]) * 0.5
    CARD_AREA["StrFig"] = (made, made * mean * mean)
    print("  StrFig: %d perne, %d carduri" % (len(pads), made))
    return [tr.to_object("StrFig_Trunk"), cr.to_object("StrFig_Crown"),
            co.to_object("StrFig_Core"), lv.to_object("StrFig_Leaves")]


# ---------------------------------------------------------------------------
# post: carduri, miez pe tonul umbrei, dungile trunchiului
# ---------------------------------------------------------------------------

def _post_with(core_tint):
    def _post(objs):
        card_post(objs)
        for o in objs:
            me = o.data
            if o.name.endswith("_Core"):
                ca = me.color_attributes.get("AO")
                for d in ca.data:
                    v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                    d.color = (v * core_tint[0], v * core_tint[1], v * core_tint[2], 1.0)
            elif o.name.endswith("_Trunk"):
                # slotul fiecarei fete din UV (colapsat pe centrul slotului)
                uv = me.uv_layers.active.data
                acc = [0.0] * len(me.vertices)
                cnt = [0] * len(me.vertices)
                for poly in me.polygons:
                    slot = int(uv[poly.loop_start].uv.x * SLOTS)
                    t = TRUNK_TONE.get(slot, 1.0)
                    for vi in poly.vertices:
                        acc[vi] += t
                        cnt[vi] += 1
                ca = me.color_attributes.get("AO")
                for i, d in enumerate(ca.data):
                    f = acc[i] / cnt[i] if cnt[i] else 1.0
                    # AO-ul copt se pastreaza doar pe jumatate: dungile (f) trebuie sa
                    # bata umbrirea de contact, altfel sub clasa `bark` nu se citesc
                    a = 0.50 + 0.50 * d.color[0]
                    d.color = (a * f, a * f, a * f, 1.0)
    return _post


clear_built()
emit_sf(build_olive(0) + build_olive(1), "trees/olive_tree.glb", AO_TREE, smooth=SMOOTH_TREE,
        budget=5600, post=_post_with(OLIVE_CORE_TINT), blend="str_olive_tree.blend",
        kit="stromboli")
clear_built()
emit_sf(build_fig(), "trees/fig_tree.glb", AO_TREE, smooth=SMOOTH_TREE, budget=2800,
        post=_post_with(FIG_CORE_TINT), blend="str_fig_tree.blend", kit="stromboli")

for nm, (n, area) in CARD_AREA.items():
    print("  %-12s %4d carduri, %.0f m2 de carduri" % (nm, n, area))
if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
