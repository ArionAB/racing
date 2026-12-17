"""Vopsit prin proiectie pe textura unui model generat (Tripo & co).

Un model generat vine cu UV-uri automate, in zeci de insule: nu se poate
repara un numar mazgalit desenand direct in textura, fiindca nu stii unde
cade. Aici desenul se face in SPATIUL MASINII (o vedere de sus, din spate...),
iar fiecare texel al fetelor alese isi cauta culoarea prin pozitia lui 3D.

Doua unelte, pe aceleasi tablouri numpy:

  ortho_view(...)   randeaza o vedere ortografica din textura (cu z-buffer),
                    ca sa MASORI unde e ce (coordonatele sunt ale sursei)
  paint_decal(...)  proiecteaza un decal RGBA pe fetele alese, in textura

Ruleaza in Pythonul Blenderului (numpy vine cu el). Fara dependinte.
"""

import numpy as np

AXES = {"x": 0, "y": 1, "z": 2}


def mesh_arrays(me):
    """(P, UV, N): triunghiurile mesh-ului ca tablouri [t,3,3], [t,3,2], [t,3]."""
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    vi = np.empty(nt * 3, dtype=np.int32)
    li = np.empty(nt * 3, dtype=np.int32)
    me.loop_triangles.foreach_get("vertices", vi)
    me.loop_triangles.foreach_get("loops", li)
    co = np.empty(len(me.vertices) * 3, dtype=np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    uv = np.empty(len(me.loops) * 2, dtype=np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    P = co[vi].reshape(nt, 3, 3).astype(np.float64)
    UV = uv[li].reshape(nt, 3, 2).astype(np.float64)
    N = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    ln = np.linalg.norm(N, axis=1, keepdims=True)
    N = N / np.maximum(ln, 1e-20)
    return P, UV, N


def image_pixels(img):
    """Pixelii unei imagini Blender ca [h,w,4] float, randul 0 = JOS (v = 0)."""
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    return px.reshape(h, w, 4)


def _raster(tri2, lo, hi, eps):
    """Pixelii din cutia [lo,hi] aflati in triunghiul 2D + baricentricele lor."""
    x0, y0 = lo
    x1, y1 = hi
    if x1 < x0 or y1 < y0:
        return None
    xs = np.arange(x0, x1 + 1)
    ys = np.arange(y0, y1 + 1)
    gx, gy = np.meshgrid(xs + 0.5, ys + 0.5)
    a, b, c = tri2
    den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(den) < 1e-12:
        return None
    w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
    w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
    w2 = 1.0 - w0 - w1
    m = (w0 >= -eps) & (w1 >= -eps) & (w2 >= -eps)
    if not m.any():
        return None
    iy, ix = np.nonzero(m)
    return ix + x0, iy + y0, w0[m], w1[m], w2[m]


def ortho_view(P, UV, N, tex, u_axis, v_axis, look, res=1024, bounds=None):
    """Vedere ortografica din textura.

    u_axis / v_axis: axa orizontala / verticala a imaginii ("x", "-y", ...).
    look: axa din care privesti ("z" = de sus, "y" = dinspre +Y...): se vad
    fetele cu normala spre privitor, cea mai apropiata castiga.
    Intoarce (imagine [h,w,3] cu randul 0 SUS, (u0, u1, v0, v1) limitele).
    """
    def ax(name):
        s = -1.0 if name.startswith("-") else 1.0
        return AXES[name[-1]], s

    ui, us = ax(u_axis)
    vi, vs = ax(v_axis)
    di, ds = ax(look)
    U = P[:, :, ui] * us
    V = P[:, :, vi] * vs
    D = P[:, :, di] * ds
    facing = N[:, di] * ds > 0.05
    if bounds is None:
        bounds = (U.min(), U.max(), V.min(), V.max())
    u0, u1, v0, v1 = bounds
    scale = res / max(u1 - u0, v1 - v0)
    w = int(np.ceil((u1 - u0) * scale))
    h = int(np.ceil((v1 - v0) * scale))
    out = np.zeros((h, w, 3), dtype=np.float32)
    out[:] = (0.35, 0.35, 0.4)
    zb = np.full((h, w), -1e9)
    th, tw = tex.shape[:2]
    for t in np.nonzero(facing)[0]:
        sx = (U[t] - u0) * scale
        sy = (V[t] - v0) * scale
        lo = (max(int(np.floor(sx.min())), 0), max(int(np.floor(sy.min())), 0))
        hi = (min(int(np.ceil(sx.max())), w - 1), min(int(np.ceil(sy.max())), h - 1))
        r = _raster(np.stack([sx, sy], axis=1), lo, hi, 0.0)
        if r is None:
            continue
        ix, iy, w0, w1, w2 = r
        d = w0 * D[t, 0] + w1 * D[t, 1] + w2 * D[t, 2]
        keep = d > zb[iy, ix]
        if not keep.any():
            continue
        ix, iy, w0, w1, w2, d = ix[keep], iy[keep], w0[keep], w1[keep], w2[keep], d[keep]
        zb[iy, ix] = d
        tu = w0 * UV[t, 0, 0] + w1 * UV[t, 1, 0] + w2 * UV[t, 2, 0]
        tv = w0 * UV[t, 0, 1] + w1 * UV[t, 1, 1] + w2 * UV[t, 2, 1]
        px = np.clip((tu * tw).astype(int), 0, tw - 1)
        py = np.clip((tv * th).astype(int), 0, th - 1)
        out[iy, ix] = tex[py, px, :3]
    return out[::-1], bounds


def _axis(name):
    s = -1.0 if name.startswith("-") else 1.0
    return AXES[name[-1]], s


def texels(P, UV, tex_shape, select, eps=0.02):
    """Pentru fiecare triunghi ales: (ix, iy, pozitii 3D [n,3]) ale texelilor lui."""
    th, tw = tex_shape[:2]
    for t in np.nonzero(select)[0]:
        sx = UV[t, :, 0] * tw
        sy = UV[t, :, 1] * th
        lo = (max(int(np.floor(sx.min())) - 1, 0), max(int(np.floor(sy.min())) - 1, 0))
        hi = (min(int(np.ceil(sx.max())) + 1, tw - 1), min(int(np.ceil(sy.max())) + 1, th - 1))
        r = _raster(np.stack([sx, sy], axis=1), lo, hi, eps)
        if r is None:
            continue
        ix, iy, w0, w1, w2 = r
        pos = w0[:, None] * P[t, 0] + w1[:, None] * P[t, 1] + w2[:, None] * P[t, 2]
        yield ix, iy, pos


def in_box(pos, box):
    """Masca punctelor aflate in limitele date pe axe ({"x": [a, b], ...})."""
    m = np.ones(len(pos), dtype=bool)
    for name, i in AXES.items():
        if name in box:
            m &= (pos[:, i] >= box[name][0]) & (pos[:, i] <= box[name][1])
    return m


def sample_color(P, UV, tex, select, box):
    """Mediana culorii texelilor din `box` (pe fetele alese) + cati au fost."""
    cols = []
    for ix, iy, pos in texels(P, UV, tex.shape, select, eps=0.0):
        m = in_box(pos, box)
        if m.any():
            cols.append(tex[iy[m], ix[m], :3])
    if not cols:
        return None, 0
    cols = np.concatenate(cols)
    return np.median(cols, axis=0), len(cols)


def paint_decal(P, UV, tex, select, decal, u_axis, v_axis, rect, box=None, eps=0.02):
    """Proiecteaza `decal` ([h,w,4], randul 0 SUS) pe triunghiurile `select`.

    rect = (u0, u1, v0, v1): dreptunghiul decalului in spatiul modelului, pe
    axele u_axis / v_axis (stanga-dreapta, jos-sus ale imaginii decalului).
    box: limite 3D pe TEXEL ({"z": [a, b]}), nu pe fata — un model generat are
    triunghiuri de zeci de centimetri pe panourile plate, deci o fata intreaga
    nu sta niciodata „in" zona vopsita.
    Scrie in `tex` ([h,w,4], randul 0 jos) cu amestec dupa alfa. Intoarce
    numarul de texeli atinsi.
    """
    ui, us = _axis(u_axis)
    vi, vs = _axis(v_axis)
    u0, u1, v0, v1 = rect
    dh, dw = decal.shape[:2]
    touched = 0
    for ix, iy, pos in texels(P, UV, tex.shape, select, eps):
        fu = (pos[:, ui] * us - u0) / (u1 - u0)
        fv = (pos[:, vi] * vs - v0) / (v1 - v0)
        ok = (fu >= 0) & (fu <= 1) & (fv >= 0) & (fv <= 1)
        if box:
            ok &= in_box(pos, box)
        if not ok.any():
            continue
        ix, iy, fu, fv = ix[ok], iy[ok], fu[ok], fv[ok]
        # Esantionare biliniara in decal (randul 0 sus => v se rastoarna).
        x = fu * (dw - 1)
        y = (1.0 - fv) * (dh - 1)
        xa = np.floor(x).astype(int)
        ya = np.floor(y).astype(int)
        xb = np.minimum(xa + 1, dw - 1)
        yb = np.minimum(ya + 1, dh - 1)
        fx = (x - xa)[:, None]
        fy = (y - ya)[:, None]
        c = (decal[ya, xa] * (1 - fx) + decal[ya, xb] * fx) * (1 - fy) \
            + (decal[yb, xa] * (1 - fx) + decal[yb, xb] * fx) * fy
        a = c[:, 3:4]
        tex[iy, ix, :3] = tex[iy, ix, :3] * (1 - a) + c[:, :3] * a
        touched += int((a[:, 0] > 0.01).sum())
    return touched


def save_png(arr, path):
    """Scrie [h,w,3|4] float (randul 0 SUS) ca PNG, prin Blender."""
    import bpy
    h, w = arr.shape[:2]
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :arr.shape[2]] = arr
    img = bpy.data.images.new("tmp_view", w, h, alpha=True)
    img.pixels.foreach_set(rgba[::-1].ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)
