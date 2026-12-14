"""Generatorul artei de meniu "postcard" (dec 2026): iconite SVG, texturi de
hartie si fundalul. Ruleaza din radacina proiectului:

    python tools/gen_menu_art.py

Scrie in assets/ui/menu/. Totul e desenat aici, din cod (fara imagini de
provenienta neclara, ca la CarThumbs / #714). Exceptia e `hero.jpg`, decupata
din macheta dezvoltatorului (docs/ui_redesign/), nu de aici.

Dupa rulare: `--headless --import` (sau deschide editorul), apoi comite PNG/SVG
IMPREUNA cu `.import`-urile lor.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "menu")

INK = "#0b2b2d"
RUST = "#c9431a"
RUST_DARK = "#9c3212"
GOLD = "#f2b51f"
GOLD_LIGHT = "#ffd760"
GOLD_DARK = "#c4860f"
WOOD = "#7a4426"
WOOD_DARK = "#5a2f19"
CREAM = "#f6dcb4"
SAGE = "#6f8f7f"


def svg(name, body, w=128, h=128):
    path = os.path.join(OUT, name + ".svg")
    with open(path, "w", encoding="utf-8") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
                f'viewBox="0 0 {w} {h}">\n{body}\n</svg>\n')


def pts(points):
    return " ".join(f"{x:.2f},{y:.2f}" for x, y in points)


# --------------------------------------------------------------- iconite

def flag():
    """Steag in carouri, fluturat, pe catarg — ca pe butoanele machetei."""
    cols, rows = 5, 4
    x0, x1, y0, y1 = 30.0, 120.0, 14.0, 70.0

    def warp(u, v):
        x = x0 + (x1 - x0) * u
        y = y0 + (y1 - y0) * v + 9.0 * math.sin(u * math.pi * 1.6) - 6.0 * u
        # inclinat ca pe macheta: steagul urca spre dreapta
        return x, y + 4.0

    cells = []
    for i in range(cols):
        for j in range(rows):
            if (i + j) % 2:
                continue
            quad = []
            for (u, v) in [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]:
                quad.append(warp(u / cols, v / rows))
            # muchii curbe: puncte intermediare pe sus/jos
            poly = []
            for k in range(5):
                poly.append(warp((i + k / 4) / cols, j / rows))
            for k in range(5):
                poly.append(warp((i + 1 - k / 4) / cols, (j + 1) / rows))
            cells.append(f'<polygon points="{pts(poly)}" fill="{INK}"/>')
    outline = [warp(k / 20, 0) for k in range(21)] + [warp(1 - k / 20, 1) for k in range(21)]
    body = (f'<polygon points="{pts(outline)}" fill="none" stroke="{INK}" stroke-width="4" '
            f'stroke-linejoin="round"/>\n' + "\n".join(cells) +
            f'\n<line x1="31" y1="16" x2="14" y2="120" stroke="{INK}" stroke-width="9" '
            f'stroke-linecap="round"/>')
    svg("flag", body)


def arrows():
    a = (f'<g fill="none" stroke="{INK}" stroke-width="17" stroke-linecap="round" '
         f'stroke-linejoin="round"><line x1="14" y1="64" x2="106" y2="64"/>'
         f'<polyline points="70,26 108,64 70,102"/></g>')
    svg("arrow_right", a)
    b = (f'<g fill="none" stroke="{INK}" stroke-width="15" stroke-linecap="round" '
         f'stroke-linejoin="round"><line x1="20" y1="64" x2="112" y2="64"/>'
         f'<polyline points="58,26 20,64 58,102"/></g>')
    svg("arrow_left", b)
    c = (f'<polyline points="80,22 40,64 80,106" fill="none" stroke="{INK}" '
         f'stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>')
    svg("chevron_left", c)
    d = (f'<polyline points="48,22 88,64 48,106" fill="none" stroke="{INK}" '
         f'stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>')
    svg("chevron_right", d)


def trophy():
    """Cupa low-poly aurie pe soclu de lemn. Emblema se pune peste, din cod
    (cerc in culoarea cupei + simbolul ei), la (64, 50) raza 21 in 128x128."""
    body = []
    # toarte
    body.append(f'<path d="M30,30 C6,30 8,66 38,70" fill="none" stroke="{GOLD_DARK}" stroke-width="9"/>')
    body.append(f'<path d="M98,30 C122,30 120,66 90,70" fill="none" stroke="{GOLD_DARK}" stroke-width="9"/>')
    body.append(f'<path d="M30,30 C10,31 12,63 38,67" fill="none" stroke="{GOLD}" stroke-width="5"/>')
    body.append(f'<path d="M98,30 C118,31 116,63 90,67" fill="none" stroke="{GOLD}" stroke-width="5"/>')
    # cupa: fatete
    body.append(f'<polygon points="26,18 64,18 64,84 44,76 32,58" fill="{GOLD_LIGHT}"/>')
    body.append(f'<polygon points="64,18 102,18 96,58 84,76 64,84" fill="{GOLD}"/>')
    body.append(f'<polygon points="84,22 102,18 96,58 84,76" fill="{GOLD_DARK}"/>')
    body.append(f'<polygon points="24,14 104,14 102,22 26,22" fill="{GOLD_DARK}"/>')
    body.append(f'<polygon points="24,14 64,14 64,22 26,22" fill="{GOLD}"/>')
    # picior
    body.append(f'<polygon points="56,82 72,82 70,96 58,96" fill="{GOLD_DARK}"/>')
    body.append(f'<polygon points="56,82 64,82 64,96 58,96" fill="{GOLD}"/>')
    body.append(f'<polygon points="44,96 84,96 88,104 40,104" fill="{GOLD_DARK}"/>')
    body.append(f'<polygon points="44,96 64,96 64,104 40,104" fill="{GOLD_LIGHT}"/>')
    # soclu de lemn
    body.append(f'<ellipse cx="64" cy="112" rx="34" ry="9" fill="{WOOD_DARK}"/>')
    body.append(f'<rect x="30" y="104" width="68" height="9" fill="{WOOD}"/>')
    body.append(f'<ellipse cx="64" cy="104" rx="34" ry="7" fill="#9a5a34"/>')
    # cercul emblemei (umplut din cod in culoarea cupei)
    body.append(f'<circle cx="64" cy="48" r="23" fill="{GOLD_DARK}"/>')
    svg("trophy", "\n".join(body))
    # Varianta pentru butonul WORLD CUP din meniul principal: emblema rosie cu
    # pagoda, ca in macheta.
    emb = pagoda_body(CREAM)
    menu = body[:-1] + [f'<circle cx="64" cy="48" r="23" fill="{RUST}"/>',
                        f'<g transform="translate(64,48) scale(0.30) translate(-64,-62)">{emb}</g>']
    svg("trophy_menu", "\n".join(menu))


def pagoda_body(color):
    b = []
    roofs = [(64, 30, 22, 9), (64, 52, 30, 10), (64, 76, 38, 11)]
    b.append(f'<polygon points="62,14 66,14 65,24 63,24" fill="{color}"/>')
    for (cx, y, hw, h) in roofs:
        b.append(f'<path d="M{cx-hw-6},{y+h} Q{cx-hw+4},{y+h-3} {cx-hw+8},{y} L{cx+hw-8},{y} '
                 f'Q{cx+hw-4},{y+h-3} {cx+hw+6},{y+h} Z" fill="{color}"/>')
        b.append(f'<rect x="{cx-hw+10}" y="{y+h}" width="{2*hw-20}" height="{12 if y < 70 else 14}" fill="{color}"/>')
    b.append(f'<rect x="20" y="104" width="88" height="6" rx="2" fill="{color}"/>')
    return "\n".join(b)


def pagoda(color, name, ring=False, waves=False):
    """Pagoda in trei acoperisuri. Folosita ca emblema (cupa Asiei) si ca
    stampila (titlul, pasaportul)."""
    inner = pagoda_body(color)
    if not ring:
        svg(name, inner)
        return
    g = (f'<circle cx="64" cy="64" r="58" fill="none" stroke="{color}" stroke-width="5"/>'
         f'<circle cx="64" cy="64" r="50" fill="none" stroke="{color}" stroke-width="2"/>'
         f'<g transform="translate(64,62) scale(0.62) translate(-64,-64)">{inner}</g>')
    if waves:
        for k in range(3):
            y = 98 + k * 9
            g += (f'<path d="M-8,{y} q8,-6 16,0 t16,0 t16,0 t16,0 t16,0" fill="none" '
                  f'stroke="{color}" stroke-width="3.5" stroke-linecap="round"/>')
    svg(name, g, 128, 128)


def emblems():
    """Emblemele cupelor, ALBE: se tintuiesc din cod (crem pe cupa, ruginiu pe
    stampila placutei)."""
    pagoda("#ffffff", "emblem_asia")
    # Europa: turn de castel
    e = (f'<g fill="#ffffff"><rect x="34" y="44" width="60" height="64"/>'
         f'<rect x="30" y="30" width="12" height="18"/><rect x="50" y="30" width="12" height="18"/>'
         f'<rect x="66" y="30" width="12" height="18"/><rect x="86" y="30" width="12" height="18"/>'
         f'<rect x="28" y="44" width="72" height="8"/><rect x="20" y="104" width="88" height="8" rx="2"/></g>'
         )
    svg("emblem_europe", e)
    # Frontiera: mese la apus
    f_ = (f'<g fill="#ffffff"><circle cx="64" cy="52" r="18"/>'
          f'<polygon points="14,108 22,70 42,70 48,108"/><polygon points="52,108 60,58 76,58 84,108"/>'
          f'<polygon points="86,108 92,80 108,80 116,108"/><rect x="10" y="104" width="108" height="8" rx="2"/></g>')
    svg("emblem_frontier", f_)
    # Minuni: turnuri de templu (Angkor)
    w = [f'<g fill="#ffffff">']
    for (cx, top, hw) in [(64, 16, 16), (34, 40, 12), (94, 40, 12)]:
        w.append(f'<polygon points="{cx},{top} {cx+hw*0.5},{top+18} {cx+hw*0.75},{top+40} '
                 f'{cx+hw},{108} {cx-hw},{108} {cx-hw*0.75},{top+40} {cx-hw*0.5},{top+18}"/>')
    w.append('<rect x="12" y="98" width="104" height="12" rx="2"/></g>')
    svg("emblem_wonders", "\n".join(w))
    # stampile ruginii (titlul, pasaportul)
    pagoda(RUST, "stamp_pagoda", ring=True, waves=True)


def passport():
    b = [f'<g transform="rotate(-8 64 64)">',
         f'<rect x="22" y="14" width="76" height="100" rx="8" fill="{RUST_DARK}"/>',
         f'<rect x="18" y="12" width="76" height="100" rx="8" fill="{RUST}"/>',
         f'<rect x="18" y="12" width="12" height="100" rx="6" fill="{RUST_DARK}" fill-opacity="0.45"/>',
         f'<g fill="none" stroke="{GOLD}" stroke-width="4">',
         f'<circle cx="58" cy="56" r="22"/><ellipse cx="58" cy="56" rx="10" ry="22"/>',
         f'<line x1="36" y1="56" x2="80" y2="56"/><path d="M40,44 Q58,50 76,44"/>'
         f'<path d="M40,68 Q58,62 76,68"/></g>',
         f'<rect x="40" y="88" width="36" height="5" rx="2" fill="{GOLD}"/></g>',
         # pin de harta in colt
         f'<path d="M98,124 C84,104 80,98 80,90 a18,18 0 1 1 36,0 c0,8 -4,14 -18,34 z" '
         f'fill="{RUST}" stroke="{CREAM}" stroke-width="4"/>',
         f'<circle cx="98" cy="90" r="7" fill="{CREAM}"/>']
    svg("passport", "\n".join(b))


def car_shapes():
    # masina din profil (CARS 7/10) — sedan simplu
    car = (f'<g fill="{INK}"><path d="M8,84 L8,66 Q10,58 20,56 L36,54 L50,36 Q54,32 62,32 '
           f'L88,32 Q96,32 100,38 L112,54 Q122,56 122,66 L122,84 Z"/></g>'
           f'<g fill="#f6dcb4"><path d="M54,52 L62,40 L76,40 L76,52 Z"/><path d="M82,52 L82,40 L92,40 '
           f'Q96,40 98,44 L104,52 Z"/></g>'
           f'<g fill="{INK}" stroke="#f6dcb4" stroke-width="5"><circle cx="34" cy="86" r="15"/>'
           f'<circle cx="96" cy="86" r="15"/></g>')
    svg("car", car)
    # garaj: masina + cheie
    cw = (f'<g transform="translate(-4,10) scale(0.78)">{car}</g>'
          f'<g transform="rotate(-40 98 40)"><rect x="92" y="30" width="12" height="62" rx="5" fill="{INK}"/>'
          f'<path d="M98,4 a20,20 0 1 0 0.1,0 z M92,8 L92,24 L104,24 L104,8 z" fill="{INK}" '
          f'fill-rule="evenodd"/></g>')
    svg("car_wrench", cw)


def gear():
    n = 8
    r_out, r_in, r_hole = 58, 44, 18
    p = []
    for i in range(n * 4):
        a = i / (n * 4) * math.tau - math.pi / 2
        r = r_out if (i % 4) in (1, 2) else r_in
        p.append((64 + r * math.cos(a), 64 + r * math.sin(a)))
    d = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in p) + " Z"
    d += f" M{64 + r_hole},64 a{r_hole},{r_hole} 0 1 0 -{2 * r_hole},0 a{r_hole},{r_hole} 0 1 0 {2 * r_hole},0 Z"
    svg("gear", f'<path d="{d}" fill="{INK}" fill-rule="evenodd" stroke="{INK}" stroke-width="4" '
                f'stroke-linejoin="round"/>')


def small_icons():
    svg("clock", f'<circle cx="64" cy="64" r="50" fill="none" stroke="{INK}" stroke-width="12"/>'
                 f'<polyline points="64,30 64,64 88,76" fill="none" stroke="{INK}" stroke-width="12" '
                 f'stroke-linecap="round" stroke-linejoin="round"/>')
    svg("pin", f'<path d="M64,124 C40,92 22,74 22,50 a42,42 0 1 1 84,0 c0,24 -18,42 -42,74 z" '
               f'fill="{GOLD}" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>'
               f'<circle cx="64" cy="50" r="15" fill="{INK}"/>')
    # pinul pistei alese din bara de jos a QUICK RACE: portocaliu, gaura crem
    svg("pin_rust", f'<path d="M64,124 C40,92 22,74 22,50 a42,42 0 1 1 84,0 c0,24 -18,42 -42,74 z" '
                    f'fill="#e5541a" stroke="{RUST_DARK}" stroke-width="4" stroke-linejoin="round"/>'
                    f'<circle cx="64" cy="50" r="16" fill="{CREAM}"/>')
    svg("pin_outline", f'<path d="M64,122 C44,94 28,76 28,52 a36,36 0 1 1 72,0 c0,24 -16,42 -36,70 z" '
                       f'fill="none" stroke="#f6dcb4" stroke-width="8" stroke-linejoin="round"/>'
                       f'<circle cx="64" cy="52" r="12" fill="none" stroke="#f6dcb4" stroke-width="8"/>')
    lines = []
    for k in range(4):
        y = 22 + k * 16
        lines.append(f'<path d="M6,{y} q12,-9 24,0 t24,0 t24,0 t24,0 t24,0" fill="none" '
                     f'stroke="{RUST}" stroke-width="5" stroke-linecap="round"/>')
    svg("waves", "\n".join(lines), 128, 84)
    # semnul in carouri din coltul antetului (doua randuri de paralelograme)
    cells = []
    for row in range(2):
        for col in range(4):
            if (row + col) % 2:
                continue
            x = 8 + col * 28 + row * -10
            y = 8 + row * 22
            cells.append(f'<polygon points="{x+10},{y} {x+38},{y} {x+28},{y+22} {x},{y+22}" fill="{INK}"/>')
    svg("checker_mark", "\n".join(cells), 128, 56)
    svg("lock", f'<path d="M38,58 L38,40 a26,26 0 0 1 52,0 L90,58" fill="none" stroke="{INK}" '
                f'stroke-width="12"/><rect x="24" y="56" width="80" height="62" rx="10" fill="{INK}"/>'
                f'<circle cx="64" cy="82" r="9" fill="#f6dcb4"/><rect x="60" y="84" width="8" height="18" '
                f'rx="3" fill="#f6dcb4"/>')


def medals():
    for name, rim, face, star in [
            ("medal_gold", "#b8820f", "#f5c232", "#fff0a8"),
            ("medal_silver", "#7d8a93", "#c9d3da", "#f4f8fb"),
            ("medal_bronze", "#8c4a1c", "#cf7a3a", "#f4c18f")]:
        s = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = 26 if i % 2 == 0 else 11
            s.append((64 + r * math.cos(a), 66 + r * math.sin(a)))
        svg(name, f'<circle cx="64" cy="66" r="56" fill="{rim}"/>'
                  f'<circle cx="64" cy="66" r="46" fill="{face}"/>'
                  f'<circle cx="64" cy="66" r="40" fill="none" stroke="{rim}" stroke-width="3" '
                  f'stroke-opacity="0.6"/>'
                  f'<polygon points="{pts(s)}" fill="{star}" stroke="{rim}" stroke-width="3" '
                  f'stroke-linejoin="round"/>')


def laurel():
    """Ramura de lauri (stanga); dreapta = aceeasi, oglindita din cod."""
    leaves = []
    for i in range(6):
        t = i / 5
        x = 84 - 52 * math.sin(t * 1.25)
        y = 116 - 98 * t
        ang = -30 - 50 * t
        leaves.append(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="16" ry="7" '
                      f'transform="rotate({ang:.0f} {x:.1f} {y:.1f}) translate(-12 0)" fill="{SAGE}"/>')
        leaves.append(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="15" ry="6" '
                      f'transform="rotate({ang + 100:.0f} {x:.1f} {y:.1f}) translate(12 0)" fill="{SAGE}"/>')
    stem = f'<path d="M86,122 Q30,90 40,12" fill="none" stroke="{SAGE}" stroke-width="4"/>'
    svg("laurel", stem + "\n" + "\n".join(leaves))


def mountains():
    svg("mountains",
        '<polygon points="0,160 40,60 70,100 120,30 170,110 200,70 260,160" fill="#e9c79a"/>'
        '<polygon points="0,160 30,110 60,130 110,70 160,140 210,100 260,160" fill="#dcb483"/>',
        260, 160)


# --------------------------------------------------------------- texturi

def grain(size=128, seed=11):
    """Granulatia hartiei, TILEABILA (perioada = latura), in tonuri de gri in
    jurul lui ~0.97: se inmulteste cu culoarea hartiei (PaperStyleBox, cu
    repetare). Fina si stinsa — dezvoltatorul nu vrea zgomot vizibil."""
    rng = np.random.default_rng(seed)
    n = rng.normal(0, 1, (size, size)).astype(np.float32)
    # blur periodic: pe o tabla 3x3, apoi centrul
    big = np.tile(n, (3, 3))
    im = Image.fromarray(((big * 40) + 128).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    soft = (np.asarray(im).astype(np.float32)[size:2 * size, size:2 * size] - 128) / 40
    fine = rng.normal(0, 1, (size, size)).astype(np.float32)
    v = 247 + soft * 4.0 + fine * 2.0
    Image.fromarray(v.clip(0, 255).astype(np.uint8), "L").save(os.path.join(OUT, "grain.png"))


def background(w=2048, h=1024, seed=7):
    """Fundalul: teal inchis patat (hartie veche), insule de "continente" mai
    deschise si rare, si cateva manunchiuri de valuri fine — harta de calatorie
    a machetei, nu o harta reala."""
    rng = np.random.default_rng(seed)

    def fbm(scale, octaves=5):
        acc = np.zeros((h, w), np.float32)
        amp, tot = 1.0, 0.0
        for o in range(octaves):
            gs = (max(2, int(h / scale * 2 ** o)), max(2, int(w / scale * 2 ** o)))
            g = rng.normal(0, 1, gs).astype(np.float32)
            im = Image.fromarray(((g * 40) + 128).clip(0, 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
            acc += (np.asarray(im).astype(np.float32) - 128) / 40 * amp
            tot += amp
            amp *= 0.55
        return acc / tot

    land = fbm(300, 6)
    mottle = fbm(60, 4)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    base_top = np.array([4, 66, 70], np.float32)
    base_bot = np.array([2, 56, 60], np.float32)
    t = (yy / h)[..., None]
    rgb = base_top * (1 - t) + base_bot * t
    rgb += mottle[..., None] * np.array([3.0, 6.0, 6.0], np.float32)
    v = ((xx / w - 0.5) ** 2 + (yy / h - 0.5) ** 2)
    rgb *= (1 - 0.45 * v)[..., None]
    # continente: doar varfurile zgomotului (rare), margine moale, mai deschise
    landm = np.clip((land - 0.62) * 9, 0, 1)
    landm = np.asarray(Image.fromarray((landm * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(1.5))).astype(np.float32) / 255
    rgb = rgb * (1 - landm[..., None] * 0.55) + landm[..., None] * np.array([30, 104, 104], np.float32) * 0.55
    rgb += (landm * mottle)[..., None] * np.array([3, 6, 6], np.float32)
    # manunchiuri de valuri: 4-6 linii paralele, sinusoidale, subtiri
    ss = 3
    lay = Image.new("L", (w * ss, h * ss), 0)
    d = ImageDraw.Draw(lay)
    groups = [(0.47, 0.03, 0.22, 0.20, -0.35), (0.06, 0.18, 0.16, 0.14, 0.2), (0.62, 0.86, 0.24, 0.12, 0.1),
              (0.88, 0.55, 0.12, 0.10, -0.5), (0.25, 0.92, 0.18, 0.10, -0.2)]
    for (gx, gy, gw, gh, tilt) in groups:
        for k in range(5):
            pts_ = []
            for i in range(80):
                u = i / 79
                x = (gx + u * gw) * w
                y = (gy + k * 0.022 + tilt * u * gh + 0.025 * math.sin(u * math.tau * 1.2 + k * 0.4)) * h
                pts_.append((x * ss, y * ss))
            d.line(pts_, fill=150, width=int(1.6 * ss), joint="curve")
    lay = np.asarray(lay.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
    rgb += lay[..., None] * np.array([70, 130, 125], np.float32)
    rgb += rng.normal(0, 1.4, (h, w, 1)).astype(np.float32)
    Image.fromarray(rgb.clip(0, 255).astype(np.uint8)).save(os.path.join(OUT, "background.jpg"), quality=90)


def main():
    os.makedirs(OUT, exist_ok=True)
    flag()
    arrows()
    trophy()
    emblems()
    passport()
    car_shapes()
    gear()
    small_icons()
    medals()
    laurel()
    mountains()
    background()
    grain()
    print("ok:", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
