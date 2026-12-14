extends Node
## COSTUL PASULUI DE FIZICA intr-o cursa reala, si cine il face.
##
## Pornit de captura de pe telefon (Ha Long, 11 dec 2026): 142-255 desene,
## 180-229k triunghiuri — nimic ridicat — dar `phys max 12 ms x 2.0 steps`.
## Un pas de fizica de 12 ms pe telefon cere doi pasi pe cadru, deci 24 ms
## doar fizica: 31-39 fps, oriunde pe pista. ProbePerf nu vede asta (masoara
## desene si GPU in puncte fixe); sonda asta masoara pasul.
##
## Porneste o cursa adevarata (jucatorul pe AI, 6 masini), cu --fixed-fps 60
## (un pas pe cadru, repetabil), sare peste numaratoarea inversa si noteaza pe
## fiecare pas: TIME_PHYSICS_PROCESS (scripturi + Jolt), corpurile active,
## perechile de coliziune. Cifrele sunt ale desktopului — se folosesc RELATIV
## (pista contra pista, cu si fara un grup), nu ca prezicere pentru telefon.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeHitch.tscn -- --track=15
##
##   --track=N       ca la ProbeRace (pozitie in TRACK_SCENES sau numar de scena)
##   --frames=1800   cati pasi se masoara dupa start (30 s de cursa)
##   --free=A,B      ATRIBUIRE: sterge (queue_free) nodurile cu numele date de
##                   sub pista INAINTE de start — corpuri, zone, scripturi cu tot.
##                   Prefix cu `*` = toate nodurile al caror nume INCEPE asa
##                   (ex. `*Ponton` = Ponton1..7)
##   --noproc=A,B    ATRIBUIRE script vs motor: opreste DOAR `_physics_process`
##                   / `_process` pe nodurile date si pe tot ce e sub ele;
##                   corpurile raman in lume (raman doar ce costa Jolt-ul)
##   --class=X       ATRIBUIRE pe clasa: sterge toate nodurile de tipul dat
##                   (ex. AnimatableBody3D, Area3D, RigidBody3D)

const RACE_SCENE: String = "res://scenes/race/Race.tscn"

var _track_index := 15
var _frames := 1800
var _free: PackedStringArray = []
var _class := ""
var _noproc: PackedStringArray = []
var _race: Node
var _player: Car
var _phys: Array[float] = []
var _active: Array[float] = []
var _pairs: Array[float] = []
var _started := false
var _warm := 0
## Noduri CREATE in timpul masuratorii, pe „cine le-a facut" (parintele +
## clasa). O cursa in regim nu creeaza aproape nimic; un hazard care se
## reconstruieste in fiecare cadru (cascada Fiordland, dec 2026: un setter care
## chema `_rebuild()` la fiecare scriere) apare aici cu sute de noduri pe secunda.
var _born := {}
var _born_total := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--track="):
			_track_index = GameState.resolve_track_index(int(a.get_slice("=", 1)))
		elif a.begins_with("--frames="):
			_frames = int(a.get_slice("=", 1))
		elif a.begins_with("--free="):
			_free = a.get_slice("=", 1).split(",", false)
		elif a.begins_with("--noproc="):
			_noproc = a.get_slice("=", 1).split(",", false)
		elif a.begins_with("--class="):
			_class = a.get_slice("=", 1)
	GameState.selected_track = _track_index
	GameState.champ_active = false
	GameState.total_laps = 99
	_race = (load(RACE_SCENE) as PackedScene).instantiate()
	add_child(_race)
	_player = _race.player
	var old: CarController = _player.controller
	_player.remove_child(old)
	old.free()
	var ai := AIController.new()
	_player.set_controller(ai)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	ai.configure(_race.track, rng, _race.cars)
	print("pista: ", GameState.track_label(_track_index))
	var track: Node = _race.track
	var removed := 0
	for n in _free:
		var hits: Array[Node] = []
		_collect(track, n, hits)
		if hits.is_empty():
			print("  NU gasesc: ", n)
		for h in hits:
			h.queue_free()
			removed += 1
	if _class != "":
		var hits: Array[Node] = []
		_collect_class(track, _class, hits)
		for h in hits:
			h.queue_free()
		removed += hits.size()
	for n in _noproc:
		var hits: Array[Node] = []
		_collect(track, n, hits)
		for h in hits:
			_stop_proc(h)
		print("  fara procesare: %s (%d)" % [n, hits.size()])
	if removed > 0:
		print("  sterse: %d noduri" % removed)
	var counts := {}
	_count(track, counts)
	print("  corpuri sub pista: %s" % str(counts))
	if "--census" in OS.get_cmdline_user_args():
		_census(track)


## Formele de coliziune pe grupuri: copilul direct al pistei sub care stau, plus
## tipul formei. Raspunde la „de unde vin miile de forme".
func _census(track: Node) -> void:
	var by_group := {}
	var by_type := {}
	for top in track.get_children():
		var n := _count_shapes(top, by_type)
		if n > 0:
			var key := str(top.name).rstrip("0123456789")
			by_group[key] = int(by_group.get(key, 0)) + n
	var keys := by_group.keys()
	keys.sort_custom(func(a, b) -> bool: return int(by_group[a]) > int(by_group[b]))
	print("  FORME pe grup (copil direct al pistei, cifrele de la coada taiate):")
	for k in keys.slice(0, 25):
		print("    %-40s %d" % [k, int(by_group[k])])
	print("  FORME pe tip: ", by_type)
	# Cate cutii ar fi avut zonele de repunere de sub apa rapelor INAINTE de
	# unirea in dreptunghiuri (una pe celula uda; vezi Track._add_merged_zone_boxes).
	if "_ravine_wet" in track:
		print("  celule ude in rape (cutii inainte de unire): %d" % (track._ravine_wet as Dictionary).size())


func _count_shapes(n: Node, by_type: Dictionary) -> int:
	var total := 0
	if n is CollisionShape3D and (n as CollisionShape3D).shape != null:
		var t := (n as CollisionShape3D).shape.get_class()
		by_type[t] = int(by_type.get(t, 0)) + 1
		total += 1
	for c in n.get_children():
		total += _count_shapes(c, by_type)
	return total


## Corpurile si formele de sub un nod: tip, strat/masca, forme cu triunghiuri.
func _inventory(n: Node, ind: String) -> void:
	var line := ""
	if n is CollisionObject3D:
		var co := n as CollisionObject3D
		line = "%s%s [%s] layer=%d mask=%d" % [ind, n.name, n.get_class(), co.collision_layer, co.collision_mask]
		if n is Area3D:
			line += " monitoring=%s" % (n as Area3D).monitoring
	elif n is CollisionShape3D:
		var sh := (n as CollisionShape3D).shape
		var extra := ""
		if sh is ConcavePolygonShape3D:
			extra = " tri=%d backface=%s" % [(sh as ConcavePolygonShape3D).get_faces().size() / 3, (sh as ConcavePolygonShape3D).backface_collision]
		elif sh is ConvexPolygonShape3D:
			extra = " pts=%d" % (sh as ConvexPolygonShape3D).points.size()
		line = "%s%s <%s>%s disabled=%s" % [ind, n.name, sh.get_class() if sh else "null", extra, (n as CollisionShape3D).disabled]
	if line != "":
		print(line)
	for c in n.get_children():
		_inventory(c, ind + "  ")


func _stop_proc(n: Node) -> void:
	n.set_physics_process(false)
	n.set_process(false)
	for c in n.get_children():
		_stop_proc(c)


func _collect(n: Node, pat: String, out: Array[Node]) -> void:
	for c in n.get_children():
		var nm := str(c.name)
		if (pat.begins_with("*") and nm.begins_with(pat.substr(1))) or nm == pat:
			out.append(c)
		else:
			_collect(c, pat, out)


func _collect_class(n: Node, cls: String, out: Array[Node]) -> void:
	for c in n.get_children():
		if c.is_class(cls) and not (c is Car):
			out.append(c)
		else:
			_collect_class(c, cls, out)


func _count(n: Node, counts: Dictionary) -> void:
	for c in n.get_children():
		for cls in ["StaticBody3D", "AnimatableBody3D", "RigidBody3D", "Area3D", "CollisionShape3D"]:
			if c.get_class() == cls:
				counts[cls] = int(counts.get(cls, 0)) + 1
		_count(c, counts)


func _physics_process(_delta: float) -> void:
	if not _started:
		if _player.race_active:
			_warm += 1
			if _warm > 30:
				_started = true
				get_tree().node_added.connect(_on_node_added)
				# Inventarul DUPA start: unele hazarde isi construiesc corpurile
				# amanat (PasajRotativ), deci la `_ready` subarborele e gol.
				for a in OS.get_cmdline_user_args():
					# Stergere DUPA start: pentru corpurile construite amanat.
					if a.begins_with("--free-late="):
						for nm in a.get_slice("=", 1).split(",", false):
							var hl: Array[Node] = []
							_collect(_race.track, nm, hl)
							for h in hl:
								h.queue_free()
							print("  sters la start: %s (%d)" % [nm, hl.size()])
					if a.begins_with("--inventory="):
						var hits: Array[Node] = []
						_collect(_race.track, a.get_slice("=", 1), hits)
						for h in hits:
							_inventory(h, "")
		return
	_phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	_active.append(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	_pairs.append(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	if _phys.size() >= _frames:
		_report()
		get_tree().quit(0)


static func _stats(a: Array[float]) -> String:
	var s := a.duplicate()
	s.sort()
	var n := s.size()
	var sum := 0.0
	for v in s:
		sum += v
	return "medie %.2f p50 %.2f p95 %.2f max %.2f" % [sum / n, s[n / 2], s[int(n * 0.95)], s[n - 1]]


func _on_node_added(n: Node) -> void:
	_born_total += 1
	var par := n.get_parent()
	var key := "%s <- %s" % [n.get_class(), par.name if par != null else "?"]
	_born[key] = int(_born.get(key, 0)) + 1


func _report() -> void:
	var keys := _born.keys()
	keys.sort_custom(func(a, b) -> bool: return int(_born[a]) > int(_born[b]))
	print("NODURI NOI in masuratoare: %d (%.1f / s)" % [_born_total, float(_born_total) / (float(_frames) / 60.0)])
	for k in keys.slice(0, 6):
		print("    %6d  %s" % [int(_born[k]), k])
	var pi: int = _race.cars.find(_player)
	print("frac jucator la final: %.3f (tur %d)" % [
		_race.track.frac_at(_player.road_index, _player.route), int(_race._progress[pi].laps)])
	print("FIZICA ms/pas:      ", _stats(_phys))
	print("corpuri active:     ", _stats(_active))
	print("perechi coliziune:  ", _stats(_pairs))
	print("REZULTAT FINAL: gata")
