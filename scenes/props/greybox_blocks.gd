@tool
class_name GreyboxBlocks
extends Node3D
## MACHETA din cutii: un volum construit (templu, turn, poarta) descris ca o
## lista de cutii, iesit ca UN mesh pe atlasul de paleta si UN corp static.
##
## De ce exista: machetele de pana acum erau `CSGBox3D` fara coliziune, bune
## doar ca sa verifici incadrarea. Templul vertical din Angkor (zona F) se
## CONDUCE prin macheta — rampa in spirala are pereti, plansee si stalpi de care
## te lovesti — deci macheta trebuie sa aiba corp, iar ~170 de noduri CSG ar fi
## fost ~170 de desene. Aici toate cutiile intra intr-un singur `SurfaceTool`
## ([PaletteBox]): un desen, zero materiale noi.
##
## Lista vine din generatorul pistei (`tools/gen_angkor_route.py`), care are
## geometria traseului; scriptul nu stie nimic despre ce construieste.
## E TEMPORAR prin natura lui: cand intra asset-ul modelat, nodul iese.
##
## Fara LOD-uri: o cutie are 12 triunghiuri si nu se mai poate simplifica
## (regula din CLAUDE.md e pentru mesh-uri dense reconstruite din cod).

## Numere per cutie in [member boxes].
const STRIDE: int = 8
## Numere per prisma in [member prisms].
const PRISM_STRIDE: int = 11

## Cate 8 numere per cutie: centrul (x, y, z), marimea (x, y, z), rotatia in
## jurul verticalei (grade) si slotul din paleta ([Palette]).
@export var boxes: PackedFloat32Array = PackedFloat32Array():
	set(value):
		boxes = value
		if is_inside_tree():
			_rebuild()

## Prisme cu talpa patrulatera oarecare si pereti verticali, cate 11 numere:
## cele patru colturi de SUS in plan (x, z) x 4, in sens trigonometric vazut de
## sus, cota fetei de sus, grosimea in jos si slotul din paleta.
##
## Exista fiindca un zid ROTUND facut din cutii drepte iese plisat: cutiile
## vecine se calca la raza mica (sau lasa pene goale la cea mare), iar pe o rampa
## in trepte colturile calcate raman la vedere. Un sector de inel e o prisma, nu
## o cutie ([method PaletteBox.quad_slab]).
@export var prisms: PackedFloat32Array = PackedFloat32Array():
	set(value):
		prisms = value
		if is_inside_tree():
			_rebuild()

## Corp static (trimesh) din aceleasi fete. Stins = macheta doar de privit.
## Corpul sta si pe [constant Track.CAMERA_BLOCKER_LAYER]: intr-un viraj strans
## langa un zid, bratul camerei de urmarire ajunge fizic in zid, iar camera se
## trage in fata lui doar pentru corpurile de pe stratul acela.
@export var solid: bool = true

## Stins = macheta e doar CORP: mesh-ul nu se mai adauga in scena, coliziunea se construieste la fel
## din aceleasi fete. Pentru volumele imbracate de un model (templul vertical din Angkor:
## `vertical_temple.glb` sta pe fetele machetei, fara coliziune proprie).
@export var show_mesh: bool = true:
	set(value):
		show_mesh = value
		if is_inside_tree():
			_rebuild()


func _ready() -> void:
	_rebuild()


## Numarul de cutii din lista (pentru sonde).
func box_count() -> int:
	return boxes.size() / STRIDE


## Numarul de prisme din lista (pentru sonde).
func prism_count() -> int:
	return prisms.size() / PRISM_STRIDE


## Acelasi mesh cu fetele intoarse cu FATA spre afara (ordinea varfurilor din fiecare triunghi
## inversata, normalele neatinse).
##
## [PaletteBox] isi emite triunghiurile in sens trigonometric vazute din afara, iar Godot ia drept
## fata sensul orar (masurat: la `BoxMesh` (b-a)x(c-a) arata spre inauntru la toate cele 12
## triunghiuri, la `PaletteBox.add` spre afara). Pe o cutie mica nu se vede — silueta e aceeasi,
## doar ca desenezi fetele din spate. Pe un volum in care INTRI se vede tot: zidul rotund al
## templului iesea ca un sir de panouri cu aripioare (peretii dintre segmente, vazuti pe dinauntru),
## iar corpul static (trimesh, fara `backface_collision`) oprea masina doar dinspre interiorul
## cutiei. Intoarcerea se face aici, nu in [PaletteBox]: acolo ar schimba toate hazardele deodata.
static func _front_out(src: ArrayMesh) -> ArrayMesh:
	if src == null or src.get_surface_count() == 0:
		return src
	var arr := src.surface_get_arrays(0)
	if arr[Mesh.ARRAY_INDEX] != null:
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for k in range(0, ix.size() - 2, 3):
			var keep := ix[k + 1]
			ix[k + 1] = ix[k + 2]
			ix[k + 2] = keep
		arr[Mesh.ARRAY_INDEX] = ix
	else:
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix := PackedInt32Array()
		ix.resize(verts.size())
		for k in range(0, verts.size() - 2, 3):
			ix[k] = k
			ix[k + 1] = k + 2
			ix[k + 2] = k + 1
		arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


func _rebuild() -> void:
	for child in get_children():
		if child.name == &"Cutii" or child.name == &"Corp":
			remove_child(child)
			child.queue_free()
	if boxes.size() < STRIDE and prisms.size() < PRISM_STRIDE:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in box_count():
		var o := k * STRIDE
		var size := Vector3(boxes[o + 3], boxes[o + 4], boxes[o + 5])
		if size.x <= 0.0 or size.y <= 0.0 or size.z <= 0.0:
			continue
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(boxes[o + 6])),
			Vector3(boxes[o], boxes[o + 1], boxes[o + 2]))
		PaletteBox.add(st, xf, size, int(boxes[o + 7]))
	for k in prism_count():
		var o := k * PRISM_STRIDE
		var y: float = prisms[o + 8]
		if prisms[o + 9] <= 0.0:
			continue
		PaletteBox.quad_slab(st,
			Vector3(prisms[o], y, prisms[o + 1]), Vector3(prisms[o + 2], y, prisms[o + 3]),
			Vector3(prisms[o + 4], y, prisms[o + 5]), Vector3(prisms[o + 6], y, prisms[o + 7]),
			prisms[o + 9], int(prisms[o + 10]))
	var mi := PaletteBox.emit(st, "Cutii")
	if mi == null:
		return
	mi.mesh = _front_out(mi.mesh as ArrayMesh)
	if show_mesh:
		add_child(mi)
	if not solid:
		if not show_mesh:
			mi.free()
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(mi.mesh.get_faces())
	var body := StaticBody3D.new()
	body.name = "Corp"
	body.collision_layer = 1 | Track.CAMERA_BLOCKER_LAYER
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	if not show_mesh:
		mi.free()
