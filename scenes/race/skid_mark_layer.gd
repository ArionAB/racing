class_name SkidMarkLayer
extends MultiMeshInstance3D
## Urmele de cauciuc ale tuturor masinilor, intr-un SINGUR desen.
##
## [b]De ce nu un nod per urma, cum era pana in dec 2026.[/b] Fiecare urma
## era un `MeshInstance3D` transparent cu `Tween`-ul lui, pana la 160 deodata:
## fiecare urma vizibila insemna un draw call in plus (obiectele transparente
## nu se unesc), si cele mai multe apar exact cand ecranul e plin — in viraje
## cu drift, cu adversarii langa tine. ProbeHitch le-a gasit drept singura
## sursa de noduri create in cursa: pana la ~40 pe secunda pe Jodhpur/Kyoto.
##
## Aici sunt un inel de `CAPACITY` instante dintr-un `MultiMesh`: o urma noua
## ia locul celei mai vechi (aceeasi limita de 160 ca inainte), iar stingerea
## e o culoare de instanta, nu un tween. Aspectul e acelasi: acelasi dreptunghi
## de 0.34 x 0.85 m, aceeasi culoare, opacitatea dupa cat de tare aluneca
## masina, 6.5 s pe asfalt si 2 s de stingere.

const CAPACITY: int = 160
## Cat sta urma intreaga, apoi in cat timp se stinge (s).
const HOLD_S: float = 6.5
const FADE_S: float = 2.0
## Opacitatea materialului comun; cea de instanta o inmulteste.
## 0.4 abia se vedea pe asfaltul nostru inchis (ProbeFx), 0.6 se citeste clar.
const BASE_ALPHA: float = 0.6

var _born := PackedFloat32Array()
var _strength := PackedFloat32Array()
var _next := 0
var _live := 0
var _clock := 0.0


func _init() -> void:
	name = "SkidMarks"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var quad := PlaneMesh.new()
	# Scalat cu masinile (factor 0.84): urma are latimea anvelopei.
	quad.size = Vector2(0.34, 0.85)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05, BASE_ALPHA)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Culoarea de instanta ajunge in COLOR; asa alpha ei inmulteste albedo-ul.
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = CAPACITY
	mm.visible_instance_count = 0
	multimesh = mm
	_born.resize(CAPACITY)
	_strength.resize(CAPACITY)
	for i in CAPACITY:
		_born[i] = -INF
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		mm.set_instance_color(i, Color(1, 1, 1, 0))


## Depune o urma la `xf` (global), cu opacitatea `strength` (0.15..1).
func add_mark(xf: Transform3D, strength: float) -> void:
	var i := _next
	_next = (_next + 1) % CAPACITY
	_live = mini(_live + 1, CAPACITY)
	multimesh.visible_instance_count = _live
	_born[i] = _clock
	_strength[i] = clampf(strength, 0.15, 1.0)
	multimesh.set_instance_transform(i, global_transform.affine_inverse() * xf)
	multimesh.set_instance_color(i, Color(1, 1, 1, _strength[i]))


## Cate urme sunt inca pe asfalt (nestinse de tot).
func mark_count() -> int:
	var n := 0
	for i in _live:
		if _opacity_at(i) > 0.0:
			n += 1
	return n


## Opacitatea de instanta a urmelor vii, de la cea mai veche la cea mai noua
## (fara `BASE_ALPHA`). Pentru sonde: echivalentul vechiului `1 - transparency`.
func opacities() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var start := (_next - _live + CAPACITY) % CAPACITY
	for k in _live:
		var a := _opacity_at((start + k) % CAPACITY)
		if a > 0.0:
			out.append(a)
	return out


func _opacity_at(i: int) -> float:
	var age := _clock - _born[i]
	if age <= HOLD_S:
		return _strength[i]
	return _strength[i] * clampf(1.0 - (age - HOLD_S) / FADE_S, 0.0, 1.0)


func _process(delta: float) -> void:
	_clock += delta
	# Doar urmele in fereastra de stingere isi schimba culoarea; restul stau.
	for i in _live:
		var age := _clock - _born[i]
		if age > HOLD_S and age < HOLD_S + FADE_S + 0.5:
			multimesh.set_instance_color(i, Color(1, 1, 1, _opacity_at(i)))
