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
## Piesa de cursa a unei piste. Cheia e numele scenei fara extensie ("Track19").
@export var race_by_track: Dictionary = {}

@export_group("Niveluri (dB, sub sliderul de muzica)")
## Muzica sta SUB efecte: in cursa motorul si impacturile sunt informatie, piesa e fond.
@export_range(-40.0, 6.0) var menu_db: float = -10.0
@export_range(-40.0, 6.0) var race_db: float = -15.0
@export_range(-40.0, 6.0) var results_db: float = -10.0


## Piesa unui loc (&"menu", &"race", &"results"), sau null daca locul e gol.
func stream_for(slot: StringName, track_key: String = "") -> AudioStream:
	match slot:
		&"menu":
			return menu
		&"results":
			return results
		&"race":
			var own: AudioStream = race_by_track.get(track_key)
			return own if own != null else race_default
	return null


func db_for(slot: StringName) -> float:
	match slot:
		&"menu":
			return menu_db
		&"results":
			return results_db
	return race_db
