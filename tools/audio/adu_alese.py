#!/usr/bin/env python3
"""Aduce in joc candidatii ALESI in tonomat, cei care inlocuiesc un sunet existent.

    python tools/audio/adu_alese.py            # arata planul, nu scrie nimic
    python tools/audio/adu_alese.py --scrie    # cheama ingest.py pentru fiecare

Citeste verdictele `ales` din docs/audio/triere.json si fisa fiecarui candidat. Un candidat
al carui `pentru` numeste fisiere din assets/audio/ le INLOCUIESTE sub acelasi nume: codul
jocului nu se schimba, randul din catalog isi pastreaza locul, nivelurile si pistele, iar
nivelul noului fisier e potrivit cu al celui vechi (ingest.py --inlocuieste).

Doua fisiere tinta (impact_x_a / impact_x_b) primesc cele doua variante alese, in ordine;
cu una singura aleasa o primesc amandoua pe aceea.

NU trec pe aici (cer cod nou, se aduc separat):
  - motorul (engine_kart_* / engine_car_*): trei turatii in loc de o bucla;
  - sunetele proprii pentru evenimente care azi refolosesc alt fisier (lava, gheizer, eruptie);
  - candidatii pentru locuri mute (`pentru` = mut:...) si muzica.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
TRIERE = REPO / "docs" / "audio" / "triere.json"
CATALOG = REPO / "tools" / "audio" / "catalog.json"
CANDIDATI = Path("D:/GameDev/audio_candidati")

# Candidati alesi care NU inlocuiesc fisierul din `pentru` sub acelasi nume.
SEPARAT = {
    "engine_kart_low", "engine_kart_mid", "engine_kart_high",
    "engine_car_low", "engine_car_mid", "engine_car_high",
    "lava_burn", "geyser_burst", "eruption_boom",
}
# Bucle legate de un ceas din joc: lungimea ramane exact cea veche (secunde).
LUNGIME_EXACTA = {"shishimai_music.wav": 9.0}
# Cusatura (s) dupa lungimea buclei: una lunga pe un fond lung se aude mai putin.
CUSATURA_LUNGA = 1.0


def _numar(varianta: str) -> int:
    return int(varianta.rsplit("_v", 1)[1])


def plan() -> tuple[list[dict], list[str]]:
    verdicte = json.loads(TRIERE.read_text(encoding="utf-8"))["verdicte"]
    in_joc = {s["fisier"]: s for s in json.loads(CATALOG.read_text(encoding="utf-8"))["sunete"]}
    alese: dict[str, list[Path]] = {}
    for cheie, e in verdicte.items():
        if not cheie.startswith("candidat:") or e.get("verdict") != "ales":
            continue
        id_, fisier = cheie.split(":", 1)[1].split("/")
        alese.setdefault(id_, []).append(CANDIDATI / id_ / fisier)
    pasi: list[dict] = []
    sarite: list[str] = []
    for id_ in sorted(alese):
        variante = sorted(alese[id_], key=lambda p: _numar(p.stem))
        fisa = json.loads(variante[0].with_suffix(".json").read_text(encoding="utf-8"))
        tinte = [t.strip() for t in fisa.get("pentru", "").split(",") if t.strip()]
        if id_ in SEPARAT or fisa.get("tip") == "muzica" or not tinte or any(t not in in_joc for t in tinte):
            sarite.append(f"{id_} ({', '.join(v.stem for v in variante)})")
            continue
        if len(variante) > len(tinte):
            sys.exit(f"{id_}: {len(variante)} variante alese pentru {len(tinte)} fisiere; respinge una in tonomat")
        for i, tinta in enumerate(tinte):
            candidat = variante[min(i, len(variante) - 1)]
            rand = in_joc[tinta]
            secunde = float(fisa["cerere"].get("duration_seconds", 0))
            pasi.append({
                "candidat": candidat, "tinta": tinta, "bucla": bool(rand["bucla"]),
                "cusatura": CUSATURA_LUNGA if secunde >= 8 else 0.15,
                "exact": LUNGIME_EXACTA.get(tinta, 0.0),
            })
            if bool(fisa["cerere"].get("loop", False)) != bool(rand["bucla"]):
                sys.exit(f"{id_}: candidatul e {'bucla' if fisa['cerere'].get('loop') else 'una-lovitura'}, "
                         f"dar {tinta} e invers in catalog")
    return pasi, sarite


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--scrie", action="store_true", help="chiar aduce fisierele (altfel doar planul)")
    ap.add_argument("--doar", default="", help="doar aceste fisiere tinta, despartite prin virgula")
    args = ap.parse_args()
    pasi, sarite = plan()
    doar = {x.strip() for x in args.doar.split(",") if x.strip()}
    if doar:
        pasi = [p for p in pasi if p["tinta"] in doar]
    for p in pasi:
        print(f"  {p['candidat'].stem:<26} -> {p['tinta']:<26} {'bucla' if p['bucla'] else 'sfx':<6}"
              f"{' lungime exacta ' + str(p['exact']) + ' s' if p['exact'] else ''}")
    print(f"{len(pasi)} fisiere de inlocuit. Aduse separat ({len(sarite)}): {'; '.join(sarite)}")
    if not args.scrie:
        print("Nimic scris. Adauga --scrie.")
        return
    for p in pasi:
        cmd = [sys.executable, str(REPO / "tools" / "audio" / "ingest.py"), str(p["candidat"]),
               "--id", Path(p["tinta"]).stem, "--tip", "bucla" if p["bucla"] else "sfx", "--inlocuieste"]
        if p["bucla"]:
            cmd += ["--cusatura", str(p["cusatura"])]
        if p["exact"]:
            cmd += ["--lungime-exacta", str(p["exact"])]
        r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        linii = [x for x in r.stdout.splitlines() if "->" in x or "nivel potrivit" in x]
        print("\n".join(linii))
        if r.returncode != 0:
            sys.exit(f"ingest a picat la {p['tinta']}:\n{r.stdout[-800:]}\n{r.stderr[-800:]}")
    print(f"Gata: {len(pasi)} fisiere inlocuite. Urmeaza importul in Godot si `bash tools/verify_local.sh`.")


if __name__ == "__main__":
    main()
