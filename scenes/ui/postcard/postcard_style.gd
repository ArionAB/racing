class_name PostcardStyle
extends RefCounted
## Stilul "carte postala" al meniurilor (dec 2026, macheta dezvoltatorului din
## docs/ui_redesign/): hartie crem pe o harta de calatorie teal, timbre cu
## margine perforata, stampile ruginii, butonul principal galben. Il folosesc
## meniul principal, WORLD CUP si CAREER.
##
## Aici stau culorile, fonturile si fabricile mici (etichete, iconite, cutii);
## desenul hartiei e in `PaperStyleBox`, butoanele in `PostcardButton`, textul
## care se strange singur ca sa incapa (germana, japoneza) in `FitLabel`.
## Arta (iconite SVG, hartie, fundal) o scrie `tools/gen_menu_art.py`.

const ART_DIR := "res://assets/ui/menu/"

## Fundalul (harta) si hartia.
const TEAL := Color("#044146")
const TEAL_DEEP := Color("#022f33")
const CREAM := Color("#f6dcb4")
const CREAM_LIGHT := Color("#fae6c6")
## Cerneala: aproape negru, tras spre teal, ca in macheta.
const INK := Color("#0b2b2d")
const INK_SOFT := Color("#3e5656")
const RUST := Color("#c9431a")
const RUST_DARK := Color("#9c3212")
const YELLOW := Color("#ffbf1e")
const YELLOW_DEEP := Color("#f0a910")
const GOLD := Color("#f2b51f")
const SILVER := Color("#bfc9d0")
const BRONZE := Color("#a4561f")
## Linia punctata si textul stins de pe teal.
const ON_TEAL := Color("#e9d3ae")

const FONT_DISPLAY: FontFile = preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
const FONT_LOGO: FontFile = preload("res://assets/fonts/BarlowSemiCondensed-BlackItalic.ttf")
const FONT_BODY: FontFile = preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")

static var _tex_cache: Dictionary = {}
static var _clean_fonts: Dictionary = {}


## Copie a fontului FARA lantul de rezerva. `Localization` pune Noto Sans JP in
## coada fonturilor Barlow cand limba e japoneza, iar `Font.get_height` ia
## maximul pe tot lantul; copia da inaltimea de design (cea din engleza).
## Buna si ca font pentru texte doar din cifre ("31 / 64", timpi), care nu
## au nevoie de glife japoneze si n-ar trebui sa se inalte odata cu ele.
static func clean_font(font: Font) -> Font:
	var file := font as FontFile
	if file == null:
		return font
	if not _clean_fonts.has(file):
		var copy := FontFile.new()
		copy.data = file.data
		_clean_fonts[file] = copy
	return _clean_fonts[file]


static func base_height(font: Font, font_size: int) -> float:
	return clean_font(font).get_height(font_size)


## Iconita / textura din ART_DIR dupa nume, fara extensie ("flag", "paper").
static func tex(name: String) -> Texture2D:
	if _tex_cache.has(name):
		return _tex_cache[name]
	var t: Texture2D = null
	for ext in [".svg", ".png", ".jpg"]:
		if ResourceLoader.exists(ART_DIR + name + ext):
			t = load(ART_DIR + name + ext) as Texture2D
			break
	_tex_cache[name] = t
	return t


## Fundalul de harta pe tot ecranul.
static func background() -> TextureRect:
	var bg := TextureRect.new()
	bg.name = "PostcardBackground"
	bg.texture = tex("background")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return bg


## Iconita ca TextureRect de marime fixa (latura `side`).
static func icon(name: String, side: float, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.name = "Icon_" + name
	r.texture = tex(name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(side, side)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate = tint
	return r


## Eticheta simpla in fontul machetei.
static func label(text: String, font_size: int, color := INK,
		font: Font = FONT_DISPLAY) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## Eticheta care isi micsoreaza fontul pana incape (vezi FitLabel).
static func fit_label(text: String, max_size: int, min_size: int, color := INK,
		font: Font = FONT_DISPLAY) -> FitLabel:
	var l := FitLabel.new()
	l.text = text
	l.max_font_size = max_size
	l.min_font_size = min_size
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", max_size)
	l.add_theme_color_override("font_color", color)
	return l


## Hartie crem cu colturi rotunjite (cutiile din stanga, antetul).
static func paper(radius := 14.0, color := CREAM) -> PaperStyleBox:
	var sb := PaperStyleBox.new()
	sb.color = color
	sb.radius = radius
	return sb


## Timbru: margine perforata (cartonasele de pista, cartea postala).
static func stamp(color := CREAM) -> PaperStyleBox:
	var sb := PaperStyleBox.new()
	sb.color = color
	sb.perforated = true
	return sb


## Cutie de hartie cu margini interioare.
static func paper_panel(style: StyleBox, pad := Vector4(18, 14, 18, 14)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	style.content_margin_left = pad.x
	style.content_margin_top = pad.y
	style.content_margin_right = pad.z
	style.content_margin_bottom = pad.w
	return p


## Linie subtire orizontala (decorul "—— NEXT: EUROPE CUP ——").
static func rule(color: Color, width := 60.0, thickness := 2.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(width, thickness)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Bara verticala dintre iconita si text.
static func divider(color := INK, height := 40.0, thickness := 3.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(thickness, height)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Spatiu care se intinde (in HBox/VBox).
static func spacer(expand_h := true, expand_v := false) -> Control:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand_h:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s


## Antetul ecranelor: bara de hartie pe toata latimea, cu sageata INAPOI,
## bara verticala, titlul si semnul in carouri in dreapta. `extra` (optional)
## sta intre titlu si carouri — paginatorul de lumi al carierei, treptele de
## nivel din QUICK RACE (acolo fara carouri: `mark` = false, ca in macheta).
static func header(title: String, on_back: Callable, extra: Control = null,
		mark_visible := true) -> PanelContainer:
	var bar := paper_panel(paper(12.0), Vector4(10, 4, 22, 4))
	bar.name = "PostcardHeader"
	bar.custom_minimum_size = Vector2(0, 58)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	bar.add_child(row)
	var back := Button.new()
	back.name = "BackButton"
	back.flat = true
	back.focus_mode = Control.FOCUS_NONE
	back.icon = tex("arrow_left")
	back.expand_icon = true
	back.custom_minimum_size = Vector2(70, 52)
	back.add_theme_constant_override("icon_max_width", 50)
	back.tooltip_text = ""
	back.pressed.connect(on_back)
	row.add_child(back)
	row.add_child(divider(INK, 34.0, 3.0))
	var t := fit_label(title, 56, 28)
	t.name = "Title"
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_stretch_ratio = 1.0
	row.add_child(t)
	if extra != null:
		row.add_child(extra)
	if not mark_visible:
		return bar
	var mark := icon("checker_mark", 0.0)
	mark.custom_minimum_size = Vector2(86, 38)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	return bar


## Radacina de ecran pe tot ecranul, cu filtrul de textura cu mipmap-uri: SVG-urile
## sunt importate mari si se micsoreaza, iar fara mipmap-uri ar purici.
static func prepare_root(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Imaginea pistei, sau un gradient in culoarea ei cat timp lipseste.
static func track_texture(track_index: int) -> Texture2D:
	var texture := TrackInfo.thumbnail(track_index)
	if texture != null:
		return texture
	var info := TrackInfo.for_track(track_index)
	var gradient := Gradient.new()
	gradient.set_color(0, info.accent.darkened(0.55))
	gradient.set_color(1, info.accent.darkened(0.1))
	var fill := GradientTexture2D.new()
	fill.gradient = gradient
	fill.fill_from = Vector2(0, 1)
	fill.fill_to = Vector2(1, 0)
	return fill
