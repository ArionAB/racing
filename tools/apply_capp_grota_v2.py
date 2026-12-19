"""Aplica grota v2 pe Track13.tscn (vezi tools/gen_capp_grota_v2.gd).

Scoate din F3_Gat peretii vechi din `hall_alcove` (perete, poala, grohotis,
nisele adanci cu lumanarile lor, lespedea-buiandrug) si orice nod `g2*` dintr-o
rulare anterioara, adauga resursele kitului si nodurile generate dupa ultimul
nod al grupului, si muta tortele/focurile listate in `_capp_grota_v2_moves.txt`.
Rulat de doua ori da acelasi fisier (idempotent).

    python tools/apply_capp_grota_v2.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TSCN = ROOT / "scenes/tracks/Track13.tscn"
NODES = ROOT / "tools/_capp_grota_v2_nodes.txt"
MOVES = ROOT / "tools/_capp_grota_v2_moves.txt"
DROPS = ROOT / "tools/_capp_grota_v2_drop.txt"
RESKIN = ROOT / "tools/_capp_grota_v2_reskin.txt"
GROUP = 'parent="DecorManual/F3_Gat"'
# Runda 4: si gura, salile, ocolul. Nodurile g2* din toate se refac la fiecare
# rulare; piesele vechi din ele se scot doar dupa lista generatorului (DROPS).
GROUPS = ("F1_Gura", "F2_Sala1", "F3_Gat", "F4_Sala2", "F5_Ocol")
DROP = ("peretegat", "poalagat", "grohotisgat", "nisaAdanca", "lumanareNisa",
        "buiandrugRoata", "g2")
RES = {
    "bay": "cave_wall_bay", "niche": "cave_wall_niche",
    "vault": "cave_vault_haunch", "boulder_a": "cave_boulder_a",
    "boulder_b": "cave_boulder_b", "boulder_c": "cave_boulder_c",
    "pot": "cave_pot", "lintel": "cave_timber_lintel",
    "tall_bay": "cave_wall_tall_bay", "tall_niche": "cave_wall_tall_niche",
    "vault_hall": "cave_vault_hall",
    "pillar_hall": "cave_pillar_hall", "rib_hall": "cave_rib_hall",
    "portal": "cave_portal_half", "slab": "cave_slab",
}


def blocks(text: str) -> list[str]:
    """Imparte fisierul in blocuri care incep cu `[`."""
    parts = re.split(r"(?m)^(?=\[)", text)
    return [p for p in parts if p]


def main() -> int:
    text = TSCN.read_text(encoding="utf-8")
    bl = blocks(text)
    drop_list = set()
    if DROPS.exists():
        for line in DROPS.read_text(encoding="utf-8").splitlines():
            if line.strip():
                g, nm = line.split()
                drop_list.add((g, nm))
    reskin = set()
    if RESKIN.exists():
        for line in RESKIN.read_text(encoding="utf-8").splitlines():
            if line.strip():
                g, nm = line.split()
                reskin.add((g, nm))
    reskinned = 0
    dropped_paths = set()
    out: list[str] = []
    dropped = 0
    last_group = -1
    for b in bl:
        head = b.split("\n", 1)[0]
        m = re.match(r'\[node name="([^"]+)"', head)
        pm = re.search(r'parent="([^"]+)"', head)
        parent = pm.group(1) if pm else ""
        if m and any(parent.startswith(f"DecorManual/{g}/g2") for g in GROUPS):
            continue  # copiii corpurilor de coliziune generate (g2zid_*/g2forma)
        if m and parent in dropped_paths:
            continue  # copiii unei piese scoase
        if m and GROUP in head and m.group(1).startswith(DROP):
            dropped += 1
            dropped_paths.add(f"{parent}/{m.group(1)}")
            continue
        if m and parent.startswith("DecorManual/F") and parent.count("/") == 1:
            g = parent.split("/")[1]
            if g in GROUPS and (m.group(1).startswith("g2") or (g, m.group(1)) in drop_list):
                dropped += 1
                dropped_paths.add(f"{parent}/{m.group(1)}")
                continue
        if head.startswith('[ext_resource') and 'id="g2_' in head:
            continue
        # Placa de roca: doar modelul se schimba, si doar la `hall_alcove`.
        if m and parent.startswith("DecorManual/") and parent.count("/") == 1 \
                and (parent.split("/")[1], m.group(1)) in reskin \
                and 'instance=ExtResource("hall_alcove")' in head:
            b = b.replace('instance=ExtResource("hall_alcove")', 'instance=ExtResource("g2_slab")', 1)
            reskinned += 1
        out.append(b)
        if m and GROUP in head:
            last_group = len(out) - 1
    if last_group < 0:
        print("nu am gasit grupul F3_Gat")
        return 1
    # Resursele, dupa ultimul ext_resource existent.
    last_ext = max(i for i, b in enumerate(out) if b.startswith("[ext_resource"))
    ext = "".join(
        f'[ext_resource type="PackedScene" path="res://assets/models/cappadocia/grota/{stem}.glb" id="g2_{key}"]\n'
        for key, stem in RES.items())
    if not out[last_ext].endswith("\n"):
        out[last_ext] += "\n"
    # ext_resource-urile stau lipite unul de altul; ultimul are o linie goala dupa.
    tail = out[last_ext]
    out[last_ext] = tail.rstrip("\n") + "\n" + ext + "\n"
    # Cutia peretelui de coliziune (ZID_SIZE din generator), ca sub_resource
    # inaintea primului sub_resource existent (sau dupa ext_resource-uri).
    out = [b for b in out if not b.startswith('[sub_resource type="BoxShape3D" id="g2_zid"]')]
    box = '[sub_resource type="BoxShape3D" id="g2_zid"]\nsize = Vector3(4.3, 7.0, 1.2)\n\n'
    first_sub = next((i for i, b in enumerate(out) if b.startswith("[sub_resource")), None)
    if first_sub is None:
        first_sub = max(i for i, b in enumerate(out) if b.startswith("[ext_resource")) + 1
    out.insert(first_sub, box)
    # Nodurile noi la coada (parintii F4/F5 sunt declarati dupa F3), inaintea
    # eventualelor [connection]/[editable].
    new_nodes = NODES.read_text(encoding="utf-8").strip("\n") + "\n\n"
    tail_i = next((i for i, b in enumerate(out)
                   if b.startswith("[connection") or b.startswith("[editable")), len(out))
    prev = out[tail_i - 1]
    out[tail_i - 1] = prev if prev.endswith("\n\n") else prev.rstrip("\n") + "\n\n"
    out.insert(tail_i, new_nodes)
    text2 = "".join(out)
    # Tortele mutate: doar originea transformarii.
    moved = 0
    if MOVES.exists():
        for line in MOVES.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            grp, name, x, y, z = line.split()
            pat = re.compile(r'(\[node name="%s" [^\n]*parent="DecorManual/%s"[^\n]*\]\ntransform = Transform3D\(((?:[-0-9.e]+, ){9}))[-0-9.e]+, [-0-9.e]+, [-0-9.e]+\)'
                             % (re.escape(name), re.escape(grp)))
            text2, k = pat.subn(lambda mm: f"{mm.group(1)}{x}, {y}, {z})", text2)
            moved += k
    TSCN.write_text(text2, encoding="utf-8", newline="\n")
    print(f"scoase {dropped} noduri vechi, adaugate {new_nodes.count('[node ')} noi, "
          f"mutate {moved} torte/focuri, {reskinned} piese vechi cu placa de roca")
    return 0


if __name__ == "__main__":
    sys.exit(main())
