"""Cappadocia — GROTA v2: kit de perete fatetat cu straturi orizontale (F3 pilot).

Brief: docs/asset_briefs/cappadocia_grota_v2.md. Tinta: ref_chatgpt.png din
docs/asset_briefs/img/capp_grota_v2/ — piatra low-poly fatetata si rotunjita,
benzi orizontale de culoare (portocaliu cald / brun-roscat), bolta care
continua dungile, nise arcuite, bolovani fatetati.

  cappadocia/grota/cave_wall_bay.glb        perete plin, 4 m (+0.15 suprapunere)
  cappadocia/grota/cave_wall_niche.glb      acelasi perete, cu nisa arcuita
  cappadocia/grota/cave_vault_haunch.glb    jumatate de bolta (se scaleaza pe Z)
  cappadocia/grota/cave_wall_block.glb      bloc de inchidere 4 x 4 x 2 m
  cappadocia/grota/cave_boulder_a/b/c.glb   bolovani fatetati 0.5 / 0.9 / 1.3 m
  cappadocia/grota/cave_pot.glb             ulcior cu banda zigzag
  cappadocia/grota/cave_timber_lintel.glb   grinda peste poarta cu roata
  cappadocia/grota/cave_wall_tall_*.glb     peretii salilor (11.4 m)
  cappadocia/grota/cave_vault_hall.glb      bolta salii (creasta 15.2)
  cappadocia/grota/cave_pillar_hall.glb     stalpul salii, in locul coloanelor
  cappadocia/grota/cave_rib_hall.glb        nervura pe bolta, in locul arcadelor
  cappadocia/grota/cave_portal_half.glb     peretele de deasupra gurii tubului
  cappadocia/grota/cave_slab.glb            placa de roca in cutia lui hall_alcove

Conventia de axe (brief §3) e in spatiul JOCULUI: X de-a lungul drumului, Y sus,
+Z spre axul drumului. Aici totul se scrie prin `P(x, y, z)`, care o traduce in
Blender (x, -z, y): exportatorul glTF face (x, y, z) -> (x, z, -y), deci un
punct scris cu P iese in GLB exact la (x, y, z). Originea NU se recentreaza la
pereti/bolta/bloc: e piciorul fetei, la cota drumului, in mijlocul modulului.

**Benzile sunt CULOARE, nu volum** (lectia uchisar_castle). Nu se taie cu
bisect dupa constructie: grila fetei e construita cu RANDURI exact pe marginile
de banda (Y = B_k + unda_k(X)), deci fiecare triunghi sta intreg intr-o banda si
muchia dintre benzi e o polilinie curata, fara dinti. Unda are perioada fix 4 m
(latimea modulului), deci doi pereti vecini si bolta de deasupra (aceeasi
functie, aceeasi cota absoluta Y) continua aceleasi dungi.

**Fatete dure**: fara bevel, fara shade smooth; tenta de +-8% per fateta e in
vertex color pe colt (domeniu CORNER), peste AO-ul copt pe varf. Fara nicio
granulatie/zgomot (decizia din 17 nov 2026): detaliul e forma + slot + tenta.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_cappadocia_grota.py
"""

import math
import bmesh
import bpy
from mathutils import Vector

OUT = "cappadocia/grota/"
PERIOD = 4.0          # modulul de perete; unda benzilor se repeta exact la 4 m
HALF = 2.15           # 2.0 + 0.15 suprapunere pe fiecare parte
WALL_Y0, WALL_Y1 = -1.0, 5.2
WALL_TOP = [WALL_Y1]          # mutabil: build_wall(..., y1=) il seteaza
WALL_Y1_TALL = 11.4           # peretele salilor: doua etaje de tub
VAULT_DY_HALL = 6.2           # bolta salii = bolta tubului ridicata cu atat
WALL_BACK = -2.0

LIGHT = SAND_SHADOW   # 2  #955F28 banda deschisa, portocaliu cald
DARK = ROCK_DARK      # 4  #774C23 banda inchisa, brun-roscat
ACCENT = RUST         # 10 #92461E banda subtire, rara
POT_BODY = TILE_TERRACOTTA   # 23
POT_PAINT = VOLCANIC_BLACK   # 20
TIMBER = WOOD                # 9
TIMBER_END = LOG_DARK        # 28

# --- Straturile -----------------------------------------------------------
# Cotele nominale ale marginilor de banda (Y absolut in spatiul piesei) si
# slotul fiecarui interval (unul in plus fata de margini). Sus benzile se
# subtiaza: pe tavanul aproape orizontal o banda de 0.45 m in Y se intinde pe
# metri, si referinta are mai multe dungi pe tavan, nu una lata.
# Nicio margine nu sta la mai putin de 0.16 m de capetele pieselor (-1.0, 0.0,
# 4.0, 4.6, 5.2) ca toate coloanele unei piese sa aiba aceleasi randuri.
BOUNDS = [-0.55, 0.40, 1.15, 2.30, 2.62, 3.35, 4.25, 4.95, 5.85, 6.55,
          7.15, 7.70, 8.20, 8.65,
          # salile (runda 4): peretele inalt (-1..11.4) si bolta salii (baza
          # 10.8, creasta 15.2). Toate peste 9.15: piesele tubului (bolta pana
          # la 9.0) raman neschimbate. Niciuna la <0.16 de 10.8 / 11.4 / 15.05.
          9.35, 10.00, 10.55, 11.75, 12.40, 13.00, 13.55, 14.05, 14.50]
BAND_SLOTS = [DARK, LIGHT, DARK, LIGHT, ACCENT, DARK, LIGHT, DARK, LIGHT, DARK,
              LIGHT, DARK, LIGHT, DARK, LIGHT,
              DARK, LIGHT, DARK, LIGHT, DARK, LIGHT, DARK, LIGHT, DARK]
assert len(BAND_SLOTS) == len(BOUNDS) + 1
WAVE_A1, WAVE_A2 = 0.10, 0.05      # amplitudine totala ~0.15 m (brief §2)
WAVE_MAX = WAVE_A1 + WAVE_A2
# fazele vecine difera putin, ca benzile sa nu se strangă una in alta; banda de
# accent (marginile 3 si 4) are aceeasi faza sus si jos: o panglica de grosime
# constanta
PH1 = [0.0, 0.5, 0.9, 1.3, 1.3, 1.8, 2.3, 2.7, 3.2, 3.6, 4.1, 4.5, 5.0, 5.4,
       5.9, 0.3, 0.8, 1.2, 1.7, 2.2, 2.6, 3.1, 3.5]
PH2 = [1.0, 1.6, 2.1, 2.5, 2.5, 3.1, 3.5, 4.2, 4.6, 5.2, 5.7, 6.1, 0.4, 0.9,
       1.5, 2.0, 2.6, 3.0, 3.6, 4.1, 4.7, 5.1, 5.8]


def wave(k, x):
    a = 2.0 * math.pi * x / PERIOD
    return WAVE_A1 * math.sin(a + PH1[k]) + WAVE_A2 * math.sin(2.0 * a + PH2[k])


def bound_y(k, x):
    return BOUNDS[k] + wave(k, x)


def slot_of_interval(y_nominal_mid):
    return BAND_SLOTS[sum(1 for b in BOUNDS if b < y_nominal_mid)]


def band_pos(x, y):
    """Pozitia relativa (0..1) a lui y in banda lui, cu marginile undulate."""
    lo, hi = -10.0, 20.0
    for k in range(len(BOUNDS)):
        by = bound_y(k, x)
        if by <= y:
            lo = by
        else:
            hi = by
            break
    if lo < -5.0 or hi > 15.0:
        return 0.5
    return (y - lo) / max(hi - lo, 1e-6)


# Cat iese fiecare MARGINE de banda pe stalp (* masa stalpului): straturile nu
# mai sunt extrudate drept, ci stivuite, fiecare iesind putin altfel — ca in
# referinta. O valoare per margine, deci aceeasi la orice coloana si la orice
# modul: continuitatea intre vecini ramane.
LEDGE = [0.00, 0.10, -0.06, 0.12, 0.12, -0.08, 0.09, -0.05, 0.06, 0.0, 0.0,
         0.0, 0.0, 0.0,
         0.08, -0.05, 0.10, -0.06, 0.07, 0.0, 0.0, 0.0, 0.0]


def ledge_at(x, y):
    lo_k, hi_k, lo, hi = None, None, -10.0, 20.0
    for k in range(len(BOUNDS)):
        by = bound_y(k, x)
        if by <= y:
            lo_k, lo = k, by
        else:
            hi_k, hi = k, by
            break
    a = LEDGE[lo_k] if lo_k is not None else 0.0
    b = LEDGE[hi_k] if hi_k is not None else 0.0
    if lo_k is None or hi_k is None:
        return a if lo_k is not None else b
    return lerp(a, b, (y - lo) / max(hi - lo, 1e-6))


def P(x, y, z):
    """Spatiul jocului (X drum, Y sus, +Z spre ax) -> Blender."""
    return Vector((x, -z, y))


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


# --- Randurile: margini de banda + randuri intermediare -------------------

def row_plan(y0, y1, step, min2=0.85):
    """Descriptorii de rand, COMUNI tuturor coloanelor unei piese.

    ('fix', y) | ('bnd', k) | ('mid', j_lo, j_hi, i, n). Randurile 'mid' se
    asaza intre doua randuri-ancora (fix sau bnd) la fractia (i + jitter) / n,
    calculata per varf, deci urmaresc unda marginilor.
    """
    ks = []
    for k, b in enumerate(BOUNDS):
        inside = y0 < b < y1
        if inside:
            assert b - WAVE_MAX - 0.01 > y0 and b + WAVE_MAX + 0.01 < y1, \
                "margine %d prea aproape de capatul piesei (%s..%s)" % (k, y0, y1)
            ks.append(k)
        else:
            assert b + WAVE_MAX < y0 or b - WAVE_MAX > y1, \
                "margine %d incaleca capatul piesei" % k
    anchors = [("fix", y0)] + [("bnd", k) for k in ks] + [("fix", y1)]
    nominal = [y0] + [BOUNDS[k] for k in ks] + [y1]
    return expand_plan(anchors, nominal, step,
                       lambda j: slot_of_interval((nominal[j] + nominal[j + 1]) * 0.5),
                       min2)


def expand_plan(anchors, nominal, step, slot_fn, min2=None):
    """Ancorele + randurile intermediare dintre ele. Un rand 'mid' poarta
    indicii ancorelor de jos si de sus si fractia i / n."""
    plan, slots = [], []
    for j in range(len(anchors) - 1):
        span = nominal[j + 1] - nominal[j]
        # doua intervale pe banda lata (rand de mijloc = rulada); benzile
        # inguste raman un singur plan — fatete mari (runda 2)
        n = max(2 if (min2 is not None and span > min2) else 1,
                int(round(span / step)))
        # Runda 3: cate un rand la EDGE_W de fiecare margine de banda, ca
        # gradientul de ton sa stea intr-o fasie ingusta, iar mijlocul benzii
        # sa ramana tonul ei curat (fara ele trecerea lua toata banda).
        # (fractie, numitor): randurile vechi isi pastreaza jitter-ul (0.25/n),
        # cele de margine stau fix (numitor mare = jitter neglijabil)
        fr = [(i / n, float(n)) for i in range(1, n)]
        if span > 2.6 * EDGE_W:
            if anchors[j][0] == "bnd":
                fr.append((EDGE_W / span, 1000.0))
            if anchors[j + 1][0] == "bnd":
                fr.append((1.0 - EDGE_W / span, 1000.0))
        fr.sort()
        keep = []
        for f in fr:
            if not keep or f[0] - keep[-1][0] > 0.35 * EDGE_W / span:
                keep.append(f)
        m = len(keep) + 1
        lo = len(plan)
        plan.append(anchors[j])
        for f, den in keep:
            plan.append(("mid", lo, lo + m, f * den, den))
        slots += [slot_fn(j)] * m
    plan.append(anchors[-1])
    assert len(slots) == len(plan) - 1
    return plan, slots


def anchor_y(d, x):
    return d[1] if d[0] == "fix" else bound_y(d[1], x)


# --- Fata in relief: stalpi si retrageri, din plane mari -------------------
#
# Runda 2 (capturile din joc, joc_r1_*.png): grila deasa cu jitter citea
# "hartie mototolita". Acum fata e o lista scurta de COLOANE (x, z la mijlocul
# inaltimii): fiecare coloana e o muchie verticala lunga, iar intre doua coloane
# sta un plan mare (0.6-0.9 m lat). Relieful vine din profilul coloanelor, nu din
# zgomot de varfuri. Ritmul referintei: mase rotunjite (stalpi) cu retrageri
# adanci intre ele. Pe modulul de 4 m creasta stalpului cade pe ROST (+-2.0), deci
# doi vecini fac impreuna un stalp intreg, iar retragerea (si nisa) sta la mijloc.

Z_REST = -0.10                 # cota spre care se strange fata sus (sub bolta)
WALL_ZMIN, WALL_ZMAX = -0.40, 0.90

BAY_COLS = [(-2.0, 0.90), (-1.2, 0.70), (-0.45, 0.05), (0.15, -0.40),
            (0.75, 0.10), (1.35, 0.72), (2.0, 0.90)]
NICHE_COLS = [(-2.0, 0.90), (-1.45, 0.64), (-1.10, -0.12), (-0.40, -0.25),
              (0.40, -0.25), (1.10, -0.12), (1.45, 0.64), (2.0, 0.90)]
BLOCK_COLS = [(-2.0, 0.02), (-1.0, 0.20), (0.1, 0.28), (1.05, 0.16), (2.0, 0.0)]


def interp_cols(cols, x):
    if x <= cols[0][0]:
        return cols[0][1]
    for (x0, z0), (x1, z1) in zip(cols, cols[1:]):
        if x <= x1:
            return lerp(z0, z1, (x - x0) / (x1 - x0))
    return cols[-1][1]


def wall_col_z(zmid, x, y):
    """Z-ul fetei la o coloana, pe inaltime.

    Stalpii (zmid peste Z_REST) se retrag lin de la 3.5 m spre Z_REST la 5.2,
    unde bolta ii acopera; retragerile se umplu mai repede (pana la 4.3 m), ca
    piciorul ascuns al boltii (Z -0.4 la 4.6, scalat de generator) sa ramana in
    spatele peretelui oricat de ingusta e bolta. Plus talpa jos si rulada pe
    banda, mai puternica pe stalp decat in retragere.
    """
    d = zmid - Z_REST
    top = WALL_TOP[0]           # 5.2 la peretele tubului, 11.4 la cel inalt
    if d >= 0.0:
        a = 1.0 - smooth((y - (top - 1.7)) / 1.7)
    else:
        a = 1.0 - smooth((y - (top - 1.9)) / 1.0)
    foot = 0.08 * (1.0 - smooth((y - 0.25) / 0.35))
    mass = max(0.25, min(1.0, d))
    roll = 0.15 * mass * math.sin(math.pi * band_pos(x, y)) \
        * (1.0 - smooth((y - (top - 0.9)) / 0.8))
    ledge = ledge_at(x, y) * max(0.0, min(1.0, d)) * a
    return Z_REST + d * a + foot + roll + ledge


def block_col_z(zmid, x, y):
    roll = 0.10 * math.sin(math.pi * band_pos(x, y)) * smooth(y / 0.3) \
        * smooth((4.0 - y) / 0.3)
    return zmid + roll


def make_zfun(cols, col_z):
    return lambda x, y: col_z(interp_cols(cols, x), x, y)


def face_slab(b, cols, y0, y1, col_z, back, rand, edge_x=None, tuck=0.0,
              accent_cols=None, min2=0.85, step=0.9, zmin=WALL_ZMIN,
              zmax=WALL_ZMAX, top_rest=False):
    """Placa cu fata in relief (spre +Z) si spate plan la `back`, inchisa.

    cols: [(x, zmid)]. Coloanele de capat ale listei sunt rostul (fara jitter);
    cu `edge_x` se adauga fasiile de suprapunere pana la +-edge_x, trase
    inapoi cu `tuck` — fiecare fasie sta ASCUNSA in spatele vecinului (fara ea,
    latura de inchidere iesea ca o aschie neagra). Coloanele interioare
    serpuiesc putin pe verticala, ca stalpii sa nu iasa extrudati.
    accent_cols: indicii de QUAD (coloana) pe care banda de accent ramane
    RUST; in rest devine banda inchisa — accentul e intrerupt si rar.
    """
    plan, slots = row_plan(y0, y1, step, min2)
    xs = [c[0] for c in cols]
    zm = [c[1] for c in cols]
    if edge_x:
        xs = [-edge_x] + xs + [edge_x]
        zm = [None] + zm + [None]
    nc, nr = len(xs), len(plan)
    first_seam, last_seam = (1, nc - 2) if edge_x else (0, nc - 1)
    grid = [[None] * nr for _ in range(nc)]
    for c in range(nc):
        edge = edge_x and c in (0, nc - 1)
        fixed = edge or c in (first_seam, last_seam)
        ph = 1.7 * c + 0.4
        xv = [None] * nr
        ys = [None] * nr
        for r, d in enumerate(plan):
            if fixed:
                xv[r] = xs[c]
            else:
                # serpuirea depinde de randul NOMINAL, ca muchiile sa ramana lungi
                xv[r] = xs[c] + 0.10 * math.sin(1.1 * r + ph) + (rand() - 0.5) * 0.06
        for r, d in enumerate(plan):
            if d[0] != "mid":
                ys[r] = anchor_y(d, xv[r])
        for r, d in enumerate(plan):
            if d[0] == "mid":
                lo = anchor_y(plan[d[1]], xv[r])
                hi = anchor_y(plan[d[2]], xv[r])
                ys[r] = lo + (hi - lo) * (d[3] + (rand() - 0.5) * 0.25) / d[4]
        for r in range(nr):
            x, y = xv[r], ys[r]
            if edge:
                sc = first_seam if c == 0 else last_seam
                z = col_z(zm[sc], xs[sc], y)
            else:
                z = col_z(zm[c], x, y)
                if not fixed:
                    z += (rand() - 0.5) * 0.04
            z = max(zmin, min(zmax, z))
            if top_rest and r == nr - 1:
                z = Z_REST
            if edge:
                z -= tuck
            grid[c][r] = b.bm.verts.new(P(x, y, z))
    grp = b.bm.faces.layers.int.get("grp") or b.bm.faces.layers.int.new("grp")
    for c in range(nc - 1):
        for r in range(nr - 1):
            v00, v10 = grid[c][r], grid[c + 1][r]
            v01, v11 = grid[c][r + 1], grid[c + 1][r + 1]
            # diagonala mai scurta: quad-ul ramane cat mai aproape de un plan
            if (v00.co - v11.co).length <= (v10.co - v01.co).length:
                tris = ((v00, v10, v11), (v00, v11, v01))
            else:
                tris = ((v00, v10, v01), (v10, v11, v01))
            sl = slots[r]
            if sl == ACCENT and (accent_cols is None or c not in accent_cols):
                sl = DARK
            for t in tris:
                f = b.bm.faces.new(t)
                f[b.slot] = sl
                f[grp] = 1 + c * 1000 + r
    # inchiderea: spate, laturi, capace — toate pe banda inchisa (nu se vad)
    xl, xr = xs[0], xs[-1]
    bl0 = b.bm.verts.new(P(xl, y0, back))
    br0 = b.bm.verts.new(P(xr, y0, back))
    bl1 = b.bm.verts.new(P(xl, y1, back))
    br1 = b.bm.verts.new(P(xr, y1, back))
    closing = [b.bm.faces.new((bl0, br0, br1, bl1)),
               b.bm.faces.new([grid[0][r] for r in range(nr)] + [bl1, bl0]),
               b.bm.faces.new([grid[nc - 1][r] for r in range(nr)] + [br1, br0]),
               b.bm.faces.new([grid[c][nr - 1] for c in range(nc)] + [br1, bl1]),
               b.bm.faces.new([grid[c][0] for c in range(nc)] + [br0, bl0])]
    for f in closing:
        f[b.slot] = DARK
    return grid


def triangulate(b):
    ngons = [f for f in b.bm.faces if len(f.verts) > 3]
    if ngons:
        bmesh.ops.triangulate(b.bm, faces=ngons, quad_method="BEAUTY",
                              ngon_method="BEAUTY")


# --- Piesele ---------------------------------------------------------------

TUCK = 0.20
# nisa runda 2 (cerinta coordonatorului): deschidere 1.9, arc rotund pana la
# 2.7, adancime 1.1 de la fata, prag plat la 0.55
NICHE_W, NICHE_SILL, NICHE_TOP, NICHE_DEPTH = 1.9, 0.55, 2.7, 1.1
# accentul RUST: doar pe doua plane din stalpul stang al peretelui plin; nisa
# si blocul nu-l au deloc. Generatorul amesteca modulele, deci pe culoar iese
# o dunga rosie scurta, din loc in loc, nu o linie continua.
BAY_ACCENT = {1, 2}


def build_wall(name, cols, seed, accent=None, y1=WALL_Y1):
    WALL_TOP[0] = y1
    b = Builder()
    rand = _lcg(seed)
    face_slab(b, cols, WALL_Y0, y1, wall_col_z, WALL_BACK, rand,
              edge_x=HALF, tuck=TUCK, accent_cols=accent, top_rest=True)
    triangulate(b)
    return b.to_object(name), make_zfun(cols, wall_col_z)


def niche_outline(scale_x=1.0, scale_y=1.0, seg=8):
    """Conturul nisei in (x, y): prag plat, ancadramente, arc semicircular."""
    r = NICHE_W * 0.5
    spring = NICHE_TOP - r
    pts = [(-r, NICHE_SILL), (r, NICHE_SILL), (r, spring)]
    for k in range(1, seg):
        a = math.pi * k / seg
        pts.append((r * math.cos(a), spring + r * math.sin(a)))
    pts.append((-r, spring))
    return [(x * scale_x, NICHE_SILL + (y - NICHE_SILL) * scale_y) for x, y in pts]


def build_niche_cutter(zf):
    out = niche_outline()
    zs = [zf(x, y) for x, y in out]
    z_ref = sum(zs) / len(zs)
    z_mouth = min(zs) - 0.06
    z_back = z_ref - NICHE_DEPTH
    back = niche_outline(0.82, 0.88)
    rand = _lcg(4711)
    b = Builder()
    ring_a = [b.bm.verts.new(P(x, y, 1.2)) for x, y in out]
    ring_b = [b.bm.verts.new(P(x, y, z_mouth)) for x, y in out]
    ring_c = []
    for i, (x, y) in enumerate(back):
        dz = 0.0 if i < 2 else (rand() - 0.5) * 0.10
        dx = 0.0 if i < 2 else (rand() - 0.5) * 0.06
        ring_c.append(b.bm.verts.new(P(x + dx, y, z_back + dz)))
    n = len(out)
    for ra, rb in ((ring_a, ring_b), (ring_b, ring_c)):
        for i in range(n):
            j = (i + 1) % n
            f = b.bm.faces.new((ra[i], ra[j], rb[j], rb[i]))
            f[b.slot] = DARK
    for ring in (ring_a, ring_c):
        f = b.bm.faces.new(ring)
        f[b.slot] = DARK
    triangulate(b)
    return b.to_object("NicheCutter"), z_ref, z_back


def boolean_cut(obj, cutter, solver="EXACT"):
    mod = obj.modifiers.new("Niche", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = solver
    mod.object = cutter
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.view_layer.objects:
        o.select_set(o is obj)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(me)
    bm.free()


# Profilul boltii in (Z, Y): Bezier cubic de la piciorul ascuns (Z -0.4, Y 4.6)
# la creasta (Z 6.0, Y 9.0, tangenta orizontala), apoi prelungirea pana la Z 6.4.
# Prelungirea URCA usor (+0.10 m): cele doua jumatati se suprapun 0.4 m si, cu
# creasta perfect orizontala, s-ar fi suprapus coplanar (z-fighting). Asa, de
# fiecare parte a axului jumatatea "proprie" e dedesubt, deci vizibila, iar
# rostul cade exact pe ax.
VAULT_P = [(-0.40, 4.60), (0.55, 5.40), (2.40, 9.00), (6.00, 9.00)]
VAULT_EXT = (6.40, 9.10)
VAULT_T = 1.2
VAULT_COLS = [(-2.0, -0.35), (-1.0, -0.15), (0.15, 0.10), (1.05, -0.15),
              (2.0, -0.35)]


def _bez(t):
    (z0, y0), (z1, y1), (z2, y2), (z3, y3) = VAULT_P
    u = 1.0 - t
    return (u ** 3 * z0 + 3 * u * u * t * z1 + 3 * u * t * t * z2 + t ** 3 * z3,
            u ** 3 * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t ** 3 * y3)


def vault_table(n=600):
    pts = [_bez(i / n) for i in range(n + 1)]
    crest_i = len(pts) - 1
    zc, yc = pts[-1]
    for i in range(1, 21):
        t = i / 20.0
        pts.append((lerp(zc, VAULT_EXT[0], t), lerp(yc, VAULT_EXT[1], t)))
    s = [0.0]
    for i in range(1, len(pts)):
        s.append(s[-1] + math.hypot(pts[i][0] - pts[i - 1][0],
                                    pts[i][1] - pts[i - 1][1]))
    return pts, s, crest_i


def vault_eval(tab, sv):
    pts, s, _ = tab
    sv = max(0.0, min(s[-1], sv))
    lo, hi = 0, len(s) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if s[mid] <= sv:
            lo = mid
        else:
            hi = mid
    t = (sv - s[lo]) / max(s[hi] - s[lo], 1e-9)
    z = lerp(pts[lo][0], pts[hi][0], t)
    y = lerp(pts[lo][1], pts[hi][1], t)
    dz, dy = pts[hi][0] - pts[lo][0], pts[hi][1] - pts[lo][1]
    ln = math.hypot(dz, dy) or 1.0
    # normala spre exterior (in spate / in sus), tangenta rotita
    return z, y, (-dy / ln, dz / ln)


def vault_s_at_y(tab, y_target):
    pts, s, crest_i = tab
    lo, hi = 0, crest_i
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if pts[mid][1] <= y_target:
            lo = mid
        else:
            hi = mid
    t = (y_target - pts[lo][1]) / max(pts[hi][1] - pts[lo][1], 1e-9)
    return lerp(s[lo], s[hi], t)


def build_vault(seed=31, dy=0.0, name="Cave_Vault_Haunch"):
    """Bolta tubului; cu `dy` aceeasi bolta ridicata (bolta salii), cu benzile
    tot pe cota absoluta, deci continuate din peretele inalt."""
    global VAULT_P, VAULT_EXT
    saved = (VAULT_P, VAULT_EXT)
    VAULT_P = [(z, y + dy) for z, y in VAULT_P]
    VAULT_EXT = (VAULT_EXT[0], VAULT_EXT[1] + dy)
    try:
        return _build_vault(seed, name)
    finally:
        VAULT_P, VAULT_EXT = saved


def _build_vault(seed, name):
    """Jumatate de bolta: fata de jos fatetata, cu benzile pe cota absoluta Y.

    Fara nise si fara detaliu fin: generatorul o scaleaza pe Z (semideschideri
    2.6-8 m), deci tot ce e pe ea trebuie sa supravietuiasca intinderii.
    Creste verticale la aceleasi X ca peretele plin, ca pilastrii sa urce in
    tavan; umflatura se stinge la piciorul ascuns si spre creasta, ca rosturile
    (cu peretele, cu jumatatea din fata) sa ramana curate.
    """
    b = Builder()
    tab = vault_table()
    pts, s_tab, crest_i = tab
    s_crest, s_end = s_tab[crest_i], s_tab[-1]
    y0, y_top = VAULT_P[0][1], VAULT_P[-1][1]
    ks = []
    for k, bnd in enumerate(BOUNDS):
        if bnd - WAVE_MAX > y0 + 0.01 and bnd + WAVE_MAX < y_top - 0.15:
            ks.append(k)
        else:
            assert bnd + WAVE_MAX < y0 or bnd - WAVE_MAX > y_top - 0.15, k
    # ancorele in lungime de arc (nominal) si randurile intermediare
    anchors = [("s", 0.0)] + [("bnd", k) for k in ks] + [("s", s_crest), ("s", s_end)]
    nominal = [0.0] + [vault_s_at_y(tab, BOUNDS[k]) for k in ks] + [s_crest, s_end]
    plan, slots = expand_plan(
        anchors, nominal, 1.25,
        lambda j: slot_of_interval(vault_eval(tab, (nominal[j] + nominal[j + 1]) * 0.5)[1]))

    def anchor_s(d, x):
        return d[1] if d[0] == "s" else vault_s_at_y(tab, bound_y(d[1], x))

    # Coloanele boltii continua ritmul peretelui plin: stalpul (spre drum) pe
    # rost, retragerea la mijloc. Doar sapte coloane pe 4.3 m: plane de ~1 m.
    xs = [-HALF] + [c[0] for c in VAULT_COLS] + [HALF]
    relief = [None] + [c[1] for c in VAULT_COLS] + [None]
    rand = _lcg(seed)
    nc, nr = len(xs), len(plan)
    grid = [[None] * nr for _ in range(nc)]
    rows_s = [[None] * nr for _ in range(nc)]

    for c, x0 in enumerate(xs):
        edge = c in (0, nc - 1)
        seam = c in (1, nc - 2)      # rostul +-2.0: fara jitter, ca la perete
        xv = [x0 if (edge or seam) else
              x0 + 0.12 * math.sin(0.9 * r + 1.3 * c) + (rand() - 0.5) * 0.08
              for r in range(nr)]
        sv = [None] * nr
        for r, d in enumerate(plan):
            if d[0] != "mid":
                sv[r] = anchor_s(d, xv[r])
        for r, d in enumerate(plan):
            if d[0] == "mid":
                lo = anchor_s(plan[d[1]], xv[r])
                hi = anchor_s(plan[d[2]], xv[r])
                sv[r] = lo + (hi - lo) * (d[3] + (rand() - 0.5) * 0.25) / d[4]
        for r in range(nr):
            z, y, (nz, ny) = vault_eval(tab, sv[r])
            # relieful pe coloana (negativ = spre drum), stins la piciorul
            # ascuns si spre creasta, ca rosturile sa ramana curate. Se aplica
            # si pe randurile de margine: coloanele sunt la ~1 m, deci marginea
            # doar serpuieste lin (dintii din runda 1 veneau din coloane dese
            # cu relief diferit si decalaj doar pe Z).
            fade = smooth(sv[r] / 1.2) * smooth((s_crest - 0.6 - sv[r]) / 1.6)
            if edge:
                off = TUCK + 0.05     # fasia de suprapunere: in spatele vecinului
            else:
                off = relief[c] * fade
                if not seam and plan[r][0] == "mid":
                    off += (rand() - 0.5) * 0.10 * fade
            grid[c][r] = b.bm.verts.new(P(xv[r], y + ny * off, z + nz * off))
            rows_s[c][r] = sv[r]

    grp = b.bm.faces.layers.int.new("grp")
    for c in range(nc - 1):
        for r in range(nr - 1):
            v00, v10 = grid[c][r], grid[c + 1][r]
            v01, v11 = grid[c][r + 1], grid[c + 1][r + 1]
            if (v00.co - v11.co).length <= (v10.co - v01.co).length:
                tris = ((v00, v10, v11), (v00, v11, v01))
            else:
                tris = ((v00, v10, v01), (v10, v11, v01))
            for t in tris:
                f = b.bm.faces.new(t)
                f[b.slot] = slots[r]
                f[grp] = 1 + c * 1000 + r
    # fata de sus: fasia de la capete, decalata pe normala nominala
    tops = {}
    for c in (0, nc - 1):
        col = []
        for r in range(nr):
            _, _, (nz, ny) = vault_eval(tab, rows_s[c][r])
            p = grid[c][r].co
            # P(x,y,z) = (x, -z, y): normala (nz, ny) in joc -> (-nz, ny) in Blender
            col.append(b.bm.verts.new((p.x, p.y - nz * VAULT_T, p.z + ny * VAULT_T)))
        tops[c] = col
    L, R = tops[0], tops[nc - 1]
    closing = []
    for r in range(nr - 1):
        closing.append(b.bm.faces.new((L[r], R[r], R[r + 1], L[r + 1])))
        closing.append(b.bm.faces.new((grid[0][r], grid[0][r + 1], L[r + 1], L[r])))
        closing.append(b.bm.faces.new((grid[nc - 1][r], R[r], R[r + 1],
                                       grid[nc - 1][r + 1])))
    closing.append(b.bm.faces.new([grid[c][0] for c in range(nc)] + [R[0], L[0]]))
    closing.append(b.bm.faces.new([grid[c][nr - 1] for c in range(nc)]
                                  + [R[nr - 1], L[nr - 1]]))
    for f in closing:
        f[b.slot] = DARK
    triangulate(b)
    return b.to_object(name)


def build_block(seed=77):
    b = Builder()
    rand = _lcg(seed)
    face_slab(b, BLOCK_COLS, 0.0, 4.0, block_col_z, -2.0, rand,
              zmin=-0.10, zmax=0.35)
    triangulate(b)
    return b.to_object("Cave_Wall_Block")


def build_boulder(name, length, seed):
    """Bolovan fatetat: anvelopa convexa a ~18 puncte pe un elipsoid turtit,
    cu baza si crestetul retezate (lespede, ca in referinta)."""
    b = Builder()
    rand = _lcg(seed)
    W, H = length * 0.78, length * 0.56
    n = 24
    ga = math.pi * (3.0 - math.sqrt(5.0))
    verts = []
    for i in range(n):
        zz = 1.0 - 2.0 * (i + 0.5) / n
        rr = math.sqrt(max(0.0, 1.0 - zz * zz))
        a = ga * i + (rand() - 0.5) * 0.5
        k = 0.86 + 0.14 * rand()
        x = 0.5 * length * k * rr * math.cos(a)
        y = 0.5 * W * k * rr * math.sin(a)
        z = 0.5 * H * k * zz
        z = max(-0.5 * H * 0.62, min(0.5 * H * 0.78, z))
        verts.append(b.bm.verts.new((x, y, z)))
    res = bmesh.ops.convex_hull(b.bm, input=verts)
    drop = {v for v in res["geom_interior"] + res["geom_unused"]
            if isinstance(v, bmesh.types.BMVert)}
    bmesh.ops.delete(b.bm, geom=list(drop), context="VERTS")
    # gabaritul exact: lungimea ceruta pe X, 0.78 / 0.56 din ea pe latime/inaltime
    vs = b.bm.verts[:]
    for axis, want in ((0, length), (1, W), (2, H)):
        lo = min(v.co[axis] for v in vs)
        hi = max(v.co[axis] for v in vs)
        k = want / max(hi - lo, 1e-6)
        for v in vs:
            v.co[axis] = (v.co[axis] - (lo + hi) * 0.5) * k
    bmesh.ops.recalc_face_normals(b.bm, faces=b.bm.faces[:])
    for f in b.bm.faces:
        f.normal_update()
        if f.normal.z > 0.55:
            f[b.slot] = LIGHT
        elif f.normal.z < -0.5:
            f[b.slot] = DARK
        else:
            f[b.slot] = DARK if rand() < 0.6 else LIGHT
    triangulate(b)
    return b.to_object(name)


def build_pot():
    """Ulcior de 0.65 m: corp terracotta, gat ingust, banda zigzag pe umar.

    Zigzagul e geometrie, nu textura: intre un inel aliniat si unul rotit cu o
    jumatate de pas, triunghiurile cu baza jos sunt pictate (dinti), deasupra
    unei linii subtiri — granita dintre dinti si corp iese in zigzag.
    """
    b = Builder()
    seg = 10
    # (raza, cota, rotit cu jumatate de pas)
    rings = [(0.11, 0.0, False), (0.15, 0.03, False), (0.24, 0.15, False),
             (0.28, 0.29, False), (0.272, 0.37, False), (0.262, 0.395, False),
             (0.235, 0.455, True), (0.205, 0.49, False), (0.14, 0.54, False),
             (0.09, 0.572, False), (0.085, 0.60, False), (0.125, 0.623, False),
             (0.118, 0.65, False), (0.085, 0.64, False)]
    vr = []
    for (r, z, off) in rings:
        ring = []
        for i in range(seg):
            a = 2.0 * math.pi * (i + (0.5 if off else 0.0)) / seg
            ring.append(b.bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
        vr.append(ring)
    LINE = (4, 5)          # inelele intre care sta linia subtire
    ZIG_LO, ZIG_HI = 5, 6  # dintii
    for k in range(len(rings) - 1):
        lo, hi = vr[k], vr[k + 1]
        lo_off, hi_off = rings[k][2], rings[k + 1][2]
        for i in range(seg):
            j = (i + 1) % seg
            if not lo_off and not hi_off:
                f = b.bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
                f[b.slot] = POT_PAINT if (k, k + 1) == LINE or k == 12 else POT_BODY
            elif hi_off:
                # baza pe inelul de jos, varful sus: dintii
                f = b.bm.faces.new((lo[i], lo[j], hi[i]))
                f[b.slot] = POT_PAINT if k == ZIG_LO else POT_BODY
                g = b.bm.faces.new((lo[j], hi[j], hi[i]))
                g[b.slot] = POT_BODY
            else:
                f = b.bm.faces.new((lo[j], hi[j], lo[i]))
                f[b.slot] = POT_BODY
                g = b.bm.faces.new((hi[i], lo[i], hi[j]))
                g[b.slot] = POT_BODY
    bot = b.bm.verts.new((0.0, 0.0, 0.0))
    mouth = b.bm.verts.new((0.0, 0.0, 0.585))
    for i in range(seg):
        j = (i + 1) % seg
        f = b.bm.faces.new((vr[0][j], vr[0][i], bot))
        f[b.slot] = POT_BODY
        g = b.bm.faces.new((vr[-1][i], vr[-1][j], mouth))
        g[b.slot] = POT_PAINT   # gura: gol intunecat
    return b.to_object("Cave_Pot")


def build_lintel(seed=91):
    """Grinda cioplita 7.0 x 0.55 x 0.55, capete taiate oblic, usor stramba."""
    b = Builder()
    rand = _lcg(seed)
    L, S = 7.0, 0.55
    xs = [-L / 2, -1.25, 1.1, L / 2]
    rings = []
    for i, x in enumerate(xs):
        end = i in (0, len(xs) - 1)
        dy = 0.0 if end else (rand() - 0.5) * 0.05
        dz = 0.0 if end else (rand() - 0.5) * 0.04
        ring = []
        for (cy, cz) in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
            xx = x
            if end:
                # taietura oblica: muchia de sus mai scurta cu 9 cm
                xx = x - math.copysign(0.09, x) * cz
            ring.append(b.bm.verts.new((xx, cy * S * 0.5 + dy, cz * S + dz)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(4):
            j = (i + 1) % 4
            f = b.bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j],
                                rings[k + 1][i]))
            f[b.slot] = TIMBER
    for ring in (rings[0], rings[-1]):
        f = b.bm.faces.new(ring)
        f[b.slot] = TIMBER_END
    return b.to_object("Cave_Timber_Lintel")


# --- Finisarea: UV pe slot, AO copt, tenta pe fateta ------------------------

def cave_grad(y):
    """Gradientul de subteran pe cota ABSOLUTA (comun peretilor, boltii,
    blocului): talpa intunecata ca la AO_CAVE, mijlocul plin, tavanul usor
    stins. Comun, ca rostul perete/bolta sa nu sara in valoare."""
    if y <= 0.0:
        return 0.40
    if y < 2.4:
        return 0.40 + 0.60 * smooth(y / 2.4)
    if y < 6.5:
        return 1.0
    return 1.0 - 0.16 * smooth((y - 6.5) / 2.6)


# Tenta de banda (vertex color): ROCK_DARK si SAND_SHADOW sunt prea apropiate
# ca valoare in atlas (#774C23 vs #955F28) — la lumina calda de torta benzile
# dispareau. Banda inchisa se inchide inca 20% aici, nu printr-un slot nou.
BAND_VALUE = {DARK: 0.68, ACCENT: 0.70}

# --- Runda 3: TREI tonuri cu trecere moale (cererea dezvoltatorului, 14 dec
# 2026: „la noi doua nuante foarte evidentiate, trecere prea brusca; in
# referinta cel putin 3 nuante, ca un gradient"). Benzile nu mai schimba
# SLOTUL pe fateta (muchie dura de nuanta), ci stau toate pe LIGHT, iar
# tonul e in vertex color PE VARF: varful de pe o margine de banda ia media
# celor doua tonuri, cel din mijlocul benzii tonul ei — interpolarea pe
# triunghi face gradientul. Tonurile sunt tinte PERCEPUTE fata de #955F28 si
# se scriu ridicate la 2.2: Godot citeste vertex color-ul liniar (0.5 se
# vede ~0.73). Plaja totala e cam cea de dinainte (inchisa ~0.67-0.73),
# doar ca acum are un ton la mijloc si nu mai are trepte.
def _lin(r, g, b):
    return (r ** 2.2, g ** 2.2, b ** 2.2)


T_LIGHT = (1.0, 1.0, 1.0)              # portocaliu cald (slotul ca atare)
T_MID = _lin(0.88, 0.80, 0.77)         # teracota
T_DARK = _lin(0.64, 0.53, 0.52)        # brun-roscat
T_ACCENT = _lin(0.96, 0.76, 0.74)      # rugina (cat RUST fata de LIGHT)
# Deschisul domina (ca in referinta), mijlociul face trecerea, inchisul e
# dunga; prima runda (mijlociu peste tot) iesea tulbure.
BAND_TONES = [T_DARK, T_LIGHT, T_MID, T_LIGHT, T_ACCENT, T_DARK, T_LIGHT, T_MID,
              T_LIGHT, T_DARK, T_LIGHT, T_MID, T_LIGHT, T_DARK, T_LIGHT,
              T_MID, T_LIGHT, T_DARK, T_LIGHT, T_MID, T_LIGHT, T_DARK, T_MID,
              T_LIGHT]
assert len(BAND_TONES) == len(BOUNDS) + 1
BAND_SLOT_SET = (DARK, LIGHT, ACCENT)
EDGE_TOL = 0.012
# Fasia de sub creasta in care tonul trece spre mijlociu (runda 5): bolta
# tubului are creasta la 9.0, a salii la 15.2.
# Runda 5b: incepe mai jos — si pe panta de sub creasta unda marginilor taia
# suprafata in unghi mic si iesea in pete (captura 0.735).
CREST_TUBE = (6.6, 8.4)
CREST_HALL = (12.6, 14.2)
EDGE_W = 0.18


def band_tone(x, y, accent=True):
    """Tonul (r, g, b) al varfului: media pe margine, tonul benzii altfel.
    Fara `accent`, banda de rugina ia tonul inchis (accentul ramane rar: doar
    pe fatetele care l-au avut si ca slot)."""
    tones = BAND_TONES if accent else \
        [T_DARK if t is T_ACCENT else t for t in BAND_TONES]
    i = 0
    for k in range(len(BOUNDS)):
        by = bound_y(k, x)
        if abs(y - by) < EDGE_TOL:
            a, b = tones[k], tones[k + 1]
            return tuple((a[j] + b[j]) * 0.5 for j in range(3))
        if by < y:
            i = k + 1
    return tones[i]


def finish_facets(obj, ao, grad=None, tint=0.08, seed=1, extra=None,
                  origin=None, band_value=None, tones=False, crest=None,
                  tone_fn=None):
    """UV pe centrul slotului, fatete dure, AO pe varf * gradient * tenta pe
    fateta (domeniu CORNER). `extra(poly)` -> multiplicator per fateta."""
    me = obj.data
    if origin == "base":
        set_origin_base(obj, center_xy=True)
    me.polygons.foreach_set("use_smooth", [False] * len(me.polygons))
    attr = me.attributes["slot"]
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        sl0 = int(attr.data[poly.index].value)
        if tones and sl0 in BAND_SLOT_SET:
            sl0 = LIGHT
        u = slot_u(sl0)
        for li in poly.loop_indices:
            uv.data[li].uv = (u, 0.5)
    me.materials.clear()
    me.materials.append(atlas_material())
    bake_ao(obj, **ao)
    pt = me.color_attributes["AO"]
    vals = [pt.data[i].color[0] for i in range(len(me.vertices))]
    me.color_attributes.remove(pt)
    ca = me.color_attributes.new(name="AO", type="FLOAT_COLOR", domain="CORNER")
    rand = _lcg(seed)
    lo, hi = 9.0, 0.0
    ga = me.attributes.get("grp")
    tints = {}
    for poly in me.polygons:
        # o tenta per QUAD (cele doua triunghiuri ale lui), nu per triunghi:
        # per triunghi suprafata iesea "hartie mototolita"
        key = int(ga.data[poly.index].value) if ga else 0
        if key == 0:
            key = -1 - poly.index
        if key not in tints:
            tints[key] = (1.0 - 2.0 * tint) + rand() * 2.0 * tint  # 0.92 +- 8%
        m = tints[key]
        sl = int(attr.data[poly.index].value)
        toned = tones and sl in BAND_SLOT_SET
        if band_value and not toned:
            m *= band_value.get(sl, 1.0)
        if extra is not None:
            m *= extra(poly)
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            co = me.vertices[vi].co
            g = grad(co.z) if grad else 1.0
            c = max(0.06, min(1.0, vals[vi] * g * m))
            lo, hi = min(lo, c), max(hi, c)
            if toned:
                t = tone_fn(co) if tone_fn else band_tone(co.x, co.z, sl == ACCENT)
                if crest is not None:
                    # Runda 5: langa creasta bolta e aproape orizontala, iar unda
                    # de +-0.15 m a marginilor se intinde acolo pe metri: dunga
                    # inchisa iesea in pete. Tonul trece lin spre mijlociu.
                    f = smooth((co.z - crest[0]) / (crest[1] - crest[0]))
                    t = tuple(lerp(t[j], T_MID[j], f) for j in range(3))
                ca.data[li].color = (c * t[0], c * t[1], c * t[2], 1.0)
            else:
                ca.data[li].color = (c, c, c, 1.0)
    me.color_attributes.active_color_index = 0
    me.color_attributes.render_color_index = 0
    me.attributes.remove(me.attributes["slot"])
    if "grp" in me.attributes:
        me.attributes.remove(me.attributes["grp"])
    return {"tris": tri_count(obj), "ao_min": round(lo, 3), "ao_max": round(hi, 3)}


AO_WALL = dict(samples=28, dist=3.0, gradient="none", floor=0.07)
# Bolta (runda 5b): ocluzia pe jumatate — crestele reliefului o intunecau in
# dungi scurte, care cu tonurile benzilor se citeau ca pete.
AO_VAULT = dict(AO_WALL, strength=0.5)
AO_ROCK = dict(samples=24, dist=1.0, gradient="vertical", low=0.52, high=1.0,
               power=0.9, floor=0.2)
AO_POT = dict(samples=20, dist=0.5, gradient="vertical", low=0.55, high=1.0,
              power=0.9, floor=0.2)
AO_BEAM = dict(samples=20, dist=1.0, gradient="vertical", low=0.70, high=1.0,
               power=1.0, floor=0.3)


def game_aabb(obj):
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.z for v in obj.data.vertices]          # Y joc = z Blender
    zs = [-v.co.y for v in obj.data.vertices]         # Z joc = -y Blender
    return (min(xs), max(xs)), (min(ys), max(ys)), (min(zs), max(zs))


clear_built()
results = []


def emit(obj, fname, stats):
    _, sz = export_glb([obj], OUT + fname)
    ax, ay, az = game_aabb(obj)
    results.append((fname, stats["tris"], sz / 1024.0, ax, ay, az,
                    stats["ao_min"], stats["ao_max"]))


# perete plin
wall, _ = build_wall("Cave_Wall_Bay", BAY_COLS, 1201, BAY_ACCENT)
emit(wall, "cave_wall_bay.glb", finish_facets(wall, AO_WALL, cave_grad, seed=11,
                                                     band_value=BAND_VALUE, tones=True))

# perete cu nisa
wall_n, zf_n = build_wall("Cave_Wall_Niche", NICHE_COLS, 1307)
cutter, z_ref, z_back = build_niche_cutter(zf_n)
boolean_cut(wall_n, cutter)
_r = NICHE_W * 0.5 + 0.02


def niche_dark(poly):
    c = poly.center                       # Blender: (x, -z, y)
    x, y, z = c.x, c.z, -c.y
    if abs(x) > _r or y < NICHE_SILL - 0.02 or y > NICHE_TOP + 0.02:
        return 1.0
    if z > zf_n(x, y) - 0.04:
        return 1.0
    d = max(0.0, min(1.0, (z_ref - z) / NICHE_DEPTH))
    return 0.80 - 0.50 * d               # gura 0.8, fundul ~0.3


emit(wall_n, "cave_wall_niche.glb",
     finish_facets(wall_n, AO_WALL, cave_grad, seed=13, extra=niche_dark,
                   band_value=BAND_VALUE, tones=True))

# bolta
vault = build_vault()
emit(vault, "cave_vault_haunch.glb", finish_facets(vault, AO_VAULT, cave_grad, seed=17,
                                                         band_value=BAND_VALUE, tones=True,
                                                         crest=CREST_TUBE))

# bloc
block = build_block()
emit(block, "cave_wall_block.glb", finish_facets(block, AO_WALL, cave_grad, seed=19,
                                                         band_value=BAND_VALUE, tones=True))

# bolovani
for (tag, ln, sd) in (("a", 0.5, 501), ("b", 0.9, 902), ("c", 1.3, 1303)):
    bo = build_boulder("Cave_Boulder_" + tag.upper(), ln, sd)
    emit(bo, "cave_boulder_%s.glb" % tag,
         finish_facets(bo, AO_ROCK, None, seed=sd, origin="base"))

# ulcior
pot = build_pot()
emit(pot, "cave_pot.glb", finish(pot, bevel=0.0, ao=AO_POT, origin="base",
                                 smooth_angle=50.0))

# grinda
beam = build_lintel()
emit(beam, "cave_timber_lintel.glb", finish(beam, bevel=0.03, ao=AO_BEAM,
                                            origin="base", smooth_angle=None))

# --- Salile si gura (runda 4): perete inalt + bolta ridicata ---------------
# Aceleasi functii, deci aceleasi benzi pe cota absoluta: peretele inalt urca
# pana la 11.4, bolta salii porneste de la 10.8 (sub el) cu creasta la 15.2.
wall_t, _ = build_wall("Cave_Wall_Tall_Bay", BAY_COLS, 2201, BAY_ACCENT,
                       y1=WALL_Y1_TALL)
emit(wall_t, "cave_wall_tall_bay.glb",
     finish_facets(wall_t, AO_WALL, cave_grad, seed=21, band_value=BAND_VALUE,
                   tones=True))
wall_tn, zf_tn = build_wall("Cave_Wall_Tall_Niche", NICHE_COLS, 2307,
                            y1=WALL_Y1_TALL)
cutter_t, z_ref_t, _zb_t = build_niche_cutter(zf_tn)
boolean_cut(wall_tn, cutter_t)


def niche_dark_t(poly):
    c = poly.center
    x, y, z = c.x, c.z, -c.y
    if abs(x) > _r or y < NICHE_SILL - 0.02 or y > NICHE_TOP + 0.02:
        return 1.0
    if z > zf_tn(x, y) - 0.04:
        return 1.0
    d = max(0.0, min(1.0, (z_ref_t - z) / NICHE_DEPTH))
    return 0.80 - 0.50 * d


emit(wall_tn, "cave_wall_tall_niche.glb",
     finish_facets(wall_tn, AO_WALL, cave_grad, seed=23, extra=niche_dark_t,
                   band_value=BAND_VALUE, tones=True))
WALL_TOP[0] = WALL_Y1
vault_h = build_vault(seed=37, dy=VAULT_DY_HALL, name="Cave_Vault_Hall")
emit(vault_h, "cave_vault_hall.glb",
     finish_facets(vault_h, AO_VAULT, cave_grad, seed=29, band_value=BAND_VALUE,
                   tones=True, crest=CREST_HALL))


# --- Runda 5: stalpii si nervurile salilor ----------------------------------
# Cererea dezvoltatorului (14 dec 2026, „refa si pe ele"): arcadele de piatra
# deschisa si coloanele prismatice intunecate din sali ies din grota in piatra
# cu dungi. In locul coloanelor: stalpi fatetati cu aceleasi benzi pe cota
# absoluta (urca in bolta, ca pilastrii din referinta); in locul arcadelor:
# nervuri pe bolta salii, aceeasi curba coborata spre drum.

PILLAR_R = 0.85
# patrat tesit: fete late pe axe, tesituri pe diagonale
PILLAR_RING = [(1.0, 0.42), (0.42, 1.0), (-0.42, 1.0), (-1.0, 0.42),
               (-1.0, -0.42), (-0.42, -1.0), (0.42, -1.0), (1.0, -0.42)]
PILLAR_Y1_HALL = 15.6


def build_pillar(name, y1, seed):
    """Stalp de ~2 x 2 m (generatorul il scaleaza pe X/Z la talpa coloanei
    vechi, niciodata pe Y: benzile raman pe cota peretilor). Straturile ies
    fiecare putin altfel (LEDGE, rulada pe banda), axul serpuieste lin."""
    b = Builder()
    rand = _lcg(seed)
    plan, slots = row_plan(WALL_Y0, y1, 0.9, 0.85)
    nr, nj = len(plan), len(PILLAR_RING)
    grid = [[None] * nr for _ in range(nj)]
    for j, (ux, uz) in enumerate(PILLAR_RING):
        ln = math.hypot(ux, uz)
        dx, dz = ux / ln, uz / ln
        xb = ux * PILLAR_R
        ys = [None] * nr
        for r, d in enumerate(plan):
            if d[0] != "mid":
                ys[r] = anchor_y(d, xb)
        for r, d in enumerate(plan):
            if d[0] == "mid":
                lo = anchor_y(plan[d[1]], xb)
                hi = anchor_y(plan[d[2]], xb)
                ys[r] = lo + (hi - lo) * (d[3] + (rand() - 0.5) * 0.25) / d[4]
        for r in range(nr):
            y = ys[r]
            sx = 0.07 * math.sin(0.41 * y + 0.3)
            sz = 0.06 * math.sin(0.33 * y + 1.9)
            add = 0.10 * math.sin(math.pi * band_pos(xb, y)) \
                + 0.9 * ledge_at(xb, y) \
                + 0.10 * (1.0 - smooth((y - 0.2) / 0.6))
            if plan[r][0] == "mid":
                add += (rand() - 0.5) * 0.05
            grid[j][r] = b.bm.verts.new(P(sx + ux * PILLAR_R + dx * add, y,
                                          sz + uz * PILLAR_R + dz * add))
    grp = b.bm.faces.layers.int.new("grp")
    for j in range(nj):
        j2 = (j + 1) % nj
        for r in range(nr - 1):
            v00, v10 = grid[j][r], grid[j2][r]
            v01, v11 = grid[j][r + 1], grid[j2][r + 1]
            if (v00.co - v11.co).length <= (v10.co - v01.co).length:
                tris = ((v00, v10, v11), (v00, v11, v01))
            else:
                tris = ((v00, v10, v01), (v10, v11, v01))
            sl = DARK if slots[r] == ACCENT else slots[r]
            for t in tris:
                f = b.bm.faces.new(t)
                f[b.slot] = sl
                f[grp] = 1 + j * 1000 + r
    for row in (0, nr - 1):
        f = b.bm.faces.new([grid[j][row] for j in range(nj)])
        f[b.slot] = DARK
    bmesh.ops.recalc_face_normals(b.bm, faces=b.bm.faces[:])
    triangulate(b)
    return b.to_object(name)


RIB_HALF = 0.85
RIB_DROP = 0.75
# (x, cat coboara din RIB_DROP): radacinile stau in spatele boltii (+0.15 m),
# muchiile putin mai sus decat mijlocul — nervura iese rotunjita, nu cutie
RIB_COLS = [(-RIB_HALF, None), (-RIB_HALF + 0.14, 0.80), (-0.30, 1.0),
            (0.30, 1.0), (RIB_HALF - 0.14, 0.80), (RIB_HALF, None)]


def build_rib(seed=41, dy=VAULT_DY_HALL, name="Cave_Rib_Hall"):
    global VAULT_P, VAULT_EXT
    saved = (VAULT_P, VAULT_EXT)
    VAULT_P = [(z, y + dy) for z, y in VAULT_P]
    VAULT_EXT = (VAULT_EXT[0], VAULT_EXT[1] + dy)
    try:
        return _build_rib(seed, name)
    finally:
        VAULT_P, VAULT_EXT = saved


def _build_rib(seed, name):
    """Jumatate de nervura: aceeasi curba ca bolta (generatorul o scaleaza pe
    Z la fel), coborata cu RIB_DROP spre drum. Porneste din bolta la picior
    (iese de sub peretele inalt ca o consola) si se stinge in jumatatea din
    fata la creasta."""
    b = Builder()
    tab = vault_table()
    pts, s_tab, crest_i = tab
    s_crest, s_end = s_tab[crest_i], s_tab[-1]
    y0, y_top = VAULT_P[0][1], VAULT_P[-1][1]
    ks = [k for k, bnd in enumerate(BOUNDS)
          if bnd - WAVE_MAX > y0 + 0.01 and bnd + WAVE_MAX < y_top - 0.15]
    anchors = [("s", 0.0)] + [("bnd", k) for k in ks] + [("s", s_crest), ("s", s_end)]
    nominal = [0.0] + [vault_s_at_y(tab, BOUNDS[k]) for k in ks] + [s_crest, s_end]
    plan, slots = expand_plan(
        anchors, nominal, 1.0,
        lambda j: slot_of_interval(vault_eval(tab, (nominal[j] + nominal[j + 1]) * 0.5)[1]))

    def anchor_s(d, x):
        return d[1] if d[0] == "s" else vault_s_at_y(tab, bound_y(d[1], x))

    rand = _lcg(seed)
    nc, nr = len(RIB_COLS), len(plan)
    grid = [[None] * nr for _ in range(nc)]
    for c, (x0, dropf) in enumerate(RIB_COLS):
        root = dropf is None
        xv = [x0 if root else x0 + (rand() - 0.5) * 0.08 for _ in range(nr)]
        sv = [None] * nr
        for r, d in enumerate(plan):
            if d[0] != "mid":
                sv[r] = anchor_s(d, xv[r])
        for r, d in enumerate(plan):
            if d[0] == "mid":
                lo = anchor_s(plan[d[1]], xv[r])
                hi = anchor_s(plan[d[2]], xv[r])
                sv[r] = lo + (hi - lo) * (d[3] + (rand() - 0.5) * 0.25) / d[4]
        for r in range(nr):
            z, y, (nz, ny) = vault_eval(tab, sv[r])
            if root:
                off = 0.15
            else:
                fade = smooth(sv[r] / 1.4)
                off = -RIB_DROP * dropf * fade * (1.0 + 0.10 * math.sin(1.3 * r + c))
            grid[c][r] = b.bm.verts.new(P(xv[r], y + ny * off, z + nz * off))
    grp = b.bm.faces.layers.int.new("grp")
    for c in range(nc - 1):
        for r in range(nr - 1):
            v00, v10 = grid[c][r], grid[c + 1][r]
            v01, v11 = grid[c][r + 1], grid[c + 1][r + 1]
            if (v00.co - v11.co).length <= (v10.co - v01.co).length:
                tris = ((v00, v10, v11), (v00, v11, v01))
            else:
                tris = ((v00, v10, v01), (v10, v11, v01))
            for t in tris:
                f = b.bm.faces.new(t)
                f[b.slot] = DARK if slots[r] == ACCENT else slots[r]
                f[grp] = 1 + c * 1000 + r
    # capatul de la creasta (in jumatatea din fata): normala spre +Z joc
    cap = b.bm.faces.new([grid[c][nr - 1] for c in range(nc)])
    cap[b.slot] = DARK
    cap.normal_update()
    if cap.normal.y > 0.0:          # +Z joc = -y Blender
        cap.normal_flip()
    triangulate(b)
    return b.to_object(name)



# Portalul: peretele de la capatul salii, peste gura tubului (in locul lespezilor
# vechi `tavangat` / `frontongat` de la 8-10 m). O JUMATATE, in cadrul boltii
# (Z lateral de la piciorul peretelui spre ax, scalat de generator cu
# picior/6, ca deschiderea sa cada exact pe profilul tubului), grosime pe X
# (fata in relief spre -X), Y pe cota absoluta — dungile continua din pereti.
PORTAL_OUT = 6.0       # cat iese spre exterior, peste latimea salii
PORTAL_Y1 = 17.0       # peste creasta boltii salii (15.2, prelungirea 16.7)
PORTAL_Z0 = 0.30       # marginea deschiderii, la piciorul tubului
PORTAL_COLS = [(-PORTAL_OUT, 0.30), (-5.1, 0.75), (-4.3, 0.05), (-3.6, -0.25),
               (-2.9, 0.40), (-2.1, 0.80), (-1.3, 0.10), (-0.6, -0.20),
               (0.2, 0.45), (1.0, 0.85), (1.8, 0.15), (2.6, -0.20), (3.4, 0.35),
               (4.2, 0.80), (5.0, 0.10), (5.8, -0.15), (6.8, 0.30)]


def portal_col_z(zmid, x, y):
    roll = 0.15 * math.sin(math.pi * band_pos(x, y))
    ledge = ledge_at(x, y) * max(0.3, min(1.0, zmid + 0.4))
    foot = 0.08 * (1.0 - smooth((y - 0.25) / 0.35))
    return zmid + roll + ledge + foot


def build_portal(seed=5101, name="Cave_Portal_Half"):
    b = Builder()
    rand = _lcg(seed)
    face_slab(b, PORTAL_COLS, WALL_Y0, PORTAL_Y1, portal_col_z, -2.0, rand,
              step=0.9, zmin=-0.45, zmax=1.15)
    # din cadrul placii (x lateral, fata spre +Z) in cadrul portalului:
    # X' = -(z + 1), Z' = x. In Blender (bx, by, bz) -> (by - 1, -bx, bz).
    for v in b.bm.verts:
        bx, by, bz = v.co.x, v.co.y, v.co.z
        v.co = Vector((by - 1.0, -bx, bz))
    triangulate(b)
    obj = b.to_object(name)
    # deschiderea: peretele tubului (Z0) + bolta tubului, cu 0.25 m de joc
    tab = vault_table()
    pts, s_tab, crest_i = tab
    outline = [(PORTAL_Z0, -2.0)]
    last = None
    for (z, y) in pts[:crest_i + 1]:
        if z < PORTAL_Z0:
            continue
        if last is None or math.hypot(z - last[0], y - last[1]) > 0.45:
            outline.append((z, y + 0.25))
            last = (z, y)
    outline.append((pts[crest_i][0], pts[crest_i][1] + 0.25))
    outline += [(7.2, pts[crest_i][1] + 0.35), (7.2, -2.0)]
    cb = Builder()
    ra = [cb.bm.verts.new(P(-3.5, y, z)) for z, y in outline]
    rb = [cb.bm.verts.new(P(3.0, y, z)) for z, y in outline]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        f = cb.bm.faces.new((ra[i], ra[j], rb[j], rb[i]))
        f[cb.slot] = LIGHT
    for ring in (ra, rb):
        f = cb.bm.faces.new(ring)
        f[cb.slot] = LIGHT
    bmesh.ops.recalc_face_normals(cb.bm, faces=cb.bm.faces[:])
    triangulate(cb)
    cut = cb.to_object("PortalCutter")
    # EXACT golea placa intreaga (0 varfuri, desi ambele sunt inchise si cu
    # volum pozitiv); MANIFOLD taie corect
    boolean_cut(obj, cut, solver="MANIFOLD")
    assert len(obj.data.vertices) > 100, "portalul a iesit gol dupa taiere"
    return obj



# Placa de roca (runda 5): aceeasi cutie ca `hall_alcove` (X +-1.6, Y 0..3,
# Z +-0.75, originea jos la mijloc), ca generatorul sa-i schimbe doar modelul
# pieselor vechi ramase (tavanele intersectiei, frontoanele, peretii vechi de la
# capete) — pozitiile, scarile si coliziunea raman. Piesele sunt rotite si
# scalate oricum, deci dungile nu pot continua pe cota: fasii pe Y-ul local,
# pe randurile grilei (la ~1.1 m in joc dupa scalare), aceleasi trei tonuri.
SLAB_X, SLAB_Y, SLAB_Z = 1.6, 3.0, 0.75
SLAB_NX, SLAB_NY, SLAB_NZ = 6, 8, 3
SLAB_TONES = [T_MID, T_MID, T_LIGHT, T_LIGHT, T_DARK, T_LIGHT, T_LIGHT, T_MID, T_MID]


def build_slab(seed=6101, name="Cave_Slab"):
    b = Builder()
    rand = _lcg(seed)
    verts = {}

    def vid(i, j, k):
        key = (i, j, k)
        if key in verts:
            return verts[key]
        x = -SLAB_X + 2.0 * SLAB_X * i / SLAB_NX
        y = SLAB_Y * j / SLAB_NY
        z = -SLAB_Z + 2.0 * SLAB_Z * k / SLAB_NZ
        on_x = i in (0, SLAB_NX)
        on_y = j in (0, SLAB_NY)
        on_z = k in (0, SLAB_NZ)
        edges = on_x + on_y + on_z
        # muchiile si colturile trase inauntru: piatra cioplita, nu cutie
        pull = 0.07 * (edges - 1)
        jx = (rand() - 0.5) * 0.06
        jy = (rand() - 0.5) * 0.05 if not on_y else 0.0
        jz = (rand() - 0.5) * 0.06
        bump = (rand() - 0.5) * 0.07
        if on_x:
            x += (-1 if i == 0 else 1) * (bump - pull)
        else:
            x += jx
        if on_z:
            z += (-1 if k == 0 else 1) * (bump - pull)
        else:
            z += jz
        if on_y and j == SLAB_NY:
            y -= pull * 0.5
        y += jy
        v = b.bm.verts.new(P(x, y, z))
        verts[key] = v
        return v

    grp = b.bm.faces.layers.int.new("grp")
    gid = [1]

    def quad(a, bb, c, d):
        for t in ((a, bb, c), (a, c, d)):
            f = b.bm.faces.new(t)
            f[b.slot] = LIGHT
            f[grp] = gid[0]
        gid[0] += 1

    for i in range(SLAB_NX):
        for j in range(SLAB_NY):
            quad(vid(i, j, SLAB_NZ), vid(i + 1, j, SLAB_NZ), vid(i + 1, j + 1, SLAB_NZ), vid(i, j + 1, SLAB_NZ))
            quad(vid(i, j, 0), vid(i, j + 1, 0), vid(i + 1, j + 1, 0), vid(i + 1, j, 0))
    for k in range(SLAB_NZ):
        for j in range(SLAB_NY):
            quad(vid(0, j, k), vid(0, j, k + 1), vid(0, j + 1, k + 1), vid(0, j + 1, k))
            quad(vid(SLAB_NX, j, k), vid(SLAB_NX, j + 1, k), vid(SLAB_NX, j + 1, k + 1), vid(SLAB_NX, j, k + 1))
    for i in range(SLAB_NX):
        for k in range(SLAB_NZ):
            quad(vid(i, 0, k), vid(i + 1, 0, k), vid(i + 1, 0, k + 1), vid(i, 0, k + 1))
            quad(vid(i, SLAB_NY, k), vid(i, SLAB_NY, k + 1), vid(i + 1, SLAB_NY, k + 1), vid(i + 1, SLAB_NY, k))
    bmesh.ops.recalc_face_normals(b.bm, faces=b.bm.faces[:])
    return b.to_object(name)


def slab_tone(co):
    """Fasia dupa randul grilei (Y local = z Blender); varful de pe granita
    dintre doua fasii ia media lor."""
    f = max(0.0, min(float(SLAB_NY), co.z / SLAB_Y * SLAB_NY))
    j = int(round(f))
    if abs(f - j) < 0.3:
        a = SLAB_TONES[max(0, j - 1)]
        c = SLAB_TONES[min(len(SLAB_TONES) - 1, j)]
        return tuple((a[q] + c[q]) * 0.5 for q in range(3))
    return SLAB_TONES[min(len(SLAB_TONES) - 1, int(f))]


pillar_h = build_pillar("Cave_Pillar_Hall", PILLAR_Y1_HALL, 4101)
emit(pillar_h, "cave_pillar_hall.glb",
     finish_facets(pillar_h, AO_WALL, cave_grad, seed=31, band_value=BAND_VALUE,
                   tones=True))
slab = build_slab()
emit(slab, "cave_slab.glb",
     finish_facets(slab, AO_WALL, None, seed=37, band_value=BAND_VALUE, tones=True,
                   tone_fn=slab_tone))
portal = build_portal()
emit(portal, "cave_portal_half.glb",
     finish_facets(portal, AO_WALL, cave_grad, seed=35, band_value=BAND_VALUE,
                   tones=True))
rib_h = build_rib()
emit(rib_h, "cave_rib_hall.glb",
     finish_facets(rib_h, AO_WALL, cave_grad, seed=33, band_value=BAND_VALUE,
                   tones=True, crest=CREST_HALL))

print()
for (fname, tris, kb, ax, ay, az, lo, hi) in results:
    print("%-26s tris=%4d %6.1f kB  X %+.2f..%+.2f  Y %+.2f..%+.2f  Z %+.2f..%+.2f"
          "  AO %.2f..%.2f" % (fname, tris, kb, ax[0], ax[1], ay[0], ay[1],
                               az[0], az[1], lo, hi))
print("niche: z_ref %.3f  z_back %.3f" % (z_ref, z_back))
