"""Transfagarasan -- MOLIZII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco dus in
padurea de molid de pe versantii Fagarasului; aceleasi patru talii si cote ca `Pine_A..D`
din `trees/alpine_pines.glb`).

  transfagarasan/plants/spruce_a.glb   molid mediu,  7,0 m, coroana ~2,5 m
  transfagarasan/plants/spruce_b.glb   molid mare,  10,0 m, coroana ~3,1 m
  transfagarasan/plants/spruce_c.glb   molid inalt, 13,0 m, coroana ~3,7 m
  transfagarasan/plants/spruce_d.glb   pui de molid, 5,0 m, coroana ~2,1 m

UN arbore pe GLB (stolul punctat `FlockProp._stipple_parts` cere un model per stol si
`mesh_name` gol). `trees/alpine_pines.glb` (build_alpine_pines.py) NU se atinge: il folosesc
in continuare bancul de test Alpi (Track09, asezat din `track_decor.gd`) si garajul.
Cotele (masurate cu verify_glb pe alpine_pines.glb): inaltimea totala, latimea coroanei si
cota marginii de jos a coroanei raman cele vechi, ca stolurile din Track21.tscn (scara per
exemplar) sa ramana neschimbate.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `Spruce_X_Trunk`   trunchiul, pe atlas (LARCH_RUST: ruginiu, AO-ul de sub etaje il inchide)
  `Spruce_X_Crown`   masa de departe (etaje cu margine zimtata); stolurile o poarta pe
                     exemplarele de peste `stipple_near_m` de sosea, WorldProp o ascunde
  `Spruce_X_Core`    miezul continuu, neluminat in joc; el arunca umbra
  `Spruce_X_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)

MOLIDUL CARPATIN (Picea abies), decizia coordonatorului: con INALT si ingust, varf ascutit
(sageata), din etaje de crengi care cad usor jos si se ridica spre varf; conturul e ZIMTAT
(se vad etajele). Verde foarte inchis si RECE, mai inchis si mai albastrui decat fagii de
langa el. Arbore de MASA: etajele se ating, miezul conic e continuu (aerul doar in zimti).

Formele vin din `conifer_shapes.py` (vocabular refolosibil: Baikal, pinul siberian).
Bugetul e ARIA cardurilor (stolurile deseneaza cardurile pe toate exemplarele de langa
sosea: ~6.900 din ~8.400 de molizi stau la sub 70 m). Build-ul o tipareste.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_transfagarasan_spruces.py
"""

import math
from mathutils import Vector

_HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_HERE, "sf_plant_shapes.py"), encoding="utf-8").read())
exec(open(os.path.join(_HERE, "conifer_shapes.py"), encoding="utf-8").read())

BARK = LARCH_RUST              # 27: trunchiul ruginiu (sub etaje AO-ul il duce spre brun-inchis)
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul (tentate mai jos)

AO_TREE = dict(gradient="vertical", samples=16, dist=3.0, low=0.50, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Core": 80.0}

# Cardurile: (verde de baza, sclipirile de pe marginile etajelor), culoare ABSOLUTA (sRGB).
# Verde foarte inchis, rece (ace de molid); sclipiri verde-albastrui, nu galbui ca la fag.
SPRUCE_CARDS = ("2F5638", "5A8458")

# Taliile: (litera, inaltime H, latimea coroanei W, cota de jos a coroanei, etaje, carduri,
# marimea cardului (min, max), samanta). Cotele vechi: verify_glb pe alpine_pines.glb.
SPRUCES = (
    ("A", 7.00, 2.50, 0.63, 7, 230, (0.62, 0.86), 11),
    ("B", 9.98, 3.09, 0.88, 9, 320, (0.66, 0.92), 23),
    ("C", 12.98, 3.68, 1.02, 11, 400, (0.70, 0.96), 37),
    ("D", 5.00, 2.13, 0.29, 6, 150, (0.56, 0.80), 41),
)

# Miezul: tonul punctelor din UMBRA, nu CORE_SHADE (rosu-inchis, pentru artari): pe verde
# iese aproape negru (lectia fagilor / neem). Tenta LINIARA peste AO-ul copt, mai rece decat
# la fag (B > G).
CORE_TINT = (0.62, 0.78, 0.92)
CORE_AO_KEEP = 0.25
# Masa de departe: pe tonul ARBORELUI cu carduri intreg (goluri, carduri in umbra), nu al
# frunzei. TROPICAL_GREEN (#3F7A3C) e prea deschis si prea cald pentru molid. Tenta LINIARA.
CROWN_TINT = (0.42, 0.50, 0.62)

CARD_AREA = {}

clear_built()


def _measure(objs_or_builders):
    lo = [1e9] * 3
    hi = [-1e9] * 3
    for b in objs_or_builders:
        for v in b.bm.verts:
            for i in range(3):
                lo[i] = min(lo[i], v.co[i])
                hi[i] = max(hi[i], v.co[i])
    return lo, hi


def _card_area(b):
    return sum(f.calc_area() for f in b.bm.faces)


def build_spruce(spec):
    L, H, W, zb, n, count, size, seed = spec

    def assemble(kr, kz0):
        R = W * 0.5 * kr
        tiers = conifer_tiers(H, R, zb + kz0, n, top=0.97, overlap=0.60, droop=0.18,
                              rise_top=0.14, taper=1.05, r_tip=0.08, seed=seed)
        # masa de departe: jumatate din etaje (pe distanta zimtii mari ajung)
        mass_tiers = conifer_tiers(H, R, zb + kz0, max(3, (n + 1) // 2), top=0.97,
                                   overlap=0.40, droop=0.18, rise_top=0.10, taper=1.05,
                                   r_tip=0.08, seed=seed + 1)
        tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
        conifer_trunk(tr, H, max(0.10, R * 0.10), BARK, z_top=H * 0.55, segments=6)
        conifer_mass(cr, mass_tiers, GREEN, seg=10, jag=0.16, seed=seed)
        conifer_core(co, tiers, GREEN, shrink=0.72, seg=8, rings=6)
        made = conifer_cards(lv, tiers, GREEN, count, SPRUCE_CARDS[0],
                             accent_hex=SPRUCE_CARDS[1], seed=seed, size=size,
                             shell=(0.86, 1.05), branches=(7, 9), clump=0.55,
                             tip_out=0.12, under=0.08, accent=0.14, shade_lo=0.40)
        return [tr, cr, co, lv], made

    # potrivire: latimea coroanei (cardurile + masa) pe W, cota de jos pe zb
    kr, kz0 = 1.0, 0.0     # kz0: cat urca etajul de jos ca marginea (cu caderea) sa stea pe zb
    for _ in range(4):
        bs, made = assemble(kr, kz0)
        lo, hi = _measure(bs[1:])
        w = max(hi[0] - lo[0], hi[1] - lo[1])
        zl = lo[2]
        for b in bs:
            b.bm.free()
        kr *= W / max(w, 1e-6)
        kz0 += zb - zl
    bs, made = assemble(kr, kz0)
    lo, hi = _measure(bs)
    nm = "Spruce_" + L
    CARD_AREA[nm] = (made, _card_area(bs[3]), hi[2] - lo[2],
                     max(hi[0] - lo[0], hi[1] - lo[1]), min(v.co.z for b in bs[1:] for v in b.bm.verts))
    print("  %s: %d etaje, %d carduri, %.0f m2, kr=%.3f dz0=%.3f" % (
        nm, n, made, CARD_AREA[nm][1], kr, kz0))
    tr, cr, co, lv = bs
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


BUDGET = {"A": 1600, "B": 2200, "C": 2700, "D": 1100}

for spec in SPRUCES:
    clear_built()
    name = "spruce_" + spec[0].lower()
    emit_sf(list(build_spruce(spec)), "plants/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE,
            budget=BUDGET[spec[0]], post=_post, blend="tf_%s.blend" % name, kit="transfagarasan")

print()
for nm, (n, a, h, w, zl) in CARD_AREA.items():
    print("  %-9s %4d carduri  %6.1f m2 de carduri  %.2f m inalt  %.2f m lat  coroana de la %.2f m"
          % (nm, n, a, h, w, zl))

if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
