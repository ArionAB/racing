"""Rezolva HEL_R (raza elicei) pentru templul vertical din zona F a Angkorului.

    python -I tools/angkor_serp_solve.py [--total <metri>]

De ce exista: traseul se esantioneaza la pas fix de 12 m, iar decorul din aval (zonele G si H) e
asezat pe punctele de control. Daca lungimea poligonului se schimba cu altceva decat un multiplu
EXACT de 12 m, toate punctele de control de dupa templu aluneca si decorul scris de mana odata cu
ele. Deci dupa orice schimbare de forma in F (HEL_SWEEP, HEL_STEP, intrarea, iesirea) se re-rezolva
HEL_R ca lungimea sa ramana aceeasi — sau sa creasca cu inca 12 m (atunci `remap_idx` din generator
se adapteaza singur: numara punctele de control noi).

Fara argument tinteste lungimea de acum (verificare: trebuie sa intoarca HEL_R din generator).
Cu `--total` cauta in HEL_R +- 3 m; lungimea creste cu ~5,83 m pe metru de raza, deci un pas de
12 m e ~2,06 m de raza.

(Numele fisierului e al primei variante a lui F, serpentina plata, pentru care rezolva SERP_D.)
"""
import contextlib
import io
import os
import re
import sys

GEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "gen_angkor_route.py")
SRC = open(GEN, encoding="utf-8").read().split("pts = fillet_loop(WPTS)")[0]


def total_for(r):
    src = SRC if r is None else re.sub(r"^HEL_R = .*$", "HEL_R = %r" % r, SRC, count=1, flags=re.M)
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
    warn = [l for l in buf.getvalue().splitlines() if "ATENTIE" in l]
    return total, ns["HEL_R"], warn


def main():
    now, r_now, _ = total_for(None)
    target = now
    if "--total" in sys.argv:
        target = float(sys.argv[sys.argv.index("--total") + 1])
    print("acum: HEL_R = %r, poligon %.6f m; tinta %.6f m" % (r_now, now, target))
    lo, hi = r_now - 3.0, r_now + 3.0
    f = lambda r: total_for(r)[0] - target
    flo, fhi = f(lo), f(hi)
    if flo * fhi > 0:
        print("tinta nu e intre HEL_R - 3 si HEL_R + 3 (%.3f .. %.3f m)" % (flo + target, fhi + target))
        return 1
    for _ in range(200):
        mid = (lo + hi) / 2
        fm = f(mid)
        if flo * fm <= 0:
            hi, fhi = mid, fm
        else:
            lo, flo = mid, fm
    r = (lo + hi) / 2
    total, _, warn = total_for(r)
    print("HEL_R = %r  -> poligon %.9f m (abatere %.2e m)" % (r, total, total - target))
    for w in warn:
        print("  ATENTIE:", w)
    if abs(total - target) > 1e-6:
        print("NU a convers: lungimea e discontinua")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
