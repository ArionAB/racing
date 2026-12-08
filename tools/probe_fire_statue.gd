extends Node
## GARDA STATUILOR CARE SCUIPA FOC (`FireStatueHazard`, Angkor, templul vertical din F — 6 dec 2026).
##
## Cererea dezvoltatorului: „a serpentine temple and then jump at the top of the temple back in the
## road ... fire spitting statues ... every 5 s they spit fire that flames their part of the track ...
## 4 of them in total, 2 on each side, and they intermittently fire”, apoi: „i want to go through a
## vertical temple something like the cavern in cappadocia”. Garda tine in viata exact asta.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeFireStatue.tscn
##   ... -- --sabotaj=<nume>     (fiecare contract are sabotajul lui, care trebuie sa-l pice)
##
## PE PODEA PLATA, cu masini adevarate (`Car` cu presetarile din scenes/cars/data/):
##   (a) ARDE [sabotaj: foc]: o masina oprita in jet ia foc (`Car.ignite`: arde, bara de turbo goala,
##       plafonul de viteza taiat) la cel mult 0,15 s dupa ce porneste jetul, la fel autobuzul si
##       buggy-ul (masa nu scuteste pe nimeni).
##   (b) TELEGRAF [sabotaj: telegraf]: avertismentul (dara aprinsa de pe asfalt + flacara care se
##       umfla) se vede cel putin `WARN_MIN` s inaintea oricarei aprinderi, si nicio aprindere nu cade
##       in afara ferestrei de jet. Telegraful e avertisment, nu pedeapsa.
##   (c) PARTEA LIBERA [sabotaj: jet]: o masina oprita dincolo de varful jetului, la distanta pe
##       care o recomanda `ai_line_offset` AI-ului, nu ia foc in doua cicluri intregi.
## PE Track24 (scena reala):
##   (d) PATRU, DOUA PE FIECARE PARTE [sabotaj: numar]: exact 4 statui in `Hazarduri`, doua pe
##       dreapta sensului (atriumul templului) si doua pe stanga (zidul), ALTERNAND in ordinea in care
##       le intalnesti, fiecare la cota etajului ei de rampa (etajele elicei stau unul peste altul in
##       plan: o statuie asezata pe etajul gresit ar arde aerul).
##   (e) PE RAND [sabotaj: faza]: perioada de 5 s; statuile de pe parti opuse nu ard niciodata in
##       acelasi timp, iar fiecare arde o singura data pe ciclu.
##   (f) PARTEA EI DE DRUM [sabotaj: jet]: jetul incepe de la marginea drumului (acopera apexul), nu
##       trece de axa si lasa un culoar liber de cel putin `FREE_LANE_MIN` m pentru centrul masinii.
##   (g) AI ONEST [sabotaj: ai]: statuile sunt in grupul pe care il citeste AI-ul, iar `safe_side`
##       trimite pe partea opusa statuii exact cand jetul ar arde la sosire si raspunde 0 cand ar fi
##       stins.
##   (i) AI CARE AJUNGE [sabotaj: privire]: statuile alterneaza partile, deci pilotul trebuie sa vada
##       statuia urmatoare chiar cand trece de cea dinainte (`ai_reach_m` >= distanta pe drum dintre
##       doua statui vecine), sa aiba linia mutata de tot inainte de ea (`ai_full_at_m` < raza), sa
##       ridice piciorul cat e pe partea care arde (`ai_wrong_side_speed` sub viteza cu care trece
##       AI-ul prin templu) si sa stie unde incepe culoarul (`ai_clear_lateral` inauntrul drumului).
##       Masurat inainte: cu raza de 34 m a gheizerelor si fara plafon, 277 de aprinderi pe 16 curse
##       (0,8 pe masina si tur), aproape toate la statuile din zid.
##   (h) SARITURA [sabotaj: coama]: dupa ultima statuie raman >= `RUNUP_MIN` m pana la muchia
##       declarata in `metadata/jump_crests` (locul in care arzi bara incarcata pe rampa).

const STEP: float = 1.0 / 60.0
const LANE_GAP: float = 60.0
const IGNITE_MAX_DELAY: float = 0.15
const FREE_LANE_MIN: float = 1.5
const RUNUP_MIN: float = 60.0
const WARN_MIN: float = 0.7
const WANT_PERIOD: float = 5.0
const CARS: Array[String] = ["bus", "buggy"]


class Idle:
	extends CarController
	func get_steer() -> float:
		return 0.0
	func get_throttle() -> float:
		return 0.0
	func is_drift_pressed() -> bool:
		return false
	func is_turbo_pressed() -> bool:
		return false


class Lane:
	var name: String
	var statue: FireStatueHazard
	var car: Car
	var in_jet: bool = false
	var ignitions: int = 0
	var first_delay: float = -1.0       # de la inceputul jetului pana la prima aprindere
	var outside_blast: int = 0          # aprinderi in afara ferestrei de jet
	var was_blasting: bool = false
	var blast_t: float = 0.0
	var warn_t: float = 0.0             # de cand se vede avertismentul
	var warn_min: float = 99.0          # cel mai scurt avertisment dinaintea unei aprinderi
	var burned_state_ok: bool = false


var _fails: Array[String] = []
var _sab: String = ""
var _lanes: Array[Lane] = []
var _t: float = 0.0
var _flat_done: bool = false
var _flat_seconds: float = 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sab = arg.trim_prefix("--sabotaj=")
	print("=== STATUILE CARE SCUIPA FOC%s ===" % (" [SABOTAJ: %s]" % _sab if _sab != "" else ""))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000, 1, 400)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_position = Vector3(1000, -0.5, 0)
	var k := 0
	for kind in CARS:
		_add_lane("in jet, " + kind, kind, k, true)
		k += 1
	_add_lane("partea libera, buggy", "buggy", k, false)
	_flat_seconds = WANT_PERIOD * 2.0 + 1.5


func _add_lane(label: String, kind: String, index: int, in_jet: bool) -> void:
	var ln := Lane.new()
	ln.name = label
	ln.in_jet = in_jet
	var origin := Vector3(float(index) * LANE_GAP, 0.0, 0.0)
	var st := FireStatueHazard.new()
	st.name = "Statuie%d" % index
	var design_to := st.jet_to
	var design_from := st.jet_from
	# Sabotajele se pun INAINTE de add_child: zona si flacarile se construiesc la _ready.
	if _sab == "telegraf":
		st.telegraph = 0.2                  # jetul vine aproape fara avertisment
	if _sab == "jet" and not in_jet:
		st.jet_to = design_to + 4.0         # jetul trece peste partea declarata libera
	add_child(st)
	st.global_position = origin
	if _sab == "foc":
		(st.get_node("Foc") as Area3D).collision_mask = 0   # zona nu mai vede masinile
	ln.statue = st
	var car := Car.new()
	add_child(car)
	car.apply_data(load("res://scenes/cars/data/%s.tres" % kind) as CarData)
	car.set_controller(Idle.new())
	car.race_active = true
	car.turbo_charge = 0.8
	var z := -(design_from + design_to) * 0.5
	if not in_jet:
		# Dincolo de varf, la raza masinii + o palma: prima pozitie pe care hazardul o declara
		# sigura. (Pe pista, `ai_line_offset` pune AI-ul la mijlocul culoarului, mai departe.)
		z = -(design_to + FireStatueHazard.CAR_REACH + 0.2)
	# Masina sta de-a curmezisul jetului (cum trece pe drum): botul pe X.
	car.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), origin + Vector3(0.0, 0.7, z))
	ln.car = car
	car.ignited.connect(func(_c: Car, _s: float) -> void: _on_ignited(ln))
	_lanes.append(ln)


func _on_ignited(ln: Lane) -> void:
	ln.ignitions += 1
	if not ln.statue.is_blasting():
		ln.outside_blast += 1
	if ln.first_delay < 0.0:
		ln.first_delay = ln.blast_t
	ln.warn_min = minf(ln.warn_min, ln.warn_t)
	ln.burned_state_ok = ln.car.burn_time > 0.0 and ln.car.turbo_charge <= 0.001 		and ln.car.crush_factor < 0.999


func _physics_process(_delta: float) -> void:
	if _flat_done:
		return
	_t += STEP
	for ln in _lanes:
		var st := ln.statue
		var bl := st.is_blasting()
		if bl and not ln.was_blasting:
			ln.blast_t = 0.0
		elif bl:
			ln.blast_t += STEP
		ln.was_blasting = bl
		var warn := (st.get_node("Dara") as Node3D).visible
		ln.warn_t = ln.warn_t + STEP if warn else 0.0
	if _t >= _flat_seconds:
		_flat_done = true
		_finish_flat()
		_run_track.call_deferred()


func _finish_flat() -> void:
	print("-- pe podea plata (2 cicluri) --")
	for ln in _lanes:
		print("  %-22s aprinderi %d, prima la %.2f s de la pornirea jetului, in afara jetului %d, avertisment minim %.2f s" % [
			ln.name, ln.ignitions, ln.first_delay, ln.outside_blast, ln.warn_min if ln.ignitions > 0 else 0.0])
		if ln.in_jet:
			if ln.ignitions < 1:
				_fails.append("(a) %s: masina din jet n-a luat foc in doua cicluri" % ln.name)
			elif ln.first_delay > IGNITE_MAX_DELAY:
				_fails.append("(a) %s: prima aprindere la %.2f s de la pornirea jetului (> %.2f)" % [
					ln.name, ln.first_delay, IGNITE_MAX_DELAY])
			elif not ln.burned_state_ok:
				_fails.append("(a) %s: dupa aprindere masina nu arde / bara nu e goala / plafonul nu e taiat" % ln.name)
		else:
			if ln.ignitions > 0:
				_fails.append("(c) %s: masina de pe partea libera a luat foc (%d)" % [ln.name, ln.ignitions])
		if ln.outside_blast > 0:
			_fails.append("(b) %s: %d aprinderi in afara ferestrei de jet" % [ln.name, ln.outside_blast])
		if ln.ignitions > 0 and ln.warn_min < WARN_MIN:
			_fails.append("(b) %s: aprindere dupa doar %.2f s de avertisment (minim %.1f)" % [
				ln.name, ln.warn_min, WARN_MIN])
	for ln in _lanes:
		ln.car.queue_free()
		ln.statue.queue_free()
	_lanes.clear()


# ------------------------------------------------------------------ Track24

func _statues(track: Node) -> Array[FireStatueHazard]:
	var out: Array[FireStatueHazard] = []
	var hz := track.get_node_or_null("Hazarduri")
	if hz != null:
		for c in hz.get_children():
			if c is FireStatueHazard:
				out.append(c as FireStatueHazard)
	return out


func _run_track() -> void:
	var scene := load("res://scenes/tracks/Track24.tscn") as PackedScene
	var track := scene.instantiate() as Track
	var pre := _statues(track)
	if _sab == "numar" and pre.size() > 0:
		pre[0].get_parent().remove_child(pre[0])
		pre[0].free()
	if _sab == "faza":
		for s in pre:
			s.phase = 0.0
	if _sab == "jet" and pre.size() > 0:
		pre[0].jet_to += 4.0
	get_tree().root.add_child(track)
	for _k in 6:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var statues := _statues(track)
	if _sab == "ai" and statues.size() > 0:
		statues[0].remove_from_group(FireballGeyser.AI_GROUP)   # AI-ul nu mai vede statuia
	if _sab == "privire":
		for s in statues:
			s.ai_reach = FireballGeyser.AI_REACH_M   # privirea scurta a gheizerelor
	print("-- pe Track24 --")
	_check_count(track, statues)
	await _check_rhythm(statues)
	_check_lane(track, statues)
	_check_ai(statues)
	_check_ai_reach(track, statues)
	_check_runup(track, statues)
	print("")
	if _fails.is_empty():
		print("VERDICT: OK")
		get_tree().quit(0)
	else:
		for f in _fails:
			print("  ✘ " + f)
		print("VERDICT: PROBLEMA (%d)" % _fails.size())
		get_tree().quit(1)


func _check_count(track: Track, statues: Array[FireStatueHazard]) -> void:
	var right := 0
	var left := 0
	var order: Array = []          # [frac, latura]
	for s in statues:
		var side := s.road_side()
		if side > 0.0:
			right += 1
		elif side < 0.0:
			left += 1
		var idx: int = track.closest_index_global(s.global_position)
		var dy: float = s.global_position.y - track.point_at(idx).y
		order.append([track.frac_at(idx), side])
		print("  %s: frac %.3f, %s, faza %.2f, jet %.1f..%.1f m, varf fata de axa %+.2f m, cota fata de drum %+.2f m" % [
			s.name, track.frac_at(idx), "dreapta" if side > 0.0 else "stanga", s.phase,
			s.jet_from, s.jet_to, s.jet_tip_lateral(), dy])
		if absf(dy) > 0.6:
			_fails.append("(d) %s sta la %+.2f m de cota drumului ei (alt etaj al rampei?)" % [s.name, dy])
	if statues.size() != 4 or right != 2 or left != 2:
		_fails.append("(d) statui: %d (dreapta %d, stanga %d); cerute 4, cate 2 pe parte" % [
			statues.size(), right, left])
	order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for k in range(1, order.size()):
		if float(order[k][1]) == float(order[k - 1][1]):
			_fails.append("(d) doua statui la rand pe aceeasi parte (frac %.3f si %.3f): nu mai alterneaza" % [
				float(order[k - 1][0]), float(order[k][0])])


func _check_rhythm(statues: Array[FireStatueHazard]) -> void:
	if statues.is_empty():
		return
	var both := 0
	var starts := {}
	var was := {}
	for s in statues:
		starts[s] = 0
		was[s] = s.is_blasting()
		if absf(s.period - WANT_PERIOD) > 0.01:
			_fails.append("(e) %s: perioada %.2f s (ceruta %.1f)" % [s.name, s.period, WANT_PERIOD])
	var frames := int(round(WANT_PERIOD * 3.0 / STEP))
	for _f in frames:
		await get_tree().physics_frame
		var r_on := false
		var l_on := false
		for s in statues:
			var bl := s.is_blasting()
			if bl and not bool(was[s]):
				starts[s] = int(starts[s]) + 1
			was[s] = bl
			if bl:
				if s.road_side() > 0.0:
					r_on = true
				else:
					l_on = true
		if r_on and l_on:
			both += 1
	print("  ritm pe 3 cicluri: cadre cu ambele parti aprinse %d; porniri pe statuie %s" % [
		both, str(starts.values())])
	if both > 0:
		_fails.append("(e) %d cadre in care ard statui de pe AMBELE parti ale drumului" % both)
	for s in statues:
		var n := int(starts[s])
		if n < 2 or n > 4:
			_fails.append("(e) %s: %d porniri de jet in 3 cicluri (asteptate 3)" % [s.name, n])


func _check_lane(track: Track, statues: Array[FireStatueHazard]) -> void:
	for s in statues:
		var idx: int = track.closest_index_global(s.global_position)
		var half: float = track.width_at(track.frac_at(idx))
		var r: TrackRoute = track.route_at(0)
		var side_v: Vector3 = r.side_at(idx)
		var side := s.road_side()
		# Inceputul zonei, lateral fata de axa, pe partea statuii (pozitiv = spre statuie).
		var near: Vector3 = s.global_position + s.jet_dir() * s.jet_from
		var near_lat: float = (near - track.point_at(idx)).dot(side_v) * side
		var tip := s.jet_tip_lateral()
		var free := (half - FireStatueHazard.EDGE_KEEP) - (tip + FireStatueHazard.CAR_REACH)
		print("  %s: semilatime %.2f, jetul de la %.2f m de axa (marginea la %.2f) pana la %+.2f; culoar liber %.2f m; linia AI %.2f" % [
			s.name, half, near_lat, half, -tip, free, s.ai_line_offset()])
		if near_lat < half - 0.6:
			_fails.append("(f) %s: jetul incepe la %.2f m de axa, marginea drumului e la %.2f: apexul ramane liber" % [
				s.name, near_lat, half])
		if tip > 0.0:
			_fails.append("(f) %s: jetul trece cu %.2f m de axa drumului (nu mai e „partea ei”)" % [s.name, tip])
		if free < FREE_LANE_MIN:
			_fails.append("(f) %s: culoarul liber are %.2f m (minim %.1f)" % [s.name, free, FREE_LANE_MIN])
		if s.ai_line_offset() <= 0.0:
			_fails.append("(f) %s: `ai_line_offset` nu gaseste culoar" % s.name)


func _check_ai(statues: Array[FireStatueHazard]) -> void:
	var wrong := 0
	var asked := 0
	for s in statues:
		if not s.is_in_group(FireballGeyser.AI_GROUP):
			_fails.append("(g) %s nu e in grupul citit de AI" % s.name)
		var ahead := 0.0
		while ahead <= 4.0:
			# Adevarul: unde va fi ceasul peste `ahead` secunde, dupa exporturile de RITM ale scenei.
			var t := fposmod(s.cycle_time() + ahead, s.period)
			var tele := s.telegraph
			var deep := t >= tele + 0.5 and t < tele + s.blast - 0.5
			var quiet := t >= tele + s.blast + 0.6 or t < tele - 0.6
			var ans := s.safe_side(ahead)
			if deep:
				asked += 1
				if ans != -s.road_side():
					wrong += 1
			elif quiet:
				asked += 1
				if ans != 0.0:
					wrong += 1
			ahead += 0.1
	print("  AI: %d intrebari `safe_side`, %d raspunsuri gresite" % [asked, wrong])
	if wrong > 0:
		_fails.append("(g) `safe_side` a raspuns gresit de %d ori din %d" % [wrong, asked])


## Viteza cu care AI-ul trece prin templu (ProbeRace, felia 0.50-0.55: 23,5-24,5 m/s). Plafonul de
## pe partea care arde trebuie sa fie sub ea, altfel nu ridica nimeni piciorul.
const AI_TEMPLE_SPEED: float = 23.5

func _check_ai_reach(track: Track, statues: Array[FireStatueHazard]) -> void:
	var order := statues.duplicate()
	order.sort_custom(func(a: FireStatueHazard, b: FireStatueHazard) -> bool:
		return track.closest_index_global(a.global_position) < track.closest_index_global(b.global_position))
	var gap_max := 0.0
	for k in range(1, order.size()):
		var a: FireStatueHazard = order[k - 1]
		var b: FireStatueHazard = order[k]
		# metri REALI pe axa (suma segmentelor coapte), ca in cititorul AI-ului
		var gap := 0.0
		for i in range(track.closest_index_global(a.global_position),
				track.closest_index_global(b.global_position)):
			gap += track.point_at(i).distance_to(track.point_at(i + 1))
		gap_max = maxf(gap_max, gap)
		if a.road_side() != b.road_side() and b.ai_reach_m() < gap:
			_fails.append("(i) %s: pilotul o vede de la %.1f m, dar e la %.1f m de %s, care e pe partea cealalta" % [
				b.name, b.ai_reach_m(), gap, a.name])
	for s in statues:
		var half: float = track.width_at(track.frac_at(track.closest_index_global(s.global_position)))
		if s.ai_full_at_m() >= s.ai_reach_m() - 5.0:
			_fails.append("(i) %s: linia e mutata de tot abia la %.1f m din %.1f m de privire" % [
				s.name, s.ai_full_at_m(), s.ai_reach_m()])
		if s.ai_wrong_side_speed() >= AI_TEMPLE_SPEED:
			_fails.append("(i) %s: plafonul de pe partea care arde (%.1f m/s) nu e sub viteza din templu (%.1f)" % [
				s.name, s.ai_wrong_side_speed(), AI_TEMPLE_SPEED])
		if s.ai_clear_lateral() <= 0.0 or s.ai_clear_lateral() >= half - 0.5:
			_fails.append("(i) %s: culoarul liber incepe la %.2f m de axa, pe un drum de %.2f m semilatime" % [
				s.name, s.ai_clear_lateral(), half])
	if not statues.is_empty():
		print("  AI, privirea: %.1f m (cel mai mare gol intre statui vecine %.1f m), linia mutata la %.1f m, plafon %.1f m/s, culoar de la %.2f m de axa" % [
			statues[0].ai_reach_m(), gap_max, statues[0].ai_full_at_m(), statues[0].ai_wrong_side_speed(),
			statues[0].ai_clear_lateral()])


func _check_runup(track: Track, statues: Array[FireStatueHazard]) -> void:
	var crests: Array = track.get_meta(&"jump_crests", [])
	if crests.is_empty() or statues.is_empty():
		_fails.append("(h) lipseste creasta declarata sau statuile")
		return
	var crest_frac: float = (crests[0] as Vector2).x
	if _sab == "coama":
		crest_frac -= 0.02
	var last := 0.0
	for s in statues:
		last = maxf(last, track.frac_at(track.closest_index_global(s.global_position)))
	var total: float = track.route_at(0).length()
	var run := (crest_frac - last) * total
	print("  coama: ultima statuie la frac %.3f, muchia la %.3f -> %.1f m" % [last, crest_frac, run])
	if run < RUNUP_MIN:
		_fails.append("(h) doar %.1f m intre ultima statuie si muchia sariturii (minim %.0f)" % [run, RUNUP_MIN])
