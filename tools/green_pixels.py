"""Media pixelilor VERZI dintr-o captura: cat de luminoase si de ce nuanta sunt
coroanele pe ecran. Masura cu care s-au potrivit culorile arborilor punctati
(Serengeti, dec 2026) pe coroanele vechi.

    python tools/green_pixels.py inainte.png dupa.png [...]
    python tools/green_pixels.py --hue=40,170 --sat=0.15 captura.png

Verde = nuanta intre --hue (grade, implicit 60..160) si saturatie peste --sat
(implicit 0.25). Pentru frunzis care nu e verde (gri-argintiu, ruginiu) muta
intervalul. Iarba verde din cadru intra si ea in medie: compara aceeasi captura
inainte/dupa, nu cadre diferite.
"""
import colorsys
import sys

from PIL import Image

hue = (60.0, 160.0)
sat = 0.25
files = []
for a in sys.argv[1:]:
    if a.startswith("--hue="):
        lo, hi = a[6:].split(",")
        hue = (float(lo), float(hi))
    elif a.startswith("--sat="):
        sat = float(a[6:])
    else:
        files.append(a)

for p in files:
    im = Image.open(p).convert("RGB")
    w, h = im.size
    px = im.load()
    n = 0
    sr = sg = sb = sv = 0.0
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            r, g, b = px[x, y]
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            if hue[0] / 360.0 <= hh <= hue[1] / 360.0 and ss > sat:
                n += 1
                sr += r
                sg += g
                sb += b
                sv += vv
    tot = (w // 2) * (h // 2)
    name = p.replace("\\", "/").split("/")[-1]
    if n:
        print("%-32s %5.1f%% din cadru  RGB(%3d,%3d,%3d)  V %.2f"
              % (name, 100.0 * n / tot, sr / n, sg / n, sb / n, sv / n))
    else:
        print("%-32s niciun pixel in interval" % name)
