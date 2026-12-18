class_name SettingsPanel
extends PanelContainer
## Panou de setari refolosit in meniul principal si in pauza (port din 2D).
## Slidere mari (tinte de touch), salvare imediata la fiecare schimbare.

signal back_pressed
## Jucatorul a ales alta limba. Cine a deschis panoul reface ecranul (MainMenu
## isi reincarca scena), ca si textele compuse din cod sa iasa in limba noua.
signal language_changed

## Randul LANGUAGE. Din pauza e ascuns (HUD il stinge): o schimbare de limba
## acolo ar lasa cursa pe jumatate in limba veche (mesajele, rezultatele si
## numele deja compuse) pana la iesirea in meniu.
var show_language: bool = true

func _ready() -> void:
	_build()


## Reface panoul din setarile curente. Cheltuiala e nula (se intampla la o
## apasare de buton), iar alternativa ar fi sa tinem referinte la fiecare slider
## ca sa le putem pune valoarea inapoi.
func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_build()


func _build() -> void:
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 26)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	root.add_child(title)

	# Sapte slidere nu mai incap pe un ecran de telefon in landscape. Deruleaza
	# doar LISTA: titlul si butoanele raman in afara ei, altfel INAPOI ajunge sub
	# marginea de jos si panoul se inchide doar cu scroll — pe touch, o capcana.
	# Tragerea cu degetul peste slidere/comutatoare deruleaza si ea (doar
	# vertical — orizontal ramane reglajul sliderului).
	var scroll := TouchScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440,
		minf(520.0, get_viewport_rect().size.y * 0.58))
	# Cu sagetile / maneta, lista se deruleaza dupa randul ales.
	scroll.follow_focus = true
	root.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)

	if show_language:
		_add_language_row(box)
	_add_slider(box, "Steering sensitivity", 0.6, 1.4, GameState.steer_sensitivity,
		func(v: float) -> void:
			GameState.steer_sensitivity = v
			GameState.save_settings())
	_add_slider(box, "Effects volume", 0.0, 1.0, GameState.sfx_volume,
		func(v: float) -> void:
			GameState.sfx_volume = v
			AudioManager.apply_volumes()
			GameState.save_settings())
	_add_slider(box, "Engine volume", 0.0, 1.0, GameState.engine_volume,
		func(v: float) -> void:
			GameState.engine_volume = v
			AudioManager.apply_volumes()
			GameState.save_settings())
	_add_slider(box, "Music volume", 0.0, 1.0, GameState.music_volume,
		func(v: float) -> void:
			GameState.music_volume = v
			AudioManager.apply_volumes()
			GameState.save_settings())

	_add_toggle(box, "Vibration", GameState.haptics_enabled,
		func(on: bool) -> void:
			GameState.haptics_enabled = on
			GameState.save_settings())

	# Fotosensibilitate: fulgerele furtunii (Angkor) fara albirea ecranului.
	_add_toggle(box, "Reduce flashes", GameState.reduce_flashes,
		func(on: bool) -> void:
			GameState.reduce_flashes = on
			GameState.save_settings())

	# --- camera ---
	# Sliderele lucreaza pe FACTORI, nu pe metri: valorile din ChaseCamera raman
	# implicitul, iar setarea le scaleaza. Din pauza, camera se muta sub deget —
	# de aia fiecare schimbare striga si prin grup, nu doar in GameState.
	_add_slider(box, "Camera: distance", 0.5, 2.0, GameState.cam_distance_scale,
		func(v: float) -> void:
			GameState.cam_distance_scale = v
			_push_camera())
	_add_slider(box, "Camera: height", 0.4, 2.0, GameState.cam_height_scale,
		func(v: float) -> void:
			GameState.cam_height_scale = v
			_push_camera())
	_add_slider(box, "Camera: field of view", 0.7, 1.3, GameState.cam_fov_scale,
		func(v: float) -> void:
			GameState.cam_fov_scale = v
			_push_camera())
	_add_slider(box, "Camera: follow speed", 0.4, 2.5,
		GameState.cam_follow_scale,
		func(v: float) -> void:
			GameState.cam_follow_scale = v
			_push_camera())

	_add_choice(box, "Graphics", GameState.GFX_TIER_NAMES, GameState.gfx_tier,
		func(i: int) -> void:
			GameState.gfx_tier = i
			GameState.apply_gfx_tier()
			GameState.save_settings())
	_add_toggle(box, "Performance counter", GameState.show_perf,
		func(on: bool) -> void:
			GameState.show_perf = on
			GameState.save_settings()
			# Sectiunea de test apare/dispare odata cu contorul.
			_rebuild.call_deferred())
	# Unde esti pe pista (F3 pe desktop). Atinge panoul ca sa copiezi locul.
	_add_toggle(box, "Location telemetry (tap it to copy)", GameState.show_location,
		func(on: bool) -> void:
			GameState.show_location = on
			GameState.save_settings())
	# Urma ultimei incarcari care n-a ajuns la START (crash Kyoto pe iPhone,
	# nov 2026): apare doar daca exista, indiferent de contor.
	if GameState.last_load_trace != "":
		var trace := Label.new()
		trace.text = "LAST LOAD STOPPED AT:\n" + GameState.last_load_trace
		trace.add_theme_font_size_override("font_size", 16)
		trace.modulate = Color(1.0, 0.6, 0.5)
		trace.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(trace)
	if GameState.show_perf:
		_add_perf_tests(box)
	_add_toggle(box, "Real headlight at night (test)", GameState.real_headlight,
		func(on: bool) -> void:
			GameState.real_headlight = on
			GameState.save_settings())
	# Turul ghidat (#678), reluat la cerere. In LISTA, nu langa BACK: un buton
	# in plus sub ea scotea BACK din ecranul de 720.
	var tutorial := Button.new()
	tutorial.text = TutorialDirector.REPLAY_LABEL
	tutorial.custom_minimum_size = Vector2(200, 48)
	tutorial.add_theme_font_size_override("font_size", 20)
	tutorial.pressed.connect(TutorialDirector.start)
	box.add_child(tutorial)
	# Credite si licente (#691): ultima intrare din lista, nu buton in meniul
	# principal (acolo stiva e deja la limita ecranului de 720). Merge si din pauza.
	var credits := Button.new()
	credits.text = "CREDITS & LICENSES"
	credits.custom_minimum_size = Vector2(0, 48)
	credits.add_theme_font_size_override("font_size", 20)
	credits.pressed.connect(_open_credits)
	box.add_child(credits)

	var reset_cam := Button.new()
	reset_cam.text = "RESET CAMERA"
	reset_cam.custom_minimum_size = Vector2(200, 48)
	reset_cam.add_theme_font_size_override("font_size", 20)
	reset_cam.pressed.connect(func() -> void:
		GameState.reset_camera_settings()
		get_tree().call_group(ChaseCamera.GROUP, &"refresh_from_settings")
		# Panoul se reface din setari: altfel sliderele ar arata in continuare
		# valorile vechi, iar urmatoarea atingere le-ar pune inapoi. AMANAT, ca
		# la comutatorul de performanta: refacut pe loc, panoul isi distrugea
		# butonul in mijlocul propriului semnal `pressed` — pe telefon ecranul
		# ingheta (pe desktop nu se reproduce).
		_rebuild.call_deferred())
	root.add_child(reset_cam)

	var back := Button.new()
	back.text = "BACK"
	back.custom_minimum_size = Vector2(200, 60)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(func() -> void: back_pressed.emit())
	root.add_child(back)
	# Alegerea (sageti / maneta) porneste de pe primul rand al listei.
	var first := _first_focusable(box)
	PadFocus.mark_default(first if first != null else back)

	# Centrarea DUPA continut: MINSIZE ia marimea de acum. Facuta la inceput,
	# la _rebuild panoul era gol in acel moment si ramanea 0x0 in centrul
	# ecranului — fundalul disparea, continutul curgea spre dreapta-jos si BACK
	# iesea din ecran (RESET CAMERA pe telefon, nov 2026).
	set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH

static func _first_focusable(node: Node) -> Control:
	for child in node.get_children():
		var c := child as Control
		if c != null and c.visible and c.focus_mode == Control.FOCUS_ALL \
				and (c is BaseButton or c is Range):
			return c
		var deep := _first_focusable(child)
		if deep != null:
			return deep
	return null


## Esc / B: inapoi (in meniu sau in lista din pauza).
func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


## COMUTATOARELE DE TEST pe device (vezi GameState.apply_debug_gfx): vizibile
## doar cu contorul de performanta pornit, aplicate pe loc, nesalvate. Din pauza
## scena ramane pe ecran si HUD-ul masoara mai departe, deci fiecare schimbare
## se citeste in fps pe acelasi cadru.
func _add_perf_tests(box: VBoxContainer) -> void:
	var head := Label.new()
	head.text = "PERFORMANCE TEST (this session only)"
	head.add_theme_font_size_override("font_size", 20)
	head.modulate = Color(1.0, 0.85, 0.4)
	box.add_child(head)
	_add_choice(box, "Test: MSAA", GameState.DBG_MSAA_NAMES, GameState.dbg_msaa,
		func(i: int) -> void:
			GameState.dbg_msaa = i
			GameState.apply_gfx_tier())
	_add_choice(box, "Test: 3D resolution", GameState.DBG_SCALE_NAMES,
		GameState.dbg_scale,
		func(i: int) -> void:
			GameState.dbg_scale = i
			GameState.apply_gfx_tier())
	_add_choice(box, "Test: shadows", GameState.DBG_SHADOW_NAMES,
		GameState.dbg_shadows,
		func(i: int) -> void:
			GameState.dbg_shadows = i
			GameState.apply_gfx_tier())
	_add_choice(box, "Test: glow", GameState.DBG_GLOW_NAMES, GameState.dbg_glow,
		func(i: int) -> void:
			GameState.dbg_glow = i
			GameState.apply_gfx_tier())
	# Costul umbrei pe PIXEL (oct 2026): filtrul, distanta si harta — ce
	# „shadows" singur nu desparte. Prima comutare pe Hard/Soft recompileaza
	# pipeline-urile (un sughit), apoi nimic.
	_add_choice(box, "Test: shadow filter", GameState.DBG_SHADOW_FILTER_NAMES,
		GameState.dbg_shadow_filter,
		func(i: int) -> void:
			GameState.dbg_shadow_filter = i
			GameState.apply_gfx_tier())
	_add_choice(box, "Test: shadow distance", GameState.DBG_SHADOW_DIST_NAMES,
		GameState.dbg_shadow_dist,
		func(i: int) -> void:
			GameState.dbg_shadow_dist = i
			GameState.apply_gfx_tier())
	_add_choice(box, "Test: shadow map", GameState.DBG_SHADOW_SIZE_NAMES,
		GameState.dbg_shadow_size,
		func(i: int) -> void:
			GameState.dbg_shadow_size = i
			GameState.apply_gfx_tier())
	_add_choice(box, "Test: mesh LOD", GameState.DBG_LOD_NAMES, GameState.dbg_lod,
		func(i: int) -> void:
			GameState.dbg_lod = i
			GameState.apply_gfx_tier())
	# Continutul (nov 2026): care familie de decor costa cadrul.
	_add_choice(box, "Test: houses", GameState.DBG_HIDE_NAMES,
		GameState.dbg_hide_houses,
		func(i: int) -> void:
			GameState.dbg_hide_houses = i
			GameState.apply_gfx_tier())
	_add_choice(box, "Test: forest", GameState.DBG_HIDE_NAMES,
		GameState.dbg_hide_forest,
		func(i: int) -> void:
			GameState.dbg_hide_forest = i
			GameState.apply_gfx_tier())
	# Constructia, nu vizibilitatea (crash Kyoto, nov 2026): se aplica la
	# urmatoarea pista incarcata.
	_add_choice(box, "Test: build houses", GameState.DBG_BUILD_NAMES,
		GameState.dbg_build_houses,
		func(i: int) -> void:
			GameState.dbg_build_houses = i)
	_add_choice(box, "Test: build forest", GameState.DBG_BUILD_NAMES,
		GameState.dbg_build_forest,
		func(i: int) -> void:
			GameState.dbg_build_forest = i)
	_add_choice(box, "Test: placed decor", GameState.DBG_HIDE_NAMES,
		GameState.dbg_hide_decor,
		func(i: int) -> void:
			GameState.dbg_hide_decor = i
			GameState.apply_gfx_tier())
	_add_choice(box, "Test: view distance", GameState.DBG_FAR_NAMES,
		GameState.dbg_far,
		func(i: int) -> void:
			GameState.dbg_far = i
			GameState.apply_gfx_tier())


## Creditele se pun peste tot ecranul, langa panou (nu in el: panoul e o cutie
## centrata, creditele au nevoie de tot ecranul), iar panoul revine la inchidere.
func _open_credits() -> void:
	var credits := CreditsPanel.new()
	credits.closed.connect(func() -> void: visible = true)
	get_parent().add_child(credits)
	visible = false


## Camera vie afla imediat, prin grup. Salvarea merge in acelasi apel: sliderele
## astea se misca de cateva ori pe reglaj, nu de zeci de ori pe secunda ca tastele
## din CameraTuner, deci n-are rost sa amanam scrierea.
func _push_camera() -> void:
	get_tree().call_group(ChaseCamera.GROUP, &"refresh_from_settings")
	GameState.save_settings()


func _add_slider(parent: VBoxContainer, label_text: String,
		min_v: float, max_v: float, value: float, on_change: Callable) -> void:
	var name_label := Label.new()
	name_label.text = label_text
	name_label.add_theme_font_size_override("font_size", 22)
	parent.add_child(name_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(340, 44)
	row.add_child(slider)

	var value_label := Label.new()
	value_label.text = "%d%%" % roundi(value * 100.0)
	value_label.add_theme_font_size_override("font_size", 22)
	value_label.custom_minimum_size = Vector2(70, 0)
	row.add_child(value_label)

	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = "%d%%" % roundi(v * 100.0)
		on_change.call(v))


## LANGUAGE: AUTO (limba telefonului) + limbile jocului, fiecare cu numele ei
## IN LIMBA EI, netradus — cine a nimerit din greseala in japoneza isi gaseste
## „English". De aceea lista n-are traducere automata; doar AUTO se traduce.
## Eticheta randului e in engleza si in limba curenta („LANGUAGE / 言語"), ca
## randul sa se gaseasca si cand nu citesti limba curenta.
func _add_language_row(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var name_label := Label.new()
	var here := tr("Language")
	name_label.text = "Language" if here == "Language" else "%s / Language" % here
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var choice := OptionButton.new()
	choice.name = "LanguageChoice"
	choice.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	choice.add_item(tr("AUTO"))
	for code in Localization.LOCALES:
		choice.add_item(String(Localization.NATIVE_NAMES[code]))
	choice.selected = Localization.LOCALES.find(GameState.language) + 1
	choice.custom_minimum_size = Vector2(160, 44)
	choice.add_theme_font_size_override("font_size", 20)
	# „日本語" trebuie sa se vada si cand jocul e in engleza (Noto e in lantul
	# fonturilor de text doar in japoneza): lista are fontul ei.
	choice.add_theme_font_override("font", Localization.language_menu_font())
	choice.get_popup().add_theme_font_override("font", Localization.language_menu_font())
	row.add_child(choice)
	choice.item_selected.connect(func(i: int) -> void:
		GameState.language = "" if i == 0 else Localization.LOCALES[i - 1]
		GameState.save_settings()
		Localization.apply(GameState.language)
		language_changed.emit())


## Alegere dintr-o lista scurta (OptionButton), pe acelasi rand cu eticheta.
func _add_choice(parent: VBoxContainer, label_text: String,
		names: Array[String], selected: int, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var name_label := Label.new()
	name_label.text = label_text
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var choice := OptionButton.new()
	for n in names:
		choice.add_item(n)
	choice.selected = clampi(selected, 0, names.size() - 1)
	choice.custom_minimum_size = Vector2(160, 44)
	choice.add_theme_font_size_override("font_size", 20)
	row.add_child(choice)
	choice.item_selected.connect(func(i: int) -> void: on_change.call(i))


## Comutator mare (tinta de touch), pe acelasi rand cu eticheta lui.
func _add_toggle(parent: VBoxContainer, label_text: String, value: bool,
		on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var name_label := Label.new()
	name_label.text = label_text
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var toggle := CheckButton.new()
	toggle.button_pressed = value
	toggle.custom_minimum_size = Vector2(0, 44)
	row.add_child(toggle)
	toggle.toggled.connect(func(on: bool) -> void: on_change.call(on))
