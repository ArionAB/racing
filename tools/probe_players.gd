extends Node
## Garda alegerii PLAYERS 1 / 2 din QUICK RACE (split-screen, pasul 5, inceputul).
##
## Contractele:
##   A. UN OM = CA INAINTE: cu PLAYERS 1 (implicit) cursa rapida nu primeste
##      niciun loc, deci omul conduce de oriunde (orice tasta, orice maneta,
##      touch-ul), cu masina si soferul din garaj.
##   B. DOI OAMENI, FIECARE PE A LUI: P1 pe WASD cu masina si soferul din garaj,
##      P2 pe sageti cu ALTA masina, deschisa (nu una cu lacat din cariera), si
##      alt sofer; fara manete conectate niciunul nu asculta de „orice maneta"
##      (altfel o maneta le-ar conduce pe amandoua).
##   C. ALEGEREA E PE ECRAN: QUICK RACE real are PLAYERS cu 1 si 2, 1 ales la
##      deschidere; atingerea lui 2 il alege (unul singur apasat) si ajunge in
##      `GameState.quick_race_players`, iar 1 il intoarce.
##   D. CURSA II IA: `Race._human_seats` intoarce cele doua locuri in cursa
##      rapida, si unul singur in cupa (ecranul impartit e doar in QUICK RACE).
##
## Rulare:
##   godot --headless --fixed-fps 60 --path . res://tools/ProbePlayers.tscn
##   ... -- --sabotaj=solo     (PLAYERS 1 da totusi doua locuri: pica A)
##   ... -- --sabotaj=aceeasi  (P2 primeste masina lui P1: pica B)
##   ... -- --sabotaj=fara     (QUICK RACE fara PLAYERS: pica C)
##   ... -- --sabotaj=cupa     (cupa ia si ea locurile: pica D)

const SABOTAGES: Array[String] = ["solo", "aceeasi", "fara", "cupa"]
const RACE_SCRIPT := preload("res://scenes/race/race.gd")

var _failed := false
var _sabotage := ""


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	print("")
	print("=== PLAYERS 1 / 2 in QUICK RACE ===")
	if _sabotage != "":
		if not _sabotage in SABOTAGES:
			print("sabotaj necunoscut: %s (stiu: %s)" % [_sabotage, ", ".join(SABOTAGES)])
			get_tree().quit(2)
			return
		print("SABOTAJ: %s" % _sabotage)
	await get_tree().process_frame
	var players0 := GameState.quick_race_players
	GameState.human_seats.clear()
	GameState.debug_split = ""

	_check_solo()
	_check_two()
	await _check_panel()
	_check_race()

	GameState.quick_race_players = players0
	GameState.human_seats.clear()
	print("")
	print("VERDICT: %s" % ("PROBLEMA" if _failed else "OK"))
	get_tree().quit(1 if _failed else 0)


func _check_solo() -> void:
	print("-- A. un om")
	_check(GameState.quick_race_players == 1 or "--splitscreen" in OS.get_cmdline_user_args(),
		"la pornire PLAYERS e 1 (%d)" % GameState.quick_race_players)
	var seats := GameState.quick_race_seats(2 if _sabotage == "solo" else 1)
	_check(seats.is_empty(), "PLAYERS 1: niciun loc, omul conduce de oriunde (%d locuri)"
		% seats.size())


func _check_two() -> void:
	print("-- B. doi oameni")
	var seats := GameState.quick_race_seats(2)
	_check(seats.size() == 2, "PLAYERS 2: doua locuri (%d)" % seats.size())
	if seats.size() != 2:
		return
	var p1 := seats[0]
	var p2 := seats[1]
	if _sabotage == "aceeasi":
		p2.car = p1.car
	_check(p1.car == GameState.selected_car and p1.driver == GameState.selected_driver,
		"P1: masina si soferul din garaj")
	_check(p1.keyboard and p1.keys == PlayerController.KEYS_P1, "P1: WASD")
	_check(p2.keyboard and p2.keys == PlayerController.KEYS_P2, "P2: sagetile")
	_check(p2.car != p1.car, "P2: alta masina decat P1 (%d vs %d)" % [p2.car, p1.car])
	var car_id := (GameState.CAR_DATA[p2.car] as CarData).id
	_check(Career.is_car_unlocked(car_id), "P2: masina lui e deschisa (%s)" % car_id)
	_check(p2.driver != p1.driver, "P2: alt sofer")
	var pads := Input.get_connected_joypads()
	for i in 2:
		var expected := pads[i] if pads.size() > i else PlayerController.NO_PAD
		_check(seats[i].pad == expected and seats[i].pad != PlayerController.ANY_PAD,
			"P%d: maneta lui sau niciuna, nu „oricare\" (%d)" % [i + 1, seats[i].pad])
	_check(not p1.touch and not p2.touch, "fara butoanele de pe ecran (PC)")


func _check_panel() -> void:
	print("-- C. alegerea pe ecran")
	GameState.quick_race_players = 1
	var panel := TrackSelectPanel.new()
	add_child(panel)
	await get_tree().process_frame
	var sel: PlayersSelector = null if _sabotage == "fara" else panel.players
	_check(sel != null and sel.is_inside_tree(), "QUICK RACE are PLAYERS")
	if sel == null:
		panel.queue_free()
		return
	_check(sel.buttons.size() == 2 and sel.buttons[0].text == "1"
		and sel.buttons[1].text == "2", "doua trepte: 1 si 2")
	_check(sel.buttons[0].button_pressed and not sel.buttons[1].button_pressed,
		"la deschidere e ales 1")
	_check(panel.find_child("Stamp", true, false) == null,
		"pe PC PLAYERS ia locul stampilei")
	sel.buttons[1].pressed.emit()
	await get_tree().process_frame
	_check(GameState.quick_race_players == 2, "atingerea lui 2 il alege (%d)"
		% GameState.quick_race_players)
	_check(sel.buttons[1].button_pressed and not sel.buttons[0].button_pressed,
		"un singur buton apasat: 2")
	sel.buttons[0].pressed.emit()
	await get_tree().process_frame
	_check(GameState.quick_race_players == 1, "1 il intoarce la un om")
	panel.queue_free()
	await get_tree().process_frame


func _check_race() -> void:
	print("-- D. cursa ii ia")
	var race: Node = RACE_SCRIPT.new()
	GameState.human_seats = GameState.quick_race_seats(2)
	var seats: Array = race.call("_human_seats")
	_check(seats.size() == 2, "cursa rapida: doi oameni (%d)" % seats.size())
	var champ0 := GameState.champ_active
	# Sabotajul: cupa „uita" ca e cupa, deci locurile trec.
	GameState.champ_active = _sabotage != "cupa"
	seats = race.call("_human_seats")
	GameState.champ_active = champ0
	_check(seats.size() == 1, "in cupa: un singur om (%d)" % seats.size())
	GameState.human_seats.clear()
	race.free()
