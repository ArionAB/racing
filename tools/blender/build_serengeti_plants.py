"""Serengeti — KITUL DE SAVANA, vegetatia (plansa serengeti_assets_v1, randul 8).

  (acaciile-umbrela, acacia-febra si smochinul au plecat in dec 2026 in
   build_serengeti_trees.py: coroana punctata, stilul Kyoto / San Francisco)
  serengeti/plants/euphorbia.glb                candelabru 4 m
  serengeti/plants/baobab.glb                   silueta de 22 m (150+ m)
  serengeti/plants/dead_tree.glb                copac uscat 6 m
  serengeti/plants/flamingo.glb                 flamingo in picioare, 1,2 m
  serengeti/plants/flamingo_wings.glb           flamingo cu aripile desfacute (decolare)

Plafonul de inaltime e DERIVAT, nu ales (brief §2.0): la 20 m de banda
camera vede pana la 12 m, deci coroanele de 7-10 m se vad intregi cand te
apropii. Baobabul de 22 m e doar silueta la 150+ m si nu are voie langa drum.

Rulare:
    D:/Blender/blender.exe --background --factory-startup \
        --python tools/blender/run_build.py -- build_serengeti_plants.py
"""

import math
from mathutils import Matrix, Vector

AO_TREE = dict(samples=16, dist=6.0, gradient="vertical",
               low=0.52, high=1.00, power=0.85, floor=0.22)
AO_BIG = dict(samples=10, dist=14.0, gradient="vertical",
              low=0.50, high=1.00, power=0.8, floor=0.22)
AO_SMALL = dict(samples=20, dist=1.2, gradient="vertical",
                low=0.54, high=1.00, power=0.9, floor=0.24)

BARK = WOOD
BARK_DARK = LOG_DARK
BARK_YELLOW = SAND_LIGHT       # fever tree: scoarta galben-verde
OLIVE = CACTUS_GREEN           # frunzis de acacie (oliv prafuit)
GREEN = TROPICAL_GREEN         # frunzis dens (smochin)
DRY = DRY_VEGETATION
LICHEN = FOAM_WHITE
# Flamingo: slotul 31 e FLAMINGO_PINK (#D2A0BE) in scripts/palette.gd, brief §4.
# ATENTIE la istoric — comentariul de aici a spus multa vreme ca "31 e NEON_PINK
# (Chongqing)", si era FALS: Chongqing a declarat slotul consumat (track.gd:1295)
# dar a folosit RUST_METAL si nu l-a repictat niciodata in atlas. Kitul a fost
# deci exportat pe un slot care in atlas era magenta pur, iar pasarile au iesit
# vermilion patru runde la rand. Culoarea exista abia din septembrie 2026.
FLAMINGO_PINK = 31
BEAK = VOLCANIC_BLACK
LEG = ROCK_DARK


def build_euphorbia():
    """Candelabrul: trunchi scurt si 8 brate care urca in cot, ca un sfesnic.
    Aceeasi reteta ca bratul de saguaro (`sweep` cu dom), la scara si numar
    de africa de est."""
    b = Builder()
    b.taper_sweep([(0, 0, 0.0), (0, 0, 0.9), (0, 0, 1.6)], [0.22, 0.20, 0.17],
                  BARK_DARK, segments=6)
    rnd = _lcg(503)
    for k in range(8):
        a = 2.0 * math.pi * k / 8 + rnd() * 0.3
        d = Vector((math.cos(a), math.sin(a), 0.0))
        r = 0.55 + rnd() * 0.45
        h = 2.6 + rnd() * 1.3
        b.sweep([Vector((0, 0, 1.45)), d * r * 0.7 + Vector((0, 0, 1.75)),
                 d * r + Vector((0, 0, 2.2)), d * r + Vector((0, 0, h))],
                0.11 + rnd() * 0.03, OLIVE, segments=5)
    b.sweep([Vector((0, 0, 1.5)), Vector((0, 0, 3.9))], 0.13, OLIVE, segments=5)
    return b.to_object("Euphorbia")


def build_baobab():
    """Baobabul: silueta de fundal (150+ m), deci doar profilul conteaza — un
    butoi care se ingusteaza brusc si cateva brate scurte, ca niste radacini
    in aer. Fara coroana: in sezonul scurt de ploi abia inmugureste."""
    b = Builder()
    H = 22.0
    b.taper_sweep([(0, 0, 0.0), (0, 0, 3.0), (0, 0, 9.0), (0, 0, 13.0), (0, 0, 15.0)],
                  [3.3, 3.1, 2.6, 1.9, 1.4], LARCH_RUST, segments=9)
    rnd = _lcg(601)
    for k in range(7):
        a = 2.0 * math.pi * k / 7 + rnd() * 0.4
        d = Vector((math.cos(a), math.sin(a), 0.0))
        ln = 3.5 + rnd() * 2.8
        b.taper_sweep([Vector((0, 0, 14.4)), d * (ln * 0.5) + Vector((0, 0, 16.5 + rnd())),
                       d * ln + Vector((0, 0, H - 4.0 + rnd() * 3.5))],
                      [0.9, 0.55, 0.12], LARCH_RUST, segments=5)
        # radacinile de aer de la capat: doua ramurele
        for j in range(2):
            aa = a + (j - 0.5) * 0.7
            dd = Vector((math.cos(aa), math.sin(aa), 0.0))
            base = d * ln + Vector((0, 0, H - 4.0))
            b.taper_sweep([base, base + dd * 1.2 + Vector((0, 0, 1.2))],
                          [0.14, 0.03], LARCH_RUST, segments=4)
    return b.to_object("Baobab")


def build_dead_tree():
    """Copac uscat de 6 m, pe malul raului: trunchi si trei crengi goale."""
    b = Builder()
    b.taper_sweep([(0, 0, 0), (0.1, 0, 2.2), (0.35, 0.1, 4.2)], [0.30, 0.22, 0.12],
                  BARK_DARK, segments=6)
    rnd = _lcg(701)
    for k, (z, ln) in enumerate(((2.0, 2.4), (3.1, 2.9), (4.0, 2.1))):
        a = 2.0 * math.pi * k / 3 + rnd() * 0.5
        d = Vector((math.cos(a), math.sin(a), 0.0))
        base = Vector((0.1 + z * 0.06, 0.0, z))
        b.taper_sweep([base, base + d * (ln * 0.5) + Vector((0, 0, ln * 0.45)),
                       base + d * ln + Vector((0, 0, ln * 0.9))],
                      [0.13, 0.08, 0.02], BARK_DARK, segments=4)
        b.taper_sweep([base + d * (ln * 0.5) + Vector((0, 0, ln * 0.45)),
                       base + d * (ln * 0.55) + Vector((0.4, -0.3, ln * 0.95))],
                      [0.06, 0.01], BARK_DARK, segments=4)
    return b.to_object("Dead_Tree")


def _flamingo(b, wings):
    """Flamingo de 1,2 m: corp-para pe doua picioare-bat, gat in S, cioc negru.
    Roz pe tot corpul; ce il face flamingo e S-ul gatului si picioarele lungi,
    deci alea primesc segmentele."""
    # picioare
    for sx in (-0.06, 0.06):
        b.beam((sx, 0.0, 0.0), (sx * 1.3, 0.02, 0.62), 0.022, LEG)
    # corp
    b.boulder((0.0, 0.0, 0.78), (0.30, 0.52, 0.30), FLAMINGO_PINK, seed=17,
              segments=7, rings=4, deviation=0.06)
    # gat in S, capul in fata (+Y)
    b.taper_sweep([Vector((0, 0.22, 0.82)), Vector((0, 0.32, 1.02)),
                   Vector((0, 0.24, 1.14)), Vector((0, 0.34, 1.22))],
                  [0.06, 0.05, 0.045, 0.05], FLAMINGO_PINK, segments=5)
    b.boulder((0.0, 0.36, 1.23), (0.10, 0.13, 0.09), FLAMINGO_PINK, seed=19,
              segments=6, rings=3, deviation=0.05)
    b.taper_sweep([Vector((0, 0.42, 1.21)), Vector((0, 0.50, 1.14))], [0.028, 0.008],
                  BEAK, segments=4)
    # coada: cateva pene ridicate
    b.box((0.0, -0.28, 0.86), (0.14, 0.12, 0.05), VOLCANIC_BLACK,
          rotation=Matrix.Rotation(math.radians(20.0), 3, "X"))
    if wings:
        for sx in (-1.0, 1.0):
            b.blade([Vector((sx * 0.12, 0.0, 0.86)), Vector((sx * 0.45, 0.05, 1.05)),
                     Vector((sx * 0.80, 0.02, 1.12))],
                    [0.18, 0.22, 0.10], 0.02, FLAMINGO_PINK, up=(0, 0, 1))
            b.box((sx * 0.62, 0.0, 1.10), (0.28, 0.10, 0.02), VOLCANIC_BLACK,
                  rotation=Matrix.Rotation(math.radians(sx * -14.0), 3, "Y"))
    else:
        for sx in (-1.0, 1.0):
            b.box((sx * 0.13, -0.04, 0.82), (0.05, 0.36, 0.16), FLAMINGO_PINK,
                  rotation=Matrix.Rotation(math.radians(sx * 8.0), 3, "Y"))


def build_flamingo(wings):
    b = Builder()
    _flamingo(b, wings)
    return b.to_object("Flamingo_Wings" if wings else "Flamingo")


clear_built()
results = []


def emit(obj, path, ao, origin="base", bevel=0.03):
    st = finish(obj, bevel=bevel, ao=ao, origin=origin)
    _, sz = export_glb([obj], "serengeti/" + path)
    results.append((path, st["tris"], sz / 1024.0))


emit(build_euphorbia(), "plants/euphorbia.glb", AO_SMALL, bevel=0.02)
emit(build_baobab(), "plants/baobab.glb", AO_BIG, bevel=0.08)
emit(build_dead_tree(), "plants/dead_tree.glb", AO_SMALL, bevel=0.02)
emit(build_flamingo(False), "plants/flamingo.glb", AO_SMALL, bevel=0.006)
emit(build_flamingo(True), "plants/flamingo_wings.glb", AO_SMALL, bevel=0.006)

print()
for path, tris, kb in results:
    print("%-42s tris=%6d %8.1f kB" % (path, tris, kb))
print("TOTAL plante: %d tris" % sum(t for _, t, _ in results))
