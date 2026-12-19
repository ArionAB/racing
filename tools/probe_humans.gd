extends Node
## Mai multi oameni intr-o cursa (pasul 2 din split-screen), inca pe un singur
## ecran: fiecare om cu masina, dispozitivul, RESET-ul si sosirea lui.
##
## Contractele:
##   A. UN OM = CA INAINTE: fara `GameState.human_seats`, cursa are un singur om,
##      care asculta de oriunde (orice tasta, orice maneta, touch) si are
##      vederea; cupa, cariera si turul ghidat ignora locurile.
##   B. SURSA: un `PlayerController` cu maneta N asculta DOAR de maneta N — nu de
##      alta maneta, nu de tastatura, nu de touch; unul „doar tastatura" nu
##      asculta de nicio maneta. Stick, triggere, butoane, cruce.
##   C. DOI OAMENI IN CURSA: doua masini de om si AI-ul pe restul grilei; gazul
##      unei manete misca numai masina ei; Y repune numai omul lui; al doilea om
##      e om (`is_player`) si are vederea lui (`has_view`), AI-ul nu.
##   D. SOSIREA: cursa NU se incheie cand trece linia primul om, ci cand au
##      trecut-o toti; timpul jucatorului e al sosirii lui, nu al ultimului;
##      rezultatele ii au pe amandoi, P1 si P2.
##   E. TASTATURA IMPARTITA: P1 pe WASD + Shift STANG + Space + R, P2 pe sageti
##      + Shift DREPT + Ctrl DREPT + Backspace; tastele unuia nu misca masina
##      celuilalt, nici in controller, nici in cursa.
##   F. ECARTURILE, cu doi oameni, sunt fata de CASTIGATOR: el are timpul
##      cursei, ceilalti un plus — si cand castigatorul nu e primul om.
##
## Sosirea se face pe drumul adevarat (`_tick_race`), dar cu distanta scurtata:
## progresul omului e pus chiar inaintea liniei si masina o trece cu gazul ei.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeHumans.tscn
##   ... -- --sabotaj=solo        (cupa citeste locurile: pica A)
##   ... -- --sabotaj=sursa       (controllerul cu maneta asculta si tastatura: pica B)
##   ... -- --sabotaj=dispozitiv  (amandoi oamenii pe aceeasi maneta: pica C)
##   ... -- --sabotaj=vedere      (al doilea om ramane fara vedere: pica C)
##   ... -- --sabotaj=sosire      (cursa stie de un singur om: pica D)
##   ... -- --sabotaj=taste       (amandoi oamenii pe tastele lui P1: pica E)
##   ... -- --sabotaj=ecart       (ecarturile raman fata de primul om: pica F)

const SABOTAGES: Array[String] = ["solo", "sursa", "dispozitiv", "vedere", "sosire",
	"taste", "ecart"]

var _failed := false
var _sabotage := ""


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


# ------------------------------------------------------------- evenimente

func _axis(pad: int, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = pad
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _button(pad: int, index: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = pad
	ev.button_index = index
	ev.pressed = pressed
	ev.pressure = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _key(code: Key, pressed: bool, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.location = location
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _rest() -> void:
	for pad in [0, 1]:
		for a in [JOY_AXIS_LEFT_X, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			_axis(pad, a, 0.0)
		for b in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_DPAD_LEFT,
				JOY_BUTTON_DPAD_RIGHT]:
			_button(pad, b, false)
	for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_R, KEY_UP, KEY_DOWN, KEY_LEFT,
			KEY_RIGHT, KEY_BACKSPACE]:
		_key(k, false)
	for k in [KEY_SHIFT, KEY_CTRL]:
		for side in [KEY_LOCATION_LEFT, KEY_LOCATION_RIGHT]:
			_key(k, false, side)
	GameState.reset_touch()


func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await get_tree().physics_frame


func _controller(pad: int, keyboard: bool, touch: bool) -> PlayerController:
	var pc := PlayerController.new()
	pc.pad = pad
	pc.keyboard = keyboard
	pc.touch = touch
	pc.steer_smoothing = false
	add_child(pc)
	return pc


func _steer_of(pc: PlayerController) -> float:
	pc.update(1.0 / 60.0)
	return pc.get_steer()


# ------------------------------------------------------------------ sonda

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	print("")
	print("=== Mai multi oameni in cursa ===")
	if _sabotage != "":
		if not _sabotage in SABOTAGES:
			print("sabotaj necunoscut: %s (stiu: %s)" % [_sabotage, ", ".join(SABOTAGES)])
			get_tree().quit(2)
			return
		print("SABOTAJ: %s" % _sabotage)
	await get_tree().process_frame
	await get_tree().physics_frame
	var sens0 := GameState.steer_sensitivity
	var laps0 := GameState.total_laps
	var ai0 := GameState.ai_count
	GameState.steer_sensitivity = 1.0
	GameState.total_laps = 1
	_rest()

	_check_source()
	_rest()
	await _check_solo()
	_rest()
	await _check_two()
	_rest()
	_check_keys()
	_rest()
	await _check_two_keys()

	GameState.human_seats.clear()
	GameState.steer_sensitivity = sens0
	GameState.total_laps = laps0
	GameState.ai_count = ai0
	_rest()
	print("")
	print("VERDICT: %s" % ("PROBLEMA" if _failed else "OK"))
	get_tree().quit(1 if _failed else 0)


func _check_source() -> void:
	print("-- B. sursa comenzilor")
	var p0 := _controller(0, _sabotage == "sursa", false)
	var p1 := _controller(1, false, false)
	var keys := _controller(PlayerController.NO_PAD, true, false)
	var all := _controller(PlayerController.ANY_PAD, true, true)

	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_check(is_equal_approx(p1.get_throttle(), 1.0) and p0.get_throttle() == 0.0
		and keys.get_throttle() == 0.0,
		"RT pe maneta 1: gaz doar la omul ei (m0 %.2f, m1 %.2f, taste %.2f)" % [
			p0.get_throttle(), p1.get_throttle(), keys.get_throttle()])
	_check(is_equal_approx(all.get_throttle(), 1.0),
		"omul care asculta de oriunde o aude si el (%.2f)" % all.get_throttle())
	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 0.0)

	_axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.6)
	var half := p0.get_throttle()
	_check(half > 0.3 and half < 0.9 and p1.get_throttle() == 0.0,
		"RT pe jumatate pe maneta 0: gaz partial doar la ea (m0 %.2f, m1 %.2f)" % [
			half, p1.get_throttle()])
	_axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.0)

	_axis(0, JOY_AXIS_TRIGGER_LEFT, 1.0)
	_check(is_equal_approx(p0.get_throttle(), -1.0) and p1.get_throttle() == 0.0,
		"LT pe maneta 0: frana doar la ea (m0 %.2f, m1 %.2f)" % [
			p0.get_throttle(), p1.get_throttle()])
	_axis(0, JOY_AXIS_TRIGGER_LEFT, 0.0)

	_axis(1, JOY_AXIS_LEFT_X, -1.0)
	var s0 := _steer_of(p0)
	var s1 := _steer_of(p1)
	_check(s1 > 0.9 and s0 == 0.0 and _steer_of(keys) == 0.0,
		"stick stanga pe maneta 1: viraj doar la ea (m0 %.2f, m1 %.2f)" % [s0, s1])
	_axis(1, JOY_AXIS_LEFT_X, 0.0)

	_button(0, JOY_BUTTON_DPAD_RIGHT, true)
	s0 = _steer_of(p0)
	s1 = _steer_of(p1)
	_check(s0 < -0.9 and s1 == 0.0,
		"cruce dreapta pe maneta 0: viraj doar la ea (m0 %.2f, m1 %.2f)" % [s0, s1])
	_button(0, JOY_BUTTON_DPAD_RIGHT, false)

	_button(1, JOY_BUTTON_X, true)
	_check(p1.is_drift_pressed() and not p0.is_drift_pressed() and not keys.is_drift_pressed(),
		"X pe maneta 1: DRIFT doar la ea")
	_check(is_equal_approx(p1.get_throttle(), 1.0) and p0.get_throttle() == 0.0,
		"DRIFT implica gaz tot numai la ea (m0 %.2f, m1 %.2f)" % [
			p0.get_throttle(), p1.get_throttle()])
	_button(1, JOY_BUTTON_X, false)
	_button(0, JOY_BUTTON_A, true)
	_check(p0.is_turbo_pressed() and not p1.is_turbo_pressed() and not keys.is_turbo_pressed(),
		"A pe maneta 0: TURBO doar la ea")
	_button(0, JOY_BUTTON_A, false)

	_key(KEY_W, true)
	_key(KEY_A, true)
	_key(KEY_SHIFT, true)
	_check(is_equal_approx(keys.get_throttle(), 1.0) and _steer_of(keys) > 0.9
		and keys.is_drift_pressed(),
		"W + A + SHIFT: omul de pe tastatura accelereaza, vireaza, drifteaza")
	_check(p0.get_throttle() == 0.0 and _steer_of(p0) == 0.0 and not p0.is_drift_pressed()
		and p1.get_throttle() == 0.0,
		"tastatura nu misca oamenii de pe manete (m0 gaz %.2f, viraj %.2f)" % [
			p0.get_throttle(), _steer_of(p0)])
	_key(KEY_W, false)
	_key(KEY_A, false)
	_key(KEY_SHIFT, false)

	GameState.touch_gas = true
	GameState.touch_drift = true
	GameState.touch_steer = -1.0
	_check(is_equal_approx(all.get_throttle(), 1.0) and all.is_drift_pressed()
		and _steer_of(all) > 0.9, "touch-ul il aude omul care asculta de oriunde")
	_check(p0.get_throttle() == 0.0 and not p0.is_drift_pressed() and _steer_of(p0) == 0.0
		and keys.get_throttle() == 0.0,
		"touch-ul nu misca oamenii cu sursa lor (m0 %.2f, taste %.2f)" % [
			p0.get_throttle(), keys.get_throttle()])
	GameState.reset_touch()

	var y0 := InputEventJoypadButton.new()
	y0.device = 0
	var k := InputEventKey.new()
	_check(p0.listens_to(y0) and not p1.listens_to(y0) and not keys.listens_to(y0)
		and keys.listens_to(k) and not p1.listens_to(k) and all.listens_to(y0)
		and all.listens_to(k), "`listens_to`: fiecare isi recunoaste dispozitivul")
	for pc: PlayerController in [p0, p1, keys, all]:
		pc.free()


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


func _check_solo() -> void:
	print("-- A. un om = ca inainte")
	GameState.human_seats.clear()
	GameState.ai_count = 2
	var race := await _start_race()
	var humans: Array = race.humans
	var player: Car = race.player
	_check(humans.size() == 1 and humans[0] == player and race.cars.size() == 3,
		"fara locuri: un om, pe slotul 0, plus 2 AI (%d oameni, %d masini)" % [
			humans.size(), race.cars.size()])
	var pc := player.controller as PlayerController
	_check(pc != null and pc.pad == PlayerController.ANY_PAD and pc.keyboard and pc.touch,
		"omul asculta de oriunde: orice maneta, tastatura, touch")
	_check(player.is_player and player.has_view, "e om si are vederea")
	_check(player.data == GameState.CAR_DATA[GameState.selected_car],
		"masina lui e cea din garaj")
	var others_ai := true
	for i in range(1, race.cars.size()):
		var c: Car = race.cars[i]
		if c.is_player or c.has_view or not (c.controller is AIController):
			others_ai = false
	_check(others_ai, "restul grilei e AI, fara vedere")
	_check(race.pilot_label(player) == tr("You"), "eticheta lui ramane „%s\"" % tr("You"))
	# Cupa, cariera si turul ghidat sunt pentru un singur om, orice ar spune locurile.
	GameState.human_seats = [HumanSeat.make(0, 0, 0, false), HumanSeat.make(1, 1, 1, false)]
	var champ0 := GameState.champ_active
	GameState.champ_active = _sabotage != "solo"
	var seats: Array = race.call("_human_seats")
	GameState.champ_active = champ0
	_check(seats.size() == 1 and (seats[0] as HumanSeat).pad == PlayerController.ANY_PAD,
		"in cupa locurile se ignora: un om, de oriunde (%d locuri)" % seats.size())
	GameState.human_seats.clear()
	await _drop_race(race)


func _check_two() -> void:
	print("-- C. doi oameni in cursa")
	var second_pad := 0 if _sabotage == "dispozitiv" else 1
	var car_a := GameState.selected_car
	var car_b := (car_a + 1) % GameState.CAR_DATA.size()
	GameState.human_seats = [HumanSeat.make(car_a, 0, 0, false),
		HumanSeat.make(car_b, 1, second_pad, false)]
	GameState.ai_count = 5
	var race := await _start_race()
	if race.state != race.State.RUNNING:
		return
	var humans: Array = race.humans
	_check(humans.size() == 2 and race.player == humans[0],
		"doi oameni; jucatorul e primul (%d oameni)" % humans.size())
	if humans.size() != 2:
		return
	var a: Car = humans[0]
	var b: Car = humans[1]
	if _sabotage == "vedere":
		b.has_view = false
	if _sabotage == "sosire":
		(race.humans as Array).remove_at(1)
	_check(race.cars.size() == 6 and race.cars[0] == a and race.cars[1] == b,
		"grila ramane de 6: doi oameni in fata, 4 AI (%d masini)" % race.cars.size())
	_check(a.data == GameState.CAR_DATA[car_a] and b.data == GameState.CAR_DATA[car_b],
		"fiecare cu masina locului lui")
	var pa := a.controller as PlayerController
	var pb := b.controller as PlayerController
	_check(pa != null and pb != null and pa.pad == 0 and pb.pad == 1
		and not pa.keyboard and not pb.keyboard and not pb.touch,
		"fiecare cu maneta lui, fara tastatura si fara touch")
	_check(a.is_player and b.is_player, "amandoi sunt oameni (`is_player`)")
	_check(a.has_view and b.has_view,
		"fiecare om are vederea lui (`has_view`)")
	var ai_ok := true
	for i in range(2, race.cars.size()):
		var c: Car = race.cars[i]
		if c.is_player or c.has_view or not (c.controller is AIController):
			ai_ok = false
	_check(ai_ok, "sloturile 2..5 sunt AI, fara vedere")
	_check(race.pilot_label(a) == "P1" and race.pilot_label(b) == "P2",
		"etichete P1 / P2 (%s, %s)" % [race.pilot_label(a), race.pilot_label(b)])

	# Gazul unei manete misca numai masina ei. AI-ul pleaca si el: se masoara
	# comanda primita de masina, nu viteza (o imbranceala o poate misca).
	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(0.5)
	_check(is_equal_approx(b.throttle_input, 1.0) and a.throttle_input == 0.0,
		"RT pe maneta 1: gaz la P2, nu la P1 (P1 %.2f, P2 %.2f)" % [
			a.throttle_input, b.throttle_input])
	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(0.5)
	_check(is_equal_approx(a.throttle_input, 1.0) and b.throttle_input == 0.0,
		"RT pe maneta 0: gaz la P1, nu la P2 (P1 %.2f, P2 %.2f)" % [
			a.throttle_input, b.throttle_input])
	_axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	# Vederea, in comportament: straturile de sunet „ale tale" (vant, rulare) se
	# construiesc doar pentru masinile urmarite — ale oamenilor, nu ale AI-ului.
	var audio_a: Object = a.get("_audio")
	var audio_b: Object = b.get("_audio")
	var audio_ai: Object = (race.cars[2] as Car).get("_audio")
	if audio_a != null and audio_b != null and audio_ai != null:
		_check(audio_a.get("wind") != null and audio_b.get("wind") != null
			and audio_ai.get("wind") == null,
			"sunetul „al tau\" (vantul) exista la P1 si la P2, nu la AI")
	else:
		_check(false, "masinile n-au CarAudio de verificat")

	# Y repune numai omul lui.
	_button(1, JOY_BUTTON_Y, true)
	await get_tree().process_frame
	_button(1, JOY_BUTTON_Y, false)
	await get_tree().process_frame
	_check(b.is_recovering() and not a.is_recovering(),
		"Y pe maneta 1: se repune P2, nu P1 (P1 %s, P2 %s)" % [
			a.is_recovering(), b.is_recovering()])
	var guard := 0
	while b.is_recovering() and guard < 600:
		await get_tree().physics_frame
		guard += 1
	# Tastatura nu e a nimanui aici: R nu repune pe nimeni.
	_key(KEY_R, true)
	await get_tree().process_frame
	_key(KEY_R, false)
	await get_tree().process_frame
	_check(not a.is_recovering() and not b.is_recovering(),
		"R (tastatura nu e a nimanui): nu repune pe nimeni")

	print("-- D. sosirea")
	var finished := [0]
	race.race_finished.connect(func(_pos: int, _ms: int) -> void: finished[0] += 1)
	var progress: Array = race.get("_progress")
	# P1 chiar inaintea liniei, apoi gaz: o trece pe drumul adevarat.
	progress[0].total = float(GameState.total_laps) - 0.0002
	_axis(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	guard = 0
	while not a.finished and guard < 900:
		await get_tree().physics_frame
		guard += 1
	_axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(a.finished, "P1 a trecut linia (dupa %d tick-uri)" % guard)
	await _wait(0.5)
	var p1_ms: int = race.get("_player_race_ms")
	_check(race.state == race.State.RUNNING and finished[0] == 0,
		"cu P2 inca pe pista, cursa NU s-a incheiat")
	_check(p1_ms >= 0, "timpul lui P1 e pus la sosirea lui (%d ms)" % p1_ms)
	_check(not b.finished and b.race_active, "P2 alearga mai departe")
	await _wait(1.0)
	progress[1].total = float(GameState.total_laps) - 0.0002
	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	guard = 0
	while not b.finished and guard < 900:
		await get_tree().physics_frame
		guard += 1
	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await get_tree().physics_frame
	_check(b.finished, "P2 a trecut linia (dupa %d tick-uri)" % guard)
	_check(race.state == race.State.FINISHED and finished[0] == 1,
		"abia acum cursa s-a incheiat, o singura data (semnale: %d)" % finished[0])
	_check(int(race.get("_player_race_ms")) == p1_ms,
		"timpul lui P1 a ramas al sosirii lui (%d ms), nu al lui P2" % p1_ms)
	_check(a.race_position < b.race_position,
		"P1, sosit primul, e inaintea lui P2 (locurile %d si %d)" % [
			a.race_position, b.race_position])
	var rows: Array = race.call("_race_rows")
	var mine: Array[String] = []
	for row: Dictionary in rows:
		if bool(row.get("is_player", false)):
			mine.append(String(row.get("name", row.get("pilot", "?"))))
	_check(mine.size() == 2, "rezultatele au doua randuri de om (%s)" % ", ".join(mine))
	await _drop_race(race)


func _keys_controller(scheme: Dictionary) -> PlayerController:
	var pc := PlayerController.new()
	pc.pad = PlayerController.NO_PAD
	pc.keys = scheme
	pc.touch = false
	pc.steer_smoothing = false
	add_child(pc)
	return pc


func _check_keys() -> void:
	print("-- E. tastatura impartita")
	var k1 := _keys_controller(PlayerController.KEYS_P1)
	var k2 := _keys_controller(PlayerController.KEYS_P1 if _sabotage == "taste"
		else PlayerController.KEYS_P2)
	_key(KEY_W, true)
	_key(KEY_A, true)
	_check(is_equal_approx(k1.get_throttle(), 1.0) and _steer_of(k1) > 0.9
		and k2.get_throttle() == 0.0 and _steer_of(k2) == 0.0,
		"W + A: gaz si viraj la P1, nimic la P2 (P1 %.2f, P2 %.2f)" % [
			k1.get_throttle(), k2.get_throttle()])
	_key(KEY_W, false)
	_key(KEY_A, false)
	_check(k1.get_throttle() == 0.0 and _steer_of(k1) == 0.0, "tastele ridicate: P1 sta")
	_key(KEY_UP, true)
	_key(KEY_RIGHT, true)
	_check(is_equal_approx(k2.get_throttle(), 1.0) and _steer_of(k2) < -0.9
		and k1.get_throttle() == 0.0 and _steer_of(k1) == 0.0,
		"sus + dreapta: gaz si viraj la P2, nimic la P1 (P1 %.2f, P2 %.2f)" % [
			k1.get_throttle(), k2.get_throttle()])
	_key(KEY_UP, false)
	_key(KEY_RIGHT, false)
	_key(KEY_S, true)
	_key(KEY_DOWN, true)
	_check(is_equal_approx(k1.get_throttle(), -1.0) and is_equal_approx(k2.get_throttle(), -1.0),
		"S si jos: fiecare isi franeaza masina")
	_key(KEY_S, false)
	_key(KEY_DOWN, false)

	_key(KEY_SHIFT, true, KEY_LOCATION_LEFT)
	_check(k1.is_drift_pressed() and not k2.is_drift_pressed(),
		"Shift STANG: DRIFT la P1, nu la P2")
	_key(KEY_SHIFT, false, KEY_LOCATION_LEFT)
	_key(KEY_SHIFT, true, KEY_LOCATION_RIGHT)
	_check(k2.is_drift_pressed() and not k1.is_drift_pressed(),
		"Shift DREPT: DRIFT la P2, nu la P1")
	_check(is_equal_approx(k2.get_throttle(), 1.0) and k1.get_throttle() == 0.0,
		"DRIFT implica gaz numai la omul lui")
	_key(KEY_SHIFT, false, KEY_LOCATION_RIGHT)
	_check(not k1.is_drift_pressed() and not k2.is_drift_pressed(), "Shift ridicat: niciun drift")
	_key(KEY_SPACE, true)
	_check(k1.is_turbo_pressed() and not k2.is_turbo_pressed(), "Space: TURBO la P1, nu la P2")
	_key(KEY_SPACE, false)
	_key(KEY_CTRL, true, KEY_LOCATION_RIGHT)
	_check(k2.is_turbo_pressed() and not k1.is_turbo_pressed(),
		"Ctrl DREPT: TURBO la P2, nu la P1")
	_key(KEY_CTRL, false, KEY_LOCATION_RIGHT)
	_key(KEY_CTRL, true, KEY_LOCATION_LEFT)
	_check(not k2.is_turbo_pressed() and not k1.is_turbo_pressed(),
		"Ctrl STANG nu e al nimanui")
	_key(KEY_CTRL, false, KEY_LOCATION_LEFT)

	var r := InputEventKey.new()
	r.physical_keycode = KEY_R
	r.pressed = true
	var back := InputEventKey.new()
	back.physical_keycode = KEY_BACKSPACE
	back.pressed = true
	_check(k1.is_reset_event(r) and not k2.is_reset_event(r)
		and k2.is_reset_event(back) and not k1.is_reset_event(back),
		"RESET: R e al lui P1, Backspace al lui P2")
	# O maneta nu misca oamenii de pe tastatura.
	_axis(0, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_check(k1.get_throttle() == 0.0 and k2.get_throttle() == 0.0,
		"maneta nu misca oamenii de pe tastatura")
	_axis(0, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	k1.free()
	k2.free()


func _check_two_keys() -> void:
	print("-- E. doi oameni pe o tastatura, in cursa")
	var car_a := GameState.selected_car
	var car_b := (car_a + 1) % GameState.CAR_DATA.size()
	GameState.human_seats = [HumanSeat.on_keys(car_a, 0, PlayerController.KEYS_P1),
		HumanSeat.on_keys(car_b, 1, PlayerController.KEYS_P1 if _sabotage == "taste"
			else PlayerController.KEYS_P2)]
	GameState.ai_count = 5
	var race := await _start_race()
	if race.state != race.State.RUNNING or (race.humans as Array).size() != 2:
		_check(false, "cursa cu doi oameni pe tastatura n-a pornit")
		return
	var a: Car = race.humans[0]
	var b: Car = race.humans[1]
	_key(KEY_UP, true)
	await _wait(0.5)
	_check(is_equal_approx(b.throttle_input, 1.0) and a.throttle_input == 0.0,
		"sageata sus: gaz la P2, nu la P1 (P1 %.2f, P2 %.2f)" % [
			a.throttle_input, b.throttle_input])
	_key(KEY_UP, false)
	_key(KEY_W, true)
	await _wait(0.5)
	_check(is_equal_approx(a.throttle_input, 1.0) and b.throttle_input == 0.0,
		"W: gaz la P1, nu la P2 (P1 %.2f, P2 %.2f)" % [a.throttle_input, b.throttle_input])
	_key(KEY_W, false)
	_key(KEY_BACKSPACE, true)
	await get_tree().process_frame
	_key(KEY_BACKSPACE, false)
	await get_tree().process_frame
	_check(b.is_recovering() and not a.is_recovering(), "Backspace: se repune P2, nu P1")
	var guard := 0
	while b.is_recovering() and guard < 600:
		await get_tree().physics_frame
		guard += 1
	_key(KEY_R, true)
	await get_tree().process_frame
	_key(KEY_R, false)
	await get_tree().process_frame
	_check(a.is_recovering() and not b.is_recovering(), "R: se repune P1, nu P2")
	guard = 0
	while a.is_recovering() and guard < 600:
		await get_tree().physics_frame
		guard += 1

	print("-- F. ecarturile fata de castigator")
	if _sabotage == "ecart":
		(race.humans as Array).remove_at(1)
	var progress: Array = race.get("_progress")
	# De data asta castiga P2: referinta ecarturilor nu e primul om.
	progress[1].total = float(GameState.total_laps) - 0.0002
	_key(KEY_UP, true)
	guard = 0
	while not b.finished and guard < 900:
		await get_tree().physics_frame
		guard += 1
	_key(KEY_UP, false)
	await _wait(1.5)
	progress[0].total = float(GameState.total_laps) - 0.0002
	_key(KEY_W, true)
	guard = 0
	while not a.finished and guard < 900:
		await get_tree().physics_frame
		guard += 1
	_key(KEY_W, false)
	await get_tree().physics_frame
	_check(a.finished and b.finished and race.state == race.State.FINISHED,
		"amandoi au trecut linia, P2 primul; cursa s-a incheiat")
	_check(b.race_position == 1 and a.race_position == 2,
		"P2 e castigatorul (locurile: P1 %d, P2 %d)" % [a.race_position, b.race_position])
	var gaps: Array = race.get("_final_gap_ms")
	var estimated: Array = race.get("_final_gap_estimated")
	var wait_ms := roundi((float(progress[0].finish_t) - float(progress[1].finish_t)) * 1000.0)
	_check(gaps.size() == race.cars.size() and int(gaps[1]) == 0 and int(gaps[0]) == wait_ms
		and wait_ms > 1000,
		"castigatorul are ecart 0, P1 are exact intarzierea lui (+%d ms, masurat %d)" % [
			wait_ms, int(gaps[0]) if gaps.size() > 0 else -1])
	var text_a: String = race.call("_gap_text", 0)
	var text_b: String = race.call("_gap_text", 1)
	_check(text_a.begins_with("+") and not text_b.begins_with("+")
		and not text_b.begins_with("-") and text_b != "",
		"pe ecran: castigatorul cu timpul lui (%s), P1 cu plus (%s)" % [text_b, text_a])
	var behind_ok := true
	for slot in range(2, race.cars.size()):
		if slot >= gaps.size() or int(gaps[slot]) < 0 or not bool(estimated[slot]):
			behind_ok = false
	_check(behind_ok, "AI-ul inca pe pista: ecart estimat, niciodata negativ")
	await _drop_race(race)
