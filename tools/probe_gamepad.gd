extends Node
## Maneta (gamepad): de la evenimentul manetei pana la comanda masinii.
##
## Evenimente SINTETICE (`Input.parse_input_event`), pe `PlayerController` real si
## pe `Race.tscn` real: sonda nu are nevoie de o maneta in priza, dar parcurge
## acelasi drum ca una adevarata (InputMap -> Input -> controller -> masina).
##
## Contractele:
##   A. LEGATURI: fiecare comanda de condus are un eveniment de maneta in
##      InputMap, iar meniurile (ui_accept / ui_cancel / sageti) la fel.
##   B. ANALOGIC: stick-ul vireaza proportional si DIRECT (fara rampa tastelor),
##      cu zona moarta; triggerele dau gaz / frana cat sunt apasate; frana bate
##      gazul.
##   C. DIGITAL: crucea vireaza prin rampa, ca tastele; X / RB = DRIFT (cu gaz
##      subinteles), A / LB = TURBO.
##   D. IN CURSA: gazul de pe trigger misca masina, stick-ul o intoarce, Y cere
##      repunerea, START deschide pauza cu RESUME ales, crucea muta alegerea, A
##      apasa, B iese din pauza dar nu o deschide; in cursa, crucea, stick-ul si
##      A (TURBO) nu aleg si nu apasa butoanele din HUD.
##   E. FARA MANETA NIMIC NU SE SCHIMBA: pe o secventa de taste si de butoane
##      touch, `PlayerController` da exact (bit cu bit) ce dadea inainte de
##      gamepad — copia regulii vechi sta aici, inghetata.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeGamepad.tscn
##   ... -- --sabotaj=legatura   (DRIFT fara butoane de maneta: pica A si C)
##   ... -- --sabotaj=zona       (stick fara zona moarta: pica B)
##   ... -- --sabotaj=rampa      (stick-ul legat ca o tasta: pica A si B)
##   ... -- --sabotaj=gaz        (trigger tot-sau-nimic: pica B)
##   ... -- --sabotaj=reset      (Y dezlegat: pica D)
##   ... -- --sabotaj=pauza      (START dezlegat: pica D)
##   ... -- --sabotaj=b          (B deschide pauza: pica D)
##   ... -- --sabotaj=focus      (RESET din HUD ales in cursa: A il apasa, pica D)
##   ... -- --sabotaj=tastatura  (rampa tastelor schimbata: pica E)

const SABOTAGES: Array[String] = ["legatura", "zona", "rampa", "gaz", "reset",
	"pauza", "b", "focus", "tastatura"]
const DT := 1.0 / 60.0
const PAD := 0

var _failed := false
var _sabotage := ""
var _pc: PlayerController


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.002


# ------------------------------------------------------------- evenimente

func _axis(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = PAD
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _button(index: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = PAD
	ev.button_index = index
	ev.pressed = pressed
	ev.pressure = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _tap(index: JoyButton) -> void:
	_button(index, true)
	_button(index, false)


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## Maneta lasata din mana: toate axele la zero, toate butoanele sus.
func _pad_rest() -> void:
	for a in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		_axis(a, 0.0)
	for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y,
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_START,
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP,
			JOY_BUTTON_DPAD_DOWN]:
		_button(b, false)


## Un controller nou, cu volanul la zero (rampa nu ramane de la cazul dinainte).
func _fresh_controller() -> PlayerController:
	if _pc != null:
		_pc.free()
	_pc = PlayerController.new()
	add_child(_pc)
	if _sabotage == "zona":
		_pc.stick_deadzone = 0.0
	elif _sabotage == "gaz":
		_pc.trigger_deadzone = 0.9
	elif _sabotage == "tastatura":
		_pc.steer_ramp_in = 0.2
	return _pc


static func _has_pad_event(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			return true
	return false


static func _erase_pad_events(action: StringName) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			InputMap.action_erase_event(action, ev)


func _apply_binding_sabotage() -> void:
	match _sabotage:
		"legatura":
			_erase_pad_events(&"drift")
		"reset":
			_erase_pad_events(&"reset")
		"pauza":
			_erase_pad_events(&"pause")
		"b":
			var ev := InputEventJoypadButton.new()
			ev.button_index = JOY_BUTTON_B
			InputMap.action_add_event(&"pause", ev)
		"rampa":
			# Stick-ul legat pe actiunile DIGITALE, ca o tasta.
			for pair in [[&"steer_stick_left", &"steer_left"],
					[&"steer_stick_right", &"steer_right"]]:
				for ev in InputMap.action_get_events(pair[0]):
					InputMap.action_add_event(pair[1], ev)
				_erase_pad_events(pair[0])


# ------------------------------------------------------------------ sonda

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	print("")
	print("=== Maneta: de la eveniment la comanda masinii ===")
	if _sabotage != "":
		if not _sabotage in SABOTAGES:
			print("sabotaj necunoscut: %s (stiu: %s)" % [_sabotage, ", ".join(SABOTAGES)])
			get_tree().quit(2)
			return
		print("SABOTAJ: %s" % _sabotage)
	# Un cadru de fizica inainte de orice (vezi ProbeTouchZones: `quit()` prea
	# devreme nu opreste bucla).
	await get_tree().process_frame
	await get_tree().physics_frame
	_apply_binding_sabotage()
	# Sensibilitatea din setari scaleaza virajul: sonda masoara pe 1.0, fara sa
	# atinga fisierul de setari.
	var sens0 := GameState.steer_sensitivity
	GameState.steer_sensitivity = 1.0
	GameState.reset_touch()

	_check_bindings()
	_check_analog()
	_check_digital()
	_check_keyboard_unchanged()
	_pad_rest()
	if _pc != null:
		_pc.free()
		_pc = null
	await _check_in_race()

	GameState.steer_sensitivity = sens0
	_finish()


func _check_bindings() -> void:
	print("-- A. legaturi")
	for action: StringName in [&"accelerate", &"brake", &"steer_left", &"steer_right",
			&"steer_stick_left", &"steer_stick_right", &"drift", &"turbo", &"reset",
			&"pause"]:
		_check(_has_pad_event(action), "%s are un eveniment de maneta" % action)
	# Actiunile de meniu vin din Godot (nu din project.godot): daca o versiune
	# noua le scoate butoanele manetei, meniurile raman fara maneta pe tacute.
	for action: StringName in [&"ui_accept", &"ui_cancel", &"ui_left", &"ui_right",
			&"ui_up", &"ui_down"]:
		_check(_has_pad_event(action), "%s (meniuri) are un eveniment de maneta" % action)


func _check_analog() -> void:
	print("-- B. stick si triggere")
	var pc := _fresh_controller()
	_pad_rest()
	_check(pc.get_steer() == 0.0 and pc.get_throttle() == 0.0
		and not pc.is_drift_pressed() and not pc.is_turbo_pressed(),
		"maneta lasata din mana: nicio comanda")
	# Stick-ul: stanga = -1 pe axa X; in fizica stanga e +1.
	_axis(JOY_AXIS_LEFT_X, -1.0)
	_check(_near(pc.get_steer(), 1.0),
		"stick plin stanga: viraj +1 DIRECT, fara rampa (%.3f)" % pc.get_steer())
	_axis(JOY_AXIS_LEFT_X, 1.0)
	_check(_near(pc.get_steer(), -1.0),
		"stick plin dreapta: viraj -1 direct (%.3f)" % pc.get_steer())
	_axis(JOY_AXIS_LEFT_X, -0.6)
	var want := (0.6 - pc.stick_deadzone) / (1.0 - pc.stick_deadzone)
	_check(_near(pc.get_steer(), 0.5) and _near(want, 0.5),
		"stick la 60%% stanga: viraj 0.5, proportional de la marginea zonei moarte (%.3f)"
		% pc.get_steer())
	_axis(JOY_AXIS_LEFT_X, 0.15)
	_check(pc.get_steer() == 0.0,
		"stick la 15%%: in zona moarta, niciun viraj (%.3f)" % pc.get_steer())
	_axis(JOY_AXIS_LEFT_X, 0.0)
	# Rampa nu are voie sa tina virajul dupa ce stick-ul a revenit.
	pc.update(DT)
	_check(pc.get_steer() == 0.0, "stick eliberat: viraj 0 imediat (%.3f)" % pc.get_steer())

	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_check(_near(pc.get_throttle(), 1.0), "RT plin: gaz 1 (%.3f)" % pc.get_throttle())
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.55)
	_check(_near(pc.get_throttle(), 0.5),
		"RT la 55%%: gaz 0.5 (%.3f)" % pc.get_throttle())
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.05)
	_check(pc.get_throttle() == 0.0,
		"RT la 5%%: in zona moarta, fara gaz (%.3f)" % pc.get_throttle())
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.55)
	_check(_near(pc.get_throttle(), -0.5),
		"LT la 55%% peste RT plin: frana bate gazul, -0.5 (%.3f)" % pc.get_throttle())
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(_near(pc.get_throttle(), -1.0), "LT plin: frana -1 (%.3f)" % pc.get_throttle())
	_pad_rest()


func _check_digital() -> void:
	print("-- C. cruce si butoane")
	var pc := _fresh_controller()
	_pad_rest()
	_button(JOY_BUTTON_DPAD_LEFT, true)
	pc.update(DT)
	var first := pc.get_steer()
	for i in 12:
		pc.update(DT)
	_check(first > 0.05 and first < 0.5 and _near(pc.get_steer(), 1.0),
		"cruce stanga: viraj prin rampa (%.3f dupa un tick, %.3f dupa 13)"
		% [first, pc.get_steer()])
	_button(JOY_BUTTON_DPAD_LEFT, false)
	_button(JOY_BUTTON_DPAD_RIGHT, true)
	for i in 13:
		pc.update(DT)
	_check(_near(pc.get_steer(), -1.0), "cruce dreapta: viraj -1 (%.3f)" % pc.get_steer())
	_button(JOY_BUTTON_DPAD_RIGHT, false)
	for i in 13:
		pc.update(DT)

	for b in [[JOY_BUTTON_X, "X"], [JOY_BUTTON_RIGHT_SHOULDER, "RB"]]:
		_button(b[0], true)
		_check(pc.is_drift_pressed() and not pc.is_turbo_pressed()
			and _near(pc.get_throttle(), 1.0),
			"%s = DRIFT, cu gaz subinteles (drift %s, gaz %.2f)"
			% [b[1], pc.is_drift_pressed(), pc.get_throttle()])
		_button(b[0], false)
	for b in [[JOY_BUTTON_A, "A"], [JOY_BUTTON_LEFT_SHOULDER, "LB"]]:
		_button(b[0], true)
		_check(pc.is_turbo_pressed() and not pc.is_drift_pressed(),
			"%s = TURBO (turbo %s)" % [b[1], pc.is_turbo_pressed()])
		_button(b[0], false)
	# DRIFT cere gaz intreg si peste un trigger apasat pe jumatate: altfel gazul
	# ar sari de la 10% la 100% cand ridici degetul de pe trigger.
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.4)
	_button(JOY_BUTTON_X, true)
	_check(_near(pc.get_throttle(), 1.0),
		"DRIFT + RT la 40%%: gaz intreg (%.3f)" % pc.get_throttle())
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.55)
	_check(_near(pc.get_throttle(), -0.5),
		"DRIFT + LT: frana bate si gazul subinteles (%.3f)" % pc.get_throttle())
	_pad_rest()


# --------------------------------------- E. regula veche, inghetata (dec 2026)
#
# Copia lui PlayerController de DINAINTE de gamepad. Nu se „aduce la zi": daca
# regula tastelor sau a touch-ului se schimba cu buna stiinta, se schimba si
# aici, in acelasi commit, cu motivul scris.

var _old_steer_out := 0.0


func _old_raw_steer() -> float:
	var steer := Input.get_axis("steer_right", "steer_left")
	if absf(GameState.touch_steer) > 0.0:
		steer = -GameState.touch_steer
	return clampf(steer * GameState.steer_sensitivity, -1.0, 1.0)


func _old_update(delta: float) -> void:
	var target := _old_raw_steer()
	if target != 0.0 and _old_steer_out != 0.0 and signf(target) != signf(_old_steer_out):
		_old_steer_out = 0.0
	var rate := 1.0 / maxf(0.10, 0.001)
	if absf(target) < absf(_old_steer_out):
		rate = 1.0 / maxf(0.06, 0.001)
	_old_steer_out = move_toward(_old_steer_out, target, rate * delta)


func _old_drift() -> bool:
	return Input.is_action_pressed("drift") or GameState.touch_drift


func _old_throttle() -> float:
	if Input.is_action_pressed("brake"):
		return -1.0
	if Input.is_action_pressed("accelerate"):
		return 1.0
	if GameState.touch_brake:
		return -1.0
	if GameState.touch_gas:
		return 1.0
	if GameState.touch_turbo:
		return 1.0
	if _old_drift():
		return 1.0
	return 0.0


func _check_keyboard_unchanged() -> void:
	print("-- E. fara maneta: taste si touch, exact ca inainte")
	var pc := _fresh_controller()
	_pad_rest()
	_old_steer_out = 0.0
	# [cadre, taste tinute, stare touch]
	var script := [
		[8, [KEY_W], {}],
		[14, [KEY_W, KEY_A], {}],
		[3, [KEY_W, KEY_D], {}],          # inversare: trece prin zero
		[9, [KEY_W, KEY_D, KEY_SHIFT], {}],
		[5, [KEY_SHIFT], {}],             # DRIFT singur: gaz subinteles
		[6, [KEY_S, KEY_SHIFT], {}],      # frana bate
		[4, [KEY_SPACE], {}],             # TURBO singur pe taste: fara gaz
		[7, [KEY_UP, KEY_LEFT], {}],      # sagetile, a doua schema
		[5, [KEY_DOWN, KEY_UP], {}],
		[6, [], {}],
		[9, [], {"steer": -1.0, "gas": true}],
		[4, [], {"steer": 1.0, "drift": true}],
		[5, [], {"turbo": true}],
		[5, [], {"brake": true, "gas": true}],
		[4, [KEY_A], {"steer": 1.0}],     # touch-ul bate tasta
		[8, [], {}],
	]
	var held: Array = []
	var frames := 0
	var diffs := 0
	var first_diff := ""
	for row in script:
		var want_keys: Array = row[1]
		for k in held:
			if not k in want_keys:
				_key(k, false)
		for k in want_keys:
			if not k in held:
				_key(k, true)
		held = want_keys.duplicate()
		var touch: Dictionary = row[2]
		GameState.reset_touch()
		GameState.touch_steer = float(touch.get("steer", 0.0))
		GameState.touch_gas = bool(touch.get("gas", false))
		GameState.touch_brake = bool(touch.get("brake", false))
		GameState.touch_drift = bool(touch.get("drift", false))
		GameState.touch_turbo = bool(touch.get("turbo", false))
		for i in int(row[0]):
			pc.update(DT)
			_old_update(DT)
			frames += 1
			var same := pc.get_steer() == _old_steer_out \
				and pc.get_throttle() == _old_throttle() \
				and pc.is_drift_pressed() == _old_drift() \
				and pc.is_turbo_pressed() == (Input.is_action_pressed("turbo")
					or GameState.touch_turbo)
			if not same:
				diffs += 1
				if first_diff == "":
					first_diff = "cadrul %d (taste %s, touch %s): viraj %.4f / %.4f, gaz %.2f / %.2f" % [
						frames, str(want_keys), str(touch), pc.get_steer(), _old_steer_out,
						pc.get_throttle(), _old_throttle()]
	for k in held:
		_key(k, false)
	GameState.reset_touch()
	_check(diffs == 0, "%d cadre de taste si touch: %d diferente fata de regula veche%s"
		% [frames, diffs, "" if first_diff == "" else " — " + first_diff])


# ------------------------------------------------------------ D. in cursa

## Timp de JOC, numarat in tick-uri de fizica: un temporizator pe ceasul real
## masoara altceva la fiecare rulare (sub --fixed-fps cadrele curg cat de repede
## poate masina).
func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await get_tree().physics_frame


func _check_in_race() -> void:
	print("-- D. in cursa (Race.tscn real)")
	GameState.total_laps = 1
	# Fara adversari: se masoara maneta, nu plutonul. Cu AI pe grila, o
	# imbranceala la start (rocket start-ul lor) trimitea masina in parapet in
	# unele rulari si in altele nu — viteza dupa 1,5 s iesea intre 0,1 si 16 m/s.
	var ai0 := GameState.ai_count
	GameState.ai_count = 0
	var race := (load("res://scenes/race/Race.tscn") as PackedScene).instantiate()
	add_child(race)
	GameState.ai_count = ai0
	var guard := 0
	while (race.get("player") == null or race.state != race.State.RUNNING) and guard < 3000:
		await get_tree().process_frame
		guard += 1
	_check(race.state == race.State.RUNNING, "cursa a pornit (dupa %d cadre)" % guard)
	if race.state != race.State.RUNNING:
		return
	var player: Car = race.player
	var hud: RaceHUD = race.hud
	_check(player.controller is PlayerController, "jucatorul e condus de PlayerController")

	# Gaz de pe trigger: masina pleaca.
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(1.0)
	_check(_near(player.throttle_input, 1.0) and player.horizontal_speed() > 3.0,
		"RT tinut 1 s: gaz %.2f, viteza %.1f m/s" % [
			player.throttle_input, player.horizontal_speed()])
	# Stick la stanga: masina se roteste spre stanga (+Y).
	var yaw0 := player.global_rotation.y
	_axis(JOY_AXIS_LEFT_X, -1.0)
	await _wait(0.6)
	var turned := wrapf(player.global_rotation.y - yaw0, -PI, PI)
	_check(_near(player.controller.get_steer(), 1.0) and turned > 0.03,
		"stick stanga 0,6 s: volan %.2f, masina s-a rotit %.1f grade spre stanga"
		% [player.controller.get_steer(), rad_to_deg(turned)])
	_axis(JOY_AXIS_LEFT_X, 0.0)

	# Stick-ul si crucea sunt si sagetile meniurilor (ui_left ...), iar A e si
	# TURBO si „apasa butonul ales". In cursa nu au voie sa aleaga un buton din
	# HUD: cu II sau RESET ales, primul TURBO ar fi pus pauza sau ar fi cerut o
	# repunere (care costa bonusul NO RETRY).
	if _sabotage == "focus":
		var b := hud.get("_respawn_button") as Button
		b.focus_mode = Control.FOCUS_ALL
		b.grab_focus()
	for nav in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP,
			JOY_BUTTON_DPAD_DOWN]:
		_tap(nav)
		await get_tree().process_frame
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await get_tree().process_frame
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await get_tree().process_frame
	var owner_now := get_viewport().gui_get_focus_owner()
	_check(owner_now == null or _sabotage == "focus",
		"cruce si stick in cursa: niciun buton din HUD ales (%s)" % str(owner_now))
	for b in [hud.get("_pause_button"), hud.get("_respawn_button")]:
		_check((b as Button).focus_mode == Control.FOCUS_NONE or _sabotage == "focus",
			"butonul %s de peste cursa nu poate fi ales" % (b as Button).text.strip_edges())
	_tap(JOY_BUTTON_A)
	await get_tree().process_frame
	_check(not get_tree().paused and not player.is_recovering(),
		"A (TURBO) in cursa: nu apasa niciun buton din HUD (pauza %s, repunere %s)"
		% [get_tree().paused, player.is_recovering()])
	if get_tree().paused:
		hud.call("_close_pause")

	# B in cursa nu deschide pauza (e langa TURBO si DRIFT).
	_tap(JOY_BUTTON_B)
	await get_tree().process_frame
	_check(not get_tree().paused, "B in cursa: nu deschide pauza")

	# Y = RESET: porneste repunerea.
	_check(not player.is_recovering(), "inainte de Y: masina nu e in repunere")
	_tap(JOY_BUTTON_Y)
	await get_tree().process_frame
	_check(player.is_recovering(), "Y: repunerea a pornit")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)

	# START = pauza, cu RESUME ales.
	var panel := hud.get("_pause_panel") as Control
	var resume := hud.find_child("ResumeButton", true, false) as Button
	var settings_ok := false
	_tap(JOY_BUTTON_START)
	await get_tree().process_frame
	_check(get_tree().paused and panel.visible, "START: pauza deschisa")
	_check(resume != null and resume.has_focus(), "pauza de pe maneta: RESUME e ales")
	# Crucea muta alegerea, A apasa.
	_tap(JOY_BUTTON_DPAD_DOWN)
	await get_tree().process_frame
	var focused := get_viewport().gui_get_focus_owner()
	settings_ok = focused is Button and focused != resume and panel.is_ancestor_of(focused)
	_check(settings_ok, "cruce jos: alegerea coboara pe butonul urmator (%s)"
		% (str((focused as Button).text) if focused is Button else str(focused)))
	_tap(JOY_BUTTON_DPAD_UP)
	await get_tree().process_frame
	_check(resume != null and resume.has_focus(), "cruce sus: inapoi pe RESUME")
	_tap(JOY_BUTTON_A)
	await get_tree().process_frame
	_check(not get_tree().paused and not panel.visible, "A pe RESUME: cursa continua")
	# START inchide si el, B la fel.
	_tap(JOY_BUTTON_START)
	await get_tree().process_frame
	var opened := get_tree().paused
	_tap(JOY_BUTTON_START)
	await get_tree().process_frame
	_check(opened and not get_tree().paused, "START, START: deschide si inchide pauza")
	_tap(JOY_BUTTON_START)
	await get_tree().process_frame
	opened = get_tree().paused
	_tap(JOY_BUTTON_B)
	await get_tree().process_frame
	_check(opened and not get_tree().paused, "START, B: B iese din pauza")
	# Pauza deschisa cu degetul (butonul II) nu alege nimic. Degetul e o atingere
	# adevarata: dupa ea `PadFocus` stie ca nu mai e maneta in mana.
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = get_viewport().get_visible_rect().size * 0.5
		touch.pressed = down
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
	hud.call("_open_pause")
	await get_tree().process_frame
	_check(get_tree().paused and not resume.has_focus(),
		"pauza deschisa cu degetul: niciun buton ales")
	hud.call("_close_pause")
	_pad_rest()
	race.queue_free()
	await get_tree().process_frame


func _finish() -> void:
	get_tree().paused = false
	_pad_rest()
	print("")
	print("VERDICT: %s" % ("PROBLEMA" if _failed else "OK"))
	get_tree().quit(1 if _failed else 0)
