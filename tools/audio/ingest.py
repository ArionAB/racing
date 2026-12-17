#!/usr/bin/env python3
"""Aduce un candidat de sunet in joc: il taie, il egalizeaza, il converteste, il trece in registru.

    python tools/audio/ingest.py <candidat.mp3> --id ui_click --tip sfx \
        --cat cursa --unde "Apasarea unui buton de meniu." [--db -3] [--stereo]

    --tip sfx       una-lovitura: liniste taiata la capete, stingere de 8 ms la coada,
                    mono 44,1 kHz 16 biti, varf la --db (implicit -1 dBFS) -> <id>.wav
    --tip bucla     bucla scurta de efect (rulare, vuiet): ca sfx, dar capetele se cos
                    cu o trecere incrucisata (--cusatura, implicit 0,15 s) -> <id>.wav
    --tip ambianta  fond lung in bucla: cusut la fel, stereo, OGG, -23 LUFS -> <id>.ogg
    --tip muzica    piesa: liniste taiata, stereo, OGG, -16 LUFS; cu --cusatura N se
                    coase si ea in bucla -> <id>.ogg

De ce cusatura: MP3-ul are umplutura de codor la capete, deci o bucla generata
„fara cusatura" pocneste dupa decodare. Coada se topeste peste inceput si
fisierul se scurteaza cu lungimea cusaturii.

Scrie in assets/audio/ (sau --dir-iesire) si, daca nu primeste --fara-registru,
adauga randul in tools/audio/catalog.json si in docs/audio_licente.md, cu sursa
si licenta citite din fisa candidatului (<candidat>.json, scrisa de genereaza.py).
Fara fisa cere --sursa si --licenta: un sunet fara dovada de licenta nu intra in joc.

Cere ffmpeg si ffprobe in PATH. Pasul urmator ramane manual si e tiparit la
sfarsit: inregistrarea in AudioManager (sau in resursa de muzica).
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
CATALOG = REPO / "tools" / "audio" / "catalog.json"
REGISTRU = REPO / "docs" / "audio_licente.md"
TITLU_AI = "### Generate cu AI"
LUFS = {"ambianta": -23.0, "muzica": -16.0}
CALITATE_OGG = {"ambianta": "3", "muzica": "4"}  # ~112 / ~128 kbps


def _ffmpeg(*args: str) -> str:
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-y", *args],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode != 0:
        sys.exit("ffmpeg a picat:\n" + r.stderr[-1500:])
    return r.stderr


def _durata(cale: Path) -> float:
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                        "-of", "default=nw=1:nk=1", str(cale)], capture_output=True, text=True)
    try:
        return float(r.stdout.strip())
    except ValueError:
        sys.exit(f"ffprobe nu poate citi {cale}")


def _varf_db(cale: Path) -> float:
    log = _ffmpeg("-i", str(cale), "-af", "volumedetect", "-f", "null", "-")
    m = re.search(r"max_volume:\s*(-?[\d.]+) dB", log)
    return float(m.group(1)) if m else 0.0


def _medie_db(cale: Path) -> float:
    log = _ffmpeg("-i", str(cale), "-af", "volumedetect", "-f", "null", "-")
    m = re.search(r"mean_volume:\s*(-?[\d.]+) dB", log)
    return float(m.group(1)) if m else -20.0


def _loudnorm_masurat(cale: Path, tinta: float) -> str:
    """Filtrul loudnorm pentru a doua trecere, cu valorile masurate in prima."""
    log = _ffmpeg("-i", str(cale), "-af", f"loudnorm=I={tinta}:TP=-1.5:LRA=11:print_format=json",
                  "-f", "null", "-")
    m = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", log, re.S)
    if not m:
        return f"loudnorm=I={tinta}:TP=-1.5:LRA=11"
    v = json.loads(m.group(0))
    return (f"loudnorm=I={tinta}:TP=-1.5:LRA=11:measured_I={v['input_i']}:measured_TP={v['input_tp']}"
            f":measured_LRA={v['input_lra']}:measured_thresh={v['input_thresh']}"
            f":offset={v['target_offset']}:linear=true")


def _coase(intrare: Path, iesire: Path, cusatura: float) -> None:
    """Bucla fara pocnet: coada se topeste peste inceput (putere egala)."""
    lung = _durata(intrare)
    d = min(cusatura, lung / 4.0)
    if d < 0.01:
        shutil.copyfile(intrare, iesire)
        return
    graf = (f"[0]asplit=3[a][b][c];"
            f"[a]atrim=start={lung - d:.6f},asetpts=PTS-STARTPTS[coada];"
            f"[b]atrim=end={d:.6f},asetpts=PTS-STARTPTS[cap];"
            f"[c]atrim=start={d:.6f}:end={lung - d:.6f},asetpts=PTS-STARTPTS[mijloc];"
            f"[coada][cap]acrossfade=d={d:.6f}:c1=qsin:c2=qsin[topit];"
            f"[topit][mijloc]concat=n=2:v=0:a=1[out]")
    _ffmpeg("-i", str(intrare), "-filter_complex", graf, "-map", "[out]", str(iesire))


def _rand_vechi(fisier: str) -> dict | None:
    for s in json.loads(CATALOG.read_text(encoding="utf-8"))["sunete"]:
        if s["fisier"] == fisier:
            return s
    return None


def _registru(rand: dict, fisier: str, sursa: str, licenta: str) -> None:
    # Randul se scrie ca TEXT, in forma celorlalte (doua linii), nu prin json.dumps pe tot
    # fisierul: altfel fiecare ingest ar rescrie catalogul intreg si diff-ul n-ar mai arata nimic.
    def j(v: object) -> str:
        return json.dumps(v, ensure_ascii=False)
    cap = ", ".join(f'"{k}": {j(rand[k])}' for k in ("fisier", "cat", "bucla", "bus", "db", "pitch", "piste"))
    coada = ", ".join(f'"{k}": {j(rand[k])}' for k in ("unde", "cod", "sursa", "licenta"))
    rand_text = "\t\t{" + cap + ",\n\t\t\t" + coada + "}"
    brut = CATALOG.read_text(encoding="utf-8")
    vechi = re.compile(r'\t\t\{"fisier": ' + re.escape(j(fisier)) + r'.*?"licenta": "(?:[^"\\]|\\.)*"\}', re.S)
    if vechi.search(brut):
        brut = vechi.sub(lambda _m: rand_text, brut, count=1)
    else:
        capat = '\n\t],\n\t"mute"'
        if brut.count(capat) != 1:
            sys.exit(f"Nu gasesc sfarsitul listei `sunete` in {CATALOG}")
        brut = brut.replace(capat, ",\n" + rand_text + capat, 1)
    json.loads(brut)  # catalogul trebuie sa ramana JSON valid
    CATALOG.write_text(brut, encoding="utf-8", newline="\n")
    text = REGISTRU.read_text(encoding="utf-8")
    linie = f"| `{fisier}` | {rand['unde']} | {sursa} | {licenta} |"
    # Randul vechi al fisierului dispare din tabelul lui (sintetizate sau AI) si cel nou se scrie
    # la «Generate cu AI». Un rand impartit cu alte fisiere (`a.wav` / `b.wav`) le pastreaza pe ele.
    pastrate = []
    for rand_text in text.split("\n"):
        celule = rand_text.split("|")
        if rand_text.startswith("|") and len(celule) > 2:
            nume = [n.strip() for n in celule[1].split("/")]
            if f"`{fisier}`" in nume:
                rest = [n for n in nume if n != f"`{fisier}`"]
                if rest:
                    celule[1] = " " + " / ".join(rest) + " "
                    pastrate.append("|".join(celule))
                continue
        pastrate.append(rand_text)
    text = "\n".join(pastrate)
    if True:
        if TITLU_AI not in text:
            bloc = (f"\n{TITLU_AI}\n\nAduse cu `tools/audio/ingest.py`; fisa fiecaruia (prompt, model, "
                    f"plan, data) sta langa candidat, in afara repo-ului.\n\n"
                    f"| Fisier | Rol | Sursa | Licenta |\n|---|---|---|---|\n")
            ancora = "\n## Regula de licenta"
            if ancora not in text:
                sys.exit(f"Nu gasesc `{ancora.strip()}` in {REGISTRU}")
            text = text.replace(ancora, bloc + ancora, 1)
        # randul nou merge la sfarsitul sectiunii AI (dupa ultimul rand de tabel)
        cap, rest = text.split(TITLU_AI, 1)
        sectiune, sep, coada = rest.partition("\n## ")
        text = cap + TITLU_AI + sectiune.rstrip("\n") + "\n" + linie + "\n" + sep + coada
    REGISTRU.write_text(text, encoding="utf-8", newline="\n")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("candidat", type=Path)
    ap.add_argument("--id", required=True, help="numele din joc (fisierul devine <id>.wav / .ogg)")
    ap.add_argument("--tip", required=True, choices=["sfx", "bucla", "ambianta", "muzica"])
    ap.add_argument("--cat", default="", help="categoria din catalog (masina_voci, impact, cursa, hazarde, ambianta ...)")
    ap.add_argument("--unde", default="", help="unde se aude in joc, o propozitie")
    ap.add_argument("--piste", default="toate", help="pistele, despartite prin virgula, sau `toate`")
    ap.add_argument("--db", type=float, default=-1.0, help="varful dupa normalizare, dBFS (sfx / bucla)")
    ap.add_argument("--db-joc", type=float, default=-6.0, help="nivelul din joc trecut in catalog")
    ap.add_argument("--cusatura", type=float, default=-1.0, help="secunde de trecere incrucisata la capetele buclei")
    ap.add_argument("--stereo", action="store_true", help="pastreaza stereo la sfx / bucla (un sunet 3D trebuie mono)")
    ap.add_argument("--rata", type=int, default=44100)
    ap.add_argument("--dir-iesire", type=Path, default=REPO / "assets" / "audio")
    ap.add_argument("--fara-registru", action="store_true", help="nu atinge catalogul si registrul (proba)")
    ap.add_argument("--inlocuieste", action="store_true",
                    help="fisierul <id> exista deja in joc: randul lui din catalog se pastreaza (unde, cod, "
                         "niveluri, piste) si i se schimba doar sursa si licenta; nivelul nou se potriveste "
                         "cu al celui vechi (varful la una-lovitura, media la bucle), ca mixul din joc sa "
                         "ramana un punct de plecare valabil")
    ap.add_argument("--nivel-ca", default="",
                    help="fisier din assets/audio/ cu al carui nivel se potriveste cel nou (un sunet cu "
                         "nume nou care ia locul altuia: motorul)")
    ap.add_argument("--cod", default="de cablat", help="unde e redat in cod, pentru catalog")
    ap.add_argument("--bus", default="", help="bus-ul din joc trecut in catalog (implicit SFX / Music)")
    ap.add_argument("--lungime-exacta", type=float, default=0.0,
                    help="bucla legata de un ceas din joc: fara taiere si fara cusatura, lungimea fortata "
                         "la atatea secunde, cu stingeri de 5 ms la capete")
    ap.add_argument("--fise", type=Path, default=REPO / "docs" / "audio" / "fise",
                    help="unde se copiaza fisa candidatului (dovada de licenta, in repo)")
    ap.add_argument("--sursa", default="")
    ap.add_argument("--licenta", default="")
    args = ap.parse_args()

    if not args.candidat.is_file():
        sys.exit(f"Nu exista {args.candidat}")
    if not re.fullmatch(r"[a-z0-9_]+", args.id):
        sys.exit("--id: doar litere mici, cifre si _ (snake_case)")
    for unealta in ("ffmpeg", "ffprobe"):
        if shutil.which(unealta) is None:
            sys.exit(f"Lipseste {unealta} din PATH.")

    sursa, licenta = args.sursa, args.licenta
    fisa_cale = args.candidat.with_suffix(".json")
    if fisa_cale.is_file():
        fisa = json.loads(fisa_cale.read_text(encoding="utf-8"))
        sursa = sursa or f"{fisa['unealta']} (generat cu AI), {fisa['data'][:10]}"
        licenta = licenta or (f"plan {fisa['plan']}, folosire comerciala; "
                              f"fisa: docs/audio/fise/{args.id}.json (candidat {fisa_cale.stem})")
    vechi = None
    if args.inlocuieste:
        # muzica si ambianta sunt .ogg: cautat ca .wav, randul lor nu se gasea niciodata
        nume_vechi = f"{args.id}.{'ogg' if args.tip in ('ambianta', 'muzica') else 'wav'}"
        vechi = _rand_vechi(nume_vechi)
        if vechi is None:
            sys.exit(f"--inlocuieste: {nume_vechi} n-are rand in catalog")
        args.cat, args.unde = vechi["cat"], vechi["unde"]
    if not args.fara_registru:
        if not sursa or not licenta:
            sys.exit("Candidatul n-are fisa (.json) langa el: da --sursa si --licenta. "
                     "Un sunet fara dovada de licenta nu intra in joc.")
        if not args.cat or not args.unde:
            sys.exit("Pentru registru trebuie --cat si --unde.")
        categorii = {c["id"] for c in json.loads(CATALOG.read_text(encoding="utf-8"))["categorii"]}
        if args.cat not in categorii:
            sys.exit(f"--cat `{args.cat}` nu e in catalog ({', '.join(sorted(categorii))})")

    bucla = args.tip in ("bucla", "ambianta") or (args.tip == "muzica" and args.cusatura > 0)
    cusatura = args.cusatura if args.cusatura >= 0 else (0.15 if args.tip == "bucla" else 1.5)
    lung_fisier = args.tip in ("ambianta", "muzica")
    canale = 2 if (lung_fisier or args.stereo) else 1
    args.dir_iesire.mkdir(parents=True, exist_ok=True)
    iesire = args.dir_iesire / f"{args.id}.{'ogg' if lung_fisier else 'wav'}"
    # nivelul celui vechi se masoara INAINTE sa fie suprascris
    varf_vechi = medie_veche = None
    if args.inlocuieste and iesire.is_file():
        varf_vechi, medie_veche = _varf_db(iesire), _medie_db(iesire)
    if args.nivel_ca:
        reper = args.dir_iesire / args.nivel_ca
        if not reper.is_file():
            sys.exit(f"--nivel-ca: nu exista {reper}")
        varf_vechi, medie_veche = _varf_db(reper), _medie_db(reper)

    with tempfile.TemporaryDirectory() as tmp_nume:
        tmp = Path(tmp_nume)
        # 1. decodare + liniste taiata la ambele capete (umplutura de codor inclusa)
        taiat = tmp / "taiat.wav"
        prag = "-55dB" if bucla else "-50dB"
        # coada se taie mai jos decat capul: o reverberatie care se stinge e sunet, nu liniste
        taie = (f"silenceremove=start_periods=1:start_threshold={prag}:start_silence=0.005,"
                f"areverse,silenceremove=start_periods=1:start_threshold=-65dB:start_silence=0.005,areverse")
        if args.lungime_exacta > 0:
            L = args.lungime_exacta
            taie = (f"apad=whole_dur={L:.4f},atrim=end={L:.4f},afade=t=in:d=0.005,"
                    f"afade=t=out:st={L - 0.005:.4f}:d=0.005")
        _ffmpeg("-i", str(args.candidat), "-af", taie, "-ar", str(args.rata), "-ac", str(canale),
                "-c:a", "pcm_s24le", str(taiat))
        lung_brut = _durata(args.candidat)
        # 2. cusatura de bucla
        cusut = tmp / "cusut.wav"
        if bucla and args.lungime_exacta <= 0:
            _coase(taiat, cusut, cusatura)
        else:
            shutil.copyfile(taiat, cusut)
        # 3. nivel + format final
        if lung_fisier:
            filtru = _loudnorm_masurat(cusut, LUFS[args.tip])
            _ffmpeg("-i", str(cusut), "-af", filtru, "-ar", str(args.rata), "-ac", "2",
                    "-c:a", "libvorbis", "-q:a", CALITATE_OGG[args.tip], str(iesire))
        else:
            varf_nou = _varf_db(cusut)
            castig = args.db - varf_nou
            if varf_vechi is not None:
                if bucla:
                    # bucla: aceeasi medie ca cea veche, dar varful nu trece de --db
                    castig = min(medie_veche - _medie_db(cusut), args.db - varf_nou)
                else:
                    castig = min(varf_vechi, args.db) - varf_nou
                print(f"  nivel potrivit cu cel vechi (varf {varf_vechi:.1f} dBFS, medie {medie_veche:.1f}): "
                      f"castig {castig:+.1f} dB")
            filtre = [f"volume={castig:.2f}dB"]
            if not bucla:
                d = _durata(cusut)
                filtre.append(f"afade=t=out:st={max(d - 0.008, 0):.4f}:d=0.008")
            _ffmpeg("-i", str(cusut), "-af", ",".join(filtre), "-ar", str(args.rata),
                    "-ac", str(canale), "-c:a", "pcm_s16le", str(iesire))

    lung = _durata(iesire)
    print(f"{args.candidat.name}: {lung_brut:.2f} s -> {iesire} ({lung:.2f} s, "
          f"{iesire.stat().st_size / 1024:.0f} KB, {'stereo' if canale == 2 else 'mono'}"
          f"{', bucla cusuta ' + format(cusatura, '.2f') + ' s' if bucla else ''})")

    if args.fara_registru:
        print("Registrul n-a fost atins (--fara-registru).")
        return
    if fisa_cale.is_file():
        args.fise.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(fisa_cale, args.fise / f"{args.id}.json")
    piste = [p.strip() for p in args.piste.split(",") if p.strip()]
    rand = {
        "fisier": iesire.name, "cat": args.cat, "bucla": bucla,
        "bus": args.bus or ("Music" if args.tip == "muzica" else "SFX"),
        "db": [args.db_joc, args.db_joc], "pitch": [1, 1], "piste": piste,
        "unde": args.unde, "cod": args.cod, "sursa": sursa, "licenta": licenta,
    }
    if vechi is not None:
        if bool(vechi["bucla"]) != bucla:
            sys.exit(f"--inlocuieste: {iesire.name} e {'bucla' if vechi['bucla'] else 'una-lovitura'} "
                     f"in catalog, dar a fost adus cu --tip {args.tip}")
        rand = dict(vechi, sursa=sursa, licenta=licenta)
    _registru(rand, iesire.name, sursa, licenta)
    print(f"Rand adaugat in {CATALOG.relative_to(REPO)} si in {REGISTRU.relative_to(REPO)}.")
    print("Ramane de facut in cod: inregistrarea in AudioManager.SFX"
          + (" si in lista de bucle din _ready" if bucla and not lung_fisier else "")
          + (" — sau in resursa de muzica / pe AmbienceBed" if lung_fisier else "")
          + ", apoi `cod` din catalog. Godot importa fisierul la prima deschidere.")


if __name__ == "__main__":
    main()
