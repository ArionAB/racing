extends Node
## Pauza: RESTART si MENU cer confirmare (dec 2026, cererea dezvoltatorului:
## „sa nu iesim din greseala"). O atingere scapata pe ele arunca toata cursa.
##
## Contractele, pe `RaceHUD` real (montat ca in `Race`, fara pista):
##   A. tap pe RESTART / MENU nu emite nimic: pauza arata intrebarea potrivita
##      (RESTART RACE? / QUIT TO MENU?), cursa ramane oprita;
##   B. CANCEL si ESC pe intrebare te intorc la lista din pauza, nu in cursa,
##      fara niciun semnal;
##   C. „da" emite semnalul cerut o singura data si porneste iar timpul;
##   D. o pauza redeschisa incepe pe lista, nu pe o intrebare ramasa deschisa.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbePauseConfirm.tscn
##   ... -- --sabotaj=direct   (RESTART emite direct, ca inainte: trebuie sa pice A)
##   ... -- --sabotaj=esc      (ESC pe intrebare inchide pauza: trebuie sa pice B)

var _failed := false
var _sabotage := ""
var _restarts := 0
var _menus := 0


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	print("")
	print("=== Pauza: confirmare la RESTART / MENU ===")
	var hud := RaceHUD.new()
	add_child(hud)
	await get_tree().process_frame
	hud.restart_requested.connect(func() -> void: _restarts += 1)
	hud.menu_requested.connect(func() -> void: _menus += 1)
	var restart := hud.find_child("RestartButton", true, false) as Button
	var menu := hud.find_child("MenuButton", true, false) as Button
	var yes := hud.find_child("ConfirmYes", true, false) as Button
	var cancel := hud.find_child("ConfirmCancel", true, false) as Button
	var title := hud.find_child("ConfirmTitle", true, false) as Label
	var list := hud.find_child("PauseList", true, false) as Control
	_check(restart != null and menu != null and yes != null and cancel != null
		and title != null and list != null, "pauza are RESTART, MENU si intrebarea")
	if _failed:
		_finish()
		return
	if _sabotage == "direct":
		restart.pressed.connect(hud.restart_requested.emit)

	print("-- A. tap pe RESTART / MENU")
	hud.call("_open_pause")
	restart.pressed.emit()
	_check(_restarts == 0, "RESTART nu reporneste direct (restart: %d)" % _restarts)
	_check(hud.is_confirming_exit() and title.text == "RESTART RACE?" and not list.visible,
		"apare intrebarea RESTART RACE? in locul listei")
	_check(get_tree().paused, "cursa ramane oprita pe intrebare")

	print("-- B. CANCEL / ESC")
	cancel.pressed.emit()
	_check(not hud.is_confirming_exit() and list.visible and get_tree().paused
		and _restarts == 0, "CANCEL: inapoi la lista din pauza, cursa tot oprita")
	menu.pressed.emit()
	_check(_menus == 0 and hud.is_confirming_exit() and title.text == "QUIT TO MENU?",
		"MENU: intrebarea QUIT TO MENU?, fara iesire")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	if _sabotage == "esc":
		hud.call("_close_pause")
	else:
		hud.call("_unhandled_input", esc)
	_check(not hud.is_confirming_exit() and list.visible and get_tree().paused
		and (hud.get("_pause_panel") as Control).visible and _menus == 0,
		"ESC pe intrebare: inapoi la lista, nu in cursa")

	print("-- C. da")
	menu.pressed.emit()
	yes.pressed.emit()
	_check(_menus == 1 and not get_tree().paused, "da la MENU: menu_requested o data, timpul porneste")
	hud.call("_open_pause")
	restart.pressed.emit()
	yes.pressed.emit()
	_check(_restarts == 1 and not get_tree().paused,
		"da la RESTART: restart_requested o data, timpul porneste")

	print("-- D. redeschiderea")
	hud.call("_open_pause")
	menu.pressed.emit()
	hud.call("_close_pause")
	hud.call("_open_pause")
	_check(not hud.is_confirming_exit() and list.visible,
		"pauza redeschisa incepe pe lista, nu pe intrebarea de data trecuta")
	hud.call("_close_pause")
	_finish()


func _finish() -> void:
	get_tree().paused = false
	print("")
	print("VERDICT: %s" % ("PROBLEMA" if _failed else "OK"))
	get_tree().quit(1 if _failed else 0)
