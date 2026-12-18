class_name GateRepeater
extends Node3D
## REPETITORUL DE LA FURCA (Piste vii, partea B, runda 2): un semnal MARE pe
## marginea soselei, inaintea furcii, care arata ce arata lampa barierei
## ([TimedGate]). Exista fiindca jucatorul nu avea ce citi: pe Kyoto bara sta
## in tunelul de torii (se vede ~1,3 s de pe sosea) si singurul semn era o lampa
## de 0,45 m pe catarg, cativa pixeli la distanta de decizie; pe Angkor lampa
## intra in piatra portii-copac. AI-ul afla din `shortcut_open()`; omul afla de
## aici, din acelasi `TimedGate.signal_state()`, deci cei doi nu pot diverge.
##
## [b]FARA coliziune[/b], dinadins: un stalp cu corp pus langa gura a dat 6
## ejectari la 28-35 m/s in 16 curse (Kyoto, prima runda). Aici totul e vizual
## (cutii pe atlasul de paleta, zero materiale noi); masinile care il taie trec
## prin el. Garda `ProbeTriggerGate` (contractul H) cere sa nu existe niciun
## `CollisionObject3D` sub nod.
##
## [b]Ancorat la RUNTIME[/b] pe bucla principala, la `fork_dist_m` fata de
## furca benzii barierei (negativ = inainte), ca [TriggerPlate].

## Bariera oglindita.
@export var gate: NodePath

## Unde sta, pe bucla, fata de furca benzii barierei (m, negativ = inainte).
@export_range(-300.0, 50.0, 0.5, "suffix:m") var fork_dist_m: float = -16.0

## Partea soselei: +1 = dreapta in sensul mersului, -1 = stanga.
@export var side: float = 1.0

## Cat de departe de MARGINEA soselei sta stalpul (m).
@export_range(0.0, 20.0, 0.1, "suffix:m") var edge_gap_m: float = 2.5

## Inaltimea centrului capului (m peste drum). Sus, ca sa treaca peste
## masinile din fata si peste decorul de pe margine.
@export_range(1.0, 12.0, 0.1, "suffix:m") var head_height_m: float = 5.2

## Latura unui bec (m). 1,1 m: la 60 m, din camera de urmarire, ~10 px.
@export_range(0.3, 2.0, 0.05, "suffix:m") var bulb_m: float = 1.1

## Cat se roteste capul spre sosea (grade): becurile privesc pilotul care vine,
## nu drept inainte in lungul marginii.
@export_range(-60.0, 60.0, 1.0, "suffix:deg") var toe_deg: float = 12.0

## SABOTAJ DE SONDA: „oglinda" nu mai urmareste bariera, „corp" adauga un
## corp de coliziune pe stalp. Gol = jocul.
@export var debug_sabotage: StringName = &""

var _lamp: HazardLamp = null
var _gate: TimedGate = null
var _placed: bool = false
var _pole_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	_place.call_deferred()


func _find_track() -> Track:
	var n: Node = get_parent()
	while n != null:
		if n is Track:
			return n as Track
		n = n.get_parent()
	return null


func _place() -> void:
	if not is_inside_tree():
		return
	_gate = get_node_or_null(gate) as TimedGate
	var track := _find_track()
	var bi := _gate.branch_index if _gate != null else 1
	if track == null or track.routes.size() <= bi or track.route_at(0).baked.is_empty() \
			or track.route_at(bi).baked.is_empty():
		get_tree().process_frame.connect(_place, CONNECT_ONE_SHOT)
		return
	var main := track.route_at(0)
	var n := main.baked.size()
	var fork := track.closest_index_global(track.route_at(bi).baked[0], 0)
	var idx := TimedGate.loop_index_from(main, fork, fork_dist_m)
	var a := main.baked[(idx - 1 + n) % n]
	var b := main.baked[(idx + 1) % n]
	var dir := b - a
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	var right := dir.cross(Vector3.UP).normalized()
	var off := track.width_at_index(idx) + edge_gap_m
	_pole_pos = main.baked[idx] + right * side * off
	var root := Node3D.new()
	root.name = "Repetitor"
	add_child(root)
	# Local -Z in sensul mersului (ca la TimedGate): carcasa sta in spatele
	# becurilor, deci becurile privesc spre cine vine. Capul se intoarce cu
	# `toe_deg` spre axa soselei.
	var basis := Basis.looking_at(dir, Vector3.UP).rotated(Vector3.UP, deg_to_rad(toe_deg) * side)
	root.global_transform = Transform3D(basis, _pole_pos)
	_build(root)
	_placed = true


func _build(root: Node3D) -> void:
	var span := bulb_m * 1.25
	var head_h := span + bulb_m * 1.6
	# Stalpul si un panou de contrast in spatele capului (dungi galben/negru,
	# ca un semnal de cale ferata): capul se citeste si pe frunzis inchis.
	root.add_child(PaletteBox.instance(Vector3(0.3, head_height_m, 0.3),
		Palette.ICE_CRACK, Vector3(0.0, head_height_m * 0.5, bulb_m * 0.2)))
	var board := Vector3(bulb_m * 2.2, head_h + bulb_m * 0.6, 0.12)
	var board_z := -bulb_m * 0.75
	root.add_child(PaletteBox.instance(board, Palette.CAR_YELLOW,
		Vector3(0.0, head_height_m, board_z)))
	# Fata panoului spre pilot, ca patrulater propriu: cutiile `PaletteBox` au
	# fetele infasurate invers fata de Godot, deci din fata se vede peretele lor
	# din SPATE, cu normala spre padure — galbenul iesea maslin-inchis in
	# capturile de pe Angkor (a60_*). Vezi `TriggerPlate._face_mesh`.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := board.x * 0.5
	var hy := board.y * 0.5
	var z := board_z + board.z * 0.5 + 0.004
	var c := Vector3(0.0, head_height_m, z)
	var p: Array[Vector3] = [c + Vector3(-hx, hy, 0.0), c + Vector3(hx, hy, 0.0),
		c + Vector3(hx, -hy, 0.0), c + Vector3(-hx, -hy, 0.0)]
	var uv := Palette.uv(Palette.CAR_YELLOW)
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.BACK)
		st.set_uv(uv)
		st.set_color(Color.WHITE)
		st.add_vertex(p[k])
	var face := PaletteBox.emit(st, "FataPanou")
	if face != null:
		root.add_child(face)
	_lamp = HazardLamp.new()
	_lamp.slots = TimedGate.SIGNAL_SLOTS
	_lamp.bulb_size = bulb_m
	_lamp.spacing = span
	_lamp.housing_slot = Palette.ICE_CRACK
	# Rosul SUS, ca la orice semafor (slotul 0, verdele, jos).
	_lamp.invert_stack = true
	_lamp.position = Vector3(0.0, head_height_m, 0.0)
	root.add_child(_lamp)
	for mi in root.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if debug_sabotage == &"corp":
		var body := StaticBody3D.new()
		body.name = "CorpDeSabotaj"
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.4, head_height_m, 0.4)
		shape.shape = box
		body.add_child(shape)
		root.add_child(body)


func _process(_delta: float) -> void:
	if _lamp == null or _gate == null or not is_instance_valid(_gate):
		return
	if debug_sabotage == &"oglinda":
		return
	TimedGate.apply_signal(_lamp, _gate.signal_state(), _gate.signal_blink_on())


func is_placed() -> bool:
	return _placed


## Unde e stalpul (sonde: trecerile prin el, care trebuie sa fie 0).
func pole_position() -> Vector3:
	return _pole_pos


## Ce bec arde acum (sonde): indicele din `TimedGate.SIGNAL_SLOTS`, -1 = niciunul.
func lit_index() -> int:
	if _lamp == null:
		return -1
	return _lamp.lit()
