extends Control
## Meniul principal: cursa rapida (cu alegerea pistei), cupa lumii, cariera,
## garaj (alegerea masinii, persistata), setari. Butoane mari pentru touch.

var _main_box: VBoxContainer
var _panels: Array[Control] = []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Muzica de meniu. Venit din pauza unei curse, muzica e inca coborata.
	AudioManager.duck_music(false)
	AudioManager.play_music(&"menu")
	# Masinile se castiga in cariera (19 nov 2026): o selectie incuiata (save gol
	# cu implicitul Muscle, sau comutatorul de dezvoltator stins) trece pe prima
	# masina de start, inainte ca garajul sa citeasca selectia. Doar aici, nu in
	# Career._ready / race.gd — vezi nota de la `Career.ensure_selected_car`.
	Career.ensure_selected_car()

	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.12, 0.18)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_main_box = _make_center_box()
	add_child(_main_box)

	var title := Label.new()
	title.text = "TOY RACER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	_main_box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "toy cars, drifting and bumping"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 24)
	subtitle.modulate = Color(1, 1, 1, 0.6)
	_main_box.add_child(subtitle)

	var quick := _make_button("QUICK RACE")
	_main_box.add_child(quick)
	# WORLD CUP = campionatul din GameState, pe cupe (WorldCupPanel).
	var cup_btn := _make_button("WORLD CUP")
	_main_box.add_child(cup_btn)
	var career_btn := _make_button("CAREER")
	_main_box.add_child(career_btn)
	var garage_btn := _make_button("GARAGE")
	_main_box.add_child(garage_btn)
	var settings_btn := _make_button("SETTINGS")
	_main_box.add_child(settings_btn)
	# QUIT doar pe desktop (#692): Apple respinge aplicatiile cu buton de
	# iesire, iar pe Android iesirea e gestul / butonul „inapoi” al sistemului.
	if not _has_platform_feature("mobile"):
		var quit := _make_button("QUIT")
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
	var settings := SettingsPanel.new()
	settings.visible = false
	add_child(settings)
	_panels.append(settings)
	settings.back_pressed.connect(_show_main)
	settings.language_changed.connect(_reload_for_language)
	settings_btn.pressed.connect(func() -> void: _show_panel(settings))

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

func _show_panel(panel: Control) -> void:
	_main_box.visible = false
	for p in _panels:
		p.visible = p == panel
	# Garajul se redeschide pe masina SALVATA, nu pe cea la care te uitai
	# ultima data fara sa apesi SELECT.
	var garage := panel as GaragePanel
	if garage != null:
		garage.reopen()

func _show_main() -> void:
	_main_box.visible = true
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

func _make_center_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	return box

func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	# 66, nu 74: cu WORLD CUP sunt sase butoane, iar la 74 QUIT atingea
	# marginea de jos a ecranului de 720.
	button.custom_minimum_size = Vector2(360, 66)
	button.add_theme_font_size_override("font_size", 30)
	return button

## Eticheta de platforma (`mobile` = iOS + Android) intr-o functie separata:
## `OS.has_feature` nu se poate falsifica, asa ca ProbeMainMenuQuit o
## suprascrie ca sa vada meniul de pe telefon.
func _has_platform_feature(tag: String) -> bool:
	return OS.has_feature(tag)
