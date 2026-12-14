class_name PaperStyleBox
extends StyleBox
## Hartia meniurilor "carte postala", desenata din cod: dreptunghi cu colturi
## rotunjite SAU timbru cu margine perforata, umbra moale dedesubt, granulatie
## fina (textura tileabila `grain.png`, inmultita cu culoarea), optional banda
## de posta aeriana (dungi ruginii in stanga), colturile taiate ale unei
## etichete de bagaj si un contur (cartonasul ales, focusul).
##
## StyleBox, nu Control: asa merge si sub textul unui Button (un Button isi
## deseneaza intai stylebox-ul, apoi textul) si in orice PanelContainer.

## Culoarea hartiei. alpha 0 = fara umplere (doar contur: stilul de focus).
var color := PostcardStyle.CREAM
var radius := 14.0
## Margine de timbru: crestaturi semicirculare pe toate laturile.
var perforated := false
var notch_radius := 5.5
var notch_step := 17.0
var shadow_offset := Vector2(3, 5)
var shadow_color := Color(0.0, 0.07, 0.08, 0.42)
var border_color := Color(0, 0, 0, 0)
var border_width := 0.0
## Latimea benzii cu dungi din stanga (0 = fara).
var stripes_width := 0.0
var stripe_color := PostcardStyle.RUST
## Colturile din stanga taiate pe diagonala (eticheta de bagaj).
var tag_cut := 0.0
var grain := true
## Hartia se deseneaza cu atat mai mica decat dreptunghiul controlului (stanga/
## dreapta, sus/jos). Tinta de atingere ramane intreaga: treptele de nivel din
## antetul QUICK RACE arata ca in macheta (~44 px), dar se apasa pe 56 px.
var inset := Vector2.ZERO

const GRAIN_SIZE := 128.0
const ARC_STEPS := 6
const NOTCH_STEPS := 6
static var _grain_tex: Texture2D


func _draw(ci: RID, rect: Rect2) -> void:
	if inset != Vector2.ZERO:
		rect = rect.grow_individual(-inset.x, -inset.y, -inset.x, -inset.y)
	var poly := outline(rect)
	if poly.size() < 3:
		return
	if shadow_color.a > 0.0:
		_draw_shadow(ci, poly)
	if color.a > 0.0:
		_fill(ci, poly, color)
		if stripes_width > 0.0:
			_draw_stripes(ci, rect, poly)
	if border_width > 0.0 and border_color.a > 0.0:
		var inner := outline(rect.grow(-border_width * 0.5), maxf(radius - border_width * 0.5, 2.0))
		inner.append(inner[0])
		RenderingServer.canvas_item_add_polyline(ci, inner, [border_color], border_width, true)


func _get_draw_rect(rect: Rect2) -> Rect2:
	# Umbra iese din dreptunghi: zona de desen trebuie sa o cuprinda.
	return rect.grow(6.0).merge(Rect2(rect.position + shadow_offset, rect.size).grow(6.0))


func _fill(ci: RID, poly: PackedVector2Array, fill: Color) -> void:
	if grain:
		if _grain_tex == null:
			_grain_tex = PostcardStyle.tex("grain")
	if grain and _grain_tex != null:
		var uvs := PackedVector2Array()
		uvs.resize(poly.size())
		for i in poly.size():
			uvs[i] = poly[i] / GRAIN_SIZE
		RenderingServer.canvas_item_set_default_texture_repeat(ci,
			RenderingServer.CANVAS_ITEM_TEXTURE_REPEAT_ENABLED)
		RenderingServer.canvas_item_add_polygon(ci, poly, [fill], uvs, _grain_tex.get_rid())
	else:
		RenderingServer.canvas_item_add_polygon(ci, poly, [fill])
	# Muchia netezita: poligonul nu are antialiasing, o linie subtire da.
	var edge := poly.duplicate()
	edge.append(poly[0])
	RenderingServer.canvas_item_add_polyline(ci, edge, [fill], 1.0, true)


func _draw_shadow(ci: RID, poly: PackedVector2Array) -> void:
	var moved := PackedVector2Array()
	moved.resize(poly.size())
	for i in poly.size():
		moved[i] = poly[i] + shadow_offset
	# Trei straturi: miezul plus doua inele tot mai largi si mai stinse.
	for layer in [[4.0, 0.22], [2.0, 0.45], [0.0, 1.0]]:
		var a: float = shadow_color.a * float(layer[1])
		var c := Color(shadow_color, a)
		var grown: Array = [moved] if float(layer[0]) == 0.0 \
			else Geometry2D.offset_polygon(moved, float(layer[0]), Geometry2D.JOIN_ROUND)
		for p: PackedVector2Array in grown:
			if p.size() >= 3:
				RenderingServer.canvas_item_add_polygon(ci, p, [c])


func _draw_stripes(ci: RID, rect: Rect2, poly: PackedVector2Array) -> void:
	var band := Rect2(rect.position, Vector2(stripes_width, rect.size.y))
	var step := stripes_width * 1.9
	var slant := stripes_width * 0.9
	var y := rect.position.y - slant
	while y < rect.end.y + slant:
		var stripe := PackedVector2Array([
			Vector2(band.position.x, y + slant), Vector2(band.end.x, y),
			Vector2(band.end.x, y + step * 0.5), Vector2(band.position.x, y + slant + step * 0.5)])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(stripe, poly):
			if part.size() >= 3:
				RenderingServer.canvas_item_add_polygon(ci, part, [stripe_color])
		y += step


## Conturul hartiei (in sensul acelor de ceas), in coordonatele lui `rect`.
func outline(rect: Rect2, r := -1.0) -> PackedVector2Array:
	if r < 0.0:
		r = radius
	if perforated:
		return _perforated(rect)
	r = minf(r, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners := [
		[Vector2(rect.end.x - r, rect.position.y + r), -PI * 0.5],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5],
		[Vector2(rect.position.x + r, rect.position.y + r), PI],
	]
	for i in 4:
		var c: Vector2 = corners[i][0]
		var a0: float = corners[i][1]
		var left := i >= 2
		if left and tag_cut > 0.0:
			# Eticheta de bagaj: coltul din stanga e o tesitura, nu un arc.
			var cut := minf(tag_cut, rect.size.y * 0.45)
			if i == 2:
				pts.append(Vector2(rect.position.x + cut, rect.end.y))
				pts.append(Vector2(rect.position.x, rect.end.y - cut))
			else:
				pts.append(Vector2(rect.position.x, rect.position.y + cut))
				pts.append(Vector2(rect.position.x + cut, rect.position.y))
			continue
		for k in ARC_STEPS + 1:
			var a := a0 + PI * 0.5 * float(k) / ARC_STEPS
			pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


## Timbru: pe fiecare latura, crestaturi semicirculare spre interior, puse
## egal (pasul se ajusteaza ca sa intre un numar intreg pe latura).
func _perforated(rect: Rect2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var length := a.distance_to(b)
		var dir := (b - a) / length
		var inward := Vector2(-dir.y, dir.x)
		pts.append(a)
		var n := maxi(1, int(floor(length / notch_step)) - 1)
		var step := length / float(n + 1)
		for j in range(1, n + 1):
			var c := a + dir * step * j
			for k in NOTCH_STEPS + 1:
				var t := PI * float(k) / NOTCH_STEPS
				pts.append(c - dir * cos(t) * notch_radius + inward * sin(t) * notch_radius)
	return pts
