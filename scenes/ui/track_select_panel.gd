class_name TrackSelectPanel
extends Control
## QUICK RACE in stilul „carte postala" (dec 2026, macheta din
## docs/ui_redesign/macheta_quick_race.jpg). Antetul de hartie: INAPOI, titlul
## si, in dreapta, DIFFICULTY cu treptele BRONZE / SILVER / GOLD. Dedesubt
## „—— CHOOSE A TRACK ——" si grila de timbre, patru pe rand, cate unul per pista
## din `QuickRaceTracks.indices()` — NU tot GameState.TRACK_SCENES, care tine
## si bancurile de test ale uneltelor (#680). Jos, banda de hartie cu pista
## aleasa (pin, nume, tara, stampila) si butonul galben RACE. Pe PC, in locul
## stampilei, PLAYERS 1 / 2 (`PlayersSelector`): cu doi, ecranul se imparte.
##
## Doar grila deruleaza (cu degetul oriunde pe ea, sau cu rotita); antetul si
## banda de jos stau pe loc. Fara paginator: lista e una singura, verticala.
##
## Ca in cariera: tap pe un timbru il ALEGE (timbru galben + pin, banda arata
## pista); tap pe cel ales sau pe RACE porneste cursa.

signal back_pressed

const COLUMNS := 4
## Inaltimea timbrului ca fractie din latime (macheta: 285 / 420).
const CARD_ASPECT := 0.68
## Latimea butonului RACE ca fractie din banda de jos (macheta: 620 / 1725).
const RACE_SHARE := 0.36
## Pastrate pentru ecranele care inca folosesc antetul vechi (CREDITS) si
## selectorul de nivel in stilul vechi.
const TITLE_COLOR := Color(0.93, 0.95, 0.99)
const SUBTITLE_COLOR := Color(0.55, 0.62, 0.74)
## Textul „CHOOSE A TRACK" si liniile lui, pe teal.
const CHOOSE_COLOR := Color("#fbf0d2")

var _grid: GridContainer
var _scroll: TouchScrollContainer
var _cards: Array[TrackCard] = []
## Pista aleasa (index in TRACK_SCENES).
var _selected := -1
var _race: PostcardButton
var _bar_name: FitLabel
var _bar_region: Label
var _bar_dot: TrackCard._Dot
## PLAYERS 1 / 2; null pe telefon (vezi `PlayersSelector.available`).
var players: PlayersSelector


func _ready() -> void:
	PostcardStyle.prepare_root(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var selector := AiSkillSelector.new()
	selector.postcard = true
	selector.in_header = true
	var header := PostcardStyle.header("QUICK RACE", back_pressed.emit, selector, false)
	# Titlul la marimea din macheta (litera de ~36 px), dar fara sa umfle banda:
	# eticheta sta intr-un suport fara inaltime minima si iese egal sus/jos.
	# Pusa direct in rand, inaltimea ei de rand (~66 px) ar duce banda la 70+.
	var title := header.find_child("Title", true, false) as FitLabel
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.replace_by(holder)
	holder.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.grow_vertical = Control.GROW_DIRECTION_BOTH
	# Treptele au 56 px de atingere; banda ramane cat cea din macheta.
	(header.get_theme_stylebox("panel") as StyleBox).content_margin_top = 1
	(header.get_theme_stylebox("panel") as StyleBox).content_margin_bottom = 1
	root.add_child(header)
	root.add_child(_build_choose())

	# Se trage cu degetul oriunde pe grila, inclusiv peste timbre; o tragere
	# nu apasa timbrul de sub deget. Bara de derulare nu se vede (macheta).
	_scroll = TouchScrollContainer.new()
	_scroll.name = "TrackScroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	root.add_child(_scroll)
	# Marginea interioara: umbra timbrelor si conturul de focus nu se taie.
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 8)
	_scroll.add_child(pad)
	_grid = GridContainer.new()
	_grid.name = "TrackGrid"
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 12)
	pad.add_child(_grid)

	_selected = focus_card_index()
	for i in QuickRaceTracks.indices():
		var card := TrackCard.new().setup(i)
		card.postcard = true
		card.compact = true
		card.selected = i == _selected
		card.size_flags_vertical = Control.SIZE_FILL
		card.pressed.connect(_on_card_pressed.bind(i))
		_grid.add_child(card)
		_cards.append(card)
	_grid.resized.connect(_fit_cards)

	root.add_child(_build_bar())
	_refresh_bar()
	visibility_changed.connect(_on_visibility_changed)


## „—— CHOOSE A TRACK ——" pe teal, intre doua linii.
func _build_choose() -> Control:
	var row := HBoxContainer.new()
	row.name = "ChooseTrack"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	row.add_child(PostcardStyle.rule(CHOOSE_COLOR, 104.0, 2.0))
	var label := PostcardStyle.label("CHOOSE A TRACK", 28, CHOOSE_COLOR)
	label.name = "Subtitle"
	row.add_child(label)
	row.add_child(PostcardStyle.rule(CHOOSE_COLOR, 104.0, 2.0))
	return row


## Banda de jos: pin, pista aleasa, stampila, bara, apoi RACE galben.
func _build_bar() -> Control:
	var bar := PostcardStyle.paper_panel(PostcardStyle.paper(14.0), Vector4(30, 5, 5, 5))
	bar.name = "RaceBar"
	bar.custom_minimum_size = Vector2(0, 96)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	bar.add_child(row)

	var pin := PostcardStyle.icon("pin_rust", 0.0)
	pin.custom_minimum_size = Vector2(52, 70)
	pin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pin)
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", -6)
	row.add_child(names)
	_bar_name = PostcardStyle.fit_label("", 44, 18)
	_bar_name.name = "TrackName"
	_bar_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	names.add_child(_bar_name)
	var region_row := HBoxContainer.new()
	region_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region_row.add_theme_constant_override("separation", 10)
	names.add_child(region_row)
	_bar_dot = TrackCard._Dot.new()
	_bar_dot.radius = 8.0
	_bar_dot.custom_minimum_size = Vector2(18, 18)
	region_row.add_child(_bar_dot)
	_bar_region = PostcardStyle.label("", 26)
	_bar_region.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	region_row.add_child(_bar_region)

	if PlayersSelector.available():
		players = PlayersSelector.new()
		row.add_child(players)
	else:
		row.add_child(_build_stamp())
	row.add_child(PostcardStyle.divider(PostcardStyle.INK, 58.0, 3.0))

	_race = PostcardButton.new()
	_race.name = "RaceButton"
	_race.text = "RACE"
	_race.look = PostcardButton.Look.YELLOW
	_race.icon_name = "flag"
	_race.icon_side = 84.0
	_race.font_max = 80
	_race.height_ratio = 0.92
	_race.gap = 34.0
	_race.arrow_side = 56.0
	_race.show_divider = false
	_race.center_content = true
	# Marginile negative: altfel fontul s-ar opri la inaltimea de rand (~1.2 em)
	# si RACE ar iesi cu o treime mai mic decat in macheta, sau banda ar creste.
	_race.v_margin = -8.0
	_race.custom_minimum_size = Vector2(0, 86)
	_race.pressed.connect(func() -> void: GameState.start_quick_race(_selected))
	row.add_child(_race)
	bar.resized.connect(func() -> void:
		_race.custom_minimum_size.x = roundf(bar.size.x * RACE_SHARE))
	return bar


## Stampila din macheta: valurile trec pe sub inelul cu pagoda. Doar pe telefon;
## pe PC locul ei il ia PLAYERS.
func _build_stamp() -> Control:
	var stamp := Control.new()
	stamp.name = "Stamp"
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.custom_minimum_size = Vector2(150, 82)
	var waves := PostcardStyle.icon("waves", 0.0)
	waves.size = Vector2(82, 54)
	waves.position = Vector2(0, 26)
	stamp.add_child(waves)
	var ring := PostcardStyle.icon("stamp_pagoda", 0.0)
	ring.size = Vector2(82, 82)
	ring.position = Vector2(54, 0)
	stamp.add_child(ring)
	return stamp


## Inaltimea urmeaza latimea coloanei, ca imaginea sa-si pastreze formatul pe
## orice ecran (stretch "expand" lasa latimea sa varieze cu telefonul).
func _fit_cards() -> void:
	if _cards.is_empty():
		return
	var sep := float(_grid.get_theme_constant("h_separation"))
	var width := (_grid.size.x - sep * (COLUMNS - 1)) / COLUMNS
	var height := roundf(width * CARD_ASPECT)
	for card in _cards:
		if not is_equal_approx(card.custom_minimum_size.y, height):
			card.custom_minimum_size.y = height


## Primul tap alege pista; al doilea (pe cea aleasa) porneste cursa.
func _on_card_pressed(index: int) -> void:
	if index == _selected:
		GameState.start_quick_race(index)
		return
	select_track(index)


## Alege pista: timbrul galben cu pin, iar banda de jos o arata.
func select_track(index: int) -> void:
	_selected = index
	for card in _cards:
		card.set_selected(card.track_index == index)
	_refresh_bar()


## Pista aleasa acum (index in TRACK_SCENES).
func selected_track() -> int:
	return _selected


func _refresh_bar() -> void:
	if _bar_name == null or _selected < 0:
		return
	var info := TrackInfo.for_track(_selected)
	_bar_name.set_fit_text(tr(info.display_name).to_upper())
	_bar_region.text = tr(info.region)
	_bar_dot.color = info.accent
	_bar_dot.queue_redraw()


## La deschidere: alesa e pista jucata ultima (conturul de focus si punctul de
## plecare pentru navigarea cu sageti/gamepad), derulata in vedere.
func _on_visibility_changed() -> void:
	if visible and not _cards.is_empty():
		var card := focus_card()
		select_track(card.track_index)
		card.grab_focus.call_deferred()


## Cartonasul pistei jucate ultima; primul cartonas daca ea nu e in grila (la
## prima pornire `selected_track` e 0 = Dunele, banc de test). Inainte se lua
## `selected_track` direct ca pozitie in grila, ceea ce merge doar cat grila e
## identica cu TRACK_SCENES.
func focus_card() -> TrackCard:
	for card in _cards:
		if card.track_index == GameState.selected_track:
			return card
	return _cards[0]


## Indexul pistei de pe care porneste alegerea (vezi `focus_card`).
func focus_card_index() -> int:
	var list := QuickRaceTracks.indices()
	if GameState.selected_track in list:
		return GameState.selected_track
	return list[0] if not list.is_empty() else -1


## Cartonasele, in ordinea din grila (pentru sonde).
func cards() -> Array[TrackCard]:
	return _cards


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


## Antetul vechi (inainte de „carte postala"): `<  BACK`, titlu si subtitlu
## intre doua linii. Il mai foloseste CREDITS.
static func build_header(title_text: String, subtitle_text: String,
		on_back: Callable) -> Control:
	var header := Control.new()
	header.custom_minimum_size = Vector2(0, 96)

	var titles := VBoxContainer.new()
	titles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 2)
	header.add_child(titles)
	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	titles.add_child(title)

	# "—— ALEGE PISTA ——": doua linii subtiri de o parte si de alta.
	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override("separation", 16)
	titles.add_child(sub_row)
	sub_row.add_child(_rule())
	var subtitle := Label.new()
	subtitle.text = subtitle_text
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", SUBTITLE_COLOR)
	sub_row.add_child(subtitle)
	sub_row.add_child(_rule())

	var back := Button.new()
	back.text = "<  BACK"
	back.custom_minimum_size = Vector2(160, 56)
	back.position = Vector2(0, 8)
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_size_override("font_size", 20)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.09, 0.12, 0.19)
	box.border_color = Color(0.30, 0.38, 0.52)
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	var box_hover := box.duplicate() as StyleBoxFlat
	box_hover.border_color = Color(0.55, 0.64, 0.80)
	var box_pressed := box.duplicate() as StyleBoxFlat
	box_pressed.bg_color = Color(0.14, 0.18, 0.27)
	back.add_theme_stylebox_override("normal", box)
	back.add_theme_stylebox_override("hover", box_hover)
	back.add_theme_stylebox_override("pressed", box_pressed)
	back.pressed.connect(on_back)
	header.add_child(back)
	return header


static func _rule() -> Control:
	var line := ColorRect.new()
	line.color = Color(0.30, 0.37, 0.50)
	line.custom_minimum_size = Vector2(90, 2)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line
