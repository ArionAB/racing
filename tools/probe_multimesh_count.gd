extends Node
## Numara OBIECTELE MultiMesh ale unei piste incarcate.
##
##   godot --headless --path . res://tools/ProbeMultiMeshCount.tscn -- --track=N
##
## --track=N e POZITIA din GameState.TRACK_SCENES (ca la Snapshot / ProbePerf).
##
## De ce exista: pe iPhone numarul de MultiMesh-uri e axa care omoara incarcarea
## (Kyoto murea la 4.407, mergea la 3.333; bugetul e 2.500, vezi
## `MeshForest.PHONE_MULTIMESH_BUDGET`), iar triunghiurile si desenele de pe
## desktop nu o arata. Arborii cu coroana punctata adauga obiecte: un stol
## `FlockProp` cu model punctat isi face pana la trei stoluri-copil (miez,
## carduri, masa de departe). Sonda doar RAPORTEAZA; compara inainte/dupa.

const BUDGET := 2500


func _ready() -> void:
	await get_tree().process_frame
	var idx := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--track="):
			idx = GameState.resolve_track_index(int(a.trim_prefix("--track=")))
	if idx < 0:
		printerr("ProbeMultiMeshCount: lipseste --track=N (pozitia din TRACK_SCENES)")
		get_tree().quit(2)
		return
	var scene := load(GameState.TRACK_SCENES[idx]) as PackedScene
	var track := scene.instantiate()
	add_child(track)
	for i in 12:
		await get_tree().process_frame
	var total := 0
	var visible_n := 0
	var instances := 0
	var by_parent := {}
	var stack: Array[Node] = [track]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mmi := n as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null:
			continue
		total += 1
		if mmi.is_visible_in_tree():
			visible_n += 1
		instances += mmi.multimesh.instance_count
		# Grupare pe stramosul de sub pista (DecorManual, PadureMasa, ...).
		var top: Node = mmi
		while top.get_parent() != null and top.get_parent() != track:
			top = top.get_parent()
		var key := String(top.name)
		by_parent[key] = int(by_parent.get(key, 0)) + 1
	print("=== MULTIMESH: %s ===" % GameState.track_label(idx))
	var keys := by_parent.keys()
	keys.sort_custom(func(a, b): return int(by_parent[a]) > int(by_parent[b]))
	for k in keys:
		print("  %-28s %5d" % [k, by_parent[k]])
	print("  MultiMesh in total: %d (vizibile %d), %d instante; buget telefon %d -> %s"
		% [total, visible_n, instances, BUDGET, "OK" if total <= BUDGET else "PESTE BUGET"])
	get_tree().quit(0)
