"""Fiordland -- ARBORII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco
dus in padurea umeda din Noua Zeelanda, aceleasi specii si aceleasi cote ca in kitul
din build_fiordland_forest.py).

  fiordland/plants/beech_{a,b,c}.glb   fag sudic (Nothofagus) 7,5 / 10,6 / 14,3 m
  fiordland/plants/rata_tree.glb       rata in floare (southern rata), 5 m

Inlocuieste fagii si rata din `build_fiordland_forest.py` (care pastreaza fagul uscat,
tussock-ul, ciotul, busteanul de pe mal si balustrada podului: n-au frunzis de punctat).
Inaltimile si latimile coroanelor raman cele vechi (masurate pe GLB-urile din nov 2026):
scena Track16 are 304 de fagi si 13 rate pusi de mana la scara lor.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   trunchi + crengi, LOG_DARK (in joc clasa `bark_beech`, ca inainte)
  `*_Crown`   masa de departe (perne turtite); WorldProp o ascunde pe arborii pusi ca nod
  `*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)

Numele de nod au prefixul speciei (`Beech_A_`, `Rata_`): kitul vechi exporta `Trunk` /
`Crown` / `Crown.001`, nume generice pe care maparile pe prefix le-ar fi putut prinde.

FAGUL SUDIC (Nothofagus menziesii / cliffortioides): trunchi DREPT si inalt, coroana
din ETAJE orizontale de perne turtite, ca niste rafturi suprapuse, decalate intre ele,
cu aer intre etaje. Silueta vine din etaje (golurile dintre ele), nu din numarul de
carduri. Variantele difera prin inaltime, numar de etaje (4 / 5 / 6) si asimetrie.
Padurea are 304 fagi, cea mai deasa dintre pistele valului: aria cardurilor e tinuta
in partea de jos a plajei (vezi `BEECH_CARDS_N`).

RATA: dom lat si dens pe un trunchi scurt care se desface in brate; florile CARMIN
sunt sclipirile de pe crestetele luminate (`accent_hex` + `accent` mare), nu geometrie
separata. Kitul vechi le punea pe KERB_RED, rupte din coroana in world_prop.gd.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_fiordland_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

TRUNK = LOG_DARK               # 28: trunchiuri negre (in joc clasa `bark_beech`)
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul

AO_TREE = dict(gradient="vertical", samples=16, dist=5.0, low=0.42, high=1.0,
               power=0.85, floor=0.16)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe crestete). Fagul: verde inchis, usor
# oliv, de padure in ceata; sclipirile oliv-deschis (frunzele mici lucioase in lumina).
BEECH_CARDS = ("37562C", "62783F")
# Rata: verde inchis (frunza lucioasa, mai rece decat fagul) si florile carmin.
RATA_CARDS = ("2E5030", "B0172F")

# Cotele vechi (verify_glb pe kitul din nov 2026): latime X, adancime Y, inaltime, cota
# de unde incepe coroana.
BEECH_DIMS = ((6.0, 5.6, 7.5, 2.1), (8.0, 7.4, 10.6, 3.2), (11.0, 10.2, 14.3, 3.0))
BEECH_TIERS = (4, 5, 6)
# Aria cardurilor (m2) e costul: 304 fagi in scena. Tinta 350-450 m2 pe fag in medie.
BEECH_CARDS_N = (305, 365, 410)
BEECH_CARD_SIZE = ((0.77, 0.97), (0.87, 1.08), (0.92, 1.17))

CARD_AREA = {}

clear_built()


def _measure(builders):
    lo = [1e9] * 3
    hi = [-1e9] * 3
    for b in builders:
        for v in b.bm.verts:
            for i in range(3):
                lo[i] = min(lo[i], v.co[i])
                hi[i] = max(hi[i], v.co[i])
    return [hi[i] - lo[i] for i in range(3)]


def _fit(assemble, target, iters=4):
    """`assemble(k)` -> [Builder]; itereaza k = (kx, ky, kz) pana cand cutia
    ansamblului nimereste `target` (latime, adancime, inaltime)."""
    k = [1.0, 1.0, 1.0]
    for _ in range(iters):
        bs = assemble(k)
        d = _measure(bs)
        for b in bs:
            b.bm.free()
        for i in range(3):
            k[i] *= target[i] / max(d[i], 1e-6)
    return assemble(k), k


def _card_area(b):
    return sum(f.calc_area() for f in b.bm.faces)


# ---------------------------------------------------------------------------
# Fagul sudic
# ---------------------------------------------------------------------------

def beech_layout(variant):
    """Etajele, in unitati nescalate (latime ~= W, inaltime ~= H): lista de perne
    (cx, cy, cz, ax, ay, azu, azd) + indicele etajului fiecareia.

    Runda 3 (verdictul coordonatorului pe capturi): padurea umeda din Fiordland e o
    MASA inchisa cu contur valurit, nu etaje pe bat. Etajele raman doar ca LOBI pe
    contur: se ating intre ele (perne groase, pas vertical mic), inconjoara trunchiul
    pe tot cercul (nu un arc deschis intr-o parte), iar coroana e lata pe aproape
    toata inaltimea ei, rotunjita doar sus."""
    W, D, H, z0 = BEECH_DIMS[variant]
    R = W * 0.5
    T = BEECH_TIERS[variant]
    rnd = _lcg(6101 + variant * 53)
    s = H / 10.6
    asym = (0.14, 0.24, 0.20)[variant]
    pads, tier_of = [], []
    z_first = z0 - 0.15 * s
    z_last = H - 0.55 * s
    base_ang = rnd() * 2.0 * math.pi
    gap = (z_last - z_first) / (T - 1)
    for i in range(T):
        t = i / (T - 1)
        # lata pe aproape toata inaltimea, rotunjita sus
        rt = R * (0.80 + 0.20 * math.sin(math.pi * (0.25 + 0.75 * t))) * (0.92 + 0.14 * rnd())
        if i == T - 1:
            rt = R * (0.66 + 0.08 * rnd())
        z = z_first + gap * i + (rnd() - 0.5) * 0.20 * gap
        if i == T - 1:
            z -= 0.25 * gap
        # lobii etajelor se decaleaza (contur valurit), dar centrul ramane langa trunchi
        a_t = base_ang + i * 2.3 + rnd() * 0.8
        off = rt * asym * (0.6 + 0.6 * rnd())
        tcx, tcy = math.cos(a_t) * off, math.sin(a_t) * off
        n = 3 if i == T - 1 else 4
        a0 = a_t + rnd() * 0.6
        for j in range(n):
            # perne pe TOT cercul: din niciun unghi arborele nu e o jumatate
            a = a0 + 2.0 * math.pi * j / n + (rnd() - 0.5) * 0.45
            pr = rt * (0.38 + 0.14 * rnd())
            px, py = tcx + math.cos(a) * pr, tcy + math.sin(a) * pr
            ax = rt * (0.56 + 0.14 * rnd())
            ay = ax * (0.85 + 0.25 * rnd())
            azu = (0.58 + 0.12 * rnd()) * s
            azd = (0.32 + 0.06 * rnd()) * s
            pads.append((px, py, z + (rnd() - 0.5) * 0.25 * s, ax, ay, azu, azd))
            tier_of.append(i)
    return pads, tier_of


def build_beech(variant):
    W, D, H, z0 = BEECH_DIMS[variant]
    s = H / 10.6
    raw, tier_of = beech_layout(variant)
    r0 = (0.30, 0.38, 0.48)[variant]
    rl = _lcg(6301 + variant * 29)
    lean = Vector(((rl() - 0.5) * 0.35 * s, (rl() - 0.5) * 0.35 * s, 0.0))

    def assemble(k):
        kx, ky, kz = k
        pads = [(p[0] * kx, p[1] * ky, p[2] * kz, p[3] * kx, p[4] * ky, p[5] * kz, p[6] * kz)
                for p in raw]
        tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
        top_z = max(p[2] for p in pads)
        trunk_top = top_z - 0.25 * s
        tpts = [Vector((0.0, 0.0, 0.0)), Vector((0.0, 0.0, trunk_top * 0.18)),
                lean * 0.35 + Vector((0.0, 0.0, trunk_top * 0.45)),
                lean * 0.75 + Vector((0.0, 0.0, trunk_top * 0.75)),
                lean + Vector((0.0, 0.0, trunk_top))]
        tr.taper_sweep(tpts, [r0, r0 * 0.86, r0 * 0.72, r0 * 0.52, r0 * 0.22], TRUNK,
                       segments=7)
        root_flare(tr, r0, 4 + variant % 2, TRUNK, seed=61 + variant, height=0.75 * s,
                   reach=2.2, thick=r0 * 0.55, segments=5)

        def trunk_at(z):
            for a, b in zip(tpts, tpts[1:]):
                if a.z <= z <= b.z:
                    return a.lerp(b, (z - a.z) / max(b.z - a.z, 1e-6))
            return tpts[-1].copy()

        # crengi aproape ORIZONTALE, doar spre pernele celor doua etaje de jos: de sus
        # le ascunde miezul continuu, iar triunghiurile lor ar trece de buget
        for p, ti in zip(pads, tier_of):
            if ti > 1:
                continue
            c = Vector((p[0], p[1], p[2] - p[6] * 0.6))
            src = trunk_at(max(c.z - 0.55 * s, 0.5))
            if (Vector((c.x, c.y, 0)) - Vector((src.x, src.y, 0))).length < 0.4:
                continue
            mid = src.lerp(c, 0.5) + Vector((0.0, 0.0, 0.20 * s))
            limb(tr, [src, mid, src.lerp(c, 0.88)], 0.10 * s, 0.04 * s, TRUNK, segments=4)

        for i, p in enumerate(pads):
            pad_mass(cr, p, GREEN, seg=6, seed=300 + i + variant * 40, lobe=0.16)
        core_lens(co, pads, GREEN, shrink=0.86, seg=9)
        # MIEZUL CONTINUU de-a lungul trunchiului, in interiorul coroanei: opac,
        # intunecat si ieftin (80 tri), el da masa de la distanta, nu cardurile.
        # Fara el, intre etaje se vedea trunchiul gol si fundalul.
        zl = min(p[2] - p[6] for p in pads)
        zh = max(p[2] + p[5] for p in pads)
        rx = sum(abs(p[0]) + p[3] * 0.5 for p in pads) / len(pads)
        ry = sum(abs(p[1]) + p[4] * 0.5 for p in pads) / len(pads)
        core_blob(co, (lean.x * 0.6, lean.y * 0.6, (zl + zh) * 0.5), rx * 0.80, ry * 0.80,
                  (zh - zl) * 0.42, GREEN)
        made = sf_leaf_cards(lv, pads, GREEN, BEECH_CARDS_N[variant], BEECH_CARDS[0],
                             accent_hex=BEECH_CARDS[1], seed=610 + variant,
                             size=BEECH_CARD_SIZE[variant], shell=(0.80, 1.08),
                             spray=0.07, below=0.30, accent=0.20, radial=0.12,
                             shade_lo=0.40)
        assemble.made = made
        assemble.npads = len(pads)
        return [tr, cr, co, lv]

    (tr, cr, co, lv), k = _fit(assemble, (W, D, H))
    nm = "Beech_" + "ABC"[variant]
    CARD_AREA[nm] = (assemble.made, _card_area(lv))
    print("  %s: %d etaje, %d perne, %d carduri, %.0f m2, k=%.3f %.3f %.3f" % (
        nm, BEECH_TIERS[variant], assemble.npads, assemble.made, CARD_AREA[nm][1], *k))
    return (tr.to_object(nm + "_Trunk"), cr.to_object(nm + "_Crown"),
            co.to_object(nm + "_Core"), lv.to_object(nm + "_Leaves"))


# ---------------------------------------------------------------------------
# Rata in floare
# ---------------------------------------------------------------------------

def build_rata():
    """Dom LAT si DENS (latime 4,3 m pe 5 m inaltime), trunchi scurt (~35% din
    inaltime) care se desface in 4 brate. Perne bombate (nu turtite ca la fag), lipite
    intre ele: rata e o masa, fagul sunt rafturi. Florile carmin pe crestete."""
    W, D, H = 4.3, 4.2, 5.0
    rnd = _lcg(5401)
    raw = []
    # inelul de jos (cel mai lat), inelul de sus, crestetul
    for (z, r, n, ax0, azu, azd) in ((2.75, 1.30, 6, 0.95, 0.62, 0.45),
                                     (3.65, 0.80, 4, 0.92, 0.62, 0.45)):
        a0 = rnd() * 2.0 * math.pi
        for i in range(n):
            a = a0 + 2.0 * math.pi * i / n + (rnd() - 0.5) * 0.4
            rr = r * (0.88 + 0.22 * rnd())
            ax = ax0 * (0.90 + 0.22 * rnd())
            raw.append((math.cos(a) * rr, math.sin(a) * rr, z + (rnd() - 0.5) * 0.25,
                        ax, ax * (0.9 + 0.15 * rnd()), azu, azd))
    raw.append((0.05, -0.05, 4.25, 0.95, 0.90, 0.62, 0.45))

    def assemble(k):
        kx, ky, kz = k
        pads = [(p[0] * kx, p[1] * ky, p[2] * kz, p[3] * kx, p[4] * ky, p[5] * kz, p[6] * kz)
                for p in raw]
        tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
        split = Vector((0.0, 0.0, 1.75 * kz))
        tr.taper_sweep([(0.0, 0.0, 0.0), (0.05, 0.0, 0.9 * kz), tuple(split)],
                       [0.22, 0.19, 0.16], TRUNK, segments=6)
        root_flare(tr, 0.22, 3, TRUNK, seed=77, height=0.45, reach=2.0, thick=0.12,
                   segments=4)
        knots = []
        for i in range(4):
            a = 2.0 * math.pi * i / 4 + 0.4
            d = Vector((math.cos(a), math.sin(a), 0.0))
            knot = split + d * (0.75 * kx) + Vector((0.0, 0.0, 0.85 * kz))
            tr.taper_sweep([split - Vector((0, 0, 0.1)), split + d * (0.35 * kx) +
                            Vector((0, 0, 0.45 * kz)), knot], [0.12, 0.09, 0.06], TRUNK,
                           segments=5)
            knots.append(knot)
        for p in pads:
            pv = Vector((p[0], p[1], 0.0))
            kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
            end = Vector((p[0], p[1], p[2] - p[6] * 0.4))
            limb(tr, [kn, kn.lerp(end, 0.8)], 0.06, 0.03, TRUNK, segments=4)
        for i, p in enumerate(pads):
            pad_mass(cr, p, GREEN, seg=8, seed=500 + i, lobe=0.14)
        zs_lo = min(p[2] - p[6] for p in pads)
        zs_hi = max(p[2] + p[5] for p in pads)
        core_blob(co, (0.0, 0.0, (zs_lo + zs_hi) * 0.5 + 0.1 * kz), 1.55 * kx, 1.55 * ky,
                  (zs_hi - zs_lo) * 0.40, GREEN)
        made = sf_leaf_cards(lv, pads, GREEN, 240, RATA_CARDS[0], accent_hex=RATA_CARDS[1],
                             seed=540, size=(0.70, 0.92), shell=(0.82, 1.08), spray=0.06,
                             below=0.35, accent=0.42, radial=0.35, shade_lo=0.42)
        assemble.made = made
        assemble.npads = len(pads)
        return [tr, cr, co, lv]

    (tr, cr, co, lv), k = _fit(assemble, (W, D, H))
    CARD_AREA["Rata"] = (assemble.made, _card_area(lv))
    print("  Rata: %d perne, %d carduri, %.0f m2, k=%.3f %.3f %.3f" % (
        assemble.npads, assemble.made, CARD_AREA["Rata"][1], *k))
    return (tr.to_object("Rata_Trunk"), cr.to_object("Rata_Crown"),
            co.to_object("Rata_Core"), lv.to_object("Rata_Leaves"))


# Miezul fagilor, mai deschis decat CORE_SHADE (care trage spre rosu-inchis, pentru artari):
# in runda 3 pernele se ating si miezul continuu da masa padurii, dar cu tenta implicita iesea
# aproape negru si se citea ca lespezi orizontale intunecate intre straturile de carduri
# (portalul, 0.60). Aici ia tonul punctelor din umbra, deci se topeste in frunzis. Rata ramane
# pe tenta implicita (acceptata asa). Acelasi mecanism ca CORE_TINT din build_jodhpur_trees.py.
BEECH_CORE_TINT = (0.60, 0.64, 0.50)


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.startswith("Beech_") and o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                d.color = (v * BEECH_CORE_TINT[0], v * BEECH_CORE_TINT[1],
                           v * BEECH_CORE_TINT[2], 1.0)


def _emit_tree(fn, name, budget):
    clear_built()
    emit_sf(list(fn()), "plants/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE, budget=budget,
            post=_post, blend="fio_%s.blend" % name, kit="fiordland")


for v in range(3):
    _emit_tree(lambda v=v: build_beech(v), "beech_" + "abc"[v], 2600)
_emit_tree(build_rata, "rata_tree", 1600)

print()
for nm, (n, a) in CARD_AREA.items():
    print("  %-8s %4d carduri  %6.0f m2 de carduri" % (nm, n, a))

if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
