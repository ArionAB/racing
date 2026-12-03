"""Kyoto -- PINUL NIWAKI CU COROANA PUNCTATA (dec 2026; ultimul arbore al pistei pe stilul
vechi: artarii si ginkgo-ul au trecut pe carduri in nov 2026, in build_kyoto_trees.py).

  kyoto/plants/niwaki_pine.glb   pin japonez de gradina tuns in NORI, ~5,1 m x ~8,7 m

Inlocuieste `build_niwaki_pine` din build_kyoto_trees.py (care nu-l mai scrie). Fisierul,
inaltimea si latimea raman cele vechi: gen_decor_kyoto_f.gd / _h.gd il asaza si il scaleaza
(0,8-1,6) dupa ele, in gradina F (39 de noduri), in CityFill-ul din H si in padurea MeshForest.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `Niwaki_Trunk`   trunchi + crengi (in joc clasa `bark_kyoto`, ca vechiul `Pine_Trunk`)
  `Niwaki_Crown`   masa de departe (perne turtite); WorldProp o ascunde pe arborii pusi ca nod
  `Niwaki_Core`    miezul neluminat, cate o lentila in fiecare nor; el arunca si umbra
  `Niwaki_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Numele vechi erau `Pine_*`, generice (track.gd recoloreaza nodurile `Pine*` pe alte piste):
prefixul `Niwaki_` le tine despartite.

SPECIA (decizia coordonatorului, dec 2026): pinul tuns in nori. Trunchi curbat in S,
aplecat, scoarta inchisa; cateva crengi ORIZONTALE, fiecare cu un nor de ace la capat --
perne turtite, rotunjite, DESPARTITE intre ele, la cote diferite. Aerul dintre nori e
specia (ca la chiparosul din San Francisco): silueta trebuie sa citeasca bonsai mare, nu
glob si nu con. Fiecare nor are miezul lui, ca de departe sa ramana pete inchise
lizibile. Lumina vine pe NOR (`sf_leaf_cards`): crestetul fiecarui nor luminat, burta in
umbra, deci norii raman nori si nu se topesc intr-un glob.

Bugetul e ARIA cardurilor (arborii pusi ca nod se coc fara LOD pe distanta); build-ul o
tipareste.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_kyoto_niwaki.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = WOOD                    # 9: eticheta de slot; in joc nodul ia `bark_kyoto`
PINE = TROPICAL_GREEN          # 21: masa de departe si miezul

AO_TREE = dict(gradient="vertical", samples=20, dist=2.6, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (numar, verde de baza, sclipirile de pe crestetele norilor), sRGB ABSOLUT.
# Verde inchis de pin, usor albastrui; sclipirile verde-galbui, mai deschise.
CARDS = (360, "2A5F36", "6A9A4E")
CARD_SIZE = (0.72, 0.98)
# Masa de departe (`*_Crown`, doar in MeshForest): tenta pe AO-ul copt, liniar. Potrivita
# pe tonul arborelui cu carduri INTREG (goluri + carduri in umbra), nu pe frunza.
CROWN_TINT = (1.0, 0.95, 1.0)
# Miezul: tonul punctelor din umbra (lectia Jodhpur: CORE_SHADE e facut pentru rosu).
CORE_TINT = (0.50, 0.66, 0.52)
# Masa de departe nu are grosimea cardurilor: se umfla putin.
FAR_UP_K, FAR_DN_K = 1.15, 1.10
TRUNK_DIM = 0.62
FAR_SEG = 6          # 6 x seg = 36 triunghiuri pe perna, sub pragul de 40 al cardurilor

# Cotele GLB-ului vechi (masurate cu verify_glb.py): inalt 5,14 m, coroana X +-4,35 m.
# Prima rulare (fara potrivire) dadea 9,14 x 5,42 x 5,30 m; norii se muta, nu se scaleaza.
FIT_X, FIT_Y, FIT_Z = 0.935, 0.85, 0.965

clear_built()
CARD_AREA = {}


def _card_area(obj):
    return sum(p.area for p in obj.data.polygons)


def cloud(cx, cy, cz, r, thick, lobes=3, seed=0):
    """Un NOR tuns: perna principala turtita (crestet bombat, burta plata) plus `lobes`
    perne mici pe margine, putin ridicate -- conturul in valuri al unui nor de ace tuns,
    nu o lentila neteda. Intoarce ciorchinii (cx, cy, cz, ax, ay, az_sus, az_jos)."""
    rnd = _lcg(seed * 53 + 11)
    out = [(cx, cy, cz, r, r * 0.88, thick * 0.60, thick * 0.34)]
    a0 = rnd() * 2.0 * math.pi
    for i in range(lobes):
        a = a0 + 2.0 * math.pi * i / lobes + (rnd() - 0.5) * 0.6
        d = r * (0.58 + rnd() * 0.10)
        lr = r * (0.48 + rnd() * 0.10)
        out.append((cx + math.cos(a) * d, cy + math.sin(a) * d * 0.88,
                    cz + thick * (0.10 + rnd() * 0.12), lr, lr * 0.9,
                    thick * 0.50, thick * 0.28))
    return out


def build_niwaki():
    """Lista de elemente:

    1. trunchi in S, aplecat (baza Ø ~1,1 m cu 4 contraforturi, subtiat la ~0,25 m sus);
    2. 7 nori la cote diferite: crestetul (capul pinului), doi sus (stanga mai sus,
       dreapta), doi la mijloc (spate, fata) si doi jos, pe crengile cele mai lungi
       (stanga si dreapta) -- cei de jos ies cel mai departe, ca un etaj de bonsai;
    3. crengi ORIZONTALE groase din trunchi, cu un cot usor in sus sub fiecare nor;
       se vad prin aerul dintre nori;
    4. fiecare nor: perna turtita cu margine in valuri (perne mici pe contur), crestet
       luminat cu sclipiri, burta plata si inchisa; miezul lui (lentila) dedesubt."""
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    # trunchiul: S aplecat spre +X jos, inapoi spre -X la mijloc, capul usor spre +X
    tpts = [(0.0, 0.0, 0.0), (0.30, 0.0, 0.70), (0.42, 0.05, 1.40), (0.10, 0.10, 2.10),
            (-0.35, 0.10, 2.75), (-0.30, 0.05, 3.35), (0.05, 0.0, 3.90), (0.30, 0.0, 4.35)]
    trad = [0.55, 0.47, 0.41, 0.36, 0.31, 0.26, 0.21, 0.16]
    twisted_trunk(tr, tpts, trad, BARK, BARK, segments=9, flutes=3, depth=0.10,
                  turns=0.45, crest=0.5)
    root_flare(tr, 0.55, 4, BARK, seed=5, height=0.7, reach=1.6, thick=0.24, segments=5,
               toe=True)

    #        cx     cy    cz    r     thick  lobi  punctul de pe trunchi (index tpts)
    spec = [(0.35, 0.00, 4.62, 1.10, 0.80, 3, 7),   # crestetul
            (-2.05, 0.55, 3.78, 1.12, 0.66, 3, 5),  # sus stanga
            (2.10, -0.35, 3.30, 1.18, 0.66, 3, 5),  # sus dreapta
            (0.55, 1.75, 2.62, 0.98, 0.60, 3, 3),   # mijloc spate
            (-0.85, -1.60, 2.30, 0.95, 0.58, 3, 3), # mijloc fata
            (-3.10, 0.15, 1.92, 1.20, 0.62, 4, 2),  # jos stanga, cea mai lunga creanga
            (3.15, 0.55, 1.50, 1.15, 0.60, 4, 1)]   # jos dreapta
    pads, mains, clouds = [], [], []
    for k, (cx, cy, cz, r, th, nl, ti) in enumerate(spec):
        # potrivire pe cotele GLB-ului vechi (masurat pe ansamblu, cu tot cu carduri)
        cx, cy, cz = cx * FIT_X, cy * FIT_Y, cz * FIT_Z
        c = cloud(cx, cy, cz, r, th, lobes=nl, seed=k + 1)
        pads += c
        clouds.append(c)
        mains.append(c[0])
        # creanga: din trunchi, orizontal spre nor, cot in sus sub centrul lui
        if k == 0:
            continue
        p0 = Vector(tpts[ti])
        end = Vector((cx, cy, cz - th * 0.30))
        mid = Vector((p0.x + (end.x - p0.x) * 0.62, p0.y + (end.y - p0.y) * 0.62,
                      p0.z + (end.z - p0.z) * 0.25 - 0.10))
        limb(tr, [p0, mid, end], max(0.13, trad[ti] * 0.55), 0.07, BARK, segments=6)

    # Masa de departe (doar in padurea MeshForest, de la 65 m): pe fiecare nor TREI perne
    # `pad_mass` de 30-36 de triunghiuri -- intai perna mare care tine conturul norului, apoi
    # doi lobi. Motivul e simplificatorul padurii (MeshForest._lod_variants): orice forma
    # inchisa si mica (perne, lentile, icosfere, oricum lobate) iesea pe treapta grosiera
    # cu 4-16 triunghiuri din 84-1344, deci pinii de departe ramaneau fara coroana. O
    # suprafata cu >= 12 componente de <= 40 de triunghiuri e insa citita ca CARDURI: nu
    # se simplifica, ci se pastreaza fiecare a treia componenta, intreaga -- adica exact
    # perna mare a fiecarui nor (componentele se numara in ordinea construirii). Perna
    # mare are 30 de triunghiuri, lobii 36: treapta trebuie sa aiba SUB o treime din
    # intreg, altfel padurea pastreaza coroana intreaga (cu trunchiul: 246 < 790 / 3).
    #
    # Tot de aceea masa de departe incepe cu un TRUNCHI-SURSA (componenta 0, pastrata):
    # trunchiul adevarat (`Niwaki_Trunk`, 11 componente groase) iese din simplificator cu
    # 12 triunghiuri, deci de departe norii pluteau fara trunchi. Tubul de 36 de
    # triunghiuri e pe slotul scoartei (masa de departe e pe atlas); urmat de doua crengi
    # (componentele 1 si 2, aruncate de padure) ca norii sa ramana pe pozitiile 3k.
    cr.taper_sweep([Vector((0.06, 0.0, 0.22)), Vector(tpts[2]), Vector(tpts[4]), Vector(tpts[7])],
                   [trad[0] * 0.95, trad[2], trad[4], trad[7]], BARK, segments=5)
    for (ci, ti) in ((5, 2), (6, 1)):
        q = spec[ci]
        cr.taper_sweep([Vector(tpts[ti]), Vector((q[0] * FIT_X, q[1] * FIT_Y, q[2] * FIT_Z - 0.2))],
                       [0.14, 0.08], BARK, segments=4)
    for i, (cx, cy, cz, r, th, nl, ti) in enumerate(spec):
        c = clouds[i]
        main = c[0]
        pad_mass(cr, (main[0], main[1], main[2] + th * 0.06, r * 1.16, r * 1.02,
                      main[5] * 1.12 * FAR_UP_K, main[6] * FAR_DN_K), PINE,
                 seg=FAR_SEG - 1, seed=40 + i, lobe=0.10)
        for j, q in enumerate(c[1:3]):
            pad_mass(cr, (q[0], q[1], q[2], q[3] * 1.03, q[4] * 1.03, q[5] * FAR_UP_K,
                          q[6] * FAR_DN_K), PINE, seg=FAR_SEG, seed=60 + i * 3 + j, lobe=0.10)
    core_lens(co, mains, PINE, shrink=0.86, seg=11)
    made = sf_leaf_cards(lv, pads, PINE, CARDS[0], CARDS[1], accent_hex=CARDS[2], seed=77,
                         size=CARD_SIZE, shell=(0.84, 1.04), spray=0.03, below=0.15,
                         accent=0.30, radial=0.08, shade_lo=0.44, size_by_pad=True)
    objs = [tr.to_object("Niwaki_Trunk"), cr.to_object("Niwaki_Crown"),
            co.to_object("Niwaki_Core"), lv.to_object("Niwaki_Leaves")]
    print("  niwaki: %d nori, %d perne, %d carduri" % (len(spec), len(pads), made))
    return objs, made


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.endswith("_Trunk"):
            # scoarta INCHISA a pinului: clasa `bark_kyoto` e comuna cu artarii, deci
            # se intuneca aici, pe AO-ul din varf (liniar: 0,62 = ~-20 % pe ecran)
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                c = d.color
                d.color = (c[0] * TRUNK_DIM, c[1] * TRUNK_DIM, c[2] * TRUNK_DIM, 1.0)
            continue
        tint = CORE_TINT if o.name.endswith("_Core") else (
            CROWN_TINT if o.name.endswith("_Crown") else None)
        if tint is None:
            continue
        ca = o.data.color_attributes.get("AO")
        for d in ca.data:
            v = d.color[0]
            if o.name.endswith("_Core"):
                v /= CORE_SHADE[0]          # AO-ul copt, inainte de CORE_SHADE
            d.color = (v * tint[0], v * tint[1], v * tint[2], 1.0)


clear_built()
objs, made = build_niwaki()
emit_sf(objs, "plants/niwaki_pine.glb", AO_TREE, smooth=SMOOTH_TREE, budget=3200,
        post=_post, blend="kyoto_niwaki_pine.blend", kit="kyoto")
CARD_AREA["niwaki_pine"] = (made, _card_area(objs[3]))
for nm, (n, area) in CARD_AREA.items():
    print("  %-12s %4d carduri, %.0f m2 de carduri" % (nm, n, area))
if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
