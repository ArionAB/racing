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
## Vizual (runda 2, dupa capturile coordonatorului: placa de 2,4 m, gri cu
## dungi rosii, era „o dunga subtire inchisa pe laterita rosie"): toata
## latimea drumului, `length_m` 4,5 m, galben cu sageti-chevron negre in
## sensul mersului — contrastul tine si pe laterita rosie (Angkor) si pe
## pietrisul bej (Kyoto). Doi stalpi scunzi galben/negru pe margini, FARA
## coliziune, o anunta de departe, cand placa plata e doar cativa pixeli.
## La calcare: se lasa 4 cm si galbenul devine ALB cat `FLASH_S`, ca
## jucatorul sa vada din camera ca a apasat-o. Totul pe atlasul de paleta
## (zero materiale noi): „aprins" inseamna alta cutie vizibila, ca la
## [HazardLamp]. Sunet de clic metalic din evenimentele existente.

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
@export_range(0.5, 8.0, 0.1, "suffix:m") var length_m: float = 4.5

## Stalpii de pe margini (vizuali). Pe o banda cu pereti (tunelul din Kyoto)
## ar sta in perete: acolo se sting.
@export var edge_posts: bool = true

## SABOTAJ DE SONDA, nu de joc: „surd" nu mai cheama tinta, „fara_cooldown"
## ignora `cooldown_s`, „inert" ignora contratimpul si turul ghidat.
@export var debug_sabotage: StringName = &""

const SINK_M: float = 0.03
const SINK_BACK_S: float = 0.6
const FLASH_S: float = 0.6
const SLAB_H: float = 0.10
## Centrul lespezii in repaus, fata de axul drumului: fata de sus la +0,07 m,
## talpa la -0,03 (ingropata). Lasata cu `SINK_M`, fata de sus ramane la
## +0,04, tot peste bombarea drumului (+0,02..0,03, ROAD_CROWN/BRANCH_LIFT).
const SLAB_REST_Y: float = 0.07 - SLAB_H * 0.5
const CHEVRONS: int = 3

var presses: int = 0

var _cool: float = 0.0
var _sink: float = 0.0
var _placed: bool = false
var _track: Track = null
var _slab: Node3D = null
var _area: Area3D = null
var _face: MeshInstance3D = null
var _face_lit: MeshInstance3D = null
var _flash: float = 0.0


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
		idx = TimedGate.loop_index_from(route, fork, dist_m)
		half = track.width_at_index(idx)
	elif route_index == 0:
		idx = TimedGate.loop_index_from(route, 0, dist_m)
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
	_build(root, half, _flat_half(root.global_transform, half))
	_placed = true


## Cat din latime e PLAT (m, de la ax): lespedea se opreste acolo. Pe banda din
## Kyoto marginile coboara 0,33-0,55 m pe ultimul metru si ceva
## (`Track.BRANCH_EDGE_SINK`, masurat cu raze pe coliziune: plat pe +-1,75 m,
## -0,33 la +-3 m), iar o lespede lata cat `half_width` plutea peste umeri ca o
## tava. Zona de declansare ramane cat toata banda: cine calca umarul apasa.
func _flat_half(xf: Transform3D, half: float) -> float:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return half
	var space := world.direct_space_state
	var inv := xf.affine_inverse()
	var reach := [half, half]
	for s in 2:
		var sx := -1.0 if s == 0 else 1.0
		var x := 0.25
		while x <= half:
			var o := xf * Vector3(sx * x, 1.5, 0.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 4.0))
			# Fara lovitura (gol in coliziune) sau sub 8 cm: aici incepe umarul.
			if hit.is_empty() or (inv * (hit.position as Vector3)).y < -0.08:
				reach[s] = x - 0.25
				break
			x += 0.25
	return clampf(minf(reach[0], reach[1]), minf(1.2, half), half)


func _build(root: Node3D, half: float, flat_half: float) -> void:
	var w := maxf(flat_half * 2.0, 1.0)
	_slab = Node3D.new()
	_slab.name = "Lespede"
	root.add_child(_slab)
	# Fata normala (galben) si fata aprinsa (alb), aceleasi chevron-uri negre.
	_face = _face_mesh(w, Palette.CAR_YELLOW, "PlacaDeclansator")
	_face_lit = _face_mesh(w, Palette.FOAM_WHITE, "PlacaDeclansatorAprinsa")
	for mi: MeshInstance3D in [_face, _face_lit]:
		if mi != null:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_slab.add_child(mi)
	if _face_lit != null:
		_face_lit.visible = false
	_slab.position.y = SLAB_REST_Y
	if edge_posts:
		var pst := SurfaceTool.new()
		pst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx: float in [-1.0, 1.0]:
			var x := sx * (half + 0.7)
			for k in 4:
				# Dungi galben/negru, de jos in sus.
				PaletteBox.add(pst, Transform3D(Basis.IDENTITY, Vector3(x, 0.2 + 0.4 * float(k), 0.0)),
					Vector3(0.4, 0.4, 0.4), Palette.CAR_YELLOW if k % 2 == 0 else Palette.ICE_CRACK)
		var posts := PaletteBox.emit(pst, "StalpiPlaca")
		if posts != null:
			posts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(posts)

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


## Lespedea: `base` pe toata suprafata, cu CHEVRONS sageti negre care arata
## in sensul mersului (-Z local). Fiecare sageata = doua brate rotite.
##
## Fata de sus si sagetile sunt PATRULATERE proprii (`_quad_up`), nu cutii
## `PaletteBox`: cutiile de acolo au fetele infasurate invers fata de conventia
## Godot (fata din fata = sens ORAR vazut din fata), deci din camera se vede
## fata lor de JOS, cu normala in jos — luminata doar de ambient. Masurat in
## captura de aproape (kplate_eye, Kyoto): lespedea veche, cutie cu centrul la
## +0,01 m, isi arata fata de jos la -0,03, SUB bombarea drumului; din placa
## ramaneau chevron-urile si ce plutea peste umeri — „dunga subtire inchisa"
## din capturile coordonatorului. Ridicata, fata de jos aparea, dar maslinie
## (normala in jos). Cutia ramane doar ca grosime pe margini.
func _face_mesh(w: float, base: int, mesh_name: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3.ZERO),
		Vector3(w, SLAB_H, length_m), base)
	_quad_up(st, Transform3D(Basis.IDENTITY, Vector3(0.0, SLAB_H * 0.5 + 0.002, 0.0)),
		w, length_m, base)
	var pitch := length_m / float(CHEVRONS)
	var arm_w := pitch * 0.32
	var half_in := w * 0.5 - 0.25
	# Unghiul iese din latime: o sageata ocupa 80% din pasul ei in lungul
	# drumului, deci sagetile nu se calca si nu ies din lespede.
	var ang := atan(pitch * 0.8 / half_in)
	var arm_len := half_in / cos(ang)
	var rise := half_in * tan(ang)
	for k in CHEVRONS:
		# Varful sagetii in fata (-Z), bratele se intorc spre margini.
		var tip_z := -length_m * 0.5 + pitch * (float(k) + 0.5) - rise * 0.5
		for sx: float in [-1.0, 1.0]:
			var basis := Basis(Vector3.UP, -ang * sx)
			var center := Vector3(sx * half_in * 0.5, SLAB_H * 0.5 + 0.008, tip_z + rise * 0.5)
			_quad_up(st, Transform3D(basis, center), arm_len, arm_w, Palette.ICE_CRACK)
	return PaletteBox.emit(st, mesh_name)


## Un patrulater orizontal `sx` x `sz` cu fata (si normala) in SUS, infasurat
## in sens orar vazut de deasupra — conventia de fata din fata a Godot.
static func _quad_up(st: SurfaceTool, xf: Transform3D, sx: float, sz: float, slot: int) -> void:
	var hx := sx * 0.5
	var hz := sz * 0.5
	var p: Array[Vector3] = [
		xf * Vector3(-hx, 0.0, -hz), xf * Vector3(hx, 0.0, -hz),
		xf * Vector3(hx, 0.0, hz), xf * Vector3(-hx, 0.0, hz)]
	var normal := (xf.basis * Vector3.UP).normalized()
	var uv := Palette.uv(slot)
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_uv(uv)
		st.set_color(Color.WHITE)
		st.add_vertex(p[k])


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
	_flash = FLASH_S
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


## Fata aprinsa acum? (sonde)
func is_lit() -> bool:
	return _flash > 0.0


func _physics_process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	if _face_lit != null:
		_flash = maxf(_flash - delta, 0.0)
		_face_lit.visible = _flash > 0.0
		_face.visible = _flash <= 0.0
	if _sink > 0.0:
		_sink = maxf(_sink - delta / SINK_BACK_S, 0.0)
		if _slab != null:
			_slab.position.y = SLAB_REST_Y - SINK_M * _sink
