class_name UiSounds
extends Node
## Sunetele interfetei: orice buton apasat se aude, fara ca fiecare ecran sa ceara asta.
##
## Un copil al lui `AudioManager`. Asculta `SceneTree.node_added` si se leaga de orice
## `BaseButton` care intra in arbore, deci un ecran nou primeste sunet fara nicio linie
## de cod. Comenzile de condus NU sunt butoane (`TouchControls` e un `Control` care isi
## citeste singur atingerile), deci nu clicaie in cursa.
##
## CE SUNET
##   - `ui_back`   butoanele de intoarcere: BACK, CLOSE, QUIT (dupa text, in orice limba,
##                 sau dupa numele nodului)
##   - `ui_select` schimbarea unei alegeri: `OptionButton`, `CheckButton`, si butoanele
##                 marcate de ecranul lor (cartonasele din garaj, nivelul AI)
##   - `ui_click`  restul
## Un ecran isi alege singur sunetul cu `button.set_meta(&"ui_sound", &"ui_pause")`;
## `&""` il face mut (RESET din cursa: sunetul lui e repunerea).
##
## Playerele merg si cu arborele in pauza (meniul de pauza trebuie sa se auda) si pe
## bus-ul `SFX`, deci volumul din setari se aplica.

const META := &"ui_sound"
## Semnul ca butonul e deja legat (vezi `_on_node_added`).
const HOOKED := &"_ui_sound_hooked"
## Textele (msgid englezesc) care fac dintr-un buton unul de intoarcere.
const BACK_TEXTS: PackedStringArray = ["BACK", "CLOSE", "QUIT", "CANCEL", "NOT NOW", "SKIP"]
const VOICES := 3

## Oprit de uneltele cu fereastra (tonomatul): acolo se asculta altceva.
var enabled: bool = true
## Nivelul (dB) per sunet; ce lipseste ia `default_db`.
var levels: Dictionary = {&"ui_click": -10.0, &"ui_back": -10.0, &"ui_select": -12.0,
	&"ui_pause": -8.0, &"ui_step_ok": -8.0}
var default_db: float = -10.0
## Jurnal pentru sonde: {name, db, button}. Plafonat la 64.
var fired: Array[Dictionary] = []

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	# Un buton scos din arbore si pus la loc (o foaie care se redeschide) intra iar pe
	# aici: se leaga o singura data.
	if button == null or button.has_meta(HOOKED):
		return
	button.set_meta(HOOKED, true)
	if button is OptionButton:
		(button as OptionButton).item_selected.connect(_on_item_selected.bind(button))
		return
	button.pressed.connect(_on_pressed.bind(button))


func _on_item_selected(_index: int, button: BaseButton) -> void:
	_fire(&"ui_select", button)


func _on_pressed(button: BaseButton) -> void:
	_fire(sound_for(button), button)


## Sunetul unui buton (`&""` = mut). Public: il citesc sondele.
func sound_for(button: BaseButton) -> StringName:
	if button.has_meta(META):
		return StringName(button.get_meta(META))
	if button is CheckButton or button is CheckBox:
		return &"ui_select"
	if _is_back(button):
		return &"ui_back"
	return &"ui_click"


func _is_back(button: BaseButton) -> bool:
	var node_name := String(button.name).to_lower()
	if node_name.contains("back") or node_name.contains("close"):
		return true
	var b := button as Button
	if b == null:
		return false
	# Textul poate fi msgid-ul (tradus la desenare) sau deja tradus cu tr(), cu sau
	# fara sageata din fata („<  BACK").
	var text := b.text.lstrip("<‹ ").strip_edges()
	if text.is_empty():
		return false
	for msgid in BACK_TEXTS:
		if text == msgid or text == tr(msgid):
			return true
	return false


## Reda un sunet de interfata cerut de un ecran (pasul reusit al turului ghidat).
func play(sfx_name: StringName) -> void:
	_fire(sfx_name, null)


func _fire(sfx_name: StringName, button: BaseButton) -> void:
	if not enabled or sfx_name == &"":
		return
	# Prin parinte, nu prin numele autoload-ului: scriptul se compileaza si din unelte
	# rulate cu `--script`, unde autoload-urile nu exista.
	var snd := get_parent().call(&"stream", sfx_name) as AudioStream
	if snd == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = snd
	p.volume_db = float(levels.get(sfx_name, default_db))
	p.pitch_scale = 1.0
	p.play()
	fired.append({"name": sfx_name, "db": p.volume_db, "button": button})
	if fired.size() > 64:
		fired.pop_front()
