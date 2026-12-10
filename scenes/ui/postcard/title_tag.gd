class_name TitleTag
extends Control
## Eticheta de bagaj cu titlul jocului (meniul principal): hartie cu coltii din
## stanga tesiti, ochet cu sfoara, banda de posta aeriana, steagul in carouri
## intre doua linii, „TOY RACER” mare, inclinat, si stampila cu pagoda.
## „TOY RACER” nu se traduce (ProbeLocalization: LEAK_ALLOW).

const ROPE := Color("#c9a06a")
const ROPE_DARK := Color("#8a6436")

var _paper: PaperStyleBox
var _title: FitLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper = PostcardStyle.paper(16.0)
	_paper.tag_cut = 46.0
	_paper.stripes_width = 0.0

	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", -6)
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.anchor_left = 0.0
	content.offset_left = 0.0
	add_child(content)
	content.name = "Content"

	var flag_row := HBoxContainer.new()
	flag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag_row.alignment = BoxContainer.ALIGNMENT_CENTER
	flag_row.add_theme_constant_override("separation", 18)
	content.add_child(flag_row)
	flag_row.add_child(PostcardStyle.rule(PostcardStyle.INK, 104.0, 3.0))
	var flag := PostcardStyle.icon("flag", 88.0)
	flag_row.add_child(flag)
	flag_row.add_child(PostcardStyle.rule(PostcardStyle.INK, 104.0, 3.0))

	_title = PostcardStyle.fit_label("TOY RACER", 104, 48, PostcardStyle.INK,
		PostcardStyle.FONT_LOGO)
	_title.name = "TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	content.add_child(_title)

	var stamp := PostcardStyle.icon("stamp_pagoda", 0.0, Color(1, 1, 1, 0.92))
	stamp.name = "Stamp"
	stamp.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	add_child(stamp)
	resized.connect(_layout.bind(content, stamp))


## Coordonatele interioare depind de inaltime: eticheta tine proportiile
## machetei (sfoara in stanga, stampila peste coltul din dreapta).
func _layout(content: VBoxContainer, stamp: TextureRect) -> void:
	var body := _body_rect()
	var side := body.size.y * 0.62
	stamp.custom_minimum_size = Vector2(side, side)
	stamp.size = Vector2(side, side)
	stamp.position = Vector2(body.end.x - side * 0.86, body.position.y + body.size.y * 0.44 - side * 0.5)
	var left := body.position.x + body.size.y * 0.42
	content.position = Vector2(left, body.position.y)
	content.size = Vector2(body.end.x - left - side * 0.55, body.size.y)
	queue_redraw()


func _body_rect() -> Rect2:
	# Sfoara ocupa marginea din stanga (~12% din latime).
	var x0 := size.x * 0.11
	return Rect2(Vector2(x0, 4.0), Vector2(size.x - x0 - 10.0, size.y - 14.0))


func _draw() -> void:
	var body := _body_rect()
	draw_style_box(_paper, body)
	# Banda de dungi, verticala, langa ochet.
	var band_x := body.position.x + body.size.y * 0.24
	var band := Rect2(band_x, body.position.y + 10.0, 26.0, body.size.y - 20.0)
	var step := 34.0
	var y := band.position.y
	while y < band.end.y:
		var h := minf(18.0, band.end.y - y)
		draw_colored_polygon(PackedVector2Array([
			Vector2(band.position.x, y + 10.0), Vector2(band.end.x, y),
			Vector2(band.end.x, y + h), Vector2(band.position.x, y + minf(h + 10.0, band.end.y - y))]),
			PostcardStyle.RUST)
		y += step
	# Ochetul: inel ruginiu cu gaura teal.
	var eye := Vector2(body.position.x + body.size.y * 0.12, body.position.y + body.size.y * 0.55)
	draw_circle(eye, 15.0, PostcardStyle.RUST_DARK)
	draw_circle(eye, 9.0, PostcardStyle.TEAL_DEEP)
	draw_arc(eye, 15.0, 0.0, TAU, 32, PostcardStyle.RUST_DARK, 2.0, true)
	# Sfoara: doua fire rasucite care ies din ochet spre marginea ecranului.
	for k in 2:
		var off := float(k) * 7.0 - 3.5
		var pts := PackedVector2Array()
		for i in 21:
			var t := float(i) / 20.0
			var p := eye.lerp(Vector2(-6.0, body.position.y + body.size.y * (0.30 + 0.5 * t)), t)
			p.y += sin(t * PI) * 18.0 + off
			pts.append(p)
		draw_polyline(pts, ROPE_DARK, 9.0, true)
		draw_polyline(pts, ROPE, 6.0, true)
		# Rasucirea: liniute oblice pe fir.
		for i in range(1, 20, 2):
			var a := pts[i]
			draw_line(a + Vector2(-3, -3), a + Vector2(3, 3), ROPE_DARK, 2.0, true)
