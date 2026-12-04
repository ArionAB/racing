extends Node
## Garda ecranului de dupa cursa (dec 2026): podiumul cu primele trei masini,
## etichetele de deasupra lor si panoul din dreapta.
##
## Contractele, pe Race.tscn REAL (bancul Track01), cu sosirea pusa de sonda:
##   1. PODIUM: dupa rezultate, pe trepte stau modelele primelor trei masini, in
##      ordinea sosirii (locul 1 la mijloc, 2 in stanga, 3 in dreapta ecranului);
##      toate masinile cursei sunt oprite si nevazute; camera podiumului e cea
##      activa; cursa nu mai ticaie.
##   2. ETICHETE: trei, cu locul, pilotul si timpul (jucatorul) sau ecartul
##      (ceilalti); stau in dreptunghiul liber al ecranului, nu se suprapun
##      intre ele si nu intra sub panou.
##   3. PANOU, cursa rapida: „RACE RESULTS", randurile in ordinea sosirii, cu
##      ecartul fiecaruia; HUD-ul de cursa e ascuns; butoanele nu asculta in
##      prima clipa (degetul de pe gaz nu sare peste rezultate).
##   4. CUPA: „CUP STANDINGS" in ordinea punctelor, cu punctele cursei („+6") si
##      totalul; pe ecranul final urca pe podium primii trei ai CUPEI, nu ai
##      ultimei curse.
##   5. SCENA LIBERA: un corp mobil ajuns intre trepte si camera e ascuns; solul
##      (static) ramane.
##   6. CONTRATIMP: o singura masina = o singura treapta si o singura eticheta.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbePodium.tscn
##   ... -- --sabotaj=NUME   (fiecare trebuie sa PICE contractul lui)
##
##   --sabotaj=ordine   masinile asezate pe trepte in ordine inversa       -> 1
##   --sabotaj=cursa    o masina lasata sa mearga dupa rezultate            -> 1
##   --sabotaj=ecart    etichetele construite fara ecarturi                 -> 2
##   --sabotaj=degete   butoanele asculta din prima clipa                   -> 3
##   --sabotaj=cupa     podiumul final ramas pe ordinea ultimei curse       -> 4
##   --sabotaj=intrus   curatarea scenei oprita                             -> 5

const ProbeTmp := preload("res://tools/probe_tmp.gd")

const SABOTAGES: Array[String] = ["ordine", "cursa", "ecart", "degete", "cupa", "intrus"]
const RACE_BENCH := "res://scenes/tracks/Track01.tscn"

var _failed: bool = false
var _sabotage: String = ""
var _tmp_dir: String = ""
var _real_records_path: String = ""
var _real_laps: int = 3
var _real_ai: int = 5


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	if _sabotage != "" and not SABOTAGES.has(_sabotage):
		printerr("probe_podium: sabotaj necunoscut '%s' (stiu: %s)" % [
			_sabotage, ", ".join(SABOTAGES)])
		get_tree().quit(2)
		return
	print("")
	print("=== Podium si ecranul de rezultate ===")
	if _sabotage != "":
		print("SABOTAJ: %s" % _sabotage)
	_tmp_dir = ProbeTmp.make("podium")
	_real_records_path = GameState.records_path
	_real_laps = GameState.total_laps
	_real_ai = GameState.ai_count
	GameState.records_path = _tmp_dir + "records.cfg"
	WorldCupSave.path_override = _tmp_dir + WorldCupSave.FILE_NAME
	GameState.track_scene_override = RACE_BENCH
	GameState.total_laps = 2

	await _check_quick_race()
	await _check_cup()
	await _check_single_car()

	_restore()
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


func _restore() -> void:
	if _tmp_dir == "":
		return
	GameState.records_path = _real_records_path
	GameState.total_laps = _real_laps
	GameState.ai_count = _real_ai
	GameState.track_scene_override = ""
	GameState.champ_active = false
	WorldCupSave.path_override = ""
	ProbeTmp.remove(_tmp_dir)
	_tmp_dir = ""


func _exit_tree() -> void:
	_restore()


## Race real, pornit, cu sosirea pusa de sonda: `order` = sloturile in ordinea
## dorita. Cei dinaintea jucatorului au trecut linia, ceilalti inca alearga.
func _finished_race(ai_count: int, order: Array[int]) -> Race:
	GameState.ai_count = ai_count
	var race: Race = (load("res://scenes/race/Race.tscn") as PackedScene).instantiate()
	add_child(race)
	var guard := 0
	while race.state != Race.State.RUNNING and guard < 2500:
		await get_tree().process_frame
		guard += 1
	_check(race.state == Race.State.RUNNING, "cursa a pornit (%d cadre)" % guard)
	for _i in 6:
		await get_tree().physics_frame
	race.set_physics_process(false)
	# O cursa de un minut: sosirile de dinaintea jucatorului au nevoie de timp.
	race._race_clock = 60.0
	var player_rank := order.find(0)
	for rank in order.size():
		var st := race._progress[order[rank]]
		if rank < player_rank:
			st.finish_t = race._race_clock - 2.0 * float(player_rank - rank)
			race.cars[order[rank]].finished = true
		else:
			st.total = float(GameState.total_laps) - 0.01 - 0.02 * float(rank)
	race._progress[0].finish_t = race._race_clock
	race.call("_finish_race")
	race.set_physics_process(true)
	return race


func _end(race: Race) -> void:
	race.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## Pe ce treapta (0 = locul 1) sta modelul masinii din `slot`; -1 = pe niciuna.
func _place_of(race: Race, slot: int) -> int:
	var visual: Node3D = race._display.get(race.cars[slot])
	if visual == null or visual.get_parent() == null:
		return -1
	var holder_name := String(visual.get_parent().name)
	return int(holder_name.trim_prefix("Place")) - 1 if holder_name.begins_with("Place") else -1


func _rect_of(c: Control) -> Rect2:
	return c.get_global_rect()


# ------------------------------------------------------------ cursa rapida

func _check_quick_race() -> void:
	print("== 1-3, 5. cursa rapida: jucatorul pe locul 2 din 6")
	GameState.champ_active = false
	var order: Array[int] = [3, 0, 5, 1, 2, 4]
	var race := await _finished_race(5, order)
	var clock_before := race._race_clock
	if _sabotage == "ecart":
		race._final_gap_ms.clear()
	race.call("_show_results")
	if _sabotage == "ordine":
		var wrong: Array[Node3D] = []
		for slot: int in [order[2], order[1], order[0]]:
			wrong.append(race._display[race.cars[slot]])
		race.podium.seat(wrong)
	if _sabotage == "cursa":
		race.cars[4].process_mode = Node.PROCESS_MODE_INHERIT
		race.cars[4].visible = true
	if _sabotage == "degete":
		race.hud.results.get("_primary").mouse_filter = Control.MOUSE_FILTER_STOP
	if _sabotage == "intrus":
		race.podium.set_physics_process(false)
	var armed_at_show: bool = race.hud.results.buttons_armed()
	# Un intrus mobil in fata treptelor si unul static langa el.
	var intruder := AnimatableBody3D.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	shape.shape = sphere
	intruder.add_child(shape)
	race.add_child(intruder)
	intruder.global_position = race.podium.to_global(Vector3(2.0, 1.0, 4.5))
	for _i in 30:
		await get_tree().physics_frame

	print("-- 1. podium")
	var podium: RacePodium = race.podium
	_check(podium != null and podium.seated_count() == 3, "trei trepte ocupate")
	for rank in 3:
		_check(_place_of(race, order[rank]) == rank,
			"locul %d: masina din slotul %d sta pe treapta ei (gasita pe %d)" % [
				rank + 1, order[rank], _place_of(race, order[rank]) + 1])
	for rank in range(3, order.size()):
		_check(_place_of(race, order[rank]) == -1,
			"locul %d nu e pe podium" % (rank + 1))
	var screen_x: Array[float] = []
	for place in 3:
		screen_x.append(podium.tag_screen(place).x)
	_check(screen_x[1] < screen_x[0] and screen_x[0] < screen_x[2],
		"pe ecran: 2 in stanga, 1 la mijloc, 3 in dreapta (%s)" % str(screen_x))
	var all_off := true
	for car in race.cars:
		all_off = all_off and car.process_mode == Node.PROCESS_MODE_DISABLED \
			and not car.visible
	_check(all_off, "toate masinile cursei sunt oprite si nevazute")
	_check(get_viewport().get_camera_3d() == podium.camera, "camera activa e a podiumului")
	_check(is_equal_approx(race._race_clock, clock_before),
		"cursa nu mai ticaie (ceasul a stat la %.2f s)" % race._race_clock)

	print("-- 2. etichete")
	var results: ResultsScreen = race.hud.results
	var titles := results.tag_texts("Title")
	var names := results.tag_texts("Name")
	var details := results.tag_texts("Detail")
	_check(titles == (["1st", "2nd", "3rd"] as Array[String]), "locurile: %s" % str(titles))
	var expected_names: Array[String] = []
	var expected_details: Array[String] = []
	for rank in 3:
		expected_names.append(race.pilot_label(race.cars[order[rank]]))
		expected_details.append(String(race.call("_gap_text", order[rank])))
	_check(names == expected_names, "pilotii: %s" % str(names))
	_check(details == expected_details and details.size() == 3,
		"timpul / ecartul: %s" % str(details))
	_check(details.size() == 3 and details[0].begins_with("-") and details[1].contains(":")
		and details[2].begins_with("+"),
		"cel din fata cu minus, jucatorul cu timpul lui, cel din spate cu plus")
	var focus := results.podium_focus()
	var view := results.size
	var focus_px := Rect2(focus.position * view, focus.size * view)
	var tags: Array[Rect2] = []
	for i in 3:
		tags.append(_rect_of(results.get_node("Tags/Tag%d" % (i + 1)) as Control))
	var inside := true
	for r in tags:
		inside = inside and focus_px.grow(4.0).encloses(r)
	_check(inside, "etichetele stau in dreptunghiul liber (%s)" % str(focus_px))
	_check(not tags[0].intersects(tags[1]) and not tags[0].intersects(tags[2])
		and not tags[1].intersects(tags[2]), "etichetele nu se suprapun")
	var panel := _rect_of(results.get_node("Panel") as Control)
	var clear_of_panel := true
	for r in tags:
		clear_of_panel = clear_of_panel and not r.intersects(panel)
	_check(clear_of_panel, "nicio eticheta sub panoul din dreapta")

	print("-- 3. panou si HUD")
	_check(results.panel_title_text() == "RACE RESULTS", "antetul: %s" % results.panel_title_text())
	_check(results.headline_text() == "RACE COMPLETE!" and results.kicker_text() == "QUICK RACE",
		"titlul: %s / %s" % [results.kicker_text(), results.headline_text()])
	var row_names := results.row_texts("Name")
	var want_names: Array[String] = []
	for slot in order:
		want_names.append(race.pilot_label(race.cars[slot]))
	_check(row_names == want_names, "randurile in ordinea sosirii: %s" % str(row_names))
	_check(results.row_texts("Rank") == (["1", "2", "3", "4", "5", "6"] as Array[String]),
		"cifrele locurilor")
	var rights := results.row_texts("Right")
	var gaps_ok := rights.size() == 6
	for rank in rights.size():
		gaps_ok = gaps_ok and rights[rank].begins_with(
			String(race.call("_gap_text", order[rank])))
	_check(gaps_ok and rights[1].contains(":"), "ecartul pe fiecare rand: %s" % str(rights))
	var hud := race.hud
	_check(not (hud.get("_info_panel") as Control).visible
		and not (hud.get("_minimap") as Control).visible
		and not (hud.get("_touch") as Control).visible
		and not (hud.get("_pause_button") as Control).visible,
		"HUD-ul de cursa e ascuns sub rezultate")
	_check(not armed_at_show, "butoanele nu asculta in clipa in care apare ecranul")
	await get_tree().create_timer(ResultsScreen.ARM_DELAY_S + 0.3).timeout
	_check(results.buttons_armed(), "dupa %.1f s butoanele asculta" % ResultsScreen.ARM_DELAY_S)

	print("-- 5. scena libera")
	_check(not intruder.visible, "corpul mobil ajuns in fata treptelor e ascuns")
	_check(podium.cleared_count() >= 1, "curatarea a numarat intrusul (%d)" % podium.cleared_count())
	_check(race.track.is_visible_in_tree(), "pista (statica) ramane")
	await _end(race)


# -------------------------------------------------------------------- cupa

func _check_cup() -> void:
	print("== 4. cupa: clasamentul si podiumul final")
	GameState.champ_active = true
	GameState.champ_cup = GameState.WORLD_CUPS[0] as WorldCup
	GameState.champ_round = 1
	GameState.champ_ai_cars = GameState.draw_ai_lineup(GameState.selected_car, 5,
		RandomNumberGenerator.new())
	GameState.champ_points.resize(6)
	# Inainte de cursa asta: slotul 4 conduce detasat, jucatorul e ultimul.
	var before: Array[int] = [0, 3, 2, 5, 12, 1]
	for i in before.size():
		GameState.champ_points[i] = before[i]
	var order: Array[int] = [0, 1, 2, 3, 4, 5] # jucatorul castiga cursa
	var race := await _finished_race(5, order)
	race.call("_show_results")
	var results: ResultsScreen = race.hud.results
	_check(results.panel_title_text() == "CUP STANDINGS", "antetul: %s" % results.panel_title_text())
	_check(results.kicker_text().begins_with(GameState.champ_cup.display_name)
		and results.kicker_text().ends_with("RACE 2/%d" % GameState.champ_rounds()),
		"randul cupei: %s" % results.kicker_text())
	var totals: Array[int] = []
	for i in before.size():
		totals.append(before[i] + GameState.CHAMP_POINTS[order.find(i)])
	var cup_order: Array = race.cup_order()
	var sorted_ok := true
	for rank in range(1, cup_order.size()):
		sorted_ok = sorted_ok and totals[int(cup_order[rank - 1])] >= totals[int(cup_order[rank])]
	_check(sorted_ok and int(cup_order[0]) == 4, "ordinea punctelor: %s (totaluri %s)" % [
		str(cup_order), str(totals)])
	var want_names: Array[String] = []
	var want_extra: Array[String] = []
	var want_right: Array[String] = []
	for slot in cup_order:
		want_names.append(race.pilot_label(race.cars[int(slot)]))
		want_extra.append("+%d" % GameState.CHAMP_POINTS[order.find(int(slot))])
		want_right.append("%d points" % totals[int(slot)] if totals[int(slot)] != 1
			else "1 point")
	_check(results.row_texts("Name") == want_names, "randurile: %s" % str(results.row_texts("Name")))
	_check(results.row_texts("Extra") == want_extra,
		"punctele cursei: %s" % str(results.row_texts("Extra")))
	_check(results.row_texts("Right") == want_right,
		"totalul: %s" % str(results.row_texts("Right")))
	# Dupa cursa, pe podium stau primii trei ai CURSEI.
	_check(_place_of(race, 0) == 0 and _place_of(race, 1) == 1 and _place_of(race, 2) == 2,
		"dupa cursa: podiumul cursei (sloturile 0, 1, 2)")
	race.call("_show_champion")
	if _sabotage == "cupa":
		race.call("_stage_podium", race._final_order)
	for rank in 3:
		_check(_place_of(race, int(cup_order[rank])) == rank,
			"ecranul final, locul %d: slotul %d al cupei (gasit pe treapta %d)" % [
				rank + 1, cup_order[rank], _place_of(race, int(cup_order[rank])) + 1])
	_check(results.headline_text().contains("WINNER")
		and results.headline_text().contains(race.pilot_label(race.cars[int(cup_order[0])])),
		"titlul final: %s" % results.headline_text())
	_check(results.tag_texts("Detail")[0] == "%d points" % totals[int(cup_order[0])],
		"eticheta castigatorului arata punctele: %s" % str(results.tag_texts("Detail")))
	_check(results.row_texts("Extra") == (["", "", "", "", "", ""] as Array[String]),
		"pe ecranul final nu mai apar punctele cursei")
	GameState.champ_active = false
	await _end(race)


# -------------------------------------------------------------- o masina

func _check_single_car() -> void:
	print("== 6. o singura masina")
	GameState.champ_active = false
	var race := await _finished_race(0, [0])
	race.call("_show_results")
	for _i in 3:
		await get_tree().process_frame
	_check(race.podium.seated_count() == 1 and _place_of(race, 0) == 0,
		"o treapta, cu masina jucatorului")
	_check(race.hud.results.tag_texts("Title") == (["1st"] as Array[String]),
		"o eticheta: %s" % str(race.hud.results.tag_texts("Title")))
	var tag := _rect_of(race.hud.results.get_node("Tags/Tag1") as Control)
	var view := race.hud.results.size
	_check(Rect2(Vector2.ZERO, view).encloses(tag), "eticheta e pe ecran (%s)" % str(tag))
	await _end(race)
