class_name TrackCard
extends Button
## Cartonasul unei piste in "CURSA RAPIDA": imagine sus, nume + regiune +
## best lap jos. E un Button intreg (tinta mare de touch, focus cu tastatura/
## gamepad); copiii doar deseneaza si lasa click-ul sa treaca.
##
## Fara imagine in `TrackInfo.THUMB_DIR`, zona de sus e un placeholder in
## culoarea pistei care arata si calea unde trebuie pusa poza.

const FOOTER_COLOR := Color(0.09, 0.12, 0.19)
const OUTLINE_IDLE := Color(0.20, 0.27, 0.40)
const OUTLINE_HOVER := Color(0.45, 0.55, 0.72)
const OUTLINE_FOCUS := Color(0.95, 0.83, 0.48)
const TEXT_DIM := Color(0.62, 0.68, 0.78)
const RADIUS := 8
## Marimea numelui pistei pe cartonas, si cat poate scadea ca sa incapa intreg.
const TITLE_SIZE := 22
const TITLE_MIN_SIZE := 14

var track_index: int = 0
## Stilul „carte postala" (raftul carierei, dec 2026): timbru perforat crem,
## numele cu tara si recordurile pe hartie, medaliile pe imagine. Se seteaza
## inainte de intrarea in arbore. Cursa rapida ramane pe stilul vechi.
var postcard := false
## Cartonasul ales pe raft (postcard): timbru galben si pinul in colt.
var selected := false
## Timbrul ingust din grila QUICK RACE (patru pe rand, macheta_quick_race.jpg):
## numele ramane mare, recordurile se strang (etichete si timpi mai mici,
## randul mai dens), iar valurile coboara pe hartia de sub imagine. Cariera,
## cu timbre de doua ori mai late, ramane pe marimile ei.
var compact := false
var _outline_box: StyleBoxFlat
var _pc: Dictionary = {}
var _medals: _Medals
## Starea medaliilor cerute de raft; null cat timp nu s-a chemat `set_medals`
## (cursa rapida), iar cardul ramane exact ca inainte.
var _medal_state: Array = []


func setup(index: int) -> TrackCard:
	track_index = index
	return self


func _ready() -> void:
	var info := TrackInfo.for_track(track_index)
	if postcard:
		_build_postcard(info)
		return
	custom_minimum_size = Vector2(300, 250)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Butonul in sine e invizibil: forma si conturul le deseneaza copiii.
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, empty)

	# Panoul cu colturi rotunde decupeaza imaginea (clip_children foloseste
	# forma desenata de parinte ca masca).
	var clip := Panel.new()
	clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var bg := StyleBoxFlat.new()
	bg.bg_color = FOOTER_COLOR
	bg.set_corner_radius_all(RADIUS)
	clip.add_theme_stylebox_override("panel", bg)
	add_child(clip)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	clip.add_child(column)
	column.add_child(_build_thumb(info))
	column.add_child(_build_footer(info))

	# Conturul, peste tot restul; isi schimba culoarea cu hover/focus.
	var outline := Panel.new()
	outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline_box = StyleBoxFlat.new()
	_outline_box.draw_center = false
	_outline_box.set_corner_radius_all(RADIUS)
	outline.add_theme_stylebox_override("panel", _outline_box)
	add_child(outline)

	if not _medal_state.is_empty():
		_apply_medals()

	mouse_entered.connect(_refresh_outline)
	mouse_exited.connect(_refresh_outline)
	focus_entered.connect(_refresh_outline)
	focus_exited.connect(_refresh_outline)
	_refresh_outline()


## Medaliile pistei in colt dreapta-sus: cursa, contratimp, bonusul. Folosit
## doar de raftul carierei. Se poate chema si inainte, si dupa `_ready`.
func set_medals(race: int, tt: int, bonus: bool) -> void:
	_medal_state = [race, tt, bonus]
	if is_node_ready():
		_apply_medals()


func _apply_medals() -> void:
	if _medals == null:
		_medals = _Medals.new()
		_medals.postcard = postcard
		add_child(_medals)
		if postcard:
			_layout_postcard()
	_medals.set_state(int(_medal_state[0]), int(_medal_state[1]),
		bool(_medal_state[2]))


func _refresh_outline() -> void:
	if _outline_box == null:
		return
	if has_focus():
		_outline_box.border_color = OUTLINE_FOCUS
		_outline_box.set_border_width_all(3)
	elif is_hovered():
		_outline_box.border_color = OUTLINE_HOVER
		_outline_box.set_border_width_all(2)
	else:
		_outline_box.border_color = OUTLINE_IDLE
		_outline_box.set_border_width_all(2)


# ------------------------------------------------------------ carte postala

const PC_FRAME := 11.0


func _build_postcard(info: TrackInfo) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(260, 190)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_postcard_styles()

	var clip := Panel.new()
	clip.name = "Image"
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var clip_style := StyleBoxFlat.new()
	clip_style.bg_color = Color.WHITE
	clip_style.set_corner_radius_all(9)
	clip_style.anti_aliasing = true
	clip.add_theme_stylebox_override("panel", clip_style)
	add_child(clip)
	var thumb := TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	thumb.texture = PostcardStyle.track_texture(track_index)
	clip.add_child(thumb)

	# Hartia crema de sub nume: se vede doar pe timbrul galben (ales).
	var footer_bg := Panel.new()
	footer_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fb := PostcardStyle.paper(8.0)
	fb.shadow_color = Color(0, 0, 0, 0)
	footer_bg.add_theme_stylebox_override("panel", fb)
	add_child(footer_bg)

	var row := HBoxContainer.new()
	row.name = "Footer"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7 if compact else 12)
	add_child(row)
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", -6)
	row.add_child(names)
	var title := PostcardStyle.fit_label(tr(info.display_name).to_upper(), 34,
		12 if compact else 16)
	title.name = "TrackName"
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	names.add_child(title)
	var region_row := HBoxContainer.new()
	region_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region_row.add_theme_constant_override("separation", 8)
	names.add_child(region_row)
	var dot := _Dot.new()
	dot.color = info.accent
	dot.radius = 7.0
	dot.custom_minimum_size = Vector2(16, 16)
	region_row.add_child(dot)
	var region := PostcardStyle.fit_label(tr(info.region), 18 if compact else 20, 12, PostcardStyle.INK,
		PostcardStyle.FONT_DISPLAY)
	region.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	region_row.add_child(region)

	row.add_child(PostcardStyle.divider(PostcardStyle.INK, 30.0, 2.5))
	var clock := PostcardStyle.icon("clock", 20.0 if compact else 26.0)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(clock)
	_add_pc_record(row, "LAP", GameState.best_lap(track_index))
	_add_pc_record(row, "RACE", GameState.best_race(track_index))

	var waves := PostcardStyle.icon("waves", 0.0, Color(1, 1, 1, 0.85))
	add_child(waves)
	var pin := PostcardStyle.icon("pin", 0.0)
	pin.name = "Pin"
	add_child(pin)
	_pc = {"clip": clip, "footer_bg": footer_bg, "row": row, "waves": waves, "pin": pin,
		"title": title, "clock": clock}
	if compact:
		title.resized.connect(_make_room_for_title)
	if not _medal_state.is_empty():
		_apply_medals()
	resized.connect(_layout_postcard)
	set_selected(selected)


## Timbrul ingust: daca numele n-ar incapea nici la corpul minim (japoneza,
## „トランスファガラシャン" langa ラップ / レース la 1280 px), ceasul face loc.
func _make_room_for_title() -> void:
	var title := _pc.title as FitLabel
	var clock := _pc.clock as Control
	if title.size.x <= 0.0:
		return
	var font := title.get_theme_font("font")
	var need := font.get_string_size(atr(title.text), HORIZONTAL_ALIGNMENT_LEFT, -1,
		title.min_font_size).x
	var spare := clock.custom_minimum_size.x + float((_pc.row as HBoxContainer)
		.get_theme_constant("separation"))
	var room := title.size.x if clock.visible else title.size.x - spare
	var show := need <= room
	if clock.visible != show:
		clock.visible = show


func _add_pc_record(row: HBoxContainer, caption: String, ms: int) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -6)
	row.add_child(box)
	box.add_child(PostcardStyle.label(caption, 14 if compact else 17, PostcardStyle.INK))
	var t := PostcardStyle.label(_format_ms(ms), 21 if compact else 28, PostcardStyle.INK,
		PostcardStyle.clean_font(PostcardStyle.FONT_DISPLAY))
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(t)


## Timbrul galben + pinul pentru pista aleasa pe raft.
func set_selected(on: bool) -> void:
	selected = on
	if _pc.is_empty():
		return
	_apply_postcard_styles()
	(_pc.pin as Control).visible = on
	(_pc.footer_bg as Control).visible = on
	_layout_postcard()


func _apply_postcard_styles() -> void:
	var base_color := PostcardStyle.YELLOW if selected else PostcardStyle.CREAM
	var normal := PostcardStyle.stamp(base_color)
	var hover := PostcardStyle.stamp(base_color.lightened(0.05))
	var down := PostcardStyle.stamp(base_color.darkened(0.06))
	down.shadow_offset = Vector2(1, 2)
	var focus := PostcardStyle.stamp(Color(0, 0, 0, 0))
	focus.shadow_color = Color(0, 0, 0, 0)
	focus.border_color = Color(PostcardStyle.INK, 0.5)
	focus.border_width = 2.5
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", down)
	add_theme_stylebox_override("hover_pressed", down)
	add_theme_stylebox_override("disabled", normal)
	add_theme_stylebox_override("focus", focus)


func _layout_postcard() -> void:
	if _pc.is_empty():
		return
	var f := PC_FRAME + (3.0 if selected else 0.0)
	var footer := clampf(size.y * 0.34, 72.0, 100.0)
	var clip := _pc.clip as Control
	clip.position = Vector2(f, f)
	clip.size = Vector2(size.x - f * 2.0, size.y - f - footer)
	var fb := _pc.footer_bg as Control
	fb.position = Vector2(f, size.y - footer + 2.0)
	fb.size = Vector2(size.x - f * 2.0, footer - f - 2.0)
	var row := _pc.row as Control
	var inner := 8.0 if compact else 14.0
	row.position = Vector2(f + inner, size.y - footer + 4.0)
	row.size = Vector2(size.x - f * 2.0 - inner * 2.0, footer - f - 4.0)
	var waves := _pc.waves as Control
	var ww := clampf(size.x * (0.15 if compact else 0.13), 44.0, 76.0)
	waves.size = Vector2(ww, ww * 84.0 / 128.0)
	waves.position = Vector2(clip.position.x + clip.size.x - ww - 4.0,
		clip.position.y + clip.size.y - waves.size.y * (0.62 if compact else 0.78))
	var pin := _pc.pin as Control
	var ps := clampf(size.y * 0.24, 40.0, 64.0)
	pin.size = Vector2(ps, ps)
	pin.position = clip.position + Vector2(4.0, -6.0)
	if _medals != null:
		var r := clampf(size.y * 0.055, 9.0, 15.0)
		_medals.radius = r
		_medals.position = Vector2(clip.position.x + clip.size.x - (r * 6.0 + _medals.GAP * 2.0) - 10.0,
			clip.position.y + 10.0)
		_medals.size = Vector2(r * 6.0 + _medals.GAP * 2.0, r * 2.0)
		_medals.queue_redraw()


func _build_thumb(info: TrackInfo) -> Control:
	var thumb := TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var texture := TrackInfo.thumbnail(track_index)
	if texture != null:
		thumb.texture = texture
		return thumb

	# Placeholder: gradient diagonal in culoarea pistei + calea asteptata.
	var gradient := Gradient.new()
	gradient.set_color(0, info.accent.darkened(0.55))
	gradient.set_color(1, info.accent.darkened(0.1))
	var fill := GradientTexture2D.new()
	fill.gradient = gradient
	fill.fill_from = Vector2(0, 1)
	fill.fill_to = Vector2(1, 0)
	thumb.texture = fill

	var hint := VBoxContainer.new()
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.add_child(hint)
	var big := _label(tr(info.display_name).to_upper(), 30, Color(1, 1, 1, 0.22))
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_child(big)
	var path := _label(TrackInfo.thumb_path(track_index).trim_prefix("res://"),
		13, Color(1, 1, 1, 0.45))
	path.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_child(path)
	return thumb


func _build_footer(info: TrackInfo) -> Control:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)

	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 2)
	row.add_child(names)
	# Numele si regiunea sunt in engleza in TrackInfo; se traduc la afisare.
	var title := _label(tr(info.display_name).to_upper(), TITLE_SIZE, Color.WHITE)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.resized.connect(_fit_title.bind(title))
	names.add_child(title)
	var region_row := HBoxContainer.new()
	region_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	region_row.add_theme_constant_override("separation", 6)
	names.add_child(region_row)
	var dot := _Dot.new()
	dot.color = info.accent
	region_row.add_child(dot)
	region_row.add_child(_label(tr(info.region), 14, TEXT_DIM))

	var clock := _Clock.new()
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(clock)
	# Doua recorduri: cel mai bun tur si cea mai buna cursa intreaga (#498).
	_add_record(row, "LAP", GameState.best_lap(track_index))
	_add_record(row, "RACE", GameState.best_race(track_index))
	return margin


## Numele pistei incape INTREG: cand nu are loc, fontul scade, pana la
## `TITLE_MIN_SIZE`; elipsa ramane doar ultima plasa. La 1280x720 (si mai rau
## pe telefoanele 20:9, unde grila are patru coloane) „MONUMENT VALLEY" iesea
## „MONUMENT VALL…" chiar si in engleza, iar „TRANSFAGARASAN" / numele in
## katakana pierdeau si mai mult (garda: ProbeLocalization, contractul D).
func _fit_title(title: Label) -> void:
	if title.size.x <= 0.0:
		return
	var font := title.get_theme_font("font")
	var fs := TITLE_SIZE
	while fs > TITLE_MIN_SIZE and font.get_string_size(title.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > title.size.x:
		fs -= 1
	if title.get_theme_font_size("font_size") != fs:
		title.add_theme_font_size_override("font_size", fs)


func _add_record(row: HBoxContainer, caption: String, ms: int) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	row.add_child(box)
	box.add_child(_label(caption, 12, TEXT_DIM))
	box.add_child(_label(_format_ms(ms), 18, Color.WHITE))


static func _format_ms(ms: int) -> String:
	if ms <= 0:
		return "--:--.-"
	@warning_ignore("integer_division")
	return "%d:%02d.%d" % [ms / 60000, (ms % 60000) / 1000, (ms % 1000) / 100]


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Bulina de regiune (in locul iconitelor din macheta, pana avem un set).
class _Dot extends Control:
	var color := Color.WHITE
	var radius := 4.5

	func _init() -> void:
		custom_minimum_size = Vector2(10, 10)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(size * 0.5, radius, color, true, -1.0, true)


## Ceasul de langa BEST, desenat — fara textura, fara font de iconite.
class _Clock extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(22, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.85, 0.89, 0.95)
		draw_arc(c, 9.0, 0.0, TAU, 32, col, 2.0, true)
		draw_line(c, c + Vector2(0, -5.5), col, 2.0, true)
		draw_line(c, c + Vector2(4.0, 0), col, 2.0, true)


## Trei discuri in colt: medalia cursei, a contratimpului (auriu/argintiu/
## bronz; gol = doar contur) si bonusul (verde plin cand e luat).
## Desenat, fara texturi.
class _Medals extends Control:
	const GOLD := Color(0.95, 0.78, 0.25)
	const SILVER := Color(0.80, 0.83, 0.88)
	const BRONZE := Color(0.75, 0.50, 0.30)
	const BONUS := Color(0.35, 0.80, 0.45)
	const RADIUS := 9.0
	const GAP := 6.0

	var race: int = 0
	var tt: int = 0
	var bonus: bool = false
	## Stilul „carte postala": discuri mai mari, cu inel crem, pe imagine.
	var postcard := false
	var radius := RADIUS

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := 3.0 * RADIUS * 2.0 + 2.0 * GAP
		# Ancorat sus-dreapta, cu 10 px de margine.
		anchor_left = 1.0
		anchor_right = 1.0
		offset_left = -(w + 10.0)
		offset_right = -10.0
		offset_top = 10.0
		offset_bottom = 10.0 + RADIUS * 2.0

	func set_state(race_medal: int, tt_medal: int, done: bool) -> void:
		race = race_medal
		tt = tt_medal
		bonus = done
		queue_redraw()

	static func medal_color(medal: int) -> Color:
		match medal:
			3: return GOLD
			2: return SILVER
			1: return BRONZE
		return Color(0, 0, 0, 0)

	func _draw() -> void:
		if postcard:
			_draw_postcard()
			return
		var values: Array = [race, tt, bonus]
		for i in 3:
			var c := Vector2(RADIUS + i * (RADIUS * 2.0 + GAP), RADIUS)
			var filled := false
			var color := Color.WHITE
			if i < 2:
				filled = int(values[i]) > 0
				color = medal_color(int(values[i]))
			else:
				filled = bool(values[i])
				color = BONUS
			if filled:
				draw_circle(c, RADIUS, color)
			else:
				# Gol: contur, ca sa se vada ce mai ramane de castigat.
				draw_arc(c, RADIUS - 1.0, 0.0, TAU, 24, TEXT_DIM, 2.0, true)

	## Cursa / contratimpul: disc plin in culoarea medaliei, sau gol (inel
	## crem pe fond inchis). Bonusul: rugina plina cand e luat.
	func _draw_postcard() -> void:
		var values: Array = [race, tt, bonus]
		var r := radius
		for i in 3:
			var c := Vector2(r + i * (r * 2.0 + GAP), r)
			var filled := false
			var color := Color.WHITE
			if i < 2:
				filled = int(values[i]) > 0
				color = medal_color(int(values[i]))
			else:
				filled = bool(values[i])
				color = PostcardStyle.RUST
			draw_circle(c, r + 1.5, Color(0, 0, 0, 0.35), true, -1.0, true)
			if filled:
				draw_circle(c, r, color, true, -1.0, true)
				draw_circle(c, r * 0.62, color.lightened(0.25), true, -1.0, true)
			else:
				draw_circle(c, r, Color(0.05, 0.1, 0.1, 0.45), true, -1.0, true)
			draw_arc(c, r, 0.0, TAU, 32, PostcardStyle.CREAM, 2.5, true)
