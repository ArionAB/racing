extends RefCounted
## Registru de vegetatie MICA si de pietre FANTOMA pe care masina le strabate
## (feel_checklist: soft-hazards). Doua feluri, aceeasi grila:
##
##   * TUFE — tufe, ferigi, salvie, flori, smocuri: tot ce n-are coliziune si
##     pe care inainte treceai ca printr-o fantoma. Masina primeste frunze si o
##     franare usoara (`Car.bush_drag`).
##   * TEREN ASPRU — pietrele mici lasate fantoma INTENTIONAT langa asfalt
##     (track_decor.gd, banda "mid": solide, se adunau pe linia de reintrare si
##     masina nu mai iesea — ProbeReentry). Nu se fac solide; se simt: zguduituri
##     in suspensie, aschii si praf, o franare mai mica decat in tufa
##     (`Car.rough_drag`, `Car.ROUGH_NOISE_M`). Ce simte un sofer cand trece cu
##     rotile peste grohotis, nu un zid.
##
## DE UNDE IA POZITIILE. Decorul pistelor nu e noduri: generatoarele il coc in
## MultiMeshInstance3D-uri pe celule (TrackDecorBatch), numite dupa mesh-ul
## sursa (`Bush_A_0_-`, `Euphorbia_3_1`, `Kit_S2_-1_4`...). Registrul cauta
## chunk-urile al caror nume e de tufa sau de piatra mica, citeste transformarile
## instantelor O DATA (la prima intrebare dintr-o cursa) si le pune intr-o grila
## de 6 m. Nimic nu se schimba in generatoare si nici in decor.
##
## CE E DEJA SOLID NU INTRA. Acelasi mesh poate fi solid intr-un loc si fantoma
## in altul (stanca a doua dintr-un pachet ramane fantoma, prima are corp; un
## ienupar are trunchi). Registrul nu stie din chunk care e care, asa ca intreaba
## fizica: prima data cand o masina ATINGE o intrare, ea e verificata cu o sfera
## mica deasupra bazei (`solid_at`); daca acolo e un corp static, intrarea e
## marcata solida si nu mai conteaza. O singura interogare per intrare, doar pe
## intrarile prin care trece cineva — fara cost la incarcare si fara rafala de
## interogari cand sase masini pleaca de pe grila prin aceeasi celula.
##
## CE NU INTRA, cu buna stiinta: iarba densa (`Grass*` din TrackGrass — mii de
## fire pe metru, ar fi un nor continuu), copacii si stancile mari (au coliziune
## proprie), piatra in sens de constructie (`*_Stone` de la Angkor e pavaj si
## statui, nu grohotis — de aceea lista de pietre e explicita, nu "stone").
##
## HEADLESS: serverul de randare fara fereastra intoarce transformari ZERO
## pentru orice instanta de MultiMesh (memoria multimesh-masuratoare-moarta).
## Cand toate pozitiile citite sunt zero, chunk-ul e sarit, deci in `--headless`
## registrul ramane gol si nicio sonda de cursa nu e influentata. Pentru sonde,
## `add_bush` / `add_rock` pun intrari direct.

const CELL_M: float = 6.0
const NAME_RE: String = "(?i)bush|shrub|scrub|sage|brush|fern|hibiscus|caper|ginestra|cane|tuft|broadleaf|karikomi|jneapan|euphorbia|beach_grass|bujor|flower|prickly|tussock|bromeliad|leaf_pile|vine_row|bougainvillea|^fan_|rosette|flori|afin|yucca|jnace|jnscoarta"
## Pietre mici lasate fantoma: kitul de stanci S, clusterele, coralul, grohotisul,
## moloz, pietris. Explicit, ca sa nu prinda pavajul si statuile (`*_Stone`).
const ROCK_RE: String = "(?i)^(kit_s|canyon_s|cluster_s|coral_rock|gneiss_block|talus_scree|scoria|pebbles|moss_boulder|rubble_|scree_|kopje_boulder|driftwood|coral_pebbles|iceshards|rock(_-?[0-9]|$))"
## Latura tufei = jumatate din cutia mesh-ului, cu un factor: cutia include
## frunzele rare de la margine.
const RADIUS_FRACTION: float = 0.7
const RADIUS_MIN: float = 0.35
const RADIUS_MAX: float = 1.6
## Cat de lat e „corpul" care atinge tufa: o masina trece cu rotile la ~0.9 m
## de axa, deci contactul incepe la raza tufei + asta.
const CAR_REACH_M: float = 0.7
## Inaltimea la care o piatra conteaza intreg: un pietris de 20 cm zdrangane
## putin, un bolovan de 90 cm zguduie de tot. Sub ROUGH_MIN_K nu coboara.
const ROUGH_FULL_H: float = 0.9
const ROUGH_MIN_K: float = 0.3
## Sfera care intreaba fizica daca intrarea e deja solida: ridicata deasupra
## bazei, ca sa nu atinga solul pe o panta obisnuita.
const SOLID_PROBE_LIFT: float = 0.6
const SOLID_PROBE_R: float = 0.25
## O intrare: x, y, z, raza, inaltime, stare (0 = neverificata, 1 = moale,
## -1 = sta pe un corp static).
const STRIDE: int = 6

## root.get_instance_id() -> {cells, count, rough, rough_count, scanned}
static var _cache: Dictionary = {}
static var _regex: RegEx = null
static var _rock_regex: RegEx = null
static var _probe_shape: SphereShape3D = null


static func _entry(root: Node3D) -> Dictionary:
	var id := root.get_instance_id()
	if not _cache.has(id):
		# Curata intrarile radacinilor disparute (alta pista, alta cursa).
		for k: int in _cache.keys():
			if not is_instance_id_valid(k):
				_cache.erase(k)
		_cache[id] = {"cells": {}, "count": 0, "rough": {}, "rough_count": 0,
			"scanned": false}
	return _cache[id]


static func count(root: Node3D) -> int:
	return int(_entry(root)["count"]) if root != null else 0


static func rough_count(root: Node3D) -> int:
	return int(_entry(root)["rough_count"]) if root != null else 0


static func is_scanned(root: Node3D) -> bool:
	return root != null and bool(_entry(root)["scanned"])


static func clear(root: Node3D) -> void:
	_cache.erase(root.get_instance_id())


static func _put(e: Dictionary, key: String, pos: Vector3, radius: float, height: float) -> void:
	var cell := Vector2i(floori(pos.x / CELL_M), floori(pos.z / CELL_M))
	var cells: Dictionary = e[key]
	var arr: PackedFloat32Array = cells.get(cell, PackedFloat32Array())
	arr.append_array(PackedFloat32Array([pos.x, pos.y, pos.z, radius, height, 0.0]))
	cells[cell] = arr


## Pune o tufa direct (sonde, decor facut de mana in cod).
static func add_bush(root: Node3D, pos: Vector3, radius: float = 1.0, height: float = 1.2) -> void:
	var e := _entry(root)
	_put(e, "cells", pos, radius, height)
	e["count"] = int(e["count"]) + 1


## Pune o piatra fantoma direct (sonde).
static func add_rock(root: Node3D, pos: Vector3, radius: float = 0.8, height: float = 0.7) -> void:
	var e := _entry(root)
	_put(e, "rough", pos, radius, height)
	e["rough_count"] = int(e["rough_count"]) + 1


## Citeste chunk-urile de tufe si de pietre din subarborele `root`. O singura
## data pe radacina (`force` o repeta). Intoarce cate intrari a gasit (ambele feluri).
static func scan(root: Node3D, force: bool = false) -> int:
	var e := _entry(root)
	if bool(e["scanned"]) and not force:
		return int(e["count"]) + int(e["rough_count"])
	e["scanned"] = true
	_walk(root, root)
	return int(e["count"]) + int(e["rough_count"])


## Numele unui chunk e de tufa? (vezi antetul: iarba densa nu, smocurile da.)
static func is_bush_name(nm: String) -> bool:
	if _regex == null:
		_regex = RegEx.create_from_string(NAME_RE)
	var low := nm.to_lower()
	if low.begins_with("grass") and not low.contains("tuft"):
		return false
	return _regex.search(nm) != null


## Numele unui chunk e de piatra mica (teren aspru)?
static func is_rock_name(nm: String) -> bool:
	if _rock_regex == null:
		_rock_regex = RegEx.create_from_string(ROCK_RE)
	return _rock_regex.search(nm) != null


static func _walk(root: Node3D, n: Node) -> void:
	if n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var nm := String(mmi.name)
		if is_bush_name(nm):
			_read_chunk(root, mmi, false)
		elif is_rock_name(nm):
			_read_chunk(root, mmi, true)
		return
	for c in n.get_children():
		_walk(root, c)


static func _read_chunk(root: Node3D, mmi: MultiMeshInstance3D, rock: bool) -> void:
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null or mm.instance_count <= 0:
		return
	var box := mm.mesh.get_aabb()
	var n := mm.instance_count
	# Masuratoare moarta (vezi antetul): primele pozitii toate zero.
	var live := false
	for i in mini(n, 4):
		if mm.get_instance_transform(i).origin != Vector3.ZERO:
			live = true
			break
	if not live:
		return
	var g := mmi.global_transform
	var gs := g.basis.get_scale()
	for i in n:
		var xf := mm.get_instance_transform(i)
		var s := xf.basis.get_scale() * gs
		var r := clampf(0.5 * maxf(box.size.x * s.x, box.size.z * s.z) * RADIUS_FRACTION,
			RADIUS_MIN, RADIUS_MAX)
		var h := maxf(box.end.y * s.y, 0.2 if rock else 0.3)
		if rock:
			add_rock(root, g * xf.origin, r, h)
		else:
			add_bush(root, g * xf.origin, r, h)


## E deja un corp static la intrarea asta (trunchi, hull de stanca, zid)? Doar
## StaticBody3D care nu se misca: masinile si piesele lovibile sunt RigidBody,
## hazardele mobile sunt AnimatableBody3D — niciunul nu face dintr-o tufa un zid.
static func solid_at(space: PhysicsDirectSpaceState3D, base: Vector3) -> bool:
	if space == null:
		return false
	if _probe_shape == null:
		_probe_shape = SphereShape3D.new()
		_probe_shape.radius = SOLID_PROBE_R
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe_shape
	q.transform = Transform3D(Basis.IDENTITY, base + Vector3.UP * SOLID_PROBE_LIFT)
	q.collide_with_areas = false
	for hit: Dictionary in space.intersect_shape(q, 8):
		var c: Object = hit.get("collider")
		if c is StaticBody3D and not c is AnimatableBody3D:
			return true
	return false


## Verifica TOATE intrarile deodata (unelte de masurat; jocul verifica lenes, in
## `_deepest`). Intoarce cate au iesit solide.
static func settle_all(root: Node3D, space: PhysicsDirectSpaceState3D) -> int:
	var e := _entry(root)
	var solid := 0
	for key: String in ["cells", "rough"]:
		var cells: Dictionary = e[key]
		for cell: Vector2i in cells.keys():
			var arr: PackedFloat32Array = cells[cell]
			var i := 0
			while i < arr.size():
				if arr[i + 5] == 0.0:
					solid += _resolve(e, key, arr, i, space)
				i += STRIDE
			cells[cell] = arr
	return solid


## Hotaraste starea intrarii de la `i` (scrie in `arr`, apelantul il pune inapoi).
## Intoarce 1 daca a iesit solida.
static func _resolve(e: Dictionary, key: String, arr: PackedFloat32Array, i: int,
		space: PhysicsDirectSpaceState3D) -> int:
	if solid_at(space, Vector3(arr[i], arr[i + 1], arr[i + 2])):
		arr[i + 5] = -1.0
		var ck := "count" if key == "cells" else "rough_count"
		e[ck] = int(e[ck]) - 1
		return 1
	arr[i + 5] = 1.0
	return 0


## Cea mai adanca intrare din `key` la `pos`: 0 = in afara, 1 = in centru.
## Doar intrarile cu baza la inaltimea punctului (nu una de pe un deal vecin).
static func _deepest(e: Dictionary, key: String, pos: Vector3, reach_pad: float,
		space: PhysicsDirectSpaceState3D, rock: bool) -> float:
	var cells: Dictionary = e[key]
	var cx := floori(pos.x / CELL_M)
	var cz := floori(pos.z / CELL_M)
	var best := 0.0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell := Vector2i(cx + dx, cz + dz)
			if not cells.has(cell):
				continue
			var arr: PackedFloat32Array = cells[cell]
			var i := 0
			while i < arr.size():
				var ex := pos.x - arr[i]
				var ez := pos.z - arr[i + 2]
				var reach: float = arr[i + 3] + reach_pad
				if arr[i + 5] >= 0.0 and ex * ex + ez * ez < reach * reach:
					var dy := pos.y - arr[i + 1]
					if dy > -0.6 and dy < arr[i + 4] + 0.3:
						if arr[i + 5] == 0.0 and space != null:
							# Prima atingere: intreaba fizica o data, tine minte.
							_resolve(e, key, arr, i, space)
							cells[cell] = arr
						if arr[i + 5] >= 0.0:
							var d := 1.0 - sqrt(ex * ex + ez * ez) / reach
							if rock:
								d *= clampf(arr[i + 4] / ROUGH_FULL_H, ROUGH_MIN_K, 1.0)
							best = maxf(best, d)
				i += STRIDE
	return best


## Cat de adanc e `pos` intr-o tufa: 0 = in afara, 1 = in centrul ei.
static func depth_at(root: Node3D, pos: Vector3,
		space: PhysicsDirectSpaceState3D = null) -> float:
	var e := _entry(root)
	if int(e["count"]) <= 0:
		return 0.0
	return _deepest(e, "cells", pos, CAR_REACH_M, space, false)


## Cat de aspru e terenul la `pos` (0..1): adancimea in piatra, scalata cu
## inaltimea ei. `reach_pad` = cat de lat e ce atinge piatra (corpul masinii
## CAR_REACH_M, o roata mult mai putin).
static func rough_at(root: Node3D, pos: Vector3,
		space: PhysicsDirectSpaceState3D = null, reach_pad: float = CAR_REACH_M) -> float:
	var e := _entry(root)
	if int(e["rough_count"]) <= 0:
		return 0.0
	return _deepest(e, "rough", pos, reach_pad, space, true)
