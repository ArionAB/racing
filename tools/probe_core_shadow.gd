extends Node
## GARDA MIEZULUI DOAR-UMBRA (dec 2026, `Palette.core_shadow_only`).
##
## Arborii cu coroana punctata aveau trei desene pe specie: trunchi, miezul
## neluminat (`*_Core`) si cardurile (`*_Leaves`). Dezvoltatorul a ales pe
## captura variantelor A-F „cardurile fara miez": miezul nu se mai deseneaza in
## culoare, dar ramane arunca-umbra (cardurile au `shadows_disabled`).
##
##   godot --headless --path . res://tools/ProbeCoreShadow.tscn [-- --sabotage]
##
## Contracte, pe pistele cu arbori punctati din toate cele patru cai de
## constructie (nod WorldProp, stol, covor, padure MeshForest):
##   1. niciun miez nu se deseneaza in culoare: orice geometrie care poarta
##      materialul miezului e SHADOWS_ONLY — singura exceptie e o felie de
##      padure care e ea insasi sursa umbrei (cast ON, fara copie de umbra);
##   2. umbra ramane: exista miezuri SHADOWS_ONLY (nu s-au sters);
##   3. cardurile se deseneaza in continuare;
##   4. pe nivelul Low (pista fara umbre) nici felia de padure nu mai pastreaza
##      miezul pentru umbra ei.
## `--sabotage` construieste cu `core_shadow_only = false` (infatisarea veche):
## contractul 1 TREBUIE sa pice, altfel garda nu vede nimic.

const TRACKS := ["res://scenes/tracks/Track20.tscn", "res://scenes/tracks/Track18.tscn",
	"res://scenes/tracks/Track23.tscn", "res://scenes/tracks/Track24.tscn"]

const LOW_TRACK := "res://scenes/tracks/Track18.tscn"

var _fails := 0


func _check(what: String, ok: bool, detail: String = "") -> void:
	print("  %s  %s%s" % ["OK  " if ok else "PICA", what,
		"" if detail.is_empty() else "  (" + detail + ")"])
	if not ok:
		_fails += 1


func _ready() -> void:
	var sabotage := "--sabotage" in OS.get_cmdline_user_args()
	Palette.core_shadow_only = not sabotage
	print("ProbeCoreShadow%s" % (" — SABOTAJ (miezul desenat)" if sabotage else ""))
	var runs: Array = []
	for path: String in TRACKS:
		runs.append([path, 1])
	# Pe Low pista se construieste fara umbre: acolo nici padurea nu mai are
	# nevoie de miez, deci nu ramane NICIUNUL in culoare.
	runs.append([LOW_TRACK, 0])
	for run: Array in runs:
		var path := String(run[0])
		Track.gfx_tier = int(run[1])
		var track := (load(path) as PackedScene).instantiate() as Node3D
		add_child(track)
		for _i in 6:
			await get_tree().physics_frame
		_audit("%s%s" % [path.get_file().get_basename(), " (Low)" if int(run[1]) == 0 else ""],
			track, int(run[1]) == 0)
		track.queue_free()
		await get_tree().process_frame
	Track.gfx_tier = 1
	if sabotage:
		print("VERDICT %s" % ("OK (sabotajul a fost prins)" if _fails > 0 else "PICA (sabotajul a trecut nevazut)"))
		get_tree().quit(0 if _fails > 0 else 1)
	else:
		print("VERDICT %s" % ("OK" if _fails == 0 else "PICA (%d)" % _fails))
		get_tree().quit(0 if _fails == 0 else 1)


func _audit(name: String, track: Node, low: bool) -> void:
	var drawn := 0       # miez in pasa de culoare (incalcare)
	var forest_self := 0 # felie de padure care isi arunca singura umbra (permis)
	var shadow_only := 0
	var leaves := 0
	var stack: Array[Node] = [track]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var gi := n as GeometryInstance3D
		if gi == null or not gi.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			mesh = (gi as MeshInstance3D).mesh
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		if mesh == null:
			continue
		var has_core := Palette.is_core_material(gi.material_override)
		var has_leaf := Palette.is_leaf_material(gi.material_override)
		for si in mesh.get_surface_count():
			var m := mesh.surface_get_material(si)
			has_core = has_core or Palette.is_core_material(m)
			has_leaf = has_leaf or Palette.is_leaf_material(m)
		if has_leaf and gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			leaves += 1
		if not has_core:
			continue
		if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			shadow_only += 1
		elif gi is MultiMeshInstance3D and gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
				and _is_forest(gi) and not _has_shadow_twin(gi):
			forest_self += 1
		else:
			drawn += 1
			if drawn <= 12:
				print("    miez desenat: %s [%s] cast=%d" % [track.get_path_to(gi), gi.get_class(), gi.cast_shadow])
	print("%s: miez in culoare %d, miez doar-umbra %d, felii de padure cu umbra proprie %d, carduri desenate %d"
		% [name, drawn, shadow_only, forest_self, leaves])
	_check("%s: niciun miez desenat in culoare" % name, drawn == 0, "%d" % drawn)
	if low:
		_check("%s: nici padurea nu deseneaza miezul" % name, forest_self == 0, "%d" % forest_self)
	_check("%s: umbra miezului ramane" % name, shadow_only > 0, "%d" % shadow_only)
	_check("%s: cardurile se deseneaza" % name, leaves > 0, "%d" % leaves)


func _is_forest(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is MeshForest:
			return true
		p = p.get_parent()
	return false


## Felia are o copie doar-umbra (`<nume>_umbra`) langa ea?
func _has_shadow_twin(gi: Node) -> bool:
	return gi.get_parent() != null and gi.get_parent().has_node(NodePath(String(gi.name) + "_umbra"))
