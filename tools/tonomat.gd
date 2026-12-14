extends Control
## TONOMATUL: toate sunetele jocului intr-un singur loc, pentru urechea dezvoltatorului.
## Sondele de sunet verifica doar cablajul (headless n-are iesire audio); cum SUNA se judeca aici.
## Ruleaza CU fereastra:
##
##   godot --path . res://tools/Tonomat.tscn
##
## Lista vine din tools/audio/catalog.json: cele 74 de fisiere pe categorii, scenariile compuse
## (impactul si aterizarea prin AudioManager.plan_impact / plan_land, deci exact amestecul din
## joc) si lista de locuri MUTE din joc. Fiecare sunet se asculta BRUT (fisierul, 0 dB) si CA IN
## JOC (volumul, inaltimea, bucla si bus-ul din joc, la trei intensitati). Nivelurile sunt fara
## atenuarea de distanta: un hazard se aude aici mai tare decat de pe pista.
##
## CANDIDATII AI: fisierele generate de tools/audio/genereaza.py (in afara repo-ului, in
## D:/GameDev/audio_candidati sau in $AUDIO_CANDIDATI) apar ca o categorie in plus, fiecare
## cu promptul din fisa lui. Se asculta langa sunetul din joc pe care l-ar inlocui si se
## marcheaza IL ALEG / RESPINS; cel ales se aduce in joc cu tools/audio/ingest.py.
##
## Verdictul per sunet (PASTREZ / INLOCUIESC / DE REGLAT, sau VREAU SUNET / LAS MUT la locurile
## mute) si nota libera se scriu la fiecare schimbare in docs/audio/triere.json. Din fisierul
## ala iese lista de sunete de generat.
##
## `-- --captura=<cale.png>`: se auto-verifica (alege un sunet, il porneste ca in joc, tipareste
## starea playerului), salveaza o captura a ferestrei si iese. `--rand=<bucata de cheie>` alege
## alt rand decat vantul. Pentru cine modifica unealta.
##
## Taste (cand cursorul nu e in caseta de nota): sus/jos = alt sunet, Enter/Space = ca in joc
## (mediu), B = brut, Z / X / C = incet / mediu / tare, Backspace = stop, 1 / 2 / 3 = verdict.

const CATALOG_PATH := "res://tools/audio/catalog.json"
const AUDIO_DIR := "res://assets/audio/"
const TRIERE_PATH := "res://docs/audio/triere.json"
## Cele trei intensitati: unde pe plaja [incet, tare] din catalog se aseaza fiecare buton.
const LEVELS: Array = [["Incet", 0.3], ["Mediu", 0.65], ["Tare", 1.0]]
const VERDICTS_SOUND: Array = [["pastrez", "1  PASTREZ"], ["inlocuiesc", "2  INLOCUIESC"],
	["reglat", "3  DE REGLAT"]]
const VERDICTS_MUTE: Array = [["vreau", "1  VREAU SUNET"], ["las_mut", "2  LAS MUT"]]
const VERDICTS_CANDIDATE: Array = [["ales", "1  IL ALEG"], ["respins", "2  RESPINS"]]
const CANDIDATES_DEFAULT := "D:/GameDev/audio_candidati"
## Cat dureaza un sens al baleiajului de inaltime (s).
const SWEEP_S := 4.0
const MARKS: Dictionary = {"": "[   ]", "pastrez": "[ok ]", "inlocuiesc": "[ X ]",
	"reglat": "[ ~ ]", "vreau": "[ + ]", "las_mut": "[ - ]", "ales": "[>>>]", "respins": "[no ]"}
const VERDICT_NAMES: Dictionary = {"pastrez": "PASTREZ", "inlocuiesc": "INLOCUIESC",
	"reglat": "DE REGLAT", "vreau": "VREAU SUNET", "las_mut": "LAS MUT", "ales": "IL ALEG",
	"respins": "RESPINS"}
## Sursa sunetelor VECHI (sintetizate din cod). Dezvoltatorul le inlocuieste pe toate cu sunete
## generate (13 dec 2026), deci tonomatul arata la fiecare cat de departe e inlocuirea.
const OLD_SOURCE := "tools/generate_sfx"
const STATE_TAGS: Dictionary = {"ai": "ELEVENLABS", "ales": "VECHI -> AI ales",
	"neales": "VECHI -> AI de ales", "fara": "VECHI -> fara candidat"}
const STATE_COLORS: Dictionary = {"ai": Color(0.55, 0.95, 0.6), "ales": Color(0.6, 0.85, 1.0),
	"neales": Color(1.0, 0.85, 0.45), "fara": Color(0.62, 0.62, 0.66)}
const VOICES: int = 8

var _categories: Array = []
var _rows: Array[Dictionary] = []
## Indicii din `_rows` care trec de filtre, in ordinea listei.
var _shown: Array[int] = []
## cheie -> {"verdict": String, "nota": String}
var _triere: Dictionary = {}
var _current: int = -1
var _player: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
## Creste la fiecare Stop: secventele in curs se opresc singure cand il vad schimbat.
var _gen: int = 0
## Baleiajul in curs (vezi `_play_sweep`) si ultimul nivel la care a fost ascultat un candidat.
var _sweep: Tween
var _last_level: int = 1
## Streamurile candidatilor, incarcate de pe disc la prima ascultare (cale -> AudioStream).
var _candidate_streams: Dictionary = {}
## Candidatii fiecarui sunet sau loc mut: cheia randului -> indici in `_rows`.
var _cands_for: Dictionary = {}

var _list: ItemList
var _cat_filter: OptionButton
var _track_filter: OptionButton
var _verdict_filter: OptionButton
var _progress: Label
var _title: Label
var _meta: Label
var _where: Label
var _code: Label
var _play_box: HFlowContainer
var _old_loop: CheckBox
var _verdict_box: HFlowContainer
var _note: LineEdit
var _status: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Butoanele tonomatului nu clicaie: aici se asculta altceva.
	AudioManager.ui.enabled = false
	_player = AudioStreamPlayer.new()
	add_child(_player)
	for i in VOICES:
		var v := AudioStreamPlayer.new()
		v.bus = &"SFX"
		add_child(v)
		_voices.append(v)
	_load_catalog()
	_load_candidates()
	_load_triere()
	_build_ui()
	_refill()
	if not _shown.is_empty():
		_list.select(0)
		_show(_shown[0])
	_list.grab_focus()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--captura="):
			_capture.call_deferred(a.trim_prefix("--captura="))


func _capture(path: String) -> void:
	for _f in 5:
		await get_tree().process_frame
	var want := "wind_loop.wav"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rand="):
			want = a.trim_prefix("--rand=")
	var at := -1
	for i in _shown.size():
		if String(_rows[_shown[i]]["key"]).contains(want):
			at = i
			break
	if at >= 0:
		_list.select(at)
		_list.ensure_current_is_visible()
		_show(_shown[at])
		_play_level(1)
	for _f in 10:
		await get_tree().process_frame
	var wav := _player.stream as AudioStreamWAV
	print("CAPTURA: randuri %d, canta %s, %s, %.1f dB, inaltime %.2f, bus %s, bucla pe %d din %d cadre" % [
		_rows.size(), _player.playing, _title.text, _player.volume_db, _player.pitch_scale,
		_player.bus, wav.loop_end if wav != null else -1,
		roundi(wav.get_length() * wav.mix_rate) if wav != null else -1])
	if OS.get_cmdline_user_args().has("--baleiaj"):
		_play_sweep()
		await get_tree().create_timer(1.0).timeout
		print("CAPTURA: baleiaj dupa 1 s: canta %s, inaltime %.2f, %.1f dB, bucla %s" % [
			_player.playing, _player.pitch_scale, _player.volume_db,
			(_player.stream as AudioStreamMP3).loop if _player.stream is AudioStreamMP3 else false])
	# dus-intors pe verdict: scris pe disc, citit inapoi, sters
	var key := String(_rows[_current]["key"])
	var before := _verdict_of(_rows[_current])
	var round_trip := before != ""
	if before == "":
		_set_verdict("reglat")
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(
			ProjectSettings.globalize_path(TRIERE_PATH)))
		var on_disk := saved is Dictionary and String((((saved as Dictionary).get("verdicte", {})
			as Dictionary).get(key, {}) as Dictionary).get("verdict", "")) == "reglat"
		_set_verdict("reglat")
		saved = JSON.parse_string(FileAccess.get_file_as_string(
			ProjectSettings.globalize_path(TRIERE_PATH)))
		round_trip = on_disk and saved is Dictionary \
			and not ((saved as Dictionary).get("verdicte", {}) as Dictionary).has(key)
	print("CAPTURA: verdict scris si sters pe disc: ", round_trip)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	_stop_all()
	get_tree().quit()


# ------------------------------------------------------------------ date

func _load_catalog() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if not (parsed is Dictionary):
		push_error("Tonomat: nu pot citi " + CATALOG_PATH)
		return
	var catalog: Dictionary = parsed
	_categories = catalog.get("categorii", [])
	for sc: Dictionary in catalog.get("scenarii", []):
		_rows.append({"key": "scenariu:" + String(sc["id"]), "tip": "scenariu",
			"cat": "scenarii", "nume": String(sc["nume"]), "piste": ["toate"], "data": sc})
	for s: Dictionary in catalog.get("sunete", []):
		_rows.append({"key": String(s["fisier"]), "tip": "sunet", "cat": String(s["cat"]),
			"nume": String(s["fisier"]).get_basename(), "piste": s.get("piste", []), "data": s})
	for m: Dictionary in catalog.get("mute", []):
		_rows.append({"key": "mut:" + String(m["id"]), "tip": "mut", "cat": "mute",
			"nume": "%s: %s" % [m["grup"], m["nume"]], "piste": m.get("piste", []), "data": m})


## Candidatii generati cu AI: <radacina>/<id>/<id>_vN.(mp3|wav|ogg), cu fisa .json alaturi.
func _load_candidates() -> void:
	var root := OS.get_environment("AUDIO_CANDIDATI")
	if root == "":
		root = CANDIDATES_DEFAULT
	if not DirAccess.dir_exists_absolute(root):
		return
	var ids := DirAccess.get_directories_at(root)
	ids.sort()
	for id_dir in ids:
		var files: Array = Array(DirAccess.get_files_at(root.path_join(id_dir)))
		# ordine naturala: v2 inaintea lui v10
		files.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
		for f: String in files:
			if not (f.get_extension().to_lower() in ["mp3", "wav", "ogg"]):
				continue
			var path := root.path_join(id_dir).path_join(f)
			var sheet: Dictionary = {}
			var sheet_path := path.get_basename() + ".json"
			if FileAccess.file_exists(sheet_path):
				var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(sheet_path))
				if parsed is Dictionary:
					sheet = parsed
			_rows.append({"key": "candidat:%s/%s" % [id_dir, f], "tip": "candidat",
				"cat": "candidati", "nume": f.get_basename(), "piste": [],
				"data": {"cale": path, "id": String(id_dir), "fisa": sheet}})
			# ce inlocuieste: fisierele din `pentru` (sau un loc mut), altfel sunetul cu numele id-ului
			var targets: PackedStringArray = []
			for part in String(sheet.get("pentru", "")).split(",", false):
				targets.append(part.strip_edges())
			if targets.is_empty():
				targets.append(String(id_dir) + ".wav")
			for t in targets:
				if not _cands_for.has(t):
					_cands_for[t] = []
				(_cands_for[t] as Array).append(_rows.size() - 1)


## Unde a ajuns inlocuirea unui sunet sau umplerea unui loc mut: "ai" = fisierul din joc vine deja
## din ElevenLabs, "ales" = are un candidat ales, "neales" = are candidati dar niciunul ales,
## "fara" = n-are niciun candidat.
func _replacement_state(row: Dictionary) -> String:
	var d: Dictionary = row["data"]
	if String(row["tip"]) == "sunet" and not String(d["sursa"]).begins_with(OLD_SOURCE):
		return "ai"
	var cands: Array = _cands_for.get(String(row["key"]), [])
	if cands.is_empty():
		return "fara"
	for i: int in cands:
		if _verdict_of(_rows[i]) == "ales":
			return "ales"
	return "neales"


## Candidatii unui sunet, pe scurt: cei alesi pe nume, altfel cati sunt.
func _replacement_text(row: Dictionary) -> String:
	var cands: Array = _cands_for.get(String(row["key"]), [])
	var chosen: PackedStringArray = []
	for i: int in cands:
		if _verdict_of(_rows[i]) == "ales":
			chosen.append(String(_rows[i]["nume"]))
	if not chosen.is_empty():
		return "AI ales: " + ", ".join(chosen)
	return "niciun candidat AI" if cands.is_empty() else "%d candidati AI, niciunul ales" % cands.size()


func _candidate_stream(path: String) -> AudioStream:
	if _candidate_streams.has(path):
		return _candidate_streams[path]
	var snd: AudioStream = null
	match path.get_extension().to_lower():
		"mp3":
			snd = AudioStreamMP3.load_from_file(path)
		"wav":
			snd = AudioStreamWAV.load_from_file(path)
		"ogg":
			snd = AudioStreamOggVorbis.load_from_file(path)
	_candidate_streams[path] = snd
	return snd


func _load_triere() -> void:
	var path_abs := ProjectSettings.globalize_path(TRIERE_PATH)
	if not FileAccess.file_exists(path_abs):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path_abs))
	if parsed is Dictionary and (parsed as Dictionary).get("verdicte") is Dictionary:
		_triere = (parsed as Dictionary)["verdicte"]


func _save_triere() -> void:
	var path_abs := ProjectSettings.globalize_path(TRIERE_PATH)
	DirAccess.make_dir_recursive_absolute(path_abs.get_base_dir())
	# Se pastreaza si cheile fara rand in sesiunea asta: verdictul pe un candidat nu are voie sa
	# dispara fiindca tonomatul a fost deschis o data fara folderul candidatilor.
	var kept: Dictionary = {}
	for key: String in _triere:
		var e: Dictionary = _triere[key]
		if String(e.get("verdict", "")) != "" or String(e.get("nota", "")) != "":
			kept[key] = {"verdict": String(e.get("verdict", "")), "nota": String(e.get("nota", ""))}
	var out := {
		"_despre": "Verdictele dezvoltatorului, scrise de tools/Tonomat.tscn. Cheia e fisierul din assets/audio/, `scenariu:<id>` sau `mut:<id>` din tools/audio/catalog.json. Verdicte: pastrez, inlocuiesc, reglat (sunete); vreau, las_mut (locuri mute).",
		"verdicte": kept,
	}
	var f := FileAccess.open(path_abs, FileAccess.WRITE)
	if f == null:
		_status.text = "NU pot scrie " + path_abs
		return
	f.store_string(JSON.stringify(out, "\t") + "\n")
	f.close()


func _verdict_of(row: Dictionary) -> String:
	return String((_triere.get(String(row["key"]), {}) as Dictionary).get("verdict", ""))


func _stream_of(file: String) -> AudioStream:
	return load(AUDIO_DIR + file) as AudioStream


# ------------------------------------------------------------------ interfata

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.12, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 12)
	root.add_child(top)
	_cat_filter = OptionButton.new()
	_cat_filter.add_item("Toate categoriile")
	_cat_filter.set_item_metadata(0, "")
	_cat_filter.add_item("Scenarii: cum se aude la volan")
	_cat_filter.set_item_metadata(1, "scenarii")
	for c: Dictionary in _categories:
		_cat_filter.add_item(String(c["nume"]))
		_cat_filter.set_item_metadata(_cat_filter.item_count - 1, String(c["id"]))
	_cat_filter.add_item("MUT acum (de facut)")
	_cat_filter.set_item_metadata(_cat_filter.item_count - 1, "mute")
	for row in _rows:
		if String(row["tip"]) == "candidat":
			_cat_filter.add_item("Candidati AI (de ales)")
			_cat_filter.set_item_metadata(_cat_filter.item_count - 1, "candidati")
			break
	_cat_filter.item_selected.connect(_on_filter)
	top.add_child(_cat_filter)
	_track_filter = OptionButton.new()
	_track_filter.add_item("Toate pistele")
	_track_filter.set_item_metadata(0, "")
	var tracks: Dictionary = {}
	for row in _rows:
		for t: Variant in row["piste"]:
			if String(t) != "toate":
				tracks[String(t)] = true
	var track_names: Array = tracks.keys()
	track_names.sort()
	for t: String in track_names:
		_track_filter.add_item("Doar " + t)
		_track_filter.set_item_metadata(_track_filter.item_count - 1, t)
	_track_filter.item_selected.connect(_on_filter)
	top.add_child(_track_filter)
	_verdict_filter = OptionButton.new()
	for pair: Array in [["", "Orice verdict"], ["-", "Netriate"], ["pastrez", "PASTREZ"],
			["inlocuiesc", "INLOCUIESC"], ["reglat", "DE REGLAT"], ["vreau", "VREAU SUNET"],
			["las_mut", "LAS MUT"], ["ales", "IL ALEG"], ["respins", "RESPINS"],
			["~fara", "VECHI: fara candidat AI"], ["~neales", "VECHI: AI de ales"],
			["~ales", "VECHI: AI ales"], ["~ai", "Deja din ElevenLabs"]]:
		_verdict_filter.add_item(String(pair[1]))
		_verdict_filter.set_item_metadata(_verdict_filter.item_count - 1, String(pair[0]))
	_verdict_filter.item_selected.connect(_on_filter)
	top.add_child(_verdict_filter)
	_progress = Label.new()
	top.add_child(_progress)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(430, 0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_stretch_ratio = 0.8
	_list.allow_search = false # literele sunt scurtaturi, nu cautare
	_list.item_selected.connect(_on_item_selected)
	_list.item_activated.connect(func(_i: int) -> void: _play_level(1))
	split.add_child(_list)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 10)
	scroll.add_child(panel)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_title)
	_meta = Label.new()
	_meta.modulate = Color(0.75, 0.8, 0.9)
	_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_meta)
	_where = Label.new()
	_where.add_theme_font_size_override("font_size", 20)
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_where)
	_code = Label.new()
	_code.modulate = Color(0.6, 0.62, 0.66)
	_code.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_code)
	panel.add_child(HSeparator.new())
	_play_box = HFlowContainer.new()
	_play_box.add_theme_constant_override("h_separation", 8)
	panel.add_child(_play_box)
	_old_loop = CheckBox.new()
	_old_loop.text = "Bucla veche, taiata la 20% (cum suna jocul inainte de reparatie)"
	_old_loop.focus_mode = Control.FOCUS_NONE
	panel.add_child(_old_loop)
	panel.add_child(HSeparator.new())
	_verdict_box = HFlowContainer.new()
	_verdict_box.add_theme_constant_override("h_separation", 8)
	panel.add_child(_verdict_box)
	_note = LineEdit.new()
	_note.placeholder_text = "Nota (optional): ce nu-ti place, cum ai vrea sa sune. Enter = gata."
	_note.text_changed.connect(_on_note_changed)
	_note.text_submitted.connect(func(_t: String) -> void: _list.grab_focus())
	panel.add_child(_note)
	_status = Label.new()
	_status.modulate = Color(0.6, 0.62, 0.66)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "Alege un sunet din lista."
	panel.add_child(_status)
	var help := Label.new()
	help.modulate = Color(0.5, 0.52, 0.56)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.text = "Sus/jos = alt sunet · Enter = ca in joc (mediu) · B = brut · Z X C = incet, mediu, tare · Backspace = stop · 1 2 3 = verdict (a doua apasare il sterge).\nVerdictele se salveaza singure in docs/audio/triere.json. Nivelurile sunt cele din joc, fara atenuarea de distanta: hazardele se aud aici mai tare decat de pe pista."
	panel.add_child(help)


func _button(text: String, action: Callable, box: Container) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE # focusul ramane pe lista: tastele merg mereu
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(action)
	box.add_child(b)
	return b


func _row_label(row: Dictionary) -> String:
	var text := "%s  %s" % [MARKS.get(_verdict_of(row), "[   ]"), row["nume"]]
	if String(row["tip"]) == "sunet":
		var snd := _stream_of(String(row["key"]))
		if snd != null:
			text += "   %.2f s%s" % [snd.get_length(),
				"  (bucla)" if bool((row["data"] as Dictionary)["bucla"]) else ""]
		text += "    %s" % STATE_TAGS[_replacement_state(row)]
	elif String(row["tip"]) == "mut":
		if _cands_for.has(String(row["key"])):
			text += "    -> %s" % _replacement_text(row)
	elif String(row["tip"]) == "candidat":
		text = "%s  AI: %s" % [MARKS.get(_verdict_of(row), "[   ]"), row["nume"]]
	return text


func _refill() -> void:
	var cat := String(_cat_filter.get_selected_metadata())
	var track := String(_track_filter.get_selected_metadata())
	var verdict := String(_verdict_filter.get_selected_metadata())
	_shown.clear()
	_list.clear()
	for i in _rows.size():
		var row := _rows[i]
		if cat != "" and String(row["cat"]) != cat:
			continue
		if track != "" and not (row["piste"] as Array).has(track):
			continue
		var v := _verdict_of(row)
		if verdict.begins_with("~"):
			# filtrele de stare: cat de departe e inlocuirea sunetelor vechi
			if String(row["tip"]) != "sunet" or _replacement_state(row) != verdict.trim_prefix("~"):
				continue
		elif (verdict == "-" and v != "") or (verdict != "" and verdict != "-" and v != verdict):
			continue
		_shown.append(i)
		_list.add_item(_row_label(row))
		if String(row["tip"]) == "sunet":
			_list.set_item_custom_fg_color(_list.item_count - 1, STATE_COLORS[_replacement_state(row)])
	_update_progress()


## Numaratoarea de sus: cate din sunetele jocului vin deja din ElevenLabs si unde stau celelalte.
func _update_progress() -> void:
	var counts := {"ai": 0, "ales": 0, "neales": 0, "fara": 0}
	var total := 0
	for row in _rows:
		if String(row["tip"]) != "sunet":
			continue
		total += 1
		counts[_replacement_state(row)] += 1
	_progress.text = "%d sunete: din ElevenLabs %d · vechi cu AI ales %d · cu AI de ales %d · fara candidat %d · in lista %d" % [
		total, counts["ai"], counts["ales"], counts["neales"], counts["fara"], _shown.size()]


func _on_filter(_i: int) -> void:
	var keep := _current
	_refill()
	var at := _shown.find(keep)
	if at < 0 and not _shown.is_empty():
		at = 0
	if at >= 0:
		_list.select(at)
		_list.ensure_current_is_visible()
		_show(_shown[at])
	_list.grab_focus()


func _on_item_selected(i: int) -> void:
	_show(_shown[i])


func _show(row_index: int) -> void:
	_stop_all()
	_current = row_index
	var row := _rows[row_index]
	var d: Dictionary = row["data"]
	var tip := String(row["tip"])
	_title.text = String(row["nume"])
	_where.text = String(d.get("unde", ""))
	for c in _play_box.get_children():
		c.queue_free()
	for c in _verdict_box.get_children():
		c.queue_free()
	_old_loop.visible = false
	if tip == "sunet":
		var snd := _stream_of(String(d["fisier"]))
		var db: Array = d["db"]
		var pitch: Array = d["pitch"]
		var tracks: Array = d["piste"]
		_meta.text = "%s · %.2f s · %s · bus %s · in joc %s dB, inaltime %s · %s" % [
			d["fisier"], snd.get_length() if snd != null else 0.0,
			"BUCLA (se opreste cu Stop)" if bool(d["bucla"]) else "o data",
			d["bus"], _range_text(db), _range_text(pitch),
			"nicio pista" if tracks.is_empty() else ", ".join(PackedStringArray(tracks))]
		_code.text = "%s  ·  %s\nCod: %s      Generat de: %s · %s" % [
			"DIN ELEVENLABS" if _replacement_state(row) == "ai" else "SUNET VECHI, sintetizat din cod",
			_replacement_text(row), d["cod"], d["sursa"], d["licenta"]]
		_button("B  Brut (fisierul)", _play_raw, _play_box)
		for i in LEVELS.size():
			_button("%s  Ca in joc: %s" % ["ZXC"[i], String((LEVELS[i] as Array)[0]).to_lower()],
				_play_level.bind(i), _play_box)
		_old_loop.visible = bool(d["bucla"])
	elif tip == "scenariu":
		_meta.text = "Scenariu compus din mai multe fisiere, la nivelurile din joc."
		_code.text = ""
		if String(d["tip"]) == "secventa":
			_button("Enter  Reda", _play_level.bind(1), _play_box)
		else:
			for i in LEVELS.size():
				_button("%s  %s" % ["ZXC"[i], (LEVELS[i] as Array)[0]], _play_level.bind(i), _play_box)
	elif tip == "candidat":
		var sheet: Dictionary = d["fisa"]
		var request: Dictionary = sheet.get("cerere", {})
		var snd := _candidate_stream(String(d["cale"]))
		_meta.text = "CANDIDAT generat cu AI · %.2f s%s · pentru: %s · %s, plan %s, %s" % [
			snd.get_length() if snd != null else 0.0,
			" · cerut ca bucla" if bool(request.get("loop", false)) else "",
			sheet.get("pentru", "?"), sheet.get("unealta", "fara fisa"),
			sheet.get("plan", "?"), String(sheet.get("data", "?")).left(10)]
		_where.text = String(request.get("text", request.get("prompt", "(candidatul n-are fisa)")))
		_code.text = String(d["cale"])
		var target := _target_of(d)
		if target.is_empty():
			_button("Enter  Asculta candidatul", _play_level.bind(1), _play_box)
		else:
			# Candidatul se judeca la nivelul si inaltimea la care l-ar reda JOCUL: o bucla de
			# motor care suna bine bruta poate suna intinsa la 0,62x sau la 1,95x.
			for i in LEVELS.size():
				_button("%s  Candidat, ca in joc: %s" % ["ZXC"[i],
					String((LEVELS[i] as Array)[0]).to_lower()], _play_level.bind(i), _play_box)
			_button("B  Ce e ACUM in joc (%s)" % target["fisier"], _play_raw, _play_box)
			if _sweepable(target):
				_button("S  Baleiaj incet-tare", _play_sweep, _play_box)
				_button("D  Baleiaj: ce e acum", _play_sweep.bind(true), _play_box)
	else:
		var tracks: Array = d.get("piste", [])
		_meta.text = "MUT ACUM: nu exista niciun sunet aici.%s" % (
			"" if tracks.is_empty() else "  Piste: " + ", ".join(PackedStringArray(tracks)))
		_code.text = "Marcheaza ce vrei sa se auda; din asta iese lista de generat."
	if tip != "mut":
		_button("Backspace  Stop", _stop_all, _play_box)
	for pair: Array in _verdict_set(tip):
		var b := _button(String(pair[1]), _set_verdict.bind(String(pair[0])), _verdict_box)
		b.toggle_mode = true
		b.set_meta(&"verdict", String(pair[0]))
	_note.text = String((_triere.get(String(row["key"]), {}) as Dictionary).get("nota", ""))
	_refresh_verdict_buttons()


func _verdict_set(tip: String) -> Array:
	match tip:
		"mut":
			return VERDICTS_MUTE
		"candidat":
			return VERDICTS_CANDIDATE
	return VERDICTS_SOUND


## Randul de catalog al sunetului pe care l-ar inlocui un candidat: primul fisier din `pentru`
## al fisei (lista de prompturi il numeste), altfel sunetul cu acelasi nume ca id-ul. {} cand
## candidatul e pentru un loc mut (n-are cu ce sa fie comparat).
func _target_of(d: Dictionary) -> Dictionary:
	var names: PackedStringArray = []
	for part in String((d["fisa"] as Dictionary).get("pentru", "")).split(",", false):
		names.append(part.strip_edges())
	names.append(String(d["id"]) + ".wav")
	for n in names:
		for row in _rows:
			if String(row["tip"]) == "sunet" and String(row["key"]) == n:
				return row["data"]
	return {}


## O bucla careia jocul ii misca inaltimea sau volumul (motor, vant, scrasnet, rulare).
func _sweepable(target: Dictionary) -> bool:
	var db: Array = target["db"]
	var pitch: Array = target["pitch"]
	return bool(target["bucla"]) and (not is_equal_approx(float(db[0]), float(db[1]))
		or not is_equal_approx(float(pitch[0]), float(pitch[1])))


## Cat se ridica un candidat ca varful lui sa ajunga la -1 dBFS, ca dupa ingest.py. Candidatii
## vin la niveluri foarte diferite (un vant la -24 dBFS, un impact la -1); fara asta, cel incet
## pierde pe nedrept. `varf_db` e scris in fisa de tools/audio/genereaza.py.
func _candidate_gain(d: Dictionary) -> float:
	var sheet: Dictionary = d["fisa"]
	if not sheet.has("varf_db"):
		return 0.0
	return clampf(-1.0 - float(sheet["varf_db"]), 0.0, 30.0)


## Streamul unui candidat, pus sau nu in bucla.
func _candidate_looped(d: Dictionary, loop: bool) -> AudioStream:
	var snd := _candidate_stream(String(d["cale"]))
	if snd is AudioStreamMP3:
		(snd as AudioStreamMP3).loop = loop
	elif snd is AudioStreamOggVorbis:
		(snd as AudioStreamOggVorbis).loop = loop
	elif snd is AudioStreamWAV:
		if loop:
			AudioManager.loop_whole(snd)
		else:
			(snd as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	return snd


func _range_text(pair: Array) -> String:
	var a := float(pair[0])
	var b := float(pair[1])
	return ("%s" % snappedf(a, 0.01)) if is_equal_approx(a, b) \
		else "%s … %s" % [snappedf(a, 0.01), snappedf(b, 0.01)]


func _refresh_verdict_buttons() -> void:
	if _current < 0:
		return
	var v := _verdict_of(_rows[_current])
	for c in _verdict_box.get_children():
		var b := c as Button
		if b != null and not b.is_queued_for_deletion():
			b.set_pressed_no_signal(String(b.get_meta(&"verdict", "")) == v)


# ------------------------------------------------------------------ verdict

func _set_verdict(verdict: String) -> void:
	if _current < 0:
		return
	var row := _rows[_current]
	var key := String(row["key"])
	var e: Dictionary = _triere.get(key, {})
	# a doua apasare pe acelasi verdict il sterge
	e["verdict"] = "" if String(e.get("verdict", "")) == verdict else verdict
	_triere[key] = e
	_save_triere()
	_refresh_verdict_buttons()
	var at := _shown.find(_current)
	if at >= 0:
		_list.set_item_text(at, _row_label(row))
	_update_progress()
	_status.text = "%s: %s  (salvat in docs/audio/triere.json)" % [row["nume"],
		VERDICT_NAMES.get(String(e["verdict"]), "fara verdict")]


func _on_note_changed(text: String) -> void:
	if _current < 0:
		return
	var key := String(_rows[_current]["key"])
	var e: Dictionary = _triere.get(key, {})
	e["nota"] = text
	_triere[key] = e
	_save_triere()


# ------------------------------------------------------------------ redare

func _stop_all() -> void:
	_gen += 1
	if _sweep != null:
		_sweep.kill()
		_sweep = null
	_player.stop()
	for v in _voices:
		v.stop()
	for p: AudioStreamPlayer in AudioManager.get("_pool"):
		p.stop()


func _start(player: AudioStreamPlayer, snd: AudioStream, db: float, pitch: float,
		bus: StringName) -> void:
	if snd == null:
		return
	player.stream = snd
	player.volume_db = db
	player.pitch_scale = maxf(pitch, 0.05)
	player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	player.play()


## Streamul de redat pentru un rand de sunet: cel din joc, sau — cu bifa — o copie cu bucla
## taiata ca inainte de reparatie (`data.size() / 2` cadre pe un fisier comprimat QOA).
func _stream_for_play(d: Dictionary) -> AudioStream:
	var snd := _stream_of(String(d["fisier"]))
	var wav := snd as AudioStreamWAV
	if wav == null or not bool(d["bucla"]) or not _old_loop.button_pressed:
		return snd
	var old := wav.duplicate() as AudioStreamWAV
	@warning_ignore("integer_division")
	old.loop_end = wav.data.size() / 2
	return old


func _play_raw() -> void:
	if _current < 0:
		return
	if String(_rows[_current]["tip"]) == "candidat":
		# langa un candidat, B = sunetul din joc pe care l-ar inlocui, la ACELASI nivel la care
		# a fost ascultat ultima oara candidatul (altfel comparatia e intre doua lucruri diferite)
		var target := _target_of(_rows[_current]["data"])
		if not target.is_empty():
			_stop_all()
			var t := float((LEVELS[_last_level] as Array)[1])
			var db := lerpf(float((target["db"] as Array)[0]), float((target["db"] as Array)[1]), t)
			var pitch := lerpf(float((target["pitch"] as Array)[0]), float((target["pitch"] as Array)[1]), t)
			_start(_player, _stream_of(String(target["fisier"])), db, pitch, StringName(String(target["bus"])))
			_status.text = "%s: ce e ACUM in joc, %s — %.1f dB, inaltime %.2f" % [target["fisier"],
				String((LEVELS[_last_level] as Array)[0]).to_lower(), db, pitch]
		return
	if String(_rows[_current]["tip"]) != "sunet":
		return
	_stop_all()
	var d: Dictionary = _rows[_current]["data"]
	_start(_player, _stream_for_play(d), 0.0, 1.0, &"Master")
	_status.text = "%s: brut, 0 dB, inaltime 1" % d["fisier"]


func _play_level(level: int) -> void:
	if _current < 0:
		return
	var row := _rows[_current]
	var d: Dictionary = row["data"]
	var tip := String(row["tip"])
	if tip == "mut":
		return
	_stop_all()
	if tip == "candidat":
		var request: Dictionary = (d["fisa"] as Dictionary).get("cerere", {})
		var target := _target_of(d)
		if target.is_empty():
			_start(_player, _candidate_looped(d, bool(request.get("loop", false))),
				-6.0 + _candidate_gain(d), 1.0,
				&"Music" if String((d["fisa"] as Dictionary).get("tip", "")) == "muzica" else &"SFX")
			_status.text = "%s: candidat, -6 dB (neprelucrat: ingest.py il taie si il egalizeaza)" % row["nume"]
			return
		_last_level = level
		var lt := float((LEVELS[level] as Array)[1])
		var cdb := lerpf(float((target["db"] as Array)[0]), float((target["db"] as Array)[1]), lt)
		var cpitch := lerpf(float((target["pitch"] as Array)[0]), float((target["pitch"] as Array)[1]), lt)
		_start(_player, _candidate_looped(d, bool(target["bucla"])), cdb + _candidate_gain(d), cpitch,
			StringName(String(target["bus"])))
		_status.text = "%s: candidat ca in joc, %s — %.1f dB, inaltime %.2f (nivelul e al sunetului vechi; se regleaza la aducerea in joc)" % [
			row["nume"], String((LEVELS[level] as Array)[0]).to_lower(), cdb, cpitch]
		return
	var level_name := String((LEVELS[level] as Array)[0]).to_lower()
	if tip == "sunet":
		var t := float((LEVELS[level] as Array)[1])
		var db_pair: Array = d["db"]
		var pitch_pair: Array = d["pitch"]
		var db := lerpf(float(db_pair[0]), float(db_pair[1]), t)
		var pitch := lerpf(float(pitch_pair[0]), float(pitch_pair[1]), t)
		_start(_player, _stream_for_play(d), db, pitch, StringName(String(d["bus"])))
		_status.text = "%s: ca in joc, %s — %.1f dB, inaltime %.2f, bus %s" % [
			d["fisier"], level_name, db, pitch, d["bus"]]
		return
	match String(d["tip"]):
		"impact":
			var strength := float((d["valori"] as Array)[level])
			var names: PackedStringArray = []
			for e: Dictionary in AudioManager.plan_impact(StringName(String(d["kind"])), strength):
				AudioManager.call(&"_play_2d", e["name"], float(e["pitch"]), float(e["db"]))
				names.append("%s %.0f dB" % [e["name"], float(e["db"])])
			_status.text = "Impact la %.0f m/s: %s" % [strength, ", ".join(names)]
		"aterizare":
			var fall := float((d["valori"] as Array)[level])
			var names: PackedStringArray = []
			for e: Dictionary in AudioManager.play_land(fall):
				names.append("%s %.0f dB" % [e["name"], float(e["db"])])
			_status.text = "Aterizare la %.0f m/s: %s" % [fall, ", ".join(names)]
		"secventa":
			var steps: Array = d["pasi"]
			for i in steps.size():
				_step_later(_gen, steps[i], _voices[i % _voices.size()])
			_status.text = "%s" % d["nume"]


## Baleiajul: bucla urca de la capatul „incet" la cel „tare" al jocului si inapoi, la nesfarsit.
## E testul unei bucle de motor: se aude daca tine pe toata plaja, nu doar la mijloc.
## `current` = sunetul de acum din joc in locul candidatului (aceeasi miscare, de comparat).
func _play_sweep(current: bool = false) -> void:
	if _current < 0 or String(_rows[_current]["tip"]) != "candidat":
		return
	var d: Dictionary = _rows[_current]["data"]
	var target := _target_of(d)
	if target.is_empty() or not _sweepable(target):
		return
	_stop_all()
	var db: Array = target["db"]
	var pitch: Array = target["pitch"]
	var snd := _stream_of(String(target["fisier"])) if current else _candidate_looped(d, true)
	var gain := 0.0 if current else _candidate_gain(d)
	_start(_player, snd, float(db[0]) + gain, float(pitch[0]), StringName(String(target["bus"])))
	_sweep = create_tween().set_loops()
	_sweep.tween_property(_player, ^"pitch_scale", float(pitch[1]), SWEEP_S)
	_sweep.parallel().tween_property(_player, ^"volume_db", float(db[1]) + gain, SWEEP_S)
	_sweep.tween_property(_player, ^"pitch_scale", float(pitch[0]), SWEEP_S)
	_sweep.parallel().tween_property(_player, ^"volume_db", float(db[0]) + gain, SWEEP_S)
	_status.text = "%s: baleiaj, inaltime %s, %s dB, %.0f s pe sens" % [
		target["fisier"] if current else _rows[_current]["nume"], _range_text(pitch),
		_range_text(db), SWEEP_S]


## Un pas de secventa: [nume, dB, inaltime, pornire_s] sau, pentru o bucla,
## [nume, dB, inaltime, pornire_s, durata_s].
func _step_later(gen: int, step: Array, voice: AudioStreamPlayer) -> void:
	var at := float(step[3])
	if at > 0.0:
		await get_tree().create_timer(at).timeout
	if gen != _gen:
		return
	_start(voice, _stream_of(String(step[0]) + ".wav"), float(step[1]), float(step[2]), &"SFX")
	if step.size() > 4:
		await get_tree().create_timer(float(step[4])).timeout
		if gen == _gen:
			voice.stop()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var handled := true
	match key.keycode:
		KEY_B:
			_play_raw()
		KEY_Z:
			_play_level(0)
		KEY_X, KEY_SPACE:
			_play_level(1)
		KEY_C:
			_play_level(2)
		KEY_S:
			_play_sweep()
		KEY_D:
			_play_sweep(true)
		KEY_BACKSPACE:
			_stop_all()
		KEY_1, KEY_2, KEY_3:
			if _current >= 0:
				var set_: Array = _verdict_set(String(_rows[_current]["tip"]))
				var idx := int(key.keycode) - int(KEY_1)
				if idx < set_.size():
					_set_verdict(String((set_[idx] as Array)[0]))
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()
