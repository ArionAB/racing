r"""Sofer v2 — Italia: centurionul roman.

Foaia: docs/asset_briefs/img/drivers/concept_italy_centurion.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_centurion.py
    python tools/blender/compare_driver_concept.py centurion concept_italy_centurion.png

Casca rotunda gri-albastra (PAINTED) cu buza bombata, aparatori de obraz,
aparatoare de ceafa si o nervura de otel peste crestet, de la o ureche la alta;
pe nervura, creasta rosie in evantai (lata din fata si din spate, o lama subtire
din lateral). Placi rotunde gri-albastre pe umeri (pe Torso, ASEZATE pe umar),
armura gri-albastra pe tot trunchiul (waist="covered"), maneci scurte rosii,
pantaloni rosii pana sub genunchi, gambe goale, sandale maro inchis cu talpa
groasa si curele late. Fata: sprancene incruntate, gura in jos, piele 2.

Creasta si gabaritul: peste z 1.25 lateralul e <= 0.31 din axa capului. In
foaie evantaiul e ~1.3 x latimea castii si se lateste in sus; la noi nu poate
trece de 0.30 de axa, deci e un evantai cu laturi verticale, cat casca de lat
(0.60), compensat in inaltime (varful la 1.50). Grosimea fata-spate 7 cm.

Biblioteca nu are: placa curbata deschisa (`patch`, ca la samurai), placa in
relief cu contur liber (`fan_slab`) si sandala (`sandal_leg`, tubul piciorului
copiat din body_leg + talpa, laba si curele proprii) — scrise local.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = ROCK_LIGHT
STEEL = PAINTED           # casca, placile de umar, armura
RED = CAR_RED             # creasta, maneci, pantaloni
SANDAL = LOG_DARK

# --- casca (spatiul LOCAL al piesei Head; ansamblu = local + 0.64) ------------
# Calota = coaja pe elipsoidul capului, ridicata HELMET_GAP pe normala. Marginea
# de jos are cota (elevatie pe cap) dependenta de azimut: sus in fata (deasupra
# sprancenelor), la ureche pe laterale, mai jos in spate.
HELMET_GAP = 0.036
RIM_EL = dict(front=22.0, side=4.0, back=-6.0)   # grade de elevatie
RIM_FRONT_HALF = 30.0                            # pana aici marginea e la cota din fata
BAND_OUT = 0.018          # buza bombata a castii, peste calota
BAND_DEG = 8.0            # inaltimea buzei (grade de elevatie)
HELMET_SEGMENTS = 28
HELMET_T = (0.14, 0.28, 0.42, 0.56, 0.69, 0.80, 0.89, 0.96)
# Aparatorile de obraz: (az0, az1) pentru partea dreapta (oglindite), jos la
# CHEEK_EL_BOT; colturile de jos rotunjite cu CHEEK_ROUND grade.
CHEEK_AZ = (54.0, 114.0)
CHEEK_EL_BOT = -31.0
CHEEK_ROUND = 11.0
CHEEK_THICK = 0.030
# Aparatoarea de ceafa: az in spate, jos la NECK_EL_BOT, evazata cu NECK_FLARE
NECK_AZ = (122.0, 238.0)
NECK_EL_BOT = -34.0
NECK_FLARE = 0.030
NECK_THICK = 0.030
# Nervura de otel peste crestet (suportul crestei), de la o ureche la alta
RIDGE_EL0 = 24.0
RIDGE_R = 0.046           # jumatate din latimea fata-spate
RIDGE_FLAT = 0.45

# --- creasta in evantai (cote in ANSAMBLU, x lateral, z sus) ------------------
FAN_HALF_W = 0.315        # colturile rotunjite il aduc la ~0.305 din axa (<= 0.31)
FAN_BOT = 1.09            # marginea de jos (in casca; colturile pe suprafata ei)
FAN_BOT_HALF_W = 0.235    # colturile de jos: laturile se rasfira in sus, ca
                          # razele unui evantai, pana la FAN_HALF_W
FAN_SIDE_TOP = 1.31       # coltul de sus al laturii
FAN_TOP = 1.45            # varful arcului (parabola)
FAN_CORNER_R = 0.045      # raza rotunjirii colturilor conturului
FAN_ARC_P = 2.0           # exponentul arcului: z = side + (top - side)(1 - |x/W|^p)
FAN_Y = -0.006            # planul evantaiului (putin in spatele axei)
FAN_HALF_T = 0.036        # jumatate din grosimea fata-spate (7.2 cm)
FAN_ROUND = 0.026         # raza rotunjirii muchiilor

# --- placile de umar: pe TORSO, asezate pe umar ------------------------------
# Cote in ANSAMBLU (Torso are originea la z 0.20). Domul bratului e sus la
# ~0.60: burta placii coboara la ~0.58, ascunsa in domul bratului (contact in
# repaus). Pozitia aleasa cu o sonda pe varfurile bratului (bratul rotit +-16°
# si ridicat / coborat 50° in jurul umarului): ridicat 50° nu intra in placa;
# coborat 50° si rotit 16° isi ascunde domul umarului in burta ei (acceptat
# la garda / samurai), nu iese prin varf.
PLATE_C = (0.285, -0.015, 0.650)
PLATE_R = (0.135, 0.120, 0.068)
PLATE_TILT = 16.0         # grade, marginea exterioara in jos

# --- picioare ------------------------------------------------------------------
TROUSER_S = LEG_S_KNEE + 0.06   # tivul putin sub genunchi
# Sandala, spatiul local al piciorului (z 0 = sold, 0.07 in ansamblu). Talpa
# groasa pe toata latimea ghetei din biblioteca; laba piciorului mai ingusta.
SOLE_BOT = -0.484         # -0.414 in ansamblu (limita -0.42)
SOLE_H = 0.052
FOOT_SCALE = (0.86, 0.80)  # laba: semiaxe x / z fata de gheata bibliotecii
STRAPS = ((0.430, 0.530),)   # y local: o curea lata peste laba, ca in foaie
STRAP_BULGE = 0.014


def _smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)


def patch(b, us, vs, pos, slot):
    """Placa groasa inchisa pe o grila: pos(u, v, h) -> punct, h 0 = fata
    interioara, 1 = exterioara (ca la samurai)."""
    new_v, new_f = b.bm.verts.new, b.bm.faces.new
    out = [[new_v(pos(u, v, 1.0)) for v in vs] for u in us]
    inn = [[new_v(pos(u, v, 0.0)) for v in vs] for u in us]
    faces = []
    nu, nv = len(us), len(vs)
    for i in range(nu - 1):
        for j in range(nv - 1):
            for g, rev in ((out, False), (inn, True)):
                q = (g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1])
                faces.append(new_f(tuple(reversed(q)) if rev else q))
    for i in range(nu - 1):
        for j in (0, nv - 1):
            faces.append(new_f((out[i][j], out[i + 1][j], inn[i + 1][j], inn[i][j])))
    for j in range(nv - 1):
        for i in (0, nu - 1):
            faces.append(new_f((out[i][j], out[i][j + 1], inn[i][j + 1], inn[i][j])))
    bmesh.ops.recalc_face_normals(b.bm, faces=faces)
    for f in faces:
        f[b.slot] = slot
    return faces


def rim_el(az):
    a = abs(_wrap(az))
    if a <= 90.0:
        t = _smooth((a - RIM_FRONT_HALF) / (90.0 - RIM_FRONT_HALF))
        return RIM_EL["front"] + (RIM_EL["side"] - RIM_EL["front"]) * t
    t = _smooth((a - 90.0) / 90.0)
    return RIM_EL["side"] + (RIM_EL["back"] - RIM_EL["side"]) * t


def helmet_bowl(b):
    # randurile de jos: (grade peste margine, lift in plus peste HELMET_GAP)
    low = [(-2.0, -0.030), (0.0, BAND_OUT), (BAND_DEG, BAND_OUT),
           (BAND_DEG + 2.5, 0.0)]
    rows = [("low", d, e) for d, e in low] + [("up", t, 0.0) for t in HELMET_T]

    def warp(p, th, v):
        k = int(round(v * 100.0))
        if k >= len(rows):
            return head_surface(Vector((0.0, 0.0, 1.0)), HELMET_GAP)[0]
        kind, a, e = rows[k]
        e0 = rim_el(th)
        if kind == "low":
            el = e0 + a
        else:
            el0 = e0 + BAND_DEG + 2.5
            el = el0 + (90.0 - el0) * a
        return head_point(th, el, HELMET_GAP + e)[0]

    st = [(k * 0.01, 0.2, 0.2) for k in range(len(rows))]
    st.append((len(rows) * 0.01, 0.0, 0.0))
    soft_loft(b, st, STEEL, segments=HELMET_SEGMENTS, warp=warp, cap_start=None)


def helmet_guards(b):
    """Aparatorile de obraz (doua) si aparatoarea de ceafa: placi pe cap, cu
    marginea de sus ascunsa sub buza castii."""
    us = [i / 8.0 for i in range(9)]
    vs = [0.0, 0.2, 0.45, 0.7, 0.88, 1.0]
    for side in (-1.0, 1.0):
        def cheek(u, v, h, side=side):
            az = CHEEK_AZ[0] + (CHEEK_AZ[1] - CHEEK_AZ[0]) * u
            top = rim_el(az) + 3.0
            bot = CHEEK_EL_BOT + CHEEK_ROUND * abs(2.0 * u - 1.0) ** 3
            el = top + (bot - top) * v
            edge = min(u, 1.0 - u, 1.0 - v)
            t = CHEEK_THICK * max(0.35, _smooth(edge / 0.16))
            base = HELMET_GAP + 0.004 - CHEEK_THICK
            return head_point(side * az, el, base + t * h)[0]
        patch(b, us, vs, cheek, STEEL)

    us = [i / 12.0 for i in range(13)]

    def neck(u, v, h):
        az = NECK_AZ[0] + (NECK_AZ[1] - NECK_AZ[0]) * u
        top = rim_el(az) + 3.0
        el = top + (NECK_EL_BOT - top) * v
        edge = min(u, 1.0 - u, 1.0 - v)
        t = NECK_THICK * max(0.35, _smooth(edge / 0.12))
        base = HELMET_GAP + 0.002 - NECK_THICK + NECK_FLARE * v * v
        return head_point(az, el, base + t * h)[0]
    patch(b, us, vs, neck, STEEL)


def helmet_ridge(b):
    """Nervura de otel peste crestet, in planul crestei: suportul evantaiului."""
    els = [RIDGE_EL0, 38.0, 52.0, 65.0, 77.0, 87.0]
    line = [(-90.0, e) for e in els] + [(90.0, e) for e in reversed(els)]
    pts, nrm = [], []
    for az, el in line:
        p, n = head_point(az, el, HELMET_GAP - 0.004)
        p.y += FAN_Y
        pts.append(p)
        nrm.append(n)
    soft_tube(b, pts, RIDGE_R, STEEL, segments=10, normals=nrm, flatten=RIDGE_FLAT,
              dome_rings=1)


def _fan_outline():
    """Conturul evantaiului in (x, z ansamblu), convex, in sens trigonometric
    privit din fata (+Y)."""
    W, B = FAN_HALF_W, FAN_BOT_HALF_W
    pts = [Vector((0.0, FAN_BOT)), Vector((B, FAN_BOT)), Vector((W, FAN_SIDE_TOP))]
    corners = {1, 2}
    n = 12
    for k in range(1, n):
        x = W * (1.0 - 2.0 * k / n)
        z = FAN_SIDE_TOP + (FAN_TOP - FAN_SIDE_TOP) * (1.0 - abs(x / W) ** FAN_ARC_P)
        pts.append(Vector((x, z)))
    corners |= {len(pts), len(pts) + 1}
    pts += [Vector((-W, FAN_SIDE_TOP)), Vector((-B, FAN_BOT))]
    # cele 4 colturi rotunjite (Bezier patratica): perna de vinil, nu carton
    out = []
    m = len(pts)
    for i, p in enumerate(pts):
        if i not in corners:
            out.append((p.x, p.y))
            continue
        a, c = pts[i - 1], pts[(i + 1) % m]
        pa = p + (a - p).normalized() * FAN_CORNER_R
        pc = p + (c - p).normalized() * FAN_CORNER_R
        for k in range(4):
            t = k / 3.0
            q = pa * (1 - t) ** 2 + p * (2 * t * (1 - t)) + pc * t * t
            out.append((q.x, q.y))
    # scoate dublurile
    clean = []
    for p in out:
        if not clean or (Vector(p) - Vector(clean[-1])).length > 1e-4:
            clean.append(p)
    if (Vector(clean[0]) - Vector(clean[-1])).length < 1e-4:
        clean.pop()
    return clean


def fan_slab(b):
    """Placa groasa cu contur liber si muchii rotunjite (perna), in planul XZ,
    centrata pe y = FAN_Y. Contur convex: inelele interioare se trag radial
    spre centru cu `inset`."""
    hz = JOINTS["Head"][2]
    pts = _fan_outline()
    cx, cz = 0.0, (FAN_BOT + FAN_TOP) * 0.5
    h, r = FAN_HALF_T, FAN_ROUND
    profile = []
    for a in (0.0, 35.0, 70.0, 90.0):
        ar = math.radians(a)
        profile.append((-((h - r) + r * math.cos(ar)), r * (1.0 - math.sin(ar))))
    profile += [(-y, ins) for y, ins in reversed(profile)]
    new_v, new_f = b.bm.verts.new, b.bm.faces.new
    rings = []
    for y, ins in profile:
        ring = []
        for x, z in pts:
            d = Vector((x - cx, z - cz))
            L = d.length
            f = max(L - ins, 0.0) / L
            ring.append(new_v((cx + d.x * f, FAN_Y + y, cz + d.y * f - hz)))
        rings.append(ring)
    faces = []
    m = len(pts)
    for k in range(len(rings) - 1):
        for i in range(m):
            j = (i + 1) % m
            faces.append(new_f((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i])))
    for ring, y in ((rings[0], -h - 0.004), (rings[-1], h + 0.004)):
        c = new_v((cx, FAN_Y + y, cz - hz))
        for i in range(m):
            faces.append(new_f((c, ring[(i + 1) % m], ring[i])))
    bmesh.ops.recalc_face_normals(b.bm, faces=faces)
    for f in faces:
        f[b.slot] = RED
    return faces


def helmet(b):
    helmet_bowl(b)
    helmet_guards(b)
    helmet_ridge(b)
    fan_slab(b)


def shoulder_plates(b):
    cx, cy, cz = PLATE_C
    for side in (-1.0, 1.0):
        rot = Matrix.Rotation(math.radians(PLATE_TILT * side), 4, "Y")
        ball(b, (cx * side, cy, cz - JOINTS["Torso"][2]), PLATE_R, STEEL,
             segments=16, rings=8, matrix=rot)


# Gheata bibliotecii (body_leg), ca referinta pentru sandala:
# (y, semiaxa x, semiaxa z, centru x, centru z)
SHOE_ST = [(0.262, 0.0, 0.0, 0.0, -0.380), (0.288, 0.094, 0.090, 0.0, -0.382),
           (0.345, 0.120, 0.102, 0.0, -0.383), (0.440, 0.125, 0.101, 0.0, -0.385),
           (0.540, 0.120, 0.090, 0.0, -0.393), (0.612, 0.098, 0.070, 0.0, -0.410),
           (0.648, 0.0, 0.0, 0.0, -0.418)]


def sandal_leg(b, side):
    """Piciorul: tubul din body_leg (pantaloni rosii pana sub genunchi, gamba
    goala cu treapta tivului) + sandala: talpa groasa maro, laba goala, doua
    curele late in relief."""
    pts = [Vector((p.x * side, p.y, p.z)) for p in _leg_pts()]
    key = [Vector((p[0] * side, p[1], p[2])) for p in LEG_PATH]
    radii = _radii_along(pts, key, LEG_RADII)
    hem = 0.008
    rules = [Band(-1.0, TROUSER_S, RED), Band(TROUSER_S, 9.0, None, bulge=-hem)]
    soft_tube(b, pts, radii, SKIN, segments=12, rules=rules,
              dome_start=False, dome_end=True, dome_rings=1)
    # talpa: aceeasi amprenta ca gheata, plata (superelipsa), groasa SOLE_H
    sole = []
    for y, ha, hb, ca, cb in SHOE_ST:
        k = 1.0 if ha > 0 else 0.0
        sole.append((y, ha, SOLE_H * 0.5 * k, ca, SOLE_BOT + SOLE_H * 0.5))
    soft_loft(b, sole, SANDAL, segments=16, n=3.0, axis="y")
    # laba: gheata ingustata si turtita, asezata pe talpa
    foot = []
    for y, ha, hb, ca, cb in SHOE_ST:
        hz = hb * FOOT_SCALE[1]
        bot = SOLE_BOT + SOLE_H - 0.012
        foot.append((y, ha * FOOT_SCALE[0], hz, ca, bot + hz if hb > 0 else cb))
    foot[0] = (foot[0][0] + 0.01, 0.0, 0.0, 0.0, -0.385)
    foot[-1] = (foot[-1][0] - 0.012, 0.0, 0.0, 0.0, SOLE_BOT + SOLE_H + 0.02)
    straps = [Band(y0, y1, SANDAL, bulge=STRAP_BULGE) for y0, y1 in STRAPS]
    soft_loft(b, foot, SKIN, segments=16, n=2.3, axis="y", rules=straps)


SPEC = dict(
    id="centurion",
    skin=SKIN,
    hips=dict(slot=RED),
    torso=dict(slot=STEEL, waist="covered",
               rules=[Band(0.0, 0.035, STEEL, bulge=0.008)]),
    head=dict(slot=SKIN),
    face=dict(brows="angry", mouth="frown", eye_az=20.0, eye_el=0.0,
              eye_size=(4.6, 6.6), brow_gap=10.0, brow_len=(8.0, 28.0),
              brow_w=0.022, mouth_el=-30.0, mouth_shape=(-4.0, 9.0)),
    arm=dict(sleeve=RED, sleeve_len=0.17),
    build=dict(Leg=sandal_leg),
    extra=dict(Head=helmet, Torso=shoulder_plates),
    waive={"Torso.w": "placile de umar pe Torso, |x| <= 0.46 (brief)",
           "Torso.z": "placile de umar pe Torso, z <= 0.74 (brief)"},
    preview=dict(front_side=-1),
    hat_budget=True,
)

build_driver_v2(SPEC, "vehicles/driver_v2_centurion.glb")
