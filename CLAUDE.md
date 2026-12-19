# CLAUDE.md — Toy Racer (titlu de lucru)

## Ce construim

Racer 3D arcade cu mașinuțe de jucărie, în spiritul Ignition (1997): chase cam,
piste compacte cu personalitate (dealuri, sărituri, scurtături, obstacole
mobile), îmbrânceli cu masă între mașini și drift-boost în stil CTR.
**Fără arme/items** — diferențierea față de Beach Buggy Racing & co e condusul
pur plus haosul fizic, nu proiectilele.

- **Engine:** Godot 4.7 (GDScript)
- **Perspectivă:** 3D low-poly, chase cam (camera în spatele mașinii)
- **Target:** mobile-first (Android + iOS), 60fps constant pe device mid-range
- **Dezvoltator:** web developer solo, primul proiect de gamedev — explică
  conceptele de gamedev/3D când apar, nu presupune experiență
- **Istoric:** proiectul a crescut din spike-ul de evaluare 2D-vs-3D. Jocul
  2D top-down din `d:\GameDev\racing` rămâne sursă de port pentru mecanici
  deja construite: drift CTR, AI, race flow, pauză/setări, audio.

## Principii de design (acestea decid orice trade-off)

1. **Fun-ul vine din fizică + pistă, nu din items.** Bumping cu masă (mașina
   grea împinge, cea ușoară zboară), sărituri cu airtime, hazarde mobile,
   scurtături prin off-road lent. Contactul între mașini e mecanică, nu bug.
2. **Turbo-ul e resursă, tu decizi când** (modelul Ignition, ales explicit
   de dezvoltator după playtest în locul drift-boost-ului CTR): o bară care
   se încarcă din mers (mult mai repede în drift) și pe care o arzi când
   vrei ținând TURBO. Skill de decizie (pe ce dreaptă, înaintea cărei
   sărituri, la ce depășire), nu de timing la viraj. Drift-ul e handbrake
   pur — unealtă de viraj care hrănește bara.
3. **Piste scurte cu personalitate.** Fiecare pistă are un "gimmick" memorabil
   (barieră mobilă, tren, pod). Alternanță drepte/viraje, elevație folosită
   agresiv (creste care te aruncă în aer), scurtături risc/recompensă.
4. **Mașini cu identitate.** Presetări cu stiluri distincte (viteză/grip/masă),
   nu upgrade-uri numerice. Alegerea mașinii = alegerea stilului de joc.
5. **AI onest.** Fără viteză trișată. Variație prin linii diferite și
   performanță ușor diferită, vizibil corectă.
6. **Juice peste tot** (filozofia din 2D): screen shake, înclinarea caroseriei,
   FOV cu viteza, particule, pitch de motor variabil.
7. **Accesibil în 10 secunde, adânc în 10 ore.** Curse de 2-3 minute, burst
   play, fără sisteme care blochează jocul.

## Mecanici core (MVP)

- **Fizică întreagă** pe `RigidBody3D` cu suspensie pe raycast ✔ (pivotul din
  aug 2026, #261: 4 roți cu arc + amortizor, forțele de cauciuc la sol —
  ruliul/tangajul/legănarea ies din fizică; grip lateral amortizat și direcție
  arcade păstrate; suspensia e identitate per mașină în `CarData`)
- Pante, gravitate, sărituri, iarbă lentă (45%), pereți doar pe exterior +
  secțiuni înălțate ✔
- Bumping cu masă ✔ (de tunat)
- Hazarde mobile (`SlidingHazard`) ✔ (de transformat în familie de scene)
- 3 AI cu waypoints, drift, anti-blocaj ✔ (de rafinat)
- Presetări de mașini ✔ (de mutat în resurse `CarData`)
- Turbo Ignition: bară care se încarcă din mers (accelerat de drift), arsă
  la cerere cu butonul TURBO ✔
- Drift cu feel de arcade ✔ (oct 2026, feedback de la volan: „frâna de mână
  doar frânează și înclină mașina"). Trei schimbări în `_apply_driving`, toate
  cu export vars: **maparea CTR** — în drift volanul alege *raza*, nu sensul
  (`drift_arc_wide`…`drift_arc_tight`), iar contravolanul prinde spatele cu
  inerție (`drift_yaw_inertia`), nu-l întoarce; **unghiul rămâne și la viteză
  de cursă** (`drift_arc_tight_top`, nu zero); **impulsul pierdut prin
  frecarea laterală se întoarce** scalat cu gazul (`drift_momentum_keep`):
  cu gaz driftul ține viteza (powerslide), cu ▼ frânezi derapând. De aceea
  **DRIFT implică gaz** (vezi touch, mai jos): altfel, pe un singur deget,
  fiecare drift era o frânare.
  Juice: rotație vizuală în plus pe model, tresărire la ieșire + ciripit,
  scrâșnet după alunecare, bara de turbo pulsează. Garda: `ProbeDriftEntry`
  (4 contracte, fiecare cu sabotaj care pică).
- Countdown + rocket start (ține TURBO în ultima secundă), poziții live ✔
- **Niveluri AI BRONZE / SILVER / GOLD** ✔ (nov 2026, #682): resursa `AiSkill`
  (`scenes/cars/ai_skill/`) ține DOAR cum se conduce (marja în viraj, cât apasă
  pe drept, linia, drift, turbo, scurtătura, depășirea, greșelile vizibile);
  niciun câmp nu atinge mașina (principiul 5). Selector în QUICK RACE și WORLD
  CUP; cariera și sondele rămân pe profilul implicit (`AiSkill.new()` = AI-ul
  de dinainte, bit cu bit — pe el stau liniile de bază). Gărzi:
  `ProbeAiSkillWiring` (în verify) și `tools/ai_skill_gap.sh` (ecartul pe tur,
  unealtă lungă).
  - **Zarul de nivel** (nov 2026, cererea dezvoltatorului: „mereu un pariu, ca
    un zar cu 6 fețe"). Două câmpuri în `AiSkill`, în fețe din 6:
    `hazard_dice` — câte fețe îl fac să CITEASCĂ un hazard mobil (Bronz 3,
    Argint 4, Aur 5) — și `shortcut_dice` — câte îl trimit pe scurtătură
    (Bronz 1, Argint 2, Aur 3). Zarul de hazard se dă **o dată per trecere,
    per hazard**; pe o față pierzătoare pilotul trece pe nevăzute, pe linia
    lui, și poate scăpa sau nu (onest: zarul îi ia informație, nu-i dă). Zarul
    de scurtătură se dă **la fiecare apropiere de furcă**, nu o dată pe cursă.
    Nivelurile stau între 1 și 5 fețe — niciodată sigur, niciodată imposibil;
    0 = fără zar = profilul implicit. **Zidurile nu sunt pariuri** (ușa de
    piatră, decorul cu o singură fantă, tramvaiul din sensul cursei, banda
    închisă a scurtăturii): lista e la `AIController._reads_hazard`. După o
    repunere pilotul citește hazardul care tocmai l-a prins (fără bucle de
    repuneri). Garda: `ProbeAiDice` (în verify, 4 sabotaje).
- **World Cup** ✔ (oct 2026; a patra cupă nov 2026): 4 cupe × 4 curse
  (`scenes/world_cup/data/`) = cele 16 piste de lansare, puncte cumulate
  6-5-4-3-2-1 (`GameState.CHAMP_POINTS`). La fiecare cupă nouă adversarii
  sunt trași aleatoriu din garaj, **niciodată aceeași mașină de două ori**
  (nici a jucătorului) — `GameState.draw_ai_lineup`. Pe dinafară doar
  bancurile de test: Dunele, Okinawa manual. A patra cupă (Ha Long, Carrara,
  San Francisco, Angkor) e și lumea 4 a carierei
  (`scenes/career/data/world_4.tres`). Garda: `ProbeWorldCup`.
  - **Cupa salvată: CONTINUE / RESET** (19–20 nov 2026). Un save per cupă
    **și per nivel AI** în `world_cup.cfg` (`WorldCupSave`, secțiuni
    `cup:<cupă>:<nivel>`, pe id-uri): cursa următoare, punctele, adversarii,
    mașina. **Selectorul de nivel alege ce save arată fiecare cutie**; o cursă
    rulează mereu pe nivelul save-ului ei, deci nu poți începe pe BRONZE și
    termina pe GOLD. Se scrie la rezultatele fiecărei curse (nimic înainte de
    prima terminată), se șterge după ultima; ieșirea din mijlocul cursei nu
    contează. CONTINUE reia cupa cu mașina ei; RESET cere două atingeri (SURE?,
    3 s; schimbarea nivelului îl dezarmează) și șterge doar (cupă, nivel).
    Save nepotrivit = absent. Garda: `ProbeWorldCupSave`.
- **Podium după fiecare cursă** ✓ (dec 2026, după macheta dezvoltatorului):
  la 1,5 s după sosire, o tăietură pe întuneric urcă primele trei mașini pe un
  podium pus de-a latul șoselei, lângă linia de start, cu pista ca fundal
  (`RacePodium`, `scenes/race/podium/`). Pe trepte stau **modelele mașinilor
  din cursă** (`Car.retire_to_display`; corpurile rămân oprite și nevăzute), nu
  copii. Podiumul e doar imagine, fără coliziune: corpurile mobile care intră
  în scenă se ascund, poarta de start la fel, iar noaptea se aprinde o lumină
  de umplere. Ecranul e `ResultsScreen` (`scenes/ui/`): banda cu titlul,
  cartonașul pistei, câte o etichetă deasupra fiecărei mașini, panoul din
  dreapta și butoanele jos-dreapta — surde 0,8 s, fiindcă stau sub degetul care
  ținea gazul.
  - **Cursă rapidă și carieră: ordinea sosirii cu ecartul față de jucător.**
    Exact pentru cei din față (minus), estimat pentru cei din spate (plus: de
    cât timp ai trecut tu prin locul în care se află ei — ecartul de pe pistă,
    `RaceGaps`), înghețat în clipa sosirii tale, ca și ordinea.
  - **Cupă: clasamentul cupei** (punctele cursei, „+6”, și totalul), iar
    ecranul final urcă pe podium primii trei ai cupei, nu ai ultimei curse.
  - **Treptele sunt blocuri de piatră** (`PodiumBlock`, cerute de dezvoltator
    după machetă): muchii rotunjite și ciobite, cifra în relief, cununa de
    lauri la locul 1. Uzura e pictată în `podium_stone.gdshader` — **pete
    late, cerute explicit**, nu stratul de granulație stins pe obiecte; nu se
    ia drept precedent pentru decor.
  - Gărzi: `ProbePodium` (6 sabotaje) și `ProbeRaceGaps` (3 sabotaje).
- Touch controls: **numai butoane** — ◀ ▶ viraj (stânga-jos), ▲ gaz și ▼
  frână/marșarier (dreapta-jos, ca o pereche de pedale), TURBO/DRIFT pe rândul
  de deasupra lor ✔ — validat pe iPhone (oct 2026, trei iterații).
  - **Jumătățile de ecran au fost scoase.** Virau mașina la orice atingere pe
    display (deget sprijinit, palmă), și se simțea ca și cum jocul trage de
    volan singur. Zona de viraj e discul ◀ ▶ plus o **margine de 24 px**
    (`STEER_TOUCH_PAD`, revenită la cererea dezvoltatorului: degetul care cade
    lângă buton trebuie să vireze), iar discurile stau la 40 px unul de altul.
    Un deget pus în altă parte rămâne mort chiar dacă alunecă peste săgeți.
  - **Auto-accelerate scos** (orice deget = gaz): cu el, butonul ▲ n-ar fi
    făcut nimic. Accelerația e explicită.
  - **▼ e și frână și marșarier**, nu două butoane: în fizică e aceeași
    comandă — `throttle < 0` frânează cât mergi >2 m/s și devine marșarier sub
    `reverse_speed` (vezi `_apply_driving`). Frâna bate gazul dacă ții ambele.
  - **TURBO implică gaz** (altfel arzi bara stând pe loc) și **DRIFT implică
    gaz** (26 oct 2026, după trei schimbări de sens: #552 gaz → #559 fără →
    #578 frână → gaz). Motivul e același: toate butoanele de acțiune stau sub
    degetul mare drept, deci nu poți ține ▲ și DRIFT odată. Iar din #579
    driftul ține viteza *doar cu gaz*: măsurat la 85% din vmax după 1 s de
    drift, cu gaz păstrezi 99%, pe inerție 27%, cu frână 9% și mașina întoarsă
    cu spatele — adică pe telefon fiecare drift era o oprire de urgență, în
    timp ce AI-ul (care drifteză cu gaz) părea că n-are nicio problemă.
    Virajul strâns vine din arcul CTR, nu din frânare; cine vrea să frâneze
    derapând ține ▼ (frâna bate gazul). La fel pe tastatură, ca testul de pe
    desktop să simtă ce simte telefonul.
  - Garda `ProbeTouchZones` verifică maparea atingere→comandă (inclusiv că
    zonele goale nu mai dau nimic), că discurile apăsate împreună nu se ating,
    și matricea de accelerație — măsurată pe `PlayerController` real.
- **Manetă (gamepad) la condus** ✔ (dec 2026, pasul 1 din split-screen; Steam
  și Steam Deck o cer oricum). Legăturile stau în `project.godot` [input]:
  stick stâng sau cruce = viraj, RT / LT = gaz / frână, X sau RB = DRIFT, A sau
  LB = TURBO, Y = RESET, START = pauză.
  - **Două feluri de comenzi, tratate diferit** (`PlayerController`). Cele
    *digitale* (taste, cruce, butoane touch) dau -1/0/+1 și trec prin rampa de
    volan. Cele *analogice* (stick, triggere) dau orice valoare între 0 și 1 și
    trec direct, doar cu zonă moartă: `stick_deadzone`, `stick_curve`,
    `trigger_deadzone`. Fizica înmulțea deja forța cu `throttle`, deci jumătate
    de trigger = jumătate de forță. De aceea stick-ul are acțiunile lui
    (`steer_stick_left/right`), separate de `steer_left/right`.
  - **DRIFT cere gaz întreg și peste un trigger apăsat pe jumătate.** Altfel
    gazul ar sări de la 10% la 100% când ridici degetul de pe trigger (regula
    „DRIFT implică gaz" pornește la zero gaz). Cine vrea mai puțin în drift
    frânează cu LT: frâna bate gazul.
  - **`ui_accept` / `ui_cancel` nu au butoane de manetă în Godot 4.7** (doar
    săgețile `ui_*` au cruce și stick). A și B sunt adăugate în `project.godot`,
    care de aceea repetă și tastele implicite.
  - **B închide pauza, dar nu o deschide**: în cursă stă sub degetul mare,
    lângă TURBO și DRIFT. Pauza deschisă din tastatură sau de pe manetă pornește
    cu RESUME ales; deschisă cu degetul nu alege nimic.
  - **A e și TURBO, și „apasă butonul ales"** (ca SPACE pe tastatură). De aceea
    butoanele de peste cursă (II, RESET) au `FOCUS_NONE`: alese după un clic de
    mouse, primul TURBO ar fi pus pauză sau ar fi cerut o repunere, care costă
    bonusul NO RETRY. Godot nu alege singur un buton când nu e niciunul ales,
    deci stick-ul și crucea (care sunt și săgețile meniurilor) nu fac nimic în
    HUD; un ecran care vrea manetă trebuie să dea el `grab_focus()`.
  - Vibrația mergea deja: `HapticsFeed` trimite pulsurile și la manetele
    conectate.
  - Garda: `ProbeGamepad`, pe evenimente sintetice (5 contracte, 9 sabotaje);
    contractul E ține regula veche înghețată — fără manetă, tastele și touch-ul
    dau bit cu bit ce dădeau înainte.
- **Meniurile cu maneta sau cu tastatura** ✔ (dec 2026, a doua jumătate a
  pasului 1). Cruce / stick / săgeți mută alegerea, A / Enter apasă, B / Esc
  închide. Totul trece prin autoload-ul `PadFocus`
  (`scripts/autoload/pad_focus.gd`):
  - **`pad_mode`** ține minte felul ultimului input. După o atingere sau un clic
    e fals și jocul arată exact ca înainte: niciun buton ales, niciun chenar.
    După o săgeată / cruce / A e adevărat.
  - **Butonul implicit**: fiecare ecran își marchează unul
    (`PadFocus.mark_default`); cât `pad_mode` e adevărat și nimic nu e ales,
    `PadFocus` îl alege pe cel al ecranului de deasupra. Prima apăsare doar
    alege, nu apasă și nu sare peste el. Un ecran nou nu dă `grab_focus()`
    singur — doar își marchează butonul.
  - **Chenarul alegerii e UNUL, desenat de `PadFocus`** peste orice ecran (alb
    cu margine închisă, ca să se vadă și pe hârtia meniului, și pe panourile
    închise). Stilurile de focus ale butoanelor rămân cum erau (multe sunt
    `StyleBoxEmpty`); nu se pune chenar per buton.
  - **Foile modale** (invitația la tur, CHOOSE DRIVER, foaia pistei din
    carieră) cheamă `PadFocus.open_modal` / `close_modal`: ecranul de dedesubt
    iese din navigare (`focus_behavior_recursive`), altfel crucea coboară pe
    butoanele lui.
  - **Un buton care se poate apăsa trebuie să se poată și alege.** Garda pică
    pe orice `BaseButton` / `Range` vizibil cu `FOCUS_NONE` (în afară de
    înapoi / închide, care au B). Excepțiile deliberate: butoanele de peste
    cursă și SKIP / CONTINUE din turul ghidat (A e TURBO), iar butoanele de pe
    ecranul de rezultate, surde 0,8 s și pentru A.
  - Garajul și CHOOSE DRIVER se **răsfoiesc**: cartonașul ales urcă singur în
    vitrină, iar A pe el îl selectează. B în SETTINGS deschis din pauză duce
    înapoi la lista de pauză, nu închide pauza.
  - **Indiciile turului ghidat numesc butoanele manetei** după ce ai atins-o,
    pe numele familiei ei (Xbox / PlayStation / Nintendo, din numele raportat
    de manetă; `TutorialOverlay.pad_name`).
  - Nu se poate încă: licențele din CREDITS se deschid doar cu degetul / mouse-ul
    (lista se derulează cu stick-ul); SKIP din tur nu are buton pe manetă
    (ieșirea e pauză → MENU).
  - Garda: `ProbeGamepadMenus` — parcurge meniul real numai cu evenimente de
    manetă (9 contracte, 7 sabotaje).
- **Mai mulți oameni într-o cursă** ✔ (dec 2026, pasul 2 din split-screen;
  fundația — ecranul împărțit e punctul următor, meniul de intrare lipsește).
  - **`GameState.human_seats`** (`HumanSeat`: mașină, șofer, manetă, tastatură,
    touch). **Gol = un singur om, ca întotdeauna**; doar cursa rapidă îl citește
    (cupa, cariera, contratimpul și turul ghidat rămân pentru un om:
    `Race._human_seats`). Oamenii ocupă primele locuri de pe grilă, AI-ul
    umple restul până la 6.
  - **`Race.humans`**, cu `Race.player` = `humans[0]`: omul urmărit de cameră și
    de HUD. Start-rachetă, ceas de offroad, RESET și sosire merg pe fiecare om;
    recordurile, cariera și bonusul rămân ale lui `player`.
  - **`PlayerController` are o sursă** (`pad`, `keyboard`, `touch`). Implicit
    ascultă de oriunde și citește acțiunile din InputMap, ca înainte. Cu sursa
    lui, citește **pe dispozitiv**, după aceleași legături din `project.godot`:
    acțiunile din InputMap ascultă de toate dispozitivele deodată, deci
    `Input.is_action_pressed` nu poate despărți doi oameni.
  - **`is_player` s-a despărțit în două.** `Car.is_player` = „e condusă de un
    om” (logica de cursă, AI-ul, rândurile din rezultate). `Car.has_view` = „o
    vedere o urmărește”: sunetele „ale tale”, albirea ecranului în ceață,
    zguduitul camerei, farul real. Cod nou de feedback întreabă `has_view`, nu
    `is_player`. A pune `is_player` pune și `has_view` (un om = vederea lui);
    au vedere oamenii care încap pe ecranul împărțit (`SplitScreen.VIEWS`).
  - **Tastatura împărțită** (tastele alese de dezvoltator, 18 dec 2026):
    P1 pe WASD, Shift **stâng** = DRIFT, Space = TURBO, R = RESET; P2 pe săgeți,
    Shift **drept** = DRIFT, Ctrl **drept** = TURBO, Backspace = RESET
    (`PlayerController.KEYS_P1` / `KEYS_P2`, `HumanSeat.on_keys`). `Input` nu
    știe care Shift e apăsat — partea tastaturii vine doar în eveniment — deci
    omul cu taste proprii își urmărește singur tastele (`_keys_down`). Cu un
    singur om, WASD și săgețile rămân amândouă ale lui.
  - **Cursa se încheie când au trecut linia toți oamenii** (decizia
    dezvoltatorului); timpul jucătorului e al sosirii lui. Pe ecran oamenii sunt
    P1 / P2.
  - **Cu mai mulți oameni, ecarturile de pe ecranul de rezultate sunt față de
    câștigător** (decizia dezvoltatorului), nu față de jucător ca la un om:
    câștigătorul are timpul cursei, ceilalți un plus (`_freeze_gaps_to_winner`;
    urma ținută de `RaceGaps` e atunci a capului cursei).
  - Vibrația merge la maneta omului urmărit (`HapticsFeed.pad`).
  - **Doi oameni la lansare** (decizia dezvoltatorului); codul nu presupune
    doi, dar ecranul împărțit se construiește pentru doi.
  - Lipsesc: sunetul per om și meniul de intrare.
  - Garda: `ProbeHumans` (6 contracte, 7 sabotaje).
- **Ecranul împărțit, SUS / JOS** ✔ (dec 2026, pasul 3 din split-screen;
  decizia dezvoltatorului: sus/jos, doi oameni). Încă fără meniu: se pornește
  de probă cu `-- --splitscreen` (tastatura împărțită) sau `-- --splitscreen=pads` (două
  manete), apoi QUICK RACE — `GameState.debug_split`.
  - **`SplitScreen`** (`scenes/race/split_screen.gd`): două `SubViewport`-uri
    pe **lumea ferestrei** (`world_3d` comun) — pista, mașinile și fizica există
    o dată, se desenează din două puncte. Fereastra nu mai desenează 3D
    (`disable_3d`), altfel scena s-ar desena de trei ori. Imaginile sunt
    `TextureRect`, nu `SubViewportContainer`: cu întinderea `canvas_items` a
    proiectului containerul ar randa la 1280 px și ar mări imaginea.
  - **Camera omului 1 rămâne în fereastră**, nedesenată, iar jumătatea de sus o
    copiază (`SplitScreen.mirror`): de camera ferestrei ascultă sunetul și tot
    ce caută „camera curentă” (`get_viewport().get_camera_3d()`). Omul 2 are
    `ChaseCamera`-ul lui în jumătatea de jos (`RaceView`, ținut în
    `Race._views`). Unghiul ambelor e strâns (`SplitScreen.FOV_SCALE`): `fov`
    e cel vertical, iar pe o jumătate lată marginile s-ar întinde.
  - **HUD-ul are roluri** (`RaceHUD.Role`): `FULL` cu un om (neschimbat);
    pe ecranul împărțit unul `GLOBAL` pe fereastră — pauza, rezultatele,
    tăietura spre podium — și câte unul `DRIVER` în fiecare jumătate, desenat
    micșorat (`SplitScreen.HUD_SCALE`): loc, tur, viteză, turbo, mesaje,
    minimapă. `Race` vorbește tot cu `hud`, care trimite ce e de șofer la omul
    1; omul 2 primește direct, prin `Race._driver_hud(car)`. **Un apel nou de
    HUD pentru om trece prin `_driver_hud`, nu prin `hud`.**
  - Feedback-ul unui om (zguduit, voaluri, mesaje la repunere) se leagă în
    `Race._wire_feedback(car, cam, hud)`, o dată per vedere. Contrasensul,
    ceasul de OFF ROAD, săgeata de poziție și timpii de tur sunt per om.
  - **Hit-stop-ul e stins** în doi: îngheață timpul pentru toată lumea.
    **Touch-ul e stins**. Pauza oprește jocul pentru amândoi.
  - **Zonele de cameră** (`CameraZone`: peșteri, tuneluri) dau presetul pe
    camera fiecărui om, după mașina ei.
  - **La podium se iese din împărțire** (`SplitScreen.end`): rezultatele sunt
    ale cursei, pe tot ecranul.
  - **Ce rămâne comun celor două vederi** (un singur `Environment`): ceața și
    albirea hazardelor (culoarul de ceață, haboobul, norii) se aplică
    amândurora când oricare om e înăuntru; lumina de peșteră se stinge doar
    când sunt amândoi înăuntru; ploaia de pe ecran și ștergătoarele sunt ale
    omului 1.
  - **Sunetul are două urechi** (pasul 4, baza): jumătatea de jos ascultă
    lumea din camera omului 2 (`SplitScreen.listen`,
    `Viewport.audio_listener_enable_3d`); pentru omul 1 ascultă fereastra, ca
    întotdeauna. Godot amestecă singur: pe fiecare canal rămâne **cel mai tare
    dintre ascultători, nu suma** (măsurat pe 4.7). Ce taie JOCUL după distanță
    înainte să cânte (claxoane, lovituri, decor lovit, pocnetele motoarelor AI,
    paturile și strigătele de ambianță) îl socotește și pe omul 2 prin
    `AudioManager.extra_ears`. **Cod nou care întreabă „e aproape de ureche?”
    folosește `AudioManager.in_range`, nu distanța până la camera ferestrei.**
    Nivelurile (cât de tare e mașina fiecăruia, muzica) sunt neatinse: le
    decide dezvoltatorul, după ureche. Garda: `ProbeSplitSound` (4 contracte,
    4 sabotaje).
  - **Costul**: scena se desenează de două ori (desene și triunghiuri ×1,8–2).
    Cifrele pe pistele grele sunt în handoff; nicio promisiune de 60 fps în doi
    fără măsurătoare pe mașina țintă.
  - Garda: `ProbeSplitScreen` (6 contracte, 8 sabotaje).
- **Tur ghidat la prima pornire** ✔ (nov 2026, #678): invitație în meniu (o
  dată pe sesiune, cât `GameState.tutorial_done` e fals), apoi Monument Valley
  fără adversari, câte un indiciu: viraj → gaz → drift → turbo. Fiecare trece
  **doar la gestul lui, citit din starea mașinii** (`Car.is_drifting`, bara
  chiar arsă), nu din butoane; pe touch butonul vizat pulsează. Textele și
  pragurile: `scenes/race/tutorial/tutorial_default.tres`. Se reia din
  SETTINGS. Garda: `ProbeTutorial` (cu sabotaj pe fiecare contract).
- **Mașinile se câștigă în carieră** ✔ (19 nov 2026): fără ele cariera n-avea
  nicio miză față de World Cup. Garaj de start Taxi + Buggy, restul la praguri
  de puncte de carieră (provizorii), **zăvorâte** — o mașină câștigată nu se
  mai pierde. Pistele rămân deschise în orice mod; AI-ul conduce orice mașină.
  Singurul lacăt: `Career.is_car_unlocked`; datele în `career_config.tres`
  (`starting_cars`, `car_rewards`). Comutator ascuns: 7 atingeri pe titlul
  GARAGE. Garda: `ProbeCarUnlock` (cu sabotaj pe fiecare contract).
- **Șapte limbi** ✔ (nov 2026, decizia dezvoltatorului): engleză (sursa),
  spaniolă, portugheză braziliană, germană, franceză, italiană, japoneză.
  **Fără română**, nici ca limbă, nici ca text rămas în UI. Textele stau în
  `localization/` ca gettext (`toy_racer.pot` + un `.po` per limbă, msgid =
  textul englezesc). Un Label/Button cu text simplu se traduce singur; un text
  **compus** trece prin `tr()` pe șablonul întreg, niciodată pe bucăți lipite;
  numele din resurse (piste, mașini, cupe, bonusul carierei) rămân în engleză în
  `.tres` și se traduc la afișare. Jocul urmează limba telefonului, cu rândul
  LANGUAGE din SETTINGS (doar din meniul principal) pentru alegere manuală.
  Japoneza are fontul ei (Noto Sans JP), pus în lanțul de fonturi **doar** în
  japoneză — altfel înalță fiecare rând și în engleză. Text nou pe ecran =
  intrare nouă în `.pot` și în toate cele șase `.po`. Garda: `ProbeLocalization`
  (catalog, text netradus, glife, încadrare, limbă; cinci sabotaje).
- **Șoferi v2: 12 figurine, câte una per țară** ✔ (nov 2026, cererea
  dezvoltatorului): Cowboy, Samurai, Bavarian, Royal Guard, Artist, Lumberjack,
  Swagman, Centurion, Footballer, Flamenco, Luchador, Cricketer — arhetipuri
  afectuoase (costum și meserie, niciodată trăsături ale feței), în stil de
  figurină de vinil rotunjită, după foi de concept
  (`docs/asset_briefs/img/drivers/`). Se aleg în GARAGE, pe bara DRIVER;
  toate deschise, fără reguli de deblocare. Tot 7
  piese rigide (`driver.gd`, `toy_ragdoll.gd` neschimbate): jocul citește
  articulațiile din GLB, deci scheletul v2 are proporțiile din foi. Corpul comun
  e `tools/blender/toy_driver_v2_parts.py`; un șofer nou = un
  `build_driver_<id>.py` + un `.tres` în `GameState.DRIVER_DATA` + numele în
  `.pot` și în cele șase `.po`. Pălăriile sunt tăiate pe **gabaritul măsurat**
  al celor 10 mașini (`tools/blender/probe_driver_fit.py`: `--envelope` măsoară
  spațiul din jurul capului, `--fit` cere „fits all cars at rest”; în mișcare
  orice șofer, și cel vechi, intră 10–40 cm în mașină). Contractul și capcanele:
  `docs/asset_briefs/soferi_v2_constructor.md`.
  - **Adversarii primesc șoferi trași la sorți** (15 dec 2026, cererea
    dezvoltatorului): distincți, niciodată al jucătorului. În QUICK RACE și în
    carieră se trag din nou la fiecare cursă; în WORLD CUP se trag la startul
    cupei și rămân pe mașina lor până la final, prin save (`drivers` în
    `world_cup.cfg`). Dacă jucătorul își ia între timp șoferul unui adversar,
    doar acel slot primește altul. Figurina nu mai ține de mașină
    (`CarData.driver_model` scos); cele patru figurine-placeholder din cutii
    (blue/red/yellow/green) au ieșit din joc — un save care le numește trece
    pe implicit (`SaveSchema.RETIRED_DRIVER_IDS`). Garda: `ProbeAiDrivers`.
- **Bonusul carierei „NO RETRY”** ✔ (19 nov 2026, în locul provocărilor per
  pistă, scoase): +1 pe orice pistă dacă termini cursa fără să fii aruncat
  (`Car.ejected`) și fără un RESET cerut care a pornit o repunere. Izbiturile,
  hazardele și repunerile automate nu costă nimic. Maximul carierei: 64. Doar
  în cursa RACE de carieră (`BonusTracker`). Garda: `ProbeCareerBonus`.
- **Piste vii: evenimente pe tur** (dec 2026, pilot pe trei piste, **așteaptă
  verdictul la volan**): ultimul tur schimbă lumea. Stromboli — erupțiile vin
  de două ori mai des (`EruptionCycle.period` 45 → 22 s); Fiordland — ploaia
  vine și nu mai stă (`RainCycle.hold_rain`); Ha Long — mareea urcă și rămâne
  sus (`TideHazard.hold_high`; `hold_low` e varianta inversă). Totul e stare a
  lumii, aceeași pentru jucător și AI; nicio mașină nu e atinsă.
  - **Contractul:** orice nod din `Track.LAP_LISTENER_GROUP` cu
    `on_lap_started(lap_no, total)` e chemat de `Race` la GO și la fiecare tur
    început de jucător (duck typing, ca porțile de bandă). Lava de pe Stromboli
    trece prin el, cu aceleași stadii ca înainte.
  - **Un eveniment nou = un nod `LapEvent`** (`scenes/hazards/lap_event.gd`) în
    scena pistei: turul, ținta, proprietatea sau metoda, anunțul. Fără cod per
    pistă. Anunțul e msgid englezesc: cere intrare în `.pot` și în cele șase `.po`.
  - **Stins** în contratimp, în turul ghidat, în cursele de un tur și cu
    `GameState.lap_events_enabled = false` (comutatorul de A/B al sondelor).
  - **Un ceas nu se schimbă pe loc.** Un eveniment intră prin avertismentul
    normal al hazardului, nu prin `force_clock`/`set_clock` (unelte de sondă,
    care sar). Măsurat pe erupție: perioada schimbată în mijlocul ciclului
    arunca bombe fără bubuit; acum așteaptă fereastra în care toate stau.
  - Garda: `ProbeLapEvents` (9 sabotaje). A/B din același build:
    `ProbeRace --event-laps=3 --lap-events=0|1`.
- **Piste vii: declanșatoare** (dec 2026, pilot pe două piste, **așteaptă
  verdictul la volan — sensul care rămâne nu e ales**): o placă galbenă pe
  asfalt (`TriggerPlate`), călcată de orice mașină, mișcă o barieră la gura unei
  scurtături (`TimedGate`). Kyoto — „ușa trântită": cine intră în tunelul de
  torii o închide 8 s pentru cei din spate. Angkor — „podul coborât":
  scurtătura e închisă implicit, iar placa de pe drumul principal o deschide
  6 s pentru urmăritori. Sensul e `TimedGate.default_open`, nu cod.
  - **AI-ul nu are cod nou:** bariera intră în `Track.BRANCH_GATE_GROUP`
    (`shortcut_open()`), ca lava și vaca. E zid, nu pariu.
  - **Bariera nu se închide peste o mașină și decizia nu se răsucește lângă
    furcă:** `shortcut_open()` își schimbă valoarea doar cu zona de decizie
    goală (60 m înainte de furcă). Fără regula asta AI-ul abandona banda la
    40 m de furcă.
  - **Bara stă unde banda e deja culoar** (între pereți, într-o poartă de
    decor), nu la primul punct ieșit de pe asfalt: un stâlp pus în gol, pe
    colțul tăiat de mașini, a dat 6 ejectări în 16 curse. Locul se măsoară cu
    `tools/ProbeGateSite.tscn`.
  - **Jucătorul citește semnalul, nu bara:** `GateRepeater`, un semafor mare
    fără coliziune la furcă, oglindește starea barierei. Orice barieră nouă
    primește unul.
  - Inerte în contratimp și în turul ghidat.
  - **Deschis:** pe Angkor, cu bariera, AI-ul are mai multe repuneri lângă
    furcă (11 față de 5 în 24 de curse), cauză nelămurită. Bariera e o barieră
    rutieră cu dungi pe ambele piste; dacă mecanica rămâne, cere o piele per
    pistă.
  - Garda: `ProbeTriggerGate` (9 sabotaje). A/B: `ProbeRace --no-trigger-gate`.

## Post-MVP (nu implementa fără să fie cerut)

Multiplayer online, campionat lung, alte unlockables (mașinile câștigate în
carieră sunt construite), tuning vizual de mașini, monetizare.
**Split-screen-ul local pe PC nu mai e aici: a fost cerut explicit (18 dec
2026) și e în lucru**, în pași care aterizează separat — planul, deciziile și
starea fiecărui pas: `docs/multiplayer/split_screen_handoff.md`. Online-ul vine
după el, pe aceeași fundație; PC-ul și telefoanele joacă separat.
Analiza de monetizare, cu argumente pro/contra și deciziile deschise:
`docs/monetizare/model_de_monetizare.md`.

## Arhitectură (ținta restructurării — M1)

```
res://
  scenes/
    main_menu/
    race/            # Race.tscn — orchestrează o cursă
    cars/            # Car.tscn (player + AI același corp, controller separat)
    tracks/          # o scenă/script per pistă, generare din puncte de control
    hazards/         # o scenă per tip de obstacol
    ui/              # HUD, touch controls, meniuri, setări
  scripts/autoload/  # GameState.gd, AudioManager.gd
  assets/            # modele, texturi, audio
```

- **Separă fizica de input:** mașina primește comenzi de la un Controller —
  `PlayerController` (touch/tastatură) sau `AIController`. Pattern-ul din 2D.
- **Signals pentru evenimente** (lap_completed, race_finished) — nu polling.
- **Resurse pentru date:** `CarData` (presetări mașini), puncte de control per
  pistă. Conținut nou = fișier nou, zero modificări în cod.
- **Tuning în export vars** — feel-ul se găsește prin iterare, nu prin calcul.

## Convenții

- GDScript cu static typing; snake_case fișiere/funcții, PascalCase clase/scene
- O scenă = o responsabilitate; scene mici, compozabile
- Commit-uri mici și dese; `.godot/` în .gitignore
- Verificare headless cu sonde temporare (`--headless --fixed-fps 60`) înainte
  de commit la orice schimbare de fizică/gameplay
- **Înainte de orice merge în main: `bash tools/verify_local.sh`**, pe ramura
  cu main-ul adus în ea. Înlocuiește CI-ul de pe GitHub, care e doar manual din
  oct 2026: rulat automat la fiecare push, a ars ~36.800 de minute într-o lună
  (joburi agățate câte 6 ore) și a lăsat fără buget build-ul de iOS. Minutele
  de GitHub Actions sunt rezervate build-ului de iOS (`ios.yml`).

## Constrângeri mobile 3D

- 60fps pe mid-range: low-poly, **o singură lumină direcțională**, fără
  post-procesare scumpă (fog simplu e ok)
- **Umbre: abatere asumată.** Regula inițială cerea blob shadows. Rulăm acum umbre
  dinamice reale — o singură cascadă pe 90 m — după comparația cu Reckless Racing
  3 / Beach Buggy Racing: fără contact cu solul, orice obiect pare lipit peste
  fundal. Rămâne tot o singură lumină, doar că aruncă. Comutatorul e
  `Track.theme_shadows`; **e prima setare de stins dacă testul pe device nu ține
  60fps.** Pe telefon, nivelul Normal rulează **profilul ieftin** (oct 2026,
  măsurat pe iPhone 12 Pro: costul umbrei e în pixelii care o *primesc*, nu în
  cascade): o cascadă, plafon 55 m, filtru hard — `GameState.SHADOW_DISTANCE_MOBILE`,
  `Track.shadow_distance_cap`. Nivelul Maxim păstrează reglajele temei.
- **LOD-uri pe tot ce e reconstruit din cod.** Un GLB importat are LOD-uri; o
  copie a mesh-ului făcută din arrays (ruptura de accente, UV mutate, kituri
  unite din `SurfaceTool`) le PIERDE și se desenează întreagă la orice distanță.
  Pe Jodhpur 169 de case albastre cu pereții rupți (3.150–3.918 tri fiecare)
  n-aveau niciun LOD și erau cea mai mare parte a cadrului (oct 2026). Regula:
  aceiași indici → `MeshCpu.surface_lods(src, s)` poartă LOD-urile sursei;
  indici noi → `MeshCpu.generated_lods(arrays)` / `MeshCpu.with_lods(mesh)`.
  Când o pistă e grea, se măsoară **cine** e greu cu `ProbePerf --attrib=A,B`
  (stinge grupurile pe rând, într-o singură încărcare), nu se ghicește. Celulele
  mai mici de coacere NU ajută (măsurat: adaugă triunghiuri și desene — vezi
  nota de la `TrackDecorBatch.CELL_M`).
- **Texturi: materiale de clasă, nu per asset.** Culoarea vine dintr-un atlas
  de paletă (`Palette.world_material()`), cu AO și tente în vertex colors.
  **Stratul triplanar de detaliu de pe obiecte e STINS** (decizia
  dezvoltatorului, 17 nov 2026: granulația arăta a zgomot, fals):
  `Palette.DETAIL_GLOBAL_STRENGTH = 0`. Nu se readuce ca remediu la „arată
  plat”; o suprafață care iese stricată fără el (arsă spre alb, confundată cu
  vecina) se repară din culoare sau tentă. Drumul, terenul, apa și materialele
  de clasă își păstrează texturile lor. Un asset nu aduce NICIODATĂ texturi proprii —
  dar o *clasă* de assets poate primi un material partajat deliberat (trim
  sheet de rocă, decal-uri de urme), decis explicit, nu strecurat. Asta e ce
  ține draw call-urile jos: garda numără totalul de materiale per pistă.
  Vezi `docs/style_bible.md` §4. Regula s-a relaxat în august 2026 după
  comparația cu Beach Buggy Racing 2: diferența vizuală față de referință nu
  era poligonajul, ci detaliul pictat în texturi (deviație de luminanță ~2.7
  la noi vs ~36–40 la ei), iar texturile comprimate sunt aproape gratis pe
  GPU-urile mobile.
- **Triunghiuri: măsurate și raportate, dar fără plafon.** Garda le numără în
  continuare (`tools/probe_decor.gd`) fiindcă cifra prinde *clasa de accident*:
  o primitivă lăsată la rezoluția implicită sare cu zeci de mii dintr-un foc —
  un `SphereMesh` are 64×32 = **4.224 de triunghiuri**, deci o tufă de 40 cm
  ajunge cu geometria unei planete. **Când creezi o primitivă în cod,
  setează-i `radial_segments`/`rings`.** Dar numărul **nu mai pică build-ul**
  (decizia dezvoltatorului, august 2026).
  Două motive, amândouă verificate în practică. Întâi: cifra e pe **toată
  pista**, iar pe ecran nu ajunge niciodată toată — ceața taie tot ce e peste
  250 m, iar `visibility_range` plus topirea din shader scot vegetația de
  departe (pe Alpi, felia randată pe cadru măsurase ~10% din total). Un plafon
  pe suma întregii piste pedepsește geometrie care nu se desenează în același
  cadru. Al doilea, mai convingător: pragul a fost ridicat de **cinci** ori
  (80k → 150k → 300k → 400k, plus patru override-uri per pistă), de fiecare
  dată fiindcă muncă legitimă nu încăpea, și **de fiecare dată cu materialele
  neschimbate sau în scădere** — adică se îngreuna axa care nu doare pe mobil.
  Un prag care se mută ori de câte ori e atins nu măsoară nimic: cere doar o
  ceremonie înainte de fiecare merge. Ajunsese să țină CI-ul roșu pe main
  (Track10 la 1.36M cu override de 900k).
  Constrângerea reală rămâne **draw calls / overdraw / fill rate**, de aceea
  singurul test cu drept de veto e numărătoarea de **materiale** (max 38 per
  pistă). Validarea finală e primul test pe device fizic — și se începe cu
  Okinawa, fiind cea mai grea (2.75M triunghiuri, dar doar **21 de materiale**).
  Garda numără doar ce se **vede**: variantele stinse (`visible = false`) ale
  GLB-urilor multi-variantă nu se randează, deci nu intră în cifră.
- Texturi comprimate ETC2/ASTC, materiale simple (albedo, fără PBR complex)
- Particule cu limită de count; test pe device fizic de la primul build (M4,
  dar mai devreme dacă apar dubii de feel pe touch)
- **Build size: fără țintă proprie** (decizia dezvoltatorului, 13 oct 2026;
  ținta veche de 100 MB încurca). Limitele reale sunt ale magazinelor: Google
  Play cere modulul de bază al AAB-ului sub 200 MB comprimat (peste, Play
  Asset Delivery); pe App Store nu există plafon practic, iar pe celular
  descărcările peste 200 MB cer confirmarea utilizatorului, după setarea lui.
  Mărimea se măsoară la fiecare build de store, nu se optimizează preventiv.

## Nume și legal

Titlu de lucru: **Toy Racer**. Numele "Ignition" NU se folosește (e marca
altcuiva) — nici în titlu, nici în store listing. Inspirația mecanică e
legitimă; assets, nume sau trade dress copiate nu sunt.

## Roadmap

- **M0 ✔ (spike):** fizică validată, pistă cu dealuri, AI, bumping, iarbă
  lentă, rampă, barieră mobilă, 3 mașini, poziții/tururi
- **M1 ✔:** restructurare pe arhitectură + touch controls + countdown
- **M2 ✔:** juice complet (particule, urme, shake, audio) + meniu/pauză/setări
- **M2.5 ✔:** turbo model Ignition (înlocuiește drift-boost-ul CTR, decizia
  dezvoltatorului după playtest) + fix echilibru drag
- **M3 ✔:** 3 piste cu gimmick propriu + garaj 4 mașini + mini-campionat
- **M3.5 ✔:** identitate vizuală (linie start șah, kerbs, decor procedural cu
  coliziune) + recorduri best-lap persistate + scrâșnet de drift
- **M3.75 ✔ (aug 2026):** pivot la fizica întreagă — `RigidBody3D` + suspensie
  pe raycast, în 6 pași cu sonde (#255–#260, umbrela #261). Decizia: feelingul
  de condus e produsul; verdictul final de feel rămâne al dezvoltatorului, la
  volan, pe cele 3 piste
- **M3.9 ✔ (sep 2026):** Cappadocia (Track13) — a șaptea pistă, construită cu
  constructor + critic orb pe fiecare POI. Se conduce cap-coadă (0–5 repuneri
  pe 16 seed-uri, toate pe molozul intenționat din canionul POI D; mașina
  jucătorului 0). Lecțiile de metodă sunt în `docs/bara_vizuala.md`, iar
  garda de bandă (`ProbeLaneClear`) are acum linie de bază per pistă și e
  verificată prin sabotaj
- **M4 (amânat — dezvoltatorul nu are device Android):** build Android,
  profilare 60fps pe telefon. Până atunci: dezvoltare pe desktop, cu
  constrângerile mobile respectate în continuare (poly buget, particule
  limitate, UI touch-first)

## Definiția lui "fun" pentru verificare

La fiecare milestone: *e satisfăcător să faci un tur singur, cu drift și o
săritură?* Dacă drift-ul + săritura + bumping-ul nu sunt fun fără adversari,
restul nu salvează jocul. Întâi feel, apoi conținut.
