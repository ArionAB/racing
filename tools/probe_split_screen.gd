extends Node
## Garda ecranului impartit (split-screen, pasul 3): doi oameni, doua jumatati,
## SUS / JOS.
##
## Contractele:
##   A. UN OM = CA INAINTE: fara locuri si fara `--splitscreen`, cursa nu are niciun
##      `SplitScreen`; fereastra isi deseneaza singura lumea, HUD-ul e intreg.
##   B. DOUA VEDERI, O SINGURA LUME: doua `SubViewport`-uri pe lumea ferestrei
##      (nu pe o copie), una deasupra celeilalte; fereastra nu mai deseneaza 3D
##      (altfel scena s-ar desena de trei ori); camera omului 1 ramane „camera
##      curenta" a ferestrei (de ea asculta sunetul), iar jumatatea de sus o
##      copiaza.
##   C. FIECARE CAMERA ISI URMEAZA MASINA: cand pleaca doar omul 2, camera lui
##      pleaca dupa el, iar a omului 1 ramane cu omul 1; o zona de camera
##      (caverna, tunel) coboara doar camera omului care e in ea.
##   D. FIECARE HUD E AL OMULUI LUI: viteza, ceasul de OFF ROAD si WRONG WAY ale
##      omului 2 apar jos, nu sus; HUD-ul ferestrei tine doar ce e al cursei.
##   E. HIT-STOP-UL E STINS: inghetarea timpului la izbitura ar opri si jocul
##      celuilalt om.
##   F. PODIUMUL E PE TOT ECRANUL: la rezultate impartirea dispare si fereastra
##      isi deseneaza iar lumea.
##
## Rulare:
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeSplitScreen.tscn
##   ... -- --sabotaj=solo       (proba `--splitscreen` ramasa aprinsa: pica A)
##   ... -- --sabotaj=lume       (jumatatea de jos pe o lume proprie: pica B)
##   ... -- --sabotaj=fereastra  (fereastra deseneaza si ea lumea: pica B)
##   ... -- --sabotaj=camera     (camera omului 2 il urmareste pe omul 1: pica C)
##   ... -- --sabotaj=zona       (zona de camera o stie doar pe a omului 1: pica C)
##   ... -- --sabotaj=hud        (ce e al omului 2 merge pe HUD-ul omului 1: pica D)
##   ... -- --sabotaj=hitstop    (hit-stop-ul ramane aprins: pica E)
##   ... -- --sabotaj=podium     (impartirea ramane si la rezultate: pica F)

const SABOTAGES: Array[String] = ["solo", "lume", "fereastra", "camera", "zona",
	"hud", "hitstop", "podium"]

var _failed := false
var _sabotage := ""
## Masuratoare facuta la SFARSITUL cadrului (sonda proceseaza ultima), dupa ce
## camerele s-au mutat si copia s-a facut: exact ce ajunge la desen.
var _late: Callable


func _process(_delta: float) -> void:
	if _late.is_valid():
		_late.call()
		_late = Callable()


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _key(code: Key, pressed: bool, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.location = location
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _rest() -> void:
	for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_R, KEY_UP, KEY_DOWN, KEY_LEFT,
			KEY_RIGHT, KEY_BACKSPACE]:
		_key(k, false)
	GameState.reset_touch()


func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await get_tree().physics_frame


## Repune `car` pe axul traseului, la `meters` de linia de start (camera lui sare
## cu el, ca la orice repunere).
func _send_ahead(race: Node, car: Car, meters: float) -> void:
	var route: TrackRoute = race.track.route_at(0)
	var index := 0
	while index < route.baked.size() - 1 and route.dists[index] < meters:
		index += 1
	car.last_safe_route = 0
	car.last_safe_index = index
	car.set("_respawn_cooldown", 0.0)
	car.respawn(0.0)


func _start_race() -> Node:
	var race := (load("res://scenes/race/Race.tscn") as PackedScene).instantiate()
	add_child(race)
	var guard := 0
	while (race.get("player") == null or race.state != race.State.RUNNING) and guard < 3000:
		await get_tree().process_frame
		guard += 1
	_check(race.state == race.State.RUNNING, "cursa a pornit (dupa %d cadre)" % guard)
	return race


func _drop_race(race: Node) -> void:
	race.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 5000
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sabotaj="):
			_sabotage = arg.trim_prefix("--sabotaj=")
	print("")
	print("=== Ecranul impartit ===")
	if _sabotage != "":
		if not _sabotage in SABOTAGES:
			print("sabotaj necunoscut: %s (stiu: %s)" % [_sabotage, ", ".join(SABOTAGES)])
			get_tree().quit(2)
			return
		print("SABOTAJ: %s" % _sabotage)
	await get_tree().process_frame
	await get_tree().physics_frame
	var laps0 := GameState.total_laps
	var ai0 := GameState.ai_count
	GameState.total_laps = 1
	GameState.human_seats.clear()
	GameState.debug_split = ""
	_rest()

	await _check_solo()
	_rest()
	await _check_split()

	GameState.human_seats.clear()
	GameState.debug_split = ""
	GameState.total_laps = laps0
	GameState.ai_count = ai0
	_rest()
	print("")
	print("VERDICT: %s" % ("PROBLEMA" if _failed else "OK"))
	get_tree().quit(1 if _failed else 0)


func _check_solo() -> void:
	print("-- A. un om = ca inainte")
	if _sabotage == "solo":
		GameState.debug_split = "keys"
	GameState.ai_count = 5
	var race := await _start_race()
	if race.state != race.State.RUNNING:
		return
	var window := get_viewport()
	_check((race.humans as Array).size() == 1, "un singur om (%d)" % (race.humans as Array).size())
	_check(race.get("split") == null and race.find_child("SplitScreen", true, false) == null,
		"niciun ecran impartit")
	_check(not window.disable_3d, "fereastra isi deseneaza singura lumea")
	var hud: RaceHUD = race.hud
	_check(hud.role == RaceHUD.Role.FULL and hud.drivers.is_empty(),
		"HUD-ul e intreg, fara HUD-uri de sofer")
	var cam: Camera3D = (race.camera as ChaseCamera).lens()
	_check(window.get_camera_3d() == cam, "camera ferestrei e camera jucatorului")
	_check(is_equal_approx((race.camera as ChaseCamera).view_fov_scale, 1.0),
		"unghiul camerei e cel de pe ecranul intreg")
	_check((race.impact_feel.hitstop_min_strength as float) < 1000.0,
		"hit-stop-ul ramane aprins cu un om (prag %.1f)" % race.impact_feel.hitstop_min_strength)
	GameState.debug_split = ""
	await _drop_race(race)


func _check_split() -> void:
	print("-- B. doua vederi, o singura lume")
	var car_a := GameState.selected_car
	var car_b := (car_a + 1) % GameState.CAR_DATA.size()
	GameState.human_seats = [
		HumanSeat.on_keys(car_a, 0, PlayerController.KEYS_P1),
		HumanSeat.on_keys(car_b, 1, PlayerController.KEYS_P2)]
	# Fara adversari: masinile din spatele grilei i-ar imbranci pe oamenii care
	# stau pe loc, iar aici se masoara cine se misca.
	GameState.ai_count = 0
	var race := await _start_race()
	if race.state != race.State.RUNNING:
		return
	var window := get_viewport()
	var humans: Array = race.humans
	var split: SplitScreen = race.get("split")
	_check(humans.size() == 2 and split != null, "doi oameni si un ecran impartit")
	if humans.size() != 2 or split == null:
		return
	var a: Car = humans[0]
	var b: Car = humans[1]
	var views: Dictionary = race.get("_views")
	var view_b: RaceView = views.get(b)
	var hud: RaceHUD = race.hud
	if _sabotage == "lume":
		split.viewports[1].own_world_3d = true
	if _sabotage == "fereastra":
		window.disable_3d = false
	if _sabotage == "camera":
		view_b.camera.target = a
	if _sabotage == "hud":
		view_b.hud = hud.drivers[0]
	if _sabotage == "hitstop":
		race.impact_feel.hitstop_min_strength = 9.0
	if _sabotage == "podium":
		race.set("split", null)
	await _wait(0.2)

	_check(split.viewports.size() == 2, "doua vederi (%d)" % split.viewports.size())
	var world := window.find_world_3d()
	_check(split.viewports[0].find_world_3d() == world
		and split.viewports[1].find_world_3d() == world,
		"amandoua deseneaza lumea ferestrei, nu o copie")
	_check(window.disable_3d, "fereastra nu mai deseneaza 3D (scena nu se deseneaza de trei ori)")
	var top := split.get_node("Half1") as Control
	var bottom := split.get_node("Half2") as Control
	var top_rect := top.get_global_rect()
	var bottom_rect := bottom.get_global_rect()
	_check(top_rect.end.y <= bottom_rect.position.y + 0.5
		and is_equal_approx(top_rect.size.x, bottom_rect.size.x)
		and absf(top_rect.size.y - bottom_rect.size.y) < 1.0,
		"omul 1 sus, omul 2 jos, jumatati egale (%s / %s)" % [top_rect, bottom_rect])
	# Pixelii vederii = pixelii jumatatii de fereastra (fara fereastra, sonda
	# ruleaza pe una de 64 x 64, deci se compara cu ea, nu cu o cifra).
	var px: Vector2i = split.viewports[0].size
	var whole: Vector2i = window.size
	_check(px == split.viewports[1].size and px.x == whole.x
		and absi(px.y * 2 - whole.y) <= 8,
		"fiecare vedere are pixelii jumatatii ei (%s din fereastra %s)" % [px, whole])
	var lens_a: Camera3D = (race.camera as ChaseCamera).lens()
	_check(window.get_camera_3d() == lens_a,
		"camera omului 1 ramane camera curenta a ferestrei (urechea jocului)")
	var mirror := split.viewports[0].get_camera_3d()
	var gap := [INF, INF]
	_late = func() -> void:
		gap[0] = mirror.global_position.distance_to(lens_a.global_position)
		gap[1] = absf(mirror.fov - lens_a.fov)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(mirror != null and mirror != lens_a and gap[0] < 0.001 and gap[1] < 0.001,
		"jumatatea de sus copiaza camera omului 1 (abatere %.4f m, %.4f grade)" % [gap[0], gap[1]])
	var lens_b := split.viewports[1].get_camera_3d()
	_check(view_b != null and lens_b != null and lens_b == view_b.camera.lens(),
		"jumatatea de jos are camera omului 2")
	_check(a.has_view and b.has_view, "amandoi oamenii au vedere (`has_view`)")
	_check(is_equal_approx((race.camera as ChaseCamera).view_fov_scale, SplitScreen.FOV_SCALE)
		and is_equal_approx(view_b.camera.view_fov_scale, SplitScreen.FOV_SCALE),
		"unghiul ambelor camere e strans pentru jumatatea lata")

	print("-- C. fiecare camera isi urmeaza masina")
	# Omul 2 e repus la 80 m mai in fata si lasat sa ruleze. Nu „tine gazul si
	# pleaca": pe pista de proba un bolovan mobil traverseaza linia de start,
	# deci plecatul de pe grila tine de noroc.
	_send_ahead(race, b, 80.0)
	await _wait(0.5)
	var apart := a.global_position.distance_to(b.global_position)
	var cam_a_to_a := lens_a.global_position.distance_to(a.global_position)
	var cam_b_to_b := lens_b.global_position.distance_to(b.global_position)
	_check(apart > 40.0, "omul 2 e departe, omul 1 a ramas (%.1f m intre ei)" % apart)
	# Camera sta IN SPATELE masinii ei, deci intre cei doi: se judeca dupa
	# distanta pana la masina urmarita, nu dupa „care e mai aproape".
	_check(cam_b_to_b < 30.0, "camera de jos a plecat cu omul 2 (%.1f m de el)" % cam_b_to_b)
	_check(cam_a_to_a < 30.0 and lens_a.global_position.distance_to(b.global_position) > 30.0,
		"camera de sus a ramas cu omul 1 (%.1f m de el)" % cam_a_to_a)

	# Vitezometrele se citesc acum, cu omul 2 inca in miscare (contractul D).
	var speed_a := int((hud.drivers[0].get("_speed_label") as Label).text)
	var speed_b := int((hud.drivers[1].get("_speed_label") as Label).text)
	var real_b := b.horizontal_speed() * 3.6
	await _wait(1.5)
	# O zona de camera intinsa pe traseu exact in jurul omului 2.
	var route_b: TrackRoute = race.track.route_at(b.route)
	var frac_b := route_b.frac_at(b.road_index)
	var zone := CameraZone.new()
	zone.frac_from = maxf(frac_b - 0.004, 0.0)
	zone.frac_to = frac_b + 0.02
	race.track.add_child(zone)
	if _sabotage == "zona":
		view_b.camera.remove_from_group(ChaseCamera.GROUP)
	await _wait(0.2)
	var owner_a := int((race.camera as ChaseCamera).get("_zone_owner"))
	var owner_b := int(view_b.camera.get("_zone_owner"))
	_check(owner_b == zone.get_instance_id() and owner_a == 0,
		"zona de camera din jurul omului 2 coboara doar camera lui (omul 1 la fractia %.3f, omul 2 la %.3f)" % [
			(race.track.route_at(a.route) as TrackRoute).frac_at(a.road_index), frac_b])
	zone.queue_free()

	print("-- D. fiecare HUD e al omului lui")
	_check(hud.role == RaceHUD.Role.GLOBAL and hud.drivers.size() == 2
		and hud.drivers[0].role == RaceHUD.Role.DRIVER
		and hud.drivers[1].role == RaceHUD.Role.DRIVER,
		"un HUD al ferestrei si doua de sofer")
	_check(hud.drivers[0].get_viewport() == split.viewports[0]
		and hud.drivers[1].get_viewport() == split.viewports[1],
		"HUD-urile de sofer stau fiecare in jumatatea lui")
	_check(speed_b > 12 and absf(float(speed_b) - real_b) < 12.0 and speed_a < 8,
		"vitezometrul de jos arata viteza omului 2 (sus %d, jos %d, omul 2 are %.0f km/h)" % [
			speed_a, speed_b, real_b])
	race.call("_set_offroad_left", 2.0, b)
	var off_a := hud.drivers[0].get("_offroad_label") as Label
	var off_b := hud.drivers[1].get("_offroad_label") as Label
	_check(off_b.visible and not off_a.visible, "ceasul de OFF ROAD al omului 2 apare doar jos")
	# Omul 2 e impins cu spatele 2 s: contrasensul e al lui, nu al omului 1.
	for i in 120:
		b.linear_velocity = b.global_transform.basis.z * 10.0
		await get_tree().physics_frame
	var wrong_a := hud.drivers[0].get("_wrong_way_label") as Label
	var wrong_b := hud.drivers[1].get("_wrong_way_label") as Label
	_check(view_b.wrong_way and wrong_b.visible and not bool(race.get("_wrong_way"))
		and not wrong_a.visible,
		"WRONG WAY al omului 2 apare doar jos (jos %s, sus %s)" % [wrong_b.visible, wrong_a.visible])
	# Pauza si inapoi: HUD-ul ferestrei nu-si reaprinde bucatile de sofer.
	hud.call("_open_pause")
	await get_tree().process_frame
	_check(get_tree().paused and (hud.get("_pause_panel") as CanvasItem).visible,
		"pauza e a ferestrei: opreste jocul pentru amandoi")
	hud.call("_close_pause")
	await get_tree().process_frame
	_check(not (hud.get("_touch") as CanvasItem).visible
		and not (hud.get("_respawn_button") as CanvasItem).visible,
		"dupa pauza, butoanele touch si RESET-ul ferestrei raman stinse")
	var map_a := hud.drivers[0].get("_minimap") as Minimap
	var map_b := hud.drivers[1].get("_minimap") as Minimap
	_check(map_a.focus == a and map_b.focus == b,
		"fiecare minimapa isi stie omul (punctul galben)")
	var bars: Array[bool] = []
	for driver: RaceHUD in hud.drivers:
		bars.append(((driver.get("_charge_bg") as CanvasItem).get_parent() as CanvasItem).visible)
	_check(bars[0] and bars[1]
		and not ((hud.get("_charge_bg") as CanvasItem).get_parent() as CanvasItem).visible,
		"bara de turbo e in fiecare jumatate, nu pe HUD-ul ferestrei")

	print("-- E. hit-stop-ul e stins")
	_check(is_inf(race.impact_feel.hitstop_min_strength),
		"izbitura unui om nu ingheata jocul celuilalt (prag %s)" % race.impact_feel.hitstop_min_strength)

	print("-- F. podiumul e pe tot ecranul")
	var progress: Array = race.get("_progress")
	for slot in 2:
		progress[slot].total = float(GameState.total_laps) - 0.0002
	_key(KEY_W, true)
	_key(KEY_UP, true)
	var guard := 0
	while not (a.finished and b.finished) and guard < 1200:
		await get_tree().physics_frame
		guard += 1
	_key(KEY_W, false)
	_key(KEY_UP, false)
	_check(a.finished and b.finished, "amandoi au trecut linia (dupa %d tick-uri)" % guard)
	guard = 0
	while race.get("podium") == null and guard < 600:
		await get_tree().physics_frame
		guard += 1
	await _wait(0.2)
	_check(race.get("podium") != null, "podiumul s-a asezat (dupa %d tick-uri)" % guard)
	_check(not split.visible and not window.disable_3d,
		"impartirea a disparut si fereastra isi deseneaza iar lumea")
	_check(split.viewports[0].render_target_update_mode == SubViewport.UPDATE_DISABLED
		and split.viewports[1].render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"cele doua vederi nu se mai deseneaza in spatele rezultatelor")
	var podium_cam := window.get_camera_3d()
	_check(podium_cam != null and podium_cam != lens_a,
		"camera ferestrei e a podiumului")
	await _drop_race(race)
	_check(not window.disable_3d, "dupa cursa fereastra deseneaza 3D (meniul, cursa urmatoare)")
