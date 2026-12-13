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
WALL_BACK = -2.0
FACE_MIN, FACE_MAX = -0.10, 0.45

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
          7.15, 7.70, 8.20, 8.65]
BAND_SLOTS = [DARK, LIGHT, DARK, LIGHT, ACCENT, DARK, LIGHT, DARK, LIGHT, DARK,
              LIGHT, DARK, LIGHT, DARK, LIGHT]
assert len(BAND_SLOTS) == len(BOUNDS) + 1
WAVE_A1, WAVE_A2 = 0.10, 0.05      # amplitudine totala ~0.15 m (brief §2)
WAVE_MAX = WAVE_A1 + WAVE_A2
# fazele vecine difera putin, ca benzile sa nu se strangă una in alta; banda de
# accent (marginile 3 si 4) are aceeasi faza sus si jos: o panglica de grosime
# constanta
PH1 = [0.0, 0.5, 0.9, 1.3, 1.3, 1.8, 2.3, 2.7, 3.2, 3.6, 4.1, 4.5, 5.0, 5.4]
PH2 = [1.0, 1.6, 2.1, 2.5, 2.5, 3.1, 3.5, 4.2, 4.6, 5.2, 5.7, 6.1, 0.4, 0.9]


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


def P(x, y, z):
    """Spatiul jocului (X drum, Y sus, +Z spre ax) -> Blender."""
    return Vector((x, -z, y))


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


# --- Randurile: margini de banda + randuri intermediare -------------------

def row_plan(y0, y1, step):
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
                       lambda j: slot_of_interval((nominal[j] + nominal[j + 1]) * 0.5))


def expand_plan(anchors, nominal, step, slot_fn):
    """Ancorele + randurile intermediare dintre ele. Un rand 'mid' poarta
    indicii ancorelor de jos si de sus si fractia i / n."""
    plan, slots = [], []
    for j in range(len(anchors) - 1):
        span = nominal[j + 1] - nominal[j]
        # minim doua intervale pe orice banda lata: fara rand de mijloc banda
        # nu are rulada si peretele iese plat
        n = max(2 if span > 0.5 else 1, int(round(span / step)))
        lo = len(plan)
        plan.append(anchors[j])
        for i in range(1, n):
            plan.append(("mid", lo, lo + n, i, n))
        slots += [slot_fn(j)] * n
    plan.append(anchors[-1])
    assert len(slots) == len(plan) - 1
    return plan, slots


def anchor_y(d, x):
    return d[1] if d[0] == "fix" else bound_y(d[1], x)


# --- Fata in relief: umflaturi verticale ("pilastri" de piatra) ------------

def lumps_z(layout, amp_fn):
    """Fata ca suma de umflaturi rotunjite intre creste fixe.

    layout: [(x0, x1, scala, faza)], intervale lipite. Centrul fiecarei
    umflaturi serpuieste usor pe verticala, ca pilastrii sa nu iasa cilindri.
    """
    def z(x, y):
        for (x0, x1, s, ph) in layout:
            if x0 - 1e-6 <= x <= x1 + 1e-6:
                hw = (x1 - x0) * 0.5
                xc = (x0 + x1) * 0.5 + 0.14 * hw * math.sin(1.25 * y + ph)
                u = max(-1.0, min(1.0, (x - xc) / hw))
                p = (1.0 - u * u) ** 0.55
                # creasta intre pilastri NU coboara la FACE_MIN: o creasta adanca
                # face "tuburi de orga" care bat straturile orizontale
                base, roll = amp_fn(x, y)
                return FACE_MIN + base * s * (0.40 + 0.60 * p) + roll
        return FACE_MIN
    return z


def wall_amp(x, y):
    """Cat iese fata peste FACE_MIN, pe inaltime: talpa jos, plin la mijloc,
    retras sus (bolta o acopera de la ~4.8 m), plus o rulada pe fiecare banda —
    umbrirea intareste straturile fara ca banda sa iasa din silueta."""
    if y < 0.0:
        base = 0.50
    elif y < 0.30:
        base = 0.56
    elif y < 1.0:
        base = lerp(0.56, 0.40, smooth((y - 0.30) / 0.70))
    elif y < 3.6:
        base = 0.40
    else:
        base = lerp(0.40, 0.0, smooth((y - 3.6) / (WALL_Y1 - 3.6)))
    roll = 0.12 * math.sin(math.pi * band_pos(x, y))
    fade = smooth((WALL_Y1 - y) / 0.9)
    return base, roll * fade


def block_amp(x, y):
    base = 0.22
    return base, 0.10 * math.sin(math.pi * band_pos(x, y)) * smooth(y / 0.3) \
        * smooth((4.0 - y) / 0.3)


def columns(layout, step):
    xs = []
    for (x0, x1, _, _) in layout:
        n = max(2, int(round((x1 - x0) / step)))
        for i in range(n):
            xs.append(x0 + (x1 - x0) * i / n)
    xs.append(layout[-1][1])
    return xs


def face_slab(b, xs, y0, y1, zfun, back, rand, step=0.46, jx=0.10, jz=0.05,
              jy=0.30, top_fade=0.0, tuck=0.0):
    """Placa cu fata in relief (spre +Z) si spate plan la `back`, inchisa.

    Intoarce (grila de varfuri, fetele fetei). Coloanele de capat stau exact pe
    xs[0]/xs[-1] (laturile raman plane); randurile 'fix' raman exact pe cota.

    tuck > 0 (piesele care se insiruie): xs[1]/xs[-2] sunt rostul modulului
    (+-2.0), fara jitter, deci doi vecini au aceeasi creasta acolo; fasia de
    suprapunere (+-2.0..2.15) e trasa inapoi cu `tuck`, ca fiecare fasie sa stea
    ASCUNSA in spatele fetei vecinului. Fara asta, latura de inchidere a unui
    modul iesea in fata vecinului ca o aschie neagra.
    """
    plan, slots = row_plan(y0, y1, step)
    nc, nr = len(xs), len(plan)
    grid = [[None] * nr for _ in range(nc)]
    for c, x0 in enumerate(xs):
        edge = c in (0, nc - 1)
        seam = tuck > 0.0 and c in (1, nc - 2)
        ys = [None] * nr
        xv = [None] * nr
        for r, d in enumerate(plan):
            xv[r] = x0 if (edge or seam) else x0 + (rand() - 0.5) * 2.0 * jx
        for r, d in enumerate(plan):
            if d[0] != "mid":
                ys[r] = anchor_y(d, xv[r])
        for r, d in enumerate(plan):
            if d[0] == "mid":
                lo = anchor_y(plan[d[1]], xv[r])
                hi = anchor_y(plan[d[2]], xv[r])
                t = (d[3] + (rand() - 0.5) * jy) / d[4]
                ys[r] = lo + (hi - lo) * t
        for r in range(nr):
            x, y = xv[r], ys[r]
            k = 1.0
            if top_fade > 0.0:
                k = smooth((y1 - y) / top_fade)
            if tuck > 0.0 and edge:
                z = max(FACE_MIN, min(FACE_MAX, zfun(xs[1] if c == 0 else xs[-2], y)))
                if top_fade > 0.0 and r == nr - 1:
                    z = FACE_MIN
                z -= tuck
                grid[c][r] = b.bm.verts.new(P(x, y, z))
                continue
            jit = 0.0 if seam else (rand() - 0.5) * 2.0 * jz * k
            z = zfun(x, y) + jit
            z = max(FACE_MIN, min(FACE_MAX, z))
            if top_fade > 0.0 and r == nr - 1:
                z = FACE_MIN
            grid[c][r] = b.bm.verts.new(P(x, y, z))
    face_faces = []
    grp = b.bm.faces.layers.int.get("grp") or b.bm.faces.layers.int.new("grp")
    for c in range(nc - 1):
        for r in range(nr - 1):
            v00, v10 = grid[c][r], grid[c + 1][r]
            v01, v11 = grid[c][r + 1], grid[c + 1][r + 1]
            if rand() < 0.5:
                tris = ((v00, v10, v11), (v00, v11, v01))
            else:
                tris = ((v00, v10, v01), (v10, v11, v01))
            for t in tris:
                f = b.bm.faces.new(t)
                f[b.slot] = slots[r]
                f[grp] = 1 + c * 1000 + r
                face_faces.append(f)
    # inchiderea: spate, laturi, capace — toate pe banda inchisa (nu se vad)
    xl, xr = xs[0], xs[-1]
    bl0 = b.bm.verts.new(P(xl, y0, back))
    br0 = b.bm.verts.new(P(xr, y0, back))
    bl1 = b.bm.verts.new(P(xl, y1, back))
    br1 = b.bm.verts.new(P(xr, y1, back))
    closing = []
    closing.append(b.bm.faces.new((bl0, br0, br1, bl1)))
    closing.append(b.bm.faces.new([grid[0][r] for r in range(nr)] + [bl1, bl0]))
    closing.append(b.bm.faces.new([grid[nc - 1][r] for r in range(nr)] + [br1, br0]))
    closing.append(b.bm.faces.new([grid[c][nr - 1] for c in range(nc)] + [br1, bl1]))
    closing.append(b.bm.faces.new([grid[c][0] for c in range(nc)] + [br0, bl0]))
    for f in closing:
        f[b.slot] = DARK
    return grid, face_faces


def triangulate(b):
    ngons = [f for f in b.bm.faces if len(f.verts) > 3]
    if ngons:
        bmesh.ops.triangulate(b.bm, faces=ngons, quad_method="BEAUTY",
                              ngon_method="BEAUTY")


# --- Piesele ---------------------------------------------------------------

# Umflaturile acopera modulul propriu-zis (+-2.0); umflaturile de capat au
# aceeasi scala (1.0), ca rostul de la +-2.0 sa iasa identic la doi vecini.
BAY_LAYOUT = [(-2.0, -0.55, 1.00, 0.0), (-0.55, 0.85, 0.82, 1.9),
              (0.85, 2.0, 1.00, 3.7)]
NICHE_LAYOUT = [(-2.0, -1.05, 1.00, 0.6), (-1.05, 1.05, 0.70, 2.4),
                (1.05, 2.0, 1.00, 4.4)]
TUCK = 0.20
BLOCK_LAYOUT = [(-2.0, -0.6, 0.95, 0.3), (-0.6, 0.7, 0.80, 2.2),
                (0.7, 2.0, 1.00, 4.0)]

NICHE_W, NICHE_SILL, NICHE_TOP, NICHE_DEPTH = 1.5, 0.55, 2.3, 0.9


def build_wall(name, layout, seed):
    b = Builder()
    rand = _lcg(seed)
    zf = lumps_z(layout, wall_amp)
    xs = [-HALF] + columns(layout, 0.68) + [HALF]
    face_slab(b, xs, WALL_Y0, WALL_Y1, zf, WALL_BACK, rand,
              step=0.55, jx=0.08, jz=0.035, top_fade=0.7, tuck=TUCK)
    triangulate(b)
    return b.to_object(name), zf


def niche_outline(scale_x=1.0, scale_y=1.0, seg=6):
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
    back = niche_outline(0.80, 0.86)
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


def boolean_cut(obj, cutter):
    mod = obj.modifiers.new("Niche", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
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


def build_vault(seed=31):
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
        anchors, nominal, 0.80,
        lambda j: slot_of_interval(vault_eval(tab, (nominal[j] + nominal[j + 1]) * 0.5)[1]))

    def anchor_s(d, x):
        return d[1] if d[0] == "s" else vault_s_at_y(tab, bound_y(d[1], x))

    xs = [-HALF] + columns(BAY_LAYOUT, 0.75) + [HALF]
    rand = _lcg(seed)
    nc, nr = len(xs), len(plan)
    grid = [[None] * nr for _ in range(nc)]
    rows_s = [[None] * nr for _ in range(nc)]

    def lump(x, sv):
        for (x0, x1, sc, ph) in BAY_LAYOUT:
            if x0 - 1e-6 <= x <= x1 + 1e-6:
                hw = (x1 - x0) * 0.5
                xc = (x0 + x1) * 0.5 + 0.14 * hw * math.sin(0.9 * sv + ph)
                u = max(-1.0, min(1.0, (x - xc) / hw))
                return sc * (1.0 - u * u) ** 0.55
        return 0.0

    for c, x0 in enumerate(xs):
        edge = c in (0, nc - 1)
        seam = c in (1, nc - 2)      # rostul +-2.0: fara jitter, ca la perete
        xv = [x0 if (edge or seam) else x0 + (rand() - 0.5) * 0.20 for _ in range(nr)]
        sv = [None] * nr
        for r, d in enumerate(plan):
            if d[0] != "mid":
                sv[r] = anchor_s(d, xv[r])
        for r, d in enumerate(plan):
            if d[0] == "mid":
                lo = anchor_s(plan[d[1]], xv[r])
                hi = anchor_s(plan[d[2]], xv[r])
                sv[r] = lo + (hi - lo) * (d[3] + (rand() - 0.5) * 0.30) / d[4]
        for r in range(nr):
            z, y, (nz, ny) = vault_eval(tab, sv[r])
            # umflatura spre drum (-normala) + jitter, stinse la capete
            fade = smooth(sv[r] / 1.2) * smooth((s_crest - 0.6 - sv[r]) / 1.6)
            off = -(0.26 * lump(xv[r], sv[r])) * fade
            jit = (rand() - 0.5) * 0.12 * fade
            if not (edge or seam):
                off += jit
            if edge:
                off = TUCK + 0.05     # fasia de suprapunere: in spatele vecinului
            if plan[r][0] == "bnd" and not edge:
                # marginea de banda NU primeste relief: ramane exact pe cota
                # absoluta (dunga continua cu peretele si cu bolta vecina).
                # Un decalaj doar pe Z o facea dinti pe tavan, unde Z aluneca
                # de-a lungul suprafetei. Mijlocul benzii coboara: rulada.
                off = 0.0
            grid[c][r] = b.bm.verts.new(P(xv[r], y + ny * off, z + nz * off))
            rows_s[c][r] = sv[r]

    under = []
    grp = b.bm.faces.layers.int.new("grp")
    for c in range(nc - 1):
        for r in range(nr - 1):
            v00, v10 = grid[c][r], grid[c + 1][r]
            v01, v11 = grid[c][r + 1], grid[c + 1][r + 1]
            if rand() < 0.5:
                tris = ((v00, v10, v11), (v00, v11, v01))
            else:
                tris = ((v00, v10, v01), (v10, v11, v01))
            for t in tris:
                f = b.bm.faces.new(t)
                f[b.slot] = slots[r]
                f[grp] = 1 + c * 1000 + r
                under.append(f)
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
    return b.to_object("Cave_Vault_Haunch")


def build_block(seed=77):
    b = Builder()
    rand = _lcg(seed)
    zf = lumps_z(BLOCK_LAYOUT, block_amp)
    face_slab(b, columns(BLOCK_LAYOUT, 0.68), 0.0, 4.0, zf, -2.0, rand,
              step=0.55, jx=0.08, jz=0.035)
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


def finish_facets(obj, ao, grad=None, tint=0.08, seed=1, extra=None,
                  origin=None, band_value=None):
    """UV pe centrul slotului, fatete dure, AO pe varf * gradient * tenta pe
    fateta (domeniu CORNER). `extra(poly)` -> multiplicator per fateta."""
    me = obj.data
    if origin == "base":
        set_origin_base(obj, center_xy=True)
    me.polygons.foreach_set("use_smooth", [False] * len(me.polygons))
    attr = me.attributes["slot"]
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        u = slot_u(int(attr.data[poly.index].value))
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
        if band_value:
            m *= band_value.get(int(attr.data[poly.index].value), 1.0)
        if extra is not None:
            m *= extra(poly)
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            g = grad(me.vertices[vi].co.z) if grad else 1.0
            c = max(0.06, min(1.0, vals[vi] * g * m))
            lo, hi = min(lo, c), max(hi, c)
            ca.data[li].color = (c, c, c, 1.0)
    me.color_attributes.active_color_index = 0
    me.color_attributes.render_color_index = 0
    me.attributes.remove(me.attributes["slot"])
    if "grp" in me.attributes:
        me.attributes.remove(me.attributes["grp"])
    return {"tris": tri_count(obj), "ao_min": round(lo, 3), "ao_max": round(hi, 3)}


AO_WALL = dict(samples=28, dist=3.0, gradient="none", floor=0.07)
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
wall, _ = build_wall("Cave_Wall_Bay", BAY_LAYOUT, 1201)
emit(wall, "cave_wall_bay.glb", finish_facets(wall, AO_WALL, cave_grad, seed=11,
                                                     band_value=BAND_VALUE))

# perete cu nisa
wall_n, zf_n = build_wall("Cave_Wall_Niche", NICHE_LAYOUT, 1307)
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
                   band_value=BAND_VALUE))

# bolta
vault = build_vault()
emit(vault, "cave_vault_haunch.glb", finish_facets(vault, AO_WALL, cave_grad, seed=17,
                                                         band_value=BAND_VALUE))

# bloc
block = build_block()
emit(block, "cave_wall_block.glb", finish_facets(block, AO_WALL, cave_grad, seed=19,
                                                         band_value=BAND_VALUE))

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

print()
for (fname, tris, kb, ax, ay, az, lo, hi) in results:
    print("%-26s tris=%4d %6.1f kB  X %+.2f..%+.2f  Y %+.2f..%+.2f  Z %+.2f..%+.2f"
          "  AO %.2f..%.2f" % (fname, tris, kb, ax[0], ax[1], ay[0], ay[1],
                               az[0], az[1], lo, hi))
print("niche: z_ref %.3f  z_back %.3f" % (z_ref, z_back))
