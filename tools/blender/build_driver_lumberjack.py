r"""Sofer v2 — Canada: taietorul de lemne (lumberjack).

Foaia: docs/asset_briefs/img/drivers/concept_canada_lumberjack.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_lumberjack.py
    python tools/blender/compare_driver_concept.py lumberjack concept_canada_lumberjack.png

Caciula rosie tricotata cu rever gros rulat si pompon alb mare in varf; barba
plina, rotunda, maro inchis, de la o ureche la alta (si parul de la ceafa, sub
caciula); nas mic; guler gros aproape negru, ridicat in jurul gatului; geaca in
carouri MARI rosu / aproape negru (trunchi si maneci); pantaloni gri-albastri;
ghete maro inchis. Fata: blanda, putin stanjenita — sprancene „soft”,
zambet mic.

Local (nu exista in biblioteca): `fur_ring` — o coaja INCHISA pe azimut in
jurul capului, cu marginea de sus si de jos functii de azimut (barba coboara
de la tample spre mustata, parul urca sub caciula la ceafa) si grosime per
azimut. head_shell are margini drepte in (az, el), deci barba + par ar fi
cerut trei coji suprapuse. Plasa e o singura foaie (fara fata interioara):
marginile ei se ingroapa in cap (grosime 0, BEARD_SINK).
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = SAND_LIGHT
HAT = CAR_RED
POMPOM = FOAM_WHITE
BEARD = LOG_DARK            # barba, parul de la ceafa, sprancenele
JACKET_A = CAR_RED
JACKET_B = VOLCANIC_BLACK
COLLAR = VOLCANIC_BLACK
TROUSERS = PAINTED
BOOTS = LOG_DARK

# --- caciula (spatiul LOCAL al piesei Head; ansamblu = local + 0.64) ----------
# Gabaritul: sub 0.61 local <= 0.37 spate / 0.48 lateral / 0.54 fata; peste,
# <= 0.27 spate / 0.31 lateral / 0.20 fata (raze orizontale din axa capului).
# Reverul: inel gros rulat, de la sprancene (0.35 local = 0.99) pana la 0.505.
# (z, semiaxa x, semiaxa y)
CUFF = [(0.348, 0.266, 0.252), (0.362, 0.292, 0.276), (0.395, 0.314, 0.298),
        (0.440, 0.316, 0.300), (0.478, 0.302, 0.286), (0.498, 0.276, 0.261),
        (0.508, 0.252, 0.238)]
# Calota: (z, semiaxa x, semiaxa y, centru y). Cu ~4 cm mai ingusta decat
# reverul, ca rulou sa se citeasca separat (santul din foaie). Peste 0.61 se strange si se
# trage putin inapoi, ca fata ei sa stea in 0.20 de axa; pol la 0.75 (1.39):
# dom inalt ca in foaie, cam cat reverul.
CROWN = [(0.47, 0.270, 0.256, 0.000), (0.54, 0.272, 0.258, -0.006),
         (0.585, 0.263, 0.249, -0.013), (0.607, 0.253, 0.240, -0.017),
         (0.640, 0.229, 0.216, -0.030), (0.680, 0.201, 0.189, -0.034),
         (0.715, 0.158, 0.149, -0.036), (0.740, 0.098, 0.092, -0.036),
         (0.750, 0.0, 0.0, -0.036)]
HAT_SEGMENTS = 24
HAT_TILT = 0.08            # caciula trasa pe ceafa: reverul coboara cu atat in spate
CROWN_TILT_TOP = 0.62      # calota se inclina doar sub cota asta (pomponul ramane centrat)
POMPOM_CENTER = (0.0, -0.034, 0.842)   # 1.482 in ansamblu, centrat pe calota
POMPOM_R = (0.132, 0.128, 0.122)       # mare, ca in foaie (~0.4 din latimea caciulii)

# --- barba si parul: fur_ring ---------------------------------------------------
# Marginea de sus a barbii (el, grade) dupa |az|: sub nas in fata, urca pe
# obraz pana sub ochi, apoi perciunii urca sub rever; la ceafa parul intra sub
# rever. Marginea de jos: sub barbie in fata, pe ceafa in spate.
BEARD_TOP = [(0.0, -18.0), (24.0, -16.0), (40.0, -9.0), (55.0, 2.0), (75.0, 24.0),
             (180.0, 30.0)]
BEARD_BOT = [(0.0, -86.0), (60.0, -82.0), (110.0, -80.0), (180.0, -80.0)]
BEARD_THICK = [(0.0, 0.058), (35.0, 0.056), (70.0, 0.044), (105.0, 0.026),
               (180.0, 0.020)]
BEARD_FADE_BOT = [(0.0, 0.45), (80.0, 0.40), (140.0, 0.12), (180.0, 0.10)]
                           # fractiunea de jos pe care se subtiaza: lunga sub
                           # barbie, scurta la ceafa (altfel pielea iese printre fire)
BEARD_FADE_TOP = 0.18      # fractiunea de sus (linia de pe obraz: treapta scurta)
BEARD_ZMIN = -0.35         # grosimea sub barbie iese inainte, nu in jos (gulerul)
BEARD_SINK = -0.006        # marginile se ingroapa in cap
BEARD_N_AZ, BEARD_N_EL = 32, 8

# --- fata ----------------------------------------------------------------------
NOSE_AT = (0.0, -6.0)                  # (az, el)
NOSE_R = (0.040, 0.034, 0.032)
MUSTACHE_LINE = [(-36.0, -13.0, 0.020), (-24.0, -19.0, 0.031), (-10.0, -21.0, 0.034),
                 (0.0, -19.5, 0.030), (10.0, -21.0, 0.034), (24.0, -19.0, 0.031),
                 (36.0, -13.0, 0.020)]  # (az, el, raza)
MOUTH_EL, MOUTH_HALF, MOUTH_CURVE, MOUTH_W = -35.0, 10.0, 3.5, 0.024

# --- trunchi: carouri mari, cam 4 pe spate ------------------------------------
CHECK_COLS = 8             # pe toata circumferinta: 4 pe spate, 4 in fata
CHECK_ROWS = 3
CHECK_Z = (0.0, 0.42)      # local trunchi (0.20 .. 0.62 in ansamblu)
SLEEVE_COLS, SLEEVE_ROWS = 4, 3


def _lerp_table(tab, x):
    x = abs(x)
    for (x0, y0), (x1, y1) in zip(tab, tab[1:]):
        if x <= x1 + 1e-9:
            f = (x - x0) / max(x1 - x0, 1e-9)
            f = f * f * (3.0 - 2.0 * f)
            return y0 + (y1 - y0) * f
    return tab[-1][1]


def _smooth01(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)


def _beard_point(az, u):
    """(punct, grosime, normala capului) pe barba la azimut az si fractiunea
    u (0 = marginea de jos, 1 = cea de sus)."""
    lo, hi = _lerp_table(BEARD_BOT, az), _lerp_table(BEARD_TOP, az)
    el = lo + (hi - lo) * u
    t = _lerp_table(BEARD_THICK, az) * _smooth01(u / _lerp_table(BEARD_FADE_BOT, az)) \
        * _smooth01((1.0 - u) / BEARD_FADE_TOP)
    p, n = head_point(az, el, BEARD_SINK)
    d = n.copy()
    if d.z < BEARD_ZMIN:
        d.z = BEARD_ZMIN
    d.normalize()
    return p + d * t, t, n


def beard_lift(az, el):
    """Cat iese barba peste cap la (az, el): pentru gura / mustata puse peste."""
    lo, hi = _lerp_table(BEARD_BOT, az), _lerp_table(BEARD_TOP, az)
    if not (lo <= el <= hi):
        return 0.0
    _p, t, _n = _beard_point(az, (el - lo) / (hi - lo))
    return t + BEARD_SINK


def fur_ring(b, slot):
    """Barba + parul de la ceafa: o foaie inchisa pe azimut, cu margini
    ingropate in cap."""
    grid = []
    for j in range(BEARD_N_EL + 1):
        u = j / float(BEARD_N_EL)
        row = []
        for i in range(BEARD_N_AZ):
            az = -180.0 + 360.0 * i / BEARD_N_AZ
            p, _t, _n = _beard_point(az, u)
            row.append(b.bm.verts.new(p))
        grid.append(row)
    faces = set()
    for j in range(BEARD_N_EL):
        for i in range(BEARD_N_AZ):
            i2 = (i + 1) % BEARD_N_AZ
            # +el apoi +az: normala spre exterior
            f = b.bm.faces.new((grid[j][i], grid[j + 1][i], grid[j + 1][i2], grid[j][i2]))
            f[b.slot] = slot
            faces.add(f)
    return faces


def lumberjack_face(b):
    """Nas, mustata si gura peste barba (fata de baza vine din SPEC.face)."""
    p, n = head_point(NOSE_AT[0], NOSE_AT[1], 0.012)
    ball(b, p, NOSE_R, SKIN, segments=12, rings=6)
    pts, radii = [], []
    for az, el, r in MUSTACHE_LINE:
        lift = max(beard_lift(az, el), 0.0) + r * 0.45
        q, _n = head_point(az, el, lift)
        pts.append(q)
        radii.append(r)
    soft_tube(b, pts, radii, BEARD, segments=8, dome_rings=2)
    # gura: un zambet MIC, culoarea pielii (buza de jos), peste barba
    line = []
    for k in range(5):
        t = -1.0 + 2.0 * k / 4.0
        line.append((MOUTH_HALF * t, MOUTH_EL + MOUTH_CURVE * t * t))
    lift = max(beard_lift(az, el) for az, el in line) + 0.004
    head_strip(b, line, MOUTH_W, SKIN, lift=lift, depth=0.03)


def _tilt(p, theta, v):
    """warp: spatele caciulii coboara (cu HAT_TILT la ceafa, 0 pe frunte)."""
    back = max(0.0, -p.y) / 0.30
    k = max(0.0, min(1.0, (CROWN_TILT_TOP - v) / (CROWN_TILT_TOP - CUFF[0][0])))
    return Vector((p.x, p.y, p.z - HAT_TILT * min(back, 1.0) * k))


def hat(b):
    """Geometrie ADAUGATA in piesa Head: rever, calota, pompon, barba, fata."""
    soft_loft(b, [(z, ax, ay) for z, ax, ay in CUFF], HAT, segments=HAT_SEGMENTS,
              n=2.0, cap_start=0.0, cap_end=0.0, warp=_tilt)
    soft_loft(b, [(z, ax, ay, 0.0, cy) for z, ax, ay, cy in CROWN], HAT,
              segments=HAT_SEGMENTS, n=2.0, cap_start=0.0, warp=_tilt)
    ball(b, POMPOM_CENTER, POMPOM_R, POMPOM, segments=16, rings=9)
    fur_ring(b, BEARD)
    lumberjack_face(b)


SPEC = dict(
    id="lumberjack",
    skin=SKIN,
    hips=dict(slot=TROUSERS),
    # geaca acopera tot trunchiul; gulerul gros, aproape negru, ridicat. Varful
    # lui ramane la 0.437 local (0.64, plafonul trunchiului); depth 0.76 si
    # cy 0 il tin in adancimea ±0.19.
    torso=dict(slot=JACKET_A, waist="covered",
               rules=[Checks(JACKET_A, JACKET_B, CHECK_COLS, CHECK_Z[0], CHECK_Z[1],
                             CHECK_ROWS)],
               collar=COLLAR, collar_kw=dict(z=0.375, radius=0.185, tube=0.062,
                                             cy=0.0, depth=0.76, segments=24,
                                             tube_segments=8)),
    head=dict(slot=SKIN, neck_slot=BEARD),   # ciotul gatului nu iese piele la ceafa
    face=dict(eye_slot=VOLCANIC_BLACK, brow_slot=BEARD, brows="soft",
              show_mouth=False, eye_az=19.0, eye_el=0.0, eye_size=(5.0, 7.2),
              brow_gap=9.5, brow_len=(8.0, 26.0), brow_w=0.020),
    arm=dict(sleeve=JACKET_A, sleeve_len="long",
             bands=[Checks(JACKET_A, JACKET_B, SLEEVE_COLS, -0.001, ARM_S_WRIST + 0.001,
                           SLEEVE_ROWS)]),
    leg=dict(trousers=TROUSERS, shoe=BOOTS, boot_top=-0.22),
    extra=dict(Head=hat),
    # 5830 tris: incape in bugetul obisnuit (6000), fara hat_budget
    preview=dict(front_side=+1),
)

build_driver_v2(SPEC, "vehicles/driver_v2_lumberjack.glb")
