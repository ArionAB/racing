extends Node
## Vocile a patru hazarde care erau mute (dec 2026, sunetele alese de dezvoltator in
## tonomat): macaraua, telecabina si pasajul rotativ de pe Chongqing (Track12) si
## mareea de pe Ha Long (Track22).
##
## Hazardele sunt clasele REALE, instantiate direct cu proprietatile pe care le da
## pista lor (Track12: `Macara`, `Telecabina3D`, `PasajRotativ`; Track22: `Maree`).
## Abateri, toate fara efect pe sunet: telecabina are un traseu scurt al sondei (60 m,
## nu curba din Track12), pasajul are `follow_route = false` (fara pista sub el, deci
## drept), iar mareea nu e mulata pe banda (`fit_to_route` cere pista).
##
## Headless are driverul de sunet „dummy” si timpul simulat merge mai repede decat
## ceasul, deci sonda afirma pe STARE: `AudioManager.sfx_log` pentru loviturile si
## contactele trase pe pool, iar pentru bucle playerul propriu al hazardului (stream,
## `playing`, `volume_db`). Ceasul lui AudioManager e inlocuit cu unul simulat.
##
## Verifica, per sunet:
##   crane_motor   bucla pe sarcina, canta tot timpul, merge cu sarcina peste drum;
##   crane_hit     contactul suna cand sarcina prinde masina, la masina; nu suna
##                 cand masina sta departe de cercul sarcinii;
##   cableway_hum  bucla pe cabina, plina cat merge pe cablu, oprita in statii;
##   cableway_dock un clanc per SOSIRE (nu rafala), la statia la care a sosit;
##   span_turn     bucla pe tronson doar cat se roteste, cu rampa la pornire; tace
##                 deschis, inchis si cu ceasul oprit in mijlocul rotatiei;
##   tide_flow     bucla la banda, oprita pe uscat, volumul urca cu nivelul, plina
##                 la apa sus.
## Sabotaj (fiecare TREBUIE sa dea PROBLEMA): `-- --off=<sunet>`, unul din
## crane_motor, crane_hit, cableway_hum, cableway_dock, span_turn, tide_flow —
## goleste `*_sfx` al hazardului inainte de test.
##
## Ruleaza CA SCENA:
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeHazardVoiceA.tscn

const U := preload("res://tools/probe_audio_util.gd")
const CraneScript := preload("res://scenes/hazards/crane_hazard.gd")
const CablewayScript := preload("res://scenes/hazards/cableway_hazard.gd")
const SpanScript := preload("res://scenes/hazards/rotating_span_hazard.gd")
const TideScript := preload("res://scenes/hazards/tide_hazard.gd")
const STEP: float = 1.0 / 60.0
const OFF_NAMES: Array[String] = ["crane_motor", "crane_hit", "cableway_hum",
	"cableway_dock", "span_turn", "tide_flow"]

var _failed: bool = false
var _off: String = ""
var _cam: Camera3D


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--off="):
			_off = a.substr(6)
	print("")
	print("=== Vocile hazardelor (A): macara, telecabina, pasaj rotativ, maree ===")
	if _off != "":
		print("  (SABOTAJ: %s)" % _off)
		_check(OFF_NAMES.has(_off), "numele sabotajului e cunoscut")
	# Ceas simulat: pauzele pool-ului se masoara in timpul jocului, nu in cel real.
	AudioManager.clock = func() -> float: return 30000.0 + float(Engine.get_physics_frames()) * STEP
	U.ground(self)
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	await get_tree().physics_frame
	await _test_crane()
	await _test_cableway()
	await _test_span()
	await _test_tide()
	AudioManager.clock = func() -> float: return Time.get_ticks_msec() * 0.001
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


func _frames(seconds: float) -> int:
	return int(round(seconds / STEP))


func _is_loop(p: AudioStreamPlayer3D) -> bool:
	var wav := p.stream as AudioStreamWAV
	return wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED


func _entries(sfx: StringName) -> Array:
	return AudioManager.sfx_log.filter(func(e: Dictionary) -> bool: return e["name"] == sfx)


## Pozitia inregistrata la cadrul jurnalului (sau la unul vecin).
func _at_frame(rec: Dictionary, frame: int) -> Variant:
	for d in [0, -1, 1, -2, 2]:
		if rec.has(frame + d):
			return rec[frame + d]
	return null


## Verificarile comune ale unei bucle: exista, e streamul cerut, e bucla, sta pe
## piesa care se misca. Intoarce false daca bucla lipseste (restul se sare).
func _loop_wiring(p: AudioStreamPlayer3D, sfx: StringName, parent: Node, part: String) -> bool:
	_check(p != null, "%s: hazardul are bucla" % sfx)
	if p == null:
		return false
	_check(p.stream == AudioManager.stream(sfx), "%s: streamul e cel ales" % sfx)
	_check(_is_loop(p), "%s: streamul e bucla" % sfx)
	_check(p.get_parent() == parent, "%s: playerul e copil al %s" % [sfx, part])
	_check(p.bus == &"SFX", "%s: pe bus-ul SFX" % sfx)
	return true


# ------------------------------------------------------------------ macaraua

func _test_crane() -> void:
	print("")
	print("-- macaraua (Track12 `Macara`) --")
	var crane := CraneScript.new() as CraneHazard
	crane.name = "Macara"
	crane.period = 19.0
	crane.phase = 0.25
	crane.road_half_width = 7.0
	crane.tower_offset = 26.0
	crane.tower_side = -1
	crane.hook_radius = 29.0
	if _off == "crane_motor":
		crane.crane_motor_sfx = &""
	elif _off == "crane_hit":
		crane.crane_hit_sfx = &""
	add_child(crane)
	crane.global_position = Vector3(400.0, 0.0, 0.0)
	await get_tree().physics_frame
	var crossings := crane.crossings()
	var cz: float = float((crossings[0] as Dictionary)["z"]) if not crossings.is_empty() else 0.0
	var cross := crane.to_global(Vector3(0.0, 0.0, cz))
	_cam.global_position = cross + Vector3(0.0, 8.0, 12.0)

	# Motorul: o rotatie intreaga.
	var motor := crane.motor_voice()
	if _loop_wiring(motor, &"crane_motor", crane.load_body(), "sarcinii"):
		var silent := 0
		var far_from_load := 0.0
		var p0 := motor.global_position
		var travel := 0.0
		for f in _frames(crane.period):
			await get_tree().physics_frame
			if not motor.playing:
				silent += 1
			far_from_load = maxf(far_from_load,
				motor.global_position.distance_to(_slab_center(crane)))
			travel = maxf(travel, motor.global_position.distance_to(p0))
		print("  motor: %.1f dB, cadre tacute %d, departe de prefabricat max %.1f m, drum %.1f m"
			% [motor.volume_db, silent, far_from_load, travel])
		_check(silent == 0, "crane_motor canta toata rotatia (bratul nu sta niciodata)")
		_check(is_equal_approx(motor.volume_db, crane.crane_motor_db),
			"crane_motor la nivelul din export (%.1f dB)" % crane.crane_motor_db)
		_check(far_from_load < 3.0, "crane_motor sta la prefabricat (max %.1f m)" % far_from_load)
		_check(travel > 20.0, "crane_motor merge cu sarcina (%.1f m)" % travel)
		_check(motor.global_position.distance_to(Vector3.ZERO) > 100.0,
			"crane_motor e la macara, nu in origine")

	# Contactul. Intai controlul: masina pe axa drumului, departe de cercul sarcinii.
	var away := crane.to_global(Vector3(0.0, 0.7, 60.0))
	var car := U.spawn(self, true, away)
	AudioManager.sfx_log.clear()
	for f in _frames(crane.period + 1.0):
		await get_tree().physics_frame
	var stray := _entries(&"crane_hit").size()
	_check(stray == 0, "crane_hit tace cand masina sta departe de sarcina (%d)" % stray)
	car.queue_free()
	await get_tree().physics_frame

	# Apoi masina oprita fix in punctul in care sarcina traverseaza axa.
	car = U.spawn(self, true, cross + Vector3.UP * 0.7)
	var car_at: Dictionary = {}
	var load_at: Dictionary = {}
	AudioManager.sfx_log.clear()
	for f in _frames(crane.period + 2.0):
		await get_tree().physics_frame
		car_at[Engine.get_physics_frames()] = car.global_position
		load_at[Engine.get_physics_frames()] = _slab_center(crane)
	var hits := _entries(&"crane_hit")
	var t0 := int(hits[0]["frame"]) if not hits.is_empty() else 0
	var rel := PackedStringArray()
	for e: Dictionary in hits:
		rel.append("%.2f" % (float(int(e["frame"]) - t0) * STEP))
	print("  crane_hit x%d (la +%s s), masina dusa la %.1f m de punctul de trecere"
		% [hits.size(), " / +".join(rel), car.global_position.distance_to(cross)])
	_check(car.global_position.distance_to(cross) > 1.5,
		"(control) sarcina chiar a lovit masina")
	_check(not hits.is_empty(), "crane_hit suna cand sarcina prinde masina")
	if not hits.is_empty():
		var at_car := true
		var at_load := true
		for e: Dictionary in hits:
			var cp: Variant = _at_frame(car_at, int(e["frame"]))
			var lp: Variant = _at_frame(load_at, int(e["frame"]))
			if cp == null or lp == null:
				at_car = false
				at_load = false
				continue
			if (e["pos"] as Vector3).distance_to(cp as Vector3) > 3.0:
				at_car = false
			if Vector2((lp as Vector3).x - (cp as Vector3).x,
					(lp as Vector3).z - (cp as Vector3).z).length() > 6.0:
				at_load = false
		_check(hits.all(func(e: Dictionary) -> bool: return e["positional"]), "crane_hit e pozitional")
		_check(at_car, "crane_hit sta la masina (sub 3 m)")
		_check(at_load, "crane_hit suna doar cu prefabricatul langa masina")
		var gap := 1 << 30
		for i in range(1, hits.size()):
			gap = mini(gap, int(hits[i]["frame"]) - int(hits[i - 1]["frame"]))
		_check(hits.size() < 2 or float(gap) * STEP >= crane.hit_cooldown - STEP,
			"crane_hit nu mai des decat pauza loviturii (%d sunete)" % hits.size())
	car.queue_free()
	crane.queue_free()
	await get_tree().physics_frame


## Centrul prefabricatului (colizorul sarcinii), in lume.
func _slab_center(crane: CraneHazard) -> Vector3:
	for c in crane.load_body().get_children():
		var shape := c as CollisionShape3D
		if shape != null and shape.shape is BoxShape3D:
			return shape.global_position
	return crane.load_body().global_position


# ------------------------------------------------------------------ telecabina

func _test_cableway() -> void:
	print("")
	print("-- telecabina (Track12 `Telecabina3D`) --")
	var cw := CablewayScript.new() as CablewayHazard
	cw.name = "Telecabina3D"
	cw.period = 21.0
	cw.travel_time = 12.0
	cw.phase = 0.35
	if _off == "cableway_hum":
		cw.cableway_hum_sfx = &""
	elif _off == "cableway_dock":
		cw.cableway_dock_sfx = &""
	var route := Path3D.new()
	route.name = "Route"
	var rc := Curve3D.new()
	for p in [Vector3(0, 0, 0), Vector3(0, 10, -30), Vector3(0, 15, -60)]:
		rc.add_point(p)
	route.curve = rc
	cw.add_child(route)
	add_child(cw)
	cw.global_position = Vector3(-400.0, 0.0, 0.0)
	_cam.global_position = cw.to_global(Vector3(12.0, 10.0, -30.0))
	await get_tree().physics_frame

	var hum := cw.hum_voice()
	var has_hum := _loop_wiring(hum, &"cableway_hum", cw.body(), "cabinei")
	var fade: float = cw.cableway_hum_fade
	var settle := fade + 0.1
	var prev: int = cw.state()
	var since := 0.0
	var arrivals: Array[Dictionary] = []
	var moving_n := 0
	var moving_bad := 0
	var parked_n := 0
	var parked_bad := 0
	var off_cabin := 0.0
	var p0 := hum.global_position if hum != null else Vector3.ZERO
	var travel := 0.0
	AudioManager.sfx_log.clear()
	for f in _frames(2.0 * cw.period + 1.0):
		await get_tree().physics_frame
		var st: int = cw.state()
		if st != prev:
			if prev == CablewayHazard.State.UP or prev == CablewayHazard.State.DOWN:
				arrivals.append({"frame": Engine.get_physics_frames(), "to": st,
					"at": cw.station_top() if prev == CablewayHazard.State.UP else cw.station_bottom()})
			prev = st
			since = 0.0
		else:
			since += STEP
		if hum == null or since < settle:
			continue
		var moving := st == CablewayHazard.State.UP or st == CablewayHazard.State.DOWN
		if moving:
			moving_n += 1
			if not hum.playing or absf(hum.volume_db - cw.cableway_hum_db) > 0.5:
				moving_bad += 1
		else:
			parked_n += 1
			if hum.playing:
				parked_bad += 1
		off_cabin = maxf(off_cabin, hum.global_position.distance_to(cw.body().global_position))
		travel = maxf(travel, hum.global_position.distance_to(p0))
	if has_hum:
		print("  zumzet: pe cablu %d/%d cadre gresite, in statie %d/%d cadre gresite, departe de cabina max %.1f m, drum %.1f m"
			% [moving_bad, moving_n, parked_bad, parked_n, off_cabin, travel])
		_check(moving_n > 0 and moving_bad == 0,
			"cableway_hum canta plin (%.1f dB) cat cabina merge pe cablu" % cw.cableway_hum_db)
		_check(parked_n > 0 and parked_bad == 0, "cableway_hum e oprit cat cabina sta in statie")
		_check(off_cabin < 6.0 and travel > 30.0, "cableway_hum sta pe cabina si merge cu ea")
	var docks := _entries(&"cableway_dock")
	print("  sosiri %d, cableway_dock x%d" % [arrivals.size(), docks.size()])
	_check(arrivals.size() >= 3, "(control) cabina a sosit de cel putin trei ori")
	_check(not docks.is_empty() and docks.size() == arrivals.size(),
		"cableway_dock: exact unul per sosire (%d / %d)" % [docks.size(), arrivals.size()])
	if not docks.is_empty() and docks.size() == arrivals.size():
		var timed := true
		var placed := true
		for i in docks.size():
			var e: Dictionary = docks[i]
			var a: Dictionary = arrivals[i]
			if absi(int(e["frame"]) - int(a["frame"])) > 2:
				timed = false
			if (e["pos"] as Vector3).distance_to(a["at"] as Vector3) > 1.0:
				placed = false
		_check(timed, "cableway_dock suna in cadrul sosirii, nu pe drum")
		_check(placed, "cableway_dock sta la statia la care a sosit cabina (sus / jos)")
		_check(docks.all(func(e: Dictionary) -> bool: return e["positional"]), "cableway_dock e pozitional")
		_check(is_equal_approx(float(docks[0]["db"]), cw.cableway_dock_db),
			"cableway_dock la nivelul din export (%.1f dB)" % cw.cableway_dock_db)
	cw.queue_free()
	await get_tree().physics_frame


# ------------------------------------------------------------------ pasajul

func _test_span() -> void:
	print("")
	print("-- pasajul rotativ (Track12 `PasajRotativ`) --")
	var span := SpanScript.new() as RotatingSpanHazard
	span.name = "PasajRotativ"
	span.phase = 0.6
	span.road_half_width = 7.2
	span.ramp_run = 30.0
	span.service_width = 6.0
	span.gate_push = 6.0
	span.gate_clearance = 1.2
	if _off == "span_turn":
		span.span_turn_sfx = &""
	add_child(span)
	span.global_position = Vector3(0.0, 0.0, 400.0)
	_cam.global_position = span.to_global(Vector3(10.0, 8.0, 15.0))
	await get_tree().physics_frame

	var v := span.turn_voice()
	var has := _loop_wiring(v, &"span_turn", span.span_body(), "tronsonului")
	var fade: float = span.span_turn_fade
	var settle := fade + 0.05
	var prev: int = span.state()
	var since := 0.0
	var turns := 0
	var starts := 0
	var ramp_ok := true
	var turn_n := 0
	var turn_bad := 0
	var still_n := 0
	var still_bad := 0
	var off_pivot := 0.0
	var was_playing := v != null and v.playing
	# 30 s din faza 0.6 (SHUT la 15 s): TURNING_OPEN, OPEN, TURNING_SHUT, SHUT.
	for f in _frames(30.0):
		await get_tree().physics_frame
		var st: int = span.state()
		var turning := st == RotatingSpanHazard.State.TURNING_SHUT \
			or st == RotatingSpanHazard.State.TURNING_OPEN
		if st != prev:
			prev = st
			since = 0.0
			if turning:
				turns += 1
		else:
			since += STEP
		if v == null:
			continue
		if v.playing and not was_playing:
			starts += 1
			# primul cadru cu sunet: inca pe rampa, nu plin
			if v.volume_db > span.span_turn_db - 3.0:
				ramp_ok = false
		was_playing = v.playing
		off_pivot = maxf(off_pivot, v.global_position.distance_to(span.span_body().global_position))
		if since < settle:
			continue
		if turning:
			turn_n += 1
			if not v.playing or absf(v.volume_db - span.span_turn_db) > 0.5:
				turn_bad += 1
		else:
			still_n += 1
			if v.playing:
				still_bad += 1
	if has:
		print("  rotatii %d, porniri ale buclei %d; in rotatie %d/%d cadre gresite, pe loc %d/%d cadre gresite, departe de pivot max %.1f m"
			% [turns, starts, turn_bad, turn_n, still_bad, still_n, off_pivot])
		print("  (tronsonul NU se roteste continuu: doua rotatii de %.1f s pe ciclu de %.1f s)"
			% [span.turn_time, span.period])
		_check(turns >= 2, "(control) tronsonul s-a rotit in ambele sensuri")
		_check(turn_n > 0 and turn_bad == 0,
			"span_turn canta plin (%.1f dB) cat tronsonul se roteste" % span.span_turn_db)
		_check(still_n > 0 and still_bad == 0, "span_turn tace cat tronsonul sta (deschis / inchis)")
		_check(starts == turns, "span_turn porneste o data per rotatie (%d / %d)" % [starts, turns])
		_check(ramp_ok, "span_turn intra pe rampa, nu brusc")
		_check(off_pivot < 2.0, "span_turn sta pe tronson, la pivot (max %.1f m)" % off_pivot)
		_check(v.global_position.distance_to(Vector3.ZERO) > 100.0,
			"span_turn e la pasaj, nu in origine")
		# Ceasul oprit in mijlocul rotatiei: tronsonul sta, deci tace.
		var guard := 0
		while span.state() != RotatingSpanHazard.State.TURNING_SHUT \
				and span.state() != RotatingSpanHazard.State.TURNING_OPEN and guard < _frames(30.0):
			await get_tree().physics_frame
			guard += 1
		for f in _frames(fade + 0.2):
			await get_tree().physics_frame
		var mid_turn := v.playing
		span.clock_running = false
		for f in _frames(fade + 0.2):
			await get_tree().physics_frame
		_check(mid_turn and not v.playing, "span_turn tace cand tronsonul ingheata in mijlocul rotatiei")
	span.queue_free()
	await get_tree().physics_frame


# ------------------------------------------------------------------ mareea

func _test_tide() -> void:
	print("")
	print("-- mareea (Track22 `Maree`) --")
	var tide := TideScript.new() as TideHazard
	tide.name = "Maree"
	tide.branch_index = 1
	tide.period = 80.0
	tide.span_m = 163.6
	tide.lane_width = 8.0
	tide.rise_m = 1.5
	if _off == "tide_flow":
		tide.tide_flow_sfx = &""
	add_child(tide)
	tide.global_position = Vector3(0.0, 1.493, -400.0)
	_cam.global_position = tide.global_position + Vector3(0.0, 6.0, 20.0)
	await get_tree().physics_frame

	var v := tide.flow_voice()
	var has := _loop_wiring(v, &"tide_flow", tide, "mareei")
	var dry_n := 0
	var dry_bad := 0
	var full_n := 0
	var full_bad := 0
	var wet_bad := 0
	var off_node := 0.0
	# volumul la nivel ~0.25 si ~0.75 (apa urca)
	var db_low := INF
	var db_high := INF
	var loud := -INF
	for f in _frames(tide.period + 1.0):
		await get_tree().physics_frame
		if v == null:
			continue
		var lv := tide.tide_level()
		off_node = maxf(off_node, v.global_position.distance_to(tide.global_position))
		if lv <= 0.02:
			dry_n += 1
			if v.playing:
				dry_bad += 1
			continue
		if not v.playing:
			wet_bad += 1
			continue
		loud = maxf(loud, v.volume_db)
		if lv >= 0.999:
			full_n += 1
			if absf(v.volume_db - tide.tide_flow_db) > 0.5:
				full_bad += 1
		if tide.tide_phase() == TideHazard.Phase.URCA:
			if absf(lv - 0.25) < 0.02 and db_low == INF:
				db_low = v.volume_db
			if absf(lv - 0.75) < 0.02 and db_high == INF:
				db_high = v.volume_db
	if has:
		print("  uscat %d/%d cadre cu sunet, ud fara sunet %d, apa sus %d/%d cadre gresite; urcare: %.1f dB la 0.25, %.1f dB la 0.75; max %.1f dB"
			% [dry_bad, dry_n, wet_bad, full_bad, full_n, db_low, db_high, loud])
		_check(dry_n > 0 and dry_bad == 0, "tide_flow e oprit cat drumul e uscat")
		_check(wet_bad == 0, "tide_flow canta cat e apa pe banda")
		_check(full_n > 0 and full_bad == 0,
			"tide_flow plin (%.1f dB) la apa sus" % tide.tide_flow_db)
		_check(db_low < INF and db_high < INF and db_high > db_low + 3.0,
			"volumul tide_flow urca odata cu apa")
		_check(loud <= tide.tide_flow_db + 0.01, "tide_flow nu trece de nivelul din export")
		_check(off_node < 2.0, "tide_flow sta la banda (la %.1f m de nodul mareei)" % off_node)
		_check(v.global_position.distance_to(Vector3.ZERO) > 100.0,
			"tide_flow e la maree, nu in origine")
	tide.queue_free()
	await get_tree().physics_frame
