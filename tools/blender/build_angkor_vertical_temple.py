"""Templul vertical din Angkor (Track24, F) — IMBRACAMINTEA machetei (7 dec 2026).

  angkor/structures/vertical_temple.glb   templul, vizual (fara coliziune)

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_angkor_vertical_temple.py
`VT_FAST=1`: AO cu 4 raze (iteratie). Fara bevel in ambele: 2,5 cm nu se vad pe 75 m, dar
inmulteau triunghiurile de 2,5 ori (212k -> 527k, 14 -> 25 MB) si impingeau varfuri in drum.

De ce: brief-ul pistei, docs/track_briefs/angkor.md §11. Drumul urca 1,25 ture pe interiorul unui
tambur rotund de piatra; macheta din cutii (`GreyboxBlocks`, `Machete/TempluVertical`) e CORPUL —
pereti, rampa, planseul pe stalpi, podul iesirii. Mesh-ul ei se ascunde, iar modelul de aici o
IMBRACA, pe aceleasi cote: tiparul templului din B (`build_angkor_temple_drive.py`), unde coliziunea
vine din Godot si GLB-ul doar o acopera.

Referinta de stil: imaginile ChatGPT `docs/track_briefs/img/angkor_templu_vertical_ref_*.jpg`
(galerii de gresie cu ferestre cu balustri, coloane patrate, curte pavata cu iaz de lotusi, laterita
rosie la temelie, lichen portocaliu si dare negre). GEOMETRIA nu vine din ele (tamburul lor e oval,
au 4-5 turnuri, nu trec peste intrare): vine din `tools/data/angkor_vertical_temple.json`, scris de
`tools/gen_angkor_route.py` odata cu macheta. Regula din brief §9: imaginea e stil, nu plan.

CADRUL: X Blender = est, Y = nord, Z sus (metri), originea pe AXA TAMBURULUI, cu z = 0 la talpa
zidurilor (cota `y_base` = +2). Generatorul pune GLB-ul in (cx, y_base, -cy) cu transformarea
identitate. Unghiurile sunt in grade ORARE de la nord, ca in generator: punctul (theta, r) e
(r sin theta, r cos theta).

CE NU SE ATINGE: banda drumului. Toata coliziunea e a machetei, deci un ornament care intra in banda
ar fi un perete fantoma prin care treci. Orice piesa decorativa trece prin `clear()` (axa drumului
din JSON, semilatimea + 0,6 m, de la 0,45 m sub asfalt la 7,5 m peste); peretii propriu-zisi stau
pe fetele machetei, care sunt deja in afara benzii.

CE E UNDE (din JSON, numele din generator):
  * zidul rotund RW..RW+WT, de la +2 la buza +39; POARTA (segmentele `gate_deg`) gol pana la +23;
    BUZA JOASA (`notch_deg`) taiata la +33,2, peste ea iese podul; doua NISE (`niches`) de 6,5 m in
    zid, pentru statuile S2/S4;
  * rampa plina RIN..RW sub primele 300 de grade, planseul (RIN-1,4..RW, gros 1,2) dupa, pe 7 stalpi;
  * contrafortii statuilor S1/S3 spre atrium, podeaua atriumului, aripile, podul si pilonul iesirii.

NODURI: VerticalTemple_Stone (gresia, clasa angkor_sandstone la integrare), _Laterite (laterita
LARCH_RUST, apa iazului REEF_SHALLOW), _Lichen (LAVA_ORANGE / CACTUS_GREEN), _Streak (VOLCANIC_BLACK:
dare, golurile ferestrelor, funinginea nislor). Fara texturi, fara sloturi noi.
"""

import json
import math
import os
import bmesh
from mathutils import Vector

_here = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_here, "angkor_shapes.py"), encoding="utf-8").read())

FAST = os.environ.get("VT_FAST", "") == "1"
ST = ANK_STONE
LAT = LARCH_RUST              # 27: laterita
WATER = REEF_SHALLOW          # 17: apa iazului
MUD = LOG_DARK                # 28: malul iazului

D = json.load(open(os.path.join(PROJECT, "tools", "data", "angkor_vertical_temple.json"), encoding="utf-8"))
CX, CY = D["center"]
ZB = D["y_base"]
YP, YT, YR = D["y_piata"], D["y_terasa"], D["y_rim"]
RW, WT, RIN = D["rw"], D["wall_t"], D["rin"]
RO = RW + WT
SWEEP, SEG, SOLID_END = D["hel_sweep"], D["seg"], D["solid_end"]
GATE_TOP = YP + D["gate_h"]
NOTCH_TOP = YT - 1.8
NICHE_H = D["niche_h"]
GATE = set(D["gate_deg"])
NOTCH = set(D["notch_deg"])
NICHES = {round(d, 2): y for d, y in D["niches"]}

# Etajele galeriei (cota absoluta): brauri intre ele, cate un rand de ferestre pe etaj.
TIERS = [(16.6, 21.2), (21.8, 26.6), (27.2, 32.2), (32.8, 37.7)]
COURSES = [16.3, 21.5, 26.9, 32.5]
# Turnurile cu fete de pe buza (le pune generatorul: VT_TOWER_SCALE, VT_TOWER_R): unghiurile, raza
# centrului si latimea talpii, ca sa le facem console. Tinute in pas cu tools/gen_angkor_route.py.
TOWERS = D["towers"]
TOWER_R = RW + WT / 2.0 + 0.9
TOWER_W = 3.0 * 2.6
LAT_TOP = 16.0                # laterita la temelie, pe exterior (terenul e la +14 in scobitura)

AO_VT = dict(samples=4 if FAST else 12, dist=2.0, gradient="vertical", low=0.62, high=1.0,
             power=0.85, floor=0.30, strength=1.25, z_range=(0.0, YR + 1.5 - ZB))


def P(th, r, z):
    """Punctul de la `th` grade orare de la nord, raza `r`, cota ABSOLUTA `z` -> cadrul local."""
    a = math.radians(th)
    return Vector((r * math.sin(a), r * math.cos(a), z - ZB))


def L(x, y, z):
    """Punct de harta (x est, y nord, cota) -> cadrul local."""
    return Vector((x - CX, y - CY, z - ZB))


def hel(d):
    """Cota soselei pe elice la `d` grade (ca `hel_elev` din generator)."""
    return YP + (YT - YP) * max(0.0, min(float(SWEEP), d)) / SWEEP


def top_of(d):
    """Fata de sus a rampei / planseului machetei (0,6 m sub asfalt)."""
    return hel(d) - 0.6


# =============================================================================
# banda drumului: nimic decorativ nu intra in ea
# =============================================================================

ROAD = [(L(x, y, z), hw) for _s, x, y, z, hw in D["road"]]
RSEG = list(zip(ROAD[:-1], ROAD[1:]))
CELL = 8.0
GRID = {}
for _i, ((_a, _ha), (_b, _hb)) in enumerate(RSEG):
    _pad = max(_ha, _hb) + 1.5
    for _ix in range(math.floor((min(_a.x, _b.x) - _pad) / CELL), math.floor((max(_a.x, _b.x) + _pad) / CELL) + 1):
        for _iy in range(math.floor((min(_a.y, _b.y) - _pad) / CELL),
                         math.floor((max(_a.y, _b.y) + _pad) / CELL) + 1):
            GRID.setdefault((_ix, _iy), []).append(_i)


def road_hit(p, pad=0.6, up=7.5, down=0.45):
    """None daca `p` e in afara benzii, altfel (inaltimea peste asfalt, distanta laterala - semilatime)."""
    for i in GRID.get((math.floor(p.x / CELL), math.floor(p.y / CELL)), ()):
        (a, ha), (b, hb) = RSEG[i]
        dx, dy = b.x - a.x, b.y - a.y
        ll = dx * dx + dy * dy
        t = 0.0 if ll < 1e-9 else min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / ll, 0.0), 1.0)
        d = math.hypot(p.x - a.x - dx * t, p.y - a.y - dy * t)
        z = a.z + (b.z - a.z) * t
        hw = ha + (hb - ha) * t
        if d < hw + pad and z - down < p.z < z + up:
            return (p.z - z, d - hw)
    return None


def in_road(p, pad=0.6, up=7.5, down=0.45):
    return road_hit(p, pad, up, down) is not None


SKIPPED = [0]


def clear(pts):
    """Toate punctele (si centrul lor) in afara benzii drumului."""
    c = Vector((0.0, 0.0, 0.0))
    for p in pts:
        c += p
    for p in list(pts) + [c / max(1, len(pts))]:
        if in_road(p):
            SKIPPED[0] += 1
            return False
    return True


# =============================================================================
# primitive in coordonate polare
# =============================================================================

def ring(b, th0, th1, r0, r1, z0, z1, slot=ST, z0b=None, z1b=None, maxspan=7.5, check=False):
    """Sector de inel (prisma) intre th0..th1 si r0..r1; cotele z0/z1 la th0 si z0b/z1b la th1
    (rampe in panta). Spart in bucati de cel mult `maxspan` grade (hull-ul ia coarda)."""
    z0b = z0 if z0b is None else z0b
    z1b = z1 if z1b is None else z1b
    r0, r1 = min(r0, r1), max(r0, r1)
    n = max(1, int(math.ceil(abs(th1 - th0) / maxspan - 1e-6)))
    for i in range(n):
        fa, fb = i / n, (i + 1) / n
        ta, tb = th0 + (th1 - th0) * fa, th0 + (th1 - th0) * fb
        za0, za1 = z0 + (z0b - z0) * fa, z1 + (z1b - z1) * fa
        zb0, zb1 = z0 + (z0b - z0) * fb, z1 + (z1b - z1) * fb
        if za1 - za0 < 0.02 or zb1 - zb0 < 0.02:
            continue
        pts = [P(ta, r0, za0), P(ta, r1, za0), P(ta, r0, za1), P(ta, r1, za1),
               P(tb, r0, zb0), P(tb, r1, zb0), P(tb, r0, zb1), P(tb, r1, zb1)]
        if check and not clear(pts):
            continue
        hull(b, pts, slot)


def rpts(th, u0, u1, r0, r1, z0, z1):
    """Colturile unei cutii DREPTE tangente la cerc in `th`: u pe tangenta (sensul orar),
    r pe raza."""
    a = math.radians(th)
    n = Vector((math.sin(a), math.cos(a), 0.0))
    t = Vector((math.cos(a), -math.sin(a), 0.0))
    out = []
    for u in (u0, u1):
        for r in (r0, r1):
            for z in (z0, z1):
                q = n * r + t * u
                out.append(Vector((q.x, q.y, z - ZB)))
    return out


def rbox(b, th, u0, u1, r0, r1, z0, z1, slot=ST, check=True):
    if z1 - z0 < 0.02:
        return False
    pts = rpts(th, u0, u1, min(r0, r1), max(r0, r1), z0, z1)
    if check and not clear(pts):
        return False
    hull(b, pts, slot)
    return True


def baluster(b, base, h, rad, slot=ST):
    """Balustru strunjit (vertical), raza de baza `rad`, inaltimea `h`."""
    prof = [(rad, 0.0), (rad * 0.75, h * 0.10), (rad * 1.05, h * 0.30), (rad * 0.62, h * 0.50),
            (rad * 1.05, h * 0.70), (rad * 0.75, h * 0.90), (rad, h)]
    b.revolve(prof, slot, segments=6, origin=(base.x, base.y, base.z), cap_bottom=True)


# =============================================================================
# vocabularul galeriei (pe o fata de zid curba: raza `rf`, `f` = +1 fata spre exterior,
# -1 fata spre axa tamburului)
# =============================================================================

def pilaster(S_, th, rf, f, z0, z1, w=0.8, proud=0.16):
    ok = rbox(S_, th, -w / 2, w / 2, rf, rf + f * proud, z0, z1 - 0.4)
    if ok:
        rbox(S_, th, -w / 2 - 0.12, w / 2 + 0.12, rf, rf + f * (proud + 0.12), z1 - 0.4, z1)
        rbox(S_, th, -w / 2 - 0.1, w / 2 + 0.1, rf, rf + f * (proud + 0.08), z0, z0 + 0.35)
    return ok


def window(S_, G_, th, rf, f, zc, w, h, n_bal=5):
    """Fereastra cu balustri (oarba): golul e o placa neagra, balustrii stau in fata ei, rama si
    pervazul ies din zid. Intoarce False daca ar intra in drum."""
    z0, z1 = zc - h / 2, zc + h / 2
    if not clear(rpts(th, -w / 2 - 0.3, w / 2 + 0.3, rf, rf + f * 0.4, z0 - 0.3, z1 + 0.55)):
        return False
    rbox(G_, th, -w / 2, w / 2, rf, rf + f * 0.02, z0, z1, ANK_STREAK, check=False)
    rbox(S_, th, -w / 2 - 0.22, w / 2 + 0.22, rf, rf + f * 0.2, z0 - 0.26, z0, check=False)      # pervaz
    rbox(S_, th, -w / 2 - 0.22, w / 2 + 0.22, rf, rf + f * 0.2, z1, z1 + 0.28, check=False)      # buiandrug
    rbox(S_, th, -w / 2 - 0.08, w / 2 + 0.08, rf, rf + f * 0.12, z1 + 0.28, z1 + 0.5, check=False)
    for sg in (-1, 1):                                                                         # ancadramente
        rbox(S_, th, sg * w / 2, sg * (w / 2 + 0.18), rf, rf + f * 0.15, z0, z1, check=False)
    a = math.radians(th)
    n = Vector((math.sin(a), math.cos(a), 0.0))
    t = Vector((math.cos(a), -math.sin(a), 0.0))
    for k in range(n_bal):
        u = -w / 2 + w * (k + 0.5) / n_bal
        q = n * (rf + f * 0.1) + t * u
        baluster(S_, Vector((q.x, q.y, z0 - ZB)), h, min(0.13, w / n_bal * 0.32))
    return True


SITES = []      # (th0, th1, r_fata, f, z_sus, cat_iese) — muchii orizontale: lichen pe ele, dare sub ele


def course(S_, th0, th1, rf, f, z, proud=0.13, h=0.36):
    ring(S_, th0, th1, rf, rf + f * proud, z - h / 2, z + h / 2, ST, check=True)
    SITES.append((th0, th1, rf, f, z + h / 2, proud))


# =============================================================================
# 1. zidul rotund (tamburul)
# =============================================================================

def wall_kind(th):
    k = round(th % 360.0, 2)
    if k in GATE:
        return "gate"
    if k in NOTCH:
        return "notch"
    if k in NICHES:
        return "niche"
    return "wall"


def inner_bands(th):
    """Intervalele de cota ocupate pe FATA INTERIOARA la `th` de drum (cu balustrada) sau de
    rampa plina de sub el."""
    out = []
    for d in (th, th + 360.0):
        if 0.0 <= d <= SWEEP:
            z = hel(d)
            out.append((-99.0 if d < SOLID_END else z - 2.0, z + 1.7))
    if th >= SOLID_END - 1e-6 or th < 1e-6:
        out.append((-99.0, YP + 0.3))
    return out


def free_on_inner(th0, th1, z0, z1):
    for th in (th0, (th0 + th1) * 0.5, th1):
        for a, b in inner_bands(th % 360.0):
            if z0 < b and z1 > a:
                return False
    return True


def wall_ranges(kind, th):
    if kind == "gate":
        return [(GATE_TOP, YR)]
    if kind == "notch":
        return [(D["y_base"], NOTCH_TOP)]
    if kind == "niche":
        ny = NICHES[round(th % 360.0, 2)]
        return [(D["y_base"], ny), (ny + NICHE_H, YR)]
    return [(D["y_base"], YR)]


def build_drum(S_, LT, G_):
    n = int(round(360.0 / SEG))
    for k in range(n):
        th = k * SEG
        th0, th1 = th - SEG / 2, th + SEG / 2
        kind = wall_kind(th)
        # --- corpul (aceleasi prisme ca macheta) ---
        for z0, z1 in wall_ranges(kind, th):
            ring(S_, th0, th1, RW, RO, z0, z1)
        if kind == "niche":
            ny = NICHES[round(th % 360.0, 2)]
            ring(S_, th0, th1, RO - 1.0, RO, ny, ny + NICHE_H)
            ring(G_, th0 + 0.6, th1 - 0.6, RO - 1.03, RO - 1.0, ny, ny + NICHE_H, ANK_STREAK)  # funinginea
            build_niche_frame(S_, G_, th, ny)
        # --- exteriorul: laterita la temelie, galeria de gresie deasupra ---
        z_out0 = GATE_TOP if kind == "gate" else D["y_base"]
        z_out1 = NOTCH_TOP if kind == "notch" else YR
        if z_out0 < LAT_TOP:
            ring(LT, th0, th1, RO, RO + 0.25, z_out0, LAT_TOP, LAT, check=True)
            laterite_blocks(LT, th0, th1, RO + 0.25, max(z_out0, YP - 1.0), LAT_TOP, int(th * 3))
            course(S_, th0, th1, RO + 0.3, 1, LAT_TOP + 0.15, proud=0.12, h=0.3)
        for zc in COURSES:
            if z_out0 + 0.3 < zc < z_out1 - 0.8:
                course(S_, th0, th1, RO, 1, zc)
        for (a, b_) in TIERS:
            if a > z_out0 + 0.2 and b_ < z_out1 - 0.3:
                window(S_, G_, th, RO, 1, (a + b_) * 0.5, 2.1, min(2.7, b_ - a - 1.4))
        # pilastrii pe granita segmentelor (exterior)
        pz0 = max(z_out0, LAT_TOP + 0.3)
        if pz0 < z_out1 - 1.0:
            pilaster(S_, th0, RO, 1, pz0, z_out1 - 0.9)
        # cornisa buzei (exterior) si merloanele
        if kind != "notch":
            ring(S_, th0, th1, RO, RO + 0.32, YR - 0.9, YR - 0.45, check=True)
            ring(S_, th0, th1, RO, RO + 0.5, YR - 0.45, YR, check=True)
            SITES.append((th0, th1, RO, 1, YR, 0.5))
        # --- interiorul ---
        for z0w, z1w in wall_ranges(kind, th):
            z1i = z1w if kind == "notch" else min(z1w, YR)
            for zc in COURSES + [YR - 0.7]:
                if z0w + 0.4 < zc < z1i - 0.3 and free_on_inner(th0, th1, zc - 0.25, zc + 0.25):
                    if zc > YR - 1.0:
                        ring(S_, th0, th1, RW - 0.3, RW, YR - 0.9, YR - 0.45, check=True)
                        ring(S_, th0, th1, RW - 0.45, RW, YR - 0.45, YR, check=True)
                        SITES.append((th0, th1, RW, -1, YR, 0.45))
                    else:
                        course(S_, th0, th1, RW, -1, zc)
            for (a, b_) in TIERS:
                if a > z0w + 0.2 and b_ < z1i - 0.2 and free_on_inner(th0, th1, a - 0.3, b_ + 0.5):
                    window(S_, G_, th, RW, -1, (a + b_) * 0.5, 1.9, min(2.6, b_ - a - 1.4), n_bal=4)
            # pilastrul de pe granita (interior), doar pe bucatile libere de drum
            zz = z0w
            while zz < z1i - 1.0:
                ze = min(z1i - 0.9, zz + 6.0)
                if free_on_inner(th0 - 0.8, th0 + 0.8, zz, ze):
                    pilaster(S_, th0, RW, -1, zz, ze, w=0.7, proud=0.12)
                zz = ze
        # --- sus: merloane-petala pe ambele muchii (buza intreaga) ---
        if kind != "notch":
            for r_, f_ in ((RW + 0.45, -1), (RO - 0.45, 1)):
                arc = math.radians(SEG) * r_
                m = max(2, int(arc / 2.2))
                for j in range(m):
                    petal(S_, th0 + SEG * (j + 0.5) / m, r_, YR)
        else:
            notch_ruin(S_, LT, th, th0, th1)


def laterite_blocks(LT, th0, th1, rf, z0, z1, seed):
    """Blocuri de laterita in relief (randuri de ~0,55 m, decalate), peste soclul plin: fara ele
    laterita citea o banda portocalie plata (captura din 7 dec 2026)."""
    rnd = lcg(seed + 17)
    z = z0
    row = 0
    span = math.radians(th1 - th0) * rf
    while z < z1 - 0.1:
        h = min(0.5 + 0.12 * rnd(), z1 - z)
        n = max(1, int(span / (1.1 + 0.4 * rnd())))
        off = 0.5 * (row % 2)
        gap = math.degrees(0.03 / rf)
        for j in range(n + 1):
            fa = max(0.0, (j - off) / n)
            fb = min(1.0, (j + 1 - off) / n)
            if fb - fa < 0.05:
                continue
            pr = 0.06 + 0.1 * rnd()
            ring(LT, th0 + (th1 - th0) * fa + gap, th0 + (th1 - th0) * fb - gap, rf, rf + pr,
                 z + 0.025, z + h - 0.025, LAT, check=True)
        z += h
        row += 1


def petal(S_, th, r, z):
    """Merlon in forma de petala de lotus (frunza ascutita), cu fata spre raza."""
    a = math.radians(th)
    n = Vector((math.sin(a), math.cos(a), 0.0))
    t = Vector((math.cos(a), -math.sin(a), 0.0))
    c = n * r
    pts = []
    for (u, w, h) in ((0.42, 0.22, 0.0), (0.48, 0.2, 0.45), (0.3, 0.15, 0.9), (0.04, 0.06, 1.3)):
        for su in (-1, 1):
            for sw in (-1, 1):
                q = c + t * (su * u) + n * (sw * w)
                pts.append(Vector((q.x, q.y, z + h - ZB)))
    if clear(pts):
        hull(S_, pts, ST)
        if (int(th * 7) % 3) == 0:
            SITES.append((th - 0.3, th + 0.3, r, 0, z + 0.45, 0.0))


def notch_ruin(S_, LT, th, th0, th1):
    """Buza joasa: blocuri sparte la capetele bresei (unde zidul intreg cade la +33,2) si
    moloz pe creasta, in afara podului."""
    rnd = lcg(int(th * 10) + 5)
    left = wall_kind(th - SEG) != "notch"
    right = wall_kind(th + SEG) != "notch"
    for edge, sgn in ((th0, 1), (th1, -1)):
        if (sgn > 0 and not left) or (sgn < 0 and not right):
            continue
        # trepte de blocuri sparte, coborand din zidul intreg spre bresa
        for j, h in enumerate((4.6, 3.1, 1.8, 0.8)):
            a0 = edge + sgn * j * 1.1
            a1 = a0 + sgn * (1.1 + 0.4 * rnd())
            ring(S_, min(a0, a1), max(a0, a1), RW + 0.2 * rnd(), RO - 0.2 * rnd(), NOTCH_TOP,
                 NOTCH_TOP + h * (0.85 + 0.3 * rnd()), check=True)
    for j in range(5):
        a = th0 + SEG * rnd()
        r_ = RW + 0.6 + (WT - 1.2) * rnd()
        s = 0.5 + 0.6 * rnd()
        rbox(S_, a, -s, s, r_ - s * 0.7, r_ + s * 0.7, NOTCH_TOP, NOTCH_TOP + s * (0.6 + 0.6 * rnd()))


def build_niche_frame(S_, G_, th, ny):
    """Nisa statuii din zid (S2 / S4): ancadrament cu pilastri, buiandrug in trepte (arc in
    consola) si funingine pe fata de sus."""
    h = math.degrees(1.0 / RW)
    for sg in (-1, 1):
        a = th + sg * (SEG / 2 + h * 0.55)
        rbox(S_, a, -0.55, 0.55, RW, RW - 0.3, ny - 0.4, ny + NICHE_H + 0.3)
    for j, (dz, dr, du) in enumerate(((0.0, 0.35, 0.0), (0.45, 0.28, -0.5), (0.85, 0.2, -1.1))):
        if ny + NICHE_H + dz + 0.45 > YR - 0.4:
            break                                   # S4 sta sus: nisa ajunge la 1 m sub buza
        ring(S_, th - SEG / 2 - h * 1.1 - du * h, th + SEG / 2 + h * 1.1 + du * h, RW - dr, RW,
             ny + NICHE_H + dz, ny + NICHE_H + dz + 0.45, check=True)
    # funinginea iese din nisa si urca pe zid
    z_top = min(ny + NICHE_H + 2.4, YR - 0.95)        # niciodata peste buza (captura din 7 dec 2026)
    for j in range(5):
        a = th + (j - 2) * SEG / 6.0
        ln = min(2.2, z_top - (ny + NICHE_H) + 0.1)
        if ln > 0.3:
            streak(G_, P(a, RW - 0.02, z_top), 180.0 - a, 0.5, ln, 0.02, ANK_STREAK)


# =============================================================================
# 2. rampa plina si planseul, cu fata spre atrium
# =============================================================================

def build_ramp(S_, LT, G_):
    n = int(round(SWEEP / SEG))
    for k in range(n):
        d0, d1 = k * SEG, (k + 1) * SEG
        t0, t1 = top_of(d0), top_of(d1)
        if d1 <= SOLID_END + 1e-6:
            if t1 > YP + 0.3:
                ring(S_, d0, d1, RIN, RW, YP - 1.0, max(t0, YP + 0.2), z0b=YP - 1.0, z1b=t1)
                atrium_face(S_, G_, d0, d1, t0, t1)
        else:
            ring(S_, d0, d1, RIN - 1.4, RW, t0 - 1.2, t0, z0b=t1 - 1.2, z1b=t1)
            # friza de pe muchia spre atrium + grinzile de dedesubt
            ring(S_, d0, d1, RIN - 1.65, RIN - 1.4, t0 - 1.35, t0 - 1.0, z0b=t1 - 1.35, z1b=t1 - 1.0)
            ring(S_, d0, d1, RIN - 1.6, RIN - 1.4, t0 - 0.3, t0 - 0.05, z0b=t1 - 0.3, z1b=t1 - 0.05)
            SITES.append((d0, d1, RIN - 1.4, -1, t0 - 0.05, 0.2))
            rbox(S_, d0, -0.22, 0.22, RIN - 1.3, RW - 0.1, t0 - 1.7, t0 - 1.2)
        # bordurile de pe margini (intre asfalt si zid / atrium), 30 cm sub asfalt (cota coapta a
        # drumului iese pe alocuri cu ~0,25 m sub `hel`: masurat de `audit`)
        rin_c = RIN if d1 <= SOLID_END + 1e-6 else RIN - 1.4
        if t1 > YP + 0.2:
            ring(S_, d0, d1, rin_c, 20.62, t0, t0 + 0.3, z0b=t1, z1b=t1 + 0.3, check=False)
            ring(S_, d0, d1, 32.08, RW, t0, t0 + 0.3, z0b=t1, z1b=t1 + 0.3, check=False)


def atrium_face(S_, G_, d0, d1, t0, t1):
    """Fata rampei spre atrium (raza RIN, privind spre axa): cornisa sub drum, brauri,
    ferestre oarbe si pilastri."""
    ring(S_, d0, d1, RIN - 0.35, RIN, t0 - 0.85, t0 - 0.35, z0b=t1 - 0.85, z1b=t1 - 0.35)
    ring(S_, d0, d1, RIN - 0.5, RIN, t0 - 0.35, t0, z0b=t1 - 0.35, z1b=t1)
    SITES.append((d0, d1, RIN, -1, t0, 0.5))
    lo = min(t0, t1)
    for zc in COURSES:
        if YP + 1.2 < zc < lo - 1.4:
            course(S_, d0, d1, RIN, -1, zc)
    for (a, b_) in TIERS:
        if b_ < lo - 1.1:
            window(S_, G_, (d0 + d1) * 0.5, RIN, -1, (a + b_) * 0.5, 1.6, min(2.4, b_ - a - 1.4), n_bal=4)
    if lo > YP + 1.5:
        pilaster(S_, d0, RIN, -1, YP + 0.1, lo - 0.9, w=0.7, proud=0.14)
    # soclul de laterita la piciorul rampei
    ring(S_, d0, d1, RIN - 0.25, RIN, YP - 0.1, YP + 0.9, check=False)


# =============================================================================
# 3. stalpii planseului, contraforturile statuilor, podeaua atriumului
# =============================================================================

def column(S_, G_, d):
    """Stalp patrat (pe amprenta machetei, 3,6 grade x 1,2 m), cu soclu, inele si capitel."""
    r0, r1 = RIN - 1.3, RIN - 0.1
    zt = hel(d) - 1.8
    rc = (r0 + r1) * 0.5
    hu = math.radians(1.8) * rc
    rbox(S_, d, -hu, hu, r0, r1, YP - 1.0, zt, check=False)
    rbox(S_, d, -hu - 0.35, hu + 0.35, r0 - 0.35, r1 + 0.35, YP - 0.2, YP + 0.9, check=False)
    rbox(S_, d, -hu - 0.2, hu + 0.2, r0 - 0.2, r1 + 0.2, YP + 0.9, YP + 1.5, check=False)
    SITES.append((d - 1.0, d + 1.0, r0 - 0.35, 0, YP + 0.9, 0.0))
    z = YP + 5.0
    while z < zt - 3.0:
        rbox(S_, d, -hu - 0.1, hu + 0.1, r0 - 0.1, r1 + 0.1, z, z + 0.4, check=False)
        # panou cu arc ascutit pe fata spre atrium si pe cea spre drum
        for rf, f in ((r0, -1), (r1, 1)):
            for sg in (-1, 1):
                rbox(S_, d, sg * (hu - 0.28), sg * (hu - 0.16), rf, rf + f * 0.05, z + 0.8, z + 3.0, check=False)
            for sg in (-1, 1):
                pts = rpts(d, sg * (hu - 0.28), sg * 0.06, rf, rf + f * 0.05, z + 3.0, z + 3.12)
                pts = [p if (i // 4 == 0) else p + Vector((0, 0, 0.55)) for i, p in enumerate(pts)]
                hull(S_, pts, ST)
        z += 4.6
    rbox(S_, d, -hu - 0.25, hu + 0.25, r0 - 0.25, r1 + 0.25, zt - 1.1, zt - 0.5, check=False)
    rbox(S_, d, -hu - 0.4, hu + 0.4, r0 - 0.4, r1 + 0.3, zt - 0.5, zt, check=False)
    SITES.append((d - 1.2, d + 1.2, r0 - 0.4, 0, zt, 0.0))


def gallery_beams(S_, cols):
    """Grinda de etaj intre stalpi, la 8 m peste drumul de jos (colonada pe doua niveluri)."""
    for da, db in zip(cols[:-1], cols[1:]):
        za, zb = hel(da - 360.0) + 8.0 if da >= 360 else YP + 8.0, hel(db - 360.0) + 8.0 if db >= 360 else YP + 8.0
        ring(S_, da + 1.8, db - 1.8, RIN - 1.2, RIN - 0.2, za, za + 0.75, z0b=zb, z1b=zb + 0.75, check=True)


def buttress(S_, box):
    """Contrafortul unei statui dinspre atrium (cutia machetei, 2,6 x 2,6 m, rotita)."""
    gx, gz, gy, sx, sh, sz, yaw, _slot = box
    x, y = gx, -gy
    z0, z1 = gz - sh / 2, gz + sh / 2
    c = L(x, y, z0)
    a = math.radians(yaw)

    def bx(hx, hz, za, zb):
        ca, sa = math.cos(a), math.sin(a)
        pts = []
        for ux in (-hx, hx):
            for uz in (-hz, hz):
                # rotatia Godot in jurul lui +Y cu `yaw`: (x, z) -> (x cos + z sin, -x sin + z cos);
                # in harta y = -z
                gxx = ux * ca + uz * sa
                gzz = -ux * sa + uz * ca
                for zz in (za, zb):
                    pts.append(Vector((c.x + gxx, c.y - gzz, zz - ZB)))
        hull(S_, pts, ST)

    bx(sx / 2, sz / 2, z0, z1)
    bx(sx / 2 + 0.45, sz / 2 + 0.45, YP - 0.2, YP + 1.1)
    bx(sx / 2 + 0.25, sz / 2 + 0.25, YP + 1.1, YP + 1.6)
    zz = YP + 5.5
    while zz < z1 - 2.5:
        bx(sx / 2 + 0.1, sz / 2 + 0.1, zz, zz + 0.35)
        zz += 4.2
    bx(sx / 2 + 0.3, sz / 2 + 0.3, z1 - 0.9, z1 - 0.45)
    # Cornisa de sus sta la cota drumului: cu 0,45 m intra 0,18 m in banda (AUDIT), deci 0,2.
    bx(sx / 2 + 0.2, sz / 2 + 0.2, z1 - 0.45, z1)
    SITES.append(("p", x - CX, y - CY, z1, sx / 2 + 0.2))


def build_floor(S_, LT):
    """Podeaua atriumului: discul de sub lespezi, lespezile in inele (cateva lipsa, cateva
    ridicate), iazul de lotusi cu bordura si insula din mijloc (ficusul se pune la integrare)."""
    fz = YP + 0.08
    ring(S_, 0.0, 360.0, 0.0, RIN + 0.4, YP - 0.6, fz - 0.02, maxspan=7.5)
    rnd = lcg(311)
    r = 6.0
    while r < RIN - 0.4:
        w = 1.05 + 0.15 * rnd()
        circ = 2 * math.pi * (r + w / 2)
        n = max(6, int(circ / (1.3 + 0.5 * rnd())))
        off = 360.0 * rnd()
        for j in range(n):
            if rnd() < 0.05:
                continue
            a0 = off + 360.0 * j / n + math.degrees(0.04 / r)
            a1 = off + 360.0 * (j + 1) / n - math.degrees(0.04 / r)
            h = 0.06 + 0.05 * rnd()
            tilt = 0.08 * rnd() if rnd() < 0.12 else 0.0
            ring(S_, a0, a1, r + 0.04, r + w - 0.04, fz - 0.04, fz + h, z0b=fz - 0.04, z1b=fz + h + tilt, check=True)
        r += w
    # iazul: bordura cu petale, apa, malul, insula
    ring(LT, 0.0, 360.0, 4.6, 5.6, fz - 0.05, fz + 0.45, LAT, maxspan=6.0)
    ring(S_, 0.0, 360.0, 4.5, 5.75, fz + 0.45, fz + 0.62, maxspan=6.0)
    SITES.append((0.0, 360.0, 5.1, 0, fz + 0.62, 0.0))
    ring(LT, 0.0, 360.0, 0.0, 4.6, fz - 0.1, fz + 0.12, MUD, maxspan=6.0)
    ring(LT, 0.0, 360.0, 2.5, 4.62, fz + 0.12, fz + 0.2, WATER, maxspan=6.0)
    ring(S_, 0.0, 360.0, 1.0, 2.6, fz - 0.1, fz + 0.5, maxspan=6.0)
    ring(S_, 0.0, 360.0, 0.0, 1.1, fz - 0.1, fz + 0.42, maxspan=12.0)


# =============================================================================
# 4. cutiile machetei: aripile, podul si pilonul iesirii
# =============================================================================

def box_pts(box, pad=0.0, z0=None, z1=None):
    gx, gz, gy, sx, sh, sz, yaw, _slot = box
    za = gz - sh / 2 if z0 is None else z0
    zb = gz + sh / 2 if z1 is None else z1
    a = math.radians(yaw)
    ca, sa = math.cos(a), math.sin(a)
    out = []
    for ux in (-sx / 2 - pad, sx / 2 + pad):
        for uz in (-sz / 2 - pad, sz / 2 + pad):
            gxx = gx + ux * ca + uz * sa
            gzz = gy - ux * sa + uz * ca
            for zz in (za, zb):
                out.append(L(gxx, -gzz, zz))
    return out


def dress_block(S_, LT, G_, box, faces, lat=True):
    """Imbraca o cutie a machetei: corpul, laterita la temelie, brauri, ferestre si cornisa pe
    fetele vizibile. `faces` = lista de (nx, ny) in harta (normala fetei, axe), din cele 4."""
    gx, gz, gy, sx, sh, sz, yaw, _slot = box
    hull(S_, box_pts(box), ST)
    z0, z1 = gz - sh / 2, gz + sh / 2
    cx_, cy_ = gx, -gy
    hx, hy = sx / 2, sz / 2
    for (nx, ny) in faces:
        # fata: centrul pe muchie, tangenta (tx, ty), lungimea
        if nx != 0:
            fc = (cx_ + nx * hx, cy_)
            tvec, half = (0.0, 1.0), hy
        else:
            fc = (cx_, cy_ + ny * hy)
            tvec, half = (1.0, 0.0), hx

        def fb(u0, u1, w0, w1, za, zb, slot=ST, b=S_, check=True):
            pts = []
            for u in (u0, u1):
                for w in (w0, w1):
                    for zz in (za, zb):
                        pts.append(L(fc[0] + tvec[0] * u + nx * w, fc[1] + tvec[1] * u + ny * w, zz))
            if check and not clear(pts):
                return False
            hull(b, pts, slot)
            return True

        if lat and z0 < LAT_TOP:
            fb(-half, half, 0.0, 0.35, z0, LAT_TOP, LAT, LT)
            fb(-half - 0.1, half + 0.1, 0.0, 0.45, LAT_TOP, LAT_TOP + 0.3)
        for zc in COURSES:
            if max(z0, LAT_TOP) + 0.4 < zc < z1 - 0.8:
                fb(-half, half, 0.0, 0.13, zc - 0.18, zc + 0.18)
        fb(-half - 0.2, half + 0.2, 0.0, 0.3, z1 - 0.8, z1 - 0.4)
        fb(-half - 0.3, half + 0.3, 0.0, 0.45, z1 - 0.4, z1)
        nb = int((2 * half) / 4.5)
        for j in range(nb + 1):
            u = -half + 2 * half * j / max(1, nb)
            if abs(u) > half - 0.4:
                u = math.copysign(half - 0.4, u)
            fb(u - 0.4, u + 0.4, 0.0, 0.16, max(z0, LAT_TOP + 0.3), z1 - 0.8)
        for j in range(nb):
            u = -half + 2 * half * (j + 0.5) / nb
            for (a, b_) in TIERS:
                if a > max(z0, LAT_TOP) + 0.2 and b_ < z1 - 0.9:
                    zc, h, w = (a + b_) * 0.5, min(2.6, b_ - a - 1.4), 1.9
                    if not fb(u - w / 2 - 0.3, u + w / 2 + 0.3, 0.0, 0.4, zc - h / 2 - 0.3, zc + h / 2 + 0.55,
                              check=True):
                        continue
                    fb(u - w / 2, u + w / 2, 0.0, 0.02, zc - h / 2, zc + h / 2, ANK_STREAK, G_, check=False)
                    fb(u - w / 2 - 0.22, u + w / 2 + 0.22, 0.0, 0.2, zc - h / 2 - 0.26, zc - h / 2, check=False)
                    fb(u - w / 2 - 0.22, u + w / 2 + 0.22, 0.0, 0.2, zc + h / 2, zc + h / 2 + 0.28, check=False)
                    for k in range(4):
                        uu = u - w / 2 + w * (k + 0.5) / 4
                        q = L(fc[0] + tvec[0] * uu + nx * 0.1, fc[1] + tvec[1] * uu + ny * 0.1, zc - h / 2)
                        baluster(S_, q, h, 0.12)


# =============================================================================
# 5. poarta: portalul de pe fata exterioara (turnul cu fete de deasupra se pune la integrare)
# =============================================================================

def build_gate(S_, G_):
    ths = sorted(GATE)
    g0, g1 = ths[0] - SEG / 2, ths[-1] + SEG / 2
    # friza peste gol, pe ambele fete: buiandrug + rand de petale
    for rf, f in ((RO, 1), (RW, -1)):
        ring(S_, g0, g1, rf, rf + f * 0.4, GATE_TOP, GATE_TOP + 0.7, check=True)
        ring(S_, g0, g1, rf, rf + f * 0.25, GATE_TOP + 0.7, GATE_TOP + 1.1, check=True)
    # buiandrugul VIZUAL, mai jos decat cel al machetei (+21,6 in loc de +23): golul de 9 m inaltime pe
    # 60 de grade citea subpasaj. La 7,6 m peste drum e in afara benzii (`clear` merge pana la +7,5),
    # iar intre +21,6 si +23 nu ajunge nimic: masina e pe sosea, camera din templu sta la 6 m.
    for r0_, r1_ in ((RO - 0.6, RO + 0.3), (RW - 0.3, RW + 0.6)):
        ring(S_, g0, g1, r0_, r1_, GATE_TOP - 1.4, GATE_TOP, check=True, maxspan=2.5)
        ring(S_, g0, g1, r0_ + (0.2 if r0_ > RW + 1 else 0.0), r1_ - (0.0 if r0_ > RW + 1 else 0.2),
             GATE_TOP - 1.75, GATE_TOP - 1.4, check=True, maxspan=2.5)
    # frontonul in trepte sub turnul de la 315 (exterior)
    tc = 315.0
    for j, (half_deg, za, zb) in enumerate(((9.0, GATE_TOP + 1.1, GATE_TOP + 3.0), (6.5, GATE_TOP + 3.0, GATE_TOP + 4.8),
                                            (4.0, GATE_TOP + 4.8, GATE_TOP + 6.4), (2.0, GATE_TOP + 6.4, GATE_TOP + 7.6))):
        ring(S_, tc - half_deg, tc + half_deg, RO, RO + 0.5 + 0.15 * j, za, zb, check=True)
        SITES.append((tc - half_deg, tc + half_deg, RO, 1, zb, 0.5 + 0.15 * j))
    # pilastrii-ancadrament: unde marginile benzii intalnesc fetele zidului
    for rf, f in ((RO, 1), (RW, -1)):
        for th in (g0, g1):
            pilaster(S_, th, rf, f, YP, GATE_TOP + 0.6, w=1.4, proud=0.4)
    # PORTALUL pe drumul de intrare (drept spre est, pe y = 437 in harta): golul machetei are 60 de
    # grade de zid lipsa (drumul taie zidul oblic), deci fara stalpi citea subpasaj, nu poarta. Doi
    # stalpi pe marginile benzii, la fata exterioara, si o consola in trepte peste drum (peste +7,5 m de
    # asfalt: `clear` o lasa doar acolo). Doar vizual — de stalpi te opreste balustrada drumului.
    y_road = min(D["road"], key=lambda r: abs(r[0] + 20.0))[2] - CY     # 20 m inainte de elice
    hw_g = D["hel_hw"]
    for s in (1, -1):
        yp = y_road + s * (hw_g + 0.6 + 1.0)
        if abs(yp) >= RO:
            continue
        xo = -math.sqrt(RO * RO - yp * yp)
        for (dx0, dx1, dy, za, zb) in ((-0.6, 1.4, 1.0, YP - 0.3, GATE_TOP),
                                      (-0.9, 1.7, 1.3, YP - 0.3, YP + 1.0),
                                      (-0.9, 1.7, 1.3, GATE_TOP - 1.4, GATE_TOP - 0.9)):
            pts = [Vector((xo + dx, yp + s * sy * dy, z - ZB)) for dx in (dx0, dx1) for sy in (-1, 1)
                   for z in (za, zb)]
            if clear(pts):
                hull(S_, pts, ST)
        # consola in trepte spre axa drumului, sub buiandrug
        for j in range(3):
            y0 = yp - s * (1.0 + 1.1 * j)
            y1 = yp - s * (2.2 + 1.1 * j)
            za, zb = GATE_TOP - 0.45 * (3 - j), GATE_TOP - 0.45 * (2 - j)
            pts = [Vector((xo + dx, y, z - ZB)) for dx in (-0.6, 1.4) for y in (yp + s * 1.0, y1)
                   for z in (za, zb)]
            if clear(pts):
                hull(S_, pts, ST)
    # paravanul de la sud de drum: pana de gol dintre stalpul de sud si zidul intreg (la g0) se
    # inchide vizual (in spatele balustradei; macheta n-are zid acolo, deci nici aici nu e corp)
    ys = y_road - (hw_g + 0.6 + 2.0)
    if abs(ys) < RW:
        a_in = math.degrees(math.atan2(-math.sqrt(RW * RW - ys * ys), ys)) % 360.0
        a_out = math.degrees(math.atan2(-math.sqrt(RO * RO - ys * ys), ys)) % 360.0
        a_hi = max(a_in, a_out)
        if a_hi > g0 + 0.5:
            ring(S_, g0, a_hi, RW + 0.6, RO, YP - 0.3, GATE_TOP, check=True)
            course(S_, g0, a_hi, RO, 1, YP + 1.2)


# =============================================================================
# lichen si dare
# =============================================================================

def tower_corbels(S_):
    """Consolele in trepte de sub turnurile cu fete de pe buza (puse la integrare, centrul la
    `TOWER_R`): turnul iese cu ~0,8 m peste fata exterioara, iar de jos parea ca pluteste."""
    for th in TOWERS:
        half = math.degrees((TOWER_W / 2.0) / RO)
        for j, (za, zb, out) in enumerate(((YR - 2.6, YR - 1.75, 0.3), (YR - 1.75, YR - 0.9, 0.6),
                                           (YR - 0.9, YR, TOWER_R + TOWER_W / 2.0 - RO + 0.1))):
            ring(S_, th - half * (0.8 + 0.1 * j), th + half * (0.8 + 0.1 * j), RO - 0.2, RO + out, za, zb,
                 check=True)
        SITES.append((th - half, th + half, RO, 1, YR, TOWER_R + TOWER_W / 2.0 - RO + 0.1))


def scatter(L_, G_):
    rnd = lcg(91)
    for s in SITES:
        if s[0] == "p":
            _, x, y, z, hx = s
            for _ in range(3):
                lichen_spot(L_, (x + (rnd() - 0.5) * hx * 1.6, y + (rnd() - 0.5) * hx * 1.6, z - ZB + 0.005),
                            0.2 + 0.2 * rnd(), 0.14, 0.03, ANK_LICHEN_GREEN if rnd() < 0.55 else ANK_LICHEN_ORANGE,
                            seed=int(z * 10))
            continue
        th0, th1, rf, f, z, proud = s
        span_m = math.radians(abs(th1 - th0)) * max(rf, 1.0)
        n = max(1, int(span_m / 2.6 * (0.6 + 0.8 * rnd())))
        for _ in range(n):
            th = th0 + (th1 - th0) * rnd()
            rr = rf + f * proud * (0.3 + 0.5 * rnd()) if f else rf + (rnd() - 0.5) * 0.3
            p = P(th, rr, z + 0.004)
            if in_road(p, pad=0.3):
                continue
            lichen_spot(L_, (p.x, p.y, p.z), 0.14 + 0.22 * rnd(), 0.1 + 0.05 * rnd(), 0.028,
                        ANK_LICHEN_ORANGE if rnd() < 0.55 else ANK_LICHEN_GREEN, yaw_deg=90.0 - th,
                        seed=int(th * 13 + z))
            if f and proud >= 0.12 and rnd() < 0.55 and z > YP + 2.0:
                q = P(th + (rnd() - 0.5) * 0.6, rf + f * 0.012, z - 0.45)
                if not in_road(q, pad=0.3):
                    yaw = (-th if f > 0 else 180.0 - th)
                    streak(G_, (q.x, q.y, q.z), yaw, 0.16 + 0.14 * rnd(), 1.4 + 2.6 * rnd(), 0.022, ANK_STREAK)


# =============================================================================
# asamblare
# =============================================================================

def build():
    S_, LT, L_, G_ = Builder(), Builder(), Builder(), Builder()
    build_drum(S_, LT, G_)
    build_ramp(S_, LT, G_)
    cols = D["columns"]
    for d in cols:
        column(S_, G_, d)
    gallery_beams(S_, cols)
    boxes = [D["boxes"][i:i + 8] for i in range(0, len(D["boxes"]), 8)]
    # 0 aripa N, 1 aripa E, 2 podul iesirii, 3 pilonul, 4 podeaua, 5-6 contraforturile
    dress_block(S_, LT, G_, boxes[0], [(0, -1), (0, 1)])
    dress_block(S_, LT, G_, boxes[1], [(1, 0)])
    dress_block(S_, LT, G_, boxes[2], [(1, 0), (-1, 0)], lat=False)
    dress_block(S_, LT, G_, boxes[3], [(1, 0), (-1, 0), (0, -1)])
    for bx_ in boxes[5:]:
        buttress(S_, bx_)
    build_floor(S_, LT)
    build_gate(S_, G_)
    tower_corbels(S_)
    scatter(L_, G_)
    print("  ornamente sarite (ar fi intrat in drum): %d" % SKIPPED[0])
    return [S_.to_object("VerticalTemple_Stone"), LT.to_object("VerticalTemple_Laterite"),
            L_.to_object("VerticalTemple_Lichen"), G_.to_object("VerticalTemple_Streak")]


def audit(objs):
    """Garda din fisier: niciun varf al modelului in banda drumului (in afara bordurilor, care stau
    sub asfalt, si a podelei de la intrare)."""
    bad, under = 0, 0
    worst = []
    for o in objs:
        for v in o.data.vertices:
            h = road_hit(v.co, pad=0.05, up=7.0, down=0.15)
            if h is None:
                continue
            if h[0] < -0.05:
                under += 1          # sub asfalt (bordurile): panglica drumului le acopera
                continue
            bad += 1
            worst.append((h[0], h[1], o.name, tuple(round(c, 2) for c in v.co)))
    print("  AUDIT banda drumului: %d varfuri PESTE asfalt in banda, %d sub asfalt" % (bad, under))
    for w in sorted(worst, reverse=True)[:12]:
        print("    +%.2f m peste, %.2f m de la margine, %s %s" % w)
    return bad


def emit():
    objs = build()
    zmin = min(v.co.z for o in objs for v in o.data.vertices)
    print("  cota minima a modelului: %.3f (trebuie 0, adica +%.1f)" % (zmin, ZB))
    audit(objs)
    emit_angkor(objs, "structures/vertical_temple.glb", AO_VT, bevel=0.0,
                bevels={"_Lichen": 0.0, "_Streak": 0.0}, smooth_angle=40.0, anchor=(0.0, 0.0))
    clear_built()


emit()
report_angkor()
