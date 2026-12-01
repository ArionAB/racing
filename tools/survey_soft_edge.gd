extends Node
## Acoperirea marginii moi: pe fiecare pista, ce decor FARA corp sta la cel mult
## 3 m de asfalt si daca registrul SoftVegetation il prinde (tufa / teren aspru)
## sau ramane fantoma curata (rest).
##
## CERE FEREASTRA. Decorul e copt in MultiMesh, iar headless transformarile
## instantelor ies zero/identitate (memoria multimesh-headless-transformari-
## identitate) — exact ce citeste registrul. Rulat cu --headless, unealta refuza.
##
##   godot --fixed-fps 60 --path . res://tools/SurveySoftEdge.tscn -- --all
##   ... -- --track=Track19 --top=25
##
## Iesire per pista: intrari in registru (tufe, pietre) dupa scoaterea celor
## solide, apoi instantele de langa drum pe categorii si numele cele mai dese
## din rest — lista din care se decide ce mai intra in NAME_RE / ROCK_RE.

const SoftVeg := preload("res://scenes/props/soft_vegetation.gd")
const NEAR_M: float = 3.0
const OVERHEAD_M: float = 1.2
const MIN_R: float = 0.15
const SKIP: Array[String] = ["propcontact", "hazard", "water", "decal", "wear", "skyband",
	"shadow", "ripple", "foam", "splash", "grass", "road", "kerb", "terrain", "sea", "cloud",
	"sky", "puddle", "trail"]

var _top: int = 20
var _cell_re: RegEx = RegEx.create_from_string("(_-?\\d*)+$")


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("SurveySoftEdge cere fereastra (MultiMesh headless citeste zero)")
		get_tree().quit(2)
		return
	var stems: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--track="):
			var idx := GameState.resolve_track_arg(arg.trim_prefix("--track="))
			if idx >= 0:
				stems.append(String(GameState.TRACK_SCENES[idx]).get_file().get_basename())
		elif arg == "--all":
			for scene in GameState.TRACK_SCENES:
				stems.append(String(scene).get_file().get_basename())
		elif arg.begins_with("--top="):
			_top = int(arg.trim_prefix("--top="))
	await get_tree().process_frame
	for stem in stems:
		await _survey(stem)
	get_tree().quit(0)


func _survey(stem: String) -> void:
	var track := (load("res://scenes/tracks/%s.tscn" % stem) as PackedScene).instantiate() as Track
	get_tree().root.add_child(track)
	for _k in 10:
		await get_tree().physics_frame
	await get_tree().process_frame
	var space := track.get_world_3d().direct_space_state
	SoftVeg.clear(track)
	SoftVeg.scan(track)
	var raw_v := SoftVeg.count(track)
	var raw_r := SoftVeg.rough_count(track)
	# Asezarea lenesa, fortata pe toate celulele: ce ramane e ce simte masina.
	SoftVeg.settle_all(track, space)
	print("=== %s: registru tufe %d -> %d, pietre %d -> %d (dupa scoaterea celor solide) ===" % [
		stem, raw_v, SoftVeg.count(track), raw_r, SoftVeg.rough_count(track)])

	var stats := {"veg": 0, "rough": 0, "rest": 0, "nod": 0, "solid": 0}
	var rest: Dictionary = {}
	_walk(track, track, space, stats, rest)
	print("  langa drum (<= %.0f m, fara corp, nu deasupra capului): tufe %d, pietre %d, REST %d, noduri necoapte %d; solide %d" % [
		NEAR_M, stats["veg"], stats["rough"], stats["rest"], stats["nod"], stats["solid"]])
	var names := rest.keys()
	names.sort_custom(func(a: String, b: String) -> bool:
		return int((rest[a] as Dictionary)["n"]) > int((rest[b] as Dictionary)["n"]))
	for i in mini(_top, names.size()):
		var r: Dictionary = rest[names[i]]
		print("    %5d  %-34s  h %.2f m  r %.2f m  min %.1f m de asfalt%s" % [
			int(r["n"]), names[i], float(r["h"]) / float(r["n"]), float(r["r"]) / float(r["n"]),
			float(r["dmin"]), "  [nod]" if bool(r["nod"]) else ""])
	track.queue_free()
	for _k in 3:
		await get_tree().process_frame


func _skip(nm: String) -> bool:
	var low := nm.to_lower()
	for s in SKIP:
		if low.contains(s) and not low.contains("tuft") and not low.contains("beach_grass"):
			return true
	return false


func _walk(track: Track, n: Node, space: PhysicsDirectSpaceState3D, stats: Dictionary,
		rest: Dictionary) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	if n is CollisionObject3D and not n is Area3D:
		# Tot ce sta sub un corp e lovibil sau solid prin el.
		return
	if n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var nm := String(mmi.name)
		if nm.begins_with("@"):
			# Chunk fara nume (MeshForest, turme, coaceri proprii): parintii spun ce e.
			var par := mmi.get_parent()
			var trail := ""
			for _k in 3:
				if par == null or par == track:
					break
				trail = String(par.name) + "/" + trail
				par = par.get_parent()
			nm = trail + (mmi.multimesh.mesh.resource_name if mmi.multimesh != null
				and mmi.multimesh.mesh != null and not mmi.multimesh.mesh.resource_name.is_empty() else "?")
		if not _skip(nm) and mmi.multimesh != null and mmi.multimesh.mesh != null:
			var mm := mmi.multimesh
			var box := mm.mesh.get_aabb()
			var g := mmi.global_transform
			var gs := g.basis.get_scale()
			for i in mm.instance_count:
				var xf := mm.get_instance_transform(i)
				_consider(track, space, nm, g * xf.origin, box, xf.basis.get_scale() * gs,
					false, stats, rest)
		return
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null and not _skip(String(mi.name)):
			_consider(track, space, String(mi.name), mi.global_position, mi.mesh.get_aabb(),
				mi.global_transform.basis.get_scale(), true, stats, rest)
	for c in n.get_children():
		_walk(track, c, space, stats, rest)


func _consider(track: Track, space: PhysicsDirectSpaceState3D, nm: String, p: Vector3,
		box: AABB, s: Vector3, is_node: bool, stats: Dictionary, rest: Dictionary) -> void:
	var r := 0.5 * maxf(box.size.x * s.x, box.size.z * s.z) * SoftVeg.RADIUS_FRACTION
	if r < MIN_R or box.position.y * s.y > OVERHEAD_M:
		return
	var ci := track.closest_index_global(p, 0)
	if ci < 0:
		return
	var d := track.lateral_distance(ci, p, 0) - track.width_at_index(ci) - r
	if d > NEAR_M or track.is_on_road(ci, p, 0):
		return
	if SoftVeg.solid_at(space, p):
		stats["solid"] = int(stats["solid"]) + 1
		return
	var stem := _cell_re.sub(nm, "")
	if is_node:
		stats["nod"] = int(stats["nod"]) + 1
	elif SoftVeg.is_bush_name(nm):
		stats["veg"] = int(stats["veg"]) + 1
		return
	elif SoftVeg.is_rock_name(nm):
		stats["rough"] = int(stats["rough"]) + 1
		return
	else:
		stats["rest"] = int(stats["rest"]) + 1
	var key := stem + (" [nod]" if is_node else "")
	if not rest.has(key):
		rest[key] = {"n": 0, "h": 0.0, "r": 0.0, "dmin": 1e9, "nod": is_node}
	var row: Dictionary = rest[key]
	row["n"] = int(row["n"]) + 1
	row["h"] = float(row["h"]) + box.end.y * s.y
	row["r"] = float(row["r"]) + r
	row["dmin"] = minf(float(row["dmin"]), maxf(d, 0.0))
