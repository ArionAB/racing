extends Node
## Garda sunetului pe ecranul impartit (split-screen, pasul 4, baza): a doua
## vedere asculta si ea lumea.
##
## Ce amesteca Godot nu se verifica aici (masurat separat pe 4.7: cu doua vederi
## care asculta, pe fiecare canal ramane cel mai tare dintre ascultatori). Aici
## se verifica legaturile jocului.
##
## Contractele:
##   A. UN OM = CA INAINTE: nicio ureche in plus; un punct departe de camera e
##      in afara razei.
##   B. DOUA URECHI: jumatatea de jos asculta lumea din camera omului 2
##      (`audio_listener_enable_3d`), cea de sus nu (pentru omul 1 asculta
##      fereastra); `AudioManager.extra_ears` e camera omului 2.
##   C. CE TAIE JOCUL DUPA DISTANTA ii socoteste pe amandoi: un punct langa omul
##      2, departe de omul 1, e „in raza" (claxoane, lovituri, pocnetele
##      masinilor AI, patul de ambianta cu zona).
##   D. LA PODIUM SI LA IESIRE urechea in plus dispare.
##
## Rulare:
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeSplitSound.tscn
##   ... -- --sabotaj=solo       (proba `--splitscreen` ramasa aprinsa: pica A)
##   ... -- --sabotaj=ascultare  (jumatatea de jos nu asculta: pica B)
##   ... -- --sabotaj=urechi     (lista de urechi goala: pica C)
##   ... -- --sabotaj=podium     (impartirea nu se incheie la rezultate: pica D)

const SABOTAGES: Array[String] = ["solo", "ascultare", "urechi", "podium"]

var _failed := false
var _sabotage := ""


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await get_tree().physics_frame


## Repune `car` pe axul traseului, la `meters` de linia de start (camera lui sare
## cu el, ca la orice repunere).
func _send_ahead(race: Node, car: Car, meters: float) -> void:
	var route: TrackRoute = race.track.route_at(0)
	var index := 0
	while index < route.baked.size() - 1 and route.dists[index] < meters:
		index += 1
	car.last_safe_route = 0
	car.last_safe_index = index
	car.set("_respawn_cooldown", 0.0)
	car.respawn(0.0)


func _start_race() -> Node:
	var race := (load("res://scenes/race/Race.tscn") as PackedScene).instantiate()
	add_child(race)
	var guard := 0
	while (race.get("player") == null or race.state != race.State.RUNNING) and guard < 3000:
		await get_tree().process_frame
		guard += 1
	_check(race.state == race.State.RUNNING, "cursa a pornit (dupa %d cadre)" % guard)
	return race


func _drop_race(race: Node) -> void:
	race.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	print("")
	print("=== Sunetul pe ecranul impartit ===")
	if _sabotage != "":
		if not _sabotage in SABOTAGES:
			print("sabotaj necunoscut: %s (stiu: %s)" % [_sabotage, ", ".join(SABOTAGES)])
			get_tree().quit(2)
			return
		print("SABOTAJ: %s" % _sabotage)
	await get_tree().process_frame
	await get_tree().physics_frame
	var laps0 := GameState.total_laps
	var ai0 := GameState.ai_count
	GameState.total_laps = 1
	GameState.ai_count = 0
	GameState.human_seats.clear()
	GameState.debug_split = ""
	for k in [KEY_W, KEY_UP]:
		_key(k, false)

	await _check_solo()
	await _check_split()

	GameState.human_seats.clear()
	GameState.debug_split = ""
	GameState.total_laps = laps0
	GameState.ai_count = ai0
	print("")
	print("VERDICT: %s" % ("PROBLEMA" if _failed else "OK"))
	get_tree().quit(1 if _failed else 0)


func _check_solo() -> void:
	print("-- A. un om = ca inainte")
	if _sabotage == "solo":
		GameState.debug_split = "keys"
	var race := await _start_race()
	if race.state != race.State.RUNNING:
		return
	_check(AudioManager.extra_ears.is_empty(), "nicio ureche in plus")
	var ear := AudioManager.listener_position()
	_check(ear.is_finite() and AudioManager.in_range(ear + Vector3(3, 0, 0), 10.0)
		and not AudioManager.in_range(ear + Vector3(300, 0, 0), 10.0),
		"raza se socoteste de la camera jucatorului")
	GameState.debug_split = ""
	await _drop_race(race)


func _check_split() -> void:
	print("-- B. doua urechi")
	var car_a := GameState.selected_car
	var car_b := (car_a + 1) % GameState.CAR_DATA.size()
	GameState.human_seats = [
		HumanSeat.on_keys(car_a, 0, PlayerController.KEYS_P1),
		HumanSeat.on_keys(car_b, 1, PlayerController.KEYS_P2)]
	var race := await _start_race()
	if race.state != race.State.RUNNING:
		return
	var split: SplitScreen = race.get("split")
	var humans: Array = race.humans
	_check(split != null and humans.size() == 2, "doi oameni si un ecran impartit")
	if split == null or humans.size() != 2:
		return
	var b: Car = humans[1]
	var view_b: RaceView = (race.get("_views") as Dictionary).get(b)
	var lens_b := view_b.camera.lens()
	if _sabotage == "ascultare":
		split.listen(false)
	if _sabotage == "urechi":
		AudioManager.extra_ears.clear()
	if _sabotage == "podium":
		race.set("split", null)
	_check(split.viewports[1].audio_listener_enable_3d
		and not split.viewports[0].audio_listener_enable_3d
		and get_viewport().audio_listener_enable_3d,
		"jumatatea de jos asculta din camera omului 2; pentru omul 1 asculta fereastra")
	_check(AudioManager.extra_ears.size() == 1 and AudioManager.extra_ears[0] == lens_b,
		"urechea in plus e camera omului 2 (%d urechi)" % AudioManager.extra_ears.size())

	print("-- C. ce taie jocul dupa distanta")
	# Omul 2 e repus la 80 m mai in fata. Nu „tine gazul si pleaca": pe pista de
	# proba un bolovan mobil traverseaza linia de start, deci plecatul tine de noroc.
	_send_ahead(race, b, 80.0)
	await _wait(1.0)
	var ear_a := AudioManager.listener_position()
	var ear_b := lens_b.global_position
	var apart := ear_a.distance_to(ear_b)
	_check(apart > 40.0, "urechile sunt departe una de alta (%.0f m)" % apart)
	_check(AudioManager.in_range(ear_b + Vector3(2, 0, 0), 10.0),
		"un punct langa omul 2 e in raza (claxoane, lovituri, decor lovit)")
	_check(not AudioManager.in_range((ear_a + ear_b) * 0.5 + Vector3(0, 200, 0), 10.0),
		"un punct departe de amandoi ramane in afara razei")
	var audio_b: Object = b.get("_audio")
	var reach := ear_b.distance_to(b.global_position) + 3.0
	_check(audio_b != null and bool(audio_b.call("_near_camera", reach))
		and ear_a.distance_to(b.global_position) > reach,
		"masina de langa omul 2 e „langa camera\" (pocnetele motoarelor AI), la %.0f m de urechea lui" % (reach - 3.0))
	var bed := AmbienceBed.new()
	bed.zone_line = PackedVector3Array([ear_b])
	bed.zone_full_m = 5.0
	bed.zone_silent_m = 20.0
	race.add_child(bed)
	await get_tree().process_frame
	var factor := float(bed.call("_zone_factor"))
	_check(is_equal_approx(factor, 1.0),
		"patul de ambianta cu zona langa omul 2 se aude plin (factor %.2f)" % factor)
	bed.queue_free()

	print("-- D. la podium si la iesire")
	var progress: Array = race.get("_progress")
	for slot in 2:
		progress[slot].total = float(GameState.total_laps) - 0.0002
	_key(KEY_W, true)
	_key(KEY_UP, true)
	var guard := 0
	while race.get("podium") == null and guard < 2400:
		await get_tree().physics_frame
		guard += 1
	_key(KEY_W, false)
	_key(KEY_UP, false)
	await _wait(0.2)
	_check(race.get("podium") != null, "podiumul s-a asezat (dupa %d tick-uri)" % guard)
	_check(AudioManager.extra_ears.is_empty() and not split.viewports[1].audio_listener_enable_3d,
		"la rezultate asculta doar fereastra (urechi in plus: %d)" % AudioManager.extra_ears.size())
	await _drop_race(race)

	# O cursa in doi parasita la mijloc (MENU din pauza).
	race = await _start_race()
	_check(AudioManager.extra_ears.size() == 1, "o cursa noua in doi are iar o ureche in plus")
	await _drop_race(race)
	_check(AudioManager.extra_ears.is_empty(), "cursa parasita la mijloc isi ia urechea cu ea")
