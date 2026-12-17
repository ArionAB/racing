"""Taxi „tin" — proba de masina generata cu Tripo (17 dec 2026).

Sursa: assets/blender/tripo/taxi_tin_raw.glb — Smart Mesh (Nexus v2) dintr-o
singura imagine de concept, cu textura 2K fara lumina coapta. Modelul vine ca
UN mesh cu ~100 de insule separate (roti, lampi, bare, scaune); scriptul asta
il aduce la contractul masinilor din joc, fara sa-i schimbe forma:

  vehicles/taxi_tin.glb
      Taxi_Body                 caroseria (materialul „TaxiTin")
      Taxi_Wheel_{Front,Rear}_{Left,Right}   originea in centrul rotii
      Taxi_Lamp_Head            lentilele farurilor (discuri noi, pe suprafata)
      Taxi_Lamp_Tail            stopurile (insulele rosii ale modelului)

Contract (scenes/cars/car.gd, car_lights.gd): copii directi ai radacinii,
„wheel" / „front" in nume, stanga masinii = +X, fata = +Z in glTF (-Y in
Blender), originea la sol sub mijlocul dintre punti. Jocul roteste modelul
cu 180° si da lampilor materialul lui emisiv.

Textura NU sta in GLB: scriptul o scoate din sursa, o repara prin proiectie
(numarul de pe capota, portbagajul, placuta — decalurile din
`taxi_tin_decals.py`, vezi `tripo_paint.py`) si o scrie alaturi, ca
vehicles/taxi_tin_albedo.jpg. Materialul jocului e
vehicles/taxi_tin_paint.tres, legat de „TaxiTin" in taxi_tin.glb.import —
acolo se regleaza finisajul, nu aici. Sursa texturii ramane 2K (pe ea se
proiecteaza decalurile), dar jocul o incarca la 1K: `process/size_limit=1024`
in taxi_tin_albedo.jpg.import.

Masina e latita cu WIDEN fata de sursa: conceptul e un roadster ingust, iar
in joc amprenta (`CarData.body_width`) e a taxiului.

Insulele se recunosc dupa POZITIE (centrul cutiei, in unitatile sursei), nu
dupa index: ordinea parcurgerii nu e un contract.

Rulare:
    python tools/blender/taxi_tin_decals.py        (doar daca schimbi decalurile)
    D:/Blender/blender.exe -b --factory-startup \
        --python tools/blender/build_taxi_tin.py
"""

import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tripo_paint as tp  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = os.path.join(ROOT, "assets", "blender", "tripo", "taxi_tin_raw.glb")
OUT = os.path.join(ROOT, "assets", "models", "vehicles", "taxi_tin.glb")
ALBEDO = os.path.join(ROOT, "assets", "models", "vehicles", "taxi_tin_albedo.jpg")
DECALS = os.path.join(ROOT, "assets", "blender", "tripo", "taxi_tin_decals")

PREFIX = "Taxi"
# Lungimea vizuala in joc (m). `CarData.body_length` al taxiului e 3.96.
LENGTH_M = 3.96
# Latirea fata de sursa (doar pe X). 1.82 m -> 2.00 m: cat taxiul vechi, si
# aproape de `body_width` (2.05), ca masina sa atinga ce loveste.
WIDEN = 1.10
# Raza rotii (m), cat a taxiului de pana acum. NU e cosmetica: jocul isi ia
# raza din inaltimea nodului rotii (`Car._wheel_radius`) si o pune in geometria
# suspensiei, deci o roata mai mica ar schimba mersul masinii odata cu modelul.
# Rotile sursei (0.31 m) cresc la cota asta, iar caroseria urca odata cu axul.
WHEEL_RADIUS_M = 0.38
# Centrele insulelor, in unitatile sursei (lungimea masinii = 1, fata = -Y,
# stanga = +X, sus = +Z). Toleranta de potrivire: TOL.
TOL = 0.012
WHEELS = {
    "Wheel_Front_Left": (0.1748, -0.3049, 0.0789),
    "Wheel_Front_Right": (-0.1792, -0.3049, 0.0789),
    "Wheel_Rear_Left": (0.1885, 0.2629, 0.0789),
    "Wheel_Rear_Right": (-0.1885, 0.2629, 0.0789),
}
TAILS = [(0.1677, 0.4504, 0.175), (-0.1724, 0.4504, 0.175)]
# Emblema de pe bot si cea de pe capota portbagajului: design propriu, fara
# embleme (iar cea din spate a iesit mazgalita din generare).
DELETE = [(-0.0024, -0.4502, 0.1882), (-0.0024, 0.4304, 0.1943)]
# Farurile: centrul si raza lentilei, masurate pe vederea din fata.
HEAD_CENTERS = [(0.157, 0.1826), (-0.157, 0.1826)]  # (x, z)
HEAD_RADIUS = 0.0245
HEAD_LIFT = 0.0007      # cat iese lentila noua in fata celei texturate
# Stopurile sunt mici pe concept; in joc se aprind la franare, deci cresc.
TAIL_SCALE = 1.3


def log(*a):
    print("TAXI_TIN", *a)


def islands(bm):
    """Insulele mesh-ului: lista de (varfuri, fete, centru, marime)."""
    seen = set()
    out = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        seen.add(v.index)
        vs = []
        while stack:
            a = stack.pop()
            vs.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b.index not in seen:
                    seen.add(b.index)
                    stack.append(b)
        mn = Vector((min(p.co.x for p in vs), min(p.co.y for p in vs), min(p.co.z for p in vs)))
        mx = Vector((max(p.co.x for p in vs), max(p.co.y for p in vs), max(p.co.z for p in vs)))
        faces = {f for p in vs for f in p.link_faces}
        out.append({"verts": vs, "faces": faces, "ctr": (mn + mx) / 2, "size": mx - mn})
    return out


def find(parts, ctr):
    c = Vector(ctr)
    best = min(parts, key=lambda p: (p["ctr"] - c).length)
    d = (best["ctr"] - c).length
    if d > TOL:
        raise SystemExit("TAXI_TIN: nicio insula la %s (cea mai apropiata la %.4f)" % (ctr, d))
    return best


def split_object(src, face_idx, name):
    """Un obiect nou cu doar fetele date (copie a sursei, restul sters)."""
    ob = src.copy()
    ob.data = src.data.copy()
    ob.name = name
    ob.data.name = name
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    drop = [f for f in bm.faces if f.index not in face_idx]
    bmesh.ops.delete(bm, geom=drop, context='FACES')
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def paint(me, img):
    """Repara textura prin proiectie; intoarce pixelii noi ([h,w,4], randul 0 jos)."""
    with open(os.path.join(DECALS, "decals.json"), encoding="utf-8") as f:
        spec = json.load(f)
    if abs(spec["widen"] - WIDEN) > 1e-6:
        raise SystemExit("TAXI_TIN: decalurile sunt desenate pentru WIDEN=%s" % spec["widen"])
    P, UV, N = tp.mesh_arrays(me)
    tex = tp.image_pixels(img).copy()
    for op in spec["ops"]:
        axis, thr = op["normal"]
        sel = N[:, tp.AXES[axis]] > thr
        src_img = bpy.data.images.load(os.path.join(DECALS, op["image"]))
        decal = tp.image_pixels(src_img)[::-1].copy()
        bpy.data.images.remove(src_img)
        if op["kind"] == "wipe":
            # Galbenul de pe caroserie, masurat langa locul sters (mediana).
            sm = op["sample"]
            col, cnt = tp.sample_color(P, UV, tex, N[:, tp.AXES[sm["axis"]]] > sm["thr"], sm)
            if cnt < 200:
                raise SystemExit("TAXI_TIN: proba de galben pentru %s e goala" % op["image"])
            decal[:, :, :3] = col
            log("galben", op["image"], "din", cnt, "texeli:",
                [int(round(float(c) * 255)) for c in col])
        n = tp.paint_decal(P, UV, tex, sel, decal, op["u_axis"], op["v_axis"], op["rect"],
                           box=op)
        log("decal %-16s texeli=%d" % (op["image"], n))
        if n == 0:
            raise SystemExit("TAXI_TIN: decalul %s n-a atins nimic" % op["image"])
    return tex


def lens_disc(bvh, cx, cz, radius, name, mat):
    """Lentila farului: un disc cu inele, asezat pe suprafata prin raze din fata."""
    rings, segs = 3, 20
    bm = bmesh.new()

    def hit(x, z, fallback_y):
        loc, _n, _i, _d = bvh.ray_cast(Vector((x, -2.0, z)), Vector((0, 1, 0)))
        y = loc.y if loc is not None else fallback_y
        return y

    y0 = hit(cx, cz, -0.45)
    center = bm.verts.new((cx, y0 - HEAD_LIFT, cz))
    prev = None
    for r in range(1, rings + 1):
        rr = radius * r / rings
        ring = []
        for s in range(segs):
            a = math.tau * s / segs
            x = cx + rr * math.cos(a)
            z = cz + rr * math.sin(a)
            y = hit(x, z, y0)
            # Marginea lentilei nu coboara mai mult de 1 cm sursa in spatele
            # centrului (raza care scapa pe langa far ar trage discul inapoi).
            y = min(y, y0 + 0.012)
            ring.append(bm.verts.new((x, y - HEAD_LIFT, z)))
        if prev is None:
            for s in range(segs):
                bm.faces.new((center, ring[(s + 1) % segs], ring[s]))
        else:
            for s in range(segs):
                bm.faces.new((prev[s], prev[(s + 1) % segs], ring[(s + 1) % segs], ring[s]))
        prev = ring
    bm.normal_update()
    # Normala spre fata (-Y).
    avg = sum((f.normal for f in bm.faces), Vector())
    if avg.y > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    # Un strat UV (gol), ca lentila sa foloseasca ACELASI material ca restul:
    # fara el exportatorul scrie o a doua varianta de material, fara textura.
    bm.loops.layers.uv.new("UVMap")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=RAW, merge_vertices=True)
    src = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
    # Sursa vine cu transformarea de import pe obiect; o coacem in mesh.
    src.data.transform(src.matrix_world)
    src.matrix_world.identity()
    mat = src.data.materials[0]
    mat.name = "TaxiTin"
    # Textura: reparata si scrisa langa GLB; materialul exportat ramane gol
    # (jocul il inlocuieste cu taxi_tin_paint.tres, prin .import).
    img = [n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE'][0]
    tex = paint(src.data, img)
    h, w = tex.shape[:2]
    out_img = bpy.data.images.new("taxi_tin_albedo", w, h, alpha=False)
    out_img.pixels.foreach_set(tex.ravel())
    out_img.filepath_raw = ALBEDO
    out_img.file_format = 'JPEG'
    out_img.save(quality=93)
    log("textura", ALBEDO, os.path.getsize(ALBEDO) // 1024, "KB")
    for n in [n for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE']:
        mat.node_tree.nodes.remove(n)

    bm = bmesh.new()
    bm.from_mesh(src.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    parts = islands(bm)
    log("insule", len(parts), "fete", len(bm.faces))

    groups = {}
    used = set()
    for name, ctr in WHEELS.items():
        p = find(parts, ctr)
        groups[name] = ({f.index for f in p["faces"]}, p["ctr"].copy())
        used |= groups[name][0]
    tail_faces = set()
    tail_parts = []
    for ctr in TAILS:
        p = find(parts, ctr)
        tail_faces |= {f.index for f in p["faces"]}
        tail_parts.append(p)
    used |= tail_faces
    dropped = set()
    for ctr in DELETE:
        dropped |= {f.index for f in find(parts, ctr)["faces"]}
    body_faces = {f.index for f in bm.faces} - used - dropped

    # Stopurile cresc in jurul propriului centru (in mesh-ul sursa, inainte de
    # despartire, ca sa ramana o singura cale de transformare).
    for p in tail_parts:
        c = p["ctr"]
        for v in p["verts"]:
            v.co = c + (v.co - c) * TAIL_SCALE
    bm.to_mesh(src.data)

    # Arborele de raze pe caroserie, pentru lentilele farurilor.
    body_bm = bmesh.new()
    body_bm.from_mesh(src.data)
    body_bm.faces.ensure_lookup_table()
    bmesh.ops.delete(body_bm, geom=[f for f in body_bm.faces if f.index not in body_faces],
                     context='FACES')
    bvh = BVHTree.FromBMesh(body_bm)

    objs = []
    body = split_object(src, body_faces, PREFIX + "_Body")
    objs.append(body)
    tail = split_object(src, tail_faces, PREFIX + "_Lamp_Tail")
    objs.append(tail)
    for name, (faces, ctr) in groups.items():
        ob = split_object(src, faces, PREFIX + "_" + name)
        # Originea in centrul rotii.
        ob.data.transform(Matrix.Translation(-ctr))
        ob.location = ctr
        objs.append(ob)
    heads = [lens_disc(bvh, cx, cz, HEAD_RADIUS, "lens", mat) for cx, cz in HEAD_CENTERS]
    # Cele doua lentile intr-un singur nod (car_lights imparte dupa semnul lui x).
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for h in heads:
        h.select_set(True)
    bpy.context.view_layer.objects.active = heads[0]
    bpy.ops.object.join()
    head = heads[0]
    head.name = PREFIX + "_Lamp_Head"
    head.data.name = head.name
    objs.append(head)
    body_bm.free()
    bm.free()
    bpy.data.objects.remove(src)

    # Scara si asezarea: lungimea = LENGTH_M, solul la z = 0, originea sub
    # mijlocul dintre punti.
    mn = Vector((1e9,) * 3)
    mx = Vector((-1e9,) * 3)
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            mn = Vector(map(min, mn, w))
            mx = Vector(map(max, mx, w))
    scale = LENGTH_M / (mx.y - mn.y)
    axle_y = (WHEELS["Wheel_Front_Left"][1] + WHEELS["Wheel_Rear_Left"][1]) / 2
    shift = Vector((-(mn.x + mx.x) / 2, -axle_y, -mn.z))
    M = Matrix
    grow = M.Diagonal((scale * WIDEN, scale, scale, 1.0))
    r_src = WHEELS["Wheel_Front_Left"][2] * scale
    lift = Vector((0.0, 0.0, WHEEL_RADIUS_M - r_src))
    for o in objs:
        loc = grow @ (o.location + shift)
        o.data.transform(grow)
        if "Wheel" in o.name:
            o.data.transform(M.Scale(WHEEL_RADIUS_M / r_src, 4))
            o.location = (loc.x, loc.y, WHEEL_RADIUS_M)
        else:
            o.data.transform(M.Translation(grow @ shift + lift))
            o.location = (0, 0, 0)
    log("roata %.3f -> %.3f m, caroseria urca %.3f" % (r_src, WHEEL_RADIUS_M, lift.z))
    for o in objs:
        tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = Vector((min(p.x for p in bb), min(p.y for p in bb), min(p.z for p in bb)))
        hi = Vector((max(p.x for p in bb), max(p.y for p in bb), max(p.z for p in bb)))
        log("%-24s tris=%5d loc=(%.3f %.3f %.3f) min=(%.2f %.2f %.2f) max=(%.2f %.2f %.2f)" % (
            o.name, tris, *o.location, *lo, *hi))
    log("scara", round(scale, 4))

    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True,
                              export_apply=True, export_yup=True,
                              export_image_format='AUTO')
    log("scris", OUT, os.path.getsize(OUT) // 1024, "KB")


main()
