extends MultiMeshInstance3D
class_name FlockProp
## Un STOL de piese identice, desenate cu un singur draw call.
##
## Nascut pe POI E (Serengeti): bordura lacului Magadi cere ~150 de flamingi
## la 100-180 m de sosea. Ca noduri `WorldProp` ar fi 150 de instante de scena
## si 150 de corpuri; ca MultiMesh e un desen si zero fizica — exact ce vrea
## un tiv de pasari care nu opreste nimic.
##
## Pozitiile si yaw-urile vin din generator (`gen_decor_ser_e.gd`) ca liste
## paralele, in COORDONATE DE LUME; nodul sta la origine, deci nu e nevoie de
## `top_level` (spre deosebire de turma, care isi muta nodul — vezi
## HerdHazard._make_lot).
##
## Mesh-ul se ia din primul MeshInstance3D al GLB-ului, cu transformul nodului
## COPT in varfuri (un MultiMesh nu stie de ierarhia din care vine mesh-ul), si
## primeste materialul comun de lume, ca orice prop din atlas.

@export var model: PackedScene = null
## Numele nodului MeshInstance3D folosit din GLB (gol = primul gasit, ca inainte).
## Nascut pe trestia Okinawei: `sugar_cane_clump.glb` are trei variante
## (Cane_Clump_A/B/C, 1216/824/1488 tri) iar un MultiMesh poate desena una singura.
@export var mesh_name: String = ""
## Distanta peste care stolul nu se mai randeaza (visibility_range_end, m).
## 0 = nelimitat (comportamentul vechi).
@export var view_m: float = 0.0
## Arbori cu coroana punctata (vezi `_stipple_parts`): pana la ce distanta de
## sosea (m, 3D) exemplarele poarta cardurile; dincolo, masa de departe.
@export var stipple_near_m: float = 70.0
## Date de amprenta pastrate de la nodurile WorldProp coapte in stol
## (tools/bake_okinawa_decor.py): un MultiMesh nu are mesh-uri de masurat, deci
## discurile de contact (x, z, raza, cota bazei) si cercurile de excludere a
## vegetatiei se calculeaza LA COACERE cu aceleasi functii ale pistei si se citesc
## de acolo (`Track._prop_contact_discs`, `_set_decor_veg_exclusions`). Goale =
## comportamentul vechi: niciun alt stol nu produce disc.
@export var contact_discs: PackedVector4Array = PackedVector4Array()
@export var contact_flat: PackedByteArray = PackedByteArray()
@export var veg_circles: PackedVector3Array = PackedVector3Array()
@export var positions: PackedVector3Array = PackedVector3Array()
@export var yaws: PackedFloat32Array = PackedFloat32Array()
## Variatie de scara per instanta, ca stolul sa nu fie o stampila repetata.
@export var scale_min: float = 0.9
@export var scale_max: float = 1.15
@export var seed_value: int = 20260907
## Scalare NEUNIFORMA per instanta (optional). Cand nu e goala, inlocuieste
## `scale_min`/`scale_max`: fiecare element e (x, y, z) in loc de un scalar.
## Nascut pe creasta de granit a POI E — coame de stanca intinse pe verticala
## si turtite orizontal, ca sa citeasca drept creste care urmeaza caderea, nu
## bulgari rotunzi (vezi `tools/gen_decor_ser_e.gd`).
@export var scale3_list: Array[Vector3] = []
## Clasa triplanara de folosit ca material (ex. "granite"), in loc de
## `Palette.world_material()` (atlas plat). Gol = comportament vechi
## (flamingi, crusta): niciun MultiMesh existent nu foloseste asta, deci
## implicitul pastreaza exact aspectul de dinainte.
@export var tri_class: String = ""
## Ruptura pe slot (ca `Palette.split_accents` pe decorul manual): sloturile din
## lista raman pe stolul acesta, cu `tri_class`; restul pleaca intr-un stol-copil
## `<nume>_Accente` cu ACELEASI transformari, pe atlas. Nascut pe tunelul de torii
## (Kyoto): vermilionul ia lacul, kasagi-ul negru si soclul raman pictate. Gol =
## comportament vechi (un singur material pe tot stolul).
@export var split_keep: Array = []
## AO-ul copt in COLOR_0 al modelului, neutralizat partial.
##
## Masurat pe flamingo.glb: COLOR_0 are luminanta mediana 0.760 si minim
## 0.240, iar `vertex_color_use_as_albedo` o inmulteste peste albedo. Slotul
## 31 e roz pal (V=0.94), dar inelul iesea rgb(105,61,60) V=0.41 pe cadrul
## erou, fata de rgb(188,129,131) V=0.74 in referinta: la 100-150 m un
## flamingo e cativa pixeli, deci AO-ul propriu nu se citeste ca volum, doar
## innegreste. Umbra placilor de crusta a fost exclusa prin A/B (cast_shadow
## off pe crusta: V 0.41 -> 0.42, adica nimic).
##
## 1.0 = culorile din GLB neatinse; 0.0 = alb curat. Se aplica DOAR aici,
## deci nu atinge niciun alt prop din atlas.
@export_range(0.0, 1.0) var ao_keep: float = 1.0
## CRUSTA: cand `model` e null si `disc_slot >= 0`, mesh-ul nu vine dintr-un
## GLB ci e o PLACA plata de 12 laturi asezata pe slotul cerut din atlas.
##
## De ce exista: masurata pe referinta, bordura alba de sare a lacului Magadi
## ocupa 20,8 % din sfertul din dreapta-jos al cadrului, iar la noi 0,2 %.
## Fara ea inelul de flamingi sta pe turcoaz si nu se citeste (roz pe alb =
## banda; roz pe apa = zgomot). Terenul nu o poate da — `_lagoon_mix` sapa
## doar inaltimea, nu vopseste — si o textura noua ar fi un material in plus,
## de aceea crusta e geometrie pe un slot care exista deja (22 FOAM_WHITE).
## Placile se suprapun deliberat: 12 laturi x cateva sute = o suprafata, nu
## niste discuri.
@export var disc_slot: int = -1
## Raza placii, in metri (scalata apoi de scale_min/scale_max).
@export var disc_radius: float = 6.0

## FUSTA placii: cati metri coboara o margine verticala sub fata de sus.
##
## De ce exista, si e un verdict de critic orb pe POI D (terase Machu Picchu),
## cuvant cu cuvant: «solul din spatele unui zid e la aceeasi cota cu cel din
## fata. "Terasa" e un decal verde asezat PESTE suprafata plana, nu fata de sus
## a unei trepte umplute.» Avea dreptate, si cauza e chiar mesh-ul de aici:
## `_disc_mesh` face o placa PLATA cu o singura fata. Suprapuse, placile dau o
## suprafata — dar o suprafata n-are grosime, deci prin golurile dintre piesele
## de zid se vedea acelasi teren neatins, si dunga de umbra de sub zid n-avea
## ce s-o arunce: nu exista masa care s-o arunce.
##
## Cu `disc_skirt > 0` placa devine o PRISMA: aceeasi fata de sus, plus o
## centura de fete verticale care coboara `disc_skirt` metri. Suprapuse,
## prismele nu mai dau o foaie ci un BLOC — pamantul retinut de zid.
##
## Implicit 0 (placa plata), ca sa nu schimbe crusta de sare de pe Track14 si
## nici terasele lui POI A, care sunt deja acceptate asa.
@export var disc_skirt: float = 0.0

## Slotul fetelor VERTICALE ale fustei. -1 = acelasi ca fata de sus.
##
## De ce e separat, si e o masuratoare pe captura nu o preferinta: la prima
## incercare fusta a mostenit slotul fetei de sus (12 CACTUS_GREEN, iarba) si
## pe D_r14_frac0.44.png rafturile au iesit cutii verzi de 2,5 m — citeau a
## GARD VIU, nu a pamant retinut. In referinta fata verticala a unei terase nu
## e niciodata iarba: iarba e doar coama, iar fata e pamantul taiat sau zidul.
## Deci fusta isi ia slotul ei, si cel corect e 4 ROCK_DARK (#67421F), pamantul
## brun inchis — care exista deja in atlas, deci costa ZERO materiale.
@export var disc_skirt_slot: int = -1

## TONUL placii, prin vertex color (care inmulteste culoarea slotului): `x` in
## centru, `y` pe margine. (1, 1) = placa neatinsa, ca inainte.
##
## De ce exista: salina Serengeti (FOAM_WHITE) traia din granulatia stratului de
## detaliu, care o intuneca in medie cu ~10% si ii dadea textura. Cu stratul
## stins (decizia dezvoltatorului, 17 nov 2026) placile iesau alb ars — peste
## jumatate din pixeli la plafon. Un ton sub 1 o aduce inapoi sub alb, iar
## marginea mai inchisa decat centrul face ca placile suprapuse sa se citeasca
## ca o crusta cu pete, nu ca o foaie. Zero materiale, zero texturi.
@export var disc_tone: Vector2 = Vector2.ONE

## Reaseaza fiecare instanta pe TERENUL de la rulare, pastrand ofsetul fata de
## cota cu care a fost scrisa in lista.
##
## De ce exista: `positions` sunt literali in .tscn, scrisi de generator pe
## relieful de ATUNCI. Cand terenul se resapa dupa aceea, lista nu afla — si
## piesele raman in aer. Masurat pe Track14 (E_CrustaSare, raportat de la
## volan): 75 din 420 de placi plutesc, cele mai rele la +7,4 m, ca o pojghita
## alba taiata drept peste sosea si peste nisip, prin care trece masina.
##
## ATENTIE la ce face de fapt: pune piesa PE SOL (plus `snap_lift`), nu
## pastreaza ofsetul cu care a fost scrisa. E corect pentru crusta, care e o
## depunere pe teren, si GRESIT pentru orice stol ridicat deliberat (pasari in
## zbor) — acela ar fi tarat la pamant. De aceea e optional si implicit stins.
##
## Implicit STINS: pe restul pistelor listele sunt inca in acord cu terenul,
## iar o mutare tacuta acolo n-ar repara nimic si ar putea strica ceva.
@export var snap_to_ground: bool = false

## Cat de sus fata de teren stau piesele reasezate (metri).
##
## Placa e plata si orizontala, deci coplanara cu terenul ar palpai
## (z-fighting). 6 cm e sub pragul la care ochiul vede un prag de la
## inaltimea camerei si peste zgomotul de interpolare al samplerului.
@export_range(0.0, 1.0, 0.01) var snap_lift: float = 0.06

## FLACARA + HALOUL fals al fiecarei piese (Jodhpur: candelele `diya` si
## `floating_diya`, peste 2000 pe POI C). Cand `halo_enabled`, stolul mai
## deseneaza un MultiMesh de billboard-uri aditive (`LampHalo`, UN material
## comun cu becurile si lampile fortului), cate unul la `halo_offset` in
## spatiul PIESEI (inainte de scara si yaw, deci flacara sta pe fitil la orice
## marime). Miezul alungit e flacara, haloul e lumina ei; dincolo de ~60 m
## ramane doar punctul (shaderul). Implicit STINS: niciun stol existent nu se
## schimba.
@export var halo_enabled: bool = false
@export var halo_offset: Vector3 = Vector3(0, 0.075, 0)
@export var halo_core_m: float = 0.07
@export var halo_radius_m: float = 0.6
@export var halo_stretch: float = 1.8
@export var halo_color: Color = Color(1.0, 0.5, 0.12)
@export var halo_intensity: float = 1.0
@export var halo_flicker: bool = true
## REFLEXIA flacarii in apa, pentru stolurile care plutesc (candelele de pe
## apa fantanii si a lacului Devkund). > 0 = inca un MultiMesh `LampHalo`
## (acelasi material, zero materiale noi) cu cate o pata alungita la baza
## fiecarei piese, la `halo_reflect` din intensitatea haloului. Pata sta la
## `halo_reflect_lift` peste planul piesei (linia apei), nu la oglinda reala
## a flacarii: apa e opaca si scrie adancime, deci o pata sub luciu ar fi
## ascunsa de apa insasi. Miezul alungit pe verticala (`halo_reflect_stretch`)
## citeste ca dara de lumina pe apa calma. 0 (implicit) = nimic nou.
@export_range(0.0, 1.0, 0.01) var halo_reflect: float = 0.0
@export var halo_reflect_lift: float = 0.03
@export var halo_reflect_stretch: float = 4.0


func _ready() -> void:
	if positions.is_empty():
		return
	if model == null and disc_slot < 0:
		return
	# AMANAT, fiindca reasezarea are nevoie de samplerul pistei, iar acela nu
	# exista inca: copiii se pregatesc inaintea parintelui. Vezi _find_sampler.
	# Stolurile fara reasezare n-au nevoie de amanare, dar o fac oricum — un
	# singur drum prin cod e mai usor de tinut corect decat doua.
	_build.call_deferred()


func _build() -> void:
	var stip := _stipple_parts()
	var want := mesh_name
	if not stip.is_empty():
		want = String(stip.get("", ""))
	var mesh: Mesh = _disc_mesh(disc_slot, disc_radius, disc_skirt, disc_skirt_slot, disc_tone) if model == null and disc_slot >= 0 else _mesh_of(model, want)
	if mesh != null and model != null and ao_keep < 1.0:
		mesh = _lift_ao(mesh, ao_keep)
	if mesh == null:
		push_warning("FlockProp: %s nu are mesh" % model.resource_path)
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = positions.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var use_scale3 := scale3_list.size() == positions.size()
	# Reasezarea pe terenul de la rulare. Vezi `snap_to_ground`.
	#
	# PER INSTANTA, nu o deplasare rigida a stolului: masurat pe E_CrustaSare,
	# abaterea merge de la +7,4 m la un capat al lacului la sub 0,5 m la
	# celalalt, deci un reper unic ar lasa jumatate din placi in aer si ar
	# ingropa cealalta jumatate.
	var sampler: Object = _find_sampler() if snap_to_ground else null
	var halo_pts := PackedVector3Array()
	# Transformarile pastrate pentru stolurile-copil ale arborilor punctati: pe
	# randarea headless (sondele) `get_instance_transform` citeste un buffer gol.
	var inst_xf: Array[Transform3D] = []
	var refl_pts := PackedVector3Array()
	for i in positions.size():
		var yaw: float = yaws[i] if i < yaws.size() else 0.0
		# ATENTIE: niciodata scale.x negativ pentru oglindire — Godot culleste
		# instantele MultiMesh cu determinant negativ (compenseaza doar pe
		# noduri). Oglindirea se face din yaw, nu din scara.
		var sc: Vector3
		if use_scale3:
			sc = scale3_list[i]
		else:
			var s := rng.randf_range(scale_min, scale_max)
			sc = Vector3.ONE * s
		var p: Vector3 = positions[i]
		if sampler != null:
			# Cota vine de la teren; ofsetul scris in lista se pastreaza doar
			# cat sa nu produca z-fighting. Crusta e o DEPUNERE pe sol, deci
			# cota ei corecta e chiar solul — nu o cota mostenita dintr-un
			# relief care nu mai exista.
			p.y = sampler.ground_y(p.x, p.z) + snap_lift
		var ixf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(sc), p)
		mm.set_instance_transform(i, ixf)
		if not stip.is_empty():
			inst_xf.append(ixf)
		if halo_enabled:
			halo_pts.append(global_transform * (ixf * halo_offset))
			if halo_reflect > 0.0:
				refl_pts.append(global_transform * (p + Vector3.UP * halo_reflect_lift))
	multimesh = mm
	if halo_enabled:
		LampHalo.build(self, name + "_Halou", halo_pts, halo_color, halo_intensity,
			halo_core_m, halo_radius_m, halo_stretch, halo_flicker, seed_value)
		if halo_reflect > 0.0:
			# Aceeasi samanta => aceleasi faze de palpaire ca flacara de deasupra.
			LampHalo.build(self, name + "_Reflexie", refl_pts, halo_color,
				halo_intensity * halo_reflect, halo_core_m * 0.8,
				halo_radius_m * 0.7, halo_reflect_stretch, halo_flicker, seed_value)
	if view_m > 0.0:
		visibility_range_end = view_m
	if tri_class.begins_with(Palette.ATINT_PREFIX):
		# tenta de atlas partajata (ex. "atint:ok_bloom"): culoarea slotului ramane, inmultita cu tenta
		material_override = Palette.atlas_tint_material(tri_class.trim_prefix(Palette.ATINT_PREFIX))
	elif tri_class.begins_with("class:"):
		# clasa cu UV-uri reale (ex. "class:bark"), pentru stolurile copte din WorldProp
		material_override = Palette.class_material(tri_class.trim_prefix("class:"))
	else:
		material_override = Palette.triplanar_class_material(tri_class.trim_prefix(Palette.TRI_PREFIX)) if tri_class != "" else Palette.world_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not split_keep.is_empty():
		_split_flock(mm)
	if not stip.is_empty():
		_add_stipple(mm, stip, inst_xf)


## ARBORE CU COROANA PUNCTATA (`Palette.CROWN_PREFIX`) intr-un stol. Nascut pe
## Machu Picchu (dec 2026): quenualul are 176 de noduri in DecorManual, dar alte
## ~2.850 de exemplare stau in stoluri (`Pod_*`, `F_Flanc_*`, `E_Coama_*`). Stolul
## lua PRIMUL MeshInstance3D din GLB, deci dupa conversie desena doar tulpina:
## padurea de pe fundul vaii iesea din bete goale.
##
## Daca modelul are in `WorldProp.CLASSES_BY_MODEL` noduri pe prefixele de
## coroana punctata, stolul deseneaza tulpina (nodul care nu e pe niciun prefix,
## pe materialul stolului, ca pana acum) pe TOATE exemplarele si adauga stoluri-
## copil pe aceleasi transformari, alese pe distanta de sosea (`stipple_near_m`):
##   APROAPE  miezul (`core`, el arunca umbra) + cardurile (`leaf`, fara umbra:
##            shaderul le strange oricum in pasa de umbra) — infatisarea arborilor
##            pusi ca nod;
##   DEPARTE  masa de departe (`crown`), opaca si ieftina — infatisarea pe care
##            o alege si padurea in masa pe treapta de LOD departata
##            (`Palette.CROWN_PREFIX`).
## Un MultiMesh n-are LOD pe instanta, deci alegerea se face o data, la
## constructie. Masurat pe Machu Picchu: cu carduri pe toate cele ~2.850 de
## exemplare GPU-ul mergea 0,68 -> 1,17 ms (mediana), 0,50 -> 1,39 la frac 0,10.
## Intoarce {nod: clasa, "": tulpina}, gol pentru orice alt model
## (comportamentul vechi).
func _stipple_parts() -> Dictionary:
	if model == null or mesh_name != "" or model.resource_path == "":
		return {}
	var classes: Dictionary = WorldProp.CLASSES_BY_MODEL.get(
		model.resource_path.get_file().get_basename(), {})
	var out := {}
	var trunk := ""
	for part: String in classes:
		var cls := String(classes[part])
		if cls == Palette.CORE_PREFIX or cls == Palette.LEAF_PREFIX or cls == Palette.CROWN_PREFIX:
			out[part] = cls
		elif Palette.stipple_material(cls) == null and trunk == "":
			trunk = part
	if out.is_empty():
		return {}
	out[""] = trunk
	return out


func _add_stipple(mm: MultiMesh, stip: Dictionary, inst_xf: Array[Transform3D]) -> void:
	var near: Array[Transform3D] = []
	var far: Array[Transform3D] = []
	var sampler: Object = _find_sampler()
	for xf in inst_xf:
		var d: float = sampler.road_distance(global_transform * xf.origin) if sampler != null and sampler.has_method("road_distance") else 0.0
		if d <= stipple_near_m:
			near.append(xf)
		else:
			far.append(xf)
	for part: String in stip:
		if part == "":
			continue
		var cls := String(stip[part])
		var xfs := far if cls == Palette.CROWN_PREFIX else near
		if xfs.is_empty():
			continue
		var pm := _mesh_of(model, part)
		if pm == null:
			continue
		var mm2 := MultiMesh.new()
		mm2.transform_format = mm.transform_format
		mm2.instance_count = xfs.size()
		for i in xfs.size():
			mm2.set_instance_transform(i, xfs[i])
		mm2.mesh = pm
		var child := MultiMeshInstance3D.new()
		child.name = String(name) + "_" + part
		child.multimesh = mm2
		child.material_override = Palette.stipple_material(cls)
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if cls == Palette.LEAF_PREFIX else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cls == Palette.CORE_PREFIX:
			Palette.shade_core(child)
		if view_m > 0.0:
			child.visibility_range_end = view_m
		add_child(child)


## Vezi `split_keep`. Transformarile se copiaza instanta cu instanta, deci
## stolul-copil sta exact peste piesele stolului parinte. NU `duplicate()` si nu
## `buffer`: pe randarea headless (sondele) bufferul citit e gol si Godot refuza
## scrierea; stolurile rupte au zeci de piese, nu mii.
func _split_flock(mm: MultiMesh) -> void:
	var tmp := MeshInstance3D.new()
	tmp.name = "Split"
	tmp.mesh = mm.mesh
	if Palette.split_accents(tmp, split_keep):
		var acc := tmp.get_node(NodePath("Split" + Palette.ACCENT_SUFFIX)) as MeshInstance3D
		var mm2 := MultiMesh.new()
		mm2.transform_format = mm.transform_format
		mm2.instance_count = mm.instance_count
		for i in mm.instance_count:
			mm2.set_instance_transform(i, mm.get_instance_transform(i))
		mm2.mesh = acc.mesh
		mm.mesh = tmp.mesh
		var child := MultiMeshInstance3D.new()
		child.name = String(name) + Palette.ACCENT_SUFFIX
		child.multimesh = mm2
		child.material_override = Palette.world_material()
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(child)
	tmp.free()


## Samplerul pistei din care vine cota terenului, urcand in ierarhie.
##
## Nodul de stol sta sub `DecorManual` in scena pistei, deci pista e un
## stramos, si `Track` isi expune samplerul ca `_sampler`.
##
## [b]De ce NU se poate citi din `_ready`.[/b] In Godot copiii se pregatesc
## INAINTEA parintelui, iar pista isi construieste samplerul in propriul
## `_ready` (track.gd, `rebuild`). Deci la `_ready`-ul stolului `_sampler` e
## inca null si reasezarea nu ruleaza deloc — tacut, fiindca lipsa lui arata
## la fel ca "pista n-are sampler". Masurat: cu reasezarea pornita, 72 din 420
## de placi ramaneau in aer, la fel ca inainte.
##
## De aceea apelul e amanat cu `call_deferred` (acelasi tipar ca
## `flamingo_flock.gd` si `path_mover.gd`, ambele din acelasi motiv).
func _find_sampler() -> Object:
	var cur: Node = get_parent()
	while cur != null:
		if cur is Track:
			var s: Variant = cur.get("_sampler")
			if s != null:
				return s as Object
			push_warning("FlockProp %s: pista nu are sampler; nu reasez" % name)
			return null
		cur = cur.get_parent()
	push_warning("FlockProp %s: nu gasesc pista; nu reasez" % name)
	return null


## Cache pe (GLB, nume de nod): sute de stoluri copte din acelasi GLB (tools/
## bake_okinawa_decor.py) ar instantia modelul de sute de ori. Rezultatul e
## imutabil (ao_keep lucreaza pe o copie).
static var _mesh_cache: Dictionary = {}


static func _mesh_of(ps: PackedScene, want: String = "") -> Mesh:
	var key := ps.resource_path + "|" + want
	if ps.resource_path != "" and _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := _mesh_of_uncached(ps, want)
	if ps.resource_path != "" and m != null:
		_mesh_cache[key] = m
	return m


static func _mesh_of_uncached(ps: PackedScene, want: String = "") -> Mesh:
	var root := ps.instantiate()
	var found: MeshInstance3D = null
	var stack: Array[Node] = [root]
	while not stack.is_empty() and found == null:
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and (want == "" or n.name == want):
			found = n as MeshInstance3D
	var mesh: Mesh = null
	if found != null and found.mesh != null:
		var xf := Transform3D.IDENTITY
		var cur: Node = found
		while cur != null and cur != root:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		if xf.is_equal_approx(Transform3D.IDENTITY):
			mesh = found.mesh
		else:
			var out: ArrayMesh = null
			for si in found.mesh.get_surface_count():
				var st := SurfaceTool.new()
				st.append_from(found.mesh, si, xf)
				out = st.commit(out)
			mesh = out
	root.free()
	return mesh


## Placa plata de crusta: 12 laturi, un singur triunghi-evantai, toate
## varfurile pe UV-ul slotului cerut. Normala in sus, deci primeste soarele
## plin — crusta de sare din referinta e cea mai LUMINOASA suprafata din cadru,
## nu doar cea mai putin saturata.
static func _disc_mesh(slot: int, radius: float, skirt: float = 0.0,
		skirt_slot: int = -1, tone: Vector2 = Vector2.ONE) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := Palette.uv(slot)
	var segs := 12
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		# ORDINEA VARFURILOR conteaza: cu fata in sus, Godot deseneaza doar
		# triunghiurile parcurse invers acelor de ceas privite dinspre +Y.
		# Scrise ca (centru, a1, a0) placile erau BACK-FACING si crusta nu se
		# randa deloc — masurat cu slotul 30 (portocaliu de lava) pe cadrul
		# hero: zero pixeli, si la +3 m deasupra terenului. Nimic nu semnala
		# defectul: nodul exista, MultiMesh-ul avea 241 de instante, sondele
		# de mesh-uri sunt oarbe la MultiMesh.
		for v in [Vector3.ZERO,
				Vector3(cos(a0) * radius, 0.0, sin(a0) * radius),
				Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)]:
			st.set_uv(uv)
			st.set_normal(Vector3.UP)
			var t := tone.x if v == Vector3.ZERO else tone.y
			st.set_color(Color(t, t, t))
			st.add_vertex(v)
	# FUSTA: centura de fete verticale care coboara de la marginea fetei de sus.
	# Fara ea placa e o foaie fara grosime si terasa citeste ca un decal (vezi
	# `disc_skirt`). Cu ea, placile suprapuse dau un bloc de pamant.
	#
	# Fetele laterale se INTUNECA prin vertex color (0,62), din doua motive:
	# una, o fata verticala care primeste aceeasi lumina ca fata orizontala de
	# deasupra ei nu se citeste ca o muchie, si atunci blocul redevine o pata;
	# doua, `set_color` doar INMULTESTE (memoria `surfacetool-clamp-vertex-color`),
	# deci intunecarea e singurul sens disponibil — noroc ca e chiar cel cerut.
	if skirt > 0.0:
		var jos := -skirt
		var uv_s := Palette.uv(skirt_slot) if skirt_slot >= 0 else uv
		var umbra := Color(0.78, 0.78, 0.78)
		for i in segs:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			var c0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
			var c1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
			var b0 := Vector3(c0.x, jos, c0.z)
			var b1 := Vector3(c1.x, jos, c1.z)
			# Normala fetei: spre exterior, pe orizontala.
			var nrm := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
			# Aceeasi ordine ca fata de sus — invers acelor de ceas privind
			# dinspre exterior — altfel centura iese back-facing si nu se
			# deseneaza deloc (exact capcana notata mai sus pentru fata de sus).
			for v in [c0, b0, b1, c0, b1, c1]:
				st.set_uv(uv_s)
				st.set_normal(nrm)
				st.set_color(umbra)
				st.add_vertex(v)
	return st.commit()


## Ridica AO-ul copt spre alb: fiecare canal se muta cu (1 - keep) catre 1.
## Pe mesh, nu pe material, fiindca materialul e cel comun de lume (o singura
## instanta pentru toata pista) — nu poate purta o corectie de model.
static func _lift_ao(src: Mesh, keep: float) -> Mesh:
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var raw: Variant = arr[Mesh.ARRAY_COLOR]
		var cols := PackedColorArray()
		if raw is PackedColorArray:
			cols = raw
		if cols.size() != verts.size():
			cols = PackedColorArray()
			cols.resize(verts.size())
			cols.fill(Color.WHITE)
		for i in cols.size():
			var c := cols[i]
			cols[i] = Color(
				1.0 - (1.0 - c.r) * keep,
				1.0 - (1.0 - c.g) * keep,
				1.0 - (1.0 - c.b) * keep,
				c.a)
		arr[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out
