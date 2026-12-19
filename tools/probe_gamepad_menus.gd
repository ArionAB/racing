extends Node
## Meniurile cu maneta: fiecare ecran, parcurs NUMAI cu evenimente de maneta
## (cruce, A, B), pe meniul real.
##
## Contractele:
##   A. CU DEGETUL NIMIC NU SE SCHIMBA: pana la prima sageata, meniul principal,
##      garajul si setarile nu au niciun buton ales.
##   B. MENIUL PRINCIPAL: prima apasare pe cruce doar ALEGE butonul implicit (nu
##      il apasa, nu sare peste el); crucea ajunge la toate butoanele; A deschide
##      panoul; B se intoarce, cu alegerea pe butonul de pe care ai plecat.
##   C. FIECARE PANOU: la deschidere are un buton ales, cu chenarul vizibil; tot
##      ce se poate apasa se poate si ALEGE (in afara de inapoi / inchide, care
##      au B) si se AJUNGE la el cu crucea, de la butonul implicit.
##   D. GARAJ: cartonasul ales urca masina in vitrina, iar A pe el o selecteaza
##      (cea cu lacat nu); foaia CHOOSE DRIVER e modala (crucea nu coboara in
##      garaj), B inchide doar foaia, A pe un portret alege soferul, iar
##      alegerea revine pe numele soferului.
##   E. INVITATIA la tur e modala: PLAY ales, meniul de dedesubt de neatins.
##   F. SETARI: un slider se regleaza cu stanga / dreapta.
##   G. REZULTATE: cat butoanele sunt surde (0,8 s), A nu apasa nimic; dupa, A
##      apasa butonul principal o singura data.
##   H. PAUZA: SETTINGS si inapoi cu B, cu alegerea iar pe RESUME.
##   I. TURUL GHIDAT: dupa un buton de maneta, indiciile numesc butoanele ei
##      (pe numele familiei: X pe Xbox e SQUARE pe PlayStation), nu tastele.
##
##   godot --headless --path . res://tools/ProbeGamepadMenus.tscn
##   ... -- --sabotaj=deget     (ecranele isi aleg un buton si pe touch: pica A)
##   ... -- --sabotaj=implicit  (niciun buton implicit: pica B si C)
##   ... -- --sabotaj=nivel     (treptele de nivel de neales: pica C)
##   ... -- --sabotaj=inel      (chenarul stins din garaj incolo: pica C, D, G)
##   ... -- --sabotaj=capcana   (foaia de soferi nu mai e modala: pica D)
##   ... -- --sabotaj=surd      (rezultatele asculta de la inceput: pica G)
##   ... -- --sabotaj=indicii   (turul ramane pe taste: pica I)

const ProbeTmp := preload("res://tools/probe_tmp.gd")
const SABOTAGES: Array[String] = ["deget", "implicit", "nivel", "inel", "capcana", "surd",
	"indicii"]
const PAD := 0
const SIDES := [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]
const SIDE_BUTTON := {
	SIDE_LEFT: JOY_BUTTON_DPAD_LEFT, SIDE_TOP: JOY_BUTTON_DPAD_UP,
	SIDE_RIGHT: JOY_BUTTON_DPAD_RIGHT, SIDE_BOTTOM: JOY_BUTTON_DPAD_DOWN,
}
## Butoanele care raman de neales cu buna stiinta: inapoi / inchide au B (Esc).
const POINTER_ONLY: Array[String] = ["BackButton"]

var _failed := false
var _sabotage := ""
var _tmp_dir := ""
var _real_settings_path := ""
var _real_career_path := ""


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


# ------------------------------------------------------------- evenimente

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
	await _frames(2)


func _touch_somewhere() -> void:
	# O atingere intr-un colt gol: jocul trece inapoi pe „deget".
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = Vector2(3, 3)
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _owner() -> Control:
	return get_viewport().gui_get_focus_owner()


static func _name_of(c: Control) -> String:
	if c == null:
		return "NIMIC"
	var text := ""
	if c is Button:
		text = (c as Button).text.replace("\n", " ")
	return "%s%s" % [c.name, "" if text == "" else " „%s\"" % text]


# -------------------------------------------------------- graful alegerii

## Tot ce se poate apasa sub `root` si se vede acum.
func _pressables(root: Node, out: Array[Control]) -> void:
	for child in root.get_children():
		var c := child as Control
		if c != null:
			if not c.is_visible_in_tree():
				continue
			if c is BaseButton or c is Range:
				out.append(c)
		_pressables(child, out)


## Unde ajunge crucea pornind din `from`: {control: [laturi pana la el]}.
func _reachable(from: Control) -> Dictionary:
	var paths := {from: []}
	var queue: Array[Control] = [from]
	while not queue.is_empty():
		var c: Control = queue.pop_front()
		for side in SIDES:
			var next := c.find_valid_focus_neighbor(side)
			if next != null and not paths.has(next):
				paths[next] = (paths[c] as Array) + [side]
				queue.append(next)
	return paths


## Merge cu crucea, pe evenimente adevarate, pana la `target`.
func _go(target: Control) -> bool:
	var from := _owner()
	if from == null:
		return false
	if from == target:
		return true
	var paths := _reachable(from)
	if not paths.has(target):
		return false
	for side: int in paths[target]:
		await _tap(SIDE_BUTTON[side])
	return _owner() == target


## Chenarul desenat de PadFocus e in jurul butonului ales: centrat pe el si
## cel putin cat partea lui care se vede.
func _ring_visible(c: Control) -> bool:
	if c == null or not c.has_focus(true):
		return false
	var ring := PadFocus.ring_rect_on(c)
	if ring.size.x <= 0.0 or ring.size.y <= 0.0:
		return false
	var body := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	var screen := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	if not ring.intersects(screen):
		return false
	# Taiat de o lista derulanta, chenarul e mai mic decat butonul, dar tot in el.
	return body.grow(PadFocus.RING_GROW + 0.5).encloses(ring) \
		and ring.get_area() >= minf(body.get_area(), 32.0 * 32.0)


## Contractul C pe un ecran: buton ales cu chenar, totul de ales si de ajuns.
func _check_screen(title: String, root: Control) -> void:
	var start := _owner()
	_check(start != null and root.is_ancestor_of(start),
		"%s: la deschidere e ales un buton al lui (%s)" % [title, _name_of(start)])
	if start == null or not root.is_ancestor_of(start):
		return
	_check(_ring_visible(start), "%s: chenarul alegerii se vede" % title)
	var all: Array[Control] = []
	_pressables(root, all)
	var paths := _reachable(start)
	var deaf: Array[String] = []
	var lost: Array[String] = []
	for c in all:
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		if c.get_focus_mode_with_override() == Control.FOCUS_NONE:
			if not String(c.name) in POINTER_ONLY:
				deaf.append(_name_of(c))
			continue
		if not paths.has(c):
			lost.append(_name_of(c))
	_check(deaf.is_empty(), "%s: tot ce se apasa se poate alege%s" % [title,
		"" if deaf.is_empty() else " — de neales: " + ", ".join(deaf)])
	_check(lost.is_empty(), "%s: crucea ajunge la toate cele %d butoane%s" % [title,
		paths.size(), "" if lost.is_empty() else " — de neajuns: " + ", ".join(lost)])
	# Chenarul urmeaza alegerea: dupa un pas cu crucea e pe butonul nou.
	# (sus / jos: pe un cursor, stanga / dreapta ii schimba valoarea)
	for side: int in [SIDE_BOTTOM, SIDE_TOP]:
		var next := start.find_valid_focus_neighbor(side)
		if next == null or next == start:
			continue
		await _tap(SIDE_BUTTON[side])
		await _frames(2)
		_check(_owner() == next and _ring_visible(next),
			"%s: chenarul se muta odata cu alegerea (pe %s)" % [title, _name_of(next)])
		break
	for c: Control in paths:
		if not root.is_ancestor_of(c):
			_check(false, "%s: crucea iese din ecran, pe %s" % [title, _name_of(c)])
			break


# ------------------------------------------------------------------ sonda

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	print("")
	print("=== Meniurile cu maneta ===")
	if _sabotage != "":
		if not _sabotage in SABOTAGES:
			print("sabotaj necunoscut: %s (stiu: %s)" % [_sabotage, ", ".join(SABOTAGES)])
			get_tree().quit(2)
			return
		print("SABOTAJ: %s" % _sabotage)
	# Meniul scrie setari si cariera (masina aleasa, sliderele): in folderul
	# procesului, nu in save-ul comun al sondelor (vezi ProbeMainMenuQuit).
	_tmp_dir = ProbeTmp.make("gamepad_menus")
	_real_settings_path = GameState.settings_path
	_real_career_path = Career.save_path
	GameState.settings_path = _tmp_dir + "settings.cfg"
	Career.save_path = _tmp_dir + "career.cfg"
	await get_tree().process_frame
	await get_tree().physics_frame

	GameState.tutorial_done = true
	TutorialInvite.offered = true
	PadFocus.pad_mode = _sabotage == "deget"
	var menu := (load("res://scenes/main_menu/MainMenu.tscn") as PackedScene).instantiate() \
		as Control
	add_child(menu)
	await _frames(5)
	if _sabotage == "implicit":
		for node in get_tree().get_nodes_in_group(PadFocus.DEFAULT_GROUP):
			node.remove_from_group(PadFocus.DEFAULT_GROUP)

	print("-- A. cu degetul")
	_check(_owner() == null, "meniul principal, fara nicio sageata: niciun buton ales (%s)"
		% _name_of(_owner()))
	PadFocus.pad_mode = false
	await _check_main(menu)
	await _check_touch(menu)
	await _check_panels(menu)
	await _check_garage(menu)
	await _check_settings(menu)
	await _check_invite(menu)
	menu.queue_free()
	await _frames(2)
	await _check_results()
	await _check_pause()
	await _check_tutorial_hints()
	_finish()


func _panel_of(menu: Control, type_name: String) -> Control:
	for p: Control in menu.get("_panels"):
		if (p.get_script() as Script).get_global_name() == type_name:
			return p
	return null


func _main_button(menu: Control, node_name: String) -> Button:
	return menu.find_child(node_name, true, false) as Button


## Dupa o atingere, jocul e iar „pe deget": panourile deschise nu aleg nimic.
func _check_touch(menu: Control) -> void:
	print("-- A. inapoi pe deget")
	await _touch_somewhere()
	_check(not PadFocus.pad_mode or _sabotage == "deget",
		"o atingere scoate jocul din modul maneta")
	if _sabotage == "deget":
		PadFocus.pad_mode = true
	for pair in [["GarageButton", "garaj"], ["SettingsButton", "setari"]]:
		_main_button(menu, pair[0]).pressed.emit()
		await _frames(4)
		_check(_owner() == null, "%s deschis cu degetul: niciun buton ales (%s)"
			% [pair[1], _name_of(_owner())])
		menu.call("_show_main")
		await _frames(3)


func _check_main(menu: Control) -> void:
	print("-- B. meniul principal")
	var quick := _main_button(menu, "QuickRaceButton")
	var panel := _panel_of(menu, "TrackSelectPanel")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check(_owner() == quick and not panel.visible,
		"prima apasare pe cruce: alege QUICK RACE, fara sa-l apese sau sa-l sara (%s)"
		% _name_of(_owner()))
	_check(_ring_visible(quick), "chenarul alegerii se vede pe QUICK RACE")
	if _owner() == null:
		return
	var paths := _reachable(_owner())
	for node_name in ["WorldCupButton", "CareerButton", "GarageButton", "SettingsButton"]:
		var b := _main_button(menu, node_name)
		_check(paths.has(b), "crucea ajunge la %s" % node_name)
	var garage := _main_button(menu, "GarageButton")
	_check(await _go(garage), "pe evenimente adevarate: de la QUICK RACE la GARAGE")
	await _tap(JOY_BUTTON_A)
	await _frames(3)
	var garage_panel := _panel_of(menu, "GaragePanel")
	_check(garage_panel.visible, "A pe GARAGE: garajul se deschide")
	await _tap(JOY_BUTTON_B)
	await _frames(3)
	_check(not garage_panel.visible and (menu.get("_main_box") as Control).visible,
		"B in garaj: inapoi in meniul principal")
	_check(_owner() == garage, "alegerea revine pe GARAGE, de unde ai plecat (%s)"
		% _name_of(_owner()))


func _check_panels(menu: Control) -> void:
	print("-- C. fiecare panou")
	var screens := [
		["QuickRaceButton", "TrackSelectPanel", "QUICK RACE"],
		["WorldCupButton", "WorldCupPanel", "WORLD CUP"],
		["CareerButton", "CareerPanel", "CAREER"],
		["GarageButton", "GaragePanel", "GARAGE"],
		["SettingsButton", "SettingsPanel", "SETTINGS"],
	]
	for row in screens:
		var opener := _main_button(menu, row[0])
		var panel := _panel_of(menu, row[1])
		if _owner() == null:
			await _tap(JOY_BUTTON_DPAD_DOWN)
		if not await _go(opener):
			_check(false, "%s: crucea nu ajunge la butonul lui din meniu" % row[2])
			continue
		await _tap(JOY_BUTTON_A)
		await _frames(4)
		if _sabotage == "nivel" and row[1] == "TrackSelectPanel":
			for b in panel.find_children("Level_*", "Button", true, false):
				(b as Button).focus_mode = Control.FOCUS_NONE
		if _sabotage == "inel" and row[1] == "GaragePanel":
			PadFocus.ring_enabled = false
			await _frames(2)
		_check(panel.visible, "%s: A il deschide" % row[2])
		await _check_screen(row[2], panel)
		await _tap(JOY_BUTTON_B)
		await _frames(4)
		_check(not panel.visible and _owner() == opener,
			"%s: B se intoarce in meniu, pe butonul lui (%s)" % [row[2], _name_of(_owner())])


func _check_garage(menu: Control) -> void:
	print("-- D. garaj si CHOOSE DRIVER")
	var garage := _panel_of(menu, "GaragePanel")
	if not await _go(_main_button(menu, "GarageButton")):
		_check(false, "garajul: de neajuns din meniu")
		return
	await _tap(JOY_BUTTON_A)
	await _frames(4)
	var cards: Array = garage.get("_cards")
	var shown0: int = garage.get("_shown")
	_check(_owner() == cards[shown0], "garaj: ales e cartonasul masinii din vitrina (%s)"
		% _name_of(_owner()))
	var other := (shown0 + 1) % cards.size()
	_check(await _go(cards[other]) and int(garage.get("_shown")) == other,
		"cartonasul vecin ales: masina lui urca in vitrina (vitrina %d, ales %d)"
		% [int(garage.get("_shown")), other])
	var saved_car := GameState.selected_car
	_check(saved_car != other or cards.size() == 1,
		"rasfoitul nu schimba masina salvata (salvata %d)" % saved_car)
	# A pe cartonasul ales = SELECT: masina deschisa se salveaza, cea cu lacat nu.
	var open_car := -1
	var locked_car := -1
	for i in cards.size():
		if i == saved_car:
			continue
		if bool(garage.call("_is_unlocked", i)):
			open_car = i if open_car < 0 else open_car
		else:
			locked_car = i if locked_car < 0 else locked_car
	if locked_car >= 0 and await _go(cards[locked_car]):
		await _tap(JOY_BUTTON_A)
		_check(GameState.selected_car == saved_car,
			"A pe o masina cu lacat nu o selecteaza (salvata %d)" % GameState.selected_car)
	if open_car >= 0 and await _go(cards[open_car]):
		_check(GameState.selected_car == saved_car, "pana la A, masina salvata ramane")
		await _tap(JOY_BUTTON_A)
		_check(GameState.selected_car == open_car and _owner() == cards[open_car],
			"A pe cartonasul ales: masina selectata (salvata %d, ales %d)"
			% [GameState.selected_car, open_car])
	else:
		_check(false, "nicio a doua masina deschisa de selectat")

	var name_button := garage.get("_driver_name") as Button
	_check(await _go(name_button), "crucea ajunge la numele soferului")
	await _tap(JOY_BUTTON_A)
	await _frames(4)
	var picker := garage.get("_picker") as Control
	_check(picker != null and picker.visible, "A pe numele soferului: foaia CHOOSE DRIVER")
	if picker == null or not picker.visible:
		return
	if _sabotage == "capcana":
		PadFocus.close_modal(picker)
	var start := _owner()
	_check(start != null and picker.is_ancestor_of(start) and _ring_visible(start),
		"foaia: ales un sofer, cu chenar (%s)" % _name_of(start))
	if start != null:
		var outside: Array[String] = []
		for c: Control in _reachable(start):
			if not picker.is_ancestor_of(c):
				outside.append(_name_of(c))
		_check(outside.is_empty(), "foaia e modala: crucea nu coboara in garaj%s"
			% ("" if outside.is_empty() else " — ajunge la: " + ", ".join(outside)))
		await _check_screen("CHOOSE DRIVER", picker)
	await _tap(JOY_BUTTON_B)
	await _frames(4)
	_check(not picker.visible and garage.visible, "B in foaie: se inchide doar foaia")
	_check(_owner() == name_button, "alegerea revine pe numele soferului (%s)"
		% _name_of(_owner()))
	# A pe portretul ales = SELECT DRIVER: soferul se schimba, foaia se inchide.
	await _tap(JOY_BUTTON_A)
	await _frames(4)
	var before: int = garage.get("_shown_driver")
	var portraits: Array = picker.get("_cards")
	var pick := (int(picker.get("_shown")) + 1) % portraits.size()
	if picker.visible and await _go(portraits[pick]):
		await _tap(JOY_BUTTON_A)
		await _frames(4)
		_check(not picker.visible and int(garage.get("_shown_driver")) == pick and pick != before,
			"A pe portretul ales: soferul %d in garaj, foaia inchisa (era %d, e %d)"
			% [pick, before, int(garage.get("_shown_driver"))])
		_check(_owner() == name_button, "dupa alegere: iar pe numele soferului (%s)"
			% _name_of(_owner()))
	else:
		_check(false, "foaia nu se redeschide cu A / portretul vecin de neajuns")
	await _tap(JOY_BUTTON_B)
	await _frames(4)
	_check(not garage.visible, "al doilea B: inapoi in meniu")


func _check_settings(menu: Control) -> void:
	print("-- F. setari")
	var settings := _panel_of(menu, "SettingsPanel")
	if _owner() == null:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	if not await _go(_main_button(menu, "SettingsButton")):
		_check(false, "setarile: de neajuns din meniu")
		return
	await _tap(JOY_BUTTON_A)
	await _frames(4)
	var sliders := settings.find_children("*", "HSlider", true, false)
	_check(not sliders.is_empty(), "setarile au slidere")
	if sliders.is_empty():
		return
	var slider := sliders[0] as HSlider
	_check(await _go(slider), "crucea ajunge la primul slider")
	var v0 := slider.value
	var toward := JOY_BUTTON_DPAD_LEFT if v0 > slider.min_value else JOY_BUTTON_DPAD_RIGHT
	await _tap(toward)
	var v1 := slider.value
	_check(not is_equal_approx(v0, v1) and _owner() == slider,
		"stanga / dreapta pe slider: il regleaza (%.2f -> %.2f), alegerea ramane pe el" % [v0, v1])
	await _tap(JOY_BUTTON_DPAD_RIGHT if toward == JOY_BUTTON_DPAD_LEFT else JOY_BUTTON_DPAD_LEFT)
	await _tap(JOY_BUTTON_B)
	await _frames(4)
	_check(not settings.visible, "B in setari: inapoi in meniu")


func _check_invite(menu: Control) -> void:
	print("-- E. invitatia la tur")
	var invite := TutorialInvite.new()
	menu.add_child(invite)
	await _frames(4)
	var play := invite.play_button()
	_check(_owner() == play, "invitatia: ales e butonul de pornire (%s)" % _name_of(_owner()))
	if _owner() != null:
		var outside: Array[String] = []
		for c: Control in _reachable(_owner()):
			if not invite.is_ancestor_of(c):
				outside.append(_name_of(c))
		_check(outside.is_empty() and _reachable(_owner()).has(invite.skip_button()),
			"invitatia e modala: crucea ajunge la SKIP si nu coboara in meniu%s"
			% ("" if outside.is_empty() else " — ajunge la: " + ", ".join(outside)))
	invite.queue_free()
	await _frames(3)
	_check(_owner() != null and menu.is_ancestor_of(_owner()),
		"invitatia inchisa: meniul e iar in navigare (%s)" % _name_of(_owner()))


func _check_results() -> void:
	print("-- G. rezultate")
	var results := ResultsScreen.new()
	add_child(results)
	await _frames(2)
	var presses := [0]
	results.primary_pressed.connect(func() -> void: presses[0] += 1)
	results.show_view({"headline": "FINISH", "primary": "NEXT RACE", "rows": [], "podium": []})
	if _sabotage == "surd":
		for b in [results.get("_primary"), results.get("_menu")]:
			(b as Button).focus_mode = Control.FOCUS_ALL
		PadFocus.mark_default(results.get("_primary") as Button)
	await _frames(3)
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_A)
	_check(presses[0] == 0 and not results.buttons_armed(),
		"cat butoanele sunt surde, A nu apasa nimic (apasari: %d)" % presses[0])
	var guard := 0
	while not results.buttons_armed() and guard < 600:
		await get_tree().process_frame
		guard += 1
	await _frames(3)
	var primary := results.get("_primary") as Button
	_check(_owner() == primary and _ring_visible(primary),
		"dupa armare: ales e butonul principal, cu chenar (%s)" % _name_of(_owner()))
	_check(_reachable(primary).has(results.get("_menu")), "crucea ajunge la MENU")
	await _tap(JOY_BUTTON_A)
	_check(presses[0] == 1, "A: butonul principal, o singura data (apasari: %d)" % presses[0])
	results.queue_free()
	await _frames(2)


func _check_pause() -> void:
	print("-- H. pauza -> SETTINGS -> inapoi")
	var hud := RaceHUD.new()
	add_child(hud)
	await _frames(3)
	await _tap(JOY_BUTTON_START)
	var resume := hud.find_child("ResumeButton", true, false) as Button
	var panel := hud.get("_pause_panel") as Control
	var settings := hud.get("_settings") as Control
	_check(get_tree().paused and _owner() == resume, "START: pauza, cu RESUME ales")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	await _frames(3)
	_check(settings.visible and _owner() != null and settings.is_ancestor_of(_owner()),
		"SETTINGS din pauza: deschis, cu un rand ales (%s)" % _name_of(_owner()))
	await _tap(JOY_BUTTON_B)
	await _frames(3)
	_check(get_tree().paused and panel.visible and not settings.visible
		and _owner() == resume,
		"B in setari: inapoi la lista din pauza, pe RESUME (%s)" % _name_of(_owner()))
	await _tap(JOY_BUTTON_B)
	_check(not get_tree().paused, "inca un B: cursa continua")
	hud.queue_free()
	await _frames(2)


func _check_tutorial_hints() -> void:
	print("-- I. indiciile turului ghidat")
	var hud := RaceHUD.new()
	add_child(hud)
	var ov := TutorialOverlay.new()
	ov.config = TutorialDirector.DEFAULT_CONFIG
	hud.add_tutorial_overlay(ov)
	ov.bind(hud.touch_controls(), hud.turbo_bar_rect)
	await _frames(3)
	# Un stick care tremura in jurul centrului nu muta indiciile pe maneta.
	var noise := InputEventJoypadMotion.new()
	noise.device = PAD
	noise.axis = JOY_AXIS_LEFT_X
	noise.axis_value = 0.3
	Input.parse_input_event(noise)
	Input.flush_buffered_events()
	await _frames(1)
	_check(not ov.pad_mode, "stick la 30%: indiciile nu trec pe maneta")
	noise.axis_value = 0.0
	Input.parse_input_event(noise)
	_button(JOY_BUTTON_X, true)
	_button(JOY_BUTTON_X, false)
	await _frames(1)
	if _sabotage == "indicii":
		ov.pad_mode = false
	var texts := {}
	for step: StringName in [&"steer", &"gas", &"drift", &"turbo"]:
		ov.show_step(step, 0, 4, 0.0, "", false)
		texts[step] = ov.body_text()
	_check(ov.pad_mode, "un buton de maneta: indiciile trec pe maneta")
	_check(texts[&"steer"] == tr(TutorialDirector.DEFAULT_CONFIG.steer_pad),
		"viraj: stick-ul stang („%s\")" % texts[&"steer"])
	_check((texts[&"gas"] as String).contains("RT") and not (texts[&"gas"] as String).contains("{"),
		"gaz: RT („%s\")" % texts[&"gas"])
	_check((texts[&"drift"] as String).contains(" X ")
		and not (texts[&"drift"] as String).contains("SHIFT"),
		"drift: X, nu SHIFT („%s\")" % (texts[&"drift"] as String).replace("\n", " "))
	_check((texts[&"turbo"] as String).contains(" A ")
		and not (texts[&"turbo"] as String).contains("SPACE"),
		"turbo: A, nu SPACE („%s\")" % texts[&"turbo"])
	_check(ov.highlighted_zones().is_empty(), "pe maneta, butoanele touch nu sunt incercuite")
	# Aceeasi pozitie, alt nume pe fiecare familie de manete.
	var ps := TutorialOverlay.pad_style("Sony DualSense Wireless Controller")
	var nin := TutorialOverlay.pad_style("Nintendo Switch Pro Controller")
	var xbox := TutorialOverlay.pad_style("Xbox Series X Controller")
	_check(ps == TutorialOverlay.PadStyle.PLAYSTATION and nin == TutorialOverlay.PadStyle.NINTENDO
		and xbox == TutorialOverlay.PadStyle.XBOX
		and TutorialOverlay.pad_style("") == TutorialOverlay.PadStyle.XBOX,
		"familia manetei se citeste din numele ei (necunoscuta = Xbox)")
	_check(TutorialOverlay.pad_name(&"drift", ps) == "SQUARE"
		and TutorialOverlay.pad_name(&"turbo", ps) == "CROSS"
		and TutorialOverlay.pad_name(&"accelerate", ps) == "R2",
		"PlayStation: DRIFT = SQUARE, TURBO = CROSS, gaz = R2 (%s, %s, %s)" % [
			TutorialOverlay.pad_name(&"drift", ps), TutorialOverlay.pad_name(&"turbo", ps),
			TutorialOverlay.pad_name(&"accelerate", ps)])
	_check(TutorialOverlay.pad_name(&"drift", nin) == "Y"
		and TutorialOverlay.pad_name(&"turbo", nin) == "B",
		"Nintendo: DRIFT = Y, TURBO = B")
	# O tasta le intoarce pe tastatura.
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await _frames(1)
	ov.show_step(&"drift", 0, 4, 0.0, "", false)
	_check(not ov.pad_mode and ov.body_text().contains(TutorialOverlay.key_name(&"drift")),
		"o tasta: indiciile numesc iar tastele („%s\")" % ov.body_text().replace("\n", " "))
	hud.queue_free()
	await _frames(2)


func _remove_tmp() -> void:
	if _tmp_dir == "":
		return
	GameState.settings_path = _real_settings_path
	Career.save_path = _real_career_path
	ProbeTmp.remove(_tmp_dir)
	_tmp_dir = ""


func _exit_tree() -> void:
	_remove_tmp()


func _finish() -> void:
	get_tree().paused = false
	_remove_tmp()
	print("")
	print("VERDICT: %s" % ("PROBLEMA" if _failed else "OK"))
	get_tree().quit(1 if _failed else 0)
