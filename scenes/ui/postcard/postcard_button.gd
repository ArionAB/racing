class_name PostcardButton
extends Button
## Butonul meniurilor "carte postala": hartie (crem, galbena sau ruginie),
## iconita in stanga, bara verticala, textul mare aliniat la stanga, sageata
## in dreapta; optional banda de posta aeriana si stampila de valuri in colt.
##
## Textul e chiar `Button.text` (se traduce singur, sondele il citesc ca pe
## orice buton). Decorul se deseneaza in `_draw`, PESTE stylebox si text — dar
## in marginile de continut, unde textul nu ajunge. `clip_text` e pornit ca
## latimea minima sa nu depinda de text; fontul se micsoreaza pana textul
## incape (`font_max` -> `font_min`), deci nu se taie niciodata.

enum Look { PAPER, YELLOW, RUST, PAPER_LIGHT }

var look: Look = Look.PAPER
var icon_name := ""
var icon_side := 64.0
var show_arrow := true
var show_divider := true
var stripes := false
var waves := false
var font_max := 56
var font_min := 18
## Culoarea hartiei cand butonul e apasat (toggle): treptele BRONZE/SILVER/GOLD.
var pressed_color := Color(0, 0, 0, 0)
var pressed_font_color := PostcardStyle.CREAM
## Contur subtire pe hartia neapasata (treptele din antetul QUICK RACE);
## alpha 0 = fara.
var outline_color := Color(0, 0, 0, 0)
var outline_width := 2.0
## Hartia desenata mai mica decat butonul (vezi `PaperStyleBox.inset`).
var paper_inset := Vector2.ZERO
## Marginea de continut sus/jos. Negativa lasa un font mai mare decat
## inaltimea lui de rand (RACE din banda QUICK RACE): literele mari nu au
## coborasuri, iar butonul nu mai creste dupa `Font.get_height`.
var v_margin := 6.0
## Spatiul de la margine pana la iconita / sageata.
var pad := 26.0
var gap := 20.0
## Iconita singura, in centru (sagetile paginatorului).
var icon_center := false
## Fontul maxim ca fractie din inaltime.
var height_ratio := 0.62
## Grupul iconita | text -> centrat in buton (bara START CUP din macheta), nu
## lipit de margini.
var center_content := false
var arrow_side := 52.0
## Spatiu liber in stanga, inaintea iconitei, urmat de o bara verticala: aici
## pune panoul continut propriu (bara RACE a carierei: pista aleasa).
var lead_width := 0.0
## Cativa pixeli de rezerva: Button taie textul pe litere putin inainte de
## latimea data de `get_string_size`.
const SAFETY := 6.0

var _icon_tex: Texture2D
var _arrow_tex: Texture2D
var _waves_tex: Texture2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_text = true
	alignment = HORIZONTAL_ALIGNMENT_LEFT if ((icon_name != "" and not icon_center) or show_arrow) \
		and not center_content else HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_override("font", PostcardStyle.FONT_DISPLAY)
	add_theme_font_size_override("font_size", font_max)
	_icon_tex = PostcardStyle.tex(icon_name) if icon_name != "" else null
	_arrow_tex = PostcardStyle.tex("arrow_right") if show_arrow else null
	_waves_tex = PostcardStyle.tex("waves") if waves else null
	apply_look()
	resized.connect(_fit_text)
	_fit_text.call_deferred()


## Culorile si hartia dupa `look` (si dupa o schimbare a lui: RESET armat).
func apply_look() -> void:
	var ink := PostcardStyle.CREAM if look == Look.RUST else PostcardStyle.INK
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color",
			"font_hover_pressed_color"]:
		add_theme_color_override(key, ink)
	if pressed_color.a > 0.0:
		add_theme_color_override("font_pressed_color", pressed_font_color)
		add_theme_color_override("font_hover_pressed_color", pressed_font_color)
	add_theme_color_override("font_disabled_color", Color(ink, 0.45))
	_build_styles()
	queue_redraw()


func base_color() -> Color:
	match look:
		Look.YELLOW: return PostcardStyle.YELLOW
		Look.RUST: return PostcardStyle.RUST
		Look.PAPER_LIGHT: return PostcardStyle.CREAM_LIGHT
	return PostcardStyle.CREAM


func _build_styles() -> void:
	var base := _paper(base_color())
	var hover := _paper(base_color().lightened(0.06))
	var down := _paper(base_color().darkened(0.07))
	down.shadow_offset = Vector2(1, 2)
	var disabled := _paper(base_color().darkened(0.12))
	if outline_color.a > 0.0:
		for sb: PaperStyleBox in [base, hover, down, disabled]:
			sb.border_color = outline_color
			sb.border_width = outline_width
	add_theme_stylebox_override("normal", base)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", down)
	add_theme_stylebox_override("disabled", disabled)
	if pressed_color.a > 0.0:
		var on := _paper(pressed_color)
		on.border_color = pressed_color.darkened(0.35)
		on.border_width = 3.0 if outline_color.a == 0.0 else outline_width
		add_theme_stylebox_override("pressed", on)
		add_theme_stylebox_override("hover_pressed", on)
	# Focusul (tastatura / gamepad): contur discret — pe telefon nu apare.
	var focus := _paper(Color(0, 0, 0, 0))
	focus.shadow_color = Color(0, 0, 0, 0)
	focus.border_color = Color(PostcardStyle.INK, 0.45)
	focus.border_width = 2.5
	add_theme_stylebox_override("focus", focus)


func _paper(c: Color) -> PaperStyleBox:
	var sb := PostcardStyle.paper(14.0 if paper_inset == Vector2.ZERO else 10.0, c)
	sb.inset = paper_inset
	sb.stripes_width = 22.0 if stripes else 0.0
	var left := pad + (stripes_width_px())
	if lead_width > 0.0:
		left += lead_width + gap + 3.0 + gap
	if _icon_tex != null and not icon_center:
		left += icon_side + gap
		if show_divider:
			left += 3.0 + gap
	sb.content_margin_left = left
	sb.content_margin_right = pad + (arrow_side + gap if show_arrow else 0.0)
	sb.content_margin_top = v_margin
	sb.content_margin_bottom = v_margin
	return sb


func stripes_width_px() -> float:
	return 22.0 if stripes else 0.0


## Cel mai mare font (pana la `font_max`, si cat lasa inaltimea) la care textul
## tradus incape intre marginile de continut.
func _fit_text() -> void:
	var room := size.x - get_theme_stylebox("normal").get_minimum_size().x - SAFETY
	if room <= 0.0:
		return
	var font := get_theme_font("font")
	var shown := atr(text)
	var lines := shown.split("
")
	var fs := mini(font_max, int(size.y * height_ratio / lines.size()))
	# Înălțimea fontului cere și ea loc: în japoneză Noto stă în lanțul de
	# fonturi și are ascendent mai mare, deci același corp ar umfla butonul
	# peste înălțimea lui de design (START CUP ieșea din ecran).
	var room_h := INF
	if custom_minimum_size.y > 0.0:
		room_h = custom_minimum_size.y - get_theme_stylebox("normal").get_minimum_size().y
	while fs > font_min and (_lines_width(font, lines, fs) > room
			or font.get_height(fs) * lines.size() > room_h):
		fs -= 1
	if get_theme_font_size("font_size") != fs:
		add_theme_font_size_override("font_size", fs)
	queue_redraw()


static func _lines_width(font: Font, lines: PackedStringArray, fs: int) -> float:
	var w := 0.0
	for line in lines:
		w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return w


## Latimea zonei din stanga (`lead_width`), cu reconstruirea marginilor.
func set_lead_width(w: float) -> void:
	if is_equal_approx(w, lead_width):
		return
	lead_width = w
	if is_node_ready():
		_build_styles()
		_fit_text()


## Unde incepe textul centrat si cat e de lat (center_content).
func _text_span() -> Vector2:
	var sb := get_theme_stylebox("normal")
	var font := get_theme_font("font")
	var w := font.get_string_size(atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1,
		get_theme_font_size("font_size")).x
	var l := sb.get_margin(SIDE_LEFT)
	var r := size.x - sb.get_margin(SIDE_RIGHT)
	return Vector2(l + (r - l - w) * 0.5, w)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_fit_text.call_deferred()


func _draw() -> void:
	var down := is_pressed() and pressed_color.a == 0.0 and toggle_mode == false
	var nudge := Vector2(0, 2) if down else Vector2.ZERO
	var ink := PostcardStyle.CREAM if look == Look.RUST else PostcardStyle.INK
	if toggle_mode and button_pressed and pressed_color.a > 0.0:
		ink = pressed_font_color
	var x := pad + stripes_width_px()
	var cy := size.y * 0.5
	if lead_width > 0.0:
		x += lead_width + gap
		var lh := size.y * 0.5
		draw_rect(Rect2(Vector2(x, cy - lh * 0.5) + nudge, Vector2(3, lh)), ink)
		x += 3.0 + gap
	var span := _text_span() if center_content else Vector2.ZERO
	if center_content:
		x = span.x - gap - (3.0 + gap if show_divider else 0.0) - icon_side
	if _icon_tex != null and icon_center:
		var s := minf(icon_side, size.y - 12.0)
		draw_texture_rect(_icon_tex, Rect2((size - Vector2(s, s)) * 0.5 + nudge, Vector2(s, s)),
			false, ink)
	elif _icon_tex != null:
		var side := minf(icon_side, size.y - 6.0)
		draw_texture_rect(_icon_tex, Rect2(Vector2(x, cy - side * 0.5) + nudge,
			Vector2(side, side)), false)
		x += icon_side + gap
		if show_divider:
			var h := size.y * 0.5
			draw_rect(Rect2(Vector2(x, cy - h * 0.5) + nudge, Vector2(3, h)), ink)
	if _arrow_tex != null:
		var aw := minf(arrow_side, size.y * 0.5)
		var ax := span.x + span.y + gap if center_content else size.x - pad - aw
		draw_texture_rect(_arrow_tex, Rect2(Vector2(ax, cy - aw * 0.5) + nudge,
			Vector2(aw, aw)), false, ink)
	if _waves_tex != null:
		var ww := minf(78.0, size.y * 0.62)
		var wh := ww * 84.0 / 128.0
		draw_texture_rect(_waves_tex, Rect2(Vector2(size.x - pad - ww + 6.0,
			size.y - wh - 8.0) + nudge, Vector2(ww, wh)), false, Color(1, 1, 1, 0.85))
