extends Node
## Vocile a patru hazarde care erau mute (dec 2026, sunetele alese de dezvoltator in
## tonomat): fumarola (Stromboli), tromba (Okinawa), podul de franghie (Machu
## Picchu) si drumul de pontoane (Ha Long).
##
## Pe clasele REALE, construite cum le construieste jocul: fumarola cu valorile din
## Track11 (nodurile din .tscn nu-i schimba nimic), tromba cu ce-i da
## `Track._build_typhoon`, podul si pontonul cu exporturile din Track15 / Track22.
## Headless foloseste driverul de sunet „dummy" si timpul simulat merge mai repede
## decat ceasul real, deci se afirma pe STARE: jurnalul `AudioManager.sfx_log`
## (nume, pozitie, nivel) pentru lovituri si playerul propriu al hazardului pentru
## bucle (`stream`, `playing`, `volume_db`, `pitch_scale`).
##
## Contractele:
##   1. fumarole_burst: exact un pufait per rafala (pe mai multe rafale), la gura,
##      la `burst_db`; nimic la incarcarea in mijlocul unei rafale.
##   2. spout_lift: exact unul per ridicare, la masina; masina AI cu cel putin 5 dB
##      mai incet; o ridicare departe de ureche nu se aude.
##   3. rope_bridge: bucla pe streamul ei, la mijlocul podului; tace cu podul gol,
##      canta cu o masina reala pe tablier (intrare treptata), se stinge dupa.
##   4. pontoon_roll: bucla pe streamul ei; tace cu masina jucatorului oprita pe
##      ponton si cu o masina AI in mers; canta cu jucatorul in mers, la masina,
##      mai tare si mai sus cand merge mai repede.
## Sabotaj (fiecare trebuie sa dea PROBLEMA): `-- --off=fumarole_burst`,
## `--off=spout_lift`, `--off=rope_bridge`, `--off=pontoon_roll` golesc `*_sfx`-ul
## hazardului respectiv inainte de test.
##
## Ruleaza CA SCENA:
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeHazardVoiceC.tscn

const U := preload("res://tools/probe_audio_util.gd")
const STEP: float = 1.0 / 60.0

var _failed: bool = false
var _off: String = ""
var _cam: Camera3D
## Tot ce a trecut prin `sfx_log`, strans in fiecare cadru: jurnalul are plafon de
## 128 de intrari, iar masinile mai scot si ele sunete cat dureaza o proba.
var _log: Array[Dictionary] = []


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--off="):
			_off = a.substr(6)
	print("")
	print("=== Hazarde: fumarola, tromba, podul de franghie, pontonul ===")
	if _off != "":
		print("  (SABOTAJ: %s)" % _off)
	# Ceas simulat: pool-ul 3D socoteste cand se elibereaza un player dupa el.
	AudioManager.clock = func() -> float: return 30000.0 + float(Engine.get_physics_frames()) * STEP
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	await get_tree().physics_frame
	await _test_fumarole()
	await _test_spout()
	await _test_rope_bridge()
	await _test_pontoon()
	AudioManager.clock = func() -> float: return Time.get_ticks_msec() * 0.001
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


## Un cadru de fizica, cu jurnalul strans si golit.
func _step() -> void:
	await get_tree().physics_frame
	_harvest()


func _harvest() -> void:
	_log.append_array(AudioManager.sfx_log)
	AudioManager.sfx_log.clear()


func _named(sfx: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in _log:
		if e["name"] == sfx:
			out.append(e)
	return out


func _ground(parent: Node, at: Vector3, size: float) -> void:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(size, 1, size)
	cs.shape = sh
	g.add_child(cs)
	parent.add_child(g)
	g.global_position = at + Vector3.DOWN * 0.5


# ------------------------------------------------------------------ fumarola

func _test_fumarole() -> void:
	print("")
	print("-- fumarola (Stromboli): fumarole_burst --")
	var holder := Node3D.new()
	add_child(holder)
	# Doua guri, ca pe coasta: A porneste in liniste (faza 0.5 -> 3.5 s din 7), B
	# porneste in MIJLOCUL unei rafale (faza 0.1 -> 0.7 s din 7, rafala tine 2.2 s).
	var at_a := Vector3(-250.0, 3.0, 180.0)
	var at_b := at_a + Vector3(24.0, 0.0, 0.0)
	var vents: Array[FumaroleHazard] = []
	for spec: Array in [[at_a, 0.5], [at_b, 0.1]]:
		var f := FumaroleHazard.new()
		f.phase = float(spec[1])
		if _off == "fumarole_burst":
			f.burst_sfx = &""
		holder.add_child(f)
		f.global_position = spec[0] as Vector3
		vents.append(f)
	_cam.global_position = at_a + Vector3(12.0, 8.0, 20.0)
	await get_tree().physics_frame
	_log.clear()
	AudioManager.sfx_log.clear()
	var streams_ok := AudioManager.stream(&"fumarole_burst") != null
	# Rafalele se numara din starea aburului, dupa primul tick (vezi gura B).
	var prev: Array[bool] = []
	var edges: Array[Array] = [[], []]
	await _step()
	for f in vents:
		prev.append(f._steam.emitting)
	var load_entries := _named(&"fumarole_burst").size()
	for _t in int(30.0 / STEP):
		await _step()
		for i in vents.size():
			var on: bool = vents[i]._steam.emitting
			if on and not prev[i]:
				edges[i].append(Engine.get_physics_frames())
			prev[i] = on
	var bursts := _named(&"fumarole_burst")
	var per_vent: Array[Array] = [[], []]
	var stray := 0
	for e in bursts:
		var p := e["pos"] as Vector3
		if p.distance_to(at_a) < 1.0:
			per_vent[0].append(e)
		elif p.distance_to(at_b) < 1.0:
			per_vent[1].append(e)
		else:
			stray += 1
	print("  rafale A %d, B %d; fumarole_burst A %d, B %d, in alta parte %d"
		% [edges[0].size(), edges[1].size(), per_vent[0].size(), per_vent[1].size(), stray])
	_check(streams_ok, "fumarole_burst e inregistrat in AudioManager")
	_check(edges[0].size() >= 3, "(control) gura A a suflat cel putin 3 rafale in 30 s")
	_check(load_entries == 0, "gura B, incarcata in mijlocul rafalei: niciun pufait la start")
	_check(not bursts.is_empty() and per_vent[0].size() == edges[0].size()
		and per_vent[1].size() == edges[1].size(),
		"exact un fumarole_burst per rafala, la fiecare gura")
	var timed := true
	for i in 2:
		for e in per_vent[i]:
			var f0 := int(e["frame"])
			if not edges[i].any(func(fr: int) -> bool: return absi(fr - f0) <= 2):
				timed = false
	_check(not bursts.is_empty() and timed, "fiecare pufait cade pe frontul unei rafale (+-2 cadre)")
	_check(not bursts.is_empty() and stray == 0
		and bursts.all(func(e: Dictionary) -> bool: return e["positional"]),
		"pozitional, la gura (sub 1 m), nu in originea lumii")
	_check(not bursts.is_empty() and bursts.all(func(e: Dictionary) -> bool:
		return absf(float(e["db"]) - vents[0].burst_db) < 0.01),
		"la nivelul burst_db (%.1f dB)" % vents[0].burst_db)
	# Departe de ureche: gura sufla, pool-ul nu se atinge.
	_cam.global_position = at_a + Vector3(0.0, 0.0, 400.0)
	_log.clear()
	var far_edges := 0
	for _t in int(8.0 / STEP):
		await _step()
		var on: bool = vents[0]._steam.emitting
		if on and not prev[0]:
			far_edges += 1
		prev[0] = on
	_check(far_edges >= 1 and _named(&"fumarole_burst").filter(func(e: Dictionary) -> bool:
		return (e["pos"] as Vector3).distance_to(at_a) < 1.0).is_empty(),
		"la 400 m de ureche nu se cere nimic (%d rafale)" % far_edges)
	holder.queue_free()
	await get_tree().physics_frame


# -------------------------------------------------------------------- tromba

## Tromba asezata ca in `Track._build_typhoon`, peste o masina oprita pe axa ei.
## Intoarce ridicarile (cadre), intrarile spout_lift si pozitiile masinii.
func _spout_run(is_player: bool, cam_offset: Vector3, seconds: float) -> Dictionary:
	var at := Vector3(400.0, 0.0, 300.0)
	var holder := Node3D.new()
	add_child(holder)
	_ground(holder, at, 240.0)
	var ty := TyphoonHazard.new()
	ty.road_half_width = 7.0
	ty.travel_dir = Vector3.RIGHT
	ty.sweep = 7.0 * 3.2
	ty.phase = 0.0
	ty.water_y = -1.4
	if _off == "spout_lift":
		ty.lift_sfx = &""
	ty.position = at
	holder.add_child(ty)
	var car := U.spawn(holder, is_player, at + Vector3(0.0, 0.7, 0.0))
	_cam.global_position = at + cam_offset
	_log.clear()
	AudioManager.sfx_log.clear()
	var lifts: Array[int] = []
	var car_at: Dictionary = {}
	var was := false
	for _t in int(seconds / STEP):
		await _step()
		var fr := Engine.get_physics_frames()
		car_at[fr] = car.global_position
		# Prinsa = in aer SAU in pauza de dupa. Fara pista (`car.track == null`)
		# tromba o trece din `_lofted` in `_cooldown` chiar in tick-ul prinderii,
		# deci doar `_lofted` n-ar vedea-o niciodata.
		var now: bool = ty._lofted.has(car) or ty._cooldown.has(car)
		if now and not was:
			lifts.append(fr)
		was = now
	var out := {"lifts": lifts, "hits": _named(&"spout_lift"), "car_at": car_at,
		"lift_db": ty.lift_db, "ai_off": ty.lift_ai_offset_db}
	holder.queue_free()
	await get_tree().physics_frame
	return out


func _test_spout() -> void:
	print("")
	print("-- tromba (Okinawa): spout_lift --")
	_check(AudioManager.stream(&"spout_lift") != null, "spout_lift e inregistrat in AudioManager")
	var near := Vector3(0.0, 8.0, 16.0)
	var r_pl := await _spout_run(true, near, 25.0)
	var r_ai := await _spout_run(false, near, 25.0)
	for pair: Array in [["jucator", r_pl], ["AI", r_ai]]:
		var r: Dictionary = pair[1]
		var lifts: Array = r["lifts"]
		var hits: Array = r["hits"]
		print("  %s: ridicari %d, spout_lift %d" % [pair[0], lifts.size(), hits.size()])
		_check(lifts.size() >= 2, "(control, %s) tromba a ridicat masina de cel putin 2 ori" % pair[0])
		_check(not hits.is_empty() and hits.size() == lifts.size(),
			"%s: exact un spout_lift per ridicare" % pair[0])
		var timed := true
		var placed := true
		for e in hits:
			var f0 := int(e["frame"])
			if not lifts.any(func(fr: int) -> bool: return absi(fr - f0) <= 2):
				timed = false
			var cp: Variant = (r["car_at"] as Dictionary).get(f0)
			if cp == null:
				cp = (r["car_at"] as Dictionary).get(f0 + 1)
			if cp == null or (e["pos"] as Vector3).distance_to(cp as Vector3) > 3.0 \
					or not bool(e["positional"]):
				placed = false
		_check(not hits.is_empty() and timed, "%s: in clipa ridicarii (+-2 cadre)" % pair[0])
		_check(not hits.is_empty() and placed,
			"%s: pozitional, la masina (sub 3 m), nu la tromba sau in origine" % pair[0])
	var db_pl := float((r_pl["hits"] as Array)[0]["db"]) if not (r_pl["hits"] as Array).is_empty() else NAN
	var db_ai := float((r_ai["hits"] as Array)[0]["db"]) if not (r_ai["hits"] as Array).is_empty() else NAN
	_check(not is_nan(db_pl) and absf(db_pl - float(r_pl["lift_db"])) < 0.01,
		"jucatorul la nivel plin, lift_db (%.1f dB)" % db_pl)
	_check(not is_nan(db_pl) and not is_nan(db_ai) and db_ai <= db_pl - 5.0,
		"masina AI cu cel putin 5 dB mai incet (%.1f vs %.1f dB)" % [db_ai, db_pl])
	var r_far := await _spout_run(false, Vector3(0.0, 8.0, 300.0), 6.0)
	print("  AI departe: ridicari %d, spout_lift %d" % [(r_far["lifts"] as Array).size(),
		(r_far["hits"] as Array).size()])
	_check((r_far["lifts"] as Array).size() >= 1 and (r_far["hits"] as Array).is_empty(),
		"ridicare la 300 m de ureche: nu se aude")


# ------------------------------------------------------------ podul de franghie

func _test_rope_bridge() -> void:
	print("")
	print("-- podul de franghie (Machu Picchu): rope_bridge --")
	var holder := Node3D.new()
	add_child(holder)
	var at := Vector3(300.0, 40.0, -200.0)
	var br := RopeBridgeHazard.new()
	# Exporturile din Track15.tscn (nodul PodFranghie).
	br.near_end = Vector3(17.12, 0.0, -0.01)
	br.far_end = Vector3(-17.12, 0.0, -0.04)
	br.deck_width = 11.0
	if _off == "rope_bridge":
		br.creak_sfx = &""
	br.position = at
	holder.add_child(br)
	_cam.global_position = at + Vector3(0.0, 10.0, 25.0)
	var p: AudioStreamPlayer3D = br._creak
	var mid := br.deck_point_global(0.5)
	_check(p != null and p.stream == AudioManager.stream(&"rope_bridge"),
		"bucla podului e pe streamul rope_bridge")
	_check(p != null and p.global_position.distance_to(mid) < 2.0
		and p.global_position.length() > 100.0,
		"bucla sta la mijlocul tablierului, nu in originea lumii")
	# Pod gol.
	var empty_playing := 0
	for _t in int(1.5 / STEP):
		await _step()
		if p != null and p.playing:
			empty_playing += 1
	_check(p != null and empty_playing == 0, "pod gol: bucla tace (%d cadre cantand)" % empty_playing)
	# O masina reala pe tablier, la mijloc.
	var car := U.spawn(holder, true, mid + Vector3.UP * 1.0)
	var on_deck := 0
	var first_db := INF
	for _t in int(1.2 / STEP):
		await _step()
		if br.cars_on_deck().has(car):
			on_deck += 1
		if p != null and p.playing and first_db == INF:
			first_db = p.volume_db
	print("  masina pe tablier %d cadre; primul volum %.1f dB, apoi %.1f dB (creak_db %.1f)"
		% [on_deck, first_db, p.volume_db if p != null else NAN, br.creak_db])
	_check(on_deck > 30, "(control) podul vede masina pe tablier")
	_check(p != null and p.playing, "cu o masina pe tablier bucla canta")
	_check(p != null and absf(p.volume_db - br.creak_db) < 0.5, "dupa intrare, la creak_db")
	_check(first_db < br.creak_db - 6.0, "intra treptat (primul cadru cu %.1f dB sub nivel)"
		% (br.creak_db - first_db))
	# Masina pleaca de pe pod.
	car.queue_free()
	var still := 0
	var stopped_at := -1
	for i in int(1.0 / STEP):
		await _step()
		if p != null and p.playing:
			still = i + 1
		elif stopped_at < 0:
			stopped_at = i
	print("  dupa plecare: a mai cantat %d cadre" % still)
	_check(p != null and not p.playing, "masina plecata: bucla s-a oprit")
	_check(still >= 3 and still <= 40, "iese treptat, nu taiat (%.2f s)" % (float(still) * STEP))
	holder.queue_free()
	await get_tree().physics_frame


# --------------------------------------------------------------------- pontonul

func _pontoon_drive(pt: PontoonRoadHazard, car: Car, speed: float, seconds: float) -> Dictionary:
	var on := 0
	var any_playing := false
	for _t in int(seconds / STEP):
		U.pin_speed(car, speed)
		await _step()
		if pt.cars_on_deck().has(car):
			on += 1
		if pt._roll != null and pt._roll.playing:
			any_playing = true
	var p: AudioStreamPlayer3D = pt._roll
	return {"on": on, "any": any_playing, "playing": p != null and p.playing,
		"db": p.volume_db if p != null else NAN, "pitch": p.pitch_scale if p != null else NAN,
		"pos": p.global_position if p != null else Vector3.ZERO, "car": car.global_position}


func _test_pontoon() -> void:
	print("")
	print("-- drumul de pontoane (Ha Long): pontoon_roll --")
	var holder := Node3D.new()
	add_child(holder)
	var at := Vector3(-300.0, 30.0, -400.0)
	var pt := PontoonRoadHazard.new()
	# Exporturile din Track22.tscn (nodul Ponton1).
	pt.near_end = Vector3(-2.374, 0.0, -21.366)
	pt.far_end = Vector3(2.374, 0.0, 21.366)
	pt.deck_width = 12.0
	pt.wave_phase = 0.0
	pt.plate_count = 7
	if _off == "pontoon_roll":
		pt.roll_sfx = &""
	pt.position = at
	holder.add_child(pt)
	_cam.global_position = at + Vector3(10.0, 8.0, 20.0)
	var p: AudioStreamPlayer3D = pt._roll
	_check(p != null and p.stream == AudioManager.stream(&"pontoon_roll"),
		"bucla pontonului e pe streamul pontoon_roll")
	# Jucatorul, oprit pe ponton, cu botul spre capatul apropiat (-Z).
	var car := U.spawn(holder, true, pt.deck_point_global(0.9) + Vector3.UP * 1.0)
	var r0 := await _pontoon_drive(pt, car, 0.0, 1.0)
	_check(int(r0["on"]) > 30, "(control) pontonul vede masina jucatorului")
	_check(p != null and not bool(r0["any"]), "jucator oprit pe ponton: bucla tace")
	var r1 := await _pontoon_drive(pt, car, 6.0, 1.0)
	var r2 := await _pontoon_drive(pt, car, 20.0, 0.6)
	print("  6 m/s: %.1f dB, ton %.2f; 20 m/s: %.1f dB, ton %.2f"
		% [float(r1["db"]), float(r1["pitch"]), float(r2["db"]), float(r2["pitch"])])
	_check(bool(r1["playing"]) and int(r1["on"]) > 30, "jucator in mers pe ponton: bucla canta")
	_check(bool(r2["playing"]) and float(r2["db"]) > float(r1["db"]) + 3.0,
		"mai repede = mai tare (cu cel putin 3 dB)")
	_check(bool(r2["playing"]) and float(r2["pitch"]) > float(r1["pitch"]) + 0.1,
		"mai repede = ton mai sus")
	_check(p != null and (r2["pos"] as Vector3).distance_to(r2["car"] as Vector3) < 2.0
		and (r2["pos"] as Vector3).length() > 100.0,
		"bucla sta la masina, nu in originea lumii")
	var r3 := await _pontoon_drive(pt, car, 0.0, 1.0)
	_check(p != null and not bool(r3["playing"]), "jucatorul s-a oprit: bucla tace")
	car.queue_free()
	await _step()
	# Un AI care trece in viteza peste acelasi ponton.
	var ai := U.spawn(holder, false, pt.deck_point_global(0.9) + Vector3.UP * 1.0)
	await _pontoon_drive(pt, ai, 0.0, 0.6)
	var ra := await _pontoon_drive(pt, ai, 20.0, 1.0)
	_check(int(ra["on"]) > 20, "(control) pontonul vede masina AI (%d cadre)" % int(ra["on"]))
	_check(p != null and not bool(ra["any"]), "masina AI in mers pe ponton: bucla tace")
	holder.queue_free()
	await get_tree().physics_frame
