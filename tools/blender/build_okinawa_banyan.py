"""Okinawa -- BANIANUL (gajumaru) CU COROANA PUNCTATA (dec 2026; ultimul arbore din seria
punctata a pistei, dupa fukugi si pinul Ryukyu din `build_okinawa_trees.py`).

  okinawa/plants/banyan_tree.glb   gajumaru ~5,6 m, coroana ~6,6 x 6,4 m

Fisier NOU, doar pentru Track20 (decizia coordonatorului): `trees/banyan.glb`
(`build_banyan.py`) ramane neatins, fiindca il foloseste si bancul de test Track08
(„Okinawa manual"), care trebuie sa arate exact ca inainte. Cotele sunt ale lui: inaltimea
5,56 m, coroana X -3,34..3,29 si Y -3,03..3,30 (Blender), burta coroanei la ~3,3 m --
asezarile din Track20.tscn, generatoarele gen_decor_ok_a/d.gd si covorul
(`TrackDecor._oki_hero`, scara 1,4-1,75) scaleaza dupa ele.

Patru noduri (contractul din Palette.CROWN_PREFIX), cu prefixul `OkiBanyan_` (stem-ul
`banyan` si nodurile `Banyan_*` sunt ale kitului vechi):
  `OkiBanyan_Trunk`   tulpinile sudate, crengile, radacinile aeriene; clasa `bark`
                      (UV-uri cubice, ca `Banyan_Bark`: aceeasi scoarta pe ecran)
  `OkiBanyan_Crown`   masa de departe (perne); pe Track20 n-o poarta nimeni
  `OkiBanyan_Core`    miezul neluminat de sub carduri; el arunca umbra coroanei
  `OkiBanyan_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)

Specia (decizia coordonatorului): arbore-REPER, jos si foarte LAT. Trunchi masiv din mai
multe tulpini sudate (un stalp canelat adanc plus tulpini lipite de el, cu contraforturi la
sol), crengi groase aproape ORIZONTALE, si RADACINILE AERIENE: perdele subtiri care atarna
din crengi si cateva manunchiuri groase care au ajuns la pamant ca stalpi -- semnul
speciei, trebuie sa se vada de la volan (bancul vechi le avea de 0,12 m, aici stalpii au
0,2-0,26 m). Coroana lata, turtita si DEASA: un inel de mase mari care se ating, un inel
interior si crestetul; miez continuu (un disc turtit, lobat) pe tonul punctelor din umbra,
ca prin coroana sa nu se vada cerul (lectia Fiordland / Carrara).

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_okinawa_banyan.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = WOOD                    # sloturile conteaza doar ca eticheta: nodul ia clasa `bark`
GREEN = TROPICAL_GREEN         # masa de departe si miezul
BARK_UV_M = 1.3                # metri pe repetitia texturii, ca la `Banyan_Bark`
ROOT_DIM = 0.80                # tenta (liniara) a radacinilor aeriene, fata de stalp
ROOT_DIM_R = 1.05              # de la ce raza (m) incep radacinile (stalpul + contraforturi)

AO_TREE = dict(gradient="vertical", samples=24, dist=2.6, low=0.48, high=1.0,
               power=0.85, floor=0.22)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile), culoare ABSOLUTA (sRGB hex). Frunza de gajumaru e
# groasa si LUCIOASA: sclipirile sunt luciul de pe crestete (verde deschis, nu galben).
# Pe ecran, coroana veche (atlas TROPICAL/CACTUS) iesea cu nuanta ~95 grade, mai galbuie
# decat fukugi (~110), la aceeasi luminozitate.
CARDS = ("32541A", "74A048")
CARD_COUNT = 420
CARD_SIZE = (0.92, 1.26)

# Miezul pe tonul punctelor din umbra (lectia Jodhpur / Fiordland), liniar, dupa AO.
CORE_TINT = (0.54, 0.60, 0.40)
# Masa de departe: pe arborii pusi ca nod si in covor e ascunsa / scoasa.
CROWN_TINT = (0.52, 0.54, 0.48)

# Cotele kitului vechi (verify_glb pe trees/banyan.glb, Blender):
TARGET_H = 5.56
TARGET_HX = 3.30
TARGET_HY = 3.17

clear_built()

CARD_AREA = {}


def _card_area(obj):
    return sum(p.area for p in obj.data.polygons)


# ---------------------------------------------------------------------------
# Trunchiul: tulpini sudate, crengi orizontale
# ---------------------------------------------------------------------------

LIMBS = [
    # (unghi in grade, raza capatului, cota capatului, raza la baza tulpinii)
    (12.0, 2.70, 3.45, 0.30),
    (80.0, 2.45, 3.60, 0.27),
    (148.0, 2.80, 3.40, 0.31),
    (215.0, 2.55, 3.55, 0.28),
    (285.0, 2.65, 3.50, 0.29),
]


def build_trunk(b, rnd):
    """Stalpul central canelat adanc (tulpinile sudate se citesc in caneluri) + cinci
    tulpini lipite de el, care urca pana la ~2,4 m si se culca in crengi aproape orizontale
    spre marginea coroanei. Intoarce crengile ca polilinii, pentru radacinile aeriene."""
    twisted_trunk(b, [(0, 0, 0.0), (0.02, 0.0, 0.7), (0.04, 0.02, 1.5), (0.02, 0.04, 2.3),
                      (0.0, 0.03, 2.9)],
                  [0.74, 0.62, 0.56, 0.50, 0.40], BARK, BARK, segments=14, flutes=5,
                  depth=0.20, turns=0.30, crest=0.5)
    root_flare(b, 0.74, 7, BARK, seed=17, height=0.95, reach=1.75, thick=0.30, segments=6,
               toe=True)
    limbs = []
    for (adeg, reach, zend, r0) in LIMBS:
        a = math.radians(adeg + (rnd() - 0.5) * 8.0)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        side = Vector((-d.y, d.x, 0.0)) * ((rnd() - 0.5) * 0.5)
        # tulpina lipita de stalp (pleaca din sol, la marginea lui), apoi creanga
        pts = [d * 0.46 + Vector((0, 0, 0.0)),
               d * 0.46 + Vector((0, 0, 0.35)),
               d * 0.50 + Vector((0, 0, 1.30)),
               d * 0.70 + Vector((0, 0, 2.20)),
               d * 1.15 + side * 0.5 + Vector((0, 0, 2.85)),
               d * (reach * 0.62) + side + Vector((0, 0, zend - 0.25)),
               d * reach + side * 1.3 + Vector((0, 0, zend))]
        radii = [r0 * 1.05, r0, r0 * 0.95, r0 * 0.85, r0 * 0.70, r0 * 0.50, r0 * 0.30]
        b.taper_sweep(pts, radii, BARK, segments=8)
        limbs.append((pts[3:], radii[3:]))
        # o creanga secundara spre crestet (tine inelul interior), ascunsa in miez
        up = [pts[4], pts[4] + d * 0.6 + Vector((0, 0, 0.9)),
              pts[4] + d * 1.1 - side * 0.6 + Vector((0, 0, 1.45))]
        limb(b, up, r0 * 0.55, r0 * 0.25, BARK, segments=6)
    return limbs


def _on_limb(pts, t):
    """Punctul de pe creanga la fractia t (pe lungime)."""
    lens = [0.0]
    for i in range(1, len(pts)):
        lens.append(lens[-1] + (pts[i] - pts[i - 1]).length)
    want = lens[-1] * t
    for i in range(1, len(pts)):
        if lens[i] >= want:
            u = (want - lens[i - 1]) / max(lens[i] - lens[i - 1], 1e-6)
            return pts[i - 1].lerp(pts[i], u)
    return pts[-1]


def aerial_roots(b, limbs, rnd):
    """Radacinile aeriene. Pe fiecare creanga: 1-2 STALPI (manunchi gros care a ajuns la
    sol, cu o radacina subtire alaturi) si o perdea de fire care atarna, de lungimi
    diferite (cele scurte vand ca arborele inca creste). Firele pleaca de sub creanga si
    usor de sub burta coroanei; un fir perfect vertical arata a sarma, deci fiecare are o
    deriva mica."""
    pillars = 0
    strands = 0
    for li, (pts, _radii) in enumerate(limbs):
        n_pillar = 2 if li % 2 == 0 else 1
        for k in range(n_pillar):
            t = 0.50 + 0.38 * (k + rnd() * 0.6) / max(1, n_pillar)
            top = _on_limb(pts, t) - Vector((0, 0, 0.12))
            r = 0.105 + 0.025 * rnd()
            drift = Vector(((rnd() - 0.5) * 0.25, (rnd() - 0.5) * 0.25, 0.0))
            foot = Vector((top.x, top.y, 0.0)) + drift
            mid = top.lerp(foot, 0.5) + drift * 0.3
            # stalpul: se ingroasa spre sol (radacina devenita trunchi), talpa pe sol
            b.taper_sweep([foot, foot + Vector((0, 0, 0.12)), foot + Vector((0, 0, 0.45)),
                           mid, top],
                          [r * 1.75, r * 1.35, r * 1.12, r, r * 0.85], BARK, segments=7)
            pillars += 1
            # firul subtire alaturi, lipit de stalp
            off = Vector((math.cos(li * 2.1 + k), math.sin(li * 2.1 + k), 0.0)) * (r * 1.9)
            t2 = top + off
            f2 = foot + off * 1.4
            b.taper_sweep([f2, f2 + Vector((0, 0, 0.2)), t2.lerp(f2, 0.5) + off * 0.3, t2],
                          [0.05, 0.045, 0.04, 0.035], BARK, segments=5)
            strands += 1
        # perdeaua: fire care atarna, nu ajung la sol
        for k in range(8):
            t = 0.28 + 0.70 * (k + rnd()) / 8.0
            top = _on_limb(pts, t) - Vector((0, 0, 0.08))
            spread = Vector(((rnd() - 0.5) * 0.55, (rnd() - 0.5) * 0.55, 0.0))
            top = top + spread
            # cele mai multe fire sunt scurte (perdea sub creanga); unul din cinci coboara
            # aproape de sol -- lungimile diferite tin perdeaua sa nu para gard
            longf = rnd() < 0.2
            length = (1.9 + rnd() * 1.0) if longf else (0.5 + rnd() * 1.2)
            z1 = max(0.45, top.z - length)
            drift = Vector(((rnd() - 0.5) * 0.22, (rnd() - 0.5) * 0.22, 0.0))
            r = (0.040 + 0.012 * rnd()) if longf else (0.028 + 0.016 * rnd())
            b.taper_sweep([top, Vector((top.x, top.y, top.z * 0.6 + z1 * 0.4)) + drift,
                           Vector((top.x, top.y, (top.z + z1) * 0.5)) + drift * 1.2,
                           Vector((top.x, top.y, z1)) + drift * 0.8],
                          [r, r * 0.85, r * 0.65, 0.0], BARK, segments=5)
            strands += 1
    return pillars, strands


def curtain_from_crown(b, pads, rnd, n=16):
    """Fire scurte care atarna din BURTA coroanei la margine (unde crengile nu se vad):
    conturul de jos al banianului e franjurat, nu o muchie taiata."""
    outer = [p for p in pads if math.hypot(p[0], p[1]) > 1.6]
    made = 0
    for i in range(n):
        p = outer[i % len(outer)]
        a = rnd() * 2.0 * math.pi
        rr = 0.35 + rnd() * 0.45
        x = p[0] + math.cos(a) * p[3] * rr
        y = p[1] + math.sin(a) * p[4] * rr
        z0 = p[2] - p[6] * 0.55
        length = 0.6 + rnd() * 1.3
        r = 0.028 + 0.014 * rnd()
        drift = Vector(((rnd() - 0.5) * 0.15, (rnd() - 0.5) * 0.15, 0.0))
        b.taper_sweep([Vector((x, y, z0)), Vector((x, y, z0 - length * 0.5)) + drift,
                       Vector((x, y, z0 - length)) + drift * 1.4],
                      [r, r * 0.7, 0.0], BARK, segments=5)
        made += 1
    return made


# ---------------------------------------------------------------------------
# Coroana: perne mari care se ating
# ---------------------------------------------------------------------------

def crown_pads(rnd):
    """Inel exterior de 9 mase mari (se suprapun ~25%: coroana inchisa de jur imprejur),
    inel interior de 6, crestetul din 3. Turtita: burta la ~3,4 m, crestetul la ~5,2 m.
    Cateva mase din inelul exterior ies mai mult, ca silueta de sus sa fie lobata."""
    pads = []
    n_out = 9
    for k in range(n_out):
        a = 2.0 * math.pi * (k + 0.3 * rnd()) / n_out
        r = 2.20 + (0.22 if k in (1, 5) else 0.0) + (rnd() - 0.5) * 0.18
        ax = 1.22 + rnd() * 0.16
        pads.append((math.cos(a) * r, math.sin(a) * r, 3.88 + (rnd() - 0.5) * 0.18,
                     ax, ax * (0.86 + rnd() * 0.16), 0.70 + rnd() * 0.10, 0.44 + rnd() * 0.05))
    n_in = 6
    for k in range(n_in):
        a = 2.0 * math.pi * (k + 0.5 + 0.3 * rnd()) / n_in
        r = 1.15 + (rnd() - 0.5) * 0.2
        ax = 1.12 + rnd() * 0.14
        pads.append((math.cos(a) * r, math.sin(a) * r, 4.30 + (rnd() - 0.5) * 0.14,
                     ax, ax * (0.9 + rnd() * 0.12), 0.68 + rnd() * 0.08, 0.50))
    for (x, y) in ((0.35, 0.25), (-0.45, 0.10), (0.05, -0.45)):
        ax = 0.95 + rnd() * 0.12
        pads.append((x, y, 4.72 + (rnd() - 0.5) * 0.1, ax, ax * 0.94, 0.55, 0.42))
    return pads


def core_disc(b, pads, slot):
    """MIEZUL: un disc turtit si lobat (stalpul de revolutie al fukugi, cu inele lungi si
    putine) care urmeaza profilul coroanei, plus lentile in masele exterioare (marginea
    lobata). Continuu: prin coroana nu trebuie sa se vada cerul."""
    rmax = max(math.hypot(p[0], p[1]) + p[3] for p in pads)
    rings = [(0.0, 0.0, 3.50, rmax * 0.62, rmax * 0.60),
             (0.0, 0.0, 3.82, rmax * 0.80, rmax * 0.78),
             (0.0, 0.0, 4.25, rmax * 0.72, rmax * 0.70),
             (0.0, 0.0, 4.68, rmax * 0.48, rmax * 0.46)]
    core_column(b, rings, slot, top=5.02, bottom=3.40, seg=18, lobes=9, lobe=0.10)
    core_lens(b, [p for p in pads if math.hypot(p[0], p[1]) > 1.6], slot, shrink=0.84,
              seg=11)


def core_column(b, rings, slot, top, bottom, seg=10, lobes=0, lobe=0.0):
    """Stalp de revolutie prin inelele (cx, cy, z, rx, ry), inchis sus si jos (acelasi ca
    in build_okinawa_trees.py)."""
    bm = b.bm
    verts, loops = [], []
    for i, (cx, cy, z, rx, ry) in enumerate(rings):
        ring = []
        for k in range(seg):
            a = 2.0 * math.pi * k / seg
            m = 1.0 + lobe * math.cos(lobes * a + i * 1.7)
            ring.append(bm.verts.new((cx + math.cos(a) * rx * m, cy + math.sin(a) * ry * m, z)))
        loops.append(ring)
        verts += ring
    c0, c1 = rings[0], rings[-1]
    vb = bm.verts.new((c0[0], c0[1], bottom))
    vt = bm.verts.new((c1[0], c1[1], top))
    verts += [vb, vt]
    for i in range(len(loops) - 1):
        lo, hi = loops[i], loops[i + 1]
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((lo[k], lo[j], hi[j], hi[k]))
    for k in range(seg):
        j = (k + 1) % seg
        bm.faces.new((vb, loops[0][j], loops[0][k]))
        bm.faces.new((vt, loops[-1][k], loops[-1][j]))
    return b._tag(verts, slot)


def _fit(pads):
    """Scaleaza pernele pe orizontala ca marginea cardurilor sa cada pe cotele vechi
    (coaja 1,08 + cat ies cardurile peste ea: ~0,2 m, masurat pe prima rulare)."""
    margin = 0.15
    ex = max(abs(p[0]) + p[3] * 1.08 for p in pads)
    ey = max(abs(p[1]) + p[4] * 1.08 for p in pads)
    sx = (TARGET_HX - margin) / ex
    sy = (TARGET_HY - margin) / ey
    return [(x * sx, y * sy, z, ax * sx, ay * sy, azu, azd)
            for (x, y, z, ax, ay, azu, azd) in pads]


def build_banyan():
    rnd = _lcg(4471)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()
    limbs = build_trunk(tr, rnd)
    pads = _fit(crown_pads(rnd))
    pillars, strands = aerial_roots(tr, limbs, rnd)
    strands += curtain_from_crown(tr, pads, rnd)
    core_disc(co, pads, GREEN)
    for i, p in enumerate(pads):
        pad_mass(cr, p, GREEN, seg=7, seed=900 + i, lobe=0.14)
    made = sf_leaf_cards(lv, pads, GREEN, CARD_COUNT, CARDS[0], accent_hex=CARDS[1],
                         seed=4473, size=CARD_SIZE, shell=(0.84, 1.08), spray=0.06,
                         below=0.32, accent=0.26, radial=0.30, shade_lo=0.38)
    print("  banyan_tree: %d perne, %d carduri, %d stalpi de radacina, %d fire"
          % (len(pads), made, pillars, strands))
    objs = (tr.to_object("OkiBanyan_Trunk"), cr.to_object("OkiBanyan_Crown"),
            co.to_object("OkiBanyan_Core"), lv.to_object("OkiBanyan_Leaves"))
    CARD_AREA["banyan_tree"] = (made, _card_area(objs[3]))
    return objs


def _box_uvs(obj, size):
    """Proiectie cubica (ca `cube_uvs`, dar fara operatori: in rularea headless
    `view_layer.objects` mai tine referinte moarte dupa `clear_built`). Pe fiecare fata,
    axa dominanta a normalei alege planul; UV = coordonatele lui / `size`."""
    me = obj.data
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        u_i, v_i = [(1, 2), (0, 2), (0, 1)][ax]
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (co[u_i] / size, co[v_i] / size)
    me.uv_layers.active = uv


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.endswith("_Trunk"):
            # UV-uri reale pentru clasa `bark` (finish a pus UV-urile pe sloturi)
            _box_uvs(o, BARK_UV_M)
            # radacinile aeriene stau in umbra coroanei: putin mai inchise decat stalpul
            # central, ca sa nu iasa ca un gard de bete deschise (lectia lichenilor)
            ca = o.data.color_attributes.get("AO")
            me = o.data
            for lp in me.loops:
                co = me.vertices[lp.vertex_index].co
                if math.hypot(co.x, co.y) > ROOT_DIM_R and co.z < 3.0:
                    c = ca.data[lp.index].color if ca.domain == "CORNER" else None
                    if c is not None:
                        ca.data[lp.index].color = (c[0] * ROOT_DIM, c[1] * ROOT_DIM,
                                                   c[2] * ROOT_DIM, 1.0)
            if ca.domain != "CORNER":
                for i, v in enumerate(me.vertices):
                    if math.hypot(v.co.x, v.co.y) > ROOT_DIM_R and v.co.z < 3.0:
                        c = ca.data[i].color
                        ca.data[i].color = (c[0] * ROOT_DIM, c[1] * ROOT_DIM, c[2] * ROOT_DIM,
                                            1.0)
        elif o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                d.color = (v * CORE_TINT[0], v * CORE_TINT[1], v * CORE_TINT[2], 1.0)
        elif o.name.endswith("_Crown"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                c = d.color
                d.color = (c[0] * CROWN_TINT[0], c[1] * CROWN_TINT[1], c[2] * CROWN_TINT[2],
                           1.0)


emit_sf(list(build_banyan()), "plants/banyan_tree.glb", AO_TREE, smooth=SMOOTH_TREE,
        budget=9000, post=_post, blend="okinawa_banyan_tree.blend", kit="okinawa")

for nm, (n, area) in CARD_AREA.items():
    print("  %-14s %4d carduri, %.0f m2 de carduri" % (nm, n, area))
if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
