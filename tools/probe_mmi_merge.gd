extends Node
## GARDA CONTOPIRII LOTURILOR (dec 2026, `TrackDecorBatch.merge_multimeshes`).
##
## Contopirea strange MultiMesh-urile vecine cu aceeasi cheie de randare intr-unul
## singur pe celula. Pe ecran nu trebuie sa se schimbe NIMIC: aceleasi instante,
## pe acelasi mesh, cu acelasi material si aceeasi umbra.
##
##   godot --headless --path . res://tools/ProbeMmiMerge.tscn [-- --sabotaj=pierdut|dublu]
##
## Fiecare pista se construieste de doua ori, fara si cu contopire, si se numara
## instantele VIZIBILE din DecorManual + Decor pe cheie (mesh, material, umbra,
## straturi, distanta de taiere). Contracte:
##   1. numaratoarea e identica pe fiecare cheie (nimic pierdut, nimic dublat);
##   2. contopirea chiar a strans ceva (mai putine MultiMesh-uri vizibile).
## Headless transformarile din buffer sunt zero (serverul fals nu le tine), deci
## aici se verifica numaratoarea; pozitiile s-au verificat pe pixeli, cu fereastra
## (capturi cu si fara `--no-mmi-merge`: diferente doar pe apa si feriboturi).
## Sabotaje (trebuie sa pice): `pierdut` ascunde un lot contopit, `dublu`
## reaprinde o sursa ascunsa.

const TRACKS := ["res://scenes/tracks/Track20.tscn", "res://scenes/tracks/Track17.tscn",
	"res://scenes/tracks/Track16.tscn"]

var _fails := 0
var _sabotage := ""


func _check(what: String, ok: bool, detail: String = "") -> void:
	print("  %s  %s%s" % ["OK  " if ok else "PICA", what,
		"" if detail.is_empty() else "  (" + detail + ")"])
	if not ok:
		_fails += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sabotaj="):
			_sabotage = a.trim_prefix("--sabotaj=")
	print("ProbeMmiMerge%s" % ("" if _sabotage == "" else " — SABOTAJ " + _sabotage))
	TrackDecorBatch.merge_allow_headless = true
	for path: String in TRACKS:
		TrackDecorBatch.merge_enabled = false
		var a := await _census(path, false)
		TrackDecorBatch.merge_enabled = true
		var b := await _census(path, true)
		_compare(path.get_file().get_basename(), a, b)
	TrackDecorBatch.merge_allow_headless = false
	if _sabotage != "":
		print("VERDICT %s" % ("OK (sabotajul a fost prins)" if _fails > 0 else "PICA (sabotajul a trecut nevazut)"))
		get_tree().quit(0 if _fails > 0 else 1)
	else:
		print("VERDICT %s" % ("OK" if _fails == 0 else "PICA (%d)" % _fails))
		get_tree().quit(0 if _fails == 0 else 1)


func _census(path: String, merged: bool) -> Dictionary:
	var track := (load(path) as PackedScene).instantiate() as Node3D
	add_child(track)
	# Coacerea si contopirea asteapta doua cadre dupa _ready (WorldProp amana).
	for _i in 8:
		await get_tree().process_frame
		await get_tree().physics_frame
	var roots: Array[Node] = []
	for nm in ["DecorManual", "Decor"]:
		var r := track.get_node_or_null(NodePath(nm))
		if r != null:
			roots.append(r)
	if merged and _sabotage != "":
		_apply_sabotage(roots)
	var counts := {}
	var mmis := 0
	for r in roots:
		for n in r.find_children("*", "MultiMeshInstance3D", true, false):
			var m := n as MultiMeshInstance3D
			if not m.is_visible_in_tree() or m.multimesh == null or m.multimesh.mesh == null:
				continue
			var c := m.multimesh.visible_instance_count
			if c < 0:
				c = m.multimesh.instance_count
			if c == 0:
				continue
			mmis += 1
			var key := _key(m)
			counts[key] = int(counts.get(key, 0)) + c
	track.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return {"counts": counts, "mmis": mmis}


## Cheia de randare, stabila intre doua constructii: mesh-urile refacute din cod
## sunt obiecte noi la fiecare constructie, deci mesh-ul se numeste prin nume +
## cutie + suprafete, nu prin id; materialele Palette sunt partajate (statice).
func _key(m: MultiMeshInstance3D) -> String:
	var mesh := m.multimesh.mesh
	var mat := m.material_override
	return "%s|%s|%d|%s|%d|%d|%.1f" % [mesh.resource_name, str(mesh.get_aabb()),
		mesh.get_surface_count(),
		_mat_key(mat),
		m.cast_shadow, m.layers, m.visibility_range_end]


## Materialele Palette sunt partajate (id stabil); un ShaderMaterial facut la
## fiecare constructie (quad-urile cu shader propriu) se numeste prin shader.
func _mat_key(mat: Material) -> String:
	if mat == null:
		return "-"
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		return "sh:" + (mat as ShaderMaterial).shader.resource_path
	return "%s#%d" % [mat.get_class(), mat.get_instance_id()]


func _apply_sabotage(roots: Array[Node]) -> void:
	for r in roots:
		var holder := r.get_node_or_null(^"Contopit")
		if holder == null:
			continue
		if _sabotage == "pierdut" and holder.get_child_count() > 0:
			(holder.get_child(0) as Node3D).visible = false
			return
		if _sabotage == "dublu":
			for n in r.find_children("*", "MultiMeshInstance3D", true, false):
				var m := n as MultiMeshInstance3D
				if not m.visible and m.get_parent() != holder and m.get_parent().is_visible_in_tree():
					m.visible = true
					return


func _compare(name: String, a: Dictionary, b: Dictionary) -> void:
	var ca: Dictionary = a["counts"]
	var cb: Dictionary = b["counts"]
	var diff := 0
	var first := ""
	var keys := {}
	for k in ca:
		keys[k] = true
	for k in cb:
		keys[k] = true
	for k in keys:
		if int(ca.get(k, 0)) != int(cb.get(k, 0)):
			diff += 1
			if first == "":
				first = "%s: %d -> %d" % [String(k).get_slice("|", 0), int(ca.get(k, 0)), int(cb.get(k, 0))]
			if diff <= 4:
				print("    cheie diferita: %s  %d -> %d" % [k, int(ca.get(k, 0)), int(cb.get(k, 0))])
	var total_a := 0
	for k in ca:
		total_a += int(ca[k])
	print("%s: %d MultiMesh vizibile -> %d, %d instante, %d chei" % [name, a["mmis"], b["mmis"], total_a, keys.size()])
	_check("%s: aceleasi instante pe fiecare cheie de randare" % name, diff == 0,
		"%d chei diferite%s" % [diff, "" if first == "" else ", prima " + first])
	_check("%s: contopirea a strans loturi" % name, int(b["mmis"]) < int(a["mmis"]),
		"%d -> %d" % [a["mmis"], b["mmis"]])
