#!/usr/bin/env python3
"""Genereaza candidati de sunet cu ElevenLabs, dintr-o lista de prompturi.

    python tools/audio/genereaza.py tools/audio/prompturi/felie_monument_valley.json
    python tools/audio/genereaza.py <lista.json> --doar ui_click,cursa_finis
    python tools/audio/genereaza.py <lista.json> --trimite --plan Starter

FARA --trimite nu se cheama nimic: se tipareste ce s-ar genera si cate credite ar
costa. Cu --trimite se cheama API-ul si se scriu candidatii IN AFARA repo-ului
(implicit D:/GameDev/audio_candidati/<id>/<id>_v<N>.mp3), fiecare cu fisa lui
(<acelasi nume>.json): promptul, modelul, parametrii, planul, data, sha256.
Fisa e dovada de licenta ceruta de docs/audio_licente.md. Un candidat care
exista deja nu se regenereaza (nu se ard credite de doua ori).

Cheia de API se citeste din variabila de mediu ELEVENLABS_API_KEY. Nu se scrie
nicaieri si nu intra in repo. Drepturile comerciale vin doar din planul PLATIT:
de aceea --trimite cere --plan (numele planului activ, trecut in fisa).

Candidatii se asculta in tools/Tonomat.tscn si se aduc in joc cu ingest.py.

Forma API-ului, verificata pe documentatia oficiala la 8 dec 2026:
  efecte  POST /v1/sound-generation  {text, loop, duration_seconds 0.5-30,
          prompt_influence 0-1, model_id}; 40 de credite pe secunda ceruta
  muzica  POST /v1/music  {prompt, music_length_ms 3000-600000, model_id,
          force_instrumental}; doar pe plan platit
PCM/WAV la 44,1 kHz cer planul Pro, MP3 la 192 kbps cere Creator: implicit se
cere mp3_44100_128, care merge pe orice plan, iar ingest.py il converteste.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://api.elevenlabs.io"
MODEL_SFX = "eleven_text_to_sound_v3"  # v2 se scoate la 1 mar 2027
MODEL_MUZICA = "music_v2"  # v1 se scoate la 31 ian 2027
CREDITE_PE_SECUNDA_SFX = 40
IESIRE_IMPLICITA = "D:/GameDev/audio_candidati"
PLANURI_192 = ("creator", "pro", "scale", "business", "enterprise")


def _citeste_lista(cale: Path) -> dict:
    lista = json.loads(cale.read_text(encoding="utf-8"))
    iduri = set()
    for s in lista.get("sunete", []):
        for camp in ("id", "tip", "prompt", "secunde"):
            if camp not in s:
                sys.exit(f"{cale}: intrarea {s.get('id', '?')} n-are campul `{camp}`")
        if s["tip"] not in ("sfx", "muzica"):
            sys.exit(f"{cale}: {s['id']}: tip necunoscut `{s['tip']}` (sfx sau muzica)")
        if s["id"] in iduri:
            sys.exit(f"{cale}: id dublat `{s['id']}`")
        iduri.add(s["id"])
        sec = float(s["secunde"])
        if s["tip"] == "sfx" and not 0.5 <= sec <= 30:
            sys.exit(f"{cale}: {s['id']}: un efect are intre 0,5 si 30 s (cerut {sec})")
        if s["tip"] == "muzica" and not 3 <= sec <= 600:
            sys.exit(f"{cale}: {s['id']}: muzica are intre 3 si 600 s (cerut {sec})")
    return lista


def _prompt(lista: dict, s: dict) -> str:
    stil = lista.get("stil_muzica" if s["tip"] == "muzica" else "stil_sfx", "")
    return s["prompt"] if not stil or s.get("fara_stil") else f"{s['prompt']} {stil}"


def _cerere(s: dict, prompt: str, format_iesire: str) -> tuple[str, dict]:
    """(url, corp JSON) pentru o intrare."""
    q = urllib.parse.urlencode({"output_format": format_iesire})
    if s["tip"] == "sfx":
        corp = {
            "text": prompt,
            "duration_seconds": float(s["secunde"]),
            "prompt_influence": float(s.get("influenta", 0.4)),
            "loop": bool(s.get("bucla", False)),
            "model_id": s.get("model", MODEL_SFX),
        }
        return f"{API}/v1/sound-generation?{q}", corp
    corp = {
        "prompt": prompt,
        "music_length_ms": int(float(s["secunde"]) * 1000),
        "force_instrumental": bool(s.get("instrumental", True)),
        "model_id": s.get("model", MODEL_MUZICA),
    }
    return f"{API}/v1/music?{q}", corp


def _trimite(url: str, corp: dict, cheie: str) -> tuple[bytes, str]:
    """(audio, creditele arse dupa antetul `character-cost`, "" daca API-ul nu-l trimite)."""
    cerere = urllib.request.Request(
        url,
        data=json.dumps(corp).encode("utf-8"),
        headers={"xi-api-key": cheie, "Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(cerere, timeout=600) as raspuns:
            return raspuns.read(), raspuns.headers.get("character-cost", "")
    except urllib.error.HTTPError as e:
        detaliu = e.read().decode("utf-8", "replace")[:600]
        sys.exit(f"API a raspuns {e.code}: {detaliu}")
    except urllib.error.URLError as e:
        sys.exit(f"Nu ajung la API: {e.reason}")


def _varf_db(fisier: Path) -> float | None:
    """Varful fisierului, in dBFS (ffmpeg volumedetect); None fara ffmpeg."""
    if shutil.which("ffmpeg") is None:
        return None
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-i", str(fisier), "-af", "volumedetect",
                        "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="replace")
    m = re.search(r"max_volume: (-?[0-9.]+) dB", r.stderr)
    return float(m.group(1)) if m else None


def _completeaza_varf(iesire: Path) -> int:
    """Scrie `varf_db` in fisele care nu-l au. Candidatii vin la niveluri foarte diferite (un
    vant la -29 dBFS, un impact la -1): tonomatul ii aduce pe toti la acelasi varf dupa campul
    asta, altfel un candidat bun dar incet pierde pe nedrept."""
    scrise = 0
    for fisa_cale in sorted(iesire.glob("*/*.json")):
        fisa = json.loads(fisa_cale.read_text(encoding="utf-8"))
        if "varf_db" in fisa:
            continue
        audio = [c for c in fisa_cale.parent.glob(fisa_cale.stem + ".*") if c.suffix != ".json"]
        varf = _varf_db(audio[0]) if audio else None
        if varf is None:
            continue
        fisa["varf_db"] = varf
        fisa_cale.write_text(json.dumps(fisa, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
        scrise += 1
    return scrise


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("lista", type=Path, help="fisierul cu prompturi (JSON)")
    ap.add_argument("--doar", default="", help="doar aceste id-uri, despartite prin virgula")
    ap.add_argument("--variante", type=int, default=0, help="cate variante per sunet (peste cea din lista)")
    ap.add_argument("--iesire", default=os.environ.get("AUDIO_CANDIDATI", IESIRE_IMPLICITA),
                    help="folderul candidatilor, in afara repo-ului")
    ap.add_argument("--format", default="", help="output_format al API-ului (implicit dupa plan: "
                    "mp3_44100_192 de la Creator in sus, altfel mp3_44100_128)")
    ap.add_argument("--trimite", action="store_true", help="chiar cheama API-ul (costa credite)")
    ap.add_argument("--plan", default="", help="planul ElevenLabs activ (Starter, Creator, Pro), trecut in fisa")
    args = ap.parse_args()

    lista = _citeste_lista(args.lista)
    doar = {x.strip() for x in args.doar.split(",") if x.strip()}
    necunoscute = doar - {s["id"] for s in lista["sunete"]}
    if necunoscute:
        sys.exit(f"--doar: id-uri care nu sunt in lista: {', '.join(sorted(necunoscute))}")
    iesire = Path(args.iesire)
    repo = Path(__file__).resolve().parents[2]
    if repo in iesire.resolve().parents or iesire.resolve() == repo:
        sys.exit(f"--iesire trebuie sa fie in afara repo-ului ({repo})")
    cheie = os.environ.get("ELEVENLABS_API_KEY", "")
    if args.trimite:
        if not cheie:
            sys.exit("Lipseste ELEVENLABS_API_KEY (variabila de mediu).")
        if args.plan.strip().lower() in ("", "free", "gratuit"):
            sys.exit("--trimite cere --plan cu numele planului PLATIT: pe planul gratuit "
                     "nu exista drept de folosire comerciala.")
    if not args.format:
        # MP3 la 192 kbps cere planul Creator; WAV/PCM la 44,1 kHz cer Pro.
        args.format = "mp3_44100_192" if args.plan.strip().lower() in PLANURI_192 else "mp3_44100_128"
    ext = "wav" if args.format.startswith("wav") else "pcm" if args.format.startswith("pcm") \
        else "opus" if args.format.startswith("opus") else "mp3"

    de_facut = []
    credite_sfx = 0.0
    minute_muzica = 0.0
    for s in lista["sunete"]:
        if doar and s["id"] not in doar:
            continue
        n = args.variante or int(s.get("variante", 3))
        # `prima_varianta`: o runda noua de variante (prompt rescris) continua numerotarea, ca
        # verdictele date pe runda veche sa nu se lipeasca de fisiere noi cu acelasi nume
        prima = int(s.get("prima_varianta", 1))
        for v in range(prima, prima + n):
            fisier = iesire / s["id"] / f"{s['id']}_v{v}.{ext}"
            if fisier.exists():
                continue
            de_facut.append((s, v, fisier))
            if s["tip"] == "sfx":
                credite_sfx += float(s["secunde"]) * CREDITE_PE_SECUNDA_SFX
            else:
                minute_muzica += float(s["secunde"]) / 60.0

    print(f"{len(de_facut)} candidati de generat in {iesire}")
    for s, v, fisier in de_facut:
        print(f"  {s['id']:<28} v{v}  {s['tip']:<6} {float(s['secunde']):>5.1f} s"
              f"{'  bucla' if s.get('bucla') else ''}")
    print(f"Estimare: ~{credite_sfx:.0f} credite pentru efecte, "
          f"{minute_muzica:.1f} minute de muzica (costul muzicii e pe pagina de preturi).")
    if not args.trimite:
        print("Nimic trimis. Adauga --trimite --plan <plan> ca sa generezi.")
        if iesire.is_dir():
            print(f"Varf masurat la {_completeaza_varf(iesire)} fise care nu-l aveau.")
        return

    for s, v, fisier in de_facut:
        prompt = _prompt(lista, s)
        url, corp = _cerere(s, prompt, args.format)
        print(f"-> {fisier.name} ...", end=" ", flush=True)
        audio, cost = _trimite(url, corp, cheie)
        fisier.parent.mkdir(parents=True, exist_ok=True)
        fisier.write_bytes(audio)
        fisa = {
            "id": s["id"],
            "varianta": v,
            "tip": s["tip"],
            "unealta": "ElevenLabs Music API" if s["tip"] == "muzica" else "ElevenLabs Sound Effects API",
            "generat_cu_ai": True,
            "plan": args.plan,
            "data": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
            "endpoint": url.split("?")[0],
            "output_format": args.format,
            "cerere": corp,
            "credite": cost,
            "pentru": s.get("pentru", ""),
            "lista": str(args.lista).replace("\\", "/"),
            "sha256": hashlib.sha256(audio).hexdigest(),
            "octeti": len(audio),
        }
        fisier.with_suffix(".json").write_text(
            json.dumps(fisa, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
        print(f"{len(audio) / 1024:.0f} KB" + (f", {cost} credite" if cost else ""))
    print(f"Varf masurat la {_completeaza_varf(iesire)} fise.")
    print("Gata. Asculta-i in tools/Tonomat.tscn, apoi adu-l pe cel ales cu tools/audio/ingest.py.")


if __name__ == "__main__":
    main()
