# Genereaza traseul Angkor (Track24) din waypoints cu fillet-uri de arc -- schela din
# gen_carrara_route.py (pas uniform 12 m, viraje > 90 de grade esantionate pe arc,
# statistici ca ProbeLayout), cu garzile de geometrie din brief
# (docs/track_briefs/angkor.md §2, §7 pasul 2) verificate pe punctele coapte INAINTE sa
# existe .tscn-ul.
#
#   python tools/gen_angkor_route.py [scenes/tracks/Track24.tscn] [--plan out.png]
#
# Coordonate de HARTA: x est, y nord (metri). Godot: gx = x, gz = -y (nord = -Z, est = +X):
# harta ajunge in lume FARA oglindire (conventia din gen_halong_route.py / gen_carrara_route.py).
#
# Sens ORAR, jungla in interiorul buclei (brief §2). Angkor Wat sta in coltul de SV, cu
# turnul central in originea hartii:
#   A calea de vest (spre E, soarele din VSV in spate, turnurile in fata) -> B prin gopura
#   de vest si apoi PRIN TEMPLU (19 nov 2026, cererea dezvoltatorului: „for a map that the main
#   attraction is the temple we are not even going through the temple”): drept pe axa, prin
#   portalul de vest al masivului, nava de vest, viraj de 90 de grade la stanga in SALA CENTRALA
#   de sub turnul gol (gongurile), nava de nord, portalul de nord, gopura de nord, calea de nord
#   (acum pe x = 0) si o diagonala lunga pana pe flancul de est al dealului -> C Phnom Bakheng
#   (la NV de Angkor Wat): urcarea pe flancul
#   de est si pe muchia de nord, platforma spre SUD (DEZVALUIREA: Angkor Wat in stanga-fata,
#   virajul de intrare cu concavitatea spre el), coborarea pe flancul de vest -> D calea
#   uriasilor spre N + Poarta de Sud + piata elefantului -> E Bayon spre E (terasa de 14 m)
#   -> F TEMPLUL VERTICAL (6 dec 2026, cererea dezvoltatorului: „a serpentine temple and then jump at
#   the top of the temple back in the road ... fire spitting statues”, precizata apoi: „i want to go
#   through a vertical temple something like the cavern in cappadocia”): o rampa in spirala (o tura si
#   un sfert, +21 m) pe interiorul unui templu gol, cu statuile care scuipa foc pe ambele parti, iesirea
#   peste buza templului si SARITURA de pe el inapoi pe sosea -> G Ta Prohm spre S, ocolul pe
#   langa incinta (scurtatura prin galerie pe coarda) -> H Srah Srang (stanga) si malul
#   de sud al santului Angkor Wat (DREAPTA: intr-o bucla orara cu templul in interior,
#   santul nu poate fi in stanga — brief §2 corectat) -> coltul de SV -> A.
import math
import os
import sys

ARGS = [a for a in sys.argv[1:]]
OUT_PATH = None
PLAN_PATH = None
i = 0
while i < len(ARGS):
    if ARGS[i] == "--plan":
        PLAN_PATH = ARGS[i + 1]
        i += 2
        continue
    if not ARGS[i].startswith("--"):
        OUT_PATH = ARGS[i]
    i += 1

HALF_WIDTH = 4.5   # custom_half_width global (9 m); sectoarele (mai jos) il suprascriu

# Cote (brief §2): cale +3 (sant la 0), galerie +4, platforma Bakheng +38, Poarta de Sud +6,
# terasa Bayonului +12, coama Terasei Elefantilor +10, jungla +4..+8, intoarcerea +3.
Y_CALE = 3.0
Y_GAL = 4.0
Y_BAK = 31.0   # brief: +38; coborat ca urcarea si coborarea sa incapa in ~2,4 km la < 13%
Y_PIATA = 14.0   # piata regala, sub fata de 4 m a Terasei Elefantilor
Y_POARTA = 14.0  # brief: +6; cetatea Angkor Thom pe un dam, vezi D
Y_BAYON = 20.0
Y_TERASA = 35.0   # varful templului vertical = muchia sariturii (pana la 6 dec 2026: coama terasei, +18)
Y_RAMPA_JOS = 9.4  # capatul de jos al coborarii de dupa saritura (cota veche a aterizarii: G ramane cum era)

# Templul (B). Vezi comentariul de la waypoints pentru TEMPLE_TURN_R.
TEMPLE_FLAT_X = -240.0 + 154.0 + 7.5 * math.pi   # -62.438: de aici spre E drumul e plat la Y_GAL
TEMPLE_TURN_R = 28.215482931080942
TEMPLE_HALF = 52.0          # fatadele masivului la +-52 (portalurile: V la x -52, N la y +52)
# Traseul vechi (201 puncte de control) si cel nou (207): fractiile pe INDEX scrise de mana in
# fisierele de zona, pe traseul vechi, se traduc cu `remap_idx` (mai jos, la decorul per POI).
OLD_CTRL_N = 201
OLD_SPLIT_A = 13            # pana aici (x <= -84) punctele de control sunt aceleasi
OLD_SPLIT_B = 33            # de aici incolo punctul vechi k e punctul nou k + 6
# A doua mutare (6 dec 2026, templul vertical din F): 207 -> 207 + N puncte de control. Primele 112 sunt
# aceleasi, iar de la vechiul 125 (112, 234,03 — pe linia x = 112, la sud de templu) punctul vechi k e
# noul k + N. N iese din lungimea elicei (`_n_new`, la decorul per POI), nu se scrie de mana.
MID_CTRL_N = 207
MID_SPLIT_A = 111
MID_SPLIT_B = 125

# Templul vertical din F (vezi comentariul de la waypoints): elicea ORARA, cu axa la (HEL_CX, HEL_CY).
HEL_R = 26.44148542844802
HEL_SWEEP = 450             # grade: o tura si un sfert (intra spre E la punctul de nord, iese spre S la cel de est)
HEL_STEP = 15               # un waypoint la 15 grade (fillet 0: poligonul E elicea, nu se mai rotunjeste)
HEL_HW = 5.5                # semilatimea in templu (11 m): jetul unei statui ia partea ei, cealalta ramane culoar
HEL_CX, HEL_CY = 112.0 - HEL_R, 437.0 - HEL_R
CREST_Y = 354.0             # muchia sariturii pe x = 112 (se prinde de punctul de control cel mai apropiat)


def _hel_pt(deg):
    """Punctul elicei la `deg` grade ORARE de la nord (0 = intrarea, 450 = iesirea)."""
    a = math.radians(deg)
    return (HEL_CX + HEL_R * math.sin(a), HEL_CY + HEL_R * math.cos(a))


def _hel_tag(deg):
    return "F templu intrare" if deg == 0 else ("F templu iesire" if deg == HEL_SWEEP else "F elice %03d" % deg)


# (x, y, fillet_r, cota, eticheta). `cota` None = interpolata pe lungime intre ancore.
WPTS = [
    # A: calea de vest, spre E, in axul turnului central (originea hartii). Linia de start la frac 0,
    # la 240 m de turn (brief §2.0: turnul de 32 m incape intreg in cadru de la >= 240 m).
    (-240.0, 0.0, 0, Y_CALE, "A start"),
    # B: PRIN TEMPLU. Pana la 19 nov 2026 soseaua cotea spre N la x = -56 (un arc R 30 pe gazon, la
    # 55 m de turnuri) si templul ramanea decor. Acum merge drept pe axa pana sub turnul central si
    # coteste la stanga in sala centrala, cu centrul arcului langa turnul de NV.
    #   - pinii (raza -1) sunt ancore de cota / etichete pe o latura dreapta, nu colturi (fillet_loop);
    #   - "B portal V": de aici drumul e plat la +4 (aceeasi panta pe calea de vest ca inainte: ancora
    #     veche era mijlocul arcului R 30, la 154 + 7,5*pi m de start);
    #   - raza din sala (TEMPLE_TURN_R) NU e aleasa din ochi: e solutia pentru care traseul creste cu
    #     EXACT 72 m (6 puncte de control), deci toate punctele de control de la "C racord" incolo
    #     cad pe pozitiile lor vechi (abatere 1e-12 m, masurat) si tot ce e asezat pe C..H ramane
    #     unde era. Daca muti ceva in B, rezolv-o din nou (cauta RS pentru care punctul de control
    #     39 = (-56, 224.9749...)).
    (TEMPLE_FLAT_X, 0.0, -1, Y_GAL, "B portal V"),
    (0.0, 0.0, TEMPLE_TURN_R, Y_GAL, "B sanctuar"),
    (0.0, 104.0, -1, Y_GAL, "B cale N sfarsit"),
    # Legatura spre Bakheng: o diagonala lunga (doua coturi de ~33 de grade, R 40) de la capatul caii
    # de nord la linia veche x = -56 a urcarii. Cotele curg liniar de la +4 la cota veche a racordului.
    (0.0, 116.0, 40, None, "B legatura S"),
    (-56.0, 202.0, 40, None, "B legatura N"),
    # "C racord" = fostul punct de control 33 al traseului vechi, cu cota lui: de aici incolo traseul
    # e cel de dinainte, punct cu punct.
    (-56.0, 224.9749200366107, -1, 17.289365494533058, "C racord"),
    # C: Phnom Bakheng. Urcarea pe flancul de est (spre N) si pe muchia de nord (spre V).
    (-56.0, 250.0, 24, None, "C colt NE"),
    (-138.0, 258.0, 18, None, "C colt NV"),
    # Platforma de sus, spre S: dezvaluirea. Virajul din coltul NV e la stanga, deci centrul lui e
    # la SE — spre Angkor Wat (concavitatea spre turnuri, brief §2.0).
    (-138.0, 224.0, 0, Y_BAK, "C platforma N"),
    (-138.0, 196.0, 0, Y_BAK, "C platforma S"),
    # Coborarea: la dreapta spre V pe muchia de sud, apoi spre N pe flancul de vest.
    (-138.0, 162.0, 16, None, "C colt SV"),
    (-230.0, 162.0, 26, None, "C colt V"),
    # D: calea uriasilor spre N, peste santul Angkor Thom, pana la Poarta de Sud. Cetatea sta pe
    # un dam (+14): coborarea de pe Bakheng are 20 m, nu 32, si incape in ~170 m la < 13%.
    (-230.0, 272.0, 0, Y_POARTA, "D cale inceput"),
    (-230.0, 382.0, 0, Y_POARTA, "D poarta"),
    # Piata de dupa poarta (elefantul traverseaza la ~22 m dupa ea), apoi la dreapta spre E.
    (-230.0, 437.0, 25, Y_POARTA, "D colt piata"),
    # E: Bayonul. Rampa de vest, terasa de 14 m, rampa de est care coboara in PIATA REGALA (+14).
    (-180.0, 437.0, 0, Y_POARTA, "E rampa V jos"),
    (-125.0, 437.0, 0, Y_BAYON, "E terasa V"),
    (-30.0, 437.0, 0, Y_BAYON, "E terasa E"),
    (22.0, 437.0, 0, Y_PIATA, "E rampa E jos"),
    # F: TEMPLUL VERTICAL (6 dec 2026; pana atunci: diagonala + 150 m drepti pe coama Terasei Elefantilor).
    # Din piata drumul merge drept spre E si intra TANGENT, la punctul de nord, intr-o elice orara cu raza
    # HEL_R: o tura si un sfert pe interiorul unui templu gol, de la +14 la +35 (~10%), si iese tangent la
    # punctul de est, spre S, pe x = 112. Mecanismul e cel din Cappadocia (POI G, stanca goala): tablier
    # in aer (`custom_overpass_ranges`), scobitura declarata (`TerrainHollow`), peretii din decor.
    #   - de ce o tura si un sfert si nu doua: etajele trebuie sa stea la peste 12 m unul de altul
    #     (TrackRoute.ROAD_ABOVE_TOLERANCE; aici 16,8 m), deci o tura costa ~17 m de urcare, iar coborarea
    #     de dupa saritura are doar linia x = 112 pana la G (~225 m). Doua ture ar fi iesit la +48 si ar fi
    #     cerut ~15% pe toata coborarea.
    #   - HEL_R NU e ales din ochi: e solutia pentru care traseul creste cu un multiplu EXACT de 12 m, deci
    #     punctele de control de pe x = 112 incolo cad pe pozitiile lor vechi si tot ce e asezat pe G si H
    #     ramane unde era. Daca muti ceva in F, rezolv-o din nou: `python -I tools/angkor_serp_solve.py`.
    #   - poligonul are varfurile PE cerc, din 15 in 15 grade: curba coapta trece prin ele (masurat mai
    #     jos, la `HEL_R_BAKED`).
] + [
    _hel_pt(d_) + (0, Y_PIATA if d_ == 0 else (Y_TERASA if d_ == HEL_SWEEP else None), _hel_tag(d_))
    for d_ in range(0, HEL_SWEEP + 1, HEL_STEP)
] + [
    # Iesirea: ~57 m drepti pe causeway-ul din varful templului, MUCHIA, panta de aterizare si coborarea
    # pana la cota veche de la capatul lui F.
    (112.0, CREST_Y, 0, Y_TERASA, "F coama sfarsit"),
    (112.0, CREST_Y - 36.0, 0, Y_TERASA - 7.8, "F aterizare"),  # = CREST_PROFILE[-1]
    (112.0, 128.0, 0, Y_RAMPA_JOS, "F rampa jos"),
    # G: Ta Prohm, spre S, coborand lin spre sant. Perdeaua de liane (pasul 6, dupa aterizare),
    # ocolul incintei (spre E, ~165 m), scurtatura pe coarda (~110 m).
    (126.0, 75.0, 30, 8.5, "G ocol intrare"),
    (230.0, 20.0, 40, 8.0, "G ocol varf"),
    (126.0, -35.0, 30, 7.0, "G ocol iesire"),
    # H: Srah Srang (stanga), apoi malul de sud al santului (dreapta), spre V.
    (130.0, -112.0, 36, None, "H colt SE"),
    (40.0, -112.0, 0, Y_CALE, "H Srah Srang V"),
    (-305.0, -112.0, 34, Y_CALE, "H colt SV"),
    (-305.0, 0.0, 30, Y_CALE, "H colt V"),
]

# Muchia din varful templului: causeway-ul ramane plat pana la muchie, apoi soseaua cade 4,4 m pe UN pas
# de 12 m (37%, ca in sonda pasului 1) si continua cu o PANTA DE ATERIZARE care se indulceste (18% -> 10%)
# pana in panta coborarii (~9,4%, liniara pana la "F rampa jos"), ca o trambulina de schi: ce aterizeaza
# scurt cade pe o panta apropiata de traiectoria lui, nu intr-un genunchi, iar ce aterizeaza lung gaseste
# tot drum care coboara.
#   - doua trepte de 17% (prima varianta): spline-ul rotunjea muchia pe ~24 m si doar Taxiul zbura;
#   - puncte suplimentare la 4/8 m dupa muchie: spline-ul supraincarca (32,8%), zborul scadea la 0,30 s;
#   - pas de 37% + panta de 7% (a treia): 397 de zboruri, mediana 0,58 s, dar 12 EJECTARI "perete" pe
#     16 seed-uri, toate la ~22 m dupa muchie: spline-ul uniform trecea de la -45% la -2% in ~8 m si
#     inapoi la -7% — un genunchi concav in care masinile care aterizau scurt intrau cu botul.
#   - pana la templul vertical profilul se termina in palier (18 -> 10 -> 5 -> 2%), fiindca dupa el
#     drumul era plat; acum dupa el e coborarea, deci ultimele doua trepte au iesit.
# Caderea de 37% e peste pragul de 22% al ProbeLayout: fereastra ei e declarata ca EXCEPTIE NUMITA
# (`metadata/jump_crests` pe nodul pistei, citita doar de tools/probe_layout.gd).
CREST_TAG = "F coama sfarsit"
CREST_PROFILE = [0.0, -4.4, -6.6, -7.8]   # cota fata de coama, din 12 in 12 m
CREST_DROP = -CREST_PROFILE[-1]


def v(a, b):
    return (b[0] - a[0], b[1] - a[1])


def norm(a):
    l = math.hypot(*a)
    return (a[0] / l, a[1] / l)


def fillet_loop(wpts_all):
    # Pinii (raza < 0) sunt ancore de cota / etichete PE o latura dreapta: nu sunt colturi, deci nu
    # scurteaza laturile vecinilor (limita `lim1/lim2` de mai jos). Se insereaza ca varfuri la sfarsit.
    corners = [(w, i) for i, w in enumerate(wpts_all) if w[2] >= 0]
    wpts = [w for w, _i in corners]
    orig = [i_ for _w, i_ in corners]
    n = len(wpts)
    pts = []
    for ci in range(n):
        i = orig[ci]
        p_prev = wpts[(ci - 1) % n][:2]
        p = wpts[ci][:2]
        p_next = wpts[(ci + 1) % n][:2]
        r = wpts[ci][2]
        d1, d2 = norm(v(p, p_prev)), norm(v(p, p_next))
        cosang = max(-1.0, min(1.0, d1[0] * d2[0] + d1[1] * d2[1]))
        ang = math.acos(cosang)
        turn = math.pi - ang
        if turn < math.radians(8) or r <= 0:
            pts.append((p[0], p[1], i))
            continue
        t = r / math.tan(ang / 2.0)
        lim1 = math.hypot(*v(p, p_prev)) * 0.5
        lim2 = math.hypot(*v(p, p_next)) * 0.5
        if t > min(lim1, lim2) + 1e-6:
            t = min(lim1, lim2)
            r = t * math.tan(ang / 2.0)
            print(f"  ATENTIE: raza la '{wpts[ci][4]}' redusa la {r:.1f} m (laturi prea scurte)")
        t1 = (p[0] + d1[0] * t, p[1] + d1[1] * t)
        t2 = (p[0] + d2[0] * t, p[1] + d2[1] * t)
        bis = norm((d1[0] + d2[0], d1[1] + d2[1]))
        dist_c = math.hypot(p[0] - t1[0], p[1] - t1[1])
        dist_c = math.sqrt(dist_c * dist_c + r * r)
        c = (p[0] + bis[0] * dist_c, p[1] + bis[1] * dist_c)
        a1 = math.atan2(t1[1] - c[1], t1[0] - c[0])
        a2 = math.atan2(t2[1] - c[1], t2[0] - c[0])
        sweep = a2 - a1
        while sweep > math.pi:
            sweep -= 2 * math.pi
        while sweep < -math.pi:
            sweep += 2 * math.pi
        steps = max(2, int(abs(sweep) / math.radians(15)) + 1)
        for k in range(steps + 1):
            a = a1 + sweep * k / steps
            pts.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a),
                        i if k == steps // 2 else None))
    out = []
    for p in pts:
        if out and math.hypot(p[0] - out[-1][0], p[1] - out[-1][1]) < 1.0:
            if p[2] is not None and out[-1][2] is None:
                out[-1] = (out[-1][0], out[-1][1], p[2])
            continue
        out.append(p)
    if len(out) > 1 and math.hypot(out[0][0] - out[-1][0],
                                   out[0][1] - out[-1][1]) < 1.0:
        out.pop()
    for i, w in enumerate(wpts_all):
        if w[2] >= 0:
            continue
        best, bj, bt = 1e18, 0, 0.0
        for j in range(len(out)):
            a, b = out[j], out[(j + 1) % len(out)]
            dx, dy = b[0] - a[0], b[1] - a[1]
            t = max(0.0, min(1.0, ((w[0] - a[0]) * dx + (w[1] - a[1]) * dy) / max(1e-9, dx * dx + dy * dy)))
            d = math.hypot(a[0] + t * dx - w[0], a[1] + t * dy - w[1])
            if d < best:
                best, bj, bt = d, j, t
        if best > 0.05:
            print(f"  ATENTIE: pinul '{w[4]}' e la {best:.2f} m de traseu")
        a, b = out[bj], out[(bj + 1) % len(out)]
        out.insert(bj + 1, (a[0] + bt * (b[0] - a[0]), a[1] + bt * (b[1] - a[1]), i))
    return out


def cum_lengths(pts):
    cum = [0.0]
    for i in range(1, len(pts) + 1):
        a, b = pts[i - 1], pts[i % len(pts)]
        cum.append(cum[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    return cum


def assign_elev(pts, wpts):
    cum = cum_lengths(pts)
    total = cum[-1]
    anchors = []
    for i, w in enumerate(wpts):
        if w[3] is None:
            continue
        for j, p in enumerate(pts):
            if p[2] == i:
                anchors.append((cum[j], w[3]))
                break
    anchors.sort()
    anchors.append((anchors[0][0] + total, anchors[0][1]))
    out = []
    for j, p in enumerate(pts):
        l = cum[j]
        if l < anchors[0][0]:
            l += total
        e = anchors[-1][1]
        for k in range(len(anchors) - 1):
            l0, e0 = anchors[k]
            l1, e1 = anchors[k + 1]
            if l0 <= l <= l1:
                f = (l - l0) / max(1e-6, l1 - l0)
                e = e0 + (e1 - e0) * f
                break
        out.append(e)
    return out, cum, total


def circumradius(a, b, c):
    ab = math.hypot(b[0] - a[0], b[1] - a[1])
    bc = math.hypot(c[0] - b[0], c[1] - b[1])
    ca = math.hypot(a[0] - c[0], a[1] - c[1])
    s = (ab + bc + ca) / 2
    area2 = max(1e-9, s * (s - ab) * (s - bc) * (s - ca))
    return ab * bc * ca / (4 * math.sqrt(area2))


def resample(pts, elevs, step):
    cum = cum_lengths(pts)
    total = cum[-1]
    out = []
    target, j = 0.0, 0
    while target < total:
        while cum[j + 1] < target:
            j += 1
        a, b = pts[j], pts[(j + 1) % len(pts)]
        f = (target - cum[j]) / max(1e-6, cum[j + 1] - cum[j])
        out.append((a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f,
                    elevs[j] + (elevs[(j + 1) % len(pts)] - elevs[j]) * f))
        target += step
    return out


pts = fillet_loop(WPTS)
elevs, cum, total = assign_elev(pts, WPTS)

CTRL_STEP = 12.0
ctrl = resample(pts, elevs, CTRL_STEP)
if math.hypot(ctrl[0][0] - ctrl[-1][0], ctrl[0][1] - ctrl[-1][1]) < CTRL_STEP * 0.5:
    ctrl.pop()
ctrl_tag = [None] * len(ctrl)
wp_ctrl = {}   # waypoint -> punctul lui de control (doua etichete pot cadea pe acelasi punct)
for j, p in enumerate(pts):
    if p[2] is None:
        continue
    best, bd = 0, 1e9
    for k, q in enumerate(ctrl):
        d = math.hypot(q[0] - p[0], q[1] - p[1], q[2] - elevs[j])
        if d < bd:
            best, bd = k, d
    ctrl_tag[best] = p[2]
    wp_ctrl[p[2]] = best
pts = [(q[0], q[1], ctrl_tag[k]) for k, q in enumerate(ctrl)]
elevs = [q[2] for q in ctrl]

# Creasta: muchia e punctul de control cel mai apropiat de waypoint; cotele de dupa ea urmeaza
# CREST_PROFILE, iar cele doua dinainte raman pe coama.
crest_wi = next(i for i, w in enumerate(WPTS) if w[4] == CREST_TAG)
crest_k = next(k for k, p in enumerate(pts) if p[2] == crest_wi)
for o, dy in enumerate(CREST_PROFILE):
    elevs[crest_k + o] = Y_TERASA + dy
for o in range(1, 3):
    elevs[crest_k - o] = Y_TERASA

cum = cum_lengths(pts)
total = cum[-1]
print(f"puncte de control: {len(pts)} (pas {CTRL_STEP} m)   lungime: {total:.0f} m")

frac = {}
for i, w in enumerate(WPTS):
    if i in wp_ctrl:
        frac[w[4]] = cum[wp_ctrl[i]] / total


def signed_area(seq):
    a = 0.0
    for i in range(len(seq)):
        x0, y0 = seq[i][0], seq[i][1]
        x1, y1 = seq[(i + 1) % len(seq)][0], seq[(i + 1) % len(seq)][1]
        a += x0 * y1 - x1 * y0
    return a / 2.0


print(f"aria cu semn (harta): {signed_area(pts):+.0f}  (negativ = ORAR)")

rs = [(p[0], p[1], elevs[j]) for j, p in enumerate(pts)]
min_r, min_r_at = 1e9, 0
max_slope, max_slope_at = 0, 0
for i in range(len(rs)):
    a, b, c = rs[i - 1], rs[i], rs[(i + 1) % len(rs)]
    r = circumradius(a, b, c)
    if r < min_r:
        min_r, min_r_at = r, cum[i] / total
    d = math.hypot(c[0] - b[0], c[1] - b[1])
    sl = abs(c[2] - b[2]) / max(1e-6, d)
    if sl > max_slope:
        max_slope, max_slope_at = sl, cum[i] / total
print(f"raza minima: {min_r:.1f} m la frac {min_r_at:.3f}  (prag > latimea locala)")
print(f"panta maxima: {max_slope*100:.1f}% la frac {max_slope_at:.3f}  (ProbeLayout < 22%; urcarile < 13%)")

min_sep, min_sep_at = 1e9, (0, 0)
for i in range(len(rs)):
    for j in range(i + 9, len(rs)):
        if len(rs) - (j - i) <= 8:
            continue
        d = math.hypot(rs[j][0] - rs[i][0], rs[j][1] - rs[i][1])
        if d < min_sep:
            min_sep, min_sep_at = d, (cum[i] / total, cum[j] / total)
print(f"separare minima XZ: {min_sep:.1f} m intre frac {min_sep_at[0]:.3f} si "
      f"{min_sep_at[1]:.3f}  (prag >= {2*HALF_WIDTH}; Bakheng: flancuri, nu benzi lipite)")

cx = sum(p[0] for p in rs) / len(rs)
cy = sum(p[1] for p in rs) / len(rs)
ext_x = max(abs(p[0] - cx) for p in rs)
ext_y = max(abs(p[1] - cy) for p in rs)
mean_elev = sum(p[2] for p in rs) / len(rs)
print(f"centroid harta ({cx:.0f}, {cy:.0f}); departare maxima de el (zidul lumii la 420): "
      f"x {ext_x:.0f}, y {ext_y:.0f}")
print(f"cota medie sosea: {mean_elev:.1f} m")

# Plasa de repunere a marii: sub cota 0 a santurilor (memoria `ziduri-invizibile-ale-lumii`).
SEA_LEVEL_TARGET_ABS = -6.0
sea_offset = round(SEA_LEVEL_TARGET_ABS - mean_elev, 2)
print(f"sea_level_offset ales: {sea_offset} (mare absoluta {SEA_LEVEL_TARGET_ABS} m)")


def section_slopes(name, t0, t1):
    f0, f1 = frac[t0], frac[t1]
    sl = []
    for i in range(len(rs)):
        f = cum[i] / total
        if f0 <= f <= f1:
            b, c = rs[i], rs[(i + 1) % len(rs)]
            d = math.hypot(c[0] - b[0], c[1] - b[1])
            sl.append((c[2] - b[2]) / max(1e-6, d))
    if sl:
        print(f"  {name:22s} {f0:.3f}-{f1:.3f}: panta medie {100*sum(sl)/len(sl):+5.1f}%  "
              f"varf {100*max(sl, key=abs):+5.1f}%")


print("\npante pe sectoare:")
section_slopes("C urcarea", "B cale N sfarsit", "C platforma N")
section_slopes("C platforma", "C platforma N", "C platforma S")
section_slopes("C-D coborarea", "C platforma S", "D cale inceput")
section_slopes("E rampa V", "E rampa V jos", "E terasa V")
section_slopes("E rampa E", "E terasa E", "E rampa E jos")
section_slopes("F elicea", "F templu intrare", "F templu iesire")
section_slopes("F creasta", "F coama sfarsit", "F aterizare")
section_slopes("F coborarea", "F aterizare", "F rampa jos")

print("\nfractii waypoint (pe lungimea poligonului de control):")
for w in WPTS:
    print(f"  {frac[w[4]]:.3f}  {w[4]}  (cota {w[3] if w[3] is not None else '-'})")


def godot(p, e):
    return (p[0], e, -p[1])


def r2(x):
    return round(x, 2)


def r3(x):
    return round(x, 3)


# ---- Ramura (scurtatura prin galeria Ta Prohm): coarda dintre intrarea si iesirea ocolului.
# Capetele nu se deseneaza (track_branch.gd): primul si ultimul punct stau la ~10 m de bucla.
# Radacina-rampa: o cocoasa de 1,2 m la 18 m inainte de iesire (sonda pasului 1).
def branch_points():
    w0 = next(w for w in WPTS if w[4] == "G ocol intrare")
    w1 = next(w for w in WPTS if w[4] == "G ocol iesire")
    e0, e1 = w0[3], w1[3]
    L = math.hypot(w1[0] - w0[0], w1[1] - w0[1])
    out = []
    s = 12.0
    while s <= L - 12.0 + 1e-6:
        t = s / L
        e = e0 + (e1 - e0) * t
        d_exit = L - s
        # Val 2: cocoasa de 1,2 m (sonda pasului 1) a iesit din profil: o inlocuieste
        # `giant_root_ramp.glb` (coliziune mesh, buza la 22 m inaintea iesirii).
        out.append((w0[0] + (w1[0] - w0[0]) * t, w0[1] + (w1[1] - w0[1]) * t, e))
        s += 10.0
    return out, L


br_pts, br_len = branch_points()
main_detour = (cum[next(j for j, p in enumerate(pts) if p[2] == next(
    i for i, w in enumerate(WPTS) if w[4] == "G ocol iesire"))]
    - cum[next(j for j, p in enumerate(pts) if p[2] == next(
        i for i, w in enumerate(WPTS) if w[4] == "G ocol intrare"))])
print(f"\nscurtatura: coarda {br_len:.0f} m fata de ocol {main_detour:.0f} m "
      f"(brief: ~110 fata de ~150)")


if PLAN_PATH:
    from PIL import Image, ImageDraw
    S = 1.2
    allx = [p[0] for p in rs]
    ally = [p[1] for p in rs]
    x0, x1, y0, y1 = min(allx) - 40, max(allx) + 40, min(ally) - 40, max(ally) + 40
    W, H = int((x1 - x0) * S), int((y1 - y0) * S)
    im = Image.new("RGB", (W, H), (235, 230, 215))
    d = ImageDraw.Draw(im)

    def px(p):
        return ((p[0] - x0) * S, H - (p[1] - y0) * S)

    # repere: turnul central Angkor Wat, cercul de 200 m si 240 m
    for rr, col in ((200, (180, 160, 120)), (240, (200, 120, 120))):
        c0 = px((-rr, rr))
        c1 = px((rr, -rr))
        d.ellipse([c0[0], c0[1], c1[0], c1[1]], outline=col)
    for i in range(len(rs)):
        a, b = rs[i], rs[(i + 1) % len(rs)]
        e = (a[2] + b[2]) / 2
        t = max(0.0, min(1.0, e / Y_BAK))
        col = (int(40 + 200 * t), int(80 + 60 * (1 - abs(t - 0.5) * 2)), int(220 - 190 * t))
        d.line([px(a), px(b)], fill=col, width=4)
    for k in range(len(br_pts) - 1):
        d.line([px(br_pts[k]), px(br_pts[k + 1])], fill=(120, 60, 20), width=2)
    for k in range(0, 100, 5):
        j = min(range(len(cum) - 1), key=lambda jj: abs(cum[jj] / total - k / 100.0))
        p = px(rs[j])
        d.text((p[0] + 5, p[1] - 10), f"{k/100:.2f}", fill=(0, 0, 0))
    for w in WPTS:
        p = px(w)
        d.ellipse([p[0] - 2, p[1] - 2, p[0] + 2, p[1] + 2], fill=(0, 0, 0))
    p = px((0, 0))
    d.text((p[0] + 4, p[1] + 4), "AW", fill=(150, 0, 0))
    im.save(PLAN_PATH)
    print("plan:", PLAN_PATH)


# --------------------------------------------------------------------------
# Fractiile sunt de DOUA feluri in motor (memoria `fractia-pe-index-vs-pe-lungime`):
#   idx = i/n (TrackRoute.frac_at): sectoare de latime, intervale de praf / ude
#   len = _dists[i]/total: rape, parapete, zone de sol
# Harta (x, z, idx, len) pe curba COAPTA vine din tools/data/angkor_fracmap.tsv, scrisa de
#   godot --headless --path . res://tools/ProbeCarraraFracmap.tscn -- \
#     --scene=res://scenes/tracks/Track24.tscn --out=res://tools/data/angkor_fracmap.tsv
# Doua treceri: generator (aproximativ, pe poligon) -> sonda -> generator (exact). Punctele de
# control nu se schimba intre treceri, deci harta ramane valabila cat timp traseul nu se muta.
# --------------------------------------------------------------------------
FRACMAP = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "angkor_fracmap.tsv")
fmap = []
if os.path.exists(FRACMAP):
    for line in open(FRACMAP, encoding="utf-8"):
        t = line.split()
        if len(t) == 4:
            fmap.append((float(t[0]), float(t[1]), float(t[2]), float(t[3])))
print(f"\nharta de fractii coapte: {'%d puncte' % len(fmap) if fmap else 'LIPSA (aprox. pe poligon)'}")

tag_s = {}
for i, w in enumerate(WPTS):
    if i in wp_ctrl:
        tag_s[w[4]] = cum[wp_ctrl[i]]


def pos_at(sv):
    sv = sv % total
    for j in range(len(pts)):
        if cum[j] <= sv <= cum[j + 1]:
            a, b = pts[j], pts[(j + 1) % len(pts)]
            f = (sv - cum[j]) / max(1e-9, cum[j + 1] - cum[j])
            return (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)
    return (pts[0][0], pts[0][1])


def elev_at(sv):
    """Cota soselei la lungimea `sv` (interpolata pe punctele reesantionate)."""
    sv = sv % total
    for j in range(len(pts)):
        if cum[j] <= sv <= cum[j + 1]:
            f = (sv - cum[j]) / max(1e-9, cum[j + 1] - cum[j])
            return elevs[j] + (elevs[(j + 1) % len(pts)] - elevs[j]) * f
    return elevs[0]


def s_near(x, y):
    """Lungimea pe axa a celui mai apropiat punct de (x, y) de harta."""
    best, bs = 1e18, 0.0
    for j in range(len(pts)):
        a, b = pts[j], pts[(j + 1) % len(pts)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((x - a[0]) * dx + (y - a[1]) * dy) / max(1e-9, dx * dx + dy * dy)))
        d = math.hypot(a[0] + t * dx - x, a[1] + t * dy - y)
        if d < best:
            best, bs = d, cum[j] + t * (cum[j + 1] - cum[j])
    return bs


F_S_WINDOW = 0.02   # ~53 m de o parte si de alta


def s_near_at(x, y, s_guess, win=45.0):
    """Ca `s_near`, dar numai pe segmentele din jurul lui `s_guess`: pe elicea templului vertical acelasi
    (x, y) e pe doua etaje."""
    best, bs = 1e18, s_guess
    for j in range(len(pts)):
        if abs(cum[j] - s_guess) > win:
            continue
        a, b = pts[j], pts[(j + 1) % len(pts)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((x - a[0]) * dx + (y - a[1]) * dy) / max(1e-9, dx * dx + dy * dy)))
        d = math.hypot(a[0] + t * dx - x, a[1] + t * dy - y)
        if d < best:
            best, bs = d, cum[j] + t * (cum[j + 1] - cum[j])
    return bs


def hel_s(deg):
    """Lungimea pe axa a punctului elicei de la `deg` grade (0 = intrarea)."""
    a, b = tag_s["F templu intrare"], tag_s["F templu iesire"]
    return s_near_at(*_hel_pt(deg), a + (b - a) * deg / HEL_SWEEP)


def hel_elev(deg):
    """Cota tablierului pe elice la `deg` grade (liniara in unghi, ca ancorele de cota)."""
    return Y_PIATA + (Y_TERASA - Y_PIATA) * max(0.0, min(float(HEL_SWEEP), deg)) / HEL_SWEEP


def F_s(sv):
    """(idx, len) la lungimea `sv` pe axa."""
    sv = sv % total
    if not fmap:
        return (sv / total, sv / total)
    x, y = pos_at(sv)
    gx, gz = x, -y
    # Doar punctele coapte din FEREASTRA de lungime a lui `sv`: in templul vertical etajele elicei stau
    # unul peste altul in plan, iar „cel mai apropiat in XZ” alegea cand etajul de jos, cand pe cel de
    # sus. Poligonul si curba coapta difera cu cativa metri pe tot turul, etajele cu ~165 m.
    guess = sv / total
    best, bd = None, 1e18
    for fx, fz, fi, fl in fmap:
        if min(abs(fl - guess), 1.0 - abs(fl - guess)) > F_S_WINDOW:
            continue
        d = (fx - gx) ** 2 + (fz - gz) ** 2
        if d < bd:
            best, bd = (fi, fl), d
    return best


def IDX(tag, off=0.0):
    return r3(F_s(tag_s[tag] + off)[0])


def LEN(tag, off=0.0):
    return r3(F_s(tag_s[tag] + off)[1])


def IDXp(x, y):
    return r3(F_s(s_near(x, y))[0])


def LENp(x, y):
    return r3(F_s(s_near(x, y))[1])


def V2(a, b):
    return f"Vector2({a}, {b})"


def V3(a, b, c):
    return f"Vector3({a}, {b}, {c})"


def V4(a, b, c, d):
    return f"Vector4({a}, {b}, {c}, {d})"


# ---- Geometria santurilor (harta). Angkor Wat: turnurile in origine, galeria la ~+-56, santul ca
# un INEL (bratele N/S/E de 38 m; bratul de V lat de 134 m, ca grila sa porneasca pe calea de
# gresie peste apa — brief §2 randul A). Rapele merg DOAR langa sosea; restul inelului e decor.
MOAT_IN = 66.0
MOAT_OUT = 104.0
MOAT_W_OUT = 200.0      # malul de vest al bratului de V
# Malul de EST al bratului de V (kit val 1, gopura de vest): pana la val 1 santul mergea pana la
# x=-66, adica pana in arcul R30 al lui B (soseaua coteste de la x~-85). Gopura de 52 m n-avea unde
# sta: in arc sau cu galeriile in apa. Malul de est se muta la -104 -> o terasa de 38 m pe care stau
# galeriile, cu gopura pe dreapta (x -103..-92), inaintea arcului.
MOAT_IN_W = 104.0
GOPURA_X = -97.5
# Gopura de vest LATA de 1,25 ori (golul 12,5 m pe drumul de 9 m), ca cea de nord. Pana la 19 nov 2026 masinile
# franau aici pentru arcul R 30 de dupa ea; acum soseaua merge drept in templu si plutonul din turul 1 trece
# prin gopura cu ~40 m/s (ProbeRace pe seed-uri noi: o ejectare pe stalp la 40,1 m/s, t = 9 s; pe traseul
# vechi, 0 in 32 de seed-uri). X al modelului e lungimea lui, de-a curmezisul drumului.
GOPURA_W_SCALE = 1.25
GOPURA_N_Y = 68.0        # unde statea gopura de nord (scoasa, vezi mai jos); balustrada caii de nord incepe la +3 m,
                         # unde se termina aripile portalului de nord al templului
TREE_GATE_S = 26.0      # poarta-copac pe ramura. 14 m: ramura inca se racorda la bucla (ProbeLaneClear pe banda
                        # -1,5). 22 m: aripa de est la ~4 m de virajul buclei (ProbeRace val 1: 1 ejectare + 1 blocaj
                        # langa ea). 26 m: primul bloc al dominoului se muta de la 30 la 33 m (in spatele portii).
WATER_AW = 0.5          # oglinda santului Angkor Wat (cale +3)

# Apa de JAD (gauntlet POI, piesa S): bara = verde-albastrui saturat, opac, fara turcoazul luminos al
# recifului si fara spuma alba (`water_foam` 0: malul nu mai e banda cian). Culorile merg prin
# `water_tint` (calibrare pe CPU); scriem RGB direct, nu slot nou de paleta. Cota apei ramane cea din
# `custom_ravine_water` (lotusii stau pe ea). Stil = scena, deci alte piste nu se misca.
JADE_STYLE = chr(10).join([
    "{",
    '"ravines": Array[int]([0, 1, 2, 3, 4]),',
    '"water_shallow_rgb": Color(0.27, 0.44, 0.34, 1),',
    '"water_deep_rgb": Color(0.10, 0.30, 0.20, 1),',
    '"water_shore_rgb": Color(0.20, 0.34, 0.18, 1),',
    '"water_dim": 0.9,',
    '"water_foam": 0.0,',
    '"water_crest": 0.0,',
    '"water_band": 0.0,',
    '"water_wave_amp_k": 0.25,',
    '"water_glint": 0.10',
    "}"])
WATER_SRAH = 0.5        # Srah Srang: aceeasi cota ca santul (umplerea rapei 0 ajunge si aici)
WATER_THOM = 11.0       # santul Angkor Thom (calea uriasilor +14)
DOMINO_PERIOD = 11.0    # ceasul dominoului (brief §2: nu imparte turul de ~79 s)
ELEPHANT_AFTER_GATE = 22.0
# Faza traversarii (HazardMarker.sweep_phase). Cu faza derivata din fractie, plutonul din turul 1
# ajungea in piata exact cand elefantul traversa: 9-41 s oprite pe seed (16 seed-uri). Pe 4 faze x
# 4 seed-uri: 0,0 -> 13,4 s / seed, 0,25 -> 8,7, 0,5 -> 12,3, 0,75 -> 7,1 (si turul mediu cel mai mic).
# ANGKOR_ELEPHANT_PHASE suprascrie, pentru variante A/B.
ELEPHANT_PHASE = float(os.environ.get("ANGKOR_ELEPHANT_PHASE", "0.75"))

# ---- PASUL 6 (brief §7): mecanicile ramase.
# Turnurile Bayonului pe terasa E — decizia V2 din sondele pasului 1 (brief §7 pasul 1): 3 turnuri
# de 3 x 3 m LANGA AXA (+-1 m), trecere pe ambele parti, `custom_lane_bias` 0,62 pe tot sectorul
# (tiparul stalpilor Carrara: pilotul ramane pe malul lui). Pe sonda: 2 ejectari / 6 seed-uri,
# 0 blocaje. Decalate +-3 m (desenul vechi din §2) dadeau ~29 de repuneri pe seed — NU.
# (s fata de "E terasa V", offset lateral pe harta in y; terasa are 95 m.)
BAYON_TOWERS = [(15.0, -1.0), (48.0, 1.0), (81.0, -1.0)]
BAYON_TOWER_SIZE = (3.0, 9.0, 3.0)
# 0,62 pe sonda; pe pista reala (pasul 6, 16 seed-uri) 4 din cele 5 ejectari pe turnuri au venit
# IN PLOAIE (grip ud): culoarul de 0,74 m dintre linie si turn nu ajungea. 0,72 lasa ~1,4 m.
BAYON_BIAS = 0.72
# Musonul (brief §3 „Ceasuri care nu impart durata turului”): ~137 s, nu multiplu de ~75 s.
# Cursa porneste pe USCAT (memoria `ceasul-porneste-in-prima-faza`: la ceasul 0 RainCycle e in
# telegraf); prima ploaie (inceputul telegrafului) la ~50 s, pe turul 1, in cetate.
RAIN_PERIOD = 137.0
RAIN_FIRST_AT = 50.0
# Perdeaua de liane (POI G): pe bucla PRINCIPALA, imediat dupa bifurcatia scurtaturii — la
# bifurcatie jucatorul vede un „zid verde” pe ocol si galeria cu dominoul pe coarda: hazardul fals
# contra celui real. (s dupa "G ocol intrare").
CURTAIN_AFTER_FORK = float(os.environ.get("ANGKOR_CURTAIN_AFTER_FORK", "40.0"))
# Templul prin care se trece (B). Tubul din cod (`TunnelSignalHazard` doar-tub, tiparul salii Carrara)
# da peretii pe marginea soselei, tavanul, fatadele, zona de camera si intunericul; GLB-ul il imbraca.
TEMPLE_GLB = "structures/angkor_wat_drive.glb"
TEMPLE_GLB_OK = os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models",
                                            "angkor", *TEMPLE_GLB.split("/")))
# Templul vertical (F): macheta `GreyboxBlocks` e corpul; GLB-ul o imbraca (tools/blender/
# build_angkor_vertical_temple.py, din tools/data/angkor_vertical_temple.json scris mai jos). Cu GLB-ul
# prezent, mesh-ul machetei se ascunde, iar pe buza tamburului intra turnurile cu fete in locul celor din
# cutii; fara el, totul ramane ca in greybox.
VT_GLB = "structures/vertical_temple.glb"
VT_GLB_OK = os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models",
                                        "angkor", *VT_GLB.split("/")))
VT_TOWER_SCALE = (2.6, 2.2, 2.6)   # turnul Bayon (3 x 9 x 3 m) pe buza: 7,8 m de lat, ~20 m inalt (la 2,0
                                   # citea cos de fum, nu prasat)
FIRE_STATUES_OK = all(os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets",
                                                   "models", "angkor", "kit", n_))
                      for n_ in ("fire_kala_head.glb", "fire_singha.glb"))
VT_TREE_SCALE = 2.5               # banianul din mijlocul atriumului (6,6 x 5,6 m -> ~16 x 14 m)
TEMPLE_TUBE_HW = 6.0        # semilatimea minima a tubului (peretii urmeaza soseaua unde e mai lata)
TEMPLE_CEIL = 10.0          # tavanul navelor
TEMPLE_HALL_CEIL = 15.0     # tavanul salii centrale (unde soseaua e cea mai lata)
# HAZARDUL DIN TEMPLU: gongurile (`GongHazard`, pendul fizic: neatins sta, lovit se leagana inainte-inapoi,
# iar cat pierzi depinde de masa — autobuzul ~5%, buggy-ul ~25%, tuk-tuk-ul ~65% la 25 m/s, ProbeGong).
# (metri pe axa de la portalul de vest, lateral + = dreapta sensului = EXTERIORUL virajului, nota)
# Linia curata exista si se citeste: pe exterior pe langa primul, apex, apoi prin golul din mijlocul
# portii si pe stanga ultimului. Cine iese larg din drift le ia pe rand pe cele de pe dreapta.
#   - 28 m: in mijloc, la intrarea in arc (zona de franare): te obliga sa alegi o parte;
#   - 66 m: pe exterior, la iesirea din arc: pedeapsa iesirii largi;
#   - 74 m: POARTA, doua gonguri la +-3,6 m: golul din mijloc are 4,6 m;
#   - 87 m: chiar inaintea portalului de nord, pe dreapta: stanga ramane libera (in prelungirea golului).
# STATUILE CARE SCUIPA FOC din templul vertical (F). Perioada de 5 s e cererea dezvoltatorului.
FIRE_PERIOD = 5.0
FIRE_OUT = 2.0              # cat sta soclul in afara marginii drumului (in spatele balustradei, care e la +0,5)
FIRE_COVER = 0.45           # cat din latimea drumului ia jetul, de la marginea statuii
# (grade pe elice, latura): +1 = DREAPTA sensului = atriumul, -1 = STANGA = zidul templului. Alterneaza,
# deci ies doua pe fiecare parte; prima e dupa ce ai intrat de-a binelea (~48 m), ultima la ~35 m de iesire.
FIRE_SPOTS = [(105.0, 1.0), (195.0, -1.0), (285.0, 1.0), (375.0, -1.0)]
FIRE_HEAD_SCALE = 1.5
LEPER_DX, LEPER_DY = -7.6, 16.0   # Regele Lepros fata de muchia sariturii: pe pilonul iesirii din templu
TEMPLE_GONGS = [(28.0, 0.0, 0.75), (66.0, 5.0, 0.84), (74.0, -3.6, 1.0), (74.0, 3.6, 1.12), (87.0, 2.2, 1.26)]

if OUT_PATH:
    def pva(seq):
        return "PackedVector3Array(" + ", ".join(
            f"0, 0, 0, 0, 0, 0, {round(a, 2)}, {round(b, 2)}, {round(c, 2)}"
            for a, b, c in seq) + ")"

    main_pts = [godot(p, elevs[j]) for j, p in enumerate(pts)]

    # ---- latimi (idx). Jumatati de latime; globalul 4.5 (9 m) e A, D, F, G, H.
    # B: prin templu. Profilul se declara intr-o FEREASTRA DE CURGERE (`width_flow_windows`, tiparul
    # salii Carrara): latimea e anvelopa de jos a bucatilor, cu panta 1/15, deci trecerile se fac in
    # bucata mai lata si nicio margine nu e treapta. Bucatile (lungimi pe axa, de la start):
    #   159..190  nava de vest, 13 m  (drumul se largeste de la 9 m intre x -81 si portalul de la x -52)
    #   190..272  sala centrala, 16 m (plina pe arc: 212..250)
    #   272..302  nava de nord, 13 m  (drumul se strange spre 9 m pana dupa gopura de nord: la gopura ~9,8 m)
    S_PORTAL_W = s_near(-TEMPLE_HALF, 0.0)
    S_PORTAL_N = s_near(0.0, TEMPLE_HALF)
    NAVE_HW, HALL_HW = 6.5, 8.0

    def IDXs(sv):
        return r3(F_s(sv)[0])
    FLOW_PIECES = [(S_PORTAL_W - 29.0, S_PORTAL_W + 2.0, NAVE_HW),
                   (S_PORTAL_W + 2.0, S_PORTAL_N - 8.0, HALL_HW),
                   (S_PORTAL_N - 8.0, S_PORTAL_N + 22.0, NAVE_HW)]
    FLOW_S0, FLOW_S1 = S_PORTAL_W - 64.0, tag_s["B cale N sfarsit"] + 48.0
    S_BAKHENG = tag_s["B cale N sfarsit"] + 15.0   # de aici sectorul de 7 m al lui C

    def hw_at(sv):
        """Semilatimea soselei la `sv` metri pe axa: regula ferestrei de curgere din Track (anvelopa de jos
        a bucatilor, panta 1/15). In afara ferestrei, latimea globala (caile A, D, H, unde stau balustradele)."""
        sv = sv % total
        if not (FLOW_S0 <= sv <= FLOW_S1):
            return HALF_WIDTH
        pieces = list(FLOW_PIECES) + [(0.0, FLOW_PIECES[0][0], HALF_WIDTH),
                                      (FLOW_PIECES[-1][1], S_BAKHENG, HALF_WIDTH), (S_BAKHENG, FLOW_S1 + 200.0, 3.5)]
        out = 1e9
        for a_, b_, w_ in pieces:
            d_ = a_ - sv if sv < a_ else (sv - b_ if sv > b_ else 0.0)
            out = min(out, w_ + d_ / 15.0)
        return out
    # F: templul vertical, 11 m (HEL_HW) — vezi FIRE_COVER: jetul unei statui ia partea ei, cealalta trebuie
    # sa ramana un culoar adevarat. Rampele de 30 m ale sectorului stau in AFARA lui (Track._width_blend):
    # spre vest pe dreapta din piata (poarta templului e deja la 11 m), spre sud pe causeway, unde drumul
    # revine la 9 m cu ~20 m inaintea muchiei.
    S_HEL_IN, S_HEL_OUT = hel_s(0), hel_s(HEL_SWEEP)
    S_SERP0 = S_HEL_IN - 30.0
    S_SERP1 = S_HEL_OUT + 6.0
    _hw_flow = hw_at

    def hw_at(sv):   # noqa: F811 — inveleste regula ferestrei de curgere cu sectorul templului
        sv = sv % total
        if S_SERP0 <= sv <= S_SERP1:
            return HEL_HW
        d_ = S_SERP0 - sv if sv < S_SERP0 else sv - S_SERP1
        if d_ < 30.0:
            k_ = 1.0 - d_ / 30.0
            return HALF_WIDTH + (HEL_HW - HALF_WIDTH) * (k_ * k_ * (3.0 - 2.0 * k_))
        return _hw_flow(sv)

    def axis_baked(px, py, sv=None):
        """Punctul de pe axa COAPTA cel mai apropiat de (px, py) de harta, cu tangenta lui. Poligonul de
        control taie arcele, curba coapta nu: ce se aseaza la marginea drumului intr-un viraj strans
        (balustradele din templu, statuile) se masoara de la curba, nu de la poligon. `sv` = lungimea pe
        axa a punctului cautat: restrange cautarea la etajul lui (vezi F_s)."""
        if not fmap:
            return None
        cand = range(len(fmap))
        if sv is not None:
            g_ = (sv % total) / total
            cand = [q for q in cand if min(abs(fmap[q][3] - g_), 1.0 - abs(fmap[q][3] - g_)) <= F_S_WINDOW]
        j = min(cand, key=lambda q: (fmap[q][0] - px) ** 2 + (-fmap[q][1] - py) ** 2)
        best = None
        for q in (j - 1, j):
            a_, b_ = fmap[q % len(fmap)], fmap[(q + 1) % len(fmap)]
            ax_, ay_, bx_, by_ = a_[0], -a_[1], b_[0], -b_[1]
            dx_, dy_ = bx_ - ax_, by_ - ay_
            l2_ = dx_ * dx_ + dy_ * dy_
            if l2_ < 1e-9:
                continue
            u_ = max(0.0, min(1.0, ((px - ax_) * dx_ + (py - ay_) * dy_) / l2_))
            cx_, cy_ = ax_ + u_ * dx_, ay_ + u_ * dy_
            dd_ = (cx_ - px) ** 2 + (cy_ - py) ** 2
            if best is None or dd_ < best[0]:
                ln_ = math.sqrt(l2_)
                best = (dd_, cx_, cy_, dx_ / ln_, dy_ / ln_)
        return best[1:] if best else None

    width_segments = [(IDXs(a_), IDXs(b_), w_) for a_, b_, w_ in FLOW_PIECES] + [
        (IDXs(S_SERP0), IDXs(S_SERP1), HEL_HW),
        # C: Bakheng, 7 m (urcarea, platforma, coborarea pana la calea uriasilor).
        (IDX("B cale N sfarsit", 15.0), IDX("D cale inceput", -20.0), 3.5),
        # E: terasa Bayonului, 14 m (turnurile cu fete stau PE ea, pasul 6).
        (IDX("E terasa V", -10.0), IDX("E terasa E", 10.0), 7.0),
    ]
    # Fereastra: de pe calea de vest (9 m constant) pana in sectorul Bakheng (7 m constant).
    flow_windows = [(IDXs(FLOW_S0), IDXs(FLOW_S1))]
    # Poarta de Sud: deschiderea de 7 m (pilonii in afara benzii, brief §7 pasul 1, ProbeLaneClear).
    pinches = [(IDX("D poarta", -8.0), IDX("D poarta", 8.0), 3.5)]

    # ---- rape cu apa (len). Adancimea e relativa la cota MEDIATA a drumului; podeaua absoluta taie.
    ravines = [
        # 0: bratul de V al santului Angkor Wat, pe ambele parti ale caii de vest.
        (LENp(-MOAT_W_OUT, 0.0), LENp(-MOAT_IN_W, 0.0), 20, 0),
        # 1: bratul de N, pe ambele parti ale caii de nord.
        (LENp(0.0, MOAT_IN), LENp(0.0, MOAT_OUT), 20, 0),
        # 2: bratul de S, pe DREAPTA lui H (spre V, dreapta = N): turnurile oglindite.
        (LENp(MOAT_OUT, -112.0), LENp(-MOAT_W_OUT, -112.0), 20, 1),
        # 3: Srah Srang, pe STANGA lui H, imediat dupa coltul de SE.
        (LENp(92.0, -112.0), LENp(8.0, -112.0), 20, -1),
        # 4: santul Angkor Thom, pe ambele parti ale caii uriasilor.
        (LEN("D cale inceput"), LEN("D poarta", -12.0), 20, 0),
    ]
    # PIATA REGALA: pana la 6 dec 2026 un platou de banc (`custom_bench_patches`) la +14, cu marginea de
    # est dura pe fata Terasei Elefantilor. Templul vertical sta acum pe coltul lui de NE si causeway-ul
    # de iesire coboara pe linia fostei terase, deci platoul a iesit: terenul urmeaza soseaua.
    bench = []
    floors = [(0, -2.0), (1, -2.0), (2, -2.0), (3, -1.5), (4, 8.5)]
    widths = [(0, 70.0), (1, 40.0), (2, 36.0), (3, 45.0), (4, 40.0)]
    # Rapa 2 (bratul de S) NU are intrare: apa ei vine din umplerea rapei 0 (inelul santului e o singura
    # albie sub 0,5, iar umplerea nu are side_lock), deci o intrare proprie n-are nicio celula libera si
    # tipareste „rapa 2 n-are nicio celula sub 0.5” desi santul de sud are apa si plasa de repunere
    # (RavineWater_0 acopera x -197..94, z 66..104; masurat). Fara intrare, avertismentul dispare.
    water = [(0, WATER_AW, 16.0), (1, WATER_AW, 16.0),
             (3, WATER_SRAH, 16.0), (4, WATER_THOM, 16.0)]

    # ---- sol (idx): laterita (praf) pe tot turul MINUS caile si terasele de piatra (brief §7 pasul 2).
    stone = sorted([
        (IDX("A start", -30.0), IDXp(0.0, 112.0)),   # calea de vest, gopura, TEMPLUL, gopura N, calea de nord
        (IDX("D cale inceput"), IDX("D colt piata", -20.0)),         # calea uriasilor + poarta
        (IDX("E rampa V jos"), IDX("E rampa E jos")),               # terasa Bayonului
        (IDX("F templu intrare", -34.0), IDX("F coama sfarsit")),   # templul vertical + causeway-ul de iesire
    ])
    dirt = []
    for k, (a, b) in enumerate(stone):
        nxt = stone[(k + 1) % len(stone)][0]
        if nxt < b:
            nxt += 1.0
        if nxt > 1.0:
            dirt.append((b, 1.0))
            dirt.append((0.0, nxt - 1.0))
        else:
            dirt.append((b, nxt))
    dirt = [(r3(a), r3(b)) for a, b in dirt if b - a > 1e-3]

    # ---- PASUL 6: balustradele de gresie (stil 3 in Track._build_parapets) pe caile peste sant.
    # Fractii pe LUNGIME. Pasul 3 a gasit 2 `[blocaj]` in gramada de la start: masini impinse peste
    # marginea caii de vest, pe malul santului — balustrada le inchide. Calea de vest are cate UN gol
    # pe fiecare parte (brief §2 randul A: „singurele locuri unde cazi in sant”, punctuatie, nu
    # regula), dincolo de gramada de la start (x < -140); calea uriasilor (D) e continua: uriasii
    # care tin naga sunt zidurile ei (drafting si imbranceli).
    GAP = 7.0

    # 4 zecimale, nu 3: pe un tur de 2.432 m pasul de 0,001 e 2,4 m, iar un gol de 7 m iesea 4 sau
    # 12 m (masurat cu tools/probe_angkor_pas6.gd).
    def lenx(x):
        return round(F_s(s_near(x, 0.0))[1], 4)

    # Marginile GOLULUI se rotunjesc SPRE zid, nu la cel mai apropiat: `F_s` intoarce fractia unui
    # punct copt, iar Track ia in zid doar punctele cu fractia in interval. Rotunjit la cel mai
    # apropiat, capatul cadea cand deasupra, cand dedesubtul punctului sau (0,046221 -> 0,0462: punctul
    # de la x -123,4 iesea din zid) si golul de 7 m devenea de 12 — s-a vazut la 6 dec 2026, cand
    # F refacut a lungit turul si a mutat toate rotunjirile (ProbeAngkorPas6 (c)).
    # Si cu o marja de 2e-6: harta de fractii are 6 zecimale, deci un punct copt cu fractia 0,0435002 apare
    # in ea ca 0,043500 si „rotunjit in sus” ramane 0,0435 — sub punct. S-a vazut cand templul vertical a
    # lungit turul la 2.681 m si punctul de la x -123,36 a cazut exact pe o zecime de miime (golul: 12 m).
    def lenx_end(x):
        return math.ceil((F_s(s_near(x, 0.0))[1] + 2e-6) * 1e4) / 1e4

    def lenx_start(x):
        return math.floor((F_s(s_near(x, 0.0))[1] - 2e-6) * 1e4) / 1e4
    parapets = [
        # calea de vest, latura +1: de la malul de vest la gol, apoi de la gol la gopura
        (lenx(-198.0), lenx_end(-120.0 - GAP / 2), 1, 3), (lenx_start(-120.0 + GAP / 2), lenx(-MOAT_IN_W - 2.0), 1, 3),
        # latura -1, golul mai departe
        # golul de pe -1 era la -95: cu malul mutat la -104 cadea pe uscat (val 1) -> -140
        (lenx(-198.0), lenx_end(-140.0 - GAP / 2), -1, 3), (lenx_start(-140.0 + GAP / 2), lenx(-MOAT_IN_W - 2.0), -1, 3),
        # curtea de vest a templului (B), ambele laturi: de la iesirea din gopura pana la aripile portalului
        # (care incep la x -66 si sunt din model, pe corpul tubului). Aici soseaua se largeste de la 9 la ~11 m:
        # zidul din cod urmeaza marginea reala, iar pielea naga la fel (`hw_at`).
        (lenx(-89.5), lenx(-67.5), 0, 3),
        # calea de nord (B), ambele laturi, de la gopura de nord (fata ei de N la y ~74) pana la capatul caii:
        # balustrada naga peste sant, ca la A si D. Desfacuta spre masinile care ies din gopura.
        # Incepe la y 60, INAUNTRUL aripilor portalului de nord (care se deschid de la 6 m lateral la y 54,5 la
        # 9,5 m la y 69,7): capatul desfacut al balustradei (2,5 m in afara) sta in spatele aripii si iese de sub
        # ea pe la y ~63, in unghi mic. Pornita de la capatul aripilor (y 71), avea capatul la 7,7 m lateral, adica
        # IN palnie: ProbeRace, seed-urile 33-48, 2 ejectari „perete” la 29-39 m/s fix pe capat, la (-6..-9, 70).
        (LENp(0.0, 60.0), LENp(0.0, 103.0), 0, 3),
        # calea uriasilor, ambele laturi, pana inaintea pilonilor portii
        (LEN("D cale inceput", 2.0), LEN("D poarta", -10.0), 0, 3),
        # Srah Srang, STANGA (spre bazin), de la iesirea din coltul de SE pana dupa bazin. Prima
        # rulare a pasului 6 (16 seed-uri): 22 de `[blocaj]` la frac 0,78-0,84, TOATE la sfarsitul
        # ploii — pe ud, masinile ies largi din virajul la dreapta de SE si cad pe malul bazinului,
        # cu 1 m sub sosea, de unde nu mai urca (prag lateral > 0,3 m = zid). Pe uscat: 0.
        (round(F_s(s_near(100.0, -112.0))[1], 4), round(F_s(s_near(4.0, -112.0))[1], 4), -1, 3),
        # Malul santului Angkor Wat, DREAPTA lui H (rapa 2), pana inaintea virajului de vest. A doua
        # rulare (cu stanga inchisa): 4 `[blocaj]` + 3 repuneri, toate in prima ploaie si toate pe
        # DREAPTA, cu Autobuzul: rapa 2 n-are apa (avertismentul „rapa 2 n-are nicio celula sub 0.5”,
        # preexistent pe main), deci masina cazuta nu intra in plasa de apa — ramane in santul uscat,
        # cu 1 m sub sosea. Balustrada joasa nu ascunde reflexia de la camera de joc (10 m).
        (round(F_s(s_near(100.0, -112.0))[1], 4), round(F_s(s_near(-196.0, -112.0))[1], 4), 1, 3),
        # TEMPLUL VERTICAL (F), ambele laturi, de pe dreapta din piata pana pe causeway-ul de iesire. In
        # templu DREAPTA e atriumul (golul din mijloc), STANGA e zidul. Capatul desfacut sta pe dreapta din
        # piata, la ~20 m inaintea portii (lectia portalului de nord: niciun capat de balustrada intr-o
        # palnie sau intr-un viraj); celalalt capat e la ~14 m inaintea muchiei, ca aterizarea sa n-aiba ziduri.
        (round(F_s(S_HEL_IN - 52.0)[1], 4), round(F_s(tag_s["F coama sfarsit"] - 14.0)[1], 4), 0, 3),
    ]
    SERP_WALL_L0 = parapets[-1][0]
    # TABLIERUL IN AER (len): elicea si primii metri ai iesirii, pana cand drumul a iesit din scobitura
    # (HOLLOW_R + HOLLOW_WALL). Punctele din interval nu mai trag terenul (altfel etajele s-ar media intre
    # ele si atriumul s-ar umple pana la cota iesirii); dincolo de el causeway-ul e pe pamant.
    HOLLOW_R, HOLLOW_WALL = 40.0, 8.0
    S_DECK1 = S_HEL_OUT + math.sqrt((HOLLOW_R + HOLLOW_WALL) ** 2 - HEL_R ** 2) + 2.0
    overpass = [(round(F_s(S_HEL_IN + 1.0)[1], 4), round(F_s(S_DECK1)[1], 4))]

    # ---- masive (coordonate Godot: gx = x, gz = -y)
    def peak(name, x, y, e, r):
        return f"""
[node name="{name}" type="Marker3D" parent="Peaks"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {e}, {-y})
gizmo_extents = {r}
script = ExtResource("2_peak")
radius_m = {r}
"""
    # Phnom Bakheng: domul sub platforma (+32), cu flancurile pe care urca si coboara soseaua.
    peaks_txt = peak("PhnomBakheng", -110.0, 205.0, Y_BAK - 2.0, 95.0)

    # ---- ramura: galeria Ta Prohm (scurtatura). Fara domino aici (pasul 5).
    # Val 1: tema `angkor` n-are `branch_surface`, deci banda iesea pe implicit (nisip in culoarea
    # ierbii): din bucla nu se vedea nicio scurtatura, iar poarta-copac statea in pajiste. `surface = 3`
    # (GRAVEL) in tenta gresiei/lateritei (brief §3: „molozul din scurtatura”). Comentariile NU intra in
    # textul .tscn: un `#` intre proprietati opreste parserul (memoria `tscn-comentariu-taie-proprietati`).
    br_godot = [godot(p_, p_[2]) for p_ in br_pts]
    branch_txt = """
[node name="GaleriaTaProhm" type="Path3D" parent="."]
curve = SubResource("Curve3D_galeria")
script = ExtResource("3_branch")
branch_half_width = 3.0
label = "Galeria Ta Prohm"
speed_factor = 0.85
bumpiness = 0.08
tint = Color(0.78, 0.6, 0.48, 1)
"""
    # ---- HAZARDURILE-SEMNATURA (pasul 5). Parametrii sunt cei validati de sondele pasului 1.
    # Dominoul din galeria Ta Prohm: 3 x RimBoulderHazard la 25 m unul de altul. Nodul sta pe asfalt, in
    # punctul de impact, cu +X local spre peretele de pe care cade blocul: aici peretele de VEST al
    # galeriei (rotatie de 180 de grade in jurul lui Y; matricea e simetrica, deci nu conteaza ordinea
    # randuri/coloane). `start_clock` mai mare = cade mai devreme: cel mai INDEPARTAT are 2,4, deci
    # valul vine spre masina. Modelul ramane bolovanul implicit pe clasa temei (`rockfall_class`)
    # pana la blocul de bolta (hero-asset, pasul 7).
    w_in = next(w for w in WPTS if w[4] == "G ocol intrare")
    w_out = next(w for w in WPTS if w[4] == "G ocol iesire")
    hz_txt = ""
    for k_, (s_, clk_) in enumerate(((33.0, 0.0), (55.0, 1.2), (80.0, 2.4))):
        t_ = s_ / br_len
        bx_ = w_in[0] + (w_out[0] - w_in[0]) * t_
        by_ = w_in[1] + (w_out[1] - w_in[1]) * t_
        be_ = w_in[3] + (w_out[3] - w_in[3]) * t_
        hz_txt += f"""
[node name="Domino{k_}" type="Node3D" parent="Hazarduri"]
transform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, {r2(bx_)}, {r2(be_)}, {r2(-by_)})
script = ExtResource("4_rim")
period = {DOMINO_PERIOD}
start_clock = {clk_}
rim_offset = 2.0
rim_height = 6.0
crush_seconds = 3.0
invert_steer = false
warn_sfx = &"root_creak"
model = ExtResource("22_block")
model_scale = 1.0
"""
    # Elefantul de la Poarta de Sud: SlidingHazard TRAVERSARE prin HazardMarker (tiparul G_Elefant din
    # Track14), in piata de DUPA poarta, la 22 m. sweep_speed 3 m/s -> ciclul ~23 s; `ai_yields`: AI-ul
    # il vede prin CROSSING_GROUP (incetineste si ocoleste), aceeasi informatie ca jucatorul. Modelul e
    # `asian_elephant.glb` (kit §1.3, val 1), cu cheile lui in world_prop.gd si sliding_hazard.gd.
    ex_, ey_ = pos_at(tag_s["D poarta"] + ELEPHANT_AFTER_GATE)
    hz_txt += f"""
[node name="ElefantPoarta" type="Marker3D" parent="Hazarduri"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(ex_)}, {Y_POARTA}, {r2(-ey_)})
script = ExtResource("5_hzm")
model = ExtResource("6_eleph")
model_classes = {{
"Elephant_Mesh_Accente": "tri:elephant_hide"
}}
face_travel = true
follow_ground = true
motion = 1
sweep_speed = 3.0
ai_yields = true
contact_sfx = &"elephant_trumpet"
""" + (f"sweep_phase = {ELEPHANT_PHASE}\n" if ELEPHANT_PHASE >= 0.0 else "")
    # ---- TEMPLUL (B): tubul. Originea la portalul de vest, +Z local = sensul de mers (spre est acolo).
    # Sala (`hall_*`) e pe TOT tubul: peretii stau pe marginea soselei oriunde e mai lata decat
    # TEMPLE_TUBE_HW, iar tavanul urca de la TEMPLE_CEIL la TEMPLE_HALL_CEIL odata cu largirea.
    tpx_, tpy_ = pos_at(S_PORTAL_W)
    tube_len_ = S_PORTAL_N - S_PORTAL_W
    hz_txt += f"""
[node name="TunelTemplu" type="Node3D" parent="Hazarduri"]
transform = Transform3D(0, 0, 1, 0, 1, 0, -1, 0, 0, {r2(tpx_)}, {r2(elev_at(S_PORTAL_W))}, {r2(-tpy_)})
script = ExtResource("55_signal")
tunnel_length = {r2(tube_len_)}
tunnel_half_width = {TEMPLE_TUBE_HW}
tunnel_ceiling = {TEMPLE_CEIL}
camera_tail_m = 12.0
tube_only = true
tube_class = "angkor_sandstone"
frame_class = "angkor_sandstone"
wing_end_height_m = 1.1
hall_ceiling = {TEMPLE_HALL_CEIL}
hall_from_m = 0.0
hall_to_m = {r2(tube_len_)}
""" + ("tube_visible = false\n" if TEMPLE_GLB_OK else "")
    print(f"  templu: portal V s {S_PORTAL_W:.1f} (idx {IDXs(S_PORTAL_W)}), portal N s {S_PORTAL_N:.1f} "
          f"(idx {IDXs(S_PORTAL_N)}), tub {tube_len_:.1f} m")
    # Gongurile: nodul sta PE asfalt sub disc, cu -Z local pe sensul de mers (baza pe randuri, ca perdeaua).
    # `ceiling_height` = tavanul tubului in acel loc (franghiile urca pana la el).
    for k_, (gm_, glat_, gpitch_) in enumerate(TEMPLE_GONGS):
        gs2_ = S_PORTAL_W + gm_
        ga_, gb_ = pos_at(gs2_ - 1.0), pos_at(gs2_ + 1.0)
        gfx_, gfz_ = gb_[0] - ga_[0], -(gb_[1] - ga_[1])
        gfl_ = math.hypot(gfx_, gfz_)
        gfx_, gfz_ = gfx_ / gfl_, gfz_ / gfl_
        gzx_, gzz_ = -gfx_, -gfz_                # basis.z = -inainte
        gxx_, gxz_ = gzz_, -gzx_                 # basis.x = up x basis.z = dreapta sensului
        gcx_, gcy_ = pos_at(gs2_)
        gwx_, gwz_ = gcx_ + gxx_ * glat_, -gcy_ + gxz_ * glat_
        gw_ = max(TEMPLE_TUBE_HW, hw_at(gs2_))
        gceil_ = TEMPLE_CEIL + (TEMPLE_HALL_CEIL - TEMPLE_CEIL) * max(0.0, min(1.0, (gw_ - TEMPLE_TUBE_HW) / (
            HALL_HW - TEMPLE_TUBE_HW)))
        hz_txt += f"""
[node name="Gong{k_}" type="Node3D" parent="Hazarduri"]
transform = Transform3D({r3(gxx_)}, 0, {r3(gzx_)}, 0, 1, 0, {r3(gxz_)}, 0, {r3(gzz_)}, {r2(gwx_)}, {r2(elev_at(gs2_))}, {r2(gwz_)})
script = ExtResource("57_gong")
ceiling_height = {r2(gceil_)}
pitch = {gpitch_}
"""
        print(f"  gong {k_}: {gm_:.0f} m de portal, lateral {glat_:+.1f} (semilatime {hw_at(gs2_):.2f}), tavan {gceil_:.1f} m")
    # ---- PASUL 6: turnurile Bayonului (corpuri statice cu nume, ca ProbeLaneClear sa le raporteze
    # pe nume). Corpul ramane si dupa hero-asset: `bayon_face_tower_a` (pasul 7) e doar vizualul,
    # in DecorManual, ca la stalpii Carrara.
    e0 = tag_s["E terasa V"]
    towers_txt = ""
    decor_txt = ""
    for k_, (ds_, off_) in enumerate(BAYON_TOWERS):
        tx_, ty_ = pos_at(e0 + ds_)
        ty_ += off_
        tz_ = Y_BAYON + BAYON_TOWER_SIZE[1] * 0.5 - 1.0   # 1 m sub terasa, ca sa nu ramana fanta
        towers_txt += f"""
[node name="BayonTurn{k_}" type="StaticBody3D" parent="Obstacole"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(tx_)}, {r2(tz_)}, {r2(-ty_)})

[node name="Forma" type="CollisionShape3D" parent="Obstacole/BayonTurn{k_}"]
shape = SubResource("Box_bayon")

"""
        # Vizualul (pasul 7, kit §1.1): `bayon_face_tower_a.glb` in DecorManual, FARA corp
        # (`coliziune="none"`): coliziunea ramane cutia de mai sus, pe care modelul o umple exact
        # (originea la baza, deci baza cutiei = 1 m sub terasa). Variantele a, b, c (kit §1.1, val 1).
        decor_txt += f"""
[node name="Bayon{"ABC"[k_]}{k_}" parent="DecorManual" instance=ExtResource("{("10_bayon", "12_bayon_b", "13_bayon_c")[k_]}")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(tx_)}, {r2(Y_BAYON - 1.0)}, {r2(-ty_)})
metadata/coliziune = "none"
"""
    # ---- VAL 1 (kit §1.2): portile prin care treci, cu `coliziune="mesh"` (carcasa convexa implicita
    # ar astupa deschiderea, brief §7 pasul 1) si cate un CameraZone cu tavanul declarat (memoria
    # `camera-zone-tavan-per-sala`: implicitul de 15 m nu corecteaza nimic sub un buiandrug de 8-9 m).
    # Baza fiecarui model = cota soselei in punctul lui; drumul trece pe -Z al modelului (+Y Blender).
    gx_, gy_ = pos_at(tag_s["D poarta"])
    ge_ = elev_at(tag_s["D poarta"])
    decor_txt += f"""
[node name="PoartaDeSud" parent="DecorManual" instance=ExtResource("14_gate_s")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(gx_)}, {r2(ge_)}, {r2(-gy_)})
metadata/coliziune = "mesh"
"""
    # Gopura de vest: soseaua merge spre +X, modelul o vrea pe -Z -> rotatie de -90 de grade in jurul
    # lui Y; randurile bazei: (0,0,-1), (0,1,0), (1,0,0) (memoria `tscn-transform-e-pe-randuri`).
    gs_ = s_near(GOPURA_X, 0.0)
    gpx_, gpy_ = pos_at(gs_)
    decor_txt += f"""
[node name="GopuraVest" parent="DecorManual" instance=ExtResource("15_gopura")]
transform = Transform3D(0, 0, -1, 0, 1, 0, {GOPURA_W_SCALE}, 0, 0, {r2(gpx_)}, {r2(elev_at(gs_))}, {r2(-gpy_)})
metadata/coliziune = "mesh"
"""
    # Gopura de nord (B) A IESIT (20 nov 2026). Pe traseul vechi statea peste calea de nord, la 30 m dupa
    # arcul de pe gazon. Acum portalul de nord al templului (y +52..54,5) e poarta, iar gopura cadea la doar
    # 10 m dupa el, cu golul (12,5 m) abia cat portalul (12,1 m) si cu aripile portalului DESCHIZANDU-SE spre
    # ea: masina care iesea pe langa perete nimerea stalpul. ProbeRace, seed-urile 33-48: 3 ejectari „perete”
    # la 31-42 m/s, toate la (-6, 61). Doua porti la 10 m una de alta erau oricum una in plus.
    # Poarta-copac: la intrarea ramurii, care merge spre S (+Z Godot) -> rotatie de 180 de grade, LATA de
    # 1,45 ori (golul 9,9 m; la 1,2 ProbeRace val 3 mai gasea 2 ejectari pe stalpi). Istoric:
    # 1,2 ori de-a curmezisul (golul 6,8 -> 8,2 m): ProbeRace val 2, masinile care intra in ramura pe
    # linia virajului loveau stalpul portii la 28 m/s. Suprafata ramurii ramane reteta temei (nisipul de
    # la pasul 6) cu tenta; GRAVEL (incercat la val 1) aducea doua ejectari noi la iesirea ramurii.
    tb0_ = next(w for w in WPTS if w[4] == "G ocol intrare")
    tb1_ = next(w for w in WPTS if w[4] == "G ocol iesire")
    tbl_ = math.hypot(tb1_[0] - tb0_[0], tb1_[1] - tb0_[1])
    tt_ = TREE_GATE_S / tbl_
    tgx_ = tb0_[0] + (tb1_[0] - tb0_[0]) * tt_
    tgy_ = tb0_[1] + (tb1_[1] - tb0_[1]) * tt_
    tge_ = tb0_[3] + (tb1_[3] - tb0_[3]) * tt_
    decor_txt += f"""
[node name="PoartaCopac" parent="DecorManual" instance=ExtResource("16_treegate")]
transform = Transform3D(-1.45, 0, 0, 0, 1, 0, 0, 0, -1, {r2(tgx_)}, {r2(tge_)}, {r2(-tgy_)})
metadata/coliziune = "mesh"
"""
    cam_txt = f"""
[node name="CameraPoartaDeSud" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(gx_)}, {r2(ge_)}, {r2(-gy_)})
script = ExtResource("17_camzone")
frac_from = {r3(IDX("D poarta", -14.0))}
frac_to = {r3(IDX("D poarta", 10.0))}
size = Vector3(12.0, 10.0, 24.0)
ceiling = 8.4
ceiling_dist = 20.0
blend_time = 0.35

[node name="CameraGopura" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(gpx_)}, {r2(elev_at(gs_))}, {r2(-gpy_)})
script = ExtResource("17_camzone")
frac_from = {r3(F_s(gs_ - 16.0)[0])}
frac_to = {r3(F_s(gs_ + 12.0)[0])}
size = Vector3(28.0, 10.0, 14.0)
ceiling = 9.0
ceiling_dist = 22.0
blend_time = 0.35

[node name="CameraPoartaCopac" type="Area3D" parent="."]
transform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, {r2(tgx_)}, {r2(tge_)}, {r2(-tgy_)})
script = ExtResource("17_camzone")
size = Vector3(10.0, 8.0, 22.0)
ceiling = 5.6
ceiling_dist = 16.0
blend_time = 0.35
"""
    # ---- VAL 2 (kit §1.4, §1.5): balustradele naga si uriasii pe LINIA zidului din cod (stil 3,
    # `Track._build_parapets`: marginea + PARAPET_GAP 0,25, grosimea 0,5, capatul dinspre masini
    # desfacut cu BALUSTRADE_FLARE_OUT 2,5 m pe BALUSTRADE_FLARE_M 16 m), cu tema `balustrade_skin`:
    # zidul ramane doar coliziune, modulele sunt vizualul (coliziune "none"). Latura +1 = DREAPTA
    # sensului (`_side_at` = dir x UP). Orientarea: X = spre exterior, Y = sus, Z = X x Y.
    def _rows(X, Y, Z):
        return (f"{r3(X[0])}, {r3(Y[0])}, {r3(Z[0])}, {r3(X[1])}, {r3(Y[1])}, {r3(Z[1])}, "
                f"{r3(X[2])}, {r3(Y[2])}, {r3(Z[2])}")

    def _cross(a, b):
        return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])

    _len_tab = [(sv_, F_s(sv_)[1]) for sv_ in [k_ * 0.5 for k_ in range(int(total / 0.5))]]

    def s_of_len(L):
        return min(_len_tab, key=lambda t: abs(t[1] - L))[0]

    def wall_pt(sv, sign, s_first, extra=0.0, baked_axis=False):
        """Punct pe axa zidului (harta) + tangenta lui (harta), cu desfacerea capatului."""
        def raw(u):
            px, py = pos_at(u)
            ax, ay = pos_at(u + 0.5)
            bx, by = pos_at(u - 0.5)
            tx, ty = ax - bx, ay - by
            n = math.hypot(tx, ty)
            tx, ty = tx / n, ty / n
            if baked_axis:
                fix_ = axis_baked(px, py, u)
                if fix_ is not None:
                    px, py, tx, ty = fix_
            k = min(1.0, max(0.0, u - s_first) / 16.0)
            fl = 2.5 * (1.0 - (k * k * (3.0 - 2.0 * k)))
            off = hw_at(u) + 0.25 + 0.25 + fl + extra
            # dreapta sensului pe harta: (ty, -tx)
            return px + ty * sign * off, py - tx * sign * off
        x0, y0 = raw(sv)
        x1, y1 = raw(sv + 1.0)
        tx, ty = x1 - x0, y1 - y0
        n = math.hypot(tx, ty)
        return x0, y0, tx / n, ty / n

    def g_basis_out(tx, ty, sign):
        # in Godot: dir = (tx, 0, -ty); exteriorul = dreapta * sign = (ty, 0, tx) * sign
        X = (ty * sign, 0.0, tx * sign)
        Y = (0.0, 1.0, 0.0)
        return X, Y, _cross(X, Y)

    def g_basis_fwd(tx, ty, back=False):
        Z = (tx, 0.0, -ty) if not back else (-tx, 0.0, ty)
        Y = (0.0, 1.0, 0.0)
        return _cross(Y, Z), Y, Z

    def place(name, rid, X, Y, Z, gx, gy, gz, col="none", anchor=None):
        # `anchor` = `metadata/ancora_sol` (punct LOCAL, tools/probe_manual.gd): fata terasei are
        # originea sub coama pe care o sustine; solul ei e piata, in fata fetei.
        an = "" if anchor is None else f"metadata/ancora_sol = Vector3({anchor[0]}, {anchor[1]}, {anchor[2]})\n"
        return an_wrap(name, rid, X, Y, Z, gx, gy, gz, col) + an

    def an_wrap(name, rid, X, Y, Z, gx, gy, gz, col):
        return (f'\n[node name="{name}" parent="DecorManual" instance=ExtResource("{rid}")]\n'
                f"transform = Transform3D({_rows(X, Y, Z)}, {r2(gx)}, {r2(gy)}, {r2(gz)})\n"
                f'metadata/coliziune = "{col}"\n')

    # Capetele naga AU corp (1 dec 2026, cererea dezvoltatorului: „obiectele de pe margine in care ai da
    # realist, daca n-au coliziune, sa aiba”). Masurat pe scena (cat de aproape de asfalt vine geometria, la
    # 0,15-1,4 m peste sosea): capul de la INCEPUTUL portiunii sta pe capatul desfacut, la 2,1-2,8 m de
    # margine -> `hull`. Capul de la SFARSIT sta pe linia zidului nedesfacuta, cu baza la -0,26..+0,93 m si
    # gluga de la 1,86 m cu pana la 0,59 m PESTE asfalt: un hull ar umple gluga pana jos (zid pe sosea), iar
    # `mesh` ar lasa o treapta de 0,3-0,5 m in fata fetei zidului, de care se agata masina care il razuieste
    # -> `trunk` (cilindru de 0,22 m pe axa modelului, la ~0,28 m de margine, cat fata zidului de 0,25).
    nb_ = 0
    for (L0, L1, side_, sty_) in parapets:
        s0_, s1_ = s_of_len(L0), s_of_len(L1)
        giants_ = abs(L0 - LEN("D cale inceput", 2.0)) < 1e-4
        for sign_ in ((-1.0, 1.0) if side_ == 0 else (float(side_),)):
            # capul naga la inceputul segmentului (spre masinile care vin), pe linia desfacuta
            serp_ = abs(L0 - SERP_WALL_L0) < 1e-6
            hx_, hy_, htx_, hty_ = wall_pt(s0_, sign_, s0_)
            X_, Y_, Z_ = g_basis_fwd(htx_, hty_)
            decor_txt += place(f"NagaCap{nb_}", "19_nagahead", X_, Y_, Z_, hx_, elev_at(s0_), -hy_, col="hull")
            nb_ += 1
            sv_ = s0_ + 2.0
            k_ = 0
            while sv_ <= s1_ - 2.0 + 1e-6:
                if giants_:
                    rid_ = "20_deva" if sign_ < 0 else "21_asura"
                    wx_, wy_, wtx_, wty_ = wall_pt(sv_, sign_, s0_, extra=0.55)
                else:
                    rid_ = "18_naga"
                    wx_, wy_, wtx_, wty_ = wall_pt(sv_, sign_, s0_, baked_axis=serp_)
                X_, Y_, Z_ = g_basis_out(wtx_, wty_, sign_)
                decor_txt += place(f"{'Urias' if giants_ else 'Naga'}{nb_}_{k_}", rid_, X_, Y_, Z_,
                                   wx_, elev_at(sv_), -wy_)
                sv_ += 4.0
                k_ += 1
            # cap si la celalalt capat, privind inainte
            ex_, ey_, etx_, ety_ = wall_pt(s1_, sign_, s0_)
            X_, Y_, Z_ = g_basis_fwd(etx_, ety_, back=True)
            decor_txt += place(f"NagaCap{nb_}", "19_nagahead", X_, Y_, Z_, ex_, elev_at(s1_), -ey_, col="trunk")
            nb_ += 1

    # Terasa Elefantilor (kit §1.4): modulele fetei, stalpii cu trompe si capatul au stat aici pana la
    # 6 dec 2026, pe muchia dura a platoului pietei. Au iesit odata cu platoul (vezi `bench`): in locul
    # coamei drepte e templul vertical. Regele Lepros ramane la muchia sariturii, pe dreapta, in afara
    # benzii, privind spre drum (+X lume).
    #
    # Sta PE PILONUL iesirii (macheta, `porch` mai jos), nu pe teren: langa muchie terenul e taluzul
    # causeway-ului si buza scobiturii templului, cu 4 m cadere sub talpa statuii — pe cota de teren iesea
    # ori ingropat, ori cu un colt in aer. `probe_manual` il va raporta PLUTESTE, ca pe capetele statuilor
    # de foc: masoara pana la teren, nu pana la macheta.
    crest_w_ = next(w for w in WPTS if w[4] == CREST_TAG)
    decor_txt += place("RegeleLepros", "26_leper", (0, 0, 1), (0, 1, 0), (-1, 0, 0),
                       crest_w_[0] + LEPER_DX, Y_TERASA - 0.6, -(crest_w_[1] + LEPER_DY), col="hull")

    # ---- STATUILE CARE SCUIPA FOC (`FireStatueHazard`): patru pe rampa din templu, alternand ATRIUM / ZID
    # / atrium / zid („4 of them in total, 2 on each side”). Cele dinspre atrium bat pe faza 0, cele din
    # zid pe 0,5 („they intermittently fire”): cand o parte arde, cealalta e stinsa. Jetul ia FIRE_COVER
    # din latimea drumului, de la marginea statuii. Cele dinspre atrium iau linia rapida (interiorul
    # elicei); cele din zid stau in nise.
    # Nodul sta la baza soclului, cu -Z local spre axa drumului. Punctul se ia de pe curba COAPTA.
    fire_at = []   # (grade, latura, x, y, cota) — soclurile si nisele din macheta templului
    for k_, (fdeg_, fsign_) in enumerate(FIRE_SPOTS):
        fs_ = hel_s(fdeg_)
        apx_, apy_ = pos_at(fs_)
        fix_ = axis_baked(apx_, apy_, fs_)
        if fix_ is None:
            pa_, pb_ = pos_at(fs_ - 0.5), pos_at(fs_ + 0.5)
            fix_ = (apx_, apy_) + norm((pb_[0] - pa_[0], pb_[1] - pa_[1]))
        fax_, fay_, ftx_, fty_ = fix_
        fhw_ = hw_at(fs_)
        # dreapta sensului pe harta: (ty, -tx)
        fpx_, fpy_ = fax_ + fty_ * fsign_ * (fhw_ + FIRE_OUT), fay_ - ftx_ * fsign_ * (fhw_ + FIRE_OUT)
        fjx_, fjz_ = -fty_ * fsign_, -ftx_ * fsign_           # jetul in Godot: (-dreapta * semn) cu z = -y
        fzx_, fzz_ = -fjx_, -fjz_                             # basis.z = -jet
        fxx_, fxz_ = fzz_, -fzx_                              # basis.x = up x basis.z
        fy_ = elev_at(fs_)
        fire_at.append((fdeg_, fsign_, fpx_, fpy_, fy_))
        hz_txt += f"""
[node name="StatuieFoc{k_}" type="Node3D" parent="Hazarduri"]
transform = Transform3D({r3(fxx_)}, 0, {r3(fzx_)}, 0, 1, 0, {r3(fxz_)}, 0, {r3(fzz_)}, {r2(fpx_)}, {r2(fy_)}, {r2(-fpy_)})
script = ExtResource("58_fire")
period = {FIRE_PERIOD}
phase = {0.0 if fsign_ > 0 else 0.5}
jet_from = {r2(FIRE_OUT - 0.2)}
jet_to = {r2(FIRE_OUT + 2.0 * fhw_ * FIRE_COVER)}
""" + ("plinth = false\npilot_lean = 0.9\n" if FIRE_STATUES_OK else "")
        fh_ = (fjx_, 0.0, fjz_)
        if FIRE_STATUES_OK:
            # Statuia modelata (tools/blender/build_angkor_fire_statues.py): originea e nodul, gura la
            # (0, 1,9, -0,75), deci sta pe nod cu aceeasi baza. Capul kala in nisele zidului, leul pe
            # contraforturile dinspre atrium. Fara corp: sta in spatele balustradei, care e deja zid.
            decor_txt += place(f"StatuieFocCap{k_}", "64_singha" if fsign_ > 0 else "63_kala",
                               (r3(fxx_), 0.0, r3(fxz_)), (0.0, 1.0, 0.0), (r3(fzx_), 0.0, r3(fzz_)),
                               fpx_, fy_, -fpy_)
        else:
            # Pana la asset: capul naga din kit (cele sapte guri), marit, pe soclul hazardului.
            fX_ = _cross((0.0, 1.0, 0.0), (-fh_[0], 0.0, -fh_[2]))
            k1_ = FIRE_HEAD_SCALE
            decor_txt += place(f"StatuieFocCap{k_}", "19_nagahead",
                               tuple(c_ * k1_ for c_ in fX_), (0.0, k1_, 0.0), tuple(-c_ * k1_ for c_ in fh_),
                               fpx_, fy_ + 1.1, -fpy_)
        print(f"  statuie {k_}: elice {fdeg_:.0f} grade, axa ({fax_:.1f}, {fay_:.1f}) s {fs_:.1f} idx {IDXs(fs_)}, "
              f"{'atrium (dreapta)' if fsign_ > 0 else 'zid (stanga)'}, semilatime {fhw_:.2f}, cota {fy_:.2f}")

    # ---- MACHETA TEMPLULUI VERTICAL (`GreyboxBlocks`: un mesh + un corp din cutii, pe atlasul de paleta).
    # Volumul prin care se conduce, pana la asset-ul modelat: zidul rotund al putului (cu poarta de intrare
    # si cu buza joasa peste care iese drumul), rampa plina de sub prima tura, planseul pe stalpi al
    # bucatii care trece PESTE drum (intrarea si primul sfert), podul si pilonul iesirii, podeaua
    # atriumului, soclurile si nisele statuilor, turnurile. Totul in coordonate de harta (x, y, cota);
    # `gb_` scrie cutia in Godot (z = -y).
    hel_len0, hel_len1 = F_s(S_HEL_IN)[1], F_s(S_HEL_OUT)[1]
    hel_r_ = [math.hypot(q_[0] - HEL_CX, -q_[1] - HEL_CY) for q_ in fmap if hel_len0 <= q_[3] <= hel_len1]
    HEL_R_BAKED = (min(hel_r_), max(hel_r_)) if hel_r_ else (HEL_R, HEL_R)
    print(f"  elicea coapta: raza {HEL_R_BAKED[0]:.2f}..{HEL_R_BAKED[1]:.2f} m (nominal {HEL_R:.2f}), "
          f"{len(hel_r_)} puncte; etajele la {(Y_TERASA - Y_PIATA) * 360.0 / HEL_SWEEP:.1f} m; "
          f"panta {100.0 * (Y_TERASA - Y_PIATA) / max(1.0, S_HEL_OUT - S_HEL_IN):.1f}%")
    GB_WALL, GB_RAMP, GB_COL, GB_FLOOR, GB_SOOT = 3, 4, 8, 1, 20   # sloturi Palette
    Y_BASE = 2.0                                  # talpa zidurilor (sub orice teren din jur)
    Y_RIM = Y_TERASA + 4.0                        # buza putului
    GATE_H = 9.0                                  # inaltimea libera a portii de intrare
    EDGE = HEL_HW + 0.95                          # de la axa la fata zidului (balustrada se termina la +0,75)
    BAND = HEL_HW + 0.78                          # ce trebuie sa ramana liber de o parte si de alta a axei
    RW = max(HEL_R, HEL_R_BAKED[1]) + EDGE        # fata interioara a zidului rotund
    RIN = min(HEL_R, HEL_R_BAKED[0]) - EDGE       # fata dinspre atrium a rampei pline
    WALL_T = 4.0
    SEG = 7.5                                     # grade pe segment de zid / de rampa
    SOLID_END = 300.0                             # pana aici rampa e plina; dincolo trece peste drum
    gb, gp = [], []

    def gb_(x, y, z0, z1, sx, sz, yaw, slot):
        if z1 - z0 > 0.05:
            gb.extend([r2(x), r2((z0 + z1) / 2.0), r2(-y), r2(sx), r2(z1 - z0), r2(sz), r2(yaw), slot])

    def gb_ring(deg, r0, r1, z0, z1, slot, span=SEG):
        """Sector de inel (prisma): intre razele r0..r1, `span` grade, centrat pe `deg`. Colturile de sus
        in sens trigonometric vazut de sus in Godot (z = -y): interior-stanga, interior-dreapta (in sens
        orar pe harta), exterior-dreapta, exterior-stanga."""
        if z1 - z0 <= 0.05:
            return
        a0_, a1_ = math.radians(deg - span / 2.0), math.radians(deg + span / 2.0)
        for rr_, aa_ in ((r0, a0_), (r0, a1_), (r1, a1_), (r1, a0_)):
            gp.extend([r2(HEL_CX + rr_ * math.sin(aa_)), r2(-(HEL_CY + rr_ * math.cos(aa_)))])
        gp.extend([r2(z1), r2(z1 - z0), slot])

    def in_entry(x, y):
        return x <= HEL_CX + 1.0 and abs(y - 437.0) <= BAND

    def in_exit(x, y):
        return y <= HEL_CY + 1.0 and abs(x - 112.0) <= BAND

    def seg_hits(deg, test):
        for i_ in range(7):
            a_ = math.radians(deg - SEG / 2.0 + SEG * i_ / 6.0)
            for j_ in range(5):
                rr_ = RW + WALL_T * j_ / 4.0
                if test(HEL_CX + rr_ * math.sin(a_), HEL_CY + rr_ * math.cos(a_)):
                    return True
        return False

    niches = {round(d_ % 360.0, 2): y_ for d_, sg_, _x, _y, y_ in fire_at if sg_ < 0}
    gate_deg, notch_deg = [], []
    for k_ in range(int(round(360.0 / SEG))):
        deg_ = k_ * SEG
        if seg_hits(deg_, in_entry):
            gate_deg.append(deg_)
            gb_ring(deg_, RW, RW + WALL_T, Y_PIATA + GATE_H, Y_RIM, GB_WALL)
        elif seg_hits(deg_, in_exit):
            notch_deg.append(deg_)
            gb_ring(deg_, RW, RW + WALL_T, Y_BASE, Y_TERASA - 1.8, GB_WALL)
        elif round(deg_, 2) in niches:
            ny_ = niches[round(deg_, 2)]
            gb_ring(deg_, RW, RW + WALL_T, Y_BASE, ny_, GB_WALL)
            gb_ring(deg_, RW + WALL_T - 1.0, RW + WALL_T, ny_, ny_ + 6.5, GB_SOOT)
            gb_ring(deg_, RW, RW + WALL_T, ny_ + 6.5, Y_RIM, GB_WALL)
        else:
            gb_ring(deg_, RW, RW + WALL_T, Y_BASE, Y_RIM, GB_WALL)
    # aripile: zidul drept de pe STANGA intrarii (nord) si de pe STANGA iesirii (est), care inchid felia
    # pe care drumul tangent o taie din zidul rotund — fara ele poarta ar fi o spartura, nu o poarta.
    wing_ = (RW + WALL_T) * math.sin(math.radians(max(gate_deg) - min(gate_deg) + SEG if gate_deg else 60.0))
    gb_(HEL_CX - (wing_ + 2.0) / 2.0, 437.0 + EDGE + 1.0, Y_BASE, Y_RIM, wing_ - 2.0, 2.0, 0.0, GB_WALL)
    gb_(112.0 + EDGE + 1.0, HEL_CY - (wing_ + 2.0) / 2.0, Y_BASE, Y_TERASA + 1.4, 2.0, wing_ - 2.0, 0.0, GB_WALL)
    # rampa: plina sub prima parte, planseu (cu o margine spre atrium, pe stalpi) unde trece peste drum
    for k_ in range(int(round(HEL_SWEEP / SEG))):
        d0_ = k_ * SEG
        top_ = hel_elev(d0_) - 0.6
        if d0_ + SEG <= SOLID_END + 1e-6:
            if top_ > Y_PIATA + 0.3:
                gb_ring(d0_ + SEG / 2.0, RIN, RW, Y_PIATA - 1.0, top_, GB_RAMP)
        else:
            gb_ring(d0_ + SEG / 2.0, RIN - 1.4, RW, top_ - 1.2, top_, GB_RAMP)
    for d_ in [SOLID_END + 7.5 + 22.5 * q_ for q_ in range(7)]:
        if d_ <= HEL_SWEEP:
            gb_ring(d_, RIN - 1.3, RIN - 0.1, Y_PIATA - 1.0, hel_elev(d_) - 1.8, GB_COL, span=3.6)
    # iesirea: planseul de peste put si zid, apoi pilonul de pe care pleaca causeway-ul
    porch_y0_ = HEL_CY - 29.0
    porch_y1_ = HEL_CY - (S_DECK1 - S_HEL_OUT) - 4.0
    gb_(112.0 - 0.7, (HEL_CY + porch_y0_) / 2.0, Y_TERASA - 1.8, Y_TERASA - 0.6, 2.0 * EDGE + 1.4, HEL_CY - porch_y0_,
        0.0, GB_RAMP)
    gb_(112.0, (porch_y0_ + porch_y1_) / 2.0, Y_BASE, Y_TERASA - 0.6, 22.0, porch_y0_ - porch_y1_, 0.0, GB_WALL)
    assert porch_y1_ + 2.5 < CREST_Y + LEPER_DY < porch_y0_ - 2.5 and abs(LEPER_DX) + 2.5 < 11.0, (
        "Regele Lepros nu mai sta pe pilonul iesirii")
    # podeaua atriumului: o lespede cu 8 cm PESTE cota la care scobitura plafoneaza terenul (ea il
    # coboara la Y_PIATA, dar nu-l si ridica pana acolo). Sub teren se vedea doar unde terenul cadea
    # sub ea — o pana portocalie intr-un colt al curtii, ca un defect. Colturile patratului intra sub
    # rampa plina si sub planseu, nu in drum.
    gb_(HEL_CX, HEL_CY, Y_PIATA - 1.5, Y_PIATA + 0.08, 2.0 * RIN, 2.0 * RIN, 0.0, GB_FLOOR)
    # soclurile statuilor dinspre atrium: contraforti pe fata rampei
    for d_, sg_, x_, y_, e_ in fire_at:
        if sg_ > 0:
            gb_(x_, y_, Y_PIATA - 1.0, e_, 2.6, 2.6, 90.0 - d_, GB_COL)
    # turnurile (prasat) de pe buza: NE, SV si cel de peste poarta (NV); SE e iesirea. Cu templul modelat
    # sunt turnurile Bayon din kit (fete pe patru laturi), nu cutiile.
    for d_ in ((45.0, 225.0, 315.0) if not VT_GLB_OK else ()):
        z_ = Y_RIM
        for sz_, h_ in ((8.0, 4.0), (6.0, 3.5), (4.0, 3.0), (2.2, 2.5)):
            gb_ring(d_, RW + 4.5 - sz_ / 2.0, RW + 4.5 + sz_ / 2.0, z_, z_ + h_, GB_WALL,
                    span=math.degrees(2.0 * math.atan(sz_ / 2.0 / (RW + 4.5 + sz_ / 2.0))))
            z_ += h_
    print(f"  macheta templului: {len(gb) // 8} cutii + {len(gp) // 11} prisme; zid R {RW:.2f}..{RW + WALL_T:.2f}, buza +{Y_RIM:.0f}; "
          f"poarta la {min(gate_deg):.1f}..{max(gate_deg):.1f} grade, buza joasa la "
          f"{min(notch_deg):.1f}..{max(notch_deg):.1f}")
    # Sursa de adevar pentru templul modelat (`tools/blender/build_angkor_vertical_temple.py`): tot ce
    # stie macheta, in cadrul HARTII (x est, y nord, z cota). Modelul e doar VIZUAL si imbraca macheta,
    # care ramane corpul (mesh-ul ei se ascunde). Tiparul `angkor_temple_shell.json` din B.
    import json as _json
    road_ = []
    sv_ = S_HEL_IN - 60.0
    while sv_ <= tag_s["F coama sfarsit"] + 40.0:
        rx_, ry_ = pos_at(sv_)
        road_.append([round(sv_ - S_HEL_IN, 2), r2(rx_), r2(ry_), r2(elev_at(sv_)), r2(hw_at(sv_))])
        sv_ += 2.0
    vt_ = {
        "_doc": "Templul vertical din Angkor (F), scris de tools/gen_angkor_route.py. Cadrul hartii: x est, "
                "y nord, z cota (Godot: gx = x, gz = -y). Unghiurile: grade ORARE de la nord, in jurul centrului.",
        "center": [r2(HEL_CX), r2(HEL_CY)], "hel_r": HEL_R, "hel_r_baked": list(HEL_R_BAKED),
        "hel_sweep": HEL_SWEEP, "hel_hw": HEL_HW,
        "y_base": Y_BASE, "y_piata": Y_PIATA, "y_terasa": Y_TERASA, "y_rim": Y_RIM, "gate_h": GATE_H,
        "rw": RW, "wall_t": WALL_T, "rin": RIN, "edge": EDGE, "band": BAND, "seg": SEG, "solid_end": SOLID_END,
        "gate_deg": gate_deg, "notch_deg": notch_deg,
        "niches": [[d_ % 360.0, y_] for d_, sg_, _x, _y, y_ in fire_at if sg_ < 0], "niche_h": 6.5,
        "fire": [[d_, sg_, r2(x_), r2(y_), r2(e_)] for d_, sg_, x_, y_, e_ in fire_at],
        "columns": [d_ for d_ in [SOLID_END + 7.5 + 22.5 * q_ for q_ in range(7)] if d_ <= HEL_SWEEP],
        "towers": [45.0, 225.0, 315.0],
        "porch": {"y0": r2(porch_y0_), "y1": r2(porch_y1_), "x": 112.0},
        "crest_y": CREST_Y, "s_in": 0.0, "s_out": round(S_HEL_OUT - S_HEL_IN, 2),
        "s_deck1": round(S_DECK1 - S_HEL_IN, 2), "s_crest": round(tag_s["F coama sfarsit"] - S_HEL_IN, 2),
        "road": road_,
        "boxes": gb, "prisms": gp,
    }
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "angkor_vertical_temple.json"),
              "w", encoding="utf-8", newline="\n") as f_:
        _json.dump(vt_, f_, indent=1)
    if VT_GLB_OK:
        # Templul modelat: in cadrul hartii, cu originea pe axa tamburului si z = 0 la talpa zidurilor.
        # Doar VIZUAL: corpul e macheta (mai jos, cu mesh-ul ascuns).
        decor_txt += place("TempluVerticalModel", "61_vtemple", (1, 0, 0), (0, 1, 0), (0, 0, 1),
                           HEL_CX, Y_BASE, -HEL_CY)
        for k_, d_ in enumerate((45.0, 225.0, 315.0)):
            a_ = math.radians(d_)
            rx_, ry_ = math.sin(a_), math.cos(a_)
            sx_, sy_, sz_ = VT_TOWER_SCALE
            # fata -Z a modelului spre axa tamburului: Z = +raza in Godot (x, -y)
            Z_ = (rx_ * sz_, 0.0, -ry_ * sz_)
            X_ = (-ry_ * sx_, 0.0, -rx_ * sx_)               # Y x Z: baza dreapta, nu oglinda
            # cu 0,9 m spre exterior fata de axa zidului: talpa (7,8 m) nu ajunge peste drum, iar ce iese
            # in afara sta pe consolele din model (VT_TOWER_R in build_angkor_vertical_temple.py)
            rr_ = RW + WALL_T / 2.0 + 0.9
            decor_txt += place(f"TempluVerticalTurn{k_}", "12_bayon_b" if k_ == 1 else "10_bayon",
                               X_, (0.0, sy_, 0.0), Z_, HEL_CX + rr_ * rx_, Y_RIM, -(HEL_CY + rr_ * ry_))
        # curtea: banianul pe insula din mijlocul iazului, lotusi si nuferi pe apa (cotele din constructor:
        # podeaua +0,08, insula +0,5, apa +0,2). Nu ficusul din kit: are un zid de 5 m in el, care in
        # curte domina tot, iar coroana lui e mica (captura din 7 dec 2026).
        k1_ = VT_TREE_SCALE
        decor_txt += place("TempluVerticalBanian", "62_banyan", (k1_, 0, 0), (0, k1_, 0), (0, 0, k1_),
                           HEL_CX, Y_PIATA + 0.5, -HEL_CY)
        for k_ in range(9):
            a_ = math.radians(17.0 + 40.0 * k_)
            rr_ = 3.55 + 0.35 * ((k_ * 7) % 3 - 1)
            rid_ = "48_lotus" if k_ % 3 != 1 else "49_lily"
            c_, s_ = math.cos(a_ * 3.0), math.sin(a_ * 3.0)
            decor_txt += place(f"TempluVerticalLotus{k_}", rid_, (c_, 0, -s_), (0, 1, 0), (s_, 0, c_),
                               HEL_CX + rr_ * math.sin(a_), Y_PIATA + 0.28, -(HEL_CY + rr_ * math.cos(a_)))
    mach_temple = f"""
[node name="TempluVertical" type="Node3D" parent="Machete"]
script = ExtResource("60_greybox")
boxes = PackedFloat32Array({", ".join(str(v_) for v_ in gb)})
prisms = PackedFloat32Array({", ".join(str(v_) for v_ in gp)})
"""
    if VT_GLB_OK:
        mach_temple += "show_mesh = false\n"
    # Camera in templu: presetul de caverna (camera mai jos, tinta mai sus), ca sa se vada etajul de
    # deasupra si zidul, nu doar podeaua venind spre tine — tiparul `StancaSpirala` din Cappadocia.
    # Fara intuneric: putul e deschis sus. Intinderea e pe fractii (index): cutia nu poate urma o elice.
    cam_txt += f"""
[node name="CameraTempluVertical" type="Area3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(HEL_CX)}, {Y_PIATA}, {r2(-HEL_CY)})
script = ExtResource("17_camzone")
size = Vector3(2.0, 2.0, 2.0)
frac_from = {IDXs(S_HEL_IN - 24.0)}
frac_to = {IDXs(S_HEL_OUT + 10.0)}
height = 6.0
ceiling = 13.5
ceiling_dist = 26.0
"""
    hollow_txt = f"""
[node name="Scobituri" type="Node3D" parent="."]

[node name="TempluVerticalGol" type="Marker3D" parent="Scobituri"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(HEL_CX)}, {Y_PIATA}, {r2(-HEL_CY)})
gizmo_extents = {HOLLOW_R + HOLLOW_WALL}
script = ExtResource("59_hollow")
radius_m = {HOLLOW_R}
wall_m = {HOLLOW_WALL}
"""

    # Galeria Ta Prohm (kit §1.5): bolti de 4 m pe ramura, prabusite (`vault_broken`) unde cade dominoul,
    # cu partea deschisa (+X model) spre peretele de VEST (rotatie de 180: +X model -> -X lume), ca
    # nodurile `Domino*`. Peretii boltilor au corp (`mesh`): sunt peretii galeriei.
    gw0_ = next(w for w in WPTS if w[4] == "G ocol intrare")
    gw1_ = next(w for w in WPTS if w[4] == "G ocol iesire")
    gL_ = math.hypot(gw1_[0] - gw0_[0], gw1_[1] - gw0_[1])

    def br_at(sv):
        t = sv / gL_
        return (gw0_[0] + (gw1_[0] - gw0_[0]) * t, gw0_[1] + (gw1_[1] - gw0_[1]) * t,
                gw0_[3] + (gw1_[3] - gw0_[3]) * t)

    broken_ = [33.0, 55.0, 80.0]
    # Boltile opresc si CAMERA (`Track.CAMERA_BLOCKER_LAYER`, tiparul blocului Liziba din world_prop.gd): cu camera
    # coborata sub cheie (CameraGaleria, mai jos), pe cotitura dinaintea iesirii (frac de ramura 0,73-0,75) ea ramane
    # 3 m in lateral, unde bolta are doar 3,4 m, si intra in corbele (ProbeCameraSolid). `_unclip` o trage in fata lor.
    CAM_BLOCK = "metadata/camera_blocker = true\n"
    # boltile se opresc la 82 (capatul boltii prabusite de la 80): o bolta peste rampa (prima
    # integrare) prindea masinile urcate cu 1,2 m in corbele (ProbeLaneClear, `Bolta11`).
    edges_ = [TREE_GATE_S + 6.5] + [b for bk in broken_ for b in (bk - 2.0, bk + 2.0)][:-1] + [82.0]
    spans_ = []
    for a_, b_ in zip(edges_[0::2], edges_[1::2]):
        if b_ - a_ > 0.5:
            n_ = max(1, math.ceil((b_ - a_) / 4.0))
            for j_ in range(n_):
                spans_.append(a_ + (b_ - a_) * (j_ + 0.5) / n_)
    for j_, sv_ in enumerate(spans_):
        bx_, by_, be_ = br_at(sv_)
        decor_txt += place(f"Bolta{j_}", "27_vault", (-1, 0, 0), (0, 1, 0), (0, 0, -1), bx_, be_, -by_, col="mesh") \
            + CAM_BLOCK
    for j_, sv_ in enumerate(broken_):
        bx_, by_, be_ = br_at(sv_)
        decor_txt += place(f"BoltaPrabusita{j_}", "28_vault_b", (-1, 0, 0), (0, 1, 0), (0, 0, -1),
                           bx_, be_, -by_, col="mesh") + CAM_BLOCK
    # Radacina-rampa: buza la 18 m inaintea capatului ramurii (cocoasa veche era la 22; mutata ca sa
    # nu stea sub bolta prabusita de la 80 m); modelul urca spre -Z, rotit cu 180 de grade.
    rx_, ry_, re_ = br_at(gL_ - 18.0 - 4.43)
    # Cota: banda de nisip a ramurii sta la ~0,13 m SUB cota punctelor ei (sonda tools/sv_angkor_rampa.gd), deci
    # rampa pusa pe cota punctelor avea muchia de jos ca o bordura de 13 cm: ProbeRace val 2, 5 ejectari
    # „perete” la ~40 m/s fix pe muchie. Coborata cu 0,15 m: muchia intra sub nisip.
    decor_txt += place("RadacinaRampa", "29_ramp", (-1, 0, 0), (0, 1, 0), (0, 0, -1), rx_, re_ - 0.15, -ry_, col="mesh")
    # Camera SUB bolta (feedback de pe telefon, 16 nov 2026: „camera ar trebui sa coboare in tunel, sa vedem
    # inauntru”). Bolta `vault_intact` are cheia la 6,6 m si 5,8 m la +-1 m de ax (raze din Blender pe GLB);
    # presetul implicit (6,5 m) punea camera fix in piatra cheii, deci se vedea galeria de deasupra zidurilor.
    # La 3,8 m camera ramane sub bolta si pe linia de +-2 m (4,2 m) cu marja; cerinta de tavan (12 m) tine.
    gc0_ = br_at(TREE_GATE_S + 6.0)
    gc1_ = br_at(84.0)
    cam_txt += f"""
[node name="CameraGaleria" type="Area3D" parent="."]
transform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, {r2((gc0_[0] + gc1_[0]) / 2)}, {r2((gc0_[2] + gc1_[2]) / 2)}, {r2(-(gc0_[1] + gc1_[1]) / 2)})
script = ExtResource("17_camzone")
size = Vector3(12.0, 9.0, {r2(abs(gc1_[1] - gc0_[1]) + 4.0)})
height = 3.8
look_height = 1.0
ceiling = 6.6
ceiling_dist = 12.0
blend_time = 0.35
"""
    # Raza din sanctuar: turnul central e gol, iar lumina „cade” pe piedestalul cu gongul cel mare, in
    # spatele arcadei de pe exteriorul virajului (un con aditiv, `LightShaft`, tiparul cavernei Cappadocia;
    # nodul sta la capatul de SUS si coboara `length`). Sanctuarul nu e carosabil.
    if TEMPLE_GLB_OK:
        cam_txt += f"""
[node name="RazaSanctuar" type="Node3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, {r2(Y_GAL + 18.0)}, 0)
script = ExtResource("56_shaft")
top_radius = 2.0
bottom_radius = 4.4
length = 18.0
strength = 0.22
fade_m = Vector2(1.5, 5.0)
"""
    # ---- VAL 3-4 (kit §1.2, §1.4-§1.7): piesele mari ale locului. Decor (coliziune "none") in afara
    # benzii, cu exceptia templului (corp pe carcasa; e departe de drum, in mijlocul inelului de sant).
    # Junglă in masa (scatter) = pasul 8 al brief-ului; aici doar reperele asezate de mana.
    R90N = ((0, 0, -1), (0, 1, 0), (1, 0, 0))   # model -Z -> lume +X (fata spre est)
    R90P = ((0, 0, 1), (0, 1, 0), (-1, 0, 0))   # model -Z -> lume -X (fata spre vest)
    R180 = ((-1, 0, 0), (0, 1, 0), (0, 0, -1))
    RID = ((1, 0, 0), (0, 1, 0), (0, 0, 1))

    def put(name, rid, R, gx, gy, gz, col="none", anchor=None):
        X = (R[0][0], R[1][0], R[2][0])
        Y = (R[0][1], R[1][1], R[2][1])
        Z = (R[0][2], R[1][2], R[2][2])
        return place(name, rid, X, Y, Z, gx, gy, gz, col, anchor)

    # Angkor Wat: in locul machetelor, aceleasi cote (varful central +36, colturile +30, baza la 0),
    # fata cu scara (+Y Blender = -Z model) spre VEST, spre calea de start.
    # Soclul in trepte e ingropat ~4 m (terenul are +4 in centrul inelului), ca si machetele: varfurile
    # raman la +36 / +30, cotele verificate in brief §2.0. Ancora de sol pe treapta soclului.
    # TEMPLUL NOU (19 nov 2026): `angkor_wat_drive.glb` e modelat in cadrul HARTII (X Blender = est,
    # Y Blender = nord), deci sta in origine cu transformarea identitate. E doar VIZUAL (`none`):
    # peretii, tavanul si fatadele au corp din tubul `TunelTemplu` (hazarduri), ascuns, pe care
    # modelul il imbraca. Pana exista GLB-ul, tubul ramane vizibil si templul lipseste.
    if TEMPLE_GLB_OK:
        decor_txt += put("AngkorWat", "30_temple", RID, 0.0, 0.0, 0.0, col="none", anchor=(-60.0, 4.1, 30.0))

    # Phnom Bakheng: platforma de sus (+31), turnulete-altar si scari pe margini, in afara benzii (7 m).
    # Turnuletele (caramida, 2,5 x 4 m, la 5,25 m de asfalt) au corp `hull` din 1 dec 2026: masina iesita
    # pe platforma nu mai trece prin ele.
    for k_, (bx_, by_) in enumerate(((-148.0, 220.0), (-148.0, 200.0), (-128.0, 220.0), (-128.0, 200.0))):
        decor_txt += put(f"BakhengAltar{k_}", "34_shrine", R90P if bx_ < -138 else R90N, bx_, Y_BAK, -by_,
                         col="hull")
    decor_txt += put("BakhengScara0", "35_stair", R90P, -152.0, Y_BAK - 0.75, -210.0)
    decor_txt += put("BakhengScara1", "35_stair", R90N, -124.0, Y_BAK - 0.9, -210.0)

    # Srah Srang: debarcaderul pe STANGA lui H (spre sud, spre bazin), dincolo de balustrada; treptele
    # coboara spre apa (-Y Blender = +Z model -> +Z lume = sud).
    decor_txt += put("SrahSrangDebarcader", "36_landing", RID, 50.0, 2.0, -(-112.0 - 10.5))

    # Viata: tuk-tuk-uri parcate pe malul interior, langa gopura (remorca si motocicleta sunt BumpProp-uri cu
    # masa proprie: `bump_parts`, vezi WorldProp.BUMP_PART_OPTS), calugari in fundal.
    for k_, (tx_, ty_) in enumerate(((-88.0, 14.0), (-84.0, 15.0), (-80.0, 14.5))):
        decor_txt += put(f"TukTuk{k_}", "37_tuk", R90N, tx_, Y_CALE, -ty_, col="bump_parts")
        # cele doua radacini ale GLB-ului (kit §1.6) stau amandoua in origine: motocicleta se muta in
        # fata remorcii (-Z model = sensul de mers)
        decor_txt += (f'\n[node name="Moto" parent="DecorManual/TukTuk{k_}"]\n'
                      "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, -1.95)\n")
    for k_, (mx_, my_) in enumerate(((-90.0, -16.0), (-89.0, -17.5), (-147.0, 228.0))):
        decor_txt += put(f"Calugar{k_}", "38_monk", R90P, mx_, Y_CALE if k_ < 2 else Y_BAK, -my_)

    # Moloz si restaurare pe langa galeria scurtaturii, IN AFARA peretilor (|x - 126| >= 7).
    for k_, (sv_, dx_, rid_) in enumerate(((40.0, 8.0, "39_rubble"), (58.0, -8.5, "39_rubble"),
                                         (66.0, 8.0, "40_restore"), (47.0, -8.0, "41_numbered"),
                                         (72.0, -8.5, "42_laterite"))):
        bx_, by_, be_ = br_at(sv_)
        decor_txt += put(f"MolozGalerie{k_}", rid_, R90N if dx_ > 0 else R90P, bx_ + dx_, be_, -by_)

    # Ficusi sugrumatori pe langa galerie si jungla Ta Prohm (tetrameles), palmieri de zahar pe malul
    # de vest al santului si pe malul de sud al lui H; lotusi si nuferi pe santul de vest si in Srah Srang.
    for k_, (sv_, dx_) in enumerate(((36.0, -11.0), (62.0, 11.0), (76.0, -11.5))):
        bx_, by_, be_ = br_at(sv_)
        decor_txt += put(f"Ficus{k_}", "43_fig", R90N if dx_ < 0 else R90P, bx_ + dx_, be_ - 0.2, -by_)
    for k_, (px_, py_, rid_) in enumerate(((150.0, 40.0, "44_tetra_a"), (104.0, 55.0, "45_tetra_b"),
                                         (152.0, -10.0, "44_tetra_a"), (100.0, 0.0, "46_dipt"),
                                         (165.0, 15.0, "45_tetra_b"))):
        decor_txt += put(f"JunglaTaProhm{k_}", rid_, RID, px_, 8.0, -py_, col="trunk")
    for k_ in range(6):
        # departe de calea de start (camera de pe grila sta in x -250..-230)
        pyv_ = (-48.0, -36.0, -26.0, 26.0, 36.0, 48.0)[k_]
        decor_txt += put(f"PalmierV{k_}", "47_palm", RID, -212.0 - 6.0 * (k_ % 2), Y_CALE, -pyv_, col="trunk")
        decor_txt += put(f"PalmierH{k_}", "47_palm", RID, -40.0 - 30.0 * k_, Y_CALE, -(-128.0 - 3.0 * (k_ % 2)), col="trunk")
    for k_, (lx_, ly_, rid_) in enumerate(((-160.0, 22.0, "48_lotus"), (-135.0, -26.0, "48_lotus"),
                                         (-180.0, -18.0, "49_lily"), (-120.0, 30.0, "49_lily"),
                                         (40.0, -150.0, "48_lotus"), (65.0, -140.0, "49_lily"))):
        decor_txt += put(f"Lotus{k_}", rid_, RID, lx_, WATER_AW, -ly_)

    # ==== DECORUL PER POI (gauntlet, docs/track_briefs/angkor_poi_gauntlet.md) ===========================
    # Un fisier per POI, `tools/angkor_decor/zona_<x>.py`, plus `jungla.py` (padurea in masa, globala), ca
    # constructorii sa lucreze in paralel fara conflicte pe generator. Formatul e in antetul fiecarui
    # fisier (tiparul Carrara). Cu toate fisierele goale, Track24.tscn iese identic la bit.
    import importlib
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    ZONE_R = "res://assets/models/angkor/"
    zone_ext, zone_sub, zone_nodes = "", "", ""
    zone_glb = {}
    _idx_tab = [(sv_, F_s(sv_)[0]) for sv_ in [k_ * 0.5 for k_ in range(int(total / 0.5))]]

    def s_of_idx(fr):
        fr = fr % 1.0
        return min(_idx_tab, key=lambda t: min(abs(t[1] - fr), 1.0 - abs(t[1] - fr)))[0]

    # Fractiile pe INDEX din fisierele de zona sunt scrise de mana pe traseul VECHI (201 puncte de
    # control; fractia pe index e uniforma pe punct de control: 6 puncte coapte fiecare). Traseul nou
    # are 207, cu primele 13 identice si cu vechiul k >= 33 pe pozitia noului k + 6, deci traducerea e
    # exacta in afara lui B; intre ele (B vechi, unde nu mai e drum) e o intindere liniara, folosita
    # doar de benzile de padure. Un fisier rescris pe traseul nou declara `FRAC_BASE = 2`.
    # A doua mutare (6 dec 2026, templul vertical din F): 207 -> numarul de acum (223), cu primele 112
    # identice si cu vechiul k >= 125 pe noul k + (n - 207). Fisierele pe traseul de 201 trec prin
    # amandoua traducerile, cele cu `FRAC_BASE = 2` (207) doar prin a doua; un fisier rescris pe
    # traseul de acum declara `FRAC_BASE = 3`.
    _n_new = len(pts)

    def _stretch(f, n_old, split_a, split_b, n_to):
        if f >= 1.0:
            return f
        c = f * n_old
        if c <= split_a:
            cn = c
        elif c >= split_b:
            cn = c + (n_to - n_old)
        else:
            cn = split_a + (c - split_a) * (split_b + n_to - n_old - split_a) / (split_b - split_a)
        return cn / n_to

    def remap_mid(f):
        return _stretch(f, MID_CTRL_N, MID_SPLIT_A, MID_SPLIT_B, _n_new)

    def remap_idx(f):
        return remap_mid(_stretch(f, OLD_CTRL_N, OLD_SPLIT_A, OLD_SPLIT_B, MID_CTRL_N))

    def road_frame(fr, lat, along=0.0):
        """(gx, gy_drum, gz, tx, ty, s): punctul la (frac pe INDEX, lateral + dreapta, along m inainte)."""
        sv = s_of_idx(fr) + along
        px, py = pos_at(sv)
        ax, ay = pos_at(sv + 0.5)
        bx, by = pos_at(sv - 0.5)
        tx, ty = ax - bx, ay - by
        n = math.hypot(tx, ty)
        tx, ty = tx / n, ty / n
        # dreapta sensului pe harta: (ty, -tx); Godot = (x, cota, -y)
        hx, hy = px + ty * lat, py - tx * lat
        return hx, elev_at(sv), -hy, tx, ty, sv % total

    def zone_rid(path):
        if not path.startswith("res://"):
            path = ZONE_R + path
        if path not in zone_glb:
            zone_glb[path] = f"z{len(zone_glb)}_{os.path.splitext(os.path.basename(path))[0]}"
        return zone_glb[path]

    def yaw_basis(fx, fz, yaw_deg, k):
        """Baza cu -Z al piesei pe directia (fx, fz) rotita cu yaw (grade, + = spre STANGA), scara k."""
        a = math.radians(yaw_deg)
        rx = fx * math.cos(a) + fz * math.sin(a)
        rz = -fx * math.sin(a) + fz * math.cos(a)
        Z = (-rx * k, 0.0, -rz * k)
        Y = (0.0, k, 0.0)
        X = (-rz * k, 0.0, rx * k)   # Y x Z, la aceeasi scara
        return X, Y, Z

    # Zonele INAINTEA junglei: luminisurile lor (disc cu `claim`, fara specii) scot padurea din piete/temple.
    FLOCK_GLBS = {"lotus_cluster.glb": (("Lotus_Flowers", "LotusFlori"), ("Lotus_Leaves", "LotusFrunze")),
                  "water_lily_pads.glb": (("Lily_Pads", "Nuferi"),)}
    FLOCK_CELL_M = 100.0
    flock_items = {}
    zone_files = [f"zona_{c_}" for c_ in "abcdefgh"] + ["jungla"]
    forest_zones, forest_glbs, forest_settings = [], {}, {}
    smoke_pts, roost_pts = [], []
    print("\n  decorul per POI (tools/angkor_decor/):")
    for zf_ in zone_files:
        if not os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "angkor_decor", zf_ + ".py")):
            continue
        zm_ = importlib.import_module(f"angkor_decor.{zf_}")
        items_ = list(getattr(zm_, "ITEMS", []))
        kit_y_ = dict(getattr(zm_, "KIT_Y", {}))
        base_ = int(getattr(zm_, "FRAC_BASE", 1))
        fmap_ = remap_idx if base_ < 2 else (remap_mid if base_ == 2 else (lambda f: f))
        for d_ in getattr(zm_, "FOREST", []):
            d_ = dict(d_, label=d_.get("label", zf_))
            if "frac_from" in d_:
                d_["frac_from"], d_["frac_to"] = fmap_(d_["frac_from"]), fmap_(d_["frac_to"])
            if "at" in d_:
                d_["at"] = (fmap_(d_["at"][0]), d_["at"][1])
            forest_zones.append(d_)
        forest_glbs.update(getattr(zm_, "FOREST_GLBS", {}))
        forest_settings.update(getattr(zm_, "FOREST_SETTINGS", {}))
        # Teatrul (brief §3): SMOKE = [(frac, lateral, dy[, along])] surse de fum de tamaie, ROOSTS =
        # [(frac, lateral, dy)] cuiburi de pasari (coronament); dy = metri peste cota drumului. Iese
        # in COORDONATE DE LUME, ca emitatorul/stolul sa stea la origine (un singur nod pentru toate).
        for it_ in getattr(zm_, "SMOKE", []):
            along_ = float(it_[3]) if len(it_) > 3 else 0.0
            gx_, gy0_, gz_, _tx, _ty, _sv = road_frame(fmap_(it_[0]), it_[1], along_)
            smoke_pts.append((gx_, gy0_ + float(it_[2]), gz_))
        for it_ in getattr(zm_, "ROOSTS", []):
            gx_, gy0_, gz_, _tx, _ty, _sv = road_frame(fmap_(it_[0]), it_[1])
            roost_pts.append((gx_, gy0_ + float(it_[2]), gz_))
        if not items_:
            continue
        zn_ = "Zona" + zf_.split("_")[-1].upper() if zf_.startswith("zona_") else "Jungla"
        zone_nodes += f'\n[node name="{zn_}" type="Node3D" parent="DecorManual"]\n'
        for it_ in items_:
            nm_, path_, fr_, lat_, yaw_ = it_[:5]
            opt_ = it_[5] if len(it_) > 5 else {}
            k_ = float(opt_.get("scale", 1.0))
            if "world" in opt_:
                # pozitie absoluta in Godot (x, z); yaw absolut (0 = -Z al piesei spre -Z al lumii, nord)
                gx_, gz_ = opt_["world"]
                sv_ = s_near(gx_, -gz_)
                gy0_ = elev_at(sv_)
                fx_, fz_ = 0.0, -1.0
            else:
                gx_, gy0_, gz_, tx_, ty_, sv_ = road_frame(fmap_(fr_), lat_, float(opt_.get("along", 0.0)))
                fx_, fz_ = tx_, -ty_
            gy_ = opt_.get("y", kit_y_.get(nm_, gy0_ + float(opt_.get("dy", -0.3))))
            X_, Y_, Z_ = yaw_basis(fx_, fz_, float(yaw_), k_)
            if "sy" in opt_:   # scara pe verticala (pervaz plat din placi): Y * sy, X/Z neatinse
                Y_ = (Y_[0], Y_[1] * float(opt_["sy"]), Y_[2])
            if (os.path.basename(path_) in FLOCK_GLBS and opt_.get("coliziune") == "none"
                    and not any(x_ in opt_ for x_ in ("child", "anchor", "scufundat"))):
                # Lotusi/nuferi: sute de piese identice, fara corp -> stol MultiMesh pe celule (FlockProp), nu noduri.
                # Aceeasi transformare ca nodul: Basis(UP, yaw) * scala, yaw din coloana X (cos, 0, -sin).
                yawf_ = math.atan2(-X_[2] / k_, X_[0] / k_)
                flock_items.setdefault((os.path.basename(path_), int(math.floor(gx_ / FLOCK_CELL_M)),
                                        int(math.floor(gz_ / FLOCK_CELL_M))), []).append(
                    (r2(gx_), r2(gy_), r2(gz_), round(yawf_, 4), k_))
                continue
            zone_nodes += (f'\n[node name="{nm_}" parent="DecorManual/{zn_}" instance=ExtResource("{zone_rid(path_)}")]\n'
                           f"transform = Transform3D({_rows(X_, Y_, Z_)}, {r2(gx_)}, {r2(gy_)}, {r2(gz_)})\n")
            if "coliziune" in opt_:
                zone_nodes += f'metadata/coliziune = "{opt_["coliziune"]}"\n'
            if "anchor" in opt_:
                a_ = opt_["anchor"]
                zone_nodes += f"metadata/ancora_sol = Vector3({a_[0]}, {a_[1]}, {a_[2]})\n"
            if opt_.get("scufundat", False):
                zone_nodes += "metadata/scufundat = true\n"
            # "child": {"Nod": (x, y, z)} muta un nod-copil al GLB-ului (tuk_tuk: `Moto` la z -1,95, ca TukTuk0..2).
            for cn_, cp_ in opt_.get("child", {}).items():
                zone_nodes += (f'\n[node name="{cn_}" parent="DecorManual/{zn_}/{nm_}"]\n'
                               f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {cp_[0]}, {cp_[1]}, {cp_[2]})\n")
            print(f"    {zn_}/{nm_:22s} frac {F_s(sv_)[0]:.4f} lat {lat_:+6.1f} y {gy_:7.2f} (drum {elev_at(sv_):6.2f})")

    if flock_items:
        zone_ext += '[ext_resource type="Script" path="res://scenes/props/flock.gd" id="flock_script"]\n'
        zone_nodes += '\n[node name="Lotusi" type="Node3D" parent="DecorManual"]\n'
        for (g_, cx_, cz_), its_ in sorted(flock_items.items()):
            rid_ = zone_rid("plants/" + g_)
            for mn_, tag_ in FLOCK_GLBS[g_]:
                zone_nodes += (f'\n[node name="{tag_}_{cx_}_{cz_}" type="MultiMeshInstance3D" parent="DecorManual/Lotusi"]\n'
                               f'script = ExtResource("flock_script")\nmodel = ExtResource("{rid_}")\nmesh_name = "{mn_}"\n'
                               "positions = PackedVector3Array(%s)\n" % ", ".join(f"{a_}, {b_}, {c_}" for a_, b_, c_, _y, _k in its_) +
                               "yaws = PackedFloat32Array(%s)\n" % ", ".join(str(y_) for _a, _b, _c, y_, _k in its_) +
                               "scale3_list = Array[Vector3]([%s])\n" % ", ".join(f"Vector3({k_}, {k_}, {k_})" for *_x, k_ in its_) +
                               "snap_to_ground = false\n")
        print(f"  lotusi in stoluri: {sum(len(v_) for v_ in flock_items.values())} piese, {len(flock_items)} celule")

    if forest_zones:
        zone_ext += ('[ext_resource type="Script" path="res://scenes/props/mesh_forest.gd" id="mf_script"]\n'
                     '[ext_resource type="Script" path="res://scenes/props/mesh_forest_zone.gd" id="mf_zone"]\n')
        for st_, pth_ in forest_glbs.items():
            if not pth_.startswith("res://"):
                pth_ = ZONE_R + pth_
            zone_ext += f'[ext_resource type="PackedScene" path="{pth_}" id="mf_{st_}"]\n'
        for k_, d_ in enumerate(forest_zones):
            sp_txt = ", ".join('"%s"' % x_ for x_ in d_.get("species", ()))
            zw_txt = ", ".join(str(float(w_)) for w_ in d_.get("weights", ()))
            zone_sub += f"""
[sub_resource type="Resource" id="MFZ_{k_}"]
script = ExtResource("mf_zone")
label = "{d_['label']}"
kind = {1 if d_.get('kind') == 'disc' else 0}
species = PackedStringArray({sp_txt})
weights = PackedFloat32Array({zw_txt})
spacing = {float(d_.get('spacing', 8.0))}
edge_clear_m = {float(d_.get('edge_clear_m', 9.0))}
shadow_m = {float(d_.get('shadow_m', 25.0))}
view_m = {float(d_.get('view_m', 330.0))}
max_below_road_m = {float(d_.get('max_below_road_m', 200.0))}
claim = {"true" if d_.get('claim') else "false"}
scale_min = {float(d_.get('scale_min', 0.85))}
scale_max = {float(d_.get('scale_max', 1.2))}
seed_value = {int(d_.get('seed', k_ + 1))}
"""
            if d_.get("kind") == "disc":
                if "at" in d_:   # (frac pe INDEX, lateral + dreapta)
                    cx_, _cy, cz_, _a, _b, _s = road_frame(d_["at"][0], d_["at"][1])
                else:
                    cx_, cz_ = d_["center"]
                zone_sub += f"center = Vector3({cx_:.2f}, 0, {cz_:.2f})\nradius = {float(d_['radius'])}\n"
            else:
                zone_sub += (f"frac_from = {d_['frac_from']:.4f}\nfrac_to = {d_['frac_to']:.4f}\n"
                             f"side = {int(d_.get('side', 0))}\n"
                             f"lat_min = {float(d_['lat_min'])}\nlat_max = {float(d_['lat_max'])}\n")
        scenes_txt = ", ".join(f'ExtResource("mf_{x_}")' for x_ in forest_glbs)
        zones_txt = ", ".join(f'SubResource("MFZ_{k_}")' for k_ in range(len(forest_zones)))
        settings_txt = "".join(f"{k_} = {v_}\n" for k_, v_ in forest_settings.items())
        zone_nodes += f"""
[node name="PadureMasa" type="Node3D" parent="."]
script = ExtResource("mf_script")
scenes = Array[PackedScene]([{scenes_txt}])
zones = Array[ExtResource("mf_zone")]([{zones_txt}])
{settings_txt}"""
        print(f"  padurea in masa: {len(forest_zones)} zone, specii {list(forest_glbs)}")
    if smoke_pts:
        zone_ext += '[ext_resource type="Script" path="res://scenes/props/incense_smoke.gd" id="smoke_script"]\n'
        pts_ = ", ".join(f"{x_:.2f}, {y_:.2f}, {z_:.2f}" for x_, y_, z_ in smoke_pts)
        zone_nodes += (f'\n[node name="FumTamaie" type="CPUParticles3D" parent="."]\n'
                       f'script = ExtResource("smoke_script")\nsources = PackedVector3Array({pts_})\n')
        print(f"  fum de tamaie: {len(smoke_pts)} surse")
    if roost_pts:
        zone_ext += ('[ext_resource type="Script" path="res://scenes/props/thunder_birds.gd" id="birds_script"]\n'
                     '[ext_resource type="PackedScene" path="res://assets/models/okinawa/animals/egret.glb" id="birds_crow"]\n')
        pts_ = ", ".join(f"{x_:.2f}, {y_:.2f}, {z_:.2f}" for x_, y_, z_ in roost_pts)
        zone_nodes += (f'\n[node name="PasariTunet" type="MultiMeshInstance3D" parent="."]\n'
                       f'script = ExtResource("birds_script")\nmodel = ExtResource("birds_crow")\nmesh_name = "Pose_Fly"\n'
                       f'flash_path = NodePath("../Hazarduri/Fulger")\n'
                       f'roosts = PackedVector3Array({pts_})\n')
        print(f"  pasari la tunet: {len(roost_pts)} cuiburi")
    zone_ext += "".join(f'[ext_resource type="PackedScene" path="{p_}" id="{r_}"]\n' for p_, r_ in zone_glb.items())
    # ==== sfarsit DECORUL PER POI ========================================================================
    # De la 60 m inaintea primului turn (era 45), scris cu 4 zecimale. Regula din brief §7 pasul 1 („culoarul
    # incepe la >= 60 m inainte”: AI-ul il citeste la indexul CURENT) nu fusese aplicata pana la capat, iar
    # rotunjirea la 0,001 (2,5 m) mai lua 3 m pe traseul nou: 44,8 m. Pe traseul prin templu plutonul ajunge la
    # Bayon altfel grupat si ProbeRace a numarat 9 ejectari pe turnuri in 64 de curse (traseul vechi: 0 in 32),
    # cu masina intrand drept in primul turn la 31-44 m/s.
    bias = [(round(F_s(tag_s["E terasa V"] + BAYON_TOWERS[0][0] - 60.0)[0], 4),
             round(F_s(tag_s["E terasa V"] + BAYON_TOWERS[-1][0] + 8.0)[0], 4), BAYON_BIAS)]

    # ---- PASUL 6: musonul + fulgerul. RainCycle e metronomul (singura cale de ud: `track.rain_wet`);
    # LightningFlash se aboneaza la el (grupul `rain_cycle`) si ruleaza DUPA el.
    hz_txt += f"""
[node name="Muson" type="Node" parent="Hazarduri"]
script = ExtResource("7_rain")
period = {RAIN_PERIOD}
telegraph = 5.0
rain_hold = 25.0
dry_out = 5.0
start_clock = {RAIN_PERIOD - RAIN_FIRST_AT}
fog_end_rain = 180.0
fog_whiten_rain = 0.25
sun_energy_rain = 0.75
sky_top_rain = Color(0.17, 0.15, 0.22, 1)
sky_horizon_rain = Color(0.36, 0.32, 0.4, 1)

[node name="Fulger" type="Node" parent="Hazarduri"]
script = ExtResource("8_flash")
thunder_stream = ExtResource("50_thunder")
thunder_close_stream = ExtResource("51_crack")
thunder_db = -7.0

[node name="Ambianta" type="Node" parent="Hazarduri"]
script = ExtResource("52_ambience")
bed_stream = ExtResource("53_jungle")
rain_stream = ExtResource("54_rainleaves")
"""
    # ---- PASUL 6: perdeaua de liane. Baza scrisa pe RANDURI (memoria `tscn-transform-e-pe-randuri`):
    # -Z local = sensul de mers. Orientarea se verifica in sonda (tools/probe_angkor_pas6.gd).
    cs_ = tag_s["G ocol intrare"] + CURTAIN_AFTER_FORK
    ca_, cb_ = pos_at(cs_ - 1.0), pos_at(cs_ + 1.0)
    fx_, fz_ = cb_[0] - ca_[0], -(cb_[1] - ca_[1])
    fl_ = math.hypot(fx_, fz_)
    fx_, fz_ = fx_ / fl_, fz_ / fl_
    bzx_, bzz_ = -fx_, -fz_                 # basis.z = -inainte
    bxx_, bxz_ = bzz_, -bzx_                # basis.x = up x basis.z
    cx_, cy_ = pos_at(cs_)
    ce_ = elev_at(cs_)
    hz_txt += f"""
[node name="PerdeaLiane" type="Node3D" parent="Hazarduri"]
transform = Transform3D({r3(bxx_)}, 0, {r3(bzx_)}, 0, 1, 0, {r3(bxz_)}, 0, {r3(bzz_)}, {r2(cx_)}, {r2(ce_)}, {r2(-cy_)})
script = ExtResource("9_vine")
"""
    print(f"  perdea: s {cs_:.1f}, idx {IDX('G ocol intrare', CURTAIN_AFTER_FORK)}, cota {ce_:.2f}")
    print(f"\n  elefant: frac idx {IDX('D poarta', ELEPHANT_AFTER_GATE)} "
          f"(fereastra sondei {IDX('D poarta', -10.0)},{IDX('D poarta', 45.0)})")
    print(f"  creasta: fereastra sondei {IDX(CREST_TAG, -30.0)},{IDX(CREST_TAG, 60.0)}")

    # ---- MACHETE (pasul 4): forme de CSG FARA coliziune, la cotele din brief §2.0, ca sa se poata
    # verifica incadrarea cu --gamecam inainte sa existe vreun asset. TEMPORARE: se scot cand intra
    # hero-asset-urile (pasul 7). Un singur material.
    def box(name, cx, cy, cz, sx, sy, sz):
        return f"""
[node name="{name}" type="CSGBox3D" parent="Machete"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(cx)}, {r2(cy)}, {r2(cz)})
size = Vector3({sx}, {sy}, {sz})
material = SubResource("Mat_macheta")
"""

    def tower(name, cx, cz, base, h, r):
        return f"""
[node name="{name}" type="CSGCylinder3D" parent="Machete"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {r2(cx)}, {r2(base + h / 2)}, {r2(cz)})
radius = {r}
height = {h}
sides = 8
cone = true
material = SubResource("Mat_macheta")
"""
    # Angkor Wat: soclul in trepte pana la +6, turnul central cu varful la +36, cele de colt la +30.
    # Angkor Wat: machetele au iesit la val 3 (angkor_wat_temple.glb, aceleasi cote, DecorManual).
    mach = mach_temple
    # Poarta de Sud: macheta a iesit la val 1 (south_gate_face_tower.glb, DecorManual).
    # (Terasa Elefantilor: macheta fetei de vest a iesit la val 2, modulele ei la 6 dec 2026.)

    # zonele pentru sonde (fractii pe INDEX)
    zz = [("A", IDX("A start"), IDXp(-102.0, 0.0)),
          ("B", IDXp(-102.0, 0.0), IDX("B cale N sfarsit")),
          ("C", IDX("B cale N sfarsit"), IDX("D cale inceput")),
          ("D", IDX("D cale inceput"), IDX("E rampa V jos")),
          ("E", IDX("E rampa V jos"), IDX("F templu intrare", -34.0)),
          ("F", IDX("F templu intrare", -34.0), IDX("F rampa jos", 30.0)),
          ("G", IDX("F rampa jos", 30.0), IDX("H colt SE")),
          ("H", IDX("H colt SE"), 1.0)]
    zones_meta = "metadata/zones = {" + ", ".join(
        f'"{n_}": Vector2({a_}, {b_})' for n_, a_, b_ in zz if a_ <= b_) + "}\n" + 'metadata/zone_default = "A"\n'
    # Creasta Regelui Lepros: fereastra caderii de 37% si a primului pas al pantei de aterizare (18%,
    # copt ~23%), EXCEPTIE NUMITA pentru tools/probe_layout.gd (fractii pe INDEX, de la 2 m inaintea
    # muchiei la 2 m dupa al doilea pas).
    zones_meta += (f"metadata/jump_crests = [Vector2({IDX(CREST_TAG, -2.0)}, "
                   f"{IDX(CREST_TAG, 2 * CTRL_STEP + 2.0)})]\n")

    temple_ext = (f'[ext_resource type="PackedScene" path="res://assets/models/angkor/{TEMPLE_GLB}" id="30_temple"]\n'
                  if TEMPLE_GLB_OK else "")
    temple_ext += (f'[ext_resource type="PackedScene" path="res://assets/models/angkor/{VT_GLB}" id="61_vtemple"]\n'
                   if VT_GLB_OK else "")
    temple_ext += ('[ext_resource type="PackedScene" path="res://assets/models/okinawa/plants/banyan_tree.glb" '
                   'id="62_banyan"]\n' if VT_GLB_OK else "")
    temple_ext += ('[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/fire_kala_head.glb" id="63_kala"]\n'
                   '[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/fire_singha.glb" id="64_singha"]\n'
                   if FIRE_STATUES_OK else "")
    tscn = f"""[gd_scene format=3]

[ext_resource type="Script" path="res://scenes/tracks/track_from_path.gd" id="1_track"]
[ext_resource type="Script" path="res://scenes/tracks/terrain_peak.gd" id="2_peak"]
[ext_resource type="Script" path="res://scenes/tracks/track_branch.gd" id="3_branch"]
[ext_resource type="Script" path="res://scenes/hazards/rim_boulder_hazard.gd" id="4_rim"]
[ext_resource type="Script" path="res://scenes/tracks/hazard_marker.gd" id="5_hzm"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/animals/asian_elephant.glb" id="6_eleph"]
[ext_resource type="Script" path="res://scenes/hazards/rain_cycle.gd" id="7_rain"]
[ext_resource type="Script" path="res://scenes/hazards/lightning_flash.gd" id="8_flash"]
[ext_resource type="Script" path="res://scenes/hazards/vine_curtain.gd" id="9_vine"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/structures/bayon_face_tower_a.glb" id="10_bayon"]
[ext_resource type="Script" path="res://scenes/props/world_prop.gd" id="11_prop"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/structures/bayon_face_tower_b.glb" id="12_bayon_b"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/structures/bayon_face_tower_c.glb" id="13_bayon_c"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/structures/south_gate_face_tower.glb" id="14_gate_s"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/structures/aw_west_gopura.glb" id="15_gopura"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/structures/ta_prohm_tree_gate.glb" id="16_treegate"]
[ext_resource type="Script" path="res://scenes/hazards/camera_zone.gd" id="17_camzone"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/naga_balustrade.glb" id="18_naga"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/naga_head.glb" id="19_nagahead"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/deva_giant.glb" id="20_deva"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/asura_giant.glb" id="21_asura"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/props/fallen_block.glb" id="22_block"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/elephant_terrace_module.glb" id="23_terrace"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/elephant_terrace_end.glb" id="24_terrace_end"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/elephant_trunk_pillar.glb" id="25_pillar"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/props/leper_king_statue.glb" id="26_leper"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/vault_intact.glb" id="27_vault"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/vault_broken.glb" id="28_vault_b"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/giant_root_ramp.glb" id="29_ramp"]
{temple_ext}[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/gallery_column.glb" id="31_gcol"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/gallery_roof.glb" id="32_groof"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/gallery_relief_wall.glb" id="33_gwall"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/bakheng_shrine_tower.glb" id="34_shrine"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/kit/bakheng_side_stair.glb" id="35_stair"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/structures/srah_srang_landing.glb" id="36_landing"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/vehicles/tuk_tuk.glb" id="37_tuk"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/animals/monk_standing.glb" id="38_monk"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/props/rubble_pile.glb" id="39_rubble"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/props/restoration_prop.glb" id="40_restore"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/props/numbered_block.glb" id="41_numbered"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/props/laterite_block.glb" id="42_laterite"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/plants/strangler_fig.glb" id="43_fig"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/plants/tetrameles_a.glb" id="44_tetra_a"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/plants/tetrameles_b.glb" id="45_tetra_b"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/plants/dipterocarp.glb" id="46_dipt"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/plants/sugar_palm.glb" id="47_palm"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/plants/lotus_cluster.glb" id="48_lotus"]
[ext_resource type="PackedScene" path="res://assets/models/angkor/plants/water_lily_pads.glb" id="49_lily"]
[ext_resource type="AudioStream" path="res://assets/audio/thunder_roll.wav" id="50_thunder"]
[ext_resource type="AudioStream" path="res://assets/audio/thunder_crack.wav" id="51_crack"]
[ext_resource type="Script" path="res://scenes/hazards/ambience_bed.gd" id="52_ambience"]
[ext_resource type="AudioStream" path="res://assets/audio/jungle_bed.wav" id="53_jungle"]
[ext_resource type="AudioStream" path="res://assets/audio/rain_leaves.wav" id="54_rainleaves"]
[ext_resource type="Script" path="res://scenes/hazards/tunnel_signal_hazard.gd" id="55_signal"]
[ext_resource type="Script" path="res://scenes/props/light_shaft.gd" id="56_shaft"]
[ext_resource type="Script" path="res://scenes/hazards/gong_hazard.gd" id="57_gong"]
[ext_resource type="Script" path="res://scenes/hazards/fire_statue_hazard.gd" id="58_fire"]
[ext_resource type="Script" path="res://scenes/tracks/terrain_hollow.gd" id="59_hollow"]
[ext_resource type="Script" path="res://scenes/props/greybox_blocks.gd" id="60_greybox"]
{zone_ext}
[sub_resource type="StandardMaterial3D" id="Mat_macheta"]
albedo_color = Color(0.72, 0.64, 0.52, 1)

[sub_resource type="BoxShape3D" id="Box_bayon"]
size = Vector3({BAYON_TOWER_SIZE[0]}, {BAYON_TOWER_SIZE[1]}, {BAYON_TOWER_SIZE[2]})

[sub_resource type="Curve3D" id="Curve3D_angkor"]
closed = true
_data = {{
"points": {pva(main_pts)},
"tilts": PackedFloat32Array({", ".join("0" for _ in main_pts)})
}}
point_count = {len(main_pts)}

[sub_resource type="Curve3D" id="Curve3D_galeria"]
_data = {{
"points": {pva(br_godot)},
"tilts": PackedFloat32Array({", ".join("0" for _ in br_godot)})
}}
point_count = {len(br_godot)}
{zone_sub}
[node name="Track24" type="Node3D"]
script = ExtResource("1_track")
custom_name = "Angkor"
custom_theme = "angkor"
custom_world_seed_name = "angkor"
custom_half_width = {HALF_WIDTH}
custom_road_surface = "asphalt"
custom_gate_model = "none"
custom_sea_level_offset = {sea_offset}
custom_dirt_ranges = Array[Vector2]([{", ".join(V2(a, b) for a, b in dirt)}])
custom_ravines = Array[Vector4]([{", ".join(V4(*r_) for r_ in ravines)}])
custom_ravine_floors = Array[Vector2]([{", ".join(V2(a, b) for a, b in floors)}])
custom_ravine_widths = Array[Vector2]([{", ".join(V2(a, b) for a, b in widths)}])
custom_ravine_water = Array[Vector3]([{", ".join(V3(*w_) for w_ in water)}])
custom_water_styles = Array[Dictionary]([{JADE_STYLE}])
custom_width_segments = Array[Vector3]([{", ".join(V3(*w_) for w_ in width_segments)}])
custom_width_pinches = Array[Vector3]([{", ".join(V3(*w_) for w_ in pinches)}])
width_flow_windows = Array[Vector2]([{", ".join(V2(a, b) for a, b in flow_windows)}])
custom_parapets = Array[Vector4]([{", ".join(V4(*p_) for p_ in parapets)}])
custom_overpass_ranges = Array[Vector2]([{", ".join(V2(a, b) for a, b in overpass)}])
custom_lane_bias = Array[Vector3]([{", ".join(V3(*b_) for b_ in bias)}])
custom_bench_patches = Array[Dictionary]([{", ".join(
    "{ \"lvl\": PackedVector2Array(-1000.0, %s, 1000.0, %s), \"soft\": Vector4(%s, %s, %s, %s), "
    "\"x0\": %s, \"x1\": %s, \"z0\": %s, \"z1\": %s, \"paving\": Color(0.80, 0.67, 0.50, 1), \"paving_fade\": 5.0 }" % (lv_, lv_, sw_, se_, sn_, ss_, r2(x0_), r2(x1_), r2(-y1_), r2(-y0_))
    for (x0_, x1_, y0_, y1_, lv_, sw_, se_, sn_, ss_) in bench)}])
terrain_pad_m = 120.0
{zones_meta}
[node name="Path" type="Path3D" parent="."]
curve = SubResource("Curve3D_angkor")

[node name="Peaks" type="Node3D" parent="."]
{peaks_txt}{branch_txt}{hollow_txt}
[node name="Hazarduri" type="Node3D" parent="."]
{hz_txt}
[node name="Obstacole" type="Node3D" parent="."]
{towers_txt}
[node name="DecorManual" type="Node3D" parent="."]
script = ExtResource("11_prop")
{decor_txt}{zone_nodes}{cam_txt}
[node name="Machete" type="Node3D" parent="."]
{mach}"""
    with open(OUT_PATH, "w", encoding="utf-8", newline="\n") as f:
        f.write(tscn)
    print(f"\nscris: {OUT_PATH}")
    print(f"  praf (idx): {dirt}")
    print(f"  rape (len): {ravines}")
    print(f"  latimi (idx): {width_segments}")
    print(f"  zone: {zz}")
    print(f"  balustrade (len): {parapets}")
    print(f"  lane_bias (idx): {bias}")
