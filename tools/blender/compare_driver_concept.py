"""Plansa de comparatie pentru soferii v2: foaia de concept SUS, randarile
noastre JOS, in aceeasi asezare ca foaia (3/4 din spate mare in stanga, 3/4 din
fata sus-dreapta, lateral jos-mijloc, spate jos-dreapta). Python de sistem
(PIL), dupa un build care a scris snapshots/soferi_v2/<id>_*.png.

    python tools/blender/compare_driver_concept.py luchador concept_mexico_luchador.png

Iese snapshots/soferi_v2/<id>_vs_concept.png. Lateralul si spatele nostru sunt
ortografice la ACEEASI scara (2.15 m pe inaltimea cadrului); ale foii nu sunt
garantat la aceeasi scara.
"""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SNAP = os.path.join(ROOT, "snapshots", "soferi_v2")
SHEETS = os.path.join(ROOT, "docs", "asset_briefs", "img", "drivers")
W, H = 1536, 1024
BG = (206, 206, 206)

# (vederea, cutia (x, y, latime, inaltime) in cadrul de 1536x1024 al foii)
LAYOUT = [
    ("back34", (20, 0, 720, 1000)),
    ("front34", (880, 0, 560, 525)),
    ("side", (700, 505, 400, 514)),
    ("back", (1130, 505, 400, 514)),
]


def fit(im, box):
    x, y, w, h = box
    k = min(w / im.width, h / im.height)
    im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
    return im, (x + (w - im.width) // 2, y + (h - im.height) // 2)


def main(sid, concept):
    ref = Image.open(os.path.join(SHEETS, concept)).convert("RGB").resize((W, H), Image.LANCZOS)
    ours = Image.new("RGB", (W, H), BG)
    for view, box in LAYOUT:
        path = os.path.join(SNAP, "%s_%s.png" % (sid, view))
        if not os.path.exists(path):
            print("lipseste", path)
            continue
        im, at = fit(Image.open(path).convert("RGB"), box)
        ours.paste(im, at)
    sheet = Image.new("RGB", (W, 2 * H + 8), (40, 40, 40))
    sheet.paste(ref, (0, 0))
    sheet.paste(ours, (0, H + 8))
    d = ImageDraw.Draw(sheet)
    d.text((8, 8), "CONCEPT", fill=(20, 20, 20))
    d.text((8, H + 16), "BUILD %s" % sid, fill=(20, 20, 20))
    out = os.path.join(SNAP, "%s_vs_concept.png" % sid)
    sheet.save(out)
    print(out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
