extends Node
## Alegerea („focus") in meniuri pentru tastatura si maneta.
##
## Un meniu de touch nu are nevoie de un buton „ales": apesi unde vrei. Cu
## maneta sau cu sagetile, in schimb, exista mereu UN buton ales (chenarul), pe
## care A / Enter il apasa si din care crucea / stick-ul / sagetile pleaca spre
## vecini. Godot stie sa mute alegerea intre vecini, dar NU alege singur primul
## buton: fara nimic ales, sagetile nu fac nimic.
##
## De asta se ocupa nodul acesta, intr-un singur loc pentru toate ecranele:
##   - tine minte felul ultimului input (`pad_mode`): tastatura / maneta sau
##     deget / mouse;
##   - cat timp e tastatura / maneta si niciun buton nu e ales, il alege pe cel
##     IMPLICIT al ecranului de deasupra (`mark_default`);
##   - pe deget / mouse nu alege nimic: pe touch jocul arata exact ca inainte.
##
## Un ecran isi marcheaza butonul implicit o data, la constructie. Daca peste el
## se deschide o foaie (invitatie, CHOOSE DRIVER), implicitul ei castiga — e mai
## jos in arbore — iar ecranul de dedesubt se scoate din joc cu `trap`, ca
## sagetile sa nu coboare pe butoanele lui.

const DEFAULT_GROUP := &"pad_focus_default"
## Chenarul alegerii: alb cu margine inchisa, ca sa se vada si pe hartia
## deschisa a meniului, si pe panourile inchise. Alb, nu galben: in garaj rama
## galbena inseamna deja „masina din vitrina".
const RING_COLOR := Color(1.0, 1.0, 1.0, 1.0)
const RING_EDGE := Color(0.05, 0.08, 0.15, 1.0)
const RING_WIDTH := 4.0
const RING_EDGE_WIDTH := 3.0
## Cat iese chenarul in afara butonului.
const RING_GROW := 7.0
const RING_RADIUS := 14.0
## Peste orice meniu (HUD-ul e pe 1), dar SUB ecranul de incarcare (100): altfel
## chenarul butonului RACE ar ramane desenat peste cortina cat se incarca pista.
const RING_LAYER := 90
const NAV_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right",
	&"ui_accept", &"ui_focus_next", &"ui_focus_prev"]

## True dupa o sageata / cruce / stick / Enter / A; fals dupa o atingere sau un
## clic. De aici se hotaraste daca un ecran nou isi arata alegerea.
var pad_mode: bool = false
## Fals stinge chenarul (sonda il foloseste ca sabotaj).
var ring_enabled: bool = true

var _ring: Control
var _ring_rect := Rect2()


func _ready() -> void:
	# Si in pauza: lista din pauza se navigheaza cu jocul oprit.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Chenarul se deseneaza AICI, peste orice ecran, nu in stilul fiecarui
	# buton: jumatate din ecrane isi stinsesera stilul de focus (pe touch nu
	# avea ce arata), iar celelalte aveau un contur subtire, de negasit de pe
	# canapea. Un singur chenar, la fel peste tot, numai cu tastatura / maneta.
	var layer := CanvasLayer.new()
	layer.layer = RING_LAYER
	add_child(layer)
	_ring = Control.new()
	_ring.name = "PadFocusRing"
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.focus_mode = Control.FOCUS_NONE
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.visible = false
	_ring.draw.connect(_draw_ring)
	layer.add_child(_ring)


## Dreptunghiul chenarului desenat acum in jurul lui `control`, in coordonatele
## ecranului; gol daca nu se deseneaza niciunul.
func ring_rect_on(control: Control) -> Rect2:
	if control == null or not _ring.visible or _focus_owner() != control:
		return Rect2()
	return _ring_rect


## `control` e butonul de pe care porneste alegerea pe ecranul lui.
func mark_default(control: Control) -> void:
	control.add_to_group(DEFAULT_GROUP)


func unmark_default(control: Control) -> void:
	if control.is_in_group(DEFAULT_GROUP):
		control.remove_from_group(DEFAULT_GROUP)


## Scoate (sau repune) din navigare tot ce e sub `root`: ecranul peste care s-a
## deschis o foaie. Butoanele lui raman pe ecran si se pot atinge, dar sagetile
## nu mai ajung la ele.
func trap(root: Control, on: bool) -> void:
	root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if on \
		else Control.FOCUS_BEHAVIOR_INHERITED


## O foaie modala care e COPILUL ecranului peste care se deschide (invitatia,
## CHOOSE DRIVER, foaia pistei): ecranul iese din navigare, foaia ramane.
func open_modal(sheet: Control) -> void:
	var under := sheet.get_parent() as Control
	if under != null:
		trap(under, true)
	sheet.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED


func close_modal(sheet: Control) -> void:
	var under := sheet.get_parent() as Control
	if under != null:
		trap(under, false)


## Butonul implicit al ecranului de deasupra: ultimul marcat, in ordinea
## arborelui, care se vede si poate fi ales. Null daca nu e niciunul (in cursa).
func default_target() -> Control:
	var best: Control = null
	for node in get_tree().get_nodes_in_group(DEFAULT_GROUP):
		var c := node as Control
		if c == null or not c.is_visible_in_tree():
			continue
		if c.get_focus_mode_with_override() == Control.FOCUS_NONE:
			continue
		if c is BaseButton and (c as BaseButton).disabled:
			continue
		best = c
	return best


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		pad_mode = false
		return
	if not _is_nav_press(event):
		return
	pad_mode = true
	if get_viewport().gui_get_focus_owner() != null:
		return
	# Nimic ales: prima apasare doar ALEGE butonul implicit, nu il si apasa si
	# nu sare peste el — de aceea evenimentul se opreste aici.
	var target := default_target()
	if target != null:
		target.grab_focus()
		get_viewport().set_input_as_handled()


## Alegerea se pierde cand butonul ales dispare (ecranul se inchide, lista se
## reface). Cu maneta in mana, urmatorul ecran isi arata alegerea singur.
func _process(_delta: float) -> void:
	if pad_mode and get_viewport().gui_get_focus_owner() == null:
		var target := default_target()
		if target != null:
			target.grab_focus()
	_update_ring()


func _focus_owner() -> Control:
	return get_viewport().gui_get_focus_owner()


func _update_ring() -> void:
	var chosen := _focus_owner()
	var rect := Rect2()
	if ring_enabled and pad_mode and chosen != null and chosen.is_visible_in_tree():
		rect = _visible_rect(chosen)
	var shown := rect.size.x > 1.0 and rect.size.y > 1.0
	if shown:
		rect = rect.grow(RING_GROW)
	if shown != _ring.visible or rect != _ring_rect:
		_ring.visible = shown
		_ring_rect = rect
		_ring.queue_redraw()
	if shown:
		# Respira usor, ca ochiul sa-l gaseasca dupa ce ai intors privirea.
		var wave := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.006)
		_ring.modulate.a = lerpf(0.8, 1.0, wave)


## Partea din `control` care chiar se vede: taiata de listele derulante in care
## sta (un cartonas pe jumatate iesit din lista nu primeste chenar pe afara).
func _visible_rect(control: Control) -> Rect2:
	var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	var node := control.get_parent()
	while node != null:
		var c := node as Control
		if c != null and c.clip_contents:
			rect = rect.intersection(
				c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size))
		node = node.get_parent()
	return rect.abs()


func _draw_ring() -> void:
	var radius := minf(RING_RADIUS, minf(_ring_rect.size.x, _ring_rect.size.y) * 0.5)
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.border_color = RING_EDGE
	edge.set_border_width_all(int(RING_WIDTH + RING_EDGE_WIDTH * 2.0))
	edge.set_corner_radius_all(int(radius + RING_EDGE_WIDTH))
	edge.anti_aliasing = true
	_ring.draw_style_box(edge, _ring_rect.grow(RING_EDGE_WIDTH))
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = RING_COLOR
	line.set_border_width_all(int(RING_WIDTH))
	line.set_corner_radius_all(int(radius))
	line.anti_aliasing = true
	_ring.draw_style_box(line, _ring_rect)


func _is_nav_press(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventJoypadButton
			or event is InputEventJoypadMotion):
		return false
	for action in NAV_ACTIONS:
		if not event.is_action_pressed(action):
			continue
		# Stick-ul trimite evenimente cat se misca: conteaza doar trecerea
		# pragului (la fel face si Godot cand muta alegerea).
		if event is InputEventJoypadMotion and not Input.is_action_just_pressed(action):
			continue
		return true
	return false
