"""Transfagarasan -- FAGII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco dus in
padurea carpatina de pe Arges, aceeasi specie si aceleasi cote ca in kitul din oct 2026).

  transfagarasan/plants/beech_tree_a.glb   fag european de padure, ~11,5 m, coroana ~10,3 x 10,7 m
  transfagarasan/plants/beech_tree_b.glb   fag de margine, bifurcat, aplecat spre +X, ~10,3 m,
                                           coroana ~10,0 x 6,9 m

Inlocuieste cei doi fagi din bulgari ai lui `build_tf_plants.py` (care pastreaza jnepenii,
bujorul si afinul: n-au frunzis de punctat). Cotele raman cele vechi (masurate cu verify_glb pe
GLB-urile din oct 2026): Track21 are 14 fagi pusi ca nod si ~300 in stoluri `FlockProp`, la
scara lor. Molizii (`trees/alpine_pines.glb`, comuni cu Alpii) NU sunt aici.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   trunchi + brate, pe atlas (ASPHALT_EDGE gri, cu dungi MARBLE_GREY)
  `*_Crown`   masa de departe (perne); WorldProp o ascunde pe arborii pusi ca nod, stolurile o
              poarta pe exemplarele de peste 70 m de sosea (FlockProp.stipple_near_m)
  `*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Numele de nod incep cu `TfBeech_A_` / `TfBeech_B_`: kitul vechi avea `Beech_Bark` /
`Beech_Leaves`, iar fagul sudic din Fiordland are deja `Beech_A_*` (alt fisier, alta specie).

FAGUL EUROPEAN (Fagus sylvatica), decizia coordonatorului: trunchi DREPT si NETED, GRI-argintiu
(semnul speciei), care se desface sus in brate in EVANTAI; coroana lata, bombata si DEASA, verde
proaspat mediu, mai deschis si mai cald decat molizii de langa el. Arbore de masa: pernele se
ating, coroana e inchisa de jur imprejur, iar un miez continuu tine masa de departe.

Bugetul e ARIA cardurilor, nu triunghiurile (arborii pusi ca nod se coc fara LOD pe distanta,
iar stolurile deseneaza cardurile pe toate exemplarele de langa sosea). Build-ul o tipareste.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_transfagarasan_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

# Trunchiul: runda 1 pe ASPHALT_EDGE (#696765) iesea brun-mov sub soarele cald al temei; runda 3
# pe PAINTED (#7692A8, care in soare se neutralizeaza spre gri) iesea albastru-otel in umbra
# padurii (0.61). Acum corpul pe MARBLE_GREY (#B8B4AC: in soare gri-argintiu cald, sub coroana
# AO-ul il coboara spre gri mediu) cu dungi PAINTED: gri-argintiu cu pete reci, ca scoarta de fag.
BARK = MARBLE_GREY             # 29: corpul trunchiului si bratele
BARK_LIGHT = PAINTED           # 11: dungile `twisted_trunk` (petele reci ale scoartei)
TWIG = ASPHALT_EDGE            # 6: crengile subtiri (griurile reci ies albastrui in umbra pe
                               # piese subtiri, lectia valului 1)
GREEN = CACTUS_GREEN           # 12: masa de departe (verde cald, ca tf_beech #5E8A3A)
CORE_GREEN = TROPICAL_GREEN    # 21: miezul (pe 12 iesea oliv-brun, fara albastru)

AO_TREE = dict(gradient="vertical", samples=20, dist=4.0, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe crestete), culoare ABSOLUTA (sRGB hex).
# Verde proaspat mediu, cald (frunza de fag), sclipiri verde-galbui.
BEECH_CARDS = ("4E8A2C", "94BE4E")

# Cotele vechi (verify_glb pe kitul din oct 2026, axe Blender): latime X, adancime Y, inaltime.
BEECH_DIMS = ((10.27, 10.70, 11.55), (10.04, 6.92, 10.32))
# Aria cardurilor (m2) e costul: ~315 fagi pe pista, aproape toti langa sosea.
BEECH_CARDS_N = (400, 330)
BEECH_CARD_SIZE = ((0.95, 1.25), (0.90, 1.18))

# Miezul: tonul punctelor din umbra (vezi build_jodhpur_trees.py / build_fiordland_trees.py),
# nu CORE_SHADE (rosu-inchis, pentru artari), care pe verde iese aproape negru.
# Runda 1: pe CACTUS_GREEN cu (0.62, 0.64, 0.50) si AO-ul copt (miezul e INCHIS in coroana, deci
# AO-ul lui cade pe podea) iesea (24, 45, 0) pe captura, fata de cardurile din umbra (~32, 80, 39):
# un bulgare oliv-negru cu forma. Acum: slotul 21, AO aproape neutralizat (CORE_AO_KEEP).
# Runda 2: (0.70, 0.80, 0.63) iesea (8-12, 56, 0-8), verde adanc fara rosu si albastru langa
# cardurile din umbra (16-24, 64, 32): lespezi saturate in golurile de sus. Mai mult R si B.
CORE_TINT = (0.95, 0.84, 1.0)
CORE_AO_KEEP = 0.20
# Masa de departe: un arbore cu carduri are goluri si carduri in umbra, deci citeste mai
# inchis decat o masa plina de aceeasi culoare (lectia Machu Picchu). Tenta LINIARA.
CROWN_TINT = (1.0, 1.0, 1.0)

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
    """`assemble(k)` -> [Builder]; itereaza k = (kx, ky, kz) pana cand cutia ansamblului
    nimereste `target` (latime, adancime, inaltime)."""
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


def _ring(pads, rnd, cx, cy, z, rx, ry, n, ax0, azu, azd, phase=0.0, jitter_z=0.30):
    a0 = phase + rnd() * 0.4
    for i in range(n):
        a = a0 + 2.0 * math.pi * i / n + (rnd() - 0.5) * 0.35
        rr = 0.90 + 0.18 * rnd()
        ax = ax0 * (0.90 + 0.20 * rnd())
        pads.append((cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr,
                     z + (rnd() - 0.5) * jitter_z, ax, ax * (0.90 + 0.16 * rnd()), azu, azd))


def beech_layout(variant):
    """Pernele (cx, cy, cz, ax, ay, azu, azd), nescalate. Dom lat si inchis: un inel jos (fusta
    coroanei, cel mai lat), un inel la mijloc, un inel sus si crestetul; pernele vecine se
    intrepatrund, deci din niciun unghi nu se vede cer prin coroana."""
    rnd = _lcg(2101 + variant * 61)
    pads = []
    if variant == 0:
        cx, cy = 0.10, 0.35
        _ring(pads, rnd, cx, cy, 5.45, 3.55, 3.55, 8, 1.85, 1.15, 0.85)
        _ring(pads, rnd, cx, cy, 7.45, 3.05, 3.05, 7, 1.85, 1.15, 0.85, phase=0.4)
        _ring(pads, rnd, cx, cy, 9.25, 1.85, 1.85, 5, 1.70, 1.05, 0.80, phase=0.9)
        pads.append((cx, cy, 10.35, 1.75, 1.65, 1.00, 0.80))
    else:
        # fag de margine: coroana mai ingusta pe Y, mai multa masa pe +X (spre lumina),
        # o perna joasa iesita pe +X, una mica pe -X
        cx, cy = 1.05, 0.55
        _ring(pads, rnd, cx, cy, 5.30, 3.15, 2.05, 7, 1.70, 1.05, 0.80)
        _ring(pads, rnd, cx, cy, 7.05, 2.55, 1.65, 6, 1.70, 1.05, 0.80, phase=0.5)
        pads.append((cx - 0.45, cy - 0.15, 8.65, 1.60, 1.40, 0.95, 0.75))
        pads.append((cx + 0.75, cy + 0.25, 8.45, 1.55, 1.35, 0.95, 0.75))
        pads.append((cx + 3.30, cy - 0.10, 4.70, 1.45, 1.25, 0.85, 0.65))
    return pads


def build_beech(variant):
    W, D, H = BEECH_DIMS[variant]
    raw = beech_layout(variant)
    rb = _lcg(2301 + variant * 17)
    n_arms = 5 if variant == 0 else 0
    arm_ang = [2.0 * math.pi * i / 5 + 0.3 + (rb() - 0.5) * 0.4 for i in range(5)]
    arm_rise = [rb() for _ in range(5)]

    def assemble(k):
        kx, ky, kz = k
        pads = [(p[0] * kx, p[1] * ky, p[2] * kz, p[3] * kx, p[4] * ky, p[5] * kz, p[6] * kz)
                for p in raw]
        tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
        knots = []
        if variant == 0:
            # trunchi drept si neted pana la ~3,4 m, cu dungi argintii abia rasucite
            fork = Vector((0.04, 0.03, 3.40 * kz))
            twisted_trunk(tr, [(0.0, 0.0, 0.0), (0.01, 0.01, 1.3 * kz), (0.03, 0.02, 2.4 * kz),
                               tuple(fork)], [0.40, 0.35, 0.33, 0.31], BARK, BARK_LIGHT,
                          segments=10, flutes=3, depth=0.035, turns=0.10, crest=0.50)
            root_flare(tr, 0.40, 5, BARK, seed=31, height=0.85, reach=1.55, thick=0.20,
                       segments=6, toe=True)
            # bratele in EVANTAI: urca abrupt din furca si se deschid spre inelul de jos
            ccx, ccy = 0.10 * kx, 0.35 * ky
            for i in range(n_arms):
                a = arm_ang[i]
                d = Vector((math.cos(a), math.sin(a), 0.0))
                knot = Vector((ccx, ccy, 0.0)) + Vector((d.x * 2.0 * kx, d.y * 2.0 * ky,
                                                         (6.0 + 0.8 * arm_rise[i]) * kz))
                mid = fork + Vector((d.x * 0.75 * kx, d.y * 0.75 * ky, 1.25 * kz))
                tr.taper_sweep([fork - Vector((0, 0, 0.25)), mid, knot], [0.22, 0.17, 0.10],
                               BARK, segments=7)
                knots.append(knot)
            # conducatorul din mijloc, spre crestet
            lead = Vector((ccx, ccy, 8.6 * kz))
            tr.taper_sweep([fork, fork.lerp(lead, 0.5) + Vector((0.15, -0.1, 0.0)), lead],
                           [0.20, 0.14, 0.07], BARK, segments=6)
            knots.append(lead)
        else:
            # fag de margine: trunchi aplecat ~5 grade spre +X, furca la 2,8 m in doi
            # conducatori divergenti (cel spre +X mai lung si mai culcat)
            t = math.tan(math.radians(5.0))
            fork = Vector((2.8 * kz * t, 0.0, 2.8 * kz))
            twisted_trunk(tr, [(0.0, 0.0, 0.0), (1.4 * kz * t, 0.0, 1.4 * kz), tuple(fork)],
                          [0.40, 0.35, 0.32], BARK, BARK_LIGHT, segments=10, flutes=3,
                          depth=0.035, turns=0.10, crest=0.50)
            root_flare(tr, 0.40, 5, BARK, seed=37, height=0.80, reach=1.55, thick=0.20,
                       segments=6, toe=True)
            ends = [Vector((-0.55 * kx, 0.35 * ky, 6.6 * kz)), Vector((2.65 * kx, 0.55 * ky, 6.1 * kz))]
            mids = [Vector((-0.15 * kx, 0.15 * ky, 4.6 * kz)), Vector((1.55 * kx, 0.20 * ky, 4.1 * kz))]
            for e, m in zip(ends, mids):
                tr.taper_sweep([fork - Vector((0, 0, 0.2)), m, e], [0.27, 0.20, 0.11], BARK,
                               segments=7)
                knots.append(e)
            # bratul jos spre perna iesita pe +X
            low = Vector((3.4 * kx, 0.40 * ky, 4.7 * kz))
            limb(tr, [mids[1], mids[1].lerp(low, 0.5) + Vector((0, 0, 0.25 * kz)), low],
                 0.13, 0.06, TWIG, segments=5)
        # crengi spre pernele inelului de jos (de sus le ascunde miezul)
        zmin = min(p[2] for p in pads)
        for p in pads:
            if p[2] > zmin + 1.2 * kz:
                continue
            pv = Vector((p[0], p[1], 0.0))
            kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
            end = Vector((p[0], p[1], p[2] - p[6] * 0.4))
            if (Vector((end.x, end.y, 0)) - Vector((kn.x, kn.y, 0))).length < 0.5:
                continue
            limb(tr, [kn, kn.lerp(end, 0.5) + Vector((0, 0, 0.2 * kz)), kn.lerp(end, 0.85)],
                 0.08, 0.04, TWIG, segments=4)

        for i, p in enumerate(pads):
            pad_mass(cr, p, GREEN, seg=8, seed=700 + i + variant * 40, lobe=0.16)
        core_lens(co, pads, CORE_GREEN, shrink=0.74, seg=11)
        # MIEZUL CONTINUU in interiorul domului: opac, pe tonul umbrei si ieftin (80 tri);
        # el da masa de departe, nu cardurile (lectia Fiordland).
        zl = min(p[2] - p[6] for p in pads)
        zh = max(p[2] + p[5] for p in pads)
        mx = sum(p[0] for p in pads) / len(pads)
        my = sum(p[1] for p in pads) / len(pads)
        # raza pe MEDIA pernelor (ca la Fiordland): pe maxim iesea peste coaja de carduri
        rx = sum(abs(p[0] - mx) + p[3] * 0.5 for p in pads) / len(pads)
        ry = sum(abs(p[1] - my) + p[4] * 0.5 for p in pads) / len(pads)
        core_blob(co, (mx, my, (zl + zh) * 0.5 + 0.2 * kz), rx * 0.82, ry * 0.82,
                  (zh - zl) * 0.34, CORE_GREEN)
        made = sf_leaf_cards(lv, pads, GREEN, BEECH_CARDS_N[variant], BEECH_CARDS[0],
                             accent_hex=BEECH_CARDS[1], seed=2410 + variant,
                             size=BEECH_CARD_SIZE[variant], shell=(0.82, 1.08), spray=0.05,
                             below=0.35, accent=0.17, radial=0.35, shade_lo=0.44)
        assemble.made = made
        assemble.npads = len(pads)
        return [tr, cr, co, lv]

    (tr, cr, co, lv), k = _fit(assemble, (W, D, H))
    nm = "TfBeech_" + "AB"[variant]
    CARD_AREA[nm] = (assemble.made, _card_area(lv))
    print("  %s: %d perne, %d carduri, %.0f m2, k=%.3f %.3f %.3f" % (
        nm, assemble.npads, assemble.made, CARD_AREA[nm][1], *k))
    return (tr.to_object(nm + "_Trunk"), cr.to_object(nm + "_Crown"),
            co.to_object(nm + "_Core"), lv.to_object(nm + "_Leaves"))


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                v = 1.0 - CORE_AO_KEEP + CORE_AO_KEEP * v
                d.color = (v * CORE_TINT[0], v * CORE_TINT[1], v * CORE_TINT[2], 1.0)
        elif o.name.endswith("_Crown"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                c = d.color
                d.color = (c[0] * CROWN_TINT[0], c[1] * CROWN_TINT[1], c[2] * CROWN_TINT[2], 1.0)


def _emit_tree(fn, name, budget):
    clear_built()
    emit_sf(list(fn()), "plants/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE, budget=budget,
            post=_post, blend="tf_%s.blend" % name, kit="transfagarasan")


_emit_tree(lambda: build_beech(0), "beech_tree_a", 3400)
_emit_tree(lambda: build_beech(1), "beech_tree_b", 3000)

print()
for nm, (n, a) in CARD_AREA.items():
    print("  %-10s %4d carduri  %6.0f m2 de carduri" % (nm, n, a))

if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
