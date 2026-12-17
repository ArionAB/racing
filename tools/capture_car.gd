extends Node3D
## CaptureCar — masini din garaj puse una langa alta pe un sol neutru si pozate
## din cateva unghiuri fixe, pentru comparatia unui model nou cu cel vechi.
## Ruleaza CU FEREASTRA (randarea nu merge headless):
##
##   Godot --path . --resolution 1600x900 res://tools/CaptureCar.tscn -- \
##       --cars=taxi,muscle --out=C:/cale/prefix [--no-driver]
##
## `--cars` sunt nume de fisiere din scenes/cars/data/ (fara .tres), deci merge
## si pe o resursa care nu e in GameState.CAR_DATA. Modelul se construieste ca
## in vitrina garajului (CarPreview.show_car): materialul de paleta doar pe
## `palette_model`, figurina implicita la `driver_seat`. Fara fizica.
## Scrie <prefix>_<vedere>.png: front, rear, side, chase, top.

const SPACING := 3.4

var _cars: Array[Node3D] = []


func _ready() -> void:
	var names := PackedStringArray(["taxi"])
	var out := "user://capture_car"
	var with_driver := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cars="):
			names = a.trim_prefix("--cars=").split(",", false)
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a == "--no-driver":
			with_driver = false
	_build_stage()
	var x0 := -SPACING * float(names.size() - 1) * 0.5
	for i in names.size():
		var data := load("res://scenes/cars/data/%s.tres" % names[i]) as CarData
		if data == null:
			push_error("capture_car: nu gasesc %s.tres" % names[i])
			get_tree().quit(1)
			return
		var root := Node3D.new()
		root.position.x = x0 + SPACING * float(i)
		add_child(root)
		var model := Car.build_model(data)
		root.add_child(model)
		if data.palette_model:
			Palette.apply_world_material(model)
		var lights := CarLights.new()
		root.add_child(lights)
		var figure_scene := GameState.driver_model(0)
		if with_driver and data.open_cockpit and figure_scene != null:
			var figure := figure_scene.instantiate() as Node3D
			root.add_child(figure)
			figure.position = data.driver_seat
			Palette.apply_world_material(figure)
		_cars.append(root)
	var cam := Camera3D.new()
	cam.fov = 32.0
	add_child(cam)
	cam.make_current()
	var span := SPACING * float(names.size() - 1)
	var d := 6.2 + span * 0.75
	# Masinile privesc spre -Z (fata jocului). Vederile: nume -> (ochi, tinta).
	var views := {
		"front": [Vector3(d * 0.45, 2.6, -d), Vector3(0, 0.7, 0)],
		"rear": [Vector3(-d * 0.45, 2.6, d), Vector3(0, 0.7, 0)],
		"side": [Vector3(d * 1.15, 1.3, 0.0), Vector3(0, 0.7, 0)],
		"chase": [Vector3(0, 4.6, d * 1.2), Vector3(0, 0.6, -1.5)],
		"top": [Vector3(0.01, d * 1.5, 0.0), Vector3(0, 0, 0)],
	}
	for _i in 6:
		await get_tree().process_frame
	for view_name: String in views:
		var eye: Vector3 = views[view_name][0]
		var target: Vector3 = views[view_name][1]
		cam.look_at_from_position(eye, target, Vector3.UP if view_name != "top" else Vector3.FORWARD)
		for _i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := "%s_%s.png" % [out, view_name]
		img.save_png(path)
		print("capture_car: %s" % path)
	get_tree().quit()


func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.70, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.90)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.35, 0.37)
	mat.roughness = 0.95
	ground.material_override = mat
	add_child(ground)
