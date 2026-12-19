"""Plansa pentru kitul grotei v2 — randata DIN GLB-urile exportate.

Brief: docs/asset_briefs/cappadocia_grota_v2.md §4. Doua cadre:

  --corridor OUT.png   ansamblul de culoar: 6 module pe fiecare parte (doua cu
                       nisa), bolta pe ambele parti, bolovani, doua ulcioare in
                       nise, la capat poarta cu roata sub grinda. Camera de joc
                       (zona de pestera): ~6 m deasupra drumului, 9 m in spatele
                       masinii, privind inainte, FOV vertical 68°. Lumina ca in
                       joc: torte calde punctuale + ambient slab rece.
                       Langa el scrie OUT_vs_ref.png: acum | kit nou | referinta.
  --sheet OUT.png      foaia de piese, in rand, lumina neutra calda.

Atlasul real (assets/textures/palette_atlas.png) e pus pe toate piesele: GLB-ul
e exportat fara imagine (export_image_format="NONE"), deci materialul importat
ar iesi gri. Culoarea = atlas[slot] * vertex color, exact ca in joc.

Rulare (lacatul de randare e obligatoriu, e comun cu alte sesiuni):
    until mkdir D:/GameDev/.render_lock 2>/dev/null; do sleep 5; done
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- preview_cappadocia_grota.py \
        -- --corridor docs/asset_briefs/img/capp_grota_v2/kit_culoar.png
    rmdir D:/GameDev/.render_lock
"""

import math
import os
import sys

import bpy
from mathutils import Vector

_TEMPL = {}
GROTA = os.path.join(MODELS, "cappadocia", "grota")
IMG = os.path.join(PROJECT, "docs", "asset_briefs", "img", "capp_grota_v2")

POT_Z = -0.75            # ulciorul in nisa, Z local al peretelui
HALF_W = 4.25            # piciorul peretelui fata de axul drumului
VAULT_SPAN = 6.0         # semideschiderea nominala a boltii din GLB


def P(x, y, z):
    """Spatiul jocului (X drum, Y sus, +Z spre ax / dreapta) -> Blender."""
    return Vector((x, -z, y))


def _reset():
    _TEMPL.clear()
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.lights, bpy.data.cameras):
        for d in list(coll):
            if d.users == 0:
                coll.remove(d)


def _template(category_path, name):
    key = (category_path, name)
    if key in _TEMPL:
        return _TEMPL[key]
    path = os.path.join(category_path, name + ".glb")
    bpy.ops.import_scene.gltf(filepath=path)
    objs = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    assert len(objs) == 1, (name, objs)
    o = objs[0]
    me = o.data
    if me.color_attributes:
        me.color_attributes[0].name = "AO"
        me.color_attributes.active_color_index = 0
        me.color_attributes.render_color_index = 0
    # Importatorul aduce un material numit tot "PaletteAtlas", dar FARA imagine
    # (GLB-ul e exportat cu export_image_format="NONE"); atlas_material() l-ar
    # refolosi dupa nume si totul ar iesi alb. Se scoate inainte.
    for m in list(me.materials):
        if m is not None and m.name.startswith("PaletteAtlas") and not any(
                n.type == "TEX_IMAGE" and n.image for n in m.node_tree.nodes):
            bpy.data.materials.remove(m)
    me.materials.clear()
    me.materials.append(atlas_material())
    o.hide_render = True
    o.hide_viewport = True
    o.location = (0, 0, -500)
    _TEMPL[key] = o
    return o


def inst(name, x, y, z, rot_deg=0.0, scale=(1.0, 1.0, 1.0), folder=GROTA):
    """Instanta legata (acelasi mesh), cu pozitia in spatiul jocului.

    rot_deg: rotatie in jurul verticalei, in grade Blender (0 = fata spre +Z
    joc, adica spre -y Blender). `scale` e in spatiul LOCAL Blender (x, y, z):
    scalarea pe Z-ul jocului e scale[1].
    """
    t = _template(folder, name)
    o = t.copy()
    bpy.context.scene.collection.objects.link(o)
    o.hide_render = False
    o.hide_viewport = False
    o.location = P(x, y, z)
    o.rotation_mode = "XYZ"      # importatorul glTF lasa QUATERNION
    o.rotation_euler = (0.0, 0.0, math.radians(rot_deg))
    o.scale = scale
    return o


def wall_side(side, xs, niche_at, wall_face_z):
    """side=-1: peretele din stanga (Z joc = -HALF_W, fata spre +Z);
    side=+1: dreapta, rotit 180°."""
    rot = 0.0 if side < 0 else 180.0
    zfoot = side * HALF_W
    sv = HALF_W / VAULT_SPAN
    out = []
    for i, x in enumerate(xs):
        name = "cave_wall_niche" if i in niche_at else "cave_wall_bay"
        out.append(inst(name, x, 0.0, zfoot, rot))
        out.append(inst("cave_vault_haunch", x, 0.0, zfoot, rot, scale=(1.0, sv, 1.0)))
    return out


def _light_point(loc, energy, color, radius=0.12, name="Torch"):
    data = bpy.data.lights.new(name, type="POINT")
    data.energy = energy
    data.color = color
    data.shadow_soft_size = radius
    if hasattr(data, "use_shadow"):
        data.use_shadow = True
    ob = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = loc
    return ob


def _world(color, strength=1.0):
    scene = bpy.context.scene
    world = scene.world or bpy.data.worlds.new("GrotaWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (color[0], color[1], color[2], 1.0)
    bg.inputs[1].default_value = strength


def _ground(size, center, color):
    import bmesh
    me = bpy.data.meshes.new("PreviewGround")
    ob = bpy.data.objects.new("PreviewGround", me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    bm.to_mesh(me)
    bm.free()
    mat = bpy.data.materials.new("PreviewGroundMat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 1.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.0
    me.materials.append(mat)
    ob.location = center
    ob.scale = (size[0], size[1], 1.0)
    return ob


def _engine(scene, res):
    ids = [e.identifier for e in
           bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in ids \
        else "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    ee = scene.eevee
    for attr, val in (("taa_render_samples", 32), ("use_shadows", True),
                      ("shadow_ray_count", 2), ("shadow_step_count", 8)):
        if hasattr(ee, attr):
            setattr(ee, attr, val)


def _camera(loc, pitch_deg, vfov_deg, yaw_deg=-90.0):
    data = bpy.data.cameras.new("GrotaCam")
    cam = bpy.data.objects.new("GrotaCam", data)
    bpy.context.scene.collection.objects.link(cam)
    data.sensor_fit = "VERTICAL"
    data.angle_y = math.radians(vfov_deg)
    data.clip_start = 0.1
    data.clip_end = 300.0
    cam.location = loc
    cam.rotation_euler = (math.radians(90.0 - pitch_deg), 0.0, math.radians(yaw_deg))
    bpy.context.scene.camera = cam
    return cam


def corridor(path, res=(1280, 720), cam_h=6.0, pitch=7.0, back=9.0,
             compare=True, game_img="joc_r1_0717.png"):
    _reset()
    scene = bpy.context.scene
    # 6 module vizibile pe fiecare parte (+2 in spatele camerei, ca marginea
    # cadrului sa nu prinda capatul deschis al culoarului)
    xs = [-14.0 + 4.0 * i for i in range(8)]       # -14 .. 14
    niche_left, niche_right = {3, 6}, {4}
    niche_right_2 = {7}
    wall_side(-1, xs, niche_left, None)
    wall_side(+1, xs, niche_right | niche_right_2, None)

    # ulcioarele, in doua nise: prag la Y 0.55, gura nisei la Z -0.16, fundul
    # la -1.26 (spatiul local al peretelui) -> ulciorul la mijlocul adancimii
    zl = POT_Z
    inst("cave_pot", xs[3] + 0.05, 0.55, -HALF_W + zl, 15.0)
    inst("cave_pot", xs[4] - 0.05, 0.55, HALF_W - zl, 200.0)

    # bolovani la talpa peretelui
    rocks = [("cave_boulder_c", -9.3, -1, 0.55, 20), ("cave_boulder_a", -8.4, -1, 0.95, 70),
             ("cave_boulder_b", -2.6, -1, 0.65, 140), ("cave_boulder_a", 3.1, -1, 0.85, 10),
             ("cave_boulder_c", 9.0, -1, 0.60, 250), ("cave_boulder_b", -6.0, 1, 0.60, 300),
             ("cave_boulder_a", -5.1, 1, 0.95, 30), ("cave_boulder_c", 1.8, 1, 0.62, 95),
             ("cave_boulder_b", 6.4, 1, 0.65, 200), ("cave_boulder_a", 12.2, 1, 0.9, 120),
             ("cave_boulder_b", 12.9, -1, 0.7, 60)]
    for name, x, side, inset, rot in rocks:
        # fata iese acum pana la +0.9 (stalpii): bolovanii stau in fata ei
        inst(name, x, 0.0, side * (HALF_W - inset - 0.75), rot)

    # torte (piesa existenta din kit), cu becuri calde la flacara
    torch_dir = os.path.join(MODELS, "cappadocia", "props")
    warm = (1.0, 0.52, 0.22)
    # in retragerile modulelor fara nisa (stalpii stau pe rosturi)
    for (x, side) in ((-6.0, -1), (-6.0, 1), (2.0, -1), (6.0, 1), (14.0, -1),
                      (10.0, 1)):
        x = x + (0.15 if side < 0 else -0.15)
        zf = side * (HALF_W + 0.30)
        # torta: flacara spre +y Blender (= -Z joc); stanga o intoarce spre ax
        inst("torch", x, 0.35, zf, 180.0 if side < 0 else 0.0, folder=torch_dir)
        flame = P(x, 0.35 + 1.85, zf - side * 0.44)
        _light_point(flame, 260.0, warm)

    # capatul: doua blocuri cu golul porti, grinda, roata de piatra
    gate_x = 16.2
    for side in (-1, 1):
        inst("cave_wall_block", gate_x, 0.0, side * 3.75, -90.0)
        inst("cave_wall_block", gate_x, 4.0, side * 2.0, -90.0)
    inst("cave_wall_block", gate_x + 0.3, 7.0, 0.0, -90.0)
    inst("cave_timber_lintel", gate_x - 0.25, 3.45, 0.0, 90.0)
    inst("millstone_door", gate_x + 0.9, 1.5, 0.0, 90.0,
         folder=os.path.join(MODELS, "cappadocia", "structures"))
    _light_point(P(gate_x - 1.0, 2.4, -1.6), 120.0, warm, name="GateTorchL")
    _light_point(P(gate_x - 1.0, 2.4, 1.6), 120.0, warm, name="GateTorchR")

    _ground((80.0, 30.0), (0.0, 0.0, 0.0), (0.30, 0.17, 0.07))
    _world((0.030, 0.036, 0.050), 1.0)
    _engine(scene, res)
    scene.view_settings.exposure = 0.4
    # camera de joc: 9 m in spate, ~6 m sus, tinta pe masina (0.4 m)
    car_x = -3.0
    cam_x = car_x - back
    # tangajul masurat pe acum_gat_0717.png: punctul de fuga sta la ~60 px
    # deasupra centrului (720 px, FOV 68°) -> camera priveste ~7° in jos
    _camera(P(cam_x, cam_h, 0.0), pitch, 68.0)
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    if compare:
        compose(path, game_img)
    return path


def sheet(path, res=(1600, 900)):
    """Foaia de piese: randul din spate pereti/bolta/bloc, in fata piesele mici.
    Fetele vizibile privesc +Z joc (-y Blender), deci soarele vine din fata."""
    _reset()
    scene = bpy.context.scene
    for name, x in (("cave_wall_bay", 0.0), ("cave_wall_niche", 5.0),
                    ("cave_vault_haunch", 10.0), ("cave_wall_block", 15.5)):
        inst(name, x, 0.0, 0.0, 0.0)
    for name, x in (("cave_boulder_a", 1.0), ("cave_boulder_b", 2.4),
                    ("cave_boulder_c", 4.4), ("cave_pot", 6.4),
                    ("cave_timber_lintel", 12.0)):
        inst(name, x, 0.0, 4.5, 0.0)
    _ground((120.0, 120.0), (8.0, 0.0, 0.0), (0.42, 0.33, 0.22))
    _world((0.22, 0.21, 0.20), 1.0)
    sun_d = bpy.data.lights.new("SheetSun", type="SUN")
    sun_d.energy = 3.0
    sun_d.color = (1.0, 0.86, 0.70)
    sun_d.specular_factor = 0.0
    sun_d.angle = math.radians(3.0)
    sun = bpy.data.objects.new("SheetSun", sun_d)
    scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(52), 0.0, math.radians(28))
    _engine(scene, res)
    data = bpy.data.cameras.new("SheetCam")
    cam = bpy.data.objects.new("SheetCam", data)
    scene.collection.objects.link(cam)
    data.lens = 26.0
    cam.location = (9.0, -19.0, 8.5)
    look = (Vector((8.6, -1.0, 3.0)) - cam.location).normalized()
    cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def compose(path, game_img="joc_r1_0717.png"):
    """joc (runda precedenta) | kit nou | referinta, la aceeasi inaltime."""
    import numpy as np
    H = 540
    panels = []
    for p in (os.path.join(IMG, game_img), path,
              os.path.join(IMG, "ref_chatgpt.png")):
        img = bpy.data.images.load(p, check_existing=False)
        w, h = img.size
        nw = int(round(w * H / h))
        img.scale(nw, H)
        px = np.array(img.pixels[:], dtype=np.float32).reshape(H, nw, 4)
        panels.append(px)
        bpy.data.images.remove(img)
    gap = np.zeros((H, 8, 4), dtype=np.float32)
    gap[..., 3] = 1.0
    row = np.concatenate([panels[0], gap, panels[1], gap, panels[2]], axis=1)
    out = bpy.data.images.new("GrotaCompare", row.shape[1], H, alpha=True)
    out.pixels[:] = row.ravel()
    dst = os.path.splitext(path)[0] + "_vs_ref.png"
    out.filepath_raw = dst
    out.file_format = "PNG"
    out.save()
    print("compus:", dst)


args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if "--corridor" in args:
    p = args[args.index("--corridor") + 1]
    corridor(p if os.path.isabs(p) else os.path.join(PROJECT, p))
if "--refcam" in args:
    # vederea referintei (camera mai joasa, ~2.6 m): doar pentru comparatia
    # mar-la-mar cu ref_chatgpt.png; camera de joc ramane --corridor
    p = args[args.index("--refcam") + 1]
    corridor(p if os.path.isabs(p) else os.path.join(PROJECT, p), cam_h=2.6,
             pitch=2.0, back=6.0, game_img="joc_r1_0735.png")
if "--sheet" in args:
    p = args[args.index("--sheet") + 1]
    sheet(p if os.path.isabs(p) else os.path.join(PROJECT, p))
if not args:
    print("folosire: ... -- preview_cappadocia_grota.py -- --corridor OUT.png "
          "[--sheet OUT.png]")
