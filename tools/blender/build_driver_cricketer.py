r"""Sofer v2 — India: jucatorul de cricket.

Foaia: docs/asset_briefs/img/drivers/concept_india_cricketer.jpg
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_cricketer.py
    python tools/blender/compare_driver_concept.py cricketer concept_india_cricketer.jpg

Casca albastra rotunda (coaja putin mai mare decat capul, deschisa la fata),
cu cozoroc scurt si plat in fata, aparatori rotunde pe urechi, gratar din trei
bare groase gri tinut in fata fetei (prins de casca pe laterale) si o dunga
lata portocalie peste crestet, din fata pana in spate. Guler in trei benzi:
portocaliu, alb, verde (de sus in jos). Umerii si partea de sus a manecilor
portocalii; tricou albastru cu maneca lunga pana jos (waist="covered"),
pantaloni albastri, manusi mari albe cu manseta, pantofi albi. Fata
concentrata: sprancene incruntate, gura in jos. Pielea: tonul 3.

Biblioteca nu are o coaja de casca cu marginea la cote diferite (sus pe
frunte, jos pe ceafa) si nici un guler cu benzi: le scriem local, `helmet_shell`
(grila az x el pe cap, cu buza bombata care intra in cap) si `neck_band`
(soft_loft cu Band-uri). Dunga de pe casca e o taietura reala in plasa
(bmesh.ops.bisect_plane la x = +-STRIPE_HALF), apoi slot per fata.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori -------------------------------------------------------------------
SKIN = SAND_SHADOW
KIT = CAR_BLUE            # casca, tricou, pantaloni
ORANGE = LAVA_ORANGE
WHITE = FOAM_WHITE
GREEN = TROPICAL_GREEN
GRILLE = PAINTED

# --- manusile: optiunea de pumn a bibliotecii, la marimea maxima admisa ------
# Contractul masoara pumnul pana la FIST_R_MAX = 0.135 din centrul lui; bila
# manusii ramane in 0.132 (cea mai mare semiaxa). Degetul mare al bibliotecii
# ramane ingropat in manusa (manusa cu degete captusite = o singura perna).
FIST_RADII = (0.128, 0.132, 0.128)
CUFF_W, CUFF_BULGE = 0.075, 0.016     # manseta: raza 0.093 + 0.016 <= 0.11

# --- casca (spatiul LOCAL al piesei Head: ansamblu = local + 0.64; z 1.25 in
# ansamblu = 0.61 local). Gabarit sub 0.61: <= 0.37 spate / 0.48 lateral /
# 0.54 fata. Crestetul castii: 0.53 + HELMET_T = 0.572 local (1.21 < 1.25),
# deci gabaritul de sus nu intra in joc.
HELMET_T = 0.042          # cat iese coaja peste cap
HELMET_COLS = 28          # coloane pe azimut
HELMET_ROWS = 7           # randuri de la margine la crestet
# Marginea cozii (el, grade) dupa azimut: sus pe frunte (deasupra sprancenelor),
# coboara pe tample sub aparatorile de urechi, jos pe ceafa.
RIM = [(0.0, 26.0), (40.0, 26.0), (80.0, -18.0), (110.0, -34.0), (180.0, -50.0)]
STRIPE_HALF = 0.085       # jumatate din latimea dungii portocalii (m)
# Cozorocul: disc (brim) la nivelul marginii din fata, iese PEAK_OUT in fata cozii
PEAK_Z = 0.372
PEAK_HALF_X = 0.262
PEAK_OUT = 0.115
PEAK_THICK, PEAK_EDGE = 0.056, 0.062
PEAK_DROOP = 0.040
# Aparatorile de urechi: perne turtite pe coaja
EAR_AZ, EAR_EL = 90.0, -20.0
EAR_RADII = (0.052, 0.102, 0.128)     # gros (x), lat (y), inalt (z)
# Gratarul: trei bare orizontale (z local) in fata fetei, prinse in doi stalpi
# laterali la azimutul +-GRILLE_AZ, care urca in coaja.
GRILLE_Z = (0.200, 0.110, 0.048)
GRILLE_AZ = 74.0
GRILLE_FRONT, GRILLE_SIDE = 0.110, 0.030   # cat stau barele departe de fata
GRILLE_R, STRUT_R = 0.018, 0.020

# --- gulerul (spatiul LOCAL al piesei Torso: z 0 = 0.20 in ansamblu; trunchiul
# se termina la 0.44). Trei benzi egale, de sus in jos portocaliu, alb, verde.
COLLAR_ST = [(0.338, 0.200, 0.150), (0.352, 0.214, 0.168), (0.375, 0.217, 0.172),
             (0.405, 0.210, 0.168), (0.426, 0.198, 0.158), (0.437, 0.184, 0.146),
             (0.439, 0.170, 0.136)]
COLLAR_CY = 0.010
COLLAR_BANDS = ((0.338, 0.383, GREEN), (0.383, 0.416, WHITE), (0.416, 0.45, ORANGE))
# umerii portocalii pe trunchi (theta in jurul lui +-90) si maneca sus
SHOULDER_TH = (60.0, 120.0)
SHOULDER_Z0 = 0.330
SLEEVE_ORANGE = 0.17      # metri de tub de la umar


def _smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)


def rim_el(az):
    a = abs(_wrap(az))
    for (a0, e0), (a1, e1) in zip(RIM, RIM[1:]):
        if a0 <= a <= a1:
            return e0 + (e1 - e0) * _smooth((a - a0) / (a1 - a0))
    return RIM[-1][1]


def head_r(z, az):
    """Raza orizontala a capului la cota z (local) pe azimutul az."""
    rx, ry, rz = HEAD_RADII
    k = math.sqrt(max(0.0, 1.0 - ((z - HEAD_CENTER.z) / rz) ** 2))
    a = math.radians(az)
    return 1.0 / math.sqrt((math.sin(a) / (rx * k)) ** 2 + (math.cos(a) / (ry * k)) ** 2)


def helmet_shell(b, slot):
    """Coaja cozii: grila (az, el) de la margine la crestet, inchisa sus cu un
    pol; jos o buza rotunda care se intoarce in cap (fara perete interior)."""
    new_v, new_f = b.bm.verts.new, b.bm.faces.new
    cols = [360.0 * i / HELMET_COLS - 180.0 for i in range(HELMET_COLS)]
    rows = []
    for az in cols:
        e0 = rim_el(az)
        col = [head_point(az, e0 + 1.5, -0.012)[0],            # intra in cap
               head_point(az, e0 - 1.8, HELMET_T * 0.55)[0]]   # buza
        for j in range(HELMET_ROWS + 1):
            t = j / float(HELMET_ROWS)
            col.append(head_point(az, e0 + (88.0 - e0) * t, HELMET_T)[0])
        rows.append([new_v(p) for p in col])
    pole = new_v(head_point(0.0, 90.0, HELMET_T)[0])
    faces = set()
    n = len(rows[0])
    for i in range(HELMET_COLS):
        a, c = rows[i], rows[(i + 1) % HELMET_COLS]
        for j in range(n - 1):
            faces.add(new_f((a[j], a[j + 1], c[j + 1], c[j])))
        faces.add(new_f((a[-1], pole, c[-1])))
    for f in faces:
        f[b.slot] = slot
    return faces


def stripe(b, faces, half, slot):
    """Taie plasa la x = +-half si da slotul fetelor dintre taieturi."""
    before = set(b.bm.faces) - set(faces)
    for sx in (-1.0, 1.0):
        cur = [f for f in b.bm.faces if f not in before]
        verts = set()
        edges = set()
        for f in cur:
            verts.update(f.verts)
            edges.update(f.edges)
        bmesh.ops.bisect_plane(b.bm, geom=list(verts) + list(edges) + cur,
                               plane_co=(sx * half, 0.0, 0.0), plane_no=(1.0, 0.0, 0.0))
    for f in b.bm.faces:
        if f in before:
            continue
        if abs(f.calc_center_median().x) < half:
            f[b.slot] = slot


def grille(b):
    """Trei bare groase gri in fata fetei + doi stalpi prinsi in coaja."""
    ends = {-1.0: [], 1.0: []}
    for z in GRILLE_Z:
        pts = []
        steps = 9
        for k in range(steps):
            az = -GRILLE_AZ + 2.0 * GRILLE_AZ * k / (steps - 1)
            c2 = math.cos(math.radians(az)) ** 2
            r = head_r(z, az) + GRILLE_SIDE + (GRILLE_FRONT - GRILLE_SIDE) * c2
            a = math.radians(az)
            pts.append(Vector((r * math.sin(a), r * math.cos(a), z)))
        soft_tube(b, pts, GRILLE_R, GRILLE, segments=8, dome_rings=1)
        ends[-1.0].append(pts[0])
        ends[1.0].append(pts[-1])
    for side, pe in ends.items():
        top = head_point(side * GRILLE_AZ, 6.0, HELMET_T * 0.5)[0]
        path = [pe[2], pe[1], pe[0], top]
        soft_tube(b, path, STRUT_R, GRILLE, segments=8, dome_rings=1)


def helmet(b):
    shell = helmet_shell(b, KIT)
    stripe(b, shell, STRIPE_HALF, ORANGE)
    brim(b, PEAK_Z, PEAK_HALF_X, head_r(PEAK_Z, 0.0) + HELMET_T + PEAK_OUT, 0.20, KIT,
         thickness=PEAK_THICK, edge_thick=PEAK_EDGE, droop_front=PEAK_DROOP,
         segments=16, rings=2, taper_back=0.3)
    for side in (-1.0, 1.0):
        p, nrm = head_point(side * EAR_AZ, EAR_EL, HELMET_T + EAR_RADII[0] * 0.55)
        ball(b, p, EAR_RADII, KIT, segments=12, rings=6, n=2.6)
    grille(b)


def neck_band(b):
    """Guler in trei benzi (spatiul Torso)."""
    st = [(z, hx, hy, 0.0, COLLAR_CY) for z, hx, hy in COLLAR_ST]
    rules = [Band(v0, v1, s) for v0, v1, s in COLLAR_BANDS]
    soft_loft(b, st, WHITE, segments=24, n=2.0, rules=rules,
              cap_start=0.0, cap_end=0.0)


SPEC = dict(
    id="cricketer",
    skin=SKIN,
    hips=dict(slot=KIT),
    torso=dict(slot=KIT, waist="covered",
               rules=[Panel(SHOULDER_TH[0], SHOULDER_TH[1], SHOULDER_Z0, 0.5, ORANGE),
                      Panel(-SHOULDER_TH[1], -SHOULDER_TH[0], SHOULDER_Z0, 0.5, ORANGE)]),
    head=dict(slot=SKIN),
    face=dict(brows="angry", mouth="frown", eye_az=20.0, eye_el=4.0,
              eye_size=(4.6, 6.8), brow_gap=10.0, brow_len=(7.0, 28.0),
              brow_w=0.022, mouth_el=-25.0, mouth_shape=(-4.0, 9.0)),
    arm=dict(sleeve=KIT, sleeve_len="long", fist=WHITE, cuff=WHITE,
             cuff_w=CUFF_W, cuff_bulge=CUFF_BULGE,
             bands=[Band(-1.0, SLEEVE_ORANGE, ORANGE)]),
    leg=dict(trousers=KIT, shoe=WHITE),
    extra=dict(Head=helmet, Torso=neck_band),
    preview=dict(front_side=-1),
)

build_driver_v2(SPEC, "vehicles/driver_v2_cricketer.glb")
