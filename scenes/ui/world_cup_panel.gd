class_name WorldCupPanel
extends Control
## "WORLD CUP" in stilul „carte postala" (dec 2026, macheta din
## docs/ui_redesign/macheta_world_cup.jpg): o cupa pe pagina. In stanga
## trofeul cupei cu placuta numelui, paginatorul (< 1/4 >, bulinele, „NEXT:"
## cupa urmatoare) si treptele RIVALS; in dreapta cele patru curse ca timbre,
## in ordine, legate cu sageti punctate, si dedesubt bara galbena START CUP.
## Pistele sunt doar afis — o cupa se joaca intreaga, in ordine.
##
## Fiecare cupa are PROPRIILE noduri (trofeu, timbre, bara cu START/CONTINUE
## si RESET, randul de stare, randul celorlalte niveluri); pagina arata doar
## setul cupei curente. Asa fiecare cupa isi pastreaza starea (`_boxes`) ca
## inainte, cand erau toate in lista.
##
## Save-urile (`WorldCupSave`, scrise dupa fiecare cursa terminata) sunt per
## cupa SI per nivel AI, iar SELECTORUL de nivel alege pe care il arata
## fiecare cupa (20 nov 2026: o cupa inceputa pe BRONZE nu se termina pe GOLD).
## Cu save pe nivelul ales, bara devine CONTINUE (acelasi loc, aceeasi
## marime), in stanga ei un RESET mai ingust, iar in locul randului „NEXT:"
## starea — „RACE 3 / 4  ·  2ND  ·  11 PTS  ·  BUS" (nivelul il arata
## selectorul). Fara save pe nivelul ales: START CUP, cupa noua pe nivelul
## acela, fara sa atinga save-urile celorlalte niveluri. Daca cupa are save pe
## ALTE niveluri, un rand stins o spune: „ALSO IN PROGRESS: GOLD".
## RESET cere DOUA atingeri: prima il face SURE? (rosu) pentru
## `RESET_CONFIRM_S`, a doua in fereastra sterge DOAR (cupa, nivelul ales), iar
## pagina se reface pe loc. Schimbarea nivelului dezarmeaza orice RESET armat.
## Cupele se reimprospateaza la schimbarea nivelului si de fiecare data cand
## panoul devine vizibil (intoarcerea din cursa arata CONTINUE), pe pagina
## cupei jucate ultima.

signal back_pressed

## Cat sta RESET armat (SURE?) asteptand a doua atingere.
const RESET_CONFIRM_S := 3.0
const START_TEXT := "START CUP"
const CONTINUE_TEXT := "CONTINUE"
const RESET_TEXT := "RESET"
const RESET_CONFIRM_TEXT := "SURE?"
## Sablon intreg, tradus ca atare (in japoneza doua-punctele difera).
const OTHER_LEVELS_TEXT := "ALSO IN PROGRESS: %s"
const NEXT_CUP_TEXT := "NEXT: %s"
## Bara principala (START CUP / CONTINUE): inaltimea machetei.
const PRIMARY_MIN_SIZE := Vector2(320, 104)
const RESET_MIN_SIZE := Vector2(150, 104)
## Fontul randului de stare.
const STATUS_FONT_SIZE := 24

## Butonul principal al fiecarei cupe (START / CONTINUE), in ordinea WORLD_CUPS.
var _start_buttons: Array[Button] = []
## cup.id -> {"cup", "primary", "reset", "status", "others", "page"}: nodurile
## care se schimba la reimprospatare, fara sa se reconstruiasca pagina.
var _boxes: Dictionary = {}
## cup.id -> generatia armarii RESET (0 = nearmat). Expirarea unei armari
## vechi nu are voie sa dezarmeze una noua.
var _reset_armed: Dictionary = {}
## cup.id -> nivelul pe care a fost armat RESET-ul. A doua atingere sterge doar
## daca selectorul arata tot nivelul acela (plasa sub dezarmarea la schimbare).
var _reset_level: Dictionary = {}
var _reset_generation: int = 0
var _selector: AiSkillSelector
## Pagina (indexul cupei in WORLD_CUPS).
var _page := 0
var _page_label: Label
var _dots: _Dots
var _next_row: HBoxContainer
var _next_label: Label


func _ready() -> void:
	PostcardStyle.prepare_root(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	root.add_child(PostcardStyle.header("WORLD CUP", back_pressed.emit))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 26)
	root.add_child(body)

	# ---- stanga: cupa, paginatorul, RIVALS
	var left := VBoxContainer.new()
	left.name = "Left"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.46
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	var hero_slot := Control.new()
	hero_slot.name = "CupSlot"
	hero_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_slot.custom_minimum_size = Vector2(0, 300)
	left.add_child(hero_slot)

	var pager := HBoxContainer.new()
	pager.name = "Pager"
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	pager.add_theme_constant_override("separation", 34)
	left.add_child(pager)
	var prev := _pager_button("chevron_left")
	prev.name = "PrevCup"
	prev.pressed.connect(func() -> void: _turn(-1))
	pager.add_child(prev)
	_page_label = PostcardStyle.label("1 / 4", 48, PostcardStyle.CREAM)
	_page_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_page_label.custom_minimum_size = Vector2(96, 0)
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pager.add_child(_page_label)
	var nxt := _pager_button("chevron_right")
	nxt.name = "NextCup"
	nxt.pressed.connect(func() -> void: _turn(1))
	pager.add_child(nxt)
	_dots = _Dots.new()
	_dots.count = GameState.WORLD_CUPS.size()
	left.add_child(_dots)

	# Randul „NEXT:" (fara save) sau starea cupei (cu save), plus celelalte
	# niveluri: un suport per cupa, ca fiecare sa-si pastreze etichetele.
	var info := VBoxContainer.new()
	info.name = "InfoSlot"
	info.add_theme_constant_override("separation", 0)
	left.add_child(info)
	_next_row = _ruled_row("", PostcardStyle.ON_TEAL, 26)
	_next_label = _next_row.get_child(1) as Label
	info.add_child(_next_row)

	left.add_child(_ruled_row("RIVALS", PostcardStyle.ON_TEAL, 26))
	_selector = AiSkillSelector.new()
	_selector.postcard = true
	_selector.level_changed.connect(_on_level_changed)
	left.add_child(_selector)

	# ---- dreapta: timbrele cursei si bara
	var right := VBoxContainer.new()
	right.name = "Right"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 22)
	body.add_child(right)
	var cards_slot := Control.new()
	cards_slot.name = "CardsSlot"
	cards_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(cards_slot)
	var bar_slot := Control.new()
	bar_slot.name = "BarSlot"
	bar_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_slot.custom_minimum_size = Vector2(0, PRIMARY_MIN_SIZE.y)
	right.add_child(bar_slot)

	for cup in GameState.WORLD_CUPS:
		_build_cup(cup as WorldCup, hero_slot, info, cards_slot, bar_slot)
	_show_page(maxi(GameState.WORLD_CUPS.find(GameState.champ_cup), 0))
	refresh()
	visibility_changed.connect(_on_visibility_changed)


## Nodurile unei cupe, fiecare in slotul lui; `page` = toate, ca sa se
## arate / ascunda impreuna.
func _build_cup(cup: WorldCup, hero_slot: Control, info: Control, cards_slot: Control,
		bar_slot: Control) -> void:
	var page: Array[Control] = []
	var hero := CupHero.new().setup(cup)
	hero.name = "Cup_%s" % cup.id
	hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_slot.add_child(hero)
	page.append(hero)

	# Starea cupei salvate (ascunsa fara save) si celelalte niveluri.
	var info_box := VBoxContainer.new()
	info_box.name = "Info_%s" % cup.id
	info_box.add_theme_constant_override("separation", 0)
	info.add_child(info_box)
	page.append(info_box)
	var status := PostcardStyle.label("", STATUS_FONT_SIZE, PostcardStyle.YELLOW)
	status.name = "StatusLabel"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	info_box.add_child(status)
	var others := PostcardStyle.label("", 18, PostcardStyle.ON_TEAL, PostcardStyle.FONT_BODY)
	others.name = "OtherLevelsLabel"
	others.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	others.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	info_box.add_child(others)

	var cards := _Route.new()
	cards.name = "Cards_%s" % cup.id
	cards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cards_slot.add_child(cards)
	page.append(cards)
	for i in cup.tracks.size():
		var index := cup.track_index(i)
		if index < 0:
			continue # id stricat: ProbeWorldCup il prinde inainte de merge
		cards.add_child(CupStamp.new().setup(i + 1, index))

	var bar := HBoxContainer.new()
	bar.name = "Bar_%s" % cup.id
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.add_theme_constant_override("separation", 18)
	bar_slot.add_child(bar)
	page.append(bar)
	var reset := _make_reset_button()
	reset.name = "ResetButton"
	reset.pressed.connect(_on_reset_pressed.bind(cup))
	bar.add_child(reset)
	var start := _make_start_button()
	start.name = "PrimaryButton"
	start.pressed.connect(_on_primary_pressed.bind(cup))
	bar.add_child(start)
	_start_buttons.append(start)
	_boxes[cup.id] = {"cup": cup, "primary": start, "reset": reset, "status": status,
		"others": others, "page": page}


func _pager_button(icon_name: String) -> PostcardButton:
	var b := PostcardButton.new()
	b.icon_name = icon_name
	b.icon_center = true
	b.icon_side = 40.0
	b.show_arrow = false
	b.show_divider = false
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(80, 62)
	return b


## „—— TEXT ——": eticheta intre doua linii subtiri, pe teal.
func _ruled_row(text: String, color: Color, font_size: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.add_child(PostcardStyle.rule(Color(color, 0.8), 90.0, 2.0))
	var l := PostcardStyle.label(text, font_size, color)
	row.add_child(l)
	row.add_child(PostcardStyle.rule(Color(color, 0.8), 90.0, 2.0))
	return row


func _make_start_button() -> PostcardButton:
	var button := PostcardButton.new()
	button.text = START_TEXT
	button.look = PostcardButton.Look.YELLOW
	button.icon_name = "flag"
	button.icon_side = 100.0
	button.font_max = 86
	button.height_ratio = 0.76
	button.center_content = true
	button.gap = 34.0
	button.arrow_side = 64.0
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = PRIMARY_MIN_SIZE
	return button


## RESET: mai ingust si cu text mai mic decat START, la fel de inalt.
func _make_reset_button() -> PostcardButton:
	var button := PostcardButton.new()
	button.text = RESET_TEXT
	button.show_arrow = false
	button.font_max = 36
	button.pad = 14.0
	button.custom_minimum_size = RESET_MIN_SIZE
	return button


## Stilul RESET-ului: hartie, sau rosu cat e armat (SURE?).
func _style_reset(button: Button, armed: bool) -> void:
	var b := button as PostcardButton
	b.look = PostcardButton.Look.RUST if armed else PostcardButton.Look.PAPER
	if b.is_node_ready():
		b.apply_look()


## Pagina cupei `index`: doar nodurile ei se vad; paginatorul si „NEXT:" se
## actualizeaza.
func _show_page(index: int) -> void:
	var n := GameState.WORLD_CUPS.size()
	_page = posmod(index, n)
	for i in n:
		var cup := GameState.WORLD_CUPS[i] as WorldCup
		var box: Dictionary = _boxes.get(cup.id, {})
		for node: Control in box.get("page", []):
			node.visible = i == _page
	_page_label.text = "%d / %d" % [_page + 1, n]
	_dots.current = _page
	_dots.queue_redraw()
	_refresh_next_row()


func _turn(step: int) -> void:
	_show_page(_page + step)
	var cup := GameState.WORLD_CUPS[_page] as WorldCup
	(_boxes[cup.id].primary as Button).grab_focus.call_deferred()


## „NEXT: EUROPE CUP" fara save pe pagina curenta; cu save, randul de stare il
## inlocuieste (acelasi loc).
func _refresh_next_row() -> void:
	var n := GameState.WORLD_CUPS.size()
	var cup := GameState.WORLD_CUPS[_page] as WorldCup
	var next := GameState.WORLD_CUPS[(_page + 1) % n] as WorldCup
	_next_label.text = tr(NEXT_CUP_TEXT) % tr(next.display_name)
	var box: Dictionary = _boxes.get(cup.id, {})
	_next_row.visible = box.is_empty() or not (box.status as Label).visible


## Cutiile dupa save-urile de pe disc, pe nivelul din selector: START, sau
## CONTINUE + RESET + starea; plus randul celorlalte niveluri.
func refresh() -> void:
	for id: StringName in _boxes:
		_refresh_box(_boxes[id])


func _refresh_box(box: Dictionary) -> void:
	var cup := box.cup as WorldCup
	var level := GameState.ai_level
	var entry := WorldCupSave.load_entry(cup, level)
	var primary := box.primary as Button
	var status := box.status as Label
	primary.text = CONTINUE_TEXT if entry != null else START_TEXT
	(box.reset as Button).visible = entry != null
	status.visible = entry != null
	status.text = status_text(entry) if entry != null else ""
	var others := box.others as Label
	others.text = other_levels_text(WorldCupSave.levels_in_progress(cup), level)
	others.visible = others.text != ""
	_disarm(cup)
	if _page_label != null:
		_refresh_next_row()


## „RACE 3 / 4  ·  2ND  ·  11 PTS  ·  BUS": cursa care urmeaza, locul
## jucatorului dupa puncte, punctele lui, masina cupei. Nivelul nu: il arata
## selectorul, si cutia arata mereu save-ul nivelului ales.
static func status_text(entry: WorldCupSave.Entry) -> String:
	var car := GameState.CAR_DATA[entry.player_car] as CarData
	return _tr("RACE %d / %d  ·  %s  ·  %d PTS  ·  %s") % [
		entry.next_race + 1, entry.cup.tracks.size(),
		Race._ordinal(entry.player_rank()).to_upper(), entry.points[0],
		_tr(car.display_name).to_upper()]


## „ALSO IN PROGRESS: BRONZE, GOLD" — nivelurile cu save in afara celui ales,
## in ordinea nivelurilor; "" cand nu e niciunul.
static func other_levels_text(levels: Array[int], selected: int) -> String:
	var names := PackedStringArray()
	for level in levels:
		if level != selected:
			names.append(_tr(AiSkill.LEVEL_NAMES[level]))
	return _tr(OTHER_LEVELS_TEXT) % ", ".join(names) if not names.is_empty() else ""


## `tr()` pentru functiile statice (n-au obiect).
static func _tr(text: String) -> String:
	return String(TranslationServer.translate(text))


## START porneste o cupa noua pe nivelul ales; CONTINUE o reia pe cea salvata
## pe nivelul ales. Starea se citeste la apasare, nu din eticheta: un save
## disparut intre timp porneste o cupa noua in loc sa nu faca nimic.
func _on_primary_pressed(cup: WorldCup) -> void:
	if not GameState.continue_championship(cup, GameState.ai_level):
		GameState.start_championship(cup)


## Alt nivel in selector: alte save-uri in cutii, iar orice RESET armat se
## dezarmeaza (`_refresh_box`).
func _on_level_changed(_level: int) -> void:
	refresh()


## Prima atingere armeaza (SURE? pentru `RESET_CONFIRM_S`), a doua sterge
## save-ul (cupa, nivelul ales) — doar pe el — si cutia se reface pe loc.
func _on_reset_pressed(cup: WorldCup) -> void:
	var box: Dictionary = _boxes.get(cup.id, {})
	if box.is_empty():
		return
	if is_reset_armed(cup) and int(_reset_level.get(cup.id, -1)) == GameState.ai_level:
		WorldCupSave.erase(cup.id, GameState.ai_level)
		_refresh_box(box)
		(box.primary as Button).grab_focus()
		return
	_reset_generation += 1
	var generation := _reset_generation
	_reset_armed[cup.id] = generation
	_reset_level[cup.id] = GameState.ai_level
	var reset := box.reset as Button
	reset.text = RESET_CONFIRM_TEXT
	_style_reset(reset, true)
	# Metoda, nu lambda: conexiunea moare odata cu panoul.
	get_tree().create_timer(RESET_CONFIRM_S).timeout.connect(
		_on_reset_window_over.bind(cup, generation))


func _on_reset_window_over(cup: WorldCup, generation: int) -> void:
	if int(_reset_armed.get(cup.id, 0)) == generation:
		_disarm(cup)


## True cat RESET-ul cupei asteapta a doua atingere.
func is_reset_armed(cup: WorldCup) -> bool:
	return int(_reset_armed.get(cup.id, 0)) != 0


func _disarm(cup: WorldCup) -> void:
	_reset_armed[cup.id] = 0
	var box: Dictionary = _boxes.get(cup.id, {})
	if box.is_empty():
		return
	var reset := box.reset as Button
	reset.text = RESET_TEXT
	_style_reset(reset, false)


## Cutiile se reimprospateaza (intoarcerea din cursa arata CONTINUE), apoi
## focus pe cupa jucata ultima (sau pe prima) — navigare cu tastatura/gamepad.
func _on_visibility_changed() -> void:
	if not visible or _start_buttons.is_empty():
		return
	var index := maxi(GameState.WORLD_CUPS.find(GameState.champ_cup), 0)
	_show_page(index)
	refresh()
	_start_buttons[index].grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


## Bulinele paginatorului: cea curenta ruginie, restul crem.
class _Dots extends Control:
	var count := 4
	var current := 0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var gap := 30.0
		var x0 := size.x * 0.5 - gap * (count - 1) * 0.5
		for i in count:
			var c := Vector2(x0 + gap * i, size.y * 0.5)
			draw_circle(c, 9.0, PostcardStyle.RUST if i == current else PostcardStyle.CREAM, true, -1.0, true)


## Cele patru timbre 2 x 2, cu drumul punctat dintre ele: 1 -> 2, apoi inapoi
## pe sub randul de sus pana deasupra lui 3, apoi 3 -> 4 (ordinea curselor).
class _Route extends Control:
	const GAP := Vector2(54, 30)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_layout)

	func _layout() -> void:
		var stamps := get_children()
		var w := (size.x - GAP.x) * 0.5
		var h := (size.y - GAP.y) * 0.5
		for i in stamps.size():
			var c := stamps[i] as Control
			c.position = Vector2((i % 2) * (w + GAP.x), (i / 2) * (h + GAP.y))
			c.size = Vector2(w, h)
		queue_redraw()

	func _draw() -> void:
		var stamps := get_children()
		if stamps.size() < 4:
			return
		var w := (size.x - GAP.x) * 0.5
		var h := (size.y - GAP.y) * 0.5
		var col := PostcardStyle.ON_TEAL
		# 1 -> 2 si 3 -> 4: orizontal, in culoarul dintre coloane.
		for row in 2:
			var y := row * (h + GAP.y) + h * 0.5
			_dotted(Vector2(w + 6.0, y), Vector2(w + GAP.x - 14.0, y), col)
			_head(Vector2(w + GAP.x - 6.0, y), Vector2.RIGHT, col)
		# 2 -> 3: din coltul lui 2, pe culoarul dintre randuri, spre stanga,
		# apoi in jos in timbrul 3.
		var y_mid := h + GAP.y * 0.5
		var x_end := w * 0.5
		_dotted(Vector2(size.x - w * 0.15, h + 4.0), Vector2(size.x - w * 0.15, y_mid), col)
		_dotted(Vector2(size.x - w * 0.15, y_mid), Vector2(x_end, y_mid), col)
		_head(Vector2(x_end, h + GAP.y + 2.0), Vector2.DOWN, col)

	func _dotted(a: Vector2, b: Vector2, col: Color) -> void:
		var n := int(a.distance_to(b) / 11.0)
		for i in n + 1:
			draw_circle(a.lerp(b, float(i) / float(maxi(n, 1))), 2.8, col, true, -1.0, true)

	func _head(tip: Vector2, dir: Vector2, col: Color) -> void:
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 14.0 + side * 9.0,
			tip - dir * 14.0 - side * 9.0]), col)
