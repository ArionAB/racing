r"""Sofer v2 — Brazilia: fotbalistul (footballer).

Foaia: docs/asset_briefs/img/drivers/concept_brazil_footballer.png
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_driver_footballer.py
    python tools/blender/compare_driver_concept.py footballer concept_brazil_footballer.png

Par mare, rotund, maro inchis, din bucle moi (o gramada de bile suprapuse, de
marimi diferite), tinut pe spate de o bentita alba peste frunte si in jurul
capului; tricou galben cu guler verde si benzi verzi la capatul manecilor
scurte; sort albastru; jambiere albe lungi; ghete gri inchis. Fata: fericita —
sprancene ridicate, zambet larg. Pielea: al treilea ton (SAND_SHADOW).

Local (nu exista in biblioteca):
  - `headband`: bentita, un inel INCHIS pe cap, inclinat (sus pe frunte, jos pe
    ceafa: el = BAND_EL_MID + BAND_EL_AMP * cos(az)). head_strip e deschis.
  - `HairCap`: regula de culoare pe elipsoidul capului — tot ce e deasupra
    liniei bentitei e in culoarea parului, ca printre bucle sa nu se vada piele.
    De aceea piesa Head e construita prin `build` (aceeasi bila, acelasi gat ca
    body_head, doar cu regula in plus).
  - `_fit_lump`: fiecare bucla se trage spre cap (apoi se micsoreaza) pana cand
    TOATE varfurile ei intra in gabaritul capului (HEAD_ENV_*, cu ENV_MARGIN).
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())

# --- culori ------------------------------------------------------------------
SKIN = SAND_SHADOW
HAIR = LOG_DARK
HEADBAND = FOAM_WHITE
JERSEY = CAR_YELLOW
TRIM = TROPICAL_GREEN       # gulerul si benzile manecilor
SHORTS = CAR_BLUE
SOCKS = FOAM_WHITE
BOOTS = ASPHALT_EDGE
FEATURES = VOLCANIC_BLACK

# --- bentita (spatiul LOCAL al piesei Head) ------------------------------------
# Linia ei pe cap: el(az) = MID + AMP * cos(az): 33° pe frunte (deasupra
# sprancenelor), 9° deasupra urechii, -15° la ceafa (sub par; sub ea ramane
# o semiluna de piele, ca in vederile din spate ale foii).
BAND_EL_MID, BAND_EL_AMP = 9.0, 24.0
BAND_W = 0.072              # latimea (m, pe cap)
BAND_LIFT = 0.020           # cat iese peste cap
BAND_CROWN = 0.006          # bombarea pe mijloc
BAND_N = 28                 # pasi pe azimut

# --- par: bucle (az, el, raza, iesire) -------------------------------------------
# Centrul buclei = punctul capului la (az, el) ridicat pe normala cu `iesire`.
# O bucla e o CALOTA de sfera orientata pe normala capului: partea dinspre cap
# (care ar fi oricum ingropata in cap / in vecine) e taiata exact cat sa ramana
# sub piele (LUMP_SINK), cu un capac plat. Asa triunghiurile merg pe partea
# vazuta: 12 laturi si un inel la ~LUMP_STEP grade, deci conturul ramane rotund.
# _fit_lump trage bucla spre cap / o micsoreaza pana intra in gabarit.
LUMP_SEG = 12
LUMP_STEP = 26.0            # grade intre inele (de la taietura la pol)
LUMP_SINK = 0.012           # marginea taieturii sta atat sub suprafata capului
ENV_MARGIN = 0.006
HAIR_LUMPS = [
    # randul 1: linia parului, chiar deasupra bentitei (el ~ bentita + 16)
    (0.0, 50.0, 0.110, 0.040),
    (42.0, 43.0, 0.115, 0.050), (-42.0, 43.0, 0.115, 0.050),
    (80.0, 34.0, 0.125, 0.080), (-80.0, 34.0, 0.125, 0.080),
    (140.0, 12.0, 0.120, 0.050), (-140.0, 12.0, 0.120, 0.050),
    (180.0, 15.0, 0.115, 0.030),   # mai jos atinge spatarul muscle-ului (0.7 cm)
    # bucle late pe laterale, in spatele urechii: latimea din vederea din fata;
    # bentita intra sub ele (de la ~95° incolo), ca in foaie
    (108.0, 14.0, 0.120, 0.090), (-108.0, 14.0, 0.120, 0.090),
    # randul 2
    (22.0, 70.0, 0.115, 0.040), (-22.0, 70.0, 0.115, 0.040),
    (68.0, 54.0, 0.125, 0.060), (-68.0, 54.0, 0.125, 0.060),
    (110.0, 40.0, 0.130, 0.070), (-110.0, 40.0, 0.130, 0.070),
    (150.0, 30.0, 0.125, 0.050), (-150.0, 30.0, 0.125, 0.050),
    # varful
    (0.0, 88.0, 0.120, 0.050), (180.0, 58.0, 0.120, 0.040),
]

# --- fata ----------------------------------------------------------------------
FACE = dict(eye_slot=FEATURES, brows="raised", mouth="grin", eye_az=20.0, eye_el=3.0,
            eye_size=(5.4, 8.0), brow_gap=9.5, brow_len=(9.0, 27.0),
            mouth_el=-31.0, mouth_shape=(10.0, 21.0), mouth_w=0.026)

# --- tricou / maneci -----------------------------------------------------------
SLEEVE_S = 0.17             # lungimea manecii pe tubul bratului (m)
SLEEVE_BAND = 0.035         # banda verde de la capatul manecii


def band_el(az):
    return BAND_EL_MID + BAND_EL_AMP * math.cos(math.radians(az))


class HairCap:
    """Regula pe bila capului: deasupra liniei bentitei = par."""
    v_cuts = ()
    theta_cuts = ()

    def slot_for(self, theta, v):
        s = max(-1.0, min(1.0, v / HEAD_RADII[2]))
        return HAIR if math.degrees(math.asin(s)) > band_el(theta) else None

    def bulge_at(self, v):
        return 0.0


def head_base(b):
    """Ca body_head (aceeasi bila, acelasi gat) + regula parului + fata."""
    ball(b, HEAD_CENTER, HEAD_RADII, SKIN, segments=24, rings=13, rules=[HairCap()])
    lathe(b, [(0.085, -0.02), (0.088, 0.12)], SKIN, segments=12)
    face(b, **FACE)


def headband(b):
    """Inel inchis, inclinat, in relief pe cap (sectiune ca head_strip)."""
    half = math.degrees(BAND_W * 0.5 / 0.262)
    secs = []
    for i in range(BAND_N):
        az = -180.0 + 360.0 * i / BAND_N
        el = band_el(az)
        sec = [head_point(az, el - half, BAND_LIFT - 0.02)[0],
               head_point(az, el - half, BAND_LIFT)[0],
               head_point(az, el, BAND_LIFT + BAND_CROWN)[0],
               head_point(az, el + half, BAND_LIFT)[0],
               head_point(az, el + half, BAND_LIFT - 0.02)[0]]
        secs.append([b.bm.verts.new(q) for q in sec])
    for i in range(BAND_N):
        a, c = secs[i], secs[(i + 1) % BAND_N]
        for k in range(5):
            k2 = (k + 1) % 5
            f = b.bm.faces.new((a[k], a[k2], c[k2], c[k]))
            f[b.slot] = HEADBAND


def _env_over(p):
    """Cat iese punctul p (spatiul Head) din gabaritul capului (<= 0 = ok)."""
    z = p.z + JOINTS["Head"][2]
    r = math.hypot(p.x, p.y)
    az = math.degrees(math.atan2(p.x, p.y))
    sector = "front" if abs(az) < 45.0 else ("back" if abs(az) > 135.0 else "side")
    env = HEAD_ENV_HIGH if z > HEAD_ENV_SPLIT_Z else HEAD_ENV_LOW
    return r - (env[sector] - ENV_MARGIN)


def _lump_stations(r, out):
    """Inelele calotei (v pe normala, raza inelului), de la taietura la pol.
    Taietura e la elevatia (fata de centrul buclei) la care marginea coboara
    LUMP_SINK sub suprafata capului."""
    sn = max(-0.95, min(0.6, -(out + LUMP_SINK) / r))
    cut = math.degrees(math.asin(sn))
    n = max(3, int(math.ceil((90.0 - cut) / LUMP_STEP)))
    st = []
    for k in range(n):
        e = math.radians(cut + (90.0 - cut) * k / n)
        st.append((r * math.sin(e), r * math.cos(e), r * math.cos(e)))
    st.append((r, 0.0, 0.0))
    return st


def _lump_matrix(c, nrm):
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(nrm).to_matrix().to_4x4()
    return Matrix.Translation(c) @ rot


def _lump_points(m, st):
    out = []
    for v, ra, _rb in st:
        if ra <= 1e-6:
            out.append(m @ Vector((0.0, 0.0, v)))
            continue
        for i in range(LUMP_SEG):
            th = 2.0 * math.pi * i / LUMP_SEG
            out.append(m @ Vector((ra * math.sin(th), ra * math.cos(th), v)))
    return out


def _fit_lump(az, el, r, out):
    """Trage bucla spre cap, apoi o micsoreaza, pana intra in gabarit."""
    while True:
        c, nrm = head_point(az, el, out)
        st = _lump_stations(r, out)
        m = _lump_matrix(c, nrm)
        if max(_env_over(p) for p in _lump_points(m, st)) <= 0.0:
            return m, st, r, out
        if out > -0.35 * r:
            out -= 0.004
        else:
            r *= 0.96


def hair(b):
    for az, el, r, out in HAIR_LUMPS:
        m, st, r2, out2 = _fit_lump(az, el, r, out)
        if abs(r2 - r) > 1e-6 or abs(out2 - out) > 1e-6:
            print("  bucla az %+4.0f el %4.0f: raza %.3f->%.3f, iesire %.3f->%.3f"
                  % (az, el, r, r2, out, out2))
        soft_loft(b, st, HAIR, segments=LUMP_SEG, cap_start=0.0, cap_end=None, matrix=m)


def head_items(b):
    headband(b)
    hair(b)


SPEC = dict(
    id="footballer",
    skin=SKIN,
    hips=dict(slot=SHORTS),
    # tricoul acopera tot trunchiul; guler verde
    torso=dict(slot=JERSEY, waist="covered", collar=TRIM),
    face=FACE,
    arm=dict(sleeve=JERSEY, sleeve_len=SLEEVE_S,
             bands=[Band(SLEEVE_S - SLEEVE_BAND, SLEEVE_S, TRIM)]),
    # sort + genunchi goi + jambiere lungi (reteta din docstring)
    leg=dict(trousers=SHORTS, length="shorts", sock=SOCKS, sock_top=-0.06, shoe=BOOTS),
    build=dict(Head=head_base),
    extra=dict(Head=head_items),
    hat_budget=True,
    preview=dict(front_side=-1),
)

build_driver_v2(SPEC, "vehicles/driver_v2_footballer.glb")
