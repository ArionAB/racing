extends Node
## UNDE SE POATE PUNE O BARIERA LA GURA UNEI SCURTATURI? Unealta de masura
## (nu garda) pentru `TimedGate` + `TriggerPlate` (Piste vii, partea B).
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeGateSite.tscn -- --track=Track18
##   ... -- --track=Track18 --gate-m=40     (forteaza distanta portii pe banda)
##   ... -- --track=Track18 --speed=30      (viteza de cursa pentru secunde, m/s)
##   ... -- --track=Track18 --target-up=6.3 (inaltimea tintei peste drum, m: 1 = bara,
##                                           ~6,3 = lampa de pe stalp, `TimedGate.lamp_height()`)
##
## Trei intrebari, toate pe pista REALA (scena incarcata, rutele coapte), pentru
## banda 1 — singura pe care AIController o intreaba (`branch_is_open(1)`):
##
##   1. UNDE e gura: primul punct al benzii la care toata latimea ei (plus
##      stalpii portii) a iesit de pe asfaltul buclei principale si ramane asa
##      cel putin `CLEAR_RUN_M`. Mai devreme, bara ar sta pe sosea.
##   2. SE VEDE: de pe bucla, inainte de furca, linie de vedere libera spre
##      bara (trei puncte: mijloc si cele doua capete, la 1 m peste drum), din
##      ochiul CAMEREI (12,5 m in spate, 10 m sus, `ChaseCamera.DEFAULT_*`) si
##      din cabina (1,2 m). Raporteaza distanta de la care bara se vede CONTINUU
##      pana la furca, si cate secunde face asta la viteza de cursa.
##      LIMITA: razele lovesc doar CORPURI DE COLIZIUNE. Vegetatia si decorul
##      fara coliziune (MultiMesh-uri de copaci, portile de torii desenate) nu
##      opresc raza, deci cifra e o LIMITA DE SUS a vizibilitatii.
##   3. MERITA: lungimea benzii fata de bucla intre aceleasi doua fractii, si
##      castigul in secunde la viteza de cursa (cu plafonul `speed_factor` al
##      benzii aplicat pe banda).
##
## Si contextul: latimea gurii fata de cea mai lata masina din garaj, plus ce
## porti de banda (`Track.BRANCH_GATE_GROUP`) si ce usi pe bucla exista deja.

const CAR_DATA_DIR: String = "res://scenes/cars/data/"
## Cat trebuie sa ramana banda libera de sosea dupa gura (m).
const CLEAR_RUN_M: float = 8.0
## Marja dintre muchia benzii (+ stalp) si muchia soselei (m).
const CLEAR_MARGIN_M: float = 1.0
## Latimea unui stalp al portii, dincolo de muchia benzii (m).
const POST_W: float = 0.6
const CAM_BACK: float = 12.5
const CAM_UP: float = 10.0
const CAB_UP: float = 1.2
const SCAN_M: float = 300.0
const SCAN_STEP_M: float = 2.0

var _speed: float = 30.0
var _gate_m: float = -1.0
var _target_up: float = 1.0


func _ready() -> void:
	await get_tree().process_frame
	var only := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--track="):
			only = GameState.resolve_track_arg(arg.trim_prefix("--track="))
		elif arg.begins_with("--speed="):
			_speed = float(arg.trim_prefix("--speed="))
		elif arg.begins_with("--target-up="):
			_target_up = float(arg.trim_prefix("--target-up="))
		elif arg.begins_with("--gate-m="):
			_gate_m = float(arg.trim_prefix("--gate-m="))
	if only < 0:
		push_error("ProbeGateSite: cere --track=TrackNN")
		get_tree().quit(1)
		return
	var track := (load(GameState.TRACK_SCENES[only]) as PackedScene).instantiate() as Track
	get_tree().root.add_child(track)
	for _k in 4:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("=== %s ===" % GameState.track_label(only))
	_report(track)
	get_tree().quit(0)


func _widest_car() -> Array:
	var best_w := 0.0
	var best_id := ""
	for f in DirAccess.get_files_at(CAR_DATA_DIR):
		if not f.ends_with(".tres"):
			continue
		var d := load(CAR_DATA_DIR + f) as CarData
		if d != null and d.body_width > best_w:
			best_w = d.body_width
			best_id = String(d.id)
	return [best_w, best_id]


func _report(track: Track) -> void:
	print("rute: %d" % track.routes.size())
	if track.routes.size() < 2:
		print("FARA BANDA 1 — nimic de masurat")
		return
	var main := track.route_at(0)
	var br := track.route_at(1)
	print("banda 1: lungime %.1f m, semilatime %.2f m, speed_factor %.2f, detour %s, elevated %s, entry %.4f, exit %.4f"
		% [br.length(), br.half_width, br.speed_factor, br.detour, br.elevated,
			br.entry_frac, br.exit_frac])
	var gates: Array[String] = []
	for n in get_tree().get_nodes_in_group(Track.BRANCH_GATE_GROUP):
		gates.append("%s(branch %s)" % [n.name, str(n.get("branch_index"))])
	print("porti in BRANCH_GATE_GROUP: %s" % (", ".join(gates) if not gates.is_empty() else "niciuna"))
	print("poarta ingustata (branch_gate(1)): %s" % str(track.branch_gate(1)))
	# Decorul ancorat pe banda (tunelul de torii din Kyoto): unde incep poarta
	# mare si peretii, ca bariera sa nu intre in ei.
	for n in track.find_children("*", "Node3D", true, false):
		if "tunnel_start_dist" in n and "big_gate_dist" in n:
			print("decor pe banda: %s poarta mare la %.1f m, peretii de la %.1f m pana la %.1f m"
				% [n.name, float(n.big_gate_dist), float(n.tunnel_start_dist),
					float(n.tunnel_end_dist)])
	var doors := get_tree().get_nodes_in_group(SlidingHazard.DOOR_GROUP)
	print("usi pe bucla (door_hazards: cu usa inchisa AI-ul ia banda FORTAT): %d" % doors.size())

	# 3. castigul.
	var span := fposmod(br.exit_frac - br.entry_frac, 1.0)
	var main_seg := main.length() * span
	var t_main := main_seg / _speed
	# Plafonul benzii e din viteza maxima a masinii (~35 m/s), nu din viteza de
	# cursa: la 30 m/s un plafon de 0.85 x 35 = 29.75 abia musca.
	var t_br := br.length() / minf(_speed, 35.0 * br.speed_factor)
	print("CASTIG: bucla %.1f m vs banda %.1f m = %.1f m mai scurt; la %.0f m/s: %.2f s vs %.2f s = %.2f s castig (geometric, fara viraje)"
		% [main_seg, br.length(), main_seg - br.length(), _speed, t_main, t_br, t_main - t_br])

	# 1. gura.
	var gate_dist := _gate_m if _gate_m >= 0.0 else _find_mouth(track, br)
	if gate_dist < 0.0:
		print("GURA: banda nu iese de pe sosea pe toata lungimea ei — fara loc de poarta")
		return
	var gi := _index_at(br, gate_dist)
	var gpos := br.baked[gi]
	var gdir := _dir_at(br, gi)
	var side := gdir.cross(Vector3.UP).normalized()
	var mi := track.closest_index_global(gpos, 0)
	var w := _widest_car()
	print("GURA: la %.1f m pe banda, poz (%.1f, %.1f, %.1f); latime libera %.2f m; cea mai lata masina %s %.2f m (coliziune %.2f) -> raport %.2f"
		% [gate_dist, gpos.x, gpos.y, gpos.z, br.half_width * 2.0, w[1], w[0],
			float(w[0]) * 0.9, br.half_width * 2.0 / float(w[0])])
	print("      axa gurii la %.1f m de axa soselei (semilatimea soselei %.1f)"
		% [main.lateral_distance(mi, gpos), track.width_at_index(mi)])

	# 2. vizibilitatea.
	var space := track.get_world_3d().direct_space_state
	var up := Vector3.UP * _target_up
	var targets: Array[Vector3] = [gpos + up,
		gpos + up + side * br.half_width * 0.8,
		gpos + up - side * br.half_width * 0.8]
	print("      tinta vederii: %.1f m peste drum" % _target_up)
	var fork_i := track.closest_index_global(br.baked[0], 0)
	var bake := track.curve.bake_interval
	var n := main.baked.size()
	for eye_kind: String in ["camera", "cabina"]:
		var cont := -1.0
		var first_seen := -1.0
		var broken := false
		var blocker := ""
		var d := 0.0
		while d <= SCAN_M:
			var i := ((fork_i - int(round(d / bake))) % n + n) % n
			var p := main.baked[i]
			var fwd := _dir_at(main, i)
			var eye := p + Vector3.UP * CAB_UP
			if eye_kind == "camera":
				eye = p - fwd * CAM_BACK + Vector3.UP * CAM_UP
			var seen := false
			var hit_name := ""
			for t in targets:
				var q := PhysicsRayQueryParameters3D.create(eye, t)
				var hit := space.intersect_ray(q)
				if hit.is_empty() or (hit.position as Vector3).distance_to(t) < 0.6:
					seen = true
					break
				hit_name = str((hit.collider as Node).name) if hit.collider is Node else "?"
			if seen:
				first_seen = d
				if not broken:
					cont = d
			elif not broken:
				broken = true
				blocker = hit_name
			d += SCAN_STEP_M
		print("VEDERE (%s): continuu de la %.0f m inainte de furca = %.2f s la %.0f m/s; prima data vazuta la %.0f m; primul obstacol: %s"
			% [eye_kind, maxf(cont, 0.0), maxf(cont, 0.0) / _speed, _speed,
				first_seen, blocker if broken else "-"])
	print("      (furca = banda.baked[0]; AI-ul incepe momeala la %.0f m de ea, BRANCH_LURE_RANGE)"
		% Track.BRANCH_LURE_RANGE)
	_profile(track, br, space)


## PROFILUL GURII, la fiecare 2 m pe primii 60 m ai benzii: unde e asfaltul
## buclei (laterala cu semn a axei ei fata de axa benzii, + = dreapta in sensul
## mersului, ca in maturarea din `probe_gate_watch.gd`) si primul corp de
## coliziune spre stanga si spre dreapta, la 1 m peste drum (pereti, stalpi de
## poarta, decor). Un stalp de bariera pus la sau dincolo de acel corp nu e un
## obstacol nou; pus in gol, e — vezi ejectarile de la 19,5 m pe Kyoto.
func _profile(track: Track, br: TrackRoute, space: PhysicsDirectSpaceState3D) -> void:
	var main := track.route_at(0)
	print("PROFILUL GURII (d pe banda: bucla la laterala L cu semilatimea W; primul corp la stanga / dreapta)")
	var d := 0.0
	while d <= 60.0:
		var i := _index_at(br, d)
		var p := br.baked[i]
		var dir := _dir_at(br, i)
		var side := dir.cross(Vector3.UP).normalized()
		var mi := track.closest_index_global(p, 0)
		var mp := main.baked[mi]
		var lat_main := (mp - p).dot(side)
		var hits: Array[String] = []
		for sgn: float in [-1.0, 1.0]:
			var from := p + Vector3.UP * 1.0
			var q := PhysicsRayQueryParameters3D.create(from, from + side * sgn * 20.0)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				hits.append("  -  ")
			else:
				var nm := str((hit.collider as Node).name) if hit.collider is Node else "?"
				hits.append("%5.2f %s" % [sgn * from.distance_to(hit.position), nm])
		print("  d=%4.0f  bucla L=%6.2f W=%5.2f  |  stanga %s  |  dreapta %s"
			% [d, lat_main, track.width_at_index(mi), hits[0], hits[1]])
		d += 2.0


## Primul punct al benzii de la care, CLEAR_RUN_M la rand, muchia ei plus un
## stalp sta la cel putin CLEAR_MARGIN_M de muchia soselei.
func _find_mouth(track: Track, br: TrackRoute) -> float:
	var main := track.route_at(0)
	var start := -1.0
	for i in br.baked.size():
		var p := br.baked[i]
		var mi := track.closest_index_global(p, 0)
		var lat := main.lateral_distance(mi, p)
		var need := track.width_at_index(mi) + br.half_width + POST_W + CLEAR_MARGIN_M
		if lat >= need:
			if start < 0.0:
				start = br.dists[i]
			if br.dists[i] - start >= CLEAR_RUN_M:
				return start
		else:
			start = -1.0
	return -1.0


func _index_at(r: TrackRoute, dist_m: float) -> int:
	for i in r.dists.size():
		if r.dists[i] >= dist_m:
			return i
	return r.dists.size() - 1


func _dir_at(r: TrackRoute, i: int) -> Vector3:
	var n := r.baked.size()
	var a := r.baked[clampi(i, 0, n - 1)]
	var b := r.baked[clampi(i + 1, 0, n - 1)]
	if i + 1 >= n:
		a = r.baked[clampi(i - 1, 0, n - 1)]
		b = r.baked[clampi(i, 0, n - 1)]
	var d := b - a
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.FORWARD
