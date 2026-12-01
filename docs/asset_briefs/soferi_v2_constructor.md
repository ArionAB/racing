# Soferi v2 — brieful comun al constructorului de figurina

> Pentru agentii care construiesc cate un sofer (figurina de pilot) in Blender,
> headless, din repo. Partea specifica (ce personaj, ce foaie, ce fisiere) vine
> in promptul agentului. Decizia dezvoltatorului (29 nov 2026): 12 soferi, cate
> unul per tara, in stil „figurina de vinil rotunjita", dupa foi de concept
> generate cu ChatGPT (`docs/asset_briefs/img/drivers/concept_*.png`).

## Ce faci

Construiesti UN sofer dupa foaia lui de concept, ca script Python reproductibil
care exporta un GLB. Foaia are 4 vederi: 3/4 din SPATE si de sus (mare, stanga —
asa vede jucatorul soferul in cursa), 3/4 din fata, lateral, spate. Tinta e ca
**silueta si blocurile de culoare** sa se citeasca la fel ca in foaie, intai din
spate (camera de joc), apoi din fata (garaj).

Stilul: forme NETEDE, rotunjite, ca o figurina de vinil. NU cutii, NU cuburi,
NU aspect de caramizi — dezvoltatorul a respins explicit varianta din blocuri
(„arata a lego"). Figurina veche (`toy_driver_parts.py`, `build_driver`) e din
cutii: de la ea iei DOAR cotele si articulatiile, nu forma.

## Unde lucrezi — reguli tari

- Worktree: `D:/GameDev/wt-soferi-tari` (ramura `soferi/cast-tari`). Alti
  constructori pot lucra IN ACELASI worktree, pe alte personaje.
- **Creezi doar fisierele tale** (cele din prompt). NU editezi `dio_lib.py`,
  `toy_driver_parts.py`, `garage_v2_parts.py`, `.tres`, `.gd`, documente. Daca
  iti lipseste ceva dintr-o biblioteca comuna, scrie functia local in scriptul
  tau si spune in raport.
- **Nu faci commit, nu faci stash, nu schimbi ramura, nu faci push.**
- **Nu porni Godot.** Nu opri niciun proces pe nume (`taskkill /IM` omoara
  editorul dezvoltatorului si pe ceilalti agenti); daca trebuie sa opresti un
  Blender al tau, doar pe PID-ul lui.
- Randarile se fac pe rand intre agenti: inainte de un build care randeaza,
  `mkdir D:/GameDev/.render_lock` (daca esueaza, asteapta 20 s si reincearca),
  iar dupa, `rmdir D:/GameDev/.render_lock`. Elibereaza-l MEREU, si la eroare.
- Fisierele temporare (decupari din foaie, incercari) stau in afara repo-ului.

## Contractul cu jocul (nu se schimba)

Il citesc `scenes/cars/driver.gd` (poza procedurala) si
`scenes/cars/toy_ragdoll.gd` (ragdoll). Citeste-le antetele.

- GLB cu **exact 7 noduri mesh**, copii directi ai radacinii, cu numele
  `Hips, Torso, Head, Arm_L, Arm_R, Leg_L, Leg_R`. Tot ce poarta personajul
  (palarie, mustata, epoleti, guler, manusi) e geometrie IN piesa de care tine,
  nu nod separat. Nimic nu leaga doua piese intre ele.
- Unitati: metri. Blender Z sus, **soferul cu fata spre +Y**, originea
  ansamblului pe SEZUT. Stanga soferului = Blender **-X** (`Arm_L`, `Leg_L`).
- Originea fiecarei piese e in ARTICULATIA ei (jocul roteste piesa in jurul
  originii). `driver.gd` citeste pozitiile de repaus DIN GLB (`_rest`), deci
  articulatiile nu sunt batute in cuie in joc: scheletul de mai jos e al
  figurinei v2 (runda 3), ales pe proportiile din foi, si e ACELASI la toti
  cei 12 soferi — il da biblioteca (`JOINTS`), nu-l schimba un personaj.

  | piesa | pozitie (x, y, z) |
  |---|---|
  | Hips | (0, 0, 0) |
  | Torso | (0, 0, 0.20) |
  | Head | (0, 0, 0.64) |
  | Arm_L / Arm_R | (∓0.30, 0.02, 0.56) |
  | Leg_L / Leg_R | (∓0.13, 0.10, 0.07) |

- Ce RAMANE fix fata de masini (scaunele, volanul si cockpiturile celor 10
  masini sunt reglate pe ele): originea pe sezut; pumnii la volan, centrul lor
  la ≈ (±0.31, 0.50, 0.56); cel mai jos punct ≥ -0.42 sub sezut; nimic in
  spatele lui y = -0.19 sub umeri; marginea exterioara a picioarelor la
  |x| ≤ 0.255 (pernele laterale ale scaunelor incep la 0.26).
- **Gabaritul corpului — proportii de figurina de vinil, nu de om.** Rundele 1
  si 2 ale pilotului au iesit desirate (cap mic, trunchi lung, picioare
  subtiri, ghete mici) si au fost respinse de coordonator:
  - cap: ovoid MARE, raza ~0.27 (diametru ~0.54), centrul la z ≈ 0.90, deci
    crestetul la ≈ 1.17 si barbia coboara peste guler (≈ 0.63);
  - trunchi: butoias SCURT si plin, z 0.20 .. 0.64, latime ≤ 0.54, adancime y
    intre -0.19 si +0.19. Linia taliei (cureaua, marginea de sus a
    pantalonilor) sta SUS, la z ≈ 0.30-0.34, pe piesa Torso: asa trunchiul
    vizibil ramane cam 0.6 dintr-un cap, ca in foi;
  - solduri: latime ≤ 0.52, y intre -0.19 si +0.20, z 0 .. 0.22;
  - brat: o SINGURA piesa rigida, aproape orizontala din umar pana la pumn;
    raza ~0.095-0.10, pumnul o bila de raza ~0.12;
  - picior: o SINGURA piesa rigida in L, GROASA: raza ~0.125 la coapsa, ~0.115
    la genunchi, ~0.105 la glezna; gheata mare si bulbucata (cam 0.34 lunga,
    0.25 lata, 0.20 inalta), varful ei la y ≤ 0.76.
- **Pe spate nu sta nimic**: spatarul scaunului e imediat in spatele trunchiului
  pana la umeri. Sub z = 0.62 nimic nu trece de y = -0.19.
- **Palarii, coafuri, casti — gabaritul MASURAT pe cele 10 masini**
  (`tools/blender/probe_driver_fit.py --envelope`, 29 nov 2026; marja de 3 cm
  e deja scazuta). Distante orizontale fata de AXA capului (verticala prin
  sezut), inaltimi fata de sezut. Tot ce tine de piesa `Head` sta in el:

  | inaltime z | in spate | in lateral | in fata |
  |---|---|---|---|
  | sub 1.25 (boruri, coafuri, casti) | ≤ 0.37 | ≤ 0.48 | ≤ 0.54 |
  | peste 1.25 (calote, creste, pompoane, pene) | ≤ 0.27 | ≤ 0.31 | ≤ 0.20 |

  Peste 1.25 nu exista plafon de inaltime in interiorul acestor raze. Cine
  strange: cusca buggy-ului (bara din fata fetei si acoperisul la 1.30) si
  arcul monster-ului (in spate si in jurul capului). Daca foaia cere mai mult
  (un bor mai lat, o caciula mai groasa), **gabaritul castiga**: micsoreaza
  sau ingusteaza forma si spune in raport cat ai taiat. Tine marimile palariei
  in constante sus in script.
  Verificarea finala, dupa export:
  `... run_build.py -- probe_driver_fit.py -- --fit assets/models/vehicles/<f>.glb`
  — cere „fits all cars at rest". Coloana „in miscare" va arata ciocniri de
  10-25 cm la orice sofer (si figurina veche le are): nu sunt de reparat.
- Bratele se misca in joc (volan ±16°, ridicate in aer, pumn scuturat), capul
  se intoarce pana la ±50° si se apleaca. Nimic de pe cap nu trebuie sa intre in
  umeri la o intoarcere de 50°; nimic de pe brat nu trebuie sa intre in trunchi.

## Biblioteca si exemplele (citeste-le inainte de orice)

Corpul e gata si APROBAT (pilotul, 29 nov 2026): `tools/blender/toy_driver_v2_parts.py`.
Docstringul de la inceputul fisierului e ghidul de folosire (cum se ruleaza,
cheile din SPEC, spatiile si conventiile, regulile de culoare, fiecare helper).
Doua exemple lucrate, comentate: `build_driver_luchador.py` (fara palarie, talie
sus, masca) si `build_driver_cowboy.py` (palarie lata, trunchi acoperit, vesta
in V, o derogare). Un personaj nou = un `build_driver_<id>.py` de ~80-120 de
linii pe acelasi tipar. **Nu schimbi scheletul, capul sau membrele**: sunt ale
bibliotecii, aceleasi la toti soferii.

- Talia: tors gol sau costum cu centura → talia sus (implicit); camasa, geaca,
  vesta, armura → `waist="covered"` (trunchiul acoperit pana jos, pantalonii
  incep pe solduri).
- Piese pe umeri (epoleti, placi de armura, umeri de geaca): pe piesa `Torso`,
  asezate DEASUPRA umarului, peste radacina bratului, pline ca in foi. (Prima
  regula le punea pe `Arm`, la cel mult 5 cm peste raza bratului: la garda
  regala si la samurai au iesit discuri mici pe latura bratului, nu umeri.)
  Gabarit: |x| ≤ 0.46, z ≤ 0.74, y intre -0.19 si +0.19; cer o derogare
  (`waive`) pe latimea trunchiului, cu motiv, raportata. Verifica in Blender ca
  bratul rotit ±16° (volan) si ridicat ~50° nu iese prin piesa. Gulere, esarfe,
  bretele: tot pe `Torso`. Mansete, bratari, manusi: pe `Arm`.
- Capcane platite de pilot: o variabila numita `face`, `brim`, `ball`, `collar`
  sau `beard` inlocuieste pe tacute functia bibliotecii; geometria din `extra`
  e in spatiul LOCAL al piesei; azimut pozitiv = dreapta soferului; formele in
  relief se stivuiesc dupa `lift`; borurile eliptice ies din gabarit intai pe
  diagonale; fisierele se scriu UTF-8.

## Culori — doar sloturi din paleta

Culoarea vine din UV pe atlasul de paleta: un bloc de culoare = fete cu slotul
lui. Fara texturi, fara text, fara materiale proprii.

| culoarea din foaie | slot (constanta dio_lib) |
|---|---|
| rosu #E54839 | `CAR_RED` |
| albastru #2C82E8 | `CAR_BLUE` |
| galben #F2D03C | `CAR_YELLOW` |
| alb #E9F2F0 | `FOAM_WHITE` |
| verde #3F7A3C | `TROPICAL_GREEN` |
| portocaliu #E8622D | `LAVA_ORANGE` |
| aproape negru #55535A | `VOLCANIC_BLACK` |
| maro inchis #4A3526 | `LOG_DARK` |
| gri-albastru #7692A8 | `PAINTED` |
| turcoaz #7FC4C9 | `ICE_TURQUOISE` |
| kaki #AF9F4E | `DRY_VEGETATION` |
| gri deschis #B8B4AC | `MARBLE_GREY` |
| gri inchis #696765 | `ASPHALT_EDGE` |
| piele 1 #E8C074 | `SAND_LIGHT` |
| piele 2 #C18446 | `ROCK_LIGHT` |
| piele 3 #915D27 | `SAND_SHADOW` |
| piele 4 #67421F | `ROCK_DARK` |
| maro mediu #835C34 (par, barba) | `WOOD` |

Un model de culori cu pete (dungi late, carouri mari) se face din GEOMETRIE:
taieturi in plasa pe granita culorilor, apoi slot per fata. Nu din textura.

## Fata

Aceeasi la toate personajele, simpla: doi ochi ovali inchisi la culoare,
sprancene, o gura dintr-o singura forma (zambet sau incruntare), fara dinti,
fara nas (doar daca foaia il are clar). Trasaturile sunt forme subtiri in
relief pe cap (≥ 1 cm in afara, ca sa nu palpaie cu suprafata capului), in
sloturi plate. Dispozitia (sprancenele, gura) o iei din foaie. Nu exagera
nicio trasatura a fetei sau a corpului: umorul vine din costum.

## Buget si netezire

- Tinta: **≤ 6000 de triunghiuri pe tot soferul**, pana la 7000 la personajele
  cu palarie mare, cu o nota in raport (ridicata de la 3000 dupa
  runda 1: la 8 laturi pe membru si 16 pe cap conturul iesea vizibil poligonal
  in vitrina garajului, unde soferul se vede de aproape; masinile au ~6500).
- Orice primitiva rotunda primeste explicit numarul de segmente (o sfera
  implicita are mii de triunghiuri). Repere: cap 24×14, membre 12 laturi,
  trunchi 20-24.
- Atentie: `finish(..., smooth_angle=None)` NU inseamna „neted peste tot”, ci
  FARA netezire (fatete). Pentru neted peste tot da un unghi mare (ex. 80).
- `finish(obj, bevel=..., smooth_angle=...)` din dio_lib face netezirea si AO-ul
  copt in vertex colors. Formele organice vor netezire pe toata suprafata;
  muchiile care trebuie sa ramana vii (bor de palarie, margine de armura) raman
  peste pragul de unghi.

## Bucla de lucru

```bash
cd D:/GameDev/wt-soferi-tari
D:/Blender/blender.exe --background --factory-startup \
    --python tools/blender/run_build.py -- build_driver_<id>.py 2>&1 \
    | grep -E "tris|GLB:|CONTRACT|PREVIEW|Error|Traceback|line "
python tools/blender/compare_driver_concept.py <id> <fisierul foii>
D:/Blender/blender.exe --background --factory-startup     --python tools/blender/run_build.py -- probe_driver_fit.py --     --fit assets/models/vehicles/driver_v2_<id>.glb 2>&1 | grep -E "VERDICT"
python tools/blender/verify_glb.py assets/models/vehicles/driver_v2_<id>.glb 6000 --origin=assembly
```

Portile, toate trei, pe GLB-ul final: `CONTRACT: OK` (derogarile cu motiv se
raporteaza), `VERDICT ...: fits all cars at rest`, si `verify_glb` doar cu
avertismentele asteptate (sloturile 14/15/16 „ilegale in decor” si „ansamblul
nu atinge solul”).

Apoi **deschide plansa** `snapshots/soferi_v2/<id>_vs_concept.png` (Read) si
compara foaia (sus) cu randarile tale (jos), vedere cu vedere. Scrie-ti cele 3
cele mai mari diferente de SILUETA / proportie / bloc de culoare si
corecteaza-le. Repeta. **Maximum 5 runde**; opreste-te mai devreme cand
diferentele ramase sunt de detaliu, nu de silueta.

Reguli de judecata, platite deja la masinile din garaj:

- Cotele vin din contract, NU din pixelii foii. Foaia da forma si proportiile
  dintre piesele costumului; corpul e cel din contract.
- „Se potriveste" se declara doar daca fiecare bloc important are aceeasi FORMA
  in toate cele 4 vederi, nu doar aceeasi culoare si pozitie. Constructorii
  declara potrivire prea devreme: deschide plansa si uita-te de fiecare data.
- Uita-te si la randarea `<id>_gamecam.png` (soferul la marimea din cursa):
  daca semnul personajului (palaria, casca, masca) nu se mai citeste acolo,
  mareste-l sau simplifica-l, nu adauga detaliu.

## Raportul (mesajul tau final, scurt)

- fisierele create;
- triunghiuri pe piesa si TOTAL; linia `CONTRACT: ...` din ultima rulare;
- gabaritul piesei `Head` (cat iese palaria/coafura in lateral, in spate, in
  sus fata de centrul capului) si constantele de marime din script;
- abaterile de la contract sau de la foaie, si de ce;
- ce n-ai reusit sa potrivesti cu foaia (sincer — coordonatorul decide);
- calea plansei finale `_vs_concept.png`.

## Cei 12 soferi livrati (30 nov 2026)

Toti trec cele trei porti si testul de aruncare (`ProbeEject -- --driver=<id>`).
`id` e cheia din save (`DriverData.id`) si nu se mai schimba dupa lansare.

| tara | id | nume afisat | GLB (`driver_v2_*.glb`) | tri | ce a taiat gabaritul / derogari |
|---|---|---|---|---|---|
| SUA | `cowboy` | Cowboy | cowboy | 5610 | borul ~1.7 capete lat (foaia ~2.2), scurt in spate; nodul bandanei +2 cm in fata pieptului |
| Japonia | `samurai` | Samurai | samurai | 5722 | garda cefei nu se evazeaza in spate (tetiera muscle-ului); semiluna aplecata 30°; placi de umar pe Torso |
| Germania | `bavarian` | Bavarian | bavarian | 5962 | pana mai ingusta si mai dreapta |
| Marea Britanie | `royal_guard` | Royal Guard | royal_guard | 5968 | caciula ~17% mai ingusta si ~35% mai putin adanca peste 1.25; epoleti pe Torso |
| Franta | `artist` | Artist | beret_artist | 5630 | bereta ~1.6 capete (foaia ~1.9), aplecare doar pe o parte; nodul esarfei +2 cm |
| Canada | `lumberjack` | Lumberjack | lumberjack | 5830 | nimic; gulerul mai mic decat in foaie |
| Australia | `swagman` | Swagman | bushman | 6944 | borul 0.46 lateral (foaia ~0.55); gulerul urca la 0.66; buget de palarie |
| Italia | `centurion` | Centurion | centurion | 6750 | creasta cat casca de lata (foaia: mai lata); placi de umar pe Torso; buget de palarie |
| Brazilia | `footballer` | Footballer | footballer | 6598 | parul cu ~12-15 cm mai jos decat in foaie; buget de palarie |
| Spania | `flamenco` | Flamenco | flamenco | 4966 | borul cu 10 cm mai scurt in spate; fara tocuri |
| Mexic | `luchador` | Luchador | luchador | 4926 | nimic |
| India | `cricketer` | Cricketer | cricketer | 5774 | nimic; cozorocul mai scurt decat in foaie |

Numele afisate si `swagman` in loc de „bushman” sunt alegerile coordonatorului
(„Bushman” e si numele vechi al poporului San), neconfirmate de dezvoltator.
Ramas deschis: verdictul dezvoltatorului in garaj si la volan; figurina veche
(din cutii) e inca cea implicita si cea de pe masinile AI.
