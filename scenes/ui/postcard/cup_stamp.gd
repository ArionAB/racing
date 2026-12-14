class_name CupStamp
extends Control
## Timbrul unei curse din WORLD CUP: imaginea pistei in rama perforata, numarul
## cursei pe un patrat ruginiu in colt, numele mare dedesubt si stampila de
## valuri. Doar afis — o cupa se joaca intreaga, in ordine.

const FRAME := 11.0

var race_no := 1
var track_index := 0

var _stamp: PaperStyleBox
var _clip: Panel
var _badge: PanelContainer
var _name: FitLabel
var _waves: TextureRect


func setup(no: int, index: int) -> CupStamp:
	race_no = no
	track_index = index
	return self


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "Race%d" % race_no
	var info := TrackInfo.for_track(track_index)
	_stamp = PostcardStyle.stamp()

	_clip = Panel.new()
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var clip_style := StyleBoxFlat.new()
	clip_style.bg_color = Color.WHITE
	clip_style.set_corner_radius_all(9)
	clip_style.anti_aliasing = true
	_clip.add_theme_stylebox_override("panel", clip_style)
	add_child(_clip)
	var thumb := TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	thumb.texture = PostcardStyle.track_texture(track_index)
	_clip.add_child(thumb)

	_badge = PostcardStyle.paper_panel(PostcardStyle.paper(5.0, PostcardStyle.RUST),
		Vector4(0, 0, 0, 0))
	(_badge.get_theme_stylebox("panel") as PaperStyleBox).shadow_offset = Vector2(2, 2)
	var no := PostcardStyle.label(str(race_no), 44, PostcardStyle.CREAM)
	no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.add_child(no)
	add_child(_badge)

	_name = PostcardStyle.fit_label(tr(info.display_name).to_upper(), 46, 20)
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_name)
	_waves = PostcardStyle.icon("waves", 0.0, Color(1, 1, 1, 0.8))
	add_child(_waves)
	resized.connect(_layout)


func _layout() -> void:
	var footer := clampf(size.y * 0.22, 40.0, 66.0)
	_clip.position = Vector2(FRAME, FRAME)
	_clip.size = Vector2(size.x - FRAME * 2.0, size.y - FRAME - footer - 4.0)
	var b := clampf(size.y * 0.21, 38.0, 56.0)
	_badge.position = _clip.position + Vector2(6, 6)
	_badge.size = Vector2(b, b)
	(_badge.get_child(0) as Label).add_theme_font_size_override("font_size", int(b * 0.8))
	var ww := clampf(footer * 1.25, 46.0, 76.0)
	_waves.size = Vector2(ww, ww * 84.0 / 128.0)
	_waves.position = Vector2(size.x - FRAME - ww - 6.0, size.y - footer * 0.5 - _waves.size.y * 0.5)
	_name.position = Vector2(FRAME + 10.0, size.y - footer - 4.0)
	_name.size = Vector2(_waves.position.x - _name.position.x - 10.0, footer)
	_name.max_font_size = int(footer * 0.95)
	_name.fit()
	queue_redraw()


func _draw() -> void:
	draw_style_box(_stamp, Rect2(Vector2.ZERO, size))
