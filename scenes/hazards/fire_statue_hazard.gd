@tool
class_name FireStatueHazard
extends Node3D
## STATUIA CARE SCUIPA FOC (Angkor, templul vertical din F; cererea dezvoltatorului, 6 dec 2026:
## „fire spitting statues ... every 5 s they spit fire that flames their part of the track ...
## 4 of them in total, 2 on each side, and they intermittently fire").
##
## O statuie pe marginea drumului, cu o flacara de veghe in gura. O data pe ciclu flacara se
## umfla (telegraful), apoi un jet traverseaza PARTEA EI de drum si arde ce prinde. Cealalta
## parte ramane libera mereu: hazardul nu inchide drumul, iti ia linia.
##
## [b]De ce alterneaza partile.[/b] In templu drumul urca in spirala, mereu la dreapta. Statuile
## dinspre atrium bat pe interiorul elicei, adica pe linia rapida; cele din zid bat pe exterior,
## adica acolo unde te duce viteza. Intrebarea pe care o pune fiecare e deci una de pilotaj, nu de
## noroc: tii linia (daca gura e stinsa sau apuci sa treci in telegraf) sau schimbi culoarul, iar
## doua rafale la rand pe parti opuse fac un slalom. Telegraful e obligatoriu din acelasi motiv ca
## la arzatorul din Cappadocia: fara el n-ai ce decide.
##
## [b]Pedeapsa[/b] e cea a gheizerelor din Stromboli ([method Car.ignite]): masina ia foc
## cateva secunde, plafonul de viteza scade, bara de turbo se goleste. Ramai in cursa, pe roti,
## fara repunere. Pe deasupra jetul te impinge putin pe directia lui (o acceleratie, nu un
## impuls: aceeasi pentru orice masa).
##
## [b]Directia se deriva.[/b] Jetul pleaca pe -Z local al nodului: statuia se roteste in editor
## si scuipa vizibil incolo. Nodul sta la baza statuii, in afara drumului; [member jet_from] si
## [member jet_to] spun de unde pana unde arde, in metri de la nod.
##
## [b]AI onest.[/b] Statuia intra in grupul gheizerelor ([constant FireballGeyser.AI_GROUP]) si
## raspunde la aceleasi doua intrebari, [method safe_side] si [method ai_line_offset]: pilotul
## vede ceasul ca jucatorul (flacara care se umfla), cu timpul LUI de sosire, si trece pe partea
## cealalta doar cand jetul ar fi aprins la sosire. Zarul de nivel ([code]hazard_dice[/code]) se
## aplica la fel ca la orice hazard mobil. Pe deasupra statuia ii cere cititorului trei lucruri pe
## care gheizerele nu le cer (grupul „AI" de mai jos): sa priveasca pana la statuia urmatoare, sa-si
## mute linia din timp si sa ridice piciorul cat e inca pe partea care arde — fara ele pilotul
## vedea statuia si tot nu ajungea pe partea libera (brief §11.3).
##
## [b]Materiale[/b]: soclul pe atlas ([PaletteBox]), flacarile pe [method Palette.glow_material]
## cu UV-urile colapsate pe slotul lavei. Un singur material nou pe pista (cel de stralucire).

## Cat din viteza ramane plafonul cat arzi, si cata viteza pastrezi in clipa aprinderii. Aceleasi
## cifre ca la gheizere: e aceeasi pedeapsa, nu una noua de invatat.
const BURN_SPEED_FACTOR: float = 0.78
const BURN_KEEP_SPEED: float = 0.72
## Cat asteapta o masina pana poate fi aprinsa din nou de ACEEASI statuie.
const HIT_COOLDOWN: float = 1.2
## Raza efectiva a masinii (diagonala semi-gabaritului): zona prinde corpul, nu centrul.
const CAR_REACH: float = 2.2
## Cat de aproape de marginea drumului mai poate sta o masina pe asfalt.
const EDGE_KEEP: float = 0.9
const FLAME_SLOT: int = Palette.LAVA_ORANGE
const FLAME_SEGMENTS: int = 8

@export_group("Ritm")
## Ciclul complet. 5 s e cererea dezvoltatorului.
@export_range(1.5, 60.0, 0.1) var period: float = 5.0
## Cat se umfla flacara din gura INAINTE de jet. Sub ~0,7 s nu mai ai ce decide.
@export_range(0.2, 4.0, 0.05) var telegraph: float = 0.9
## Cat tine jetul.
@export_range(0.2, 4.0, 0.05) var blast: float = 1.4
## Decalajul in ciclu (0..1). Statuile de pe o parte a drumului bat pe 0, cele de pe cealalta pe
## 0,5: cand o parte arde, cealalta e stinsa.
@export_range(0.0, 1.0, 0.01) var phase: float = 0.0

@export_group("Jet")
## De unde incepe zona care arde, in metri de la nod pe -Z (marginea drumului).
@export_range(0.0, 10.0, 0.05) var jet_from: float = 1.8
## Pana unde arde (varful jetului).
@export_range(1.0, 20.0, 0.05) var jet_to: float = 6.8
## Cat de lat e jetul de-a lungul drumului.
@export_range(1.0, 8.0, 0.1) var jet_width: float = 3.2
## Inaltimea gurii peste nod.
@export_range(0.5, 5.0, 0.05) var mouth_height: float = 1.9

@export_group("Statuia")
## Soclul din cutii si vasul de jar. Stins cand statuia e un model care le are pe ale lui
## (`fire_kala_head.glb`, `fire_singha.glb`: vasul de bronz e in gura, sub flacara).
@export var plinth: bool = true
## Cat se apleaca flacara de veghe spre drum (0 = drept in sus, 1 = la 45 de grade inainte). Intr-un
## cap sculptat, flacara dreapta ar urca prin buza de sus; aplecata iese din gura.
@export_range(0.0, 2.0, 0.05) var pilot_lean: float = 0.0

@export_group("AI")
## Vezi [method ai_reach_m].
@export_range(10.0, 80.0, 0.5) var ai_reach: float = 44.0
## Vezi [method ai_full_at_m].
@export_range(0.0, 60.0, 0.5) var ai_full_at: float = 20.0
## Vezi [method ai_wrong_side_speed].
@export_range(5.0, 60.0, 0.5) var ai_wrong_side_ms: float = 21.0

@export_group("Pedeapsa")
@export_range(0.5, 8.0, 0.1) var burn_seconds: float = 2.6
## Acceleratia cu care jetul te impinge pe directia lui (m/s2), cat esti in el.
@export_range(0.0, 30.0, 0.5) var push_accel: float = 9.0

signal car_burned(car: Car)

## Pentru sonde: cate masini a aprins.
var burns: int = 0

var _clock: float = 0.0
var _started: bool = false
var _area: Area3D
var _pilot: MeshInstance3D
var _jet: MeshInstance3D
var _scorch: MeshInstance3D
## Bulgarii de foc ai rafalei si scanteile telegrafului (particule CPU, plafon mic: 4 statui).
var _blaze: CPUParticles3D
var _sparks: CPUParticles3D
## Materialul particulelor, comun tuturor statuilor de pe pista (un singur material nou).
static var _puff_mat: StandardMaterial3D
var _cooldown: Dictionary = {}
var _was_blasting: bool = false
var _was_telegraph: bool = false
var _idx_cache: int = -1
var _idx_cache_pos: Vector3 = Vector3.INF


func _ready() -> void:
	_build_plinth()
	_build_flames()
	_build_area()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	add_to_group(FireballGeyser.AI_GROUP)


# ------------------------------------------------------------------ ceasul

## Timpul in ciclu, 0..period. 0 = inceputul telegrafului.
func cycle_time() -> float:
	return fposmod(_clock + phase * period, period)


func is_telegraphing() -> bool:
	return cycle_time() < telegraph


func is_blasting() -> bool:
	return _blasting_at(cycle_time())


func _blasting_at(t: float) -> bool:
	return t >= telegraph and t < telegraph + blast


## Arde jetul intr-un moment din fereastra [code]ahead - margin .. ahead + margin[/code] secunde
## de acum incolo? Marja acopera eroarea de estimare a sosirii (franare, drift).
func blasts_within(ahead: float, margin: float) -> bool:
	var t0 := cycle_time() + maxf(ahead - margin, 0.0)
	var span := minf(ahead, margin) + margin
	# Fereastra [t0, t0 + span] atinge [telegraph, telegraph + blast] modulo perioada?
	var a := fposmod(t0 - telegraph, period)
	return a < blast or a + span >= period


# ------------------------------------------------------------- pentru AI

## Pe ce parte a drumului e liber peste `ahead` secunde: -1 stanga, +1 dreapta, 0 = nu conteaza
## (jetul va fi stins). Aceeasi intrebare ca [method FireballGeyser.safe_side].
func safe_side(ahead: float) -> float:
	if not blasts_within(ahead, 0.45):
		return 0.0
	return -road_side()


## Pe ce parte a drumului sta statuia: +1 dreapta sensului, -1 stanga, 0 fara pista.
func road_side() -> float:
	var t := _track()
	if t == null:
		return 0.0
	var r: TrackRoute = t.route_at(0)
	if r == null:
		return 0.0
	var idx: int = _road_idx(t)
	var off: Vector3 = global_position - t.point_at(idx)
	return signf(off.dot(r.side_at(idx)))


## De la cati metri (pe axa drumului) se uita pilotul la statuie. Mai mult decat raza gheizerelor
## (34 m nominali): statuile din templul vertical stau la 42 m una de alta si alterneaza partile, deci
## pilotul trebuie sa vada urmatoarea statuie chiar cand trece de cea dinainte.
func ai_reach_m() -> float:
	return ai_reach


## De la cati metri pilotul e deja cu TOATA linia pe partea libera (restul razei e rampa).
func ai_full_at_m() -> float:
	return ai_full_at


## Viteza (m/s) peste care pilotul nu trece cat e inca pe partea care arde: ridica piciorul ca sa
## poata schimba culoarul. Vezi `AIController._fireball_line`.
func ai_wrong_side_speed() -> float:
	return ai_wrong_side_ms


## De la cati metri de axa, pe partea libera, masina e in afara jetului (varful jetului + raza
## masinii). Sub atat, pilotul se socoteste inca pe partea care arde.
func ai_clear_lateral() -> float:
	return jet_tip_lateral() + CAR_REACH


## Cat de lateral sta sigur o masina pe partea libera, ca fractie din semilatime (unitatile lui
## `line` din AI). Se deriva din geometrie: culoarul liber tine de la varful jetului (plus raza
## masinii) pana la marginea drumului.
func ai_line_offset() -> float:
	var t := _track()
	if t == null:
		return 0.5
	var idx: int = _road_idx(t)
	var half: float = t.width_at(t.frac_at(idx))
	if half <= 0.0:
		return 0.5
	# Varful jetului fata de axa, pe partea opusa statuii (pozitiv = a trecut de axa).
	var tip := jet_tip_lateral()
	var lo := tip + CAR_REACH
	var hi := half - EDGE_KEEP
	if lo >= hi:
		return 0.0
	return clampf(((lo + hi) * 0.5) / half, 0.1, 0.92)


## Cat trece varful jetului de axa drumului, spre partea opusa statuii (negativ = se opreste
## inainte de axa). Sondele il folosesc pentru contractul „partea ei de drum".
func jet_tip_lateral() -> float:
	var t := _track()
	if t == null:
		return 0.0
	var idx: int = _road_idx(t)
	var r: TrackRoute = t.route_at(0)
	var side: Vector3 = r.side_at(idx)
	var tip: Vector3 = global_position + jet_dir() * jet_to
	var lat: float = (tip - t.point_at(idx)).dot(side)
	return -lat * road_side()


## Indexul de traseu al statuii, tinut minte cat nodul sta pe loc.
##
## `closest_index_global` scaneaza toata curba coapta, iar pilotii intreaba statuia in fiecare
## cadru cat sunt in raza ei (`ai_line_offset`, `ai_clear_lateral`): fara asta erau cinci scanari
## pe cadru de pilot, pentru un raspuns care nu se schimba.
func _road_idx(t: Track) -> int:
	var pos := global_position
	if _idx_cache < 0 or not pos.is_equal_approx(_idx_cache_pos):
		_idx_cache = t.closest_index_global(pos)
		_idx_cache_pos = pos
	return _idx_cache


## Directia jetului in lume (orizontala).
func jet_dir() -> Vector3:
	var d := -global_transform.basis.z
	d.y = 0.0
	return d.normalized()


func _track() -> Track:
	var n := get_parent()
	while n != null:
		if n is Track:
			return n as Track
		n = n.get_parent()
	return null


# ------------------------------------------------------------------ fizica

func _physics_process(delta: float) -> void:
	if not _started:
		_started = true
		_clock = 0.0
	else:
		_clock += delta
	var t := cycle_time()
	var tele := t < telegraph
	var blasting := _blasting_at(t)
	_animate(t, tele, blasting)
	if tele and not _was_telegraph:
		_sfx(&"turbo_whoosh", 1.7, -14.0)
	if blasting and not _was_blasting:
		_sfx(&"turbo_whoosh", 0.55, -3.0)
	_was_telegraph = tele
	_was_blasting = blasting
	for key: Variant in _cooldown.keys():
		var left := float(_cooldown[key]) - delta
		if left <= 0.0:
			_cooldown.erase(key)
		else:
			_cooldown[key] = left
	_area.monitoring = blasting
	if not blasting:
		return
	var dir := jet_dir()
	for b in _area.get_overlapping_bodies():
		var car := b as Car
		if car == null:
			continue
		# ACCELERATIE, nu impuls: aceeasi pentru orice masa (lectia arzatorului).
		car.apply_central_force(dir * push_accel * car.mass)
		if _cooldown.has(car):
			continue
		_cooldown[car] = HIT_COOLDOWN
		car.ignite(burn_seconds, BURN_SPEED_FACTOR, BURN_KEEP_SPEED)
		burns += 1
		car_burned.emit(car)


func _sfx(sfx_name: StringName, pitch: float, db: float) -> void:
	var manager := get_node_or_null(^"/root/AudioManager")
	# `has_method`: intr-o sonda pornita cu `--script` autoload-ul exista ca nod, dar fara scriptul lui.
	if manager != null and manager.has_method(&"play_sfx_at"):
		manager.call(&"play_sfx_at", sfx_name, global_position + Vector3.UP * mouth_height,
			pitch, db, 3, 0.03)


# ------------------------------------------------------------------ imagine

## Flacara de veghe palpaie; in telegraf creste; in jet, limba de foc se intinde pana la
## [member jet_to] si dara de pe asfalt arata ZONA.
func _animate(t: float, tele: bool, blasting: bool) -> void:
	if _pilot == null:
		return
	var flick := 1.0 + 0.18 * sin(_clock * 23.0) + 0.1 * sin(_clock * 37.0 + 1.3)
	var grow := 1.0
	if tele:
		grow = 1.0 + 2.2 * (t / maxf(telegraph, 0.01))
	elif blasting:
		grow = 2.6
	_pilot.scale = Vector3.ONE * (0.55 * grow * flick)
	_jet.visible = blasting
	if _blaze != null:
		# Bulgarii pornesc odata cu jetul si se opresc cu 0,25 s inainte de capatul lui: cei deja
		# iesiti isi termina zborul, deci focul se stinge din gura spre varf, ca un jet real.
		var k_b := (t - telegraph) / maxf(blast, 0.01)
		_blaze.emitting = blasting and k_b < 1.0 - 0.25 / maxf(blast, 0.01)
		_sparks.emitting = tele
	_scorch.visible = tele or blasting
	if blasting:
		var k := (t - telegraph) / maxf(blast, 0.01)
		# Iese repede (primele 12%), sta, se retrage pe ultimele 20%.
		var reach := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.8, 1.0, k))
		var wob := 1.0 + 0.08 * sin(_clock * 41.0)
		_jet.scale = Vector3(wob, wob, maxf(reach, 0.02))
	if _scorch.visible:
		# Dara pulseaza in telegraf (ceas), sta plina in jet.
		var pulse := 1.0 if blasting else 0.55 + 0.45 * absf(sin(t * TAU * 2.2))
		_scorch.scale = Vector3(pulse, 1.0, 1.0)


func _build_plinth() -> void:
	if not plinth:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Soclu in doua trepte si vasul de jar de sub gura. Statuia propriu-zisa (capul naga din
	# kit, pana la asset-ul ei) o aseaza generatorul pistei, in DecorManual.
	PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0)),
		Vector3(1.9, 0.6, 1.9), Palette.CONCRETE)
	PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.0)),
		Vector3(1.4, 0.5, 1.4), Palette.ROCK_LIGHT)
	PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3(0.0, mouth_height - 0.35, -0.75)),
		Vector3(0.7, 0.22, 0.7), Palette.VOLCANIC_BLACK)
	var mi := PaletteBox.emit(st, "Soclu")
	if mi != null:
		add_child(mi)


func _build_flames() -> void:
	var mat := Palette.glow_material(FLAME_SLOT, 2.6)
	# Flacara de veghe: con cu varful in sus, deasupra vasului.
	_pilot = MeshInstance3D.new()
	_pilot.name = "Veghe"
	_pilot.mesh = _cone_mesh(Vector3(0.0, 1.0, -pilot_lean).normalized(), 0.42, 1.5)
	_pilot.material_override = mat
	_pilot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pilot.position = Vector3(0.0, mouth_height - 0.2, -0.75)
	add_child(_pilot)
	# Jetul: con culcat pe -Z, de lungime 1 (scalat pe Z la `jet_to`), gros spre varf.
	var holder := Node3D.new()
	holder.name = "Jet"
	holder.position = Vector3(0.0, mouth_height, -0.75)
	add_child(holder)
	_jet = MeshInstance3D.new()
	_jet.name = "Limba"
	_jet.mesh = _jet_mesh(maxf(jet_to - 0.75, 1.0))
	_jet.material_override = mat
	_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jet.visible = false
	holder.add_child(_jet)
	# Dara de pe asfalt: placa subtire cat TOATA amprenta care arde (ce vezi aprins e ce te arde:
	# o dara mai ingusta decat zona de foc ar fi o lovitura pe nevazute).
	_scorch = MeshInstance3D.new()
	_scorch.name = "Dara"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := (jet_from + jet_to) * 0.5
	PaletteBox.add(st, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)),
		Vector3(jet_width, 0.05, jet_to - jet_from), FLAME_SLOT)
	_scorch.mesh = st.commit()
	_scorch.material_override = mat
	_scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scorch.position = Vector3(0.0, 0.12, -mid)
	_scorch.visible = false
	add_child(_scorch)
	_build_particles(holder)


## Focul cu particule (brief §11.7 punctul 2): bulgari low-poly care zboara din gura pe toata
## lungimea zonei care arde si se sting in fum, plus scanteile din telegraf. Limba din mesh ramane
## miezul jetului (citeste forma si de departe); bulgarii ii dau volum si miscare.
func _build_particles(holder: Node3D) -> void:
	if _puff_mat == null:
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.vertex_color_use_as_albedo = true
		_puff_mat.vertex_color_is_srgb = true
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Fara scriere in adancime (ca la flacarile masinii): bulgarii se suprapun fara sa se taie.
		_puff_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var reach := maxf(jet_to - 0.75, 1.0)
	_blaze = CPUParticles3D.new()
	_blaze.name = "Bulgari"
	_blaze.emitting = false
	_blaze.amount = 40
	_blaze.lifetime = 0.55
	# Pe -Z (directia jetului), cu viteza care duce bulgarele pana la varful zonei in ~0,45 s.
	_blaze.direction = Vector3(0.0, 0.0, -1.0)
	_blaze.spread = 9.0
	_blaze.initial_velocity_min = reach / 0.5
	_blaze.initial_velocity_max = reach / 0.4
	_blaze.damping_min = 4.0
	_blaze.damping_max = 7.0
	# Aerul cald urca; jetul se curbeaza putin in sus spre varf.
	_blaze.gravity = Vector3(0.0, 3.0, 0.0)
	_blaze.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_blaze.emission_sphere_radius = 0.25
	_blaze.scale_amount_min = 0.7
	_blaze.scale_amount_max = 1.3
	var grow := Curve.new()          # CPUParticles3D vrea Curve direct (vezi fumarole_hazard.gd)
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(0.35, 1.0))
	grow.add_point(Vector2(1.0, 1.5))
	_blaze.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.93, 0.55, 1.0))
	ramp.add_point(0.3, Color(1.0, 0.62, 0.14, 1.0))
	ramp.add_point(0.7, Color(0.85, 0.27, 0.08, 0.85))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.25, 0.2, 0.18, 0.0))
	_blaze.color_ramp = ramp
	_blaze.mesh = _puff_mesh(0.55)
	_blaze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(_blaze)

	_sparks = CPUParticles3D.new()
	_sparks.name = "Scantei"
	_sparks.emitting = false
	_sparks.amount = 10
	_sparks.lifetime = 0.7
	_sparks.direction = Vector3(0.0, 0.8, -1.0)
	_sparks.spread = 28.0
	_sparks.initial_velocity_min = 2.0
	_sparks.initial_velocity_max = 4.5
	_sparks.gravity = Vector3(0.0, -4.0, 0.0)
	_sparks.scale_amount_min = 0.6
	_sparks.scale_amount_max = 1.2
	var sramp := Gradient.new()
	sramp.set_color(0, Color(1.0, 0.85, 0.35, 1.0))
	sramp.set_color(1, Color(0.9, 0.3, 0.05, 0.0))
	_sparks.color_ramp = sramp
	_sparks.mesh = _puff_mesh(0.09)
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(_sparks)


## Bila low-poly pentru particule. Segmente EXPLICIT: implicitul (64x32) are 4.224 de triunghiuri
## (CLAUDE.md, regula sferei).
func _puff_mesh(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 6
	m.rings = 3
	m.material = _puff_mat
	return m


## Con cu baza in origine si varful la `height` pe `axis`. UV-urile pe slotul flacarii.
func _cone_mesh(axis: Vector3, radius: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := Palette.uv(FLAME_SLOT)
	var bs := _basis_along(axis)
	var tip := axis.normalized() * height
	for k in FLAME_SEGMENTS:
		var a0 := TAU * float(k) / float(FLAME_SEGMENTS)
		var a1 := TAU * float(k + 1) / float(FLAME_SEGMENTS)
		var p0 := bs * Vector3(cos(a0) * radius, sin(a0) * radius, 0.0)
		var p1 := bs * Vector3(cos(a1) * radius, sin(a1) * radius, 0.0)
		_tri(st, p0, p1, tip, uv)
		_tri(st, p1, p0, Vector3.ZERO, uv)
	return st.commit()


## Limba de foc: ingusta la gura, groasa spre varf, cu un bot rotunjit. De la z = 0 la z = -len.
func _jet_mesh(length: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := Palette.uv(FLAME_SLOT)
	var rings := [[0.0, 0.25], [0.35, 0.85], [0.8, 1.15], [1.0, 0.0]]
	# Miezul jetului: cam jumatate din latimea zonei care arde (`jet_width`), jos pe verticala.
	# Volumul il dau bulgarii (`_build_particles`), iar cat arde il arata dara de pe asfalt: o limba
	# plina cat toata zona iesea un poligon galben peste particule.
	var wide := jet_width * 0.5 / 1.15 * 0.55
	for i in rings.size() - 1:
		var z0: float = -float(rings[i][0]) * length
		var z1: float = -float(rings[i + 1][0]) * length
		var r0: float = rings[i][1]
		var r1: float = rings[i + 1][1]
		for k in FLAME_SEGMENTS:
			var a0 := TAU * float(k) / float(FLAME_SEGMENTS)
			var a1 := TAU * float(k + 1) / float(FLAME_SEGMENTS)
			var p00 := Vector3(cos(a0) * wide * r0, sin(a0) * r0 * 0.5, z0)
			var p01 := Vector3(cos(a1) * wide * r0, sin(a1) * r0 * 0.5, z0)
			var p10 := Vector3(cos(a0) * wide * r1, sin(a0) * r1 * 0.5, z1)
			var p11 := Vector3(cos(a1) * wide * r1, sin(a1) * r1 * 0.5, z1)
			_tri(st, p00, p10, p01, uv)
			if r1 > 0.001:
				_tri(st, p01, p10, p11, uv)
	return st.commit()


## Triunghi cu doua fete (flacara se vede din orice parte; materialul lumii taie spatele).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uv: Vector2) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-6:
		return
	n = n.normalized()
	for order: Array in [[a, b, c, n], [a, c, b, -n]]:
		for v: Vector3 in [order[0], order[1], order[2]]:
			st.set_normal(order[3])
			st.set_uv(uv)
			st.set_color(Color.WHITE)
			st.add_vertex(v)


func _basis_along(axis: Vector3) -> Basis:
	var z := axis.normalized()
	var x := z.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = z.cross(Vector3.RIGHT)
	x = x.normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


func _build_area() -> void:
	_area = Area3D.new()
	_area.name = "Foc"
	_area.monitoring = false
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(jet_width, 2.4, maxf(jet_to - jet_from, 0.5))
	shape.shape = box
	_area.add_child(shape)
	_area.position = Vector3(0.0, 1.2, -(jet_from + jet_to) * 0.5)
	add_child(_area)
