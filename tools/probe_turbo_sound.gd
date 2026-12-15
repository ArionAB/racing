extends Node
## Turbo ca eveniment in trei parti, partea de sunet (docs/feel_checklist.md,
## `turbo-event`): click la apasare, suvoi cat arde, sisait la capat. Citeste
## contoarele lui CarAudio, playerul `whoosh` si pool-ul 2D al lui AudioManager.
##
## Contractele:
##   1. Apasare cu bara plina: exact un click (`turbo_click` pe un player din pool
##      pornit), in cel mult 3 cadre.
##   2. Cat arde: `whoosh` canta `turbo_whoosh`, volumul URCA (la 0.05 s mai jos
##      decat la 0.5 s) si ajunge la >= -12 dB.
##   3. La capat (dupa >= 0.5 s de ardere): exact un sisait (`turbo_release` pe un
##      player din pool pornit), iar suvoiul se stinge in < 1 s.
##   4. O atingere scurta (ardere < 0.25 s) nu da sisait.
##   5. Adversarul: turbo-ul lui nu scoate click, suvoi sau sisait (doar jucatorul).
##   6. VOCEA MASINII (`CarData.turbo_voice`, dec 2026: un turbo unic per masina).
##      Fiecare masina din garaj (plus tuk-tuk-ul) are o voce care se rezolva, nu e
##      bucla, acopera o ardere intreaga (`Car.turbo_burn_time`) si nu e a altei masini.
##      La volan: vocea porneste odata cu arderea, pe sunetul masinii; cat canta ea,
##      suvoiul comun si pocnitura `boost` tac; clickul si sisaitul raman; la ridicarea
##      degetului se stinge; o a doua ardere o ia de la capat. O voce necunoscuta cade
##      pe perechea comuna, nu pe liniste.
## Sabotaj (trebuie sa PICE): `-- --off=whoosh` (suvoi mut), `-- --off=release`
## (fara sisait la capat), `-- --off=voce` (masina isi pierde vocea de turbo),
## `-- --off=dublu` (doua masini cu acelasi sunet), `-- --off=comun` (suvoiul comun
## canta peste vocea masinii).
##
## Ruleaza CA SCENA:
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeTurboSound.tscn

const U := preload("res://tools/probe_audio_util.gd")

var _failed: bool = false
var _off: String = ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--off="):
			_off = a.substr(6)
	U.ground(self)
	await get_tree().physics_frame
	print("")
	print("=== Turbo: click, suvoi, sisait ===")
	if _off != "":
		print("  (SABOTAJ: %s)" % _off)
	await _test_event()
	await _test_tap()
	await _test_ai()
	_test_voice_registry()
	await _test_voice()
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _spawn(player: bool) -> Car:
	var car := U.spawn(self, player)
	var au = U.audio(car)
	if _off == "whoosh":
		au.whoosh_db = -80.0
	elif _off == "release":
		au.release_min_burn = 99.0
	await U.settle(get_tree())
	car.turbo_charge = 1.0
	return car


func _wait(seconds: float) -> void:
	for _f in int(seconds / U.STEP):
		await get_tree().physics_frame


## Playerele 2D din pool care canta acum `sfx_name`.
func _pool_playing(sfx_name: StringName) -> int:
	var n := 0
	for c in AudioManager.get_children():
		var p := c as AudioStreamPlayer
		if p != null and p.playing and p.stream == AudioManager.stream(sfx_name):
			n += 1
	return n


func _test_event() -> void:
	print("")
	print("-- 1-3. apasare, ardere, eliberare --")
	var car := await _spawn(true)
	var au = U.audio(car)
	var drv := U.drv(car)
	drv.throttle = 1.0
	await _wait(0.3)
	drv.turbo = true
	var frames := 0
	while au.turbo_clicks == 0 and frames < 10:
		await get_tree().physics_frame
		frames += 1
	var click_playing := _pool_playing(&"turbo_click")
	print("  click dupa %d cadre, clickuri %d, playere de click pornite %d"
		% [frames, au.turbo_clicks, click_playing])
	_check(au.turbo_clicks == 1 and frames <= 3, "exact un click, in <= 3 cadre")
	_check(click_playing >= 1, "`turbo_click` canta pe un player din pool")
	await _wait(0.05)
	var early_db: float = au.whoosh.volume_db if au.whoosh != null and au.whoosh.playing else -99.0
	await _wait(0.45)
	var late_db: float = au.whoosh.volume_db if au.whoosh != null and au.whoosh.playing else -99.0
	var ok_stream: bool = au.whoosh != null and au.whoosh.playing \
		and au.whoosh.stream == AudioManager.stream(&"turbo_whoosh")
	print("  suvoi: %.1f dB la 0.05 s, %.1f dB la 0.5 s (boosting=%s, bara %.2f)"
		% [early_db, late_db, car.is_boosting, car.turbo_charge])
	_check(ok_stream, "`whoosh` canta `turbo_whoosh` cat arde")
	_check(late_db > early_db + 1.0, "volumul suvoiului urca (rampa de intrare)")
	_check(late_db >= -12.0, "suvoiul ajunge la >= -12 dB")
	_check(au.release_hisses == 0, "inca niciun sisait cat arde")
	drv.turbo = false
	await _wait(0.1)
	print("  sisaituri %d, playere de sisait pornite %d" % [au.release_hisses, _pool_playing(&"turbo_release")])
	_check(au.release_hisses == 1, "exact un sisait la capat")
	_check(_pool_playing(&"turbo_release") >= 1, "`turbo_release` canta pe un player din pool")
	await _wait(0.9)
	_check(au.whoosh == null or not au.whoosh.playing, "suvoiul s-a stins in < 1 s")
	car.queue_free()
	await get_tree().physics_frame


func _test_tap() -> void:
	print("")
	print("-- 4. atingere scurta --")
	var car := await _spawn(true)
	var au = U.audio(car)
	var drv := U.drv(car)
	drv.throttle = 1.0
	await _wait(0.3)
	drv.turbo = true
	await _wait(0.1)
	drv.turbo = false
	await _wait(0.5)
	print("  clickuri %d, sisaituri %d" % [au.turbo_clicks, au.release_hisses])
	_check(au.turbo_clicks == 1, "atingerea da click")
	_check(au.release_hisses == 0, "dar nu sisait (ardere < 0.25 s)")
	car.queue_free()
	await get_tree().physics_frame


func _test_ai() -> void:
	print("")
	print("-- 5. adversarul --")
	var car := await _spawn(false)
	var au = U.audio(car)
	var drv := U.drv(car)
	drv.throttle = 1.0
	drv.turbo = true
	await _wait(0.8)
	drv.turbo = false
	await _wait(0.3)
	print("  clickuri %d, sisaituri %d, suvoi %s" % [au.turbo_clicks, au.release_hisses, au.whoosh])
	_check(au.turbo_clicks == 0 and au.release_hisses == 0 and au.whoosh == null,
		"AI: fara click, sisait sau suvoi")
	car.queue_free()
	await get_tree().physics_frame


## Toate masinile care pot fi conduse: garajul plus tuk-tuk-ul de trafic.
func _all_cars() -> Array[CarData]:
	var out: Array[CarData] = []
	for d: Resource in GameState.CAR_DATA:
		out.append(d as CarData)
	out.append(GameState.CAR_DATA_TUKTUK)
	return out


func _test_voice_registry() -> void:
	print("")
	print("-- 6a. vocea de turbo a fiecarei masini: registru --")
	var cars := _all_cars()
	var kept: StringName = cars[1].turbo_voice
	if _off == "dublu":
		cars[1].turbo_voice = cars[0].turbo_voice
	var burn := Car.new()
	var need: float = burn.turbo_burn_time
	burn.free()
	var bad := PackedStringArray()
	var short := PackedStringArray()
	var seen: Dictionary = {}
	var shared := PackedStringArray()
	for d in cars:
		var wav := AudioManager.stream(d.turbo_voice) as AudioStreamWAV
		if d.turbo_voice == &"" or wav == null or wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			bad.append(String(d.id))
			continue
		if wav.get_length() < need:
			short.append("%s %.2f s" % [d.id, wav.get_length()])
		if seen.has(d.turbo_voice):
			shared.append("%s = %s" % [d.id, seen[d.turbo_voice]])
		seen[d.turbo_voice] = d.id
	cars[1].turbo_voice = kept
	_check(bad.is_empty(), "fiecare din cele %d masini are vocea ei, una-lovitura (%s)"
		% [cars.size(), ", ".join(bad)])
	_check(short.is_empty(), "fiecare voce acopera o ardere intreaga, %.1f s (%s)"
		% [need, ", ".join(short)])
	_check(shared.is_empty(), "nicio voce nu e a doua masini (%s)" % ", ".join(shared))


func _test_voice() -> void:
	print("")
	print("-- 6b. vocea de turbo la volan --")
	var data := GameState.CAR_DATA[0] as CarData
	var car := await _spawn(true)
	car.apply_data(data)
	var au = U.audio(car)
	var drv := U.drv(car)
	if _off == "voce":
		au.set_turbo_voice(&"")
	drv.throttle = 1.0
	await _wait(0.3)
	# jurnalul, nu pool-ul: headless ruleaza mai repede decat ceasul, deci un `boost`
	# din testele de dinainte poate figura inca pe un player
	AudioManager.sfx_log.clear()
	drv.turbo = true
	await _wait(0.05)
	var tp: AudioStreamPlayer = au.turbo_player
	if _off == "comun":
		tp.stop()
	var on_voice: bool = tp != null and tp.playing \
		and tp.stream == AudioManager.stream(data.turbo_voice)
	print("  masina %s, voce %s, porniri %d, boosting=%s"
		% [data.id, au.turbo_voice, au.turbo_voice_plays, car.is_boosting])
	_check(on_voice and au.turbo_voice_plays == 1,
		"vocea masinii porneste odata cu arderea (%s)" % data.turbo_voice)
	_check(au.turbo_clicks == 1, "clickul de apasare ramane")
	var kicks := 0
	for e: Dictionary in AudioManager.sfx_log:
		if e["name"] == &"boost":
			kicks += 1
	_check(kicks == 0, "pocnitura comuna `boost` tace (%d)" % kicks)
	await _wait(0.45)
	_check(car.is_boosting and (au.whoosh == null or not au.whoosh.playing),
		"cat canta vocea masinii, suvoiul comun tace")
	drv.turbo = false
	await _wait(0.1)
	_check(au.release_hisses == 1, "sisaitul de la capat ramane")
	await _wait(au.turbo_voice_fade + 0.1)
	_check(tp != null and not tp.playing, "vocea se stinge cand ridici degetul")
	# a doua ardere o ia de la capat
	car.turbo_charge = 1.0
	drv.turbo = true
	await _wait(0.1)
	_check(tp != null and tp.playing and au.turbo_voice_plays == 2
		and is_equal_approx(tp.volume_db, au.turbo_voice_db),
		"o a doua ardere porneste vocea de la capat, la nivel plin")
	drv.turbo = false
	await _wait(0.5)
	# o voce necunoscuta = perechea comuna
	au.set_turbo_voice(&"nu_exista")
	car.turbo_charge = 1.0
	drv.turbo = true
	await _wait(0.5)
	_check(not au.has_turbo_voice() and au.whoosh != null and au.whoosh.playing
		and not tp.playing, "o voce necunoscuta cade pe suvoiul comun, nu pe liniste")
	car.queue_free()
	await get_tree().physics_frame
