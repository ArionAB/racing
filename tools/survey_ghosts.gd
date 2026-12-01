extends Node
## Cauta FANTOMELE de pe marginea drumului: obiecte care se VAD la inaltimea caroseriei, langa
## carosabil, dar n-au niciun colizor — masina trece prin ele.
##
##   godot --headless --fixed-fps 60 --path . res://tools/SurveyGhosts.tscn -- --track=Track19 --no-batch
##   ... -- --all --no-batch                       toate pistele din TRACK_SCENES
##   ... -- --track=Track19 --no-batch --depth=12  cat de departe de margine se cauta (m)
##   ... -- --out=C:/cale/raport.json              scrie si raportul brut (JSON)
##
## `--no-batch` e OBLIGATORIU pentru atribuire: fara el decorul e copt in MultiMesh pe celule si
## numele nodului (deci GLB-ul / generatorul) se pierde. Fizica e aceeasi in ambele moduri.
##
## Cum: fiecare mesh VIZIBIL (MeshInstance3D si fiecare instanta de MultiMesh din coridor) primeste
## temporar o forma trimesh pe un strat separat (`GHOST_LAYER`), pe care nu-l vede nimic altceva.
## Apoi o cutie cat caroseria (de la sol+0,40 la sol+1,10 m) se plimba pe ambele margini, din 1 in
## 1 m spre exterior, pana la `--depth`. Unde cutia atinge vizual dar NU atinge niciun colizor
## real, punctul e fantoma. Linia spre exterior se opreste la primul colizor real (zid, faleza,
## stanca solida): ce e in spatele lui nu se poate lovi. Decorul lovibil (`BumpProp.LAYER`) nu
## opreste linia si nici nu „acopera" — piesele lui au colizorul lor, deci nu ies fantoma oricum.
##
## Raportul grupeaza pe SURSA (calea nodului fara sufixe numerice + numele mesh-ului) si da, per
## sursa: cate puncte, distanta minima de la margine, un exemplu de pozitie si fractia turului.
## Vegetatia care se leagana / iarba sunt fantome INTENTIONATE (decizii din track_decor.gd);
## raportul le marcheaza „moale" dupa nume si material, dar decizia ramane la cititor.

const GHOST_LAYER: int = 1 << 29
## Cutia caroseriei: jumatati de latura. Inaltimea: sol+0,40 .. sol+1,10.
const BOX_HALF := Vector3(0.6, 0.35, 0.6)
const BOX_LIFT: float = 0.75
const STEP_ALONG_M: float = 2.0
const STEP_OUT_M: float = 1.0
## Instantele de MultiMesh mai departe de atat de axa (plus raza lor) nu primesc forma.
const CORRIDOR_PAD_M: float = 8.0
## Noduri (si tot ce e sub ele) care nu sunt obiecte de lovit.
const SKIP_NAMES: Array[String] = ["propcontact", "hazard", "water", "decal", "wear", "skyband",
	"sky_band", "shadow", "ripple", "foam", "splash"]

var _depth: float = 12.0
var _out_path: String = ""
var _report: Dictionary = {}
## rid al corpului fantoma -> {"src": String, "kind": String, "inst": Array[int] (pt MultiMesh)}
var _bodies: Dictionary = {}
var _rids: Array[RID] = []
var _shape_cache: Dictionary = {}
## Buffere MultiMesh sarite fiindca instantele lor nu se pot citi headless (vezi _add_multimesh).
var _mm_blind: int = 0


func _ready() -> void:
	var stems: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--track="):
			var a := arg.trim_prefix("--track=")
			var idx := GameState.resolve_track_arg(a)
			if idx < 0:
				push_error("SurveyGhosts: pista invalida '%s'" % a)
				get_tree().quit(2)
				return
			stems.append(String(GameState.TRACK_SCENES[idx]).get_file().get_basename())
		elif arg == "--all":
			for scene in GameState.TRACK_SCENES:
				stems.append(String(scene).get_file().get_basename())
		elif arg.begins_with("--depth="):
			_depth = float(arg.trim_prefix("--depth="))
		elif arg.begins_with("--out="):
			_out_path = arg.trim_prefix("--out=")
	if not OS.get_cmdline_user_args().has("--no-batch"):
		push_warning("SurveyGhosts: fara --no-batch atribuirea pe surse e oarba (MultiMesh copt)")
	await get_tree().process_frame
	for stem in stems:
		await _survey(stem)
	if not _out_path.is_empty():
		var f := FileAccess.open(_out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(_report, "  "))
		f.close()
		print("[ghost] raport scris: %s" % _out_path)
	get_tree().quit(0)


func _survey(stem: String) -> void:
	var t0 := Time.get_ticks_msec()
	var track := (load("res://scenes/tracks/%s.tscn" % stem) as PackedScene).instantiate() as Track
	get_tree().root.add_child(track)
	for _k in 8:
		await get_tree().physics_frame
	var space := track.get_world_3d().direct_space_state
	_bodies.clear()
	_rids.clear()
	_mm_blind = 0
	var n_mesh := _register_visuals(track, track, space)
	for _k in 2:
		await get_tree().physics_frame

	var n := track.baked.size()
	var lap := float(track._dists[n])
	var spacing := lap / float(n)
	var stride := maxi(1, int(round(STEP_ALONG_M / spacing)))
	var box := BoxShape3D.new()
	box.size = BOX_HALF * 2.0
	var q_ghost := PhysicsShapeQueryParameters3D.new()
	q_ghost.shape = box
	q_ghost.collision_mask = GHOST_LAYER
	q_ghost.collide_with_areas = false
	var q_real := PhysicsShapeQueryParameters3D.new()
	q_real.shape = box
	q_real.collision_mask = 0xFFFFFFFF & ~GHOST_LAYER & ~BumpProp.LAYER
	q_real.collide_with_areas = false
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 0xFFFFFFFF & ~GHOST_LAYER & ~BumpProp.LAYER

	var sources: Dictionary = {}
	var samples := 0
	var i := 0
	while i < n:
		if track._road_gap(i) or track._bridge_mix(i) > 0.05:
			i += stride
			continue
		var side := track._side_at(i)
		side.y = 0.0
		side = side.normalized()
		var hw := track.width_at_index(i)
		var base := track.baked[i]
		for sgn: float in [1.0, -1.0]:
			var out := side * sgn
			var d := 0.5
			while d <= _depth:
				var p := base + out * (hw + d)
				d += STEP_OUT_M
				# Pe alt carosabil (alta bucla, scurtatura) nu e margine.
				if _on_any_road(track, p):
					continue
				ray.from = Vector3(p.x, base.y + 6.0, p.z)
				ray.to = Vector3(p.x, base.y - 12.0, p.z)
				var hit := space.intersect_ray(ray)
				if hit.is_empty():
					break # nimic sub (rapa, apa): masina nu sta aici
				var ground_y: float = (hit["position"] as Vector3).y
				if ground_y > base.y + 3.0:
					break # malul urca peste 3 m: perete natural
				var xf := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)),
					Vector3(p.x, ground_y + BOX_LIFT, p.z))
				q_real.transform = xf
				samples += 1
				if not space.intersect_shape(q_real, 1).is_empty():
					break # primul colizor real: ce e dincolo nu se mai poate lovi
				q_ghost.transform = xf
				for g: Dictionary in space.intersect_shape(q_ghost, 8):
					var info: Dictionary = _bodies.get(g["rid"], {})
					if info.is_empty():
						continue
					var key := String(info["src"])
					if not sources.has(key):
						sources[key] = {"hits": 0, "min_edge": 1e9, "at": Vector3.ZERO,
							"frac": 0.0, "soft": bool(info["soft"]), "kind": info["kind"],
							"node": info["node"], "mesh": info["mesh"], "fracs": [], "owners": {}}
					var s: Dictionary = sources[key]
					s["hits"] = int(s["hits"]) + 1
					var edge_d := d - STEP_OUT_M
					var frac := float(track._dists[i]) / lap
					if edge_d < float(s["min_edge"]):
						s["min_edge"] = edge_d
						s["at"] = p
						s["frac"] = frac
					var ow: Dictionary = s["owners"]
					var okey := "%s|%s" % [info["owner"], info["mode"]]
					if not ow.has(okey) or edge_d < float(ow[okey]):
						ow[okey] = edge_d
					var fr: Array = s["fracs"]
					if fr.is_empty() or absf(float(fr[-1]) - frac) > 0.01:
						if fr.size() < 12:
							fr.append(snappedf(frac, 0.001))
		i += stride

	_free_bodies()
	var keys := sources.keys()
	keys.sort_custom(func(a, b): return int(sources[a]["hits"]) > int(sources[b]["hits"]))
	print("")
	print("=== %s: %d mesh-uri vizibile inregistrate, %d puncte, %d surse fantoma, %d ms ===" % [
		stem, n_mesh, samples, keys.size(), Time.get_ticks_msec() - t0])
	if _mm_blind > 0:
		print("  (%d buffere MultiMesh sarite: headless nu le pastreaza instantele — CityFill, paduri)" % _mm_blind)
	print("  hits  edge   fel   sursa  |  mesh  |  exemplu (x,z) frac  |  fractii")
	var rows: Array = []
	for k in keys:
		var s: Dictionary = sources[k]
		var at: Vector3 = s["at"]
		print("  %4d  %4.1fm %s  %s  |  %s  |  (%.0f, %.0f) %.3f  |  %s" % [int(s["hits"]),
			float(s["min_edge"]), "moale" if bool(s["soft"]) else "TARE ", k, String(s["mesh"]),
			at.x, at.z, float(s["frac"]), str(s["fracs"])])
		rows.append({"src": k, "hits": s["hits"], "min_edge": s["min_edge"], "soft": s["soft"],
			"kind": s["kind"], "node": s["node"], "mesh": s["mesh"], "owners": s["owners"],
			"at": [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)],
			"frac": s["frac"], "fracs": s["fracs"]})
	_report[stem] = rows
	track.queue_free()
	for _k in 3:
		await get_tree().process_frame


func _on_any_road(track: Track, p: Vector3) -> bool:
	for r in track.routes.size():
		var ci := track.closest_index_global(p, r)
		if ci >= 0 and track.is_on_road(ci, p, r):
			return true
	return false


## Inregistreaza recursiv fiecare mesh vizibil ca forma pe stratul fantoma. Intoarce cate.
func _register_visuals(track: Track, node: Node, space: PhysicsDirectSpaceState3D) -> int:
	var count := 0
	if node is Node3D and not (node as Node3D).visible:
		return 0
	# Corpuri mobile (piese lovibile, hazarde): au fizica proprie, nu-s decor.
	if node is RigidBody3D or node is CharacterBody3D or node is AnimatableBody3D:
		return 0
	# Nu-s obiecte: umbre de contact (disc MUL), hazardele (au corpul lor, mobil), apa, decaluri.
	var nm := String(node.name).to_lower()
	for w in SKIP_NAMES:
		if nm.contains(w):
			return 0
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
				count += _add_mesh(track, node as MeshInstance3D)
			elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
				count += _add_multimesh(track, node as MultiMeshInstance3D)
	for c in node.get_children():
		count += _register_visuals(track, c, space)
	return count


func _shape_for(mesh: Mesh) -> Shape3D:
	if _shape_cache.has(mesh):
		return _shape_cache[mesh]
	var s: Shape3D = null
	if mesh.get_faces().size() >= 3:
		s = mesh.create_trimesh_shape()
	_shape_cache[mesh] = s
	return s


func _near_road(track: Track, center: Vector3, radius: float) -> bool:
	for r in track.routes.size():
		var ci := track.closest_index_global(center, r)
		if ci < 0:
			continue
		var hw := track.width_at_index(ci) if r == 0 else track.route_at(r).half_width
		if track.lateral_distance(ci, center, r) - radius < hw + _depth + CORRIDOR_PAD_M:
			return true
	return false


func _add_mesh(track: Track, mi: MeshInstance3D) -> int:
	var aabb := mi.global_transform * mi.mesh.get_aabb()
	var radius := aabb.size.length() * 0.5
	# Mesh-urile uriase (teren, sosea, cer, apa) se testeaza oricum; cele mici doar in coridor.
	if radius < 60.0 and not _near_road(track, aabb.get_center(), radius):
		return 0
	var shape := _shape_for(mi.mesh)
	if shape == null:
		return 0
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(body, shape.get_rid(), Transform3D.IDENTITY)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, mi.global_transform)
	PhysicsServer3D.body_set_collision_layer(body, GHOST_LAYER)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_set_space(body, track.get_world_3d().space)
	_bodies[body] = _info(track, mi, mi.mesh, "mesh")
	_rids.append(body)
	return 1


func _add_multimesh(track: Track, mmi: MultiMeshInstance3D) -> int:
	var mm := mmi.multimesh
	if mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
		return 0
	var shape := _shape_for(mm.mesh)
	if shape == null:
		return 0
	var local_aabb := mm.mesh.get_aabb()
	var body := RID()
	var added := 0
	var count := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	# HEADLESS, serverul de randare e cel „dummy" si NU pastreaza transformarile instantelor:
	# `get_instance_transform` intoarce identitatea pentru toate. Fara garda, fiecare casa din
	# CityFill aparea in centrul bufferului ei — asa a „gasit" sonda case din Kyoto la 0,5 m de
	# asfalt, aflate de fapt la 7,6 m+. Un buffer care nu-si poate citi instantele se sare (si se
	# numara), nu se ghiceste.
	if count > 1 and mm.get_instance_transform(0) == mm.get_instance_transform(1) \
			and mm.get_instance_transform(0) == Transform3D.IDENTITY:
		_mm_blind += 1
		return 0
	for k in count:
		var xf := mmi.global_transform * mm.get_instance_transform(k)
		var aabb := xf * local_aabb
		if not _near_road(track, aabb.get_center(), aabb.size.length() * 0.5):
			continue
		if not body.is_valid():
			body = PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_collision_layer(body, GHOST_LAYER)
			PhysicsServer3D.body_set_collision_mask(body, 0)
		PhysicsServer3D.body_add_shape(body, shape.get_rid(), xf)
		added += 1
	if body.is_valid():
		PhysicsServer3D.body_set_space(body, track.get_world_3d().space)
		_bodies[body] = _info(track, mmi, mm.mesh, "multimesh")
		_rids.append(body)
	return 1 if added > 0 else 0


func _info(track: Track, node: Node, mesh: Mesh, kind: String) -> Dictionary:
	var path := String(track.get_path_to(node))
	# Sufixele numerice (@MeshInstance3D@123, Rock_17, ...) grupeaza copiile aceleiasi surse.
	var re := RegEx.create_from_string("[@_]?[0-9]+")
	var src := re.sub(path, "", true)
	var re2 := RegEx.create_from_string("@[A-Za-z0-9]+@")
	src = re2.sub(src, "", true)
	var mesh_name := mesh.resource_name
	if mesh_name.is_empty():
		mesh_name = mesh.resource_path.get_file()
	if mesh_name.is_empty():
		mesh_name = mesh.get_class()
	# Sursa GLB: urca pana la primul stramos cu scene_file_path.
	var glb := ""
	var owner_path := path
	var mode := ""
	var cur: Node = node
	while cur != null and cur != track:
		if not cur.scene_file_path.is_empty():
			glb = cur.scene_file_path.get_file()
			owner_path = String(track.get_path_to(cur))
			mode = String(cur.get_meta("coliziune", ""))
			break
		cur = cur.get_parent()
	var low := (src + " " + mesh_name + " " + glb).to_lower()
	var soft := false
	for w in ["grass", "iarba", "tuft", "smoc", "fern", "flower", "floare", "reed", "stuf",
			"leaf", "frunz", "shrub", "bush", "tufa", "tufis", "sway", "canopy", "crown", "coroana",
			"foliage", "ivy", "vine", "moss", "petal", "bamboo_leaf", "smoke", "fum", "mist", "cloud",
			"bujor", "rosette", "plant", "densegrass", "heather", "lavender", "lavanda", "sedge"]:
		if low.contains(w):
			soft = true
			break
	var gi := node as GeometryInstance3D
	var mat := gi.material_override if gi != null else null
	if mat == null and mesh.get_surface_count() > 0:
		mat = mesh.surface_get_material(0)
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var sp := (mat as ShaderMaterial).shader.resource_path.to_lower()
		if sp.contains("sway") or sp.contains("grass") or sp.contains("foliage") or sp.contains("wind"):
			soft = true
	return {"src": src + ("  [" + glb + "]" if not glb.is_empty() else ""), "kind": kind,
		"node": path, "mesh": mesh_name, "soft": soft, "owner": owner_path, "mode": mode}


func _free_bodies() -> void:
	for b in _rids:
		PhysicsServer3D.free_rid(b)
	_rids.clear()
	_bodies.clear()
	_shape_cache.clear()
