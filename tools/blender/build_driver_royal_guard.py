r"""Sofer v2 — Regatul Unit: garda regala (royal guard).

Foaia: docs/asset_briefs/img/drivers/concept_uk_royal_guard.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_royal_guard.py
    python tools/blender/compare_driver_concept.py royal_guard concept_uk_royal_guard.png

Caciula inalta de blana, aproape neagra, care coboara pe frunte pana la
sprancene, cu o curea groasa sub barbie; epoleti albi rotunzi; tunica rosie
cu centura alba si trei nasturi inchisi; pantaloni aproape negri cu o dunga
rosie pe exteriorul fiecarui picior; ghete aproape negre. Fata fara expresie:
sprancene drepte, gura dreapta, piele deschisa.

Caciula si gabaritul: foaia arata un cilindru gras (~1.3 x latimea capului,
la fel de adanc). Peste z 1.25 gabaritul cere <= 0.20 in fata (sectorul din
fata e |az| < 45°, deci tot cadranul din fata sta intr-un cerc de 0.20),
0.31 lateral, 0.27 in spate. O elipsa centrata nu poate fi mai lata decat
0.20 fara sa iasa pe diagonala de 45°; de aceea sectiunea caciulii e definita
POLAR (raza pe azimut): arc de 0.195 in fata pana la 45°, apoi se umfla spre
0.30 pe lateral si 0.266 in spate. Din spate (camera de cursa) caciula are
0.60 latime; din fata, la fel; doar adancimea e taiata.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = SAND_LIGHT
FUR = VOLCANIC_BLACK      # caciula, cureaua de sub barbie
TUNIC = CAR_RED
WHITE = FOAM_WHITE        # epoleti, centura
DARK = VOLCANIC_BLACK     # pantaloni, ghete, nasturi
STRIPE = CAR_RED

# --- caciula de blana -----------------------------------------------------------
# Totul in ANSAMBLU (z fata de sezut); scriptul scade 0.64 pentru spatiul Head.
# Marginea de jos imbraca capul (raza capului la cota ei + HAT_RIM_GAP) si e
# inclinata: sus in fata (deasupra sprancenelor), jos pe laterale si in spate.
HAT_RIM_Z = dict(front=0.975, side=0.925, back=0.885)
HAT_RIM_FRONT_HALF = 32.0     # grade: pana aici marginea ramane la cota din fata
HAT_RIM_GAP = 0.022           # cat iese marginea peste cap
HAT_SEGMENTS = 32             # 11.25°: varfuri exact pe 45° si 135°
# Profilul: (z, F fata, S lateral, K spate) = raza orizontala din axa capului.
# Peste HAT_FLAT_Z fata e arc de cerc (raza F) pana la 45°, spatele pana la 135°.
HAT_FLAT_Z = 1.22
HAT_SHAPES = {
    # A: coloana — aproape aceeasi latime de jos pana la umarul crestetului
    "column": [
        (1.00, 0.262, 0.300, 0.292),
        (1.08, 0.240, 0.304, 0.298),
        (1.16, 0.215, 0.304, 0.296),
        (1.25, 0.196, 0.302, 0.266),
        (1.40, 0.195, 0.302, 0.266),
    ],
    # B: stup — plina si rotunda jos (sub 1.25 gabaritul e larg), ingusta sus.
    # Runda 2: se citea bine in camera de cursa, dar avea o „talie" la 1.25
    # (doua etaje, om de zapada). Inlocuita de C.
    "beehive": [
        (1.00, 0.268, 0.335, 0.320),
        (1.07, 0.252, 0.355, 0.342),
        (1.14, 0.230, 0.358, 0.342),
        (1.20, 0.208, 0.340, 0.315),
        (1.25, 0.196, 0.304, 0.268),
        (1.36, 0.195, 0.302, 0.266),
    ],
    # C: bulb — burta lui B mai mica si coborata lin spre 1.25, apoi crestetul
    # porneste aproape imediat: o singura forma rotunda, fara etaje. Fata (F) si
    # spatele (K) coboara spre limitele de la 1.25 incepand de la 1.06, nu de la
    # 1.18: treapta din lateral se intinde pe 20 cm in loc de 7.
    "bulb": [
        (1.00, 0.262, 0.326, 0.314),
        (1.06, 0.248, 0.338, 0.318),
        (1.12, 0.230, 0.340, 0.308),
        (1.18, 0.213, 0.328, 0.290),
        (1.25, 0.196, 0.305, 0.268),
        (1.31, 0.195, 0.302, 0.266),
    ],
}
# Crestetul: sfert de elipsa de la ultimul rand al profilului pana la HAT_TOP_Z
# (raza * cos(phi), cota z0 + (top - z0) * sin(phi)).
HAT_DOME_PHI = (15.0, 30.0, 44.0, 57.0, 68.0, 78.0, 86.0)
HAT_SHAPE = "bulb"          # A si B pastrate ca istoric al comparatiei (runda 1-2)
HAT_TOP_Z = 1.60              # polul crestetului
HAT_TOP_Y = -0.03             # polul putin in spate (centrul sectiunii e in spate)

# --- cureaua de sub barbie: U pe linia falcii, de sub caciula pana sub barbie
STRAP_LINE = [(70.0, 13.0), (69.0, -10.0), (63.0, -30.0), (52.0, -46.0),
              (35.0, -58.0), (16.0, -64.0), (0.0, -66.0)]
STRAP_W = 0.050

# --- fata: fara expresie --------------------------------------------------------
BROW_MOODS["level"] = (0.0, 0.0, 0.0)     # sprancene perfect drepte (local)

# --- tunica ---------------------------------------------------------------------
BELT = (0.05, 0.13)           # centura alba (z local pe Torso; 0.25..0.33 ansamblu)
BELT_BULGE = 0.008            # y maxim 0.189 <= 0.19
BUTTON_Z = (0.185, 0.250, 0.315)
BUTTON_R = (0.027, 0.011, 0.027)
BUTTON_OUT = 0.005            # cat iese nasturele peste piept (ramane in y 0.19)

# --- epoleti: pe TORSO, deasupra umarului, peste radacina bratului ------------
# Spatiul local al Torso (z 0 = 0.20 in ansamblu); centrul pentru umarul DREPT,
# x * side. Gabaritul lor: |x| <= 0.46, z <= 0.74 (ansamblu), |y| <= 0.19.
# Pozitia e aleasa cu sonda de miscare (bratul rotit -52°..+109° in jurul
# umarului, capul +-50°): pernele stau deasupra rotatiei bratului.
EPAULETTE_C = (0.285, 0.025, 0.450)   # 0.65 in ansamblu
EPAULETTE_R = (0.110, 0.095, 0.058)

# --- dunga rosie de pe pantaloni (theta 0 pe tubul piciorului = +X) ---------
STRIPE_HALF = 16.0            # grade: ~7 cm pe coapsa
BOOT_TOP = -0.22


def _smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)


def _head_r(az, z):
    """Raza orizontala a capului (din axa) pe azimut, la cota z (ansamblu)."""
    cz = JOINTS["Head"][2] + HEAD_CENTER.z
    t = (z - cz) / HEAD_RADII[2]
    if abs(t) >= 1.0:
        return 0.0
    f = math.sqrt(1.0 - t * t)
    ax, ay = HEAD_RADII[0] * f, HEAD_RADII[1] * f
    a = math.radians(az)
    return 1.0 / math.sqrt((math.sin(a) / ax) ** 2 + (math.cos(a) / ay) ** 2)


def _rim_z(az):
    a = abs(az)
    if a <= 90.0:
        t = _smooth((a - HAT_RIM_FRONT_HALF) / (90.0 - HAT_RIM_FRONT_HALF))
        return HAT_RIM_Z["front"] + (HAT_RIM_Z["side"] - HAT_RIM_Z["front"]) * t
    t = (a - 90.0) / 90.0
    return HAT_RIM_Z["side"] + (HAT_RIM_Z["back"] - HAT_RIM_Z["side"]) * t


def _hat_rows():
    prof = list(HAT_SHAPES[HAT_SHAPE])
    z0, F, S, K = prof[-1]
    for ph in HAT_DOME_PHI:
        a = math.radians(ph)
        c = math.cos(a)
        prof.append((z0 + (HAT_TOP_Z - z0) * math.sin(a), F * c, S * c, K * c))
    return prof


def _profile_at(z):
    prof = _hat_rows()
    if z <= prof[0][0]:
        return prof[0][1:]
    for a, c in zip(prof, prof[1:]):
        if a[0] <= z <= c[0]:
            f = (z - a[0]) / (c[0] - a[0])
            return tuple(x + (y - x) * f for x, y in zip(a[1:], c[1:]))
    return prof[-1][1:]


def _hat_r(az, z):
    F, S, K = _profile_at(z)
    a = abs(az)
    if z >= HAT_FLAT_Z:
        # fata: arc de raza F pana la 45° (sectorul de 0.20), spatele: K de la 135°
        if a <= 90.0:
            return F + (S - F) * _smooth((a - 45.0) / 45.0)
        return S + (K - S) * _smooth((a - 90.0) / 45.0)
    s2 = math.sin(math.radians(a)) ** 2
    return F + (S - F) * s2 if a <= 90.0 else K + (S - K) * s2


def fur_hat(b):
    hz = JOINTS["Head"][2]
    # v < 0.1: inelele marginii (cota lor vine din _rim_z); restul: cota z locala
    rims = [(0.00, -0.012, 0.0), (0.01, HAT_RIM_GAP, 0.0), (0.02, HAT_RIM_GAP + 0.012, 0.022)]
    rim_by_v = {v: (dr, dz) for v, dr, dz in rims}

    def warp(p, th, v):
        if v >= HAT_TOP_Z - hz - 1e-6:
            return p                      # polul crestetului
        if v < 0.1:
            dr, dz = rim_by_v[round(v, 3)]
            z = _rim_z(th) + dz
            r = _head_r(th, z) + dr
        else:
            z = v + hz
            r = max(_hat_r(th, z), _head_r(th, z) + 0.018)
        a = math.radians(th)
        return Vector((r * math.sin(a), r * math.cos(a), z - hz))

    st = [(v, 0.2, 0.2) for v, _, _ in rims]
    st += [(z - hz, 0.2, 0.2) for z, _, _, _ in _hat_rows()]
    st.append((HAT_TOP_Z - hz, 0.0, 0.0, 0.0, HAT_TOP_Y))
    soft_loft(b, st, FUR, segments=HAT_SEGMENTS, warp=warp, cap_start=None)


def chin_strap(b):
    line = [(-az, el) for az, el in STRAP_LINE] + [(az, el) for az, el in
                                                    reversed(STRAP_LINE[:-1])]
    # indesim punctele: segmentele drepte nu taie capul
    dense = []
    for (a0, e0), (a1, e1) in zip(line, line[1:]):
        for k in range(2):
            t = k / 2.0
            dense.append((a0 + (a1 - a0) * t, e0 + (e1 - e0) * t))
    dense.append(line[-1])
    head_strip(b, dense, STRAP_W, FUR, lift=0.014, crown=0.006, taper=1.0)


def head_extra(b):
    fur_hat(b)
    chin_strap(b)


def tunic_extra(b):
    """Nasturii (trei bile turtite pe piept) si epoletii (spatiul local al Torso)."""
    epaulettes(b)
    for z in BUTTON_Z:
        hb = _torso_front_y(z)
        ball(b, (0.0, hb + BUTTON_OUT - BUTTON_R[1], z), BUTTON_R, DARK,
             segments=10, rings=5)


def _torso_front_y(z):
    st = TORSO_STATIONS
    for a, c in zip(st, st[1:]):
        if a[0] <= z <= c[0]:
            f = (z - a[0]) / (c[0] - a[0])
            return a[2] + (c[2] - a[2]) * f
    return st[-1][2]


def epaulettes(b):
    cx, cy, cz = EPAULETTE_C
    for side in (-1.0, 1.0):
        ball(b, (cx * side, cy, cz), EPAULETTE_R, WHITE, segments=16, rings=8)


def _stripe(side):
    s1 = leg_s_at_z(BOOT_TOP)
    if side > 0:
        return [Panel(-STRIPE_HALF, STRIPE_HALF, 0.0, s1, STRIPE)]
    return [Panel(180.0 - STRIPE_HALF, -180.0 + STRIPE_HALF, 0.0, s1, STRIPE)]


def leg(b, side):
    body_leg(b, side, SKIN, DARK, shoe=DARK, boot_top=BOOT_TOP, bands=_stripe(side))


SPEC = dict(
    id="royal_guard",
    skin=SKIN,
    hips=dict(slot=DARK),
    torso=dict(slot=TUNIC, waist="covered",
               rules=[Band(BELT[0], BELT[1], WHITE, bulge=BELT_BULGE)],
               collar=TUNIC, collar_kw=dict(tube=0.046, z=0.39)),
    head=dict(slot=SKIN),
    face=dict(brows="level", mouth="flat", eye_az=20.0, eye_el=1.0,
              eye_size=(4.6, 6.6), brow_gap=10.5, brow_len=(9.0, 27.0),
              brow_w=0.019, mouth_el=-30.0, mouth_shape=(0.0, 7.0)),
    arm=dict(sleeve=TUNIC, sleeve_len="long"),
    build=dict(Leg=leg),
    extra=dict(Head=head_extra, Torso=tunic_extra),
    waive={"Torso.w": "epoletii albi deasupra umerilor (|x| <= 0.46, z <= 0.74)",
           "Torso.z": "epoletii albi deasupra umerilor (|x| <= 0.46, z <= 0.74)"},
    preview=dict(front_side=-1),
    hat_budget=True,
)

build_driver_v2(SPEC, "vehicles/driver_v2_royal_guard.glb")
