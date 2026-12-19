class_name CareerPanel
extends Control
## CAREER in stilul „carte postala" (dec 2026, macheta din
## docs/ui_redesign/macheta_career.jpg). In stanga pasaportul (YOUR JOURNEY:
## punctele din maxim cu bara lor, masinile castigate, medaliile pe culori) si
## urmatoarea masina de castigat (poza ei, numele, cate puncte mai lipsesc —
## carligul carierei, 19 nov 2026). In dreapta o lume pe pagina, cu
## paginatorul in antet (< WORLD 1 FREE >): cele patru piste ca timbre, iar
## dedesubt bara galbena RACE cu pista aleasa.
##
## Tap pe un timbru il ALEGE (timbru galben + pin, bara arata pista); tap pe
## cel ales sau pe RACE deschide foaia pistei (RACE cu punctele ei, eticheta
## BONUS, TIME TRIAL). Lumea sigilata arata pistele stinse, cu lacat, si cate
## puncte mai lipsesc.
##
## Fiecare lume are pagina ei (`World_<id>`), reconstruita la progress_changed:
## o deblocare schimba structura (timbre in loc de lacat), nu doar un text.

signal back_pressed

const GOLD := Color(0.95, 0.78, 0.25)
const SILVER := Color(0.80, 0.83, 0.88)
const BRONZE := Color(0.75, 0.50, 0.30)
## Cutiile foii pistei (pastrate pentru alte ecrane care le citesc).
const BOX_COLOR := Color(0.09, 0.12, 0.19)
const BOX_BORDER := Color(0.20, 0.27, 0.40)
const NEXT_CAR_POINTS := "%d MORE POINT"
const NEXT_CAR_POINTS_PLURAL := "%d MORE POINTS"

## Referinte pastrate pentru reimprospatare (si pentru sonda).
## „32 / 64" (cuvantul POINTS sta in eticheta de langa).
var _points_label: Label
var _progress: _Progress
## Urmatoarea masina: numele si pastila cu punctele care mai lipsesc.
var _next_car_name: FitLabel
var _next_car_points: Label
var _next_car_pill: Control
var _next_car_image: TextureRect
var _thumbs: CarThumbs
## „CARS  3 / 10".
var _cars_label: Label
var _medals_row: HBoxContainer
var _pages: Control
var _world_label: FitLabel
var _free_stamp: Control
var _race_bar: PostcardButton
var _bar_name: FitLabel
var _bar_region: Label
var _bar_dot: TrackCard._Dot
var _first_card: TrackCard
## Lumea aratata (index in Career.worlds()).
var _world := 0
## world.id -> id-ul pistei alese pe pagina ei.
var _selected: Dictionary = {}
## Foaia pistei deschisa (null = inchisa).
var _sheet: Control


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
	root.add_child(PostcardStyle.header("CAREER", back_pressed.emit, _build_pager()))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 26)
	root.add_child(body)

	var left := VBoxContainer.new()
	left.name = "Left"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.42
	left.add_theme_constant_override("separation", 20)
	body.add_child(left)
	left.add_child(_build_passport())
	left.add_child(_build_next_car())

	var right := VBoxContainer.new()
	right.name = "Right"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 22)
	body.add_child(right)
	_pages = Control.new()
	_pages.name = "Worlds"
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_pages)
	right.add_child(_build_race_bar())

	_thumbs = CarThumbs.new()
	add_child(_thumbs)
	_thumbs.thumb_ready.connect(_on_thumb_ready)

	_world = _world_of_selected()
	_refresh()
	Career.progress_changed.connect(_refresh)
	visibility_changed.connect(_on_visibility_changed)


# ------------------------------------------------------------------ antet

func _build_pager() -> Control:
	var row := HBoxContainer.new()
	row.name = "WorldPager"
	row.add_theme_constant_override("separation", 18)
	var prev := _pager_button("chevron_left")
	prev.name = "PrevWorld"
	prev.pressed.connect(func() -> void: show_world(_world - 1))
	row.add_child(prev)
	_world_label = PostcardStyle.fit_label("", 46, 22)
	_world_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_world_label.custom_minimum_size = Vector2(170, 0)
	_world_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_world_label)
	_free_stamp = _FreeStamp.new()
	row.add_child(_free_stamp)
	var nxt := _pager_button("chevron_right")
	nxt.name = "NextWorld"
	nxt.pressed.connect(func() -> void: show_world(_world + 1))
	row.add_child(nxt)
	return row


func _pager_button(icon_name: String) -> PostcardButton:
	var b := PostcardButton.new()
	b.icon_name = icon_name
	b.icon_center = true
	b.icon_side = 30.0
	b.show_arrow = false
	b.show_divider = false
	b.look = PostcardButton.Look.PAPER_LIGHT
	b.custom_minimum_size = Vector2(64, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


# ------------------------------------------------------------- pasaportul

## YOUR JOURNEY: punctele mari, bara, masinile, medaliile pe culori.
func _build_passport() -> Control:
	var style := PostcardStyle.paper(14.0)
	style.stripes_width = 20.0
	var box := PostcardStyle.paper_panel(style, Vector4(44, 14, 22, 16))
	box.name = "Passport"
	# Pașaportul ia cât îi trebuie; restul înălțimii merge la mașina următoare.
	box.size_flags_vertical = Control.SIZE_FILL
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	box.add_child(column)

	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	var title := PostcardStyle.fit_label("YOUR JOURNEY", 46, 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	title_row.add_child(PostcardStyle.icon("stamp_pagoda", 64.0, Color(1, 1, 1, 0.7)))

	var points_row := HBoxContainer.new()
	points_row.add_theme_constant_override("separation", 12)
	column.add_child(points_row)
	_points_label = PostcardStyle.label("", 72, PostcardStyle.INK, PostcardStyle.clean_font(PostcardStyle.FONT_DISPLAY))
	_points_label.name = "PointsLabel"
	_points_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	points_row.add_child(_points_label)
	var points_word := PostcardStyle.fit_label("POINTS", 34, 16)
	points_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	points_word.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	points_word.size_flags_vertical = Control.SIZE_FILL
	points_row.add_child(points_word)

	_progress = _Progress.new()
	column.add_child(_progress)

	var cars_row := HBoxContainer.new()
	cars_row.add_theme_constant_override("separation", 16)
	column.add_child(cars_row)
	cars_row.add_child(PostcardStyle.icon("car", 62.0))
	cars_row.add_child(PostcardStyle.divider(PostcardStyle.INK, 30.0, 2.5))
	_cars_label = PostcardStyle.fit_label("", 36, 16)
	_cars_label.name = "CarsLabel"
	_cars_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_cars_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cars_row.add_child(_cars_label)

	column.add_child(PostcardStyle.rule(PostcardStyle.INK, 0.0, 2.0))
	_medals_row = HBoxContainer.new()
	_medals_row.add_theme_constant_override("separation", 10)
	column.add_child(_medals_row)
	return box


# ------------------------------------------------------ urmatoarea masina

func _build_next_car() -> Control:
	var style := PostcardStyle.paper(14.0)
	style.stripes_width = 20.0
	var box := PostcardStyle.paper_panel(style, Vector4(40, 12, 18, 14))
	box.name = "NextCar"
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	box.add_child(column)
	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	var title := PostcardStyle.fit_label("NEXT CAR", 46, 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	title_row.add_child(PostcardStyle.icon("waves", 60.0, Color(1, 1, 1, 0.8)))

	var stage := _Showcase.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(stage)
	_next_car_image = TextureRect.new()
	_next_car_image.name = "NextCarImage"
	_next_car_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_next_car_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_next_car_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_car_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(_next_car_image)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	column.add_child(name_row)
	_next_car_name = PostcardStyle.fit_label("", 46, 12)
	_next_car_name.name = "NextCarName"
	_next_car_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_next_car_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_car_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(_next_car_name)
	var pill := PostcardStyle.paper_panel(PostcardStyle.paper(10.0, PostcardStyle.RUST),
		Vector4(16, 2, 16, 4))
	(pill.get_theme_stylebox("panel") as PaperStyleBox).shadow_offset = Vector2(2, 3)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(pill)
	_next_car_pill = pill
	_next_car_points = PostcardStyle.label("", 26, PostcardStyle.CREAM)
	_next_car_points.name = "NextCarPoints"
	_next_car_points.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pill.add_child(_next_car_points)
	return box


# ------------------------------------------------------------- bara RACE

func _build_race_bar() -> Control:
	_race_bar = PostcardButton.new()
	_race_bar.name = "RaceBar"
	_race_bar.text = "RACE"
	_race_bar.look = PostcardButton.Look.YELLOW
	_race_bar.icon_name = "flag"
	_race_bar.icon_side = 96.0
	_race_bar.font_max = 86
	_race_bar.height_ratio = 0.76
	_race_bar.gap = 30.0
	_race_bar.arrow_side = 64.0
	_race_bar.show_divider = false
	_race_bar.center_content = true
	_race_bar.custom_minimum_size = Vector2(0, 104)
	_race_bar.pressed.connect(func() -> void:
		var world := Career.worlds()[_world]
		if Career.is_world_unlocked(world):
			_open_sheet(_selected_in(world)))
	var lead := VBoxContainer.new()
	lead.name = "Lead"
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.alignment = BoxContainer.ALIGNMENT_CENTER
	lead.add_theme_constant_override("separation", -4)
	_race_bar.add_child(lead)
	_bar_name = PostcardStyle.fit_label("", 42, 18)
	_bar_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lead.add_child(_bar_name)
	var region_row := HBoxContainer.new()
	region_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region_row.add_theme_constant_override("separation", 10)
	lead.add_child(region_row)
	_bar_dot = TrackCard._Dot.new()
	_bar_dot.radius = 9.0
	_bar_dot.custom_minimum_size = Vector2(20, 20)
	region_row.add_child(_bar_dot)
	_bar_region = PostcardStyle.label("", 28)
	_bar_region.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	region_row.add_child(_bar_region)
	_race_bar.resized.connect(func() -> void:
		var w := roundf(_race_bar.size.x * 0.30)
		_race_bar.set_lead_width(w)
		lead.position = Vector2(_race_bar.pad + 10.0, 0.0)
		lead.size = Vector2(w - 10.0, _race_bar.size.y))
	return _race_bar


# ------------------------------------------------------------ reimprospatare

func _refresh() -> void:
	_points_label.text = "%d / %d" % [Career.points(), Career.max_points()]
	_progress.fraction = Career.progress_fraction()
	_progress.queue_redraw()
	_cars_label.text = tr("CARS  %d / %d") % [Career.earned_car_count(), Career.garage_size()]
	_refresh_next_car()

	for child in _medals_row.get_children():
		child.free()
	var counts := Career.medal_counts()
	for entry in [[Career.MEDAL_GOLD, "medal_gold"], [Career.MEDAL_SILVER, "medal_silver"],
			[Career.MEDAL_BRONZE, "medal_bronze"]]:
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 6)
		cell.add_child(PostcardStyle.icon(entry[1], 50.0))
		var n := PostcardStyle.label("x%d" % int(counts[entry[0]]), 34, PostcardStyle.INK, PostcardStyle.clean_font(PostcardStyle.FONT_DISPLAY))
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		cell.add_child(n)
		_medals_row.add_child(cell)

	for child in _pages.get_children():
		child.free()
	_first_card = null
	var worlds := Career.worlds()
	for i in worlds.size():
		var page := _build_world(worlds[i])
		_pages.add_child(page)
	show_world(_world)


## Pe progresul real (`Career.next_car_reward`), nu pe comutatorul de
## dezvoltator: pasaportul spune ce ai castigat.
func _refresh_next_car() -> void:
	var reward := Career.next_car_reward()
	if reward == null:
		_next_car_name.text = tr("ALL CARS EARNED")
		_next_car_pill.visible = false
		_next_car_image.texture = null
		return
	var missing := maxi(0, reward.points - Career.points())
	_next_car_name.text = tr(Career.car_display_name(reward.car)).to_upper()
	_next_car_points.text = tr_n(NEXT_CAR_POINTS, NEXT_CAR_POINTS_PLURAL, missing) % missing
	_next_car_pill.visible = true
	_next_car_image.texture = CarThumbs.cached(reward.car)


func _on_thumb_ready(index: int, texture: Texture2D) -> void:
	var reward := Career.next_car_reward()
	if reward != null and (GameState.CAR_DATA[index] as CarData).id == reward.car:
		_next_car_image.texture = texture


## Pe progresul real (`Career.next_car_reward`): „NEXT CAR  POLICE  ·  2 MORE
## POINTS", pe un rand (alte ecrane, sonde).
static func next_car_text() -> String:
	var reward := Career.next_car_reward()
	if reward == null:
		return _tr("ALL CARS EARNED")
	var missing := maxi(0, reward.points - Career.points())
	# Sablonul intreg, cu plural (nu „POINT"/„POINTS" lipit la coada).
	return String(TranslationServer.translate_plural("NEXT CAR  %s  ·  %d MORE POINT",
		"NEXT CAR  %s  ·  %d MORE POINTS", missing)) % [
		_tr(Career.car_display_name(reward.car)).to_upper(), missing]


# -------------------------------------------------------------- paginile

func _build_world(world: CareerWorld) -> Control:
	var page := PanelContainer.new()
	page.name = "World_%s" % world.id
	page.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Career.is_world_unlocked(world):
		page.add_child(_build_grid(world))
	else:
		page.add_child(_build_sealed(world))
	return page


func _build_grid(world: CareerWorld) -> Control:
	var grid := _Grid.new()
	var selected := _selected_in(world)
	for track_id in world.tracks:
		var index := TrackInfo.index_of_id(track_id)
		if index < 0:
			continue # config stricat: validate() l-a raportat deja
		var card := TrackCard.new().setup(index)
		card.postcard = true
		card.selected = track_id == selected
		var state := Career.track_state(track_id)
		card.set_medals(int(state.race_medal), int(state.tt_medal),
			Career.has_bonus(track_id))
		var id := track_id
		card.pressed.connect(_on_card_pressed.bind(world, id))
		grid.add_child(card)
	return grid


## Lumea sigilata: timbrele stinse, cu lacat, si pe mijloc cate puncte lipsesc.
func _build_sealed(world: CareerWorld) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grid := _Grid.new()
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(grid)
	for track_id in world.tracks:
		var index := TrackInfo.index_of_id(track_id)
		if index >= 0:
			grid.add_child(_SealedStamp.new().setup(index))
	var missing := Career.points_missing(world)
	var pill := PostcardStyle.paper_panel(PostcardStyle.paper(12.0, PostcardStyle.RUST),
		Vector4(26, 8, 26, 10))
	pill.set_anchors_preset(Control.PRESET_CENTER)
	pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pill.grow_vertical = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	pill.add_child(row)
	row.add_child(PostcardStyle.icon("lock", 40.0, PostcardStyle.CREAM))
	var label := PostcardStyle.label(tr_n("SEALED — %d MORE POINT", "SEALED — %d MORE POINTS",
		missing) % missing, 34, PostcardStyle.CREAM)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(label)
	holder.add_child(pill)
	return holder


## Lumea `index` pe ecran (si in antet); bara arata pista aleasa in ea.
func show_world(index: int) -> void:
	var worlds := Career.worlds()
	if worlds.is_empty():
		return
	_world = posmod(index, worlds.size())
	var world := worlds[_world]
	for i in _pages.get_child_count():
		(_pages.get_child(i) as Control).visible = i == _world
	_world_label.text = tr(world.display_name)
	_free_stamp.visible = world.free
	var unlocked := Career.is_world_unlocked(world)
	_race_bar.disabled = not unlocked
	var info := TrackInfo.for_track(maxi(TrackInfo.index_of_id(_selected_in(world)), 0))
	_bar_name.text = tr(info.display_name).to_upper()
	_bar_region.text = tr(info.region)
	_bar_dot.color = info.accent
	_bar_dot.queue_redraw()
	_first_card = null
	for card in _cards_of(_world):
		if card.selected or _first_card == null:
			_first_card = card


func _cards_of(world_index: int) -> Array[TrackCard]:
	var out: Array[TrackCard] = []
	if world_index >= _pages.get_child_count():
		return out
	for n in _pages.get_child(world_index).find_children("*", "TrackCard", true, false):
		out.append(n as TrackCard)
	return out


## Pista aleasa pe pagina lumii: cea de pe disc daca e a lumii, altfel prima.
func _selected_in(world: CareerWorld) -> StringName:
	if _selected.has(world.id):
		return _selected[world.id]
	var current := TrackInfo.for_track(GameState.selected_track).id \
		if GameState.selected_track >= 0 and GameState.selected_track < GameState.TRACK_SCENES.size() \
		else &""
	var pick: StringName = current if current in world.tracks else world.tracks[0]
	_selected[world.id] = pick
	return pick


## Lumea pistei de pe disc, daca e deschisa; altfel prima.
func _world_of_selected() -> int:
	var worlds := Career.worlds()
	if GameState.selected_track < 0 or GameState.selected_track >= GameState.TRACK_SCENES.size():
		return 0
	var id := TrackInfo.for_track(GameState.selected_track).id
	for i in worlds.size():
		if id in worlds[i].tracks and Career.is_world_unlocked(worlds[i]):
			return i
	return 0


## Primul tap alege pista; al doilea (pe cea aleasa) deschide foaia.
func _on_card_pressed(world: CareerWorld, id: StringName) -> void:
	if _selected_in(world) == id:
		_open_sheet(id)
		return
	_selected[world.id] = id
	for card in _cards_of(_world):
		card.set_selected(TrackInfo.for_track(card.track_index).id == id)
	show_world(_world)


## Focus pe o pista deblocata la deschidere (navigare cu tastatura/gamepad).
func _on_visibility_changed() -> void:
	if not visible:
		return
	if _first_card != null:
		_first_card.grab_focus.call_deferred()
	# Poza urmatoarei masini: randata o data, la prima deschidere (headless nu).
	var reward := Career.next_car_reward()
	_thumbs.render_missing(reward.car if reward != null else &"")
	_refresh_next_car()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		# Intai se inchide foaia; panoul abia la a doua apasare.
		if _sheet != null:
			_close_sheet()
		else:
			back_pressed.emit()


## Foaia pistei: fundal semi-opac care inchide la tap, cu un panou centrat
## (nume, RACE cu punctele pistei, eticheta BONUS a provocarii, TIME TRIAL,
## BACK). Un tap pe card nu mai porneste cursa direct: jucatorul alege intai
## modul.
func _open_sheet(track_id: StringName) -> void:
	_close_sheet()
	var index := TrackInfo.index_of_id(track_id)
	if index < 0:
		return
	var info := TrackInfo.for_track(index)
	var state := Career.track_state(track_id)

	_sheet = Control.new()
	_sheet.name = "TrackSheet"
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	# Modala si pentru sageti / maneta: raftul de dedesubt iese din navigare.
	PadFocus.open_modal(_sheet)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed \
				or event is InputEventScreenTouch and event.pressed:
			_close_sheet())
	_sheet.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(center)
	var box := _make_box()
	box.custom_minimum_size = Vector2(560, 0)
	center.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	box.get_child(0).add_child(column)

	var title := _label(tr(info.display_name).to_upper(), 46, PostcardStyle.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	# RACE: locul cel mai bun si punctele stranse pe pista (loc + bonus) din 4
	# (bonusul NO RETRY exista pe fiecare pista).
	var race_btn := _sheet_button(tr("RACE"), tr("%s  ·  %d / %d PTS") % [
		_place_name(int(state.race_medal)), Career.track_points(track_id),
		Career.MAX_TRACK_POINTS])
	race_btn.name = "RaceButton"
	race_btn.pressed.connect(func() -> void:
		Career.start_track(track_id, Career.Mode.RACE))
	column.add_child(race_btn)

	# Bonusul (+1) e in cursa normala, nu proba separata: o eticheta sub RACE,
	# nu un buton. Acelasi pe fiecare pista (NO RETRY, 19 nov 2026).
	column.add_child(bonus_label(Career.has_bonus(track_id)))

	var tt_sub := tr("NO TIME YET")
	if int(state.tt_best_ms) > 0:
		tt_sub = tr("BEST %s · %s") % [TrackCard._format_ms(int(state.tt_best_ms)),
			_medal_name(int(state.tt_medal))]
	# Doar existenta fisierului, nu parsarea lui (~100 KB): foaia se reface la
	# fiecare deschidere. Un fisier corupt iese oricum curat la start (load_ghost).
	if FileAccess.file_exists(Career.ghost_path(track_id)):
		tt_sub += " · " + tr("GHOST")
	if not info.has_targets():
		tt_sub += "  " + tr("(no targets yet)")
	var tt_btn := _sheet_button(tr("TIME TRIAL"), tt_sub)
	tt_btn.name = "TimeTrialButton"
	tt_btn.pressed.connect(func() -> void:
		Career.start_track(track_id, Career.Mode.TIME_TRIAL))
	column.add_child(tt_btn)

	var back_btn := _sheet_button(tr("BACK"), "")
	back_btn.name = "BackButton"
	back_btn.pressed.connect(_close_sheet)
	column.add_child(back_btn)
	race_btn.grab_focus.call_deferred()


const BONUS_DONE_COLOR := Color("#2f7d3a")

## Eticheta BONUS de pe foaia pistei: „BONUS +1  ·  NO RETRY  ·  DONE" cand
## bifa e pusa, altfel titlul + hint-ul pe randul de dedesubt.
func bonus_label(done: bool) -> Label:
	var label := _label(bonus_sheet_text(done), 22,
		BONUS_DONE_COLOR if done else PostcardStyle.INK_SOFT)
	label.name = "BonusLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func bonus_sheet_text(done: bool) -> String:
	var head := _tr("BONUS +%d  ·  %s") % [Career.BONUS_POINTS,
		_tr(Career.config.bonus_title)]
	return head + ("  ·  " + _tr("DONE") if done else "\n" + _tr(Career.config.bonus_hint))


func _close_sheet() -> void:
	if _sheet == null:
		return
	PadFocus.close_modal(_sheet)
	_sheet.queue_free()
	_sheet = null
	if _first_card != null:
		_first_card.grab_focus.call_deferred()


## Pentru contratimp (tinte de timp): culoarea medaliei, tradusa.
static func _medal_name(medal: int) -> String:
	match medal:
		Career.MEDAL_GOLD: return _tr("GOLD")
		Career.MEDAL_SILVER: return _tr("SILVER")
		Career.MEDAL_BRONZE: return _tr("BRONZE")
	return "—"


## Pentru cursa: medalia e locul (3/2/1 = 1st/2nd/3rd), iar jucatorul
## gandeste in locuri si puncte, nu in culori.
static func _place_name(medal: int) -> String:
	match medal:
		Career.MEDAL_GOLD: return _tr("1ST PLACE")
		Career.MEDAL_SILVER: return _tr("2ND PLACE")
		Career.MEDAL_BRONZE: return _tr("3RD PLACE")
	return _tr("NO PODIUM YET")


## `tr` din functiile statice (n-au obiect pe care sa-l cheme).
static func _tr(text: String) -> String:
	return String(TranslationServer.translate(text))


## Buton mare (>= 64 px) cu titlu si, daca e, un subtitlu pe al doilea rand.
## RACE e galben (actiunea principala), restul hartie.
func _sheet_button(text: String, subtitle: String) -> Button:
	var button := PostcardButton.new()
	button.text = text if subtitle == "" else "%s\n%s" % [text, subtitle]
	button.look = PostcardButton.Look.YELLOW if text == tr("RACE") else PostcardButton.Look.PAPER
	button.show_arrow = subtitle != ""
	button.font_max = 32
	button.font_min = 14
	button.height_ratio = 0.78
	button.custom_minimum_size = Vector2(0, 84 if subtitle != "" else 64)
	return button


## Foaia pistei: hartie crema cu banda de dungi; continutul intra in
## `get_child(0)` (un MarginContainer).
func _make_box() -> PanelContainer:
	var style := PostcardStyle.paper(16.0)
	style.stripes_width = 20.0
	var box := PostcardStyle.paper_panel(style, Vector4(20, 0, 0, 0))
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	box.add_child(margin)
	return box


func _label(text: String, font_size: int, color: Color) -> Label:
	return PostcardStyle.label(text, font_size, color)


## Bara de progres a pasaportului: hartie deschisa, umplere ruginie, contur.
class _Progress extends Control:
	var fraction := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(1, 2), size - Vector2(2, 4))
		var box := StyleBoxFlat.new()
		box.bg_color = PostcardStyle.CREAM_LIGHT
		box.border_color = PostcardStyle.INK
		box.set_border_width_all(3)
		box.set_corner_radius_all(int(r.size.y * 0.5))
		box.anti_aliasing = true
		draw_style_box(box, r)
		var f := clampf(fraction, 0.0, 1.0)
		if f > 0.0:
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color("#e2621b")
			fill.set_corner_radius_all(int((r.size.y - 8.0) * 0.5))
			fill.anti_aliasing = true
			var inner := r.grow(-4.0)
			inner.size.x = maxf(inner.size.y, inner.size.x * f)
			draw_style_box(fill, inner)


## Scena masinii urmatoare: munti in tonuri de nisip dupa ea.
class _Showcase extends Control:
	var _mountains: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 90)
		clip_contents = true
		_mountains = PostcardStyle.tex("mountains")

	func _draw() -> void:
		if _mountains == null:
			return
		var h := size.y * 0.62
		var w := h * 260.0 / 160.0
		var x := 0.0
		while x < size.x:
			draw_texture_rect(_mountains, Rect2(Vector2(x, size.y * 0.16), Vector2(w, h)), false,
				Color(1, 1, 1, 0.55))
			x += w * 0.92


## Grila 2 x 2 a timbrelor unei lumi, cu liniile punctate dintre ele.
class _Grid extends Control:
	const GAP := Vector2(34, 22)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_layout)
		child_entered_tree.connect(func(_n: Node) -> void: _layout.call_deferred())

	func _layout() -> void:
		var w := (size.x - GAP.x) * 0.5
		var h := (size.y - GAP.y) * 0.5
		var i := 0
		for c in get_children():
			var ctl := c as Control
			if ctl == null:
				continue
			ctl.position = Vector2((i % 2) * (w + GAP.x), (i / 2) * (h + GAP.y))
			ctl.size = Vector2(w, h)
			i += 1
		queue_redraw()

	func _draw() -> void:
		var col := Color(PostcardStyle.ON_TEAL, 0.75)
		var x := size.x * 0.5
		var y := size.y * 0.5
		var n := int(size.y / 12.0)
		for i in n:
			draw_circle(Vector2(x, 6.0 + i * 12.0), 2.6, col, true, -1.0, true)
		var m := int(size.x / 12.0)
		for i in m:
			draw_circle(Vector2(6.0 + i * 12.0, y), 2.6, col, true, -1.0, true)


## Timbrul unei piste dintr-o lume sigilata: imaginea stinsa si lacatul.
class _SealedStamp extends Control:
	var track_index := 0
	var _stamp: PaperStyleBox
	var _clip: Panel
	var _name: FitLabel

	func setup(index: int) -> _SealedStamp:
		track_index = index
		return self

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stamp = PostcardStyle.stamp(PostcardStyle.CREAM.darkened(0.18))
		_clip = Panel.new()
		_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color.WHITE
		cs.set_corner_radius_all(9)
		_clip.add_theme_stylebox_override("panel", cs)
		add_child(_clip)
		var thumb := TextureRect.new()
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		thumb.texture = PostcardStyle.track_texture(track_index)
		thumb.modulate = Color(0.42, 0.46, 0.46)
		_clip.add_child(thumb)
		var info := TrackInfo.for_track(track_index)
		_name = PostcardStyle.fit_label(tr(info.display_name).to_upper(), 36, 16, PostcardStyle.INK_SOFT)
		_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		add_child(_name)
		resized.connect(_layout)

	func _layout() -> void:
		var footer := clampf(size.y * 0.24, 46.0, 72.0)
		_clip.position = Vector2(11, 11)
		_clip.size = Vector2(size.x - 22.0, size.y - 11.0 - footer)
		_name.position = Vector2(24, size.y - footer)
		_name.size = Vector2(size.x - 48.0, footer - 10.0)
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		queue_redraw()

	func _draw() -> void:
		draw_style_box(_stamp, Rect2(Vector2.ZERO, size))


## Stampila FREE din antet: text ruginiu intr-un chenar rotunjit, inclinat, cu
## valuri postale langa.
class _FreeStamp extends Control:
	var _label: Label
	var _waves: Texture2D

	func _init() -> void:
		custom_minimum_size = Vector2(120, 46)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_waves = PostcardStyle.tex("waves")
		_label = PostcardStyle.label("FREE", 26, PostcardStyle.RUST)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.position = Vector2(4, 4)
		_label.size = Vector2(72, 38)
		_label.rotation_degrees = -7.0
		_label.pivot_offset = _label.size * 0.5
		add_child(_label)

	func _draw() -> void:
		draw_set_transform(Vector2(40, 23), deg_to_rad(-7.0), Vector2.ONE)
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = Color(PostcardStyle.RUST, 0.9)
		box.set_border_width_all(3)
		box.set_corner_radius_all(7)
		box.anti_aliasing = true
		draw_style_box(box, Rect2(Vector2(-36, -16), Vector2(72, 32)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _waves != null:
			draw_texture_rect(_waves, Rect2(Vector2(78, 10), Vector2(40, 26)), false,
				Color(1, 1, 1, 0.75))
