extends Node
## SONDA MUZICII: bus-ul si sliderul, redarea (MusicPlayer), cablajul in joc.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeMusic.tscn
##       [-- --sabotaj=volum|pista|trecere|pauza|alternanta|cablaj]
##
## 1. VOLUM. Bus-ul `Music` exista si trimite in Master; `GameState.music_volume` il misca
##    prin AudioManager.apply_volumes, se salveaza si se reciteste; panoul de setari are
##    sliderul „Music volume" si mutarea lui schimba setarea.
## 2. REDARE (un MusicPlayer al sondei, cu piese de proba generate aici): fiecare loc isi
##    canta piesa la nivelul lui, in bucla; aceeasi piesa ceruta iar nu reporneste; intre
##    doua piese e o trecere dupa care canta doar cea noua; pista cu piesa ei o primeste,
##    celelalte pe cea implicita; o pista cu DOUA piese le alterneaza de la o cursa la alta
##    si nu schimba piesa la mijlocul cursei; un loc gol inseamna liniste; in pauza muzica ramane si
##    coboara, chiar cu arborele oprit.
## 3. CABLAJ (scenele reale, cu biblioteca inlocuita de cea de proba): meniul cere piesa de
##    meniu; cursa incepe in liniste, cere piesa pistei la GO, coboara in pauza si trece pe
##    piesa de rezultate la podium.
##
## Headless ruleaza pe driverul audio „dummy": se verifica STAREA playerelor, nu cum suna.
## Exit 1 la orice PICAT. Fiecare `--sabotaj` trebuie sa pice.

const STEP: float = 1.0 / 60.0

var _failed: bool = false
var _sab: String = ""
var _a: AudioStreamWAV
var _b: AudioStreamWAV
var _c: AudioStreamWAV
var _d: AudioStreamWAV


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


## O piesa de proba: jumatate de secunda de ton, PCM 16 biti mono.
func _tone(hz: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(22050)
	for i in 11025:
		bytes.encode_s16(i * 2, int(sin(TAU * hz * float(i) / 22050.0) * 8000.0))
	wav.data = bytes
	return wav


func _library(with_results: bool = true) -> MusicLibrary:
	var lib := MusicLibrary.new()
	lib.menu = _a
	lib.results = _b if with_results else null
	lib.race_default = _c
	lib.race_by_track = {"Track19": _d}
	lib.menu_db = -10.0
	lib.race_db = -15.0
	lib.results_db = -8.0
	return lib


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sabotaj="):
			_sab = a.trim_prefix("--sabotaj=")
	_a = _tone(220.0)
	_b = _tone(330.0)
	_c = _tone(440.0)
	_d = _tone(550.0)
	print("")
	print("=== Muzica%s ===" % ((" — SABOTAJ " + _sab) if _sab != "" else ""))
	await _volume()
	await _playback()
	await _wiring()
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


# ------------------------------------------------------------------ 1. volum

func _volume() -> void:
	print("")
	print("1. Bus-ul Music si sliderul")
	var idx := AudioServer.get_bus_index(&"Music")
	_check(idx >= 0, "bus-ul Music exista")
	if idx < 0:
		return
	_check(AudioServer.get_bus_send(idx) == &"Master", "Music trimite in Master")
	var kept: float = GameState.music_volume
	GameState.music_volume = 0.5
	AudioManager.apply_volumes()
	if _sab == "volum":
		AudioServer.set_bus_volume_db(idx, 0.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(idx), linear_to_db(0.5)),
		"music_volume 0,5 -> bus la %.1f dB" % AudioServer.get_bus_volume_db(idx))
	GameState.music_volume = 0.35
	GameState.save_settings()
	GameState.music_volume = 1.0
	GameState.load_settings()
	_check(is_equal_approx(GameState.music_volume, 0.35),
		"setarea se salveaza si se reciteste (%.2f)" % GameState.music_volume)
	# sliderul din panoul de setari
	var panel := SettingsPanel.new()
	add_child(panel)
	await _frames(2)
	var slider: HSlider = null
	var labels := panel.find_children("*", "Label", true, false)
	for l: Label in labels:
		if l.text != "Music volume":
			continue
		var row := l.get_parent().get_child(l.get_index() + 1)
		for c in row.get_children():
			if c is HSlider:
				slider = c as HSlider
	_check(slider != null, "panoul de setari are sliderul „Music volume”")
	if slider != null:
		slider.value = 0.6
		await _frames(1)
		_check(is_equal_approx(GameState.music_volume, 0.6)
			and is_equal_approx(AudioServer.get_bus_volume_db(idx), linear_to_db(0.6)),
			"mutat la 0,6: setarea %.2f, bus %.1f dB" % [GameState.music_volume,
			AudioServer.get_bus_volume_db(idx)])
	panel.queue_free()
	GameState.music_volume = kept
	AudioManager.apply_volumes()
	GameState.save_settings()


# ------------------------------------------------------------------ 2. redare

func _playback() -> void:
	print("")
	print("2. Redarea: locuri, trecere, pista, loc gol, pauza")
	var mp := MusicPlayer.new()
	add_child(mp)
	mp.library = _library(false)
	if _sab == "pista":
		mp.library.race_by_track.clear()
	var fade_frames := int(mp.fade_s / STEP) + 6

	var has := mp.play(&"menu")
	await _frames(fade_frames)
	var i := mp.info()
	_check(has and bool(i["playing"]) and i["stream"] == _a and i["bus"] == &"Music",
		"meniu: canta piesa de meniu pe bus-ul Music")
	_check(absf(float(i["db"]) - (-10.0)) < 0.2, "meniu: la nivelul lui (%.1f dB)" % float(i["db"]))
	_check(_a.loop_mode == AudioStreamWAV.LOOP_FORWARD and _a.loop_end == 11025,
		"piesa e pusa in bucla pe toata lungimea (%d cadre)" % _a.loop_end)
	var voice_before: Variant = i["voice"]
	mp.play(&"menu")
	await _frames(2)
	i = mp.info()
	_check(i["voice"] == voice_before and int(i["voices"]) == 1,
		"aceeasi piesa ceruta iar: nu reporneste")

	mp.play(&"race", "Track19")
	if _sab == "trecere":
		mp._target[int(voice_before)] = 1.0 # vocea veche nu se mai stinge
	await _frames(3)
	i = mp.info()
	_check(int(i["voices"]) == 2, "trecere: doua voci in acelasi timp (%d)" % int(i["voices"]))
	await _frames(fade_frames)
	i = mp.info()
	_check(int(i["voices"]) == 1 and i["stream"] == _d,
		"dupa trecere canta doar piesa pistei (voci %d)" % int(i["voices"]))
	_check(absf(float(i["db"]) - (-15.0)) < 0.2, "cursa: la nivelul ei (%.1f dB)" % float(i["db"]))
	mp.play(&"race", "Track07")
	await _frames(fade_frames)
	_check(mp.info()["stream"] == _c, "pista fara piesa proprie: cea implicita")

	# doua piese pe pista: fiecare cursa trage alta decat cea de dinainte
	var e := _tone(660.0)
	mp.library.race_by_track["Track20"] = [_d, _d] if _sab == "alternanta" else [_d, e]
	var heard: Array[AudioStream] = []
	var repeats := 0
	var switched_mid_race := false
	for n in 6:
		mp.stop(0.0)
		await _frames(3)
		mp.play(&"race", "Track20", 0.0)
		await _frames(3)
		var piece: AudioStream = mp.info()["stream"]
		if not heard.is_empty() and heard[-1] == piece:
			repeats += 1
		heard.append(piece)
		mp.play(&"race", "Track20", 0.0)
		await _frames(3)
		if mp.info()["stream"] != piece:
			switched_mid_race = true
	_check(heard.has(_d) and heard.has(e) and repeats == 0,
		"doua piese pe pista: 6 curse le alterneaza (repetari la rand %d)" % repeats)
	_check(not switched_mid_race, "piesa nu se schimba la mijlocul cursei")

	has = mp.play(&"results")
	await _frames(fade_frames)
	i = mp.info()
	_check(not has and int(i["voices"]) == 0 and not bool(i["playing"]),
		"loc gol: liniste (voci %d)" % int(i["voices"]))
	_check(i["slot"] == &"results", "locul cerut se tine minte (%s)" % i["slot"])

	mp.play(&"menu")
	await _frames(fade_frames)
	if _sab == "pauza":
		mp.process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().paused = true
	mp.duck(true)
	await _frames(40)
	i = mp.info()
	_check(bool(i["playing"]) and absf(float(i["db"]) - (-10.0 + mp.duck_db)) < 0.2,
		"pauza (arbore oprit): muzica ramane si coboara la %.1f dB" % float(i["db"]))
	get_tree().paused = false
	mp.duck(false)
	await _frames(40)
	_check(absf(float(mp.info()["db"]) - (-10.0)) < 0.2, "dupa pauza revine la nivelul ei")
	mp.stop()
	await _frames(fade_frames)
	_check(int(mp.info()["voices"]) == 0 and mp.info()["slot"] == &"", "stop: liniste, fara loc cerut")
	mp.queue_free()


# ------------------------------------------------------------------ 3. cablaj

func _wiring() -> void:
	print("")
	print("3. Cablajul in joc: meniu, cursa, pauza, rezultate")
	var mp: MusicPlayer = AudioManager.music
	_check(mp != null and mp.library != null, "AudioManager are playerul de muzica si biblioteca incarcata")
	if mp == null:
		return
	var real_library := mp.library
	mp.library = null if _sab == "cablaj" else _library(true)
	var fade_frames := int(mp.fade_s / STEP) + 6

	var menu := (load("res://scenes/main_menu/MainMenu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await _frames(fade_frames)
	var i := mp.info()
	_check(i["slot"] == &"menu" and i["stream"] == _a, "meniul cere piesa de meniu (%s)" % i["slot"])
	menu.queue_free()
	await _frames(2)

	GameState.total_laps = 99
	GameState.ai_count = 0
	GameState.selected_track = TrackInfo.index_of_id(&"monument_valley")
	var key := GameState.TRACK_SCENES[GameState.selected_track].get_file().get_basename()
	if mp.library != null:
		mp.library.race_by_track = {key: _d}
	var race: Race = (load("res://scenes/race/Race.tscn") as PackedScene).instantiate()
	add_child(race)
	await _frames(fade_frames)
	i = mp.info()
	_check(race.state != Race.State.RUNNING and i["slot"] == &"" and int(i["voices"]) == 0,
		"numaratoarea e in liniste (loc „%s”, voci %d)" % [i["slot"], int(i["voices"])])
	var guard := 0
	while race.state != Race.State.RUNNING and guard < 2500:
		await get_tree().process_frame
		guard += 1
	await _frames(fade_frames)
	i = mp.info()
	_check(race.state == Race.State.RUNNING and i["slot"] == &"race" and i["key"] == key
		and i["stream"] == _d, "la GO cursa cere piesa pistei (%s, %s)" % [i["slot"], i["key"]])
	race.hud.call("_open_pause")
	await _frames(3)
	_check(get_tree().paused and bool(mp.info()["ducked"]), "pauza coboara muzica")
	race.hud.call("_close_pause")
	await _frames(3)
	_check(not get_tree().paused and not bool(mp.info()["ducked"]), "reluarea o readuce")
	for _f in 6:
		await get_tree().physics_frame
	race.set_physics_process(false)
	race._race_clock = 60.0
	race._progress[0].finish_t = race._race_clock
	race.call("_finish_race")
	race.call("_show_results")
	await _frames(fade_frames)
	i = mp.info()
	_check(i["slot"] == &"results" and i["stream"] == _b,
		"podiumul cere piesa de rezultate (%s)" % i["slot"])
	race.queue_free()
	await _frames(2)
	mp.stop(0.0)
	mp.library = real_library
	await _frames(2)
