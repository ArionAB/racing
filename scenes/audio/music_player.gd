class_name MusicPlayer
extends Node
## Redarea muzicii: o piesa per LOC (meniu, cursa, rezultate), cu trecere lina intre ele.
## Copil al AudioManager, care il expune prin play_music / stop_music / duck_music.
##
## Doua voci pe bus-ul `Music`: cea noua urca in timp ce cea veche coboara. Aceeasi piesa
## ceruta din nou NU reporneste (meniu -> garaj -> meniu canta mai departe). In pauza muzica
## continua, coborata (`duck_db`): de aceea nodul proceseaza si cu arborele oprit.
##
## Nu numeste niciun autoload: se poate incarca si din unelte rulate cu `--script`.

const VOICES: int = 2

## Durata trecerii dintre doua piese si a opririi (s).
@export var fade_s: float = 0.8
## Cat coboara muzica in pauza (dB).
@export var duck_db: float = -9.0
## Cat de repede coboara si revine (dB pe secunda).
@export var duck_rate: float = 36.0

var library: MusicLibrary
## Ultima piesa trasa (vezi `_pick`).
var _last_pick: AudioStream

var _voices: Array[AudioStreamPlayer] = []
var _gain: Array[float] = []
var _target: Array[float] = []
var _base_db: Array[float] = []
var _rate: Array[float] = []
var _active: int = 0
var _slot: StringName = &""
var _key: String = ""
var _ducked: bool = false
var _duck_now: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
		p.volume_db = -80.0
		add_child(p)
		_voices.append(p)
		_gain.append(0.0)
		_target.append(0.0)
		_base_db.append(0.0)
		_rate.append(1.0 / maxf(fade_s, 0.01))


## Porneste piesa unui loc (&"menu", &"race", &"results"; `track_key` = numele scenei de
## pista, doar la cursa). Loc gol = muzica se stinge. `fade` < 0 = `fade_s`. Intoarce true
## daca locul are piesa.
func play(slot: StringName, track_key: String = "", fade: float = -1.0) -> bool:
	_slot = slot
	_key = track_key
	var pool: Array[AudioStream] = []
	if library != null:
		pool = library.pool_for(slot, track_key)
	if pool.is_empty():
		_fade_out_all(fade)
		return false
	var rate := 1.0 / maxf(fade if fade >= 0.0 else fade_s, 0.01)
	var now := _voices[_active]
	# o piesa a locului canta deja: ramane ea, nu se trage alta la mijlocul cursei
	if pool.has(now.stream) and now.playing and _target[_active] > 0.0:
		_base_db[_active] = library.db_for(slot)
		return true
	var snd := _pick(pool)
	_loop(snd)
	_target[_active] = 0.0
	_rate[_active] = rate
	_active = (_active + 1) % VOICES
	var next := _voices[_active]
	next.stream = snd
	_base_db[_active] = library.db_for(slot)
	_gain[_active] = 0.0
	_target[_active] = 1.0
	_rate[_active] = rate
	next.volume_db = -80.0
	next.play()
	return true


## Una din piesele locului, la intamplare, dar nu cea trasa data trecuta: la RETRY sau la
## cursa urmatoare pe aceeasi pista se aude cealalta.
func _pick(pool: Array[AudioStream]) -> AudioStream:
	var choices: Array[AudioStream] = []
	for snd in pool:
		if snd != _last_pick:
			choices.append(snd)
	if choices.is_empty():
		choices = pool
	_last_pick = choices[randi() % choices.size()]
	return _last_pick


## Stinge muzica. Locul cerut se uita: un `play` ulterior porneste de la zero.
func stop(fade: float = -1.0) -> void:
	_slot = &""
	_key = ""
	_fade_out_all(fade)


## Pauza: muzica ramane, dar coboara.
func duck(on: bool) -> void:
	_ducked = on


## Starea, pentru sonde: {slot, key, playing, stream, db, base_db, gain, ducked, voices}.
## `voices` = cate voci canta acum (2 doar in timpul unei treceri).
func info() -> Dictionary:
	var p := _voices[_active]
	var n := 0
	for v in _voices:
		if v.playing:
			n += 1
	return {"slot": _slot, "key": _key, "playing": p.playing and _target[_active] > 0.0,
		"stream": p.stream if p.playing else null, "db": p.volume_db,
		"base_db": _base_db[_active], "gain": _gain[_active], "ducked": _ducked,
		"voices": n, "voice": _active, "bus": p.bus}


func _fade_out_all(fade: float) -> void:
	var rate := 1.0 / maxf(fade if fade >= 0.0 else fade_s, 0.01)
	for i in VOICES:
		_target[i] = 0.0
		_rate[i] = rate


## Muzica se canta in bucla, oricare i-ar fi formatul.
func _loop(snd: AudioStream) -> void:
	if snd is AudioStreamOggVorbis:
		(snd as AudioStreamOggVorbis).loop = true
	elif snd is AudioStreamMP3:
		(snd as AudioStreamMP3).loop = true
	elif snd is AudioStreamWAV:
		var wav := snd as AudioStreamWAV
		# cadrele vin din durata, nu din marimea datelor (importul comprima QOA)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)


func _process(delta: float) -> void:
	_duck_now = move_toward(_duck_now, duck_db if _ducked else 0.0, duck_rate * delta)
	for i in VOICES:
		var p := _voices[i]
		if not p.playing:
			continue
		_gain[i] = move_toward(_gain[i], _target[i], _rate[i] * delta)
		if _gain[i] <= 0.0 and _target[i] <= 0.0:
			p.stop()
			p.stream = null
			p.volume_db = -80.0
			continue
		p.volume_db = _base_db[i] + linear_to_db(maxf(_gain[i], 0.0001)) + _duck_now
