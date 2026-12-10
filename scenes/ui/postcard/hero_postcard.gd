class_name HeroPostcard
extends Control
## Cartea postala din meniul principal: timbru cu margine perforata, imaginea
## jocului inauntru (assets/ui/menu/hero.jpg, decupata din macheta), stampila
## de valuri in coltul din dreapta-jos, doua cotoare de bilet sub coltul din
## stanga si drumul punctat care se termina intr-un pin, pe harta de sub ea.

const FRAME := 16.0

var _stamp: PaperStyleBox
var _ticket: PaperStyleBox
var _image_clip: Panel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp = PostcardStyle.stamp()
	_stamp.notch_radius = 6.0
	_stamp.notch_step = 19.0
	_ticket = PostcardStyle.paper(4.0, PostcardStyle.CREAM.darkened(0.04))
	_ticket.stripes_width = 0.0

	_image_clip = Panel.new()
	_image_clip.name = "Image"
	_image_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var clip_style := StyleBoxFlat.new()
	clip_style.bg_color = Color.WHITE
	clip_style.set_corner_radius_all(10)
	clip_style.anti_aliasing = true
	_image_clip.add_theme_stylebox_override("panel", clip_style)
	add_child(_image_clip)
	var image := TextureRect.new()
	image.texture = PostcardStyle.tex("hero")
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image_clip.add_child(image)

	var waves := PostcardStyle.icon("waves", 0.0, Color(1, 1, 1, 0.9))
	waves.name = "Waves"
	add_child(waves)
	var pin := PostcardStyle.icon("pin_outline", 0.0)
	pin.name = "Pin"
	add_child(pin)
	resized.connect(_layout.bind(waves, pin))


func _card_rect() -> Rect2:
	# Jos ramane o fasie pentru drumul punctat.
	return Rect2(Vector2(4, 0), Vector2(size.x - 10.0, size.y - 34.0))


func _layout(waves: TextureRect, pin: TextureRect) -> void:
	var card := _card_rect()
	_image_clip.position = card.position + Vector2(FRAME, FRAME)
	_image_clip.size = card.size - Vector2(FRAME, FRAME) * 2.0
	var ww := clampf(card.size.x * 0.12, 60.0, 110.0)
	waves.size = Vector2(ww, ww * 84.0 / 128.0)
	waves.position = card.end - waves.size - Vector2(10, 8)
	var ps := 44.0
	pin.size = Vector2(ps, ps)
	pin.position = Vector2(card.end.x - ps * 1.9, size.y - ps - 2.0)
	queue_redraw()


func _draw() -> void:
	var card := _card_rect()
	# Cotoarele de bilet, sub coltul din stanga-jos (se vad doar marginile).
	var t1 := Rect2(card.position + Vector2(-6, card.size.y - 92), Vector2(64, 120))
	draw_set_transform(t1.get_center(), -0.10, Vector2.ONE)
	draw_style_box(_ticket, Rect2(-t1.size * 0.5, t1.size))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var t2 := Rect2(card.position + Vector2(40, card.size.y - 18), Vector2(170, 46))
	draw_set_transform(t2.get_center(), -0.05, Vector2.ONE)
	draw_style_box(_ticket, Rect2(-t2.size * 0.5, t2.size))
	for i in 4:
		var x := -t2.size.x * 0.5 + 34.0 + i * 30.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 2), Vector2(x + 14, 2),
			Vector2(x + 4, 18), Vector2(x - 10, 18)]), PostcardStyle.RUST)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_style_box(_stamp, card)
	# Drumul punctat: din coltul biletului pana la pin, pe sub carte.
	var a := Vector2(card.position.x + 230.0, size.y - 22.0)
	var b := Vector2(card.end.x - 44.0 * 1.4, size.y - 16.0)
	var n := int(a.distance_to(b) / 15.0)
	for i in n + 1:
		var t := float(i) / float(maxi(n, 1))
		var p := a.lerp(b, t) + Vector2(0, sin(t * PI * 1.4) * 9.0)
		draw_circle(p, 3.2, PostcardStyle.ON_TEAL)
