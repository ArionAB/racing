r"""Sofer v2 — Spania: dansatorul de flamenco.

Foaia: docs/asset_briefs/img/drivers/concept_spain_flamenco.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_flamenco.py
    python tools/blender/compare_driver_concept.py flamenco concept_spain_flamenco.png

Palarie cordobeza aproape neagra: calota JOASA, cilindrica, cu crestetul perfect
plat, si bor lat, plat si teapan; par maro inchis la ceafa si pe laterale, cu
perciuni lungi; geaca scurta aproape neagra, cu maneci lungi, deschisa in fata
peste camasa alba; brau lat rosu in talie; pantaloni si cizme aproape negre.
Fata mandra si incruntata (sprancene furioase, gura in jos); pielea a doua.

Talia: conventia costumului cu curea (talia SUS a bibliotecii). Braul rosu e
cureaua lata a trunchiului (`belt`, sub linia taliei), geaca e regiunea de
deasupra ei (slotul trunchiului), iar sub brau raman pantalonii negri — deci
trunchiul se citeste geaca / brau / pantaloni, ca in foaie.

Local (nu exista in biblioteca): `flat_brim` — borul bibliotecii are buza
rotunda (rulou din 3 inele la 45°, netezita); aici borul e un disc plat cu
perete VERTICAL, ca muchiile de sus si de jos sa ramana vii (90° > pragul de
netezire). Calota e un soft_loft cu capac plat (muchie vie la 90°).
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = ROCK_LIGHT
HAT = VOLCANIC_BLACK
HAIR = LOG_DARK
JACKET = VOLCANIC_BLACK
SHIRT = FOAM_WHITE
SASH = CAR_RED
TROUSERS = VOLCANIC_BLACK
BOOTS = VOLCANIC_BLACK

# --- palaria (spatiul LOCAL al piesei Head; ansamblu = local + 0.64) ----------
# Gabaritul: sub 0.61 local (1.25) borul <= 0.37 spate / 0.48 lateral / 0.54
# fata (sectoare: fata |az| < 45, spate |az| > 135); peste, calota <= 0.27 /
# 0.31 / 0.20. Borul plat NU are buza rotunda, deci razele de mai jos sunt chiar
# marginea lui.
BRIM_Z = 0.400            # mijlocul borului (1.04 in ansamblu), deasupra sprancenelor
BRIM_THICK = 0.052        # bor teapan si gros, ca in foaie
BRIM_HALF_WIDTH = 0.460   # lateral (<= 0.48)
BRIM_FRONT = 0.500        # fata; diagonala de 45° cade in sectorul lateral: 0.475
BRIM_BACK = 0.360         # spate (<= 0.37); un disc rotund ar fi 0.46: taiat 10 cm
BRIM_BACK_TAPER = 0.45    # ingusteaza diagonalele din spate (sectorul de 0.37)
BRIM_SEGMENTS = 48
# Calota: cilindru JOS si LAT cu crestet plat, (z local, semiaxa x, semiaxa y,
# centru y). Toata sta SUB 0.61 local (1.25): acolo gabaritul e al borului, deci
# calota poate fi lata cat capul, ca in foaie (peste 1.25 fata ar fi fost
# limitata la 0.20 si calota iesea ingusta si inalta, ca un joben).
CROWN = [(0.37, 0.286, 0.270, 0.000),
         (0.585, 0.279, 0.263, 0.000)]    # crestetul la 1.225 in ansamblu
CROWN_SEGMENTS = 32

# --- parul (grade pe cap: az 0 = fata, el 0 = ecuatorul) ----------------------
# O singura coaja de la tampla dreapta, prin ceafa, la tampla stanga: marginea
# de sus e ascunsa sub bor, marginea de jos coboara pe perciuni pana la falca,
# urca putin peste locul urechii si ramane aproape dreapta la ceafa (foaia,
# vederile lateral si spate: din spate perciunii coboara mai jos decat ceafa). Profilul de jos: (|az|, el) cu interpolare liniara.
HAIR_AZ_FRONT = 50.0      # marginea din fata (tampla / perciunele)
HAIR_TOP = 34.0           # el sus: sub bor (bordul de jos e la el ~27-30)
HAIR_BOTTOM = [(50.0, -58.0), (67.0, -58.0), (82.0, -40.0), (120.0, -44.0),
               (180.0, -48.0)]
HAIR_COLS = [50.0, 55.0, 61.0, 67.0, 73.0, 80.0, 90.0, 100.0, 110.0, 125.0,
             140.0, 155.0, 168.0]          # + oglinda prin 180
HAIR_ROWS = 6
HAIR_THICK = 0.040        # cat iese parul peste cap (volum, ca in foaie)
HAIR_EDGE = 0.35          # grosimea la margine / grosime: buza vizibila, nu carton
HAIR_FEATHER_AZ = 9.0     # grade pe care se subtiaza spre marginea din fata
HAIR_FEATHER_EL = 0.22    # fractie din inaltime pe care se subtiaza sus/jos


def _brim_xy(theta, t=1.0):
    """Conturul borului (spatiul Head), theta 0 = fata; t = fractie din raza."""
    a = math.radians(theta)
    sa, ca = math.sin(a), math.cos(a)
    ry = BRIM_FRONT if ca >= 0 else BRIM_BACK
    sx = 1.0 - BRIM_BACK_TAPER * max(-ca, 0.0) ** 2
    return BRIM_HALF_WIDTH * sx * sa * t, ry * ca * t


def flat_brim(b, slot):
    """Disc plat cu perete vertical: fata de sus, fata de jos (cate un evantai
    + un inel interior, pentru AO langa calota) si peretele buzei. Muchiile
    peretelui sunt la 90°: raman vii."""
    th = [360.0 * i / BRIM_SEGMENTS for i in range(BRIM_SEGMENTS)]
    z_top, z_bot = BRIM_Z + BRIM_THICK * 0.5, BRIM_Z - BRIM_THICK * 0.5
    new_v, new_f = b.bm.verts.new, b.bm.faces.new
    faces = set()
    rings = {}
    for key, z in (("top", z_top), ("bot", z_bot)):
        c = new_v((0.0, 0.0, z))
        inner = [new_v((*_brim_xy(t, 0.55), z)) for t in th]
        outer = [new_v((*_brim_xy(t, 1.0), z)) for t in th]
        rings[key] = outer
        m = len(th)
        for i in range(m):
            j = (i + 1) % m
            tri = (c, inner[j], inner[i])
            quad = (inner[i], inner[j], outer[j], outer[i])
            if key == "bot":           # theta creste in sens orar privit de sus:
                tri, quad = tuple(reversed(tri)), tuple(reversed(quad))  # jos = invers
            faces.add(new_f(tri))
            faces.add(new_f(quad))
    top, bot = rings["top"], rings["bot"]
    m = len(th)
    for i in range(m):
        j = (i + 1) % m
        faces.add(new_f((top[i], top[j], bot[j], bot[i])))   # normala in afara
    for f in faces:
        f[b.slot] = slot
    return faces


def _hair_bottom(az):
    a = abs(_wrap(az))
    pts = HAIR_BOTTOM
    for (a0, e0), (a1, e1) in zip(pts, pts[1:]):
        if a <= a1:
            f = max(0.0, (a - a0) / (a1 - a0))
            return e0 + (e1 - e0) * f
    return pts[-1][1]


def hair_shell(b, slot):
    """Coaja de par cu marginea de jos variabila pe azimut (head_shell are
    margini drepte in (az, el): perciunii + ceafa ar fi cerut doua coji, iar
    unde se suprapuneau iesea o treapta). Fata exterioara, fata interioara
    (ascunsa in cap) si buze pe toate patru laturile."""
    cols = HAIR_COLS + [180.0] + [360.0 - a for a in reversed(HAIR_COLS)]
    a_lo, a_hi = cols[0], cols[-1]
    new_v, new_f = b.bm.verts.new, b.bm.faces.new

    def smooth(x):
        x = max(0.0, min(1.0, x))
        return x * x * (3.0 - 2.0 * x)

    outer, inner = [], []
    for j in range(HAIR_ROWS + 1):
        v = j / float(HAIR_ROWS)
        ro, ri = [], []
        for az in cols:
            el = HAIR_TOP + (_hair_bottom(az) - HAIR_TOP) * v
            e = min(smooth(min(az - a_lo, a_hi - az) / HAIR_FEATHER_AZ),
                    smooth(min(v, 1.0 - v) / HAIR_FEATHER_EL))
            th = HAIR_THICK * (HAIR_EDGE + (1.0 - HAIR_EDGE) * e)
            d = head_dir(az, el)
            ro.append(new_v(head_surface(d, -0.004 + th)[0]))
            ri.append(new_v(head_surface(d, -0.004)[0]))
        outer.append(ro)
        inner.append(ri)
    faces = set()
    n = len(cols)
    for j in range(HAIR_ROWS):
        for i in range(n - 1):
            faces.add(new_f((outer[j][i], outer[j][i + 1], outer[j + 1][i + 1], outer[j + 1][i])))
            faces.add(new_f((inner[j + 1][i], inner[j + 1][i + 1], inner[j][i + 1], inner[j][i])))
    for i in range(n - 1):                      # buza de sus si de jos
        faces.add(new_f((inner[0][i], inner[0][i + 1], outer[0][i + 1], outer[0][i])))
        k = HAIR_ROWS
        faces.add(new_f((outer[k][i], outer[k][i + 1], inner[k][i + 1], inner[k][i])))
    for j in range(HAIR_ROWS):                  # buzele din fata (perciunii)
        faces.add(new_f((outer[j][0], outer[j + 1][0], inner[j + 1][0], inner[j][0])))
        faces.add(new_f((inner[j][n - 1], inner[j + 1][n - 1], outer[j + 1][n - 1],
                         outer[j][n - 1])))
    for f in faces:
        f[b.slot] = slot
    return faces


def hat_and_hair(b):
    """Geometrie ADAUGATA in piesa Head: calota, bor, par, perciuni."""
    st = [(z, hx, hy, 0.0, cy) for z, hx, hy, cy in CROWN]
    soft_loft(b, st, HAT, segments=CROWN_SEGMENTS, n=2.0, cap_start=0.0, cap_end=0.0)
    flat_brim(b, HAT)
    hair_shell(b, HAIR)


SPEC = dict(
    id="flamenco",
    skin=SKIN,
    hips=dict(slot=TROUSERS),
    # talie SUS (costum cu brau): pantalonii urca pe trunchi pana la 0.16
    # local (0.36 in ansamblu, cu 4 cm peste talia obisnuita: braul e lat);
    # braul rosu e cureaua lata de sub talie (0.22..0.36), umflata 8 mm (la
    # 0.36 trunchiul e deja aproape de 0.54 / ±0.19). Geaca (slotul
    # trunchiului) incepe deasupra braului si e deschisa in fata in V peste
    # camasa alba. Din camera de cursa braul se vede doar pe flancuri: spatarul
    # (fata lui la y -0.20, sus la 0.46) acopera spatele trunchiului sub ~0.44,
    # iar mai sus e geaca. Ridicat la 0.38 n-a castigat nimic in camera de cursa.
    torso=dict(slot=JACKET, waist=0.16, belt=SASH, belt_h=0.14, belt_bulge=0.008,
               rules=[VPanel(30.0, 11.0, 0.16, 0.44, SHIRT)],
               collar=JACKET, collar_kw=dict(tube=0.028, z=0.395, segments=20,
                                             tube_segments=6)),
    head=dict(slot=SKIN),
    face=dict(brows="angry", mouth="frown", eye_az=21.0, eye_el=2.0,
              eye_size=(4.6, 6.4), brow_gap=9.0, brow_len=(9.0, 28.0),
              brow_w=0.026, mouth_el=-36.0, mouth_shape=(-4.0, 9.0),
              mouth_w=0.018),
    arm=dict(sleeve=JACKET, sleeve_len="long"),
    leg=dict(trousers=TROUSERS, shoe=BOOTS),
    extra=dict(Head=hat_and_hair),
    preview=dict(front_side=+1),
    hat_budget=True,
)

build_driver_v2(SPEC, "vehicles/driver_v2_flamenco.glb")
