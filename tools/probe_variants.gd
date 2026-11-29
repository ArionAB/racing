extends Node
## VARIANTELE NEFOLOSITE ALE GLB-URILOR SE STERG, NU DOAR SE ASCUND.
##
## Un GLB multi-varianta tine mai multe variante ca frati (zidul curb A/B,
## tetrapodul simplu/stiva, calul in doua poze, portalul cu/fara muschi). Pistele
## o aleg pe una si le sting pe celelalte cu suprascrierea `visible = false` pe
## copilul instantei. Pe telefon suprascrierea NU s-a aplicat (Android, 12 oct
## 2026): s-au randat toate variantele, zidurile castelului Okinawei dublate.
## Cauza de pe device n-a fost gasita, deci nu se poate verifica de aici; de aceea
## variantele se STERG la pornire (`WorldProp._prune_variants`, metadata
## `keep_variants` / `drop_variants` pe instanta). Un nod sters nu se poate vedea.
##
## Contractele, pe fiecare pista din `GameState.TRACK_SCENES`:
##   1. ce vede desktopul nu se schimba: curatarea n-a sters nicio varianta
##      VIZIBILA (`WorldProp.pruned_visible` gol). Pe desktop suprascrierile se
##      aplica, deci o varianta vizibila stearsa = o lista gresita;
##   2. nu ramane nicio varianta care sta stinsa DOAR prin suprascriere: niciun
##      copil direct ascuns al unei instante de scena sub DecorManual, afara de
##      cei ascunsi chiar in scena-sursa (acolo nu e o suprascriere). Asta e
##      cazul telefonului: un asemenea nod s-ar fi randat.
## Sabotaje (fiecare TREBUIE sa pice, altfel garda nu prinde ce zice ca prinde):
##   A. scot metadata de stergere de pe o instanta cu variante -> contractul 2;
##   B. aprind (visible = true) o varianta care urmeaza sa fie stearsa ->
##      contractul 1.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeVariants.tscn
##   ... -- --track=Track20    (o singura scena, dupa nume)

var _fails := 0
var _checks := 0


func _ready() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--track="):
			only = a.trim_prefix("--track=")
	var scenes: Array[String] = []
	for s in GameState.TRACK_SCENES:
		if only.is_empty() or s.get_file().get_basename() == only:
			scenes.append(s)
	if scenes.is_empty():
		print("PICA: nicio pista selectata (%s)" % only)
		print("VERDICT: PROBLEMA")
		get_tree().quit(1)
		return
	var sabotage_scene := ""
	for s in scenes:
		var r := await _check_track(s, "")
		if sabotage_scene.is_empty() and r > 0:
			sabotage_scene = s
	# Sabotajele, pe prima pista care are variante sterse.
	if sabotage_scene.is_empty():
		print("PICA: nicio pista nu sterge variante — sabotajele n-au pe ce rula")
		_fails += 1
	else:
		for mode in ["A", "B"]:
			var before := _fails
			await _check_track(sabotage_scene, mode)
			var caught := _fails > before
			_fails = before
			_checks += 1
			if caught:
				print("  sabotaj %s: prins" % mode)
			else:
				_fails += 1
				print("PICA: sabotajul %s NU a fost prins pe %s" % [mode, sabotage_scene.get_file()])
	print("%d verificari, %d esecuri" % [_checks, _fails])
	print("VERDICT: %s" % ("OK" if _fails == 0 else "PROBLEMA (%d esecuri)" % _fails))
	get_tree().quit(0 if _fails == 0 else 1)


## Incarca pista, verifica cele doua contracte, o elibereaza. Intoarce cate
## variante a sters curatarea.
func _check_track(path: String, sabotage: String) -> int:
	var track := (load(path) as PackedScene).instantiate()
	var dm := track.get_node_or_null("DecorManual")
	if not sabotage.is_empty() and dm != null:
		_sabotage(dm, sabotage)
	WorldProp.pruned_visible.clear()
	# Variantele stinse PRIN .tscn se citesc imediat dupa instantiere, inainte de
	# orice _ready: acum s-au aplicat doar suprascrierile scenei. Ce ascunde codul
	# mai tarziu (sursele coapte in loturi, rupturile de accente) e alt mecanism,
	# care ruleaza la fel si pe telefon.
	var hidden: Array[Node3D] = []
	if dm != null:
		_hidden_overrides(dm, hidden)
	var names: Array[String] = []
	for v in hidden:
		names.append(str(dm.get_path_to(v)))
	add_child(track)
	await get_tree().process_frame
	await get_tree().process_frame
	var tag := path.get_file().get_basename() + ("" if sabotage.is_empty() else " [sabotaj %s]" % sabotage)
	var pruned := 0
	if dm != null:
		# 1. Nicio varianta vizibila stearsa.
		_checks += 1
		if not WorldProp.pruned_visible.is_empty():
			_fails += 1
			print("PICA: %s: %d variante VIZIBILE sterse (lista gresita), ex. %s" % [
				tag, WorldProp.pruned_visible.size(), WorldProp.pruned_visible[0]])
		# 2. Fiecare varianta stinsa prin .tscn a fost si stearsa.
		var left: Array[String] = []
		for i in hidden.size():
			if is_instance_valid(hidden[i]) and hidden[i].is_inside_tree():
				left.append(names[i])
		pruned = hidden.size() - left.size()
		_checks += 1
		if not left.is_empty():
			_fails += 1
			print("PICA: %s: %d variante stinse doar prin `visible = false` (pe telefon s-ar randa), ex. %s" % [
				tag, left.size(), left[0]])
	if sabotage.is_empty():
		print("%-10s variante sterse la pornire: %d" % [tag, pruned])
	remove_child(track)
	track.free()
	await get_tree().process_frame
	return pruned


## Copiii Node3D directi ai instantelor de scena, stinsi de pista (nu in sursa).
func _hidden_overrides(n: Node, out: Array[Node3D]) -> void:
	for c in n.get_children():
		if c is Node3D and not c.scene_file_path.is_empty():
			for v in c.get_children():
				if v is Node3D and not (v as Node3D).visible \
						and not _hidden_in_source(c.scene_file_path, String(v.name)):
					out.append(v as Node3D)
		_hidden_overrides(c, out)


var _source_hidden := {}

## Copilul e ascuns chiar in scena-sursa (nu printr-o suprascriere a pistei)?
func _hidden_in_source(scene_path: String, child: String) -> bool:
	if not _source_hidden.has(scene_path):
		var names := {}
		var inst := (load(scene_path) as PackedScene).instantiate()
		for v in inst.get_children():
			if v is Node3D and not (v as Node3D).visible:
				names[String(v.name)] = true
		inst.free()
		_source_hidden[scene_path] = names
	return (_source_hidden[scene_path] as Dictionary).has(child)


## A: scoate metadata de stergere de pe prima instanta care o are si are o
##    varianta stinsa. B: aprinde o varianta care urmeaza sa fie stearsa.
func _sabotage(dm: Node, mode: String) -> void:
	var stack: Array[Node] = [dm]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is Node3D) or n.scene_file_path.is_empty():
			continue
		if not (n.has_meta(WorldProp.DROP_VARIANTS_META) or n.has_meta(WorldProp.KEEP_VARIANTS_META)):
			continue
		for v in n.get_children():
			if v is Node3D and not (v as Node3D).visible:
				if mode == "A":
					n.remove_meta(WorldProp.DROP_VARIANTS_META)
					n.remove_meta(WorldProp.KEEP_VARIANTS_META)
				else:
					(v as Node3D).visible = true
				return
