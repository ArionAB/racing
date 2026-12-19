# Piste vii — handoff (19 dec 2026)

Pentru sesiunea care reia munca după ce dezvoltatorul testează la volan.

## Pe scurt

„Piste vii" = pista se schimbă în timpul cursei. Are două părți, amândouă construite și
verificate; **nimic nu e unit în main**. Dezvoltatorul testează acum la volan. Următorul pas
depinde de verdictul lui: nu construi nimic înainte să-l ai.

| Parte | PR | Ramură | Worktree | Stare |
|---|---|---|---|---|
| A. Evenimente pe tur | [#820](https://github.com/ArionAB/racing/pull/820) | `feat/piste-vii-tur` (ec1657fb) | `D:/GameDev/wt-piste-vii` | gata, așteaptă verdictul |
| B. Declanșatoare | [#822](https://github.com/ArionAB/racing/pull/822), draft | `feat/piste-vii-declansatoare` (6998fde5 + acest document) | `D:/GameDev/wt-piste-vii-b` | pilot, sensul nu e ales |

- Ambele pornesc din main `de08d7a5`. Ramura B **conține** ramura A (merge făcut de
  coordonator), deci din worktree-ul B se testează totul.
- `verify_local.sh` pe B cu A inclus: OK, 109 pași. Pe A singur: OK, 107 pași.
- Descrierile PR-urilor au tabelele A/B complete. CLAUDE.md (pe ramuri) are contractele.

## Ce s-a construit

**A. Ultimul tur schimbă lumea** (când jucătorul începe ultimul tur):

| Pistă | Nod în scenă | Efect | Anunț |
|---|---|---|---|
| Stromboli (Track11) | `UltimulTurVulcan` | `EruptionCycle.period` 45 → 22 s | THE VOLCANO WAKES! |
| Fiordland (Track16) | `UltimulTurFurtuna` | `RainCycle.hold_rain()` | STORM INCOMING! |
| Ha Long (Track22) | `UltimulTurMaree` | `TideHazard.hold_high()` | TIDE RISING! |

Piese: `scenes/hazards/lap_event.gd` (nodul `LapEvent`), grupul `Track.LAP_LISTENER_GROUP`,
bucla din `Race._on_player_lap`. Garda: `tools/ProbeLapEvents.tscn`.

**B. Placă care mișcă bariera scurtăturii:**

| Pistă | Noduri | Sens |
|---|---|---|
| Kyoto (Track18) | `UsaTrantita`, `PlacaUsaTrantita` + semafor | „ușa trântită": deschisă implicit, cine intră o închide 8 s |
| Angkor (Track24) | `PodulCoborat`, `PlacaPodulCoborat` + semafor | „podul coborât": închisă implicit, placa de pe drum o deschide 6 s |

Piese: `scenes/hazards/timed_gate.gd`, `trigger_plate.gd`, `gate_repeater.gd`. Garda:
`tools/ProbeTriggerGate.tscn`. Unealta de ales locul: `tools/ProbeGateSite.tscn`.

## Ce așteaptă de la dezvoltator

1. Verdictul de feel pe cele 5 piste.
2. Care sens al barierei rămâne (unul, amândouă sau niciunul).
3. Valorile care i-au plăcut, dacă a rotit ceva în editor.

## Ce faci după verdict

**Dacă A rămâne cum e:** nimic de construit. #820 se poate uni (îl unește dezvoltatorul).
După merge, adu main în ramura B și rulează din nou `verify_local.sh` acolo.

**Dacă cere alte valori pe A:** sunt câmpuri pe nodul `LapEvent` din scena pistei, fără cod.
Editează `.tscn`-ul, rulează `ProbeLapEvents` și un A/B scurt pe pista atinsă
(`ProbeRace --event-laps=3 --lap-events=0|1`).

**Dacă Ha Long i se pare slab** (probabil, vezi „Probleme deschise"): varianta inversă e
`method = &"hold_low"` pe `UltimulTurMaree`. Reparația adevărată e ca AI-ul să nu mai intre pe
banda închisă; e muncă separată, în `ai_controller.gd` / comutarea rutei din `Car`.

**Dacă alege un sens pentru barieră:**
- scoate sau reconfigurează pista cu sensul respins (`default_open` pe `TimedGate`, `method`
  și poziția plăcii);
- dacă scoți bariera de pe Angkor, linia de bază din `tools/probe_lane_clear.gd` revine de la
  115 la 47;
- abia acum merită o piele per pistă pentru barieră (vezi mai jos) și diagnosticul de pe Angkor;
- scoate PR-ul din draft după `verify_local.sh`.

**Dacă respinge declanșatoarele cu totul:** închide #822. Partea A nu depinde de el.

**Dacă vrea extinderea pe alte piste:** un eveniment nou e un nod `LapEvent` plus trei
traduceri; o barieră nouă cere întâi `ProbeGateSite` (bara stă unde banda e deja culoar) și
primește un `GateRepeater`.

## Probleme deschise, nereparate

- **Angkor, cu bariera: mai multe repuneri AI lângă furcă.** 11 față de 5 în 24 de curse
  (seed-urile 61–76 și 81–88). Niciuna nu e o izbitură în bară sau în semafor; sunt mașini
  înțepenite în `PoartaCopac_col` / trunchiuri și două ejectări. Cauză nelămurită. Ipoteza
  constructorului: podul închis 141 s din 180 ține AI-ul pe buclă, lângă trunchiuri. Nu
  investi în diagnostic înainte să știi că „podul coborât" rămâne.
- **Ha Long: AI-ul intră pe banda inundată și cu poarta închisă.** În ultimul tur cu
  eveniment, 70 din 70 de intrări au fost cu poarta închisă; fără eveniment, 33 din 75.
  Există și pe main. Evenimentul de maree abia se simte din cauza asta.
- **Bariera e o barieră rutieră cu dungi roșu-alb**, inclusiv în templul de pe Angkor. E de
  pilot; nu respectă „fiecare pistă e o lume".
- **Semaforul de pe Kyoto** are ~20 px văzut de sub podul acoperit, la 70 m de furcă.
- **`PaletteBox` ar desena cutiile cu fețele pe dos** (constructorul B, văzut într-o captură
  de aproape; ocolit doar la placă și la semafor). Neverificat independent. Dacă e adevărat,
  atinge toate hazardele făcute din cutii.
- **Eșecuri care există deja pe main**, rulate manual: `ProbeLaneClear` pe Ha Long (2 probe
  blocate, baza 1) și `ProbeLocalization` (un nume japonez tăiat cu 1 px în QUICK RACE). În
  `verify_local.sh` trec amândouă.
- Traducerile celor trei anunțuri n-au fost văzute de un vorbitor nativ.

## Capcane întâlnite aici

- **Un ceas de hazard nu se schimbă pe loc.** `EruptionCycle.period` schimbat în mijlocul
  ciclului arunca bombe fără bubuit; acum așteaptă fereastra liniștită. Orice eveniment nou
  intră prin avertismentul hazardului, nu prin `force_clock` / `set_clock`.
- **Un stâlp cu coliziune pus în gol la gura unei scurtături dă ejectări** (6 în 16 curse pe
  Kyoto): mașinile taie colțul pe acolo.
- **`shortcut_open()` schimbat lângă furcă răsucește decizia AI-ului.** De aceea se schimbă
  doar cu zona de decizie goală.
- **Punctele coapte pe bucla principală stau la ~2 m, nu la `bake_interval` = 3 m.**
  Distanțele pe buclă se iau cu `TimedGate.loop_index_from`, în metri reali.
- **Gărzile verzi nu spun că jucătorul vede ceva.** Prima variantă a plăcii era aproape
  invizibilă cu toate sondele trecute. Capturi: `Snapshot.tscn` cu `--gate-state=open|warn|closed`.
- **Editorul deschis modifică `project.godot` și un `.import`** în ambele worktree-uri. Nu le
  comite. Importul lasă și `*.import` nesupravegheate în `docs/`: adaugă fișierele pe nume.
- **Indici:** Kyoto e `--track=11`, Angkor `--track=16`; verifică eticheta pistei în log.

## Comenzi

Din worktree, cu `export TOY_RACER_SAVE_DIR=user://manual_save_<ceva>/` înainte de orice
rulare manuală:

```bash
G=/d/GameDev/Godot_v4.7-stable_win64_console.exe
$G --headless --fixed-fps 60 --path . res://tools/ProbeLapEvents.tscn
$G --headless --fixed-fps 60 --path . res://tools/ProbeTriggerGate.tscn
$G --headless --fixed-fps 60 --path . res://tools/ProbeGateSite.tscn -- --track=Track18
# captură, CU fereastră:
$G --path . res://tools/Snapshot.tscn -- --track=16 --frac=0.675 --gamecam --gate-state=closed
VERIFY_LOGS=/tmp/verify_piste_vii bash tools/verify_local.sh
```

A/B în `ProbeRace`: `--event-laps=3 --lap-events=0|1` pentru evenimente,
`--no-trigger-gate` pentru bariere. Minimum 16 seed-uri pe braț, rulări alternate.

## Ce nu e durabil

Logurile A/B și capturile au stat în scratchpad-ul sesiunii din 18 dec și pot dispărea.
Cifrele care contează sunt în descrierile PR-urilor #820 și #822.

## Restul listei din brainstorm, nealese

Dezvoltatorul a ales „Piste vii" dintr-o listă mai lungă. În ordinea recomandată atunci:
turbo hrănit din risc plus berbec pe turbo; modurile Eliminare și Sumo; șoferi cu stil propriu
de pilotaj și duel cu șeful fiecărei lumi. Niciuna nu e aprobată.
