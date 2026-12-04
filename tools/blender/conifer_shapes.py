"""Vocabular de forme pentru CONIFERELE CU COROANA PUNCTATA (dec 2026; prima conifera conica
din seria arborilor punctati: molidul carpatin al Transfagarasanului; urmeaza pinul siberian
al Baikalului).

Se incarca cu exec, DUPA dio_lib si `sf_plant_shapes.py` (de acolo vin `_lcg`,
`_srgb_hex_to_linear`, `card_post`, `CORE_SHADE`), ca orice vocabular de forme:

    exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                           "sf_plant_shapes.py"), encoding="utf-8").read())
    exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                           "conifer_shapes.py"), encoding="utf-8").read())

Contractul cu shaderul (`assets/shaders/leaf_cards.gdshader`) si cu Godot e cel al arborilor
punctati (Palette.CROWN_PREFIX): `*_Trunk` (atlas), `*_Crown` (masa de departe), `*_Core`
(miezul neluminat, el arunca umbra), `*_Leaves` (cardurile, straturile card_o / card_s /
card_n / card_c mutate de `card_post`).

DE CE UN FISIER SEPARAT. Foioasele (fag, acacie, chiparos) au coroana din PERNE, si
`sf_leaf_cards` lumineaza fiecare perna (crestet in soare, burta in umbra). O conifera nu e
o gramada de perne: e un CON DIN ETAJE de crengi. Pe un con, lumina pe perna ar desena
margele; normala trebuie sa fie a CORPULUI DE REVOLUTIE (radiala din ax, aplecata dupa
panta etajului), iar culoarea vine din pozitia pe etaj (marginea crengii in soare, interiorul
de sub etajul de deasupra in umbra) si din inaltimea in arbore. Asa se citesc zimtii.

ETAJUL e tuplul `(z, r, h, droop)`, de jos in sus:
    z      cota marginii de jos a etajului (varfurile crengilor), m
    r      raza la margine (cat de departe ajung crengile), m
    h      grosimea etajului: de la margine pana unde intra sub etajul de deasupra, m
    droop  caderea: cat atarna varfurile crengilor sub `z`, ca fractie din `h`;
           negativ = varfurile se RIDICA (etajele de sus ale molidului)
Raza etajului scade liniar de la `r` (la margine) la `r * TOP_FRAC` (sus, la ax): fiecare
etaj e un trunchi de con, iar marginea lui iese peste partea de sus a etajului de dedesubt.
De aici conturul zimtat. `conifer_tiers` scrie lista pentru un con ingust si ascutit;
o lista scrisa de mana merge la fel (un pin cu etaje rare, un brad cu crestet rotunjit).

Ce exporta:
  conifer_tiers(H, R, z0, n, ...)   lista de etaje pentru un con (profil, cadere, varf)
  tier_radius(tiers, z)             raza exterioara a conturului la cota z (cu zimti)
  conifer_trunk(b, H, r0, slot, ...)        trunchiul (tub conic, se vede doar jos)
  conifer_mass(b, tiers, slot, ...)         masa de departe: etaje cu margine zimtata
  conifer_core(b, tiers, slot, ...)         miezul CONTINUU (fara aer intre etaje)
  conifer_cards(b, tiers, slot, count, base_hex, ...)   cardurile, cu normala corpului
                                    de revolutie si zapada optionala pe crestetele etajelor

Axe (Blender): Z sus, originea = baza trunchiului (0, 0, 0).
"""

import math
from mathutils import Vector

# Raza etajului sus (la ax), ca fractie din raza la margine. 0,30: crengile pleaca din
# trunchi aproape orizontal si se deschid spre margine.
TOP_FRAC = 0.30


def conifer_tiers(H, R, z0, n, top=0.97, overlap=0.55, droop=0.16, rise_top=0.10,
                  taper=1.0, r_tip=0.10, seed=0, jitter=0.08):
    """Etajele unui con ingust si ascutit (molid, brad, pin siberian tanar).

    H        inaltimea arborelui (varful), m
    R        raza la etajul de jos, m
    z0       cota marginii etajului de jos (cat trunchi se vede), m
    n        numarul de etaje
    top      fractia din H unde sta marginea ultimului etaj (sub varf)
    overlap  cat intra un etaj sub cel de deasupra (fractie din pas): 0 = etaje cap la cap,
             0,5 = jumatate din etaj e acoperita. Arbore de MASA: >= 0,5 (fara aer la interior)
    droop    caderea varfurilor la etajele de jos (fractie din h)
    rise_top ridicarea varfurilor la etajele de sus (fractie din h, pozitiv = in sus)
    taper    exponentul profilului: 1 = con drept, < 1 = umeri plini, > 1 = varf lung si subtire
    r_tip    raza minima a etajului de sus, ca fractie din R (varful ramane sageata, nu ac)
    jitter   variatia de raza si de pas (fractie), determinista din `seed`
    Intoarce [(z, r, h, droop), ...] de jos in sus. Ultimul etaj se inchide in varful H."""
    rnd = _lcg(seed * 211 + 17)
    z_last = H * top - (H - z0) * 0.10
    step = (z_last - z0) / max(n - 1, 1)
    tiers = []
    for i in range(n):
        t = i / float(max(n - 1, 1))
        z = z0 + step * i + (rnd() - 0.5) * step * jitter
        rel = max(0.0, (H - z) / (H - z0))
        r = R * max(r_tip, rel ** taper) * (1.0 + (rnd() - 0.5) * jitter)
        h = step * (1.0 + overlap)
        if i == n - 1:
            h = H - z                       # ultimul etaj urca pana in varf
        d = droop * (1.0 - t) - rise_top * t
        tiers.append((z, r, h, d))
    return tiers


def _tier_r_at(tier, z):
    """Raza etajului la cota z (None daca z e in afara lui)."""
    z0, r, h, d = tier
    if z < z0 - abs(d) * h or z > z0 + h:
        return None
    u = min(1.0, max(0.0, (z - z0) / h))
    return r * (1.0 - u * (1.0 - TOP_FRAC))


def tier_radius(tiers, z):
    """Raza exterioara a conturului la cota z: maximul etajelor care trec prin z (zimtii)."""
    best = 0.0
    for tr in tiers:
        rr = _tier_r_at(tr, z)
        if rr is not None:
            best = max(best, rr)
    return best


def _envelope(tiers, z):
    """Conturul NETED (fara zimti), pe care sta miezul: raza la mijlocul etajelor."""
    pts = [(t[0] + t[2] * 0.35, t[1] * (1.0 - 0.35 * (1.0 - TOP_FRAC))) for t in tiers]
    if z <= pts[0][0]:
        return pts[0][1]
    for (za, ra), (zb, rb) in zip(pts, pts[1:]):
        if z <= zb:
            return ra + (rb - ra) * (z - za) / max(zb - za, 1e-6)
    zt = tiers[-1][0] + tiers[-1][2]
    za, ra = pts[-1]
    return max(0.0, ra * (zt - z) / max(zt - za, 1e-6))


def conifer_trunk(b, H, r0, slot, z_top=None, segments=6, flare=1.35):
    """Trunchiul: tub conic de la sol pana la `z_top` (implicit 0,55 H), raza `r0` la
    baza, cu o talpa usor evazata (`flare` x r0 la sol). Se vede doar sub etajul de jos;
    restul il ascunde miezul. 2 * segments * 3 triunghiuri + capac."""
    zt = H * 0.55 if z_top is None else z_top
    return b.taper_sweep([(0.0, 0.0, 0.0), (0.0, 0.0, 0.35), (0.0, 0.0, zt * 0.45),
                          (0.0, 0.0, zt)],
                         [r0 * flare, r0, r0 * 0.70, r0 * 0.25], slot, segments=segments,
                         cap_start=False, cap_end=True)


def conifer_mass(b, tiers, slot, seg=10, jag=0.16, notch=0.84, fill=0.70, seed=0,
                 snow_slot=None, snow_t=(0.10, 0.80), snow_lift=0.05):
    """MASA DE DEPARTE: fiecare etaj e un trunchi de con deschis jos, cu marginea zimtata
    (varfurile pare atarna `jag` x h, cele impare se retrag la `notch` din raza: coltii
    crengilor in contur), plus o fusta interioara care inchide etajul catre ax (din profil
    nu se vede cer prin el). `seg` PAR (alternanta varf/crestatura). Etajul de sus se
    inchide in varf. `fill`: raza inelului de la mijlocul etajului, ca fractie din raza la
    margine (0,70 = etaj plin, conul vechi; mai mic = etaj subtire, arborele pare mai ingust
    decat acelasi arbore cu carduri). Triunghiuri: ~4 * seg pe etaj.

    ZAPADA (optionala; Baikal, dec 2026): cu `snow_slot`, fiecare etaj primeste o banda pe
    CRESTET, pe fata dintre marginea zimtata si inelul de la mijloc (acolo unde zapada se
    aduna pe crengi), de la `snow_t[0]` la `snow_t[1]` din drumul margine -> mijloc,
    ridicata cu `snow_lift` m. Marginea ei urmeaza zimtii. Banda are varfurile ei (nu le
    imparte cu masa verde), deci o tenta pe varf data masei in `post` n-o coloreaza; nu
    consuma numere aleatoare, deci fara zapada masa iese identica. +2 * seg tri pe etaj."""
    rnd = _lcg(seed * 97 + 5)
    snow_quads = []
    bm = b.bm
    verts = []
    seg = seg + (seg % 2)
    for i, (z, r, h, d) in enumerate(tiers):
        last = i == len(tiers) - 1
        ph = rnd() * 2.0 * math.pi
        rim, mid, top_ring = [], [], []
        for k in range(seg):
            a = ph + 2.0 * math.pi * k / seg
            ca, sa = math.cos(a), math.sin(a)
            j = rnd() * 0.06
            if k % 2 == 0:
                rr, zz = r, z - h * (max(d, 0.0) + jag + j)
            else:
                rr, zz = r * (notch - j), z + h * 0.04 - h * max(d, 0.0) * 0.5
            if d < 0.0:                     # varfuri ridicate: marginea urca
                zz -= h * d * 0.6
            rim.append(bm.verts.new((ca * rr, sa * rr, zz)))
            rm = r * fill
            mid.append(bm.verts.new((ca * rm, sa * rm, z + h * 0.45)))
            if not last:
                rt = r * TOP_FRAC
                top_ring.append(bm.verts.new((ca * rt, sa * rt, z + h)))
        apex = bm.verts.new((0.0, 0.0, z + h)) if last else None
        # fusta interioara (burta etajului): de la margine spre ax, putin mai sus
        hub = bm.verts.new((0.0, 0.0, z + h * 0.12))
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((rim[k], rim[j], mid[j], mid[k]))
            if last:
                bm.faces.new((mid[k], mid[j], apex))
            else:
                bm.faces.new((mid[k], mid[j], top_ring[j], top_ring[k]))
            bm.faces.new((rim[j], rim[k], hub))
        verts += rim + mid + top_ring + [hub] + ([apex] if apex else [])
        if snow_slot is not None:
            outer, inner = [], []
            for k in range(seg):
                pr, pm = rim[k].co, mid[k].co
                po = pr + (pm - pr) * snow_t[0]
                pi = pr + (pm - pr) * snow_t[1]
                outer.append((po.x, po.y, po.z + snow_lift))
                inner.append((pi.x, pi.y, pi.z + snow_lift))
            snow_quads.append((outer, inner))
    faces = b._tag(verts, slot)
    if snow_slot is not None:
        sv = []
        for outer, inner in snow_quads:
            ov = [bm.verts.new(p) for p in outer]
            iv = [bm.verts.new(p) for p in inner]
            for k in range(len(ov)):
                j = (k + 1) % len(ov)
                bm.faces.new((ov[k], ov[j], iv[j], iv[k]))
            sv += ov + iv
        faces = faces | b._tag(sv, snow_slot)
    return faces


def conifer_core(b, tiers, slot, shrink=0.70, seg=8, rings=6, z_from=None, tip=0.94):
    """MIEZUL CONTINUU: o suprafata de revolutie pe conturul NETED al etajelor, strans la
    `shrink`, de sub etajul de jos pana la `tip` din inaltime. Opac, neluminat in joc
    (Palette.core_material), arunca umbra; da masa de departe si inchide interiorul (fara
    aer intre etaje: aerul ramane doar in zimtii conturului). ~2 * seg * rings tri."""
    z_lo = tiers[0][0] + tiers[0][2] * 0.15 if z_from is None else z_from
    z_hi = tiers[-1][0] + tiers[-1][2]
    z_end = z_lo + (z_hi - z_lo) * tip
    prof = []
    for i in range(rings):
        z = z_lo + (z_end - z_lo) * (i / float(rings))
        prof.append((max(0.05, _envelope(tiers, z) * shrink), z))
    prof.append((0.0, z_end))
    return b.revolve(prof, slot, segments=seg, cap_bottom=True)


def conifer_cards(b, tiers, slot, count, base_hex, accent_hex=None, seed=0,
                  size=(0.55, 0.80), shell=(0.86, 1.06), branches=(7, 9), clump=0.55,
                  tip_out=0.12, under=0.10, accent=0.16, shade_lo=0.42, edge_light=0.55,
                  height_light=0.45, axis_mix=0.25, edge_bias=1.0, snow_hex=None, snow=0.0,
                  snow_band=(0.15, 0.55), snow_min_nz=0.25, snow_up=0.0, snow_lift=0.0,
                  snow_branches=1.0):
    """Cardurile punctate ale unei conifere, pe suprafata etajelor.

    Asezarea: `count` carduri impartite pe etaje dupa aria laterala; pe fiecare etaj
    unghiul se strange (`clump`) in jurul a `branches` crengi (un numar intre cele doua),
    iar raza creste spre varful crengii (`tip_out`): marginea etajului e din smocuri, nu
    un cerc. `u` = pozitia pe etaj (0 = marginea, 1 = sub etajul de deasupra).
    `under`: fractia de carduri pe burta etajului (normala in jos, umbra).
    `edge_bias` > 1 impinge cardurile spre marginea etajului (zimtii mai hotarati, interiorul
    il tine miezul, care e opac si ieftin): pe un arbore de masa cu mii de exemplare e cel
    mai ieftin loc de unde se poate lua arie.

    Normala masei = normala CORPULUI DE REVOLUTIE a etajului (radiala din ax, aplecata dupa
    panta etajului), amestecata cu `axis_mix` din normala conului intreg: lumina curge pe
    etaj, dar arborele ramane un con (nu o stiva de farfurii).

    Valoarea: `edge_light` (marginea etajului in soare, interiorul de sub etajul de
    deasupra in umbra: zimtii) + `height_light` (baza in umbra, varful in soare). Umbra
    trage spre albastru-verde (rece), ca la `sf_leaf_cards`. Sclipirile (`accent_hex`) cad
    pe marginile etajelor si cresc spre varf.

    ZAPADA (optionala, nefolosita pe Transfagarasan; pentru Baikal): cu `snow_hex` si
    `snow > 0`, o fractie `snow` din cardurile de pe CRESTETUL fiecarui etaj (`u` in
    `snow_band`, normala cu z >= `snow_min_nz`) iau culoarea zapezii, umbrita la fel.
    Baikal (prima folosire, dec 2026): pe carduri cu normala etajului, zapada din partea
    umbrita iesea gri-albastra (lumina cerului pe o normala laterala), iar crestetul nu se
    citea. `snow_up` (0..1) apleaca normala cardului de zapada spre vertical (zapada sta
    DEASUPRA crengii: o lumineaza soarele si cerul, ca stratul de pe sol), iar `snow_lift`
    (m) il ridica putin, peste cardurile verzi de dedesubt. Amandoua 0 = ca inainte (nici
    nu consuma numere aleatoare: molizii fara zapada ies identici).
    `snow_branches` (0..1): fractia de CRENGI ale etajului care poarta zapada (alese
    determinist, fara numere aleatoare). Sub 1, zapada se aduna in palcuri pe crengi, nu
    in puncte albe presarate peste tot (care citeau flori, nu zapada).

    Intoarce numarul de carduri facute. Contractul cu shaderul e identic cu `leaf_cards`."""
    rnd = _lcg(seed * 7919 + 29)
    bm = b.bm
    lay = {}
    for name in ("card_o", "card_s", "card_n", "card_c"):
        lay[name] = bm.verts.layers.float_vector.get(name) or bm.verts.layers.float_vector.new(name)
    base = _srgb_hex_to_linear(base_hex)
    acc = _srgb_hex_to_linear(accent_hex) if accent_hex else None
    sno = _srgb_hex_to_linear(snow_hex) if (snow_hex and snow > 0.0) else None
    z_lo = min(t[0] - max(t[3], 0.0) * t[2] for t in tiers)
    z_hi = max(t[0] + t[2] for t in tiers)
    z_span = max(z_hi - z_lo, 1e-6)
    # panta conului intreg (pentru `axis_mix`): raza de jos pe inaltimea coroanei
    cone_k = tiers[0][1] / z_span
    areas = []
    for (z, r, h, d) in tiers:
        rt = r * TOP_FRAC
        slant = math.hypot(r - rt, h)
        areas.append(math.pi * (r + rt) * slant)
    asum = sum(areas)
    min_tilt = math.sin(math.radians(6.0))
    verts = []
    made = 0
    for ti, (z, r, h, d) in enumerate(tiers):
        want = int(round(count * areas[ti] / asum))
        nb = branches[0] + int(rnd() * (branches[1] - branches[0] + 1))
        ph = rnd() * 2.0 * math.pi
        rt = r * TOP_FRAC
        last = ti == len(tiers) - 1
        for _ in range(want):
            # unghiul: strans in jurul crengilor
            bi = int(rnd() * nb)
            a_b = ph + 2.0 * math.pi * bi / nb
            off = (rnd() - 0.5) * (2.0 * math.pi / nb)
            a = a_b + off * (1.0 - clump)
            near_branch = 1.0 - min(1.0, abs(off * (1.0 - clump)) / (math.pi / nb))
            ca, sa = math.cos(a), math.sin(a)
            is_under = rnd() < under and not last
            # u: mai multe carduri spre margine (acolo e conturul); sqrt -> uniform pe arie
            u = (1.0 - math.sqrt(rnd())) ** edge_bias
            u = u * 0.92
            s = shell[0] + rnd() * (shell[1] - shell[0])
            rr = (r + (rt - r) * u) * s * (1.0 + tip_out * near_branch * (1.0 - u))
            # caderea: varfurile atarna (d > 0) sau se ridica (d < 0), mai tare spre margine
            zz = z + h * u - d * h * (1.0 - u) ** 2
            if is_under:
                rr *= 0.55 + 0.35 * rnd()
                zz = z + h * (0.05 + 0.15 * rnd()) - max(d, 0.0) * h * 0.5
            p = Vector((ca * rr, sa * rr, zz))
            # normala corpului de revolutie al etajului: generatoarea merge de la (r, z) la
            # (rt, z + h), deci normala exterioara e (h, r - rt) in planul radial
            nt = Vector((ca * h, sa * h, r - rt)).normalized()
            if d > 0.0:                    # varfurile care atarna privesc mai spre lateral
                nt = (nt + Vector((ca, sa, -0.6)) * d * (1.0 - u) * 1.5).normalized()
            nc = Vector((ca, sa, cone_k)).normalized()
            nm = (nt * (1.0 - axis_mix) + nc * axis_mix).normalized()
            if is_under:
                nm = Vector((ca * 0.55, sa * 0.55, -0.83)).normalized()
            hz = math.hypot(nm.x, nm.y)
            if hz < min_tilt:
                aa = 2.0 * math.pi * rnd()
                sz = 1.0 if nm.z >= 0.0 else -1.0
                nm = Vector((math.cos(aa) * min_tilt, math.sin(aa) * min_tilt,
                             sz * math.sqrt(1.0 - min_tilt * min_tilt)))
            hw = (size[0] + rnd() * (size[1] - size[0])) * 0.5
            # carduri mai mici spre varf (sageata ramane ascutita) si la interior
            tg = min(1.0, max(0.0, (zz - z_lo) / z_span))
            hw *= max(0.50, 1.0 - 0.45 * tg ** 1.5) * (1.0 - 0.15 * u)
            hh = hw * (0.85 + rnd() * 0.30)
            el = 1.0 - u                    # 1 = marginea etajului
            t = edge_light * el + height_light * tg
            t = min(1.0, t / max(edge_light + height_light, 1e-6) * 1.15)
            depth = min(1.0, max(0.0, (s - shell[0]) / max(shell[1] - shell[0], 1e-6)))
            v = (shade_lo + (1.0 - shade_lo) * t ** 0.9) * (0.86 + 0.14 * depth) * (0.88 + 0.12 * rnd())
            if is_under:
                v *= 0.62
            v = min(1.0, max(0.24, v))
            col = Vector((base[0] * v * (0.70 + 0.30 * v), base[1] * v, base[2] * v * (0.94 + 0.06 * v)))
            if acc is not None and not is_under and rnd() < accent * (0.20 + 1.6 * el * el) * (0.5 + tg):
                col = acc * max(v, 0.84)
            if (sno is not None and not is_under and snow_band[0] <= u <= snow_band[1]
                    and nm.z >= snow_min_nz
                    and ((ti * 7 + bi * 5 + seed * 3) % 20) < snow_branches * 20.0
                    and rnd() < snow):
                col = sno * max(v, 0.80)
                if snow_up > 0.0:
                    nm = (nm * (1.0 - snow_up) + Vector((0.0, 0.0, 1.0)) * snow_up).normalized()
                if snow_lift > 0.0:
                    p = p + Vector((0.0, 0.0, snow_lift))
            sd = Vector((rnd(), rnd(), 0.0))
            t1 = Vector((0, 0, 1)).cross(nm).normalized()
            t2 = nm.cross(t1)
            quad = []
            for (sa_, sb_) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                bv = bm.verts.new(p + t1 * (hw * sa_) + t2 * (hh * sb_))
                bv[lay["card_o"]] = Vector((hw * sa_, hh * sb_, 0.0))
                bv[lay["card_s"]] = sd
                bv[lay["card_n"]] = nm
                bv[lay["card_c"]] = col
                quad.append(bv)
            bm.faces.new(quad)
            verts.extend(quad)
            made += 1
    b._tag(verts, slot)
    return made
