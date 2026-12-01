extends Node
## Tufele care franeaza si arunca frunze (feel_checklist: soft-hazards).
##
## Verifica:
##   1. registrul: `depth_at` e > 0 in tufa si 0 in afara ei, respecta inaltimea
##      (o tufa de pe alt nivel nu conteaza) si trece peste marginea celulei de
##      6 m; numele de chunk: tufele da, iarba densa nu, smocurile `Tuft` da;
##   2. o masina care strabate un rand de 12 tufe la 20 m/s: sar frunze
##      (`leaf_bursts` creste), pierde ceva viteza fata de aceeasi alergare FARA
##      tufe (0.5-8 m/s: frana usoara, nu zid) si nu e deviata lateral;
##   3. sub 6 m/s nu sar frunze; cu `bush_drag = 0` nu se pierde viteza;
##   4. in --headless chunk-urile de MultiMesh citesc pozitii zero: registrul
##      le sare (masuratoare moarta), deci ramane gol si nu schimba nimic;
##   5. TEREN ASPRU (pietrele fantoma): numele de piatra mica da, pavajul si
##      statuile (`*_Stone`) nu; adancimea scade cu inaltimea pietrei; o intrare
##      care sta pe un corp static iese din registru (hazardul mobil nu conteaza);
##   6. un rand de pietre trecut la 20 m/s: zguduie suspensia (fata de aceeasi
##      alergare fara pietre), sar aschii, pierde putina viteza (0.1-5 m/s), nu e
##      deviata; sabotaje: `rough_shake_enabled = false` nu mai zguduie,
##      `rough_drag = 0` nu mai franeaza.
## Citirea REALA a chunk-urilor de pe o pista se vede doar cu fereastra: vezi
## tools/CaptureFeelVfx.tscn (stagiul `veg`).
##
## Ruleaza CA SCENA:
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeSoftVeg.tscn

const STEP: float = 1.0 / 60.0
const SoftVeg := preload("res://scenes/props/soft_vegetation.gd")
const PropDebris := preload("res://scenes/props/prop_debris.gd")

var _failed: bool = false


func _ready() -> void:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1200, 1, 1200)
	cs.shape = sh
	g.add_child(cs)
	g.position = Vector3(0, -0.5, 0)
	add_child(g)
	await get_tree().physics_frame
	print("")
	print("=== Tufe: frunze si franare usoara ===")
	_test_registry()
	await _test_drive()
	await _test_rough_registry()
	await _test_rough_drive()
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _test_registry() -> void:
	print("")
	print("-- 1. registrul --")
	var root := Node3D.new()
	add_child(root)
	SoftVeg.add_bush(root, Vector3(5.9, 0, 0), 1.0, 1.2) # langa marginea celulei x=6
	SoftVeg.add_bush(root, Vector3(40, 3.0, 0), 1.0, 1.2) # alt nivel
	_check(SoftVeg.count(root) == 2, "doua tufe inregistrate")
	_check(SoftVeg.depth_at(root, Vector3(5.9, 0.1, 0)) > 0.9, "in centrul tufei: adancime ~1")
	var edge := SoftVeg.depth_at(root, Vector3(7.0, 0.1, 0)) # peste marginea celulei
	print("  adancime la 1.1 m de centru, in celula vecina: %.2f" % edge)
	_check(edge > 0.0 and edge < 0.7, "peste marginea celulei de 6 m tot o gaseste, mai putin adanc")
	_check(SoftVeg.depth_at(root, Vector3(9.0, 0.1, 0)) == 0.0, "la 3.1 m: in afara")
	_check(SoftVeg.depth_at(root, Vector3(40, 0.1, 0)) == 0.0, "tufa de pe alt nivel (+3 m) nu conteaza")
	_check(SoftVeg.depth_at(root, Vector3(40, 3.2, 0)) > 0.5, "...dar la nivelul ei da")
	_check(SoftVeg.is_bush_name("Bush_A_0_-") and SoftVeg.is_bush_name("Veg_Fern_Cluster_-1_-")
		and SoftVeg.is_bush_name("Sagebrush_Foliage") and SoftVeg.is_bush_name("Grass_Tuft_0_-"),
		"nume de tufa: Bush_A, Fern_Cluster, Sagebrush, Grass_Tuft")
	_check(not SoftVeg.is_bush_name("Grass_6_-") and not SoftVeg.is_bush_name("Grass")
		and not SoftVeg.is_bush_name("Rock_A_0_-"), "iarba densa (Grass*) si stancile nu")
	# Chunk de MultiMesh scris de mana: in headless pozitiile citite sunt zero.
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Bush_A_0_-"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = 6
	for i in 6:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(100 + i * 3, 0, 0)))
	mmi.multimesh = mm
	var root2 := Node3D.new()
	add_child(root2)
	root2.add_child(mmi)
	var found := SoftVeg.scan(root2)
	var headless := DisplayServer.get_name() == "headless"
	print("  scan pe un chunk de 6 tufe: %d (headless=%s)" % [found, headless])
	_check(found == (0 if headless else 6),
		"scan: %s" % ("headless citeste zero -> chunk sarit, registru gol" if headless else "6 tufe citite"))
	root.queue_free()
	root2.queue_free()


func _drive(with_bushes: bool, drag: float, speed: float) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var car := Car.new()
	add_child(car)
	car.global_position = Vector3(-200, 0.7, 0)
	car.rotation.y = -PI * 0.5
	car.race_active = true
	car.soft_veg_root = root
	car.bush_drag = drag
	if with_bushes:
		for i in 12:
			SoftVeg.add_bush(root, Vector3(-170 + i * 3.0, 0, (i % 3 - 1) * 0.3), 1.2, 1.4)
	for _f in int(0.8 / STEP):
		await get_tree().physics_frame
	car.linear_velocity = Vector3.ZERO
	var m: Variant = PropDebris.instance()
	var before := int(m.leaf_bursts) if m != null else 0
	car.linear_velocity = Vector3(speed, 0, 0)
	for _f in int(2.5 / STEP):
		await get_tree().physics_frame
		# Tinem viteza de croaziera pana la tufe: fara motor, drag-ul rularii
		# ar amesteca cele doua alergari.
		if car.global_position.x < -172.0:
			car.linear_velocity.x = speed
	var m2: Variant = PropDebris.instance()
	var out := {
		"v_end": car.linear_velocity.x, "lat": absf(car.linear_velocity.z),
		"x_end": car.global_position.x,
		"leaves": (int(m2.leaf_bursts) if m2 != null else 0) - before}
	car.queue_free()
	root.queue_free()
	await get_tree().physics_frame
	return out


func _test_drive() -> void:
	print("")
	print("-- 2+3. strabaterea unui rand de 12 tufe --")
	var control := await _drive(false, 6.0, 20.0)
	var bush := await _drive(true, 6.0, 20.0)
	var no_drag := await _drive(true, 0.0, 20.0)
	var slow := await _drive(true, 6.0, 4.0)
	print("  fara tufe: v %.2f, x %.1f; cu tufe: v %.2f, x %.1f, lat %.2f, frunze %d" % [
		control.v_end, control.x_end, bush.v_end, bush.x_end, bush.lat, bush.leaves])
	print("  drag 0: v %.2f, frunze %d; la 4 m/s: v %.2f, frunze %d" % [
		no_drag.v_end, no_drag.leaves, slow.v_end, slow.leaves])
	var loss: float = control.v_end - bush.v_end
	print("  pierdere de viteza in tufe: %.2f m/s" % loss)
	_check(bush.leaves >= 3, "frunze la tufele trecute (>= 3 rafale)")
	_check(loss > 0.5 and loss < 8.0, "franare usoara: pierde %.2f m/s (0.5..8)" % loss)
	_check(bush.lat < 1.0, "nu e deviata lateral (%.2f m/s)" % bush.lat)
	_check(absf(control.v_end - no_drag.v_end) < 0.4, "cu bush_drag = 0 nu se pierde viteza")
	_check(no_drag.leaves >= 3, "...dar frunzele sar si fara drag")
	_check(slow.leaves == 0, "sub 6 m/s nu sar frunze")


func _test_rough_registry() -> void:
	print("")
	print("-- 5. teren aspru: registrul --")
	_check(SoftVeg.is_rock_name("Kit_S2_0_-") and SoftVeg.is_rock_name("Canyon_S1_3_1")
		and SoftVeg.is_rock_name("Cluster_S1_0_0") and SoftVeg.is_rock_name("Coral_Rock_08_1_1")
		and SoftVeg.is_rock_name("Talus_Scree_2_2") and SoftVeg.is_rock_name("Pebbles_B_0_0"),
		"nume de piatra mica: Kit_S, Canyon_S, Cluster_S, Coral_Rock, Talus_Scree, Pebbles")
	_check(not SoftVeg.is_rock_name("TempleDrive_Stone") and not SoftVeg.is_rock_name("Naga_Stone_0_0")
		and not SoftVeg.is_rock_name("Canyon_M5_0_0") and not SoftVeg.is_rock_name("Bush_A_0_-"),
		"nu: pavaj/statui (*_Stone), stanci M, tufe")
	_check(SoftVeg.is_bush_name("Euphorbia_0_0") and SoftVeg.is_bush_name("Beach_Grass_1_2")
		and SoftVeg.is_bush_name("Veg_Flowers_Orange_0_0") and SoftVeg.is_bush_name("Tussock_Clump_0_0")
		and SoftVeg.is_bush_name("Bromeliad_0_0") and SoftVeg.is_bush_name("Fan_A_0_0"),
		"plantele joase care scapau: Euphorbia, Beach_Grass, Flowers, Tussock, Bromeliad, Fan")
	_check(not SoftVeg.is_bush_name("Fanion_0_0") and not SoftVeg.is_bush_name("Grass_6_-"),
		"...dar nu Fanion, nici iarba densa")
	_check(SoftVeg.is_rock_name("Driftwood_2_1") and SoftVeg.is_rock_name("Coral_Pebbles_0_0")
		and SoftVeg.is_rock_name("Rock_002_Accente_1_1") and SoftVeg.is_rock_name("Rock_3_-1")
		and not SoftVeg.is_rock_name("Rocket_0_0") and not SoftVeg.is_rock_name("Rock_Wall_0_0"),
		"lemn plutit, pietris de coral, Rock_<n>; nu Rocket, nu Rock_Wall")
	_check(SoftVeg.is_bush_name("Rosette_A_0_0") and SoftVeg.is_bush_name("F_Flori_s1_2_2")
		and SoftVeg.is_bush_name("Yucca_0_0") and SoftVeg.is_bush_name("F_JnAce_a_s0_1_1"),
		"rozete, flori, yucca, jneapan")
	var root := Node3D.new()
	add_child(root)
	SoftVeg.add_rock(root, Vector3(300, 0, 0), 0.8, 0.9) # bolovan
	SoftVeg.add_rock(root, Vector3(310, 0, 0), 0.8, 0.15) # pietris
	SoftVeg.add_rock(root, Vector3(320, 0, 0), 0.8, 0.9) # sub un corp static
	SoftVeg.add_rock(root, Vector3(330, 0, 0), 0.8, 0.9) # sub un hazard mobil
	SoftVeg.add_bush(root, Vector3(340, 0, 0), 1.0, 1.2) # tufa sub trunchi static
	var big := SoftVeg.rough_at(root, Vector3(300, 0.1, 0))
	var small := SoftVeg.rough_at(root, Vector3(310, 0.1, 0))
	print("  adancime: bolovan 0.9 m %.2f, pietris 0.15 m %.2f" % [big, small])
	_check(big > 0.9, "bolovanul in centru: ~1")
	_check(small > 0.2 and small < 0.45, "pietrisul conteaza mai putin (%.2f)" % small)
	_check(SoftVeg.rough_at(root, Vector3(303, 0.1, 0)) == 0.0, "la 3 m de piatra: nimic")
	_check(SoftVeg.depth_at(root, Vector3(300, 0.1, 0)) == 0.0, "piatra nu e tufa")
	var wall := _box_body(StaticBody3D.new(), Vector3(320, 0.6, 0))
	var mover := _box_body(AnimatableBody3D.new(), Vector3(330, 0.6, 0))
	var trunk := _box_body(StaticBody3D.new(), Vector3(340, 0.6, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_viewport().world_3d.direct_space_state
	var before := SoftVeg.rough_count(root)
	var on_wall := SoftVeg.rough_at(root, Vector3(320, 0.1, 0), space)
	var on_mover := SoftVeg.rough_at(root, Vector3(330, 0.1, 0), space)
	var on_trunk := SoftVeg.depth_at(root, Vector3(340, 0.1, 0), space)
	print("  cu fizica: sub corp static %.2f, sub hazard mobil %.2f, tufa sub trunchi %.2f; pietre %d -> %d" % [
		on_wall, on_mover, on_trunk, before, SoftVeg.rough_count(root)])
	_check(on_wall == 0.0 and SoftVeg.rough_count(root) == before - 1,
		"piatra de sub un corp static iese din registru")
	_check(on_mover > 0.9, "hazardul mobil (AnimatableBody3D) nu o scoate")
	_check(on_trunk == 0.0, "nici tufa de sub un trunchi static nu mai franeaza")
	for n: Node in [wall, mover, trunk, root]:
		n.queue_free()
	await get_tree().physics_frame


func _box_body(body: StaticBody3D, at: Vector3) -> StaticBody3D:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.0, 1.2, 1.0)
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	body.global_position = at
	return body


func _drive_rough(with_rocks: bool, drag: float, shake: bool, speed: float) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var car := Car.new()
	add_child(car)
	car.global_position = Vector3(-200, 0.7, 40)
	car.rotation.y = -PI * 0.5
	car.race_active = true
	car.soft_veg_root = root
	car.rough_drag = drag
	car.rough_shake_enabled = shake
	if with_rocks:
		for i in 10:
			SoftVeg.add_rock(root, Vector3(-170 + i * 3.0, 0, 40 + (0.7 if i % 2 == 0 else -0.7)), 0.8, 0.7)
	for _f in int(0.8 / STEP):
		await get_tree().physics_frame
	car.linear_velocity = Vector3.ZERO
	var m: Variant = PropDebris.instance()
	var before := int(m.stone_bursts) if m != null else 0
	car.linear_velocity = Vector3(speed, 0, 0)
	var jolt := 0.0
	var tilt := 0.0
	var vy_max := 0.0
	var wheels_hit := 0
	for _f in int(2.5 / STEP):
		await get_tree().physics_frame
		if car.global_position.x < -172.0:
			car.linear_velocity.x = speed
		elif car.global_position.x < -140.0:
			jolt += absf(car.linear_velocity.y) + absf(car.angular_velocity.x) + absf(car.angular_velocity.z)
			wheels_hit = maxi(wheels_hit, car.rough_wheels)
			tilt = maxf(tilt, rad_to_deg(car.global_transform.basis.y.angle_to(Vector3.UP)))
			vy_max = maxf(vy_max, car.linear_velocity.y)
	var m2: Variant = PropDebris.instance()
	var out := {
		"v_end": car.linear_velocity.x, "lat": absf(car.linear_velocity.z),
		"jolt": jolt, "tilt": tilt, "vy_max": vy_max, "wheels": wheels_hit, "upright": car.global_transform.basis.y.y,
		"stones": (int(m2.stone_bursts) if m2 != null else 0) - before}
	car.queue_free()
	root.queue_free()
	await get_tree().physics_frame
	return out


func _test_rough_drive() -> void:
	print("")
	print("-- 6. strabaterea unui rand de 10 pietre --")
	var control := await _drive_rough(false, 3.0, true, 20.0)
	var rough := await _drive_rough(true, 3.0, true, 20.0)
	var no_shake := await _drive_rough(true, 3.0, false, 20.0)
	var no_drag := await _drive_rough(true, 0.0, true, 20.0)
	print("  fara pietre: v %.2f, zguduit %.2f; cu pietre: v %.2f, zguduit %.2f, lat %.2f, aschii %d, roti %d, sus %.2f" % [
		control.v_end, control.jolt, rough.v_end, rough.jolt, rough.lat, rough.stones,
		rough.wheels, rough.upright])
	print("  sabotaj fara zguduit: zguduit %.2f; sabotaj drag 0: v %.2f" % [
		no_shake.jolt, no_drag.v_end])
	print("  inclinare maxima a caroseriei: fara pietre %.1f grade, cu pietre %.1f, fara zguduit %.1f" % [
		control.tilt, rough.tilt, no_shake.tilt])
	var loss: float = control.v_end - rough.v_end
	print("  pierdere de viteza pe pietre: %.2f m/s" % loss)
	_check(rough.wheels >= 1, "rotile simt piatra (rough_wheels >= 1)")
	_check(rough.jolt > control.jolt * 2.0 + 1.0,
		"zguduie suspensia (%.2f fata de %.2f fara pietre)" % [rough.jolt, control.jolt])
	_check(no_shake.jolt < rough.jolt * 0.5, "sabotaj: fara zguduit, zguduitul cade (%.2f)" % no_shake.jolt)
	_check(rough.tilt < 15.0, "caroseria nu se apleaca periculos (%.1f grade)" % rough.tilt)
	var fast := await _drive_rough(true, 3.0, true, 38.0)
	print("  la 38 m/s: zguduit %.2f, inclinare %.1f grade, sus %.2f, lat %.2f, salt max %.2f m/s" % [
		fast.jolt, fast.tilt, fast.upright, fast.lat, fast.vy_max])
	_check(fast.upright > 0.9 and fast.tilt < 15.0 and fast.vy_max < 3.0,
		"la 38 m/s ramane pe roti, fara sa fie aruncata (salt %.2f m/s < 3)" % fast.vy_max)
	_check(rough.stones >= 2, "sar aschii (>= 2 rafale)")
	_check(loss > 0.1 and loss < 5.0, "franare mica: pierde %.2f m/s (0.1..5)" % loss)
	_check(absf(control.v_end - no_drag.v_end) < 0.6, "sabotaj: cu rough_drag = 0 aproape nu se pierde viteza")
	_check(rough.lat < 1.5, "nu e deviata lateral (%.2f m/s)" % rough.lat)
	_check(rough.upright > 0.9, "ramane pe roti")
