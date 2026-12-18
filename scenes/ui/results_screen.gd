class_name ResultsScreen
extends Control
## Ecranul de dupa cursa (dec 2026, dupa macheta dezvoltatorului): banda cu
## titlul in stanga-sus, pista in dreapta-sus, cate o eticheta deasupra fiecarei
## masini de pe podium, panoul cu clasamentul in dreapta si butoanele jos.
##
## Nu stie nimic despre cursa: primeste un `view` (Dictionary) si il deseneaza.
##   kicker        randul mic de deasupra titlului („QUICK RACE", cupa si cursa)
##   headline      titlul mare („RACE COMPLETE!")
##   note          randul de sub titlu (punctele carierei, verdictul contratimpului)
##   banner        vestea aurie (masina castigata in cariera); gol = fara rand
##   track, track_detail   cartonasul pistei
##   panel_title   antetul panoului din dreapta
##   rows          randurile panoului: {rank, name, car, color, extra, right,
##                 is_player}; `rank` 0 = fara cifra (tintele contratimpului)
##   podium        cel mult trei etichete: {title, name, detail, anchor}, unde
##                 `anchor` e un Callable care intoarce punctul de pe ecran
##                 (canvas) in care se sprijina varful etichetei
##   primary       textul butonului principal
##
## Podiumul 3D e al lui `Race`; ecranul ii spune doar ce dreptunghi ramane liber
## (`podium_focus`).

signal primary_pressed
signal menu_pressed

const FONT_BOLD := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const FONT_MEDIUM := preload("res://assets/fonts/BarlowCondensed-Medium.ttf")

## Bleumarinul placilor: aproape opac, ca textul sa se citeasca peste orice
## pista (nisip, zapada, noapte).
const NAVY := Color(0.07, 0.09, 0.16, 0.93)
const NAVY_SOFT := Color(0.07, 0.09, 0.16, 0.82)
const ROW_BG := Color(1.0, 1.0, 1.0, 0.06)
const ROW_BG_ALT := Color(1.0, 1.0, 1.0, 0.02)
const GOLD := Color(1.0, 0.79, 0.2)
const WHITE := Color(0.97, 0.97, 0.96)
## Cerneala de pe placile deschise (alb, auriu).
const INK := Color(0.09, 0.11, 0.18)
const DIM := Color(0.64, 0.70, 0.80)
## Placa etichetei pentru locul 1, 2, 3 si cerneala de pe ea.
const PLACE_BG: Array[Color] = [Color(1.0, 0.79, 0.2), Color(0.50, 0.54, 0.60),
	Color(0.62, 0.40, 0.22)]
const PLACE_INK: Array[Color] = [Color(0.09, 0.11, 0.18), Color(0.98, 0.98, 0.98),
	Color(0.99, 0.96, 0.92)]

const MARGIN := 26.0
## Latimea minima a panoului din dreapta (creste daca un rand cere).
const PANEL_W := 400.0
## De unde incepe, pe verticala, zona libera a podiumului (sub banda de titlu).
const FOCUS_TOP := 132.0
const POINTER_H := 14.0
## Cat stau butoanele surde dupa ce apare ecranul. Butonul principal e in
## dreapta-jos, exact sub degetul care tinea gazul si turbo-ul: fara pauza
## asta, o apasare pornita in cursa ar sari peste rezultate.
const ARM_DELAY_S := 0.8
## Inclinarea placilor si a literelor: macheta e toata „in viteza".
const SKEW := 0.22
const ITALIC := 0.16

var _banner: VBoxContainer
var _kicker_panel: PanelContainer
var _kicker: Label
var _headline: Label
var _note_panel: PanelContainer
var _note: Label
var _new_car_panel: PanelContainer
var _new_car: Label
var _chip: PanelContainer
var _track_name: Label
var _track_detail: Label
var _panel: PanelContainer
var _panel_title: Label
var _rows_box: VBoxContainer
var _buttons: HBoxContainer
var _primary: Button
var _menu: Button
var _tags_root: Control
var _tags: Array[PanelContainer] = []
var _anchors: Array[Callable] = []
var _fade: Tween
var _arm: Tween

static var _italic_cache: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tags_root = Control.new()
	_tags_root.name = "Tags"
	_tags_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tags_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tags_root)
	_build_banner()
	_build_chip()
	_build_panel()
	_build_buttons()
	resized.connect(_fit_texts)


# ------------------------------------------------------------------ piese

## Fontul inclinat (Barlow n-are italic in repo): o variatie a celui drept.
static func _italic(font: Font) -> Font:
	if not _italic_cache.has(font):
		var fv := FontVariation.new()
		fv.base_font = font
		fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(ITALIC, 1.0),
			Vector2.ZERO)
		_italic_cache[font] = fv
	return _italic_cache[font]


## Fara contur: textul sta pe o placa, nu direct peste lume.
static func _label(font_size: int, color: Color, bold: bool = true,
		italic: bool = false) -> Label:
	var label := Label.new()
	var font: Font = FONT_BOLD if bold else FONT_MEDIUM
	label.add_theme_font_override("font", _italic(font) if italic else font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func _plate(bg: Color, skew: float = 0.0, radius: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.skew = Vector2(skew, 0.0)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb


static func _margins(sb: StyleBoxFlat, left: float, top: float, right: float,
		bottom: float) -> StyleBoxFlat:
	sb.content_margin_left = left
	sb.content_margin_top = top
	sb.content_margin_right = right
	sb.content_margin_bottom = bottom
	return sb


func _build_banner() -> void:
	_banner = VBoxContainer.new()
	_banner.name = "Banner"
	_banner.position = Vector2(MARGIN, 16.0)
	_banner.add_theme_constant_override("separation", 2)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)

	# Randul mic, impins spre dreapta ca in macheta (porneste dupa blocul auriu).
	var kicker_row := MarginContainer.new()
	kicker_row.add_theme_constant_override("margin_left", 34)
	kicker_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_banner.add_child(kicker_row)
	_kicker_panel = PanelContainer.new()
	_kicker_panel.add_theme_stylebox_override("panel",
		_margins(_plate(NAVY, SKEW), 20, 1, 24, 2))
	kicker_row.add_child(_kicker_panel)
	_kicker = _label(24, Color(0.86, 0.90, 1.0), false, true)
	_kicker.name = "Kicker"
	_kicker_panel.add_child(_kicker)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 0)
	head_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_banner.add_child(head_row)
	var slab := Panel.new()
	slab.custom_minimum_size = Vector2(22, 0)
	slab.add_theme_stylebox_override("panel", _plate(GOLD, SKEW))
	head_row.add_child(slab)
	var head_panel := PanelContainer.new()
	head_panel.add_theme_stylebox_override("panel",
		_margins(_plate(WHITE, SKEW), 24, 0, 22, 2))
	head_row.add_child(head_panel)
	_headline = _label(50, INK, true, true)
	_headline.name = "Headline"
	head_panel.add_child(_headline)
	var flag := Checker.new()
	flag.cell = 15.0
	flag.cols = 5
	flag.rows = 4
	flag.custom_minimum_size = Vector2(15.0 * 5.0 + 20.0, 15.0 * 4.0)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(flag)

	_note_panel = PanelContainer.new()
	_note_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_note_panel.add_theme_stylebox_override("panel",
		_margins(_plate(NAVY_SOFT, SKEW), 22, 2, 24, 3))
	_banner.add_child(_note_panel)
	_note = _label(24, WHITE, false)
	_note.name = "Note"
	_note_panel.add_child(_note)

	_new_car_panel = PanelContainer.new()
	_new_car_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_new_car_panel.add_theme_stylebox_override("panel",
		_margins(_plate(NAVY, SKEW), 22, 2, 24, 3))
	_banner.add_child(_new_car_panel)
	_new_car = _label(30, GOLD)
	# Numele il cauta sondele (ProbeCarUnlock).
	_new_car.name = "NewCarLabel"
	_new_car_panel.add_child(_new_car)


func _build_chip() -> void:
	_chip = PanelContainer.new()
	_chip.name = "TrackChip"
	_chip.add_theme_stylebox_override("panel",
		_margins(_plate(NAVY, SKEW), 30, 6, 30, 8))
	_chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT,
		Control.PRESET_MODE_MINSIZE, int(MARGIN))
	_chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chip)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -4)
	_chip.add_child(box)
	_track_name = _label(28, WHITE, true, true)
	_track_name.name = "TrackName"
	_track_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_track_name)
	_track_detail = _label(20, DIM, false, true)
	_track_detail.name = "TrackDetail"
	_track_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_track_detail)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.add_theme_stylebox_override("panel",
		_margins(_plate(NAVY, 0.0, 8), 12, 10, 12, 12))
	_panel.custom_minimum_size = Vector2(PANEL_W, 0)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_right = -MARGIN
	_panel.offset_left = -MARGIN - PANEL_W
	_panel.offset_top = FOCUS_TOP + 6.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	var flag := Checker.new()
	flag.cell = 9.0
	flag.cols = 3
	flag.rows = 3
	flag.fade = 0.0
	flag.light = WHITE
	flag.dark = Color(0, 0, 0, 0)
	flag.custom_minimum_size = Vector2(9.0 * 3.0 + 8.0, 9.0 * 3.0)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(flag)
	_panel_title = _label(28, WHITE, true, true)
	_panel_title.name = "PanelTitle"
	head.add_child(_panel_title)
	_rows_box = VBoxContainer.new()
	_rows_box.name = "Rows"
	_rows_box.add_theme_constant_override("separation", 3)
	box.add_child(_rows_box)


func _build_buttons() -> void:
	_buttons = HBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.add_theme_constant_override("separation", 18)
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,
		Control.PRESET_MODE_MINSIZE, int(MARGIN))
	_buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_buttons)
	_menu = _button("MENU", 26, NAVY, WHITE, Vector2(150, 62))
	_menu.size_flags_vertical = Control.SIZE_SHRINK_END
	_menu.pressed.connect(func() -> void: menu_pressed.emit())
	_buttons.add_child(_menu)
	_primary = _button("", 34, GOLD, INK, Vector2(270, 74))
	# Loc in dreapta pentru sageata.
	for state in ["normal", "hover", "pressed", "disabled"]:
		(_primary.get_theme_stylebox(state) as StyleBoxFlat).content_margin_right = 64
	var chevron := Chevron.new()
	chevron.color = INK
	chevron.custom_minimum_size = Vector2(16, 26)
	chevron.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT,
		Control.PRESET_MODE_MINSIZE, 42)
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_primary.add_child(chevron)
	_primary.pressed.connect(func() -> void:
		# O singura apasare: urmatoarea cursa se incarca, nu se cere de doua ori.
		_primary.disabled = true
		primary_pressed.emit())
	_buttons.add_child(_primary)


func _button(text: String, font_size: int, bg: Color, ink: Color,
		min_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_override("font", _italic(FONT_BOLD))
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		button.add_theme_color_override(state, ink)
	var shades := {"normal": bg, "hover": bg.lightened(0.12),
		"pressed": bg.darkened(0.14), "disabled": bg.darkened(0.25)}
	for state: String in shades:
		button.add_theme_stylebox_override(state,
			_margins(_plate(shades[state], SKEW, 4), 30, 4, 30, 6))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


# ---------------------------------------------------------------- continut

func show_view(view: Dictionary) -> void:
	_kicker.text = String(view.get("kicker", ""))
	_kicker_panel.get_parent().visible = _kicker.text != ""
	_headline.text = String(view.get("headline", ""))
	_note.text = String(view.get("note", ""))
	_note_panel.visible = _note.text != ""
	_new_car.text = String(view.get("banner", ""))
	_new_car_panel.visible = _new_car.text != ""
	_track_name.text = String(view.get("track", ""))
	_track_detail.text = String(view.get("track_detail", ""))
	_track_detail.visible = _track_detail.text != ""
	_chip.visible = _track_name.text != ""
	_panel_title.text = String(view.get("panel_title", ""))
	_primary.text = String(view.get("primary", ""))
	_primary.disabled = false
	_fill_rows(view.get("rows", []))
	_fill_tags(view.get("podium", []))
	visible = true
	_fit_texts()
	_place_tags()
	_fade_in()
	_arm_buttons()


func _fill_rows(rows: Array) -> void:
	for child in _rows_box.get_children():
		child.free()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var mine := bool(row.get("is_player", false))
		var ink := INK if mine else WHITE
		var line_panel := PanelContainer.new()
		line_panel.add_theme_stylebox_override("panel", _margins(_plate(
			GOLD if mine else (ROW_BG if i % 2 == 0 else ROW_BG_ALT), 0.0, 4),
			12, 3, 14, 4))
		_rows_box.add_child(line_panel)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line_panel.add_child(line)
		var rank := _label(26, ink, true, true)
		rank.name = "Rank"
		rank.custom_minimum_size = Vector2(26, 0)
		rank.text = str(int(row.get("rank", 0))) if int(row.get("rank", 0)) > 0 else ""
		line.add_child(rank)
		var swatch := Panel.new()
		swatch.custom_minimum_size = Vector2(16, 16)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var swatch_style := _plate(row.get("color", Color.WHITE), 0.0, 3)
		swatch_style.border_color = Color(0, 0, 0, 0.35)
		swatch_style.set_border_width_all(1)
		swatch.add_theme_stylebox_override("panel", swatch_style)
		line.add_child(swatch)
		var name_label := _label(24, ink)
		name_label.name = "Name"
		name_label.text = String(row.get("name", ""))
		line.add_child(name_label)
		var car_label := _label(19, Color(INK, 0.7) if mine else DIM, false)
		car_label.name = "Car"
		car_label.text = String(row.get("car", ""))
		car_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(car_label)
		var extra := _label(21, Color(INK, 0.75) if mine else DIM, false)
		extra.name = "Extra"
		extra.text = String(row.get("extra", ""))
		extra.visible = extra.text != ""
		line.add_child(extra)
		var right := _label(24, ink)
		right.name = "Right"
		right.text = String(row.get("right", ""))
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(right)


func _fill_tags(podium: Array) -> void:
	for tag in _tags:
		tag.free()
	_tags.clear()
	_anchors.clear()
	for i in mini(podium.size(), PLACE_BG.size()):
		var entry: Dictionary = podium[i]
		var tag := PanelContainer.new()
		tag.name = "Tag%d" % (i + 1)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := _margins(_plate(PLACE_BG[i], 0.0, 8), 16, 0, 16, 4)
		style.shadow_color = Color(0, 0, 0, 0.35)
		style.shadow_size = 5
		style.shadow_offset = Vector2(0, 3)
		tag.add_theme_stylebox_override("panel", style)
		_tags_root.add_child(tag)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", -7)
		tag.add_child(box)
		var texts := [[String(entry.get("title", "")), 34, true],
			[String(entry.get("name", "")), 26, false],
			[String(entry.get("detail", "")), 24, false]]
		var names := ["Title", "Name", "Detail"]
		for k in texts.size():
			var label := _label(int(texts[k][1]), PLACE_INK[i], true, bool(texts[k][2]))
			label.name = names[k]
			label.text = String(texts[k][0])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.visible = label.text != ""
			box.add_child(label)
		var pointer := Polygon2D.new()
		pointer.name = "Pointer"
		pointer.color = PLACE_BG[i]
		pointer.polygon = PackedVector2Array([Vector2(-13, -1), Vector2(13, -1),
			Vector2(0, POINTER_H)])
		tag.add_child(pointer)
		_tags.append(tag)
		_anchors.append(entry.get("anchor", Callable()))


## Titlul nu are voie sa ajunga sub cartonasul pistei, iar randurile de sub el
## nu trec de panoul din dreapta: se micsoreaza fontul pana incap.
func _fit_texts() -> void:
	if not visible or _headline == null:
		return
	var chip_w := _chip.get_combined_minimum_size().x if _chip.visible else 0.0
	var head_w := size.x - MARGIN * 2.0 - chip_w - 24.0
	# Ce ocupa randul titlului in afara textului: blocul auriu, marginile
	# placii albe si steagul.
	_shrink(_headline, head_w - 22.0 - 46.0 - 95.0, 50, 28)
	_shrink(_kicker, head_w - 34.0 - 44.0, 24, 16)
	var left_w := size.x - MARGIN * 2.0 - PANEL_W - 24.0
	_shrink(_note, left_w - 46.0, 24, 15)
	_shrink(_new_car, left_w - 46.0, 30, 18)
	_banner.reset_size()


static func _shrink(label: Label, max_w: float, from: int, to: int) -> void:
	var font_size := from
	label.add_theme_font_size_override("font_size", font_size)
	while font_size > to and label.get_minimum_size().x > max_w:
		font_size -= 1
		label.add_theme_font_size_override("font_size", font_size)


func _fade_in() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween().set_parallel(true)
	var order: Array[Control] = [_banner, _chip, _tags_root, _panel, _buttons]
	for i in order.size():
		order[i].modulate.a = 0.0
		_fade.tween_property(order[i], "modulate:a", 1.0, 0.3).set_delay(0.08 * float(i))


func _arm_buttons() -> void:
	if _arm != null and _arm.is_valid():
		_arm.kill()
	_primary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Surde si pentru tastatura / maneta: A si SPACE sunt TURBO, tinut pana la
	# linia de sosire. Cat nu pot fi alese, Enter / A nu au ce apasa.
	_primary.focus_mode = Control.FOCUS_NONE
	_menu.focus_mode = Control.FOCUS_NONE
	PadFocus.unmark_default(_primary)
	_arm = create_tween()
	_arm.tween_interval(ARM_DELAY_S)
	_arm.tween_callback(func() -> void:
		_primary.mouse_filter = Control.MOUSE_FILTER_STOP
		_menu.mouse_filter = Control.MOUSE_FILTER_STOP
		_primary.focus_mode = Control.FOCUS_ALL
		_menu.focus_mode = Control.FOCUS_ALL
		PadFocus.mark_default(_primary))


## True cat butoanele inca nu asculta (vezi ARM_DELAY_S).
func buttons_armed() -> bool:
	return _primary.mouse_filter == Control.MOUSE_FILTER_STOP


func _process(_delta: float) -> void:
	if visible:
		_place_tags()


## Etichetele urmaresc masinile: camera podiumului se leagana incet.
func _place_tags() -> void:
	for i in _tags.size():
		var tag := _tags[i]
		var anchor: Callable = _anchors[i]
		if not anchor.is_valid():
			tag.visible = false
			continue
		tag.reset_size()
		var at: Vector2 = anchor.call()
		tag.position = Vector2(roundf(at.x - tag.size.x * 0.5),
			roundf(at.y - tag.size.y - POINTER_H))
		(tag.get_node("Pointer") as Polygon2D).position = Vector2(tag.size.x * 0.5,
			tag.size.y)


## Dreptunghiul liber pentru podium, in fractii din ecran: de la marginea
## stanga pana la panou, de sub banda de titlu pana jos.
func podium_focus() -> Rect2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2(0.03, 0.2, 0.6, 0.75)
	var panel_w := maxf(PANEL_W, _panel.get_combined_minimum_size().x)
	var right := size.x - MARGIN - panel_w - 30.0
	# Banda de titlu creste cu randurile carierei (punctele, masina castigata):
	# podiumul si etichetele lui incep sub ea.
	var top := maxf(FOCUS_TOP,
		_banner.position.y + _banner.get_combined_minimum_size().y + 10.0)
	var bottom := size.y - 24.0
	return Rect2(18.0 / size.x, top / size.y, (right - 18.0) / size.x,
		(bottom - top) / size.y)


# ------------------------------------------------------- citit de sonde

func kicker_text() -> String:
	return _kicker.text


func headline_text() -> String:
	return _headline.text


func note_text() -> String:
	return _note.text


func banner_text() -> String:
	return _new_car.text if _new_car_panel.visible else ""


func track_text() -> String:
	return _track_name.text


func panel_title_text() -> String:
	return _panel_title.text


func primary_text() -> String:
	return _primary.text


## Textul unei coloane („Name", „Car", „Extra", „Right", „Rank") pe fiecare rand.
func row_texts(column: String) -> Array[String]:
	var out: Array[String] = []
	for line_panel in _rows_box.get_children():
		var label := line_panel.get_child(0).get_node_or_null(column) as Label
		out.append(label.text if label != null else "")
	return out


## Textul unei linii („Title", „Name", „Detail") de pe fiecare eticheta de podium.
func tag_texts(line: String) -> Array[String]:
	var out: Array[String] = []
	for tag in _tags:
		var label := tag.get_child(0).get_node_or_null(line) as Label
		out.append(label.text if label != null else "")
	return out


func press_primary() -> void:
	_primary.pressed.emit()


# ---------------------------------------------------------------- desene

## Steagul in sah: patrate inclinate, care se sting spre dreapta.
class Checker extends Control:
	var cell: float = 14.0
	var cols: int = 5
	var rows: int = 4
	var skew: float = 0.22
	## Cat se stinge ultima coloana (0 = deloc).
	var fade: float = 0.9
	var light: Color = Color(0.97, 0.97, 0.96)
	var dark: Color = Color(0.09, 0.11, 0.18)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for r in rows:
			for c in cols:
				var color := light if (r + c) % 2 == 0 else dark
				if color.a <= 0.0:
					continue
				color.a *= 1.0 - fade * float(c) / float(maxi(cols - 1, 1))
				var top := float(r) * cell
				var bottom := top + cell
				var shift_top := float(rows - r) * cell * skew
				var shift_bottom := float(rows - r - 1) * cell * skew
				var x := float(c) * cell
				draw_colored_polygon(PackedVector2Array([
					Vector2(x + shift_top, top), Vector2(x + cell + shift_top, top),
					Vector2(x + cell + shift_bottom, bottom),
					Vector2(x + shift_bottom, bottom)]), color)


## Sageata butonului principal, desenata (nu un caracter: „›" nu e in toate
## fonturile lantului).
class Chevron extends Control:
	var color: Color = Color.BLACK

	func _draw() -> void:
		draw_polyline(PackedVector2Array([Vector2(2, 2), Vector2(size.x - 2, size.y * 0.5),
			Vector2(2, size.y - 2)]), color, 5.0, true)
