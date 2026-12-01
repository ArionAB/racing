r"""Sofer v2 — Japonia: samuraiul.

Foaia: docs/asset_briefs/img/drivers/concept_japan_samurai.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_samurai.py
    python tools/blender/compare_driver_concept.py samurai concept_japan_samurai.png

Casca (kabuto) aproape neagra: calota rotunda cu buza groasa, sub ea aparatoarea
de ceafa (shikoro) care se evazeaza in spate si pe laterale, deschisa in fata;
semiluna galbena in picioare pe fruntea calotei, culcata spre spate ca varfurile
ei (peste z 1.25) sa ramana in gabaritul strans din fata. Placi rosii mari pe
umeri cu margine aproape neagra (pe piesa Torso, deasupra umarului, cu
derogare pe latimea si inaltimea trunchiului), armura rosie pe
tot trunchiul (waist="covered"), maneci aproape negre, pantaloni gri-albastri,
pantofi aproape negri. Fata: sprancene incruntate, gura in jos.

Biblioteca nu are o „coaja curbata deschisa” (aparatoarea, placile de umar):
o scriem local, `patch`, o placa groasa pe o grila (u, v) cu margini subtiate.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori -------------------------------------------------------------------
SKIN = SAND_LIGHT
HELMET = VOLCANIC_BLACK
CREST = CAR_YELLOW
ARMOR = CAR_RED
TRIM = VOLCANIC_BLACK
SLEEVE = VOLCANIC_BLACK
PANTS = PAINTED
SHOES = VOLCANIC_BLACK

# --- casca (spatiul LOCAL al piesei Head: ansamblu = local + 0.64; z 1.25 in
# ansamblu = 0.61 local). Gabarit: sub 0.61 <= 0.37 spate / 0.48 lateral /
# 0.54 fata; peste, <= 0.27 / 0.31 / 0.20 (raza orizontala din axa capului).
# Calota: (z local, semiaxa x, semiaxa y). Jos o buza groasa (treapta peste
# aparatoare), apoi domul; varful trece putin peste 0.61, deja ingust.
BOWL = [(0.345, 0.296, 0.282), (0.356, 0.318, 0.304), (0.384, 0.322, 0.308),
        (0.398, 0.300, 0.288), (0.45, 0.293, 0.280), (0.51, 0.271, 0.259),
        (0.56, 0.234, 0.224), (0.585, 0.205, 0.196), (0.60, 0.180, 0.172),
        (0.615, 0.148, 0.141), (0.626, 0.110, 0.105),
        (0.640, 0.0, 0.0)]
BOWL_SEGMENTS = 28
# Aparatoarea de ceafa: inele (z local, raza pe lateral, raza in spate) de
# sus in jos; sus intra sub buza calotei, jos se evazeaza ca un clopot (profil
# concav). Forma e POLARA (az = theta), deci sectorul din spate (|az| > 135,
# <= 0.37) si lateralul (<= 0.48) se tin separat: raza trece de la spate la
# lateral intre SKIRT_BLEND[0] si [1] grade.
# Spatele NU se evazeaza: sub z 0.90 in ansamblu (0.26 local) gabaritul
# masurat nu mai spune nimic, iar tetiera muscle-ului sta la ~0.33 in spatele
# axei (probe_driver_fit: 3 cm de ciocnire in repaus la raza 0.357). Spatele
# ramane la ~0.30, evazarea se vede pe laterale.
SKIRT = [(0.372, 0.290, 0.278), (0.32, 0.308, 0.290), (0.26, 0.340, 0.302),
         (0.20, 0.383, 0.304), (0.15, 0.418, 0.300), (0.12, 0.434, 0.298)]
SKIRT_BLEND = (140.0, 96.0)
SKIRT_OPEN = 64.0         # jumatatea deschiderii din fata (grade de la +Y)
SKIRT_THICK = 0.032
SKIRT_COLS = 20
# Semiluna: arc in planul ei, culcat spre spate cu CREST_TILT; baza pe fruntea
# calotei. x = CREST_HALF_W * sin(phi), sus = CREST_RISE * (1 - cos(phi)).
CREST_BASE = (0.0, 0.282, 0.430)
CREST_HALF_W = 0.226
CREST_RISE = 0.270
CREST_SWEEP = 100.0       # phi in [-SWEEP, SWEEP]
CREST_TILT = 30.0         # grade spre spate
CREST_R_MID, CREST_R_TIP = 0.058, 0.026
CREST_FLAT = 0.50         # grosimea fata-spate / latimea benzii

# --- placile de umar (sode), pe piesa TORSO, deasupra umarului (brief, „Piese
# pe umeri"): gabarit |x| <= 0.46, z <= 0.74, y intre -0.19 si +0.19. Cote in
# ANSAMBLU (piesa Torso are originea la z 0.20). Placa e groasa, rotunjita pe
# margini, cu suprafata de mijloc inclinata: coboara spre exterior (patratic,
# ca deasupra radacinii bratului sa ramana sus) si spre spate (drapata peste
# umar, ca fata rosie sa se vada din camera de cursa).
# Placa = O SINGURA tigla rotunjita pe fiecare umar (ca la garda regala):
# elipsoid turtit, cu planul usor patratos (superelipsa), inclinat in afara si
# in jos ca o tigla de acoperis, ASEZAT pe domul umarului (contact in repaus).
# Cote in ANSAMBLU; piesa Torso are originea la z 0.20. Gabarit: |x| <= 0.46,
# z <= 0.74, y in +-0.19. Bratul lasat de tot isi ascunde domul umarului in
# burta placii (acceptat de coordonator); prin varful ei nu iese.
PLATE_CENTER = (0.335, -0.078, 0.605)
PLATE_RADII = (0.130, 0.110, 0.056)   # lat (x), adanc (y), gros (z)
PLATE_TILT = 25.0                     # grade, marginea exterioara in jos
PLATE_PLAN_N = 2.6                    # >2: plan de perna, nu de disc
PLATE_RIM_V = 0.50                    # sub atata din raza z: margine neagra


def _smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)


def patch(b, us, vs, pos, slot_fn):
    """Placa groasa inchisa pe o grila: pos(u, v, h) -> punct, h 0 = fata
    interioara, 1 = exterioara; slot_fn(u, v) -> slot pentru celula."""
    new_v, new_f = b.bm.verts.new, b.bm.faces.new
    out = [[new_v(pos(u, v, 1.0)) for v in vs] for u in us]
    inn = [[new_v(pos(u, v, 0.0)) for v in vs] for u in us]
    faces = []
    nu, nv = len(us), len(vs)
    for i in range(nu - 1):
        for j in range(nv - 1):
            s = slot_fn((us[i] + us[i + 1]) * 0.5, (vs[j] + vs[j + 1]) * 0.5)
            for g, rev in ((out, False), (inn, True)):
                q = (g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1])
                f = new_f(tuple(reversed(q)) if rev else q)
                f[b.slot] = s
                faces.append(f)
    for i in range(nu - 1):
        for j in (0, nv - 1):
            s = slot_fn((us[i] + us[i + 1]) * 0.5, vs[j])
            f = new_f((out[i][j], out[i + 1][j], inn[i + 1][j], inn[i][j]))
            f[b.slot] = s
            faces.append(f)
    for j in range(nv - 1):
        for i in (0, nu - 1):
            s = slot_fn(us[i], (vs[j] + vs[j + 1]) * 0.5)
            f = new_f((out[i][j], out[i][j + 1], inn[i][j + 1], inn[i][j]))
            f[b.slot] = s
            faces.append(f)
    return faces


def _skirt_ring(z):
    for k in range(len(SKIRT) - 1):
        z0, ax0, ay0 = SKIRT[k]
        z1, ax1, ay1 = SKIRT[k + 1]
        if z1 <= z <= z0:
            f = (z0 - z) / (z0 - z1)
            return ax0 + (ax1 - ax0) * f, ay0 + (ay1 - ay0) * f
    return SKIRT[-1][1], SKIRT[-1][2]


def helmet(b):
    """Calota, aparatoarea de ceafa si semiluna — in piesa Head."""
    st = [(z, hx, hy, 0.0, 0.0) for z, hx, hy in BOWL]
    soft_loft(b, st, HELMET, segments=BOWL_SEGMENTS, n=2.0, cap_start=0.0)

    z_top, z_bot = SKIRT[0][0], SKIRT[-1][0]
    us = [SKIRT_OPEN + (360.0 - 2 * SKIRT_OPEN) * i / SKIRT_COLS
          for i in range(SKIRT_COLS + 1)]
    vs = sorted(set([(z_top - z) / (z_top - z_bot) for z, _, _ in SKIRT] + [0.93]))

    def skirt_pos(u, v, h):
        z = z_top + (z_bot - z_top) * v
        rs, rb = _skirt_ring(z)
        th = abs(_wrap(u))
        k = _smooth((SKIRT_BLEND[0] - th) / (SKIRT_BLEND[0] - SKIRT_BLEND[1]))
        rr = rb + (rs - rb) * k
        # marginea de jos si cele din fata se subtiaza (buza rotunda)
        edge = min((1.0 - v) / 0.10, min(u - SKIRT_OPEN, 360.0 - SKIRT_OPEN - u) / 14.0)
        t = SKIRT_THICK * max(0.3, _smooth(edge))
        a = math.radians(u)
        r = rr - (1.0 - h) * t
        return Vector((r * math.sin(a), r * math.cos(a), z))

    patch(b, us, vs, skirt_pos, lambda u, v: HELMET)

    # captuseala aproape neagra pe ceafa, sub aparatoare: din spate nu se mai
    # vede pielea capului intre aparatoare si guler (in foaie e totul inchis)
    # (doar in spate, |az| > 105: marginea ei ramane ascunsa sub aparatoare)
    head_shell(b, 105.0, 255.0, -78.0, -12.0, HELMET, thickness=0.016,
               lift=0.001, feather=0.08, n_az=10, n_el=4)

    tau = math.radians(CREST_TILT)
    up = Vector((0.0, -math.sin(tau), math.cos(tau)))
    nrm = Vector((0.0, math.cos(tau), math.sin(tau)))
    base = Vector(CREST_BASE)
    pts, radii = [], []
    n = 15
    for k in range(n):
        phi = math.radians(-CREST_SWEEP + 2.0 * CREST_SWEEP * k / (n - 1))
        pts.append(base + Vector((CREST_HALF_W * math.sin(phi), 0.0, 0.0))
                   + up * (CREST_RISE * (1.0 - math.cos(phi))))
        w = math.cos(phi * 90.0 / CREST_SWEEP) ** 0.8
        radii.append(CREST_R_TIP + (CREST_R_MID - CREST_R_TIP) * w)
    soft_tube(b, pts, radii, CREST, segments=10, normals=[nrm] * n,
              flatten=CREST_FLAT, dome_rings=1)
    # piciorul semilunii, prins in calota
    ball(b, base + nrm * -0.006, (0.042, 0.026, 0.034), CREST, segments=10, rings=6)


def shoulder_plates(b):
    """Cate o tigla de umar pe fiecare parte, in piesa Torso (spatiul ei local:
    z - 0.20): fata de sus rosie, marginea si burta aproape negre."""
    cx, cy, cz = PLATE_CENTER
    rz = PLATE_RADII[2]
    rules = [Band(-1.0, PLATE_RIM_V * rz, TRIM)]
    for side in (-1.0, 1.0):
        rot = Matrix.Rotation(math.radians(PLATE_TILT * side), 4, "Y")
        ball(b, (cx * side, cy, cz - JOINTS["Torso"][2]), PLATE_RADII, ARMOR,
             segments=18, rings=7, rules=rules, n=PLATE_PLAN_N, matrix=rot)


SPEC = dict(
    id="samurai",
    skin=SKIN,
    hips=dict(slot=PANTS),
    torso=dict(slot=ARMOR, waist="covered"),
    head=dict(slot=SKIN, neck_slot=HELMET),
    face=dict(brows="angry", mouth="frown", eye_az=20.0, eye_el=0.0,
              eye_size=(4.6, 6.6), brow_gap=10.0, brow_len=(8.0, 28.0),
              brow_w=0.022, mouth_el=-30.0, mouth_shape=(-4.0, 9.0)),
    arm=dict(sleeve=SLEEVE, sleeve_len="long"),
    leg=dict(trousers=PANTS, shoe=SHOES),
    extra=dict(Head=helmet, Torso=shoulder_plates),
    waive={"Torso.w": "placile de umar (sode) pe Torso, |x| <= 0.46 (brief)",
           "Torso.z": "placile de umar (sode) pe Torso, z <= 0.74 (brief)"},
    preview=dict(front_side=-1),
)

build_driver_v2(SPEC, "vehicles/driver_v2_samurai.glb")
