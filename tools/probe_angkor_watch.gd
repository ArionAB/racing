extends Node
## Observatorul sondelor Angkor (brief docs/track_briefs/angkor.md §7 pasul 1), pornit din
## ProbeRace cu `--angkor`. No-op pe orice alta pista: numara doar ce se intampla pe ea.
##
## Ce numara, per masina:
##   - STRIVIRILE (semnalul `crushed`): ruta (0 = principala, 1 = galeria) si fractia —
##     dominoul din galerie e singurul hazard cu strivire de pe pista-sonda;
##   - TRECERILE prin galerie (ruta 1 aparuta), ca rata de strivire sa aiba numitor;
##   - ZBORURILE: fiecare interval continuu fara `is_on_floor()` mai lung de 0,25 s, cu
##     fractia de plecare si durata (saritura Regelui Lepros + radacina-rampa);
##   - OPRIRILE in piata elefantului: secunde sub 3 m/s in fereastra de fractie data;
##   - PERDEAUA DE LIANE (pasul 6, hazardul fals): viteza la intrarea si la iesirea ferestrei de
##     +-`CURTAIN_WIN_M` in jurul nodului `Hazarduri/PerdeaLiane`, pe ruta principala. Contractul
##     brief §3: iesire >= 98% din intrare. Fereastra se gaseste singura din scena; pe o pista fara
##     perdea nu se masoara nimic.
##   - STATUILE DE FOC (templul vertical, F): cate masini a aprins fiecare, cu un rand `[foc]` pe
##     aprindere (unde era masina pe latimea drumului, + = dreapta sensului, si cu ce viteza);
##   - URMA (`--angkor-trace=a,b`): toate masinile dintre fractiile a..b, la 10 Hz — lateralul,
##     viteza, linia ceruta de pilot (`AIController.probe_line`) si culoarul ales pentru hazardul de
##     foc. Cu ea s-a vazut de ce se aprindea AI-ul in templu (brief §11.3).
##
## Fractiile ferestrelor vin din argumente (`--angkor-elephant=a,b`, `--angkor-crest=a,b`),
## scrise de `tools/gen_angkor_sonda.py` (ramura `angkor/sonde`), nu ghicite aici.

const MIN_AIR_S: float = 0.25
const STOP_V: float = 3.0
const CURTAIN_WIN_M: float = 15.0

var _race: Node
var _crush: Array = []       # [t, car, route, frac]
var _air: Array = []         # [car, frac_start, durata, route]
var _branch_passes: Array[int] = []
var _was_branch: Array[bool] = []
var _air_t: Array[float] = []
var _air_f: Array[float] = []
var _stop_s: Array[float] = []
var _t: float = 0.0
var elephant_win := Vector2(-1, -1)
var crest_win := Vector2(-1, -1)
var _curtain: Node = null
var _cur_win := Vector2(-1, -1)
var _cur_in: Array[float] = []       # viteza la intrare, per masina (-1 = nu e in fereastra)
var _cur_prev: Array[float] = []     # fractia din cadrul trecut, per masina
var _cur_ratios: Array[float] = []
var _burn: Array = []        # [t, statuie, pilot, lateral, viteza, partea statuii]
var _trace_win := Vector2(-1, -1)
var _trace_tick: int = 0


func setup(race: Node) -> void:
	_race = race
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--angkor-elephant="):
			var p := arg.trim_prefix("--angkor-elephant=").split(",")
			elephant_win = Vector2(float(p[0]), float(p[1]))
		elif arg.begins_with("--angkor-crest="):
			var q := arg.trim_prefix("--angkor-crest=").split(",")
			crest_win = Vector2(float(q[0]), float(q[1]))
		elif arg.begins_with("--angkor-trace="):
			# `--angkor-trace=a,b`: urma tuturor masinilor intre fractiile a..b, la 10 Hz (lateral,
			# viteza, linia ceruta de pilot, culoarul ales pentru hazardul de foc).
			var w := arg.trim_prefix("--angkor-trace=").split(",")
			_trace_win = Vector2(float(w[0]), float(w[1]))
	var cars: Array[Car] = race.cars
	_curtain = race.track.get_node_or_null("Hazarduri/PerdeaLiane")
	# MARTORUL: `--angkor-curtain-at=x,z` masoara aceeasi fereastra pe o scena FARA perdea (main),
	# ca sa se vada cat din „pierderea” de viteza vine din viraj si din imbranceli, nu din perdea.
	var at := Vector3.INF
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--angkor-curtain-at="):
			var xz := arg.trim_prefix("--angkor-curtain-at=").split(",")
			at = Vector3(float(xz[0]), 0.0, float(xz[1]))
	if _curtain != null:
		at = (_curtain as Node3D).global_position
	if at != Vector3.INF:
		var tr: Track = race.track
		var ci := tr.closest_index_global(at)
		var n := tr.baked.size()
		var a := ci
		var b := ci
		var da := 0.0
		var db := 0.0
		while da < CURTAIN_WIN_M:
			var j := (a - 1 + n) % n
			da += tr.baked[a].distance_to(tr.baked[j])
			a = j
		while db < CURTAIN_WIN_M:
			var k := (b + 1) % n
			db += tr.baked[b].distance_to(tr.baked[k])
			b = k
		_cur_win = Vector2(tr.frac_at(a), tr.frac_at(b))
	for i in cars.size():
		_cur_in.append(-1.0)
		_cur_prev.append(-1.0)
		_branch_passes.append(0)
		_was_branch.append(false)
		_air_t.append(0.0)
		_air_f.append(0.0)
		_stop_s.append(0.0)
		cars[i].crushed.connect(func(c: Car, _sev: float) -> void:
			_crush.append([_t, i, c.route, _frac(c)]))
	# Statuile de foc: la fiecare aprindere, unde era masina pe latimea drumului (+ = dreapta
	# sensului) si cu ce viteza. Fara asta, „16 aprinderi pe cursa” nu spune daca pilotul n-a citit
	# statuia sau a citit-o si n-a apucat sa schimbe culoarul.
	for n in race.track.find_children("StatuieFoc*", "FireStatueHazard", true, false):
		var st := n as FireStatueHazard
		st.car_burned.connect(func(c: Car) -> void:
			var tr: Track = race.track
			var lat: float = (c.global_position - tr.point_at(c.road_index, c.route)).dot(
				tr.route_at(c.route).side_at(c.road_index))
			_burn.append([_t, st.name, c.pilot_name, lat, c.horizontal_speed(), st.road_side()]))


func _frac(c: Car) -> float:
	return _race.track.frac_at(c.road_index, c.route)


func _physics_process(delta: float) -> void:
	if _race == null:
		return
	_t += delta
	var cars: Array[Car] = _race.cars
	_trace_tick += 1
	if _trace_win.x >= 0.0 and _trace_tick % 6 == 0:
		var tr: Track = _race.track
		for i in cars.size():
			var c := cars[i]
			var f := _frac(c)
			if c.route != 0 or f < _trace_win.x or f > _trace_win.y:
				continue
			var lat: float = (c.global_position - tr.point_at(c.road_index)).dot(
				tr.route_at(0).side_at(c.road_index))
			var ai := c.controller as AIController
			print("    [urma] t=%6.2f %-6s frac=%.4f lat=%+5.2f v=%5.1f linie=%+5.2f foc=%+3.1f gaz=%+4.1f arde=%s" % [
				_t, c.pilot_name, f, lat, c.horizontal_speed(),
				ai.probe_line * tr.width_at(f) if ai != null else 0.0,
				float(ai.get("_fb_side")) if ai != null else 0.0, c.throttle_input,
				"da" if c.burn_time > 0.0 else "nu"])
	for i in cars.size():
		var c := cars[i]
		var on_b := c.route == 1
		if on_b and not _was_branch[i]:
			_branch_passes[i] += 1
		_was_branch[i] = on_b
		if c.is_on_floor():
			if _air_t[i] >= MIN_AIR_S:
				_air.append([i, _air_f[i], _air_t[i], c.route])
			_air_t[i] = 0.0
		else:
			if _air_t[i] == 0.0:
				_air_f[i] = _frac(c)
			_air_t[i] += delta
		if _cur_win.x >= 0.0 and c.route == 0:
			var fc := _frac(c)
			var pf := _cur_prev[i]
			if pf >= 0.0 and pf < _cur_win.x and fc >= _cur_win.x and fc - pf < 0.05:
				_cur_in[i] = c.horizontal_speed()
			elif pf >= 0.0 and pf < _cur_win.y and fc >= _cur_win.y and fc - pf < 0.05:
				if _cur_in[i] > 5.0:
					_cur_ratios.append(c.horizontal_speed() / _cur_in[i])
				_cur_in[i] = -1.0
			_cur_prev[i] = fc
		if elephant_win.x >= 0.0 and c.route == 0:
			var f := _frac(c)
			if f >= elephant_win.x and f <= elephant_win.y and c.horizontal_speed() < STOP_V:
				_stop_s[i] += delta


func report() -> void:
	var cars: Array[Car] = _race.cars
	var passes := 0
	for p in _branch_passes:
		passes += p
	var crush_b := 0
	var crush_main := 0
	for e in _crush:
		if int(e[2]) == 1:
			crush_b += 1
		else:
			crush_main += 1
	print("=== ANGKOR galerie: treceri=%d striviri_galerie=%d striviri_principal=%d" % [
		passes, crush_b, crush_main])
	for e in _crush:
		print("    [strivire] t=%5.1fs %-18s ruta=%d frac=%.3f" % [
			float(e[0]), cars[int(e[1])].pilot_name, int(e[2]), float(e[3])])
	var crest_n := 0
	var crest_sum := 0.0
	var crest_max := 0.0
	for a in _air:
		var f: float = a[1]
		var in_crest := crest_win.x >= 0.0 and f >= crest_win.x and f <= crest_win.y \
				and int(a[3]) == 0
		if in_crest:
			crest_n += 1
			crest_sum += float(a[2])
			crest_max = maxf(crest_max, float(a[2]))
	print("=== ANGKOR creasta: zboruri=%d airtime_med=%.2fs airtime_max=%.2fs" % [
		crest_n, crest_sum / maxf(1.0, float(crest_n)), crest_max])
	for a in _air:
		print("    [zbor] %-18s ruta=%d frac=%.3f %.2fs" % [
			cars[int(a[0])].pilot_name, int(a[3]), float(a[1]), float(a[2])])
	var stop_tot := 0.0
	for s in _stop_s:
		stop_tot += s
	print("=== ANGKOR elefant: secunde_oprit_in_piata=%.1f (sub %.0f m/s, toate masinile)" % [
		stop_tot, STOP_V])
	if _cur_win.x >= 0.0:
		var r := _cur_ratios.duplicate()
		r.sort()
		var med := float(r[r.size() / 2]) if not r.is_empty() else -1.0
		var low := float(r[0]) if not r.is_empty() else -1.0
		var under := 0
		for x in r:
			if float(x) < 0.98:
				under += 1
		print("=== ANGKOR perdea: treceri=%d iesire/intrare med=%.3f min=%.3f sub_98%%=%d rafale=%d declansari=%d (fereastra %.3f..%.3f)" % [
			r.size(), med, low, under, int(_curtain.get("burst_count")) if _curtain else 0,
			int(_curtain.get("pass_count")) if _curtain else 0, _cur_win.x, _cur_win.y])
	# Statuile de foc din templul vertical (6 dec 2026): cate masini a aprins fiecare, pe toata cursa.
	var fire: Array[String] = []
	var fire_tot := 0
	for n in _race.track.find_children("StatuieFoc*", "FireStatueHazard", true, false):
		var b := int(n.get("burns"))
		fire_tot += b
		fire.append("%s=%d" % [n.name, b])
	if not fire.is_empty():
		print("=== ANGKOR foc: aprinderi=%d (%s)" % [fire_tot, ", ".join(fire)])
		for e in _burn:
			print("    [foc] t=%5.1fs %-12s %-18s lat=%+5.1f m  v=%4.1f m/s  statuia pe %s" % [
				float(e[0]), e[1], e[2], float(e[3]), float(e[4]),
				"dreapta" if float(e[5]) > 0.0 else "stanga"])
