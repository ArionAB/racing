class_name HippoHazard
extends AnimatableBody3D
## HIPOPOTAMUL DIN VAD (Serengeti, docs/track_briefs/serengeti.md §3).
##
## O spinare care se ridica de sub apa, in banda, pe ciclu: bule (telegraf),
## urcare brusca, sta, se scufunda. NU e un impuls scriptat — e o movila care
## apare sub roti, iar fizica intreaga (suspensia pe raycast + panta) face
## restul: la viteza te arunca, incet te urca si te lasa. Aceeasi familie de
## miscare ca BalloonHazard/LiftBridgeHazard (traiectorie verticala pe ceas),
## cu un singur corp si o singura forma.
##
## Scufundat, sta sub albia raului: NU lasa gol in carosabil (memoria
## `suprafete-cu-goluri-si-praguri`) fiindca albia e un corp separat; spinarea
## doar coboara sub ea.

signal surfacing(hippo: HippoHazard)

## Hipopotamul din kitul de savana: 2,45 x 4,8 x 2,45 m, origine la baza,
## -Z inainte. Se aseaza cu VARFUL spinarii la `rest_top`, exact ca
## elipsoidul procedural pe care il inlocuieste VIZUAL. Coliziunea RAMANE
## jumatatea de elipsoid (`width` x `length`), nu hull-ul mesh-ului: masurat cu
## ProbeSerengeti, hull-ul din mesh are crupa aproape verticala (0,9 m in 0,4 m)
## si masina se oprea in ea in loc sa fie ridicata (y max 0,85, 0 cadre in
## aer); elipsoidul e o movila lina, si movila e mecanica (vezi antetul).
## Mesh-ul e cu 0,4 m mai lung la fiecare capat decat colizorul — capul si
## crupa ies din apa fara corp, ceea ce nu se simte de la volan.
##
## SEPT 2026: mesh-ul e acum un hipopotam INTREG (low_poly_hippo.glb, Sketchfab
## 378 tri, vezi `build_hippo`), nu doar spinarea. Motivul e verdictul de la
## volan de mai jos („arata ca niste bolovani"): vechiul asset era construit din
## `rock`+`boulder`, adica exact generatorul care face stancile de kopje, si
## nicio reglare de slot nu repara o SILUETA gresita.
## E mai INALT (2,45 m fata de 1,35 m), si asta e in regula tocmai fiindca
## asezarea se face dupa VARF (`rest_top - aabb.end.y`): surplusul coboara SUB
## albie, unde nu se vede. Din apa iese exact cat inainte — `rise_m` decide, nu
## inaltimea mesh-ului — doar ca acum ce iese are bot, urechi si crupa, iar
## picioarele stau sub albie ca la un hipopotam adevarat in vad.
## Fara fisier (alt worktree, kit neimportat) se vede elipsoidul, ca sondele
## sa nu pice din cauza unui asset.
const HIPPO_GLB := "res://assets/models/serengeti/animals/hippo_back.glb"
## ISTORIC (RUNDELE 1-3 de mai jos, pana la lotul PIELII): spinarea statea pe
## un SLOT de paleta remapat (`HIPPO_SLOT_REMAP`, mai jos), o culoare plata,
## nu o clasa de textura. Lotul PIELII (sept 2026) inlocuieste asta cu clasa
## triplanara `hippo_hide` (palette.gd — aceeasi dala `concrete` ca
## `elephant_hide`, tenta proprie derivata din slotul 4 masurat pe .glb,
## vezi `_build_from_kit`), aplicata cu `apply_object_triplanar_class`
## (obligatoriu pe corp care se misca). `HIPPO_SLOT_REMAP` ramane mai jos ca
## istoric, dar e MORT: un material triplanar suprascrie `material_override`
## pe tot nodul, deci remap-ul de sub el nu se mai vede. Motivul contrastului
## (RUNDA 2) ramane valabil ca REFERINTA: tenta noua a fost calculata sa
## cada pe #67421F (acelasi hex-tinta ca ROCK_DARK folosit atunci), care e in
## aceeasi familie calda-inchisa (V~0.40) ca LOG_DARK (V~0.38) — dar
## verificarea pe CAPTURA la vad, cu increturile triplanare (nu doar culoarea
## plata), a ramas NEFACUTA (interzisa in acest lot, vezi raportul).
##
## Sloturile de atlas ale spinarii, mutate INAINTE de material. Masurat pe
## .glb (arie pe slot, sonda temporara): CORPUL e slotul 4 (ROCK_DARK #67421F,
## 1074 tri, 27,8 m2), iar 23 (TILE_TERRACOTTA, 136 tri, 2,6 m2, y mediu 0,54
## — jos, la bot) e GURA. Pe captura, sub soarele cald, corpul maro iesea
## portocaliu-teracota, exact culoarea drumului de laterit (rgb 190,100,19,
## saturatie 0.90). Brief-ul (§4) cere MARBLE_GREY 29 pe corp si KERB_RED 7 pe
## gura; SAND_SHADOW 2 („praf") nu are slot propriu in GLB, deci nu se pune.
## Prima incercare a mutat invers (23 -> 29, 4 -> 2) pe presupunerea ca
## spinarea e pe 23: corpul a ramas portocaliu — masoara aria, nu ghici.
## HippoHazard nu trece prin WorldProp, deci SLOT_REMAP_BY_MODEL nu-l atinge:
## mutarea se face aici, cu aceeasi unealta (`WorldProp._mesh_with_slots_moved`,
## care duplica mesh-ul, nu scrie in resursa partajata).
##
## De ce PAINTED_METAL 11 (#7692A8, gri-albastrui) si nu MARBLE_GREY 29 cum
## scrie brief-ul §4: sub soarele cald al temei (sun_color 1.0/0.90/0.72) plus
## saturatia 1.18 din post-procesare, orice gri NEUTRU iese crem sau maro.
## Masurat pe aceeasi captura (--eye=-45,3,165 --look=-75,-1.5,165
## --hippo-at=0.12 --hide=Sea, caseta din mijlocul spinarii), corp:
##   29 MARBLE_GREY  #B8B4AC -> (191,166,125) HSV(36,0.34,0.75) crem
##    6 ASPHALT_EDGE #696765 -> (119, 96, 67) HSV(32,0.44,0.47) maro
##   11 PAINTED_METAL #7692A8 -> (127,139,126) HSV(115,0.09,0.55) GRI
## Slotul rece anuleaza caldura soarelui (un slot e o CULOARE, nu o
## eticheta); gri-ul iesit are o urma verde-albastruie, ca hipopotamul ud.
##
## RUNDA 2 (verdict de la volan: „hipopotamii arata ca niste bolovani").
## Masurat pe captura de joc la vad: hipopotam V 0.51, namol 0.53, bolovanii
## de kopje din spate 0.55 — toate trei in acelasi registru, cu un ecart de
## 2-4%. Ochiul desparte o silueta de fundal de la ~15% diferenta de VALOARE,
## deci problema nu era nuanta (toata zona e maro-cald), ci lipsa de contrast.
## PAINTED_METAL iese pe ecran la V 0.67, adica mai DESCHIS decat namolul din
## jur — exact invers decat trebuie. LOG_DARK (#4A3526) iese la V 0.38, cu
## 0.15 sub fundal, si ramane cald (H 25), deci nu vireaza spre crem sub
## soarele temei asa cum face orice gri neutru (vezi masuratoarea de mai sus).
## RUNDA 3 (sept 2026, odata cu mesh-ul nou): assetul e acum pe UN SINGUR slot,
## deci a ramas o singura mutare. Intrarea pentru gura (23 -> KERB_RED) a fost
## SCOASA fiindca nicio fata nu mai e pe 23: pe botul modelului nou rosul se
## citea ca o rana, nu ca piele — masurat la nivelul drumului, bot rgb(147,65,27)
## fata de corp rgb(95,67,45), adica +55% rosu. Motivul lung e in `build_hippo`.
const HIPPO_SLOT_REMAP := {
	Palette.ROCK_DARK: Palette.LOG_DARK,         # corpul: brun-inchis
}

@export_group("Ritm")
@export_range(4.0, 120.0, 0.5) var period: float = 20.0
@export_range(0.0, 1.0, 0.01) var phase: float = 0.0
## Bule + pufnit inainte sa iasa.
@export_range(0.0, 5.0, 0.1) var telegraph: float = 1.0
@export_range(0.1, 3.0, 0.05) var rise_time: float = 0.4
@export_range(0.2, 10.0, 0.1) var hold: float = 2.0
@export_range(0.1, 3.0, 0.05) var sink_time: float = 0.8

@export_group("Forma")
## Cat iese spinarea deasupra apei (m).
@export_range(0.3, 3.0, 0.05) var rise_m: float = 1.2
@export_range(2.0, 8.0, 0.1) var length: float = 4.0
@export_range(1.0, 5.0, 0.1) var width: float = 2.5
## Cota de repaus a varfului spinarii, sub apa (negativ = ingropat).
@export_range(-3.0, 0.0, 0.05) var rest_top: float = -0.3

@export_group("Sunet")
## Pufnitul si valul spinarii care iese, o data pe ciclu, in clipa in care incepe
## URCAREA (dupa bule): bulele se vad, iesirea se si aude. Gol = mut (inspector,
## sabotajul sondei).
@export var surface_sfx: StringName = &"hippo_surface"
@export_range(-40.0, 6.0, 0.5) var surface_db: float = -6.0
## Peste distanta asta de ascultator nu se cere sunetul: trei hipopotami pe ceas
## suna oriunde ar fi jucatorul si n-au voie sa ia pool-ul de langa masina.
@export_range(10.0, 300.0, 5.0) var surface_range_m: float = 90.0

var _rest: Vector3
var _time: float = 0.0
var _announced: bool = false
## Spinarea urca la pasul trecut? Sunetul cere FRONTUL urcarii, nu starea.
var _was_rising: bool = false
var _mesh: MeshInstance3D


func _ready() -> void:
	sync_to_physics = true
	_rest = global_position
	_time = phase * period
	_build()


func _build() -> void:
	# Jumatate de elipsoid (spinarea): varful la y = rest_top fata de origine
	# (in repaus, sub apa), baza la rest_top - H, cu H destul de mare ca
	# ridicata cu rise_m sa nu i se vada fundul.
	var top := rest_top
	var hgt := rise_m - rest_top + 0.3
	var rx := width * 0.5
	var rz := length * 0.5
	var segs := 12
	var rings := 4
	var pts: Array[PackedVector3Array] = []
	for r in rings + 1:
		var ang := float(r) / float(rings) * PI * 0.5 # 0 = varf, PI/2 = baza
		var ring := PackedVector3Array()
		for s in segs:
			var u := float(s) / float(segs) * TAU
			ring.append(Vector3(cos(u) * rx * sin(ang), top - hgt * (1.0 - cos(ang)),
				sin(u) * rz * sin(ang)))
		pts.append(ring)
	var base := pts[rings]
	if not _build_from_kit():
		_build_procedural_mesh(pts, base, segs, rings)
	# Coliziunea: mereu elipsoidul (vezi HIPPO_GLB pentru de ce nu mesh-ul).
	var shape := CollisionShape3D.new()
	var convex := ConvexPolygonShape3D.new()
	var cloud := PackedVector3Array()
	for ring in pts:
		cloud.append_array(ring)
	for s in segs:
		cloud.append(base[s] + Vector3.DOWN * 2.0)
	convex.points = cloud
	shape.shape = convex
	add_child(shape)


## Spinarea procedurala (fara kit): elipsoidul din `pts` + o fusta pana la
## -2 m, ca sa nu se vada fundul cand e sus.
func _build_procedural_mesh(pts: Array[PackedVector3Array], base: PackedVector3Array,
		segs: int, rings: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.32, 0.30, 0.31)
	for r in rings:
		for s in segs:
			var s2 := (s + 1) % segs
			var a := pts[r][s]
			var b := pts[r][s2]
			var c := pts[r + 1][s2]
			var d := pts[r + 1][s]
			st.set_color(col)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)
	for s in segs:
		var s2 := (s + 1) % segs
		var a := base[s]
		var b := base[s2]
		st.set_color(col)
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(b + Vector3.DOWN * 2.0)
		st.add_vertex(a); st.add_vertex(b + Vector3.DOWN * 2.0); st.add_vertex(a + Vector3.DOWN * 2.0)
	st.generate_normals()
	_mesh = MeshInstance3D.new()
	_mesh.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.6
	_mesh.material_override = mat
	add_child(_mesh)


## Spinarea din GLB (doar vizual). Intoarce false daca kitul lipseste.
func _build_from_kit() -> bool:
	if not ResourceLoader.exists(HIPPO_GLB):
		return false
	var ps := load(HIPPO_GLB) as PackedScene
	if ps == null:
		return false
	var model := ps.instantiate() as Node3D
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		model.free()
		return false
	var aabb := Track.model_aabb(model)
	# Varful spinarii la rest_top: modelul are originea la baza, deci coboara
	# cu toata inaltimea lui. Sub albie ramane si cand e sus (2,45 > rise_m),
	# iar surplusul fata de vechea spinare (picioarele, burta) ramane ingropat.
	model.position = Vector3(0.0, rest_top - aabb.end.y, 0.0)
	# Clasa triplanara `hippo_hide` (palette.gd), aplicata IN SPATIUL
	# OBIECTULUI (`apply_object_triplanar_class`), obligatoriu pe corpuri care
	# se misca — spinarea urca/coboara pe ciclu (sliding_hazard.gd foloseste
	# aceeasi mecanica pentru bolovanul care se rostogoleste; proiectia de
	# LUME ar face increturile sa "inoate" pe suprafata odata cu miscarea).
	# Inlocuieste vechiul HIPPO_SLOT_REMAP (slot 4 -> LOG_DARK, o culoare plata
	# de paleta): un material triplanar suprascrie `material_override` pe tot
	# nodul, deci remap-ul de sloturi devine fara efect vizibil sub el.
	Palette.apply_object_triplanar_class(model, "hippo_hide")
	add_child(model)
	_mesh = meshes[0] as MeshInstance3D
	return true


## Inaltimea spinarii fata de repaus, la momentul `t` din ciclu.
func lift_at(t: float) -> float:
	t = fposmod(t, period)
	var t_rise := telegraph
	var t_hold := t_rise + rise_time
	var t_sink := t_hold + hold
	var t_end := t_sink + sink_time
	if t < t_rise:
		return 0.0
	if t < t_hold:
		var k := (t - t_rise) / rise_time
		return rise_m * (1.0 - (1.0 - k) * (1.0 - k)) # iese brusc, se opreste moale
	if t < t_sink:
		return rise_m
	if t < t_end:
		var k := (t - t_sink) / sink_time
		return rise_m * (1.0 - k * k)
	return 0.0


func is_up() -> bool:
	return lift_at(_time) > rise_m * 0.9


## Secunde pana la urmatoarea urcare completa (pentru sonde si AI).
func seconds_to_up() -> float:
	var t := 0.0
	while t < period + 0.1:
		if lift_at(_time + t) > rise_m * 0.95:
			return t
		t += 0.02
	return period


## Secunde pana la un interval de `window` s in care spinarea sta scufundata.
func seconds_to_calm(window: float) -> float:
	var t := 0.0
	while t < period * 2.0:
		var calm := true
		var k := 0.0
		while k < window:
			if lift_at(_time + t + k) > 0.001:
				calm = false
				break
			k += 0.05
		if calm:
			return t
		t += 0.05
	return 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	var cyc := fposmod(_time, period)
	if cyc < telegraph:
		if not _announced:
			_announced = true
			surfacing.emit(self)
	else:
		_announced = false
	var rising := cyc >= telegraph and cyc < telegraph + rise_time
	if rising and not _was_rising:
		# La suprafata apei, deasupra spinarii, nu la origine (care e sub albie):
		# fiecare din cei trei hipopotami se aude din locul lui.
		HazardVoice.play_at(self, surface_sfx, _rest + Vector3.UP * (rest_top + rise_m),
			surface_db, 1.0, 2, surface_range_m)
	_was_rising = rising
	global_transform = Transform3D(Basis.IDENTITY, _rest + Vector3.UP * lift_at(_time))
