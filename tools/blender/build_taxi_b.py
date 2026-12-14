"""Taxi B — proba directiei „B: Pocket die-cast" (foaia de directii a
vehiculelor, 11 dec 2026) pe taxi, ca dezvoltatorul sa vada cum arata in joc
inainte sa decida directia pentru tot garajul.

  Cab   vehicles/taxi_b.glb   (fisier NOU; taxi_v2.glb ramane neatins)
        Body + 2 lampi + 4 roti ca noduri separate (contractul din toy_driver_parts.py).

Ce o deosebeste de taxi_v2 (cutia inalta cu arcuri rotunde):
  - pana joasa: capota coboara spre bot, puntea din spate spre coada, cu
    TESITURI pe bot si pe coada (fatete, nu rotunjiri);
  - UMAR tesit pe toata lungimea (creasta care prinde lumina), flanc drept;
  - arcuri TRAPEZ cu aripi (flare) proeminente, tesite spre caroserie;
  - praguri negre intre roti, bare negre groase care imbraca colturile;
  - doua dungi albe peste capota si peste puntea din spate, care coboara pe
    bot si pe coada (se citesc din camera de urmarire);
  - spatele lucrat cat fata: stopuri late cu rama neagra, dungi, bara.
Totul pe atlasul de paleta, un singur corp (accesoriile unite), rotile si
lampile noduri separate (lampile opace; jocul le da materialul emisiv).
Muchii ascutite peste 28° (fatete curate), bevel 3 cm peste 30°.

Cotele de contract (raza rotii, ecartament, ampatament, scaunul) sunt ale lui
taxi_v2, ca fizica si soferul sa ramana identice.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_taxi_b.py
Capturi: snapshots/garaj_v2/taxi_b_{hero,side,front,top,rear,chase}.png
"""

import math
import os
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(HERE, "toy_driver_parts.py")).read())
exec(open(os.path.join(HERE, "garage_v2_parts.py")).read())

# Fatete curate: muchiile peste 28° raman ascutite (implicit 55° netezea umarul).
_finish_smooth = finish


def finish(obj, **kw):
    kw.setdefault("smooth_angle", 28.0)
    return _finish_smooth(obj, **kw)


PAINT = CAR_YELLOW
DARK = VOLCANIC_BLACK
STRIPE = FOAM_WHITE
SEAT_SLOT = LOG_DARK

# --- contract (identic cu taxi_v2) -------------------------------------------
WHEEL_R = 0.38
WHEEL_W = 0.36
HALF_TRACK = 0.82              # 2*0.82 + 0.36 = 2.00 peste roti
Y_FRONT = -1.15
Y_REAR = 1.15
SEAT = (0.42, 0.15, 0.64)

# --- forma -------------------------------------------------------------------
HW = 0.88                      # jumatate de latime a flancului
ZB = 0.27                      # fundul caroseriei
ZF = 0.45                      # podeaua cabinei
Y_NOSE, Y_TAIL = -1.80, 1.80   # fetele botului / cozii (consola scurta, ca in foaie)
Y_CH = 1.66                    # de unde incep tesiturile botului / cozii
Z_DOOR = 0.52                  # cuta de jos a usii: sub ea flancul intra spre prag
CAB_Y0, CAB_Y1 = -0.60, 0.80   # cabina deschisa
SH_IN, SH_DZ = 0.18, 0.11      # umarul tesit: cat intra / cat coboara
CAB_WALL = 0.24                # grosimea peretelui cabinei la buza

ARCH_TOP = 0.82                # varful arcului (roata are 0.76)
ARCH_FLAT = 0.30               # jumatatea partii plate a trapezului
ARCH_FOOT = 0.54               # jumatatea bazei trapezului
FLARE_OUT = 0.13               # cat iese aripa peste flanc
FLARE_BAND = 0.11              # latimea benzii aripii peste arc

# linia de sus: (y, z) pe segmente; intre ele liniar
TOP = [(Y_NOSE, 0.86), (-Y_CH, 1.00), (CAB_Y0, 1.08), (CAB_Y1, 1.10),
       (Y_CH, 1.04), (Y_TAIL, 0.90)]

STRIPE_X = (0.03, 0.21)        # fiecare dunga: |x| intre 0.03 si 0.21

HOOP_Y = 0.66
HOOP_D = 0.18                  # grosimea arcului pe Y


def zt(y):
    for (y0, z0), (y1, z1) in zip(TOP, TOP[1:]):
        if y0 - 1e-6 <= y <= y1 + 1e-6:
            t = (y - y0) / (y1 - y0)
            return z0 + (z1 - z0) * t
    return TOP[0][1] if y < TOP[0][0] else TOP[-1][1]


def hw_at(y):
    """Colturile tesite in plan: botul si coada sunt mai inguste."""
    ay = abs(y)
    if ay <= Y_CH:
        return HW
    return HW - 0.10 * (ay - Y_CH) / (Y_TAIL - Y_CH)


def zb_at(y):
    ay = abs(y)
    if ay <= Y_CH:
        return ZB
    return ZB + 0.07 * (ay - Y_CH) / (Y_TAIL - Y_CH)


def arch_z(y):
    """Muchia de jos a flancului: trapez in jurul fiecarei roti."""
    foot = ZB + 0.06
    za = foot
    for y0 in (Y_FRONT, Y_REAR):
        dy = abs(y - y0)
        if dy <= ARCH_FLAT:
            za = max(za, ARCH_TOP)
        elif dy < ARCH_FOOT:
            t = (dy - ARCH_FLAT) / (ARCH_FOOT - ARCH_FLAT)
            za = max(za, ARCH_TOP + (foot - ARCH_TOP) * t)
    return za


def _outer_right(y):
    """Conturul exterior din dreapta (+X), de sus in jos, fara puntea de sus."""
    hw, z = hw_at(y), zt(y)
    za = arch_z(y)
    zb = zb_at(y)
    x2 = min(0.60, hw - 0.20)
    # sub cuta usii flancul se tesesc spre prag; in arc tesitura ramane sub buza aripii
    return [(hw - SH_IN, z), (hw, z - SH_DZ), (hw, max(za + 0.04, Z_DOOR)),
            (hw - 0.05, za), (x2, za), (x2, zb)]


def solid_sec(y):
    return (y, mirror_poly(_outer_right(y)))


def cab_sec(y):
    hw, z = hw_at(y), zt(y)
    right = [(hw - CAB_WALL, z)] + _outer_right(y)
    poly = right + [(-x, zz) for x, zz in reversed(right)]
    poly += [(-(hw - CAB_WALL + 0.02), ZF), (hw - CAB_WALL + 0.02, ZF)]
    return (y, poly)


def _arch_ys(lo, hi):
    ys = set()
    for y0 in (Y_FRONT, Y_REAR):
        for d in (-ARCH_FOOT, -ARCH_FLAT, ARCH_FLAT, ARCH_FOOT):
            y = round(y0 + d, 4)
            if lo < y < hi:
                ys.add(y)
    return ys


def shell(b):
    # bot plin, cabina in U (1 cm suprapusa in ambele capete), coada plina
    front = {Y_NOSE, -Y_CH, CAB_Y0} | _arch_ys(Y_NOSE, CAB_Y0)
    loft(b, [solid_sec(y) for y in sorted(front)], PAINT)
    cab = {CAB_Y0 - 0.01, CAB_Y1 + 0.01} | _arch_ys(CAB_Y0 - 0.01, CAB_Y1 + 0.01)
    loft(b, [cab_sec(y) for y in sorted(cab)], PAINT)
    rear = {CAB_Y1, Y_CH, Y_TAIL} | _arch_ys(CAB_Y1, Y_TAIL)
    loft(b, [solid_sec(y) for y in sorted(rear)], PAINT)


def flares(b):
    """Aripa = banda in jurul arcului trapez: buza iese FLARE_OUT peste flanc,
    fata ei exterioara e verticala, apoi o tesitura o duce inapoi in flanc."""
    foot = ZB + 0.07
    for y0 in (Y_FRONT, Y_REAR):
        # muchia interioara (buza) si cea exterioara (pe flanc), in (dy, z)
        inner = [(-ARCH_FOOT, foot), (-ARCH_FLAT, ARCH_TOP),
                 (ARCH_FLAT, ARCH_TOP), (ARCH_FOOT, foot)]
        top = min(ARCH_TOP + FLARE_BAND, zt(y0) - SH_DZ - 0.01)
        w = FLARE_BAND * 1.15
        outer = [(-ARCH_FOOT - 0.08, foot), (-ARCH_FLAT - w * 0.55, top),
                 (ARCH_FLAT + w * 0.55, top), (ARCH_FOOT + 0.08, foot)]
        for sx in (-1, 1):
            x_lip = sx * (HW + FLARE_OUT)
            x_in = sx * (HW - 0.02)
            rings = []
            for (dyi, zi), (dyo, zo) in zip(inner, outer):
                mid = (dyi + 0.55 * (dyo - dyi), zi + 0.55 * (zo - zi))
                rings.append([
                    b.bm.verts.new((x_lip, y0 + dyi, zi)),        # buza, jos
                    b.bm.verts.new((x_lip, y0 + mid[0], mid[1])),  # buza, sus
                    b.bm.verts.new((x_in, y0 + dyo, zo)),          # in flanc
                    b.bm.verts.new((x_in, y0 + dyi, zi)),          # ascuns
                ])
            verts = [v for r in rings for v in r]
            for lo, hi in zip(rings, rings[1:]):
                for i in range(4):
                    j = (i + 1) % 4
                    b.bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
            b.bm.faces.new(tuple(reversed(rings[0])))
            b.bm.faces.new(tuple(rings[-1]))
            b._tag(verts, PAINT)


def sills(b):
    y0 = Y_FRONT + ARCH_FOOT + 0.10
    y1 = Y_REAR - ARCH_FOOT - 0.10
    for sx in (-1, 1):
        # prag retras sub cuta usii (nu iese peste flanc)
        b.box((sx * (HW - 0.09), (y0 + y1) * 0.5, 0.36), (0.14, y1 - y0, 0.18), DARK)


def bumpers(b):
    """Bare negre groase care imbraca colturile pana spre roti."""
    # bara din spate inalta (0.66): cheia jocului (car.gd `_build_toys`) se
    # monteaza pe cea mai din spate suprafata la 0.64 m si +-30% din latime;
    # cu bara joasa nimerea stopul stang si il acoperea
    for s, zb, zt_ in ((-1, 0.27, 0.54), (1, 0.27, 0.66)):
        sts = []
        for d, hw in ((1.90, 0.80), (1.85, 0.93), (1.76, 0.97), (1.60, 0.97)):
            sts.append((s * d, mirror_poly([(hw - 0.09, zt_), (hw, zt_ - 0.07),
                                            (hw, zb + 0.06), (hw - 0.07, zb)])))
        sts.sort(key=lambda st: st[0])
        loft(b, sts, DARK)


def stripes(b):
    """Doua dungi albe: peste capota, pe tesitura botului, in jos pe bot;
    la fel pe puntea din spate si pe coada."""
    for x0, x1 in ((STRIPE_X[0], STRIPE_X[1]), (-STRIPE_X[1], -STRIPE_X[0])):
        def sec(y):
            z = zt(y)
            return (y, [(x1, z + 0.012), (x0, z + 0.012), (x0, z - 0.012), (x1, z - 0.012)])
        loft(b, [sec(y) for y in (Y_NOSE, -Y_CH, CAB_Y0 + 0.02)], STRIPE)
        loft(b, [sec(y) for y in (CAB_Y1 + 0.02, Y_CH, Y_TAIL)], STRIPE)
        xc, w = (x0 + x1) * 0.5, x1 - x0
        # pe bot: de la muchia de sus pana la banda neagra a farurilor
        b.box((xc, Y_NOSE - 0.006, (0.77 + 0.872) * 0.5), (w, 0.014, 0.872 - 0.77), STRIPE)
        # pe coada: pana la bara
        b.box((xc, Y_TAIL + 0.006, (0.66 + 0.912) * 0.5), (w, 0.014, 0.912 - 0.66), STRIPE)


def nose(b):
    # banda neagra a farurilor, cat botul
    b.box((0.0, Y_NOSE - 0.012, 0.66), (1.50, 0.03, 0.22), DARK)
    for sx in (-1, 1):
        lamp_head((sx * 0.50, Y_NOSE - 0.03, 0.665), (0.32, 0.03, 0.15))


def tail(b):
    for sx in (-1, 1):
        b.box((sx * 0.54, Y_TAIL + 0.012, 0.785), (0.42, 0.03, 0.21), DARK)
        lamp_tail((sx * 0.54, Y_TAIL + 0.03, 0.785), (0.34, 0.03, 0.14))


def checker(b):
    """Doua randuri de patrate negre pe usa, sub umar, dupa roata din fata."""
    sq = 0.10
    ytop = Y_FRONT + ARCH_FOOT + FLARE_BAND * 1.15 + 0.06
    ztop = zt(0.0) - SH_DZ - 0.04
    for sx in (-1, 1):
        for row in range(2):
            for col in range(8):
                if (row + col) % 2:
                    continue
                y = ytop + sq * (col + 0.5)
                z = ztop - sq * (row + 0.5)
                b.box((sx * (HW + 0.006), y, z), (0.02, sq, sq), DARK)


def cab(b):
    # bord negru sub buza capotei
    b.box((0.0, CAB_Y0 + 0.07, 0.95), (2 * (HW - CAB_WALL), 0.14, 0.20), DARK)
    # bancheta + spatar inalt
    w = 2 * (HW - CAB_WALL) - 0.02
    b.box((0.0, 0.14, 0.555), (w, 0.80, 0.21), SEAT_SLOT)
    b.box((0.0, 0.54, 0.92), (w, 0.14, 0.62), SEAT_SLOT, rotation=rx(-8.0))
    x, y, z = SEAT
    steering_wheel(b, SEAT, col_base=(x, CAB_Y0 + 0.12, 0.98))


def _prism_xz(b, outline, y, depth, slot):
    """Prisma dintr-un contur concav in XZ, extrudata pe Y, capete triangulate."""
    half = depth * 0.5
    back = [b.bm.verts.new((x, y - half, z)) for x, z in outline]
    front = [b.bm.verts.new((x, y + half, z)) for x, z in outline]
    n = len(outline)
    caps = [b.bm.faces.new(tuple(front)), b.bm.faces.new(tuple(reversed(back)))]
    for i in range(n):
        j = (i + 1) % n
        b.bm.faces.new((back[i], back[j], front[j], front[i]))
    bmesh.ops.triangulate(b.bm, faces=caps, quad_method="BEAUTY", ngon_method="BEAUTY")
    return b._tag(front + back, slot)


def hoop(b):
    """Arc lat si plat, montanti putin aplecati spre interior, colturi tesite;
    firma galbena cu doua randuri de carouri pe fete (fara text)."""
    z0 = zt(HOOP_Y) - 0.06
    outer = [(0.84, z0), (0.74, 1.76), (0.60, 1.90),
             (-0.60, 1.90), (-0.74, 1.76), (-0.84, z0)]
    inner = [(-0.66, z0), (-0.575, 1.66), (-0.51, 1.72),
             (0.51, 1.72), (0.575, 1.66), (0.66, z0)]
    _prism_xz(b, outer + inner, HOOP_Y, HOOP_D, DARK)
    # talpa neagra si cutia firmei
    b.box((0.0, HOOP_Y, 1.92), (0.70, 0.26, 0.04), DARK)
    b.box((0.0, HOOP_Y, 2.03), (0.64, 0.24, 0.18), PAINT)
    sq = 0.05
    for sy in (-1, 1):
        for row in range(2):
            for col in range(10):
                if (row + col) % 2:
                    continue
                x = -0.25 + sq * (col + 0.5)
                b.box((x, HOOP_Y + sy * 0.122, 1.99 - sq * row), (sq, 0.01, sq), DARK)


def taxi(b):
    shell(b)
    flares(b)
    sills(b)
    bumpers(b)
    stripes(b)
    nose(b)
    tail(b)
    checker(b)
    cab(b)
    hoop(b)


def die_cast_wheel(radius, width):
    """Anvelopa rotunjita + janta gri adanca + butuc negru."""
    base = toy_wheel_fn(radius, width, hub_frac=0.62)

    def build(b):
        base(b)
        b.cylinder((0.0, 0.0, 0.0), radius * 0.20, width * 0.96, DARK, segments=10, axis="X")
    return build


if __name__ == "__main__":
    clear_built()
    objs = export_vehicle(
        "Cab", taxi,
        dict(radius=WHEEL_R, width=WHEEL_W, half_track=HALF_TRACK,
             y_front=Y_FRONT, y_rear=Y_REAR,
             wheel_factory=die_cast_wheel, wheel_bevel=0.0),
        "vehicles/taxi_b.glb", SEAT, bevel=0.03, bevel_angle=30.0)

    preview_sheet("taxi_b", objs, SEAT, shirt=TROPICAL_GREEN, length=3.96)
    # spatele conteaza cat fata: 3/4 spate si vederea camerei de urmarire
    g = dict(globals())
    exec(open(os.path.join(HERE_PARTS, "preview.py")).read(), g)
    out_dir = os.path.join(PROJECT, "snapshots", "garaj_v2")
    driver = preview_driver(TROPICAL_GREEN)
    seat_driver(driver, SEAT)
    g["shot"](objs + driver, os.path.join(out_dir, "taxi_b_rear.png"),
              azimuth=128.0, elevation=16.0, margin=1.3)
    g["shot"](objs + driver, os.path.join(out_dir, "taxi_b_chase.png"),
              azimuth=180.0, elevation=12.0, margin=1.6, driver=True)
