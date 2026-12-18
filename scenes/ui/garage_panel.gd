class_name GaragePanel
extends Control
## GARAJUL: alegerea masinii, pe ecran intreg. Vitrina 3D cu masina care se
## roteste, panou de statistici in dreapta, banda de selectie jos.
##
## Inlocuieste lista de butoane-text din meniu („> Muscle  speed 37 accel 15
## grip 7 mass 1.4"). Cifrele brute nu spuneau nimic: nu stiai daca 37 e mult,
## si nu vedeai masina pe care o alegi.
##
## --- De ce barele arata asa ---
##
## 1. SPEED / ACCEL / GRIP se normalizeaza pe intervalul REAL al garajului
##    (min..max intre masinile existente), nu pe [0, max]. Plafoanele sunt
##    intre 30 si 37 m/s: normalizate de la zero, toate masinile ar fi stat
##    in ultima cincime a barei si diferentele — exact ce alegi — ar fi fost
##    invizibile. Capetele sunt rezervate: `BAR_FLOOR` lasa si cea mai slaba
##    masina cu o bara vizibila, nu goala.
##
## 2. MASA NU e o bara care se umple. `mass_factor` merge de la 0.9 (Politia)
##    la 2.6 (Autobuzul), si nici un capat nu e „mai bun": masa mare impinge,
##    masa mica e impinsa dar se invarte usor (CLAUDE.md principiul 1 —
##    bumping-ul cu masa e mecanica, nu defect; principiul 4 — masinile sunt
##    stiluri, nu upgrade-uri). Desenata ca bara care creste, ar fi spus ca
##    autobuzul e „cel mai bun la masa" si Politia o masina stricata. Deci se
##    deseneaza ca indicator CENTRAT: cursorul pleaca din mijloc spre stanga
##    (usoara) sau spre dreapta (grea), cu eticheta LIGHT/MEDIUM/HEAVY.
##
## 3. Conturul-fantoma arata valoarea masinii ACUM selectate, cat timp te uiti
##    la alta din banda. Poate aparea si la stanga capatului plin (masina din
##    vitrina e mai slaba), nu doar la dreapta — altfel ar citi ca „cat mai ai
##    pana la maxim", care e alta informatie.
##
## 4. SOFERUL e a doua axa de alegere, independenta de masina (decizia
##    dezvoltatorului, 17 oct 2026). Bara DRIVER il schimba cu sageti, nu cu
##    cartonase: skinurile au acelasi corp si se deosebesc prin culori si cap,
##    deci se compara in vitrina, pe masina, nu pe o banda de nume. Bara sta
##    SUB VITRINA, in stanga-jos, nu in panoul de statistici: panoul era deja
##    plin pe 720p (SELECT se termina la un pixel de banda de jos), iar soferul
##    n-are statistici — e o alegere de langa figurina, nu de langa bare. Ca si
##    masina, se COMITE abia la SELECT — un singur buton salveaza amandoua
##    alegerile, ca sa nu existe doua reguli pe acelasi ecran.
##
## 5. MASINILE INCUIATE (19 nov 2026: masinile se castiga in cariera). O masina
##    incuiata se vede intreaga — vitrina, bare, fantoma, in culori pline: e
##    jucaria de pe raft pe care o vrei. Doar cartonasul ei e mai stins si
##    poarta un lacat (desenat, nu un glif: Barlow n-are lacat) in locul bifei,
##    iar SELECT e stins si spune ce lipseste pe UN rand („CAREER: 4 MORE PTS")
##    — panoul nu are voie sa creasca (vezi nota 4). Lacatul il decide numai
##    `Career.is_car_unlocked`. Comutatorul ascuns de dezvoltator: 7 atingeri pe
##    titlu in 3 secunde (exista si in release; vezi `_register_title_tap`).

##
## 6. GARAJUL v2 (nov 2026, dupa macheta dezvoltatorului). Vitrina 3D trece pe
##    TOT ecranul si panourile plutesc peste ea: banner GARAGE in coltul din
##    stanga-sus, panou crem cu antet galben si iconite pe statistici, sageti
##    rotunde langa masina, pastila DRIVER, cartonase cu POZA masinii (randata
##    din acelasi model, deci o masina noua isi primeste singura poza). Ce NU
##    s-a luat din macheta, intentionat: masa ramane axa centrata (nota 2) si
##    fantoma ramane (nota 3); moneda si rotita de setari nu exista (nu avem
##    economie, setarile stau in meniul principal); X-ul de inchidere ramane —
##    macheta n-avea cale de intoarcere.

signal back_pressed

# --- culorile machetei ---
## Bleumarinul panourilor intunecate (banner, sageti, pastila, cartonase).
const NAVY := Color(0.11, 0.13, 0.19, 0.94)
## Cerneala de pe panoul crem: aproape negru, rece.
const INK := Color("#1C2130")
const CREAM := Color("#F4EFE4")
const YELLOW := Color("#F7C331")
const YELLOW_DARK := Color("#D3980F")
## Sina barelor pe panoul crem.
const TRACK := Color("#DCD5C8")
const CARD_BG := Color(0.17, 0.19, 0.25, 0.92)

const ACCENT := YELLOW
const DIM := Color(0.66, 0.70, 0.78)
const TITLE_COLOR := Color(0.95, 0.96, 0.99)
## Conturul-fantoma: cerneala, nu galben stins. Trebuie sa se citeasca drept
## ALT lucru decat umplerea, nu o umplere mai slaba — acum pe fond crem.
const GHOST_COLOR := Color(0.11, 0.13, 0.19, 0.80)

const FONT_BOLD := preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const FONT_MEDIUM := preload("res://assets/fonts/BarlowCondensed-Medium.ttf")

const ICON_GARAGE := preload("res://assets/ui/garage/icon_garage.svg")
const ICON_CAR := preload("res://assets/ui/garage/icon_car.svg")
const ICON_SPEED := preload("res://assets/ui/garage/icon_speed.svg")
const ICON_ACCEL := preload("res://assets/ui/garage/icon_accel.svg")
const ICON_GRIP := preload("res://assets/ui/garage/icon_grip.svg")
const ICON_MASS := preload("res://assets/ui/garage/icon_mass.svg")
const ICON_WHEEL := preload("res://assets/ui/garage/icon_wheel.svg")

## Fractia minima de bara pentru cea mai slaba masina din garaj. Zero ar fi
## aratat ca masina „n-are deloc" statistica respectiva, ceea ce e fals: si
## autobuzul merge cu 30 m/s.
const BAR_FLOOR := 0.18
const BAR_H := 14
const CARD_SIZE := Vector2(152, 118)
## Banda de cartonase: cartonasul + marginea de jos.
const STRIP_H := 156.0
## Latimea panoului de statistici si distanta lui de marginea din dreapta.
const STATS_W := 344.0
const STATS_RIGHT := 24.0
const STATS_TOP := 84.0
## Inaltimea bannerului GARAGE — vitrina isi incepe zona de incadrare sub el.
const HEADER_H := 88.0
## Latura butoanelor de sageata din pastila DRIVER: tinta de deget.
const ARROW_SIZE := 50.0
## Sagetile rotunde de langa masina.
const CAR_ARROW_SIZE := 66.0
## Comutatorul de dezvoltator: atatea atingeri pe titlu, in fereastra asta.
const DEV_TAPS := 7
const DEV_TAP_WINDOW_MS := 3000
## Cat de stins e continutul cartonasului unei masini incuiate (nu lacatul).
const LOCKED_CARD_ALPHA := 0.45

var _preview: CarPreview
var _thumbs: CarThumbs
## Numele soferului din pastila: buton, deschide foaia CHOOSE DRIVER.
var _driver_name: Button
var _picker: DriverPicker
var _arrows: Array[Button] = []
var _car_arrows: Array[Button] = []
## Soferul din vitrina — ca `_shown`, poate diferi de `GameState.selected_driver`
## pana apesi SELECT.
var _shown_driver: int = 0
var _name_label: Label
## Marimea numelui in antet si podeaua pana la care scade ca sa incapa.
const NAME_SIZE := 42
const NAME_MIN_SIZE := 30
var _bars: Array[StatBar] = []
var _mass_meter: MassMeter
var _cards: Array[Button] = []
## Continutul cartonasului (nume + poza), stins cand masina e incuiata.
var _card_bodies: Array[Control] = []
var _card_thumbs: Array[TextureRect] = []
## Bifa „asta e masina mea", cate una per cartonas. Stare separata de bordura:
## vezi nota de la `_refresh_cards`.
var _card_marks: Array[Control] = []
## Lacatul, cate unul per cartonas, in locul bifei. Vizibil = masina incuiata.
var _card_locks: Array[Control] = []
var _title: Label
var _select: Button
var _stats_panel: Control
## Momentele (ms) ultimelor atingeri pe titlu, pentru comutatorul ascuns.
var _dev_taps: Array[int] = []
## Masina din vitrina. Poate diferi de `GameState.selected_car`: te uiti la una
## si inca n-ai apasat SELECT.
var _shown: int = 0
## Limitele garajului, calculate o data: [min, max] pe fiecare statistica.
var _range_speed: Vector2
var _range_accel: Vector2
var _range_grip: Vector2
var _range_mass: Vector2

static var _heavy_italic: FontVariation


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_compute_ranges()
	_shown = GameState.selected_car
	_shown_driver = GameState.selected_driver

	# Vitrina pe TOT ecranul (nota 6). Masina se asaza in dreptunghiul liber,
	# calculat in `_layout` din pozitia panourilor.
	_preview = CarPreview.new()
	_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_preview)

	_build_bottom_shade()
	_build_header()
	_build_stats_panel()
	_build_car_arrows()
	_build_driver_bar()
	_build_card_strip()

	_thumbs = CarThumbs.new()
	add_child(_thumbs)
	_thumbs.thumb_ready.connect(_on_thumb_ready)

	resized.connect(_layout)
	_layout()
	_show(_shown)
	# Un punct castigat (sau o masina zavorata) schimba lacatele chiar daca
	# garajul e deja construit.
	Career.progress_changed.connect(_refresh_locks)


## Intervalele reale ale garajului. Daca cineva adauga un .tres nou in
## GameState.CAR_DATA, barele se rescaleaza singure — conform CLAUDE.md,
## „continut nou = fisier nou, zero modificari in cod".
func _compute_ranges() -> void:
	var speeds: Array[float] = []
	var accels: Array[float] = []
	var grips: Array[float] = []
	var masses: Array[float] = []
	for res in GameState.CAR_DATA:
		var data := res as CarData
		speeds.append(data.max_speed)
		accels.append(data.acceleration)
		grips.append(data.grip)
		masses.append(data.mass_factor)
	_range_speed = Vector2(speeds.min(), speeds.max())
	_range_accel = Vector2(accels.min(), accels.max())
	_range_grip = Vector2(grips.min(), grips.max())
	_range_mass = Vector2(masses.min(), masses.max())


## Zona libera pentru masina si pozitia sagetilor, din marimea REALA a
## panoului (cu stretch `expand`, un ecran 4:3 da 1280x960, unul de telefon
## lung ~1560x720).
func _layout() -> void:
	var w := size.x
	var h := size.y
	if w < 1.0 or h < 1.0:
		return
	var right := w - STATS_W - STATS_RIGHT - 16.0
	var top := HEADER_H - 14.0
	var bottom := h - STRIP_H - 26.0
	var free := Rect2(0.0, top, right, bottom - top)
	_preview.focus_rect = Rect2(free.position.x / w, free.position.y / h,
		free.size.x / w, free.size.y / h)
	var cy := free.get_center().y - CAR_ARROW_SIZE * 0.5
	_car_arrows[0].position = Vector2(free.position.x + 46.0, cy)
	_car_arrows[1].position = Vector2(free.end.x - 46.0 - CAR_ARROW_SIZE, cy)


# ------------------------------------------------------------------ antet

func _build_header() -> void:
	var banner := Banner.new()
	banner.position = Vector2.ZERO
	banner.mouse_filter = Control.MOUSE_FILTER_STOP
	banner.gui_input.connect(_on_title_input)
	banner.add_theme_constant_override("margin_left", 30)
	banner.add_theme_constant_override("margin_right", 64)
	banner.add_theme_constant_override("margin_top", 12)
	banner.add_theme_constant_override("margin_bottom", 14)
	add_child(banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(row)
	row.add_child(_icon(ICON_GARAGE, 52, TITLE_COLOR))
	var title := Label.new()
	title.add_theme_font_override("font", heavy_italic())
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.text = _title_text()
	row.add_child(title)
	_title = title

	var close := Button.new()
	close.text = "X"
	close.custom_minimum_size = Vector2(64, 64)
	close.add_theme_font_override("font", heavy_italic())
	close.add_theme_font_size_override("font_size", 32)
	close.add_theme_color_override("font_color", TITLE_COLOR)
	close.add_theme_color_override("font_hover_color", YELLOW)
	_style_button(close, 16)
	close.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	close.position = Vector2(-STATS_RIGHT - 64.0, 12)
	close.pressed.connect(func() -> void: back_pressed.emit())
	add_child(close)


## Umbra de jos: cartonasele plutesc peste atelier, nu pe o banda opaca. Un
## gradient le da contrast fara sa taie scena.
func _build_bottom_shade() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.04, 0.07, 0.0))
	grad.set_color(1, Color(0.03, 0.04, 0.07, 0.78))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 64
	var shade := TextureRect.new()
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -(STRIP_H + 70.0)
	add_child(shade)


# --------------------------------------------------------- panoul de stat

func _build_stats_panel() -> void:
	var panel := PanelContainer.new()
	var bg := _panel_style(20, CREAM, Color(1, 1, 1, 0.0))
	bg.shadow_color = Color(0, 0, 0, 0.35)
	bg.shadow_size = 14
	bg.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", bg)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-STATS_W - STATS_RIGHT, STATS_TOP)
	panel.custom_minimum_size = Vector2(STATS_W, 0)
	add_child(panel)
	_stats_panel = panel

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	panel.add_child(col)

	# Antetul galben, cu colturile de sus rotunjite ca panoul.
	var head := PanelContainer.new()
	var head_style := StyleBoxFlat.new()
	head_style.bg_color = YELLOW
	head_style.corner_radius_top_left = 20
	head_style.corner_radius_top_right = 20
	head_style.border_color = YELLOW_DARK
	head_style.border_width_bottom = 3
	head_style.content_margin_left = 22
	head_style.content_margin_right = 18
	head_style.content_margin_top = 8
	head_style.content_margin_bottom = 8
	head.add_theme_stylebox_override("panel", head_style)
	col.add_child(head)
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 16)
	head.add_child(head_row)
	head_row.add_child(_icon(ICON_CAR, 46, INK))
	_name_label = Label.new()
	_name_label.add_theme_font_override("font", heavy_italic())
	_name_label.add_theme_font_size_override("font_size", NAME_SIZE)
	_name_label.add_theme_color_override("font_color", INK)
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(_name_label)
	_name_label.resized.connect(_fit_name)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 20)
	col.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var icons := [ICON_SPEED, ICON_ACCEL, ICON_GRIP]
	var labels := ["SPEED", "ACCEL", "GRIP"]
	for i in labels.size():
		var bar := StatBar.new()
		bar.setup(labels[i], _icon(icons[i], 34, INK), _make_label(22, true), BAR_H)
		box.add_child(bar)
		_bars.append(bar)

	_mass_meter = MassMeter.new()
	_mass_meter.setup(_icon(ICON_MASS, 34, INK), _make_label(22, true),
		_make_label(22, true), BAR_H)
	box.add_child(_mass_meter)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)

	var select := Button.new()
	select.text = "SELECT"
	select.custom_minimum_size = Vector2(0, 70)
	select.add_theme_font_override("font", heavy_italic())
	select.add_theme_font_size_override("font_size", 38)
	select.add_theme_color_override("font_color", INK)
	select.add_theme_color_override("font_hover_color", INK)
	select.add_theme_color_override("font_pressed_color", INK)
	select.add_theme_stylebox_override("normal", _select_style(YELLOW, YELLOW_DARK))
	select.add_theme_stylebox_override("hover",
		_select_style(YELLOW.lightened(0.10), YELLOW_DARK))
	var pressed := _select_style(YELLOW.darkened(0.08), YELLOW_DARK)
	pressed.border_width_bottom = 2
	pressed.content_margin_top = 3
	select.add_theme_stylebox_override("pressed", pressed)
	select.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Incuiata: aceeasi inaltime, alt ton. Textul („CAREER: 4 MORE PTS") sta pe
	# un rand si e taiat, nu impins: un buton mai lat ar fi latit panoul.
	select.add_theme_stylebox_override("disabled",
		_select_style(Color("#CFC9BC"), Color("#B3AC9D")))
	select.add_theme_color_override("font_disabled_color", Color("#6E7180"))
	select.clip_text = true
	select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	select.pressed.connect(_on_select_pressed)
	box.add_child(select)
	_select = select


func _select_style(bg: Color, edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(16)
	sb.border_color = edge
	sb.border_width_bottom = 5
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	return sb


# ------------------------------------------------------ sagetile de langa masina

## Doua butoane rotunde, stanga/dreapta masinii: rasfoiesc garajul fara banda
## de jos (pe telefon, degetul mare ajunge la ele fara sa coboare). Doar ARATA
## masina, ca un cartonas — SELECT ramane singura alegere.
func _build_car_arrows() -> void:
	for step in [-1, 1]:
		var button := RoundArrow.new()
		button.direction = step
		button.custom_minimum_size = Vector2(CAR_ARROW_SIZE, CAR_ARROW_SIZE)
		button.size = button.custom_minimum_size
		var circle := _panel_style(int(CAR_ARROW_SIZE * 0.5), NAVY,
			Color(1, 1, 1, 0.10))
		button.add_theme_stylebox_override("normal", circle)
		button.add_theme_stylebox_override("hover",
			_panel_style(int(CAR_ARROW_SIZE * 0.5), NAVY.lightened(0.12),
				Color(1, 1, 1, 0.2)))
		button.add_theme_stylebox_override("pressed",
			_panel_style(int(CAR_ARROW_SIZE * 0.5), NAVY.darkened(0.3),
				Color(1, 1, 1, 0.1)))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var s: int = step
		button.pressed.connect(func() -> void:
			_show(wrapi(_shown + s, 0, GameState.CAR_DATA.size())))
		add_child(button)
		_car_arrows.append(button)


# --------------------------------------------------------------- bara DRIVER

## „(volan) DRIVER  [<] NUME [>]", o pastila in stanga-jos a vitrinei, deasupra
## benzii de cartonase. Numele poarta bifa cand skinul din vitrina e si cel
## salvat — acelasi semn ca pe cartonasele de masini, ca sa citeasca la fel.
func _build_driver_bar() -> void:
	var bar := PanelContainer.new()
	var pill := _panel_style(32, NAVY, Color(1, 1, 1, 0.08))
	pill.content_margin_left = 18
	pill.content_margin_right = 8
	pill.content_margin_top = 7
	pill.content_margin_bottom = 7
	bar.add_theme_stylebox_override("panel", pill)
	# Ancorata jos-stanga si crescuta IN SUS din minimul ei.
	bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = 30
	bar.offset_right = 30
	bar.offset_bottom = -STRIP_H - 14.0
	bar.offset_top = bar.offset_bottom
	add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	row.add_child(_icon(ICON_WHEEL, 34, TITLE_COLOR))
	var head := _make_label(24, true)
	head.text = "DRIVER"
	head.add_theme_color_override("font_color", DIM)
	head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(head)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(4, 0)
	row.add_child(gap)
	var prev := _arrow_button(-1)
	row.add_child(prev)
	# Numele e buton: atins, deschide foaia CHOOSE DRIVER cu toti soferii
	# (macheta dezvoltatorului, 11 dec 2026). Sagetile raman pentru rasfoit.
	_driver_name = Button.new()
	_driver_name.flat = true
	_driver_name.add_theme_font_override("font", heavy_italic())
	_driver_name.add_theme_font_size_override("font_size", 28)
	_driver_name.add_theme_color_override("font_color", YELLOW)
	_driver_name.add_theme_color_override("font_hover_color", YELLOW.lightened(0.35))
	_driver_name.add_theme_color_override("font_pressed_color", YELLOW_DARK)
	_driver_name.add_theme_color_override("font_focus_color", YELLOW)
	_driver_name.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_driver_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_driver_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Latime fixa, ca sagetile sa nu sara cand un nume e mai lung decat altul.
	_driver_name.custom_minimum_size = Vector2(176, ARROW_SIZE)
	_driver_name.pressed.connect(_open_picker)
	row.add_child(_driver_name)
	var next := _arrow_button(1)
	row.add_child(next)
	_arrows = [prev, next]


func _arrow_button(step: int) -> Button:
	var button := RoundArrow.new()
	button.direction = step
	button.chevron = 9.0
	button.custom_minimum_size = Vector2(ARROW_SIZE, ARROW_SIZE)
	var seg := _panel_style(14, Color(0.06, 0.07, 0.11, 0.85), Color(1, 1, 1, 0.06))
	button.add_theme_stylebox_override("normal", seg)
	button.add_theme_stylebox_override("hover",
		_panel_style(14, Color(0.16, 0.18, 0.25, 0.9), Color(1, 1, 1, 0.12)))
	button.add_theme_stylebox_override("pressed",
		_panel_style(14, Color(0.02, 0.03, 0.05, 0.95), Color(1, 1, 1, 0.06)))
	button.add_theme_stylebox_override("disabled", seg)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(func() -> void: _show_driver(_shown_driver + step))
	return button


## Schimba soferul din vitrina, cu intoarcere la capete. Masina ramane si
## vitrina NU isi reseteaza unghiul: figurina se schimba pe loc, sub ochi, ca
## sa se vada exact ce difera.
func _show_driver(index: int) -> void:
	_shown_driver = wrapi(index, 0, GameState.DRIVER_DATA.size())
	_preview.show_car(GameState.CAR_DATA[_shown] as CarData,
		_driver_scene(_shown_driver))
	_refresh_driver_row()


## Foaia CHOOSE DRIVER, construita la prima atingere (cine nu o deschide nu
## plateste nici grila, nici portretele) si pusa DEASUPRA garajului.
func _open_picker() -> void:
	if _picker == null:
		_picker = DriverPicker.new()
		add_child(_picker)
		_picker.driver_chosen.connect(_on_driver_chosen)
		# Inchisa, alegerea se intoarce pe numele soferului, de unde a plecat.
		_picker.closed.connect(func() -> void:
			if PadFocus.pad_mode:
				_driver_name.grab_focus())
	move_child(_picker, -1)
	_picker.open(_shown_driver)


## SELECT DRIVER din foaie: soferul se salveaza pe loc si urca in vitrina.
## Masina ramane cea din vitrina — alegerea ei e tot a butonului SELECT.
func _on_driver_chosen(index: int) -> void:
	GameState.selected_driver = wrapi(index, 0, GameState.DRIVER_DATA.size())
	GameState.save_settings()
	_show_driver(GameState.selected_driver)


func _driver_scene(index: int) -> PackedScene:
	return (GameState.DRIVER_DATA[index] as DriverData).model


func _refresh_driver_row() -> void:
	var skin := GameState.DRIVER_DATA[_shown_driver] as DriverData
	var chosen := _shown_driver == GameState.selected_driver
	# Numele din .tres e in engleza; se traduce la afisare (Localization).
	_driver_name.text = tr(skin.display_name).to_upper() + (" ✓" if chosen else "")
	# Pe o caroserie inchisa figurina nu se vede, deci n-ai ce compara aici;
	# alegerea ramane valabila pentru masinile deschise, doar sagetile se sting.
	# Numele ramane viu: foaia CHOOSE DRIVER isi are soclul ei, deci acolo
	# soferul se vede pe orice masina.
	var open := (GameState.CAR_DATA[_shown] as CarData).open_cockpit
	for arrow in _arrows:
		arrow.disabled = not open
		arrow.modulate.a = 1.0 if open else 0.4


# ------------------------------------------------------------ banda de jos

func _build_card_strip() -> void:
	var strip := MarginContainer.new()
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = -STRIP_H
	strip.add_theme_constant_override("margin_left", 16)
	strip.add_theme_constant_override("margin_right", 16)
	strip.add_theme_constant_override("margin_bottom", 14)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)

	# Se deruleaza orizontal: pe telefon ingust, opt cartonase nu incap.
	# `ScrollContainer` simplu, nu `TouchScrollContainer` — aceea isi forteaza
	# in `_ready` derularea pe VERTICALA (e facuta pentru liste de piste).
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Cu sagetile / maneta, banda se deruleaza dupa cartonasul ales.
	scroll.follow_focus = true
	strip.add_child(scroll)

	# Loc deasupra cartonaselor pentru bifa si lacat, care stau calare pe
	# coltul cartonasului: ScrollContainer taie tot ce iese din el.
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_child(row)

	for i in GameState.CAR_DATA.size():
		var index := i
		var data := GameState.CAR_DATA[i] as CarData
		var card := Button.new()
		card.custom_minimum_size = CARD_SIZE
		# Cu sagetile / maneta rasfoiesti: cartonasul ALES urca in vitrina, fara
		# o apasare in plus (cu degetul, atingerea il alege si il apasa odata).
		# De aceea A / Enter pe el nu mai are ce arata: selecteaza masina.
		card.pressed.connect(func() -> void:
			if PadFocus.pad_mode and index == _shown and card.has_focus():
				_on_select_pressed()
			else:
				_show(index))
		card.focus_entered.connect(func() -> void:
			if index != _shown:
				_show(index))
		card.set_meta(UiSounds.META, &"ui_select")
		row.add_child(card)
		_cards.append(card)

		# Numele sus, poza dedesubt — in copii, nu in textul butonului, ca
		# poza sa nu impinga numele cand apare.
		var body := VBoxContainer.new()
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.offset_top = 6
		body.offset_bottom = -6
		body.offset_left = 6
		body.offset_right = -6
		body.add_theme_constant_override("separation", 0)
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(body)
		var name_label := _make_label(23, true)
		name_label.text = data.display_name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_color_override("font_color", TITLE_COLOR)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(name_label)
		var thumb := TextureRect.new()
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.texture = CarThumbs.cached(data.id)
		body.add_child(thumb)
		_card_bodies.append(body)
		_card_thumbs.append(thumb)

		# Bifa sta CALARE pe coltul din dreapta-sus, ca in macheta: in interior
		# se lovea de numele lungi (Autobuzul, Ambulanta).
		var mark := CheckBadge.new()
		mark.position = Vector2(CARD_SIZE.x - 20.0, -9.0)
		card.add_child(mark)
		_card_marks.append(mark)

		# Lacatul sta in acelasi colt ca bifa (o masina incuiata nu poate fi a ta).
		var lock := LockMark.new()
		lock.position = Vector2(CARD_SIZE.x - 21.0, -10.0)
		lock.visible = false
		card.add_child(lock)
		_card_locks.append(lock)


func _on_thumb_ready(index: int, texture: Texture2D) -> void:
	if index >= 0 and index < _card_thumbs.size():
		_card_thumbs[index].texture = texture


# ------------------------------------------------------------------ stare

## Arata masina `index` in vitrina si in panou. NU o si selecteaza — asta face
## doar butonul SELECT, ca sa poti compara fara sa-ti pierzi alegerea.
func _show(index: int) -> void:
	_shown = clampi(index, 0, GameState.CAR_DATA.size() - 1)
	var data := GameState.CAR_DATA[_shown] as CarData
	var current := GameState.CAR_DATA[GameState.selected_car] as CarData

	_preview.show_car(data, _driver_scene(_shown_driver))
	_preview.reset_spin()
	_name_label.text = tr(data.display_name).to_upper()
	_fit_name()
	_refresh_driver_row()

	# Fantoma arata masina selectata ACUM — si doar cand te uiti la alta.
	var ghost := _shown != GameState.selected_car
	_bars[0].set_values(
		_norm(data.max_speed, _range_speed),
		_norm(current.max_speed, _range_speed) if ghost else -1.0)
	_bars[1].set_values(
		_norm(data.acceleration, _range_accel),
		_norm(current.acceleration, _range_accel) if ghost else -1.0)
	_bars[2].set_values(
		_norm(data.grip, _range_grip),
		_norm(current.grip, _range_grip) if ghost else -1.0)
	_mass_meter.set_values(
		_mass_offset(data.mass_factor), _mass_word(data.mass_factor),
		_mass_offset(current.mass_factor) if ghost else -2.0)

	_refresh_select()
	_refresh_cards()
	# De aici porneste alegerea cu sagetile / maneta (PadFocus).
	for i in _cards.size():
		if i == _shown:
			PadFocus.mark_default(_cards[i])
		else:
			PadFocus.unmark_default(_cards[i])


## Doua stari DIFERITE pe aceeasi banda, si de-aia nu pot arata la fel:
##   „ma uit la ea" (= e in vitrina)  -> rama galbena groasa + fundal ridicat
##   „e masina mea"  (= selectata)    -> bifa galbena rotunda in colt
##
## Prima incercare le dadea amandurora doar o bordura. La captura, cartonasul
## din vitrina disparea in banda iar ochiul citea bifa de pe ALT cartonas ca
## fiind masina afisata. Starea pe care o schimbi cu degetul trebuie sa fie
## cea mai zgomotoasa.
func _refresh_cards() -> void:
	for i in _cards.size():
		var chosen := i == GameState.selected_car
		var looking := i == _shown
		var border := YELLOW if looking else Color(1, 1, 1, 0.08)
		var bg := Color(0.22, 0.25, 0.32, 0.96) if looking else CARD_BG
		var style := _panel_style(14, bg, border)
		style.set_border_width_all(4 if looking else 1)
		_cards[i].add_theme_stylebox_override("normal", style)
		var hover := _panel_style(14, bg.lightened(0.06), border)
		hover.set_border_width_all(4 if looking else 1)
		_cards[i].add_theme_stylebox_override("hover", hover)
		var pressed := _panel_style(14, bg.darkened(0.15), border)
		pressed.set_border_width_all(4 if looking else 1)
		_cards[i].add_theme_stylebox_override("pressed", pressed)
		_cards[i].add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		# Incuiata: continutul stins (lacatul ramane citet) si lacatul in
		# locul bifei.
		var locked := not _is_unlocked(i)
		_card_bodies[i].modulate.a = LOCKED_CARD_ALPHA if locked else 1.0
		_card_locks[i].visible = locked
		_card_marks[i].visible = chosen and not locked


## SELECT dupa masina din vitrina: activ pe o masina deschisa, stins si cu ce
## lipseste pe una incuiata.
func _refresh_select() -> void:
	var car_id := (GameState.CAR_DATA[_shown] as CarData).id
	_select.disabled = not Career.is_car_unlocked(car_id)
	_select.text = locked_select_text(Career.points_missing_for_car(car_id)) \
		if _select.disabled else "SELECT"
	# Textul de incuiere e de trei ori mai lung decat SELECT: la 38 iesea
	# „CAREER: 43 MORE P…" pe panoul de 344 px.
	_select.add_theme_font_size_override("font_size", 27 if _select.disabled else 38)


## Numele masinii incape INTREG in antetul galben: cand nu are loc, fontul
## scade, pana la `NAME_MIN_SIZE` (ca `TrackCard._fit_title`). In vitrina v2
## antetul are ~240 px, iar „KRANKENWAGEN” (de), „CARRO ATTREZZI” (it) si
## „ホットロッド” (ja) ieseau cu 7-12 px peste (garda: ProbeLocalization, D).
func _fit_name() -> void:
	if _name_label == null or _name_label.size.x <= 0.0:
		return
	var font := _name_label.get_theme_font("font")
	var fs := NAME_SIZE
	while fs > NAME_MIN_SIZE and font.get_string_size(_name_label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > _name_label.size.x:
		fs -= 1
	if _name_label.get_theme_font_size("font_size") != fs:
		_name_label.add_theme_font_size_override("font_size", fs)


## Scade fontul lui `label` de la `max_size` pana la `min_size`, pana cand textul
## incape intreg pe latimea lui (eticheta are `clip_text`).
static func fit_label(label: Label, max_size: int, min_size: int) -> void:
	if label == null or label.size.x <= 0.0:
		return
	var font := label.get_theme_font("font")
	var fs := max_size
	while fs > min_size and font.get_string_size(label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > label.size.x:
		fs -= 1
	if label.get_theme_font_size("font_size") != fs:
		label.add_theme_font_size_override("font_size", fs)


## Textul lui SELECT pe o masina incuiata, pe un singur rand.
static func locked_select_text(missing: int) -> String:
	if missing <= 0:
		return String(TranslationServer.translate("CAREER: LOCKED"))
	return String(TranslationServer.translate_plural("CAREER: %d MORE PT",
		"CAREER: %d MORE PTS", missing)) % missing


func _is_unlocked(index: int) -> bool:
	return Career.is_car_unlocked((GameState.CAR_DATA[index] as CarData).id)


## Lacatele si SELECT, fara sa reconstruiasca vitrina.
func _refresh_locks() -> void:
	_title.text = _title_text()
	_refresh_select()
	_refresh_cards()


## Garda sta AICI, nu doar in `disabled`: o tasta, o sonda sau un buton viitor
## care cheama functia direct nu au voie sa aleaga o masina incuiata.
func _on_select_pressed() -> void:
	if not _is_unlocked(_shown):
		return
	GameState.selected_car = _shown
	GameState.selected_driver = _shown_driver
	GameState.save_settings()
	_show(_shown) # fantoma dispare: masina din vitrina E cea selectata


## Repune garajul pe masina si soferul salvati — chemat cand se deschide
## panoul, ca sa nu ramana pe ce te uitai data trecuta fara sa fi apasat SELECT.
## Pozele cartonaselor se randeaza la PRIMA deschidere, nu la pornirea
## meniului: cine nu intra in garaj nu plateste cele opt randari.
func reopen() -> void:
	if _picker != null:
		_picker.hide()
	# Foaia inchisa pe la spate (meniul a ascuns garajul cu ea deschisa) nu
	# apuca sa repuna garajul in navigare.
	PadFocus.trap(self, false)
	_shown_driver = GameState.selected_driver
	_title.text = _title_text()
	_show(GameState.selected_car)
	_thumbs.render_missing()


## Esc / B: inapoi in meniu. Foaia CHOOSE DRIVER, daca e deschisa, il prinde
## inaintea garajului si se inchide doar ea.
func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


# ------------------------------------------- comutatorul ascuns de dezvoltator

func _title_text() -> String:
	return "GARAGE · ALL CARS" if GameState.dev_unlock_all_cars else "GARAGE"


## Doar butonul de mouse: pe telefon atingerea vine si ca mouse emulat
## (`emulate_mouse_from_touch`), iar pe desktop click-ul vine si ca atingere
## emulata (`emulate_touch_from_mouse` in project.godot) — numarand ambele, un
## tap ar fi contat de doua ori.
func _on_title_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_register_title_tap(Time.get_ticks_msec())


## 7 atingeri in 3 secunde comuta `GameState.dev_unlock_all_cars`. Ascuns, dar
## NU legat de `OS.is_debug_build()`: build-ul de iOS e `--export-release`, iar
## dezvoltatorul il foloseste pe telefon. Intoarce true cand a comutat.
func _register_title_tap(now_ms: int) -> bool:
	_dev_taps.append(now_ms)
	while not _dev_taps.is_empty() and now_ms - _dev_taps[0] > DEV_TAP_WINDOW_MS:
		_dev_taps.pop_front()
	if _dev_taps.size() < DEV_TAPS:
		return false
	_dev_taps.clear()
	GameState.dev_unlock_all_cars = not GameState.dev_unlock_all_cars
	# Stins cu o masina necastigata selectata: selectia cade pe garajul de start.
	# INAINTE de salvare: `ensure_selected_car` nu scrie pe disc, iar aici
	# jucatorul a comutat el ceva, deci selectia noua se salveaza odata cu el.
	if not GameState.dev_unlock_all_cars:
		Career.ensure_selected_car()
	GameState.save_settings()
	_title.text = _title_text()
	_show(_shown)
	return true


# ------------------------------------------------------------ normalizare

## Fractia de bara pentru `value`, pe intervalul `limits` (x = min, y = max) al
## garajului, cu `BAR_FLOOR` rezervat capatului de jos. Daca toate masinile au
## aceeasi valoare, intervalul e zero si toate primesc bara plina — altfel ar
## iesi o impartire la zero pentru o diferenta care nu exista.
func _norm(value: float, limits: Vector2) -> float:
	var span := limits.y - limits.x
	if span < 0.0001:
		return 1.0
	var t := (value - limits.x) / span
	return BAR_FLOOR + t * (1.0 - BAR_FLOOR)


## Pozitia cursorului de masa, in [-1, 1], cu 0 = mijlocul garajului. Semnul e
## ce conteaza: negativ = mai usoara decat media, pozitiv = mai grea. Nu e o
## nota, e un loc pe o axa.
func _mass_offset(mass: float) -> float:
	var mid := (_range_mass.x + _range_mass.y) * 0.5
	var half := (_range_mass.y - _range_mass.x) * 0.5
	if half < 0.0001:
		return 0.0
	return clampf((mass - mid) / half, -1.0, 1.0)


func _mass_word(mass: float) -> String:
	var t := _mass_offset(mass)
	if t < -0.33:
		return "LIGHT"
	if t > 0.33:
		return "HEAVY"
	return "MEDIUM"


# ------------------------------------------------------------------ stil

static func _panel_style(radius: int, bg: Color = NAVY,
		border: Color = Color(1, 1, 1, 0.10)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.anti_aliasing = true
	return sb


func _style_button(button: Button, radius: int) -> void:
	button.add_theme_stylebox_override("normal", _panel_style(radius))
	button.add_theme_stylebox_override("hover",
		_panel_style(radius, NAVY.lightened(0.10)))
	button.add_theme_stylebox_override("pressed",
		_panel_style(radius, NAVY.darkened(0.3)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _make_label(font_size: int, bold: bool) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", FONT_BOLD if bold else FONT_MEDIUM)
	label.add_theme_font_size_override("font_size", font_size)
	return label


## Iconita SVG (alba in fisier), colorata prin `modulate`.
static func _icon(tex: Texture2D, side: int, tint: Color) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.modulate = tint
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Barlow Condensed SemiBold, ingrosat si inclinat: titlurile machetei (GARAGE,
## numele masinii, SELECT). Variatie de font, nu un font nou in build.
static func heavy_italic() -> FontVariation:
	if _heavy_italic == null:
		_heavy_italic = FontVariation.new()
		_heavy_italic.base_font = FONT_BOLD
		_heavy_italic.variation_embolden = 0.7
		_heavy_italic.variation_transform = Transform2D(
			Vector2(1.0, 0.0), Vector2(0.2, 1.0), Vector2.ZERO)
	return _heavy_italic


# --------------------------------------------- bannerul GARAGE (clasa interna)

## Placa bleumarin din coltul ecranului, cu marginea din dreapta taiata oblic
## si o dunga galbena paralela cu taietura. Desenata, ca sa creasca odata cu
## titlul („GARAGE · ALL CARS" e mai lung).
class Banner extends MarginContainer:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var slant := h * 0.42
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, 0), Vector2(w, 0), Vector2(w - slant, h), Vector2(0, h)]),
			GaragePanel.NAVY)
		var gap := 12.0
		var band := 16.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(w + gap, 0), Vector2(w + gap + band, 0),
			Vector2(w + gap + band - slant, h), Vector2(w + gap - slant, h)]),
			GaragePanel.YELLOW)
		draw_rect(Rect2(0, h - 5.0, (w - slant) * 0.62, 5.0), GaragePanel.YELLOW)


# --------------------------------------------- sageata rotunda (clasa interna)

## Buton cu chevron desenat (nu glif „<": in Barlow e subtire si asezat jos).
class RoundArrow extends Button:
	var direction := 1
	var chevron := 12.0

	func _draw() -> void:
		var c := size * 0.5
		var d := float(direction)
		var col := GaragePanel.TITLE_COLOR
		if disabled:
			col.a = 0.4
		var pts := PackedVector2Array([
			c + Vector2(-d * chevron * 0.45, -chevron),
			c + Vector2(d * chevron * 0.55, 0.0),
			c + Vector2(-d * chevron * 0.45, chevron)])
		draw_polyline(pts, col, chevron * 0.42, true)


# ------------------------------------------------- bifa rotunda (clasa interna)

class CheckBadge extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(27, 27)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 13.5, GaragePanel.YELLOW, true, -1.0, true)
		draw_polyline(PackedVector2Array([
			c + Vector2(-6.5, 0.5), c + Vector2(-2.0, 5.0), c + Vector2(6.5, -4.5)]),
			GaragePanel.INK, 3.2, true)


# ------------------------------------------------- lacatul (clasa interna)

## Lacat mic pe cartonas: toarta + corp + gaura cheii, desenat ca lacatul
## lumilor sigilate din CareerPanel. Desenat, nu glif: Barlow Condensed n-are
## lacat, iar un emoji ar depinde de fontul sistemului.
class LockMark extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(30, 30)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Insigna rotunda bleumarin (sta calare pe coltul cartonasului, deci si
	## peste atelier) cu lacatul alb in ea.
	func _draw() -> void:
		var col := GaragePanel.TITLE_COLOR
		var c := size * 0.5
		draw_circle(c, 15.0, Color(0.07, 0.08, 0.12), true, -1.0, true)
		draw_circle(c, 15.0, Color(1, 1, 1, 0.25), false, 1.5, true)
		var cx := c.x
		draw_arc(Vector2(cx, 12.0), 4.6, PI, TAU, 12, col, 2.2, true)
		draw_line(Vector2(cx - 4.6, 12.0), Vector2(cx - 4.6, 14.5), col, 2.2, true)
		draw_line(Vector2(cx + 4.6, 12.0), Vector2(cx + 4.6, 14.5), col, 2.2, true)
		draw_rect(Rect2(cx - 7.0, 14.0, 14.0, 9.5), col)
		draw_circle(Vector2(cx, 18.5), 1.6, Color(0.07, 0.08, 0.12))


# ------------------------------------------- bara de statistica (clasa interna)

## O linie „(iconita) ETICHETA / bara": umplere galbena pe sina, plus conturul
## masinii de comparatie. Desenata cu _draw: fantoma poate cadea oriunde pe
## sina, inclusiv sub umplere.
class StatBar extends HBoxContainer:
	var _label: Label
	var _bar: BarDraw

	func setup(text: String, icon: Control, label: Label, height: int) -> void:
		add_theme_constant_override("separation", 14)
		add_child(icon)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(col)
		_label = label
		_label.text = text
		_label.add_theme_color_override("font_color", GaragePanel.INK)
		col.add_child(_label)
		_bar = BarDraw.new()
		_bar.custom_minimum_size = Vector2(0, height)
		col.add_child(_bar)

	func set_values(fill: float, ghost: float) -> void:
		_bar.fill = fill
		_bar.ghost = ghost
		_bar.queue_redraw()


## Sina + umplere, amandoua cu capete rotunde.
static func _pill(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(rect.size.y * 0.5))
	sb.anti_aliasing = true
	canvas.draw_style_box(sb, rect)


class BarDraw extends Control:
	var fill: float = 0.0
	## < 0 = fara fantoma (masina din vitrina e chiar cea selectata).
	var ghost: float = -1.0

	func _draw() -> void:
		var h := size.y
		GaragePanel._pill(self, Rect2(Vector2.ZERO, size), GaragePanel.TRACK)
		var w := size.x * clampf(fill, 0.0, 1.0)
		if w > 1.0:
			GaragePanel._pill(self, Rect2(Vector2.ZERO, Vector2(maxf(w, h), h)),
				GaragePanel.YELLOW)
		if ghost >= 0.0:
			var gx := size.x * clampf(ghost, 0.0, 1.0)
			# Linie verticala care iese din sina: se citeste ca un REPER, nu ca
			# o a doua umplere. Poate cadea si in stanga capatului galben.
			draw_rect(Rect2(Vector2(gx - 1.5, -4.0), Vector2(3.0, h + 8.0)),
				GaragePanel.GHOST_COLOR, true)


## Indicatorul de masa: cursor pe o axa cu zero la mijloc. Vezi nota 2 din
## antetul fisierului — masa nu e o nota, deci nu e o bara care se umple.
class MassMeter extends HBoxContainer:
	var _label: Label
	var _word: Label
	var _axis: MassDraw

	func setup(icon: Control, label: Label, word: Label, height: int) -> void:
		add_theme_constant_override("separation", 14)
		add_child(icon)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(col)
		var head := HBoxContainer.new()
		_label = label
		_label.text = "MASS"
		_label.add_theme_color_override("font_color", GaragePanel.INK)
		head.add_child(_label)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(spacer)
		_word = word
		_word.add_theme_color_override("font_color", GaragePanel.INK)
		head.add_child(_word)
		col.add_child(head)
		_axis = MassDraw.new()
		_axis.custom_minimum_size = Vector2(0, height)
		col.add_child(_axis)

	func set_values(offset: float, word: String, ghost: float) -> void:
		_word.text = word
		_axis.offset = offset
		_axis.ghost = ghost
		_axis.queue_redraw()


class MassDraw extends Control:
	var offset: float = 0.0
	## <= -2 = fara fantoma. Nu -1: -1 e o pozitie VALIDA (cea mai usoara).
	var ghost: float = -2.0

	func _draw() -> void:
		var h := size.y
		var mid := size.x * 0.5
		GaragePanel._pill(self, Rect2(Vector2.ZERO, size), GaragePanel.TRACK)
		var x := mid + mid * clampf(offset, -1.0, 1.0)
		# Bara de la zero pana la cursor: lungimea spune CAT, iar partea pe care
		# cade spune INCOTRO.
		var from_x := minf(mid, x)
		var w := absf(x - mid)
		if w > 1.0:
			draw_rect(Rect2(Vector2(from_x, 0.0), Vector2(w, h)),
				GaragePanel.YELLOW, true)
		# Zero-ul: fara el, cursorul n-ar avea fata de ce sa fie citit.
		draw_rect(Rect2(Vector2(mid - 1.0, -3.0), Vector2(2.0, h + 6.0)),
			Color(GaragePanel.INK, 0.35), true)
		if ghost > -2.0:
			var gx := mid + mid * clampf(ghost, -1.0, 1.0)
			draw_rect(Rect2(Vector2(gx - 1.5, -4.0), Vector2(3.0, h + 8.0)),
				GaragePanel.GHOST_COLOR, true)
		# Cursorul: un buton galben cu contur de cerneala, ca un glisor.
		draw_circle(Vector2(x, h * 0.5), h * 0.78, GaragePanel.INK, true, -1.0, true)
		draw_circle(Vector2(x, h * 0.5), h * 0.78 - 2.5, GaragePanel.YELLOW,
			true, -1.0, true)
