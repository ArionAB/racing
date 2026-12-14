class_name DriverThumbs
extends Node
## Portretele soferilor din foaia CHOOSE DRIVER: cap si umeri, randate din
## ACELASI GLB pe care il pune vitrina pe masina (DriverData.model). Un sofer
## nou (un .tres nou in GameState.DRIVER_DATA) isi primeste singur portretul —
## „continut nou = fisier nou, zero modificari in cod". Aceeasi reteta ca
## `CarThumbs`: un SubViewport cu lume proprie, fundal transparent, randat o
## data per sofer, copiat intr-o ImageTexture si pastrat intr-un cache STATIC.
##
## Incadrarea vine din piesa `Head` a figurinei (care poarta si palaria), nu
## dintr-o cota fixa: garda reala ar fi bearskinul garzii regale, de doua ori
## mai inalt decat o sapca. Cadrul prinde capul intreg si incepe umerii.
##
## Headless (sondele din verify) nu exista randare: se sare, cartonasele raman
## doar cu nume.

signal thumb_ready(index: int, texture: Texture2D)
## Coada s-a golit (toate portretele sunt in cache).
signal finished

const SIZE := Vector2i(240, 200)
## Usor din dreapta figurinei, ca in foaia de referinta: fata se citeste, dar
## nu e o poza de buletin.
const YAW_DEG := 18.0
const PITCH_DEG := 6.0
const FOV := 24.0
## Cat coboara cadrul sub capul figurinei (m): umerii, nu tot pieptul.
const SHOULDERS := 0.26

static var _cache: Dictionary = {}

var _vp: SubViewport
var _stage: Node3D
var _cam: Camera3D
var _running := false


## Portretul deja randat pentru soferul `id`, sau null.
static func cached(id: StringName) -> Texture2D:
	return _cache.get(id) as Texture2D


## Randeaza portretele care lipsesc, pe rand, si anunta fiecare portret.
## Chemata in timp ce randeaza deja, asteapta coada pornita.
func render_missing() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _running:
		await finished
		return
	_running = true
	_build()
	for i in GameState.DRIVER_DATA.size():
		var data := GameState.DRIVER_DATA[i] as DriverData
		if _cache.has(data.id):
			thumb_ready.emit(i, _cache[data.id])
			continue
		if data.model == null:
			continue
		_stage_driver(data)
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		if img == null or img.is_empty():
			continue
		img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		_cache[data.id] = tex
		thumb_ready.emit(i, tex)
	_vp.queue_free()
	_vp = null
	_running = false
	finished.emit()


func _build() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)

	var world := Node3D.new()
	_vp.add_child(world)
	_stage = Node3D.new()
	world.add_child(_stage)
	DriverThumbs.add_studio_light(world)
	_cam = Camera3D.new()
	_cam.fov = FOV
	world.add_child(_cam)


## Lumina de studio comuna portretelor si vitrinei din foaie: cheie calda din
## fata-sus, contur rece din spate, ambient crem. Aceeasi ca la `CarThumbs`,
## ca figurina sa aiba aceleasi culori in portret si pe masina.
static func add_studio_light(world: Node3D) -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 20, 0)
	key.light_color = Color("#FFE2BD")
	key.light_energy = 1.3
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25, 200, 0)
	rim.light_color = Color("#CFE0F0")
	rim.light_energy = 0.6
	world.add_child(rim)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E6DCCF")
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)


## Figurina, intoarsa cu fata spre camera (in GLB priveste spre -Z, ca masina).
static func make_figure(data: DriverData) -> Node3D:
	var figure := data.model.instantiate() as Node3D
	figure.rotation.y = PI
	Palette.apply_world_material(figure)
	return figure


## Gabaritul piesei `part` (sau al intregii figurine, daca n-o gaseste), in
## spatiul lui `space`. Figurina trebuie sa fie deja in arbore.
static func part_box(figure: Node3D, space: Node3D, part: String = "") -> AABB:
	var meshes: Array[Node] = []
	var named := figure.find_child(part, true, false) if part != "" else null
	if named != null:
		meshes = [named]
		meshes.append_array(named.find_children("*", "MeshInstance3D", true, false))
	else:
		meshes = figure.find_children("*", "MeshInstance3D", true, false)
	var to_space := space.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b := to_space * mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Pune soferul pe scena si incadreaza camera pe capul lui.
func _stage_driver(data: DriverData) -> void:
	for child in _stage.get_children():
		child.free()
	var figure := DriverThumbs.make_figure(data)
	_stage.add_child(figure)
	var head := DriverThumbs.part_box(figure, _stage, "Head")
	# Varful e al figurinei intregi, nu doar al piesei `Head`: la figurinele
	# vechi din cutii sapca e nod separat si iesea taiata.
	var whole := DriverThumbs.part_box(figure, _stage)
	var top := maxf(head.end.y, whole.end.y) + 0.09
	var bottom := head.position.y - SHOULDERS
	var half_h := (top - bottom) * 0.5
	var half_w := maxf(head.size.x, head.size.z) * 0.5 + 0.12
	var v_half := tan(deg_to_rad(FOV) * 0.5)
	var h_half := v_half * float(SIZE.x) / float(SIZE.y)
	var dist := maxf(half_h / v_half, half_w / h_half)
	var target := Vector3(head.get_center().x, bottom + half_h, head.get_center().z)
	var yaw := deg_to_rad(YAW_DEG)
	var pitch := deg_to_rad(PITCH_DEG)
	_cam.position = target + Vector3(sin(yaw) * cos(pitch),
		sin(pitch), cos(yaw) * cos(pitch)) * dist
	_cam.look_at(target, Vector3.UP)
