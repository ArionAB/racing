class_name CupHero
extends Control
## Cupa din stanga ecranului WORLD CUP: trofeul auriu cu emblema cupei, lauri de
## o parte si de alta, razele de deasupra, placuta de hartie cu numele cupei
## (usor rotita, cu banda de dungi si stampila) si pastila ruginie „4 RACES".

var cup: WorldCup

var _trophy: TextureRect
var _emblem: _Emblem
var _laurel_l: TextureRect
var _laurel_r: TextureRect
var _plaque: _Plaque
var _pill: PanelContainer


func setup(c: WorldCup) -> CupHero:
	cup = c
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_laurel_l = PostcardStyle.icon("laurel", 0.0, Color(1, 1, 1, 0.42))
	_laurel_r = PostcardStyle.icon("laurel", 0.0, Color(1, 1, 1, 0.42))
	_laurel_r.flip_h = true
	add_child(_laurel_l)
	add_child(_laurel_r)
	_trophy = PostcardStyle.icon("trophy", 0.0)
	_trophy.name = "Trophy"
	add_child(_trophy)
	_emblem = _Emblem.new()
	_emblem.color = cup.accent
	_emblem.texture = cup.emblem
	add_child(_emblem)

	_plaque = _Plaque.new()
	_plaque.name = "Plaque"
	_plaque.emblem = cup.emblem
	add_child(_plaque)
	var name_label := PostcardStyle.fit_label(tr(cup.display_name), 84, 22)
	name_label.name = "CupName"
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_plaque.add_child(name_label)
	_plaque.label = name_label

	_pill = PostcardStyle.paper_panel(PostcardStyle.paper(12.0, PostcardStyle.RUST),
		Vector4(22, 0, 22, 2))
	_pill.name = "RaceCount"
	(_pill.get_theme_stylebox("panel") as PaperStyleBox).shadow_offset = Vector2(2, 3)
	var n := cup.tracks.size()
	var count := PostcardStyle.label(tr_n("%d RACE", "%d RACES", n) % n, 34, PostcardStyle.CREAM)
	count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pill.add_child(count)
	add_child(_pill)
	resized.connect(_layout)


## Proportiile machetei: trofeul cam 55% din inaltime, placuta sub el.
func _layout() -> void:
	var w := size.x
	var h := size.y
	var pw := minf(w * 0.92, 470.0)
	var ph := h * 0.30
	var pill_min := _pill.get_combined_minimum_size()
	# Totul (trofeu, placă, pastila care atârnă sub ea) încape în înălțime:
	# sub erou stă paginatorul, iar o pastilă care coboară peste „1 / 4" e
	# un text peste alt text.
	var t := minf(minf(h * 0.62, w * 0.54), (h * 0.98 - ph - pill_min.y * 0.75) / 0.90)
	t = maxf(t, 0.0)
	_trophy.size = Vector2(t, t)
	_trophy.position = Vector2((w - t) * 0.5, h * 0.02)
	_emblem.size = Vector2(t, t)
	_emblem.position = _trophy.position
	var lw := t * 0.58
	_laurel_l.size = Vector2(lw, lw)
	_laurel_r.size = Vector2(lw, lw)
	_laurel_l.position = Vector2(w * 0.5 - t * 0.5 - lw * 0.62, h * 0.02 + t * 0.14)
	_laurel_r.position = Vector2(w * 0.5 + t * 0.5 - lw * 0.38, h * 0.02 + t * 0.14)
	_plaque.size = Vector2(pw, ph)
	_plaque.position = Vector2((w - pw) * 0.5, h * 0.02 + t * 0.90)
	_plaque.pivot_offset = _plaque.size * 0.5
	_plaque.rotation_degrees = -2.5
	_plaque.relayout()
	var pill_w := maxf(pill_min.x, pw * 0.42)
	_pill.size = Vector2(pill_w, pill_min.y)
	_pill.position = Vector2((w - pill_w) * 0.5 - pw * 0.03, _plaque.position.y + ph - pill_min.y * 0.20)
	queue_redraw()


func _draw() -> void:
	# Razele de deasupra trofeului.
	if _trophy == null:
		return
	var k := _trophy.size.x / 128.0
	var c := _trophy.position + Vector2(64.0, 40.0) * k
	for a in [-56.0, -28.0, 0.0, 28.0, 56.0]:
		var dir := Vector2.UP.rotated(deg_to_rad(a))
		var r0 := 46.0 * k
		var l := (11.0 if absf(a) > 40.0 else 14.0) * k
		draw_line(c + dir * r0, c + dir * (r0 + l), PostcardStyle.YELLOW, 4.0 * k, true)


## Discul emblemei, peste cercul din trofeu.svg (centru 64,48 / raza 23 din 128).
class _Emblem extends Control:
	var color := PostcardStyle.RUST
	var texture: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var k := size.x / 128.0
		var c := Vector2(64.0, 48.0) * k
		draw_circle(c, 21.0 * k, color.darkened(0.15))
		draw_circle(c, 18.5 * k, color)
		if texture != null:
			var s := 26.0 * k
			draw_texture_rect(texture, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false,
				PostcardStyle.CREAM)


## Placuta: hartie cu banda de dungi in stanga si stampila rotunda in dreapta.
class _Plaque extends Control:
	var emblem: Texture2D
	var label: Label
	var _paper: PaperStyleBox
	var _waves: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper = PostcardStyle.paper(10.0)
		_paper.stripes_width = 24.0
		_waves = PostcardStyle.tex("waves")

	func relayout() -> void:
		if label == null:
			return
		label.position = Vector2(size.x * 0.09, 0.0)
		# Numele se oprește înaintea ștampilei rotunde (pe 4:3 placa e îngustă).
		var ring_left := size.x - size.y * 0.30 * 2.25
		var box := Vector2(minf(size.x * 0.70, ring_left - label.position.x - 4.0), size.y * 0.74)
		# Un Label nu se strânge sub înălțimea fontului: corpul maxim se alege
		# după înălțimea plăcii, altfel numele coboară peste pastila „4 RACES".
		var fit := label as FitLabel
		if fit != null:
			var font := fit.get_theme_font("font")
			var fs := 84
			while fs > fit.min_font_size and PostcardStyle.base_height(font, fs) > box.y:
				fs -= 1
			fit.max_font_size = fs
			label.size = box
			fit.fit()
		label.size = box
		queue_redraw()

	func _draw() -> void:
		draw_style_box(_paper, Rect2(Vector2.ZERO, size))
		var r := size.y * 0.30
		var c := Vector2(size.x - r * 1.25, size.y * 0.42)
		var col := Color(PostcardStyle.RUST, 0.75)
		draw_arc(c, r, 0.0, TAU, 40, col, 3.0, true)
		draw_arc(c, r * 0.84, 0.0, TAU, 40, col, 1.5, true)
		if emblem != null:
			var s := r * 1.05
			draw_texture_rect(emblem, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, col)
		if _waves != null:
			var ww := r * 1.6
			draw_texture_rect(_waves, Rect2(c + Vector2(-ww * 0.35, r * 0.55),
				Vector2(ww, ww * 84.0 / 128.0)), false, Color(1, 1, 1, 0.6))
