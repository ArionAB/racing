class_name CarThumbs
extends Node
## Pozele masinilor de pe cartonasele garajului, randate din ACELASI model ca
## vitrina (CarData.model + soferul ales in garaj), nu desenate de mana. O masina
## noua (un .tres nou in GameState.CAR_DATA) isi primeste singura poza —
## CLAUDE.md, „continut nou = fisier nou, zero modificari in cod". Si nu exista
## imagini de proveniență neclara in build (#714).
##
## Un singur SubViewport cu lume proprie (`own_world_3d`), fundal transparent,
## randat o data (UPDATE_ONCE) per masina. Imaginea se copiaza intr-o
## ImageTexture si se pastreaza intr-un cache STATIC: redeschiderea garajului
## nu mai randeaza nimic. Totul costa opt cadre, la prima intrare in garaj.
##
## Headless (sondele din verify) nu exista randare: se sare, cartonasele raman
## doar cu nume.

signal thumb_ready(index: int, texture: Texture2D)

const SIZE := Vector2i(320, 220)
## Trei-sferturi din fata-stanga, botul spre stanga cadrului — ca in macheta.
const YAW_DEG := 238.0
const PITCH_DEG := 16.0
const FOV := 26.0

static var _cache: Dictionary = {}

var _vp: SubViewport
var _stage: Node3D
var _cam: Camera3D
var _running := false


## Poza deja randata pentru masina `id`, cu soferul ales acum, sau null.
static func cached(id: StringName) -> Texture2D:
	return _cache.get(_key(id)) as Texture2D


## Cheia din cache: masina SI soferul de pe scaun. Alt sofer ales in garaj =
## alta poza, randata la urmatoarea intrare; cea veche ramane, daca revii la el.
static func _key(id: StringName) -> String:
	return "%s|%d" % [id, GameState.selected_driver]


## Randeaza pozele care lipsesc din cache, pe rand, si anunta fiecare poza.
## `first` (optional) trece in fata cozii: cariera vrea intai masina urmatoare.
func render_missing(first: StringName = &"") -> void:
	if _running or DisplayServer.get_name() == "headless":
		return
	_running = true
	_build()
	var order: Array[int] = []
	for i in GameState.CAR_DATA.size():
		if (GameState.CAR_DATA[i] as CarData).id == first:
			order.push_front(i)
		else:
			order.append(i)
	for i in order:
		var data := GameState.CAR_DATA[i] as CarData
		# Cheia se ia INAINTE de randare: soferul se poate schimba in cele
		# doua cadre de asteptare, iar poza e cu cel de acum.
		var key := _key(data.id)
		if _cache.has(key):
			thumb_ready.emit(i, _cache[key])
			continue
		_stage_car(data)
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := _vp.get_texture().get_image()
		if img == null or img.is_empty():
			continue
		img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		_cache[key] = tex
		thumb_ready.emit(i, tex)
	_vp.queue_free()
	_vp = null
	_running = false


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

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 150, 0)
	key.light_color = Color("#FFE2BD")
	key.light_energy = 1.35
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25, -30, 0)
	rim.light_color = Color("#CFE0F0")
	rim.light_energy = 0.6
	world.add_child(rim)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E6DCCF")
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	_cam = Camera3D.new()
	_cam.fov = FOV
	world.add_child(_cam)


## Pune masina pe scena si incadreaza camera pe gabaritul ei.
func _stage_car(data: CarData) -> void:
	for child in _stage.get_children():
		child.free()
	_stage.rotation.y = deg_to_rad(YAW_DEG)
	if data.model != null:
		var model := data.model.instantiate() as Node3D
		model.scale = Vector3.ONE * data.model_scale
		model.rotation.y = deg_to_rad(data.model_rotation_deg)
		_stage.add_child(model)
		if data.palette_model:
			Palette.apply_world_material(model)
		if data.open_cockpit:
			var figure := GameState.selected_driver_model().instantiate() as Node3D
			_stage.add_child(figure)
			figure.position = data.driver_seat
			Palette.apply_world_material(figure)
	# Cadrul e lat (320x220): latimea masinii vazute din trei-sferturi decide.
	var radius := CarPreview.car_radius(data) * 0.86
	var h_half := tan(deg_to_rad(FOV) * 0.5) * float(SIZE.x) / float(SIZE.y)
	var v_half := tan(deg_to_rad(FOV) * 0.5)
	var dist := maxf(radius / h_half, radius * 0.62 / v_half)
	var pitch := deg_to_rad(PITCH_DEG)
	var target := Vector3(0, data.body_length * 0.12 + 0.35, 0)
	_cam.position = target + Vector3(0, sin(pitch) * dist, cos(pitch) * dist)
	_cam.look_at(target, Vector3.UP)
