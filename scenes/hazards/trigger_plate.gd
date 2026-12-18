class_name TriggerPlate
extends Node3D
## PLACA PE ASFALT, calcata de masini (Piste vii, partea B): cine trece peste
## ea schimba pista pentru cei din spate. Perechea obisnuita e [TimedGate]
## (placa cheama `close_for` / `open_for`), dar tinta e generica: orice nod,
## orice metoda, orice argumente — un declansator nou nu cere cod nou.
##
## Aceeasi pentru jucator si AI: `Area3D` pe stratul masinilor, fara
## exceptii. Moarta in contratimp si in turul ghidat (`TimedGate.inert_now`).
##
## [b]Ancorata la RUNTIME[/b] pe `Track.routes[route_index]`, ca [AlleyGate]:
## coordonatele scrise de mana in .tscn nu tin la rebake-ul traseului. Pe
## bucla principala distanta se poate da fata de FURCA unei benzi
## (`fork_of_branch`), nu fata de linia de start — asa placa „cu 40 m inainte
## de furca" ramane cu 40 m inainte de furca si dupa ce traseul se muta.
##
## Vizual: o placa joasa pe atlasul de paleta (zero materiale noi) care se
## lasa 6 cm cand e calcata si revine in `SINK_BACK_S`; sunet de clic metalic
## din evenimentele existente.

signal pressed(car: Car)

## Ruta pe care sta (0 = bucla principala, 1.. = benzile).
@export var route_index: int = 0

## Distanta (m) de la inceputul rutei. Cu `fork_of_branch` >= 1 si
## `route_index` 0: fata de furca acelei benzi, negativ = inainte de ea.
@export_range(-500.0, 2000.0, 0.5, "suffix:m") var dist_m: float = 0.0

## Vezi `dist_m`. -1 = fata de inceputul rutei.
@export var fork_of_branch: int = -1

## Nodul pe care se cheama `method` (de obicei o [TimedGate]).
@export var target: NodePath

## Metoda chemata la apasare, cu `args`.
@export var method: StringName = &"close_for"

## Argumentele metodei (ex. [8.0] = inchide 8 s).
@export var args: Array = []

## Cat sta moarta dupa o apasare (s). Fara el, un pluton peste placa ar
## prelungi la nesfarsit starea tintei.
@export_range(0.0, 60.0, 0.5, "suffix:s") var cooldown_s: float = 4.0

## Lungimea placii in lungul drumului (m). La 36 m/s o masina face 0,6 m pe
## cadru; cu cutia de 2,5 m inalta si masina de ~4 m, nimeni nu sare peste.
@export_range(0.5, 6.0, 0.1, "suffix:m") var length_m: float = 2.4

## SABOTAJ DE SONDA, nu de joc: „surd" nu mai cheama tinta, „fara_cooldown"
## ignora `cooldown_s`, „inert" ignora contratimpul si turul ghidat.
@export var debug_sabotage: StringName = &""

const SINK_M: float = 0.06
const SINK_BACK_S: float = 0.5
const SLAB_H: float = 0.08

var presses: int = 0

var _cool: float = 0.0
var _sink: float = 0.0
var _placed: bool = false
var _track: Track = null
var _slab: Node3D = null
var _area: Area3D = null


func _ready() -> void:
	_place.call_deferred()


func _find_track() -> Track:
	if _track != null:
		return _track
	var n: Node = get_parent()
	while n != null:
		if n is Track:
			_track = n as Track
			break
		n = n.get_parent()
	return _track


func _place() -> void:
	if not is_inside_tree():
		return
	var track := _find_track()
	if track == null or track.routes.size() <= maxi(route_index, fork_of_branch) \
			or track.route_at(route_index).baked.is_empty():
		get_tree().process_frame.connect(_place, CONNECT_ONE_SHOT)
		return
	var route := track.route_at(route_index)
	var n := route.baked.size()
	var idx := 0
	var half := route.half_width
	if route_index == 0 and fork_of_branch >= 1:
		var fork := track.closest_index_global(track.route_at(fork_of_branch).baked[0], 0)
		idx = ((fork + int(round(dist_m / track.curve.bake_interval))) % n + n) % n
		half = track.width_at_index(idx)
	elif route_index == 0:
		idx = (int(round(dist_m / track.curve.bake_interval)) % n + n) % n
		half = track.width_at_index(idx)
	else:
		idx = TimedGate._index_at(route, dist_m)
	var a := route.baked[(idx - 1 + n) % n if route_index == 0 else maxi(idx - 1, 0)]
	var b := route.baked[(idx + 1) % n if route_index == 0 else mini(idx + 1, n - 1)]
	var dir := (b - a)
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var root := Node3D.new()
	root.name = "Placa"
	add_child(root)
	# Cu panta drumului (dir 3D), ca placa sa stea pe asfalt, nu in aer.
	root.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), route.baked[idx])
	_build(root, half)
	_placed = true


func _build(root: Node3D, half: float) -> void:
	var w := maxf(half * 2.0 - 0.6, 1.0)
	_slab = Node3D.new()
	_slab.name = "Lespede"
	root.add_child(_slab)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rama inchisa si trei sageti-dunga rosii: se citeste „buton", nu petic.
	PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)),
		Vector3(w, SLAB_H, length_m), Palette.PAINTED_METAL)
	for k in 3:
		var z := (float(k) - 1.0) * length_m * 0.3
		PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3(0.0, SLAB_H * 0.5 + 0.005, z)),
			Vector3(w * 0.8, 0.01, length_m * 0.12), Palette.KERB_RED)
	var mi := PaletteBox.emit(st, "PlacaDeclansator")
	if mi != null:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_slab.add_child(mi)
	_slab.position.y = SLAB_H * 0.5 - 0.03

	_area = Area3D.new()
	_area.name = "ZonaPlaca"
	_area.monitoring = true
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half * 2.0, 2.5, length_m)
	shape.shape = box
	shape.position = Vector3(0.0, 1.0, 0.0)
	_area.add_child(shape)
	root.add_child(_area)
	_area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	var car := body as Car
	if car == null:
		return
	press(car)


## Apasarea: publica pentru sonde (aceeasi cale ca roata pe placa).
func press(car: Car) -> bool:
	if _inert():
		return false
	if _cool > 0.0 and debug_sabotage != &"fara_cooldown":
		return false
	_cool = cooldown_s
	_sink = 1.0
	presses += 1
	pressed.emit(car)
	if _slab != null:
		AudioManager.play_sfx_at(&"metal_hit", _slab.global_position, 1.7,
			AudioManager.hazard_db - 4.0, 1)
	if debug_sabotage == &"surd":
		return true
	var node := get_node_or_null(target)
	if node != null and node.has_method(method):
		node.callv(method, args)
	return true


func is_placed() -> bool:
	return _placed


## Pozitia placii (sonde: unde pui masina ca s-o apese).
func plate_transform() -> Transform3D:
	return _slab.get_parent().global_transform if _slab != null else global_transform


func _inert() -> bool:
	if debug_sabotage == &"inert":
		return false
	return TimedGate.inert_now()


func _physics_process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	if _sink > 0.0:
		_sink = maxf(_sink - delta / SINK_BACK_S, 0.0)
		if _slab != null:
			_slab.position.y = SLAB_H * 0.5 - 0.03 - SINK_M * _sink
