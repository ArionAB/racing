extends Node
## Observatorul barierelor cu declansator (`TimedGate` + `TriggerPlate`, Piste
## vii partea B), pornit din ProbeRace pe orice pista care le are. Comutatorul
## A/B e `--no-trigger-gate` in ProbeRace (scoate nodurile INAINTE de prima
## fizica), deci acelasi binar masoara ambele brate.
##
## Ce numara, per bariera:
##   - de cate ori s-a INCHIS (bara jos, coliziune) si s-a DESCHIS;
##   - apasarile placii, si cine a apasat;
##   - IZBITURILE in bara inchisa: o masina care intra in cutia barei (+0,4 m)
##     cat bara are coliziune, numarata o data per apropiere. Tinta: 0 la AI;
##   - BRESELE: masina cu centrul in grosimea barei cat bara are coliziune
##     (bara aprinsa peste o masina) — trebuie sa fie mereu 0;
##   - trecerile DINCOLO de bara (ruta benzii, la +5 m dupa ea), adica cine a
##     luat chiar scurtatura;
##   - secundele cu `shortcut_open()` adevarat si cu bara jos;
##   - TRECERILE PRIN REPETITOR ([GateRepeater], runda 2): o masina cu centrul
##     la < 1,5 m (orizontal) de stalp, o data per apropiere. Repetitorul n-are
##     corp, deci nu izbeste pe nimeni; numarul spune daca sta in linia de
##     cursa (tinta 0) — un stalp prin care trec masini arata a bug.
##
## Si, pe AMBELE brate (si cu `--no-trigger-gate`, cand barierele lipsesc),
## MATURAREA GURII: la fiecare 2 m pe primii 60 m ai benzii 1, laterala cu semn
## fata de axa benzii la care trece fiecare masina. Separat cei care chiar iau
## banda (ruta lor devine 1 in 3 s) si ceilalti (trec pe langa, la < 14 m de
## axa). De aici se alege `mouth_dist_m`: stalpii portii trebuie sa stea in
## afara anvelopei reale a liniilor AI, nu doar in afara asfaltului. Lectia:
## la 19,5 m pe Kyoto, masinile care taie coltul dinspre sosea treceau pe unde
## statea stalpul (6 ejectari la 28-35 m/s in 16 curse).

var _race: Node
var _gates: Array[TimedGate] = []
var _plates: Array[TriggerPlate] = []
var _hits: Dictionary = {}          # gate id -> [ai, jucator]
var _breach: Dictionary = {}        # gate id -> cadre
var _touch: Dictionary = {}         # "gate:car" -> bool (apropierea in curs)
var _past: Dictionary = {}          # "gate:car" -> bool
var _passes: Dictionary = {}        # gate id -> treceri
var _open_s: Dictionary = {}
var _wall_s: Dictionary = {}
var _press_by: Dictionary = {}      # plate id -> {pilot: n}
var _reps: Array[GateRepeater] = []
var _rep_cross: Dictionary = {}     # repeater id -> treceri prin stalp
var _rep_in: Dictionary = {}        # "rep:car" -> bool
const REP_NEAR: float = 1.5
var _t: float = 0.0
const SWEEP_FROM: float = 6.0
const SWEEP_TO: float = 60.0
const SWEEP_STEP: float = 2.0
const SWEEP_NEAR: float = 14.0
var _sw_prev: Dictionary = {}       # car id -> distanta pe banda la cadrul trecut
var _sw_pending: Dictionary = {}    # car id -> [[d, lat], ...] neatribuite inca
var _sw_since: Dictionary = {}      # car id -> _t la prima trecere neatribuita
var _sw_take: Dictionary = {}       # d -> Array[float]
var _sw_other: Dictionary = {}      # d -> Array[float]
var _sw_raw_on: bool = "--sweep-raw" in OS.get_cmdline_user_args()


func setup(race: Node) -> void:
	_race = race
	var track: Node = race.track
	for n in track.find_children("*", "", true, false):
		if n is TimedGate:
			var g := n as TimedGate
			_gates.append(g)
			var id := g.get_instance_id()
			_hits[id] = [0, 0]
			_breach[id] = 0
			_passes[id] = 0
			_open_s[id] = 0.0
			_wall_s[id] = 0.0
		elif n is TriggerPlate:
			var p := n as TriggerPlate
			_plates.append(p)
			_press_by[p.get_instance_id()] = {}
			p.pressed.connect(_on_pressed.bind(p))
		elif n is GateRepeater:
			_reps.append(n as GateRepeater)
			_rep_cross[n.get_instance_id()] = 0
	var d := SWEEP_FROM
	while d <= SWEEP_TO + 0.01:
		_sw_take[d] = []
		_sw_other[d] = []
		d += SWEEP_STEP
	print("probe_gate_watch: %d bariere, %d placi, %d repetitoare" % [_gates.size(), _plates.size(), _reps.size()])


func _on_pressed(car: Car, plate: TriggerPlate) -> void:
	var d: Dictionary = _press_by[plate.get_instance_id()]
	var key: String = car.pilot_name if "pilot_name" in car else str(car.name)
	d[key] = int(d.get(key, 0)) + 1
	print("[placa] t=%5.1fs  %s  %s" % [_t, plate.name, key])


func _physics_process(delta: float) -> void:
	if _race == null or _race.state != Race.State.RUNNING:
		return
	_t += delta
	_sweep()
	for r in _reps:
		if not r.is_placed():
			continue
		var rp := r.pole_position()
		for car: Car in _race.cars:
			var key := "%d:%d" % [r.get_instance_id(), car.get_instance_id()]
			var cp := car.global_position
			var near := Vector2(cp.x - rp.x, cp.z - rp.z).length() < REP_NEAR \
				and absf(cp.y - rp.y) < 3.0
			if near and not bool(_rep_in.get(key, false)):
				_rep_cross[r.get_instance_id()] = int(_rep_cross[r.get_instance_id()]) + 1
				print("[repetitor-traversat] t=%5.1fs  %s  %s  v=%4.1f" % [
					_t, r.name, car.pilot_name, car.linear_velocity.length()])
			_rep_in[key] = near
	for g in _gates:
		if not g.is_placed():
			continue
		var id := g.get_instance_id()
		if g.shortcut_open():
			_open_s[id] = float(_open_s[id]) + delta
		if g.wall_on():
			_wall_s[id] = float(_wall_s[id]) + delta
		var inv := g.bar_transform().affine_inverse()
		var half := g.bar_half_width()
		var track: Track = _race.track
		var br := track.route_at(g.branch_index)
		for car: Car in _race.cars:
			var key := "%d:%d" % [id, car.get_instance_id()]
			var local := inv * car.global_position
			var reach := car.data.body_length * 0.5 + TimedGate.PANEL_DEPTH * 0.5 + 0.4 \
				if car.data != null else 2.6
			var inside := absf(local.x) < half + 0.2 and absf(local.z) < reach \
				and local.y > -1.5 and local.y < g.panel_height_m + 1.5
			var touching := g.wall_on() and inside
			if touching and not bool(_touch.get(key, false)):
				var arr: Array = _hits[id]
				arr[1 if car.is_player else 0] += 1
				print("[bariera-izbita] t=%5.1fs  %s  %s  v=%4.1f  local=(%.1f, %.1f)" % [
					_t, g.name, car.pilot_name, car.linear_velocity.length(), local.x, local.z])
			_touch[key] = touching
			if g.wall_on() and absf(local.x) < half and absf(local.z) < TimedGate.PANEL_DEPTH:
				_breach[id] = int(_breach[id]) + 1
			var past := false
			if car.route == g.branch_index and br != null and not br.dists.is_empty():
				var dd: float = br.dists[clampi(car.road_index, 0, br.dists.size() - 1)]
				past = dd > g.mouth_dist_m + 5.0
			if past and not bool(_past.get(key, false)):
				_passes[id] = int(_passes[id]) + 1
			_past[key] = past


## Maturarea gurii (vezi antetul). Ieftina: doar masinile la < 80 m de capul
## benzii cauta cel mai apropiat punct al ei.
func _sweep() -> void:
	var track: Track = _race.track
	if track.routes.size() < 2:
		return
	var br := track.route_at(1)
	if br.baked.is_empty():
		return
	for car: Car in _race.cars:
		var id := car.get_instance_id()
		var pending: Array = _sw_pending.get(id, [])
		# Atribuirea: a luat banda -> „iau"; 3 s fara banda -> „ceilalti".
		if not pending.is_empty():
			if car.route == 1:
				for e: Array in pending:
					(_sw_take[e[0]] as Array).append(e[1])
					_sw_raw(car, e[0], e[1], "iau")
				pending = []
			elif _t - float(_sw_since.get(id, _t)) > 3.0:
				for e: Array in pending:
					(_sw_other[e[0]] as Array).append(e[1])
				pending = []
			_sw_pending[id] = pending
		var pos := car.global_position
		if pos.distance_to(br.baked[0]) > 80.0:
			_sw_prev[id] = -1.0
			continue
		var i := br.closest_index_global(pos)
		var n := br.baked.size()
		var dir := br.baked[mini(i + 1, n - 1)] - br.baked[maxi(i - 1, 0)]
		dir.y = 0.0
		if dir.length_squared() < 0.0001:
			continue
		var side := dir.normalized().cross(Vector3.UP)
		var lat := (pos - br.baked[i]).dot(side)
		var dist: float = br.dists[i]
		var prev: float = _sw_prev.get(id, -1.0)
		_sw_prev[id] = dist if absf(lat) < 20.0 else -1.0
		if prev < 0.0 or absf(lat) >= 20.0 or dist - prev > 5.0 or dist <= prev:
			continue
		var d := SWEEP_FROM
		while d <= SWEEP_TO + 0.01:
			if prev < d and dist >= d:
				if car.route == 1:
					(_sw_take[d] as Array).append(lat)
					_sw_raw(car, d, lat, "iau")
				elif absf(lat) < SWEEP_NEAR:
					if pending.is_empty():
						_sw_since[id] = _t
					pending.append([d, lat])
					_sw_pending[id] = pending
			d += SWEEP_STEP


## O linie per trecere, doar cu `--sweep-raw` (pentru distributii exacte).
func _sw_raw(car: Car, d: float, lat: float, kind: String) -> void:
	if not _sw_raw_on:
		return
	print("[maturare] %s d=%.0f lat=%.2f v=%.1f %s" % [kind, d, lat,
		car.linear_velocity.length(), car.pilot_name])


func _sweep_report() -> void:
	print("--- maturarea gurii (banda 1; laterala cu semn fata de axa benzii, m; + = dreapta in sensul mersului)")
	var d := SWEEP_FROM
	while d <= SWEEP_TO + 0.01:
		var a: Array = (_sw_take[d] as Array).duplicate()
		var o: Array = (_sw_other[d] as Array).duplicate()
		a.sort()
		o.sort()
		var line := "  d=%4.0f  iau n=%3d" % [d, a.size()]
		if not a.is_empty():
			line += " min %6.2f p5 %6.2f med %6.2f p95 %6.2f max %6.2f" % [a[0],
				a[int(a.size() * 0.05)], a[a.size() / 2], a[mini(int(a.size() * 0.95), a.size() - 1)], a[a.size() - 1]]
		line += "  |  ceilalti n=%3d" % o.size()
		if not o.is_empty():
			line += " min %6.2f max %6.2f" % [o[0], o[o.size() - 1]]
		print(line)
		d += SWEEP_STEP


func report() -> void:
	_sweep_report()
	for g in _gates:
		var id := g.get_instance_id()
		var arr: Array = _hits[id]
		print("--- bariera %s (%s, banda %d): inchideri %d, deschideri %d, izbituri in bara inchisa AI=%d jucator=%d, brese %d cadre, treceri dincolo de bara %d, shortcut_open %.1fs, bara jos %.1fs"
			% [g.name, "deschisa implicit" if g.default_open else "inchisa implicit",
				g.branch_index, g.closes, g.opens, int(arr[0]), int(arr[1]), int(_breach[id]),
				int(_passes[id]), float(_open_s[id]), float(_wall_s[id])])
	for p in _plates:
		var d: Dictionary = _press_by[p.get_instance_id()]
		print("--- placa %s: %d apasari %s" % [p.name, p.presses, str(d)])
	for r in _reps:
		print("--- repetitor %s: %d treceri prin stalp (< %.1f m)" % [r.name,
			int(_rep_cross[r.get_instance_id()]), REP_NEAR])
