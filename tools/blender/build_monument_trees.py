"""Monument Valley -- IENUPARUL CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San
Francisco dus pe desert, aceeasi specie si aceeasi gabarit ca ienuparul din kitul vechi).

  monumentvalley/plants/juniper.glb   ienupar de Utah, ~4,2 m, coroana ~4,4 x 3,9 m

Inlocuieste ienuparul din bulgari al lui `build_monument_plants.py` (care pastreaza
salvia, yucca, rabbitbrush si tumbleweed: tufe si rozete, nu arbori). Fisierul,
inaltimea si latimea coroanei raman cele vechi: DecorManual (Track19) si covorul de
vegetatie (`TrackDecor._mv_clump`) scaleaza dupa ele, iar colizorul de trunchi
(`WorldProp.TRUNK_RADIUS["juniper"] = 0.45`) e masurat pe baza veche.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `Juniper_Trunk`   tulpini rasucite + ciotul uscat + crengi, pe atlas
  `Juniper_Crown`   masa de departe (perne); WorldProp / covorul o ASCUND
  `Juniper_Core`    miezul neluminat de sub carduri; el arunca umbra coroanei
  `Juniper_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)

Specia (decizia coordonatorului): ienuparul de Utah e un arbore MIC de desert.
  - trunchi rasucit si noduros, din doua-trei tulpini care pornesc din acelasi loc
    (`twisted_trunk`: canelurile urca in spirala, crestele iau gri-argintiu — scoarta
    fibroasa care se exfoliaza in fasii);
  - un CIOT USCAT, gri, fara frunzis, care iese din coroana intr-o parte: semnul
    speciei pe roca rosie (lemnul mort argintiu al ienuparilor batrani);
  - coroana din SMOCURI dese si rotunjite, cu goluri de cer intre ele, nu o bila;
  - culoarea: verde inchis spre albastrui-oliv, stearsa de soare. Pe roca rosie
    trebuie sa citeasca inchis si RECE, nu verde crud.

Arbore mic => carduri mai mici si mai putine decat la arborii de 7-13 m (bugetul e
ARIA cardurilor: fiecare arbore pus ca nod le deseneaza pe toate la orice distanta).

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_monument_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = WOOD                    # 9: scoarta maro a tulpinilor vii
BARK_SILVER = MARBLE_GREY      # 29: fasiile exfoliate (crestele) si lemnul mort
SNAG_GREY = CONCRETE           # 8: lemnul mort al ciotului (gri cald)
JUNI = CACTUS_GREEN            # 12: masa de departe si miezul (ca ienuparul vechi)

AO_TREE = dict(gradient="vertical", samples=20, dist=2.5, low=0.50, high=1.0,
               power=0.85, floor=0.25)
SMOOTH_TREE = {"_Trunk": 60.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe crestete). Verde-oliv inchis, tras spre
# albastrui; sclipirile sunt salvie stearsa de soare (praful si solzii decolorati de pe
# crestetele smocurilor), nu galben.
JUNI_CARDS = ("5E6B2E", "959C66")

clear_built()


def build_juniper():
    H = 4.2
    rnd = _lcg(1907)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()

    # --- tulpinile: trei din acelasi loc, rasucite, care se desfac jos ----------
    # (directie, aplecare, varf, raza la baza, faza canelurilor)
    stems = [
        ((0.62, 0.30), 0.85, 2.55, 0.21, 0.0),     # tulpina mare, spre +X
        ((-0.80, 0.42), 0.95, 2.05, 0.17, 1.9),    # a doua, spre -X/+Y
        ((-0.15, -0.95), 0.70, 1.80, 0.15, 3.7),   # a treia, joasa, spre -Y
    ]
    tops, paths = [], []
    for (dx, dy), lean, top_z, r0, ph in stems:
        d = Vector((dx, dy, 0.0)).normalized()
        path, radii = [], []
        n = 6
        for i in range(n):
            u = i / (n - 1.0)
            # se apleaca progresiv si se cotoneste usor (nod la ~40%)
            kink = 0.10 * math.sin(u * math.pi * 1.6 + ph)
            side = Vector((-d.y, d.x, 0.0))
            p = d * (0.05 + lean * u ** 1.25) + side * kink + Vector((0.0, 0.0, top_z * u))
            path.append(p)
            radii.append(r0 * (1.0 - 0.55 * u) * (1.0 + 0.10 * math.sin(u * 9.0 + ph)))
        twisted_trunk(tr, path, radii, BARK, BARK_SILVER, segments=8, flutes=4,
                      depth=0.20, turns=1.1, crest=0.45, phase=ph)
        tops.append((path[-1], d))
        paths.append(path)
    root_flare(tr, 0.26, 4, BARK, seed=19, height=0.35, reach=1.9, thick=0.10,
               segments=5)

    # --- ciotul uscat: o creanga moarta, argintie, care iese din coroana --------
    # Se desprinde din a treia tulpina la ~0,8 m si urca prin golul dintre smocuri
    # (azimutul ~215 de grade, intre etajele rotite), cu varful si doua crengi goale
    # DEASUPRA marginii coroanei: lemnul mort al ienuparilor batrani se vede pe cer,
    # nu la baza (o tulpina argintie de la sol citea o teava palida).
    sd = Vector((math.cos(math.radians(215.0)), math.sin(math.radians(215.0)), 0.0))
    s0 = paths[2][2]
    snag = [s0]
    for i in range(1, 6):
        u = i / 5.0
        # cot in doua locuri: lemnul mort e noduros, nu un bat drept
        snag.append(s0 + sd * (1.30 * u ** 1.15) + Vector((0.0, 0.0, (3.60 - s0.z) * u ** 0.9))
                    + Vector((-sd.y, sd.x, 0.0)) * (0.20 * math.sin(u * 6.5))
                    + sd * (0.12 * math.sin(u * 9.0)))
    # Gri CALD (CONCRETE) cu fasii argintii pe creste. Masurat pe captura: pe MARBLE_GREY
    # intreg ciotul iesea o nuia alb-albastruie, pe ASPHALT_EDGE un bat albastru-inchis
    # (lumina cerului albastreste orice gri rece); gri-bejul ramane lemn uscat.
    twisted_trunk(tr, snag, [0.10, 0.085, 0.07, 0.055, 0.045, 0.035], SNAG_GREY,
                  BARK_SILVER, segments=7, flutes=3, depth=0.26, turns=1.6, crest=0.55,
                  phase=0.8)
    s_top = snag[-1]
    for ang, ln, up in ((40.0, 0.45, 0.25), (-60.0, 0.38, 0.12)):
        a = math.radians(ang)
        dd = Vector((sd.x * math.cos(a) - sd.y * math.sin(a),
                     sd.x * math.sin(a) + sd.y * math.cos(a), 0.0))
        limb(tr, [snag[-2], snag[-2].lerp(s_top, 0.5) + dd * (ln * 0.4) + Vector((0, 0, up * 0.5)),
                  s_top + dd * ln + Vector((0, 0, up))], 0.035, 0.010, SNAG_GREY, segments=4)

    # --- smocurile: perne rotunjite, dese, cu goluri de cer intre ele ----------
    # (cx, cy, cz, ax, ay, az_sus, az_jos). Crestetul, un etaj de sus (3), unul de
    # mijloc (4, rotit fata de cel de sus) si doua joase pe laturi. Smocurile sunt MICI
    # si departate: silueta ienuparului e o gramada de ciorchini cu cer printre ei (cum
    # era si kitul vechi), nu un glob. Gabaritul vechiului GLB: ~4,4 x 3,9 m cu tot cu
    # carduri, deci centrele stau la cel mult ~1,7 m de axa.
    pads = [(0.20, 0.10, 3.58, 0.68, 0.64, 0.48, 0.34)]
    for i in range(3):
        aa = math.radians(35.0 + 120.0 * i + (rnd() - 0.5) * 24.0)
        r = 0.98 + rnd() * 0.12
        ax = 0.58 + rnd() * 0.10
        pads.append((0.15 + math.cos(aa) * r, 0.05 + math.sin(aa) * r * 0.92,
                     2.98 + rnd() * 0.22, ax, ax * (0.88 + rnd() * 0.18), 0.46, 0.32))
    for i in range(4):
        aa = math.radians(-5.0 + 90.0 * i + (rnd() - 0.5) * 22.0)
        r = 1.20 + rnd() * 0.10
        ax = 0.56 + rnd() * 0.10
        pads.append((0.10 + math.cos(aa) * r * 1.08, math.sin(aa) * r * 0.90,
                     2.22 + rnd() * 0.30, ax, ax * (0.85 + rnd() * 0.2), 0.44, 0.30))
    # doua joase, pe ramurile aproape orizontale
    pads.append((1.42, 0.50, 1.52, 0.52, 0.48, 0.38, 0.26))
    pads.append((-1.40, 0.32, 1.38, 0.50, 0.46, 0.36, 0.26))

    # --- crengi: din varful fiecarei tulpini spre fiecare smoc ----------------
    knots = [t for t, _d in tops]
    for p in pads:
        pv = Vector((p[0], p[1], p[2] - p[6] * 0.6))
        kn = min(knots, key=lambda q: (q - pv).length)
        mid = kn.lerp(pv, 0.5) + Vector((0.0, 0.0, 0.12))
        limb(tr, [kn, mid, kn.lerp(pv, 0.9)], 0.075, 0.03, BARK, segments=5)
    # ramurile joase, aproape orizontale, spre smocurile de pe laturi
    for p in pads[-2:]:
        x, y, z = p[0], p[1], p[2] - p[6] * 0.6
        base = Vector((0.10 * (1 if x > 0 else -1), 0.05, 0.55))
        end = Vector((x * 0.85, y * 0.85, z))
        limb(tr, [base, base.lerp(end, 0.5) + Vector((0, 0, 0.05)), end], 0.09, 0.04,
             BARK, segments=5)

    for i, p in enumerate(pads):
        pad_mass(cr, p, JUNI, seg=8, seed=300 + i, lobe=0.16)
    core_lens(co, pads, JUNI, shrink=0.82, seg=9)
    made = sf_leaf_cards(lv, pads, JUNI, CARD_COUNT, JUNI_CARDS[0], accent_hex=JUNI_CARDS[1],
                         seed=1911, size=CARD_SIZE, shell=(0.80, 1.08), spray=0.03,
                         below=0.40, accent=0.20, radial=0.25, shade_lo=0.44)
    mean = (CARD_SIZE[0] + CARD_SIZE[1]) * 0.5
    print("  juniper: %d smocuri, %d carduri, ~%.0f m2 de carduri" % (
        len(pads), made, made * mean * mean))
    return (tr.to_object("Juniper_Trunk"), cr.to_object("Juniper_Crown"),
            co.to_object("Juniper_Core"), lv.to_object("Juniper_Leaves"))


# Aria cardurilor e costul (pixeli rasterizati, apoi `discard`), nu triunghiurile.
# Arbore de 4 m: ~120 m2 (acaciile de 7-10 m stau la 370-730 m2).
CARD_COUNT = 290
CARD_SIZE = (0.55, 0.75)

clear_built()
emit_sf(list(build_juniper()), "plants/juniper.glb", AO_TREE, smooth=SMOOTH_TREE,
        budget=2500, post=card_post, blend="mv_juniper.blend", kit="monumentvalley")

if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
