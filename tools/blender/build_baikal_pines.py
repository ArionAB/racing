"""Baikal -- PINII SIBERIENI CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco dus in
taiga de iarna de pe malul Baikalului; a doua conifera conica din seria arborilor punctati,
dupa molizii Transfagarasanului, cu acelasi vocabular: `conifer_shapes.py`).

  baikal/trees/pine_siberian_a.glb   pin siberian,       12,0 m, coroana ~3,9 m
  baikal/trees/pine_siberian_b.glb   pin siberian mare,  18,0 m, coroana ~5,8 m

Cotele (inaltimea, latimea coroanei, cota de jos a coroanei) sunt ale pinilor vechi din
`build_baikal_forest.py` (masurate cu verify_glb pe GLB-urile de dinainte): decorul din benzi
(`TrackDecor.SCATTER_BAIKAL`, colizorul din cutia modelului) si nodurile din Track10.tscn
scaleaza dupa ele. `build_baikal_forest.py` nu mai scrie pinii (o rulare a lui i-ar fi
suprascris); laricele si mesteacanul de iarna raman acolo, GOI (n-au frunzis de punctat).

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `PineSiberian_X_Trunk`   trunchiul, pe atlas (LOG_DARK, ca inainte)
  `PineSiberian_X_Crown`   masa de departe: etaje zimtate cu ZAPADA pe crestet (FOAM_WHITE);
                           WorldProp o ascunde pe nodurile din scena, iar decorul din benzi o
                           scoate (TrackDecor._place_from_set)
  `PineSiberian_X_Core`    miezul continuu, neluminat in joc; el arunca umbra
  `PineSiberian_X_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader), o parte
                           din ele albe: zapada asezata pe crestetul fiecarui etaj
Prefixul `PineSiberian_` e si cheia dupa care garda de decor (probe_decor) atribuie piesele.

PINUL SIBERIAN (Pinus sibirica) IARNA, decizia coordonatorului: con PLIN, ceva mai lat si mai
rotunjit la varf decat molidul carpatin, din etaje DESE; verde inchis, cu zapada asezata pe
crestetul fiecarui etaj (semnul pistei de iarna). Pe fundalul alb al ghetii si al zapezii
coroana trebuie sa ramana o pata inchisa lizibila: zapada sta doar pe crestete, nu pe tot.
Arbore de masa: etajele se ating, miezul conic e continuu, pe tonul punctelor din umbra.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_baikal_pines.py
"""

import math
from mathutils import Vector

_HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_HERE, "sf_plant_shapes.py"), encoding="utf-8").read())
exec(open(os.path.join(_HERE, "conifer_shapes.py"), encoding="utf-8").read())

BARK = LOG_DARK                # 28, ca trunchiul vechi
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul (tentate mai jos)
SNOW = FOAM_WHITE              # 22: zapada pe masa de departe (SNOW_WHITE e alias)
# Miezul pe un slot NEUTRU si DESCHIS (MARBLE_GREY, #B8B4AC), tentat spre verde: pe
# TROPICAL_GREEN rosul si albastrul slotului sunt prea mici, iar tenta (plafonata la 1) nu-l
# putea aduce la verdele-neutru al punctelor din umbra (runda 1: miez (12, 54, 12), un fus
# verde aprins); pe VOLCANIC_BLACK (runda 2-7) verdele era deja la plafon si miezul iesea
# mai inchis decat punctele din umbra, cu forma lui vizibila pe partea umbrita.
CORE_SLOT = MARBLE_GREY        # 29

AO_TREE = dict(gradient="vertical", samples=16, dist=3.0, low=0.50, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Core": 80.0}

# Cardurile: (verde de baza, sclipirile de pe marginile etajelor), culoare ABSOLUTA (sRGB).
# Tinta: coroana veche pe ecran (clasa `pine_needles` sub soarele cald al pistei), masurata
# pe capturile „inainte": mediana (29, 53, 18) .. (41, 65, 27), adica verde inchis CALD
# (albastrul mic), nu verdele rece al molidului (23452E).
PINE_CARDS = ("50762A", "6F9044")
# Zapada pe carduri: alb putin rece (umbrita la fel ca frunzele, cu podea 0,80).
SNOW_HEX = "EEF3F5"

# Taliile: (litera, inaltime H, latimea coroanei W, cota de jos a coroanei, etaje, carduri,
# marimea cardului (min, max), samanta). Cotele vechi (verify_glb pe pine_siberian_a/b.glb):
#   A: 12,00 m inalt, coroana 3,88 m (zapada) / 3,82 m (verde), de la 2,53 m
#   B: 18,00 m inalt, coroana 5,84 m / 5,74 m, de la 3,80 m
PINES = (
    ("A", 12.00, 3.86, 2.55, 7, 300, (0.80, 1.10), 53),
    ("B", 18.00, 5.80, 3.82, 9, 330, (0.95, 1.30), 71),
)

# Zapada pe carduri: fractia de carduri albe de pe crestetul etajului (`u` in banda, normala
# cu z >= SNOW_MIN_NZ). Primul parametru de zapada folosit din `conifer_cards`.
# Coordonator, dupa runda 8: zapada in palcuri (0,75 din carduri pe 55% din crengi, banda
# 0,02-0,45) citea de la distanta medie ca FLORI albe pe o parte a pinului (frac 0,82). Pinul
# vechi avea o dunga subtire alba pe muchia FIECARUI etaj: asta il facea zapada pe crengi.
# Acum toate crengile, banda ingusta chiar pe muchie: un inel alb pe fiecare etaj.
SNOW_SHARE = 0.85
SNOW_BRANCHES = 1.0
SNOW_BAND = (0.0, 0.035)
SNOW_MIN_NZ = 0.15
SNOW_UP = 0.70
SNOW_LIFT = 0.12

# Miezul: tonul punctelor din UMBRA (verde-neutru, lectia fagilor / neem), tenta LINIARA peste
# AO-ul copt. Mai cald decat la molid (pinul e verde-oliv, nu albastrui).
CORE_TINT = (0.10, 0.28, 0.11)
CORE_AO_KEEP = 0.25
# Masa de departe pe tonul ARBORELUI cu carduri intreg (goluri, carduri in umbra), nu al
# frunzei. Tenta LINIARA pe TROPICAL_GREEN (#3F7A3C); zapada (alt slot) nu se tenteaza.
CROWN_TINT = (0.55, 0.50, 0.55)

# Raza etajului de jos, ca fractie din jumatatea latimii vechi.
KR = 0.95
# Raza masei de departe fata de raza etajelor cu carduri (silueta, nu axa crengilor).
MASS_R = 1.22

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
    return lo, hi


def _card_area(b):
    return sum(f.calc_area() for f in b.bm.faces)


def _tiers(H, R, z0, n, seed):
    # Pin siberian: umeri plini (taper < 1) si varf rotunjit (r_tip mare), etaje dese care
    # se suprapun mult (arbore de masa), caderea mica (crengi groase, aproape orizontale).
    return conifer_tiers(H, R, z0, n, top=0.95, overlap=0.50, droop=0.22, rise_top=0.08,
                         taper=0.80, r_tip=0.16, seed=seed)


def build_pine(spec):
    L, H, W, zb, n, count, size, seed = spec

    def assemble(kr, kz0, dh=0.0):
        R = W * 0.5 * kr
        # etajele cu carduri urca peste H cu `dh`: varful rotunjit si cardurile mici de sus
        # lasau cardurile cu 0,4 m (A) / 1,1 m (B) sub varful pinului vechi
        tiers = _tiers(H + dh, R, zb + kz0, n, seed)
        mass_tiers = conifer_tiers(H, R * MASS_R, zb + kz0, max(3, n - 2), top=0.95,
                                   overlap=0.45, droop=0.16, rise_top=0.06, taper=0.80,
                                   r_tip=0.16, seed=seed + 1)
        tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
        conifer_trunk(tr, H, max(0.12, R * 0.11), BARK, z_top=H * 0.55, segments=6)
        conifer_mass(cr, mass_tiers, GREEN, seg=10, jag=0.14, fill=0.76, seed=seed,
                     snow_slot=SNOW, snow_t=(0.04, 0.30), snow_lift=0.06)
        conifer_core(co, tiers, CORE_SLOT, shrink=0.88, seg=8, rings=7)
        made = conifer_cards(lv, tiers, GREEN, count, PINE_CARDS[0],
                             accent_hex=PINE_CARDS[1], seed=seed, size=size,
                             shell=(0.86, 1.05), branches=(8, 10), clump=0.50,
                             tip_out=0.10, under=0.08, accent=0.12, shade_lo=0.36,
                             edge_light=0.70, height_light=0.45, edge_bias=1.5,
                             snow_hex=SNOW_HEX, snow=SNOW_SHARE, snow_band=SNOW_BAND,
                             snow_min_nz=SNOW_MIN_NZ, snow_up=SNOW_UP, snow_lift=SNOW_LIFT,
                             snow_branches=SNOW_BRANCHES)
        return [tr, cr, co, lv], made

    kr = KR
    # cota de jos: etajul de jos urca pana cand marginea lui (cu caderea) sta pe zb
    # si varful cardurilor pe H (cota de sus a pinului vechi)
    # (pasul e amortizat: cardul de sus se schimba cu dh, deci cota sare si iteratia simpla
    # oscila intre doua stari; se pastreaza cea mai apropiata stare care nu trece de H)
    kz0 = 0.0
    dh = 0.0
    best = None
    for _ in range(14):
        bs, made = assemble(kr, kz0, dh)
        lo, hi = _measure(bs[1:])
        _, hi_lv = _measure(bs[3:])
        for b in bs:
            b.bm.free()
        err = H - hi_lv[2]
        if abs(zb - lo[2]) < 0.03 and err > -0.05 and (best is None or err < best[0]):
            best = (err, kz0, dh)
        kz0 += zb - lo[2]
        dh += 0.5 * err
    if best is not None:
        kz0, dh = best[1], best[2]
    bs, made = assemble(kr, kz0, dh)
    lo, hi = _measure(bs)
    nm = "PineSiberian_" + L
    CARD_AREA[nm] = (made, _card_area(bs[3]), hi[2] - lo[2],
                     max(hi[0] - lo[0], hi[1] - lo[1]),
                     min(v.co.z for b in bs[1:] for v in b.bm.verts))
    print("  %s: %d etaje, %d carduri, %.0f m2, kr=%.3f dz0=%.3f dh=%.3f" % (
        nm, n, made, CARD_AREA[nm][1], kr, kz0, dh))
    tr, cr, co, lv = bs
    return (tr.to_object(nm + "_Trunk"), cr.to_object(nm + "_Crown"),
            co.to_object(nm + "_Core"), lv.to_object(nm + "_Leaves"))


def _snow_verts(o):
    """Varfurile fetelor de zapada (UV pe slotul SNOW) ale masei de departe."""
    me = o.data
    uv = me.uv_layers.active
    u_snow = slot_u(SNOW)
    out = set()
    for poly in me.polygons:
        if abs(uv.data[poly.loop_start].uv[0] - u_snow) < 0.5 / SLOTS:
            out.update(poly.vertices)
    return out


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.endswith("_Leaves"):
            ca = o.data.color_attributes.get("AO")
            white = sum(1 for d in ca.data if min(d.color[0], d.color[1], d.color[2]) > 0.30)
            print("  %s: %d carduri cu zapada din %d" % (o.name, white // 4, len(ca.data) // 4))
        if o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                v = 1.0 - CORE_AO_KEEP + CORE_AO_KEEP * v
                d.color = (min(1.0, v * CORE_TINT[0]), min(1.0, v * CORE_TINT[1]),
                           min(1.0, v * CORE_TINT[2]), 1.0)
        elif o.name.endswith("_Crown"):
            snow = _snow_verts(o)
            ca = o.data.color_attributes.get("AO")
            for i, d in enumerate(ca.data):
                c = d.color
                if i in snow:
                    # card_post a tras umbra masei spre cald; zapada ramane neutra
                    v = c[0]
                    d.color = (v, v, v, 1.0)
                    continue
                d.color = (c[0] * CROWN_TINT[0], c[1] * CROWN_TINT[1], c[2] * CROWN_TINT[2], 1.0)


BUDGET = {"A": 3200, "B": 4000}

for spec in PINES:
    clear_built()
    name = "pine_siberian_" + spec[0].lower()
    emit_sf(list(build_pine(spec)), "trees/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE,
            budget=BUDGET[spec[0]], post=_post, blend="baikal_%s.blend" % name, kit="baikal")

print()
for nm, (n, a, h, w, zl) in CARD_AREA.items():
    print("  %-15s %4d carduri  %6.1f m2 de carduri  %.2f m inalt  %.2f m lat  coroana de la %.2f m"
          % (nm, n, a, h, w, zl))

if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
