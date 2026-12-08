extends Node
## SONDA CATALOGULUI DE SUNETE (tools/audio/catalog.json). Trei contracte, fiecare cu sabotaj:
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeAudioCatalog.tscn
##       [-- --sabotaj=catalog|licenta|bucla|oneshot]
##
## 1. REGISTRU. Orice fisier din assets/audio/ are un rand in catalog, cu sursa si licenta, si
##    apare in docs/audio_licente.md; orice rand are fisier. Un sunet adus in joc fara rand se
##    trateaza ca licenta necunoscuta (docs/audio_licente.md) — aici se prinde.
## 2. BUCLE. `bucla` din catalog e exact starea streamului dupa AudioManager._ready, iar bucla
##    acopera TOT fisierul. Pana in dec 2026 capatul buclei se calcula `data.size() / 2`
##    (corect doar pe PCM de 16 biti), iar importul comprima QOA: buclele se inchideau dupa o
##    fractiune din fisier.
## 3. O DATA INSEAMNA O DATA. play_sfx / _play_2d / play_sfx_at nu lasa un stream de bucla sa
##    cante la nesfarsit pe un player de pool (fosnetul tufei refoloseste `roll_grass`, care e
##    bucla de rulare).
##
## Headless ruleaza pe driverul audio „dummy": se verifica STAREA streamurilor si a playerelor.
## Exit 1 la orice PICAT. Fiecare `--sabotaj` trebuie sa pice.

const CATALOG_PATH := "res://tools/audio/catalog.json"
const AUDIO_DIR := "res://assets/audio/"
const DOC_PATH := "res://docs/audio_licente.md"

var _failed: bool = false
var _sab: String = ""


func _check(ok: bool, what: String) -> void:
	print("  [", "OK " if ok else "PICAT", "] ", what)
	if not ok:
		_failed = true


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sabotaj="):
			_sab = a.trim_prefix("--sabotaj=")
	print("")
	print("=== Catalogul de sunete%s ===" % ((" — SABOTAJ " + _sab) if _sab != "" else ""))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if not (parsed is Dictionary):
		_check(false, "catalogul se citeste ca JSON")
	else:
		var catalog: Dictionary = parsed
		var rows: Array = catalog.get("sunete", [])
		if _sab == "catalog":
			rows = rows.slice(1) # primul fisier ramane fara rand
		_registry(catalog, rows)
		_loops(rows)
		_one_shots()
	print("")
	print("VERDICT: ", "PROBLEMA" if _failed else "OK")
	get_tree().quit(1 if _failed else 0)


# ------------------------------------------------------------------ 1. registru

func _registry(catalog: Dictionary, rows: Array) -> void:
	print("")
	print("1. Registru: fisier <-> rand, sursa, licenta")
	var cats: Dictionary = {}
	for c: Dictionary in catalog.get("categorii", []):
		cats[String(c["id"])] = true
	var on_disk: Dictionary = {}
	for f in DirAccess.get_files_at(AUDIO_DIR):
		var ext := f.get_extension().to_lower()
		if ext in ["wav", "ogg", "mp3"]:
			on_disk[f] = true
	var in_catalog: Dictionary = {}
	var doubles: Array[String] = []
	var bad_rows: Array[String] = []
	var no_licence: Array[String] = []
	for i in rows.size():
		var r: Dictionary = rows[i]
		var f := String(r.get("fisier", ""))
		if in_catalog.has(f):
			doubles.append(f)
		in_catalog[f] = true
		var licence := String(r.get("licenta", ""))
		if _sab == "licenta" and i == 0:
			licence = ""
		if String(r.get("sursa", "")).strip_edges() == "" or licence.strip_edges() == "":
			no_licence.append(f)
		var db: Variant = r.get("db")
		var pitch: Variant = r.get("pitch")
		if not cats.has(String(r.get("cat", ""))) or String(r.get("unde", "")).strip_edges() == "" \
				or not (db is Array and (db as Array).size() == 2) \
				or not (pitch is Array and (pitch as Array).size() == 2) \
				or not (r.get("bucla") is bool) or not (r.get("piste") is Array):
			bad_rows.append(f)
	var missing: Array[String] = []
	for f: String in on_disk:
		if not in_catalog.has(f):
			missing.append(f)
	var orphans: Array[String] = []
	for f: String in in_catalog:
		if not on_disk.has(f):
			orphans.append(f)
	_check(on_disk.size() > 0, "assets/audio/ are fisiere (%d)" % on_disk.size())
	_check(missing.is_empty(), "fiecare fisier are rand in catalog%s" % _list(missing))
	_check(orphans.is_empty(), "fiecare rand are fisier%s" % _list(orphans))
	_check(doubles.is_empty(), "niciun fisier de doua ori%s" % _list(doubles))
	_check(no_licence.is_empty(), "fiecare rand are sursa si licenta%s" % _list(no_licence))
	_check(bad_rows.is_empty(), "fiecare rand e complet (categorie, unde, db, pitch, bucla, piste)%s"
		% _list(bad_rows))
	var doc := FileAccess.get_file_as_string(DOC_PATH)
	var undocumented: Array[String] = []
	for f: String in in_catalog:
		if doc.find("`" + f + "`") < 0:
			undocumented.append(f)
	_check(undocumented.is_empty(), "fiecare fisier apare in docs/audio_licente.md%s"
		% _list(undocumented))
	# Muzica nu sta in dictionarele de efecte: e „folosita" daca biblioteca de muzica o are.
	var in_music: Dictionary = {}
	var lib: MusicLibrary = AudioManager.music.library if AudioManager.music != null else null
	if lib != null:
		var pieces: Array = [lib.menu, lib.results, lib.race_default]
		pieces.append_array(lib.race_by_track.values())
		for piece: Variant in pieces:
			if piece is AudioStream:
				in_music[(piece as AudioStream).resource_path.get_file()] = true
	var unreachable: Array[String] = []
	for r: Dictionary in rows:
		var stem := String(r["fisier"]).get_basename()
		if String(r["cat"]) != "nefolosit" and stem != "skid_loop" \
				and not in_music.has(String(r["fisier"])) \
				and AudioManager.stream(StringName(stem)) == null:
			unreachable.append(stem)
	_check(unreachable.is_empty(),
		"fiecare sunet folosit se gaseste in AudioManager sau in biblioteca de muzica%s"
		% _list(unreachable))


func _list(names: Array[String]) -> String:
	if names.is_empty():
		return ""
	return ": " + ", ".join(names.slice(0, 12)) + (" ..." if names.size() > 12 else "")


# ------------------------------------------------------------------ 2. bucle

func _loops(rows: Array) -> void:
	print("")
	print("2. Bucle: starea din catalog, si bucla acopera tot fisierul")
	var wrong_state: Array[String] = []
	var short_loops: Array[String] = []
	var n_loops := 0
	var sabotaged := false
	for r: Dictionary in rows:
		var f := String(r["fisier"])
		var wav := load(AUDIO_DIR + f) as AudioStreamWAV
		if wav == null:
			continue # alt format (ogg): bucla lui vine din import, nu din cod
		var loops := wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
		if loops != bool(r["bucla"]):
			wrong_state.append("%s (catalog %s, joc %s)" % [f, r["bucla"], loops])
		if not loops:
			continue
		n_loops += 1
		var frames := roundi(wav.get_length() * wav.mix_rate)
		var loop_end := wav.loop_end
		if _sab == "bucla" and not sabotaged:
			@warning_ignore("integer_division")
			loop_end = loop_end / 2
			sabotaged = true
		if wav.loop_begin != 0 or absi(loop_end - frames) > 1:
			short_loops.append("%s (%d din %d cadre, %.0f%%)" % [f, loop_end, frames,
				100.0 * loop_end / maxf(frames, 1.0)])
	_check(n_loops >= 20, "catalogul are bucle (%d)" % n_loops)
	_check(wrong_state.is_empty(), "`bucla` din catalog = starea streamului%s" % _list(wrong_state))
	_check(short_loops.is_empty(), "fiecare bucla acopera tot fisierul%s" % _list(short_loops))


# ------------------------------------------------------------------ 3. o data inseamna o data

func _one_shots() -> void:
	print("")
	print("3. Sunetele trase o data nu raman in bucla")
	var grass := AudioManager.stream(&"roll_grass") as AudioStreamWAV
	_check(grass != null and grass.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"martor: roll_grass e bucla (rularea pe iarba)")
	if grass == null:
		return
	if _sab == "oneshot":
		# copia „fara bucla" din cache devine chiar bucla
		(AudioManager.get("_one_shots") as Dictionary)[grass] = grass
	var p3 := AudioManager.play_sfx_at(&"roll_grass", Vector3.ZERO, 1.25, -8.0, 0)
	var s3 := (p3.stream as AudioStreamWAV) if p3 != null else null
	_check(s3 != null and s3.loop_mode == AudioStreamWAV.LOOP_DISABLED,
		"play_sfx_at(roll_grass): playerul 3D nu e in bucla")
	_check(s3 != null and is_equal_approx(s3.get_length(), grass.get_length()),
		"play_sfx_at(roll_grass): acelasi sunet, aceeasi lungime")
	AudioManager.play_sfx(&"roll_grass")
	AudioManager.call(&"_play_2d", &"roll_grass", 1.0, -8.0)
	var looping_2d := 0
	for p: AudioStreamPlayer in AudioManager.get("_pool"):
		var w := p.stream as AudioStreamWAV
		if w != null and w.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			looping_2d += 1
	_check(looping_2d == 0, "play_sfx / _play_2d: niciun player 2D de pool in bucla (%d)" % looping_2d)
	_check(grass.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"bucla de rulare a ramas bucla (copia nu atinge originalul)")
	for p: AudioStreamPlayer in AudioManager.get("_pool"):
		p.stop()
	if p3 != null:
		p3.stop()
