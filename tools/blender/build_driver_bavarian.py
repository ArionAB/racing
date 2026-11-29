r"""Sofer v2 — Germania: bavarezul (lederhosen).

Foaia: docs/asset_briefs/img/drivers/concept_germany_bavarian.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_bavarian.py
    python tools/blender/compare_driver_concept.py bavarian concept_germany_bavarian.png

Palarie alpina verde cu bor scurt si o pana alba ridicata pe partea STANGA a
calotei (stanga soferului, -X: asa o arata vederea mare 3/4 din spate si
vederea 3/4 din fata; vederea din spate a foii o pune pe dreapta, iar doua
vederi bat una); mustata mare, rasucita, maro inchis; camasa alba cu maneci
scurte suflecate; bretele de piele maro inchis — H pe spate, legate pe piept
de o bareta; pantaloni scurti de piele pana la genunchi, genunchii goi,
sosete albe lungi, pantofi maro inchis.

Local (nu exista in biblioteca): `torso_surface` — punct si normala pe
trunchiul comun (TORSO_STATIONS), ca bretelele sa fie benzi in relief culcate
pe el (soft_tube cu `normals`, ca creasta luchadorului).
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = SAND_LIGHT
HAT = TROPICAL_GREEN
FEATHER = FOAM_WHITE
SHIRT = FOAM_WHITE
LEATHER = LOG_DARK          # bretele, pantaloni scurti
SOCKS = FOAM_WHITE
SHOES = LOG_DARK
MUSTACHE_SLOT = LOG_DARK

# --- palaria (spatiul LOCAL al piesei Head; ansamblu = local + 0.64) ----------
# Gabaritul: sub 0.61 local borul <= 0.37 spate / 0.48 lateral / 0.54 fata;
# peste, calota si pana <= 0.27 spate / 0.31 lateral / 0.20 fata.
BRIM_Z = 0.390            # cota borului (1.03 in ansamblu), chiar peste sprancene
BRIM_HALF_WIDTH = 0.400   # lateral; + buza 0.0475 = 0.4475 (<= 0.48)
BRIM_FRONT = 0.395        # fata (+ buza = 0.4425)
BRIM_BACK = 0.318         # spate (+ buza = 0.366 <= 0.37)
BRIM_BACK_TAPER = 0.40    # diagonalele din spate cad in sectorul de 0.37 (cu ruloul gros)
BRIM_THICK = 0.055        # bor gros, moale
BRIM_EDGE = 0.095         # ruloul buzei (foaia: rulou gros); adauga 0.0475 la raze
BRIM_CURL = 0.050         # lateralele urca putin
BRIM_DROOP = 0.000        # fata ramane plata: sprancenele se vad sub bor
BRIM_LIFT_BACK = 0.070    # spatele borului e intors in sus (palaria alpina)
BRIM_SEGMENTS = 28
CROWN_DENT = 0.030
# Calota: (z local, semiaxa x, semiaxa y, centru y) — trunchi de con rotunjit,
# tras usor inapoi sus, ca fata ei sa ramana in 0.20 peste 0.61.
CROWN = [(0.34, 0.262, 0.250, 0.000), (0.44, 0.247, 0.235, -0.005),
         (0.53, 0.224, 0.212, -0.012), (0.60, 0.200, 0.189, -0.018),
         (0.655, 0.174, 0.164, -0.022), (0.69, 0.146, 0.137, -0.024),
         (0.710, 0.106, 0.099, -0.024), (0.720, 0.060, 0.056, -0.024)]

# --- pana: evantai de 3 lobi turtiti, pe stanga calotei, spre spate ----------
FEATHER_AZ = -125.0       # azimutul bazei (stanga soferului, spre ceafa)
FEATHER_BASE_R = 0.140    # raza orizontala a bazei (ingropata in calota)
FEATHER_BASE_Z = 0.480    # cota bazei (local)
FEATHER_FACING = 150.0    # normala planului: lata din spate (camera de joc, az 180),
                          # din 3/4 spate (az 142) si din 3/4 fata (az -20)
FEATHER_TILT = -3.0       # cat se apleaca spre exterior (negativ: spre calota)
FEATHER_LOBES = [         # (unghi in plan fata de verticala, + = spre exterior,
    (0.0, 0.400, 0.080),  #  lungime, latime): lobi grasi, rotunzi, ca o aripa;
    (20.0, 0.320, 0.072), (39.0, 0.225, 0.064)]  # mari, ca sa se citeasca in cursa
FEATHER_THICK = 0.026

SHORTS_END = LEG_S_KNEE - 0.02   # pantalonii de piele se opresc deasupra genunchiului
SOCK_TOP = -0.10                 # sosetele lungi urca pana sub genunchi (z local gamba)

# Mustata handlebar (locala): o aripa per parte, groasa la mijloc sub nas,
# subtire spre varf, care se rasuceste IN SUS. (az, el, raza) pe fata; az max
# ~37 = ~60% din latimea fetei; partea de jos la el ~-26, zambetul la -40.
MUSTACHE_WING = [(2.0, -15.0, 0.034), (10.0, -17.5, 0.040), (19.0, -19.0, 0.035),
                 (27.0, -17.0, 0.026), (33.0, -11.5, 0.018), (35.5, -5.5, 0.013),
                 (33.5, -1.0, 0.010)]

# --- bretelele (spatiul LOCAL al piesei Torso: z 0 = baza, 0.20 in ansamblu) --
STRAP_X = 0.112           # bretelele urmeaza planul vertical x = ±0.112
STRAP_HALF_W = 0.033      # jumatate din latime
STRAP_FLAT = 0.34         # grosimea (pe normala) / latimea
STRAP_LIFT = -0.001
STRAP_Z0 = 0.036          # capatul de jos (intra in pantaloni)
BAR_Z = 0.375             # bareta orizontala: pe spate (H) si pe piept
STRAP_TOP_Z = 0.405      # peste umar banda intra sub cap (gabaritul trunchiului)
TORSO_N = 2.15            # exponentul trunchiului comun (body_torso)


def _torso_ab(z):
    st = TORSO_STATIONS
    z = max(st[0][0], min(st[-1][0], z))
    for (z0, a0, b0), (z1, a1, b1) in zip(st, st[1:]):
        if z <= z1 + 1e-9:
            f = (z - z0) / (z1 - z0)
            return a0 + (a1 - a0) * f, b0 + (b1 - b0) * f
    return st[-1][1], st[-1][2]


def _torso_p(theta, z):
    a, bb = _torso_ab(z)
    r = math.radians(theta)
    return Vector((a * _se(math.sin(r), TORSO_N), bb * _se(math.cos(r), TORSO_N), z))


def torso_surface(theta, z, lift=0.0):
    """(punct, normala) pe trunchiul comun la (theta, z local)."""
    p = _torso_p(theta, z)
    dt = _torso_p(theta + 1.0, z) - _torso_p(theta - 1.0, z)
    dz = _torso_p(theta, z + 0.004) - _torso_p(theta, z - 0.004)
    n = dt.cross(dz).normalized()
    if n.dot(Vector((p.x, p.y, 0.0))) < 0:
        n = -n
    return p + n * lift, n


def _theta_for_x(z, x0):
    """theta (0..90) pe inelul de la cota z unde |x| = x0."""
    a, _ = _torso_ab(z)
    s = min(1.0, (x0 / a) ** (TORSO_N / 2.0))
    return math.degrees(math.asin(s))


def _z_for_x(theta, x0, lo=0.33, hi=0.44):
    """z (pe umar, unde inelul se strange) la care inelul trece prin |x| = x0."""
    for _ in range(40):
        mid = 0.5 * (lo + hi)
        a, _ = _torso_ab(mid)
        if a * _se(math.sin(math.radians(theta)), TORSO_N) > x0:
            lo = mid
        else:
            hi = mid
    return min(0.5 * (lo + hi), STRAP_TOP_Z)


def _strap(b, line):
    pts, nrms = [], []
    for th, z in line:
        p, n = torso_surface(th, z, STRAP_LIFT)
        pts.append(p)
        nrms.append(n)
    soft_tube(b, pts, STRAP_HALF_W, LEATHER, segments=6, normals=nrms,
              flatten=STRAP_FLAT, dome_rings=1)


def suspenders(b):
    """Geometrie ADAUGATA in piesa Torso: doua bretele peste umeri (in planul
    x = ±STRAP_X, din pantaloni pe spate pana in pantaloni pe piept) si cate
    o bareta orizontala pe spate (H) si pe piept."""
    zs = (STRAP_Z0, 0.09, 0.17, 0.25, 0.33)
    for side in (-1.0, 1.0):
        back = [(180.0 - _theta_for_x(z, STRAP_X), z) for z in zs]
        th_top = _theta_for_x(zs[-1], STRAP_X)
        over = []
        for k in range(1, 4):
            th = th_top + (90.0 - th_top) * k / 4.0
            over.append((180.0 - th, _z_for_x(th, STRAP_X)))
        over.append((90.0, _z_for_x(90.0, STRAP_X)))
        for k in reversed(range(1, 4)):
            th = th_top + (90.0 - th_top) * k / 4.0
            over.append((th, _z_for_x(th, STRAP_X)))
        front = [(_theta_for_x(z, STRAP_X), z) for z in reversed(zs)]
        line = back + over + front
        _strap(b, [(side * th, z) for th, z in line])
    thb = 180.0 - _theta_for_x(BAR_Z, STRAP_X)
    thf = _theta_for_x(BAR_Z, STRAP_X)
    n = 6
    _strap(b, [(_wrap(thb + (360.0 - 2 * thb) * k / n), BAR_Z) for k in range(n + 1)])
    _strap(b, [(-thf + 2 * thf * k / n, BAR_Z) for k in range(n + 1)])


def feather(b):
    az = math.radians(FEATHER_AZ)
    out = Vector((math.sin(az), math.cos(az), 0.0))
    base = Vector((0.0, 0.0, FEATHER_BASE_Z)) + out * FEATHER_BASE_R
    fa = math.radians(FEATHER_FACING)
    nf = Vector((math.sin(fa), math.cos(fa), 0.0))
    up = Vector((0.0, 0.0, 1.0))
    spine = (up * math.cos(math.radians(FEATHER_TILT))
             + out * math.sin(math.radians(FEATHER_TILT))).normalized()
    nf = (nf - spine * nf.dot(spine)).normalized()
    h = spine.cross(nf).normalized()
    if h.dot(out) < 0:            # lobii se rasfira spre EXTERIORUL calotei
        h = -h
    for ang, length, width in FEATHER_LOBES:
        a = math.radians(ang)
        d = (spine * math.cos(a) + h * math.sin(a)).normalized()
        x = d.cross(nf).normalized()
        m = Matrix((x, nf, d)).transposed().to_4x4()
        center = base + d * (length * 0.5)
        ball(b, center, (width, FEATHER_THICK, length * 0.5), FEATHER,
             segments=10, rings=5, matrix=m)


def hat(b):
    """Geometrie ADAUGATA in piesa Head: calota, bor, pana, mustata."""
    st = [(z, hx, hy, 0.0, cy) for z, hx, hy, cy in CROWN]
    soft_loft(b, st, HAT, segments=24, n=2.0, cap_start=0.0, cap_end=-CROWN_DENT)
    brim(b, BRIM_Z, BRIM_HALF_WIDTH, BRIM_FRONT, BRIM_BACK, HAT,
         thickness=BRIM_THICK, edge_thick=BRIM_EDGE, curl_side=BRIM_CURL,
         droop_front=BRIM_DROOP, lift_back=BRIM_LIFT_BACK, power=2.0,
         segments=BRIM_SEGMENTS, rings=3, edge_bias=1.3, curl_exp=2.0, cy=0.0, taper_back=BRIM_BACK_TAPER)
    feather(b)
    handlebar_wings(b)


def handlebar_wings(b):
    """Mustata: doua aripi conice, rasucite in sus la varf (piesa Head)."""
    for side in (-1.0, 1.0):
        pts, radii = [], []
        for az, el, r in MUSTACHE_WING:
            p, _n = head_point(side * az, el, lift=r * 0.5)
            pts.append(p)
            radii.append(r)
        soft_tube(b, pts, radii, MUSTACHE_SLOT, segments=8, dome_rings=2)


SPEC = dict(
    id="bavarian",
    skin=SKIN,
    hips=dict(slot=LEATHER),
    torso=dict(slot=SHIRT, waist="covered",
               collar=SHIRT, collar_kw=dict(tube=0.026, z=0.40, segments=20, tube_segments=6)),
    head=dict(slot=SKIN),
    face=dict(brows="raised", mouth="smile", eye_az=20.0, eye_el=2.0,
              eye_size=(5.4, 8.0), brow_gap=9.5, brow_len=(10.0, 26.0),
              mouth_el=-40.0, mouth_shape=(5.0, 11.0)),
    arm=dict(sleeve=SHIRT, sleeve_len="elbow"),
    # pantalonii scurti fara tivul bombat al bibliotecii ("shorts" pune 8 mm
    # de tiv, iar coapsa e deja la |x| 0.255): pantaloni lungi + banda de piele
    # de la genunchi in jos + soseta, toate ca reguli in ordine
    leg=dict(trousers=LEATHER, length="long", shoe=SHOES,
             bands=[Band(SHORTS_END, 9.0, SKIN),
                    Band(leg_s_at_z(SOCK_TOP), 9.0, SOCKS, bulge=0.004)]),
    extra=dict(Head=hat, Torso=suspenders),
    preview=dict(front_side=-1),
)

build_driver_v2(SPEC, "vehicles/driver_v2_bavarian.glb")
