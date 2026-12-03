"""Okinawa v2 -- plantele (brief docs/asset_briefs/okinawa_kit_v2.md §1.3).

  okinawa/plants/cycad.glb           cicada 2,2 m x 2,6 m              (Cycad_Bark, Cycad_Leaves)
  okinawa/plants/fan_palm.glb        palmier-evantai 6 m               (Palm_Bark, Palm_Leaves)
  okinawa/plants/bougainvillea.glb   tufa cu spatele plat 1,6 x 2,4 m  (Bougainvillea_Leaves, Bougainvillea_Bloom)

Fukugi (a/b/c) si pinul Ryukyu NU mai sunt aici din dec 2026: au coroana punctata
(stilul Kyoto / San Francisco) si le scrie `build_okinawa_trees.py`. O rulare a acestui
script nu le mai atinge.

Plantele merg pe MultiMesh: UN mesh compact per material, origine la baza
trunchiului (la bougainvillea: la baza peretelui de care se lipeste), scala
aplicata pe radacini. Primitive rotunde cu `segments` setat (6-10).
Vocabularul (`foliage_column`, `foliage_pillow`, `ring_trunk`, `pleated_fan`,
`serrated_frond`) e la finalul `okinawa_shapes.py`.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_okinawa_plants.py
Variabila de mediu OK_ONLY=<piesa> reface doar piesa respectiva.

Fara text, cifre sau logo-uri (regula 9).
"""

import math
from mathutils import Vector, Matrix

_here = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_here, "okinawa_shapes.py")).read())

clear_built()

LEAF = TROPICAL_GREEN      # 21
LEAF2 = CACTUS_GREEN       # 12 (cicada, palmier)
DRY = DRY_VEGETATION       # 13
BARK = WOOD                # 9
BARK_D = LOG_DARK          # 28
BLOOM = FLAMINGO_PINK      # 31 (--allow-slots=31)


def _norm(o):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(o.data)
    bm.free()


# ---------------------------------------------------------------------------
# cicada
# ---------------------------------------------------------------------------

def build_cycad():
    """Cicada (sotetsu), `cycad`. Runda 4: frunze PENATE, rozeta plina.

    LISTA DE ELEMENTE (din decuparea `cycad.png`):
      a) trunchi scurt si gros (~1,05 m, r 0,4 -> 0,26), bombat
      b) solzi in geometrie: 3 randuri x 8 bulgari decalati (romburi)
      c) rozeta de 20 frunze PENATE: 7 interioare abrupte, 7 intermediare, 6
         exterioare cu varful arcuit in jos; fiecare = O nervura arcuita cu
         foliole inguste dese pe ambele parti (41 de statii alternante = ~20
         perechi, pieptene dintr-o singura lama), plan inclinat
      d) FARA stanci/nisip la baza
    Cote tinta: 2,2 m x 2,6 m. Noduri: Cycad_Bark (WOOD 9 / LOG_DARK 28),
    Cycad_Leaves (CACTUS_GREEN 12 + TROPICAL_GREEN 21).
    """
    bark, leaves = Builder(), Builder()
    bark.taper_sweep([(0, 0, 0.0), (0, 0, 0.12), (0, 0, 0.62), (0, 0, 1.2)],
                     [0.40, 0.38, 0.34, 0.26], BARK_D, segments=8)
    for row, z in enumerate((0.25, 0.57, 0.89)):
        r = 0.40 - row * 0.045
        off = math.radians(22.5) * (row % 2)
        for k in range(8):
            a = off + k * math.pi / 4
            bark.boulder((math.cos(a) * r, math.sin(a) * r, z),
                         (0.30, 0.30, 0.26), BARK, seed=500 + row * 8 + k,
                         segments=5, rings=2, deviation=0.14)
    tiers = [  # (n, elev, length, droop, start_z, base_r)
        (7, 76.0, 1.45, 0.30, 1.20, 0.08),
        (7, 52.0, 1.45, 0.65, 1.14, 0.14),
        (6, 30.0, 1.30, 0.95, 1.05, 0.20),
    ]
    rnd = _lcg(77)
    fi = 0
    for ti, (n, elev, L, droop, z0, br) in enumerate(tiers):
        for k in range(n):
            az = 360.0 * k / n + ti * 27.0 + (rnd() - 0.5) * 12.0
            ar = math.radians(az)
            base = (math.cos(ar) * br, math.sin(ar) * br, z0)
            slot = LEAF2 if fi % 2 else LEAF
            pinnate_frond(leaves, base, az, L * (0.94 + 0.12 * rnd()), 0.55,
                          elev + (rnd() - 0.5) * 8.0, slot, droop=droop, stations=31,
                          roll_deg=8.0 + 12.0 * rnd())
            fi += 1
    return [leaves.to_object("Cycad_Leaves"), bark.to_object("Cycad_Bark")]


# ---------------------------------------------------------------------------
# palmier-evantai
# ---------------------------------------------------------------------------

def _fan_leaf(leaves, bark, top, az_deg, pet_elev, plen, blade_elev, R, slot, pleats=9):
    """UN evantai pe petiol: petiolul pleaca din `top` spre `az_deg` sub
    `pet_elev` (usor arcuit), iar discul plisat (Ø 2R) sta cu centrul in capatul
    petiolului. Planul discului contine directia `blade_elev` (elevatia axei
    evantaiului fata de orizontala) si tangenta, deci NORMALA lui arata spre
    exterior (se citeste ca o palma deschisa din fata, nu pe cant)."""
    a = math.radians(az_deg)
    h = Vector((math.cos(a), math.sin(a), 0.0))
    z = Vector((0.0, 0.0, 1.0))
    e = math.radians(pet_elev)
    up_ = (h * math.cos(e) + z * math.sin(e)).normalized()
    end = top + up_ * plen
    mid = top + up_ * plen * 0.5 + z * (plen * 0.10)
    bark.taper_sweep([top, mid, end], [0.07, 0.055, 0.04], BARK_D, segments=5)
    eb = math.radians(blade_elev)
    u = (h * math.cos(eb) + z * math.sin(eb)).normalized()
    n = (-h * math.sin(eb) + z * math.cos(eb)).normalized()
    if n.dot(h) < 0:
        n = -n
    pleated_fan(leaves, end, u, n, R, slot, pleats=pleats, span_deg=265.0, depth=0.15,
                th=0.04, valley=0.76)


def build_fan_leaf_test():
    """UN evantai izolat (verificare inainte de coroana), pe petiol drept."""
    bark, leaves = Builder(), Builder()
    _fan_leaf(leaves, bark, Vector((0, 0, 0.0)), 0.0, 55.0, 1.5, 15.0, 0.95, LEAF)
    return [leaves.to_object("Palm_Leaves"), bark.to_object("Palm_Bark")]


def build_fan_palm():
    """Palmier-evantai (Livistona), `fan_palm` -- NU cocotier. RUNDA 5 (ok-g).

    LISTA DE ELEMENTE (decuparea `fan_palm.png` + verdictul de la runda 4:
    coroana asimetrica si mica, evantaie ilizibile, fusta galbena):
      a) trunchi Ø ~0,5 m (r 0,34 -> 0,22), 3,5 m, INELE la 0,30 m pana la 1,5 m;
         partea de sus (z 1,5..3,5): SOLZI IN ROMB cu muchii (laticea de 7
         randuri x 8 romburi decalate, varf spre exterior), nu bulgari
      b) coroana Ø ~4,5-5 m: 11 EVANTAIE ROTUNDE PLISATE (Ø 1,8-1,9 m, 9 pliuri,
         margine dintata) pe PETIOLI VIZIBILI, la PAS EGAL pe azimut (32,7 grade),
         in TREI INELE: 3 sus (petiol 70 grade, evantai la 70), 5 oblice
         (petiol 40, evantai la 40), 3 cazute (petiol 0, evantai la -65); ordinea
         inelelor alterneaza (sus, orizontal, jos, orizontal, ...)
      c) 3 frunze USCATE mari (DRY 13, R 0,8), atarnate lipite de trunchi sub
         coroana (plan vertical tangent la trunchi), nu o fusta orizontala
      d) FARA stanci/nisip la baza
    Cote tinta: 6 m. Noduri: Palm_Bark (WOOD 9 / LOG_DARK 28), Palm_Leaves
    (TROPICAL_GREEN 21 + CACTUS_GREEN 12 + DRY 13).
    """
    bark, leaves = Builder(), Builder()
    TH = 3.5
    ring_trunk(bark, [(0, 0, 0.0), (0, 0, 0.3), (0.05, 0.0, 1.0), (0.045, 0.01, 1.5)],
               [0.34, 0.29, 0.26, 0.25], BARK, BARK_D, ring_every=0.30, seg=8,
               ring_grow=1.12, ring_h=0.13)
    bark.taper_sweep([(0.045, 0.01, 1.48), (0.04, 0.02, 2.3), (0.0, 0.05, TH)],
                     [0.25, 0.24, 0.22], BARK, segments=8)

    def r_of_z(zz):
        return 0.25 - 0.03 * (zz - 1.5) / 2.0

    ring_trunk_cx = 0.03
    rhomb_scales(bark, r_of_z, [1.65, 1.92, 2.19, 2.46, 2.73, 3.0, 3.27], 8, BARK_D, BARK,
                 depth=0.12, cx=ring_trunk_cx, cy=0.04, w=1.15, h=0.42)
    top = Vector((0.0, 0.05, TH))
    pattern = [0, 1, 2, 1, 0, 1, 2, 1, 0, 1, 2]       # 3 sus, 5 orizontal, 3 cazute
    rings = {0: (70.0, 1.2, 70.0, 1.0), 1: (40.0, 1.6, 40.0, 1.05), 2: (0.0, 1.5, -65.0, 1.0)}
    step = 360.0 / len(pattern)
    for k, ringk in enumerate(pattern):
        pe, pl, be, R = rings[ringk]
        _fan_leaf(leaves, bark, top, 12.0 + step * k, pe, pl, be, R, LEAF if k % 2 else LEAF2)
    for k in range(3):
        az = 360.0 * k / 3 + 100.0
        a = math.radians(az)
        h = Vector((math.cos(a), math.sin(a), 0.0))
        start = top + h * 0.2 + Vector((0, 0, -0.15))
        hub = top + h * 0.40 + Vector((0, 0, -0.40))
        bark.taper_sweep([start, start + h * 0.1 + Vector((0, 0, -0.15)), hub],
                         [0.06, 0.05, 0.04], BARK_D, segments=4)
        pleated_fan(leaves, hub, Vector((0.0, 0.0, -1.0)) + h * 0.15, h, 0.80, DRY, pleats=6,
                    span_deg=200.0, depth=0.06, th=0.04)
    return [leaves.to_object("Palm_Leaves"), bark.to_object("Palm_Bark")]


# ---------------------------------------------------------------------------
# bougainvillea
# ---------------------------------------------------------------------------

def build_bougainvillea():
    """Bougainvillea, varianta cu spatele plat (se lipeste de zid). Runda 4.

    LISTA DE ELEMENTE (din decuparea `bougainvillea.png`; fara nisipul de la
    baza):
      a) tufa joasa si lata, 2,4 x 1,6 m, spatele TAIAT PLAT in y = 0 (zidul),
         adancime ~0,9 m: 5 elipsoizi de miez verzi suprapusi
      b) FRUNZIS VERDE VIZIBIL (~45% din suprafata): ~26 ciorchini de frunze
         (~0,45-0,65 m) pe anvelopa, TROPICAL_GREEN 21
      c) ~72 CIORCHINI MICI de flori (0,2-0,35 m) FLAMINGO_PINK 31, pe varfurile
         ramurilor (normala spre +Y/sus), plus 10 revarsate peste marginea de
         jos / laterala
      d) fara nisip, fara zid
    Noduri: Bougainvillea_Leaves (21), Bougainvillea_Bloom (31,
    --allow-slots=31). Origine: baza peretelui, centrata pe X.
    """
    leaves, bloom = Builder(), Builder()
    ells = [(-0.75, 0.38, 0.55, 0.62, 0.42, 0.50), (0.0, 0.40, 0.70, 0.72, 0.46, 0.65),
            (0.78, 0.38, 0.52, 0.62, 0.42, 0.48), (-0.25, 0.30, 0.30, 0.8, 0.40, 0.32),
            (0.35, 0.32, 1.0, 0.55, 0.36, 0.42)]
    for (cx, cy, cz, rx, ry, rz) in ells:
        leaves.boulder((cx, cy, cz), (2 * rx * 0.85, 2 * ry * 0.85, 2 * rz * 0.9),
                       LEAF, seed=600 + int(cx * 10), segments=8, rings=3,
                       deviation=0.12)
    la = ellipsoid_anchors(ells, 12, 51, el_lo=-0.4, bury=0.88, max_n=20)
    foliage_clumps(leaves, None, la, 0.55, LEAF, LEAF, 51, tip_frac=0.0,
                   push=0.05, flat=0.55)
    ba = [(p, n) for p, n in ellipsoid_anchors(ells, 46, 52, el_lo=-0.3, bury=0.88)
          if n.y > 0.05 or p.z < 0.45]
    ba = ba[:96]
    foliage_clumps(bloom, None, ba, 0.31, BLOOM, BLOOM, 52, tip_frac=0.0,
                   push=0.20, flat=0.7, seg=6, rings=2, size_var=0.3)
    # revarsate: ciorchini care atarna peste marginea de jos / laterala
    spill = [(Vector((x, 0.55, z)),
              Vector((0.2 * math.copysign(1, x), 0.8, -0.3)).normalized())
             for x, z in ((-1.12, 0.28), (-1.0, 0.12), (-0.55, 0.10), (0.1, 0.08),
                          (0.6, 0.12), (1.0, 0.14), (1.12, 0.3), (-0.9, 0.5),
                          (0.95, 0.5), (0.3, 0.1))]
    foliage_clumps(bloom, None, spill, 0.26, BLOOM, BLOOM, 53, tip_frac=0.0,
                   push=0.0, flat=0.7, seg=6, rings=2)
    objs = [leaves.to_object("Bougainvillea_Leaves"),
            bloom.to_object("Bougainvillea_Bloom")]
    for o in objs:
        for v in o.data.vertices:
            v.co.x *= 0.80
            if v.co.y < 0.0:
                v.co.y = 0.0
    return objs


# ---------------------------------------------------------------------------
# export
# ---------------------------------------------------------------------------

ONLY = os.environ.get("OK_ONLY", "")


def _want(name):
    return not ONLY or ONLY == name


AO_PINE = dict(samples=22, dist=2.0, gradient="vertical", low=0.55, high=1.0,
               power=0.8, floor=0.25)
AO_SMALL = dict(samples=22, dist=0.9, gradient="vertical", low=0.55, high=1.0,
                power=0.85, floor=0.25)


def _emit(objs, path, ao, zmax):
    for o in objs:
        _norm(o)
    ao = dict(ao, z_range=(0.0, zmax))
    emit_ok(objs, path, ao, keep_xy=True, bevel=0.0, smooth_angle=48.0)
    # numele de noduri trebuie sa ramana curate (fara .001) intre piese
    for o in objs:
        me = o.data
        bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.meshes.remove(me)


if _want("cycad"):
    _emit(build_cycad(), "plants/cycad.glb", AO_SMALL, 2.4)
if _want("fan_palm"):
    _emit(build_fan_palm(), "plants/fan_palm.glb", AO_PINE, 6.2)
if ONLY == "_fan_leaf_test":  # doar la cerere explicita, niciodata in build-ul complet
    _emit(build_fan_leaf_test(), "plants/_fan_leaf_test.glb", AO_PINE, 3.0)
if _want("bougainvillea"):
    _emit(build_bougainvillea(), "plants/bougainvillea.glb", AO_SMALL, 1.7)

report_ok()
