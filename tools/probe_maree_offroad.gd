extends Node
## Scurtatura de maree INUNDATA e tot banda, nu iarba (Ha Long, 11 dec 2026).
##
## Feedback de la volan: „pe scurtatura din turul 2 cand trec imi zice ca e
## offroad, de fapt eu vreau doar sa trec prin apa si sa ma incetineasca”.
## Cauza: cu apa sus, `TideHazard.shortcut_open()` e fals, iar
## `Track.resolve_route` nu comuta pe o banda inchisa — deci masina de pe
## terasa inundata ramanea pe ruta 0, departe de sosea: plafonul de iarba (45%),
## ceasul de offroad si repunerea dupa 3 s.
##
## Contractele, pe Track22 real, cu mareea la mijlocul fazei SUS:
##   1. o masina pe axa benzii de jos e comutata pe banda (`resolve_route`);
##   2. acolo e PE SOSEA (`is_on_road` pe ruta benzii) — ceasul de offroad
##      din Race citeste exact asta;
##   3. AI-ul vede in continuare banda INCHISA (`branch_is_open` fals): cu apa
##      sus nu alege scurtatura — decizia lui ramane cea de dinainte.
## `--sabotaj` inlocuieste mareea cu o poarta FARA `lane_passable()` (starea
## veche): contractele 1-2 trebuie sa pice.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeMareeOffroad.tscn [-- --sabotaj]

var _failed := false


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _ready() -> void:
	call_deferred("_go")


func _go() -> void:
	var sabotage := "--sabotaj" in OS.get_cmdline_user_args()
	var t := (load("res://scenes/tracks/Track22.tscn") as PackedScene).instantiate() as Track
	get_tree().root.add_child(t)
	for i in 5:
		await get_tree().physics_frame
	var tide := t.get_node("Maree") as TideHazard
	# Mijlocul fazei SUS: dupa URCA, la jumatatea lui SUS.
	var sum := tide.low_frac + tide.rise_frac + tide.high_frac + tide.fall_frac
	var t_mid := (tide.rise_frac + tide.high_frac * 0.5) / sum * tide.period
	tide.set_clock(t_mid - tide.phase * tide.period)
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("=== ProbeMareeOffroad%s === faza %d (SUS = %d), nivel %.2f" % [
		" (SABOTAJ: poarta fara lane_passable)" if sabotage else "",
		tide.tide_phase(), TideHazard.Phase.SUS, tide.tide_level()])
	if sabotage:
		tide.remove_from_group(Track.BRANCH_GATE_GROUP)
		var gs := GDScript.new()
		gs.source_code = "extends Node3D\nvar branch_index := 1\nfunc shortcut_open() -> bool:\n\treturn false\n"
		gs.reload()
		var gate := Node3D.new()
		gate.set_script(gs)
		t.add_child(gate)
		gate.add_to_group(Track.BRANCH_GATE_GROUP)
	var br := t.route_at(1)
	_check(br != null and br.count() > 10, "banda de jos exista (ruta 1)")
	if br == null:
		get_tree().quit(1)
		return
	var bad_route := 0
	var bad_road := 0
	var samples := 0
	# Masina „merge" pe axa benzii, punct cu punct, purtand ruta ca `Car`: o
	# banda se ia doar la INTRARE (`resolve_route` comuta in raza furcii), apoi
	# ruta se pastreaza. Se noteaza doar mijlocul (20-80%), departe de racorduri.
	var route := 0
	var idx := t.closest_index_global(t.to_global(br.baked[0]), 0)
	for bi in br.count():
		var pos := t.to_global(br.baked[bi]) + Vector3.UP * 0.5
		if route == 0:
			idx = t.closest_index_global(pos, 0)
		else:
			idx = br.closest_index_global(pos)
		var rr := t.resolve_route(route, idx, pos)
		route = rr.x
		idx = rr.y
		var u := float(bi) / float(br.count() - 1)
		if u < 0.2 or u > 0.8:
			continue
		samples += 1
		if route != 1:
			bad_route += 1
		elif not t.is_on_road(idx, pos, 1):
			bad_road += 1
	print("  %d puncte pe banda: %d ramase pe bucla, %d pe banda dar 'offroad'" % [
		samples, bad_route, bad_road])
	_check(tide.tide_phase() == TideHazard.Phase.SUS, "mareea e sus (apa peste terasa)")
	_check(bad_route == 0, "1. masina de pe terasa inundata e comutata pe banda")
	_check(bad_route == 0 and bad_road == 0, "2. pe banda inundata e PE SOSEA (fara ceas de offroad)")
	_check(not t.branch_is_open(1), "3. AI-ul vede banda inchisa cu apa sus (nu o alege)")
	print("REZULTAT: ", "PICAT" if _failed else "TRECUT")
	get_tree().quit(1 if _failed else 0)
