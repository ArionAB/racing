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
##   - secundele cu `shortcut_open()` adevarat si cu bara jos.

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
var _t: float = 0.0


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
	print("probe_gate_watch: %d bariere, %d placi" % [_gates.size(), _plates.size()])


func _on_pressed(car: Car, plate: TriggerPlate) -> void:
	var d: Dictionary = _press_by[plate.get_instance_id()]
	var key: String = car.pilot_name if "pilot_name" in car else str(car.name)
	d[key] = int(d.get(key, 0)) + 1
	print("[placa] t=%5.1fs  %s  %s" % [_t, plate.name, key])


func _physics_process(delta: float) -> void:
	if _race == null or _race.state != Race.State.RUNNING:
		return
	_t += delta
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


func report() -> void:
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
