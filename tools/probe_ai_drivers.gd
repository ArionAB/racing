extends Node
## SOFERII ADVERSARILOR (cererea dezvoltatorului, 15 dec 2026): in QUICK RACE si
## in cariera fiecare adversar primeste un sofer tras la sorti, niciodata al
## jucatorului; in WORLD CUP soferul tras pe o masina ramane al ei cat tine
## cupa. Figurinele-placeholder din cutii (blue/red/yellow/green) au iesit.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeAiDrivers.tscn
##   ... -- --sabotaj=<nume>   (fiecare contract are unul care trebuie sa-l pice)
##
## Sabotajele strica ce vede sonda (rezultatul tragerii, figurinele citite de pe
## masini) exact cum l-ar strica bug-ul numit — dovada ca verificarea il prinde.
##
## CONTRACTE:
##   A. TRAGEREA: pentru orice sofer al jucatorului si sute de seed-uri,
##      `fill_ai_drivers` da cate un sofer valid per adversar, fara dubluri si
##      fara al jucatorului; si fiecare sofer ramas iese candva.
##      Sabotaje: `jucator` (al jucatorului pe grila), `dublura`.
##   B. PASTRAREA: soferii dati raman pe slotul lor; doar slotul cu soferul
##      jucatorului, un index stricat sau o dublura primesc altul.
##      Sabotaj: `pastrare` (se trage totul din nou).
##   C. CURSA RAPIDA REALA (Race.tscn, 5 adversari pe caroserii deschise): pe
##      jucator e soferul ales, pe adversari figurine din DRIVER_DATA, distincte,
##      niciuna a jucatorului; o cursa noua trage din nou.
##      Sabotaje: `implicit` (adversarii pe soferul implicit), `fix` (aceeasi
##      tragere la fiecare cursa).
##   D. CUPA: soferii trasi la start raman aceiasi pe fiecare cursa si trec prin
##      save (CONTINUE); daca jucatorul isi alege soferul unui adversar, doar
##      acel slot se schimba; un save fara soferi sau cu un id necunoscut ramane
##      valid si se completeaza.
##      Sabotaje: `cupa` (tragere noua la fiecare cursa), `save` (soferii nu
##      trec prin save), `strict` (un sofer necunoscut invalideaza cupa).
##   E. PLACEHOLDERII SCOSI: niciun id retras in DRIVER_DATA, CarData n-are
##      `driver_model`, un save cu `driver="blue"` trece curat pe implicit (nu
##      ramane dormant pe disc).
##      Sabotaj: `dormant`.

const ProbeTmp := preload("res://tools/probe_tmp.gd")
const RACE_SCENE := "res://scenes/race/Race.tscn"
const RACE_BENCH := "res://scenes/tracks/Track01.tscn"
const AI := 5
const SEEDS := 300
const MIN_CHECKS := 25
const SABOTAGES: Array[String] = ["jucator", "dublura", "pastrare", "implicit",
	"fix", "cupa", "save", "strict", "dormant"]

var _sabotage: String = ""
var _checks: int = 0
var _fails: Array[String] = []
var _failed_contracts: Dictionary = {}
var _tmp_dir: String = ""
var _real: Dictionary = {}
## Prima tragere vazuta de C, pentru sabotajul `fix`.
var _first_seen: Array[int] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	if _sabotage != "" and not SABOTAGES.has(_sabotage):
		printerr("probe_ai_drivers: sabotaj necunoscut '%s' (stiu: %s)" % [
			_sabotage, ", ".join(SABOTAGES)])
		get_tree().quit(2)
		return
	if _sabotage != "":
		print("SABOTAJ: %s" % _sabotage)
	_real = {
		"settings_path": GameState.settings_path,
		"selected_car": GameState.selected_car,
		"selected_driver": GameState.selected_driver,
		"selected_track": GameState.selected_track,
		"total_laps": GameState.total_laps,
		"ai_count": GameState.ai_count,
		"ai_level": GameState.ai_level,
		"race_ai_level": GameState.race_ai_level,
	}
	_tmp_dir = ProbeTmp.make("ai_drivers")
	WorldCupSave.path_override = _tmp_dir + WorldCupSave.FILE_NAME
	GameState.settings_path = _tmp_dir + "settings.cfg"
	GameState.race_starter = func() -> void: pass
	GameState.ai_count = AI
	GameState.total_laps = 1
	# Toate caroseriile deschise, ca fiecare adversar sa aiba figurina.
	var open: Array[int] = []
	for i in GameState.CAR_DATA.size():
		if (GameState.CAR_DATA[i] as CarData).open_cockpit:
			open.append(i)
	GameState.ai_cars_override = open
	await get_tree().process_frame

	print("== A. tragerea")
	_check_draw()
	print("== B. pastrarea")
	_check_keep()
	print("== C. cursa rapida reala")
	await _check_quick_race()
	print("== D. cupa")
	await _check_cup()
	print("== E. placeholderii scosi")
	_check_retired()

	_restore()
	_report()


# ------------------------------------------------------------------ utilitare

func _check(contract: String, ok: bool, what: String) -> void:
	_checks += 1
	print("  %s [%s] %s" % ["OK  " if ok else "PICA", contract, what])
	if not ok:
		_fails.append("[%s] %s" % [contract, what])
		_failed_contracts[contract] = true


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## `fill_ai_drivers`, cu sabotajele A/B aplicate pe rezultat.
func _fill(keep: Array[int], player: int, rng: RandomNumberGenerator) -> Array[int]:
	var out := GameState.fill_ai_drivers(keep, player, AI, rng)
	if _sabotage == "jucator":
		out[AI - 1] = player
	elif _sabotage == "dublura":
		out[1] = out[0]
	elif _sabotage == "pastrare" and not keep.is_empty():
		out = GameState.fill_ai_drivers([], player, AI, rng)
	return out


## Valid, distinct, fara `player`. Textul greselii, sau "".
func _problem(drivers: Array[int], player: int) -> String:
	if drivers.size() != AI:
		return "%d soferi pentru %d adversari" % [drivers.size(), AI]
	var seen: Array[int] = []
	for d in drivers:
		if d < 0 or d >= GameState.DRIVER_DATA.size():
			return "index %d in afara DRIVER_DATA" % d
		if d == player:
			return "soferul jucatorului (%d) pe un adversar" % player
		if seen.has(d):
			return "soferul %d de doua ori" % d
		seen.append(d)
	return ""


## Indexul in DRIVER_DATA al figurinei de pe masina, -1 fara figurina, -2
## figurina care nu e din DRIVER_DATA.
func _driver_on(car: Car) -> int:
	var drv := car.get("_driver") as Driver
	if drv == null:
		return -1
	var scene := drv.get("_scene") as PackedScene
	if scene == null:
		return -1
	for i in GameState.DRIVER_DATA.size():
		if (GameState.DRIVER_DATA[i] as DriverData).model.resource_path == scene.resource_path:
			return i
	return -2


## Soferii adversarilor din cursa, in ordinea sloturilor (sabotajele C/D).
func _ai_drivers_in(race: Race) -> Array[int]:
	var out: Array[int] = []
	for i in range(1, race.cars.size()):
		out.append(_driver_on(race.cars[i]))
	if _sabotage == "implicit":
		out.fill(0)
	elif _sabotage == "fix" and not GameState.champ_active:
		if _first_seen.is_empty():
			_first_seen = out.duplicate()
		else:
			out = _first_seen.duplicate()
	elif _sabotage == "cupa" and GameState.champ_active:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		out = GameState.fill_ai_drivers([], GameState.selected_driver, AI, rng)
	return out


func _start_race() -> Race:
	GameState.track_scene_override = RACE_BENCH
	var race := (load(RACE_SCENE) as PackedScene).instantiate() as Race
	add_child(race)
	await _frames(1)
	return race


func _end_race(race: Race) -> void:
	race.queue_free()
	await _frames(2)
	GameState.track_scene_override = ""


# ------------------------------------------------------------- A. tragerea

func _check_draw() -> void:
	var n := GameState.DRIVER_DATA.size()
	_check("A", n > AI, "%d soferi pentru %d adversari + jucator" % [n, AI])
	var first_problem := ""
	var never: Array[int] = []
	for player in n:
		var hits: Array[int] = []
		hits.resize(n)
		for s in SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = s * 7919 + player
			var drivers := _fill([], player, rng)
			var problem := _problem(drivers, player)
			if problem != "" and first_problem == "":
				first_problem = "jucator %d, seed %d: %s" % [player, s, problem]
			for d in drivers:
				if d >= 0 and d < n:
					hits[d] += 1
		for d in n:
			if d != player and hits[d] == 0:
				never.append(d)
	_check("A", first_problem == "", "%d trageri valide, distincte, fara al jucatorului%s"
		% [n * SEEDS, "" if first_problem == "" else " — " + first_problem])
	_check("A", never.is_empty(), "fiecare sofer ramas iese candva (niciodata: %s)" % [never])


# ------------------------------------------------------------ B. pastrarea

func _check_keep() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var keep: Array[int] = [3, 5, 7, 9, 11]
	var player := 0
	var out := _fill(keep, player, rng)
	_check("B", out == keep, "soferi valizi raman pe loc: %s -> %s" % [keep, out])
	# Jucatorul isi alege soferul slotului 2.
	player = 7
	out = _fill(keep, player, rng)
	var others_same := out[0] == 3 and out[1] == 5 and out[3] == 9 and out[4] == 11
	_check("B", others_same and _problem(out, player) == "",
		"doar slotul cu soferul jucatorului se schimba: %s -> %s" % [keep, out])
	# Index stricat si dublura.
	var broken: Array[int] = [4, -1, 4, 999, 6]
	out = _fill(broken, 0, rng)
	_check("B", out[0] == 4 and out[4] == 6 and _problem(out, 0) == "",
		"index stricat si dublura se inlocuiesc, restul raman: %s -> %s" % [broken, out])
	# Lista scurta (save de dinainte): se completeaza.
	var short: Array[int] = [2]
	out = _fill(short, 0, rng)
	_check("B", out[0] == 2 and _problem(out, 0) == "",
		"lista scurta se completeaza: %s -> %s" % [short, out])


# ---------------------------------------------------- C. cursa rapida reala

func _check_quick_race() -> void:
	GameState.champ_active = false
	Career.leave()
	GameState.race_ai_level = -1
	var player := GameState.DRIVER_DATA.size() - 1
	GameState.selected_driver = player
	var draws: Array = []
	for r in 3:
		var race := await _start_race()
		_check("C", race.cars.size() == AI + 1, "cursa %d: %d masini pe grila"
			% [r, race.cars.size()])
		var on_player := _driver_on(race.player)
		_check("C", on_player == player, "cursa %d: pe jucator e soferul ales (%d, vazut %d)"
			% [r, player, on_player])
		var drivers := _ai_drivers_in(race)
		var problem := _problem(drivers, player)
		_check("C", problem == "", "cursa %d: adversarii %s%s" % [r, drivers,
			"" if problem == "" else " — " + problem])
		draws.append(drivers)
		await _end_race(race)
	_check("C", draws[0] != draws[1] or draws[1] != draws[2],
		"fiecare cursa trage din nou: %s" % [draws])


# -------------------------------------------------------------------- D. cupa

func _check_cup() -> void:
	var cup := GameState.WORLD_CUPS[0] as WorldCup
	GameState.ai_level = 2
	GameState.selected_driver = 0
	GameState.start_championship(cup)
	var drawn: Array[int] = GameState.champ_ai_drivers.duplicate()
	_check("D", _problem(drawn, 0) == "", "la start: %s" % [drawn])
	var r0 := await _start_race()
	var seen0 := _ai_drivers_in(r0)
	await _end_race(r0)
	var r1 := await _start_race()
	var seen1 := _ai_drivers_in(r1)
	await _end_race(r1)
	_check("D", seen0 == drawn and seen1 == drawn,
		"aceiasi soferi pe doua curse ale cupei: %s / %s (trasi %s)" % [seen0, seen1, drawn])

	# Save -> aplicatie repornita -> CONTINUE.
	GameState.champ_save_progress()
	var cfg := ConfigFile.new()
	cfg.load(WorldCupSave.path_override)
	var section := WorldCupSave.section_name(cup.id, GameState.race_ai_level)
	var on_disk: Variant = cfg.get_value(section, "drivers", null)
	_check("D", on_disk is Array and (on_disk as Array).size() == AI
		and String((on_disk as Array)[0]) == String((GameState.DRIVER_DATA[drawn[0]] as DriverData).id),
		"pe disc, soferii pe id: %s" % [on_disk])
	GameState.champ_active = false
	GameState.champ_ai_drivers.clear()
	var entry := WorldCupSave.load_entry(cup, 2)
	var loaded: Array[int] = []
	if entry != null and _sabotage != "save":
		loaded = entry.ai_drivers
	_check("D", loaded == drawn, "load_entry: %s (scrisi %s)" % [loaded, drawn])
	GameState.continue_championship(cup, 2)
	if _sabotage == "save":
		GameState.champ_ai_drivers.clear()
	var r2 := await _start_race()
	var seen2 := _ai_drivers_in(r2)
	await _end_race(r2)
	_check("D", seen2 == drawn, "dupa CONTINUE, aceiasi soferi: %s (trasi %s)" % [seen2, drawn])

	# Jucatorul isi alege soferul adversarului din slotul 3.
	GameState.selected_driver = drawn[3]
	var r3 := await _start_race()
	var seen3 := _ai_drivers_in(r3)
	var on_player := _driver_on(r3.player)
	await _end_race(r3)
	var same_rest := true
	for k in AI:
		if k != 3 and seen3[k] != drawn[k]:
			same_rest = false
	_check("D", same_rest and seen3[3] != drawn[3] and on_player == drawn[3]
		and _problem(seen3, drawn[3]) == "",
		"jucatorul ia soferul slotului 3: doar el se schimba (%s -> %s)" % [drawn, seen3])

	# Save de dinainte de soferi, si unul cu un id necunoscut.
	GameState.champ_save_progress()
	cfg = ConfigFile.new()
	cfg.load(WorldCupSave.path_override)
	cfg.erase_section_key(section, "drivers")
	cfg.save(WorldCupSave.path_override)
	entry = WorldCupSave.load_entry(cup, 2)
	_check("D", entry != null and entry.ai_drivers.is_empty(),
		"save fara soferi: cupa ramane valida, soferi de completat")
	var ids: Array = []
	for d in GameState.champ_ai_drivers:
		ids.append(String((GameState.DRIVER_DATA[d] as DriverData).id))
	ids[1] = "blue"
	cfg.set_value(section, "drivers", ids)
	cfg.save(WorldCupSave.path_override)
	entry = WorldCupSave.load_entry(cup, 2)
	if _sabotage == "strict" and entry != null and entry.ai_drivers.has(-1):
		entry = null
	_check("D", entry != null and entry.ai_drivers.size() == AI and entry.ai_drivers[1] == -1
		and entry.ai_drivers[0] == GameState.champ_ai_drivers[0],
		"sofer necunoscut: cupa valida, doar slotul lui de completat (%s)"
		% [entry.ai_drivers if entry != null else "cupa pierduta"])
	if entry != null:
		GameState.continue_championship(cup, 2)
		var r4 := await _start_race()
		var seen4 := _ai_drivers_in(r4)
		await _end_race(r4)
		_check("D", _problem(seen4, GameState.selected_driver) == ""
			and seen4[0] == entry.ai_drivers[0],
			"slotul necunoscut se completeaza la cursa: %s" % [seen4])
	GameState.champ_active = false
	WorldCupSave.erase(cup.id, 2)


# ------------------------------------------------------ E. placeholderii scosi

func _check_retired() -> void:
	var leftover: Array[String] = []
	for res in GameState.DRIVER_DATA:
		if SaveSchema.RETIRED_DRIVER_IDS.has(StringName((res as DriverData).id)):
			leftover.append(String((res as DriverData).id))
	_check("E", leftover.is_empty(), "niciun placeholder in DRIVER_DATA (%s)" % [leftover])
	var with_field: Array[String] = []
	for res in GameState.CAR_DATA:
		for prop in (res as CarData).get_property_list():
			if prop.name == "driver_model":
				with_field.append(String((res as CarData).id))
	_check("E", with_field.is_empty(), "CarData fara driver_model (%s)" % [with_field])
	var f := FileAccess.open(GameState.settings_path, FileAccess.WRITE)
	f.store_string("[meta]\n\nversion=%d\n\n[game]\n\ndriver=\"blue\"\n" % SaveSchema.SETTINGS_VERSION)
	f.close()
	GameState.selected_driver = 3
	GameState.load_settings()
	if _sabotage == "dormant":
		GameState.set("_dormant_driver", &"blue")
	GameState.save_settings()
	var cfg := ConfigFile.new()
	cfg.load(GameState.settings_path)
	var on_disk := String(cfg.get_value("game", "driver", ""))
	var want := String((GameState.DRIVER_DATA[0] as DriverData).id)
	_check("E", GameState.selected_driver == 0 and on_disk == want,
		"save cu driver=\"blue\": implicitul in joc si pe disc (%d, '%s')"
		% [GameState.selected_driver, on_disk])


# --------------------------------------------------------------------- final

func _restore() -> void:
	GameState.settings_path = _real["settings_path"]
	GameState.selected_car = _real["selected_car"]
	GameState.selected_driver = _real["selected_driver"]
	GameState.selected_track = _real["selected_track"]
	GameState.total_laps = _real["total_laps"]
	GameState.ai_count = _real["ai_count"]
	GameState.ai_level = _real["ai_level"]
	GameState.race_ai_level = _real["race_ai_level"]
	GameState.ai_cars_override = []
	GameState.race_starter = Callable()
	GameState.champ_active = false
	WorldCupSave.path_override = ""
	ProbeTmp.remove(_tmp_dir)


func _exit_tree() -> void:
	if _tmp_dir != "":
		ProbeTmp.remove(_tmp_dir)


func _report() -> void:
	print("")
	print("verificari: %d" % _checks)
	for f in _fails:
		print("  PICAT: %s" % f)
	var ok := _fails.is_empty() and _checks >= MIN_CHECKS
	if _checks < MIN_CHECKS:
		print("  PICAT: doar %d verificari (minim %d)" % [_checks, MIN_CHECKS])
	if _sabotage != "":
		print("contracte picate: %s" % ", ".join(_failed_contracts.keys()))
	print("VERDICT: %s" % ("OK" if ok else "PICA"))
	get_tree().quit(0 if ok else 1)
