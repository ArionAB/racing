extends Node
## Garda ecarturilor de pe ecranul de rezultate (dec 2026): cu cat a trecut
## linia inaintea ta fiecare masina din fata (exact) si cu cat va trece dupa
## tine fiecare din spate (estimat).
##
## Contractele:
##   1. RaceGaps, pe o urma scrisa de mana: `time_at` interpoleaza intre
##      puncte; mersul inapoi nu scrie nimic (raspunde „cand ai ajuns PRIMA
##      data aici"); textul are semn si zecimi („-2.3", „+4.1", „+1:04.1").
##   2. Race.tscn REAL, condus de mana (ca ProbeFinishOrder): un AI trece linia
##      inaintea jucatorului, ceilalti stau in puncte prin care jucatorul trece
##      la ceasuri stiute. La sosire:
##        * AI-ul din fata are diferenta exacta dintre sosiri, negativa;
##        * fiecare AI din spate are timpul scurs de cand jucatorul a trecut
##          prin punctul lui, marcat ca estimare;
##        * jucatorul are 0; ecarturile cresc de-a lungul ordinii de sosire.
##   3. Ecarturile sunt ale clipei sosirii: un AI care trece linia dupa aceea
##      nu le mai schimba.
##   4. Ecranul de rezultate (Quick Race) scrie ecartul pe randul fiecarui
##      adversar si timpul cursei pe randul jucatorului.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeRaceGaps.tscn
##   ... -- --sabotaj=NUME   (fiecare trebuie sa PICE contractul lui)
##
##   --sabotaj=urma      urma jucatorului aruncata inainte de ultima portiune
##                       (ca si cum `record` n-ar fi chemat)            -> 2
##   --sabotaj=reinghet  ecarturile recalculate dupa o sosire tarzie    -> 3
##   --sabotaj=rand      randurile construite fara ecarturi             -> 4

const ProbeTmp := preload("res://tools/probe_tmp.gd")

const SABOTAGES: Array[String] = ["urma", "reinghet", "rand"]
## Pista cea mai usoara de incarcat; cursa nu depinde de ea.
const RACE_BENCH := "res://scenes/tracks/Track01.tscn"
const TICK := 1.0 / 60.0
## Cat „dureaza" un pas de 1% de tur al jucatorului, pe ceasul cursei.
const STEP_S := 0.5

var _failed: bool = false
var _sabotage: String = ""
var _race: Race
var _tmp_dir: String = ""
var _real_records_path: String = ""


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
		printerr("probe_race_gaps: sabotaj necunoscut '%s' (stiu: %s)" % [
			_sabotage, ", ".join(SABOTAGES)])
		get_tree().quit(2)
		return
	print("")
	print("=== Ecarturi la sosire ===")
	if _sabotage != "":
		print("SABOTAJ: %s" % _sabotage)
	print("== 1. RaceGaps pe o urma scrisa de mana")
	_check_trace()
	_check_format()
	print("== 2-4. Race real")
	# Sosirea scrie recorduri (tur, cursa) cu timpii inventati de sonda: intr-un
	# fisier al ei, nu in save-ul jucatorului.
	_tmp_dir = ProbeTmp.make("race_gaps")
	_real_records_path = GameState.records_path
	GameState.records_path = _tmp_dir + "records.cfg"
	await _check_race()
	_remove_tmp()
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


func _check_trace() -> void:
	var gaps := RaceGaps.new()
	_check(gaps.time_at(0.5) < 0.0 and gaps.behind_ms(0.5, 10.0) == -1,
		"urma goala: fara raspuns")
	# 0.1 tur la fiecare 6 s, de la 0 la 1.
	for k in 11:
		gaps.record(0.1 * float(k), 6.0 * float(k))
	_check(is_equal_approx(gaps.time_at(0.5), 30.0), "time_at(0.5) = 30.0 (%.3f)" % gaps.time_at(0.5))
	_check(is_equal_approx(gaps.time_at(0.25), 15.0),
		"interpolare intre puncte: time_at(0.25) = 15.0 (%.3f)" % gaps.time_at(0.25))
	_check(is_equal_approx(gaps.time_at(-1.0), 0.0) and is_equal_approx(gaps.time_at(9.0), 60.0),
		"in afara urmei raspunde capatul")
	# Repunere: inapoi la 0.6, apoi din nou pana la 1.0, mai tarziu. Nimic nou.
	var before := gaps.sample_count()
	for k in 5:
		gaps.record(0.6 + 0.1 * float(k), 100.0 + float(k))
	_check(gaps.sample_count() == before and is_equal_approx(gaps.time_at(0.8), 48.0),
		"mersul inapoi nu rescrie urma (time_at(0.8) = %.3f)" % gaps.time_at(0.8))
	# Sosirea exacta inlocuieste capatul: linia la 1.0, trecuta la 59.99.
	gaps.close(1.0, 59.99)
	_check(is_equal_approx(gaps.time_at(1.0), 59.99) and gaps.sample_count() == before,
		"close pune momentul exact al sosirii pe ultimul punct")
	_check(gaps.behind_ms(0.9, 59.99) == 5990,
		"behind_ms(0.9) = 5990 (%d)" % gaps.behind_ms(0.9, 59.99))
	_check(RaceGaps.finished_ms(57.69, 59.99) == -2300,
		"finished_ms: sosit cu 2.3 s inainte = -2300 (%d)" % RaceGaps.finished_ms(57.69, 59.99))


func _check_format() -> void:
	var cases := {0: "+0.0", -2340: "-2.3", 4050: "+4.1", 5990: "+6.0", 64100: "+1:04.1",
		-61000: "-1:01.0", -40: "+0.0", 949: "+0.9", 600000: "+10:00.0"}
	for ms: int in cases:
		var text := RaceGaps.format(ms)
		_check(text == String(cases[ms]), "format(%d) = \"%s\" (asteptat \"%s\")" % [
			ms, text, cases[ms]])


func _remove_tmp() -> void:
	if _tmp_dir != "":
		GameState.records_path = _real_records_path
		ProbeTmp.remove(_tmp_dir)
		_tmp_dir = ""


func _exit_tree() -> void:
	_remove_tmp()


## Pune masina `i` la `index` (pe ruta 0).
func _place(i: int, index: int) -> void:
	var car := _race.cars[i]
	car.global_transform = _race.track.recovery_transform(index, 0.0, 0)
	car.road_index = index
	car.route = 0


func _set_progress(i: int, total: float, laps: int) -> void:
	var st := _race._progress[i]
	st.total = total
	st.laps = laps
	st.frac = _race.track.frac_at(_race.cars[i].road_index, 0)


func _idx_at_frac(f: float) -> int:
	var r := _race.track.route_at(0)
	return int(round(f * float(r.baked.size()))) % r.baked.size()


## Trece masina `i` peste linie in tick-ul asta, cu `over` din pasul `d` facut
## dupa linie (momentul sosirii = ceasul de dupa tick - TICK * over / d).
func _cross_line(i: int, d: float, over: float) -> void:
	_place(i, _idx_at_frac(0.0))
	var st := _race._progress[i]
	st.frac = fposmod(_race.track.frac_at(_race.cars[i].road_index, 0) - d, 1.0)
	st.total = float(GameState.total_laps) + over - d
	st.laps = GameState.total_laps - 1
	_race._tick_race(TICK)


func _check_race() -> void:
	var real_laps := GameState.total_laps
	var real_ai := GameState.ai_count
	GameState.champ_active = false
	GameState.track_scene_override = RACE_BENCH
	GameState.total_laps = 2
	GameState.ai_count = 4
	_race = (load("res://scenes/race/Race.tscn") as PackedScene).instantiate()
	add_child(_race)
	var guard := 0
	while _race.state != Race.State.RUNNING and guard < 2500:
		await get_tree().process_frame
		guard += 1
	_check(_race.state == Race.State.RUNNING, "cursa a pornit (%d cadre)" % guard)
	_check(_race.cars.size() == 5, "jucatorul + 4 adversari (%d masini)" % _race.cars.size())
	if _race.state != Race.State.RUNNING or _race.cars.size() != 5:
		GameState.track_scene_override = ""
		return
	# Cateva tick-uri reale de cursa: urma se scrie din `_physics_process`-ul lui
	# Race, nu din mana sondei.
	for _i in 10:
		await get_tree().physics_frame
	# De aici cursa o conduc eu: tick-urile proprii ale lui Race se opresc, iar
	# pana la verdict nu mai astept niciun cadru (fizica masinilor sta).
	_race.set_physics_process(false)
	var gaps: RaceGaps = _race._gaps
	_check(gaps.sample_count() > 0, "urma jucatorului se scrie din mers (%d puncte pana aici)"
		% gaps.sample_count())

	# Tabloul, in turul 2 din 2:
	#   slot 1  trece linia INAINTEA jucatorului
	#   slot 2  sta la 0.90 din tur, slot 3 la 0.70, slot 4 la 0.60
	#   jucatorul porneste de la 0.50 si face cate 1% de tur la fiecare STEP_S.
	var waiting := {2: 90, 3: 70, 4: 60}
	for slot: int in waiting:
		var idx := _idx_at_frac(float(waiting[slot]) / 100.0)
		_place(slot, idx)
		_set_progress(slot, 1.0 + _race.track.frac_at(idx, 0), 1)
	_place(1, _idx_at_frac(0.95))
	_set_progress(1, 1.95, 1)
	_place(0, _idx_at_frac(0.50))
	_set_progress(0, 1.0 + _race.track.frac_at(_idx_at_frac(0.50), 0), 1)
	_race._tick_race(TICK)

	var d := 0.002
	# Ceasul la care jucatorul a trecut prin punctul fiecarui adversar oprit.
	var passed_s := {}
	var ahead_finish_s := -1.0
	for pct in range(51, 100):
		if _sabotage == "urma" and pct == 95:
			_race._gaps = RaceGaps.new()
		if pct == 80:
			# Slotul 1 trece linia aici; momentul lui exact, din ceasul de dupa
			# tick (acelasi calcul ca in `_tick_race`, facut de sonda).
			_cross_line(1, d, d * 0.5)
			ahead_finish_s = _race._race_clock - TICK * 0.5
		_place(0, _idx_at_frac(float(pct) / 100.0))
		_race._race_clock += STEP_S
		_race._tick_race(TICK)
		for slot: int in waiting:
			if int(waiting[slot]) == pct:
				passed_s[slot] = _race._race_clock
	_race._race_clock += STEP_S
	_cross_line(0, d, d * 0.5)
	var player_finish_s := _race._race_clock - TICK * 0.5

	print("-- 2. ecarturile la sosire")
	_check(_race.state == Race.State.FINISHED, "jucatorul a terminat cursa")
	var gap_ms: Array[int] = _race._final_gap_ms
	var estimated: Array[bool] = _race._final_gap_estimated
	_check(gap_ms.size() == 5 and estimated.size() == 5, "un ecart per masina (%d)" % gap_ms.size())
	if gap_ms.size() != 5 or estimated.size() != 5:
		GameState.track_scene_override = ""
		return
	_check(gap_ms[0] == 0 and not estimated[0], "jucatorul: 0 (%d)" % gap_ms[0])
	var ahead_expected := roundi((ahead_finish_s - player_finish_s) * 1000.0)
	_check(gap_ms[1] == ahead_expected and gap_ms[1] < 0 and not estimated[1],
		"cel din fata: exact, negativ — %d ms (asteptat %d)" % [gap_ms[1], ahead_expected])
	for slot: int in waiting:
		var expected := roundi((player_finish_s - float(passed_s[slot])) * 1000.0)
		_check(absi(gap_ms[slot] - expected) <= 1 and estimated[slot],
			"slotul %d, oprit la %d%% din tur: %d ms, estimat (asteptat %d)" % [
				slot, waiting[slot], gap_ms[slot], expected])
	var order: Array = _race._final_order
	_check(order == [1, 0, 2, 3, 4], "ordinea de sosire: %s" % str(order))
	var rising := true
	for rank in range(1, order.size()):
		rising = rising and gap_ms[int(order[rank])] >= gap_ms[int(order[rank - 1])]
	_check(rising, "ecarturile cresc de-a lungul ordinii de sosire")

	print("-- 3. inghetate la sosirea jucatorului")
	var frozen := gap_ms.duplicate()
	_race._race_clock += 3.0
	_cross_line(2, d, d * 0.5)
	if _sabotage == "reinghet":
		_race.call("_freeze_gaps")
	_check(_race.cars[2].finished, "slotul 2 a trecut linia dupa jucator")
	_check(_race._final_gap_ms == frozen,
		"sosirea lui tarzie nu schimba ecarturile (%s)" % str(_race._final_gap_ms))

	print("-- 4. ecranul de rezultate")
	if _sabotage == "rand":
		_race._final_gap_ms.clear()
	_race.call("_show_results")
	var rows := _results_rows()
	_check(rows.size() == 5, "cinci randuri (%d)" % rows.size())
	for rank in mini(rows.size(), order.size()):
		var slot := int(order[rank])
		var right := String(rows[rank])
		if slot == 0:
			_check(right.contains(":") and not right.begins_with("+")
				and not right.begins_with("-"),
				"randul jucatorului: timpul cursei — \"%s\"" % right)
		else:
			_check(right == RaceGaps.format(frozen[slot]),
				"locul %d: \"%s\" (asteptat \"%s\")" % [rank + 1, right,
					RaceGaps.format(frozen[slot])])
	GameState.track_scene_override = ""
	GameState.total_laps = real_laps
	GameState.ai_count = real_ai


## Textul din dreapta al fiecarui rand din panoul de rezultate.
func _results_rows() -> Array[String]:
	return _race.hud.results.row_texts("Right")
