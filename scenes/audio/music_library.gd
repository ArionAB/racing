class_name MusicLibrary
extends Resource
## Ce muzica se aude unde. Datele stau in `scenes/audio/music_library.tres`: o piesa
## noua = un fisier in assets/audio/ + un camp completat acolo, fara cod.
##
## Un loc GOL inseamna liniste, nu eroare: jocul a pornit fara nicio piesa, iar
## pistele isi primesc muzica pe rand.

## Meniul principal, garajul, cupele, cariera.
@export var menu: AudioStream
## Ecranul de rezultate si podiumul.
@export var results: AudioStream
## Cursa, pe orice pista care n-are piesa ei.
@export var race_default: AudioStream
## Piesele de cursa ale unei piste. Cheia e numele scenei fara extensie ("Track19"); valoarea
## e O piesa sau o LISTA de piese. Cu mai multe, fiecare cursa trage una la intamplare, alta
## decat cea de dinainte (cererea dezvoltatorului, 14 dec 2026: doua piese pe pista).
@export var race_by_track: Dictionary = {}

@export_group("Niveluri (dB, sub sliderul de muzica)")
## Muzica sta SUB efecte: in cursa motorul si impacturile sunt informatie, piesa e fond.
## Valorile din joc sunt in `music_library.tres`. Cu -15 dB (implicitul de aici), piesa de
## cursa ajungea cu ~9 dB sub motorul inregistrat si nu se auzea pe telefon (14 dec 2026).
@export_range(-40.0, 6.0) var menu_db: float = -10.0
@export_range(-40.0, 6.0) var race_db: float = -15.0
@export_range(-40.0, 6.0) var results_db: float = -10.0


## Toate piesele unui loc (&"menu", &"race", &"results"); gol daca locul n-are niciuna.
func pool_for(slot: StringName, track_key: String = "") -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	match slot:
		&"menu":
			if menu != null:
				out.append(menu)
		&"results":
			if results != null:
				out.append(results)
		&"race":
			var own: Variant = race_by_track.get(track_key)
			if own is Array:
				for piece: Variant in own:
					if piece is AudioStream:
						out.append(piece)
			elif own is AudioStream:
				out.append(own)
			if out.is_empty() and race_default != null:
				out.append(race_default)
	return out


## Prima piesa a unui loc, sau null daca locul e gol.
func stream_for(slot: StringName, track_key: String = "") -> AudioStream:
	var pool := pool_for(slot, track_key)
	return null if pool.is_empty() else pool[0]


## Toate piesele din biblioteca, fiecare o data (pentru garda de registru).
func all_streams() -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for snd: AudioStream in [menu, results, race_default]:
		if snd != null and not out.has(snd):
			out.append(snd)
	for key: Variant in race_by_track:
		for snd in pool_for(&"race", String(key)):
			if not out.has(snd):
				out.append(snd)
	return out


func db_for(slot: StringName) -> float:
	match slot:
		&"menu":
			return menu_db
		&"results":
			return results_db
	return race_db
