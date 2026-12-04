class_name RacePodium
extends Node3D
## Podiumul de dupa cursa (dec 2026, dupa macheta dezvoltatorului): trei trepte
## puse de-a latul soselei, langa linia de start, cu primele trei masini pe ele
## si o camera proprie in fata. Pista ramane fundalul — fiecare pista isi are
## podiumul ei fara nicio scena in plus.
##
## E DOAR imagine: treptele n-au coliziune, iar masinile de pe ele sunt modelele
## masinilor din cursa (`Car.retire_to_display`), mutate aici — cu soferul,
## antena si cheia lor — nu copii. Corpurile fizice raman oprite si nevazute.
##
## Spatiul local: camera sta pe +Z si priveste spre -Z, deci +X e dreapta
## ecranului. Locul 1 e la mijloc, 2 in stanga, 3 in dreapta. Treptele stau
## DREPT (dupa verticala lumii), nu dupa panta soselei, si coboara sub asfalt
## cat sa nu ramana gol sub ele pe o panta.
##
## Incadrarea: `frame` primeste dreptunghiul liber al ecranului (fractii) si
## asaza camera ca treptele, masinile si etichetele de deasupra lor sa incapa
## in el — pe orice raport de aspect.

const FONT := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")

@export_group("Trepte")
@export var block_width: float = 3.7
@export var block_depth: float = 4.8
## Inaltimea treptei pentru locul 1, 2, 3.
@export var block_heights: Array[float] = [1.2, 0.85, 0.6]
## Cat coboara treapta sub cota soselei (acopera panta).
@export var block_sink: float = 2.5
## Cat sunt intoarse masinile fata de camera (botul spre stanga ecranului).
@export var car_yaw_deg: float = 24.0
## Aerul lasat intre masina si marginea treptei.
@export var car_margin: float = 0.05
@export var block_colors: Array[Color] = [Color(0.80, 0.80, 0.78),
	Color(0.62, 0.65, 0.69), Color(0.74, 0.58, 0.42)]
@export var number_colors: Array[Color] = [Color(0.86, 0.62, 0.10),
	Color(0.95, 0.96, 0.98), Color(0.97, 0.90, 0.80)]

@export_group("Loc pe pista")
## Cati metri inaintea liniei de start sta podiumul (pe grila).
@export var back_m: float = 7.0

@export_group("Camera")
@export var cam_fov: float = 40.0
@export var cam_pitch_deg: float = 5.0
@export var cam_far: float = 900.0
## Loc deasupra masinilor pentru etichete (m).
@export var tag_room_m: float = 1.7
## Cat de sus fata de masina sta varful etichetei (m).
@export var tag_gap_m: float = 0.35
## Leganatul lent al camerei, stanga-dreapta (m) si perioada lui (s).
@export var sway_m: float = 0.3
@export var sway_period_s: float = 11.0

@export_group("Lumina de umplere")
## Pe pistele de noapte soarele (luna) nu ajunge sa arate masinile: o lumina
## fara umbre, in fata podiumului, cu atat mai tare cu cat soarele pistei e mai
## slab. Peste `fill_sun_full` nu se aprinde deloc — ziua n-are nevoie de ea.
@export var fill_energy: float = 2.6
@export var fill_sun_none: float = 0.9
@export var fill_sun_full: float = 0.4
@export var fill_color: Color = Color(1.0, 0.95, 0.86)

@export_group("Confetti")
@export var confetti_amount: int = 70
@export var confetti_colors: Array[Color] = [Color(0.92, 0.22, 0.2),
	Color(0.2, 0.42, 0.9), Color(0.97, 0.97, 0.97), Color(0.98, 0.78, 0.2)]

## Pozitia pe X a fiecarui loc, in latimi de treapta.
const SLOT_X: Array[float] = [0.0, -1.0, 1.0]

var camera: Camera3D
var _blocks: Node3D
var _bench: Node3D
var _holders: Array[Node3D] = []
## Cota varfului fiecarei masini asezate, in spatiul podiumului.
var _car_tops: Array[float] = []
var _focus := Rect2(0.03, 0.22, 0.6, 0.72)
var _aspect: float = 16.0 / 9.0
var _cam_base := Vector3.ZERO
var _clock: float = 0.0
## Corpurile mobile ascunse fiindca au intrat in scena (vezi `_clear_stage`).
var _hidden: Array[Node3D] = []
var _static_rids: Array[RID] = []
var _clear_tick: int = 0
## La cate tick-uri de fizica se mai uita o data dupa intrusi.
const CLEAR_EVERY: int = 6


func _ready() -> void:
	_blocks = Node3D.new()
	_blocks.name = "Blocks"
	add_child(_blocks)
	# Modelele care nu sunt (inca / acum) pe podium: tinute aici, nevazute.
	_bench = Node3D.new()
	_bench.name = "Bench"
	_bench.visible = false
	add_child(_bench)
	camera = Camera3D.new()
	camera.name = "PodiumCamera"
	camera.fov = cam_fov
	camera.far = cam_far
	add_child(camera)
	_build_confetti()


## Asaza podiumul pe pista: de-a latul soselei, `back_m` inaintea liniei, cu
## camera dincolo de el in sensul cursei (priveste inapoi, spre grila). Poarta
## de start iese din cadru: picioarele ei ar sta intre camera si masini.
func place_on(track: Track) -> void:
	for gate in get_tree().get_nodes_in_group("start_gate"):
		if gate is Node3D and track.is_ancestor_of(gate):
			(gate as Node3D).visible = false
	_build_fill(track)
	var n := track.baked.size()
	if n < 2:
		return
	var step := maxf(track.curve.bake_interval, 0.01)
	var idx := ((n - int(back_m / step)) % n + n) % n
	var dir := track.baked[(idx + 1) % n] - track.baked[idx]
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	# +Z local = sensul cursei (acolo sta camera), +X = dreapta ecranului.
	var x_axis := Vector3.UP.cross(dir).normalized()
	global_transform = Transform3D(Basis(x_axis, Vector3.UP, dir), track.baked[idx])


## Urca pe trepte modelele date, in ordinea locurilor (cel mult trei). Cele de
## dinainte se intorc pe banca: clasamentul cupei poate cere alte masini decat
## cursa.
func seat(visuals: Array[Node3D]) -> void:
	# `free`, nu `queue_free`: treptele noi isi iau numele („Place1") in acelasi
	# cadru, iar cele vechi, inca in arbore, le-ar fi redenumit.
	for holder in _holders:
		for child in holder.get_children():
			child.reparent(_bench, false)
		holder.free()
	_holders.clear()
	_car_tops.clear()
	for child in _blocks.get_children():
		child.free()
	for place in mini(visuals.size(), SLOT_X.size()):
		var height := block_heights[place]
		_build_block(place, height)
		var holder := Node3D.new()
		holder.name = "Place%d" % (place + 1)
		add_child(holder)
		holder.position = Vector3(SLOT_X[place] * block_width, height, 0.0)
		# Fata masinii e -Z; 180° o intoarce spre camera, restul da trei-sferturile.
		holder.rotation.y = deg_to_rad(180.0 - car_yaw_deg)
		_holders.append(holder)
		var visual := visuals[place]
		var top := 1.6
		if visual != null:
			if visual.get_parent() != null:
				visual.reparent(holder, false)
			else:
				holder.add_child(visual)
			visual.transform = Transform3D.IDENTITY
			visual.visible = true
			top = _fit_on_block(holder, visual)
		_car_tops.append(height + top)
	_frame()


## Masina incape pe treapta ei: micsorata daca amprenta (rotita) depaseste
## treapta, apoi centrata. Intoarce cota varfului ei deasupra treptei.
func _fit_on_block(holder: Node3D, visual: Node3D) -> float:
	var box := _aabb_in(holder, visual)
	if box.size == Vector3.ZERO:
		return 1.6
	# Amprenta in spatiul PODIUMULUI (holder-ul e rotit in jurul lui Y).
	var c := absf(cos(holder.rotation.y))
	var s := absf(sin(holder.rotation.y))
	var foot_x := box.size.x * c + box.size.z * s
	var foot_z := box.size.x * s + box.size.z * c
	var fit := minf(1.0, minf((block_width - car_margin * 2.0) / maxf(foot_x, 0.01),
		(block_depth - car_margin * 2.0) / maxf(foot_z, 0.01)))
	visual.scale = Vector3.ONE * fit
	var center := box.get_center() * fit
	visual.position = Vector3(-center.x, 0.0, -center.z)
	return box.end.y * fit


## Cutia tuturor mesh-urilor vizibile de sub `node`, in spatiul lui `space`.
func _aabb_in(space: Node3D, node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [node]
	var inv := space.global_transform.affine_inverse()
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null and mi.visible:
			var box := (inv * mi.global_transform) * mi.mesh.get_aabb()
			out = box if first else out.merge(box)
			first = false
		for child in n.get_children():
			if not (child is Node3D) or (child as Node3D).visible:
				stack.append(child)
	return out


func _build_block(place: int, height: float) -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(block_width - 0.05, height + block_sink, block_depth)
	body.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = block_colors[place]
	mat.roughness = 0.92
	body.material_override = mat
	body.position = Vector3(SLOT_X[place] * block_width, (height - block_sink) * 0.5, 0.0)
	_blocks.add_child(body)
	# Muchia de sus, o idee mai deschisa: treapta se citeste ca piatra taiata,
	# nu ca o cutie.
	var cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(block_width, 0.1, block_depth + 0.06)
	cap.mesh = cap_mesh
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = block_colors[place].lightened(0.18)
	cap_mat.roughness = 0.9
	cap.material_override = cap_mat
	cap.position = Vector3(SLOT_X[place] * block_width, height - 0.05, 0.0)
	_blocks.add_child(cap)
	var number := Label3D.new()
	number.text = str(place + 1)
	number.font = FONT
	number.font_size = 220
	# Conturul in culoarea cifrei: ingroasa SemiBold-ul, care de la distanta
	# se citea subtire.
	number.outline_size = 22
	number.outline_modulate = number_colors[place]
	# Cifra umple ~70% din inaltimea vizibila a treptei.
	number.pixel_size = height * 0.7 / 165.0
	number.modulate = number_colors[place]
	number.shaded = false
	number.position = Vector3(SLOT_X[place] * block_width, height * 0.47,
		block_depth * 0.5 + 0.02)
	_blocks.add_child(number)


func _build_fill(track: Track) -> void:
	var sun_energy := 1.0
	for node in track.find_children("*", "DirectionalLight3D", true, false):
		var sun := node as DirectionalLight3D
		if sun.visible:
			sun_energy = sun.light_energy
			break
	var amount := clampf((fill_sun_none - sun_energy)
		/ maxf(fill_sun_none - fill_sun_full, 0.01), 0.0, 1.0)
	if amount <= 0.0:
		return
	var fill := OmniLight3D.new()
	fill.name = "Fill"
	fill.light_color = fill_color
	fill.light_energy = fill_energy * amount
	fill.omni_range = 18.0
	fill.omni_attenuation = 0.8
	fill.shadow_enabled = false
	fill.position = Vector3(1.5, 5.0, 8.0)
	add_child(fill)


func _build_confetti() -> void:
	if confetti_amount <= 0:
		return
	var p := CPUParticles3D.new()
	p.name = "Confetti"
	p.amount = confetti_amount
	p.lifetime = 5.0
	p.preprocess = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(block_width * 2.0, 0.3, block_depth * 0.7)
	p.position = Vector3(0.0, 7.0, 1.0)
	p.direction = Vector3.DOWN
	p.spread = 25.0
	p.gravity = Vector3(0.0, -1.6, 0.0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.4
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -220.0
	p.angular_velocity_max = 220.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.18)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	p.mesh = quad
	var ramp := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for i in confetti_colors.size():
		offsets.append(float(i) / float(maxi(confetti_colors.size() - 1, 1)))
		colors.append(confetti_colors[i])
	ramp.offsets = offsets
	ramp.colors = colors
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_initial_ramp = ramp
	add_child(p)


## Dreptunghiul liber al ecranului (fractii din el) si raportul de aspect.
func frame(focus: Rect2, aspect: float) -> void:
	_focus = focus
	_aspect = maxf(aspect, 0.1)
	_frame()


func _frame() -> void:
	if camera == null or _holders.is_empty():
		return
	var min_x := INF
	var max_x := -INF
	var top := 0.0
	for place in _holders.size():
		var x := SLOT_X[place] * block_width
		min_x = minf(min_x, x - block_width * 0.5)
		max_x = maxf(max_x, x + block_width * 0.5)
		top = maxf(top, _car_tops[place])
	top += tag_room_m
	# Tinta e FATA treptelor, nu mijlocul lor: e planul cel mai apropiat de
	# camera, deci cel mai lat si cel mai jos pe ecran. Tintit pe mijloc, cu
	# camera decalata (panoul ocupa dreapta), treapta 2 iesea din ecran prin
	# stanga, iar pe ecranele late cifrele ieseau prin jos. Masinile si
	# etichetele stau mai in spate, deci incap sigur.
	var center := Vector3((min_x + max_x) * 0.5, top * 0.5, block_depth * 0.5)
	var tan_v := tan(deg_to_rad(camera.fov) * 0.5)
	var tan_h := tan_v * _aspect
	var fw := maxf(_focus.size.x, 0.05)
	var fh := maxf(_focus.size.y, 0.05)
	var dist := maxf((max_x - min_x) * 0.5 * 1.03 / (tan_h * fw),
		top * 0.5 / (tan_v * fh))
	var ndc := Vector2(2.0 * (_focus.position.x + fw * 0.5) - 1.0,
		1.0 - 2.0 * (_focus.position.y + fh * 0.5))
	var basis_cam := Basis(Vector3.RIGHT, -deg_to_rad(cam_pitch_deg))
	_cam_base = center - basis_cam * Vector3(ndc.x * tan_h * dist,
		ndc.y * tan_v * dist, -dist)
	camera.transform = Transform3D(basis_cam, _cam_base)


func _process(delta: float) -> void:
	if camera == null or sway_m <= 0.0 or sway_period_s <= 0.0:
		return
	_clock += delta
	camera.position = _cam_base + Vector3.RIGHT * sin(_clock * TAU / sway_period_s) * sway_m


func _physics_process(_delta: float) -> void:
	_clear_tick += 1
	if _clear_tick % CLEAR_EVERY == 1:
		_clear_stage()


## Scena ramane libera: lumea merge mai departe (bolovani care se rostogolesc,
## bariere, decor lovit care inca se misca), iar treptele n-au coliziune, deci
## orice corp MOBIL care ajunge intre trepte si camera ar sta in poza — pe
## Dunele un bolovan se oprea in fata locului 3. Corpurile mobile din zona
## (rigide, animate, caractere) se ascund; solul si peretii, statici, raman.
## Cursa s-a terminat, deci nu mai lovesc pe nimeni.
func _clear_stage() -> void:
	if _holders.is_empty() or not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var front := maxf(_cam_base.z, block_depth)
	var back := -block_depth * 0.5 - 0.5
	var box := BoxShape3D.new()
	box.size = Vector3(block_width * 3.0 + 1.0, 7.0, front - back)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = global_transform * Transform3D(Basis.IDENTITY,
		Vector3(0.0, 3.6, (front + back) * 0.5))
	query.collision_mask = 0xFFFFFFFF
	# Solul si peretii umplu repede lista de rezultate: odata vazuti, sunt
	# exclusi, ca in spatele lor sa incapa si corpurile mobile.
	for _pass in 4:
		query.exclude = _static_rids
		var hits := space.intersect_shape(query, 32)
		var new_static := false
		for hit: Dictionary in hits:
			var body := hit.get("collider") as Node3D
			if body == null:
				continue
			var mobile := body is RigidBody3D or body is AnimatableBody3D \
				or body is CharacterBody3D
			if mobile:
				if body.visible:
					body.visible = false
					_hidden.append(body)
			if not _static_rids.has(hit.rid):
				_static_rids.append(hit.rid)
				new_static = new_static or not mobile
		if hits.size() < 32 and not new_static:
			break


## Cate corpuri mobile au fost scoase din scena pana acum.
func cleared_count() -> int:
	return _hidden.size()


## Cate locuri sunt ocupate acum.
func seated_count() -> int:
	return _holders.size()


## Punctul din lume de deasupra masinii de pe locul `place` (0 = locul 1), unde
## isi sprijina varful eticheta ei.
func tag_point(place: int) -> Vector3:
	if place < 0 or place >= _holders.size():
		return global_position
	return to_global(Vector3(SLOT_X[place] * block_width,
		_car_tops[place] + tag_gap_m, 0.0))


## Acelasi punct, pe ecran (coordonate de canvas).
func tag_screen(place: int) -> Vector2:
	return camera.unproject_position(tag_point(place))
