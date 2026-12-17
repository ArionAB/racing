# Audio — surse si licente

Registrul **tuturor** fisierelor de sunet din joc, cu sursa si licenta
fiecaruia. Se completeaza **la import**, nu retroactiv: cand ajungem la store
listing si la ecranul de Credits, reconstituirea din memorie pentru 100+ de
fisiere e imposibila, iar o licenta pe care n-o poti dovedi e o licenta pe care
n-o ai.

Analog cu `assets/CREDITS.md` (care acopera **modelele** CC-BY), dar registrul de
audio le listeaza pe **toate**, nu doar pe cele cu atribuire obligatorie: la
audio mai probabil greseala e sa nu stii *de unde* vine un fisier, nu sa uiti sa
scrii un nume.

## Starea de acum (8 dec 2026)

**Zero assets audio externe. Zero obligatii de licenta.**

Toate cele **74** de fisiere din `assets/audio/` sunt sintetizate procedural
(WAV mono 22050 Hz / 16-bit): cele 28 vechi si cele 16 de eveniment de
`tools/generate_sfx.gd`, cele 11 ale vocilor continue de masina (motor, derapaj,
suprafete, turbo, vant) si cele 4 ale paletei de jucarie (clacuri de plastic,
arc si clichet de rocket start) de `tools/generate_sfx_car.gd`, plus cele 15
adaugate dupa 22 oct 2026 de `tools/generate_sfx.gd` (ciripitul de iesire din
drift, Angkor, San Francisco) — cod scris in cadrul
proiectului, deci drepturile sunt ale noastre. Nu exista nicio inregistrare
descarcata, niciun sample de biblioteca, nimic generat de AI.

**Sursa de adevar e `tools/audio/catalog.json`**: un rand per fisier, cu unde se
aude in joc, nivelurile din joc, sursa si licenta. Tabelul de mai jos e copia
lizibila. Garda `ProbeAudioCatalog` (in `tools/verify_local.sh`) pica daca un
fisier din `assets/audio/` n-are rand in catalog, n-are sursa si licenta, sau
lipseste din tabelul de aici — registrul ramasese cu 15 fisiere in urma tocmai
fiindca nimic nu-l verifica.

**Cum se asculta:** `godot --path . res://tools/Tonomat.tscn` (cu fereastra).
Toate sunetele pe categorii si pe pista, brut si la nivelul din joc, cu verdict
per sunet salvat in `docs/audio/triere.json`.

Verificat prin regenerare in worktree curat (14 oct 2026): 26 din 28 de fisiere
ies **identice bit-pentru-bit** cu cele din git, si doua rulari consecutive dau
acelasi rezultat — generatorul e determinist (`rng.seed = 20260718`).

`generate_sfx_car.gd` are `rng`-ul lui (`seed = 20261022`) si nu atinge niciun fisier
vechi: rulat peste cele 28, hash-urile lor raman neschimbate (verificat 22 oct 2026),
iar cele 11 noi ies identice la doua rulari consecutive. Fisier separat tocmai ca sa
nu mute zgomotul generatorului vechi (un singur `rng` semanat o data).

Cele **4** ale paletei de jucarie (`impact_clack_a/b`, `rocket_spring`,
`rocket_ratchet`) se genereaza tot in `generate_sfx_car.gd`, dar dintr-un sir de
zgomot **separat** (`rng_toy.seed = 20261023`, blocul `_save_toy_palette`, salvat
dupa cele 11): regenerat, toate cele 55 de fisiere dinainte raman identice
bit-pentru-bit (verificat cu md5 inainte/dupa, 23 oct 2026) si doua rulari
consecutive dau aceleasi 4 fisiere.

Cele **16** de fisiere de eveniment adaugate pe 22 oct 2026 (impact in straturi,
hartaieli, claxon, stinger, hazarde, decor) se genereaza dintr-un sir de zgomot
**separat** (`rng_ev.seed = 20261022`, blocul `_save_event_sounds`), asa ca
adaugarea lor n-a mutat niciun bit din cele 28 de dinainte (verificat: dupa
regenerare, `git status` arata modificate doar cele doua fisiere Gion de mai jos).

Pentru cele doua excepții vezi [Datoria tehnica](#datorie-tehnica-doua-fisiere-nu-se-mai-regenereaza).

### Inventar

| Fisier | Rol | Sursa | Licenta |
|---|---|---|---|
| `daruma_toc.wav` / `daruma_slide.wav` | daruma-otoshi (Kyoto) | `generate_sfx.gd` | proprietate proiect |

**Muzica: nicio piesa inca, dar locul ei exista** (dec 2026). Bus `Music` cu
sliderul «Music volume», redare cu treceri in `scenes/audio/music_player.gd`,
iar ce piesa se aude unde (meniu, cursa per pista, rezultate) sta in
`scenes/audio/music_library.tres`. Un loc gol inseamna liniste. Garda:
`ProbeMusic`.

## Generare cu AI: conducta

1. `tools/audio/prompturi/*.json` — lista de prompturi (id, tip, secunde, variante).
2. `python tools/audio/genereaza.py <lista>` arata ce s-ar genera si cat costa;
   cu `--trimite --plan <plan>` cheama API-ul ElevenLabs (cheia in variabila de
   mediu `ELEVENLABS_API_KEY`) si scrie candidatii **in afara repo-ului**
   (`D:/GameDev/audio_candidati/`), fiecare cu fisa lui: prompt, model, plan,
   data, sha256. Fisa e dovada de licenta.
3. `tools/Tonomat.tscn` ii arata ca „Candidati AI”, langa sunetul din joc pe
   care l-ar inlocui; dezvoltatorul alege.
4. `python tools/audio/ingest.py <candidat> --id ... --tip sfx|bucla|ambianta|muzica`
   il taie, il egalizeaza, coase bucla, il pune in `assets/audio/` si scrie
   randul in catalog si in tabelul «Generate cu AI» de mai jos.
5. Cablarea in cod (`AudioManager.SFX`, sau `music_library.tres` pentru muzica).
   Pana atunci `ProbeAudioCatalog` pica: un sunet adus si necablat nu trece.

### Generate cu AI

Aduse cu `tools/audio/ingest.py`; fisa fiecaruia (prompt, model, plan, data) sta langa candidat, in afara repo-ului.

| Fisier | Rol | Sursa | Licenta |
|---|---|---|---|
| `avalanche_hit.wav` | Avalansa te-a inghitit. Acelasi fisier, la alt pitch, pentru cinci lucruri: avalansa, arsura de lava, aprinderea de la gheizer, lansarea gheizerului, bubuitul eruptiei (Stromboli). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/avalanche_hit.json (candidat avalanche_hit_v2) |
| `backfire.wav` | Rateuri cand ridici piciorul de pe gaz peste 70% din viteza maxima. Uneori dublu. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/backfire.json (candidat backfire_v2) |
| `drift_level.wav` | Bara de turbo s-a umplut (pitch 1,3). Refolosit ca ding la record de tur si de cursa (pitch 1,5). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/drift_level.json (candidat bar_full_v3) |
| `boost.wav` | Pornirea comuna a turbo-ului, odata cu turbo_click: doar la o masina fara vocea ei de turbo (CarData.turbo_voice gol). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/boost.json (candidat boost_v4) |
| `bump.wav` | Corpul loviturii masina in masina. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/bump.json (candidat bump_v2) |
| `cable_bell_climb.wav` | Clopotul tramvaiului de pe urcare: doua lovituri rare, cand te apropii de el. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/cable_bell_climb.json (candidat cable_bell_climb_v3) |
| `cable_bell_mouth.wav` | Clopotul tramvaiului de la gura strazii: trei lovituri dese. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/cable_bell_mouth.json (candidat cable_bell_mouth_v3) |
| `cable_hum.wav` | Zumzetul cablului de tramvai, doar pe strada lui (plin pana la 14 m, mut de la 45 m). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/cable_hum.json (candidat cable_hum_v1) |
| `count_beep.wav` | Numaratoarea 3, 2, 1. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/count_beep.json (candidat count_beep_v4) |
| `crossing_bell.wav` | Clopot de avertizare, batut repetat. Acelasi fisier la patru hazarde: tren, pod mobil, monorail, sania de marmura. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/crossing_bell.json (candidat crossing_bell_v4) |
| `drift_end.wav` | Iesirea din drift, daca a tinut peste 0,3 s (ciripitul). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/drift_end.json (candidat drift_end_v2) |
| `drift_start.wav` | Intrarea in drift. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/drift_start.json (candidat drift_start_v1) |
| `elephant_trumpet.wav` | Trambita elefantului de la poarta Angkor, cand te impinge. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/elephant_trumpet.json (candidat elephant_trumpet_v4) |
| `engine_whirr.wav` | Zumzet de angrenaje peste motor, doar la masina jucatorului. Creste cu gazul. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/engine_whirr.json (candidat engine_whirr_v2) |
| `gion_bayashi.wav` | Muzica de festival a carului Gion (toba si clopotel), cat avertizeaza si cat traverseaza. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/gion_bayashi.json (candidat gion_bayashi_v4) |
| `gion_wheels.wav` | Scartaitul rotilor carului Gion cat traverseaza drumul. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/gion_wheels.json (candidat gion_wheels_v1) |
| `go_beep.wav` | GO. Refolosit, mai ascutit, la ecranul de campion al cupei. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/go_beep.json (candidat go_beep_v1) |
| `gong_hit.wav` | Gongurile de bronz din templu, cand le lovesti. Patru gonguri, patru note (0,75 / 0,84 / 1,12 / 1,26). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/gong_hit.json (candidat gong_hit_v1) |
| `gull_call.wav` | Pescarusi, rar, din patru locuri de pe golf. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/gull_call.json (candidat gull_call_v4) |
| `hazard_barrier_hit.wav` | Te impinge un hazard mobil. Acelasi fisier pentru bariera si pentru toate animalele: elefanti, vite, lame, cai, ursi, jonca. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/hazard_barrier_hit.json (candidat hazard_barrier_hit_v2) |
| `hazard_bus_hit.wav` | Te impinge un autobuz, un camion sau un tramvai. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/hazard_bus_hit.json (candidat hazard_bus_hit_v3) |
| `ice_crack.wav` | Gheata: trosnet mic cand urci pe o placa, mare cand se rupe. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/ice_crack.json (candidat ice_crack_v2) |
| `impact_clack_a.wav` | Clac de plastic peste lovitura masina in masina, varianta A. Asta spune ca sunt jucarii. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/impact_clack_a.json (candidat impact_clack_v10) |
| `impact_clack_b.wav` | Clac de plastic, varianta B. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/impact_clack_b.json (candidat impact_clack_v10) |
| `impact_crash_a.wav` | Lovitura tare, varianta A. Intra de la ~10 m/s. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/impact_crash_a.json (candidat impact_crash_v1) |
| `impact_crash_b.wav` | Lovitura tare, varianta B. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/impact_crash_b.json (candidat impact_crash_v10) |
| `impact_crunch_a.wav` | Lovitura medie, varianta A. Domina intre ~8 si ~14 m/s. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/impact_crunch_a.json (candidat impact_crunch_v11) |
| `impact_crunch_b.wav` | Lovitura medie, varianta B. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/impact_crunch_b.json (candidat impact_crunch_v11) |
| `impact_tap_a.wav` | Lovitura usoara, varianta A. Stratul care domina sub ~8 m/s. Asculta scenariile de impact pentru amestecul real. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/impact_tap_a.json (candidat impact_tap_v8) |
| `impact_tap_b.wav` | Lovitura usoara, varianta B (alterneaza cu A, niciodata aceeasi de doua ori). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/impact_tap_b.json (candidat impact_tap_v8) |
| `jungle_bed.wav` | Fondul de jungla, toata cursa. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/jungle_bed.json (candidat jungle_bed_v3) |
| `kerb_rattle.wav` | Zdranganit cat esti cu rotile pe bordura. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/kerb_rattle.json (candidat kerb_rattle_v1) |
| `land.wav` | Aterizarea dupa saritura, dupa viteza de cadere. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/land.json (candidat land_v1) |
| `land_heavy.wav` | Stratul greu al aterizarii, doar la caderi mari (peste 9 m/s). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/land_heavy.json (candidat land_heavy_v1) |
| `metal_hit.wav` | Tabla pe tabla, peste lovitura masina in masina. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/metal_hit.json (candidat metal_hit_v3) |
| `parrot_squawk.wav` | Papagalii, din trei locuri. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/parrot_squawk.json (candidat parrot_squawk_v4) |
| `plank_rattle.wav` | Scandurile pontonului sub roti, doar pe pontonul din San Francisco. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/plank_rattle.json (candidat plank_rattle_v2) |
| `prop_knock_a.wav` | Decor usor lovit (lemn), varianta A. Si animalele de turma. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/prop_knock_a.json (candidat prop_knock_a_v1) |
| `prop_knock_b.wav` | Decor usor lovit (plastic), varianta B. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/prop_knock_b.json (candidat prop_knock_b_v1) |
| `rain_leaves.wav` | Ploaia pe frunze, cat ploua. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/rain_leaves.json (candidat rain_leaves_v1) |
| `rock_impact.wav` | Bolovanul a cazut. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/rock_impact.json (candidat rock_impact_v3) |
| `rock_warn.wav` | Avertismentul inainte sa cada un bolovan. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/rock_warn.json (candidat rock_warn_v2) |
| `rocket_ratchet.wav` | Clichetul cheii cat tii TURBO in ultima secunda a numaratorii. Urca in ton. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/rocket_ratchet.json (candidat rocket_ratchet_v1) |
| `rocket_spring.wav` | Arcul care se descarca la GO, doar la un rocket start reusit. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/rocket_spring.json (candidat rocket_spring_v2) |
| `roll_grass.wav` | Rularea pe iarba (doar jucator). Refolosit ca fosnet scurt cand treci printr-o tufa sau prin perdeaua de liane de la Angkor. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/roll_grass.json (candidat roll_grass_v2) |
| `roll_gravel.wav` | Rularea pe pietris sau nisip (doar jucator). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/roll_gravel.json (candidat roll_gravel_v2) |
| `roll_water.wav` | Rularea prin apa mica: vad, parau, maree (doar jucator). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/roll_water.json (candidat roll_water_v1) |
| `root_creak.wav` | Scartaitul radacinilor inainte sa cada blocurile din dominoul de la Angkor. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/root_creak.json (candidat root_creak_v1) |
| `rub_loop.wav` | Cat te freci de alta masina. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/rub_loop.json (candidat rub_car_v3) |
| `scrape_loop.wav` | Cat te freci de un perete. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/scrape_loop.json (candidat scrape_wall_v4) |
| `sea_lion_bark.wav` | Leii de mare de pe pluta lor. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/sea_lion_bark.json (candidat sea_lion_bark_v2) |
| `shishimai_clack.wav` | Clampanitul falcii leului: in dans si, mai gros, la atac. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/shishimai_clack.json (candidat shishimai_clack_v2) |
| `shishimai_music.wav` | Muzica dansului leului: o bucla de exact 9 s, in faza cu atacul lui. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/shishimai_music.json (candidat shishimai_music_v1) |
| `skid_loop.wav` | Scrasnet de cauciuc pe asfalt: drift, alunecare laterala, frana tare. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/skid_loop.json (candidat skid_asphalt_v1) |
| `skid_gravel.wav` | Acelasi derapaj, dar pe sol afanat (pietris, nisip): sisait in loc de scrasnet. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/skid_gravel.json (candidat skid_gravel_v1) |
| `splash.wav` | Intrarea in apa: ascutit la pas, gros la cadere de sus. Refolosit cand te loveste cascada sau torentul (Fiordland). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/splash.json (candidat splash_v3) |
| `stinger_down.wav` | Ai pierdut o pozitie. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/stinger_down.json (candidat stinger_down_v3) |
| `stinger_up.wav` | Ai castigat o pozitie. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/stinger_up.json (candidat stinger_up_v2) |
| `thunder_crack.wav` | Tunetul apropiat, cu pocnet, cand fulgerul a fost aproape. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/thunder_crack.json (candidat thunder_crack_v2) |
| `thunder_roll.wav` | Tunetul indepartat, la 0,8 - 2 s dupa fulger. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/thunder_roll.json (candidat thunder_roll_v1) |
| `toy_horn.wav` | Claxonul de jucarie al AI-ului pe care l-ai lovit sau de care te-ai frecat. Fiecare masina are tonul ei. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/toy_horn.json (candidat toy_horn_v4) |
| `train_horn.wav` | Sirena trenului, o data, inainte sa treaca. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/train_horn.json (candidat train_horn_v3) |
| `turbo_click.wav` | Clickul din clipa in care apesi TURBO. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_click.json (candidat turbo_click_v4) |
| `turbo_release.wav` | Sisaitul de la capatul turbo-ului, daca a ars cel putin un sfert de secunda. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_release.json (candidat turbo_release_v1) |
| `turbo_whoosh.wav` | Suvoiul comun cat arde turbo-ul: doar la o masina fara vocea ei de turbo (CarData.turbo_voice gol) sau cand arderea tine mai mult decat vocea. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_whoosh.json (candidat turbo_whoosh_v1) |
| `typhoon_roar.wav` | Vuietul trombei de la Okinawa, prezent toata cursa. Refolosit ca vuiet al furtunii de nisip (haboob) la Monument Valley. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/typhoon_roar.json (candidat typhoon_roar_v3) |
| `wall_hit.wav` | Corpul loviturii de perete (bufnitura de sub straturile de impact). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/wall_hit.json (candidat wall_hit_v4) |
| `wave_wash.wav` | Valul peste dig: volumul urmeaza cat din drum acopera. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/wave_wash.json (candidat wave_wash_v1) |
| `wind_loop.wav` | Vantul de viteza: mut sub o treime din viteza maxima, urca spre plafon, se umfla putin in trena altei masini. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/wind_loop.json (candidat wind_speed_v1) |
| `engine_car.wav` | Motorul de masina mica sport: vocea implicita a masinilor. Inaltimea urmeaza cele cinci trepte de viteza. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/engine_car.json (candidat engine_car_mid_v2) |
| `engine_kart.wav` | Motorul de kart: vocea masinilor mici si usoare (Buggy, Tuk-tuk). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-10 | plan Creator, folosire comerciala; fisa: docs/audio/fise/engine_kart.json (candidat engine_kart_mid_v4) |
| `ui_click.wav` | Orice buton de meniu apasat. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/ui_click.json (candidat ui_click_v4) |
| `ui_back.wav` | Butoanele de intoarcere si de inchidere (BACK, CLOSE, QUIT). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/ui_back.json (candidat ui_back_v3) |
| `ui_select.wav` | Schimbarea unei alegeri: sageti de selector, masina, pista, nivel, limba. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/ui_select.json (candidat ui_select_v4) |
| `ui_pause.wav` | Intrarea in pauza, in cursa. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/ui_pause.json (candidat ui_pause_v4) |
| `ui_step_ok.wav` | Tur ghidat: gestul cerut a reusit, indiciul trece la urmatorul. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/ui_step_ok.json (candidat ui_step_ok_v1) |
| `lap_chime.wav` | Jucatorul a terminat un tur (nu ultimul, nu penultimul). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/lap_chime.json (candidat lap_chime_v3) |
| `final_lap.wav` | Jucatorul incepe ultimul tur: clopotul de circuit. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/final_lap.json (candidat final_lap_v1) |
| `finish_sting.wav` | Jucatorul trece linia de finis. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/finish_sting.json (candidat finish_sting_v3) |
| `respawn_pop.wav` | Masina jucatorului e repusa pe pista. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/respawn_pop.json (candidat respawn_pop_v3) |
| `car_unlocked.wav` | Bannerul de masina castigata in cariera. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/car_unlocked.json (candidat car_unlocked_v1) |
| `desert_bed.wav` | Fondul de desert de la Monument Valley, toata cursa. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/desert_bed.json (candidat amb_monument_valley_v3) |
| `haboob_roar.wav` | Vuietul furtunii de nisip (haboob), dupa distanta pana la front. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/haboob_roar.json (candidat haboob_roar_v2) |
| `horse_neigh.wav` | Ai lovit un cal de pe traversare. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/horse_neigh.json (candidat horse_neigh_v4) |
| `raven_caw.wav` | Corbi, rar, din cateva locuri de pe traseu. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/raven_caw.json (candidat raven_caw_v1) |
| `lava_burn.wav` | Masina atinge lava si ia foc. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/lava_burn.json (candidat lava_burn_v3) |
| `geyser_burst.wav` | Gheizerul de foc tasneste. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/geyser_burst.json (candidat geyser_burst_v4) |
| `eruption_boom.wav` | Bubuitul eruptiei vulcanului. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/eruption_boom.json (candidat eruption_boom_v3) |
| `music_results.ogg` | Muzica ecranului de rezultate si a podiumului. | ElevenLabs Music API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_results.json (candidat muzica_rezultate_v3) |
| `music_monument_valley_1.ogg` | Muzica de cursa la Monument Valley, prima din doua piese trase la intamplare. | ElevenLabs Music API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_monument_valley_1.json (candidat muzica_monument_valley_v1) |
| `music_monument_valley_2.ogg` | Muzica de cursa la Monument Valley, a doua piesa. | ElevenLabs Music API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_monument_valley_2.json (candidat muzica_monument_valley_v2) |
| `avalanche_rumble.wav` | Huruitul avalansei, de la avertisment pana a trecut masa. E singurul avertisment. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-13 | plan Creator, folosire comerciala; fisa: docs/audio/fise/avalanche_rumble.json (candidat avalanche_rumble_v1) |
| `turbo_taxi.wav` | Turbo-ul masinii Taxi: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_taxi.json (candidat turbo_taxi_v4) |
| `turbo_buggy.wav` | Turbo-ul masinii Buggy: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_buggy.json (candidat turbo_buggy_v2) |
| `turbo_bus.wav` | Turbo-ul masinii Bus: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_bus.json (candidat turbo_bus_v1) |
| `turbo_firetruck.wav` | Turbo-ul masinii Fire Truck: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_firetruck.json (candidat turbo_firetruck_v1) |
| `turbo_ambulance.wav` | Turbo-ul masinii Ambulance: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_ambulance.json (candidat turbo_ambulance_v5) |
| `turbo_hotrod.wav` | Turbo-ul masinii Hot rod: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_hotrod.json (candidat turbo_hotrod_v3) |
| `turbo_monster.wav` | Turbo-ul masinii Monster: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_monster.json (candidat turbo_monster_v2) |
| `turbo_muscle.wav` | Turbo-ul masinii Muscle: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_muscle.json (candidat turbo_muscle_v6) |
| `turbo_police_sports.wav` | Turbo-ul masinii Police: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_police_sports.json (candidat turbo_police_sports_v3) |
| `turbo_tow_truck.wav` | Turbo-ul masinii Tow Truck: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_tow_truck.json (candidat turbo_tow_truck_v6) |
| `turbo_tuktuk.wav` | Turbo-ul masinii Tuk-tuk: aprinderea si arderea ei, cat tii TURBO (in locul perechii comune boost + turbo_whoosh). | ElevenLabs Sound Effects API (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/turbo_tuktuk.json (candidat turbo_tuktuk_v3) |
| `music_transfagarasan_1.ogg` | Muzica de cursa la Transfagarasan, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_transfagarasan_1.json (candidat muzica_transfagarasan_v1) |
| `music_transfagarasan_2.ogg` | Muzica de cursa la Transfagarasan, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_transfagarasan_2.json (candidat muzica_transfagarasan_v2) |
| `music_baikal_1.ogg` | Muzica de cursa la Baikal, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_baikal_1.json (candidat muzica_baikal_v1) |
| `music_baikal_2.ogg` | Muzica de cursa la Baikal, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_baikal_2.json (candidat muzica_baikal_v2) |
| `music_stromboli_1.ogg` | Muzica de cursa la Stromboli, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_stromboli_1.json (candidat muzica_stromboli_v1) |
| `music_stromboli_2.ogg` | Muzica de cursa la Stromboli, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_stromboli_2.json (candidat muzica_stromboli_v2) |
| `music_chongqing_1.ogg` | Muzica de cursa la Chongqing, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_chongqing_1.json (candidat muzica_chongqing_v1) |
| `music_chongqing_2.ogg` | Muzica de cursa la Chongqing, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_chongqing_2.json (candidat muzica_chongqing_v2) |
| `music_cappadocia_1.ogg` | Muzica de cursa la Cappadocia, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_cappadocia_1.json (candidat muzica_cappadocia_v1) |
| `music_cappadocia_2.ogg` | Muzica de cursa la Cappadocia, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_cappadocia_2.json (candidat muzica_cappadocia_v2) |
| `music_serengeti_1.ogg` | Muzica de cursa la Serengeti, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_serengeti_1.json (candidat muzica_serengeti_v1) |
| `music_serengeti_2.ogg` | Muzica de cursa la Serengeti, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_serengeti_2.json (candidat muzica_serengeti_v2) |
| `music_machu_picchu_1.ogg` | Muzica de cursa la Machu Picchu, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_machu_picchu_1.json (candidat muzica_machu_picchu_v1) |
| `music_machu_picchu_2.ogg` | Muzica de cursa la Machu Picchu, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_machu_picchu_2.json (candidat muzica_machu_picchu_v2) |
| `music_fiordland_1.ogg` | Muzica de cursa la Fiordland, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_fiordland_1.json (candidat muzica_fiordland_v1) |
| `music_fiordland_2.ogg` | Muzica de cursa la Fiordland, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_fiordland_2.json (candidat muzica_fiordland_v2) |
| `music_jodhpur_1.ogg` | Muzica de cursa la Jodhpur, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_jodhpur_1.json (candidat muzica_jodhpur_v1) |
| `music_jodhpur_2.ogg` | Muzica de cursa la Jodhpur, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_jodhpur_2.json (candidat muzica_jodhpur_v2) |
| `music_kyoto_1.ogg` | Muzica de cursa la Kyoto, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_kyoto_1.json (candidat muzica_kyoto_v1) |
| `music_kyoto_2.ogg` | Muzica de cursa la Kyoto, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_kyoto_2.json (candidat muzica_kyoto_v2) |
| `music_okinawa_1.ogg` | Muzica de cursa la Okinawa, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_okinawa_1.json (candidat muzica_okinawa_v1) |
| `music_okinawa_2.ogg` | Muzica de cursa la Okinawa, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_okinawa_2.json (candidat muzica_okinawa_v2) |
| `music_halong_1.ogg` | Muzica de cursa la Ha Long, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_halong_1.json (candidat muzica_halong_v1) |
| `music_halong_2.ogg` | Muzica de cursa la Ha Long, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_halong_2.json (candidat muzica_halong_v2) |
| `music_carrara_1.ogg` | Muzica de cursa la Carrara, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_carrara_1.json (candidat muzica_carrara_v1) |
| `music_carrara_2.ogg` | Muzica de cursa la Carrara, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_carrara_2.json (candidat muzica_carrara_v2) |
| `music_angkor_1.ogg` | Muzica de cursa la Angkor, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_angkor_1.json (candidat muzica_angkor_v1) |
| `music_angkor_2.ogg` | Muzica de cursa la Angkor, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_angkor_2.json (candidat muzica_angkor_v2) |
| `music_san_francisco_1.ogg` | Muzica de cursa la San Francisco, prima din doua piese trase la intamplare. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_san_francisco_1.json (candidat muzica_san_francisco_v1) |
| `music_san_francisco_2.ogg` | Muzica de cursa la San Francisco, a doua piesa. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-15 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_san_francisco_2.json (candidat muzica_san_francisco_v2) |
| `cow_moo.wav` | Ai lovit o vita Ankole de pe buza craterului. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/cow_moo.json (candidat cow_moo_v2) |
| `llama_call.wav` | Ai lovit o lama de pe traversare. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/llama_call.json (candidat llama_call_v3) |
| `bear_growl.wav` | Ai lovit ursul care traverseaza soseaua. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/bear_growl.json (candidat bear_growl_v1) |
| `elephant_african.wav` | Ai lovit un elefant din Serengeti. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/elephant_african.json (candidat elephant_african_v1) |
| `fumarole_burst.wav` | Fumarola sufla o rafala de abur peste drum. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/fumarole_burst.json (candidat fumarole_burst_v1) |
| `spout_lift.wav` | Tromba te ridica de pe asfalt. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/spout_lift.json (candidat spout_lift_v1) |
| `crane_motor.wav` | Motorul macaralei care roteste bratul, dupa distanta. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/crane_motor.json (candidat crane_motor_v2) |
| `crane_hit.wav` | Te-a lovit prefabricatul macaralei. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/crane_hit.json (candidat crane_hit_v3) |
| `cableway_hum.wav` | Cabina telecabinei pe cablu, dupa distanta. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/cableway_hum.json (candidat cableway_hum_v2) |
| `cableway_dock.wav` | Cabina telecabinei se prinde in statie. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/cableway_dock.json (candidat cableway_dock_v3) |
| `span_turn.wav` | Podul rotativ cat se invarte. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/span_turn.json (candidat span_turn_v1) |
| `burner_blast.wav` | Arzatorul balonului porneste. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/burner_blast.json (candidat burner_blast_v2) |
| `basket_hit.wav` | Ai lovit cosul balonului urcat in banda. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/basket_hit.json (candidat basket_hit_v1) |
| `hippo_surface.wav` | Hipopotamul iese din apa in vad. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/hippo_surface.json (candidat hippo_surface_v3) |
| `dust_devil.wav` | Vartejul de praf, dupa distanta. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/dust_devil.json (candidat dust_devil_v2) |
| `rope_bridge.wav` | Podul de franghie scartaie cat esti pe el. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/rope_bridge.json (candidat rope_bridge_v3) |
| `tide_flow.wav` | Mareea care curge peste dig, dupa distanta si nivel. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/tide_flow.json (candidat tide_flow_v3) |
| `pontoon_roll.wav` | Pontonul plutitor sub roti. | ElevenLabs Sound Effects API (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/pontoon_roll.json (candidat pontoon_roll_v3) |
| `music_menu.ogg` | Muzica meniurilor. | ElevenLabs Music (conectorul MCP, ElevenCreative) (generat cu AI), 2026-12-17 | plan Creator, folosire comerciala; fisa: docs/audio/fise/music_menu.json (candidat muzica_meniu_upbeat_v1) |

## Regula de licenta

Pentru un joc **comercial** in store (chiar si gratuit cu reclame), filtrul e
simplu. Se accepta:

- **CC0 / Public Domain** — zero obligatii, nici atribuire. Prima alegere.
- **CC-BY** — gratuit, dar atribuirea e **conditie a licentei**: intra in
  `assets/CREDITS.md` *si* in ecranul de Credits din joc.
- **Licenta comerciala explicita** (ex. pachetele Sonniss GDC) — permisa,
  de obicei fara atribuire. Se pastreaza textul licentei in repo.

Se **refuza**, fara discutie:

- **CC-BY-NC** — non-commercial: blocheaza orice monetizare, inclusiv reclame.
- **CC-BY-SA** / **GPL** pe assets — share-alike, contaminant.
- «free for personal use», «free for non-commercial», «demo» — nu sunt licente
  pentru ce facem noi.
- orice fisier fara licenta scrisa si verificabila. Daca nu poti arata de unde
  vine, nu intra in joc.

## Surse recomandate

**SFX**
- **Sonniss — GDC Game Audio Bundle**: arhive mari, licenta comerciala inclusa,
  fara atribuire. Cea mai buna calitate gratuita; arhivele din anii trecuti
  rezista.
- **Freesound.org**: filtrat **explicit pe CC0** (are si CC-BY si NC — se
  verifica per fisier, nu per site).
- **Kenney.nl**: CC0, UI si impacturi, facute pentru gamedev.
- **OpenGameArt.org**: mixt, filtrat pe CC0.

**Muzica**
- **Incompetech** (Kevin MacLeod): CC-BY — merge, dar cere atribuire.
- **FreePD.com**: CC0.

**AI generativ** — util, cu doua conditii:
- Drepturile comerciale vin din **planul platit** (Suno, Udio, ElevenLabs). Pe
  planul gratuit **nu** exista drept comercial.
- Se noteaza in registru ca e generat de AI, cu unealta si planul. Statutul
  juridic al output-ului de AI e inca neclarificat in unele jurisdictii;
  riscul practic pentru un proiect solo e mic, dar un audit de IP (vanzare,
  publisher) se uita la asta.

Unde AI-ul e **mai bun** decat bibliotecile: muzica per pista (avem teme
distincte per lume) si ambianta de tema. Unde e **mai slab**: motorul — are
nevoie de layere pe RPM, nu de un singur sample; aici o inregistrare reala
(sau sinteza, ca acum) bate generarea.

## Cum se adauga un fisier audio

1. Verifica licenta **inainte** de download si salveaza dovada (URL, autor,
   text de licenta).
2. Pune fisierul in `assets/audio/`.
3. **Adauga un rand in `tools/audio/catalog.json` si in tabelul de mai sus** —
   fisier, rol, sursa, licenta. Pentru AI: unealta + planul + data. Pentru
   CC-BY: si in `assets/CREDITS.md`. Fara ele `ProbeAudioCatalog` pica.
4. Inregistreaza-l in `AudioManager.SFX` (sau pe bus-ul de muzica, cand exista).
5. Fisierul sursa nemodificat sta **in afara repo-ului** (ca la modele:
   `D:/GameDev/downloaded assets/`).

Un fisier audio in `assets/audio/` care **nu** e in tabel se trateaza ca
licenta necunoscuta — adica se scoate pana se dovedeste.

## Datorie tehnica: doua fisiere nu se mai regenereaza

`gion_bayashi.wav` si `gion_wheels.wav` din git **nu** mai pot fi reproduse de
`tools/generate_sfx.gd` in forma lui actuala. Masurat (14 oct 2026):

| | lungime | RMS commit / regenerat | dif. medie | dif. varf |
|---|---|---|---|---|
| `gion_bayashi` | identica (66150 cadre) | 3098 / 2943 | 209 | 43,1% din scala |
| `gion_wheels` | identica (44982 cadre) | 2970 / 2995 | 2839 | 79,1% din scala |

Nu e nedeterminism: doua rulari consecutive dau acelasi rezultat, iar celelalte
26 de fisiere ies identice bit-pentru-bit. Lungimile si nivelurile (RMS) sunt
practic egale — deci nu e un fisier «stricat», e **aceeasi reteta cu alta
realizare de zgomot**: fisierele au fost comise inainte de o ajustare ulterioara
a functiilor lor.

Consecinta practica: cine ruleaza generatorul primeste doi fisiere modificati in
`git status`, fara sa fi schimbat nimic — exact capcana pe care comentariile din
generator incearca sa o previna pentru ordinea apelurilor.

De decis (nu rezolvat aici, fiindca schimba sunetul a doua hazarde din Kyoto):
fie se accepta renderul nou si se comit cele doua fisiere, fie se restaureaza
functiile care au produs versiunile din git. **Pana atunci: nu comite cele doua
fisiere daca apar modificate dupa o rulare a generatorului.**
