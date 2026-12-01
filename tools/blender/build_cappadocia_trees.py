"""Cappadocia -- PLOPII CU COROANA PUNCTATA (dec 2026; stilul Kyoto / San Francisco dus
in vaile de tuf, aceeasi specie si aceleasi cote ca in kitul satului din sep 2026).

  cappadocia/plants/poplar_a.glb   plop piramidal 12,23 m, fus de ~2,0 m
  cappadocia/plants/poplar_b.glb   plop piramidal 15,23 m, fus de ~2,5 m

Inlocuieste cei doi plopi-revolve ai lui `build_cappadocia_village.py` (care pastreaza
casele, recuzita, via, tufa uscata si porumbelul). Fisierele, inaltimile si latimile
raman cele vechi: generatoarele de decor (tools/gen_decor_capp_{a,b}.gd) scaleaza dupa
HEIGHT 12,23 / 15,23 si BASE_R 1,00 / 1,24.

Arborele punctat are patru noduri (contractul din Palette.CROWN_PREFIX):
  `*_Trunk`   trunchi + bratele care urca lipite de el, pe atlas (LOG_DARK, ca in kitul vechi)
  `*_Crown`   masa de departe: fusul vechi, revolve; WorldProp o ascunde pe arborii pusi ca nod
  `*_Core`    miezul neluminat: acelasi fus, strans, continuu pe toata inaltimea coroanei;
              el arunca umbra (cardurile nu) si tine masa de departe
  `*_Leaves`  cardurile punctate (assets/shaders/leaf_cards.gdshader)
Nodurile incep cu `Poplar_A_` / `Poplar_B_`: kitul vechi avea `Poplar_A` / `Poplar_B`
(un singur nod), iar maparea din world_prop.gd cheie pe stem + prefix de nume de nod.

Specia (decizia coordonatorului, dec 2026): PLOPUL PIRAMIDAL (de Lombardia), cel din
vaile Cappadociei. Silueta de FUS e totul: coloana inalta si ingusta (6:1), cu varf
ascutit, coroana care incepe jos (1,5 m) si e deasa pe toata inaltimea. Un plop lat e un
stejar. Pernele sunt elipsoide INGUSTE si ALUNGITE pe verticala, stivuite pe axa, usor
decalate, care se ating (arbore de masa, nu de aer: lectia Fiordland). Sub ele, un miez
continuu (fusul strans), ca de departe randul sa ramana fusuri pline.

Lumina cardurilor: nu `sf_leaf_cards` (lumina pe CIORCHINE: crestet luminat, burta
umbrita). Pe o coloana de perne stivuite, asta ar desena dungi orizontale — o insiruire
de margele. Aici normala masei e a FUSULUI (radiala din axa, aplecata dupa panta
profilului), amestecata cu cea a pernei doar cat sa ramana smocurile, iar valoarea vine
din inaltimea in coroana (baza in umbra, varful in soare). Contractul cu shaderul e
identic (straturile card_o / card_s / card_n / card_c, aceeasi `card_post`).

Rulare:
    D:/Blender/blender.exe --background --factory-startup \\
        --python tools/blender/run_build.py -- build_cappadocia_trees.py
"""

import math
from mathutils import Vector

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "sf_plant_shapes.py"), encoding="utf-8").read())

BARK = LOG_DARK                # 28: trunchiul din kitul vechi (TIMBER)
GREEN = TROPICAL_GREEN         # 21: fusul vechi; masa de departe si miezul

AO_TREE = dict(gradient="vertical", samples=16, dist=4.0, low=0.55, high=1.0,
               power=0.8, floor=0.30)
SMOOTH_TREE = {"_Trunk": 70.0, "_Crown": 80.0}

# Cardurile: (verde de baza, sclipirile de pe partea din soare), culoare ABSOLUTA (sRGB).
# Tinta e coroana veche masurata pe captura „inainte" (slotul 21 + benzile 12/13).
POPLAR_CARDS = ("48701E", "809A3C")

# Profilul fusului vechi (masurat pe poplar_a.glb, fara bevel): (fractie din inaltime,
# fractie din raza maxima). Coroana incepe la 0,12 H, e cea mai lata la 0,46 H, varful e
# ascutit. Aceleasi cote pe ambele variante (b = a x 1,245).
PROFILE = [(0.12, 0.17), (0.26, 0.72), (0.46, 1.00), (0.66, 0.92), (0.84, 0.58), (1.00, 0.0)]

# (inaltimea finala dupa export, raza maxima a fusului) din GLB-urile vechi
DIMS = {0: (12.23, 0.997), 1: (15.23, 1.238)}

CARD_AREA = {}

clear_built()


def _prof(t):
    """Raza relativa a fusului la fractia t din inaltimea arborelui."""
    if t <= PROFILE[0][0]:
        return PROFILE[0][1]
    for (t0, r0), (t1, r1) in zip(PROFILE, PROFILE[1:]):
        if t <= t1:
            return r0 + (r1 - r0) * (t - t0) / (t1 - t0)
    return 0.0


def _slope(t, H, R):
    """dr/dz al fusului la fractia t (pentru normala masei)."""
    e = 0.01
    return (_prof(min(1.0, t + e)) - _prof(max(0.0, t - e))) * R / (2.0 * e * H)


def spindle_cards(b, pads, slot, count, base_hex, accent_hex, H, R, seed=0,
                  size=(0.6, 0.8), shell=(0.82, 1.06), spray=0.05, below=0.55,
                  accent=0.15, pad_mix=0.40, shade_lo=0.50):
    """Cardurile punctate ale unui fus (vezi docstringul modulului).

    Diferente fata de `sf_leaf_cards`:
      - normala masei = normala FUSULUI la cota punctului (radiala din axa Z, aplecata
        dupa panta profilului), amestecata cu `pad_mix` din gradientul pernei;
      - valoarea = 0,75 inaltimea in coroana + 0,25 crestetul pernei: baza fusului in
        umbra, varful in soare, fara dungi orizontale la fiecare perna;
      - sclipirile cresc spre varf si pe partea dinspre soare a fusului e shaderul
        care lumineaza (normala), nu culoarea.
    Restul (ingroparea in pernele vecine, inclinarea minima, umbra rece) e ca acolo."""
    rnd = _lcg(seed * 7919 + 13)
    bm = b.bm
    lay = {}
    for name in ("card_o", "card_s", "card_n", "card_c"):
        lay[name] = bm.verts.layers.float_vector.get(name) or bm.verts.layers.float_vector.new(name)
    base = _srgb_hex_to_linear(base_hex)
    acc = _srgb_hex_to_linear(accent_hex) if accent_hex else None
    z_lo = min(p[2] - p[6] for p in pads)
    z_hi = max(p[2] + p[5] for p in pads)
    z_span = max(z_hi - z_lo, 1e-6)
    weights = [p[3] * p[4] + p[3] * p[5] + p[4] * p[5] for p in pads]
    wsum = sum(weights)
    min_tilt = math.sin(math.radians(6.0))
    verts = []
    made = 0
    for k, (cx, cy, cz, ax, ay, azu, azd) in enumerate(pads):
        want = int(round(count * weights[k] / wsum))
        got = 0
        tries = 0
        while got < want and tries < want * 16:
            tries += 1
            uz = 2.0 * rnd() - 1.0
            ph = 2.0 * math.pi * rnd()
            ur = math.sqrt(max(0.0, 1.0 - uz * uz))
            ux, uy = ur * math.cos(ph), ur * math.sin(ph)
            if uz < -0.3 and rnd() > below:
                continue
            is_spray = rnd() < spray
            s = shell[0] + rnd() * (shell[1] - shell[0])
            if is_spray:
                s = shell[1] + rnd() * 0.15
            az = azu if uz >= 0.0 else azd
            p = Vector((cx + ax * ux * s, cy + ay * uy * s, cz + az * uz * s))
            buried = False
            for j, q in enumerate(pads):
                if j == k:
                    continue
                qz = q[5] if p.z >= q[2] else q[6]
                e = ((p.x - q[0]) / q[3]) ** 2 + ((p.y - q[1]) / q[4]) ** 2 + ((p.z - q[2]) / qz) ** 2
                if e < 0.55:
                    buried = True
                    break
            if buried:
                continue
            tz = min(1.0, max(0.0, p.z / H))
            hd = Vector((p.x, p.y, 0.0))
            if hd.length < 1e-4:
                hd = Vector((ux, uy, 0.0))
            hd.normalize()
            sp = Vector((hd.x, hd.y, -_slope(tz, H, R))).normalized()
            if tz > 0.95:       # varful: normala spre cer, nu orizontala
                sp = (sp + Vector((0, 0, 1.2))).normalized()
            grad = Vector((ux / ax, uy / ay, uz / az)).normalized()
            nm = (sp * (1.0 - pad_mix) + grad * pad_mix).normalized()
            hz = math.hypot(nm.x, nm.y)
            if hz < min_tilt:
                a = 2.0 * math.pi * rnd()
                sz = 1.0 if nm.z >= 0.0 else -1.0
                nm = Vector((math.cos(a) * min_tilt, math.sin(a) * min_tilt,
                             sz * math.sqrt(1.0 - min_tilt * min_tilt)))
            hw = (size[0] + rnd() * (size[1] - size[0])) * 0.5 * (0.6 if is_spray else 1.0)
            # spre varf cardurile se micsoreaza odata cu fusul (varful ramane ascutit)
            hw *= max(0.55, min(1.0, 0.45 + _prof(tz)))
            hh = hw * (0.95 + rnd() * 0.35)      # usor alungite pe verticala
            tg = min(1.0, max(0.0, (p.z - z_lo) / z_span))
            tl = 0.5 + 0.5 * uz
            depth = min(1.0, max(0.0, (s - shell[0]) / (shell[1] - shell[0])))
            t = 0.75 * tg + 0.25 * tl
            v = (shade_lo + (1.0 - shade_lo) * t ** 0.85) * (0.84 + 0.16 * depth) * (0.86 + 0.14 * rnd())
            v = min(1.0, max(0.28, v))
            col = Vector((base[0] * v * (0.72 + 0.28 * v), base[1] * v, base[2] * v * (0.92 + 0.08 * v)))
            if acc is not None and rnd() < accent * (0.10 + 1.4 * tg * tg) * (0.6 + 0.8 * max(0.0, -hd.x)):
                col = acc * max(v, 0.86)
            sd = Vector((rnd(), rnd(), 0.0))
            t1 = Vector((0, 0, 1)).cross(nm).normalized()
            t2 = nm.cross(t1)
            quad = []
            for (sa, sb) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                bv = bm.verts.new(p + t1 * (hw * sa) + t2 * (hh * sb))
                bv[lay["card_o"]] = Vector((hw * sa, hh * sb, 0.0))
                bv[lay["card_s"]] = sd
                bv[lay["card_n"]] = nm
                bv[lay["card_c"]] = col
                quad.append(bv)
            bm.faces.new(quad)
            verts.extend(quad)
            got += 1
        made += got
    b._tag(verts, slot)
    return made


def _card_area(obj):
    return sum(p.area for p in obj.data.polygons)


def build_poplar(variant):
    """Trunchi drept si subtire, vizibil doar sub 1,5 m; bratele urca LIPITE de el (de
    aici fusul). Coroana: pe fiecare etaj (~1,1 m) o perna centrala alungita si doua
    perne laterale alternante, mai mici, care rup conturul in smocuri verticale (flacara,
    nu margele). Toate se intrepatrund: fus plin, fara cer printre etaje."""
    H, R = DIMS[variant]
    k = H / 12.23
    rnd = _lcg(911 + variant * 53)
    tr, cr, co, lv = Builder(), Builder(), Builder(), Builder()

    # trunchiul (ca in kitul vechi) + o talpa scurta
    tr.taper_sweep([(0.0, 0.0, 0.0), (0.0, 0.0, H * 0.22), (0.02, 0.0, H * 0.55)],
                   [0.27 * k, 0.18 * k, 0.11 * k], BARK, segments=7)
    root_flare(tr, 0.26 * k, 4, BARK, seed=17 + variant, height=0.40 * k, reach=1.5,
               thick=0.10 * k, segments=5)
    # bratele fastigiate: pleaca din trunchi sub coroana si urca aproape verticale
    for i in range(5):
        a = 2.0 * math.pi * i / 5 + rnd() * 0.5
        z0 = H * (0.10 + 0.05 * i)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        r_at = _prof(min(0.6, z0 / H + 0.18)) * R
        p0 = Vector((0.0, 0.0, z0))
        p1 = d * (r_at * 0.35) + Vector((0.0, 0.0, z0 + H * 0.10))
        p2 = d * (r_at * 0.45) + Vector((0.0, 0.0, z0 + H * 0.24))
        limb(tr, [p0, p1, p2], 0.075 * k, 0.03 * k, BARK, segments=4)

    # perne: elipsoide inguste, alungite pe verticala, pe etaje
    pads = []
    step = 1.05 * k
    z = H * 0.15
    lvl = 0
    while z < H * 0.93:
        t = z / H
        r = _prof(t) * R
        jx, jy = (rnd() - 0.5) * 0.12 * r, (rnd() - 0.5) * 0.12 * r
        ax = max(0.26 * k, r * 0.64)
        pads.append((jx, jy, z, ax, ax * (0.90 + rnd() * 0.15),
                     0.85 * k, 0.70 * k))
        if r > 0.45 * R:
            ph = rnd() * 0.6 + lvl * 2.4
            for j in range(2):
                a = ph + j * math.pi * (0.85 + rnd() * 0.3)
                off = r * (0.28 + rnd() * 0.06)
                sa = r * (0.44 + rnd() * 0.08)
                pads.append((jx + math.cos(a) * off, jy + math.sin(a) * off,
                             z + (rnd() - 0.3) * 0.5 * k, sa, sa * (0.9 + rnd() * 0.15),
                             0.75 * k, 0.60 * k))
        z += step * (0.92 + rnd() * 0.16)
        lvl += 1
    # varful: o perna ingusta si inalta, ca fusul sa se inchida ascutit
    pads.append((0.0, 0.0, H * 0.955, 0.22 * k, 0.22 * k, 0.62 * k, 0.55 * k))

    # masa de departe: fusul vechi (revolve), ascunsa de aproape
    prof = [(max(0.12, _prof(t) * R), H * t) for (t, _) in PROFILE[:-1]] + [(0.0, H * 0.99)]
    cr.revolve(prof, GREEN, segments=8, cap_bottom=True)
    # miezul: acelasi fus, strans, continuu de la baza coroanei pana sub varf
    core_prof = [(0.10 * k, H * 0.14)] + \
        [(_prof(t) * R * 0.56, H * t) for t in (0.22, 0.34, 0.46, 0.58, 0.70, 0.80)] + \
        [(0.0, H * 0.92)]
    co.revolve(core_prof, GREEN, segments=8, cap_bottom=True)

    count = (360, 340)[variant]
    made = spindle_cards(lv, pads, GREEN, count, POPLAR_CARDS[0], POPLAR_CARDS[1], H, R,
                         seed=930 + variant, size=(0.54 * k, 0.76 * k))
    nm = "Poplar_" + "AB"[variant]
    objs = (tr.to_object(nm + "_Trunk"), cr.to_object(nm + "_Crown"),
            co.to_object(nm + "_Core"), lv.to_object(nm + "_Leaves"))
    CARD_AREA["poplar_" + "ab"[variant]] = (made, _card_area(objs[3]), len(pads))
    print("  poplar %s: %d perne, %d carduri" % ("ab"[variant], len(pads), made))
    return objs


# Miezul: `card_post` il coace la AO x CORE_SHADE (0,50 / 0,38 / 0,38), umbra calda a
# artarilor; pe verde iese aproape negru (lectia neem / fagi). Tenta verde-neutra, ~1,6 x
# mai deschisa: tonul punctelor din umbra (modelul: build_jodhpur_trees.py).
CORE_TINT = (0.68, 0.62, 0.40)


def _post(objs):
    card_post(objs)
    for o in objs:
        if o.name.endswith("_Core"):
            ca = o.data.color_attributes.get("AO")
            for d in ca.data:
                v = d.color[0] / CORE_SHADE[0]      # AO-ul copt, inainte de CORE_SHADE
                d.color = (v * CORE_TINT[0], v * CORE_TINT[1], v * CORE_TINT[2], 1.0)


def _emit_tree(fn, name, budget):
    clear_built()
    emit_sf(list(fn()), "plants/%s.glb" % name, AO_TREE, smooth=SMOOTH_TREE, budget=budget,
            post=_post, blend="capp_%s.blend" % name, kit="cappadocia")


_emit_tree(lambda: build_poplar(0), "poplar_a", 1500)
_emit_tree(lambda: build_poplar(1), "poplar_b", 1500)

for nm, (n, area, npads) in CARD_AREA.items():
    print("  %-10s %4d carduri, %.0f m2 de carduri, %d perne" % (nm, n, area, npads))
if report_sf():
    raise SystemExit("buget de triunghiuri depasit")
