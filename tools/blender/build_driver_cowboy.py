r"""Sofer v2 — SUA: cowboy-ul.

EXEMPLU LUCRAT nr. 2 (personaj cu palarie LATA): palarie din soft_loft (calota)
+ brim (bor) cu marimile in constante si verificate de gabaritul capului;
mustata; trunchi ACOPERIT (vesta pana jos, waist="covered") cu deschidere in V
(VPanel); nod de bandana adaugat in piesa Torso; o abatere iertata (waive).
Exemplul nr. 1, fara palarie, cu talie sus si curea: build_driver_luchador.py.

Foaia: docs/asset_briefs/img/drivers/concept_usa_cowboy.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_cowboy.py
    python tools/blender/compare_driver_concept.py cowboy concept_usa_cowboy.png

Palarie maro inchis inalta, cu borul lat ridicat pe laterale; mustata alba;
bandana rosie la gat; camasa albastra, vesta maro inchis deschisa in fata;
blugi gri-albastri; cizme maro inchis.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = SAND_LIGHT
HAT = LOG_DARK
SHIRT = CAR_BLUE
VEST = LOG_DARK
JEANS = PAINTED
BOOTS = LOG_DARK
BANDANA = CAR_RED
WHITE = FOAM_WHITE

# --- marimile palariei --------------------------------------------------------
# Spatiul LOCAL al piesei Head: origine la gat (0.64 in ansamblu), centrul
# capului la z 0.26, crestetul la 0.53. Ansamblu = local + 0.64.
# Gabaritul (HEAD_ENV_*, masurat pe cele 10 masini, raza ORIZONTALA din axa
# capului, pe sectoare de azimut): sub 1.25 in ansamblu (0.61 local) borul
# <= 0.37 spate / 0.48 lateral / 0.54 fata; peste, calota <= 0.27 / 0.31 / 0.20.
# Buza borului adauga BRIM_EDGE/2 la fiecare raza.
BRIM_Z = 0.36             # cota borului (1.00 in ansamblu)
BRIM_HALF_WIDTH = 0.42    # lateral; + buza 0.04 = 0.46 (<= 0.48)
BRIM_FRONT = 0.45         # fata; + buza = 0.49. Limita reala e diagonala de 45°,
                          # care cade in sectorul LATERAL (0.48), nu in cel din fata
BRIM_BACK = 0.325         # spate; + buza = 0.365 (<= 0.37)
BRIM_THICK = 0.048        # grosimea borului langa calota
BRIM_EDGE = 0.080         # grosimea la buza (ruloul moale)
BRIM_CURL = 0.175         # cat urca marginile laterale (varful buzei ramane < 1.25)
BRIM_DROOP = -0.035       # cat coboara fata borului (negativ = urca: se vad sprancenele)
BRIM_LIFT_BACK = 0.02     # cat urca spatele
BRIM_CURL_POWER = 3.2     # >2: borul ramane plat langa calota si urca la margine
BRIM_CURL_SHARP = 4.0     # doar lateralele se rasucesc; spatele si fata raman plate
BRIM_BACK_TAPER = 0.40    # ingusteaza diagonalele din spate (sectorul de 0.37)
BRIM_SEGMENTS = 30
CROWN_DENT = 0.030        # o singura adancitura blanda in crestet
# Calota: (z local, semiaxa x, semiaxa y, centru y). Jos acopera capul mare;
# peste z 0.61 (1.25 in ansamblu) se ingusteaza si se trage inapoi, ca fata ei
# sa stea in 0.20 de axa. Varful la 0.783 local (1.42 in ansamblu).
CROWN = [(0.34, 0.262, 0.250, -0.005), (0.43, 0.255, 0.243, -0.012),
         (0.52, 0.238, 0.228, -0.024), (0.61, 0.214, 0.206, -0.034),
         (0.67, 0.196, 0.190, -0.040), (0.715, 0.180, 0.174, -0.042),
         (0.748, 0.158, 0.152, -0.042), (0.770, 0.126, 0.120, -0.042),
         (0.783, 0.085, 0.080, -0.042)]
MUSTACHE = dict(style="handlebar", el=-15.0, half=44.0, thick=0.058, segments=10)


def hat(b):
    """Geometrie ADAUGATA in piesa Head: calota, bor, mustata."""
    st = [(z, hx, hy, 0.0, cy) for z, hx, hy, cy in CROWN]
    # cap_end negativ = evantaiul de sus coboara: adancitura din crestet
    soft_loft(b, st, HAT, segments=32, n=2.0, cap_start=0.0, cap_end=-CROWN_DENT)
    brim(b, BRIM_Z, BRIM_HALF_WIDTH, BRIM_FRONT, BRIM_BACK, HAT,
         thickness=BRIM_THICK, edge_thick=BRIM_EDGE, curl_side=BRIM_CURL,
         droop_front=BRIM_DROOP, lift_back=BRIM_LIFT_BACK, power=BRIM_CURL_POWER,
         segments=BRIM_SEGMENTS, rings=5, edge_bias=1.6, curl_exp=BRIM_CURL_SHARP,
         cy=0.0, taper_back=BRIM_BACK_TAPER)
    mustache(b, WHITE, **MUSTACHE)


def bandana_knot(b):
    """Geometrie ADAUGATA in piesa Torso (spatiul ei local: z 0 = baza
    trunchiului, 0.20 in ansamblu; gulerul e la z ~0.39): nodul si triunghiul
    bandanei, sub barbie, pe piept."""
    ball(b, (0.0, 0.178, 0.360), (0.056, 0.034, 0.042), BANDANA, segments=12, rings=7)
    faces = b.prism([(-0.105, 0.0), (0.105, 0.0), (0.0, -0.165)], 0.022, BANDANA,
                    center=(0.0, 0.0, 0.0))
    verts = set()
    for f in faces:
        verts.update(f.verts)
    # prisma se construieste in origine; o mutam pe piept, culcata ca pieptul
    m = Matrix.Translation(Vector((0.0, 0.180, 0.368))) @ Matrix.Rotation(
        math.radians(-6.0), 4, "X")
    bmesh.ops.transform(b.bm, matrix=m, verts=list(verts))


SPEC = dict(
    id="cowboy",
    skin=SKIN,
    hips=dict(slot=JEANS),                # blugii incep pe solduri ...
    # ... pentru ca vesta acopera TOT trunchiul (waist="covered"); camasa se vede
    # printr-o deschidere in V: 5° jos, 40° sus, de la baza pana sub guler
    torso=dict(slot=VEST, waist="covered",
               rules=[VPanel(40.0, 5.0, 0.0, 0.40, SHIRT)],
               collar=BANDANA, collar_kw=dict(tube=0.048, z=0.39)),
    head=dict(slot=SKIN),
    face=dict(brows="raised", mouth="smile", eye_az=20.0, eye_el=5.0,
              eye_size=(5.0, 7.6), brow_gap=9.5, brow_len=(10.0, 27.0),
              mouth_el=-33.0, mouth_shape=(3.0, 9.0)),
    arm=dict(sleeve=SHIRT, sleeve_len="long"),
    leg=dict(trousers=JEANS, shoe=BOOTS, boot_top=-0.22),
    extra=dict(Head=hat, Torso=bandana_knot),
    # o singura cota iertata, cu motiv: nodul bandanei iese ~2 cm in fata
    # pieptului (y > 0.19). Acceptat de coordonator; apare in linia CONTRACT.
    waive={"Torso.y": "nodul si triunghiul bandanei, in fata pieptului"},
    preview=dict(front_side=+1),
)

build_driver_v2(SPEC, "vehicles/driver_v2_cowboy.glb")
