"""Masoara locul din jurul capului soferului in cele 10 masini jucabile.

    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- probe_driver_fit.py -- --envelope
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- probe_driver_fit.py -- \
        --fit assets/models/vehicles/toy_driver_blue.glb [alt.glb ...]

Optiuni: `--cars buggy,monster` (doar unele masini), `--out <fisier>`.

TRANSFORMAREA (verificata in scenes/cars/car.gd, apply_data/_build_visual/
build_model): sub nodul `_visual` al masinii stau, FRATI, modelul masinii
(scala `model_scale`, rotit `model_rotation_deg` in jurul lui Y) si soferul
(`position = driver_seat`, FARA rotatie). Toate calculele de aici se fac in
spatiul Godot al soferului: origine pe scaun (driver_seat), -Z = fata (unde
priveste soferul), +Y = sus, -X = stanga soferului.

Importul glTF in Blender trece Y-up -> Z-up: Blender (x, y, z) = Godot
(x, -z, y), deci Godot = (bx, bz, -by) — aceeasi conventie ca
toy_driver_parts.seat_godot (dupa rotirea de 180 a masinii: (-bx, bz, by)).

--envelope: raze orizontale din axa capului (inaltimi 0.90-1.70, azimut 0 =
fata, 90 = stanga, 180 = spate) si raze verticale peste discuri de 0.20/0.30/
0.40 m; benzile se calculeaza pe o grila DESA (1 cm, 2 grade), completata cu
varfurile masinii din banda (o bara subtire intre doua raze tot se vede).
Iese in snapshots/soferi_v2/headroom_envelope.txt (+ grila bruta .csv).

--fit: piesa `Head` a fiecarui GLB de sofer, in repaus si pe extremele de
miscare din scenes/cars/driver.gd (compuse ca `_apply_pose`): raza din centrul
capului spre fiecare varf; daca loveste masina inainte, varful e IN caroserie
cu restul distantei. Iese in snapshots/soferi_v2/driver_fit.txt.
"""
import bpy
import math
import os
import re
import sys
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CAR_DIR = os.path.join(PROJECT_ROOT, "scenes", "cars", "data")
OUT_DIR = os.path.join(PROJECT_ROOT, "snapshots", "soferi_v2")
CARS = ["ambulance", "buggy", "bus", "firetruck", "hotrod", "monster", "muscle",
        "police_sports", "taxi", "tow_truck"]

FREE = 1.50          # raza „libera" (plafonul razelor orizontale)
MARGIN = 0.03
HEAD_C = Vector((0.0, 0.92, 0.0))   # centrul capului nou, spatiul soferului
NECK_Y = 0.70
TORSO_Y = 0.22

# Directii in spatiul Godot al soferului.
FWD = Vector((0.0, 0.0, -1.0))
LEFT = Vector((-1.0, 0.0, 0.0))
UP = Vector((0.0, 1.0, 0.0))

BANDS = [(0.90, 1.05), (1.05, 1.15), (1.15, 1.25), (1.25, 1.40), (1.40, 1.70)]
BRIM = (1.05, 1.20)
SECTORS = [("BACK", 135.0, 225.0), ("LEFT", 45.0, 135.0),
           ("RIGHT", 225.0, 315.0), ("FRONT", -45.0, 45.0)]
DISCS = [0.20, 0.30, 0.40]

# Miscarea (driver.gd): LEAN_MAX, PITCH_MAX, GLANCE_MAX_YAW; capul ia 0.5 din
# ruliu si 0.6 din tangaj. EXT: ruliul x1.35 in drift (aplicat DUPA clamp),
# privirea spre cine te-a lovit (_yaw_toward, clamp 1.1) si tresarirea
# (FLINCH_TORSO, capul +0.9 din ea), care nu erau in brief.
ROLL_MAX, PITCH_MAX, YAW_MAX = 0.38, 0.25, 0.9
ROLL_DRIFT, YAW_FIST, FLINCH = 0.38 * 1.35, 1.1, 0.30


# ------------------------------------------------------------------ utilitare

def godot_from_blender(v):
    return Vector((v.x, v.z, -v.y))


C3 = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))   # Blender -> Godot
C4 = C3.to_4x4()


def rot_y(deg):
    return Matrix.Rotation(math.radians(deg), 3, 'Y')


def from_euler_yxz(x, y, z):
    """Basis.from_euler(Vector3(x, y, z)) din Godot (ordinea implicita YXZ)."""
    return (Matrix.Rotation(y, 3, 'Y') @ Matrix.Rotation(x, 3, 'X')
            @ Matrix.Rotation(z, 3, 'Z'))


def tilt_basis(tilt):
    """Driver._tilt_basis: apleaca varful spre `tilt` (orizontal, |tilt| = rad)."""
    if tilt.length_squared < 1e-10:
        return Matrix.Identity(3)
    return Matrix.Rotation(tilt.length, 3, UP.cross(tilt).normalized())


def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
        for b in list(coll):
            if b.users == 0:
                coll.remove(b)


def import_glb(path):
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.context.scene.objects if o.type == 'MESH']


def parse_tres(path):
    txt = open(path, encoding="utf-8").read()
    ext = dict((m.group(2), m.group(1)) for m in re.finditer(
        r'\[ext_resource[^\]]*path="([^"]+)"[^\]]*id="([^"]+)"', txt))

    def field(name):
        m = re.search(r'^%s\s*=\s*(.+)$' % name, txt, re.M)
        return m.group(1).strip() if m else None

    mid = re.match(r'ExtResource\("([^"]+)"\)', field("model")).group(1)
    seat = [float(s) for s in re.match(r'Vector3\(([^)]*)\)', field("driver_seat")).group(1).split(",")]
    res = ext[mid]
    return {
        "model": os.path.join(PROJECT_ROOT, res.replace("res://", "")),
        "model_res": res,
        "rot": float(field("model_rotation_deg") or 0.0),
        "scale": float(field("model_scale") or 1.0),
        "seat": Vector(seat),
        "open": (field("open_cockpit") or "false") == "true",
    }


def import_scale_ok(glb):
    imp = glb + ".import"
    if not os.path.exists(imp):
        return "fara .import"
    txt = open(imp, encoding="utf-8").read()
    m = re.search(r'^nodes/root_scale=(.+)$', txt, re.M)
    if m and abs(float(m.group(1)) - 1.0) > 1e-6:
        return "root_scale=%s (IGNORAT de sonda!)" % m.group(1)
    return None


class CarGeo:
    """Triunghiurile masinii in spatiul Godot al soferului (origine pe scaun)."""

    def __init__(self, name, info):
        self.name = name
        self.info = info
        objs = import_glb(info["model"])
        rot = rot_y(info["rot"])
        seat = info["seat"]
        dg = bpy.context.evaluated_depsgraph_get()
        verts, polys, self.face_obj, self.obj_names = [], [], [], []
        self.vert_obj = []
        for oi, o in enumerate(objs):
            self.obj_names.append(o.name)
            ev = o.evaluated_get(dg)
            me = ev.to_mesh()
            mw = o.matrix_world
            base = len(verts)
            for v in me.vertices:
                g = godot_from_blender(mw @ v.co) * info["scale"]
                verts.append(rot @ g - seat)
                self.vert_obj.append(oi)
            me.calc_loop_triangles()
            for t in me.loop_triangles:
                polys.append(tuple(base + i for i in t.vertices))
                self.face_obj.append(oi)
            ev.to_mesh_clear()
        self.verts = verts
        self.bvh = BVHTree.FromPolygons(verts, polys, all_triangles=True)
        lo = Vector((min(v[i] for v in verts) for i in range(3)))
        hi = Vector((max(v[i] for v in verts) for i in range(3)))
        self.box = (lo, hi)

    def ray(self, origin, direction, dist):
        loc, _n, idx, d = self.bvh.ray_cast(origin, direction, dist)
        if loc is None:
            return None, None
        return d, self.obj_names[self.face_obj[idx]]


def az_dir(az_deg):
    a = math.radians(az_deg)
    return (FWD * math.cos(a) + LEFT * math.sin(a)).normalized()


def az_of(v):
    """Azimutul (grade, 0..360) al unui punct, in conventia de mai sus."""
    f = -v.z
    l = -v.x
    return math.degrees(math.atan2(l, f)) % 360.0


def in_sector(az, lo, hi):
    az = az % 360.0
    lo_m = lo % 360.0
    hi_m = hi % 360.0
    if lo_m <= hi_m:
        return lo_m - 1e-6 <= az <= hi_m + 1e-6
    return az >= lo_m - 1e-6 or az <= hi_m + 1e-6


def frange(a, b, step):
    n = int(round((b - a) / step))
    return [round(a + i * step, 4) for i in range(n + 1)]


# --------------------------------------------------------------- autoverificare

def self_check(geo):
    """Sezutul sub origine si spatarul in spate: daca lipsesc, axele sunt gresite."""
    d, part = geo.ray(Vector((0, 0.3, 0)), -UP, 2.0)
    seat_ok = d is not None and 0.2 <= d <= 0.45
    back_best = (None, None)
    for h in frange(0.30, 0.60, 0.05):
        bd, bp = geo.ray(Vector((0, h, 0)), -FWD, 2.0)
        if bd is not None and (back_best[0] is None or bd < back_best[0]):
            back_best = (bd, bp, h)
    back_ok = back_best[0] is not None and back_best[0] <= 0.5
    # Informativ: in fata, la aceeasi inaltime, trebuie sa fie mai mult loc
    # (picioarele, volanul) decat in spate — prinde o masina intoarsa.
    fd, fp = geo.ray(Vector((0, 0.45, 0)), FWD, 3.0)
    line = "  self-check %-14s seat below: %s  seat back behind: %s  [front @h0.45: %s]  -> %s" % (
        geo.name,
        ("%.3f m (%s)" % (d, part)) if d is not None else "NIMIC",
        ("%.3f m @h%.2f (%s)" % (back_best[0], back_best[2], back_best[1]))
        if back_best[0] is not None else "NIMIC",
        ("%.2f m" % fd) if fd is not None else "none",
        "OK" if seat_ok and back_ok else "PICA")
    return seat_ok and back_ok, line


# ------------------------------------------------------------------ envelope

def measure_car(geo):
    # Grila de raport (0.05 m, 15 grade) — pentru fisierul brut.
    grid = {}
    for h in frange(0.90, 1.70, 0.05):
        for az in range(0, 360, 15):
            d, _p = geo.ray(Vector((0, h, 0)), az_dir(az), FREE)
            grid[(h, az)] = d if d is not None else FREE
    # Grila desa pentru benzi: (h, az) -> (dist, piesa).
    dense = []
    for h in frange(0.90, 1.70, 0.01):
        for k in range(180):
            az = k * 2.0
            d, p = geo.ray(Vector((0, h, 0)), az_dir(az), FREE)
            if d is not None:
                dense.append((h, az, d, p))
    # Varfurile din cilindrul de interes (raza < FREE, 0.90..1.70).
    vpts = []
    for v, oi in zip(geo.verts, geo.vert_obj):
        r = math.hypot(v.x, v.z)
        if r < FREE and 0.85 <= v.y <= 1.75:
            vpts.append((v.y, az_of(v), r, geo.obj_names[oi]))

    def band_min(lo, hi, s_lo, s_hi):
        best = (FREE, "-")
        for h, az, d, p in dense:
            if lo - 1e-6 <= h <= hi + 1e-6 and in_sector(az, s_lo, s_hi) and d < best[0]:
                best = (d, p)
        for h, az, r, p in vpts:
            if lo <= h <= hi and in_sector(az, s_lo, s_hi) and r < best[0]:
                best = (r, p + "*")
        return best

    bands = {}
    for b in BANDS + [BRIM]:
        for sname, s_lo, s_hi in SECTORS:
            bands[(b, sname)] = band_min(b[0], b[1], s_lo, s_hi)
    # Profilul pe azimut in banda borului (pentru envelope polar).
    brim_prof = []
    for az in range(0, 360, 15):
        brim_prof.append(band_min(BRIM[0], BRIM[1], az - 7.5, az + 7.5)[0])

    # Plafonul: raze in sus din 1.00 peste discuri (grila de 2 cm) + varfuri.
    over = {}
    for R in DISCS:
        best = (None, "-")
        n = int(R / 0.02)
        for i in range(-n, n + 1):
            for j in range(-n, n + 1):
                x, z = i * 0.02, j * 0.02
                if x * x + z * z > R * R + 1e-9:
                    continue
                d, p = geo.ray(Vector((x, 1.00, z)), UP, 5.0)
                if d is not None and (best[0] is None or 1.00 + d < best[0]):
                    best = (1.00 + d, p)
        for v, oi in zip(geo.verts, geo.vert_obj):
            if v.y > 1.00 and math.hypot(v.x, v.z) <= R and (best[0] is None or v.y < best[0]):
                best = (v.y, geo.obj_names[oi] + "*")
        over[R] = best
    return grid, bands, brim_prof, over


def fmt_d(d):
    return " free" if d >= FREE - 1e-6 else "%5.2f" % d


def run_envelope(cars, out_path):
    lines = []

    def out(s=""):
        print(s)
        lines.append(s)

    out("HEADROOM ENVELOPE — spatiul soferului: origine pe scaun, 0 = fata, 90 = stanga, 180 = spate")
    out("Raza libera orizontala din axa capului (m, plafon %.2f = free); '*' = limitat de un varf, nu de raza." % FREE)
    out("Benzi pe grila desa (1 cm x 2 grade) + varfurile masinii din banda; plafonul peste discuri: grila de 2 cm.")
    out("")
    results = {}
    csv = ["car,height,azimuth_deg,free_radius_m"]
    for name in cars:
        info = parse_tres(os.path.join(CAR_DIR, name + ".tres"))
        warn = import_scale_ok(info["model"])
        geo = CarGeo(name, info)
        ok, line = self_check(geo)
        out("%s: %s rot=%.0f scale=%.2f seat=%s open_cockpit=%s%s" % (
            name, info["model_res"], info["rot"], info["scale"],
            tuple(round(c, 3) for c in info["seat"]), info["open"],
            ("  [" + warn + "]") if warn else ""))
        out(line)
        if not ok:
            out("  !! autoverificarea pica — masuratorile de mai jos NU sunt de incredere")
        grid, bands, prof, over = measure_car(geo)
        results[name] = (bands, prof, over, ok)
        for (h, az), d in sorted(grid.items()):
            csv.append("%s,%.2f,%d,%.3f" % (name, h, az, d))
        out("  %-11s %-22s %-22s %-22s %-22s" % ("band", "BACK", "LEFT", "RIGHT", "FRONT"))
        for b in BANDS:
            row = "  %.2f-%.2f  " % b
            for sname, _a, _b in SECTORS:
                d, p = bands[(b, sname)]
                row += " %s %-16s" % (fmt_d(d), (p if d < FREE else "")[:16])
            out(row)
        out("  overhead (hat top limit, m above seat): " + "   ".join(
            "r%.2f: %s" % (R, ("%.2f (%s)" % over[R]) if over[R][0] is not None else "free")
            for R in DISCS))
        out("")

    # ------------------------------------------------ cel mai rau caz pe masini
    def worst(cars_in, key_fn):
        best = (None, None, None)
        for c in cars_in:
            d, p = key_fn(results[c])
            if d is None:
                continue
            if best[0] is None or d < best[0]:
                best = (d, c, p)
        return best

    out("=" * 100)
    out("WORST CASE ACROSS ALL %d CARS (free radius m / car / part)" % len(cars))
    out("  %-11s %-24s %-24s %-24s %-24s" % ("band", "BACK", "LEFT", "RIGHT", "FRONT"))
    for b in BANDS:
        row = "  %.2f-%.2f  " % b
        for sname, _a, _b in SECTORS:
            d, c, p = worst(cars, lambda r, b=b, s=sname: r[0][(b, s)])
            row += " %s %-18s" % (fmt_d(d), (("%s/%s" % (c, p)) if d < FREE else "")[:18])
        out(row)
    for R in DISCS:
        d, c, p = worst(cars, lambda r, R=R: r[2][R])
        if d is None:
            out("  overhead r%.2f: no car surface above 1.00 in any car" % R)
        else:
            out("  overhead r%.2f: lowest car surface %.2f above seat — %s/%s" % (R, d, c, p))
    out("")

    # Clasamentul per celula cheie: cine e strans fata de restul.
    out("TIGHTEST CARS PER KEY CELL (brim band %.2f-%.2f and overhead)" % BRIM)
    keys = [("brim " + s, (lambda r, s=s: r[0][(BRIM, s)])) for s, _a, _b in SECTORS]
    keys += [("over r%.2f" % R, (lambda r, R=R: r[2][R])) for R in DISCS]
    for kname, fn in keys:
        vals = sorted((fn(results[c])[0] if fn(results[c])[0] is not None else 9.0, c) for c in cars)
        out("  %-12s " % kname + "  ".join("%s %.2f" % (c, d) if d < 9 else "%s free" % c
                                            for d, c in vals[:5]))
    out("")

    def envelope(cars_in, label):
        out("RECOMMENDED HAT ENVELOPE (%s; margin %.0f cm, rest pose, brim at %.2f-%.2f)" % (
            label, MARGIN * 100, BRIM[0], BRIM[1]))
        for sname, _a, _b in SECTORS:
            d, c, p = worst(cars_in, lambda r, s=sname: r[0][(BRIM, s)])
            if d >= FREE - 1e-6:
                out("  brim reach %-5s: free (no car surface within %.2f m)" % (sname, FREE))
            else:
                out("  brim reach %-5s: %.2f m from head axis  (limit: %s/%s at %.2f)" % (
                    sname, d - MARGIN, c, p, d))
        prof = [min(results[c][1][i] for c in cars_in) - MARGIN for i in range(24)]
        out("  brim polar (every 15 deg from front, CCW toward left): " +
            " ".join("%.2f" % x for x in prof))
        for R in DISCS:
            d, c, p = worst(cars_in, lambda r, R=R: r[2][R])
            if d is None:
                out("  crown r%.2f: top unlimited by any car" % R)
            else:
                out("  crown r%.2f: top <= %.2f m above seat  (limit: %s/%s at %.2f)" % (
                    R, d - MARGIN, c, p, d))
        out("")

    envelope(cars, "all %d cars" % len(cars))
    # Excluderi lacome: masina a carei scoatere castiga cel mai mult (suma pe
    # celulele cheie, plafonata la FREE), de doua ori.
    def score(cars_in):
        s = 0.0
        for _k, fn in keys:
            vals = [fn(results[c])[0] for c in cars_in]
            vals = [min(v, 2.5) if v is not None else 2.5 for v in vals]
            s += min(vals)
        return s

    remaining = list(cars)
    excluded = []
    base = score(remaining)
    for _ in range(2):
        gains = sorted(((score([c for c in remaining if c != x]) - base, x) for x in remaining),
                       reverse=True)
        g, x = gains[0]
        out("  greedy outlier: without %s the key cells gain %.2f m in total" % (x, g))
        if g < 0.10:
            break
        remaining.remove(x)
        excluded.append(x)
        base = score(remaining)
        envelope(remaining, "without " + ", ".join(excluded))

    os.makedirs(OUT_DIR, exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    with open(os.path.join(OUT_DIR, "headroom_grid.csv"), "w", encoding="utf-8") as f:
        f.write("\n".join(csv) + "\n")
    print("scris: %s" % out_path)


# ----------------------------------------------------------------------- fit

def load_driver(path):
    """Piesele soferului: rest (Matrix 4x4 Godot, fata de radacina) + varfurile
    Head in spatiul local al piesei (Godot)."""
    objs = import_glb(path)
    parts = {}
    for o in objs:
        key = o.name.split(".")[0]
        if key in ("Hips", "Torso", "Head", "Arm_L", "Arm_R", "Leg_L", "Leg_R"):
            parts[key] = o
    missing = [k for k in ("Hips", "Torso", "Head") if k not in parts]
    if missing:
        raise SystemExit("%s: lipsesc piesele %s (am: %s)" % (path, missing, [o.name for o in objs]))
    rest = {}
    for k, o in parts.items():
        if o.parent is not None and o.parent.type == 'MESH':
            print("  atentie: %s are parinte %s in GLB (driver.gd presupune frati)" % (k, o.parent.name))
        rest[k] = C4 @ o.matrix_world @ C4.inverted()
    head = parts["Head"]
    head_local = [C3 @ v.co for v in head.data.vertices]
    return rest, head_local


def pose_head_matrix(rest, roll, pitch, yaw, flinch=Vector((0, 0, 0))):
    """xf[Head] din Driver._apply_pose, cu Hips fara rotatie suplimentara."""
    def local(key, extra):
        r = rest[key]
        m = (r.to_3x3() @ extra).to_4x4()
        m.translation = r.translation
        return m
    e_torso = tilt_basis(flinch) @ from_euler_yxz(pitch, 0.0, roll)
    e_head = tilt_basis(flinch * 0.9) @ from_euler_yxz(pitch * 0.6, yaw, roll * 0.5)
    hips = local("Hips", Matrix.Identity(3))
    torso = hips @ rest["Hips"].inverted() @ local("Torso", e_torso)
    return torso @ rest["Torso"].inverted() @ local("Head", e_head)


def poses_nominal():
    out = []
    for roll in (-ROLL_MAX, -ROLL_MAX / 2, 0.0, ROLL_MAX / 2, ROLL_MAX):
        for pitch in (-PITCH_MAX, 0.0, PITCH_MAX):
            for yaw in (-YAW_MAX, -YAW_MAX / 2, 0.0, YAW_MAX / 2, YAW_MAX):
                out.append((roll, pitch, yaw, Vector((0, 0, 0))))
    return out


def poses_ext():
    out = []
    for roll in (-ROLL_DRIFT, 0.0, ROLL_DRIFT):
        for pitch in (-PITCH_MAX, 0.0, PITCH_MAX):
            for yaw in (-YAW_FIST, 0.0, YAW_FIST):
                out.append((roll, pitch, yaw, Vector((0, 0, 0))))
    for k in range(8):
        a = k * math.pi / 4
        out.append((0.0, 0.0, 0.0, Vector((math.sin(a), 0.0, math.cos(a))) * FLINCH))
    return out


def penetration(geo, verts, centre):
    worst, count = 0.0, 0
    for v in verts:
        dv = v - centre
        L = dv.length
        if L < 1e-6:
            continue
        d, _p = geo.ray(centre, dv / L, L)
        if d is not None:
            pen = L - d
            if pen > 1e-4:
                count += 1
                worst = max(worst, pen)
    return worst, count


def run_fit(glbs, cars, out_path):
    lines = []

    def out(s=""):
        print(s)
        lines.append(s)

    drivers = []
    for g in glbs:
        path = g if os.path.isabs(g) else os.path.join(PROJECT_ROOT, g)
        rest, head_local = load_driver(path)
        hm = rest["Head"]
        world = [hm @ v for v in head_local]
        lo = Vector((min(v[i] for v in world) for i in range(3)))
        hi = Vector((max(v[i] for v in world) for i in range(3)))
        centre = HEAD_C.copy()
        note = ""
        if not all(lo[i] < centre[i] < hi[i] for i in range(3)):
            centre = (lo + hi) / 2
            note = " (0,0.92,0 e in afara capului: centrul = mijlocul cutiei)"
        out("%s: Hips@%s Torso@%s Head@%s  head box y %.3f..%.3f, width x %.3f, depth z %.3f%s" % (
            os.path.basename(path),
            tuple(round(c, 3) for c in rest["Hips"].translation),
            tuple(round(c, 3) for c in rest["Torso"].translation),
            tuple(round(c, 3) for c in rest["Head"].translation),
            lo.y, hi.y, hi.x - lo.x, hi.z - lo.z, note))
        rot_rest = max(abs(rest[k].to_3x3()[i][j] - (1.0 if i == j else 0.0))
                       for k in ("Hips", "Torso", "Head") for i in range(3) for j in range(3))
        if rot_rest > 1e-4:
            out("  atentie: piesele au rotatie de repaus (abatere %.4f) — compusa ca in driver.gd" % rot_rest)
        drivers.append((os.path.basename(path), rest, head_local, centre))
    out("")

    nominal, ext = poses_nominal(), poses_ext()
    table = []
    for cname in cars:
        info = parse_tres(os.path.join(CAR_DIR, cname + ".tres"))
        geo = CarGeo(cname, info)
        ok, line = self_check(geo)
        out(line)
        for dname, rest, head_local, centre in drivers:
            rest_head = pose_head_matrix(rest, 0.0, 0.0, 0.0)
            c_rest_local = rest_head.inverted() @ centre
            res = []
            for poses in ([(0.0, 0.0, 0.0, Vector((0, 0, 0)))], nominal, ext):
                w, n, wp = 0.0, 0, None
                for p in poses:
                    m = pose_head_matrix(rest, *p)
                    pen, cnt = penetration(geo, [m @ v for v in head_local], m @ c_rest_local)
                    if pen > w or (pen == w and cnt > n):
                        w, n, wp = pen, cnt, p
                res.append((w, n, wp))
            table.append((dname, cname, res, ok))
    out("")
    out("DRIVER x CAR — max penetration of Head vertices through car surfaces (cm) / vertices")
    out("  rest | motion (roll +-%.2f, pitch +-%.2f, yaw +-%.2f) | ext (drift roll +-%.2f, yaw +-%.1f, flinch %.2f)" % (
        ROLL_MAX, PITCH_MAX, YAW_MAX, ROLL_DRIFT, YAW_FIST, FLINCH))
    out("  %-22s %-14s %-12s %-34s %-34s" % ("driver", "car", "rest", "motion (worst pose r/p/y)", "ext (worst pose r/p/y)"))
    for dname, cname, res, ok in table:
        cells = []
        for w, n, wp in res:
            s = "%5.1f cm /%4d" % (w * 100, n) if n else "    0"
            if n and wp is not None and (wp[0] or wp[1] or wp[2] or wp[3].length):
                s += " @%+.2f/%+.2f/%+.2f%s" % (wp[0], wp[1], wp[2],
                                                " fl" if wp[3].length else "")
            cells.append(s)
        out("  %-22s %-14s %-12s %-34s %-34s%s" % (dname, cname, cells[0], cells[1], cells[2],
                                                   "" if ok else "  [self-check PICA]"))
    out("")
    for dname, _r, _h, _c in drivers:
        rows = [(c, res) for d, c, res, _ok in table if d == dname]
        rest_clip = [(c, res[0][0]) for c, res in rows if res[0][1]]
        mot_clip = [(c, res[1][0]) for c, res in rows if res[1][1]]
        if rest_clip:
            v = "clips at rest in " + ", ".join("%s by %.1f cm" % (c, w * 100) for c, w in rest_clip)
        elif mot_clip:
            v = "fits all cars at rest; only clips in motion (" + ", ".join(
                "%s %.1f cm" % (c, w * 100) for c, w in mot_clip) + ")"
        else:
            ext_clip = [(c, res[2][0]) for c, res in rows if res[2][1]]
            v = "fits all cars at rest and in nominal motion" + (
                "; ext poses clip in " + ", ".join("%s %.1f cm" % (c, w * 100) for c, w in ext_clip)
                if ext_clip else "")
        out("VERDICT %s: %s" % (dname, v))
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("scris: %s" % out_path)


# ---------------------------------------------------------------------- main

def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    cars = list(CARS)
    out_path = None
    if "--cars" in args:
        cars = args[args.index("--cars") + 1].split(",")
    if "--out" in args:
        out_path = args[args.index("--out") + 1]
    if "--envelope" in args:
        run_envelope(cars, out_path or os.path.join(OUT_DIR, "headroom_envelope.txt"))
    elif "--fit" in args:
        i = args.index("--fit") + 1
        glbs = []
        while i < len(args) and not args[i].startswith("--"):
            glbs.append(args[i])
            i += 1
        if not glbs:
            raise SystemExit("--fit cere cel putin un GLB de sofer")
        run_fit(glbs, cars, out_path or os.path.join(OUT_DIR, "driver_fit.txt"))
    else:
        raise SystemExit("folosire: ... probe_driver_fit.py -- --envelope | --fit a.glb [b.glb ...]")


main()
