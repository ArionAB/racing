# Decorul POI-ului F pe Track24 (Angkor), citit de tools/gen_angkor_route.py.
# Un fisier per POI ca constructorii din gauntlet sa lucreze in paralel fara conflicte
# (docs/track_briefs/angkor_poi_gauntlet.md). Generatorul ramane sursa de adevar: Track24.tscn
# se regenereaza (`python tools/gen_angkor_route.py scenes/tracks/Track24.tscn`), nu se editeaza de mana.
# Fractiile zonei (pe INDEX): 0.498-0.649.
#
# ITEMS: (nume, glb, frac pe INDEX, lateral, yaw[, optiuni])
#   nume     unic pe TOATA pista, prefixat cu litera zonei ("F_...")
#   glb      relativ la res://assets/models/angkor/ ("kit/naga_head.glb") sau cale res:// completa (reuse)
#   lateral  metri la DREAPTA sensului de cursa (negativ = stanga), fata de axa drumului
#   yaw      grade, + = spre STANGA, relativ la directia drumului (-Z al piesei spre inainte la 0)
#   optiuni  dict, toate optionale:
#     "along"      m inainte pe axa fata de frac (negativ = inapoi)
#     "scale"      uniform
#     "y"          cota ABSOLUTA; altfel KIT_Y[nume]; altfel cota drumului + "dy" (implicit -0,3)
#     "dy"         decalaj fata de cota drumului in punctul de pe axa
#     "world"      (x, z) in Godot, absolut: ignora frac/lateral; yaw devine absolut (0 = -Z al piesei spre nord, -Z)
#     "coliziune"  "hull" (implicit in world_prop) / "mesh" / "trunk" / "none"
#     "anchor"     (x, y, z) local = metadata/ancora_sol pentru probe_manual (piese cu originea in aer)
#     "scufundat"  True: infipta prin proiect (probe_manual o iarta daca varful iese din teren)
#     "child"      {"Nod": (x, y, z)}: muta un nod-copil al GLB-ului (tuk_tuk: {"Moto": (0, 0, -1.95)})
# KIT_Y: cotele MASURATE (terenul minim de sub amprenta - 3 cm), din
#   `godot --headless --path . res://tools/ProbeCarraraMontaj.tscn -- --track=16 --decor`.
# FOREST: zone MeshForest (fantome, fara coliziune) — vezi jungla.py; FOREST_GLBS = stem -> glb.

import math
import random

# ---- POI F: piata regala + TEMPLUL VERTICAL (6 dec 2026; pana atunci Terasa Elefantilor, cu coama
# dreapta pe x 112). Drumul: dreapta din piata spre E (z -437), templul rotund cu rampa in spirala (axa la
# x 85,6 / z -410,6, zidul pana la ~37 m de ea), iesirea pe x 112 spre S: causeway-ul din varful templului,
# muchia la z -354 si coborarea pana la z -128. DREAPTA coborarii = vest (piata), STANGA = est (curtea
# palatului). Piesele din generator (macheta templului, balustradele naga, statuile care scuipa foc,
# RegeleLepros) nu se ating.
# Totul e pus cu "world": (x, z) Godot; yaw absolut (0 = -Z spre nord, 90 = spre vest, -90 = spre est).
# Reguli: nimic solid in piata sub coborare (masinile cazute aterizeaza acolo); nimic in templu sau lipit de
# el; nimic pe zbor/aterizare.
rnd = random.Random(498)
ITEMS = []
KIT_Y = {}
OFFS = {}        # nume -> decalaj fata de cota masurata (m)
LOW = {"coliziune": "none"}


def W(nm, glb, x, z, yaw, off=0.0, **opt):
    nm = "F_" + nm
    if off < 0:
        opt["scufundat"] = True
    if off:
        OFFS[nm] = off
    opt["world"] = (round(x, 2), round(z, 2))
    ITEMS.append((nm, glb, 0.55, 0.0, round(yaw, 1), opt))


TIER = "kit/bakheng_terrace_tier.glb"
TOWER = "kit/bakheng_shrine_tower.glb"
WALL = "kit/gallery_relief_wall.glb"
CORNER = "kit/gallery_corner.glb"
COL = "kit/gallery_column.glb"
ROOF = "kit/gallery_roof.glb"
VAULTB = "kit/vault_broken.glb"
RUB = "props/rubble_pile.glb"
BLK = "props/fallen_block.glb"
NUM = "props/numbered_block.glb"
MONK = "animals/monk_standing.glb"
TUK = "vehicles/tuk_tuk.glb"


def seg_dist(px, pz, ax, az, bx, bz):
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz)))
    return math.hypot(px - ax - t * dx, pz - az - t * dz)


# Drumul in F (tools/gen_angkor_route.py: HEL_R, HEL_CX, HEL_CY), in Godot (x, z).
TEMPLE = (85.56, -410.56)     # axa templului vertical
TEMPLE_CLEAR = 46.0           # zidul rotund ajunge la ~37 m de axa, turnurile de pe buza la ~41


def road_dist(x, z):
    """Distanta la axa drumului in F (dreapta din piata + causeway-ul si coborarea pe x 112); templul
    intreg conteaza ca drum: sub 13 m inseamna si „in templu sau lipit de el”."""
    d = min(seg_dist(x, z, 22.0, -437.0, TEMPLE[0], -437.0), seg_dist(x, z, 112.0, TEMPLE[1], 112.0, -128.0))
    return min(d, max(0.0, math.hypot(x - TEMPLE[0], z - TEMPLE[1]) - (TEMPLE_CLEAR - 13.0)))


# 1) Phimeanakas: templu in trepte pe stanga coamei, la ~55 m de axa. 3 etaje, turn central + 4 turnuri de
#    colt. Axa lunga a etajelor merge pe Z (paralela cu drumul). Cotele de la baza vin din masuratoare.
PH = (168.0, -285.0)
PH_Y = 21.95   # @@PHY cota terenului sub etajul 0
cum = 0.0
for k, sc in enumerate((4.0, 3.0, 2.2)):
    ITEMS.append(("F_Phim%d" % k, TIER, 0.55, 0.0, 90.0,
                  {"world": PH, "scale": sc, "y": round(PH_Y + cum, 2), "scufundat": k == 0}))
    cum += 1.528 * sc - 0.06
ITEMS.append(("F_PhimTurn", TOWER, 0.55, 0.0, 90.0, {"world": PH, "scale": 2.0, "y": round(PH_Y + cum, 2)}))
cum2 = 1.528 * 4.0 + 1.528 * 3.0 - 0.12
for k, (dx, dz) in enumerate([(-5.0, -9.0), (-5.0, 9.0), (5.0, -9.0), (5.0, 9.0)]):
    ITEMS.append(("F_PhimCol%d" % k, TOWER, 0.55, 0.0, 90.0,
                  {"world": (PH[0] + dx, PH[1] + dz), "scale": 0.9, "y": round(PH_Y + cum2, 2)}))

# 2) Zidul curtii palatului: placi de relief la 34 m de axa (x 146), relieful spre drum, cu goluri largi.
k = 0
z = -343.0
while z < -222:
    if not (-300 < z < -276 or -252 < z < -238):
        W("CurteZid%d" % k, WALL, 146.0 + rnd.uniform(-0.4, 0.4), z, 90 + rnd.uniform(-4, 4),
          rnd.choice((0.0, 0.0, -0.6, -1.2, -2.0)))
    z += 4.0
    k += 1

# Galerie prabusita in curtea palatului (la 44-52 m de axa) si fragmente izolate.
W("CurteCol0", COL, 158.0, -332.0, 0)
W("CurteCol1", COL, 158.0, -328.0, 0, -1.4)
W("CurteCol2", COL, 158.0, -324.0, 0)
W("CurteCol3", COL, 158.0, -320.0, 0, -2.0)
W("CurteRoof0", ROOF, 158.0, -330.0, 90, 3.4)
W("CurteRoof1", ROOF, 158.0, -322.0, 90, 3.0)
W("CurteCorner", CORNER, 158.0, -312.0, 90, -0.8)
W("CurteVault", VAULTB, 150.0, -262.0, 0, -0.4)
W("CurteFrag0", CORNER, 150.0, -347.0, 20, -1.6)
W("CurteFrag1", WALL, 190.0, -232.0, 90, -1.0)
W("CurteFrag2", WALL, 205.0, -240.0, 0, -1.4)
for k, (x, z, g, sc) in enumerate([(152, -300, RUB, 1.0), (151, -284, BLK, 0.7), (153, -270, RUB, 1.2),
                                   (160, -342, RUB, 1.0), (178, -325, BLK, 0.6), (186, -250, RUB, 1.0),
                                   (176, -258, BLK, 0.5), (143, -318, RUB, 1.0), (196, -300, RUB, 1.3)]):
    W("CurteMol%d" % k, g, x, z, rnd.uniform(0, 360), 0.0, scale=sc, coliziune="none")
for k, (x, z, yw) in enumerate([(150, -292, 90), (150.0, -290.6, 70), (156, -255, -90), (190, -340, 0)]):
    W("CurteCalugar%d" % k, MONK, x, z, yw, 0.0, coliziune="none")

# 3) Piata: blocuri joase, moloz, calugari, tuk-tuk. Tot ce e aproape de drum sau sub coama e `none`.
k = 0
tries = 0
while k < 34 and tries < 400:
    tries += 1
    x = rnd.uniform(46, 100)
    z = rnd.uniform(-424, -228)
    # 13 m de drum (9-11 m latime, balustrade la +0,5 m de margine) si nimic in templu: vezi road_dist.
    if road_dist(x, z) < 13.0 or math.hypot(x - 100, z + 210) < 8.0 or z > -224:
        continue
    g = rnd.choice((RUB, RUB, BLK, BLK, NUM))
    sc = rnd.uniform(0.35, 0.6) if g == BLK else rnd.uniform(0.8, 1.2)
    W("PiataBloc%d" % k, g, x, z, rnd.uniform(0, 360), -0.12 if g == BLK else 0.0, scale=sc, coliziune="none")
    k += 1
for k, (x, z) in enumerate([(84, -302), (68, -262), (60, -386), (88, -350), (76, -414)]):
    if road_dist(x, z) < 13.0:
        continue   # grupul a ramas in templu sau pe drum
    for j in range(2 + k % 2):
        W("Calugar%d_%d" % (k, j), MONK, x + 1.3 * j, z + 0.8 * j * (-1) ** j, rnd.uniform(0, 360), 0.0, coliziune="none")
W("TukTuk0", TUK, 36.0, -416.0, 25)
W("TukTuk1", TUK, 56.0, -270.0, -70)

# 4) Fragmente de incinta la marginea de vest a pietei (x ~ 36-44, la 70+ m de drum): placi, colturi,
#    stalpi, goluri.
k = 0
z = -378.0
while z < -236:
    if not (-340 < z < -320 or -290 < z < -280):
        W("IncintaZid%d" % k, WALL, 40.0 + rnd.uniform(-1, 1), z, -90 + rnd.uniform(-5, 5),
          rnd.choice((0.0, -0.5, -1.2, -0.5, -1.2)))
    z += 4.0
    k += 1
W("IncintaCol0", COL, 44.0, -338.0, 0)
W("IncintaCol1", COL, 44.0, -322.0, 0, -1.6)
W("IncintaCorner0", CORNER, 40.0, -384.0, -90, -0.8)
W("IncintaCorner1", CORNER, 40.0, -230.0, -90, -1.4)
W("IncintaVault", VAULTB, 38.0, -285.0, -90, -0.4)

# @@KITY (teren minim - 0,03, din ProbeCarraraMontaj; Phim* au cota explicita)
BASE = {'F_Phim0': 21.95, 'F_Phim1': 22.34, 'F_Phim2': 22.66, 'F_PhimTurn': 23.24, 'F_PhimCol0': 24.48, 'F_PhimCol1': 22.74, 'F_PhimCol2': 23.89, 'F_PhimCol3': 22.24, 'F_CurteZid0': 30.07, 'F_CurteZid1': 29.56, 'F_CurteZid2': 29.06, 'F_CurteZid3': 28.55, 'F_CurteZid4': 28.07, 'F_CurteZid5': 27.59, 'F_CurteZid6': 27.13, 'F_CurteZid7': 26.68, 'F_CurteZid8': 26.25, 'F_CurteZid9': 25.83, 'F_CurteZid10': 25.42, 'F_CurteZid17': 22.7, 'F_CurteZid18': 22.32, 'F_CurteZid19': 21.95, 'F_CurteZid20': 21.57, 'F_CurteZid21': 21.19, 'F_CurteZid22': 20.82, 'F_CurteZid27': 18.94, 'F_CurteZid28': 18.57, 'F_CurteZid29': 18.19, 'F_CurteZid30': 17.82, 'F_CurteCol0': 28.75, 'F_CurteCol1': 28.3, 'F_CurteCol2': 27.84, 'F_CurteCol3': 27.39, 'F_CurteRoof0': 28.36, 'F_CurteRoof1': 27.45, 'F_CurteCorner': 26.36, 'F_CurteVault': 21.46, 'F_CurteFrag0': 30.38, 'F_CurteFrag1': 17.27, 'F_CurteFrag2': 16.04, 'F_CurteMol0': 25.21, 'F_CurteMol1': 23.63, 'F_CurteMol2': 22.29, 'F_CurteMol3': 29.73, 'F_CurteMol4': 26.45, 'F_CurteMol5': 18.98, 'F_CurteMol6': 20.52, 'F_CurteMol7': 27.06, 'F_CurteMol8': 21.02, 'F_CurteCalugar0': 24.48, 'F_CurteCalugar1': 24.33, 'F_CurteCalugar2': 20.94, 'F_CurteCalugar3': 25.7, 'F_PiataBloc0': 21.38, 'F_PiataBloc1': 24.84, 'F_PiataBloc2': 16.09, 'F_PiataBloc3': 22.38, 'F_PiataBloc4': 28.92, 'F_PiataBloc5': 29.98, 'F_PiataBloc6': 25.35, 'F_PiataBloc7': 29.3, 'F_PiataBloc8': 22.48, 'F_PiataBloc9': 20.56, 'F_PiataBloc10': 32.19, 'F_PiataBloc11': 27.0, 'F_PiataBloc12': 21.17, 'F_PiataBloc13': 31.3, 'F_PiataBloc14': 28.84, 'F_PiataBloc15': 18.23, 'F_PiataBloc16': 28.31, 'F_PiataBloc17': 21.46, 'F_PiataBloc18': 20.24, 'F_PiataBloc19': 24.91, 'F_PiataBloc20': 24.73, 'F_PiataBloc21': 31.56, 'F_PiataBloc22': 27.37, 'F_PiataBloc23': 29.99, 'F_PiataBloc24': 20.56, 'F_PiataBloc25': 27.94, 'F_PiataBloc26': 25.66, 'F_PiataBloc27': 27.78, 'F_PiataBloc28': 23.84, 'F_PiataBloc29': 29.61, 'F_PiataBloc30': 26.39, 'F_PiataBloc31': 24.94, 'F_PiataBloc32': 24.73, 'F_PiataBloc33': 21.95, 'F_Calugar0_0': 25.44, 'F_Calugar0_1': 25.51, 'F_Calugar1_0': 21.61, 'F_Calugar1_1': 21.68, 'F_Calugar1_2': 21.46, 'F_Calugar3_0': 31.46, 'F_Calugar3_1': 31.62, 'F_Calugar3_2': 31.32, 'F_TukTuk0': 13.92, 'F_TukTuk1': 21.94, 'F_IncintaZid0': 15.54, 'F_IncintaZid1': 16.6, 'F_IncintaZid2': 17.15, 'F_IncintaZid3': 18.57, 'F_IncintaZid4': 19.52, 'F_IncintaZid5': 21.01, 'F_IncintaZid6': 23.12, 'F_IncintaZid7': 24.08, 'F_IncintaZid8': 25.55, 'F_IncintaZid9': 25.89, 'F_IncintaZid15': 24.91, 'F_IncintaZid16': 24.5, 'F_IncintaZid17': 24.21, 'F_IncintaZid18': 23.66, 'F_IncintaZid19': 23.44, 'F_IncintaZid20': 23.15, 'F_IncintaZid21': 22.6, 'F_IncintaZid22': 22.39, 'F_IncintaZid25': 21.35, 'F_IncintaZid26': 20.93, 'F_IncintaZid27': 20.58, 'F_IncintaZid28': 20.28, 'F_IncintaZid29': 19.97, 'F_IncintaZid30': 19.74, 'F_IncintaZid31': 19.28, 'F_IncintaZid32': 18.9, 'F_IncintaZid33': 18.51, 'F_IncintaZid34': 18.28, 'F_IncintaZid35': 18.0, 'F_IncintaCol0': 27.06, 'F_IncintaCol1': 25.99, 'F_IncintaCorner0': 14.84, 'F_IncintaCorner1': 16.84, 'F_IncintaVault': 21.08}
for _n, _y in BASE.items():
    KIT_Y[_n] = round(_y + OFFS.get(_n, 0.0), 2)

# Luminis: curtea palatului (platoul de est al coamei) ramane fara copaci inalti, ca Phimeanakas sa se vada
# de pe coama; doar subarboret mic in jurul lui. Piata are deja luminisurile din jungla.py.
FOREST = [
    dict(label='templul vertical', kind='disc', center=TEMPLE, radius=54.0, claim=True),
    dict(label='curtea Phimeanakas', kind='disc', center=(172.0, -285.0), radius=62.0, claim=True),
    dict(label='curtea Phimeanakas subarboret', kind='disc', center=(172.0, -285.0), radius=62.0,
         species=('fern_cluster', 'tropical_shrub'), weights=(0.6, 0.4), spacing=7.0, edge_clear_m=22.0,
         shadow_m=0.0, scale_min=0.9, scale_max=1.4, seed=498),
]
