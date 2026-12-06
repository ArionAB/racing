"""Rezolva SERP_D (decalajul diagonalei de intrare) pentru serpentina din zona F a Angkorului.

    python -I tools/angkor_serp_solve.py [--total <metri>]

De ce exista: traseul se esantioneaza la pas fix de 12 m, iar decorul din aval (zonele G si H) e
asezat pe punctele de control. Daca lungimea poligonului se schimba cu altceva decat un multiplu
EXACT de 12 m, toate punctele de control de dupa serpentina aluneca si decorul scris de mana odata
cu ele. Deci dupa orice schimbare de forma (SERP_XW, SERP_PHI, SERP_R*) se re-rezolva SERP_D ca
lungimea sa ramana aceeasi — sau sa creasca cu inca 12 m, si atunci se adauga o treapta in
`remap_idx`.

Fara argument tinteste lungimea de acum (verificare: trebuie sa intoarca SERP_D din generator).

Capcana gasita la prima rezolvare: `fillet_loop` esantioneaza arcele din 15 in 15 grade, deci un
viraj care e multiplu exact de 15 grade face lungimea DISCONTINUA in SERP_D (zgomotul de virgula
mobila decide cate esantioane are arcul) si bisectia nu converge. De aceea SERP_PHI e 58, nu 60.
"""
import contextlib
import io
import os
import re
import sys

GEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "gen_angkor_route.py")
SRC = open(GEN, encoding="utf-8").read().split("pts = fillet_loop(WPTS)")[0]


def total_for(d):
    src = SRC if d is None else re.sub(r"^SERP_D = .*$", "SERP_D = %r" % d, SRC, count=1, flags=re.M)
    ns = {"__name__": "angkor_serp_solve", "__file__": GEN}
    argv, sys.argv = sys.argv, [GEN]
    buf = io.StringIO()
    try:
        with contextlib.redirect_stdout(buf):
            exec(compile(src, GEN, "exec"), ns)
            pts = ns["fillet_loop"](ns["WPTS"])
            total = ns["assign_elev"](pts, ns["WPTS"])[2]
    finally:
        sys.argv = argv
    warn = [l for l in buf.getvalue().splitlines() if "F serp" in l or "F colt piata" in l]
    return total, ns["SERP_D"], warn


def main():
    now, d_now, _ = total_for(None)
    target = now
    if "--total" in sys.argv:
        target = float(sys.argv[sys.argv.index("--total") + 1])
    print("acum: SERP_D = %r, poligon %.6f m; tinta %.6f m" % (d_now, now, target))
    lo, hi = d_now - 12.0, d_now + 12.0
    f = lambda d: total_for(d)[0] - target
    flo, fhi = f(lo), f(hi)
    if flo * fhi > 0:
        print("tinta nu e intre SERP_D - 12 si SERP_D + 12 (%.3f .. %.3f m)" % (flo + target, fhi + target))
        return 1
    for _ in range(200):
        mid = (lo + hi) / 2
        fm = f(mid)
        if flo * fm <= 0:
            hi, fhi = mid, fm
        else:
            lo, flo = mid, fm
    d = (lo + hi) / 2
    total, _, warn = total_for(d)
    print("SERP_D = %r  -> poligon %.9f m (abatere %.2e m)" % (d, total, total - target))
    for w in warn:
        print("  ATENTIE:", w)
    if abs(total - target) > 1e-6:
        print("NU a convers: lungimea e discontinua (viraj multiplu de 15 grade?)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
