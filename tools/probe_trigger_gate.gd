extends Node
## ProbeTriggerGate — garda declansatoarelor calcate de masini (Piste vii,
## partea B): `TriggerPlate` pe asfalt + `TimedGate` la gura scurtaturii.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeTriggerGate.tscn
##
## Sonda isi dovedeste SINGURA ca prinde defectele: dupa rularea curata, reia
## fiecare contract cu sabotajul lui (memoria `garda-circulara-propria-functie`)
## si cere ca acel contract sa PICE. Un sabotaj care trece = garda oarba =
## VERDICT: PROBLEMA. Un singur sabotaj, pentru iterare:
##   ... -- --sabotaj=NUME   (VERDICT OK si codul 0 daca sabotajul e PRINS, 1 daca nu)
##
## Mecanismul se verifica pe Kyoto (scena reala, rutele coapte), cu bariere si
## placi create de sonda (cele din scena sunt scoase, ca sa nu se amestece) si
## o masina reala inghetata, mutata de mana. Comportamentul de flota (AI-ul
## care nu intra in bara inchisa) NU se masoara aici: se masoara pe pista
## reala cu ProbeRace (`--no-trigger-gate` = bratul fara), memoria
## `harnas-sintetic-comportament-emergent`.
##
## CONTRACTE si sabotajele lor:
##   A. PLACA APASATA SCHIMBA `shortcut_open()`: pe „usa trantita" o roata pe
##      placa o face falsa, bara coboara, apoi se redeschide singura; pe
##      „podul coborat" o face adevarata dupa avertisment + urcare, apoi
##      podul se inchide la loc.            sabotaj `surd`: placa nu cheama tinta
##   B. NU SE INCHIDE PESTE O MASINA: cu o masina in gura (pe banda, sub bara),
##      sau pe bucla in fereastra de apropiere, coliziunea nu se aprinde; dupa
##      ce pleaca, se inchide; o inchidere temporara fara gura libera renunta
##      dupa `close_patience_s`.            sabotaj `orb`: bara ignora gura
##   C. `shortcut_open()` E FALS INAINTE DE ZID: de la primul cadru fals pana la
##      coliziune trec cel putin warn_s + move_s; in niciun cadru zidul si
##      „deschis" nu stau impreuna; la deschidere, „deschis" vine abia cu bara
##      sus de tot.                         sabotaj `tarziu`: fals abia la zid
##   D. INERTA in contratimpul de cariera si in turul ghidat: ambele sensuri
##      deschise, fara coliziune, placa moarta, comenzile ignorate.
##                                          sabotaj `inert`: ignora ambele stari
##   E. COOLDOWN-UL PLACII: a doua roata in fereastra nu apasa; dupa ea, da.
##                                          sabotaj `fara_cooldown`
##   F. FIRUL IN SCENE: Kyoto are „usa trantita" (placa pe banda, dupa bara,
##      `close_for`), Angkor „podul coborat" (placa pe bucla inainte de furca,
##      `open_for`); amandoua pe banda 1, singura citita de AI.
##                                          sabotaj `fir`: metoda placii gresita
##   G. DECIZIA NU SE RASUCESTE LANGA FURCA: cu o masina pe bucla in zona de
##      decizie (inainte de furca, sau abia trecuta de ea), `shortcut_open()`
##      nu-si schimba valoarea nici la inchidere, nici la deschidere, nici la
##      capatul ferestrei podului; zona goala = schimbarea vine pe loc. Masurat
##      pe pista reala inainte de regula: 6 ejectari la gura pe Kyoto si 17
##      blocaje langa furca pe Angkor, 0 si 2 fara bariera.
##                                          sabotaj `zona`: ignora zona
##   H. REPETITORUL DE LA FURCA OGLINDESTE BARIERA si n-are corp: in fiecare
##      cadru al unui ciclu intreg (verde, rosu clipind, rosu, inapoi) becul
##      aprins e cel cerut de `signal_state()` al barierei; sub el nu exista
##      niciun `CollisionObject3D`; stalpul sta in afara soselei; fiecare pista
##      pilot are un repetitor legat de bariera ei. (Runda 2: jucatorul nu avea
##      ce citi — bara din tunelul din Kyoto se vede ~1,3 s.)
##                                          sabotaj `oglinda`: nu mai urmareste
##                                          sabotaj `corp`: stalp cu coliziune

const KYOTO := "res://scenes/tracks/Track18.tscn"
const ANGKOR := "res://scenes/tracks/Track24.tscn"
const CAR_SCENE := "res://scenes/cars/Car.tscn"
const DT: float = 1.0 / 60.0
## Durate scurte in sonda: contractele nu depind de valorile de joc.
const WARN: float = 1.0
const OPEN_WARN: float = 0.6
const MOVE: float = 0.5
const HOLD: float = 2.0
const PATIENCE: float = 3.0
const MOUTH_M: float = 19.5
const SABOTAGES: Dictionary = {
	"surd": "A", "orb": "B", "tarziu": "C", "inert": "D",
	"fara_cooldown": "E", "fir": "F", "zona": "G",
	"oglinda": "H", "corp": "H",
}

var _sabotage: String = ""
var _only: String = ""
var _fails: Dictionary = {}   # contract -> numar de verificari picate in rularea curenta
var _checks: int = 0
var _track: Track = null
var _car: Car = null
var _made: Array[Node] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_only = arg.trim_prefix("--sabotaj=")
	if _only != "" and not SABOTAGES.has(_only):
		printerr("probe_trigger_gate: sabotaj necunoscut '%s' (stiu: %s)" % [
			_only, ", ".join(PackedStringArray(SABOTAGES.keys()))])
		get_tree().quit(2)
		return
	await get_tree().process_frame
	_track = (load(KYOTO) as PackedScene).instantiate() as Track
	add_child(_track)
	for _k in 4:
		await get_tree().process_frame
	# Barierele si placile din scena ies: sonda le face pe ale ei.
	# Intai lista, apoi eliberarea: copiii unui nod eliberat sunt si ei in
	# lista lui find_children, deja morti.
	var scene_nodes: Array[Node] = []
	for n in _track.find_children("*", "", true, false):
		if n is TimedGate or n is TriggerPlate or n is GateRepeater:
			scene_nodes.append(n)
	for n in scene_nodes:
		n.remove_from_group(Track.BRANCH_GATE_GROUP)
		n.get_parent().remove_child(n)
		n.free()
	_car = (load(CAR_SCENE) as PackedScene).instantiate() as Car
	add_child(_car)
	_car.apply_data(GameState.CAR_DATA[0])
	_car.freeze = true
	await get_tree().physics_frame
	_park()
	print("pista: %s, banda 1 de %.1f m, masina %s" % [_track.track_name,
		_track.route_at(1).length(), _car.data.display_name])

	var problems: Array[String] = []
	if _only != "":
		await _run(_only)
		var letter: String = SABOTAGES[_only]
		var caught := int(_fails.get(letter, 0)) > 0
		print("")
		print("SABOTAJ %s -> contractul %s %s" % [_only, letter,
			"PICA (prins)" if caught else "TRECE (garda oarba!)"])
		print("VERDICT: %s" % ("OK — sabotajul e prins" if caught
			else "PROBLEMA — sabotajul %s nu e prins" % _only))
		get_tree().quit(0 if caught else 1)
		return
	await _run("")
	for c: String in ["A", "B", "C", "D", "E", "F", "G", "H"]:
		if int(_fails.get(c, 0)) > 0:
			problems.append("contractul %s pica pe rularea curata" % c)
	print("")
	print("=== sabotaje: fiecare trebuie sa-si pice contractul ===")
	for sab: String in SABOTAGES.keys():
		await _run(sab)
		var letter: String = SABOTAGES[sab]
		var caught := int(_fails.get(letter, 0)) > 0
		print("SABOTAJ %-14s -> contractul %s %s" % [sab, letter,
			"PICA (prins)" if caught else "TRECE (garda oarba!)"])
		if not caught:
			problems.append("sabotajul %s nu e prins de contractul %s" % [sab, letter])
	print("")
	print("%d verificari pe rularea curata" % _checks)
	if problems.is_empty() and _checks >= 30:
		print("VERDICT: OK — placa, bariera, gura libera, ordinea, inert, cooldown, fir, zona de decizie, repetitor; %d/%d sabotaje prinse" % [SABOTAGES.size(), SABOTAGES.size()])
		get_tree().quit(0)
	else:
		if _checks < 30:
			problems.append("prea putine verificari (%d < 30): o sectiune sarita" % _checks)
		print("VERDICT: PROBLEMA — %s" % "; ".join(PackedStringArray(problems)))
		get_tree().quit(1)


func _run(sab: String) -> void:
	_sabotage = sab
	_fails.clear()
	var clean := sab == ""
	if clean:
		print("=== rularea curata ===")
	if clean or SABOTAGES[sab] == "F":
		_check_wiring()
	if clean or SABOTAGES[sab] == "A":
		await _check_plate()
	if clean or SABOTAGES[sab] == "B":
		await _check_mouth()
	if clean or SABOTAGES[sab] == "C":
		await _check_order()
	if clean or SABOTAGES[sab] == "D":
		await _check_inert()
	if clean or SABOTAGES[sab] == "E":
		await _check_cooldown()
	if clean or SABOTAGES[sab] == "G":
		await _check_zone()
	if clean or SABOTAGES[sab] == "H":
		await _check_repeater()
	for n in _made:
		if is_instance_valid(n):
			n.remove_from_group(Track.BRANCH_GATE_GROUP)
			n.queue_free()
	_made.clear()
	_park()
	await _frames(2)


func _ok(contract: String, cond: bool, what: String) -> void:
	if _sabotage == "":
		_checks += 1
		print("  %s %s. %s" % ["ok  " if cond else "PICA", contract, what])
	if not cond:
		_fails[contract] = int(_fails.get(contract, 0)) + 1


# ------------------------------------------------------------- unelte

func _gate(default_open: bool) -> TimedGate:
	var g := TimedGate.new()
	g.branch_index = 1
	g.mouth_dist_m = MOUTH_M
	g.default_open = default_open
	g.warn_s = WARN
	g.open_warn_s = OPEN_WARN
	g.move_s = MOVE
	g.close_patience_s = PATIENCE
	if _sabotage in ["orb", "tarziu", "inert", "zona"]:
		g.debug_sabotage = StringName(_sabotage)
	_track.add_child(g)
	_made.append(g)
	return g


func _plate(target: TimedGate, route: int, dist: float, method: StringName,
		seconds: float, cooldown: float = 4.0) -> TriggerPlate:
	var p := TriggerPlate.new()
	p.route_index = route
	p.dist_m = dist
	p.fork_of_branch = 1 if route == 0 else -1
	p.method = method
	p.args = [seconds]
	p.cooldown_s = cooldown
	if _sabotage in ["surd", "fara_cooldown", "inert"]:
		p.debug_sabotage = StringName(_sabotage)
	_track.add_child(p)
	p.target = p.get_path_to(target)
	_made.append(p)
	return p


func _frames(n: int) -> void:
	for _k in n:
		await get_tree().physics_frame


func _sim(seconds: float) -> void:
	await _frames(int(ceil(seconds / DT)))


func _placed(nodes: Array) -> void:
	for _k in 30:
		var all := true
		for n in nodes:
			all = all and n.is_placed()
		if all:
			return
		await get_tree().process_frame


## Masina departe de orice: pe bucla, la jumatate de tur de furca, sub harta.
func _park() -> void:
	var main := _track.route_at(0)
	var fork := _track.closest_index_global(_track.route_at(1).baked[0], 0)
	_car.route = 0
	_car.road_index = (fork + main.baked.size() / 2) % main.baked.size()
	_car.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -400.0, 0.0))


## Masina pusa pe un punct, cu ruta si indexul pe care le-ar avea Car.
func _put(xf: Transform3D, route: int, index: int) -> void:
	_car.route = route
	_car.road_index = index
	_car.global_transform = Transform3D(xf.basis, xf.origin + xf.basis.y * 0.6)


func _branch_index_at(dist: float) -> int:
	return TimedGate._index_at(_track.route_at(1), dist)


# ------------------------------------------------------------- F. firul

func _check_wiring() -> void:
	print("F. firul in scenele pilot")
	for spec: Array in [[KYOTO, true, &"close_for", "Kyoto"], [ANGKOR, false, &"open_for", "Angkor"]]:
		var root := (load(String(spec[0])) as PackedScene).instantiate()
		var gate: TimedGate = null
		var plate: TriggerPlate = null
		for n in root.find_children("*", "", true, false):
			if n is TimedGate:
				gate = n as TimedGate
			elif n is TriggerPlate:
				plate = n as TriggerPlate
		var label: String = spec[3]
		_ok("F", gate != null and plate != null, "%s: o bariera si o placa in scena" % label)
		if gate != null and plate != null:
			var tgt := plate.get_node_or_null(plate.target)
			var method: StringName = plate.method
			if _sabotage == "fir":
				method = StringName(String(method) + "_x")
			_ok("F", tgt == gate and gate.has_method(method) and method == spec[2],
				"%s: placa tinteste bariera cu %s(%s)" % [label, method, str(plate.args)])
			_ok("F", gate.branch_index == 1, "%s: bariera pe banda 1 (singura citita de AI)" % label)
			_ok("F", gate.default_open == bool(spec[1]), "%s: %s implicit" % [label,
				"deschisa" if spec[1] else "inchisa"])
			if bool(spec[1]):
				_ok("F", plate.route_index == 1 and plate.dist_m > gate.mouth_dist_m,
					"%s: placa pe banda, DUPA bara (%.1f m > %.1f m)" % [label, plate.dist_m, gate.mouth_dist_m])
			else:
				_ok("F", plate.route_index == 0 and plate.fork_of_branch == 1 and plate.dist_m < 0.0,
					"%s: placa pe bucla, INAINTE de furca (%.1f m)" % [label, plate.dist_m])
		root.free()


# ------------------------------------------------------------- A. placa

func _check_plate() -> void:
	print("A. placa apasata schimba shortcut_open()")
	var usa := _gate(true)
	var p := _plate(usa, 1, MOUTH_M + 6.5, &"close_for", HOLD)
	await _placed([usa, p])
	await _frames(2)
	_ok("A", usa.shortcut_open(), "usa trantita: deschisa inainte de placa")
	_put(p.plate_transform(), 1, _branch_index_at(MOUTH_M + 6.5))
	await _frames(3)
	_ok("A", p.presses == 1, "o roata pe placa = o apasare (%d)" % p.presses)
	_ok("A", not usa.shortcut_open(), "usa trantita: scurtatura inchisa pentru decizie imediat dupa apasare")
	_park()
	var saw_wall := false
	for _k in int((WARN + MOVE + 0.5) / DT):
		await get_tree().physics_frame
		saw_wall = saw_wall or usa.wall_on()
	_ok("A", saw_wall, "usa trantita: bara a coborat (coliziune)")
	await _sim(HOLD + MOVE + 0.3)
	_ok("A", usa.shortcut_open() and not usa.wall_on(), "usa trantita: redeschisa singura dupa %.1f s" % HOLD)

	var pod := _gate(false)
	var q := _plate(pod, 0, -40.0, &"open_for", HOLD)
	await _placed([pod, q])
	await _frames(2)
	_ok("A", not pod.shortcut_open() and pod.wall_on(), "podul coborat: inchis (si zid) inainte de placa")
	var main := _track.route_at(0)
	var fork := _track.closest_index_global(_track.route_at(1).baked[0], 0)
	var pi := TimedGate.loop_index_from(main, fork, -40.0)
	_put(q.plate_transform(), 0, pi)
	await _frames(3)
	_park()
	_ok("A", q.presses == 1, "o roata pe placa de pe bucla = o apasare (%d)" % q.presses)
	_ok("A", not pod.shortcut_open(), "podul coborat: inca inchis cat clipeste lampa (liderul nu-l prinde)")
	await _sim(OPEN_WARN + MOVE + 0.2)
	_ok("A", pod.shortcut_open() and not pod.wall_on(), "podul coborat: deschis dupa avertisment + urcare")
	await _sim(HOLD + WARN + MOVE + 0.4)
	_ok("A", not pod.shortcut_open() and pod.wall_on(), "podul coborat: inchis la loc dupa %.1f s" % HOLD)


# ------------------------------------------------------------- B. gura libera

func _check_mouth() -> void:
	print("B. nu se inchide peste o masina")
	var g := _gate(true)
	await _placed([g])
	await _frames(2)
	# 1. Masina chiar sub bara, pe banda.
	_put(g.bar_transform(), 1, _branch_index_at(MOUTH_M))
	g.close_for(HOLD)
	var wall := false
	for _k in int((PATIENCE - 0.3) / DT):
		await get_tree().physics_frame
		wall = wall or g.wall_on()
	_ok("B", not wall and g.state() != TimedGate.State.CLOSED,
		"masina sub bara: %.1f s de asteptare, coliziunea nu s-a aprins" % (PATIENCE - 0.3))
	_ok("B", not g.shortcut_open(), "cat asteapta, scurtatura ramane inchisa pentru decizie")
	await _sim(0.6)
	_ok("B", g.shortcut_open() and not g.wall_on(),
		"inchiderea temporara renunta dupa %.1f s fara gura libera (deschisa la loc)" % PATIENCE)
	# 2. Masina pe banda, intre furca si bara. Bariera noua, cu rabdare
	# lunga: pasii 2-4 sunt o singura cerere de inchidere.
	g = _gate(true)
	g.close_patience_s = 10.0
	await _placed([g])
	await _frames(2)
	_put(Transform3D(Basis.IDENTITY, _track.route_at(1).baked[_branch_index_at(6.0)]), 1, _branch_index_at(6.0))
	g.close_for(HOLD)
	wall = false
	for _k in int((WARN + MOVE + 0.6) / DT):
		await get_tree().physics_frame
		wall = wall or g.wall_on()
	_ok("B", not wall, "masina pe banda intre furca si bara: nu se inchide (%.1f s)" % (WARN + MOVE + 0.6))
	# 3. Masina pe bucla, in fereastra de apropiere dinaintea furcii.
	var main := _track.route_at(0)
	var fork := _track.closest_index_global(_track.route_at(1).baked[0], 0)
	var ai := TimedGate.loop_index_from(main, fork, -12.0)
	_put(Transform3D(Basis.IDENTITY, main.baked[ai]), 0, ai)
	wall = false
	for _k in int(1.0 / DT):
		await get_tree().physics_frame
		wall = wall or g.wall_on()
	_ok("B", not wall, "masina pe bucla la 12 m de furca: nu se inchide")
	# 4. Pleaca: se inchide.
	_park()
	var closed := false
	for _k in int((MOVE + 0.4) / DT):
		await get_tree().physics_frame
		closed = closed or g.wall_on()
	_ok("B", closed, "gura libera: bara coboara in %.1f s" % (MOVE + 0.4))


# ------------------------------------------------------------- C. ordinea

func _check_order() -> void:
	print("C. shortcut_open() fals inainte de zid")
	var g := _gate(true)
	await _placed([g])
	await _frames(2)
	g.close_for(HOLD)
	var t := 0.0
	var t_false := -1.0
	var t_wall := -1.0
	var both := 0
	var early_open := 0
	var reopened := false
	while t < WARN + MOVE + HOLD + MOVE + 0.6:
		if t_false < 0.0 and not g.shortcut_open():
			t_false = t
		if t_wall < 0.0 and g.wall_on():
			t_wall = t
		if g.wall_on() and g.shortcut_open():
			both += 1
		if t_wall >= 0.0 and g.shortcut_open() and g.state() != TimedGate.State.OPEN:
			early_open += 1
		reopened = reopened or (t_wall >= 0.0 and g.shortcut_open())
		await get_tree().physics_frame
		t += DT
	var margin := t_wall - t_false
	_ok("C", t_false == 0.0, "fals din primul cadru al avertismentului")
	_ok("C", t_wall > 0.0 and margin >= WARN + MOVE - DT * 1.5,
		"de la „inchis pentru decizie” la zid: %.2f s (cere >= warn %.1f + coborare %.1f)" % [margin, WARN, MOVE])
	_ok("C", both == 0, "niciun cadru cu zid SI deschis (%d)" % both)
	_ok("C", reopened and early_open == 0, "la redeschidere, „deschis” vine abia cu bara sus de tot")
	# Podul: invers.
	var pod := _gate(false)
	await _placed([pod])
	await _frames(2)
	pod.open_for(HOLD)
	var both2 := 0
	var t2 := 0.0
	while t2 < OPEN_WARN + MOVE + HOLD + WARN + MOVE + 0.5:
		if pod.wall_on() and pod.shortcut_open():
			both2 += 1
		await get_tree().physics_frame
		t2 += DT
	_ok("C", both2 == 0 and pod.wall_on(), "podul: niciun cadru cu zid si deschis pe un ciclu intreg (%d)" % both2)


# ------------------------------------------------------------- D. inert

func _check_inert() -> void:
	print("D. inerta in contratimp si in turul ghidat")
	var was_active := Career.active
	var was_mode := Career.active_mode
	var was_tut := GameState.tutorial_run
	for mode: String in ["contratimp", "tur ghidat"]:
		if mode == "contratimp":
			Career.active = true
			Career.active_mode = Career.Mode.TIME_TRIAL
		else:
			Career.active = was_active
			Career.active_mode = was_mode
			GameState.tutorial_run = true
		var usa := _gate(true)
		var pod := _gate(false)
		var pu := _plate(usa, 1, MOUTH_M + 6.5, &"close_for", HOLD)
		var pp := _plate(pod, 0, -40.0, &"open_for", HOLD)
		await _placed([usa, pod, pu, pp])
		await _frames(3)
		_put(pu.plate_transform(), 1, _branch_index_at(MOUTH_M + 6.5))
		await _frames(3)
		_put(pp.plate_transform(), 0, 0)
		await _frames(3)
		_park()
		usa.close_for(HOLD)
		pod.close_for(HOLD)
		var wall := false
		var shut := false
		for _k in int((WARN + MOVE + 0.5) / DT):
			await get_tree().physics_frame
			wall = wall or usa.wall_on() or pod.wall_on()
			shut = shut or not usa.shortcut_open() or not pod.shortcut_open()
		_ok("D", pu.presses == 0 and pp.presses == 0, "%s: placile moarte (%d/%d apasari)" % [mode, pu.presses, pp.presses])
		_ok("D", not wall, "%s: nicio coliziune, nici pe podul inchis implicit" % mode)
		_ok("D", not shut, "%s: ambele deschise tot timpul, comenzile ignorate" % mode)
		for n: Node in [usa, pod, pu, pp]:
			n.remove_from_group(Track.BRANCH_GATE_GROUP)
			n.queue_free()
			_made.erase(n)
	Career.active = was_active
	Career.active_mode = was_mode
	GameState.tutorial_run = was_tut


# ------------------------------------------------------------- E. cooldown

func _check_cooldown() -> void:
	print("E. cooldown-ul placii")
	var g := _gate(true)
	var p := _plate(g, 1, MOUTH_M + 6.5, &"close_for", HOLD, 2.0)
	await _placed([g, p])
	await _frames(2)
	var at := _branch_index_at(MOUTH_M + 6.5)
	_put(p.plate_transform(), 1, at)
	await _frames(3)
	_park()
	await _sim(0.5)
	_put(p.plate_transform(), 1, at)
	await _frames(3)
	_park()
	_ok("E", p.presses == 1, "a doua roata la 0,5 s: tot o apasare (%d)" % p.presses)
	await _sim(2.0)
	_put(p.plate_transform(), 1, at)
	await _frames(3)
	_park()
	_ok("E", p.presses == 2, "dupa cooldown (2 s): a doua apasare (%d)" % p.presses)


# ------------------------------------------------------------- G. zona de decizie

## Masina pe bucla la `m` metri de furca (negativ = inainte), cu ruta 0.
func _put_main(m: float) -> void:
	var main := _track.route_at(0)
	var fork := _track.closest_index_global(_track.route_at(1).baked[0], 0)
	var i := TimedGate.loop_index_from(main, fork, m)
	_put(Transform3D(Basis.IDENTITY, main.baked[i]), 0, i)


## Cate cadre din `seconds` a stat `shortcut_open()` diferit de `start`.
func _flips(g: TimedGate, start: bool, seconds: float) -> int:
	var n := 0
	for _k in int(seconds / DT):
		await get_tree().physics_frame
		if g.shortcut_open() != start:
			n += 1
	return n


func _check_zone() -> void:
	print("G. decizia nu se rasuceste langa furca")
	var zone := 60.0
	# 1. Usa trantita, masina la 30 m inainte de furca: inchiderea asteapta.
	var g := _gate(true)
	g.close_patience_s = 10.0
	await _placed([g])
	await _frames(2)
	_put_main(-30.0)
	g.close_for(HOLD)
	var flips := await _flips(g, true, 1.0)
	_ok("G", flips == 0 and not g.wall_on(),
		"usa: masina pe bucla la 30 m de furca, 1 s — deschisa pentru decizie, fara zid (%d cadre rasucite)" % flips)
	# 2. Masina abia trecuta de furca, pe bucla (bucla si banda inca lipite).
	_put_main(8.0)
	flips = await _flips(g, true, 0.5)
	_ok("G", flips == 0, "usa: masina pe bucla la 8 m dupa furca — tot deschisa (%d)" % flips)
	# 3. Zona goala: avertismentul porneste, apoi zidul.
	_park()
	await _frames(2)
	_ok("G", not g.shortcut_open(), "usa: zona goala — inchisa pentru decizie in 2 cadre")
	var wall := false
	for _k in int((WARN + MOVE + 0.4) / DT):
		await get_tree().physics_frame
		wall = wall or g.wall_on()
	_ok("G", wall, "usa: dupa avertisment + coborare, zid")
	# 4. Masina in afara zonei (la 100 m): inchiderea nu asteapta.
	var g2 := _gate(true)
	await _placed([g2])
	await _frames(2)
	_put_main(-(zone + 40.0))
	g2.close_for(HOLD)
	_ok("G", not g2.shortcut_open(), "usa: masina la %.0f m de furca, in afara zonei — inchisa pe loc" % (zone + 40.0))
	_park()
	# 5. Podul, masina in zona: bara urca (fara zid), dar decizia ramane „inchis".
	var pod := _gate(false)
	await _placed([pod])
	await _frames(2)
	_put_main(-30.0)
	pod.open_for(HOLD)
	await _sim(OPEN_WARN + MOVE + 0.3)
	_ok("G", not pod.shortcut_open() and not pod.wall_on(),
		"podul: bara sus, dar cu masina la 30 m de furca ramane inchis pentru decizie")
	_park()
	await _frames(2)
	_ok("G", pod.shortcut_open(), "podul: zona goala — deschis in 2 cadre")
	# 6. Capatul ferestrei podului cu masina in zona: ramane deschis.
	_put_main(-20.0)
	flips = await _flips(pod, true, HOLD + 0.8)
	_ok("G", flips == 0 and not pod.wall_on(),
		"podul: fereastra expirata cu masina la 20 m de furca — tot deschis, fara zid (%d)" % flips)
	_park()
	await _frames(2)
	_ok("G", not pod.shortcut_open(), "podul: zona goala — inchis pentru decizie in 2 cadre")


# ------------------------------------------------------------- H. repetitorul

## Becul pe care TREBUIE sa-l arate un semnal (indice in SIGNAL_SLOTS, -1 = stins).
static func _expected_lit(sig: int, blink_on: bool) -> int:
	match sig:
		TimedGate.SIG_GREEN:
			return 0
		TimedGate.SIG_RED:
			return 1
		TimedGate.SIG_RED_BLINK:
			return 1 if blink_on else -1
		TimedGate.SIG_GREEN_BLINK:
			return 0 if blink_on else -1
	return -1


func _check_repeater() -> void:
	print("H. repetitorul oglindeste bariera, fara corp")
	var g := _gate(true)
	var rep := GateRepeater.new()
	if _sabotage in ["oglinda", "corp"]:
		rep.debug_sabotage = StringName(_sabotage)
	_track.add_child(rep)
	rep.gate = rep.get_path_to(g)
	_made.append(rep)
	await _placed([g, rep])
	await _frames(2)
	# Un ciclu intreg de usa trantita: deschis -> avertisment -> jos -> sus.
	g.close_for(HOLD)
	var frames := 0
	var bad := 0
	var seen := {}
	for _k in int((WARN + MOVE + HOLD + MOVE + 0.8) / DT):
		await get_tree().physics_frame
		# Dupa `physics_frame` bariera n-a avansat inca in cadrul asta, iar
		# repetitorul a oglindit-o in `_process`-ul cadrului trecut: aceeasi stare.
		var want := _expected_lit(g.signal_state(), g.signal_blink_on())
		frames += 1
		seen[g.signal_state()] = true
		if rep.lit_index() != want:
			bad += 1
	_ok("H", seen.has(TimedGate.SIG_GREEN) and seen.has(TimedGate.SIG_RED_BLINK) \
			and seen.has(TimedGate.SIG_RED),
		"ciclul a trecut prin verde, rosu clipind si rosu (%d stari)" % seen.size())
	_ok("H", bad == 0, "becul repetitorului = becul cerut de bariera in %d/%d cadre" % [frames - bad, frames])
	# Podul coborat: rosu fix cat e inchis.
	var pod := _gate(false)
	var rep2 := GateRepeater.new()
	if _sabotage in ["oglinda", "corp"]:
		rep2.debug_sabotage = StringName(_sabotage)
	_track.add_child(rep2)
	rep2.gate = rep2.get_path_to(pod)
	_made.append(rep2)
	await _placed([pod, rep2])
	await _frames(3)
	_ok("H", rep2.lit_index() == 1, "podul inchis: repetitorul arata rosu (bec %d)" % rep2.lit_index())
	var bodies := rep.find_children("*", "CollisionObject3D", true, false).size()
	var shapes := rep.find_children("*", "CollisionShape3D", true, false).size()
	_ok("H", bodies == 0 and shapes == 0,
		"fara coliziune: %d corpuri, %d forme sub repetitor" % [bodies, shapes])
	# Stalpul in afara soselei: distanta orizontala la axul buclei > latime + 1 m.
	var main := _track.route_at(0)
	var pole := rep.pole_position()
	var ci := _track.closest_index_global(pole, 0)
	var flat := Vector2(pole.x - main.baked[ci].x, pole.z - main.baked[ci].z).length()
	_ok("H", flat > _track.width_at_index(ci) + 1.0,
		"stalpul la %.1f m de ax, soseaua are %.1f m pe jumatate" % [flat, _track.width_at_index(ci)])
	# Firul in scenele pilot.
	for spec: Array in [[KYOTO, "Kyoto"], [ANGKOR, "Angkor"]]:
		var root := (load(String(spec[0])) as PackedScene).instantiate()
		var found := false
		for n in root.find_children("*", "", true, false):
			if n is GateRepeater:
				var r := n as GateRepeater
				found = found or r.get_node_or_null(r.gate) is TimedGate
		_ok("H", found, "%s: un repetitor legat de bariera din scena" % spec[1])
		root.free()
