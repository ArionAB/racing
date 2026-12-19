class_name PlayersSelector
extends HBoxContainer
## PLAYERS 1 / 2 in banda de jos a QUICK RACE (split-screen, pasul 5): cati
## oameni intra in cursa rapida. Cu 2, ecranul se imparte sus / jos (vezi
## `GameState.quick_race_seats`). Doua trepte de hartie deschisa, ca DIFFICULTY
## din antet; cea aleasa se umple.
##
## Doar pe PC (`available`): pe telefon nu exista ecran impartit, iar banda
## pastreaza stampila din macheta. Alegerea tine cat sesiunea: la repornire esti
## din nou singur (`GameState.quick_race_players` nu se salveaza).

signal players_changed(count: int)

## Hartia treptei alese si textul de pe ea: teal-ul hartii de fundal, ca sa nu
## se confunde cu galbenul lui RACE de alaturi.
const FILL := PostcardStyle.TEAL
const FILL_TEXT := PostcardStyle.CREAM
## Tinta de atingere 56 px, ca treptele din antet.
const BUTTON := Vector2(64, 56)
const INSET := Vector2(0, 6)

var buttons: Array[Button] = []


## Ecranul impartit e doar pe PC (decizia din 18 dec 2026: telefoanele primesc
## multiplayer abia odata cu online-ul).
static func available() -> bool:
	return not OS.has_feature("mobile")


func _ready() -> void:
	name = "PlayersSelector"
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 10)
	var caption := PostcardStyle.fit_label("PLAYERS", 30, 16)
	caption.name = "Caption"
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_vertical = Control.SIZE_FILL
	# Latimea textului englezesc la corpul maxim; in germana se strange.
	caption.custom_minimum_size.x = 96
	add_child(caption)
	var group := ButtonGroup.new()
	for count in range(1, GameState.MAX_HUMANS + 1):
		var b := PostcardButton.new()
		b.name = "Players_%d" % count
		b.text = str(count)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.toggle_mode = true
		b.button_group = group
		b.show_arrow = false
		b.look = PostcardButton.Look.PAPER_LIGHT
		b.pressed_color = FILL
		b.pressed_font_color = FILL_TEXT
		b.outline_color = Color(PostcardStyle.INK, 0.35)
		b.outline_width = 1.5
		b.paper_inset = INSET
		b.pad = 8.0
		b.font_max = 32
		b.font_min = 16
		b.height_ratio = 0.56
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = BUTTON
		b.set_meta(UiSounds.META, &"ui_select")
		var n := count
		b.pressed.connect(func() -> void: select(n))
		add_child(b)
		buttons.append(b)
	_show(GameState.quick_race_players)
	visibility_changed.connect(func() -> void:
		if visible:
			_show(GameState.quick_race_players))


## Alege `count` oameni pentru cursa rapida.
func select(count: int) -> void:
	count = clampi(count, 1, GameState.MAX_HUMANS)
	_show(count)
	if GameState.quick_race_players != count:
		GameState.quick_race_players = count
		players_changed.emit(count)


func _show(count: int) -> void:
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i + 1 == count)
