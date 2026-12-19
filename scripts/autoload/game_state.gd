extends Node
## Singleton (autoload): stare globala intre scene, puntea touch, setari
## persistate, garaj (masina si soferul alese) si starea campionatului.

const RACE_SCENE: String = "res://scenes/race/Race.tscn"
const MENU_SCENE: String = "res://scenes/main_menu/MainMenu.tscn"
const SETTINGS_PATH: String = "user://settings.cfg"
const RECORDS_PATH: String = "user://records.cfg"
## Caile efective ale save-urilor (schema si migrarea: SaveSchema). Sondele le
## redirectioneaza ca sa nu atinga save-ul real; `TOY_RACER_SAVE_DIR` le muta
## inca dinainte de `_ready` (vezi `SaveSchema.dir_override`).
var settings_path: String = SETTINGS_PATH
var records_path: String = RECORDS_PATH

## Garajul: toate masinile jucabile. O masina noua = un .tres nou aici.
## Modele: Free Low Poly Vehicles Pack de RgsDev (CC0).
const CAR_DATA: Array[Resource] = [
	preload("res://scenes/cars/data/muscle.tres"),
	preload("res://scenes/cars/data/police_sports.tres"),
	preload("res://scenes/cars/data/taxi.tres"),
	preload("res://scenes/cars/data/bus.tres"),
	preload("res://scenes/cars/data/firetruck.tres"),
	preload("res://scenes/cars/data/buggy.tres"),
	# Garajul v2 (oct 2026): masinile noi stau la COADA, ca indicii de mai sus
	# (Race.AI_CARS) sa nu se mute. Ce e pe disc (masina aleasa, fantomele) e pe
	# `CarData.id` din #690 si nu mai depinde de ordinea de aici.
	preload("res://scenes/cars/data/ambulance.tres"),
	preload("res://scenes/cars/data/hotrod.tres"),
	preload("res://scenes/cars/data/tow_truck.tres"),
	preload("res://scenes/cars/data/monster.tres"),
]
## Traficul de tuk-tuk-uri (Jodhpur): NU e in garaj (nu se poate alege ca
## masina de jucator/AI de cursa) — separat de CAR_DATA ca sa nu apara din
## greseala in lineup-ul AI_CARS sau la selectia de masina.
const CAR_DATA_TUKTUK: CarData = preload("res://scenes/cars/data/tuktuk.tres")

## Soferii: skinurile figurinei, alese in garaj SEPARAT de masina (decizia
## dezvoltatorului, 17 oct 2026). Un skin nou = un .tres nou aici. Primul e
## implicitul jucatorului. Adversarii primesc soferi trasi la sorti din aceeasi
## lista (`fill_ai_drivers`), niciodata al jucatorului.
## Cele patru figurine-placeholder din cutii (blue/red/yellow/green) au fost
## scoase pe 15 dec 2026, la cererea dezvoltatorului; un save care le mai
## numeste cade pe implicit (`SaveSchema.RETIRED_DRIVER_IDS`).
const DRIVER_DATA: Array[Resource] = [
	# Soferii v2 (nov 2026): figurine rotunjite, cate una per tara.
	preload("res://scenes/cars/data/drivers/driver_cowboy.tres"),
	preload("res://scenes/cars/data/drivers/driver_samurai.tres"),
	preload("res://scenes/cars/data/drivers/driver_bavarian.tres"),
	preload("res://scenes/cars/data/drivers/driver_royal_guard.tres"),
	preload("res://scenes/cars/data/drivers/driver_artist.tres"),
	preload("res://scenes/cars/data/drivers/driver_lumberjack.tres"),
	preload("res://scenes/cars/data/drivers/driver_swagman.tres"),
	preload("res://scenes/cars/data/drivers/driver_centurion.tres"),
	preload("res://scenes/cars/data/drivers/driver_footballer.tres"),
	preload("res://scenes/cars/data/drivers/driver_flamenco.tres"),
	preload("res://scenes/cars/data/drivers/driver_luchador.tres"),
	preload("res://scenes/cars/data/drivers/driver_cricketer.tres"),
]

## Pistele: REGISTRUL uneltelor, nu ordinea din cursa rapida. Jucatorul vede
## `QuickRaceTracks.indices()` — fara bancurile de test (`TrackInfo.test_bench`:
## Dunele, Okinawa manual), ordonate pe cupe (#680). Ordinea de aici nu se
## schimba: uneltele o indexeaza cu literal. O pista noua se ADAUGA la coada.
##
## Campionatul NU mai sta pe primele pozitii din lista (vechiul CHAMP_ROUNDS,
## care facea din indicii 0-2 campionatul): din oct 2026 cupele din WORLD CUP
## isi numesc pistele prin `TrackInfo.id`, in `WORLD_CUPS`. Deci un swap aici
## nu mai muta nicio cupa.
const TRACK_SCENES: Array[String] = [
	"res://scenes/tracks/Track01.tscn",
	"res://scenes/tracks/Track08.tscn",
	# Track21 = INDEXUL 2 (Transfagarasan). PRIMUL SWAP din proiect: pana acum
	# Monument Valley, Okinawa si Transfagarasanul doar se ADAUGASERA la coada,
	# cu nota "pana la swap". Aici Alpii (Track09) IES din lista de joc si
	# Transfagarasanul le ia locul (pe atunci si runda 3 a vechiului
	# campionat): decizia dezvoltatorului, 14 oct 2026, nu un efect
	# secundar — brief transfagarasan.md §8.
	# Track09 RAMANE IN REPO ca banc de test: probe_track09_fracs,
	# probe_alpine_terrain si verify_all_tracks_load il incarca PE CALE
	# ("res://scenes/tracks/Track09.tscn"), nu prin index, deci swap-ul nu le
	# atinge. Uneltele cer Transfagarasanul cu --track=2 SAU --track=21
	# (resolve_track_index il gaseste si dupa numarul scenei).
	"res://scenes/tracks/Track21.tscn", # Transfagarasan = INDEXUL 2
	"res://scenes/tracks/Track10.tscn",
	"res://scenes/tracks/Track11.tscn",
	"res://scenes/tracks/Track12.tscn",
	# Track13 = INDEXUL 6, nu 13. Cele doua conventii traiesc alaturi si
	# `resolve_track_index` de mai jos le impaca; nota e aici fiindca de aici
	# se citeste lista, si fiindca de fiecare data cand s-a adaugat o pista
	# cineva a scris --track= cu numarul scenei (memoria
	# `indici-de-pista-intre-unelte`). `snapshot`/`probe_race` vor 6,
	# `probe_decor`/`survey_terrain` vor 13.
	"res://scenes/tracks/Track13.tscn",
	"res://scenes/tracks/Track14.tscn", # Serengeti = INDEXUL 7
	"res://scenes/tracks/Track15.tscn", # Machu Picchu = INDEXUL 8
	"res://scenes/tracks/Track16.tscn", # Fiordland = INDEXUL 9
	"res://scenes/tracks/Track17.tscn", # Jodhpur = INDEXUL 10
	# Track18 = INDEXUL 11, nu 18 (aceeasi capcana ca la Track13/Track17):
	# `snapshot`/`probe_race`/`probe_layout` vor 11, `probe_decor`/`probe_manual`
	# vor 18 (memoria `probe-decor-numar-de-scena`).
	"res://scenes/tracks/Track18.tscn", # Kyoto = INDEXUL 11
	# Track19 = INDEXUL 12 (Monument Valley, brief monument_valley.md §7): la
	# COADA listei. Swap-ul peste Dunele (indexul 0) NU se mai face (#680, nov
	# 2026): Dunele raman banc de test pe indexul 0, ascunse jucatorului prin
	# `TrackInfo.test_bench`, iar ordinea din cursa rapida o da QuickRaceTracks.
	# Uneltele o adreseaza cu --track=19 (resolve_track_index o gaseste dupa
	# numarul scenei).
	"res://scenes/tracks/Track19.tscn", # Monument Valley = INDEXUL 12
	# Track20 = INDEXUL 13 (Okinawa, brief okinawa.md §7): la COADA listei.
	# Ca la Monument Valley, swap-ul nu se mai face (#680): Okinawa manual
	# (Track08) ramane banc de test pe indexul 1, ascunsa prin `test_bench`.
	# Uneltele o
	# adreseaza cu --track=20 (resolve_track_index o gaseste dupa numarul scenei;
	# probe_decor/probe_manual vor 20, snapshot/probe_race/probe_layout vor 13 SAU 20).
	"res://scenes/tracks/Track20.tscn", # Okinawa = INDEXUL 13
	# Track22 = INDEXUL 14 (Ha Long, brief halong.md §7). Prima pista care se
	# ADAUGA fara sa inlocuiasca nimic: Monument Valley, Okinawa si
	# Transfagarasanul luaseră locul Dunelor, Okinawei manuale si Alpilor, deci
	# aici NU urmeaza un swap.
	#
	# INDEXUL 14, nu 15: la integrarea cu main, swap-ul Transfagarasanului (care
	# l-a mutat pe INDEXUL 2, peste Alpii) a scos intrarea lui de la coada, deci
	# Ha Long urca cu o poziţie. Pe ramura de fundatie era 15, cand Track21 era
	# inca la coada.
	#
	# Uneltele o adreseaza cu --track=22 (resolve_track_index o gaseste dupa
	# numarul scenei); probe_decor/probe_manual vor 22, snapshot/probe_race/
	# probe_layout vor 14 SAU 22 (memoria probe-decor-numar-de-scena).
	"res://scenes/tracks/Track22.tscn", # Ha Long = INDEXUL 14
	# Track23 = INDEXUL 15 (Carrara, brief carrara.md): la COADA listei, fara swap. Uneltele o
	# adreseaza cu --track=15 (snapshot / probe_race / probe_layout / probe_buried) SAU --track=23
	# (resolve_track_index o gaseste dupa numarul scenei); probe_decor / probe_manual iau DOAR
	# numarul scenei, 23 (memoria `probe-decor-numar-de-scena`).
	"res://scenes/tracks/Track23.tscn", # Carrara = INDEXUL 15
	# Track24 = INDEXUL 16 (Angkor, brief angkor.md §7 pasul 2): la COADA listei, fara swap.
	# --track=16 SAU --track=24 la snapshot / probe_race / probe_layout; probe_decor / probe_manual
	# iau DOAR numarul scenei, 24 (memoria `probe-decor-numar-de-scena`).
	"res://scenes/tracks/Track24.tscn", # Angkor = INDEXUL 16
	# Track25 = INDEXUL 17 (San Francisco, brief san_francisco.md §7 pasul 2): la COADA listei,
	# fara swap. --track=17 SAU --track=25 la snapshot / probe_race / probe_layout; probe_decor /
	# probe_manual iau DOAR numarul scenei, 25 (memoria `probe-decor-numar-de-scena`).
	"res://scenes/tracks/Track25.tscn", # San Francisco = INDEXUL 17
]
const TRACK_NAMES: Array[String] = [
	"Dunele", "Okinawa manual", "Transfagarasan", "Baikal", "Stromboli",
	"Chongqing", "Cappadocia", "Serengeti", "Machu Picchu", "Fiordland",
	"Jodhpur", "Kyoto", "Monument Valley", "Okinawa", "Ha Long", "Carrara",
	"Angkor", "San Francisco",
]

## Cupele din WORLD CUP: patru cupe de cate patru curse, puncte cumulate —
## toate cele 16 piste de lansare (#704). Raman PE DINAFARA doar bancurile de
## test, Dunele si Okinawa manual (indicii 0-1).
##
## Primele trei (decizia dezvoltatorului, 30 oct 2026) impart 12 piste pe
## geografie, ALTFEL decat lumile carierei, ca modul sa nu fie aceeasi grila
## jucata a doua oara; fiecare se deschide cu o pista din lumea 1 a carierei
## (cea mai blanda). A patra (decizia dezvoltatorului, 19 nov 2026) e Ha Long,
## Carrara, San Francisco, Angkor, in ordinea asta — aceleasi patru piste ca
## lumea 4 a carierei, deci regula „altfel decat cariera" nu i se aplica.
const WORLD_CUPS: Array[Resource] = [
	preload("res://scenes/world_cup/data/asia_cup.tres"),
	preload("res://scenes/world_cup/data/europe_cup.tres"),
	preload("res://scenes/world_cup/data/frontier_cup.tres"),
	preload("res://scenes/world_cup/data/wonders_cup.tres"),
]


## Traduce un `--track=N` de pe linia de comanda in POZITIE din TRACK_SCENES.
##
## Uneltele din tools/ folosesc doua conventii, si amandoua sunt legitime:
## `snapshot`/`probe_race` iau POZITIA din lista asta (Stromboli = 4), fiindca
## pornesc o cursa prin GameState.selected_track; `probe_decor`/`survey_terrain`
## iau NUMARUL SCENEI (Track11 = 11), fiindca baleiaza fisierele direct de pe
## disc, inclusiv piste care nu sunt in lista.
##
## Pana acum `snapshot` facea `clampi()` pe numar: un `--track=11` dat din
## reflex devenea TACUT indexul 4. Pe Stromboli a nimerit pista buna din pur
## noroc, dar `--track=8` pentru Okinawa ar fi randat tot Stromboli si ar fi
## trecut drept dovada ca "Okinawa e neschimbata". O verificare care nu poate
## da gres nu verifica nimic.
##
## Deci: indexul CASTIGA (orice comanda veche merge la fel), iar un numar care
## nu e index valid dar e numar de scena din lista se rezolva ca numar de scena,
## in loc sa fie retezat. Ce nu e nici una, nici alta -> -1, adica eroare la
## apelant. Numerele ambigue (cu 18 piste: 1 si 8-17, de ex. 12 = index Monument
## Valley, dar scena Track12 = Chongqing) se rezolva ca index, ca sa nu se schimbe
## sub picioare comenzile existente. De aceea uneltele nu-si mai numesc pista cu
## un numar scris in cod (#718: 63 de apeluri incarcau tacut alta pista): calea
## scenei, `TrackInfo.index_of_id(&"...")` sau, de pe linia de comanda,
## `resolve_track_arg` cu "Track12" / "chongqing". Garda: pas in verify_local.sh.
static func resolve_track_index(n: int) -> int:
	if n >= 0 and n < TRACK_SCENES.size():
		return n
	var wanted := "res://scenes/tracks/Track%02d.tscn" % n
	return TRACK_SCENES.find(wanted)


## Pozitia in TRACK_SCENES a unei scene numite FARA ambiguitate: "Track12",
## "track12" sau calea intreaga. -1 daca scena nu e in lista (Track09, de
## exemplu, sta doar pe disc). Spre deosebire de `resolve_track_index`, aici
## nu exista doua citiri: "Track12" e Chongqing si atat (#718).
static func index_of_scene(scene: String) -> int:
	var s := scene.strip_edges()
	if s.begins_with("res://"):
		return TRACK_SCENES.find(s)
	var low := s.to_lower().trim_suffix(".tscn")
	if not low.begins_with("track") or not low.substr(5).is_valid_int():
		return -1
	return TRACK_SCENES.find("res://scenes/tracks/Track%02d.tscn" % low.substr(5).to_int())


## Un `--track=` dat ca TEXT, pentru unelte. Un numar merge EXACT ca pana acum
## (`resolve_track_index`: indexul castiga, deci comenzile vechi nu se schimba).
## Formele fara ambiguitate (#718): numele scenei ("Track12") sau id-ul pistei
## (`TrackInfo.id`: "chongqing", "monument_valley"). Necunoscut -> -1.
static func resolve_track_arg(arg: String) -> int:
	var s := arg.strip_edges()
	if s.is_valid_int():
		return resolve_track_index(s.to_int())
	var by_scene := index_of_scene(s)
	if by_scene >= 0:
		return by_scene
	return TrackInfo.index_of_id(StringName(s.to_lower()))


## Eticheta pentru linia "pista masurata" a unei sonde: `track_label`, plus o
## avertizare cand `--track=` a fost un numar ambiguu (index al unei piste SI
## numar de scena al alteia), ca rezultatul sa spuna pe ce pista a fost.
static func track_arg_label(arg: String, index: int) -> String:
	var label := track_label(index)
	var s := arg.strip_edges()
	if not s.is_valid_int():
		return label
	var as_scene := TRACK_SCENES.find("res://scenes/tracks/Track%02d.tscn" % s.to_int())
	if as_scene < 0 or as_scene == index:
		return label
	return "%s — ATENTIE: --track=%s e INDEXUL; scena Track%02d e %s (cere-o cu --track=Track%02d)" % [
		label, s, s.to_int(), TRACK_NAMES[as_scene], s.to_int()]


## Numele lizibil pentru un index deja rezolvat — pentru mesajele uneltelor.
static func track_label(index: int) -> String:
	if index < 0 or index >= TRACK_SCENES.size():
		return "?"
	return "%s (%s)" % [TRACK_NAMES[index],
		String(TRACK_SCENES[index]).get_file().get_basename()]

## Scena pistei curente: suprascrierea sondei, altfel din lista de joc.
func current_track_scene() -> String:
	if not track_scene_override.is_empty():
		return track_scene_override
	return TRACK_SCENES[selected_track]


## Puncte pe pozitie (locul 1..6) in WORLD CUP: 6-5-4-3-2-1, decizia
## dezvoltatorului (oct 2026; inainte 10-8-6-4-2-1). Pasul egal intre locuri
## face ca fiecare depasire sa valoreze la fel, si pe podium si in coada.
## Sub ultima pozitie punctata nu se da nimic (`record_results`).
const CHAMP_POINTS: Array[int] = [6, 5, 4, 3, 2, 1]

# Config cursa.
var total_laps: int = 3
## Adversarii. 5 AI + jucatorul = 6 masini pe grila.
var ai_count: int = 5
## Suprascrie `Track.traffic_count` la constructie — vezi `Race._ready`
## (`track.traffic_count = traffic_override` cand >= 0). -1 (implicit) =
## neatins, fiecare pista foloseste `traffic_count` propriu (0 pe toate in
## afara de Jodhpur). Acelasi tipar ca `ai_count`: singurul punct din care
## `tools/probe_race.gd` poate injecta `--traffic=N` INAINTE ca `Race._ready`
## sa apuce sa cheme `_spawn_traffic()` — `Race` isi construieste pista si isi
## cheama proprul `_ready` sincron, in interiorul lui `add_child`, deci nu
## exista alt moment in care sonda sa apuce sa scrie pe `track` direct.
var traffic_override: int = -1
## Lineup-ul AI pentru sonde (`tools/car_balance.sh` prin `ProbeRace
## --ai-cars=`): indecsi in `CAR_DATA`, unul per adversar, in ordinea
## sloturilor. Gol (implicit) = `Race.AI_CARS`, lineup-ul jocului. Acelasi
## tipar ca `traffic_override`: singurul punct din care o sonda poate schimba
## grila INAINTE ca `Race._spawn_cars` sa ruleze. O lista mai scurta decat
## `ai_count` se repeta ciclic, ca si `AI_CARS`. Matricea de echilibru pune
## toate cele 6 masini din garaj pe aceeasi grila (docs/cariera §2.1, §11 pas 0).
var ai_cars_override: Array[int] = []
## Scena de pista folosita IN LOC de `TRACK_SCENES[selected_track]` (sonde:
## piste sintetice care nu trebuie sa intre in lista de joc, ex. tools/
## SondaCarraraB.tscn). Gol (implicit) = lista. Acelasi tipar ca
## `traffic_override`: singurul punct din care o sonda poate schimba pista
## INAINTE ca `Race._ready` sa o incarce. Vezi `current_track_scene()`.
var track_scene_override: String = ""
## Comutatorul global al evenimentelor de tur (`LapEvent`, Piste vii dec 2026).
## Nu e setare de jucator si nu se persista: exista ca A/B-ul sa ruleze din
## ACELASI build (`ProbeRace --lap-events=0`), cu tot codul nou la locul lui si
## doar declansarea stinsa. Implicit pornit.
var lap_events_enabled: bool = true
## Lungimea cursei vazuta de ascultatorii de tur (`Track.LAP_LISTENER_GROUP`),
## pentru sonde: ProbeRace ruleaza cu `total_laps = 99` (cursa nu se termina
## singura), deci „ultimul tur" n-ar veni niciodata. `--event-laps=3` il pune pe
## 3 fara sa opreasca cursa la sosire, ca toate masinile sa-si termine ultimul
## tur sub ochii sondei. -1 (implicit) = `total_laps`.
var lap_events_total_override: int = -1

# Selectii (masina si soferul alese se persista).
var selected_car: int = 0
## Index in DRIVER_DATA. Se aplica DOAR masinii jucatorului, pe orice caroserie
## deschisa; adversarii primesc soferi trasi la sorti (`fill_ai_drivers`).
var selected_driver: int = 0
var selected_track: int = 0
## Nivelul adversarilor ales in QUICK RACE / WORLD CUP (index in
## `AiSkill.LEVEL_PATHS`, persistat), si cel aplicat cursei care porneste: -1 =
## profilul implicit (cariera, sonde, orice cursa care nu trece pe aici).
var ai_level: int = AiSkill.DEFAULT_LEVEL
var race_ai_level: int = -1
## Panoul pe care MainMenu il deschide direct la intrare (&"career" dupa o
## cursa de cariera). Citit o singura data si golit.
var menu_open_panel: StringName = &""


## Figurina aleasa in garaj, gata de dat lui `Car.apply_data` ca override.
func selected_driver_model() -> PackedScene:
	return driver_model(selected_driver)


## Figurina soferului `index` din DRIVER_DATA; in afara listei, implicitul.
static func driver_model(index: int) -> PackedScene:
	if index < 0 or index >= DRIVER_DATA.size():
		index = 0
	return (DRIVER_DATA[index] as DriverData).model

# Campionat (WORLD CUP): cursele cupei, punctaj cumulat per "slot"
# (0 = jucatorul, 1.. = AI). In memorie cat se joaca; dupa fiecare cursa
# terminata cupa se scrie pe disc (`WorldCupSave`, `champ_save_progress`), cate
# un save per cupa SI per nivel AI, iar din meniu se reia cu CONTINUE
# (`continue_championship`). Iesirea in MENU in mijlocul cursei nu scrie nimic:
# CONTINUE reporneste cursa aceea de pe grila.
var champ_active: bool = false
var champ_round: int = 0
## Cupa in desfasurare (una din WORLD_CUPS).
var champ_cup: WorldCup
## Masinile adversarilor pe toata cupa: indici in CAR_DATA, unul per slot AI,
## trasi la `start_championship`. Raman aceleasi de la o cursa la alta, ca
## punctele de pe slot sa fie ale aceleiasi masini.
var champ_ai_cars: Array[int] = []
## Soferii adversarilor pe toata cupa: indici in DRIVER_DATA, unul per slot AI,
## trasi la `start_championship` si scrisi in save-ul cupei (cererea
## dezvoltatorului, 15 dec 2026: soferul tras pe o masina ramane al ei cat tine
## cupa). Gol sau incomplet (save de dinainte) = se completeaza la prima cursa,
## vezi `champ_drivers_for_race`.
var champ_ai_drivers: Array[int] = []
## Un slot per masina din cursa; se dimensioneaza din `ai_count`, nu cu o lista
## scrisa de mana — altfel adaugarea unui adversar iese in afara tabloului.
## Se reface la fiecare `start_championship`; valoarea de aici e doar ca tabloul
## sa nu fie gol daca il citeste cineva inainte de prima cursa.
var champ_points: Array[int] = [0, 0, 0, 0, 0, 0]

# Setari utilizator (persistate).
var steer_sensitivity: float = 1.0
var sfx_volume: float = 1.0
var engine_volume: float = 1.0
## Muzica (bus-ul `Music`). Sub 1 din fabrica: piesa e fond, nu informatie.
var music_volume: float = 0.8

# Camera: FACTORI peste valorile din ChaseCamera, nu cote absolute.
#
# Asa reglajul jucatorului supravietuieste unei schimbari a camerei de baza (si
# invers: cand tunam camera in cod, nu calcam peste preferinta lui), iar
# scalarea per vehicul — autobuzul sta mai departe decat muscle car-ul — ramane
# intacta: se inmulteste, nu se inlocuieste.
var cam_distance_scale: float = 1.0
var cam_height_scale: float = 1.0
var cam_fov_scale: float = 1.0
## Cat de repede se aseaza camera in spatele masinii. Sub 1.0 = mai lenesa.
var cam_follow_scale: float = 1.0

## Limba aleasa in SETTINGS: un cod din `Localization.LOCALES`, sau "" = limba
## telefonului. Se tine EXACT cum a venit de pe disc (si un cod pe care build-ul
## asta nu-l stie ramane, dormant); limba efectiva o decide `Localization.resolve`.
var language: String = ""

## Turul ghidat (#678) a fost terminat SAU sarit: nu se mai ofera la pornire
## (se reia din SETTINGS). Persistat. Logica sta in TutorialDirector.
var tutorial_done: bool = false
## Cursa curenta e turul ghidat: fara adversari, cu indiciile peste HUD.
## Doar pe sesiune; `go_to_menu` il stinge.
var tutorial_run: bool = false

## Contorul de performanta din HUD (FPS, desene, triunghiuri, timp GPU).
## E prima unealta pe care o pornesti pe telefon: fara ea, "merge prost" nu
## are cifra, iar cifra e singura care spune DACA sunt umbrele, ceata sau
## particulele. Persistat ca sa nu-l repornesti la fiecare build.
var show_perf: bool = false

## Comutatorul ascuns de dezvoltator (19 nov 2026): toate masinile din garaj
## deschise, fara sa le castigi in cariera. Se aprinde cu 7 atingeri pe titlul
## GARAGE in 3 secunde (GaragePanel), deci exista si in build-ul de release de
## pe telefon (iOS e `--export-release`). Nu scrie NIMIC in progresul carierei:
## `Career.is_car_unlocked` il citeste, garajul castigat ramane neatins.
## Persistat, ca sa nu-l reaprinzi la fiecare pornire.
var dev_unlock_all_cars: bool = false

## Telemetria de pozitie (LocationTelemetry): unde e masina pe pista, in
## coordonatele uneltelor (`--frac`, index, metri, lateral). F3 in cursa sau
## din SETARI pe telefon. Persistata, ca si contorul.
var show_location: bool = false

## TEST (optiunea D din oct 2026): un SpotLight3D adevarat pe farurile
## masinii jucatorului, pe pistele de noapte, in locul baltii de lumina false.
## Setare ca sa se poata compara la volan, din pauza; prima de stins daca
## device-ul nu tine 60 fps (vezi CarLights).
var real_headlight: bool = true
## Vibratie la impacturi, aterizari dure si pornirea turbo-ului (telefon si
## manete). Doar jucatorul; implicit pornita. Vezi HapticsFeed.
var haptics_enabled: bool = true
## ACCESIBILITATE (fotosensibilitate): fulgerul musonului (LightningFlash, Angkor) nu mai
## albeste ecranul — devine un puls lent de lumina ambientala. Implicit oprita.
var reduce_flashes: bool = false
## NIVELUL GRAFIC — comutatorul de device din planul de grafica pe mobil.
##   0 = ECONOMIC: fara umbre dinamice, fara glow, randare 3D la ~720 px
##       inaltime pe telefon. Ce ramane e AO-ul copt + blob-ul masinii.
##   1 = NORMAL (implicit): umbre + glow; pe telefon randarea 3D la ~864 px
##       inaltime si MSAA 4x (pe un GPU cu placi 4x la 0.75 e mai ieftin si
##       mai curat decat 2x la nativ); pe desktop rezolutie nativa.
##       Pe telefon umbra e in PROFILUL IEFTIN (vezi SHADOW_DISTANCE_MOBILE).
##   2 = MAXIM: totul, la rezolutie nativa, MSAA 4x, umbra cum o cere tema.
## Umbrele si glow-ul se citesc la construirea pistei (Track.gfx_tier), deci
## schimbarea lor se vede la urmatoarea cursa; scala si MSAA se aplica pe loc.
const GFX_TIER_NAMES: Array[String] = ["Low", "Normal", "High"]
var gfx_tier: int = 1

## PROFILUL IEFTIN DE UMBRA al telefonului pe Normal (26 oct 2026). Pe iPhone
## 12 Pro, Kyoto si Jodhpur cadeau pe Normal cu umbre „chiar si cu 1 felie".
## Masurat cu ProbePerf --mobile: 2 felii -> 1 felie taie ~10% din costul
## umbrei, umbra stinsa taie ~30% din cadru. Deci costul NU e in cascade, e in
## pixelii care PRIMESC umbra: fiecare pixel luminat pana la `shadow_distance`
## (90 m) citeste harta de umbra cu filtrul moale (soft_shadow_filter_quality
## 2 = 4 esantioane; implicitul Godot pe mobil e 0 = Hard, 1 esantion).
## Profilul schimba exact asta: filtru Hard, plafon de distanta (pixelii de
## dincolo sar peste citire; harta de 2048 ajunge la 37 texeli/m, deci muchia
## dura ramane mica) si o singura cascada (fara banda de amestec intre felii,
## care citeste ambele harti). Nivelul MAXIM pastreaza reglajele temei; pe
## desktop nu se aplica (bugetul de acolo nu e cel de pe telefon).
const SHADOW_DISTANCE_MOBILE: float = 55.0
## Pragul de LOD al mesh-urilor importate (px pe ecran sub care se trece la
## nivelul mai grosier), per nivel, pe telefon: Economic / Normal / Maxim.
## Masurat pe Jodhpur: 8 px taie ~23% din triunghiuri; pe desktop ramane 1.
const MESH_LOD_PX_MOBILE: Array[float] = [8.0, 4.0, 1.0]
## Starea EFECTIVA a filtrului de umbra (RenderingServer n-are getter), citita
## de HUD pentru linia de optiuni.
var shadow_filter_hard: bool = false
var _shadow_atlas_px: int = 0

## Oamenii din cursa, in ordinea grilei (primul e cel urmarit de camera).
## GOL = un singur om, ca intotdeauna: masina si soferul din garaj, orice tasta
## si orice maneta. Doar cursa rapida il citeste; cariera, cupa, contratimpul si
## turul ghidat raman pentru un singur om (vezi `Race._human_seats`).
var human_seats: Array[HumanSeat] = []
## Doar pentru sonde: `"keys"` (tastatura impartita) sau `"pads"` (manetele 0 si
## 1) pune doi oameni in orice cursa rapida, fara meniu. Primul ia masina si
## soferul din garaj, al doilea pe urmatoarele din lista. Gol = oprit. Vezi
## `Race._human_seats`. Jocul nu-l mai aprinde: oamenii se aleg in QUICK RACE.
var debug_split: String = ""
## Cati oameni intra in cursa rapida: PLAYERS 1 / 2 din QUICK RACE
## (`PlayersSelector`, doar pe PC). Nu se salveaza: la repornire esti singur.
## `-- --splitscreen` porneste jocul cu 2 deja ales.
var quick_race_players: int = 1
## Oameni pe ecranul impartit (decizia din 18 dec 2026: doi la lansare).
const MAX_HUMANS := 2

# Puntea touch. Conventia ecranului: -1 = stanga, +1 = dreapta.
var touch_steer: float = 0.0
var touch_drift: bool = false
var touch_turbo: bool = false
## Gazul, de cand acceleratia e explicita (oct 2026): butonul ^ din
## dreapta-jos. Inainte orice deget pe ecran insemna gaz (auto-accelerate).
var touch_gas: bool = false
## Frana / marsarierul (butonul v). Aceeasi comanda: `throttle < 0` franeaza
## cat mergi inainte, si devine marsarier cand aproape ai oprit.
var touch_brake: bool = false
## Cel putin un deget pe ecran. NU mai comanda gazul (auto-accelerate a fost
## scos in oct 2026) — a ramas doar informativ, pentru sonde.
var touch_active: bool = false

# Best lap per pista (`TrackInfo.id` -> milisecunde), persistat. Cheia e id-ul
# (#690), nici indexul (la stergerea sau reordonarea unei piste, indexul ramas
# liber era mostenit de alta pista), nici numele de afis (redenumirea lui
# Monument Valley, #673, ar fi pierdut recordul). Un id necunoscut ramane in
# dictionar, dormant, si se salveaza inapoi.
var records: Dictionary = {}
## Recordul pe toata cursa (#498), separat de cel pe tur: cheie
## `race_record_key` (pista + numarul de ture — un record pe 3 ture nu se
## compara cu unul pe 5), valoare in ms.
var race_records: Dictionary = {}
## Masina / soferul din settings.cfg cu un id care nu mai e in garaj: selectia a
## cazut pe 0, dar id-ul se scrie inapoi pana alege jucatorul altceva.
var _dormant_car: StringName = &""
var _dormant_driver: StringName = &""
## Fisierul e de la un build mai nou (sau migrarea n-a putut fi scrisa): nu se
## salveaza peste el.
var _settings_read_only: bool = false
var _records_read_only: bool = false

func _ready() -> void:
	_read_last_load_trace()
	var save_dir := SaveSchema.dir_override()
	if save_dir != "":
		settings_path = save_dir + SETTINGS_PATH.get_file()
		records_path = save_dir + RECORDS_PATH.get_file()
	load_settings()
	load_records()
	apply_gfx_tier()
	# Inainte de orice ecran: limba (si, in japoneza, fontul japonez).
	Localization.apply(language)
	for arg in OS.get_cmdline_user_args():
		if arg == "--splitscreen" or arg.begins_with("--splitscreen="):
			quick_race_players = MAX_HUMANS


## URMA INCARCARII (nov 2026). Kyoto se inchidea pe iPhone cu bara la ~40% si
## iOS nu lasa nici JetsamEvent, nici raport de crash. Fiecare pas al
## incarcarii se scrie aici (deschis + inchis pe fiecare linie, deci ajunge pe
## disc chiar daca procesul moare in pasul urmator); la pornirea urmatoare,
## SETARI arata unde s-a oprit ultima incarcare neterminata.
const LOAD_TRACE_PATH := "user://load_trace.txt"
const LOAD_TRACE_DONE := "== OK"
## Ultima incarcare NETERMINATA, citita la pornire ("" daca s-a terminat).
var last_load_trace: String = ""
var _load_trace_t0: int = 0


func load_trace_begin(label: String) -> void:
	_load_trace_t0 = Time.get_ticks_msec()
	var f := FileAccess.open(LOAD_TRACE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_line("%s | %s" % [label, Time.get_datetime_string_from_system()])
		f.close()


func load_trace(step: String) -> void:
	var f := FileAccess.open(LOAD_TRACE_PATH, FileAccess.READ_WRITE)
	if f == null:
		return
	f.seek_end()
	# `get_static_memory_usage` da 0 in build-ul de release (telefon); memoria
	# video si memoria libera a sistemului merg si in release.
	var info := OS.get_memory_info()
	f.store_line("%6.1f s  %s  (vram %d MB, free %d MB)" % [
		(Time.get_ticks_msec() - _load_trace_t0) / 1000.0, step,
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576,
		int(info.get("available", -1)) / 1048576])
	f.close()


## Linia de final e SIMPLA (fara timp/memorie), ca `_read_last_load_trace` sa
## o recunoasca dupa sfarsitul fisierului.
func load_trace_end() -> void:
	var f := FileAccess.open(LOAD_TRACE_PATH, FileAccess.READ_WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(LOAD_TRACE_DONE)
	f.close()


func _read_last_load_trace() -> void:
	if not FileAccess.file_exists(LOAD_TRACE_PATH):
		return
	var text := FileAccess.get_file_as_string(LOAD_TRACE_PATH).strip_edges()
	if text == "" or text.ends_with(LOAD_TRACE_DONE):
		return
	# Toata urma (panoul deruleaza): ultimele 8 linii nu aratau unde erau
	# celelalte constructii cand a murit padurea.
	var lines := text.split("\n")
	var keep: PackedStringArray = [lines[0]]
	if lines.size() > 61:
		keep.append("…")
	for i in range(maxi(1, lines.size() - 60), lines.size()):
		keep.append(lines[i])
	last_load_trace = "\n".join(keep)


## Aplica nivelul grafic pe ce se poate schimba PE LOC: scala de randare 3D
## si MSAA pe viewport-ul radacina, plus steagul static pe care il citeste
## Track la construirea pistei (umbre, glow). Track e @tool si nu poate
## atinge un autoload din editor, de aceea nu citeste GameState direct.
##
## Scala se da ca INALTIME-TINTA, nu ca factor: un iPhone are 1170-1290 px
## pe inaltime in landscape, un iPad 1640+, un desktop 720-1440 — acelasi
## 0.75 ar insemna altceva pe fiecare. Pe desktop ramane nativ la orice
## nivel: dezvoltatorul trebuie sa vada cadrul intreg, iar bugetul de acolo
## nu e cel de pe telefon.
func apply_gfx_tier() -> void:
	Track.gfx_tier = gfx_tier
	var vp := get_viewport()
	if vp == null:
		return
	var mobile := OS.has_feature("mobile")
	# Profilul ieftin de umbra (vezi SHADOW_DISTANCE_MOBILE): plafonul si
	# cascada unica le citeste Track la construirea soarelui, filtrul se
	# aplica pe loc, global.
	var cheap_shadows := mobile and gfx_tier == 1
	Track.shadow_distance_cap = SHADOW_DISTANCE_MOBILE if cheap_shadows else 0.0
	Track.shadow_single_split = cheap_shadows
	_set_shadow_filter(cheap_shadows or _project_shadow_filter() == RenderingServer.SHADOW_QUALITY_HARD)
	_set_shadow_atlas(_project_shadow_size())
	vp.mesh_lod_threshold = MESH_LOD_PX_MOBILE[gfx_tier] if mobile else 1.0
	if mobile:
		var target_h: float = [720.0, 864.0, 100000.0][gfx_tier]
		# Inaltimea in PIXELI FIZICI, nu `get_visible_rect()`: cu
		# `stretch/mode = canvas_items` rect-ul vizibil e in coordonatele de
		# baza (720 de inaltime pe orice ecran), deci 864/720 iesea peste 1 si
		# scala ramanea mereu nativa — pe iPhone 12 Pro (1170 px) nici
		# Economic, nici Normal nu coborau rezolutia.
		var h := float(DisplayServer.window_get_size().y)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = clampf(target_h / maxf(h, 1.0), 0.5, 1.0)
		# MSAA 4x doar la MAXIM (27 oct 2026). Pe iPhone 12 Pro limita e costul
		# pe pixel (testele v2/v3 pe Jodhpur: Economic cu 2x tine 58 fps la
		# acelasi continut la care Normal cu 4x tinea 44), iar dezvoltatorul
		# cere 60 fps constant. 2x pe 864p e compromisul; comutatorul de test
		# „MSAA" din SETARI il poate intoarce la 4x pentru comparatie.
		vp.msaa_3d = Viewport.MSAA_4X if gfx_tier == 2 else Viewport.MSAA_2X
	else:
		# Pe desktop valorile se scriu explicit (nu doar la Maxim), ca un
		# comutator de test intors pe „Nivel" sa revina la ele.
		vp.msaa_3d = Viewport.MSAA_4X if gfx_tier == 2 else Viewport.MSAA_2X
		vp.scaling_3d_scale = 1.0
	apply_debug_gfx()


## COMUTATOARELE DE TEST PE DEVICE (oct 2026). Primele teste pe iPhone 12 Pro
## au aratat ca limita e costul per PIXEL: pe Jodhpur, Economic tine 58 fps
## in medie, iar Normal 44 fps la acelasi continut. Economic schimba insa patru
## lucruri deodata (rezolutie, MSAA, umbre, glow). Comutatoarele astea le despart:
## se schimba din SETARI, in pauza, si se aplica pe loc. HUD-ul (care ruleaza si
## in pauza) arata fps-ul si optiunile efectiv active.
##
## Doar pe sesiune, NU se salveaza: un test uitat pe „Off" nu trebuie sa ramana
## in jocul normal. Indexul 0 = „Nivel", adica ce da nivelul grafic ales.
## Testele pornesc de pe Normal si STING lucruri; aprinderea unei umbre sau a
## unui glow pe care nivelul nu l-a construit foloseste reglajele implicite
## ale Godot, nu pe cele ale temei.
const DBG_MSAA_NAMES: Array[String] = ["Tier", "Off", "2x", "4x"]
const DBG_SCALE_NAMES: Array[String] = ["Tier", "540p", "648p", "720p", "864p", "Native"]
const DBG_SCALE_H: Array[float] = [0.0, 540.0, 648.0, 720.0, 864.0, 100000.0]
const DBG_SHADOW_NAMES: Array[String] = ["Tier", "Off", "1 split", "2 splits"]
const DBG_GLOW_NAMES: Array[String] = ["Tier", "Off", "On"]
## Comutatoarele de umbra pe PIXEL (26 oct 2026): filtrul, distanta si harta.
## Astea despart costul pe care „Off / 1 felie / 2 felii" nu-l despartea:
## cat platesc pixelii care primesc umbra, nu cati casteri intra in pasa.
const DBG_SHADOW_FILTER_NAMES: Array[String] = ["Tier", "Hard", "Soft"]
const DBG_SHADOW_DIST_NAMES: Array[String] = ["Tier", "40 m", "55 m", "70 m", "90 m"]
const DBG_SHADOW_DIST_M: Array[float] = [0.0, 40.0, 55.0, 70.0, 90.0]
const DBG_SHADOW_SIZE_NAMES: Array[String] = ["Tier", "1024", "2048", "4096"]
const DBG_SHADOW_SIZE_PX: Array[int] = [0, 1024, 2048, 4096]
const DBG_LOD_NAMES: Array[String] = ["Tier", "1 px", "4 px", "8 px"]
const DBG_LOD_PX: Array[float] = [0.0, 1.0, 4.0, 8.0]
## Comutatoarele de CONTINUT (nov 2026): pe Kyoto, rezolutia 720p -> 540p si
## MSAA off au mutat cadrul cu ~1 ms din ~23, deci costul nu e in pixeli ci in
## cate lucruri se deseneaza. Astea ascund cate o familie de decor (casele din
## CityFill, padurea din MeshForest, DecorManual cu bufferele lui coapte) si
## scurteaza vederea camerei (FAR_PLANE e 380 m, ceata se inchide la 370), ca
## telefonul sa spuna singur care familie costa cadrul.
const DBG_HIDE_NAMES: Array[String] = ["Shown", "Hidden"]
const DBG_FAR_NAMES: Array[String] = ["Tier", "120 m", "180 m", "250 m"]
const DBG_FAR_M: Array[float] = [0.0, 120.0, 180.0, 250.0]
var dbg_hide_houses: int = 0
var dbg_hide_forest: int = 0
## CONSTRUCTIA (nu doar vizibilitatea) caselor si a padurii — diagnosticul de
## crash Kyoto pe iPhone, nov 2026. "No shadow mesh" scoate exact ce au adus
## #652 (CityFill.shadow_proxy) si #654 (MeshForest.shadow_lod +
## mid_from_far_species); "Skip" nu construieste deloc. Se citeste la
## construirea pistei, deci se alege INAINTE de a intra in cursa.
const DBG_BUILD_NAMES: Array[String] = ["Full", "No shadow mesh", "Skip"]
var dbg_build_houses: int = 0
var dbg_build_forest: int = 0
var dbg_hide_decor: int = 0
var dbg_far: int = 0
var dbg_msaa: int = 0
var dbg_scale: int = 0
var dbg_shadows: int = 0
var dbg_glow: int = 0
var dbg_shadow_filter: int = 0
var dbg_shadow_dist: int = 0
var dbg_shadow_size: int = 0
var dbg_lod: int = 0

## Aplica comutatoarele de test peste nivelul grafic. Se cheama la sfarsitul
## lui `apply_gfx_tier`, la pornirea cursei (pista abia si-a construit soarele)
## si la fiecare schimbare din SETARI.
func apply_debug_gfx() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	if dbg_msaa > 0:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X,
			Viewport.MSAA_4X][dbg_msaa - 1]
	if dbg_scale > 0:
		var h := float(DisplayServer.window_get_size().y)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = clampf(DBG_SCALE_H[dbg_scale] / maxf(h, 1.0), 0.25, 1.0)
	if dbg_lod > 0:
		vp.mesh_lod_threshold = DBG_LOD_PX[dbg_lod]
	# Filtrul si harta de umbra sunt globale (RenderingServer); valoarea de
	# nivel a fost scrisa de `apply_gfx_tier` chiar inainte, deci aici doar
	# suprascriem cand comutatorul nu e pe „Nivel".
	if dbg_shadow_filter > 0:
		_set_shadow_filter(dbg_shadow_filter == 1)
	if dbg_shadow_size > 0:
		_set_shadow_atlas(DBG_SHADOW_SIZE_PX[dbg_shadow_size])
	# Soarele si mediul pistei: valorile date de nivel se tin in metadata la
	# prima atingere, ca „Nivel" sa le poata pune inapoi exact.
	for n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var sun := n as DirectionalLight3D
		if not sun.has_meta(&"dbg_orig"):
			sun.set_meta(&"dbg_orig", [sun.shadow_enabled, sun.directional_shadow_mode,
				sun.directional_shadow_max_distance])
		var orig: Array = sun.get_meta(&"dbg_orig")
		match dbg_shadows:
			0:
				sun.shadow_enabled = orig[0]
				sun.directional_shadow_mode = orig[1]
			1:
				sun.shadow_enabled = false
			2:
				sun.shadow_enabled = true
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			3:
				sun.shadow_enabled = true
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = DBG_SHADOW_DIST_M[dbg_shadow_dist] \
			if dbg_shadow_dist > 0 else float(orig[2])
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we.environment == null:
			continue
		if not we.has_meta(&"dbg_orig"):
			we.set_meta(&"dbg_orig", we.environment.glow_enabled)
		if dbg_glow == 0:
			we.environment.glow_enabled = bool(we.get_meta(&"dbg_orig"))
		else:
			we.environment.glow_enabled = dbg_glow == 2
	var root := get_tree().root
	for n in root.find_children("*", "CityFill", true, false):
		(n as Node3D).visible = dbg_hide_houses == 0
	for n in root.find_children("*", "MeshForest", true, false):
		(n as Node3D).visible = dbg_hide_forest == 0
	# Bufferele coapte (TrackDecorBatch.bake_manual) stau SUB DecorManual, deci
	# ascunderea nodului le ia si pe ele.
	for n in root.find_children("DecorManual", "Node3D", true, false):
		(n as Node3D).visible = dbg_hide_decor == 0
	var cam := vp.get_camera_3d()
	if cam != null:
		cam.far = DBG_FAR_M[dbg_far] if dbg_far > 0 else ChaseCamera.FAR_PLANE


## Filtrul hartii de umbra directionale, global. Hard = un esantion per pixel
## (hardware compare); Soft = cel din project.godot (`soft_shadow_filter_quality`,
## cu sufixul .mobile pe telefon). In Forward Mobile numarul de esantioane e o
## constanta de specializare, deci prima schimbare recompileaza pipeline-urile:
## un sughit la comutare, nimic pe cadru dupa.
func _set_shadow_filter(hard: bool) -> void:
	shadow_filter_hard = hard
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_HARD if hard else _project_shadow_filter())


## Harta de umbra directionala (atlasul), global; se realoca doar cand se
## schimba marimea.
func _set_shadow_atlas(px: int) -> void:
	if px == _shadow_atlas_px:
		return
	_shadow_atlas_px = px
	var bits16 := bool(ProjectSettings.get_setting_with_override(
		&"rendering/lights_and_shadows/directional_shadow/16_bits"))
	RenderingServer.directional_shadow_atlas_set_size(px, bits16)


## Marimea efectiva a hartii de umbra (px), pentru linia de optiuni din HUD.
func shadow_atlas_px() -> int:
	return _shadow_atlas_px


func _project_shadow_filter() -> RenderingServer.ShadowQuality:
	return int(ProjectSettings.get_setting_with_override(
		&"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality")) \
		as RenderingServer.ShadowQuality


func _project_shadow_size() -> int:
	return int(ProjectSettings.get_setting_with_override(
		&"rendering/lights_and_shadows/directional_shadow/size"))


## Returneaza true daca timpul e record nou pe pista respectiva.
func try_record(track_index: int, lap_ms: int) -> bool:
	var key := track_key(track_index)
	var best := int(records.get(key, 0))
	if best > 0 and lap_ms >= best:
		return false
	records[key] = lap_ms
	save_records()
	return true

func best_lap(track_index: int) -> int:
	return int(records.get(track_key(track_index), 0)) # 0 = niciun record inca

## Cheia de save a pistei: `TrackInfo.id`, niciodata `TRACK_NAMES` (vezi `records`).
static func track_key(track_index: int) -> String:
	return String(TrackInfo.for_track(track_index).id)

## Cheia recordului de cursa: aceeasi pista pe alt numar de ture e alta proba.
## Recordurile per masina (#685) NU schimba cheile astea: vin in sectiuni noi
## (de ex. `[lap_records_by_car] <pista>/<masina>`), langa cele de azi, care
## raman „cel mai bun pe orice masina" — o schema v2 aditiva, fara migrare.
static func race_record_key(track_index: int, laps: int) -> String:
	return "%s@%d" % [track_key(track_index), laps]

## Ca `try_record`, pentru timpul TOTAL al cursei, pe numarul curent de ture.
func try_race_record(track_index: int, race_ms: int) -> bool:
	var key := race_record_key(track_index, total_laps)
	var best := int(race_records.get(key, 0))
	if best > 0 and race_ms >= best:
		return false
	race_records[key] = race_ms
	save_records()
	return true

## 0 = niciun record de cursa inca (pe numarul curent de ture).
func best_race(track_index: int) -> int:
	return int(race_records.get(race_record_key(track_index, total_laps), 0))

## Migreaza intai un fisier vechi (SaveSchema.open: copie .bak-v0, nume -> id),
## apoi incarca TOATE cheile — si pe cele ale pistelor scoase din joc, dormante.
func load_records() -> void:
	records.clear()
	race_records.clear()
	var cfg := ConfigFile.new()
	var status := SaveSchema.open(records_path, &"records", cfg)
	_records_read_only = status == SaveSchema.Status.READ_ONLY
	for section in ["records", "race_records"]:
		if not cfg.has_section(section):
			continue
		var into: Dictionary = records if section == "records" else race_records
		for key in cfg.get_section_keys(section):
			var ms := int(cfg.get_value(section, key, 0))
			if ms > 0:
				into[key] = ms

## Rescrie doar sectiunile de recorduri: restul fisierului (recordurile v0 fara
## pista, `legacy_*`) ramane cum e.
func save_records() -> void:
	if _records_read_only:
		return
	var cfg := ConfigFile.new()
	if cfg.load(records_path) != OK: # lipsa sau stricat: pornim de la gol
		cfg.clear()
	for section in ["records", "race_records"]:
		if cfg.has_section(section):
			cfg.erase_section(section)
	cfg.set_value(SaveSchema.META_SECTION, SaveSchema.VERSION_KEY, SaveSchema.RECORDS_VERSION)
	for key in records:
		cfg.set_value("records", key, records[key])
	for key in race_records:
		cfg.set_value("race_records", key, race_records[key])
	cfg.save(records_path)

# ------------------------------------------------------------------ flux

func start_quick_race(track_index: int) -> void:
	champ_active = false
	Career.leave()
	selected_track = track_index
	race_ai_level = ai_level
	human_seats = quick_race_seats(quick_race_players)
	start_race()


## Locurile oamenilor dintr-o cursa rapida cu `players` oameni; gol pentru unul
## (masina si soferul din garaj, orice tasta, orice maneta, touch-ul — ca
## intotdeauna). Cu doi: tastatura impartita (P1 WASD, P2 sagetile; vezi
## `PlayerController.KEYS_P1` / `KEYS_P2`) si, daca sunt conectate, cate o maneta
## fiecaruia, in ordinea conectarii. P1 ia masina si soferul din garaj; P2
## urmatoarea masina deschisa si urmatorul sofer, pana isi alege singur
## (garajul per om e urmatorul pas).
func quick_race_seats(players: int) -> Array[HumanSeat]:
	var seats: Array[HumanSeat] = []
	if players < 2:
		return seats
	var pads := Input.get_connected_joypads()
	var p1 := HumanSeat.on_keys(selected_car, selected_driver, PlayerController.KEYS_P1)
	p1.pad = pads[0] if pads.size() > 0 else PlayerController.NO_PAD
	var p2 := HumanSeat.on_keys(next_open_car(selected_car),
		(selected_driver + 1) % DRIVER_DATA.size(), PlayerController.KEYS_P2)
	p2.pad = pads[1] if pads.size() > 1 else PlayerController.NO_PAD
	seats.append(p1)
	seats.append(p2)
	return seats


## Prima masina deschisa dupa `after` in garaj (`Career.is_car_unlocked`); tot
## `after` daca e singura deschisa.
func next_open_car(after: int) -> int:
	for step in range(1, CAR_DATA.size()):
		var index := (after + step) % CAR_DATA.size()
		if Career.is_car_unlocked((CAR_DATA[index] as CarData).id):
			return index
	return after

## Porneste o cupa de la prima cursa, cu adversari trasi din nou. Fara
## argument reia cupa curenta (PLAY AGAIN dupa clasamentul final).
func start_championship(cup: WorldCup = champ_cup) -> void:
	Career.leave()
	champ_active = true
	champ_cup = cup
	champ_round = 0
	champ_points.clear()
	champ_points.resize(ai_count + 1) # un slot per masina, jucatorul inclus
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	champ_ai_cars = draw_ai_lineup(selected_car, ai_count, rng)
	champ_ai_drivers = fill_ai_drivers([], selected_driver, ai_count, rng)
	race_ai_level = ai_level
	selected_track = cup.track_index(0)
	start_race()


## Reia cupa salvata pe nivelul `level` (CONTINUE din WorldCupPanel, cu nivelul
## din selector): cursa, punctele, adversarii si MASINA cu care a fost inceputa
## (adversarii au fost trasi fara ea, iar punctele sunt ale ei). Cursa ruleaza
## pe nivelul save-ului — `race_ai_level` vine din el, deci punctele lui nu pot
## ajunge in save-ul altui nivel. False daca nu e nimic valid de reluat pe
## nivelul acela — apelantul porneste atunci o cupa noua.
func continue_championship(cup: WorldCup, level: int) -> bool:
	var entry := WorldCupSave.load_entry(cup, level)
	if entry == null:
		return false
	Career.leave()
	champ_active = true
	champ_cup = cup
	champ_round = entry.next_race
	champ_points = entry.points
	champ_ai_cars = entry.ai_cars
	champ_ai_drivers = entry.ai_drivers
	race_ai_level = entry.ai_level
	if selected_car != entry.player_car:
		selected_car = entry.player_car
		save_settings() # ca garajul de pe disc sa nu contrazica memoria
	selected_track = cup.track_index(champ_round)
	start_race()
	return true


## Rezultatele cursei de cupa tocmai s-au numarat (`Race._finish_race`):
## cupa se scrie cu cursa URMATOARE, ca o aplicatie omorata pe ecranul de
## rezultate sa nu piarda si sa nu rejoace cursa. Dupa ultima cursa cupa e
## terminata si se sterge din fisier. Nivelul e `race_ai_level` — cel pe care
## a rulat cursa — NICIODATA `ai_level` (ce arata selectorul acum).
func champ_save_progress() -> void:
	if not champ_active or champ_cup == null:
		return
	if champ_is_last_round():
		WorldCupSave.erase(champ_cup.id, race_ai_level)
	else:
		WorldCupSave.store(champ_cup, race_ai_level, champ_round + 1, champ_points,
			champ_ai_cars, selected_car, champ_ai_drivers)


## Masinile adversarilor pentru o cupa noua: `count` indici din CAR_DATA, in
## ordine aleatorie, fara repetare si fara masina jucatorului — pe grila nu
## apar niciodata doua taxiuri sau doua autobuze. Daca garajul ar avea mai
## putine masini decat adversari, lista se reia de la capat (abia atunci apar
## dubluri); cu 10 masini si 5 adversari nu se intampla.
static func draw_ai_lineup(player_car: int, count: int,
		rng: RandomNumberGenerator) -> Array[int]:
	var pool := _shuffled_pool(CAR_DATA.size(), [player_car], rng)
	var lineup: Array[int] = []
	for k in count:
		lineup.append(pool[k % pool.size()])
	return lineup


## Soferii adversarilor: `count` indici din DRIVER_DATA, unul per slot AI.
## Un slot din `keep` ramane cum e daca e un sofer valid, nu e al jucatorului
## si nu l-a luat deja alt slot; restul se trag la sorti din soferii ramasi.
## Cu `keep` gol = o tragere noua (QUICK RACE, cariera, cupa noua). Cu soferii
## cupei = aceiasi soferi, iar doar slotul pe care jucatorul si-a ales intre
## timp acelasi sofer primeste altul. Fara dubluri cat timp ajung soferii
## (12 skinuri, 5 adversari); abia peste se reiau.
static func fill_ai_drivers(keep: Array[int], player_driver: int, count: int,
		rng: RandomNumberGenerator) -> Array[int]:
	var out: Array[int] = []
	var taken: Array[int] = [player_driver]
	for k in count:
		var d: int = keep[k] if k < keep.size() else -1
		if d < 0 or d >= DRIVER_DATA.size() or taken.has(d):
			d = -1
		else:
			taken.append(d)
		out.append(d)
	var pool := _shuffled_pool(DRIVER_DATA.size(), taken, rng)
	if pool.is_empty(): # mai multi adversari decat soferi: se reiau toti
		pool = _shuffled_pool(DRIVER_DATA.size(), [player_driver], rng)
	if pool.is_empty():
		pool = [0]
	var next := 0
	for k in count:
		if out[k] < 0:
			out[k] = pool[next % pool.size()]
			next += 1
	return out


## Soferii pentru cursa de cupa care porneste: cei ai cupei, completati sau
## reparati (save vechi fara soferi, ori jucatorul a ales intre timp soferul
## unui adversar). Ce iese se tine minte, ca save-ul de dupa cursa sa-l scrie.
func champ_drivers_for_race(rng: RandomNumberGenerator) -> Array[int]:
	champ_ai_drivers = fill_ai_drivers(champ_ai_drivers, selected_driver,
		ai_count, rng)
	return champ_ai_drivers


## Indicii 0..`size`-1 fara `exclude`, amestecati. Fisher-Yates cu rng-ul
## primit (nu `shuffle()`, care foloseste seed-ul global): sonda trage cu seed
## fix si poate repeta o extragere.
static func _shuffled_pool(size: int, exclude: Array, rng: RandomNumberGenerator) -> Array[int]:
	var pool: Array[int] = []
	for i in size:
		if not exclude.has(i):
			pool.append(i)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	return pool


func champ_rounds() -> int:
	return champ_cup.tracks.size() if champ_cup != null else 0

## order_slots[rank] = slotul de pe locul rank (0 = jucator).
func record_results(order_slots: Array) -> void:
	# Grila poate fi mai mare decat baremul de puncte: sub ultima pozitie
	# punctata nu se mai da nimic, in loc sa iasa din tablou.
	for rank in order_slots.size():
		if rank >= CHAMP_POINTS.size():
			break
		champ_points[int(order_slots[rank])] += CHAMP_POINTS[rank]

func champ_is_last_round() -> bool:
	return champ_round >= champ_rounds() - 1

func champ_next_race() -> void:
	champ_round += 1
	selected_track = champ_cup.track_index(champ_round)
	start_race()

func start_race() -> void:
	reset_touch()
	if race_starter.is_valid():
		race_starter.call()
		return
	_loading_screen = true
	get_tree().change_scene_to_file(RACE_SCENE)

## Cine porneste efectiv cursa in locul schimbarii de scena. Gol = jocul;
## sonda il inlocuieste ca sa apese START / CONTINUE din panou fara sa-si
## piarda propria scena (acelasi tipar ca `Career.race_starter`).
var race_starter: Callable = Callable()

## Cursa pornita din joc trece prin ecranul de incarcare. Race citeste flagul
## o singura data, in _ready, si il sterge; sondele care instantiaza Race
## direct nu trec pe aici, deci raman pe drumul sincron.
var _loading_screen: bool = false

func take_loading_screen() -> bool:
	var v := _loading_screen
	_loading_screen = false
	return v

func go_to_menu() -> void:
	# Din cupa (in mijlocul ei sau dupa clasament) revii pe ecranul cupelor.
	if champ_active:
		menu_open_panel = &"world_cup"
	champ_active = false
	tutorial_run = false
	Career.leave() # iesirea prin MENU inchide si cursa de cariera
	reset_touch()
	get_tree().change_scene_to_file(MENU_SCENE)

func reset_touch() -> void:
	touch_steer = 0.0
	touch_drift = false
	touch_turbo = false
	touch_gas = false
	touch_brake = false
	touch_active = false

# ---------------------------------------------------------------- setari

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var status := SaveSchema.open(settings_path, &"settings", cfg)
	_settings_read_only = status == SaveSchema.Status.READ_ONLY
	if cfg.get_sections().is_empty():
		return # lipsa, stricat sau de la un build mai nou: raman implicitele
	steer_sensitivity = float(cfg.get_value("input", "steer_sensitivity", 1.0))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", 1.0))
	engine_volume = float(cfg.get_value("audio", "engine_volume", 1.0))
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.8)), 0.0, 1.0)
	# Masina si soferul pe id (#690): o reordonare a garajului nu le muta. Un id
	# necunoscut cade pe 0 si ramane dormant (vezi SaveSchema.selection_id).
	var car_id := StringName(cfg.get_value("game", "car", ""))
	selected_car = SaveSchema.index_of(CAR_DATA, car_id)
	_dormant_car = car_id if selected_car < 0 else &""
	selected_car = maxi(0, selected_car)
	var driver_id := StringName(cfg.get_value("game", "driver", ""))
	selected_driver = SaveSchema.index_of(DRIVER_DATA, driver_id)
	_dormant_driver = driver_id if selected_driver < 0 \
		and not SaveSchema.RETIRED_DRIVER_IDS.has(driver_id) else &""
	selected_driver = maxi(0, selected_driver)
	# Limitele sunt cele ale sliderelor din SettingsPanel: un fisier de setari
	# stricat de mana n-are voie sa scoata camera in alta galaxie.
	cam_distance_scale = clampf(
		float(cfg.get_value("camera", "distance_scale", 1.0)), 0.5, 2.0)
	cam_height_scale = clampf(
		float(cfg.get_value("camera", "height_scale", 1.0)), 0.4, 2.0)
	cam_fov_scale = clampf(
		float(cfg.get_value("camera", "fov_scale", 1.0)), 0.7, 1.3)
	cam_follow_scale = clampf(
		float(cfg.get_value("camera", "follow_scale", 1.0)), 0.4, 2.5)
	show_perf = bool(cfg.get_value("debug", "show_perf", false))
	dev_unlock_all_cars = bool(cfg.get_value("debug", "unlock_all_cars", false))
	show_location = bool(cfg.get_value("debug", "show_location", false))
	real_headlight = bool(cfg.get_value("debug", "real_headlight", true))
	gfx_tier = clampi(int(cfg.get_value("video", "gfx_tier", 1)), 0, 2)
	haptics_enabled = bool(cfg.get_value("input", "haptics", true))
	reduce_flashes = bool(cfg.get_value("video", "reduce_flashes", false))
	ai_level = clampi(int(cfg.get_value("game", "ai_level", AiSkill.DEFAULT_LEVEL)),
		0, AiSkill.LEVEL_PATHS.size() - 1)
	tutorial_done = bool(cfg.get_value("game", "tutorial_done", false))
	language = String(cfg.get_value("game", "language", ""))

func save_settings() -> void:
	if _settings_read_only:
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SaveSchema.META_SECTION, SaveSchema.VERSION_KEY, SaveSchema.SETTINGS_VERSION)
	cfg.set_value("input", "steer_sensitivity", steer_sensitivity)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "engine_volume", engine_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	if selected_car != 0:
		_dormant_car = &""
	if selected_driver != 0:
		_dormant_driver = &""
	cfg.set_value("game", "car", String(SaveSchema.selection_id(CAR_DATA, selected_car, _dormant_car)))
	cfg.set_value("game", "driver",
		String(SaveSchema.selection_id(DRIVER_DATA, selected_driver, _dormant_driver)))
	cfg.set_value("camera", "distance_scale", cam_distance_scale)
	cfg.set_value("camera", "height_scale", cam_height_scale)
	cfg.set_value("camera", "fov_scale", cam_fov_scale)
	cfg.set_value("camera", "follow_scale", cam_follow_scale)
	cfg.set_value("debug", "show_perf", show_perf)
	cfg.set_value("debug", "unlock_all_cars", dev_unlock_all_cars)
	cfg.set_value("debug", "show_location", show_location)
	cfg.set_value("debug", "real_headlight", real_headlight)
	cfg.set_value("video", "gfx_tier", gfx_tier)
	cfg.set_value("input", "haptics", haptics_enabled)
	cfg.set_value("video", "reduce_flashes", reduce_flashes)
	cfg.set_value("game", "ai_level", ai_level)
	cfg.set_value("game", "tutorial_done", tutorial_done)
	cfg.set_value("game", "language", language)
	cfg.save(settings_path)


## Readuce camera la valorile din cod (ChaseCamera), fara sa atinga restul
## setarilor. Exista ca sa se poata iesi dintr-un reglaj gresit fara stergerea
## fisierului de setari.
func reset_camera_settings() -> void:
	cam_distance_scale = 1.0
	cam_height_scale = 1.0
	cam_fov_scale = 1.0
	cam_follow_scale = 1.0
	save_settings()
