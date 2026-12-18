class_name LapEvent
extends Node
## EVENIMENT PE TUR (Piste vii, dec 2026): o DECLARATIE pusa in scena pistei —
## „cand jucatorul incepe turul N, scrie proprietatea X / cheama metoda Y pe
## nodul Z, si anunta-l". Fara cod per pista (CLAUDE.md: continut nou = nod nou,
## zero modificari in cod).
##
## Pilotul (ultimul tur schimba lumea): Stromboli — eruptiile se indesesc
## (`EruptionCycle.period`); Fiordland — ploaia nu se mai opreste
## (`RainCycle.hold_rain`); Ha Long — mareea ramane sus (`TideHazard.hold_phase`).
## Toate sunt STARE A LUMII, aceeasi pentru jucator si AI (principiul 1 si 5): nu
## se atinge nicio masina.
##
## Cum ajunge turul aici: nodul intra in `Track.LAP_LISTENER_GROUP`, iar Race
## cheama `on_lap_started(lap_no, total_laps)` la GO (turul 1) si la fiecare
## trecere a liniei de catre JUCATOR (vezi `Race._notify_lap_listeners`). Turul e
## al jucatorului fiindca e cursa lui; lumea e aceeasi pentru toti.
##
## Anuntul nu e desenat aici: nodul emite `announced(text, shake)`, iar Race il
## leaga de HUD si de camera — feedback-ul de jucator se leaga in Race, ca
## tremurul de la `EruptionCycle.erupted`. Sunetul e al lumii, deci il reda nodul.
##
## Ce NU porneste (stins, nu doar mut): contratimpul de cariera (alta regula,
## timpi comparabili intre incercari), turul ghidat (Monument Valley fara
## adversari, indiciile cer atentie), cursele de un singur tur (n-are „ultimul
## tur" care sa fie altfel decat primul) si comutatorul global
## `GameState.lap_events_enabled` (A/B-ul sondelor).

## Cand porneste: turul pe care il INCEPE jucatorul. -1 = ultimul tur (se rezolva
## din lungimea cursei, la momentul apelului). 1 = la GO.
@export var on_lap: int = -1
## Nodul asupra caruia actioneaza (relativ la acest nod).
@export var target: NodePath
## Varianta „proprietate": `target.set(property, value)`. Ignorata daca `method`
## e completat.
@export var property: StringName
@export var value: Variant
## Varianta „metoda": `target.callv(method, args)`. Are prioritate fata de
## `property`.
@export var method: StringName
@export var args: Array = []

@export_group("Anunt")
## Textul de pe ecran: msgid ENGLEZESC, tradus la afisare (Race face `tr()`).
## Gol = fara mesaj. Orice text nou aici cere intrare in `localization/*.pot` si
## in cele sase `.po` (ProbeLocalization pica altfel).
@export var announce: String = ""
## Sunetul anuntului (nume din `AudioManager.SFX`/`EVENT_SFX`); gol = fara.
@export var announce_sfx: StringName = &""
## Volumul sunetului anuntului (dB, ca `AudioManager.play_sfx`).
@export var announce_sfx_db: float = -6.0
## Tremurul de camera al anuntului (trauma 0..1; shake-ul e trauma^2, deci sub
## ~0.4 aproape nu se vede). 0 = fara.
@export_range(0.0, 1.0, 0.01) var shake: float = 0.0
## Cu cat intarzie anuntul fata de trecerea liniei. La linie se afiseaza deja
## „NEW LAP RECORD!" (`HUD.flash_message`, 1,2 s tinut + 0,5 s stingere) si suna
## clopotul `final_lap`; 1,8 s il pune DUPA ele, nu peste. Efectul asupra lumii
## porneste imediat (telegraph-ul fiecarui ceas are oricum secundele lui).
@export_range(0.0, 5.0, 0.1) var announce_delay_s: float = 1.8

## Emis o singura data pe cursa, in cadrul in care s-a aplicat efectul.
signal fired
## Emis dupa `announce_delay_s`, pentru Race (HUD + camera). `text` e msgid-ul
## netradus.
signal announced(text: String, shake: float)

var _fired: bool = false


func _ready() -> void:
	add_to_group(Track.LAP_LISTENER_GROUP)


## A pornit deja (sonde).
func has_fired() -> bool:
	return _fired


## Poate porni in cursa asta? Citit la momentul turului, nu la `_ready`: sondele
## si meniurile schimba starea intre incarcare si GO.
static func allowed(total_laps: int) -> bool:
	if not GameState.lap_events_enabled:
		return false
	if GameState.tutorial_run or Career.is_time_trial():
		return false
	return total_laps >= 2


## Turul la care porneste, pentru o cursa de `total_laps` tururi.
func resolved_lap(total_laps: int) -> int:
	return total_laps if on_lap < 0 else on_lap


## Contractul Track.LAP_LISTENER_GROUP: chemat la inceputul fiecarui tur.
func on_lap_started(lap_no: int, total_laps: int) -> void:
	if _fired or lap_no > total_laps or not allowed(total_laps):
		return
	if lap_no != resolved_lap(total_laps):
		return
	fire()


## Aplica efectul si programeaza anuntul. O singura data pe cursa: al doilea
## apel nu face nimic (o repunere peste linie nu poate „reporni" ultimul tur).
func fire() -> void:
	if _fired:
		return
	_fired = true
	var node := get_node_or_null(target)
	if node == null:
		push_warning("LapEvent %s: tinta '%s' lipseste" % [name, target])
	elif method != &"":
		if node.has_method(method):
			node.callv(method, args)
		else:
			push_warning("LapEvent %s: %s n-are metoda %s" % [name, node.name, method])
	elif property != &"":
		node.set(property, value)
	fired.emit()
	if announce == "" and announce_sfx == &"" and shake <= 0.0:
		return
	if announce_delay_s <= 0.0 or not is_inside_tree():
		_announce()
	else:
		# Timer pausabil: in pauza anuntul asteapta, nu apare peste meniu.
		get_tree().create_timer(announce_delay_s, false).timeout.connect(_announce)


func _announce() -> void:
	if announce_sfx != &"":
		AudioManager.play_sfx(announce_sfx, 1.0, announce_sfx_db)
	announced.emit(announce, shake)
