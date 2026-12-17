class_name HazardVoice
extends RefCounted
## Vocea unui hazard: bucla lui pozitionala, lovitura lui, sunetul lui de contact.
##
## Tot ce face e sa ceara sunetul prin ARBORE (`/root/AudioManager`), nu prin
## identificatorul de autoload. Motivul e cel scris la `TyphoonHazard._start_roar`:
## scenele de pista se incarca si cu `--script` (probe_decor), unde autoload-urile nu
## exista; un script care NUMESTE `AudioManager` nu compileaza acolo, clasa lui nu se
## poate instantia si pista se construieste fara hazard, in tacere. De aceea aici nu
## apare nicaieri identificatorul, doar calea.
##
## Fara AudioManager in arbore (modul `--script`) sau cu un nume gol / necunoscut,
## fiecare functie tace si intoarce null / false: hazardul merge mai departe mut.
## Numele gol e si felul in care se stinge un sunet din inspector si din sonde.

const MANAGER_PATH := ^"/root/AudioManager"


static func manager(from: Node) -> Node:
	if from == null or not from.is_inside_tree():
		return null
	return from.get_node_or_null(MANAGER_PATH)


## Streamul cu numele dat (din `SFX` sau `EVENT_SFX`), null daca nu exista.
static func stream_of(from: Node, sfx: StringName) -> AudioStream:
	if sfx == &"":
		return null
	var m := manager(from)
	if m == null:
		return null
	return m.call("stream", sfx) as AudioStream


## Un player 3D pentru BUCLA hazardului, copil al lui `parent`, pe bus-ul SFX.
## Streamul trebuie sa fie deja bucla (lista din `AudioManager._ready`). Nu porneste
## singur: hazardul decide cand canta (`play()` / `stop()`) si cat de tare.
## `parent` trebuie sa fie in arbore. Null daca sunetul nu exista.
static func make_loop(parent: Node3D, sfx: StringName, volume_db: float = -6.0,
		unit_size: float = 12.0, max_distance: float = 90.0) -> AudioStreamPlayer3D:
	var snd := stream_of(parent, sfx)
	if snd == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.name = "Voice_%s" % sfx
	player.bus = &"SFX"
	player.stream = snd
	player.volume_db = volume_db
	player.unit_size = unit_size
	player.max_distance = max_distance
	parent.add_child(player)
	return player


## O lovitura pozitionala la `pos`, pe pool-ul 3D al jocului (intra in `sfx_log`).
## Prioritate 2 = peste AI-AI si decor, sub contactul jucatorului. True daca a pornit.
##
## `range_m`: peste distanta asta de ascultator nu se cere nimic. Pool-ul are doar 4
## playere, iar un hazard pe ceas (fumarola, arzatorul, hipopotamul) suna la fiecare
## ciclu oriunde ar fi jucatorul: fara prag, un sunet de la 300 m, oricum inaudibil,
## ar lua playerul unui impact de langa masina.
static func play_at(from: Node, sfx: StringName, pos: Vector3, volume_db: float = -6.0,
		pitch: float = 1.0, priority: int = 2, range_m: float = 90.0) -> bool:
	if stream_of(from, sfx) == null:
		return false
	var m := manager(from)
	if not bool(m.call("in_range", pos, range_m)):
		return false
	return m.call("play_sfx_at", sfx, pos, pitch, volume_db, priority) != null


## Sunetul de CONTACT cu o masina: nivelul, raza si pauza globala sunt ale
## `AudioManager.hazard_contact` (jucatorul mai tare decat un AI). `sfx` trebuie sa
## fie in `AudioManager.EVENT_SFX`. True daca a sunat.
static func contact(from: Node, sfx: StringName, car: Node3D) -> bool:
	if sfx == &"" or car == null:
		return false
	var m := manager(from)
	if m == null:
		return false
	return bool(m.call("hazard_contact", sfx, car.global_position + Vector3.UP * 0.5,
		bool(car.get("is_player"))))
