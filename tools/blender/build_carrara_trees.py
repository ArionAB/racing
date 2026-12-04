"""Carrara -- CASTANII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco dus pe
versantii Alpilor Apuani, aceeasi specie si aceleasi cote ca in kitul din oct 2026).

  carrara/plants/chestnut_tree_a.glb   castan de padure, ~10,7 m, coroana ~13,0 x 13,4 m
  carrara/plants/chestnut_tree_b.glb   castan batran de margine, aplecat ~6 grade spre +X,
                                       cu o craca rupta, ~10,0 m, coroana ~10,2 x 9,0 m

Inlocuieste cei doi castani din bulgari ai lui `build_crr_kit_a_lipsa.py` (care pastreaza
turnul, magazia si ginestra inflorita). Cotele raman cele vechi (masurate pe GLB-urile din
oct 2026): Track23 are 40 de castani pusi ca nod (zonele A, F, G, H) si ~800 in padurea
`MeshForest` (PadureMasa, zonele „castani *", 0,73-0,93 din tur), la scara lor.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   trunchi + brate, pe atlas (LOG_DARK cu dungi WOOD in spirala)
  `*_Crown`   masa de departe (perne); WorldProp o ascunde pe arborii pusi ca nod, padurea
              `MeshForest` o deseneaza peste `lod_m` (65 m) de cel mai apropiat arbore
  `*_Core`    miezul neluminat de sub carduri; el arunca si umbra coroanei
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Numele de nod incep cu `CrrChestnut_A_` / `CrrChestnut_B_`: kitul vechi avea `Chestnut_Bark` /
`Chestnut_Leaves`, iar maparile din world_prop.gd potrivesc pe prefix de NUME DE NOD.

CASTANUL COMESTIBIL (Castanea sativa) al Apuanilor, decizia coordonatorului: arbore MASIV,
trunchi SCURT si GROS cu scoarta brazdata in SPIRALA, care se desface jos in brate groase;
coroana lata, bombata, DEASA, din mase mari. Verde mediu, plin, de sfarsit de vara, cu sclipiri
galben-verzui pe crestete (amentii, frunza in soare). Arbore de masa: pernele se ating, coroana
e inchisa de jur imprejur, iar un miez continuu tine masa de departe. Pe marmura alba
coroanele trebuie sa ramana pete INCHISE, lizibile (tinta: ce se vedea pe ecran inainte).

Bugetul e ARIA cardurilor, nu triunghiurile: padurea are ~800 de castani, iar cei de pana la
65 m de camera poarta carduri (toate pana la `lod_near_m`, jumatate marite 1,35x pana la
`lod_m`). Build-ul o tipareste.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_carrara_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = LOG_DARK                # 28: corpul trunchiului si bratele (scoarta bruna, inchisa)
BARK_LIGHT = WOOD              # 9: crestele brazdelor rasucite (dungile deschise)
GREEN = CACTUS_GREEN           # 12: masa de departe
CORE_GREEN = MARBLE_GREY       # 29: miezul, pe gri NEUTRU colorat din CORE_TINT. Pe 21 iesea
                               # verde saturat (18, 59, 18) (runda 1), pe 12 brun (40, 29, 6)
                               # (runda 2): niciun slot verde n-are destul rosu SI albastru

AO_TREE = dict(gradient="vertical", samples=20, dist=4.0, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe crestete), culoare ABSOLUTA (sRGB hex).
# Tinta: coroanele de dinainte pe ecran (green_pixels pe capturile „inainte", 5 fractii):
# media (34-47, 41-56, 18-25), V 0,16-0,22 -- oliv inchis, pata lizibila pe marmura.
# Runda 1 ("3F5520" / "8C9C3A") iesea (35-43, 60-67, 21), V 0,24-0,27: prea verde si prea
# deschis (umbra rece a cardurilor, `sf_leaf_cards`, impinge nuanta spre verde).
# Runda 2 ("3E4220" / "8A8E38"): (40-49, 47-55, 24-27), cu ~12 % peste tinta si khaki.
# Runda 3 ("384020" / "7E8A34"): tot cu ~17 % peste tinta; sclipirile dau cea mai mare parte.
CHESTNUT_CARDS = ("343C1C", "6E7A2E")

# Cotele vechi (masurate pe kitul din oct 2026, axe Blender): latime X, adancime Y, inaltime.
CHESTNUT_DIMS = ((13.01, 13.41, 10.66), (10.20, 9.02, 10.01))
# Coordonator, dupa runda 7: cu 400 / 330 de carduri pe coroane de 13 / 10 m acoperirea era de
# ~1x, iar prin goluri se vedeau lentilele miezului ca planuri plate inchise (castanul de la
# start, 0.03, in contralumina; un varf de lentila iesea peste contur). Carrara avea rezerva
# (mediana GPU 0,33 -> 0,33), deci +35% carduri si lentilele trase spre interior (0,66 -> 0,54).
CHESTNUT_CARDS_N = (540, 440)
CHESTNUT_CARD_SIZE = ((1.00, 1.30), (0.95, 1.25))

# Miezul: tonul punctelor din umbra (lectia valului 1), nu CORE_SHADE (rosu-inchis, artari).
# Runda 1 (slot 21, (0.95, 0.84, 1.0)) iesea (18, 59, 18) langa cardurile din umbra
# (28-32, 40-43, 18-22): lespezi verzi saturate; runda 2 (slot 12, (0.98, 0.35, 1.0)) brun
# (40, 29, 6); runda 3 (slot 29, (0.16, 0.22, 0.27)) albastru-ardezie (30, 38, 41).
# Runda 4 (0.18, 0.20, 0.075): oliv bun, dar mai inchis decat cardurile din umbra, cu
# muchiile lentilelor vizibile. Tinta (33, 36, 18); tenta pe gri neutru, potrivita pe captura.
# Runda 5 (0.22, 0.25, 0.09): (37-41, 40-44, 12-13), usor brun langa cardurile din umbra.
CORE_TINT = (0.22, 0.28, 0.12)
CORE_AO_KEEP = 0.20
# Masa de departe: un arbore cu carduri are goluri si carduri in umbra, deci citeste mai
# inchis decat o masa plina de aceeasi culoare (lectia Machu Picchu). Tenta LINIARA.
# Runda 1 (1, 1, 1): fetele luminate (80-118, 92-136, 13-25), cu mult peste arborele cu
# carduri (39, 46, 21 tinta).
# Runda 2 (0.42, 0.32, 1.0): pe tonul arborelui cu carduri (47, 53, 27 / 26 la 0,87).
# Runda 4 (0.38, 0.30, 0.90): (43, 50, 23) fata de (41, 46, 18) cu carduri, prea albastru.
CROWN_TINT = (0.37, 0.28, 0.70)
# Perna de departe fata de perna cardurilor: n-are grosimea cojii de carduri, se umfla putin.
FAR_XY_K, FAR_UP_K, FAR_DN_K = 1.10, 1.15, 1.10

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


def _shear(builders, lean_deg):
    """Aplecarea arborelui spre +X: x += z * tan(lean); baza ramane pe origine."""
    k = math.tan(math.radians(lean_deg))
    for b in builders:
        for v in b.bm.verts:
            v.co.x += v.co.z * k


def chestnut_layout(variant):
    """Pernele (cx, cy, cz, ax, ay, azu, azd), nescalate. Dom LAT si turtit (castanul e mai lat
    decat inalt), din mase MARI: un inel jos lat (fusta coroanei, sprijinita pe bratele
    groase), un inel la mijloc, un inel sus si crestetul. Pernele vecine se intrepatrund."""
    rnd = _lcg(3101 + variant * 59)
    pads = []
    if variant == 0:
        cx, cy = -0.35, 0.10
        _ring(pads, rnd, cx, cy, 5.20, 4.35, 4.45, 9, 2.15, 1.50, 1.00)
        _ring(pads, rnd, cx, cy, 7.05, 3.25, 3.30, 7, 2.10, 1.45, 0.95, phase=0.35)
        _ring(pads, rnd, cx, cy, 8.65, 1.85, 1.85, 5, 1.95, 1.35, 0.90, phase=0.9)
        pads.append((cx, cy, 9.55, 1.95, 1.85, 1.30, 0.90))
    else:
        # castan batran de margine: mai multa masa spre +X (lumina), o perna joasa iesita pe
        # +X (aproape pana la 4 m de sol), crestet lat; latura -X are craca rupta, deci
        # coroana e mai scurta acolo
        cx, cy = 1.35, -0.05
        _ring(pads, rnd, cx, cy, 5.10, 3.20, 2.85, 8, 1.95, 1.40, 0.95)
        _ring(pads, rnd, cx, cy, 6.85, 2.35, 2.05, 6, 1.90, 1.35, 0.90, phase=0.5)
        pads.append((cx - 0.30, cy + 0.20, 8.35, 1.85, 1.65, 1.25, 0.85))
        pads.append((cx + 0.85, cy - 0.30, 8.05, 1.70, 1.55, 1.25, 0.85))
        pads.append((cx + 3.20, cy + 0.15, 4.45, 1.65, 1.45, 1.15, 0.80))
    return pads


def build_chestnut(variant):
    W, D, H = CHESTNUT_DIMS[variant]
    raw = chestnut_layout(variant)
    rb = _lcg(3301 + variant * 23)
    n_arms = 5 if variant == 0 else 3
    arm_ang = [2.0 * math.pi * i / n_arms + 0.25 + (rb() - 0.5) * 0.45 for i in range(n_arms)]
    arm_rise = [rb() for _ in range(n_arms)]

    def assemble(k):
        kx, ky, kz = k
        pads = [(p[0] * kx, p[1] * ky, p[2] * kz, p[3] * kx, p[4] * ky, p[5] * kz, p[6] * kz)
                for p in raw]
        tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
        knots = []
        ccx = sum(p[0] for p in pads) / len(pads)
        ccy = sum(p[1] for p in pads) / len(pads)
        if variant == 0:
            # trunchi SCURT si GROS (O 1,1 m), brazde adanci rasucite in spirala, furca la 2,5 m
            fork = Vector((0.05, 0.03, 2.50 * kz))
            twisted_trunk(tr, [(0.0, 0.0, 0.0), (0.02, 0.01, 1.2 * kz), tuple(fork)],
                          [0.56, 0.48, 0.45], BARK, BARK_LIGHT, segments=15, flutes=5,
                          depth=0.15, turns=0.45, crest=0.22)
            root_flare(tr, 0.56, 5, BARK, seed=41, height=0.65, reach=1.6, thick=0.26,
                       segments=6, toe=True)
        else:
            # mai gros si mai scurt (O 1,25 m), rasucit mai tare; furca la 2,2 m
            fork = Vector((0.04, 0.0, 2.20 * kz))
            twisted_trunk(tr, [(0.0, 0.0, 0.0), (0.02, 0.0, 1.1 * kz), tuple(fork)],
                          [0.62, 0.54, 0.50], BARK, BARK_LIGHT, segments=15, flutes=5,
                          depth=0.17, turns=0.60, crest=0.22, phase=0.8)
            root_flare(tr, 0.62, 5, BARK, seed=47, height=0.70, reach=1.6, thick=0.28,
                       segments=6, toe=True)
        # BRATELE GROASE: pleaca din furca aproape orizontal si se ridica spre capete, sub
        # inelul de jos al coroanei (se vad intre sol si frunzis)
        zmin = min(p[2] for p in pads)
        for i in range(n_arms):
            a = arm_ang[i]
            if variant == 1:
                a = (0.15, 1.75, -1.65)[i]     # +X lung, +Y si -Y; -X e craca rupta
            d = Vector((math.cos(a), math.sin(a), 0.0))
            reach = (2.9 if variant == 0 else (3.3, 2.2, 2.2)[i])
            knot = Vector((ccx * (0.6 if variant else 0.0) + d.x * reach * kx,
                           ccy * 0.5 + d.y * reach * ky,
                           zmin - 0.25 * kz + 0.45 * arm_rise[i] * kz))
            mid = fork + Vector((d.x * reach * 0.45 * kx, d.y * reach * 0.45 * ky, 0.75 * kz))
            # bratele groase poarta si ele brazdele rasucite (runda 6: pe trunchiul scurt,
            # ascuns intre pinteni, dungile deschise abia se vedeau; 12 laturi / 4 caneluri)
            twisted_trunk(tr, [fork - Vector((0, 0, 0.30)), mid, knot],
                          [0.30, 0.22, 0.13] if variant == 0 else [0.33, 0.24, 0.14],
                          BARK, BARK_LIGHT, segments=12, flutes=4, depth=0.12, turns=0.40,
                          crest=0.30, phase=1.3 * i, flat_start=False)
            knots.append(knot)
        # conducatorul din mijloc, spre crestet
        lead = Vector((ccx, ccy, (8.3 if variant == 0 else 7.6) * kz))
        tr.taper_sweep([fork, fork.lerp(lead, 0.5) + Vector((0.15, -0.1, 0.0)), lead],
                       [0.26, 0.18, 0.08], BARK, segments=7)
        knots.append(lead)
        if variant == 1:
            # craca RUPTA spre -X: ciot gros, gol, fara frunzis (castanii batrani din Apuani au
            # aproape toti o craca moarta)
            stub = [fork - Vector((0, 0, 0.2)), fork + Vector((-1.0 * kx, -0.15, 0.75 * kz)),
                    fork + Vector((-1.75 * kx, -0.25, 1.15 * kz))]
            tr.taper_sweep(stub, [0.26, 0.19, 0.15], BARK, segments=7, cap_end=True)
        # crengi spre pernele inelului de jos (de sus le ascunde miezul)
        for p in pads:
            if p[2] > zmin + 1.2 * kz:
                continue
            pv = Vector((p[0], p[1], 0.0))
            kn = min(knots, key=lambda q: (Vector((q.x, q.y, 0.0)) - pv).length)
            end = Vector((p[0], p[1], p[2] - p[6] * 0.4))
            if (Vector((end.x, end.y, 0)) - Vector((kn.x, kn.y, 0))).length < 0.6:
                continue
            limb(tr, [kn, kn.lerp(end, 0.5) + Vector((0, 0, 0.2 * kz)), kn.lerp(end, 0.85)],
                 0.10, 0.05, BARK, segments=5)

        # Masa de departe (doar in padurea MeshForest, de la `lod_m` = 65 m). Treapta grosiera a
        # padurii (MeshForest._lod_variants) simplifica orice forma inchisa mica pana la cioburi
        # (runda 1: 22 de perne de 48 tri -> fete plate, verzi-deschise, cu goluri; lectia pinului
        # niwaki, Kyoto). O suprafata cu >= 12 componente de <= 40 de triunghiuri e insa citita ca
        # CARDURI: nu se simplifica, se pastreaza fiecare a treia componenta, intreaga. Deci pe
        # fiecare perna: intai perna mare (seg 5 = 30 tri, umflata, ea ramane), apoi doi lobi de
        # 36 tri ascunsi in ea (aruncati de padure; exista doar ca treapta sa aiba sub o treime
        # din intreg). Trunchiul adevarat supravietuieste singur (`far_lod_min_ratio` 0,12 pe
        # PadureMasa), deci nu trebuie trunchi-sursa ca la pin.
        for i, p in enumerate(pads):
            cx_, cy_, cz_, ax_, ay_, azu_, azd_ = p
            pad_mass(cr, (cx_, cy_, cz_, ax_ * FAR_XY_K, ay_ * FAR_XY_K, azu_ * FAR_UP_K,
                          azd_ * FAR_DN_K), GREEN, seg=5, seed=900 + i + variant * 40, lobe=0.12)
            for j in range(2):
                sgn = 1.0 if j == 0 else -1.0
                pad_mass(cr, (cx_ + sgn * ax_ * 0.25, cy_ - sgn * ay_ * 0.20, cz_, ax_ * 0.55,
                              ay_ * 0.55, azu_ * 0.55, azd_ * 0.55), GREEN, seg=6,
                         seed=1900 + i * 3 + j + variant * 90, lobe=0.10)
        core_lens(co, pads, CORE_GREEN, shrink=0.54, seg=11)
        # MIEZUL CONTINUU in interiorul domului: opac, pe tonul umbrei si ieftin (80 tri);
        # el da masa de departe, nu cardurile (lectia Fiordland).
        zl = min(p[2] - p[6] for p in pads)
        zh = max(p[2] + p[5] for p in pads)
        mx = sum(p[0] for p in pads) / len(pads)
        my = sum(p[1] for p in pads) / len(pads)
        rx = sum(abs(p[0] - mx) + p[3] * 0.5 for p in pads) / len(pads)
        ry = sum(abs(p[1] - my) + p[4] * 0.5 for p in pads) / len(pads)
        core_blob(co, (mx, my, (zl + zh) * 0.5 + 0.2 * kz), rx * 0.70, ry * 0.70,
                  (zh - zl) * 0.30, CORE_GREEN)
        made = sf_leaf_cards(lv, pads, GREEN, CHESTNUT_CARDS_N[variant], CHESTNUT_CARDS[0],
                             accent_hex=CHESTNUT_CARDS[1], seed=3410 + variant,
                             size=CHESTNUT_CARD_SIZE[variant], shell=(0.82, 1.08), spray=0.05,
                             below=0.35, accent=0.20, radial=0.35, shade_lo=0.42)
        if variant == 1:
            _shear([tr, cr, co, lv], 6.0)
        assemble.made = made
        assemble.npads = len(pads)
        return [tr, cr, co, lv]

    (tr, cr, co, lv), k = _fit(assemble, (W, D, H))
    nm = "CrrChestnut_" + "AB"[variant]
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
            post=_post, blend="crr_%s.blend" % name, kit="carrara")


_emit_tree(lambda: build_chestnut(0), "chestnut_tree_a", 5000)
_emit_tree(lambda: build_chestnut(1), "chestnut_tree_b", 4000)

print()
for nm, (n, a) in CARD_AREA.items():
    print("  %-14s %4d carduri  %6.0f m2 de carduri" % (nm, n, a))

if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
