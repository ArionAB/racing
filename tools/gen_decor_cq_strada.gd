extends "res://tools/gen_decor_chongqing_ad.gd"
## Generator de decor MANUAL pentru Chongqing: STRADA — randul continuu de
## pravalii de-a lungul soselei, un al doilea rand in spatele lui si felinarele
## de pe trotuar. Iese sub `DecorManual/9) Strada`.
##
## DE CE EXISTA (dec 2026, cererea dezvoltatorului, cu o ilustratie de
## referinta: „unele parti par goale"). POI-urile A-G au fost decorate fiecare
## pe zona lui, dar intre ele, si pe platourile de la cota drumului, camera
## vedea campii de beton gri pana la ceata (capturile de la 0.02, 0.46, 0.60,
## 0.90). In referinta soseaua e marginita CONTINUU de case cu vitrine aprinse.
##
## Nu calca regula frustumului (brief §2.0): pravaliile au 2-3 niveluri, adica
## exact „peretii de coridor" ceruti langa drum; nimic peste 4 etaje.
##
## Cum alege locurile — nimic din ochi, totul masurat pe pista incarcata:
##   - merge pe bucla in pasi de LATIMEA casei, pe ambele parti;
##   - casa sta la `SIDEWALK` m de marginea asfaltului, cu fatada spre drum
##     (unghiul fatadei e MASURAT per model, `_facade_yaw` din _ad);
##   - terenul sub toata amprenta (raza in TerrainBody) trebuie sa fie la
##     cota drumului (`STREET_DOWN`..`STREET_UP`) si plat (`STREET_SPREAD`) —
##     asa raman pe dinafara singure cornisa D, spirala F, chei sub apa;
##   - colturile amprentei stau la cel putin `LANE_CLEAR` m de marginea
##     ORICAREI benzi (bucla + scurtaturi) aflate la cota apropiata, si la
##     `RAIL_CLEAR` m de cablul telecabinei si de calea monorailului;
##   - amprenta nu intra in cutia niciunui obiect deja asezat (DecorManual,
##     hazardele) si nici in casele puse de rularea asta.
##
## Rulare (ca SCENA, FARA coacere — altfel DecorManual e deja MultiMesh si
## cutiile pieselor nu se mai pot citi):
##   godot --headless --fixed-fps 60 --path . res://tools/GenDecorCqStrada.tscn -- --no-manual-batch
##
## Iesirea se lipeste in Track12.tscn la coada lui DecorManual. Reluare: sterge
## intai sectiunea `9) Strada` din scena, altfel casele vechi devin obstacole
## pentru cele noi si nu mai iese nimic.

const SECTION := "9) Strada"

## Trotuarul: de la marginea asfaltului pana la fatada (m).
const SIDEWALK := 3.0
## Cat de jos / sus fata de cota drumului poate sta terenul sub casa (m).
const STREET_DOWN := 1.6
const STREET_UP := 1.4
## Diferenta maxima de teren sub amprenta (m).
const STREET_SPREAD := 1.6
## Distanta minima de la orice colt al casei la marginea oricarei benzi (m).
const LANE_CLEAR := 2.5
## Benzile de mai sus/jos de atat nu conteaza (pod, etaj de spirala).
const LANE_DY := 9.0
## Distanta minima fata de calea monorailului si de cablul telecabinei (m).
const RAIL_CLEAR := 6.0
## Rostul dintre doua case lipite si, din cand in cand, o ulita.
const JOINT := 0.3
const ALLEY := 4.5
## Pasul de cautare cand un loc e respins (m).
const SEARCH_STEP := 2.0
## Cat se ingroapa baza sub cel mai jos colt (m), ca nimic sa nu pluteasca.
const SINK := 0.25
## Al doilea rand: cat de departe in spatele primului (spate la spate, cu o
## ulita intre ele).
const BACK_GAP := 3.0
## Felinarele: pasul pe trotuar si distanta de la marginea asfaltului.
const LAMP_STEP := 24.0
const LAMP_EDGE := 1.5

const SHOPS := ["chongqing/buildings/shophouse_a",
	"chongqing/buildings/shophouse_b", "chongqing/buildings/shophouse_c"]
const LAMPS := ["chongqing/props/lamp_lantern_b", "chongqing/props/lamp_lantern_c"]

## Cutiile obiectelor existente, in plan: [Rect2 in XZ, y_min, y_max].
var _boxes: Array = []
## Amprentele caselor puse de rularea asta (poligoane XZ).
var _placed: Array[PackedVector2Array] = []
## Puncte pe caile hazardelor de traseu (monorail, telecabina).
var _rails: PackedVector3Array = PackedVector3Array()
## Amprenta locala per model: [centru XZ, latime (de-a lungul fatadei), adancime].
var _foot_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()
## Cine a blocat cele mai multe locuri (diagnostic, tiparit la final).
var _blockers: Dictionary = {}
var _stats := {"front": 0, "back": 0, "lamp": 0, "rej_ground": 0,
	"rej_lane": 0, "rej_box": 0, "rej_rail": 0}


func _emit_all() -> void:
	_rng.seed = 20261211
	_collect_boxes()
	_collect_rails()
	_open_section(SECTION)
	for side: float in [-1.0, 1.0]:
		_street_row(side)
	for side: float in [-1.0, 1.0]:
		_street_lamps(side)
	_lower_town()
	print("; strada: %s" % str(_stats))
	var keys := _blockers.keys()
	keys.sort_custom(func(a, b): return _blockers[a] > _blockers[b])
	for k in keys.slice(0, 25):
		print(";   blocat de %s: %d" % [k, _blockers[k]])
	print("; asezate %d piese" % _n)
	# Umplutura iese ca o lista pentru `CityFill.explicit_xforms` (13 numere pe
	# casa: indicele modelului in SHOPS, coloanele bazei, originea).
	var nums := PackedStringArray()
	for v in _fill:
		nums.append("%.3f" % v)
	print("; FILL %d case" % (_fill.size() / 13))
	print("FILL_XFORMS = PackedFloat32Array(%s)" % ", ".join(nums))


# ------------------------------------------------------------------ orasul de jos

## ORASUL DE JOS (umplutura). Ce ramane gol dupa strada nu e la cota drumului:
## e terenul de sub cornisa B/D, de sub spirala F si din interiorul buclei, pe
## care camera il vede IN JOS (brief §2.0: „tot ce e impresionant sta sub
## jucator"). Aici masina nu ajunge, deci casele n-au corp si se deseneaza ca
## MultiMesh feliat (`CityFill`, explicit_xforms) — fara noduri, fara coacere.
##
## Reguli: teren uscat si plat sub amprenta; la cel putin FILL_CLEAR m de
## marginea oricarei benzi — sau doar BELOW_CLEAR daca terenul e cu macar
## BELOW_DROP m SUB banda de acolo (casa de sub cornisa, nu de langa drum);
## niciodata mai SUS de UP_MAX fata de o banda apropiata (n-ar trebui sa
## astupe soseaua); fara suprapunere cu nimic deja asezat. Fiecare casa se
## intoarce cu fatada spre cel mai apropiat punct al buclei, ca de pe drum sa
## se vada vitrinele aprinse, nu spatele.
const FILL_STEP := 11.0
const FILL_JITTER := 2.0
const FILL_CLEAR := 13.0
const BELOW_CLEAR := 4.0
const BELOW_DROP := 6.0
const UP_MAX := 3.0
const FILL_REACH := 170.0
const FILL_MAX := 420
const FILL_SPREAD := 2.2

var _fill: PackedFloat32Array = PackedFloat32Array()


func _lower_town() -> void:
	var r0 := _track.routes[0]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q: Vector3 in r0.baked:
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.z))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.z))
	lo -= Vector2(FILL_REACH, FILL_REACH)
	hi += Vector2(FILL_REACH, FILL_REACH)
	var cands: Array = []
	var x := lo.x
	while x <= hi.x:
		var z := lo.y
		while z <= hi.y:
			cands.append(Vector2(x + _rng.randf_range(-FILL_JITTER, FILL_JITTER),
				z + _rng.randf_range(-FILL_JITTER, FILL_JITTER)))
			z += FILL_STEP
		x += FILL_STEP
	# Cele mai apropiate de drum intai: daca se atinge plafonul, raman casele
	# care chiar se vad.
	var keyed: Array = []
	for c: Vector2 in cands:
		var nr := _nearest_lane(c)
		if nr[0] > FILL_REACH:
			continue
		keyed.append([nr[0], c])
	keyed.sort_custom(func(a, b): return a[0] < b[0])
	for kc: Array in keyed:
		if _fill.size() / 13 >= FILL_MAX:
			break
		_try_fill(kc[1])
	_stats["fill"] = _fill.size() / 13


## [distanta XZ pana la cea mai apropiata axa de banda, punctul ei, semilatimea].
func _nearest_lane(c: Vector2) -> Array:
	var best := INF
	var bp := Vector3.ZERO
	var bhw := 7.0
	for r: TrackRoute in _track.routes:
		for j in range(0, r.count(), 2):
			var q: Vector3 = r.baked[j]
			var d := Vector2(q.x - c.x, q.z - c.y).length()
			if d < best:
				best = d
				bp = q
				bhw = _route_half_width(r, j)
	return [best, bp, bhw]


func _try_fill(c: Vector2) -> void:
	var model: String = SHOPS[_rng.randi() % SHOPS.size()]
	var nr := _nearest_lane(c)
	var road: Vector3 = nr[1]
	var to := Vector2(road.x - c.x, road.z - c.y).normalized()
	# +PI: vitrina e pe -Z (vezi `_face_road`).
	var yaw := atan2(to.x, to.y) + PI + deg_to_rad(_rng.randf_range(-8.0, 8.0))
	var b := Basis(Vector3.UP, yaw - _facade_yaw(model))
	var foot: Array = _footprint(model)
	var c_local: Vector2 = foot[0]
	var c_world := b * Vector3(c_local.x, 0.0, c_local.y)
	var origin := Vector3(c.x - c_world.x, road.y, c.y - c_world.z)
	var poly := _world_poly(model, origin, b)
	var g_lo := INF
	var g_hi := -INF
	for p: Vector2 in _samples(poly):
		var g := _ground(p.x, p.y, road.y + 20.0)
		g_lo = minf(g_lo, g)
		g_hi = maxf(g_hi, g)
	if g_hi - g_lo > FILL_SPREAD or g_lo < _sea_y() + 1.0:
		_stats["fill_rej_ground"] = int(_stats.get("fill_rej_ground", 0)) + 1
		return
	# Fata de FIECARE banda din apropiere, nu doar de cea mai apropiata: pe
	# spirala doua etaje trec prin acelasi loc la cote diferite.
	for r: TrackRoute in _track.routes:
		for j in range(0, r.count(), 2):
			var q: Vector3 = r.baked[j]
			var hw := _route_half_width(r, j)
			if Vector2(q.x - c.x, q.z - c.y).length() > hw + FILL_CLEAR + 45.0:
				continue
			for p: Vector2 in _samples(poly):
				var d := Vector2(q.x - p.x, q.z - p.y).length()
				if d > hw + FILL_CLEAR + 30.0:
					continue
				if g_hi > q.y + UP_MAX and d < hw + 30.0:
					_stats["fill_rej_up"] = int(_stats.get("fill_rej_up", 0)) + 1
					return
				var below := g_hi < q.y - BELOW_DROP
				if d < hw + (BELOW_CLEAR if below else FILL_CLEAR):
					_stats["fill_rej_lane"] = int(_stats.get("fill_rej_lane", 0)) + 1
					return
	if not _clear_of_rails(poly):
		return
	if _hits_boxes(poly, g_lo, g_lo + 9.0) or _hits_placed(poly):
		_stats["fill_rej_box"] = int(_stats.get("fill_rej_box", 0)) + 1
		return
	_placed.append(poly)
	origin.y = g_lo - SINK
	_fill.append(float(SHOPS.find(model)))
	for col: Vector3 in [b.x, b.y, b.z]:
		_fill.append(col.x)
		_fill.append(col.y)
		_fill.append(col.z)
	_fill.append(origin.x)
	_fill.append(origin.y)
	_fill.append(origin.z)


# ------------------------------------------------------------------ randurile

func _street_row(side: float) -> void:
	var total: float = _path.total
	var d := 0.0
	var since_alley := 0
	var next_alley := _rng.randi_range(4, 7)
	# Sirul in curs: casele lui se scriu abia cand sirul se rupe, si doar daca
	# are macar MIN_RUN case in fata. O casa singura intre doua goluri citea
	# „aruncata pe camp" in captura de la 0.02, nu „strada".
	var run: Array = []
	while d < total:
		var model: String = SHOPS[_rng.randi() % SHOPS.size()]
		var foot: Array = _footprint(model)
		var w: float = foot[1]
		var st := _at_dist(d + w * 0.5)
		var plan := {} if _in_plaza(float(st["frac"])) \
			else _try_house(model, st, side, 0.0, "pravalie_strada")
		if plan.is_empty():
			_flush(run)
			run = []
			d += SEARCH_STEP
			since_alley = 0
			continue
		run.append(plan)
		# Al doilea rand, spate in spate cu primul. Fara coliziune: primul
		# rand il acopera dinspre drum, iar unde primul lipseste nu exista nici
		# al doilea (nu se pune o casa „in spate" la nimic).
		var depth: float = foot[2]
		var back_model: String = SHOPS[_rng.randi() % SHOPS.size()]
		var back := _try_house(back_model, st, side, depth + BACK_GAP,
			"pravalie_spate", true)
		if not back.is_empty():
			run.append(back)
		d += w + JOINT
		since_alley += 1
		if since_alley >= next_alley:
			d += ALLEY
			since_alley = 0
			next_alley = _rng.randi_range(4, 7)
	_flush(run)


## Cel mai scurt sir care se pastreaza (case in primul rand).
const MIN_RUN := 3

## Piata Kuixinglou (POI A) ramane LARGA: e respiro-ul turului si grila de
## start, iar parapetul ei da spre gol (brief §2 A). Fractiile pietei.
const PLAZA := [0.955, 0.045]


func _in_plaza(f: float) -> bool:
	return f >= PLAZA[0] or f <= PLAZA[1]


func _flush(run: Array) -> void:
	var fronts := 0
	for pl: Dictionary in run:
		if not pl["ghost"]:
			fronts += 1
	if fronts < MIN_RUN:
		for pl: Dictionary in run:
			_placed.erase(pl["poly"])
		_stats["rej_short"] = int(_stats.get("rej_short", 0)) + fronts
		return
	for pl: Dictionary in run:
		var node := _place(pl["model"], pl["base"], pl["origin"], pl["yaw"], 1.0)
		if pl["ghost"]:
			_meta(node, "coliziune", "none")
			_stats["back"] += 1
		else:
			_stats["front"] += 1


## Incearca o casa la statia `st`, pe partea `side`, cu fatada la
## SIDEWALK + `extra` m de marginea asfaltului. Intoarce planul ei (scris mai
## tarziu de `_flush`) sau {} daca locul e respins.
func _try_house(model: String, st: Dictionary, side: float, extra: float,
		base: String, ghost: bool = false) -> Dictionary:
	var foot: Array = _footprint(model)
	var c_local: Vector2 = foot[0]
	var depth: float = foot[2]
	var idx := _baked_index(st)
	var hw := _sampler.half_width_at(idx)
	var right: Vector3 = st["right"] * side
	var road: Vector3 = st["pos"]
	var center := road + right * (hw + SIDEWALK + extra + depth * 0.5)
	# Unghiul piesei, exact cum il va scrie `_place`: spre drum, minus fatada.
	var yaw := _face_road(st, side) - _facade_yaw(model)
	var b := Basis(Vector3.UP, yaw)
	var c_world := b * Vector3(c_local.x, 0.0, c_local.y)
	var origin := Vector3(center.x - c_world.x, road.y, center.z - c_world.z)
	var poly := _world_poly(model, origin, b)
	# Teren: la cota strazii si plat sub toata amprenta.
	var lo := INF
	var hi := -INF
	for p: Vector2 in _samples(poly):
		var g := _ground(p.x, p.y, road.y)
		lo = minf(lo, g)
		hi = maxf(hi, g)
	if lo < road.y - STREET_DOWN or hi > road.y + STREET_UP \
			or hi - lo > STREET_SPREAD or lo < _sea_y() + 1.0:
		_stats["rej_ground"] += 1
		return {}
	if not _clear_of_lanes(poly, road.y):
		_stats["rej_lane"] += 1
		return {}
	if not _clear_of_rails(poly):
		_stats["rej_rail"] += 1
		return {}
	if _hits_boxes(poly, lo, lo + 9.0) or _hits_placed(poly):
		_stats["rej_box"] += 1
		return {}
	_placed.append(poly)
	origin.y = lo - SINK
	return {"model": model, "base": base, "origin": origin,
		"yaw": _face_road(st, side), "ghost": ghost, "poly": poly}


## Yaw-ul care pune VITRINA pravaliei spre drum. `_yaw_to_road` (din _ad) duce
## +Z-ul local spre drum, iar la `shophouse_a/b/c` vitrina, copertina si
## balconul sunt pe -Z (masurat dec 2026 cu doua capturi cu camera libera, de
## o parte si de alta a aceleiasi case: dinspre drum se vedea peretele orb,
## din spate vitrina). Deci aici se adauga o jumatate de tura.
func _face_road(st: Dictionary, side: float) -> float:
	return _yaw_to_road(st, side) + PI


func _street_lamps(side: float) -> void:
	var total: float = _path.total
	var d := LAMP_STEP * (0.5 if side > 0.0 else 1.0)
	var k := 0
	while d < total:
		var st := _at_dist(d)
		var idx := _baked_index(st)
		var hw := _sampler.half_width_at(idx)
		var road: Vector3 = st["pos"]
		var rr: Vector3 = st["right"]
		var p: Vector3 = road + rr * side * (hw + LAMP_EDGE)
		var g := _ground(p.x, p.z, road.y)
		var sq := PackedVector2Array()
		for o: Vector2 in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4),
				Vector2(0.4, 0.4), Vector2(-0.4, 0.4)]:
			sq.append(Vector2(p.x, p.z) + o)
		var ok := not _in_plaza(float(st["frac"])) and absf(g - road.y) < 1.0 and g > _sea_y() + 1.0 \
			and _clear_of_lanes(sq, road.y, 0.6) and _clear_of_rails(sq) \
			and not _hits_boxes(sq, g, g + 4.0)
		if ok:
			var model: String = LAMPS[k % LAMPS.size()]
			var node := _place(model, "felinar_strada", Vector3(p.x, g, p.z),
				_yaw_to_road(st, side), 1.0)
			_light(node, 1.6)
			_stats["lamp"] += 1
			k += 1
			d += LAMP_STEP
		else:
			d += 4.0


# ------------------------------------------------------------------ verificari

func _sea_y() -> float:
	return _sampler.mean_road_y() + _track.sea_level_offset


## Colturile amprentei plus mijloacele laturilor si centrul.
func _samples(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c := Vector2.ZERO
	for i in poly.size():
		out.append(poly[i])
		out.append((poly[i] + poly[(i + 1) % poly.size()]) * 0.5)
		c += poly[i]
	out.append(c / float(poly.size()))
	return out


func _clear_of_lanes(poly: PackedVector2Array, y: float,
		margin: float = LANE_CLEAR) -> bool:
	var pts := _samples(poly)
	var cen := pts[pts.size() - 1]
	for r: TrackRoute in _track.routes:
		var n := r.count()
		for j in n:
			var q: Vector3 = r.baked[j]
			if absf(q.y - y) > LANE_DY:
				continue
			if Vector2(q.x - cen.x, q.z - cen.y).length() > 60.0:
				continue
			var hw := _route_half_width(r, j)
			var lim := hw + margin
			for p: Vector2 in pts:
				if Vector2(q.x - p.x, q.z - p.y).length() < lim:
					return false
			if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), poly):
				return false
	return true


func _route_half_width(r: TrackRoute, j: int) -> float:
	if r == _track.routes[0]:
		return _track.width_at_index(j)
	if r.has_method("half_width_at"):
		return r.call("half_width_at", j)
	var w = r.get("half_width")
	return float(w) if w != null else _sampler.half_width()


func _clear_of_rails(poly: PackedVector2Array) -> bool:
	for q: Vector3 in _rails:
		for p: Vector2 in _samples(poly):
			if Vector2(q.x - p.x, q.z - p.y).length() < RAIL_CLEAR:
				return false
		if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), poly):
			return false
	return true


func _hits_boxes(poly: PackedVector2Array, y0: float, y1: float) -> bool:
	var r := _poly_rect(poly)
	for bx: Array in _boxes:
		if (bx[2] as float) < y0 or (bx[1] as float) > y1:
			continue
		var br: Rect2 = bx[0]
		if not br.intersects(r):
			continue
		# Cutia e aliniata pe axe; amprenta e rotita. Intersectie de poligoane.
		var bp := PackedVector2Array([br.position,
			br.position + Vector2(br.size.x, 0.0), br.end,
			br.position + Vector2(0.0, br.size.y)])
		if not Geometry2D.intersect_polygons(poly, bp).is_empty():
			var who: String = bx[3]
			_blockers[who] = int(_blockers.get(who, 0)) + 1
			return true
	return false


## Numele piesei de sub DecorManual / hazardului care contine nodul vizual.
func _owner_name(x: Node) -> String:
	var n := x
	while n.get_parent() != null and n.get_parent() != _track \
			and not String(n.get_parent().name).contains(")") \
			and n.get_parent().name != "DecorManual":
		n = n.get_parent()
	return String(n.name)


func _hits_placed(poly: PackedVector2Array) -> bool:
	var r := _poly_rect(poly)
	for other: PackedVector2Array in _placed:
		if not _poly_rect(other).intersects(r):
			continue
		var inter := Geometry2D.intersect_polygons(poly, other)
		for ip: PackedVector2Array in inter:
			# Lipite cap la cap e voie (rostul de 0.3); suprapuse nu.
			if absf(_area(ip)) > 1.0:
				return true
	return false


func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var u := p[i]
		var v := p[(i + 1) % p.size()]
		a += u.x * v.y - v.x * u.y
	return a * 0.5


func _poly_rect(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for q in p:
		r = r.expand(q)
	return r


# ------------------------------------------------------------------ geometrie

func _at_dist(d: float) -> Dictionary:
	return _path.at(d)


func _baked_index(st: Dictionary) -> int:
	var n := _track.baked.size()
	return int(float(st["frac"]) * float(n)) % n


## Amprenta pe sol a modelului in spatiul lui local, dupa ce fatada e intoarsa
## pe directia `_facade_yaw`: [centru XZ local, latime, adancime].
func _footprint(model: String) -> Array:
	if _foot_cache.has(model):
		return _foot_cache[model]
	var aabb := _model_aabb(model)
	var fy := _facade_yaw(model)
	var f := Vector2(sin(fy), cos(fy))
	var t := Vector2(f.y, -f.x)
	var fmin := INF
	var fmax := -INF
	var tmin := INF
	var tmax := -INF
	for cx: float in [aabb.position.x, aabb.end.x]:
		for cz: float in [aabb.position.z, aabb.end.z]:
			var c := Vector2(cx, cz)
			fmin = minf(fmin, c.dot(f))
			fmax = maxf(fmax, c.dot(f))
			tmin = minf(tmin, c.dot(t))
			tmax = maxf(tmax, c.dot(t))
	var centre := Vector2(aabb.get_center().x, aabb.get_center().z)
	var res := [centre, tmax - tmin, fmax - fmin, aabb]
	_foot_cache[model] = res
	print("; amprenta %s: lat %.2f  adanc %.2f  inalt %.2f  fatada %.0f grade"
		% [model.get_file(), tmax - tmin, fmax - fmin, aabb.size.y,
			rad_to_deg(fy)])
	return res


func _world_poly(model: String, origin: Vector3, b: Basis) -> PackedVector2Array:
	var aabb: AABB = _footprint(model)[3]
	var poly := PackedVector2Array()
	for c: Vector2 in [Vector2(aabb.position.x, aabb.position.z),
			Vector2(aabb.end.x, aabb.position.z),
			Vector2(aabb.end.x, aabb.end.z),
			Vector2(aabb.position.x, aabb.end.z)]:
		var w := origin + b * Vector3(c.x, 0.0, c.y)
		poly.append(Vector2(w.x, w.z))
	return poly


func _model_aabb(model: String) -> AABB:
	var scn := load("res://assets/models/%s.glb" % model) as PackedScene
	var root := scn.instantiate() as Node3D
	var out := AABB()
	var first := true
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var nd: Node = it[0]
		var xf: Transform3D = it[1]
		var n3 := nd as Node3D
		if n3 != null and nd != root:
			xf = xf * n3.transform
		var mi := nd as MeshInstance3D
		if mi != null and mi.mesh != null:
			var a := xf * mi.mesh.get_aabb()
			out = a if first else out.merge(a)
			first = false
		for ch in nd.get_children():
			stack.append([ch, xf])
	root.free()
	return out


## Cutiile tuturor pieselor vizibile deja asezate: DecorManual (fara sectiunea
## noastra, daca a ramas din alta rulare) si hazardele.
func _collect_boxes() -> void:
	_boxes.clear()
	for nm: String in ["DecorManual", "CuloarCeata", "Telecabina3D", "Macara",
			"Monorail", "PasajRotativ"]:
		var root := _track.get_node_or_null(NodePath(nm))
		if root == null:
			continue
		var stack: Array = [root]
		while not stack.is_empty():
			var x: Node = stack.pop_back()
			if x.name == SECTION:
				continue
			for c in x.get_children():
				stack.append(c)
			var vi := x as GeometryInstance3D
			if vi == null or not vi.is_visible_in_tree():
				continue
			var a: AABB = vi.global_transform * vi.get_aabb()
			if a.size.x > 400.0 or a.size.z > 400.0:
				continue # apa, cerul, banda — nu sunt obstacole
			_boxes.append([Rect2(a.position.x, a.position.z, a.size.x,
				a.size.z).grow(0.5), a.position.y, a.end.y, _owner_name(x)])
	print("; cutii de obstacol: %d" % _boxes.size())


func _collect_rails() -> void:
	_rails.clear()
	for nm: String in ["Monorail/Route", "Telecabina3D/Route", "Telecabina"]:
		var p := _track.get_node_or_null(NodePath(nm)) as Path3D
		if p == null or p.curve == null:
			continue
		var c := p.curve
		var len := c.get_baked_length()
		var s := 0.0
		while s <= len:
			_rails.append(p.global_transform * c.sample_baked(s))
			s += 3.0
	print("; puncte pe caile hazardelor: %d" % _rails.size())
