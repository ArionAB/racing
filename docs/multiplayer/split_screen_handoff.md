# Handoff: split-screen local (PC / Steam)

Scris 18 dec 2026, pentru o sesiune nouă de Claude Code. Citește-l întreg înainte
de primul fișier atins. **Adus la zi 19 dec 2026, a doua sesiune: începe cu
secțiunea următoare; cea de după ea e starea de dimineață.**

## A doua sesiune (19 dec 2026)

- **#818, #819 și #821 sunt în main** (19 dec, împreună cu #820 și #822,
  pistele vii). Rămân deschise #823 și #824.
- Conflictul de pe #823 (`race.gd`: main a adăugat evenimentele de tur
  `LapEvent` și tutorialul în bucla din care pasul 3 scosese `_wire_feedback`)
  e rezolvat prin merge: ascultătorii de tur se leagă o dată în `_setup_race`,
  iar anunțul merge pe HUD-ul și camera **fiecărui om** încă în cursă
  (`_human_camera`, lângă `_driver_hud`). Același merge e adus în #824.
- **Răspunsuri:** (1) a încercat cu `--splitscreen`: „funcționează bine și se
  vede bine” — `FOV_SCALE` / `HUD_SCALE` rămân 0,72. (3) #804 e în main din
  11 dec, deci ecranul de intrare se face pe QUICK RACE-ul nou. (2) sunetul și
  (4) recordurile: încă fără răspuns.
- **Cererea lui: alegerea 1 / 2 jucători la QUICK RACE.** Făcută pe ramura
  `feat/split-players` (din `feat/split-sound`): `PlayersSelector` în banda de
  jos, lângă RACE (pe PC în locul ștampilei; pe telefon nu apare),
  `GameState.quick_race_players` (doar pe sesiune) și
  `GameState.quick_race_seats`: P1 WASD + mașina și șoferul din garaj, P2
  săgeți + următoarea mașină **deschisă** și următorul șofer; manetele
  conectate merg câte una fiecăruia. `--splitscreen` doar preselectează 2;
  `debug_split` a rămas numai pentru sonde. Garda: `ProbePlayers`.
- Ce lipsește din pasul 5: GARAGE + CHOOSE DRIVER per om (acum P2 nu-și
  alege mașina), P1 / P2 pe rezultate și podium.

## Unde s-a oprit lucrul (19 dec 2026, dimineața)

Dezvoltatorul a oprit sesiunea aici („oprește aici momentan”). **Nu continua cu
cod nou până nu răspunde** la cele patru întrebări de mai jos: fiecare pas rămas
depinde de una dintre ele.

**Pașii 1–3 și baza pasului 4 sunt scriși, verificați și în PR-uri deschise.**
Niciunul nu e în main; `main` nu are nimic din split-screen. PR-urile sunt
stivuite (toate cu baza `main`, fiecare le conține pe cele dinainte), deci se
iau în ordinea asta:

| PR | Ramura | Ce aduce | `verify_local.sh` |
|---|---|---|---|
| #818 | `feat/gamepad` | condusul cu maneta | OK |
| #819 | `feat/gamepad-meniuri` | meniurile cu maneta | 107 OK, 2 sonde vechi picate; aduse la zi, rulate singure OK |
| #821 | `feat/split-humans` | mai mulți oameni în cursă, tastatura împărțită, ecarturi față de câștigător | 110 pași OK |
| #823 | `feat/split-screen` | ecranul împărțit sus/jos | 111 pași OK (+ un commit doar pe sonda nouă, rulată singură) |
| #824 | `feat/split-sound` | a doua vedere ascultă lumea | 112 pași OK |

**Nu face merge**: PR-urile le ia dezvoltatorul. Dacă `main` avansează, adu-l în
ramura din vârf și rulează iar `verify_local.sh` acolo.

Worktree-urile, amândouă importate (`.godot/` la zi), curate, fără nimic
necomis:
- `D:/GameDev/wt-gamepad` — pe `feat/split-screen` (b8ddf0cc);
- `D:/GameDev/wt-split` — pe `feat/split-sound` (vârful stivei). **Lucrul nou
  pornește de aici**, pe o ramură nouă din `feat/split-sound`.

Godot: `D:/GameDev/Godot_v4.7-stable_win64_console.exe`.

### Cum îl încearcă dezvoltatorul

Nu are manetă: joacă în doi doar pe tastatura împărțită. Meniul de intrare nu
există, deci pornirea e cu un comutator de probă, apoi QUICK RACE:

```
D:\GameDev\Godot_v4.7-stable_win64_console.exe --path D:\GameDev\wt-split -- --splitscreen
```

P1 (sus): WASD, Shift stâng DRIFT, Space TURBO, R RESET. P2 (jos): săgeți,
Shift drept DRIFT, Ctrl drept TURBO, Backspace RESET. Rulează pe save-ul lui
real (recordurile lui P1 se scriu).

**Până la 19 dec nu l-a încercat.** Nimic din pașii 1–4 nu a fost atins de un om
la tastatură sau la manetă: totul e pe evenimente sintetice și capturi din
fereastră. Primul lui test poate întoarce orice de aici; în special, dacă
tastatura lui nu raportează partea (stânga / dreapta) a lui Shift și Ctrl,
DRIFT-ul și TURBO-ul lui P2 nu merg.

### Întrebările rămase la dezvoltator (puse 19 dec, fără răspuns)

1. **Verdictul la tastatură** pe ecranul împărțit: cât de larg vede camera
   (`SplitScreen.FOV_SCALE`) și cât de mare e HUD-ul într-o jumătate
   (`SplitScreen.HUD_SCALE`). Amândouă 0,72, alese pe capturi.
2. **Sunetul în doi, după ureche**: cât de tare e mașina fiecăruia; vântul și
   turboul se aud acum dublat (câte unul per mașină, nepoziționale).
3. **Ecranul de intrare (pasul 5)**: pe QUICK RACE de acum, sau după verdictul
   lui pe #804, care redesenează QUICK RACE. Neînceput tocmai ca să nu fie
   făcut de două ori.
4. **Recordurile într-o cursă în doi**: acum le scrie P1, ca la un om. Rămâne
   așa sau cursele în doi nu scriu recorduri?

### Ce urmează, după răspunsuri

- **Pasul 5** (ecran de intrare, mașină și șofer per om): singurul pas neînceput.
  Când există, scoate `GameState.debug_split` și comutatorul `--splitscreen`.
- **Mixul de sunet** (restul pasului 4), după răspunsul 2.
- **`Environment` per vedere**: cea mai mare lipsă cunoscută a pasului 3 (ceața
  unui hazard albește și ecranul celuilalt om). Atinge fiecare hazard care ține
  `_env` / `_base`; de propus, nu de făcut din oficiu.
- **Pârghiile de performanță**, dacă testul lui arată că trebuie (cifrele sunt la
  pasul 3; de remăsurat întâi pe mașina liberă).

### Capcane plătite în sesiunea asta

- **Pe Dunele (pista 0, cea implicită a sondelor) un bolovan mobil traversează
  linia de start.** „Ține gazul și pleacă de pe grilă” ține de clipa apăsării.
  Sondele despart mașinile cu `car.respawn` la 80 m (`_send_ahead` în
  `ProbeSplitScreen` / `ProbeSplitSound`).
- `RenderingServer.frame_post_draw` nu vine niciodată în `--headless`: o sondă
  care îl așteaptă rămâne agățată. Pentru „după ce s-au mutat camerele”, sonda
  își pune `process_priority` mare și măsoară în `_process`.
- Fără fereastră, „fereastra” are 64×64 px: nu compara mărimi de vedere cu cifre.
- Camera stă la 16–22 m ÎN SPATELE mașinii ei: „camera e mai aproape de omul ei
  decât de celălalt” e fals când celălalt a rămas în urmă.
- `ambience_bed.gd` și `ambience_calls.gd` se încarcă și din unelte rulate cu
  `--script`, unde autoload-urile nu există: acolo `AudioManager` se caută cu
  `get_node_or_null("/root/AudioManager")`, nu pe nume.
- O clasă nouă (`class_name`) cere un `--headless --import` înainte ca scripturile
  care o folosesc să se parseze; tot importul generează `.uid`-ul, care e în git.
- `ProbeHUD` și `ProbeCameraSolid` nu sunt în `verify_local.sh`; prima se agață
  fără fereastră, a doua cere `--track=N`.
- Comutatorul se numește `--splitscreen`, nu `--split`: `ProbePerf` are `--splits=`.

## Decizia dezvoltatorului

- **Jocul se lansează și pe mobil (iOS + Android), și pe Steam.** Ambele platforme
  sunt la fel de importante: dezvoltatorul nu știe care va merge mai bine.
- **PC-ul și telefoanele joacă separat** (fără crossplay), și în multiplayer, și în
  clasamente.
- **Multiplayerul începe cu split-screen local, pe PC.** Online-ul vine după, pe
  aceeași fundație.
- CLAUDE.md trece multiplayerul la „Post-MVP (nu implementa fără să fie cerut)”.
  **Acum e cerut explicit** (18 dec 2026). Când aterizează primul PR, actualizează
  rândul acela din CLAUDE.md și adaugă split-screen-ul la „Mecanici core”.

### De ce split-screen înainte de online

1. **E fundația online-ului.** Ce cere split-screen-ul (mai mulți oameni într-o cursă:
   mașină, șofer, HUD, efecte, rezultate și podium per om, ecran de intrare) cere și
   online-ul. O mașină de la distanță e încă un jucător uman, cu un controller de
   rețea în loc de gamepad.
2. **Riscul.** Split-screen-ul nu are necunoscute. Online-ul are una care îl poate
   omorî: dacă îmbrâncelile cu masă (principiul 1) se mai simt bine la 50–150 ms
   întârziere. În split-screen toate mașinile stau în aceeași simulare, deci
   contactul rămâne la fel de bun ca acum cu AI-ul.
3. **Se testează la birou**: două gamepad-uri sau tastatura împărțită, fără server.
4. **Pe Steam, Remote Play Together** face din split-screen joc cu prietenii de la
   distanță, fără server. Folosirea lui după lansare e semnalul de cerere înainte de
   a investi în online.

Contraargumentul, asumat: pe telefon split-screen-ul nu există. Mobilul primește
multiplayer abia odată cu online-ul.

## Context din aceeași discuție (nu face parte din lucrarea asta)

- **Clasamente online per pistă (top 20): DA. Fantoma: NU** (cea din #564 rămâne în
  cod deocamdată, nu o extinde). Backendul e nedecis: Nakama pe un VPS (un singur
  sistem pentru clasamente, camere online și login Steam/Apple/Google) sau Supabase.
  Pe Steam, multiplayerul online poate merge pe releul și lobby-urile Steam (gratuite);
  serverul propriu e doar pentru mobil.
- Planul vechi de online, parcat și neaprobat: `docs/multiplayer/online_private_rooms_plan.pdf`.
- Memoria: `clasamente-online-steam-multiplayer.md`.

## Starea codului azi (verificată 18 dec 2026, main 599d4e93+)

- **Input: doar tastatură, zero gamepad.** `project.godot` [input] leagă WASD **și**
  săgețile pe aceleași acțiuni (`accelerate`, `brake`, `steer_left/right`, `drift`,
  `turbo`, reset pe R). Nu există niciun `InputEventJoypad*`.
  `PlayerController` (`scenes/cars/player_controller.gd`, 84 de linii) citește
  `Input.is_action_pressed(...)` global, plus touch-ul din `GameState.touch_*`.
- **Un singur om pe cursă.** `Race.player: Car` (`scenes/race/race.gd`, ~46 de
  referințe `player.`). `_spawn_cars()` face mașina 0 om
  (`is_player = true`, `GameState.selected_car` / `selected_driver_model()`, controller
  `PlayerController`), restul AI. Grila are cel mult 6 mașini (`PILOTS`, `ORDINALS`).
- **`Car.is_player` apare în 19 fișiere** și înseamnă de fapt două lucruri:
  - „e om” (logica de cursă, AI-ul care nu ocolește omul: `ai_controller.gd:2951`);
  - „pe el îl urmărește camera, lui i se dă feedback”: shake, sunet (`car_audio.gd`,
    `impact_sound.gd`), farurile reale (`car_lights.gd`), plus hazardele care albesc
    sau înnegresc **ecranul**: `fog_corridor_hazard`, `haboob_hazard`,
    `waterfall_hazard`, `cloud_rise_hazard`, `camera_zone` (comentariul spune
    explicit „camera e una singură”), `vine_curtain`, `gong`, `herd`, `bus_hazard`,
    `sliding_hazard`, `thunder_birds`.
  Cu doi oameni, cele două sensuri se despart. Asta e munca reală.
- **O singură cameră.** `_setup_race()` creează `ChaseCamera`, `Vignette`,
  `SpeedLines`, `RaceHUD` (un `CanvasLayer`), `LocationTelemetry`, `ImpactFeel`,
  `HapticsFeed`, `ImpactSound` și `RocketStartAudio`, toate legate de `player`.
  Erupția Stromboli scutură `camera`.
- **Efecte care caută „camera curentă”** cu `get_viewport().get_camera_3d()`:
  `scenes/hazards/rain_screen.gd`, `scenes/props/leaf_fall.gd`,
  `scenes/props/train_cue.gd`. Într-un `SubViewport` fiecare își găsește camera
  ecranului lui, dacă stă în viewport-ul potrivit. Verifică, nu presupune.
- **Rezultatele și podiumul** (`ResultsScreen`, `RacePodium`, `RaceGaps`) calculează
  ecarturile față de *jucător* și fac `podium.camera.make_current()`.

## Planul, în pași care aterizează separat

Fiecare pas: ramură proprie, PR, `bash tools/verify_local.sh` pe ramura cu main
adus în ea, sondă nouă cu sabotaj pe fiecare contract (convenția casei: o gardă care
n-a picat niciodată nu e gardă).

**Contractul de bază, la fiecare pas: cu un singur om, jocul rămâne identic.** Același
tipar ca `AiSkill.new()`: liniile de bază ale sondelor existente (ProbeRace,
ProbeTouchZones, ProbeDriftEntry etc.) nu se mișcă. Un singur jucător citește în
continuare **orice** tastă (WASD și săgeți) și orice gamepad.

### Pasul 1: gamepad (util singur, fără split-screen)

**Starea (18 dec 2026): pasul 1 e scris, în două PR-uri** — condusul
(`feat/gamepad`, PR #818) și meniurile (`feat/gamepad-meniuri`, stivuit pe
primul). S-a împărțit fiindcă meniurile ating 11 ecrane de UI și n-au nimic în
comun cu inputul de condus. Niciunul nu e verificat pe o manetă adevărată.

Făcut în primul PR:
- legăturile din `project.godot`; stick și triggere analogice, cruce prin rampa
  tastelor (`PlayerController`); Y = RESET (`Race._unhandled_input`); START =
  pauză, cu RESUME ales și navigare în lista de pauză (`RaceHUD`);
- butoanele de peste cursă (II, RESET) nu mai pot fi alese (`FOCUS_NONE`);
- garda `ProbeGamepad` (5 contracte, 9 sabotaje), în `verify_local.sh`.

Făcut în al doilea PR (meniurile):
- autoload-ul `PadFocus`: felul ultimului input (`pad_mode`), butonul implicit
  al fiecărui ecran, foile modale, și **un singur chenar de alegere** desenat
  peste orice ecran;
- toate ecranele de meniu se parcurg cu crucea / stick-ul, A, B: meniul
  principal, QUICK RACE, WORLD CUP, CAREER (cu foaia pistei), GARAGE (cu
  CHOOSE DRIVER), SETTINGS, invitația la tur, rezultatele, pauza;
- indiciile turului ghidat numesc butoanele manetei (Xbox / PlayStation /
  Nintendo);
- garda `ProbeGamepadMenus` (9 contracte, 7 sabotaje), în `verify_local.sh`.

Pentru pasul 2 (doi oameni): `PadFocus` are O alegere, a tuturor manetelor —
Godot ține un singur buton ales per viewport. Un lobby în care fiecare om își
alege mașina cu maneta lui NU se poate face cu focusul lui Godot; cere cursoare
proprii per jucător (sau alegere pe rând).

Ce s-a aflat pe drum:
- **`ui_accept` și `ui_cancel` NU au butoane de manetă în Godot 4.7**; doar
  săgețile `ui_*` au. A și B au fost adăugate în `project.godot`.
- **Godot nu alege singur un buton** când nu e niciunul ales: săgețile / crucea
  nu fac nimic până când ecranul nu dă `grab_focus()`. Fiecare ecran de meniu
  trebuie să-și aleagă un buton la deschidere (și doar când nu vine un deget:
  pe touch, un buton ales e un chenar în plus).
- **A = TURBO = „apasă butonul ales"** (la fel SPACE). Orice buton vizibil în
  cursă care poate primi alegerea e o capcană; sabotajul `focus` arată că A
  apăsa RESET-ul din HUD.
- **Vibrația era deja făcută**: `HapticsFeed._platform_output` pulsează toate
  manetele conectate. La pasul 2 trebuie legată de maneta omului, nu de toate.
- `throttle` parțial merge în fizică fără nicio schimbare (forța se înmulțește
  cu el); `throttle_input` e citit doar de sunet și de turul ghidat.
- O sondă care pornește o cursă cu AI pe grilă măsoară și îmbrânceala de la
  start: viteza după 1,5 s de gaz ieșea între 0,1 și 16 m/s. Maneta se măsoară
  cu `GameState.ai_count = 0` și în tick-uri de fizică, nu pe ceasul real.
- Neverificat pe o manetă adevărată: totul e pe evenimente sintetice. Zona
  moartă (0,2), curba stick-ului (liniară) și așezarea butoanelor așteaptă
  verdictul dezvoltatorului, cu maneta în mână.

Rămas pentru al doilea PR: meniurile cu maneta (mai jos) și indiciile turului
ghidat, care numesc taste (`TutorialOverlay.key_name`) — text nou, deci `.pot`
și cele șase `.po`.

Planul inițial al pasului:

Steam și Steam Deck îl cer oricum. Livrabil independent.
- Acțiunile primesc evenimente de joypad: stick sau D-pad pentru viraj, triggerele
  pentru gaz/frână (analogic, dacă `get_throttle()` acceptă valori parțiale; verifică
  ce face fizica cu `throttle` între 0 și 1), butoane pentru DRIFT / TURBO / RESET,
  Start pentru pauză. Zona moartă a stick-ului e export var.
- Meniurile se navighează cu gamepad-ul (focus pe `Control`-uri). E probabil mai mult
  de lucru decât pare: verifică fiecare ecran (meniu, QUICK RACE, GARAGE, foaia
  CHOOSE DRIVER, SETTINGS, pauză, rezultate).
- Vibrația gamepad-ului din `HapticsFeed` (`Input.start_joy_vibration`).
- Garda: evenimente sintetice (`Input.parse_input_event` cu `InputEventJoypadMotion`
  / `InputEventJoypadButton`) → comenzile `PlayerController`, pe controllerul real.
  Sabotaj: legătura scoasă pică.

### Pasul 2: mai mulți oameni în `Race`, încă pe un singur ecran

- `Race.humans: Array[Car]`. Păstrează `player` ca alias pentru `humans[0]`, ca diff-ul
  să rămână mic. `GameState` primește alegerea per om (mașină, șofer, dispozitiv).
- `PlayerController` primește **un dispozitiv**: gamepad N (citit cu `device`-ul din
  eveniment / `Input.get_joy_axis(device, …)`) sau o schemă de tastatură (P1 WASD + …,
  P2 săgeți + …; tastele de DRIFT/TURBO pentru P2 se aleg cu dezvoltatorul).
  Atenție: `InputMap` e global, iar acțiunile cu `device = -1` ascultă orice dispozitiv.
- Despărțirea sensurilor din `is_player`: rămâne „e om”, iar feedback-ul (shake,
  sunetul tău, efectele pe ecran) se leagă de **vederea** căreia îi aparține mașina,
  nu de un global.
- Garda: doi oameni cu controllere sintetice ajung la sosire, fiecare cu poziția,
  turul și rezultatul lui; inputul unuia nu mișcă mașina celuilalt (sabotaj: același
  dispozitiv pe amândoi → pică).

**Starea (18 dec 2026): făcut, pe ramura `feat/split-humans`** (PR #821,
worktree `D:/GameDev/wt-split`, stivuită pe `feat/gamepad-meniuri`), cu tot cu
tastatura împărțită și ecarturile față de câștigător.

Făcut:
- `HumanSeat` + `GameState.human_seats` (gol = un om, ca înainte);
  `Race.humans`, `player` = `humans[0]`; AI-ul umple grila până la 6;
- `PlayerController` cu sursă (`pad`, `keyboard`, `touch`): cu sursa lui citește
  pe dispozitiv (`Input.get_joy_axis` / `is_joy_button_pressed` /
  `is_physical_key_pressed`), după legăturile din InputMap;
- `Car.has_view` despărțit de `is_player` (31 de locuri de feedback mutate pe
  `has_view`; setter-ul lui `is_player` îl pune și pe el, ca sondele vechi și
  cursa cu un om să rămână neschimbate);
- start-rachetă, ceas de offroad, RESET (pe dispozitivul omului) și sosire per
  om; cursa se încheie când au trecut linia toți oamenii;
- tastatura împărțită: `PlayerController.KEYS_P1` / `KEYS_P2`,
  `HumanSeat.on_keys`. Shift stâng / drept se deosebesc doar prin
  `InputEventKey.location`, pe care `Input.is_physical_key_pressed` nu îl
  vede: controllerul cu taste proprii își ține singur tastele apăsate, din
  `_input` (și în pauză, altfel o tastă ridicată în pauză rămâne „apăsată");
- cu mai mulți oameni, ecarturile sunt față de câștigător
  (`_freeze_gaps_to_winner`; `RaceGaps` ține atunci urma capului cursei);
- garda `ProbeHumans` (6 contracte, 7 sabotaje).

Ce rămâne legat de un singur om și trebuie desfăcut la pașii 4–5 (HUD-ul,
camera, `ImpactFeel`, `SpeedLines` și mesajele s-au desfăcut la pasul 3):
- `ImpactSound` și tot sunetul ascultă din punctul omului 1;
- `has_view` e un bool: hazardele care albesc ecranul nu știu CARE vedere
  (vezi „un singur `Environment`” la pasul 3);
- sloturile fixe: `_progress[0]` (`player_progress_fraction`, citit de
  `DuskCycle`), `GameState.champ_points[0]`;
- recordurile de tur și de cursă le scrie doar `player`;
- `_ai_drivers` ferește doar șoferul primului om: un AI poate avea figurina
  celui de-al doilea;
- după sosirea lui, mașina unui om rămâne condusă de el până termină și
  ceilalți (fără pilot automat); ceasul din HUD merge mai departe.
- Neverificat pe o tastatură adevărată: dacă sistemul nu raportează partea
  (stânga / dreapta) a lui Shift și Ctrl, DRIFT-ul și TURBO-ul lui P2 nu merg.
  Pe Windows Godot 4.7 o raportează; de încercat la primul test cu doi oameni.

### Pasul 3: ecranul împărțit

**Starea (18 dec 2026): pasul 3 e scris**, pe ramura `feat/split-screen`
(stivuită peste pasul 2). Se joacă în doi pe o tastatură, de probă, fără meniu:

```
Godot_v4.7-stable_win64_console.exe --path <repo> -- --splitscreen
```

apoi QUICK RACE. P1 (sus): WASD, Shift stâng DRIFT, Space TURBO, R RESET.
P2 (jos): săgeți, Shift drept DRIFT, Ctrl drept TURBO, Backspace RESET. Omul 2
primește mașina și șoferul de după cele alese în garaj. `--splitscreen=pads`
pune oamenii pe manetele 0 și 1. Comutatorul e `GameState.debug_split`; dispare
când există ecranul de intrare (pasul 5).

Ce s-a construit (detaliile de cod sunt în CLAUDE.md, „Ecranul împărțit”):
`SplitScreen` (două `SubViewport`-uri pe lumea ferestrei, `TextureRect`, nu
container), camera omului 1 rămasă în fereastră și copiată sus, `RaceView`
pentru omul 2, HUD cu roluri (`FULL` / `GLOBAL` / `DRIVER`), feedback legat per
vedere (`Race._wire_feedback`), contrasens / OFF ROAD / săgeata de poziție /
timpi de tur per om, minimapa cu punctul galben al omului ei, zonele de cameră
pe camera fiecăruia, hit-stop stins, ieșirea din împărțire la podium. Garda:
`ProbeSplitScreen` (6 contracte, 8 sabotaje).

**Costul, măsurat** (18 dec 2026, fereastră 1600×900, vsync oprit, 4 s pe grilă
+ 4 s de mers, A/B alternat; mașina era încărcată și de o verificare completă,
deci cifrele absolute sunt pesimiste — se citește RAPORTUL):

| Pista | un om | doi oameni | desene | triunghiuri |
|---|---|---|---|---|
| Okinawa | 71–75 fps | 47–57 fps | 700 → 1.250 | 1,2M → 2,4M |
| Kyoto | 64–67 fps | 50–53 fps | 800 → 1.430 | 0,75M → 1,5M |
| Jodhpur | 41–43 fps | 30–35 fps | 1.150 → 2.400 | 1,6M → 3,35M |

Cu mașina liberă, o singură rulare: Kyoto în doi, la 1920×1080, 66–69 fps.

Adică **cam 30–50% în plus pe cadru**, nu dublu: pixelii sunt aceiași (două
jumătăți), se dublează geometria și desenele. Pârghiile, neatinse încă, în
ordine: umbra per vedere (distanță, o cascadă), `scaling_3d_scale` pe cele două
vederi, pragul de LOD (`mesh_lod_threshold`). De remăsurat pe mașina liberă
înainte de a alege una.

Ce NU e făcut în pasul 3 și trebuie știut:
- **Un singur `Environment` pentru amândouă vederile.** Ceața și albirea
  hazardelor (`fog_corridor_hazard`, `haboob_hazard`, `cloud_rise_hazard`) se
  aplică amândurora când ORICARE om e înăuntru; lumina de peșteră a
  `CameraZone` se stinge doar când sunt AMÂNDOI înăuntru (ceața de peșteră peste
  omul rămas afară i-ar lua drumul). Rezolvarea curată: `Environment` propriu
  pe camera fiecărei vederi (`Camera3D.environment`) și hazarde care scriu în
  cel al omului lor — atinge fiecare hazard care ține `_env` / `_base`.
- Ploaia de pe ecran și ștergătoarele (`rain_screen`, `wipers`) sunt pe toată
  fereastra, după omul 1.
- Farul real (`car_lights`, `GameState.real_headlight`) se aprinde la ambii
  oameni: două lumini pe pistele de noapte.
- Recordurile de tur și de cursă le scrie în continuare omul 1 și într-o cursă
  în doi (decizie de luat la pasul 5).
- Cu `has_view` la amândoi, sunetele „ale tale” (vânt, rulare, motor la
  volumul jucătorului) se aud pentru ambele mașini, iar restul lumii din
  punctul omului 1. E punctul de plecare pentru pasul 4, nu o decizie.
- Nimic din vedere nu e etichetat P1 / P2 (se știe după jumătate).
- Reglajele de calitate (MSAA, scara 3D, pragul de LOD) se copiază de pe
  fereastră la pornirea cursei: schimbate din SETTINGS în timpul unei curse în
  doi, ajung la cele două vederi abia la cursa următoare.
- `FOV_SCALE` și `HUD_SCALE` (0,72 amândouă) sunt alese pe capturi, nu la
  volan: verdictul e al dezvoltatorului.
- Neverificat cu un om adevărat la tastatură: totul e pe evenimente sintetice
  și pe capturi din fereastră (Dunele, Monument Valley, Okinawa).

Văzut în treacăt, NU din split (la fel cu un singur om): în numărătoarea
inversă, mașinile ținute pe loc (`freeze`) adună viteză în `linear_velocity`
(15–40 km/h pe vitezometru înainte de GO). De lămurit separat.

Planul inițial al pasului:

- Două `SubViewport`-uri (în `SubViewportContainer`-uri), **sus/jos** ca implicit
  (pentru curse e mai bun decât stânga/dreapta; confirmă cu dezvoltatorul). Al doilea
  primește `world_3d` de la primul: pista și fizica există o dată, se desenează de două
  ori.
- Per vedere: `ChaseCamera`, `Vignette`, `SpeedLines`, `RaceHUD` (CanvasLayer-ul stă în
  viewport-ul lui), minimap, efectele de ecran ale hazardelor, shake-ul de la erupție.
  FOV-ul și încadrarea camerei pe un ecran lat și scund trebuie reglate
  (`_fit_camera_to_player`).
- **Touch-ul e stins** în split-screen, iar opțiunea nu apare pe mobil
  (`OS.has_feature("mobile")`).
- **Performanța, măsurată, nu presupusă:** `ProbePerf` cu două vederi pe cele mai grele
  piste (Okinawa, 2,75M triunghiuri; Jodhpur; Kyoto). Pârghii, în ordine: umbre per
  vedere (`Track.theme_shadows`, distanța), `Viewport.scaling_3d_scale`, LOD bias.
  Nu promite 60fps fără cifră.
- Arhitectura merge pentru N vederi, dar **livrăm 2**. 2×2 pentru patru oameni vine
  mai târziu, dacă e cerut.

### Pasul 4: sunetul

**Starea (18 dec 2026): baza e scrisă**, pe ramura `feat/split-sound` (stivuită
peste pasul 3). Mixul rămâne de ales de dezvoltator, după ureche.

Întâi măsurătoarea cerută mai jos, pe Godot 4.7 (un `AudioStreamPlayer3D`, două
camere pe aceeași lume, vârful citit cu `AudioEffectCapture`):

| Așezare | stânga | dreapta |
|---|---|---|
| sursa lângă camera ferestrei; ascultă doar fereastra | 0,33 | 0,60 |
| la fel, cu fereastra `disable_3d = true` | 0,35 | 0,63 |
| sursa lângă camera din `SubViewport`, care NU ascultă | 0,00 | 0,00 |
| la fel, cu `audio_listener_enable_3d = true` pe `SubViewport` | 0,36 | 0,65 |
| sursa în stânga camerei A și în dreapta camerei B; ascultă doar A | 0,64 | 0,33 |
| la fel; ascultă doar B | 0,32 | 0,62 |
| la fel; ascultă amândouă | 0,61 | 0,61 |

Concluzii: (1) implicit ascultă **doar fereastra** — de aceea, până aici, tot
sunetul era din punctul omului 1; `disable_3d` nu-i ia urechea. (2) O vedere
poate asculta și ea, cu panoramarea ei. (3) Cu două ascultătoare, pe fiecare
canal rămâne **cel mai tare dintre ele, nu suma**: un sunet nu se dublează
când e aproape de amândoi, iar stânga/dreapta se pierde când cei doi îl aud
din părți opuse.

Ce s-a construit: jumătatea de jos ascultă (`SplitScreen.listen`), iar ce taie
jocul după distanță înainte să cânte ține cont de amândoi
(`AudioManager.extra_ears`: `in_range`, `CarAudio._near_camera`,
`AmbienceBed`, `AmbienceCalls`). Garda: `ProbeSplitSound`.

Ce rămâne, pentru urechea dezvoltatorului:
- Cu `has_view` la amândoi, straturile „ale tale” (vânt, șuierat, vocea de
  turbo — playere 2D, nepoziționale) cântă pentru ambele mașini la volumul
  jucătorului: două vânturi și două turbouri una peste alta. De ascultat dacă
  trebuie coborâte în doi.
- Motorul fiecăruia e 3D, pe mașină, la nivelul „player” (fără
  `ai_engine_offset_db`); fiecare îl aude de la camera lui.
- `ImpactSound` joacă lovitura „a ta” pentru oricare om.
- `train_cue` (șuieratul trenului) și `rain_screen` urmăresc tot camera
  ferestrei (omul 1).
- Muzica și numărătoarea inversă sunt comune, neschimbate.

Planul inițial al pasului:

- Cu două camere în aceeași lume, verifică întâi cum mixează Godot 4.7 sunetul 3D cu
  mai multe ascultătoare (`AudioListener3D` per viewport). Nu presupune.
- Varianta simplă, folosită de multe jocuri de curse: motorul fiecărui om centrat și
  la volumul „player”, AI-ul și lumea spațializate față de un singur punct. Decizia
  finală e a dezvoltatorului, după ureche (memoria `sunet-plan-ai.md` are regulile lui
  despre sunet).

### Pasul 5: meniul, rezultatele, podiumul

- **Doar în QUICK RACE.** Cariera, World Cup, contratimpul și turul ghidat rămân pentru
  un singur jucător.
- Ecran de intrare: „apasă A / Enter ca să intri”; fiecare om își alege mașina și
  șoferul (GARAGE + CHOOSE DRIVER per om). AI-ul umple locurile rămase până la 6.
- Rezultatele și podiumul: ambii oameni etichetați (P1 / P2), ecarturile față de care
  om, podiumul pe tot ecranul (se iese din split la sosire).
- Recordurile best-lap: cine le scrie în split-screen (propunere: fiecare om pe mașina
  lui, ca acum).
- **Text nou pe ecran = intrare în `localization/toy_racer.pot` și în cele șase `.po`**
  (EN sursă; ES, PT-BR, DE, FR, IT, JA; **fără română**). `ProbeLocalization` le
  verifică.

## Deciziile dezvoltatorului (18 dec 2026)

1. Ecranul împărțit: **sus / jos**.
2. **Doi oameni** la lansare. Patru nu aduc destul: scena s-ar desena de patru
   ori, fiecare om ar avea un sfert de ecran, și cer patru manete.
3. Tastatura împărțită: P1 WASD + Shift stâng (DRIFT) + Space (TURBO) + R
   (RESET); P2 săgeți + Shift drept + Ctrl drept + Backspace.
4. Cursa se încheie **când au trecut linia amândoi**.
5. Ecarturile de pe ecranul de rezultate: **față de câștigător**.

Rămâne de cerut: sunetul în split (pasul 4), după ureche.

Dezvoltatorul **nu are manetă** (18 dec 2026): pașii 1–2 sunt verificați doar
pe evenimente sintetice, iar el poate încerca jocul în doi numai pe tastatura
împărțită.

## Reguli de lucru (din memorie, toate s-au plătit)

- **Niciodată push pe main**; ramură + PR, merge doar prin PR (`team-workflow-branch-pr`).
- **Lucrează dintr-un git worktree separat**: working tree-ul principal e comun cu
  alte sesiuni (`shared-worktree-collision`). Rulează `df` înainte și pune-l pe
  discul cu loc: pe 18 dec 2026 D: avea 197 GB liberi și C: doar 15, invers față
  de 11 dec (`disc-d-plin-worktree-pe-c`). Un worktree importat ocupă ~5 GB, iar
  cache-ul `.godot/` copiat din alt worktree scurtează importul. Niciodată `git stash`
  (`git-stash-partajat-intre-sesiuni`).
- **Godot se oprește doar pe PID-ul tău**, niciodată `taskkill /IM`: omoară editorul
  dezvoltatorului și alți agenți (`nu-opri-godot-pe-nume`).
- Sondele rulate manual cer `TOY_RACER_SAVE_DIR`, altfel scriu în save-ul real
  (`sonde-manuale-cer-save-dir`).
- ProbeRace e nedeterminist (Jolt multithread): compară distribuții A/B, nu o rulare
  (`proberace-nedeterminism`).
- Fizica e produsul: verdictul de feel e al dezvoltatorului, la volan. „Sonda trece”
  nu înseamnă „e bine”.
- CI-ul GitHub e doar manual; build-ul iOS doar la cererea explicită a
  dezvoltatorului (`actions-doar-la-comanda`, `build-ios-doar-la-cerere`).
- Dezvoltatorul e web developer, la primul joc: explică conceptele de gamedev
  (viewport, listener, zonă moartă) când apar. Scrie-i în română.

## Primul lucru de făcut în sesiunea nouă

1. Citește CLAUDE.md din `D:/GameDev/wt-split` (cel din `main` nu are secțiunile
   de split-screen), apoi acest fișier, începând cu „Unde s-a oprit lucrul”.
2. Verifică starea: `gh pr list --state open`, `git -C D:/GameDev/wt-split status`.
   Dacă vreun PR din stivă a intrat sau `main` a avansat, adu `main` în vârf.
3. Întreabă-l pe dezvoltator dacă a încercat jocul în doi și ia-i răspunsurile la
   cele patru întrebări. Abia apoi cod.
