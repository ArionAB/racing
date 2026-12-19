class_name RaceHUD
extends CanvasLayer
## HUD-ul cursei: info (viteza/pozitie/tur/timpi), countdown, mesaje, bara
## de drift CTR, controalele touch si meniul de pauza cu setari. Construit
## in cod (placeholder pana la un design real, ca in racing 2D).

signal restart_requested
## Repunerea pe pista, cerut de jucator. Repornirea cursei e alt semnal:
## RESTART arunca tot turul, asta doar te scoate din nisip.
signal respawn_requested
signal menu_requested
signal results_primary # butonul principal din panoul de rezultate

## Panoul de telemetrie (stanga-sus). Fiecare cifra are Label-ul ei: textul
## compus intr-un singur blob nu se poate stiliza pe bucati (pozitia mare si
## aurie, „/6" mica si gri), iar panoul astepta oricum sa fie citit dintr-o
## privire, nu citit.
var _info_panel: PanelContainer
var _pos_label: Label      # cifra mare a pozitiei
var _pos_total: Label      # „/6"
var _lap_label: Label      # „LAP 1/3"
var _speed_label: Label    # cifra vitezei
var _time_label: Label     # timpul turului curent
var _best_label: Label     # cel mai bun tur
## A doua linie de detalii (record, cursa, pista, taste): sta sub panou si
## apare doar in build de debug, unde chiar ai nevoie de ea.
var _detail_label: Label
var _countdown: Label
var _message: Label
var _message_tween: Tween
## Cat sta plin un mesaj din `flash_message`, si in cat se stinge.
const FLASH_HOLD_S: float = 1.2
const FLASH_FADE_S: float = 0.5
## Contorul de performanta (setare `GameState.show_perf`). Sus, centrat, ca
## sa nu se bata cu pozitia/turul (stanga) si cu pauza/minimapa (dreapta).
var _perf: Label
var _perf_clock: float = 0.0
## Timpul cadrului si al fizicii, adunate pe fereastra de 0,25 s a contorului.
## `cpu`/`gpu` de pe randul 1 sunt doar ai randarii; pe telefon gpu citeste 0,
## deci fara acestia un cadru de 30 ms nu spune unde s-a dus timpul.
## TIME_PROCESS NU se afiseaza: in Godot 4 include si randarea si asteptarea
## de vsync (Kyoto pe desktop: ~16 ms si cu toata pista oprita).
var _perf_frames: int = 0
var _perf_phys_max_s: float = 0.0
var _perf_phys_ticks0: int = 0
## Bara de turbo: jgheabul, umplutura si fulgerul din capatul stang.
## `Panel` in loc de `ColorRect` ca sa aiba colturi rotunjite — bara dreptunghiulara
## era singura forma cu colt ascutit ramasa pe ecran.
var _charge_bg: Panel
var _charge_fill: Panel
var _charge_fill_style: StyleBoxFlat
var _charge_bolt: Label
## Flash-ul barii de turbo la iesirea din drift (1 -> 0 in ~0.3 s).
var _charge_flash: float = 0.0
var _sealed_label: Label
var _ghost_label: Label
## Bonusul carierei pe linia de mod: verde cat il ai, rosu dupa ce l-ai pierdut.
var _bonus_label: Label
const BONUS_COLOR := Color(0.55, 0.9, 0.5)
const BONUS_LOST_COLOR := Color(1.0, 0.4, 0.35)
var _touch: TouchControls
var _pause_button: Button
var _respawn_button: Button
var _pause_panel: PanelContainer
## Lista din pauza (RESUME … MENU) si, in locul ei, intrebarea de confirmare
## pentru RESTART / MENU: o atingere scapata pe ele arunca toata cursa.
var _pause_box: VBoxContainer
var _confirm_box: VBoxContainer
var _confirm_title: Label
var _confirm_yes: Button
var _confirm_cancel: Button
## RESUME: de aici pleaca alegerea cand pauza se deschide fara deget.
var _resume_button: Button
## Ce face „da" din confirmare: `restart_requested` sau `menu_requested`.
var _confirm_action: Callable = Callable()
var _settings: SettingsPanel
## Ecranul de dupa cursa. Public: `Race` ii cere dreptunghiul podiumului, iar
## sondele ii citesc textele.
var results: ResultsScreen
var _minimap: Minimap
## Voalul alb al rafalelor de abur (fumarolele de pe Stromboli). Sta SUB text
## si sub butoane: aburul iti ia vederea la drum, nu si HUD-ul — un jucator
## care nu-si mai vede pozitia sau bara de turbo ar citi asta ca bug, nu ca
## hazard.
var _blind_veil: ColorRect
## Voalul tranzitiei de repunere (#495): se intuneca cat clipeste masina.
var _recover_veil: ColorRect
var _recover_tween: Tween
## Ceasul de offroad (#497): cifra mare deasupra centrului.
var _offroad_label: Label
## „WRONG WAY" (#499): mare, rosu, pulsand cat timp mergi pe contrasens.
var _wrong_way_label: Label
var _wrong_way_tween: Tween
## Popup „P3 ▲/▼" la depasiri (feel: position-change). Public ca sondele sa-l citeasca.
var position_popup: PositionPopupScript

const PositionPopupScript := preload("res://scenes/ui/position_popup.gd")

## Ce parte din HUD e aceasta. Pe un singur ecran, tot (FULL). Pe ecranul
## impartit HUD-ul se desface: unul GLOBAL, pe toata fereastra, cu ce e al
## cursei (pauza, rezultatele, taietura spre podium), si cate unul de SOFER in
## fiecare jumatate, cu ce e al omului (loc, tur, viteza, bara de turbo,
## mesaje, voaluri). `Race` vorbeste in continuare cu cel global, care trimite
## ce e de sofer mai departe: la primul om, iar numaratoarea si minimapa la toti.
enum Role { FULL, GLOBAL, DRIVER }
## Cu cat se muta pe verticala, in rolul de SOFER, sageata de pozitie, ceasul de
## OFF ROAD si WRONG WAY fata de asezarea de pe ecranul intreg.
const DRIVER_POPUP_SHIFT: float = -84.0
const DRIVER_OFFROAD_SHIFT: float = 44.0
const DRIVER_WRONG_WAY_SHIFT: float = 96.0
var role: Role = Role.FULL
## In rolul GLOBAL: HUD-urile de sofer, in ordinea oamenilor.
var drivers: Array[RaceHUD] = []


## Trece HUD-ul intreg in rolul GLOBAL, cu `list` ca HUD-uri de sofer.
func become_global(list: Array[RaceHUD]) -> void:
	role = Role.GLOBAL
	drivers = list
	# Touch-ul e stins pe ecranul impartit: doua randuri de butoane n-au loc, si
	# oricum nu se joaca asa pe telefon.
	_touch.visible = false
	_touch.process_mode = Node.PROCESS_MODE_DISABLED
	GameState.reset_touch()
	for widget: CanvasItem in _driver_widgets():
		widget.visible = false
	_respawn_button.visible = false
	position_popup = drivers[0].position_popup


## Bucatile de sofer ale HUD-ului (ascunse in rolul GLOBAL).
func _driver_widgets() -> Array[CanvasItem]:
	var list: Array[CanvasItem] = [_info_panel, _detail_label, _minimap, _blind_veil,
		_countdown, _offroad_label, _wrong_way_label, position_popup, _message,
		_charge_bg.get_parent() as CanvasItem, _sealed_label.get_parent() as CanvasItem]
	return list


## Rolul de SOFER: fara pauza, rezultate, butoane si intrari — doar afisaj.
func _strip_to_driver() -> void:
	for widget: CanvasItem in [_touch, _pause_button, _respawn_button, _pause_panel,
			_settings, results, _perf]:
		widget.visible = false
	_touch.process_mode = Node.PROCESS_MODE_DISABLED
	set_process_unhandled_input(false)
	# O jumatate de ecran are ~500 de unitati pe inaltime, nu 720: mesajele din
	# mijloc se strang, altfel OFF ROAD cade peste sageata de pozitie si peste
	# WRONG WAY.
	position_popup.position.y += DRIVER_POPUP_SHIFT
	_offroad_label.position.y += DRIVER_OFFROAD_SHIFT
	_wrong_way_label.position.y += DRIVER_WRONG_WAY_SHIFT


func _ready() -> void:
	# ALWAYS: HUD-ul functioneaza si cu jocul pe pauza.
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	# Si offset-urile, nu doar ancorele: vezi TouchControls._ready().
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_touch = TouchControls.new()
	root.add_child(_touch)

	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.custom_minimum_size = Vector2(56, 56)
	_pause_button.add_theme_font_size_override("font_size", 22)
	_pause_button.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_pause_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_style_hud_button(_pause_button, 16)
	_pause_button.pressed.connect(_open_pause)
	# Sunetul pauzei il da `_open_pause` (se aude si la pauza din tastatura).
	_pause_button.set_meta(UiSounds.META, &"")
	root.add_child(_pause_button)

	_build_pause_panel(root)
	_build_results_panel(root)
	_settings = SettingsPanel.new()
	# Limba se schimba doar din meniul principal (vezi SettingsPanel.show_language).
	_settings.show_language = false
	_settings.visible = false
	_settings.back_pressed.connect(func() -> void:
		_settings.visible = false
		_pause_panel.visible = true)
	root.add_child(_settings)

	_build_info_panel(root)

	# Minimapa sub butonul de pauza (dreapta-sus); populata de Race.
	_minimap = Minimap.new()
	_minimap.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_minimap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_minimap.position += Vector2(0, 76)
	root.add_child(_minimap)

	# Sub minimapa. Marginea din dreapta e singura zona libera: colturile de jos
	# sunt zonele de DRIFT si TURBO (raza de atingere 84 si 92 px), stanga-sus e
	# eticheta de informatii, iar centrul-jos e bara de turbo. Butonul se termina
	# la y=306, iar zona TURBO incepe la 498 — 192 px de margine.
	#
	# Un Button real cu mouse_filter STOP consuma evenimentul inaintea lui
	# TouchControls, deci nu mai vireaza in acelasi timp. Butonul de pauza
	# demonstreaza deja ca merge.
	_respawn_button = _make_button("↺  RESET")
	_respawn_button.custom_minimum_size = Vector2(Minimap.MAP_SIZE, 52)
	_respawn_button.add_theme_font_size_override("font_size", 20)
	_style_hud_button(_respawn_button, 16)
	_respawn_button.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_respawn_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_respawn_button.position += Vector2(0, 76.0 + Minimap.MAP_SIZE + 12.0)
	_respawn_button.pressed.connect(func() -> void: respawn_requested.emit())
	# Mut: sunetul lui e repunerea insasi, nu un click de meniu in mijlocul cursei.
	_respawn_button.set_meta(UiSounds.META, &"")
	root.add_child(_respawn_button)

	# Voalul de abur. Adaugat INAINTE de countdown/mesaje ca sa ramana sub ele.
	_blind_veil = ColorRect.new()
	_blind_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blind_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Alb usor albastrui: abur, nu blitz. Alfa pornit de la zero — se ridica
	# doar cat tine rafala.
	_blind_veil.color = Color(0.94, 0.96, 0.98, 1.0)
	_blind_veil.modulate.a = 0.0
	root.add_child(_blind_veil)
	_recover_veil = ColorRect.new()
	_recover_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_recover_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recover_veil.color = Color(0.02, 0.02, 0.04, 1.0)
	_recover_veil.modulate.a = 0.0
	root.add_child(_recover_veil)

	_countdown = _make_label(110)
	_countdown.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_countdown.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_countdown.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(_countdown)

	_offroad_label = _make_label(64)
	_offroad_label.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_offroad_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_offroad_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_offroad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offroad_label.position += Vector2(0, -150)
	_offroad_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	_offroad_label.visible = false
	root.add_child(_offroad_label)
	_wrong_way_label = _make_label(72)
	_wrong_way_label.text = "WRONG WAY"
	_wrong_way_label.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_wrong_way_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wrong_way_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_wrong_way_label.position += Vector2(0, -60)
	_wrong_way_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.18))
	_wrong_way_label.visible = false
	root.add_child(_wrong_way_label)

	position_popup = PositionPopupScript.new()
	position_popup.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 96)
	position_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(position_popup)

	_message = _make_label(38)
	_message.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.grow_vertical = Control.GROW_DIRECTION_BOTH
	_message.position += Vector2(0, 100)
	_message.modulate.a = 0.0
	root.add_child(_message)

	_perf = _make_label(18)
	_perf.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 10)
	_perf.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_perf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_perf.visible = false
	root.add_child(_perf)

	# Bara de TURBO (model Ignition): mereu vizibila, se umple din mers
	# (mai repede in drift); o arzi cand vrei tu cu butonul de turbo.
	_build_turbo_bar(root)
	if role == Role.DRIVER:
		_strip_to_driver()

# ----------------------------------------------------------------- stil
#
# Paleta HUD-ului, intr-un singur loc. HUD-ul sta peste o lume care isi
# schimba culoarea de la pista la pista (nisip pe Okinawa, zapada pe Baikal,
# noapte pe Chongqing), deci fundalurile sunt aproape-negre translucide, nu
# tente colorate: singurele care raman lizibile peste orice tema.

const PANEL_BG := Color(0.04, 0.05, 0.08, 0.72)
const PANEL_BORDER := Color(1, 1, 1, 0.10)
## Auriu de accent: pozitia, jucatorul in rezultate, bara plina.
const ACCENT := Color(1.0, 0.78, 0.22)
## Textul secundar (etichete, „/6", unitati): gri-albastrui, vizibil dar
## clar subordonat cifrelor.
const DIM := Color(0.62, 0.68, 0.78)

## Cutia translucida cu colturi rotunjite folosita de panoul de telemetrie si
## de butoane. `radius` in px, `bg` implicit fundalul de panou.
static func _panel_style(radius: int, bg: Color = PANEL_BG,
		border: Color = PANEL_BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(1)
	return sb


## Butoanele care stau PESTE cursa (pauza, reset): aceeasi cutie translucida
## ca panoul de telemetrie, ca sa se citeasca drept acelasi strat de HUD.
## Butoanele din meniuri (pauza, rezultate) raman cu stilul temei — acolo
## fundalul e un panou, nu lumea.
func _style_hud_button(button: Button, radius: int) -> void:
	button.add_theme_stylebox_override("normal", _panel_style(radius))
	button.add_theme_stylebox_override("hover",
		_panel_style(radius, Color(0.10, 0.12, 0.17, 0.80)))
	button.add_theme_stylebox_override("pressed",
		_panel_style(radius, Color(0.02, 0.03, 0.05, 0.88)))
	button.add_theme_stylebox_override("disabled",
		_panel_style(radius, Color(0.04, 0.05, 0.08, 0.45),
			Color(1, 1, 1, 0.05)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.30))
	# De neales din tastatura / maneta: SPACE si A sunt si TURBO, si „apasa
	# butonul ales". Un clic de mouse pe II sau pe RESET il lasa ales (nevazut:
	# stilul de focus e gol), iar primul TURBO de dupa ar fi pus pauza sau ar fi
	# cerut o repunere, care costa bonusul NO RETRY.
	button.focus_mode = Control.FOCUS_NONE


## Panoul de telemetrie din stanga-sus: pozitia mare, turul, viteza, timpii.
## Ordinea e cea a nevoii in cursa — unde sunt, al catelea tur, cat de repede
## merg, cat am facut — nu ordinea in care le calculeaza `Race`.
func _build_info_panel(root: Control) -> void:
	_info_panel = PanelContainer.new()
	_info_panel.add_theme_stylebox_override("panel", _panel_style(14))
	_info_panel.position = Vector2(16, 14)
	_info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_info_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	_info_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	# Latime minima: altfel panoul se stramteaza pe randul cel mai scurt si
	# taie „BEST". Fixa si pentru ca un panou care isi schimba latimea cand
	# treci de la locul 9 la 10, sau viteza de la 99 la 100, palpaie in coltul
	# ochiului tocmai cand te uiti in alta parte.
	box.custom_minimum_size = Vector2(176, 0)
	margin.add_child(box)

	# Randul de sus: pozitia (mare) | separator | LAP x/y.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_pos_label = _make_label(54)
	_pos_label.add_theme_color_override("font_color", ACCENT)
	_pos_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_pos_label)
	_pos_total = _make_label(22, false)
	_pos_total.add_theme_color_override("font_color", DIM)
	# „/6" vrea sa stea pe linia de BAZA a cifrei mari. `SIZE_SHRINK_END` il
	# lipeste de marginea de jos a randului, care e mai joasa decat baza
	# cifrei (acolo incap si coada lui „g", si conturul) — si cade sub ea.
	# Il centram si il coboram cu diferenta dintre cele doua marimi de font,
	# care e exact cat tine descendentul cifrei mari.
	# Coborarea se face cu un MarginContainer, nu cu `position`: intr-un HBox,
	# pozitia copilului e rescrisa de asezare la fiecare redimensionare.
	_pos_total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var pos_total_pad := MarginContainer.new()
	pos_total_pad.add_theme_constant_override("margin_top", 16)
	pos_total_pad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pos_total_pad.add_child(_pos_total)
	top.add_child(pos_total_pad)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.18)
	sep.custom_minimum_size = Vector2(1, 34)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sep)
	_lap_label = _make_label(24, false)
	_lap_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_lap_label)

	# Randurile de dedesubt: viteza, timpul turului, cel mai bun tur.
	_speed_label = _make_label(34)
	box.add_child(_speed_label)
	_time_label = _make_label(30)
	box.add_child(_time_label)
	_best_label = _make_label(17, false)
	_best_label.add_theme_color_override("font_color", DIM)
	box.add_child(_best_label)

	# Detaliile de dezvoltare stau SUB panou, nu in el: recordurile si tastele
	# nu se citesc in cursa, iar in panou ar ingrosa exact zona pe care ochiul
	# o verifica cel mai des.
	_detail_label = _make_label(15, false)
	_detail_label.add_theme_color_override("font_color", DIM)
	_detail_label.visible = OS.is_debug_build()
	root.add_child(_detail_label)
	# Pozitia se ia de la panou DUPA ce se aseaza, nu dintr-o cifra ghicita:
	# inaltimea panoului depinde de font si de marimile de mai sus, iar un
	# `y` fix a ajuns deja peste randul BEST.
	_info_panel.resized.connect(_place_detail_label)
	_place_detail_label()


func _place_detail_label() -> void:
	_detail_label.position = _info_panel.position \
		+ Vector2(4, _info_panel.size.y + 8)


## Bara de TURBO (model Ignition): mereu vizibila, se umple din mers (mai
## repede in drift); o arzi cand vrei tu. Fulgerul din stanga e acolo ca bara
## sa spuna CE se incarca fara eticheta — la 260 px latime nu incape un
## cuvant, iar in cursa nimeni nu citeste cuvinte.
const CHARGE_W: float = 300.0
const CHARGE_H: float = 22.0
## Cat de sus de marginea de jos sta randul barii.
const CHARGE_BOTTOM_MARGIN: float = 40.0
## Aerul dintre linia etichetelor de mod si randul barii, dedesubt.
const MODE_LINE_GAP: float = 4.0

func _build_turbo_bar(root: Control) -> void:
	var holder := HBoxContainer.new()
	holder.add_theme_constant_override("separation", 10)
	holder.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE,
		int(CHARGE_BOTTOM_MARGIN))
	holder.grow_horizontal = Control.GROW_DIRECTION_BOTH
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)

	_charge_bolt = _make_label(24)
	_charge_bolt.text = "⚡"
	_charge_bolt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(_charge_bolt)

	_charge_bg = Panel.new()
	_charge_bg.custom_minimum_size = Vector2(CHARGE_W, CHARGE_H)
	# Fara asta, HBox-ul intinde jgheabul pe inaltimea randului (data de
	# fulger, care e mai inalt), iar umplutura — desenata la CHARGE_H — lasa o
	# dunga goala dedesubt. Centrat vertical, jgheabul isi pastreaza inaltimea.
	_charge_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_charge_bg.add_theme_stylebox_override("panel",
		_panel_style(int(CHARGE_H * 0.5), Color(0, 0, 0, 0.55)))
	_charge_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_charge_bg)

	# Etichetele de mod (SEALED, GHOST, CHALLENGE) stau pe linia LOR, deasupra
	# barii, nu pe randul ei (#719). Pe rand, centrat cu tot cu bara, il latea
	# simetric: „CHALLENGE +1: NO TUK-TUK HITS   LAP 3: 12 PLATES" impingea
	# randul in zona sagetii ▶ (46 px) si a franei (52 px) pe orice canvas de
	# 1280 — desktop si iPad — si muta bara de cate ori se schimba textul. Aici
	# bara ramane pe pixel; linia, centrata, are cel mult 290 px (cea mai lunga
	# provocare), mai ingusta decat randul de 341, la ~110 px de ▶ si de frana.
	# Ancorata separat, nu intr-un VBox comun: un container ar rotunji centrarea
	# barii cu jumatate de pixel cand linia e mai lata decat ea.
	var mode_line := HBoxContainer.new()
	mode_line.add_theme_constant_override("separation", 10)
	mode_line.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE,
		int(CHARGE_BOTTOM_MARGIN + holder.get_combined_minimum_size().y
			+ MODE_LINE_GAP))
	mode_line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	mode_line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	mode_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mode_line)

	# Contratimp: bara nu se mai incarca. Eticheta mica spune asta, ca
	# jucatorul sa nu astepte o umplere care nu vine.
	_sealed_label = _make_label(16)
	_sealed_label.text = "SEALED"
	_sealed_label.modulate = Color(1.0, 0.85, 0.3)
	_sealed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sealed_label.visible = false
	mode_line.add_child(_sealed_label)

	# Contratimp cu fantoma salvata: timpul ei, ca sa stii pe cine urmaresti.
	_ghost_label = _make_label(16)
	_ghost_label.modulate = Color(0.75, 0.9, 1.0)
	_ghost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ghost_label.visible = false
	mode_line.add_child(_ghost_label)
	# Bonusul carierei (NO RETRY): in aceeasi zona ca SEALED; cele doua
	# moduri nu se suprapun (contratimp vs cursa RACE de cariera).
	_bonus_label = _make_label(16)
	_bonus_label.name = "BonusLabel"
	_bonus_label.modulate = BONUS_COLOR
	_bonus_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bonus_label.visible = false
	mode_line.add_child(_bonus_label)

	# Umplutura e copil al jgheabului, cu 3 px de margine de jur imprejur, ca
	# marginea intunecata sa ramana vizibila si cand bara e plina.
	_charge_fill_style = _panel_style(int((CHARGE_H - 6.0) * 0.5),
		Color(0.3, 0.8, 0.9), Color(0, 0, 0, 0))
	_charge_fill = Panel.new()
	_charge_fill.add_theme_stylebox_override("panel", _charge_fill_style)
	_charge_fill.position = Vector2(3, 3)
	_charge_fill.size = Vector2(0, CHARGE_H - 6.0)
	_charge_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charge_bg.add_child(_charge_fill)


func _build_pause_panel(root: Control) -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause_panel.visible = false
	root.add_child(_pause_panel)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 28)
	_pause_panel.add_child(margin)
	var stack := VBoxContainer.new()
	margin.add_child(stack)
	var box := VBoxContainer.new()
	box.name = "PauseList"
	box.add_theme_constant_override("separation", 12)
	stack.add_child(box)
	_pause_box = box

	var title := _make_label(38)
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var resume := _make_button("RESUME")
	resume.name = "ResumeButton"
	resume.pressed.connect(_close_pause)
	box.add_child(resume)
	_resume_button = resume
	# Si la intoarcerea din SETTINGS-ul pauzei, alegerea revine aici.
	PadFocus.mark_default(resume)
	var settings := _make_button("SETTINGS")
	settings.pressed.connect(func() -> void:
		_pause_panel.visible = false
		_settings.visible = true)
	box.add_child(settings)
	var restart := _make_button("RESTART")
	restart.name = "RestartButton"
	restart.pressed.connect(func() -> void:
		_ask_confirm("RESTART RACE?", "RESTART", restart_requested.emit))
	box.add_child(restart)
	var menu := _make_button("MENU")
	menu.name = "MenuButton"
	menu.pressed.connect(func() -> void:
		_ask_confirm("QUIT TO MENU?", "MENU", menu_requested.emit))
	box.add_child(menu)
	_build_confirm(stack)


## Intrebarea „sigur?" din pauza, in acelasi panou: titlul, ce se pierde, apoi
## butonul care chiar iese si CANCEL (cu focus, ca Enter sa nu confirme).
func _build_confirm(stack: VBoxContainer) -> void:
	_confirm_box = VBoxContainer.new()
	_confirm_box.name = "ConfirmExit"
	_confirm_box.add_theme_constant_override("separation", 12)
	_confirm_box.visible = false
	stack.add_child(_confirm_box)
	_confirm_title = _make_label(34)
	_confirm_title.name = "ConfirmTitle"
	_confirm_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_box.add_child(_confirm_title)
	var note := _make_label(20, false)
	note.text = "Progress in this race will be lost."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 300
	_confirm_box.add_child(note)
	_confirm_yes = _make_button("RESTART")
	_confirm_yes.name = "ConfirmYes"
	_confirm_yes.add_theme_color_override("font_color", Color(1.0, 0.62, 0.52))
	_confirm_yes.add_theme_color_override("font_hover_color", Color(1.0, 0.72, 0.64))
	_confirm_yes.pressed.connect(_confirm_exit)
	_confirm_box.add_child(_confirm_yes)
	_confirm_cancel = _make_button("CANCEL")
	_confirm_cancel.name = "ConfirmCancel"
	_confirm_cancel.pressed.connect(_cancel_confirm)
	_confirm_box.add_child(_confirm_cancel)


## RESTART / MENU din pauza nu ies direct: intai intrebarea.
func _ask_confirm(question: String, yes_text: String, action: Callable) -> void:
	_confirm_action = action
	_confirm_title.text = question
	_confirm_yes.text = yes_text
	_pause_box.visible = false
	_confirm_box.visible = true
	_confirm_cancel.grab_focus.call_deferred()


func _confirm_exit() -> void:
	var action := _confirm_action
	_cancel_confirm()
	get_tree().paused = false
	if action.is_valid():
		action.call()


## Inapoi la lista din pauza (cursa ramane oprita).
func _cancel_confirm() -> void:
	# Alegerea statea pe intrebare (CANCEL o primeste mereu): ascunsa odata cu
	# ea, s-ar pierde, iar de pe maneta n-ai mai avea cum s-o iei inapoi.
	var chosen := _confirm_cancel.has_focus() or _confirm_yes.has_focus()
	_confirm_action = Callable()
	_confirm_box.visible = false
	_pause_box.visible = true
	if chosen:
		_focus_pause_list()


## True cat timp pauza arata intrebarea de confirmare (pentru sonde).
func is_confirming_exit() -> bool:
	return _confirm_box != null and _confirm_box.visible

func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(220, 60)
	button.add_theme_font_override("font", FONT_MEDIUM)
	button.add_theme_font_size_override("font_size", 24)
	return button

func _build_results_panel(root: Control) -> void:
	results = ResultsScreen.new()
	results.name = "Results"
	results.visible = false
	root.add_child(results)
	results.primary_pressed.connect(func() -> void: results_primary.emit())
	results.menu_pressed.connect(func() -> void: menu_requested.emit())


## Ecranul de dupa cursa (vezi ResultsScreen pentru campurile lui `view`). Tot
## ce tine de condus dispare: de aici ecranul e al podiumului.
func show_results(view: Dictionary) -> void:
	results.show_view(view)
	_set_race_hud(false)


## Inapoi la HUD-ul de cursa (sondele refolosesc acelasi HUD dupa rezultate).
func hide_results() -> void:
	results.visible = false
	_set_race_hud(true)


func _set_race_hud(on: bool) -> void:
	if role == Role.GLOBAL:
		_pause_button.visible = on and not _pause_locked
		for driver in drivers:
			driver._set_race_hud(on)
		return
	if role == Role.DRIVER:
		_info_panel.visible = on
		_detail_label.visible = on and OS.is_debug_build()
		_minimap.visible = on
		_set_bottom_row(on)
		if not on:
			_countdown.visible = false
			_offroad_label.visible = false
			_wrong_way_label.visible = false
			position_popup.hide_now()
			flash_message("")
		return
	_pause_button.visible = on and not _pause_locked
	_respawn_button.visible = on
	_touch.visible = on
	_info_panel.visible = on
	_detail_label.visible = on and OS.is_debug_build()
	_minimap.visible = on
	_set_bottom_row(on)
	if not on:
		_countdown.visible = false
		_offroad_label.visible = false
		_wrong_way_label.visible = false
		position_popup.hide_now()
		flash_message("")


## Taietura dintre cursa si podium: ecranul se intuneca de tot, scena se
## schimba pe intuneric, apoi se limpezeste. Acelasi voal ca la repunere.
func cut_out(seconds: float) -> void:
	if _recover_tween != null and _recover_tween.is_valid():
		_recover_tween.kill()
	_recover_tween = create_tween()
	_recover_tween.tween_property(_recover_veil, "modulate:a", 1.0,
		maxf(seconds, 0.05)).set_ease(Tween.EASE_IN)


func cut_in(seconds: float) -> void:
	if _recover_tween != null and _recover_tween.is_valid():
		_recover_tween.kill()
	_recover_tween = create_tween()
	_recover_tween.tween_property(_recover_veil, "modulate:a", 0.0,
		maxf(seconds, 0.05))

## Dupa sosire pauza ramane inchisa: rezultatele sunt deja numarate (cupa e
## si pe disc), iar un RESTART din pauza ar rejuca aceeasi cursa peste punctele
## ei. Fereastra era cat tine mesajul de FINISH, pana apare panoul de rezultate.
var _pause_locked: bool = false

func lock_pause() -> void:
	_pause_locked = true
	_pause_button.visible = false

func _open_pause() -> void:
	if results.visible or _pause_locked:
		return
	get_tree().paused = true
	AudioManager.duck_music(true)
	AudioManager.ui.play(&"ui_pause")
	GameState.reset_touch() # altfel virajul "ramane apasat" peste pauza
	_touch.visible = false
	_pause_button.visible = false
	_respawn_button.visible = false
	_set_bottom_row(false)
	_cancel_confirm()
	_pause_panel.visible = true

func _close_pause() -> void:
	get_tree().paused = false
	AudioManager.duck_music(false)
	_pause_button.visible = true
	# Pe ecranul impartit, touch-ul, RESET-ul si bara de turbo nu sunt ale
	# HUD-ului ferestrei: raman stinse si dupa pauza.
	if role != Role.GLOBAL:
		_touch.visible = true
		_respawn_button.visible = true
		_set_bottom_row(true)
	_pause_panel.visible = false
	_settings.visible = false


## Randul de jos (bara de turbo si linia SEALED / GHOST / CHALLENGE) se ascunde
## in pauza, ca butoanele touch: e construit dupa panourile de pauza, deci se
## desena PESTE ele — in limbile cu randuri mai inalte (japoneza) sau cu texte
## mai late, peste BACK / RESET CAMERA din setari (ProbeLocalization, D).
func _set_bottom_row(on: bool) -> void:
	_charge_bg.get_parent().visible = on
	_sealed_label.get_parent().visible = on

func _unhandled_input(event: InputEvent) -> void:
	# ESC si START (maneta) comuta pauza. B-ul manetei e si el `ui_cancel`, ca
	# ESC: iese din pauza si din intrebare, dar NU o deschide — in cursa e un
	# buton de sub degetul mare, langa TURBO si DRIFT.
	var start := event.is_action_pressed("pause")
	if not start and not event.is_action_pressed("ui_cancel"):
		return
	if _pause_panel.visible and is_confirming_exit():
		# ESC pe intrebare = CANCEL: inapoi la lista, nu in cursa.
		get_viewport().set_input_as_handled()
		_cancel_confirm()
		_focus_pause_list()
	elif _pause_panel.visible or _settings.visible:
		_close_pause()
	elif not results.visible and (start or not event is InputEventJoypadButton):
		_open_pause()
		_focus_pause_list()


## Pauza deschisa din tastatura sau de pe maneta porneste cu RESUME ales, ca
## sagetile / crucea si Enter / A sa aiba de unde pleca. Deschisa cu degetul
## (butonul II) nu alege nimic: pe touch un buton „ales" e doar un chenar in plus.
func _focus_pause_list() -> void:
	if _pause_panel.visible and _resume_button != null:
		_resume_button.grab_focus()

## Contorul de performanta se reimprospateaza de 4 ori pe secunda: destul ca
## sa vezi o cadere, prea rar ca sa palpaie. Cifrele sunt ale cadrului
## PRECEDENT (asa raporteaza RenderingServer), ceea ce nu conteaza la 60 Hz.
## Timpul GPU cere `viewport_set_measure_render_time`, altfel citeste 0.
func _process(delta: float) -> void:
	if not GameState.show_perf:
		if _perf.visible:
			_perf.visible = false
			RenderingServer.viewport_set_measure_render_time(
				get_viewport().get_viewport_rid(), false)
		return
	if not _perf.visible:
		_perf.visible = true
		_perf_clock = 0.0
		_perf_frames = 0
		_perf_phys_max_s = 0.0
		_perf_phys_ticks0 = Engine.get_physics_frames()
		RenderingServer.viewport_set_measure_render_time(
			get_viewport().get_viewport_rid(), true)
	_perf_clock += delta
	_perf_frames += 1
	_perf_phys_max_s = maxf(_perf_phys_max_s,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
	if _perf_clock < 0.25:
		return
	var win_s := _perf_clock
	_perf_clock = 0.0
	# Fizica merge la tick fix (60 Hz): sub 60 fps face MAI MULTI pasi pe
	# cadru, deci costul ei pe cadru = ms pe pas x pasi pe cadru.
	var ticks := Engine.get_physics_frames() - _perf_phys_ticks0
	_perf_phys_ticks0 = Engine.get_physics_frames()
	var frame_ms := win_s * 1000.0 / float(_perf_frames)
	var phys_ms := _perf_phys_max_s * 1000.0
	var steps := float(ticks) / float(_perf_frames)
	_perf_frames = 0
	_perf_phys_max_s = 0.0
	var vp := get_viewport().get_viewport_rid()
	var t := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	var draws := RenderingServer.viewport_get_render_info(vp, t,
		RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.viewport_get_render_info(vp, t,
		RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	# Pasa de UMBRA se numara separat (TYPE_SHADOW): pe Jodhpur adauga 260-1700
	# desene si pana la 1,3M tri peste cele vizibile, iar fara ea contorul
	# arata doar o parte din cadru.
	var ts := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
	var sh_draws := RenderingServer.viewport_get_render_info(vp, ts,
		RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var sh_prims := RenderingServer.viewport_get_render_info(vp, ts,
		RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	# A treia linie: optiunile grafice active, inclusiv inaltimea 3D efectiva.
	# Randul 2: cat din cadru e fizica. Ce ramane din `frame` dupa
	# fizica x pasi e logica, randarea si asteptarea GPU-ului.
	_perf.text = "%d fps  |  %d+%d draws  |  %dk+%dk tri  |  cpu %.1f ms  gpu %.1f ms\nframe %.1f ms  |  phys max %.1f ms x %.1f steps\n%s" % [
		Engine.get_frames_per_second(), draws, sh_draws, prims / 1000,
		sh_prims / 1000,
		RenderingServer.viewport_get_measured_render_time_cpu(vp),
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		frame_ms, phys_ms, steps,
		_gfx_line()]


## Soarele si mediul pistei, cautate o data pe cursa (nu la fiecare
## reimprospatare: un find_children pe tot arborele de 4 ori pe secunda ar
## costa chiar timpul de CPU pe care contorul il masoara).
var _perf_sun: DirectionalLight3D
var _perf_env: WorldEnvironment

## A doua linie a contorului: optiunile grafice EFECTIV active (citite de pe
## viewport, soare si mediu, nu din setari), cu „*" pe cele fortate de un
## comutator de test. Asa o captura de ecran spune singura in ce conditii s-a
## masurat fps-ul.
func _gfx_line() -> String:
	if not is_instance_valid(_perf_sun):
		var suns := get_tree().root.find_children("*", "DirectionalLight3D", true, false)
		_perf_sun = suns[0] as DirectionalLight3D if not suns.is_empty() else null
	if not is_instance_valid(_perf_env):
		var envs := get_tree().root.find_children("*", "WorldEnvironment", true, false)
		_perf_env = envs[0] as WorldEnvironment if not envs.is_empty() else null
	var vpn := get_viewport()
	var msaa := "off"
	match vpn.msaa_3d:
		Viewport.MSAA_2X: msaa = "2x"
		Viewport.MSAA_4X: msaa = "4x"
		Viewport.MSAA_8X: msaa = "8x"
	var h3d := int(DisplayServer.window_get_size().y * vpn.scaling_3d_scale)
	var shadows := "off"
	var shadows_forced := GameState.dbg_shadows > 0
	if _perf_sun != null and _perf_sun.shadow_enabled:
		var two := _perf_sun.directional_shadow_mode \
			== DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		# Si costul pe pixel: distanta pana la care pixelii citesc harta,
		# filtrul (hard = un esantion) si harta insasi.
		shadows = "%s %dm %s %d" % ["2 splits" if two else "1 split",
			roundi(_perf_sun.directional_shadow_max_distance),
			"hard" if GameState.shadow_filter_hard else "soft",
			GameState.shadow_atlas_px()]
		shadows_forced = shadows_forced or GameState.dbg_shadow_dist > 0 \
			or GameState.dbg_shadow_filter > 0 or GameState.dbg_shadow_size > 0
	var glow := "off"
	if _perf_env != null and _perf_env.environment != null \
			and _perf_env.environment.glow_enabled:
		glow = "on"
	var star := func(forced: bool) -> String: return "*" if forced else ""
	return "%s  |  MSAA %s%s  |  3D %dp%s  |  shadows %s%s  |  glow %s%s  |  LOD %dpx%s" % [
		GameState.GFX_TIER_NAMES[GameState.gfx_tier],
		msaa, star.call(GameState.dbg_msaa > 0),
		h3d, star.call(GameState.dbg_scale > 0),
		shadows, star.call(shadows_forced),
		glow, star.call(GameState.dbg_glow > 0),
		roundi(vpn.mesh_lod_threshold), star.call(GameState.dbg_lod > 0)] 		+ _hidden_line()


## Ce familii de decor sunt ascunse de comutatoarele de test, ca o captura sa
## nu poata fi confundata cu jocul intreg.
func _hidden_line() -> String:
	var parts: Array[String] = []
	if GameState.dbg_hide_houses > 0:
		parts.append("houses")
	if GameState.dbg_hide_forest > 0:
		parts.append("forest")
	if GameState.dbg_hide_decor > 0:
		parts.append("decor")
	var out := "" if parts.is_empty() else "  |  hidden: " + ", ".join(parts)
	if GameState.dbg_far > 0:
		out += "  |  view %s*" % GameState.DBG_FAR_NAMES[GameState.dbg_far]
	return out


## Fontul HUD-ului: Barlow Condensed (SIL OFL, vezi
## `assets/fonts/LICENSE_barlow_OFL.txt`). Condensat fiindca panoul de
## telemetrie e ingust si cifrele se schimba des — „142 km/h" si „00:05.5"
## trebuie sa incapa fara sa lateasca panoul la fiecare accelerare.
##
## `preload`, nu `load`: fonturile intra o data, la compilarea scriptului, nu
## la fiecare cursa.
const FONT_BOLD := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const FONT_MEDIUM := preload("res://assets/fonts/BarlowCondensed-Medium.ttf")

## `bold` = cifrele care se citesc dintr-o privire (pozitie, viteza, timp).
## Restul (etichete, butoane, mesaje) merg pe Medium: la aceeasi marime,
## SemiBold peste tot ar face HUD-ul sa tipe uniform si n-ar mai exista
## ierarhie.
func _make_label(font_size: int, bold: bool = true) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", FONT_BOLD if bold else FONT_MEDIUM)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	# Conturul se scaleaza cu textul, nu e fix: 7 px erau potriviti pe fontul
	# implicit, gros, dar pe Barlow Condensed — litere subtiri si apropiate —
	# umpleau golurile din „e"/„a" si randul mic iesea o pata. Aici conturul
	# desparte textul de lume; cand devine mai gros decat linia literei, face
	# exact pe dos.
	label.add_theme_constant_override("outline_size",
		maxi(3, roundi(font_size * 0.16)))
	return label

func setup_minimap(track: Track, cars: Array[Car], focus: Car = null) -> void:
	if role == Role.GLOBAL:
		for driver in drivers:
			driver.setup_minimap(track, cars)
		return
	_minimap.focus = focus
	_minimap.setup(track, cars)

## Telemetria cursei, pe campuri separate: HUD-ul decide cum arata fiecare
## cifra, `Race` doar spune cat e. `speed_kmh` vine deja in km/h.
func set_info(position: int, total_cars: int, lap: int, total_laps: int,
		speed_kmh: float, lap_time: String, best_lap: String) -> void:
	if role == Role.GLOBAL:
		drivers[0].set_info(position, total_cars, lap, total_laps, speed_kmh, lap_time, best_lap)
		return
	_pos_label.text = str(position)
	_pos_total.text = "/%d" % total_cars
	_lap_label.text = tr("LAP %d/%d") % [lap, total_laps]
	_speed_label.text = tr("%.0f km/h") % speed_kmh
	_time_label.text = lap_time
	_best_label.text = tr("BEST  %s") % best_lap


## Linia de dezvoltare de sub panou (recorduri, pista, taste). Ascunsa in
## build-ul de release — vezi `_detail_label`.
func set_detail(text: String) -> void:
	if role == Role.GLOBAL:
		drivers[0].set_detail(text)
		return
	if not _detail_label.visible:
		return
	_detail_label.text = text


## Ca apelantul sa nu compuna degeaba un sir in fiecare cadru intr-un build
## unde linia nici nu se afiseaza.
func wants_detail() -> bool:
	if role == Role.GLOBAL:
		return drivers[0].wants_detail()
	return _detail_label.visible

func show_countdown(text: String) -> void:
	if role == Role.GLOBAL:
		for driver in drivers:
			driver.show_countdown(text)
		return
	_countdown.text = text
	_countdown.visible = text != ""

## Dezactiveaza butonul cat timp repunerea n-ar avea efect (cooldown, countdown,
## cursa terminata). Fara asta, apesi si nu se intampla nimic, fara explicatie.
func set_respawn_enabled(enabled: bool) -> void:
	_respawn_button.disabled = not enabled


## Rafala de abur peste parbriz: ecranul se albeste si se limpezeste la loc.
##
## Nu merge la opacitate 1: la alb complet nu se mai vede NIMIC, iar un hazard
## care iti ia complet vederea pe o dreapta de depasire nu mai e teatru, e
## pedeapsa — exact ce nu vrem aici (vezi FumaroleHazard). La ~0.55 vezi
## drumul prin el, dar te sperii.
##
## Urcarea e mai scurta decat coborarea: aburul te ACOPERA brusc si se
## risipeste lin, ca un nor real prin care ai trecut.
const BLIND_PEAK: float = 0.55

func blind_flash(seconds: float) -> void:
	if role == Role.GLOBAL:
		drivers[0].blind_flash(seconds)
		return
	if _blind_veil == null:
		return
	var hold := maxf(seconds, 0.1)
	var tw := create_tween()
	tw.tween_property(_blind_veil, "modulate:a", BLIND_PEAK, 0.12)
	tw.tween_interval(hold * 0.45)
	tw.tween_property(_blind_veil, "modulate:a", 0.0, hold * 0.75)


## Tranzitia de repunere (#495). Nu pana la negru: in ultima clipa inca vezi
## masina clipind acolo unde a ramas, ca sa stii DE CE esti mutat.
const RECOVER_VEIL_PEAK: float = 0.7

func recovery_fade_in(seconds: float) -> void:
	if role == Role.GLOBAL:
		drivers[0].recovery_fade_in(seconds)
		return
	if _recover_tween != null and _recover_tween.is_valid():
		_recover_tween.kill()
	_recover_tween = create_tween()
	_recover_tween.tween_property(_recover_veil, "modulate:a", RECOVER_VEIL_PEAK,
		maxf(seconds, 0.1)).set_ease(Tween.EASE_IN)


## Dupa teleport: ecranul se limpezeste repede, pe masina deja asezata.
func recovery_fade_out() -> void:
	if role == Role.GLOBAL:
		drivers[0].recovery_fade_out()
		return
	if _recover_tween != null and _recover_tween.is_valid():
		_recover_tween.kill()
	_recover_tween = create_tween()
	_recover_tween.tween_property(_recover_veil, "modulate:a", 0.0, 0.3)


## Negativ = ascuns. Zecimi, nu secunde intregi: la 3 s, „3, 2, 1" sare prea
## rar ca sa simti ca timpul curge; ultima secunda se inroseste.
func set_offroad_clock(seconds: float) -> void:
	if role == Role.GLOBAL:
		drivers[0].set_offroad_clock(seconds)
		return
	if seconds < 0.0:
		_offroad_label.visible = false
		return
	_offroad_label.visible = true
	_offroad_label.text = tr("OFF ROAD") + "\n%.1f" % maxf(seconds, 0.0)
	_offroad_label.add_theme_color_override("font_color",
		Color(1.0, 0.3, 0.2) if seconds < 1.0 else Color(1.0, 0.82, 0.25))


func set_wrong_way(on: bool) -> void:
	if role == Role.GLOBAL:
		drivers[0].set_wrong_way(on)
		return
	if _wrong_way_tween != null and _wrong_way_tween.is_valid():
		_wrong_way_tween.kill()
	_wrong_way_label.visible = on
	_wrong_way_label.modulate.a = 1.0
	if on:
		_wrong_way_tween = create_tween().set_loops()
		_wrong_way_tween.tween_property(_wrong_way_label, "modulate:a", 0.35, 0.35)
		_wrong_way_tween.tween_property(_wrong_way_label, "modulate:a", 1.0, 0.35)


## Popup de depasire: `new_pos` mai mic decat `old_pos` = ai urcat. Il cheama Race
## din PositionWatch (pozitia tinuta, nu schimbarile de o clipa).
func show_position_change(new_pos: int, old_pos: int) -> void:
	if role == Role.GLOBAL:
		drivers[0].show_position_change(new_pos, old_pos)
		return
	position_popup.show_change(new_pos, old_pos)


## Mesajul din centru: 1.2 s plin, apoi se stinge in 0.5 s. Un mesaj nou
## opreste stingerea celui vechi: altfel tween-ul vechi il stingea pe cel nou
## la jumatatea timpului lui (ex. „BONUS LOST" la apasarea RESET, urmat dupa
## 1 s de mesajul repunerii, care ramanea pe ecran doar 0.2 s).
func flash_message(text: String) -> void:
	if role == Role.GLOBAL:
		drivers[0].flash_message(text)
		return
	if _message_tween != null and _message_tween.is_valid():
		_message_tween.kill()
	_message.text = text
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(FLASH_HOLD_S)
	_message_tween.tween_property(_message, "modulate:a", 0.0, FLASH_FADE_S)


## Textul mesajului din centru (gol cand s-a stins de tot). Pentru sonde.
func flash_text() -> String:
	if role == Role.GLOBAL:
		return drivers[0].flash_text()
	return _message.text if _message.modulate.a > 0.0 else ""

## Rezervor sigilat (contratimp de cariera): arata eticheta SEALED.
func set_sealed_turbo(on: bool) -> void:
	_sealed_label.visible = on


## Eticheta "GHOST 3:12.4"; ms <= 0 o ascunde.
func set_ghost_time(ms: int) -> void:
	_ghost_label.visible = ms > 0
	if ms > 0:
		_ghost_label.text = tr("GHOST %s") % TrackCard._format_ms(ms)

## Bonusul carierei (+1 in cursa RACE de cariera): "BONUS +1: NO RETRY", verde
## cat il mai ai. Titlul vine din `CareerConfig.bonus_title`.
func set_bonus(title: String) -> void:
	_bonus_label.text = tr("BONUS +%d: %s") % [Career.BONUS_POINTS, tr(title)]
	_bonus_label.modulate = BONUS_COLOR
	_bonus_label.visible = true


## Bonusul s-a pierdut (aruncat din masina sau RESET): "BONUS LOST", rosu,
## pana la final. Nu se mai intoarce verde in cursa asta.
func set_bonus_lost() -> void:
	_bonus_label.text = "BONUS LOST"
	_bonus_label.modulate = BONUS_LOST_COLOR


func set_turbo(charge: float, boosting: bool, drifting: bool = false) -> void:
	if role == Role.GLOBAL:
		drivers[0].set_turbo(charge, boosting, drifting)
		return
	var filled := clampf(charge, 0.0, 1.0)
	# Dimensiunile se iau de la jgheab, nu din constante: daca layout-ul il
	# intinde vreodata altfel, umplutura il urmeaza in loc sa lase o dunga.
	_charge_fill.size = Vector2(
		(_charge_bg.size.x - 6.0) * filled, _charge_bg.size.y - 6.0)
	var color := Color(0.3, 0.8, 0.9)             # se incarca
	if boosting:
		color = Color(1.0, 0.55, 0.1)              # arde
	elif filled >= 1.0:
		color = Color(1.0, 0.9, 0.2)               # plina, gata de foc
	elif drifting:
		# In drift bara se umple de 2.5x: pulseaza spre alb la 5 Hz, ca
		# rasplata sa se SIMTA cat se intampla, nu doar sa se vada din coada
		# ochiului intr-un colt al ecranului.
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU * 5.0)
		color = color.lerp(Color(0.85, 0.97, 1.0), 0.15 + 0.35 * pulse)
	# Flash-ul de la iesirea din drift (flash_turbo): o clipa spre alb, apoi
	# inapoi. Se stinge aici, nu in _process — HUD-ul primeste set_turbo la
	# fiecare tick de fizica, iar _process-ul lui iese devreme fara perf.
	if _charge_flash > 0.0:
		color = color.lerp(Color.WHITE, _charge_flash)
		_charge_flash = maxf(
			_charge_flash - get_physics_process_delta_time() * 3.3, 0.0)
	_charge_fill_style.bg_color = color
	# Fulgerul se aprinde in culoarea barii cand ai ce arde si sta stins cat
	# timp se incarca: semnalul „apasa ACUM" fara inca un element pe ecran.
	_charge_bolt.modulate = color if (boosting or filled >= 1.0) \
		else Color(1, 1, 1, 0.45 + 0.55 * _charge_flash)


## Turul ghidat (#678): stratul de indicii intra imediat DEASUPRA controalelor
## touch (ca inelele sa se vada peste butoane), dar sub pauza si rezultate.
func add_tutorial_overlay(overlay: Control) -> void:
	var root := _touch.get_parent()
	root.add_child(overlay)
	root.move_child(overlay, _touch.get_index() + 1)


func touch_controls() -> TouchControls:
	return _touch


## Jgheabul barii de turbo, in coordonatele ecranului (evidentierea din tur).
func turbo_bar_rect() -> Rect2:
	if role == Role.GLOBAL:
		return drivers[0].turbo_bar_rect()
	return _charge_bg.get_global_rect()


## Bara de turbo tresare o clipa: chemata la iesirea dintr-un drift (Race, pe
## semnalul Car.drift_ended), ca sa lege rasplata de gestul care a adus-o.
func flash_turbo() -> void:
	if role == Role.GLOBAL:
		drivers[0].flash_turbo()
		return
	_charge_flash = 0.9
