class_name SplitScreen
extends Control
## Ecranul impartit in doua, SUS / JOS (decizia dezvoltatorului, 18 dec 2026):
## omul 1 sus, omul 2 jos.
##
## Pista, masinile si fizica exista O DATA, in lumea ferestrei. Fiecare jumatate
## e un `SubViewport` — un al doilea „ecran" in memorie, cu camera lui — care
## deseneaza aceeasi lume (`world_3d` comun) din alt punct. Fereastra insasi nu
## mai deseneaza 3D (`disable_3d`), doar pune cele doua imagini una sub alta;
## altfel scena s-ar desena de trei ori.
##
## Camera omului 1 RAMANE in fereastra, nedesenata: de ea asculta sunetul si
## toate efectele care cauta „camera curenta" (`get_viewport().get_camera_3d()`).
## Jumatatea de sus o copiaza cadru de cadru (`mirror`).
##
## Cele doua imagini sunt `TextureRect`, nu `SubViewportContainer`: cu intinderea
## `canvas_items` a proiectului, containerul ar randa la 1280 px latime si ar
## mari imaginea pe un monitor mai mare. Aici fiecare vedere are exact pixelii
## jumatatii ei de fereastra (`_fit`).

## Cate vederi incap pe ecran.
const VIEWS: int = 2
## Linia dintre cele doua jumatati, in unitati de ecran.
const DIVIDER: float = 4.0
## O jumatate de ecran e de doua ori mai lata decat inalta fata de ecranul
## intreg. `fov`-ul camerei e cel VERTICAL, deci la aceeasi valoare campul
## orizontal ar sari de la ~100 la ~130 de grade si marginile s-ar intinde ca
## printr-un ochi de peste. Unghiul se strange cu factorul acesta.
const FOV_SCALE: float = 0.72
## HUD-ul unei jumatati se deseneaza micsorat: e gandit pentru 720 de unitati
## pe inaltime si are doar jumatate.
const HUD_SCALE: float = 0.72

var viewports: Array[SubViewport] = []
var _rects: Array[TextureRect] = []
var _mirror: Camera3D
var _source: Camera3D
var _was_3d_disabled: bool = false
var _ended: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Copia camerei se face dupa ce camerele s-au mutat in cadrul acesta.
	process_priority = 1000
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var window := get_viewport()
	var world := window.find_world_3d()
	for i in VIEWS:
		var view := SubViewport.new()
		view.name = "View%d" % (i + 1)
		view.world_3d = world
		view.gui_disable_input = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.size_2d_override_stretch = true
		# Aceleasi reglaje de calitate ca fereastra (GameState le pune pe ea).
		view.msaa_3d = window.msaa_3d
		view.screen_space_aa = window.screen_space_aa
		view.scaling_3d_mode = window.scaling_3d_mode
		view.scaling_3d_scale = window.scaling_3d_scale
		view.mesh_lod_threshold = window.mesh_lod_threshold
		view.positional_shadow_atlas_size = window.positional_shadow_atlas_size
		add_child(view)
		viewports.append(view)
		var rect := TextureRect.new()
		rect.name = "Half%d" % (i + 1)
		rect.texture = view.get_texture()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.anchor_right = 1.0
		rect.anchor_top = 0.5 * float(i)
		rect.anchor_bottom = 0.5 * float(i + 1)
		rect.offset_top = DIVIDER * 0.5 if i == 1 else 0.0
		rect.offset_bottom = -DIVIDER * 0.5 if i == 0 else 0.0
		add_child(rect)
		_rects.append(rect)
	_was_3d_disabled = window.disable_3d
	window.disable_3d = true
	window.size_changed.connect(_fit)
	_fit.call_deferred()


## Jumatatea de sus arata ce vede `source` (camera omului 1, ramasa in fereastra).
func mirror(source: Camera3D) -> void:
	_source = source
	_mirror = Camera3D.new()
	_mirror.name = "Mirror"
	viewports[0].add_child(_mirror)
	_mirror.current = true
	_copy_camera()


## Raportul latime / inaltime al unei jumatati (pentru incadrarea camerei).
func view_aspect() -> float:
	var size := _rects[0].size
	return size.x / maxf(size.y, 1.0)


## Vederile de dupa prima asculta si ele lumea (sunetul 3D), fiecare din camera
## ei. Prima nu: de la ea asculta deja fereastra, prin camera omului 1.
func listen(on: bool) -> void:
	for i in range(1, viewports.size()):
		viewports[i].audio_listener_enable_3d = on


## Sfarsitul cursei: podiumul si rezultatele sunt pe tot ecranul.
func end() -> void:
	if _ended:
		return
	_ended = true
	listen(false)
	get_viewport().disable_3d = _was_3d_disabled
	visible = false
	for view in viewports:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _exit_tree() -> void:
	if not _ended:
		get_viewport().disable_3d = _was_3d_disabled


func _process(_delta: float) -> void:
	_copy_camera()


func _copy_camera() -> void:
	if _mirror == null or _source == null or not is_instance_valid(_source):
		return
	_mirror.global_transform = _source.global_transform
	_mirror.fov = _source.fov
	_mirror.near = _source.near
	_mirror.far = _source.far
	_mirror.h_offset = _source.h_offset
	_mirror.v_offset = _source.v_offset


## Fiecare vedere primeste exact pixelii jumatatii ei de fereastra, iar HUD-ul
## ei un cadru de desen mai mare decat jumatatea (deci iese micsorat).
func _fit() -> void:
	if _ended:
		return
	var px := get_viewport().get_final_transform().get_scale()
	for i in viewports.size():
		var units := _rects[i].size
		if units.x < 2.0 or units.y < 2.0:
			continue
		viewports[i].size = Vector2i(maxi(roundi(units.x * px.x), 2),
			maxi(roundi(units.y * px.y), 2))
		viewports[i].size_2d_override = Vector2i(roundi(units.x / HUD_SCALE),
			roundi(units.y / HUD_SCALE))
