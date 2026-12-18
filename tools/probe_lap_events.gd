extends Node
## ProbeLapEvents — garda evenimentelor de tur (Piste vii, dec 2026): ultimul tur
## schimba lumea pe Stromboli (eruptii mai dese), Fiordland (ploaia ramane) si Ha
## Long (mareea ramane sus).
##
## Rulare (ca SCENA: autoload-urile nu se rezolva cu --script):
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeLapEvents.tscn
##   ... -- --sabotaj=NUME   (fiecare trebuie sa PICE contractul lui)
##
## Contractele si sabotajele lor:
##   A. O SINGURA DATA, LA TURUL LUI: `LapEvent` (sintetic) porneste exact cand
##      incepe turul lui (-1 = ultimul; N explicit), nu inainte, nu dupa sosire,
##      si nu a doua oara (o trecere repetata a liniei, o repunere).
##        --sabotaj=dublu    starea „a pornit" stearsa intre tururi
##   B. STINS: in contratimpul de cariera, in turul ghidat, intr-o cursa de un
##      tur si cu comutatorul global (`GameState.lap_events_enabled`).
##        --sabotaj=poarta   starile de stingere nu se mai aplica
##   C. STROMBOLI BIT CU BIT: in Race-ul real, lava (cele trei limbi) are dupa
##      fiecare trecere a liniei exact stadiul de dinainte de generalizare
##      (`min(tururi_incheiate / laps_per_stage, 2)`), iar GO-ul (turul 1, nou
##      in contract) nu o misca; `shortcut_open` si `branch_is_open` la fel.
##        --sabotaj=lava     GO-ul numarat ca tur de lava
##   D. PLOAIA TINUTA: `RainCycle.hold_rain` (din uscat, din zvantare, din
##      ploaie) trece prin telegraph inainte de ploaie, fara salt de
##      `rain_factor`, si apoi nu se mai usuca (300 s); fara zavor ciclul se
##      usuca (martor); `force_clock` ramane unealta de sonda (opreste ceasul).
##        --sabotaj=ploaie_sare   ploaia fortata direct (`force_clock`), fara zavor
##        --sabotaj=ploaie_usuca  zavorul ridicat dupa 30 s
##   E. MAREEA TINUTA: `TideHazard.hold_phase(SUS)` din JOS / COBOARA / URCA
##      parcurge URCA fara salt de nivel si ramane SUS (300 s) cu
##      `shortcut_open() == false`; `hold_phase(JOS)` invers ramane JOS, deschis;
##      fazele de tranzitie sunt refuzate; fara zavor mareea coboara (martor).
##        --sabotaj=maree_sare    ceasul sarit direct in SUS (`set_clock`)
##        --sabotaj=maree_scapa   zavorul ridicat dupa ce a ajuns sus
##   F. ERUPTIA STRANSA IN MIJLOCUL CICLULUI (Stromboli real, cele 5 bombe): o
##      perioada noua ceruta in orice punct al ciclului nu face nicio bomba sa
##      treaca peste drum fara bubuit cu `telegraph` .. `telegraph + fereastra`
##      inainte, nu teleporteaza o bomba din mijlocul traseului, nu dubleaza un
##      bubuit, si ajunge sa fie aplicata.
##        --sabotaj=eruptie_pe_loc  perioada scrisa pe loc (setter-ul vechi)
##   G. CABLAJUL IN CURSA REALA (Stromboli, 5 tururi): evenimentul pistei
##      porneste la ultimul tur si numai acolo, cere perioada lui, iar dupa
##      intarziere mesajul din centru e anuntul tradus.
##        --sabotaj=fara_anunt  anuntul golit inainte de turul lui
##   H. SCENELE: Track11/16/22 au fiecare un `LapEvent` cu tinta reala, cu
##      metoda / proprietatea existenta, pe ultimul tur, iar anuntul e in POT.
##
## Nu atinge save-ul real: nicio trecere a liniei nu scrie record (`_lap_start_ms`
## e stins inainte de fiecare), cursa nu se termina.

const RACE_SCENE := "res://scenes/race/Race.tscn"
const POT := "res://localization/toy_racer.pot"
const DT: float = 1.0 / 60.0
## Sub atatea verificari verdictul pica: o sectiune sarita = garda oarba.
const MIN_CHECKS := 60
const SCENES := {
	"res://scenes/tracks/Track11.tscn": "THE VOLCANO WAKES!",
	"res://scenes/tracks/Track16.tscn": "STORM INCOMING!",
	"res://scenes/tracks/Track22.tscn": "TIDE RISING!",
}

var _sabotage: String = ""
var _fail: int = 0
var _checks: int = 0
var _race: Race


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	await get_tree().process_frame
	_check_once()
	_check_gates()
	await _check_rain()
	_check_tide()
	_check_scenes()
	await _load_race()
	await _check_lava_and_wiring()
	await _check_eruption()
	print("")
	if _checks < MIN_CHECKS:
		_ok(false, "doar %d verificari (minim %d): o sectiune a fost sarita" % [_checks, MIN_CHECKS])
	if _fail == 0:
		print("VERDICT: OK — evenimente de tur: o data, stinse unde trebuie, lava neschimbata, zavoare cu telegraph, eruptie fara salt (%d verificari)" % _checks)
	else:
		print("VERDICT: PROBLEMA — %d verificari picate din %d" % [_fail, _checks])
	get_tree().paused = false
	get_tree().quit(0 if _fail == 0 else 1)


func _ok(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_fail += 1
	print("  %s %s" % ["ok  " if cond else "PICA", what])


# ================================================================ A. o data

## Un LapEvent pe un nod de jucarie cu o proprietate numarata.
func _toy_event(on_lap: int) -> Array:
	var holder := Node.new()
	holder.set_meta(&"hits", 0)
	add_child(holder)
	var ev := LapEvent.new()
	ev.on_lap = on_lap
	ev.target = NodePath("..")
	ev.property = &"name"
	ev.value = "Atins"
	ev.announce_delay_s = 0.0
	holder.add_child(ev)
	ev.fired.connect(func() -> void: holder.set_meta(&"hits", int(holder.get_meta(&"hits")) + 1))
	return [holder, ev]


## Plimba evenimentul prin toate tururile unei curse de `total` tururi (GO,
## fiecare trecere, apoi sosirea si o trecere repetata). Intoarce turul (lap_no)
## la care a pornit fiecare data.
func _walk(ev: LapEvent, holder: Node, total: int) -> Array[int]:
	var at: Array[int] = []
	var laps: Array[int] = []
	for lap in range(1, total + 2):
		laps.append(lap)
	laps.append(total) # aceeasi linie trecuta din nou (repunere inapoi peste linie)
	for lap in laps:
		if _sabotage == "dublu":
			ev._fired = false
		var before := int(holder.get_meta(&"hits"))
		ev.on_lap_started(lap, total)
		if int(holder.get_meta(&"hits")) > before:
			at.append(lap)
	return at


func _check_once() -> void:
	print("A. LapEvent porneste o singura data, la turul lui")
	GameState.lap_events_enabled = true
	GameState.tutorial_run = false
	for c: Array in [[-1, 3, 3], [-1, 5, 5], [2, 3, 2], [1, 3, 1], [4, 3, -1]]:
		var pair := _toy_event(int(c[0]))
		var holder := pair[0] as Node
		var ev := pair[1] as LapEvent
		var at := _walk(ev, holder, int(c[1]))
		var want: Array[int] = []
		if int(c[2]) > 0:
			want.append(int(c[2]))
		_ok(at == want, "on_lap=%d, %d tururi: a pornit la %s (asteptat %s)" % [c[0], c[1], at, want])
		if int(c[2]) > 0:
			_ok(holder.name == "Atins", "  efectul (proprietatea) s-a aplicat pe tinta")
		holder.free()
	# Varianta „metoda", cu argumente.
	var holder2 := Node.new()
	add_child(holder2)
	var ev2 := LapEvent.new()
	ev2.target = NodePath("..")
	ev2.method = &"set_meta"
	ev2.args = [&"semn", 7]
	ev2.announce_delay_s = 0.0
	holder2.add_child(ev2)
	ev2.on_lap_started(3, 3)
	_ok(int(holder2.get_meta(&"semn", 0)) == 7, "varianta metoda: set_meta(semn, 7) chemata pe tinta")
	holder2.free()


# ================================================================ B. stins

func _check_gates() -> void:
	print("B. stins in contratimp, in turul ghidat, la un tur si cu comutatorul")
	var cases := ["contratimp", "tutorial", "un_tur", "comutator"]
	for g: String in cases:
		var pair := _toy_event(-1)
		var holder := pair[0] as Node
		var ev := pair[1] as LapEvent
		var total := 3
		var was_active := Career.active
		var was_mode := Career.active_mode
		if _sabotage != "poarta":
			match g:
				"contratimp":
					Career.active = true
					Career.active_mode = Career.Mode.TIME_TRIAL
				"tutorial":
					GameState.tutorial_run = true
				"un_tur":
					total = 1
				"comutator":
					GameState.lap_events_enabled = false
		var at := _walk(ev, holder, total)
		Career.active = was_active
		Career.active_mode = was_mode
		GameState.tutorial_run = false
		GameState.lap_events_enabled = true
		_ok(at.is_empty(), "%s: n-a pornit (pornit la %s)" % [g, at])
		holder.free()
	# Martor: aceleasi conditii, toate aprinse, porneste.
	var pair2 := _toy_event(-1)
	_ok(_walk(pair2[1] as LapEvent, pair2[0] as Node, 3) == [3], "martor: cursa rapida de 3 tururi porneste la 3")
	(pair2[0] as Node).free()


# ================================================================ D. ploaia

## Un RainCycle fara pista si fara mediu (sonda pornita inaintea cursei), cu
## ceasul condus de mana, cadru cu cadru.
func _rain_at(clock: float) -> RainCycle:
	var rc := RainCycle.new()
	rc.screen_rain = false
	add_child(rc)
	rc.set_process(false)
	rc.force_clock(clock)
	rc.set_process(false)
	return rc


func _check_rain() -> void:
	print("D. RainCycle.hold_rain: telegraph inainte de ploaie, apoi ramane")
	await get_tree().process_frame
	for start: Array in [["uscat", 60.0], ["zvantare la jumatate", 32.5], ["ploaie", 10.0],
			["telegraph", 2.0]]:
		var rc := _rain_at(float(start[1]))
		var f0 := rc.rain_factor
		if _sabotage == "ploaie_sare":
			rc.force_clock(rc.telegraph + 0.1)
		else:
			rc.hold_rain()
		rc.hold_rain() # idempotent
		var f1 := rc._factor_at(rc._clock)
		var jump0 := absf(f1 - f0)
		var max_step := 0.0
		var prev := rc._factor_at(rc._clock)
		var tele_s := 0.0
		var first_rain := -1.0
		var left_rain := false
		var t := 0.0
		while t < 300.0:
			if _sabotage == "ploaie_usuca" and absf(t - 30.0) < DT * 0.5:
				rc.release_rain()
			rc._process(DT)
			t += DT
			max_step = maxf(max_step, absf(rc.rain_factor - prev))
			prev = rc.rain_factor
			if rc.phase == RainCycle.Phase.TELEGRAPH and first_rain < 0.0:
				tele_s += DT
			if rc.phase == RainCycle.Phase.RAIN and first_rain < 0.0:
				first_rain = t
			elif first_rain >= 0.0 and rc.phase != RainCycle.Phase.RAIN:
				left_rain = true
		var need_tele := (1.0 - f0) * rc.telegraph if f0 < 1.0 else 0.0
		_ok(jump0 < 0.001, "%s: fara salt la zavor (rain_factor %.2f -> %.2f)" % [
			start[0], f0, f1])
		_ok(first_rain >= 0.0 and tele_s >= need_tele - 2.0 * DT,
			"%s: %.2f s de telegraph inainte de ploaie (cerut %.2f)" % [start[0], tele_s, need_tele])
		_ok(max_step <= DT / rc.telegraph + 0.001,
			"%s: rain_factor urca lin (pas maxim %.4f / cadru)" % [start[0], max_step])
		_ok(not left_rain and rc.rain_factor > 0.999,
			"%s: 300 s mai tarziu inca ploua (factor %.2f, a iesit=%s)" % [start[0], rc.rain_factor, left_rain])
		rc.free()
	# Martor: fara zavor, ploaia trece in zvantare.
	var w := _rain_at(10.0)
	var dried := false
	for _i in int(40.0 / DT):
		w._process(DT)
		dried = dried or w.phase == RainCycle.Phase.DRY_OUT
	_ok(dried, "martor: fara zavor ploaia trece in zvantare")
	# Unealta de sonda neschimbata: force_clock opreste ceasul si sare.
	w.set_process(true)
	w.hold_rain()
	w.force_clock(0.0)
	_ok(not w.is_processing() and w.phase == RainCycle.Phase.TELEGRAPH and w.rain_factor == 0.0,
		"force_clock(0) ramane unealta de sonda: ceas oprit, telegraph, factor 0")
	w.free()


# ================================================================ E. mareea

func _tide_at(u_frac: float) -> TideHazard:
	var td := TideHazard.new()
	td.period = 80.0
	td.phase = 0.0
	var sum := td.low_frac + td.rise_frac + td.high_frac + td.fall_frac
	td.set_clock(u_frac * sum / sum * td.period) # u_frac = fractie din ciclu
	td._advance(0.0)
	return td


## Fractia de ciclu de la mijlocul fazei `ph`.
func _mid(td: TideHazard, ph: int) -> float:
	var sum := td.low_frac + td.rise_frac + td.high_frac + td.fall_frac
	var a := 0.0
	var b := td.rise_frac
	match ph:
		TideHazard.Phase.SUS:
			a = td.rise_frac
			b = a + td.high_frac
		TideHazard.Phase.COBOARA:
			a = td.rise_frac + td.high_frac
			b = a + td.fall_frac
		TideHazard.Phase.JOS:
			a = td.rise_frac + td.high_frac + td.fall_frac
			b = sum
	return (a + b) * 0.5 / sum


func _check_tide() -> void:
	print("E. TideHazard.hold_phase: drumul normal pana in faza, apoi ramane")
	var probe := TideHazard.new()
	var rise_s := probe.period * probe.rise_frac / (probe.low_frac + probe.rise_frac
		+ probe.high_frac + probe.fall_frac)
	_ok(not probe.hold_phase(TideHazard.Phase.URCA) and not probe.is_held(),
		"faza de tranzitie (URCA) refuzata ca tinta")
	probe.free()
	for spec: Array in [
			[TideHazard.Phase.SUS, TideHazard.Phase.JOS, "SUS din JOS"],
			[TideHazard.Phase.SUS, TideHazard.Phase.COBOARA, "SUS din COBOARA"],
			[TideHazard.Phase.SUS, TideHazard.Phase.URCA, "SUS din URCA"],
			[TideHazard.Phase.JOS, TideHazard.Phase.SUS, "JOS din SUS"],
			[TideHazard.Phase.JOS, TideHazard.Phase.URCA, "JOS din URCA"]]:
		var target := int(spec[0])
		var lead := TideHazard.Phase.URCA if target == TideHazard.Phase.SUS else TideHazard.Phase.COBOARA
		var td := TideHazard.new()
		var m := _mid(td, int(spec[1]))
		td.free()
		td = _tide_at(m)
		var l0 := td.tide_level()
		if _sabotage == "maree_sare":
			var sum := td.low_frac + td.rise_frac + td.high_frac + td.fall_frac
			var u := td.rise_frac + 0.01 if target == TideHazard.Phase.SUS \
				else td.rise_frac + td.high_frac + td.fall_frac + 0.01
			td.set_clock(u / sum * td.period)
		td.hold_phase(target)
		td._advance(0.0)
		var l1 := td.tide_level()
		var jump0 := absf(l1 - l0)
		var lead_s := 0.0
		var reached := -1.0
		var left := false
		var max_step := 0.0
		var prev := td.tide_level()
		var t := 0.0
		var open_bad := false
		while t < 300.0:
			td._advance(DT)
			t += DT
			max_step = maxf(max_step, absf(td.tide_level() - prev))
			prev = td.tide_level()
			if reached < 0.0 and td.tide_phase() == lead:
				lead_s += DT
			if reached < 0.0 and int(td.tide_phase()) == target:
				reached = t
				if _sabotage == "maree_scapa":
					td.release_hold()
			elif reached >= 0.0:
				left = left or int(td.tide_phase()) != target
				open_bad = open_bad or td.shortcut_open() != (target == TideHazard.Phase.JOS)
		var need := (1.0 - l0) * rise_s if target == TideHazard.Phase.SUS else l0 * rise_s
		_ok(jump0 < 0.001, "%s: fara salt de nivel la zavor (%.2f -> %.2f)" % [spec[2], l0, l1])
		_ok(reached >= 0.0 and lead_s >= need - 2.0 * DT,
			"%s: %.1f s in faza de dinainte (cerut %.1f) pana la tinta" % [spec[2], lead_s, need])
		_ok(max_step <= DT / rise_s + 0.001, "%s: nivelul se misca lin (pas %.4f)" % [spec[2], max_step])
		_ok(reached >= 0.0 and not left and not open_bad,
			"%s: 300 s in tinta, scurtatura %s tot timpul" % [spec[2],
				"deschisa" if target == TideHazard.Phase.JOS else "INCHISA"])
		td.free()
	# Martor: fara zavor apa coboara (banda se redeschide).
	var w := _tide_at(_mid(TideHazard.new(), TideHazard.Phase.SUS))
	var opened := false
	for _i in int(60.0 / DT):
		w._advance(DT)
		opened = opened or w.shortcut_open()
	_ok(opened, "martor: fara zavor scurtatura se redeschide")
	w.free()


# ================================================================ H. scenele

func _check_scenes() -> void:
	print("H. scenele pilot: LapEvent cu tinta reala si anunt tradus")
	var pot := FileAccess.get_file_as_string(POT)
	for path: String in SCENES:
		var root := (load(path) as PackedScene).instantiate()
		var found: Array[LapEvent] = []
		for n in root.find_children("*", "", true, false):
			if n is LapEvent:
				found.append(n as LapEvent)
		_ok(found.size() == 1, "%s: %d LapEvent" % [path.get_file(), found.size()])
		for ev in found:
			var tg := ev.get_node_or_null(ev.target)
			var has := false
			if tg != null:
				has = tg.has_method(ev.method) if ev.method != &"" else (ev.property in tg)
			_ok(tg != null and has, "  tinta %s (%s) are %s" % [ev.target,
				tg.get_class() if tg != null else "LIPSA", ev.method if ev.method != &"" else ev.property])
			_ok(ev.on_lap == -1, "  porneste pe ultimul tur (on_lap = %d)" % ev.on_lap)
			_ok(ev.announce == String(SCENES[path]) and pot.contains("msgid \"%s\"" % ev.announce),
				"  anuntul \"%s\" e in POT" % ev.announce)
		root.free()


# ================================================================ cursa reala

func _load_race() -> void:
	GameState.track_scene_override = ""
	GameState.champ_active = false
	GameState.tutorial_run = false
	GameState.lap_events_enabled = true
	GameState.lap_events_total_override = -1
	GameState.selected_track = TrackInfo.index_of_id(&"stromboli")
	GameState.total_laps = 5
	_race = (load(RACE_SCENE) as PackedScene).instantiate() as Race
	_race.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_race)
	get_tree().paused = true
	for _i in 4:
		await get_tree().process_frame
	print("  cursa: %s, %d masini" % [GameState.track_label(GameState.selected_track), _race.cars.size()])


func _lavas() -> Array[LavaFlowHazard]:
	var out: Array[LavaFlowHazard] = []
	for n in _race.track.find_children("*", "LavaFlowHazard", true, false):
		out.append(n as LavaFlowHazard)
	return out


func _stages() -> Array[int]:
	var s: Array[int] = []
	for lv in _lavas():
		s.append(lv.current_stage())
	return s


## Ce dadea codul de dinainte (`on_lap_completed` o data per trecere).
func _old_stage(lv: LavaFlowHazard, completed: int) -> int:
	return mini(completed / lv.laps_per_stage, lv.stage_nodes.size() - 1)


func _check_lava_and_wiring() -> void:
	print("C. Stromboli: lava are aceleasi stadii la aceleasi tururi")
	var lavas := _lavas()
	_ok(lavas.size() == 3, "trei limbi de lava pe pista (%d)" % lavas.size())
	var ev: LapEvent = null
	for n in _race.track.find_children("*", "", true, false):
		if n is LapEvent:
			ev = n as LapEvent
	_ok(ev != null, "LapEvent-ul Stromboli e in cursa")
	var cycle: EruptionCycle = null
	for n in _race.track.find_children("*", "EruptionCycle", true, false):
		cycle = n as EruptionCycle
	var fired_at: Array[int] = []
	if ev != null:
		ev.fired.connect(func() -> void: fired_at.append(int(_race._progress[0].laps) + 1))
		if _sabotage == "fara_anunt":
			ev.announce = ""
	var all_ok := true
	for lv in lavas:
		all_ok = all_ok and lv.current_stage() == 0
	_race._go()
	if _sabotage == "lava":
		for lv in lavas:
			lv.on_lap_completed()
	var go_ok := true
	for lv in lavas:
		go_ok = go_ok and lv.current_stage() == _old_stage(lv, 0)
	_ok(all_ok and go_ok, "la incarcare si dupa GO: stadiul 0 pe toate (%s)" % [_stages()])
	_ok(fired_at.is_empty(), "GO (turul 1 din 5) nu porneste evenimentul de ultim tur")
	for lap in range(1, 5):
		_race._lap_start_ms = -1 # fara record de tur scris pe disc
		_race._progress[0].laps = lap
		_race._on_player_lap(lap)
		var same := true
		var open_same := true
		for lv in lavas:
			same = same and lv.current_stage() == _old_stage(lv, lap)
			open_same = open_same and lv.shortcut_open() == (_old_stage(lv, lap) < lv.closed_from_stage)
		var br := _race.track.branch_is_open(lavas[0].branch_index)
		_ok(same and open_same and br == lavas[0].shortcut_open(),
			"dupa turul %d: stadii %s (vechiul cod: %d), scurtatura %s" % [lap, _stages(),
				_old_stage(lavas[0], lap), "deschisa" if br else "INCHISA"])
	print("G. cablajul in cursa reala")
	_ok(fired_at == [5], "evenimentul a pornit la turul %s (asteptat [5], ultimul din 5)" % [fired_at])
	_ok(cycle != null and (is_equal_approx(cycle.pending_period(), 22.0)
		or is_equal_approx(cycle.period, 22.0)),
		"eruptia a primit perioada noua (in asteptare %.1f, aplicata %.1f)" % [
			cycle.pending_period() if cycle != null else -1.0, cycle.period if cycle != null else -1.0])
	# Anuntul vine dupa intarziere, pe timer pausabil: cursa merge cateva cadre.
	get_tree().paused = false
	var want := tr("THE VOLCANO WAKES!")
	var seen := false
	var early := false
	var t := 0.0
	while t < 2.6:
		await get_tree().physics_frame
		t += DT
		var shown := _race.hud.flash_text()
		if shown == want:
			seen = true
			early = early or t < ev.announce_delay_s - 0.05
	get_tree().paused = true
	_ok(seen and not early, "mesajul din centru: \"%s\" dupa %.1f s" % [want, ev.announce_delay_s if ev else 0.0])


# ================================================================ F. eruptia

## Repune ciclul si bombele la pornire (ceasul 0, perioada 45), cum le lasa
## `_ready`, cu calea veche.
func _reset_cycle(cycle: EruptionCycle) -> void:
	cycle._pending_period = 0.0
	cycle._applying = true
	cycle.period = 45.0
	cycle._applying = false
	cycle._clock = 0.0
	cycle._fired = -1
	cycle._resync()


func _check_eruption() -> void:
	print("F. Stromboli: perioada eruptiei schimbata in mijlocul ciclului")
	var cycle: EruptionCycle = null
	for n in _race.track.find_children("*", "EruptionCycle", true, false):
		cycle = n as EruptionCycle
	var rocks: Array[RockfallHazard] = []
	for n in get_tree().get_nodes_in_group(cycle.hazard_group):
		if n is RockfallHazard:
			rocks.append(n as RockfallHazard)
	_ok(rocks.size() == 5, "cinci bombe in puls (%d)" % rocks.size())
	var win := cycle._quiet_window(45.0)
	print("  fereastra linistita la 45 s: %.2f .. %.2f s; la 22 s: %.2f .. %.2f s" % [
		win.x, win.y, cycle._quiet_window(22.0).x, cycle._quiet_window(22.0).y])
	for i in cycle._deps.size():
		print("    bomba %d: pleaca la %+.2f s fata de puls, in miscare %.2f s" % [
			i, cycle._deps[i], cycle._travels[i]])
	for change_at: float in [1.0, 4.0, 8.0, 15.0, 30.0, 41.9, 43.0]:
		_reset_cycle(cycle)
		var booms: Array[float] = []
		var crossings: Array = [] # [t, timp de la ultimul bubuit]
		var teleports := 0
		var t := 0.0
		# Lambda-urile GDScript prind variabilele locale prin VALOARE: ceasul
		# trece printr-un Array (referinta), altfel fiecare bubuit ar parea la 0.
		var now := [0.0]
		var changed := false
		var cb := func(_i: int) -> void: booms.append(float(now[0]))
		cycle.erupted.connect(cb)
		while t < 120.0:
			# Ceasurile bombelor INAINTE de schimbare: o resincronizare care muta
			# o bomba de pe traseu se vede ca salt fata de pasul ei normal.
			var before: Array[float] = []
			for rk in rocks:
				before.append(rk._time)
			if not changed and t >= change_at:
				changed = true
				if _sabotage == "eruptie_pe_loc":
					cycle._applying = true
					cycle.period = 22.0
					cycle._applying = false
					cycle._resync()
				else:
					cycle.period = 22.0
			cycle._process(DT)
			for i in rocks.size():
				var rk := rocks[i]
				var b := before[i]
				# Bomba sarita de resync (nu pasul ei normal) in timp ce era pe traseu.
				var natural := fposmod(b + DT, rk.period)
				if absf(rk._time - natural) > 0.001 and absf(rk._time - b) > 0.001:
					if b < rk.travel_time() or rk._time < rk.travel_time():
						teleports += 1
				var b2 := rk._time
				rk._physics_process(DT)
				if b2 < rk.cross_time() and rk._time >= rk.cross_time() and rk._time - b2 < 1.0:
					var since := t - (booms[booms.size() - 1] if not booms.is_empty() else -INF)
					if not booms.is_empty():
						crossings.append([t, since])
			t += DT
			now[0] = t
		cycle.erupted.disconnect(cb)
		var bad := 0
		for c: Array in crossings:
			var s := float(c[1])
			if s < cycle.telegraph - 0.1 or s > cycle.telegraph + cycle.burst_window + 0.6:
				bad += 1
		var min_gap := INF
		for i in range(1, booms.size()):
			min_gap = minf(min_gap, booms[i] - booms[i - 1])
		_ok(bad == 0 and teleports == 0 and min_gap > 21.5 and is_equal_approx(cycle.period, 22.0)
			and crossings.size() >= 10,
			"schimbare la %.1f s: %d treceri, %d fara bubuit la timp, %d teleportari, bubuituri la minim %.1f s, perioada %.1f" % [
				change_at, crossings.size(), bad, teleports, min_gap, cycle.period])
