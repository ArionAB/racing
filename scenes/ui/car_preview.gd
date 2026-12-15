class_name CarPreview
extends SubViewportContainer
## Vitrina 3D a garajului: masina selectata, pe un podium care se roteste, in
## atelier, cu soarele intrand pe usa deschisa.
##
## NU foloseste scena `Car`: aia e un RigidBody3D cu suspensie pe raycast,
## colizor si `_physics_process` — in garaj n-avem sol, n-avem roti pe care sa
## le apese nimic, si un corp fizic lasat sa cada ar trece prin podium. Aici se
## instantiaza DOAR modelul din `CarData.model`, cu aceleasi reguli de material
## ca in cursa (`Palette.apply_world_material` pe GLB-urile noastre), plus
## figurina soferului asezata la `driver_seat`.
##
## Figurina se instantiaza direct, nu prin clasa `Driver`: aceea cere un `Car`
## proprietar si isi anima bratele din viteza masinii in `_physics_process`.
##
## --- Garajul v2 (nov 2026, dupa macheta dezvoltatorului) ---
##
## 1. Vitrina ocupa TOT ecranul. Panourile UI stau peste ea, iar masina se
##    asaza in `focus_rect` — dreptunghiul liber dintre antet, panoul de
##    statistici si banda de cartonase. Inainte vitrina era o cutie decupata
##    intre panouri, cu benzi goale deasupra si dedesubt.
## 2. Camera e FIXA si masina se SCALEAZA ca sa umple acelasi cerc. Inainte
##    camera se dadea inapoi pentru autobuz; acum, cu atelierul pe tot ecranul,
##    asta ar fi facut camera sa sara la fiecare cartonas. Rezultatul pentru
##    ochi e acelasi: identitatea se citeste din FORMA, nu din marime.
## 3. Soarele intra PE USA, jos (20°), si lasa pe beton o pata calda de la prag
##    pana dincolo de podium — lumina macheta. O raza falsa (cateva quad-uri
##    aditive) da ceata luminoasa dintre usa si masina.
## 4. Dincolo de usa e o lume: sosea, iarba, pini, munti in ceata. Are soarele
##    ei (`cull_mask` pe stratul 2), din fata, fiindca soarele atelierului bate
##    din spate si ar fi lasat pinii in contre-jour.

## Cat aer lasa incadrarea in jurul masinii (peste raza gabaritului).
const FRAME_MARGIN := 1.15
## Raza de referinta a vitrinei, in metri: masina se scaleaza ca gabaritul ei
## (cu marja) sa aiba exact atat. 2.4 = buggy-ul la scara 1:1.
const REF_RADIUS := 2.4
## Cat din zona libera (`focus_rect`, pe latura stransa) umple cercul masinii.
## Macheta lasa aer: masina ocupa cam o treime din latimea zonei, iar sub ea se
## vede placa turnanta intreaga.
const FOCUS_FILL := 0.74
## Cat are voie sa se scaleze o masina fata de 1:1. Autobuzul coboara la ~0.68.
const MODEL_SCALE_MIN := 0.6
const MODEL_SCALE_MAX := 1.25
## Inaltimea podiumului. Masina sta pe fata lui de sus.
const PODIUM_H := 0.22
## Raza podiumului — fixa, ca sa nu se schimbe camera cand se schimba masina.
const PODIUM_R := 3.1
## Unghiul de coborare al camerei. Macheta priveste mai de jos decat vechea
## vitrina (26°): cu atelierul pe tot ecranul, usa si peretele din fund trebuie
## sa intre in cadru, nu doar podeaua.
const CAM_PITCH_DEG := 16.0
## Fov vertical. 50°, nu 38° (teleobiectivul vechi): camera trebuie sa stea in
## cutia atelierului (peretele din fata lipseste, dar podeaua se termina la
## z=+6), iar macheta arata camera larg, cu peretii laterali in cadru.
const CAM_FOV := 50.0
const SPIN_SPEED_DEG := 22.0
## Unghiul de start, in spatiul PIVOTULUI. Camera priveste dinspre +Z, iar
## modelul e rotit 180° in `show_car` (GLB-urile privesc spre +Z, fata Godot e
## -Z) — deci un pivot la 0 arata SPATELE masinii. 180° readuce botul spre
## camera, iar cele 32° in plus dau trei-sferturile.
const START_YAW_DEG := 212.0

## Plafonul de randare: latura mare nu trece de atat, oricat de mare e ecranul.
## Vitrina e acum pe tot ecranul, deci plafonul a urcat de la 960.
const VIEW_MAX := 1600.0

## Straturile de randare: atelierul + masina pe 1, lumea de afara pe 2. Fiecare
## isi are soarele lui (vezi nota 4).
const LAYER_INSIDE := 1
const LAYER_OUTSIDE := 2
## Masina (si figurina) e pe 1 SI pe stratul asta: primeste in plus lumina de
## prezentare din fata (`CarKey`). Valoare de masca: bitul 3 = 4.
const LAYER_CAR := 4

const ATELIER := "res://assets/models/interiors/%s.glb"
## Grosimea podelei din `garage_bay.glb`, cu care exportul a ridicat cutia.
const FLOOR_LIFT := 0.30
const POSTER_PATH := "res://assets/ui/garage/poster.jpg"
const SHAFT_SHADER := preload("res://scenes/ui/garage_light_shaft.gdshader")

## Dreptunghiul (fractii din ecran) in care trebuie sa incapa masina. Il seteaza
## GaragePanel din asezarea panourilor lui.
var focus_rect := Rect2(0.03, 0.12, 0.66, 0.56):
	set(value):
		focus_rect = value
		_frame_camera()

var _viewport: SubViewport
var _pivot: Node3D          # se roteste; masina si podiumul atarna de el
var _camera: Camera3D
var _model_root: Node3D
var _podium: Node3D
var _sun: DirectionalLight3D
var _yaw: float = deg_to_rad(START_YAW_DEG)
## Ultima masina aratata.
var _data: CarData
## Scara aplicata modelului curent (vezi nota 2). Sonda o citeste ca sa
## proiecteze gabaritul real.
var _model_scale := 1.0


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_viewport = SubViewport.new()
	_viewport.size = Vector2i(int(VIEW_MAX), int(VIEW_MAX * 9.0 / 16.0))
	# Incaperea umple cadrul, deci n-avem nevoie de alfa (si `transparent_bg`
	# ar fi schimbat modul de clear).
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.msaa_3d = Viewport.MSAA_4X
	add_child(_viewport)

	var world := Node3D.new()
	_viewport.add_child(world)

	_pivot = Node3D.new()
	world.add_child(_pivot)

	_camera = Camera3D.new()
	_camera.fov = CAM_FOV
	_camera.far = 900.0
	world.add_child(_camera)

	_build_lighting(world)
	_build_atelier(world)
	_build_exterior(world)
	_build_light_shaft(world)
	_build_podium()
	_frame_camera()
	resized.connect(_on_resized)


# ----------------------------------------------------------------- lumina

## Doua "sori" si un fill:
##  - soarele ATELIERULUI intra pe usa, jos si din spate. Arunca umbre (contactul
##    cu solul, CLAUDE.md) si e singurul care atinge stratul 1 direct.
##  - soarele de AFARA bate din fata, sus, doar pe stratul 2, fara umbre: pinii
##    si muntii se vad luminati, nu ca siluete.
##  - fill-ul vine dinspre camera, pe stratul 1: fetele pe care soarele din
##    spate nu le vede (botul masinii, peretii laterali) nu raman negre.
##
## Garajul randeaza O masina, fara pista, fara AI si fara fizica — de-aia isi
## permite ce pe pista n-ar intra: doua directionale in plus, trei becuri omni
## si glow pe usa. Pe telefon e un ecran de meniu.
func _build_lighting(world: Node3D) -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "SunInside"
	# Elevatie 20°, din spate (yaw ~180) si usor din dreapta. Calculat: raza care
	# pleaca de pe masina (y~1, z=0) spre soare trece prin golul usii (y<5 la
	# z=-8 cere tan(elev) < 0.5, adica sub 26.5°), deci masina e in soare.
	_sun.rotation_degrees = Vector3(-20, 168, 0)
	_sun.light_color = Color("#FFD9A8")
	_sun.light_energy = 3.2
	_sun.light_cull_mask = LAYER_INSIDE
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# 34 m: camera sta la ~z=+9 si soarele vine de la z negativ, deci cascada
	# trebuie sa prinda si peretele din fund (z=-8) cu buiandrugul — altfel
	# lumina ar trece prin perete si pata de pe podea n-ar avea forma usii.
	_sun.directional_shadow_max_distance = 34.0
	_sun.shadow_blur = 1.2
	_sun.shadow_normal_bias = 0.08
	_sun.shadow_bias = 0.02
	world.add_child(_sun)

	var outside := DirectionalLight3D.new()
	outside.name = "SunOutside"
	outside.rotation_degrees = Vector3(-38, 20, 0)
	outside.light_color = Color("#FFF1DC")
	outside.light_energy = 0.62
	outside.light_cull_mask = LAYER_OUTSIDE
	outside.shadow_enabled = false
	world.add_child(outside)

	# Lumina de PREZENTARE, doar pe masina (stratul 4): soarele bate din spate,
	# deci botul — exact ce priveste camera — ramanea in umbra. Macheta are
	# masina luminata din fata. Pe stratul ei, ca peretii sa nu se aprinda.
	var key := DirectionalLight3D.new()
	key.name = "CarKey"
	key.rotation_degrees = Vector3(-32, -28, 0)
	key.light_color = Color("#FFF0DE")
	key.light_energy = 0.95
	key.light_cull_mask = LAYER_CAR
	key.shadow_enabled = false
	world.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-28, 12, 0)
	fill.light_color = Color("#FFE6CC")
	fill.light_energy = 0.36
	fill.light_cull_mask = LAYER_INSIDE
	fill.shadow_enabled = false
	world.add_child(fill)

	var env := Environment.new()
	# Cerul se vede doar prin usa. Procedural: gradient fara textura.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4C8FD6")
	sky_mat.sky_horizon_color = Color("#B9D6EC")
	sky_mat.sky_energy_multiplier = 1.0
	sky_mat.ground_horizon_color = Color("#CFE4F2")
	sky_mat.ground_bottom_color = Color("#7E9A6A")
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Ambientul se tine pe CULOARE, nu din cer: cerul albastru ar fi racit tot
	# interiorul (style_bible §5, aceeasi capcana ca in preview-urile Blender).
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E9D9C6")
	env.ambient_light_energy = 0.3
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# Ceata de ADANCIME: incepe dupa atelier (camera e la ~9 m de usa), deci
	# interiorul ramane curat si doar pinii si muntii primesc aerul albastrui.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#A9C6DE")
	env.fog_density = 0.85
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 320.0
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.0
	# Glow: doar ce trece de 1.0 in HDR (cerul si iarba in soare, vazute prin
	# usa) se revarsa peste rama — „usa luminoasa" din macheta.
	env.glow_enabled = true
	env.glow_intensity = 0.28
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	var cam_env := WorldEnvironment.new()
	cam_env.environment = env
	world.add_child(cam_env)


# --------------------------------------------------------------- atelierul

## [piesa, pozitie, rotatie Y in grade]. Piesele care lipsesc se sar (kitul v2
## poate veni dupa cod), cu avertisment.
##
## Compozitia urmeaza macheta: perete STANG incarcat (raft, dulapul rosu,
## canistre, anvelope), usa luminoasa in mijloc cu afisul in stanga ei, dreapta
## mai aerisita (raft de anvelope, lazi). Asimetria tine cadrul viu.
const ATELIER_PROPS := [
	# Cutia coboara 0.30 m: exportul o „aseaza pe baza", deci fata de sus a
	# podelei (placa de 0.30 m) iesea la y=+0.30 si TOT ce statea la y=0 era
	# ingropat in beton — placa turnanta de 0.22 m disparea cu totul, iar
	# bancul si butoaiele stateau infipte 30 cm. Masurat in GLB: min y 0,
	# placa podelei -0.30..0 in Blender.
	["garage_bay", Vector3(0, -FLOOR_LIFT, 0), 0.0],
	["garage_door", Vector3(0, 5.3 - FLOOR_LIFT, -7.9), 0.0],
	["garage_door_frame", Vector3(0, 0, -8.0), 0.0],
	# stanga: raftul inalt pe fund, dulapul rosu in fata lui
	["garage_shelving", Vector3(-7.9, 0, -7.35), 0.0],
	["garage_shelving", Vector3(-9.45, 0, -4.6), 90.0],
	["garage_tool_chest", Vector3(-7.1, 0, -2.2), 62.0],
	["garage_jerrycan", Vector3(-5.7, 0, -4.3), 18.0],
	["garage_jerrycan", Vector3(-5.25, 0, -4.05), -14.0],
	["garage_tire_stack", Vector3(-8.6, 0, -0.2), 0.0],
	["garage_barrel", Vector3(-4.6, 0, -6.9), 0.0],
	# dreapta
	["garage_tire_rack", Vector3(6.6, 0, -7.45), 0.0],
	["garage_workbench_wall", Vector3(6.6, 1.35, -7.84), 0.0],
	["garage_bench", Vector3(9.25, 0, -3.4), -90.0],
	["garage_crate", Vector3(4.6, 0, -6.6), 18.0],
	["garage_crate", Vector3(8.8, 0, -0.8), -9.0],
	["garage_crate", Vector3(8.75, 0.7, -0.6), 14.0],
	["garage_barrel", Vector3(8.9, 0, -6.4), 0.0],
	["garage_toolbox", Vector3(9.1, 0, 1.6), -90.0],
]

## Becurile de tavan: [pozitia lampii (prinderea de tavan)]. Fiecare primeste
## si un OmniLight cald, fara umbre, putin sub abajur.
const LAMPS := [Vector3(-5.2, 7.0, -3.4), Vector3(5.2, 7.0, -3.4),
	Vector3(-5.2, 7.0, 2.6), Vector3(5.2, 7.0, 2.6)]


func _build_atelier(world: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "Atelier"
	world.add_child(holder)
	for entry in ATELIER_PROPS:
		var node := _instance_piece(entry[0])
		if node == null:
			continue
		holder.add_child(node)
		node.position = entry[1]
		node.rotation.y = deg_to_rad(entry[2])
		# Acelasi material de clasa ca restul lumii: atlas + AO din vertex
		# colors. Tot kitul costa UN material.
		Palette.apply_world_material(node)

	for at in LAMPS:
		var lamp := _instance_piece("garage_ceiling_lamp")
		if lamp != null:
			holder.add_child(lamp)
			lamp.position = at
			Palette.apply_world_material(lamp)
			_light_up_glow(lamp)
		var bulb := OmniLight3D.new()
		bulb.position = at + Vector3(0, -1.6, 0)
		bulb.light_color = Color("#FFD29A")
		bulb.light_energy = 1.4
		bulb.omni_range = 7.5
		bulb.omni_attenuation = 1.6
		bulb.light_cull_mask = LAYER_INSIDE
		bulb.shadow_enabled = false
		holder.add_child(bulb)

	_build_poster(holder)


func _instance_piece(piece: String) -> Node3D:
	var path: String = ATELIER % piece
	if not ResourceLoader.exists(path):
		push_warning("CarPreview: lipseste piesa de atelier '%s'" % piece)
		return null
	var scene := load(path) as PackedScene
	return scene.instantiate() as Node3D if scene != null else null


## Abajurul are fata interioara intr-un mesh numit `Glow` (contractul kitului
## v2): primeste un material emisiv cald, ca becul sa para aprins.
func _light_up_glow(lamp: Node3D) -> void:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.9, 0.7) * 2.2
	for node in lamp.find_children("Glow*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = glow


## Afisul de pe peretele din fund, in stanga usii: o captura din jocul nostru
## (nu o imagine de stoc — #714 cere proveniență pentru tot ce e imagine).
func _build_poster(holder: Node3D) -> void:
	var at := Vector3(-6.1, 2.15, -7.82)
	var frame := _instance_piece("garage_poster_frame")
	if frame != null:
		holder.add_child(frame)
		frame.position = at
		Palette.apply_world_material(frame)
	if not ResourceLoader.exists(POSTER_PATH):
		return
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.24, 1.44)
	quad.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(POSTER_PATH)
	mat.roughness = 0.85
	quad.material_override = mat
	quad.position = at + Vector3(0, 0.8, 0.03)
	holder.add_child(quad)


# ---------------------------------------------------------- lumea de afara

## Ce se vede prin usa: iarba, o sosea care pleaca din prag si coteste, doua
## plaje de pini si munti in ceata. Totul pe stratul 2 (soarele de afara).
##
## Geometria e calculata din camera: privind prin usa (golul de 6 x 5 m de la
## z=-8), jumatatea de jos a golului arata solul pana la ~z=-30, banda din
## mijloc pinii (z -18..-70), iar partea de sus cerul si muntii (z -200..-320).
## Nimic de aici nu se vede altfel decat prin usa, deci nu are rost mai mult.
func _build_exterior(world: Node3D) -> void:
	var out := Node3D.new()
	out.name = "Exterior"
	world.add_child(out)

	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("#5A8A34")
	grass.roughness = 1.0
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 700)
	ground.mesh = plane
	ground.material_override = grass
	# Sub podeaua atelierului (y=0) si incepand dincolo de peretele din fund,
	# ca sa nu iasa iarba prin beton.
	ground.position = Vector3(0, -0.06, -8.3 - 350.0)
	out.add_child(ground)

	out.add_child(_road_mesh())

	# Pinii: doua plaje, cu un gol pe unde trece soseaua. Determinist (seed fix),
	# ca fiecare deschidere a garajului sa arate la fel.
	var pines: PackedScene = _first_existing([
		"res://assets/models/trees/alpine_pines.glb",
		"res://assets/models/baikal/trees/pine_siberian_a.glb"])
	if pines != null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7341
		# Doua siruri: aproape de sosea (se vad prin usa, la 3-9 m de margine)
		# si o padure larga in spate, care inchide orizontul.
		for i in 110:
			var near := i < 50
			var z := rng.randf_range(-16.0, -60.0) if near else rng.randf_range(-45.0, -140.0)
			var side := -1.0 if i % 2 == 0 else 1.0
			# soseaua coteste spre stanga cu adancimea: golul o urmareste
			var road_x := _road_x(z)
			var x := road_x + side * (rng.randf_range(4.5, 12.0) if near
				else rng.randf_range(4.0, 60.0))
			var tree := pines.instantiate() as Node3D
			out.add_child(tree)
			_keep_one_variant(tree, rng)
			tree.position = Vector3(x, -0.05, z)
			tree.rotation.y = rng.randf_range(0.0, TAU)
			tree.scale = Vector3.ONE * rng.randf_range(0.75, 1.2)
			Palette.apply_world_material(tree)

	var peak: PackedScene = _first_existing(["res://assets/models/rocks/mountain_peak.glb"])
	if peak != null:
		var spots := [Vector3(-120, 0, -260), Vector3(-30, 0, -300),
			Vector3(70, 0, -280), Vector3(160, 0, -250)]
		var sizes := [1.0, 1.35, 1.1, 0.9]
		for i in spots.size():
			var m := peak.instantiate() as Node3D
			out.add_child(m)
			m.position = spots[i]
			m.rotation.y = float(i) * 1.7
			m.scale = Vector3.ONE * float(sizes[i]) * _peak_scale(m)
			Palette.apply_world_material(m)

	_set_layer(out, LAYER_OUTSIDE)


## `alpine_pines.glb` tine patru pini (Trunk_X + Pine_X, X = A..D) suprapusi in
## origine — kitul de pista alege unul. Lasati toti, ieseau o tufa uriasa si
## neagra in fiecare punct.
func _keep_one_variant(tree: Node3D, rng: RandomNumberGenerator) -> void:
	var letters := ["A", "B", "C", "D"]
	var keep: String = letters[rng.randi_range(0, letters.size() - 1)]
	for child in tree.get_children():
		var name_s := String(child.name)
		var suffix := name_s.substr(name_s.length() - 1)
		if suffix in letters and child is Node3D:
			(child as Node3D).visible = suffix == keep


## Muntele din kit are marimea lui; aici vrem ~90 m inaltime la scara 1.
func _peak_scale(m: Node3D) -> float:
	var h := _aabb_of(m).size.y
	return 90.0 / h if h > 0.01 else 1.0


## Soseaua: pleaca drept din prag si coteste lin spre stanga.
func _road_x(z: float) -> float:
	var t := clampf((-z - 14.0) / 60.0, 0.0, 1.0)
	return -14.0 * t * t


func _road_mesh() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 2.6
	var steps := 24
	for i in steps:
		var z0 := -8.25 - float(i) * 5.0
		var z1 := z0 - 5.0
		var x0 := _road_x(z0)
		var x1 := _road_x(z1)
		var a := Vector3(x0 - half, -0.03, z0)
		var b := Vector3(x0 + half, -0.03, z0)
		var c := Vector3(x1 + half, -0.03, z1)
		var d := Vector3(x1 - half, -0.03, z1)
		for v in [a, b, c, a, c, d]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var road := MeshInstance3D.new()
	road.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	# Drum de tara cald, nu asfalt: prin usa, un gri ar fi citit ca o gaura.
	mat.albedo_color = Color("#A8A096")
	mat.roughness = 1.0
	# Banda e construita cu triunghiuri in sens trigonometric privite de sus,
	# adica spatele in Godot; fara cull, n-o mai intoarcem.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road.material_override = mat
	return road


func _first_existing(paths: Array) -> PackedScene:
	for p in paths:
		if ResourceLoader.exists(p):
			return load(p) as PackedScene
	return null


func _set_layer(root: Node, layer: int) -> void:
	for node in root.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = layer
	var vi := root as VisualInstance3D
	if vi != null:
		vi.layers = layer


func _aabb_of(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var b := mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


# ------------------------------------------------------------- raza de soare

## Felii paralele cu ecranul intre usa si podium, fiecare decupata la sectiunea
## razei la adancimea ei: la z, raza care intra pe sub buiandrug (y=5, z=-8)
## a coborat cu (z+8)·tan(elev). Usa are 6 m, deci si felia.
func _build_light_shaft(world: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "LightShaft"
	world.add_child(holder)
	var dir := -_sun.global_transform.basis.z  # incotro merge lumina
	if dir.y >= -0.01 or dir.z <= 0.01:
		return
	var drop_per_z := -dir.y / dir.z        # cat coboara raza pe metru de z
	var drift_per_z := dir.x / dir.z        # cat aluneca lateral
	var mat := ShaderMaterial.new()
	mat.shader = SHAFT_SHADER
	mat.set_shader_parameter("tint", Color("#FFD9A8"))
	mat.set_shader_parameter("strength", 0.045)
	var slices := 9
	for i in slices:
		var z := lerpf(-7.6, 3.0, float(i) / float(slices - 1))
		var top := 5.0 - (z + 8.0) * drop_per_z
		if top < 0.4:
			continue
		var quad := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = Vector2(6.4, top)
		quad.mesh = mesh
		quad.material_override = mat
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.position = Vector3((z + 8.0) * drift_per_z, top * 0.5, z)
		holder.add_child(quad)


# ----------------------------------------------------------------- podiumul

## Podiumul: placa turnanta din kit (raza 1 m, scalata pe x/z), sau un disc de
## rezerva. Atarna de pivot, deci se roteste cu masina — ca o placa reala.
func _build_podium() -> void:
	var path := ATELIER % "garage_turntable"
	if ResourceLoader.exists(path):
		_podium = (load(path) as PackedScene).instantiate() as Node3D
		_podium.scale = Vector3(PODIUM_R, 1.0, PODIUM_R)
		Palette.apply_world_material(_podium)
	else:
		var disc := CylinderMesh.new()
		disc.top_radius = PODIUM_R
		disc.bottom_radius = PODIUM_R + 0.2
		disc.height = PODIUM_H
		# Primitiva creata in cod: segmentele se seteaza EXPLICIT (CLAUDE.md).
		disc.radial_segments = 40
		disc.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = disc
		mi.position.y = PODIUM_H * 0.5
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Palette.color(Palette.CONCRETE).darkened(0.25)
		mat.roughness = 0.95
		mi.material_override = mat
		_podium = Node3D.new()
		_podium.add_child(mi)
	_podium.name = "Podium"
	_pivot.add_child(_podium)

	# Locasul din podea: un inel inchis, fix (nu se roteste), putin mai lat
	# decat placa. Placa si podeaua sunt amandoua gri — fara locas, la 19° de
	# coborare placa se pierdea in beton si masina parea pusa direct pe jos.
	var recess := CylinderMesh.new()
	recess.top_radius = PODIUM_R + 0.32
	recess.bottom_radius = PODIUM_R + 0.32
	recess.height = 0.02
	recess.radial_segments = 48
	recess.rings = 1
	var pit := MeshInstance3D.new()
	pit.name = "PodiumRecess"
	pit.mesh = recess
	pit.position.y = 0.01
	var pit_mat := StandardMaterial3D.new()
	pit_mat.albedo_color = Palette.color(Palette.ASPHALT).darkened(0.35)
	pit_mat.roughness = 1.0
	pit.material_override = pit_mat
	_pivot.get_parent().add_child(pit)

	# Podeaua de sub camera. Cutia atelierului se termina la z=+6 (n-are perete
	# in fata, ca sa incapa camera), iar dincolo se vedea iarba de afara sub
	# cartonase. O placa de aceeasi culoare continua betonul pana sub camera.
	var apron := MeshInstance3D.new()
	apron.name = "FloorApron"
	var slab := BoxMesh.new()
	slab.size = Vector3(20.0, 0.3, 14.0)
	apron.mesh = slab
	apron.position = Vector3(0, -0.15 - 0.001, 6.0 + 7.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Palette.color(Palette.ASPHALT_EDGE)
	floor_mat.roughness = 1.0
	apron.material_override = floor_mat
	_pivot.get_parent().add_child(apron)


# ----------------------------------------------------------------- masina

## Asaza o masina in vitrina. Se poate chema oricat de des — modelul vechi se
## arunca intai. `driver`: skinul ales in garaj; null = soferul implicit.
func show_car(data: CarData, driver: PackedScene = null) -> void:
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null
	if data == null:
		return

	_data = data
	_model_root = Node3D.new()
	_model_root.name = "Car"
	_pivot.add_child(_model_root)
	_model_scale = model_scale_for(data)
	_model_root.scale = Vector3.ONE * _model_scale
	_model_root.position.y = PODIUM_H

	if data.model != null:
		var model := data.model.instantiate() as Node3D
		model.scale = Vector3.ONE * data.model_scale
		model.rotation.y = deg_to_rad(data.model_rotation_deg)
		_model_root.add_child(model)
		if data.palette_model:
			Palette.apply_world_material(model)
		var figure_scene := driver if driver != null else GameState.driver_model(0)
		if data.open_cockpit and figure_scene != null:
			_seat_driver(data, figure_scene)
	else:
		# CarData fara model: cutia de rezerva, ca vitrina sa nu fie goala.
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(data.body_width, 1.2, data.body_length)
		box.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = data.color
		box.mesh.surface_set_material(0, mat)
		box.position.y = 0.6
		_model_root.add_child(box)
	_set_layer(_model_root, LAYER_INSIDE | LAYER_CAR)


## Figurina soferului, la cota scaunului din CarData. FRATE cu modelul, nu
## copil: `driver_seat` e in spatiul MASINII (fata = -Z), nu al modelului rotit.
func _seat_driver(data: CarData, scene: PackedScene) -> void:
	var figure := scene.instantiate() as Node3D
	_model_root.add_child(figure)
	figure.position = data.driver_seat
	Palette.apply_world_material(figure)


## Raza gabaritului vazut din trei-sferturi (diagonala lungime-latime / 2),
## plus marja pentru rollbar, scaune si figurina.
static func car_radius(data: CarData) -> float:
	return sqrt(data.body_length * data.body_length
		+ data.body_width * data.body_width) * 0.5 * FRAME_MARGIN


## Scara la care masina umple cercul de referinta.
static func model_scale_for(data: CarData) -> float:
	return clampf(REF_RADIUS / car_radius(data), MODEL_SCALE_MIN, MODEL_SCALE_MAX)


func model_scale() -> float:
	return _model_scale


## Camera, fixa: departata cat sa incapa cercul de referinta in `focus_rect`,
## apoi deplasata lateral/vertical (h/v_offset) ca centrul cercului sa cada in
## centrul dreptunghiului. Deplasarea e o translatie a camerei, nu o lentila
## descentrata, dar pe cativa metri perspectiva nu se schimba vizibil.
func _frame_camera() -> void:
	if _camera == null or _viewport == null:
		return
	var pitch := deg_to_rad(CAM_PITCH_DEG)
	var aspect := float(_viewport.size.x) / float(_viewport.size.y)
	var v_half := tan(deg_to_rad(_camera.fov) * 0.5)
	var h_half := v_half * aspect
	var fw := maxf(focus_rect.size.x, 0.05) * FOCUS_FILL
	var fh := maxf(focus_rect.size.y, 0.05) * FOCUS_FILL
	var dist := maxf(REF_RADIUS / (fh * v_half), REF_RADIUS / (fw * h_half))
	# Tinta: putin deasupra fetei podiumului, ca sub masina sa ramana placa.
	var look_at := Vector3(0, PODIUM_H + REF_RADIUS * 0.28, 0)
	_camera.position = look_at + Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist)
	_camera.look_at(look_at, Vector3.UP)
	var c := focus_rect.get_center()
	var ndc := Vector2((c.x - 0.5) * 2.0, (0.5 - c.y) * 2.0)
	_camera.h_offset = -ndc.x * dist * h_half
	_camera.v_offset = -ndc.y * dist * v_half


## Vitrina si-a schimbat forma: viewportul ia noua proportie (cu latura mare
## plafonata la VIEW_MAX) si incadrarea se reface pe ea.
func _on_resized() -> void:
	var box := size
	if box.x < 1.0 or box.y < 1.0:
		return
	var scale_down := minf(1.0, VIEW_MAX / maxf(box.x, box.y))
	_viewport.size = Vector2i(
		maxi(1, int(box.x * scale_down)), maxi(1, int(box.y * scale_down)))
	_frame_camera()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_yaw += deg_to_rad(SPIN_SPEED_DEG) * delta
	_pivot.rotation.y = _yaw


## Repune unghiul de start — chemat cand se deschide garajul.
func reset_spin() -> void:
	_yaw = deg_to_rad(START_YAW_DEG)
	_pivot.rotation.y = _yaw
