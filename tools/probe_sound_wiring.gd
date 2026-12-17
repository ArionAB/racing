extends Node
## SONDA SUNETELOR NOI (dec 2026): tot ce era mut sau refolosit si a primit sunetul lui.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeSoundWiring.tscn
##       [-- --sabotaj=biblioteca|interfata|pauza|motor|ambianta|tur]
##
## 1. REGISTRU. Fiecare nume nou se rezolva in `AudioManager`; buclele (motoarele, fondul
##    de desert, vuietul furtunii) sunt bucle pe tot fisierul, restul una-lovituri; fiecare
##    masina din garaj are o voce de motor care exista, iar cele mici au kartul; biblioteca
##    de muzica are meniul, rezultatele si DOUA piese diferite pentru fiecare pista de
##    lansare, niciuna impartita intre piste.
## 2. INTERFATA. Un buton oarecare intrat in arbore clicaie fara sa ceara nimic; BACK (dupa
##    text sau dupa numele nodului) are sunetul de intoarcere; un comutator pe cel de
##    alegere; un buton marcat mut tace; un `OptionButton` suna la alegere.
## 3. CURSA (scena reala, Monument Valley). Motorul jucatorului canta vocea masinii lui;
##    pista are fondul de desert pornit si corbii; furtuna are vuietul ei; caii necheaza la
##    contact; turul terminat, ultimul tur, finisul si repunerea se aud, fiecare cu sunetul
##    lui; pauza se aude, iar un sunet de interfata nu ingheata cu arborele oprit.
##    La GO canta una din piesele pistei, la nivelul scris in biblioteca.
##
## Headless ruleaza pe driverul audio „dummy": se verifica STAREA playerelor si jurnalele,
## nu cum suna. Exit 1 la orice PICAT. Fiecare `--sabotaj` trebuie sa pice.

const STEP: float = 1.0 / 60.0
const LOOPS: Array[StringName] = [&"engine_car", &"engine_kart", &"desert_bed", &"haboob_roar"]
const ONE_SHOTS: Array[StringName] = [&"ui_click", &"ui_back", &"ui_select", &"ui_pause",
	&"ui_step_ok", &"lap_chime", &"final_lap", &"finish_sting", &"respawn_pop",
	&"car_unlocked", &"raven_caw", &"horse_neigh", &"lava_burn", &"geyser_burst",
	&"eruption_boom"]
const KART_CARS: Array[StringName] = [&"buggy", &"tuktuk"]
const EVENTS: Array[StringName] = [&"lap_chime", &"final_lap", &"finish_sting",
	&"respawn_pop", &"car_unlocked"]

var _failed: bool = false
var _sab: String = ""


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sabotaj="):
			_sab = a.trim_prefix("--sabotaj=")
	print("")
	print("=== Sunetele noi%s ===" % ((" — SABOTAJ " + _sab) if _sab != "" else ""))
	_registry()
	await _interface()
	await _race()
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


# ---------------------------------------------------------------- 1. registru

func _registry() -> void:
	print("")
	print("1. Registrul: nume, bucle, voci de motor, biblioteca de muzica")
	var missing := PackedStringArray()
	var not_whole := PackedStringArray()
	for n in LOOPS:
		var wav := AudioManager.stream(n) as AudioStreamWAV
		if wav == null:
			missing.append(n)
			continue
		var frames := roundi(wav.get_length() * wav.mix_rate)
		if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD or absi(wav.loop_end - frames) > 2:
			not_whole.append(n)
	var looped := PackedStringArray()
	for n in ONE_SHOTS:
		var wav := AudioManager.stream(n) as AudioStreamWAV
		if wav == null:
			missing.append(n)
		elif wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			looped.append(n)
	_check(missing.is_empty(), "toate cele %d nume noi se rezolva (lipsa: %s)"
		% [LOOPS.size() + ONE_SHOTS.size(), ", ".join(missing)])
	_check(not_whole.is_empty(), "buclele sunt bucle pe tot fisierul (%s)" % ", ".join(not_whole))
	_check(looped.is_empty(), "una-loviturile nu sunt in bucla (%s)" % ", ".join(looped))

	var bad_voice := PackedStringArray()
	var karts := PackedStringArray()
	# Garajul plus tuk-tuk-ul de trafic de la Jodhpur (tot o masina, dar in afara garajului).
	var all_cars: Array[Resource] = GameState.CAR_DATA.duplicate()
	all_cars.append(GameState.CAR_DATA_TUKTUK)
	for d: CarData in all_cars:
		if AudioManager.stream(d.engine_voice) == null \
				or not LOOPS.has(d.engine_voice):
			bad_voice.append(String(d.id))
		if d.engine_voice == &"engine_kart":
			karts.append(String(d.id))
	_check(bad_voice.is_empty(), "fiecare masina din garaj are o voce de motor inregistrata (%s)"
		% ", ".join(bad_voice))
	var expect := PackedStringArray()
	for k in KART_CARS:
		expect.append(String(k))
	karts.sort()
	expect.sort()
	_check(karts == expect, "kartul e pe masinile mici (%s)" % ", ".join(karts))
	var no_level := PackedStringArray()
	for e in EVENTS:
		if not AudioManager.event_levels.has(e):
			no_level.append(e)
	_check(no_level.is_empty(), "fiecare semnal de cursa are nivelul lui (%s)" % ", ".join(no_level))

	var lib: MusicLibrary = AudioManager.music.library if AudioManager.music != null else null
	if _sab == "biblioteca":
		lib = MusicLibrary.new()
	_check(lib != null and lib.menu != null and lib.results != null,
		"biblioteca de muzica are meniul si rezultatele")
	var pool: Array = lib.pool_for(&"race", "Track19") if lib != null else []
	_check(pool.size() == 2 and pool[0] != pool[1] and pool[0] != null and pool[1] != null,
		"Monument Valley are doua piese diferite (%d)" % pool.size())
	# Fiecare pista de lansare are doua piese ale ei (dec 2026); bancurile de test
	# (indicii 0-1) raman fara muzica.
	var no_pair := PackedStringArray()
	var owner_of: Dictionary = {}
	var shared := PackedStringArray()
	for i in range(2, GameState.TRACK_SCENES.size()):
		var key := GameState.TRACK_SCENES[i].get_file().get_basename()
		var own: Array = lib.pool_for(&"race", key) if lib != null else []
		if own.size() != 2 or own[0] == null or own[0] == own[1]:
			no_pair.append(GameState.TRACK_NAMES[i])
		for piece: AudioStream in own:
			if owner_of.has(piece) and owner_of[piece] != key:
				shared.append(GameState.TRACK_NAMES[i])
			owner_of[piece] = key
	_check(no_pair.is_empty(), "fiecare din cele %d piste de lansare are doua piese diferite (%s)"
		% [GameState.TRACK_SCENES.size() - 2, ", ".join(no_pair)])
	_check(shared.is_empty(), "nicio piesa nu canta pe doua piste (%s)" % ", ".join(shared))


# --------------------------------------------------------------- 2. interfata

func _last_ui() -> StringName:
	var fired: Array[Dictionary] = AudioManager.ui.fired
	return fired[-1]["name"] if not fired.is_empty() else &""


func _interface() -> void:
	print("")
	print("2. Interfata: butoanele se aud singure")
	var ui: UiSounds = AudioManager.ui
	_check(ui != null and ui.enabled, "AudioManager are sunetele de interfata, pornite")
	if ui == null:
		return
	if _sab == "interfata":
		get_tree().node_added.disconnect(ui._on_node_added)
	var box := Control.new()
	add_child(box)
	var plain := Button.new()
	plain.text = "QUICK RACE"
	box.add_child(plain)
	var back := Button.new()
	back.text = "<  BACK"
	box.add_child(back)
	var named := Button.new()
	named.name = "CloseSheet"
	named.text = "X"
	box.add_child(named)
	var toggle := CheckButton.new()
	box.add_child(toggle)
	var mute := Button.new()
	mute.set_meta(UiSounds.META, &"")
	box.add_child(mute)
	var tagged := Button.new()
	tagged.set_meta(UiSounds.META, &"ui_select")
	box.add_child(tagged)
	var option := OptionButton.new()
	option.add_item("A")
	option.add_item("B")
	box.add_child(option)
	await _frames(1)

	ui.fired.clear()
	plain.pressed.emit()
	_check(_last_ui() == &"ui_click", "un buton oarecare clicaie (%s)" % _last_ui())
	back.pressed.emit()
	_check(_last_ui() == &"ui_back", "BACK dupa text are sunetul de intoarcere (%s)" % _last_ui())
	named.pressed.emit()
	_check(_last_ui() == &"ui_back", "un nod numit Close... la fel (%s)" % _last_ui())
	toggle.pressed.emit()
	_check(_last_ui() == &"ui_select", "un comutator are sunetul de alegere (%s)" % _last_ui())
	tagged.pressed.emit()
	_check(_last_ui() == &"ui_select", "un buton marcat de ecranul lui isi ia sunetul (%s)" % _last_ui())
	var before := ui.fired.size()
	mute.pressed.emit()
	_check(ui.fired.size() == before, "un buton marcat mut tace")
	option.item_selected.emit(1)
	_check(ui.fired.size() == before + 1 and _last_ui() == &"ui_select",
		"un OptionButton suna la alegere (%s)" % _last_ui())
	# Scos din arbore si pus la loc: tot un singur sunet per apasare.
	box.remove_child(plain)
	box.add_child(plain)
	before = ui.fired.size()
	plain.pressed.emit()
	_check(ui.fired.size() == before + (0 if _sab == "interfata" else 1),
		"un buton readus in arbore suna o singura data (%d)" % (ui.fired.size() - before))
	box.queue_free()
	await _frames(1)
	if _sab == "interfata":
		get_tree().node_added.connect(ui._on_node_added)


# ------------------------------------------------------------------- 3. cursa

func _find(root: Node, pred: Callable, out: Array[Node]) -> void:
	if pred.call(root):
		out.append(root)
	for c in root.get_children():
		_find(c, pred, out)


func _logged(sfx_name: StringName) -> bool:
	for e: Dictionary in AudioManager.sfx_log:
		if e["name"] == sfx_name:
			return true
	return false


func _race() -> void:
	print("")
	print("3. Cursa reala, Monument Valley")
	GameState.total_laps = 2 if _sab == "tur" else 3
	GameState.ai_count = 0
	GameState.selected_track = TrackInfo.index_of_id(&"monument_valley")
	var real_library: MusicLibrary = AudioManager.music.library
	if _sab == "biblioteca":
		AudioManager.music.library = MusicLibrary.new()
	var race: Race = (load("res://scenes/race/Race.tscn") as PackedScene).instantiate()
	add_child(race)
	await _frames(10)
	var guard := 0
	while race.state != Race.State.RUNNING and guard < 2500:
		await get_tree().process_frame
		guard += 1
	_check(race.state == Race.State.RUNNING, "cursa a pornit")
	if race.state != Race.State.RUNNING:
		return

	# Muzica pistei, din biblioteca reala
	await _frames(int(AudioManager.music.fade_s / STEP) + 6)
	var lib: MusicLibrary = AudioManager.music.library
	var mi := AudioManager.music.info()
	var pieces: Array = lib.pool_for(&"race", "Track19") if lib != null else []
	_check(bool(mi["playing"]) and pieces.has(mi["stream"]),
		"la GO canta una din piesele pistei (%s)" % mi["slot"])
	# Nivelul e al dezvoltatorului (17 dec 2026: -15 dB, nu -8); aici se pazeste doar ca
	# valoarea din biblioteca ajunge la player, nu cat e ea.
	_check(lib != null and absf(float(mi["db"]) - lib.race_db) < 0.2,
		"piesa de cursa canta la nivelul din biblioteca (%.1f dB)" % float(mi["db"]))

	# Motorul
	var player := race.player
	var au: Node = player.get("_audio")
	if _sab == "motor":
		(au.get("whine") as AudioStreamPlayer3D).stream = AudioManager.stream(&"engine_whirr")
	var whine := au.get("whine") as AudioStreamPlayer3D
	_check(whine != null and whine.playing
		and whine.stream == AudioManager.stream(player.data.engine_voice)
		and au.get("engine_voice") == player.data.engine_voice,
		"motorul jucatorului canta vocea masinii lui (%s)" % player.data.engine_voice)
	var other: StringName = &"engine_kart" if player.data.engine_voice != &"engine_kart" \
		else &"engine_car"
	au.call("set_engine_voice", other)
	_check(whine.stream == AudioManager.stream(other) and whine.playing,
		"schimbarea vocii o si porneste (%s)" % other)
	au.call("set_engine_voice", &"nu_exista")
	_check(whine.stream == AudioManager.stream(&"engine_car") and whine.playing,
		"o voce necunoscuta cade pe cea implicita, nu pe liniste")
	au.call("set_engine_voice", player.data.engine_voice)

	# Ambianta pistei
	if _sab == "ambianta":
		var snd := race.track.get_node_or_null(^"Sunet")
		if snd != null:
			snd.free()
	var beds: Array[Node] = []
	_find(race.track, func(n: Node) -> bool: return n is AmbienceBed, beds)
	var bed := beds[0] as AmbienceBed if not beds.is_empty() else null
	_check(bed != null and bed.bed_player != null and bed.bed_player.playing
		and bed.bed_stream == AudioManager.stream(&"desert_bed"),
		"fondul de desert e pornit")
	var calls: Array[Node] = []
	_find(race.track, func(n: Node) -> bool: return n is AmbienceCalls, calls)
	var ravens := 0
	if not calls.is_empty():
		for s in (calls[0] as AmbienceCalls).spot_sfx:
			if s == &"raven_caw":
				ravens += 1
	_check(ravens >= 3, "corbii au locurile lor pe traseu (%d)" % ravens)

	# Hazardele pistei
	var haboobs: Array[Node] = []
	_find(race.track, func(n: Node) -> bool: return n is HaboobHazard, haboobs)
	var roar: AudioStreamPlayer3D = (haboobs[0].get("_audio") as AudioStreamPlayer3D) \
		if not haboobs.is_empty() else null
	_check(roar != null and roar.stream == AudioManager.stream(&"haboob_roar"),
		"furtuna de nisip are vuietul ei")
	var horses: Array[Node] = []
	_find(race.track, func(n: Node) -> bool:
		return n is SlidingHazard and (n as SlidingHazard).contact_sfx == &"horse_neigh", horses)
	_check(horses.size() == 4, "cei patru cai de pe traversari necheaza la contact (%d)" % horses.size())
	_check(AudioManager.EVENT_SFX.has(&"horse_neigh"),
		"nechezatul e in tabelul de contact al hazardelor")

	# Semnalele de cursa
	for _f in 6:
		await get_tree().physics_frame
	race.set_physics_process(false)
	AudioManager.sfx_log.clear()
	race.call("_on_player_lap", 1)
	_check(_logged(&"lap_chime") and not _logged(&"final_lap"),
		"turul terminat are semnalul lui")
	AudioManager.sfx_log.clear()
	race.call("_on_player_lap", GameState.total_laps - 1)
	_check(_logged(&"final_lap") and not _logged(&"lap_chime"),
		"ultimul tur e anuntat de clopot")
	AudioManager.sfx_log.clear()
	player.respawned.emit(player)
	_check(_logged(&"respawn_pop"), "repunerea se aude")

	# Pauza
	var ui: UiSounds = AudioManager.ui
	ui.fired.clear()
	race.hud.call("_open_pause")
	await _frames(3)
	_check(get_tree().paused and _last_ui() == &"ui_pause", "intrarea in pauza se aude")
	race.hud.call("_close_pause")
	await _frames(3)
	# Un sunet de interfata pornit chiar inainte de pauza nu ingheata odata cu arborele
	# (altfel s-ar auzi restul lui la reluare).
	if _sab == "pauza":
		ui.process_mode = Node.PROCESS_MODE_PAUSABLE
	ui.play(&"finish_sting")
	var voice := ui.get_child(((ui.get("_next") as int) + UiSounds.VOICES - 1) % UiSounds.VOICES) \
		as AudioStreamPlayer
	get_tree().paused = true
	await _frames(3)
	_check(voice.playing and not voice.stream_paused,
		"un sunet de interfata pornit inainte de pauza nu ingheata")
	get_tree().paused = false
	voice.stop()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	await _frames(2)

	# Finisul
	AudioManager.sfx_log.clear()
	race._race_clock = 60.0
	race._progress[0].finish_t = race._race_clock
	race.call("_finish_race")
	_check(_logged(&"finish_sting") and not _logged(&"lap_chime"), "finisul are fanfara lui")
	race.queue_free()
	await _frames(2)
	AudioManager.stop_music(0.0)
	AudioManager.music.library = real_library
