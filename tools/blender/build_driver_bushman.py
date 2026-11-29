r"""Sofer v2 — Australia: bushman-ul din outback.

Foaia: docs/asset_briefs/img/drivers/concept_australia_bushman.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_bushman.py
    python tools/blender/compare_driver_concept.py bushman concept_australia_bushman.png

Palarie moale de panza bej (CONCRETE): calota joasa si rotunda, bor lat usor valurit, cu dopuri
de pluta GROASE, maro (WOOD), atarnate pe codite scurte si rigide de jur imprejur (8, pana la
inaltimea urechilor); dunga alba de crema de soare peste nas si obraji, nas mic
rotund; camasa portocalie cu maneci scurte si guler inalt ridicat; pantaloni si
ghete maro inchis. Fata relaxata: sprancene linistite, zambet lat. Piele 2.

Local (nu exista in biblioteca):
  _wave_brim — borul bibliotecii (brim) + o unda pe verticala, cu golurile
               (valea undei) exact deasupra dopurilor;
  cork       — dop de pluta (lathe cu muchii rotunjite) pe o codita groasa;
  tall_collar — gulerul ridicat: inelul collar() al bibliotecii intins pe
               verticala, inalt la ceafa si coborat in fata (deschiderea in V).
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = ROCK_LIGHT
HAT = CONCRETE            # panza bej deschis (#C8BDA9); DRY_VEGETATION iesea oliv
CORK = WOOD               # pluta maro: se citeste sub borul deschis, peste guler si piele
SHIRT = LAVA_ORANGE
TROUSERS = LOG_DARK
BOOTS = LOG_DARK
CREAM = FOAM_WHITE

# --- palaria (spatiul LOCAL al piesei Head; ansamblu = local + 0.64) ----------
# Gabaritul: sub 0.61 local borul + dopurile <= 0.37 spate / 0.48 lateral /
# 0.54 fata (raza orizontala din axa capului, pana la EXTERIORUL dopurilor);
# peste 0.61 calota <= 0.27 spate / 0.31 lateral / 0.20 fata.
BRIM_Z = 0.440            # cota borului langa calota (1.08 in ansamblu); borul
                          # coboara spre buza (BRIM_SLOPE), ca o ciuperca moale
BRIM_HALF_WIDTH = 0.440   # lateral; + buza 0.02 = 0.46 (<= 0.48)
BRIM_FRONT = 0.455        # fata; diagonala de 45° cade in sectorul lateral (0.48)
BRIM_BACK = 0.335         # spate; + buza = 0.355 (<= 0.37)
BRIM_BACK_TAPER = 0.40    # diagonalele din spate intra in sectorul de 0.37
BRIM_THICK = 0.036
BRIM_EDGE = 0.040         # ruloul buzei; adauga 0.02 la raze
BRIM_DROOP = 0.010        # borul moale cade putin in fata
BRIM_SLOPE = 0.042        # cat coboara buza fata de radacina, de jur imprejur;
                          # cade repede langa calota (racord), apoi se aplatizeaza
BRIM_SEGMENTS = 48        # unda cere laturi dese pe circumferinta
BRIM_RINGS = 5            # inele radiale: racordul cu calota iese neted
BRIM_ROOT = 0.34          # pana aici borul e plat (racordul cu calota); de aici
                          # incolo coboara si se valureste
BRIM_LOBES = 6            # lobi egali pe circumferinta: o unduire lina, regulata
BRIM_WAVE = 0.032         # amplitudinea undei la buza (+ creste, - vai)
# Calota joasa si rotunda: (z local, semiaxa x, semiaxa y, centru y)
# Varful la 0.59 (1.23 in ansamblu): abia 6 cm peste crestet, ca in foaie;
# jos se lateste in bor (racord), sus e o bolta turtita.
CROWN = [(0.40, 0.312, 0.298, 0.000), (0.45, 0.300, 0.286, -0.002),
         (0.49, 0.268, 0.254, -0.005), (0.53, 0.218, 0.206, -0.009),
         (0.562, 0.164, 0.155, -0.011), (0.582, 0.102, 0.096, -0.012),
         (0.592, 0.0, 0.0, -0.012)]

# --- dopurile: (azimut, raza orizontala a axei, raza dopului) ----------------
# 8 dopuri, cate 4 pe parte (foaia: 4 se vad din spate, 6 din fata; fata ramane
# libera). Cele din spate atarna sub z 0.90, sub banda masurata a gabaritului:
# tetiera muscle-ului e la ~0.355 din axa acolo (probe_driver_fit le prindea cu
# 0.7 cm la 0.316 + 0.050), deci spatele e 0.305 + 0.045 = 0.350.
CORKS = [(40.0, 0.385, 0.050), (76.0, 0.395, 0.050), (114.0, 0.352, 0.050),
         (155.0, 0.305, 0.045)]
CORK_R = 0.050            # raza dopului (diametru 10 cm)
CORK_H = 0.108            # inaltimea dopului
CORK_STEM_R = 0.017       # codita: 3.4 cm grosime
CORK_STEM = 0.072         # codita sub bor: dopurile ies sub buza, vizibile din camera de cursa
CORK_SEG = 10

# --- fata --------------------------------------------------------------------
# Dunga de crema: scurta si ingusta, peste puntea nasului si varful obrajilor,
# la nivelul marginii de jos a ochilor; capetele coboara sub ochi. Nasul sta
# clar sub ea, gura mult mai jos.
CREAM_EL = -2.5           # elevatia la mijloc (puntea nasului)
CREAM_DROP = 4.0          # cat coboara capetele (sub ochi)
CREAM_AZ = 23.0           # cat se intinde pe fiecare obraz
CREAM_W = 0.022
NOSE_EL = -13.0
NOSE_R = (0.036, 0.030, 0.032)

# --- gulerul ridicat (spatiul LOCAL al piesei Torso: 0.20 in ansamblu) --------
COLLAR_Z0 = 0.355         # baza (0.555 in ansamblu), ingropata in umeri
COLLAR_Z1 = 0.462         # varful la ceafa (0.662): sub barbia capului mare
COLLAR_RX, COLLAR_RY = 0.190, 0.160   # raza inelului (axa tubului)
COLLAR_TUBE = 0.017       # jumatate din grosimea peretelui
COLLAR_FLARE = 0.012      # varful se rasfrange in afara
COLLAR_FRONT = 0.35       # in fata gulerul are doar 35% din inaltime (V)


def _brim_radius(az):
    """Raza orizontala a buzei borului la azimutul az (fara rulou)."""
    a = math.radians(az)
    sa, ca = math.sin(a), math.cos(a)
    ry = BRIM_FRONT if ca >= 0 else BRIM_BACK
    sx = 1.0 - BRIM_BACK_TAPER * max(-ca, 0.0) ** 2
    return math.hypot(BRIM_HALF_WIDTH * sx * sa, ry * ca)


def _cork_azimuths():
    out = []
    for az, _r, _c in CORKS:
        out += [az, -az]
    return out


def _wave(az):
    """Unda borului: BRIM_LOBES lobi egali, simetrici stanga-dreapta (creasta
    in fata si in spate). Dopurile atarna fiecare de inaltimea locala a borului."""
    return BRIM_WAVE * math.cos(math.radians(BRIM_LOBES * az))


def _brim_dz(az, r):
    t = max(0.0, min(1.0, (r - BRIM_ROOT) / max(_brim_radius(az) - BRIM_ROOT, 1e-6)))
    s = t * t * (3.0 - 2.0 * t)   # racord lin: panta zero la radacina si la buza
    return (_wave(az) * t * t - BRIM_SLOPE * s
            - BRIM_DROOP * max(math.cos(math.radians(az)), 0.0) ** 2 * t * t)


def _wave_brim(b):
    faces = brim(b, BRIM_Z, BRIM_HALF_WIDTH, BRIM_FRONT, BRIM_BACK, HAT,
                 thickness=BRIM_THICK, edge_thick=BRIM_EDGE, power=2.0,
                 segments=BRIM_SEGMENTS, rings=BRIM_RINGS, edge_bias=1.6,
                 taper_back=BRIM_BACK_TAPER)
    verts = set()
    for f in faces:
        verts.update(f.verts)
    for v in verts:
        r = math.hypot(v.co.x, v.co.y)
        if r < 1e-6:
            continue
        az = math.degrees(math.atan2(v.co.x, v.co.y))
        v.co.z += _brim_dz(az, r)


def cork(b, az, r, rr=CORK_R):
    """Dop de pluta (raza rr) pe o codita groasa, atarnat sub bor la (az, r)."""
    a = math.radians(az)
    x, y = r * math.sin(a), r * math.cos(a)
    under = BRIM_Z - BRIM_THICK * 0.5 + _brim_dz(az, r)
    top = under - CORK_STEM
    bot = top - CORK_H
    soft_tube(b, [(x, y, under + 0.014), (x, y, top - 0.008)], CORK_STEM_R, CORK,
              segments=8, dome_start=False, dome_end=False)
    e = 0.014
    prof = [(0.0, bot), (rr * 0.70, bot), (rr - e * 0.25, bot + e * 0.35),
            (rr, bot + e), (rr, top - e), (rr - e * 0.25, top - e * 0.35),
            (rr * 0.70, top), (0.0, top)]
    lathe(b, prof, CORK, segments=CORK_SEG,
          matrix=Matrix.Translation(Vector((x, y, 0.0))))


def hat(b):
    """Geometrie ADAUGATA in piesa Head: calota, bor valurit, dopuri, nas,
    crema de soare."""
    st = [(z, hx, hy, 0.0, cy) for z, hx, hy, cy in CROWN]
    soft_loft(b, st, HAT, segments=28, n=2.0, cap_start=0.0, cap_end=0.0)
    _wave_brim(b)
    for az, r, rr in CORKS:
        for s in (-1.0, 1.0):
            cork(b, s * az, r, rr)
    # crema: banda alba de la un obraz la altul, peste nas
    line = []
    for k in range(7):
        t = -1.0 + 2.0 * k / 6.0
        line.append((CREAM_AZ * t, CREAM_EL - CREAM_DROP * t * t))
    head_strip(b, line, CREAM_W, CREAM, lift=FEATURE_LIFT, taper=0.8)
    # nasul: bila mica de piele, deasupra cremei
    p, n = head_point(0.0, NOSE_EL, lift=0.0)
    ball(b, p + n * (NOSE_R[1] * 0.55), NOSE_R, SKIN, segments=12, rings=7)


def tall_collar(b):
    """Geometrie ADAUGATA in piesa Torso: gulerul inalt, ridicat."""
    zc = 0.5 * (COLLAR_Z0 + COLLAR_Z1)
    hh = 0.5 * (COLLAR_Z1 - COLLAR_Z0)
    faces = collar(b, SHIRT, z=zc, radius=COLLAR_RX, tube=COLLAR_TUBE,
                   height=hh / COLLAR_TUBE, segments=28, tube_segments=8,
                   cy=0.0, depth=COLLAR_RY / COLLAR_RX)
    verts = set()
    for f in faces:
        verts.update(f.verts)
    for v in verts:
        th = math.degrees(math.atan2(v.co.x, v.co.y))
        u = max(0.0, min(1.0, (v.co.z - COLLAR_Z0) / (2.0 * hh)))
        # in fata gulerul coboara (V); la ceafa ramane intreg
        k = max(0.0, min(1.0, (abs(th) - 25.0) / 60.0))
        k = k * k * (3.0 - 2.0 * k)
        h = COLLAR_FRONT + (1.0 - COLLAR_FRONT) * k
        v.co.z = COLLAR_Z0 + (v.co.z - COLLAR_Z0) * h
        # varful se rasfrange in afara
        f = 1.0 + COLLAR_FLARE * u * u / COLLAR_RX
        v.co.x *= f
        v.co.y *= f


SPEC = dict(
    id="bushman",
    skin=SKIN,
    hips=dict(slot=TROUSERS),
    torso=dict(slot=SHIRT, waist="covered"),
    head=dict(slot=SKIN),
    face=dict(brows="neutral", mouth="smile", eye_az=20.0, eye_el=4.0,
              eye_size=(5.0, 7.6), brow_gap=10.0, brow_len=(9.0, 27.0),
              mouth_el=-31.0, mouth_shape=(5.5, 15.0)),
    arm=dict(sleeve=SHIRT, sleeve_len="short"),
    leg=dict(trousers=TROUSERS, shoe=BOOTS, boot_top=-0.22),
    extra=dict(Head=hat, Torso=tall_collar),
    waive={"Torso.z": "gulerul ridicat urca la ceafa pana la ~0.66, sub barbia capului"},
    hat_budget=True,
    preview=dict(front_side=+1),
)

build_driver_v2(SPEC, "vehicles/driver_v2_bushman.glb")
