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

# Runda 1 pe LARCH_RUST (#A8683A): bete portocalii sub fiecare molid, pe captura. Acum
# LOG_DARK (#4A3526): brun-ruginiu inchis, cat se vede sub etajul de jos.
BARK = LOG_DARK                # 28
GREEN = TROPICAL_GREEN         # 21: masa de departe si miezul (tentate mai jos)

AO_TREE = dict(gradient="vertical", samples=16, dist=3.0, low=0.50, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Core": 80.0}

# Cardurile: (verde de baza, sclipirile de pe marginile etajelor), culoare ABSOLUTA (sRGB).
# Verde foarte inchis, rece (ace de molid); sclipiri verde-albastrui, nu galbui ca la fag.
# Runda 1 ("2F5638", "5A8458") iesea mai deschisa decat conurile vechi (V 0,24 -> 0,35 pe
# frac 0,69): molidul trebuie sa fie cel mai inchis verde din padure.
# Runda 2 ("2A4E34", "527C54"): tot mai deschis decat conurile vechi pe aceleasi capturi.
SPRUCE_CARDS = ("23452E", "4A7350")
# DOUA TONURI in padure (coordonator, dupa runda 5). Conurile vechi aveau doua tonuri (55-65%
# pe clasa inchisa, restul pe atlas, oliv mai deschis); cu un singur ton, cei ~8.700 de molizi
# citeau o masa plata la frac 0,93. Taliile mici (A, D: molizi tineri) iau un verde putin mai
# deschis si mai cald; B si C (batranii) raman cel mai inchis verde al padurii. Costa zero:
# aceleasi carduri, alta culoare. `gain` muta la fel miezul si masa de departe (liniar).
SPRUCE_TONE = {
    "A": (("2C5431", "5A8752"), 1.22),
    "B": (SPRUCE_CARDS, 1.0),
    "C": (SPRUCE_CARDS, 1.0),
    "D": (("2C5431", "5A8752"), 1.22),
}

# Bugetul (ProbePerf --mobile, mediana GPU 0,83 ms inainte): runda 3 (290/400/500/190 de
# carduri, 87-341 m2, 9-11 etaje) dadea 1,12 ms, iar frac 0,90 (padurea deasa de la 0,93) se
# dubla, 0,58 -> 1,17. Runda 4: mai putine etaje (mai hotarate), cardurile impinse spre
# marginea etajului (`edge_bias`), interiorul il tine miezul.
# Taliile: (litera, inaltime H, latimea coroanei W, cota de jos a coroanei, etaje, carduri,
# marimea cardului (min, max), samanta). Cotele vechi: verify_glb pe alpine_pines.glb.
SPRUCES = (
    ("A", 7.00, 2.50, 0.63, 6, 220, (0.70, 0.98), 11),
    ("B", 9.98, 3.09, 0.88, 7, 300, (0.75, 1.05), 23),
    ("C", 12.98, 3.68, 1.02, 8, 370, (0.80, 1.10), 37),
    ("D", 5.00, 2.13, 0.29, 5, 140, (0.64, 0.92), 41),
)

# Miezul: tonul punctelor din UMBRA, nu CORE_SHADE (rosu-inchis, pentru artari): pe verde
# iese aproape negru (lectia fagilor / neem). Tenta LINIARA peste AO-ul copt, mai rece decat
# la fag (B > G).
CORE_TINT = (0.62, 0.78, 0.92)
CORE_AO_KEEP = 0.25
# Masa de departe: pe tonul ARBORELUI cu carduri intreg (goluri, carduri in umbra), nu al
# frunzei. TROPICAL_GREEN (#3F7A3C) e prea deschis si prea cald pentru molid. Tenta LINIARA.
# Runda 1 (0,42; 0,50; 0,62): masa iesea (24, 60, 26) langa molizii cu carduri (34, 67, 48),
# mai inchisa si mai calda (frac 0,93, aceeasi distanta). Albastrul slotului 21 e mic, deci
# canalul B ramane la 1.
# Runda 2 (0,72; 0,50; 1,0): masa (32, 59, 32) langa cardurile (32, 65, 47). Runda 3
# coboara cardurile ~12%, masa la fel.
# Runda 4: masa (29, 55, 30) langa cardurile (29, 60, 44): aceeasi luminozitate, mai calda.
CROWN_TINT = (0.52, 0.44, 1.0)

# Raza etajului de jos, ca fractie din jumatatea latimii vechi.
KR = 0.95
# Raza masei de departe fata de raza etajelor cu carduri (silueta, nu axa crengilor).
MASS_R = 1.25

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
        tiers = conifer_tiers(H, R, zb + kz0, n, top=0.97, overlap=0.50, droop=0.24,
                              rise_top=0.14, taper=1.05, r_tip=0.08, seed=seed)
        # masa de departe: un etaj mai putin decat cardurile (cu jumatate, runda 5, iesea o
        # coloana cu noduri, fara zimti), la raza
        # SILUETEI cu carduri (varfurile crengilor si jumatatea de card ies peste raza
        # etajului): pe raza etajului iesea un fus mai ingust decat vecinii (runda 4, frac 0,93)
        mass_tiers = conifer_tiers(H, R * MASS_R, zb + kz0, max(3, n - 1), top=0.97,
                                   overlap=0.40, droop=0.18, rise_top=0.10, taper=1.05,
                                   r_tip=0.08, seed=seed + 1)
        tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
        conifer_trunk(tr, H, max(0.10, R * 0.10), BARK, z_top=H * 0.55, segments=6)
        conifer_mass(cr, mass_tiers, GREEN, seg=10, jag=0.16, fill=0.76, seed=seed)
        conifer_core(co, tiers, GREEN, shrink=0.82, seg=8, rings=6)
        cards = SPRUCE_TONE[L][0]
        made = conifer_cards(lv, tiers, GREEN, count, cards[0],
                             accent_hex=cards[1], seed=seed, size=size,
                             shell=(0.86, 1.05), branches=(7, 9), clump=0.55,
                             tip_out=0.12, under=0.08, accent=0.14, shade_lo=0.36,
                             edge_light=0.70, height_light=0.45, edge_bias=1.6)
        return [tr, cr, co, lv], made

    # Raza etajului de jos = raza conului vechi (W / 2), nu cutia cardurilor pe W: runda 2
    # potrivea cutia (cu varfurile de crengi si jumatatea de card care ies peste contur) si
    # molidul iesea cu ~40% mai ingust decat conul vechi, cu trunchiul la vedere si stanca
    # prin coroana (frac 0,06). Cutia iese acum cu ~0,5 m mai lata; silueta plina e a conului.
    kr = KR
    # cota de jos: etajul de jos urca pana cand marginea lui (cu caderea) sta pe zb
    kz0 = 0.0
    for _ in range(3):
        bs, made = assemble(kr, kz0)
        lo, hi = _measure(bs[1:])
        zl = lo[2]
        for b in bs:
            b.bm.free()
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
        gain = SPRUCE_TONE.get(o.name.split("_")[1], (None, 1.0))[1]   # Spruce_<litera>_<nod>
        if o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                v = 1.0 - CORE_AO_KEEP + CORE_AO_KEEP * v
                d.color = (min(1.0, v * CORE_TINT[0] * gain), min(1.0, v * CORE_TINT[1] * gain),
                           min(1.0, v * CORE_TINT[2] * gain * 0.88), 1.0)
        elif o.name.endswith("_Crown"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                c = d.color
                d.color = (min(1.0, c[0] * CROWN_TINT[0] * gain), min(1.0, c[1] * CROWN_TINT[1] * gain),
                           c[2] * CROWN_TINT[2] * (0.88 if gain > 1.0 else 1.0), 1.0)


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
