#!/usr/bin/env python3
"""Variantele GLB ascunse prin `visible = false` primesc si metadata de stergere.

  python tools/variants_drop_meta.py scenes/tracks/Track20.tscn [...] [--dry]

Pentru fiecare instanta de scena care are copii directi stinsi prin suprascriere
(bloc al carui corp e EXACT `visible = false`):
  - fara `keep_variants`: scrie/completeaza `metadata/drop_variants = "A,B"` cu
    exact numele stinse (WorldProp._prune_variants le sterge la pornire);
  - cu `keep_variants`: scoate numele stinse din lista (o lista care pastreaza o
    varianta stinsa ar readuce-o pe telefon — Carrara, `Portal_Moss`).
Suprascrierile `visible = false` RAMAN: in editor curatarea nu ruleaza, iar ele
tin scena deschisa la fel. Deci pe desktop nimic nu se schimba, prin constructie.
Idempotent. De ce: pe telefon suprascrierea nu s-a aplicat (12 oct 2026, ziduri
dublate pe Okinawa); un nod sters nu se poate vedea.
"""
import re
import sys


def main() -> int:
    dry = "--dry" in sys.argv
    paths = [a for a in sys.argv[1:] if not a.startswith("--")]
    for path in paths:
        convert(path, dry)
    return 0


def convert(path: str, dry: bool) -> None:
    text = open(path, encoding="utf8", newline="").read()
    nl = "\r\n" if "\r\n" in text else "\n"
    lines = text.split(nl)
    starts = [i for i, l in enumerate(lines) if l.startswith("[")]
    blocks = [(s, starts[k + 1] if k + 1 < len(starts) else len(lines))
              for k, s in enumerate(starts)]

    def node_path(header: str):
        m = re.match(r'\[node name="([^"]+)"', header)
        if not m:
            return None
        pm = re.search(r' parent="([^"]+)"', header)
        if pm is None:
            return ""  # radacina
        name, parent = m.group(1), pm.group(1)
        return name if parent == "." else parent + "/" + name

    inst = {}  # cale -> index bloc
    for bi, (s, _e) in enumerate(blocks):
        h = lines[s]
        if h.startswith("[node ") and " instance=" in h:
            p = node_path(h)
            if p:
                inst[p] = bi
    hidden = {}  # cale instanta -> [nume], in ordinea din fisier
    for s, e in blocks:
        h = lines[s]
        if not h.startswith("[node ") or " instance=" in h or " type=" in h:
            continue
        m = re.match(r'\[node name="([^"]+)" parent="([^"]+)"', h)
        if not m or m.group(2) not in inst:
            continue
        body = [l for l in lines[s + 1:e] if l.strip()]
        if body != ["visible = false"]:
            continue
        hidden.setdefault(m.group(2), [])
        if m.group(1) not in hidden[m.group(2)]:
            hidden[m.group(2)].append(m.group(1))

    edits = {}  # index bloc -> segment nou
    n_drop = n_keep = 0
    for p, names in hidden.items():
        bi = inst[p]
        s, e = blocks[bi]
        seg = lines[s:e]
        keep_i = next((i for i, l in enumerate(seg) if l.startswith("metadata/keep_variants")), -1)
        drop_i = next((i for i, l in enumerate(seg) if l.startswith("metadata/drop_variants")), -1)
        if keep_i >= 0:
            keep = re.findall(r'"([^"]+)"', seg[keep_i])
            new_keep = [k for k in keep if k not in names]
            if not new_keep:
                raise SystemExit("%s: %s ar ramane fara nicio varianta" % (path, p))
            if new_keep != keep:
                seg[keep_i] = "metadata/keep_variants = PackedStringArray(%s)" % ", ".join(
                    '"%s"' % k for k in new_keep)
                n_keep += 1
                print("  %s: keep_variants fara %s" % (p, sorted(set(keep) - set(new_keep))))
            if drop_i < 0:
                edits[bi] = seg
                continue
        old = []
        if drop_i >= 0:
            old = [x.strip() for x in re.sub(r'^metadata/drop_variants = "(.*)"$', r"\1",
                                              seg[drop_i]).split(",") if x.strip()]
        merged = old + [n for n in names if n not in old]
        line = 'metadata/drop_variants = "%s"' % ",".join(merged)
        if drop_i >= 0:
            if seg[drop_i] != line:
                seg[drop_i] = line
                n_drop += 1
        elif keep_i < 0:
            j = len(seg)
            while j > 1 and not seg[j - 1].strip():
                j -= 1
            seg.insert(j, line)
            n_drop += 1
        edits[bi] = seg

    out = lines[:starts[0]] if starts else lines[:]
    for bi, (s, e) in enumerate(blocks):
        out.extend(edits.get(bi, lines[s:e]))
    new = nl.join(out)
    total = sum(len(v) for v in hidden.values())
    print("%s: %d variante stinse pe %d instante; drop_variants scrise %d, keep_variants corectate %d%s"
          % (path, total, len(hidden), n_drop, n_keep, " (dry)" if dry else ""))
    if not dry and new != text:
        open(path, "w", encoding="utf8", newline="").write(new)


if __name__ == "__main__":
    sys.exit(main())
