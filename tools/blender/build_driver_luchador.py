r"""Sofer v2 — Mexic: luptatorul cu masca (luchador).

EXEMPLU LUCRAT nr. 1 (personaj FARA palarie): corpul comun, talie sus cu curea,
masca facuta din forme in relief pe cap (head_decal) si o creasta (soft_tube
culcat pe cap cu `normals`). Exemplul nr. 2, cu palarie lata si vesta, e
build_driver_cowboy.py.

Foaia: docs/asset_briefs/img/drivers/concept_mexico_luchador.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_luchador.py
    python tools/blender/compare_driver_concept.py luchador concept_mexico_luchador.png

Masca verde intreaga, cu deschideri albe la ochi si gura, creasta rosie peste
crestet din fata pana la ceafa; bust si brate goale, guler rosu, brataare
albe, colanti verzi, centura lata rosie, cizme albe.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori (doar sloturi din paleta; vezi tabelul din brief) ----------------
SKIN = ROCK_LIGHT          # pielea
MASK = TROPICAL_GREEN      # masca si colantii
TRIM = FOAM_WHITE          # marginile mastii, brataarele, cizmele
ACCENT = CAR_RED           # creasta, gulerul, cureaua

# --- marimile mastii (GRADE pe cap: az 0 = fata, + spre dreapta soferului;
# el 0 = ecuatorul capului, + in sus) -----------------------------------------
EYE_HOLE = dict(az=25.0, el=6.0, half_az=23.0, half_el=17.0, rot=24.0)
MOUTH_HOLE = dict(el=-38.0, half_az=34.0, half_el=20.0)
HOLE_RIM = 9.0             # latimea marginii albe in jurul deschiderilor (grade)
MASK_PTS = 14              # puncte pe conturul unei deschideri (4 tris / punct)
# Reliefurile se STIVUIESC prin `lift` (cat ies peste cap): marginea alba,
# pielea din deschidere deasupra ei, apoi ochii/gura (face(lift=...)) deasupra.
LIFT_RIM, LIFT_HOLE, LIFT_FACE = 0.011, 0.017, 0.027

# --- creasta: o banda lata culcata pe cap, in planul de simetrie -------------
CREST_HALF_W = 0.075       # jumatate din latime (m)
CREST_FLAT = 0.72          # grosimea sectiunii / latimea (banda, nu creasta inalta)
CREST_FROM, CREST_TO = 44.0, 196.0   # unghi in planul YZ: 90 = crestet, 180 = ceafa


def mask(b):
    """Geometrie ADAUGATA in piesa Head (spatiul ei local; vezi HEAD_CENTER)."""
    e = EYE_HOLE
    for side in (-1.0, 1.0):              # ochiul stang (-az) si drept (+az)
        rot = side * e["rot"]             # coltul exterior urca: privire „furioasa"
        # marginea alba (conturul intreg) ...
        head_decal(b, ellipse_outline(side * e["az"], e["el"], e["half_az"], e["half_el"],
                                      rot=rot, n=MASK_PTS), TRIM, lift=LIFT_RIM, bulge=0.002)
        # ... si deschiderea de piele, mai mica cu HOLE_RIM, deasupra ei
        head_decal(b, ellipse_outline(side * e["az"], e["el"], e["half_az"] - HOLE_RIM,
                                      e["half_el"] - HOLE_RIM, rot=rot, n=MASK_PTS),
                   SKIN, lift=LIFT_HOLE, bulge=0.002)
    m = MOUTH_HOLE
    head_decal(b, ellipse_outline(0.0, m["el"], m["half_az"], m["half_el"], n=MASK_PTS),
               TRIM, lift=LIFT_RIM, bulge=0.002)
    head_decal(b, ellipse_outline(0.0, m["el"], m["half_az"] - HOLE_RIM,
                                  m["half_el"] - HOLE_RIM, n=MASK_PTS),
               SKIN, lift=LIFT_HOLE, bulge=0.002)

    # Creasta: puncte pe suprafata capului (head_surface) + normalele lor, ca
    # sectiunea tubului sa stea culcata pe cap (vezi soft_tube, `normals`).
    pts, nrms, radii = [], [], []
    steps = 13
    for k in range(steps):
        t = k / float(steps - 1)
        phi = math.radians(CREST_FROM + (CREST_TO - CREST_FROM) * t)
        p, n = head_surface(Vector((0.0, math.cos(phi), math.sin(phi))), 0.016)
        pts.append(p)
        nrms.append(n)
        radii.append(CREST_HALF_W * (0.70 + 0.30 * math.sin(math.pi * min(1.0, t * 1.4))))
    soft_tube(b, pts, radii, ACCENT, segments=12, normals=nrms, flatten=CREST_FLAT,
              dome_rings=1)


SPEC = dict(
    id="luchador",
    skin=SKIN,
    # colantii: soldurile + (talie SUS, implicita) trunchiul pana la WAIST_Z
    hips=dict(slot=MASK),
    torso=dict(slot=SKIN, collar=ACCENT, belt=ACCENT, belt_h=0.08),
    head=dict(slot=MASK),                 # capul intreg e masca verde
    face=dict(brows="angry", mouth="grin", eye_az=25.0, eye_el=3.0,
              eye_size=(4.8, 6.6), brow_gap=9.0, brow_len=(12.0, 31.0),
              brow_w=0.024, mouth_el=-38.0, mouth_shape=(7.5, 20.0),
              mouth_w=0.020, lift=LIFT_FACE),
    arm=dict(sleeve_len="bare", cuff=TRIM, cuff_w=0.07),
    leg=dict(trousers=MASK, shoe=TRIM, boot_top=-0.13, boot_cuff=TRIM),
    extra=dict(Head=mask),
    preview=dict(front_side=-1),          # foaia arata fata dinspre stanga lui
)

build_driver_v2(SPEC, "vehicles/driver_v2_luchador.glb")
