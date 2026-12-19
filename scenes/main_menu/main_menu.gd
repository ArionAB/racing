extends Control
## Meniul principal: cursa rapida (cu alegerea pistei), cupa lumii, cariera,
## garaj (alegerea masinii, persistata), setari. Butoane mari pentru touch.

## Ecranul principal (eticheta cu titlul, cartea postala, butoanele). Ascuns
## cat e deschis un panou.
var _main_box: Control
var _panels: Array[Control] = []
## Fundalul vechi (bleumarin) ramane sub ecranele care n-au trecut inca pe
## stilul „carte postala" (cursa rapida, garaj, setari); harta teal e sub
## meniul principal, WORLD CUP si CAREER.
var _bg_plain: ColorRect
var _bg_postcard: TextureRect
## Butonul care a deschis fiecare panou: la intoarcere, alegerea (sageti /
## maneta) porneste de pe el, nu iar de pe QUICK RACE.
var _panel_button: Dictionary = {}
var _default_button: Button

func _ready() -> void:
	PostcardStyle.prepare_root(self)
	# Muzica de meniu. Venit din pauza unei curse, muzica e inca coborata.
	AudioManager.duck_music(false)
	AudioManager.play_music(&"menu")
	# Masinile se castiga in cariera (19 nov 2026): o selectie incuiata (save gol
	# cu implicitul Muscle, sau comutatorul de dezvoltator stins) trece pe prima
	# masina de start, inainte ca garajul sa citeasca selectia. Doar aici, nu in
	# Career._ready / race.gd — vezi nota de la `Career.ensure_selected_car`.
	Career.ensure_selected_car()

	_bg_plain = ColorRect.new()
	_bg_plain.color = Color(0.10, 0.12, 0.18)
	_bg_plain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_plain.visible = false
	add_child(_bg_plain)
	_bg_postcard = PostcardStyle.background()
	add_child(_bg_postcard)

	_main_box = Control.new()
	_main_box.name = "MainScreen"
	_main_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_main_box)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_main_box.add_child(margin)
	var columns := HBoxContainer.new()
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_theme_constant_override("separation", 26)
	margin.add_child(columns)

	# Stanga: eticheta cu titlul peste cartea postala (se suprapun putin).
	var left := VBoxContainer.new()
	left.name = "Left"
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.22
	left.add_theme_constant_override("separation", -26)
	columns.add_child(left)
	var tag := TitleTag.new()
	tag.name = "TitleTag"
	tag.custom_minimum_size = Vector2(0, 218)
	tag.z_index = 1
	left.add_child(tag)
	# Usor rotita, ca o carte postala pusa pe harta (macheta). Intr-un suport:
	# containerele readuc rotatia copiilor directi la zero.
	var hero_holder := Control.new()
	hero_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(hero_holder)
	var hero := HeroPostcard.new()
	hero.name = "HeroPostcard"
	hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.offset_left = 8.0
	hero.offset_right = -8.0
	hero.rotation_degrees = -1.6
	hero.resized.connect(func() -> void: hero.pivot_offset = hero.size * 0.5)
	hero_holder.add_child(hero)

	# Dreapta: butoanele, centrate pe verticala.
	var right := VBoxContainer.new()
	right.name = "Buttons"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 24)
	columns.add_child(right)

	var quick := _make_button("QUICK RACE", "flag", PostcardButton.Look.YELLOW)
	quick.name = "QuickRaceButton"
	right.add_child(quick)
	# WORLD CUP = campionatul din GameState, pe cupe (WorldCupPanel).
	var cup_btn := _make_button("WORLD CUP", "trophy_menu", PostcardButton.Look.PAPER)
	cup_btn.name = "WorldCupButton"
	right.add_child(cup_btn)
	var career_btn := _make_button("CAREER", "passport", PostcardButton.Look.PAPER)
	career_btn.name = "CareerButton"
	right.add_child(career_btn)
	var small_row := HBoxContainer.new()
	small_row.add_theme_constant_override("separation", 24)
	right.add_child(small_row)
	var garage_btn := _make_small_button("GARAGE", "car_wrench")
	garage_btn.name = "GarageButton"
	small_row.add_child(garage_btn)
	var settings_btn := _make_small_button("SETTINGS", "gear")
	settings_btn.name = "SettingsButton"
	small_row.add_child(settings_btn)
	# QUIT doar pe desktop (#692): Apple respinge aplicatiile cu buton de
	# iesire, iar pe Android iesirea e gestul / butonul „inapoi” al sistemului.
	# Mic, in coltul din dreapta-sus: macheta e pentru telefon, unde nu exista.
	if not _has_platform_feature("mobile"):
		var quit := PostcardButton.new()
		quit.name = "QuitButton"
		quit.text = "QUIT"
		quit.show_arrow = false
		quit.look = PostcardButton.Look.PAPER_LIGHT
		quit.font_max = 22
		quit.font_min = 14
		quit.pad = 14.0
		quit.custom_minimum_size = Vector2(96, 44)
		quit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		quit.offset_left = -112
		quit.offset_right = -16
		quit.offset_top = 10
		quit.offset_bottom = 54
		quit.pressed.connect(func() -> void: get_tree().quit())
		_main_box.add_child(quit)

	var track_panel := _build_track_panel()
	quick.pressed.connect(func() -> void: _show_panel(track_panel))
	var cup_panel := _build_world_cup_panel()
	cup_btn.pressed.connect(func() -> void: _show_panel(cup_panel))
	var career_panel := _build_career_panel()
	career_btn.pressed.connect(func() -> void: _show_panel(career_panel))
	var garage_panel := _build_garage_panel()
	garage_btn.pressed.connect(func() -> void: _show_panel(garage_panel))
	_panel_button = {track_panel: quick, cup_panel: cup_btn,
		career_panel: career_btn, garage_panel: garage_btn}
	_set_default_button(quick)
	var settings := SettingsPanel.new()
	settings.visible = false
	add_child(settings)
	_panels.append(settings)
	settings.back_pressed.connect(_show_main)
	settings.language_changed.connect(_reload_for_language)
	settings_btn.pressed.connect(func() -> void: _show_panel(settings))
	_panel_button[settings] = settings_btn

	# Dupa o cursa de cariera revenim direct pe raft, nu pe meniul principal.
	# La fel dupa o cupa (terminata sau abandonata): pe ecranul cupelor.
	if GameState.menu_open_panel == &"career":
		GameState.menu_open_panel = &""
		_show_panel(career_panel)
	elif GameState.menu_open_panel == &"world_cup":
		GameState.menu_open_panel = &""
		_show_panel(cup_panel)
	elif GameState.menu_open_panel == &"settings":
		GameState.menu_open_panel = &""
		_show_panel(settings)

	# Prima pornire: invitatia la turul ghidat (#678), o data pe sesiune.
	TutorialInvite.offer_if_needed(self)

# ------------------------------------------------------------------ panouri

func _set_default_button(button: Button) -> void:
	if _default_button != null:
		PadFocus.unmark_default(_default_button)
	_default_button = button
	PadFocus.mark_default(button)


func _show_panel(panel: Control) -> void:
	if _panel_button.has(panel):
		_set_default_button(_panel_button[panel])
	_main_box.visible = false
	for p in _panels:
		p.visible = p == panel
	var postcard := panel is WorldCupPanel or panel is CareerPanel or panel is TrackSelectPanel
	_bg_postcard.visible = postcard
	_bg_plain.visible = not postcard
	# Garajul se redeschide pe masina SALVATA, nu pe cea la care te uitai
	# ultima data fara sa apesi SELECT.
	var garage := panel as GaragePanel
	if garage != null:
		garage.reopen()

func _show_main() -> void:
	_main_box.visible = true
	_bg_postcard.visible = true
	_bg_plain.visible = false
	for p in _panels:
		p.visible = false

## Limba noua din SETTINGS: meniul se reconstruieste de la zero, cu SETTINGS
## deschis, ca TOATE textele (si cele compuse din cod, care nu se traduc singure
## la schimbarea limbii) sa iasa in limba noua, fara repornirea aplicatiei.
## Amanat: semnalul vine din mijlocul OptionButton-ului din panou.
func _reload_for_language() -> void:
	GameState.menu_open_panel = &"settings"
	if get_tree().current_scene == self:
		get_tree().reload_current_scene.call_deferred()
	else:
		# Meniul nu e scena curenta (o sonda il tine sub scena ei): acelasi
		# lucru, de mana — un meniu nou in locul lui.
		_replace_with_fresh_menu.call_deferred()


func _replace_with_fresh_menu() -> void:
	var fresh: Node
	if scene_file_path != "":
		fresh = (load(scene_file_path) as PackedScene).instantiate()
	else:
		fresh = (get_script() as GDScript).new()
	var parent := get_parent()
	var at := get_index()
	parent.remove_child(self)
	parent.add_child(fresh)
	parent.move_child(fresh, at)
	queue_free()


## Alegerea pistei pentru cursa rapida: grila de cartonase pe ecran intreg.
func _build_track_panel() -> Control:
	var panel := TrackSelectPanel.new()
	panel.visible = false
	add_child(panel)
	_panels.append(panel)
	panel.back_pressed.connect(_show_main)
	return panel

## Cupa lumii: cupele, cu pistele in ordinea curselor.
func _build_world_cup_panel() -> Control:
	var panel := WorldCupPanel.new()
	panel.visible = false
	add_child(panel)
	_panels.append(panel)
	panel.back_pressed.connect(_show_main)
	return panel

## Raftul carierei: lumi si piste, pe ecran intreg.
func _build_career_panel() -> Control:
	var panel := CareerPanel.new()
	panel.visible = false
	add_child(panel)
	_panels.append(panel)
	panel.back_pressed.connect(_show_main)
	return panel

## Garajul: vitrina 3D + statistici + banda de selectie, pe ecran intreg
## (GaragePanel). A inlocuit lista de butoane-text, unde cifrele brute nu
## spuneau nimic si nu vedeai masina pe care o alegi. Masinile incuiate se vad
## (vitrina, bare), dar nu se pot alege: se castiga in cariera.
func _build_garage_panel() -> Control:
	var panel := GaragePanel.new()
	panel.visible = false
	add_child(panel)
	_panels.append(panel)
	panel.back_pressed.connect(_show_main)
	return panel

# ---------------------------------------------------------------- utilitare

## Butonul mare al coloanei: hartie cu iconita, bara, text si sageata.
func _make_button(text: String, icon_name: String, look: PostcardButton.Look) -> PostcardButton:
	var button := PostcardButton.new()
	button.text = text
	button.icon_name = icon_name
	button.look = look
	button.icon_side = 116.0
	button.stripes = look == PostcardButton.Look.PAPER
	button.waves = look == PostcardButton.Look.PAPER
	button.font_max = 74
	button.custom_minimum_size = Vector2(0, 124)
	return button

## GARAGE / SETTINGS: jumatate de latime, fara sageata.
func _make_small_button(text: String, icon_name: String) -> PostcardButton:
	var button := PostcardButton.new()
	button.text = text
	button.icon_name = icon_name
	button.icon_side = 80.0
	button.stripes = true
	button.show_arrow = false
	button.font_max = 54
	button.pad = 16.0
	button.gap = 12.0
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 104)
	return button

## Eticheta de platforma (`mobile` = iOS + Android) intr-o functie separata:
## `OS.has_feature` nu se poate falsifica, asa ca ProbeMainMenuQuit o
## suprascrie ca sa vada meniul de pe telefon.
func _has_platform_feature(tag: String) -> bool:
	return OS.has_feature(tag)
