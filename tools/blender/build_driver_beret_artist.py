r"""Sofer v2 — Franta: artistul cu bereta.

Foaia: docs/asset_briefs/img/drivers/concept_france_beret.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_beret_artist.py
    python tools/blender/compare_driver_concept.py beret_artist concept_france_beret.png

Bereta mare si moale, aproape neagra, mai lata decat capul, inclinata spre
STANGA soferului (-X) si putin spre spate, cu un codit mic sus. Partea: asa o
arata vederea mare 3/4 din spate (bereta atarna spre stanga imaginii = stanga
lui) si vederea 3/4 din fata (atarna spre dreapta imaginii = tot stanga lui);
vederea din spate a foii o pune pe dreapta, iar doua vederi bat una (ca la
bavarez). Mustata subtire, maro inchis, rasucita in sus; fular rosu scurt
innodat la gat, cu doua capete pe piept; camasa in dungi late orizontale
albastru / alb pe trunchi si pe maneci; pantaloni aproape negri; pantofi albi.
Fata: neimpresionat — spranceana STANGA ridicata si arcuita, cea dreapta
joasa si usor incruntata, gura mica in jos.

Local (nu exista in biblioteca):
  - `beret`: un soft_loft unitar deformat (`warp`) de un contur polar R(az)
    tinut sub gabaritul capului pe fiecare sector, plus o cadere pe verticala
    z += TILT*x - DROOP*x^2 care coboara partea stanga (inclinarea) fara sa
    schimbe raza orizontala si fara sa ridice dreapta peste 1.25;
  - sprancenele asimetrice (BROW_L / BROW_R): BROW_MOODS sunt simetrice.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = SAND_LIGHT
BERET = VOLCANIC_BLACK
BLUE = CAR_BLUE
WHITE = FOAM_WHITE
SCARF = CAR_RED
TROUSERS = VOLCANIC_BLACK
SHOES = FOAM_WHITE
MUSTACHE_SLOT = LOG_DARK

# --- bereta (spatiul LOCAL al piesei Head; ansamblu = local + 0.64) ----------
# Gabarit: sub 0.61 local raza orizontala <= 0.37 spate (|az| > 135) / 0.48
# lateral / 0.54 fata; peste 0.61 <= 0.27 / 0.31 / 0.20.
# Conturul polar R(az) (az in grade, + = dreapta soferului): plin spre stanga
# (partea spre care se inclina), mai strans in dreapta, in spate sub 0.37.
BERET_OUTLINE = [(0.0, 0.435), (45.0, 0.415), (90.0, 0.385), (118.0, 0.372),
                 (136.0, 0.362), (180.0, 0.352), (-136.0, 0.362), (-125.0, 0.405),
                 (-110.0, 0.448),
                 (-90.0, 0.468), (-45.0, 0.462)]
# Profilul (v = inaltime peste planul de baza, s = fractie din R): perna
# turtita — dedesubt aproape plat, buza groasa rotunda, dom jos deasupra.
BERET_PROFILE = [(0.000, 0.52), (0.018, 0.78), (0.036, 0.91), (0.055, 0.975),
                 (0.075, 1.00), (0.095, 0.99), (0.120, 0.955), (0.160, 0.88),
                 (0.205, 0.75), (0.238, 0.52), (0.263, 0.30), (0.277, 0.12),
                 (0.281, 0.0)]
BERET_Z0 = 0.345          # planul de baza la x = 0 (0.985 in ansamblu)
BERET_TILT = 0.12         # inclinarea: z += TILT * x - DROOP * x^2 (stanga, -X,
BERET_DROOP = 0.55        # coboara ~0.18 la buza) si - DROOP_R * x^2 in dreapta,
BERET_DROOP_R = 0.35      # care ramane la nivel: un plan inclinat ar ridica
                          # dreapta-fata a domului peste 1.25 (gabaritul din fata)
BERET_BACK_TILT = 0.07    # si spatele coboara (z += k * y), ca in lateralul foii
BERET_SEGMENTS = 40
# Coditul: o bila turtita pe un ciot scurt, aproape de crestetul beretei.
STALK_XY = (0.010, -0.020)
STALK_R = (0.042, 0.042, 0.030)
STALK_UP = 0.030

# --- fata ----------------------------------------------------------------------
EYE_AZ, EYE_EL = 20.0, 3.0
BROW_GAP = 11.0
BROW_LEN = (9.0, 27.0)
BROW_W = 0.021
# (capatul interior, cel exterior, arcuirea) in grade de elevatie
BROW_L = (5.5, 4.5, 4.5)     # stanga soferului (-az): ridicata, arcuita
BROW_R = (-2.5, 1.0, 0.8)    # dreapta (+az): joasa, interiorul coborat
MUSTACHE = dict(style="handlebar", el=-16.0, half=36.0, thick=0.017, segments=8)


def _cos_interp(pts, az):
    """Interpolare cosinus periodica pe (az, valoare), az in grade."""
    pts = sorted(pts)
    ext = [(a - 360.0, r) for a, r in pts] + pts + [(a + 360.0, r) for a, r in pts]
    for (a0, r0), (a1, r1) in zip(ext, ext[1:]):
        if a0 <= az <= a1:
            t = (az - a0) / (a1 - a0)
            t = 0.5 - 0.5 * math.cos(math.pi * t)
            return r0 + (r1 - r0) * t
    return pts[0][1]


def _droop(x):
    return BERET_TILT * x - (BERET_DROOP if x < 0.0 else BERET_DROOP_R) * x * x


def beret_r(az):
    return _cos_interp(BERET_OUTLINE, _wrap(az))


def beret(b):
    """Geometrie ADAUGATA in piesa Head: bereta + codit + mustata + sprancene."""
    st = [(v, s, s) for v, s in BERET_PROFILE]

    def warp(p, theta, v):
        az = math.degrees(math.atan2(p.x, p.y)) if (abs(p.x) + abs(p.y)) > 1e-9 else 0.0
        r = beret_r(az)
        x, y = p.x * r, p.y * r
        return Vector((x, y, BERET_Z0 + v + _droop(x) + BERET_BACK_TILT * y))

    soft_loft(b, st, BERET, segments=BERET_SEGMENTS, n=2.0, cap_start=0.0, warp=warp)
    sx, sy = STALK_XY
    top = BERET_Z0 + BERET_PROFILE[-1][0] + _droop(sx) + BERET_BACK_TILT * sy
    capsule(b, (sx, sy, top - 0.02), (sx, sy, top + STALK_UP), 0.020, 0.020, BERET,
            segments=8, dome_rings=1)
    ball(b, (sx, sy, top + STALK_UP), STALK_R, BERET, segments=12, rings=6)
    mustache(b, MUSTACHE_SLOT, **MUSTACHE)
    brows(b)


def brows(b):
    for side, (inner, outer, arch) in ((-1.0, BROW_L), (1.0, BROW_R)):
        a0, a1 = BROW_LEN
        line = []
        for k in range(4):
            t = k / 3.0
            el = EYE_EL + BROW_GAP + inner + (outer - inner) * t + arch * math.sin(math.pi * t)
            line.append((side * (a0 + (a1 - a0) * t), el))
        head_strip(b, line, BROW_W, VOLCANIC_BLACK, lift=FEATURE_LIFT)


# --- fularul (spatiul LOCAL al piesei Torso: z 0 = baza, 0.20 in ansamblu) ----
KNOT = ((0.0, 0.176, 0.352), (0.046, 0.034, 0.040))
TAILS = [((0.012, 0.183, 0.338), (0.075, 0.194, 0.250), 0.030, 0.022),
         ((-0.012, 0.183, 0.338), (-0.064, 0.192, 0.246), 0.030, 0.022)]


def neckerchief(b):
    c, r = KNOT
    ball(b, c, r, SCARF, segments=12, rings=7)
    for p0, p1, r0, r1 in TAILS:
        soft_tube(b, [p0, p1], [r0, r1], SCARF, segments=8, flatten=0.55, dome_rings=1)


SPEC = dict(
    id="beret_artist",
    skin=SKIN,
    hips=dict(slot=TROUSERS),
    # camasa in dungi acopera tot trunchiul; 4 dungi late, albastru pe umeri
    torso=dict(slot=BLUE, waist="covered",
               rules=[Stripes(WHITE, BLUE, -0.04, 0.40, 4)],
               collar=SCARF, collar_kw=dict(tube=0.050, z=0.39)),
    head=dict(slot=SKIN),
    face=dict(brows="neutral", mouth="frown", eye_az=EYE_AZ, eye_el=EYE_EL,
              eye_size=(5.0, 7.6), show_brows=False,
              mouth_el=-36.0, mouth_shape=(-3.0, 7.5), mouth_w=0.016),
    arm=dict(sleeve=WHITE, sleeve_len="long",
             bands=[Stripes(WHITE, BLUE, 0.0, ARM_S_WRIST, 3)]),
    leg=dict(trousers=TROUSERS, length="long", shoe=SHOES),
    extra=dict(Head=beret, Torso=neckerchief),
    waive={"Torso.y": "nodul si capetele fularului, in fata pieptului (ca bandana cowboy-ului)"},
    preview=dict(front_side=-1),
)

build_driver_v2(SPEC, "vehicles/driver_v2_beret_artist.glb")
