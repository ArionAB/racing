r"""Soferi v2: figurina de vinil ROTUNJITA — corpul comun, fata, palarii,
contractul si previzualizarea. Biblioteca pentru constructorii de soferi.

Brieful: docs/asset_briefs/soferi_v2_constructor.md (contractul, culorile,
bucla de lucru). Corpul e ACELASI la toti soferii (schelet, cap, membre); un
personaj alege culori, talia, ce poarta pe cap / umeri / brate.
Doua exemple lucrate, de citit inainte de a scrie unul nou:
  build_driver_luchador.py  fara palarie; talie sus + curea; masca din reliefuri
  build_driver_cowboy.py    palarie lata (calota + bor in gabarit); trunchi
                            acoperit (vesta) cu deschidere in V; un `waive`

=============================================================================
1. CUM RULEZI (din D:/GameDev/wt-soferi-tari)
=============================================================================
  D:/Blender/blender.exe --background --factory-startup \
      --python tools/blender/run_build.py -- build_driver_<id>.py
  python tools/blender/compare_driver_concept.py <id> <fisierul foii>
Apoi deschide snapshots/soferi_v2/<id>_vs_concept.png si <id>_gamecam.png.
Gate-urile finale (brief): linia CONTRACT de mai jos, plus
  python tools/blender/verify_glb.py assets/models/vehicles/<f>.glb 6000 --origin=assembly
  D:/Blender/blender.exe --background --factory-startup --python \
      tools/blender/run_build.py -- probe_driver_fit.py -- --fit assets/models/vehicles/<f>.glb
(verify_glb avertizeaza mereu pentru sloturile 14-16 "ilegale in decor" si
pentru ansamblul care nu atinge solul: la sofer sunt normale.)
Randarea ia singura lacatul D:/GameDev/.render_lock si il elibereaza mereu.

=============================================================================
2. SCHELETUL SCRIPTULUI DE PERSONAJ
=============================================================================
    import os
    HERE = os.path.dirname(os.path.abspath(__file__))
    exec(open(os.path.join(HERE, "toy_driver_v2_parts.py")).read())
    def hat(b): ...                      # geometrie in plus pentru Head
    SPEC = dict(id="xyz", skin=SAND_LIGHT, ..., extra=dict(Head=hat))
    build_driver_v2(SPEC, "vehicles/driver_v2_xyz.glb")
`exec` pune TOT ce e aici in globalele scriptului (plus dio_lib: Builder,
sloturile CAR_RED, FOAM_WHITE ...). NU numi variabile ca functiile de aici
(`face`, `brim`, `ball`, `collar`, `beard` ...): le-ai ascunde, iar build-ul
ar chema variabila ta. Fisierele se scriu in UTF-8.

=============================================================================
3. CHEILE SPEC (toate optionale in afara de `id`)
=============================================================================
  id       str: numele randarilor snapshots/soferi_v2/<id>_*.png
  skin     slot: pielea (maini, gat, brate/picioare goale). Implicit SAND_LIGHT
  hips     kwargs body_hips: slot (pantalonii), belt (a doua curea, joasa)
  torso    kwargs body_torso:
             slot      bustul (piele) sau haina
             waist     WAIST_Z (implicit): talie SUS, pentru bust gol sau
                       costum cu curea; pantalonii (culoarea `hips.slot`) urca
                       pe trunchi pana la 0.32 in ansamblu.
                       "covered": camasa/geaca/vesta/armura acopera TOT
                       trunchiul; pantalonii incep pe Hips.
             belt, belt_h   curea bombata sub talie (doar cu talia sus)
             rules     [Band/Panel/VPanel/Checks/Stripes] pe trunchi (sectiunea 5)
             collar    slot pentru inelul de la gat; collar_kw regleaza collar()
  head     kwargs body_head: slot (capul: piele, masca, casca), neck_slot
  face     kwargs face() (sectiunea 6); None = fara fata
  arm      kwargs body_arm (fara side/skin): sleeve (slot), sleeve_len
           ("bare" | "short" | "elbow" | "long" | metri pe tub), fist (slot de
           manusa; None = piele), cuff (slot de brataara/manseta), cuff_w, bands
  leg      kwargs body_leg (fara side/skin): trousers (slot), length ("long" |
           "shorts" | "capri" | metri), shoe (slot), boot_top (z LOCAL pe
           gamba: -0.13 = carâmb inalt, -0.22 = gheata), boot_cuff (slot),
           sock (slot) + sock_top, bands. Cu "shorts"/"capri" pantalonul
           ramane la raza piciorului si piciorul gol de sub tiv e cu 8 mm mai
           subtire (treapta tivului), ca marginea sa ramana in |x| 0.255;
           genunchi gol + sosete lungi: length="shorts", sock=..., sock_top=-0.06
  extra    {"Head": f(b), "Torso": f(b), "Hips": f(b), "Arm": f(b, side),
            "Leg": f(b, side)}: geometrie ADAUGATA in piesa (sectiunea 4)
  build    {"Head": f(b), ...}: INLOCUIESTE corpul piesei (rar)
  waive    {"Piesa.cheie": "motiv"} sau {"Piesa": "motiv"}: o abatere de
           gabarit nu pica CONTRACT, dar se tipareste cu motivul. Chei:
           Torso.w/.y/.z, Hips.w/.y/.z, Arm_L.r/.fist, Leg_R.r/.x/.shoe/.low/.toe.
           Gabaritul capului, spatarul si bugetul NU se pot ierta.
           Fiecare waive se spune in raport.
  preview  dict(front_side=+1 | -1): vederea 3/4 din fata dinspre dreapta
           (+1) sau stanga (-1) soferului; ia-o pe cea din foaie
  hat_budget  True -> buget 7000 in loc de 6000 (palarii mari; spune in raport)
  smooth   pragul de netezire in grade (implicit 62; NU None = fatete)

=============================================================================
4. SPATII SI CONVENTII (sursa celor mai multe greseli)
=============================================================================
Metri, Blender Z sus, soferul priveste spre +Y, stanga lui = -X, originea
ansamblului pe sezut. Fiecare piesa se construieste in SPATIUL EI LOCAL, cu
originea in articulatie (JOINTS); ansamblu = local + pozitia articulatiei:
  Hips  (0, 0, 0)        z 0..0.22
  Torso (0, 0, 0.20)     z local 0..0.44 (gulerul la ~0.39)
  Head  (0, 0, 0.64)     centrul capului HEAD_CENTER = (0, 0, 0.26), raze
                         HEAD_RADII = (0.272, 0.255, 0.27); crestetul la 0.53
                         local = 1.17; z 1.25 in ansamblu = 0.61 local
  Arm_L/R (∓0.30, 0.02, 0.56)   pumnul la FIST_CENTER = (±0.01, 0.48, 0)
  Leg_L/R (∓0.13, 0.10, 0.07)   gamba coboara la z -0.29 local, gheata sub ea
`extra["Arm"]` / `extra["Leg"]` primesc side = -1 (L) sau +1 (R): inmulteste x
cu side, ca piesele sa se oglindeasca.
Pe CAP (head_point / head_decal / face / mustache ...): az in grade, 0 = fata
(+Y), +az = spre +X = dreapta SOFERULUI (stanga ta cand il privesti din fata);
el in grade, 0 = ecuatorul capului, +90 = crestetul. `lift` = cat iese forma
peste suprafata (>= 0.01 m); formele puse una peste alta se stivuiesc prin
lift CRESCATOR (vezi masca luchadorului).

=============================================================================
5. CULORI PE BUCATI: REGULI (taieturi reale in plasa, apoi slot per fata)
=============================================================================
O regula lucreaza in coordonatele primitivei pe care e pusa:
  theta (grade, (-180, 180]): unghiul pe inel; pe trunchi/solduri 0 = fata,
        +90 = dreapta soferului (+X), 180 = spate
  v:    pe soft_loft = z local; pe soft_tube (brate, picioare) = metri de-a
        lungul tubului de la primul punct (ARM_S_WRIST, LEG_S_KNEE, LEG_S_ANKLE,
        leg_s_at_z(z) dau repere); pe ball = z fata de centru; pe head_shell
        theta = az si v = el
  Band(v0, v1, slot, bulge=0)        banda pe toata circumferinta; bulge o
                                     umfla cu o treapta (guler, curea, tiv);
                                     v1 mare (9) = pana la capat
  Panel(th0, th1, v0, v1, slot)      sector drept (th0 > th1 trece prin spate)
  VPanel(half_top, half_bot, v0, v1, slot)  deschidere in fata in V, cu
                                     margine oblica exacta (vesta); UNA per piesa
  Checks(a, b, cols, v0, v1, rows, phase=0) carouri mari
  Stripes(a, b, v0, v1, rows)        dungi late orizontale
Regulile se aplica in ordine, ultima castiga; pe trunchi pantalonii si cureaua
vin primele, deci o regula a ta le poate acoperi. Exemplu de geaca in carouri:
  torso=dict(slot=CAR_RED, waist="covered",
             rules=[Checks(CAR_RED, VOLCANIC_BLACK, 8, 0.0, 0.44, 4)])
  arm=dict(sleeve=CAR_RED, bands=[Checks(CAR_RED, VOLCANIC_BLACK, 4, 0, 9, 3)])

=============================================================================
6. FUNCTIILE (una pe rand; detaliile in docstring-ul fiecareia)
=============================================================================
Primitive rotunde (orice primitiva primeste explicit numarul de segmente):
  soft_loft(b, stations, slot, segments, n, axis, rules, cap_start, cap_end,
            warp, matrix)   corp din inele superelipsa la cote v (calota,
            pantof); stations = [(v, semiaxa_a, semiaxa_b[, ca, cb])]; un capat
            cu semiaxa 0 = pol; cap_end negativ = adancitura
  soft_tube(b, path, radii, slot, segments, rules, dome_start, dome_end,
            flatten, normals)   tub de raza variabila, capete bombate;
            `normals` il culca pe o suprafata (creasta pe cap)
  ball(b, center, radii, slot, segments, rings)   elipsoid
  capsule(b, p1, p2, r1, r2, slot, segments)       membru intre doua puncte
  lathe(b, [(raza, z), ...], slot, segments)       revolutie in jurul lui Z
  collar(b, slot, z, radius, tube, ...)            inel la gat (spatiul Torso)
  brim(b, z, half_x, front, back, slot, ...)       bor de palarie (spatiul
            Head): curl_side / curl_exp ridica lateralele, taper_back ingusteaza
            spatele, edge_thick da ruloul buzei (care adauga edge_thick/2 la
            fiecare raza: socoteste-l in gabarit)
  b.prism / b.box / b.torus ... (dio_lib.Builder)  si ele merg in `extra`
Capul (spatiul Head):
  head_dir(az, el) / head_point(az, el, lift) / head_surface(dir, lift)
            directie / (punct, normala) pe elipsoidul capului
  ellipse_outline(az, el, half_az, half_el, rot, n)  contur in (az, el)
  head_decal(b, contur, slot, lift)      forma plata in relief, conformata pe cap
  head_strip(b, linie, latime, slot, lift)  banda subtire (spranceana, dunga)
  head_shell(b, az0, az1, el0, el1, slot, thickness)  coaja: par, barba, casca;
            az1 - az0 >= 360 = inel inchis
  face(b, brows=, mouth=, eye_az=, eye_el=, eye_size=, ..., lift=)  ochi,
            sprancene (BROW_MOODS: neutral; angry; raised = se citeste
            PRIETENOS; soft = se citeste INGRIJORAT; level = drepte, fara
            expresie), gura (MOUTH_SHAPES: smile, grin, frown, flat).
            brows=("level", "raised") = alta dispozitie pe fiecare ochi
            (stanga, dreapta ale SOFERULUI): o spranceana ridicata
  mustache(b, slot, style="handlebar" | "walrus" | "pencil", el, half, thick)
  beard(b, slot, el_top, el_bottom, az_half, thickness)
Corpul (le cheama build_driver_v2 din SPEC; direct doar in `build`):
  body_hips, body_torso, body_head, body_arm(b, side, skin, ...),
  body_leg(b, side, skin, trousers, ...)
Ansamblul:
  build_driver_v2(SPEC, "vehicles/driver_v2_<id>.glb")
  contract_check(objs, spec)   (rulat automat)
  preview_driver_v2(objs, id)  (rulat automat)

=============================================================================
7. CE TIPARESTE UN BUILD
=============================================================================
  <Piesa> <n> tris  AO a..b  muchii vii k/m   per piesa. Muchiile vii sunt
          marginile benzilor bombate, ale reliefurilor si capacele ascunse;
          daca numarul sare fara motiv, ai o fata strambata.
  TOTAL <n> tris (buget 6000 | 7000)
  GLB: <cale> (<octeti>)
  CONTRACT: OK [  (iertat: ...)]   sau lista abaterilor. Verifica: cele 7
          noduri si pozitiile lor; gabaritul trunchiului, soldurilor,
          bratelor, picioarelor (|x| <= 0.255, varful ghetei, cel mai jos
          punct); spatarul (nimic sub z 0.62 in spate de y -0.19); gabaritul
          capului pe sectoare (cea mai mare depasire, cu directie si
          inaltime); bugetul
  HEAD gabarit ...       cat iese piesa Head fata de centrul capului
  HEAD peste z 1.25 ...  razele calotei / crestei fata de limitele de sus
  GAMECAM: ... px        cat de inalt e soferul in camera de cursa
  PREVIEW: <dosar>/<id>_*.png
"""

import math
import os
import time

import bmesh
from mathutils import Matrix, Vector

# =============================================================================
# Contractul cu jocul (driver.gd / toy_ragdoll.gd)
# =============================================================================
# driver.gd citeste pozitiile de repaus DIN GLB (`_rest`), deci scheletul e al
# figurinei v2 (runda 3, pe proportiile foilor), acelasi la toti soferii.
# Fix fata de masini: originea pe sezut, pumnii la volan (±0.31, 0.50, 0.56),
# cel mai jos punct >= -0.42, nimic in spate de y -0.19 sub umeri, picioarele
# in |x| <= 0.255, gabaritul capului (HEAD_ENV_*).
PART_NAMES = ("Hips", "Torso", "Head", "Arm_L", "Arm_R", "Leg_L", "Leg_R")
JOINTS = {
    "Hips": (0.0, 0.0, 0.0),
    "Torso": (0.0, 0.0, 0.20),
    "Head": (0.0, 0.0, 0.64),
    "Arm_L": (-0.30, 0.02, 0.56),
    "Arm_R": (0.30, 0.02, 0.56),
    "Leg_L": (-0.13, 0.10, 0.07),
    "Leg_R": (0.13, 0.10, 0.07),
}
TRI_BUDGET = 6000      # membre 12 laturi, cap 24x14, trunchi 24
TRI_BUDGET_HAT = 7000  # personaje cu palarie mare (spec["hat_budget"]=True)

# Gabaritul corpului (brieful, „Gabaritul corpului", runda 3: figurina de
# vinil — cap mare, trunchi scurt, membre groase). In ansamblu, fata de sezut.
TORSO_Z = (0.20, 0.64)
TORSO_W_MAX, TORSO_Y_MAX = 0.54, 0.19
HIPS_Z_MAX = 0.22
HIPS_W_MAX, HIPS_Y_MIN, HIPS_Y_MAX = 0.52, -0.19, 0.20
ARM_R_MAX = 0.11       # raza bratului ~0.095-0.10 (+ manseta)
FIST_R_MAX = 0.135     # pumnul: bila de ~0.12 (+ degetul mare)
LEG_R_MAX = 0.14       # coapsa ~0.125, genunchi ~0.115, glezna ~0.105 (+ tiv)
LEG_OUTER_X_MAX = 0.255  # pernele laterale ale scaunelor incep la 0.26
SHOE_HALF_W_MAX = 0.125  # gheata ~0.25 lata
SHOE_TOP_Z = -0.25     # sub cota asta (local, gamba) incepe gheata
TOE_Y_MAX, LOW_Z_MIN = 0.76, -0.42
BACK_Y_MIN, BACK_BELOW_Z = -0.19, 0.62

# Gabaritul MASURAT al capului in cele 10 masini (probe_driver_fit.py
# --envelope, 29 nov 2026, marja de 3 cm scazuta). Distante orizontale din axa
# capului (verticala prin sezut), pe sectoare de azimut: FRONT |az| < 45,
# BACK |az| > 135, lateral intre ele. Inaltimi in ansamblu (fata de sezut).
HEAD_ENV_SPLIT_Z = 1.25
HEAD_ENV_LOW = dict(back=0.37, side=0.48, front=0.54)    # sub 1.25: boruri
HEAD_ENV_HIGH = dict(back=0.27, side=0.31, front=0.20)   # peste: calote, creste

# Capul, in spatiul LOCAL al piesei Head (origine la gat, z 0.64 in ansamblu):
# ovoid MARE, centrul la 0.26 deasupra gatului (0.90 in ansamblu), diametru
# ~0.54: crestetul la ~1.17, barbia coboara peste guler (~0.63).
HEAD_CENTER = Vector((0.0, 0.0, 0.26))
HEAD_RADII = (0.272, 0.255, 0.27)        # x (lat), y (fata-spate), z

# Bratul, LOCAL (origine in umar, z 0.56). Pumnul la volan: centrul la
# (±0.31, 0.50, 0.56) in ansamblu = (±0.01, 0.48, 0.0) fata de umar, deci
# bratul merge aproape orizontal. FIST_CENTER e pentru bratul DREPT (x * side).
FIST_CENTER = Vector((0.01, 0.48, 0.0))
# Primul punct e spre interior si putin mai jos decat umarul: domul umarului
# se ingroapa in trunchi in loc sa iasa deasupra lui ca o epoleta.
ARM_PATH = ((-0.06, 0.0, -0.055), (0.02, 0.22, -0.055), (0.01, 0.385, -0.005))
ARM_RADII = (0.094, 0.100, 0.097, 0.093)  # umar, brat, cot, incheietura
FIST_RADII = (0.116, 0.124, 0.118)         # bila pumnului (x, y, z)

# Piciorul, LOCAL (origine in sold, z 0.07). Coapsa inainte, gamba in jos,
# gheata mare. Coapsa groasa: la x 0.13 raza 0.125 atinge exact 0.255.
LEG_PATH = ((0.0, -0.06, 0.0), (0.0, 0.33, -0.01), (0.0, 0.385, -0.29))
LEG_RADII = (0.125, 0.115, 0.105)         # sold, genunchi, glezna

# Linia taliei pe piesa Torso (local): cureaua / marginea pantalonilor stau sus
# (0.32 in ansamblu), ca trunchiul vizibil sa fie ~0.6 dintr-un cap, ca in foi.
WAIST_Z = 0.12

# Relieful trasaturilor fetei: >= 1 cm in afara capului (brief).
FEATURE_LIFT = 0.012
LIP = 0.006            # latimea treptei unei benzi bombate (Band.bulge)
SMOOTH_DEG = 62.0      # sub prag: neted; peste: muchie vie (bor, margini)
AO_V2 = dict(samples=16, dist=0.25, gradient="none", floor=0.55)


# =============================================================================
# Reguli de culoare: taieturi in plasa + slot per fata
# =============================================================================
# Coordonatele unei reguli sunt cele ale primitivei pe care e pusa:
#   theta (grade, in (-180, 180]): unghiul pe inel. Pe un soft_loft cu axa z,
#         0 = fata (+Y), +90 = +X (dreapta soferului), 180 = spate.
#   v:    cota de-a lungul axei (soft_loft: z local; soft_tube: lungimea de arc
#         de la primul punct al traseului).
# Fiecare regula declara unde taie (`v_cuts`, `theta_cuts`), deci nicio fata nu
# incaleca granita dintre doua culori. Regulile se aplica in ordine; ultima
# care raspunde castiga.

def _wrap(theta):
    t = (theta + 180.0) % 360.0 - 180.0
    return 180.0 if t == -180.0 else t


class Band:
    """Banda pe toata circumferinta, intre v0 si v1, in `slot`.

    `bulge` (m) umfla banda peste corp, cu o treapta de LIP la margini: asa
    un guler, o centura, o manseta sau tivul unei maneci se citesc ca obiect
    separat, nu ca vopsea. v1 peste capatul piesei = banda pana la capat."""

    def __init__(self, v0, v1, slot, bulge=0.0):
        self.v0, self.v1, self.slot, self.bulge = float(v0), float(v1), slot, bulge
        cuts = [self.v0, self.v1]
        if bulge:
            cuts += [self.v0 + LIP, self.v1 - LIP]
        self.v_cuts = tuple(cuts)
        self.theta_cuts = ()

    def slot_for(self, theta, v):
        return self.slot if self.v0 <= v <= self.v1 else None

    def bulge_at(self, v):
        if not self.bulge:
            return 0.0
        return self.bulge if self.v0 + LIP - 1e-6 <= v <= self.v1 - LIP + 1e-6 else 0.0


class Panel:
    """Sector unghiular th0..th1 (grade, vezi conventia theta) intre v0 si v1.
    Deschiderea din fata a unei veste: Panel(-18, 18, 0, 0.5, CAMASA).
    th0 > th1 inseamna ca sectorul trece prin 180 (spate)."""

    def __init__(self, th0, th1, v0, v1, slot):
        self.th0, self.th1 = _wrap(th0), _wrap(th1)
        self.v0, self.v1, self.slot = v0, v1, slot
        self.v_cuts = (v0, v1)
        self.theta_cuts = (self.th0, self.th1)

    def slot_for(self, theta, v):
        if not (self.v0 <= v <= self.v1):
            return None
        if self.th0 <= self.th1:
            inside = self.th0 <= theta <= self.th1
        else:
            inside = theta >= self.th0 or theta <= self.th1
        return self.slot if inside else None

    def bulge_at(self, v):
        return 0.0


class Checks:
    """Carouri mari: `cols` coloane pe circumferinta, `rows` randuri intre v0
    si v1, alternand slot_a / slot_b. `phase` (grade) roteste grila — cu
    phase=0 o granita de coloana cade pe spate (theta 180)."""

    def __init__(self, slot_a, slot_b, cols, v0, v1, rows, phase=0.0):
        self.a, self.b, self.cols, self.rows = slot_a, slot_b, max(cols, 1), max(rows, 1)
        self.v0, self.v1, self.phase = v0, v1, phase
        w = 360.0 / self.cols
        self.theta_cuts = tuple(_wrap(-180.0 + phase + i * w) for i in range(self.cols)) \
            if self.cols > 1 else ()
        self.v_cuts = tuple(v0 + (v1 - v0) * k / self.rows for k in range(self.rows + 1))

    def slot_for(self, theta, v):
        if not (self.v0 <= v <= self.v1):
            return None
        w = 360.0 / self.cols
        col = int(math.floor(((theta + 180.0 - self.phase) % 360.0) / w)) % self.cols
        row = min(int(math.floor((v - self.v0) / (self.v1 - self.v0) * self.rows)),
                  self.rows - 1)
        return self.a if (col + row) % 2 == 0 else self.b

    def bulge_at(self, v):
        return 0.0


def Stripes(slot_a, slot_b, v0, v1, rows):
    """Dungi late orizontale (rows benzi alternate intre v0 si v1)."""
    return Checks(slot_a, slot_b, 1, v0, v1, rows)


class VPanel:
    """Panou in fata (centrat pe theta 0) care se ingusteaza in V: jumatatea de
    deschidere e `half_top` grade la v1 si `half_bot` la v0 (vesta deschisa,
    decolteu). Granita e EXACTA si oblica: plasa nu se taie in trepte, ci
    coloanele de varfuri din fata se strang / se rasfira pe fiecare inel
    (`theta_map`, aplicata de soft_loft). Un singur VPanel per primitiva."""

    REF = 30.0

    def __init__(self, half_top, half_bot, v0, v1, slot):
        self.top, self.bot, self.v0, self.v1, self.slot = half_top, half_bot, v0, v1, slot
        self.v_cuts = (v0, v1)
        self.theta_cuts = (-self.REF, self.REF)

    def _half(self, v):
        t = max(0.0, min(1.0, (v - self.v0) / max(self.v1 - self.v0, 1e-9)))
        return self.bot + (self.top - self.bot) * t

    def theta_map(self, theta, v):
        h, r = self._half(v), self.REF
        a = abs(theta)
        if a <= r:
            out = a * h / r
        else:
            out = h + (a - r) * (180.0 - h) / (180.0 - r)
        return math.copysign(out, theta)

    def slot_for(self, theta, v):
        if not (self.v0 <= v <= self.v1):
            return None
        return self.slot if abs(theta) <= self.REF else None

    def bulge_at(self, v):
        return 0.0


def _rule_slot(rules, base, theta, v):
    s = base
    for r in rules:
        got = r.slot_for(theta, v)
        if got is not None:
            s = got
    return s


def _rule_bulge(rules, v):
    return sum(r.bulge_at(v) for r in rules if hasattr(r, "bulge_at"))


def _rule_v_cuts(rules):
    out = []
    for r in rules:
        out += list(getattr(r, "v_cuts", ()))
    return out


def _ring_thetas(segments, rules):
    vals = [_wrap(360.0 * i / segments) for i in range(segments)]
    for r in rules:
        vals += [_wrap(t) for t in getattr(r, "theta_cuts", ())]
    vals = sorted(vals)
    out = []
    for t in vals:
        if not out or t - out[-1] > 0.75:
            out.append(t)
    if len(out) > 2 and (out[0] + 360.0) - out[-1] < 0.75:
        out.pop()
    return out


def _theta_mid(thetas, i):
    a = thetas[i]
    b = thetas[(i + 1) % len(thetas)]
    if b <= a:
        b += 360.0
    return _wrap((a + b) * 0.5)


# =============================================================================
# Primitive rotunde
# =============================================================================
def _se(t, n):
    """Coordonata de superelipsa: n=2 elipsa, n>2 tot mai „patrata"."""
    return math.copysign(abs(t) ** (2.0 / n), t)


def _map_axis(axis, a, bb, v):
    if axis == "z":
        return Vector((a, bb, v))
    if axis == "y":
        return Vector((a, v, bb))
    return Vector((v, a, bb))


def _skin_rings(b, rings, thetas, slot, rules, cap_start=None, cap_end=None):
    """Leaga inele (v, [verts]) in fete; un inel de un singur varf e pol.
    cap_* = (centru, v) -> evantai plat/bombat spre centru. Slotul fiecarei
    fete vine din reguli, la (theta, v) din mijlocul ei."""
    faces = set()
    m = len(thetas)
    new = b.bm.faces.new
    for k in range(len(rings) - 1):
        v0, r0 = rings[k]
        v1, r1 = rings[k + 1]
        vm = (v0 + v1) * 0.5
        for i in range(m):
            j = (i + 1) % m
            if len(r0) == 1 and len(r1) == 1:
                continue
            if len(r0) == 1:
                f = new((r0[0], r1[j], r1[i]))
            elif len(r1) == 1:
                f = new((r0[i], r0[j], r1[0]))
            else:
                f = new((r0[i], r0[j], r1[j], r1[i]))
            f[b.slot] = _rule_slot(rules, slot, _theta_mid(thetas, i), vm)
            faces.add(f)
    for cap, first in ((cap_start, True), (cap_end, False)):
        if cap is None:
            continue
        center, v = cap
        ring = rings[0][1] if first else rings[-1][1]
        if len(ring) == 1:
            continue
        c = b.bm.verts.new(center)
        for i in range(m):
            j = (i + 1) % m
            f = new((c, ring[j], ring[i])) if first else new((ring[i], ring[j], c))
            f[b.slot] = _rule_slot(rules, slot, _theta_mid(thetas, i), v)
            faces.add(f)
    return faces


def _finish_verts(b, faces, matrix):
    if matrix is not None and faces:
        verts = set()
        for f in faces:
            verts.update(f.verts)
        bmesh.ops.transform(b.bm, matrix=matrix, verts=list(verts))
    return faces


def _norm_stations(stations):
    out = []
    for s in stations:
        s = tuple(float(x) for x in s)
        if len(s) == 3:
            s = s + (0.0, 0.0)
        out.append(s)
    return out


def _insert_station_cuts(st, cuts):
    for c in sorted(set(cuts)):
        if not (st[0][0] + 1e-5 < c < st[-1][0] - 1e-5):
            continue
        if min(abs(c - s[0]) for s in st) < 1e-4:
            continue
        for k in range(len(st) - 1):
            a, bb = st[k], st[k + 1]
            if a[0] < c < bb[0]:
                f = (c - a[0]) / (bb[0] - a[0])
                st.insert(k + 1, tuple(x + (y - x) * f for x, y in zip(a, bb)))
                break
    return st


def soft_loft(b, stations, slot, segments=16, n=2.0, axis="z", rules=(),
              cap_start=0.0, cap_end=0.0, warp=None, matrix=None):
    """Corp neted din inele de SUPERELIPSA, la cote v crescatoare.

    stations: [(v, ha, hb[, ca, cb]), ...] — ha/hb semiaxele inelului, ca/cb
      centrul lui. Axa `axis`:
        "z": inel in XY (a = x, b = y), v = z. theta 0 -> +Y (fata).
        "y": inel in XZ (a = x, b = z), v = y. theta 0 -> +Z (sus). Pantof.
        "x": inel in YZ (a = y, b = z), v = x.
      Un capat cu ha <= 0 devine POL (varf rotund, fara capac).
    n: exponentul superelipsei (2 = elipsa; 2.4-3 = „perna", trunchi de jucarie).
    segments: laturi pe inel (8-16). Regulile mai adauga taieturi.
    rules: Band / Panel / VPanel / Checks / Stripes, in coordonatele (theta, v).
    cap_start / cap_end: capatul neinchis printr-un pol se inchide cu un
      evantai catre centru, deplasat cu atata in afara (0 = plat; negativ =
      adancitura, ex. crestatura unei palarii). None = ramane deschis.
    warp(p, theta, v) -> p: deformare libera a fiecarui varf (crestaturi).
    matrix: transformare (4x4) aplicata la final.
    Buget: inele x laturi x 2 triunghiuri (+ laturi per capat)."""
    rules = list(rules or ())
    st = _insert_station_cuts(_norm_stations(stations), _rule_v_cuts(rules))
    thetas = _ring_thetas(segments, rules)
    tmap = next((r.theta_map for r in rules if hasattr(r, "theta_map")), None)
    rings = []
    last = len(st) - 1
    for k, (v, ha, hb, ca, cb) in enumerate(st):
        if ha <= 1e-6 and k in (0, last):
            p = _map_axis(axis, ca, cb, v)
            if warp:
                p = warp(p, 0.0, v)
            rings.append((v, [b.bm.verts.new(p)]))
            continue
        bul = _rule_bulge(rules, v)
        ha2, hb2 = max(ha, 1e-4) + bul, max(hb, 1e-4) + bul
        ring = []
        for th in thetas:
            r = math.radians(tmap(th, v) if tmap else th)
            p = _map_axis(axis, ca + ha2 * _se(math.sin(r), n),
                          cb + hb2 * _se(math.cos(r), n), v)
            if warp:
                p = warp(p, th, v)
            ring.append(b.bm.verts.new(p))
        rings.append((v, ring))
    cs = ce = None
    v0, _, _, ca0, cb0 = st[0]
    v1, _, _, ca1, cb1 = st[-1]
    if cap_start is not None:
        p = _map_axis(axis, ca0, cb0, v0 - cap_start)
        cs = (warp(p, 0.0, v0) if warp else p, v0)
    if cap_end is not None:
        p = _map_axis(axis, ca1, cb1, v1 + cap_end)
        ce = (warp(p, 0.0, v1) if warp else p, v1)
    faces = _skin_rings(b, rings, thetas, slot, rules, cs, ce)
    return _finish_verts(b, faces, matrix)


def soft_tube(b, path, radii, slot, segments=8, rules=(), dome_start=True,
              dome_end=True, dome_rings=2, flatten=1.0, normals=None,
              matrix=None):
    """Tub cu raza variabila pe o polilinie, cu capete BOMBATE.

    path: puncte; radii: o raza per punct (sau una). v pentru reguli = lungimea
      de arc de la primul punct (deci Band(0.30, 9, ...) = de la 30 cm incolo).
    dome_start / dome_end: capat rotund (dome_rings inele) sau capac plat
      (False — mai ieftin, pentru capete ascunse in alta forma).
    flatten: raportul semiaxei „verticale" (sectiune eliptica).
    normals: o directie per punct; daca e data, sectiunea se orienteaza dupa
      ea: semiaxa raza*flatten sta pe normala (theta 0), raza pe lateral.
      Asa se face o creasta sau o banda culcata pe o suprafata curba.
    Buget: (puncte + taieturi + 2*dome_rings) x laturi x 2 triunghiuri."""
    rules = list(rules or ())
    pts = [Vector(p) for p in path]
    rad = list(radii) if isinstance(radii, (list, tuple)) else [float(radii)] * len(pts)
    nrm = [Vector(x).normalized() for x in normals] if normals else None
    s = [0.0]
    for i in range(1, len(pts)):
        s.append(s[-1] + (pts[i] - pts[i - 1]).length)
    for c in sorted(set(_rule_v_cuts(rules))):
        if not (s[0] + 1e-5 < c < s[-1] - 1e-5) or min(abs(c - x) for x in s) < 1e-4:
            continue
        for k in range(len(s) - 1):
            if s[k] < c < s[k + 1]:
                f = (c - s[k]) / (s[k + 1] - s[k])
                pts.insert(k + 1, pts[k].lerp(pts[k + 1], f))
                rad.insert(k + 1, rad[k] + (rad[k + 1] - rad[k]) * f)
                if nrm:
                    nrm.insert(k + 1, nrm[k].lerp(nrm[k + 1], f).normalized())
                s.insert(k + 1, c)
                break
    if nrm:
        frames = []
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            y = nrm[i] - t * nrm[i].dot(t)
            if y.length < 1e-6:
                y = Vector((0, 0, 1)) - t * t.z
            y.normalize()
            frames.append((t, y.cross(t).normalized(), y))
    else:
        frames = b._frames(pts)
    thetas = _ring_thetas(segments, rules)

    def ring_at(p, x, y, r):
        out = []
        for th in thetas:
            a = math.radians(th)
            out.append(b.bm.verts.new(p + x * (r * math.sin(a)) + y * (r * flatten * math.cos(a))))
        return out

    angs = [90.0 * (k + 1) / (dome_rings + 1) for k in range(dome_rings)]
    rings = []
    t0, x0, y0 = frames[0]
    r0 = rad[0] + _rule_bulge(rules, s[0])
    if dome_start:
        rings.append((s[0], [b.bm.verts.new(pts[0] - t0 * r0)]))
        for a in reversed(angs):
            ar = math.radians(a)
            rings.append((s[0], ring_at(pts[0] - t0 * (r0 * math.sin(ar)), x0, y0,
                                        r0 * math.cos(ar))))
    for i, p in enumerate(pts):
        t, x, y = frames[i]
        rings.append((s[i], ring_at(p, x, y, max(rad[i], 1e-4) + _rule_bulge(rules, s[i]))))
    t1, x1, y1 = frames[-1]
    r1 = rad[-1] + _rule_bulge(rules, s[-1])
    if dome_end:
        for a in angs:
            ar = math.radians(a)
            rings.append((s[-1], ring_at(pts[-1] + t1 * (r1 * math.sin(ar)), x1, y1,
                                         r1 * math.cos(ar))))
        rings.append((s[-1], [b.bm.verts.new(pts[-1] + t1 * r1)]))
    cs = None if dome_start else (pts[0], s[0])
    ce = None if dome_end else (pts[-1], s[-1])
    faces = _skin_rings(b, rings, thetas, slot, rules, cs, ce)
    return _finish_verts(b, faces, matrix)


def ball(b, center, radii, slot, segments=12, rings=8, rules=(), n=2.0,
         matrix=None):
    """Elipsoid inchis (doi poli). radii = (rx, ry, rz) sau un numar.
    rings = inele de latitudine intre poli. v pentru reguli = z fata de centru.
    Buget: segments * (rings - 1) * 2 + 2 * segments. 16x10 -> 320."""
    if not isinstance(radii, (list, tuple)):
        radii = (radii, radii, radii)
    rx, ry, rz = radii
    st = [(-rz, 0.0, 0.0)]
    for k in range(rings):
        el = -math.pi * 0.5 + math.pi * (k + 1) / (rings + 1)
        st.append((rz * math.sin(el), rx * math.cos(el), ry * math.cos(el)))
    st.append((rz, 0.0, 0.0))
    m = Matrix.Translation(Vector(center))
    if matrix is not None:
        m = m @ matrix
    return soft_loft(b, st, slot, segments=segments, n=n, rules=rules, matrix=m)


def capsule(b, p1, p2, r1, r2, slot, segments=8, rules=(), dome_rings=2):
    """Membru rotund intre doua puncte, raza r1 -> r2, ambele capete bombate."""
    return soft_tube(b, [p1, p2], [r1, r2], slot, segments=segments, rules=rules,
                     dome_rings=dome_rings)


def lathe(b, profile, slot, segments=12, rules=(), n=2.0, matrix=None,
          cap_start=0.0, cap_end=0.0, warp=None):
    """Revolutie in jurul axei Z locale: profile = [(raza, z), ...] cu z
    crescator. Raza 0 la un capat = pol (dom). Pentru o forma ovala, foloseste
    soft_loft cu semiaxe diferite."""
    st = [(z, r, r) for r, z in profile]
    return soft_loft(b, st, slot, segments=segments, n=n, rules=rules,
                     matrix=matrix, cap_start=cap_start, cap_end=cap_end, warp=warp)


def collar(b, slot, z=0.392, radius=0.170, tube=0.045, height=1.0,
           segments=24, tube_segments=8, cy=0.01, depth=0.82):
    """Inel gros in jurul gatului, pe trunchi (guler, esarfa, bandana).
    Varful lui sta la z + tube*height; trunchiul se termina la 0.44 (local).
    Capul mare (barbia la ~0.63 in ansamblu = 0.43 local) acopera interiorul
    inelului; se vede coroana lui exterioara, ca in foi. depth turteste
    inelul fata-spate, ca sa ramana in adancimea trunchiului (±0.19)."""
    faces = b.torus((0.0, cy, z), radius, tube, slot, major_seg=segments,
                    minor_seg=tube_segments, axis="Z")
    if height != 1.0 or depth != 1.0:
        verts = set()
        for f in faces:
            verts.update(f.verts)
        for v in verts:
            v.co.z = z + (v.co.z - z) * height
            v.co.y = cy + (v.co.y - cy) * depth
    return faces


def brim(b, z, half_x, front, back, slot, thickness=0.024, curl_side=0.0,
         droop_front=0.0, lift_back=0.0, power=2.0, segments=20, rings=3,
         cx=0.0, cy=0.0, rules=(), taper_back=0.0, edge_bias=1.0, curl_exp=2.0,
         edge_thick=None):
    """Bor de palarie: disc eliptic plin (interiorul e ascuns de calota),
    gros `thickness`, cu buza rotunjita.

    half_x: cat iese in lateral de la axa; front / back: in fata / in spate.
    curl_side: cat se ridica marginile laterale (cowboy); droop_front: cat
    coboara fata; lift_back: cat urca spatele. taper_back ingusteaza jumatatea
    din spate pe diagonala (x *= 1 - taper_back * cos^2), ca borul sa intre in
    sectorul din spate al gabaritului (HEAD_ENV_LOW["back"] e cel mai strans).
    curl_exp: exponentul lui |sin theta| in rasucire (2 = creste lin spre
    lateral; 4-6 = spatele si fata raman plate, doar lateralele urca).
    edge_bias > 1 indeseste inelele spre margine, unde se rasuceste borul
    (cu inele egale, o rasucire cu power mare iese o singura frangere).
    Deformarea creste cu t**power spre margine (t = 0 in centru, 1 pe buza).
    edge_thick: grosimea la buza (rulou moale); buza e un semicerc din 3 inele.
    Reguli: theta (0 = fata), v = t. Buget ~ segments * (4*rings + 2)."""
    rules = list(rules or ())
    thetas = _ring_thetas(segments, rules)

    def pos(th, t, dz):
        a = math.radians(th)
        sa, ca = math.sin(a), math.cos(a)
        ry = front if ca >= 0 else back
        sx = 1.0 - taper_back * max(-ca, 0.0) ** 2
        h = (curl_side * abs(sa) ** curl_exp - droop_front * max(ca, 0.0) ** 2
             + lift_back * max(-ca, 0.0) ** 2) * (t ** power)
        return Vector((cx + half_x * sx * sa * t, cy + ry * ca * t, z + h + dz))

    ts = [1.0 - (1.0 - (k + 1) / float(rings)) ** edge_bias for k in range(rings)]
    et = thickness if edge_thick is None else edge_thick

    def half(t):
        return 0.5 * (thickness + (et - thickness) * t ** 3)

    top = [(t, [b.bm.verts.new(pos(th, t, half(t))) for th in thetas]) for t in ts]
    bot = [(t, [b.bm.verts.new(pos(th, t, -half(t))) for th in thetas]) for t in ts]
    lips = {45: [], 90: [], 135: []}
    he = half(1.0)
    for th in thetas:
        p = pos(th, 1.0, 0.0)
        out = Vector((p.x - cx, p.y - cy, 0.0)).normalized()
        for a in lips:
            r = math.radians(a)
            lips[a].append(b.bm.verts.new(p + out * (he * math.sin(r))
                                          + Vector((0, 0, he * math.cos(r)))))
    faces = set()
    m = len(thetas)
    new = b.bm.faces.new
    ct = b.bm.verts.new(pos(0.0, 0.0, half(0.0)))
    cb = b.bm.verts.new(pos(0.0, 0.0, -half(0.0)))
    seq_top = [(0.0, [ct])] + top + [(1.0, lips[45]), (1.0, lips[90])]
    seq_bot = [(0.0, [cb])] + bot + [(1.0, lips[135]), (1.0, lips[90])]
    for seq, flip in ((seq_top, False), (seq_bot, True)):
        for k in range(len(seq) - 1):
            r0, r1 = seq[k][1], seq[k + 1][1]
            vm = (seq[k][0] + seq[k + 1][0]) * 0.5
            for i in range(m):
                j = (i + 1) % m
                if len(r0) == 1:
                    vs = (r0[0], r1[j], r1[i])
                else:
                    vs = (r0[i], r0[j], r1[j], r1[i])
                f = new(tuple(reversed(vs)) if flip else vs)
                f[b.slot] = _rule_slot(rules, slot, _theta_mid(thetas, i), vm)
                faces.add(f)
    return faces


# =============================================================================
# Capul: coordonate pe suprafata si trasaturi in relief
# =============================================================================
def head_dir(az, el):
    """Directia (din centrul capului) la azimut/elevatie in grade.
    az 0 = fata (+Y), +az spre +X (dreapta SOFERULUI = stanga ta cand il
    privesti din fata); el 0 = ecuator, +90 = crestet."""
    a, e = math.radians(az), math.radians(el)
    return Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))


def head_surface(direction, lift=0.0):
    """(punct, normala) pe elipsoidul capului pe directia data, ridicat cu
    `lift` pe normala. In spatiul local al piesei Head."""
    d = Vector(direction).normalized()
    rx, ry, rz = HEAD_RADII
    k = 1.0 / math.sqrt((d.x / rx) ** 2 + (d.y / ry) ** 2 + (d.z / rz) ** 2)
    p = d * k
    n = Vector((p.x / rx ** 2, p.y / ry ** 2, p.z / rz ** 2)).normalized()
    return HEAD_CENTER + p + n * lift, n


def head_point(az, el, lift=0.0):
    return head_surface(head_dir(az, el), lift)


def ellipse_outline(az, el, half_az, half_el, rot=0.0, n=10, pinch=0.0):
    """Contur eliptic (lista (az, el)) centrat in (az, el), in grade.
    rot roteste elipsa (grade, + = in sens trigonometric privind fata);
    pinch > 0 ascute capatul dinspre +az (picatura, ochi de masca)."""
    out = []
    r = math.radians(rot)
    cos_el = max(math.cos(math.radians(el)), 0.2)
    for i in range(n):
        t = 2.0 * math.pi * i / n
        x = math.cos(t) * half_az
        y = math.sin(t) * half_el
        if pinch and x > 0:
            y *= 1.0 - pinch * (x / half_az) ** 2
        xr = x * math.cos(r) - y * math.sin(r)
        yr = x * math.sin(r) + y * math.cos(r)
        out.append((az + xr / cos_el, el + yr))
    return out


def head_decal(b, outline, slot, lift=FEATURE_LIFT, depth=0.02, bulge=0.004):
    """Forma plata in relief, CONFORMATA pe cap (ochi, pata de masca, petic).
    outline: contur convex sau aproape convex in (az, el) grade. Suprafata
    iese `lift` peste cap, centrul inca `bulge` (perna de vinil); spatele
    intra `depth` in cap, ca sa nu ramana fanta. Buget: 4 * puncte."""
    dirs = [head_dir(az, el) for az, el in outline]
    cdir = Vector((0.0, 0.0, 0.0))
    for d in dirs:
        cdir += d
    cdir.normalize()
    new_v = b.bm.verts.new
    outer = [new_v(head_surface(d, lift)[0]) for d in dirs]
    inner = [new_v(head_surface(d, lift - depth)[0]) for d in dirs]
    co = new_v(head_surface(cdir, lift + bulge)[0])
    ci = new_v(head_surface(cdir, lift - depth)[0])
    faces = set()
    m = len(dirs)
    for i in range(m):
        j = (i + 1) % m
        faces.add(b.bm.faces.new((co, outer[i], outer[j])))
        faces.add(b.bm.faces.new((ci, inner[j], inner[i])))
        faces.add(b.bm.faces.new((outer[j], outer[i], inner[i], inner[j])))
    for f in faces:
        f[b.slot] = slot
    return faces


def head_strip(b, line, width, slot, lift=FEATURE_LIFT, depth=0.02, taper=0.55,
               crown=0.004):
    """Banda subtire in relief pe cap, de-a lungul liniei (az, el) — spranceana,
    gura, dunga. width (m) constanta sau per punct; capetele se ingusteaza la
    `taper` din latime. Buget: 10 * (puncte - 1) + 6."""
    pts, nrms = [], []
    for az, el in line:
        p, n = head_point(az, el)
        pts.append(p)
        nrms.append(n)
    ws = list(width) if isinstance(width, (list, tuple)) else [width] * len(pts)
    if taper and len(ws) > 2:
        ws[0] *= taper
        ws[-1] *= taper
    secs = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = nrms[i]
        w = n.cross(t).normalized()
        hw = ws[i] * 0.5
        sec = [p + n * (lift - depth) - w * hw, p + n * lift - w * hw,
               p + n * (lift + crown), p + n * lift + w * hw,
               p + n * (lift - depth) + w * hw]
        secs.append([b.bm.verts.new(q) for q in sec])
    faces = set()
    for a, c in zip(secs, secs[1:]):
        for i in range(5):
            j = (i + 1) % 5
            faces.add(b.bm.faces.new((a[i], a[j], c[j], c[i])))
    faces.add(b.bm.faces.new(tuple(reversed(secs[0]))))
    faces.add(b.bm.faces.new(tuple(secs[-1])))
    for f in faces:
        f[b.slot] = slot
    return faces


def head_shell(b, az0, az1, el0, el1, slot, thickness=0.03, lift=-0.004,
               n_az=10, n_el=4, feather=0.22, rules=()):
    """Coaja pe cap intre az0..az1 si el0..el1 (grade): barba, par, casca.
    Iese `thickness` peste cap; spre margini se subtiaza (feather = ce
    fractie din latime/inaltime e trecere), ca sa se topeasca in cap in loc
    sa aiba o treapta de carton. az1 - az0 >= 360 -> inel inchis pe az.
    Reguli: theta = az, v = el. Buget: ~4 * n_az * n_el + 4 * (n_az + n_el)."""
    closed = (az1 - az0) >= 359.9
    na = n_az if closed else n_az + 1
    grid_o, grid_i = [], []

    def smooth(x):
        x = max(0.0, min(1.0, x))
        return x * x * (3.0 - 2.0 * x)

    for j in range(n_el + 1):
        v = j / float(n_el)
        el = el0 + (el1 - el0) * v
        ro, ri = [], []
        for i in range(na):
            u = i / float(n_az)
            az = az0 + (az1 - az0) * u
            edge = min(v, 1.0 - v) if closed else min(u, 1.0 - u, v, 1.0 - v)
            th = thickness * max(0.12, smooth(edge / max(feather, 1e-3)))
            d = head_dir(az, el)
            ro.append(b.bm.verts.new(head_surface(d, lift + th)[0]))
            ri.append(b.bm.verts.new(head_surface(d, lift)[0]))
        grid_o.append(ro)
        grid_i.append(ri)
    faces = set()
    new = b.bm.faces.new
    rules = list(rules or ())
    ncol = n_az if closed else n_az

    def tag(f, i, j):
        az = az0 + (az1 - az0) * (i + 0.5) / n_az
        el = el0 + (el1 - el0) * (j + 0.5) / n_el
        f[b.slot] = _rule_slot(rules, slot, _wrap(az), el)
        faces.add(f)

    for j in range(n_el):
        for i in range(ncol):
            i2 = (i + 1) % na
            tag(new((grid_o[j][i], grid_o[j][i2], grid_o[j + 1][i2], grid_o[j + 1][i])), i, j)
            tag(new((grid_i[j + 1][i], grid_i[j + 1][i2], grid_i[j][i2], grid_i[j][i])), i, j)
    # buzele: jos si sus mereu; stanga/dreapta doar daca nu e inchis
    for j, flip in ((0, False), (n_el, True)):
        for i in range(ncol):
            i2 = (i + 1) % na
            vs = (grid_i[j][i], grid_i[j][i2], grid_o[j][i2], grid_o[j][i])
            tag(new(tuple(reversed(vs)) if flip else vs), i, min(j, n_el - 1))
    if not closed:
        for i, flip in ((0, True), (n_az, False)):
            for j in range(n_el):
                vs = (grid_i[j][i], grid_i[j + 1][i], grid_o[j + 1][i], grid_o[j][i])
                tag(new(tuple(reversed(vs)) if flip else vs), min(i, n_az - 1), j)
    return faces


# --- fata ----------------------------------------------------------------------
# Dispozitia sprancenelor: (deplasarea capatului interior, a celui exterior,
# arcuirea mijlocului), in grade de elevatie.
BROW_MOODS = {
    "neutral": (0.0, 0.0, 2.0),
    "angry": (-6.0, 3.0, 0.5),      # interiorul coborat spre nas
    "raised": (3.5, 2.5, 4.0),      # se citeste PRIETENOS (sus si arcuit)
    "soft": (4.5, -3.0, 1.0),       # se citeste INGRIJORAT (interiorul ridicat)
    "level": (0.0, 0.0, 0.0),       # drepte, fara arc: fata fara expresie (garda)
}
# Gura: curbura capetelor (grade; + = colturile in sus) si jumatatea latimii.
MOUTH_SHAPES = {
    "smile": (4.0, 12.0),
    "grin": (6.5, 16.0),
    "frown": (-4.0, 11.0),
    "flat": (0.0, 9.0),
}


def face(b, eye_slot=VOLCANIC_BLACK, brow_slot=None, mouth_slot=None,
         brows="neutral", mouth="smile", eye_az=21.0, eye_el=3.0,
         eye_size=(4.6, 7.0), brow_gap=12.0, brow_len=(6.0, 30.0),
         brow_w=0.018, mouth_el=-25.0, mouth_w=0.015, lift=FEATURE_LIFT,
         show_brows=True, show_mouth=True, mouth_shape=None):
    """Ochi ovali inchisi, sprancene, gura dintr-o singura forma. Toate in
    relief (>= `lift` peste cap). brows: o cheie din BROW_MOODS (neutral,
    angry, raised = prietenos, soft = ingrijorat, level = fara expresie) sau o
    pereche (stanga, dreapta) a SOFERULUI pentru o spranceana ridicata; mouth: din
    MOUTH_SHAPES (sau mouth_shape=(curbura, jumatate_latime)).
    brow_len = (az interior, az exterior) al sprancenei.
    Buget: ~ 2*32 (ochi) + 2*36 (sprancene) + 46 (gura)."""
    brow_slot = eye_slot if brow_slot is None else brow_slot
    mouth_slot = eye_slot if mouth_slot is None else mouth_slot
    faces = set()
    for side in (-1.0, 1.0):
        faces |= head_decal(b, ellipse_outline(side * eye_az, eye_el, eye_size[0],
                                               eye_size[1], n=8),
                            eye_slot, lift=lift, bulge=0.003)
        if show_brows:
            # brows: o dispozitie pentru ambele, sau (stanga, dreapta) ale
            # SOFERULUI (stanga = -az), ex. ("level", "raised")
            mood = brows if isinstance(brows, str) else brows[0 if side < 0 else 1]
            inner, outer, arch = BROW_MOODS[mood]
            a0, a1 = brow_len
            line = []
            for k in range(4):
                t = k / 3.0
                az = a0 + (a1 - a0) * t
                el = eye_el + brow_gap + inner + (outer - inner) * t \
                    + arch * math.sin(math.pi * t)
                line.append((side * az, el))
            faces |= head_strip(b, line, brow_w, brow_slot, lift=lift)
    if show_mouth:
        curve, half = mouth_shape or MOUTH_SHAPES[mouth]
        line = []
        for k in range(5):
            t = -1.0 + 2.0 * k / 4.0
            line.append((half * t, mouth_el + curve * t * t))
        faces |= head_strip(b, line, mouth_w, mouth_slot, lift=lift)
    return faces


def mustache(b, slot, style="handlebar", el=-13.0, half=30.0, thick=0.034,
             segments=8):
    """Mustata din doua jumatati rotunde, pe fata (in piesa Head).
    style: "handlebar" (varfuri rasucite in sus), "walrus" (cade peste gura),
    "pencil" (subtire, dreapta). half = cat se intinde in lateral (grade az)."""
    faces = set()
    shapes = {
        "handlebar": ([(0.0, 0.0), (0.33, -2.5), (0.66, -3.0), (0.9, 1.0), (1.0, 6.5)],
                      [0.75, 1.0, 0.92, 0.62, 0.40]),
        "walrus": ([(0.0, 0.0), (0.35, -2.0), (0.7, -6.0), (0.85, -11.0)],
                   [0.8, 1.0, 0.9, 0.6]),
        "pencil": ([(0.0, 0.0), (0.5, -0.5), (1.0, 0.5)], [0.45, 0.4, 0.3]),
    }
    line, scale = shapes[style]
    for side in (-1.0, 1.0):
        pts = []
        radii = []
        for (u, de), sc in zip(line, scale):
            r = thick * sc
            p, _n = head_point(side * (1.5 + half * u), el + de, lift=r * 0.55)
            pts.append(p)
            radii.append(r)
        faces |= soft_tube(b, pts, radii, slot, segments=segments, dome_rings=1)
    return faces


def beard(b, slot, el_top=-6.0, el_bottom=-82.0, az_half=100.0, thickness=0.034,
          n_az=10, n_el=4):
    """Barba care imbraca obrajii si barbia (coaja pe partea de jos a fetei).
    Gura, daca se vede, se pune deasupra cu face(..., mouth_el=...) si un lift
    mai mare decat grosimea barbii."""
    return head_shell(b, -az_half, az_half, el_bottom, el_top, slot,
                      thickness=thickness, n_az=n_az, n_el=n_el)


# =============================================================================
# Corpul de baza — fiecare functie scrie in Builder-ul piesei, in spatiul ei
# =============================================================================
def body_hips(b, slot, belt=None, belt_h=0.06, belt_bulge=0.008, rules=(),
              segments=20):
    """Soldurile (originea pe sezut, z 0..0.22, latime 0.504 <= 0.52, y ±0.178),
    in culoarea pantalonilor. Talia si cureaua stau pe trunchi (WAIST_Z);
    `belt` aici e doar pentru o a doua curea, joasa. rules: (theta, z)."""
    st = [(0.0, 0.190, 0.140), (0.025, 0.236, 0.166), (0.09, 0.252, 0.178),
          (0.16, 0.248, 0.176), (0.22, 0.240, 0.172)]
    rl = list(rules or ())
    if belt is not None:
        rl.insert(0, Band(0.22 - belt_h, 0.30, belt, bulge=belt_bulge))
    return soft_loft(b, st, slot, segments=segments, n=2.5, rules=rl,
                     cap_start=0.0, cap_end=0.0)


# Butoias SCURT si plin (0.20..0.64 in ansamblu): lat cat permite contractul
# (0.54) la piept, rotund in sectiune; umerii coboara rotund spre guler, iar
# bratele (umarul la x 0.30, z 0.36 local) ies din flancuri.
TORSO_STATIONS = [
    (0.00, 0.222, 0.156), (0.05, 0.244, 0.170), (0.13, 0.256, 0.180),
    (0.22, 0.270, 0.186), (0.285, 0.264, 0.182), (0.325, 0.246, 0.170),
    (0.358, 0.218, 0.153), (0.385, 0.182, 0.131), (0.412, 0.140, 0.104),
    (0.44, 0.100, 0.080),
]


def body_torso(b, slot, rules=(), collar_slot=None, collar_kw=None,
               segments=24, pants=None, waist=WAIST_Z, waist_bulge=0.006,
               belt=None, belt_h=0.07, belt_bulge=0.010):
    """Trunchiul (originea la baza lui, z local 0..0.44 = 0.20..0.64 in
    ansamblu; butoias: latime 0.54, adancime ±0.186). Bust gol = slot de piele.

    Doua conventii pentru talie (alegerea personajului):
      waist=WAIST_Z (implicit, 0.12 local = 0.32 in ansamblu): talie SUS —
        pentru bust gol sau costum cu curea (luchador, fotbalist). Pantalonii
        (`pants`) urca pe trunchi pana la talie; `belt` pune o curea bombata
        chiar sub ea.
      waist="covered": camasa / geaca / vesta / armura acopera TOT trunchiul,
        pana la baza lui (0.20 in ansamblu); pantalonii incep pe Hips. `pants`
        si `belt` se ignora (cowboy, taietor de lemne, samurai).
    rules: benzi / panouri / carouri in (theta, z local), aplicate PESTE
    pantaloni si curea; cu talia sus, o vesta incepe de la WAIST_Z.
    collar_slot: inel gros la baza gatului (vezi collar(); collar_kw il
    regleaza)."""
    rl = []
    if waist == "covered" or waist is None:
        pants = belt = None
    if pants is not None:
        rl.append(Band(-1.0, waist, pants, bulge=0.0 if belt is not None else waist_bulge))
    if belt is not None:
        rl.append(Band(waist - belt_h, waist, belt, bulge=belt_bulge))
    rl += list(rules or ())
    faces = soft_loft(b, TORSO_STATIONS, slot, segments=segments, n=2.15,
                      rules=rl, cap_start=0.0, cap_end=0.0)
    if collar_slot is not None:
        faces |= collar(b, collar_slot, **(collar_kw or {}))
    return faces


def body_head(b, slot, neck_slot=None, segments=24, rings=13):
    """Capul (elipsoid HEAD_RADII cu centrul in HEAD_CENTER) + un ciot de gat
    care umple rostul de sub guler cand capul se apleaca."""
    faces = ball(b, HEAD_CENTER, HEAD_RADII, slot, segments=segments, rings=rings)
    faces |= lathe(b, [(0.085, -0.02), (0.088, 0.12)],
                   slot if neck_slot is None else neck_slot, segments=12)
    return faces


def _polyline_s(pts):
    s = [0.0]
    for a, c in zip(pts, pts[1:]):
        s.append(s[-1] + (Vector(c) - Vector(a)).length)
    return s


def _round_corner(pts, r, steps=2):
    """Racordeaza colturile polilinei cu o curba Bezier patratica."""
    pts = [Vector(p) for p in pts]
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        p, a, c = pts[i], pts[i - 1], pts[i + 1]
        f = min(r, (a - p).length * 0.45, (c - p).length * 0.45)
        pa = p + (a - p).normalized() * f
        pc = p + (c - p).normalized() * f
        out.append(pa)
        for k in range(1, steps + 1):
            t = k / float(steps + 1)
            out.append(pa * (1 - t) ** 2 + p * (2 * t * (1 - t)) + pc * t * t)
        out.append(pc)
    out.append(pts[-1])
    return out


def _radii_along(pts, key_pts, key_r):
    """Raza la fiecare punct, interpolata dupa lungimea de arc intre puncte
    cheie (cel mai apropiat punct al polilinei)."""
    ks = _polyline_s(key_pts)
    ps = _polyline_s(pts)
    total_k, total_p = ks[-1], ps[-1]
    out = []
    for sp in ps:
        u = sp / total_p * total_k
        for k in range(len(ks) - 1):
            if u <= ks[k + 1] + 1e-9:
                f = (u - ks[k]) / max(ks[k + 1] - ks[k], 1e-9)
                out.append(key_r[k] + (key_r[k + 1] - key_r[k]) * f)
                break
        else:
            out.append(key_r[-1])
    return out


def _arm_pts():
    return _round_corner(ARM_PATH, 0.07, steps=1)


_ARM_S = _polyline_s(_arm_pts())
ARM_S_WRIST = _ARM_S[-1]                      # lungimea tubului bratului
ARM_S_ELBOW = _polyline_s(ARM_PATH[:2])[-1]   # cota cotului pe tub (aprox.)


def _leg_pts():
    return _round_corner(LEG_PATH, 0.09, steps=2)


_LEG_S = _polyline_s(_leg_pts())
LEG_S_ANKLE = _LEG_S[-1]
LEG_S_KNEE = _polyline_s(LEG_PATH[:2])[-1]


def leg_s_at_z(z):
    """Lungimea de arc pe tubul piciorului unde gamba coboara la cota z
    (local, sub genunchi). Pentru benzile de pe gamba: cizme, sosete."""
    pts = _leg_pts()
    s = _polyline_s(pts)
    for i in range(1, len(pts)):
        if pts[i].y > 0.3 and pts[i].z <= z <= pts[i - 1].z:
            f = (pts[i - 1].z - z) / max(pts[i - 1].z - pts[i].z, 1e-9)
            return s[i - 1] + (s[i] - s[i - 1]) * f
    return s[-1] if z < pts[-1].z else LEG_S_KNEE


ARM_SLEEVES = {"bare": 0.0, "short": 0.14, "elbow": ARM_S_ELBOW + 0.03, "long": 9.0}


def body_arm(b, side, skin, sleeve=None, sleeve_len="long", fist=None,
             cuff=None, cuff_w=0.05, cuff_bulge=0.014, bands=(), segments=12,
             fist_segments=14):
    """Bratul intreg (o piesa rigida): umar bombat, cot fix usor indoit,
    pumnul la volan (FIST_CENTER). side: -1 Arm_L, +1 Arm_R.
    sleeve: slotul manecii (None = brat gol). sleeve_len: "bare" | "short" |
    "elbow" | "long" | cota pe tub (m, 0..ARM_S_WRIST). Maneca scurta are tiv.
    fist: slotul pumnului (None = piele; altfel manusa).
    cuff: manseta/brataara la incheietura (slot), lata cuff_w.
    bands: Band(s0, s1, slot, bulge) in plus, pe lungimea tubului."""
    pts = [Vector((p.x * side, p.y, p.z)) for p in _arm_pts()]
    key = [Vector((p[0] * side, p[1], p[2])) for p in
           (ARM_PATH[0], ARM_PATH[0], ARM_PATH[1], ARM_PATH[2])]
    # cheile de raza: umar (s=0), brat (s~0.06), cot, incheietura
    key[1] = key[0].lerp(key[2], 0.25)
    radii = _radii_along(pts, key, ARM_RADII)
    rules = []
    if sleeve is not None and sleeve_len != "bare":
        s1 = ARM_SLEEVES.get(sleeve_len, sleeve_len) if isinstance(sleeve_len, str) \
            else float(sleeve_len)
        hem = 0.008 if s1 < ARM_S_WRIST - 0.02 else 0.0
        rules.append(Band(-1.0, s1, sleeve, bulge=hem))
    if cuff is not None:
        rules.append(Band(ARM_S_WRIST - cuff_w, 9.0, cuff, bulge=cuff_bulge))
    rules += list(bands or ())
    faces = soft_tube(b, pts, radii, skin, segments=segments, rules=rules,
                      dome_start=True, dome_end=False)
    fc = Vector((FIST_CENTER.x * side, FIST_CENTER.y, FIST_CENTER.z))
    fslot = skin if fist is None else fist
    faces |= ball(b, fc, FIST_RADII, fslot, segments=fist_segments, rings=9)
    # degetul mare, culcat deasupra pumnului, spre interior
    t0 = fc + Vector((-side * 0.055, -0.025, 0.062))
    t1 = fc + Vector((-side * 0.035, 0.050, 0.066))
    faces |= capsule(b, t0, t1, 0.030, 0.027, fslot, segments=10, dome_rings=2)
    return faces


def body_leg(b, side, skin, trousers, length="long", shoe=VOLCANIC_BLACK,
             boot_top=None, boot_bulge=0.010, boot_cuff=None, cuff_h=0.035,
             sock=None, sock_top=-0.16, bands=(), segments=12, shoe_segments=16):
    """Piciorul intreg in L (o piesa rigida): coapsa inainte, gamba in jos,
    pantof rotunjit. side: -1 Leg_L, +1 Leg_R.
    length: "long" (pana la glezna) | "shorts" (pana la genunchi, tiv) |
      "capri" (sub genunchi) | cota pe tub (m).
    shoe: slotul pantofului. boot_top: cota z (local, pe gamba, ex. -0.20)
      pana la care urca gheata/cizma — banda bombata in culoarea pantofului.
    boot_cuff: slot pentru un rever gros in varful cizmei (None = fara).
    sock: slotul sosetei, de la sock_top (z local) in jos (sub pantaloni
      scurti). bands: Band-uri in plus (s pe tub; vezi leg_s_at_z)."""
    pts = [Vector((p.x * side, p.y, p.z)) for p in _leg_pts()]
    key = [Vector((p[0] * side, p[1], p[2])) for p in LEG_PATH]
    radii = _radii_along(pts, key, LEG_RADII)
    rules = []
    lens = {"long": 9.0, "shorts": LEG_S_KNEE - 0.02, "capri": LEG_S_KNEE + 0.12}
    s_tr = lens.get(length, length) if isinstance(length, str) else float(length)
    hem = 0.008 if s_tr < LEG_S_ANKLE - 0.02 else 0.0
    # Tivul pantalonilor scurti / capri: pantalonul ramane la raza piciorului
    # (coapsa atinge deja limita |x| 0.255 a scaunului), iar piciorul GOL de sub
    # tiv se subtiaza cu `hem` — aceeasi treapta vizibila, fara sa iasa in afara.
    # Cu pantaloni lungi (hem 0) geometria e cea dinainte.
    rules.append(Band(-1.0, s_tr, trousers))
    if hem:
        rules.append(Band(s_tr, 9.0, None, bulge=-hem))
    if sock is not None:
        rules.append(Band(leg_s_at_z(sock_top), 9.0, sock, bulge=0.004))
    if boot_top is not None:
        s_b = leg_s_at_z(boot_top)
        rules.append(Band(s_b, 9.0, shoe, bulge=boot_bulge))
        if boot_cuff is not None:
            rules.append(Band(s_b - 0.004, s_b + cuff_h, boot_cuff, bulge=0.005))
    rules += list(bands or ())
    faces = soft_tube(b, pts, radii, skin, segments=segments, rules=rules,
                      dome_start=False, dome_end=True, dome_rings=1)
    # gheata mare si bulbucata (~0.39 lunga, 0.25 lata, 0.20 inalta): loft pe
    # Y, talpa la -0.485 local (-0.415 in ansamblu, limita -0.42), varful la
    # y 0.648 local (0.748, limita 0.76)
    st = [(0.262, 0.0, 0.0, 0.0, -0.380),
          (0.288, 0.094, 0.090, 0.0, -0.382),
          (0.345, 0.120, 0.102, 0.0, -0.383),
          (0.440, 0.125, 0.101, 0.0, -0.385),
          (0.540, 0.120, 0.090, 0.0, -0.393),
          (0.612, 0.098, 0.070, 0.0, -0.410),
          (0.648, 0.0, 0.0, 0.0, -0.418)]
    faces |= soft_loft(b, st, shoe, segments=shoe_segments, n=2.3, axis="y",
                       matrix=Matrix.Translation(Vector((0.0, 0.0, 0.0))))
    return faces


# =============================================================================
# Ansamblul: 7 piese, finish, export, contract, previzualizare
# =============================================================================
def _side_of(name):
    return -1.0 if name.endswith("_L") else (1.0 if name.endswith("_R") else 0.0)


def _default_piece(kind, spec):
    skin = spec.get("skin", SAND_LIGHT)
    if kind == "Hips":
        kw = dict(spec.get("hips", {}))
        kw.setdefault("slot", skin)
        return lambda b: body_hips(b, **kw)
    if kind == "Torso":
        kw = dict(spec.get("torso", {}))
        kw.setdefault("slot", skin)
        if "collar" in kw:
            kw["collar_slot"] = kw.pop("collar")
        # talie sus (implicit): pantalonii urca pe trunchi in culoarea
        # soldurilor; cu waist="covered" body_torso ii ignora
        kw.setdefault("pants", spec.get("hips", {}).get("slot", skin))
        return lambda b: body_torso(b, **kw)
    if kind == "Head":
        kw = dict(spec.get("head", {}))
        kw.setdefault("slot", skin)

        def head(b):
            body_head(b, **kw)
            if spec.get("face", {}) is not None:
                face(b, **spec.get("face", {}))
        return head
    if kind == "Arm":
        kw = dict(spec.get("arm", {}))
        return lambda b, side: body_arm(b, side, skin, **kw)
    kw = dict(spec.get("leg", {}))
    kw.setdefault("trousers", skin)
    return lambda b, side: body_leg(b, side, skin, **kw)


def build_driver_v2(spec, filename, preview=True):
    """Construieste cele 7 piese, le exporta in assets/models/<filename> si
    tipareste triunghiurile, CONTRACT si gabaritul capului; apoi randeaza
    previzualizarea (preview=False o sare).

    spec (dict):
      id      numele randarilor
      skin    slotul pielii
      hips / torso / head / arm / leg   kwargs pentru body_* (vezi docstring)
      face    kwargs pentru face(); None = fara fata
      build   {"Head": f(b), "Arm": f(b, side), ...} INLOCUIESTE corpul de
              baza al piesei (rar; de regula ajunge `extra`)
      extra   {"Head": f(b), "Torso": f(b), "Hips": f(b), "Arm": f(b, side),
               "Leg": f(b, side)} — geometrie ADAUGATA in piesa, in spatiul
               ei local (palarie, epoleti, bratara pe un singur brat ...)
      waive   {"Torso": "motiv", ...} — gabaritul piesei nu pica CONTRACT,
              dar abaterea se tipareste
      preview dict(front_side=+1|-1)
      hat_budget True: buget TRI_BUDGET_HAT (7000) pentru palarii mari
      smooth  pragul de netezire (grade), implicit SMOOTH_DEG
    """
    sid = spec.get("id", os.path.splitext(os.path.basename(filename))[0])
    print("Driver v2 %s -> %s" % (sid, filename))
    objs = []
    total = 0
    for name in PART_NAMES:
        kind = name.split("_")[0]
        side = _side_of(name)
        b = Builder()
        fn = spec.get("build", {}).get(kind) or _default_piece(kind, spec)
        if kind in ("Arm", "Leg"):
            fn(b, side)
        else:
            fn(b)
        extra = spec.get("extra", {}).get(kind)
        if extra is not None:
            if kind in ("Arm", "Leg"):
                extra(b, side)
            else:
                extra(b)
        obj = b.to_object(name)
        st = finish(obj, bevel=0.0, ao=AO_V2, origin=None,
                    smooth_angle=spec.get("smooth", SMOOTH_DEG))
        obj.location = Vector(JOINTS[name])
        total += st["tris"]
        se = obj.data.attributes.get("sharp_edge")
        n_sharp = sum(1 for d in se.data if d.value) if se else 0
        print("  %-6s %5d tris  AO %.2f..%.2f  muchii vii %d/%d" % (
            name, st["tris"], st["ao_min"], st["ao_max"], n_sharp, len(obj.data.edges)))
        objs.append(obj)
    print("  TOTAL  %5d tris (buget %d)" % (total, _budget(spec)))
    print("GLB:   %s (%d B)" % export_glb(objs, filename))
    contract_check(objs, spec)
    if preview:
        preview_driver_v2(objs, sid, **spec.get("preview", {}))
    return objs


# --- contract ------------------------------------------------------------------
def _dist_to_polyline(p, poly):
    best = 1e9
    for a, c in zip(poly, poly[1:]):
        ab = c - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.dot(ab), 1e-12)))
        best = min(best, (a + ab * t - p).length)
    return best


def _world_verts(o):
    mw = o.matrix_world
    return [mw @ v.co for v in o.data.vertices]


def _budget(spec):
    """6000; 7000 pentru personajele cu palarie mare (spec["hat_budget"])."""
    return TRI_BUDGET_HAT if (spec or {}).get("hat_budget") else TRI_BUDGET


def contract_check(objs, spec=None):
    """Tipareste `CONTRACT: OK` sau lista abaterilor (vezi brieful §Contract)
    si gabaritul piesei Head fata de centrul capului. Intoarce lista."""
    spec = spec or {}
    waive = spec.get("waive", {})
    bpy.context.view_layer.update()
    viol, waived = [], []
    tol = 1e-3

    def bad(piece, msg, key=""):
        # waive: {"Torso": ...} iarta toata piesa, {"Torso.y": ...} doar o cota
        k2 = "%s.%s" % (piece, key)
        why = waive.get(k2, waive.get(piece))
        if why is not None:
            waived.append("%s %s — %s" % (piece, msg, why))
        else:
            viol.append("%s %s" % (piece, msg))

    names = [o.name for o in objs]
    if sorted(names) != sorted(PART_NAMES):
        viol.append("noduri %s != %s" % (sorted(names), sorted(PART_NAMES)))
    by = {o.name: o for o in objs}
    total = 0
    for name, o in by.items():
        total += tri_count(o)
        if name in JOINTS and (o.location - Vector(JOINTS[name])).length > 1e-5:
            viol.append("%s la %s, cerut %s" % (name, tuple(round(x, 4) for x in o.location),
                                                JOINTS[name]))
    W = {n: _world_verts(o) for n, o in by.items()}

    def ext(vs, i):
        return min(v[i] for v in vs), max(v[i] for v in vs)

    if "Torso" in W:
        vs = W["Torso"]
        x0, x1 = ext(vs, 0)
        y0, y1 = ext(vs, 1)
        z0, z1 = ext(vs, 2)
        if x1 - x0 > TORSO_W_MAX + tol:
            bad("Torso", "latime %.3f > %.2f" % (x1 - x0, TORSO_W_MAX), "w")
        if y0 < -TORSO_Y_MAX - tol or y1 > TORSO_Y_MAX + tol:
            bad("Torso", "y %.3f..%.3f iese din ±%.2f" % (y0, y1, TORSO_Y_MAX), "y")
        if z0 < TORSO_Z[0] - tol or z1 > TORSO_Z[1] + tol:
            bad("Torso", "z %.3f..%.3f iese din %.2f..%.2f" % (z0, z1, TORSO_Z[0],
                                                               TORSO_Z[1]), "z")
    if "Hips" in W:
        vs = W["Hips"]
        x0, x1 = ext(vs, 0)
        y0, y1 = ext(vs, 1)
        z0, z1 = ext(vs, 2)
        if x1 - x0 > HIPS_W_MAX + tol:
            bad("Hips", "latime %.3f > %.2f" % (x1 - x0, HIPS_W_MAX), "w")
        if y0 < HIPS_Y_MIN - tol or y1 > HIPS_Y_MAX + tol:
            bad("Hips", "y %.3f..%.3f iese din %.2f..%.2f" % (y0, y1, HIPS_Y_MIN,
                                                               HIPS_Y_MAX), "y")
        if z0 < -tol or z1 > HIPS_Z_MAX + tol:
            bad("Hips", "z %.3f..%.3f iese din 0..%.2f" % (z0, z1, HIPS_Z_MAX), "z")
    for name in ("Arm_L", "Arm_R"):
        if name not in W:
            continue
        side = _side_of(name)
        j = Vector(JOINTS[name])
        poly = [Vector((p[0] * side, p[1], p[2])) for p in ARM_PATH]
        fc = Vector((FIST_CENTER.x * side, FIST_CENTER.y, FIST_CENTER.z))
        r_arm = r_fist = 0.0
        for v in W[name]:
            q = v - j
            if (q - fc).length <= FIST_R_MAX + tol:
                r_fist = max(r_fist, (q - fc).length)
            else:
                r_arm = max(r_arm, _dist_to_polyline(q, poly))
        if r_arm > ARM_R_MAX + tol:
            bad(name, "raza bratului %.3f > %.3f" % (r_arm, ARM_R_MAX), "r")
        if r_fist > FIST_R_MAX + tol:
            bad(name, "raza pumnului %.3f > %.3f" % (r_fist, FIST_R_MAX), "fist")
    for name in ("Leg_L", "Leg_R"):
        if name not in W:
            continue
        side = _side_of(name)
        j = Vector(JOINTS[name])
        poly = [Vector((p[0] * side, p[1], p[2])) for p in LEG_PATH]
        r_leg = half_w = 0.0
        for v in W[name]:
            q = v - j
            if q.z > SHOE_TOP_Z:
                r_leg = max(r_leg, _dist_to_polyline(q, poly))
            else:
                half_w = max(half_w, abs(q.x))
        z0, _ = ext(W[name], 2)
        _, y1 = ext(W[name], 1)
        outer = max(abs(v.x) for v in W[name])
        if outer > LEG_OUTER_X_MAX + tol:
            bad(name, "marginea exterioara |x| %.3f > %.3f (pernele scaunului)"
                % (outer, LEG_OUTER_X_MAX), "x")
        if r_leg > LEG_R_MAX + tol:
            bad(name, "raza piciorului %.3f > %.2f" % (r_leg, LEG_R_MAX), "r")
        if half_w > SHOE_HALF_W_MAX + tol:
            bad(name, "gheata: jumatate de latime %.3f > %.3f" % (half_w, SHOE_HALF_W_MAX),
                "shoe")
        if z0 < LOW_Z_MIN - tol:
            bad(name, "cel mai jos punct %.3f < %.2f" % (z0, LOW_Z_MIN), "low")
        if y1 > TOE_Y_MAX + tol:
            bad(name, "varful ghetei y %.3f > %.2f" % (y1, TOE_Y_MAX), "toe")
    for name, vs in W.items():
        worst = min((v.y for v in vs if v.z < BACK_BELOW_Z), default=0.0)
        if worst < BACK_Y_MIN - tol:
            viol.append("%s trece in spate pana la y %.3f sub z %.2f (spatar)"
                        % (name, worst, BACK_BELOW_Z))
    if "Head" in W:
        worst = None
        for v in W["Head"]:
            r = math.hypot(v.x, v.y)
            if r < 1e-6:
                continue
            az = math.degrees(math.atan2(v.x, v.y))      # 0 = fata, + = dreapta
            sector = "front" if abs(az) < 45.0 else ("back" if abs(az) > 135.0 else "side")
            env = HEAD_ENV_HIGH if v.z > HEAD_ENV_SPLIT_Z else HEAD_ENV_LOW
            over = r - env[sector]
            if over > tol and (worst is None or over > worst[0]):
                where = sector if sector != "side" else ("right" if v.x > 0 else "left")
                worst = (over, where, r, env[sector], v.z)
        if worst is not None:
            viol.append("Head iese din gabaritul masinilor: %s %.3f > %.2f la z %.3f "
                        "(cu %.3f)" % (worst[1], worst[2], worst[3], worst[4], worst[0]))
    if total > _budget(spec):
        viol.append("triunghiuri %d > %d" % (total, _budget(spec)))
    line = "CONTRACT: " + ("OK" if not viol else "; ".join(viol))
    if waived:
        line += "  (iertat: %s)" % "; ".join(waived)
    print(line)
    if "Head" in W:
        c = Vector(JOINTS["Head"]) + HEAD_CENTER
        vs = W["Head"]
        x0, x1 = ext(vs, 0)
        y0, y1 = ext(vs, 1)
        _, z1 = ext(vs, 2)
        print("HEAD gabarit fata de centrul capului (0, 0, %.2f): stanga %.3f, dreapta %.3f, "
              "spate %.3f, fata %.3f, sus %.3f  (z max %.3f in ansamblu)"
              % (c.z, c.x - x0, x1 - c.x, c.y - y0, y1 - c.y, z1 - c.z, z1))
        hi = [v for v in vs if v.z > HEAD_ENV_SPLIT_Z]
        if hi:
            print("HEAD peste z %.2f: spate %.3f (<= %.2f), lateral %.3f (<= %.2f), "
                  "fata %.3f (<= %.2f)" % (
                      HEAD_ENV_SPLIT_Z, -min(v.y for v in hi), HEAD_ENV_HIGH["back"],
                      max(abs(v.x) for v in hi), HEAD_ENV_HIGH["side"],
                      max(v.y for v in hi), HEAD_ENV_HIGH["front"]))
    return viol


# --- previzualizare -------------------------------------------------------------
RENDER_LOCK = os.path.join(os.path.dirname(PROJECT), ".render_lock")
PREVIEW_DIR = os.path.join(PROJECT, "snapshots", "soferi_v2")
GAMECAM = dict(back=12.5, up=10.0, fov=68.0, look_ahead=5.0, look_dz=-0.05,
               res=(1920, 1080))


def _acquire_render_lock(max_wait=1800.0):
    t0 = time.time()
    while True:
        try:
            os.mkdir(RENDER_LOCK)
            return True
        except FileExistsError:
            if time.time() - t0 > max_wait:
                print("PREVIEW: lacatul de randare e ocupat de %.0f s, renunt" % max_wait)
                return False
            print("PREVIEW: astept lacatul de randare ...")
            time.sleep(20.0)


def _release_render_lock():
    try:
        os.rmdir(RENDER_LOCK)
    except OSError:
        pass


def _engine_id():
    items = [e.identifier for e in
             bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    for k in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        if k in items:
            return k
    return items[0]


def _preview_material(name, rgb):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
        bsdf.inputs["Roughness"].default_value = 0.85
    return mat


def _preview_seat():
    """Scaunul gri al foilor (NU se exporta: se face dupa export)."""
    old = bpy.data.objects.get("PreviewSeat")
    if old is not None:
        return old
    b = Builder()
    soft_loft(b, [(-0.24, 0.31, 0.28, 0.0, -0.06), (-0.02, 0.31, 0.28, 0.0, -0.06),
                  (0.0, 0.29, 0.26, 0.0, -0.06)], MARBLE_GREY, segments=24, n=5.0)
    # spatarul pana sub umeri (0.46), ca in foi: umerii si bratele se vad
    soft_loft(b, [(-0.24, 0.31, 0.085, 0.0, -0.285), (0.36, 0.31, 0.085, 0.0, -0.285),
                  (0.43, 0.29, 0.075, 0.0, -0.29), (0.46, 0.22, 0.05, 0.0, -0.295)],
              MARBLE_GREY, segments=24, n=5.0)
    obj = b.to_object("PreviewSeat")
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.materials.append(_preview_material("PreviewSeatMat", (0.30, 0.30, 0.30)))
    return obj


def _setup_preview_scene():
    scene = bpy.context.scene
    scene.render.engine = _engine_id()
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "None"
    except Exception:
        pass
    try:
        scene.eevee.taa_render_samples = 32
    except Exception:
        pass
    world = scene.world or bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.60, 0.60, 0.60, 1.0)
        bg.inputs[1].default_value = 1.0
    sun = bpy.data.objects.get("PreviewSunV2")
    if sun is None:
        data = bpy.data.lights.new("PreviewSunV2", type="SUN")
        sun = bpy.data.objects.new("PreviewSunV2", data)
        scene.collection.objects.link(sun)
    sun.data.energy = 2.2
    sun.data.angle = math.radians(12.0)
    sun.data.use_shadow = True
    # Materialul de atlas din dio_lib citeste paleta cu "Closest"; pe o sfera
    # neteda, interpolarea UV-ului printre texelii slotului deseneaza INELE care
    # arata a fatete (masurat: aceeasi bila cu "Linear" e neteda). Doar in
    # randarea de control, dupa export; GLB-ul nu poarta imaginea.
    mat = bpy.data.materials.get("PaletteAtlas")
    if mat is not None and mat.node_tree is not None:
        for nd in mat.node_tree.nodes:
            if nd.type == "TEX_IMAGE":
                nd.interpolation = "Linear"
    try:
        sun.data.specular_factor = 0.15
    except Exception:
        pass
    d = Vector((-0.35, -0.25, 1.0)).normalized()      # de sus, din stanga-spate
    sun.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    scene.render.film_transparent = False
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    return scene


def _camera(name, ortho=False):
    cam = bpy.data.objects.get(name)
    if cam is None:
        data = bpy.data.cameras.new(name)
        cam = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(cam)
    cam.data.type = "ORTHO" if ortho else "PERSP"
    cam.data.sensor_fit = "AUTO"
    cam.data.sensor_width = 36.0
    cam.data.clip_end = 200.0
    return cam


def _aim(cam, eye, target):
    eye, target = Vector(eye), Vector(target)
    cam.location = eye
    cam.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()


def _render(scene, cam, path, res):
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def _orbit(target, az, el, dist):
    a, e = math.radians(az), math.radians(el)
    return Vector(target) + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e),
                                    math.sin(e))) * dist


def _gamecam(scene, objs, path):
    """Camera de cursa: 12.5 m in spate, 10 m sus, FOV vertical 68°, privind
    spre un punct la 5 m in fata. Randeaza DOAR decupajul din jurul soferului
    (la rezolutia cadrului 1920x1080) si il mareste cu pixeli intregi."""
    from bpy_extras.object_utils import world_to_camera_view
    import numpy as np
    g = GAMECAM
    cam = _camera("PreviewGameCam")
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 24.0
    cam.data.lens = 12.0 / math.tan(math.radians(g["fov"]) * 0.5)
    _aim(cam, (0.0, -g["back"], g["up"]), (0.0, g["look_ahead"], g["look_dz"]))
    W, H = g["res"]
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.camera = cam
    bpy.context.view_layer.update()
    xs, ys = [], []
    for o in objs:
        for c in o.bound_box:
            p = world_to_camera_view(scene, cam, o.matrix_world @ Vector(c))
            xs.append(p.x * W)
            ys.append(p.y * H)
    fig_h = max(ys) - min(ys)
    cx, cy = (min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5
    side = max(max(xs) - min(xs), fig_h) * 1.9
    x0, x1 = max(cx - side / 2, 0), min(cx + side / 2, W)
    y0, y1 = max(cy - side / 2, 0), min(cy + side / 2, H)
    r = scene.render
    r.use_border, r.use_crop_to_border = True, True
    r.border_min_x, r.border_max_x = x0 / W, x1 / W
    r.border_min_y, r.border_max_y = y0 / H, y1 / H
    tmp = path.replace(".png", "_raw.png")
    _render(scene, cam, tmp, (W, H))
    r.use_border, r.use_crop_to_border = False, False
    img = bpy.data.images.load(tmp, check_existing=False)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    k = max(1, int(round(560.0 / max(h, 1))))
    big = np.repeat(np.repeat(px, k, axis=0), k, axis=1)
    out = bpy.data.images.new("gamecam_big", w * k, h * k, alpha=True)
    out.pixels = big.ravel().tolist()
    out.filepath_raw = path
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(img)
    bpy.data.images.remove(out)
    try:
        os.remove(tmp)
    except OSError:
        pass
    print("GAMECAM: soferul are %.0f px inaltime in cadrul %dx%d (decupaj %dx%d, marit x%d)"
          % (fig_h, W, H, w, h, k))


def _bounds_of(objs):
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for corner in o.bound_box:
            p = o.matrix_world @ Vector(corner)
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    return lo, hi


def _frame(scene, cam, objs, az, el, res, fill):
    """Camera pe orbita (az, el) in jurul figurii, la distanta la care cutia ei
    ocupa `fill` din latura limitativa a cadrului, apoi centrata cu shift."""
    from bpy_extras.object_utils import world_to_camera_view
    lo, hi = _bounds_of(objs)
    center = (lo + hi) * 0.5
    # varfurile reale (nu colturile cutiei: in perspectiva cutia umfla cadrul)
    corners = []
    for o in objs:
        mw = o.matrix_world
        corners += [mw @ v.co for v in o.data.vertices]
    scene.render.resolution_x, scene.render.resolution_y = res
    cam.data.shift_x = cam.data.shift_y = 0.0
    dist = 3.5
    for _ in range(5):
        _aim(cam, _orbit(center, az, el, dist), center)
        bpy.context.view_layer.update()
        ps = [world_to_camera_view(scene, cam, c) for c in corners]
        xs, ys = [p.x for p in ps], [p.y for p in ps]
        k = max((max(xs) - min(xs)) / fill, (max(ys) - min(ys)) / fill)
        dist *= k
    _aim(cam, _orbit(center, az, el, dist), center)
    bpy.context.view_layer.update()
    ps = [world_to_camera_view(scene, cam, c) for c in corners]
    cx = (min(p.x for p in ps) + max(p.x for p in ps)) * 0.5
    cy = (min(p.y for p in ps) + max(p.y for p in ps)) * 0.5
    big = float(max(res))
    cam.data.shift_x = (cx - 0.5) * res[0] / big
    cam.data.shift_y = (cy - 0.5) * res[1] / big


def preview_driver_v2(objs, sid, front_side=1):
    """Randari pentru plansa (vezi compare_driver_concept.py), in
    snapshots/soferi_v2/<sid>_{back34,front34,side,back,gamecam}.png.
    Ia lacatul comun de randare si il elibereaza mereu."""
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    if not _acquire_render_lock():
        return
    try:
        scene = _setup_preview_scene()
        seat = _preview_seat()
        keep = set(objs) | {seat}
        for o in bpy.data.objects:
            if o.type == "MESH" and o not in keep:
                o.hide_render = True
            if o.type == "LIGHT" and o.name != "PreviewSunV2":
                o.hide_render = True
        for o in keep:
            # EEVEE: umbra soarelui pe poligonul rar si netezit (terminator).
            o.shadow_terminator_normal_offset = 0.02
            o.shadow_terminator_geometry_offset = 0.6
        # Incadrare: figura umple panoul cam cat in foaie (FILL din latura
        # limitativa), centrata; aceeasi regula pentru toti soferii.
        cam = _camera("PreviewCamV2")
        cam.data.lens = 50.0
        _frame(scene, cam, objs + [seat], -52.0, 30.0, (720, 1000), 0.95)
        _render(scene, cam, os.path.join(PREVIEW_DIR, "%s_back34.png" % sid), (720, 1000))
        az = 70.0 if front_side >= 0 else 110.0
        _frame(scene, cam, objs + [seat], az, 8.0, (640, 600), 0.94)
        _render(scene, cam, os.path.join(PREVIEW_DIR, "%s_front34.png" % sid), (640, 600))
        cam.data.shift_x = cam.data.shift_y = 0.0
        lo, hi = _bounds_of(objs)
        c = (lo + hi) * 0.5
        oc = _camera("PreviewOrthoV2", ortho=True)
        ext = hi - lo
        # lateral si spate la ACEEASI scara (inaltimea figurii / 0.92)
        oc.data.ortho_scale = max(ext.z, max(ext.x, ext.y) * 720.0 / 560.0) / 0.92
        _aim(oc, (lo.x - 8.0, c.y, c.z), (0.0, c.y, c.z))
        _render(scene, oc, os.path.join(PREVIEW_DIR, "%s_side.png" % sid), (560, 720))
        _aim(oc, (c.x, lo.y - 8.0, c.z), (c.x, 0.0, c.z))
        _render(scene, oc, os.path.join(PREVIEW_DIR, "%s_back.png" % sid), (560, 720))
        _gamecam(scene, objs, os.path.join(PREVIEW_DIR, "%s_gamecam.png" % sid))
        print("PREVIEW: %s/%s_*.png" % (PREVIEW_DIR, sid))
    finally:
        _release_render_lock()
