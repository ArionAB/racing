class_name TimedGate
extends Node3D
## BARIERA LA GURA UNEI SCURTATURI, miscata de un declansator (Piste vii,
## partea B). Perechea ei e [TriggerPlate]: o placa pe asfalt, calcata de o
## masina, cheama `close_for` / `open_for` aici. Fara items si fara viteza
## trisata: bariera e STARE A LUMII, aceeasi pentru jucator si AI.
##
## Doua sensuri, ales din `default_open` (configuratie, nu cod):
##   „Usa trantita"   — deschisa implicit; placa e IN scurtatura, imediat dupa
##                      gura: cine intra o inchide pentru cei din spate.
##   „Podul coborat"  — inchisa implicit; placa e pe DRUMUL PRINCIPAL, inainte
##                      de furca: cine o calca o deschide pentru urmaritori.
##
## [b]Contractul cu AI-ul (`Track.BRANCH_GATE_GROUP`).[/b] Ca vaca de la
## Jodhpur si lava de pe Stromboli: `branch_index` + `shortcut_open()`.
## AIController intreaba `track.branch_is_open(1)` in fiecare cadru
## (`_steer`, `take_branch`), deci o poarta noua nu cere cod de AI. Si e ZID,
## nu pariu: `_reads_hazard` lasa dinadins banda inchisa in afara zarului.
##
## [b]Ordinea, ca un AI hotarat sa nu intre in zid.[/b]
##   0. ASTEPTARE (WAIT_CLOSE): cat zona de decizie e ocupata, nimic nu se
##      schimba pentru AI (vezi mai jos, „Decizia nu se rasuceste").
##   1. AVERTISMENT (`warn_s`): lampa rosie clipeste, clopotul suna, si
##      `shortcut_open()` e DEJA fals — AI-ul care nu a ajuns pe banda o lasa.
##      Bariera e inca sus si fara coliziune: oricine e deja angajat trece.
##   2. COBORARE (`move_s`), doar cat gura e LIBERA (`_mouth_is_clear`): nimeni
##      pe banda intre furca si bara, nimeni pe bucla in ultimii
##      `approach_clear_m` inainte de furca, nimeni la `clear_radius_m` de bara.
##      Daca intra cineva, bara urca inapoi si asteapta (ca vaca, care isi
##      ingheata pasul — memoria `corp-cinematic-aparut-in-masina`).
##   3. INCHISA: abia acum coliziunea se aprinde. Bara nu e un corp care se
##      misca prin masini — e un perete static aprins intr-un loc dovedit gol.
## Deschiderea merge invers: coliziunea se stinge la PRIMUL cadru al urcarii,
## iar `shortcut_open()` devine adevarat abia cu bara sus de tot.
##
## [b]Decizia nu se rasuceste langa furca[/b] (`decide_zone_m`). Prima versiune
## schimba `shortcut_open()` in clipa apasarii. Pe pista reala (ProbeRace, 16
## seed-uri pe brat) asta a costat: pe Kyoto 6 ejectari in perete la 28-35
## m/s chiar la gura (0 fara bariera), pe Angkor 17 blocaje langa furca (2 fara)
## — AI-ul care se angajase pe banda o abandona la 40 m de furca si intra in
## despartitor, iar cel care trecea pe bucla smucea spre banda cand se
## deschidea. AIController reciteste `branch_is_open` in fiecare cadru, deci
## singurul loc sigur in care se poate rasuci decizia e INAINTE de raza in care
## pilotul e deja tras spre banda (`Track.BRANCH_SNAP_RANGE` 45 m, momeala 70).
## De aceea ambele schimbari ale lui `shortcut_open()` asteapta ca nicio masina
## sa nu fie pe bucla intre `decide_zone_m` inainte de furca si `mouth_dist_m`
## + 10 m dupa ea: inchiderea sta in WAIT_CLOSE (inca deschis pentru decizie),
## deschiderea in WAIT_OPEN (bara sus, dar inca inchis pentru decizie). Cine e
## deja in zona termina ce a hotarat — ca un om care a pus volanul.
##
## [b]`lane_passable()`[/b] (citit de `Track.branch_is_passable`, precedent:
## mareea din Ha Long): adevarat cat bara n-are coliziune. Jucatorul care se
## strecoara in timpul avertismentului e PE banda — fara ceas de offroad si
## fara plafonul ierbii — si, fiind pe ruta benzii inainte de bara, tine bara
## sus. Cu bara jos banda nu e ruta, deci repunerea nu te pune in spatele ei
## (bucla de repuneri masurata la vaca, Track17).
##
## [b]Inerta[/b] (deschisa, fara coliziune, lampa stinsa) in contratimpul de
## cariera si in turul ghidat: acolo pista trebuie sa fie aceeasi la fiecare
## incercare. Placa e moarta in aceleasi conditii (`inert_now`).
##
## [b]Ancorata la RUNTIME[/b] pe `Track.routes[branch_index]` la `mouth_dist_m`
## metri, tiparul din [AlleyGate] / [CowGate] (vezi antetul AlleyGate: bake-ul
## Catmull-Rom al lui Godot muta gura cu metri buni fata de orice coordonata
## scrisa de mana). Numele campului NU e `gate_dist_m`: acela, impreuna cu
## `half_opening_m`, face din nod o poarta ingustata pentru
## `Track.branch_gate()`, cu plafon de viteza si linie pe axa la AI.
##
## Vizual din cutii pe atlasul de paleta ([PaletteBox], [HazardLamp]): zero
## materiale noi pe pista (garda `tools/probe_decor.gd`, max 38).

signal state_changed(state: int)

enum State {
	OPEN,        ## sus, fara coliziune — `shortcut_open()` adevarat
	WARN_CLOSE,  ## sus, lampa clipeste: scurtatura deja „inchisa" pentru decizie
	CLOSING,     ## coboara, doar cat gura e libera; fara coliziune
	CLOSED,      ## jos, coliziune reala
	WARN_OPEN,   ## jos, lampa clipeste inainte sa urce; tot cu coliziune
	OPENING,     ## urca; coliziunea s-a stins deja
	WAIT_CLOSE,  ## sus, inchidere ceruta, dar zona de decizie e ocupata: inca deschis
	WAIT_OPEN,   ## sus, fara coliziune, dar zona de decizie e ocupata: inca inchis
}

## Banda pe care o pazeste (in Track.routes). AI-ul citeste doar banda 1.
@export var branch_index: int = 1

## Distanta (m) de la inceputul benzii pana la bara. Se alege cu
## `tools/ProbeGateSite.tscn` (PROFILUL GURII: primul corp de coliziune la
## stanga/dreapta) si cu maturarea din ProbeRace (`probe_gate_watch.gd`): bara
## sta unde banda e deja un CULOAR — pereti, o poarta de decor — iar stalpii
## (`post_margin_m`) se lipesc de fata lor. NU la primul punct iesit de pe
## asfalt: acolo masinile care taie coltul dinspre sosea trec la 10-14 m de axa
## benzii, iar un stalp pus in gol a dat 6 ejectari la 28-35 m/s in 16 curse
## (Kyoto, 19,5 m).
@export_range(0.0, 500.0, 0.5, "suffix:m") var mouth_dist_m: float = 15.0

## Sensul: deschisa implicit („usa trantita") sau inchisa implicit („podul
## coborat"). Starea NE-implicita e cea temporara, ceruta de placa.
@export var default_open: bool = true

## Avertismentul dinaintea coborarii (s): `shortcut_open()` e fals de la
## primul cadru al lui. Cat de devreme afla AI-ul (si jucatorul) ca se inchide.
@export_range(0.2, 6.0, 0.1, "suffix:s") var warn_s: float = 1.5

## Avertismentul dinaintea urcarii (s), la „podul coborat": lampa clipeste,
## bara inca jos. E si ce-l tine pe lider sa nu-si prinda singur podul.
@export_range(0.0, 6.0, 0.1, "suffix:s") var open_warn_s: float = 1.0

## Cat dureaza miscarea barei (s), in ambele sensuri.
@export_range(0.2, 3.0, 0.05, "suffix:s") var move_s: float = 0.6

## Raza (m) in jurul barei in care o masina — pe orice ruta — opreste
## coborarea. Plasa euclidiana peste testul pe ruta, pentru masina impinsa
## lateral pe banda fara sa fi fost comutata pe ea.
@export_range(1.0, 20.0, 0.5, "suffix:m") var clear_radius_m: float = 5.0

## Cat de departe inainte de furca (m, pe bucla) o masina tine bara sus: poate
## ajunge la bara inainte ca ea sa termine coborarea. Masina care trece pe
## langa furca pe bucla o tine sus ~1 s; asta e pretul regulii.
@export_range(0.0, 100.0, 1.0, "suffix:m") var approach_clear_m: float = 25.0

## Zona de decizie (m, pe bucla, INAINTE de furca): cat e cineva aici (sau in
## primii `mouth_dist_m` + 10 m de dupa furca), `shortcut_open()` nu-si schimba
## valoarea. 60 = `Track.BRANCH_SNAP_RANGE` (45) + 15 m marja; vezi antetul.
@export_range(0.0, 200.0, 1.0, "suffix:m") var decide_zone_m: float = 60.0

## Cat cere o inchidere TEMPORARA (usa trantita) sa astepte gura libera
## inainte sa renunte (s). Fara el, un pluton lipit ar tine scurtatura
## „inchisa" pentru AI fara ca bara sa coboare vreodata.
@export_range(1.0, 30.0, 0.5, "suffix:s") var close_patience_s: float = 6.0

## Gabaritul barei.
@export_range(0.8, 3.0, 0.05, "suffix:m") var panel_height_m: float = 1.6
## Cat de sus sta marginea de jos a barei ridicate (m).
@export_range(2.0, 8.0, 0.1, "suffix:m") var clearance_m: float = 3.4
## Golul dintre muchia benzii si fata interioara a stalpului (m).
@export_range(0.0, 2.0, 0.05, "suffix:m") var post_margin_m: float = 0.3
## Catarg peste stalpul din stanga (m), cu lampa in varf. Unde bara sta intr-un
## culoar cu pereti (tunelul de torii din Kyoto, pereti de 6 m), bara nu se vede
## de pe sosea pana la furca (ProbeGateSite la 1 m: 1,3 s), dar o lampa la
## ~7,8 m se vede de la 276 m (9 s, cabina) — semnalul e ce citeste cine decide.
@export_range(0.0, 6.0, 0.1, "suffix:m") var lamp_mast_m: float = 0.0
## Lampa de pe stalp. Pe Angkor stalpii stau in trunchiul portii-copac, iar
## lampa (la ~6,25 m) intra in piatra si in radacini — captura de joc n-o
## arata deloc; semnalul de acolo e repetitorul de la furca ([GateRepeater]).
@export var show_lamp: bool = true

## SABOTAJ DE SONDA, nu de joc (`tools/probe_trigger_gate.gd`; memoria
## `garda-circulara-propria-functie`): „orb" coboara peste masini, „tarziu"
## tine `shortcut_open()` adevarat pana la zid, „inert" ignora contratimpul si
## turul ghidat, „zona" rasuceste decizia peste masinile din zona de decizie.
## Gol = jocul.
@export var debug_sabotage: StringName = &""

## Semnalul, acelasi pe lampa barierei si pe repetitor ([GateRepeater]):
## sloturile becurilor (0 = deschis, 1 = rosu) si starile citite de pe ecran.
## Verdele e REEF_SHALLOW (#54BFB8), nu CACTUS_GREEN (#5B7C34): oliv-ul se
## pierdea in frunzis, iar turcoazul fata de rosu se desparte si pentru cine
## nu deosebeste rosu de verde.
const SIGNAL_SLOTS: Array[int] = [Palette.REEF_SHALLOW, Palette.CAR_RED]
const SIG_OFF: int = -1
const SIG_GREEN: int = 0
const SIG_RED_BLINK: int = 1
const SIG_RED: int = 2
const SIG_GREEN_BLINK: int = 3

const POST_W: float = 0.5
const PANEL_DEPTH: float = 0.3
const STRIPES: int = 6

var closes: int = 0
var opens: int = 0

var _state: State = State.OPEN
var _t: float = 0.0
var _hold: float = 0.0
var _hold_req: float = 0.0
var _patience: float = 0.0
var _drop: float = 0.0
var _placed: bool = false
var _track: Track = null
var _track_searched: bool = false
var _frame: Node3D = null
var _panel_vis: Node3D = null
var _panel_shape: CollisionShape3D = null
var _lamp: HazardLamp = null
var _bar_half: float = 3.5
var _wall_on: bool = false
var _frozen: bool = false


## Contratimp de cariera sau tur ghidat: lumea trebuie sa fie aceeasi la
## fiecare incercare, deci bariera sta deschisa si placa nu face nimic.
static func inert_now() -> bool:
	return Career.is_time_trial() or GameState.tutorial_run


func _ready() -> void:
	add_to_group(Track.BRANCH_GATE_GROUP)
	_state = State.OPEN if default_open else State.CLOSED
	_drop = 0.0 if default_open else 1.0
	_place.call_deferred()


func _find_track() -> Track:
	if _track_searched:
		return _track
	_track_searched = true
	var n: Node = get_parent()
	while n != null:
		if n is Track:
			_track = n as Track
			break
		n = n.get_parent()
	return _track


## Pozitia REALA din ruta coapta; reincearca pe cadrul urmator daca ruta
## inca nu exista (acelasi motiv ca AlleyGate._place).
func _place() -> void:
	if not is_inside_tree():
		return
	var track := _find_track()
	if track == null or track.routes.size() <= branch_index \
			or track.route_at(branch_index).baked.is_empty():
		get_tree().process_frame.connect(_place, CONNECT_ONE_SHOT)
		return
	var route := track.route_at(branch_index)
	var idx := _index_at(route, mouth_dist_m)
	var n := route.baked.size()
	var a := route.baked[maxi(idx - 1, 0)]
	var b := route.baked[mini(idx + 1, n - 1)]
	var dir := b - a
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	_bar_half = route.half_width + post_margin_m
	_frame = Node3D.new()
	_frame.name = "Cadru"
	add_child(_frame)
	# Local -Z pe directia benzii, X de-a latul ei.
	_frame.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), route.baked[idx])
	_build()
	_placed = true
	_apply_visual()


static func _index_at(r: TrackRoute, dist_m: float) -> int:
	for i in r.dists.size():
		if r.dists[i] >= dist_m:
			return i
	return maxi(r.dists.size() - 1, 0)


## Indicele de pe BUCLA (inchisa) la `metres` metri de `from_idx`, masurati pe
## polilinie (negativ = inapoi). NU `metres / curve.bake_interval`: pe bucla
## punctele coapte stau la ~2,0 m (Kyoto 2135 m / 1065, Angkor 2681 m / 1338),
## nu la `bake_interval` (3 m), deci impartirea punea placa „la 40 m inainte de
## furca" la 26 m si repetitorul „la 25 m" la 16 m (masurat, runda 2).
static func loop_index_from(r: TrackRoute, from_idx: int, metres: float) -> int:
	var n := r.baked.size()
	if n < 2:
		return 0
	var i := ((from_idx % n) + n) % n
	var step := 1 if metres >= 0.0 else -1
	var left := absf(metres)
	for _k in n:
		var j := ((i + step) % n + n) % n
		var seg := r.baked[i].distance_to(r.baked[j])
		if seg >= left:
			# Cel mai apropiat dintre cele doua capete ale segmentului.
			return j if seg - left < left else i
		left -= seg
		i = j
	return i


func _build() -> void:
	var post_h := clearance_m + panel_height_m + 0.3
	var posts := StaticBody3D.new()
	posts.name = "StalpiBariera"
	_frame.add_child(posts)
	for sx: float in [-1.0, 1.0]:
		var x := sx * (_bar_half + POST_W * 0.5)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(POST_W, post_h, POST_W)
		shape.shape = box
		shape.position = Vector3(x, post_h * 0.5, 0.0)
		posts.add_child(shape)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-1.0, 1.0]:
		var x := sx * (_bar_half + POST_W * 0.5)
		PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3(x, post_h * 0.5, 0.0)),
			Vector3(POST_W, post_h, POST_W), Palette.CONCRETE)
	# Grinda de sus: cadrul se citeste ca POARTA de departe, nu ca doi stalpi.
	PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3(0.0, post_h + 0.15, 0.0)),
		Vector3((_bar_half + POST_W) * 2.0 + 0.4, 0.3, POST_W + 0.1), Palette.RUST_METAL)
	if lamp_mast_m > 0.0:
		# Catargul: tija subtire peste grinda, pe stalpul din stanga.
		PaletteBox.add(st, Transform3D(Basis.IDENTITY,
			Vector3(-(_bar_half + POST_W * 0.5), post_h + 0.3 + lamp_mast_m * 0.5, 0.0)),
			Vector3(0.18, lamp_mast_m, 0.18), Palette.RUST_METAL)
	var frame_mi := PaletteBox.emit(st, "CadruBariera")
	if frame_mi != null:
		_frame.add_child(frame_mi)

	# Bara: dungi rosu/alb, de-a latul intregii benzi, pana in stalpi.
	_panel_vis = Node3D.new()
	_panel_vis.name = "Bara"
	_frame.add_child(_panel_vis)
	var pst := SurfaceTool.new()
	pst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := _bar_half * 2.0
	var seg := w / float(STRIPES)
	for k in STRIPES:
		var x := -_bar_half + seg * (float(k) + 0.5)
		PaletteBox.add(pst, Transform3D(Basis.IDENTITY, Vector3(x, panel_height_m * 0.5, 0.0)),
			Vector3(seg, panel_height_m, PANEL_DEPTH),
			Palette.KERB_RED if k % 2 == 0 else Palette.FOAM_WHITE)
	var panel_mi := PaletteBox.emit(pst, "BaraDungi")
	if panel_mi != null:
		_panel_vis.add_child(panel_mi)

	# Coliziunea barei sta FIXA in pozitia de jos; doar se aprinde/stinge.
	var wall := StaticBody3D.new()
	wall.name = "BaraBariera"
	_frame.add_child(wall)
	_panel_shape = CollisionShape3D.new()
	var pbox := BoxShape3D.new()
	# 10 cm sub cota drumului: pe o banda in panta, bara nu lasa fanta jos.
	pbox.size = Vector3(w, panel_height_m + 0.1, PANEL_DEPTH)
	_panel_shape.shape = pbox
	_panel_shape.position = Vector3(0.0, (panel_height_m - 0.1) * 0.5, 0.0)
	_panel_shape.disabled = true
	wall.add_child(_panel_shape)

	if show_lamp:
		_lamp = HazardLamp.new()
		_lamp.slots = SIGNAL_SLOTS
		_lamp.bulb_size = 0.45
		_lamp.spacing = 0.6
		_lamp.position = Vector3(-(_bar_half + POST_W * 0.5), lamp_height(), 0.0)
		_frame.add_child(_lamp)
	_set_wall(_state == State.CLOSED or _state == State.WARN_OPEN)


# ------------------------------------------------------------- comenzile

## Inchide bariera pentru `seconds`. Pe o poarta deschisa implicit e
## inchiderea temporara a „usii trantite" (timpul curge de cand e JOS); pe una
## inchisa implicit grabeste intoarcerea la inchis.
func close_for(seconds: float = 8.0) -> void:
	if not _placed or _inert():
		return
	match _state:
		State.OPEN, State.OPENING:
			_hold_req = seconds
			_patience = close_patience_s
			# OPENING are `shortcut_open()` deja fals: nimic de rasucit.
			if _state == State.OPENING or _zone_is_clear():
				_enter(State.WARN_CLOSE)
			else:
				_enter(State.WAIT_CLOSE)
		State.WAIT_OPEN:
			# Inca inchis pentru decizie: avertismentul poate porni pe loc.
			_hold_req = seconds
			_patience = close_patience_s
			_enter(State.WARN_CLOSE)
		State.WAIT_CLOSE, State.WARN_CLOSE, State.CLOSING:
			_hold_req = maxf(_hold_req, seconds)
		State.CLOSED:
			_hold = maxf(_hold, seconds)
		State.WARN_OPEN:
			_enter(State.CLOSED)
			_hold = seconds


## Deschide bariera pentru `seconds` (timpul curge de cand e SUS de tot). Pe
## „podul coborat" e fereastra pentru urmaritori; o a doua apasare o prelungeste.
func open_for(seconds: float = 6.0) -> void:
	if not _placed or _inert():
		return
	match _state:
		State.CLOSED:
			_hold_req = seconds
			_enter(State.WARN_OPEN)
		State.WARN_OPEN, State.OPENING, State.WAIT_OPEN:
			_hold_req = maxf(_hold_req, seconds)
		State.OPEN:
			_hold = maxf(_hold, seconds)
		State.WAIT_CLOSE:
			# Decizia n-a fost rasucita inca: inchiderea se anuleaza pe loc.
			_hold = seconds
			_enter(State.OPEN)
		State.WARN_CLOSE, State.CLOSING:
			# Fara coliziune inca: ramane deschisa. Daca apucase sa coboare,
			# urca intai — `shortcut_open()` minte daca bara e pe jumatate jos.
			_hold_req = seconds
			if _drop > 0.0:
				_enter(State.OPENING)
			else:
				_arrive_open()


# ------------------------------------------------------------- contractul

## Citit de Track.branch_is_open (grupul BRANCH_GATE_GROUP): adevarat DOAR cu
## bara sus de tot si fara niciun avertisment in curs.
func shortcut_open() -> bool:
	if debug_sabotage == &"tarziu":
		return not _wall_on
	return _state == State.OPEN or _state == State.WAIT_CLOSE


## Citit de Track.branch_is_passable: se poate conduce pe banda cat bara n-are
## coliziune (vezi antetul).
func lane_passable() -> bool:
	return not _wall_on


func state() -> int:
	return _state


## Are bara coliziune ACUM? (sonde)
func wall_on() -> bool:
	return _wall_on


## Cadrul barei: origine pe axa benzii, -Z in lungul ei, X de-a latul (sonde).
func bar_transform() -> Transform3D:
	return _frame.global_transform if _frame != null else global_transform


## Inaltimea lampii peste drum (m), pentru masuratoarea de vizibilitate.
func lamp_height() -> float:
	return clearance_m + panel_height_m + 0.3 + 0.95 + lamp_mast_m


func bar_half_width() -> float:
	return _bar_half


func is_placed() -> bool:
	return _placed


func _inert() -> bool:
	if debug_sabotage == &"inert":
		return false
	return inert_now()


# ------------------------------------------------------------- ceasul

func _physics_process(delta: float) -> void:
	if not _placed or _frozen:
		return
	if _inert():
		if _state != State.OPEN or _drop > 0.0 or _wall_on:
			_state = State.OPEN
			_drop = 0.0
			_set_wall(false)
			state_changed.emit(_state)
		_update_lamp()
		_apply_visual()
		return
	_t += delta
	match _state:
		State.OPEN:
			if not default_open:
				_hold -= delta
				if _hold <= 0.0:
					_patience = INF
					_enter(State.WARN_CLOSE if _zone_is_clear() else State.WAIT_CLOSE)
		State.WAIT_CLOSE:
			if _tick_patience(delta):
				return
			if _zone_is_clear():
				_enter(State.WARN_CLOSE)
		State.WAIT_OPEN:
			if _zone_is_clear():
				_hold = _hold_req if not default_open else 0.0
				_enter(State.OPEN)
		State.WARN_CLOSE:
			if _tick_patience(delta):
				return
			if _t >= warn_s and _mouth_is_clear():
				_enter(State.CLOSING)
		State.CLOSING:
			if _tick_patience(delta):
				return
			if _mouth_is_clear():
				_drop += delta / move_s
				if _drop >= 1.0:
					_drop = 1.0
					_hold = _hold_req
					closes += 1
					_enter(State.CLOSED)
					AudioManager.play_sfx_at(&"metal_hit", _frame.global_position,
						0.7, AudioManager.hazard_db - 3.0, 2)
			else:
				# Cineva a intrat in gura: bara urca inapoi si asteapta.
				_drop = maxf(_drop - delta / move_s, 0.0)
				if _drop <= 0.0:
					_state = State.WARN_CLOSE
		State.CLOSED:
			if default_open:
				_hold -= delta
				if _hold <= 0.0:
					_enter(State.OPENING)
		State.WARN_OPEN:
			if _t >= open_warn_s:
				_enter(State.OPENING)
		State.OPENING:
			_drop -= delta / move_s
			if _drop <= 0.0:
				_drop = 0.0
				opens += 1
				_arrive_open()
	_update_lamp()
	_apply_visual()


## Inchiderea temporara care nu-si gaseste gura libera renunta dupa
## `close_patience_s`. Intoarce true daca a renuntat.
func _tick_patience(delta: float) -> bool:
	if not default_open:
		return false
	_patience -= delta
	if _patience > 0.0:
		return false
	if _state == State.WAIT_CLOSE:
		# Decizia nu fusese rasucita: ramane pur si simplu deschisa.
		_enter(State.OPEN)
	elif _drop > 0.0:
		_enter(State.OPENING)
	else:
		_arrive_open()
	return true


## Bara e sus de tot dupa o stare in care `shortcut_open()` era fals: devine
## adevarat doar cu zona de decizie goala (altfel WAIT_OPEN). Fereastra
## „podului" curge de aici, nu de la urcare.
func _arrive_open() -> void:
	if _zone_is_clear():
		_hold = _hold_req if not default_open else 0.0
		_enter(State.OPEN)
	else:
		_enter(State.WAIT_OPEN)


func _enter(s: State) -> void:
	_state = s
	_t = 0.0
	if s == State.WARN_CLOSE or s == State.WARN_OPEN:
		AudioManager.play_sfx_at(&"crossing_bell", _frame.global_position,
			1.0, AudioManager.hazard_db, 2, 0.0)
	_set_wall(s == State.CLOSED or s == State.WARN_OPEN)
	state_changed.emit(s)


## Coliziunea barei. `set_deferred`: schimbarea poate veni din pasul de fizica.
## `_wall_on` se muta imediat, deci contractul (`shortcut_open`,
## `lane_passable`) nu are niciun cadru in care sa minta.
func _set_wall(on: bool) -> void:
	_wall_on = on
	if _panel_shape != null:
		_panel_shape.set_deferred("disabled", not on)


func _update_lamp() -> void:
	if _lamp != null:
		apply_signal(_lamp, signal_state(), signal_blink_on())


## Ce arata semnalul ACUM (lampa barierei si repetitorul citesc de aici):
## verde = deschis pentru decizie, rosu clipind = se inchide (sau, la pod,
## urmeaza sa se deschida), rosu = inchis, verde clipind = urca / asteapta
## zona de decizie, stins = inerta.
func signal_state() -> int:
	if _inert():
		return SIG_OFF
	match _state:
		State.OPEN, State.WAIT_CLOSE:
			# WAIT_CLOSE: inca deschis pentru oricine hotaraste acum.
			return SIG_GREEN
		State.WARN_CLOSE, State.CLOSING, State.WARN_OPEN:
			return SIG_RED_BLINK
		State.CLOSED:
			return SIG_RED
	return SIG_GREEN_BLINK


func signal_blink_on() -> bool:
	return fmod(_t, 0.5) < 0.25


## Aprinde o lampa cu sloturile `SIGNAL_SLOTS` dupa un semnal.
static func apply_signal(lamp: HazardLamp, sig: int, blink_on: bool) -> void:
	match sig:
		SIG_GREEN:
			lamp.set_lit(0)
		SIG_RED_BLINK:
			lamp.blink(1, blink_on)
		SIG_RED:
			lamp.set_lit(1)
		SIG_GREEN_BLINK:
			lamp.blink(0, blink_on)
		_:
			lamp.set_lit(-1)


## CAPTURA, nu joc (`tools/snapshot.gd --gate-state=`): pune bariera intr-o
## stare si ii opreste ceasul, ca imaginea sa arate exact starea ceruta.
## `open` = sus, verde; `warn` = sus, rosu clipind (aprins); `closed` = jos, rosu.
func debug_pose(kind: StringName) -> void:
	_frozen = true
	_t = 0.0
	match kind:
		&"closed":
			_state = State.CLOSED
			_drop = 1.0
			_set_wall(true)
		&"warn":
			_state = State.WARN_CLOSE
			_drop = 0.0
			_set_wall(false)
		_:
			_state = State.OPEN
			_drop = 0.0
			_set_wall(false)
	_update_lamp()
	_apply_visual()


func _apply_visual() -> void:
	if _panel_vis == null:
		return
	# Coborarea cu frana la capat (ease out): bara „cade" si se aseaza.
	var k := 1.0 - (1.0 - _drop) * (1.0 - _drop)
	_panel_vis.position.y = lerpf(clearance_m, 0.0, k)


# ------------------------------------------------------------- gura libera

## Nimeni care ar putea fi sub bara cand termina coborarea. Trei intrebari,
## oricare blocheaza: pe banda intre furca si bara (+3 m), pe bucla in ultimii
## `approach_clear_m` inainte de furca, si oricine la `clear_radius_m` de bara.
func _mouth_is_clear() -> bool:
	if debug_sabotage == &"orb":
		return true
	var track := _find_track()
	if track == null or not is_inside_tree():
		return true
	var branch := track.route_at(branch_index)
	var main := track.route_at(0)
	var approach_frac := approach_clear_m / maxf(main.length(), 1.0)
	var inv := bar_transform().affine_inverse()
	for node in get_tree().get_nodes_in_group(&"cars"):
		var c := node as Car
		if c == null:
			continue
		var local := inv * c.global_position
		var dx := maxf(absf(local.x) - _bar_half, 0.0)
		if Vector2(dx, local.z).length() < clear_radius_m:
			return false
		if c.route == branch_index and branch != null and not branch.dists.is_empty():
			var d: float = branch.dists[clampi(c.road_index, 0, branch.dists.size() - 1)]
			if d <= mouth_dist_m + 3.0:
				return false
		elif c.route == 0:
			var f := track.frac_at(c.road_index, 0)
			if fposmod(branch.entry_frac - f, 1.0) <= approach_frac:
				return false
	return true


## Zona de decizie goala: nicio masina pe bucla intre `decide_zone_m` inainte
## de furca si `mouth_dist_m` + 10 m dupa ea (acolo bucla si banda sunt inca
## lipite, iar `resolve_route` comuta pe proximitate). Vezi antetul.
func _zone_is_clear() -> bool:
	if debug_sabotage == &"zona":
		return true
	var track := _find_track()
	if track == null or not is_inside_tree():
		return true
	var branch := track.route_at(branch_index)
	var main_len := maxf(track.route_at(0).length(), 1.0)
	var ahead_frac := decide_zone_m / main_len
	var behind_frac := (mouth_dist_m + 10.0) / main_len
	for node in get_tree().get_nodes_in_group(&"cars"):
		var c := node as Car
		if c == null or c.route != 0:
			continue
		var f := track.frac_at(c.road_index, 0)
		if fposmod(branch.entry_frac - f, 1.0) <= ahead_frac \
				or fposmod(f - branch.entry_frac, 1.0) <= behind_frac:
			return false
	return true
