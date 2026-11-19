"""Piesele noi ale garajului v2 (vitrina calda, dupa macheta dezvoltatorului).

Completeaza kitul din build_garage_bay.py (brief: docs/asset_briefs/garage_bay.md),
NU il inlocuieste: cutia, usa rulou, bancul, dulapul, butoiul si lada raman.
Acelasi contract: sloturi de paleta pe UV, AO copt in vertex colors, metri,
UN material per GLB (`Palette.world_material()` la instantiere).

  GarageShelving    interiors/garage_shelving.glb      raft metalic cu cutii
  GarageToolChest   interiors/garage_tool_chest.glb    dulap ROSU de scule pe rotile
  GarageJerrycan    interiors/garage_jerrycan.glb      canistra rosie
  GarageTireRack    interiors/garage_tire_rack.glb     raft cu cauciucuri in picioare
  GarageDoorFrame   interiors/garage_door_frame.glb    rama usii, dungi de avertizare
  GarageLamp        interiors/garage_ceiling_lamp.glb  lampa suspendata (+ nodul Glow)
  GarageTurntable   interiors/garage_turntable.glb     podiumul rotativ, raza 1 m
  GaragePosterFrame interiors/garage_poster_frame.glb  rama de afis, gol la mijloc
  GaragePegboard    interiors/garage_workbench_wall.glb panou de scule pe perete

Cifrele de triunghiuri se tiparesc la rulare; ca in kitul vechi, GUARD e un prag
de SURPRIZA (primitiva la rezolutie implicita), nu o tinta.

Doua abateri DECLARATE fata de garage_bay.md §4, cerute de macheta:
  - KERB_RED nu mai e "cel mult 2%": dulapul de scule si canistra sunt accentul
    cald al camerei (asa arata macheta). Tot KERB_RED (#BB3522), nu CAR_RED —
    sloturile 14-16 raman ale masinilor si verify_glb le respinge.
  - galbenul (dungi de avertizare, inelul podiumului) e CAR_YELLOW (#F2D03C),
    exceptie DECLARATA de la "14-16 sunt doar ale masinilor": macheta are
    galben de avertizare, iar SAND_LIGHT iesea mustar si inelul disparea pe
    placa gri. Garajul e un ecran de meniu, nu o pista: nicio caroserie nu
    concureaza aici cu decorul. Verificarea cere --allow-car-slots=Garage (prefixul nodurilor).

ATENTIE LA AXE (capcana care a intors de doua ori kitul vechi): exportul e
Y-up, adica **+Y din Blender devine -Z in Godot**. Toate piesele de aici au
FATA spre -Y in Blender = **+Z in Godot** (spre camera, care sta la z=+9), ca
dulapul si bancul din kitul vechi. Peretele din spatele unei piese e la +Y.

Rulare (constructie + randari de control):
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_garage_props_v2.py
    PREVIEW_OUT=<dir> D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_garage_props_v2.py \
        preview_garage_props_v2.py
Verificare:
    python tools/blender/verify_glb.py assets/models/interiors/garage_shelving.glb 6000
"""

import math
import bmesh
from mathutils import Matrix, Vector

# Galbenul de avertizare si "negrul" dungilor. Vezi nota din capul fisierului.
HAZARD_YELLOW = CAR_YELLOW
HAZARD_BLACK = ASPHALT
# Cromul de pe manere: cel mai deschis gri neutru din paleta.
CHROME = MARBLE_GREY
# Carton: doua tonuri, ca raftul sa nu fie un bloc de o singura culoare.
CARDBOARD = SAND_MID
CARDBOARD_DARK = LARCH_RUST
TAPE = SAND_LIGHT

_AXES = {
    "Z": (Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))),
    "Y": (Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0))),
    "X": (Vector((0, 1, 0)), Vector((0, 0, 1)), Vector((1, 0, 0))),
}


def lathe(b, profile, slots, segments=16, center=(0, 0, 0), axis="Z", closed=False):
    """Revolutie cu SLOT PE SEGMENT de profil (Builder.revolve are un singur slot).

    profile: [(raza, inaltime_pe_axa)]. O raza 0 da un singur varf (apex), deci
    un profil care incepe si se termina pe axa e un solid inchis (podiumul).
    `closed=True` leaga ultimul punct de primul: inel fara gaura pe axa
    (cauciuc, abajur cu grosime). slots: un slot sau unul per segment."""
    e1, e2, up = _AXES[axis]
    c = Vector(center)
    angles = [2.0 * math.pi * k / segments for k in range(segments)]
    rings = []
    for r, h in profile:
        if r <= 1e-6:
            rings.append([b.bm.verts.new(c + up * h)])
        else:
            rings.append([b.bm.verts.new(c + (e1 * math.cos(a) + e2 * math.sin(a)) * r + up * h)
                          for a in angles])
    n = len(profile)
    verts = [v for ring in rings for v in ring]
    for i in range(n if closed else n - 1):
        lo, hi = rings[i], rings[(i + 1) % n]
        slot = slots[i] if isinstance(slots, (list, tuple)) else slots
        if len(lo) == 1 and len(hi) == 1:
            continue
        for k in range(segments):
            j = (k + 1) % segments
            if len(lo) == 1:
                f = b.bm.faces.new((lo[0], hi[j], hi[k]))
            elif len(hi) == 1:
                f = b.bm.faces.new((lo[k], lo[j], hi[0]))
            else:
                f = b.bm.faces.new((lo[k], lo[j], hi[j], hi[k]))
            f[b.slot] = slot
    return verts


def striped_box(b, center, size, slot_a, slot_b, width, normal=(1.0, 1.0, 1.0)):
    """Cutie cu dungi DIAGONALE de avertizare, din fete, nu din textura.

    Un singur set de plane paralele cu normala (1, 1, 1) taie diagonal TOATE
    cele patru laturi verticale (pe fata x=const linia e y+z=ct, pe fata
    y=const e x+z=ct), iar dungile se continua peste colturi fiindca e acelasi
    plan. Fetele taiate sunt coplanare, deci bevelul (limitat pe unghi) nu le
    atinge: dungile raman nete. Slotul se da dupa banda in care cade centrul."""
    faces = b.box(center, size, slot_a)
    n = Vector(normal).normalized()
    verts = {v for f in faces for v in f.verts}
    edges = {e for f in faces for e in f.edges}
    geom = list(verts) + list(edges) + list(faces)
    ds = [n.dot(v.co) for v in verts]
    for k in range(math.floor(min(ds) / width) + 1, math.ceil(max(ds) / width)):
        res = bmesh.ops.bisect_plane(b.bm, geom=geom, dist=1e-5,
                                     plane_co=n * (k * width), plane_no=n)
        geom = [g for g in res["geom"] if g.is_valid]
    out = [g for g in geom if isinstance(g, bmesh.types.BMFace)]
    for f in out:
        band = math.floor(n.dot(f.calc_center_median()) / width)
        f[b.slot] = slot_a if band % 2 == 0 else slot_b
    return out


def yaw(deg):
    return Matrix.Rotation(math.radians(deg), 3, "Z")


# ========================================================== GarageShelving

SHELF_W, SHELF_D, SHELF_H = 2.4, 0.6, 2.6
SHELF_LEVELS = (0.12, 0.80, 1.48, 2.16)   # fata de jos a fiecarei polite
BOARD_T = 0.03
# gabaritele cutiilor (latime, adancime, inaltime): trei marimi, cum cere macheta
BOX = {"L": (0.52, 0.44, 0.40), "M": (0.40, 0.38, 0.30), "S": (0.30, 0.30, 0.22)}

# Compozitia e SCRISA, nu aleatoare: "aglomerat dar ordonat" se obtine din
# ritm (mare-mic-gol), iar un generator ar fi dat ori un zid, ori goluri
# random. Elemente: ("box", marime, slot, [marime stivuita deasupra]),
# ("cans", numar, [sloturi de eticheta]), ("gap", metri).
SHELF_FILL = [
    [("box", "L", CARDBOARD, None), ("gap", 0.04), ("box", "L", CARDBOARD_DARK, "S"),
     ("gap", 0.06), ("box", "M", CARDBOARD, None), ("gap", 0.08),
     ("cans", 2, (KERB_RED, PAINTED))],
    [("box", "M", CARDBOARD_DARK, None), ("gap", 0.03), ("box", "S", CARDBOARD, "S"),
     ("gap", 0.05), ("box", "M", CARDBOARD, None), ("gap", 0.18),
     ("box", "L", CARDBOARD, None)],
    [("box", "S", CARDBOARD, "S"), ("gap", 0.05), ("box", "L", CARDBOARD_DARK, None),
     ("gap", 0.07), ("cans", 1, (HAZARD_YELLOW,)), ("gap", 0.06),
     ("box", "M", CARDBOARD, None)],
    [("box", "M", CARDBOARD, None), ("gap", 0.22), ("box", "L", CARDBOARD, None),
     ("gap", 0.04), ("box", "S", CARDBOARD_DARK, None)],
]


def _carton(b, x, y, z, key, slot, jitter):
    w, d, h = BOX[key]
    b.box((x, y, z + h * 0.5), (w, d, h), slot, rotation=yaw(jitter))
    if key != "S":
        # banda de scotch peste capac, de la fata la spate: se vede de sus
        # (camera priveste coborata) si spune "cutie de carton", nu "bloc"
        b.box((x, y, z + h + 0.003), (0.07, d + 0.006, 0.008), TAPE,
              rotation=yaw(jitter))
    return w, h


def _paint_can(b, x, y, z, label):
    r, h = 0.085, 0.19
    b.cylinder((x, y, z + h * 0.5), r, h, CHROME, segments=10, axis="Z")
    b.cylinder((x, y, z + h * 0.45), r + 0.004, 0.1, label, segments=10, axis="Z")
    b.cylinder((x, y, z + h + 0.008), r - 0.01, 0.016, ASPHALT_EDGE, segments=10, axis="Z")
    return 2 * r


def build_shelving():
    b = Builder()
    hx, hy = SHELF_W * 0.5 - 0.03, SHELF_D * 0.5 - 0.03
    # montanti: profil in L simplificat la patrat de 6 cm, vopsit albastru-gri
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            b.box((sx * hx, sy * hy, SHELF_H * 0.5), (0.06, 0.06, SHELF_H), PAINTED)
            # talpa: picioarele raftului stau pe placute, nu direct pe beton
            b.box((sx * hx, sy * hy, 0.008), (0.11, 0.11, 0.016), ASPHALT_EDGE)
    for z in SHELF_LEVELS:
        # polita galvanizata + doua lonjeroane vopsite, fata si spate
        b.box((0.0, 0.0, z + BOARD_T * 0.5), (SHELF_W - 0.04, SHELF_D - 0.06, BOARD_T),
              ASPHALT_EDGE)
        for sy in (-1.0, 1.0):
            b.box((0.0, sy * hy, z - 0.02), (SHELF_W - 0.1, 0.045, 0.075), PAINTED)
    # contravantuiri in X pe capete (se vad din 3/4) si una lunga pe spate
    for sx in (-1.0, 1.0):
        for z0, z1 in ((0.2, 1.4), (1.4, 2.5)):
            b.beam((sx * hx, -hy, z0), (sx * hx, hy, z1), (0.025, 0.012), PAINTED,
                   up=(1, 0, 0))
    b.beam((-hx, hy, 0.2), (hx, hy, SHELF_H - 0.15), (0.03, 0.012), PAINTED, up=(0, 1, 0))
    b.beam((hx, hy, 0.2), (-hx, hy, SHELF_H - 0.15), (0.03, 0.012), PAINTED, up=(0, 1, 0))

    rnd = _lcg(17)
    x_lo = -SHELF_W * 0.5 + 0.1
    for z_board, fill in zip(SHELF_LEVELS, SHELF_FILL):
        z = z_board + BOARD_T
        x = x_lo
        for item in fill:
            kind = item[0]
            if kind == "gap":
                x += item[1]
            elif kind == "box":
                _, key, slot, stack = item
                w = BOX[key][0]
                # cutiile stau trase spre spate, cu jitter mic: un rand perfect
                # aliniat pe muchia politei citeste a randare, nu a magazie
                y = 0.25 - BOX[key][1] * 0.5 + (rnd() - 0.5) * 0.05
                jit = (rnd() - 0.5) * 6.0
                _, h = _carton(b, x + w * 0.5, y, z, key, slot, jit)
                if stack:
                    ws = BOX[stack][0]
                    _carton(b, x + w * 0.5 + (rnd() - 0.5) * 0.06, y + 0.02, z + h + 0.002,
                            stack, CARDBOARD_DARK if slot == CARDBOARD else CARDBOARD,
                            jit + (rnd() - 0.5) * 14.0)
                x += w
            elif kind == "cans":
                _, count, labels = item
                for i in range(count):
                    x += _paint_can(b, x + 0.085, -0.08 + i * 0.05, z, labels[i % len(labels)])
                    x += 0.02
    return b


# ========================================================= GarageToolChest

def _drawer_stack(b, x_w, front_y, z_lo, heights, gap):
    """Fronturi de sertar rosii pe un fond inchis, cu bara cromata de maner.
    Golul dintre sertare e ASPHALT: fara el, sase sertare de acelasi rosu se
    citesc ca un singur bloc la 456 px de vitrina."""
    z = z_lo + gap
    for h in heights:
        b.box((0.0, front_y - 0.015, z + h * 0.5), (x_w, 0.03, h), KERB_RED)
        # manerul: bara pe toata latimea, sus pe front (stilul dulapurilor mari)
        b.box((0.0, front_y - 0.042, z + h - 0.03), (x_w - 0.1, 0.024, 0.022), CHROME)
        z += h + gap
    return z


def build_tool_chest():
    b = Builder()
    W, D = 1.3, 0.65
    cast_h = 0.11
    # --- rotile: furca + roata pe axa X, patru colturi ---
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            cx, cy = sx * (W * 0.5 - 0.1), sy * (D * 0.5 - 0.1)
            b.cylinder((cx, cy, 0.048), 0.048, 0.035, ASPHALT, segments=10, axis="X")
            b.box((cx, cy, 0.07), (0.07, 0.07, 0.06), ASPHALT_EDGE)
            b.box((cx, cy, cast_h - 0.008), (0.12, 0.12, 0.016), ASPHALT_EDGE)
    # --- dulapul de jos: 1.3 x 0.65 x 1.0 ---
    body_lo, body_hi = cast_h, 0.97
    b.box((0.0, 0.0, (body_lo + body_hi) * 0.5), (W, D - 0.02, body_hi - body_lo), KERB_RED)
    front = -(D - 0.02) * 0.5
    b.box((0.0, front - 0.005, (body_lo + body_hi) * 0.5),
          (W - 0.1, 0.012, body_hi - body_lo - 0.08), ASPHALT)
    # sase sertare, cele de jos mai inalte (ca la dulapurile reale)
    _drawer_stack(b, W - 0.13, front - 0.011, body_lo + 0.03,
                  (0.17, 0.14, 0.11, 0.10, 0.09, 0.08), 0.014)
    # blatul: covoras de cauciuc, putin mai lat decat corpul
    b.box((0.0, 0.0, 0.985), (W + 0.04, D + 0.02, 0.03), ASPHALT)
    # maner lateral pe dreapta (bara cromata pe doua console)
    for sy in (-1.0, 1.0):
        b.box((W * 0.5 + 0.04, sy * 0.2, 0.8), (0.08, 0.03, 0.03), CHROME)
    b.cylinder((W * 0.5 + 0.075, 0.0, 0.8), 0.018, 0.46, CHROME, segments=8, axis="Y")

    # --- cutia de sus: 0.9 inaltime, putin mai ingusta si trasa spre spate ---
    top_lo = 1.0
    tw, td, ty = W - 0.06, 0.55, 0.04
    body_top = top_lo + 0.64
    b.box((0.0, ty, (top_lo + body_top) * 0.5), (tw, td, body_top - top_lo), KERB_RED)
    tfront = ty - td * 0.5
    b.box((0.0, tfront - 0.005, (top_lo + body_top) * 0.5),
          (tw - 0.1, 0.012, body_top - top_lo - 0.08), ASPHALT)
    _drawer_stack(b, tw - 0.13, tfront - 0.011, top_lo + 0.03,
                  (0.15, 0.13, 0.12, 0.11), 0.014)
    # rostul capacului: banda inchisa, apoi capacul care o depaseste putin
    b.box((0.0, ty, body_top + 0.008), (tw - 0.06, td - 0.06, 0.016), ASPHALT)
    lid_lo, lid_hi = body_top + 0.016, 1.9
    b.box((0.0, ty, (lid_lo + lid_hi) * 0.5), (tw + 0.02, td + 0.02, lid_hi - lid_lo),
          KERB_RED)
    b.box((0.0, tfront - 0.02, lid_lo + 0.05), (tw - 0.3, 0.024, 0.022), CHROME)
    # manere laterale pe cutia de sus
    for sx in (-1.0, 1.0):
        b.box((sx * (tw * 0.5 + 0.02), ty, body_top - 0.12), (0.04, 0.22, 0.03), CHROME)
    return b


# ========================================================== GarageJerrycan

def build_jerrycan():
    """Canistra clasica: corp plat, X ambutisat pe laturile late, trei manere
    sus, gura pe un colt. Laturile late privesc -Y/+Y in Blender = +Z/-Z in
    Godot, deci X-ul se vede din camera daca piesa nu e rotita."""
    b = Builder()
    W, D, H = 0.35, 0.17, 0.40
    b.box((0.0, 0.0, H * 0.5), (W, D, H), KERB_RED)
    # cordonul de sudura pe contur (canistrele au o nervura pe mijlocul grosimii)
    b.box((0.0, 0.0, H * 0.5), (W + 0.01, 0.02, H - 0.02), KERB_RED)
    # X-ul ambutisat pe ambele fete late
    for sy in (-1.0, 1.0):
        y = sy * (D * 0.5 + 0.004)
        for x0, x1 in ((-0.135, 0.135), (0.135, -0.135)):
            b.beam((x0, y, 0.04), (x1, y, H - 0.04), (0.032, 0.012), KERB_RED, up=(0, 1, 0))
    # cele trei manere: stalpisori + bara pe adancime, la x = -0.02 .. 0.12
    for x in (-0.01, 0.055, 0.12):
        for sy in (-1.0, 1.0):
            b.box((x, sy * 0.045, H + 0.025), (0.022, 0.02, 0.05), KERB_RED)
        b.box((x, 0.0, H + 0.058), (0.026, 0.12, 0.022), KERB_RED)
    # gura: teava scurta inclinata spre stanga + capac cu parghie
    tilt = Matrix.Rotation(math.radians(25), 3, "Y")
    spout_c = Vector((-0.12, 0.0, H + 0.03))
    sp = list({v for f in b.cylinder((0, 0, 0), 0.026, 0.07, KERB_RED, segments=10, axis="Z")
               for v in f.verts})
    bmesh.ops.rotate(b.bm, verts=sp, cent=(0, 0, 0), matrix=tilt.inverted())
    bmesh.ops.translate(b.bm, verts=sp, vec=spout_c)
    b.box((-0.135, 0.0, H + 0.068), (0.06, 0.05, 0.022), ASPHALT_EDGE, rotation=tilt.inverted())
    return b


# ========================================================== GarageTireRack

TIRE_R, TIRE_W = 0.34, 0.22
RIM_R = 0.20


def _tire(b, x, z, yaw_deg):
    """Cauciuc in picioare, axa pe X: din fata se vede banda de rulare, din 3/4
    flancul si janta. Profil de revolutie cu umeri tesiti (un cilindru drept
    ar citi ca o conserva)."""
    hw = TIRE_W * 0.5
    prof = [(RIM_R, -hw * 0.8), (RIM_R + 0.07, -hw), (TIRE_R - 0.012, -hw * 0.92),
            (TIRE_R, -hw * 0.62), (TIRE_R, hw * 0.62), (TIRE_R - 0.012, hw * 0.92),
            (RIM_R + 0.07, hw), (RIM_R, hw * 0.8)]
    vs = lathe(b, prof, ASPHALT, segments=16, center=(0, 0, 0), axis="X", closed=True)
    # janta: disc deschis in gaura, cu butuc inchis
    # Janta: disc cu ACELEASI 16 segmente ca anvelopa si raza putin sub gaura.
    # Prima versiune avea 12 segmente la raza gaurii: colturile dodecagonului
    # ieseau prin coardele hexadecagonului si janta parea zimtata.
    rd = TIRE_W * 0.35
    rim = lathe(b, [(0.0, -rd), (RIM_R - 0.006, -rd), (RIM_R - 0.006, rd), (0.0, rd)],
                CHROME, segments=16, axis="X")
    hub = lathe(b, [(0.0, -rd - 0.012), (0.06, -rd - 0.012), (0.06, rd + 0.012),
                    (0.0, rd + 0.012)], ASPHALT_EDGE, segments=8, axis="X")
    allv = list(set(vs) | set(rim) | set(hub))
    bmesh.ops.rotate(b.bm, verts=allv, cent=(0, 0, 0), matrix=yaw(yaw_deg))
    bmesh.ops.translate(b.bm, verts=allv, vec=Vector((x, 0.0, z)))


def build_tire_rack():
    b = Builder()
    W, D, H = 2.0, 0.5, 0.9
    hx = W * 0.5 - 0.03
    # cadrul: doi montanti pe fiecare capat, legati jos si sus
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            hgt = H if sy > 0 else 0.55
            b.box((sx * hx, sy * (D * 0.5 - 0.03), hgt * 0.5), (0.05, 0.05, hgt), PAINTED)
        b.box((sx * hx, 0.0, 0.1), (0.05, D - 0.06, 0.05), PAINTED)
        b.beam((sx * hx, -(D * 0.5 - 0.03), 0.53), (sx * hx, D * 0.5 - 0.03, H - 0.05),
               (0.045, 0.035), PAINTED, up=(1, 0, 0))
    # leagănul: doua tevi pe lungime pe care stau cauciucurile
    rail_z = 0.14
    cradle = 0.12
    for sy in (-1.0, 1.0):
        b.cylinder((0.0, sy * cradle, rail_z), 0.022, W - 0.04, PAINTED, segments=8, axis="X")
    # bara de sus din spate (raftul se prinde de perete) si eticheta inchisa
    b.box((0.0, D * 0.5 - 0.03, H - 0.03), (W - 0.04, 0.05, 0.06), PAINTED)
    # cauciucurile: centrul sta acolo unde cercul atinge ambele tevi
    zc = rail_z + 0.022 + math.sqrt(TIRE_R ** 2 - cradle ** 2)
    xs = (-0.74, -0.37, 0.0, 0.37, 0.74)
    yaws = (3.0, -2.0, 1.0, -4.0, 2.5)
    for x, a in zip(xs, yaws):
        _tire(b, x, zc, a)
    return b


# ========================================================= GarageDoorFrame

# Cotele vin din cutia veche (build_garage_bay.py): golul e 6 x 5 m, centrat pe
# x=0, iar acolo exista deja o rama TRIM de 0.22 (x 2.89..3.11, buiandrug
# z 4.89..5.11). Stalpii noi o ACOPERA: fata interioara la 2.88, nu la 3.0,
# altfel ramane o fasie albastra intre stalp si gol.
DF_IN = 2.88          # fata interioara a stalpului
DF_POST = 0.35        # sectiunea stalpului
DF_HEAD_LO = 4.88     # fata de jos a grinzii de sus
DF_HEAD_H = 0.36
DF_STRIPES = 1.2
# Adancimea: in GODOT stalpul iese 0.125 m din fata peretelui (fata
# interioara a peretelui e la z=-7.85 cand originea sta la z=-8). Construit in
# BLENDER, unde +Y devine -Z: deci intervalul y e [-0.275, +0.075].
DF_Y = -0.1


def build_door_frame():
    b = Builder()
    cx = DF_IN + DF_POST * 0.5
    for sx in (-1.0, 1.0):
        striped_box(b, (sx * cx, DF_Y, DF_STRIPES * 0.5), (DF_POST, DF_POST, DF_STRIPES),
                    HAZARD_YELLOW, HAZARD_BLACK, 0.17)
        up_h = DF_HEAD_LO - DF_STRIPES
        b.box((sx * cx, DF_Y, DF_STRIPES + up_h * 0.5), (DF_POST, DF_POST, up_h), PAINTED)
        # talpa de protectie la baza (stalpii de garaj au o papuca de otel)
        b.box((sx * cx, DF_Y, 0.03), (DF_POST + 0.05, DF_POST + 0.05, 0.06), ASPHALT)
        # ghidajele usii rulou: canal pe fata interioara a stalpului, in
        # planul peretelui (y=0 -> z=0 Godot), pe toata inaltimea golului
        b.box((sx * (DF_IN - 0.04), 0.0, DF_HEAD_LO * 0.5), (0.08, 0.12, DF_HEAD_LO),
              ASPHALT_EDGE)
        b.box((sx * (DF_IN - 0.055), 0.0, DF_HEAD_LO * 0.5), (0.05, 0.06, DF_HEAD_LO - 0.02),
              ASPHALT)
        # console care prind ghidajul de stalp
        for z in (0.6, 2.4, 4.2):
            b.box((sx * (DF_IN - 0.02), 0.0, z), (0.06, 0.16, 0.08), ASPHALT_EDGE)
    # grinda de sus: 6.7 m, depaseste stalpii cu 12 cm pe fiecare parte
    b.box((0.0, DF_Y, DF_HEAD_LO + DF_HEAD_H * 0.5), (6.7, DF_POST + 0.02, DF_HEAD_H), PAINTED)
    return b


# ============================================================== GarageLamp
#
# Originea e SUS (prinderea de tavan): geometria atarna pe -Z de la 0. In
# Godot: pozitia nodului = punctul de pe tavan, de ex. (x, 7, z).

LAMP_ROD = 0.8


def build_lamp_shade():
    b = Builder()
    b.cylinder((0, 0, -0.015), 0.07, 0.03, ASPHALT_EDGE, segments=12)   # rozeta
    b.cylinder((0, 0, -LAMP_ROD * 0.5), 0.012, LAMP_ROD - 0.02, ASPHALT, segments=6)
    b.cylinder((0, 0, -LAMP_ROD - 0.04), 0.05, 0.08, ASPHALT_EDGE, segments=12)  # dulia
    z0 = -LAMP_ROD - 0.05
    # abajurul: coaja cu grosime, exterior vopsit, interior email alb
    prof = [(0.075, z0 + 0.01), (0.12, z0 - 0.02), (0.30, z0 - 0.30),
            (0.315, z0 - 0.32), (0.295, z0 - 0.325), (0.285, z0 - 0.31),
            (0.10, z0 - 0.05), (0.06, z0 - 0.025)]
    slots = [PAINTED, PAINTED, PAINTED, PAINTED, FOAM_WHITE, FOAM_WHITE, FOAM_WHITE, PAINTED]
    lathe(b, prof, slots, segments=16, closed=True)
    return b


def build_lamp_glow():
    """Fata interioara a abajurului + becul, ca MESH SEPARAT numit `Glow`:
    Godot ii gaseste nodul dupa nume si ii pune un material emisiv. Coaja e
    pusa la 4 mm sub interiorul abajurului, ca sa nu se bata pe adancime."""
    b = Builder()
    z0 = -LAMP_ROD - 0.05
    a = Vector((0.10, z0 - 0.05))
    c = Vector((0.285, z0 - 0.31))
    d = (c - a).normalized()
    nrm = Vector((-d.y, d.x))
    if nrm.y > 0:
        nrm = -nrm     # spre interiorul conului: in jos si spre axa
    o1, o2 = nrm * 0.004, nrm * 0.010
    prof = [(a + o1).to_tuple(), (c + o1).to_tuple(), (c + o2).to_tuple(), (a + o2).to_tuple()]
    lathe(b, prof, FOAM_WHITE, segments=16, closed=True)
    # becul: para de 12 cm care coboara putin sub gura abajurului
    bulb = [(0.0, z0 - 0.335), (0.045, z0 - 0.315), (0.064, z0 - 0.26), (0.055, z0 - 0.19),
            (0.03, z0 - 0.15), (0.026, z0 - 0.06), (0.0, z0 - 0.04)]
    lathe(b, bulb, FOAM_WHITE, segments=10)
    return b


# ========================================================= GarageTurntable
#
# Raza 1.0 m: Godot scaleaza x/z uniform cu raza de care e nevoie (podiumul
# creste cu lungimea masinii), y ramane 0.22. Fara bevel din modificator:
# tesiturile sunt desenate in profil, ca sa se scaleze cu x/z si sa nu iasa o
# banda de 4 cm inmultita cu 3.

TT_H = 0.22
TT_PLATE = 0.205     # placa interioara, adancita 1.5 cm sub inel


def build_turntable():
    b = Builder()
    # Inelul galben e incadrat de doua linii inchise: SAND_LIGHT pe MARBLE_GREY,
    # sub lumina calda a vitrinei, se pierdea ca o dunga bej (randarea 1).
    prof = [(0.0, TT_PLATE), (0.79, TT_PLATE), (0.80, TT_PLATE), (0.845, TT_PLATE),
            (0.855, TT_PLATE), (0.885, TT_PLATE),
            (0.885, TT_H), (0.97, TT_H), (1.0, TT_H - 0.03),
            (1.0, 0.02), (0.985, 0.0), (0.0, 0.0)]
    # O singura tesitura de 45° pe muchia de sus: cu trei fatete mici (23°, 30°,
    # 37°, toate sub pragul de smooth) inelul iesea rotunjit ca un cauciuc.
    slots = [MARBLE_GREY, ASPHALT, HAZARD_YELLOW, ASPHALT, MARBLE_GREY, ASPHALT_EDGE,
             ASPHALT_EDGE, ASPHALT_EDGE, ASPHALT_EDGE, ASPHALT_EDGE, ASPHALT]
    lathe(b, prof, slots, segments=48)
    return b


# ======================================================= GaragePosterFrame
#
# Doar rama: golul din mijloc ramane gol, Godot pune acolo un quad cu imaginea.
# Originea: jos la mijloc, pe fata din SPATE (cea lipita de perete). Rama iese
# din perete spre camera: in Godot z in [0, +0.05] = in Blender y in [-0.05, 0].

PF_W, PF_H, PF_D, PF_B = 2.4, 1.6, 0.05, 0.09


def build_poster_frame():
    b = Builder()
    y = -PF_D * 0.5
    for sz in (0.0, 1.0):
        b.box((0.0, y, PF_B * 0.5 + sz * (PF_H - PF_B)), (PF_W, PF_D, PF_B), WOOD)
    for sx in (-1.0, 1.0):
        b.box((sx * (PF_W - PF_B) * 0.5, y, PF_H * 0.5), (PF_B, PF_D, PF_H - 2 * PF_B), WOOD)
    # bagheta interioara inchisa: da adancime golului si ascunde muchia imaginii
    t = 0.015
    iw, ih = PF_W - 2 * PF_B, PF_H - 2 * PF_B
    for sz in (-1.0, 1.0):
        b.box((0.0, -0.02, PF_H * 0.5 + sz * (ih - t) * 0.5), (iw, 0.04, t), LOG_DARK)
    for sx in (-1.0, 1.0):
        b.box((sx * (iw - t) * 0.5, -0.02, PF_H * 0.5), (t, 0.04, ih - 2 * t), LOG_DARK)
    return b


# ========================================================= GaragePegboard
#
# Panou de 2.0 x 1.2 cu scule agatate. Fara gauri: la distanta vitrinei un
# gratar de puncte de 2 cm iese sub un pixel si palpaie ca zgomot (exact ce a
# respins dezvoltatorul la stratul de detaliu, 17 nov 2026). Originea ca la
# afis: jos la mijloc, pe fata lipita de perete.

PB_W, PB_H, PB_D = 2.0, 1.2, 0.03


def _wrench(b, x, z, length, slot):
    y = -PB_D - 0.012
    b.box((x, y, z), (length * 0.13, 0.014, length), slot)
    for sz in (-1.0, 1.0):
        # capetele: un U deschis sus, un inel jos
        zc = z + sz * length * 0.5
        b.cylinder((x, y, zc), length * 0.13, 0.016, slot, segments=8, axis="Y")
    b.box((x, y - 0.002, z + length * 0.5 + length * 0.07), (length * 0.08, 0.02, length * 0.1),
          SAND_MID)


def build_pegboard():
    b = Builder()
    b.box((0.0, -PB_D * 0.5, PB_H * 0.5), (PB_W, PB_D, PB_H), SAND_MID)
    # rama vopsita
    for sz in (0.0, 1.0):
        b.box((0.0, -PB_D - 0.005, 0.025 + sz * (PB_H - 0.05)), (PB_W, 0.02, 0.05), PAINTED)
    for sx in (-1.0, 1.0):
        b.box((sx * (PB_W * 0.5 - 0.025), -PB_D - 0.005, PB_H * 0.5), (0.05, 0.02, PB_H - 0.1),
              PAINTED)
    y = -PB_D - 0.012
    # cheile: doua marimi
    _wrench(b, -0.78, 0.66, 0.42, CHROME)
    _wrench(b, -0.6, 0.7, 0.32, CHROME)
    # ciocanul: coada de lemn, cap de otel
    b.box((-0.3, y, 0.58), (0.045, 0.02, 0.48), WOOD)
    b.box((-0.3, y - 0.01, 0.85), (0.2, 0.05, 0.07), ASPHALT_EDGE)
    # surubelnite: maner rosu, tija cromata
    for i, x in enumerate((0.0, 0.12, 0.22)):
        hl = 0.14 - i * 0.02
        b.box((x, y, 0.9 - hl * 0.5), (0.04, 0.03, hl), KERB_RED if i != 1 else HAZARD_YELLOW)
        b.box((x, y, 0.9 - hl - 0.11), (0.01, 0.012, 0.22), CHROME)
    # cleste: doua brate incrucisate
    b.beam((0.40, y, 0.5), (0.52, y, 0.88), (0.025, 0.015), ASPHALT, up=(0, 1, 0))
    b.beam((0.56, y, 0.5), (0.44, y, 0.88), (0.025, 0.015), ASPHALT, up=(0, 1, 0))
    # fierastraul: panza trapezoidala + maner
    b.prism([(-0.30, 0.0), (0.30, 0.03), (0.30, 0.15), (-0.30, 0.15)], 0.008, CHROME,
            center=(0.5, y, 0.2))
    b.box((0.5 + 0.36, y, 0.27), (0.14, 0.03, 0.14), WOOD)
    # colac de cablu / furtun pe un carlig, pe dreapta sus
    b.torus((0.82, y - 0.02, 0.92), 0.13, 0.025, ASPHALT, major_seg=12, minor_seg=5, axis="Y")
    # carligele (o bucla mica deasupra fiecarei unelte)
    for x, z in ((-0.78, 0.98), (-0.6, 0.94), (-0.3, 0.9), (0.0, 0.94), (0.12, 0.94),
                 (0.22, 0.94), (0.48, 0.92), (0.5, 0.39), (0.82, 1.07)):
        b.box((x, -PB_D - 0.03, z), (0.012, 0.06, 0.012), ASPHALT_EDGE)
    return b


# ================================================================== export

GUARD = 2.0
AO_PROP = {"gradient": "vertical", "low": 0.72, "strength": 0.7, "floor": 0.5, "dist": 1.2}
# Raftul are interioare (intre polite); distanta mai scurta de AO, altfel
# fiecare cutie se intuneca de la polita de deasupra ca o pestera.
AO_SHELF = {"gradient": "vertical", "low": 0.78, "strength": 0.6, "floor": 0.5, "dist": 0.6}
AO_FLAT = {"gradient": "vertical", "low": 0.85, "strength": 0.5, "floor": 0.6, "dist": 0.6}
# Glow nu primeste AO: e suprafata emisiva, orice intunecare s-ar vedea ca pata.
AO_NONE = {"gradient": "none", "strength": 0.0, "floor": 1.0, "dist": 0.1, "samples": 4}

# (nume obiect, constructor, glb, referinta tri, bevel, unghi bevel, origine, ao)
# Mai multe obiecte cu acelasi glb pleaca in ACELASI fisier (lampa + Glow).
PIECES = [
    ("GarageShelving", build_shelving, "interiors/garage_shelving.glb", 3200, 0.02, 30.0, "base", AO_SHELF),
    ("GarageToolChest", build_tool_chest, "interiors/garage_tool_chest.glb", 2100, 0.025, 30.0, "base", AO_PROP),
    ("GarageJerrycan", build_jerrycan, "interiors/garage_jerrycan.glb", 900, 0.015, 30.0, "base", AO_PROP),
    ("GarageTireRack", build_tire_rack, "interiors/garage_tire_rack.glb", 3500, 0.02, 50.0, "base", AO_PROP),
    ("GarageDoorFrame", build_door_frame, "interiors/garage_door_frame.glb", 1200, 0.04, 30.0, "base_axis", AO_PROP),
    ("GarageLamp", build_lamp_shade, "interiors/garage_ceiling_lamp.glb", 500, 0.008, 50.0, "keep", AO_FLAT),
    ("Glow", build_lamp_glow, "interiors/garage_ceiling_lamp.glb", 300, 0.0, 30.0, "keep", AO_NONE),
    ("GarageTurntable", build_turntable, "interiors/garage_turntable.glb", 1000, 0.0, 30.0, "base", AO_FLAT),
    ("GaragePosterFrame", build_poster_frame, "interiors/garage_poster_frame.glb", 400, 0.015, 30.0, "base_axis", AO_FLAT),
    ("GaragePegboard", build_pegboard, "interiors/garage_workbench_wall.glb", 1500, 0.012, 30.0, "base_axis", AO_FLAT),
]

clear_built()

built = {}
order = []
for name, fn, path, baseline, bevel, bangle, origin, ao in PIECES:
    obj = fn().to_object(name)
    # smooth 40, nu 55 (implicit): banda de bevel e la 45° de fete, deci la 55
    # se netezea PESTE colt si cutiile de carton ieseau cu o pana de umbra pe
    # diagonala fetei mari (randarea 1). La 40 tesitura ramane muchie neta, iar
    # cilindrii de >= 10 segmente (36°) raman rotunzi.
    stats = finish(obj, bevel=bevel, bevel_angle=bangle, origin=origin, ao=ao,
                   smooth_angle=40.0)
    built.setdefault(path, []).append((obj, stats, baseline))
    if path not in order:
        order.append(path)

total = 0
for path in order:
    objs = [o for o, _, _ in built[path]]
    out, size = export_glb(objs, path)
    for obj, stats, baseline in built[path]:
        total += stats["tris"]
        flag = ""
        if stats["tris"] > baseline * GUARD:
            flag = "  <<< SARITURA (referinta %d)" % baseline
        lo = [min(v.co[i] for v in obj.data.vertices) for i in range(3)]
        hi = [max(v.co[i] for v in obj.data.vertices) for i in range(3)]
        # dimensiuni in termeni GODOT: x, y(=z Blender), z(=-y Blender)
        print("%-18s %5d tri  ao %.2f..%.2f  %6.1f KB  %s  godot x[%.3f,%.3f] y[%.3f,%.3f] z[%.3f,%.3f]%s" % (
            obj.name, stats["tris"], stats["ao_min"], stats["ao_max"], size / 1024.0, path,
            lo[0], hi[0], lo[2], hi[2], -hi[1], -lo[1], flag))
print("%-18s %5d tri" % ("TOTAL", total))
print("== garage_props_v2: gata ==")
