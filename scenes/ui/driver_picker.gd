class_name DriverPicker
extends Control
## Foaia CHOOSE DRIVER: se deschide peste garaj cand atingi numele soferului
## din pastila DRIVER (macheta dezvoltatorului, 11 dec 2026). In stanga,
## figurina pe un soclu, cu numele ei; in dreapta, grila de portrete; jos,
## numarul de soferi si SELECT DRIVER.
##
## De ce o foaie si nu doar sagetile: cu 16 soferi, sagetile cereau pana la
## opt apasari ca sa ajungi la unul anume si nu vedeai ce urmeaza. Grila ii
## arata pe toti odata, iar sagetile raman pentru rasfoit pe masina.
##
## Aceleasi doua stari ca pe cartonasele de masini (vezi
## `GaragePanel._refresh_cards`): rama galbena = „ma uit la el", bifa galbena =
## „e soferul meu". Atingerea unui portret doar il ARATA pe soclu; abia
## SELECT DRIVER il alege. Alegerea se salveaza pe loc — butonul spune
## „SELECT DRIVER", nu „vezi pe masina" — si garajul il pune si in vitrina.
## Soferul nu depinde de masina, deci nici de lacatul ei.

signal driver_chosen(index: int)
signal closed

const FONT_BOLD := GaragePanel.FONT_BOLD
const FONT_MEDIUM := GaragePanel.FONT_MEDIUM
const INK := GaragePanel.INK
const CREAM := GaragePanel.CREAM
const NAVY := GaragePanel.NAVY
const YELLOW := GaragePanel.YELLOW
const YELLOW_DARK := GaragePanel.YELLOW_DARK
const TITLE_COLOR := GaragePanel.TITLE_COLOR

## Foaia nu se lateste peste atat pe ecrane mari si lasa macar atata margine.
const SHEET_MAX := Vector2(1500.0, 820.0)
const SHEET_MARGIN := Vector2(36.0, 22.0)
const HEADER_H := 84.0
## Coloana din stanga (soclul si numele).
const STAGE_W := 380.0
## Cartonasul de portret: latimea minima (din ea iese numarul de coloane) si
## inaltimea fixa.
const CARD_MIN_W := 168.0
const CARD_H := 158.0
const GRID_SEP := 14
const NAME_SIZE := 54
const NAME_MIN_SIZE := 30
const CARD_NAME_SIZE := 24
const CARD_NAME_MIN := 14

var _sheet: PanelContainer
var _stage: DriverStage
var _name: Label
var _count: Label
var _select: Button
var _grid: GridContainer
var _scroll: ScrollContainer
var _cards: Array[Button] = []
var _card_names: Array[Label] = []
var _card_thumbs: Array[TextureRect] = []
var _card_marks: Array[Control] = []
var _thumbs: DriverThumbs
## Soferul de pe soclu. Poate diferi de `GameState.selected_driver` pana la
## SELECT DRIVER.
var _shown: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Garajul ramane in spate, stins: foaia e modala.
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_sheet = PanelContainer.new()
	var bg := GaragePanel._panel_style(22, CREAM, Color(1, 1, 1, 0.0))
	bg.shadow_color = Color(0, 0, 0, 0.45)
	bg.shadow_size = 18
	bg.shadow_offset = Vector2(0, 8)
	_sheet.add_theme_stylebox_override("panel", bg)
	add_child(_sheet)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	_sheet.add_child(col)
	col.add_child(_build_header())

	var body := MarginContainer.new()
	body.add_theme_constant_override("margin_left", 26)
	body.add_theme_constant_override("margin_right", 22)
	body.add_theme_constant_override("margin_top", 14)
	body.add_theme_constant_override("margin_bottom", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	body.add_child(rows)

	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 22)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(main)
	main.add_child(_build_stage_column())
	main.add_child(_build_grid())
	rows.add_child(_build_footer())

	_thumbs = DriverThumbs.new()
	add_child(_thumbs)
	_thumbs.thumb_ready.connect(_on_thumb_ready)

	resized.connect(_layout)
	_layout()


## Deschide foaia cu soferul `index` pe soclu (cel din vitrina garajului).
func open(index: int) -> void:
	show()
	# Foaia e modala si pentru sageti: garajul de sub ea iese din navigare, iar
	# foaia (copilul lui) ramane in ea.
	PadFocus.open_modal(self)
	_show(index)
	_thumbs.render_missing()
	_scroll_to(_shown)


## Intoarcere (Esc pe desktop, gestul inapoi pe Android): inchide foaia, nu
## garajul de sub ea.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	hide()
	PadFocus.close_modal(self)
	closed.emit()


## Foaia centrata, cat permite ecranul (cu stretch `expand`, 720p da intre
## 1280x720 si ~1560x720 pe un telefon lung). Grila isi ia coloanele din
## latimea ramasa, ca un ecran lat sa nu lase cartonase intinse.
func _layout() -> void:
	var w := size.x
	var h := size.y
	if w < 1.0 or h < 1.0:
		return
	var sheet := Vector2(minf(w - SHEET_MARGIN.x * 2.0, SHEET_MAX.x),
		minf(h - SHEET_MARGIN.y * 2.0, SHEET_MAX.y))
	_sheet.custom_minimum_size = sheet
	_sheet.size = sheet
	_sheet.position = ((size - sheet) * 0.5).floor()
	var grid_w := sheet.x - 26.0 - 22.0 - STAGE_W - 22.0 - 12.0
	_grid.columns = clampi(int((grid_w + GRID_SEP) / (CARD_MIN_W + GRID_SEP)), 3, 6)


# ------------------------------------------------------------------ antet

func _build_header() -> Control:
	var head := HeaderBar.new()
	head.custom_minimum_size = Vector2(0, HEADER_H)
	head.add_theme_constant_override("margin_left", 28)
	head.add_theme_constant_override("margin_right", 16)
	head.add_theme_constant_override("margin_top", 10)
	head.add_theme_constant_override("margin_bottom", 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	head.add_child(row)
	row.add_child(GaragePanel._icon(GaragePanel.ICON_WHEEL, 50, TITLE_COLOR))
	var title := Label.new()
	title.text = "CHOOSE DRIVER"
	title.add_theme_font_override("font", GaragePanel.heavy_italic())
	title.add_theme_font_size_override("font_size", 50)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	head.title = title
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	var close := Button.new()
	close.text = "X"
	close.custom_minimum_size = Vector2(62, 62)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.add_theme_font_override("font", GaragePanel.heavy_italic())
	close.add_theme_font_size_override("font_size", 30)
	close.add_theme_color_override("font_color", TITLE_COLOR)
	close.add_theme_color_override("font_hover_color", YELLOW)
	var edge := Color(1, 1, 1, 0.85)
	var normal := GaragePanel._panel_style(14, NAVY, edge)
	normal.set_border_width_all(2)
	close.add_theme_stylebox_override("normal", normal)
	var hover := GaragePanel._panel_style(14, NAVY.lightened(0.12), YELLOW)
	hover.set_border_width_all(2)
	close.add_theme_stylebox_override("hover", hover)
	var pressed := GaragePanel._panel_style(14, NAVY.darkened(0.3), edge)
	pressed.set_border_width_all(2)
	close.add_theme_stylebox_override("pressed", pressed)
	close.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	close.pressed.connect(_close)
	row.add_child(close)
	return head


# ------------------------------------------------------- soclul si numele

func _build_stage_column() -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(STAGE_W, 0)
	col.add_theme_constant_override("separation", 0)
	_stage = DriverStage.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_stage)

	_name = Label.new()
	_name.add_theme_font_override("font", GaragePanel.heavy_italic())
	_name.add_theme_font_size_override("font_size", NAME_SIZE)
	_name.add_theme_color_override("font_color", INK)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.clip_text = true
	# Numele vine deja tradus (`tr` + majuscule): sa nu-l mai caute o data.
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_name.resized.connect(_fit_name)
	col.add_child(_name)

	var sub := Label.new()
	sub.text = "Ready to race!"
	sub.add_theme_font_override("font", FONT_BOLD)
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", Color(INK, 0.78))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	return col


# ------------------------------------------------------------------ grila

func _build_grid() -> Control:
	_scroll = TouchScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true

	# Loc in jurul grilei pentru bifa, care sta calare pe coltul cartonasului:
	# ScrollContainer taie tot ce iese din el.
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(pad)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", GRID_SEP)
	_grid.add_theme_constant_override("v_separation", GRID_SEP)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_grid)

	for i in GameState.DRIVER_DATA.size():
		var index := i
		var data := GameState.DRIVER_DATA[i] as DriverData
		var card := Button.new()
		card.custom_minimum_size = Vector2(CARD_MIN_W, CARD_H)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Ca in garaj: cu sagetile / maneta, cartonasul ales urca pe soclu, iar
		# A / Enter pe el il alege (SELECT DRIVER).
		card.pressed.connect(func() -> void:
			if PadFocus.pad_mode and index == _shown and card.has_focus():
				_on_select_pressed()
			else:
				_show(index))
		card.focus_entered.connect(func() -> void:
			if index != _shown:
				_show(index))
		_grid.add_child(card)
		_cards.append(card)

		var body := VBoxContainer.new()
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.offset_top = 4
		body.offset_bottom = -6
		body.offset_left = 6
		body.offset_right = -6
		body.add_theme_constant_override("separation", 0)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(body)
		var thumb := TextureRect.new()
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.texture = DriverThumbs.cached(data.id)
		body.add_child(thumb)
		_card_thumbs.append(thumb)
		var label := Label.new()
		label.add_theme_font_override("font", GaragePanel.heavy_italic())
		label.add_theme_font_size_override("font_size", CARD_NAME_SIZE)
		label.add_theme_color_override("font_color", TITLE_COLOR)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Numele din .tres e in engleza; se traduce la afisare (Localization).
		label.text = tr(data.display_name).to_upper()
		label.resized.connect(func() -> void: _fit_card_name(label))
		body.add_child(label)
		_card_names.append(label)

		var mark := GaragePanel.CheckBadge.new()
		card.add_child(mark)
		card.resized.connect(func() -> void:
			mark.position = Vector2(card.size.x - 20.0, -9.0))
		_card_marks.append(mark)
	return _scroll


func _on_thumb_ready(index: int, texture: Texture2D) -> void:
	if index >= 0 and index < _card_thumbs.size():
		_card_thumbs[index].texture = texture


# ------------------------------------------------------------------ subsol

func _build_footer() -> Control:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 26)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 10)
	foot.add_child(left)
	var rule := ColorRect.new()
	rule.color = Color(INK, 0.18)
	rule.custom_minimum_size = Vector2(0, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(rule)
	_count = Label.new()
	_count.add_theme_font_override("font", GaragePanel.heavy_italic())
	_count.add_theme_font_size_override("font_size", 28)
	_count.add_theme_color_override("font_color", Color(INK, 0.62))
	_count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	left.add_child(_count)
	_refresh_count()

	_select = Button.new()
	_select.text = "SELECT DRIVER"
	_select.custom_minimum_size = Vector2(440, 72)
	_select.add_theme_font_override("font", GaragePanel.heavy_italic())
	_select.add_theme_font_size_override("font_size", 38)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		_select.add_theme_color_override(state, INK)
	_select.add_theme_stylebox_override("normal", _select_style(YELLOW))
	_select.add_theme_stylebox_override("hover", _select_style(YELLOW.lightened(0.10)))
	var pressed := _select_style(YELLOW.darkened(0.08))
	pressed.border_width_bottom = 2
	pressed.content_margin_top = 3
	_select.add_theme_stylebox_override("pressed", pressed)
	_select.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_select.clip_text = true
	_select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_select.pressed.connect(_on_select_pressed)
	foot.add_child(_select)
	return foot


func _select_style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(16)
	sb.border_color = YELLOW_DARK
	sb.border_width_bottom = 5
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	return sb


## „16 DRIVERS", cu pluralul limbii (japoneza are o singura forma).
func _refresh_count() -> void:
	var n := GameState.DRIVER_DATA.size()
	_count.text = String(TranslationServer.translate_plural("%d DRIVER",
		"%d DRIVERS", n)) % n


# ------------------------------------------------------------------ stare

## Pune soferul `index` pe soclu. NU il si alege — asta face SELECT DRIVER.
func _show(index: int) -> void:
	_shown = wrapi(index, 0, GameState.DRIVER_DATA.size())
	var data := GameState.DRIVER_DATA[_shown] as DriverData
	_stage.show_driver(data)
	_name.text = tr(data.display_name).to_upper()
	_fit_name()
	_refresh_cards()
	for i in _cards.size():
		if i == _shown:
			PadFocus.mark_default(_cards[i])
		else:
			PadFocus.unmark_default(_cards[i])


func _on_select_pressed() -> void:
	driver_chosen.emit(_shown)
	_close()


## Rama = soclul, bifa = soferul salvat (vezi antetul fisierului).
func _refresh_cards() -> void:
	for i in _cards.size():
		var looking := i == _shown
		var border := YELLOW if looking else Color(1, 1, 1, 0.08)
		var bg := Color(0.22, 0.25, 0.32, 0.98) if looking else NAVY
		for state in ["normal", "hover", "pressed"]:
			var tone := bg
			if state == "hover":
				tone = bg.lightened(0.06)
			elif state == "pressed":
				tone = bg.darkened(0.15)
			var style := GaragePanel._panel_style(14, tone, border)
			style.set_border_width_all(4 if looking else 1)
			_cards[i].add_theme_stylebox_override(state, style)
		_cards[i].add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_card_marks[i].visible = i == GameState.selected_driver


## Aduce cartonasul `index` in fereastra listei (dupa ce grila s-a asezat).
func _scroll_to(index: int) -> void:
	await get_tree().process_frame
	if index >= 0 and index < _cards.size() and is_instance_valid(_scroll):
		_scroll.ensure_control_visible(_cards[index])


func _fit_name() -> void:
	GaragePanel.fit_label(_name, NAME_SIZE, NAME_MIN_SIZE)


func _fit_card_name(label: Label) -> void:
	GaragePanel.fit_label(label, CARD_NAME_SIZE, CARD_NAME_MIN)


# --------------------------------------------- antetul foii (clasa interna)

## Banda bleumarin de sus, cu colturile foii, si dunga galbena oblica dupa
## titlu — aceeasi taietura ca bannerul GARAGE, ca foaia sa para din acelasi
## set. Desenata, ca sa urmeze lungimea titlului tradus.
class HeaderBar extends MarginContainer:
	var title: Label

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var sb := StyleBoxFlat.new()
		sb.bg_color = GaragePanel.INK
		sb.corner_radius_top_left = 22
		sb.corner_radius_top_right = 22
		sb.anti_aliasing = true
		draw_style_box(sb, Rect2(0, 0, w, h))
		var cut := 0.0
		if title != null:
			cut = title.get_global_rect().end.x - get_global_rect().position.x + 34.0
		var slant := h * 0.42
		var band := 14.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(cut + slant, 0), Vector2(cut + slant + band, 0),
			Vector2(cut + band, h), Vector2(cut, h)]), GaragePanel.YELLOW)
		draw_rect(Rect2(0, h - 5.0, cut + 2.0, 5.0), GaragePanel.YELLOW)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			queue_redraw()


# ------------------------------------------- soclul cu figurina (clasa interna)

## Figurina in picioare... adica asezata: pe un soclu gri cu inel galben, intr-o
## lume proprie, cu fundal transparent peste crem. Se leagana usor stanga-dreapta
## (nu se invarte de tot: spatele figurinei nu spune nimic despre sofer).
## Sub sezut sta un taburet — figurina e in poza de la volan, cu picioarele in
## jos, si altfel ar fi plutit deasupra soclului.
class DriverStage extends SubViewportContainer:
	const SWAY_DEG := 26.0
	const SWAY_SPEED := 0.7
	## Trei-sferturi spre stanga cadrului, ca in macheta.
	const BASE_YAW_DEG := -22.0
	const PITCH_DEG := 13.0
	const FOV := 28.0
	const PEDESTAL_R := 0.78
	const PEDESTAL_H := 0.16

	var _vp: SubViewport
	var _holder: Node3D
	var _figure: Node3D
	var _cam: Camera3D
	var _box := AABB(Vector3(-0.8, -0.6, -0.8), Vector3(1.6, 2.2, 1.6))
	var _t := 0.0

	func _init() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.transparent_bg = true
		_vp.msaa_3d = Viewport.MSAA_4X
		add_child(_vp)
		var world := Node3D.new()
		_vp.add_child(world)
		DriverThumbs.add_studio_light(world)
		_holder = Node3D.new()
		world.add_child(_holder)
		_cam = Camera3D.new()
		_cam.fov = FOV
		world.add_child(_cam)
		resized.connect(_frame)

	func show_driver(data: DriverData) -> void:
		for child in _holder.get_children():
			child.free()
		_figure = null
		if data == null or data.model == null:
			return
		_figure = DriverThumbs.make_figure(data)
		_holder.add_child(_figure)
		var body := DriverThumbs.part_box(_figure, _holder)
		var floor_y := body.position.y
		_build_pedestal(floor_y)
		_box = body.merge(AABB(Vector3(-PEDESTAL_R, floor_y - PEDESTAL_H, -PEDESTAL_R),
			Vector3(PEDESTAL_R * 2.0, PEDESTAL_H, PEDESTAL_R * 2.0)))
		_frame()

	## Soclul (gri, inel galben pe fata de sus) si taburetul de sub sezut.
	## Primitive create in cod: segmentele se seteaza EXPLICIT (CLAUDE.md).
	func _build_pedestal(floor_y: float) -> void:
		var grey := Color("#A39C93")
		_disc(PEDESTAL_R, PEDESTAL_R + 0.04, PEDESTAL_H, floor_y - PEDESTAL_H * 0.5, grey)
		_disc(PEDESTAL_R - 0.10, PEDESTAL_R - 0.10, 0.01,
			floor_y + 0.005, GaragePanel.YELLOW)
		_disc(PEDESTAL_R - 0.17, PEDESTAL_R - 0.17, 0.012,
			floor_y + 0.006, grey.lightened(0.08))
		var seat_h := maxf(-0.04 - floor_y, 0.05)
		var stool := _disc(0.2, 0.24, seat_h, floor_y + seat_h * 0.5,
			GaragePanel.INK.lightened(0.18))
		# Sezutul e putin in spatele originii figurinei (in spatiul ei, +Z).
		stool.position.z = -0.06

	func _disc(top: float, bottom: float, height: float, y: float,
			color: Color) -> MeshInstance3D:
		var mesh := CylinderMesh.new()
		mesh.top_radius = top
		mesh.bottom_radius = bottom
		mesh.height = height
		mesh.radial_segments = 48
		mesh.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position.y = y
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		mi.material_override = mat
		_holder.add_child(mi)
		return mi

	## Camera fixa pe gabaritul figurinei + soclului, din proportia reala a
	## containerului.
	func _frame() -> void:
		if size.x < 1.0 or size.y < 1.0:
			return
		var aspect := size.x / size.y
		var v_half := tan(deg_to_rad(FOV) * 0.5)
		var h_half := v_half * aspect
		var radius_xz := maxf(_box.size.x, _box.size.z) * 0.5
		var half_h := _box.size.y * 0.5
		var dist := maxf(half_h * 1.08 / v_half, radius_xz * 1.12 / h_half) + radius_xz
		var target := _box.get_center()
		var pitch := deg_to_rad(PITCH_DEG)
		_cam.position = target + Vector3(0, sin(pitch), cos(pitch)) * dist
		_cam.look_at(target, Vector3.UP)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		_holder.rotation.y = deg_to_rad(BASE_YAW_DEG
			+ SWAY_DEG * sin(_t * SWAY_SPEED))
