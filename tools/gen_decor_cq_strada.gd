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
	_open_section(SECTION_LIFE)
	_street_life()
	_alley_life()
	_container_yard()
	_core_towers()
	_lower_town()
	_moving_ship()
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
	var tn := PackedStringArray()
	for v in _towers:
		tn.append("%.3f" % v)
	print("; TURNURI %d" % (_towers.size() / 13))
	print("TOWER_XFORMS = PackedFloat32Array(%s)" % ", ".join(tn))
	var sp := PackedStringArray()
	for q: Vector3 in _ship_path:
		sp.append("%.2f, %.2f, %.2f" % [q.x, q.y, q.z])
	print("; NAVA %d puncte" % _ship_path.size())
	print("SHIP_POINTS = PackedVector3Array(%s)" % ", ".join(sp))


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
const FILL_MAX := 650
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
			run.append({"alley": true, "d": d + ALLEY * 0.5, "side": side})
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
	# O ulita la coada sirului nu e intre doua case: se arunca.
	while not run.is_empty() and run[run.size() - 1].has("alley"):
		run.pop_back()
	var fronts := 0
	for pl: Dictionary in run:
		if not pl.has("alley") and not pl["ghost"]:
			fronts += 1
	if fronts < MIN_RUN:
		for pl: Dictionary in run:
			if not pl.has("alley"):
				_placed.erase(pl["poly"])
		_stats["rej_short"] = int(_stats.get("rej_short", 0)) + fronts
		return
	for pl: Dictionary in run:
		if pl.has("alley"):
			_alleys.append(pl)
			continue
		var node := _place(pl["model"], pl["base"], pl["origin"], pl["yaw"], 1.0)
		if pl["ghost"]:
			_meta(node, "coliziune", "none")
			_stats["back"] += 1
		else:
			_stats["front"] += 1
			_fronts.append(pl)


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
		"yaw": _face_road(st, side), "ghost": ghost, "poly": poly,
		"st": st, "side": side, "ground": lo}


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
			_small.append(Vector3(p.x, 0.7, p.z))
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


func _world_poly(model: String, origin: Vector3, b: Basis,
		scl: float = 1.0) -> PackedVector2Array:
	var aabb: AABB = _footprint(model)[3]
	var poly := PackedVector2Array()
	for c: Vector2 in [Vector2(aabb.position.x, aabb.position.z),
			Vector2(aabb.end.x, aabb.position.z),
			Vector2(aabb.end.x, aabb.end.z),
			Vector2(aabb.position.x, aabb.end.z)]:
		var w := origin + b * Vector3(c.x * scl, 0.0, c.y * scl)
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


# ================================================================== VIATA STRAZII
#
# Dec 2026, a doua cerere: „adauga si altele, nu doar case si felinare —
# ce se potriveste hartii". Tot din kitul Chongqing, care avea piese nefolosite
# pe strada: mesele cu taburete si scuterele (deja LOVIBILE — `PROP_COLLISION`
# le da "bump"), bicicletele, firmele de neon (doar a si c erau in scena), rufele,
# hamalii, masinutele parcate. Plus turnurile din miezul peninsulei si o nava
# care chiar merge pe Jialing.

const SECTION_LIFE := "10) Viata strazii"

## Id-urile ext_resource EXACT ca in Track12.tscn. Tabelul din _ad a divergat de
## scena (acolo `35_carc`, in scena `35` e cutia postala), deci generatorul asta
## isi tine tabelul lui. Ultimele trei sunt noi si le adauga lipirea.
const RES_SCENE := {
	"chongqing/buildings/shophouse_a": "37_shopa",
	"chongqing/buildings/shophouse_b": "38_shopb",
	"chongqing/buildings/shophouse_c": "39_shopc",
	"chongqing/buildings/restaurant_front": "42_restaurant",
	"chongqing/props/lamp_lantern_b": "46_lampb",
	"chongqing/props/lamp_lantern_c": "47_lampc",
	"chongqing/props/table_stools": "43_tables",
	"chongqing/props/steam_vent": "44_steam",
	"chongqing/props/scooter": "45_scooter",
	"chongqing/props/bicycle": "36_bike",
	"chongqing/props/porter": "41_porter",
	"chongqing/props/laundry_line": "40_laundry",
	"chongqing/props/neon_sign_a": "48_neona",
	"chongqing/props/neon_sign_c": "41_neonc",
	"chongqing/vehicles/mini_car_a": "33_cara",
	"chongqing/vehicles/mini_car_b": "34_carb",
	"chongqing/props/neon_sign_b": "62_neonb",
	"chongqing/props/neon_sign_d": "63_neond",
	"chongqing/vehicles/mini_car_c": "61_carc",
	"chongqing/props/container": "22_box",
}

const NEONS := ["chongqing/props/neon_sign_a", "chongqing/props/neon_sign_b",
	"chongqing/props/neon_sign_c", "chongqing/props/neon_sign_d"]
const CARS := ["chongqing/vehicles/mini_car_a", "chongqing/vehicles/mini_car_b",
	"chongqing/vehicles/mini_car_c"]
const TOWERS := ["chongqing/buildings/tower_silhouette_a",
	"chongqing/buildings/tower_silhouette_b", "chongqing/buildings/tower_silhouette_c"]

var _fronts: Array = []
var _alleys: Array = []
## Piesele mici deja puse (x, raza, z) — felinare, mese, scutere.
var _small: PackedVector3Array = PackedVector3Array()
var _towers: PackedFloat32Array = PackedFloat32Array()
var _ship_path: PackedVector3Array = PackedVector3Array()


func _place_basis(model: String, base: String, pos: Vector3, basis: Basis,
		scl: float) -> String:
	_n += 1
	var node_name := "%s%d" % [base, _n]
	var b := basis.scaled(Vector3(scl, scl, scl))
	_out.append('[node name="%s" parent="DecorManual/%s" instance=ExtResource("%s")]'
		% [node_name, _section, RES_SCENE[model]])
	# Literalul Transform3D e pe LINII (vezi nota lunga din _ad).
	_out.append("transform = Transform3D(%f, %f, %f, %f, %f, %f, %f, %f, %f, %f, %f, %f)"
		% [b.x.x, b.y.x, b.z.x, b.x.y, b.y.y, b.z.y, b.x.z, b.y.z, b.z.z,
			pos.x, pos.y, pos.z])
	_out.append("")
	return node_name


## Un loc liber pentru o piesa mica de raza `r`, la `lat` m de axa pe partea
## `side`, deplasat cu `along` m in lungul drumului. Intoarce cota terenului sau
## NAN daca locul e ocupat, ud sau nu e la cota strazii.
func _spot(st: Dictionary, side: float, lat: float, along: float, r: float) -> Vector3:
	var road: Vector3 = st["pos"]
	var rr: Vector3 = st["right"]
	var al: Vector3 = st["along"]
	var p: Vector3 = road + rr * side * lat + al * along
	var g := _ground(p.x, p.z, road.y)
	if absf(g - road.y) > 0.9 or g < _sea_y() + 1.0:
		return _no("spot_ground")
	for q: Vector3 in _small:
		if Vector2(q.x - p.x, q.z - p.z).length() < q.y + r + 0.3:
			return _no("spot_small")
	var sq := PackedVector2Array([Vector2(p.x - r, p.z - r), Vector2(p.x + r, p.z - r),
		Vector2(p.x + r, p.z + r), Vector2(p.x - r, p.z + r)])
	if not _clear_of_lanes(sq, road.y, 0.4):
		return _no("spot_lane")
	if not _clear_of_rails(sq):
		return _no("spot_rail")
	if _hits_boxes(sq, g, g + 2.0):
		return _no("spot_box")
	if _hits_placed(sq):
		return _no("spot_house")
	return Vector3(p.x, g, p.z)


func _no(why: String) -> Vector3:
	_stats[why] = int(_stats.get(why, 0)) + 1
	return Vector3(NAN, NAN, NAN)


func _ok(v: Vector3) -> bool:
	return not is_nan(v.x)


func _street_life() -> void:
	for f: Dictionary in _fronts:
		var st: Dictionary = f["st"]
		var side: float = f["side"]
		var hw := _sampler.half_width_at(_baked_index(st))
		var al: Vector3 = st["along"]
		var yaw_along := atan2(al.x, al.z)
		var a := _rng.randf()
		if a < 0.30:
			# Masa cu taburete pe trotuar, uneori cu aburul bucatariei langa usa.
			var shift := _rng.randf_range(-1.8, 1.8)
			var p := _spot(st, side, hw + 2.1, shift, 1.0)
			if _ok(p):
				_place("chongqing/props/table_stools", "masa", p,
					_rng.randf_range(-PI, PI), 1.0)
				_small.append(Vector3(p.x, 1.0, p.z))
				_stats["masa"] = int(_stats.get("masa", 0)) + 1
				if _rng.randf() < 0.55:
					var q := _spot(st, side, hw + SIDEWALK - 0.4, shift + 2.4, 0.4)
					if _ok(q):
						_place("chongqing/props/steam_vent", "abur", q, 0.0, 1.0)
						_small.append(Vector3(q.x, 0.4, q.z))
		elif a < 0.52:
			# Scuter parcat perpendicular pe bordura.
			var p := _spot(st, side, hw + 2.0, _rng.randf_range(-2.0, 2.0), 0.9)
			if _ok(p):
				_place("chongqing/props/scooter", "scuter", p,
					yaw_along + PI * 0.5 + _rng.randf_range(-0.25, 0.25), 1.0)
				_small.append(Vector3(p.x, 0.9, p.z))
				_stats["scuter"] = int(_stats.get("scuter", 0)) + 1
		elif a < 0.66:
			# Doua biciclete rezemate una langa alta.
			var shift := _rng.randf_range(-1.5, 1.0)
			for k in 2:
				var p := _spot(st, side, hw + 2.2, shift + float(k) * 0.75, 0.5)
				if _ok(p):
					_place("chongqing/props/bicycle", "bicicleta", p,
						yaw_along + PI * 0.5 + _rng.randf_range(-0.15, 0.15), 1.0)
					_small.append(Vector3(p.x, 0.45, p.z))
					_stats["bicicleta"] = int(_stats.get("bicicleta", 0)) + 1
		# FIRMA DE NEON PE ACOPERIS, independent de trotuar. In banda de cer
		# orasul are neon pe acoperisuri; de pe drum, peste sirul de pravalii,
		# firma e singurul accent de culoare rece (brief §0.1: neonul e 5%,
		# accent). Fara corp: sta la 7 m.
		if _rng.randf() < 0.28:
			var poly: PackedVector2Array = f["poly"]
			var c := Vector2.ZERO
			for v in poly:
				c += v
			c /= float(poly.size())
			var y: float = float(f["ground"]) - SINK + 7.35
			var node := _place(NEONS[_rng.randi() % NEONS.size()], "neon_acoperis",
				Vector3(c.x, y, c.y), _face_road(st, side) + PI, 1.6)
			_meta(node, "coliziune", "none")
			_stats["neon"] = int(_stats.get("neon", 0)) + 1


## Ce sta in ulitele dintre case (golurile de 4,5 m din sir): rufe intinse peste
## ulita, o masinuta parcata cu botul spre drum, un hamal la gura ulitei.
func _alley_life() -> void:
	for al_e: Dictionary in _alleys:
		var st := _at_dist(float(al_e["d"]))
		var side: float = al_e["side"]
		var hw := _sampler.half_width_at(_baked_index(st))
		var al: Vector3 = st["along"]
		var yaw_along := atan2(al.x, al.z)
		var a := _rng.randf()
		if a < 0.40:
			var p := _spot(st, side, hw + SIDEWALK + 3.0, 0.0, 1.2)
			if _ok(p):
				# Sarma pe X local, deci X in lungul drumului = peste ulita.
				_place("chongqing/props/laundry_line", "rufe", p, yaw_along + PI * 0.5, 1.0)
				_small.append(Vector3(p.x, 1.2, p.z))
				_stats["rufe"] = int(_stats.get("rufe", 0)) + 1
		elif a < 0.75:
			var p := _spot(st, side, hw + SIDEWALK + 3.4, 0.0, 1.0)
			if _ok(p):
				_place(CARS[_rng.randi() % CARS.size()], "masinuta", p,
					yaw_along + PI * 0.5 + _rng.randf_range(-0.1, 0.1), 1.0)
				_small.append(Vector3(p.x, 1.6, p.z))
				_stats["masinuta"] = int(_stats.get("masinuta", 0)) + 1
		if _rng.randf() < 0.30:
			var q := _spot(st, side, hw + SIDEWALK + 0.8, _rng.randf_range(-0.8, 0.8), 0.5)
			if _ok(q):
				_place("chongqing/props/porter", "hamal", q,
					_rng.randf_range(-PI, PI), 1.0)
				_small.append(Vector3(q.x, 0.5, q.z))
				_stats["hamal"] = int(_stats.get("hamal", 0)) + 1


# ------------------------------------------------------------------ miezul

## MIEZUL PENINSULEI. Interiorul buclei e Yuzhong — in realitate cel mai dens
## loc din oras — iar la noi era un platou gol pana la ceata. Regula frustumului
## (brief §2.0) spune ca un turn LANGA drum e invizibil (vezi 12-15 m din el);
## la 80-150 m de drum se vad 17-24 m de turn, adica exact peretele de ferestre
## aprinse care lipsea in spatele sirurilor de pravalii. Fara corp: departe de
## orice banda. Desenate prin CityFill, ca orasul de jos.
const TOWER_CLEAR := 70.0
const TOWER_STEP := 24.0
const TOWER_MAX := 90


func _core_towers() -> void:
	var loop := PackedVector2Array()
	for q: Vector3 in _track.routes[0].baked:
		loop.append(Vector2(q.x, q.z))
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in loop:
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	var x := lo.x
	while x <= hi.x:
		var z := lo.y
		while z <= hi.y:
			if _towers.size() / 13 >= TOWER_MAX:
				return
			var c := Vector2(x + _rng.randf_range(-4.0, 4.0), z + _rng.randf_range(-4.0, 4.0))
			z += TOWER_STEP
			if not Geometry2D.is_point_in_polygon(c, loop):
				continue
			if float(_nearest_lane(c)[0]) < TOWER_CLEAR:
				continue
			var mi := _rng.randi() % TOWERS.size()
			var model: String = TOWERS[mi]
			var scl := _rng.randf_range(0.85, 1.35)
			var yaw := float(_rng.randi() % 4) * PI * 0.5 + _rng.randf_range(-0.12, 0.12)
			var b := Basis(Vector3.UP, yaw)
			var foot: Array = _footprint(model)
			var cl: Vector2 = foot[0]
			var cw := b * Vector3(cl.x, 0.0, cl.y) * scl
			var origin := Vector3(c.x - cw.x, 0.0, c.y - cw.z)
			var poly := _world_poly(model, origin, b, scl)
			var g_lo := INF
			var g_hi := -INF
			for sp: Vector2 in _samples(poly):
				var g := _ground(sp.x, sp.y, _sampler.ground_y(sp.x, sp.y) + 20.0)
				g_lo = minf(g_lo, g)
				g_hi = maxf(g_hi, g)
			if g_hi - g_lo > 5.0 or g_lo < _sea_y() + 1.0:
				continue
			if _hits_boxes(poly, g_lo, g_lo + 40.0) or _hits_placed(poly):
				continue
			_placed.append(poly)
			origin.y = g_lo - 0.5
			var bs := b.scaled(Vector3(scl, scl, scl))
			_towers.append(float(mi))
			for col: Vector3 in [bs.x, bs.y, bs.z]:
				_towers.append(col.x)
				_towers.append(col.y)
				_towers.append(col.z)
			_towers.append(origin.x)
			_towers.append(origin.y)
			_towers.append(origin.z)
		x += TOWER_STEP


# ------------------------------------------------------------------ nava

## O NAVA CARE MERGE pe Jialing. Slepurile de pana acum sunt toate ancorate;
## raul arata ca un lac. Traseul e axa culoarului de apa, cautata (nu tastata):
## pornind de la slepul static de pe Jialing (-341, 118), pe fiecare rand de z se
## gaseste intervalul de apa care contine centrul de pe randul precedent, iar
## nava merge pe sfertul dinspre malul OPUS pistei, ca sa nu treaca prin slepul
## static. Se opreste unde culoarul se ingusteaza sub SHIP_MIN_W.
const SHIP_MIN_W := 55.0
const SHIP_STEP := 12.0
const SHIP_BANK := 90.0
const SHIP_Z_MARGIN := 60.0


func _moving_ship() -> void:
	var sea := _sea_y()
	var rows: Dictionary = {}
	for dir: float in [1.0, -1.0]:
		var cx := -341.0
		var z := 118.0
		while absf(z - 118.0) < 700.0:
			var span := _water_span(cx, z, sea)
			if span.y - span.x < SHIP_MIN_W:
				break
			cx = (span.x + span.y) * 0.5
			rows[z] = span
			z += SHIP_STEP * dir
	var zs := rows.keys()
	zs.sort()
	if zs.size() < 8:
		print("; nava: culoar prea scurt (%d randuri)" % zs.size())
		return
	# Raul e LAT (~400 m pana la malul opus, dincolo de ceata), deci nava nu
	# merge pe axa lui — acolo n-ar vedea-o nimeni. Merge la SHIP_BANK m de
	# malul dinspre pista (x mare), adica ~50 m dincolo de slepul static, si
	# doar in dreptul pistei (z-ul buclei ± SHIP_Z_MARGIN).
	var zmin := INF
	var zmax := -INF
	for q: Vector3 in _track.routes[0].baked:
		zmin = minf(zmin, q.z)
		zmax = maxf(zmax, q.z)
	for k in range(3, zs.size() - 3):
		var z := float(zs[k])
		if z < zmin - SHIP_Z_MARGIN or z > zmax + SHIP_Z_MARGIN:
			continue
		var span: Vector2 = rows[zs[k]]
		var x := maxf(span.y - SHIP_BANK, span.x + 30.0)
		_ship_path.append(Vector3(x, sea - 1.7, z))
	if not _ship_path.is_empty():
		print("; nava: %d puncte, de la %s la %s" % [_ship_path.size(), _ship_path[0],
			_ship_path[_ship_path.size() - 1]])


## Intervalul [x0, x1] de apa pe randul `z` care contine `cx` (sau cel mai
## apropiat de el). Apa = teren sub linia apei cu 1,5 m.
func _water_span(cx: float, z: float, sea: float) -> Vector2:
	var wet := func(x: float) -> bool: return _sampler.ground_y(x, z) < sea - 1.5
	var x := cx
	if not wet.call(x):
		var found := false
		for dx in range(2, 60, 2):
			for sgn: float in [-1.0, 1.0]:
				if wet.call(cx + sgn * dx):
					x = cx + sgn * dx
					found = true
					break
			if found:
				break
		if not found:
			return Vector2(0.0, 0.0)
	var a := x
	while wet.call(a - 2.0) and a > x - 300.0:
		a -= 2.0
	var b := x
	while wet.call(b + 2.0) and b < x + 300.0:
		b += 2.0
	return Vector2(a, b)


# ------------------------------------------------------------------ portul

## CURTEA DE CONTAINERE a portului Chaotianmen. Pe cheiul E (si la piciorul
## spiralei F, langa macara) uscatul de langa drum e o fasie plata, la cota
## strazii, unde casele nu intra (rej_box: containerele vechi, felinarele de
## chei). Brief §2 E cere „dana, containere" — erau trei stive. Aici: blocuri
## de cate YARD_BLOCK containere in lungul drumului, cu culoar intre blocuri,
## randuri paralele cu soseaua, stive de 1-3. Doar containerul de JOS al unei
## stive de langa drum are corp; restul e decor.
const YARD_ZONES := [[0.425, 0.585], [0.585, 0.70]]
const YARD_LAT0 := 7.0
const YARD_ROWS := 7
const YARD_BLOCK := 4
const YARD_SOLID := 12.0
const CONTAINER := "chongqing/props/container"


func _container_yard() -> void:
	var foot: Array = _footprint(CONTAINER)
	var aabb: AABB = foot[3]
	var long_x := aabb.size.x >= aabb.size.z
	var c_len := maxf(aabb.size.x, aabb.size.z)
	var c_wid := minf(aabb.size.x, aabb.size.z)
	var c_h := aabb.size.y
	var total: float = _path.total
	for zone: Array in YARD_ZONES:
		for side: float in [-1.0, 1.0]:
			var d := float(zone[0]) * total
			var k_along := 0
			while d < float(zone[1]) * total:
				var st := _at_dist(d + c_len * 0.5)
				var hw := _sampler.half_width_at(_baked_index(st))
				var al: Vector3 = st["along"]
				var yaw := atan2(-al.z, al.x) if long_x else atan2(al.x, al.z)
				var b := Basis(Vector3.UP, yaw)
				var lat := hw + YARD_LAT0
				for row in YARD_ROWS:
					if row > 0 and row % 3 == 0:
						lat += 4.0
					var here := lat
					lat += c_wid + 0.5
					if _rng.randf() > 0.72:
						continue
					var road: Vector3 = st["pos"]
					var rr: Vector3 = st["right"]
					var c := road + rr * side * (here + c_wid * 0.5)
					var cl: Vector2 = foot[0]
					var cw := b * Vector3(cl.x, 0.0, cl.y)
					var origin := Vector3(c.x - cw.x, road.y, c.z - cw.z)
					var poly := _world_poly(CONTAINER, origin, b)
					var g_lo := INF
					var g_hi := -INF
					for sp: Vector2 in _samples(poly):
						var g := _ground(sp.x, sp.y, road.y)
						g_lo = minf(g_lo, g)
						g_hi = maxf(g_hi, g)
					if g_hi - g_lo > 0.8 or g_lo < _sea_y() + 1.0 \
							or absf(g_lo - road.y) > 6.0:
						continue
					if not _clear_of_lanes(poly, g_lo, 3.0) or not _clear_of_rails(poly):
						continue
					if _hits_boxes(poly, g_lo, g_lo + c_h * 3.0) or _hits_placed(poly):
						continue
					_placed.append(poly)
					var r := _rng.randf()
					var n := 1 if r < 0.45 else (2 if r < 0.8 else 3)
					for lvl in n:
						var y := g_lo - 0.05 + float(lvl) * c_h
						# Stiva usor dezaxata, ca in porturile reale.
						var jit := _rng.randf_range(-0.04, 0.04)
						var node := _place(CONTAINER, "container_curte",
							Vector3(origin.x, y, origin.z), yaw + jit, 1.0)
						if lvl > 0 or here > YARD_SOLID + hw:
							_meta(node, "coliziune", "none")
						_stats["container"] = int(_stats.get("container", 0)) + 1
				k_along += 1
				d += c_len + 0.6
				if k_along % YARD_BLOCK == 0:
					d += 6.0
