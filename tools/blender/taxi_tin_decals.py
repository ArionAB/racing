"""Decalurile taxiului „tin": numarul 48 pe capota si pe portbagaj, placuta.

Modelul a iesit din generare cu numarul de pe capota mazgalit (o pata in loc
de „48"), cu o urma pe portbagaj si cu placuta „TAX51". Aici se deseneaza
variantele curate, in SPATIUL MASINII; `build_taxi_tin.py` le proiecteaza pe
textura (vezi `tripo_paint.py`).

Fiecare decal are doua straturi posibile:
  *_wipe.png   masca (alfa) pe care constructorul o umple cu galbenul masurat
               pe caroserie — sterge ce era dedesubt
  *_ink.png    desenul propriu-zis

Coordonate: unitatile sursei (lungimea masinii = 1, fata = -Y, stanga = +X,
sus = +Z). Vederea de sus „adevarata" (fata in sus) are u = -x, v = -y;
vederea din spate are u = -x, v = z. Desenele sunt in proportiile FINALE:
constructorul lateste masina cu WIDEN, deci latimea unui decal in unitatile
sursei e latimea desenata / WIDEN (un cerc ramane cerc pe masina).

Fonturile sunt ale jocului (Barlow, OFL): numarul are aceeasi mana ca UI-ul.

Rulare (Pythonul sistemului, cu Pillow):
    python tools/blender/taxi_tin_decals.py
"""

import json
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "blender", "tripo", "taxi_tin_decals")
FONT_NUM = os.path.join(ROOT, "assets", "fonts", "BarlowSemiCondensed-BlackItalic.ttf")
FONT_PLATE = os.path.join(ROOT, "assets", "fonts", "BarlowCondensed-ExtraBold.ttf")

WIDEN = 1.10            # acelasi ca in build_taxi_tin.py (verificat acolo)
PPU = 6000              # pixeli de decal per unitate a sursei (pe verticala)
INK = (22, 22, 24, 255)
CREAM = (240, 234, 216, 255)

# Dunga in sah: 3 coloane, celule patrate (in proportii finale).
CELL = 0.0160
EDGE = 0.0022


class Sheet:
    """O plansa in vederea (u, v): dreptunghi in unitatile sursei, desen in px."""

    def __init__(self, u_c, v0, v1, half_w_final):
        self.u_c = u_c
        self.v0, self.v1 = v0, v1
        self.half_w = half_w_final
        self.w = int(round(2 * half_w_final * PPU))
        self.h = int(round((v1 - v0) * PPU))
        self.img = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.img)

    def rect(self):
        hw = self.half_w / WIDEN
        return [self.u_c - hw, self.u_c + hw, self.v0, self.v1]

    def px(self, du_final, v):
        """(abatere fata de ax in unitati finale, v) -> pixel."""
        return (self.w / 2 + du_final * PPU, (self.v1 - v) * PPU)

    def ellipse(self, du, v, ru, rv, fill):
        x, y = self.px(du, v)
        self.draw.ellipse([x - ru * PPU, y - rv * PPU, x + ru * PPU, y + rv * PPU], fill=fill)

    def box(self, du0, du1, va, vb, fill):
        x0, y0 = self.px(du0, max(va, vb))
        x1, y1 = self.px(du1, min(va, vb))
        self.draw.rectangle([x0, y0, x1, y1], fill=fill)

    def feather(self, radius_units):
        self.img = self.img.filter(ImageFilter.GaussianBlur(radius_units * PPU))
        self.draw = ImageDraw.Draw(self.img)

    def stripe(self, va, vb):
        """Dunga in sah intre va si vb (pe ax), cu muchii negre."""
        half = 1.5 * CELL + EDGE
        self.box(-half, half, va, vb, INK)
        n = int(round(abs(vb - va) / CELL))
        step = (vb - va) / n
        for r in range(n):
            for c in range(3):
                if (r + c) % 2 == 0:
                    continue
                self.box(-1.5 * CELL + c * CELL, -1.5 * CELL + (c + 1) * CELL,
                         va + r * step, va + (r + 1) * step, CREAM)

    def roundel(self, v, radius, text, upside_down):
        """Disc crem cu inel negru si numarul in mijloc."""
        self.ellipse(0, v, radius, radius, INK)
        inner = radius * 0.915
        self.ellipse(0, v, inner, inner, CREAM)
        # Textul, potrivit dupa semidiagonala cutiei lui in disc.
        probe = ImageFont.truetype(FONT_NUM, 400)
        l, t, r, b = probe.getbbox(text)
        diag = ((r - l) ** 2 + (b - t) ** 2) ** 0.5 / 2
        size = int(400 * (0.80 * inner * PPU) / diag)
        font = ImageFont.truetype(FONT_NUM, size)
        l, t, r, b = font.getbbox(text)
        tile = Image.new("RGBA", (r - l + 8, b - t + 8), (0, 0, 0, 0))
        ImageDraw.Draw(tile).text((4 - l, 4 - t), text, font=font, fill=INK)
        if upside_down:
            tile = tile.rotate(180)
        x, y = self.px(0, v)
        self.img.alpha_composite(tile, (int(x - tile.width / 2), int(y - tile.height / 2)))
        self.draw = ImageDraw.Draw(self.img)

    def save(self, name):
        self.img.save(os.path.join(OUT, name))
        return name


def top_op(sheet, name, kind, sample=None):
    op = {"image": name, "kind": kind, "u_axis": "-x", "v_axis": "-y",
          "rect": sheet.rect(), "normal": ["z", 0.30], "z": [0.14, 0.30]}
    if sample:
        op["sample"] = sample
    return op


def main():
    os.makedirs(OUT, exist_ok=True)
    ops = []

    # --- Capota (fata masinii = v mare). Numarul se citeste din FATA. --------
    u_c = 0.0060
    v_a, v_b = 0.0810, 0.4320          # dunga: de la parbriz la bot
    v_num, r_num = 0.3270, 0.0860
    yellow_bonnet = {"axis": "z", "thr": 0.6, "z": [0.14, 0.30], "x": [-0.105, -0.045], "y": [-0.262, -0.219]}
    s = Sheet(u_c, v_a - 0.01, v_b + 0.012, 0.105)
    s.box(-0.033, 0.033, v_a, v_b, (255, 255, 255, 255))
    s.ellipse(0, v_num, r_num * 1.09, r_num * 1.09, (255, 255, 255, 255))
    s.feather(0.0035)
    ops.append(top_op(s, s.save("bonnet_wipe.png"), "wipe", yellow_bonnet))
    s = Sheet(u_c, v_a - 0.01, v_b + 0.012, 0.105)
    s.stripe(v_a, v_b)
    s.roundel(v_num, r_num, "48", upside_down=True)
    ops.append(top_op(s, s.save("bonnet_ink.png"), "ink"))

    # --- Portbagajul (v negativ). Numarul se citeste din SPATE. --------------
    u_c = 0.0040
    v_a, v_b = -0.4310, -0.2385        # dunga: de la coada la arcul cu firma
    v_num, r_num = -0.3350, 0.0700
    yellow_boot = {"axis": "z", "thr": 0.6, "z": [0.14, 0.30], "x": [-0.105, -0.045], "y": [0.300, 0.362]}
    s = Sheet(u_c, v_a - 0.05, v_b + 0.004, 0.110)
    s.box(-0.033, 0.033, v_a - 0.012, v_b, (255, 255, 255, 255))
    s.ellipse(0, v_num, r_num * 1.07, r_num * 1.07, (255, 255, 255, 255))
    # Urma lasata de generare pe capac, langa coada (u = -x).
    s.ellipse((0.0141 - u_c) * WIDEN, -0.4015, 0.068 * WIDEN, 0.030, (255, 255, 255, 255))
    # Locul emblemei scoase din geometrie.
    s.ellipse(0, -0.4453, 0.034 * WIDEN, 0.030, (255, 255, 255, 255))
    s.feather(0.0035)
    ops.append(top_op(s, s.save("boot_wipe.png"), "wipe", yellow_boot))
    s = Sheet(u_c, v_a - 0.05, v_b + 0.004, 0.110)
    s.stripe(v_a, v_b)
    s.roundel(v_num, r_num, "48", upside_down=False)
    ops.append(top_op(s, s.save("boot_ink.png"), "ink"))

    # --- Spatele: locul emblemei si placuta (u = -x, v = z). -----------------
    yellow_rear = {"axis": "y", "thr": 0.35, "y": [0.38, 0.52], "x": [-0.115, -0.069], "z": [0.180, 0.214]}
    s = Sheet(0.0019, 0.150, 0.240, 0.050)
    s.ellipse(0, 0.195, 0.034 * WIDEN, 0.034, (255, 255, 255, 255))
    s.feather(0.0035)
    ops.append({"image": s.save("tail_wipe.png"), "kind": "wipe", "u_axis": "-x",
                "v_axis": "z", "rect": s.rect(), "normal": ["y", 0.35],
                "y": [0.38, 0.52], "sample": yellow_rear})

    half_w, half_h = 0.0470, 0.0128
    v_c = 0.1444
    s = Sheet(0.0020, v_c - half_h, v_c + half_h, half_w * WIDEN)
    s.box(-half_w * WIDEN, half_w * WIDEN, v_c - half_h, v_c + half_h, CREAM)
    text = "TAXI 48"
    probe = ImageFont.truetype(FONT_PLATE, 400)
    l, t, r, b = probe.getbbox(text)
    size = int(400 * min(0.86 * s.w / (r - l), 0.70 * s.h / (b - t)))
    font = ImageFont.truetype(FONT_PLATE, size)
    l, t, r, b = font.getbbox(text)
    s.draw.text(((s.w - (r - l)) / 2 - l, (s.h - (b - t)) / 2 - t), text, font=font, fill=INK)
    ops.append({"image": s.save("plate_ink.png"), "kind": "ink", "u_axis": "-x",
                "v_axis": "z", "rect": s.rect(), "normal": ["y", 0.50],
                "y": [0.40, 0.52]})

    with open(os.path.join(OUT, "decals.json"), "w", encoding="utf-8") as f:
        json.dump({"widen": WIDEN, "ops": ops}, f, indent=1)
    print("decaluri:", len(ops), "->", OUT)


main()
