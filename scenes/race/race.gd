class_name Race
extends Node3D
## Orchestreaza o cursa: mediu, pista (aleasa din GameState), masini
## (jucatorul cu masina din garaj + lineup AI stabil), countdown cu rocket
## start, progres/pozitii, rezultate si avansarea campionatului.

const CAR_SCENE: PackedScene = preload("res://scenes/cars/Car.tscn")
const ImpactFeelScript := preload("res://scenes/race/impact_feel.gd")
const PositionWatchScript := preload("res://scenes/race/position_watch.gd")
const HapticsFeedScript := preload("res://scenes/race/haptics_feed.gd")
const ImpactSoundScript := preload("res://scenes/race/impact_sound.gd")
const RocketStartAudioScript := preload("res://scenes/race/rocket_start_audio.gd")
const SpeedLinesScript := preload("res://scenes/ui/speed_lines.gd")
## Pilotii sunt stabili intre curse (punctele de campionat raman pe slot).
## Numele de aici sunt INTERNE (jurnalele AI-ului, samanta `_exc_rng` din
## AIController le folosesc); pe ecran ajung prin `pilot_label`, tradus.
const PILOTS: Array[String] = ["Tu", "Robo", "Vex", "Luna", "Kai", "Nyx"]
## Locurile 1-6 ca texte INTREGI de tradus (nu sufix lipit): in franceza „1re",
## in japoneza „1位". Grila are cel mult 6 masini.
const ORDINALS: Array[String] = ["1st", "2nd", "3rd", "4th", "5th", "6th"]
## Lineup-ul AI: masina (index in GameState.CAR_DATA) + culoarea per slot.
##
## Garajul are 4 masini non-player, iar adversarii sunt 5: ultimul repeta un
## model. E o repetare ACCEPTATA, nu o scapare — se rezolva cand apar modele
## noi, adaugand un index aici. Culoarea ramane insa unica per slot, ca cele
## doua autobuze sa nu fie confundabile pe pista si pe minimap.
const AI_CARS: Array[int] = [3, 1, 4, 2, 3] # Autobuz, Politia, Pompieri, Taxi, Autobuz
const AI_COLORS: Array[Color] = [
	Color(0.3, 0.8, 0.4), Color(0.8, 0.4, 0.9), Color(0.55, 0.75, 0.95),
	Color(0.95, 0.8, 0.25), Color(0.9, 0.35, 0.3)]

## LOADING e la coada, nu in fata: valorile vechi raman aceleasi numere.
enum State { COUNTDOWN, RUNNING, FINISHED, LOADING }

var state: State = State.COUNTDOWN
var track: Track
var player: Car
## Toti oamenii din cursa, in ordinea grilei. `player` e `humans[0]`: omul pe
## care il urmareste camera si caruia ii vorbeste HUD-ul cat ecranul e unul
## singur. Logica de cursa (start-racheta, ceas de offroad, RESET, sosire) merge
## pe fiecare om; cariera, recordurile si bonusul raman ale lui `player`.
var humans: Array[Car] = []
## Ecranul impartit; null cu un singur om. Vezi `_setup_split`.
var split: SplitScreen
## Vederile oamenilor de dupa primul (Car -> RaceView). Gol cu un singur om.
var _views: Dictionary = {}
var _view_vignette: Vignette
var _view_speed_lines: CanvasLayer
var cars: Array[Car] = []
## Tuk-tuk-urile (Jodhpur, Track17, brief §3): corpuri `Car` reale, cu
## `TrafficController`, dar EXCLUSE din clasament/tururi/`race_finished`/HUD —
## vezi `_spawn_traffic`. Gol pe orice pista cu `Track.traffic_count == 0`
## (implicit), deci comportamentul ramane neschimbat peste tot in afara de
## Jodhpur.
var traffic: Array[Car] = []
## Lista pe care o vede FIECARE `AIController` prin `configure(..., cars)` —
## deci citita de `_avoid_line` (campul `traffic` de acolo, nume din pacate
## identic cu `Race.traffic`, dar alt obiect). Contine masinile de cursa SI
## tuk-tuk-urile, in ACEEASI referinta partajata (tiparul vechi: fiecare pilot
## primeste aceeasi lista si o vede crescand pe masura ce se adauga restul
## masinilor) — separata de `Race.cars` (doar cursa: pozitii/tururi/HUD) si de
## `Race.traffic` (doar tuk-tuk-uri: exclus din cursa), ca niciuna din cele
## doua liste "oficiale" sa nu se amestece cu cealalta.
var _ai_visible: Array[Car] = []
var camera: ChaseCamera
var impact_feel: ImpactFeelScript
## Anunta pozitiile TINUTE (depasiri) catre popup-ul din HUD; vezi PositionWatch.
var position_watch: PositionWatchScript
## Vibratia jucatorului (impacturi, aterizari, turbo); vezi HapticsFeed.
var haptics: HapticsFeedScript
## Sunetul de contact (impact in straturi, hartaieli, aterizare); vezi ImpactSound.
var impact_sound: ImpactSoundScript
## Clichetul si arcul rocket start-ului (doar jucatorul); vezi RocketStartAudio.
var rocket_audio: RocketStartAudioScript
var hud: RaceHUD
## Turul ghidat (#678): indiciile de la prima pornire. Null in afara lui.
var tutorial: TutorialDirector
## „Parbrizul ud" (Fiordland, brief pasul 4): picaturi pe ecran cand jucatorul
## e in perdeaua Stirling sau in ploaie. Null pe piste fara niciun
## `WaterfallHazard`/`RainCycle` — vezi `_setup_windshield_wipers`.
var wipers: WindshieldWipers

var _progress: Array[Dictionary] = []
var _countdown_left: float = 3.6
var _last_beep: int = -1
var _skid_parent: Node3D
var _drift_hold: Dictionary = {}
var _lap_start_ms: int = -1
## Ceasul cursei (s), din tick-urile de fizica ale cursei: nu curge in pauza
## (Race sta pe pauza odata cu arborele) si nici in countdown. Pana la #498
## tururile se cronometrau cu Time.get_ticks_msec(), deci o pauza in mijlocul
## turului intra in timpul turului — si in record.
var _race_clock: float = 0.0
## Timpul total al jucatorului la sosire (ms); -1 pana trece linia.
var _player_race_ms: int = -1

## Tur terminat de jucator (numarul de tururi facute si timpul turului).
## Nimic din joc nu o asculta inca (sondele, da).
signal lap_completed(laps: int, lap_ms: int)
## Cursa jucatorului s-a terminat (pozitia finala si timpul total).
signal race_finished(position: int, race_ms: int)
var _race_record_new: bool = false
var _best_lap_ms: int = -1
var _positions_frozen: bool = false
var _final_order: Array = [] # sloturi in ordinea sosirii
## Urma jucatorului (progres -> ceas), din care iese ecartul celor din spate.
var _gaps := RaceGaps.new()
## Ecartul fiecarui SLOT fata de jucator in clipa sosirii lui (ms; negativ = a
## trecut linia inainte) si daca e estimat (masina inca alerga) — vezi RaceGaps.
## Inghetate odata cu `_final_order`: ecranul de rezultate arata clipa sosirii.
var _final_gap_ms: Array[int] = []
var _final_gap_estimated: Array[bool] = []
## Podiumul de dupa cursa (null pana apar rezultatele) si modelele masinilor,
## scoase din corpurile lor (`Car.retire_to_display`). Din clipa in care exista,
## cursa nu mai ticaie: pe pista nu mai e nimeni.
var podium: RacePodium
var _display: Dictionary = {} # Car -> Node3D
## Cat tine intunericul dintre cursa si podium (s), pe fiecare parte.
const PODIUM_CUT_S: float = 0.22
var _champion_shown: bool = false
## Cat sta fiecare masina impotmolita in afara soselei (secunde).
var _stalled: Dictionary = {}
## Runda 3 (Fiordland): cat sta o masina SCUTITA de plasa de siguranta fiindca
## e intr-o coada legitima la semafor (vezi `_queue_exempt`). Separat de
## `_stalled`, care tot creste in fundal cat scutirea e activa — daca
## scutirea expira (QUEUE_EXEMPT_MAX_S) inainte ca masina sa mai progreseze,
## plasa de siguranta trebuie sa apuce imediat, nu sa mai astepte alte 5s.
var _queue_exempt_time: Dictionary = {}
## Cat sta fiecare masina rasturnata si aproape oprita (secunde), vezi
## `_watch_recovery`. Sub FLIPPED_COS (cos fata de verticala) caroseria e pe o
## parte sau pe acoperis; un viraj inclinat pe doua roti ramane mult peste.
var _flipped: Dictionary = {}
const FLIPPED_COS: float = 0.3
const FLIPPED_SPEED: float = 4.0
const FLIPPED_S: float = 1.5
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	# Incarcarea si numaratoarea sunt in liniste: bipurile de start se aud curat, iar
	# piesa pistei porneste la GO. (Un RESTART din pauza vine cu muzica inca coborata.)
	AudioManager.duck_music(false)
	AudioManager.stop_music()
	# Din joc (meniu, restart, campionat) cursa se incarca in spatele ecranului
	# de incarcare. Sondele si F6 din editor instantiaza Race direct si raman
	# pe drumul sincron de mai jos: citesc `player`/`track` imediat dupa
	# add_child, deci au nevoie ca _ready sa fi terminat tot.
	if GameState.take_loading_screen():
		_load_behind_screen()
		return
	# Mediul (cer, soare, teren) e construit de pista — fiecare are tema ei.
	var track_scene := load(GameState.current_track_scene()) as PackedScene
	_mount_track(track_scene.instantiate() as Track)
	_setup_race()


## Cursa pornita din joc: ecranul apare intai, scena pistei se citeste pe alt
## fir, apoi pista se construieste (sincron, cu bara mutata intre faze) si
## abia la urma pornesc numaratoarea si fizica de cursa. Vezi LoadingScreen.
func _load_behind_screen() -> void:
	state = State.LOADING
	GameState.load_trace_begin("%s | houses %s, forest %s" % [
		GameState.TRACK_SCENES[GameState.selected_track].get_file(),
		GameState.DBG_BUILD_NAMES[GameState.dbg_build_houses],
		GameState.DBG_BUILD_NAMES[GameState.dbg_build_forest]])
	var screen := LoadingScreen.new()
	screen.track_index = GameState.selected_track
	add_child(screen)
	var scene := await screen.load_scene(
		GameState.TRACK_SCENES[GameState.selected_track])
	var t := scene.instantiate() as Track if scene != null else null
	if t == null:
		push_error("Race: pista %s nu s-a putut incarca"
			% GameState.TRACK_SCENES[GameState.selected_track])
		GameState.go_to_menu()
		return
	screen.watch_build(t)
	GameState.load_trace("track _ready (build)...")
	_mount_track(t)
	GameState.load_trace("cars, HUD...")
	_setup_race()
	screen.end_phase(&"masini")
	# Numaratoarea porneste cand ecranul incepe sa se ridice, nu inainte:
	# cadrele de incalzire nu au voie sa manance din READY?/3/2/1.
	await screen.finish()
	GameState.load_trace("countdown")
	state = State.COUNTDOWN


## Pista intra in scena: `Track._ready` o construieste intreaga, sincron.
func _mount_track(t: Track) -> void:
	track = t
	# `--traffic=N` (ProbeRace, brief §4(c)): suprascrie ÎNAINTE de
	# `_spawn_traffic()`. Vezi GameState.traffic_override.
	if GameState.traffic_override >= 0:
		track.traffic_count = GameState.traffic_override
	add_child(track)


## Tot ce sta pe pista: masini, camera, HUD, legaturile de feedback.
func _setup_race() -> void:
	# Comutatoarele de test (GameState.dbg_*) ating soarele si mediul pistei,
	# care exista abia de acum.
	GameState.apply_debug_gfx()
	_skid_parent = SkidMarkLayer.new()
	add_child(_skid_parent)
	_spawn_cars()
	_spawn_traffic()
	# Contratimp de cariera: rezervor sigilat (bara nu se incarca; se umple o
	# singura data, la GO).
	if Career.is_time_trial():
		player.turbo_recharge = false
		_setup_ghost()
	camera = ChaseCamera.new()
	add_child(camera)
	camera.target = player
	_fit_camera_to_player()
	camera.snap_behind()
	# Reglajul de camera din volan: doar in build de debug. E unealta de
	# dezvoltare, iar pe telefon nu exista tastatura pe care sa-l tii apasat.
	if OS.is_debug_build():
		var tuner := CameraTuner.new()
		tuner.camera = camera
		add_child(tuner)
	var vignette := Vignette.new()
	add_child(vignette)
	_view_vignette = vignette
	# Linii de viteza pe margini: ascunse (cost zero) sub ~70% din viteza maxima.
	var speed_lines := SpeedLinesScript.new()
	speed_lines.target = player
	add_child(speed_lines)
	_view_speed_lines = speed_lines
	hud = RaceHUD.new()
	add_child(hud)
	hud.restart_requested.connect(GameState.start_race)
	hud.respawn_requested.connect(_on_respawn_requested)
	hud.menu_requested.connect(GameState.go_to_menu)
	hud.results_primary.connect(_on_results_primary)
	hud.setup_minimap(track, cars)
	hud.set_sealed_turbo(Career.is_time_trial())
	# Telemetria de pozitie: ascunsa pana la F3 / setare, deci cost zero
	# (`_process` iese imediat cand e stinsa).
	var loc := LocationTelemetry.new()
	loc.car = player
	loc.track = track
	loc.track_index = GameState.selected_track
	loc.race_clock = _clock_ms
	add_child(loc)
	if _ghost_car != null:
		hud.set_ghost_time(_ghost_car.data.total_ms)
	_setup_bonus()
	hud.show_countdown("READY?")
	_setup_windshield_wipers()
	# Reactia la izbituri (kick directional, hit-stop, cine a lovit pe cine):
	# vezi ImpactFeel. Zgomotul de mai jos ramane doar ca fond.
	impact_feel = ImpactFeelScript.new()
	impact_feel.racing = func() -> bool: return state == State.RUNNING
	add_child(impact_feel)
	impact_feel.setup(player, cars, camera, vignette)
	position_watch = PositionWatchScript.new()
	add_child(position_watch)
	position_watch.announced.connect(hud.show_position_change)
	position_watch.announced.connect(AudioManager.play_stinger)
	haptics = HapticsFeedScript.new()
	haptics.racing = func() -> bool: return state == State.RUNNING
	add_child(haptics)
	haptics.setup(player)
	var pilot := player.controller as PlayerController
	if pilot != null:
		haptics.pad = pilot.pad
	# Sunetul impacturilor, hartaielilor si aterizarilor; vezi ImpactSound.
	impact_sound = ImpactSoundScript.new()
	impact_sound.racing = func() -> bool: return state == State.RUNNING
	add_child(impact_sound)
	impact_sound.setup(player, cars)
	rocket_audio = RocketStartAudioScript.new()
	add_child(rocket_audio)
	_wire_feedback(player, camera, hud)
	if humans.size() > 1:
		_setup_split()
	# Evenimentele de tur (`LapEvent`): anuntul e feedback de jucator, deci se
	# leaga aici, ca tremurul eruptiei. Duck typing pe semnal, ca la grup. O
	# singura legatura per nod: anuntul ajunge apoi la fiecare om (vezi mai jos).
	for node in _lap_listeners():
		if node.has_signal(&"announced"):
			node.connect(&"announced", _on_lap_event_announced)
	if GameState.tutorial_run:
		tutorial = TutorialDirector.attach(self)


## Feedback-ul unui om: ce i se intampla masinii lui `car` se vede pe camera
## `cam` si pe HUD-ul `h` (ale vederii lui). Bonusul carierei e doar al
## jucatorului.
func _wire_feedback(car: Car, cam: ChaseCamera, h: RaceHUD) -> void:
	car.wall_hit.connect(func(_c: Car, impact: float) -> void:
		cam.add_trauma(clampf(impact / 45.0, 0.15, 0.5) * 0.65))
	car.landed.connect(func(_c: Car, fall: float) -> void:
		cam.add_trauma(clampf(fall / 30.0, 0.1, 0.35)))
	car.boost_started.connect(func(_c: Car) -> void:
		cam.add_trauma(0.18))
	# Iesirea din drift: bara de turbo tresare — rasplata (umplerea 2.5x) se
	# leaga de gest. Doar dupa un drift adevarat, nu dupa un tap pe buton.
	car.drift_ended.connect(func(_c: Car, seconds: float) -> void:
		if seconds > 0.3:
			h.flash_turbo())
	# Valul care spala digul: izbitura de apa se vede, nu doar se aude.
	#
	# Plafonul e 0.85, cel mai mare din lista, si nu e o scapare: shake-ul e
	# `trauma^2`, deci pana pe la 0.4 practic nu se vede nimic — prima versiune
	# limita aici la 0.4 si raportul din joc a fost „ecranul nu se zguduie", desi
	# semnalul se emitea. Un val care te acopera cu totul are voie sa loveasca mai
	# tare decat o aripa frecata de perete (0.5).
	car.splashed.connect(func(_c: Car, strength: float) -> void:
		cam.add_trauma(clampf(strength, 0.05, 0.85)))
	# Rafala de abur: DOAR ecranul se albeste. Fara shake si fara sunet de
	# impact, fiindca nu te-a lovit nimic — fumarola e hazard-teatru, iar un
	# zgomot de izbitura ar promite o pedeapsa care nu vine (vezi
	# FumaroleHazard).
	car.blinded.connect(func(_c: Car, seconds: float) -> void:
		h.blind_flash(seconds))
	# Imbranceala intre masini (kick + zgomot + hit-stop, scalate dupa cine a
	# lovit) o da ImpactFeel, pe semnalul `impact` — vezi mai sus. Inainte,
	# aici era doar zgomot proportional cu delta-v (#500).
	# Repunerea teleporteaza masina: camera trebuie sa sara cu ea, altfel
	# urmareste cateva cadre un punct de la 100m.
	car.respawned.connect(func(_c: Car) -> void:
		cam.snap_behind()
		cam.add_trauma(0.22)
		h.recovery_fade_out()
		AudioManager.play_event(&"respawn_pop")
		h.flash_message(respawn_flash_text(car == player and _bonus_note_on_respawn))
		if car == player:
			_bonus_note_on_respawn = false)
	# Tranzitia de dinaintea repunerii (#495): ecranul se intuneca cat clipeste
	# masina; `respawned` de mai sus il limpezeste dupa teleport.
	car.recovery_started.connect(func(_c: Car, seconds: float) -> void:
		h.recovery_fade_in(seconds))
	# Soferul aruncat din masina (buggy, prototip): camera ramane pe loc si
	# urmareste figurina cat tine aruncarea; repunerea de dupa trage camera
	# inapoi prin `respawned` (snap_behind sterge focalizarea).
	car.ejected.connect(func(c: Car, ragdoll: Node3D) -> void:
		var rag := ragdoll as ToyRagdoll
		cam.focus_on(rag.focus_node() if rag != null else ragdoll,
			c.eject_hold + 0.6)
		cam.add_trauma(0.45)
		# BonusTracker a notat deja aruncarea (s-a abonat inaintea noastra, in
		# `_setup_bonus`): daca ea a costat bonusul, mesajul o spune acum.
		var lost_now := car == player and _take_bonus_announcement()
		h.flash_message(eject_flash_text(lost_now)))
	# Strivit / ars: shake proportional cu severitatea. Semnalul exista de la
	# bolovani (#242), dar nu fusese legat la camera; lava il refoloseste.
	car.crushed.connect(func(_c: Car, severity: float) -> void:
		cam.add_trauma(clampf(0.25 + severity * 0.35, 0.25, 0.6)))
	# Directia inversata (bolovanul de pe buza, Track19): flash-ul tine cam cat
	# inversarea (1.2 s + 0.5 s fade vs 1.75 s), deci jucatorul stie DE CE vireaza
	# invers. Pe masina apare si "<=>" (vezi Car._update_invert_marker).
	car.steer_inverted.connect(func(_s: float) -> void:
		h.flash_message("STEERING REVERSED  <=>"))
	# Aprins de o coloana de foc: mesajul spune de ce vezi prost, ca sa nu se
	# citeasca drept bug grafic. Shake-ul il da deja `crushed`, emis din
	# `Car.ignite` — nu-l dublam aici.
	car.ignited.connect(func(_c: Car, _s: float) -> void:
		h.flash_message("ON FIRE!"))
	# Eruptia (Stromboli): bubuitul e al lumii (il reda EruptionCycle), dar
	# tremurul de ecran e feedback de jucator, deci se leaga aici — pentru
	# TOATE ciclurile de pe pista, oriunde ai fi (telegraph-ul din brief).
	for child in track.get_children():
		if child is EruptionCycle:
			(child as EruptionCycle).erupted.connect(func(_i: int) -> void:
				cam.add_trauma(0.5))


## Ecranul impartit (doi oameni): vederea primului se muta in jumatatea de sus,
## al doilea primeste una noua jos. HUD-ul `hud` ramane pe toata fereastra, cu
## ce e al cursei, si trimite ce e de sofer la HUD-ul primului om.
func _setup_split() -> void:
	AudioManager.extra_ears.clear()
	split = SplitScreen.new()
	split.name = "SplitScreen"
	add_child(split)
	camera.view_fov_scale = SplitScreen.FOV_SCALE
	split.mirror(camera.lens())
	_view_vignette.reparent(split.viewports[0])
	_view_speed_lines.reparent(split.viewports[0])
	# Hit-stop-ul opreste timpul pentru toata lumea: izbitura unui om ar ingheta
	# si jocul celuilalt.
	impact_feel.hitstop_min_strength = INF
	var driver_huds: Array[RaceHUD] = []
	for i in mini(humans.size(), split.viewports.size()):
		var driver := RaceHUD.new()
		driver.role = RaceHUD.Role.DRIVER
		split.viewports[i].add_child(driver)
		driver_huds.append(driver)
	hud.become_global(driver_huds)
	# Fiecare minimapa isi stie omul: punctul galben e al lui.
	for i in driver_huds.size():
		driver_huds[i].setup_minimap(track, cars, humans[i])
	hud.show_countdown("READY?")
	for i in range(1, driver_huds.size()):
		_add_view(humans[i], i, driver_huds[i])


## Cursa parasita la mijloc (MENU din pauza): urechile in plus pleaca odata cu ea.
func _exit_tree() -> void:
	if split != null:
		AudioManager.extra_ears.clear()


func _add_view(car: Car, index: int, driver: RaceHUD) -> void:
	var view := RaceView.new()
	view.car = car
	view.slot = cars.find(car)
	view.hud = driver
	var into := split.viewports[index]
	var cam := ChaseCamera.new()
	into.add_child(cam)
	cam.target = car
	cam.view_fov_scale = SplitScreen.FOV_SCALE
	if car.data != null:
		cam.apply_settings_for(car.data.body_length)
	cam.snap_behind()
	view.camera = cam
	var vignette := Vignette.new()
	into.add_child(vignette)
	var lines := SpeedLinesScript.new()
	lines.target = car
	into.add_child(lines)
	var feel := ImpactFeelScript.new()
	feel.racing = func() -> bool: return state == State.RUNNING
	feel.hitstop_min_strength = INF
	add_child(feel)
	feel.setup(car, cars, cam, vignette)
	var watch := PositionWatchScript.new()
	add_child(watch)
	watch.announced.connect(driver.show_position_change)
	view.position_watch = watch
	var pilot := car.controller as PlayerController
	if pilot != null and pilot.pad >= 0:
		var buzz := HapticsFeedScript.new()
		buzz.racing = func() -> bool: return state == State.RUNNING
		add_child(buzz)
		buzz.setup(car)
		buzz.pad = pilot.pad
	_wire_feedback(car, cam, driver)
	_views[car] = view
	# Urechea omului: vederea lui asculta lumea, iar ce taie jocul dupa
	# distanta (claxoane, pocnete, paturi de ambianta) il socoteste si pe el.
	split.listen(true)
	AudioManager.extra_ears.append(cam.lens())


## HUD-ul de sofer al unui om: `hud` pentru jucator (care, pe ecranul impartit,
## trimite mai departe la jumatatea lui), al vederii lui pentru ceilalti.
func _driver_hud(car: Car) -> RaceHUD:
	if car == player:
		return hud
	var view := _views.get(car) as RaceView
	return view.hud if view != null else null


## Nodurile pistei din `Track.LAP_LISTENER_GROUP`. Doar cele de sub pista curenta:
## o sonda poate tine alta pista in arbore, iar lumea ei nu e cursa asta.
func _lap_listeners() -> Array[Node]:
	var out: Array[Node] = []
	if track == null or not track.is_inside_tree():
		return out
	for node in get_tree().get_nodes_in_group(Track.LAP_LISTENER_GROUP):
		if track.is_ancestor_of(node):
			out.append(node)
	return out


## Lungimea cursei pentru ascultatori: `total_laps`, sau suprascrierea sondei
## (`GameState.lap_events_total_override`, vezi acolo de ce).
func _lap_listener_total() -> int:
	if GameState.lap_events_total_override > 0:
		return GameState.lap_events_total_override
	return GameState.total_laps


## Contractul general de tur (Track.LAP_LISTENER_GROUP): fiecare nod cu
## `on_lap_started` afla ca incepe turul `lap_no` al jucatorului.
func _notify_lap_listeners(lap_no: int) -> void:
	var total := _lap_listener_total()
	for node in _lap_listeners():
		if node.has_method(&"on_lap_started"):
			node.call(&"on_lap_started", lap_no, total)


## Anuntul unui `LapEvent` (dupa intarzierea lui): mesajul din centru, tradus pe
## sablonul intreg, si tremurul cerut. Dupa sosire nu mai are rost.
func _on_lap_event_announced(text: String, shake: float) -> void:
	if state != State.RUNNING:
		return
	# Lumea se schimba pentru toti: pe ecranul impartit, fiecare om inca in
	# cursa vede mesajul pe jumatatea lui si o simte pe camera lui.
	for car in humans:
		if car == null or car.finished:
			continue
		var h := _driver_hud(car)
		if text != "" and h != null:
			h.flash_message(tr(text))
		var cam := _human_camera(car)
		if shake > 0.0 and cam != null:
			cam.add_trauma(shake)


## Camera unui om: `camera` pentru jucator, a vederii lui pentru ceilalti.
func _human_camera(car: Car) -> ChaseCamera:
	if car == player:
		return camera
	var view := _views.get(car) as RaceView
	return view.camera if view != null else null

func _spawn_cars() -> void:
	# Turul ghidat e singur pe pista: indiciile cer atentie, nu depasiri.
	var seats := _human_seats()
	var human_count := seats.size()
	var ai_count := 0 if GameState.tutorial_run else GameState.ai_count
	if human_count > 1:
		# Grila are sase locuri: AI-ul umple ce ramane dupa oameni.
		ai_count = mini(ai_count, maxi(0, PILOTS.size() - human_count))
	var count := ai_count + human_count
	var spawns := track.spawn_transforms(count)
	var ai_drivers := _ai_drivers(count - human_count)
	for i in count:
		var car := CAR_SCENE.instantiate() as Car
		car.track = track
		add_child(car)
		car.global_transform = spawns[i]
		car.route = 0
		car.road_index = track.closest_index_global(car.global_position)
		car.last_safe_index = car.road_index
		car.last_safe_route = 0
		car.skid_parent = _skid_parent
		car.pilot_name = PILOTS[i % PILOTS.size()]
		if i < human_count:
			var seat := seats[i]
			car.is_player = true
			# Vedere au oamenii care incap pe ecranul impartit (vezi `Car.has_view`).
			car.has_view = i < SplitScreen.VIEWS
			if i == 0:
				player = car
			humans.append(car)
			# Masina SI soferul vin din garaj, ca doua alegeri separate.
			car.apply_data(GameState.CAR_DATA[seat.car] as CarData,
				Car.NO_COLOR, GameState.driver_model(seat.driver))
			var pilot := PlayerController.new()
			pilot.pad = seat.pad
			pilot.keyboard = seat.keyboard
			pilot.keys = seat.keys
			pilot.touch = seat.touch
			car.set_controller(pilot)
		else:
			# Sondele pot inlocui lineup-ul (`GameState.ai_cars_override`), ca
			# sa puna toate masinile din garaj pe aceeasi grila: matricea de
			# echilibru masoara masinile, nu lineup-ul jocului.
			# In WORLD CUP, adversarii trasi la startul cupei (fara repetare).
			var lineup: Array[int] = AI_CARS
			if not GameState.ai_cars_override.is_empty():
				lineup = GameState.ai_cars_override
			elif GameState.champ_active and not GameState.champ_ai_cars.is_empty():
				lineup = GameState.champ_ai_cars
			var ai_slot := i - human_count
			var data_idx: int = lineup[ai_slot % lineup.size()]
			car.apply_data(GameState.CAR_DATA[data_idx] as CarData,
				AI_COLORS[ai_slot % AI_COLORS.size()],
				GameState.driver_model(ai_drivers[ai_slot]))
			var ai := AIController.new()
			# Nivelul ales in QUICK RACE / WORLD CUP (#682); implicit altfel.
			ai.skill = AiSkill.for_race()
			car.set_controller(ai)
			# `_ai_visible` e aceeasi lista in care se adauga toate masinile (si,
			# mai jos, tuk-tuk-urile) — fiecare pilot o vede crescand.
			ai.configure(track, _rng, _ai_visible)
			car.speed_scale = _rng.randf_range(0.88, 0.97)
		# Inghetata pana la GO: pe grila nu se aluneca la vale. Vezi nota din
		# Car._physics_process — blocarea comenzilor singura nu ajunge.
		car.on_start_grid = true
		cars.append(car)
		_ai_visible.append(car)
		var frac := track.frac_at(car.road_index, car.route)
		_progress.append({
			"frac": frac,
			"total": frac - 1.0 if frac > 0.5 else frac,
			"laps": 0,
			"finish_t": -1.0,
		})

## Oamenii cursei. Un singur loc — masina si soferul din garaj, orice tasta si
## orice maneta — oriunde in afara cursei rapide cu `GameState.human_seats`
## completat: cariera, cupa, contratimpul si turul ghidat sunt pentru un om.
func _human_seats() -> Array[HumanSeat]:
	var solo := GameState.human_seats.size() < 2 or GameState.tutorial_run \
		or GameState.champ_active or Career.active
	if not solo:
		return GameState.human_seats
	if GameState.debug_split != "" and not (GameState.tutorial_run
			or GameState.champ_active or Career.active):
		return _debug_split_seats()
	var seat := HumanSeat.new()
	seat.car = GameState.selected_car
	seat.driver = GameState.selected_driver
	var only: Array[HumanSeat] = [seat]
	return only


## Doi oameni pentru proba de ecran impartit (`GameState.debug_split`): primul
## cu masina si soferul din garaj, al doilea cu urmatoarele din lista.
func _debug_split_seats() -> Array[HumanSeat]:
	var car_b := (GameState.selected_car + 1) % GameState.CAR_DATA.size()
	var driver_b := (GameState.selected_driver + 1) % GameState.DRIVER_DATA.size()
	var two: Array[HumanSeat] = []
	if GameState.debug_split == "pads":
		two = [HumanSeat.make(GameState.selected_car, GameState.selected_driver, 0, false),
			HumanSeat.make(car_b, driver_b, 1, false)]
	else:
		two = [HumanSeat.on_keys(GameState.selected_car, GameState.selected_driver,
				PlayerController.KEYS_P1),
			HumanSeat.on_keys(car_b, driver_b, PlayerController.KEYS_P2)]
	return two


## Soferii adversarilor, unul per slot AI, niciodata al jucatorului (cererea
## dezvoltatorului, 15 dec 2026). In QUICK RACE si in cariera se trag din nou la
## fiecare cursa; in WORLD CUP sunt ai cupei (`GameState.champ_ai_drivers`) si
## raman aceiasi pe toate cursele ei. Zarul are rng-ul LUI: `_rng` da si
## `speed_scale` / rocket start-ul AI-ului, iar o tragere in plus i-ar muta
## secventa — soferul e doar figurina, nu are voie sa schimbe cursa.
func _ai_drivers(n: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if GameState.champ_active:
		return GameState.champ_drivers_for_race(rng)
	return GameState.fill_ai_drivers([], GameState.selected_driver, n, rng)

## Tuk-tuk-urile (Jodhpur, brief §3): `Track.traffic_count` corpuri `Car`
## reale, cu `TrafficController`, distribuite UNIFORM pe bucla principala
## (ruta 0 — brief: "circula pe tot circuitul, fara ulicioara"), pe banda
## stanga. No-op pe orice pista cu `traffic_count == 0` (implicit) — deci
## Track01/08/09/.../16 raman neschimbate.
##
## EXCLUSE din `cars`/`_progress`/clasament/HUD/`race_finished`: intra doar in
## `traffic` (proprie) si in `_ai_visible` (vazuta de AIController._avoid_line
## prin campul `traffic` de-acolo — nume identic, alt obiect, vezi comentariul
## de la declaratia `_ai_visible`).
func _spawn_traffic() -> void:
	var count := track.traffic_count
	if count <= 0:
		return
	var route := track.route_at(0)
	if route == null or route.count() == 0:
		return
	var n := route.count()
	for i in count:
		var idx := int(float(i) / float(count) * float(n)) % n
		var pos := route.baked[route.wrap_index(idx)] \
			+ route.side_at(idx) * TrafficController.LANE_OFFSET_M \
			+ Vector3.UP * 0.5
		var dir := (route.baked[route.wrap_index(idx + 1)]
			- route.baked[route.wrap_index(idx)])
		dir.y = 0.0
		if dir.length_squared() < 0.001:
			dir = Vector3.FORWARD
		dir = dir.normalized()
		var car := CAR_SCENE.instantiate() as Car
		car.track = track
		add_child(car)
		car.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), pos)
		car.route = 0
		car.road_index = idx
		car.last_safe_index = idx
		car.last_safe_route = 0
		car.skid_parent = _skid_parent
		car.pilot_name = "Tuk-tuk %d" % (i + 1)
		car.apply_data(GameState.CAR_DATA_TUKTUK)
		var traf := TrafficController.new()
		car.set_controller(traf)
		traf.configure(track, _ai_visible)
		car.on_start_grid = false # circula din primul cadru, nu asteapta grila
		car.race_active = true
		car.linear_velocity = dir * TrafficController.CRUISE_SPEED
		traffic.append(car)
		_ai_visible.append(car)

func _physics_process(delta: float) -> void:
	# In timpul incarcarii nu exista inca masini, HUD sau camera.
	if state == State.LOADING:
		return
	if podium != null:
		return
	if state == State.COUNTDOWN:
		_tick_countdown(delta)
	else:
		_tick_race(delta)
	# Si in numaratoare/dupa final: `active == false` reseteaza referinta, deci
	# popup-ul de depasire nu apare cand clasamentul nu inseamna inca/mai nimic.
	position_watch.observe(player.race_position, delta,
		state == State.RUNNING and not player.finished)
	for view: RaceView in _views.values():
		view.position_watch.observe(view.car.race_position, delta,
			state == State.RUNNING and not view.car.finished)
	_update_hud()

# -------------------------------------------------------------- countdown

func _tick_countdown(delta: float) -> void:
	_countdown_left -= delta
	# Rocket start: masuram cat tine fiecare "creier" TURBO apasat.
	for car in cars:
		if car.controller != null and car.controller.is_turbo_pressed():
			_drift_hold[car] = float(_drift_hold.get(car, 0.0)) + delta
		else:
			_drift_hold[car] = 0.0
	if rocket_audio != null and player != null:
		rocket_audio.tick(delta, float(_drift_hold.get(player, 0.0)))
	if _countdown_left > 3.0:
		return
	if _countdown_left > 0.0:
		var number := ceili(_countdown_left)
		hud.show_countdown(str(number))
		if number != _last_beep:
			_last_beep = number
			AudioManager.play_sfx(&"count_beep")
		return
	_go()

func _go() -> void:
	state = State.RUNNING
	# Incepe turul 1: ascultatorii de tur afla de la GO, nu de la prima trecere a
	# liniei (un `LapEvent` cu `on_lap = 1` porneste aici; lava il ignora).
	_notify_lap_listeners(1)
	# Cursa a pornit: casele/padurea (construite amanat) au avut tot numaratul.
	GameState.load_trace_end()
	if _ghost_recorder != null:
		_ghost_recorder.start()
	if _ghost_car != null:
		_ghost_car.set_clock_ms(0.0)
	hud.show_countdown("GO!")
	AudioManager.play_sfx(&"go_beep")
	AudioManager.play_music(&"race",
		GameState.TRACK_SCENES[GameState.selected_track].get_file().get_basename())
	get_tree().create_timer(0.7, false).timeout.connect(
		func() -> void: hud.show_countdown(""))
	_race_clock = 0.0
	_lap_start_ms = 0
	for view: RaceView in _views.values():
		view.lap_start_ms = 0
	for car in cars:
		car.race_active = true
		car.on_start_grid = false # se dezgheata fizica; de aici incolo e cursa
		var hold := float(_drift_hold.get(car, 0.0))
		if car.is_player:
			# Fiecare om isi joaca startul lui; mesajul si sunetul sunt ale
			# ecranului, deci doar pentru cel urmarit.
			if not car.turbo_recharge:
				car.turbo_charge = 1.0
			var driver := _driver_hud(car)
			if hold > rocket_audio.min_hold_s and hold <= rocket_audio.window_s:
				car.force_boost(1.2)
				if driver != null:
					driver.flash_message("ROCKET START!")
				if car == player:
					rocket_audio.on_go(true)
			elif hold > rocket_audio.window_s:
				if driver != null:
					driver.flash_message("Too early...")
				car.hold_turbo_until_release()
		elif _rng.randf() < AIController.rocket_chance_of(car):
			car.force_boost(0.8)

# ------------------------------------------------------------------ cursa

func _clock_ms() -> int:
	return int(_race_clock * 1000.0)

func _tick_race(delta: float) -> void:
	_race_clock += delta
	if _ghost_car != null:
		_ghost_car.set_clock_ms(_race_clock * 1000.0)
	_tick_offroad_clock(delta)
	_tick_wrong_way(delta)
	for i in cars.size():
		var car := cars[i]
		_watch_recovery(car, delta)
		var st := _progress[i]
		var frac := track.frac_at(car.road_index, car.route)
		var d := frac - float(st.frac)
		if d < -0.5:
			d += 1.0
		elif d > 0.5:
			d -= 1.0
		st.frac = frac
		if not car.finished:
			st.total = float(st.total) + d
		var laps := int(floor(float(st.total)))
		if laps > int(st.laps):
			st.laps = laps
			# Sosirea INAINTE de `_on_player_lap`: acela cheama `_finish_race`,
			# care are nevoie de `finish_t` al jucatorului deja pus.
			if laps >= GameState.total_laps and not car.finished:
				car.finished = true
				# Momentul trecerii liniei, interpolat in interiorul tick-ului
				# (total a trecut de `laps` cu o fractie din `d`). Ordinea de
				# sosire se cheama dupa el, nu dupa `total` (#611).
				var over := clampf((float(st.total) - float(GameState.total_laps))
					/ absf(d), 0.0, 1.0) if d > 0.0 else 0.0
				st.finish_t = _race_clock - delta * over
			if car == player:
				_on_player_lap(laps)
			elif car.is_player:
				_on_other_human_lap(car)
		# Dupa blocul de sosire: tick-ul in care trece linia nu scrie in urma,
		# punctul exact il pune `_freeze_gaps`.
		if car == player and not car.finished and humans.size() == 1:
			_gaps.record(float(st.total), _race_clock)
	if humans.size() > 1 and state == State.RUNNING:
		_record_front()
	_update_positions()

## Ceasul de offroad al jucatorului (#497): iesit de pe carosabil, ai atatea
## secunde sa revii; la zero esti repus de unde ai iesit. Doar jucatorul — AI-ul
## nu taie prin iarba, iar plasa lui ramane `_watch_recovery`.
##
## Benzile si scurtaturile declarate (`TrackBranch`, inclusiv drumurile de
## tara prin off-road) NU pornesc ceasul: pe ele `route` e banda, iar
## `is_on_road` raspunde dupa latimea ei. Iarba de langa o banda il porneste.
const OFFROAD_LIMIT_S: float = 3.0
## Retragerea la repunerea data de ceas: aproape de punctul de iesire (care e
## ultimul checkpoint pe asfalt), cu cativa metri de elan.
const OFFROAD_RESPAWN_BACKOFF_M: float = 4.0
## Secundele ramase jucatorului; negativ = ceasul nu ruleaza.
var _offroad_left: float = -1.0
## Ceasurile celorlalti oameni (Car -> secunde). Al jucatorului sta separat,
## fiindca e si cel aratat pe HUD.
var _offroad_others: Dictionary = {}

func _tick_offroad_clock(delta: float) -> void:
	for human in humans:
		_tick_offroad_for(human, delta)


func _tick_offroad_for(car: Car, delta: float) -> void:
	# Doar la volan uman: ProbeRace pune un AIController pe masina jucatorului,
	# iar cifrele ei trebuie sa ramana comparabile cu ale celorlalte masini.
	if not (car.controller is PlayerController) or car.finished \
			or car.is_recovering() or car.is_ejected:
		_set_offroad_left(-1.0, car)
		return
	var off := not track.is_on_road(car.road_index, car.global_position,
		car.route)
	if not off:
		_set_offroad_left(-1.0, car)
		return
	var left := _offroad_of(car)
	if left < 0.0:
		_set_offroad_left(OFFROAD_LIMIT_S, car)
		return
	# In aer ceasul sta: o saritura peste iarba nu e timp pierdut pe iarba, iar
	# aterizarea pe asfalt il opreste oricum.
	if car.is_on_floor():
		left -= delta
		_set_offroad_left(left, car)
	if left <= 0.0:
		_set_offroad_left(-1.0, car)
		car.recover(OFFROAD_RESPAWN_BACKOFF_M)


func _offroad_of(car: Car) -> float:
	return _offroad_left if car == player else float(_offroad_others.get(car, -1.0))


func _set_offroad_left(seconds: float, car: Car = null) -> void:
	if car != null and car != player:
		_offroad_others[car] = seconds
		var driver := _driver_hud(car)
		if driver != null:
			driver.set_offroad_clock(seconds)
		return
	_offroad_left = seconds
	hud.set_offroad_clock(seconds)


## „WRONG WAY" (#499): jucatorul merge pe contrasens fata de sensul pistei.
##
## Se judeca dupa directia de MERS (viteza), nu dupa bot: un spin te lasa cu
## botul invers o clipa, dar tot inainte aluneci; si marsarierul pe sensul
## cursei nu e contrasens, desi botul priveste inapoi. Histerezis pe timp si
## pe unghi, ca mesajul sa nu clipeasca: apare dupa WRONG_WAY_ON_S de mers
## clar invers (cos < WRONG_WAY_COS, adica peste ~107°), dispare dupa
## WRONG_WAY_OFF_S de mers pe sens (cos > 0).
const WRONG_WAY_COS: float = -0.3
const WRONG_WAY_MIN_SPEED: float = 3.0
const WRONG_WAY_ON_S: float = 1.5
const WRONG_WAY_OFF_S: float = 0.4
var _wrong_way: bool = false
var _wrong_way_clock: float = 0.0

func _tick_wrong_way(delta: float) -> void:
	var next := _wrong_way_step(player, _wrong_way, _wrong_way_clock, delta)
	_wrong_way_clock = float(next[1])
	if bool(next[0]) != _wrong_way:
		_wrong_way = bool(next[0])
		hud.set_wrong_way(_wrong_way)
	for view: RaceView in _views.values():
		next = _wrong_way_step(view.car, view.wrong_way, view.wrong_way_clock, delta)
		view.wrong_way_clock = float(next[1])
		if bool(next[0]) != view.wrong_way:
			view.wrong_way = bool(next[0])
			view.hud.set_wrong_way(view.wrong_way)


## Un pas al ceasului de contrasens pentru `car`: primeste starea (`wrong`,
## `clock`) si o intoarce pe cea noua, [wrong, clock].
func _wrong_way_step(car: Car, wrong: bool, clock: float, delta: float) -> Array:
	var cos_dir := 1.0
	var v := car.velocity
	v.y = 0.0
	if not car.finished and v.length() > WRONG_WAY_MIN_SPEED:
		var r: TrackRoute = track.route_at(car.route)
		if r != null and r.baked.size() > 2:
			var i := car.road_index
			var tan := r.baked[r.wrap_index(i + 1)] - r.baked[r.wrap_index(i - 1)]
			tan.y = 0.0
			if tan.length_squared() > 0.0001:
				cos_dir = v.normalized().dot(tan.normalized())
	# Pragul de intrare e mai strict decat cel de iesire (histerezis pe unghi).
	# Oprit sau aproape oprit, cos_dir ramane 1: nu mergi pe niciun sens.
	var wrong_now := cos_dir < WRONG_WAY_COS if not wrong else cos_dir <= 0.0
	if wrong_now == wrong:
		return [wrong, 0.0]
	# Starea s-ar schimba: abia dupa ce noua stare tine destul.
	clock += delta
	if clock >= (WRONG_WAY_ON_S if not wrong else WRONG_WAY_OFF_S):
		return [wrong_now, 0.0]
	return [wrong, clock]


## Progresul jucatorului ca fractie din cursa intreaga (0 pe grila/countdown,
## 1 la ultima trecere) — sursa lui `DuskCycle.dusk` (Jodhpur, brief §3
## „Ceasul de lumina”: iluminarea trebuie sa fie identica pentru acelasi PUNCT
## din cursa, nu din timp, altfel recordurile de time trial nu se compara cu
## cursa normala). `_progress[0]` e jucatorul (vezi `_setup`: `i == 0` seteaza
## `is_player`), iar `.total` e acelasi camp continuu (tururi + fractie
## curenta) folosit pentru clasament in `_tick_race`/`_update_positions`, deci
## nu exista o a doua sursa de adevar pentru "cat de departe a ajuns".
func player_progress_fraction() -> float:
	if _progress.is_empty() or GameState.total_laps <= 0:
		return 0.0
	return clampf(float(_progress[0].total) / float(GameState.total_laps), 0.0, 1.0)

## Plasa de siguranta a cursei: nimeni nu ramane blocat. Zonele de fly-off au
## RespawnZone-ul lor, dar mai exista doua feluri de a te pierde — sa cazi din
## lume si sa te impotmolesti in nisip fara sa mai poti iesi. Amandoua se
## termina cu repunerea pe ultimul checkpoint valid.
func _watch_recovery(car: Car, delta: float) -> void:
	if car.finished or car.is_recovering():
		return
	# Prag RELATIV la sosea, nu absolut. De cand terenul urmareste drumul, cota
	# zero nu mai inseamna nimic: fundul unei rape sapate pe o portiune joasa e
	# la -14, deci un prag fix de -12 ar repune masina inainte sa atinga fundul,
	# iar pe creasta (drum la 19 m) n-ar prinde niciodata o cadere reala.
	if car.global_position.y \
			< track.point_at(car.road_index, car.route).y - 25.0:
		if OS.get_environment("AI_UNSTICK_TRACE") == "1":
			print("[race-respawn] %s cauza=cadere frac=%.3f pos=(%.0f,%.0f,%.0f)" % [
				car.pilot_name, track.frac_at(car.road_index, car.route),
				car.global_position.x, car.global_position.y, car.global_position.z])
		car.respawn()
		return
	# Rasturnata (#495): pe acoperis sau pe o parte, aproape oprita. Pe asfalt
	# n-o prindea nimic — plasa de mai jos cere „in afara soselei" — si
	# jucatorul ramanea cu rotile in sus pana apasa singur butonul.
	if car.global_transform.basis.y.dot(Vector3.UP) < FLIPPED_COS \
			and car.horizontal_speed() < FLIPPED_SPEED:
		_flipped[car] = float(_flipped.get(car, 0.0)) + delta
		if float(_flipped[car]) > FLIPPED_S:
			_flipped[car] = 0.0
			car.recover()
			return
	else:
		_flipped[car] = 0.0
	var off_road := not track.is_on_road(car.road_index, car.global_position,
		car.route)
	if off_road and car.horizontal_speed() < 2.5:
		# Runda 3, punctul 2: gasit prin diagnostic (AI_UNSTICK_TRACE=1) ca
		# fiind chiar plasa asta, nu paznicul de progres al AI-ului
		# (AIController._begin_unstick) si nici o RespawnZone — mecanismul de
		# aici e "off-road si sub 2.5 m/s peste 5s", fara nicio notiune de
		# semafor sau coada. O masina impinsa in afara soselei de presiunea
		# cozii de la semafor (lat mare, masurat in runda 2: pana la 15.3m)
		# cade exact aici.
		#
		# SCUTIRE DE COADA: daca masina are in fata, la sub QUEUE_EXEMPT_REACH_M,
		# o alta masina care e ea insasi scutita de plasa (semafor rosu SAU sub
		# 2 m/s, in aceeasi zona) — adica o coada legitima, nu un blocaj real —
		# ceasul de stall nu avanseaza, DAR un ceas SEPARAT (`_queue_exempt_time`)
		# tine minte cat a durat scutirea, plafonat la QUEUE_EXEMPT_MAX_S: o
		# coada care nu se mai misca deloc timp de 25s tot merita o repunere,
		# altfel scutirea ar ascunde un blocaj real (exact riscul numit in
		# cerinta rundei 3).
		var dbg := OS.get_environment("AI_UNSTICK_TRACE") == "1"
		var exempt := _queue_exempt(car)
		if exempt:
			var qt: float = float(_queue_exempt_time.get(car, 0.0)) + delta
			_queue_exempt_time[car] = qt
			if qt <= QUEUE_EXEMPT_MAX_S:
				_stalled[car] = 0.0
				return
			# Plafonul a expirat: scutirea nu se mai aplica, plasa normala preia.
			if dbg:
				print("[queue-ceiling] %s a expirat scutirea dupa %.1fs" % [
					car.pilot_name, qt])
		else:
			_queue_exempt_time[car] = 0.0
		_stalled[car] = float(_stalled.get(car, 0.0)) + delta
		if float(_stalled[car]) > 5.0:
			_stalled[car] = 0.0
			if dbg:
				print("[race-respawn] %s cauza=stall_offroad frac=%.3f pos=(%.0f,%.0f,%.0f)"
					% [car.pilot_name, track.frac_at(car.road_index, car.route),
						car.global_position.x, car.global_position.y, car.global_position.z])
			car.recover()
	else:
		_stalled[car] = 0.0
		_queue_exempt_time[car] = 0.0

## Cat de departe INAINTE (m, de-a lungul drumului) se cauta o alta masina
## care sa justifice o coada legitima. Coordonatorul a cerut 8m (distanta
## tipica dintre doua masini oprite in linie la semafor); masurat cu
## PROBE_RACE_TRACE_WINDOW=125,138 pe seed 3, un pilc de masini impinse in
## afara soselei de presiunea cozii (nu o linie curata) sta la ~13m intre ele
## (car0 la (-136,-500), car6 la (-141,-488), amandoua sub 1 m/s) — 8m nu
## prindea acest caz, desi e exact "coada legitima" pe care scutirea trebuie
## s-o acopere. Marit la 15m; QUEUE_EXEMPT_MAX_S (plafonul de 25s) ramane
## paza impotriva mascarii unui blocaj real, indiferent de raza.
const QUEUE_EXEMPT_REACH_M: float = 15.0
## Sub ce viteza (m/s) o masina din fata conteaza drept "oprita in coada"
## chiar daca nu e ea insasi semnalata ca asteptand la semafor.
const QUEUE_EXEMPT_SPEED: float = 2.0
## Plafon de timp (s) pentru scutirea de coada: o coada care nu se misca deloc
## atat de mult merita totusi o repunere, ca sa nu se ascunda un blocaj real
## sub eticheta "astepti in coada".
const QUEUE_EXEMPT_MAX_S: float = 25.0

## Adevarat daca `car` are in fata, la sub `QUEUE_EXEMPT_REACH_M`, o alta
## masina care e ea insasi scutita de plasa de siguranta — semnalata ca
## asteptand la un semafor rosu (`AIController._signal_block_m`) SAU sub
## `QUEUE_EXEMPT_SPEED`. Asta e diferenta dintre „coada legitima la semafor"
## (toata lumea in spatele primei masini merita scutire) si „blocaj real"
## (nimeni din fata nu asteapta nimic, doar s-au impotmolit).
func _queue_exempt(car: Car) -> bool:
	var r := track.route_at(car.route)
	if r == null:
		return false
	var n := r.count()
	var best_d := INF
	var ahead: Car = null
	for other in cars:
		if other == car or not is_instance_valid(other) or other.route != car.route:
			continue
		var d := other.road_index - car.road_index
		if r.closed:
			if d > n / 2:
				d -= n
			elif d < -n / 2:
				d += n
		var ahead_m := float(d) * track.curve.bake_interval
		if ahead_m <= 0.0 or ahead_m > QUEUE_EXEMPT_REACH_M:
			continue
		if ahead_m < best_d:
			best_d = ahead_m
			ahead = other
	if ahead == null:
		return false
	var ahead_ai := ahead.controller as AIController
	var ahead_signal_wait := ahead_ai != null \
		and ahead_ai._signal_block_m < AIController.SIGNAL_BRAKE_M
	return ahead_signal_wait or ahead.horizontal_speed() < QUEUE_EXEMPT_SPEED

func _on_player_lap(laps: int) -> void:
	# Lumea se schimba odata cu tururile (lava de pe Stromboli, evenimentele de
	# ultim tur). E o proprietate a LUMII, nu a cursei tale: ce vede jucatorul pe
	# canal trebuie sa fie acelasi lucru pe care il vede si AI-ul cand isi alege
	# ruta. Turul `laps` s-a incheiat, deci incepe `laps + 1` (la sosire, peste
	# `total_laps`: ascultatorii decid singuri ce fac cu el; lava creste si atunci,
	# ca inainte de generalizare).
	_notify_lap_listeners(laps + 1)
	var now := _clock_ms()
	if _lap_start_ms >= 0:
		var lap_ms := now - _lap_start_ms
		if _best_lap_ms < 0 or lap_ms < _best_lap_ms:
			_best_lap_ms = lap_ms
		# Recordurile din GameState sunt ale cursei normale; cu rezervor sigilat
		# regula e alta si timpii nu sunt comparabili, deci nu se scriu.
		if not Career.is_time_trial() and GameState.try_record(GameState.selected_track, lap_ms):
			hud.flash_message(tr("NEW LAP RECORD! %s") % _fmt_ms(lap_ms))
			AudioManager.play_sfx(&"drift_level", 1.5)
		lap_completed.emit(laps, lap_ms)
	# Linia trecuta se aude: clopotul de circuit cand incepe ultimul tur, un semnal
	# scurt la celelalte. Finisul are fanfara lui (vezi _finish_race).
	if laps < GameState.total_laps:
		AudioManager.play_event(&"final_lap" if laps == GameState.total_laps - 1
			else &"lap_chime")
	_lap_start_ms = now
	if laps >= GameState.total_laps and state != State.FINISHED:
		_on_human_finished(player)


## Un om a trecut linia de sosire. Cursa se incheie cand au trecut-o TOTI
## oamenii: cu unul singur, pe loc, ca intotdeauna; cu mai multi, cel sosit
## primul ii asteapta pe ceilalti (masina lui ramane pe pista, condusa de el).
func _on_human_finished(car: Car) -> void:
	if car == player and _player_race_ms < 0:
		_player_race_ms = _clock_ms()
	for human in humans:
		if not human.finished:
			_announce_finish(car)
			return
	# Ultimul om sosit: jucatorul isi primeste mesajul din `_finish_race`.
	if car != player:
		_announce_finish(car)
	if state != State.FINISHED:
		_finish_race()


## Mesajul de sosire, pe ecranul omului care a trecut linia.
func _announce_finish(car: Car) -> void:
	_update_positions()
	var driver := _driver_hud(car)
	if driver != null:
		driver.flash_message(tr("FINISH — %s place!") % _ordinal(car.race_position))
	if car == player:
		_finish_announced = true


## Turul unui om care nu e jucatorul: timpii lui de tur (pentru HUD-ul lui) si
## sosirea. Recordurile raman ale jucatorului.
func _on_other_human_lap(car: Car) -> void:
	var view := _views.get(car) as RaceView
	if view != null:
		var now := _clock_ms()
		if view.lap_start_ms >= 0:
			var lap_ms := now - view.lap_start_ms
			if view.best_lap_ms < 0 or lap_ms < view.best_lap_ms:
				view.best_lap_ms = lap_ms
		view.lap_start_ms = now
	if car.finished:
		_on_human_finished(car)

## Medalia cursei de cariera curente (-1 = nu e cursa de cariera); in cursa
## normala e locul (3/2/1), in contratimp tinta atinsa.
var _career_medal: int = -1
## Punctele facute de cursa asta (loc + bonus), pentru ecranul de rezultate.
var _career_points: int = 0
## Bonusul NO RETRY (null in afara unei curse RACE de cariera).
var _bonus_tracker: BonusTracker
var _bonus_kept: bool = false
## Prima pierdere a fost anuntata, iar repunerea care urmeaza (dupa aruncare
## sau dupa RESET) o repeta in mesajul ei: „MISSED" ar acoperi altfel „BONUS
## LOST" dupa ~1 s. Doar pentru acea repunere; se stinge in `respawned`.
var _bonus_note_on_respawn: bool = false

const BONUS_LOST_TEXT := "BONUS LOST"
const RESPAWN_TEXT := "MISSED — back on track"

## Bonusul carierei (+1, acelasi pe fiecare pista): pastrat daca termini fara
## aruncare si fara RESET (vezi BonusTracker). Doar in cursa RACE de cariera
## (`Career.bonus_active`): nu in contratimp, Quick Race, World Cup, tur ghidat.
##
## Chemat INAINTE sa legam handler-ul nostru de `player.ejected`: tracker-ul se
## aboneaza primul, deci la aruncare pierderea e notata cand scriem „EJECTED!".
func _setup_bonus() -> void:
	if not Career.bonus_active():
		return
	_bonus_tracker = BonusTracker.new()
	_bonus_tracker.name = "BonusTracker"
	add_child(_bonus_tracker)
	_bonus_tracker.setup(player)
	hud.set_bonus(Career.config.bonus_title)
	_bonus_tracker.lost_changed.connect(func(_cause: StringName) -> void:
		hud.set_bonus_lost())


## true o singura data, la prima pierdere; si arma nota pentru repunerea care
## urmeaza. Fara tracker (in afara carierei) mereu false.
func _take_bonus_announcement() -> bool:
	if _bonus_tracker == null or not _bonus_tracker.take_announcement():
		return false
	_bonus_note_on_respawn = true
	return true


## Doua randuri, fiecare tradus intreg (nu bucati dintr-o fraza).
static func eject_flash_text(bonus_lost_now: bool) -> String:
	return _t("EJECTED!") + ("\n" + _t(BONUS_LOST_TEXT) if bonus_lost_now else "")


static func respawn_flash_text(bonus_note: bool) -> String:
	return _t(RESPAWN_TEXT) + ("\n" + _t(BONUS_LOST_TEXT) if bonus_note else "")


## `tr()` pentru functiile statice (n-au obiect).
static func _t(text: String) -> String:
	return String(TranslationServer.translate(text))


var _ghost_recorder: GhostRecorder
var _ghost_car: GhostCar
var _ghost_saved: bool = false

## Contratimp: inregistreaza cursa asta si, daca exista o fantoma salvata pe
## pista, o reda. Fantoma veche se incarca ACUM, inainte ca cursa sa o
## inlocuiasca.
func _setup_ghost() -> void:
	_ghost_recorder = GhostRecorder.new()
	_ghost_recorder.name = "GhostRecorder"
	_ghost_recorder.target = player
	add_child(_ghost_recorder)
	var saved := Career.load_ghost(Career.active_track)
	if saved != null:
		_ghost_car = GhostCar.new()
		_ghost_car.name = "GhostCar"
		add_child(_ghost_car)
		_ghost_car.setup(saved)
		_ghost_car.set_clock_ms(0.0)

## True daca jucatorul si-a primit deja mesajul de sosire, cat ceilalti oameni
## inca alergau (vezi `_on_human_finished`).
var _finish_announced: bool = false

func _finish_race() -> void:
	state = State.FINISHED
	hud.lock_pause() # dupa sosire nu mai exista RESTART: vezi RaceHUD.lock_pause
	impact_feel.cancel_hit_stop()
	position_watch.reset(0)
	hud.position_popup.hide_now()
	for view: RaceView in _views.values():
		view.position_watch.call("reset", 0)
		view.hud.position_popup.hide_now()
	# Timpul jucatorului e al sosirii LUI, pusa in `_on_human_finished`; aici
	# ajunge nepus doar la o sosire fortata (sondele cheama direct functia).
	if _player_race_ms < 0:
		_player_race_ms = _clock_ms()
	if _ghost_recorder != null:
		_ghost_recorder.stop()
	_race_record_new = not Career.is_time_trial() \
		and GameState.try_race_record(GameState.selected_track, _player_race_ms)
	_update_positions()
	_positions_frozen = true # locul jucatorului nu se mai misca dupa sosire
	# Ordinea finala = pozitiile din clipa sosirii jucatorului (AI-ul din
	# spate isi pastreaza locul relativ; cursa e a jucatorului).
	var order := range(cars.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return cars[a].race_position < cars[b].race_position)
	_final_order = order
	_freeze_gaps()
	# Cursa de cariera: locul da punctele (1/2/3 = 3/2/1), provocarea reusita
	# in aceeasi cursa +1; salvate imediat, nu la apasarea unui buton.
	_career_medal = -1
	_career_points = 0
	if Career.is_time_trial():
		# Best-ul de DINAINTE: finish_time_trial il suprascrie.
		var previous_best := int(Career.track_state(Career.active_track).tt_best_ms)
		_career_medal = Career.finish_time_trial(_player_race_ms)
		if _ghost_recorder != null:
			_ghost_saved = Career.save_ghost_if_best(Career.active_track,
				_ghost_recorder.build_data(Career.active_track,
					GameState.selected_car, GameState.total_laps,
					_player_race_ms), _player_race_ms, previous_best)
	elif Career.active:
		_bonus_kept = _bonus_tracker != null and _bonus_tracker.evaluate()
		_career_medal = Career.medal_for_position(player.race_position)
		_career_points = Career.finish_active(player.race_position, _bonus_kept)
	if GameState.champ_active:
		GameState.record_results(_final_order)
		# Pe disc imediat, cu cursa urmatoare (sau cupa stearsa dupa ultima):
		# ecranul de rezultate poate fi ultimul lucru pe care il vede aplicatia.
		GameState.champ_save_progress()
	if _race_record_new:
		hud.flash_message(tr("FINISH — %s place!") % _ordinal(player.race_position)
			+ "\n" + tr("RACE RECORD %s") % _fmt_ms(_player_race_ms))
		AudioManager.play_sfx(&"drift_level", 1.5)
	elif not _finish_announced:
		hud.flash_message(tr("FINISH — %s place!") % _ordinal(player.race_position))
	AudioManager.play_event(&"finish_sting")
	get_tree().create_timer(1.5, false).timeout.connect(_reveal_results)
	race_finished.emit(player.race_position, _player_race_ms)

## Cu mai multi oameni ecarturile sunt fata de CASTIGATOR (decizia
## dezvoltatorului, 18 dec 2026), deci urma tinuta e a capului cursei: cel mai
## mare progres de pe pista, pana trece cineva linia.
func _record_front() -> void:
	var front := -1.0
	for i in cars.size():
		if cars[i].finished:
			return
		front = maxf(front, float(_progress[i].total))
	_gaps.record(front, _race_clock)


## Masina fata de care se dau ecarturile pe ecranul de rezultate: jucatorul la
## un om, castigatorul cursei la mai multi. Pusa de `_freeze_gaps`.
var _gap_ref: Car
## Timpul de cursa al masinii de referinta (ms).
var _gap_ref_ms: int = -1

## Ecarturile fata de castigator, cu mai multi oameni: exacte pentru cine a
## trecut linia, estimate pentru cine inca alearga la incheierea cursei (de cat
## timp a trecut capul cursei prin locul lui).
func _freeze_gaps_to_winner() -> void:
	var ref_slot: int = _final_order[0]
	_gap_ref = cars[ref_slot]
	var finish_s := float(_progress[ref_slot].finish_t)
	if finish_s < 0.0:
		finish_s = _race_clock
	_gap_ref_ms = int(finish_s * 1000.0)
	_gaps.close(float(GameState.total_laps), finish_s)
	_final_gap_ms.clear()
	_final_gap_estimated.clear()
	for slot in cars.size():
		var st := _progress[slot]
		if slot == ref_slot:
			_final_gap_ms.append(0)
			_final_gap_estimated.append(false)
		elif float(st.finish_t) >= 0.0:
			_final_gap_ms.append(RaceGaps.finished_ms(float(st.finish_t), finish_s))
			_final_gap_estimated.append(false)
		else:
			_final_gap_ms.append(_gaps.behind_ms(float(st.total), _race_clock))
			_final_gap_estimated.append(true)


## Ecarturile la sosirea jucatorului, per slot. Cine a trecut linia are
## diferenta exacta dintre sosiri; cine inca alearga, ecartul de pe pista (de
## cat timp a trecut jucatorul prin locul lui) — estimarea intarzierii lui.
func _freeze_gaps() -> void:
	if humans.size() > 1 and not _final_order.is_empty():
		_freeze_gaps_to_winner()
		return
	_gap_ref = player
	var player_slot := cars.find(player)
	var finish_s := float(_progress[player_slot].finish_t)
	if finish_s < 0.0:
		finish_s = _race_clock # sosire fortata (sonde): fara moment interpolat
	_gaps.close(float(GameState.total_laps), finish_s)
	_final_gap_ms.clear()
	_final_gap_estimated.clear()
	for slot in cars.size():
		var st := _progress[slot]
		if slot == player_slot:
			_final_gap_ms.append(0)
			_final_gap_estimated.append(false)
		elif float(st.finish_t) >= 0.0:
			_final_gap_ms.append(RaceGaps.finished_ms(float(st.finish_t), finish_s))
			_final_gap_estimated.append(false)
		else:
			_final_gap_ms.append(_gaps.behind_ms(float(st.total), finish_s))
			_final_gap_estimated.append(true)


## De la cursa la podium, printr-o taietura pe intuneric: masinile dispar de pe
## pista si apar pe trepte fara sa se vada mutarea.
func _reveal_results() -> void:
	hud.cut_out(PODIUM_CUT_S)
	await get_tree().create_timer(PODIUM_CUT_S, false).timeout
	_show_results()
	hud.cut_in(PODIUM_CUT_S * 1.5)


## Urca pe podium primele trei masini din `order` (sloturi). La prima chemare
## opreste cursa: toate masinile (si traficul) ies de pe pista, iar camera
## trece pe podium.
func _stage_podium(order: Array) -> void:
	if podium == null:
		for car in cars:
			_display[car] = car.retire_to_display()
		for car in traffic:
			car.retire_to_display()
		if _ghost_car != null:
			_ghost_car.visible = false
		if wipers != null:
			wipers.visible = false
		podium = RacePodium.new()
		podium.name = "Podium"
		add_child(podium)
		podium.place_on(track)
		# Rezultatele sunt ale cursei, nu ale unui om: se iese din impartire.
		if split != null:
			split.end()
			AudioManager.extra_ears.clear()
		podium.camera.make_current()
		get_viewport().size_changed.connect(_frame_podium)
	var visuals: Array[Node3D] = []
	for rank in mini(order.size(), RacePodium.SLOT_X.size()):
		visuals.append(_display.get(cars[int(order[rank])]) as Node3D)
	podium.seat(visuals)


## Camera podiumului se asaza dupa ce ramane liber pe ecran (vezi
## ResultsScreen.podium_focus) — la fiecare schimbare de marime a ferestrei.
func _frame_podium() -> void:
	if podium == null or hud == null:
		return
	var view_size := hud.results.size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		view_size = get_viewport().get_visible_rect().size
	podium.frame(hud.results.podium_focus(), view_size.x / maxf(view_size.y, 1.0))


## Etichetele de deasupra masinilor de pe podium. `detail_of` primeste slotul
## si intoarce randul de jos (timpul, ecartul, punctele).
func _podium_tags(order: Array, detail_of: Callable) -> Array[Dictionary]:
	var tags: Array[Dictionary] = []
	for rank in mini(order.size(), RacePodium.SLOT_X.size()):
		var slot := int(order[rank])
		tags.append({
			"title": _ordinal(rank + 1),
			"name": pilot_label(cars[slot]),
			"detail": String(detail_of.call(slot)),
			"anchor": podium.tag_screen.bind(rank),
		})
	return tags


## Ecartul unui slot fata de jucator, ca text; pentru jucator, timpul cursei.
func _gap_text(slot: int) -> String:
	if cars[slot] == player and (_gap_ref == null or _gap_ref == player):
		return _fmt_ms(_player_race_ms) if _player_race_ms >= 0 else ""
	if cars[slot] == _gap_ref:
		return _fmt_ms(_gap_ref_ms) if _gap_ref_ms >= 0 else ""
	if slot >= _final_gap_ms.size():
		return ""
	# Doar o ESTIMARE poate lipsi; -1 ms exact e un ecart adevarat.
	if _final_gap_estimated[slot] and _final_gap_ms[slot] == RaceGaps.UNKNOWN:
		return ""
	return RaceGaps.format(_final_gap_ms[slot])


## Randurile cursei, in ordinea sosirii: ecartul fata de jucator (exact pentru
## cei din fata, estimat pentru cei din spate), iar la jucator timpul cursei.
func _race_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for rank in _final_order.size():
		var slot: int = _final_order[rank]
		var car := cars[slot]
		var right := _gap_text(slot)
		# Timpul tau pe toata cursa, si daca e record pe pista (#498).
		# Recordul e al jucatorului (primul om), nu al fiecarui om din cursa.
		if car == player and _race_record_new:
			right += "  " + tr("RECORD!")
		rows.append({
			"rank": rank + 1,
			"name": pilot_label(car),
			"car": tr(car.car_name),
			"color": car.body_color,
			"extra": "",
			"right": right,
			"is_player": car.is_player,
			"gap_ms": _final_gap_ms[slot] if slot < _final_gap_ms.size() else 0,
			"gap_estimated": slot < _final_gap_estimated.size() \
				and _final_gap_estimated[slot],
		})
	return rows


## Clasamentul cupei (vezi `cup_order`): totalul de puncte si, cat cupa inca
## se joaca (`with_gain`), cate a adus cursa asta.
func _cup_rows(with_gain: bool) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var order := cup_order()
	for rank in order.size():
		var slot := int(order[rank])
		var car := cars[slot]
		var finish_rank := _final_order.find(slot)
		# Sub baremul de puncte nu se mai da nimic — vezi record_results.
		var gained: int = GameState.CHAMP_POINTS[finish_rank] \
			if finish_rank >= 0 and finish_rank < GameState.CHAMP_POINTS.size() else 0
		rows.append({
			"rank": rank + 1,
			"name": pilot_label(car),
			"car": tr(car.car_name),
			"color": car.body_color,
			"extra": "+%d" % gained if with_gain else "",
			"right": _points_text(GameState.champ_points[slot]),
			"is_player": car.is_player,
		})
	return rows


func _points_text(points: int) -> String:
	return tr_n("%d point", "%d points", points) % points


## Lungimea unui tur si numarul de tururi, pentru cartonasul pistei.
func _track_detail() -> String:
	var km := track.curve.get_baked_length() / 1000.0
	return tr_n("%.1f km  ·  %d LAP", "%.1f km  ·  %d LAPS", GameState.total_laps) \
		% [km, GameState.total_laps]


func _show_results() -> void:
	AudioManager.play_music(&"results")
	_stage_podium(_final_order)
	var view := {
		"kicker": "" if GameState.tutorial_run else tr("QUICK RACE"),
		"headline": tr("RACE COMPLETE!"),
		"note": "",
		"banner": "",
		"track": _track_title(),
		"track_detail": _track_detail(),
		"panel_title": tr("RACE RESULTS"),
		"rows": _race_rows(),
		"podium": _podium_tags(_final_order, _gap_text),
		"primary": "RESTART",
	}
	if Career.is_time_trial():
		view.kicker = tr("CAREER")
		view.note = _time_trial_title()
		view.primary = "BACK TO CAREER"
		_append_time_trial_targets(view.rows)
	elif Career.active:
		view.kicker = tr("CAREER")
		view.note = _career_points_text()
		view.primary = "BACK TO CAREER"
		# Masinile castigate de cursa asta (zavorate de finish_active).
		view.banner = new_cars_text(Career.last_unlocked_cars)
	if GameState.champ_active:
		view.kicker = tr("%s — RACE %d/%d") % [tr(GameState.champ_cup.display_name),
			GameState.champ_round + 1, GameState.champ_rounds()]
		view.panel_title = tr("CUP STANDINGS")
		view.rows = _cup_rows(true)
		view.primary = "FINAL STANDINGS" if GameState.champ_is_last_round() \
			else "NEXT RACE"
	hud.show_results(view)
	if not String(view.get("banner", "")).is_empty():
		AudioManager.play_event(&"car_unlocked")
	_frame_podium()
	# Marimile panourilor se asaza abia dupa un cadru.
	_frame_podium.call_deferred()


## „NEW CAR: POLICE", cate un rand per masina castigata (o cursa poate trece
## doua praguri odata). Gol cand n-a castigat nimic. Tradus (sablon + nume).
static func new_cars_text(car_ids: Array[StringName]) -> String:
	var lines := PackedStringArray()
	for car_id in car_ids:
		lines.append(String(TranslationServer.translate("NEW CAR: %s")) % String(
			TranslationServer.translate(Career.car_display_name(car_id))).to_upper())
	return "\n".join(lines)

## Titlul: TIME TRIAL - 3:12.4 - SILVER, sau NO TARGET YET (pista n-are
## tinte) / NO MEDAL (peste bronz).
func _time_trial_title() -> String:
	var info := TrackInfo.for_track(GameState.selected_track)
	var verdict := tr("NO TARGET YET")
	if info.has_targets():
		verdict = _career_medal_text(_career_medal) if _career_medal > 0 \
			else tr("NO MEDAL")
	return tr("TIME TRIAL — %s — %s") % [_fmt_ms(_player_race_ms), verdict] \
		+ (" · " + tr("NEW GHOST") if _ghost_saved else "")


## Cele trei tinte sub randul jucatorului: `right` = timpul tinta,
## culoarea cartonasului = culoarea medaliei.
func _append_time_trial_targets(rows: Array[Dictionary]) -> void:
	var info := TrackInfo.for_track(GameState.selected_track)
	for entry in [["GOLD", info.tt_gold_ms, CareerPanel.GOLD],
			["SILVER", info.tt_silver_ms, CareerPanel.SILVER],
			["BRONZE", info.tt_bronze_ms, CareerPanel.BRONZE]]:
		rows.append({
			"rank": 0,
			"name": tr(entry[0]),
			"car": "",
			"color": entry[2],
			"extra": "",
			"right": _fmt_ms(int(entry[1])) if int(entry[1]) > 0 else "--",
			"is_player": false,
		})


## Contratimp: culoarea tintei atinse.
func _career_medal_text(medal: int) -> String:
	match medal:
		Career.MEDAL_GOLD: return tr("GOLD")
		Career.MEDAL_SILVER: return tr("SILVER")
		Career.MEDAL_BRONZE: return tr("BRONZE")
	return tr("NO MEDAL")


## Cursa de cariera: „1ST PLACE +3  ·  NO RETRY +1  =  4 PTS", sau
## „1ST PLACE +3  ·  BONUS LOST  =  3 PTS". Sub podium locul da +0. Spune ce a
## facut cursa asta, nu cat e pe raft (asta o spune raftul).
func _career_points_text() -> String:
	var text := tr("%s PLACE +%d") % [_ordinal(player.race_position).to_upper(),
		maxi(_career_medal, 0)]
	if _bonus_tracker != null:
		text += "  ·  " + (tr(Career.config.bonus_title) + " +%d" % Career.BONUS_POINTS
			if _bonus_kept else tr(BONUS_LOST_TEXT))
	return tr("%s  =  %d PTS") % [text, _career_points]

func _on_results_primary() -> void:
	if Career.active:
		Career.leave()
		GameState.menu_open_panel = &"career"
		GameState.go_to_menu()
		return
	if not GameState.champ_active:
		GameState.start_race()
		return
	if _champion_shown:
		GameState.start_championship()
		return
	if GameState.champ_is_last_round():
		_show_champion()
	else:
		GameState.champ_next_race()

## Sloturile in ordinea clasamentului cupei, cu punctele de ACUM (dupa
## `record_results`, cursa asta e deja numarata). La egalitate castiga cine a
## terminat mai sus ultima cursa — altfel ordinea ar fi a sortarii, care nu e
## stabila. Acelasi clasament dupa fiecare cursa si pe ecranul final.
func cup_order() -> Array:
	var slots := range(cars.size())
	slots.sort_custom(func(a: int, b: int) -> bool:
		var pa: int = GameState.champ_points[a]
		var pb: int = GameState.champ_points[b]
		if pa != pb:
			return pa > pb
		return _final_order.find(a) < _final_order.find(b))
	return slots


## Clasamentul final al cupei (vezi `cup_order`): pe podium urca primii trei
## ai CUPEI, nu ai ultimei curse.
func _show_champion() -> void:
	_champion_shown = true
	var order := cup_order()
	_stage_podium(order)
	var champion := cars[int(order[0])]
	AudioManager.play_sfx(&"go_beep", 1.3)
	hud.show_results({
		"kicker": tr("FINAL STANDINGS"),
		"headline": tr("%s WINNER: %s!") % [tr(GameState.champ_cup.display_name),
			pilot_label(champion)],
		"note": "",
		"banner": "",
		"track": tr(GameState.champ_cup.display_name),
		"track_detail": tr_n("%d RACE", "%d RACES", GameState.champ_rounds()) \
			% GameState.champ_rounds(),
		"panel_title": tr("CUP STANDINGS"),
		"rows": _cup_rows(false),
		"podium": _podium_tags(order, func(slot: int) -> String:
			return _points_text(GameState.champ_points[slot])),
		# PLAY AGAIN = aceeasi cupa de la capat, cu adversari trasi din nou.
		"primary": "PLAY AGAIN",
	})
	_frame_podium()
	_frame_podium.call_deferred()

# -------------------------------------------------------------------- HUD

## Clasamentul: cine a trecut linia la ultimul tur sta in fata, in ordinea
## trecerii; dupa ei, cei care inca aleaga, dupa progres. `total` singur nu
## ajunge: `_tick_race` il ingheata la sosire (depasirea de cateva cm din
## ultimul tick), deci intre doi sositi ordinea ar fi fost intamplatoare —
## jucatorul pe locul 3 aparea pe 1 (#611).
func _update_positions() -> void:
	if _positions_frozen:
		return
	var order := range(cars.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var fa := float(_progress[a].finish_t)
		var fb := float(_progress[b].finish_t)
		if fa >= 0.0 and fb >= 0.0:
			return fa < fb
		if fa >= 0.0 or fb >= 0.0:
			return fa >= 0.0
		return float(_progress[a].total) > float(_progress[b].total))
	for rank in cars.size():
		cars[order[rank]].race_position = rank + 1

## RESET de pe maneta. Tastatura trece prin `_unhandled_key_input`, mai jos, care
## nu primeste evenimentele manetei.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton) or state == State.LOADING or podium != null:
		return
	var human := _reset_requester(event)
	if human != null:
		_on_respawn_requested(human)
		get_viewport().set_input_as_handled()


## Omul care cere RESET cu evenimentul acesta, sau null. Cu un singur om, el —
## orice ar conduce masina (sondele ii pun si un AIController). Cu mai multi,
## fiecare are butonul manetei lui sau tasta lui (R la P1, Backspace la P2).
func _reset_requester(event: InputEvent) -> Car:
	if humans.size() <= 1:
		return player if event.is_action_pressed("reset") else null
	for human in humans:
		var pilot := human.controller as PlayerController
		if pilot != null and pilot.is_reset_event(event):
			return human
	return null

func _unhandled_key_input(event: InputEvent) -> void:
	if state == State.LOADING:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# Pe podium nu mai e nimic de condus (si masinile nu-si mai au modelele).
	if podium != null:
		return
	# Actiunea "reset" (tasta R) exista in project.godot de la inceput dar nu era
	# citita de nicaieri — cod mort. Legata prin ACTIUNE, nu prin KEY_R, ca sa
	# ramana remapabila din setari.
	var human := _reset_requester(key)
	if human != null:
		_on_respawn_requested(human)
		get_viewport().set_input_as_handled()
		return
	match key.physical_keycode:
		KEY_1: _swap_player_car(0)
		KEY_2: _swap_player_car(1)
		KEY_3: _swap_player_car(2)
		KEY_4: _swap_player_car(3)
		KEY_5: _swap_player_car(4)
		KEY_6: _swap_player_car(5)

func _swap_player_car(index: int) -> void:
	player.apply_data(GameState.CAR_DATA[index] as CarData,
		Car.NO_COLOR, GameState.selected_driver_model())
	_fit_camera_to_player()

## Camera se retrage proportional cu lungimea vehiculului (autobuzul ar
## umple ecranul la distanta potrivita pentru muscle car).
##
## Formula traieste in ChaseCamera, nu aici. Cat timp existau doua seturi de
## literale, editarea constantelor din chase_camera.gd nu schimba nimic in joc:
## valorile de acolo erau suprascrise la runtime chiar de functia asta.
## Repunere ceruta de jucator, din buton sau de la tasta R.
##
## Tot ce urmeaza dupa e deja legat: `respawned` trage camera in spate, adauga
## trauma si scrie mesajul pe ecran.
##
## Bonusul NO RETRY se pierde doar daca apasarea a PORNIT chiar acum o
## repunere: refuzata (cursa nu ruleaza, ai terminat, cooldown, in aruncare)
## nu costa nimic, iar o apasare peste o repunere deja in curs (automata sau
## ceruta) nu e un al doilea „retry". Prima pierdere se anunta pe loc; mesajul
## repunerii (dupa `Car.RECOVER_S`) o repeta, ca sa nu o acopere.
##
## `car` e omul care a cerut-o; butonul de pe ecran e al jucatorului. Bonusul e
## doar al lui.
func _on_respawn_requested(car: Car = null) -> void:
	if car == null:
		car = player
	if state != State.RUNNING or car.finished:
		return
	var was_recovering := car.is_recovering()
	car.recover()
	if car != player:
		return
	if _bonus_tracker != null and not was_recovering and player.is_recovering():
		_bonus_tracker.note_reset()
		if _take_bonus_announcement():
			hud.flash_message(BONUS_LOST_TEXT)


func _fit_camera_to_player() -> void:
	if player.data != null:
		camera.apply_settings_for(player.data.body_length)


## Instantiaza „parbrizul ud" (brief pasul 4) si il leaga la starea reala a
## pistei, prin doua Callable-uri mici — nu prin referinte directe: pe o
## pista FARA niciun `WaterfallHazard`/`RainCycle` (toate, in afara de
## Fiordland), cele doua cautari nu gasesc nimic si funcțiile intorc
## constant `false`/`0.0` — overlay-ul ramane instantiat dar nu are niciodata
## motiv sa arate o picatura, exact contractul "0 noduri vizibile" de pe
## uscat.
##
## Cascada reala (nu o "cascada de ploaie" decorativa) se distinge prin
## `force_accel > 0.0` — cele 5 `RainFall*` de pe Fiordland au `force_accel =
## 0` (teatru, brief §3), deci ele NU trebuie sa declanseze rafala de 20-30.
##
## `in_curtain_fn` cauta la FIECARE apel, nu cacheaza o singura perdea la
## `_ready`: pe Fiordland exista DOUA surse cu `force_accel > 0` (Stirling,
## static in scena) SI torentul de pe scurtatura, a carui `WaterfallHazard`
## e construit de `TorrentCycle` cu `call_deferred` (memoria „decor ready
## inaintea temei" — `TorrentCycle._ready` amana constructia, deci la
## `Race._ready()` sincron `_hazard` inca nu exista). Un cache luat aici ar
## fi prins fie null (torentul), fie doar PRIMA gasita prin ordinea din
## arbore (Stirling, inaintea `TorentChasm` in .tscn) — runda 3 cere ca
## rafala de picaturi sa porneasca si la intrarea in puls, nu doar la
## Stirling.
func _setup_windshield_wipers() -> void:
	wipers = WindshieldWipers.new()
	add_child(wipers)
	var rain: RainCycle = null
	var cycles := get_tree().get_nodes_in_group(&"rain_cycle")
	if not cycles.is_empty():
		rain = cycles[0] as RainCycle
	var in_curtain_fn := (func() -> bool:
		for node in track.find_children("*", "WaterfallHazard", true, false):
			var wf := node as WaterfallHazard
			if wf.force_accel > 0.0 and wf.cars_inside().has(player):
				return true
		return false)
	var rain_factor_fn := (func() -> float:
		return rain.rain_factor if rain != null and is_instance_valid(rain) else 0.0)
	wipers.configure(in_curtain_fn, rain_factor_fn)

func _update_hud() -> void:
	hud.set_respawn_enabled(state == State.RUNNING and player.can_respawn())
	var lap_text := "--:--.-"
	if _lap_start_ms >= 0 and state != State.COUNTDOWN:
		lap_text = _fmt_ms(_clock_ms() - _lap_start_ms)
	var best_text := _fmt_ms(_best_lap_ms) if _best_lap_ms >= 0 else "--:--.-"
	var lap_no := clampi(int(_progress[0].laps) + 1, 1, GameState.total_laps)
	var champ_line := ""
	if GameState.champ_active:
		champ_line = "   race %d/%d  %d pts" % [GameState.champ_round + 1,
			GameState.champ_rounds(), GameState.champ_points[0]]
	var record_ms := GameState.best_lap(GameState.selected_track)
	var record_text := _fmt_ms(record_ms) if record_ms > 0 else "--:--.-"
	# Indiciul de camera apare doar unde exista si reglajul (build de debug),
	# altfel ar promite jucatorului o tasta care nu face nimic.
	var cam_hint := "  [F2] camera  [F3] location" if OS.is_debug_build() else ""
	# Timpul total al cursei langa recordul pe cursa (#498): pe ultimul tur
	# vezi direct daca il mai bati.
	var race_ms := _player_race_ms if _player_race_ms >= 0 else _clock_ms()
	var race_text := _fmt_ms(race_ms) if state != State.COUNTDOWN else "--:--.-"
	var race_rec_ms := GameState.best_race(GameState.selected_track)
	var race_rec_text := _fmt_ms(race_rec_ms) if race_rec_ms > 0 else "--:--.-"
	hud.set_info(player.race_position, cars.size(), lap_no, GameState.total_laps,
		player.horizontal_speed() * 3.6, lap_text, best_text)
	# Recordurile, pista si tastele: sub panou, doar in build de debug. In
	# cursa nu le citeste nimeni, dar la reglat feel-ul sunt exact ce vrei.
	if hud.wants_detail():
		hud.set_detail("race: %s   rec: %s   race rec: %s%s\n%s on %s   [SPACE] turbo  [SHIFT] drift%s" % [
			race_text, record_text, race_rec_text, champ_line,
			player.car_name, _track_title(), cam_hint])
	hud.set_turbo(player.turbo_charge, player.is_boosting, player.is_drifting)
	for view: RaceView in _views.values():
		var other := view.car
		var other_lap := "--:--.-"
		if view.lap_start_ms >= 0 and state != State.COUNTDOWN and not other.finished:
			other_lap = _fmt_ms(_clock_ms() - view.lap_start_ms)
		view.hud.set_info(other.race_position, cars.size(),
			clampi(int(_progress[view.slot].laps) + 1, 1, GameState.total_laps),
			GameState.total_laps, other.horizontal_speed() * 3.6, other_lap,
			_fmt_ms(view.best_lap_ms) if view.best_lap_ms >= 0 else "--:--.-")
		view.hud.set_turbo(other.turbo_charge, other.is_boosting, other.is_drifting)


## Numele pistei pentru jucator: cel din TrackInfo (tradus), nu
## `GameState.TRACK_NAMES` — acelea sunt si chei in fisierul de recorduri, deci
## raman cum sunt.
## Cache: HUD-ul il cere in fiecare cadru. Se tine numele ENGLEZESC si se
## traduce la fiecare cerere, ca o schimbare de limba sa nu ramana in cache.
var _track_title_cache: String = ""

func _track_title() -> String:
	if _track_title_cache == "":
		var info := TrackInfo.for_track(GameState.selected_track)
		_track_title_cache = info.display_name \
			if info != null and info.display_name != "" else track.track_name
	return tr(_track_title_cache)


## Numele de pe ecran al pilotului: „You" pentru jucator, altfel numele din
## PILOTS — amandoua traduse (in japoneza se scriu in katakana).
func pilot_label(car: Car) -> String:
	if car.is_player and humans.size() > 1:
		# P1, P2: la fel in toate limbile.
		return "P%d" % (humans.find(car) + 1)
	return tr("You") if car.is_player else tr(car.pilot_name)


## 1st, 2nd... 6th, traduse ca texte intregi (vezi ORDINALS).
static func _ordinal(n: int) -> String:
	if n >= 1 and n <= ORDINALS.size():
		return String(TranslationServer.translate(ORDINALS[n - 1]))
	return str(n)

func _fmt_ms(ms: int) -> String:
	@warning_ignore("integer_division")
	return "%d:%02d.%d" % [ms / 60000, (ms % 60000) / 1000, (ms % 1000) / 100]
