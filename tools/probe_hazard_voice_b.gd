extends Node
## Hazardele de pe Cappadocia si Serengeti au voce (dec 2026, sunetele alese de
## dezvoltator dupa ureche): arzatorul balonului ancorat, cosul care matura banda,
## hipopotamul din vad si vartejul de praf.
##
## Pe clasele REALE ale hazardelor, construite direct (nu din pista) cu valorile
## pe care le primesc in Track13 / Track14, pe un sol plat. Headless are driverul
## de sunet „dummy" si timpul simulat merge mai repede decat cel real, deci sonda
## afirma pe STARE: jurnalul `AudioManager.sfx_log` (nume, pozitie, cadru) pentru
## loviturile unice si pentru contact, iar pentru bucla playerul propriu al
## hazardului (stream, playing, pozitie).
##
## Contractele:
##   1. ARZATORUL (`burner_blast`): exact o lovitura pe ciclu, in cadrul in care
##      se aprinde flacara (inceputul telegrafului), niciuna in rest; la flacara,
##      nu in originea lumii.
##   2. COSUL (`basket_hit`): sunet de contact doar cand cosul chiar atinge o masina
##      reala (Car), aici la maturare (MATURA / RIDICA), la masina si la cos; nu mai
##      des decat pauza per masina; o masina ramasa langa traiectorie nu scoate
##      niciun sunet pe un ciclu intreg.
##   3. HIPOPOTAMII (`hippo_surface`): trei, defazati ca pe pista; fiecare exact o
##      lovitura pe ciclu, in cadrul in care incepe urcarea (dupa bule), din locul
##      lui.
##   4. VARTEJUL (`dust_devil`): bucla proprie, streamul corect si bucla, canta,
##      un singur player creat o data, si merge cu coloana care rataceste.
##
## Sabotaj (fiecare trebuie sa dea VERDICT: PROBLEMA): `-- --off=burner_blast`,
## `--off=basket_hit`, `--off=hippo_surface`, `--off=dust_devil` golesc sunetul
## hazardului respectiv inainte de test.
##
## Ruleaza CA SCENA:
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeHazardVoiceB.tscn

const U := preload("res://tools/probe_audio_util.gd")
const STEP: float = 1.0 / 60.0

## Departe de origine, ca „sta la hazard" sa nu treaca din greseala cu o pozitie 0.
const BURNER_AT := Vector3(300.0, 2.0, 0.0)
const BALLOON_AT := Vector3(0.0, -8.0, 400.0)
const HIPPO_AT := Vector3(-300.0, -0.87, 0.0)
const DEVIL_AT := Vector3(0.0, 2.0, -300.0)

var _failed: bool = false
var _off: String = ""
var _cam: Camera3D


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _entries(sfx: StringName) -> Array:
	return AudioManager.sfx_log.filter(func(e: Dictionary) -> bool: return e["name"] == sfx)


func _wait(seconds: float) -> void:
	for _f in int(seconds / STEP):
		await get_tree().physics_frame


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--off="):
			_off = a.substr(6)
	print("")
	print("=== Hazarde B: arzator, cos, hipopotam, vartej ===")
	if _off != "":
		print("  (SABOTAJ: %s)" % _off)
	# Ceas simulat: pool-ul 3D si pauza de contact se masoara in timpul jocului.
	AudioManager.clock = func() -> float: return 20000.0 + float(Engine.get_physics_frames()) * STEP
	U.ground(self)
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	await get_tree().physics_frame
	await _test_burner()
	await _test_basket()
	await _test_hippo()
	await _test_devil()
	AudioManager.clock = func() -> float: return Time.get_ticks_msec() * 0.001
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


# ------------------------------------------------------------------ arzatorul

func _test_burner() -> void:
	print("")
	print("-- arzatorul (burner_blast) --")
	var hz := BurnerHazard.new()
	# Ca in Track13 („Balonul arzatorului (hairpin)"), fara modele: sunetul nu
	# depinde de ele.
	hz.phase = 0.35
	hz.radius = 12.0
	hz.model_scale = 1.15
	if _off == "burner_blast":
		hz.burner_sfx = &""
	hz.position = BURNER_AT
	add_child(hz)
	_cam.global_position = BURNER_AT + Vector3(0.0, 10.0, 13.0)
	_check(HazardVoice.stream_of(hz, hz.burner_sfx) == AudioManager.stream(&"burner_blast")
		and AudioManager.stream(&"burner_blast") != null,
		"burner_sfx duce la streamul burner_blast")
	AudioManager.sfx_log.clear()
	# Ceasul ciclului citit DUPA pasul hazardului: `physics_frame` vine inaintea
	# `_physics_process`, deci valoarea vazuta la cadrul F e a pasului F-1.
	var cyc: Dictionary = {}
	var wraps := 0
	var prev := -1.0
	for _f in int((hz.period * 3.0 + 1.0) / STEP):
		await get_tree().physics_frame
		var t := hz.cycle_time()
		cyc[Engine.get_physics_frames() - 1] = t
		if prev >= 0.0 and t < prev:
			wraps += 1
		prev = t
	var hits := _entries(&"burner_blast")
	print("  aprinderi (ciclul trece prin 0) %d, burner_blast x%d" % [wraps, hits.size()])
	_check(wraps >= 3, "(control) trei cicluri parcurse")
	_check(hits.size() == wraps, "exact o lovitura pe ciclu (%d / %d)" % [hits.size(), wraps])
	if hits.is_empty():
		_check(false, "lovitura la aprinderea flacarii")
	else:
		var at_ignite := true
		for e in hits:
			var t: Variant = cyc.get(int(e["frame"]))
			if t == null or float(t) > 2.0 * STEP:
				at_ignite = false
				print("    lovitura la t=%s din ciclu" % str(t))
		_check(at_ignite, "fiecare lovitura cade in cadrul aprinderii (t < 2 cadre din ciclu), niciuna in pauza")
		var at_burner := hits.all(func(e: Dictionary) -> bool:
			return e["positional"] and (e["pos"] as Vector3).distance_to(hz.global_position) < 6.0)
		_check(at_burner, "pozitionala, la arzator (< 6 m de nod; prima la %s)"
			% str((hits[0]["pos"] as Vector3).snapped(Vector3.ONE * 0.01)))
		_check((hits[0]["pos"] as Vector3).length() > 100.0, "nu in originea lumii")
		_check(is_equal_approx(float(hits[0]["db"]), hz.burner_db),
			"la nivelul burner_db (%.1f dB)" % float(hits[0]["db"]))
	hz.queue_free()
	await get_tree().physics_frame


# ------------------------------------------------------------------ cosul

func _balloon() -> BalloonHazard:
	var hz := BalloonHazard.new()
	# Ca in Track13 („Balon ancorat 1"): cursa scurta si maturare lunga.
	hz.hold = 0.8
	hz.height = 8.0
	hz.sweep_m = 19.0
	hz.model_scale = 1.15
	if _off == "basket_hit":
		hz.basket_sfx = &""
	# Nodul pe „fundul vaii", 8 m sub sol: la varful cursei podeaua cosului e la
	# cota solului, ca banda de pe cornisa.
	hz.position = BALLOON_AT
	add_child(hz)
	return hz


## Un ciclu intreg cu o masina oprita la `car_at`. Intoarce jurnalul si starile.
func _basket_run(car_at: Vector3) -> Dictionary:
	var hz := _balloon()
	var car := U.spawn(self, true, car_at)
	_cam.global_position = car_at + Vector3(0.0, 10.0, 13.0)
	await U.settle(get_tree())
	AudioManager.sfx_log.clear()
	var state: Dictionary = {}
	var car_pos: Dictionary = {}
	var basket_pos: Dictionary = {}
	var start := car.global_position
	var moved := 0.0
	var on_deck := 0
	for _f in int((hz.period + 0.5) / STEP):
		await get_tree().physics_frame
		var fr := Engine.get_physics_frames() - 1
		state[fr] = hz.state()
		car_pos[fr] = car.global_position
		basket_pos[fr] = hz.body().global_position
		moved = maxf(moved, car.global_position.distance_to(start))
		if hz.on_deck().has(car):
			on_deck += 1
	var out := {"hits": _entries(&"basket_hit"), "state": state, "car": car_pos,
		"basket": basket_pos, "moved": moved, "on_deck": on_deck}
	car.queue_free()
	hz.queue_free()
	await get_tree().physics_frame
	return out


func _test_basket() -> void:
	print("")
	print("-- cosul care matura (basket_hit) --")
	var probe_hz := _balloon()
	_check(HazardVoice.stream_of(probe_hz, probe_hz.basket_sfx) == AudioManager.stream(&"basket_hit")
		and AudioManager.stream(&"basket_hit") != null
		and AudioManager.EVENT_SFX.has(probe_hz.basket_sfx),
		"basket_sfx duce la streamul basket_hit, sunet de contact (EVENT_SFX)")
	probe_hz.queue_free()
	await get_tree().physics_frame
	# In mijlocul traiectoriei de maturare: -Z local al nodului, la jumatatea ei.
	var lane := Vector3(BALLOON_AT.x, 0.7, BALLOON_AT.z - 9.5)
	var r := await _basket_run(lane)
	var hits: Array = r["hits"]
	# Informativ: de ce sunetul nu sta pe ghiontul din `_shove_cars` (vezi
	# `BalloonHazard._contact`) — masina impinsa ca de un plug nu intra in `_deck`.
	print("  masina impinsa %.1f m, cadre cu masina in zona de bord %d, basket_hit x%d"
		% [float(r["moved"]), int(r["on_deck"]), hits.size()])
	_check(float(r["moved"]) > 1.0, "(control) cosul a imbrancit masina")
	_check(not hits.is_empty(), "atingerea cosului scoate basket_hit")
	if not hits.is_empty():
		var in_sweep := true
		var near := true
		for e in hits:
			var fr := int(e["frame"])
			var st: Variant = (r["state"] as Dictionary).get(fr)
			if st == null or (int(st) != BalloonHazard.State.MATURA and int(st) != BalloonHazard.State.RIDICA):
				in_sweep = false
				print("    contact in starea %s" % str(st))
			var cp: Variant = (r["car"] as Dictionary).get(fr)
			var bp: Variant = (r["basket"] as Dictionary).get(fr)
			if cp == null or bp == null or (e["pos"] as Vector3).distance_to(cp as Vector3) > 3.0 \
					or (e["pos"] as Vector3).distance_to(bp as Vector3) > 6.0:
				near = false
		_check(in_sweep, "doar cand cosul ajunge la masina (MATURA / RIDICA), nu cat urca, sta sau coboara departe de ea")
		_check(near and hits.all(func(e: Dictionary) -> bool: return e["positional"]),
			"pozitional, la masina lovita (< 3 m) si la cos (< 6 m)")
		_check((hits[0]["pos"] as Vector3).length() > 100.0, "nu in originea lumii")
		var gap_ok := true
		for i in range(1, hits.size()):
			if float(int(hits[i]["frame"]) - int(hits[i - 1]["frame"])) * STEP < 0.3:
				gap_ok = false
		_check(gap_ok, "nu mai des decat pauza ghiontului (0,35 s per masina)")
	# Martorul: aceeasi masina, 12 m in lateral, in afara cosului (4,8 m lat).
	var aside := Vector3(BALLOON_AT.x + 12.0, 0.7, BALLOON_AT.z - 9.5)
	var r2 := await _basket_run(aside)
	print("  martor in lateral: impins %.1f m, basket_hit x%d" % [float(r2["moved"]), (r2["hits"] as Array).size()])
	_check((r2["hits"] as Array).is_empty() and float(r2["moved"]) < 0.5,
		"fara contact (masina langa traiectorie): niciun basket_hit pe un ciclu intreg")


# ------------------------------------------------------------------ hipopotamii

func _test_hippo() -> void:
	print("")
	print("-- hipopotamii (hippo_surface) --")
	var hippos: Array[HippoHazard] = []
	var phases := [0.0, 0.33, 0.66]
	for i in 3:
		var hz := HippoHazard.new()
		# Ca in Track14 (Hipopotam1..3): spinarea iese 1,5 m, cu varful la -0,05.
		hz.phase = phases[i]
		hz.rise_m = 1.5
		hz.rest_top = -0.05
		if _off == "hippo_surface":
			hz.surface_sfx = &""
		hz.position = HIPPO_AT + Vector3(7.0 * float(i), 0.0, 0.0)
		add_child(hz)
		hippos.append(hz)
	_check(HazardVoice.stream_of(hippos[0], hippos[0].surface_sfx) == AudioManager.stream(&"hippo_surface")
		and AudioManager.stream(&"hippo_surface") != null,
		"surface_sfx duce la streamul hippo_surface")
	_cam.global_position = HIPPO_AT + Vector3(7.0, 10.0, 13.0)
	AudioManager.sfx_log.clear()
	var cyc: Array[Dictionary] = [{}, {}, {}]
	var edges: Array[int] = [0, 0, 0]
	var prev: Array[float] = [-1.0, -1.0, -1.0]
	var period := hippos[0].period
	for _f in int((period * 3.0 + 1.0) / STEP):
		await get_tree().physics_frame
		for i in 3:
			var hz := hippos[i]
			var t := fposmod(float(hz.get("_time")), hz.period)
			cyc[i][Engine.get_physics_frames() - 1] = t
			# Frontul urcarii: ciclul trece de `telegraph` (bulele s-au terminat).
			if prev[i] >= 0.0 and prev[i] < hz.telegraph and t >= hz.telegraph:
				edges[i] += 1
			prev[i] = t
	var hits := _entries(&"hippo_surface")
	print("  urcari %s, hippo_surface x%d" % [str(edges), hits.size()])
	_check(edges.min() >= 3, "(control) trei urcari pentru fiecare hipopotam")
	var mine: Array[Array] = [[], [], []]
	var stray := 0
	for e in hits:
		var best := -1
		for i in 3:
			var surf := hippos[i].global_position * Vector3(1, 0, 1) \
				+ Vector3.UP * (HIPPO_AT.y + hippos[i].rest_top + hippos[i].rise_m)
			if (e["pos"] as Vector3).distance_to(surf) < 1.5:
				best = i
		if best < 0:
			stray += 1
		else:
			mine[best].append(e)
	_check(stray == 0 and not hits.is_empty(),
		"fiecare lovitura sta la suprafata unui hipopotam (< 1,5 m), nu in origine (%d ratacite)" % stray)
	for i in 3:
		var at_rise := true
		for e in mine[i]:
			var t: Variant = (cyc[i] as Dictionary).get(int(e["frame"]))
			if t == null or float(t) < hippos[i].telegraph or float(t) > hippos[i].telegraph + 2.0 * STEP:
				at_rise = false
				print("    %s: lovitura la t=%s din ciclu" % [hippos[i].name, str(t)])
		_check(mine[i].size() == edges[i] and edges[i] >= 3,
			"hipopotamul %d: exact o lovitura pe ciclu (%d / %d)" % [i + 1, mine[i].size(), edges[i]])
		_check(at_rise and not mine[i].is_empty(),
			"hipopotamul %d: in cadrul in care incepe urcarea, nu in bule si nu cat sta" % (i + 1))
	if not hits.is_empty():
		_check(is_equal_approx(float(hits[0]["db"]), hippos[0].surface_db),
			"la nivelul surface_db (%.1f dB)" % float(hits[0]["db"]))
	for hz in hippos:
		hz.queue_free()
	await get_tree().physics_frame


# ------------------------------------------------------------------ vartejul

func _test_devil() -> void:
	print("")
	print("-- vartejul de praf (dust_devil, bucla) --")
	var hz := DustDevilHazard.new()
	# Ca in Track14 (VartejDePraf).
	hz.amplitude = Vector2(14.0, 26.0)
	if _off == "dust_devil":
		hz.devil_sfx = &""
	hz.position = DEVIL_AT
	add_child(hz)
	_cam.global_position = DEVIL_AT + Vector3(0.0, 10.0, 13.0)
	await get_tree().physics_frame
	var v := hz.voice()
	_check(v != null, "vartejul are un player de bucla")
	if v == null:
		hz.queue_free()
		return
	var snd := AudioManager.stream(&"dust_devil")
	_check(snd != null and v.stream == snd, "streamul e dust_devil")
	var wav := v.stream as AudioStreamWAV
	_check(wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED, "streamul e bucla")
	_check(v.playing, "canta de la inceput")
	_check(v.bus == &"SFX", "pe bus-ul SFX")
	print("  unit_size %.1f, max_distance %.0f m, %.1f dB" % [v.unit_size, v.max_distance, v.volume_db])
	_check(v.max_distance >= 60.0 and v.max_distance <= 80.0, "se aude de la 60-80 m")
	var start := hz.global_position
	var worst := 0.0
	var travelled := 0.0
	for _f in int(12.0 / STEP):
		await get_tree().physics_frame
		var want := hz.global_position + Vector3.UP * hz.devil_voice_height
		worst = maxf(worst, v.global_position.distance_to(want))
		travelled = maxf(travelled, hz.global_position.distance_to(start))
	print("  coloana a ratacit %.1f m; abaterea maxima a sursei %.3f m" % [travelled, worst])
	_check(travelled > 3.0, "(control) coloana chiar rataceste")
	_check(worst < 0.01, "sursa merge cu coloana")
	_check(v.global_position.length() > 100.0, "nu in originea lumii")
	_check(v.playing, "canta si dupa 12 s")
	var players := hz.find_children("*", "AudioStreamPlayer3D", true, false).size()
	_check(players == 1, "un singur player, creat o data (%d)" % players)
	hz.queue_free()
	await get_tree().physics_frame
