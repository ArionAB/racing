class_name PodiumBlock
extends Node3D
## O treapta de podium, ca in macheta dezvoltatorului (dec 2026): bloc de
## piatra cu muchii rotunjite si ciobite, usor mai lat la baza, batut de vreme
## (`podium_stone.gdshader`), cu cifra locului in relief pe fata. Treapta
## locului 1 poarta si cununa de lauri.
##
## Originea e in mijlocul treptei, la cota soselei; +Z e fata (spre camera).
## Fata de sus sta la `height`; sub sosea blocul coboara `sink` (acopera panta).
##
## E DOAR imagine: fara coliziune. Mesh-ul e facut din cod, fara LOD-uri — se
## vede numai de camera podiumului, de la o distanta fixa de cativa metri, deci
## un LOD n-ar comuta niciodata.

const FONT := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const STONE := preload("res://scenes/race/podium/podium_stone.gdshader")

## Latimea si adancimea la cota SOSELEI (acolo treptele vecine se ating).
var width: float = 3.7
var depth: float = 4.8
var height: float = 1.5
var sink: float = 2.5
var stone_color := Color(0.6, 0.6, 0.6)
var number_color := Color(0.9, 0.9, 0.9)
var number_text: String = "1"
var wreath: bool = false
var wreath_color := Color(0.86, 0.62, 0.12)
## Samanta desenului: ciobiturile si petele difera de la treapta la treapta,
## dar sunt aceleasi la fiecare cursa.
var seed_value: int = 1

@export_group("Forma")
## Cu cat se ingusteaza blocul pe fiecare parte, la fiecare metru urcat.
@export var taper_per_m: float = 0.035
@export var corner_radius: float = 0.26
## Raza rotunjirii muchiei de sus.
@export var bevel: float = 0.1
@export var bevel_steps: int = 3
@export var corner_steps: int = 5
## Pasul de impartire a laturilor drepte (m): pe el stau ciobiturile.
@export var edge_step: float = 0.2
## Cate coloane din muchia de sus sunt ciobite si cat de adanc (m).
@export var chip_chance: float = 0.16
@export var chip_depth: float = 0.075

@export_group("Cifra")
## Inaltimea cifrei, ca parte din inaltimea vizibila a treptei.
@export var number_fill: float = 0.64
@export var number_relief: float = 0.07
@export var number_slant: float = 0.2
## Cifra e ingrosata pe latime: SemiBold-ul condensat se citea subtire.
@export var number_widen: float = 1.45

@export_group("Cununa")
## Semiaxele cununii, ca parte din inaltimea vizibila a treptei.
@export var wreath_rx: float = 0.40
@export var wreath_ry: float = 0.37
@export var wreath_pairs: int = 6
@export var leaf_len: float = 0.42
@export var leaf_wide: float = 0.44
## Unghiul (grade, de la verticala in jos) la care incepe si se termina ramura.
@export var wreath_from_deg: float = 7.0
@export var wreath_to_deg: float = 152.0

static var _noise: ImageTexture


func build() -> void:
	for child in get_children():
		child.free()
	var body := MeshInstance3D.new()
	body.name = "Stone"
	body.mesh = _stone_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = STONE
	mat.set_shader_parameter("base_color", stone_color)
	mat.set_shader_parameter("noise_tex", _noise_texture())
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	mat.set_shader_parameter("pattern_offset", Vector2(rng.randf(), rng.randf()))
	mat.set_shader_parameter("grime_height", minf(0.55, height * 0.45))
	body.material_override = mat
	add_child(body)
	_build_number()
	if wreath:
		_build_wreath()


## Jumatatea de latime / adancime a blocului la cota `y` (fara rotunjiri).
func half_at(y: float) -> Vector2:
	var shrink := taper_per_m * y
	return Vector2(width * 0.5 - 0.01 - shrink, depth * 0.5 - shrink)


## Latimea si adancimea fetei PLANE de sus (fara rotunjirea muchiei): pe ea
## trebuie sa incapa masina.
func top_size() -> Vector2:
	return (half_at(height) - Vector2(bevel, bevel)) * 2.0


# ---------------------------------------------------------------- piatra

## Conturul unui dreptunghi rotunjit, in sens trigonometric vazut de sus:
## puncte (x, z) si cat de „colt" e fiecare (0 pe latura, 1 pe arc).
func _outline(half: Vector2, radius: float, counts: Vector2i) -> Array:
	var pts: PackedVector2Array = []
	var corner: PackedFloat32Array = []
	var r := minf(radius, minf(half.x, half.y) - 0.01)
	# Colturile, pornind din +X +Z: fiecare cu latura dreapta care duce la el.
	var centers: Array[Vector2] = [Vector2(half.x - r, half.y - r),
		Vector2(-(half.x - r), half.y - r), Vector2(-(half.x - r), -(half.y - r)),
		Vector2(half.x - r, -(half.y - r))]
	for c in 4:
		var a0 := float(c) * PI * 0.5
		# Latura dreapta dinaintea coltului: de la capatul arcului precedent.
		var prev := centers[(c + 3) % 4] + Vector2(cos(a0), sin(a0)) * r
		var start := centers[c] + Vector2(cos(a0), sin(a0)) * r
		var n_side := counts.y if c % 2 == 0 else counts.x
		for i in range(1, n_side):
			pts.append(prev.lerp(start, float(i) / float(n_side)))
			corner.append(0.0)
		for i in corner_steps + 1:
			var a := a0 + PI * 0.5 * float(i) / float(corner_steps)
			pts.append(centers[c] + Vector2(cos(a), sin(a)) * r)
			corner.append(1.0)
	return [pts, corner]


func _stone_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 104729 + 7
	var top_half := half_at(height)
	# Numarul de coloane e acelasi pe toate inelele (se cos intre ele).
	var counts := Vector2i(maxi(2, int(round((top_half.x * 2.0) / edge_step))),
		maxi(2, int(round((top_half.y * 2.0) / edge_step))))
	# Inelele, de jos in sus: (cota, retragere spre interior, cat de muchie).
	var rings: Array[Vector3] = [Vector3(-sink, 0.0, 0.0), Vector3(0.0, 0.0, 0.0),
		Vector3(height - bevel, 0.0, 0.45)]
	for k in range(1, bevel_steps + 1):
		var phi := PI * 0.5 * float(k) / float(bevel_steps)
		rings.append(Vector3(height - bevel + bevel * sin(phi), bevel * (1.0 - cos(phi)),
			1.0 if k < bevel_steps else 0.55))
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var cols := 0
	var chips := PackedFloat32Array()
	for ri in rings.size():
		var ring := rings[ri]
		var half := half_at(ring.x) - Vector2(ring.y, ring.y)
		var outline := _outline(half, maxf(corner_radius - ring.y, 0.04), counts)
		var pts: PackedVector2Array = outline[0]
		var corner: PackedFloat32Array = outline[1]
		if cols == 0:
			cols = pts.size()
			for j in cols:
				chips.append(rng.randf_range(0.4, 1.0) * chip_depth
					if rng.randf() < chip_chance else 0.0)
		for j in cols:
			var p := Vector3(pts[j].x, ring.x, pts[j].y)
			var edge := maxf(ring.z, corner[j] * 0.5)
			# Ciobitura: muchia de sus intra si coboara, pe o singura coloana.
			if ring.z > 0.0 and chips[j] > 0.0:
				var chip := chips[j] * (1.0 if ring.z >= 1.0 else 0.45)
				var inward := Vector3(-pts[j].x, 0.0, -pts[j].y).normalized()
				p += inward * chip + Vector3.DOWN * chip * 0.7
				edge = 1.0
			verts.append(p)
			colors.append(Color(edge, 0.0, 0.0))
	# Mijlocul fetei de sus.
	var top_center := verts.size()
	verts.append(Vector3(0.0, height, 0.0))
	colors.append(Color(0.0, 0.0, 0.0))
	var inside := Vector3(0.0, (height - sink) * 0.5, 0.0)
	var indices := PackedInt32Array()
	for ri in rings.size() - 1:
		for j in cols:
			var a := ri * cols + j
			var b := ri * cols + (j + 1) % cols
			var c := (ri + 1) * cols + j
			var d := (ri + 1) * cols + (j + 1) % cols
			_tri(indices, verts, a, b, c, inside)
			_tri(indices, verts, b, d, c, inside)
	var last := (rings.size() - 1) * cols
	for j in cols:
		_tri(indices, verts, last + j, last + (j + 1) % cols, top_center, inside)
	# Normale netede, ponderate cu aria: fetele mari raman plane, rotunjirile
	# se rotunjesc.
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t in range(0, indices.size(), 3):
		var a := verts[indices[t]]
		var n := (verts[indices[t + 2]] - a).cross(verts[indices[t + 1]] - a)
		for k in 3:
			normals[indices[t + k]] += n
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Adauga triunghiul cu fata spre afara (departe de `inside`). In Godot fata
## e cea vazuta in sensul acelor de ceas, deci (c-a)x(b-a) arata spre privitor.
static func _tri(indices: PackedInt32Array, verts: PackedVector3Array, a: int, b: int,
		c: int, inside: Vector3) -> void:
	var n := (verts[c] - verts[a]).cross(verts[b] - verts[a])
	var out := (verts[a] + verts[b] + verts[c]) / 3.0 - inside
	if n.dot(out) >= 0.0:
		indices.append_array([a, b, c])
	else:
		indices.append_array([a, c, b])


static func _noise_texture() -> ImageTexture:
	if _noise != null:
		return _noise
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 4127
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var img := noise.get_seamless_image(128, 128)
	img.generate_mipmaps()
	_noise = ImageTexture.create_from_image(img)
	return _noise


# ---------------------------------------------------------------- relief

## Unde sta mijlocul reliefului pe fata treptei si cat e ea de inclinata.
func _face_transform() -> Transform3D:
	var y := height * 0.5
	var lean := atan(taper_per_m)
	return Transform3D(Basis(Vector3.RIGHT, -lean), Vector3(0.0, y, half_at(y).y))


func _flat_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.7
	# Un strop de lumina proprie: pe o fata in umbra relieful tot se citeste.
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.22
	return mat


func _build_number() -> void:
	var text := TextMesh.new()
	text.text = number_text
	text.font = FONT
	text.font_size = 96
	text.pixel_size = 0.01
	text.depth = 1.0
	text.curve_step = 2.0
	var box := text.get_aabb()
	if box.size.y <= 0.0:
		return
	var s := height * number_fill / box.size.y
	var center := box.get_center()
	var face := _face_transform()
	# Doua straturi: umbra, joasa si inchisa, decalata in jos-dreapta, apoi
	# cifra in relief. Umbra o desprinde de piatra si pe o fata in plin soare.
	for layer in 2:
		var number := MeshInstance3D.new()
		number.name = "Number" if layer == 1 else "NumberShadow"
		number.mesh = text
		var relief := number_relief if layer == 1 else number_relief * 0.3
		# Aplecata ca titlurile (fontul n-are italic) si ingrosata pe latime.
		var shape := Basis(Vector3(s * number_widen, 0.0, 0.0),
			Vector3(s * number_slant, s, 0.0), Vector3(0.0, 0.0, relief))
		var shift := Vector3.ZERO
		if layer == 0:
			shift = Vector3(height * 0.02, -height * 0.024, 0.0)
			var shade := StandardMaterial3D.new()
			shade.albedo_color = stone_color.darkened(0.55)
			shade.roughness = 0.95
			number.material_override = shade
		else:
			number.material_override = _flat_material(number_color)
		number.transform = face * Transform3D(shape, shape * Vector3(-center.x, -center.y, 0.0)
			+ shift + Vector3(0.0, 0.0, relief * 0.5))
		add_child(number)


## Cununa de lauri: doua ramuri oglindite, pe o elipsa in jurul cifrei, cu
## frunze perechi (una spre afara, una spre interior) si una in varf. Frunza e
## „indoita" pe nervura — doua fete care prind lumina diferit.
func _build_wreath() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rx := height * wreath_rx
	var ry := height * wreath_ry
	var length := ry * leaf_len
	for side: float in [-1.0, 1.0]:
		var prev := Vector2.ZERO
		var steps := wreath_pairs * 3
		for i in steps + 1:
			var t := float(i) / float(steps)
			var theta := deg_to_rad(lerpf(wreath_from_deg, wreath_to_deg, t))
			var p := Vector2(side * rx * sin(theta), -ry * cos(theta))
			if i > 0:
				_stem(st, prev, p, length * 0.07)
			prev = p
			if i % 3 != 2 and i != steps:
				continue
			var tangent := Vector2(side * rx * cos(theta), ry * sin(theta)).normalized()
			# Frunzele se micsoreaza usor spre varf.
			var size := length * lerpf(1.0, 0.82, t)
			if i == steps:
				_leaf(st, p, tangent, size * 1.05)
			else:
				_leaf(st, p, tangent.rotated(-side * deg_to_rad(38.0)), size)
				_leaf(st, p, tangent.rotated(side * deg_to_rad(34.0)), size * 0.9)
	var leaves := MeshInstance3D.new()
	leaves.name = "Wreath"
	leaves.mesh = st.commit()
	leaves.material_override = _flat_material(wreath_color)
	leaves.transform = _face_transform()
	add_child(leaves)


func _leaf(st: SurfaceTool, base: Vector2, dir: Vector2, length: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	var half_w := length * leaf_wide * 0.5
	var rise := half_w * 0.55
	var spine: Array[Vector3] = []
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for k in 5:
		var t := float(k) / 4.0
		var along := base + dir * length * t
		var w := half_w * pow(sin(PI * t), 0.75)
		spine.append(Vector3(along.x, along.y, 0.012 + rise * sin(PI * t)))
		left.append(Vector3(along.x + side.x * w, along.y + side.y * w, 0.012))
		right.append(Vector3(along.x - side.x * w, along.y - side.y * w, 0.012))
	for edge: Array[Vector3] in [left, right]:
		_face(st, spine[0], edge[1], spine[1])
		for k in range(1, 3):
			_face(st, spine[k], edge[k], edge[k + 1])
			_face(st, spine[k], edge[k + 1], spine[k + 1])
		_face(st, spine[3], edge[3], spine[4])


## Tulpina: o creasta subtire intre doua puncte ale ramurii.
func _stem(st: SurfaceTool, a: Vector2, b: Vector2, half_w: float) -> void:
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x) * half_w
	var top_a := Vector3(a.x, a.y, 0.012 + half_w)
	var top_b := Vector3(b.x, b.y, 0.012 + half_w)
	for s: float in [-1.0, 1.0]:
		var ea := Vector3(a.x + side.x * s, a.y + side.y * s, 0.012)
		var eb := Vector3(b.x + side.x * s, b.y + side.y * s, 0.012)
		_face(st, top_a, ea, eb)
		_face(st, top_a, eb, top_b)


## Un triunghi plat, cu fata spre +Z (spre camera), cu normala lui.
static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.z < 0.0:
		var swap := b
		b = c
		c = swap
		n = -n
	st.set_normal(n.normalized())
	st.add_vertex(a)
	st.set_normal(n.normalized())
	st.add_vertex(b)
	st.set_normal(n.normalized())
	st.add_vertex(c)
