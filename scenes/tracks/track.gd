@tool
class_name Track
extends Node3D
## Generator de pista 3D din puncte de control. O pista noua = o subclasa
## care da alte puncte + fractiile pentru rampe/hazarde — atat.
## @tool: pista se construieste si IN EDITOR (preview la deschiderea
## scenei); nodurile generate nu se salveaza (nu primesc owner).
##
## Filosofia peretilor (stil Ignition): pe EXTERIORUL circuitului gard peste
## tot; pe INTERIOR doar unde soseaua e inaltata. La nivelul solului
## interiorul e deschis -> scurtaturi prin iarba lenta = risc/recompensa.

## Emis la capatul fiecarei faze din `rebuild()` (vezi `BUILD_STEPS`), ca
## ecranul de incarcare sa-si mute bara intre pasi (LoadingScreen). NU lasa
## niciun cadru sa treaca: constructia ramane un singur apel sincron, deci
## pista iese identica cu cea fara ecran. Fara ascultatori nu costa nimic.
signal build_step(step: StringName)
## Fazele emise de `build_step`, in ordine. "pregatire" acopera si `_ready`-ul
## decorului manual, care ruleaza inaintea pistei (copiii intai).
const BUILD_STEPS: Array[StringName] = [&"pregatire", &"drum", &"obstacole",
	&"umeri", &"decor", &"teren", &"umbre", &"apa"]

## Tenta petelor de muschi din zonele de sol cu alfa < 1 (Kyoto POI D).
const GROUND_MOSS_TINT := Color(0.34, 0.42, 0.16)

const WALL_HEIGHT: float = 1.3
## Cate repetitii de textura de suprafata intra intr-un metru de lume.
## 0.08 = o dala la 12.5m — destul de mare cat sa nu se vada tiparul repetandu-se,
## destul de mica cat granulatia sa fie vizibila la nivelul soselei.
## Cate repetitii de textura pe metru, pe teren.
##
## Era 0.08 = o repetitie la 12.5 m. La viteza, granulatia devenea sub-pixel si
## nisipul citea ca o pata uniforma — masurat, deviatia de luminanta era 1.48,
## adica sub un nivel. 0.32 = o repetitie la 3.1 m, unde granulatia se vede.
const SURFACE_TILING: float = 0.32
## A doua scara, mult mai lenta: rupe tiparul de repetitie al primei. Fara ea, o
## textura deasa arata ca o tapiterie pe suprafetele mari.
const SURFACE_TILING_MACRO: float = 0.022
## Soseaua e un "dig" solid: un mesh fara grosime lasa masina sa treaca
## prin el la viteza (depenetrarea o poate impinge pe partea gresita).
const ROAD_THICKNESS: float = 3.0

## Poarta de start folosita cand nici pista, nici tema nu cer alta.
## Vezi [member gate_model] pentru cum se suprascrie.
const DEFAULT_GATE_MODEL: String = "res://assets/models/structures/start_gate.glb"

## Creasta de fly-off: urcare cu panta CRESCATOARE care se termina intr-o
## muchie (nu un cocoas lin — vezi FlyoffKicker pentru de ce).
const FLYOFF_RISE_LEN: float = 12.0
const FLYOFF_HEIGHT: float = 2.8
## Latura amprentei in care se cauta masini care au ratat aterizarea.
const FLYOFF_NET_EXTENT: float = 130.0
## Plafonul plasei, sub cea mai joasa sosea din amprenta.
const FLYOFF_NET_CEILING_DROP: float = 6.0
## Podeaua plasei, tot relativ la sosea.
const FLYOFF_NET_FLOOR_DROP: float = 45.0

## Personalitatea pistei — suprascrise de subclase.
var track_name: String = "Pista"
## Jumatatea latimii soselei, in metri. Ingust = tehnic, lat = vitezomanie.
##
## NU se citeste direct din generatoare: acolo se cheama [method width_at] sau
## [method width_at_index]. Deocamdata amandoua intorc exact valoarea asta,
## deci comportamentul e neschimbat — dar toate cele ~44 de locuri care
## dimensionau ceva dupa latime trec printr-un singur punct, iar profilul de
## latime pe sectoare (#236 pasul 2) devine o schimbare intr-o functie in loc
## de una in patruzeci. Vezi [method width_at].
var half_width: float = 7.0

## Din ce e facut drumul: "asphalt" (implicit), "dirt" — nisip batatorit —
## sau "snow" — zapada batatorita (malul Baikalului).
##
## NU e o intrare in tema, si asta e deliberat: Okinawa manual imparte tema
## "island" cu Okinawa v2 — si nu doar tema, ci LUMEA, pana la samanta (vezi
## world_seed_name). Pus in tema, drumul de nisip ar fi schimbat amandoua
## pistele; aici schimba exact pista care l-a cerut.
##
## Ce atarna de el, in ordinea in care se vede din masina:
##   - materialul soselei — nisip/zapada in loc de asfalt, fara sheen
##     (_build_road);
##   - marcajele — un drum nepavat n-are linie de mijloc (_build_center_line);
##     bordurile dispar pe nisip dar RAMAN pe zapada (vezi _build_kerbs);
##   - urmele coapte in pista — DISPAR complet (_build_tire_marks): pe o
##     suprafata pe care masinile lasa urme reale in fiecare cadru, o urma
##     desenata dinainte nu se adauga la ele, le contrazice;
##   - masinile — ridica praf si lasa urme cat timp RULEAZA pe el, nu doar cand
##     derapeaza (Car._on_loose_ground); pe zapada praful e alb-albastrui si
##     brazda e zapada presata (vezi trail_mark_color).
var road_surface: String = "asphalt"

## Drumul e o suprafata AFANATA (pamant, nisip)?
##
## Intrebarea o pun masinile, in fiecare cadru, ca sa stie daca scot praf de sub
## roti si daca depun urme rulind. E o functie, nu o comparatie imprastiata prin
## cod: daca maine apare "gravel", se schimba un singur loc.
func road_is_loose() -> bool:
	return road_surface != "asphalt"

## Drumul e afanat LA FRACTIA asta? Varianta pe fractie a lui [method road_is_loose],
## pentru pistele cu asfalt pe o parte din bucla si pamant pe alta
## ([method _dirt_ranges]): linia de mijloc, bordurile, praful si urmele masinii
## intreaba de unde se afla roata, nu de toata pista. Pe o pista fara intervale
## de pamant raspunsul e exact cel al lui `road_is_loose()`.
func road_is_loose_at(frac: float) -> bool:
	return road_is_loose() or is_dirt_at(frac)

## Culoarea prafului ridicat DE PE SOSEA.
##
## Praful de pe teren isi ia culoarea din theme_ground_tint (vezi
## Car._update_dust), si asa trebuie sa ramana: norul e al suprafetei pe care
## calca roata, iar nisipul drumului nu e acelasi cu nisipul coraligen al plajei
## de langa el — e mai auriu si mai inchis (vezi DIRT_ROAD_COLOR).
func road_dust_color() -> Color:
	if road_surface == "snow":
		return SNOW_ROAD_COLOR
	# Pe o pista cu asfalt si portiuni de pamant (`_dirt_ranges`), masina ridica
	# praf de pe SOSEA doar unde e pamant (vezi Car._on_loose_ground), deci orice
	# praf "de pe sosea" are culoarea pamantului, nu a asfaltului.
	return dirt_road_color() if (road_is_loose() or has_dirt_ranges()) \
		else asphalt_color()

## Suprafata pe care masinile lasa brazde rulind (vezi SandTrail).
##
## O singura culoare pe pista, fiindca materialul urmelor e unul singur, partajat
## de toate masinile. Se alege suprafata pe care se lasa CELE MAI MULTE urme: pe
## o pista cu drum afanat aia e chiar drumul, pe una cu asfalt e terenul de
## langa el — pe asfalt nu se depune nimic.
func trail_surface_color() -> Color:
	if road_surface == "snow":
		return SNOW_ROAD_COLOR
	# Pista cu portiuni de pamant: pe ele chiar drumul poarta urme, iar pe
	# asfalt nu se depune nimic — aceeasi regula "cele mai multe urme", deci
	# culoarea drumului de pamant, nu a terenului.
	return dirt_road_color() if (road_is_loose() or has_dirt_ranges()) \
		else theme_ground_tint

## Cat de INCHISA e brazda fata de suprafata pe care e lasata, pe drumurile de
## pamant/nisip. Tinta e o brazda, nu vopsea: nisipul rascolit isi pierde din
## lumina fiindca boabele stau altfel si pentru ca sub crusta uscata e material
## mai umed.
##
## 0.42 a stat aici cat timp umbrirea din shader avea semnul INVERSAT si LUMINA
## mijlocul brazdei — cele doua se anulau, deci cifra parea potrivita. Dupa ce
## gradientul a fost reparat, ele se ADUNA: numai DARKEN-ul dadea o dara cu 78
## de trepte sub sol, iar cu basin/tread peste el se ajungea la -116 (masurat pe
## imagine), adica pacura. Referinta (Beach Buggy Racing 2, nisip) sta la -31.
##
## Acum inchiderea vine din shader, unde e MODELATA — fund inchis, maluri
## deschise — nu dintr-o scadere uniforma pe toata placuta.
const TRAIL_MARK_DARKEN: float = 0.26

## Profilul brazdei per suprafata: latime (m), opacitatea miezului, opacitatea
## buzei. Astea sunt cele trei numere care fac diferenta intre "urma pe nisip"
## si "urma pe pamant batatorit".
##
## - nisip/pamant afanat: brazda cea mai lata si mai adanca, buza cea mai tare
##   — boabele se surpa si se aduna pe margini.
## - zapada: fagas ingust si compact, buza clara (zapada tine muchia).
## - restul (pamant tare): urma abia se vede, buza aproape zero.
## Soseaua temei e inchisa la culoare? Pragul e pe luminanta tintului de drum:
## sub 0.40 orice luminare a brazdei se citeste ca dunga palida.
func _road_is_dark() -> bool:
	var c := dirt_road_color()
	return road_is_loose() and (c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722) < 0.40


## `lip` e cat de tare se lumineaza malul dinspre soare — proprietatea care face
## dara sa se citeasca drept ADANCITURA, nu pata. Vezi tools/ProbeRelief.tscn:
## garda cere raport lumina/umbra peste 0.25 (ghidul are 0.68).
##
## ATENTIE la `basin` si `tread`: se INMULTESC in shader, si amandoua taie din
## albedo. Valorile de dinainte (0.50 / 0.70) fusesera reglate cat timp umbrirea
## avea semnul INVERSAT — adica pe o matematica in care nu inchideau nimic. Dupa
## ce gradientul a fost reparat, aceleasi cifre lasau fundul brazdei la 0.24 din
## culoare: masurat pe imagine, media darei era -116 fata de sol, cu 75% din ea
## sub -60. Adica pacura, nu nisip rascolit. Referinta (Beach Buggy Racing 2, pe
## nisip) sta la -31.
func trail_profile() -> Dictionary:
	# Buza se scaleaza dupa cat de DESCHISA e soseaua. Pe nisipul Okinawei un
	# plus de lumina se pierde in stralucire; pe cenusa Strombolilui (tint 0.33)
	# acelasi plus e o dunga alba. Masurat cu ProbeRelief: cu buza fixa,
	# raportul lumina/umbra era 0.35 pe Okinawa dar peste 30 pe Stromboli.
	# Factorul se calculeaza, nu se scrie per pista — altfel fiecare tema noua
	# ar cere inca o ramura aici.
	var lit := dirt_road_color()
	var road_l := lit.r * 0.2126 + lit.g * 0.7152 + lit.b * 0.0722
	var lip_scale := clampf(road_l / 0.62, 0.06, 1.0)
	if road_surface == "dirt" or (road_surface == "asphalt" and has_dirt_ranges()):
		# Pamantul afanat tine cel mai bine amprenta: bazin adanc, model clar.
		return {"width": 0.60, "core": 0.66, "basin": 0.34, "tread": 0.48, "lip": 2 * lip_scale}
	# Pamant tare: urma abia se vede, si nu retine modelul anvelopei.
	return {"width": 0.46, "core": 0.40, "basin": 0.18, "tread": 0.24, "lip": 1.7 * lip_scale}


## Culoarea FINALA a brazdei de rulare (SandTrail o pune direct pe material).
##
## Pe nisip e suprafata intunecata cu TRAIL_MARK_DARKEN. Pe zapada, aceeasi
## reteta ar da o dara gri-noroi: zapada presata nu doar ca e mai intunecata,
## e mai ALBASTRA — fagasul compact devine semi-transparent si tine umbra
## cerului, in timp ce spulberul din jur ramane alb. Coeficientii per canal
## coboara rosul mai tare decat albastrul exact ca sa pastreze racoarea.
func trail_mark_color() -> Color:
	if road_surface == "snow":
		var s := SNOW_ROAD_COLOR
		return Color(s.r * 0.68, s.g * 0.74, s.b * 0.86)
	return trail_surface_color().darkened(TRAIL_MARK_DARKEN)

## Sursa semintei pentru tot ce e procedural-aleator in lume: faza dunelor,
## imprastierea decorului, falezele, siluetele de orizont, stalpii.
##
## Gol = numele pistei, deci o pista noua primeste automat alta lume — exact ce
## vrei in mod normal. Se completeaza cand doua piste trebuie sa aiba EXACT
## aceeasi lume si difera doar prin nume, adica in cazul unei VARIANTE: Okinawa
## manual e copia lui Okinawa v2 pe care se aseaza decor de mana, iar daca faza
## dunelor ar diferi, terenul de sub obiectele asezate pe una n-ar mai fi cel
## de pe cealalta.
var world_seed_name: String = ""


## Samanta lumii. Vezi [member world_seed_name].
func _world_seed() -> int:
	var src := world_seed_name if not world_seed_name.is_empty() else track_name
	return src.hash()

## Modelul portii de start AL PISTEI. Gol = ce cere tema (cheia `gate_model`);
## daca nici tema nu cere nimic, [constant DEFAULT_GATE_MODEL].
##
## Poarta e primul lucru pe care il vezi la countdown, deci tine de identitatea
## pistei, nu de mobilierul comun: o pista de iarna vrea alta silueta decat una
## de plaja. Doua nivele, fiindca sunt doua intrebari diferite — "toate pistele
## din tema asta au poarta de lemn" se scrie pe TEMA, "pista asta anume are
## poarta ei" se scrie PE PISTA, din Inspector (vezi
## TrackFromPath.custom_gate_model).
##
## "none" = fara poarta deloc, nici macar stalpii procedurali de fallback.
var gate_model: String = ""

## Tema vizuala: fiecare pista isi defineste LUMEA (teren, cer, decor).
var theme_decor: String = "forest" # cheie in Track.themes()
var theme_ground_tint := Color(0.45, 0.72, 0.33)
var theme_sky_top := Color(0.30, 0.50, 0.80)
var theme_sky_horizon := Color(0.72, 0.84, 0.95)
var theme_fog := Color(0.75, 0.85, 0.95)
var theme_hill_color := Color(0.25, 0.45, 0.22)
var theme_sun_color := Color(1.0, 0.97, 0.9)
## Expunerea si taria soarelui.
##
## Se calibreaza IMPREUNA, masurand pixelii dintr-un snapshot fata de culoarea
## din style_bible — nu din ochi. Procedura, daca trebuie refacuta:
##   1. randezi `Snapshot.tscn -- --track=0 --frac=0.2 --size=40`
##   2. citesti media pe o zona de nisip departe de drum
##   3. o compari cu #D8A86A (sand_mid)
## Pe desert, combinatia de mai jos a coborat eroarea de la 198 la 10 (din 255).
var theme_exposure: float = 1.0
## Umbre dinamice de la soare. Vezi comentariul lung din _build_environment:
## e o abatere asumata de la CLAUDE.md, cu un singur loc de unde se stinge daca
## primul test pe device nu tine 60fps.
var theme_shadows: bool = true
## Nivelul grafic al jucatorului (GameState.gfx_tier), scris de GameState la
## pornire si la schimbarea setarii. Static si nu citit din autoload fiindca
## scriptul e @tool: in editor autoload-ul nu exista, iar 1 (normal) e exact
## ce trebuie sa vada editorul. 0 = economic: fara umbre dinamice, fara glow.
static var gfx_tier: int = 1
## PROFILUL IEFTIN DE UMBRA al telefonului (GameState.apply_gfx_tier, 26 oct
## 2026, vezi GameState.SHADOW_DISTANCE_MOBILE): plafon peste `shadow_distance`
## al temei (0 = fara plafon) si o singura cascada in loc de doua. Statice din
## acelasi motiv ca gfx_tier; implicitele sunt „tema decide", deci editorul
## si desktopul nu se schimba.
static var shadow_distance_cap: float = 0.0
static var shadow_single_split: bool = false

## Bloom subtil (style_bible §8). Singurul efect fullscreen din joc — un lant de
## downsample pe cadru, deci cel mai scump item de fill rate pe care il rulam.
## Acelasi contract ca theme_shadows: daca device-ul nu tine 60fps, asta e a
## doua setare de stins (dupa umbre).
var theme_glow: bool = true

## Farurile masinilor (CarLights): 0 = stinse (zi), 1 = aprinse toata cursa
## (noapte), negativ = urmeaza `DuskCycle.lamps_value` (apus). Cheia de tema
## `"headlights"`. Stopurile merg pe orice pista, indiferent de ea.
var theme_headlights: float = 0.0

## Pana unde arunca soarele umbre. Peste, preia ceata (depth 90->250), deci
## lipsa lor nu se vede. O singura cascada pana aici = configuratia cea mai
## ieftina care da totusi contact real cu solul.
##
## 90 -> 110 (august 2026, upgrade-ul grafic): la 90, falezele dintre 90 si
## ~110 m — exact banda in care chase cam-ul le vede cel mai des — nu aruncau
## nimic si pareau lipite pe fundal, iar ceata abia incepe acolo (~20% la
## 110 m). Rezolutia pe metru scade cu ~18%; shadow_blur-ul de mai jos o
## acopera. (Pana in sep 2026 scria aici ca a doua cascada "ar dubla draw
## call-urile de umbra ale intregii scene" — masurat, nu: vezi
## `shadow_splits` in _build_environment.)
const SHADOW_DISTANCE: float = 110.0

## Rotatia soarelui (elevatie 42°, azimut 315° — style_bible §5). Constanta,
## nu inline: o citesc si lumina din _build_environment, si glint-ul apei din
## _water_material — scanteierea trebuie sa cada din acelasi soare.
## `shadow_normal_bias` la soarele standard de 42 de grade. Gasit prin iterare
## pe falezele de canion; nu se citeste direct nicaieri, ci prin
## `_shadow_normal_bias_for_sun()`, care il reface pentru alte elevatii.
const SHADOW_NORMAL_BIAS_REF: float = 1.6

const SUN_ROTATION_DEG: Vector3 = Vector3(-42, 135, 0)


## Unghiul soarelui, cu abaterea pistei daca exista (theme "sun_rotation_deg").
## Citit si de lumina, si de scanteierea apei — o singura sursa de adevar.
func _sun_rotation_deg() -> Vector3:
	var v: Variant = theme_flag("sun_rotation_deg", SUN_ROTATION_DEG)
	return v if v is Vector3 else SUN_ROTATION_DEG

## `shadow_normal_bias` potrivit cu inaltimea soarelui — DOAR pentru temele care
## cer explicit derivarea (`shadow_bias_from_sun: true`).
##
## `normal_bias` impinge punctul de esantionare pe NORMALA suprafetei inainte de
## proiectie — asa se scapa de shadow acne pe fete inclinate. Pe teren aproape
## orizontal insa, cat din impingerea aia ajunge decalaj LATERAL al umbrei
## creste cu 1/sin(elevatie): la soare razant, aceeasi valoare care la amiaza
## tinea umbra lipita o dezlipeste de obiect.
##
## Referinta e soarele standard al repo-ului (42 grade, style_bible §5), unde
## 1.6 e valoarea gasita prin iterare. Formula pastreaza acelasi DECALAJ, nu
## aceeasi cifra:
##
##   bias(e) = 1.6 * sin(e) / sin(42)
##
## DE CE NU E PORNITA PESTE TOT, desi matematica e la fel de valabila si acolo:
## fiindca ar schimba trei piste care arata bine acum (Okinawa 33 -> 1.302,
## Baikal 24 -> 0.973, Stromboli 46 -> 1.720), iar corectitudinea unei umbre se
## judeca pe captura, nu pe formula. Cine vrea sa le porneasca si pe alea pune
## cheia in tema si compara doua capturi --driver, ca de obicei. Aici e pornita
## doar pe Cappadocia, unde 1.6 dezlipea vizibil umbra (1.14 m decalaj lateral).
##
## Podeaua de 0.35 exista fiindca `normal_bias` are si treaba lui de baza (acne
## pe falezele inclinate), iar sub atat reapare pe peretii de canion.
func _shadow_normal_bias_for_sun() -> float:
	var elev := absf(_sun_rotation_deg().x)
	var ref := absf(SUN_ROTATION_DEG.x)
	var s := sin(deg_to_rad(clampf(elev, 1.0, 89.0)))
	var s_ref := sin(deg_to_rad(clampf(ref, 1.0, 89.0)))
	return maxf(SHADOW_NORMAL_BIAS_REF * s / s_ref, 0.35)

## Layer-ul 8 = "geometrie care n-are voie sa stea intre camera si masina".
##
## Camera face raycast DOAR pe layer-ul asta. Pe layer-ul implicit (unde stau
## toate) ar lovi popice, mingea de plaja si celelalte masini, si fiecare
## depasire ar smuci cadrul cu cativa metri — mai rau decat clipping-ul pe care
## incearca sa-l evite. Se pune pe faleze si pe sol, atat.
const CAMERA_BLOCKER_LAYER: int = 1 << 7
var theme_sun_energy: float = 1.25

## Tema curenta ca DATE, nu ca sir de caractere. Vezi _THEMES.
var _theme: Dictionary = {}

## Toate temele, intr-un singur loc.
##
## Pana la Okinawa, tema era un `if theme == "desert" / else` in apply_theme si
## inca OPT intrebari `theme_decor == "desert"` imprastiate prin cod (ambient,
## ceata, siluete de orizont, pereti, hazard tematic, praf pe umeri, faleze,
## decor). A treia tema ar fi insemnat noua conditii triple, fiecare cu sansa
## ei de a fi uitata — si exact asa apar temele "aproape gata", care arata bine
## intr-un loc si ca desertul in altul.
##
## Acum tema e un dictionar de date, iar codul intreaba flag-uri. Ca sa adaugi
## o tema noua scrii o intrare aici si nimic altundeva; ca sa vezi ce face o
## tema, citesti o singura intrare in loc sa cauti noua `if`-uri.
##
## Nu e `const` fiindca valorile vin din Palette (apel de functie). E incarcat
## o data si partajat.
##
## Cheia `gate_model` (optionala) da poarta de start a temei — calea unui GLB,
## sau "none" pentru nicio poarta. Lipsa ei = [constant DEFAULT_GATE_MODEL].
## O pista anume o suprascrie cu [member gate_model].
static var _themes_cache: Dictionary

static func themes() -> Dictionary:
	if not _themes_cache.is_empty():
		return _themes_cache
	_themes_cache = {
		"desert": {
			# Rampele de saritura (issue #610): Dunele: piatra rosie a canionului, cu buza de tabla ruginita din minele ei.
			"ramp_style": {"body": "rock", "lip": "rust_metal"},
			# DUNELE = banc de test: contactul ramane pe vechiul disc MUL (octogon
			# inchis), bit-identic. Restul temelor au `prop_contact_soft` implicit
			# (vezi `_build_prop_contact`).
			"prop_contact_soft": false,
			# sand_mid din paleta (style_bible §1). Era #EDC177, mai deschis decat
			# spec-ul; cu textura peste, valoarea aia impingea canalul rosu in
			# saturatie si stergea granulatia.
			"ground_tint": Palette.color(Palette.SAND_MID),
			"sky_top": Color(0.25, 0.52, 0.92), # albastru adanc, contrast cu nisipul
			"sky_horizon": Color(1.0, 0.86, 0.6),
			"fog": Color(0.98, 0.87, 0.68),
			"fog_aerial": 0.35,
			"hill_color": Color(0.88, 0.62, 0.36),
			"sun_color": Color(1.0, 0.92, 0.78),
			# Calibrate prin masurare (vezi theme_exposure): la valorile vechi
			# (soare 1.25, expunere 1.0) nisipul iesea #FCDB99 in loc de #D8A86A —
			# supraexpus, si granulatia de suprafata disparea in saturatie.
			#
			# Recalibrat de TREI ori. Intai stratul de detaliu (se inmulteste peste
			# albedo, medie 0.89) si coborarea soarelui la 42° au dus nisipul la
			# #BD955E si au cerut 0.75 -> 1.42. Apoi paleta adanca (sand_mid
			# #D8A86A -> #D4994D) a cerut 1.42 -> 1.30: cu vechea expunere,
			# tonemapper-ul FILMIC impingea nisipul in zona de rolloff si ii SPALA
			# saturatia — cadrul masura 0.53 desi paleta primise +25%. Masurat la
			# 1.30: eroare -8/+5/+11 pe canale, sub pragul de 12.
			#
			# Daca schimbi detaliul, unghiul soarelui SAU paleta, REIA masuratoarea:
			#   godot --path . res://tools/Snapshot.tscn -- --track=0 --frac=0.2 --size=40
			# si compara nisipul insorit (coltul liber al imaginii) cu
			# Palette.HEX[Palette.SAND_MID].
			"sun_energy": 0.8,
			"exposure": 1.30,
			# Ambient din CULOARE, nu din cer — vezi _build_environment.
			"ambient_color": Color.html("E2B77A"),
			"ambient_energy": 0.22,
			"fog_depth": true, # 90 -> 250 m, style_bible §6
			"horizon_model": "res://assets/models/rocks/butte.glb",
			"walls": false,   # rolul lor il preiau falezele de canion
			"cliffs": true,
			"decor": "bands",
			"props": "desert",
			"hazard_model": "res://assets/models/rocks/boulder_roller.glb",
			# Bolovanul e din aceeasi roca cu falezele — aceeasi clasa de
			# textura, doar proiectata in spatiul obiectului (vezi
			# SlidingHazard.model_tri_class).
			"hazard_class": "rock",
			# Bolovanul care se rostogoleste de pe faleza e din aceeasi roca cu
			# ea (#242). Steag separat de `hazard_class` fiindca sunt doua
			# obiecte diferite: bariera mobila poate fi orice (o barca, o
			# testoasa), bolovanul e mereu piatra locului.
			#
			# Declarat explicit aici fiindca desertul n-are `rock_class` — pe
			# temele care au (alpinul, cu sisturile lui), acela e implicitul si
			# steagul asta nu mai trebuie scris.
			"rockfall_class": "rock",
			# Deflectorul: bolovani desprinsi din faleza, cazuti de-a curmezisul
			# drumului (#244) — in locul lamei albe cu dungi, care pe o pista de
			# canion se citea ca mobilier de santier.
			"deflector_model": "res://assets/models/rocks/rock_large.glb",
			"deflector_node": "Rock_Large",
			"deflector_scale": 1.15,
			# Morisca devine MOARA DE VANT (#245): pe un drum de desert cu ferma
			# si moara la orizont, o morisca de balci nu avea ce cauta. Turnul e
			# cladirea reala din kit, langa drum; peste sosea trec aripile.
			"carousel_model": "res://assets/models/buildings/windmill.glb",
			"carousel_scale": 1.0,
			# Aceleasi clase ca moara decorativa din `_LANDMARKS` (id 2): moara
			# are lemn SI metal, deci nu poate lua o clasa pe tot subarborele.
			# `Mill_Trim` ramane pe atlas — vana albastra e singurul accent de
			# culoare al morii.
			"carousel_classes": {"Mill_Wood": "wood", "Mill_Metal": "rust_metal",
				"Blades": "rust_metal"},
			"dust_color": Palette.color(Palette.SAND_SHADOW),
			"water": false,
		},
		"serengeti": {
			# Rampele de saritura (issue #610): Serengeti: lespede de granit de kopje, cu buza de argila de termitiera.
			"ramp_style": {"body": "granite", "lip": "termite_clay"},
			# SAVANA SUB CER DE FURTUNA (docs/track_briefs/serengeti.md §4).
			# Prima trecere: doar lumina, cerul, solul si apa; kitul de
			# savana si clasele de textura vin cu POI-urile. `decor` e stins
			# ca la Cappadocia — decorul se pune de mana, pe POI.
			# (Istoric: `props` a fost o vreme "desert" cu nota „acacii/kopje-uri
			# nu exista inca". Nota NU mai e valabila din PR #376 — kitul de
			# savana exista si `props` e "serengeti" mai jos. Comentariul
			# invechit a costat o runda de critica: un critic l-a citit ca pe
			# cod viu si a raportat cactusi generati procedural, desi cu
			# `decor: "none"` TrackDecor nici nu ruleaza pe pista asta.)
			#
			# Iarba aurie: DRY_VEGETATION (#AF9F4E) e ocru-oliv, nu nisip —
			# exact registrul „auriu de iarba uscata" din brief, si diferit
			# de SAND_MID-ul Dunelor. Verdele de altitudine (buza, crater)
			# vine mai tarziu, ca banda de teren peste o cota (rock_band_tint
			# ca la Cappadocia), nu ca alt slot.
			# POI B (runda 1), masurat pe captura --gamecam la 0.06 fata de
			# referinta: iarba iesea (205,178,91) sat 0.56 pe DRY_VEGETATION
			# curat, referinta are (185,148,42) sat 0.77 — mai saturata si
			# putin mai inchisa. Tenta scade albastrul (raportul iesire/tenta
			# masurat ~1.15 pe toate canalele), nu schimba nuanta (44-46).
			"ground_tint": Color.html("A88E34"),
			# Cerul de furtuna: violet-gri inchis sus, o banda calda jos
			# (soarele sub nori). E cel mai ieftin element de identitate de
			# pe pista: cu +5 grade peste orizontala, cerul e banda de sus a
			# ecranului pe orice dreapta (brief §2.0).
			# POI B: referinta are nori (72,72,94) sus si o BANDA CALDA
			# (243,189,127) chiar deasupra orizontului — soarele sub nori.
			# Cu fog_sky_affect 0.08 cerul se vede cu culorile lui, deci banda
			# vine din sky_horizon, nu din ceata (care ramane gri-violet, ca
			# sa nu adauge saturatie pe teren la distanta).
			# POI B runda 1b, masurat: cu D9A878 banda de cer iesea (224,185,144)
			# piersica pe 12 % din cadru; referinta are cerul (124,108,111)
			# violet-gri de furtuna aproape peste tot, banda calda e o dunga la
			# colt. Orizontul vine in familia cetii, doar putin mai cald.
			"sky_top": Color.html("1C1C2A"),
			"sky_horizon": Color.html("645458"),
			"sky_cover_alpha": 0.0,
			# BANDA DE ORIZONT (nov 2026, reteta Ha Long / Monument Valley): campia
			# fara sfarsit cu acacii-umbrela razlete, kopje-uri MARI de granit la
			# 0,6-0,8 km pe directiile camerei, podisul craterelor si un vulcan mic
			# la E, perdele de ploaie sub furtuna — randata in Blender din
			# tools/blender/build_serengeti_sky_band.py si lipita pe cer de
			# `_sky_band_material`. HAZE-ul randarii = `sky_horizon` de mai sus,
			# deci departarea intra in violet-griul furtunii fara margine.
			# Podeaua benzii NU e o culoare de pictor: e albedo-ul ierbii luminat de
			# acelasi soare (custom_sun_rotation_deg al pistei, busola 200) plus cei
			# 20% de ceata pe care ii are terenul jocului la FAR_PLANE (`fog_max`),
			# deci terenul real de la 380 m intra in banda fara dunga. `below` =
			# ultimul rand al benzii.
			"sky_band": {
				"texture": "res://assets/textures/sky/serengeti_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("99944E"),
			},
			# Ceata de adancime acopera TOT cerul cand `fog_sky_affect` sta pe
			# implicitul 1.0 (cerul e la adancime infinita): masurat pe captura
			# --gamecam la 0.08, banda de cer iesea (218,204,168) — culoarea
			# cetii, nu a cerului — oricat de inchise erau sky_top/sky_horizon.
			# Cu 0.08 cerul de furtuna se vede (banda de sus masurata
			# violet-gri, nu crem), iar ceata calda ramane pe teren si lasa
			# doar banda calda de la orizont (brief §4).
			# Cu banda (nov 2026): 0. Ceata nu are voie sa treaca peste banda (pata
			# uniforma, lectia Ha Long); cu `fog_max` 0,20 diferenta fata de 0,08 pe
			# cerul gol e oricum sub 2% — cerul de furtuna ramane cel reglat la POI B.
			"fog_sky_affect": 0.0,
			# Ceata IN FAMILIA CERULUI, nu a solului. Masurat pe --gamecam la
			# 0.08 (runda 2, fog gri-cald 0.66/0.63/0.58): cerul propriu-zis e
			# doar banda de 3-6% de sus (relieful craterului urca pana la
			# 0.06 din cadru), iar tot ce e sub ea, pana la iarba, e teren
			# inghitit de ceata la 250-300 m -> (222,205,156), crem luminos =
			# zi insorita. Ce vede jucatorul ca „cer" e de fapt ceata, deci
			# ceata trebuie sa fie violet-gri ca cerul de furtuna. Saturatia
			# ramane SUB cea a ierbii (memoria `ceata-in-familia-solului` e
			# despre saturatie: ceata nu are voie sa ADAUGE saturatie cu
			# distanta), doar nuanta trece in familia cerului.
			# INTEGRARE: B a masurat ceata de la nivelul campiei (orizont
			# inchis), E de pe buza craterului (bolul inaintea cetii). Pastrata
			# masuratoarea lui E — e cea mai recenta si singura facuta pe un
			# cadru unde ceata chiar acopera subiectul (malul opus la 200-400 m).
			# INTEGRARE RUNDA 3 — CEATA AVEA CULOAREA CERULUI, NU A PAMANTULUI.
			# Criticul de ansamblu: jumatatea de sus a cadrului era o panza
			# lavanda-gri mai DESCHISA si mai RECE decat solul apropiat, cu o
			# muchie orizontala neta pe la mijloc; geometria era pe ecran, doar
			# vopsita in culoarea cerului. Masurat pe cadrul de ansamblu
			# (--eye=170,95,255 --look=-10,0,40), pe benzi de inaltime:
			#   285 din 720 de randuri (39,6%) se clasificau drept CER;
			#   benzile 0.0-0.1 si 0.3-0.4 nu aveau NICIUN rand de teren —
			#   erau mancate in intregime. Referinta: 22 din 1086 (2,0%).
			# Cauza e directa: la 250+ m ceata e completa, deci tot ce e departe
			# converge la CULOAREA ei — iar (0.46,0.43,0.50) e H=266 S=0.14
			# V=0.50, adica exact opusul solului pe roata de culoare (H=47) si
			# mai deschis decat iarba luminata de langa el.
			#
			# Directia ceruta de critic (gradient pe INALTIME, fog_height /
			# fog_height_density) a fost incercata prima si e MOARTA in
			# FOG_MODE_DEPTH: Godot ignora acolo cheile de inaltime. A/B
			# bit-identic cu baza la -0.06 si chiar la +2.0 (valoare absurda) —
			# aceleasi 285 de randuri, aceeasi saturatie pe benzi. Nota e in
			# _build_environment, ca sa nu se mai reincerce.
			#
			# Ce a mers: ceata trece in FAMILIA SOLULUI (memoria
			# `ceata-in-familia-solului`) si incepe mai tarziu, cu o curba mai
			# stransa, ca banda de cer sa ramana a cerului. Masurat, benzile
			# 0.3-0.5 (departarea): H 336 -> 41, S 0.30 -> 0.37; benzile de sus
			# isi tin violetul (0.0-0.1 la H=338).
			# Garda pe axa care se putea plati — cerul de furtuna — nu mai e
			# numaratoarea de randuri (devine oarba cand ceata e calda), ci
			# procentul de pixeli violet din banda de sus a cadrului DE JOC
			# (scratchpad/skyband.py): 31,3% la H=49,6, fata de 31,2% la H=45,8
			# in referinta. Pe cadrul liber de ansamblu banda de sus e teren
			# departat, nu cer, si acolo referinta e la fel de calda ca noi.
			# Respins ca prea departe: fog_curve 2.2 (cerul iese 97,9% violet,
			# dar departarea recade la S 0.25 — ceata ajunge prea tarziu).
			#
			# ATENTIE la unealta de masura (memoria
			# `caseta-de-masura-exclude-defectul`): `scratchpad/sat_depth.py`
			# isi ALEGE singur randurile de "teren", deci pe starea veche
			# masura pe 435 de randuri (excludea 285 ca fiind cer) si pe cea
			# noua pe toate 720 — cifra lui scade 50% -> 36% desi imaginea s-a
			# imbunatatit. Pe o fereastra FIXA de randuri, identica intre
			# stari (y 0.35..0.95, `scratchpad/sat_fix.py`), pastrarea de
			# saturatie cu adancimea urca 29% -> 70%, cu referinta la 58% si
			# cu saturatia de prim-plan neschimbata (0.527 in ambele stari).
			"fog": Color(0.58, 0.51, 0.38),
			# Cu banda (nov 2026) culoarea cetii, `fog_aerial` si profilul ei raman cum
			# le-au hotarat rundele de mai sus/jos: NU se trec pe reteta de uscat a
			# Monument Valley (fog = below, aerial 0,3, fog_max 0,85). Aici ceata e
			# aproape stinsa (`fog_max` 0,20), deci nu ea face imbinarea cu banda, ci
			# podeaua benzii, randata ca iarba jocului luminata + 20% din culoarea asta.
			# Masurat pe buza (--gamecam 0.42, unde podeaua benzii se vede sub orizont):
			# terenul real (210-214, 200-213, 94-106), banda (204-214, 199-205, 92-96).
			"fog_aerial": 0.20,
			# Malul opus al craterului. Nu e "dealul de fundal" al altor teme:
			# de pe buza, movilele de orizont (`_build_horizon_fallback`, 240-480 m)
			# sunt EXACT banda de deasupra lacului, 30% din cadrul hero
			# (ProbeMasca la frac 0.40). La (0.62,0.56,0.40) sub soare 1.70 ieseau
			# crem luminos si bolul nu se inchidea: profilul de valoare pe partea
			# craterului era plat (V 0.66-0.68 pe randurile 0.20-0.35, apoi 0.52
			# pe podeaua de crusta), adica INVERS fata de referinta, care cade la
			# 0.31-0.49 pe mal si urca la 0.89 pe crusta. Verde-gri inchis: malul
			# devine treapta intunecata sub linia cerului.
			# (Din nov 2026 movilele sunt scoase — vezi `horizon_model` mai jos; cheia
			# ramane, ca sa nu se mosteneasca alt deal daca cineva le reporneste.)
			"hill_color": Color(0.24, 0.25, 0.22),
			# Soare cald, jos (~35 grade), PUTERNIC fata de ambient: raportul
			# soare/ambient >= 3,5 (memoria `geometria-fara-lumina-e-invizibila`)
			# — cerul intunecat tenteaza la ambient mare, si atunci savana
			# iese plata. Azimutul se masoara pe traseul real (brief §4) si
			# se pune pe scena (custom_sun_rotation_deg), nu aici.
			"sun_color": Color(1.0, 0.90, 0.72),
			"sun_energy": 1.95,
			"exposure": 1.10,
			"sun_rotation_deg": Vector3(-35, 135, 0),
			# INTEGRARE — AMBIENTUL, a treia oara. Trei bucati au propus:
			# G (A8968E, 0.16), B (B9A88C, 0.50), H (C9A98A, 0.40). Toate trei
			# vor ambientul in familia solului cald; difera energia. Se
			# pastreaza H, si nu fiindca e ultima: e singura care masoara
			# RAPORTUL lumina/umbra fata de bara de referinta (0.15 la noi
			# fata de 0.33 in bara) in loc sa se uite doar la raportul
			# soare/ambient, si singura care verifica lipsa regresiei pe
			# celelalte zone, la patru fractii (0.075, 0.144, 0.40, 0.60).
			# Argumentul lui B — ca pragul de 3.5 trebuie tinut — ramane
			# satisfacut: 1.70 / 0.40 = 4.25.
			# RUNDA 5 POI H — ambientul CALD si raportul soare/ambient adus la
			# nivelul dioramei de referinta, masurat, nu ales.
			#
			# Pana aici: sun 1.70 / ambient 0.22 = raport 7,7, cu ambient
			# gri-violet rece (#8E8598). Comentariul de deasupra invoca regula
			# „soare/ambient >= 3,5" din memoria `geometria-fara-lumina-e-
			# invizibila`, dar aia e un PRAG DE JOS (sub el geometria se
			# aplatizeaza), nu o tinta — si 7,7 e mai mult decat dublul lui.
			# Consecinta, masurata pe cadrul de la volan din POI H: pixelii de
			# sol din umbra cad la V10=0.11 fata de V10=0.30 in bara, adica
			# raport lumina/umbra 0.15 fata de 0.33. Umbra unei coroane de
			# acacia nu se citea ca umbra, ci ca o gaura neagra peste jumatate
			# din carosabil — 30 % din cadru era pixel prea intunecat ca sa mai
			# apartina vreunei clase de culoare (laterit, iarba sau roca).
			#
			# Ambientul urca la 0.40 si trece pe cald (#C9A98A, culoarea de
			# bounce de pe sol din style_bible §5, ca in restul temelor de
			# desert): raportul devine 4,25 — peste pragul de 3,5, deci
			# modelarea se pastreaza — si umbrele ies calde si TRANSPARENTE,
			# cu textura drumului vizibila prin ele (memoria
			# `umbra-moale-se-citeste-textura`).
			#
			# Verificat sa nu fie regresie in alta parte, fiindca tema e
			# comuna celor 8 zone: raportul lumina/umbra masurat la fractiile
			# 0.075 (turma), 0.144 (vadul), 0.40 si 0.60 sta la 0.32-0.75, deci
			# nicaieri umbre infundate si nicaieri spalare.
			"ambient_color": Color.html("C9A98A"),
			# W6A — ridicat 0.40 -> 0.55: geometria umbrita cadea spre V<0.20
			# (2.664 pixeli masurati pe caseta peretelui la frac 0.40, tinta
			# <2.000), desi tenta lor era deja sanatoasa (S=0.607, nu era
			# desaturare — fixul de ceata in familia pamantului rezolvase deja
			# partea de "other"). La 0.50 cifra scade doar la 2.101 (inca
			# peste prag); 0.55 e plafonul dat de raportul soare/ambient >=
			# 3,5 (memoria geometria-fara-lumina-e-invizibila): 1.95/0.55 =
			# 3,55. Nu se atinge sun_energy.
			"ambient_energy": 0.55,
			"shadows": true,
			# Umbra nu e neagra: 0.72 lasa 28% din lumina soarelui sa treaca
			# prin ea. Masurat pe carosabilul din POI D (padurea de ceata):
			# raportul umbra/soare urca de la 0.24 spre 0.46, care e cifra
			# masurata pe bara de referinta. Zonele INSORITE raman
			# neschimbate, deci contrastul savanei (POI A/B) nu se spala —
			# ceea ce ridicarea ambientului ar fi facut.
			"shadow_opacity": 0.62,
			"shadow_distance": 130.0,
			"shadow_blur": 1.0,
			"fog_depth": true,
			# CEATA — dezacord masurat intre doua bucati, rezolvat la integrare.
			# B (POI B, de la nivelul campiei): la 60/260 banda de orizont
			# iesea (177,152,156), mai deschisa decat cerul de furtuna de
			# deasupra ei; a cerut 90/290 ca orizontul sa se inchida.
			# E (POI E, de pe buza craterului): cu inceputul la 60-90 m, tot
			# ce trecea de buza (malul opus e la 200-400 m de ochi) era deja
			# 40-90% ceata — masurat pe cadrul hero, banda de deasupra lacului
			# iesea rgb(122,108,114) H=336 S=0.11, adica FIX culoarea cetii si
			# mai DESCHISA decat campia (V 0.48 fata de 0.34), cand referinta
			# are acolo un mal cald si mai INTUNECAT (V 0.40 fata de 0.49).
			# Se pastreaza masuratoarea lui E: e singura facuta pe un cadru in
			# care ceata acopera chiar subiectul POI-ului, iar gimmickul
			# craterului (bolul vazut de pe buza) nu exista fara ea.
			# fog_end e 370, nu 380: la fix FAR_PLANE (380) niciun obiect nu
			# ajunge vreodata la ceata completa, deci geometria dispare sec la
			# planul de taiere in loc sa se topeasca (memoria
			# `efecte-de-fundal-cote-legate`). 370 lasa 10 m de topire.
			# INTEGRARE RUNDA 2 — CEATA DESATURA DEPARTAREA.
			# Criticul de ansamblu a masurat pe cadrul de ansamblu: saturatia
			# din prim-plan e IDENTICA cu referinta (0.54 fata de 0.62, paleta
			# e corecta), dar la distanta pastram doar 33% din ea, unde
			# referinta pastreaza 67% — campia aurie, turmele de fundal si
			# lacul de soda deveneau o pata violet-laptoasa uniforma.
			# A/B pe acelasi cadru liber (--eye=170,95,255 --look=-10,0,40),
			# capturi bit-identice la reluare, deci ordonarea e reala:
			#   fog_begin 190 / curve 1.0 (starea de pana acum) .... 33%
			#   fog_end   370 -> 378 ............................... 33%  (mort)
			#   fog       tras spre iarba uscata (S 0.27 / 0.35) .... 37% / 38%
			#   fog_begin 260 ...................................... 44%
			#   fog_begin 260 + curve 1.4 .......................... 50%  <-
			# Doua lucruri masurate contrazic directia propusa de critic.
			# (a) `fog_end` NU e o parghie: la distantele din cadru ceata e
			# deja aproape completa mult inaintea lui 370, deci a-l impinge
			# spre FAR_PLANE nu schimba nimic (33% inainte, 33% dupa).
			# (b) Ridicarea saturatiei CULORII de ceata plateste pe axa
			# gresita (memoria `tinta-pe-o-axa-se-atinge-pe-axa-aia`): aduce
			# doar +4 puncte, si o data cu ele inghite cerul de furtuna —
			# randurile clasificate ca teren sar de la 411 la 720, adica
			# ceata calda a mancat toata banda de cer pe care POI B si POI E
			# au reglat-o. Culoarea cetii ramane deci NESCHIMBATA.
			# Ce a mers e distanta la care incepe ceata, nu culoarea ei:
			# aerul ramane limpede pana la 260 m si se ingroasa spre final
			# (curve 1.4, implicitul), in loc sa se aseze liniar de la 190 m
			# peste tot ce e mai departe de buza craterului.
			"fog_begin": 300.0,
			"fog_end": 370.0,
			"fog_curve": 1.8,
			# CAT DE OPACA ajunge ceata, nu de unde incepe. Criticul de
			# ansamblu (runda 3) a cerut un STRAT DE SILUETE departate:
			# campia de dincolo de 150 m masura 1.29 energie de muchii fata
			# de 9.07 in referinta, deci "adauga turme mici, movile si acacii
			# pana la linia cerului". Masuratoarea de atribuire spune altceva.
			# A/B pe acelasi cadru de ansamblu, cu ceata STINSA (--no-fog, o
			# optiune de diagnostic adaugata la snapshot pentru asta):
			#   ceata pornita (300/370/1.8) ... banda departata  2.99
			#   ceata stinsa .................. banda departata 10.01
			# Geometria era DEJA acolo — 3344 de prop-uri dincolo de 150 m —
			# si cu aerul limpede banda departata trece PESTE referinta.
			# Nu lipsea decorul, ceata il stergea: prescriptia criticului ar
			# fi platit pe axa gresita (memoria `tinta-pe-o-axa-se-atinge-pe-
			# axa-aia`) si ar fi adaugat obiecte peste unele deja invizibile.
			# Parghia corecta nu e nici distanta (POI E a reglat-o pe crater
			# si o pierdem daca o mutam), ci OPACITATEA maxima. Masurat:
			#   fog_max 1.0 (starea r3) ... muchii 2.99  pastrare saturatie 69%
			#   fog_max 0.55 .............. muchii 5.41  pastrare 76%
			#   fog_max 0.40 .............. muchii 6.36  pastrare 78%
			#   fog_max 0.30 .............. muchii 7.07  pastrare 80%
			#   fog_max 0.20 .............. muchii 7.86  pastrare 82%  <-
			#   (ceata stinsa) ............ muchii 10.01 pastrare 89%
			#   referinta ................. muchii  9.07 pastrare 82%
			# 0.20 nimereste EXACT pastrarea de saturatie a referintei (82%,
			# castigul rundei 2 nu se plateste — creste pe amandoua axele) si
			# duce muchiile de la 2.99 la 7.86, cu prim-planul neatins la
			# 8.50 (referinta 7.77). Profilul de distanta 300/370/1.8 ramane
			# neschimbat, deci bolul craterului vazut de pe buza (POI E) isi
			# pastreaza perspectiva aeriana — verificat pe cadrul de joc la
			# 0.40: malul opus se citeste, nu mai e o panza crem.
			"fog_max": 0.20,
			# FUNDALUL: din nov 2026 il da banda de orizont (`sky_band`). Movilele de
			# rezerva (`_build_horizon_fallback`: 12 sfere turtite verde-gri la 240-480 m,
			# `hill_color` de mai sus) stateau, cu banda, ca niste pete inchise PLUTIND
			# peste campia pictata — A/B pe buza la 0.38/0.40/0.46/0.50: rolul lor de
			# „treapta intunecata sub linia cerului" il face acum banda (orizontul de
			# furtuna si kopje-urile), iar malul opus al craterului e terenul real.
			# Scoase cu `horizon_rings` gol, NU cu `horizon_model` gol (modelul gol
			# porneste chiar movilele): din butte.glb fara inele nu se construieste nimic.
			"horizon_model": "res://assets/models/rocks/butte.glb",
			"horizon_picks": [],
			"horizon_rings": [],
			"horizon_class": "",
			"walls": false,
			"kerbs": false,
			"cliffs": false,
			"decor": "none",
			# Numele CORECT al kitului (assets/models/serengeti/, PR #376), ca
			# la Cappadocia: cu `decor: "none"` cheia nu ajunge in TrackDecor
			# (build() se opreste inainte s-o citeasca), deci nu exista un set
			# "serengeti" de inregistrat acolo — decorul se pune de mana, pe
			# POI, sub DecorManual. Dar cheia NU e doar o eticheta: cat era
			# "desert", `_build_fences` punea gardul de ranch texan pe toata
			# pista (masurat cu probe_decor: 69 de bucati de `wooden_fence`).
			"props": "serengeti",
			# IARBA DENSA pe marginea drumului (TrackGrass). Masurat pe
			# captura --gamecam la 0.97 fata de ref_A.png: solul nostru era
			# nisip PLAT (o singura nuanta pe toata adancimea), iar referinta
			# are iarba fir cu fir pana la buza lateritului. Un singur
			# material partajat, fara coliziune si fara umbre — cheia costa
			# zero draw call-uri noi pe pista (probe_decor, materiale 15).
			"dense_grass": true,
			# DEGAJARE IN JURUL PROP-URILOR asezate pe sol (rover, cort, foc,
			# boma — vezi Track.GRASS_CLEAR_MODELS): fara ea iarba deasa
			# creste PRIN orice piesa din DecorManual, nu doar prin rover-ele
			# de la POI A — `TrackGrass.build()` nu stia deloc de decor
			# inainte de asta, taia doar in jurul benzilor secundare.
			# Implicit false: pistele fara steagul asta (13 din 14) raman
			# identice, cu zero cost de calcul in plus.
			"dense_grass_prop_clear": true,
			# Varful firului, cerut EXPLICIT: derivarea implicita a
			# TrackGrass e de pajiste alpina (verde x1.18, albastru /2) si pe
			# ocru dadea lime acid. Savana e pai auriu — masurat pe captura.
			# Masurat pe A_r2_c2.png, caseta 800..1250 x 430..700, cei mai
			# luminosi 8% din pixeli (= firele): (253,230,148) V=0.99, adica
			# ARSE — pe fundalul de sol V=0.65 citeau a oase/aschii albe, nu a
			# iarba. Vertex color-ul intra in ALBEDO si mai primeste o data
			# soarele cald plus saturatia din post, deci varful trebuie sa
			# plece MAI INCHIS decat solul, nu mai deschis. Referinta
			# (ref_A.png) are exact asta: smocuri oliv-inchise ca ACCENTE pe
			# un covor auriu deschis, nu tepi mai luminosi decat pamantul.
			"dense_grass_tip": Color.html("8A7C40"),
			# PROFIL DE COVOR (TrackGrass.carpet). Implicitul TrackGrass e
			# croit pentru pajistea alpina: fire de 40-70 cm, rare, cu baza
			# bruna (0.45/0.42/0.38 din varf). Masurat pe A_r2_before.png,
			# caseta 0..340 x 430..720 (campul dintre banda si turma):
			# 35.5% din pixeli sub V=0.42 — adica baza firelor, NU umbra
			# aruncata (`cast_shadow` era deja OFF pe MultiMesh). De la
			# inaltimea chase cam-ului asta citea a miriste de tepi pe nisip,
			# nu a covor. Cheia scurteaza firul sub 0,5 m, indeasa smocul
			# (20 de fire pe raza 0,34), ridica baza aproape la culoarea
			# varfului si largeste banda la 13 m, ca solul gol sa nu inceapa
			# la 7 m de asfalt. Tinta criticului: umbra de lama sub 12%.
			"dense_grass_carpet": true,
			# PODEAUA DE SAVANA (vezi savanna_grass_w in _build_terrain).
			# Greutatea trimite shader-ul de teren pe perechea de texturi de
			# IARBA in loc de cea de nisip: granulatie de fire, nu pete de
			# dune. Tenta ridica si lumineaza paiul, ca solul dintre fire sa
			# fie la acelasi hue cu varful firului (cerinta criticului).
			"savanna_grass_w": 0.85,
			"savanna_grass_tint": Color.html("C6AC63"),
			"hazard_model": "res://assets/models/rocks/boulder_roller.glb",
			# Bolovanii rostogoliti de pe serpentine (POI F) sunt GRANIT, ca
			# kopje-urile (clasa din palette.gd) — nu gresia de canion.
			"hazard_class": "granite",
			"rockfall_class": "granite",
			"dust_color": Palette.color(Palette.SAND_SHADOW),
			# DRUM DE LATERIT ROSU (brief §4: TILE_TERRACOTTA pe banda, nu
			# asfalt si nu nisipul auriu implicit #CCA86E). Pista declara
			# `custom_road_surface = "dirt"`; cheia asta ii da culoarea, ca pe
			# Cappadocia. MULT sub slotul 23 (#C4784F, saturatie 0.60):
			# tenta se imparte la SAND_MACRO_MEAN (0.85), se inmulteste cu
			# macro-ul de nisip si soarele cald mai ridica o data rosul.
			# Masurat pe captura --gamecam la 0.08 (caseta din banda):
			# B06A45 -> (201,64,3), saturatie 0.98 = lava, nu laterit;
			# 94807A -> (153,97,58), saturatie 0.62, adica exact registrul
			# slotului 23. Regleaza pe captura, nu pe hex.
			# POI B (runda 1): 94807A dadea (152,93,53) v 0.60; referinta are
			# (217,112,69) v 0.85 — laterit mai DESCHIS si mai portocaliu.
			# Raportul iesire/tenta masurat pe canale: 1.03 / 0.73 / 0.43.
			# Runda 1b: D49C9A a sarit peste tinta — (241,137,96) v 0.95 roz;
			# referinta (185,109,66) v 0.73. Raportul iesire/tenta pe canale cu
			# D49C9A: 1.14 / 0.88 / 0.62 => tinta A27C6A, rotunjita mai cald.
			# Runda 1 (POI B, masurat pe cadrul de joc la 0.06, caseta din banda
			# apropiata): AC8A86 dadea (197,116,77), referinta in aceeasi caseta
			# (221,136,83) — acelasi TON (H 20 fata de 23, S 0.61 fata de 0.62),
			# doar mai inchis cu ~11 %. Se ridica valoarea, nu nuanta: canalele
			# tentei x 221/197, 136/116, 83/77 = 1.12 / 1.17 / 1.08.
			# POI B (runda 6): tenta de mai sus fusese calibrata la lumina
			# rundei 1 (sun 1.70 / ambient 0.32). Runda 3 a urcat lumina
			# (1.95 / 0.68) si NU a remasurat drumul: masurat pe cadrul de joc
			# la 0.06, banda apropiata iesea (243,175,110) V 0.95 sat 0.55 —
			# roz spalat, cu interval tonal p90/p10 = 1.26, adica PLAT.
			# Referinta in aceeasi caseta: (196,109,67) V 0.77 sat 0.66,
			# p90/p10 = 2.62. De-aia criticul rundei 5 n-a vazut nicio umbra pe
			# carosabil: umbrele CADEAU acolo, dar suprafata era saturata in
			# alb si nu mai avea loc sa se intunece. Raport iesire/tinta pe
			# canale: 0.81 / 0.62 / 0.61 aplicat pe (192,158,144) => 9B6258.
			"dirt_road_tint": Color.html("9A7870"),
			# Lacul de soda (custom_lagoon in Track14.tscn): apa laptoasa,
			# fara mare deschisa in exteriorul buclei.
			"water": true,
			"seabed_drop": 0.0,
			"lagoon_band_in": 10.0,
			"lagoon_band_out": 6.0,
			"lagoon_inner": 1.5,
			"lagoon_rim": 8.0,
			# VADUL MARA (POI C): raul de namol, separat de lacul de soda.
			# Sea e o singura panza cu o singura culoare, dar shader-ul stie
			# doua rauri (`water_split`, mecanismul Chongqing): dreapta de
			# despartire e perpendiculara pe Z, la z = 60. La NORD de ea
			# (z > 60, adica vadul de la z = 165) curge raul B, brun; la sud
			# ramane lacul de soda laptos al flamingilor (z = -26..-110).
			# Fara asta, vadul mostenea spuma alb-verzuie a lacului si umplea
			# tot cadrul cu mint (masurat pe C_r1_stare.png).
			# Sloturile apei: NU recif tropical. Vadul e namol, iar lacul de
			# soda e tot o apa opaca, nu o laguna — deci ambele sloturi ies
			# din familia calda. RUST_METAL (#91461E) trecut prin water_desat
			# devine gri-maroniu de pamant ud (reteta Yangtze, § water_tint);
			# ASPHALT_EDGE tine adancul putin mai inchis.
			"water_shallow_slot": Palette.REEF_SHALLOW,
			"water_deep_slot": Palette.SEA_DEEP,
			# Masurat pe C_r1_apa5.png: cu desat 0.58 / dim 0.86 apa iesea
			# (189,174,151) S0.20 V0.74 — cea mai DESCHISA si cea mai
			# spalacita suprafata din cadru, langa drum S0.59 V0.64 si iarba
			# S0.61 V0.72. In referinta raul e mai INCHIS decat malurile si
			# clar brun. Tinta: S ~0.35, V ~0.45.
			"water_desat": 0.0,
			"water_mul": Color(1.0, 1.0, 1.0),
			# INTEGRARE RUNDA 2 — APA IESEA NEAGRA la POI C (vad) si POI G (lac).
			# Criticul a presupus (si eu la fel) ca apa a fost reglata de C sub
			# ambientul vechi, inainte ca H sa-l schimbe, si a cerut A/B cu
			# ambientul lui H inghetat. A/B-ul REFUTA ipoteza amandurora: cu
			# ambientul dat inapoi la starea lui C (8E8598 / 0.22) apa iese
			# IDENTICA la trei zecimale (vad H29 S0.291 V0.329, lac V0.341).
			# Identic la bit inseamna ca mecanismul nici nu e conectat
			# (memoria `sonda-masura-alt-obiect`), si asa si e — scrie mai sus,
			# in _water_material: shaderul apei e UNSHADED, deci apa nu vede
			# nici soarele, nici ambientul. `water_dim` E lumina pe care apa
			# ar fi primit-o, pusa de mana.
			# Deci cauza nu e ambientul, ci ca `water_dim` a ramas la 0.52 —
			# „jumatate din lumina", potrivit unei ape de noapte — in timp ce
			# terenul din jur e luminat de soare 1.95 plus ambient cald 0.40.
			# De-aia apa era de doua-trei ori mai intunecata decat tot ce o
			# inconjura: crusta lacului masoara V 1.00, drumul V 0.63-0.75,
			# apa V 0.33.
			# Tinta e MASURATA pe referinta, nu aleasa: vadul din diorama are
			# V 0.561. A/B pe capturile --gamecam la 0.13 (vad) si 0.77 (lac):
			#   dim 0.52 (pana acum) ... vad V 0.329  lac V 0.341
			#   dim 0.75 ............... vad V 0.494  lac V 0.514
			#   dim 0.85 ............... vad V 0.565  lac V 0.584   <- aplicat
			#   dim 0.90 ............... vad V 0.596  lac V 0.620
			# Nuanta nu se misca (H 29 -> 30), deci reglajul de noroi cald al
			# lui C din runda 3 se pastreaza intreg — se schimba doar cata
			# lumina cade pe el.
			"water_dim": 1.0,
			"water_split": 0.0,
			"water_split_dir": Vector2(0.0, 1.0),
			"water_split_offset": 60.0,
			"water_split_soft": 30.0,
			"water_split_meander": 18.0,
			"water_split_wave": 180.0,
			# Namolul: RUST_METAL (#91461E) desaturat pana in registrul de
			# pamant ud. Reteta e cea a Yangtze-ului (§ water_tint): slot cald,
			# desaturare mare, tenta aproape neutra — namolul e gri-maroniu,
			# nu ocru aprins.
			# RUNDA 2 (POI C). Criticul a cerut "apa mai inchisa"; masuratoarea
			# pe referinta spune INVERS: raul din diorama e V0.52, exact cat
			# malul de noroi (V0.52) — nu valoarea separa apa de mal, ci
			# NUANTA (rau H8-12 neutru-rece fata de mal H29 ocru cald) plus
			# dungile speculare (pete pana la V0.72). La noi apa iesise
			# V0.43 langa mal V0.40 (raport 1.08): doua suprafete in aceeasi
			# familie, deci ochiul nu vedea niciun rau. Reteta e cea a
			# Yangtze-ului (§1370-1383): albedo desaturat spre neutru, si
			# lumina se intoarce ca sclipiri, nu ca albedo plat.
			# Tinta e MASURATA pe referinta: rau S0.17 V0.52, mal S0.30 V0.52.
			# Deci nu "mai inchis decat malul" (sunt la aceeasi valoare), ci
			# mai PUTIN saturat, cu aceeasi luminozitate. desat 0.72 dadea
			# S0.03 (gri de beton, masurat pe C_r2_t2.png) — prea mult.
			# RUNDA 3 (POI C). Cu albia sapata, vadul se vede in sfarsit ca
			# rau — si atunci reglajul rundei 2 se dovedeste tras prea
			# departe: masurat pe C_r3_t5.png, apa iesea (84,84,80) H65 S0.04
			# V0.33, adica gri-verzui de beton, cand referinta are (114,96,90)
			# H15 S0.22 V0.45, noroi cald. Desaturarea de atunci corecta un
			# cadru in care apa umplea tot ecranul si era cea mai DESCHISA
			# suprafata din el; acum apa e o banda ingusta intre maluri, deci
			# problema s-a mutat exact pe dos. Se lasa in urma: desat 0.48 ->
			# 0.30 (saturatie inapoi in banda), mul spre cald (rosu peste
			# albastru) ca nuanta sa cada la H15-25, gain 1.22 -> 1.05 ca sa
			# nu urce valoarea peste maluri.
			# 12 sep 2026, verdictul dezvoltatorului dupa merge-ul v12: „apa tot
			# arata ca un murdar gri; mai bine fa-o sa arate ca o apa curata
			# albastra". Deci raul B (vadul) nu mai e namol: sloturile lagunei
			# (turcoaz peste recif, albastru la adanc), fara desaturare, fara
			# tenta calda, luciu de apa limpede (rugozitate 0.10). Lacul de
			# soda (raul A) ramane laptos.
			"water_b_shallow_slot": Palette.REEF_SHALLOW,
			"water_b_deep_slot": Palette.SEA_DEEP,
			"water_b_shore_slot": Palette.CORAL_SAND,
			"water_b_mul": Color(1.0, 1.0, 1.0),
			# v12 (sep 2026): masurat cu apa ascunsa (--hide=ChannelWater), sub
			# vad e nisip H24 S0.58 V0.74, iar apa iesea H31 S0.26 V0.60 — o
			# versiune SPALATA a malului, cu 43 m de latime peste drum si nisip.
			# Asta era „pata gri". Namolul coboara sub mal (gain 1.45 -> 1.15)
			# si isi recapata putin brun (desat 0.30 -> 0.22); referinta are
			# raul S0.22 V0.45-0.52, sub malurile lui.
			"water_b_desat": 0.0,
			"water_b_gain": 1.3,
			"water_b_glint": 1.9,
			"water_b_glint_cut": 0.60,
			# Spuma alba e ce facea lacul sa citeasca mint: toata panza de la
			# vad e sub SEA_FOAM_DEPTH (0.6 m), deci era spuma pe tot.
			"water_foam": 0.0,
			"water_foam_mix": 0.92,
			# NAMOLUL NU AVEA NICIO TEXTURA, si de-aia citea ca o pata gri
			# decupata (verdictul dezvoltatorului la volan, POI G). Tema asta
			# nu seta nici `water_ripple`, nici `water_facet` — iar
			# `facet_strength` are implicitul 0 in shader, adica sistemul de
			# fatete era pur si simplu STINS. Ce ramanea era albedo plat plus
			# glint, adica exact "linoleum" (aceeasi diagnoza ca la Yangtze,
			# vezi water_ripple 0.21 de acolo).
			#
			# ripple: masca de detaliu (detail_rock.png, deja incarcata ca
			# `ripple_tex` — zero VRAM in plus) inmulteste culoarea de baza.
			# 0.30 e peste 0.21 al Yangtze-ului fiindca namolul de vad se vede
			# de la 10-15 m, nu de la 60: granulatia are voie sa fie mai tare.
			"water_ripple": 0.18,
			# fatete: pete mari de valoare cu MUCHII, ce se vede in diorama
			# cand te uiti la apa mica. Pe namol sunt banci de mal, nu unde.
			"water_facet": 0.0,
			"water_facet_count": 7,
			"water_facet_scale": 0.38,
			"water_facet_wobble": 0.40,
			# v12, STRAT ILUMINAT (sep 2026): raul de namol citea „o pata gri"
			# de la volan (verdictul dezvoltatorului), cu tot reglajul de culoare
			# de mai sus — fiindca nu raspundea la lumina. Namolul e MAT (rugozitate
			# mare: luciu lat si moale, nu scantei), reflecta putin cer, si CURGE:
			# dare de spuma crem in lungul albiei, ca liniile albe subtiri de pe
			# raul din diorama. Lacul de soda (raul A) ramane mai lucios.
			# Undele: MICI si slabe. Cu lobul lat al namolului (rugozitate 0.45)
			# fiecare sinusoida se citea ca o dunga de umbra de-a latul apei —
			# velur, masurat pe t14_0.145 v2. Sub 1.5 m lungime de unda si cu
			# panta la o treime, undele se topesc in textura de la 10 m.
			"water_lit_rough": 0.10,
			"water_lit_rough_b": 0.10,
			"water_lit_normal": 0.35,
			"water_lit_wave_len": 1.4,
			"water_lit_fresnel": 0.35,
			"water_lit_spec": 1.1,
			"water_flow_speed": 2.2,
			"water_flow_foam": 0.6,
			"water_flow_foam_cut": 0.50,
			# Vezi _build_sea_far: fara larg deschis, apa e doar albia raului.
			"sea_far": false,
			# CRUSTA DE SODA (POI G, brief §2 G / §4): banda de teren ALBA
			# masurata in metri de la conturul lagunei (sampler.
			# lagoon_signed_dist), nu pe cota — fundul craterului e plat la
			# 1,7 m, deci nicio banda de altitudine n-ar putea-o taia. 48 m
			# duce crusta pana sub drum (axul e la 33-45 m de contur pe
			# 0.755-0.78), cu marginea zdrentuita spre iarba pe inca 16 m.
			# Malul roz: banda ingusta de NEON_PINK peste linia apei (sd
			# -5..+4 m), flamingii ca textura de departe; cei modelati
			# (FlamingoFlock) stau tot acolo.
			#
			# RAPORT DEZVOLTATOR (13 sep, de la volan): crusta se citeste
			# PLATA — "valuri de relief fara granulatie de suprafata".
			# Masurat cu ProbeSerCrust.tscn (headless, pe mesh-ul terenului,
			# fara Snapshot): sigma texturii LOCALE pe podeaua crustei era
			# 16.6 fata de 10.5 pe savana din jur — MAI MARE, nu mai mica,
			# deci ipoteza initiala ("tenta aproape-alba satureaza/aplatizeaza
			# luminanta") nu se confirma pe luminanta. Ce s-a confirmat e
			# SATURATIA: FOAM_WHITE are S=0.037 (aproape gri), iar ALBEDO-ul
			# simulat (COLOR.rgb * micro * macro, ca in terrain_splat.gdshader)
			# iese cu saturatie mediana 0.0385 pe podeaua crustei fata de
			# 0.524 pe podeaua de savana — un multiplicator aproape-gri sterge
			# variatia de NUANTA pe care textura o poarta, chiar daca luminanta
			# tot variaza. Rezultatul se citeste "panza alb-gri", nu "sol".
			# Fix: tenta ramane deschisa (V comparabil, cf. masuratoarea de mai
			# jos), dar cu saturatie reala — un gri-verzui prafuit, ca varul de
			# soda mineralizat, nu alb de spuma. Ales in familia RECE (verde),
			# nu calda (crem/CONCRETE): CONCRETE (H39, S0.16) e la doar 77° de
			# hue de FLAMINGO_PINK (H324) — exact reteta care a facut pasarile
			# sa dispara pe fond palid intr-o iteratie anterioara (vezi nota
			# din palette.gd la FLAMINGO_PINK). Verdele pastreaza 146° distanta
			# de hue, la fel de sigur ca vechiul FOAM_WHITE (157°).
			# Simulat pe texturile reale (surface_sand + surface_sand_macro,
			# shade 0.85): saturatie iesita 0.0372 (vechi) -> 0.1556 (nou),
			# adica de 4,2x, in banda CONCRETE (0.155)/dry_vegetation din
			# style_bible §1. Luminanta estimata randata scade proportional
			# V 0.949->0.90, adica ~1.00 -> ~0.95 (cf. "crusta V 1.00, drumul
			# V 0.63-0.75" masurat anterior) — ramane cu ~0.20 peste drum,
			# regula "asfaltul cel mai inchis" (style_bible §1) intacta.
			"lagoon_crust_tint": Color(0.78, 0.90, 0.76),
			"lagoon_crust_width": 48.0,
			"lagoon_crust_fade": 16.0,
			"lagoon_shore_tint": Color(0.86, 0.55, 0.58),
			"lagoon_shore_in": 4.0,
			"lagoon_shore_out": 5.0,
		},
		"machupicchu": {
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["rope_rail", "water_channel"],
			# CETATE DE GRANIT PE CREASTA VERDE, SUB CER ANDIN, CU NORUL IN VALE
			# (docs/track_briefs/machu_picchu.md §4). Prima trecere (pasul 2 din
			# §7): doar lumina, cerul, ceata si solul; kitul de cetate, clasele
			# de textura (inca_stone, inca_steps, terrace_grass) si apa raului
			# vin cu POI-urile. `decor` e stins ca la Cappadocia / Serengeti —
			# decorul se pune de mana, pe POI.
			#
			# Iarba scurta de terase: verde-oliv de altitudine (CACTUS_GREEN e
			# familia, #5F6B3E-ul de aici e putin mai inchis ca solul sa nu poata
			# fi mai deschis decat norul — brief §4, memoria
			# `ceata-in-familia-solului` aplicata invers).
			"ground_tint": Color.html("5F6B3E"),
			# Cer andin: albastru saturat sus, pal la orizont (aer subtire, ca pe
			# Alpi, dar mai adanc — 2400 m, sezon uscat).
			"sky_top": Color.html("2A5BA6"),
			"sky_horizon": Color.html("B9CFE3"),
			"sky_cover_alpha": 0.12,
			# BANDA DE ORIZONT (nov 2026, reteta Ha Long / Fiordland / MV): Anzii
			# din jurul cetatii, randati in Blender din
			# tools/blender/build_machupicchu_sky_band.py si lipiti pe cer de
			# `_sky_band_material`. Varfuri abrupte cu padure de nori pana sus si
			# granit pe creste, ridicate dintr-o MARE DE NORI (valea Urubamba),
			# benzi de nor pe flancuri, cordiliera cu zapada la S (Salcantay) si
			# E (Veronica). Planul 0: sase uriasi la 0,65-0,82 km pe directiile
			# camerei (urcarea spre E, dreapta spre S, valea spre V), niciunul in
			# spatele lui Huayna Picchu real (NNV-NE ramane jos). HAZE-ul randarii
			# = `sky_horizon`. Sub orizont banda e norul: marginea ei de jos iese
			# #B4BFCA, culoarea pe care o are pe ecran terenul cetos de la fog_end,
			# deci ceata jocului intra in nor fara dunga. `below` = acel rand.
			"sky_band": {
				"texture": "res://assets/textures/sky/machupicchu_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("B4BFCA"),
			},
			# Ceata e NORUL care urca din defileu: alb-gri, in familia norului, nu
			# a solului. Cu banda, `fog_sky_affect` 0 (altfel ceata acopera banda,
			# pata uniforma — memoria cerul-temei-ascuns-de-ceata).
			"fog_sky_affect": 0.0,
			"fog": Color(0.86, 0.87, 0.89),
			"fog_aerial": 0.35,
			# Peretele opus al defileului: padure de nori, verde inchis-albastrui.
			"hill_color": Color(0.20, 0.30, 0.22),
			# FATA DE STANCA: granit andin cenusiu-cald, pe orice teren mai
			# inclinat de 38 grade. Culoarea e luata din familia zidariei
			# (`inca_stone`), ca faleza si cetatea sa fie aceeasi piatra —
			# altfel rapa ar citi ca alt material decat zidurile de deasupra ei.
			"scarp_tint": Color.html("4A4844"),
			"scarp_slope_deg": 28.0,
			"scarp_fade_deg": 10.0,
			# Soare la ~40 grade, alb-cald, sezon uscat. Azimutul PROVIZORIU
			# (Track15.tscn il suprascrie cu custom_sun_rotation_deg) — se
			# remasoara la fiecare redesenare de traseu (memoria
			# `azimutul-soarelui-fata-de-drum`): zidurile teraselor sa arunce
			# umbra pe treapta de sub ele, fata de sud a lui Huayna Picchu in
			# lumina cand e in fata (C-D).
			"sun_color": Color(1.0, 0.95, 0.85),
			"sun_energy": 1.35,
			# LUMINA e parghia, nu expunerea — masurat pe A, F si H deodata.
			#
			# Simptomul (gasit de constructorul lui F, confirmat pe toate trei):
			# valoarea medie a cadrului era cu +0,10 / +0,13 / +0,20 peste bara,
			# si p90 SATURAT la 1,000 unde bara are 0,96. Pe suprafete arse nu se
			# mai vede nicio muchie — de aia zidaria citea ca lespezi.
			#
			# Prima incercare, `exposure` 1.05 -> 0.92: RESPINSA pe cifra. Ajunge
			# in scena (verificat cu tools/SvExpunere.tscn) dar arsura scade doar
			# 14,8% -> 11,8%, fiindca tonemap-ul ACES comprima highlight-urile si
			# pe ce e deja ars expunerea n-are ce taia.
			#
			# Bisectie pe arsura (% pixeli cu V > 0,99), tinta = bara:
			#   sun 1.80 -> 14,8 %   (bara 4,6)
			#   sun 1.42 ->  7,9 %
			#   sun 1.25 ->  3,6 %
			#   sun 1.15 ->  2,0 %   (sub bara, prea mult)
			#   sun 1.35 ->  5,9 %   <- ales
			#
			# AMBIENTUL a trebuit ridicat, nu coborat, si asta a fost surpriza.
			# La 0,38 POI F (care e in gorja, deci deja intunecat) se INECA:
			# 18,0 % pixeli inchisi fata de 8,6 in bara. Ambientul lumineaza
			# umbrele fara sa atinga highlight-urile, deci e exact parghia
			# pentru "prea intunecat". La 0,46 F nimereste bara la virgula
			# (8,6 % fata de 8,6).
			#
			# RAPORTUL soare/ambient iese 2,93, sub pragul de 3,5 din brief
			# (memoria geometria-fara-lumina-e-invizibila). Abatere ASUMATA si
			# masurata: eroarea totala pe cele trei POI-uri (suma |delta| la
			# arsura si la pixeli inchisi) scade de la 26,7 la 13,1 — cu 51 %.
			# Pragul de 3,5 fusese pus ca zidurile fara mortar sa nu devina o
			# fata plata; aici forma se pierdea din ARSURA, nu din ambient.
			# Daca la volan cetatea pare plata, asta e prima cifra de urcat
			# inapoi (1,35 / 0,40 da raport 3,38 si costa ~3 puncte de eroare).
			"exposure": 1.05,
			"sun_rotation_deg": Vector3(-40, 45, 0),
			# Ambient rece, din cer, MIC: raportul soare/ambient 1.80/0.45 = 4.0,
			# peste pragul 3.5 din brief (memoria
			# `geometria-fara-lumina-e-invizibila`) — granitul alb tenteaza la
			# ambient mare si atunci zidurile fara mortar devin o fata plata.
			"ambient_color": Color.html("B4C2D2"),
			"ambient_energy": 0.46,
			# Umbrele SUNT identitatea pistei (dungile de sub zidurile de terasa).
			# Cascada la 150 m, nu 90: de la creasta (+35) terasele sunt la
			# 60-150 m (memoria `umbre-exista-dar-cascada-e-scurta`). E prima
			# setare de scurtat (la 90) si apoi de stins daca device-ul nu tine.
			"shadows": true,
			"shadow_opacity": 0.70,
			"shadow_distance": 150.0,
			"shadow_blur": 1.0,
			"fog_depth": true,
			"fog_begin": 110.0,
			"fog_end": 300.0,
			"fog_curve": 1.6,
			"fog_max": 0.85,
			"horizon_model": "res://assets/models/rocks/mountain_peak.glb",
			# MALURILE — stratul doi al criticii dezvoltatorului despre podeaua
			# vaii ("valea e reala, dar de pe drum nu se citeste ca prapastie:
			# vezi padure mai jos, nu o margine").
			#
			# Masurat cu camera de JOC reala (10 m sus, 12,5 m in spate, fov 68):
			# podeaua se vede pana la 250 m (limita sondei) si malul opus NU se
			# vede la NICIUNA din cele sase fractiuni verificate. Valea n-are
			# margine, deci citeste ca o campie mai joasa.
			#
			# Tema avea "" = siluete de REZERVA (sfere turtite, _build_horizon_
			# fallback), asezate la 240-480 m — adica dincolo de `fog_end` 300 si
			# aproape de FAR_PLANE 380. Memoria `efecte-de-fundal-cote-legate`
			# cere inel < fog_end < FAR_PLANE; aici inelul era PESTE ceata, deci
			# cele mai multe siluete erau inghitite sau taiate.
			#
			# `mountain_peak` e ce folosesc deja Alpii si Stromboli, deci zero
			# asset nou si clasa lui de textura e deja pe pista.
			# Un singur nod in GLB, ca la Alpi: varietatea vine din scara si
			# rotatie, nu din forme diferite.
			"horizon_picks": [["MountainPeak"], ["MountainPeak"],
				["MountainPeak"]],
			# INELE CALIBRATE PE CEATA ASTEI PISTE, nu copiate de la Alpi.
			# Alpii au fog_end 370 si inele pana la 355; aici fog_end e 300
			# (norul care urca din defileu, brief §4), deci un inel la 355 ar fi
			# integral inghitit. Regula: inel < fog_end < FAR_PLANE 380
			# (memoria `efecte-de-fundal-cote-legate`).
			#
			# Scara creste cu distanta ca siluetele sa pastreze aceeasi
			# inaltime unghiulara; `clear` tine muntele departe de sosea, altfel
			# o silueta scalata intra peste drum.
			# Inelele 3D (MountainPeak la 150-295 m) sunt SCOASE din nov 2026:
			# departarea o da banda de orizont (`sky_band`). Pe capturi stateau ca
			# fantome gri-palide in fata varfurilor pictate. Lista goala, NU
			# `horizon_model` gol (acela porneste siluetele de rezerva). Modelul si
			# `horizon_picks` raman, ca inelele sa se poata reface dintr-o linie.
			"horizon_rings": [],
			"horizon_class": "",
			"walls": false,
			"kerbs": false,
			"cliffs": false,
			"decor": "none",
			# Setul de prop-uri e doar eticheta pe care o citesc benzile de decor
			# (stinse aici) si gardul de ranch (doar "desert"); kitul propriu vine
			# cu POI-urile, ca la Serengeti. "forest" = niciun efect special.
			"props": "forest",
			"hazard_model": "",
			"dust_color": Palette.color(Palette.SAND_SHADOW),
			# Drumul: a doua pista fara asfalt (brief §4). Pista declara
			# `custom_road_surface = "dirt"`; tenta e granit alb-cenusiu palid
			# (piata, treptele) — serpentinele de pamant ocru si clasa
			# `inca_steps` vin ca suprafete de POI, nu de aici. PROVIZORIU: se
			# regleaza pe captura, nu pe hex (lectia tentelor de la Serengeti).
			"dirt_road_tint": Color.html("C9C3B8"),
			"water": false,
		},
		"fiordland": {
			# Rampele de saritura (issue #610): Fiordland: debarcader de lemn ud, cu rosturi de scanduri.
			"ramp_style": {"body": "wet_wood", "planks": true},
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["chasm_bridge_rail"],
			# FIORD DE GRANIT UD, DIMINEATA DUPA PLOAIE (docs/track_briefs/
			# fiordland.md §4). Pasul 2 din §7: doar lumina, cerul, ceata si
			# solul; kitul de perete ud (`wet_gneiss`), cascadele si hazardele
			# vin cu POI-urile. `decor` stins ca la Cappadocia / Serengeti /
			# Machu Picchu — decorul manual se pune pe POI, nu prin scatter.
			#
			# DIAGNOSTIC (sesiunea "sol + apa", 25 sep): capturile de baza
			# (base_B_017.png, base_0.40.png) arata solul aproape ALB-GRI pe
			# toata pista, platouri si pereti la fel. Masurat direct pe mesh
			# (ProbeFiordGroundDiag, vertex colors, nu pixeli): COLOR.rgb era
			# (0.60-0.63, 0.62-0.64, 0.53-0.54) pe TOATE cele trei categorii de
			# panta (plat <15°, mediu 15-38°, abrupt >38° pana la 73° masurat),
			# adica exact `ground_tint` vechi (MARBLE_GREY.lerp(CACTUS_GREEN,
			# 0.28) = 0.6195,0.6444,0.5427) — zero diferentiere pe panta,
			# fiindca `scarp_tint` (mecanismul deja existent pentru fete de
			# stanca, vezi declaratia lui mai jos in cod) nu era setat pe tema
			# asta. A/B fortat (ground_tint -> rosu absurd) a aratat ca tot
			# terenul, plat SI perete, ia culoarea din grid — deci parametrul
			# chiar ajunge in cadru, doar ca valoarea lui era prea deschisa
			# pentru gneis si nu exista o a doua tenta pentru pante mari
			# (memoria `suprafata-palida-e-lumina` + `contrastul-nu-geometria`).
			#
			# Textura de detaliu (surface_sand/surface_grass, ambele gri
			# neutru ~0.85 medie) doar MULTIPLICA vertex color — nu adauga
			# alb. Vinovatul e tenta, nu clasa de textura.
			#
			# ground_tint nou: verde-oliv INCHIS de mus/tussock (nu gneis, ca
			# sa nu citeasca literalmente ca stanca pe platouri) — calculat
			# invers din lumina scenei (sun 1.55 x (0.92,0.95,1.0) + ambient
			# 0.45 x A8B8C0, texturi ~0.7225 dupa micro*macro) ca sa iasa
			# ~(58,74,44) dupa randare, adica mus inchis de padure temperata.
			"ground_tint": Color(0.183, 0.223, 0.126),
			# FATA DE STANCA (mecanismul `scarp_tint`, vezi declaratia lui in
			# cod — colorare per-vertex dupa PANTA, nu dupa cota, deja folosit
			# pe Machu Picchu). Gneis ud gri-negru, aproape neutru — calculat
			# tot invers din lumina scenei ca sa iasa ~(62,63,63) dupa randare,
			# masurat pe cei trei pereti din bara (bara_poi_B.png cliff_wall +
			# doua esantioane din fiordland_diorama_v03.jpg): medie masurata
			# H199 S0.02 V0.25, adica aproape achromatic si foarte inchis.
			# scarp_slope_deg 32: peretii rapelor/cornisei sunt aproape
			# verticali (masurat pana la 73° pe Terrain), dar taluzul care
			# duce spre ei urca gradual — 32° prinde fata propriu-zisa fara sa
			# inghita taluzul de iarba de la baza (Machu Picchu foloseste 28,
			# dar acolo geometria era o cadere abrupta fara taluz de tranzitie).
			"scarp_tint": Color(0.52, 0.48, 0.43),
			"scarp_slope_deg": 32.0,
			"scarp_fade_deg": 10.0,
			# Cer inchis, printre nori (brief §4: sky_cover_alpha mare) —
			# gri-albastru sus, alb-gri la orizont.
			"sky_top": Color.html("6C7C8C"),
			# Orizontul = AERUL din banda pictata (HAZE in
			# build_fiordland_sky_band.py): peretii departati se spala exact in
			# culoarea pe care o deseneaza cerul in spatele lor.
			"sky_horizon": Color.html("C7D2D8"),
			"sky_cover_alpha": 0.55,
			# BANDA DE ORIZONT (nov 2026, pilotul de dupa Ha Long, pe o pista de
			# munte): tools/blender/build_fiordland_sky_band.py duce fiordul MAI
			# DEPARTE — peretii, crestele cu zapada din spate, firele de cascada si
			# norii agatati de pereti, in planuri tot mai palide pana la ~12 km.
			# Fiordul e stramt (~200 m), deci muntele real e aproape: banda nu
			# deschide un orizont, il continua. Primul perete pictat sta la
			# ~0,9 km, ca sub el banda sa fie APA: apa jocului se termina la
			# FAR_PLANE (380 m, -4,5..-9 grade dupa cota camerei) si intra in apa
			# pictata, nu in talpa unui perete. `below` = ultimul rand al benzii
			# (apa departata), pentru camerele de sus, care vad sub -7,5 grade.
			# Norii temei (`sky_cover`) raman in spatele benzii: shaderul o pune
			# peste cer, deci crestele ies din nori, nu invers.
			"sky_band": {
				"texture": "res://assets/textures/sky/fiordland_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("566266"),
			},
			# Ceata in familia apei si a peretelui (gri-verde-albastru,
			# memoria `ceata-in-familia-solului` cu solul = marea): NU alb
			# pur, altfel fiordul stramt (~200 m) s-ar inneca prea devreme.
			#
			# Cu banda de orizont (nov 2026), ca la Ha Long: `fog_sky_affect`
			# 0.20 -> 0 (ceata acoperea banda: peretii pictati ieseau o pata
			# gri), `fog_aerial` 0.35 -> 1.0 (relieful real de la 200-320 m se
			# spala in CERUL din spatele lui, adica in peretii pictati, nu intr-un
			# gri plat; masurat pe captura de la 0,95: peretii reali raman MAI
			# INCHISI decat cei pictati, deci perspectiva aeriana nu se
			# rastoarna). `fog` ramane rezerva (fara banda) si culoarea pe care o
			# albeste ploaia; in ploaie RainCycle coboara `fog_aerial` la 0,4
			# (`fog_aerial_rain` in Track16.tscn), ca departarea sa se albeasca
			# odata cu cerul.
			"fog_sky_affect": 0.0,
			"fog": Color(0.62, 0.68, 0.70),
			"fog_aerial": 1.0,
			# Peretele opus (fjord_far_wall, la 200-250 m): gneis + paduri
			# negre in benzi — mai inchis decat cerul, ca sa se citeasca sub
			# linia de orizont.
			"hill_color": Color(0.22, 0.26, 0.28),
			# Soare la ~30 grade (peretii tin soarele jos), dinspre larg,
			# alb-rece — brief §4. Azimutul PROVIZORIU (Track16.tscn il
			# suprascrie cu custom_sun_rotation_deg dupa masuratoare pe
			# traseul real, memoria `azimutul-soarelui-fata-de-drum`): sa
			# cada pe peretele cornisei si sa-i arunce umbra pe apa la B, si
			# fata dinspre F a lui Mitre Peak sa fie luminata cand e in fata.
			"sun_color": Color(0.92, 0.95, 1.0),
			"sun_energy": 1.55,
			"exposure": 1.0,
			"sun_rotation_deg": Vector3(-30, 200, 0),
			# Ambient rece si mic: raport soare/ambient ~3.4, peste pragul 3
			# din brief (memoria geometria-fara-lumina-e-invizibila) — piatra
			# uda tenteaza la ambient mare, si atunci dungile de scurgere
			# dispar. De remasurat pe captura odata cu POI-urile.
			"ambient_color": Color.html("A8B8C0"),
			"ambient_energy": 0.45,
			# Umbrele SUNT identitatea (umbra peretelui pe apa si pe
			# cornisa, brief §4). shadow_distance 120 DE TESTAT (brief §6):
			# peretele e aproape, cascada nu trebuie sa fie lunga — prima
			# setare de scurtat/stins daca device-ul nu tine 60 fps.
			"shadows": true,
			"shadow_opacity": 0.70,
			"shadow_distance": 120.0,
			"shadow_blur": 1.0,
			"fog_depth": true,
			"fog_begin": 120.0,
			"fog_end": 320.0,
			"fog_curve": 1.5,
			"fog_max": 0.85,
			# Fundalul: fiordland_horizon.glb (4 noduri, brief §5.6 — "ARE
			# CONSUMATOR, tema goala"). FarWall_A/B sunt panze de 180 m
			# lungime x 57-67 m inaltime; SnowRidge_A/B conuri de ~90 m,
			# baza ~107-123 m (masurat in fiordland_masuratori.md). La
			# fiordul stramt (~200 m intre maluri, brief §4) cele doua panze
			# joaca rolul peretilor de fund, iar conurile de zapada rolul
			# crestelor din spate — scari SUBUNITARE (0.55-0.85), altfel un
			# perete de 180 m la scara 1.0 ar inghiti tot cadrul de la 190 m.
			#
			# Cotele legate intre ele (memoria efecte-de-fundal-cote-legate):
			#   ChaseCamera.FAR_PLANE = 380 m  <- plafon absolut de frustum
			#   fog_end = 320 m (uscat)        <- ce nu inghite ceata
			#   inelele: 170 -> 300 m          <- incap sub amandoua
			"horizon_model": "res://assets/models/fiordland/rocks/fiordland_horizon.glb",
			"horizon_picks": [["FarWall_A", "FarWall_B"],
				["SnowRidge_A", "SnowRidge_B"]],
			# Clasa ramane pe atlas (fiecare nod are deja slot 2/21/22/28/29
			# pictat — SAND_SHADOW/TROPICAL_GREEN/FOAM_WHITE/LOG_DARK/
			# MARBLE_GREY, retag pe treimi de inaltime, vezi masuratoarea) —
			# o clasa triplanara ar sterge exact benzile astea.
			"horizon_class": "",
			# Inelele 3D de fundal (FarWall_A/B la 170-220 m, SnowRidge_A/B la
			# 220-300 m) sunt SCOASE din nov 2026: departarea o da banda de
			# orizont (`sky_band`). Pe captura de la 0,55 conurile de zapada
			# stateau ca un decupaj alb in fata crestelor pictate, iar la 0,70
			# panza FarWall iesea o prisma violet-gri langa drum; fara ele cadrul
			# pierde 1-3 desene si ~2-4k triunghiuri, nimic altceva. Lista goala,
			# NU `horizon_model` gol: modelul gol porneste siluetele de rezerva
			# (`_build_horizon_fallback`). Modelul si `horizon_picks` raman, ca o
			# pista sora sa le poata reface dintr-o linie.
			"horizon_rings": [],
			"walls": false,
			"kerbs": false,
			"cliffs": false,
			"decor": "none",
			"props": "forest",
			"hazard_model": "",
			"dust_color": Palette.color(Palette.SAND_SHADOW),
			# Scurtatura Chasm (nod TrackBranch, brief §3): "drumul vechi din
			# padure" e pamant batatorit, nu bancul de nisip implicit
			# (`theme_flag("branch_surface", "sand")`). Fara cheia asta,
			# `route.surface` cadea pe "sand", iar `_branch_carve_points()`
			# exclude explicit "sand" din lista de sapat — banda ramanea doar
			# RIDICATA (`_lift_branches`), niciodata protejata de garda de
			# plafon din `_carve_ravines` (bad797dd). Rezultat masurat: rapa
			# "raul D" (custom_ravines index 1) sapa liber pana la peretele de
			# canion la 2-3 m dincolo de banda, panta transversala peste 50%,
			# exact unde AI-ul derapeaza la bifurcatie — [blocaj] repetat,
			# atinge TerrainBody. Cu "dirt_road" banda intra in `_carve` si
			# garda de plafon (branch_floor / branch_room) se activeaza.
			"branch_surface": "dirt_road",
			# Podetul Chasm (brief §2 randul D): "0,85x grip (lemn ud)".
			# `loose_grip` e mecanismul cu care Stromboli face 0,85x pe cenusa
			# (6,8 pe scara asfalt=8/ud=3,6/drift=2) - un singur numar de
			# tema, aplicat pe orice interval din `custom_loose_ranges`. E
			# scopul corect aici (nu `wet_grip`, care e global pe tot turul
			# prin RainCycle si ar coborî grip-ul intregii piste in ploaie,
			# nu doar al podetului). `custom_loose_ranges` = [0.406, 0.424]
			# in Track16.tscn, exact intervalul podetului.
			"loose_grip": 6.8,
			# Grip-ul ud INCERCAT si REVERTIT (23 sep): "wet_grip": 2.4 in
			# incercarea de a face scurtatura uda sa piarda/repuna la >=2/4
			# masini (sonda risc/recompensa). N-a schimbat nimic: sonda
			# seteaza `track.rain_wet = true` pentru testul "ud", iar
			# `is_wet_at()` intoarce true PE TOT traseul cand `rain_wet` e
			# pornit (comportamentul de ploaie din brief: "tot drumul
			# deschis e ud") — deci bucla SI banda devin ude deopotriva, iar
			# `wet_grip` (o singura cheie de tema, fara hook per-banda) le
			# incetineste la fel pe amandoua. Avantajul relativ al benzii nu
			# se schimba, doar timpii absoluti cresc. Un grip ud SPECIFIC
			# benzii ar cere un mecanism nou (citit din `route_is_wet` in
			# `car.gd`, nu doar din tema) — exclus explicit din cerinta.
			# Marea neagra-verde a fiordului (brief §4: SEA_DEEP, shader v12
			# cu reflexii palide cenusii — memoria apa-stilizata-de-noapte,
			# saturatia jos, variatia in reflexii).
			#
			# DIAGNOSTIC (sesiunea "sol + apa"): fara chei `water_*`, tema
			# mostenea implicitul din `_water_material()` — REEF_SHALLOW/
			# SEA_DEEP nedesaturate, adica exact turcoazul de recif din bara
			# de Okinawa (comentariul de mai sus numea deja tinta corecta,
			# dar cheile nu fusesera scrise niciodata).
			#
			# SEA_DEEP (#2E5F6B) e deja H192, aproape identic cu nuanta
			# masurata pe diorama (H180-193 pe trei esantioane de mare
			# deschisa din fiordland_diorama_v03.jpg). Acelasi slot pe
			# shallow SI deep — apa e PLATA (brief §4: "negru-verde, plata"),
			# nu o rampa turcoaz->albastru de recif.
			#
			# water_dim/water_desat gasite prin simulare pe formula din
			# water_tint() (WATER_SATURATION_FIX=1.18, WATER_GAIN=0.87),
			# tintind masuratoarea pe diorama (H185-195 S0.16-0.19 V0.20-0.28,
			# medie pe 3 dreptunghiuri de apa deschisa):
			#   dim 0.70 / desat 0.65 -> H192 S0.20 V0.22, rgb (45,54,56)
			# in intervalul tinta pe toate trei canale H/S/V.
			"water_shallow_slot": Palette.SEA_DEEP,
			"water_deep_slot": Palette.SEA_DEEP,
			"water_shore_slot": Palette.SEA_DEEP,
			"water_dim": 0.70,
			"water_desat": 0.65,
			"water_deep_gain": 1.0,
			# Spuma/scanteiere/hula OPRITE: fiordul e apa moarta intre pereti,
			# nu recif cu valuri — spuma alba ar readuce turcoazul in amestec
			# (memoria apa-stilizata-de-noapte: variatia sta in reflexii, nu
			# in mai multa culoare pe fatete).
			"water_foam": 0.0,
			"water_glint": 0.35,
			"water_crest": 0.0,
			"water_band": 0.20,
			# FATETE MARI, PLATE (bara: "fatete mari" pe oglinda apei) —
			# water_facet_count mic si water_facet_scale mare fata de
			# implicitul de recif (5 / 0.10), ca petele sa acopere zeci de
			# metri, nu sa graneze marea.
			"water_facet": 0.55,
			"water_facet_count": 4,
			"water_facet_scale": 0.55,
			"water_facet_wobble": 0.20,
			# Strat iluminat v12 (Fresnel razant din chase cam, memoria
			# apa-iluminata-v12): rugozitate mare (mata, nu oglinda de sticla)
			# ca fatetele sa se citeasca prin variatie de luminanta, nu prin
			# reflexie ascutita de cer.
			"water_lit_rough": 0.35,
			"water_lit_fresnel": 0.30,
			"water_lit_spec": 0.7,
			"water_lit_wave_len": 2.0,
			"water": true,
		},
		"jodhpur": {
			# Rampele de saritura (issue #610): Jodhpur: gresie rosie de fort, cu buza din gresia roz.
			"ramp_style": {"body": "red_sandstone", "lip": "rose_sandstone"},
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["laundry_line", "textile_strip"],
			# Farurile urmeaza ceasul de apus (DuskCycle): -1 = „dupa ceas".
			"headlights": -1.0,
			# ORASUL ALBASTRU DIN JODHPUR, SEARA DE DIWALI (docs/track_briefs/
			# jodhpur.md §2.0, §4). Pasul 2 din §7: doar lumina, cerul, ceata
			# si solul de baza -- kitul de oras, fantana, portile si fortul
			# vin cu POI-urile (asset-uri hero, §5). `decor` stins ca la
			# Cappadocia/Serengeti/Fiordland: decorul manual se pune pe POI.
			#
			# `ground_tint`: fara slot albastru dedicat (brief §4: "atlasul
			# are 32 de sloturi, toate alocate"). Provizoriu, INAINTEA
			# claselor triplanare `blue_lime_light`/`blue_lime_indigo` (care
			# vin cu kitul de case, nu cu solul insusi): un ocru-nisipiu
			# neutru, ca platoul intre case sa nu sara la ochi inainte sa
			# existe ceva de sarit -- de remasurat pe captura cand exista
			# case (memoria monocromia-se-masoara-dupa-remap).
			#
			# A DOUA TRECERE DE LUMINA („cald + albastru", ProbeJodLumina pe
			# masca de clasa, docs/asset_briefs/jodhpur_masuratori.md §10):
			# nisipul iesea gri-bej (D 0,380: H 12, S 0,15) — criticii orbi au
			# citit „apus rece" de 9 ori. Caldura solului vine din ALBEDO (nisip
			# ocru-portocaliu, S 0,34 pe D), nu din ambient: ambientul trebuie
			# sa ramana aproape neutru ca varul sa ramana albastru.
			"ground_tint": Color(0.78, 0.50, 0.30),
			# Fata de stanca (mecanismul scarp_tint, ca la Fiordland/Machu
			# Picchu): riolit roz-brun (brief §1, #9A6A5A), aproape neutru dupa
			# randare -- stanca sub fort si coborarea G sunt fete de panta
			# mare, nu platouri.
			"scarp_tint": Color(0.52, 0.48, 0.43),
			"scarp_slope_deg": 30.0,
			"scarp_fade_deg": 10.0,
			# Cer de amurg: portocaliu-roz la orizont -> violet sus (brief §0,
			# §4, promptul de diorama). DuskCycle preia AMBIENTUL/CEATA in
			# timpul cursei; sky_top/sky_horizon raman fixe (tema, nu ceasul --
			# brief §3: "nu atinge fizica", iar cerul insusi nu e in lista de
			# canale ale DuskCycle, doar soare+ambient+ceata+lampi).
			# A doua trecere de lumina: cerul devine canal al DuskCycle (vezi
			# KEY_SKY_* acolo: noaptea se inchide), iar valorile de aici sunt
			# dusk 0 — orizont portocaliu saturat, zenit magenta-violet
			# (cer pe masca: S 0,26-0,32 -> 0,49-0,59).
			"sky_top": Color(0.55, 0.28, 0.50),
			"sky_horizon": Color(1.0, 0.48, 0.22),
			"sky_cover_alpha": 0.0,
			# BANDA DE ORIZONT (nov 2026, reteta Monument Valley / Cappadocia pe
			# uscat): dealurile stancoase de riolit si gresie din jurul orasului, cu
			# zidul orasului pe creste si casele albastre pe poale, deserul Thar spre
			# vest, lanturile aride departate si palatul cu cupola pe dealul lui la
			# SE — randate in Blender din tools/blender/build_jodhpur_sky_band.py si
			# lipite pe cer de `_sky_band_material`. HAZE-ul randarii = `sky_horizon`
			# de mai sus. Podeaua benzii e nisipul jocului acoperit de ACEEASI ceata
			# rece ca terenul de la FAR_PLANE; `below` = mediana randului de jos.
			# DOUA felii: apusul (dusk 0) si noaptea (dusk 1, ferestre si candele
			# aprinse), amestecate de DuskCycle (`band_night_mix`, KEY_BAND_NIGHT).
			"sky_band": {
				"texture": "res://assets/textures/sky/jodhpur_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("888EA8"),
				"night_texture": "res://assets/textures/sky/jodhpur_horizon_band_night.png",
				"below_night": Color.html("463F47"),
			},
			# Ceata CALDA de praf (brief §2.0, §4): "vine cu noaptea" e rolul
			# lui DuskCycle (fog_light_color + fog_depth_end interpolate);
			# aici e starea de baza (dusk=0, turul 1), fog_end 300.
			#
			# TRECEREA DE LUMINA (tools/ProbeJodLumina.tscn, masurat pe masca
			# de clasa): ceata NU mai e praful auriu #E8A878 din brief. Orasul
			# vazut de pe bastion (F) sta la 150-300 m, adica 50-70% ceata:
			# cu ceata calda casele ieseau H 23-28 (bej), nu albastre. Ceata e
			# acum un fum albastru-gri stins (H 226, S 0,20), mai RECE si mai
			# PALID decat solul (memoria ceata-in-familia-solului), iar caldura
			# spre apus o da DuskCycle prin `fog_sun_scatter` (0,8 la dusk 0):
			# ceata SPRE soare (D urca spre NV, soarele e in V) ia culoarea
			# soarelui, ceata DINSPRE soare (F priveste spre SE) ramane rece.
			# 0,15 -> 0,08 (a doua trecere): ceata albastra, necesara orasului
			# vazut de pe F, spala mai putin cerul portocaliu.
			# CU BANDA (nov 2026), masurat pe capturi --gamecam:
			# - `fog_sky_affect` 0 (era 0,08): altfel ceata acopera banda.
			# - ceata NU se schimba si NU primeste `fog_aerial` (ramane 0, ca
			#   inainte), spre deosebire de MV/Cappadocia (0,3): podeaua benzii e
			#   randata sub ACEEASI ceata (AIR = #8898B8, cu lobul de imprastiere
			#   spre soare), deci terenul de la FAR_PLANE intra in ea fara dunga
			#   (de pe bastion: podeaua benzii (171, 174, 206) pe ecran, terenul
			#   cetos de langa ea (170, 182, 213)). Cu 0,3 imbinarea nu se misca,
			#   dar orasul vazut de pe F se intuneca si pierde din albastru
			#   (135, 142, 170) -> (131, 133, 161): exact ce aparase ceata asta.
			"fog_sky_affect": 0.0,
			"fog": Color.html("8898B8"),
			"hill_color": Color(0.58, 0.42, 0.38),
			# Soare la 8 grade, din VEST (brief §2.0/§4: "azimutul soarelui
			# ramane cel din tema" -- DuskCycle scade doar elevatia/energia/
			# culoarea, nu azimutul). custom_sun_rotation_deg de pe Track17
			# suprascrie oricum cu Vector3(-8, 90, 0) (calculat: y_rot=90 =>
			# sursa la compass 270 = vest, in conventia gen_*_route.py), dar
			# tema declara aceeasi valoare ca ancora pentru orice sonda care
			# incarca tema fara nodul de suprascriere.
			#
			# Soarele ramane cald, dar cu o treapta mai putin portocaliu decat
			# #FFB27A din brief: in spatiul liniar #FFB27A are B/R = 0,19, deci
			# o fata de var albastru (B/R 2,6) batuta de soare iesea gri-mov.
			# #FFBC8C (B/R 0,26) tine fetele insorite calde si nisipul auriu.
			#
			# A doua trecere: soarele e din nou portocaliu SATURAT (#FF9050),
			# dar mai SLAB (1,0 -> 0,85), iar ambientul mai tare (0,42 -> 0,50,
			# cu o umbra de albastru, #C8C4D0). Raportul cheie/umplere decide
			# culoarea caselor: soare portocaliu tare pe var = fatade gri-lila
			# (masurat: F_joc S 0,24, sub garda). Cu umplerea mai tare, varul
			# ramane albastru (F_joc S 0,28, D S 0,35) iar caldura o duc
			# fetele spre vest, cerul, nisipul si gresia. Ceata ramane
			# #8A94B8: una mov (#9690B0) ducea orasul de pe F la H 240 S 0,22.
			"sun_color": Color.html("FF9050"),
			"sun_energy": 0.85,
			"exposure": 1.0,
			"sun_rotation_deg": Vector3(-8, 90, 0),
			# AMBIENTUL e parghia care decide culoarea orasului: la 8 grade
			# soarele loveste un plan orizontal cu cos 82 = 0,14 si o fata
			# dinspre D deloc, deci nisipul si fetele de case din umbra sunt
			# luminate aproape numai de ambient. Ambientul CALD din brief
			# (#FFB27A, 0,30; B/R liniar 0,19) inmultit cu varul albastru dadea
			# gri-bej (masurat H 26, S 0,40). Un ambient NEUTRU-lila (#CEC0C0,
			# B/R ~0,9) lasa fiecare albedo sa-si spuna culoarea: varul
			# albastru ramane albastru (H 222-225), nisipul ramane cald
			# (H 21-24). Albastru-rece pur (#9FA9D6) albastrea si nisipul (H
			# 280, masurat) — de aceea neutru, nu rece. Energia 0,30 -> 0,42
			# tine luminanta cadrului (luma 38 pe D, 42 pe F, ca inainte).
			"ambient_color": Color.html("C8C4D0"),
			"ambient_energy": 0.50,
			# Umbre PORNITE, lungi (brief §4: "identitatea turului 1").
			# shadow_distance 90 (CLAUDE.md: prima setare de scurtat/stins
			# daca device-ul nu tine 60fps) -- la 8 grade casterii sunt
			# departe (memoria umbre-exista-dar-cascada-e-scurta), deci se
			# testeaza explicit la 90 m cand exista decor de umbrit.
			"shadows": true,
			"shadow_opacity": 0.65,
			"shadow_distance": 90.0,
			"shadow_blur": 1.0,
			"fog_depth": true,
			"fog_begin": 90.0,
			"fog_end": 300.0,
			"fog_curve": 1.4,
			"fog_max": 0.85,
			# Fundalul: jodhpur_horizon.glb (kit §1.7, masurat in
			# jodhpur_masuratori.md): FarCity_A (banda de case 150 x 20 x
			# 12 m, cu copiii FarCity_A_Beige / FarCity_A_Glow), DesertRidge_A/B
			# (dealuri de riolit 200 x 60 x 30 m), UmaidBhawan_A (palatul cu
			# cupola, 60 x 30 x 35 m). Conventia Fiordland: inele cu picks pe
			# nod, `cast_shadow` OFF automat (_fara_umbra_aruncata).
			#
			# DE CE inelele incep la 330-380 m de centroid: bucla ajunge la
			# 315 m de centroid, iar INTERIORUL ei e orasul albastru (CityFill).
			# Cautarea din _build_horizon accepta primul punct la `clear` de
			# sosea, deci cu `near` mic ar fi pus banda de case si palatul IN
			# interiorul buclei. De la 330 m in afara, punctul cade dincolo de
			# sosea, la `clear` de ea.
			#
			# Cotele legate (memoria efecte-de-fundal-cote-legate): siluetele
			# stau la 70-170 m de cel mai apropiat punct de sosea — sub
			# fog_end de NOAPTE (240, DuskCycle) si sub FAR_PLANE (380).
			# Palatul are `clear` 170 si scara 0,7 (x 0,85..1,2 = 0,60..0,84,
			# deci 21-29 m): camera vede la 170 m pana la 10 + 0,092 x 170 =
			# 25,6 m peste drum, deci cupola intra in cadru. Scara >= 1 o
			# scotea afara (PR #424). Toate scarile inelelor <= 0,8.
			"horizon_model": "res://assets/models/jodhpur/rocks/jodhpur_horizon.glb",
			"horizon_picks": [["FarCity_A"], ["DesertRidge_A", "DesertRidge_B"],
				["UmaidBhawan_A"]],
			# INELELE SUNT SCOASE din nov 2026: departarea o da banda de orizont
			# (`sky_band`). Erau 5 benzi de case FarCity_A la 330-400 m, 4 dealuri
			# DesertRidge la 360-440 si palatul UmaidBhawan_A la busola 140: pe
			# capturi stateau ca fantome palide in fata benzii (alta ceata decat ea).
			# Palatul si orasul de dincolo de ceata (cu ferestrele aprinse noaptea)
			# sunt acum in banda. `[]`, NU `horizon_model: ""` (porneste siluetele
			# de rezerva).
			"horizon_rings": [],
			# Clasele pe nod, nu una pe tot modelul: FarCity_A e 100% FOAM_WHITE
			# (masurat) si fara `blue_lime_light` casele ies ALBE (PR #424).
			# Copiii lui poarta acelasi prefix, deci primesc explicit atlasul
			# ("" = materialul lumii): _Beige e ocru + LOG_DARK (rezervoare),
			# _Glow sunt ferestrele (aprinse cu `dusk_lamps`, `shader:jod_window`
			# — brief §5.4: orasul continua dincolo de ceata). Palatul si dealurile raman pe atlas
			# (gresie bej / riolit pictat pe benzi de inaltime). Zero materiale
			# noi: blue_lime_light e deja pe pista prin case.
			"horizon_class": "",
			"horizon_classes": {
				"FarCity_A": Palette.TRI_PREFIX + "blue_lime_light",
				"FarCity_A_Beige": "",
				"FarCity_A_Glow": Palette.SHADER_PREFIX + "jod_window",
			},
			"walls": false,
			"kerbs": false,
			"cliffs": false,
			"decor": "none",
			"props": "forest",
			"hazard_model": "",
			"dust_color": Color(0.68, 0.60, 0.50),
			# Scurtatura ulicioarei (TrackBranch, brief §2 randul D/D', §3
			# "Vaca din ulicioara"): caldarâm bătătorit, NU bancul de nisip
			# implicit -- aceeasi lectie ca Fiordland/Chasm (branch_surface
			# lipsa => route.surface cade pe "sand", exclus explicit din
			# saparea de rapa). "gravel" (pietris batatorit, fara fagase) e
			# mai aproape de caldarâmul ingust dintre case decat drumul de
			# tara cu iarba pe mijloc.
			"branch_surface": "gravel",
			# Runda 4 POI D′: lespezile trotuarului, nu pietris — criticul orb,
			# de doua ori, „arcada pe maidan": maidanul era banda insasi.
			# Aceeasi dala si aceeasi culoare ca `shoulder_*` mai jos.
			"branch_tint": Color(0.80, 0.84, 0.92),
			"branch_texture": "res://assets/textures/classes/alpine_granite.png",
			"water": false,
			# --- STRATUL DE SUB DECOR (jodhpur/poi-sol, dupa valul 1 al
			# gauntlet-ului). Trei critici orbi (C fantana, E portile, H strada)
			# au numit independent aceleasi trei lucruri pe care decorul nu le
			# poate repara: solul nisip gri-bej peste tot, apa fantanii turcoaz
			# cu pete albe, asfaltul bleumarin-violet. Masuratorile pe masca sunt
			# in raportul ramurii; aici doar ce cumpara fiecare cheie.
			#
			# ASFALTUL: gri-antracit (bara), nu ROAD_COLOR (0.23, 0.24, 0.30).
			# Sub ambientul lila + soarele de 8 grade, albastrul lui ROAD_COLOR
			# iesea H 264-271 pe ecran. Albedo aproape neutru, cu o urma de rece
			# care compenseaza lumina calda; tot cea mai inchisa suprafata
			# continua din cadru (style_bible §1).
			"road_tint": Color(0.24, 0.26, 0.255),
			# SOLUL PE ZONE (_ground_zone_field): gresie roz in groapa fantanii
			# (C), riolit pe stanca fortului (E-F). Perechea a doua de texturi a
			# terenului poarta dala ridicata a clasei `rose_sandstone` (blocuri
			# de piatra, aceeasi imagine ca Well_Stone din kit) — zero materiale
			# noi, terenul ramane unul. Tentele sunt tinta / media dalei ridicate
			# (~0.83, 0.81, 0.745): #D4957A -> (1.0, 0.72, 0.64), #9A6A5A ->
			# (0.73, 0.51, 0.47). Desertul de dincolo ramane nisip. A doua
			# trecere de lumina: ambele mai calde (riolitul -> 0.80, 0.50, 0.38),
			# solul de pe F iesea roz-gri (H 355-6, S 0,19-0,27).
			"terrain_alt_class": "rose_sandstone",
			"ground_zones": [
				# Fantana: acul de par are bratele la 22 m, groapa e intre ele si
				# pe umerii lor. 30 m acopera groapa si umarul de langa asfalt.
				{"from": 0.129, "to": 0.267, "max_m": 30.0, "fade_m": 12.0,
					# a doua trecere: 0.68/0.62 -> 0.64/0.50, gresie mai calda
					"tint": Color(1.0, 0.64, 0.50)},
				# Portile si stanca fortului: zigzagul urca pe FortRock (r 100 m),
				# stanca e in jurul lui, nu doar pe umar.
				{"from": 0.474, "to": 0.699, "max_m": 70.0, "fade_m": 30.0,
					"tint": Color(0.80, 0.50, 0.38)},
				# Coborarea G pe stanca de riolit goala si malul Devkund (G2):
				# brief §2 G/G2, bara G2 arata malul ca stanca roz, nu nisip.
				# Aceeasi tenta ca fortul; 40 m tin stanca pe umar si pe mal
				# fara sa inghita deserul de dincolo de lac.
				{"from": 0.699, "to": 0.910, "max_m": 40.0, "fade_m": 20.0,
					"tint": Color(0.80, 0.50, 0.38)},
			],
			# TROTUARUL: pe strazile orasului (A/B, D, H) fasia dintre asfalt si
			# case e lata de ~3 m si iesea nisip. Umarul existent se lateste
			# acolo la 3.2 m si poarta dala `alpine_granite` (pietre plate
			# asezate — citeste caldaram/lespezi de sus) in loc de pietris.
			# Tile 6 m: pietre de ~30 cm, care supravietuiesc mipmap-ului pe o
			# banda de 3 m (vezi SHOULDER_TILE). Culoarea = gresie bej-roz
			# stinsa (0.58, 0.50, 0.46) / media dalei (0.65, 0.61, 0.54).
			# Pedeapsa de offroad NU se schimba: `is_on_road` nu citeste umarul.
			"shoulder_texture": "res://assets/textures/classes/alpine_granite.png",
			"shoulder_color": Color(0.80, 0.84, 0.92),
			"shoulder_tile": 6.0,
			"shoulder_width_zones": [Vector3(0.906, 0.129, 3.2),
				Vector3(0.267, 0.474, 3.2)],
			# Trotuarul e DRUM (decizia dezvoltatorului, 30 sep 2026): fasia
			# pavata din ferestrele de mai sus nu mai taie viteza ca iarba.
			# Citita de `is_on_road` prin `_paved_shoulder_at`. AI-ul nu o
			# vede (linia lui vine din `lookahead_point`/`width_at_index`).
			"shoulder_zones_are_road": true,
			# APA (fantana C si lacul Devkund G2 impart materialul): verde-inchis,
			# intunecata, calma — bara C si G2. Fara cheile astea tema mostenea
			# implicitul Okinawei (REEF_SHALLOW turcoaz, spuma 0.75, creste 0.85,
			# scanteiere 0.55), de unde turcoazul si petele albe.
			# `water_glint` 0: petele deschise ramase pe apa verde erau
			# SCANTEIEREA (forma din fisurile dalei de detaliu), nu umbre si nu
			# ondulare — A/B masurat: umbre stinse, ripple 0.12 -> 0.04 si
			# lit_normal 0.35 -> 0.15 nu le-au miscat; glint 0.10 -> 0 le-a
			# sters. Luminile de pe apa vin de la candelele plutitoare (decor).
			# `water_deep_gain` 1.0: acelasi slot pe toata rampa; cu 0.75 celulele
			# de grila (7.9 m) mai putin adanci ieseau dreptunghiuri mai deschise.
			"water_shallow_slot": Palette.SEA_DEEP,
			"water_deep_slot": Palette.SEA_DEEP,
			"water_shore_slot": Palette.SEA_DEEP,
			"water_dim": 0.55,
			"water_desat": 0.35,
			"water_mul": Color(0.85, 1.0, 0.80),
			"water_deep_gain": 1.0,
			"water_foam": 0.0,
			"water_foam_mix": 1.0,
			"water_crest": 0.0,
			"water_band": 0.0,
			"water_glint": 0.0,
			"water_ripple": 0.08,
			"water_fresnel": 0.42,
			"water_fresnel_sharp": 3.5,
			"water_fresnel_color": Color(0.58, 0.44, 0.60),
			"water_view_lo": 1.0,
			"water_view_hi": 0.75,
			"water_view_ref": 0.60,
			"water_lit_rough": 0.10,
			"water_lit_fresnel": 0.80,
			"water_lit_spec": 0.60,
			"water_lit_normal": 0.25,
			"water_lit_wave_len": 1.2,
			"water_dusk_dim": 0.55,
		},
		"kyoto": {
			# Rampele de saritura (issue #610): Kyoto: lemn de machiya, cu buza in rosu shu (pe punte ia lemnul puntii).
			"ramp_style": {"body": "machiya_wood", "lip": "shu_red", "planks": true},
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["shiba_fence"],
			# KYOTO LA SFARSITUL LUI NOIEMBRIE, LA VARFUL TOAMNEI (docs/track_briefs/
			# kyoto.md §0.1, §4). Pasul 2 din §7: doar lumina, cerul, ceata si solul
			# de baza; kitul (machiya, artari, bambus), hero-urile si orizontul vin
			# cu POI-urile (§5). `decor` stins ca la Jodhpur/Fiordland: decorul se
			# pune manual pe POI. Lumina e FIXA, nu un ceas (brief §0): fara
			# DuskCycle, ca sa nu dubleze Jodhpur.
			#
			# SOARELE: 22 de grade, din SV (azimut ~225 busola), #FFD8A8. Harta lui
			# Kyoto ajunge in Godot fara oglindire (gx = x, gz = -y, vezi
			# tools/gen_kyoto_route.py), deci sursa la busola 180 - y_rot =>
			# y_rot = -45. Verificat pe directia de mers:
			# C (scena, spre S) il are in fata-dreapta (arțarii din rapa in
			# contralumina — intentia), F (spre V) il are in stanga-fata si
			# lumineaza fata de S a pavilionului, H (spre N) il are in spate-stanga
			# (pagoda luminata din fata). Se remasoara la fiecare redesenare a
			# traseului (memoria azimutul-soarelui-fata-de-drum).
			"sun_color": Color.html("FFD8A8"),
			"sun_energy": 1.0,
			"exposure": 1.0,
			"sun_rotation_deg": Vector3(-22, -45, 0),
			# POI F: fara stalpi de bordura / chevron in iaz (_skip_wet_marker).
			"markers_skip_water": true,
			# AMBIENT 0,35, albastru rece de cer: umbrele trag spre albastru, nu
			# spre negru (memoria umbra-fara-culoare-e-negru-mort).
			"ambient_color": Color.html("B4C8E6"),
			"ambient_energy": 0.35,
			# Cer limpede de toamna (aki-bare): #8DB8E8 sus -> #F2E2C2 la orizont.
			"sky_top": Color.html("8DB8E8"),
			"sky_horizon": Color.html("F2E2C2"),
			"sky_cover_alpha": 0.0,
			# BANDA DE ORIZONT (nov 2026, reteta Ha Long / MV / Machu Picchu):
			# dealurile din jurul bazinului, randate in Blender din
			# tools/blender/build_kyoto_sky_band.py si lipite pe cer de
			# `_sky_band_material`: Higashiyama la E (cupole joase, Hiei-zan in
			# spate), Kitayama la N (creste de cedri), Arashiyama la V (cele mai
			# rosii), la S bazinul cu acoperisuri de kawara si To-ji, cateva
			# pagode si temple mici pe poale. Padure amestecata, coroana cu
			# coroana, in culorile kitului (artari carmin / rosu-portocaliu /
			# ruginii, ginkgo, cedri). Planul 0: opt umeri de deal la 0,64-0,82 km
			# pe directiile camerei (sonda pe Track18.baked), sudul ramane deschis.
			# HAZE-ul randarii = `sky_horizon`. `below` = randul de jos al benzii
			# (#C2B397, campul olive pe jumatate in ceata, la ~150 m sub ochi).
			"sky_band": {
				"texture": "res://assets/textures/sky/kyoto_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("C2B397"),
			},
			# Ceata: pacla calda a unei dupa-amiezi senine, fog_end 340 (mai
			# limpede ca Jodhpur, 300).
			#
			# Cu banda (nov 2026), masurat pe capturi --gamecam:
			# - `fog_sky_affect` 0,10 -> 0: altfel ceata acopera banda.
			# - `fog_aerial` 0,3 (uscat, ca MV): ceata trage 30% din cerul din
			#   spate, adica din banda, nu din albastrul de sus.
			# - `fog` RAMANE pacla calda E9D6BC, deci NU e egal cu `below`, spre
			#   deosebire de MV. Pe Kyoto ce se lipeste de banda nu e campul de
			#   la -7,5 grade, ci umarul exterior al terenului la fog_max, care
			#   iese pe ecran (233, 220, 198) la 0,88 / 0,03: o fasie de pacla pe
			#   linia orizontului (era si inainte de banda). Banda pune picioarele
			#   dealurilor in ceata joasa de aceeasi culoare (MIST in script), deci
			#   fasia continua in ceata din vai. Cu ceata subtiata in banda (v5)
			#   aceeasi fasie iesea dunga alba intre teren si dealuri.
			"fog": Color.html("E9D6BC"),
			"fog_sky_affect": 0.0,
			"fog_aerial": 0.3,
			"fog_depth": true,
			"fog_begin": 100.0,
			"fog_end": 340.0,
			"fog_curve": 1.4,
			"fog_max": 0.85,
			# Umbre PORNITE, shadow_distance 90 (CLAUDE.md: prima setare de scurtat
			# daca device-ul nu tine 60 fps). La 22 de grade umbra are ~2,5x
			# inaltimea obiectului: umbrele lungi ale caselor si ale tulpinilor de
			# bambus pe drum sunt identitatea luminii (brief §4).
			"shadows": true,
			"shadow_opacity": 0.65,
			"shadow_distance": 90.0,
			"shadow_blur": 1.0,
			# GLOW STINS (26 oct 2026): Kyoto n-are niciun material emisiv (nicio
			# lampa, lumina e fixa de zi) si glow_hdr_threshold e 1.1, deci
			# lantul de downsample nu lumina nimic — era cost pur de fill rate
			# pe telefon, unde padurea cadea la 30 fps. Pistele cu lampi
			# (Jodhpur, Chongqing) il pastreaza.
			"glow": false,
			# SOLUL: pamant de padure cu muschi, olive cald. Sub decor se vede
			# pe versant; covorul de frunze din D vine din perechea a doua de
			# texturi (`terrain_alt_class` + `ground_zones`, mecanismul
			# Jodhpur): clasa `leaf_litter` ia tenta ei de clasa, deci zona
			# trage spre ruginiu-carmin. Muschiul de pe malul iazului NU e pe
			# teren: perechea a doua e una singura pe tema, deci `moss` ramane
			# pentru decor/prop-uri (de decis pe captura, pasul 9).
			"ground_tint": Color(0.46, 0.50, 0.28),
			"scarp_tint": Color(0.52, 0.48, 0.43),
			"scarp_slope_deg": 32.0,
			"scarp_fade_deg": 10.0,
			"hill_color": Color(0.30, 0.38, 0.22),
			"terrain_alt_class": "leaf_litter",
			"ground_zones": [
				# D (POI D runda 2): humus de frunze ruginiu-INCHIS sub coroane, cu
				# pete de muschi. Tenta veche (#DC8A4E, a clasei leaf_litter) iesea
				# nisip bej patat (captura r1): acum brun mai inchis decat covorul
				# rosu de pe drum, ca drumul sa se desparta de sol. ALFA < 1 =
				# pete de muschi (vezi `_build_terrain`, zona de sol): pe 1 - a
				# din pete solul revine la solul temei (oliv, muschi). Sta INAINTEA
				# zonei vechi D si are raza mai mare, deci aceea nu mai castiga
				# nicaieri (`zw > w` strict); stearsa la integrare. Pana la
				# iesirea de pe pod: fundul rapei Tsutenkyo e tot padure.
				{"from": 0.331, "to": 0.468, "max_m": 60.0, "fade_m": 18.0,
					"tint": Color(0.42, 0.21, 0.11, 0.4)},
				# C: rapa de sub scena Kiyomizu (POI C runda 2). Fundul ei e in
				# umbra peretelui de vest toata dupa-amiaza (soarele de 22° din SV),
				# deci lumina doar de ambientul albastru: solul oliv iesea TURCOAZ
				# si se citea ca apa printre artari. Covorul de frunze il trage in
				# ruginiu, si in umbra ramane brun-rosu („sub tine e rosu", §2.0).
				# r3: doar SUB buza (≥ 6 m sub puntea/coltul cel mai apropiat), ca
				# platoul lui C1 si incinta templului sa ramana pe solul temei.
				{"from": 0.258, "to": 0.314, "max_m": 80.0, "fade_m": 20.0,
					"under_road_m": 6.0, "tint": Color(0.82, 0.40, 0.20)},
			],
			# TROTUARUL de pe Yasaka-dori (POI A, runda 2, aprobat de
			# coordonator): fasia dintre bordura si fatadele machiya (peretele
			# la bordura + 3,4 m) iesea iarba inchisa. Mecanismul Jodhpur, fara
			# cod nou: umarul se lateste la 3,4 m pe fereastra startului (de pe
			# dreapta H, s ~ -80, pana la coltul lui B, s ~ 155) si poarta dala
			# `alpine_granite` (lespezi plate, citite caldaram de sus). Textura
			# umarului e pe TEMA, deci si umarul ingust de 1,3 m de pe restul
			# turului devine piatra in loc de pietris. `shoulder_zones_are_road`
			# NU se pune: trotuarul ramane in afara drumului (felinarele de
			# hartie, cu corp, stau pe el la bordura + 2,1). Latimea 4,0 > 3,4:
			# lespezile intra 0,6 m sub fatada, altfel ramanea o fasie de iarba.
			"shoulder_texture": "res://assets/textures/classes/alpine_granite.png",
			"shoulder_color": Color(0.80, 0.80, 0.80),
			"shoulder_tile": 6.0,
			# POI B (Sannenzaka): fereastra continua pe urcare pana la 0,200
			# (~15 m inaintea portii Niomon), cat tin randurile de machiya si
			# treptele de pe trotuarul din dreapta.
			"shoulder_width_zones": [Vector3(0.962, 0.200, 4.0)],
			# ORIZONTUL (kit int-a): dealurile Higashiyama in toamna, muntele
			# Arashiyama si banda de acoperisuri din pacla (`kyoto_horizon.glb`,
			# brief §5.4). Inelele stau sub fog_end 340 < FAR_PLANE 380 (memoria
			# efecte-de-fundal-cote-legate): ceata de 0,85 la 340 le topeste in
			# pacla calda, nu le taie. Scarile sunt legate de CADRU, nu de
			# dimensiunea din GLB: camera de joc (10 m sus) vede la distanta d
			# pana la ~10 + 0,092 d m peste drum, adica ~35-40 m la 300 m, deci
			# Arashiyama (70 m) intra la scara 0,5 si Higashiyama (45 m) la 0,7
			# (memoria inaltimea-obiectelor-si-camera). Fara umbra aruncata
			# (`_build_horizon` o stinge pe toate: caster-departat-fura-umbra).
			# Culorile raman pe atlas (petice rosii/aurii pictate pe verde-inchis;
			# o clasa de roca le-ar sterge): `horizon_class` gol.
			"horizon_model": "res://assets/models/kyoto/rocks/kyoto_horizon.glb",
			"horizon_picks": [["Higashiyama_A", "Higashiyama_B"],
				["Arashiyama_A"], ["FarRoofs_A"]],
			"horizon_class": "",
			# Inelele 3D (5 Higashiyama, 2 Arashiyama, 3 FarRoofs la 330-470 m,
			# ~17k triunghiuri pe LOD0, 10 instante) SCOASE din nov 2026: departarea
			# o da banda de orizont (`sky_band`), iar inelele, spalate de ceata de
			# 0,85, stateau ca dealuri-fantoma albe in fata dealurilor pictate
			# (capturile de la 0,28 si 0,88). `horizon_rings: []`, NU
			# `horizon_model` gol (ar porni siluetele de rezerva).
			"horizon_rings": [],
			"walls": false,
			# Balustrada de tablier pe viaducte (scena Kiyomizu, Tsutenkyo,
			# Togetsukyo), ca Chongqing: brief §2 „pe laturi scena are balustrada,
			# nu cazi decat pe capat", „de pe pod nu se cade". Fara ea, ProbeRace
			# (16 seed-uri, 8 masini) repunea 47 de masini la iesirea de pe pod
			# (frac 0.46): AI-ul taie interiorul arcului de dupa pod la 35 m/s si
			# iese pe marginea unui tablier fara parapet. Mesh-ul e placeholderul
			# CONCRETE din `_build_walls`; modulele de pod din kit il inlocuiesc.
			"deck_rails": true,
			# PUNTEA SCENEI KIYOMIZU (POI C): fata de lemn deschis cald (scandurile
			# clasei `wood`, ridicate spre hinoki) pe fasia inaltata 0,255-0,304,
			# trambulina de la capat din aceleasi scanduri, iar parapetul si
			# fusta tablierelor in lemn inchis in loc de beton. Inainte: asfalt pe
			# punte, fusta verde-oliv (`hill_color`), trambulina portocalie — „blocul
			# galben cu latura turcoaz" de pe esafodaj. Zero materiale noi: lemnul
			# deschis inlocuieste portocaliul trambulinei, lemnul inchis betonul.
			"wood_deck_ranges": [Vector2(0.255, 0.304)],
			"wood_deck_color": Color(1.35, 1.22, 1.08),
			"deck_color": Color(0.36, 0.25, 0.17),
			"kerbs": false,
			"cliffs": false,
			"decor": "none",
			"props": "forest",
			"hazard_model": "",
			"dust_color": Color(0.62, 0.56, 0.46),
			# Caldaram de oras vechi: gri cald, aproape neutru (ROAD_COLOR e
			# albastrui si sub ambientul rece ar iesi violet — lectia Jodhpur).
			"road_tint": Color(0.30, 0.29, 0.27),
			# Tunelul de torii (E'): pamant batatorit de poteca de pelerinaj.
			"branch_surface": "gravel",
			"branch_tint": Color(0.72, 0.64, 0.54),
			# APA (iazul pavilionului F, raul Katsura H): verde-inchis, calma,
			# `SEA_DEEP` (#2E5F6B), cu luciu de iaz (rugozitate mica — memoria
			# apa-iluminata-v12: lumina se vede doar pe o apa lucioasa). Chei
			# luate de la Jodhpur (aceeasi apa calma, fara spuma), de retuat pe
			# captura la pasul 9. Runda 2: iazul iesea gri-pal (Fresnel din chase cam
			# reflecta cerul pe toata suprafata) => Fresnel 0,22, culoare de Fresnel
			# verde-inchis, dim mai mare.
			"water": false,
			"water_shallow_slot": Palette.SEA_DEEP,
			"water_deep_slot": Palette.SEA_DEEP,
			"water_shore_slot": Palette.SEA_DEEP,
			"water_dim": 0.45,
			"water_desat": 0.05,
			"water_mul": Color(0.60, 0.92, 0.82),
			"water_deep_gain": 1.0,
			"water_foam": 0.0,
			"water_foam_mix": 1.0,
			"water_crest": 0.0,
			"water_band": 0.0,
			"water_glint": 0.0,
			"water_ripple": 0.06,
			"water_fresnel": 0.22,
			"water_fresnel_sharp": 3.5,
			"water_fresnel_color": Color(0.20, 0.34, 0.36),
			"water_view_lo": 1.0,
			"water_view_hi": 0.75,
			"water_view_ref": 0.60,
			"water_lit_rough": 0.06,
			"water_lit_fresnel": 0.35,
			"water_lit_spec": 0.60,
			"water_lit_normal": 0.20,
			"water_lit_wave_len": 1.4,
		},
		"monumentvalley": {
			# Rampele de saritura (issue #610): Monument Valley: gresia mesei, cu buza din calota ei.
			"ramp_style": {"body": "mv_sandstone", "lip": "mv_cap"},
			# MONUMENT VALLEY, DUPA-AMIAZA TARZIE (docs/track_briefs/monument_valley.md
			# §0.1, §4). Pasul 1-2 din §7: lumina, cerul, solul, clasa de gresie si
			# fundalul provizoriu. Decorul procedural e doar rar (props
			# `monumentvalley`: bolovani + tufe uscate, fara saguaro); reperele (turnurile
			# Mittens, post de negot) sunt DecorManual pe POI.
			#
			# SOARELE: 18 grade, din VSV. Unghiul real vine din
			# `custom_sun_rotation_deg` al pistei (se remasoara la fiecare redesenare a
			# traseului); cel din tema e doar implicitul (-18, -70, 0).
			"sun_color": Color.html("FFD2A0"),
			"sun_energy": 1.0,
			# DE CALIBRAT: 1.0 e un punct de pornire, NU 1.30 din desert (acolo
			# valoarea e masurata pe nisip auriu cu soare de 42 grade). Se masoara
			# gresia si asfaltul pe captura --gamecam (memoria
			# monocromia-se-masoara-dupa-remap).
			"exposure": 1.0,
			"sun_rotation_deg": Vector3(-18, -70, 0),
			# AMBIENT rece: umbrele lungi trag spre albastru, nu spre negru (memoria
			# umbra-fara-culoare-e-negru-mort).
			"ambient_color": Color.html("A9BEDD"),
			"ambient_energy": 0.30,
			# Cer albastru adanc sus, cald la orizont (brief §4).
			"sky_top": Color.html("3F79C9"),
			"sky_horizon": Color.html("F1D3AA"),
			"sky_cover_alpha": 0.0,
			# BANDA DE ORIZONT (nov 2026, reteta Ha Long pe prima pista de USCAT):
			# podisul rosu cu mese, butte-uri si ace la 0,5-15 km, randat in Blender
			# din tools/blender/build_monument_sky_band.py si lipit pe cer de
			# `_sky_band_material`. HAZE-ul randarii = `sky_horizon` de mai sus.
			# Podeaua benzii e acelasi nisip ca terenul jocului, luminat de acelasi
			# soare: marginea ei de jos iese #7B5038 in textura, adica
			# (169, 100, 59) pe ecran, cat nisipul jocului (172, 97, 58) — de aceea
			# nu e dunga intre teren si banda. `below` = acel ultim rand.
			"sky_band": {
				"texture": "res://assets/textures/sky/monumentvalley_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("7B5038"),
			},
			# Ceata 120 -> 360 m. fog_end 360 < ChaseCamera.FAR_PLANE 380 (memoria
			# efecte-de-fundal-cote-legate).
			#
			# Cu banda (nov 2026), masurat pe capturi --gamecam:
			# - `fog_sky_affect` 0: altfel ceata acopera banda (pata uniforma).
			# - Ceata NU mai e un portocaliu-pal (#D9A57A): cu el terenul se oprea
			#   la 360 m intr-un zid de (231, 178, 125) si banda ar fi stat deasupra
			#   ca un tapet. Acum departarea se spala spre PODEAUA benzii: `fog` =
			#   culoarea ei de jos (#7B5038), deci terenul cetos are culoarea pe
			#   care o continua banda, si orizontul il face banda (care se topeste
			#   in HAZE).
			# - `fog_aerial` 0,3, nu 1,0 ca pe Ha Long: ceata citeste cerul din harta
			#   de radianta ESTOMPATA, iar estomparea amesteca albastrul de sus in
			#   directiile de sub orizont — la 1,0 terenul de la 200-300 m iesea mov
			#   (163, 113, 95) sub podeaua rosie a benzii, o dunga vizibila de pe
			#   cornisa. La 0,5 (168, 110, 80), la 0,3 (169, 107, 76): sub prag.
			# - `fog_max` 0,85 (era 0,62): la FAR_PLANE terenul e aproape tot banda,
			#   deci taietura de la 380 m nu se vede; Mittens raman citibili de pe
			#   coama (~55% ceata la 300 m).
			"fog": Color.html("7B5038"),
			"fog_sky_affect": 0.0,
			"fog_aerial": 0.3,
			"fog_depth": true,
			"fog_begin": 120.0,
			"fog_end": 360.0,
			"fog_curve": 1.4,
			"fog_max": 0.85,
			# Umbre PORNITE, shadow_distance 90 (CLAUDE.md: prima setare de stins
			# pe device). La 18 grade umbra are ~3x inaltimea obiectului.
			"shadows": true,
			"shadow_opacity": 0.65,
			"shadow_distance": 90.0,
			"shadow_blur": 1.0,
			# Nisipul campiei: TILE_TERRACOTTA citit ca culoare de pornire (#C4784F
			# in brief), de impins spre rosu prin tenta dupa captura.
			"ground_tint": Color(0.80, 0.36, 0.20),
			"hill_color": Color(0.54, 0.29, 0.20),
			# Drumul de pamant (Valley Drive): rosu-portocaliu (brief §4). Pista
			# declara `custom_dirt_ranges` pe C-G; grip-ul vine din `loose_grip`.
			"dirt_road_tint": Color(0.62, 0.46, 0.38),
			"loose_grip": 7.0,
			"dust_color": Color(0.82, 0.42, 0.25),
			# Asfaltul US-163: linie dubla galbena, nu placute albe (brief §4).
			"center_line_double_yellow": true,
			# Rampa G2 ia culoarea drumului de pamant, nu portocaliul aprins.
			"kicker_dirt_color": true,
			# Decor manual cu mii de piese: discurile de contact memoreaza amprenta
			# per (mesh, transformare relativa), iar vegetatia de talie mica primeste
			# discuri PLANE (`prop_contact_flat`: o cota de sol, nu cercul de 11).
			# Vezi `_prop_foot_radius` / `_build_prop_contact`.
			"prop_foot_cache": true,
			# Contact MOALE (implicit pe toate temele, mai putin desert): un disc per
			# pata, marginea se topeste radial. Culoarea ramane maroul de aici, cel
			# validat pe Track19 (celelalte teme o iau din `ground_tint`).
			"prop_contact_tint": Color(0.04, 0.012, 0.006),
			# Gardul de sarma e o LINIE, nu un punct: discurile lui (raza plafonata)
			# se inlantuie si se inmultesc in placa neagra pe toata lungimea.
			"prop_contact_skip": ["wire_fence"],
			"prop_contact_flat": ["sagebrush", "rabbitbrush", "tumbleweed", "yucca", "wire_fence",
				"juniper", "telegraph_pole"],
			# Scurtatura Dunele (G'): nisip rosu, SAND implicit.
			"branch_tint": Color(0.80, 0.50, 0.34),
			# Gresia: clasa NOUA `mv_sandstone` (Palette) pe falezele trecatorii, pe
			# arc, pe bolovanii care cad si pe siluetele de orizont. `rock`,
			# `red_valley_tuff` & co raman neatinse: alte piste, aceeasi dala.
			"rock_class": "mv_sandstone",
			"rockfall_class": "mv_sandstone",
			# ORIZONT: `monumentvalley/rocks/horizon_mesas.glb` (brief §5.4 / kit §1.8),
			# volume inchise cu noduri copii directe ale radacinii: EagleMesa_A,
			# BrighamsTomb_A, Stagecoach_A, KingOnThrone_A, Spires_A, FarMesa_A/B.
			# Fara umbra aruncata (`_build_horizon` o stinge: caster-departat-fura-
			# umbra) si fara coliziune (PROP_COLLISION "none"). Inelele stau sub
			# fog_end 360 < FAR_PLANE 380 (memoria efecte-de-fundal-cote-legate), iar
			# scarile tin varfurile sub tavanul cadrului la distanta lor: camera
			# vede cel mult 10 + 0,092 x d metri peste drum (d = 250 -> 33 m,
			# d = 300 -> 38 m; Brigham 36,7 m si Spires 34 m sunt cele inalte).
			#
			# Clasa: `mv_sandstone` pe tot nodul. Orizontul e O SINGURA suprafata
			# (1 material) fara noduri `_Rock`/`_Cap` separate, deci calota palida nu
			# se poate scutura de clasa; la 190-340 m sub ceata nu se vede.
			"horizon_model": "res://assets/models/monumentvalley/rocks/horizon_mesas.glb",
			"horizon_class": "mv_sandstone",
			# Inelele 3D (Stagecoach/King/Spires la 190-260 m, Eagle/Brigham/FarMesa
			# la 250-340 m) sunt SCOASE din nov 2026: departarea o da banda de
			# orizont, cu mese pana la 15 km. In fata ei inelul departat citea ca un
			# gard continuu de prisme cetoase (captura de pe coama), iar ceata spre
			# podeaua benzii le facea fantome. Lista goala, NU `horizon_model` gol
			# (acela porneste siluetele de rezerva). Reperele apropiate (Mittens,
			# Merrick, mesele trecatorii) sunt DecorManual si raman.
			"horizon_rings": [],
			# Arcul E': kitul are propriul (`sandstone_arch.glb`, golul masurat
			# 15,45 m x 8,95 m — docs/asset_briefs/monumentvalley_inventory.md). Clasa
			# pe PARTI: peretele si grohotisul pe gresie, calota ramane pe atlas (vezi
			# `_build_arch`; acelasi motiv ca `WorldProp.MV_ROCK_*`). Celelalte teme nu declara cheile: raman pe `rock_arch.glb`.
			"arch_model": "res://assets/models/monumentvalley/rocks/sandstone_arch.glb",
			"arch_classes": {"Arch_Rock": Palette.TRI_PREFIX + "mv_sandstone",
				"Arch_Scree": Palette.TRI_PREFIX + "mv_sandstone",
				"Arch_Cap": Palette.TRI_PREFIX + "mv_cap"},
			"walls": false,
			"kerbs": false,
			"cliffs": true,
			# Faleze doar in defileu (E): valea deschisa n-are zid pe marginea drumului.
			"cliffs_gorge_only": true,
			"decor": "bands",
			"props": "monumentvalley",
			"hazard_model": "",
			"water": false,
		},
		"forest": {
			"ground_tint": Color(0.45, 0.72, 0.33), # verde viu, nu pastel
			"sky_top": Color(0.22, 0.48, 0.9),
			"sky_horizon": Color(0.72, 0.87, 1.0),
			"fog": Color(0.78, 0.88, 0.98),
			"fog_aerial": 0.35,
			"hill_color": Color(0.3, 0.56, 0.27),
			"sun_color": Color(1.0, 0.97, 0.88),
			"sun_energy": 1.25,
			"exposure": 1.0,
			"ambient_color": null, # null = ambient din cer
			"fog_depth": false,
			"fog_density": 0.0035,
			"horizon_model": "", # "" = siluete de rezerva (sfere turtite)
			"walls": true,
			"cliffs": false,
			"decor": "scatter",
			"props": "forest",
			"hazard_model": "", # "" = excavator
			"dust_color": null, # null = derivat din ground_tint
			"water": false,
		},
		# --- Muntele de vara (pista Alpii) ---
		#
		# Nu e "forest cu alt cer". Diferentele care conteaza, toate din lumea
		# reala si toate verificabile pe un snapshot:
		#
		# 1. AERUL E SUBTIRE. La altitudine cerul e mai adanc si mai rece la
		#    zenit, iar ceata e albastruie (imprastiere Rayleigh pe distanta),
		#    nu alb-laptoasa ca la nivelul marii. De aceea fog e mai albastru
		#    decat cerul de la orizont, invers decat la desert.
		# 2. UMBRELE SUNT RECI. Ambientul vine din CULOARE, nu din cer, exact
		#    din motivul masurat pe insula: cerul singur trage tot verdele spre
		#    cenusiu. Culoarea aleasa e bounce-ul de pe pajiste — verde palid
		#    cald, nu gri.
		# 3. VERDELE E DE PAJISTE ALPINA, nu de padure tropicala: mai galben si
		#    mai putin saturat decat "forest" (#73B854 fata de un verde crud),
		#    fiindca iarba de munte in august e uscata la varf.
		#
		# sun_energy 1.15 si nu 1.25 ca la forest: aici soarele bate pe un
		# teren care URCA, deci flancurile orientate spre lumina primesc
		# incidenta mai buna si se supraexpun la aceeasi energie. Diferenta
		# e vizibila pe umarul masivului, unde panta e de 35-40%.
		"alpine": {
			# Rampele de saritura (issue #610): Alpii: granit, cu buza de zapada batatorita.
			"ramp_style": {"body": "alpine_granite", "lip": "snow"},
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["stream_bridge", "mountain_tunnel"],
			# Pajiste de munte in august, NU gazon: verdele lui "forest"
			# (0.45, 0.72, 0.33) iesea fluorescent pe prima randare — e acordat
			# pentru o padure in umbra, iar aici cade pe pante intregi luminate
			# direct. Coborat in saturatie si impins spre galben-oliv, adica
			# spre iarba uscata la varf. Verificabil pe captura de sus: masa
			# verde trebuie sa citeasca a fan tanar, nu a masa de biliard.
			"ground_tint": Color(0.44, 0.60, 0.31),
			# Cer de altitudine: zenit adanc, orizont palid si RECE.
			"sky_top": Color(0.16, 0.42, 0.86),
			"sky_horizon": Color(0.74, 0.86, 0.97),
			# Ceata albastruie — vezi punctul 1 de mai sus.
			"fog": Color(0.72, 0.83, 0.94),
			"fog_aerial": 0.35,
			"hill_color": Color(0.36, 0.56, 0.38),
			"sun_color": Color(1.0, 0.97, 0.90),
			"sun_energy": 1.15,
			"exposure": 1.0,
			"ambient_color": Color.html("C8D8B8"),
			"ambient_energy": 0.26,
			# Ceata de ADANCIME, ca la desert si insula: de pe platou vezi pana
			# in vale, iar crestele de fundal trebuie sa se piarda progresiv,
			# nu sa fie taiate de un plan de ceata uniform.
			"fog_depth": true,
			# Crestele de fundal (#225): un singur model, folosit la scari si
			# rotatii diferite de inelele de orizont. Are deja benzile pictate
			# in sloturi — padure la poale, granit la mijloc, zapada peste
			# 38 m — deci silueta ADUCE cu ea povestea de altitudine, fara
			# niciun cost de material.
			"horizon_model": "res://assets/models/rocks/mountain_peak.glb",
			# Un singur nod in GLB, deci acelasi nume pe toate inelele. Varietatea
			# vine din scara si din rotatie, nu din forme diferite — la 300 m si
			# prin ceata, doua siluete rotite 90° citesc ca doi munti.
			"horizon_picks": [["MountainPeak"], ["MountainPeak"],
				["MountainPeak"]],
			# DOUA clase pe prefix de nod, nu una pe tot modelul si nu atlasul.
			#
			# Istoric: `horizon_class: "rock"` (implicitul) intindea gresia
			# canionului peste tot varful si crestele ieseau portocalii; apoi
			# `horizon_class: ""` lasa atlasul, cu benzile pictate in sloturi —
			# padure/granit/zapada — dar benzile erau culori UNIFORME cu granita
			# dura pe fete, si muntii citeau a carton langa stancile de drum
			# deja texturate cu `alpine_granite`. Din august 2026 GLB-ul e spart
			# pe doua noduri (vezi build_alpine_nature.py): corpul primeste
			# granitul stancilor de langa sosea, calota primeste zapada masei de
			# avalansa. Aceeasi piatra in fundal si in prim-plan. Padurea de la
			# poale ramane tenta de vertex color, deci nu are nevoie de nod.
			"horizon_classes": {"MountainPeak": "tri:alpine_granite",
				"PeakSnow": "tri:snow"},
			# Inele PROPRII: varful e de trei ori cat un butte de desert, deci
			# vrea distanta mai mare si numar mai mic. Degajarea de 150-210 m e
			# masurata contra esecului: cu cea implicita (95 m pe inelul
			# apropiat) niciuna din cele 10 siluete n-a incaput pe o pista de
			# 535x400 m. Scarile RAMAN mici (0.8-1.4): la 92 m nominal, un varf
			# la scara 2.4 ar fi un zid de 220 m care inghite tot cerul.
			# Cotele astea sunt LEGATE INTRE ELE — se schimba impreuna sau
			# deloc:
			#   ChaseCamera.FAR_PLANE = 380 m  <- plafonul absolut; orice
			#     silueta dincolo e taiata din frustum.
			#   fog_end = 370 m                <- ce nu inghite ceata.
			#   inelele: 190 -> 355 m          <- incap sub amandoua.
			# Prima incercare le pusese la 300-500 m: 13 siluete asezate
			# corect si ZERO vizibile, taiate de ceata la 250 si de camera
			# la 380.
			# Degajarea a mai coborat o data, tot din masuratoare: la 120/145/165
			# treceau 8 din 13 (pista are 535x400 m, deci sectoarele dinspre
			# lungimea ei n-aveau unde sa puna un varf). La 95/115/140 intra
			# toate 13. Nu e o slabire a regulii — un varf de fundal la 95 m de
			# sosea e tot dincolo de orice banda de decor (far se opreste la
			# 58 m), deci nu se poate ciocni cu nimic.
			"horizon_rings": [
				{"near": 190.0, "far": 240.0, "count": 4, "scale": 0.80,
					"clear": 95.0, "picks": ["MountainPeak"]},
				{"near": 240.0, "far": 300.0, "count": 5, "scale": 1.05,
					"clear": 115.0, "picks": ["MountainPeak"]},
				{"near": 300.0, "far": 355.0, "count": 4, "scale": 1.30,
					"clear": 140.0, "picks": ["MountainPeak"]},
			],
			# Ceata merge pana aproape de planul camerei: intr-un peisaj alpin
			# distanta mare E subiectul, iar la 250 m crestele nu existau
			# pentru ochi. Vezi _build_environment.
			"fog_begin": 130.0,
			"fog_end": 370.0,
			# DRUM DE MUNTE DESCHIS, nu pista de curse.
			#
			# Restul lumii primeste gard rosu continuu pe exterior; aici NU. Un
			# drum alpin care traverseaza pasuni si platouri n-are parapet pe
			# toata lungimea lui, iar panglica rosie taia exact senzatia pe care
			# o cere pista: esti sus, in gol, si nimic nu te tine.
			#
			# `walls: false` scoate SI coliziunea, deliberat — asta e chiar
			# cererea: masina poate iesi pe pasune, poate lua o linie larga, poate
			# rata un viraj si continua pe iarba (lenta, 45%) in loc sa se
			# lipeasca de un zid invizibil. Regimul de risc ramane declarat in
			# teren, nu in bariere: unde caderea chiar conteaza — cornisa
			# traversarii, rapa de sub fly-off — o face `_ravines()`, iar
			# RespawnZone repune masina care cade in gol.
			#
			# Consecinta pe _rail_segments(): stalpii de RAIL_POSTS de pe cornisa
			# se adunau in _build_walls(), care acum nu mai ruleaza, deci dispar
			# odata cu gardul. Nu e o pierdere — rolul lor era sa marcheze
			# EXCEPTIA intr-un tur cu gard peste tot; fara gard, exceptia e
			# regula si marcajul n-ar mai spune nimic.
			"walls": false,
			# Bordurile rosu-alb pleaca odata cu gardul, si e aceeasi decizie:
			# amandoua spun „circuit", iar pista asta vrea sa spuna „drum".
			# Vezi _build_kerbs.
			"kerbs": false,
			"cliffs": false,     # flancurile masivului sunt teren, nu faleze de canion
			"decor": "bands",
			"props": "alpine",
			# ZAPADA PE CREASTA: mecanismul "inland_tint" al insulei, intors.
			#
			# Acolo verdele venea PESTE o cota (plaja jos, vegetatie sus); aici
			# albul vine peste o cota mult mai sus. E acelasi cod si aceeasi
			# cheie — vezi _build_terrain — fiindca intrebarea e identica: "de
			# la ce inaltime terenul isi schimba materialul?".
			#
			# 72 m NU e ales din ochi, e MASURAT cu tools/ProbeAlpineTerrain:
			# platoul drumului sta la 63.2 m, terenul urca la 104.2 m, dar
			# distributia de cote e ascutita — doar 0.67% din suprafata trece
			# de 70 m, si 0.48% de 78 m. Prima incercare la 78 punea zapada pe
			# 0.48% din lume, adica doua pete cat o moneda pe o captura de sus.
			#
			# 72 pastreaza garda de 9 m peste cel mai inalt asfalt (zapada nu
			# atinge pista, ceea ce ar fi absurd in august) si dubleaza flancul
			# alb. Peste asta, `snow_fade` mai lat (18 m) face ca trecerea sa
			# ocupe ea insasi o bucata de munte: la altitudine limita zapezii nu
			# e o linie, e o zona in care petice albe coboara pe vaiugi.
			"snow_line": 72.0,
			"snow_fade": 18.0,
			"snow_tint": Palette.color(Palette.FOAM_WHITE),
			# ZAPADA PE ASFALT: petice, nu un strat.
			#
			# Terenul isi ia albul de la o COTA (snow_line, 72 m) — asa se
			# comporta o limita de zapada pe munte. Soseaua nu poate folosi
			# aceeasi regula: cel mai inalt asfalt sta la 63 m, adica sub linie,
			# deci pe cota drumul ar ramane negru pe tot turul. Si e corect ca
			# regula: un drum e DESZAPEZIT si CALCAT de roti, deci pastreaza
			# petice acolo unde plugul si traficul n-au ajuns, nu un strat
			# continuu care urmeaza cota.
			#
			# De aceea peticele de aici sunt un tipar de ZGOMOT modulat de
			# altitudine: exista peste tot, dar se indesesc cu inaltimea. Jos in
			# sat (0 m) asfaltul e curat, pe culme (63 m) e patat serios — adica
			# exact povestea pistei, "un tur = o urcare", spusa si de suprafata
			# pe care conduci.
			#
			# ZAPADA DE PE DRUM INCEPE UNDE INCEPE CEA DE PE TEREN, si asta e o
			# corectie facuta pe captura, nu pe tabel.
			#
			# Primele doua versiuni derivasera cotele din profilul SOSELEI (sonda
			# de cote: min -0.4 · mediana 38.2 · max 107.8 m) si porneau albul de
			# la 20 m. Cifrele erau masurate corect si rezultatul era gresit: la
			# fractia 0.30 drumul iesea deja cenusiu prin PASUNE VERDE, fara un
			# fulg de zapada in tot cadrul. Zapada pe asfalt intr-o lume fara
			# zapada nu se citeste ca zapada, se citeste ca beton decolorat.
			#
			# Cotele sunt acum LEGATE de linia zapezii terenului (`snow_line` 72,
			# `snow_fade` 18 — deci terenul se albeste intre 72 si 90 m):
			#   80 m  primele petice pe asfalt, cand pe margini deja e alb
			#   105 m densitate maxima, pe cel mai inalt asfalt masurat
			# Drumul ramane cu o intarziere fata de teren, si asta e chiar
			# adevarul fizic: un drum e batatorit si deszapezit, deci se albeste
			# mai tarziu si mai putin decat pajistea de langa el.
			#
			# Daca se muta `snow_line`, se muta si astea — sunt aceeasi poveste
			# spusa pe doua suprafete.
			"road_snow_low": 80.0,
			"road_snow_high": 105.0,
			# Cat de ALB iese un petic la cota maxima (nu cat de des apare — de
			# desime se ocupa pragul din _road_snow_weight). 0.85 face peticul
			# sa fie zapada adevarata acolo unde e; ce tine linia de curs
			# citibila nu e paloarea lui, ci faptul ca sta pe margini si ca
			# banda de rulare ramane curata (style_bible §1).
			"road_snow_amount": 0.85,
			"road_snow_tint": Palette.color(Palette.FOAM_WHITE),
			# BANDA DE STANCA dintre pajiste si zapada.
			#
			# Un munte adevarat are trei etaje, si lipsea cel din mijloc: pana
			# la #229 terenul trecea direct din verde in alb, deci masivul
			# citea ca un deal cu glazura. Cu masivul central urcat la 154 m
			# (de la 104), etajul lipsa a devenit vizibil de pe drum, nu doar
			# dintr-o captura de sus — de la 60 m in sus, pe cornisa, ai un
			# perete de iarba unde ar trebui sa fie piatra.
			#
			# 46 m e cota de la care iarba se rareste. NU e aleasa rotund: pe
			# traversare soseaua urca de la 54 la 63 m, deci o linie mai sus ar
			# fi lasat exact bucata pe care o conduci tot verde, iar una mai
			# jos ar fi impietrit si pasunea din vale (care sta sub 40 m).
			# Trecerea larga (20 m) e din acelasi motiv ca la zapada: la munte
			# limita padurii e o zona, nu o linie.
			#
			# Culoarea NU e Palette.ROCK_LIGHT, si asta e o abatere declarata:
			# slotul ala e #C18446, gresie calda de canion („maro", scrie chiar
			# in palette.gd), iar prima incercare a facut din masivul alpin o
			# duna portocalie — se vede in captura de sus. Granitul din foaia
			# de referinta a kitului e #8A8980, gri-verzui rece.
			#
			# Se pune ca nuanta de TEMA, nu ca slot nou in atlas: e o culoare
			# de vertex peste terenul care are deja textura de clasa, deci nu
			# adauga niciun material — exact conditia din CLAUDE.md. Un slot
			# nou ar fi insemnat regenerarea atlasului si recalibrarea
			# expunerii pentru toate pistele.
			"rock_line": 46.0,
			"rock_fade": 20.0,
			"rock_band_tint": Color.html("8A8980"),
			# IARBA DENSA pe marginea drumului (prototip TrackGrass): pajistea
			# alpina e pista pe care firele vizibile vand cel mai mult lumea.
			# Plafonul e sub rock_line (46): iarba se rareste si dispare INAINTE
			# ca terenul sa devina piatra, nu exact pe linia lui.
			"dense_grass": true,
			"dense_grass_max_y": 42.0,
			# Granit ADEVARAT, nu o nuanta peste gresie.
			#
			# Pana la texturile PolyHaven, muntele imprumuta roca de canion si o
			# racea cu `rock_tint` — o compensare peste doua straturi calde
			# (textura de gresie + vertex colors coapte), calibrata in doi pasi
			# pe captura ca sa nu iasa portocalie. Functiona, dar era un filtru
			# de culoare peste piatra gresita.
			#
			# `rock_class` inlocuieste mecanismul cu unul mai simplu: sisturi
			# stratificate reale, gradate spre paleta. Nuanta ramane in cod
			# (`rock_tint`) pentru orice lume care vrea gresie colorata altfel,
			# dar aici nu mai e nevoie de ea — piatra e deja piatra de munte.
			"rock_class": "alpine_granite",
			"hazard_model": "res://assets/models/vehicles/timber_sled.glb",
			"hazard_roll": false, # o sanie nu se rostogoleste (vezi barca sabani)
			"dust_color": Color(0.62, 0.58, 0.44), # pamant de pajiste, nu nisip
			# Nu exista MARE pe pista asta, dar exista un canal cu apa (paraul
			# din vale, vezi Track09._channel_specs): steagul de mai jos ramane
			# false, iar apa de canal se construieste separat.
			"water": false,
			# Apa de munte, nu laguna. Fara sloturile astea, `_sea_color` ar
			# folosi recif+larg (turcoaz tropical) si paraul iesea o lagunca
			# intre brazi — asa arata prima randare in snapshots/alpii.png.
			#
			# Nu se aloca sloturi noi in atlas. Prima incercare a fost
			# CONCRETE + ROCK_DARK si a iesit un ghetar: CONCRETE e #C8BDA9,
			# adica un bej CALD (r > g > b) — de aproape nu se mai citea ca
			# apa, ci ca prundis. PAINTED_METAL (#7692A8) e singurul
			# albastru-cenusiu rece din paleta si e exact culoarea unei ape de
			# munte; adancul ramane SEA_DEEP (#2E5F6B), care nu e tropical prin
			# el insusi — turcoazul venea din REEF_SHALLOW.
			#
			# CAR_BLUE ar fi fost mai saturat, dar sloturile 14..16 sunt
			# rezervate masinilor tocmai ca ele sa "sara" din decor.
			"water_shallow_slot": Palette.PAINTED_METAL,
			"water_deep_slot": Palette.SEA_DEEP,
			# Poteca scurtaturii: pamant batatorit, nu nisip coraligen umed.
			# Pietrisul e textura care exista si care se potriveste — o poteca
			# de pasune calcata de vaci si de roti E pamant cu pietre, iar
			# granulatia ei se citeste ca "nu mai esti pe asfalt" din mers.
			"branch_tint": Color(0.52, 0.44, 0.30),
			"branch_texture": "res://assets/textures/surface_gravel.png",
			# ...si reteta „drum de tara" (fagase, brazda de iarba, margini
			# zdrentuite, smocuri): pana aici banda era o panglica plata in
			# nuanta de mai sus, si de la 20 m se citea ca un dreptunghi maro
			# lipit peste pajiste. Un nod TrackBranch poate suprascrie reteta
			# (`surface`), tema da doar implicitul lumii.
			"branch_surface": "dirt_road",
		},
		# --- Insula de recif (pista Okinawa) ---
		#
		# Culorile sunt sloturile insulare din paleta (17-23), ca sa nu existe
		# doua adevaruri despre "ce inseamna turcoaz".
		#
		# sun_energy e CALIBRAT prin masurare, ca la desert: la 1.10 nisipul iesea
		# #CDC3AF fata de tinta #E9DCC0 (rosu cu 28/255 sub), la 1.50 iese #DED5C1
		# — eroare maxima 11/255, sub pragul de 12 din style_bible §5.
		#
		# S-a folosit sun_energy, NU exposure, si asta conteaza: expunerea ar fi
		# ridicat si apa, care era deja pe tinta. Soarele atinge doar suprafetele
		# iluminate, iar apa e unshaded — deci e singura parghie care misca
		# nisipul fara sa strice marea.
		#
		# Daca se schimba ambientul sau unghiul soarelui, REIA masuratoarea:
		#   godot --path . res://tools/Snapshot.tscn -- --track=1 --size=300
		# si compara nisipul cu #E9DCC0.
		"island": {
			# Rampele de saritura (issue #610): Okinawa: mal de recif/calcar, cu buza de scanduri de barca.
			"ramp_style": {"body": "ok_limestone", "lip": "wood"},
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["fence_ranch"],
			"ground_tint": Palette.color(Palette.CORAL_SAND),
			"sky_top": Color(0.20, 0.50, 0.88),
			"sky_horizon": Color(0.80, 0.92, 0.95), # palid marin, nu auriu ca desertul
			"fog": Color(0.82, 0.91, 0.93),
			"fog_aerial": 0.35,
			"hill_color": Palette.color(Palette.TROPICAL_GREEN),
			"sun_color": Color(1.0, 0.97, 0.92),
			"sun_energy": 1.50,
			"exposure": 1.0,
			# Ambient din CULOARE, nu din cer — desi rationamentul initial spunea
			# invers.
			#
			# Prima versiune folosea ambient din cer, pe motiv ca pe o insula
			# lumina indirecta chiar vine din cer si din apa. Plauzibil, si gresit:
			# masurat pe prima randare, nisipul coraligen iesea #C0C8D9 in loc de
			# #E9DCC0 — albastru-cenusiu, cu rosul cu 41/255 sub tinta si albastrul
			# cu 25 peste. Exact esecul documentat la desert (vezi
			# _build_environment), doar ca acolo fusese prins din masuratoare, iar
			# aici l-am reintrodus din rationament.
			#
			# Culoarea e bounce-ul de pe nisip coraligen: mai deschis si mai putin
			# auriu decat cel de desert (#E2B77A), fiindca si nisipul e mai alb.
			"ambient_color": Color.html("EADFC8"),
			"ambient_energy": 0.22,
			# Ceata de adancime, ca la desert: marea se pierde in orizont la o
			# distanta cunoscuta, iar camera poate taia fix acolo.
			"fog_depth": true,
			# Insulele de fundal (#107). Trei siluete DELIBERAT diferite ca
			# forma, nu trei marimi ale aceleiasi movile: rolul lor e orientarea
			# (style_bible §7), deci "sunt langa insula cu doua varfuri" trebuie
			# sa fie o informatie reala. Inelul apropiat primeste insula joasa,
			# cel departat conul — silueta cea mai citibila sta cel mai departe.
			"horizon_model": "res://assets/models/effects/horizon_island.glb",
			"horizon_picks": [
				["Island_Low", "Island_Ridge"],
				["Island_Ridge", "Island_Peak"],
				["Island_Peak", "Island_Ridge"],
			],
			"horizon_class": "coral_rock",
			# Insula nu e o plaja pana in varf. Referinta (okinawa_v2.png) are
			# nisip doar pe fasia batuta de valuri; tot ce urca dincolo de ea e
			# verde — sat, terase, creasta. Fara asta, cadrul din masina arata o
			# campie de nisip cu cateva prop-uri pe ea, si nicio densitate de
			# palmieri n-o repara: pata de fundal e a TERENULUI, nu a decorului.
			#
			# Costa zero triunghiuri (e vertex color pe grila care exista deja) si
			# se aplica dupa INALTIMEA FATA DE MARE, nu dupa distanta pana la apa:
			# plaja e, prin definitie, fasia joasa. Digul de start ramane nisip
			# fiindca e la +1.6 m, creasta iese verde fiindca e la +29.
			"inland_tint": Palette.color(Palette.TROPICAL_GREEN),
			"inland_strength": 0.85,
			"walls": true,       # doar pe sectiunile inaltate — regula din sampler
			"cliffs": false,     # promontoriul e zid gusuku, nu faleza de canion
			"decor": "bands",    # densitatea din style_bible §7, ca pe desert
			"props": "island",   # ...dar palmieri si bazalt, nu cactusi
			# Deflectorul: busteni de driftwood aruncati de mare de-a curmezisul
			# drumului (#244). Pe o insula, lemnul adus de valuri e cel mai
			# firesc lucru cazut peste sosea — si e deja in kitul de plaja.
			"deflector_model": "res://assets/models/scatter/beach_clutter.glb",
			"deflector_node": "Driftwood_Log",
			"deflector_scale": 1.0,
			"deflector_class": "wood",
			"water": true,       # apa mare deschisa (vezi _build_water)
			# Cat de adanc cade terenul dincolo de coridorul pistei. Trebuie sa
			# duca adancimea DECIS peste SEA_NEAR_DEPTH, altfel grila fina de tarm
			# se emite pe toata marea. Vezi TrackSideSampler.ground_y.
			"seabed_drop": 26.0,
			# Hazardul de la frac 0.33: o sabani targita peste drum, in loc de
			# excavatorul de santier din desert (#107).
			#
			# `hazard_roll: false` NU e cosmetic. `SlidingHazard` roteste modelul
			# proportional cu deplasarea daca `roll_radius > 0` — corect pentru
			# bolovanul din canion, absurd pentru o barca. Fara steag, sabani
			# s-ar fi rostogolit ca un butoi.
			"hazard_model": "res://assets/models/vehicles/sabani_boat.glb",
			"hazard_roll": false,
			"hazard_scale": 1.0,
			"hazard_classes": {"Sabani_Hull": "wood"},
			# Banda uda de pe causeway vine din mare, nu dintr-o teava sparta.
			"hose_model": "",
			"dust_color": null,
		},
		# --- Lacul inghetat (pista Baikal, docs/track_briefs/baikal.md) ---
		#
		# Iarna pe Olkhon: jumatate de tur PE gheata, jumatate pe mal. Cheile
		# care conteaza si de ce:
		#
		# 1. `water` + `frozen`: marea e o PLACA — se randeaza ca gheata si are
		#    coliziune (vezi _build_water). Soseaua de pe lac sta la cativa cm
		#    peste ea, in `_ice_ranges`, iar restul terenului de langa drum e
		#    sub placa, deci gheata citeste continua pana la banda.
		# 2. Zapada e PESTE TOT pe uscat: `snow_line` la 0.5 m (linia ghetii e
		#    la 0), cu iarba uscata galbena care iese pe langa mal — aceeasi
		#    mecanica de cota ca pe Alpi, doar ca linia e jos.
		# 3. Soare JOS (~15°), lumina calda, umbre lungi si albastre din
		#    ambient — dupa-amiaza de februarie, nu amiaza. Cer alb-laptos spre
		#    roz la orizont, ceata alba.
		# 4. `wind`: vantul de pe lac (dinspre larg, adica din SE, spre NV), cu
		#    rafale — sufla doar pe portiunile de gheata (vezi wind_at). Pe
		#    gheata cu grip 1.5 iti muta linia; steguletele il arata.
		#
		# Decorul (`props: baikal`, varianta de iarna a celui alpin — fara
		# flori, fan, garduri) e PROVIZORIU pana vine kitul de larici/mesteceni. Fara pereti si borduri pe gheata
		# (le taie `_road_ice`), cu borduri pe mal.
		"baikal": {
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["fence_ranch", "rail_track"],
			"ground_tint": Palette.color(Palette.DRY_VEGETATION),
			"sky_top": Color(0.52, 0.66, 0.84),
			# Orizontul = AERUL din banda pictata (HAZE in build_baikal_sky_band.py):
			# muntii departati se spala exact in culoarea cerului din spatele lor.
			"sky_horizon": Color(0.95, 0.88, 0.86),
			# BANDA DE ORIZONT (nov 2026, reteta Ha Long): lacul inghetat pana la
			# orizont, dealurile de taiga de pe mal (planul 0, 0,6-0,8 km, pe
			# azimuturile masurate ale camerei), capurile de marmura ale Olkhonului,
			# Primorsky cu zapada spre vest si malul estic abia ghicit peste larg —
			# randate din tools/blender/build_baikal_sky_band.py si lipite pe cer
			# de `_sky_band_material`. `below` = podeaua benzii la marginea de jos
			# (gheata cu zapada, luminata de acelasi soare), pentru camerele de sus.
			"sky_band": {
				"texture": "res://assets/textures/sky/baikal_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("B5C8CB"),
			},
			# Ceata cu banda (nov 2026), masurat pe capturi --gamecam:
			# - `fog_sky_affect` 0: altfel ceata acopera banda (pata uniforma).
			# - `fog_aerial` 0,3, nu 1,0 ca pe Ha Long/Fiordland: la 1,0 ceata
			#   citeste cerul din harta de radianta estompata si gheata de la
			#   fog_end iesea gri (181, 188, 192), cu ~45 de trepte sub podeaua
			#   benzii — o dunga pe toata linia orizontului, pe larg (0,25-0,45).
			# - `fog` NU e `below`: aceeasi culoare iese pe ecran cu ~10% mai
			#   luminoasa prin cer (banda) decat prin ceata. Cu fog = below
			#   (B5C8CB) gheata de la fog_end era (200, 217, 220) sub podeaua
			#   benzii (221, 234, 237); cu D0E3E6 cele doua se ating fara dunga.
			#   Ramane rece si palida fata de gheata turcoaz (memoria
			#   ceata-in-familia-solului).
			# - `fog_max` 0,85 (era 1,0): la FAR_PLANE gheata e aproape toata
			#   banda, deci taietura de la 380 m nu se vede, iar banda nu ramane
			#   „in spatele” unui zid de ceata opaca.
			"fog_sky_affect": 0.0,
			"fog": Color.html("D0E3E6"),
			"fog_aerial": 0.3,
			"fog_max": 0.85,
			"hill_color": Color(0.84, 0.87, 0.90),
			"sun_color": Color(1.0, 0.90, 0.78),
			"sun_energy": 1.0,
			"sun_rotation_deg": Vector3(-24, 135, 0),
			"exposure": 1.0,
			"ambient_color": Color.html("C4D2E6"),
			"ambient_energy": 0.32,
			"fog_depth": true,
			"fog_begin": 120.0,
			"fog_end": 330.0,
			"horizon_model": "res://assets/models/rocks/mountain_peak.glb",
			"horizon_picks": [["MountainPeak"], ["MountainPeak"],
				["MountainPeak"]],
			"horizon_classes": {"MountainPeak": "tri:snow",
				"PeakSnow": "tri:snow"},
			# Inelele 3D (9 conuri MountainPeak la 190-300 m) sunt SCOASE din nov
			# 2026: departarea o da banda. Pe captura de pe larg (0,45) conul de
			# la dreapta statea ca o piramida gri-alba in fata capului pictat, iar
			# pe viaduct (0,62-0,70) conurile cetoase erau fantome in fata
			# dealurilor de taiga. Lista goala, NU `horizon_model` gol (acela
			# porneste siluetele de rezerva); modelul ramane, ca sa se poata
			# reface dintr-o linie. Reperele 3D ale pistei (masivul tunelului,
			# Stanca Samanului, capul grotei) sunt teren/DecorManual si raman.
			"horizon_rings": [],
			"walls": false,
			"kerbs": true,
			"cliffs": false,
			"decor": "bands",
			"props": "baikal",
			"snow_line": -0.2,
			"snow_fade": 1.5,
			"snow_tint": Palette.color(Palette.FOAM_WHITE),
			"road_snow_low": 2.0,
			"road_snow_high": 14.0,
			"road_snow_amount": 0.7,
			"road_snow_tint": Palette.color(Palette.FOAM_WHITE),
			"rock_class": "alpine_granite",
			"rock_tint": Color(0.86, 0.88, 0.92),
			"hazard_model": "res://assets/models/vehicles/timber_sled.glb",
			"hazard_roll": false,
			"dust_color": Color(0.90, 0.94, 0.97),
			"water": true,
			"frozen": true,
			"seabed_drop": 12.0,
			"ice_grip": 1.5,
			"ice_road_tint": Color(0.74, 0.90, 0.95),
			"wind": Vector3(-2.2, 0.0, -2.2),
			"wind_gust": 0.5,
			"branch_tint": Color(0.86, 0.90, 0.94),
			"branch_surface": "gravel",
		},
		# --- Insula vulcanica (pista Stromboli, docs/track_briefs/stromboli.md) --
		#
		# Sfarsit de dupa-amiaza pe un vulcan activ in Mediterana. Cheile care
		# conteaza si de ce:
		#
		# 1. Trei etaje de culoare pe ACELASI mecanism ca insula + Alpii:
		#    `ground_tint` negru vulcanic la nivelul marii (plaja neagra),
		#    `inland_tint` verde prafuit peste fasia de plaja (tufaris),
		#    `snow_line` la 48 m cu "zapada" GRI (MARBLE_GREY) = capul de cenusa
		#    al conului. Niciun cod nou — doar valori.
		# 2. Soare JOS (~20°), cald, dinspre mare — ora la care emisivul lavei
		#    (PR-ul hazardului) incepe sa se citeasca fara sa fie noapte.
		# 3. `fog_end` 300, peste ce cer alte teme calde: de pe buza craterului
		#    (70 m) diagonala pana la sat e ~250 m, iar dezvaluirea din brief
		#    (§2.0) exista doar daca satul ramane sub ceata. Cotele raman legate:
		#    inele orizont < fog_end < FAR_PLANE 380.
		# 4. `walls: false`, ca pe Alpi, si din acelasi motiv: e drum de munte
		#    deschis, nu circuit. Riscul e declarat in teren (buza craterului,
		#    marginea spre mare) prin `custom_ravines` + RespawnZone.
		#
		# Decorul e pe kitul mediteranean propriu (`props: "stromboli"`) de la
		# integrarea celor 12 piese de flanc; a stat provizoriu pe props insulare
		# — palmieri si coral — exact cum Baikal a stat pe props alpine.
		"stromboli": {
			# Rampele de saritura (issue #610): Stromboli: piatra vulcanica, cu buza de grinzi de lemn.
			"ramp_style": {"body": "volcanic_rock", "lip": "wood"},
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["vine_row"],
			"ground_tint": Palette.color(Palette.VOLCANIC_BLACK),
			"sky_top": Color(0.28, 0.50, 0.82),
			# Orizontul = AERUL din banda pictata (HAZE in
			# build_stromboli_sky_band.py): insulele departate se spala exact in
			# culoarea pe care o deseneaza cerul in spatele lor.
			"sky_horizon": Color(0.86, 0.89, 0.88),
			# BANDA DE ORIZONT (nov 2026, dupa Ha Long / Monument Valley /
			# Fiordland): tools/blender/build_stromboli_sky_band.py — Tireniana
			# pana la orizont, celelalte Eoliene (Basiluzzo, Dattilo, Panarea cu
			# satul alb, Salina cu doua conuri, Lipari, Vulcano, Filicudi cu acul
			# La Canna, Alicudi), capul Calabriei cu orasul pe faleza, si in fund
			# coasta Calabriei / Siciliei cu Etna, aproape aer. Vulcanul NU e in
			# banda: pista urca pe el. Nici Strombolicchio: e piesa 3D.
			# `below` = ultimul rand al benzii (marea de la ~230 m), pentru
			# camerele de sus, care vad sub -7,5 grade.
			"sky_band": {
				"texture": "res://assets/textures/sky/stromboli_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("2D4358"),
			},
			# CEATA CU BANDA (nov 2026), masurat pe capturi --gamecam:
			# - `fog_sky_affect` 0: altfel ceata acopera banda (pata uniforma).
			# - Marea jocului se termina la FAR_PLANE (380 m) intr-o muchie
			#   dreapta; de pe buza craterului (camera la 70 m) muchia e la -10
			#   grade, in plina mare. Cu `fog_aerial` 1,0 (reteta Ha Long) apa de
			#   la muchie iesea la ~0,7 din cerul din spatele ei, nu egala cu el
			#   (masurat: banda (43, 83, 118), apa (34, 62, 83)) — o dunga
			#   inchisa de-a curmezisul marii, oricat de inchisa ar fi fost banda
			#   (urmarea doar raportul). Ceata trage deci jumatate spre cer,
			#   jumatate spre o culoare fixa = albastrul de jos al benzii,
			#   ridicat cat sa acopere raportul: la muchie apa iese (49, 85, 118)
			#   langa banda (44, 83, 118); de jos, pe plaja (0,70), (94, 121, 150)
			#   langa (101, 120, 144). Fosta ceata alb-albastruie (0.80, 0.85,
			#   0.88) e acum doar jumatate din cer, pe uscat.
			"fog": Color.html("38516A"),
			"fog_sky_affect": 0.0,
			"fog_aerial": 0.5,
			"hill_color": Color(0.40, 0.44, 0.42),
			# LUMINA E CE FACEA VULCANUL SA ARATE A PLAJA.
			#
			# Terenul de pe buza avea deja culoarea corecta — masurat direct in
			# mesh, COLOR = (0.235, 0.231, 0.251), adica bazalt inchis, iar cele
			# patru texturi de suprafata sunt gri neutru (media 215). Si totusi
			# la volan iesea nisip cald, (132, 111, 89).
			#
			# Cauza era aici: soare chihlimbariu (1.0, 0.88, 0.72) la energie
			# 1.30, plus ambiental D8C4A8 (bej) si ceata calda de la 110 m.
			# Socoteala da (139, 131, 124) pe un albedo neutru inchis — exact ce
			# se vedea. Atmosfera era copiata din desert, unde apusul auriu e
			# tocmai ideea; pe o insula eoliana la amiaza lumina e ALBA si dura,
			# iar cenusa trebuie sa ramana cea mai inchisa suprafata din cadru.
			#
			# Am pierdut trei incercari retusand albedo-uri (snow_tint,
			# rock_class) fiindca am presupus ca o suprafata palida are o culoare
			# palida. Verificarea care a rupt bucla n-a fost o captura, ci
			# citirea culorilor de vertex din mesh plus inmultirea cu lumina.
			"sun_color": Color(1.0, 0.98, 0.95),
			"sun_energy": 0.95,
			"sun_rotation_deg": Vector3(-46, 210, 0),
			"exposure": 1.0,
			"ambient_color": Color.html("9FB0BF"),
			# AMBIENTALUL E CE UMPLE RAPELE, si pista asta e facuta din rape.
			#
			# La 0.18 (cel mai mic din joc — restul temelor sunt la 0.22-0.32)
			# fetele intoarse de la soare primeau aproape nimic: masurat pe un
			# cadru de pe buza craterului, peretii erau la (9,13,17)-(14,18,22)
			# si 54.6% din cadrul util cadea sub luminanta 40. Prapastia exista
			# in geometrie, dar pe ecran era o pata neagra plata — nu se citea
			# nici adancimea, nici ca e roca.
			#
			# Umbra o face ocluzia si contrastul cu soarele, nu lipsa luminii.
			"ambient_energy": 0.34,
			"fog_depth": true,
			"fog_begin": 150.0,
			"fog_end": 300.0,
			# Panarea si Salina: doua siluete joase, albastrui, pe orizont.
			# Refolosesc modelul insulelor Okinawa — la 200+ m prin ceata calda
			# citesc ca insule vecine, nu ca recif tropical. INERT din nov 2026
			# (`horizon_rings` gol, mai jos): insulele sunt in banda.
			"horizon_model": "res://assets/models/effects/horizon_island.glb",
			"horizon_picks": [
				["Island_Ridge", "Island_Low"],
				["Island_Peak"],
			],
			"horizon_class": "coral_rock",
			# Inelele 3D (Panarea si Salina din modelul Okinawa, la 200-295 m)
			# sunt SCOASE din nov 2026: insulele le da banda (`sky_band`), la
			# scara si pe locul lor. In fata benzii stateau ca niste fantome
			# cenusii, mai mari decat Salina pictata. Lista goala, NU
			# `horizon_model` gol: modelul gol porneste siluetele de rezerva.
			"horizon_rings": [],
			# TREI ETAJE DE CULOARE PE CON (brief §5.5), nu verde peste tot.
			#
			# Prima versiune a copiat `inland_tint` de la Okinawa: verde
			# tropical la 0.75 peste tot interiorul insulei. Captura de sus a
			# iesit o insula VERDE cu drum galben — adica Okinawa cu alt
			# traseu, nu un vulcan. Pe Stromboli verdele are voie doar la
			# POALE; de la ~18 m in sus incepe scoria, iar de la ~48 m cenusa.
			#
			# Etajele se fac cu mecanismele care exista deja, nu cu cod nou:
			#   - `inland_tint`  = etajul verde, slabit la 0.40 si oprit de
			#                      banda de roca de deasupra lui
			#   - `rock_band_tint` (mecanismul alpin) = scoria, de la 18 m
			#   - `snow_tint`    = capul de cenusa, de la 48 m
			# Toate trei sunt culori de VERTEX peste terenul existent: zero
			# materiale noi, zero sloturi noi (conditia din CLAUDE.md).
			"inland_tint": Palette.color(Palette.TROPICAL_GREEN),
			"inland_strength": 0.40,
			# Etajul de scorie: incepe jos (18 m) fiindca vegetatia de pe
			# Stromboli se opreste repede — insula e conul, nu are platou.
			# `rock_fade` mare (16) ca trecerea sa fie o zona, nu o linie.
			"rock_line": 18.0,
			"rock_fade": 14.0,
			"rock_band_tint": Palette.color(Palette.VOLCANIC_BLACK).darkened(0.42),
			# Capul de cenusa: mecanismul zapezii, cu gri in loc de alb.
			"snow_line": 48.0,
			"snow_fade": 9.0,
			# CENUSA PROASPATA, nu zapada. Mecanismul se numeste "snow" fiindca
			# s-a nascut pe Alpi, unde etajul de sus e cel mai DESCHIS. Pe un
			# vulcan e exact invers: verdele se opreste jos, iar spre crater
			# roca devine tot mai neagra, fiindca acolo cade cenusa proaspata.
			#
			# Prima versiune a pus MARBLE_GREY (182,178,170) ca sa citeasca a
			# "cap de cenusa". De pe buza, la volan, iesea NISIP: un varf palid
			# si cald langa asfaltul inchis — plaja Dunelor pusa pe vulcan.
			# Toata buza sta peste 48 m (54-60 m masurati), deci nu era o dunga
			# de sus, era toata scena.
			"snow_tint": Palette.color(Palette.VOLCANIC_BLACK).darkened(0.62),
			"walls": false,
			"kerbs": false,
			"cliffs": false,
			"decor": "bands",
			# Kitul mediteranean (docs/asset_briefs/stromboli_slope_kit.md).
			# Pana la el pista a imprumutat props-urile insulare — palmieri si
			# coral — exact cum Baikal a stat pe props alpine pana la kitul lui.
			"props": "stromboli",
			# BAZALT, nu gresie. Clasa "rock" e dala de desert (medie
			# (141, 97, 58)) si NU trece prin `_tint_rock` — compensarea aia se
			# aplica doar cand `rock_class` e gol (track_decor.gd:1654). Deci pe
			# buza craterului ieseau bolovani de nisip cald, masurati la volan
			# ca (132, 111, 89): plaja Dunelor pusa pe vulcan.
			#
			# Clasa nu se putea tenta pe loc: "rock" e si `horizon_class`
			# implicit pentru toate temele, si `rock_material()` comun.
			# `volcanic_rock` foloseste ACELASI PNG cu alt multiplicativ — zero
			# textura in plus, zero atingere pe celelalte piste.
			"rock_class": "volcanic_rock",
			"water": true,
			"seabed_drop": 26.0,
			# Nisip negru vulcanic pe drum si pe plaja, nu nisipul auriu
			# implicit (vezi dirt_road_color). Nu e VOLCANIC_BLACK curat:
			# nisipul batatorit de roti e putin mai deschis si mai cald decat
			# bazaltul de langa el, altfel drumul dispare in teren.
			# Cenusa si nisipul negru adanc: 0.85x fata de asfalt (brief §3),
			# adica 6.8 pe scara grip-ului. Intre asfalt (8) si ud (3.6) —
			# aluneci, dar nu patinezi.
			# TARM ABRUPT, nu recif: conul vulcanic intra direct in apa.
			# Singur, reglajul asta NU apropie apa de plaja (masurat: banda
			# se masoara fata de poligonul buclei, iar plaja e la ~80 m
			# INAUNTRUL lui) — de asta traseul a fost si impins spre coasta.
			# Ramane fiindca face tarmul sa citeasca vulcanic pe tot turul.
			"shore_band_in": 14.0,
			"shore_band_out": 30.0,
			"loose_grip": 6.8,
			# MARE VULCANICA, nu lagună. Sloturile implicite (recif turcoaz +
			# larg) descriu un atol cu fund de nisip alb la doi metri. Stromboli
			# cade abrupt: conul intra direct in apa, fundul e bazalt negru, iar
			# adancimea incepe de la mal. Cu turcoazul de recif, plaja de la POI
			# B citea ca Okinawa cu alt drum — aceeasi capcana ca paraul din
			# Alpi, unde recif+larg dadeau o lagunca intre brazi.
			#
			# Fara slot nou: SEA_DEEP tine acum apa de langa mal, iar ICE_CRACK
			# (albastru aproape negru) tine largul. Atlasul e comun tuturor
			# pistelor, deci un slot in plus s-ar plati pe toate.
			"water_shallow_slot": Palette.SEA_DEEP,
			"water_deep_slot": Palette.ICE_CRACK,
			"dirt_road_tint": Color(0.34, 0.32, 0.33),
			"dust_color": Color(0.28, 0.26, 0.27),
			"branch_tint": Color(0.30, 0.28, 0.30),
			"branch_surface": "gravel",
		},
		"chongqing": {
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["cliff_railing", "laundry_line"],
			# NOAPTE CU BURNITA, ORAS CONSTRUIT PESTE EL INSUSI (brief §0.1, §4).
			# Prima tema de noapte: lumina nu vine de la soare, ci de la oras —
			# ambientul gri-violaceu e "cerul luminat de jos", iar "soarele" e o
			# luna rece, aproape verticala, doar cat sa dea volum. Fara umbre:
			# n-are ce arunca o luna la 0.35, iar pe mobil e si setarea cea mai
			# scumpa (CLAUDE.md). Ceata 150 -> 250, gri-violacee: turnurile de
			# peste rau se sting in ea firesc (§2.0).
			"ground_tint": Palette.color(Palette.CONCRETE).darkened(0.70),
			# Cer de oras innorat: gradient albastru-gri INCHIS, nu violet
			# saturat (runda 1 iesea mov de afis). Orizontul e putin mai
			# deschis decat zenitul — orasul lumineaza norii de jos (§4) — iar
			# ceata e in aceeasi familie, cu o idee de violet, nu mai mult.
			"sky_top": Color(0.045, 0.05, 0.075),
			"sky_horizon": Color(0.17, 0.18, 0.24),
			"fog": Color(0.25, 0.25, 0.31),
			"hill_color": Color(0.12, 0.13, 0.17),
			# Fara disc de soare (luna e in ceata, nu se vede) si norii aproape
			# stinsi: la 0.35 stratul de nori ADUNAT peste gradientul intunecat
			# facea o pata alburie la zenit.
			"sky_sun_disc": false,
			# ORASUL DE PE CER (nov 2026): banda de orizont, randata din
			# tools/blender/build_chongqing_sky_band.py si lipita pe cer de
			# `_sky_band_material`. Turnuri pe dealuri cu ferestre aprinse in
			# ciorchini, neon pe acoperisuri, poduri luminate peste culoarele de
			# rau (V 280, SSV 200, E 100 — chiar pe axele lungi ale pistei),
			# dealurile impadurite cu sate, si pacla calda de deasupra orasului
			# (alfa partial peste gradientul de mai sus). HAZE-ul randarii =
			# `sky_horizon`.
			#
			# Istoric, ca sa nu se repete greseala: PR #365 pictase un oras
			# direct in cerul procedural si NU SE VEDEA DE LA VOLAN — turnurile
			# incepeau la 1,2 grade, iar `ChaseCamera` vede ~5 grade deasupra
			# orizontalei, unde stau terenul si cladirile 3D. Banda de acum are
			# planul 0 (`NEAR`, 0,6-0,76 km) care urca 4-9 grade pe azimuturile
			# masurate ale camerei, iar ceata nu mai acopera cerul
			# (`fog_sky_affect` 0 de mai jos) — inainte cerul de pe ecran era
			# culoarea cetii, oricat de bine ar fi fost pictat.
			"sky_band": {
				"texture": "res://assets/textures/sky/chongqing_horizon_band.png",
				"lat_min": -7.5,
				"lat_max": 15.0,
				"below": Color(0.165, 0.16, 0.17),
			},
			"fog_sky_affect": 0.0,
			"sky_cover_alpha": 0.08,
			"sun_color": Color(0.78, 0.84, 1.0),
			"sun_energy": 0.35,
			"sun_rotation_deg": Vector3(-78, 200, 0),
			"exposure": 1.0,
			"ambient_color": Color.html("66667A"),
			"ambient_energy": 0.40,
			"shadows": false,
			# Noapte: farurile si luminile de pozitie arse toata cursa (CarLights).
			"headlights": 1.0,
			"fog_depth": true,
			"fog_begin": 150.0,
			"fog_end": 250.0,
			# PERSPECTIVA AERIANA 1.0 (nov 2026, cu banda), ca pe pistele de apa
			# (Ha Long, Fiordland). Masurat pe capturi A/B la 0,27 si 0,90: cu 0
			# ceata ramane culoarea `fog` (lavanda) si tot ce trece de 250 m —
			# inelul de turnuri 3D de pe malul opus, lagunea departata, culmea
			# terenului — iese o silueta PALIDA in fata unui oras pictat mai
			# intunecat: fantome, adancime inversata. Cu 1.0 ceata ia culoarea
			# cerului din spatele ei, adica a benzii (raul negru, orasul cu
			# lumini, smogul cald), si turnurile 3D se lipesc de oras ca un plan
			# mai apropiat. `fog` de mai sus ramane, dar nu mai ajunge pe ecran.
			"fog_aerial": 1.0,
			# Fara insule pe orizont: siluetele de turnuri vin din DecorManual,
			# iar departarea din banda (`sky_band`).
			"horizon_rings": [],
			"walls": false,
			"deck_rails": true,
			# Parapetul tablierului (WallDeck + parapetul scurtaturii): beton de
			# noapte, nu CONCRETE crud — la lumina de luna 0.35 iesea ca o dunga
			# gri deschis de-a lungul scurtaturii (#504).
			"deck_color": Palette.color(Palette.CONCRETE).darkened(0.55),
			"kerbs": false,
			"cliffs": false,
			# Fara decor procedural: orasul se aseaza de mana (DecorManual), nu
			# din benzi de vegetatie.
			"decor": "none",
			# INERT cat timp "decor" e "none": `props` ajunge in
			# TrackDecor.build, care cu "none" nu aseaza nimic. Ramane
			# "stromboli" fiindca ala e ce s-a masurat, nu fiindca orasul ar
			# imprumuta ceva de pe vulcan — kitul Chongqing isi ia clasele din
			# `TrackDecor.CHONGQING_CLASSES`, pe nume de nod, nu prin cheia
			# asta. Daca pista capata vreodata benzi procedurale, aici se pune
			# un set propriu.
			"props": "stromboli",
			"rock_class": "volcanic_rock",
			# Doua rauri de culori diferite (Jialing verde, Yangtze brun) — dar
			# apa are doar doua sloturi, dupa ADANCIME, nu dupa loc. Noaptea
			# amandoua trebuie sa fie INCHISE: TROPICAL_GREEN la mal iesea o
			# pata verde luminoasa in captura de sus, deci malul ia SEA_DEEP si
			# largul ICE_CRACK (aproape negru), ca pe Stromboli. Jialing verde /
			# Yangtze brun (SAND_SHADOW) raman pentru un shader pe plan de apa,
			# cand vine (brief §5 "plan de apa in doua culori"). Fara slot nou.
			# APA DE NOAPTE (runda 2). Shaderul apei e unshaded, deci sloturile
			# "inchise" iesisera tot o laguna de amiaza: turcoaz, spuma alba,
			# glint de soare. Acum sloturile chiar sunt cele doua rauri (verde
			# Jialing la mal, brun Yangtze in larg — dupa adancime, nu dupa
			# loc) si trec printr-o "lumina" de 0.30; spuma si scanteierea sunt
			# stinse, hula si treptele abia sugerate. Malul: pamant inchis.
			# RUNDA 3: verde/brun la 0.42 citeau ca PAJISTE (mata, fara nimic
			# care sa se miste, si mai deschisa decat cheiul); SEA_DEEP la
			# 0.55 + glint citea ca apa, dar TURCOAZ SATURAT (masurat pe
			# captura: saturatie mediana 0.65) — laguna de amiaza, nu rau de
			# noapte. RUNDA 4: inapoi la sloturile brief-ului (TROPICAL_GREEN
			# = Jialing verde tulbure la mal, SAND_SHADOW = Yangtze brun in
			# larg), dar trecute prin "water_desat" (trase spre gri in jurul
			# luminantei) si o tenta de oras gri-verde ("water_mul") — asta
			# le fereste si de pajistea rundei 2 (sunt INTUNECATE si tinute
			# in familie de glint) si de turcoazul rundei 3. Gate-ul rundei:
			# saturatie HSV mediana < 0.35, luminanta < 60, sclipiri pastrate.
			# RUNDA 5. Masurat pe capturile rundei 4: apa iesea la luminanta
			# 39-41 langa un uscat de 44-51 (raport 0.85-0.93 — practic aceeasi
			# valoare) si la nuanta 60-78 HSV, adica GALBEN-VERDE. Pe diorama,
			# aceleasi doua marimi masurate in bar/E_chei.png si overview.png
			# dau rau verde la nuanta 148-160, rau brun la 16-27, si apa mereu
			# SEPARATA in valoare de mal. Runda 4 nu masurase separarea, doar
			# "desaturat si inchis", si a trecut cu apa care citea miriste.
			#
			# De unde venea olivul, cauza reala: rampa apei e dupa ADANCIME, iar
			# runda 4 pusese verde la mal si BRUN in larg. Fiecare pixel de
			# adancime medie cadea intre verde si maro — media lor E oliv. Deci
			# aici raul nu se mai alege dupa adancime (`water_split`, o dreapta
			# in plan XZ), iar adancimea doar INTUNECA aceeasi culoare
			# (`water_deep_gain` / `water_shore_gain`). Fiecare rau ramane in
			# familia lui pe toata suprafata.
			# RUNDA 7. Ce a ramas dupa ce culoarea a fost calibrata pe diorama
			# (runda 6) si tot a picat cu "apa nu citeste ca apa": SUPRAFATA era
			# reglata, CONTEXTUL lipsea. Masurat pe bar/E_chei.png, semnalul de
			# lichid nu e pe apa — e zidul de chei de deasupra ei, slepul care
			# sta IN ea, felinarele ale caror reflexii sunt chiar sclipirile, si
			# malul de dincolo care o TERMINA. Un plan care se intinde pana la
			# orizont se citeste camp, oricat de bine i-ai nimeri nuanta. De
			# aici "quay_wall" si "far_shore" mai jos, plus scenografia din
			# DecorManual (tools/gen_decor_chongqing.gd).
			#
			# Culoarea s-a mai mutat o data, cu masuratoarea alaturi. Nuanta
			# ceruta era 130-155; runda 6 iesea 166 PE ECRAN desi tema calcula
			# 142 — diferenta o face ceata (fog 0.25,0.25,0.31, adica
			# albastru-violet) peste o apa care se vede la 60-200 m. Se
			# calibreaza deci pe captura, nu pe culoarea autorata. Acum:
			#   verde D (frac 0.30): mean 55.5  hue 147.2  sat 0.152
			#   diorama (E_chei):    mean 52.2  hue 141.6  sat 0.180
			#   brun pod (frac 0.52): mean 63.9  hue 30.0
			#   diorama (bratul auriu): mean 80.3  hue 28.1
			"water": true,
			# Jialing — verde tulbure. Un singur slot pe toata rampa.
			"water_shallow_slot": Palette.TROPICAL_GREEN,
			"water_deep_slot": Palette.TROPICAL_GREEN,
			"water_shore_slot": Palette.TROPICAL_GREEN,
			# Yangtze — brun noroios. RUST_METAL e cel mai jos ca nuanta din
			# paleta (21 grade); SAND_SHADOW, incercat intai, iesea la 44 dupa
			# tenta de oras, adica inca in galben. Un slot e o CULOARE, nu o
			# eticheta (nota din palette.gd) — nu se aloca unul nou, si oricum
			# slotul 31 era ultimul liber pe pista asta.
			"water_b_shallow_slot": Palette.RUST_METAL,
			"water_b_deep_slot": Palette.RUST_METAL,
			"water_b_shore_slot": Palette.RUST_METAL,
			# Adancimea = valoare, nu nuanta. Malul e cel mai inchis (umbra
			# cheiului) — de aici iese linia de mal neta pe care runda 4 o avea
			# pastoasa, fiindca trecea din maro-inchis in verde pe 8 m.
			"water_deep_gain": 0.72,
			"water_shore_gain": 0.62,
			# RUNDA 9: la 0.84 verdele iesea pe ecran la saturatie 0.13, sub
			# banda 0.18-0.28 masurata in diorama (verde 0.217). 0.76 il aduce
			# la ~0.19 fara sa-l scoata din familia de gri-verde.
			"water_desat": 0.79,
			# Tenta de oras trasa spre rece: cu (0.85,0.89,0.87) verdele iesea
			# la nuanta 123 (sub tinta 130-155). Cu asta: verde 142, brun 26.
			# RUNDA 9: cu (0.835, 0.915, 0.925) verdele masura 120 pe ecran, iar
			# in diorama e 148-152 — prea albastru, adica apa de piscina, nu de
			# rau. Albastrul coboara si rosul urca putin: nuanta se muta spre
			# verde-galbui fara sa ridice saturatia.
			"water_mul": Color(0.795, 0.900, 0.925),
			# Tenta raului brun. Vezi water_tint: cu tenta verde de mai sus
			# (albastru urcat, rosu coborat) Yangtze-ul iesea la saturatie 0.10 —
			# ocru-gri, adica nisip ud vazut de pe pod, nu apa. Cu asta: 0.35 la
			# nuanta 24, langa 0.37/29 masurate pe bratul auriu al dioramei.
			# RUNDA 9: cu (1.00, 0.98, 0.93) brunul iesea la saturatie 0.21 in
			# albedo, dar pe ECRAN, sub aurul reflexiilor, se masura 0.26-0.55
			# — culoare de pamant arat. Tenta se raceste pana aproape de
			# neutru: raul e NAMOL, iar namolul e gri-maroniu, nu ocru. Ce ii
			# tine nuanta calda e tot slotul (RUST_METAL), doar mai putin.
			"water_b_mul": Color(0.95, 0.93, 0.91),
			# Vezi water_tint: desaturarea verdelui (0.84) transforma brunul in
			# noroi. Diorama masurata: verde sat 0.18, brun sat 0.42.
			# RUNDA 9: tinta masurata pe corpul apei e saturatie 0.18-0.28.
			# 0.86 lasa albedo-ul la 0.21, dar peste el se aduna aurul, care
			# urca mediana. Se coboara la 0.90 ca SUMA sa cada in banda.
			"water_b_desat": 0.91,
			# RUNDA 8. Cifra care a picat runda 7: brunul era cea mai DESCHISA
			# suprafata mare dintr-un cadru de noapte — luminanta 45-63 langa o
			# stanca de 47.7 (raport 0.97-1.08), la saturatie 0.52. Ocru viu,
			# uniform, mai deschis decat piatra: pamant, nu apa. In diorama
			# raportul apa/uscat pe bratul auriu e 1.21 fata de TERASA
			# LUMINATA, dar bratul ala e luminos din REFLEXII (2% din pixeli
			# peste 150), nu din vopsea. Deci albedo-ul coboara aici, iar
			# lumina se intoarce prin "water_b_glint" de mai jos.
			# RUNDA 9: 1.05 lasa brunul la aceeasi luminanta cu verdele (48 vs
			# 48, masurat). In diorama bratul auriu e mai DESCHIS decat cel
			# verde (76 fata de 52), dar din reflexii, nu din vopsea — deci
			# albedo-ul coboara si diferenta o face `water_b_glint`.
			"water_b_gain": 0.82,
			# CAT de aprins e Yangtze fata de Jialing. Vezi nota v6 din shader:
			# in diorama bratul auriu are de cinci ori mai multi pixeli aprinsi
			# decat cel verde (11.8% fata de 2.4% peste luminanta 90). La noi
			# era pe dos: brunul avea p99 = 92-96 si maximul 143, adica nicio
			# scanteie, pe cand verdele urca la 128.
			# RUNDA 9. Masurat pe captura rundei 8, apa din stanga podului:
			# 25% din pixeli peste luminanta 90 si ecart p10-p90 = 107, adica
			# de patru ori cat are diorama (11.4% si 28). Nu e "prea multa
			# lumina", e prea multa SUPRAFATA aprinsa deodata — vezi
			# `facet_gate` in shader. Castigul coboara putin fiindca poarta
			# lasa acum mai putine placi, dar cele care trec raman aprinse.
			"water_b_glint": 1.9,
			"water_b_glint_cut": 0.66,
			# Cat de INCHISA e apa fata de mal. Nu "inchisa" in absolut: pragul
			# e un RAPORT, apa <= 0.65 x uscatul din ACELASI cadru, fiindca de
			# aia citea runda 4 miriste — 42 langa 41, adica aceeasi valoare, si
			# nimic nu mai spunea ca e alta materie. Masurat pe cornisa D:
			# faleza 51, terasa/cheiul 38. La 0.50 apa iesea 29.6, deci 0.58
			# fata de faleza dar 0.77 fata de chei; la 0.40 iese 24-25, adica
			# sub prag fata de amandoua.
			# RUNDA 9. Regula "apa <= 0.65 x uscatul" pe care era calibrata
			# valoarea asta a fost RETRASA: masurat in diorama, apa NU e mai
			# inchisa decat malul (verde 52 si auriu 76, fata de 39-45 pe
			# betonul cheiului — apa e mai DESCHISA). Apa nu se deosebeste de
			# uscat prin faptul ca e inchisa, ci prin saturatie mica si prin
			# suprafata fatetata. 0.62 tragea corpul apei la 36-40, adica sub
			# tot ce e in jur; 0.78 il aduce in banda 45-55 a dioramei fara sa
			# atinga saturatia, care e reglata separat (`water_desat`).
			"water_dim": 0.78,
			"water_foam": 0.0,
			# Unde se despart cele doua rauri: o dreapta prin (60, 215) — malul
			# de sud al peninsulei, la mijloc — spre SSE. La vest de ea curge
			# Jialing (bratul care coboara pe langa cornisa D), la est Yangtze
			# (golful de sub pod). Granita trece prin fata cheiului, deci linia
			# de confluenta se vede din vederea de cursa la fractia 0.46.
			"water_split": 1.0,
			"water_split_dir": Vector2(0.94, -0.35),
			# RUNDA 9. Linia era la -18.85, adica trecea la ~100 m in SPATELE
			# camerei de pe pod: din vederea de cursa la fractia 0.52 se vedea
			# numai Yangtze, pe amandoua malurile, si masuratoarea a spus-o
			# fara ocolisuri — "ambele rauri ale noastre sunt la nuanta 30, nu
			# exista rau verde". Un rau verde care nu se vede din cadrele de
			# joc nu exista, oricat de corect ar fi autorat.
			#
			# La 90, dreapta trece CHIAR PE SUB TABLIER: apa din stanga soselei
			# e Jialing (distanta cu semn de la -15 la -36 pe primii 45 m, deci
			# verde pana la mal) si cea din dreapta e Yangtze (+3 la +27).
			# Adica exact geografia din brief — soseaua traverseaza confluenta,
			# si o vezi ca pe doua ape diferite de o parte si de alta a masinii,
			# nu ca pe o nota din documentatie. Cornisa D ramane la -363 (verde
			# curat) si cheiul E la -128 (tot verde), deci cele doua cadre in
			# care Jialing-ul se vedea deja bine nu se schimba.
			"water_split_offset": 70.0,
			# RUNDA 8: 35 m de amestec plus 55 m de serpuire faceau din
			# confluenta o ZONA de peste 100 m, pastoasa, cu pete reticulate —
			# muschi pe noroi, nu doua ape care se intalnesc. In natura linia e
			# de ordinul metrilor si serpuieste pe zeci, nu invers.
			"water_split_soft": 12.0,
			"water_split_meander": 24.0,
			# Pe ce distanta se abate granita cu cei 24 m de mai sus. Vezi nota
			# din shader: pana in runda 9 serpuirea se lua din zgomotul de
			# suprafata, deci granita se zimtea pe metru si cele doua ape
			# ieseau marmorate. 260 m = o cotitura pe toata largimea golfului.
			"water_split_wave": 260.0,
			"water_seam": 0.55,
			# Glint/crest URCATE in runda 4: cu verdele/brunul desaturat, apa
			# de la distanta (vederea de pe cornisa D) iesea camp mat — ce o
			# face sa citeasca APA noaptea sunt sclipirile orasului pe hula
			# (referinta: diorama, pete aurii pe verde inchis). Sclipirile
			# sunt pete mici: mediana de saturatie/luminanta ramane sub gate.
			# SEMNALUL DE LICHID. Scanteierea nu mai vine de la soare: soarele
			# temei sta la -78 grade, aproape in zenit, deci reflexia lui pleaca
			# in sus si camera razanta de cursa nu prindea decat cateva pete in
			# prim-plan — pete izolate pe o suprafata mata, adica exact cum
			# arata un camp. `water_glint_horizon` pune in loc o lumina JOASA
			# dincolo de apa (felinarele de pe malul opus), mereu in
			# continuarea privirii, deci drumul de sclipiri vine spre camera.
			# `water_glint_streak` il si lungeste pe axa privirii — pe ecran,
			# vertical.
			# RUNDA 12: 0.24 -> 0.62. Vezi `facet_lid`: partea luminoasa a
			# histogramei a fost eliberata de placi ca sa fie a reflexiilor, si
			# atunci reflexiile chiar trebuie sa o ocupe. Masurat pe pixelii
			# peste mediana+25: fractia AURIE urca de la 0.2-1% la 2.3-5.1%
			# (diorama 2.9%), fara ca acoperirea totala sa creasca.
			#
			# DEC 2026: STINS (0.0), decizia dezvoltatorului dupa A/B la volan:
			# petele aurii „arata a apa cu glitch", nu a lumina pe unda. Restul
			# reglajelor de reflexie raman, ca sa se poata reaprinde dintr-o
			# singura cheie; fatetele raman (varianta B din comparatie).
			"water_glint": 0.0,
			"water_glint_horizon": 0.30,
			"water_glint_sharp": 16.0,
			# CAT de mult din apa e reflexie. Masurat in diorama
			# (bar/E_chei.png, cu pragul de luminanta 90): 2.4% pe bratul verde,
			# 11.8% pe cel brun. Sub 0.58 pragul lasa peste 15% si apa devine o
			# foaie de aur; peste 0.70 scade sub 6% si redevine mata. 0.64 da
			# 9-11% pe cornisa D.
			# RUNDA 12: 0.64 -> 0.66, impreuna cu `water_b_glint_cut`
			# (0.56 -> 0.66) si `facet_gate` (0.42 -> 0.60). Glint-ul e mai
			# puternic acum, deci pragul urca cat sa tina acoperirea acolo unde
			# o are diorama (4.7%): masurat, 3.1-4.9% pe vederile de cursa.
			# RUNDA 13: 0.66 -> 0.58, ca sa compenseze petele pierdute prin
			# latirea rampei (`water_glint_soft`). Pragul deschide aria, rampa
			# o tine moale — cele doua se regleaza impreuna.
			"water_glint_cut": 0.58,
			# Cat de lungite. 3.2 (incercat intai) trage petele in fasii de zeci
			# de metri; la 1.4 ies limbi de flacara pe cheiul E. 0.9 le lasa
			# pete cu coada — alungite pe verticala, dar tot pete.
			# RUNDA 12: 0.28 -> 0.55. Petele masurate de critic ieseau ROTUNDE
			# (alungire 1.33 fata de 2.24-2.43 in diorama), nu alungite cum
			# raportase runda 11. Reflexia unei lumini pe apa e o dara pe axa
			# privitorului, si asta e butonul ei: alungirea urca la 1.6-2.9.
			"water_glint_streak": 0.55,
			# Marimea unei reflexii. Vezi nota din shader: la 1.0 (scara
			# ondulatiei) petele ies de cativa pixeli si in randuri regulate —
			# masurat pe captura rundei 5, o grila de ferestre aprinse peste
			# rau. Masurat in diorama (bar/E_chei.png): reflexiile aurii au
			# 20-60 px pe o apa vazuta de la aceeasi distanta, adica pete de
			# metri, rare, cu marimi diferite.
			"water_glint_grain": 0.36,
			# Suprafata NETEDA sub reflexii (implicitul 0.35 e de laguna
			# vazuta de aproape; de la 60 m in sus iese pasla).
			# RUNDA 8: 0.10 lasa suprafata prea neteda pentru apa de APROAPE.
			# Masurat pe capturile rundei 7, energia de detaliu la raza 2 px:
			# diorama 9.84, brunul nostru 2.75 — iar ASFALTUL din acelasi cadru
			# 4.89. Cand soseaua are mai multa viata pe suprafata decat raul,
			# raul citeste material solid.
			"water_ripple": 0.21,
			# RUNDA 9: dupa ce petele-amiba au disparut, ecartul p10-p90 a cazut
			# la 18-20 fata de 28-39 in diorama — suprafata devenise linoleum.
			# Placa e acum singura care mai da variatie de valoare, deci ea
			# trebuie sa o dea toata.
			# RUNDA 10. Cifra care decide daca tesela se VEDE, si a fost tot
			# timpul prea mica. Masurat pe saltul de luminanta intre pixeli
			# vecini (adica exact ce e o muchie de fateta): in diorama p90 e
			# 5.7 pe bratul verde si 10.8 pe cel auriu, la noi era 1.9-2.0 in
			# prim-plan — placile difereau intre ele cu mai putin de un nivel,
			# deci ochiul nu avea ce muchie sa vada oricat de corect ar fi fost
			# desenata tesela. 0.52 impartit la 7 trepte inseamna ~7% intre
			# doua placi vecine, iar 7% dintr-o apa la luminanta 55 e sub 4
			# niveluri, din care jumatate se pierd in ondulatie.
			#
			# Se urca amplitudinea SI se rareste treapta: cu 4 trepte in loc de
			# 7, doua placi vecine cad mai des in cutii diferite, si diferenta
			# lor e mai mare. Nu se poate urca la nesfarsit — peste ~1.0 apar
			# placi negre langa placi albe, adica sah, nu apa.
			# RUNDA 12: amplitudinea URCA (0.7 -> 0.95) desi defectul era
			# „prea multa variatie”. Nu e o contradictie: `facet_calm` de mai
			# jos schimba DISTRIBUTIA, nu marimea, si strange corpul spre
			# mijloc. Coborand in schimb amplitudinea s-ar fi sters si coada,
			# deci si muchia, si suprafata redevenea degradeul neted al
			# rundelor 8-9. Aici corpul se linisteste si coada isi pastreaza
			# muscatura: edge% ramane 9.5-12 (diorama 10.3) cu calm4 42-46%.
			#
			# Si treptele se INDESESC (4 -> 9): cu 4 trepte, corpul strans de
			# `facet_calm` tot cadea pe cateva rungi departate una de alta, deci
			# „linistea” iesea tot tabla de sah, doar cu mai putine culori.
			# Cu 9, majoritatea placilor cad pe rungi vecine langa mijloc.
			"water_facet": 0.95,
			"water_facet_count": 9,
			# RUNDA 8. 0.17 rad/m inseamna fatete de ~37 m, iar banda de apa
			# vizibila de pe pod are 60-150 m: doua-patru fatete pe toata
			# suprafata, adica nici una. In diorama o fateta subintinde cam a
			# zecea parte din latimea benzii de apa. 0.46 => 13.7 / 9.8 / 6.9 m
			# pe cele trei sinusoide, deci 6-14 m pe ecran.
			"water_facet_scale": 0.46,
			# RUNDA 9: 0.10 lasa muchia placii dreapta pe zeci de metri, deci
			# placile ies un caroiaj regulat. In diorama fiecare triunghi are
			# alta marime si alta orientare.
			#
			# RUNDA 11: regularitatea NU se repara de aici, si asta s-a masurat.
			# La 0.30 muchiile se curbeaza inapoi in lobii de camuflaj scosi in
			# runda 9 (edge% urca la 9.8, dar pe captura tesela dispare), iar la
			# 0.45 si mai rau. Periodicitatea venea din diagonala aleasa pe
			# paritatea celulei — o tabla de sah cu perioada 2x2 — si se repara
			# acolo (vezi `flip` in shader). 0.18 rupe muchia cat sa nu fie de
			# rigla, si atat.
			"water_facet_wobble": 0.18,
			# Cat se indoaie grila. Vezi nota din shader: la 0.22 (valoarea
			# scrisa in cod pana in runda 9) laturile triunghiului se curbeaza
			# pana ies lobi inchisi unul in altul — camuflaj. 0.07 le lasa
			# drepte, iar neregularitatea vine din tesela in sine.
			"water_facet_warp": 0.02,
			# Distanta la care fateta are chiar marimea autorata; mai aproape
			# se micsoreaza. Sub tablier apa incepe la 10 m, unde o fateta de
			# 14 m umplea un sfert de cadru — pete late cat un camion.
			"water_facet_ref": 95.0,
			# CAT de mult se poate micsora celula langa camera. 2.5 (scris in
			# cod pana la runda 9) e calibrat pe cornisa, unde apa cea mai
			# apropiata e la 40 m. Tablierul golfului trece la 3.3 m peste apa
			# si apa incepe la 5 m de ochi: acolo raportul cerut e 19x, iar
			# plafonul de 2.5 lasa celula la 5.5 m, adica JUMATATE DE ECRAN pe
			# o placa. 5.5 o duce la ~2.5 m langa camera, deci placile de sub
			# pod se vad ca placi, nu ca judete.
			# RUNDA 10: 5.5 lasa celula la 3.42 m in tot prim-planul, iar de pe
			# tablier 3.42 m la 5-15 m de ochi inseamna 98-320 px pe ecran —
			# adica sub zece placi pe toata apa din cadru. O tesela din care
			# vezi cinci placi nu se citeste tesela, se citeste pata: masurat
			# pe banda de aproape, densitate de muchii 2.9% fata de 13.6% pe
			# banda departata (unde anizotropia lucreaza) si 19.8% in diorama.
			# 16 duce celula la ~0.85 m langa camera, deci 25-80 px — marimea
			# pe care o au placile in bar/E_chei.png.
			# RUNDA 11: cele doua chei de mai jos (`water_facet_ref` /
			# `water_facet_near`) NU MAI SUNT ACTIVE pe tema asta — `facet_px`
			# de mai jos le ia locul in shader. Raman scrise pentru ca alte teme
			# (Okinawa, Baikal, Alpii) tot pe ele merg, si ca sa se vada de ce
			# s-a renuntat: 16.0 e la aproape 3x pragul de esec documentat chiar
			# deasupra uniformei `facet_near_max` (~6x, peste care celula scade
			# sub 2.5 m si reflexia o trage in fire). Ridicat de trei ori
			# (2.5 -> 5.5 -> 16) fara sa nimereasca, fiindca o DISTANTA de
			# calibrare nu poate fi corecta si de pe cornisa (27 m peste apa) si
			# de pe tablier (3.3 m). Marimea ceruta in pixeli nu are problema.
			"water_facet_near": 16.0,
			# RUNDA 11. Inlocuieste `water_facet_ref`/`water_facet_near` cu
			# marimea CERUTA DIRECT IN PIXELI. Cele doua de deasupra raman
			# scrise fiindca alte teme le folosesc; pe Chongqing `facet_px` le
			# ia locul (vezi shader: cand e > 0, ramura veche nu mai ruleaza).
			#
			# Marimea e citita din bar/E_chei.png, nu aleasa: acolo lungimea
			# medie de segment intre doua muchii de luminanta >= 8 e 17.7 px pe
			# orizontala in prim-plan si 71 px pe banda departata. Cu
			# mecanismul vechi (facet_ref 95 / near 16) placile ieseau 89-171 px
			# late in prim-plan — sub zece placi pe toata apa din cadru, adica
			# pete.
			#
			# RUNDA 12: corectat comentariul, care spunea „24 px” in timp ce
			# valoarea scrisa era 16 — inconsecventa semnalata de critic. 16 e
			# cea masurata: aria medie a fatetei iese 6.0-6.5 px in capturi
			# fata de 4.9-8.5 px in diorama, deci scara e nimerita si nu ea era
			# problema rundei 11 (era amplitudinea, reparata prin `facet_calm`).
			"water_facet_px": 16,
			# Plafonul micsorarii fata de placa autorata (13.7 m). 32 il lasa
			# sa coboare la 0.43 m langa camera, adica tot placa, nu granulatie.
			"water_facet_px_max": 32.0,
			# RARITATEA reflexiilor. Vezi `facet_gate` in shader: fateta spune
			# CARE placi prind lumina, fisura deseneaza pata inauntru. La 0.62
			# trec cam 38% din placi, si in ele fisura mai taie o data — de
			# aici acoperirea de 3-10% pe care o are diorama, in loc de 25%.
			"water_facet_gate": 0.60,
			# RUNDA 10. Butonul care repara defectul care a picat runda 9.
			# Vezi nota lunga din shader (`facet_aniso`): de pe tablier camera
			# sta la 3.3 m peste apa, deci proiectia intinde axa radiala de r/h
			# ori — 12x la 40 m, 45x la 150 m. Celula patrata in lume iesea
			# aschie de sub 10 px pe ecran de la 40 m in sus, si o tesela de
			# aschii se amesteca intr-un degrade: 8.2% densitate de muchii pe
			# pod fata de 20.9% in golf (de sus, unde raportul e 1) si 19-31%
			# in diorama. 12 e derivat, nu ales: la 150 m lasa celula la ~1.1 m
			# pe axa radiala, adica tot ~10 px pe ecran — cat sa se vada muchia,
			# prea putin cat sa se citeasca fir.
			# RUNDA 12: STINS, si nu fiindca ar fi reglat prost — fiindca
			# premisa lui e gresita, iar rundele 10 si 11 au discutat doar
			# semnul ei. Amandoua au cerut ca fateta sa iasa PATRATA PE ECRAN.
			# Dar bar/E_chei.png e o suprafata 3D fotografiata: fatetele ei
			# sunt cam echilaterale IN LUME, iar perspectiva le turteste pe
			# ecran — si tocmai turtirea aia e semnalul „planul asta e
			# orizontal si se departeaza”. Corectand-o, o placa patrata pe
			# ecran devine o PANGLICA in lume, si o panglica orientata radial
			# se citeste ca pensulatie. Se vede direct pe captura, la orice
			# semn: prim-planul de sub tablier iesea in dungi verticale (r10 le
			# facea aschii transversale, r11 dungi radiale — aceeasi eroare, in
			# oglinda), iar zona de mai departe, unde raportul cerut e mic si
			# corectia aproape nu lucra, era chiar singura care arata a apa.
			# Cu 1.0 placa ramane echilaterala in lume peste tot si se
			# scurteaza pe ecran cat cere distanta, ca in diorama.
			"water_facet_aniso": 1.0,
			# Vezi `facet_aa` in shader. La 0.5 tesela se stinge cand celula
			# ajunge la doi pixeli — masurat, aia e granita intre "placi" si
			# "pietris" pe banda departata a Yangtze-ului.
			"water_facet_aa": 0.5,
			# Perechea pentru masca de reflexii. Vezi `glint_aa` in shader:
			# fara ea banda departata a Yangtze-ului se rupea in sclipici de
			# sub un pixel — 24-33% densitate de muchii fata de 19.8% in
			# diorama, si pe captura pietris in loc de apa.
			"water_glint_aa": 0.18,
			# Yangtze-ul porneste de la ~64% din luminanta lui Jialing
			# (water_b_gain 0.82 peste water_dim 0.78), deci aceeasi
			# amplitudine relativa ii da cu o treime mai putine NIVELURI de
			# luminanta intre doua placi vecine — masurat, 6.7% densitate de
			# muchii fata de 10.6% pe verde. 1.55 = chiar inversul raportului.
			# RUNDA 12 (lead): 1.20 -> 0.80. Cheia a fost pusa ca sa compenseze
			# o apa mai INCHISA (aceeasi amplitudine relativa da mai putine
			# niveluri de luminanta, iar muchia se vede in niveluri) — dar pe
			# Chongqing raul B, Yangtze, e cel mai DESCHIS dintre cele doua
			# (lum 56 fata de 52 la Jialing, masurat pe r12_gamecam_pod).
			# Amplificarea lucra deci in sensul invers motivului ei si scotea
			# tocmai malul de sub ochiul soferului ca mozaic de piatra, in timp
			# ce verdele de dincolo de drum se linistise deja corect.
			"water_facet_b_gain": 0.80,
			# RUNDA 12, si asta e reparatia principala. Vezi `facet_calm` in
			# shader: treptele de placa erau echiprobabile, deci FIECARE placa
			# purta tonul ei si nu ramanea suprafata neteda intre ele. Masurat
			# pe corpul apei, procentul din suprafata la +-4 niveluri de
			# mediana: 18.9% la noi fata de 36.5% in bar/E_chei.png, iar golul
			# se tinea la orice prag. Pe plansa oarba panelul nostru citea
			# PIATRA acoperita cu licheni; culoarea era corecta, materialul nu
			# era lichid. 2.2 aduce cifra la 42-46% pe prim-plan cu edge% 9.5-12
			# (diorama 10.3), adica placi care se vad pe o apa care se
			# odihneste. Peste ~3 suprafata redevine degrade neted.
			"water_facet_calm": 2.2,
			# Coada de SUS a placilor, taiata la 58%. Motivul e o masuratoare
			# care desparte doua suprafete cu aceeasi statistica de luminanta:
			# in diorama 61% din pixelii peste mediana+25 sunt AURII (reflexii
			# de felinar), la noi erau 1-2% — restul, placi verzi palide. O apa
			# de noapte primeste lumina in PETE, nu pe placi, deci placa are
			# voie sa se inchida cat vrea (umbra dintre valuri e a apei) dar nu
			# sa se deschida: partea luminoasa a histogramei ramane a
			# glint-ului. Masurat dupa: 45-70% din pete sunt aurii, cu
			# acoperire 3.1-4.9% (diorama 4.7%).
			"water_facet_lid": 0.58,
			# A doua jumatate a aceluiasi defect: lobul speculat. Razant,
			# dot(reflect, view) sta lipit de 1 pe toata apa, deci lobul e un
			# camp neted fara varf si diferenta de panta dintre doua fatete
			# vecine nu mai produce diferenta de stralucire — de aia malul brun
			# avea 2 pete de reflexie fata de 59 in diorama. Exponentul se
			# imparte la 6 la incidenta zero si ramane intreg cand privesti de
			# sus, deci golful (care masura deja ancora) nu se schimba.
			"water_glint_graze": 6.0,
			# RUNDA 12. `glint_graze` de mai sus lateste lobul razant ca sa
			# existe reflexii si de pe tablier — corect ca forma, dar din
			# scaunul soferului (1.2 m peste sosea) TOATA apa e razanta, deci
			# lobul latit se aprindea peste tot deodata si banda de apa iesea
			# crema plina: 15.4% acoperire in vederea D. Ce se lateste ca forma
			# se stinge ca intensitate, si cele doua se compenseaza — acoperirea
			# ramane a temei, nu a unghiului. Vederea D scade la 7.3%.
			"water_glint_graze_cap": 0.30,
			# RUNDA 8: 0.68 / 1.32 erau calibrate pe cornisa D, unde camera e
			# la 27 m deasupra apei. Tablierul de peste golf trece la 3.3 m,
			# deci de acolo apa se vede razant pe toata suprafata si aceeasi
			# regula o inchidea uniform — pamant. Panta se domoleste, iar ce se
			# intampla razant il preia "water_fresnel".
			"water_view_lo": 0.86,
			"water_view_hi": 1.14,
			"water_view_ref": 0.20,
			"water_crest_shade": 0.22,
			# OGLINDA RAZANTA. Vezi nota v7 din shader: singurul semnal de
			# lichid care functioneaza cand te uiti PESTE apa, nu IN ea — si de
			# pe tablier, la 3.3 m peste golf, asa se vede toata. Culoarea vine
			# din ceata temei (mediul reflectat), nu dintr-un slot.
			"water_fresnel": 0.55,
			"water_fresnel_sharp": 14.0,
			"water_fresnel_gain": 1.0,
			# CE se oglindeste. Implicitul e ceata, si pentru o tema de zi e
			# corect — dar aici ceata e gri-violacee, iar amestecata razant
			# peste un rau brun il ducea la saturatie 0.08, adica gri neutru:
			# cerinta "brun intre 20 si 40 grade" pica nu fiindca nuanta se
			# muta, ci fiindca nu mai ramane nuanta deloc. Ce se vede razant
			# peste apa unui oras noaptea nu e cerul, e MALUL OPUS: felinare de
			# sodiu si ferestre, adica o lumina CALDA si joasa. Si e chiar
			# explicatia bratului auriu din diorama — nu are alt albedo decat
			# cel verde, are drumul de lumina al malului de dincolo.
			"water_fresnel_color": Color(0.33, 0.24, 0.145),
			# RUNDA 12. Amandoua faceau reflexia MOALE, si critic a masurat
			# exact asta: raportul rampa/miez 16.6 in prim-plan fata de 1.5-4.5
			# in diorama — fum auriu difuz, nu cioburi taioase. `glint_soft`
			# 0.22 e o tranzitie lata cat un sfert din masca, iar `glint_body`
			# 0.75 face intensitatea sa creasca cu adancimea fisurii, adica tot
			# halou. Cioburile din diorama au margine scurta si miez aproape
			# plat. Aria medie a petei scade de la 411 px la 16-22 (diorama 21).
			# RUNDA 13 (verdict pe captura din JOC, nu de sus): petele „par ca
			# plutesc". Masurat pe vederea de la volan, de pe cornisa:
			#
			#   raport pata/apa ........ 2.43x   (tinta din diorama: 1.8-2.8x) OK
			#   gradient la margine .... p90 = 50, max = 131 pe UN pixel     NU
			#   deviatie in interior ... 15.1 (deci miezul NU e plat)        OK
			#
			# Deci nu luminozitatea e problema si nici interiorul — e MARGINEA:
			# un salt de 130 intr-un pixel citeste ca hartie taiata, adica exact
			# „obiect lipit pe suprafata" din nota de la `glint_soft` in shader.
			#
			# 0.09 venise din calibrarea pe diorama VAZUTA DE SUS, unde petele
			# trebuiau sa fie cioburi mici si distincte. De la volan, aceeasi
			# taietura e ce face pata sa nu apartina apei. Se lateste tranzitia
			# si se lasa intensitatea sa CREASCA cu adancimea fisurii, in loc sa
			# sara la maxim imediat dupa prag — aria petei ramane data de
			# `glint_cut`/`facet_gate`, care nu se ating.
			# Latirea tranzitiei subtiaza si petele — aria galbena scade
			# 4.4% -> 1.7%, fiindca o pata slaba nu mai apuca sa ajunga la
			# valoare plina inainte sa se stinga rampa. (Verificat ca NU e de
			# la `glint_body`: la 0.70 si la 0.50 aria e aceeasi, 1.5 vs 1.7%.)
			# Compensarea se face din prag, nu din intensitate: `glint_cut`
			# 0.66 -> 0.58 lasa mai multe fisuri sa treaca, iar rampa lata le
			# tine tot moi.
			"water_glint_soft": 0.28,
			"water_glint_body": 0.50,
			"water_cell": 4.0,
			# Aurul lampilor de sodiu, INTREG. La 0.75 (tras spre alb, ca sa nu
			# iasa neon) reflexiile ieseau crem — pe o apa verde-inchisa asta e
			# culoare de miriste uscata, adica exact tema pe care o rezolv.
			# Reflexia unei lampi de sodiu chiar E galben-portocalie: in diorama
			# petele masoara nuanta 30-40 la saturatie 0.45-0.55, iar SAND_LIGHT
			# (E8C074) sta la 37/0.50.
			"water_glint_slot": Palette.SAND_LIGHT,
			# RUNDA 8: la 1.0 (aurul intreg) petele ieseau portocaliu saturat
			# pe brun inchis — foita de aur, nu lumina. In diorama reflexiile
			# sunt CREM palid: masurate pe pete individuale, saturatie 0.22-0.30
			# la nuanta 40-46, nu 0.50.
			"water_glint_tint": 0.95,
			# FORMA reflexiei: poligon de fateta, nu fisura de roca. Vezi nota
			# din shader — pe apa de la 20-40 m fisurile ies zigzaguri
			# ramificate, iar in diorama petele au muchii drepte si interior
			# plat, taiate pe aceeasi tesela ca fatetele de culoare.
			# Doar pe Yangtze, si doar de aproape: Jialing se vede de pe
			# cornisa la 60-250 m, unde fisura texturii are chiar marimea unei
			# pete si celula de fateta ar cadea sub un pixel. Masurat cand
			# fatetele erau pornite si pe Jialing: nuanta verdelui sarea de la
			# 147 la 69 (galben) si 8.9% din pixeli treceau de 150 — adica
			# fix miristea rundei 4, inapoi.
			# RUNDA 12: PORNIT si pe Jialing (verde). Era 0, deci reflexiile
			# raului verde nu treceau prin nicio poarta de fateta — ieseau
			# direct din fisura texturii, adica pete rotunde si difuze lipite
			# peste suprafata (masurat de critic: arie medie 411 px, alungire
			# 1.33, rampa/miez 16.6, fata de 43-83 px / 2.24-2.43 / 1.5-4.5 in
			# diorama). Comentariul de la `water_b_glint_facet` explica de ce
			# fusese stins: cu fatetele de dinainte, nuanta verdelui sarea la
			# galben. Aia era o consecinta a amplitudinii, si amplitudinea s-a
			# reparat mai sus — cu `facet_calm` si `facet_lid` nuanta ramane la
			# 155-157 si petele devin cioburi cu muchii drepte (arie 16-22 px).
			"water_glint_facet": 0.80,
			"water_b_glint_facet": 0.85,
			"water_glint_facet_far": 110.0,
			# Hula da si umbra suprafetei, si panta din care se naste lobul
			# speculat — nu poate merge la 0. La 0.45 dungile ei se vedeau ca
			# brazde pe o suprafata deja fara ondulatie fina; 0.35 le lasa doar
			# cat sa arate ca apa curge.
			"water_crest": 0.35,
			# Trepte, nu degrade: linia de mal trebuie sa fie o MUCHIE (brief
			# §2 E, style_bible §1). 0.25 lasa o trecere pastoasa pe 8 m.
			"water_band": 0.55,
			# UNDE e apa: NU "tot ce e in afara buclei" (seabed_drop) — asta
			# ar fi facut o insula, iar Chongqing e o peninsula: golful si cele
			# doua rauri stau pe sud si pe est (custom_lagoon, in Track12.tscn),
			# spre nord si vest orasul continua pe dealuri. seabed_drop ramane
			# 0 ca sa nu se sape si acolo.
			"seabed_drop": 0.0,
			# CHEIUL si MALUL OPUS (runda 7). Vezi _build_quay_wall si
			# _build_far_shore pentru de ce culoarea apei nu putea rezolva
			# singura "apa nu citeste ca apa": lipsea muchia de sus si malul
			# de dincolo.
			"quay_wall": true,
			# Doua maluri care se ATING intr-un varf, la (95, 335): de pe chei
			# se vede o pana de uscat cu varful spre tine, cu Jialing la
			# stanga ei si Yangtze la dreapta. Varful sta CHIAR pe dreapta de
			# despartire a culorilor (water_split trece prin (60,215) spre
			# SSE), deci linia de confluenta pleaca din varful penei catre
			# privitor. Departari: 130 m de chei, 150 m de cornisa D — sub
			# fog_end (250) si peste fog_begin (150), adica exact "turnurile
			# de peste rau se sting in ceata" din brief §2.0.
			"far_shore": [
				{"line": [Vector2(-395, -140), Vector2(-400, 40),
					Vector2(-372, 170), Vector2(-300, 258),
					Vector2(-170, 308), Vector2(-30, 330),
					Vector2(95, 335)], "h": 12.0, "depth": 45.0},
				{"line": [Vector2(95, 335), Vector2(245, 316),
					Vector2(385, 266), Vector2(505, 190)],
					"h": 12.0, "depth": 45.0},
			],
			# Mal de CHEI, nu plaja: apa incepe la cativa metri de contur.
			"lagoon_band_in": 10.0,
			"lagoon_band_out": 6.0,
			# Sapatura lagunei incepe imediat dincolo de buza tablierului
			# (1.5 m) si coboara scurt (8 m): apa golfului sta SUB pod, nu
			# la 15 m de el (implicitul 8+30 e plaja de atol).
			"lagoon_inner": 1.5,
			"lagoon_rim": 8.0,
			"dust_color": Color(0.30, 0.30, 0.34),
			# SCURTATURA E UN TABLIER DE VIADUCT, nu un banc de nisip si nici
			# un drum de tara. Implicitul "sand" (reteta Okinawei) e prin
			# proiect fara marcaje si fara borduri, iar "gravel", incercat
			# inainte, doar a schimbat VALOAREA suprafetei (inchis -> deschis),
			# nu si CITIREA ei: variatia lui fina de fagas si marginile care se
			# topesc in teren nu exista noaptea, la 10 m in spatele masinii. De
			# la volan a ramas exact reprosul dezvoltatorului — "un drum prin
			# care nu vezi nimic". Reteta "deck" e cea care aduce lucrurile din
			# care ochiul citeste un drum: asfalt (aceleasi doua treceri ca
			# soseaua), ax discontinuu si benzi albe pe umeri.
			"branch_surface": "deck",
			# Asfalt de noapte, dar mai DESCHIS decat bucla principala
			# (ROAD_COLOR 0.23/0.24/0.30): tablierul e beton nou, si diferenta
			# de valoare e ce spune de pe cornisa ca acolo e o alegere, nu
			# continuarea soselei. Marcajele si bordurile spun ca e drum;
			# nuanta spune ca e ALT drum.
			"branch_tint": Color(0.33, 0.34, 0.40),
		},
		# --- Zori de vara in Cappadocia (Track13, docs/track_briefs/cappadocia.md)
		#
		# OPUSUL EXACT AL LUI CHONGQING, si asta e alegerea temei: acolo noapte
		# cu burnita, fara umbre, lumina venita de jos din oras; aici zori de
		# vara, soare RAZANT, si prima pista din joc pe care umbrele lungi sunt
		# IDENTITATE, nu doar contact cu solul. Cheile care conteaza si de ce:
		#
		# 1. Soare la 13 grade elevatie, dinspre EST (valea). Toate celelalte
		#    teme de zi stau la 24-46 grade; la 13 grade umbra unui horn de
		#    14 m se intinde 60 m, adica taie drumul de-a curmezisul de cateva
		#    ori pe portiunea B (padurea de hornuri). Aia e imaginea pistei.
		# 2. `shadows: true` explicit — nu fiindca ar fi altceva decat
		#    implicitul (nu e), ci fiindca aici e o DECIZIE si trebuie sa aiba
		#    unde sta motivul. Vezi brief §6: daca testul pe device nu tine
		#    60 fps, se sting intai in SUBTERAN, unde oricum nu se vad, nu
		#    peste tot ca pe celelalte piste.
		# 3. Ceata calda pana la 300 m: Erciyes si Uchisar stau IN ea. Cotele
		#    raman legate (memoria `efecte-de-fundal-cote-legate`): inele
		#    orizont 190-290 < fog_end 300 < FAR_PLANE 380.
		# 4. Fara slot nou de paleta — slotul 31 s-a consumat la Chongqing
		#    (brief §4). Tuful e CORAL_SAND 19 (crem, #E9DCC0), la 1/3/8 pe
		#    canale de cremul cerut in brief (#E8D9B8): sub pragul de 12 din
		#    style_bible §5, deci cea mai buna potrivire din paleta existenta.
		"cappadocia": {
			# Rampele de saritura (issue #610): Cappadocia: tuf crem sapat, cu buza din tuful rosu al vaii.
			"ramp_style": {"body": "tuff_cream", "lip": "red_valley_tuff"},
			# Contact moale: liniile subtiri (garduri, sine, balustrade, sarme, randuri)
			# n-au disc; un disc de 2-6 m sub ele e o placa, nu contact.
			"prop_contact_skip": ["vine_row"],
			# Stratul de detaliu al lumii: CANELURI VERTICALE, nu strate
			# orizontale. Singura tema care si-l schimba, si e o reparatie, nu
			# un gust: detail_rock.png (implicit) are benzi pe Y, autorate
			# pentru faleze sedimentare. Aplicat triplanar peste tot, pe
			# hornurile de tuf citea exact ce a numit critica oarba de doua ori
			# — "topographic map or a lathe finish". Doua runde s-au dus pe
			# reparat mesh-ul; dungile se vedeau insa identice si pe
			# buiandrugul arcadei, care e o CUTIE, deci nu veneau din
			# `Builder.revolve`, ci din textura. Tuful se erodeaza prin
			# siroire: santurile coboara CU apa. Vezi _detail_tuff() din
			# tools/generate_palette_atlas.gd.
			"detail_texture": "res://assets/textures/detail_tuff.png",
			# DOUA PALIERE DE LUMINA pe hornuri, in loc de rampa Lambert.
			# Vezi nota lunga din prop_detail_fade.gdshader: bimodalitatea nu se
			# putea obtine din vertex color (semnal de 8%, inecat de AO-ul copt
			# 0.06-0.98), fiindca albedoul se INMULTESTE. Intervalul complet e
			# in raspunsul de lumina, si acolo se cuantizeaza.
			"prop_light_steps": true,
			"prop_light_split": 0.34,
			"prop_light_low": 0.22,
			# Hornurile integral in umbra nu trec prin `light()` deloc (masurat:
			# cu ambientul stins cad la negru absolut), deci pentru ele treapta
			# se aplica pe albedo, dupa orientarea fata de soare.
			"prop_ambient_split": 0.34,
			# ACOSTAMENT LAT: 3.1 m, nu minimul de 1.3. Vezi _shoulder_width —
			# pe platoul plat umarul se calcula din caderea terenului, care e
			# ~0, deci banda de praf ramanea o dunga si drumul se termina intr-o
			# muchie de culoare. Cu 3.1 m exista o zona de tranzitie citibila
			# intre carosabil si desert, si tot ea da si "camera" pe care o
			# cerea critica: umarul e ingropat cu SHOULDER_SINK sub teren, deci
			# marginea drumului coboara, nu se taie.
			"shoulder_min_width": 3.1,
			# TUF CREM, nu nisip de desert. SAND_MID (#D4994D) e ocru saturat —
			# pe el hornurile ar fi iesit dune, adica exact "desert cu stanci",
			# lucrul pe care brief-ul §0.1 il interzice explicit. CORAL_SAND
			# (#E9DCC0) e crem palid si e chiar culoarea din brief §9.
			#
			# Tuful UMBRIT (#C9B48E din brief) NU cheltuie un al doilea slot:
			# vertex color poate doar sa INTUNECE (memoria
			# `surfacetool-clamp-vertex-color`), iar #C9B48E e chiar #E9DCC0
			# inmultit cu (0.86, 0.85, 0.74) — deci se coboara din vertecsi
			# peste acelasi slot. SAND_MID/SAND_SHADOW raman pentru piese care
			# chiar au nevoie de alta NUANTA, nu de alta valoare.
			"ground_tint": Palette.color(Palette.CORAL_SAND),
			# VALEA ROSIE (strata_tint / strata_line / strata_fade) NU sta aici,
			# ci ca noduri editabile pe Track13 — la fel si unghiul soarelui. Sunt
			# reglaje de PISTA, nu de lume: depind de cotele si de directiile chiar
			# ale traseului asta, iar traseul se muta din editor. Exact asa s-a
			# pierdut azimutul o data deja, ramas pe traseul vechi dupa ce curba a
			# fost redesenata. Mecanismul de teren e in _build_terrain, valorile in
			# scenes/tracks/Track13.tscn, iar hook-ul in track_from_path.gd.
			# ETAJUL INALT AL TERENULUI, cu o culoare PROPRIE. Asta e reparatia
			# defectului pe care l-au numit toti patru criticii: "o singura
			# nuanta pe toata adancimea cadrului".
			#
			# Diagnostic MASURAT, nu presupus. Conul palid care umple coltul
			# din dreapta capturii la frac 0.48 NU e Erciyes (ala e la 453 m,
			# dincolo si de fog_end 300 si de FAR_PLANE 380). Sunt varfurile de
			# TEREN: UmarulCornisei si PeretelHairpinului au marginea la 40-50
			# m de camera, MasivulDeTuf la 110 m. Adica sunt in prim-plan, unde
			# ceata n-are ce sa le faca — de-aia mutarea cetii de la tan la
			# albastru a schimbat pixelii cu 2/255, sub pragul de 4%.
			#
			# Ele erau vopsite integral in `ground_tint` (CORAL_SAND), variate
			# DOAR ca luminozitate: `shade` in [0.86, 1.10], adica ±12% pe o
			# singura nuanta. O masa de 50 m inaltime cu aceeasi tenta ca berma
			# de sub roata nu are cum sa citeasca drept alt plan.
			#
			# Culoarea e derivata, nu aleasa: se pleaca de la CORAL_SAND si se
			# merge spre gri-albastru, ca departarea sa se raceasca. E aceeasi
			# perspectiva aeriana pe care o face ceata, aplicata insa acolo
			# unde ceata nu ajunge. Saturatia cade la ~40% fata de sol, si cade
			# si VALOAREA: un plan mai departe e mai inchis decat prim-planul
			# insorit, altfel sare in fata in loc sa stea in spate.
			"rock_band_tint": Color(0.46, 0.47, 0.55),
			# Linia porneste la 34 m, adica 10 m PESTE cota soselei (~24 m), ca
			# berma pe care merge masina sa ramana integral calda si zona sa
			# prinda numai masele de fundal. Fade-ul de 22 m e larg deliberat:
			# `rock_line` e o cota ABSOLUTA, si cu o trecere scurta ar aparea o
			# linie de nivel orizontala pe toate conurile deodata — exact
			# "dunga pictata" pentru care a picat peretele. Codul adauga peste
			# greutate si un zgomot de ±0.25, deci marginea iese zdrentuita.
			# RETUNAT LA INTEGRARE (30 -> 50, fade 26 -> 22). Cifra lui D era
			# masurata pe traseul lui D ("10 m peste cota soselei ~24 m"), dar
			# dupa ce traseul lui C a intrat, cotele nu mai sunt aceleasi: A
			# merge la 49.3 si B la 47.5, deci o linie la 30 punea cenusiul
			# rece pe terenul din PIATA GOREME si din PADUREA HORNURILOR, cu
			# greutate 0.74 si 0.67 — exact cele doua POI-uri a caror identitate
			# e tuful CREM CALD (vezi `_warm_tuff` din world_prop.gd, rundele lui
			# B). Regula lui D se pastreaza, doar ca se aplica pe cotele reale:
			# masele pe care le voia racite sunt varfurile de teren
			# (MasivulDeTuf 78, CanionMalDrept 58-60, PlatoulGoreme 66), toate
			# peste 58 m; drumurile sunt sub 50. La 50/22 varfurile se racesc
			# (0.36-1.00) si TOATE soselele raman la 0.00.
			"rock_line": 50.0,
			"rock_fade": 22.0,
			# MOLOZUL hornului cazut (POI D, brief §2): 0.8x din asfaltul de 8,
			# adica 6.4. Ceva mai putin decat cenusa Stromboli (6.8) fiindca
			# aici sunt bolovani de tuf pe drum, nu nisip afanat — dar tot
			# SUPRAFATA, nu hazard: pedeapsa e ca aluneci, nu ca te opresti.
			# Intervalul e declarat in scena (`custom_loose_ranges`), ca sa se
			# poata muta odata cu molozul fara sa se umble in cod.
			"loose_grip": 6.4,
			# Cer de zori, hexurile din brief §9. NU e cerul de desert
			# (albastru adanc 0.25/0.52/0.92 cu orizont auriu tare): la 13 grade
			# elevatie lumina joasa spala TOT cerul, deci si zenitul e palid.
			# Un zenit saturat langa un orizont portocaliu ar fi citit amiaza cu
			# filtru, nu rasarit.
			# COBORATE fata de hexurile din brief (B9CCE0 / F2B27A), si nu din
			# gust. Masurat pe cadrul de la frac 0.06: cerul randat avea mediana
			# 239 fata de 149 pe solul luminat — cu 90 de trepte peste ORICE
			# altceva din cadru. Consecinta se vede la planul mijlociu: siluetele
			# departate nu se retrag in ceata, se dizolva intr-un alb care e mai
			# luminos decat ele.
			#
			# Doua cauze, amandoua reparate aici. Hexurile insele sunt palide
			# (luminanta ~200 si ~190), iar peste ele `sky_cover` se ADUNA (vezi
			# nota din _build_environment) cu alfa 0.35 — implicitul, pe care
			# tema nu si-l cobora. Adunarea mai punea ~40 de trepte, deci zenitul
			# iesea 232-251 in loc de ~200.
			"sky_top": Color.html("6E88A8"),
			"sky_horizon": Color.html("C08752"),
			# Norii doar sugerati: la 0.35 stratul adunat spala tot gradientul.
			"sky_cover_alpha": 0.10,
			# BANDA DE ORIZONT (nov 2026, reteta Monument Valley pe uscat):
			# platourile de tuf cu faleze in dungi pastel, vaile cu cosuri de zana,
			# Uchisar si, departe spre ESE, Erciyes cu zapada — randate in Blender
			# din tools/blender/build_cappadocia_sky_band.py si lipite pe cer de
			# `_sky_band_material`. HAZE-ul randarii = `sky_horizon` de mai sus.
			# Podeaua benzii e acelasi tuf ca terenul jocului, luminat de acelasi
			# soare si spalat de acelasi aer rece (`fog` de mai jos); marginea ei
			# de jos e `below`, si `fog` = aceeasi culoare, ca terenul cetos sa
			# intre in podeaua pictata fara dunga.
			"sky_band": {
				"texture": "res://assets/textures/sky/cappadocia_horizon_band.png",
				"lat_min": -7.5, "lat_max": 15.0,
				"below": Color.html("BFA89C"),
			},
			# CEATA RECE, si asta e o schimbare deliberata fata de versiunea
			# calda (0.92, 0.79, 0.63) — care era in familia orizontului.
			#
			# De ce se schimba. Criticul, punctul 5: "cadrul e o singura nuanta
			# pe toate adancimile". Avea dreptate din numere: tuful e crem cald,
			# drumul e pamant cald, iar ceata era (0.92, 0.79, 0.63), adica tot
			# un bej. Cu ceata din aceeasi familie cu subiectul, departarea nu
			# se mai desprinde de prim-plan — toate cele trei planuri cad pe
			# acelasi ton si cadrul se aplatizeaza.
			#
			# Perspectiva aeriana reala merge invers: aerul imprastie albastrul,
			# deci departarea se RACESTE si se desatureaza, oricat de calda ar
			# fi lumina. E si mecanismul prin care un desert citeste adanc intr-o
			# fotografie de dimineata. Aici ceata mai are o treaba: la 300 m ea
			# vopseste Erciyes, si un munte cu zapada vazut prin bej iesea
			# silueta de caramida — o ceata rece il lasa sa fie munte.
			#
			# Nu e gri: pastreaza o urma de roz de zori (rosul putin peste
			# verde), ca sa nu contrazica cerul de rasarit de deasupra.
			#
			# CU BANDA (nov 2026), masurat pe capturi --gamecam: ceata NU mai e
			# (0.72, 0.74, 0.80) pur. Departarea se spala acum spre PODEAUA benzii
			# (`fog` = `below`), care e tuful jocului dupa ACELASI aer rece — deci
			# ramane mai palida si mai rece decat tuful din prim-plan (lectia de mai
			# sus se pastreaza), dar terenul de la 300 m intra in banda fara dunga.
			# - `fog_sky_affect` 0: altfel ceata acopera banda (pata uniforma).
			# - `fog_aerial` 0,3 (era 0,35), ca pe Monument Valley: ceata citeste
			#   cerul din harta de radianta ESTOMPATA, iar pe uscat, mai sus, aduce
			#   albastrul de sus sub orizont (teren mov sub podeaua benzii).
			# - `fog_max` 0,85: la FAR_PLANE terenul e aproape tot banda.
			"fog": Color.html("BFA89C"),
			"fog_sky_affect": 0.0,
			"fog_aerial": 0.3,
			"fog_max": 0.85,
			"hill_color": Color(0.82, 0.70, 0.56),
			# ZORI: soare CALD, si mai TARE decat pana acum — 0.95, urcat de la
			# 0.85 impreuna cu coborarea ambientului la 0.26 (runda 13).
			#
			# De ce se schimba, dupa ce 12 runde au construit geometrie care nu
			# se vedea. Criticul orb al rundei 12: "un model FATETAT randat CA SI
			# CUM ar fi neted — are poligoanele, dar nu are VALORILE: fatetele
			# vecine difera cu 2-3%". Cauza nu era in mesh. Raportul soare/ambient
			# masurat pe toate temele ne dadea printre cele mai PLATE din joc:
			#     stromboli 2.79 | CAPPADOCIA 2.83 | baikal 3.12
			#     desert 3.64    | island 5.00
			# Ambientul e independent de directie: cu cat cantareste mai mult din
			# total, cu atat mai putin are normala unei fete de MODULAT. La 0.85
			# contra 0.30, o fata intoarsa complet de la soare primea deja 28% din
			# cat primea una insorita — deci fatetele n-aveau cum sa iasa trepte.
			#
			# Perechea 0.26/0.95 e aleasa dintre echivalentele de raport (~3.65)
			# fiindca e SINGURA care nu muta media cadrului. Socotit pe modelul
			# Lambert cu soarele real al pistei (elevatie 22, azimut 205), pe trei
			# fete — insorita, oblica la 70 de grade, intoarsa:
			# Prima incercare a fost 0.95/0.26, adica exact raportul desertului
			# (3.65). NU A AJUNS: A/B pe acelasi cadru, conurile ramaneau la fel
			# de plate. Masurand pixelii pe corpul unui horn, tot conul statea
			# intre 64 si 107 din 255 — vreo 40 de puncte — desi lambert-ul
			# GEOMETRIC pe fetele lui, calculat din .glb, acopera tot 0..1.
			#
			# Lipsa era in TONEMAPPER, si e chiar capcana pe care tema desertului
			# o are deja scrisa (vezi "exposure": 1.30 acolo): FILMIC comprima
			# capatul de sus, iar tuful crem palid, la expunere 1.15, sta fix in
			# rolloff. Socotit prin tonemapper, de la fata insorita la cea
			# intoarsa:
			#   0.85/0.30  ->  189  171  145  115   ecart  73 din 255
			#   0.95/0.26  ->  191  172  143  108   ecart  84
			#   1.05/0.24  ->  194  174  144  104   ecart  91
			#   1.15/0.20  ->  197  176  142   95   ecart 102
			#   1.35/0.16  ->  202  180  143   84   ecart 118
			# Adica raportul desertului cumpara doar 11 puncte de ecart, fiindca
			# jumatatea de sus a scarii e strivita oricum. Ce se vede pe ecran nu
			# e raportul, e ECARTUL DUPA TONEMAP.
			#
			# Expunerea NU e parghia potrivita aici: coborata, aluneca toata rampa
			# in jos deodata (la exp 0.80 ecartul ramane 83) — intuneca pista fara
			# sa desparta fetele. Ce desparte fetele e distanta dintre soare si
			# ambient, fiindca doar soarele depinde de normala.
			#
			# ALES ATUNCI 1.15/0.20, raport 5.75 — teritoriul insulei, nu al
			# desertului. Ecart 102, cu 39% peste cele 73 de la care s-a plecat.
			#
			# ISTORIC, si de citit impreuna cu nota de la `ambient_energy`:
			# perechea asta a fost desfacuta de commit-ul 1612352, care a urcat
			# ambientul la 0.38 pentru hornuri si a lasat soarele pe loc — raport
			# 3.03, cu textul de aici ramas sa descrie 0.20. Runda 30 a refacut
			# raportul, mutand ambele: 1.70/0.20, tot 5.75 lit-pe-ambient, dar cu
			# nivelul urcat, ca sa nu se piarda ce castigase 1612352 pe piatra.
			#
			# Energia, NU expunerea: expunerea muta tot cadrul deodata (cerul si
			# ceata inclusiv) si n-ar fi schimbat niciun raport intre fete. Aici
			# ne trebuie fix diferenta dintre o fata si vecina ei.
			#
			# CULOAREA si AZIMUTUL raman neatinse: duc zorii si estul din brief §4,
			# iar azimutul a fost masurat contra traseului (vezi mai jos).
			"sun_color": Color(1.0, 0.82, 0.63),
			# 1.15 -> 1.70: vezi nota de la `ambient_energy` mai jos. Nu se
			# atinge separat — perechea soare/ambient e o singura decizie.
			"sun_energy": 1.70,
			# ELEVATIE 13 grade (brief §4 cere 12-15), azimut 60 (ENE, dinspre
			# vale).
			#
			# Conventia repo-ului: azimut = rotation_degrees.y + 180. Se citeste
			# din SUN_ROTATION_DEG, unde y = 135 e documentat ca azimut 315.
			#
			# Lungimea umbrei era deja socotita: la 13 grade un horn de 14 m
			# arunca 14 / tan(13) = 60.6 m, deci trece peste toata banda. Dar
			# lungimea nu e vizibilitate, si aici s-a pierdut runda trecuta —
			# CONTEAZA IN CE DIRECTIE cade, fata de directia in care privesti.
			#
			# UNGHIUL SOARELUI e pe nodul Track13 (custom_sun_rotation_deg), nu
			# aici. Motivul, pe scurt, fiindca a costat patru runde: azimutul din
			# tema fusese ales pe un traseu care intre timp a fost redesenat, si
			# nimeni nu l-a remasurat — umbrele bateau in spatele camerei. Un reglaj
			# care depinde de forma curbei trebuie sa stea langa curba, in scena, ca
			# sa se mute odata cu ea. Cifrele si compromisul sunt in .tscn.
			# Expunerea urca peste 1 fiindca soarele e slab si ambientul jos,
			# iar tuful trebuie sa ramana cea mai DESCHISA suprafata mare din
			# cadru (drumul de pamant e sub el, asfalt nu exista). Se ridica de
			# aici, nu din `sun_energy`: expunerea muta tot cadrul, energia ar
			# fi ars doar fetele insorite. Lectia calibrarii de la Okinawa, in
			# oglinda.
			#
			# DE REVERIFICAT dupa ce exista teren si decor: masoara tuful
			# insorit contra #E9DCC0 cu
			#   godot --headless --path . res://tools/Snapshot.tscn -- --track=6
			# si corecteaza de aici, ca la desert si la insula.
			"exposure": 1.15,
			# Ambient portocaliu-pal (brief §4), din CULOARE, nu din cer. La
			# zori cerul e palid-RECE sus, iar bounce-ul real vine de pe tuful
			# crem si de pe faleza rosie de sub cornisa. Ambient din cer ar fi
			# repetat capcana masurata pe Okinawa: nisip coraligen iesit
			# albastru-cenusiu.
			"ambient_color": Color.html("F0C79A"),
			# 0.38, URCAT inapoi in runda 15 de la 0.22. Motivul e masurat, si
			# rastoarna decizia rundei 13 documentata mai jos.
			#
			# Runda 13 a coborat ambientul ca sa scoata contrast pe fatete. A
			# functionat, dar a cumparat contrastul cu INTUNERIC — exact eroarea
			# pe care lead-ul a prins-o mai tarziu in textura, doar ca ea statea
			# si aici, cu o runda inainte. Socoteala, pe albedoul de tuf
			# (202,166,133 dupa `_warm_tuff`), sun_energy 1.15, expunere 1.15:
			#
			#   ambient   fata spre soare   fata intoarsa   saltul
			#   0.22           239                44          195
			#   0.30           249                60          189
			#   0.38           251                76          175
			#
			# La 0.22 o fata intoarsa de la soare iese la 44 din 255. Aia nu e
			# "crem mai inchis", e negru — si nicio textura nu o poate salva,
			# fiindca albedoul se INMULTESTE cu lumina: unde lumina e 0.25,
			# orice pigment palid ajunge oricum jos. De-aia captura citea a
			# funingine chiar si dupa ce dala a fost redesenata palida.
			#
			# Ce NU se pierde urcand: saltul dintre o fata luminata si una
			# intoarsa ramane 175 din 255, cand referinta cere ~16 pentru o
			# muchie citibila. Fatetele nu depind de infometarea umbrei — mai era
			# de zece ori marja necesara. Se plateste doar intunericul, nu
			# contrastul.
			#
			# Soarele e la 22 de grade elevatie: la un soare atat de jos multe
			# fete ale unui con primesc aproape numai ambient, deci ambientul NU
			# e lumina de umplere de fundal aici, e principala sursa de valoare
			# pe jumatate din padure. Nota de mai jos, de la 0.30, ramane ca
			# istoric.
			#
			# Argumentul de la 0.30 era: "pista are canion cu faleze in benzi si
			# SUBTERAN, adica multe fete intoarse de la un soare razant", cu
			# lectia Stromboli (0.18 -> 0.34) — prapastia care exista in geometrie
			# dar iese pata neagra plata nu se citeste. Decizie corecta la
			# momentul ei, luata insa INAINTE sa existe padurea de hornuri, si
			# niciodata remasurata dupa (aceeasi capcana ca azimutul).
			#
			# Ce s-a schimbat intre timp: pista are acum 60 de conuri fatetate cu
			# trepte de strat si taluz in prim-plan, iar ele sunt subiectul
			# cadrului. Ambientul care salva o prapastie de la a fi pata neagra
			# stergea, pe aceleasi puncte procentuale, singura sursa de valoare a
			# lor. Cine plateste mai mult: hornurile, si se vad in fiecare cadru.
			#
			# SUBTERANUL nu pierde nimic acum: pe Track13 salile subterane inca nu
			# sunt construite (StancaGoalaInterior e o scobitura de teren, nu o
			# caverna), deci nu exista nici geometrie, nici torte pe care 0.30 sa
			# le apere. Cand se construiesc, lumina lor se pune LOCAL — torte
			# OmniLight3D si CameraZone la gura pesterii, ca pe Chongqing — nu
			# aplatizand toata pista pentru un singur POI. Falezele umbrite ale
			# canionului raman acoperite: 0.26 pe langa 0.22 al desertului, iar
			# desertul e o pista tot cu faleze si tot cu soare jos. La 0.20 fata
			# intoarsa iese 95 din 255 dupa tonemap — inchisa, dar inca departe
			# de pata neagra plata de care se temea nota de la 0.30.
			# AMBIENT 0.38 -> 0.20, IMPREUNA cu soarele 1.15 -> 1.70. Se schimba
			# amandoua sau niciuna: raportul e marimea care conteaza, nivelul se
			# pastreaza mutand ce ia ambientul inapoi la soare.
			#
			# DE UNDE VENEA. Doi critici orbi, independent, au raportat "soseaua
			# n-are nicio umbra — pete difuze, fara margine, fara directie".
			# A/B-ul cu umbre ON/OFF arata insa 29.7% pixeli schimbati: umbrele
			# existau. Ce lipsea era ADANCIMEA lor. Masurat pe carosabil, cu
			# ProbeEcartSol (sonda rundei asta):
			#     umbra / soare = 0.606  — o umbra care lasa 61% din lumina nu
			# se citeste ca umbra, se citeste ca murdarie pe asfalt. De aia
			# ecartul de luminanta iesea 76 fata de 115 in referinta.
			#
			# CAUZA, si e o jumatate-de-schimbare ca la rundele 28 si 29.
			# Perechea 1.15/0.20 (raport 5.75) fusese ALEASA si masurata — nota
			# lunga de mai sus, cu tabelul prin tonemapper, o argumenteaza pe
			# larg si o descrie ca fiind in vigoare. Apoi commit-ul 1612352
			# ("Funinginea venea din lumina, nu din pigment") a urcat ambientul
			# 0.22 -> 0.38 ca sa scoata din carbune fetele intoarse ale
			# HORNURILOR, si a lasat soarele pe loc. Raportul a cazut 5.75 ->
			# 3.03 fara ca nota care il justifica sa fie atinsa: textul spunea
			# 0.20, codul spunea 0.38.
			#
			# Decizia aceea NU era gresita — masuratorile ei erau toate pe
			# PIATRA, si acolo problema era reala. Era doar aplicata global, iar
			# solul are alt material (`world_material`), alt AO copt si alta
			# problema: pe el ambientul nu salva nimic, doar spala umbra.
			#
			# DE CE MERGE SOARELE IN SUS ODATA CU AMBIENTUL IN JOS: ca sa nu se
			# repete eroarea rundei 13, care cumparase contrast cu intuneric.
			# Coborand doar ambientul, ecartul urca (98.6 la 0.15) dar cadrul se
			# inchide. Cu perechea, NIVELUL ramane: mediana carosabilului 150 ->
			# 155, iar pe hornuri fata insorita URCA (150 -> 163 pe hornSoare11).
			# Masurat, la frac 0.06:
			#     amb / soare      ecart sosea   umbra/soare   mediana sosea
			#     0.38 / 1.15  (vechi)    77.0        0.606         150
			#     0.20 / 1.55             107.2         —           150
			#     0.20 / 1.70  (ales)     112.1        0.443         155
			#     0.15 / 1.75             121.7          —           154
			# 0.20/1.70 si nu 0.15/1.75: la 0.15 p10 cade la 58.7, sub cei 80 ai
			# referintei, adica exact inchiderea de care se temea 1612352.
			#
			# Si pe HORNURI, cu ProbeCappLumina (delta fata luminata/intoarsa):
			# toate cele opt cu destui pixeli urca, 56..76 -> 78..100, iar doua
			# dintre cele marcate PLAT trec OK. Nu se plateste nimic pe piatra.
			#
			# CE SE PLATESTE, si e platit CONSTIENT: scobitura de la frac ~0.75
			# (StancaGoalaInterior) traieste numai din ambient, deci se
			# intuneca odata cu el — carosabilul in prim-plan cade de la mediana
			# 109 la 75 din 255. Se conduce inca (captura: banda si peretii se
			# citesc, minimul e 22), dar e limita.
			# NU se repara urcand ambientul inapoi: asta ar aplatiza toata pista
			# pentru un singur POI, exact ce refuza si nota de la 0.30 mai sus.
			# Cand se construiesc salile, lumina lor se pune LOCAL — torte
			# OmniLight3D si CameraZone la gura, ca pe Chongqing.
			"ambient_energy": 0.20,
			# UMBRE PORNITE, si e prima pista pe care sunt IDENTITATE, nu doar
			# contact cu solul. Implicitul e deja `true`, deci cheia nu schimba
			# comportamentul — exista ca sa aiba unde sta motivul pentru care NU
			# se stinge prima cand pica fps-ul, spre deosebire de restul
			# jocului (CLAUDE.md o da ca prima setare de stins). Pe Chongqing
			# `"shadows": false` e economie gratuita: o luna la 0.35 n-are ce
			# umbri. Aici stingerea ar sterge chiar imaginea din §0 — conurile
			# de piatra care taie drumul cu umbra lor. Ordinea de sacrificiu e
			# in brief §6: intai in subteran, unde nu se vad.
			"shadows": true,
			# (Cascada e declarata mai jos, cu restul setarilor de umbra.
			# Masuratoarea lui POI E care confirma 130: la 22 grade un horn de
			# 14 m arunca 34.7 m, padurea se intinde dincolo de 75 m, iar solul
			# din planul mijlociu s-a intunecat de la 137 la 110.)
			# ETAJUL INALT AL TUFULUI, rece — mecanismul alpin (`rock_band_tint`),
			# si e raspunsul la DEFECTUL 1 al rundei 2: o singura nuanta pe toata
			# adancimea cadrului.
			#
			# Masurat pe captura de sofer la 0.56, pe regiuni: drumul hue 31 deg,
			# dealul din stanga 41, CONUL din dreapta 31, podeaua bazinului 30,
			# iar cerul 29. Douasprezece grade intre cel mai cald si cel mai rece
			# lucru din cadru, cerul inclus — adica tot cadrul e o singura
			# familie, si singura separare ramasa era luminanta (0.21 conul fata
			# de 0.29 drumul, sub pragul de vizibilitate din lectiile rundei 1).
			#
			# 75 si nu mai putin, fiindca hornurile inalte trebuie sa arunce si
			# de la departare, iar ceata abia incepe la 140 m. Sub 60 m umbra
			# hornului urmator apare in fata masinii cat se conduce spre ea, si
			# se vede popping.
			"shadow_distance": 130.0,
			# Muchie ceva mai stransa decat implicitul de 1.4: la 13 grade umbra
			# e oricum lunga si subtire, iar blur-ul de amiaza o topea intr-o
			# pata. Contrastul dintre tuful insorit si umbra lui E imaginea
			# pistei (brief §0), deci muchia trebuie sa se vada.
			"shadow_blur": 1.0,
			# UMBRA LIPITA DE OBIECT. `normal_bias` fix (1.6, calibrat la 42 de
			# grade) impinge umbra lateral cu 1.6 * texel / sin(elevatie): 38 cm
			# la 42 de grade, dar 1.14 m la 13. Adica hornul si umbra lui nu se
			# mai ating, si exact asta reclama criticul orb ("conurile par
			# lipite peste fundal", "solul e o spoiala plata").
			#
			# Cheia deriva valoarea din elevatie si pastreaza DECALAJUL de la 42
			# de grade, nu cifra: aici iese 0.538. E pornita doar pe tema asta,
			# fiindca celelalte piste cu soare mai jos de 42 (Okinawa 33, Baikal
			# 24, Stromboli 46) arata bine acum si nu se ating fara capturi.
			"shadow_bias_from_sun": true,
			# FARA PANCAKE. Implicitul de 20 m taia din adancime chiar casterii
			# ale caror umbre sunt subiectul pistei: la 13 grade umbra are 60 m,
			# deci hornul cadea in afara feliei pastrate si nu arunca NIMIC.
			# Verificat pe captura cu un cub de control peste banda: 20 -> nicio
			# umbra, 0 -> umbra taie tot drumul. Vezi nota din _build_environment.
			"shadow_pancake": 0.0,
			"fog_depth": true,
			# 140 -> 300, si inceputul e departe DIN MECANICA, nu din gust: de
			# pe cornisa (POI C) trebuie sa se vada fundul vaii cu baloanele in
			# el, la 30-40 m sub banda si 60-150 m in fata. Cu ceata pornita de
			# la 90 m (implicitul de desert), hazardul-semnatura al pistei ar fi
			# fost o pata calda. Capatul e 300, ca pe Stromboli, fiindca Erciyes
			# si Uchisar trebuie sa fie IN ceata, nu dincolo de ea.
			# Inceputul coboara 140 -> 95. Motivul e tot reprosul de adancime:
			# cu ceata pornita de la 140 m, TOT ce se vede dintr-un canion —
			# peretele de vizavi la 40 m, coada rapei la 90 — cadea inaintea
			# ei, deci primea zero gradatie. Ceata exista, dar numai pentru
			# munte. Ca sa existe planuri, gradientul trebuie sa inceapa in
			# interiorul scenei jucate, nu dincolo de ea.
			#
			# Baloanele din vale (POI C, 60-150 m sub banda) raman clare:
			# fog_depth_curve e 1.4, deci la 95-150 m ceata a acumulat sub 15%
			# — o racire abia perceptibila pe silueta, nu o pata. Ce inghite ea
			# de fapt e intervalul 200-300, unde oricum nu e nimic jucabil.
			"fog_begin": 95.0,
			"fog_end": 300.0,
			# ERCIYES pe orizont: vulcanul cu zapada care se vede din toata
			# Cappadocia. Modelul e din kitul propriu (PR #364), nu imprumutat
			# de la alta tema — spre deosebire de Baikal si Stromboli, care au
			# stat pe siluete de imprumut pana le-a venit kitul.
			#
			# `horizon_class: ""` = pastreaza ATLASUL modelului, nu-i intinde o
			# clasa triplanara peste el. Verificat in GLB, nu presupus: UV-urile
			# lui erciyes.glb cad pe sloturile 2 / 22 / 29 (SAND_SHADOW la poale,
			# FOAM_WHITE zapada, MARBLE_GREY roca) — exact randul "Erciyes cu
			# zapada" din brief §4. O clasa de roca peste ele ar sterge calota,
			# capcana masurata pe varful alpin (crestele ieseau portocalii ca
			# dunele).
			"horizon_model": "res://assets/models/cappadocia/rocks/erciyes.glb",
			"horizon_picks": [["Erciyes"], ["Erciyes"]],
			"horizon_class": "",
			# Doua inele, nu trei, si amandoua sub fog_end 300 (vezi mai sus).
			# Erciyes e un masiv, nu un butte de desert: inelul departat il ia la
			# 1.35, cel apropiat la 0.95, ca sa existe adancime intre ele.
			# Degajarea (110 / 135 m) e mai mare decat implicitul de desert
			# (95 m) fiindca piesa e lata — aceeasi socoteala ca la varful alpin.
			# Numarul e mic (3 + 3) fiindca Erciyes e UN munte real, nu un lant:
			# saisprezece copii ale lui ar fi mintit despre unde esti.
			# ERCIYES E DEJA CAT UN MUNTE IN .GLB, si asta a fost o
			# masuratoare, nu o presupunere. Modelul are 288,2 m latime la
			# scara 1 (raza 144,1 m); inelele cereau scale 0,95 si 1,35, adica
			# raze de 116-164 si 165-233 m. Degajarile declarate (110 si 135 m)
			# erau sub JUMATATE din raza, iar testul de degajare din
			# `_build_horizon` compara doar CENTRUL candidatului cu soseaua —
			# nu stie nimic despre gabaritul modelului. Rezultatul, vazut in
			# captura de la frac 0,015: flancul muntelui statea peste piata din
			# Goreme ca un perete maro pe jumatate de cadru, cu centrul cuminte
			# la 110 m de drum.
			#
			# Se corecteaza pe amandoua axele, ca sa ramana coerent:
			#   - `scale` coboara la 0,42 si 0,60 -> raza 51-73 m si 73-104 m,
			#     adica o silueta de munte, nu un masiv care intra in sat;
			#   - `clear` urca peste raza MAXIMA a inelului (110 si 150 m),
			#     deci chiar si tragerea cea mai mare a lui randf_range ramane
			#     afara din drum.
			# Inaltimea nu se pierde: la 0,60 varful are 108 m si sta la 240+ m,
			# deci se ridica pe cer bine peste `fog_end` 300 — exact rolul cerut
			# in brief §5.4 (silueta cu zapada, sub ceata).
			# DEGAJARILE SE MASOARA, NU SE ALEG. Cu 120/150 m doua sloturi din
			# sase nu incapeau deloc, iar cele care incapeau erau impinse la
			# 340-354 m — adica inelul „apropiat" de 190 m nu exista in fapt,
			# si garda striga „3/6 siluete" la fiecare rulare. Masurat cu
			# ProbeCappHorizon, pe razele disponibile din centroid degajarea
			# MAXIMA e 100,2 m pe un slot si 145,5 m pe altul: pista se
			# auto-intersecteaza, deci nicio raza nu se departeaza mai mult.
			# Pragul nu se putea satisface, oricat de departe ai fi impins.
			#
			# Se coboara la ce permite geometria, ramanand peste raza REALA a
			# piesei (288,2 m latime la scara 1 -> 60,5 m raza la 0,42 si
			# 86,5 m la 0,60): 100 m tine flancul afara din sosea cu marja pe
			# amandoua inelele, si toate cele sase siluete se aseaza. Pragul e
			# egal fiindca slotul cel mai strans (100,2 m) il fixeaza: orice
			# valoare peste el lasa iar un gol in orizont.
			# SCOASE din nov 2026 (`horizon_rings: []`, NU `horizon_model` gol, care
			# porneste siluetele de rezerva): departarea o da banda de orizont
			# (`sky_band`), cu UN Erciyes la 30 km spre ESE, cum e in realitate.
			# Cele sase copii de 50-110 m de la 190-290 m stateau ca fantome cenusii
			# in fata benzii (alta ceata decat ea) si sase vulcani mint despre loc.
			# Istoricul de mai sus (scale/clear) ramane ca nota, pentru cine le
			# readuce.
			"horizon_rings": [],
			# FARA GARD, ca pe Alpi si pe Stromboli — dar aici e chiar mecanica
			# pistei, nu doar tonul ei: brief §2 POI C cere cornisa Vaii Rosii
			# "fara parapet pe dreapta". O panglica rosie pe buza vaii ar fi
			# taiat exact frica de gol pe care o vinde portiunea. `walls: false`
			# scoate SI coliziunea, deliberat; riscul ramane declarat in teren
			# (`custom_ravines` + RespawnZone), ca pe Alpi.
			"walls": false,
			# Nici borduri rosu-alb: satul sapat in tuf si drumul de pamant bat
			# spun "drum", nu "circuit". Aceeasi decizie ca pe Alpi si Stromboli.
			"kerbs": false,
			# Falezele in benzi ale canionului (POI D) sunt TEREN modelat plus
			# module de kit (`cliff_band_module.glb`), nu falezele procedurale
			# de canion ale desertului: alea vin intr-o singura culoare si ar fi
			# ascuns chiar benzile roz/rosii care sunt subiectul portiunii.
			"cliffs": false,
			# Decorul se aseaza de MANA (DecorManual), ca pe Chongqing: satul,
			# padurea de hornuri, via si salile subterane sunt compozitii, nu
			# statistica de benzi. Cand apare un kit "cappadocia" in TrackDecor,
			# aici se pune "bands" si cheia de mai jos incepe sa conteze.
			"decor": "none",
			# Numele CORECT al kitului, desi el nu exista inca in TrackDecor.
			# Cu `"decor": "none"` cheia nu se citeste, deci nu se poate ajunge
			# pe ramura implicita de desert din `_place_band_prop`. Se scrie asa
			# ca sa nu trebuiasca schimbata cand vine kitul — Chongqing a facut
			# invers (a imprumutat "stromboli") si cheia a ramas o minciuna in
			# fisier.
			"props": "cappadocia",
			# TUF, adica roca MOALE si PALIDA. Alegerea e PROVIZORIE si vine cu
			# masuratoarea ei, fiindca NICIO clasa existenta nu ajunge singura
			# pe cremul cerut — si mai bine sta scris aici decat descoperit din
			# nou pe o captura.
			#
			# Masurat direct in dale (media RGB a PNG-ului de clasa):
			#   "rock"        (141,  97,  58)  gresie calda de canion
			#   "coral_rock"  ( 91,  89,  90)  gri neutru INCHIS
			#   tinta, CORAL_SAND #E9DCC0 = (233, 220, 192)
			# Raportul tinta/dala e PESTE 1 pe toate canalele la amandoua
			# (rock: 1.65/2.27/3.31), iar `albedo_color` poate doar sa
			# INTUNECE — deci nici `rock_class` gol cu `rock_tint` nu ajunge
			# acolo. E exact cazul `village_plaster`, care s-a rezolvat cu o
			# intrare in `CLASS_LIFT` (ridici DALA, apoi corectezi nuanta).
			#
			# Dintre cele doua, `coral_rock` e alegerea, si tot din masuratoare:
			# fiind gri NEUTRU, dupa o ridicare la luminanta 0.87 iese
			# (224, 220, 222) si tenta care ramane de aplicat e (1.04, 1.00,
			# 0.87) — practic doar o taiere de albastru, realizabila. `rock`
			# ridicat la aceeasi luminanta iese (255, 207, 124) si ar cere 1.55
			# pe albastru, adica ar ramane piersica. Contraintuitiv, dar asta
			# spun cifrele: dala CALDA e cea care nu poate ajunge crem.
			#
			# ATENTIE la ce e `coral_rock` azi: e gradata spre VOLCANIC_BLACK
			# cu lift NEGATIV (tools/process_class_textures.gd), adica e
			# deliberat partea INCHISA a paletei insulare — bazalt de recif, nu
			# calcar. Pana cand primeste "coral_rock"/"tuff" o intrare in
			# `CLASS_LIFT`, hornurile vor iesi gri, nu creme. De facut la pasul
			# de teren si decor, nu aici: e o schimbare in pipeline-ul de
			# texturi, si atinge si Okinawa daca se face pe clasa existenta —
			# deci probabil o clasa "tuff" NOUA pe acelasi PNG, mecanica prin
			# care `volcanic_rock` a rezolvat bazaltul fara sa atinga desertul.
			"rock_class": "coral_rock",
			# Molozul hornului-rampa (POI D) e din acelasi tuf cu hornul. Fara
			# steag ar fi mostenit oricum `rock_class`, deci cheia e redundanta
			# ca efect — se scrie fiindca hornul-rampa e explicit moloz de TUF
			# in brief, si cand vine clasa de tuf de mai sus aici e al doilea
			# loc unde se schimba, si trebuie sa fie vizibil ca sunt doua.
			"rockfall_class": "coral_rock",
			# DRUM DE PAMANT BATATORIT PALID, nu nisipul auriu implicit
			# (DIRT_ROAD_COLOR #CCA86E, nisipul Dunelor): pe un platou de tuf
			# praful de pe drum E tuf macinat, nu nisip de desert. Pista declara
			# `custom_road_surface = "dirt"`; cheia asta ii da culoarea, la fel
			# cum `ice_road_tint` o da pe Baikal.
			#
			# Brief §9 cerea #C9B28A, si masurat era prea saturat: 0.31, adica
			# de doua ori terenul crem din jur (CORAL_SAND 0.18) si de patru ori
			# hornurile (CONCRETE 0.07 dupa remapare). Iesea cel mai saturat
			# element din cadru — banda tragea privirea de pe formatiuni, adica
			# exact pe dos fata de POI, unde subiectul sunt conurile. Nu e o
			# chestiune de gust: dupa ce hornurile s-au dus pe crem, drumul a
			# ramas singurul lucru portocaliu, deci referinta din brief tinea de
			# o paleta care intre timp s-a schimbat.
			#
			# Corectia se masoara PE CADRU, nu pe hex: soarele de zori (13°) e
			# portocaliu si se inmulteste peste albedo, iar `road_material`
			# imparte culoarea la SAND_MACRO_MEAN (0.85), ceea ce mai ridica o
			# data saturatia. Cu #C9B28A banda iesea la 0.76 in cadru, langa un
			# teren de 0.56 — de doua ori distanta pe care o arata hexurile.
			# #CDC0A8 a coborat-o la 0.65, tot peste teren.
			#
			# #D3CBBD inchide restul: masurat in cadru da ~0.57, adica exact
			# terenul de langa ea, si ramane cu ~25 de luminanta sub tuful din
			# hornuri — banda se citeste in continuare ca drum, prin VALOARE, nu
			# prin croma. Schimbarea e pe TEMA, deci pe toata pista.
			"dirt_road_tint": Color.html("D3CBBD"),
			# Praful ridicat de roti: acelasi tuf, doar mai inchis (umbra din
			# interiorul norului). SAND_SHADOW ar fi fost #915D27, maro ars —
			# praf de pamant arat, nu de piatra moale macinata.
			"dust_color": Color(0.78, 0.70, 0.56),
			# Scurtaturile (via de la POI E, ocolul lung din canion) sunt tot
			# pamant batut, cu o idee mai inchis decat banda principala: nu sunt
			# calcate de sase masini pe fiecare tur.
			"branch_tint": Color(0.72, 0.63, 0.48),
			"branch_surface": "dirt_road",
			# FARA APA, si cheia se scrie explicit tocmai fiindca ultimele trei
			# teme au avut. Cappadocia e platou uscat: valea de sub cornisa e
			# GOALA — in ea urca baloanele. Fara steag, `_build_water` ar fi
			# citit implicitul si "vale adanca langa drum" e chiar tiparul in
			# care Baikal, Stromboli si Chongqing aveau mare.
			"water": false,
		},
	}
	# OKINAWA (Track20, docs/track_briefs/okinawa.md §4, pasul 2 din §7): pleaca
	# din COPIA lui "island" (marea, golful, ambientul, decorul de banda), cu
	# override-uri minime. "island" NU se editeaza: Track08 il foloseste si
	# trebuie sa ramana bit-identic. Cerul de furtuna si paleta fina vin mai
	# tarziu; aici doar cele trei lucruri cerute de fundatie.
	var oki: Dictionary = (_themes_cache["island"] as Dictionary).duplicate()
	oki.merge({
		# Nisip coraligen alb-crem pe aleea B (`custom_dirt_ranges`), nu ocrul
		# prafuit al insulei de Track08.
		"dirt_road_tint": Color(0.86, 0.82, 0.72),
		# Decizia dezvoltatorului (11 oct 2026): fara margine rosie pe drum si
		# nisip peste tot. Bordura rosu-alb e mobilier de circuit (ca pe Alpi);
		# gardul exterior ramane COLIZIUNE (digul si golful au apa langa drum,
		# fara el masinile ies in mare) dar fara panglica rosie (`wall_visible`,
		# ca la tema care isi face bariera din scenografie). Parapetul podului
		# nu asculta de cheie. `inland_tint` (verdele 0.85 al insulei) se
		# stinge, deci solul ramane `ground_tint` CORAL_SAND pe toata pista.
		"kerbs": false,
		"wall_visible": false,
		# Issue #608 (30 oct 2026, de la volan): „nu pot iesi de pe drum". Cauza,
		# masurata cu `tools/ProbeEdgeCross.tscn`: soseaua sta la +1,6..2,0 m, deci
		# regula „exterior SAU inaltat > 1 m" punea gardul invizibil pe AMBELE
		# parti, pe tot turul — si pe uscat, unde nu era nicio apa de oprit.
		# Acum ramane doar langa apa (dig, pod, mal), ca pe Ha Long.
		"walls_water_only": true,
		"inland_tint": null,
		# Soare de dupa-amiaza tarzie din VSV, ~25 grade. Aceeasi cifra ca
		# `custom_sun_rotation_deg` din Track20.tscn (conventia busolei din
		# gen_okinawa_route.py: 180 - y = 250 = VSV).
		"sun_rotation_deg": Vector3(-25, -70, 0),
		# Ceata 140 -> 350 m: castelul trebuie sa se vada intreg de la ~250 m
		# (brief §2.0), iar ceata implicita (90 -> 250) il inghite.
		"fog_begin": 140.0,
		"fog_end": 350.0,
		# LUMINA DE INSULA INSORITA. Mostenite de la "island", patru lucruri
		# faceau cadrul sa citeasca a zi innorata, nu a dupa-amiaza tropicala:
		# - `fog_sky_affect` implicit 1.0: ceata de adancime vede cerul la
		#   infinit, deci albastrul temei nu ajungea NICIODATA pe ecran — toata
		#   fasia de sus era culoarea cetii, alb-palid. La 0.35 cerul ramane cer.
		# - ceata palida (0.82, 0.91, 0.93): departarea se spala spre alb in loc
		#   sa se raceasca spre albastru (memoria ceata-in-familia-solului).
		# - soare aproape alb + ambient bej: fata luminata si cea din umbra aveau
		#   aceeasi nuanta, doar alta luminozitate. Cald in lumina, rece in umbra
		#   e contrastul care citeste "soare". Ambientul ramane CULOARE, nu cer
		#   (memoria ambient-din-cer-respins-masurat), doar mai rece.
		"sky_top": Color(0.12, 0.36, 0.80),
		"sky_horizon": Color(0.42, 0.64, 0.90),
		"sun_color": Color(1.0, 0.90, 0.74),
		# BANDA DE ORIZONT (nov 2026, ca pe Ha Long / Fiordland): marea pana la
		# orizont, recifele, Kerama, Ie-jima cu conul, coasta insulei mari si
		# Yanbaru, randate in Blender din tools/blender/build_okinawa_sky_band.py
		# si lipite pe cer de `_sky_band_material`. HAZE-ul randarii = `sky_horizon`
		# de mai sus.
		"sky_band": {
			"texture": "res://assets/textures/sky/okinawa_horizon_band.png",
			"lat_min": -7.5, "lat_max": 15.0,
			"below": Color.html("344F73"),
		},
		# Ceata nu mai acopera cerul (0.2 -> 0): altfel banda iese o pata palida
		# (memoria cerul-temei-ascuns-de-ceata). `fog_aerial` 1.0 trage marea de la
		# 350 m spre CERUL din spatele ei, adica spre marea pictata, fara cusatura.
		"fog_sky_affect": 0.0,
		"fog_aerial": 1.0,
		# Ceata ramane la 85% la fog_end (ca pe Fiordland), nu 100%: vaporul,
		# macaraua podului si coroanele de la 300 m pastreaza ceva din culoarea lor
		# in loc sa fie decupaje albastre plate, iar dealul de nisip din nord nu se
		# invineteste. Imbinarea apei nu se misca: si apa isi pastreaza 15% din
		# culoarea ei, iar `below` / marea benzii sunt alese chiar pe culoarea
		# masurata a apei jocului la 350 m (49, 97, 158 fata de 50, 96, 158).
		"fog_max": 0.85,
		"fog": Color(0.66, 0.80, 0.93),
		# FUNDALUL: din nov 2026 il da banda de orizont (vezi `sky_band` si
		# `horizon_rings` gol, mai jos). Modelul si cheile lui raman declarate ca sa
		# nu se mosteneasca cele din `island` (insulele Track08, clasa
		# `coral_rock`); fara inele, din el nu se construieste nimic.
		"horizon_model": "res://assets/models/okinawa/effects/okinawa_horizon.glb",
		"horizon_picks": [],
		"horizon_class": "",
		# Scatterul: vocabularul kitului Okinawa (fukugi, pin, cicade, pandanus...),
		# NU al insulei generice (cocotieri). Vezi `TrackDecor._build_oki_carpet`.
		# "island" ramane neatins: Track08 bit-identic.
		"props": "okinawa",
		# Raza amprentei la baza e calculata o data per (mesh, transformare relativa):
		# 1000 de tufe din acelasi .glb au aceeasi cheie. Fara cache, Okinawa citea
		# varfurile de pe GPU pentru fiecare nod ramas WorldProp (~3,7 s din incarcare).
		"prop_foot_cache": true,
		"prop_contact_flat": ["hibiscus_bush", "cycad", "bougainvillea", "pandanus", "fan_palm",
			"fukugi_tree_a", "fukugi_tree_b", "fukugi_tree_c", "ryukyu_pine", "banyan_tree"],
		# Inelele 3D de fundal (Ie si trei Kerama, 230-340 m, pozitii fixe in mare)
		# sunt SCOASE din nov 2026: departarea o da banda de orizont (`sky_band`),
		# cu Ie-jima si conul ei la NV si Kerama la V-SV, la kilometri. Siluetele 3D
		# stateau in fata ei ca fantome palide (alt fog decat banda), iar conul 3D
		# al lui Ie dubla conul pictat din spate. Lista goala, NU `horizon_model`
		# gol: modelul gol porneste siluetele de rezerva (`_build_horizon_fallback`).
		# Ha Long porneste din copia temei asteia si isi scrie singura inelele.
		"horizon_rings": [],
	}, true)
	_themes_cache["okinawa"] = oki
	# TRANSFAGARASAN (Track21, docs/track_briefs/transfagarasan.md §4, pasul 2 din
	# §7): pleaca din COPIA lui "alpine" (cer de altitudine, ceata albastruie,
	# decor "bands" cu props alpine, fara ziduri/borduri), cu override-uri minime.
	# "alpine" NU se editeaza: Track09 il foloseste pana la swap si trebuie sa ramana
	# bit-identic. Apa NU intra in tema (`water` ramane false): lacurile Vidraru si
	# Balea si Oltul sunt `custom_ravine_water` pe scena, deci doar culoarea apei
	# se spune aici (verde-inchis rece, nu albastru de mare).
	var tf: Dictionary = (_themes_cache["alpine"] as Dictionary).duplicate()
	tf.merge({
		# Pajiste alpina rece, scurta (#7D9A4E), nu verdele cald al Alpilor.
		"ground_tint": Color(0.49, 0.60, 0.31),
		# Iarba randata iese H 59 (oliv-galben), nu H 83: cauza masurata prin A/B pe
		# lume inghetata (sun_color alb => H 87, sun_color mild => H 74, curent =>
		# H 59) e SOARELE, care taie albastrul si lasa rosul. Terenul primeste o
		# tenta precompensata, ca iarba SA IASA #7D9A4E sub soarele ramas neschimbat.
		"terrain_ground_tint": Color(0.33, 0.60, 0.27),
		# Stancile risipite pe pista sunt sistul Transfagarasanului (clasa `tf_schist`,
		# aceeasi cu Prometeu si portalul de stanca), nu granitul Alpilor mostenit:
		# acelasi material partajat ca piesele din kit, deci o clasa in minus.
		"rock_class": "tf_schist",
		# VERSANTUL (brief §0.1, dioramei): sist cenusiu-verzui la vedere pe pantele
		# abrupte, zapada veche sus, pajiste doar pe pantele line. Mecanismele
		# (`scarp_tint` pe panta, `rock_band_tint`/`snow_tint` pe cota) exista deja
		# in `_build_terrain`; tema "alpine" de la care pornim avea cotele ei
		# (rock 46 / snow 72 m), prea sus pentru o sosea care culmineaza la 43 m si
		# cu un granit cald. Aici cotele sunt ale Transfagarasanului (drumul urca
		# de la 0 la 43 m, masivul la 85-105 m), iar tenta e precompensata pentru
		# soarele cald, ca sistul sa iasa #7E8478.
		"savanna_grass_w": 1.0,
		"scarp_tint": Color(0.33, 0.43, 0.44),
		"scarp_slope_deg": 16.0,
		"scarp_fade_deg": 7.0,
		"rock_line": 34.0,
		"rock_fade": 14.0,
		"rock_band_tint": Color(0.33, 0.43, 0.44),
		# Molizii din benzi: molidul carpatin cu COROANA PUNCTATA (dec 2026), ca stolurile din
		# DecorManual (vezi `_stipple_band_pines`). Pana atunci `pine_crown_class: tf_jneapan`
		# pe conurile din `trees/alpine_pines.glb`, fisier ramas al Alpilor.
		"pine_stipple_glb": "res://assets/models/transfagarasan/plants/spruce_%s.glb",
		# Amprenta de la baza pieselor se memoreaza per (mesh, transformare relativa):
		# DecorManual are sute de piese din aceleasi GLB-uri (casa, zid, aflorimente)
		# si fara cache fiecare isi aducea varfurile de pe GPU.
		"prop_foot_cache": true,
		"prop_contact_flat": ["bujor_de_munte", "wood_stack", "hay_bale", "snow_pole", "schist_outcrop_a", "schist_outcrop_b", "schist_outcrop_c", "scree_cone"],
		"snow_line": 44.0,
		"snow_fade": 14.0,
		"snow_tint": Color(0.80, 0.90, 1.0),
		# PETICE DE ZAPADA VECHE pe versantii inalti (vezi _build_terrain): petice cu
		# margine taiata, nu tenta. Culoarea e precompensata spre albastru ca sa iasa
		# alb-neutru sub soarele cald (1; 0.85; 0.66).
		"snow_patches": {
			"snow_color": Color(0.80, 0.92, 1.0),
			"snow_y0": 14.0, "snow_y_ramp": 14.0, "snow_cover": 0.55,
			"road_clear": 8.0, "road_ramp": 6.0,
		},
		# Soare de dupa-amiaza tarzie din VNV (~290 grade, 25 de grade elevatie),
		# cald-auriu (#FFD9A8). Busola 180 - y = 290 => y = -110. Azimutul se
		# remasoara pe traseul real (memoria azimutul-soarelui-fata-de-drum).
		"sun_rotation_deg": Vector3(-25, -110, 0),
		"sun_color": Color(1.0, 0.85, 0.66),
		"sun_energy": 1.1,
		# Ambient de altitudine, rece (#B8CCE0 la 0.3): umbrele de pe zapada albastre.
		"ambient_color": Color.html("B8CCE0"),
		"ambient_energy": 0.30,
		# Aer de 2000 m: zenit mai saturat decat pe Alpi (#2F6FD0), orizont alb-cald.
		"sky_top": Color(0.18, 0.44, 0.82),
		# Orizontul = AERUL din banda pictata (HAZE in
		# build_transfagarasan_sky_band.py) = `fog` mostenit din "alpine". Inainte
		# de banda `fog_sky_affect` era 1 si tot cerul vizibil din camera de joc
		# iesea exact culoarea cetii (masurat (220, 238, 254) pe ecran); acum cerul
		# isi arata gradientul, iar orizontul lui ramane acelasi albastru-pal.
		"sky_horizon": Color(0.72, 0.83, 0.94),
		# BANDA DE ORIZONT (nov 2026, dupa Ha Long / Monument Valley / Fiordland):
		# Muntii Fagarasului randati in Blender din
		# tools/blender/build_transfagarasan_sky_band.py si lipiti pe cer de
		# `_sky_band_material`: creasta principala (sist, caldari, petice de
		# zapada) spre E si V, culmile impadurite ale Argesului si marea de nori
		# spre S/SE, campia Tarii Fagarasului spre N, plus planul 0 — masive mari
		# la 0,8-1 km pe directiile camerei de joc, care dau scara. Imbinarea cu
		# terenul jocului se face pe AER: fundul vailor din banda e in pacla de
		# culoarea cetii (vezi VALLEY_* in script), deci terenul care intra in
		# ceata la fog_end continua in vaile pictate. `below` = acea pacla.
		"sky_band": {
			"texture": "res://assets/textures/sky/transfagarasan_horizon_band.png",
			"lat_min": -7.5, "lat_max": 15.0,
			"below": Color(0.72, 0.83, 0.94),
		},
		# Cu banda: `fog_sky_affect` 0, altfel ceata acopera banda (pata uniforma).
		# Restul cetii ramane cel mostenit din "alpine", masurat pe capturi: `fog`
		# (0.72, 0.83, 0.94) = `sky_horizon` = aerul benzii, `fog_aerial` 0,35 si
		# opacitate plina la fog_end. Pe uscat nu se urca `fog_aerial` (lectia de
		# pe Monument Valley: aduce albastrul cerului estompat sub orizont), iar
		# opacitatea plina e chiar ce leaga terenul de pacla din vaile benzii
		# (terenul cetos (192, 218, 238) pe ecran, pacla benzii la fel).
		"fog_sky_affect": 0.0,
		"fog_begin": 140.0,
		"fog_end": 370.0,
		# Apa de lac de munte: transparenta la mal (turcoaz rece), verde-inchis
		# in adanc (Vidraru). Spuma si luciul coborate: lac, nu mare.
		"water_shallow_slot": Palette.ICE_TURQUOISE,
		"water_deep_slot": Palette.SEA_DEEP,
		"water_shore_slot": Palette.ROCK_LIGHT,
		"water_foam": 0.15,
		"water_glint": 0.5,
		# FUNDALUL (brief §1/§4, inventory_g.md): creasta Fagarasului la est, marea de
		# nori in vaile din E/SE si campia la nord, din `transfagarasan_horizon.glb`
		# (6 noduri, copii directe ale radacinii). Tema "alpine" de la care pornim are
		# `horizon_picks`/`horizon_classes` pentru MountainPeak: aici se GOLESC/se
		# inlocuiesc, altfel o lista de tema bate `picks` din inel. Clasa goala =
		# atlasul modelului (zapada, poalele verzi si campia sunt pictate in sloturi;
		# o clasa de roca le-ar sterge).
		#
		# Unghiul e in conventia `_build_horizon` (cos pe X, sin pe Z fata de
		# centroid): Godot x = est, z = -nord, deci E = 0, SE = +45, N = -90. Bucla
		# are ~445 x 600 m, centroidul (26, -62), iar latura de est (drumul propriu-
		# zis) trece la x = 200..240: cautarea pe raza impinge creasta pana la
		# `clear` (80 m) de sosea, adica ~300 m, sub fog_end 370 < FAR_PLANE 380
		# (memoria efecte-de-fundal-cote-legate). `_build_horizon` stinge singur
		# aruncarea de umbra pe siluete (memoria caster-departat-fura-umbra).
		#
		# `"dy"` (cheie noua, doar aici): coboara piesa SUB `ground_y - 4`. Norii (17 m
		# grosime) si campia trebuie sa stea in vai, sub cota drumului.
		"horizon_model": "res://assets/models/transfagarasan/effects/transfagarasan_horizon.glb",
		"horizon_class": "",
		"horizon_classes": {},
		# Creasta iesea bej: MARBLE_GREY 29 (#B8B4AC, gri CALD) sub soarele #FFD9A8.
		# Pe PAINTED_METAL 11 (#7692A8, gri-albastrui) iese gri-verzui rece, tinta
		# #7E8478; zapada (FOAM_WHITE) si poalele verzi raman pe atlas.
		"horizon_slot_remap": {29: 11},
		"horizon_picks": [["FagarasRidge_A"], ["FagarasRidge_B"], ["FagarasRidge_C"],
			["CloudSea_A"], ["CloudSea_B"], ["FagarasPlain_A"]],
		# Inelele 3D de fundal (creasta, marea de nori, campia, 200-340 m) sunt
		# SCOASE din nov 2026: departarea o da banda de orizont (`sky_band`), iar
		# siluetele low-poly de la 200-340 m stateau in fata ei cu alt stil si alta
		# ceata (pe captura de la 0,45 varful inelului acoperea creasta pictata).
		# Lista goala, NU
		# `horizon_model` gol (modelul gol porneste siluetele de rezerva) si NU
		# cheia lipsa (porneste inelele implicite cu modelul de mai sus).
		# Inelele vechi sunt in istoricul git (inainte de nov 2026).
		"horizon_rings": [],
	}, true)
	# Rampele de saritura (issue #610): piatra de drum de munte, cu buza de beton.
	tf["ramp_style"] = {"body": "tf_stone", "lip": "concrete"}
	_themes_cache["transfagarasan"] = tf
	# HA LONG (Track22, docs/track_briefs/halong.md §4, pasul 3 din §7): pleaca
	# din COPIA lui "okinawa", singura tema cu mare cu ADANCIMI (water_*_slot,
	# water_tint, SEA_NEAR_DEPTH) — iar aici jumatate din pista e pe apa.
	# Cheile de cer/ceata/fundal ale lui "okinawa" (`sky_band`, `fog_*`,
	# `horizon_rings`) se suprascriu TOATE aici: banda Okinawei nu ajunge in golful
	# vietnamez. O cheie noua in "okinawa" se verifica pe o captura Track22.
	#
	# DIFERENTA CENTRALA fata de Okinawa, si principalul risc al temei (brief
	# §0.1, decizia 3.1.5): Okinawa e TURCOAZ TRANSPARENT de recif, Ha Long e
	# VERDE-JAD OPAC de golf cu sediment din delta. Daca pista citeste
	# "Okinawa", e tocmai greseala pe care briful o numeste. Se masoara DUPA
	# remap, in joc (memoria monocromia-se-masoara-dupa-remap), iar axa care
	# decide e SATURATIA, nu luminanta (memoria apa-stilizata-de-noapte).
	var hl: Dictionary = (_themes_cache["okinawa"] as Dictionary).duplicate()
	hl.merge({
		# COTA MARII NU SE PUNE AICI. `sea_level_offset` e @export pe Track, iar
		# `TrackFromPath._ready` il scrie din `custom_sea_level_offset`, DUPA ce
		# tema s-a aplicat — deci o cheie de tema cu numele asta e citita de
		# nimeni (prima versiune o pusese aici si sonda a raportat marea la
		# -0.99, adica implicitul -7, nu valoarea scrisa). Pe Ha Long offsetul
		# trebuie sa fie -5.99, nu implicitul -7, fiindca e cota marii RELATIV
		# la media cotelor soselei: vezi `custom_sea_level_offset` in Track22.tscn
		# si garda de apa din tools/gen_halong_route.py.
		# Apa de golf: verde-jad opac (#4A7A6B), mai deschisa la mal (#6E9B86),
		# aproape negru-verde in umbra turnurilor. Sloturile sunt cele de mare
		# (nu de lac, ca pe Transfagarasan): adancimea exista si conteaza.
		"water_shallow_slot": Palette.TROPICAL_GREEN,
		"water_deep_slot": Palette.SEA_DEEP,
		"water_shore_slot": Palette.ROCK_LIGHT,
		# Apa OPACA: spuma mica (golf adapostit, nu recif cu valuri sparte) si
		# luciu redus — sedimentul mancă reflexia difuza, dar lasa Fresnel-ul
		# razant, care e ce da luciul de pe chase cam (memoria apa-iluminata-v12).
		"water_foam": 0.18,
		"water_glint": 0.55,
		# Calcarul de carst: cenusiu-deschis in soare (#A8A49A). Clasa e cea a
		# calcarului Ryukyu (aceeasi roca), cu tenta proprie — brief §4.
		# NISIP AURIU (cerinta dezvoltatorului, oct 2026: "it's a tropical place
		# i want a tropical sunny golden hour vibe").
		#
		# Cifra e MASURATA pe plaja din diorama acceptata
		# (`halong_diorama_v1.jpg`, 377 de esantioane filtrate pe hue 25-60,
		# saturatie 0,20-0,55, valoare > 0,60): **#E5D2A0, hue 43, saturatie
		# 0,30**. Vechiul `8E8C84` avea saturatie 0,03 — gri neutru, exact ce se
		# vedea in joc ca "nisip gri uniform" si ce a numit si constructorul
		# POI-ului D ca diferenta fata de bara.
		"ground_tint": Color.html("E5D2A0"),
		# ORA DE AUR: soare JOS din ESE (~110 grade busola, 18 grade elevatie).
		# Elevatia coboara de la 30 la 18 — asta e ce face ora de aur: unghi mic,
		# umbre lungi, lumina care intra pe sub coroane in loc sa cada vertical.
		# AZIMUTUL RAMANE 70 (busola 180 - y = 110): el e verificat de garda de
		# azimut din generator, care masoara reperele in cadru — nu se schimba
		# fara sa se reruleze ea (memoria azimutul-soarelui-fata-de-drum).
		"sun_rotation_deg": Vector3(-18, 70, 0),
		# Chihlimbar cald, nu alb-cald: hue ~38, cat sa imbrace nisipul si
		# calcarul fara sa faca totul portocaliu.
		"sun_color": Color(1.0, 0.89, 0.72),
		# 1,35 in loc de 1,1: la 18 grade lumina strabate mai multa atmosfera,
		# deci sursa trebuie mai tare ca scena sa nu iasa intunecata.
		"sun_energy": 1.35,
		# Ambient de ora de aur (#D6CBB4 la 0.34): gri-CALD care bate spre
		# chihlimbar, nu albastru-gri rece. Umbrele raman citibile si colorate
		# (memoria umbra-fara-culoare-e-negru-mort) — doar ca pe o plaja
		# tropicala la apus ele sunt calde, nu albastre.
		"ambient_color": Color.html("D6CBB4"),
		"ambient_energy": 0.34,
		# Cer de ora de aur: albastru ceva mai adanc sus (#5E92C8), CHIHLIMBAR
		# la orizont (#F2DCB4). Gradientul asta e ce deosebeste ora de aur de
		# amiaza — nu intensitatea soarelui, ci cerul cald jos.
		"sky_top": Color.html("5E92C8"),
		# Orizontul = AERUL din banda pictata (HAZE in build_halong_sky_band.py):
		# turnurile departate se spala exact in culoarea pe care o deseneaza cerul
		# in spatele lor, deci banda n-are margine. Palid si rece, nu chihlimbar:
		# departarea se raceste chiar si la ora de aur (memoria
		# ceata-in-familia-solului); caldura ramane in soare si pe nisip.
		"sky_horizon": Color.html("DCE5E3"),
		# BANDA DE ORIZONT (nov 2026, referinta cu golful turcoaz si turnurile
		# impadurite pana la orizont): randata in Blender din
		# tools/blender/build_halong_sky_band.py, lipita pe cer de
		# `_sky_band_material`. lat_min/lat_max sunt cele din randare (8192 x 512 =
		# 22,5 grade); `below` e ultimul rand al benzii, marea de sub ea.
		"sky_band": {
			"texture": "res://assets/textures/sky/halong_horizon_band.png",
			"lat_min": -7.5, "lat_max": 15.0,
			"below": Color.html("3E9A92"),
		},
		# Ceata 120 -> 340: aici e MECANICA DE COMPOZITIE, nu doar atmosfera —
		# e ce separa turnurile in straturi de adancime pe belvedere (brief §2.0,
		# memoria scara-de-adancime-are-gol). Reperele stau sub fog_end, iar
		# fog_end sub FAR_PLANE 380 (memoria efecte-de-fundal-cote-legate);
		# garda de departare din generator verifica si capatul celalalt.
		"fog_begin": 120.0,
		"fog_end": 340.0,
		# Ceata se masoara HSV fata de APA, nu fata de ground_tint (memoria
		# ceata-in-familia-solului, adaptata: pe o pista jumatate-apa, familia
		# solului e apa). Alb-cald cu nuanta verzuie (#D8DCD4).
		# Ceata CALDA (#E8D9BC): la ora de aur aerul peste apa imprastie lumina
		# joasa, deci departarea se spala in auriu, nu in gri. Intervalul
		# 120 -> 340 ramane neatins: el e mecanica de compozitie, verificata de
		# garzile de mai sus.
		#
		# Cu banda de orizont (nov 2026) ceata nu mai acopera cerul: cu
		# `fog_sky_affect` 1.0 banda iesea o pata bej uniforma — exact ce se vedea
		# pe telefon. Aerul e deja copt in banda. `fog_aerial` 1.0 trage geometria
		# departata spre CERUL din spatele ei (banda, estompata), nu spre o culoare
		# plata: apa de la 340 m intra in marea pictata, turnul de la 300 m in
		# aerul pictat. `fog` ramane doar ca rezerva (fara banda) si e tot aerul.
		"fog": Color.html("DCE5E3"),
		"fog_sky_affect": 0.0,
		"fog_aerial": 1.0,
		# Explicit, fiindca "okinawa" a trecut pe 0.85 odata cu banda ei: golful
		# ramane pe ceata plina la fog_end, cum a fost calibrat.
		"fog_max": 1.0,
		# Fundalul: `halong_horizon.glb`, kit propriu (brief §1.9). Inelul si
		# modelul lui Okinawa raman GOLITE in sensul ca nu se mostenesc —
		# altfel ar aparea insula Ie si Kerama in golful vietnamez.
		#
		# UN fisier cu TREI noduri, nu trei fisiere: `_build_horizon` incarca un
		# singur `horizon_model` per tema si scoate din el cate un nod pe nume
		# (vezi `_extract_glb_node` mai jos). Brief §1.9 ceruse
		# `karst_horizon_a/b/c.glb` separate — doua dintre ele nu s-ar fi
		# incarcat niciodata.
		#
		# Cele trei planuri au latimi DIFERITE prin constructie (150 / 230 /
		# 320 m, inaltimi 50 / 45 / 40), deci fiecare isi ia propriul inel:
		# planul apropiat sta mai aproape si mai mic la scara, cel depArtat mai
		# departe. Impreuna cu ceata in strat, asta face adancimea de la
		# belvedere (brief §5.2).
		"horizon_model": "res://assets/models/halong/rocks/halong_horizon.glb",
		"horizon_picks": [["KarstRow_A"], ["KarstRow_B"], ["KarstRow_C"]],
		# Clasa ramane pe atlas: nodurile au deja sloturile pictate
		# (MARBLE_GREY 29 calcar, FOAM_WHITE 22 pentru planul palid), iar o
		# clasa triplanara le-ar sterge.
		"horizon_class": "",
		# Sirurile de turnuri au 148-304 m lungime: degajarea se cere de la
		# toata amprenta, iar sirul sta tangent la circuit (vezi ramura
		# `horizon_footprint` din `_build_horizon`). Inainte, trei siruri
		# treceau la 1-2 m de axa soselei — „blocurile gri din mijlocul
		# pistei" raportate la volan (oct 2026). Garda e
		# `tools/probe_horizon_clear.gd --track=22`.
		"horizon_footprint": true,
		# Gardul invizibil mostenit de la Okinawa ramane DOAR langa apa (dig,
		# podet, mal). Pe nisip marginea asfaltului e libera — vezi
		# `walls_water_only` in `_build_walls`.
		"walls_water_only": true,
		# Inelele 3D de fundal (KarstRow_A/B/C, 260-620 m) sunt SCOASE din nov
		# 2026: departarea o da banda de orizont (`sky_band`), cu turnuri
		# impadurite pana la 6,5 km. Prismele gri stateau in fata ei ca niste
		# fantome albastrui (si erau „blocurile gri urate" de la volan, oct 2026);
		# inelul C, la 460-620 m, era oricum dincolo de FAR_PLANE 380. Lista goala,
		# NU `horizon_model` gol: modelul gol porneste siluetele de rezerva
		# (`_build_horizon_fallback`). `tools/probe_horizon_clear.gd --track=22`
		# nu mai are ce masura pe pista asta.
		"horizon_rings": [],
		# Scatterul si props-urile Okinawa se sting: vocabularul (fukugi, pin
		# ryukyu, pandanus) e japonez. Decorul se pune de mana, pe POI, ca la
		# Cappadocia / Serengeti / Machu Picchu (memoria
		# decor-manual-sursa-de-adevar). `prop_contact_flat` se goleste odata cu
		# props: lista numea piese care nu mai vin.
		"props": "",
		"prop_contact_flat": [],
		# Decorul statistic stins: "none", nu string gol si nu `false`.
		#
		# Trei valori, trei comportamente diferite, si doua dintre ele gresesc:
		#   false   -> "Cannot convert argument 2 from bool to String", pista
		#              nu se mai construieste (prins la prima rulare);
		#   ""      -> TREC E PRIN garda. `TrackDecor.build` testeaza
		#              `mode == "none"` (track_decor.gd:164), iar "" nu e
		#              "none", deci cade pe ramura `else` = `_build_scattered`.
		#              Masurat pe Track22: 114 cilindri + 8 cutii generate in
		#              cod sub `Decor/Batched`, adica exact molizii generici de
		#              pe nisip care n-au ce cauta intr-un golf vietnamez;
		#   "none"  -> iese imediat, cum cere brief §5.2.
		# Decorul vine de mana, pe POI (memoria `decor-manual-sursa-de-adevar`).
		"decor": "none",
	}, true)
	_themes_cache["halong"] = hl
	# CARRARA (Track23, docs/track_briefs/carrara.md §4, §7 pasii 0-2). Paleta CALDA asumata:
	# ora aurie, marmura crem-aurie la soare, praf bej pe tot ce e orizontal. Valorile sunt
	# varianta "A2" a testului de mostra (cer albastru Mediterana, orizont alb-cald, ceata
	# neutra, `dune_scale` 0), singura care a trecut: A calda cu cer piersica a fost citita
	# "desert-canion", B (reala) "poate gheata". Sablonul de pornire e `monumentvalley`
	# (soare jos, ambient rece, umbre pornite), fara relief propriu: decorul se pune de mana,
	# deci `decor` "none", fara pereti/borduri/faleze.
	#
	# Tentele (`ground_tint`, `scarp_tint`) sunt calculate INVERS din lumina scenei, ca in
	# `fiordland`: calibrate pe captura de joc (--gamecam), nu din socoteala. Socoteala pura nu
	# iese: pe orizontala, la soare de 22 grade (sin = 0.375), lumina directa e doar 0.47 din cea
	# de pe o fata verticala, iar tenta de vertex color nu poate depasi 1.0.
	_themes_cache["carrara"] = {
		"sun_color": Color.html("FFD2A0"),
		"sun_energy": 1.25,
		"exposure": 1.0,
		# Elevatia 22 grade; azimutul e PROVIZORIU (se remasoara pe traseul real, memoria
		# `azimutul-soarelui-fata-de-drum`) si se suprascrie pe pista cu `custom_sun_rotation_deg`.
		"sun_rotation_deg": Vector3(-22, 30, 0),
		# Ambient: MAI PUTIN SATURAT decat #A9BEDD x 0.38 al mostrei. Fetele in umbra primesc doar
		# lumina asta; cu tenta cian a clasei iesea albastru-cian saturat (H 196, S 0.25). Acum
		# fata in umbra iese gri-albastrui (H 208, S 0.07), raport soare/ambient 1.25/0.42 = 3.0.
		# Masurat pe cuburi de marmura in lumina reala (vezi palette.gd, CLASS_TINT carrara_marble).
		"ambient_color": Color.html("BCCCE8"),
		"ambient_energy": 0.42,
		"sky_top": Color.html("2A5BA6"),
		"sky_horizon": Color.html("EDE6D8"),
		"sky_cover_alpha": 0.0,
		# BANDA DE ORIZONT (nov 2026, reteta Ha Long / MV / Machu Picchu): Alpii Apuani
		# randati in Blender din tools/blender/build_carrara_sky_band.py si lipiti pe cer
		# de `_sky_band_material`. Creste de calcar cu CARIERE terasate pe flancuri (fete
		# de marmura crem, aceeasi ca `carrara_marble`, nu alb), ravaneti sub ele,
		# castani jos; spre SV-V valea coboara spre campie si Marea Ligurica. Planul 0:
		# cinci masive la 0,64-0,78 km pe directiile camerei (E la start, V de pe cariera
		# de sus, N de pe bucla de vest), niciunul in spatele MasivGalerie / MasivMarmifera.
		# HAZE-ul randarii = `sky_horizon`. Soarele randarii = `custom_sun_rotation_deg`
		# din Track23.tscn (busola 190), nu cel din tema.
		# Podeaua benzii e praful carierei luminat de acelasi soare: marginea ei de jos
		# iese #AC9F88; `below` = acel rand.
		"sky_band": {
			"texture": "res://assets/textures/sky/carrara_horizon_band.png",
			"lat_min": -7.5, "lat_max": 15.0,
			"below": Color.html("AC9F88"),
		},
		# Ceata cu banda (ca pe MV, prima pista de uscat): `fog_sky_affect` 0 (altfel
		# ceata acopera banda), `fog` = podeaua benzii (#AC9F88), deci terenul cetos de la
		# fog_end are culoarea pe care o continua banda; `fog_aerial` 0,3 (la 1,0 cerul
		# estompat aduce albastru sub orizont, teren mov); `fog_max` 0,85 (era 0,62), ca
		# taietura terenului de la FAR_PLANE sa nu se vada. Inainte de banda ceata era
		# alb-cald (#E2DCD0) si inchidea orizontul intr-un zid palid.
		"fog": Color.html("AC9F88"),
		"fog_sky_affect": 0.0,
		"fog_aerial": 0.3,
		"fog_depth": true,
		"fog_begin": 150.0,
		"fog_end": 300.0,
		"fog_curve": 1.4,
		"fog_max": 0.85,
		"shadows": true,
		"shadow_opacity": 0.65,
		"shadow_distance": 120.0,
		"shadow_blur": 1.0,
		# O cariera nu sta intr-un camp de dune: campul departat ramane PLAT la cota medie a
		# soselei (TrackSideSampler.dune_scale; 1.0 = comportamentul vechi, bit-identic).
		"dune_scale": 0.0,
		# SOLUL: pietris / piatra compactata, nu nisip ondulat. Perechea a doua de texturi a terenului
		# (`terrain_alt_class`) poarta dala `surface_gravel`, iar `terrain_alt_all` o pune pe TOT
		# terenul (inclusiv pe fetele de pe panta, unde altfel ramanea nisipul).
		"terrain_alt_class": "carrara_gravel",
		"terrain_alt_all": true,
		"terrain_alt_keep_macro": true,
		# Fetele de gradon (triunghiuri abrupte, vezi `custom_bench_patches`): marmura, nu pietrisul,
		# cu dungi orizontale de fir diamantat la ~0.7 m (cota lumii in shader).
		"terrain_sand_class": "carrara_marble",
		"terrain_face_marble": true,
		"face_stripe_amp": 0.14,
		"face_ao": 0.62,
		"face_side_tiling_k": 0.4,
		# Flancurile abrupte (massiful, taluzuri) iau mai devreme proiectia laterala: la 4.0 o panta de
		# 45 de grade ramanea 90% planara si textura iesea intinsa pe verticala.
		"terrain_tri_power": 1.8,
		"face_stripe_period": 0.7,
		"ground_tint": Color(0.94, 0.97, 0.79),
		"hill_color": Color(0.60, 0.56, 0.47),
		"dirt_road_tint": Color(0.83, 0.84, 0.83),
		# Fetele de gradon sunt marmura (clasa `carrara_marble`): tenta lor = tenta clasei (neutra,
		# vezi Palette.CLASS_TINT), nu un bej cald — dala ridicata e deja crem, iar soarele de 22 de
		# grade o incalzeste. Pragul urca la 52 de grade ca doar fetele (>70) sa fie marmura, nu si
		# flancurile masivului.
		"scarp_tint": Color(0.73, 0.765, 0.80),
		"scarp_slope_deg": 52.0,
		"scarp_fade_deg": 10.0,
		"dust_color": null, # null = derivat din ground_tint (umerii soselei, praful din roti)
		"loose_grip": 7.0,
		# FUNDALUL (kit carrara_kit.md §1.6, brief §5.4): crestele Apuanilor din
		# `carrara_horizon.glb` (3 noduri, copii directi ai radacinii), PROVIZORIU pana la
		# testul de anotimp (brief §6). Calcar crem-gri cu dare de moloz deschise si padure
		# la baza, FARA calota (calota = Alpi). Clasa goala = atlasul modelului: sloturile
		# pictate (29/19/21/13) raman; o clasa de roca le-ar sterge.
		#
		# INLOCUITE DE BANDA (27 nov 2026): cele trei inele cu cate o creasta (ApuanRidge_C
		# la -60, _A la 128, _B la 185, cu azimut fix, ca fiecare fractie de contract —
		# A 0.02, E 0.62, F 0.70, G 0.80, G 0.88 — sa aiba o creasta in cadru) sunt scoase.
		# Departarea o da banda de orizont (`sky_band` mai sus), randata din
		# tools/blender/build_carrara_sky_band.py: Apuanii cu cariere pana la orizont, plus
		# planul 0 (masive la 0,64-0,78 km pe aceleasi directii ale camerei). In fata benzii
		# crestele 3D ieseau fantome palide (alta ceata decat banda), ca pe Ha Long / MV /
		# Fiordland. `horizon_rings: []`, NU `horizon_model: ""` (ar porni siluetele de
		# rezerva). Sonda inelelor (ProbeCarraraHorizon) a fost retrasa odata cu ele.
		"horizon_model": "res://assets/models/carrara/effects/carrara_horizon.glb",
		"horizon_class": "",
		"horizon_rings": [],
		"walls": false,
		"kerbs": false,
		"cliffs": false,
		"decor": "none",
		"props": "forest",
		"hazard_model": "",
		"water": false,
	}
	# ANGKOR (Track24, docs/track_briefs/angkor.md §4). Dupa-amiaza de muson: soare jos si cald din
	# VSV pe fatada de vest, cer vanat-violet, drum de laterita rosie, sol de jungla inchis. Valorile
	# vin din testul de loc (§7 pasul 0, ramura `angkor/mostra`: 10/10 "Angkor", 0/10 confundat), unde
	# martorul `angkor_real` (cer albastru, drum pal) a fost numit "ca Machu Picchu" de ambii critici —
	# martorul nu se mai aduce. PROVIZORII: se recalibreaza pe capturile pistei reale.
	# Azimutul: rotatia Y = -67.5 trimite lumina spre ENE, deci soarele sta in VSV (conventia
	# din `carrara`: Y 30 = soare din SE).
	_themes_cache["angkor"] = {
		"sun_color": Color.html("FFC078"),
		"sun_energy": 1.75,
		"exposure": 1.0,
		"sun_rotation_deg": Vector3(-24, -67.5, 0),
		# Ambient rece-violet din cerul de furtuna, mic: raport soare/ambient ~3.4 (memoria
		# `geometria-fara-lumina-e-invizibila`).
		"ambient_color": Color.html("9C97BC"),
		"ambient_energy": 0.30,
		"sky_top": Color.html("2D2740"),
		"sky_horizon": Color.html("A6788A"),
		"sky_cover_alpha": 0.55,
		# Cer pe azimut (brief §4: piersica spre vest, vanat-violet spre est): vezi `_azimuth_sky_texture`.
		"sky_azimuth": {
			"sun_color": Color(1.0, 0.72, 0.46), "sun_alpha": 0.80, "sun_height": 0.50,
			"away_color": Color(0.15, 0.09, 0.26), "away_alpha": 0.90, "away_height": 1.2,
			"mottle": 0.25,
		},
		# BANDA DE ORIZONT (nov 2026, reteta Monument Valley / Serengeti): campia Cambodgiei
		# la amurg — marea de coronament, orezarii inundate cu palmieri de zahar spre V,
		# barayul de vest cu West Mebon, Phnom Krom (SV) si Phnom Bok (NE) cu cate un prang
		# mic, platoul Kulen la NE, si sapte palcuri de copaci URIASI la 0,6-0,75 km pe
		# directiile camerei (scara) — randata din tools/blender/build_angkor_sky_band.py si
		# lipita pe cer de `_sky_band_material`. Cerul pe azimut (`sky_azimuth`) trece
		# NESCHIMBAT in shaderul benzii (acelasi `sky_cover`), iar aerul benzii e refacut cu
		# aceeasi formula pe busola: departarea se topeste in piersica spre V si in violet
		# spre E, fara margine. `below` = podeaua benzii = ceata temei (vezi `fog`).
		"sky_band": {
			"texture": "res://assets/textures/sky/angkor_horizon_band.png",
			"lat_min": -7.5, "lat_max": 15.0,
			"below": Color.html("86727A"),
		},
		# Ceata ramane mov-cenusie, de amurg (mai rece si mai palida decat solul de jungla:
		# memoria `ceata-in-familia-solului`). Reteta Monument Valley `fog` = `below` =
		# podeaua benzii e respectata invers: podeaua benzii (sub 380 m) E ceata, iar tot ce
		# sta dincolo in banda poarta cei 60% de ceata pe care ii au copacii reali la
		# FAR_PLANE (`fog_max`), deci palcurile de la 700 m nu ies mai saturate decat
		# trunchiurile-fantoma de la 280 m.
		# `fog_sky_affect` 0 (era 0,10): altfel ceata se aseaza peste banda (pata uniforma,
		# lectia Ha Long). `fog_aerial` ramane 0,30 (uscat, ca Monument Valley).
		"fog": Color.html("86727A"),
		"fog_sky_affect": 0.0,
		"fog_aerial": 0.30,
		"fog_depth": true,
		"fog_begin": 120.0,
		"fog_end": 280.0,
		"fog_curve": 1.5,
		"fog_max": 0.60,
		"shadows": true,
		"shadow_opacity": 0.62,
		"shadow_distance": 150.0,
		"shadow_blur": 2.5,
		"dune_scale": 0.0,
		# Solul de jungla: frunze moarte + verde inchis. Drumul: laterita (TILE_TERRACOTTA ca familie).
		"ground_tint": Color(0.21, 0.25, 0.11),
		"hill_color": Color(0.16, 0.24, 0.14),
		"scarp_tint": Color(0.34, 0.26, 0.17),
		"scarp_slope_deg": 30.0,
		"scarp_fade_deg": 10.0,
		"dirt_road_tint": Color(0.62, 0.45, 0.42),
		# Pavajul de gresie al cailor de piatra (A, B, D, E, F: soseaua "asfalt" dintre intervalele
		# de laterita) e tot materialul de asfalt, doar cu alt albedo: fizica neatinsa. Fara marcaje.
		"road_tint": Color(0.66, 0.53, 0.38),
		"center_line": false,
		# Umarul de langa drum (_build_shoulders) lua `dust_color` (terracotta saturat) si iesea
		# banda portocalie vie pe ambele laturi; bara n-are chenar, doar pamant care se pierde in sol.
		"shoulder_color": Color(0.40, 0.31, 0.23),
		# Solul de jungla: covorul de iarba (perechea a doua a shaderului) pe tot terenul, nu nisipul
		# cu dune (prima captura a mostrei citea desert).
		"savanna_grass_w": 1.0,
		"savanna_grass_tint": Color(0.12, 0.16, 0.07),
		# Perechea de NISIP a terenului poarta dala gresiei: o vad doar fetele abrupte (scarp) si
		# pavajul platourilor de banc (`paving` in `custom_bench_patches`: piata regala, POI F).
		"terrain_sand_class": "angkor_sandstone",
		"dust_color": Palette.color(Palette.TILE_TERRACOTTA),
		# Blocurile dominoului din galeria Ta Prohm (RimBoulderHazard) iau gresia templului.
		"rockfall_class": "angkor_sandstone",
		# Balustradele de stil 3 raman doar coliziune: vizualul il dau naga si uriasii (kit §1.5).
		"balustrade_skin": true,
		"walls": false,
		"kerbs": false,
		"cliffs": false,
		"decor": "none",
		"props": "",
		"prop_contact_flat": [],
		"hazard_model": "",
		# Fundalul (kit §1.8, val 4) a fost un inel 3D din `angkor_horizon.glb`: coronament
		# (Canopy_A/B/C), creasta Kulen spre NE, orezarii spre V, la 200-260 m. Din nov 2026
		# departarea o da banda de orizont (`sky_band`), deci inelele sunt SCOASE
		# (`horizon_rings: []`, NU `horizon_model: ""`, care porneste siluetele de rezerva):
		# pe captura (terasa Elefantilor, 0,58) coroanele inelului ieseau pete verde-lime,
		# mai aprinse decat jungla cetoasa din jur, iar o creasta de 42 m la 230 m dubla
		# Kulenul pictat la 20 km. Coronamentul, Kulenul si orezariile sunt acum in banda.
		# Benzile de furtuna (`StormBand_*`) nu intrasera nici inainte (kit §3).
		"horizon_model": "res://assets/models/angkor/effects/angkor_horizon.glb",
		"horizon_class": "",
		"horizon_rings": [],
		"water": false,
	}
	# SAN FRANCISCO (Track25, docs/track_briefs/san_francisco.md §4; pasul 0 = testul de loc,
	# scena sintetica tools/SfLoc.tscn). Ora aurie ASUMATA ca abatere: soare cald la 28 de grade,
	# nu la 10-15, si ALINIAT cu strada lantului (din spate, +-20 de grade), ca o casa de 10 m
	# sa-si arunce umbra in lungul trotuarului, nu peste carosabil (brief §4: la 20 de grade
	# fata de ax doar ~6,5 m din cei ~19 cad pe drum). Ambient rece si mic, raport >= 3 (cifrele
	# Carrarei dupa corectia de cyan). "Fara ceata" = fara ceata ca VREME si fara hazard de
	# ceata (decizia dezvoltatorului, 10 nov 2026); pacla de distanta ramane, subtire, sub
	# FAR_PLANE (inel < fog_end < 380, memoria `efecte-de-fundal-cote-legate`).
	#
	# Azimutul: conventia busolei din `carrara` (nord = -Z, Y 30 = soare din SE). Y -12 = soare
	# din S-SV, la 12 grade de axul unei strazi care coboara spre NORD. MASURAT pe strada sintetica
	# (tools/ProbeSfLoc.tscn --sun=28,AZ, raze spre soare din carosabil, casele de 10-13 m pe
	# soclu): la -20 de grade (prima propunere) LANTUL statea la soare doar 67,6% — pe panta de
	# 28% care coboara in sensul luminii umbra se LUNGESTE (~h / (tan 28 - 0,28 cos az)), deci
	# socoteala de pe teren plat din brief (6,5 m pe carosabil) o subestima de doua ori. La -12:
	# 85,1% (bloc 1 83,0, bloc 2 86,3), la -8: 93,3%. Elevatia ramane 28 (32 de grade la -12 da
	# 89,2%). PROVIZORIU: se remasoara pe traseul real (memoria `azimutul-soarelui-fata-de-drum`)
	# cu `custom_sun_rotation_deg`.
	_themes_cache["sanfrancisco"] = {
		"sun_color": Color.html("FFD2A0"),
		"sun_energy": 1.25,
		"exposure": 1.0,
		"sun_rotation_deg": Vector3(-28, -12, 0),
		"ambient_color": Color.html("BCCCE8"),
		"ambient_energy": 0.32,
		# Cer senin de dupa-amiaza: albastru curat sus, orizont alb-cald (caldura orei sta in
		# lumina directa si in orizont, nu in ceata — memoria `ceata-in-familia-solului`).
		"sky_top": Color.html("3C78C8"),
		"sky_horizon": Color.html("EAE2D2"),
		"sky_cover_alpha": 0.0,
		# BANDA DE ORIZONT (nov 2026, reteta Ha Long / MV / Kyoto): golful si
		# locul din jur, randate in Blender din tools/blender/build_sanfrancisco_sky_band.py
		# si lipite pe cer de `_sky_band_material`. Orasul pe dealuri cu case victoriene
		# pastel pe grila de strazi la S si V, poarta spre ocean la NV (FARA pod: podul e
		# 3D, pe pista), capul Marin auriu-verde la N-NV cu Tamalpais departe, Angel Island
		# la N-NE, dealurile aurii ale malului celalalt la E si East Bay peste golf. Planul 0:
		# dealuri la 0,64-0,76 km pe directiile camerei (sonda pe Track25.baked: V 270,
		# N 0, E 90, S 180, balonul 217). HAZE-ul randarii = `sky_horizon`. `below` =
		# randul de jos al benzii (golful la ~230 m, peste tot).
		"sky_band": {
			"texture": "res://assets/textures/sky/sanfrancisco_horizon_band.png",
			"lat_min": -7.5, "lat_max": 15.0,
			"below": Color.html("7D949F"),
		},
		# CEATA CU BANDA, masurat pe capturi --gamecam: `fog_aerial` 1,0 (pista de APA, ca
		# Ha Long / Fiordland): apa jocului de la 380 m intra in golful pictat fara cusatura,
		# iar terenul auriu de la marginea lumii trage culoarea benzii din spatele lui
		# (iarba aurie, ca orasul din banda incepe abia de la ~450 m). Cu 0,3 dealurile 3D
		# de pe inel si podul de pe chei se spalau spre alb neutru, iar marea de la orizont
		# iesea o fasie laptoasa. „Fara ceata” ramane: pacla e tot subtire (fog_max 0,40),
		# fara bancul de ceata de pe Golden Gate.
		"fog_aerial": 1.0,
		# Pacla: SUBTIRE si aproape neutra (S 0,03), mai palida si mult mai putin saturata decat
		# solul auriu si decat apa: departarea se spala spre alb-cald, nu spre bej (memoria
		# `ceata-in-familia-solului` — o ceata saturata in familia solului nu face adancime).
		"fog": Color(0.86, 0.855, 0.84),
		# 0,15 -> 0: altfel ceata acopera banda (memoria `cerul-temei-ascuns-de-ceata`).
		"fog_sky_affect": 0.0,
		"fog_depth": true,
		"fog_begin": 170.0,
		"fog_end": 360.0,
		"fog_curve": 1.4,
		# Valul 3 (16 nov 2026): 0,55 -> 0,40, cu inelul de fundal pus. La 0,55 malul celalalt si
		# orasul de dincolo de pod citeau ceata; la 0,40 inelul si insula ies ca DEPARTARE, iar la
		# planul indepartat (380 m) geometria mai poarta 40 % pacla (la 0,28, pe capturi statice, nu
		# s-a vazut o muchie, dar marginea lumii devine transparenta la 72 %: de judecat in miscare).
		"fog_max": 0.40,
		"shadows": true,
		"shadow_opacity": 0.70,
		"shadow_distance": 120.0,
		"shadow_blur": 1.0,
		"dune_scale": 0.0,
		# Solul dintre case si al dealurilor: iarba uscata aurie (DRY_VEGETATION 13), dealurile din
		# Marin dincolo de golf (brief §4: auriu-pai).
		"ground_tint": Color(0.80, 0.70, 0.45),
		"hill_color": Color(0.70, 0.60, 0.38),
		"scarp_tint": Color(0.62, 0.55, 0.42),
		"scarp_slope_deg": 40.0,
		"scarp_fade_deg": 10.0,
		"dirt_road_tint": Color(0.70, 0.62, 0.50),
		# STRADA CU SERPENTINE (E', pasul 6): caramida pe banda ramurii — dala clasei `sf_brick`
		# (roof_tiles), tentata caramiziu (A54E3C pe ecran; tenta se ia ~15% mai deschisa,
		# vezi TrackBranch.tint). Reteta ramane `gravel` (coliziunea si terenul neschimbate).
		"branch_texture": "res://assets/textures/classes/roof_tiles.png",
		"branch_tint": Color(0.66, 0.38, 0.32),
		# PONTONUL (F): scandura gri-cafenie de debarcader batut de vant si de sare (clasa `wood`,
		# media 0,49/0,39/0,28, adusa spre gri). Intervalele le declara pista
		# (`custom_wood_deck_ranges`).
		"wood_deck_color": Color(0.86, 0.9, 1.02),
		# Solul e IARBA uscata (perechea de texturi de iarba a terenului), nu nisipul cu dune
		# implicit: prima captura a strazii sintetice citea "desert".
		"savanna_grass_w": 1.0,
		"savanna_grass_tint": Color.html("B9A45E"),
		# FUNDALUL (inventar F2, valul 3): dealuri aurii joase (`Hill_A/B/C`, 30-38 m) si doua
		# orase generice de turnuri (`City_A/B`, 76-80 m) din `sf_horizon.glb`, ca la Carrara: un
		# inel per piesa, pozitie FIXA (`at`, lume; harta y = -z), fara pod. Arcul: dincolo de
		# malul celalalt spre E (vazut de pe pod spre larg si din balon) si spre S-SV, la capatul
		# stramtorii (vazut de pe strada tramvaiului 1, la urcare). Niciuna in lume (x > 644 sau
		# y < -268, `world_half_extent_m` 475) si niciuna in axul capatului de E al podului
		# (y 228; orasul de la E sta la y 140, la ~420 m de capatul de E: dincolo de planul indepartat
		# din orice punct al podului). Dealurile au acelasi yaw (+X = ENE, ca chiparosii parcului: palcurile de pe
		# ele se apleaca la fel); orasele tangente la privire, la scara 0,6 (~47 m: din camera de
		# joc, la ~340 m, cadrul vede ~47 m din piesa). Peste apa `dy` ridica baza la nivelul
		# marii (fundul golfului e la -8). Cotele legate: inel <= ~350 m de privire < fog_end 360
		# < FAR_PLANE 380 (memoria `efecte-de-fundal-cote-legate`).
		# Cu banda (nov 2026): orasele generice `City_A/B` SCOASE — orasul il da banda, iar
		# turnurile cenusii de pe malul auriu stateau ca fantome in fata dealurilor pictate.
		# Dealurile `Hill_A/B/C` RAMAN: la 250-350 m, cu pacla de 0,40 si `fog_aerial` 1,0,
		# ies aurii si solide (nu fantome) si dau paralaxa planului apropiat in fata benzii.
		"horizon_model": "res://assets/models/sanfrancisco/structures/sf_horizon.glb",
		"horizon_rings": [
			{"count": 1, "near": 250.0, "far": 350.0, "clear": 150.0, "scale": 1.0, "picks": ["Hill_C"],
				"at": Vector2(780.0, -380.0), "yaw_deg": 22.5, "dy": 10.0},
			{"count": 1, "near": 250.0, "far": 350.0, "clear": 150.0, "scale": 1.0, "picks": ["Hill_A"],
				"at": Vector2(790.0, -150.0), "yaw_deg": 22.5, "dy": 0.0},
			{"count": 1, "near": 250.0, "far": 350.0, "clear": 150.0, "scale": 1.15, "picks": ["Hill_B"],
				"at": Vector2(170.0, 400.0), "yaw_deg": 22.5, "dy": 0.0},
		],
		"horizon_class": "",
		# Umerii soselei = trotuarul de beton (CONCRETE 8), nu praf colorat.
		"shoulder_color": Palette.color(Palette.CONCRETE),
		"shoulder_texture": "res://assets/textures/classes/concrete.png",
		"dust_color": Palette.color(Palette.CONCRETE),
		"walls": false,
		"kerbs": false,
		"cliffs": false,
		"decor": "none",
		"props": "",
		"prop_contact_flat": [],
		"hazard_model": "",
		# GOLFUL: apa rece si inchisa (SEA_DEEP 18, shaderul de apa), NU turcoaz de recif — ca sa
		# nu citeasca "Okinawa" (brief §0.1, §4). Doar in poligonul `custom_lagoon` al pistei
		# (`seabed_drop` 0: exteriorul buclei ramane uscat), cu cheiul de beton la mal.
		"water": true,
		"seabed_drop": 0.0,
		"quay_wall": true,
		"water_shallow_slot": Palette.SEA_DEEP,
		"water_deep_slot": Palette.ICE_DEEP,
		"water_shore_slot": Palette.CONCRETE,
		"water_desat": 0.15,
		"water_dim": 0.95,
		"water_foam": 0.15,
		"water_glint": 0.45,
	}
	return _themes_cache


## Citeste un camp din tema curenta, cu valoare implicita daca lipseste.
##
## Initializarea e LENESA si intentionat NU trece prin apply_theme: o pista are
## voie sa nu apeleze apply_theme deloc si sa ramana pe valorile implicite ale
## variabilelor theme_*, care NU sunt identice cu ramura "forest" (cerul
## implicit e (0.30,0.50,0.80), cel din tema e (0.22,0.48,0.9)). Un
## apply_theme("forest") fortat aici i-ar schimba in tacere aspectul.
## Asa iau doar FLAG-urile de comportament, iar culorile raman ale ei.
func theme_flag(key: String, fallback: Variant = null) -> Variant:
	if _theme.is_empty():
		var all := themes()
		_theme = _with_overrides(all.get(theme_decor, all["forest"]))
	return _theme.get(key, fallback)


## Ce schimba PISTA ASTA din tema ei, cu aceleasi chei ca `themes()`.
##
## Exista fiindca o pista se putea abate pana acum doar prin metode (`_hose_fracs`,
## `_wave_fracs`, `_channel_specs`) — adica doar pe axele pentru care cineva
## apucase sa scrie un hook. Tot ce statea in tema (ce model are hazardul, cat de
## mare e, daca se rostogoleste) era comun pe toate pistele temei: schimbat acolo,
## se schimba si pe Okinawa si pe Okinawa v2, deci o incercare pe pista de lucru
## n-ar mai fi fost o incercare.
##
## Nu tine loc de tema noua. O tema descrie o LUME (cer, mare, decor, faleze); un
## override e o abatere declarata a unei piste de la lumea ei, si se scrie langa
## motivul ei, ca celelalte abateri ale lui Track08.
func _theme_overrides() -> Dictionary:
	return {}


## Tema + abaterile pistei. Duplicarea NU e defensiva: `themes()` intoarce un
## cache PARTAJAT de toate pistele, iar `merge` pe el ar muta hazardul de pe
## Okinawa manual si pe Okinawa v2, in tacere si doar in ordinea in care se
## incarca scenele.
func _with_overrides(base: Dictionary) -> Dictionary:
	var over := _theme_overrides()
	if over.is_empty():
		return base
	var merged := base.duplicate()
	merged.merge(over, true)
	return merged


## Paleta completa a unei teme, dintr-un singur apel.
## Stil: FLAT-COLOR saturat (stilul masinilor RgsDev, extins la lume) —
## fara texturi de zgomot; culoarea si lumina fac treaba.
func apply_theme(theme: String) -> void:
	var all := themes()
	if not all.has(theme):
		push_error("Track: tema necunoscuta '%s' (am %s)"
			% [theme, ", ".join(all.keys())])
		theme = "forest"
	theme_decor = theme
	_theme = _with_overrides(all[theme])
	theme_ground_tint = _theme["ground_tint"]
	theme_sky_top = _theme["sky_top"]
	theme_sky_horizon = _theme["sky_horizon"]
	theme_fog = _theme["fog"]
	theme_hill_color = _theme["hill_color"]
	theme_sun_color = _theme["sun_color"]
	theme_sun_energy = _theme["sun_energy"]
	theme_exposure = _theme["exposure"]
	# Umbrele raman comutatorul de performanta (vezi _build_environment), dar o
	# tema de NOAPTE nu are ce umbri: soarele e o luna palida aproape verticala,
	# iar o umbra dura ar contrazice lumina. "shadows": false le stinge pe tema.
	theme_shadows = bool(_theme.get("shadows", true))
	theme_headlights = float(_theme.get("headlights", 0.0))
	# Glow-ul e "a doua setare de stins dupa umbre" (style_bible §8), dar cheia
	# de tema nu ajungea niciodata aici: `theme_glow` ramanea mereu true.
	theme_glow = bool(_theme.get("glow", true))
	# Stratul de detaliu triplanar al lumii: implicit strate orizontale, dar
	# Cappadocia cere caneluri verticale (vezi cheia `detail_texture`). Se
	# aseaza AICI, inainte ca decorul sa ceara primul material — `_shared` din
	# Palette se construieste lenes, o singura data.
	Palette.set_detail_texture(String(_theme.get("detail_texture", "")))
	# Raspunsul de lumina pe prop-uri: rampa Lambert continua (implicit) sau doua
	# paliere (Cappadocia). Vezi `Palette.set_prop_light_steps` si nota lunga din
	# prop_detail_fade.gdshader — patru runde au incercat sa scoata separarea din
	# vertex color si masuratoarea le-a inchis pe toate; intervalul complet exista
	# doar in lumina. Unghiul soarelui se ia din ACELASI loc ca lumina scenei
	# (`_sun_rotation_deg`), nu scris de mana.
	Palette.set_prop_light_steps(
			bool(_theme.get("prop_light_steps", false)),
			_sun_rotation_deg(),
			float(_theme.get("prop_light_split", 0.34)),
			float(_theme.get("prop_light_low", 0.30)),
			float(_theme.get("prop_ambient_split", 0.0)))

var curve: Curve3D
var baked: PackedVector3Array
var _dists: PackedFloat32Array # distanta cumulata pana la fiecare punct copt

## Toate benzile pe care se poate conduce. [code]routes[0][/code] e bucla
## principala si oglindeste exact [member baked] / [member _dists]; 1+ sunt
## scurtaturi. Vezi [TrackRoute] pentru de ce e nevoie de abstractia asta.
var routes: Array[TrackRoute] = []
## Sursa unica de sloturi pentru tot ce se aseaza langa drum (faleze, decor).
## Se reconstruieste la fiecare rebuild(), dupa ce curba e coapta.
var _sampler: TrackSideSampler

## Grila de inaltimi a terenului, coapta o data si citita si de umeri.
##
## Umarul soselei trebuie sa se termine EXACT pe suprafata pe care o vede si o
## atinge masina, iar aia nu e campul continuu din sampler: intre doua noduri de
## grila terenul e o coarda dreapta, care pe o creasta trece cu pana la un metru
## pe sub cota reala. Vezi _terrain_mesh_y().
var _terr_origin: Vector3 = Vector3.ZERO
var _terr_cells: int = 0
var _terr_step: float = 0.0
var _terr_heights: PackedFloat32Array = PackedFloat32Array()

## Materiale flat, refolosite pe culoare. Fara cache-ul asta fiecare mesh
## procedural isi facea propriul StandardMaterial3D — masurat cu
## tools/probe_decor.gd pe Dunele: 76 mesh-uri -> 72 materiale, adica tot atatea
## draw call-uri, exact ce nu ne permitem pe mobil (CLAUDE.md, constrangeri 3D).
## Se goleste la fiecare rebuild(), ca schimbarea de tema sa nu lase gunoi.
var _mat_cache: Dictionary = {}
## Materialul drumului AFANAT (shader, nu StandardMaterial3D — vezi
## `road_material`). Unul singur pe pista, cache-uit ca `_mat_cache`.
var _loose_road_mat: ShaderMaterial = null

# --- API pentru subclase ---

## ############################################################################
## LATIMEA SOSELEI, INTR-UN SINGUR LOC
##
## Toate generatoarele intreaba de aici cat de lat e drumul, in loc sa citeasca
## `half_width` direct. Deocamdata raspunsul e mereu acelasi — pasul asta NU
## schimba niciun pixel, si chiar asta e testul lui.
##
## De ce merita un pas separat (#236): latimea era citita in ~44 de locuri, si
## nu doar pentru asfalt — hazardele isi dimensioneaza cursa dupa ea
## (`travel`, `arm_reach`, `sweep`), grila de start isi imparte celulele,
## chevron-urile si gardurile isi calculeaza degajarea. Fiecare presupunea
## tacit ca latimea e CONSTANTA. Un profil de latime bagat direct peste ele
## le-ar fi rupt pe rand, si nu zgomotos: o vana de carusel dimensionata pe
## latimea de la fractia 0 ar fi trecut prin perete la fractia 0.5, tacut.
##
## Cu intrebarea centralizata, pasul 2 (profil pe sectoare) e o schimbare
## intr-o functie, iar locurile care au nevoie de latimea LOCALA se vad deja:
## sunt cele care cheama `width_at_index`.

## Sectoarele cu latime proprie: fiecare e (frac_start, frac_end, half_width).
##
## Gol (implicit) = latime constanta pe toata pista, adica exact
## comportamentul dinainte de #236. Un drum care nu declara nimic nu se schimba
## cu un pixel.
##
## Fractiile se dau ca oriunde in pista: 0..1 pe tur, 0 = linia de start. Un
## sector poate trece peste linia de start ([code]end < start[/code]) — e tratat
## prin desfasurare, ca la scurtaturi.
##
## Intre sectoare latimea NU sare: [method width_at] interpoleaza neted pe
## [constant WIDTH_RAMP_M] metri de fiecare parte. Vezi acolo de ce lungimea
## tranzitiei nu e o preferinta de gust.
##
## Sectoarele care se suprapun sunt o eroare de declaratie, nu o compunere:
## castiga primul care contine fractia. Le semnaleaza `_validate_width_segments`.
func _width_segments() -> Array[Vector3]:
	return []

## Pe cati metri se face trecerea de la o latime la alta, de fiecare parte a
## marginii unui sector.
##
## NU e o preferinta de gust. Marginea asfaltului e si marginea fasiei de
## coliziune: daca latimea sare cu 3.5 m intre doua inele de drum aflate la
## ~3 m unul de altul, apare un PRAG LATERAL de 3.5 m. Masina e un
## CharacterBody3D fara step-up, deci un prag lateral nu e o denivelare, e un
## PERETE — te opresti in el mergand drept, in mijlocul soselei.
##
## Masurat pe o strangere 7.0 -> 3.5 cu inele la 1.91 m: 15.7 inele de
## tranzitie, deci 0.22 m pe inel in medie si 0.33 m in varf (smoothstep-ul
## e mai abrupt la mijloc decat la capete). O treime de metru pe pas, adica
## margine oblica, nu zid.
const WIDTH_RAMP_M: float = 30.0

## Jumatatea latimii soselei la o fractie de tur (0..1).
##
## Fara sectoare declarate intoarce `half_width` — acelasi raspuns pentru
## toata pista, deci pistele care nu cer nimic raman neatinse.
##
## Cu sectoare, latimea CURGE: fiecare margine de sector e o rampa de
## [constant WIDTH_RAMP_M] metri, neteda la capete (smoothstep), nu o treapta.
## Vezi constanta pentru ce se intampla fara ea.
func width_at(frac: float) -> float:
	var base := _width_at_segments(frac)
	if not width_flow_windows.is_empty():
		base = _width_flow(fposmod(frac, 1.0), base)
	var pins := _width_pinches()
	if pins.is_empty():
		return base
	return _apply_pinches(fposmod(frac, 1.0), base, pins)


## Strangerile LOCALE ale soselei: fiecare e (frac_start, frac_end, half_width).
## Implicit nimic — si atunci `width_at` intoarce exact ce intorcea inainte,
## deci pistele care nu declara nimic raman bit-identice.
##
## [b]De ce nu ajung sectoarele de latime.[/b] Rampele unui sector
## ([method _width_blend]) merg mereu spre `half_width`-ul GLOBAL, iar intre
## sectoare castiga primul din lista. Un sector ingust pus in mijlocul altui
## sector ingust (poarta de 7 m pe drumul de 9 m al portilor Jodhpur) nu se
## poate scrie: masurat pe Track17, rampa sectorului de dinainte il acoperea pe
## 30 m (drumul urca de la 9 m la 13 m si SARE apoi la 7 m), adica exact pragul
## lateral pe care rampa exista sa-l previna. O strangere se scrie deci PESTE
## latimea sectoarelor, ca minim: rampa ei pleaca din latimea locala, nu din
## cea globala, si nu atinge nimic din afara ei.
func _width_pinches() -> Array[Vector3]:
	return []

## Pe cati metri se face trecerea in / din strangere. 12 m la o strangere de
## 1 m pe inele de ~2 m: 0,17 m pe inel in medie, 0,25 m in varful
## smoothstep-ului — sub pragul de 0,3 m peste care o margine laterala devine
## perete (vezi [constant WIDTH_RAMP_M]).
const PINCH_RAMP_M: float = 12.0


func _apply_pinches(f: float, base: float, pins: Array[Vector3]) -> float:
	var total := _dists[baked.size()] if _dists.size() > baked.size() else 0.0
	var ramp := PINCH_RAMP_M / total if total > 0.0 else 0.01
	var out := base
	for p in pins:
		var target := minf(base, p.z)
		for shift: float in [-1.0, 0.0, 1.0]:
			var a := p.x + shift
			var b := p.y + shift
			var k := 0.0
			if f >= a and f <= b:
				k = 1.0
			elif f < a and f > a - ramp:
				k = smoothstep(0.0, 1.0, (f - (a - ramp)) / ramp)
			elif f > b and f < b + ramp:
				k = smoothstep(0.0, 1.0, 1.0 - (f - b) / ramp)
			if k > 0.0:
				out = minf(out, lerpf(base, target, k))
	return out


## Ferestre de tur, (frac_de_la, frac_pana_la), in care latimea CURGE intre
## sectoare lipite unul de altul, fara trepte. Gol (implicit) = regula veche,
## bit cu bit, pe orice pista.
##
## [b]De ce.[/b] Regula din [method _width_at_segments] e „primul sector
## castiga", iar rampele unui sector merg mereu spre `half_width`-ul GLOBAL.
## Intre doua sectoare LIPITE de latimi diferite asta da o treapta: rampa de
## iesire a primului acopera inceputul celui de-al doilea si apoi drumul sare
## direct la latimea lui. Masurat pe Track17, fantana C: 6,5 -> 4,5 intr-un
## singur pas la 0.1335, o umflatura pana la 6,5 intre 0.147 si 0.163 si
## 6,3 -> 4,5 la 0.2177 (acolo cadeau 21 din 25 de iesiri peste marginea
## dreapta). Pe alte piste (Track13/14/16 au si ele sectoare lipite) regula
## veche ramane: o schimbare globala le-ar misca soseaua si decorul asezat pe
## marginea ei.
##
## In fereastra, latimea e ANVELOPA DE JOS a profilului declarat, cu panta
## limitata la [constant WIDTH_FLOW_SLOPE]: w(f) = min peste bucati
## (w_bucata + panta * distanta_m pana la bucata), unde bucatile sunt
## sectoarele si golurile dintre ele (la `half_width`). Consecinta: un sector
## INGUST isi pastreaza toata latimea declarata, de la un capat la altul
## (poarta ramane poarta), iar trecerea se face in sectorul mai LAT — acelasi
## contract ca „rampele stau in afara sectorului declarat" din
## [method _width_blend], acum si intre doua sectoare lipite.
##
## Marginile ferestrei se aleg unde profilul vechi e deja constant (altfel
## treapta se muta pe marginea ferestrei); `_validate_width_flow` se plange
## in Output daca nu e asa.
@export var width_flow_windows: Array[Vector2] = []

## Panta maxima a latimii in fereastra de curgere, in m de semilatime pe m de
## drum. 1/15: 2 m de schimbare se fac pe 30 m (cat [constant WIDTH_RAMP_M]),
## adica 0,13 m pe inel de 2 m — sub pragul de 0,15 m al unei margini care se
## citeste continua si departe de cei 0,3 m peste care devine perete.
const WIDTH_FLOW_SLOPE: float = 1.0 / 15.0

## Bucatile profilului declarat, (start, end, half_width) desfasurate pe
## [0, 2): sectoarele si golurile dintre ele. Coapte o data pe rebuild, ca
## `_width_segs`.
var _width_pieces: Array[Vector3] = []
var _width_pieces_ready: bool = false


func _width_flow(f: float, base: float) -> float:
	var inside := false
	for w in width_flow_windows:
		if TrackSideSampler._ring_window(f, w.x, w.y, 0.0001) > 0.0:
			inside = true
			break
	if not inside:
		return base
	var total := _dists[baked.size()] if _dists.size() > baked.size() else 0.0
	if total <= 0.0:
		return base
	var pieces := _width_flow_pieces()
	if pieces.is_empty():
		return base
	var out := INF
	for p in pieces:
		var d := INF
		for shift: float in [-1.0, 0.0, 1.0]:
			var g := f + shift
			var dd := 0.0
			if g < p.x:
				dd = p.x - g
			elif g > p.y:
				dd = g - p.y
			d = minf(d, dd)
		out = minf(out, p.z + WIDTH_FLOW_SLOPE * d * total)
	return out


func _width_flow_pieces() -> Array[Vector3]:
	if _width_pieces_ready:
		return _width_pieces
	_width_pieces_ready = true
	_width_pieces = []
	var segs := _width_profile().duplicate()
	if segs.is_empty():
		return _width_pieces
	segs.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	for k in segs.size():
		var s: Vector3 = segs[k]
		_width_pieces.append(s)
		var nxt: Vector3 = segs[(k + 1) % segs.size()]
		var next_a := nxt.x if k + 1 < segs.size() else nxt.x + 1.0
		if next_a > s.y + 0.00001:
			_width_pieces.append(Vector3(s.y, next_a, half_width))
	_validate_width_flow()
	return _width_pieces


## Marginile ferestrelor trebuie sa cada unde profilul vechi si cel curs
## coincid, altfel treapta doar se muta pe margine.
func _validate_width_flow() -> void:
	for w in width_flow_windows:
		# Un pas inauntru: pe muchia exacta fereastra nu se aplica deloc.
		for f: float in [w.x + 0.0005, w.y - 0.0005]:
			var old := _width_at_segments(f)
			var flow := _width_flow(fposmod(f, 1.0), old)
			if absf(old - flow) > 0.02:
				push_warning(("Track: fereastra de latime curgatoare %.3f-%.3f are marginea "
					+ "%.3f pe o treapta: vechi %.2f, curs %.2f") % [w.x, w.y, f, old, flow])


## Latimea data doar de sectoare (fara strangeri) — vezi [method width_at].
func _width_at_segments(frac: float) -> float:
	var segs := _width_profile()
	if segs.is_empty():
		return half_width
	var f := fposmod(frac, 1.0)
	var out := half_width
	for seg in segs:
		# `seg` e (start, end, half_width) cu start/end deja desfasurate, deci
		# un sector peste linia de start are end > 1.0 si se testeaza si la
		# f + 1.0. Vezi `_width_profile`.
		var w := _width_blend(f, seg)
		if w < 0.0:
			w = _width_blend(f + 1.0, seg)
		if w >= 0.0:
			out = w
			break
	return out


## Cat de lata e soseaua la fractia `f` din perspectiva unui SINGUR sector, sau
## -1.0 daca fractia e in afara lui cu totul (rampe incluse).
##
## Rampele stau IN AFARA sectorului declarat, nu inauntru: cine scrie
## „de la 0.30 la 0.40 drumul are 3.5" vrea 3.5 pe tot intervalul ala, nu 3.5
## doar la mijloc, cu capetele inca pe jumatate largi.
func _width_blend(f: float, seg: Vector3) -> float:
	var ramp := _width_ramp_frac()
	var a := seg.x
	var b := seg.y
	if f >= a and f <= b:
		return seg.z
	if f < a:
		if f < a - ramp:
			return -1.0
		return lerpf(half_width, seg.z, smoothstep(0.0, 1.0, (f - (a - ramp)) / ramp))
	if f > b + ramp:
		return -1.0
	return lerpf(seg.z, half_width, smoothstep(0.0, 1.0, (f - b) / ramp))


## Lungimea rampei exprimata in fractii de tur, ca sa fie comparabila cu
## fractiile sectoarelor. Pe o pista de 2271 m, 30 m inseamna 0.0132.
##
## Daca lungimea inca nu se stie (chemat inainte de coacerea curbei), intoarce
## o rampa lata in loc sa imparta la zero. Nu se intampla in fluxul normal —
## `rebuild()` coace curba inaintea oricarui generator — dar functia e publica
## prin `width_at`, deci nu se bazeaza pe ordinea apelurilor.
func _width_ramp_frac() -> float:
	var total := _dists[baked.size()] if _dists.size() > baked.size() else 0.0
	if total <= 0.0:
		return 0.05
	return WIDTH_RAMP_M / total


## Sectoarele cu fractiile desfasurate si validate, calculate O SINGURA DATA pe
## rebuild. `width_at` e chemata de zeci de mii de ori pe constructie (o data pe
## inel de drum, plus hazarde, decor, chevron-uri) — refacerea listei la fiecare
## apel ar fi transformat o cautare liniara intr-una patratica.
var _width_segs: Array[Vector3] = []
var _width_segs_ready: bool = false

func _width_profile() -> Array[Vector3]:
	if not _width_segs_ready:
		_width_segs = _validate_width_segments(_width_segments())
		_width_segs_ready = true
	return _width_segs


## Curata declaratiile: latimi imposibile, sectoare goale, suprapuneri.
##
## Toate cele trei se plang in Output si CONTINUA cu ce se poate, in loc sa
## opreasca pista: o pista pe jumatate construita e mai greu de depanat decat
## una care spune ce n-a inteles.
func _validate_width_segments(raw: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for seg in raw:
		var a := fposmod(seg.x, 1.0)
		var b := fposmod(seg.y, 1.0)
		var w: float = seg.z
		if w <= 0.0:
			push_warning("Track: sector de latime cu half_width %.2f — se ignora" % w)
			continue
		# Sub o latime de masina drumul nu mai e drum. Masina are ~1.8 m, deci
		# 2.0 m jumatate de latime lasa 4 m de asfalt: se trece, dar nu se
		# depaseste — exact ce vrea o strangere.
		if w < 2.0:
			push_warning(("Track: sector de latime cu half_width %.2f m — sub 2 m "
				+ "nu mai incape o masina cu spatiu de manevra") % w)
		if is_equal_approx(a, b):
			push_warning("Track: sector de latime gol la fractia %.3f — se ignora" % a)
			continue
		# Sectorul care trece peste linia de start se desfasoara peste 1.0, ca
		# `width_at` sa-l poata testa si la f + 1.0.
		if b < a:
			b += 1.0
		out.append(Vector3(a, b, w))
	for i in out.size():
		for j in range(i + 1, out.size()):
			if _width_segs_overlap(out[i], out[j]):
				push_warning(("Track: sectoarele de latime %.3f-%.3f si %.3f-%.3f "
					+ "se suprapun — castiga primul") % [
					out[i].x, out[i].y, out[j].x, out[j].y])
	return out


## Doua sectoare se ating? Comparatia se face si cu al doilea mutat cu un tur,
## fiindca unul dintre ele poate fi desfasurat peste 1.0.
func _width_segs_overlap(p: Vector3, q: Vector3) -> bool:
	for shift: float in [-1.0, 0.0, 1.0]:
		if p.x < q.y + shift and q.x + shift < p.y:
			return true
	return false


## Latimea la fiecare punct copt, pentru [TrackSideSampler].
##
## Lista GOALA cand pista n-are profil declarat, si asta nu e o optimizare de
## dragul ei: samplerul trateaza lista goala ca „latime constanta" si raspunde
## bit-identic ca inainte. Pistele existente nu platesc nici memorie, nici
## risc, pentru o functie pe care n-o folosesc.
func _baked_widths() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if _width_profile().is_empty() and _width_pinches().is_empty():
		return out
	var n := baked.size()
	out.resize(n)
	for i in n:
		out[i] = width_at(float(i) / float(n))
	return out


## Acelasi lucru, dar intrebat cu un index din [member baked].
##
## Exista separat fiindca majoritatea generatoarelor itereaza pe indici si NU au
## fractia la indemana; convertind aici, nu se imprastie prin cod aceeasi
## impartire la `baked.size()`. Un index inseamna o fractie doar pe bucla
## principala — pe scurtaturi latimea vine din [member TrackRoute.half_width].
func width_at_index(i: int) -> float:
	var n := baked.size()
	if n == 0:
		return half_width
	return width_at(float(((i % n) + n) % n) / float(n))


## Punctele de control ale traseului. INTAI curba din nodul copil "Path"
## (editabila vizual, cu gizmo-uri), apoi cele scrise in cod. Asa ORICE pista
## — inclusiv una definita in cod, ca Alpii — devine editabila din editor in
## clipa in care primeste un nod Path; pana atunci nimic nu se schimba.
func _points() -> Array[Vector3]:
	var path := get_node_or_null("Path") as Path3D
	if path != null and path.curve != null and path.curve.point_count >= 3:
		var pts: Array[Vector3] = []
		for i in path.curve.point_count:
			pts.append(path.curve.get_point_position(i))
		return pts
	return _code_points()

## Punctele scrise in cod — hook-ul pe care il suprascriu pistele definite in
## .gd. Pierde in fata nodului "Path" de indata ce acesta exista.
func _code_points() -> Array[Vector3]:
	push_error("Track: suprascrie _code_points() in subclasa sau adauga un nod Path")
	return []

## Traficul de tuk-tuk-uri (Jodhpur, Track17, brief §3 „Traficul de tuk-tuk-
## uri"): cate corpuri `Car` cu `TrafficController` circula pe traseu, in
## afara masinilor de cursa. IMPLICIT OPRIT (0) — pe toate pistele existente
## (Track01/08/09/.../16) comportamentul ramane NESCHIMBAT; doar Jodhpur il
## va ridica. `Race._spawn_traffic` citeste exportul asta si construieste
## lista separata de tuk-tuk-uri, distribuite uniform pe traseu (vezi acolo).
@export var traffic_count: int = 0

## Cati dintre AI iau scurtatura pe pista asta. Negativ = implicitul din
## `AIController.SHORTCUT_CHANCE` (0.4) — pe toate pistele existente
## comportamentul ramane NESCHIMBAT.
##
## Exista pentru o scurtatura cu gura INGUSTA pazita de un gimmick (vaca din
## ulicioara, Jodhpur): cu 40%, ~3 AI converg pe aceeasi poarta de 4 m, iar
## cand vaca se culca se fac gramada — masurat pe Track17 runda 2: 16-26
## repuneri/cursa, 2 cu vaca inghetata deschisa. Mai putini AI pe acolo, nu
## un AI care ocoleste gimmick-ul: cine o alege tot citeste vaca
## (`branch_is_open`) si pierde scurtatura cand e culcata, ca jucatorul.
@export_range(-1.0, 1.0, 0.05) var ai_shortcut_chance: float = -1.0

## Paznicul de progres al AI-ului (`AIController._watch_progress`) uita
## fereastra curenta la fiecare repunere. Fals = comportamentul vechi, deci
## pistele existente raman NESCHIMBATE (opt-in).
##
## Exista pentru o repunere care duce masina MULT inapoi pe traseu — canalul cu
## `respawn_past_gap` o pune inaintea golului (60-80 m in spate pe kickerul
## Devkund, Jodhpur). Paznicul citea saltul de index ca „mers inapoi" si,
## in fereastra de 2 s, cerea marsarier virat la 23-27 m/s: masina se oprea pe
## loc inaintea kickerului, relua de la zero, ajungea la buza cu ~10 m/s, cadea
## iar in canal — bucla masurata pe Track17 seed 2 (6 repuneri, 1 ejectare).
@export var ai_progress_reset_on_respawn: bool = false

## Terenul de langa o banda secundara urmareste PANTA ei, nu treptele punctelor
## coapte (vezi `TrackSideSampler.smooth_branch_level`). Fals = bit-identic pe
## pistele existente. Pornit pe Stromboli (#616): scurtatura de 17% avea un prag
## de pana la 0,9 m la marginea drumului si nu se putea urca inapoi pe ea.
@export var branch_smooth_level: bool = false

## Muchii FARA PARAPET pe care AI-ul le trateaza ca pe o prapastie, nu ca pe
## o margine de asfalt: fiecare e (frac_start, frac_end, latura, margine_m),
## fractii pe LUNGIME (ca in ProbeRace), latura -1 = stanga sensului de mers,
## +1 = dreapta. Vezi [method ai_drop_edge_at] si `AIController._drop_*`.
## Implicit gol = comportamentul vechi, deci pistele existente raman
## NESCHIMBATE (opt-in, ca [member ai_progress_reset_on_respawn]).
##
## Exista pentru fantana din Jodhpur (POI C): apa e pe stanga pe tot drumul,
## fara parapet (brief), iar caderile veneau din pluton, pe turul 1, in doua
## locuri: iesirea din virajul de intrare (viraj la dreapta, deci apa pe
## EXTERIOR; exact acolo soseaua sare de la 6,5 la 4,5 m, iar masina iesita
## larg ramane sub buza asfaltului si aluneca in cornisa) si apropierea de
## acul de la fund (viraj la stanga, apa pe INTERIOR: masina din dreapta taie
## spre apex si o impinge pe cea de langa ea in apa). Linia AI-ului mergea
## pana la 0,8 din semilatime, adica cu roata pe muchie, iar ocolirea alegea
## la egalitate partea stanga. In zona declarata AI-ul: tine axa la
## `margine_m` de muchie (si la 1,4 m de cealalta margine), intra mai incet
## in virajele cu muchia pe exterior si nu inchide usa vecinului de alaturi.
## Masurat pe 16 seed-uri x 2 variante de decor: iesirile cu axa peste muchia
## stanga 6 -> 1-2, cu roata pe buza 19-21 -> 6-7, caderi in apa 2 -> 0.
@export var ai_drop_edges: Array[Vector4] = []

## Bifeaza in Inspector ca sa reconstruiesti pista (doar in editor).
## Pe o pista definita in cod, PRIMA bifare creeaza si nodul "Path" cu
## punctele reale ale traseului — de atunci curba e a ta, trage de ea.
@export var regenerate: bool = false:
	set(_value):
		regenerate = false
		if Engine.is_editor_hint() and is_inside_tree():
			_editor_regenerate()

## Ce se intampla la Regenerate — suprascris de TrackFromPath, care isi
## aplica intai exporturile custom_*.
func _editor_regenerate() -> void:
	_ensure_path_from_code()
	rebuild()

## Materializeaza curba editabila dintr-o pista definita in cod: un nod
## "Path" cu EXACT punctele din _code_points(), salvat in scena (owner pe
## radacina). Geometria nu se schimba cu nimic — aceleasi puncte, acelasi
## Catmull-Rom — doar sursa lor devine trasabila cu mouse-ul.
func _ensure_path_from_code() -> void:
	if get_node_or_null("Path") != null:
		return
	var pts := _code_points()
	if pts.size() < 3:
		return
	var path := Path3D.new()
	path.name = "Path"
	var curve := Curve3D.new()
	for p in pts:
		curve.add_point(p)
	path.curve = curve
	add_child(path)
	if Engine.is_editor_hint():
		path.owner = get_tree().edited_scene_root

## Fractii (0..1) din traseu unde apar rampe de saritura.
func _ramp_fracs() -> Array[float]:
	return []

## Fractii unde apar bariere mobile.
func _hazard_fracs() -> Array[float]:
	return []

## Fractii unde coboara o avalansa peste sosea.
##
## Gol implicit, si nu doar fiindca asa e sablonul: avalansa e singurul hazard
## care te scoate din cursa ACOPERIND TOT DRUMUL, deci nu are ce cauta pe o
## pista care n-a cerut-o explicit. Se declara aici sau se planteaza vizual cu
## un [HazardMarker] de tip AVALANCHE.
func _avalanche_fracs() -> Array[float]:
	return []

## Fractii unde conducta sparta pulseaza apa peste drum.
##
## Prima din cele doua SURSE de apa, ambele pe acelasi hazard
## (`scenes/hazards/water_hazard.gd`): teava sta pe loc si uda o portiune fixa.
func _hose_fracs() -> Array[float]:
	return []

## Fractii unde marea trece peste sosea (Okinawa: digul, causeway-ul).
##
## A doua sursa de apa. Doua hook-uri si nu unul fiindca difera ce ALEGI cand le
## pui: teava e o portiune permanent alunecoasa (o taxa pe sector), valul e un
## ceas (o fereastra prin care treci sau nu). Mecanica din spate e literalmente
## aceeasi — vezi scenes/hazards/wave_surge.gd.
func _wave_fracs() -> Array[float]:
	return []

## Trombe de mini-typhoon care ratacesc peste sosea (Okinawa).
##
## A treia familie de hazard cu ceas, dupa val si pod, si singura care nu te
## opreste, nu te uda si nu te impinge: te RIDICA. Vezi antetul lui
## scenes/hazards/typhoon_hazard.gd pentru de ce merita o familie proprie.
func _typhoon_fracs() -> Array[float]:
	return []

## Excavatoare suplimentare, explicite (pe langa hazardul tematic).
func _excavator_fracs() -> Array[float]:
	return []

## Dinozauri-landmark: (fractie, parte) — plasati cu intentie, nu aleator.
func _dino_spots() -> Array[Vector2]:
	return []

## Arcade de stanca prin care trece soseaua (fractii 0..1).
func _arch_fracs() -> Array[float]:
	return []

## Defilee: intervale (frac_start, frac_end) in care falezele strang drumul de
## AMBELE parti, inalte si apropiate. Momentul-semnatura al unei piste (#28).
func _gorge_ranges() -> Array[Vector2]:
	return []

## Intrari de mina lipite de perete: (fractie, parte ±1).
func _mine_spots() -> Array[Vector2]:
	return []

## Unde TrackCliffs NU ridica pereti. Landmark-urile hero au avut mereu
## degajarea asta; situl cu schelet o cere la fel de tare, si din acelasi motiv:
## e asezat la 19 m de axa, adica FIX in spatele liniei de faleze, iar fara
## degajare silueta lui nu se vede deloc de pe sosea. Sondele nu prind asta —
## doar o captura din vederea de joc o prinde.
func _cliff_clearings() -> Array[Vector3]:
	var out: Array[Vector3] = _landmark_spots().duplicate()
	for spot in _dino_spots():
		out.append(Vector3(spot.x, spot.y, -1.0)) # id -1: nu e din _LANDMARKS
	for spot in _mine_spots():
		out.append(Vector3(spot.x, spot.y, -1.0))
	# Arcada straddleaza soseaua, deci cere degajare pe AMANDOUA laturile.
	for frac in _arch_fracs():
		out.append(Vector3(frac, 1.0, -1.0))
		out.append(Vector3(frac, -1.0, -1.0))
	# La fel calea ferata, si din acelasi motiv geometric: taie perpendicular pe
	# drum si iese 90 m in fiecare parte, deci intra direct in peretele de canion.
	# Se vedea de la prima captura cu trenul in cadru — locomotiva iesea din
	# stanca — dar nu se vedea in nicio sonda, fiindca nimic nu masoara
	# intersectia dintre doua sisteme care nu se cunosc intre ele.
	for frac in _train_fracs():
		out.append(Vector3(frac, 1.0, -1.0))
		out.append(Vector3(frac, -1.0, -1.0))
	return out

## Landmark-uri hero (turn de apa, benzinarie, moara, semn): fiecare
## (fractie, parte ±1, id-model din _LANDMARKS) — plasate cu intentie.
func _landmark_spots() -> Array[Vector3]:
	return []

## Carusele: moristi uriase cu vane care MATURA soseaua (gimmick de timing).
func _carousel_fracs() -> Array[float]:
	return []

## Deviatoare: bariere oblice care iti schimba traiectoria (gimmick de linie).
func _deflector_fracs() -> Array[float]:
	return []

## Creste de fly-off: te arunca in aer inaintea unui viraj; ratezi aterizarea
## si ajungi in nisipul de sub sosea, de unde te repune un RespawnZone.
func _flyoff_fracs() -> Array[float]:
	return []

## Rapele declarate: (frac_start, frac_end, adancime, latura ±1 sau 0 = ambele).
##
## Terenul urmareste soseaua peste tot — altfel plutea tot ce se aseza langa o
## portiune inaltata. Dar asta umple exact golul in care era gandita drama
## fly-off-ului: ai zbura de pe creasta si ai ateriza linistit pe nisip. Rapa
## declarata taie inapoi terenul acolo unde vrem sa existe chiar o prapastie.
func _ravines() -> Array[Vector4]:
	return []

## Rapele cu racord STRANS (indici in [method _ravines]): vezi [member TrackSideSampler.tight_ravines].
func _tight_ravines() -> Array[int]:
	return []

## PLATOURILE DE BANC declarate (vezi [member TrackSideSampler.bench_patches]): niste
## dreptunghiuri plate care inlocuiesc campul de teren si, cu margine dura intre ele, fac
## o treapta verticala (fata unui gradon). Fiecare: Dictionary cu `x0`, `x1`, `z0`, `z1`
## (lume), `lvl` (PackedVector2Array de (x, cota soselei)) si `soft` (Vector4).
func _bench_patches() -> Array:
	return []

## PAVAJUL platourilor de banc: elementele din [method _bench_patches] care au cheia `paving`
## (Color: tenta dalelor; `paving_fade` = metri de stingere in afara dreptunghiului, implicit 4).
## Intoarce doar ce trebuie terenului: `x0/x1/z0/z1`, `tint`, `fade`. Gol fara cheie.
func _paving_patches() -> Array:
	var out: Array = []
	for bp: Dictionary in _bench_patches():
		if not bp.has("paving"):
			continue
		out.append({"x0": bp["x0"], "x1": bp["x1"], "z0": bp["z0"], "z1": bp["z1"],
			"tint": bp["paving"], "fade": float(bp.get("paving_fade", 4.0))})
	return out


## Care dintre rapele de mai sus sunt CORNISE: buza lipita de asfalt, in loc de
## valea lina de sub o creasta de fly-off. Indici in lista intoarsa de
## [method _ravines].
##
## Doua forme, nu una singura reglabila, fiindca descriu doua lucruri diferite:
## o vale de aterizare vrea buza lina (aluneci in ea), un drum de munte vrea
## muchie (cazi de pe el). Vezi TrackSideSampler.RAVINE_CORNICE_INNER.
func _cornice_ravines() -> Array[int]:
	return []

## Care CORNISE sunt taiate VERTICAL (indici in [method _ravines]): peretele
## de sub buza cade drept, in loc sa se lase in panta.
##
## Se cere doar acolo unde ceva trebuie sa URCE pe langa faleza. Panta unei
## cornise obisnuite se apleaca peste gol, iar un balon ancorat pe podeaua vaii
## urca DREPT si intra in ea (masurat in ProbeBalloon: se infunda dupa 1 m din
## cei 30 de cursa, si ar ajunge sus la 9.6 m in afara asfaltului). Vezi
## TrackSideSampler.RAVINE_SCARP_RIM.
func _scarp_ravines() -> Array[int]:
	return []

## Care dintre rape sunt VIADUCTE (indici in [method _ravines]): golul e si
## SUB sosea, tablierul ramane in aer pe fusta lui, iar dedesubt se aseaza
## pilele si arcadele din kit (DecorManual). O cornisa pe ambele parti fara
## asta e o creasta de stanca cu drumul pe muchie, nu un pod. Vezi
## TrackSideSampler.RAVINE_VIADUCT_OVERHANG.
func _viaduct_ravines() -> Array[int]:
	return []

## PODELE de rapa: (indice in [method _ravines], cota ABSOLUTA y). Sapatura
## nu coboara sub cota, deci o cornisa cu podea e o faleza cu un chei USCAT la
## picior, iar apa incepe dincolo de el (laguna / rapa urmatoare). Fara podea,
## adancimea se masoara de la drum, si un drum care coboara 30 m isi duce
## rapa sub apa la capatul de jos. Vezi TrackSideSampler._floors.
func _ravine_floors() -> Array[Vector2]:
	return []

## LATIMEA unei rape: (indice in [method _ravines], metri de la buza). Fara ea
## rapa sapa lateral pana la marginea hartii si niciun relief de dincolo nu mai
## poate urca — vezi TrackSideSampler._ravine_widths. Se cere acolo unde valea
## trebuie sa aiba un MAL OPUS vizibil, nu un fund infinit.
func _ravine_widths() -> Array[Vector2]:
	return []

## LIMBILE DE MAL: (indice in [method _ravines], fractia centrului, semilungime
## pe sosea m, latime dincolo de asfalt m). Pe ele rapa nu sapa — vezi
## TrackSideSampler.ravine_capes.
func _ravine_capes() -> Array[Vector4]:
	return []

## PANTA podelei unei rape: (indice in [method _ravines], metri de cadere la
## fiecare 100 m dincolo de buza). Fara ea podeaua e o masa plata si, din ochiul
## soferului, valea citeste ca o treapta urmata de ses — vezi
## TrackSideSampler._floor_slopes.
func _ravine_floor_slopes() -> Array[Vector2]:
	return []

## GARDURI pe bucla principala: fiecare Dictionary are "from"/"to" (fractii),
## "scene" (GLB cu Fence_Post/Fence_Rails, ca `TrackBranch.edge_fence`) si
## optional "spacing", "inset", "sink", "board_every", "solid",
## "solid_lead". Vezi [method _build_road_fences].
func _road_fences() -> Array[Dictionary]:
	return []

## APA intr-o rapa: (indice in [method _ravines], cota ABSOLUTA a apei, metri
## de elan la repunere). Vezi [method _build_ravine_water]. Fara ea o rapa e
## uscata pe orice tema fara mare (`water: false`), oricat de adanc ar fi sapata.
func _ravine_water() -> Array[Vector3]:
	return []

## DEBLEELE: (frac_start, frac_end, cota ABSOLUTA a buzei, latura +-1) — soseaua
## taiata in teren, cu peretele urcand pe latura data. Vezi
## TrackSideSampler._lift_cuttings.
func _cuttings() -> Array[Vector4]:
	return []

## Forma comuna a debleelor: (umar m, panta m/m, intindere m). Vezi
## TrackSideSampler.cutting_shape.
func _cutting_shape() -> Vector3:
	return Vector3(5.5, 1.3, 40.0)

## PASAJE PE PILONI: intervale de tur (fractii, x..y, cu wrap peste 1.0) in care
## soseaua trece IN AER peste un alt tronson al aceleiasi piste — nodul rutier
## din Chongqing, sau orice „pista peste pista".
##
## Nu e un viaduct si nu e un pod peste canal, si diferenta e de teren: alea
## sapa un gol SUB drum, iar aici sub drum e un alt drum, care trebuie sa
## ramana pe pamant. Punctele din interval nu mai trag terenul (vezi
## TrackSideSampler.ground_y); tablierul primeste fusta de beton si parapet pe
## ambele parti, iar umerii de pietris se sting. Pilonii vin din kit, ca la
## viaduct. Separarea VERTICALA intre etaje e regula de desen, nu de cod:
## peste TrackRoute.ROAD_ABOVE_TOLERANCE (12 m), altfel testul „pe sosea" nu
## poate deosebi etajele. Vezi docs/track_briefs/chongqing.md §7.1.
func _overpass_ranges() -> Array[Vector2]:
	return []

## Cat de mult e indexul „pe pasaj", 0..1 — masca sampler-ului, ca sa existe o
## singura definitie a intervalului (aceeasi pe care o vede si terenul).
func _overpass_mix(i: int) -> float:
	if _sampler == null:
		return 0.0
	return 1.0 if _sampler.on_overpass(i) else 0.0

## Cat de mult e indexul „pe viaduct", 0..1, cu aceeasi rampa de capat ca
## sapatura (TrackSideSampler.RAVINE_FADE_FRAC). Umerii de pietris se sting
## dupa masura asta, ca pe pod — sub tablier nu e pamant, e gol.
func _viaduct_mix(i: int) -> float:
	var ids := _viaduct_ravines()
	if ids.is_empty() or baked.is_empty():
		return 0.0
	var n := baked.size()
	var total: float = _dists[n] if _dists.size() > n else 0.0
	if total <= 0.0:
		return 0.0
	var f := _dists[i] / total
	var rav := _ravines()
	var best := 0.0
	for ri in ids:
		if ri < 0 or ri >= rav.size():
			continue
		var r: Vector4 = rav[ri]
		var fade := TrackSideSampler.RAVINE_FADE_FRAC
		var a := smoothstep(r.x - fade, r.x, f)
		var b := 1.0 - smoothstep(r.y, r.y + fade, f)
		best = maxf(best, minf(a, b))
	return best

## Ce fel de obstacol mobil sta la fiecare fractie: frac -> dictionar cu
## `model`, si optional `scale`, `roll`, `face_travel`.
##
## Suprascrie steagurile de tema DOAR pentru fractiile listate; restul raman pe
## `hazard_model` al temei. Exista fiindca o pista poate avea mai multe feluri
## de obstacol — vezi Track09, unde fiecare din cele patru vine din alta parte
## a lumii ei. Cheia se rotunjeste la 3 zecimale, ca sa se potriveasca cu
## fractiile scrise in `_hazard_fracs`.
func _hazard_kinds() -> Dictionary:
	return {}

## Masivele declarate: (x, z, raza, cota varfului in lume).
##
## Perechea pe PLUS a rapelor, din acelasi motiv: terenul urmareste soseaua,
## deci interiorul unei bucle care URCA ramane o campie — muntele pe care
## pista pretinde ca se catara nu apare de la sine. Vezi
## TrackSideSampler._lift_peaks pentru profil si pentru banda de protectie a
## asfaltului.
func _peak_specs() -> Array[Vector4]:
	return []

## Nodul e (sau contine) o declaratie de intrare, deci `rebuild` nu are voie
## sa-l stearga: [TerrainPeak], [TrackChannel], [HazardMarker].
##
## Recursiv, fiindca toate trei se pot grupa sub un Node3D oarecare — vezi
## comentariul din `rebuild`. Un grup gol NU e protejat: daca l-ai golit de
## declaratii, e un nod generat ca oricare altul.
func _holds_declarations(node: Node) -> bool:
	if node is TerrainPeak or node is TerrainHollow:
		return true
	if node is TrackChannel or node is HazardMarker:
		return true
	if node is CliffFace or node is TerrainBluff:
		return true
	for child in node.get_children():
		if _holds_declarations(child):
			return true
	return false


## Masivele plasate ca noduri [TerrainPeak] in scena — se ADUNA la cele
## declarate in cod, deci pe o pista ca Alpii poti pune un deal NOU tragand
## un nod, fara sa atingi declaratiile existente. Cautarea e recursiva (poti
## grupa varfurile sub un Node3D "Peaks") si manuala, nu find_children pe
## nume de clasa — sa nu depinda de inregistrarea claselor de script la
## rularea headless.
func _node_peaks() -> Array[Vector4]:
	var out: Array[Vector4] = []
	_island_peaks.clear()
	_collect_peaks(self, out, _island_peaks)
	return out

## Nodurile cu [member TerrainPeak.island] aprins, culese de [method _node_peaks]
## si date samplerului DUPA constructie ([member TrackSideSampler.late_peaks]).
var _island_peaks: Array[Vector4] = []

func _collect_peaks(node: Node, out: Array[Vector4],
		islands: Array[Vector4]) -> void:
	for child in node.get_children():
		if child is TerrainPeak:
			var pk := child as TerrainPeak
			# In coordonatele PISTEI, ca baked si ca tot ce citeste samplerul —
			# conteaza daca varful e grupat sub un nod cu transformare proprie.
			var p := to_local(pk.global_position)
			var spec := Vector4(p.x, p.z, pk.radius_m, p.y)
			if pk.island:
				islands.append(spec)
			else:
				out.append(spec)
		_collect_peaks(child, out, islands)


## Volumele scobite plasate ca noduri [TerrainHollow] — perechea pe MINUS a lui
## `_collect_peaks`, cu aceeasi cautare recursiva si aceleasi coordonate de pista.
##
## Umple DOUA liste paralele fiindca declaratia are cinci numere (axa, raza,
## podea, grosimea peretelui) si Vector4 tine patru. Grosimea sta intr-un
## PackedFloat32Array, nu intr-un Dictionary, ca `ground_y` sa nu ajunga sa
## caute pe cheie in bucla lui interioara.
func _collect_hollows(node: Node, out: Array[Vector4],
		walls: PackedFloat32Array) -> void:
	for child in node.get_children():
		if child is TerrainHollow:
			var hl := child as TerrainHollow
			var p := to_local(hl.global_position)
			out.append(Vector4(p.x, p.z, hl.radius_m, p.y))
			walls.append(hl.wall_m)
		_collect_hollows(child, out, walls)


## Abrupturile plasate ca noduri [TerrainBluff], aceeasi cautare recursiva ca
## la scobituri; cate [constant TrackSideSampler.BLUFF_STRIDE] numere pe nod.
func _node_bluffs() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var st: Array[Node] = [self]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children():
			st.append(c)
		if n is TerrainBluff:
			out.append_array((n as TerrainBluff).spec(self))
	return out


## Scurtaturile desenate ca noduri [TrackBranch] — se ADUNA la cele declarate in
## cod, exact ca varfurile de mai sus. O pista scrisa in cod (Alpii) poate primi
## o scurtatura NOUA tragand un nod, fara sa atinga `_branch_specs()`.
##
## Intoarce acelasi dictionar pe care il returneaza `_branch_specs()`, deci
## `_make_branch()` nu stie si nu-i pasa de unde vine banda.
##
## `entry` / `exit` NU sunt in dictionar, si asta e chiar decizia din #234:
## se DERIVA din capetele curbei desenate (vezi `_branch_ends`), nu se declara.
## Un capat scris de mana ramane in urma la prima ajustare a traseului si lasa
## o treapta in aer.
func _node_branches() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_collect_branches(self, out)
	return out


func _collect_branches(node: Node, out: Array[Dictionary]) -> void:
	for child in node.get_children():
		# Nodul "Path" al traseului principal e tot un Path3D, dar NU e o
		# scurtatura — de aceea verificarea e pe TrackBranch, nu pe Path3D.
		if child is TrackBranch:
			var br := child as TrackBranch
			var mid := br.mid_points(self)
			if mid.size() < 1:
				push_warning("Track: %s n-are puncte — se ignora" % br.name)
				continue
			var spec := {
				"points": mid,
				"wet": br.wet,
				"rain_wet": br.rain_wet,
				"label": br.label if br.label != "" else br.name,
				# Suprafata si contragreutatea de viteza, cu aceleasi chei pe
				# care le poate scrie si o pista din cod in `_branch_specs()`.
				# `surface` lipseste cand nodul zice THEME — atunci
				# `_make_branch` completeaza din tema, ca la culoare.
				"speed_factor": br.speed_factor,
				"rut_depth": br.rut_depth,
				"grass_center": br.grass_center,
				"edge_noise": br.edge_noise,
				"bumpiness": br.bumpiness,
				"tufts": br.tufts,
				"edge_sink": br.edge_sink,
				"elevated": br.elevated,
				"lure_before_entry_only": br.lure_before_entry_only,
			}
			if br.entry_at >= 0.0:
				spec["entry"] = br.entry_at
			if br.exit_at >= 0.0:
				spec["exit"] = br.exit_at
			if br.branch_half_width > 0.0:
				spec["half_width"] = br.branch_half_width
			if br.surface_name() != "":
				spec["surface"] = br.surface_name()
			if br.tint.a > 0.0:
				spec["tint"] = br.tint
			var fence := br.fence_spec()
			if not fence.is_empty():
				spec["fence"] = fence
			out.append(spec)
		_collect_branches(child, out)

## Canalele asezate ca noduri [TrackChannel] — se ADUNA la cele declarate in
## cod, exact ca varfurile si scurtaturile de mai sus. O pista scrisa in cod
## poate primi o rapa NOUA tragand un nod, fara sa atinga `_channel_specs()`.
##
## Intoarce acelasi dictionar ca `_channel_specs()`, cu o singura diferenta:
## in loc de `frac` pune `at` (pozitia nodului). `_resolve_channels()` cauta
## singur indicele — vezi acolo de ce fractia nu se scrie de mana.
func _node_channels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_collect_channels(self, out)
	return out


func _collect_channels(node: Node, out: Array[Dictionary]) -> void:
	for child in node.get_children():
		if child is TrackChannel:
			var ch := child as TrackChannel
			var spec := ch.to_spec(self)
			spec["at"] = ch.local_position(self)
			out.append(spec)
		_collect_channels(child, out)


## Gimmickurile plasate ca noduri [HazardMarker] — se ADUNA la cele declarate in
## cod, exact ca varfurile si scurtaturile de mai sus. O pista scrisa in cod
## poate primi un obstacol NOU tragand un nod, fara sa atinga `_hazard_fracs()`
## si celelalte hook-uri.
##
## Intoarce { kind: HazardMarker.Kind, frac: float, side: int } — adica traduce
## POZITIA nodului in FRACTIA pe care o cer toate `_build_*`. Traducerea se face
## aici si nu in nod fiindca are nevoie de `baked`, care exista abia dupa ce
## traseul e generat.
##
## Cautarea e recursiva (poti grupa obstacolele sub un Node3D "Hazards") si
## manuala, nu `find_children` pe nume de clasa — aceeasi regula ca la varfuri:
## sa nu depinda de inregistrarea claselor de script la rularea headless.
func _node_hazards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if baked.is_empty():
		return out # fara traseu nu exista fractie in care sa traducem pozitia
	_collect_hazards(self, out)
	return out


func _collect_hazards(node: Node, out: Array[Dictionary]) -> void:
	for child in node.get_children():
		if child is HazardMarker:
			var hz := child as HazardMarker
			# In coordonatele PISTEI, ca la varfuri: conteaza daca nodul e grupat
			# sub un Node3D cu transformare proprie.
			var p := to_local(hz.global_position)
			# Proiectia e 2D (vezi `_closest_baked_index`): un nod tras pe un drum
			# care urca sta oricum la alta cota decat punctul baked cel mai
			# apropiat, si cu distanta 3D obstacolul ar aluneca de-a lungul
			# soselei pe bucata care se INTAMPLA sa fie la aceeasi inaltime.
			var spec := hz.model_spec()
			# Grupurile puse pe marker in editor trec pe hazardul CONSTRUIT:
			# markerul e o declaratie, dar cine se aboneaza la grup (metronomul
			# eruptiei, de pilda) are nevoie de nodul viu, nu de declaratie.
			# Grupurile interne ale editorului (prefixate cu _) nu se cara.
			var carried: Array[StringName] = []
			for g in hz.get_groups():
				if not String(g).begins_with("_"):
					carried.append(g)
			if not carried.is_empty():
				spec["groups"] = carried
			# Bolovanul isi poate aduce TRASEUL, desenat ca Path3D sub nod. Se
			# aduce in coordonatele pistei aici, unde stim si transformul
			# grupului in care sta nodul; hazardul il duce apoi in spatiul lui.
			# Fumarola sta LANGA drum, nu pe axa lui: gura e un obiect de decor
			# asezat pe marginea faleze. Fractia singura ar aduce-o pe mijlocul
			# soselei, deci se cara si punctul ei, exact ca la rockfall.
			if hz.kind == HazardMarker.Kind.FUMAROLE:
				spec["at"] = p
			if hz.kind == HazardMarker.Kind.ROCKFALL:
				var curve := hz.route_curve_in(self)
				if curve != null:
					spec["route"] = curve
					# Punctul de impact e al TRASEULUI, nu al nodului: nodul da
					# fractia (unde pe sosea), curba spune exact pe unde trece.
					spec["at"] = p
			out.append({
				"kind": hz.kind,
				"frac": frac_at(_closest_baked_index(p)),
				"side": hz.deflector_side,
				"wave_travel": hz.wave_travel,
				# Infatisarea declarata pe nod, in acelasi vocabular ca o intrare
				# din `_hazard_kinds()` — vezi HazardMarker.model_spec(). Gol cand
				# nodul n-a cerut nimic, si atunci decide tema, ca pana acum.
				"spec": spec,
			})
		_collect_hazards(child, out)


## Portiunile pe care peretele exterior NU e panglica rosie continua:
## (frac_start, frac_end, regim, latura ±1 sau 0 = ambele).
##
## Regimul e una din valorile RAIL_*:
##   RAIL_NONE   nimic. Marginea drumului e marginea drumului.
##   RAIL_POSTS  stalpi rari de lemn, fara panglica intre ei — se vede ca
##               cineva a incercat sa marcheze buza, nu ca te opreste ceva.
##
## De ce exista, si de ce ca EXCEPTIE declarata si nu ca setare de tema:
## regula implicita (gard peste tot pe exterior) e buna si ramane implicita —
## pe majoritatea pistelor peretele e singurul lucru care tine masina in lume.
## Dar pe un drum de munte gardul continuu spune exact pe dos decat vrea pista:
## „esti in siguranta, e o pista". Absenta lui e ce comunica „nu te lasa
## impins". Iar asta e o afirmatie despre O BUCATA de drum, nu despre o lume
## intreaga — de aceea intervale, nu un flag.
##
## COLIZIUNEA DISPARE ODATA CU PANGLICA, si asta e chiar scopul. Pe RAIL_NONE
## chiar poti cadea. Se declara deci numai acolo unde caderea e prevazuta:
## peste o rapa (vezi _ravines) sau pe teren care coboara. Pe o portiune plata
## ar insemna doar ca masina pleaca in campie si asteapta repunerea.
func _rail_segments() -> Array[Vector4]:
	return []

## Regimurile de parapet pentru [method _rail_segments].
enum { RAIL_NONE = 0, RAIL_POSTS = 1 }

## Stalpii de pe RAIL_POSTS: la cati metri unul.
const RAIL_POST_SPACING: float = 9.0
const RAIL_POST_HEIGHT: float = 0.95
const RAIL_POST_RADIUS: float = 0.11


## Ce regim de parapet e declarat la fractia si latura date.
## -1 = niciunul, deci peretele implicit al pistei.
func _rail_mode_at(frac: float, side_sign: float) -> int:
	for seg in _rail_segments():
		if not is_zero_approx(seg.w) and signf(seg.w) != signf(side_sign):
			continue
		# Interval pe un INEL: 0.95 -> 0.05 trece prin start/finish.
		var inside := (frac >= seg.x and frac <= seg.y) if seg.x <= seg.y \
			else (frac >= seg.x or frac <= seg.y)
		if inside:
			return int(seg.z)
	return -1

## Laguna: conturul apei din INTERIORUL buclei, ca poligon in plan XZ.
##
## Regula implicita a temei cu apa e ca interiorul circuitului ramane USCAT
## (vezi TrackSideSampler.ground_y — un atol aparut din greseala nu se vede
## decat de sus). Hook-ul asta e exceptia declarata: o insula inelara in jurul
## unei lagune, unde golul din mijloc E subiectul pistei.
##
## Gol = fara laguna. Adancimea vine din [member lagoon_depth].
func _lagoon_points() -> Array[Vector2]:
	return []

## Scurtaturi: benzi care se desprind din traseu si revin mai tarziu.
##
## Fiecare intrare e un dictionar:
##   entry      fractia (0..1) de pe bucla principala unde se despica
##   exit       fractia unde revine
##   points     punctele intermediare, in coordonate de LUME. Capetele NU se dau
##              — se citesc de pe bucla principala, ca sa nu ramana in urma la
##              prima ajustare de traseu.
##   half_width jumatatea latimii benzii (implicit cat pista)
##   wet        banda uda: grip lateral taiat cat timp esti pe ea
##   label      nume pentru sonde
##
## Scurtatura da TIMP, nu progres: o masina de la jumatatea ei raporteaza
## aceeasi fractie de tur ca una de la jumatatea portiunii ocolite. Vezi
## [TrackRoute.frac_at] — acolo se decide ca nu se poate trisa un tur pe aici.
func _branch_specs() -> Array[Dictionary]:
	return []

## Bolovani care cad de pe faleza (fractii 0..1).
func _rockfall_fracs() -> Array[float]:
	return []

## Treceri de cale ferata cu tren (fractii 0..1).
func _train_fracs() -> Array[float]:
	return []

## Canale navigabile care TAIE soseaua, sarite pe un pod cu travee ridicatoare.
##
## Spre deosebire de rapa si de laguna, care sapa DE LANGA drum, canalul trece pe
## dedesubt: terenul dispare, soseaua ramane un gol, iar peste gol se ridica o
## travee la interval fix. Vezi [LiftBridgeHazard] pentru ciclu si
## [method TrackSideSampler._carve_channel] pentru taietura.
##
## Fiecare intrare e un dictionar:
##   frac        unde taie canalul soseaua (0..1)
##   gap         cati metri de sosea LIPSESC. Se rotunjeste la pasul curbei, iar
##               valoarea OBTINUTA e cea care conteaza pentru saritura — o
##               citeste tools/probe_bridge.gd, nu se presupune.
##   water_half  jumatatea latimii apei, masurata in lungul soselei
##   bank        pe cati metri urca malul de la apa la cota drumului
##   depth       cat sub cota soselei de acolo sta fundul dragat
##   reach       cat de departe merge canalul in fiecare parte
##   fade        pe ultimii metri din `reach` canalul se stinge in largul din jur
##   label       nume pentru sonde
func _channel_specs() -> Array[Dictionary]:
	return []

## Scenografia pistei: decorul asezat DUPA O REFERINTA, sector cu sector.
##
## Gol pe majoritatea pistelor — decorul lor vine din benzile statistice ale lui
## [TrackDecor]. O pista care are o referinta desenata (Okinawa v2) declara aici
## ce sta unde: digul cu tetrapozi, portul, satul, zidurile de cetate, lanul.
## Formatul fiecarei intrari e documentat in [TrackScenography].
func _scenography() -> Array[Dictionary]:
	return []

## Registrul de array-uri pe CPU porneste INAINTE de _ready-ul decorului manual
## (copiii sunt gata inaintea pistei, iar _enter_tree vine de sus in jos) si se
## inchide dupa constructie. Vezi [MeshCpu].
func _enter_tree() -> void:
	if not is_node_ready():
		MeshCpu.begin()

func _ready() -> void:
	rebuild()
	MeshCpu.end()
	if not Engine.is_editor_hint():
		_bake_manual_decor()

## Coace vizualul static din DecorManual in MultiMesh-uri pe celule (vezi
## `TrackDecorBatch.bake_manual`: de ce, ce ramane nod). Doar in joc: in editor
## nodurile sunt sursa de adevar si trebuie sa ramana editabile.
##
## Asteapta doua cadre fiindca WorldProp isi pune clasele de material, ruptura
## de accente si alegerea variantelor prin `call_deferred` din `_ready`, iar
## unele dintre ele amana mai departe; coacerea trebuie sa vada starea finala.
## `--no-batch` / `--no-manual-batch` o sar, pentru A/B in sonde;
## `--decal-cell=N` schimba latura celulelor de langa decaluri (masuratori).
func _bake_manual_decor() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-batch") or args.has("--no-manual-batch"):
		return
	var dm := get_node_or_null(^"DecorManual") as Node3D
	if dm == null:
		return
	for _i in 2:
		await get_tree().process_frame
	if not is_instance_valid(dm) or not dm.is_inside_tree():
		return
	var cell := TrackDecorBatch.DECAL_CELL_M
	for arg in args:
		if arg.begins_with("--decal-cell="):
			cell = maxf(10.0, float(arg.trim_prefix("--decal-cell=")))
	var t0 := Time.get_ticks_msec()
	var r := TrackDecorBatch.bake_manual(dm, cell)
	var unified := TrackDecorBatch.unify_triplanar(self, r.get("tri_converted", {}))
	print("DecorManual coacere: %d noduri de mesh -> %d buffere (%d instante, %d luminate), %d noduri triplanare unificate, %d ms"
		% [r["hidden"], r["batches"], r["instances"], int(r.get("lit_batches", 0)), unified,
			Time.get_ticks_msec() - t0])
	# Loturile vecine cu aceeasi cheie de randare, intr-unul singur pe celula
	# (`TrackDecorBatch.merge_multimeshes`): decorul manual si covorul.
	var roots: Array[Node3D] = [dm]
	var carpet := get_node_or_null(^"Decor") as Node3D
	if carpet != null:
		roots.append(carpet)
	var t1 := Time.get_ticks_msec()
	var mg := TrackDecorBatch.merge_multimeshes(roots, dm)
	if int(mg["groups"]) > 0:
		print("Contopire loturi: %d MultiMesh -> %d, %d ms" % [mg["sources"], mg["groups"],
			Time.get_ticks_msec() - t1])
	# Piesele mici nu mai arunca umbra (`TrackDecorBatch.drop_small_shadows`).
	var no_sh := TrackDecorBatch.drop_small_shadows(roots)
	if no_sh > 0:
		print("Umbra stinsa pe %d piese mici de decor" % no_sh)

## Reconstruieste toata pista (folosit si de editor, la Regenerate).
##
## Sterge doar ce a generat codul. Un nod pe care l-ai asezat DE MANA in editor
## si l-ai salvat in .tscn are `owner` setat (radacina scenei), pe cand tot ce
## adaugam noi cu add_child() are owner null — deci decorul asezat manual
## supravietuieste si la Regenerate, si la runtime. Vezi docs/decor_manual.md.
func rebuild() -> void:
	_mat_cache.clear() # altfel raman materialele temei precedente
	# Foaia de uzura e copil fara owner, deci bucla de mai jos o elibereaza;
	# referinta trebuie sa moara odata cu ea, altfel stamp_wear ar scrie
	# intr-un viewport eliberat.
	_road_wear = null
	# Acelasi motiv pentru consumatorii externi de uzura (LeafCarpet).
	wear_sinks.clear()
	# Profilul de latime se recalculeaza: la Regenerate in editor, declaratiile
	# se pot fi schimbat de sub noi, iar lungimea pistei (deci si lungimea
	# rampelor, in fractii) se schimba la orice retus de traseu.
	_width_segs_ready = false
	_width_pieces_ready = false
	_terr_cells = 0 # grila de teren se recoace odata cu curba
	for child in get_children():
		if child is Path3D:
			continue # curba editabila a pistelor custom ramane
		if _holds_declarations(child):
			# Declaratie de INTRARE, ca si curba — nu e output generat.
			# Nodul declara varful / rapa / gimmickul, nu e lucrul insusi.
			#
			# Testul e RECURSIV, si asta a fost un bug real: pana aici se
			# verifica doar copilul direct, desi documentatia lui `_node_peaks`
			# invita explicit la grupare („poti grupa varfurile sub un Node3D").
			# Un grup e un Node3D oarecare, fara owner in cod — deci pica la
			# `child.free()` si ducea cu el toate declaratiile dinauntru.
			# Se vedea ca „nodurile dispar la primul Regenerate", fara nimic in
			# consola.
			continue
		if child.owner != null:
			continue # asezat de mana in editor, salvat in scena
		child.free()
	_build_curve()
	# Se aduna din nou la fiecare regenerare, altfel Regenerate in editor ar
	# lasa steguletele sa ocoleasca si campuri care nu mai exista.
	_built_ice_fields.clear()
	# Canalele INAINTEA samplerului: el sapa dupa ele, iar restul generatorilor
	# intreaba tot de aici unde e golul din sosea.
	_resolve_channels()
	# Gaurile cerute de pasajele rotitoare, din acelasi motiv si in acelasi loc:
	# tot ce emite carosabil intreaba mai jos `_road_gap`.
	_resolve_span_holes()
	# Dupa coacerea curbei (deci si a rutelor), inainte de orice generator care
	# aseaza ceva langa drum: toti citesc sloturi SI cota terenului de aici.
	#
	# Samplerul primeste SI latimea de referinta, SI profilul pe puncte coapte.
	# Prima ramane pentru raspunsurile care nu au un loc anume in vedere
	# (praguri, bugete); a doua e pentru tot ce stie UNDE se afla — banda de
	# protectie a asfaltului, buza rapelor, malul lagunei, sloturile de decor.
	# Pe o pista fara profil declarat lista e goala, deci samplerul raspunde
	# exact ca inainte.
	# Scobiturile se aduna INAINTE: constructorul le cere, iar o cautare de
	# noduri n-are ce cauta in lista de argumente.
	var hollows: Array[Vector4] = []
	var hollow_walls := PackedFloat32Array()
	_collect_hollows(self, hollows, hollow_walls)
	_sampler = TrackSideSampler.new(baked, _dists, _points(), half_width,
		float(_world_seed() % 1000) * 0.01, _ravines(),
		theme_flag("seabed_drop", 0.0), _branch_corridor_points(),
		_lagoon_poly(), lagoon_depth, _channels, _peak_specs() + _node_peaks(),
		_cornice_ravines(), _baked_widths(), _branch_carve_points(),
		_viaduct_ravines(), _overpass_ranges(), _ravine_floors(),
		hollows, hollow_walls, _scarp_ravines(), _ravine_widths(),
		_ravine_floor_slopes())
	# Insulele (TerrainPeak.island): culese de _node_peaks() chiar mai sus, in
	# lista de argumente, si date DUPA constructie — samplerul le ridica dupa
	# rape. Goala pe orice pista fara noduri cu flagul.
	_sampler.late_peaks = _island_peaks
	_sampler.smooth_branch_level = branch_smooth_level
	# Debleele, tot dupa constructie: lista goala pe orice pista fara ele.
	_sampler.cuttings = _cuttings()
	_sampler.ravine_capes = _ravine_capes()
	_sampler.cutting_shape = _cutting_shape()
	# Abrupturile (TerrainBluff), tot dupa constructie: goale pe orice pista
	# fara noduri, deci ground_y nu se schimba acolo.
	_sampler.bluffs = _node_bluffs()
	# Platourile de banc (treptele de gradon): goale pe orice pista fara ele.
	_sampler.bench_patches = _bench_patches()
	_sampler.tight_ravines = _tight_ravines()
	# Tarmul: implicit lenes (atol), dar temele vulcanice il pot strange.
	# Vezi TrackSideSampler.shore_in / shore_out.
	_sampler.dune_scale = float(theme_flag("dune_scale", 1.0))
	_sampler.shore_in = float(theme_flag("shore_band_in",
		TrackSideSampler.SHORE_BAND_IN))
	_sampler.shore_out = float(theme_flag("shore_band_out",
		TrackSideSampler.SHORE_BAND_OUT))
	_sampler.lagoon_in = float(theme_flag("lagoon_band_in",
		TrackSideSampler.LAGOON_BAND_IN))
	_sampler.lagoon_out = float(theme_flag("lagoon_band_out",
		TrackSideSampler.LAGOON_BAND_OUT))
	_sampler.lagoon_inner = float(theme_flag("lagoon_inner",
		TrackSideSampler.LAGOON_INNER))
	_sampler.lagoon_rim = float(theme_flag("lagoon_rim",
		TrackSideSampler.LAGOON_RIM))
	build_step.emit(&"pregatire")
	_build_environment()
	_build_road()
	_build_branch_surfaces()
	_build_road_fences()
	_build_walls()
	_build_parapets()
	_build_viaduct_nets()
	build_step.emit(&"drum")
	# Tuburile de tunel DUPA sosea si ziduri (le foloseste ca reper de cota) si
	# INAINTEA gimmickurilor: zona de camera pe care o aduc trebuie sa existe
	# cand se monteaza restul. Vezi `_build_tunnels`.
	_build_tunnels()
	for frac in _ramp_fracs():
		_build_ramp(frac)
	for frac in _hazard_fracs():
		_build_hazard(frac)
	for frac in _excavator_fracs():
		_build_excavator(frac)
	for spot in _dino_spots():
		_build_dino(spot.x, spot.y)
	for frac in _arch_fracs():
		_build_arch(frac)
	for spot in _mine_spots():
		_build_mine(spot.x, spot.y)
	for spot in _landmark_spots():
		_build_landmark(spot.x, spot.y, int(spot.z))
	for frac in _hose_fracs():
		_build_hose(frac)
	for frac in _wave_fracs():
		_build_wave_surge(frac)
	for frac in _typhoon_fracs():
		_build_typhoon(frac)
	for frac in _flyoff_fracs():
		_build_flyoff(frac)
	for frac in _deflector_fracs():
		_build_deflector(frac)
	for frac in _carousel_fracs():
		_build_carousel(frac)
	for frac in _rockfall_fracs():
		_build_rockfall(frac)
	for frac in _train_fracs():
		_build_train(frac)
	_lane_bias.clear()
	for frac in _train_along_fracs():
		_build_train_along(frac)
	_lane_lane.clear()
	for seg in _lane_corridors():
		_lane_lane.append(seg)
	_lane_floor.clear()
	for seg in _lane_bias_sectors():
		_lane_bias.append(seg)
		_lane_floor.append(seg)
	for frac in _avalanche_fracs():
		_build_avalanche(frac)
	for rg in _ice_field_ranges():
		_build_ice_field(rg)
	for frac in _hummock_fracs():
		_build_hummock(frac)
	# Gimmickurile plantate ca noduri, DUPA cele din cod: intra prin exact
	# aceleasi `_build_*`, deci un obstacol tras in viewport e identic cu unul
	# declarat intr-o fractie. Vezi `_node_hazards`.
	for hz in _node_hazards():
		_build_node_hazard(hz)
	for ch in _channels:
		# Un canal se trece ori pe pod, ori din saritura — nu amandoua. Cu
		# `jump: true` golul ramane gol si primeste in schimb o trambulina pe
		# toata latimea (vezi _build_channel_kicker).
		if bool(ch.get("ford", false)):
			continue # vad: drumul intra in apa, deci n-are ce trece peste el
		if bool(ch.get("jump", false)):
			_build_channel_kicker(ch)
		else:
			_build_lift_bridge(ch)
	_build_markers()
	_build_ice_flags()
	_build_start_gate()
	_build_start_line()
	_build_center_line()
	build_step.emit(&"obstacole")
	_build_shoulders()
	build_step.emit(&"umeri")
	_build_kerbs()
	_build_tire_marks()
	_build_world_decor()
	build_step.emit(&"decor")
	# Chevron-urile DUPA decor, nu inaintea lui: canionul si stancile de margine
	# se aseaza exact pe exteriorul virajelor, adica fix unde stau si semnele.
	# Puse inainte, primul semn de pe Dunele a iesit INGROPAT intr-o faleza.
	# Acum semnul isi cauta singur un loc liber (vezi _place_chevron).
	_build_chevrons()
	# Gardul, tot dupa decor si din acelasi motiv: isi alege dreptele libere.
	_build_fences()
	# Terenul DUPA faleze: le citeste pozitiile ca sa coaca umbra la baza lor.
	# Fara asta, stancile par lipite peste nisip, nu infipte in el.
	_build_terrain()
	build_step.emit(&"teren")
	# Umbrele de contact DUPA teren: fiecare disc isi citeste cota din sampler,
	# si trebuie sa cada peste asfalt/nisip, nu sub ele.
	_build_prop_contact()
	build_step.emit(&"umbre")
	# Apa DUPA teren: are nevoie de aceleasi cote ca sa stie unde e tarmul.
	_build_water()
	_wire_scene_water_hazards()
	_build_world_bounds()
	build_step.emit(&"apa")
	# Decorul lovibil de pe marginea drumului, din fisierul pistei (daca are unul). Ultimul:
	# se aseaza cu raze pe lumea gata construita — vezi RoadsideProps.
	RoadsideProps.attach(self)

## Cablează hazardele de apa DECLARATE CA NODURI in scena (azi: [TideHazard]).
##
## Cele construite de pista prin fractii (`WaterHose`, `WaveSurge`) isi primesc
## materialul in `_build_wave` / `_build_hose`, INAINTE de `add_child`. Un nod
## pus de mana in .tscn nu trece pe acolo, deci ar rămâne cu `film_material`
## null si ar desena un albastru propriu — adica un material in plus la
## numaratoarea garzii, exact felul in care bugetul creste pe nesimtite
## (vezi `WaterHazard.film_material`).
##
## Se apeleaza DUPA `_build_water`: materialul marii exista abia atunci.
## Hazardul isi reface foaia de apa cu materialul primit; daca nu e inca
## construita (nod adaugat intre timp), apelul e inofensiv.
func _wire_scene_water_hazards() -> void:
	if not theme_flag("water", false):
		return
	var mat := _water_material()
	for node in find_children("*", "TideHazard", true, false):
		var tide := node as TideHazard
		if tide == null:
			continue
		tide.film_material = mat
		tide.apply_film_material(mat)
		# Apa pe banda REALA, nu pe coarda ei (vezi TideHazard.fit_to_route).
		tide.fit_to_route(self)


## Linia discontinua de mijloc, din geometrie (fara texturi): placute albe
## la fiecare 6.5m de-a lungul curbei.
func _build_center_line() -> void:
	# Pe nisip nu se picteaza. Linia ar fi ramas singurul marcaj de pe o
	# suprafata care nu poarta marcaje, si prima care ar fi spus "asta e tot
	# asfalt, doar vopsit in nisipiu".
	if road_is_loose():
		return
	# Cheie de tema `center_line` (implicit true): Angkor are pavaj de gresie
	# si laterita, fara vopsea (bara: nicio marcare pe drum).
	if not bool(theme_flag("center_line", true)):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := baked.size()
	var total := _dists[n]
	var lift := Vector3.UP * 0.045
	var d := 4.0
	var idx := 0
	# Tema poate cere LINIE DUBLA GALBENA continua (US-163, Monument Valley,
	# brief §4: CAR_YELLOW 16): doua benzi de 0.14 m la +-0.15 m de axa, in bucati
	# de 3.25 m (coarda mica pe viraje). Implicit (false): placutele albe de 2.8 m
	# la 6.5 m, bit-identice pe toate celelalte piste.
	var dbl := bool(theme_flag("center_line_double_yellow", false))
	var step := 3.25 if dbl else 6.5
	var seg_len := 3.3 if dbl else 2.8
	var hw := 0.07 if dbl else 0.18
	var offs := PackedFloat32Array([-0.15, 0.15]) if dbl else PackedFloat32Array([0.0])
	# Puntea de lemn (scena Kiyomizu) nu poarta marcaj de sosea.
	var wood := _wood_deck_ranges()
	while d < total - 5.0:
		while idx + 1 < _dists.size() and _dists[idx + 1] < d:
			idx += 1
		var i := idx % n
		# Nici portiunile de pamant ale unei bucle mixte (`_dirt_ranges`): linia
		# se opreste exact unde incepe drumul nepavat, ca pe un drum de pamant
		# intreg.
		if _road_gap(i) or _road_ice(i) or _road_dirt(i, (i + 1) % n) \
				or (not wood.is_empty() and _frac_in_ranges(frac_at(i), wood)):
			d += step
			continue
		var dir := (baked[(i + 1) % n] - baked[i]).normalized()
		var side := _side_at(i)
		for o in offs:
			var a := baked[i] + dir * (d - _dists[i]) + lift + side * o
			var b := a + dir * seg_len
			st.add_vertex(a - side * hw); st.add_vertex(a + side * hw)
			st.add_vertex(b - side * hw)
			st.add_vertex(a + side * hw); st.add_vertex(b + side * hw)
			st.add_vertex(b - side * hw)
		d += step
	st.generate_normals()
	_add_visual_mesh(st.commit(), Palette.color(Palette.CAR_YELLOW) if dbl
		else Color(0.92, 0.9, 0.78))


## Textura equirectangulara a cerului pe azimut (vezi `sky_azimuth` in `_build_environment`).
##
## Cheile: `sun_color` (piersica langa soare), `away_color` (furtuna in partea opusa), `sun_alpha` /
## `away_alpha` (cat acopera fiecare), `sun_height` / `away_height` (inaltimea in radiani unde
## amestecul scade la ~1/e), `mottle` (variatia de nor, 0..1). Soarele vine din rotatia temei, deci
## piersica sta mereu sub lumina reala. Rotatia: u = atan2(x, -z) / TAU + 0.5, v = acos(y) / PI.
func _azimuth_sky_texture(cfg: Dictionary) -> ImageTexture:
	var w := 256
	var h := 128
	var rot := _sun_rotation_deg()
	var to_sun := -(Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y),
		deg_to_rad(rot.z))) * Vector3.FORWARD)
	var sun_az := atan2(to_sun.x, -to_sun.z)
	var warm: Color = cfg.get("sun_color", Color(1.0, 0.72, 0.5))
	var away: Color = cfg.get("away_color", Color(0.2, 0.14, 0.3))
	var a_warm := float(cfg.get("sun_alpha", 0.7))
	var a_away := float(cfg.get("away_alpha", 0.85))
	var h_warm := float(cfg.get("sun_height", 0.45))
	var h_away := float(cfg.get("away_height", 1.1))
	var mottle := float(cfg.get("mottle", 0.25))
	var noise := FastNoiseLite.new()
	noise.seed = 24
	noise.frequency = 0.9
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var elev := (0.5 - (float(y) + 0.5) / float(h)) * PI   # +PI/2 zenit, 0 orizont
		var e := maxf(elev, 0.0)
		for x in w:
			var az := ((float(x) + 0.5) / float(w) - 0.5) * TAU
			var away_t := smoothstep(0.15, 0.85, (1.0 - cos(az - sun_az + PI)) * 0.5)
			var kw := exp(-e / h_warm) * (1.0 - away_t)
			var ka := (0.35 + 0.65 * exp(-e / h_away)) * away_t
			var col := warm.lerp(away, away_t)
			var a := clampf(a_warm * kw + a_away * ka, 0.0, 1.0)
			var n := noise.get_noise_2d(cos(az) * 3.0 + elev * 2.0, sin(az) * 3.0 + elev * 2.0)
			a = clampf(a * (1.0 + n * mottle), 0.0, 1.0)
			if elev < 0.0:
				a = 0.0
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)

## Cerul temei cu BANDA DE ORIZONT: `ProceduralSkyMaterial`-ul deja configurat,
## copiat camp cu camp in `sky_band.gdshader`, plus felia pictata.
##
## De ce o imagine pe cer si nu geometrie de fundal: ce sta la 1-6 km nu are
## paralaxa pe un circuit de cateva sute de metri, iar geometria reala acolo ar fi
## taiata oricum de ChaseCamera.FAR_PLANE (380 m) si de ceata. Pe cer nu e taiata
## de nimic si costa o citire de textura pe pixelii de cer.
##
## Cheile: `texture` (equirectangulara cu alfa, u = 0,5 spre -Z), `lat_min` /
## `lat_max` (grade; trebuie sa fie exact cele din randare), `below` (marea de sub
## banda), `yaw_deg` (rotatie). Banda se coace cu HAZE = `sky_horizon` al temei,
## deci departarea ei se topeste exact in gradientul desenat aici.
##
## Ceata trebuie sa-si lase cerul: `fog_sky_affect` mic (altfel banda e acoperita
## complet, ca orice cer de tema — memoria cerul-temei-ascuns-de-ceata), iar cu
## `fog_aerial` 1.0 geometria departata se spala spre CERUL din spatele ei, adica
## spre banda — apa jocului de la 340 m intra in marea pictata, fara cusatura.
func _sky_band_material(sky_mat: ProceduralSkyMaterial, cfg: Dictionary) -> ShaderMaterial:
	var tex := _tex(str(cfg.get("texture", "")))
	var shader := load("res://scenes/tracks/sky_band.gdshader") as Shader
	if tex == null or shader == null:
		push_warning("sky_band: lipseste textura sau shaderul, raman pe cerul procedural")
		return null
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("sky_top_color", sky_mat.sky_top_color)
	m.set_shader_parameter("sky_horizon_color", sky_mat.sky_horizon_color)
	m.set_shader_parameter("sky_curve", sky_mat.sky_curve)
	m.set_shader_parameter("sky_energy", sky_mat.sky_energy_multiplier)
	m.set_shader_parameter("sky_cover", sky_mat.sky_cover)
	m.set_shader_parameter("sky_cover_modulate", sky_mat.sky_cover_modulate)
	m.set_shader_parameter("ground_bottom_color", sky_mat.ground_bottom_color)
	m.set_shader_parameter("ground_horizon_color", sky_mat.ground_horizon_color)
	m.set_shader_parameter("ground_curve", sky_mat.ground_curve)
	m.set_shader_parameter("sun_angle_max", deg_to_rad(sky_mat.sun_angle_max))
	m.set_shader_parameter("sun_curve", sky_mat.sun_curve)
	m.set_shader_parameter("band", tex)
	m.set_shader_parameter("band_lat_min", deg_to_rad(float(cfg.get("lat_min", -7.5))))
	m.set_shader_parameter("band_lat_max", deg_to_rad(float(cfg.get("lat_max", 15.0))))
	m.set_shader_parameter("band_yaw", float(cfg.get("yaw_deg", 0.0)) / 360.0)
	m.set_shader_parameter("band_below_color", cfg.get("below", sky_mat.ground_horizon_color))
	# Felia de NOAPTE (opt-in, `night_texture` + `below_night`): o amesteca
	# DuskCycle prin `band_night_mix`; fara DuskCycle ramane la 0 (nefolosita).
	var night := _tex(str(cfg.get("night_texture", "")))
	if night != null:
		m.set_shader_parameter("band_night", night)
		m.set_shader_parameter("band_below_night", cfg.get("below_night", Color(0.1, 0.1, 0.12)))
	return m

## Lumea pistei: cer, soare, teren si dealuri/dune de fundal — tematice.
func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = theme_sky_top
	sky_mat.sky_horizon_color = theme_sky_horizon
	sky_mat.ground_bottom_color = theme_fog.darkened(0.4)
	sky_mat.ground_horizon_color = theme_sky_horizon
	# Nori. Camera Ignition e mai plata (7° in loc de 11°), deci orizontul coboara
	# si cerul creste la ~48% din cadru — fara nimic in el, camera mai buna face
	# imaginea mai GOALA. sky_cover se inmulteste peste gradient, zero draw calls.
	#
	# sky_cover se ADUNA peste gradient, nu se inmulteste — cu modulate alb si
	# textura gri deschis, cerul iesea complet alb. Modulate-ul e deci foarte
	# scazut: norii trebuie doar sugerati, nu sa acopere albastrul.
	var clouds := _tex("res://assets/textures/sky_cover.png")
	if clouds != null:
		sky_mat.sky_cover = clouds
		# Alfa din tema: noaptea norii nu sunt luminati de nimic, iar la 0.35
		# stratul ADUNAT peste un gradient intunecat iesea o pata alburie.
		sky_mat.sky_cover_modulate = Color(1.0, 0.97, 0.92,
			float(theme_flag("sky_cover_alpha", 0.35)))
	# CER PE AZIMUT (opt-in, cheia de tema `sky_azimuth`): ProceduralSkyMaterial n-are gradient pe
	# azimut, dar are `sky_cover` (textura equirectangulara cu alfa, amestecata peste gradient si
	# deja dimata de RainCycle prin `sky_cover_modulate`). O textura generata la incarcare, nu un
	# asset, tine deci piersica spre soare si furtuna violet spre partea opusa, fara shader nou si
	# fara sa rupa ploaia. Tema fara cheie ramane pe codul de mai sus, bit-identic.
	var az_cfg: Variant = theme_flag("sky_azimuth", null)
	if az_cfg is Dictionary:
		sky_mat.sky_cover = _azimuth_sky_texture(az_cfg as Dictionary)
		sky_mat.sky_cover_modulate = Color(1.0, 1.0, 1.0, 1.0)
	# Discul soarelui + haloul lui (sun_angle_max, 30 grade implicit) se
	# deseneaza din DirectionalLight. Pe o tema de noapte cu "luna" aproape
	# verticala iesea o pata luminoasa la zenit, in cadru la fiecare urcare.
	if not bool(theme_flag("sky_sun_disc", true)):
		sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	# BANDA DE ORIZONT (opt-in, cheia de tema `sky_band`): acelasi cer, rescris ca
	# shader (`sky_band.gdshader`), plus o felie pictata cu ce e la kilometri —
	# turnuri, mare, vapoare. Vezi `_sky_band_material`. Tema fara cheie ramane pe
	# `ProceduralSkyMaterial`, bit-identic (si DuskCycle/RainCycle, care il cer).
	var band_cfg: Variant = theme_flag("sky_band", null)
	if band_cfg is Dictionary:
		var band_mat := _sky_band_material(sky_mat, band_cfg as Dictionary)
		if band_mat != null:
			sky.sky_material = band_mat
			# Ceata cu `fog_aerial` citeste cerul din harta de radianta, nu din
			# banda. La 256 (implicit) marea pictata se intindea peste orizont si
			# un deal de la 300 m iesea verde-inchis. Se calculeaza o data la
			# incarcare (cerul nu are TIME), deci nu costa pe cadru.
			sky.radiance_size = int(band_cfg.get("radiance", Sky.RADIANCE_SIZE_256))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Ambientul: NU direct din cer pe tema de desert.
	#
	# Cerul e albastru intens (#4085EB) si, luat ca ambient, isi lasa nuanta pe
	# tot ce e deschis la culoare. Masurat pe nisip: canalul albastru urca de la
	# 0x6A la 0xCD, deci #D8A86A (cald) ajungea #EAD8CD (gri-roz). Nu era o
	# problema de luminozitate — rosul si verdele erau corecte — deci nici
	# expunerea, nici energia soarelui nu o puteau repara: alea scad toate cele
	# trei canale deodata.
	#
	# In realitate lumina indirecta de pe o intindere de nisip vine in cea mai
	# mare parte DE LA NISIP, nu de la cer. Folosim culoarea de bounce din
	# style_bible §5 (#E2B77A) ca sursa de ambient, si umbrele ies calde in loc
	# de albastre.
	var ambient: Variant = theme_flag("ambient_color")
	if ambient != null:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = ambient
		env.ambient_light_energy = theme_flag("ambient_energy", 0.22)
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 1.0
	# Ceata doar IN JOC: camera editorului sta la kilometri deasupra scenei
	# in vederile ortogonale, iar ceata ar acoperi totul intr-o pata uniforma.
	env.fog_enabled = not Engine.is_editor_hint()
	env.fog_light_color = theme_fog
	if theme_flag("fog_depth", false):
		# FOG_MODE_DEPTH, cu inceput si sfarsit explicite (style_bible §6: 90 ->
		# 250m), in loc de exponential. Doua motive: se stie EXACT unde dispare
		# geometria, deci camera poate taia fix acolo (vezi ChaseCamera.far); si
		# prim-planul ramane complet limpede, in loc sa capete un val subtire de
		# ceata pe tot ce e la 20-50m.
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = float(theme_flag("fog_begin", 90.0))
		# Capatul e steag de tema, nu constanta, si diferenta se vede pe munte:
		# la 250 m crestele de fundal (inele la 300-500 m) erau COMPLET
		# inghitite — 13 siluete asezate corect, zero vizibile. Intr-un peisaj
		# alpin distanta mare e chiar subiectul; intr-un canion, ceata care
		# taie la 250 m e ce ascunde marginea lumii.
		env.fog_depth_end = float(theme_flag("fog_end", 250.0))
		# Implicit se ingroasa spre final (1.4), nu liniar: aerul limpede
		# pana departe, ceata doar la marginea lumii. Cheia a fost adaugata
		# pentru savana sub furtuna, care parea sa ceara aer INCARCAT, deci
		# liniar (1.0). Masurat la integrare pe cadrul de ansamblu, liniarul
		# e exact ce spala departarea: cu 1.0 pastram 33% din saturatia de
		# prim-plan la distanta, cu 1.4 pastram 50% (referinta: 67%). Cheia
		# ramane — o tema o poate cere liniara — dar Serengeti sta acum tot
		# pe 1.4, si nicio tema nu foloseste inca 1.0.
		env.fog_depth_curve = float(theme_flag("fog_curve", 1.4))
		# CAT DE OPACA devine ceata la `fog_depth_end`, nu de la ce distanta
		# incepe. In FOG_MODE_DEPTH Godot inmulteste rampa de adancime cu
		# `fog_density`, deci sub 1.0 geometria departata ramane o silueta
		# tentata in loc sa fie stearsa complet. Implicitul 1.0 = purtarea de
		# pana acum, deci temele vechi nu se schimba.
		env.fog_density = float(theme_flag("fog_max", 1.0))
	else:
		env.fog_density = theme_flag("fog_density", 0.0035)
	# PERSPECTIVA AERIANA: cat din lumina CERULUI se amesteca in ceata cu
	# adancimea (0 = culoare de ceata pura, implicitul Godot si al temelor
	# vechi, deci cheia nu schimba nimic unde nu e declarata).
	#
	# Cheile de ceata pe INALTIME (`fog_height` / `fog_height_density`) au
	# fost incercate aici si SCOASE: in `FOG_MODE_DEPTH` Godot le ignora
	# complet. Masurat pe cadrul de ansamblu, A/B bit-identic cu baza —
	# `fog_height_density` -0.06 si chiar +2.0 (valoare absurda) dau aceleasi
	# 285 de randuri clasificate drept cer si aceeasi saturatie pe benzi.
	# Ceata pe inaltime cere FOG_MODE_EXPONENTIAL, adica renuntarea la
	# inceputul/sfarsitul explicit pe care se bazeaza ChaseCamera.far.
	# Din sep 2026 temele de zi o declara la 0.35 (Serengeti 0.20, cerul de
	# furtuna e deja in ceata; Chongqing 1.0 din nov 2026, cu banda de orizont):
	# obiectele departate se trag spre culoarea cerului DE DEASUPRA lor, nu
	# spre o singura culoare de ceata — muntele intra in cer, nu se lipeste
	# de o panza plata. E aceeasi formula de ceata, deci nu costa nimic.
	env.fog_aerial_perspective = float(theme_flag("fog_aerial", 0.0))
	# Cat din cer acopera ceata (1.0 = tot, implicitul Godot si al temelor
	# vechi). Ceata de ADANCIME vede cerul la infinit, deci cu 1.0 sky_top si
	# sky_horizon nu ajung niciodata pe ecran — orice cer de tema e de fapt
	# culoarea cetii. Serengeti (cer de furtuna) e prima tema care il coboara.
	env.fog_sky_affect = float(theme_flag("fog_sky_affect", 1.0))
	# Culorile flat au nevoie de un pic de "pop": saturatie si contrast.
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Expunerea: SINGURA parghie globala de luminozitate a scenei.
	#
	# Cerul de desert e albastru intens si foarte luminos; cu ambient din cer la
	# contributie plina, nisipul iesea #EAD8CD (gri-roz spalat) in loc de #D8A86A,
	# iar granulatia de suprafata disparea complet in saturatie.
	#
	# Se regleaza AICI, nu din energia soarelui sau din contributia cerului:
	# ambele schimba si raportul dintre lumina directa si umbra, deci "repara"
	# nisipul stricand altceva. Valoarea e calibrata masurand pixelii din
	# snapshot, nu din ochi — vezi comentariul de la theme_exposure.
	env.tonemap_exposure = theme_exposure
	env.adjustment_enabled = true
	# Salturatia NU e cheie de tema cu buna stiinta: compensarea de saturatie
	# a apei (vezi nota de la _water_material) e masurata pe 1.18, si o pista
	# care ar schimba-o si-ar strica marea in tacere. Contrastul e — abaterea
	# lui misca mult mai putin apa si e prima parghie de "adancime" din
	# referinta (#207).
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = float(theme_flag("adjust_contrast", 1.05))
	# Bloom-ul din style_bible §8, pana acum doar specificat. Threshold-ul sta
	# PESTE alb (1.1): dupa FILMIC aproape nimic nu-l depaseste in mod normal,
	# deci efectul apare doar pe varfurile reale de lumina — soarele pe caroserii,
	# spuma, cerul la orizont — nu ca un val lăptos pe toata scena. Doar
	# nivelurile 2-3 (mip-uri mici) sunt active: halo strans, cost minim.
	#
	# ATENTIE la indici: `set_glow_level` numara de la 0 (sunt 7 niveluri,
	# 0..6), dar inspectorul le eticheteaza `glow_levels/1`..`glow_levels/7`.
	# Prima versiune a buclei mergea pe etichete (`range(1, 8)`) si arunca
	# la fiecare incarcare de pista "Index p_level = 7 is out of bounds".
	# Indicii 2 si 3 de mai jos sunt cei EFECTIV activi de atunci — adica
	# etichetele 3-4 din inspector, nu 2-3. Se pastreaza asa: ei sunt in
	# snapshot-urile pe care s-a calibrat restul tonemap-ului.
	if theme_glow and gfx_tier >= 1:
		env.glow_enabled = true
		env.glow_intensity = 0.25
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.1
		# ATENTIE la indexare: set_glow_level() ia indici 0..6, dar proprietatile
		# din inspector se cheama glow_levels/1..7. Deci nivelurile 2 si 3 din
		# comentariul de mai sus sunt indicii 1 si 2. Bucla mergea pana la 7 si
		# arunca "Index p_level = 7 is out of bounds" la fiecare incarcare de
		# pista, iar nivelurile active erau de fapt 3 si 4.
		for level in range(7):
			env.set_glow_level(level, 1.0 if level in [1, 2] else 0.0)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	# Elevatie 42°, azimut 315° (din stanga-sus) — style_bible §5. Constanta e
	# impartita cu _water_material(): glint-ul apei trebuie sa cada din acelasi
	# soare care lumineaza lumea.
	#
	# Vechiul (-48, -30) bătea aproape vertical si dinspre spatele camerei, deci
	# umbrele cadeau SUB si IN SPATELE stancilor, unde nu le vede nimeni. La 42°
	# umbra unei faleze de 10m se intinde ~11m pe nisip, transversal pe drum:
	# exact indiciul de volum care lipsea.
	#
	# De la #207 unghiul e cheie de tema ("sun_rotation_deg", default constanta
	# de mai sus): referinta de coasta are soare de dupa-amiaza tarzie, iar o
	# pista care vrea umbre mai lungi nu trebuie sa le ia pentru tot jocul.
	# Apa isi ia scanteierea din ACEEASI valoare (vezi _water_material).
	sun.rotation_degrees = _sun_rotation_deg()
	sun.light_color = theme_sun_color
	sun.light_energy = theme_sun_energy
	# Umbrele contrazic litera CLAUDE.md ("umbre ieftine sau blob shadows").
	# Decizie asumata dupa comparatia cu Reckless Racing 3 / Beach Buggy Racing:
	# contactul cu solul e ce lipsea cel mai tare — fara el orice obiect pare
	# lipit peste fundal, nu asezat in el. Ramane O SINGURA lumina directionala,
	# doar ca acum arunca.
	#
	# Configuratia e cea mai ieftina care da contact real: o singura cascada, pe
	# 90m. Dincolo preia ceata (depth 90->250), deci nu se vede lipsa lor.
	#
	# COMUTATORUL E theme_shadows. Daca primul test pe device nu tine 60fps, se
	# stinge de acolo si AO-ul copt ramane singura sursa de volum.
	# ...si al doilea comutator, al jucatorului: nivelul grafic ECONOMIC
	# (GameState.gfx_tier = 0) le stinge pe orice tema.
	var shadows := theme_shadows and gfx_tier >= 1
	sun.shadow_enabled = shadows
	if shadows:
		# DOUA CASCADE (sep 2026, planul de grafica pe mobil). Comentariul de
		# la SHADOW_DISTANCE spunea ca a doua cascada "ar dubla draw call-urile
		# de umbra ale intregii scene"; masurat cu ProbePerf, nu e asa: felia
		# apropiata (primii ~15% din 110 m) contine doar casterii de langa
		# masina, deci cateva zeci de desene, nu inca o scena. In schimb harta
		# de umbra din jurul masinii — unde se uita ochiul, si unde vine
		# contactul rotilor cu solul — capata de ~6 ori mai multi texeli pe
		# metru. `blend_splits` topeste granita dintre felii, altfel s-ar
		# vedea o linie unde rezolutia se schimba. Cheia `shadow_splits` a
		# temei poate cere 1 (vechea purtare) daca o pista anume o cere.
		#
		# ...si profilul ieftin al telefonului (`shadow_single_split`, oct
		# 2026) cere tot 1: pe iPhone 12 Pro costul umbrei s-a dovedit a fi in
		# pixelii care o primesc, iar banda de amestec dintre felii citeste
		# AMBELE harti. Cu plafonul de distanta de mai jos, o cascada pe 2048
		# da 37 texeli/m — mai mult decat felia departata de azi.
		if int(theme_flag("shadow_splits", 2)) >= 2 and not shadow_single_split:
			sun.directional_shadow_mode = \
				DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_split_1 = float(
				theme_flag("shadow_split_1", 0.15))
			sun.directional_shadow_blend_splits = true
		else:
			sun.directional_shadow_mode = \
				DirectionalLight3D.SHADOW_ORTHOGONAL
		# Cheia de tema `shadow_distance` era SCRISA in trei teme si nu se
		# citea niciodata (POI B, runda 6): valoarea folosita era constanta
		# SHADOW_DISTANCE. Pe Serengeti casterii care conteaza — acaciile de pe
		# umeri si randul apropiat al turmei — stau la 8-45 m, deci 110 ii
		# acopera; cheia ramane totusi onorata, ca sa nu mai minta comentariul
		# din tema (memoria `justificarea-din-comentariu-se-verifica`).
		# Plafonul telefonului (`shadow_distance_cap`) se aseaza PESTE tema:
		# pixelii de dincolo de el nu mai citesc harta deloc, si tot ce e
		# dincolo e oricum in ceata (fog_begin e la 90-100 m pe temele astea).
		var shadow_dist := float(theme_flag("shadow_distance", SHADOW_DISTANCE))
		if shadow_distance_cap > 0.0:
			shadow_dist = minf(shadow_dist, shadow_distance_cap)
		sun.directional_shadow_max_distance = shadow_dist
		# Estompeaza muchia umbrei. Fara ea, o cascada singura pe 90m da o linie
		# taioasa de pixeli pe nisip.
		sun.shadow_blur = float(theme_flag("shadow_blur", 1.4))
		# ADANCIMEA UMBREI, ca steag de tema (POI D, runda 4). Implicit
		# `shadow_opacity` e 1.0, deci un punct la umbra primeste NUMAI
		# ambientul. Masurat pe carosabilul din padurea Serengeti: umbra 31,
		# soare 126, raport 0.24 — in bara de referinta raportul e 0.46 (umbra
		# 85 / soare 184). Nu e o problema de cat de MULTA umbra e (baleierea
		# continua da 81% insorit in medie), ci de cat de ADANCA: in padure
		# umbra e umpluta de lumina reflectata de frunzisul insorit, pe care
		# ambientul global constant nu o modeleaza. Ridicarea ambientului ar
		# spala si zonele insorite si ar strica raportul soare/ambient al temei
		# (memoria `geometria-fara-lumina-e-invizibila`); `shadow_opacity`
		# atinge NUMAI pixelii aflati la umbra. Implicitul ramane 1.0, deci
		# nicio tema fara steag nu se schimba.
		sun.shadow_opacity = float(theme_flag("shadow_opacity", 1.0))
		# Falezele sunt mari si inclinate; cu bias implicit apar dungi de shadow
		# acne pe fetele orientate spre soare.
		sun.shadow_bias = float(theme_flag("shadow_bias", 0.06))
		# NORMAL_BIAS SE SCALEAZA CU UNGHIUL SOARELUI, si asta e miezul
		# problemei de pe Cappadocia — nu "rezolutia intinsa pe umbre lungi",
		# cum arata prima ipoteza. Sunt doua lucruri diferite, si doar unul
		# depinde de soare:
		#
		# 1. Volumul umbrei NU depinde de soare. Godot potriveste caseta
		#    ortografica pe o SFERA in jurul feliei de frustum [near, max_dist],
		#    deci la FOV 68 si 110 m iese o sfera de raza 159 m — o caseta de
		#    318 m, adica de trei ori cascada. Pe atlasul implicit de mobil
		#    (2048) un texel de umbra are 16 cm. Cifra e ACEEASI la 42 si la 13
		#    grade; nu soarele razant o strica.
		# 2. Ce depinde de soare e cat de departe impinge `normal_bias` umbra
		#    LATERAL. Offsetul se ia pe normala suprafetei, iar pe teren aproape
		#    orizontal componenta utila creste cu 1/sin(elevatie):
		#      42 grade -> 1.6 * 0.16 / sin(42) = 0.38 m
		#      13 grade -> 1.6 * 0.16 / sin(13) = 1.14 m
		#    Un metru si un sfert intre obiect si umbra lui = umbra dezlipita,
		#    adica exact "conurile par lipite peste fundal".
		#
		# Temele care cer `shadow_bias_from_sun` isi DERIVA valoarea din elevatie
		# (vezi `_shadow_normal_bias_for_sun`), ca sa pastreze decalajul de la 42
		# de grade in loc de cifra. Restul raman pe cifra fixa.
		var forced: Variant = theme_flag("shadow_normal_bias", null)
		if forced != null:
			sun.shadow_normal_bias = float(forced)
		elif bool(theme_flag("shadow_bias_from_sun", false)):
			sun.shadow_normal_bias = _shadow_normal_bias_for_sun()
		else:
			sun.shadow_normal_bias = SHADOW_NORMAL_BIAS_REF
		# PANCAKE-UL, si asta e cauza reala a "nu se vede nicio umbra aruncata".
		#
		# Godot trage planul near al camerei de umbra pana la casterul cel mai
		# apropiat si il tine la cel mult `pancake_size` metri — un truc de
		# precizie in depth buffer, care presupune tacit ca umbra e SCURTA fata
		# de cutia cascadei. La soare de amiaza asa si e.
		#
		# La 13 grade nu mai e: umbra unui horn de 14 m are 14 / tan(13) = 60 m,
		# de trei ori pancake-ul implicit de 20 m. Casterul iese din felia de
		# adancime pastrata si umbra lui pur si simplu nu se deseneaza — nu
		# slaba, nu dezlipita, ci ABSENTA. De aia trei runde de reglaje pe
		# casteri (bias, cascada, azimut, ambient) n-au schimbat nimic in poza:
		# lucrau pe o umbra care nu ajungea niciodata sa fie randata.
		#
		# Dovada e o captura cu un CUB de 8 m suspendat peste banda: cu pancake
		# 20 nu are umbra deloc, cu pancake 0 arunca peste tot drumul. Cubul a
		# fost sonda de control — obiect propriu, la coordonata camerei, exact
		# ca sa nu depinda verdictul de conurile pistei.
		#
		# 0 = fara clamp. Se plateste in precizie de depth, si se vede: la
		# elevatii mari ar da peter-panning. De aia e derivat, nu global —
		# pistele cu soare normal isi pastreaza cei 20 m.
		var pancake: Variant = theme_flag("shadow_pancake", null)
		if pancake != null:
			sun.directional_shadow_pancake_size = float(pancake)
	add_child(sun)

	# _build_terrain() NU se cheama de aici: are nevoie de pozitiile falezelor ca
	# sa coaca AO la baza lor, iar alea exista abia dupa _build_world_decor().
	# Vezi ordinea din rebuild().
	var centroid := _centroid()
	var ground_body := StaticBody3D.new()
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(2000, 1, 2000)
	ground_shape.shape = ground_box
	# ATENTIE: doar XZ din centroid — centroid.y include media dealurilor
	# si ar ridica podeaua de coliziune deasupra soselei (perete invizibil).
	#
	# Cutia asta NU mai e podeaua pe care se conduce: de cand terenul are
	# coliziune proprie (vezi _build_terrain), ea e doar ultima plasa, pentru
	# cazul in care cineva iese complet din harta. De aceea coboara SUB cel mai
	# jos punct posibil — altfel ar astupa fundul rapelor declarate.
	var lowest := INF
	for p in baked:
		lowest = minf(lowest, p.y)
	ground_shape.position = Vector3(centroid.x,
		lowest - _sampler.max_ravine_depth() - 10.0, centroid.z)
	# Solul blocheaza si el camera: fara asta, pe o coama camera trece prin nisip
	# si vezi lumea de dedesubt.
	ground_body.collision_layer |= CAMERA_BLOCKER_LAYER
	ground_body.add_child(ground_shape)
	add_child(ground_body)

	_build_horizon(centroid)

## Inelele de siluete de la orizont: (distanta_min, distanta_max, cate, variante).
##
## Cele apropiate sunt JOASE, cele departate INALTE. Invers decat pare intuitiv,
## dar asa apare perspectiva: o formatiune de 60m la 320m se inalta pe cer peste
## una de 25m la 170m, exact ca intr-un peisaj real de canion.
## `clear` = cat de departe de sosea trebuie sa stea silueta. E PER INEL, nu o
## singura cifra: inelul apropiat are siluete mici (scara 1.2) si cel mai putin
## loc, iar o degajare comuna de 160 m il facea practic imposibil de populat.
const HORIZON_RINGS := [
	{"near": 150.0, "far": 200.0, "count": 5, "scale": 1.2, "clear": 95.0,
		"picks": ["Butte_A", "Mesa_A"]},
	{"near": 200.0, "far": 255.0, "count": 6, "scale": 1.7, "clear": 130.0,
		"picks": ["Butte_B", "Mesa_A", "Mesa_B"]},
	{"near": 255.0, "far": 320.0, "count": 5, "scale": 2.4, "clear": 160.0,
		"picks": ["Butte_C", "Butte_B", "Mesa_B"]},
]
## Cat trebuie sa stea o silueta departe de sosea. Generos, pentru ca siluetele
## sunt scalate agresiv (vezi "scale" in inele) si o mesa de 78m devine, la
## scara 2.6, o formatiune de peste 200m latime.
const HORIZON_CLEARANCE: float = 120.0


## Siluetele de la orizont: butte-uri si mese reale, in inele concentrice.
##
## Inlocuiesc cele 12 sfere turtite de dinainte. Alea costau ~9000 de triunghiuri
## (chiar si dupa ce le-am coborat rezolutia) si aratau ca un sir de movile
## identice — nu-ti spuneau NIMIC despre unde esti pe pista.
##
## Astea sunt reperele de orientare (style_bible §7: landmark dominant la 4-6
## secunde). Fiecare inel are alta gama de siluete, deci "sunt langa turnul
## ingust" devine o informatie reala.
func _build_horizon(centroid: Vector3) -> void:
	var horizon_model: String = theme_flag("horizon_model", "")
	if horizon_model.is_empty() or not ResourceLoader.exists(horizon_model):
		_build_horizon_fallback(centroid)
		return
	var scene := load(horizon_model) as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + 1
	# Unghiuri ECHIDISTANTE cu jitter, nu complet aleatoare.
	#
	# Varianta veche trag ea la zar unghi SI raza, si renunta dupa 60 de
	# incercari. Masurat pe Dunele: plasa 6 din 16 siluete cerute, si nu spunea
	# nimic. Pe o pista care se auto-intersecteaza si ocupa ~380x220 m, cele mai
	# multe directii cad in banda de degajare, deci zarul le nimerea rar.
	#
	# Acum fiecare silueta primeste propriul SECTOR de cerc si cauta pe raza in
	# el. Unghiul e garantat, deci acoperirea orizontului ramane uniforma chiar
	# daca o directie e stramta — si un sector care chiar n-are loc se
	# RAPORTEAZA, nu dispare in tacere.
	var missed := 0
	var placed := 0
	# Cate siluete au incaput doar dupa ce li s-a relaxat degajarea. Se
	# raporteaza separat de `missed`: una relaxata E pe cer (deci arcul nu mai e
	# gol), dar sta mai aproape de sosea decat ar vrea tema, si daca numarul
	# creste inseamna ca inelul cere prea mult pentru forma pistei.
	var relaxed := 0
	# Inelele pot veni din TEMA, ca si numele siluetelor.
	#
	# Cele implicite sunt calibrate pe butte-uri de desert (25-60 m, degajare
	# 95-160 m). Un varf alpin de 92 m la scara 1.2 e o formatiune de peste
	# 110 m latime, iar pe o pista de 535x400 m nu exista NICIUN punct la
	# 150-200 m de centroid care sa aiba si 95 m degajare fata de sosea:
	# masurat, 0 din 10 siluete incapeau si toata garda tipa. Muntele isi cere
	# propriile inele — mai departe si mai putine, fiindca fiecare piesa e de
	# trei ori cat un butte.
	var rings: Array = theme_flag("horizon_rings", HORIZON_RINGS)
	for ring in rings:
		var count := int(ring["count"])
		var arc := TAU / float(count)
		var clear: float = float(ring["clear"])
		for slot in count:
			var angle := float(slot) * arc \
				+ rng.randf_range(-arc * 0.35, arc * 0.35)
			# Azimut FIX (optional, din sep 2026, Jodhpur): un reper unic
			# (palatul Umaid Bhawan) trebuie sa cada unde il vede camera, nu
			# la un unghi tras la sorti. Unghiul e in conventia de mai jos
			# (cos pe X, sin pe Z, fata de centroid). Tragerea rng de mai sus
			# ramane, ca sirul aleator al celorlalte inele sa fie identic.
			if ring.has("angle_deg"):
				angle = deg_to_rad(float(ring["angle_deg"]))
			var pos := Vector3.ZERO
			var found := false
			# Distanta e REZULTAT, nu intrare. Raza se masoara din centroid, dar
			# degajarea din SOSEA — pe o pista de 380x220 m care se
			# auto-intersecteaza, cele doua nu se pot satisface simultan intr-un
			# interval fix, si de-aia inelul apropiat ramanea gol.
			#
			# Acum pornim de la marginea interioara a inelului si impingem spre
			# exterior pana intalnim degajarea. Inelul ramane sa dea SCARA si
			# ordinea de citire; distanta se aseaza singura.
			# Plafonul e legat de grila de teren (centroid ±380 m), nu de inel:
			# o silueta impinsa dincolo de ea ar sta peste cutia plata de rezerva,
			# nu peste nisipul vizibil.
			# Plafonul era fix (355 m), legat de grila de teren a Dunelor. Pe o
			# lume mai mare el taia inelele inainte sa apuce sa caute: inelul
			# alpin de la 430 m pornea deja peste limita, deci bucla nu rula
			# niciodata. Acum plafonul urmeaza inelul CERUT, cu marja de
			# cautare — cine declara un inel departat primeste unde sa-l puna.
			var limit: float = maxf(float(ring["far"]) + 90.0, 355.0)
			# DEGAJAREA E O PREFERINTA, NU O CONDITIE — si asta e un bug de
			# orizont gol, nu o reglare de numere.
			#
			# Sectorul cerea `clear` si atat: daca pe toata raza nu gasea niciun
			# punct destul de departe de sosea, slotul se sarea. Rezultatul e
			# CER GOL pe arcul ala, adica exact defectul pe care sectoarele
			# echidistante trebuiau sa-l repare — acoperirea era garantata ca
			# unghi, dar nu si ca prezenta. Masurat pe Cappadocia: 3 din 6
			# siluete, deci jumatate de orizont fara nimic pe el, si criticul a
			# citit 49.6% din partea de sus a cadrului drept cer gol (8.5% in
			# referinta).
			#
			# De ce nu se repara coborand `clear` in tema: degajarea e reala, ea
			# tine o mesa de 200 m latime sa nu aterizeze pe drum. Pe o pista
			# care se auto-intersecteaza pur si simplu NU exista, pe unele
			# azimuturi, niciun punct care sa o satisfaca — nicio cifra unica nu
			# poate fi si generoasa pe directiile stramte si sigura pe celelalte.
			# Coborand-o global s-ar apropia siluetele de sosea pe TOATE
			# directiile, inclusiv pe cele care aveau loc.
			#
			# Se cauta deci in trepte: intai la degajarea ceruta, apoi relaxand-o
			# progresiv, si se ia PRIMA care incape. Un sector stramt primeste o
			# silueta mai apropiata de drum (dar cat mai departe cu putinta pe
			# directia lui), unul larg ramane exact cum era. Podeaua e la 55% din
			# degajarea ceruta: sub ea silueta ar intra in campul de joc, si
			# atunci e chiar mai bine sa lipseasca.
			# PODEAUA RELAXARII CRESTE CU PIESA (runda 25).
			#
			# Runda 24 a pus podeaua la 55% din degajare, la fel pentru toate
			# siluetele, si a umplut 6/6 sloturi. Captura de la volan arata insa
			# ca pretul nu e uniform: cele doua masive Erciyes aduse mai aproape
			# nu se citesc ca fundal, ci ca GEOMETRIE APROPIATA — doua triunghiuri
			# palide care umplu centrul cadrului si mananca exact planul median pe
			# care ar fi trebuit sa-l sugereze. Un butte mic la aceeasi degajare
			# relaxata nu face raul asta.
			#
			# Cauza e ca podeaua se masura in procente din `clear`, adica dintr-o
			# cifra de TEMA, fara sa stie cat de lata e piesa pe care o aseaza.
			# Erciyes intra la scara 1.35 pe un inel cu scara proprie: la 55% din
			# degajare, o cutie de sute de metri ajunge sa subintinda un unghi de
			# obiect din prim-plan.
			#
			# Se leaga deci podeaua de SCARA inelului, nu de un procent fix: cu cat
			# piesa e mai mare, cu atat i se permite mai putina relaxare. Un slot
			# stramt cu o piesa mare ramane gol — si asta e alegerea corecta, o
			# spune si captura: cer gol pe un arc e mai putin rau decat un munte
			# care se preface ca e aproape. Sloturile cu piese mici se umplu in
			# continuare, deci castigul rundei 24 nu se pierde tot.
			#
			# PRIMA INCERCARE A FOST PE SCARA INELULUI, SI N-A PRINS NIMIC.
			# Masurat cu un print pe fiecare relaxare, pe Cappadocia:
			#   RELAX inel scale=0.95 clear=110 -> 0.55 dist=190
			#   RELAX inel scale=0.95 clear=110 -> 0.85 dist=352
			# Amandoua relaxarile sunt pe inelul APROPIAT (scara 0.95), nu pe cel
			# de 1.35 pe care il banuiam. O podea calculata din `ring["scale"]` le
			# lasa pe amandoua sa treaca, fiindca scara lor e sub 1.
			#
			# Ce le desparte e DISTANTA, si acolo e si raul: una sta la 352 m
			# (fundal curat, nimeni nu se plange de ea) si una la 190 m, adica pe
			# muchia interioara a inelului. Aia e silueta pe care criticul o
			# citeste ca geometrie apropiata — o piesa de sute de metri asezata la
			# 190 m subintinde un unghi de obiect din prim-plan, oricat de
			# "orizont" ar fi in intentie.
			#
			# Deci degajarea se negociaza doar in schimbul DEPARTARII: cu cat
			# silueta e mai aproape, cu atat i se cere mai mult `clear`. La 190 m
			# nu se relaxeaza deloc, spre 320 m se relaxeaza complet. Un slot
			# stramt care nu-si permite nici asa ramane gol — si captura spune ca
			# asa e mai bine: cer gol pe un arc e mai putin rau decat un munte
			# care se preface ca e in fata ta.
			var relaxari: Array[float] = [1.0, 0.85, 0.7, 0.55]
			# POZITIE FIXA (optional, oct 2026, Okinawa): `"at": Vector2(x, z)` in
			# coordonate de lume sare peste cautarea pe raza. Cautarea porneste din
			# CENTROID, iar pe o insula care ocupa ~640 m din cei ~700 ai lumii, o raza
			# de 230-340 m din centroid cade mai ales PE insula (insula Ie ajungea in
			# mijlocul dealului), nu in largul din care trebuie sa se vada. Pozitia se
			# alege din harta, la 250-340 m de sosea, in mare. Fara cheia asta, nimic
			# nu se schimba pe celelalte teme (aceeasi tragere rng, aceeasi cautare).
			if ring.has("at"):
				var at: Vector2 = ring["at"]
				pos = Vector3(at.x, 0.0, at.y)
				found = true
			# SIR TANGENT, DEGAJARE PE AMPRENTA (optional, oct 2026, Ha Long):
			# `"horizon_footprint": true` in tema. Cautarea de mai jos masoara
			# degajarea in PIVOT, ceea ce e corect pentru un butte de 25-60 m,
			# dar nu pentru un SIR de turnuri de 148-304 m la scara 1-1,56 cu
			# rotatie la zar: masurat cu `tools/probe_horizon_clear.gd`, trei
			# siruri treceau la 1-2 m de axa soselei, iar 10 din 12 intrau sub
			# 100 m — raportat la volan ca „blocuri gri, unele chiar in mijlocul
			# pistei". Aici piesa se alege INAINTE de cautare, se intoarce cu
			# lungimea tangenta la cerc (un fundal care priveste circuitul, nu
			# un perete vazut din capat) si `clear` se cere de la TOATA amprenta.
			# Fara cheie, ramura nu ruleaza si sirul rng ramane bit-identic.
			var fp_model: Node3D = null
			var fp_yaw := 0.0
			var fp_scale := 1.0
			var fp_pts := PackedVector2Array()
			if bool(theme_flag("horizon_footprint", false)) and not found:
				var fp_picks: Array = ring["picks"]
				var fp_theme_picks: Array = theme_flag("horizon_picks", [])
				if not fp_theme_picks.is_empty():
					fp_picks = fp_theme_picks[mini(rings.find(ring),
						fp_theme_picks.size() - 1)]
				fp_model = _extract_glb_node(scene,
					fp_picks[rng.randi_range(0, fp_picks.size() - 1)])
				if fp_model == null:
					missed += 1
					continue
				# Rotatia Y cu unghiul t duce X-ul local in (cos t, -sin t);
				# tangenta la cerc in unghiul `angle` cere t = PI/2 - angle.
				fp_yaw = PI * 0.5 - angle + rng.randf_range(-0.2, 0.2)
				fp_scale = float(ring["scale"]) * rng.randf_range(0.85, 1.2)
				fp_pts = _footprint_grid(fp_model)
				# Fara relaxare sub 85%: o silueta care nu incape la degajare
				# reala ramane afara (cer gol pe un arc e mai putin rau decat
				# un perete gri la marginea drumului — vezi podeaua de mai sus).
				for relax: float in [1.0, 0.85]:
					var dist: float = float(ring["near"])
					while dist <= limit:
						var cand := centroid \
							+ Vector3(cos(angle), 0, sin(angle)) * dist
						if _footprint_clear(cand, fp_pts, fp_yaw, fp_scale,
								clear * relax):
							pos = cand
							found = true
							break
						dist += 6.0
					if found:
						if relax < 1.0:
							relaxed += 1
						break
				if not found:
					fp_model.queue_free()
					missed += 1
					continue
			for relax in ([] if found else relaxari):
				var dist: float = float(ring["near"])
				while dist <= limit:
					var cand := centroid 						+ Vector3(cos(angle), 0, sin(angle)) * dist
					# Cat de mult are voie sa se relaxeze AICI: 0 la 190 m (adica
					# `clear` intreg, fara negociere) si 1 de la 320 m in sus.
					# Intre ele liniar, ca sa nu existe o raza pe care o silueta
					# sare brusc mai aproape de drum.
					var voie := clampf((dist - 190.0) / 130.0, 0.0, 1.0)
					var prag: float = clear * (1.0 - (1.0 - relax) * voie)
					if _road_distance_xz(cand) >= prag:
						pos = cand
						found = true
						break
					dist += 6.0
				if found:
					if relax < 1.0:
						relaxed += 1
					break
			if not found:
				missed += 1
				continue
			# Numele siluetelor sunt per TEMA, nu globale. `HORIZON_RINGS` le
			# tinea hardcodate (Butte_A, Mesa_B...), ceea ce mergea cat timp
			# exista un singur set de orizont; o insula numita `Butte_A` doar ca
			# sa treaca de o lista ar fi fost o minciuna in fisier. Cu steagul de
			# tema, fiecare tema isi aduce numele ei, iar cea fara steag pastreaza
			# lista din inel.
			var picks: Array = ring["picks"]
			var theme_picks: Array = theme_flag("horizon_picks", [])
			if not theme_picks.is_empty():
				picks = theme_picks[mini(rings.find(ring),
					theme_picks.size() - 1)]
			var model := fp_model if fp_model != null else _extract_glb_node(
				scene, picks[rng.randi_range(0, picks.size() - 1)])
			if model == null:
				continue
			add_child(model)
			# Ingropate 4m: taie muchia de la baza si le aseaza in peisaj.
			# Ingropate 4 m SUB nisipul de acolo, nu sub cota zero: la 150-320 m
			# terenul e deja dune in jurul mediei pistei, nu o podea plata.
			# COBORARE PER INEL (optional, oct 2026, Transfagarasan): `"dy": -24.0` se
			# ADAUGA la cei 4 m de ingropare. Norii (17 m grosime) si campia trebuie sa
			# stea in vai, SUB drum, nu pe cota terenului de la 300 m: acolo ar fi o
			# placa pe cer. Fara cheie, `dy` = 0 si pozitia ramane bit-identica.
			var dy: float = float(ring.get("dy", 0.0))
			model.position = Vector3(pos.x,
				_sampler.ground_y(pos.x, pos.z) - 4.0 + dy, pos.z)
			if fp_model != null:
				# Baza pe OGLINDA APEI sau pe teren, nu pe fundul marii plus un
				# `dy` fix: un sir de 300-470 m nu sta pe un singur fund. Cu
				# `dy` +21 calculat pentru fundul de -24, sirurile cazute pe
				# uscat pluteau 20 m in aer (captura, oct 2026). Se ia cel mai
				# jos punct de teren de sub amprenta, ridicat la cota marii.
				var low := INF
				for p in fp_pts:
					var w := _footprint_world(pos, p, fp_yaw, fp_scale)
					low = minf(low, _sampler.ground_y(w.x, w.z))
				var sea_y := _sampler.mean_road_y() + sea_level_offset
				model.position.y = maxf(low, sea_y) - 4.0 + dy
			model.rotation.y = rng.randf_range(0.0, TAU)
			if fp_model != null:
				model.rotation.y = fp_yaw
			# ORIENTARE FIXA (optional, oct 2026, Transfagarasan): `"yaw_deg"` suprascrie
			# rotatia trasa la sorti (tragerea ramane, ca sirul rng al celorlalte inele
			# sa fie identic). Creasta (230 x 66 m) vazuta din capat citeste doua
			# varfuri, nu un perete: lungimea trebuie asezata paralel cu soseaua.
			if ring.has("yaw_deg"):
				model.rotation.y = deg_to_rad(float(ring["yaw_deg"]))
			# Scara creste cu inelul. La marimea nominala (25-60m) siluetele se
			# pierdeau sub linia cetii in loc sa se ridice pe cer — verificat in
			# vederea soferului. Sunt fundal pur, deci exagerarea nu costa nimic:
			# zero coliziune, sub 180 tris fiecare.
			var s: float = float(ring["scale"]) * rng.randf_range(0.85, 1.2)
			if fp_model != null:
				s = fp_scale
			model.scale = Vector3.ONE * s
			# SILUETELE DE ORIZONT NU ARUNCA UMBRA, si asta nu e o economie de
			# draw calls — e cauza platoului de luminanta de pe Cappadocia,
			# masurata in runda 22.
			#
			# Ce se intampla. Godot potriveste caseta ortografica a cascadei pe
			# felia de frustum, dar intervalul de ADANCIME al hartii de umbra
			# trebuie sa cuprinda toti casterii care pot arunca in ea. Scalate
			# 25-60x, siluetele astea ajung cutii de 345, 426 si 630 m (masurat
			# pe Erciyes, inelele Cappadociei), asezate la 190-290 m. Ele intind
			# intervalul de adancime al cascadei de cateva ori, iar precizia
			# ramasa pe obiectele din prim-plan se prabuseste: hornurile se
			# auto-umbresc pe toata fata dinspre soare.
			#
			# Cifrele, cu ambientul stins ca sa ramana doar directionala,
			# hornSoare11 la 24.9 m (fata luminata / fata umbrita):
			#   siluetele arunca umbra:  2.7 / 9.5   -> DELTA  -6.8
			#   siluetele NU arunca:   119.7 / 20.0  -> DELTA +99.7
			# Adica lumina directionala nu murise nicaieri intre normale si
			# pixel: era stinsa de harta de umbra a unui munte de fundal.
			# Explica de ce sase runde de contur (16-21) au fost invizibile si
			# de ce `sun_energy` 3.0 nu ardea fata insorita — era in umbra.
			#
			# De ce e sigur sa le stingem: sunt fundal pur, dincolo de ceata,
			# fara coliziune. Umbra unui munte de la 250 m nu cade niciodata in
			# cadru — dar harta ei costa toata pista. Se aplica pe TOATE
			# temele: aceleasi inele scalate exista pe desert, Baikal si
			# Stromboli, deci si acolo mananca aceeasi precizie.
			_fara_umbra_aruncata(model)
			# Clasa triplanara a temei: proiectia in spatiul lumii tine
			# straturile la scara reala si pe siluetele scalate 25-60x.
			# Era `apply_rock_material` fix, adica gresia rosiatica a canionului
			# si pe insulele de recif.
			#
			# Clasa GOALA = pastreaza atlasul modelului. Nu e un caz special
			# inventat: un varf alpin isi are benzile (padure/granit/zapada)
			# pictate in sloturi, iar o textura de roca intinsa peste ele le
			# sterge — pe captura, crestele ieseau portocalii ca dunele.
			# Remapare de slot pe siluetele de orizont (cheia `horizon_slot_remap`,
			# {slot_sursa: slot_tinta}). Atlasul modelului ramane (zapada, poalele
			# verzi), dar un slot care iese gresit sub soarele temei se muta pe altul,
			# fara material nou. Lipsa cheii = nimic schimbat pe celelalte teme.
			var horizon_remap: Dictionary = theme_flag("horizon_slot_remap", {})
			if not horizon_remap.is_empty():
				_remap_horizon_slots(model, horizon_remap)
			var horizon_class := String(theme_flag("horizon_class", "rock"))
			# `horizon_classes` (dictionar prefix -> clasa) are prioritate:
			# un model spart pe noduri (corp de granit + calota de zapada) isi
			# ia fiecare parte clasa ei, ca ansamblurile din decorul manual.
			var horizon_classes: Dictionary = theme_flag("horizon_classes", {})
			if not horizon_classes.is_empty():
				Palette.apply_class_materials(model, horizon_classes)
			elif horizon_class.is_empty():
				Palette.apply_world_material(model)
			else:
				Palette.apply_triplanar_class(model, horizon_class)
			placed += 1
	print("%s: %d/%d siluete de orizont (%d cu degajare relaxata)"
		% [track_name, placed, placed + missed, relaxed])
	if missed > 0:
		# Fara linia asta, un orizont pe jumatate gol arata ca o alegere de
		# design. E exact bug-ul pe care l-a avut versiunea anterioara.
		push_warning("%s: %d siluete de orizont n-au incaput (degajare fata de sosea)"
			% [track_name, missed])


## Grila de puncte (in XZ local) care acopera dreptunghiul de baza al unei
## siluete: 7 pe lungime x 3 pe adancime. Destul pentru un sir de turnuri, a
## carui amprenta e un dreptunghi lung; vezi ramura `horizon_footprint`.
func _footprint_grid(model: Node3D) -> PackedVector2Array:
	var box := AABB()
	var first := true
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		# Transformul fata de `model`: nodul nu e inca in arbore.
		var xf := Transform3D.IDENTITY
		var walk: Node = mi
		while walk != null and walk != model:
			xf = (walk as Node3D).transform * xf
			walk = walk.get_parent()
		var b := xf * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var pts := PackedVector2Array()
	for ix in 7:
		for iz in 3:
			pts.append(Vector2(
				box.position.x + box.size.x * float(ix) / 6.0,
				box.position.z + box.size.z * float(iz) / 2.0))
	return pts


func _footprint_world(pos: Vector3, p: Vector2, yaw: float, s: float) -> Vector3:
	var c := cos(yaw)
	var sn := sin(yaw)
	return Vector3(pos.x + (p.x * c + p.y * sn) * s, 0.0,
		pos.z + (-p.x * sn + p.y * c) * s)


## Toata amprenta e la cel putin `clear` m de sosea? Iese la primul punct prea
## aproape — cautarea pe raza testeaza zeci de candidati per slot.
func _footprint_clear(pos: Vector3, pts: PackedVector2Array, yaw: float,
		s: float, clear: float) -> bool:
	for p in pts:
		if _road_distance_xz(_footprint_world(pos, p, yaw, s)) < clear:
			return false
	return true


## Stinge aruncarea de umbra pe tot subarborele. Vezi motivul la apelul din
## _build_horizon: un caster imens si departat fura precizia hartii de umbra de
## la tot ce e in prim-plan.
## Muta vertecsii unei siluete de orizont de pe un slot de atlas pe altul. Mesh-ul
## se duplica (resursa din .glb e partajata si tinuta in cache), ca in
## `WorldProp._remap_model_slots`.
func _remap_horizon_slots(root: Node, remap: Dictionary) -> void:
	for n in Palette._walk(root):
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null:
			mi.mesh = WorldProp._mesh_with_slots_moved(mi.mesh, remap)


func _fara_umbra_aruncata(n: Node) -> void:
	var mi := n as MeshInstance3D
	if mi != null:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_fara_umbra_aruncata(c)


## Distanta pe orizontala pana la cel mai apropiat punct de sosea.
## Fata de SOSEA, nu fata de centroid: pista nu e rotunda, iar o mesa de 200 m
## latime aterizata pe drum ar fi o surpriza neplacuta.
func _road_distance_xz(pos: Vector3) -> float:
	var nearest := 1e12
	for i in range(0, baked.size(), 4):
		var dx := baked[i].x - pos.x
		var dz := baked[i].z - pos.z
		nearest = minf(nearest, dx * dx + dz * dz)
	return sqrt(nearest)


## Fara butte.glb (sau pe forest): dealurile rotunde de dinainte.
func _build_horizon_fallback(centroid: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + 1
	var placed := 0
	var attempts := 0
	while placed < 12 and attempts < 80:
		attempts += 1
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(60.0, 140.0)
		var dist := rng.randf_range(240.0, 480.0)
		var pos := centroid + Vector3(cos(angle), 0, sin(angle)) * dist
		var nearest := 1e12
		for i in range(0, baked.size(), 4):
			var dx := baked[i].x - pos.x
			var dz := baked[i].z - pos.z
			nearest = minf(nearest, dx * dx + dz * dz)
		if sqrt(nearest) < radius + 60.0:
			continue
		placed += 1
		var hill := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = radius
		sphere.height = radius * 0.5
		# Implicit SphereMesh e 64x32 = 4224 triunghiuri. Pentru o movila vazuta
		# de la 240m+ e absurd. La distanta aia silueta e tot ce se vede.
		sphere.radial_segments = 12
		sphere.rings = 5
		hill.mesh = sphere
		hill.position = Vector3(pos.x, _sampler.ground_y(pos.x, pos.z) - 6.0, pos.z)
		# nuanta in 4 trepte, nu continua: dealurile de fundal impart 4 materiale
		var tint := float(rng.randi_range(0, 3)) / 3.0 * 0.15
		hill.material_override = _flat_material(theme_hill_color.lightened(tint))
		# Nici movilele de fundal nu arunca umbra, din acelasi motiv ca
		# siluetele de la _build_horizon: raza 60-140 m la 240-480 m distanta
		# intinde intervalul de adancime al cascadei si fura precizia din
		# prim-plan. Vezi nota lunga de acolo (runda 22).
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hill)


## Instantiaza un GLB si pastreaza un singur nod, anuland offsetul lui din fisier.
##
## `remove_child` INAINTE de `queue_free`, nu doar `queue_free`: eliberarea e
## amanata pana la sfarsitul cadrului, deci cine masoara containerul imediat
## (Track.model_aabb, _first_mesh) vede si variantele care tocmai au fost
## "sterse". Stalpii de marcaj au iesit toti cu aceeasi coliziune din cauza
## asta — inaltimea variantei drepte si latimea celei inclinate, amestecate.
func _extract_glb_node(scene: PackedScene, node_name: String) -> Node3D:
	var container := scene.instantiate() as Node3D
	var kept: Node3D = null
	for child in container.get_children():
		if child.name == node_name:
			kept = child
		else:
			container.remove_child(child)
			child.queue_free()
	if kept == null:
		container.queue_free()
		return null
	container.position = -kept.position
	return container


## Ca `_extract_glb_node`, dar pastreaza TOATE nodurile al caror nume incepe cu
## prefixul — un obiect spart pe clase de material (#130) e mai multe noduri
## care formeaza un ansamblu ("Portal_Rock", "Portal_Wood", "Portal_Trim").
##
## Spre deosebire de varianta pe un singur nod, containerul NU se recentreaza:
## piesele unui ansamblu isi impart originea, si mutarea ei dupa prima piesa
## gasita le-ar deplasa pe toate celelalte.
func _extract_glb_group(scene: PackedScene, prefix: String) -> Node3D:
	var container := scene.instantiate() as Node3D
	var kept := 0
	for child in container.get_children():
		if String(child.name).begins_with(prefix):
			kept += 1
		else:
			container.remove_child(child)
			child.queue_free()
	if kept == 0:
		container.queue_free()
		return null
	return container


## AABB-ul combinat al tuturor mesh-urilor dintr-un subarbore, in spatiul
## modelului. Baza pentru coliziunile de landmark si pentru scalarea portii de
## start: cotele se masoara, nu se scriu de mana.
##
## De ce nu ajunge primul mesh, cum face track_decor._first_mesh(): jumatate din
## GLB-urile din pipeline au mai multe noduri (moara are 2, arcada de stanca va
## avea 4), iar un singur nod da o cutie prea mica in tacere. Transformul local
## conteaza — palele morii au pivot propriu.
## `skip` taie un subarbore din masuratoare. Necesar fiindca ierarhia unui GLB
## nu e mereu plata: la toy_excavator, `arm` e COPIL al lui `body`, deci
## masurand `body` iese o cutie de 10 m care ar bloca soseaua permanent.
static func model_aabb(root: Node3D, skip: Node = null) -> AABB:
	var boxes: Array[AABB] = []
	_collect_aabbs(root, Transform3D.IDENTITY, boxes, skip)
	if boxes.is_empty():
		return AABB()
	var out: AABB = boxes[0]
	for i in range(1, boxes.size()):
		out = out.merge(boxes[i])
	return out


static func _collect_aabbs(node: Node, xform: Transform3D,
		out: Array[AABB], skip: Node = null) -> void:
	if node == skip:
		return
	var local := xform
	var spatial := node as Node3D
	if spatial != null:
		local = xform * spatial.transform
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		out.append(local * mi.mesh.get_aabb())
	for c in node.get_children():
		_collect_aabbs(c, local, out, skip)


func _centroid() -> Vector3:
	var sum := Vector3.ZERO
	for p in baked:
		sum += p
	return sum / float(baked.size())

## Terenul: NU un plan infinit de biliard, ci o panza cu valuri blande,
## APLATIZATA in coridorul pistei (fizica ramane plata acolo unde se
## conduce; relieful e scenografie). Variatie de culoare per varf — adanc
## = mai inchis — fara nicio textura.
## Cat de mare e panza de teren, in metri.
##
## Era 760 fix, ceea ce mergea cat timp cea mai lunga pista avea 1175 m si
## incapea comod. Okinawa are ~1800 m si o anvergura de peste 600 m: la 760,
## marginea grilei ar fi cazut in interiorul zonei de blend a terenului
## (GROUND_FLAT_RADIUS 45 + GROUND_BLEND_LEN 70 = 115 m dincolo de asfalt), deci
## pista s-ar fi terminat cu o faleza verticala in loc de tarm.
##
## Plafonul de jos e chiar 760: asa pistele existente primesc exact panza pe
## care o aveau, iar masuratorile lor raman comparabile. Cel de sus tine
## numarul de triunghiuri in frau — pasul de celula ramane constant, deci o
## panza de doua ori mai lata costa de patru ori mai mult.
const TERRAIN_MIN_SIZE: float = 760.0
const TERRAIN_MAX_SIZE: float = 1400.0
## Pasul grilei de teren, in metri. Constant indiferent de intindere.
## 48 -> 96 de celule (august 2026, upgrade-ul grafic): la ~7.9 m/celula,
## dunele mici din sampler (_detail_dunes, ~11 m lungime de unda) devin forme
## cu lumina proprie — la 15.8 m erau sub rezolutia grilei si dispareau.
## Costul: teren ~4.6k -> ~18.5k tris si trimesh de coliziune 4x, ambele
## acoperite (garda la 300k; Jolt duce trimesh static de ordinul asta lejer).
const TERRAIN_CELL: float = 760.0 / 96.0

## Metri ADAUGATI la latura panzei de teren, peste caseta traseului.
##
## Caseta traseului plus marja de racord da o panza care se termina la ~100 m
## de cel mai departat tronson. O vale cu mal opus (rapa de 110 m + un masiv
## dincolo de ea) nu incape: pe Cappadocia, POI C, malul opus cadea peste
## marginea lumii (raycast la +140 m lateral lovea podeaua de -70 m, nu teren)
## si singurul "mal" era o panza de faleza. Costul e in celule (pasul ramane
## TERRAIN_CELL): +200 m pe 760 inseamna ~1.6x triunghiuri de teren.
@export var terrain_pad_m: float = 0.0

func _world_extent() -> float:
	if baked.is_empty():
		return TERRAIN_MIN_SIZE + terrain_pad_m
	var lo := baked[0]
	var hi := baked[0]
	for p in baked:
		lo = lo.min(p)
		hi = hi.max(p)
	var span := maxf(hi.x - lo.x, hi.z - lo.z)
	var margin := 2.0 * (TrackSideSampler.GROUND_FLAT_RADIUS
		+ TrackSideSampler.GROUND_BLEND_LEN)
	return clampf(span + margin + terrain_pad_m, TERRAIN_MIN_SIZE, TERRAIN_MAX_SIZE)


## CENTRUL panzei de teren: mijlocul CASETEI traseului, nu media punctelor.
##
## Diferenta a costat "gaura in lume" de pe Cappadocia (primul tur condus de
## om, 2 sep 2026). Panza e un PATRAT dimensionat pe anvergura maxima plus
## marja — si marja e proiectata simetric: 115 m de fiecare parte, exact zona
## de racord a terenului (GROUND_FLAT_RADIUS 45 + GROUND_BLEND_LEN 70), ca
## pista sa se termine in tarm si nu in faleza taiata. Comentariul de la
## [constant TERRAIN_MIN_SIZE] spune fix asta.
##
## Dar originea se lua din [method _centroid], adica din MEDIA punctelor de pe
## traseu. Media nu e mijlocul casetei decat pe un traseu cu punctele
## distribuite uniform: unde bucla are un capat dens si unul rar, media aluneca
## spre partea deasa si patratul iese descentrat. Masurat pe Track13: deriva
## -40.8 m pe x, deci din cei 115 m de marja ramaneau 155.8 m la vest (irositi)
## si 74.2 m la est. Iar estul e chiar cornisa de la fractia 0.33-0.37, unde
## drumul sta pe creasta si privirea cade IN vale — acolo cei 74 m nu ajung, si
## in cadru se vedea marginea panzei ca o scara de muchii taiate cu cer dincolo
## (sonda: nicio raza nu mai gasea mesh dincolo de ~75 m lateral).
##
## Corectia nu costa niciun triunghi: aceeasi panza, doar asezata pe mijloc.
## [method _centroid] ramane neatins — il folosesc orizontul, cerul si apa,
## unde media chiar e ce trebuie.
func _terrain_center() -> Vector3:
	if baked.is_empty():
		return _centroid()
	# DOAR pe temele care au cerut-o, si asta e o decizie de risc, nu de gust.
	#
	# Corectia e generala si corecta pe hartie — pe Track01 deriva era +37.3 m,
	# pe Track09 +43.1 m, si pe amandoua centrarea le aduce la 115 m simetrici.
	# Dar mutarea panzei schimba cu cativa centimetri cotele terenului sub TOT
	# decorul asezat de mana, iar prop-urile astea au fost puse pe suprafata de
	# ACUM. Masurat cu ProbePlutire, in A/B determinist (aceeasi rulare de trei
	# ori, cifre identice): Track01 33 -> 35 plutitori, Track09 137 -> 145.
	# Cifrele de baza (33 si 137) sunt dinainte si n-au legatura cu treaba asta;
	# ce adaug eu sunt 2 si 8.
	#
	# Pe Cappadocia castigul e o gaura in lume reparata; pe celelalte n-ar
	# repara nimic vizibil si ar strica zece asezari. Cand le vine randul, se
	# scoate conditia si se reaseaza decorul in aceeasi trecere.
	if theme_decor != "cappadocia":
		return _centroid()
	var lo := baked[0]
	var hi := baked[0]
	for p in baked:
		lo = lo.min(p)
		hi = hi.max(p)
	return Vector3((lo.x + hi.x) * 0.5, 0.0, (lo.z + hi.z) * 0.5)


## Cat de sus fata de nivelul marii tine plaja, si pe cati metri se pierde in
## vegetatie. Vezi "inland_tint" din themes().
const BEACH_SAND_TOP: float = 1.4
const BEACH_FADE: float = 3.5
## Culoarea peticelor de pamant din camp (#206): pamant batut, cald, intre
## verdele campului si ocrul drumului — acelasi sol, alta uzura. Se aplica
## prin lerp in vertex color, doar unde greutatea de iarba e mare.
const TERRAIN_DIRT_COLOR: Color = Color(0.56, 0.47, 0.32)


## Coace grila de inaltimi (o data per rebuild). O cer si umerii, care se
## construiesc INAINTEA terenului si trebuie sa se termine pe el.
func _terrain_grid() -> void:
	if _terr_cells > 0:
		return
	# 1500m si 56 de celule insemnau ~6200 de triunghiuri intinse pe o suprafata
	# din care jumatate nu se vede niciodata: ceata inghite totul la 250m, iar
	# siluetele de la orizont acopera fundalul. La 900m/36 raman ~2600, si nimeni
	# nu observa diferenta din masina.
	# Grila s-a indesit de la 36 la 48 de celule odata cu terenul care urmareste
	# soseaua: pasul de 25 m lasa o cusatura de pana la 3 m la marginea drumului
	# pe pantele de 12%. La 15.8 m cusatura scade sub 1 m, si asta se vede.
	var size := _world_extent()
	_terr_cells = int(round(size / TERRAIN_CELL))
	_terr_step = size / float(_terr_cells)
	_terr_origin = _terrain_center() - Vector3(size * 0.5, 0, size * 0.5)
	_terr_heights = PackedFloat32Array()
	_terr_heights.resize((_terr_cells + 1) * (_terr_cells + 1))
	for gz in _terr_cells + 1:
		for gx in _terr_cells + 1:
			# Toata matematica de inaltime traieste in sampler acum — aici doar
			# o citim. Asa terenul, falezele, decorul si landmark-urile nu pot
			# diverge: e literalmente aceeasi functie.
			_terr_heights[gz * (_terr_cells + 1) + gx] = _sampler.ground_y(
				_terr_origin.x + float(gx) * _terr_step,
				_terr_origin.z + float(gz) * _terr_step)
	_terrain_fine_mark()


## Cota SUPRAFETEI de teren — nu a campului din sampler, ci a triunghiului care
## se randeaza si de care se lovesc rotile.
##
## Diferenta nu e o subtilitate: intre noduri, grila e o coarda dreapta. Pe o
## creasta, coarda taie pe dedesubt, iar campul spune "nisipul e la 30 cm sub
## asfalt" in timp ce triunghiul real e la 1.1 m dedesubt (masurat pe Dunele,
## fractia 0.31). Orice racord care se aliniaza la CAMP rateaza tocmai acolo
## unde treapta e cea mai mare.
##
## Interpolarea urmeaza exact taietura celulei din _build_terrain: diagonala
## merge de la (gx+1, gz) la (gx, gz+1), deci u + v = 1 separa cele doua
## triunghiuri.
func _terrain_mesh_y(x: float, z: float) -> float:
	_terrain_grid()
	var last := float(_terr_cells) - 0.0001
	var fx := clampf((x - _terr_origin.x) / _terr_step, 0.0, last)
	var fz := clampf((z - _terr_origin.z) / _terr_step, 0.0, last)
	var gx := int(fx)
	var gz := int(fz)
	if not _fine_row.is_empty() and (_fine_row[gz] == 1 or _fine_col[gx] == 1):
		return _fine_mesh_y(x, z, gx, gz)
	var u := fx - float(gx)
	var v := fz - float(gz)
	var row := _terr_cells + 1
	var h00 := _terr_heights[gz * row + gx]
	var h10 := _terr_heights[gz * row + gx + 1]
	var h01 := _terr_heights[(gz + 1) * row + gx]
	var h11 := _terr_heights[(gz + 1) * row + gx + 1]
	if u + v <= 1.0:
		return h00 + u * (h10 - h00) + v * (h01 - h00)
	return h11 + (1.0 - u) * (h01 - h11) + (1.0 - v) * (h10 - h11)


## Cate sub-intervale are un rand / o coloana FINA a grilei de teren (vezi
## [member custom_bench_patches]). 16 => 0.495 m: fata cade pe UN sub-interval, deci rulajul
## ei e fix si unghiul depinde doar de inaltime. La 8 (0.99 m) o fata de 9 m iesea la 84 de
## grade, dar treptele de 3.5-4.5 m ale gradonilor Carrara (doua trepte pe banc, POI B) doar la
## 74-77 — criticul orb le citea "taluz culcat pe spate". La 16: 82-86 de grade. Costul e doar
## pe randurile/coloanele fine (Carrara: teren 59 670 -> ~90 000 de triunghiuri).
const BENCH_FINE_DIV: int = 16
## De la ce inclinare (grade) un triunghi fin primeste normala lui proprie (fata plana,
## neneteda cu vecinii) si tenta de panta calculata pe triunghi.
const BENCH_FLAT_SHADE_DEG: float = 55.0
## 1 pe randurile / coloanele grilei care contin o margine DURA de platou de banc.
## Goale pe pistele fara platouri: atunci toate cele trei cai de mai jos sunt cele de
## dinainte, la bit.
var _fine_row: PackedByteArray = PackedByteArray()
var _fine_col: PackedByteArray = PackedByteArray()
var _fine_y_cache: Dictionary = {}


## Marcheaza randurile si coloanele care contin o margine dura. O treapta cade intre doua
## sub-noduri ale UNUI singur rand (cel care contine marginea).
func _terrain_fine_mark() -> void:
	_fine_row = PackedByteArray()
	_fine_col = PackedByteArray()
	_fine_y_cache.clear()
	if _sampler == null or _sampler.bench_patches.is_empty():
		return
	var edges := _sampler.bench_hard_edges()
	_fine_row.resize(_terr_cells)
	_fine_col.resize(_terr_cells)
	var any := false
	for ze: float in edges["z"]:
		var fz := (ze - _terr_origin.z) / _terr_step
		var r := int(floor(fz))
		# marginea cade in randul `r`; doar daca nimereste chiar pe un nod (sub 1 cm) treapta e
		# intre ultimul sub-nod al randului dinainte si nod, deci se marcheaza si vecinul
		for rr in ([r - 1, r] if (fz - float(r)) * _terr_step < 0.01 else [r]):
			if rr >= 0 and rr < _terr_cells:
				_fine_row[rr] = 1
				any = true
	for xe: float in edges["x"]:
		var fx := (xe - _terr_origin.x) / _terr_step
		var c := int(floor(fx))
		for cc in ([c - 1, c] if (fx - float(c)) * _terr_step < 0.01 else [c]):
			if cc >= 0 and cc < _terr_cells:
				_fine_col[cc] = 1
				any = true
	if not any:
		_fine_row = PackedByteArray()
		_fine_col = PackedByteArray()


## Cota unui sub-nod al celulei (gx, gz): `ax` / `az` = indicele absolut pe grila FINA
## (K sub-intervale pe celula, indiferent daca celula e fina pe acea axa). Nodurile care
## coincid cu grila de baza citesc grila, restul campul.
@warning_ignore("integer_division")
func _fine_node_y(ax: int, az: int) -> float:
	var k := BENCH_FINE_DIV
	if ax % k == 0 and az % k == 0:
		return _terr_heights[(az / k) * (_terr_cells + 1) + (ax / k)]
	var key := Vector2i(ax, az)
	var hit: Variant = _fine_y_cache.get(key)
	if hit != null:
		return hit
	var h := _sampler.ground_y(
		_terr_origin.x + float(ax) * _terr_step / float(k),
		_terr_origin.z + float(az) * _terr_step / float(k))
	_fine_y_cache[key] = h
	return h


## Cota SUPRAFETEI intr-o celula fina — aceeasi interpolare pe triunghiuri ca
## [method _terrain_mesh_y], dar pe sub-celula care contine punctul.
@warning_ignore("integer_division")
func _fine_mesh_y(x: float, z: float, gx: int, gz: int) -> float:
	var k := BENCH_FINE_DIV
	var kx := k if _fine_col[gx] == 1 else 1
	var kz := k if _fine_row[gz] == 1 else 1
	var fx := clampf((x - _terr_origin.x) / _terr_step - float(gx), 0.0, 0.99999) * float(kx)
	var fz := clampf((z - _terr_origin.z) / _terr_step - float(gz), 0.0, 0.99999) * float(kz)
	var sx := int(fx)
	var sz := int(fz)
	var u := fx - float(sx)
	var v := fz - float(sz)
	# indice absolut pe grila fina: un pas de sub-celula = k / kx sub-noduri fine
	var dx := k / kx
	var dz := k / kz
	var bx := gx * k + sx * dx
	var bz := gz * k + sz * dz
	var h00 := _fine_node_y(bx, bz)
	var h10 := _fine_node_y(bx + dx, bz)
	var h01 := _fine_node_y(bx, bz + dz)
	var h11 := _fine_node_y(bx + dx, bz + dz)
	if u + v <= 1.0:
		return h00 + u * (h10 - h00) + v * (h01 - h00)
	return h11 + (1.0 - u) * (h01 - h11) + (1.0 - v) * (h10 - h11)


## Sferturile fine ale celulei (gx, gz), in formatul consumat de `_build_terrain`:
## [colturi (4 Vector3), indicii de nod cel mai apropiat pentru greutatile pe varf, true].
@warning_ignore("integer_division")
func _terrain_fine_quads(gx: int, gz: int) -> Array:
	var k := BENCH_FINE_DIV
	var kx := k if _fine_col[gx] == 1 else 1
	var kz := k if _fine_row[gz] == 1 else 1
	var dx := k / kx
	var dz := k / kz
	var cells := _terr_cells
	var out: Array = []
	for sz in kz:
		for sx in kx:
			var bx := gx * k + sx * dx
			var bz := gz * k + sz * dz
			var corners: Array = []
			var gis: Array = []
			for c in 4:
				var ax := bx + (dx if (c & 1) == 1 else 0)
				var az := bz + (dz if (c & 2) == 2 else 0)
				corners.append(Vector3(
					_terr_origin.x + float(ax) * _terr_step / float(k),
					_fine_node_y(ax, az),
					_terr_origin.z + float(az) * _terr_step / float(k)))
				gis.append(clampi(int(round(float(az) / float(k))), 0, cells) * (cells + 1)
					+ clampi(int(round(float(ax) / float(k))), 0, cells))
			out.append([corners, gis, true])
	return out


## Inclinarea (grade fata de orizontala) a triunghiului abc.
func _tri_slope_deg(a: Vector3, b: Vector3, c: Vector3) -> float:
	var n := (b - a).cross(c - a)
	var l := n.length()
	if l <= 0.0:
		return 0.0
	return rad_to_deg(acos(clampf(absf(n.y) / l, 0.0, 1.0)))


## SOLUL PE ZONE DE TUR: greutate + tenta per varf de grila, din cheia de tema
## `ground_zones` (Array de Dictionary: `from`/`to` = fereastra de tur, `tint`
## = culoarea de varf, `max_m` = pana la ce distanta de soseaua din fereastra
## ajunge, `fade_m` = pe cati metri se stinge spre exterior).
##
## De ce (Jodhpur, valul 1 al gauntlet-ului): trei critici orbi, pe fantana, pe
## porti si pe strada, au numit independent ACELASI defect pe care decorul nu-l
## poate repara — solul iese nisip gri-bej plat peste tot. In groapa fantanii
## trebuie gresie roz, pe stanca fortului riolit. Mecanismele existente cad
## toate pe alta axa: `scarp_tint` pe PANTA (podeaua gropii e plata),
## `strata_*`/`rock_band` pe COTA (fantana e SUB sosea, fortul PESTE ea — nicio
## linie de nivel nu le desparte de oras), crusta lagunei pe un contur de apa.
## Aici axa e LOCUL pe tur, masurat ca distanta pana la soseaua din fereastra.
##
## O zona fara `own` nu intreaba ce tronson e mai aproape: fantana e un ac de
## par cu doua brate la 22 m, iar groapa dintre ele e a amandurora.
##
## Intoarce [] pe temele fara cheie (zero cost, zero diferenta), altfel
## [PackedFloat32Array greutati, PackedColorArray tente] pe (cells+1)^2 varfuri.
func _ground_zone_field(cells: int, step: float, origin: Vector3) -> Array:
	var zones: Variant = theme_flag("ground_zones", null)
	if zones == null or (zones as Array).is_empty() or baked.is_empty():
		return []
	var n := baked.size()
	var total := maxf(_dists[n], 0.001)
	var row := cells + 1
	var w := PackedFloat32Array()
	w.resize(row * row)
	w.fill(0.0)
	var tints := PackedColorArray()
	tints.resize(row * row)
	tints.fill(Color.WHITE)
	for zd: Dictionary in zones:
		var f0 := float(zd.get("from", 0.0))
		var f1 := float(zd.get("to", 0.0))
		var reach := float(zd.get("max_m", 30.0))
		var fade := maxf(float(zd.get("fade_m", 10.0)), 0.001)
		var tint: Color = zd.get("tint", Color.WHITE)
		# `under_road_m` (optional, Kyoto POI C): zona prinde doar solul aflat cu
		# cel putin atatia metri SUB soseaua cea mai apropiata din fereastra
		# (fundul si pantele unei rape), cu o trecere de 3 m; platoul de la cota
		# drumului ramane pe solul temei. Fara cheie: comportamentul vechi.
		var under := float(zd.get("under_road_m", -1.0))
		var pys := PackedFloat32Array()
		# Punctele de sosea din fereastra, din 2 in 2 (bake ~1-2 m: eroarea de
		# distanta ramane sub un metru, fata de un fade de zeci).
		var pts := PackedVector2Array()
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for i in range(0, n, 2):
			if TrackSideSampler._ring_window(_dists[i] / total, f0, f1, 0.0001) <= 0.0:
				continue
			var p := Vector2(baked[i].x, baked[i].z)
			pts.append(p)
			pys.append(baked[i].y)
			lo = lo.min(p)
			hi = hi.max(p)
		if pts.is_empty():
			continue
		lo -= Vector2.ONE * reach
		hi += Vector2.ONE * reach
		var gx0 := clampi(int(floor((lo.x - origin.x) / step)), 0, cells)
		var gx1 := clampi(int(ceil((hi.x - origin.x) / step)), 0, cells)
		var gz0 := clampi(int(floor((lo.y - origin.z) / step)), 0, cells)
		var gz1 := clampi(int(ceil((hi.y - origin.z) / step)), 0, cells)
		var reach2 := reach * reach
		for gz in range(gz0, gz1 + 1):
			for gx in range(gx0, gx1 + 1):
				var q := Vector2(origin.x + float(gx) * step, origin.z + float(gz) * step)
				var best := INF
				var best_y := 0.0
				for pi in pts.size():
					var dq := q.distance_squared_to(pts[pi])
					if dq < best:
						best = dq
						best_y = pys[pi]
				if best > reach2:
					continue
				var zw := 1.0 - smoothstep(reach - fade, reach, sqrt(best))
				var gi := gz * row + gx
				if under >= 0.0 and gi < _terr_heights.size():
					var below := best_y - _terr_heights[gi]
					zw *= smoothstep(under, under + 3.0, below)
					if zw <= 0.0:
						continue
				if zw > w[gi]:
					# Doua zone care se ating: castiga cea mai prezenta, cu
					# tenta amestecata, ca granita sa nu sara intre doua culori.
					tints[gi] = tint if w[gi] <= 0.0 \
						else tints[gi].lerp(tint, zw / (zw + w[gi]))
					w[gi] = zw
	return [w, tints]


func _build_terrain() -> void:
	_terrain_grid()
	var cells := _terr_cells
	var step := _terr_step
	var origin := _terr_origin
	var heights := _terr_heights
	# Pozitiile falezelor, pentru umbra coapta de la baza lor.
	var cliff_xz := _cliff_positions()
	# Discurile de contact ale decorului manual — vezi _prop_contact_discs.
	# Vegetatia de uscat: vezi "inland_tint" in themes(). Null pe pistele fara
	# tema de insula, deci restul lumii nu se schimba cu un pixel.
	var inland: Variant = theme_flag("inland_tint", null)
	var inland_mix := float(theme_flag("inland_strength", 0.0))
	# COVORUL DE SAVANA: greutate de IARBA constanta pe tot terenul, fara
	# poarta de cota. `inland_tint` nu poate face asta — el porneste de la
	# nivelul marii (BEACH_SAND_TOP / BEACH_FADE), iar Serengeti n-are mare,
	# deci pe pista asta ar iesi ori 0 peste tot, ori o linie de nivel prin
	# mijlocul campiei. Motivul pentru care cheia exista: masurat pe
	# A_r2_before.png vs A_r2_c1.png, scurtarea si luminarea FIRELOR n-a
	# miscat nimic (dark 0.355 -> 0.343) fiindca pixelii intunecati nu erau
	# fire, ci SOLUL — perechea de texturi de NISIP, cu petele ei macro, plus
	# umbrele prop-urilor peste ea. Referinta (ref_A.png) are un covor
	# continuu de pai pana la orizont, cu tufele verzi ca accente separate;
	# firele de iarba sunt detaliul de aproape, nu covorul. Deci schimbam
	# PODEAUA, nu tepii de pe ea. 0.0 pe orice alta tema = zero diferenta.
	# TENTA DE BAZA A TERENULUI, separata de `ground_tint` doar cand tema o cere
	# (cheia `terrain_ground_tint`). `ground_tint` mai coloreaza tufele de iarba,
	# praful si alte piese; terenul, in schimb, e singurul care ia soarele plin
	# peste o textura gri, deci singurul a carui nuanta DERIVEAZA cu culoarea
	# soarelui (Transfagarasan: soare #FFD9A8 trage #7D9A4E de la H 83 la H 59).
	# Tema compenseaza aici, fara sa atinga soarele (pe care sunt calibrate clasele
	# de piese). Null pe orice alta tema = exact `theme_ground_tint`, bit-identic.
	var terrain_base_tint: Color = theme_flag("terrain_ground_tint", theme_ground_tint)
	var savanna_w := float(theme_flag("savanna_grass_w", 0.0))
	var savanna_tint: Variant = theme_flag("savanna_grass_tint", null)
	# Zapada de creasta: null pe orice tema fara munte, deci restul pistelor
	# nu se schimba cu un pixel. Vezi "snow_line" in themes().
	var snow_tint: Variant = theme_flag("snow_tint", null)
	var snow_line := float(theme_flag("snow_line", 0.0))
	var snow_fade := maxf(float(theme_flag("snow_fade", 1.0)), 0.001)
	# Etajul de stanca, sub zapada. Vezi "rock_line" in themes().
	var rock_tint: Variant = theme_flag("rock_band_tint", null)
	var rock_line := float(theme_flag("rock_line", 0.0))
	var rock_fade := maxf(float(theme_flag("rock_fade", 1.0)), 0.001)
	# FATA DE STANCA PE PANTA (nu pe cota). `rock_band_tint` de mai sus pune
	# piatra peste o LINIE DE NIVEL — bun pe munte, inutil acolo unde golul e
	# SUB sosea: pe Machu Picchu rapele coboara de la drum in jos, deci nicio
	# cota nu le prinde. Aici greutatea vine din INCLINARE: fata care cade e
	# piatra, platoul de deasupra ramane iarba.
	#
	# De ce e nevoie (valul 2, 18 sep 2026): trei critici orbi, pe trei POI-uri,
	# in noua runde, au cerut acelasi lucru — "nu exista buza / gol / stanca, e
	# o panta verde continua". Masurat, caderea EXISTA pe C (-13 m la 4 m de
	# margine, unghi 56-77 grade din ochiul camerei), dar fata ei, versantul de
	# dincolo si fundalul aveau TOATE `ground_tint`, deci ochiul le unea intr-un
	# deal. Lipsea contrastul, nu geometria (docs/track_briefs/
	# machu_picchu_val2_constatare.md).
	#
	# Null pe orice tema fara cheie: restul pistelor nu se schimba cu un pixel.
	var scarp_tint: Variant = theme_flag("scarp_tint", null)
	## De la ce inclinare incepe piatra (grade) si pe cate grade se topeste.
	var scarp_deg := float(theme_flag("scarp_slope_deg", 38.0))
	var scarp_fade_deg := maxf(float(theme_flag("scarp_fade_deg", 12.0)), 0.001)
	# CRUSTA DE SODA din jurul lagunei (serengeti, POI G): banda masurata in
	# metri de la contur, nu pe cota. Null pe orice tema fara cheie, deci
	# restul pistelor nu se schimba cu un pixel. Vezi "lagoon_crust_tint".
	var crust_tint: Variant = theme_flag("lagoon_crust_tint", null)
	var crust_width := float(theme_flag("lagoon_crust_width", 40.0))
	var crust_fade := maxf(float(theme_flag("lagoon_crust_fade", 15.0)), 0.001)
	# GARDA DE COTA a crustei — gasita masurand (ProbeSerCrust), nu ceruta de
	# brief. `lagoon_signed_dist` e distanta PLANA (XZ) pana la conturul
	# lagunei: pe fundul plat al craterului asta e exact ce vrem, dar acelasi
	# calcul nu stie ca peretele craterului urca abrupt la doar cativa metri
	# XZ mai departe. Masurat pe bucket-ul "crust_w aproape 1.0": 151 din 410
	# vertecsi (37%) stateau la cota 6-42 m, adica pe PERETE, nu pe podea —
	# crusta alba se intindea peste versant ca o panza, contribuind vizibil la
	# raportul "valuri de relief fara granulatie" (arata drapat, nu asezat).
	# Fade pe inaltime FATA DE NIVELUL LACULUI (sea_y), cu aceeasi forma
	# trapez-cu-prag ca rock/snow de mai jos: sub +8 m crusta ramane intreaga,
	# intre +8 si +16 m se stinge, peste +16 m e zero — acopera podeaua reala
	# (masurata pana la ~9 m median in banda apropiata) fara sa urce pe versant.
	var crust_rise_start := 8.0
	var crust_rise_fade := 8.0
	var shore_tint: Variant = theme_flag("lagoon_shore_tint", null)
	var shore_in := float(theme_flag("lagoon_shore_in", 4.0))
	var shore_out := float(theme_flag("lagoon_shore_out", 5.0))
	# STRATUL DE JOS, oglinda lui rock_band: acela tinteaza PESTE o cota
	# (etaj de munte), asta SUB ea (masa de teren de sub nivelul soselei).
	# Null pe orice tema care nu-l cere, deci restul pistelor nu se schimba cu
	# un pixel. Valorile NU vin dintr-o tema, ci de pe nodul pistei
	# (custom_strata_* pe Track13), prin _theme_overrides din
	# track_from_path.gd — vezi motivul acolo.
	var strata_tint: Variant = theme_flag("strata_tint", null)
	var strata_line := float(theme_flag("strata_line", 0.0))
	var strata_fade := maxf(float(theme_flag("strata_fade", 1.0)), 0.001)
	# BENZILE ORIZONTALE ale Vaii Rosii (brief §1: "faleze in benzi
	# roz-crem-rosu"). Acelasi mecanism ca `strata_tint` de mai sus — greutate
	# din COTA, margine zdrentuita cu acelasi zgomot — dar cu mai multe
	# intervale in loc de o singura rampa: un `strata_tint` unic da un degrade
	# neted crem -> rosu pe 13 m de cota, adica o SPALARE, nu benzi.
	#
	# CE POATE SI CE NU POATE, masurat (5 sep, item 2b) — citeste inainte sa
	# muti cotele, fiindca doua treimi din intentia initiala sunt imposibile:
	#
	# 1. SCARPUL de sub drum (rapa 0, buza -> podea) NU poate purta benzi.
	#    Grila e TERRAIN_CELL = 7.917 m, si scarpul cade 15-33 m intr-o SINGURA
	#    celula: 141 de triunghiuri de teren cu spread median de 22.3 m de cota
	#    (max 34.9), deci intre buza si podea nu exista niciun rand de vertecsi
	#    care sa poarte o muchie. Gouraud intinde tenta pe toata fata — vezi
	#    memoria `benzi-vertex-color-bisect`. Nicio cota nu repara asta; ar
	#    trebui indesita grila (buget de triunghiuri) sau geometrie proprie.
	# 2. MALUL OPUS are randuri (12-14 pe 68 m de cota, unul la ~5 m), deci
	#    benzile chiar se aseaza pe vertecsi — VERIFICAT: la frac 0.27 cotele
	#    33-44 au trecut de la crem (0.94,0.88,0.77) la rosu (0.74,0.46,0.30).
	#    Numai ca in cadrele de pe cornisa malul e la 225-300 m de camera, iar
	#    ceata temei merge 90 -> 250 m: la frac 0.27 e 97% CEATA (masurat pe
	#    histograma de distanta, 1902 raze), la 0.31 52%. Deci acolo culoarea
	#    nu mai ajunge pe ecran — aceeasi clasa de eroare ca "muntele Erciyes e
	#    CER in joc" (handoff §5.1). Confirmat prin A/B: cu ceata impinsa la
	#    900 m, benzile se vad; cu ceata reala, deviatia de muchii orizontale pe
	#    masca de teren nu se misca (0.956 -> 0.952).
	#
	# Ce ramane si de ce merita: efectul REAL e pe terenul din prim-plan si
	# planul mijlociu, unde ceata inca nu inghite nimic — la frac 0.22
	# saturatia pe masca de teren urca 0.247 -> 0.308 (+25%), si acolo se vede
	# tuf cald in loc de crem spalat. E o TENTA pe cote, nu benzi citibile.
	#
	# Formatul: Array[Vector4] de (cota_de_jos, cota_de_sus, fade, rezervat)
	# + o paleta paralela de tente. Se aplica de jos in sus, ca stratigrafia
	# reala; ultimul scris castiga la suprapunere.
	var strata_bands: Variant = theme_flag("strata_bands", null)
	var strata_band_tints: Variant = theme_flag("strata_band_tints", null)
	var has_bands: bool = strata_bands != null and strata_band_tints != null \
		and (strata_bands as Array).size() > 0
	var sea_y := _sampler.mean_road_y() + sea_level_offset
	# Peticele de pamant din camp (#206): zgomot world-space, doar unde e
	# iarba. Referinta nu are un covor verde uniform — are pete de pamant
	# batut si iarba rarita, si tocmai lipsa lor facea campul nostru sa arate
	# a masa de biliard. Functia e de pozitie pura, deci weld-ul de la
	# st.index() ramane intact (acelasi colt => aceeasi culoare).
	var dirt_noise := FastNoiseLite.new()
	dirt_noise.seed = _world_seed() ^ 0xD127
	dirt_noise.frequency = 0.035 # perioada ~28 m: pete de 8-15 m, ca in referinta
	dirt_noise.fractal_octaves = 2
	# Petele de muschi din zonele de sol cu alfa < 1 (5-8 m, mai dese decat
	# petele de pamant).
	var moss_noise := FastNoiseLite.new()
	moss_noise.seed = _world_seed() ^ 0x3055
	moss_noise.frequency = 0.08
	moss_noise.fractal_octaves = 2
	# SOLUL PE ZONE DE TUR (cheia `ground_zones`). Vezi `_ground_zone_field`.
	# Null pe orice tema fara cheie: restul pistelor nu se schimba cu un pixel.
	var zone_field: Array = _ground_zone_field(cells, step, origin)
	var zone_w: PackedFloat32Array = zone_field[0] if not zone_field.is_empty() \
		else PackedFloat32Array()
	var zone_tints: PackedColorArray = zone_field[1] if not zone_field.is_empty() \
		else PackedColorArray()
	# Greutatea zonei intra si in COLOR.a (perechea a doua de texturi a
	# shader-ului) DOAR daca tema a dat perechii a doua o dala de roca.
	var zone_alt: bool = theme_flag("terrain_alt_class", null) != null
	var alt_all: bool = zone_alt and bool(theme_flag("terrain_alt_all", false))
	# FETELE DE GRADON pe marmura (cheia `terrain_face_marble`): pe triunghiurile abrupte (fata
	# unei trepte, vezi `custom_bench_patches`) greutatea perechii a doua se stinge, deci shaderul
	# citeste perechea PRIMA — pe Carrara dala de marmura (`terrain_sand_class`), nu pietrisul
	# de pe tot restul terenului. Fals pe orice alta tema = `alt_all` ramane cel de dinainte.
	var face_marble: bool = alt_all and bool(theme_flag("terrain_face_marble", false))
	# AO COPT pe fata unei trepte (cheia `face_ao`, 1.0 = fara): varful fetei ramane la tenta lui,
	# piciorul se intuneca pana la acest factor, deci fiecare fata are un gradient propriu si
	# treptele suprapuse se citesc ca benzi, nu ca un singur perete. Vertex color poate doar
	# INTUNECA (memoria `surfacetool-clamp-vertex-color`), de aceea gradientul coboara spre picior.
	var face_ao: float = float(theme_flag("face_ao", 1.0))
	# PAVAJUL PLATOURILOR DE BANC (cheia `paving` in elementul din `custom_bench_patches`, Angkor:
	# piata regala). Gol pe orice pista fara cheie = bucla de mai jos nu se intampla, bit-identic.
	var paving: Array = _paving_patches()
	# PETICE DE ZAPADA VECHE PE VERSANT (cheia `snow_patches`, Dictionary).
	# Trei critici orbi au numit aceeasi lipsa: in referinta zapada de iulie sta
	# in PETICE albe cu margini taiate, nu intr-o tenta. Tenta pe vertex nu poate:
	# vertex color se taie la [0,1] (doar INTUNECA, deci iese gri) si grila de
	# 7.9 m nu poarta o margine de 1 m. Aici vertexul poarta doar PERMISIUNEA
	# (CUSTOM0.r: 0 la marginea drumului, 1 de la `road_clear` m in sus); zgomotul
	# si marginea taiata se fac in shader, per pixel. Null pe orice tema fara
	# cheie: nici CUSTOM0, nici uniform setat, deci restul pistelor identic.
	var snow_cfg: Variant = theme_flag("snow_patches", null)
	var snow_elig := PackedFloat32Array()
	if snow_cfg != null:
		var road_clear: float = float((snow_cfg as Dictionary).get("road_clear", 8.0))
		var road_ramp: float = float((snow_cfg as Dictionary).get("road_ramp", 6.0))
		snow_elig.resize((cells + 1) * (cells + 1))
		# Distanta pana la axa, prin STAMPILARE: fiecare punct copt actualizeaza doar
		# varfurile din raza lui (O(puncte x 49)), nu toate varfurile x toate
		# punctele (clearance_at pe fiecare varf adaugase ~1 s la incarcare).
		var reach := half_width + road_clear + road_ramp
		var rc := int(ceil(reach / step)) + 1
		var dist_sq := PackedFloat32Array()
		dist_sq.resize((cells + 1) * (cells + 1))
		dist_sq.fill(INF)
		for bp: Vector3 in baked:
			var cx := int(round((bp.x - origin.x) / step))
			var cz := int(round((bp.z - origin.z) / step))
			for ez in range(maxi(cz - rc, 0), mini(cz + rc, cells) + 1):
				for ex in range(maxi(cx - rc, 0), mini(cx + rc, cells) + 1):
					var dx := origin.x + float(ex) * step - bp.x
					var dz := origin.z + float(ez) * step - bp.z
					var ei := ez * (cells + 1) + ex
					dist_sq[ei] = minf(dist_sq[ei], dx * dx + dz * dz)
		for ei in dist_sq.size():
			var edge_d: float = sqrt(dist_sq[ei]) - half_width
			snow_elig[ei] = clampf((edge_d - road_clear) / road_ramp + 1.0, 0.0, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if snow_cfg != null:
		st.set_custom_format(0, SurfaceTool.CUSTOM_R_FLOAT)
	for gz in cells:
		for gx in cells:
			var idx00 := gz * (cells + 1) + gx
			# ground_y include deja coborarea de 0.30 sub buza asfaltului.
			var corners := [
				Vector3(origin.x + float(gx) * step, heights[idx00],
					origin.z + float(gz) * step),
				Vector3(origin.x + float(gx + 1) * step, heights[idx00 + 1],
					origin.z + float(gz) * step),
				Vector3(origin.x + float(gx) * step,
					heights[idx00 + cells + 1],
					origin.z + float(gz + 1) * step),
				Vector3(origin.x + float(gx + 1) * step,
					heights[idx00 + cells + 2],
					origin.z + float(gz + 1) * step),
			]
			# Randurile/coloanele FINE (treptele de gradon, `custom_bench_patches`): celula e
			# subimpartita, deci fata unei trepte iese aproape verticala. Pe orice alta celula
			# lista are un singur sfert de celula, exact cel de dinainte.
			var quads: Array
			if not _fine_row.is_empty() and (_fine_row[gz] == 1 or _fine_col[gx] == 1):
				quads = _terrain_fine_quads(gx, gz)
			else:
				quads = [[corners, [idx00, idx00 + 1, idx00 + cells + 1, idx00 + cells + 2], false]]
			for quad: Array in quads:
				corners = quad[0]
				var gis: Array = quad[1]
				var fine_quad: bool = quad[2]
				# INCLINAREA, pentru fata de stanca. Se ia PER VERTEX, din campul
				# de inaltimi cu diferente centrale — nu per celula: o valoare pe
				# celula face ca fiecare celula sa primeasca o singura tenta, si
				# muchia dintre doua celule sare. Rezultatul, vazut pe captura, e o
				# tabla de sah de PATRATE pe versantul departat. Per vertex,
				# valorile se interpoleaza pe triunghi si marginea iese continua.
				var slope_at := func(cx: int, cz: int) -> float:
					var i0: int = cz * (cells + 1) + cx
					var hL: float = heights[i0 - (1 if cx > 0 else 0)]
					var hR: float = heights[i0 + (1 if cx < cells else 0)]
					var hD: float = heights[i0 - ((cells + 1) if cz > 0 else 0)]
					var hU: float = heights[i0 + ((cells + 1) if cz < cells else 0)]
					var sx: float = (hR - hL) / (step * (2.0 if cx > 0 and cx < cells else 1.0))
					var sz: float = (hU - hD) / (step * (2.0 if cz > 0 and cz < cells else 1.0))
					return rad_to_deg(atan2(sqrt(sx * sx + sz * sz), 1.0))
				var slope_deg := [0.0, 0.0, 0.0, 0.0]
				if scarp_tint != null and not fine_quad:
					slope_deg[0] = slope_at.call(gx, gz)
					slope_deg[1] = slope_at.call(gx + 1, gz)
					slope_deg[2] = slope_at.call(gx, gz + 1)
					slope_deg[3] = slope_at.call(gx + 1, gz + 1)
				for tri in [[0, 1, 2], [1, 3, 2]]:
					# Pe un sfert FIN, inclinarea si umbrirea se iau pe TRIUNGHI: fata unui
					# gradon (aproape verticala) are tenta de stanca si normala ei proprie
					# (smooth group -1), iar triunghiurile plate de langa ea raman netede si
					# fara tenta de panta — varfurile comune ar fi trasat un gradient pe toata
					# fasia plata de 7.9 m de sub fata.
					var tri_slope := -1.0
					var tri_y0 := 0.0
					var tri_y1 := 0.0
					if fine_quad:
						tri_slope = _tri_slope_deg(corners[tri[0]], corners[tri[1]], corners[tri[2]])
						st.set_smooth_group(-1 if tri_slope >= BENCH_FLAT_SHADE_DEG else 0)
						tri_y0 = minf(minf(corners[tri[0]].y, corners[tri[1]].y), corners[tri[2]].y)
						tri_y1 = maxf(maxf(corners[tri[0]].y, corners[tri[1]].y), corners[tri[2]].y)
					for corner_idx: int in tri:
						var v: Vector3 = corners[corner_idx]
						var cell_slope_deg: float = slope_deg[corner_idx] if tri_slope < 0.0 else tri_slope
						# Nuanta dupa inaltimea RELATIVA la media pistei, nu absoluta.
						# Absoluta functiona doar cat timp terenul statea in jurul lui
						# zero; acum, cu terenul care urca la 19 m, ar fi spalat tot
						# varful pistei in alb.
						var rel := v.y - _sampler.mean_road_y()
						var shade := clampf(1.0 + rel * 0.012, 0.86, 1.10)
						shade *= _cliff_shadow(v, cliff_xz)
						var tint := terrain_base_tint
						# Greutatea de iarba (0 = plaja/nisip, 1 = camp), plecata
						# spre shader prin COLOR.a: acolo alege intre perechea de
						# texturi de nisip si cea de iarba (#206).
						var grass_w := 0.0
						var face_w := 0.0
						# Covorul de savana (vezi savanna_grass_w mai sus): se
						# aplica INAINTE de inland, ca o tema care ar avea si mare
						# si savana sa poata suprascrie pe fasia de plaja.
						if savanna_w > 0.0:
							grass_w = savanna_w
							if savanna_tint != null:
								tint = tint.lerp(savanna_tint as Color, savanna_w)
						if inland != null:
							# Banda de trecere e larga (3.5 m de cota) tocmai ca sa
							# nu se vada o linie de nivel: dunele o strambă singure,
							# iar marginea iese neregulata, ca o plaja.
							var t := clampf((v.y - sea_y - BEACH_SAND_TOP)
								/ BEACH_FADE, 0.0, 1.0)
							grass_w = t * inland_mix
							tint = tint.lerp(inland as Color, grass_w)
							# Peticele de pamant, doar pe iarba: tenta coboara spre
							# pamant batut si greutatea spre nisip, ca in petic sa
							# se vada granulatia de sol, nu firele de iarba.
							var patch := smoothstep(0.55, 0.75,
								dirt_noise.get_noise_2d(v.x, v.z) * 0.5 + 0.5) \
								* grass_w
							if patch > 0.0:
								tint = tint.lerp(TERRAIN_DIRT_COLOR, patch * 0.65)
								grass_w *= 1.0 - patch * 0.75
						# ZAPADA DE CREASTA, oglinda plajei de mai sus: acolo
						# materialul se schimba SUB o cota, aici PESTE ea. Cota e
						# absoluta (nu relativa la media pistei) fiindca linia
						# zapezii e o proprietate a MUNTELUI, nu a traseului: daca
						# maine soseaua urca cu 10 m, zapada nu trebuie sa urce cu
						# ea. Vezi "snow_line" din themes().
						#
						# Greutatea de iarba se stinge odata cu albul: pe piatra
						# inghetata nu creste iarba, iar fara asta shader-ul ar
						# amesteca textura de pajiste peste zapada.
						# ETAJUL DE STANCA, intre pajiste si zapada. Aceeasi forma
						# ca zapada de mai jos (cota absoluta, margine zdrentuita
						# cu acelasi zgomot) fiindca e acelasi fel de lucru: o
						# limita de vegetatie pe munte, nu o proprietate a pistei.
						# Se aplica INAINTE de zapada, ca albul sa ramana ultimul
						# strat — pe creasta e zapada peste piatra, nu invers.
						# STRATUL ROSU DE SUB SOSEA (Valea Rosie, brief §1).
						# Se aplica PRIMUL, ca orice etaj de deasupra sa ramana
						# peste el, si merge INVERS fata de rock/snow: greutatea
						# creste cu cat COBORI sub `strata_line`, nu cu cat urci.
						#
						# De ce prin teren si nu prin geometrie noua: rosul trebuie
						# sa fie a doua masa de TEREN vazuta peste un gol, sub
						# nivelul drumului — nu o banda pictata pe conuri (aia s-a
						# incercat si s-a scos, fiindca rosul pe silueta se citeste
						# ca murdarie, nu ca distanta). Terenul de sub sosea exista
						# deja: masurat, 28% din vertecsi stau sub cota 25, cu
						# lobul mare la 10-20 m, adica 12-22 m sub soseaua medie.
						# Deci nu e nevoie de mesh nou si nici de plasare: culoarea
						# se aseaza pe relieful care e deja acolo.
						#
						# Marginea se zdrentuieste cu ACELASI zgomot ca celelalte
						# etaje: o linie de nivel curata se citeste ca desen tehnic,
						# iar aici ar taia un inel perfect in jurul pistei.
						if strata_tint != null:
							var strata_w := clampf(
								(strata_line - v.y) / strata_fade, 0.0, 1.0)
							strata_w = clampf(strata_w + dirt_noise.get_noise_2d(
								v.x * 0.45, v.z * 0.45) * 0.20, 0.0, 1.0)
							strata_w = smoothstep(0.0, 1.0, strata_w)
							if strata_w > 0.0:
								tint = tint.lerp(strata_tint as Color, strata_w)
								# Pe faleza rosie nu creste iarba, ca si pe piatra.
								grass_w *= 1.0 - strata_w
						# BENZILE de deasupra stratului de baza (vezi nota lunga de
						# la declararea lui `strata_bands`).
						if has_bands:
							var bands: Array = strata_bands as Array
							var btints: Array = strata_band_tints as Array
							# Zgomotul e MIC aici, si asta e o cifra masurata, nu un
							# gust. Etajele snow/rock isi permit ±0.22-0.25 de
							# GREUTATE fiindca banda lor de trecere e de 22 m de cota
							# si vertecsii cad des in ea. Aici o banda are 10-14 m,
							# iar malul opus are un rand de vertecsi la fiecare ~5 m:
							# cu ±2.5 m de zgomot doi vertecsi vecini cad in faze
							# diferite ale ACELEIASI benzi. Masurat pe malul opus la
							# frac 0.27, prima incercare: y 33 rosu, 41 palid, 48
							# ruginiu inchis, 53 crem — alternanta, nu stratigrafie.
							# La ±0.8 m marginea ramane neregulata fara sa sara peste
							# un rand intreg.
							var jitter := dirt_noise.get_noise_2d(
								v.x * 0.45, v.z * 0.45) * 0.8
							for bi in bands.size():
								if bi >= btints.size():
									break
								var band: Vector4 = bands[bi]
								var lo := band.x + jitter
								var hi := band.y + jitter
								var bfade := maxf(band.z, 0.001)
								# Trapez: urca pe `bfade` la baza, coboara pe `bfade`
								# la varf. Fara asta o banda ar avea muchii C0 si
								# s-ar citi ca decal, nu ca strat de roca.
								var w_up := clampf((v.y - lo) / bfade, 0.0, 1.0)
								var w_dn := clampf((hi - v.y) / bfade, 0.0, 1.0)
								var bw := smoothstep(0.0, 1.0, minf(w_up, w_dn))
								if bw > 0.0:
									tint = tint.lerp(btints[bi] as Color, bw)
									grass_w *= 1.0 - bw
						if crust_tint != null or shore_tint != null:
							var sd := _sampler.lagoon_signed_dist(v.x, v.z)
							if sd < 1e8:
								if crust_tint != null:
									# 1 pana la `crust_width` in afara conturului,
									# apoi coboara pe `crust_fade`; marginea se
									# zdrentuieste cu acelasi zgomot ca etajele.
									var crust_w := clampf(
										(sd + crust_width + crust_fade) / crust_fade,
										0.0, 1.0)
									crust_w = clampf(crust_w + dirt_noise.get_noise_2d(
										v.x * 0.5, v.z * 0.5) * 0.30, 0.0, 1.0)
									crust_w = smoothstep(0.0, 1.0, crust_w)
									# Garda de cota (vezi comentariul de la declararea
									# crust_rise_start): fara ea crusta urca pe peretele
									# craterului oriunde XZ-ul cade in banda, masurat
									# 37% din nucleul benzii pe versant (cota 6-42 m).
									var rise := clampf(
										(v.y - sea_y - crust_rise_start) / crust_rise_fade,
										0.0, 1.0)
									crust_w *= 1.0 - rise
									if crust_w > 0.0:
										tint = tint.lerp(crust_tint as Color, crust_w)
										# Pe soda nu creste iarba.
										grass_w *= 1.0 - crust_w
								if shore_tint != null:
									# Trapez peste linia apei: -shore_out .. +shore_in,
									# cu 2 m de racord la fiecare capat.
									var s_up := clampf((sd + shore_out) / 2.0, 0.0, 1.0)
									var s_dn := clampf((shore_in - sd) / 2.0, 0.0, 1.0)
									var shore_w := smoothstep(0.0, 1.0, minf(s_up, s_dn))
									shore_w *= 0.55 + 0.45 * clampf(
										dirt_noise.get_noise_2d(v.x * 1.5, v.z * 1.5)
										* 0.5 + 0.5, 0.0, 1.0)
									if shore_w > 0.0:
										tint = tint.lerp(shore_tint as Color, shore_w * 0.85)
						if rock_tint != null:
							var rock_w := clampf(
								(v.y - rock_line) / rock_fade, 0.0, 1.0)
							rock_w = clampf(rock_w + dirt_noise.get_noise_2d(
								v.x * 0.5, v.z * 0.5) * 0.25, 0.0, 1.0)
							rock_w = smoothstep(0.0, 1.0, rock_w)
							if rock_w > 0.0:
								tint = tint.lerp(rock_tint as Color, rock_w)
								# Pe piatra nu creste iarba: greutatea coboara spre
								# textura de nisip/roca, exact ca sub zapada.
								grass_w *= 1.0 - rock_w
						# FATA DE STANCA: dupa panta, nu dupa cota. Se aplica
						# INAINTE de zapada, ca albul sa ramana ultimul strat.
						if scarp_tint != null and cell_slope_deg > 0.0:
							var scarp_w := clampf(
								(cell_slope_deg - scarp_deg) / scarp_fade_deg,
								0.0, 1.0)
							# Marginea se zdrentuieste cu ACELASI zgomot ca restul
							# straturilor: o linie de panta perfecta se citeste ca
							# desen tehnic, nu ca roca.
							scarp_w = clampf(scarp_w + dirt_noise.get_noise_2d(
								v.x * 0.5, v.z * 0.5) * 0.18, 0.0, 1.0)
							scarp_w = smoothstep(0.0, 1.0, scarp_w)
							if scarp_w > 0.0:
								tint = tint.lerp(scarp_tint as Color, scarp_w)
								# Pe fata de stanca nu creste iarba.
								grass_w *= 1.0 - scarp_w
							face_w = scarp_w
						# ZONA DE SOL (gresia fantanii, riolitul fortului): DUPA
						# fata de stanca, ca in zona ei sa castige zona — groapa
						# fantanii e gresie si pe pereti, nu riolit.
						if not zone_w.is_empty():
							var gi: int = gis[corner_idx]
							var zw: float = zone_w[gi]
							if zw > 0.0:
								zw = smoothstep(0.0, 1.0, clampf(zw + dirt_noise.get_noise_2d(
									v.x * 0.5, v.z * 0.5) * 0.18, 0.0, 1.0))
								var zt: Color = zone_tints[gi]
								tint = tint.lerp(zt, zw)
								if zone_alt:
									grass_w = lerpf(grass_w, 1.0, zw)
								# PETE DE MUSCHI (Kyoto POI D): alfa tentei de zona < 1
								# vopseste petele (zgomot de 5-8 m) in verde de muschi,
								# cu taria (1 - a). Solul temei (oliv pe dala de nisip)
								# iesea gri in captura, deci tenta e explicita, pe
								# aceeasi dala a zonei. Alfa 1 (toate celelalte zone) =
								# nimic schimbat.
								if zt.a < 0.999:
									var mp := smoothstep(0.05, 0.3, moss_noise.get_noise_2d(
										v.x, v.z)) * (1.0 - zt.a) * zw
									tint = tint.lerp(GROUND_MOSS_TINT, mp)
						# PAVAJ (vezi `_paving_patches`): dalele de piatra pe platoul de banc, cu greutatea
						# iarbii stinsa spre perechea de NISIP, care in tema poarta dala clasei de piatra
						# (`terrain_sand_class`). Si pe fata dura a treptei: e perete de piatra, nu pamant.
						if not paving.is_empty():
							for pv: Dictionary in paving:
								var dx := maxf(maxf(float(pv["x0"]) - v.x, v.x - float(pv["x1"])), 0.0)
								var dz := maxf(maxf(float(pv["z0"]) - v.z, v.z - float(pv["z1"])), 0.0)
								var pw := 1.0 - smoothstep(0.0, float(pv["fade"]), sqrt(dx * dx + dz * dz))
								if pw > 0.0:
									tint = tint.lerp(pv["tint"] as Color, pw)
									grass_w *= 1.0 - pw
						if snow_tint != null:
							var snow_w := clampf(
								(v.y - snow_line) / snow_fade, 0.0, 1.0)
							# Marginea se zdrentuieste cu ACELASI zgomot ca peticele
							# de pamant: o linie de nivel perfecta se citeste ca
							# desen tehnic. Amplitudinea e in METRI de cota, deci
							# raportata la latimea benzii de trecere.
							snow_w = clampf(snow_w + dirt_noise.get_noise_2d(
								v.x * 0.6, v.z * 0.6) * 0.22, 0.0, 1.0)
							snow_w = smoothstep(0.0, 1.0, snow_w)
							if snow_w > 0.0:
								tint = tint.lerp(snow_tint as Color, snow_w)
								grass_w *= 1.0 - snow_w
						# `terrain_alt_all`: toata perechea a doua (Carrara: pietris) pe tot terenul, fara
						# nisip nicaieri. Fals pe orice alta tema = nimic nu se schimba.
						if alt_all:
							grass_w = (1.0 - face_w) if face_marble else 1.0
						var col := tint * shade
						if face_ao < 1.0 and tri_slope >= BENCH_FLAT_SHADE_DEG and tri_y1 - tri_y0 > 0.5:
							col *= lerpf(face_ao, 1.0, (v.y - tri_y0) / (tri_y1 - tri_y0))
						st.set_color(Color(col.r, col.g, col.b, grass_w))
						# UV din coordonate de LUME, nu din indexul celulei: asa
						# textura curge continuu peste toata suprafata, fara sa se
						# vada grila de 32x32 in tiparul ei.
						st.set_uv(Vector2(v.x, v.z) * SURFACE_TILING)
						# A doua scara, pentru stratul de detaliu: aceeasi textura,
						# de 15 ori mai lenta. Suprapuse, cele doua rup tiparul de
						# repetitie pe care ochiul il prinde imediat pe suprafete mari.
						st.set_uv2(Vector2(v.x, v.z) * SURFACE_TILING_MACRO)
						if snow_cfg != null:
							st.set_custom(0, Color(snow_elig[gis[corner_idx]], 0.0, 0.0, 0.0))
						st.add_vertex(v)
				if fine_quad:
					st.set_smooth_group(0)
	# Indexarea uneste colturile de celula partajate (pozitie+culoare+UV
	# identice), deci normalele se mediaza REAL intre celule vecine: dunele
	# prind lumina continuu, fara fatete aleatorii pe grila.
	st.index()
	st.generate_normals()
	var inst := MeshInstance3D.new()
	# Nume STABIL: fara el nodul ia un `@MeshInstance3D@2309` care se schimba de
	# la o rulare la alta, si `ProbeMasca --match=` nu poate tinti terenul de
	# doua ori la rand (masuratoarea inainte/dupa nu se mai face pe acelasi
	# obiect). Garzile cheie pe `TerrainBody` (corpul, copilul), nu pe mesh.
	inst.name = "Terrain"
	inst.mesh = st.commit()
	# Doua perechi de texturi gri (nisip pe plaja, iarba pe camp), amestecate
	# per-vertex prin COLOR.a in shader-ul de teren — vezi antetul lui
	# terrain_splat.gdshader pentru de ce nu StandardMaterial3D si de ce nu
	# doua suprafete. Culoarea vine tot din vertex colors; texturile doar o
	# moduleaza (gri, medie 0.850 toate patru, deci expunerea nu se misca).
	# Pe pistele fara inland_tint greutatea e 0 peste tot si randarea iese
	# identica cu vechea pereche de nisip, pixel cu pixel.
	var sand_tex := _tex("res://assets/textures/surface_sand.png")
	var grass_tex := _tex("res://assets/textures/surface_grass.png")
	if sand_tex != null and grass_tex != null:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/terrain_splat.gdshader")
		mat.set_shader_parameter("sand_micro", sand_tex)
		mat.set_shader_parameter("sand_macro",
			_tex("res://assets/textures/surface_sand_macro.png"))
		mat.set_shader_parameter("grass_micro", grass_tex)
		mat.set_shader_parameter("grass_macro",
			_tex("res://assets/textures/surface_grass_macro.png"))
		# A DOUA PERECHE CA ROCA (cheia `terrain_alt_class`): pe o tema fara
		# iarba (Jodhpur: grass_w e 0 peste tot) perechea de iarba e moarta, deci
		# poate purta dala unei clase de piatra — aceeasi imagine (ridicata) pe
		# care o folosesc deja piesele clasei, zero VRAM si ZERO materiale noi:
		# terenul ramane un singur material. Greutatea vine din `ground_zones`.
		var alt_cls: Variant = theme_flag("terrain_alt_class", null)
		if alt_cls != null:
			mat.set_shader_parameter("grass_micro",
				Palette._class_texture(String(alt_cls)))
			# Macro-ul ramane al nisipului (dungi verticale = ondulatii), mai putin cand tema cere
			# `terrain_alt_keep_macro`: Carrara pastreaza macro-ul de iarba (pete neregulate de pamant
			# batut), ca pietrisul sa nu citeasca "nisip ondulat". Fals pe celelalte teme = neschimbat.
			if not bool(theme_flag("terrain_alt_keep_macro", false)):
				mat.set_shader_parameter("grass_macro",
					_tex("res://assets/textures/surface_sand_macro.png"))
		# Perechea PRIMA ca dala de marmura (fetele de gradon) + dungile orizontale de fir diamantat,
		# doar pe teme care le cer. Vezi `terrain_face_marble` si `face_stripe_*` in terrain_splat.
		var sand_cls: Variant = theme_flag("terrain_sand_class", null)
		if sand_cls != null:
			mat.set_shader_parameter("sand_micro", Palette._class_texture(String(sand_cls)))
		var stripe_amp: Variant = theme_flag("face_stripe_amp", null)
		if stripe_amp != null:
			mat.set_shader_parameter("face_stripe_amp", float(stripe_amp))
			mat.set_shader_parameter("face_stripe_period",
				float(theme_flag("face_stripe_period", 0.7)))
			mat.set_shader_parameter("side_tiling_k", float(theme_flag("face_side_tiling_k", 1.0)))
		var tri_pow: Variant = theme_flag("terrain_tri_power", null)
		if tri_pow != null:
			mat.set_shader_parameter("tri_power", float(tri_pow))
		if not paving.is_empty():
			mat.set_shader_parameter("paving_on", 1.0)
		if snow_cfg != null:
			var sc: Dictionary = snow_cfg
			mat.set_shader_parameter("snow_on", 1.0)
			for k: String in ["snow_color", "snow_y0", "snow_y_ramp", "snow_cover",
					"snow_scale", "snow_slope_gain", "snow_edge_noise"]:
				if sc.has(k):
					mat.set_shader_parameter(k, sc[k])
		inst.material_override = mat
	else:
		# Checkout fara texturi: macar culoarea din vertex colors.
		var flat := StandardMaterial3D.new()
		flat.vertex_color_use_as_albedo = true
		flat.albedo_color = Color.WHITE
		flat.roughness = 0.95
		flat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		inst.material_override = flat

	# COLIZIUNE PE TEREN — obligatorie de cand nisipul urmareste soseaua.
	#
	# Inainte, singura podea fizica in afara drumului era o cutie plata cu fata la
	# -0.3, care se NIMEREA sa coincida cu nisipul vizibil. In clipa in care
	# nisipul urca la 19 m pe creasta, o masina care iese de pe drum ar cadea prin
	# nisipul pe care il vede. Fara asta, tot task-ul ar fi fost o poza mai
	# frumoasa peste o lume stricata.
	#
	# Intra si pe layer-ul de blocare a camerei: camera noua, mai inalta, chiar
	# are nevoie de sol acolo, altfel intra sub nisip pe creste.
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer |= CAMERA_BLOCKER_LAYER
	var shape := CollisionShape3D.new()
	var tri := inst.mesh.create_trimesh_shape() as ConcavePolygonShape3D
	# Ca la sosea: winding-ul nostru e arbitrar, iar trimesh-urile sunt implicit
	# unilaterale.
	tri.backface_collision = true
	shape.shape = tri
	body.add_child(shape)
	body.add_child(inst)
	add_child(body)


# ------------------------------------------------------------------- apa

## Cota marii, RELATIV la media cotelor soselei — nu la y = 0.
##
## Asta e capcana: terenul departat nu oscileaza in jurul originii lumii, ci in
## jurul lui TrackSideSampler.mean_road_y() (vezi ground_y). Pe Dunele media e
## pe la +6-7 m, pe Muntele si mai sus. Un plan de apa la y = 0 ar fi, pe unele
## piste, complet ingropat — si nimeni n-ar sti de ce, fiindca "nivelul marii e
## zero" e o presupunere pe care n-o pui la indoiala.
@export var sea_level_offset: float = -7.0

## Cat de adanc sapa laguna sub media soselei, cand [method _lagoon_points] da un
## contur. Se citeste IMPREUNA cu sea_level_offset: diferenta dintre ele e
## adancimea apei din laguna, iar ea trebuie sa ramana sub SEA_NEAR_DEPTH ca
## laguna sa fie turcoaz de mic adanc pe toata suprafata, nu albastru de larg.
@export var lagoon_depth: float = 20.0

## Cat de departe de tarm mai are rost geometrie fina. Dincolo, culoarea e
## oricum sea_deep uniform, deci preia cvadrilaterul de larg.
const SEA_NEAR_DEPTH: float = 14.0
## Sub atat de multa apa, un varf e "larg"; peste, e recif.
##
## Pragul asta NU e parghia cand marea citeste palid — am incercat, si n-a
## schimbat un pixel. Culoarea de larg se atinge la SEA_NEAR_DEPTH (14 m), deci
## ce conteaza e cata APA e acolo, nu unde pui pragul: pe Stromboli fundul era
## la 3 m pe 180 m de la mal, adica ~10% din rampa, si ar fi ramas palid cu
## orice sloturi. Reparatia a fost sa se SAPE (rapa de cornisa, adancime 16),
## nu sa se retuseze rampa.
const SEA_REEF_DEPTH: float = 5.0
## Banda de spuma: cati metri de apa peste tarm mai citesc ca sparger de val.
const SEA_FOAM_DEPTH: float = 0.6
## Pasul grilei fine de langa tarm: 9.5 m, de doua ori mai des decat terenul
## (15.8 m), fiindca linia tarmului e ce se vede. Constant, ca si al terenului —
## o pista mai mare primeste mai multe celule, nu celule mai mari.
const SEA_CELL: float = 9.5
## Cat de mult depaseste cvadrilaterul de larg grila fina. Trebuie sa ajunga
## dincolo de ceata (250 m) ca marea sa nu aiba margine vizibila.
const SEA_FAR_EXTENT: float = 2400.0
## Amplitudinea valurilor de vertecsi din water.gdshader, in metri.
##
## Traieste AICI, nu ca valoare implicita in shader, si nu din cochetarie: e
## singurul numar din care se poate deriva corect SEA_FAR_DROP (vezi mai jos).
## Doua copii ale ei — una in shader, una aici — s-ar desincroniza la prima
## retusare a valurilor, si exact desincronizarea aia a produs bug-ul pe care
## il descrie SEA_FAR_DROP.
##
## Vertecsii se misca cu +/- amplitudinea asta: suma sinusoidelor din shader e
## 0.6 + 0.4 = 1.0 la varf, deci deplasarea maxima E chiar numarul de aici.
const SEA_WAVE_AMP: float = 0.12

## Cu cat sta mai jos cvadrilaterul de larg fata de grila fina.
##
## Sunt doua suprafete la aceeasi cota, deci ar face z-fighting pe toata zona de
## suprapunere. Cateva centimetri le separa fara sa se vada: la nivelul marii,
## din masina, treapta e sub un pixel.
##
## Cat de mult: STRICT mai mult decat coboara valurile grila fina, plus o marja.
## Valoarea a fost 4 cm fixi, scrisa cand marea era plata — si a devenit gresita
## in tacere cand grila fina a primit valuri de vertecsi de +/-12 cm (#122).
## Simptomul, vizibil in orice captura de sus a Okinawei: grila fina se scufunda
## sub larg pe portiunile in care sinusoida e in vale, iar prin gaura se vedea
## SeaFar — adica petele MARI, ALBASTRU INCHIS, cu margini poligonale (fatetele
## grilei de 9.5 m), care se PLIMBAU pe laguna fiindca sinusoidele au TIME in
## ele. Culoarea petelor masurata pe captura: #215965, adica exact sea_deep, la
## 4 m de apa unde laguna trebuia sa fie turcoaz.
##
## Marja de 8 cm peste amplitudine: la nivelul marii, din masina, 20 cm de
## treapta raman sub un pixel, iar in zona in care cele doua suprafete chiar se
## invecineaza (adancime > SEA_NEAR_DEPTH) anvelopa valului e oricum zero.
const SEA_FAR_DROP: float = SEA_WAVE_AMP + 0.08


## Marea: o grila fina langa tarm plus un cvadrilater urias pentru larg.
##
## De ce doua mesh-uri si nu unul singur: linia tarmului are nevoie de rezolutie
## (banda de spuma, tranzitia recif->larg), largul n-are nevoie de niciuna. O
## grila uniforma destul de deasa pentru tarm ar fi costat, pe toata suprafata,
## de trei ori bugetul de triunghiuri al intregii piste. Asa geometria sta acolo
## unde se uita jucatorul.
func _build_water() -> void:
	if _sampler == null or baked.is_empty():
		return
	# Canalele isi au apa lor, la cota LOR — un parau de munte curge la 4 m, nu
	# la nivelul marii. De aceea rularea nu mai e conditionata de steagul de
	# tema: o pista fara mare (Alpii) poate avea totusi un canal cu apa.
	_build_channel_water()
	_build_ravine_water()
	if not theme_flag("water", false):
		return
	var sea_y := _sampler.mean_road_y() + sea_level_offset
	var root := Node3D.new()
	root.name = "Sea"
	add_child(root)
	_build_sea_far(root, sea_y)
	_build_sea_near(root, sea_y)
	if is_frozen():
		# LAC INGHETAT (Baikal): aceeasi geometrie de mare, dar e o PLACA — se
		# calca pe ea. Materialul e opac si iluminat (nu shaderul de apa cu
		# valuri), colorat din adancime prin `_ice_color`, iar dedesubt sta un
		# corp de coliziune cat toata placa: cine iese din culoarul marcat ruleaza
		# mai departe pe gheata (offroad, deci lent), nu cade in apa. De aceea nu
		# exista nici zona de repunere — nu e unde sa cazi.
		for child in root.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).material_override = _ice_sheet_material()
		var body := StaticBody3D.new()
		body.name = "IceSheet"
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(SEA_FAR_EXTENT, 2.0, SEA_FAR_EXTENT)
		shape.shape = box
		body.add_child(shape)
		root.add_child(body)
		var c := _centroid()
		body.global_position = Vector3(c.x, sea_y - 1.0, c.z)
		return
	_build_quay_wall(sea_y)
	_build_far_shore(sea_y)
	_build_sea_respawn(sea_y)



## Cat de des se esantioneaza conturul lagunei cand se ridica cheiul.
const QUAY_STEP: float = 5.0
## Cat de departe de linia apei se citeste daca CHIAR e uscat in spate.
const QUAY_INLAND: float = 20.0
## Cat de lata e dala de deasupra zidului.
##
## [b]3 m, si latimea asta e chiar reclamatia dezvoltatorului.[/b] La 9 m dala
## iesea „o banda gri lata cat drumul, lipita de marginea dreapta a soselei pe
## tot cheiul" — masurat pe scanline la frac 0.48, luminanta 0.31-0.52 langa
## asfalt la 0.09, adica de patru ori mai deschisa, pe o fasie tot atat de lata
## cat carosabilul. Din masina nu se citea nici drum, nici mal: o placa.
##
## Dala NU e ce face treaba aici — treaba o face fata VERTICALA de sub ea
## (muchia dintre apa si uscat, si acoperirea treptelor grilei de tarm, vezi
## antetul lui `_build_quay_wall`). Dala doar acopera panta de mal de imediat
## in spatele muchiei, si pentru asta 3 m ajung: la 9 m acoperea si tot ce era
## intre chei si sosea, adica exact suprafata care nu trebuia sa existe.
##
## Verificat prin A/B in acelasi worktree, cu `quay_wall` stins: banda dispare
## complet si cheiul se citeste corect. Deci cauza era dala, nu latimea
## carosabilului, nu `QUAY_INLAND` (aia spune doar UNDE se considera ca e mal)
## si nu telecabina — toate incercate si eliminate inainte.
const QUAY_DECK: float = 3.0
## Cat de sus sta muchia cheiului peste apa.
##
## FIXA, nu citita din teren, si asta e chiar lectia primei incercari: cu
## inaltimea luata din `ground_y` la cativa metri in spate, muchia urma panta
## malului — adica exact suprafata pe care terenul o coboara sub apa — si
## zidul iesea o dantela de petice de 0.3-0.6 m, vizibila ca zgomot alb pe
## captura. Un chei real are gabarit constant fata de apa; unde malul e mai
## inalt, zidul intra in pamant si nu se vede, ceea ce e raspunsul corect.
const QUAY_FREEBOARD: float = 3.2


## ZIDUL DE CHEI: muchia dintre apa si uscat, construita, nu interpolata.
##
## De ce exista. Pe Chongqing apa nu se citea ca apa nici dupa ce culoarea,
## valoarea si sclipirile au fost calibrate pe diorama pixel cu pixel. Masurand
## referinta (`docs/track_briefs/img` -> bar/E_chei.png) a iesit ca semnalul
## cel mai tare nu e pe apa deloc: e ZIDUL de deasupra ei. Apa unei diorame
## incepe la o muchie verticala de beton, cu bolarzi si baloane de acostare;
## un camp nu are asa ceva, si de-aia o suprafata verde care se termina intr-o
## panta de pietris se citeste camp indiferent ce nuanta are.
##
## A doua problema pe care o rezolva: linia apei. Grila de tarm
## ([method _build_sea_near]) are celula de `water_cell` metri, deci conturul
## malului iesea o SCARA de trepte in unghi drept — masurat pe capturile rundei
## 6, zimti de zeci de pixeli, exact ce nu are un chei. Zidul e desenat pe
## conturul AUTORAT al lagunei, deci muchia lui e o polilinie neteda care
## acopera treptele grilei.
##
## Geometria: pentru fiecare esantion de pe contur, o fata verticala de la
## `sea_y - 2.5` pana la cota uscatului de la [constant QUAY_INLAND] metri in
## spate, plus o dala orizontala pana acolo. Culoarea de varf vine din vertex
## color, deci intra pe acelasi material ca parapetii — zero materiale in plus.
## Fara coliziune, deliberat: cheiul sta DINCOLO de marginea carosabilului, iar
## un corp fizic acolo ar prinde masinile care oricum cad in rau (gate-ul de
## repuneri e platit in alta parte, la racordul benzii).
func _build_quay_wall(sea_y: float) -> void:
	if not bool(theme_flag("quay_wall", false)):
		return
	var poly := _lagoon_poly()
	if poly.size() < 3:
		return
	var half := _world_extent() * 0.5
	var c := _centroid()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev: Dictionary = {}
	var emitted := 0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var seg := a.distance_to(b)
		var steps := maxi(int(seg / QUAY_STEP), 1)
		for k in steps + 1:
			if k == steps and i < poly.size() - 1:
				continue # nodul urmator il emite latura urmatoare
			var p := a.lerp(b, float(k) / float(steps))
			var cur := _quay_sample(p, b - a, poly, sea_y, c, half)
			if not prev.is_empty() and not cur.is_empty():
				_quay_quad(st, prev, cur)
				emitted += 1
			prev = cur
	if emitted == 0:
		return
	st.generate_normals()
	var inst := MeshInstance3D.new()
	inst.name = "QuayWall"
	inst.mesh = st.commit()
	inst.material_override = _flat_material(
		Palette.color(Palette.CONCRETE), null, 1.0, 0.5,
		BaseMaterial3D.CULL_DISABLED)
	add_child(inst)


## Un esantion de chei, sau {} daca acolo nu e chei (uscatul e deja sub apa,
## sau punctul a iesit din panza de teren).
func _quay_sample(p: Vector2, along: Vector2, poly: PackedVector2Array,
		sea_y: float, c: Vector3, half: float) -> Dictionary:
	if absf(p.x - c.x) > half - QUAY_INLAND 			or absf(p.y - c.z) > half - QUAY_INLAND:
		return {}
	var n := Vector2(-along.y, along.x).normalized()
	# Normala catre APA: interiorul conturului de laguna.
	if not Geometry2D.is_point_in_polygon(p + n * 2.0, poly):
		n = -n
	var inland := p - n * QUAY_INLAND
	if _sampler.ground_y(inland.x, inland.y) < sea_y + 1.0:
		return {} # nu e mal, e larg — nimic de zidit
	return {"p": p, "n": n, "top": sea_y + QUAY_FREEBOARD, "base": sea_y - 2.5}


## Fasia de zid + dala dintre doua esantioane de chei.
func _quay_quad(st: SurfaceTool, a: Dictionary, b: Dictionary) -> void:
	# Betonul ud de la linia apei e INCHIS, cel de sus e curat: muchia dintre
	# ele e chiar ce spune ochiului unde se termina apa.
	var wet := Color(0.13, 0.14, 0.17)
	# Betonul de sus sta in aceeasi familie de VALOARE cu asfaltul de langa el
	# (memoria `rock-dark-nu-pe-bazalt`: variatia de valoare in familie, nu o
	# culoare noua). La 0.27 dala era cu un ton peste tot ce o inconjoara si
	# sarea in ochi de la 40 m; muchia dintre ea si apa o da contrastul cu
	# `wet`, care ramane neschimbat, nu luminozitatea dalei.
	var dry := Color(0.19, 0.20, 0.23)
	var pa: Vector2 = a["p"]
	var pb: Vector2 = b["p"]
	var fa0 := Vector3(pa.x, a["base"], pa.y)
	var fa1 := Vector3(pa.x, a["top"], pa.y)
	var fb0 := Vector3(pb.x, b["base"], pb.y)
	var fb1 := Vector3(pb.x, b["top"], pb.y)
	for tri: Array in [[fa0, fa1, fb0], [fa1, fb1, fb0]]:
		for v: Vector3 in tri:
			st.set_color(wet if v.y < a["top"] - 0.01 and v.y < b["top"] - 0.01 				else dry)
			st.add_vertex(v)
	# Dala orizontala pana la uscat: acopera panta de sub ea, deci malul se
	# termina in muchie, nu in trecere pastoasa.
	var ia: Vector2 = pa - (a["n"] as Vector2) * QUAY_DECK
	var ib: Vector2 = pb - (b["n"] as Vector2) * QUAY_DECK
	var ca := Vector3(ia.x, a["top"], ia.y)
	var cb := Vector3(ib.x, b["top"], ib.y)
	for tri2: Array in [[fa1, ca, fb1], [ca, cb, fb1]]:
		for v2: Vector3 in tri2:
			st.set_color(dry)
			st.add_vertex(v2)


## MALUL OPUS. Fara el, apa se intinde pana la orizont si un plan care nu se
## termina nicaieri se citeste CAMP, nu rau — asta a fost verdictul rundei 6.
##
## Nu e teren: panza de teren se intinde doar cat bucla plus o margine
## ([method _world_extent]), iar malul opus trebuie sa stea la 100-160 m
## DINCOLO de tarm, adica in afara ei. E o prisma joasa asezata pe planul apei,
## opaca si intunecata, exact cat sa inchida apa si sa primeasca siluetele de
## turnuri. Ceata temei o preia oricum de la 150 m in sus.
##
## Cheia de tema e o lista de maluri, fiecare cu polilinia lui in plan XZ,
## inaltimea peste apa si adancimea spre spate. Doua maluri care se ating
## intr-un varf fac exact confluenta: o pana de uscat cu apa pe amandoua
## partile, cu varful spre jucator.
func _build_far_shore(sea_y: float) -> void:
	var banks: Array = theme_flag("far_shore", [])
	if banks.is_empty():
		return
	var c := _centroid()
	var runs := _far_shore_runs(banks, sea_y)
	if runs.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bank: Dictionary in runs:
		_far_shore_run(st, bank, sea_y, c)
	st.generate_normals()
	var inst := MeshInstance3D.new()
	inst.name = "FarShore"
	inst.mesh = st.commit()
	inst.material_override = _flat_material(
		Palette.color(Palette.CONCRETE), null, 1.0, 0.5,
		BaseMaterial3D.CULL_DISABLED)
	add_child(inst)


## Poliliniile de mal TAIATE acolo unde nu mai au apa in fata, si lipite acolo
## unde se continua una pe alta.
##
## Amandoua taieturile sunt din masuratoare, nu din precautie. Malurile autorate
## fac un inel in jurul intregii periferii, iar terenul pistei nu se termina
## unde se termina bucla: din 9 segmente, 3 cadeau PESTE uscat — vertecsii lor
## masurati la cota 16.3, 35.5 si 41.1 m, cu prisma intre 1 si 15 m. Unde
## dealul e mai inalt decat prisma, ea dispare in el (inofensiv); unde coasta
## URCA prin ea, iese exact ce a vazut criticul: o pata bleumarin cu muchie
## dreapta asezata peste terenul gri, adica o pata de ulei pe un platou.
##
## A doua: doua maluri care se termina in acelasi punct erau doua rulari
## independente de SurfaceTool, fiecare cu normala segmentului ei, deci in
## nodul comun spatele lor pleca in doua directii — o crestatura in "V" la
## (95, 335), acolo unde de fapt cele doua polilinii sunt aproape coliniare
## (directiile lor difera cu 7 grade). Lipite intr-o singura polilinie,
## normalele se mediaza si crestatura dispare fara sa se piarda nimic.
func _far_shore_runs(banks: Array, sea_y: float) -> Array:
	var runs: Array = []
	for bank: Dictionary in banks:
		var line: Array = bank.get("line", [])
		var run: Array[Vector2] = []
		for i in maxi(line.size() - 1, 0):
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			# Segmentul are voie sa existe doar daca apa e in fata lui pe toata
			# lungimea: capete SI mijloc sub linia apei.
			var wet := _far_shore_wet(a, sea_y) and _far_shore_wet(b, sea_y) 				and _far_shore_wet(a.lerp(b, 0.5), sea_y)
			if not wet:
				if run.size() > 1:
					runs.append({"line": run, "h": bank.get("h", 9.0),
						"depth": bank.get("depth", 80.0)})
				run = []
				continue
			if run.is_empty():
				run.append(a)
			run.append(b)
		if run.size() > 1:
			runs.append({"line": run, "h": bank.get("h", 9.0),
				"depth": bank.get("depth", 80.0)})
	# Lipirea: doua rulari care se ating in acelasi punct sunt un singur mal.
	var merged: Array = []
	for run: Dictionary in runs:
		var line: Array = run["line"]
		if not merged.is_empty():
			var prev: Dictionary = merged[-1]
			var pline: Array = prev["line"]
			if (pline[-1] as Vector2).distance_to(line[0]) < 0.5 					and is_equal_approx(float(prev["h"]), float(run["h"])):
				for i in range(1, line.size()):
					pline.append(line[i])
				continue
		merged.append(run)
	return merged


## E apa in fata malului in punctul asta? Panza de teren se intinde doar cat
## bucla plus o margine, deci in afara ei nu exista uscat de care sa te lovesti
## si raspunsul e „da" fara sa mai intrebi sampler-ul.
func _far_shore_wet(p: Vector2, sea_y: float) -> bool:
	var c := _centroid()
	var half := _world_extent() * 0.5
	if absf(p.x - c.x) > half or absf(p.y - c.z) > half:
		return true
	return _sampler.ground_y(p.x, p.y) < sea_y - 1.0


## Un mal intreg: fata verticala + coama, cu normalele MEDIATE pe noduri.
##
## Normala per NOD, nu per segment: cu una per segment fiecare patrulater isi
## trimitea spatele in alta directie, deci intre doua segmente ramanea o pana
## deschisa pe coama (la coturi convexe) sau o suprapunere (la cele concave).
## Mediata, coama e o banda continua.
##
## Inaltimea nu mai e constanta: 800 m de creasta la exact 12 m citeau ZID, nu
## mal. Doua sinusoide necomensurabile pe distanta parcursa o plimba cu ±22%,
## adica destul cat silueta sa aiba profil, prea putin cat sa se vada tiparul.
func _far_shore_run(st: SurfaceTool, bank: Dictionary, sea_y: float,
		c: Vector3) -> void:
	var line: Array = bank["line"]
	var h := float(bank.get("h", 9.0))
	var depth := float(bank.get("depth", 80.0))
	# Culoarea de la linia apei e mai INCHISA decat coama: un mal care se
	# termina brusc in apa pluteste, unul care se intuneca la baza se aseaza in
	# ea. Aceleasi trei valori pentru toate temele care au far_shore.
	var foot := Color(0.05, 0.05, 0.07)
	var face := Color(0.09, 0.09, 0.12)
	var crown := Color(0.13, 0.13, 0.17)
	var normals: Array[Vector2] = []
	var dist: Array[float] = []
	var run := 0.0
	for i in line.size():
		var a: Vector2 = line[maxi(i - 1, 0)]
		var b: Vector2 = line[mini(i + 1, line.size() - 1)]
		var t := (b - a)
		if t.length() < 0.001:
			t = Vector2(1.0, 0.0)
		var n := Vector2(-t.y, t.x).normalized()
		if n.dot((line[i] as Vector2) - Vector2(c.x, c.z)) < 0.0:
			n = -n
		normals.append(n)
		if i > 0:
			run += (line[i] as Vector2).distance_to(line[i - 1])
		dist.append(run)
	for i in line.size() - 1:
		var pa: Vector2 = line[i]
		var pb: Vector2 = line[i + 1]
		var ha := h * _far_shore_height(dist[i])
		var hb := h * _far_shore_height(dist[i + 1])
		var na: Vector2 = normals[i]
		var nb: Vector2 = normals[i + 1]
		var a0 := Vector3(pa.x, sea_y - 2.0, pa.y)
		var a1 := Vector3(pa.x, sea_y + ha, pa.y)
		var b0 := Vector3(pb.x, sea_y - 2.0, pb.y)
		var b1 := Vector3(pb.x, sea_y + hb, pb.y)
		var a2 := Vector3(pa.x + na.x * depth, sea_y + ha * 0.8,
			pa.y + na.y * depth)
		var b2 := Vector3(pb.x + nb.x * depth, sea_y + hb * 0.8,
			pb.y + nb.y * depth)
		for tri: Array in [[a0, a1, b0], [a1, b1, b0]]:
			for v: Vector3 in tri:
				if v.y <= sea_y - 1.99:
					st.set_color(foot)
				elif v.y < sea_y + minf(ha, hb) - 0.01:
					st.set_color(face)
				else:
					st.set_color(crown)
				st.add_vertex(v)
		for tri2: Array in [[a1, a2, b1], [a2, b2, b1]]:
			for v2: Vector3 in tri2:
				st.set_color(crown)
				st.add_vertex(v2)


## Cat de inalt e malul la `d` metri de la capatul lui, ca fractie din `h`.
func _far_shore_height(d: float) -> float:
	return 1.0 + 0.14 * sin(d * 0.0163) + 0.08 * sin(d * 0.0071 + 1.7)


## Marea e INGHETATA pe tema asta (`frozen`): placa se randeaza ca gheata si
## are coliziune. Vezi `_build_water`.
func is_frozen() -> bool:
	return bool(theme_flag("frozen", false))


## Apa dintr-un canal care NU e la nivelul marii.
##
## Pe Okinawa stramtoarea e sapata sub `sea_y`, deci grila de tarm a lui
## [method _build_sea_near] o umple din mers si aici nu e nimic de facut. Un
## parau de munte insa are cota lui, cu 60 m peste media soselei, si nici o
## suprafata globala nu il poate acoperi — de aceea fiecare canal cu
## `water_y_drop` declarat isi primeste banda proprie.
##
## Geometria e o BANDA in lungul canalului, nu o grila peste toata lumea:
## canalul e un culoar ingust (water_half + bank lateral, reach in lungime),
## iar o grila de talia celei de mare ar fi emis zeci de mii de celule uscate
## ca sa gaseasca cateva ude. Adancimea intra tot in alfa culorii de vertex,
## exact ca la mare (vezi _sea_color): shaderul de apa citeste COLOR.a ca
## adancime, nu ca opacitate.
func _build_channel_water() -> void:
	if _channels.is_empty():
		return
	var mat := _water_material_for_style(_water_style_of_channels())
	for ch in _channels:
		# ALBIE USCATA (TrackChannel.dry): nu se randeaza apa, dar plasa de
		# cadere ramane. Ramura sta INAINTEA testului de mai jos fiindca
		# `continue`-ul lui (canal la nivelul marii) sare si peste zona de
		# repunere — un canal fara apa nu are voie sa ramana fara ea.
		if bool(ch.get("dry", false)):
			var o_dry: Vector3 = ch["origin"]
			_build_channel_respawn(ch,
				o_dry.y - float(ch["depth"]) + CHANNEL_DRY_SURFACE_M)
			continue
		var drop := float(ch.get("water_y_drop", -1.0))
		var is_ford := bool(ch.get("ford", false))
		if drop < 0.0 and not is_ford:
			continue # canal la nivelul marii — il acopera grila de tarm
		# La VAD dropul e negativ INTENTIONAT (apa peste asfalt), deci suprafata
		# proprie e obligatorie: grila de tarm sta cu mult mai jos si n-ar
		# acoperi albia.
		var o: Vector3 = ch["origin"]
		var along: Vector3 = ch["along"]
		var across: Vector3 = ch["across"]
		var water_y := o.y - drop
		# Directia de CURGERE, dusa in UV2 pentru shader (v12): undele si darele
		# de spuma aluneca in lungul albiei, nu pe loc. Marea si pelicula
		# hazardelor n-au UV2 (zero), deci raman statatoare. `flow_sign` intoarce
		# sensul cand albia curge invers fata de axa canalului.
		var flow := Vector2(along.x, along.z) * float(ch.get("flow_sign", 1.0))
		var half: float = float(ch["water_half"]) + float(ch["bank"]) * 0.5
		var reach: float = ch["reach"]
		# Pasul lateral e mai fin decat cel longitudinal: pe latime se vede
		# rampa de adancime (mal -> senal -> mal), pe lungime apa e uniforma.
		var nu := maxi(2, int(round(half * 2.0 / 3.0)))
		var nv := maxi(2, int(round(reach * 2.0 / 12.0)))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const CORNERS: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0),
			Vector2(0, 1), Vector2(1, 1)]
		const ORDER: Array[int] = [0, 1, 2, 1, 3, 2]
		for iv in nv:
			for iu in nu:
				var quad: Array[Vector3] = []
				for corner: Vector2 in CORNERS:
					var u := (float(iu) + corner.x) / float(nu) * 2.0 - 1.0
					var v := (float(iv) + corner.y) / float(nv) * 2.0 - 1.0
					var p := o + across * (u * half) + along * (v * reach)
					p.y = water_y
					quad.append(p)
				# Adancimea reala sub fiecare colt: terenul e deja sapat de
				# _carve_channel, deci o citim, nu o presupunem.
				var d: Array[float] = []
				var wet := false
				for p: Vector3 in quad:
					var dd := water_y - _sampler.ground_y(p.x, p.z)
					d.append(dd)
					if dd > 0.0:
						wet = true
				if not wet:
					continue # patrat uscat pe tot — malul, nu apa
				for k: int in ORDER:
					# Adancimea se normalizeaza pe ADANCIMEA REALA A APEI din
					# canalul asta, nu pe cea a marii.
					#
					# Prima versiune trimitea `t * SEA_NEAR_DEPTH` cu `t`
					# raportat la `depth` (18 m, adica adancimea SAPATURII).
					# Apa masurata in albie are insa 3 m, deci intra in
					# _sea_color ca ~2.3 dintr-o scara de 14 — adica exact in
					# banda de mal, intre spuma (0.6) si recif (5). Rezultatul
					# se vede in prima randare: un parau aproape alb, care
					# citea ca ghetar. Cu scara refacuta pe adancimea proprie,
					# aceiasi 3 m acopera tot gradientul, de la spuma la mal
					# pana la culoarea plina la mijloc.
					var t := clampf(d[k] / _channel_water_depth(ch), 0.0, 1.0)
					st.set_color(_sea_color(t * SEA_NEAR_DEPTH))
					st.set_uv2(flow)
					st.add_vertex(quad[k] - global_position)

		st.generate_normals()
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "ChannelWater_%s" % String(ch.get("label", "canal"))
		mi.mesh = mesh
		# material_override, ca la SeaNear: acelasi obiect de material pentru
		# toate suprafetele de apa din pista, deci un singur material in
		# numaratoarea garzii (tools/probe_decor.gd).
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if bool(ch.get("ford", false)):
			continue # din vad nu cade nimeni: drumul trece prin el
		_build_channel_respawn(ch, water_y)


## Celulele ude ale rapelor cu apa: Vector2i(celula) -> cota apei. Le citeste
## [method water_level_at], ca stropul si franarea in apa sa mearga si aici.
var _ravine_wet: Dictionary = {}


## APA in rapele declarate in [method _ravine_water], la cota lor absoluta.
##
## De ce nu marea: pe o tema fara mare (`water: false`, Jodhpur) nu exista
## nicio suprafata de apa, iar o rapa sapata sub cota drumului ramane o groapa
## uscata. Canalele isi aduc apa lor ([method _build_channel_water]), dar ele
## TAIE soseaua; lacul Devkund si apa fantanii in trepte stau PE LANGA drum.
##
## Suprafata se aseaza pe celulele GRILEI DE TEREN (aceleasi cote pe care le
## randeaza si le loveste masina, nu campul), si doar pe cele care au macar un
## colt sub apa si al caror cel mai apropiat punct de sosea e in intervalul
## rapei, pe latura ei — deci o alta groapa din apropiere nu se umple din
## greseala. Celulele acoperite deja de apa unui canal se sar: doua suprafete
## coplanare transparente s-ar amesteca de doua ori.
##
## Sub fiecare celula uda sta o cutie de [RespawnZone] (o singura zona pe rapa),
## cu plafonul la 0.6 m sub apa, ca la canale: cine cade de pe margine e repus
## cu `backoff` metri de elan.
func _build_ravine_water() -> void:
	var specs := _ravine_water()
	if specs.is_empty() or _terr_cells <= 0:
		return
	var ravines := _ravines()
	var n := baked.size()
	var total := _dists[n]
	var row := _terr_cells + 1
	var step := _terr_step
	var mat := _water_material()
	for spec in specs:
		var ri := int(spec.x)
		if ri < 0 or ri >= ravines.size():
			push_warning("custom_ravine_water: rapa %d nu exista" % ri)
			continue
		mat = _water_material_for_style(_water_style_of_ravine(ri))
		var r: Vector4 = ravines[ri]
		var water_y := spec.y
		# Caseta punctelor din interval, largita cat tine o rapa.
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for i in n:
			if TrackSideSampler._ring_window(_dists[i] / total, r.x, r.y, 0.0001) <= 0.0:
				continue
			lo = lo.min(Vector2(baked[i].x, baked[i].z))
			hi = hi.max(Vector2(baked[i].x, baked[i].z))
		if lo.x == INF:
			continue
		lo -= Vector2.ONE * 70.0
		hi += Vector2.ONE * 70.0
		var gx0 := clampi(int(floor((lo.x - _terr_origin.x) / step)), 0, _terr_cells - 1)
		var gx1 := clampi(int(ceil((hi.x - _terr_origin.x) / step)), 0, _terr_cells - 1)
		var gz0 := clampi(int(floor((lo.y - _terr_origin.z) / step)), 0, _terr_cells - 1)
		var gz1 := clampi(int(ceil((hi.y - _terr_origin.z) / step)), 0, _terr_cells - 1)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var zone := RespawnZone.new()
		zone.name = "RavineWater_%d" % ri
		zone.backoff_m = spec.z
		var depth_scale := maxf(water_y - float(_sampler._floors.get(ri, water_y - 3.0)), 1.0)
		# Semintele: celulele sub apa care tin de rapa (in interval, pe latura
		# ei). Apoi UMPLERE pe vecini, oriunde terenul e tot sub apa: fara ea,
		# marginea intervalului taia suprafata drept, cu apa "in aer" deasupra
		# unui fund care continua sa coboare (prima captura de pe Devkund).
		# Asa malul iese acolo unde terenul chiar urca peste apa.
		var seeds: Array[Vector2i] = []
		for gz in range(gz0, gz1 + 1):
			for gx in range(gx0, gx1 + 1):
				if _cell_lowest(gx, gz) >= water_y:
					continue
				var cx := _terr_origin.x + (float(gx) + 0.5) * step
				var cz := _terr_origin.z + (float(gz) + 0.5) * step
				var ci := _closest_baked_index(Vector3(cx, water_y, cz))
				if TrackSideSampler._ring_window(_dists[ci] / total, r.x, r.y, 0.0001) <= 0.0:
					continue
				if not is_zero_approx(r.w) and signf(r.w) != _sampler._side_sign_at(ci, cx, cz):
					continue
				seeds.append(Vector2i(gx, gz))
		# `fill_circle` (optional, din stilul apei): (x, z, raza) in lume. Apa nu
		# iese din cerc: o umplere fara el scurge lacul de platou peste toata
		# valea de dedesubt cand marginea bazinului are o singura bresa.
		var circ := Vector3(0.0, 0.0, -1.0)
		var st_c := _water_style_of_ravine(ri)
		if st_c >= 0:
			var cv: Variant = _water_styles()[st_c].get("fill_circle", null)
			if cv is Vector3:
				circ = cv as Vector3
		if circ.z > 0.0:
			var kept: Array[Vector2i] = []
			for sd in seeds:
				var sx := _terr_origin.x + (float(sd.x) + 0.5) * step
				var sz := _terr_origin.z + (float(sd.y) + 0.5) * step
				if Vector2(sx - circ.x, sz - circ.y).length() <= circ.z:
					kept.append(sd)
			seeds = kept
		var filled := {}
		var queue := seeds.duplicate()
		for c0 in seeds:
			filled[c0] = true
		# `side_lock` (optional, din stilul apei): umplerea NU trece pe cealalta
		# parte a soselei fata de latura rapei. Fara el, un lac aflat langa o
		# alta rapa sapata (Vidraru pe stanga, hau-ul pe dreapta) se varsa prin
		# celulele de la marginea coronamentului si acoperea hau-ul la +7,5.
		var side_lock := false
		# `fill_window` (optional): apa doar pe celulele al caror punct de sosea
		# cel mai apropiat e in intervalul rapei - o rapa de legatura (Oltul la
		# trecerea la nivel) nu are voie sa inunde bazinele vecinilor, care au
		# alta cota a apei.
		var window_lock := false
		var st_i := _water_style_of_ravine(ri)
		if st_i >= 0:
			var stw: Dictionary = _water_styles()[st_i]
			window_lock = bool(stw.get("fill_window", false))
			if not is_zero_approx(r.w):
				side_lock = bool(stw.get("side_lock", false))
		while not queue.is_empty():
			var cur: Vector2i = queue.pop_back()
			for dv: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb := cur + dv
				if filled.has(nb) or nb.x < 0 or nb.y < 0 						or nb.x >= _terr_cells or nb.y >= _terr_cells:
					continue
				if _cell_lowest(nb.x, nb.y) >= water_y:
					continue
				if circ.z > 0.0:
					var cx2 := _terr_origin.x + (float(nb.x) + 0.5) * step
					var cz2 := _terr_origin.z + (float(nb.y) + 0.5) * step
					if Vector2(cx2 - circ.x, cz2 - circ.y).length() > circ.z:
						continue
				if side_lock or window_lock:
					var nx := _terr_origin.x + (float(nb.x) + 0.5) * step
					var nz := _terr_origin.z + (float(nb.y) + 0.5) * step
					var nci := _closest_baked_index(Vector3(nx, water_y, nz))
					if side_lock and signf(r.w) != _sampler._side_sign_at(nci, nx, nz):
						continue
					if window_lock and TrackSideSampler._ring_window(
							_dists[nci] / total, r.x, r.y, 0.0001) <= 0.0:
						continue
				filled[nb] = true
				queue.append(nb)
		var wet := 0
		var zone_cells := {} # celula uda -> fundul cutiei ei de repunere
		for cell: Vector2i in filled:
			var gx := cell.x
			var gz := cell.y
			var h := [_terr_heights[gz * row + gx], _terr_heights[gz * row + gx + 1],
				_terr_heights[(gz + 1) * row + gx], _terr_heights[(gz + 1) * row + gx + 1]]
			var lowest: float = h.min()
			var cx := _terr_origin.x + (float(gx) + 0.5) * step
			var cz := _terr_origin.z + (float(gz) + 0.5) * step
			if _channel_water_covers(Vector3(cx, water_y, cz)):
				continue
			if _ravine_wet.has(cell):
				continue # alta rapa a umplut-o deja
			wet += 1
			_ravine_wet[Vector2i(gx, gz)] = water_y
			var corners: Array[Vector3] = [
				Vector3(_terr_origin.x + gx * step, water_y, _terr_origin.z + gz * step),
				Vector3(_terr_origin.x + (gx + 1) * step, water_y, _terr_origin.z + gz * step),
				Vector3(_terr_origin.x + gx * step, water_y, _terr_origin.z + (gz + 1) * step),
				Vector3(_terr_origin.x + (gx + 1) * step, water_y, _terr_origin.z + (gz + 1) * step)]
			for k: int in [0, 1, 2, 1, 3, 2]:
				var t := clampf((water_y - float(h[k])) / depth_scale, 0.0, 1.0)
				st.set_color(_sea_color(t * SEA_NEAR_DEPTH))
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(corners[k] - global_position)
			zone_cells[cell] = lowest - 6.0
		_add_merged_zone_boxes(zone, zone_cells, water_y - 0.6)
		if wet == 0:
			zone.free()
			push_warning("custom_ravine_water: rapa %d n-are nicio celula sub %.1f" % [ri, water_y])
			continue
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "RavineWaterSurface_%d" % ri
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		add_child(zone)


## Cutiile [RespawnZone] de sub apa rapelor, UNITE in dreptunghiuri.
##
## Inainte era o cutie pe celula de teren: pe Ha Long golful are 8.037 de
## celule ude, deci o singura Area3D cu 8.037 de forme — 85% din toate formele
## de coliziune ale pistei (9.463, fata de ~700 pe Carrara si San Francisco).
## Pe telefon (11 dec 2026) pasul de fizica ajunsese la 12 ms, deci doi pasi pe
## cadru si 31-39 fps cu 142-255 desene. Pe desktop pasul pe Ha Long era 11 ms
## fata de 6,4-7 ms pe Carrara/SF (`tools/ProbeHitch.tscn --census`).
##
## Amprenta e EXACT aceeasi (unirea celulelor ude), plafonul acelasi (0,6 m sub
## apa); doar fundul e cel mai de jos din dreptunghi — sub teren, unde oricum nu
## ajunge nimic. Unirea e lacoma: fasii pe randuri, apoi fasiile identice de pe
## randuri consecutive se lipesc pe verticala.
func _add_merged_zone_boxes(zone: Node3D, cells: Dictionary, top: float) -> void:
	if cells.is_empty():
		return
	var step := _terr_step
	var rows := {} # gz -> [gx sortate]
	for c: Vector2i in cells:
		if not rows.has(c.y):
			rows[c.y] = []
		(rows[c.y] as Array).append(c.x)
	# Fasiile fiecarui rand: (gx0, gx1) -> fundul minim.
	var open := {} # Vector2i(gx0, gx1) -> [gz0, gz1, bottom]
	var done: Array = []
	var gzs := rows.keys()
	gzs.sort()
	for gz: int in gzs:
		var xs: Array = rows[gz]
		xs.sort()
		var runs := {}
		var a: int = xs[0]
		var prev: int = xs[0]
		for k in range(1, xs.size() + 1):
			var x: int = xs[k] if k < xs.size() else -999999
			if x == prev + 1:
				prev = x
				continue
			var lo := INF
			for gx in range(a, prev + 1):
				lo = minf(lo, float(cells[Vector2i(gx, gz)]))
			runs[Vector2i(a, prev)] = lo
			a = x
			prev = x
		var next_open := {}
		for key: Vector2i in runs:
			if open.has(key) and int(open[key][1]) == gz - 1:
				var r: Array = open[key]
				next_open[key] = [r[0], gz, minf(float(r[2]), float(runs[key]))]
				open.erase(key)
			else:
				next_open[key] = [gz, gz, runs[key]]
		for key: Vector2i in open:
			done.append([key, open[key]])
		open = next_open
	for key: Vector2i in open:
		done.append([key, open[key]])
	for d: Array in done:
		var xr: Vector2i = d[0]
		var zr: Array = d[1]
		var bottom := float(zr[2])
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var w := float(xr.y - xr.x + 1) * step
		var l := float(int(zr[1]) - int(zr[0]) + 1) * step
		box.size = Vector3(w, top - bottom, l)
		shape.shape = box
		var cx := _terr_origin.x + float(xr.x) * step + w * 0.5
		var cz := _terr_origin.z + float(int(zr[0])) * step + l * 0.5
		shape.position = Vector3(cx, (top + bottom) * 0.5, cz) - global_position
		zone.add_child(shape)


## Cati metri de sosea mai sunt, pe ruta principala, de la indexul dat pana la
## buza de lansare a urmatorului canal cu saritura — sau -1 daca nu e niciuna
## in `within_m`. O citeste traficul ([TrafficController]): un tuk-tuk la
## viteza lui de croaziera n-ar trece niciun gol, deci isi ia elan inainte.
func jump_lip_ahead(idx: int, within_m: float) -> float:
	var n := baked.size()
	if n == 0 or _channels.is_empty():
		return -1.0
	var total := _dists[n]
	var best := -1.0
	for ch in _channels:
		if not bool(ch.get("jump", false)) or bool(ch.get("ford", false)):
			continue
		var near_i: int = ch["near"]
		var d := fposmod(_dists[near_i] - _dists[((idx % n) + n) % n], total)
		if d <= within_m and (best < 0.0 or d < best):
			best = d
	return best


## Un punct cade pe suprafata de apa a unui canal (nu vad, nu groapa)?
func _cell_lowest(gx: int, gz: int) -> float:
	var row := _terr_cells + 1
	return minf(minf(_terr_heights[gz * row + gx], _terr_heights[gz * row + gx + 1]),
		minf(_terr_heights[(gz + 1) * row + gx], _terr_heights[(gz + 1) * row + gx + 1]))


func _channel_water_covers(pos: Vector3) -> bool:
	for ch in _channels:
		if bool(ch.get("ford", false)) or bool(ch.get("pit", false)) \
				or bool(ch.get("dry", false)):
			continue
		if float(ch.get("water_y_drop", -1.0)) < 0.0:
			continue
		var o: Vector3 = ch["origin"]
		var d := Vector2(pos.x - o.x, pos.z - o.z)
		if absf(d.dot(ch["along2"])) > float(ch["reach"]):
			continue
		if absf(d.dot(ch["across2"])) \
				> float(ch["water_half"]) + float(ch["bank"]) * 0.5:
			continue
		return true
	return false


## Cata APA are efectiv un canal, in metri.
##
## NU e `depth`: aia e cat de adanc s-a SAPAT sub cota soselei. Apa sta la
## `water_y_drop` sub aceeasi cota, deci grosimea stratului e diferenta lor.
## Un parau sapat 18 m cu apa la 15 m are 3 m de apa — si dupa cei 3 m se
## normalizeaza culoarea, altfel gradientul de adancime nu se vede deloc.
func _channel_water_depth(ch: Dictionary) -> float:
	if bool(ch.get("ford", false)):
		# La vad stratul de pe banda e cel care da scara culorii: cativa
		# decimetri. Cu `depth - drop` (3.4 + 0.3) apa de 30 cm ar intra in
		# gradient ca 8 % — adica spuma alba pe tot vadul.
		return maxf(TrackSideSampler.FORD_BED_SINK
			+ float(ch.get("water_over_road", 0.3)), 0.3)
	return maxf(float(ch["depth"]) - float(ch.get("water_y_drop", 0.0)), 0.5)


## Cota LUCIULUI de apa de la (pos.x, pos.z), sau -INF unde nu e apa.
##
## Pentru masina (stropul de intrare, spray-ul de la roti — vezi
## Car._update_water): raspunde la „e apa aici, si cat de sus?". Doua surse,
## aceleasi ca in _build_water: canalele cu apa proprie (parau de munte, vad)
## si marea/lacul temei. Nu spune daca masina e SUB luciu — asta o decide
## masina din cota rotilor ei.
##
## Ieftin cu buna stiinta: cutii pe canale, si pentru mare un prag pe cota
## inainte sa intrebe sampler-ul (`ground_y` e o medie Shepard peste toate
## punctele coapte, deci nu se apeleaza la fiecare tick pentru cinci masini).
## Sampler-ul e intrebat doar cand punctul e deja sub nivelul marii — pe o
## sosea normala nu se intampla niciodata, in apa e exact intrebarea corecta:
## grila de tarm exista doar unde terenul e sub cota marii, deci aceeasi
## regula decide si ce se randeaza, si ce e „apa" pentru fizica.
func water_level_at(pos: Vector3) -> float:
	var best := -INF
	for ch in _channels:
		if bool(ch.get("pit", false)) or bool(ch.get("dry", false)):
			continue
		var drop := float(ch.get("water_y_drop", -1.0))
		if drop < 0.0 and not bool(ch.get("ford", false)):
			continue # la nivelul marii — il acopera testul de mare de mai jos
		var o: Vector3 = ch["origin"]
		var d := Vector2(pos.x - o.x, pos.z - o.z)
		if absf(d.dot(ch["along2"])) > float(ch["reach"]):
			continue
		if absf(d.dot(ch["across2"])) \
				> float(ch["water_half"]) + float(ch["bank"]) * 0.5:
			continue
		best = maxf(best, o.y - drop)
	if not _ravine_wet.is_empty() and _terr_step > 0.0:
		var cell := Vector2i(int(floor((pos.x - _terr_origin.x) / _terr_step)),
			int(floor((pos.z - _terr_origin.z) / _terr_step)))
		if _ravine_wet.has(cell):
			best = maxf(best, float(_ravine_wet[cell]))
	if theme_flag("water", false) and not is_frozen() \
			and _sampler != null and not baked.is_empty():
		var sea_y := _sampler.mean_road_y() + sea_level_offset
		if sea_y > best and pos.y < sea_y + 1.5 \
				and _sampler.ground_y(pos.x, pos.z) < sea_y:
			best = sea_y
	return best


## Culoarea STROPILOR de apa: spuma temei (alb rupt tras spre apa mica prin
## `water_foam_mix`), aceeasi din care e facuta si banda de tarm. Pe recif e
## alb-turcoaz, pe un vad de namol e crem-maroniu — stropii sunt din apa in
## care ai intrat, nu din alta.
##
## In sRGB, nu liniar: materialul particulelor citeste culoarea ca sRGB
## (`vertex_color_is_srgb`, vezi Car._puff_mesh), iar `water_tint` intoarce
## liniar. Prima sonda a dat stropi (0.22, 0.16, 0.11) — un brun aproape negru,
## invizibil pe namol (ProbeSplash, prima rulare).
##
## `pos`: pe temele cu doua rauri (`water_split`, dreapta din shader) stropul
## ia culoarea raului in care ai intrat — turcoaz pe vadul Mara, laptos pe
## lacul de soda.
func water_splash_color(pos: Vector3 = Vector3.ZERO) -> Color:
	var dim := clampf(float(theme_flag("water_dim", 1.0)), 0.0, 1.0)
	var slot: int = theme_flag("water_shallow_slot", Palette.REEF_SHALLOW)
	var mul_key := "water_mul"
	var desat_key := "water_desat"
	if float(theme_flag("water_split", 0.0)) > 0.0:
		var sdir: Vector2 = theme_flag("water_split_dir", Vector2(1.0, 0.0))
		var sd := Vector2(pos.x, pos.z).dot(sdir.normalized()) 			- float(theme_flag("water_split_offset", 0.0))
		if sd > 0.0:
			slot = theme_flag("water_b_shallow_slot", slot)
			mul_key = "water_b_mul"
			desat_key = "water_b_desat"
	var shallow := water_tint(slot, dim, mul_key, desat_key)
	# Cel mult 40% apa in strop: stropii sunt spuma (aer + apa), deci mai
	# deschisi decat luciul chiar si pe un rau de namol.
	var mix_k := clampf(float(theme_flag("water_foam_mix", 0.35)) * 0.4, 0.0, 0.4)
	return water_tint(Palette.FOAM_WHITE, dim).lerp(shallow, mix_k).linear_to_srgb()


## Cati metri INAINTE de buza e repus cine cade in canal.
##
## Nu cei 14 m impliciti ai lui RespawnZone: golul se trece cu ~24 m/s, iar
## repunerea porneste de la 9. De la 14 m de trambulina nu ajungi la viteza,
## cazi din nou, si bucla aia tine masina in apa toata cursa (vazut pe Alpii,
## la paraul vaii). Aceeasi cifra si acelasi motiv ca LiftBridgeHazard.FALL_BACKOFF.
##
## Nu mai mult: la 150 m ProbeRace pe Alpii dadea MAI multe repuneri (17-18
## fata de 8-10 pe aceleasi seed-uri) — repus inainte de virajul dinaintea
## dreptei, AI-ul il ia cu frana si ajunge la trambulina mai incet decat cel
## repus la 70 m, care sta pe dreapta finala cu pedala la fund.
const CHANNEL_FALL_BACKOFF: float = 70.0
## Cota ECHIVALENTA a apei intr-o albie uscata (`TrackChannel.dry`), masurata
## de la fundul albiei in sus. Albia n-are apa, dar plasa ei de cadere se
## calculeaza din cota apei ([method _build_channel_respawn]: plafonul sta 0.6 m
## sub ea). 3 m = stratul de apa al paraului de munte masurat pe Alpi/Chasm
## (adancime 18, apa la 15), deci zona incepe la 2.4 m peste fund: destul de
## sus ca o masina cazuta pe nisip sa fie prinsa, destul de jos ca sa nu
## atinga nimic din ce circula pe mal.
const CHANNEL_DRY_SURFACE_M: float = 3.0

## Cine rateaza saritura peste canal cade in apa si e repus pe traseu.
##
## Acelasi tipar ca plasa de sub creasta de fly-off si ca volumul de mare:
## un [RespawnZone] sub suprafata, destul de jos cat stropul de la intrare sa
## apuce sa se vada, si destul de lat cat sa prinda si pe cine cade oblic.
## Cu spatiu de ELAN in fata (CHANNEL_FALL_BACKOFF), nu doar repus pe buza.
func _build_channel_respawn(ch: Dictionary, water_y: float) -> void:
	var o: Vector3 = ch["origin"]
	var along: Vector3 = ch["along"]
	var top := water_y - 0.6
	var bottom := water_y - float(ch["depth"]) - 6.0
	var zone := RespawnZone.new()
	zone.name = "ChannelFall_%s" % String(ch.get("label", "canal"))
	zone.backoff_m = CHANNEL_FALL_BACKOFF
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var width: float = (float(ch["water_half"]) + float(ch["bank"]) * 0.5) * 2.0
	box.size = Vector3(width, top - bottom, float(ch["reach"]) * 2.0)
	shape.shape = box
	zone.add_child(shape)
	zone.transform = Transform3D(
		Basis.looking_at(along, Vector3.UP),
		Vector3(o.x, (top + bottom) * 0.5, o.z) - global_position)
	add_child(zone)


## Largul: doua triunghiuri. Nu are nevoie de mai mult.
func _sea_far_on() -> bool:
	return bool(theme_flag("sea_far", true))


func _build_sea_far(root: Node3D, sea_y: float) -> void:
	# `sea_far` (implicit true) = exista larg deschis dincolo de tarm. Pe o
	# insula placa asta sta oricum sub teren si nu se vede. Pe Serengeti apa e
	# un RAU intr-un bazin de crater: albia are 0.03-0.63 m adancime pe o banda
	# de ~50 m (masurat, x -99..-51 la z=165), iar restul bazinului e o tava
	# plata la y ~ 0, adica DOAR 1.05 m peste sea_y. Cvadrilaterul de larg n-are
	# niciun test de adancime, deci iesea prin toata tava si umplea jumatate de
	# cadru cu o campie gri — exact ce se vedea in C_r2_ab_nosea.png (cu Sea
	# stins drumul trece uscat pana la orizont). SeaNear ramane si deseneaza
	# raul, fiindca el chiar testeaza adancimea per celula.
	if not _sea_far_on():
		return
	var c := _centroid()
	var h := SEA_FAR_EXTENT * 0.5
	var y := sea_y - SEA_FAR_DROP
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deep := water_tint(Palette.SEA_DEEP)
	if is_frozen():
		deep = _ice_color(SEA_NEAR_DEPTH)
	# Alfa 1.0 = ADANCIMEA maxima (vezi _sea_color), nu opacitate. Placa asta e
	# largul, deci sta la capatul rampei de culoare.
	#
	# Aici a fost o capcana care merita scrisa. Cat timp alfa purta amplitudinea
	# valurilor, linia asta era `deep.a = 0.0`, cu motivul "largul are 4 varfuri
	# pe 2.4 km, deplasati ar legana toata placa marii". Corect atunci — dar sub
	# semantica noua, 0 inseamna ADANCIME ZERO, adica linia apei: toata marea
	# deschisa se randa cu culoarea de nisip ud si acoperita de spuma. Nimic
	# n-ar fi semnalat-o, fiindca linia se compileaza si merge.
	#
	# Cu anvelopa reconstituita din adancime, intentia veche se pastreaza
	# singura: la adancime 1.0 anvelopa e zero, deci largul tot nu se leagana.
	deep.a = 1.0
	var corners := [
		Vector3(c.x - h, y, c.z - h), Vector3(c.x + h, y, c.z - h),
		Vector3(c.x - h, y, c.z + h), Vector3(c.x + h, y, c.z + h),
	]
	for tri: Array in [[0, 1, 2], [1, 3, 2]]:
		for ci: int in tri:
			st.set_color(deep)
			st.set_normal(Vector3.UP)
			st.add_vertex(corners[ci])
	var inst := MeshInstance3D.new()
	inst.name = "SeaFar"
	inst.mesh = st.commit()
	inst.material_override = _water_material()
	root.add_child(inst)


## Zona de tarm: doar celulele care chiar au apa deasupra lor.
##
## Celulele complet uscate se SAR, din doua motive care conteaza amandoua:
## triunghiuri economisite, si — mai important — fara ele n-ar exista z-fighting
## intre apa si nisip pe toata suprafata insulei.
func _build_sea_near(root: Node3D, sea_y: float) -> void:
	var c := _centroid()
	# Aceeasi intindere ca terenul: dincolo preia cvadrilaterul de larg.
	var size := _world_extent()
	# Cat de fin e conturul malului. SEA_CELL (9.5 m) e calibrat pe o laguna cu
	# plaja: acolo apa se termina pe nisip in panta, deci muchia grilei nu se
	# vede. Pe un chei apa se termina in ZID, iar celula de 9.5 m devine chiar
	# forma malului: masurat pe captura rundei 5, linia apei era o SCARA de
	# trepte in unghi drept de ~30x18 px, nu o muchie. In diorama malul e o
	# dreapta neta de-a lungul cheiului. Se plateste in triunghiuri (patratic),
	# de aceea e cheie de tema si nu o constanta coborata pentru toata lumea.
	var cell := maxf(float(theme_flag("water_cell", SEA_CELL)), 1.0)
	var cells := int(round(size / cell))
	var step := size / float(cells)
	var origin := c - Vector3(size * 0.5, 0, size * 0.5)

	# Adancimea in fiecare nod al grilei, calculata O SINGURA DATA: ground_y e
	# o interpolare Shepard peste toate punctele coapte, adica departe de
	# gratuita. Cu 81x81 = 6561 de apeluri in loc de 4 per celula.
	var depth: Array[float] = []
	depth.resize((cells + 1) * (cells + 1))
	for gz in cells + 1:
		for gx in cells + 1:
			var wx := origin.x + float(gx) * step
			var wz := origin.z + float(gz) * step
			depth[gz * (cells + 1) + gx] = sea_y - _sampler.ground_y(wx, wz)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var emitted := 0
	for gz in cells:
		for gx in cells:
			var i00 := gz * (cells + 1) + gx
			var idx := [i00, i00 + 1, i00 + cells + 1, i00 + cells + 2]
			var d_max := -INF
			var d_min := INF
			var wet := 0
			for k: int in idx:
				d_max = maxf(d_max, depth[k])
				d_min = minf(d_min, depth[k])
				if depth[k] > 0.0:
					wet += 1
			if d_max <= 0.0:
				continue # uscat pe tot patratul
			# MAJORITATEA colturilor sub linia apei, nu doar unul.
			#
			# Celula se deseneaza INTREAGA si PLANA, la cota `sea_y`. Cu
			# pragul vechi (`d_max > 0.0`) era de ajuns un singur colt sub
			# apa ca sa se emita tot patratul de `cell` metri — iar pe un mal
			# in panta coltul din albie tragea dupa el restul patratului,
			# peste uscat. Masurat pe Serengeti inainte de fix: din 376 de
			# triunghiuri emise, 113 (30%) stateau peste teren USCAT, adica
			# o pelicula plana taiata drept peste nisip, prin care masina
			# trecea — raportat de la volan in ZoneG (fundul craterului).
			#
			# De ce nu se vedea in editor: SeaNear se construieste la rulare
			# (`_build_sea_near`), deci scena nu-l contine.
			#
			# De ce nu s-a vazut pe pistele cu mare: acolo malul coboara
			# repede si celula urmatoare e oricum apa, deci franjurul de o
			# celula cade sub linia de plaja. Pe Serengeti apa e un rau de
			# 0,03-0,63 m intr-un bazin aproape plat, deci franjurul ramane
			# in aer deasupra tavii.
			#
			# DAR doar unde nu exista larg (`sea_far` false, adica Serengeti).
			# Pe o pista cu mare, sub toata grila sta placa SeaFar, la cateva
			# cm sub `sea_y`, colorata cu adancimea MAXIMA. O celula de franjur
			# sarita lasa o gaura in apa de mal, iar prin ea se vede SeaFar
			# peste nisipul de sub linia apei: un PATRAT albastru inchis, cu
			# muchii drepte, chiar langa laguna turcoaz (raportat de
			# dezvoltator pe Okinawa: „se vad patrate in apa"; atribuit cu
			# --hide=SeaFar, patratul devine nisip). Acolo franjurul e
			# inofensiv: partea lui uscata sta SUB terenul care urca peste
			# `sea_y`, deci testul de adancime o ascunde.
			if wet < 3 and not _sea_far_on():
				continue # doar un colt/o muchie uda: franjur peste mal
			if d_min > SEA_NEAR_DEPTH:
				continue # larg curat — il acopera cvadrilaterul de dedesubt
			var pos := [
				Vector3(origin.x + float(gx) * step, sea_y,
					origin.z + float(gz) * step),
				Vector3(origin.x + float(gx + 1) * step, sea_y,
					origin.z + float(gz) * step),
				Vector3(origin.x + float(gx) * step, sea_y,
					origin.z + float(gz + 1) * step),
				Vector3(origin.x + float(gx + 1) * step, sea_y,
					origin.z + float(gz + 1) * step),
			]
			for tri: Array in [[0, 1, 2], [1, 3, 2]]:
				for k: int in tri:
					st.set_color(_sea_color(depth[idx[k]]))
					st.set_normal(Vector3.UP)
					st.add_vertex(pos[k])
			emitted += 1
	if emitted == 0:
		return
	var inst := MeshInstance3D.new()
	inst.name = "SeaNear"
	inst.mesh = st.commit()
	inst.material_override = _water_material()
	root.add_child(inst)


## Cat de saturata iese apa fata de cat a fost autorata.
##
## Environment.adjustment_saturation e 1.18 pe TOATA imaginea. Suprafetele
## aproape nesaturate abia se misca sub el — de-asta nisipul si asfaltul n-au
## avut niciodata problema asta. Apa e insa cea mai saturata suprafata mare din
## cadru, deci acolo se vede: masurat pe recif, #54BFB8 autorat iesea #4DD4CE,
## adica verdele si albastrul cu +21 si +22 peste tinta, in timp ce rosul era la
## -7. Nu e o eroare de luminozitate (aia s-ar fi vazut pe toate trei canalele),
## e chiar saturatia.
const WATER_SATURATION_FIX: float = 1.18

## Pasul de iluminare pe care shaderul unshaded il SARE.
##
## Orice alta suprafata din lume isi inmulteste albedo-ul cu lumina inainte de
## tonemap. Apa nu (vezi water.gdshader: unshaded, deliberat). Diferenta se
## masoara: dupa corectia de saturatie, reciful si largul ieseau amandoua cu
## ~+19/255 UNIFORM pe toate trei canalele — adica exact luminozitate in plus,
## nu nuanta gresita.
##
## Valoarea vine din masuratoare, nu din formula: 0.87 e raportul dintre tinta
## si masurat pe cele doua zone. Daca se schimba tonemap-ul, expunerea sau
## ripple_strength din shader, se REIA masuratoarea:
##   godot --path . res://tools/Snapshot.tscn -- --track=1 --size=300
## si se compara largul cu #2E5F6B, reciful cu #54BFB8.
const WATER_GAIN: float = 0.87


## Culoarea unei ape, pregatita pentru vertex colors.
##
## Doua corectii, amandoua din masuratoare:
##
## 1. DESATURARE cu WATER_SATURATION_FIX — compenseaza exact multiplicatorul
##    global din Environment, ca pixelul final sa cada pe culoarea din paleta.
##
## 2. srgb_to_linear — obligatorie fiindca shaderul apei e unshaded. Un vertex
##    color e citit ca LINIAR; restul lumii scapa fara conversie doar pentru ca
##    e ILUMINATA, iar inmultirea cu lumina readuce valorile in interval. Apa nu
##    are pasul ala. Masurat fara conversie: largul iesea #86C2CB in loc de
##    #2E5F6B, cu 95/255 peste tinta pe fiecare canal — turcoaz palid in loc de
##    mare adanca.
##
## S-a incercat si varianta "apa iluminata, fara conversie", ca sa fie o singura
## conventie in proiect. Nu merge: culorile INCHISE hranite ca liniare se umfla
## prea tare, iar lumina de aici (soare 1.5 + ambient) nu le mai coboara —
## marea iesea palida. Terenul nu are culori inchise, de-asta n-a semnalat
## nimeni pana acum.
## Desaturarea se face in jurul LUMINANTEI, nu in HSV.
##
## Prima incercare a fost `Color.from_hsv(h, s / 1.18, v)`. Nu e inversa
## operatiei: HSV pastreaza V, deci reducerea saturatiei urca doar canalele mici
## spre cel mare si INALBESTE culoarea. Masurat, eroarea reciful a crescut de la
## (-7, +21, +22) la (+21, +22, +24) — adica exact ce nu voiam.
## adjustment_saturation lucreaza in jurul luminantei, deci si compensarea
## trebuie sa faca la fel.
##
## `mul_key` alege TENTA. Exista fiindca Chongqing are doua rauri de nuante
## opuse pe acelasi luciu: o singura tenta globala nu poate servi si verdele
## (care are nevoie de albastru urcat) si brunul (pe care exact aia il face
## gri). Masurat cu tenta verde pe amandoua: Jialing saturatie 0.25, Yangtze
## 0.10 — adica nisip ud, nu apa noroioasa. Cheia lipsa se intoarce la
## "water_mul", deci temele cu un singur rau nu se schimba.
func water_tint(slot: int, gain: float = 1.0,
		mul_key: String = "water_mul",
		desat_key: String = "water_desat",
		rgb: Color = Color(0.0, 0.0, 0.0, 0.0)) -> Color:
	# `rgb` (alfa > 0) bate slotul: culoarea tinta data direct, tot prin
	# calibrarea de mai jos (apele cu stil propriu, `custom_water_styles`).
	var c := Palette.color(slot) if rgb.a <= 0.0 else rgb
	var lum := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	# Doua chei de tema aplicate O DATA, aici, pe toate culorile apei (rampa,
	# spuma, glint — toate trec prin functia asta, deci raman in familie):
	#  - "water_desat" (0..1) trage culoarea spre luminanta EI, in jurul
	#    luminantei, exact invers fata de WATER_SATURATION_FIX. Chongqing:
	#    raurile de noapte sunt verde tulbure/maro noroios cu saturatie mica
	#    (brief §4), nu teal de recif.
	#  - "water_mul" — tenta multiplicativa (lumina de oras gri-verde), fara
	#    slot nou de paleta.
	# `desat_key` exista pentru acelasi motiv ca `mul_key`: cele doua rauri ale
	# Chongqing-ului nu suporta aceeasi desaturare. Masurat pe RUST_METAL
	# (91461E, saturatie 0.79): trecut prin water_desat 0.84 iese la 0.19 —
	# gri-maroniu, adica NOROI, exact verdictul criticului. Verdele are nevoie
	# de desaturarea mare (diorama: 0.18), brunul de una mica (diorama: 0.42).
	var desat := clampf(float(theme_flag(desat_key,
		theme_flag("water_desat", 0.0))), 0.0, 1.0)
	var mul: Color = theme_flag(mul_key, theme_flag("water_mul", Color.WHITE))
	var k := (1.0 - desat) / WATER_SATURATION_FIX
	# `gain` se aplica in sRGB, INAINTE de conversie: e „cata lumina cade pe
	# apa" pe o tema de noapte (water_dim), si trebuie sa citeasca perceptual.
	# Un darkened() dupa conversie (in liniar) la 0.3 iesea 58% luminozitate
	# pe ecran — apa de amiaza cu putin fum, nu rau de noapte (masurat r2).
	return Color(
		(lum + (c.r - lum) * k) * WATER_GAIN * gain * mul.r,
		(lum + (c.g - lum) * k) * WATER_GAIN * gain * mul.g,
		(lum + (c.b - lum) * k) * WATER_GAIN * gain * mul.b).srgb_to_linear()


## Culoarea unui varf dupa cata apa are sub el.
##
## Spuma e GEOMETRIE, nu depth fade: banda de varfuri unde apa abia acopera
## tarmul primeste foam_white. Un depth fade ar fi cerut DEPTH_TEXTURE, adica
## un pas de citire a adancimii pe fiecare pixel de apa — pe mobil, exact
## genul de cost pe care nu-l vede nicio garda din proiect.
func _sea_color(d: float) -> Color:
	if is_frozen():
		return _ice_color(d)
	# Sloturile vin din TEMA, nu fix din paleta recifului. Pana la paraul din
	# Alpii singura apa din joc era laguna Okinawei, deci recif+larg era o
	# alegere buna; pe un parau de munte, insa, aceleasi doua culori dadeau o
	# lagunca turcoaz intre brazi — se vede in snapshots/alpii.png de la prima
	# randare. Apa rece nu e apa calda cu alt cer deasupra.
	# Aceeasi "lumina" de tema ca in _water_material (water_dim).
	var dim := clampf(float(theme_flag("water_dim", 1.0)), 0.0, 1.0)
	var reef := water_tint(theme_flag("water_shallow_slot",
		Palette.REEF_SHALLOW), dim)
	# Aceleasi trepte de lumina ca in _water_material — promisiunea "doua surse
	# de adevar pentru culoarea apei s-ar desincroniza la prima tema noua" se
	# aplica si aici.
	var deep := water_tint(theme_flag("water_deep_slot",
		Palette.SEA_DEEP), dim * float(theme_flag("water_deep_gain", 1.0)))
	# Spuma NU e alb curat, ci alb spart cu recif.
	#
	# La FOAM_WHITE pur, banda de tarm citea ca zapada, nu ca sparger de val —
	# si o citea lat, fiindca varfurile USCATE ale celulelor de mal sunt tot
	# spuma si isi intind culoarea peste toata celula prin interpolare.
	# Cat de mult trage spuma spre culoarea apei mici. 0.35 (implicitul, adica
	# toate temele de pana la Serengeti) e sparger de val pe recif: alb rupt cu
	# turcoaz. Un VAD de savana n-are spuma — apa de 30 cm peste namol e tot
	# namol, doar mai deschis fiindca se vede fundul. Cu 0.35 pe Serengeti,
	# toata panza vadului (adancime sub SEA_FOAM_DEPTH, deci NUMAI banda de
	# spuma) iesea alb-gri: un cearsaf peste rau, masurat pe C_r1_apa4.png.
	var foam := water_tint(Palette.FOAM_WHITE, dim).lerp(reef,
		clampf(float(theme_flag("water_foam_mix", 0.35)), 0.0, 1.0))
	var c: Color
	if d <= 0.0:
		c = foam # varf uscat al unei celule de mal
	elif d < SEA_FOAM_DEPTH:
		c = foam.lerp(reef, d / SEA_FOAM_DEPTH)
	elif d < SEA_REEF_DEPTH:
		c = reef
	else:
		c = reef.lerp(deep, clampf(
			(d - SEA_REEF_DEPTH) / (SEA_NEAR_DEPTH - SEA_REEF_DEPTH), 0.0, 1.0))
	# Alfa = ADANCIMEA normalizata, NU transparenta: materialul e opac, iar
	# shaderul v2 citeste COLOR.a ca sa evalueze rampa de culoare PER PIXEL —
	# interpolata pe varfuri la 9.5 m, rampa iesea in benzi (issue #99).
	#
	# Aici s-au ciocnit doua implementari paralele, si merita spus de ce a
	# castigat asta. Valurile de vertecsi (#122) foloseau tot COLOR.a, dar
	# pentru AMPLITUDINEA lor: zero la tarm (un val acolo deschide o fisura cu
	# terenul), zero spre larg (granita cu planul fix SeaFar), varf pe recif.
	# Adancimea e insa strict mai informativa — anvelopa aia e ea insasi o
	# functie de adancime, deci se poate reconstitui in shader din alfa plus un
	# singur prag (`wave_reef` = SEA_REEF_DEPTH / SEA_NEAR_DEPTH), pe cand
	# drumul invers nu exista: din amplitudine nu poti afla adancimea, fiindca
	# anvelopa urca si coboara, deci doua adancimi diferite dau acelasi numar.
	c.a = clampf(d / SEA_NEAR_DEPTH, 0.0, 1.0)
	return c


## Culoarea PLACII DE GHEATA dupa cata apa are sub ea (tema `frozen`).
##
## Aceeasi intrebare ca la `_sea_color`, alt raspuns: langa mal gheata e
## subtire si prinsa cu zapada (alb-albastrui), la larg e groasa si se vede
## adancul prin ea (turcoaz spre albastru inchis). Culorile sunt LITERALE, nu
## trecute prin `water_tint`: materialul e iluminat, nu unshaded, deci nu are
## nevoie nici de srgb_to_linear, nici de compensarea de saturatie.
func _ice_color(d: float) -> Color:
	# Terenul de langa drumul de gheata sta la ~15 cm sub placa (GROUND_DROP),
	# deci aproape toata gheata pe care o vezi din masina are "adancime" mica —
	# rampa trebuie sa ajunga la turcoaz repede, altfel lacul iese alb.
	# Se INMULTESC cu textura de clasa (turcoaz mediu, cu crapaturi si bule),
	# deci "alb" aici inseamna textura neatinsa, iar "adanc" o intuneca.
	var shore := Color(1.0, 1.0, 1.0)
	var thin := Color(0.92, 0.97, 0.98)
	var deep := Color(0.62, 0.80, 0.84)
	var c: Color
	if d < 0.12:
		c = shore.lerp(thin, clampf(d / 0.12, 0.0, 1.0))
	else:
		c = thin.lerp(deep, clampf((d - 0.12) / (SEA_REEF_DEPTH - 0.12), 0.0, 1.0))
	c.a = 1.0
	return c


var _ice_sheet_mat: StandardMaterial3D

## Materialul placii de gheata: opac, iluminat, culoare din vertex (adancime),
## granulatia stratului de detaliu al lumii peste, luciu mai mare decat orice
## sol. Unul singur pentru ambele mesh-uri, ca la apa.
func _ice_sheet_material() -> StandardMaterial3D:
	if _ice_sheet_mat != null:
		return _ice_sheet_mat
	# Luciu MIC: cu 0.28/0.75 soarele jos punea o pata alba cat jumatate de
	# ecran pe placa (masurat pe snapshot la frac 0.30, si tot acolo cu
	# 0.55/0.35). Gheata cu zapada suflata pe ea nu e oglinda.
	_ice_sheet_mat = _ice_class_material(Color.WHITE, 0.75, 0.2)
	_ice_sheet_mat.cull_mode = BaseMaterial3D.CULL_BACK
	return _ice_sheet_mat


## Materialul apei — UNUL SINGUR pentru ambele mesh-uri.
##
## Cache-ul nu e cosmetic: un ShaderMaterial per petec de apa ar strica
## raportul mesh-uri/materiale din tools/probe_decor.gd, adica exact garda de
## draw call-uri. Doua mesh-uri, un material, un draw call in plus fata de
## lumea de pe atlas.
var _water_mat: ShaderMaterial

func _water_material() -> ShaderMaterial:
	if _water_mat != null:
		return _water_mat
	_water_mat = _build_water_material({})
	return _water_mat


## Materialul unei ape cu STIL propriu (`custom_water_styles`): cache pe indexul
## stilului. Fara stil (-1) e materialul comun, exact ca inainte.
var _water_style_mats: Dictionary = {}

func _water_material_for_style(idx: int) -> ShaderMaterial:
	if idx < 0:
		return _water_material()
	if _water_style_mats.has(idx):
		return _water_style_mats[idx]
	var styles := _water_styles()
	var st: Dictionary = styles[idx] if idx < styles.size() else {}
	var m := _build_water_material(st)
	_water_style_mats[idx] = m
	return m


## STILURILE APELOR: fiecare e un Dictionary cu cheile de tema `water_*` pe care
## le suprascrie pentru UNA sau mai multe ape, plus selectorul:
##   "ravines": Array[int]  — indicii rapelor din [method _ravine_water]
##   "channels": bool       — apa canalelor (TrackChannel) primeste stilul
## Culorile se pot da direct (`water_shallow_rgb`, `water_deep_rgb`,
## `water_shore_rgb`: Color) in loc de slot de paleta. `water_wave_amp_k`
## inmulteste amplitudinea valurilor de vertecsi (0 = luciu fara hula).
## Gol (implicit) = toate apele folosesc materialul temei, bit-identic.
func _water_styles() -> Array[Dictionary]:
	return []


func _water_style_of_ravine(ri: int) -> int:
	var styles := _water_styles()
	for i in styles.size():
		var rl: Variant = styles[i].get("ravines", [])
		if rl is Array and (rl as Array).has(ri):
			return i
	return -1


func _water_style_of_channels() -> int:
	var styles := _water_styles()
	for i in styles.size():
		if bool(styles[i].get("channels", false)):
			return i
	return -1


## Cheie de tema, cu stilul apei deasupra. Stil gol => exact theme_flag.
func _wflag(style: Dictionary, key: String, fallback: Variant = null) -> Variant:
	if style.has(key):
		return style[key]
	return theme_flag(key, fallback)


## Culoarea unei trepte a apei: `rgb_key` (Color direct) bate slotul de paleta.
func _wtint(style: Dictionary, slot_key: String, rgb_key: String,
		fallback_slot: int, gain: float) -> Color:
	var rgb: Variant = style.get(rgb_key, null)
	if rgb is Color:
		return water_tint(fallback_slot, gain, "water_mul", "water_desat", rgb)
	return water_tint(_wflag(style, slot_key, fallback_slot), gain)


func _build_water_material(style: Dictionary) -> ShaderMaterial:
	var wm := ShaderMaterial.new()
	wm.shader = load("res://assets/shaders/water.gdshader") as Shader
	# Aceeasi textura pe care o foloseste deja stratul de detaliu al lumii —
	# zero VRAM in plus.
	wm.set_shader_parameter("ripple_tex", load(Palette.DETAIL_PATH))
	# v2 (issue #99): rampa de adancime per pixel, spuma animata, glint.
	# Culorile trec toate prin water_tint() — calibrarea ramane pe CPU, intr-un
	# singur loc. Intensitatile sunt kill-switch-uri: 0 = comportamentul v1,
	# de stins pe rand la profilarea pe device (M4).
	# Aceleasi sloturi ca in _sea_color, din acelasi motiv: doua surse de
	# adevar pentru culoarea apei s-ar desincroniza la prima tema noua.
	# Shaderul e UNSHADED (contractul #2): apa nu vede nici soarele, nici
	# ambientul, deci pe o tema de noapte ramane apa de amiaza daca nu i se
	# spune. `water_dim` e lumina pe care ar fi primit-o — se aplica pe toate
	# culorile, o data, aici si in _sea_color.
	var dim := clampf(float(_wflag(style, "water_dim", 1.0)), 0.0, 1.0)
	# "Cata lumina primeste" fiecare treapta a rampei, ca FACTOR peste dim.
	# Pana aici singurul mod de a face apa mai adanca sa arate mai adanca era
	# sa-i dai alt SLOT — adica alta nuanta. Pe o laguna de recif e corect
	# (turcoaz -> albastru), pe un rau tulbure nu: Yangtze-ul e aceeasi apa
	# maro si la mal si in mijloc, doar mai intunecata. Fara treptele astea,
	# "adanc" trebuia autorat cu o a doua culoare, iar amestecul dintre doua
	# familii de culoare pe acelasi luciu de apa iese OLIV (vezi runda 4).
	# Implicit 1.0 => exact comportamentul de dinainte pe toate pistele vechi.
	var deep_k := float(_wflag(style, "water_deep_gain", 1.0))
	var shore_k := float(_wflag(style, "water_shore_gain", 1.0))
	var shallow := _wtint(style, "water_shallow_slot", "water_shallow_rgb",
		Palette.REEF_SHALLOW, dim)
	var deep := _wtint(style, "water_deep_slot", "water_deep_rgb",
		Palette.SEA_DEEP, dim * deep_k)
	# Nisipul ud de la linia apei: nisipul de coral, intunecat putin — apa
	# uda nisipul inainte sa-l acopere. Slot de tema: un rau de noapte n-are
	# plaja crem la mal.
	var shore := _wtint(style, "water_shore_slot", "water_shore_rgb",
		Palette.CORAL_SAND, dim * shore_k).darkened(0.12)
	var foam := water_tint(Palette.FOAM_WHITE, dim).lerp(shallow, 0.35)
	wm.set_shader_parameter("ramp_strength", 1.0)
	wm.set_shader_parameter("shore_col", Vector3(shore.r, shore.g, shore.b))
	wm.set_shader_parameter("shallow_col",
		Vector3(shallow.r, shallow.g, shallow.b))
	wm.set_shader_parameter("deep_col", Vector3(deep.r, deep.g, deep.b))
	# Spuma, scanteierea si hula sunt chei de tema (implicitele = Okinawa):
	# un rau noroios sub burnita n-are nici spuma alba, nici soare de reflectat.
	wm.set_shader_parameter("foam_strength",
		float(_wflag(style, "water_foam", 0.75)))
	wm.set_shader_parameter("foam_col", Vector3(foam.r, foam.g, foam.b))
	wm.set_shader_parameter("glint_strength",
		float(_wflag(style, "water_glint", 0.55)))
	# SPRE soare: inversul directiei in care bat razele. Din aceeasi rotatie
	# ca lumina reala (theme "sun_rotation_deg"), ca scanteierea sa cada corect
	# si pe pistele care isi coboara soarele.
	var sun_rot := _sun_rotation_deg()
	var to_sun := -(Basis.from_euler(Vector3(
		deg_to_rad(sun_rot.x), deg_to_rad(sun_rot.y),
		deg_to_rad(sun_rot.z))) * Vector3.FORWARD)
	wm.set_shader_parameter("sun_dir", to_sun)
	# v3: creste de hula si trepte de adancime. Doua intrerupatoare, ambele in
	# lista de stins la profilarea pe device — crestele costa 2 sin + 2 pow,
	# treptele nu costa nimic (aceleasi esantioane).
	#
	# Directia hulei NU e aleatoare si nici legata de pista: bate dinspre soare,
	# adica dinspre partea din care si scanteierea vine. Doua directii diferite
	# ar fi dat o mare care sclipeste intr-o parte si curge in alta.
	wm.set_shader_parameter("crest_strength",
		float(_wflag(style, "water_crest", 0.85)))
	wm.set_shader_parameter("crest_dir",
		Vector2(to_sun.x, to_sun.z).normalized())
	wm.set_shader_parameter("band_strength",
		float(_wflag(style, "water_band", 0.60)))
	# --- v5 (runda 6). Trei chei de SUPRAFATA, nu de culoare. Motivul e masurat
	# si sta scris pe larg in water.gdshader: apa noastra avea 90% din pixeli
	# intre luminanta 22 si 26 si exact aceeasi valoare de la orizont pana in
	# prim-plan, in timp ce diorama are ecart intercuartilic de ~12 puncte si
	# isi dubleaza valoarea pe adancimea cadrului. Fara variatie de valoare pe
	# suprafata, orice reglaj de nuanta iese linoleum luminat.
	# Toate trei au implicitul = comportamentul de dinainte, deci Okinawa,
	# Baikal, Alpii si Stromboli nu se misca.
	wm.set_shader_parameter("facet_strength",
		float(_wflag(style, "water_facet", 0.0)))
	wm.set_shader_parameter("facet_count",
		float(_wflag(style, "water_facet_count", 5.0)))
	wm.set_shader_parameter("facet_scale",
		float(_wflag(style, "water_facet_scale", 0.10)))
	wm.set_shader_parameter("facet_wobble",
		float(_wflag(style, "water_facet_wobble", 0.35)))
	wm.set_shader_parameter("facet_warp",
		float(_wflag(style, "water_facet_warp", 0.22)))
	wm.set_shader_parameter("facet_ref",
		float(_wflag(style, "water_facet_ref", 0.0)))
	wm.set_shader_parameter("facet_near_max",
		float(_wflag(style, "water_facet_near", 2.5)))
	# RUNDA 11: marimea placii ceruta in PIXELI, nu printr-o distanta de
	# referinta. Vezi `facet_px` in shader — o distanta de calibrare nu poate fi
	# corecta si de pe cornisa (27 m peste apa) si de pe tablier (3.3 m).
	wm.set_shader_parameter("facet_px",
		float(_wflag(style, "water_facet_px", 0.0)))
	wm.set_shader_parameter("facet_px_max",
		float(_wflag(style, "water_facet_px_max", 32.0)))
	wm.set_shader_parameter("facet_gate",
		float(_wflag(style, "water_facet_gate", 0.0)))
	wm.set_shader_parameter("facet_aniso",
		float(_wflag(style, "water_facet_aniso", 1.0)))
	wm.set_shader_parameter("facet_aa",
		float(_wflag(style, "water_facet_aa", 0.5)))
	wm.set_shader_parameter("glint_aa",
		float(_wflag(style, "water_glint_aa", 0.0)))
	wm.set_shader_parameter("facet_b_gain",
		float(_wflag(style, "water_facet_b_gain", 1.0)))
	wm.set_shader_parameter("facet_calm",
		float(_wflag(style, "water_facet_calm", 1.0)))
	wm.set_shader_parameter("facet_lid",
		float(_wflag(style, "water_facet_lid", 1.0)))
	wm.set_shader_parameter("glint_graze_cap",
		float(_wflag(style, "water_glint_graze_cap", 1.0)))
	# Gradientul de perspectiva: cat de mult se deschide apa cand privirea cade
	# mai de sus pe ea. Implicit 1.0/1.0 = plat, ca pana acum.
	wm.set_shader_parameter("view_lo",
		float(_wflag(style, "water_view_lo", 1.0)))
	wm.set_shader_parameter("view_hi",
		float(_wflag(style, "water_view_hi", 1.0)))
	wm.set_shader_parameter("view_ref",
		float(_wflag(style, "water_view_ref", 0.22)))
	wm.set_shader_parameter("crest_shade",
		float(_wflag(style, "water_crest_shade", 0.12)))
	# LUCIUL RAZANT. Culoarea nu e un slot de paleta ci MEDIUL REFLECTAT: pe o
	# tema de noapte, ceata. Se ia de acolo tocmai ca sa nu se poata
	# desincroniza — daca cerul se schimba, si ce se oglindeste in apa se
	# schimba odata cu el.
	var fres := float(_wflag(style, "water_fresnel", 0.0))
	wm.set_shader_parameter("fresnel_strength", fres)
	if fres > 0.0:
		var fc: Color = _wflag(style, "water_fresnel_color",
			_wflag(style, "fog", Color(0.5, 0.5, 0.5)))
		fc = fc.srgb_to_linear()
		# NU se normalizeaza: aici e RADIANTA a ceea ce se oglindeste, adica
		# exact culoarea cetii, in liniar. `water_fresnel` e cat de mult din ea
		# se vede la incidenta razanta (0..1), nu cat de tare straluceste.
		var fg := float(_wflag(style, "water_fresnel_gain", 1.0))
		wm.set_shader_parameter("fresnel_col",
			Vector3(fc.r * fg, fc.g * fg, fc.b * fg))
	wm.set_shader_parameter("fresnel_sharp",
		float(_wflag(style, "water_fresnel_sharp", 4.0)))
	# --- AL DOILEA RAU (v4). Vezi nota lunga din water.gdshader: apa se imparte
	# dupa LOC, nu dupa adancime, fiindca doua familii de culoare amestecate pe
	# axa adancimii dau oliv — culoarea unei mirisiti, nu a unui rau.
	# Implicit sloturile lui = ale primului rau, deci o tema care nu cere
	# despartirea (`water_split` 0) se randeaza exact ca inainte.
	# `water_b_gain` = cata lumina primeste raul B fata de A (Yangtze-ul e apa
	# mai noroioasa decat Jialing-ul), `water_b_mul` = tenta lui. Implicit
	# amandoua = ale raului A, deci o tema cu un singur rau nu se misca.
	var b_k := float(_wflag(style, "water_b_gain", 1.0))
	var b_shallow := water_tint(_wflag(style, "water_b_shallow_slot",
		_wflag(style, "water_shallow_slot", Palette.REEF_SHALLOW)),
		dim * b_k, "water_b_mul", "water_b_desat")
	var b_deep := water_tint(_wflag(style, "water_b_deep_slot",
		_wflag(style, "water_deep_slot", Palette.SEA_DEEP)),
		dim * b_k * deep_k, "water_b_mul", "water_b_desat")
	var b_shore := water_tint(_wflag(style, "water_b_shore_slot",
		_wflag(style, "water_shore_slot", Palette.CORAL_SAND)),
		dim * b_k * shore_k, "water_b_mul", "water_b_desat").darkened(0.12)
	wm.set_shader_parameter("shore_col_b",
		Vector3(b_shore.r, b_shore.g, b_shore.b))
	wm.set_shader_parameter("shallow_col_b",
		Vector3(b_shallow.r, b_shallow.g, b_shallow.b))
	wm.set_shader_parameter("deep_col_b",
		Vector3(b_deep.r, b_deep.g, b_deep.b))
	wm.set_shader_parameter("split_strength",
		float(_wflag(style, "water_split", 0.0)))
	var split_dir: Vector2 = _wflag(style, "water_split_dir", Vector2(1.0, 0.0))
	wm.set_shader_parameter("split_dir", split_dir.normalized())
	wm.set_shader_parameter("split_offset",
		float(_wflag(style, "water_split_offset", 0.0)))
	wm.set_shader_parameter("split_soft",
		float(_wflag(style, "water_split_soft", 24.0)))
	wm.set_shader_parameter("split_meander",
		float(_wflag(style, "water_split_meander", 40.0)))
	wm.set_shader_parameter("split_wave",
		float(_wflag(style, "water_split_wave", 260.0)))
	wm.set_shader_parameter("seam_strength",
		float(_wflag(style, "water_seam", 0.0)))
	# Lumina care sclipeste si forma sclipirii. Pe temele vechi raman 0 =
	# soarele si pete izotrope, adica v3 neatins.
	wm.set_shader_parameter("glint_horizon",
		float(_wflag(style, "water_glint_horizon", 0.0)))
	wm.set_shader_parameter("glint_streak",
		float(_wflag(style, "water_glint_streak", 0.0)))
	wm.set_shader_parameter("glint_sharp",
		float(_wflag(style, "water_glint_sharp", 48.0)))
	wm.set_shader_parameter("glint_graze",
		float(_wflag(style, "water_glint_graze", 1.0)))
	wm.set_shader_parameter("glint_graze_ref",
		float(_wflag(style, "water_glint_graze_ref", 0.5)))
	wm.set_shader_parameter("glint_cut",
		float(_wflag(style, "water_glint_cut", 0.0)))
	wm.set_shader_parameter("glint_grain",
		float(_wflag(style, "water_glint_grain", 1.0)))
	# CAT de aprins e raul B fata de A. Vezi nota v6 din shader: in diorama
	# bratul auriu nu are alt albedo, are alt DRUM DE LUMINA — 2.0% din pixeli
	# peste 150 si varf 201, fata de 0.4% si 160 pe cel verde. La noi era exact
	# invers: brunul avea vopseaua cea mai deschisa si sclipirile cele mai
	# putine. 1.0 / 0.0 = o singura apa, ca pe temele vechi.
	wm.set_shader_parameter("glint_b_gain",
		float(_wflag(style, "water_b_glint", 1.0)))
	wm.set_shader_parameter("glint_b_cut",
		float(_wflag(style, "water_b_glint_cut", 0.0)))
	# Din ce se face FORMA unei reflexii: fisurile texturii (0, temele vechi)
	# sau fateta apei (1). Vezi nota din shader — pe apa de la 20-40 m fisurile
	# de roca ies zigzaguri late de zeci de pixeli, adica flacari.
	wm.set_shader_parameter("glint_facet",
		float(_wflag(style, "water_glint_facet", 0.0)))
	wm.set_shader_parameter("glint_b_facet",
		float(_wflag(style, "water_b_glint_facet", 0.0)))
	wm.set_shader_parameter("glint_facet_far",
		float(_wflag(style, "water_glint_facet_far", 130.0)))
	# Marginea si interiorul unei reflexii. Masurat: petele dioramei stau la
	# 1.8-2.8x fata de apa de sub ele, ale noastre la 6-7.4x, cu contur taiat cu
	# cutitul si interior de o singura culoare — de aia se citeau frunze lipite
	# pe suprafata, nu lumina in unda. Implicit: taietura de pana acum.
	wm.set_shader_parameter("glint_soft",
		float(_wflag(style, "water_glint_soft", 0.17)))
	wm.set_shader_parameter("glint_body",
		float(_wflag(style, "water_glint_body", 0.0)))
	# Cat de MOTLATA e suprafata sub reflexii. Implicitul shaderului (0.35) e
	# calibrat pe o laguna vazuta de aproape; pe un rau vazut de la 60 m in sus
	# aceeasi valoare iese pasla — captura rundei 5 avea apa cu granulatie de
	# muschi, adica jumatate din motivul pentru care citea camp. In diorama
	# suprafata e NETEDA, cu fatete mari; detaliul il dau reflexiile.
	wm.set_shader_parameter("ripple_strength",
		float(_wflag(style, "water_ripple", 0.35)))
	# Culoarea sclipirii se ADUNA in LINIAR, deci trece prin srgb_to_linear ca
	# orice culoare a apei, dar NORMALIZATA la 1 pe canalul cel mai mare:
	# intensitatea o da `glint_strength`, aici e doar nuanta. Fara normalizare,
	# un slot inchis ar fi stins scanteierea in loc s-o coloreze.
	var glint_slot: int = int(_wflag(style, "water_glint_slot", Palette.FOAM_WHITE))
	var gc := Palette.color(glint_slot).srgb_to_linear()
	var gmax := maxf(gc.r, maxf(gc.g, gc.b))
	if gmax > 0.0:
		gc = Color(gc.r / gmax, gc.g / gmax, gc.b / gmax)
	# Spre alb cu `water_glint_white`: felinarele de sodiu sunt aurii, dar un
	# reflex pur saturat pe apa neagra iese lampa de neon, nu lumina pe unda.
	gc = Color.WHITE.lerp(gc, clampf(
		float(_wflag(style, "water_glint_tint", 1.0)), 0.0, 1.0))
	wm.set_shader_parameter("glint_col", Vector3(gc.r, gc.g, gc.b))
	# Varful anvelopei de valuri, in adancime normalizata. Din constantele de
	# aici, nu scris de mana in shader: reciful e o cota de gameplay, iar doua
	# copii ale ei s-ar desincroniza tacut la prima retusare a lagunei.
	wm.set_shader_parameter("wave_reef",
		SEA_REEF_DEPTH / SEA_NEAR_DEPTH)
	# Amplitudinea valurilor vine tot de pe CPU, din acelasi motiv ca wave_reef,
	# doar ca aici consecinta desincronizarii nu e cosmetica: SEA_FAR_DROP se
	# calculeaza din ea, iar daca shaderul ar avea alta valoare, grila fina s-ar
	# scufunda sub larg si ar reaparea petele de sea_deep pe laguna.
	# --- v12: STRAT ILUMINAT (sep 2026). Vezi nota din water.gdshader.
	#
	# Pana aici apa era doar ALBEDO calibrat: nu raspundea nici la lumina,
	# nici la unghiul privirii — de-aia raul de namol de pe Serengeti citea
	# „o pata gri" de la volan, oricat de bine masurata ii era culoarea. Cerul
	# si soarele vin din ACELEASI chei de tema care construiesc cerul
	# (`sky_top`/`sky_horizon`) si DirectionalLight-ul (`sun_color`,
	# `sun_energy`), deci ce se oglindeste in apa e ce e deasupra ei, si nu
	# se pot desincroniza. Toate in liniar, ca restul uniformelor de aici.
	#
	# Implicit PORNIT pe toate temele (`water_lit` 1.0): e reparatia
	# generala ceruta de dezvoltator, nu un efect de pista. O tema care nu-l
	# vrea il coboara din cheie.
	wm.set_shader_parameter("lit_strength",
		clampf(float(_wflag(style, "water_lit", 1.0)), 0.0, 1.0))
	wm.set_shader_parameter("lit_rough",
		float(_wflag(style, "water_lit_rough", 0.22)))
	wm.set_shader_parameter("lit_rough_b",
		float(_wflag(style, "water_lit_rough_b", 0.0)))
	wm.set_shader_parameter("lit_normal",
		float(_wflag(style, "water_lit_normal", 1.0)))
	wm.set_shader_parameter("lit_wave_len",
		float(_wflag(style, "water_lit_wave_len", 4.0)))
	wm.set_shader_parameter("lit_wave_speed",
		float(_wflag(style, "water_lit_wave_speed", 1.0)))
	# 0.25, nu 1.0 fizic: din chase cam TOATA apa e razanta, iar la Fresnel
	# plin marea Stromboli iesea cerul intreg (albastru pal, fara adancime);
	# la 0.45 tot spala turcoazul Okinawei spre gri (A/B pe t8_0.95). Cerul
	# se vede ca luciu pe departare, culoarea apei ramane a temei.
	wm.set_shader_parameter("lit_fresnel",
		float(_wflag(style, "water_lit_fresnel", 0.25)))
	wm.set_shader_parameter("lit_spec",
		float(_wflag(style, "water_lit_spec", 1.0)))
	wm.set_shader_parameter("lit_spec_cap",
		float(_wflag(style, "water_lit_spec_cap", 3.0)))
	# Cerul reflectat trece prin aceeasi „lumina" de tema ca albedo-ul apei
	# (`water_dim`): pe o tema de noapte cerul e oricum intunecat, dar pe una
	# de amiaza cu apa scazuta deliberat, o reflexie la putere plina ar fi
	# singurul lucru din cadru care nu a primit dim-ul.
	# ...si prin CEATA: cu `fog_sky_affect` 1.0 (implicitul Godot si al
	# temelor vechi) cerul de pe ecran E culoarea cetii, sky_top/sky_horizon nu
	# ajung niciodata pe ecran (vezi _build_environment). Apa trebuie sa
	# oglindeasca ce vede camera deasupra ei, nu gradientul teoretic — altfel
	# pe Okinawa ar reflecta un albastru pe care nimeni nu-l vede in joc.
	var sky_k := clampf(float(_wflag(style, "fog_sky_affect", 1.0)), 0.0, 1.0)
	var fog_lin := theme_fog.srgb_to_linear()
	var zen := theme_sky_top.srgb_to_linear().lerp(fog_lin, sky_k) * dim
	var hor := theme_sky_horizon.srgb_to_linear().lerp(fog_lin, sky_k) * dim
	wm.set_shader_parameter("sky_zenith", Vector3(zen.r, zen.g, zen.b))
	wm.set_shader_parameter("sky_horizon", Vector3(hor.r, hor.g, hor.b))
	var sc := theme_sun_color.srgb_to_linear() * theme_sun_energy
	wm.set_shader_parameter("sun_col", Vector3(sc.r, sc.g, sc.b))
	# Curgerea marii (implicit statatoare); raurile isi iau directia din UV2.
	var flow: Vector2 = _wflag(style, "water_flow", Vector2.ZERO)
	wm.set_shader_parameter("flow_default", flow)
	wm.set_shader_parameter("flow_speed",
		float(_wflag(style, "water_flow_speed", 1.5)))
	wm.set_shader_parameter("flow_foam",
		float(_wflag(style, "water_flow_foam", 0.0)))
	wm.set_shader_parameter("flow_foam_cut",
		float(_wflag(style, "water_flow_foam_cut", 0.35)))
	# Spuma de curgere e spuma temei (FOAM_WHITE tras spre apa mica prin
	# `water_foam_mix`), nu alb pur: pe namol e crem-maronie, pe recif alba.
	# Pe raul B (unde curge apa, cand exista despartire) spuma e a lui B.
	var foam_base := b_shallow if float(_wflag(style, "water_split", 0.0)) > 0.0 		else shallow
	var ffoam := water_tint(Palette.FOAM_WHITE, dim).lerp(foam_base,
		clampf(float(_wflag(style, "water_foam_mix", 0.35)) * 0.4, 0.0, 1.0))
	wm.set_shader_parameter("flow_foam_col",
		Vector3(ffoam.r, ffoam.g, ffoam.b))
	wm.set_shader_parameter("wave_amp",
		SEA_WAVE_AMP * float(style.get("water_wave_amp_k", 1.0)))
	# Cata apa ramane noaptea (DuskCycle -> `dusk_lamps` = 1). Vezi `dusk_dim`
	# in water.gdshader; 1.0 implicit = neatins.
	wm.set_shader_parameter("dusk_dim",
		float(_wflag(style, "water_dusk_dim", 1.0)))
	return wm


## Iesitul in mare = repunere pe traseu.
##
## Acelasi tipar ca plasa de sub creasta de fly-off (_build_flyoff_net): un
## Area3D care prinde ce a cazut si cheama RespawnZone. Volumul incepe SUB
## suprafata, ca stropul de la intrare sa apuce sa se vada.
## Materialul benzii de gheata de pe sosea (`_ice_ranges`).
##
## Culoarea vine din tema (`ice_road_tint`, implicit un turcoaz palid) peste
## granulatia de asfalt — aceeasi textura de clasa, alt albedo si luciu: gheata
## batatorita de roti e mai lucioasa si mai deschisa decat placa de langa ea.
## Textura proprie de gheata (crapaturi, bule) e un pas urmator; aici e doar
## suprafata pe care se testeaza feelingul, si asta se vede din masina.
var _ice_road_mat: StandardMaterial3D

func _ice_road_material() -> StandardMaterial3D:
	if _ice_road_mat != null:
		return _ice_road_mat
	var tint: Variant = theme_flag("ice_road_tint", null)
	var c: Color = tint as Color if tint != null else Color(0.62, 0.84, 0.86)
	# ACEEASI textura de clasa ca placa (`ice`, triplanar in spatiul lumii,
	# aceeasi scara): crapaturile trec continuu de pe placa pe banda, deci
	# banda se citeste ca o fasie CURATATA din aceeasi gheata, nu ca alt
	# material lipit peste. Diferenta o face nuanta (mai deschisa) si luciul.
	# Luciu moderat (0.5/0.4): la 0.3/0.7 soarele jos punea o pata alba pe
	# banda la fiecare viraj catre el (snapshot la frac 0.37).
	_ice_road_mat = _ice_class_material(c, 0.5, 0.4)
	_ice_road_mat.cull_mode = BaseMaterial3D.CULL_BACK
	return _ice_road_mat


## Material pe textura de clasa `ice` (tools/paint_ice.py), proiectata
## triplanar in spatiul lumii la scara clasei, cu culoarea de vertex ca
## multiplicator (placa isi ia albul de mal / turcoazul de larg din
## `_ice_color`; banda e alba, deci ia doar tenta de aici).
func _ice_class_material(tint: Color, roughness: float,
		specular: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load(Palette.CLASS_TEXTURES["ice"])
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.vertex_color_use_as_albedo = true
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	var sc: float = Palette.CLASS_TRIPLANAR_SCALE["ice"]
	mat.uv1_scale = Vector3(sc, sc, sc)
	mat.roughness = roughness
	mat.metallic_specular = specular
	return mat


func _build_sea_respawn(sea_y: float) -> void:
	var c := _centroid()
	var zone := RespawnZone.new()
	zone.name = "SeaRespawn"
	zone.backoff_m = 16.0
	add_child(zone)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var top := sea_y - 1.2
	var bottom := sea_y - 60.0
	box.size = Vector3(SEA_FAR_EXTENT, top - bottom, SEA_FAR_EXTENT)
	shape.shape = box
	zone.add_child(shape)
	zone.global_position = Vector3(c.x, (top + bottom) * 0.5, c.z)


## Cat de dens se testeaza terenul fata de faleze. Peste raza asta o faleza nu
## mai intuneca nimic.
const CLIFF_AO_RADIUS: float = 14.0
## Cat de intunecat e nisipul lipit de baza unei faleze.
##
## Coborat de la 0.45 cand au intrat umbrele dinamice: cele doua se ADUNA, iar
## la 0.45 baza falezelor iesea aproape neagra. AO-ul ramane pentru contactul
## fin si omniprezent, umbra dinamica face directia si forma.
const CLIFF_AO_STRENGTH: float = 0.22

## UMBRA DE CONTACT la baza prop-urilor asezate de mana (runda 31).
##
## Criticul orb, doua runde la rand: "fara ele obiectul citeste ca plutind chiar
## si asezat corect". Verificat pe captura de la frac 0.06 — baza hornurilor
## intalnea umarul soselei printr-o simpla linie, fara nicio inchidere de
## valoare, iar smocul de iarba de langa ea la fel.
##
## Mecanismul exista deja (`_cliff_shadow`), dar primea DOAR nodurile din
## "Cliffs". Pe Cappadocia hornurile stau in DecorManual, deci nu intra niciunul
## — de-aia pista n-avea contact nicaieri langa drum.
##
## Raza nu poate fi cea a falezei (14 m): un horn de 3 m diametru ar fi pus o
## pata de 28 m peste tot carosabilul. Se deriva din GABARITUL fiecarei piese
## (AABB-ul ei in spatiul lumii), plafonata ca o piesa uriasa sa nu spele zona.
const PROP_AO_RADIUS_SCALE: float = 0.9
const PROP_AO_RADIUS_MAX: float = 6.0
const PROP_AO_RADIUS_MIN: float = 0.8
## Mai slaba decat la faleze: sunt multe si se suprapun langa drum.
const PROP_AO_STRENGTH: float = 0.26

## PLAFONUL DE SUPRAPUNERE (POI G, runda 5). Materialul discurilor e
## BLEND_MODE_MUL, deci doua discuri peste acelasi pixel NU dau o umbra mai
## corecta, ci produsul: la 0.26 fiecare, doua dau 0.55, patru 0.30, sase 0.16.
## Intr-o padure deasa (Lerai: fever_tree la 4-5 m unul de altul, raza plafonata
## la 6 m) fiecare punct de sol sta sub 3-6 discuri, si podeaua iese o PLACA
## aproape neagra — masurat pe cadrul de joc de la frac 0.77 cu umbrele stinse:
## sol insorit sub crang 46/255 fata de 119/255 pe crusta de alaturi, adica un
## factor de 0.39 din discuri singure, inainte de orice umbra dinamica.
##
## Reparatia: raza nu se mai ia din diagonala GABARITULUI intreg, ci din
## amprenta de la BAZA piesei. Un fever_tree are coroana de 8,7 m si trunchi de
## ~0,5 m; ce atinge solul e trunchiul, deci discul lui e mic si nu se mai
## suprapune cu al vecinului. Umbra coroanei o face lumina directionala, care
## are forma si directie — discul e doar contactul.
##
## Inaltimea sub care se masoara amprenta, ca fractie din inaltimea piesei.
const PROP_AO_FOOT_BAND: float = 0.18
## Cat se mai umfla amprenta bazei, ca discul sa iasa putin de sub piesa.
const PROP_AO_FOOT_SCALE: float = 1.6
## Piese cu trunchi masurat (WorldProp.TRUNK_RADIUS): raza discului = raza
## trunchiului x acest factor, centrat pe originea modelului.
const PROP_AO_TRUNK_MULT: float = 2.0
## Modele fara disc de contact, pe stem (azi doar Kyoto): piese LUNGI sau
## inlantuite, a caror amprenta de baza e toata lungimea (siruri de torii,
## modulele esafodajului, zidurile, viaductul si trenul). Discul de 6 m iesea
## octogon negru sub ele (finisarea Kyoto, captura 0,545); umbra lor o face
## lumina directionala, ca la zidurile din nota de mai jos.
const PROP_AO_SKIP_MODELS := {
	"votive_torii_cluster": true, "kakezukuri_scaffold": true,
	"cyclopean_wall": true, "temple_wall": true,
	"iron_truss_bridge": true, "sagano_train": true,
}


## Pozitiile (doar XZ) ale falezelor deja construite.
##
## Se citesc din arbore, nu se recalculeaza: TrackCliffs are propriile filtre
## (ferestre libere, gol in jurul landmark-urilor, sloturi respinse), iar o a doua
## implementare a acelorasi reguli ar diverge la prima ajustare.
## Discurile de contact ale prop-urilor din DecorManual: (x, z, raza, cota bazei).
##
## Se merge pe TOT subarborele, nu doar pe copiii directi: decorul manual e
## grupat pe zone ("ZoneB_PadureaHornurilor"), deci copiii directi ai lui
## DecorManual sunt grupuri, nu piese.
##
## Raza vine din AABB-ul vizual al piesei, transformat in lumea. Piesele fara
## mesh (marker-e, noduri de organizare) nu produc disc.
func _prop_contact_discs() -> PackedVector4Array:
	var out := PackedVector4Array()
	var root := get_node_or_null("DecorManual")
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var n3 := n as Node3D
		if n3 == null or n3 == root or not n3.visible:
			continue
		if n3 is FlockProp:
			# Stol copt din WorldProp: discurile calculate la coacere.
			#
			# Citite NETIPIZAT, cu `get` (#717). flock.gd nu e @tool, deci in
			# editor nodul poarta un script-substitut (placeholder), care intoarce
			# null pentru exporturile nescrise in .tscn. Accesul tipizat
			# `(n3 as FlockProp).contact_discs.size()` se compileaza ca apel
			# validat pe PackedVector4Array si, pe null, omoara editorul cu
			# segfault la redeschiderea pistei. In joc scriptul e real si valorile
			# sunt mereu array-uri, deci rezultatul e acelasi.
			var fdiscs: Variant = n3.get("contact_discs")
			if not fdiscs is PackedVector4Array:
				continue
			var discs: PackedVector4Array = fdiscs
			var fflat: Variant = n3.get("contact_flat")
			var flat := PackedByteArray()
			if fflat is PackedByteArray:
				flat = fflat
			for k in discs.size():
				out.append(discs[k])
				if not _contact_flat.is_empty():
					_disc_flat.append(flat[k] if k < flat.size() else 0)
			continue
		var d := _contact_disc_for(n3, root)
		if is_nan(d.x):
			continue
		out.append(d)
		if not _contact_flat.is_empty():
			_disc_flat.append(1 if _in_flat_model(n3, root) else 0)
	return out


## Valoare-santinela: piesa nu primeste disc de contact.
const NO_DISC := Vector4(NAN, NAN, NAN, NAN)

## Discul de contact al unei piese: (x, z, raza, cota bazei), sau [constant NO_DISC].
## Corpul bucatii de mai sus, scos intr-o functie ca sa-l poata chema si coacerea
## decorului (tools/bake_okinawa_manifest.gd): un stol FlockProp nu are mesh-uri de
## masurat, deci poarta discurile calculate aici (`FlockProp.contact_discs`).
func _contact_disc_for(n3: Node3D, root: Node) -> Vector4:
	# PIESE INLANTUITE: fara disc de contact. Steag OPT-IN pe nod
	# (`metadata/contact = "none"`), deci implicit nu se schimba NIMIC
	# pe nicio pista — se aplica doar unde generatorul il scrie explicit.
	#
	# De ce a fost nevoie, masurat pe POI A (Machu Picchu, frac 0.035):
	# 99,3% din pixelii complet NEGRI ai cadrului (luminanta sub 5) cadeau
	# pe `PropContact`, si 38,2% din obiectul asta se randa la zero.
	# Terenul, prin contrast, nu cobora niciodata sub 122 — deci nu era
	# umbra, era discul.
	#
	# Mecanismul e cel pe care nota de la PROP_AO_FOOT_BAND il descrie deja
	# pentru padure, dar reparatia de acolo nu-l acopera. Raza luata din
	# amprenta BAZEI rezolva copacul (trunchi subtire sub coroana lata);
	# pentru un ZID amprenta bazei E toata lungimea piesei, deci discul
	# iese cu raza ~4,4 m la `inca_wall_b`, iar zidurile inlantuite stau la
	# 3,7 m unul de altul PRIN CONSTRUCTIE (capete la ±2,0/±3,0/±1,0, rost
	# 0,0000). Suprapunerea e atunci garantata, nu accidentala.
	#
	# Numarata pe cele 802 ziduri ale zonei A, pe 4000 de puncte: 86% din
	# solul acoperit sta sub 2+ discuri, maximul e 10, iar BLEND_MODE_MUL
	# inmulteste: 0,74^10 = 0,049. Inmultit apoi cu umbra dinamica
	# (`shadow_opacity` 0,70) ajunge la zero pe intreg.
	#
	# Contactul zidului nu se pierde vizual: un zid sta pe o linie, nu pe
	# un punct, iar umbra lui o face lumina directionala — care are forma
	# si directie. Discul era menit sa lipeasca de sol o piesa IZOLATA.
	if n3.has_meta("contact") and str(n3.get_meta("contact")) == "none":
		return NO_DISC
	if PROP_AO_SKIP_MODELS.has(n3.scene_file_path.get_file().get_basename()):
		return NO_DISC
	if not _contact_skip.is_empty() and _contact_skip.has(_instance_stem(n3, root)):
		return NO_DISC
	var aabb := _visual_aabb(n3)
	if aabb.size == Vector3.ZERO:
		return NO_DISC
	var gp := n3.global_position
	# Raza din AMPRENTA DE LA BAZA, nu din diagonala gabaritului intreg
	# (vezi nota de la PROP_AO_FOOT_BAND). Cand piesa n-are vertecsi in
	# banda de jos — panouri, pasari, orice fara picior — se cade inapoi
	# pe vechea socoteala, ca sa nu ramana piese fara contact.
	var r: float
	var stem := n3.scene_file_path.get_file().get_basename()
	if WorldProp.TRUNK_RADIUS.has(stem):
		# Piesa cu trunchi MASURAT (WorldProp.TRUNK_RADIUS, azi doar Kyoto):
		# discul sta la piciorul TRUNCHIULUI, nu sub coroana. Amprenta bazei
		# a unui artar cu coroana de 10-12 m iesea un octogon negru de 6 m
		# (banda de 18% din inaltime prinde ramurile joase). Pistele fara
		# intrari in tabel trec pe calea de mai jos, neschimbate.
		var gs := n3.global_transform.basis.get_scale()
		var sc := maxf(gs.x, gs.z)
		r = clampf(float(WorldProp.TRUNK_RADIUS[stem]) * sc * PROP_AO_TRUNK_MULT,
				PROP_AO_RADIUS_MIN, PROP_AO_RADIUS_MAX)
	else:
		var half := _prop_foot_radius(n3, aabb)
		if half <= 0.0:
			half = Vector2(aabb.size.x, aabb.size.z).length() * 0.5
		r = clampf(half * PROP_AO_RADIUS_SCALE,
				PROP_AO_RADIUS_MIN, PROP_AO_RADIUS_MAX)
	# Cota BAZEI, nu a originii: originile kitului stau pe pivot (vezi
	# memoria "Kit assets Cappadocia"), deci originea unui horn poate fi la
	# mijlocul lui. Ce trebuie sa atinga solul e fundul gabaritului.
	var base_y := gp.y + aabb.position.y
	return Vector4(gp.x, gp.z, r, base_y)


## Stem-ul modelului instantiat din care face parte nodul (primul stramos cu
## `scene_file_path`, pana la `root`); "" daca nu exista.
func _instance_stem(n: Node, root: Node) -> String:
	var cur := n
	while cur != null and cur != root:
		if not cur.scene_file_path.is_empty():
			return cur.scene_file_path.get_file().get_basename()
		cur = cur.get_parent()
	return ""


## Stem-uri fara disc de contact, pe tema (`prop_contact_skip`, implicit gol).
var _contact_skip: Dictionary = {}

## Nodul sau un stramos al lui (pana la `root`) e instanta unui model din
## `_contact_flat`. Mesh-urile din interiorul unui .glb nu au `scene_file_path`,
## deci stem-ul se cauta in sus.
func _in_flat_model(n: Node, root: Node) -> bool:
	var cur := n
	while cur != null and cur != root:
		if not cur.scene_file_path.is_empty():
			return _contact_flat.has(cur.scene_file_path.get_file().get_basename())
		cur = cur.get_parent()
	return false


## Modelele din DecorManual care stau PE SOL si merita pamant batatorit in
## jur, cu marja PESTE gabaritul lor orizontal (nu raza AO de mai sus — aia e
## umbra de contact, asta e cat de departe se retrage iarba).
##
## Lista e EXPLICITA si scurta, adinsa: un copac vrea iarba pana la trunchi
## (baobab, acacia), o stanca sau un musuroi la fel — doar piesele astea patru
## au sub ele o zona de sol expus in realitate:
##   - land_rover: masina parcata, praf batatorit de roti sub si in jurul ei
##   - safari_tent: covorul/prelata calcata din fata cortului
##   - campfire: cercul de vatra, ars/tasat de foc si de cei asezati in jur
##   - maasai_boma: incinta imprejmuita cu spini — solul DIN INTERIORUL
##     gardului e curte batatorita, nu pajiste (motivul razei mai mari)
const GRASS_CLEAR_MODELS: Dictionary = {
	"land_rover": 1.5,
	"safari_tent": 1.5,
	"campfire": 1.5,
	"maasai_boma": 3.5,
}

## Degajarile de iarba din jurul prop-urilor de sol din DecorManual (vezi
## [constant GRASS_CLEAR_MODELS]): (x, z, raza, _nefolosit) — aceeasi conventie
## ca [method _prop_contact_discs], asa incat TrackGrass.build primeste direct
## rezultatul, fara remapare de campuri.
##
## Raza = jumatate din diagonala orizontala a AABB-ului VIZUAL real (nu o
## cifra din brief: un model poate varia intre kituri), plus marja din
## [constant GRASS_CLEAR_MODELS]. Piesele fara stem cunoscut sau fara mesh nu
## produc nimic — apelul e opt-in prin lista, nu prin prezenta in DecorManual.
func _grass_prop_exclusions() -> PackedVector4Array:
	var out := PackedVector4Array()
	var root := get_node_or_null("DecorManual")
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var n3 := n as Node3D
		if n3 == null or n3 == root or not n3.visible:
			continue
		if n3.scene_file_path.is_empty():
			continue
		var stem := n3.scene_file_path.get_file().get_basename()
		if not GRASS_CLEAR_MODELS.has(stem):
			continue
		var aabb := _visual_aabb(n3)
		if aabb.size == Vector3.ZERO:
			continue
		var half := Vector2(aabb.size.x, aabb.size.z).length() * 0.5
		var margin: float = GRASS_CLEAR_MODELS[stem]
		var gp := n3.global_position
		out.append(Vector4(gp.x, gp.z, half + margin, 0.0))
	return out


## AABB-ul vizual al unui nod, in metri de lume, adunat din mesh-urile lui.
##
## `visible` se testeaza pe fiecare mesh: GLB-urile multi-varianta isi tin
## variantele stinse in acelasi arbore (vezi CLAUDE.md), iar o varianta stinsa
## n-are voie sa puna umbra.
func _visual_aabb(n: Node3D) -> AABB:
	var acc := AABB()
	var have := false
	# Piesele cu scara ZERO pe o axa (variante turtite, placeholder-e) au
	# baza singulara, iar `affine_inverse()` pe ea logheaza "det == 0" la
	# fiecare apel. Nu au gabarit, deci nici disc.
	var base := n.global_transform.basis
	if absf(base.determinant()) < 0.000001:
		return acc
	var inv := n.global_transform.affine_inverse()
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		var cur3 := cur as Node3D
		if cur3 != null and not cur3.visible:
			continue
		for c in cur.get_children():
			stack.append(c)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		# In spatiul lui `n`, ca raza sa nu depinda de unde e pista in lume.
		if absf(mi.global_transform.basis.determinant()) < 0.000001:
			continue
		var rel := inv * mi.global_transform
		var box := rel * mi.mesh.get_aabb()
		if have:
			acc = acc.merge(box)
		else:
			acc = box
			have = true
	return acc if have else AABB()


## Raza amprentei de la BAZA piesei: cel mai departe vertex, pe orizontala, din
## banda de jos a gabaritului (PROP_AO_FOOT_BAND din inaltime).
##
## De ce nu ajunge AABB-ul intreg: la un copac diagonala orizontala e a
## COROANEI (fever_tree: 8,7 x 8,0 m), iar discul ei plafonat la 6 m se
## suprapune peste al fiecarui vecin dintr-o padure deasa. Cu blend-ul
## multiplicativ suprapunerile se inmultesc si podeaua iese neagra. Ce atinge
## solul e trunchiul (~0,5 m), si aia e umbra de contact; forma coroanei o
## deseneaza umbra dinamica.
##
## Costa o trecere peste vertecsii pieselor din DecorManual, o singura data la
## constructie.
func _prop_foot_radius(n: Node3D, aabb: AABB) -> float:
	var band := aabb.position.y + aabb.size.y * PROP_AO_FOOT_BAND
	var base := n.global_transform.basis
	if absf(base.determinant()) < 0.000001:
		return 0.0
	var inv := n.global_transform.affine_inverse()
	var best := 0.0
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		var cur3 := cur as Node3D
		if cur3 != null and not cur3.visible:
			continue
		for c in cur.get_children():
			stack.append(c)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if absf(mi.global_transform.basis.determinant()) < 0.000001:
			continue
		var rel := inv * mi.global_transform
		if _foot_cache_on:
			# Raza depinde doar de structura INTERNA a piesei (rel e relativ la n,
			# banda vine din AABB-ul in spatiul lui n), nu de unde sta in lume:
			# 1000 de tufe din acelasi .glb au aceeasi cheie. Rotunjit la 1e-4 ca
			# zgomotul de virgula mobila al pozitiei in lume sa nu rateze cache-ul.
			var fk := "%d|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f|%.4f" % [
				mi.mesh.get_rid().get_id(),
				rel.basis.x.x, rel.basis.x.y, rel.basis.x.z,
				rel.basis.y.x, rel.basis.y.y, rel.basis.y.z,
				rel.basis.z.x, rel.basis.z.y, rel.basis.z.z,
				rel.origin.x, rel.origin.y, rel.origin.z, band]
			if _foot_best.has(fk):
				best = maxf(best, float(_foot_best[fk]))
				continue
			var mbest := 0.0
			for v in _mesh_vertices(mi.mesh):
				var lv := rel * v
				if lv.y > band:
					continue
				mbest = maxf(mbest, Vector2(lv.x, lv.z).length())
			_foot_best[fk] = mbest
			best = maxf(best, mbest)
			continue
		for v in _mesh_vertices(mi.mesh):
			var lv := rel * v
			if lv.y > band:
				continue
			best = maxf(best, Vector2(lv.x, lv.z).length())
	return best * PROP_AO_FOOT_SCALE


## Vertecsii tuturor suprafetelor unui mesh, cititi O DATA pe mesh si
## constructie (golit la capatul lui `_build_prop_contact`).
##
## Cu randare reala, `surface_get_arrays` nu e o citire de memorie: aduce
## bufferele inapoi de pe GPU, cu tot cu normale, UV-uri si culori. Iar
## `_prop_foot_radius` o chema pentru fiecare nod din DecorManual, de mai
## multe ori pe acelasi .glb (radacina, nodul de mesh, grupul parinte).
## Masurat pe Fiordland CU FEREASTRA: faza discurilor 13,2 s, fata de 2,6 s in
## --headless, unde bufferele stau in memorie si sonda nu vedea costul.
##
## Suprafetele se pun cap la cap: rezultatul e un maxim, deci ordinea nu
## schimba nimic — discurile ies identice la bit.
var _foot_verts: Dictionary = {}
## Memoria amprentei per (mesh, transformare relativa, banda); opt-in prin
## tema (`prop_foot_cache`), golita odata cu `_foot_verts`.
var _foot_best: Dictionary = {}
var _foot_cache_on: bool = false
## Stem-uri cu disc de contact PLAN (tema, `prop_contact_flat`): vegetatie joasa,
## unde marginea de 11 cote de sol nu se vede, dar costa 11 `ground_y` pe tufa.
var _contact_flat: Dictionary = {}
## Paralel cu discurile intoarse de `_prop_contact_discs`: 1 = disc plan.
var _disc_flat := PackedByteArray()

func _mesh_vertices(mesh: Mesh) -> PackedVector3Array:
	var key := mesh.get_rid()
	var hit: Variant = _foot_verts.get(key)
	if hit != null:
		return hit
	var all := PackedVector3Array()
	for si in mesh.get_surface_count():
		# Pozitiile din registru: decorul recolorat/deformat a fost urcat chiar
		# acum, deci nu mai trebuie citit inapoi de pe GPU. Vezi [MeshCpu].
		all.append_array(MeshCpu.vertices(mesh, si))
	_foot_verts[key] = all
	return all


## Umbra de contact a prop-urilor, ca factor multiplicativ (1.0 = neatins).
##
## Aceeasi cadere patratica ca la faleze, dar cu raza PER DISC: un horn subtire
## inchide 2 m in jurul lui, un zid de vale inchide 6.
## Umbrele de contact, ca GEOMETRIE pe sol — un disc sub fiecare prop.
##
## DE CE NU IN CULOAREA DE VERTEX A TERENULUI, unde sta deja AO-ul falezelor:
## masurat, si e o limita structurala, nu o reglare. Grila de teren are pasul de
## 7.88 m (`_terrain_grid`: 900 m impartit la TERRAIN_CELL, dimensionat pe
## bugetul de triunghiuri), iar razele de contact sunt de 0.8-6 m. Umbra cade
## INTRE varfuri, deci nu exista purtator care s-o tina: prima varianta a rulat
## cu 728 de discuri corect calculate si a schimbat imaginea cu maximum 10/255
## pe un singur pixel (medie 0.03) — adica un efect care se numara si nu se vede,
## exact capcana din CLAUDE.md. Terenul nu poate fi indesit: pasul lui e ales de
## bugetul de triunghiuri, nu de umbre.
##
## Deci discurile se emit ca geometrie proprie, cu alfa in culoarea de vertex:
## rezolutia lor nu mai depinde de grila. UN singur mesh si UN singur material
## pentru toata pista — garda numara materiale, si asta aduce +1.
const PROP_AO_SEGMENTS: int = 10
## Cat de sus deasupra solului sta discul, ca sa nu intre in z-fighting cu el.
const PROP_AO_LIFT: float = 0.04
## Cat de sus fata de terenul samplerului mai poate sta baza unei piese ca sa
## primeasca totusi disc. Peste atat, piesa sta pe decor (mal, stanca, pod) si
## un disc pe teren ar pluti in aer sub ea.
const PROP_AO_SEAT_TOL: float = 1.2

func _build_prop_contact() -> void:
	_foot_cache_on = bool(theme_flag("prop_foot_cache", false))
	_contact_flat.clear()
	_disc_flat.clear()
	_contact_skip.clear()
	for stem in theme_flag("prop_contact_skip", []):
		_contact_skip[String(stem)] = true
	for stem in theme_flag("prop_contact_flat", []):
		_contact_flat[String(stem)] = true
	var discs := _prop_contact_discs()
	var soft := bool(theme_flag("prop_contact_soft", true))
	if soft:
		discs = _dedupe_contact_discs(discs)
	# Vertecsii au servit doar razelor de amprenta: nu-i tinem in memorie.
	_foot_verts.clear()
	_foot_best.clear()
	_foot_cache_on = false
	if discs.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if soft:
		var smesh := _soft_discs_mesh(discs)
		if smesh == null:
			return
		var sinst := MeshInstance3D.new()
		sinst.name = "PropContact"
		sinst.mesh = smesh
		sinst.material_override = _prop_contact_soft_material()
		sinst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sinst)
		return
	# Cotele de margine ale discurilor deja calculate, pe discul EXACT (aceeasi
	# pozitie, raza si baza, la bit). Un model din .glb da un disc si pentru
	# radacina, si pentru nodul de mesh dinauntru, deci acelasi disc vine de
	# mai multe ori — iar fiecare cota de margine e un `ground_y`.
	var rim_cache: Dictionary = {}
	var di := -1
	for d in discs:
		di += 1
		var cx: float = d.x
		var cz: float = d.y
		var r: float = d.z
		# Evantai de triunghiuri: centrul opac, marginea complet transparenta.
		# Culoarea e NEAGRA peste tot, doar alfa variaza — asa discul intuneca
		# orice suprafata pe care cade (nisip, asfalt, kerb) fara sa-i schimbe
		# nuanta.
		var hit: Variant = rim_cache.get(d)
		var gy: float = _sampler.ground_y(cx, cz) if hit == null 			else (hit as PackedFloat64Array)[0]
		# DISCUL SE EMITE DOAR DACA PIESA CHIAR STA PE TERENUL SAMPLERULUI.
		#
		# Prima varianta le emitea pentru toate cele 728: pe malul din dreapta,
		# unde hornurile stau pe decor (nu pe teren), discul iesea din panta si
		# se vedea din lateral ca o LIMBA NEAGRA — o umbra privita pe muchie e
		# o silueta, nu un contact. Se vedea pe captura, nu in cifre: diferenta
		# fata de cadrul precedent era deja "reala" (max 235) si complet gresita.
		#
		# Testul e pe cota: daca baza piesei e mai sus decat terenul de sub ea cu
		# mai mult decat toleranta, piesa nu se sprijina pe teren si nu primeste
		# disc. Pasarile si baloanele cad tot aici, gratis.
		if absf(d.w - gy) > PROP_AO_SEAT_TOL:
			continue
		var cy := gy + PROP_AO_LIFT
		var dark := 1.0 - PROP_AO_STRENGTH
		# Fiecare vertex isi ia cota LUI din sampler, dar LIMITATA la un
		# plafon fata de centru. Fara limita, pe malurile abrupte de langa
		# drum discul se ridica odata cu panta si ajunge aproape vertical —
		# adica se vede din lateral ca o pata neagra, nu ca un contact.
		#
		# Cotele se calculeaza O DATA pe punct de margine. Inainte, fiecare
		# felie le cerea pe amandoua capetele ei, deci fiecare punct era cerut
		# de doua ori: 20 de `ground_y` pe disc in loc de 11. Punctul k=SEGMENTS
		# se calculeaza separat, nu se refoloseste k=0: cos(TAU) nu e exact
		# cos(0), iar discul trebuie sa iasa identic la bit cu cel dinainte.
		var rim: PackedFloat64Array
		if hit != null:
			rim = hit
		else:
			rim = PackedFloat64Array()
			rim.resize(PROP_AO_SEGMENTS + 2)
			rim[0] = gy
			if not _disc_flat.is_empty() and _disc_flat[di] == 1:
				# Disc plan: toata marginea la cota centrului, cu aceeasi limitare
				# ca `_rim_y`. 1 `ground_y` pe tufa in loc de 12.
				var fy := clampf(gy + PROP_AO_LIFT, cy - PROP_AO_RELIEF,
					cy + PROP_AO_RELIEF)
				for k in PROP_AO_SEGMENTS + 1:
					rim[k + 1] = fy
			else:
				for k in PROP_AO_SEGMENTS + 1:
					var a := TAU * float(k) / float(PROP_AO_SEGMENTS)
					var pk := Vector2(cos(a), sin(a)) * r
					rim[k + 1] = _rim_y(cx + pk.x, cz + pk.y, cy)
			rim_cache[d] = rim
		for i in PROP_AO_SEGMENTS:
			var a0 := TAU * float(i) / float(PROP_AO_SEGMENTS)
			var a1 := TAU * float(i + 1) / float(PROP_AO_SEGMENTS)
			var p0 := Vector2(cos(a0), sin(a0)) * r
			var p1 := Vector2(cos(a1), sin(a1)) * r
			var v0 := Vector3(cx, cy, cz)
			var v1 := Vector3(cx + p0.x, rim[i + 1], cz + p0.y)
			var v2 := Vector3(cx + p1.x, rim[i + 2], cz + p1.y)
			# CENTRUL E GRI, NU NEGRU, si asta e o reparatie masurata, nu un
			# gust. Cu BLEND_MODE_MUL un vertex negru inmulteste pixelul cu
			# zero; un disc prins pe muchie in golul dintre sosea si teren
			# picta atunci o PANA NEAGRA peste umar (se vedea pe captura, in
			# stanga jos). Cu gri, cel mai intunecat caz ramane o umbra.
			st.set_color(Color(dark, dark, dark, 1.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(v0)
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)
			st.add_vertex(v1)
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)
			st.add_vertex(v2)
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var inst := MeshInstance3D.new()
	inst.name = "PropContact"
	inst.mesh = mesh
	inst.material_override = _prop_contact_material()
	# Nu arunca umbra: e deja o umbra.
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


## CONTACT MOALE (tema `prop_contact_soft`, implicit pornit; doar `desert`/Dunele
## il opreste ca sa ramana bit-identica).
##
## Defecte ale discului vechi, masurate pe Track19 (frac 0.09, cadrul de joc):
## luminanta in disc 12-29 din 255 fata de ~120 pe sol luminat (aproape negru,
## mai inchis decat umbra reala de soare, ~50-100) si muchie dura de octogon.
##   1. DISCURI STIVUITE. `_prop_contact_discs` emite un disc pentru FIECARE
##      nod Node3D cu mesh vizibil: radacina instantei, nodul de mesh din .glb,
##      grupurile. Pe Track19: 7007 de discuri in 2359 de pete de 0,5 m, modul 3
##      discuri pe aceeasi pata, inmultite intre ele.
##   2. BLEND_MODE_MUL NU SE COMPORTA CA IN NOTA DE MAI SUS. Masurat: un disc cu
##      vertex ALB (identitatea inmultirii) intunecat tot solul la 0,46 din
##      luminanta (47 vs 101 fara disc), iar centrul 0,98 / 0,85 / 0,70 / 0,40 a
##      dat 44 / 43 / 42 / 38 — adica valoarea de vertex abia conteaza. Nu am
##      gasit mecanismul (nu e ceata: la fel cu --no-fog); cum 3 discuri
##      stivuite dau ~0,1, de-aici "pata neagra". Nu se poate regla un lucru
##      care nu raspunde, deci contactul moale foloseste ALFA clasica.
## Aici: un disc per pata (cel cu raza maxima), maro de sol cu alfa
## PROP_SOFT_STRENGTH la centru si platou pana la t=0,4 apoi smoothstep pana la 0 la margine, pe 3
## inele si 10 felii: marginea se topeste, fara contur. Alfa nu se inmulteste
## la suprapunere (1-(1-a)^n), deci vecinii nu mai fac placa neagra.
const PROP_SOFT_SEGMENTS: int = 10
const PROP_SOFT_STRENGTH: float = 0.6
const PROP_SOFT_GROUND_MULT: float = 0.05
const PROP_SOFT_RINGS := [0.5, 0.75, 1.0]

## Culoarea contactului moale: tema o poate fixa (`prop_contact_tint`), altfel e
## culoarea solului temei, foarte intunecata. Un maro fix pe zapada (Baikal) sau
## pe iarba (Fiordland) iesea pata de rugina; solul inchis ramane in familia lui.
func _prop_contact_soft_tint() -> Color:
	var t: Variant = theme_flag("prop_contact_tint", null)
	if t is Color:
		return t
	var g := theme_ground_tint
	return Color(g.r * PROP_SOFT_GROUND_MULT, g.g * PROP_SOFT_GROUND_MULT,
			g.b * PROP_SOFT_GROUND_MULT)


## Un singur disc per pata de 0,5 m (si cota bazei la 0,25 m): cel mai larg.
## Pastreaza ordinea primei aparitii, ca rezultatul sa fie determinist.
func _dedupe_contact_discs(discs: PackedVector4Array) -> PackedVector4Array:
	var best: Dictionary = {}
	var order: Array[String] = []
	for i in discs.size():
		var d := discs[i]
		var k := "%d|%d|%d" % [roundi(d.x * 2.0), roundi(d.y * 2.0), roundi(d.w * 4.0)]
		if not best.has(k):
			best[k] = i
			order.append(k)
		elif discs[int(best[k])].z < d.z:
			best[k] = i
	var out := PackedVector4Array()
	var flat := PackedByteArray()
	for k in order:
		var i: int = best[k]
		out.append(discs[i])
		if not _disc_flat.is_empty():
			flat.append(_disc_flat[i])
	_disc_flat = flat
	return out


## Mesh-ul contactului moale, INDEXAT si construit direct in vectori impachetati:
## SurfaceTool cu 3 apeluri pe varf (esalonat pe ~140k de triunghiuri) a costat
## +0,4 s la incarcarea Track19; un varf partajat intre felii si fara normale
## (materialul e neluminat) taie munca de cateva ori.
func _soft_discs_mesh(discs: PackedVector4Array) -> ArrayMesh:
	var seg := PROP_SOFT_SEGMENTS
	var ring_t: Array[float] = [0.0]
	for t in PROP_SOFT_RINGS:
		ring_t.append(float(t))
	var rings := ring_t.size()
	var ring_a := PackedFloat32Array()
	for t in ring_t:
		ring_a.append(PROP_SOFT_STRENGTH * (1.0 - smoothstep(0.4, 1.0, t)))
	var cs := PackedFloat32Array()
	var sn := PackedFloat32Array()
	for k in seg:
		var ang := TAU * float(k) / float(seg)
		cs.append(cos(ang))
		sn.append(sin(ang))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var tint := _prop_contact_soft_tint()
	var di := -1
	var flat_on := not _disc_flat.is_empty()
	var rim_y := PackedFloat64Array()
	rim_y.resize(seg)
	for d in discs:
		di += 1
		var cx: float = d.x
		var cz: float = d.y
		var r: float = d.z
		var gy: float = _sampler.ground_y(cx, cz)
		if absf(d.w - gy) > PROP_AO_SEAT_TOL:
			continue
		var cy := gy + PROP_AO_LIFT
		if flat_on and _disc_flat[di] == 1:
			rim_y.fill(cy)
		else:
			for k in seg:
				rim_y[k] = _rim_y(cx + cs[k] * r, cz + sn[k] * r, cy)
		var base := verts.size()
		# Varful 0 = centrul; apoi inelele 1..rings-1, `seg` varfuri fiecare.
		verts.append(Vector3(cx, cy, cz))
		cols.append(Color(tint.r, tint.g, tint.b, ring_a[0]))
		for ri in range(1, rings):
			var t: float = ring_t[ri]
			var col := Color(tint.r, tint.g, tint.b, ring_a[ri])
			for k in seg:
				verts.append(Vector3(cx + cs[k] * r * t, lerpf(cy, rim_y[k], t),
						cz + sn[k] * r * t))
				cols.append(col)
		# Evantai central + fasii intre inele; fata in sus (CULL_BACK).
		for k in seg:
			var k2 := (k + 1) % seg
			idx.append(base)
			idx.append(base + 1 + k)
			idx.append(base + 1 + k2)
		for ri in range(1, rings - 1):
			var in0 := base + 1 + (ri - 1) * seg
			var out0 := base + 1 + ri * seg
			for k in seg:
				var k2 := (k + 1) % seg
				idx.append(in0 + k)
				idx.append(out0 + k)
				idx.append(out0 + k2)
				idx.append(in0 + k)
				idx.append(out0 + k2)
				idx.append(in0 + k2)
	if verts.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Cota unui vertex de pe marginea discului: urmareste terenul, dar nu se
## departeaza de centru mai mult decat PROP_AO_RELIEF. Asa discul ramane o pata
## intinsa pe sol si pe teren frant, in loc sa devina o panza verticala.
const PROP_AO_RELIEF: float = 0.6

func _rim_y(wx: float, wz: float, center_y: float) -> float:
	var y := _sampler.ground_y(wx, wz) + PROP_AO_LIFT
	return clampf(y, center_y - PROP_AO_RELIEF, center_y + PROP_AO_RELIEF)


var _prop_ao_mat: StandardMaterial3D

## Materialul contactului moale: alfa clasica, neluminat, culoarea si alfa din
## vertecsi. Nu scrie adancime (suprafata lipita de sol).
func _prop_contact_soft_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m

func _prop_contact_material() -> StandardMaterial3D:
	if _prop_ao_mat != null:
		return _prop_ao_mat
	var m := StandardMaterial3D.new()
	# NEILUMINAT: o umbra nu se lumineaza de la soare. Fara asta discul primea
	# lumina directionala si se DESCHIDEA exact acolo unde bate soarele, adica
	# fix unde trebuia sa fie mai inchis.
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# MUL fara canal alfa: intunecarea e in CULOARE (gri spre alb la margine),
	# nu in transparenta. Alb = 1.0 = identitatea inmultirii, deci marginea
	# discului dispare exact ca inainte, dar fara ca alfa sa mai poata scoate
	# un contur.
	m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	# Fara scriere in adancime: sunt suprafete transparente lipite de sol.
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_BACK
	_prop_ao_mat = m
	return _prop_ao_mat


func _cliff_positions() -> PackedVector2Array:
	var out := PackedVector2Array()
	var cliffs := get_node_or_null("Cliffs")
	if cliffs == null:
		return out
	for child in cliffs.get_children():
		if child is StaticBody3D:
			continue # corpul de coliziune, nu un nod vizual
		var n := child as Node3D
		if n != null:
			out.append(Vector2(n.position.x, n.position.z))
	return out


## Umbra coapta la baza falezelor, ca factor multiplicativ (1.0 = neatins).
##
## Completeaza umbrele dinamice, nu le dubleaza: astea sunt OMNIPREZENTE (nu
## depind de unghiul soarelui si nu se opresc la SHADOW_DISTANCE), deci dau
## contactul fin de peste tot, inclusiv pe falezele departate unde cascada nu mai
## ajunge. Costa cateva inmultiri la generare si zero la runtime.
##
## Cand au intrat umbrele dinamice, CLIFF_AO_STRENGTH a coborat de la 0.45 la
## 0.22 — cele doua se aduna si baza iesea aproape neagra.
func _cliff_shadow(v: Vector3, cliff_xz: PackedVector2Array) -> float:
	if cliff_xz.is_empty():
		return 1.0
	var p := Vector2(v.x, v.z)
	var nearest_sq := INF
	for c in cliff_xz:
		nearest_sq = minf(nearest_sq, p.distance_squared_to(c))
	var d := sqrt(nearest_sq)
	if d >= CLIFF_AO_RADIUS:
		return 1.0
	# Cadere patratica: umbra e concentrata langa piatra, nu o pata larga.
	var t := d / CLIFF_AO_RADIUS
	return 1.0 - CLIFF_AO_STRENGTH * (1.0 - t) * (1.0 - t)


## Textura incarcata doar daca exista (inainte de prima generare lipsesc).
func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func start_point() -> Vector3:
	return baked[0]

func start_direction() -> Vector3:
	return (baked[1] - baked[0]).normalized()

# -------------------------------------------------------------- constructie

func _build_curve() -> void:
	curve = Curve3D.new()
	curve.bake_interval = 3.0
	var pts := _points()
	var n := pts.size()
	for i in n + 1:
		var p := pts[i % n]
		var prev := pts[(i - 1 + n) % n]
		var next := pts[(i + 1) % n]
		var tangent := (next - prev) * 0.22
		curve.add_point(p, -tangent, tangent)
	baked = curve.get_baked_points()
	if baked.size() > 1 and baked[0].distance_to(baked[baked.size() - 1]) < 0.5:
		baked.remove_at(baked.size() - 1)
	# Distante cumulate — pentru coordonate UV continue de-a lungul soselei.
	_dists = PackedFloat32Array()
	_dists.resize(baked.size() + 1)
	_dists[0] = 0.0
	for i in baked.size():
		var j := (i + 1) % baked.size()
		_dists[i + 1] = _dists[i] + baked[i].distance_to(baked[j])
	_build_routes()


## Ruta 0 = bucla principala; 1+ = scurtaturi.
##
## `baked` / `_dists` / `curve` raman EXACT ce erau — sunt ruta 0 privita direct.
## Asa tot codul care le citeste (teren, decor, faleze, hazarde, popici, sonde)
## functioneaza neschimbat, iar rutele sunt o adaugire, nu o rescriere.
func _build_routes() -> void:
	routes.clear()
	var main := TrackRoute.new()
	main.baked = baked
	main.dists = _dists
	main.half_width = half_width
	main.closed = true
	main.label = "principal"
	routes.append(main)
	# Cele din cod INTAI, cele desenate dupa: ordinea rutelor e stabila pentru
	# sonde si mesaje, iar un nod adaugat in editor nu renumeroteaza benzile
	# declarate in cod.
	for spec in _branch_specs() + _node_branches():
		var branch := _make_branch(spec)
		if branch != null:
			routes.append(branch)
	# Ocolurile hazardelor, DUPA benzile declarate: ordinea rutelor ramane
	# stabila pentru sonde, iar un pasaj rotativ adaugat in scena nu
	# renumeroteaza scurtaturile de dinaintea lui.
	#
	# Vin de la nod, nu din `_node_branches()`, fiindca punctele lor nu sunt
	# desenate: se CALCULEAZA din geometria hazardului, care se muleaza la
	# randul ei pe ruta 0 — deci trebuie cerute dupa ce ruta 0 e in lista.
	# Vezi `RotatingSpanHazard.detour_route_spec`.
	for spec in _span_detours():
		var detour := _make_branch(spec)
		if detour != null:
			routes.append(detour)


## Ocolurile cerute de pasajele rotitoare, ca specificatii de banda.
func _span_detours() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var nodes: Array[Node] = []
	_collect_span_holes(self, nodes)
	for node in nodes:
		if not node.has_method("detour_route_spec"):
			continue
		var spec: Dictionary = node.call("detour_route_spec", self)
		if not spec.is_empty():
			out.append(spec)
	return out


## Toate punctele coapte ale benzilor SECUNDARE, intr-o singura lista.
##
## Le primeste [TrackSideSampler] ca sa stie ca si acolo e drum: terenul le
## urmareste cota, iar decorul le ocoleste.
func _branch_corridor_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(1, routes.size()):
		# O banda in aer (TrackBranch.elevated) nu e coridor: terenul n-o vede.
		if routes[i].elevated:
			continue
		out.append_array(routes[i].baked)
	return out


## Punctele coapte ale benzilor DE PE USCAT (drum de tara, pietris): pentru
## ele samplerul si sapa terenul pana la cota benzii, nu doar il ridica.
## Bancul de nisip ("sand") ramane pe lista de ridicare doar. Vezi
## TrackSideSampler._carve_branches.
func _branch_carve_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(1, routes.size()):
		# "deck" pe uscat (Ha Long, #594) pastreaza comportamentul lui "sand":
		# se schimba doar ce se VEDE, nu terenul din jur.
		if routes[i].surface != "sand" and routes[i].surface != "deck" 				and not routes[i].elevated:
			out.append_array(routes[i].baked)
	return out


## Conturul lagunei in forma pe care o vrea samplerul.
func _lagoon_poly() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in _lagoon_points():
		out.append(p)
	return out


## Suprafata benzilor secundare.
##
## NU refoloseste _build_road(): scurtatura din Okinawa e un banc de nisip
## submers, nu sosea. Fara borduri, fara linie de mijloc, fara umeri, fara
## pereti — si cu nisip coraligen in loc de asfalt. Asta e si diferenta pe care
## trebuie s-o citesti din mers ca sa stii ca intri pe alta banda.
##
## Fiecare banda isi alege RETETA dupa `TrackRoute.surface` (vezi acolo):
## "sand" e panglica plata de pana acum, neschimbata cu un pixel; "dirt_road"
## si "gravel" trec prin `_build_branch_dirt`.
func _build_branch_surfaces() -> void:
	for bi in range(1, routes.size()):
		var r := routes[bi]
		var n := r.count()
		if n < 2:
			continue
		# Banda care isi aduce carosabilul (rampa de serviciu a pasajului
		# rotativ) nu primeste nici foaie, nici parapeti — le are deja de la
		# nodul care a construit-o. Vezi `TrackRoute.no_surface`.
		if r.no_surface:
			continue
		match r.surface:
			"dirt_road":
				_build_branch_dirt(r, true)
			"gravel":
				_build_branch_dirt(r, false)
			"deck":
				_build_branch_deck(r)
			_:
				_build_branch_sand(r)
		if r.elevated:
			_build_branch_rails(r)
		if not r.fence.is_empty():
			_build_branch_fence(r)


## Cat de aproape de capetele unei benzi in aer NU se pune parapet.
##
## Capatul benzii `elevated` e lipit de MARGINEA soselei (vezi _branch_end),
## deci pe primii metri masina inca trece dintr-o suprafata in cealalta: un
## parapet acolo ar fi un zid pus fix in dreptul racordului. 5 m e o lungime de
## masina si jumatate — cat sa treaca, prea putin cat sa apuce sa alunece.
const BRANCH_RAIL_SKIP: float = 5.0

## Cat spatiu se lasa intre parapetul benzii si marginea soselei.
##
## Vezi `_branch_rail_clear`: sub atat, parapetul ar sta PE carosabil.
const BRANCH_RAIL_CLEAR: float = 1.5


## Parapetul unei benzi IN AER.
##
## De ce exista: banda telecabinei e o panglica de 8 m suspendata peste apa, si
## pana aici n-avea nimic pe margini. Masurat cu ProbeRace pe seed 2 (2 rulari
## din 3, si aceleasi coordonate raportate independent de doua sesiuni):
## Autobuzul intra pe ea, aluneca lateral la 7-50 m de la capat si cade in
## volumul de repunere al marii — apoi e repus, o ia iar pe scurtatura si cade
## iar, la fiecare ciclu, 15 repuneri intr-o cursa. Nu era nedeterminism Jolt:
## era o panglica ingusta fara buza, luata la 25 m/s de masina cea mai grea.
##
## Acelasi argument (si acelasi mesh) ca parapetul de tablier din _build_walls:
## "fara ea, bumping-ul pe tablierul cu apa pe ambele parti arunca masinile in
## golf". O banda in aer E un tablier.
##
## Nu se emite decat pentru benzile `elevated` — adica, azi, doar Chongqing.
func _build_branch_rails(r: TrackRoute) -> void:
	var n := r.count()
	if n < 3:
		return
	var total: float = r.dists[n - 1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var emitted := false
	for side_sign: float in [-1.0, 1.0]:
		for i in n - 1:
			var j := i + 1
			# Capetele raman deschise: acolo se face racordul cu asfaltul.
			if r.dists[i] < BRANCH_RAIL_SKIP:
				continue
			if total - r.dists[j] < BRANCH_RAIL_SKIP:
				continue
			var b0 := r.baked[i] + r.side_at(i) * r.half_width * side_sign
			var b1 := r.baked[j] + r.side_at(j) * r.half_width * side_sign
			# ... si nici acolo unde parapetul ar cadea PE sosea.
			if not _branch_rail_clear(b0) or not _branch_rail_clear(b1):
				continue
			var t0 := b0 + Vector3.UP * WALL_HEIGHT
			var t1 := b1 + Vector3.UP * WALL_HEIGHT
			st.add_vertex(b0); st.add_vertex(t0); st.add_vertex(b1)
			st.add_vertex(t0); st.add_vertex(t1); st.add_vertex(b1)
			emitted = true
	if not emitted:
		return
	st.generate_normals()
	# `_deck_color()`, nu CONCRETE direct: e acelasi parapet ca `WallDeck`, deci
	# aceeasi culoare si acelasi material din cache (#504: pe Chongqing, noaptea,
	# betonul crud iesea ca o dunga gri deschis peste tot tablierul).
	_add_mesh_with_collision(st.commit(), _deck_color(),
		null, 1.0, 0.5, BaseMaterial3D.CULL_DISABLED,
		null, null, true, null, "TunnelShell")


## Are voie sa stea un parapet de banda in punctul asta?
##
## Nu si daca punctul e pe carosabilul buclei principale. `BRANCH_RAIL_SKIP`
## masoara pe LUNGIMEA benzii si ajunge cat timp banda se desprinde in unghi
## drept: dupa cativa metri e deja in lateral, departe de asfalt. O banda care
## pleaca TANGENT (TrackBranch.entry_at) merge insa zeci de metri pe langa
## marginea soselei, iar parapetul ei dinspre drum ar fi un zid ridicat pe banda
## din dreapta a soselei. Masurat pe Chongqing inainte de verificarea asta:
## Politia lovea parapetul de 25 de ori intr-o cursa si pierdea 27% din tur in
## afara soselei — un singur pilot, mereu acelasi, mereu la fractia 0.42.
func _branch_rail_clear(p: Vector3) -> bool:
	var i := routes[0].closest_index_global(p)
	var lat := routes[0].lateral_distance(i, p)
	return lat > width_at_index(i) + BRANCH_RAIL_CLEAR


## Inaltimea peretelui nevazut al gardului de banda (m peste sol). Cat sa
## opreasca o masina, nu cat sa para un zid: un gard de 1,25 m e trecut peste
## doar dintr-o saritura, si atunci e corect sa fie trecut.
const BRANCH_FENCE_WALL_H: float = 1.3
## Cat coboara peretele sub sol, ca o roata care a urcat pe marginea ingropata
## a benzii sa nu se strecoare pe sub el.
const BRANCH_FENCE_WALL_SINK: float = 0.5


## Gardul de pe marginile unei benzi (`TrackBranch.edge_fence`).
##
## De ce in Track si nu asezat de mana: linia gardului e marginea benzii pe
## care o construieste CHIAR codul asta — capetele vin de pe bucla, la
## fractiile de racord (`_make_branch`), nu din cele 5 puncte desenate. Un gard
## asezat de mana ar ramane in urma la prima ajustare de traseu, exact ca un
## capat de banda desenat de mana (antetul lui TrackBranch).
##
## Vizualul: cate un [MultiMeshInstance3D] pe nod de GLB (stalpi, rigle,
## panouri), pe materialul lumii — trei desene pe toata banda, zero materiale
## in plus. Riglele si panourile se intind pe golul REAL dintre doi stalpi
## (scale.x), deci pe curba nu raman fante si nu se suprapun.
##
## Coliziunea (optionala, `solid`): un perete CONTINUU pe linia stalpilor, nu
## un corp pe stalp — vezi `TrackBranch.edge_fence_solid`.
func _build_branch_fence(r: TrackRoute) -> void:
	var n := r.count()
	if n < 3:
		return
	var trim := float(r.fence.get("trim", 8.0))
	var total: float = r.dists[n - 1]
	_build_fence_run(r, r.fence, trim, total - trim, true,
		"BranchFence_%s" % r.label, "BranchFence")


## Gardurile declarate pe BUCLA PRINCIPALA ([method _road_fences]): acelasi
## gard ca pe banda, pe un interval de fractii, pe ambele margini.
##
## Primul consumator: vadul de pe Ha Long (11 dec 2026). Soseaua coboara sub
## apa pe canalul joncii, iar apa e opaca (jad): fara stalpi nu se vede pe unde
## merge drumul, iar langa el canalul are 6 m. Stalpii cu panouri sunt limbajul
## digului de maree de pe aceeasi pista — „aici e drumul, sub apa”.
func _build_road_fences() -> void:
	var decl := _road_fences()
	if decl.is_empty() or routes.is_empty():
		return
	var main := routes[0]
	var total: float = _dists[baked.size()]
	var k := 0
	for d in decl:
		var spec: Dictionary = d
		var a := float(spec.get("from", 0.0)) * total
		var b := float(spec.get("to", 0.0)) * total
		if b <= a:
			push_warning("Track: gard pe sosea cu interval gol (%s)" % str(spec))
			continue
		_build_fence_run(main, spec, a, b, false, "RoadFence_%d" % k, "RoadFence")
		k += 1


## Un gard pe [d_from, d_to] metri din ruta `r`, pe ambele margini.
## `check_main`: sare stalpii care ar cadea pe bucla (gardul unei benzi langa
## racord); pe bucla insasi e fals. Vezi antetul lui `_build_branch_fence`.
func _build_fence_run(r: TrackRoute, spec: Dictionary, d_from: float,
		d_to: float, check_main: bool, holder_name: String,
		body_name: String) -> void:
	var scene := spec.get("scene") as PackedScene
	var n := r.count()
	if scene == null or n < 3:
		return
	var parts := _fence_parts(scene)
	if not parts.has("Fence_Post") or not parts.has("Fence_Rails"):
		push_warning("Track: gardul '%s' n-are Fence_Post/Fence_Rails — se ignora"
			% scene.resource_path)
		return
	# Lungimea modelului = cat acopera riglele lui pe X (de la stalp la stalp).
	var rails_mesh := (parts["Fence_Rails"] as Array)[0] as Mesh
	var model_span := maxf(rails_mesh.get_aabb().end.x, 0.5)
	var run := d_to - d_from
	if run < 2.0:
		return
	var bays := maxi(1, int(round(run / maxf(float(spec.get("spacing", 2.4)), 0.5))))
	var step := run / float(bays)
	var inset := float(spec.get("inset", 0.4))
	var board_every := int(spec.get("board_every", 2))
	# Modulul coboara cu `sink` sub suprafata: stalpul e ingropat, deci pe
	# marginea coborata a benzii nu ramane aer sub el (vezi TrackBranch).
	var sink := Vector3.DOWN * float(spec.get("sink", 0.3))
	var stem := scene.resource_path.get_file().get_basename()
	var xf_post: Array[Transform3D] = []
	var xf_rail: Array[Transform3D] = []
	var xf_board: Array[Transform3D] = []
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any_wall := false
	var solid := bool(spec.get("solid", true))
	var lead := float(spec.get("solid_lead", 4.0))
	for side_sign: float in [-1.0, 1.0]:
		# Stalpii unei laturi; `null` acolo unde stalpul ar cadea pe sosea.
		var posts: Array = []
		# Piciorul peretelui la fiecare stalp (vezi `_fence_wall_foot`).
		var feet: Array = []
		# Marginea benzii in dreptul fiecarui stalp: de acolo coboara fusta.
		var edges: Array = []
		# Primul si ultimul stalp ASEZAT pe latura asta (nu capetele benzii):
		# latura dinspre sosea incepe mai tarziu, iar peretele trebuie sa se
		# retraga fata de stalpul ei real, nu fata de `trim`.
		var d_first := INF
		var d_last := -INF
		for k in bays + 1:
			var d := d_from + step * float(k)
			var hw := _fence_half_width(r, d)
			var lat := hw - inset
			var p := _fence_point(r, d, lat * side_sign)
			var ok := _branch_rail_clear(p) if check_main else true
			posts.append(p if ok else null)
			feet.append(_fence_wall_foot(r, d, lat * side_sign, p))
			edges.append(_fence_point(r, d, (hw + 0.02) * side_sign))
			if ok:
				d_first = minf(d_first, d)
				d_last = maxf(d_last, d)
		for k in posts.size():
			if posts[k] == null:
				continue
			var p: Vector3 = posts[k]
			# Directia stalpului: media golurilor vecine, ca pe curba sa nu
			# para rotit fata de rigle.
			var a: Vector3 = posts[k - 1] if k > 0 and posts[k - 1] != null else p
			var b: Vector3 = posts[k + 1] if k + 1 < posts.size() \
				and posts[k + 1] != null else p
			var dir := Vector3(b.x - a.x, 0.0, b.z - a.z)
			if dir.length_squared() < 0.0001:
				continue
			xf_post.append(Transform3D(_fence_basis(dir, 1.0), p + sink))
			if k + 1 >= posts.size() or posts[k + 1] == null:
				continue
			var q: Vector3 = posts[k + 1]
			var seg := q - p
			var xf := Transform3D(_fence_basis(seg, seg.length() / model_span), p + sink)
			xf_rail.append(xf)
			if board_every > 0 and k % board_every == 0:
				xf_board.append(xf)
			# Peretele: doar intre `lead` de la primul si ultimul stalp.
			var d0 := d_from + step * float(k)
			if solid and d0 >= d_first + lead - 0.01 					and d0 + step <= d_last - lead + 0.01:
				var up := Vector3.UP * BRANCH_FENCE_WALL_H
				var pb: Vector3 = feet[k]
				var qb: Vector3 = feet[k + 1]
				walls.add_vertex(pb); walls.add_vertex(p + up); walls.add_vertex(qb)
				walls.add_vertex(p + up); walls.add_vertex(q + up); walls.add_vertex(qb)
				# FUSTA digului: de la marginea benzii pana sub teren. Peretele de
				# mai sus sta pe linia stalpilor, cu 0,4 m in interiorul marginii,
				# deci sub foaia benzii ramanea o streasina de 0,4 m: o masina venita
				# din golful de alaturi intra cu acoperisul sub ea si se intepenea
				# (masurat: tot blocajele la (-133, -236), dupa coborarea peretelui).
				var pe: Vector3 = edges[k]
				var qe: Vector3 = edges[k + 1]
				var pef := Vector3(pe.x, pb.y, pe.z)
				var qef := Vector3(qe.x, qb.y, qe.z)
				walls.add_vertex(pef); walls.add_vertex(pe); walls.add_vertex(qef)
				walls.add_vertex(pe); walls.add_vertex(qe); walls.add_vertex(qef)
				any_wall = true
	var holder := Node3D.new()
	holder.name = holder_name
	add_child(holder)
	var lists := {"Fence_Post": xf_post, "Fence_Rails": xf_rail,
		"Fence_Board": xf_board}
	for part: String in lists:
		var xfs: Array[Transform3D] = lists[part]
		if xfs.is_empty() or not parts.has(part):
			continue
		var pm: Array = parts[part]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pm[0] as Mesh
		mm.instance_count = xfs.size()
		var local: Transform3D = pm[1]
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i] * local)
		var mmi := MultiMeshInstance3D.new()
		# Prefixul = numele GLB-ului: `probe_decor._source_of` atribuie vizualul
		# dupa el (altfel gardul s-ar raporta drept "procedural").
		mmi.name = "%s_%s" % [stem, part]
		mmi.multimesh = mm
		mmi.material_override = Palette.world_material()
		holder.add_child(mmi)
	if any_wall:
		walls.generate_normals()
		_add_mesh_with_collision(walls.commit(), Color.WHITE, null, 1.0, 0.5,
			BaseMaterial3D.CULL_DISABLED, null, null, false, null, body_name)


## Semi-latimea rutei la `d` metri: pe bucla variaza (`width_at_index`, ex.
## podetul de 6 m pe Ha Long), pe o banda e constanta.
func _fence_half_width(r: TrackRoute, d: float) -> float:
	if not routes.is_empty() and r == routes[0]:
		var i := clampi(r.dists.bsearch(d), 0, r.count() - 1)
		return width_at_index(i)
	return r.half_width


## Piciorul peretelui gardului: sub suprafata benzii cu BRANCH_FENCE_WALL_SINK,
## dar si pana sub TEREN, daca terenul de langa banda e mai jos.
##
## De ce pana la teren: o banda de pamant e o foaie de coliziune, fara volum. Pe
## dig, unde terenul de alaturi e cu 0,5-1,3 m mai jos (golful dintre banda si
## sosea, adancit de sapatura benzii), sub marginea foii ramane un gol in care
## intra o masina venita pe dedesubt — si ramane acolo. Masurat cu ProbeRace pe
## Ha Long (nov 2026, 8 seed-uri): 10 blocaje la (-133, -236), toate „atinge:
## BranchDirt, TerrainBody", 0 pe main. Peretele coborat pana in teren e
## flancul digului: inchide golul pe toata lungimea gardului.
##
## Terenul se citeste si la FENCE_WALL_PROBE m in afara liniei gardului: sub
## banda insasi terenul e ridicat/sapat la cota ei, deci golul se vede abia
## dincolo de margine.
func _fence_wall_foot(r: TrackRoute, d: float, lat: float, p: Vector3) -> Vector3:
	var y := p.y - BRANCH_FENCE_WALL_SINK
	if _sampler != null:
		var out_lat := lat + signf(lat) * FENCE_WALL_PROBE
		var o := _fence_point(r, d, out_lat)
		var g := minf(_sampler.ground_y(p.x, p.z), _sampler.ground_y(o.x, o.z))
		y = minf(y, g - BRANCH_FENCE_WALL_SINK)
	return Vector3(p.x, y, p.z)


## Vezi `_fence_wall_foot`.
const FENCE_WALL_PROBE: float = 1.5


## Nodurile de mesh ale unui GLB de gard, pe nume: [mesh, transformul local].
func _fence_parts(scene: PackedScene) -> Dictionary:
	var out := {}
	var root := scene.instantiate() as Node3D
	if root == null:
		return out
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		# Transformul relativ la radacina GLB-ului (de regula identitatea).
		var xf := mi.transform
		var par := mi.get_parent()
		while par != null and par != root and par is Node3D:
			xf = (par as Node3D).transform * xf
			par = par.get_parent()
		out[String(mi.name)] = [mi.mesh, xf]
	root.free()
	return out


## Baza unui modul de gard: X pe `dir` (scalat cu `stretch`), Y in sus,
## dreapta (fara oglindire — instantele oglindite de MultiMesh sunt culled).
static func _fence_basis(dir: Vector3, stretch: float) -> Basis:
	var x := dir.normalized()
	var z := x.cross(Vector3.UP).normalized()
	var y := z.cross(x).normalized()
	return Basis(x * stretch, y, z)


## Punctul de gard la distanta `d` pe banda si la `lat` metri lateral (semnul =
## latura), pe suprafata vazuta: planul benzii, coborat cat coboara marginea
## benzii de pamant acolo (`BRANCH_EDGE_SINK`), dar niciodata sub teren.
func _fence_point(r: TrackRoute, d: float, lat: float) -> Vector3:
	var n := r.count()
	var i := 0
	while i < n - 2 and r.dists[i + 1] < d:
		i += 1
	var span := maxf(r.dists[i + 1] - r.dists[i], 0.001)
	var t := clampf((d - r.dists[i]) / span, 0.0, 1.0)
	var c := r.baked[i].lerp(r.baked[i + 1], t)
	var side := r.side_at(i).lerp(r.side_at(i + 1), t).normalized()
	var p := c + side * lat
	var y := c.y
	if r.surface == "dirt_road" or r.surface == "gravel":
		var flat := RUT_GAUGE * 0.5 + RUT_HALF_W + RUT_SHOULDER
		var k := clampf((absf(lat) - flat) / maxf(r.half_width - flat, 0.01), 0.0, 1.0)
		var sink_e := r.edge_sink if r.edge_sink >= 0.0 else BRANCH_EDGE_SINK
		y += BRANCH_LIFT - sink_e * k
	if _sampler != null:
		y = maxf(y, _sampler.ground_y(p.x, p.z))
	p.y = y
	return p


## Reteta "sand": banda plata, doi vertecsi transversal, culoarea + granulatia
## din tema. E codul original al bancului de nisip din Okinawa si NU se atinge:
## orice retus vizual se face intr-o reteta noua, ca pistele existente sa nu se
## miste.
func _build_branch_sand(r: TrackRoute) -> void:
	var n := r.count()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tile := 3.5
	var u_half := r.half_width / tile
	# Banda submersa sta putin SUB cota capetelor: asa se vede de departe ca
	# intri in apa, si asa nu se bate cu asfaltul in punctele de racord.
	for i in n - 1:
		var j := i + 1
		var l0 := r.baked[i] - r.side_at(i) * r.half_width
		var r0 := r.baked[i] + r.side_at(i) * r.half_width
		var l1 := r.baked[j] - r.side_at(j) * r.half_width
		var r1 := r.baked[j] + r.side_at(j) * r.half_width
		var v0 := r.dists[i] / tile
		var v1 := r.dists[j] / tile
		st.set_uv(Vector2(-u_half, v0)); st.add_vertex(l0)
		st.set_uv(Vector2(u_half, v0)); st.add_vertex(r0)
		st.set_uv(Vector2(-u_half, v1)); st.add_vertex(l1)
		st.set_uv(Vector2(u_half, v0)); st.add_vertex(r0)
		st.set_uv(Vector2(u_half, v1)); st.add_vertex(r1)
		st.set_uv(Vector2(-u_half, v1)); st.add_vertex(l1)
	st.index()
	st.generate_normals()
	# Materialul benzii vine din TEMA, nu din cod: pe insula e nisip
	# coraligen umed, pe munte e pamant batatorit de pasune. Implicit
	# raman valorile Okinawei, ca pistele existente sa nu se schimbe cu
	# un pixel — aceeasi regula ca la orice steag de tema adaugat tarziu.
	var tint: Color = _branch_dirt_color(r)
	_add_mesh_with_collision(st.commit(), tint,
		_tex(String(theme_flag("branch_texture",
			"res://assets/textures/surface_sand.png"))),
		1.0, 0.5, BaseMaterial3D.CULL_DISABLED,
		null, null, true, null, "BranchSand")


## Reteta "deck": banda ASFALTATA — un tablier de viaduct, nu o panglica.
##
## De ce exista, cand aveam deja "sand", "dirt_road" si "gravel": toate trei
## sunt suprafete NEPAVATE, si prin proiect n-au marcaje (un banc de nisip nu
## poarta linie de mijloc — vezi si _build_center_line, care iese pe
## `road_is_loose`). Pe Chongqing scurtatura nu e insa o poteca, e o rampa de
## beton peste golf, iar la volan, noaptea, "gravel" a iesit exact reprosul
## dezvoltatorului: o panglica de o singura culoare, "un drum prin care nu vezi
## nimic". Trecerea de la gri inchis la gri deschis n-a rezolvat nimic —
## VALOAREA se schimbase, CITIREA nu: variatia fina de fagas si marginile care
## se topesc in teren se sting complet la lumina de noapte si de la 10 m in
## spatele masinii.
##
## Un drum se citeste din trei lucruri, si toate trei sunt AICI, nu in nuanta:
##   1. SUPRAFATA e asfalt — aceleasi doua treceri de textura ca soseaua
##      principala (micro 3.5 m + macro 45 m) si aceeasi familie de culoare.
##      Materialul e cel din cache-ul soselei cand culorile coincid, deci
##      costul in materiale e ZERO pe soseaua care are deja asfalt.
##   2. MARCAJ DE AX: linie discontinua, acelasi pas si aceeasi latime ca pe
##      bucla principala (2.8 m linie / 6.5 m pas / 0.36 m latime), ca ochiul
##      s-o recunoasca drept acelasi obiect.
##   3. BORDURI: doua benzi albe continue pe umeri, plus buza de beton care
##      exista deja din parapet. Astea dau LATIMEA — pe un tablier fara ele nu
##      stii unde se termina banda pana nu cazi de pe ea.
##
## Coliziunea e planul benzii (marcajele stau la 4.5 cm deasupra, ca pe sosea,
## si sunt pur vizuale).
func _build_branch_deck(r: TrackRoute) -> void:
	var n := r.count()
	var hw := r.half_width
	var tile := 3.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u_half := hw / tile
	# TRECEREA DE LA CAPETE (#504): tablierul e deliberat mai DESCHIS decat
	# soseaua (vezi `branch_tint` din tema), dar primii metri — fara marcaje — cad
	# PESTE asfaltul buclei, si din banda de rulare se vedea o placa gri taiata
	# drept chiar inainte de urcare. Culoarea de vertex doar INTUNECA, deci
	# capetele pornesc de la nuanta soselei (raport <= 1 fata de nuanta
	# tablierului) si urca la alb pe DECK_BLEND_M metri.
	var deck_base: Color = _branch_dirt_color(r)
	var road_ratio := Color(
		minf(asphalt_color().r / maxf(deck_base.r, 0.001), 1.0),
		minf(asphalt_color().g / maxf(deck_base.g, 0.001), 1.0),
		minf(asphalt_color().b / maxf(deck_base.b, 0.001), 1.0))
	var total_len: float = r.dists[n - 1]
	for i in n - 1:
		var j := i + 1
		var l0 := r.baked[i] - r.side_at(i) * hw
		var r0 := r.baked[i] + r.side_at(i) * hw
		var l1 := r.baked[j] - r.side_at(j) * hw
		var r1 := r.baked[j] + r.side_at(j) * hw
		var v0 := r.dists[i] / tile
		var v1 := r.dists[j] / tile
		var c0 := _deck_end_blend(r.dists[i], total_len, road_ratio)
		var c1 := _deck_end_blend(r.dists[j], total_len, road_ratio)
		st.set_uv(Vector2(-u_half, v0)); st.set_uv2(Vector2(-u_half, v0) * 0.078); st.set_color(c0)
		st.add_vertex(l0)
		st.set_uv(Vector2(u_half, v0)); st.set_uv2(Vector2(u_half, v0) * 0.078); st.set_color(c0)
		st.add_vertex(r0)
		st.set_uv(Vector2(-u_half, v1)); st.set_uv2(Vector2(-u_half, v1) * 0.078); st.set_color(c1)
		st.add_vertex(l1)
		st.set_uv(Vector2(u_half, v0)); st.set_uv2(Vector2(u_half, v0) * 0.078); st.set_color(c0)
		st.add_vertex(r0)
		st.set_uv(Vector2(u_half, v1)); st.set_uv2(Vector2(u_half, v1) * 0.078); st.set_color(c1)
		st.add_vertex(r1)
		st.set_uv(Vector2(-u_half, v1)); st.set_uv2(Vector2(-u_half, v1) * 0.078); st.set_color(c1)
		st.add_vertex(l1)
	st.index()
	st.generate_normals()
	# Aceeasi impartire la media macro-ului ca pe sosea (_build_road): fara ea
	# a doua trecere ar intuneca banda cu ~10%.
	var base: Color = _branch_dirt_color(r)
	var deck_color := Color(
		base.r / ASPHALT_MACRO_MEAN,
		base.g / ASPHALT_MACRO_MEAN,
		base.b / ASPHALT_MACRO_MEAN)
	# CULL_DISABLED, nu CULL_BACK ca pe sosea: windingul benzii vine din ordinea
	# punctelor desenate in .tscn si nu e garantat in sus (masurat — cu
	# CULL_BACK tablierul dispare complet si raman doar marcajele plutind).
	_add_mesh_with_collision(st.commit(), deck_color,
		_tex("res://assets/textures/surface_asphalt.png"), 0.82, 0.3,
		BaseMaterial3D.CULL_DISABLED, null,
		_tex("res://assets/textures/surface_asphalt_macro.png"),
		true, null, "BranchDeck")
	_build_branch_markings(r)


## Cat dureaza trecerea de la nuanta soselei la nuanta tablierului, la fiecare
## capat al unei benzi `deck` (m). Ceva mai lunga decat gura fara marcaje (6 m).
const DECK_BLEND_M: float = 16.0


## Culoarea de vertex a tablierului la distanta `d` pe banda: nuanta soselei la
## capete, alb (= nuanta tablierului) dupa DECK_BLEND_M.
func _deck_end_blend(d: float, total: float, road_ratio: Color) -> Color:
	var from_end := minf(d, total - d)
	var t := smoothstep(0.0, DECK_BLEND_M, from_end)
	return road_ratio.lerp(Color.WHITE, t)



## Latimea unei linii discontinue de ax pe banda (jumatate, in metri).
const BRANCH_DASH_HALF_W: float = 0.18
## Lungimea unei linii si pasul intre inceputurile a doua linii.
const BRANCH_DASH_LEN: float = 2.8
const BRANCH_DASH_STEP: float = 6.5
## Latimea benzii albe continue de pe umar.
const BRANCH_EDGE_W: float = 0.30
## Cat de departe de marginea benzii sta banda alba de umar.
const BRANCH_EDGE_INSET: float = 0.45
## Inaltimea marcajelor peste planul benzii — aceeasi ca pe sosea.
const BRANCH_MARK_LIFT: float = 0.045


## Marcajele benzii asfaltate: ax discontinuu + doua benzi albe pe umeri.
##
## Un singur mesh si o singura culoare (aceeasi vopsea ca `_build_center_line`),
## deci un singur material — si acela deja in cache daca pista are linie de ax.
func _build_branch_markings(r: TrackRoute) -> void:
	var n := r.count()
	if n < 3:
		return
	var total: float = r.dists[n - 1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := Vector3.UP * BRANCH_MARK_LIFT
	var emitted := false
	# 1. AXUL, discontinuu. Se sare peste primii si ultimii metri: acolo banda
	# se racordeaza la asfaltul buclei, si o linie acolo s-ar bate cu marcajul
	# soselei.
	var d := 6.0
	var idx := 0
	while d < total - 8.0:
		while idx + 1 < n and r.dists[idx + 1] < d:
			idx += 1
		var i := mini(idx, n - 2)
		var dir := (r.baked[i + 1] - r.baked[i]).normalized()
		var side := r.side_at(i)
		var a := r.baked[i] + dir * (d - r.dists[i]) + lift
		var b := a + dir * BRANCH_DASH_LEN
		st.add_vertex(a - side * BRANCH_DASH_HALF_W)
		st.add_vertex(a + side * BRANCH_DASH_HALF_W)
		st.add_vertex(b - side * BRANCH_DASH_HALF_W)
		st.add_vertex(a + side * BRANCH_DASH_HALF_W)
		st.add_vertex(b + side * BRANCH_DASH_HALF_W)
		st.add_vertex(b - side * BRANCH_DASH_HALF_W)
		d += BRANCH_DASH_STEP
		emitted = true
	# 2. BENZILE DE UMAR, continue pe ambele parti. Ele dau latimea benzii —
	# fara ele, la 10 m in spate si noaptea, tablierul se termina in nimic.
	var inner := r.half_width - BRANCH_EDGE_INSET - BRANCH_EDGE_W
	var outer := r.half_width - BRANCH_EDGE_INSET
	if inner > BRANCH_DASH_HALF_W + 0.3:
		for side_sign: float in [-1.0, 1.0]:
			for i in n - 1:
				var j := i + 1
				if r.dists[i] < 4.0 or total - r.dists[j] < 4.0:
					continue
				var s0 := r.side_at(i) * side_sign
				var s1 := r.side_at(j) * side_sign
				var a0 := r.baked[i] + s0 * inner + lift
				var a1 := r.baked[i] + s0 * outer + lift
				var b0 := r.baked[j] + s1 * inner + lift
				var b1 := r.baked[j] + s1 * outer + lift
				st.add_vertex(a0); st.add_vertex(a1); st.add_vertex(b0)
				st.add_vertex(a1); st.add_vertex(b1); st.add_vertex(b0)
				emitted = true
	if not emitted:
		return
	st.generate_normals()
	_add_visual_mesh(st.commit(), Color(0.92, 0.9, 0.78))


## Culoarea pamantului unei benzi: a nodului daca a cerut una, altfel a temei,
## altfel nisipul coraligen al Okinawei (implicitul istoric).
func _branch_dirt_color(r: TrackRoute) -> Color:
	if r.tint.a > 0.0:
		return Color(r.tint.r, r.tint.g, r.tint.b, 1.0)
	var branch_tint: Variant = theme_flag("branch_tint", null)
	return branch_tint if branch_tint != null \
		else Palette.color(Palette.CORAL_SAND).darkened(0.22)


## Ecartamentul fagaselor (m intre axele celor doua urme) si jumatatea latimii
## unei urme. Masinile de jucarie au ~1.6-1.9 m intre roti; ecartamentul e al
## drumului, nu al masinii — pe un drum umblat toate rotile cad in aceleasi
## urme, si de aceea exista fagase.
const RUT_GAUGE: float = 1.7
const RUT_HALF_W: float = 0.32
## Cat de departe de marginea urmei se mai vede pamant curat inainte ca
## iarba sa inceapa sa castige spre margine.
const RUT_SHOULDER: float = 0.6
## Ridicarea vizuala a benzii peste planul de coliziune — acelasi rol ca
## ROAD_CROWN pe sosea: fizica ramane pe planul benzii, ochiul vede fagasele.
const BRANCH_LIFT: float = 0.02
## Cat coboara MARGINEA benzii sub planul ei, ca sa se ingroape in teren.
## Terenul sta la TrackSideSampler.BRANCH_DROP (0.25) sub banda; marginea
## coboara mai jos de atat, deci linia vizibila a drumului e unde suprafata
## benzii intra in pajiste — o linie pe care o deseneaza doua suprafete si
## zgomotul terenului, nu o muchie de mesh. Asta, plus `edge_noise`, e ce
## face marginea sa para calcata, nu trasa. Intra si in coliziune (o panta de
## ~20% pe ultimul metru si ceva), ca rotile de la margine sa stea pe ce vad.
const BRANCH_EDGE_SINK: float = 0.35
## Media texturii macro folosite pe banda (surface_sand_macro), la care se
## imparte culoarea ca a doua trecere sa n-o intunece. Vezi SAND_MACRO_MEAN.
const BRANCH_MACRO_MEAN: float = SAND_MACRO_MEAN


## Reteta "dirt_road" (cu fagase si iarba) / "gravel" (fara).
##
## De ce arata a drum de tara si nu a dreptunghi maro — cele patru lucruri pe
## care banda veche nu le avea:
##   1. SECTIUNE: 11 vertecsi transversal, nu 2. Doua fagase adancite cu
##      `rut_depth` la ecartament fix (RUT_GAUGE), brazda dintre ele, umeri,
##      margini. Adancitura se citeste din umbra chiar la 4 cm — normalele
##      generate o vand.
##   2. CULOARE PE VERTEX: urmele sunt pamant deschis, batatorit; brazda e
##      iarba (cat cere `grass_center`, in pete, nu uniform); marginile ajung
##      la CULOAREA TERENULUI, deci banda se dizolva in pajiste in loc sa se
##      termine cu o linie. Materialul e maximul pe canale dintre pamant si
##      iarba, iar vertecsii coboara din el (culorile de vertex doar
##      INTUNECA — vezi _road_shade).
##   3. MARGINI ZDRENTUITE: vertexul exterior iese/intra cu `edge_noise` metri,
##      dupa un zgomot in coordonate de LUME (nu de distanta parcursa, altfel
##      ies valuri regulate).
##   4. A DOUA TRECERE DE TEXTURA (macro, UV2), ca soseaua si terenul: fara ea
##      granulatia de 3.5 m se repeta identic pe 200 m si ochiul o prinde.
## Plus smocurile de iarba (TrackGrass) pe margini si pe brazda, care sunt
## singurul lucru „3D" din tot pachetul si cel care vinde restul.
##
## COLIZIUNEA e planul benzii (fara fagase — alea sunt vizuale, ca ROAD_CROWN),
## cu marginile ingropate (BRANCH_EDGE_SINK) si, doar daca `bumpiness` > 0, cu
## denivelarile — atunci suspensia le simte.
func _build_branch_dirt(r: TrackRoute, with_ruts: bool) -> void:
	var n := r.count()
	var hw := r.half_width
	var tile := 3.5
	# Culorile-tinta, in „unitati de material" (inainte de textura):
	#   dirt  = pamantul benzii (tema / nod), ce se vedea si pana acum
	#   dust  = urmele batatorite, putin mai deschise si mai calde (praf)
	#   grass = terenul de langa, ca marginile sa se topeasca in el
	var dirt := _branch_dirt_color(r)
	var dust := dirt.lightened(0.16)
	var grass_v: Variant = theme_flag("inland_tint", null)
	var grass: Color = grass_v if grass_v != null else theme_ground_tint
	# Materialul poarta maximul pe canale, IMPARTIT la media trecerii macro
	# (ca la sosea), iar fiecare vertex coboara la tinta lui.
	var mat_col := Color(
		maxf(dust.r / BRANCH_MACRO_MEAN, grass.r),
		maxf(dust.g / BRANCH_MACRO_MEAN, grass.g),
		maxf(dust.b / BRANCH_MACRO_MEAN, grass.b))
	var v_dirt := _color_ratio(Color(dirt.r / BRANCH_MACRO_MEAN,
		dirt.g / BRANCH_MACRO_MEAN, dirt.b / BRANCH_MACRO_MEAN), mat_col)
	var v_dust := _color_ratio(Color(dust.r / BRANCH_MACRO_MEAN,
		dust.g / BRANCH_MACRO_MEAN, dust.b / BRANCH_MACRO_MEAN), mat_col)
	var v_grass := _color_ratio(grass, mat_col)
	# Geometria fagaselor, stransa daca banda e prea ingusta pentru ecartament.
	var rc := RUT_GAUGE * 0.5
	var rw := RUT_HALF_W
	var sh := RUT_SHOULDER
	var need := rc + rw + sh + 0.4
	if hw < need:
		var k := hw / need
		rc *= k
		rw *= k
		sh *= k
	var depth := r.rut_depth if with_ruts else 0.0
	var grass_c := r.grass_center if with_ruts else 0.0
	# Offsetele laterale ale profilului (m), de la stanga la dreapta.
	var offs: Array[float] = [-hw, -(rc + rw + sh), -(rc + rw), -rc, -(rc - rw),
		0.0, rc - rw, rc, rc + rw, rc + rw + sh, hw]
	# Adancimea la fiecare pozitie de profil (0 = planul benzii): fagasele
	# doar vizual, marginile (ingropate in teren) si in coliziune.
	# `edge_sink` < 0 = constanta clasei; o banda o poate suprascrie (digul de
	# maree Ha Long: margine dreapta, vezi TrackBranch.edge_sink).
	var sink_e := r.edge_sink if r.edge_sink >= 0.0 else BRANCH_EDGE_SINK
	var dips: Array[float] = [-sink_e, 0.0, 0.0, -depth, 0.0, 0.0,
		0.0, -depth, 0.0, 0.0, -sink_e]
	var col_dips: Array[float] = [-sink_e, 0.0, 0.0, 0.0, 0.0, 0.0,
		0.0, 0.0, 0.0, 0.0, -sink_e]
	# Zgomotele, toate in coordonate de LUME (vezi punctul 3 din antet).
	var edge_noise := FastNoiseLite.new()
	edge_noise.seed = _world_seed() ^ 0xB0A7
	edge_noise.frequency = 0.18 # perioada ~5.5 m: dantelura, nu valuri
	var patch_noise := FastNoiseLite.new()
	patch_noise.seed = _world_seed() ^ 0x6A55
	patch_noise.frequency = 0.11 # pete de iarba de 4-9 m pe brazda
	patch_noise.fractal_octaves = 2
	var bump_noise := FastNoiseLite.new()
	bump_noise.seed = _world_seed() ^ 0xB0B0
	bump_noise.frequency = 0.45 # gropi/valuri de 1-3 m
	bump_noise.fractal_octaves = 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := SurfaceTool.new()
	col.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := offs.size()
	# Inelul precedent, ca fiecare segment sa refoloseasca vertecsii de sus.
	var prev_ring: Array[Vector3] = []
	var prev_col_ring: Array[Vector3] = []
	var prev_cols: Array[Color] = []
	for i in n:
		var side := r.side_at(i)
		var c := r.baked[i]
		var ring: Array[Vector3] = []
		var col_ring: Array[Vector3] = []
		var cols: Array[Color] = []
		for k in m:
			var x := offs[k]
			# Doar vertexul exterior se zdrentuieste; restul profilului
			# ramane fix, ca fagasele sa nu serpuiasca.
			if k == 0 or k == m - 1:
				var e := edge_noise.get_noise_2d(c.x + x, c.z) * r.edge_noise
				x += e * signf(x)
			var p := c + side * x + Vector3.UP * (BRANCH_LIFT + dips[k])
			var pc := c + side * x + Vector3.UP * col_dips[k]
			if r.bumpiness > 0.0:
				var bump := bump_noise.get_noise_2d(p.x, p.z) * r.bumpiness
				p.y += bump
				pc.y += bump
			ring.append(p)
			col_ring.append(pc)
			cols.append(_branch_vertex_color(absf(offs[k]), rc, rw, sh,
				grass_c, patch_noise.get_noise_2d(p.x, p.z) * 0.5 + 0.5,
				v_dirt, v_dust, v_grass))
		if i > 0:
			var v0 := r.dists[i - 1] / tile
			var v1 := r.dists[i] / tile
			for k in m - 1:
				var a0 := prev_ring[k]
				var b0 := prev_ring[k + 1]
				var a1 := ring[k]
				var b1 := ring[k + 1]
				var ua := offs[k] / tile
				var ub := offs[k + 1] / tile
				# Ordinea a0, a1, b0: fata in sus (ca la sosea).
				_branch_vert(st, a0, prev_cols[k], Vector2(ua, v0))
				_branch_vert(st, a1, cols[k], Vector2(ua, v1))
				_branch_vert(st, b0, prev_cols[k + 1], Vector2(ub, v0))
				_branch_vert(st, b0, prev_cols[k + 1], Vector2(ub, v0))
				_branch_vert(st, a1, cols[k], Vector2(ua, v1))
				_branch_vert(st, b1, cols[k + 1], Vector2(ub, v1))
			# Coliziunea: acelasi profil, fara fagase (planul benzii, cu
			# marginile ingropate si, daca sunt cerute, cu denivelarile).
			for k in m - 1:
				col.add_vertex(prev_col_ring[k])
				col.add_vertex(col_ring[k])
				col.add_vertex(prev_col_ring[k + 1])
				col.add_vertex(prev_col_ring[k + 1])
				col.add_vertex(col_ring[k])
				col.add_vertex(col_ring[k + 1])
		prev_ring = ring
		prev_col_ring = col_ring
		prev_cols = cols
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	col.index()
	var col_mesh := col.commit()
	# Granulatia din tema (pietris pe munte), macro-ul de nisip: petele lui de
	# 45 m sunt exact tiparul de pamant spalat de ploaie. Roughness 1, specular
	# 0 — pamantul e mat, ca drumul de nisip din _build_road.
	_add_mesh_with_collision(mesh, mat_col,
		_tex(String(theme_flag("branch_texture",
			"res://assets/textures/surface_gravel.png"))),
		1.0, 0.0, BaseMaterial3D.CULL_DISABLED, col_mesh,
		_tex("res://assets/textures/surface_sand_macro.png"),
		true, null, "BranchDirt")
	if with_ruts and r.tufts:
		_build_branch_tufts(r, rc - rw, grass_c)


func _branch_vert(st: SurfaceTool, p: Vector3, c: Color, uv: Vector2) -> void:
	st.set_color(c)
	st.set_uv(uv)
	st.set_uv2(Vector2(p.x, p.z) * SURFACE_TILING_MACRO)
	st.add_vertex(p)


## Raportul pe canale intre o culoare-tinta si culoarea materialului — adica
## culoarea de vertex care, inmultita cu materialul, da tinta. Prin
## constructie <= 1 pe fiecare canal (materialul e maximul tintelor).
static func _color_ratio(target: Color, mat: Color) -> Color:
	return Color(target.r / maxf(mat.r, 0.001), target.g / maxf(mat.g, 0.001),
		target.b / maxf(mat.b, 0.001), 1.0)


## Culoarea de vertex la o pozitie de profil, dupa |x| (m de la axa).
##
## Zonele, dinspre axa spre margine: brazda (iarba in pete, cat cere
## `grass_c`), urma (praf batatorit, fundul putin umbrit), umarul (pamant
## curat care incepe sa prinda iarba), marginea (culoarea terenului, cu un pic
## de pamant razlet ca sa nu fie o linie).
func _branch_vertex_color(ax: float, rc: float, rw: float,
		sh: float, grass_c: float, patch: float, v_dirt: Color, v_dust: Color,
		v_grass: Color) -> Color:
	if ax < rc - rw + 0.001:
		# Brazda: iarba in pete, mai plina pe axa, stinsa spre urma.
		var g := grass_c * (0.45 + 0.55 * smoothstep(0.35, 0.75, patch))
		g *= 1.0 - 0.6 * (ax / maxf(rc - rw, 0.001))
		return v_dirt.lerp(v_grass, g)
	if ax < rc + rw + 0.001:
		# Urma: praf, cu fundul umbrit.
		var bottom := 1.0 - absf(ax - rc) / rw
		return v_dust.darkened(0.16 * bottom)
	if ax < rc + rw + sh + 0.001:
		# Umarul: pamant care se raspandeste dincolo de urma.
		return v_dirt.lerp(v_grass, 0.30 * (0.5 + 0.5 * patch))
	# Marginea: teren, cu pamant razlet unde zgomotul o cere.
	return v_grass.lerp(v_dirt, 0.15 * patch)


## Smocurile drumului de tara: pe MARGINI (in afara benzii, unde iarba densa a
## soselei nu ajunge — TrackGrass o taie la CORRIDOR_CLEAR de orice banda
## secundara, tocmai ca sa nu creasca prin ea) si RAR pe brazda dintre fagase.
##
## `center_hw` = jumatatea latimii brazdei; `grass_c` scaleaza desimea de pe
## brazda: la 0 nu creste nimic acolo, la 1 e o poteca prin fan.
func _build_branch_tufts(r: TrackRoute, center_hw: float,
		grass_c: float) -> void:
	var main := routes[0]
	var keep_out := func(p: Vector3) -> bool:
		# Nu pe soseaua principala si nici pe umerii ei — la racorduri banda
		# intra sub asfalt.
		var i := main.closest_index_global(p)
		return main.lateral_distance(i, p) < width_at_index(i) + 1.5
	var ground := func(x: float, z: float) -> float:
		return _sampler.ground_y(x, z)
	var tufts := TrackGrass.build_strip(r, _world_seed(), theme_ground_tint,
		grass_c * 1.6, center_hw, 4.5, -0.6, 3.0, keep_out, ground)
	tufts.name = "BranchGrass_%s" % r.label
	add_child(tufts)


## Construieste o scurtatura dintr-o specificatie.
##
## Capetele NU se dau de mana: se citesc de pe bucla principala, la fractiile
## cerute. Asa scurtatura pleaca si revine garantat DE PE asfalt, oricat s-ar
## muta punctele de control ale pistei — un capat scris manual ar fi ramas in
## urma la prima ajustare de traseu si ar fi lasat o treapta in aer.
func _make_branch(spec: Dictionary) -> TrackRoute:
	var mid: Array[Vector3] = []
	mid.assign(spec.get("points", []))
	if mid.is_empty():
		push_error("Track: scurtatura fara puncte intermediare")
		return null
	var n := baked.size()
	# Fiecare capat se rezolva pe cont propriu: o banda desenata poate declara
	# DOAR intrarea (Chongqing: desprinderea trebuie sa fie tangenta, vezi
	# TrackBranch.entry_at) si sa lase revenirea dedusa ca pana acum.
	var i_entry := -1
	var i_exit := -1
	if spec.has("entry"):
		i_entry = int(fposmod(float(spec["entry"]), 1.0) * float(n)) % n
	if spec.has("exit"):
		i_exit = int(fposmod(float(spec["exit"]), 1.0) * float(n)) % n
	if i_entry < 0 or i_exit < 0:
		# Scurtatura DESENATA: capetele se citesc de pe bucla principala, ca
		# punctele ei cele mai apropiate de primul si ultimul punct desenat.
		# Vezi antetul lui TrackBranch pentru de ce nu se deseneaza capetele.
		var lbl := String(spec.get("label", "?"))
		if i_entry < 0:
			i_entry = _closest_baked_index(mid[0])
		if i_exit < 0:
			i_exit = _closest_baked_index(mid[mid.size() - 1])
		if i_entry == i_exit:
			push_warning(("Track: scurtatura '%s' pleaca si revine in acelasi "
				+ "punct de pe bucla — se ignora") % lbl)
			return null
		# CAPETELE DESENATE TREBUIE SA FIE LANGA SOSEA, si asta e o conditie
		# reala, nu o pedanterie. "Cel mai apropiat punct de pe bucla" e o
		# intrebare bine pusa doar cat timp punctul chiar e langa bucla; pentru
		# unul aruncat in mijlocul hartii raspunsul e arbitrar si se schimba din
		# nimic la prima ajustare de traseu.
		#
		# Masurat pe scurtatura din COD a Alpilor, ale carei puncte sunt
		# waypoint-uri de mijloc, nu capete: primul sta la 33.8 m de sosea, si
		# de acolo cel mai apropiat punct de bucla iese la fractia 0.825, pe
		# cand fractia masurata de mana e 0.754. Nici una nu e gresita — e
		# intrebarea care e prost pusa la distanta aia.
		#
		# De aceea pragul e generos (BRANCH_END_NEAR_M): nu respinge, doar
		# avertizeaza, ca sa vezi in Output DE CE banda ta pleaca de unde pleaca.
		var checks := []
		if not spec.has("entry"):
			checks.append([mid[0], i_entry, "pleaca"])
		if not spec.has("exit"):
			checks.append([mid[mid.size() - 1], i_exit, "revine"])
		for pair in checks:
			var p: Vector3 = pair[0]
			var b: Vector3 = baked[int(pair[1])]
			var d := Vector2(p.x - b.x, p.z - b.z).length()
			if d > BRANCH_END_NEAR_M:
				push_warning(("Track: scurtatura '%s' %s de la %.0f m de sosea "
					+ "(prag %.0f) — deseneaza capatul LANGA drum, altfel "
					+ "punctul de racord e ales arbitrar")
					% [lbl, String(pair[2]), d, BRANCH_END_NEAR_M])
	var elevated := bool(spec.get("elevated", false))
	# [b]`own_ends`: banda isi pune singura capetele.[/b] `_branch_end` alege
	# capatul unei benzi `elevated` pe MARGINEA soselei, pe partea din care vine
	# banda — ce trebuie pentru o pasarela care se lipeste de bordura. Ocolul
	# pasajului rotativ pleaca insa de pe AXA, in unghi mic, si masurat cu
	# capatul mutat pe margine iesea o cotitura: banda facea 7 m in lateral, se
	# intorcea, si ultimele patru puncte mergeau INAPOI, in aer, pe langa drum
	# (masurat: coada de la z 199.6 la 204.5 in sens invers). Pe ea, pilotul
	# intorcea volanul si ProbeRace numara 28 de repuneri, cu 20 s de mers in
	# marsarier pe masina.
	var pts: Array[Vector3] = []
	if bool(spec.get("own_ends", false)):
		pts.assign(mid)
	else:
		pts.append(_branch_end(i_entry, mid[0], elevated))
		pts.append_array(mid)
		pts.append(_branch_end(i_exit, mid[mid.size() - 1], elevated))
	var route := TrackRoute.from_points(pts, false, curve.bake_interval)
	route.half_width = float(spec.get("half_width", half_width))
	route.entry_frac = frac_at(i_entry)
	route.exit_frac = frac_at(i_exit)
	route.wet = bool(spec.get("wet", false))
	route.rain_sensitive = bool(spec.get("rain_wet", false))
	route.label = String(spec.get("label", "scurtatura"))
	# Suprafata: ce zice spec-ul, altfel ce zice tema, altfel nisipul de pana
	# acum — deci o pista care n-a auzit de retete ramane cum era.
	route.surface = String(spec.get("surface",
		theme_flag("branch_surface", "sand")))
	route.rut_depth = float(spec.get("rut_depth", route.rut_depth))
	route.grass_center = float(spec.get("grass_center", route.grass_center))
	route.edge_noise = float(spec.get("edge_noise", route.edge_noise))
	route.bumpiness = float(spec.get("bumpiness", route.bumpiness))
	route.speed_factor = clampf(float(spec.get("speed_factor", 1.0)), 0.3, 1.0)
	route.tufts = bool(spec.get("tufts", true))
	route.elevated = elevated
	route.no_surface = bool(spec.get("no_surface", false))
	route.detour = bool(spec.get("detour", false))
	route.lure_before_entry_only = bool(spec.get("lure_before_entry_only", false))
	route.own_ends = bool(spec.get("own_ends", false))
	if spec.has("tint"):
		route.tint = spec["tint"] as Color
	route.fence = spec.get("fence", {}) as Dictionary
	route.edge_sink = float(spec.get("edge_sink", -1.0))
	return route

## Capatul unei benzi pe bucla principala: AXA soselei, sau — pentru o banda
## `elevated` — MARGINEA ei, pe partea din care vine banda.
##
## O banda de la sol se termina in axa si nu deranjeaza: e o panglica plata,
## la cota terenului, iar peste asfalt sta sub el. O banda in aer (platforma
## telecabinei) isi tine insa cota proprie, deci bucata dintre margine si axa
## iese PESTE asfalt: un prag de 0.3-0.5 m pe carosabil, adica un zid pentru
## roata (masurat pe Chongqing: 4 repuneri intr-o cursa, toate la intrare) si
## un triunghi de banda vizibil peste tablier la sosire. Racordata la
## margine, banda nu mai calca deloc pe asfalt.
func _branch_end(i: int, toward: Vector3, elevated: bool) -> Vector3:
	var b := baked[i]
	if not elevated:
		return b
	var side := _side_at(i)
	var sgn := signf(Vector2(side.x, side.z).dot(
		Vector2(toward.x - b.x, toward.z - b.z)))
	if sgn == 0.0:
		return b
	return b + side * (sgn * width_at_index(i))

## Cat de departe de sosea poate sta un capat DESENAT de scurtatura inainte sa
## primeasca avertisment.
##
## 25 m e cam trei latimi de drum: destul cat sa desenezi relaxat primul punct
## putin pe langa asfalt, prea putin cat sa ajungi langa ALT sector al buclei.
## Nu e un prag de respingere — o scurtatura peste el se construieste oricum,
## doar ca stii de ce s-a agatat unde s-a agatat.
const BRANCH_END_NEAR_M: float = 25.0

## Indexul de pe bucla principala cel mai apropiat de un punct, in plan (XZ).
##
## Distanta e 2D deliberat: o scurtatura de munte pleaca de pe un drum care urca,
## iar capatul desenat sta aproape sigur la alta cota decat asfaltul. Cu distanta
## 3D, o diferenta de cota de cativa metri ar fi mutat punctul de desprindere cu
## zeci de metri de-a lungul soselei — capatul s-ar fi lipit de bucata de drum
## care se INTAMPLA sa fie la aceeasi inaltime, nu de cea de deasupra lui.
func _closest_baked_index(p: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in baked.size():
		var d := Vector2(p.x - baked[i].x, p.z - baked[i].z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best


func _side_at(i: int) -> Vector3:
	var n := baked.size()
	var dir := (baked[(i + 1) % n] - baked[i]).normalized()
	return dir.cross(Vector3.UP).normalized()


## ############################################################################
## CANALE NAVIGABILE
##
## Un canal e singura structura din joc care taie soseaua in doua. Restul —
## rapa, laguna, fundul de mare — sapa doar PE LANGA drum, tocmai ca sa nu apara
## un gol sub roti. Aici golul E gimmick-ul.

## Descrierile rezolvate ale canalelor: acelasi dictionar ca `_channel_specs()`,
## plus tot ce se poate calcula O SINGURA DATA din curba coapta. Il citesc
## samplerul (ca sa sape), fiecare generator de suprafata (ca sa lase gaura) si
## hazardul (ca sa se aseze exact pe capetele gaurii).
var _channels: Array[Dictionary] = []


## Gaurile din carosabil cerute de pasajele rotitoare, ca perechi
## (primul index scos, cate indici) pe curba coapta.
##
## [b]De ce exista, si de ce nu se putea altfel.[/b] `RotatingSpanHazard` isi
## construieste singur tot ce are nevoie — tablier, ocol, poarta — dar
## contractul lui din brief (§2 randul F: „inchis -> te trimite pe rampa de
## serviciu") cere ca sub tronsonul rotitor sa fie GOL. Nodul nu poate scoate
## asfaltul pistei: el se aseaza PESTE el. Cat timp soseaua a trecut mai
## departe pe dedesubt, hazardul a fost pe jumatate — deschis mergea, inchis
## era doar o incetinire, fiindca masina cobora un lat de palma pe carosabilul
## pistei si continua drept.
##
## Masurat pe pista reala, in stare inchisa fortata: masina se strecura prin
## linia de bariere cu 3.2-4.5 m/s, se abatea cu 5.4 m de la axa (ocolul e la
## 24) si revenea — +1.7/+2.6/+2.8 s, adica pretul frecarii, nu al unui ocol.
## Sonda `ProbeRotatingSpan` nu putea sa vada asta: ea ruleaza pe o sosea-test
## peste care modulul e RIDICAT (`deck_rise`), deci acolo golul e gol prin
## constructie.
##
## Gaura o declara nodul insusi (`RotatingSpanHazard.road_hole_span()`) si se
## rezolva ca la canale — pe INDICI, nu pe metri, ca sa cada pe aceleasi puncte
## coapte pe care se aseaza si buzele tablierului.
var _span_holes: Array[Vector2i] = []

## Cati indici de o parte si de alta a fiecarei gauri raman FARA peretele
## pistei, ca sa se poata intra pe rampa de serviciu a pasajului.
##
## [b]Aceeasi problema ca la gura unei scurtaturi, si aceeasi reparatie.[/b]
## Peretele soselei trece drept peste locul in care rampa de serviciu se
## desprinde din banda; masurat pe Track12, masinile care incercau devierea se
## opreau la 5.7-6.0 m lateral cu peretele pistei in fata lor (ProbeRace:
## `atinge: @StaticBody3D@617`), adica exact ce s-a intamplat prima data si la
## bifurcatii — vezi `JUNCTION_CLEARANCE_M`, o cifra despre care comentariul ei
## spune ca „a costat o cursa intreaga".
##
## Nu e o degajare aleasa: e lungimea DEVIERII, ceruta de nodul insusi prin
## `RotatingSpanHazard.wall_clear_span()`.
var _span_wall_free: Array[Vector2i] = []


## Traduce fractiile declarate in indici, versori si cote.
##
## Golul din sosea NU poate avea lungimea ceruta la centimetru: soseaua se emite
## din segmente coapte, deci capetele lui cad pe puncte de pe curba. Se alege
## numarul de pasi care NIMERESTE CEL MAI BINE lungimea ceruta si se pastreaza
## lungimea OBTINUTA — de la ea depinde cata viteza iti trebuie ca sa treci, deci
## e o cifra care se masoara, nu una care se presupune.
##
## Pasul se cauta, nu se calculeaza dintr-o impartire, si asta a fost o
## reparatie: `bake_interval` e un MAXIM, iar Curve3D indeseste punctele in
## viraje. Pe Okinawa media iese ~2.0 m in timp ce pe dreapta unde sta podul
## segmentele sunt la 2.5. Impartirea la medie a cerut 3 pasi si a livrat un gol
## de 15.0 m in loc de 12 — cu 25% mai mult, adica pragul de viteza urcat de la
## 71% la 79% din viteza de varf, fara ca nimeni sa fi cerut asta.
## Traduce pasajele rotitoare din scena in gauri de carosabil.
##
## Indexul se cauta in 3D (`distance_squared_to`), nu in plan: nodul
## Huangjuewan e o SPIRALA care trece de patru ori peste aceeasi amprenta xz,
## iar `_closest_baked_index` — care compara doar x si z — ar putea sa taie
## gaura pe alt etaj (memoria `pista-peste-pista`). Cota separa etajele.
func _resolve_span_holes() -> void:
	_span_holes.clear()
	_span_wall_free.clear()
	var n := baked.size()
	if n < 8:
		return
	var nodes: Array[Node] = []
	_collect_span_holes(self, nodes)
	for node in nodes:
		var want: float = float(node.call("road_hole_span"))
		if want <= 0.1:
			continue
		var p := to_local(node.global_position)
		var ci := 0
		var best := INF
		for i in n:
			var d := p.distance_squared_to(baked[i])
			if d < best:
				best = d
				ci = i
		# Cati pasi de o parte si de alta acopera lungimea ceruta. Se cauta, ca
		# la canale: `bake_interval` e un MAXIM, iar punctele coapte se indesesc
		# in viraje — o impartire ar da alta lungime decat cea reala.
		var steps := 1
		var err := INF
		for k in range(1, 16):
			var a := baked[((ci - k) % n + n) % n]
			var b := baked[(ci + k) % n]
			var e := absf(a.distance_to(b) - want)
			if e < err:
				err = e
				steps = k
		_span_holes.append(Vector2i(((ci - steps) % n + n) % n, 2 * steps))
		# Degajarea de perete, pe aceeasi metoda: cati pasi acopera lungimea
		# devierii de o parte si de alta.
		var free: float = float(node.call("wall_clear_span"))
		if free <= 0.1:
			continue
		var fsteps := 1
		var ferr := INF
		for k in range(1, 80):
			var a := baked[((ci - k) % n + n) % n]
			var b := baked[(ci + k) % n]
			var e := absf(a.distance_to(b) - free)
			if e < ferr:
				ferr = e
				fsteps = k
		_span_wall_free.append(Vector2i(((ci - fsteps) % n + n) % n, 2 * fsteps))


func _collect_span_holes(node: Node, out: Array[Node]) -> void:
	for child in node.get_children():
		if child.has_method("road_hole_span"):
			out.append(child)
		_collect_span_holes(child, out)


func _resolve_channels() -> void:
	_channels.clear()
	var n := baked.size()
	if n < 8:
		return
	for spec in _channel_specs() + _node_channels():
		# Doua feluri de a spune UNDE taie canalul, si doar unul se scrie de
		# mana. Un nod [TrackChannel] pune in dictionar `at` (pozitia lui in
		# coordonatele pistei) si NU pune `frac`: indicele se cauta pe curba
		# coapta, deci tragi nodul in viewport si taietura il urmeaza. O pista
		# scrisa in cod declara mai departe `frac`, ca pana acum.
		var ci: int
		if spec.has("at"):
			# Acelasi cautator ca la capetele scurtaturilor desenate, si din
			# acelasi motiv: distanta e in plan (XZ). Un canal asezat langa un
			# drum care urca sta oricum la alta cota decat asfaltul, iar cu
			# distanta 3D taietura ar fugi zeci de metri, pe bucata de sosea
			# care se INTAMPLA sa fie la aceeasi inaltime.
			ci = _closest_baked_index(spec["at"] as Vector3)
		else:
			var frac := fposmod(float(spec.get("frac", 0.0)), 1.0)
			ci = int(frac * float(n)) % n
		var want := float(spec.get("gap", 12.0))
		var steps := 1
		var best := INF
		for k in range(1, 12):
			var a := baked[((ci - k) % n + n) % n]
			var b := baked[(ci + k) % n]
			var err := absf(a.distance_to(b) - want)
			if err < best:
				best = err
				steps = k
		var near_i := ((ci - steps) % n + n) % n
		var far_i := (ci + steps) % n
		# Sensul de mers si axa canalului, amandoua ORIZONTALE: taietura de teren
		# lucreaza in plan, iar o componenta pe y ar face malul sa se incline cu
		# panta soselei.
		var across := baked[far_i] - baked[near_i]
		across.y = 0.0
		across = across.normalized()
		var along := across.cross(Vector3.UP).normalized()
		var ch := spec.duplicate()
		ch["index"] = ci
		ch["near"] = near_i
		ch["far"] = far_i
		ch["steps"] = steps
		ch["origin"] = baked[ci]
		ch["near_point"] = baked[near_i]
		ch["far_point"] = baked[far_i]
		ch["along"] = along
		ch["across"] = across
		ch["along2"] = Vector2(along.x, along.z)
		ch["across2"] = Vector2(across.x, across.z)
		ch["gap_requested"] = want
		ch["gap"] = baked[near_i].distance_to(baked[far_i])
		ch["water_half"] = float(spec.get("water_half", 26.0))
		ch["bank"] = float(spec.get("bank", 20.0))
		ch["depth"] = float(spec.get("depth", 13.0))
		ch["reach"] = float(spec.get("reach", 200.0))
		ch["fade"] = float(spec.get("fade", 60.0))
		ch["ford"] = bool(spec.get("ford", false))
		ch["water_over_road"] = float(spec.get("water_over_road", 0.3))
		_channels.append(ch)


## Bucata de sosea dintre indicii `i` si `j` cade in golul unui canal?
##
## Se testeaza pe INDICI, nu pe distante: capetele golului sunt puncte coapte, si
## tot ele sunt punctele pe care se aseaza rampele si pilonii. O a doua definitie
## in metri ar diverge de prima la primul reglaj de traseu si ar lasa ori o buza
## de asfalt in aer, ori o rampa care incepe deasupra apei.
## Segmentul i (si j) e pe o portiune de GHEATA (vezi `_ice_ranges`).
## Folosit de generatorii de „mobilier" de sosea ca sa nu puna linie de mijloc,
## borduri, umeri, urme sau semne pe banda de gheata.
func _road_ice(i: int, j: int = -1) -> bool:
	if _ice_ranges().is_empty():
		return false
	if is_ice_at(frac_at(i)):
		return true
	return j >= 0 and is_ice_at(frac_at(j))


func _road_gap(i: int, j: int = -1) -> bool:
	var n := baked.size()
	for h in _span_holes:
		if ((i - h.x) % n + n) % n < h.y:
			return true
		if j >= 0 and ((j - h.x) % n + n) % n < h.y:
			return true
	if _channels.is_empty():
		return false
	for ch in _channels:
		# Vadul sapa albia, dar NU rupe carosabilul: se trece PRIN apa.
		if bool(ch.get("ford", false)):
			continue
		var span: int = 2 * int(ch["steps"])
		var near_i: int = ch["near"]
		if ((i - near_i) % n + n) % n < span:
			return true
		if j >= 0 and ((j - near_i) % n + n) % n < span:
			return true
	return false


## Cat de mult e indexul „pe pod", in 0..1: 1 deasupra apei, 0 pe uscat.
##
## Umerii de pietris, bordurile si gardul se opresc dupa masura asta, nu dupa
## gol. Un umar de 4 m latime consolat peste senal ar fi fost o buza de nisip
## plutind la 8 m deasupra apei — `_shoulder_width` il calculeaza din panta
## terenului si nu are cum sa stie ca acolo terenul lipseste cu totul.
func _bridge_mix(i: int) -> float:
	if _channels.is_empty():
		return 0.0
	var best := 0.0
	var p := baked[i]
	for ch in _channels:
		var o: Vector3 = ch["origin"]
		var s := absf(Vector2(p.x - o.x, p.z - o.z).dot(ch["across2"] as Vector2))
		var edge: float = float(ch["water_half"]) + float(ch["bank"]) * 0.35
		best = maxf(best, 1.0 - smoothstep(edge - 8.0, edge, s))
	return best

## Inaltimea coroanei soselei (bombarea din centru spre margini).
##
## Plafonul e dat de marcaje: linia de mijloc sta la lift 0.045 si linia de
## start la 0.05 peste cota soselei — o coroana mai inalta de 0.03 le-ar
## strapunge. Daca vrei coroana mai mare, ridica intai lift-urile alea.
const ROAD_CROWN: float = 0.03

## Profilul transversal al soselei, in fractii din half_width.
## 7 pozitii = 6 fasii: coroana prinde lumina continuu, iar gradientul de
## uzura are un inel intermediar (0.85) pe care sa se aseze — cu 5 pozitii
## trecerea mid->edge se intampla intr-o singura fasie si iese o dunga, nu
## un degrade. Costul: un inel de vertecsi in plus pe toata bucla, masurat
## sub 1% din pista.
## Pozitiile transversale ale profilului soselei, in [-1, 1].
##
## Punctele de la +-0.34 si +-0.62 au fost adaugate in runda 6 pentru URMELE DE
## CAUCIUC (vezi `_wear_shade`): un fagas are ~0.9 m latime pe o banda de 6 m,
## adica 0.15 in unitati de profil. Cu vechea grila (0, +-0.5, +-0.85) fagasul
## ar fi fost interpolat Gouraud intre doua puncte aflate la 0.35 unul de altul
## si ar fi iesit un degrade lat pe toata jumatatea de banda, nu o urma. Aceeasi
## lectie ca la benzile din vertex color (memoria `benzi-vertex-color-bisect`):
## tenta se intinde pe toata fata, deci fata trebuie sa fie de latimea tentei.
const ROAD_PROFILE: Array[float] = [-1.0, -0.85, -0.62, -0.5, -0.34, 0.0,
	0.34, 0.5, 0.62, 0.85, 1.0]

## Culoarea asfaltului, INAINTE de compensarea trecerii macro. Racoroasa-inchisa
## ca masinile saturate sa "sara" din ecran (style_bible §1: asfaltul e cea mai
## inchisa suprafata continua).
const ROAD_COLOR: Color = Color(0.23, 0.24, 0.3)

## Culoarea asfaltului cu voie de suprascriere din TEMA (cheia `road_tint`),
## aceeasi mecanica ca `dirt_road_tint` pentru drumul afanat.
##
## De ce exista (Jodhpur, jodhpur/poi-sol): ROAD_COLOR e albastru-rece (H 231)
## ca masinile saturate sa sara de pe el sub cer de zi. Sub ambientul lila si
## soarele de 8 grade al Jodhpur-ului acelasi albedo iesea bleumarin-violet pe
## ecran (H 264-271 masurat pe masca de carosabil, chiar si cu lumina neutra),
## iar bara cere gri-antracit. Lumina era deja reglata pe mask (ProbeJodLumina),
## deci parghia ramasa e albedo-ul. Temele fara cheie raman pe ROAD_COLOR la bit.
func asphalt_color() -> Color:
	var tint: Variant = theme_flag("road_tint", null)
	return tint as Color if tint != null else ROAD_COLOR
## Media texturii macro de asfalt (process_class_textures.surfaces()). Culoarea
## se imparte la ea, ca a doua inmultire sa nu intunece soseaua.
const ASPHALT_MACRO_MEAN: float = 0.900

## Cat de aproape de zapada ajunge peticul CEL MAI ALB de pe sosea (0 = asfalt
## curat, 1 = zapada plina). E plafonul pe care il poate atinge culoarea de
## VERTEX, si de aceea exista ca prag explicit: culorile de vertex se taie la
## 1.0, deci albul trebuie sa fie deja in materialul soselei, iar restul pistei
## sa coboare de acolo inapoi la asfalt. Vezi _road_snow_weight.
const ROAD_SNOW_CEIL: float = 0.42

## Culoarea drumului afanat, INAINTE de compensarea trecerii macro.
##
## ############################################################################
## NISIP BATATORIT, nu laterita rosie — decizia dezvoltatorului dupa prima
## captura de joc, si a doua oara cand nuanta asta se schimba.
##
## Prima versiune a mers pe laterita ("kunigami maaji"), pe argumentul ca un drum
## nisipiu ar disparea in plaja pe care o traverseaza. Argumentul era corect
## pentru plaja si gresit pentru pista: drumul trece prin campul VERDE al insulei
## (inland_tint din tema island), nu prin fasia de nisip, iar rosul iesea maro
## inchis de pamant ud — nu semana cu nimic din lumea din jurul lui.
##
## Tinta e acum EXPLICITA si se poate re-masura: nisipul insorit de pe marginea
## soselei de pe Dunele, adica #D5A75E masurat pe captura de joc (track=0,
## frac=0.21, --gamecam). Nu se poate copia albedo-ul de acolo — Dunele are alta
## lumina (soare 0.8 / expunere 1.30, fata de 1.5 / 1.0 pe insula), deci aceeasi
## culoare de material ar da alt pixel. Se calibreaza pe ECRAN:
##   godot --path . res://tools/Snapshot.tscn -- --track=1 --frac=0.21 --gamecam
## si se compara petecul de drum cu #D5A75E. Masurat la valoarea de mai jos:
## #D8A55E, eroare 3/2/0 pe canale — sub pragul de 12 din style_bible §5.
##
## Ce se pierde, asumat: style_bible §1 cere ca soseaua sa fie cea mai INCHISA
## suprafata continua din cadru, ca linia de curs sa se citeasca la viteza. Un
## drum de nisip pe camp verde e mai LUMINOS decat terenul lui. Linia de curs
## ramane citibila pentru ca separarea nu mai vine din valoare, ci din TON: cald
## saturat pe drum, rece desaturat pe iarba — plus umerii si chevron-urile.
## ############################################################################
const DIRT_ROAD_COLOR: Color = Color(0.80, 0.66, 0.43)

## Culoarea drumului afanat, cu voie de suprascriere din TEMA.
##
## `DIRT_ROAD_COLOR` e nisipul auriu al desertului, potrivit pe Dunele si
## Okinawa. Pe Stromboli plaja si drumul sunt NISIP NEGRU vulcanic: cu galbenul
## implicit, captura de sus arata o insula vulcanica traversata de o panglica
## de plaja tropicala.
##
## Se rezolva cu o cheie de tema, nu cu o constanta noua si un `if` per pista:
## la fel ca `ice_road_tint` pe Baikal. Temele care n-o declara raman exact pe
## valoarea veche.
func dirt_road_color() -> Color:
	var tint: Variant = theme_flag("dirt_road_tint", null)
	return tint as Color if tint != null else DIRT_ROAD_COLOR
## Media texturii macro de nisip (process_class_textures.surfaces()).
const SAND_MACRO_MEAN: float = 0.850

## Cat de mult se intuneca asfaltul UD, ca factor pe vertex color (#246).
##
## 0.62 e ales cat sa se vada DE LA DISTANTA DE FRANARE, nu doar de aproape:
## portiunea trebuie citita din mers, ca sa poti ridica piciorul inainte de ea.
## Mai jos de atat, drumul incepe sa arate ars, nu ud.
const WET_DARKEN: float = 0.62
## Pe cate fractii de tur se sting marginile petei ude.
##
## ~1.5% dintr-un tur — la o pista de 1.5 km inseamna ~20 m de tranzitie, adica
## o jumatate de secunda de mers. Destul cat marginea sa nu fie o dunga trasa cu
## rigla, prea putin cat sa nu inmoaie semnalul.
const WET_FADE: float = 0.015

## Nuanta MARGINILOR pe un drum nepavat.
##
## Prima versiune intorsese gradientul fata de asfalt (mijloc batatorit =
## inchis, margini prafuite = deschise), pe un rationament de material corect
## si o citire gresita a referintei. In imaginea de referinta a drumului de
## coasta e exact invers: banda calcata de roti e PALIDA — praful fin s-a dus,
## a ramas nisipul tare si uscat — iar spre margini drumul se INCHIDE si se
## SATUREAZA (praf nebatut, umezeala de la iarba). Multiplicatorul de aici
## lasa deci mijlocul alb si trage marginile spre ocru: inchide albastrul mai
## mult decat rosul, ca marginea sa iasa calda, nu murdara.
const DIRT_EDGE_SHADE: Color = Color(0.87, 0.78, 0.66)

## --- UZURA DRUMULUI DE PAMANT ----------------------------------------------
##
## Cererea (3) a criticii, runda 6: drumul "are granulatie dar n-are UZURA: fara
## banda centrala mai inchisa, fara urme de cauciuc, fara praf pe margini".
##
## De ce NU RoadWear (scenes/tracks/road_wear.gd): acela e o foaie de urme care
## se ACUMULEAZA in timpul cursei, desenata de masini intr-un SubViewport, si e
## legata de `road_surface == "snow"`. Rezolva alta problema — istoria cursei —
## si nu poate rezolva asta: intr-o captura la fractia 0.10, la secunda zero,
## foaia e goala. Ce lipseste in poza e uzura ISTORICA a drumului, care exista
## inainte sa porneasca cineva motorul. Aia se coace in geometrie, nu se deseneaza
## la rulare. (Foaia ramane utila si aici mai tarziu, peste asta.)
##
## Trei componente, toate functii de pozitia transversala `t` in [-1, 1]:
##
##   1. FAGASELE — doua urme la +-`WEAR_TRACK_POS`, unde calca rotile. Pe un drum
##      de pamant sunt mai DESCHISE decat restul: praful fin e maturat si ramane
##      pamantul batatorit, palid. (Pe asfalt ar fi invers — de aia se aplica
##      doar pe `road_is_loose()`.)
##   2. AXUL — banda dintre fagase, unde nu calca nimeni: acolo se aduna praf si
##      pietris, deci e mai INCHISA si mai calda. Asta e "banda centrala mai
##      inchisa" ceruta explicit.
##   3. PRAFUL DE MARGINE — deja exista prin `DIRT_EDGE_SHADE`, dar pornea de la
##      0.45 si urca lent; acum incepe de la 0.66, adica DUPA fagas, ca sa se
##      citeasca drept acostament, nu drept sfarsit al benzii.
##
## Toate sunt INTUNECARI sau valori sub 1.0 aplicate ca vertex color, deci
## respecta clamp-ul [0,1] (memoria `surfacetool-clamp-vertex-color`): albul cel
## mai deschis din schema, fagasul, e chiar `Color.WHITE`, iar restul coboara.

## Unde calca rotile, in unitati de profil. 0.48 pe o semilatime de 6 m = 2.9 m
## intre fagase, adica ecartamentul unei masini de curse plus imprastierea
## liniilor de curs.
const WEAR_TRACK_POS: float = 0.48
## Cat de lat e un fagas, in unitati de profil.
const WEAR_TRACK_HALF: float = 0.15
## Cat de palid iese pamantul batatorit din fagas (0 = neatins).
##
## MASURAT, nu ales: prima valoare (0.10) a dat pe mesh un interval de numai
## 0.129 intre cel mai deschis si cel mai inchis vertex al soselei (sonda de
## culori de vertex, 12125 vertecsi, 4 valori distincte). Pe un drum a carui
## textura are ea insasi pete de +-0.15, un gradient de 0.13 e SUB zgomotul de
## suprafata — codul rula, cifra iesea, si in poza nu era nimic. Exact capcana
## din instructiunile rundei: sonda masoara o proprietate, imaginea judeca.
##
## 0.10 -> 0.16 pe fagas si 0.88 -> 0.74 pe ax duc intervalul la ~0.30, adica
## peste amplitudinea petelor. Mai mult de atat ar fi citit ca marcaj pictat.
const WEAR_TRACK_LIFT: float = 0.16
## Cat de inchis e axul dintre fagase.
const WEAR_CENTER_DARK: Color = Color(0.74, 0.66, 0.56)


## Nuanta de UZURA pentru pozitia transversala `t`. Vezi blocul de mai sus.
##
## `base` e nuanta deja calculata (mijloc -> margine); functia o modifica, nu o
## inlocuieste, ca gradientul de praf de la margine sa ramana.
func _wear_shade(base: Color, t: float, dirt_here: bool = false) -> Color:
	# `dirt_here`: segment de pamant pe o bucla cu asfalt (`_dirt_ranges`) —
	# aceeasi uzura ca pe un drum de pamant intreg, doar pe segmentul asta.
	if not (road_is_loose() or dirt_here):
		return base
	var a := absf(t)
	# 1. Fagasul: o gaussiana in jurul lui WEAR_TRACK_POS.
	var d := (a - WEAR_TRACK_POS) / WEAR_TRACK_HALF
	var rut := exp(-d * d)
	# 2. Axul: se stinge acolo unde incepe fagasul, ca sa nu se anuleze reciproc.
	var mid := 1.0 - smoothstep(0.0, WEAR_TRACK_POS - WEAR_TRACK_HALF, a)
	var c := base.lerp(WEAR_CENTER_DARK, mid * 0.85)
	# FAGASUL SE OBTINE INTUNECAND RESTUL, nu luminand fagasul.
	#
	# Prima versiune aduna `lift` peste fagas si taia la 1.0 — si masurat pe mesh
	# fix asta se intampla: la +-0.34, +-0.50 si +-0.62 suma trecea de 1.0 si toate
	# TREI se taiau la alb. Fagasele nu ieseau doua urme, ci un PLATOU alb lat de
	# la -0.62 la +0.62, adica exact drumul uniform pe care il reparam. Sonda
	# arata 4 valori distincte pe 11 puncte de profil si aia era dovada.
	#
	# Vertex color poate doar sa INTUNECE (memoria `surfacetool-clamp-vertex-color`):
	# deci partea NEcalcata coboara cu `WEAR_TRACK_LIFT`, iar fagasul ramane sus.
	# Acelasi contrast, fara clamp, si urmele redevin doua.
	var unworn := WEAR_TRACK_LIFT * (1.0 - rut)
	return Color(
		maxf(c.r - unworn, 0.0),
		maxf(c.g - unworn, 0.0),
		maxf(c.b - unworn, 0.0),
		c.a)

## Culoarea drumului de ZAPADA BATATORITA (road_surface == "snow"), inainte de
## compensarea trecerii macro. Sub albul zapezii proaspete din paleta
## (snow #E9F2F0) si trasa spre albastru: pe drumul pe care se circula zapada
## e tasata si sta in umbra cerului. Alaturi de ea, terenul alb al iernii
## ramane treapta LUMINOASA — deci si aici linia de curs se citeste din
## valoare, doar ca pe dos fata de asfalt: drumul e cu o idee mai INCHIS si
## mai rece decat campul.
const SNOW_ROAD_COLOR: Color = Color(0.87, 0.91, 0.95)
## Media texturii macro de zapada (process_class_textures.surfaces()).
const SNOW_MACRO_MEAN: float = 0.850

## Nuanta BENZII DE RULARE pe drumul de zapada, ca multiplicator de vertex.
##
## Pe zapada gradientul lateral e INVERSUL nisipului, si citirea de referinta
## e alta: pe un drum de iarna banda calcata e mai INCHISA si mai albastra
## (zapada presata, aproape gheata), iar spre margini sta zapada proaspata,
## alba. Cum culorile de vertex doar INTUNECA (SurfaceTool taie la [0,1]),
## albul marginilor trebuie sa fie chiar materialul, iar mijlocul coboara de
## acolo: multiplicatorul inchide rosul mai tare decat albastrul, ca banda sa
## iasa rece, nu murdara.
const SNOW_MID_SHADE: Color = Color(0.84, 0.88, 0.95)

## Foaia de uzura a drumului de zapada (doar pe road_surface == "snow").
## Traieste cat pista; masinile scriu in ea prin stamp_wear.
var _road_wear: RoadWear = null


## Materialul soselei de zapada: acelasi continut ca materialul standard
## (culoare compensata x micro x macro x vertex color, mat), plus masca de
## uzura din RoadWear. Tot aici se NASTE foaia de uzura — material si foaie
## sunt un singur mecanism, nu au sens separat, iar dimensiunile benzii
## (lungime, latime acoperita) trebuie sa fie ACELEASI in amandoua.
func _snow_road_material(road_color: Color, micro: String, macro: String,
		tile: float) -> ShaderMaterial:
	var n := baked.size()
	var total: float = _dists[n]
	var span := 0.0
	for i in n:
		span = maxf(span, width_at_index(i))
	# Toata latimea, ambele parti, plus un metru de marja pe fiecare: o roata
	# cu doua tale afara inca lasa urma pe buza drumului.
	span = span * 2.0 + 2.0
	_road_wear = RoadWear.new()
	_road_wear.name = "RoadWear"
	_road_wear.setup(total, span)
	add_child(_road_wear)
	# Fagasele "de-o iarna": drumul de sat nu incepe alb ca foaia.
	_road_wear.preseed()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/road_snow.gdshader") as Shader
	mat.set_shader_parameter("base_color", road_color)
	mat.set_shader_parameter("micro_tex", _tex(micro))
	mat.set_shader_parameter("macro_tex", _tex(macro))
	mat.set_shader_parameter("wear_tex", _road_wear.get_texture())
	mat.set_shader_parameter("lane_len", total)
	mat.set_shader_parameter("lane_span", span)
	mat.set_shader_parameter("road_tile", tile)
	return mat


func _build_road() -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Fusta soselei peste apa se emite SEPARAT, in beton.
	#
	# Fusta obisnuita e vopsita in `theme_hill_color` — corect cat timp sub drum
	# e mal, absurd pe pod: de pe tarm se vedea o panglica de gazon plutind la
	# 8 m deasupra marii. Un tint pe vertex n-ar fi ajuns (culoarea de material se
	# INMULTESTE, iar din verde nu iese beton), si o cutie construita in hazard
	# nici atat: podul e drept, soseaua nu, deci grinda ii fuge de sub picioare pe
	# 36 m. Aici geometria e deja pe curba — se schimba doar in ce mesh intra.
	var deck_sides := SurfaceTool.new()
	deck_sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Coliziunea NU vine din mesh-ul cambrat: fizica ramane pe fasia plata
	# veche (2 vertecsi transversal), ca feel-ul sa nu se miste deloc.
	# Coroana de 3 cm e vizuala; rotile ruleaza pe planul de dinainte.
	var col := SurfaceTool.new()
	col.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Banda de GHEATA (vezi `_ice_ranges`): aceeasi geometrie, alt mesh si alt
	# material — nu e asfalt ud, e alta suprafata. Fusta ei intra tot aici, ca
	# marginea sa fie tot gheata, nu un tiv de pajiste sub un drum de gheata.
	var ice_top := SurfaceTool.new()
	ice_top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_ice := not _ice_ranges().is_empty()
	# PUNTEA DE LEMN (Kyoto, scena Kiyomizu): aceeasi geometrie si aceeasi
	# coliziune ca soseaua, alt mesh si alt material — tiparul ghetii de mai sus.
	# Pe o tema fara `wood_deck_ranges` lista e goala si nimic nu se schimba.
	var wood_top := SurfaceTool.new()
	wood_top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_wood := not _wood_deck_ranges().is_empty()
	# PAMANT PE FRACTII (`_dirt_ranges`: asfalt pe o parte din bucla, drum de
	# pamant pe alta): aceeasi geometrie, aceeasi coliziune, alt mesh si alt
	# material — tiparul ghetii si al puntii. Daca TOATA pista e drum nepavat
	# (`road_surface`), intervalele n-au obiect si nu se imparte nimic: ar costa
	# un material pentru o suprafata identica cu a soselei.
	var dirt_top := SurfaceTool.new()
	dirt_top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_dirt := has_dirt_ranges() and not road_is_loose()
	var down := Vector3.DOWN * ROAD_THICKNESS
	var n := baked.size()
	# UV-uri PATRATE: acelasi numar de metri pe ambele axe.
	#
	# Inainte U mergea 0..1 de-a latul soselei, adica o repetitie peste toata
	# latimea de 14 m, in timp ce V se repeta la 14 m — textura iesea intinsa
	# 14:1 lateral, deci granulatia aparea ca dungi longitudinale, nu ca pietris.
	var tile := 3.5
	var side_tile := 8.0
	# Nuanta per pozitie de profil: alb pe banda de rulare, gradat spre margini
	# — uzura/praful se aduna la margine, si gradientul face soseaua sa
	# citeasca a suprafata cu latime, nu a panglica uniforma.
	#
	# Pe nisip aceeasi directie, alta paleta (vezi DIRT_EDGE_SHADE): mijloc
	# palid batatorit, margini ocru. Nuanta nu se mai alege binar pe inelul
	# exterior, ci curge cu smoothstep pe |t| = 0.45..1.0 — inelul de la 0.85
	# primeste valoarea intermediara si trecerea iese degrade, nu dunga.
	var edge_shade := Color(0.84, 0.84, 0.86)
	var mid_shade := Color.WHITE
	if road_surface == "snow":
		# Gradient INVERSAT (vezi SNOW_MID_SHADE): alb la margini, banda de
		# rulare tasata si albastruie la mijloc.
		edge_shade = Color.WHITE
		mid_shade = SNOW_MID_SHADE
	elif road_is_loose():
		edge_shade = DIRT_EDGE_SHADE
	# Nuanta drumului afanat, impartita la media macro-ului ca a doua trecere de
	# textura sa n-o intunece — aceeasi compensare pe care o facea `road_material`
	# cand culoarea statea in material.
	var _loose_road_tint := Color.WHITE
	if road_is_loose():
		var drc := dirt_road_color()
		_loose_road_tint = Color(
			minf(drc.r / SAND_MACRO_MEAN, 1.0),
			minf(drc.g / SAND_MACRO_MEAN, 1.0),
			minf(drc.b / SAND_MACRO_MEAN, 1.0))
	# Aceeasi tinta, pentru segmentele de pamant ale unei bucle cu asfalt
	# (`has_dirt`): identica cu cea a unui drum de pamant intreg, calculata o
	# singura data. Pe pistele fara intervale ramane alb si nu se atinge.
	var dirt_seg_tint := Color.WHITE
	if has_dirt:
		var dtc := dirt_road_color()
		dirt_seg_tint = Color(
			minf(dtc.r / SAND_MACRO_MEAN, 1.0),
			minf(dtc.g / SAND_MACRO_MEAN, 1.0),
			minf(dtc.b / SAND_MACRO_MEAN, 1.0))
	# Peticele de zapada de pe asfalt (vezi "road_snow_low" in themes()). Null pe
	# orice tema fara munte, deci restul pistelor nu se schimba cu un pixel.
	var snow_tint: Variant = theme_flag("road_snow_tint", null)
	var snow_low := float(theme_flag("road_snow_low", 0.0))
	var snow_high := maxf(float(theme_flag("road_snow_high", 1.0)),
		snow_low + 0.001)
	var snow_amount := float(theme_flag("road_snow_amount", 0.0))
	# Pe un drum DIN zapada, peticele de zapada de pe asfalt n-au obiect:
	# suprafata e deja alba toata, iar mecanismul lor (materialul ridicat spre
	# alb + vertecsii intorsi spre asfalt) ar dilua chiar culoarea drumului.
	if road_surface == "snow":
		snow_amount = 0.0
	# Zgomotul peticelor, in coordonate de LUME — din acelasi motiv ca UV2-ul de
	# mai jos: peticele trebuie sa stea pe loc pe teren, nu sa curga cu panglica.
	# Daca ar fi functie de distanta parcursa, ar iesi dungi transversale
	# perfect regulate, adica exact tiparul de „desen tehnic" pe care il repara.
	#
	# Frecventa 0.09 da pete de 4-8 m: la 3.5 m latime de banda, o pata are
	# marimea unei masini — destul cat s-o vezi venind si sa alegi daca o
	# ocolesti, dar nu atat cat sa acopere toata soseaua deodata.
	var snow_noise := FastNoiseLite.new()
	snow_noise.seed = _world_seed() ^ 0x5A0D
	snow_noise.frequency = 0.09
	snow_noise.fractal_octaves = 2
	# Pe o tema cu zapada, materialul e ridicat spre alb cu ROAD_SNOW_CEIL, iar
	# vertecsii FARA zapada se intorc la asfalt cu factorul asta. Raportul e sub
	# 1.0 prin constructie (numaratorul e asfaltul, numitorul e asfaltul ridicat
	# spre alb), deci nu-l taie clamp-ul de vertex color.
	#
	# Pe restul pistelor `road_dark` ramane alb, deci `_road_shade` intoarce
	# nuanta neatinsa — celelalte lumi nu se schimba cu un pixel.
	var road_dark := Color.WHITE
	if snow_tint != null and snow_amount > 0.0:
		var lifted := (dirt_road_color() if road_is_loose() else asphalt_color()) \
			.lerp(snow_tint as Color, ROAD_SNOW_CEIL)
		var plain := dirt_road_color() if road_is_loose() else asphalt_color()
		road_dark = Color(
			plain.r / maxf(lifted.r, 0.001),
			plain.g / maxf(lifted.g, 0.001),
			plain.b / maxf(lifted.b, 0.001))
	for i in n:
		var j := (i + 1) % n
		# Golul canalului: nici asfalt, nici coliziune, nici fusta laterala.
		# Aici se rupe pista in doua si incepe saritura.
		if _road_gap(i):
			continue
		var on_ice := has_ice and _road_ice(i, j)
		var on_wood := has_wood and _frac_in_ranges(frac_at(i), _wood_deck_ranges())
		# Gheata si puntea de lemn sunt suprafete DECLARATE explicit, deci castiga
		# in fata pamantului daca intervalele se suprapun.
		var on_dirt := has_dirt and not on_ice and not on_wood \
			and _road_dirt(i, j)
		var dst := ice_top if on_ice else (wood_top if on_wood \
			else (dirt_top if on_dirt else top))
		var v0 := _dists[i] / tile
		var v1 := _dists[i + 1] / tile
		var s0v := _side_at(i)
		var s1v := _side_at(j)
		# Asfaltul UD e mai inchis la culoare (#246). E semnalul, nu decorul: o
		# portiune care iti taie grip-ul fara sa se vada ar fi necinstita — toate
		# celelalte hazarde se anunta (telegraf, lumini, bariere).
		#
		# Vertex color INTUNECA, nu lumineaza: valorile sunt taiate la [0,1],
		# deci se poate doar cobora din culoarea materialului. Aici asta e chiar
		# ce ne trebuie.
		var wet0 := _wet_shade(frac_at(i))
		var wet1 := _wet_shade(frac_at(j))
		# Latimea la CELE DOUA capete ale segmentului, nu una singura: asa
		# panglica se ingusteaza continuu cand va exista profilul, in loc sa
		# sara in trepte de cate un segment. Acum sunt egale.
		var hw0 := width_at_index(i)
		var hw1 := width_at_index(j)
		# Inelele profilului la capetele segmentului.
		var ring0: Array[Vector3] = []
		var ring1: Array[Vector3] = []
		for t in ROAD_PROFILE:
			var crown := Vector3.UP * (ROAD_CROWN * (1.0 - t * t))
			ring0.append(baked[i] + s0v * hw0 * t + crown)
			ring1.append(baked[j] + s1v * hw1 * t + crown)
		for k in ROAD_PROFILE.size() - 1:
			var ta: float = ROAD_PROFILE[k]
			var tb: float = ROAD_PROFILE[k + 1]
			# Praful de margine incepe mai tarziu pe pamant (0.66 in loc de
			# 0.45): intre fagas si acostament trebuie sa ramana drum curat,
			# altfel banda de rulare se termina direct in praf si drumul se
			# ingusteaza optic.
			#
			# Segmentul de pamant al unei bucle cu asfalt (`on_dirt`) primeste
			# EXACT paleta unui drum de pamant intreg: mijloc alb, margini ocru,
			# aceeasi uzura si aceeasi tinta (`dirt_seg_tint`).
			var seg_loose := road_is_loose() or on_dirt
			var seg_mid := Color.WHITE if on_dirt else mid_shade
			var seg_edge := DIRT_EDGE_SHADE if on_dirt else edge_shade
			var edge_lo := 0.66 if seg_loose else 0.45
			var ca := _wear_shade(
				seg_mid.lerp(seg_edge, smoothstep(edge_lo, 1.0, absf(ta))),
				ta, on_dirt)
			var cb := _wear_shade(
				seg_mid.lerp(seg_edge, smoothstep(edge_lo, 1.0, absf(tb))),
				tb, on_dirt)
			# Pe drumul AFANAT culoarea nu mai vine din material: shader-ul de
			# teren (vezi `road_material`) n-are `albedo_color`, deci nuanta
			# drumului se inmulteste AICI, in vertex color. Se compune peste
			# uzura, adica exact ordinea de dinainte — materialul inmultea si el
			# peste nuanta de profil.
			#
			# Se incadreaza in clamp-ul [0,1] prin constructie: tenta temei e
			# #D3CBBD (0.83, 0.80, 0.74), toate sub 1. O tema care ar cere un
			# drum mai deschis decat alb ar trebui sa ridice textura, nu asta.
			if on_dirt:
				ca *= dirt_seg_tint
				cb *= dirt_seg_tint
			elif road_is_loose():
				ca *= _loose_road_tint
				cb *= _loose_road_tint
			# UV-ul urmareste latimea LOCALA, ca dala sa ramana patrata si acolo
			# unde drumul se ingusteaza — altfel textura s-ar intinde in strangere.
			var ua := ta * (hw0 / tile)
			var ub := tb * (hw0 / tile)
			# UV2 din coordonate de LUME, ca la teren: a doua trecere trebuie sa
			# fie CONTINUA cu nisipul de langa ea, nu sa urmareasca panglica.
			# Daca ar merge pe distanta parcursa, peticele s-ar aseza in dungi
			# transversale perfect regulate — exact tiparul pe care il repara.
			var w0 := ring0[k]
			var w1 := ring1[k]
			var w0b := ring0[k + 1]
			var w1b := ring1[k + 1]
			var m0 := Vector2(w0.x, w0.z) * SURFACE_TILING_MACRO
			var m1 := Vector2(w1.x, w1.z) * SURFACE_TILING_MACRO
			var m0b := Vector2(w0b.x, w0b.z) * SURFACE_TILING_MACRO
			var m1b := Vector2(w1b.x, w1b.z) * SURFACE_TILING_MACRO
			# Zapada se aplica PER VERTEX, nu per pozitie de profil ca `ca`/`cb`:
			# tiparul e o functie de pozitie in lume, deci cele doua capete ale
			# aceluiasi segment (w0 si w1, la 3 m distanta) trebuie sa poata cadea
			# unul in petic si celalalt pe asfalt curat. Cu o culoare per profil,
			# peticele s-ar fi intins pe toata lungimea segmentului si ar fi iesit
			# tot dungi transversale.
			#
			# `road_shade` INTUNECA de la culoarea materialului (care e zapada, pe
			# temele cu zapada) inapoi spre asfalt — vezi _road_snow_weight pentru
			# de ce sensul e inversat.
			# Pamantul nu e asfalt: zapada de pe asfalt (`road_dark`) nu-l atinge,
			# iar materialul lui nu e ridicat spre alb ca sa-i faca loc.
			var seg_dark := Color.WHITE if on_dirt else road_dark
			var c0 := _road_shade(ca, seg_dark, _road_snow_weight(
				w0, snow_low, snow_high, snow_amount, snow_noise, ta)) * wet0
			var c1 := _road_shade(ca, seg_dark, _road_snow_weight(
				w1, snow_low, snow_high, snow_amount, snow_noise, ta)) * wet1
			var c0b := _road_shade(cb, seg_dark, _road_snow_weight(
				w0b, snow_low, snow_high, snow_amount, snow_noise, tb)) * wet0
			var c1b := _road_shade(cb, seg_dark, _road_snow_weight(
				w1b, snow_low, snow_high, snow_amount, snow_noise, tb)) * wet1
			if on_ice:
				# Gheata n-are uzura de margine si nici petice: culoarea vine
				# toata din material (vezi `_ice_road_material`).
				c0 = Color.WHITE; c1 = Color.WHITE
				c0b = Color.WHITE; c1b = Color.WHITE
			# Ordinea l0,l1,r0: fata triunghiului iese IN SUS (vezi istoricul
			# winding-ului — cu ordinea inversa normalele ieseau in jos).
			dst.set_color(c0); dst.set_uv(Vector2(ua, v0)); dst.set_uv2(m0)
			dst.add_vertex(w0)
			dst.set_color(c1); dst.set_uv(Vector2(ua, v1)); dst.set_uv2(m1)
			dst.add_vertex(w1)
			dst.set_color(c0b); dst.set_uv(Vector2(ub, v0)); dst.set_uv2(m0b)
			dst.add_vertex(w0b)
			dst.set_color(c0b); dst.set_uv(Vector2(ub, v0)); dst.set_uv2(m0b)
			dst.add_vertex(w0b)
			dst.set_color(c1); dst.set_uv(Vector2(ua, v1)); dst.set_uv2(m1)
			dst.add_vertex(w1)
			dst.set_color(c1b); dst.set_uv(Vector2(ub, v1)); dst.set_uv2(m1b)
			dst.add_vertex(w1b)
		# Fasia plata de coliziune (geometria veche, 2 vertecsi transversal).
		var l0 := baked[i] - s0v * hw0
		var r0 := baked[i] + s0v * hw0
		var l1 := baked[j] - s1v * hw1
		var r1 := baked[j] + s1v * hw1
		col.add_vertex(l0); col.add_vertex(l1); col.add_vertex(r0)
		col.add_vertex(r0); col.add_vertex(l1); col.add_vertex(r1)
		var u0 := _dists[i] / side_tile
		var u1 := _dists[i + 1] / side_tile
		var skirt := deck_sides \
			if _bridge_mix(i) > 0.5 or _overpass_mix(i) > 0.5 or on_wood else sides
		if on_ice:
			skirt = ice_top
		skirt.set_uv(Vector2(u0, 0)); skirt.add_vertex(l0)
		skirt.set_uv(Vector2(u1, 0)); skirt.add_vertex(l1)
		skirt.set_uv(Vector2(u0, 1)); skirt.add_vertex(l0 + down)
		skirt.set_uv(Vector2(u0, 1)); skirt.add_vertex(l0 + down)
		skirt.set_uv(Vector2(u1, 0)); skirt.add_vertex(l1)
		skirt.set_uv(Vector2(u1, 1)); skirt.add_vertex(l1 + down)
		skirt.set_uv(Vector2(u0, 0)); skirt.add_vertex(r0)
		skirt.set_uv(Vector2(u0, 1)); skirt.add_vertex(r0 + down)
		skirt.set_uv(Vector2(u1, 0)); skirt.add_vertex(r1)
		skirt.set_uv(Vector2(u0, 1)); skirt.add_vertex(r0 + down)
		skirt.set_uv(Vector2(u1, 1)); skirt.add_vertex(r1 + down)
		skirt.set_uv(Vector2(u1, 0)); skirt.add_vertex(r1)
		skirt.set_uv(Vector2(u0, 0)); skirt.add_vertex(l0 + down)
		skirt.set_uv(Vector2(u1, 0)); skirt.add_vertex(l1 + down)
		skirt.set_uv(Vector2(u0, 1)); skirt.add_vertex(r0 + down)
		skirt.set_uv(Vector2(u0, 1)); skirt.add_vertex(r0 + down)
		skirt.set_uv(Vector2(u1, 0)); skirt.add_vertex(l1 + down)
		skirt.set_uv(Vector2(u1, 1)); skirt.add_vertex(r1 + down)
	# index() inainte de generate_normals(): fara el, fiecare triunghi isi tine
	# vertecsii lui si normalele se mediaza doar in grupul implicit de netezire;
	# indexat, inelele vecine IMPART vertecsii si lumina curge continuu in lungul
	# soselei in loc sa se rupa in fasii la fiecare 3 m.
	top.index()
	top.generate_normals()
	sides.index()
	sides.generate_normals()
	deck_sides.index()
	deck_sides.generate_normals()
	# Asfaltul racoros-inchis face masinile saturate sa "sara" din ecran, iar
	# granulatia de pietris il scoate din senzatia de plastic turnat. Textura e
	# gri si se inmulteste peste culoare, deci nu schimba paleta.
	# UV-urile soselei sunt patrate (3.5 m pe ambele axe), asa ca pietrisul arata
	# a pietris si nu a dungi intinse.
	#
	# DOUA texturi, doua scari (vezi process_class_textures.surfaces()): agregatul
	# pe UV1 la 3.5 m, peticele si arcele de cauciuc pe UV2 la 45 m. Pana acum
	# soseaua avea o singura trecere, si aia cu o fotografie AERIANA de 30 m
	# stransa la 3.5 m — de aceea masura p25..p75 de 2.76..3.60, adica o panglica
	# aproape fara variatie.
	#
	# Culoarea e IMPARTITA la media trecerii macro (0.900), altfel a doua
	# inmultire ar intuneca soseaua cu 10%. Compensarea sta aici, si nu in media
	# texturii, pentru ca acolo n-ar fi incaput granulatia — vezi nota din
	# surfaces(). Randat, asfaltul iese identic cu inainte; se schimba doar cat
	# de uniform e.
	#
	# Roughness 0.82 + specular 0.3 (style_bible §4): singura suprafata din lume
	# cu un sheen vizibil — o banda discreta de lumina pe asfalt spre soare,
	# ca in Art of Rally. Restul lumii ramane mat (0.15 pe world_material).
	# CULL_BACK: fata soselei e garantat in sus (winding-ul e emis consistent
	# aici), deci nu platim fiecare pixel de doua ori.
	# Impartirea e pe canale, nu pe Color intreg: `Color / float` ar imparti si
	# alfa, si ar iesi 1.11 pe un material opac.
	#
	# DRUMUL NEPAVAT foloseste ACELEASI doua treceri, dar cu texturile de nisip si
	# fara sheen: nisipul batatorit n-are pelicula de bitum care sa prinda lumina,
	# iar specularul de 0.3 pastrat aici l-ar fi facut sa luceasca a asfalt vopsit.
	# Roughness 1.0 + specular 0 il scoate din familia "suprafata neteda".
	# Micro-ul e surface_sand (aceeasi granulatie ca terenul, la 3.5 m in loc de
	# 3.125 — deci si aceeasi lume), macro-ul e surface_sand_macro: petele lui de
	# 45 m sunt exact tiparul de nisip spalat de ploaie pe care il vrem.
	var base := asphalt_color()
	var macro_mean := ASPHALT_MACRO_MEAN
	if road_surface == "snow":
		base = SNOW_ROAD_COLOR
		macro_mean = SNOW_MACRO_MEAN
	elif road_is_loose():
		base = dirt_road_color()
		macro_mean = SAND_MACRO_MEAN
	# Pe temele cu zapada pe drum, materialul poarta o culoare INTRE asfalt si
	# zapada, iar vertecsii o duc in ambele sensuri: in jos spre asfalt (peste
	# tot), in sus... nicaieri, ca nu se poate. Vezi _road_snow_weight pentru de
	# ce culorile de vertex nu pot depasi 1.0.
	#
	# De ce nu direct culoarea zapezii, cum era intr-o versiune intermediara:
	# TEXTURA SE INMULTESTE PESTE ALBEDO. Cu albedo alb, granulatia de asfalt
	# (o textura gri, medie ~0.5) cadea peste alb si iesea gri deschis — adica
	# soseaua se albea pe TOATA pista, si in pasunea verde de la 33 m, unde
	# cifrele spuneau limpede ca zapada e 0%. Se vedea doar in A/B cu ramura de
	# baza: acelasi cadru, drum albastru-inchis inainte, gri palid dupa.
	#
	# `ROAD_SNOW_CEIL` e cat de alb poate ajunge peticul cel mai alb. Materialul
	# se ridica exact atat, iar restul soselei se intoarce la asfalt prin vertex
	# color. Peste ~0.45 reapare spalarea de mai sus; sub ~0.25 peticul nu se mai
	# vede ca zapada.
	if road_dark != Color.WHITE:
		base = base.lerp(snow_tint as Color, ROAD_SNOW_CEIL)
	var road_color := Color(
		base.r / macro_mean,
		base.g / macro_mean,
		base.b / macro_mean)
	var micro := "res://assets/textures/surface_asphalt.png"
	var macro := "res://assets/textures/surface_asphalt_macro.png"
	var rough := 0.82
	var spec := 0.3
	if road_surface == "snow":
		# Zapada tasata, in ACEEASI schema de doua treceri: micro = snow_01
		# (zapada calcata, urmele raman variatie de luminanta), macro =
		# snow_field_aerial (pete de zapada suflata de vant, la 45 m).
		# MATA, ca placa de gheata (_ice_sheet_material a invatat lectia):
		# cu soarele jos al Baikalului, orice luciu pe o suprafata aproape
		# alba pune o pata alba cat jumatate de ecran.
		micro = "res://assets/textures/surface_snow.png"
		macro = "res://assets/textures/surface_snow_macro.png"
		rough = 1.0
		spec = 0.0
	elif road_is_loose():
		micro = "res://assets/textures/surface_sand.png"
		macro = "res://assets/textures/surface_sand_macro.png"
		rough = 1.0
		spec = 0.0
	# Pe zapada, materialul standard e inlocuit cu shaderul care citeste masca
	# de uzura — ACELASI continut vizual si zero materiale in plus: il
	# inlocuieste pe cel pe care soseaua l-ar fi avut oricum.
	var road_override: Material = null
	if road_surface == "snow":
		road_override = _snow_road_material(road_color, micro, macro, tile)
	else:
		# Restul carosabilelor primesc shaderul cu stingere: aceeasi imagine
		# aproape, dar granulatia se duce spre culoarea de baza cu distanta.
		# Vezi road_detail_fade.gdshader. Ca si la zapada, INLOCUIESTE
		# materialul care s-ar fi construit oricum, deci garda de materiale nu
		# se misca.
		road_override = _road_fade_material(road_color, micro, macro, rough, spec)
	_add_mesh_with_collision(top.commit(), road_color,
		_tex(micro), rough, spec,
		BaseMaterial3D.CULL_BACK, col.commit(), _tex(macro), true,
		road_override, "RoadTop", true)
	_add_mesh_with_collision(sides.commit(), theme_hill_color.darkened(0.2),
		null, 1.0, 0.5, BaseMaterial3D.CULL_DISABLED,
		null, null, true, null, "RoadSides")
	if has_wood:
		wood_top.index()
		wood_top.generate_normals()
		var wood_mesh := wood_top.commit()
		if wood_mesh != null and wood_mesh.get_surface_count() > 0:
			var winst := MeshInstance3D.new()
			winst.name = "StageDeckTop"
			winst.mesh = wood_mesh
			winst.material_override = _wood_deck_material()
			add_child(winst)
	if has_ice:
		ice_top.index()
		ice_top.generate_normals()
		var ice_mesh := ice_top.commit()
		if ice_mesh != null and ice_mesh.get_surface_count() > 0:
			var inst := MeshInstance3D.new()
			inst.name = "IceRoad"
			inst.mesh = ice_mesh
			inst.material_override = _ice_road_material()
			add_child(inst)
	if has_dirt:
		dirt_top.index()
		dirt_top.generate_normals()
		var dirt_mesh := dirt_top.commit()
		if dirt_mesh != null and dirt_mesh.get_surface_count() > 0:
			var dinst := MeshInstance3D.new()
			dinst.name = "DirtRoad"
			dinst.mesh = dirt_mesh
			dinst.material_override = _dirt_road_material()
			add_child(dinst)
	if not _channels.is_empty():
		var deck_mesh := deck_sides.commit()
		if deck_mesh != null and deck_mesh.get_surface_count() > 0:
			_add_mesh_with_collision(deck_mesh, _deck_color(),
				null, 1.0, 0.5, BaseMaterial3D.CULL_DISABLED,
				null, null, true, null, "ChannelDeckSides")


## Cat de alba e zapada de pe asfalt, ca greutate 0..1 pentru un vertex.
##
## Intoarce DOAR greutatea, nu culoarea, si asta e consecinta directa a bugului
## care a costat versiunea precedenta:
##
##   SURFACETOOL TAIE CULORILE DE VERTEX LA [0,1].
##
## Prima varianta a mers pe „culoarea de vertex se inmulteste cu albedo-ul, deci
## ca sa iasa alb peste asfaltul inchis (#3B3D4D) pun un factor de ~3.9x".
## Rationamentul e corect pe hartie si IMPOSIBIL de executat: `set_color(2.4)`
## ajunge 1.0 in mesh. Masurat pe pista construita — max.r = 1.000 pe toate cele
## 7490 de varfuri, 0.0% suprafata patata, adica efect ZERO — desi aceeasi
## functie, chemata direct, dadea 53.8% acoperire si factori pana la 2.4.
## Sonda de coacere spunea „e acolo", ecranul spunea „nu e nimic; vezi si nota
## din CLAUDE.md despre efecte care se numara in loc sa se vada.
##
## Solutia inverseaza sensul: ALBEDO-UL MATERIALULUI DEVINE ZAPADA, iar culoarea
## de vertex INTUNECA inapoi spre asfalt peste tot unde nu e zapada. Inmultirea
## merge acum in jos (0.24 / 0.91 = 0.26, cuminte sub 1.0), deci nu se taie
## nimic. E aceeasi mecanica pe care o foloseau deja bordurile — albedo alb,
## culoarea din vertex — doar ca aici motivul e o limita a formatului, nu gustul.
##
## Costul: ZERO materiale in plus si nicio trecere de transparenta. Varianta
## „naturala" (un al doilea mesh alb cu alfa peste sosea) ar fi adus si un
## material, si overdraw pe toata banda de rulare — exact constrangerea pe care
## CLAUDE.md o numeste cea reala pe mobil.
## Nuanta finala a unui vertex de sosea: gradientul de uzura, intunecat de la
## zapada inapoi la asfalt acolo unde nu e zapada (`w` = 0 -> asfalt curat,
## `w` = 1 -> zapada plina). Pe pistele fara zapada `dark` e alb si functia
## intoarce exact `shade`, deci nu schimba nimic.
func _road_shade(shade: Color, dark: Color, w: float) -> Color:
	if dark == Color.WHITE:
		return shade
	var mix := Color(
		lerpf(dark.r, 1.0, w),
		lerpf(dark.g, 1.0, w),
		lerpf(dark.b, 1.0, w))
	return Color(shade.r * mix.r, shade.g * mix.g, shade.b * mix.b)


func _road_snow_weight(v: Vector3, low: float, high: float, amount: float,
		noise: FastNoiseLite, t: float) -> float:
	# Densitatea creste cu altitudinea: curat in sat, patat pe culme.
	var alt := smoothstep(0.0, 1.0, clampf((v.y - low) / (high - low), 0.0, 1.0))
	if alt <= 0.0:
		return 0.0
	# PRAGUL SE MISCA CU ALTITUDINEA, INTENSITATEA CU POZITIA PE LATIME — si cele
	# doua NU se inmultesc intre ele. O versiune intermediara le combina intr-un
	# singur prag (`1 - amount * alt * edge_bias`), si atunci pe axul soselei
	# pragul ramanea la 0.81..1.00, unde zgomotul (masurat: 3.8% din valori trec
	# de 0.75) nu ajunge aproape niciodata.
	#
	# Asa, pragul depinde DOAR de cota: la varf coboara la 0.45, unde trece ~60%
	# din zgomot. Cat de alb iese peticul se decide dupa aceea.
	# TRECEREA E INGUSTA (0.07), si asta e a doua corectie facuta pe captura, nu
	# pe rationament. Cu o banda larga (0.18) aproape fiecare vertex primea o
	# greutate mica dar nenula, iar rezultatul nu era „asfalt cu petice de
	# zapada", ci o sosea uniform CENUSIE — beton ud pe toata culmea. Se vedea
	# imediat in captura, desi cifrele de acoperire aratau bine: exact capcana
	# „efectele nu se verifica numarand".
	#
	# Ingusta, marginea peticului e o margine: ai zapada SAU asfalt, cu doar
	# cativa metri de trecere. Aia e si diferenta dintre „petic" si „ceata".
	var noise_v := noise.get_noise_3d(v.x, v.y, v.z) * 0.5 + 0.5
	var thresh := lerpf(0.92, 0.52, alt)
	var w := smoothstep(thresh, thresh + 0.07, noise_v)
	if w <= 0.0:
		return 0.0
	# Banda de rulare ramane curata: rotile o matura, zapada rezista pe margini
	# si pe axul dintre urme. 0.12 la mijloc, 1.0 pe buza — pe ax peticul e doar
	# o umbra de alb, cat sa nu iasa doua dungi negre perfect paralele, dar
	# destul de putin cat linia de curs sa ramana citibila pe asfalt inchis
	# (style_bible §1). Cu 0.45, cat era inainte, mijlocul se albea si el si
	# soseaua isi pierdea rolul de suprafata cea mai inchisa din cadru.
	return w * lerpf(0.12, 1.0, smoothstep(0.15, 0.95, absf(t))) * amount

## Cati metri de sosea raman FARA perete de o parte si de alta a unei
## bifurcatii.
##
## Numarul asta a costat o cursa intreaga. Prima varianta n-avea degajare deloc,
## iar peretele de pe marginea soselei trecea drept peste gura scurtaturii: cele
## doua masini care alesesera s-o ia au ramas infipte in el la fractia 0.71, cu
## 29 de izbituri si 4.7 m/s medie pe felia aia, in timp ce masinile care NU o
## luau terminau 2.14 tururi curat. Sonda de cursa a aratat-o imediat; un
## playtest ar fi zis doar "se blocheaza acolo".
##
## 26 m acopera si intrarea, si iesirea, si lasa loc de o linie de apropiere.
const JUNCTION_CLEARANCE_M: float = 26.0

## Indicii de pe bucla principala unde se leaga scurtaturile (intrari + iesiri).
func _junction_indices() -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := baked.size()
	if n == 0:
		return out
	for bi in range(1, routes.size()):
		out.append(int(routes[bi].entry_frac * float(n)) % n)
		out.append(int(routes[bi].exit_frac * float(n)) % n)
	return out


func _near_junction(i: int, junctions: PackedInt32Array, n: int) -> bool:
	# Gura devierii unui pasaj rotativ e o bifurcatie ca oricare alta: peretele
	# soselei nu are voie sa treaca peste ea. Vezi `_span_wall_free`.
	for w in _span_wall_free:
		if ((i - w.x) % n + n) % n < w.y:
			return true
	if junctions.is_empty():
		return false
	var spacing := _dists[n] / float(n)
	var span := int(JUNCTION_CLEARANCE_M / maxf(spacing, 0.001))
	for j in junctions:
		var d := absi(i - j)
		d = mini(d, n - d) # bucla: si peste linia de start
		if d <= span:
			return true
	return false


## Gardul rosu de pe marginea soselei.
##
## Pe DESERT nu se mai emite deloc: peretii de canion din [TrackCliffs] preiau si
## rolul vizual, si coliziunea. Un gard rosu de 1.3m langa o faleza de 10m arata
## ca o bariera de santier lipita peste peisaj — exact senzatia de "margine
## artificiala" pe care canionul o inlocuieste.
##
## Regula de asezare (exterior mereu, interior doar unde e inaltat) NU dispare —
## s-a mutat in TrackSideSampler.wall_segments(), de unde o citesc si falezele, si
## popicele. O singura definitie, deci nu se pot contrazice.
func _build_walls() -> void:
	var walls_on := bool(theme_flag("walls", true))
	# Parapetul de TABLIER traieste separat de peretii pistei: pe Chongqing
	# ("walls": false — e oras, nu circuit cu mantinela) podul peste golf si
	# rampele suspendate tot au balustrada de beton, fiindca balustrada e
	# parte din citirea podului (si, masurat cu ProbeRace: fara ea, bumping-ul
	# pe tablierul cu apa pe ambele parti arunca masinile in golf).
	var deck_rails := bool(theme_flag("deck_rails", walls_on))
	if not walls_on and not deck_rails:
		return
	var water_only := bool(theme_flag("walls_water_only", false))
	var sea_y_walls := _sampler.mean_road_y() + sea_level_offset
	var loop_poly := PackedVector2Array()
	for p in _points():
		loop_poly.append(Vector2(p.x, p.z))
	var n := baked.size()
	var junctions := _junction_indices()
	var total_len: float = _dists[n] if _dists.size() > n else 0.0
	# Buza pe care se planteaza stalpii de RAIL_POSTS, adunata cat se cladeste
	# peretele: acolo se stie deja si latura, si ca segmentul chiar ar fi primit
	# perete (nu e in dreptul unei jonctiuni sau al unui gol de canal).
	var post_spots: Array[Vector3] = []
	for side_sign: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var emitted := false
		# Peste apa, acelasi perete devine PARAPET DE POD: aceeasi geometrie, alt
		# mesh, alta culoare. Podul isi cere balustrada, dar una construita in
		# hazard ar fi insirata pe axa lui LOCALA — o dreapta — in timp ce soseaua
		# se curbeaza: la 35 m de gol iesise deja de langa drum si plutea peste
		# mare. Aici geometria e a soselei prin constructie, si asta e tot ce
		# trebuia. Pe interiorul buclei peretele oricum nu se emite decat pe
		# portiunile inaltate, deci pe pod parapetul apare exact unde e apa.
		var deck := SurfaceTool.new()
		deck.begin(Mesh.PRIMITIVE_TRIANGLES)
		var deck_emitted := false
		for i in n:
			var j := (i + 1) % n
			if _near_junction(i, junctions, n):
				continue
			if _road_gap(i) or _road_ice(i):
				continue # buza golului: dincolo de ea nu mai e pe ce sa stea
			var b0 := baked[i] + _side_at(i) * width_at_index(i) * side_sign
			var b1 := baked[j] + _side_at(j) * width_at_index(j) * side_sign
			var mid := (b0 + b1) * 0.5
			# Pe pasaj, parapet de beton pe AMBELE parti: e un tablier in aer,
			# si golul de sub el e un alt drum — cazi pe el, nu in apa.
			# Viaductul e tot un tablier (gol si sub asfalt), doar ca golul
			# lui e sapat in teren, nu un canal — parapetul i se cuvine la fel.
			var on_deck := _bridge_mix(i) > 0.5 or _overpass_mix(i) > 0.5 				or _viaduct_mix(i) > 0.5
			# Parapetul DECLARAT se citeste inaintea oricarei alte reguli.
			# Pana aici era citit dupa `if not walls_on: continue`, deci pe o
			# pista fara gard (Chongqing) stalpii declarati nu se emiteau
			# niciodata — iar exact acolo sunt singurul lucru care spune
			# soferului ca la marginea asfaltului incepe caderea: din scaunul
			# masinii buza cornisei e sub linia orizontului, deci nu se vede
			# nimic din rapa, doar apa lipita de asfalt (masurat, r4 si r6).
			# Un stalp de 0.95 m e peste linia aia. Nu aduce coliziune (vezi
			# _build_rail_posts) — nu inchide drumul, doar il marcheaza.
			var mode := -1
			if not on_deck:
				var frac := _dists[i] / total_len if total_len > 0.0 else 0.0
				mode = _rail_mode_at(frac, side_sign)
				if mode == RAIL_POSTS:
					post_spots.append(b0)
			if not walls_on and not on_deck:
				continue
			var exterior := not Geometry2D.is_point_in_polygon(
				Vector2(mid.x, mid.z), loop_poly)
			var elevated := mid.y > 1.0
			if not exterior and not elevated and not on_deck:
				continue
			# GARD DOAR LANGA APA (optional, oct 2026, Ha Long): `"walls_water_only":
			# true`. Tema mosteneste de la Okinawa gardul exterior INVIZIBIL
			# (`wall_visible` false) — acolo justificat, digul are mare pe ambele
			# parti. Pe Ha Long insa „exterior sau mai sus de 1 m" acopera aproape
			# toata bucla, si pe uscat masina se lovea de un zid nevazut la
			# marginea asfaltului, pe nisip deschis: raportat la volan ca „nu poti
			# iesi de pe drum". Aici gardul ramane doar unde dincolo de margine e
			# APA (fundul sub oglinda marii in primii 15 m); pe nisip iesirea e
			# libera, iar ceasul de offroad (#497) face restul.
			if not on_deck and water_only:
				var out := _side_at(i) * side_sign
				var wet := false
				for k: float in [3.0, 8.0, 15.0]:
					var q := mid + out * k
					if _sampler.ground_y(q.x, q.z) < sea_y_walls:
						wet = true
						break
				if not wet:
					continue
			# Parapetul declarat al pistei bate regula implicita. Pe pod NU:
			# balustrada podului e parte din citirea podului (vezi mai sus).
			if not on_deck and mode != -1:
				continue
			var t0 := b0 + Vector3.UP * WALL_HEIGHT
			var t1 := b1 + Vector3.UP * WALL_HEIGHT
			var into := deck if on_deck else st
			into.add_vertex(b0); into.add_vertex(t0); into.add_vertex(b1)
			into.add_vertex(t0); into.add_vertex(t1); into.add_vertex(b1)
			if on_deck:
				deck_emitted = true
			else:
				emitted = true
		if emitted:
			st.generate_normals()
			# wall_visible = false pastreaza trimesh-ul dar stinge panglica:
			# bariera vizuala devine treaba scenografiei (gard, zid de piatra).
			# Parapetul de pod NU asculta de cheie — balustrada podului e parte
			# din citirea podului, nu o margine artificiala.
			_add_mesh_with_collision(st.commit(), Color(0.9, 0.25, 0.2),
				null, 1.0, 0.5, BaseMaterial3D.CULL_DISABLED, null, null,
				bool(theme_flag("wall_visible", true)), null, "OuterWall")
		if deck_emitted:
			deck.generate_normals()
			_add_mesh_with_collision(deck.commit(),
				_deck_color(),
				null, 1.0, 0.5, BaseMaterial3D.CULL_DISABLED,
				null, null, true, null, "WallDeck")
	_build_rail_posts(post_spots)


## PARAPET DE BETON CU COLIZIUNE REALA (opt-in; Transfagarasan, oct 2026).
##
## Intervale (frac_start, frac_end, latura +-1 sau 0 = ambele, stil).
## Stil 0 = beton cu blocuri alb-rosii (Transfagarasan). Stil 1 = BUZA DE
## STANCA (#509, Cappadocia): mai inalta, mai groasa, cu creasta neregulata si
## o singura culoare de roca — peretele care lipseste intre asfalt si coaja
## stancii goale, nu un parapet de sosea.
## Gol = nimic, deci orice pista care nu le declara ramane bit-identica.
##
## De ce nu `_rail_segments`: acolo singurul regim cu efect pe o pista fara
## ziduri e RAIL_POSTS, FARA coliziune (stalpi de 11 cm pe buza). Aici se
## cere opusul: o bariera care chiar opreste masina, ca pe serpentinele
## reale (parapet jos de beton alb-rosu), ca sa nu poti taia o serpentina
## coborand pe iarba de pe o ramura pe urmatoarea. De aici inaltimea: 1.1 m
## deasupra soselei, mai mult decat poate sari o masina fara rampa.
const PARAPET_HEIGHT: float = 1.1
const PARAPET_THICK: float = 0.6
## Distanta dintre marginea asfaltului si fata parapetului: fara ea, parapetul
## intra in banda (ProbeLaneClear).
const PARAPET_GAP: float = 0.25
## Cat coboara sub nivelul soselei, ca pe taluz sa nu ramana jos o crapatura.
const PARAPET_SKIRT: float = 0.9
## Lungimea unui bloc alb sau rosu (dungile de pe parapetul real).
const PARAPET_BLOCK_M: float = 4.0
## Stilul 1 (buza de stanca): inaltimea medie si cat urca/coboara creasta.
const ROCK_LIP_HEIGHT: float = 1.6
const ROCK_LIP_WAVE: float = 0.45
const ROCK_LIP_THICK: float = 1.4
## Stilul 2 (BERMA de moloz, Carrara): dambul continuu de la marginea unei
## terase, dinspre gol. 0.6 m inalt, cu fata dinspre drum in panta (se citeste ca
## moloz, nu ca bariera de beton), dar abrupta (~53 grade): un prag lateral
## > 0.3 m e zid pentru roata (memoria `suprafete-cu-goluri-si-praguri`) si
## berma are tocmai rolul sa opreasca masina, nu sa o lanseze.
const BERM_HEIGHT: float = 0.6
const BERM_RUN: float = 0.45
## SPATELE bermei (spre banc/gol): creasta plata si apoi o RAMPA blanda (~25 grade), nu
## perete. Masurat pe Carrara (ProbeRace, runda 4): o masina impinsa peste berma de o lovitura
## laterala ateriza pe bancul plat de DINCOLO, cu berma de 0.6 m verticala in fata (spatele
## vechi cobora drept 0.9 m), si ramanea blocata acolo pana la repunerea de stall — acelasi
## prag lateral > 0.3 m care e zid. Cu rampa, masina de dincolo urca la loc pe drum.
const BERM_CREST: float = 0.3
const BERM_BACK_RUN: float = 1.3
## Berma se subtiaza spre capete pe atatia metri: un capat taiat drept e un zid
## pe traiectoria masinii care iese larg dintr-un ac.
const BERM_TAPER_M: float = 10.0
const BERM_THICK: float = 1.1
## Stilul 3 (BALUSTRADA de gresie, Angkor: caile peste sant, brief §2 randurile A si D):
## un zid jos si drept, in culoarea pietrei templului, nu beton alb-rosu si nu buza de
## stanca (ROCK_DARK iese rugina pe gresie, memoria `rock-dark-nu-pe-bazalt`). Un singur slot,
## fara dungi: `CONCRETE` (gri-bej). ROCK_LIGHT iese PORTOCALIU pe atlas, iar alternat cu
## CORAL_SAND citea a bariera de trafic (captura --gamecam de pe calea de vest). 1 m: peste
## pragul de 0,3 m e zid pentru roata, deci tine masinile pe cale; golurile din ea sunt
## intervale lipsa in `custom_parapets`, nu un regim aparte. E PLACEHOLDER-ul de coliziune
## al balustradei naga (decor, pasul 8), care se aseaza peste el.
const BALUSTRADE_HEIGHT: float = 1.0
const BALUSTRADE_THICK: float = 0.5
## Capatul dinspre masini al fiecarei portiuni de balustrada se DESFACE spre exterior (ca
## terminatia unei parapete de autostrada): `BALUSTRADE_FLARE_OUT` m mai departe de drum la capat,
## lipit de margine dupa `BALUSTRADE_FLARE_M` m. Masurat pe Angkor (ProbeRace, 16 seed-uri): cu
## capatul drept, masinile impinse pe umar in gramada de la start loveau FATA capatului la
## 36-43 m/s — 3 ejectari „perete” in primele 7 s. Desfacut, contactul e razant (~9 grade).
const BALUSTRADE_FLARE_M: float = 16.0
const BALUSTRADE_FLARE_OUT: float = 2.5


func _parapet_segments() -> Array[Vector4]:
	return []


## Doar pentru sonde A/B (`ProbeRace --no-parapet`): construieste pista fara
## parapete, ca "inainte" sa fie aceeasi scena, nu alta ramura.
static var probe_skip_parapets: bool = false


func _build_parapets() -> void:
	var segs := _parapet_segments()
	if segs.is_empty() or probe_skip_parapets:
		return
	var n := baked.size()
	var total_len: float = _dists[n] if _dists.size() > n else 0.0
	if n < 3 or total_len <= 0.0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var emitted := false
	# `balustrade_skin` (tema): stilul 3 ramane DOAR coliziune, iar vizualul il dau modulele GLB ale
	# pistei (Angkor: naga si uriasii, asezati de generator pe aceeasi linie). Fara cheie: identic.
	var skin := bool(theme_flag("balustrade_skin", false))
	var st_skin := SurfaceTool.new()
	st_skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var emitted_skin := false
	var st_main := st
	for seg in segs:
		for side_sign: float in [-1.0, 1.0]:
			if not is_zero_approx(seg.z) and signf(seg.z) != side_sign:
				continue
			var rock := int(seg.w) == 1
			var berm := int(seg.w) == 2
			var balus := int(seg.w) == 3
			st = st_skin if (balus and skin) else st_main
			var thick := ROCK_LIP_THICK if rock else PARAPET_THICK
			if berm:
				thick = BERM_THICK
			elif balus:
				thick = BALUSTRADE_THICK
			# Sectiunea transversala la fiecare punct copt din interval.
			var secs: Array = [] # [inner_top, outer_top, inner_bot, outer_bot, dist]
			# Intervalul poate TRECE peste linia de start (`seg.y < seg.x`, ca la rape si sectoare):
			# berma de la intrarea in piazzale (Carrara) incepe inainte de linie si continua dupa ea,
			# fara gaura in mijloc. Punctele se iau in ORDINEA mersului (intai cele de dupa seg.x,
			# apoi cele de pana la seg.y), iar `dist` creste monoton peste linie (+ lungimea
			# turului). Fara trecere peste linie ordinea si cifrele raman exact cele vechi.
			var wraps: bool = seg.y < seg.x
			var order: Array[int] = []
			if wraps:
				for i in n:
					if _dists[i] / total_len >= seg.x:
						order.append(i)
				for i in n:
					if _dists[i] / total_len <= seg.y:
						order.append(i)
			else:
				for i in n:
					var fo := _dists[i] / total_len
					if fo >= seg.x and fo <= seg.y:
						order.append(i)
			var d_first := -1.0
			var d_last := -1.0
			if (berm or balus) and not order.is_empty():
				d_first = _parapet_dist(order[0], wraps, seg.y, total_len)
				d_last = _parapet_dist(order[order.size() - 1], wraps, seg.y, total_len)
			for i in order:
				var c := baked[i]
				var side := _side_at(i)
				var e := c + side * (width_at_index(i) + PARAPET_GAP) * side_sign
				if balus:
					var din := _parapet_dist(i, wraps, seg.y, total_len) - d_first
					var fl := 1.0 - smoothstep(0.0, 1.0, din / BALUSTRADE_FLARE_M)
					e += side * side_sign * BALUSTRADE_FLARE_OUT * fl
				var out := side * side_sign
				var h := BALUSTRADE_HEIGHT if balus else PARAPET_HEIGHT
				if rock:
					# Creasta neregulata din doua sinusuri cu perioade prime
					# intre ele: nu se repeta vizibil pe o tura de elice.
					var d: float = _dists[i]
					h = ROCK_LIP_HEIGHT + ROCK_LIP_WAVE * (0.6 * sin(d * 0.41)
						+ 0.4 * sin(d * 1.37 + 1.1))
				if berm:
					var di := _parapet_dist(i, wraps, seg.y, total_len)
					var tap := smoothstep(0.0, 1.0, minf(
						(di - d_first) / BERM_TAPER_M,
						(d_last - di) / BERM_TAPER_M))
					h = BERM_HEIGHT * maxf(tap, 0.05)
					# fata dinspre drum in panta: baza la marginea asfaltului,
					# creasta la BERM_RUN dincolo
					secs.append([
						e + out * BERM_RUN + Vector3.UP * h,
						e + out * (BERM_RUN + BERM_CREST) + Vector3.UP * h,
						e - Vector3.UP * 0.15,
						e + out * (BERM_RUN + BERM_CREST + BERM_BACK_RUN) - Vector3.UP * 0.35,
						_dists[i], side * side_sign])
					continue
				secs.append([
					e + Vector3.UP * h,
					e + out * thick + Vector3.UP * h,
					e - Vector3.UP * PARAPET_SKIRT,
					e + out * thick - Vector3.UP * PARAPET_SKIRT,
					_dists[i], side * side_sign])
			if secs.size() < 2:
				continue
			if balus and skin:
				emitted_skin = true
			else:
				emitted = true
			for k in secs.size() - 1:
				var a: Array = secs[k]
				var b: Array = secs[k + 1]
				var block := int(floor(float(a[4]) / PARAPET_BLOCK_M)) % 2
				var slot := Palette.FOAM_WHITE if block == 0 else Palette.KERB_RED
				if rock:
					slot = Palette.ROCK_DARK
				elif berm:
					slot = Palette.CORAL_SAND if block == 0 else Palette.MARBLE_GREY
				elif balus:
					slot = Palette.CONCRETE
				var outv: Vector3 = a[5]
				# top, fata dinspre sosea, fata dinspre vale
				_parapet_quad(st, a[0], b[0], b[1], a[1], slot, Vector3.UP)
				_parapet_quad(st, a[2], b[2], b[0], a[0], slot, -outv)
				_parapet_quad(st, a[1], b[1], b[3], a[3], slot, outv)
			# Capetele, ca sa nu ramana gol vizibil la intreruperi.
			var first: Array = secs[0]
			var last: Array = secs[secs.size() - 1]
			var d0: Vector3 = (secs[1] as Array)[0] - first[0]
			var d1: Vector3 = last[0] - (secs[secs.size() - 2] as Array)[0]
			var cap := Palette.ROCK_DARK if rock else (Palette.MARBLE_GREY if berm else Palette.KERB_RED)
			if balus:
				cap = Palette.CONCRETE
			_parapet_quad(st, first[0], first[1], first[3], first[2],
				cap, -d0.normalized())
			_parapet_quad(st, last[0], last[1], last[3], last[2],
				cap, d1.normalized())
	if emitted_skin:
		st_skin.generate_normals()
		_add_mesh_with_collision(st_skin.commit(), Color.WHITE, null, 1.0, 0.5,
			BaseMaterial3D.CULL_DISABLED, null, null, false, null, "ParapetBalustrada")
	if not emitted:
		return
	st_main.generate_normals()
	var mesh := st_main.commit()
	_add_mesh_with_collision(mesh, Color.WHITE, null, 1.0, 0.5,
		BaseMaterial3D.CULL_DISABLED, null, null, true,
		Palette.world_material(), "Parapet")


## Distanta pe tur a punctului `i` pentru un interval de parapet: cu trecere peste linia de start,
## punctele de dupa linie (frac <= `f_end`) primesc + lungimea turului, ca sa creasca monoton.
func _parapet_dist(i: int, wraps: bool, f_end: float, total_len: float) -> float:
	var d := float(_dists[i])
	if wraps and d / total_len <= f_end:
		d += total_len
	return d


## Un cvadrilater pe atlasul de paleta, cu fata spre `hint` (infasurarea se
## alege singura, ca sa nu depinda de ordinea colturilor).
func _parapet_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, slot: int, hint: Vector3) -> void:
	var n := (b - a).cross(c - a)
	var quad: Array[Vector3] = [a, b, c, d]
	if n.dot(hint) < 0.0:
		quad = [d, c, b, a]
	var uv := Palette.uv(slot)
	for tri: Array in [[0, 1, 2], [0, 2, 3]]:
		for k: int in tri:
			st.set_uv(uv)
			st.set_color(Color.WHITE)
			st.add_vertex(quad[k])


## Stalpii rari de pe portiunile RAIL_POSTS.
##
## FARA COLIZIUNE, deliberat: un stalp de 11 cm care opreste o masina de tona
## ar fi mai mincinos decat gardul pe care tocmai l-am scos, iar unul care o
## deviaza imprevizibil pe buza prapastiei ar fi frustrare, nu tensiune. Rolul
## lor e sa spuna „aici e marginea" cu o secunda inainte, atat.
##
## Un singur mesh pentru toti (nu un nod per stalp): pe traversare ies cateva
## zeci, iar fiecare cu materialul lui ar fi cateva zeci de draw call-uri
## pentru niste betisoare — exact clasa de risipa pe care o numara
## tools/probe_decor.gd.
func _build_rail_posts(spots: Array[Vector3]) -> void:
	if spots.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := Vector3.INF
	var placed := 0
	for p in spots:
		if last != Vector3.INF and p.distance_to(last) < RAIL_POST_SPACING:
			continue
		last = p
		placed += 1
		# Prisma hexagonala: 12 triunghiuri pe stalp. Un CylinderMesh la
		# rezolutia implicita ar fi adus 64 de segmente pentru un obiect de
		# 11 cm — lectia primitivelor din CLAUDE.md.
		var base := p - Vector3.UP * 0.15 # infipt, nu asezat
		var top := base + Vector3.UP * RAIL_POST_HEIGHT
		for k in 6:
			var a0 := TAU * float(k) / 6.0
			var a1 := TAU * float(k + 1) / 6.0
			var o0 := Vector3(cos(a0), 0.0, sin(a0)) * RAIL_POST_RADIUS
			var o1 := Vector3(cos(a1), 0.0, sin(a1)) * RAIL_POST_RADIUS
			st.add_vertex(base + o0); st.add_vertex(top + o0)
			st.add_vertex(base + o1)
			st.add_vertex(top + o0); st.add_vertex(top + o1)
			st.add_vertex(base + o1)
	if placed == 0:
		return
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = _flat_material(
		Palette.color(Palette.WOOD_WEATHERED), null, 1.0, 0.35)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mesh)


const RampVisual := preload("res://scenes/tracks/ramp_visual.gd")

## Stilul vizual al rampelor de saritura, din tema (`ramp_style`, issue #610):
## `body` = clasa triplanara a corpului, `lip` = clasa benzii de buza (in
## contrast cu corpul, ca rampa sa se citeasca de departe; "" = fara banda),
## `planks` = rosturi de scanduri pe suprafata de rulare. Doar clase care exista
## deja pe pista (garda numara materialele): rampa nu aduce niciodata o textura
## proprie. Tema fara cheie cade pe roca ei, sau pe `rock`.
func _ramp_style() -> Dictionary:
	var raw: Dictionary = theme_flag("ramp_style", {}) as Dictionary
	var body := String(raw.get("body", ""))
	if body == "":
		body = String(theme_flag("rock_class", ""))
	if body == "" or not Palette.CLASS_TRIPLANAR_SCALE.has(body):
		body = "rock"
	var lip := String(raw.get("lip", ""))
	if lip != "" and not Palette.CLASS_TRIPLANAR_SCALE.has(lip):
		lip = ""
	return {"body": body, "lip": lip, "planks": bool(raw.get("planks", false))}


## Piciorul unui varf de rampa: acelasi (x, z), cota sub drumul din jur.
func _ramp_foot(p: Vector3, hint: int) -> Vector3:
	return Vector3(p.x, RampVisual.floor_y(baked, hint, p), p.z)


## Pune vizualul rampei (corp + banda) si corpul fizic cu mesh-ul de coliziune
## dat. `wood` = puntea de lemn din Kyoto: corpul ia materialul de punte (cu
## UV), nu clasa temei, si nu mai are banda.
func _ramp_emit(rv: RefCounted, col_mesh: ArrayMesh, body_name: String,
		wood: bool = false) -> void:
	var style := _ramp_style()
	rv.body.generate_normals()
	var body_mesh: ArrayMesh = RampVisual.commit(rv.body)
	if body_mesh != null:
		var inst := MeshInstance3D.new()
		inst.name = body_name + "Vis"
		inst.mesh = body_mesh
		inst.material_override = _wood_deck_material() if wood \
			else Palette.triplanar_class_material(String(style["body"]))
		add_child(inst)
	if not wood and String(style["lip"]) != "":
		rv.cap.generate_normals()
		var cap_mesh: ArrayMesh = RampVisual.commit(rv.cap)
		if cap_mesh != null:
			var cap_inst := MeshInstance3D.new()
			cap_inst.name = body_name + "Lip"
			cap_inst.mesh = cap_mesh
			cap_inst.material_override = Palette.triplanar_class_material(String(style["lip"]))
			cap_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(cap_inst)
	# Doar fizica: corpul poarta numele pe care il cunosc garzile (ProbeLaneClear).
	_add_mesh_with_collision(col_mesh, Color.WHITE, null, 1.0, 0.5,
		BaseMaterial3D.CULL_DISABLED, null, null, false, null, body_name)


## Rampa pe jumatatea exterioara a soselei: alegi intre linia sigura si
## saritura (airtime).
##
## Coliziunea e prisma de 6 triunghiuri de dintotdeauna (profilul de rulare,
## deci airtime-ul, nu se atinge). Vizualul (issue #610) e un volum INCHIS in
## stilul temei (`ramp_style`): corpul in clasa ei de material, fustele
## coborate sub drum, banda de buza in contrast. Vezi RampVisual.
func _build_ramp(frac: float) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var c := baked[idx]
	var dir := (baked[(idx + 1) % n] - baked[idx]).normalized()
	var side := _side_at(idx)
	var half_l := 7.0
	var hw := width_at(frac)
	var half_w := hw * 0.5
	var height := 2.6
	var center := c + side * hw * 0.5
	var fl := center - dir * half_l - side * half_w
	var fr := center - dir * half_l + side * half_w
	var bl := center + dir * half_l - side * half_w + Vector3.UP * height
	var br := center + dir * half_l + side * half_w + Vector3.UP * height
	var bl_low := bl - Vector3.UP * height
	var br_low := br - Vector3.UP * height
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.add_vertex(fl); st.add_vertex(fr); st.add_vertex(bl)
	st.add_vertex(fr); st.add_vertex(br); st.add_vertex(bl)
	st.add_vertex(bl); st.add_vertex(br); st.add_vertex(bl_low)
	st.add_vertex(br); st.add_vertex(br_low); st.add_vertex(bl_low)
	st.add_vertex(fl); st.add_vertex(bl); st.add_vertex(bl_low)
	st.add_vertex(fr); st.add_vertex(br_low); st.add_vertex(br)
	st.generate_normals()
	var col_mesh := st.commit()

	# --- vizual: volum inchis ---
	var style := _ramp_style()
	var rv := RampVisual.new()
	var white := Color.WHITE
	var dk := RampVisual.shade(RampVisual.AO)
	var fl_b := _ramp_foot(fl, idx)
	var fr_b := _ramp_foot(fr, idx)
	var bl_b := _ramp_foot(bl, idx)
	var br_b := _ramp_foot(br, idx)
	# Suprafata de rulare, cu rosturi de scanduri unde stilul le cere.
	var segs := 7 if bool(style["planks"]) else 1
	for k in segs:
		var t0 := float(k) / float(segs)
		var t1 := float(k + 1) / float(segs)
		var c0 := dk if segs > 1 else white
		rv.quad(rv.body, Vector3.UP, fl.lerp(bl, t0), fr.lerp(br, t0),
			fr.lerp(br, t1), fl.lerp(bl, t1), c0, c0, white, white)
	rv.quad(rv.body, -side, fl, bl, bl_b, fl_b, white, white, dk, dk)
	rv.quad(rv.body, side, fr, br, br_b, fr_b, white, white, dk, dk)
	rv.quad(rv.body, dir, bl, br, br_b, bl_b, white, white, dk, dk)
	rv.quad(rv.body, -dir, fl, fr, fr_b, fl_b, white, white, dk, dk)
	# Banda de buza: ultimii metri de pe rampa + marginea de sus a peretelui.
	var tb := 1.0 - RampVisual.CAP_RUN / (2.0 * half_l)
	var lift := Vector3.UP * RampVisual.CAP_LIFT
	rv.stripes(rv.cap, Vector3.UP, fl.lerp(bl, tb) + lift, fr.lerp(br, tb) + lift,
		bl + lift, br + lift)
	var fwd := dir * RampVisual.CAP_LIFT
	var drop := Vector3.UP * 0.4
	rv.quad(rv.cap, dir, bl + fwd, br + fwd, br - drop + fwd, bl - drop + fwd)
	_ramp_emit(rv, col_mesh, "Ramp")


## TOROS (Baikal): creasta de gheata impinsa de vant peste culoar — un
## kicker natural, mic. Prisma asimetrica pe TOATA latimea benzii (+1 m de
## fiecare parte): urcare lina pe HUMMOCK_RUN metri pana la HUMMOCK_RISE, apoi
## cadere scurta. La 30 m/s decolezi ~0.8 s; la 20 abia saltezi — deci
## rasplateste viteza fara sa opreasca pe nimeni. Textura de clasa `snow`
## (zapada suflata pe creasta), ca sa se citeasca de departe pe turcoaz.
## 0.75 pe 5.5 m (~8 grade), NU 0.9 pe 4.5 (~11): cu panta mai abrupta,
## masurat cu ProbeRace, autobuzul si pompierii (grele, inalte) faceau 2
## repuneri fiecare si 20% din timp in afara culoarului — decolau, aterizau
## strimb pe gheata si se invarteau. La 8 grade: 0 repuneri, 0% offroad.
const HUMMOCK_RUN: float = 5.5
const HUMMOCK_RISE: float = 0.75
const HUMMOCK_DROP: float = 1.6

func _build_hummock(frac: float) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var c := baked[idx]
	var dir := _smooth_dir(idx, 6.0)
	var side := dir.cross(Vector3.UP).normalized()
	var hw := width_at(frac) + 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foot := c - dir * HUMMOCK_RUN
	var crest := c + Vector3.UP * HUMMOCK_RISE
	var back := c + dir * HUMMOCK_DROP
	var l := -side * hw
	var r := side * hw
	# panta de urcare
	st.add_vertex(foot + l); st.add_vertex(foot + r); st.add_vertex(crest + l)
	st.add_vertex(foot + r); st.add_vertex(crest + r); st.add_vertex(crest + l)
	# caderea
	st.add_vertex(crest + l); st.add_vertex(crest + r); st.add_vertex(back + l)
	st.add_vertex(crest + r); st.add_vertex(back + r); st.add_vertex(back + l)
	# capetele (triunghiuri laterale), ca sa nu se vada prin creasta
	st.add_vertex(foot + l); st.add_vertex(crest + l); st.add_vertex(back + l)
	st.add_vertex(foot + r); st.add_vertex(back + r); st.add_vertex(crest + r)
	st.generate_normals()
	var mesh := st.commit()
	var inst := MeshInstance3D.new()
	inst.name = "Hummock"
	inst.mesh = mesh
	# Clasa SNOW, nu ice: creasta e din placi sparte cu zapada suflata peste
	# ele, si mai ales trebuie sa se citeasca de departe pe turcoaz — cu aceeasi
	# textura ca banda se pierdea (masurat pe snapshot la 0.238).
	inst.material_override = Palette.triplanar_class_material("snow")
	add_child(inst)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tri := mesh.create_trimesh_shape() as ConcavePolygonShape3D
	tri.backface_collision = true
	shape.shape = tri
	body.add_child(shape)
	add_child(body)


func _hummock_fracs() -> Array[float]:
	return []


## `spec` suprascrie ce s-ar fi ales pentru fractia asta: e infatisarea ceruta
## de un [HazardMarker] tras in viewport (vezi HazardMarker.model_spec()).
## Gol — cazul pistelor scrise in cod — inseamna "cauta in `_hazard_kinds()`",
## adica exact comportamentul de dinainte.
func _build_hazard(frac: float, spec: Dictionary = {}) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p := baked[idx]
	var dir := (baked[(idx + 1) % n] - p).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var hw := width_at(frac)
	# Hazard tematic: in desert, un bolovan desprins din faleza se rostogoleste
	# peste sosea; in rest, excavatorul coboara bratul peste o banda.
	#
	# Pana acum era o MINGE DE PLAJA — ramasita din tema abandonata "jucarii in
	# lada de nisip", intr-un canion de desert.
	# Suprascrierea PER FRACTIE bate steagul de tema.
	#
	# Cat timp o pista avea un singur fel de obstacol mobil, un model pe toata
	# tema era destul. Alpii au patru, si fiecare vine din alta parte a lumii:
	# car cu fan pe ulita satului, sanie cu busteni pe urcarea prin padure,
	# vaca spre pasune, tractor pe returul din vale. Cu un singur steag ar fi
	# fost aceeasi sanie de patru ori, ceea ce ar fi contrazis chiar regula pe
	# care o aplica testoasa din track08: hazardul apartine LOCULUI in care
	# sta, nu tabelului de teme.
	#
	# Potrivirea se face pe DISTANTA, nu pe egalitate de chei.
	#
	# Prima versiune folosea `_hazard_kinds().get(snappedf(frac, 0.001))` si
	# pierdea tacut ultimul hazard: `snappedf(0.938, 0.001)` NU e bit-identic
	# cu literalul `0.938` scris in dictionar, iar Dictionary compara float-uri
	# exact. Trei din patru se potriveau din noroc, al patrulea cadea pe
	# modelul temei — adica bug-ul arata ca "am uitat sa declar unul".
	# O toleranta face intentia explicita si scoate norocul din ecuatie.
	#
	# Un nod care si-a declarat modelul sare peste cautare: el A SPUS deja ce
	# vrea, iar fractia lui e derivata din pozitie, deci n-ar avea cum sa se
	# potriveasca cu o cheie scrisa de mana in dictionar.
	var kind := {}
	if not spec.is_empty():
		kind = spec
	else:
		for key in _hazard_kinds():
			if absf(float(key) - frac) < 0.0005:
				kind = _hazard_kinds()[key]
				break
	var hazard_model: String = String(kind.get("model",
		theme_flag("hazard_model", "")))
	if not hazard_model.is_empty() and ResourceLoader.exists(hazard_model):
		var ball := SlidingHazard.new()
		ball.model_scene = load(hazard_model)
		ball.model_node = String(kind.get("model_node", ""))
		# 0.52 vine din bolovanul de 5 m diametru -> 2.6 m in joc. O barca de
		# 5 m lungime insa TREBUIE sa ramana de 5 m: la 0.52 ar fi fost o
		# jucarie de 2.6 m tarata peste sosea. De-aia e steag de tema.
		ball.model_scale = float(kind.get("scale",
			theme_flag("hazard_scale", 0.52)))
		# CLASA DE TEXTURA vine de la tema DOAR pentru bolovanul implicit al
		# temei. Un nod care si-a declarat singur `model` a cerut un obiect
		# anume, nu piatra temei: pe Serengeti `hazard_class: "granite"` se
		# aplica triplanar peste elefant si ii STERGE atlasul, deci si remap-ul
		# de sloturi (masurat pe G_r3_pre_hero.png: corp lum 0.769 sat 0.34,
		# crem de gresie, mai LUMINOS decat drumul 0.512 — pare un bolovan de
		# nisip, nu un animal). Doua runde s-au dus pe remap-ul de sloturi,
		# care era corect (805 verts pe 11), fiindca defectul era mai jos:
		# clasa triplanara nici nu ajunge sa citeasca UV-urile.
		var declared_model: bool = not String(kind.get("model", "")).is_empty()
		ball.model_tri_class = String(kind.get("tri_class",
			"" if declared_model else theme_flag("hazard_class", "")))
		ball.model_classes = (kind.get("classes", {}) if declared_model
			else theme_flag("hazard_classes", {}))
		# Doar intentia "se rostogoleste"; raza reala o ia din model. Cu
		# `hazard_roll: false` obiectul doar ALUNECA — o barca targita peste
		# causeway nu se da peste cap.
		var rolls := bool(kind.get("roll", theme_flag("hazard_roll", true)))
		ball.roll_radius = 1.0 if rolls else 0.0
		# Noi ii cerem maturarea maxima; el isi taie cursa cat sa nu iasa din
		# sosea pe latimea ASTA de drum (vezi SlidingHazard._clamp_travel).
		# Latimea e cea de la fractia LUI: un hazard dimensionat pe latimea
		# medie ar iesi prin perete exact pe portiunile stramte.
		ball.road_half_width = hw
		ball.phase = fposmod(frac * 3.7, 1.0) # doua obstacole nu bat la unison
		# Un nod poate cere faza explicit (`sweep_phase` pe HazardMarker).
		if kind.has("sweep_phase"):
			ball.phase = float(kind["sweep_phase"])
		# Pendulare (implicit) sau traversare cu sens — vezi SlidingHazard.Motion.
		# Se pune INAINTE de `travel`: la traversare, capatul cursei e locul de
		# PARCARE si trebuie sa cada dincolo de asfalt, deci `_clamp_travel` are
		# nevoie sa stie modul ca sa nu taie cursa la marginea drumului.
		ball.motion = int(kind.get("motion",
			theme_flag("hazard_motion", 0))) as SlidingHazard.Motion
		# Plafonul de viteza al maturarii, cand nodul l-a declarat (elefantul
		# din Serengeti merge la 2 m/s, nu la 12 ca bolovanul). Fara cheie
		# ramane implicitul clasei, deci nimic de pe alte piste nu se misca.
		ball.max_sweep_speed = float(kind.get("sweep_speed",
			theme_flag("hazard_sweep_speed", SlidingHazard.MAX_SWEEP_SPEED_DEFAULT)))
		# Cota din sol, nu din linia asfaltului (vacile de pe coama Serengeti,
		# #503). Doar la cerere — vezi SlidingHazard.follow_ground.
		ball.follow_ground = bool(kind.get("follow_ground", false))
		ball.ai_yields = bool(kind.get("ai_yields", false))
		# Sunet de contact propriu (HazardMarker.contact_sfx); fara cheie ramane
		# implicitul clasei.
		if kind.has("contact_sfx"):
			ball.contact_sfx = StringName(kind["contact_sfx"])
		# Cu ce se uita obiectul spre directia in care matura. Fara steag ramane
		# pe axele LUMII, ceea ce e o nepasare acceptabila la o barca targ ita
		# (n-are un "inainte" al ei) si vizibil gresit la un animal: o testoasa
		# care traverseaza mergand cu umarul inainte nu traverseaza, pluteste.
		#
		# Rotatia se pune INAINTE de add_child. `SlidingHazard` e un
		# AnimatableBody3D cu sync_to_physics, deci dupa intrarea in arbore
		# transformul il tine serverul de fizica — iar pozitia se rescrie oricum
		# la fiecare pas, dar BAZA nu, deci o rotatie pusa dupa se pierde tacut.
		#
		# La TRAVERSARE e implicit pornit: un vehicul care asteapta pe
		# acostament si intra pe drum are prin definitie un sens de mers, iar
		# unul care ar traversa cu flancul inainte n-ar arata ca traverseaza.
		# La pendulare ramane stins, ca pana acum — o barca targita dus-intors
		# chiar n-are un "inainte".
		var crossing := ball.motion == SlidingHazard.Motion.TRAVERSARE
		var door := ball.motion == SlidingHazard.Motion.USA
		if bool(kind.get("face_travel",
				theme_flag("hazard_face_travel", crossing or door))):
			ball.rotation = Vector3(0.0, atan2(-side.x, -side.z), 0.0)
			# La TRAVERSARE se si INTOARCE la drumul de intoarcere — un animal
			# care revine cu spatele nu revine, da inapoi. Vezi
			# SlidingHazard.turn_around.
			ball.turn_around = crossing
			# O USA nu se uita incotro merge, se uita in lungul soselei: fata
			# discului trebuie sa fie spre masina care vine, ca sa se citeasca
			# zid, iar rostogolirea (in jurul normalei discului) sa fie a unei
			# roti care traverseaza, nu a unei monede care se da peste cap.
			# Verificatorul a vazut-o cu fata pe axa cursei „ca o aschie
			# inclinata" la mijlocul maturarii. Un sfert de tura: -Z al
			# corpului ajunge pe `dir` (= (side.z, -side.x)), nu pe `side`.
			if door:
				ball.rotation.y += PI * 0.5
		add_child(ball)
		# Pe apa (HazardMarker.on_water, Ha Long #596): cota hazardului e oglinda
		# marii, nu asfaltul — coca sta pe canal, vela matura soseaua.
		var boat_p := p
		if bool(kind.get("on_water", false)):
			boat_p.y = _sampler.mean_road_y() + sea_level_offset
		ball.center = boat_p
		ball.travel = side * hw * 0.9
		ball.global_position = boat_p
	elif ResourceLoader.exists("res://assets/models/vehicles/rusted_digger.glb"):
		_build_excavator(frac)
	else:
		var box := SlidingHazard.new()
		box.road_half_width = hw
		box.phase = fposmod(frac * 3.7, 1.0)
		add_child(box)
		box.center = p
		box.travel = side * hw * 0.9
		box.global_position = p

## ------------------------------------------------------------------ TUNELURI
##
## Un tunel e un TUB construit in cod pe intervalul declarat de un
## [TunnelSignalHazard] (Fiordland, Homer): incepe la originea nodului
## proiectata pe axa (linia de oprire — acelasi `closest_index_global` pe care
## il foloseste si curba autocarului) si tine `tunnel_length` metri de drum
## real, masurati pe distanta acumulata intre punctele coapte, exact ca
## `TunnelSignalHazard._rebuild_bus_curve`. Latimea libera e
## 2 x `tunnel_half_width`, tavanul la `tunnel_ceiling` peste asfalt.
##
## [b]De ce in Track si nu in hazard.[/b] Acelasi tipar ca [TerrainPeak] /
## [TrackChannel] / [HazardMarker]: nodul e o DECLARATIE (unde, cat, ce
## latime), iar geometria o face pista, care stie singura curba, panta,
## latimea soselei si materialele temei. Un al doilea consumator al acelorasi
## numere (autocarul) citeste deja din nod — daca tubul le-ar fi copiat ca
## cifre, prima retusare a lungimii ar fi lasat unul din doi in urma (memoria
## `hazard-dezaliniat-contamineaza-verdictul`).
##
## [b]De ce tubul e si MUNTELE de deasupra, nu terenul.[/b] Terenul e un camp
## de inaltimi cu o singura cota pe celula: nu poate fi in acelasi timp SUB
## sosea (unde il vrea samplerul, cu banda de protectie a asfaltului) si PESTE
## ea. Iar `ProbeBuried` — pe buna dreptate — citeste orice panza de teren
## deasupra axei drept „carosabil ingropat" (testul de interior e paritatea
## unei raze in +Y: o singura fata deasupra = inauntru). Asa ca masivul
## declarat ([TerrainPeak] MasivTunel) ramane transeea cu peretii care urca la
## +23 m de la 20 m lateral (masurat cu ProbeTunel), iar tubul isi aduce
## propriul acoperis de stanca: o movila de 40 m latime si +10 m la creasta,
## care se infunda in peretii transeii. Din perspectiva soferului (portalul
## din fata, movila peste el, peretii masivului in stanga si in dreapta)
## asta e un tunel prin munte; de sus e un butoi intr-un sant, si de sus nu
## se joaca.
##
## [b]Invelisul e INCHIS[/b] (tavan cu doua fete: dedesubt si creasta movilei,
## capace la portaluri, capetele impinse cu `TUNNEL_CAP_PUSH_M` dincolo de
## primul/ultimul punct copt). Nu e cosmetica: garda `ProbeBuried` judeca si
## corpul `TunnelBore` cu acelasi test de paritate ca terenul — un tavan cu
## o singura fata ar fi „inauntru" si tubul ar iesi ingropat la 6,5 m. Cu
## doua fete raza numara par, iar inaltimea libera se citeste din fata de JOS.
##
## Materiale: peretii, tavanul si movila pe clasa triplanara EXISTENTA
## `wet_gneiss` (aceeasi dala ca `alpine_granite`, doar tentata rece/inchisa —
## `Palette.CLASS_TINT["wet_gneiss"] = (0.40, 0.40, 0.42)`); portalurile pe
## CONCRETE, ca parapetul de tablier. Doua materiale, amandoua deja in
## bugetul de clasa.
##
## [b]De ce nu `alpine_granite` direct (cum era pana la fixul movilei bej,
## sep 2026).[/b] `alpine_granite` n-are CLASS_TINT: randeaza dala BRUTA, calda
## (corecta pe Alpi, in soare, langa zapada). Fara tentare, movila tunelului
## Homer iesea bej cu aspect de zidarie in loc de granit gol — pe o pista unde
## TOATE celelalte stanci (`stirling_ledge.Wall`, `torrent_chute.Rock`,
## `chasm_rock.Rock_001` prin `WorldProp.CLASSES_BY_THEME["fiordland"]`) sunt
## deja pe `wet_gneiss`. Aceeasi dala, acelasi cost de material (0 in plus),
## doar clasa corecta pentru tema.

## Cat trece capacul portalului dincolo de primul / ultimul punct copt al
## intervalului (m). Punctele coapte sunt exact statiile la care ProbeBuried
## si ProbeTunel intreaba „ce e deasupra axei?" — o raza in +Y coplanara cu
## capacul ar numara 0, 1 sau 2 fete dupa cum cade virgula. Impins cu 30 cm,
## punctul e limpede inauntru.
const TUNNEL_CAP_PUSH_M: float = 0.3
## Cat coboara piciorul peretelui sub cota asfaltului (m): umarul si racordul
## teren-asfalt au grosime, iar un perete care porneste fix de la asfalt ar
## lasa o fanta la baza.
const TUNNEL_FOOT_DROP_M: float = 0.5
## Cat iese rama de beton a portalului in afara capacului, pe axa (m).
const TUNNEL_FRAME_DEPTH_M: float = 1.2
## Grosimea ramei de beton, lateral si sus (m). Sta IN AFARA golului: gura
## ramane exact 2 x tunnel_half_width pe 1 x tunnel_ceiling.
const TUNNEL_FRAME_THICK_M: float = 0.8
## Aripile portalului (galeria de avalansa din brief §2 E): doi pereti de
## beton care pleaca din PERETELE INTERIOR al tubului (lateral = semilatime,
## in planul din fata al ramei) si se deschid spre exterior, ca o palnie. NU
## sunt decor: fara ele capacul e un zid plan de 40 m pus de-a curmezisul
## unei sosele care abia se ingusteaza de la 13 la 9 m (rampa de latime de
## 30 m curge INAUNTRUL tunelului), si ProbeRace a masurat 8 ejectari-perete
## in 8 curse fix la frac 0.610, toate la intrarea de est, cu Taxiul pe banda
## dreapta la 33-42 m/s in capac (linia de baza: 2, amandoua pe autocar).
## Prima varianta pleca din muchia EXTERIOARA a ramei (semilatime + 0,8) si
## n-a schimbat nimic: Taxiul intra cu `pre_impact_lat` 3,9-4,2 m, adica
## marginea caroseriei la ~5,2 m, fix pe fata plana a inelului ramei
## (4,5-5,3) — 8 ejectari din 10 curse, toate `atinge:TunnelPortal`.
## Pornita din peretele interior, aripa continua peretele tubului si
## acopera fata inelului. La ~14 grade lovitura frontala devine razanta
## (componenta normala ~10 m/s la 40 m/s, sub pragul de 26 al ejectarii).
const TUNNEL_WING_LEN_M: float = 14.0
const TUNNEL_WING_SPREAD_M: float = 3.5
## Inaltimea aripilor (m). Cat un parapet inalt, nu cat tunelul: la 7,3 m
## (prima varianta) captura --driver de la frac 0.606 arata un culoar alb care
## ascundea si movila, si masivul. Masina are ~1,5 m; 2,5 m o conduce la fel.
const TUNNEL_WING_HEIGHT_M: float = 2.5
## Tenta de vertex a betonului: slotul CONCRETE plin, in soare, iesea alb ars
## in captura; 0,72 il tine in familia pietrei ude.
const TUNNEL_TINT_CONCRETE: float = 0.72
## Profilul movilei de stanca de deasupra tubului, ca (lateral, inaltime)
## fata de axa si de cota asfaltului, DOAR jumatatea stanga — dreapta e
## oglinda. Lateralul e RELATIV la semilatimea tubului (se aduna), inaltimea
## e relativa la tavan (se aduna), ca aceeasi movila sa imbrace orice tub.
## Baza la -0.6 se infige putin sub terenul transeii (-0.3), ca sa nu ramana
## fanta de lumina la picior.
const TUNNEL_MOUND_PROFILE: Array[Vector2] = [
	Vector2(15.5, -7.1),   # baza, 20 m lateral pentru hw 4.5, la -0.6 sub asfalt
	Vector2(9.0, -2.5),    # flancul de jos
	Vector2(3.5, 2.5),     # umarul de sus
]
## Creasta movilei, in lateral ABSOLUT (m fata de axa) si inaltime relativa la
## tavan. ASIMETRICA dinadins, si la fel e si impartirea tavanului
## (`TUNNEL_CEILING_SPLIT`): sondele (ProbeBuried, ProbeTunel) trag raze in +Y
## exact din punctele coapte ale axei, iar o raza care nimereste un vertex
## sau diagonala unui patrulater e numarata de Jolt o data, de doua ori sau
## deloc, dupa cum cade virgula — masurat: 3 puncte „ingropate" la +9,6 m cu
## creasta pe axa. Sectiunile tubului stau la MIJLOCUL dintre puncte coapte,
## deci diagonala fiecarui patrulater trece prin centrul lateral al
## segmentului exact in dreptul punctului copt; niciun segment nu are voie sa
## fie centrat pe 0 si niciun vertex nu sta pe 0.
const TUNNEL_MOUND_CREST: Array[Vector2] = [Vector2(-1.5, 3.5), Vector2(2.5, 3.5)]
## Unde se rupe tavanul in doua segmente (fractie din semilatime, pe stanga).
const TUNNEL_CEILING_SPLIT: float = -1.0 / 3.0
## Culorile de vertex (AO copt, memoria `surfacetool-clamp-vertex-color`:
## doar intuneca): interiorul e mai inchis spre tavan, movila ramane deschisa.
const TUNNEL_TINT_WALL_FOOT: float = 0.62
const TUNNEL_TINT_CEILING: float = 0.34
const TUNNEL_TINT_MOUND: float = 0.92
const TUNNEL_TINT_CAP: float = 0.70


## Tunelurile declarate in COD de o pista (frac_start, lungime_m, semilatime,
## tavan). Implicit niciunul; pistele din scena declara prin nod.
func _tunnel_specs() -> Array[Vector4]:
	return []


## Coada zonei de camera dupa gura de iesire, per tunel (cheie = fractia liniei de
## oprire). Plina doar pentru tunelurile cu `camera_tail_m` > 0.
var _tunnel_camera_tail: Dictionary = {}

## Clasa triplanara a tubului, per tunel (cheie = fractia liniei de oprire, ca la coada de
## camera). Goala = `wet_gneiss` pe toate (Fiordland, Transfagarasan: bit-identic). Plina doar
## pentru tunelurile care cer alta clasa (`TunnelSignalHazard.tube_class`, Carrara: marmura).
var _tunnel_tube_class: Dictionary = {}

## Clasa triplanara a ramei si a aripilor, per tunel (aceeasi cheie). Goala = beton pe toate
## (bit-identic). Plina doar pentru `TunnelSignalHazard.frame_class` nevid (Carrara: marmura).
var _tunnel_frame_class: Dictionary = {}

## Inaltimea capatului departat al aripilor, per tunel (aceeasi cheie). Goala = TUNNEL_WING_HEIGHT_M
## pe toata lungimea (bit-identic). Plina doar pentru `TunnelSignalHazard.wing_end_height_m` >= 0.
var _tunnel_wing_end_h: Dictionary = {}

## Sala din tub, per tunel (aceeasi cheie): Vector3(de_la_m, pana_la_m, tavan). Goala = profil
## constant pe tot tubul (bit-identic). Plina doar pentru `TunnelSignalHazard.hall_ceiling` > 0.
var _tunnel_hall: Dictionary = {}

## Putul de lumina din sala, per tunel (aceeasi cheie): Vector4(de_la_m, pana_la_m, lateral_min,
## lateral_max). Gol = tavan intreg (bit-identic). Plin doar pentru `TunnelSignalHazard.shaft_*`.
var _tunnel_shaft: Dictionary = {}

## Tuburile care NU se deseneaza, per tunel (aceeasi cheie): doar corp, vizualul vine dintr-un GLB
## (`TunnelSignalHazard.tube_visible = false`, templul Angkor). Gol = toate desenate (bit-identic).
var _tunnel_hidden: Dictionary = {}


## Tunelurile declarate ca noduri [TunnelSignalHazard], in aceleasi patru
## numere. Cautare recursiva si manuala, ca la varfuri.
func _node_tunnels() -> Array[Vector4]:
	var out: Array[Vector4] = []
	if baked.is_empty():
		return out
	_collect_tunnels(self, out)
	return out


func _collect_tunnels(node: Node, out: Array[Vector4]) -> void:
	for child in node.get_children():
		if child is TunnelSignalHazard:
			var sig := child as TunnelSignalHazard
			var p := to_local(sig.global_position)
			var i := _closest_baked_index(p)
			out.append(Vector4(frac_at(i), sig.tunnel_length,
				sig.tunnel_half_width, sig.tunnel_ceiling))
			if sig.camera_tail_m > 0.0:
				_tunnel_camera_tail[Vector4(frac_at(i), 0.0, 0.0, 0.0).x] = sig.camera_tail_m # cheia trece prin float32, ca spec.x
			if sig.tube_class != "wet_gneiss":
				_tunnel_tube_class[Vector4(frac_at(i), 0.0, 0.0, 0.0).x] = sig.tube_class
			if sig.frame_class != "":
				_tunnel_frame_class[Vector4(frac_at(i), 0.0, 0.0, 0.0).x] = sig.frame_class
			if sig.wing_end_height_m >= 0.0:
				_tunnel_wing_end_h[Vector4(frac_at(i), 0.0, 0.0, 0.0).x] = sig.wing_end_height_m
			if not sig.tube_visible:
				_tunnel_hidden[Vector4(frac_at(i), 0.0, 0.0, 0.0).x] = true
			if sig.hall_ceiling > 0.0 and sig.hall_to_m > sig.hall_from_m:
				_tunnel_hall[Vector4(frac_at(i), 0.0, 0.0, 0.0).x] = Vector3(
					sig.hall_from_m, sig.hall_to_m, sig.hall_ceiling)
				if sig.shaft_to_m > sig.shaft_from_m and sig.shaft_lateral.y > sig.shaft_lateral.x:
					_tunnel_shaft[Vector4(frac_at(i), 0.0, 0.0, 0.0).x] = Vector4(sig.shaft_from_m,
						sig.shaft_to_m, sig.shaft_lateral.x, sig.shaft_lateral.y)
		_collect_tunnels(child, out)


func _build_tunnels() -> void:
	for spec in _tunnel_specs() + _node_tunnels():
		_build_tunnel(spec)


## Un tub: pereti verticali + tavan (interior), movila de stanca (exterior),
## capace si rame de beton la portaluri, zona de camera pe interval.
func _build_tunnel(spec: Vector4) -> void:
	var r := routes[0]
	var n := r.count()
	if n < 3:
		return
	var line_idx: int = r.wrap_index(int(round(spec.x * float(n))))
	var length: float = spec.y
	var hw: float = spec.z
	var ceil_h: float = spec.w
	# Aceeasi plimbare ca `_rebuild_bus_curve`: pe distanta acumulata.
	var idx_west := line_idx
	var acc := 0.0
	while acc < length and idx_west - line_idx < n:
		acc += r.baked[r.wrap_index(idx_west)].distance_to(
			r.baked[r.wrap_index(idx_west + 1)])
		idx_west += 1
	var count := idx_west - line_idx + 1
	if count < 2:
		return

	# Profilele (`inners`, `mounds`, mai jos) sunt in coordonate de sectiune (lateral, inaltime).
	# Tavanul e rupt asimetric si creasta e asimetrica — vezi TUNNEL_MOUND_CREST.

	# Cadrele sectiunilor: capacul de est (impins cu TUNNEL_CAP_PUSH_M in
	# afara primului punct copt), apoi cate o sectiune la MIJLOCUL fiecarui
	# segment copt (vezi TUNNEL_MOUND_CREST pentru de ce nu pe punctele
	# insesi), apoi capacul de vest.
	var centers: Array[Vector3] = []
	var sides: Array[Vector3] = []
	# Semilatimea soselei sub fiecare sectiune (doar pentru sala): mijlocul segmentului copt are
	# latimea capetelor lui, iar capacele pe a punctului de capat.
	var sec_w: Array[float] = []
	var sec_m: Array[float] = []
	var hall: Vector3 = _tunnel_hall.get(spec.x, Vector3.ZERO)
	var walk := 0.0
	var i_east := r.wrap_index(line_idx)
	var i_west := r.wrap_index(idx_west)
	var t_east := (r.baked[r.wrap_index(line_idx + 1)] - r.baked[i_east]).normalized()
	var t_west := (r.baked[i_west] - r.baked[r.wrap_index(idx_west - 1)]).normalized()
	centers.append(r.baked[i_east] - t_east * TUNNEL_CAP_PUSH_M)
	sides.append(r.side_at(i_east))
	sec_w.append(width_at_index(i_east) if hall.z > 0.0 else hw)
	sec_m.append(0.0)
	for k in count - 1:
		var i := r.wrap_index(line_idx + k)
		var j := r.wrap_index(line_idx + k + 1)
		centers.append((r.baked[i] + r.baked[j]) * 0.5)
		sides.append(r.side_at(i))
		var seg := r.baked[i].distance_to(r.baked[j])
		sec_m.append(walk + seg * 0.5)
		walk += seg
		sec_w.append((width_at_index(i) + width_at_index(j)) * 0.5 if hall.z > 0.0 else hw)
	centers.append(r.baked[i_west] + t_west * TUNNEL_CAP_PUSH_M)
	sides.append(r.side_at(r.wrap_index(idx_west - 1)))
	sec_w.append(width_at_index(i_west) if hall.z > 0.0 else hw)
	sec_m.append(walk)
	count = centers.size()

	# Profilul fiecarei sectiuni. Fara sala: acelasi pe tot tubul (bit-identic). Cu sala: pe
	# [hall.x, hall.y] peretii merg pe marginea soselei cand e mai lata decat `hw`, iar tavanul urca
	# proportional cu lărgirea (0 la `hw`, `hall.z` la cea mai lata sectiune). Profilele au acelasi
	# numar de vertecsi oricare ar fi latimea, deci fasiile dintre sectiuni raman patrulatere.
	var sec_hw: Array[float] = []
	var hall_max := hw
	for k in count:
		var w := hw
		if hall.z > 0.0 and sec_m[k] >= hall.x and sec_m[k] <= hall.y:
			w = maxf(hw, sec_w[k])
		sec_hw.append(w)
		hall_max = maxf(hall_max, w)
	# Putul de lumina: doar intr-o sala (gaura se taie pe sectiunile late). Fara put, profilele raman
	# cele de dinainte (bit-identic, ProbeTunelHash).
	var shaft: Vector4 = _tunnel_shaft.get(spec.x, Vector4.ZERO) if hall_max > hw + 0.01 else Vector4.ZERO
	var has_shaft := shaft.y > shaft.x
	var sec_ceil: Array[float] = []
	var inners: Array = []
	var mounds: Array = []
	for k in count:
		var c := ceil_h
		if hall_max > hw + 0.01:
			c = lerpf(ceil_h, maxf(ceil_h, hall.z), clampf((sec_hw[k] - hw) / (hall_max - hw), 0.0, 1.0))
		sec_ceil.append(c)
		if has_shaft:
			# Marginile putului se scaleaza cu latimea sectiunii, ca ordinea vertecsilor sa ramana
			# aceeasi pe toata lungimea (fasiile raman patrulatere); pe sectiunile cele mai late, unde
			# se taie gaura, sunt exact `shaft_lateral`.
			var f := sec_hw[k] / hall_max
			inners.append(_tun_inner_profile_shaft(sec_hw[k], c, shaft.z * f, shaft.w * f))
			mounds.append(_tun_mound_profile_shaft(sec_hw[k], c, ceil_h, shaft.z * f, shaft.w * f))
		else:
			inners.append(_tun_inner_profile(sec_hw[k], c))
			mounds.append(_tun_mound_profile(sec_hw[k], c, ceil_h))

	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	var concrete := SurfaceTool.new()
	concrete.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cm := Color(TUNNEL_TINT_MOUND, TUNNEL_TINT_MOUND, TUNNEL_TINT_MOUND)
	var shaft_k0 := -1
	var shaft_k1 := -1
	for k in count - 1:
		var in_a: Array[Vector2] = inners[k]
		var in_b: Array[Vector2] = inners[k + 1]
		var mo_a: Array[Vector2] = mounds[k]
		var mo_b: Array[Vector2] = mounds[k + 1]
		var mid_m := (sec_m[k] + sec_m[k + 1]) * 0.5
		var hole := has_shaft and mid_m >= shaft.x and mid_m <= shaft.y
		if hole:
			if shaft_k0 < 0:
				shaft_k0 = k
			shaft_k1 = k
			_tun_shaft_walls(rock, centers, sides, k, in_a, in_b, mo_a, mo_b)
		# Interiorul: fasii intre profilele consecutive, normale spre axa.
		for e in in_a.size() - 1:
			if hole and e == SHAFT_INNER_EDGE:
				continue
			var a0 := _tun_pt(centers[k], sides[k], in_a[e])
			var a1 := _tun_pt(centers[k], sides[k], in_a[e + 1])
			var b0 := _tun_pt(centers[k + 1], sides[k + 1], in_b[e])
			var b1 := _tun_pt(centers[k + 1], sides[k + 1], in_b[e + 1])
			var axis_a := centers[k] + Vector3.UP * sec_ceil[k] * 0.5
			var ca := _tun_tint(in_a[e], sec_ceil[k])
			var cb := _tun_tint(in_a[e + 1], sec_ceil[k])
			var da := _tun_tint(in_b[e], sec_ceil[k + 1])
			var db := _tun_tint(in_b[e + 1], sec_ceil[k + 1])
			_tun_quad(rock, a0, a1, b1, b0, axis_a - (a0 + a1) * 0.5, ca, cb, db, da)
		# Movila: normale in sus / spre exterior.
		for e in mo_a.size() - 1:
			if hole and e == SHAFT_MOUND_EDGE:
				continue
			var a0 := _tun_pt(centers[k], sides[k], mo_a[e])
			var a1 := _tun_pt(centers[k], sides[k], mo_a[e + 1])
			var b0 := _tun_pt(centers[k + 1], sides[k + 1], mo_b[e])
			var b1 := _tun_pt(centers[k + 1], sides[k + 1], mo_b[e + 1])
			var out_dir := (a0 - centers[k]) + (a1 - centers[k]) + Vector3.UP * 4.0
			_tun_quad(rock, a0, a1, b1, b0, out_dir, cm, cm, cm, cm)

	if shaft_k0 >= 0:
		var k_end := shaft_k1 + 1
		_tun_shaft_end(rock, centers[shaft_k0], sides[shaft_k0], inners[shaft_k0], mounds[shaft_k0],
			centers[shaft_k0 + 1] - centers[shaft_k0])
		_tun_shaft_end(rock, centers[k_end], sides[k_end], inners[k_end], mounds[k_end],
			centers[k_end - 1] - centers[k_end])

	# Capacele: inelul dintre movila si gol, la fiecare capat, normala spre
	# exterior (inapoi la est, inainte la vest). Rama de beton pe acelasi plan.
	for end in 2:
		var k := 0 if end == 0 else count - 1
		var kn := 1 if end == 0 else count - 2
		var outward := (centers[k] - centers[kn]).normalized()
		_tun_cap(rock, centers[k], sides[k], inners[k], mounds[k], outward)
		_tun_frame(concrete, centers[k], sides[k], hw, ceil_h, outward,
			float(_tunnel_wing_end_h.get(spec.x, TUNNEL_WING_HEIGHT_M)))

	rock.generate_normals()
	var drawn := not _tunnel_hidden.has(spec.x)
	_add_mesh_with_collision(rock.commit(), Color.WHITE, null, 0.9, 0.5,
		BaseMaterial3D.CULL_DISABLED, null, null, drawn,
		Palette.triplanar_class_material(String(_tunnel_tube_class.get(spec.x, "wet_gneiss"))),
		"TunnelBore")
	concrete.generate_normals()
	# Rama + aripile: beton (implicit) sau clasa declarata pe nod (`frame_class`, Carrara). Acelasi
	# mesh, aceeasi coliziune, acelasi nume de corp: se schimba doar materialul.
	var frame_cls := String(_tunnel_frame_class.get(spec.x, ""))
	_add_mesh_with_collision(concrete.commit(), Palette.color(Palette.CONCRETE),
		null, 1.0, 0.5, BaseMaterial3D.CULL_DISABLED,
		null, null, drawn,
		Palette.triplanar_class_material(frame_cls) if frame_cls != "" else null,
		"TunnelPortal")
	if shaft_k0 >= 0:
		_tun_shaft_light(centers, sides, shaft_k0, shaft_k1 + 1, shaft, sec_ceil)

	# Zona de camera pe EXACT intervalul tubului (brief §2.0: „tunelul e
	# intuneric, deci camera coboara"; memoria `camera-zone-tavan-per-sala`:
	# tavanul se declara cu cota lui, nu cu implicitul de 15 m). Mod
	# interval-de-fractie, ca sa urmeze curba; cutia ramane simbolica.
	var cz := CameraZone.new()
	cz.name = "TunnelCameraZone"
	cz.size = Vector3(2.0, 2.0, 2.0)
	cz.frac_from = r.frac_at(line_idx)
	cz.frac_to = r.frac_at(r.wrap_index(idx_west))
	var tail_m := float(_tunnel_camera_tail.get(spec.x, 0.0))
	if tail_m > 0.0:
		cz.frac_to = fposmod(cz.frac_to + tail_m / maxf(r.length(), 1.0), 1.0)
	cz.height = 5.5
	cz.ceiling = ceil_h
	cz.darkness = 0.5
	# Capatul opus trebuie sa ramana un dreptunghi de lumina (brief §2 E), nu
	# sa se inece in ceata de caverna: ceata inauntru se opreste dincolo de
	# lungimea tubului.
	cz.cave_fog_end = maxf(length + 60.0, 120.0)
	add_child(cz)
	cz.position = centers[count / 2]


## Profilul interior al tubului (lateral, inaltime): peretii si tavanul rupt asimetric.
func _tun_inner_profile(hw: float, ceil_h: float) -> Array[Vector2]:
	return [
		Vector2(-hw, -TUNNEL_FOOT_DROP_M), Vector2(-hw, ceil_h),
		Vector2(hw * TUNNEL_CEILING_SPLIT, ceil_h),
		Vector2(hw, ceil_h), Vector2(hw, -TUNNEL_FOOT_DROP_M)]


## Profilul movilei (vezi TUNNEL_MOUND_PROFILE). Baza (primul punct al profilului, pe ambele
## parti) sta pe `base_ceil`, nu pe tavanul sectiunii: in sala tavanul urca, dar piciorul movilei
## trebuie sa ramana infipt in transee, nu sa se ridice cu el si sa lase o fanta sub movila.
func _tun_mound_profile(hw: float, ceil_h: float, base_ceil: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in TUNNEL_MOUND_PROFILE.size():
		var q := TUNNEL_MOUND_PROFILE[k]
		out.append(Vector2(-(hw + q.x), (base_ceil if k == 0 else ceil_h) + q.y))
	for q in TUNNEL_MOUND_CREST:
		out.append(Vector2(q.x, ceil_h + q.y))
	for k in range(TUNNEL_MOUND_PROFILE.size() - 1, -1, -1):
		var q := TUNNEL_MOUND_PROFILE[k]
		out.append(Vector2(hw + q.x, (base_ceil if k == 0 else ceil_h) + q.y))
	return out


## Indicii fasiilor taiate de put: in profilul interior cu put, fasia dintre marginile putului
## (`_tun_inner_profile_shaft`, al treilea segment); in movila, fasia de creasta.
const SHAFT_INNER_EDGE: int = 2
const SHAFT_MOUND_EDGE: int = 3
## Raza putului: tenta (soarele temei, palid — „lumina se citeste din valoare, nu din croma",
## `LightShaft.tint`) si intensitatea. Mai mare decat in caverna Cappadociei (0,085): aici peretii
## din spate sunt marmura in plina lumina, iar aditivul trebuie sa se ridice peste ei.
const SHAFT_TINT: Color = Color(1.0, 0.88, 0.70)
## Raza se vede de departe si se topeste doar cand camera trece prin ea (`LightShaft.fade_m`).
const SHAFT_FADE_M: Vector2 = Vector2(1.5, 5.0)
const SHAFT_STRENGTH: float = 0.22


## Ca `_tun_inner_profile`, dar tavanul are cele doua margini ale putului (`a` < `b`) in locul
## rupturii asimetrice. Acelasi numar de vertecsi pe toata lungimea tubului.
func _tun_inner_profile_shaft(hw: float, ceil_h: float, a: float, b: float) -> Array[Vector2]:
	return [
		Vector2(-hw, -TUNNEL_FOOT_DROP_M), Vector2(-hw, ceil_h),
		Vector2(a, ceil_h), Vector2(b, ceil_h),
		Vector2(hw, ceil_h), Vector2(hw, -TUNNEL_FOOT_DROP_M)]


## Ca `_tun_mound_profile`, dar creasta are marginile putului (`a`, `b`), la inaltimea crestei, in
## locul celor doua puncte din TUNNEL_MOUND_CREST: fasia dintre ele e cea care se taie.
func _tun_mound_profile_shaft(hw: float, ceil_h: float, base_ceil: float, a: float,
		b: float) -> Array[Vector2]:
	var crest_y := ceil_h + TUNNEL_MOUND_CREST[0].y
	var out: Array[Vector2] = []
	for k in TUNNEL_MOUND_PROFILE.size():
		var q := TUNNEL_MOUND_PROFILE[k]
		out.append(Vector2(-(hw + q.x), (base_ceil if k == 0 else ceil_h) + q.y))
	out.append(Vector2(a, crest_y))
	out.append(Vector2(b, crest_y))
	for k in range(TUNNEL_MOUND_PROFILE.size() - 1, -1, -1):
		var q := TUNNEL_MOUND_PROFILE[k]
		out.append(Vector2(hw + q.x, (base_ceil if k == 0 else ceil_h) + q.y))
	return out


## Peretii putului pe fasia `k` (intre sectiunile k si k+1): cele doua laturi, de la marginea
## tavanului pana la marginea crestei, cu fata spre gaura. Peretii de capat, pe prima si pe
## ultima sectiune taiata (`_tun_shaft_end`), inchid golul dintre tavan si movila, ca prin put sa
## se vada cer, nu interiorul movilei.
func _tun_shaft_walls(st: SurfaceTool, centers: Array[Vector3], sides: Array[Vector3], k: int,
		in_a: Array[Vector2], in_b: Array[Vector2], mo_a: Array[Vector2],
		mo_b: Array[Vector2]) -> void:
	var col := Color(TUNNEL_TINT_CAP, TUNNEL_TINT_CAP, TUNNEL_TINT_CAP)
	var ie := SHAFT_INNER_EDGE
	var me := SHAFT_MOUND_EDGE
	for side in 2:
		var g0 := _tun_pt(centers[k], sides[k], in_a[ie + side])
		var g1 := _tun_pt(centers[k + 1], sides[k + 1], in_b[ie + side])
		var m0 := _tun_pt(centers[k], sides[k], mo_a[me + side])
		var m1 := _tun_pt(centers[k + 1], sides[k + 1], mo_b[me + side])
		var want := sides[k] * (1.0 if side == 0 else -1.0)
		_tun_quad(st, g0, g1, m1, m0, want, col, col, col, col)


## Peretele de capat al putului pe o sectiune: dreptunghiul dintre marginile tavanului si cele ale
## crestei, cu fata spre `want` (spre interiorul putului).
func _tun_shaft_end(st: SurfaceTool, c: Vector3, s: Vector3, inner: Array[Vector2],
		mound: Array[Vector2], want: Vector3) -> void:
	var col := Color(TUNNEL_TINT_CAP, TUNNEL_TINT_CAP, TUNNEL_TINT_CAP)
	var g0 := _tun_pt(c, s, inner[SHAFT_INNER_EDGE])
	var g1 := _tun_pt(c, s, inner[SHAFT_INNER_EDGE + 1])
	var m0 := _tun_pt(c, s, mound[SHAFT_MOUND_EDGE])
	var m1 := _tun_pt(c, s, mound[SHAFT_MOUND_EDGE + 1])
	_tun_quad(st, g0, g1, m1, m0, want, col, col, col, col)


## Raza care cade prin put ([LightShaft], acelasi material partajat ca in caverna Cappadociei):
## gura in centrul gaurii, la cota tavanului, coloana pana pe asfalt.
func _tun_shaft_light(centers: Array[Vector3], sides: Array[Vector3], k0: int, k1: int,
		shaft: Vector4, sec_ceil: Array[float]) -> void:
	var lat := (shaft.z + shaft.w) * 0.5
	var c0 := centers[k0] + sides[k0] * lat
	var c1 := centers[k1] + sides[k1] * lat
	var top_y := (centers[k0].y + sec_ceil[k0] + centers[k1].y + sec_ceil[k1]) * 0.5
	var half_len := c0.distance_to(c1) * 0.5
	var half_lat := (shaft.w - shaft.z) * 0.5
	var ls := LightShaft.new()
	ls.name = "TunnelShaftLight"
	ls.top_radius = minf(half_len, half_lat)
	ls.bottom_radius = maxf(half_len, half_lat) * 1.3
	ls.length = top_y - (c0.y + c1.y) * 0.5
	ls.tint = SHAFT_TINT
	ls.strength = SHAFT_STRENGTH
	ls.fade_m = SHAFT_FADE_M
	add_child(ls)
	var mid := (c0 + c1) * 0.5
	ls.position = Vector3(mid.x, top_y, mid.z)


func _tun_pt(c: Vector3, s: Vector3, q: Vector2) -> Vector3:
	return c + s * q.x + Vector3.UP * q.y


## Tenta interiorului: piciorul peretelui mai deschis, tavanul cel mai inchis.
func _tun_tint(q: Vector2, ceil_h: float) -> Color:
	var t := clampf((q.y + TUNNEL_FOOT_DROP_M) / (ceil_h + TUNNEL_FOOT_DROP_M), 0.0, 1.0)
	var v := lerpf(TUNNEL_TINT_WALL_FOOT, TUNNEL_TINT_CEILING, t)
	return Color(v, v, v)


## Un patrulater ca doua triunghiuri, cu infasurarea aleasa asa incat FATA
## sa se uite catre `want` (memoria `rotatii-in-builder-semnul`: deriva cu
## dot, nu ghici). Godot deseneaza fetele infasurate in SENSUL ACELOR de
## ceasornic (doc Mesh), deci produsul vectorial (b-a)x(c-a) al unei fete
## vizibile arata DEPARTE de privitor: se pastreaza infasurarea cu
## dot(normala, want) < 0. Prima varianta o luase invers si tubul se vedea
## pe dos — din interior se vedea dosul movilei, peretii lipseau (captura
## --driver la frac 0.65), iar clasa triplanara are cull pe spate.
func _tun_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		want: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_tun_tri(st, a, b, c, want, ca, cb, cc)
	_tun_tri(st, a, c, d, want, ca, cc, cd)


func _tun_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		want: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var nrm := (b - a).cross(c - a)
	if nrm.dot(want) > 0.0:
		var tb := b
		b = c
		c = tb
		var tcb := cb
		cb = cc
		cc = tcb
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


## Capacul unui portal: inelul plan dintre profilul movilei si conturul
## golului, triangulat ca FERMOAR: fiecare punct al movilei primeste drept
## ancora punctul golului cel mai apropiat ca UNGHI in jurul centrului
## sectiunii (unghiul se masoara de la directia „in jos", unde inelul e
## deschis, deci nu exista salt de 360). Ancorele sunt monotone fiindca ambele
## contururi merg in acelasi sens, si atunci intre doua puncte vecine ale
## movilei se pun un triunghi spre ancora si cate unul pentru fiecare pas de
## ancora. Merge pentru orice profil de movila si orice impartire a tavanului.
func _tun_cap(st: SurfaceTool, c: Vector3, s: Vector3, inner: Array[Vector2],
		mound: Array[Vector2], outward: Vector3) -> void:
	var col := Color(TUNNEL_TINT_CAP, TUNNEL_TINT_CAP, TUNNEL_TINT_CAP)
	var vc := 0.0
	for q in inner:
		vc += q.y
	vc /= float(inner.size())
	var ang_g: Array[float] = []
	for q in inner:
		ang_g.append(fposmod(atan2(q.x, -(q.y - vc)), TAU))
	var anchors: Array[int] = []
	var prev := 0
	for q in mound:
		var a := fposmod(atan2(q.x, -(q.y - vc)), TAU)
		var best := prev
		var best_d := INF
		for k in range(prev, inner.size()):
			var d := absf(ang_g[k] - a)
			if d < best_d:
				best_d = d
				best = k
		anchors.append(best)
		prev = best
	var m: Array[Vector3] = []
	for q in mound:
		m.append(_tun_pt(c, s, q))
	var g: Array[Vector3] = []
	for q in inner:
		g.append(_tun_pt(c, s, q))
	for a in anchors[0]:
		_tun_tri(st, m[0], g[a], g[a + 1], outward, col, col, col)
	for j in mound.size() - 1:
		_tun_tri(st, m[j], g[anchors[j]], m[j + 1], outward, col, col, col)
		for a in range(anchors[j], anchors[j + 1]):
			_tun_tri(st, m[j + 1], g[a], g[a + 1], outward, col, col, col)
	for a in range(anchors[anchors.size() - 1], inner.size() - 1):
		_tun_tri(st, m[m.size() - 1], g[a], g[a + 1], outward, col, col, col)


## Rama de beton a portalului: un manson dreptunghiular care continua golul
## `TUNNEL_FRAME_DEPTH_M` in afara capacului, cu peretii grosi de
## `TUNNEL_FRAME_THICK_M` IN AFARA golului (gura ramane cea din contract).
func _tun_frame(st: SurfaceTool, c: Vector3, s: Vector3, hw: float,
		ceil_h: float, outward: Vector3,
		wing_end_h: float = TUNNEL_WING_HEIGHT_M) -> void:
	var th := TUNNEL_FRAME_THICK_M
	var foot := -TUNNEL_FOOT_DROP_M
	var inner_p: Array[Vector2] = [Vector2(-hw, foot), Vector2(-hw, ceil_h),
		Vector2(hw, ceil_h), Vector2(hw, foot)]
	var outer_p: Array[Vector2] = [Vector2(-hw - th, foot),
		Vector2(-hw - th, ceil_h + th), Vector2(hw + th, ceil_h + th),
		Vector2(hw + th, foot)]
	var c2 := c + outward * TUNNEL_FRAME_DEPTH_M
	var col := Color(TUNNEL_TINT_CONCRETE, TUNNEL_TINT_CONCRETE, TUNNEL_TINT_CONCRETE)
	var axis := c + Vector3.UP * ceil_h * 0.5
	for e in 3:
		# Fetele interioare (continuarea golului), normale spre axa.
		var a0 := _tun_pt(c, s, inner_p[e])
		var a1 := _tun_pt(c, s, inner_p[e + 1])
		var b0 := _tun_pt(c2, s, inner_p[e])
		var b1 := _tun_pt(c2, s, inner_p[e + 1])
		_tun_quad(st, a0, a1, b1, b0, axis - (a0 + a1) * 0.5, col, col, col, col)
		# Fetele exterioare, normale in afara.
		var o0 := _tun_pt(c, s, outer_p[e])
		var o1 := _tun_pt(c, s, outer_p[e + 1])
		var p0 := _tun_pt(c2, s, outer_p[e])
		var p1 := _tun_pt(c2, s, outer_p[e + 1])
		_tun_quad(st, o0, o1, p1, p0, (o0 + o1) * 0.5 - axis, col, col, col, col)
		# Fata din fata (inelul), normala spre exterior.
		_tun_quad(st, b0, b1, p1, p0, outward, col, col, col, col)
	# Aripile: din peretele interior, spre exterior si in lateral.
	for sgn: float in [-1.0, 1.0]:
		var top := TUNNEL_WING_HEIGHT_M
		var a_lo := _tun_pt(c2, s, Vector2(sgn * hw, foot))
		var a_hi := _tun_pt(c2, s, Vector2(sgn * hw, top))
		var far := c2 + outward * TUNNEL_WING_LEN_M
		var b_lo := _tun_pt(far, s, Vector2(sgn * (hw + TUNNEL_WING_SPREAD_M), foot))
		# Capatul departat al aripii: implicit la fel de inalt ca radacina (bit-identic); cu
		# `wing_end_h` mai mic muchia de sus coboara spre capat, ca un zid-aripa de tunel real.
		var b_hi := _tun_pt(far, s, Vector2(sgn * (hw + TUNNEL_WING_SPREAD_M), wing_end_h))
		# Fata dinspre drum (cea care conduce masina), normala spre axa.
		_tun_quad(st, a_lo, a_hi, b_hi, b_lo, -s * sgn, col, col, col, col)
		# Fata din spate, grosime 0.5 m, normala in afara.
		var o := s * sgn * 0.5
		_tun_quad(st, a_lo + o, a_hi + o, b_hi + o, b_lo + o, s * sgn, col, col, col, col)
		_tun_quad(st, a_hi, a_hi + o, b_hi + o, b_hi, Vector3.UP, col, col, col, col)
		_tun_quad(st, b_lo, b_hi, b_hi + o, b_lo + o, outward, col, col, col, col)


## Trimite un gimmick plantat ca nod ([HazardMarker]) la constructorul lui.
##
## Nu construieste NIMIC singur, si asta e tot rostul: fiecare tip trece prin
## exact acelasi `_build_*` pe care il apeleaza si pistele scrise in cod, deci
## un obstacol tras in viewport se comporta identic cu unul declarat intr-o
## fractie. Daca aparea aici o a doua cale de constructie, cele doua ar fi
## divergat la prima corectie de mecanica — exact ce evita [TerrainPeak] prin
## faptul ca hraneste `_peak_specs` in loc sa-si construiasca propriul munte.
##
## Infatisarea declarata pe nod (`spec`) ajunge la bariera mobila (model
## complet), la bolovan (model + clasa de material + TRASEUL desenat ca Path3D
## sub nod, #242 si urmatoarele), la morisca (turnul morii de
## vant, #245) si la deflector (model + piesa + scara + clasa, #244). Restul
## tipurilor isi construiesc vizualul din cod si ignora spec-ul.
func _build_node_hazard(hz: Dictionary) -> void:
	var frac := float(hz.get("frac", 0.0))
	var spec: Dictionary = hz.get("spec", {})
	match int(hz.get("kind", 0)):
		HazardMarker.Kind.SLIDING:
			_build_hazard(frac, spec)
		HazardMarker.Kind.ROCKFALL:
			_build_rockfall(frac, spec)
		HazardMarker.Kind.CAROUSEL:
			_build_carousel(frac, spec)
		HazardMarker.Kind.TRAIN:
			_build_train(frac)
		HazardMarker.Kind.TYPHOON:
			_build_typhoon(frac)
		HazardMarker.Kind.DEFLECTOR:
			_build_deflector(frac, signf(float(hz.get("side", 1))), spec)
		HazardMarker.Kind.FLYOFF:
			_build_flyoff(frac)
		HazardMarker.Kind.EXCAVATOR:
			_build_excavator(frac, spec)
		HazardMarker.Kind.AVALANCHE:
			_build_avalanche(frac, spec)
		HazardMarker.Kind.WAVE:
			# Se sare singur, cu avertisment, daca tema n-are mare.
			_build_wave_surge(frac, signf(float(hz.get("wave_travel", 1))))
		HazardMarker.Kind.ICE_SLAB:
			_build_ice_field_at(frac)
		HazardMarker.Kind.TRAIN_ALONG:
			_build_train_along(frac)
		HazardMarker.Kind.FUMAROLE:
			_build_fumarole(frac, spec)


## Caruselul: morisca plantata in mijlocul soselei, cu vane care matura toata
## latimea. Vanele stau sub half_width ca sa nu treaca prin pereti.
##
## ATENTIE la ordine: transformarea se pune INAINTE de add_child. Rotorul e un
## AnimatableBody3D cu sync_to_physics, deci transformarea lui o tine serverul
## de fizica — plasat dupa intrarea in arbore, ramane un pas fizic in origine,
## adica exact peste grila de start, si matura tot plutonul la countdown.
func _build_carousel(frac: float, spec: Dictionary = {}) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var carousel := CarouselHazard.new()
	carousel.arm_reach = width_at(frac) - 0.2
	# Cu turn declarat, morisca devine MOARA DE VANT (#245): butucul procedural
	# e inlocuit de cladire, iar bratele se citesc ca aripi. Mecanica ramane
	# aceeasi — rotatie continua, fereastra intre brate, ghiont pe tangenta.
	var tower_path := String(spec.get("model", theme_flag("carousel_model", "")))
	if not tower_path.is_empty() and ResourceLoader.exists(tower_path):
		carousel.tower_scene = load(tower_path)
		carousel.tower_node = String(spec.get("model_node",
			theme_flag("carousel_node", "")))
		carousel.tower_scale = float(spec.get("scale",
			theme_flag("carousel_scale", 1.0)))
		carousel.tower_class = String(spec.get("tri_class",
			theme_flag("carousel_class", "")))
		carousel.tower_classes = theme_flag("carousel_classes", {})
		carousel.mill_blades = true
		# CALARE peste sosea: picioarele de o parte si de alta, tu treci pe
		# dedesubt, aripile matura carosabilul de sus in jos. Varianta cu turnul
		# lateral a picat la prima privire din masina — moara statea in nisip,
		# iar aripile se roteau in jurul axei drumului, deci cele doua nu se
		# legau vizual deloc.
		carousel.straddle = true
		carousel.road_half = width_at(frac)
		# Latura alterneaza determinist cu fractia, ca la bolovan: doua mori pe
		# aceeasi pista n-ar matura amandoua aceeasi banda.
		carousel.straddle_side = signf(sin(frac * 23.0))
		# Turnul sta pe MARGINEA drumului, dincolo de bataia aripilor: pe axa ar
		# fi fost o cladire in mijlocul soselei. Bratele raman centrate pe axa,
		# deci fereastra de trecere nu se schimba.
		#
		# `tower_offset` e pe X LOCAL, deci nodul trebuie orientat. Fara
		# orientare, turnul ar cadea pe axa X a LUMII — adica oriunde, in
		# functie de cum se intampla sa fie intors drumul acolo.
		#
		# Rotatie DOAR pe verticala (yaw), nu `Basis.looking_at(dir)`: aia
		# aliniaza -Z pe directia drumului CU TOT CU PANTA, deci pe o portiune
		# inclinata inclina si axa verticala a nodului — iar moara, care e
		# lipita de ea, se culca pe nisip. Exact ce s-a intamplat la prima
		# incercare, pe Dunele la 0.945 (vezi snapshots/dunele_joc.png): turnul
		# zacea pe o parte, cu paletele in pamant.
		#
		# Aripile se rotesc oricum in jurul lui Y local, deci nu au nevoie de
		# panta; iar o moara sta vertical si pe un deal.
		var dir := (baked[(idx + 1) % n] - baked[idx]).normalized()
		var yaw := atan2(dir.x, dir.z)
		carousel.transform = Transform3D(
			Basis(Vector3.UP, yaw), baked[idx])
		# Picioarele stau chiar pe marginile soselei, cat sa nu intre in
		# carosabil: `half_width` plus jumatatea latimii turnului (~1.4 m).
		# Deschiderea dintre ele e atunci toata latimea drumului — treci pe sub
		# moara fara sa atingi nimic, exact ideea gimmickului.
		carousel.tower_offset = width_at(frac) + 1.4
		add_child(carousel)
		return
	carousel.position = baked[idx]
	add_child(carousel)

## Bolovan care cade de pe faleza pe o banda a soselei.
##
## Ocupa jumatatea dinspre o margine, nu tot drumul: blocarea completa e treaba
## caruselului, iar aici trebuie sa ramana mereu o linie curata ca sa fie alegere.
## Latura alterneaza determinist cu fractia, ca doua bolovanuri consecutive sa nu
## cada pe aceeasi banda.
func _build_rockfall(frac: float, spec: Dictionary = {}) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p := baked[idx]
	var side := _side_at(idx) * signf(sin(frac * 17.0))
	var rock := RockfallHazard.new()
	# Defazare din fractie, ca la SlidingHazard: doua bolovanuri nu cad la unison.
	# Un nod poate cere faza explicit (`rock_phase` pe HazardMarker).
	rock.phase = float(spec.get("rock_phase", fposmod(frac * 3.7, 1.0)))
	# Clasa de material: ce cere nodul, altfel steagul dedicat al temei, altfel
	# ROCA LUMII (`rock_class` — sisturile alpine, gresia canionului). Ultima
	# treapta e cea care conteaza: bolovanul care se desprinde dintr-o faleza e
	# din aceeasi piatra cu ea, si asta ar trebui sa fie adevarat implicit, nu
	# doar pe temele care si-au adus aminte sa declare.
	#
	# DOAR pentru bolovanul implicit, insa: un model adus de nod (bomba
	# vulcanica) vine cu propriile sloturi din atlas, iar clasa temei le-ar
	# sterge pe toate — bombele Stromboli ieseau portocalii pe tot corpul, cu
	# semnalul crapaturilor pierdut. Modelul custom isi ia clasele pe PARTI,
	# din maparea comuna (vezi RockfallHazard._extract).
	var model_path := String(spec.get("model", ""))
	rock.tri_class = String(spec.get("tri_class", ""))
	if rock.tri_class.is_empty() and model_path.is_empty():
		rock.tri_class = theme_flag("rockfall_class", theme_flag("rock_class", ""))
	# Modelul: ce cere nodul (grupul „Model" de pe HazardMarker), altfel
	# bolovanul implicit al hazardului (`boulder_roller.glb`). Scara 0 =
	# „implicitul modelului ales" — un GLB din kit e la scara reala, bolovanul
	# de 5 m se micsoreaza singur.
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		rock.model_scene = load(model_path)
		rock.model_scale = float(spec.get("scale", 1.0))
		rock.model_node = String(spec.get("model_node", ""))
	rock.route_speed = float(spec.get("rock_speed",
		RockfallHazard.DEFAULT_ROUTE_SPEED))
	rock.route_pause = float(spec.get("rock_pause",
		RockfallHazard.DEFAULT_ROUTE_PAUSE))
	rock.stick_to_ground = bool(spec.get("rock_stick_to_ground", true))
	rock.roll_model = bool(spec.get("rock_roll_model", true))
	rock.warn_bell_s = float(spec.get("rock_warn_bell_s", 0.0))
	for g in spec.get("groups", []):
		rock.add_to_group(g)
	# Cu TRASEU desenat in editor: bolovanul urmeaza curba de la primul punct
	# la ultimul, iar hazardul se planteaza pe sosea sub locul in care curba
	# trece cel mai aproape de nod. Nu mai e nimic de dedus despre versant —
	# a spus dezvoltatorul, cu mana, de unde vine si pe unde merge.
	var route: Curve3D = spec.get("route", null)
	if route != null:
		var at: Vector3 = spec.get("at", p)
		var near := _route_point_near(route, at)
		rock.route = route
		rock.position = Vector3(near.x, p.y, near.z)
		add_child(rock)
		return
	# Punctul de impact: o banda, nu axa drumului (blocarea completa e treaba
	# caruselului). Y de pe SOSEA, nu de pe teren: piatra aterizeaza pe asfalt.
	var hit := p + side * (width_at(frac) * 0.45)
	# Din ce parte VINE. Se alege latura pe care chiar exista deal, masurand
	# terenul de-o parte si de alta — un bolovan care se rostogoleste dintr-un
	# camp neted ar fi la fel de neexplicat ca unul care cadea din cer.
	rock.slope_side = _rockfall_slope_side(p, side, frac)
	# Nodul se orienteaza cu +X spre versant, ca `_start_pos()` sa fie doar „pe X
	# local" — aceeasi conventie ca la avalansa, unde masa coboara tot pe X.
	# Transformarea INAINTE de add_child, ca la restul hazardelor cu corp
	# cinematic: dupa intrarea in arbore o tine serverul de fizica.
	if rock.slope_side != 0.0:
		# Directia spre versant, in lume. `Basis.looking_at(f)` pune -Z pe `f` si
		# +X la dreapta lui; ca +X sa cada FIX pe versant, privirea trebuie sa fie
		# perpendiculara pe el — adica de-a lungul drumului, intr-un sens sau
		# altul, ales tocmai ca +X sa iasa spre deal.
		var toward := (side * rock.slope_side).normalized()
		var look := Vector3(toward.z, 0.0, -toward.x) # rotit -90° in plan
		rock.transform = Transform3D(Basis.looking_at(look, Vector3.UP), hit)
	else:
		rock.position = hit
	add_child(rock)


## Punctul de pe curba cel mai apropiat (in plan) de `at`.
func _route_point_near(route: Curve3D, at: Vector3) -> Vector3:
	var best := route.get_point_position(0)
	var best_d := INF
	var total := route.get_baked_length()
	var d := 0.0
	while d <= total:
		var s := route.sample_baked(d, true)
		var dist := Vector2(s.x - at.x, s.z - at.z).length()
		if dist < best_d:
			best_d = dist
			best = s
		d += 0.25
	return best


## Pe ce latura a punctului de impact e versantul din care se desprinde piatra:
## +1 spre `side`, -1 spre partea opusa, 0 = teren plat pe amandoua (cade
## vertical, ca inainte de #242).
##
## Se MASOARA terenul, nu se presupune. Pe o pista de munte dealul e cand la
## stanga, cand la dreapta, iar o latura aleasa din fractie (ca banda de impact)
## ar fi nimerit versantul pe jumatate din cazuri — adica exact jumatate din
## bolovani ar fi venit dintr-o vale.
func _rockfall_slope_side(p: Vector3, side: Vector3, frac: float) -> float:
	if _sampler == null:
		return 0.0
	# Distanta la care se intreaba NU e aleasa din ochi: langa asfalt terenul e
	# aplatizat deliberat, iar masivele sunt stinse complet sub
	# `TrackSideSampler.PEAK_ROAD_CLEAR` (6 m de la marginea drumului) si ajung
	# la putere plina abia la `PEAK_ROAD_FULL` (32 m). Intrebat mai aproape,
	# orice munte pare camp — prima varianta masura la 14 m, adica in plina
	# zona de stingere, si raporta „teren plat" langa masivul central al
	# Alpilor.
	var reach := width_at(frac) + TrackSideSampler.PEAK_ROAD_FULL
	var a := p + side * reach
	var b := p - side * reach
	var ya := _sampler.ground_y(a.x, a.z) - p.y
	var yb := _sampler.ground_y(b.x, b.z) - p.y
	# Pragul: sub 3 m diferenta nu e „versant", e denivelare. O piatra care se
	# rostogoleste de pe un damb de doi metri nu explica nimic.
	const MIN_RISE := 3.0
	if maxf(ya, yb) >= MIN_RISE:
		return 1.0 if ya >= yb else -1.0
	# Fara deal in teren, mai exista o sursa cinstita: FALEZELE de canion. Ele
	# sunt geometrie separata, construita ABIA DUPA hazarde (`_build_world_decor`
	# ruleaza la sfarsitul lui `rebuild`), deci nodul lor nici nu exista cand
	# intrebam. Pe Dunele, unde bolovanii stau exact la poalele canionului,
	# masuratoarea de teren raporta camp neted si piatra ar fi continuat sa cada
	# din cer fix acolo unde peretele de stanca era la cativa metri.
	#
	# Se intreaba SURSA, nu rezultatul: `wall_segments` e chiar lista pe care o
	# citeste si TrackCliffs ca sa decida unde ridica pereti, deci cele doua nu
	# se pot contrazice.
	# `+1` = latura pe care sta banda de impact (nodul e deja orientat cu +X
	# spre ea), deci bolovanul vine de deasupra locului in care aterizeaza.
	return _cliff_slope_side(frac, 1.0)


## Latura pe care [TrackCliffs] ridica perete la fractia asta (+1 dreapta, -1
## stanga, 0 daca niciuna).
##
## Pe o pista de canion peretii sunt de obicei pe AMANDOUA laturile (masurat:
## in toate punctele de rockfall de pe Dunele si Alpii). O prima versiune
## intorcea 0 in cazul asta — „nu exista partea cu dealul" — si efectul practic
## era ca detectia de faleze nu se aplica NICIODATA, adica exact pistele pentru
## care fusese scrisa ramaneau cu bolovani cazand din cer.
##
## Cu perete de ambele parti, alegerea ramane oricum cinstita: piatra vine de pe
## faleza dinspre EXTERIORUL virajului, cea inalta si continua, nu de pe umarul
## dinspre interior. Pe portiunile drepte cele doua sunt echivalente, deci
## alegerea nu poate fi „gresita" — poate fi doar arbitrara, si atunci o facem
## determinista (latura de impact), nu aleatoare.
func _cliff_slope_side(frac: float, impact_side: float) -> float:
	if _sampler == null or not theme_flag("cliffs", false):
		return 0.0
	var here := frac * _sampler.total_length()
	var right := _within_wall(_sampler.wall_segments(1.0), here)
	var left := _within_wall(_sampler.wall_segments(-1.0), here)
	if not right and not left:
		return 0.0
	if right != left:
		return 1.0 if right else -1.0
	# Ambele: bolovanul vine dinspre banda pe care oricum aterizeaza, ca sa nu
	# traverseze tot drumul si sa nu blocheze si linia curata de trecere.
	return impact_side


func _within_wall(segments: Array[Vector2], at_m: float) -> bool:
	for s in segments:
		if at_m >= s.x and at_m <= s.y:
			return true
	return false


## Avalansa: masa de zapada care coboara de pe versant si traverseaza soseaua.
##
## Fractii, ca la restul gimmickurilor — dar spre deosebire de bolovan, care
## ocupa o banda, avalansa ACOPERA TOT DRUMUL. E o alegere de ritm, nu de linie:
## nu exista traiectorie sigura, exista doar „ai trecut inainte" sau „nu ai".
## De aceea telegraful e de 3.2 s (vezi AvalancheHazard.TELEGRAPH) si de aceea
## nu se pune niciodata in apex — style_bible §7 cere sa nu blochezi citirea
## virajului, iar aici blocajul e total.
## Avalansa: masa de zapada care coboara de pe versant si traverseaza soseaua.
##
## Fractii, ca la restul gimmickurilor — dar spre deosebire de bolovan, care
## ocupa o banda, avalansa ACOPERA TOT DRUMUL. E o alegere de ritm, nu de linie:
## nu exista traiectorie sigura, exista doar „ai trecut inainte" sau „nu ai".
## De aceea telegraful e de 3.2 s (vezi AvalancheHazard.TELEGRAPH) si de aceea
## nu se pune niciodata in apex — style_bible §7 cere sa nu blochezi citirea
## virajului, iar aici blocajul e total.
func _build_avalanche(frac: float, spec: Dictionary = {}) -> void:
	var n := baked.size()
	if n == 0:
		return
	# Mutata din apexul unui viraj, ca trecerea de cale ferata: pe o portiune
	# calma jucatorul VEDE masa venind si poate decide, ceea ce e tot rostul
	# telegrafului lung.
	var idx := _calm_index_near(int(frac * float(n)) % n, 30.0)
	var p := baked[idx]
	var dir := (baked[(idx + 1) % n] - p).normalized()
	var av := AvalancheHazard.new()
	av.road_half_width = width_at(frac_at(idx))
	av.phase = fposmod(frac * 3.7, 1.0) # doua avalanse nu pornesc la unison
	# Runda 2 (Fiordland, HazardMarker.avalanche_period): implicitul clasei
	# (8s) e ciclul bolovanului de canion, nu al unui eveniment rar — vezi
	# comentariul de pe export. Doar cand nodul cere explicit altceva.
	var period := float(spec.get("avalanche_period", 0.0))
	if period > 0.0:
		av.period = period
	# Modelul bolovanilor: ce cere nodul, altfel implicitul clasei
	# (avalanche_boulders.glb) — aceeasi conventie ca la RockfallHazard/
	# DeflectorHazard (spec["model"], verificat cu ResourceLoader.exists).
	# Contractul GLB-ului (noua bucati, patru forme, coboara pe +X local) e
	# documentat pe `AvalancheHazard.boulders_model_path`.
	var model_path := String(spec.get("model", ""))
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		av.boulders_model_path = model_path
	# ATENTIE la ordine: transformarea INAINTE de add_child. Masa e un
	# AnimatableBody3D cu sync_to_physics, deci transformarea o tine serverul de
	# fizica; pusa dupa intrarea in arbore, ramane un pas fizic in origine —
	# adica exact peste grila de start, si matura tot plutonul la countdown.
	#
	# `looking_at(dir)` da -Z pe sensul cursei si +X pe marginea din dreapta,
	# conventia din tot proiectul. Avalansa coboara pe X local (vezi
	# `_start_point` / `_end_point`), deci traverseaza perpendicular pe drum.
	# Pe versantul din STANGA (avalanche_from_left): baza se roteste 180 de grade pe Y,
	# deci +X local (de unde porneste masa) cade pe stanga soselei.
	if bool(spec.get("avalanche_keep_lane", false)):
		av.keep_origin_checkpoint = true
	var av_basis := Basis.looking_at(dir, Vector3.UP)
	if bool(spec.get("avalanche_from_left", false)):
		av_basis = av_basis.rotated(Vector3.UP, PI)
	av.transform = Transform3D(av_basis, p)
	add_child(av)


## Trecere de cale ferata cu tren.
##
## Doua lucruri se corecteaza singure in loc sa fie scrise de mana in scena, ca
## sa nu se strice la prima modificare de traseu:
##   - trecerea se muta din apexul unui viraj (style_bible §7 cere sa nu pui
##     nimic care blocheaza citirea in apex);
##   - sina se opreste inainte de alta bucla a pistei, altfel un tren de 42 m
##     intra pe soseaua vecina pe o pista care se auto-intersecteaza;
##   - linia ramane ORIZONTALA, la cota drumului, si primeste estacada acolo unde
##     terenul fuge de sub ea (#152). Pana aici era plata prin presupunere, nu
##     prin decizie: mergea cat timp trecerile stateau pe camp, dar peste o rapa
##     de 17 m producea o panglica de traverse plutind in aer.
func _build_train(frac: float) -> void:
	var n := baked.size()
	var idx := _calm_index_near(int(frac * float(n)) % n, 40.0)
	var p := baked[idx]
	var dir := (baked[(idx + 1) % n] - p).normalized()
	var rail := dir.cross(Vector3.UP).normalized()
	var train := TrainHazard.new()
	train.road_half_width = half_width
	train.half_rail = _rail_reach(p, rail, 90.0, 25.0)
	train.ground_drop = _rail_ground_drop(p, rail, train.half_rail)
	# ATENTIE la ordine: transformarea INAINTE de add_child. Trenul e un
	# AnimatableBody3D cu sync_to_physics, deci transformarea o tine serverul de
	# fizica; pus dupa intrarea in arbore, ramane un pas fizic in origine — adica
	# exact peste grila de start, si matura tot plutonul la countdown.
	# Conventia de orientare din tot proiectul: looking_at(dir) da -Z pe directia
	# de mers si +X pe marginea din dreapta. Sina se construieste de-a lungul lui
	# X local, deci baza se face din DIRECTIA DRUMULUI, ca X sa iasa perpendicular
	# pe el.
	#
	# Prima versiune folosea looking_at(-rail) si punea X pe directia drumului —
	# adica sina mergea PARALEL cu soseaua. Nu se vedea imediat, pentru ca o
	# tangenta la o curba pare ca o traverseaza de doua ori.
	train.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), p)
	add_child(train)


## TREN PE SENS (Baikal): sina in lungul soselei, trenul vine din fata.
##
## Baza e looking_at(rail): -Z pe perpendiculara, deci X local cade pe
## directia drumului, INVERSATA (X = -dir) — trenul inainteaza spre +X in
## spatiul lui, adica spre masinile care vin. E chiar prima versiune de la
## trecerea perpendiculara, folosita acum cu intentie.
##
## Lungimea sinei nu vine din degajarea fata de sosea (aici e zero — sina E pe
## sosea), ci din cat de DREAPTA e soseaua in jurul fractiei: se merge inainte
## si inapoi cat timp axa nu se abate mai mult de 1.5 m de la dreapta prin
## origine, cu plafon 110 m. Un tren drept pe un drum curb ar iesi de pe asfalt.
##
## Sectorul intra in `_lane_bias` (cu 40 m inainte de capatul dinspre masini),
## de unde AI-ul afla ca aici se sta pe margine, nu pe axa — altfel jumatate
## din pluton ar muri la fiecare tur, si asta nu e AI onest, e AI orb.
## Fumarola: gura de abur de pe marginea drumului, cu ceas propriu.
##
## Nu construieste model — gura in sine e decor asezat de mana in .tscn
## (`fumarole_vent.glb` sub DecorManual). Ce adauga aici e MECANICA: coloana
## de particule si zona care albeste ecranul. Asa ramane hazardul deasupra
## decorului fara sa duplice assetul, si fara sa consume un material.
##
## Pozitia vine din `spec["at"]` (unde a fost tras nodul), nu din fractie:
## gurile stau pe faleza, la cativa metri lateral. Doar COTA se ia de la drum,
## dupa regula lui HazardMarker (Y-ul nodului e ignorat) — o gura tarata cu 3 m
## prea sus ar sufla din aer.
func _build_fumarole(frac: float, spec: Dictionary = {}) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p: Vector3 = baked[idx]
	var f := FumaroleHazard.new()
	f.road_width = width_at(frac) * 2.0
	for key in ["period", "on_time", "phase", "reach", "blind_seconds"]:
		if spec.has(key):
			f.set(key, spec[key])
	var at: Vector3 = spec.get("at", p)
	# Cota de la sosea, restul de la nod: vezi nota din antet.
	add_child(f)
	f.position = Vector3(at.x, p.y, at.z)


func _build_train_along(frac: float) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p := baked[idx]
	# Directia din puncte la +/-20 m, nu din segmentul local: pe o curba coapta
	# Catmull-Rom tangenta locala tremura cu ~1 grad, si la 100 m de sina 1
	# grad inseamna aproape 2 m de abatere. Aceeasi directie intra si in
	# masuratoarea de dreptime.
	var dir := _smooth_dir(idx, 20.0)
	var rail := dir.cross(Vector3.UP).normalized()
	var half := _straight_reach(idx, 110.0, 1.5)
	var train := TrainHazard.new()
	train.along_road = true
	train.road_half_width = width_at(frac)
	train.half_rail = half
	train.ground_drop = _rail_ground_drop(p, dir, half)
	train.transform = Transform3D(Basis.looking_at(rail, Vector3.UP), p)
	add_child(train)
	var total := _dists[n]
	var f0 := fposmod((_dists[idx] - half - 40.0) / total, 1.0)
	var f1 := fposmod((_dists[idx] + half) / total, 1.0)
	_lane_bias.append(Vector3(f0, f1, 0.62))


## Cat de departe (m) ramane soseaua DREAPTA in jurul indexului: se avanseaza
## in ambele sensuri cat timp abaterea laterala fata de tangenta din origine
## sta sub `tol`. Intoarce minimul celor doua parti, plafonat.
func _straight_reach(idx: int, max_len: float, tol: float) -> float:
	var n := baked.size()
	var p := baked[idx]
	var dir := _smooth_dir(idx, 20.0)
	var reach := max_len
	for sgn: int in [1, -1]:
		var d := 0.0
		var k := 1
		while d < max_len:
			var q := baked[((idx + sgn * k) % n + n) % n]
			var v := q - p
			var along := v.dot(dir)
			var lat := (v - dir * along).length()
			d = absf(along)
			if lat > tol:
				break
			k += 1
		reach = minf(reach, d)
	return maxf(reach, 30.0)


## Directia soselei la index, netezita pe +/- `span_m`: coarda dintre punctul
## din spate si cel din fata, nu segmentul local.
func _smooth_dir(idx: int, span_m: float) -> Vector3:
	var n := baked.size()
	var steps := maxi(1, int(span_m / maxf(_dists[n] / float(n), 0.001)))
	var a := baked[((idx - steps) % n + n) % n]
	var b := baked[(idx + steps) % n]
	var d := b - a
	d.y = 0.0
	if d.length() < 0.01:
		return (baked[(idx + 1) % n] - baked[idx]).normalized()
	return d.normalized()


## Sectoare in care AI-ul se tine de MARGINE, nu de axa: (frac_start,
## frac_end, |linie| minima 0..1). Umplut de hazardele care ocupa axa (trenul
## pe sens). Vezi AIController.
var _lane_bias: Array[Vector3] = []

## Sectoare in care culoarul liber e pe o parte ANUME: frac -> (frac_start,
## frac_end, linie CU SEMN). Diferit de `_lane_bias`, care da doar o marime si
## lasa pilotul sa aleaga malul dupa personalitate.
##
## De ce nu ajungea `_lane_bias`. Trenul de pe Baikal ocupa axa si lasa liber
## pe AMANDOUA partile, deci acolo alegerea malului chiar e libera. Blocajul de
## oale din piata Goreme (Cappadocia, POI A) e altceva: e un zid continuu de la
## -9.0 pana la +5.6, cu o SINGURA fanta, in dreapta. Un pilot trimis pe malul
## lui de personalitate intra in zid in jumatate din cazuri — masurat, exact
## asta se intampla: 25 de repuneri pe 3 seed-uri la frac 0.030.
##
## Din oct 2026 (#508) oalele se imprastie (BumpProp); zid ramane doar caruta,
## pe stanga (-9.0 .. -4.0). Culoarul Track13 a coborat de la +0.71 (fanta) la
## +0.25, adica PRIN oale: si AI-ul le imprastie (4 din 6 in primul tur), iar
## caruta ramane ocolita. 0 repuneri in piata pe 3 seed-uri, ca inainte.
var _lane_lane: Array[Vector3] = []


## Linia CU SEMN impusa de un blocaj cu culoar unic, sau 0.0 daca nu e niciunul.
## Semnul e partea pe care se trece (pozitiv = dreapta soselei, ca `_side_at`).
func lane_forced_at(index: int) -> float:
	if _lane_lane.is_empty():
		return 0.0
	var f := frac_at(index)
	var out := 0.0
	for seg in _lane_lane:
		var inside: bool
		if seg.x <= seg.y:
			inside = f >= seg.x and f <= seg.y
		else:
			inside = f >= seg.x or f <= seg.y
		if inside and absf(seg.z) > absf(out):
			out = seg.z
	return out

## Muchia fara parapet la indexul dat (bucla principala): (latura ±1,
## margine_m), sau ZERO daca nu e niciuna. Vezi [member ai_drop_edges].
func ai_drop_edge_at(index: int) -> Vector2:
	if ai_drop_edges.is_empty():
		return Vector2.ZERO
	var f := frac_at(index)
	for seg in ai_drop_edges:
		var inside: bool
		if seg.x <= seg.y:
			inside = f >= seg.x and f <= seg.y
		else:
			inside = f >= seg.x or f <= seg.y
		if inside:
			return Vector2(signf(seg.z), seg.w)
	return Vector2.ZERO

## Sectoarele de margine declarate de PISTA (`_lane_bias_sectors`), tinute separat: acolo marginea
## e un PODEA tare, nu doar punctul de plecare al liniei. Vezi `lane_floor_at`.
var _lane_floor: Array[Vector3] = []


## |linie| minima TARE la indexul dat, sau 0.0. Diferit de `lane_bias_at` (care e aceeasi cifra, dar
## citita INAINTE de ocolirea de trafic): aici e un obstacol static pe axa (stalpii din sala galeriei
## Carrara), deci nici depasirea, nici ranchiuna nu au voie sa traga linia spre axa. Masurat pe
## ProbeRace fara podea: AI-ul lovea stalpul 2 cu 30-42 m/s la lat +2..+3 m (linia dusa spre axa de
## ocolire), in 7 din primele 8 seed-uri. Gol pe orice pista fara `custom_lane_bias`.
func lane_floor_at(index: int) -> float:
	if _lane_floor.is_empty():
		return 0.0
	var f := frac_at(index)
	var out := 0.0
	for seg in _lane_floor:
		var inside: bool
		if seg.x <= seg.y:
			inside = f >= seg.x and f <= seg.y
		else:
			inside = f >= seg.x or f <= seg.y
		if inside:
			out = maxf(out, seg.z)
	return out


func lane_bias_at(index: int) -> float:
	if _lane_bias.is_empty():
		return 0.0
	var f := frac_at(index)
	var out := 0.0
	for seg in _lane_bias:
		var inside: bool
		if seg.x <= seg.y:
			inside = f >= seg.x and f <= seg.y
		else:
			inside = f >= seg.x or f <= seg.y
		if inside:
			out = maxf(out, seg.z)
	return out


func _train_along_fracs() -> Array[float]:
	return []


## Culoarele cu o singura trecere: (frac_start, frac_end, linie cu semn).
## Vezi `lane_forced_at` si `custom_lane_corridors`.
func _lane_corridors() -> Array[Vector3]:
	return []


## Sectoarele de margine declarate de pista (nu de un hazard): (frac_start, frac_end, |linie|
## minima). Se adauga la `_lane_bias`. Vezi `lane_bias_at` si `custom_lane_bias`.
func _lane_bias_sectors() -> Array[Vector3]:
	return []


## Campul de placi crapate (Baikal, brief §2 POI C): pe intervalul dat,
## suprafata de gheata se sparge in placi poligonale Voronoi ridicate peste
## placa lacului, cu fisuri de apa neagra intre ele si 3-4 placi „vii" care
## se inclina sub masini si se rup sub incarcare mare. Vezi [IceFieldHazard]
## — pista calculeaza aici traseul (probe de centru, laterale, semilatimi),
## hazardul primeste doar numere, ca la tren si la pod.
##
## A inlocuit placa singulara IceSlabHazard: trei dreptunghiuri identice pe
## banda nu citeau ca un camp si nu lasau nimic de ales; skill-ul cerut de
## brief e citirea campului si alegerea liniei.
func _build_ice_field(rg: Vector2) -> void:
	var n := baked.size()
	var i0 := int(fposmod(rg.x, 1.0) * float(n))
	var count := int(fposmod(rg.y - rg.x, 1.0) * float(n))
	if count < 4:
		return
	var pts := PackedVector3Array()
	var sides := PackedVector3Array()
	var hws := PackedFloat32Array()
	for k in count + 1:
		var i := (i0 + k) % n
		pts.append(baked[i])
		sides.append(_side_at(i))
		hws.append(width_at_index(i))
	var field := IceFieldHazard.new()
	field.name = "IceField"
	# ACEEASI instanta de material ca banda de gheata: placile sunt, la
	# propriu, din gheata drumului, si numaratoarea de materiale nu urca.
	field.setup(pts, sides, hws, _world_seed(), _ice_road_material())
	add_child(field)
	_built_ice_fields.append(rg)


## Un HazardMarker ICE_SLAB tras in viewport devine un camp centrat pe nod,
## cu lungimea implicita — acelasi generator, hranit in doua feluri.
const ICE_FIELD_DEFAULT_LEN: float = 120.0

func _build_ice_field_at(frac: float) -> void:
	var total := _dists[baked.size()]
	var half := ICE_FIELD_DEFAULT_LEN * 0.5 / total
	_build_ice_field(Vector2(fposmod(frac - half, 1.0),
		fposmod(frac + half, 1.0)))


func _ice_field_ranges() -> Array[Vector2]:
	return []


## Intervalele campurilor CONSTRUITE (din cod sau din markere) — betele cu
## stegulete le ocolesc, altfel ar ramane ingropate in campul ridicat.
var _built_ice_fields: Array[Vector2] = []

func _in_ice_field(frac: float) -> bool:
	var f := fposmod(frac, 1.0)
	for rg in _built_ice_fields:
		if rg.x <= rg.y:
			if f >= rg.x and f <= rg.y:
				return true
		elif f >= rg.x or f <= rg.y:
			return true
	return false


## Podul cu travee ridicatoare peste un canal.
##
## Track calculeaza AICI tot ce tine de traseu si de teren, iar hazardul primeste
## numai numere in spatiul lui local. Aceeasi despartire ca la tren: o scena de
## hazard n-are (si n-ar trebui sa aiba) acces la samplerul pistei, altfel ar
## exista doua raspunsuri la "unde e fundul apei" si al doilea ar ramane in urma.
##
## Baza e facuta din DIRECTIA DRUMULUI, ca la trecerea de cale ferata: -Z local
## iese pe sensul de mers, deci +X local cade pe axa canalului. Golul se intinde
## in lungul lui Z, iar corabiile navigheaza pe X.
func _build_lift_bridge(ch: Dictionary) -> void:
	var origin: Vector3 = ch["origin"]
	var across: Vector3 = ch["across"]
	var bridge := LiftBridgeHazard.new()
	bridge.name = String(ch.get("label", "PodMobil"))
	bridge.road_half_width = half_width
	bridge.gap = float(ch["gap"])
	bridge.channel_reach = float(ch["reach"])
	# Transformarea INAINTE de add_child: traveea e un AnimatableBody3D cu
	# sync_to_physics, iar serverul de fizica ii tine transformarea. Adaugat mai
	# intai in arbore, ar ramane un pas fizic in origine — adica exact peste
	# grila de start (aceeasi capcana ca la carusel si la tren).
	bridge.transform = Transform3D(Basis.looking_at(across, Vector3.UP), origin)
	# Buzele in spatiul podului. NU se presupune ca soseaua e orizontala acolo:
	# pe Okinawa are ~1.7% panta, deci cele doua capete difera cu ~20 cm, si
	# rampa asezata pe o cota medie ar sta cu calcaiul in aer la un capat.
	var inv := bridge.transform.affine_inverse()
	bridge.near_lip = inv * (ch["near_point"] as Vector3)
	bridge.far_lip = inv * (ch["far_point"] as Vector3)
	# Baza e strict un yaw, deci verticala se pastreaza si cota apei se traduce
	# printr-o scadere. (Un `inv * punct` ar fi fost la fel de corect, dar ar fi
	# ascuns faptul ca aici ne bazam pe absenta oricarui tangaj.)
	#
	# APA NU VINE INTOTDEAUNA DIN MARE. Implicitul (sea_level_offset) e corect
	# pentru un canal navigabil legat de mare (Okinawa) — dar un canal cu
	# `water_y_drop` declarat explicit (parau de munte, ca la Chasm) are apa
	# proprie, la cota lui, nu la cea a marii. Fara ramura asta, plasa de
	# cadere si pescajul corabiei ar fi calculate fata de o mare la -2 m in
	# loc de raul real la +9..11 m — gaura de cadere ar ajunge de trei ori mai
	# adanca decat trebuie. `_build_channel_water` (suprafata vizibila a apei)
	# foloseste deja exact aceasta ramura (vezi acolo, `water_y := o.y - drop`);
	# aici era singurul loc unde nu se aplica.
	var drop := float(ch.get("water_y_drop", -1.0))
	if drop >= 0.0:
		# Apa reala e la origin.y - drop (spatiu lume); in spatiul LOCAL al
		# podului (origine la 0, doar yaw) asta e pur si simplu -drop.
		bridge.water_y = -drop
	else:
		bridge.water_y = _sampler.mean_road_y() + sea_level_offset - origin.y
	bridge.piers = _channel_piers(ch, bridge.transform.affine_inverse())
	# Podet fix (parau de munte, Chasm) vs pod mobil (canal navigabil,
	# Okinawa): trei steaguri opționale in spec, implicit purtarea veche.
	bridge.static_deck = bool(ch.get("static_deck", false))
	bridge.deck_material_class = String(ch.get("deck_material_class", ""))
	bridge.build_towers = bool(ch.get("build_towers", true))
	bridge.build_ships = bool(ch.get("build_ships", true))
	# Vaporul propriu al canalului (Okinawa Track20); gol = corabia din kit.
	bridge.ship_model = String(ch.get("ship_model", ""))
	bridge.ship_node = String(ch.get("ship_node", ""))
	bridge.ship_scale = float(ch.get("ship_scale", 1.0))
	bridge.ship_draft = float(ch.get("ship_draft", 0.0))
	bridge.ship_bow_neg_z = bool(ch.get("ship_bow_neg_z", true))
	add_child(bridge)


## Inaltimea trambulinei de peste canal, si cat de mult arunca.
##
## 1.4 m e jumatate din creasta de fly-off (2.6): acolo buza e pe marginea unei
## rapi si panta ajuta, aici trambulina sta pe teren plat si TOATA inaltimea se
## simte in suspensie la aterizare. Factorul 0.34 e peste cel al crestei (0.25)
## din motivul opus: creasta arunca pe cine vrea sa zboare, trambulina asta
## trebuie sa treaca pe toata lumea peste un gol de 26 m, altfel golul devine
## o capcana, nu o decizie.
## Plafonul NU e ce limiteaza distanta aici, desi asa pare la prima vedere.
## Ce limiteaza e `Car.drag`, care se aplica si in aer (car.gd, "hvel -= hvel *
## drag * delta", in afara oricarui `is_on_floor()`): la 0.35 si ~2.4 s de
## zbor, masina pierde peste jumatate din viteza orizontala cat e in aer —
## masurat cu tools/probe_jump.gd, 36.9 m/s la desprindere si 17.9 la
## aterizare. De aceea saritura se plafoneaza in jur de 40 m indiferent cu ce
## viteza intri, si de aceea golul de aici e dimensionat pe cifra MASURATA, nu
## pe cea balistica (care ar da ~87 m).
const CHANNEL_JUMP_HEIGHT: float = 1.4
const CHANNEL_JUMP_FACTOR: float = 0.34
const CHANNEL_JUMP_MAX: float = 13.0

## Trambulina de peste un canal declarat cu `jump: true`.
##
## Cat coboara MINIM peretele buzei trambulinei peste canal (culeea), in metri:
## vizual, ca sub buza sa nu se vada prin ea (de obicei coboara pana la apa, vezi
## `_build_channel_kicker`). Coliziunea nu il stie.
const CHANNEL_KICKER_ABUTMENT: float = 3.0

## Spre deosebire de [method _build_ramp], care aseaza o rampa pe JUMATATE de
## sosea (alegere de linie, o poti ocoli), asta tine toata latimea: golul e pe
## toata soseaua, deci si lansarea trebuie sa fie. Cine intra incet tot cade —
## si tocmai asta e decizia de turbo pe care o cere principiul 2.
func _build_channel_kicker(ch: Dictionary) -> void:
	var n := baked.size()
	var near_i: int = ch["near"]
	# Trambulina se sprijina pe ULTIMELE puncte de asfalt dinaintea golului.
	# Indicele, nu metrii: capetele golului sunt puncte coapte (vezi _road_gap),
	# iar o a doua definitie in metri ar diverge la primul retus de traseu.
	var lip := baked[near_i]
	var prev := baked[((near_i - 3) % n + n) % n]
	var dir := (lip - prev).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var hw := width_at_index(near_i)
	var run := 9.0
	var base := lip - dir * run
	var bl := base - side * hw
	var br := base + side * hw
	var tl := lip - side * hw + Vector3.UP * CHANNEL_JUMP_HEIGHT
	var tr := lip + side * hw + Vector3.UP * CHANNEL_JUMP_HEIGHT
	var verts: Array[Vector3] = [
		# Panta de urcare.
		bl, br, tl, br, tr, tl,
		# Peretele de la buza, ca trambulina sa nu fie o pana transparenta lateral.
		tl, tr, lip - side * hw, tr, lip + side * hw, lip - side * hw,
		# Laturile.
		bl, tl, lip - side * hw, br, lip + side * hw, tr,
	]
	# Pe puntea de lemn (Kyoto) trambulina e din aceleasi scanduri ca scena: UV-urile
	# au aceeasi scara ca soseaua (3,5 m) si scandurile de-a latul; fara tema de
	# lemn mesh-ul de coliziune e exact cel de dinainte.
	var on_wood := _frac_in_ranges(frac_at(near_i), _wood_deck_ranges())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts:
		if on_wood:
			var rel := v - base
			st.set_uv(Vector2(rel.dot(side), rel.dot(dir) + rel.y) / 3.5)
		st.add_vertex(v)
	st.generate_normals()
	var col_mesh := st.commit()

	# Vizualul (issue #610), in stilul temei. Inainte era o pana portocalie
	# plutind peste gol: sub buza nu era nimic, deci din canal sau de pe malul
	# de aterizare se vedea prin ea. Acum peretele buzei coboara ca un
	# culee pana in canal, iar laturile si fusta se opresc sub drum.
	var rv := RampVisual.new()
	rv.uv_on = on_wood
	rv.uv_base = base
	rv.uv_side = side
	rv.uv_dir = dir
	var style := _ramp_style()
	var white := Color.WHITE
	var dk := RampVisual.shade(RampVisual.AO)
	var ll := lip - side * hw
	var lr := lip + side * hw
	# Culeea coboara pana la apa (sau la fundul albiei uscate), nu o adancime fixa:
	# altfel peretele plutea peste oglinda apei ca o lada.
	var origin_y := (ch["origin"] as Vector3).y
	var bottom_y := origin_y - float(ch["depth"])
	if ch.has("water_y_drop"):
		bottom_y = origin_y - float(ch["water_y_drop"])
	var abut := clampf(lip.y - bottom_y + 1.0, CHANNEL_KICKER_ABUTMENT, 28.0)
	var ll_b := ll - Vector3.UP * abut
	var lr_b := lr - Vector3.UP * abut
	var bl_b := _ramp_foot(bl, near_i)
	var br_b := _ramp_foot(br, near_i)
	var segs := 7 if (bool(style["planks"]) and not on_wood) else 1
	for k in segs:
		var t0 := float(k) / float(segs)
		var t1 := float(k + 1) / float(segs)
		var c0 := dk if segs > 1 else white
		rv.quad(rv.body, Vector3.UP, bl.lerp(tl, t0), br.lerp(tr, t0),
			br.lerp(tr, t1), bl.lerp(tl, t1), c0, c0, white, white)
	rv.quad(rv.body, dir, tl, tr, lr_b, ll_b, white, white, dk, dk)
	rv.quad(rv.body, -side, bl, tl, ll_b, bl_b, white, white, dk, dk)
	rv.quad(rv.body, side, br, tr, lr_b, br_b, white, white, dk, dk)
	rv.quad(rv.body, -dir, bl, br, br_b, bl_b, white, white, dk, dk)
	rv.quad(rv.body, Vector3.DOWN, bl_b, br_b, lr_b, ll_b, dk, dk, dk, dk)
	var tb := 1.0 - RampVisual.CAP_RUN / run
	var lift := Vector3.UP * RampVisual.CAP_LIFT
	rv.stripes(rv.cap, Vector3.UP, bl.lerp(tl, tb) + lift, br.lerp(tr, tb) + lift,
		tl + lift, tr + lift)
	var fwd := dir * RampVisual.CAP_LIFT
	var drop := Vector3.UP * 0.4
	rv.quad(rv.cap, dir, tl + fwd, tr + fwd, tr - drop + fwd, tl - drop + fwd)
	_ramp_emit(rv, col_mesh, "ChannelKicker", on_wood)

	var kicker := FlyoffKicker.new()
	kicker.name = "Trambulina_%s" % String(ch.get("label", "canal"))
	kicker.launch_factor = CHANNEL_JUMP_FACTOR
	kicker.launch_max = CHANNEL_JUMP_MAX
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(hw * 2.0, 2.6, 3.0)
	shape.shape = box
	kicker.add_child(shape)
	# Transformarea INAINTE de add_child, ca la pod si la tren.
	kicker.transform = Transform3D(Basis.looking_at(dir, Vector3.UP),
		lip - dir * 1.2 + Vector3.UP * (CHANNEL_JUMP_HEIGHT + 0.9)
			- global_position)
	add_child(kicker)


## Unde stau pilonii podului si cat de jos e fundul sub fiecare.
##
## Statiile se aleg PE SOSEA, mergand din punct copt in punct copt pana la
## PIER_STEP metri de precedenta, si abia apoi se trec in spatiul podului. Nu se
## insira pe axa locala a podului: aia e o dreapta, iar soseaua se curbeaza —
## pe Okinawa, la 35 m de gol, un pilon asezat pe axa ar fi iesit de sub drum.
##
## Cotele terenului vin din `ground_y` din acelasi motiv ca la `_rail_ground_drop`:
## e sursa unica pentru tot ce se aseaza pe sol, si sta in sampler.
func _channel_piers(ch: Dictionary, to_local_xf: Transform3D) -> Array[Vector4]:
	var out: Array[Vector4] = []
	var n := baked.size()
	var ci: int = ch["index"]
	var steps: int = ch["steps"]
	var reach := float(ch["water_half"]) + float(ch["bank"]) * 0.5
	var step := LiftBridgeHazard.PIER_STEP
	for dir: int in [-1, 1]:
		# Se pleaca de la BUZA, nu de la mijlocul podului: prima deschidere se
		# masoara de la marginea golului, ca la orice pod.
		var i := ci + dir * steps
		var last := baked[((i % n) + n) % n]
		var total := 0.0
		var since := 0.0
		while total < reach:
			i += dir
			var p := baked[((i % n) + n) % n]
			var seg := p.distance_to(last)
			total += seg
			since += seg
			last = p
			if since < step:
				continue
			since = 0.0
			var drop := p.y - _sampler.ground_y(p.x, p.z)
			var local := to_local_xf * p
			out.append(Vector4(local.x, local.y, local.z, drop))
	return out


## Cat de jos e terenul sub linia ferata, pala cu pala.
##
## Esantionat AICI, nu in hazard: `ground_y` e sursa unica pentru tot ce se
## aseaza pe sol si sta in sampler, iar TrainHazard e o scena de sine statatoare
## care n-are (si n-ar trebui sa aiba) acces la traseu. Aceeasi separare ca la
## `half_rail`, care se calculeaza tot aici.
##
## Pasul e cel al palelor, nu al traverselor: o pala la 7.2 m se sprijina oricum
## pe cota masurata sub ea, iar un profil de 100 de esantioane ar fi 100 de
## apeluri `ground_y` (fiecare o suma ponderata peste traseu) pentru o structura
## de 25 de palei.
func _rail_ground_drop(origin: Vector3, dir: Vector3,
		half_rail_m: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var step := TrainHazard.TRESTLE_BENT_STEP
	var d := -half_rail_m
	while d <= half_rail_m + 0.001:
		var q := origin + dir * d
		out.append(origin.y - _sampler.ground_y(q.x, q.z))
		d += step
	return out


## Cel mai apropiat index cu curbura mica, in raza data. Daca nu exista, il
## intoarce pe cel primit — mai bine o trecere intr-un viraj decat niciuna.
func _calm_index_near(idx: int, radius_m: float) -> int:
	var n := baked.size()
	var spacing := _dists[n] / float(n)
	var steps := int(radius_m / spacing)
	for offset in range(0, steps):
		for sign_i: int in [1, -1]:
			var i := ((idx + offset * sign_i) % n + n) % n
			if _sampler.curvature_at(i) < TrackSideSampler.APEX_CURVATURE:
				return i
	return idx


## Cat de lunga poate fi sina inainte sa dea peste alta bucla a pistei.
##
## Doua praguri, nu unul. Prima versiune lua minimul peste AMBELE directii si
## iesea o sina de 25 m — pe interiorul unei curbe soseaua revine repede, iar
## restrictia de acolo taia si capatul dinspre desertul gol. Acum interiorul e
## limitat separat, iar exteriorul isi ia lungimea intreaga.
##
## MIN_RAIL nu e arbitrar: garnitura MASURATA are 42.3 m (locomotiva + tender +
## 3 vagoane, sonda de geometrie pe train.glb), deci sub atat trenul n-ar avea de
## unde sa intre in cadru. Daca se mai adauga un vagon, cifra asta se verifica din
## nou. Sina e doar geometrie, fara coliziune — daca trece pe langa alta bucla a
## pistei nu strica nimic, doar arata ciudat.
func _rail_reach(origin: Vector3, dir: Vector3, max_len: float,
		clearance: float) -> float:
	const MIN_RAIL := 46.0
	var reach := max_len
	var step := 6.0
	var d := clearance
	while d < max_len:
		for sign_f: float in [1.0, -1.0]:
			var probe := origin + dir * d * sign_f
			if _sampler.clearance_at(probe) < clearance:
				reach = minf(reach, d - step)
		d += step
	return maxf(reach, MIN_RAIL)


## Deviatorul: bariera oblica ancorata pe o margine, care taie drumul in
## diagonala si te trimite pe cealalta banda.
func _build_deflector(frac: float, side_sign: float = 1.0,
		spec: Dictionary = {}) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var dir := (baked[(idx + 1) % n] - baked[idx]).normalized()
	var deflector := DeflectorHazard.new()
	deflector.road_half_width = half_width
	deflector.side_sign = side_sign
	# Din ce e facuta bariera: ce cere nodul, altfel obiectul temei, altfel
	# lama alba cu dungi de dinainte (#244). Fiecare lume are alt lucru cazut
	# peste drum — un trunchi pe insula, un bolovan in canion.
	var model_path := String(spec.get("model",
		theme_flag("deflector_model", "")))
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		deflector.model_scene = load(model_path)
		deflector.model_node = String(spec.get("model_node",
			theme_flag("deflector_node", "")))
		deflector.model_scale = float(spec.get("scale",
			theme_flag("deflector_scale", 1.0)))
		deflector.tri_class = String(spec.get("tri_class",
			theme_flag("deflector_class", theme_flag("rock_class", ""))))
	# looking_at: -Z pe sensul cursei, deci +X = marginea din dreapta.
	deflector.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), baked[idx])
	add_child(deflector)

## Zona de fly-off: o CREASTA peste toata latimea soselei, pusa inaintea unui
## viraj. Nu are linie sigura — aici sare toata pista, alegerea e cat de tare
## intri: prea incet si doar treci peste, prea tare si zbori pe langa viraj,
## in nisipul de dedesubt (de unde te repune plasa de siguranta).
func _build_flyoff(frac: float) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var spacing := _dists[n] / float(n)
	var steps := maxi(2, int(FLYOFF_RISE_LEN / spacing))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Vizualul (issue #610): volum inchis in stilul temei, in paralel cu mesh-ul
	# de coliziune (care ramane exact cel de dinainte).
	var rv := RampVisual.new()
	var white := Color.WHITE
	var dk := RampVisual.shade(RampVisual.AO)
	var lift := Vector3.UP * RampVisual.CAP_LIFT
	var cap_steps := maxi(1, int(RampVisual.CAP_RUN / spacing))
	for k in steps:
		var i := (idx + k) % n
		var j := (idx + k + 1) % n
		# exponent > 1 = panta creste spre buza (rampa de trambulina, nu cocoas)
		var h0 := FLYOFF_HEIGHT * pow(float(k) / float(steps), 1.35)
		var h1 := FLYOFF_HEIGHT * pow(float(k + 1) / float(steps), 1.35)
		var s0 := _side_at(i) * width_at_index(i)
		var s1 := _side_at(j) * width_at_index(j)
		var l0 := baked[i] - s0 + Vector3.UP * h0
		var r0 := baked[i] + s0 + Vector3.UP * h0
		var l1 := baked[j] - s1 + Vector3.UP * h1
		var r1 := baked[j] + s1 + Vector3.UP * h1
		# fata de rulare
		st.add_vertex(l0); st.add_vertex(r0); st.add_vertex(l1)
		st.add_vertex(r0); st.add_vertex(r1); st.add_vertex(l1)
		var gl0 := _ramp_foot(baked[i] - s0, i)
		var gr0 := _ramp_foot(baked[i] + s0, i)
		var gl1 := _ramp_foot(baked[j] - s1, i)
		var gr1 := _ramp_foot(baked[j] + s1, i)
		rv.quad(rv.body, Vector3.UP, l0, r0, r1, l1)
		rv.quad(rv.body, -s0, l0, l1, gl1, gl0, white, white, dk, dk)
		rv.quad(rv.body, s0, r0, r1, gr1, gr0, white, white, dk, dk)
		if k >= steps - cap_steps:
			rv.stripes(rv.cap, Vector3.UP, l0 + lift, r0 + lift, l1 + lift, r1 + lift)
		# flancurile, coborate pe asfalt — altfel creasta se vede pe dedesubt
		for pair: Array in [[l0, l1, -s0, -s1], [r0, r1, s0, s1]]:
			var b0: Vector3 = baked[i] + (pair[2] as Vector3)
			var b1: Vector3 = baked[j] + (pair[3] as Vector3)
			st.add_vertex(pair[0]); st.add_vertex(b0); st.add_vertex(pair[1])
			st.add_vertex(b0); st.add_vertex(b1); st.add_vertex(pair[1])
	# Buza: cadere VERTICALA pana la asfalt, ca la rampele pistei. Cu o
	# coborare lina masina ar ramane lipita de panta (floor snap) si creasta ar
	# fi doar o denivelare — desprinderea trebuie sa fie o muchie.
	var last := (idx + steps) % n
	var sl := _side_at(last) * width_at_index(last)
	var lip_l := baked[last] - sl
	var lip_r := baked[last] + sl
	var top_l := lip_l + Vector3.UP * FLYOFF_HEIGHT
	var top_r := lip_r + Vector3.UP * FLYOFF_HEIGHT
	st.add_vertex(top_l); st.add_vertex(top_r); st.add_vertex(lip_l)
	st.add_vertex(top_r); st.add_vertex(lip_r); st.add_vertex(lip_l)
	st.generate_normals()
	# Peretele buzei, pana sub drum; banda de buza peste marginea lui de sus.
	var fdir := (baked[(last + 1) % n] - baked[last]).normalized()
	var lip_lb := _ramp_foot(lip_l, last)
	var lip_rb := _ramp_foot(lip_r, last)
	rv.quad(rv.body, fdir, top_l, top_r, lip_rb, lip_lb, white, white, dk, dk)
	var fwd := fdir * RampVisual.CAP_LIFT
	var drop := Vector3.UP * 0.4
	rv.quad(rv.cap, fdir, top_l + fwd, top_r + fwd, top_r - drop + fwd, top_l - drop + fwd)
	_ramp_emit(rv, st.commit(), "FlyoffRamp")
	_build_flyoff_kicker(last)
	_build_flyoff_net(idx)

## Cutia de pe buza crestei care da viteza verticala (vezi FlyoffKicker: panta
## singura nu ridica un CharacterBody3D).
func _build_flyoff_kicker(idx: int) -> void:
	var n := baked.size()
	var dir := (baked[(idx + 1) % n] - baked[idx]).normalized()
	var kicker := FlyoffKicker.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width_at_index(idx) * 2.0, 2.6, 3.0)
	shape.shape = box
	kicker.add_child(shape)
	kicker.transform = Transform3D(Basis.looking_at(dir, Vector3.UP),
		baked[idx] - dir * 1.2 + Vector3.UP * (FLYOFF_HEIGHT + 0.9))
	add_child(kicker)

## Plasa de repunere a viaductului: o cutie sub fiecare tablier declarat in
## [method _viaduct_ravines]. SeaRespawn incepe abia la 1.2 m sub apa, dar o
## cadere de pe tablier se poate opri pe bancul de mal de langa fusta
## (teren la 0.9-2 m; masurat cu ProbeRace pe Chongqing: masini intepenite
## 25 s la frac 0.547, y intre -4 si 0, deasupra plasei marii si fara drum
## inapoi pe tablier). Aceeasi idee ca _build_flyoff_net: plafonul se ia din
## cel mai jos punct de tablier al ferestrei, minus o marja — cine conduce pe
## pod nu il atinge, cine a cazut sub buza lui e prins oriunde ar ateriza.
func _build_viaduct_nets() -> void:
	var n := baked.size()
	if n == 0:
		return
	var total: float = _dists[n] if _dists.size() > n else 0.0
	if total <= 0.0:
		return
	var rav := _ravines()
	for ri in _viaduct_ravines():
		if ri < 0 or ri >= rav.size():
			continue
		var r: Vector4 = rav[ri]
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var deck_min := INF
		for i in n:
			var f := _dists[i] / total
			var inside := (f >= r.x and f <= r.y) if r.x <= r.y 				else (f >= r.x or f <= r.y)
			if not inside:
				continue
			var p := baked[i]
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
			deck_min = minf(deck_min, p.y)
		if deck_min == INF:
			continue
		var top := deck_min - 1.6
		# Un tablier care SE AFUNDA (podul de franghie din Machu Picchu:
		# sageata pana la 2.65 m masurata cu 4 masini pe el) ar intra in plasa
		# cu masinile pe el. Fiecare hazard din fereastra rapei care declara
		# `net_ceiling_drop()` coboara plafonul cu atat.
		for node in _net_drop_nodes():
			var p := to_local((node as Node3D).global_position)
			var ci := 0
			var best := INF
			for i in n:
				var d := p.distance_squared_to(baked[i])
				if d < best:
					best = d
					ci = i
			var f := _dists[ci] / total
			var inside := (f >= r.x and f <= r.y) if r.x <= r.y 				else (f >= r.x or f <= r.y)
			if inside:
				top = minf(top, deck_min - 1.6 - float(node.call("net_ceiling_drop")))
		var bottom := top - 25.0
		var zone := RespawnZone.new()
		zone.name = "ViaductNet%d" % ri
		zone.backoff_m = _viaduct_net_backoff(ri)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var margin := _viaduct_net_margin()
		box.size = Vector3(hi.x - lo.x + margin * 2.0,
			top - bottom, hi.y - lo.y + margin * 2.0)
		shape.shape = box
		zone.add_child(shape)
		zone.position = Vector3((lo.x + hi.x) * 0.5, (top + bottom) * 0.5,
			(lo.y + hi.y) * 0.5)
		add_child(zone)

## Cat dincolo de amprenta XZ a tablierului se intinde plasa viaductului.
const VIADUCT_NET_MARGIN: float = 45.0

## Marja plasei, pe pista. Implicit [constant VIADUCT_NET_MARGIN]. O pista cu un
## tablier IN AER langa propria rampa de urcare (Kyoto: puntea scenei la +32,
## rampa C1 la +23..+27 la 40 m de ea) o coboara, altfel plasa prinde si soseaua
## de langa tablier: masurat cu ProbeRace pe Track18, toate cele 8 masini erau
## repuse la 0.239, pe asfalt, cu 33 m/s, de `ViaductNet0`.
func _viaduct_net_margin() -> float:
	return VIADUCT_NET_MARGIN

## Cat de departe INAPOI repune plasa viaductului `ri` (m). Implicit 16. Un
## viaduct care poarta o SARITURA (Kyoto, scena Kiyomizu) cere elan: repusa cu
## 16 m inainte de buza si cu 9 m/s, masina nu mai ajunge la viteza de
## trecere, cade iar si bucla tine toata cursa (masurat cu ProbeRace pe Track18:
## 185 de repuneri intr-o cursa, autobuzul 83). Aceeasi cifra si acelasi motiv
## ca [constant CHANNEL_FALL_BACKOFF].
func _viaduct_net_backoff(_ri: int) -> float:
	return 16.0

## Nodurile (Node3D) care cer plasei de viaduct un plafon mai jos.
func _net_drop_nodes() -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd != self and nd is Node3D and nd.has_method("net_ceiling_drop"):
			out.append(nd)
		for c in nd.get_children():
			stack.append(c)
	return out

## Plasa de siguranta a unei creste: un volum plat de nisip, mult SUB sosea,
## in jurul zonei de aterizare. Plafonul se calculeaza din cea mai joasa
## bucata de sosea aflata in amprenta, minus o marja — asa nu poate prinde pe
## cineva care conduce normal, indiferent de forma pistei.
func _build_flyoff_net(idx: int) -> void:
	var n := baked.size()
	var spacing := _dists[n] / float(n)
	var center := baked[(idx + int(40.0 / spacing)) % n]
	var half_extent := FLYOFF_NET_EXTENT * 0.5
	var lowest_road := 1e9
	for i in n:
		if absf(baked[i].x - center.x) <= half_extent \
				and absf(baked[i].z - center.z) <= half_extent:
			lowest_road = minf(lowest_road, baked[i].y)
	# Relativ la sosea, nu absolut. Cu terenul care urmareste drumul, o podea la
	# -25 fix nu mai inseamna nimic: pe o portiune inaltata plasa ar ramane
	# ingropata sub nisip, iar pe una joasa ar inghiti masini care conduc normal.
	var top := lowest_road - FLYOFF_NET_CEILING_DROP
	var bottom := lowest_road - FLYOFF_NET_FLOOR_DROP
	# Garda de build: un fly-off fara rapa sub el arunca masina pe nisip, iar
	# plasa nu se declanseaza niciodata. Prinde orice pista unde cineva adauga
	# un fly-off si uita rapa.
	if _sampler.max_ravine_depth() <= FLYOFF_NET_CEILING_DROP + 4.0:
		push_warning(("Fly-off la indexul %d fara rapa suficienta: " +
			"plasa de respawn ramane ingropata. Vezi _ravines().") % idx)
	var zone := RespawnZone.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(FLYOFF_NET_EXTENT, top - bottom, FLYOFF_NET_EXTENT)
	shape.shape = box
	zone.add_child(shape)
	zone.position = Vector3(center.x, (top + bottom) * 0.5, center.z)
	add_child(zone)

## Materialul flat pentru o culoare (si optional o textura), refolosit intre
## apeluri. Doua mesh-uri de aceeasi culoare = acelasi material = un draw call
## in loc de doua. De aceea variatiile aleatoare de nuanta sunt CUANTIFICATE in
## cateva trepte peste tot: o nuanta continua per instanta ar face cache-ul inutil.
## Materialul CAROSABILULUI, pentru suprafetele de condus construite de
## hazarde (pasajul rotativ isi face singur tablierul si ocolul).
##
## [b]De ce exista.[/b] Un hazard care emite prin `PaletteBox` primea
## `Palette.world_material()` — materialul triplanar al LUMII, adica piatra.
## Pe Chongqing asta se vedea exact asa cum a raportat dezvoltatorul: tablierul
## pasajului iesea negru si ondulat langa o sosea neteda albastru-gri, deci se
## citea ca o gaura in carosabil, nu ca drum. Nicio schimbare de SLOT nu putea
## sa repare asta: slotul da culoarea, dar tiparul de suprafata venea din alta
## textura.
##
## [b]Nu costa un material in plus[/b] — si asta e conditia ca sa fie voie.
## `_flat_material` e cache-uit pe (culoare, texturi, finisaj), iar cererea de
## aici trece exact aceleasi valori ca soseaua: se intoarce ACELASI obiect.
## Garda numara materiale, si numarul nu se misca.
## Sablonul de material al carosabilului cu stingere; se duplica per pista.
var _road_fade_mat: ShaderMaterial


## Carosabilul cu granulatie care se stinge cu distanta. Vezi
## road_detail_fade.gdshader pentru de ce nu se poate cere din StandardMaterial3D.
func _road_fade_material(color: Color, micro: String, macro: String,
		rough: float, spec: float, force_sand: bool = false) -> ShaderMaterial:
	if _road_fade_mat == null:
		_road_fade_mat = ShaderMaterial.new()
		_road_fade_mat.shader = load(
			"res://assets/shaders/road_detail_fade.gdshader")
	var rm := _road_fade_mat.duplicate() as ShaderMaterial
	# Aceeasi impartire la media macro ca in `road_material`: cele doua straturi
	# se inmultesc, deci culoarea de baza trebuie ridicata ca produsul sa cada
	# pe tenta ceruta.
	var macro_mean := ASPHALT_MACRO_MEAN
	if road_surface == "snow":
		macro_mean = SNOW_MACRO_MEAN
	elif road_is_loose() or force_sand:
		macro_mean = SAND_MACRO_MEAN
	rm.set_shader_parameter("base_color", Color(color.r / macro_mean,
		color.g / macro_mean, color.b / macro_mean))
	rm.set_shader_parameter("micro_tex", _tex(micro))
	rm.set_shader_parameter("macro_tex", _tex(macro))
	rm.set_shader_parameter("roughness_v", rough)
	rm.set_shader_parameter("specular_v", spec)
	return rm


## Materialul fasiilor de pamant ale unei bucle cu asfalt (`_dirt_ranges`).
##
## Nu e un material nou ca CONCEPT: e exact cel pe care l-ar primi soseaua daca
## toata pista ar fi `road_surface = "dirt"` — acelasi shader cu stingere
## (`_road_fade_material`), aceleasi texturi de nisip, fara luciu, aceeasi
## culoare (`dirt_road_color`, deci `dirt_road_tint` din tema), cu aceeasi
## impartire la media macro-ului. Costul pe garda de materiale e UNUL, si
## doar pe pistele care declara intervale. `road_material()` de mai jos NU e
## calea asta: il cere doar RotatingSpanHazard (podul rotitor), soseaua
## propriu-zisa trece prin `_build_road`.
func _dirt_road_material() -> ShaderMaterial:
	var base := dirt_road_color()
	var color := Color(base.r / SAND_MACRO_MEAN, base.g / SAND_MACRO_MEAN,
		base.b / SAND_MACRO_MEAN)
	return _road_fade_material(color,
		"res://assets/textures/surface_sand.png",
		"res://assets/textures/surface_sand_macro.png", 1.0, 0.0, true)


func road_material() -> Material:
	var base := asphalt_color()
	var macro_mean := ASPHALT_MACRO_MEAN
	if road_surface == "snow":
		base = SNOW_ROAD_COLOR
		macro_mean = SNOW_MACRO_MEAN
	elif road_is_loose():
		base = dirt_road_color()
		macro_mean = SAND_MACRO_MEAN
	var color := Color(base.r / macro_mean, base.g / macro_mean,
		base.b / macro_mean)
	var micro := "res://assets/textures/surface_asphalt.png"
	var macro := "res://assets/textures/surface_asphalt_macro.png"
	var rough := 0.82
	var spec := 0.3
	if road_surface == "snow":
		micro = "res://assets/textures/surface_snow.png"
		macro = "res://assets/textures/surface_snow_macro.png"
		rough = 1.0
		spec = 0.0
	elif road_is_loose():
		micro = "res://assets/textures/surface_sand.png"
		macro = "res://assets/textures/surface_sand_macro.png"
		rough = 1.0
		spec = 0.0
	# DRUMUL DE PAMANT trece pe shader-ul terenului, ca sa capete ATENUAREA
	# petelor cu distanta. Runda 6, cererea (4): dala "nu se atenueaza cu
	# distanta si e aceeasi pe nisip, pe drum si pe acostament".
	#
	# Nisipul de langa drum o primise deja (terrain_splat ruleaza acolo), dar
	# soseaua e StandardMaterial3D — si StandardMaterial3D nu are cum: nu exista
	# knob de "slabeste detaliul cu distanta", iar `distance_fade` stinge
	# OBIECTUL, nu stratul. Rezultatul, vazut in captura de dupa prima reparatie:
	# nisipul se linistea spre orizont si drumul ramanea la fel de patat pana in
	# punctul de fuga, deci defectul se muta, nu disparea — si iesea si o
	# NEPOTRIVIRE intre doua suprafete care inainte macar se potriveau.
	#
	# Acelasi shader, deci ZERO materiale in plus la numaratoare pe axa care
	# conteaza (`probe_decor` numara materiale distincte; asta e unul singur,
	# partajat de toate segmentele de sosea). Perechea "iarba" primeste tot
	# texturile de nisip: `COLOR.a` e 0 pe sosea, deci a doua pereche nu e
	# niciodata amestecata — exista doar fiindca shader-ul cere patru uniforme.
	if road_is_loose():
		if _loose_road_mat == null:
			var sm := ShaderMaterial.new()
			sm.shader = load("res://assets/shaders/terrain_splat.gdshader")
			var mt := _tex(micro)
			var mc := _tex(macro)
			sm.set_shader_parameter("sand_micro", mt)
			sm.set_shader_parameter("sand_macro", mc)
			sm.set_shader_parameter("grass_micro", mt)
			sm.set_shader_parameter("grass_macro", mc)
			# Culoarea nu mai vine din `albedo_color` (shader-ul n-are asa ceva),
			# ci se INMULTESTE in vertex color. Vertecsii soselei poarta deja
			# nuanta de uzura, deci se compune acolo — vezi `_road_tint`.
			_loose_road_mat = sm
		return _loose_road_mat
	return _flat_material(color, _tex(micro), rough, spec,
		BaseMaterial3D.CULL_BACK, _tex(macro))


func _flat_material(color: Color, texture: Texture2D = null,
		roughness: float = 1.0, specular: float = 0.5,
		cull: BaseMaterial3D.CullMode = BaseMaterial3D.CULL_DISABLED,
		macro_texture: Texture2D = null,
		grazing: bool = false) -> StandardMaterial3D:
	# `grazing` intra in CHEIE: altfel prima varianta ceruta a unei combinatii
	# ramane in cache si a doua o primeste pe a ei, tacut.
	var key := "%s|%s|%.2f|%.2f|%d|%s|%d" % [color.to_html(true),
		texture.resource_path if texture != null else "", roughness, specular,
		cull, macro_texture.resource_path if macro_texture != null else "",
		1 if grazing else 0]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if texture != null:
		mat.albedo_texture = texture
	# A DOUA SCARA, pe UV2 — mecanica pe care terenul o avea de la inceput, iar
	# soseaua nu. O suprafata mare are nevoie de amandoua: granulatia (UV1, o
	# repetitie la ~3.5 m) da materialul sub roti, petele lente (UV2, ~45 m) rup
	# tiparul de repetitie pe care ochiul il prinde imediat pe sute de m².
	# Cele doua se INMULTESC, deci mediile lor se inmultesc si ele — vezi nota
	# despre pastrarea produsului din process_class_textures.surfaces().
	if macro_texture != null:
		mat.detail_enabled = true
		mat.detail_albedo = macro_texture
		mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	# MIPMAP-uri. Fara linia asta materialul ramane pe filtrul implicit al lui
	# Godot (LINEAR, FARA mipmaps), si atunci textura se esantioneaza la mip 0
	# la orice distanta: granulatia isi pastreaza contrastul pana la orizont.
	#
	# Asta era, masurat, unul dintre cele doua semne cele mai tari ca imaginea e
	# decor de joc — critica oarba a numit exact simptomul, „pestritul nu se
	# atenueaza cu distanta". Masurat pe cadrul judecat, deviatia de luminanta pe
	# fasii de carosabil: 14.1 aproape si 16.4 departe, adica nu scade deloc, ba
	# creste (aliasing pe pixeli tot mai mici). Pe o suprafata reala contrastul
	# de granulatie trebuie sa TINDA LA ZERO cu distanta.
	#
	# Fisierele .import aveau deja `mipmaps/generate=true`: mipmap-urile existau
	# si nu erau folosite niciodata. Singurul loc unde filtrul era cerut explicit
	# era soseaua de gheata (`_ice_road_material`), deci exact o suprafata din
	# toata pista se vedea corect.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = roughness
	mat.metallic_specular = specular
	# FILTRARE ANIZOTROPA pe suprafetele mari privite RAZANT (runda 31).
	#
	# Masurat, nu presupus. Metrica `umbre_silueta` raporta pe carosabil muchii
	# 8.2% pe orizontala fata de 19.7% pe verticala, iar nota rundei punea vina
	# pe "dungile verticale ale dalei". Captura arata insa exact pe dos: dala e
	# izotropa la sursa (surface_sand 0.002, surface_asphalt 0.022, detail_rock
	# 0.01, detail_tuff 0.03 — toate masurate), iar granulatia de pe ecran e
	# intinsa ORIZONTAL. Deci nu venea nici din textura, nici din UV (care sunt
	# deja patrate: `tile` 3.5 m pe ambele axe, vezi _build_road).
	#
	# Vine din MIP-uri. La incidenta razanta un texel acopera multi pixeli pe
	# verticala si putini pe orizontala; filtrarea trilineara alege un singur
	# nivel de mip pentru ambele axe, deci netezeste de-a lungul directiei
	# comprimate si lasa detaliu pe cealalta — adica intinde un tipar izotrop in
	# dungi orizontale. E aceeasi familie de fenomen cu nota din
	# terrain_splat.gdshader despre selectorul de mip la incidenta razanta.
	#
	# Cu filtrare anizotropa GPU-ul esantioneaza de-a lungul axei comprimate:
	# masurat pe acelasi cadru, cu umbrele stinse ca sa izolam suprafata,
	# anizotropia 0.55 -> 0.30; cu umbrele aprinse 0.41 -> 0.26.
	#
	# Se pune DOAR unde textura chiar se vede razant (sosea, teren, umeri): pe
	# mobil esantionarea anizotropa costa banda de memorie, si n-are ce cauta pe
	# fete privite frontal.
	if grazing:
		mat.texture_filter = \
			BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Vertex color = AO/gradient copt de builder. Mesh-urile care nu emit COLOR
	# raman pe alb (1,1,1), deci inmultirea e identitate — zero regresie pe
	# apelantii care nu stiu de el.
	mat.vertex_color_use_as_albedo = true
	# CULL_DISABLED ramane default-ul (winding arbitrar pe multe mesh-uri
	# procedurale), dar suprafetele mari cu winding cunoscut (sosea, umeri)
	# cer CULL_BACK: fiecare pixel rasterizat o singura data, nu de doua ori —
	# fill rate-ul e constrangerea reala pe mobil.
	mat.cull_mode = cull
	_mat_cache[key] = mat
	return mat


func _add_mesh_with_collision(mesh: ArrayMesh, color: Color,
		texture: Texture2D = null, roughness: float = 1.0,
		specular: float = 0.5,
		cull: BaseMaterial3D.CullMode = BaseMaterial3D.CULL_DISABLED,
		collision_mesh: ArrayMesh = null,
		macro_texture: Texture2D = null,
		visible_mesh: bool = true,
		override_material: Material = null,
		body_name: String = "",
		grazing: bool = false) -> void:
	# visible_mesh = false: doar fizica, fara desen. Zidul exterior pe pistele
	# care nu vor panglica vizibila ramane totusi zid — altfel se deschide
	# marginea buclei (pe Okinawa, direct in mare).
	if visible_mesh:
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		# override_material: pentru suprafetele care au nevoie de shader
		# propriu (soseaua de zapada cu masca de uzura), in locul materialului
		# standard din cache.
		inst.material_override = override_material if override_material != null \
			else _flat_material(color, texture, roughness,
				specular, cull, macro_texture, grazing)
		add_child(inst)
	var body := StaticBody3D.new()
	# NUMELE nu e cosmetica: ProbeLaneClear raporteaza blocajele pe nume, iar un
	# "@StaticBody3D@248" costa de fiecare data o sonda separata ca sa afli ce
	# constructor l-a facut — si indicele se SCHIMBA la orice geometrie adaugata
	# inaintea lui, deci nici notat intr-un raport nu ramane valabil.
	if body_name != "":
		body.name = body_name
	var shape := CollisionShape3D.new()
	# collision_mesh separat cand vizualul nu trebuie sa fie si fizica: soseaua
	# cambrata ruleaza pe fasia plata veche, ca feel-ul sa ramana identic.
	var col_source := collision_mesh if collision_mesh != null else mesh
	var tri := col_source.create_trimesh_shape() as ConcavePolygonShape3D
	# Trimesh-urile sunt implicit UNILATERALE; fara asta masina cade prin
	# asfalt ca printr-o plasa (winding-ul nostru e arbitrar).
	tri.backface_collision = true
	shape.shape = tri
	body.add_child(shape)
	add_child(body)

## Linia de start in sah: doua randuri de patrate alb/negru peste asfalt.
func _build_start_line() -> void:
	var white := SurfaceTool.new()
	white.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := SurfaceTool.new()
	black.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir := start_direction()
	var side := _side_at(0)
	var cols := 8
	var cell_w := width_at_index(0) * 2.0 / float(cols)
	var cell_l := 1.6
	var lift := Vector3.UP * 0.05 # putin peste asfalt, contra z-fighting
	for row in 2:
		for col in cols:
			var origin := baked[0] + lift \
				+ dir * (float(row) * cell_l) \
				+ side * (-width_at_index(0) + float(col) * cell_w)
			var st := white if (row + col) % 2 == 0 else black
			var a := origin
			var b := origin + side * cell_w
			var c := origin + dir * cell_l
			var d := origin + side * cell_w + dir * cell_l
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)
	white.generate_normals()
	black.generate_normals()
	_add_visual_mesh(white.commit(), Color(0.95, 0.95, 0.95))
	_add_visual_mesh(black.commit(), Color(0.08, 0.08, 0.08))

## Borduri rosu-alb pe marginile virajelor stranse — citesti pista de departe.
## Latimea MINIMA a benzii de praf dintre asfalt si nisip.
const SHOULDER_WIDTH: float = 1.3

## Panta maxima a umarului, in grade. Peste ea banda se LATESTE pana coboara
## destul de lin.
##
## 25° si nu 45° (unghiul de la care Godot declara un plan "perete"): la limita
## teoretica masina se catara doar cu botul si viteza potrivite, iar o
## reintrare pe drum nu are voie sa fie o manevra de indemanare. Vezi de ce
## exista panta asta in _build_shoulders.
const SHOULDER_MAX_SLOPE_DEG: float = 25.0
## Cat de lat poate ajunge umarul cand nisipul e mult sub asfalt. 4 m acopera si
## treapta cea mai mare masurata pe Dunele (1.1 m pe creasta); dincolo de atat
## nu mai e umar de drum, e rambleu, si atunci e o decizie de pista, nu un racord.
const SHOULDER_MAX_WIDTH: float = 4.0
## Cat de mult trece marginea exterioara a umarului PE SUB teren.
##
## Fara ea, banda si nisipul se termina cap la cap si orice nepotrivire de
## cativa centimetri (coarda umarului e la ~3 m, a terenului la ~8 m) redevine
## un prag. Ingropata, cele doua suprafete se INTERSECTEAZA: masina merge pe cea
## de deasupra, care se schimba continuu, deci nu exista treapta nicaieri.
const SHOULDER_SINK: float = 0.10

## Cat poate cobori marginea exterioara a umarului SUB cota asfaltului.
##
## Umarul e prin contract o RAMPA de reintrare pe drum: maxim 4 m lat, maxim 25°
## (vezi SHOULDER_MAX_SLOPE_DEG). La 4 m si 25° coborarea maxima cinstita e
## ~1.9 m; peste atat suprafata nu mai e rampa, e o perdea aproape verticala.
##
## Pana aici marginea exterioara se punea NECONDITIONAT la cota terenului. Acolo
## unde drumul trece peste un GOL — gura stancii scobite de pe Cappadocia —
## "terenul" e podeaua scobiturii, cu 38 m mai jos: umarul platoului de iesire
## (y~49) cobora pana la ~11 m pe 4 m orizontali, adica un zid de pietris de 38 m
## atarnat peste gura stancii. Prin el treceau AMANDOUA spirele elicei (y=19 si
## y=37), iar masinile intrau frontal in el la frac ~0.80: 50+ izbituri in
## pereti, viteza de la 30 m/s la 2, cursa nu se termina. Sondele laterale nu-l
## vedeau — se masura langa masina, nu INAINTEA ei (vezi memoria
## `masoara-inainte-nu-langa`).
##
## 2.5 m lasa loc treptei reale masurate pe Dunele (1.1 m) plus marja, si taie
## perdeaua inainte sa devina zid. Ce ramane dedesubt e treaba terenului sau a
## fustei de sosea, nu a umarului.
##
## A DOUA OARA. Plafonul a fost pus in 8c20fdb, pe ramura de traseu, si a fost
## PIERDUT la merge-ul f1b04e9: rezolvarea a luat track.gd intreg de pe ramura de
## arta, care era mai veche decat reparatia. Celelalte doua bucati ale aceleiasi
## reparatii (raza lui TerrainHollow in Track13.tscn si documentatia din
## terrain_hollow.gd) au supravietuit, fiind in alte fisiere — de aia pista arata
## reparata si tot nu se conducea. Nicio runda de arta nu a atins constanta asta;
## a sters-o un merge. Daca dispare iar, cauta intai in rezolvarile de merge, nu
## in commit-urile de arta, si ruleaza ProbeLaneClear inainte de merge, nu dupa.
const SHOULDER_MAX_DROP: float = 2.5

## De la ce gol sub marginea exterioara a umarului se coboara o FUSTA verticala
## pana in teren, si cat intra ea in sol.
##
## Plafonul de mai sus lasa banda la 2.5 m sub asfalt; acolo unde terenul e si
## mai jos, intre ele ramanea AER, iar masina care parasea drumul cadea pe sub
## umar (Serengeti, serpentinele F: 4.56 m de gol la frac 0.690). Fusta nu
## schimba forma umarului si nici plafonul — doar inchide golul, ca sa nu mai
## existe "sub harta". 0.35 m e pragul de la care golul chiar inghite o roata
## (raza rotii ~0.33, memoria `suprafete-cu-goluri-si-praguri`).
const SHOULDER_SKIRT_MIN: float = 0.35
const SHOULDER_SKIRT_BITE: float = 0.6
## Peste atata cadere fusta NU se mai construieste.
##
## Masurat pe Track14: fusta se cere in 200 de puncte, cu maximul 21.05 m la
## frac 0.518. Un perete de pietris de 21 m nu e un racord, e decorul altcuiva —
## si e exact zidul pe care il interzice antetul lui SHOULDER_MAX_DROP. Peste
## plafon, golul e prea mare ca sa fie o treapta: acolo e relief, si se rezolva
## din teren (sau e o rapa declarata, unde prapastia e chiar subiectul).
## 6 m acopera serpentinele de pe Serengeti (3.4-4.6 m masurat) cu marja.
const SHOULDER_SKIRT_MAX: float = 6.0
## Fusta e in umbra: e un perete vertical sub banda, nu suprafata de rulare.
const INNER_SHADE_SKIRT := Color(0.58, 0.57, 0.56)


## Cati metri de sosea acopera o repetitie a texturii de umar.
##
## 5 m, si numarul asta e o LECTIE DE MIPMAP, nu o preferinta. Prima varianta a
## pus 1.8 m — cat scanarea reala a sursei, deci pietrele la marimea lor
## adevarata. Randat, banda a iesit perfect PLATA, desi sonda de materiale
## confirma si UV-uri corecte (u 0..0.72, v pana la 653) si textura legata.
##
## Cauza: umarul are 1.3 m latime si ocupa ~25 px pe ecran chiar in prim-plan.
## La o repetitie de 1.8 m ii revin ~15 texeli pe pixel, iar GPU-ul alege atunci
## un nivel de mipmap de 32x32 — adica media texturii, adica o culoare plata.
## Soseaua, cu aceleasi UV-uri patrate, se vede pentru ca e de zece ori mai
## lata pe ecran, deci ii revin ~2 texeli pe pixel.
##
## Regula generala de retinut: pe o suprafata INGUSTA, granulatia fina nu ajunge
## niciodata pe ecran, oricat de corecta ar fi textura. Ce supravietuieste e
## variatia de frecventa JOASA — de aia banda primeste si pete pe vertex color
## (SHOULDER_PATCH_*), care nu trec prin mipmap deloc.
const SHOULDER_TILE: float = 5.0

## Pe cati metri de tur creste umarul de la latimea lui la latimea de trotuar
## (cheia de tema `shoulder_width_zones`, vezi `_shoulder_width`).
const SHOULDER_ZONE_RAMP: float = 12.0

## PRAG DE UMAR la nivelul asfaltului, pe ferestre de tur: (frac_de_la,
## frac_pana_la, latime_m), pe ambele laturi. Gol (implicit) = umarul de
## pana acum, bit cu bit, pe orice pista.
##
## [b]De ce.[/b] Umarul obisnuit pleaca de la buza asfaltului si COBOARA imediat
## spre teren. In fantana din Jodhpur (Track17, C) terenul de langa drum e cu
## 0,3-0,5 m mai jos, iar pe stanga e chiar cornisa spre apa: masina iesita cu
## o roata de pe asfalt ramanea sub buza, cu marginea soselei ca perete la
## urcare (0,3 m e deja zid pentru o roata, memoria
## `suprafete-cu-goluri-si-praguri`), si aluneca de-a lungul ei in apa sau
## ramanea in debleu. Prin brief, spre apa nu exista parapet — deci nu se
## pune zid, se pune loc: o fasie PLATA, la cota asfaltului, de `latime_m`,
## de pe care iesi inapoi pe drum fara treapta. Abia dupa ea umarul obisnuit
## (cu plafonul lui de cadere si fusta) coboara spre teren sau spre apa.
##
## Fasia face parte din banda `Shoulders` (acelasi material, aceeasi
## coliziune), deci nu adauga nici material, nici corp nou. Nu e drum pentru
## `is_on_road`: pedeapsa de offroad ramane, doar ca acum iesirea e
## recuperabila. Capetele au rampa de [constant SHOULDER_ZONE_RAMP] m.
@export var level_shoulder_zones: Array[Vector3] = []

## Nuanta (vertex color, deci doar INTUNECA — memoria
## `surfacetool-clamp-vertex-color`) a pragului plat peste materialul umarului.
## Implicit = nuanta de contact a umarului obisnuit. Track17 o trage spre
## gresia roz a fantanii: pe strazi umarul e trotuar gri, in fantana pragul e
## piatra incintei.
@export var level_shoulder_tint: Color = Color(0.82, 0.82, 0.84)

## TROTUARUL PE O LATURA, la cota asfaltului, care e DRUM: (frac_de_la,
## frac_pana_la, latime_m, latura), latura +1 = dreapta sensului de mers, -1 =
## stanga, 0 = ambele. Fractia e de LUNGIME (`_dists[i] / total`, ca la
## `level_shoulder_zones`). Gol (implicit) = nimic schimbat, pe orice pista.
##
## [b]De ce.[/b] San Francisco (Track25, pasul 8d): intre carosabil si fatadele
## caselor fasia era teren (nisip). Decizia dezvoltatorului: trotuarul se
## conduce ca drumul. Mecanismul de tema (`shoulder_width_zones` +
## `shoulder_zones_are_road`, Jodhpur) nu se potriveste: e pe AMBELE laturi
## (pe SF casele stau adesea pe una singura) si e umarul care COBOARA spre
## teren, nu o placa la nivel. Asta e pragul plat de mai sus
## (`level_shoulder_zones`: aceeasi banda `Shoulders`, acelasi material, nicio
## coliziune noua), pe latura, si numarat de `is_on_road`.
##
## Capetele: rampa de [member paved_zone_ramp_m] m (0 = latimea plina pe tot
## punctul copt din fereastra, iar coborarea se face pe UN segment copt, ~3 m:
## generatorul pune capetele ferestrei pe punctele coapte pe care le vrea).
@export var paved_level_zones: Array[Vector4] = []
@export var paved_zone_ramp_m: float = 3.0
## Nuanta (vertex color, doar intuneca) a trotuarului si a bordurii de la
## buza: o fasie de [member paved_kerb_band_m] m mai deschisa marcheaza
## marginea carosabilului fara nicio treapta.
@export var paved_level_tint: Color = Color(0.82, 0.82, 0.84)
@export var paved_kerb_tint: Color = Color(1.0, 1.0, 1.0)
@export var paved_kerb_band_m: float = 0.0
## Treapta trotuarului peste buza asfaltului (m), cu fata verticala de bordura.
## 0 = la nivel (SF). Exista ca garda sa poata fi SABOTATA pe geometria reala
## (tools/probe_sf_trotuar.gd o ridica la 0,3 m si trebuie sa pice).
@export var paved_lift_m: float = 0.0
## Culoarea materialului trotuarului (albedo peste textura de umar a temei). Alpha 0 (implicit) =
## trotuarul sta in banda `Shoulders`, cu materialul ei. Altfel are plasa, materialul si corpul lui
## (`Trotuar`): +1 material. Pe SF umarul temei (CONCRETE x dala de beton, x 0,82 pe buza) iese
## maro-bej (~0,45 pe ecran), la fel de inchis ca nisipul; trotuarul cere beton DESCHIS fara sa
## schimbe umerii de pe restul pistei. Componente > 1 sunt voite: dala are media ~0,63.
@export var paved_level_color: Color = Color(0, 0, 0, 0)
## PLACI de pavaj in afara traseului (triunghiuri in coordonate de lume, cate trei puncte), desenate
## in plasa si corpul lor (`TrotuarCurte`, acelasi material ca `Trotuar`) cand pista ii da culoare
## (`paved_level_color`). NU sunt drum: `is_on_road` citeste doar `paved_level_zones`. Nascute pe SF
## (pasul 8e): curtea si ulita portii de la capatul strazii tramvaiului. Gol = nimic schimbat.
@export var paved_patches: PackedVector3Array = PackedVector3Array()


## Latimea pragului plat la un index (0 in afara ferestrelor), cu rampa
## neteda la capete. Vezi [member level_shoulder_zones]. Cu `side_sign` +-1 se
## adauga trotuarul de pe latura aceea (`paved_level_zones`); 0 (implicit) =
## doar pragurile pe ambele laturi, exact ca inainte.
func _level_shoulder_at(i: int, side_sign: float = 0.0) -> float:
	if level_shoulder_zones.is_empty() and paved_level_zones.is_empty():
		return 0.0
	var n := baked.size()
	var total := _dists[n] if _dists.size() > n else 0.0
	if total <= 0.0:
		return 0.0
	var frac := _dists[posmod(i, n)] / total
	var out := 0.0
	for z in level_shoulder_zones:
		var k := TrackSideSampler._ring_window(frac, z.x, z.y,
			SHOULDER_ZONE_RAMP / total)
		out = maxf(out, z.z * smoothstep(0.0, 1.0, k))
	if side_sign == 0.0:
		return out
	return maxf(out, _paved_level_at(i, side_sign))


## Latimea trotuarului pe latura (`paved_level_zones`) la un index; 0 in afara.
## Cache per (index, latura): `is_on_road` o cere de cateva ori pe cadru per masina.
var _pl_cache := PackedFloat32Array()
var _pl_n := -1

func _paved_level_at(i: int, side_sign: float = 0.0) -> float:
	if paved_level_zones.is_empty():
		return 0.0
	var n := baked.size()
	var total := _dists[n] if _dists.size() > n else 0.0
	if total <= 0.0:
		return 0.0
	if side_sign != 0.0:
		if _pl_n != n:
			_pl_n = n
			_pl_cache.resize(n * 2)
			for k in n:
				_pl_cache[k * 2] = _paved_level_raw(k, -1.0, n, total)
				_pl_cache[k * 2 + 1] = _paved_level_raw(k, 1.0, n, total)
		return _pl_cache[posmod(i, n) * 2 + (1 if side_sign > 0.0 else 0)]
	return _paved_level_raw(i, 0.0, n, total)


func _paved_level_raw(i: int, side_sign: float, n: int, total: float) -> float:
	var frac := _dists[posmod(i, n)] / total
	var out := 0.0
	for z in paved_level_zones:
		if side_sign != 0.0 and z.w != 0.0 and signf(z.w) != signf(side_sign):
			continue
		var k := TrackSideSampler._ring_window(frac, z.x, z.y,
			maxf(paved_zone_ramp_m, 0.0001) / total)
		out = maxf(out, z.z * smoothstep(0.0, 1.0, k))
	return out

## Cate trepte de nuanta au petele de praf si cat de tare bat.
## Cuantificate, ca sa nu inmulteasca materialele si ca sa citeasca a pete, nu a
## zgomot: doua bucati vecine cad des in aceeasi treapta si formeaza o pata lata.
const SHOULDER_PATCH_STEPS: int = 4
const SHOULDER_PATCH_DEPTH: float = 0.22
## Cati metri tine o pata. 7 m: destul cat sa se citeasca din mers ca petic de
## praf, prea putin cat sa devina o dunga lunga pe toata pista.
const SHOULDER_PATCH_LENGTH: float = 7.0

## Umarul soselei: o banda de praf de o parte si de alta a asfaltului.
##
## In imaginile de referinta asfaltul nu atinge NICIODATA nisipul direct — exista
## mereu o fasie de praf batatorit intre ele. Fara ea, marginea drumului e o
## taietura brusca intre doua culori, si citeste ca decupaj de hartie, nu ca drum
## construit de cineva prin desert.
##
## Banda e si RACORDUL FIZIC dintre asfalt si nisip, nu doar o culoare.
##
## Pana acum statea orizontala, la cota drumului, peste un teren care e cu 30 cm
## mai jos (TrackSideSampler.GROUND_DROP) — deci o clapa care plutea, iar sub ea
## soseaua ramanea un platou cu marginile verticale (fusta de 3 m din
## _build_road, cu coliziune). Un CharacterBody3D cu cutie n-are step-up in
## Godot: orice prag peste ~10 cm e perete. Masurat pe Dunele inainte de
## reparatie, 13 din 16 incercari de reintrare pe sosea esuau — iesisei de pe
## drum si ramaneai afara pana la repunere.
##
## Acum banda coboara de la buza asfaltului pana SUB suprafata reala a terenului
## si se lateste unde e nevoie ca panta sa ramana sub SHOULDER_MAX_SLOPE_DEG.
## Are coliziune proprie, deci e chiar rampa pe care urci inapoi.
func _build_shoulders() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := baked.size()
	# `shoulder_tile` (tema): cati metri acopera o repetitie a texturii. Un pavaj
	# de lespezi vrea pietre mai mari decat pietrisul — vezi SHOULDER_TILE despre
	# ce supravietuieste mipmap-ului pe o banda ingusta.
	var tile := float(theme_flag("shoulder_tile", SHOULDER_TILE))
	# Trotuarul pe latura (`paved_level_zones`) in plasa lui, cand pista ii da culoare proprie.
	var st_pav := st
	var pav_own := paved_level_color.a > 0.0 and not paved_level_zones.is_empty()
	var pav_any := false
	if pav_own:
		st_pav = SurfaceTool.new()
		st_pav.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Latimea per (punct, latura), coapta INAINTE de emitere: doua segmente
	# vecine trebuie sa foloseasca exact aceeasi valoare in punctul comun, altfel
	# banda se rupe si fisura devine o capcana de coliziune.
	var w_left := PackedFloat32Array()
	var w_right := PackedFloat32Array()
	w_left.resize(n)
	w_right.resize(n)
	for i in n:
		w_left[i] = _shoulder_width(i, -1.0)
		w_right[i] = _shoulder_width(i, 1.0)
	for i in n:
		var j := (i + 1) % n
		# Pe pod nu exista umar de pietris: sub el nu e nisip, e apa. Latimea se
		# stinge treptat pe malul canalului in loc sa se taie brusc, altfel banda
		# s-ar termina cu o buza vizibila exact unde incepe structura.
		if _road_gap(i, j) or _road_ice(i, j):
			continue
		# Pe VIADUCT la fel: umarul cobora de la buza asfaltului pana la fundul
		# rapei — un zid de 13 m cu textura de pietris, care ascundea pilele
		# si arcadele din kit (vazut din lateral cu Snapshot --eye).
		var bridge := maxf(maxf(_bridge_mix(i), _bridge_mix(j)),
			maxf(_viaduct_mix(i), _overpass_mix(i)))
		# Pragul plat (`level_shoulder_zones`) e o fereastra DECLARATA, deci
		# castiga peste stingerea de pod: in fantana din Jodhpur apa e
		# declarata ca canal, iar bratul de intrare trece pe langa ea — acolo
		# `_bridge_mix` urca la 1 si stingea tot umarul, lasand buza soselei
		# direct deasupra unei caderi de 4 m. Nu e un pod: nu sunt pile de
		# ascuns, e mal.
		var lv0 := _level_shoulder_at(i)
		var lv1 := _level_shoulder_at(j)
		if lv0 > 0.01 or lv1 > 0.01:
			bridge = 0.0
		var s0 := _side_at(i)
		var s1 := _side_at(j)
		var v0 := _dists[i] / tile
		var v1 := _dists[i + 1] / tile
		for side_sign: float in [-1.0, 1.0]:
			var band := w_left if side_sign < 0.0 else w_right
			var w0 := band[i] * (1.0 - bridge)
			var w1 := band[j] * (1.0 - bridge)
			if w0 < 0.05 and w1 < 0.05:
				continue
			# Buza interioara EXACT la cota asfaltului. Vechii 2 cm de garda
			# contra z-fighting erau inofensivi cat timp banda nu avea coliziune;
			# acum ar fi chiar ei pragul pe care masina nu-l urca. Nu e nevoie de
			# ei: coroana soselei e zero la t = ±1, deci cele doua suprafete se
			# ating pe o muchie comuna, nu se suprapun.
			var inner0 := baked[i] + s0 * width_at_index(i) * side_sign
			var inner1 := baked[j] + s1 * width_at_index(j) * side_sign
			# TROTUARUL PE LATURA (`paved_level_zones`): acelasi prag plat, dar
			# pe o singura latura, cu bordura deschisa la buza si (doar pentru
			# sabotajul gărzii) o treapta. Fara zone, nimic de aici nu ruleaza
			# si ramura de mai jos e exact cea de dinainte.
			var pv0 := _paved_level_at(i, side_sign)
			var pv1 := _paved_level_at(j, side_sign)
			if pv0 > 0.01 or pv1 > 0.01:
				var plv0 := maxf(pv0, lv0)
				var plv1 := maxf(pv1, lv1)
				var lift0 := Vector3.UP * (paved_lift_m if pv0 > 0.01 else 0.0)
				var lift1 := Vector3.UP * (paved_lift_m if pv1 > 0.01 else 0.0)
				var pp0 := _shoulder_patch(i, side_sign)
				var pp1 := _shoulder_patch(j, side_sign)
				if paved_lift_m > 0.001:
					# fata bordurii, verticala, spre carosabil
					var kc := INNER_SHADE_SKIRT
					_paved_quad(st_pav, side_sign, inner0, inner0 + lift0, inner1, inner1 + lift1,
						kc, kc, kc, kc, 0.0, paved_lift_m / tile, v0, v1)
				var kb0 := minf(paved_kerb_band_m, plv0)
				var kb1 := minf(paved_kerb_band_m, plv1)
				var a0 := inner0 + lift0
				var a1 := inner1 + lift1
				if kb0 > 0.01 or kb1 > 0.01:
					var k0 := a0 + s0 * kb0 * side_sign
					var k1 := a1 + s1 * kb1 * side_sign
					_paved_quad(st_pav, side_sign, a0, k0, a1, k1,
						paved_kerb_tint * pp0, paved_kerb_tint * pp0,
						paved_kerb_tint * pp1, paved_kerb_tint * pp1,
						0.0, paved_kerb_band_m / tile, v0, v1)
					a0 = k0
					a1 = k1
				var e0 := inner0 + lift0 + s0 * plv0 * side_sign
				var e1 := inner1 + lift1 + s1 * plv1 * side_sign
				pav_any = true
				_paved_quad(st_pav, side_sign, a0, e0, a1, e1,
					paved_level_tint * pp0, paved_level_tint * pp0,
					paved_level_tint * pp1, paved_level_tint * pp1,
					paved_kerb_band_m / tile, maxf(plv0, plv1) / tile, v0, v1)
				inner0 = e0
				inner1 = e1
			# PRAGUL PLAT (`level_shoulder_zones`): o fasie orizontala la cota
			# buzei, apoi umarul obisnuit porneste de la marginea ei. Zero in
			# afara ferestrelor, deci nimic nu se emite si `inner` ramane buza.
			elif lv0 > 0.01 or lv1 > 0.01:
				var l0 := inner0 + s0 * lv0 * side_sign
				var l1 := inner1 + s1 * lv1 * side_sign
				var ul := maxf(lv0, lv1) / tile
				var lc0 := level_shoulder_tint * _shoulder_patch(i, side_sign)
				var lc1 := level_shoulder_tint * _shoulder_patch(j, side_sign)
				if side_sign < 0.0:
					st.set_color(lc0); st.set_uv(Vector2(0, v0)); st.add_vertex(inner0)
					st.set_color(lc0); st.set_uv(Vector2(ul, v0)); st.add_vertex(l0)
					st.set_color(lc1); st.set_uv(Vector2(0, v1)); st.add_vertex(inner1)
					st.set_color(lc0); st.set_uv(Vector2(ul, v0)); st.add_vertex(l0)
					st.set_color(lc1); st.set_uv(Vector2(ul, v1)); st.add_vertex(l1)
					st.set_color(lc1); st.set_uv(Vector2(0, v1)); st.add_vertex(inner1)
				else:
					st.set_color(lc0); st.set_uv(Vector2(0, v0)); st.add_vertex(inner0)
					st.set_color(lc1); st.set_uv(Vector2(0, v1)); st.add_vertex(inner1)
					st.set_color(lc0); st.set_uv(Vector2(ul, v0)); st.add_vertex(l0)
					st.set_color(lc0); st.set_uv(Vector2(ul, v0)); st.add_vertex(l0)
					st.set_color(lc1); st.set_uv(Vector2(0, v1)); st.add_vertex(inner1)
					st.set_color(lc1); st.set_uv(Vector2(ul, v1)); st.add_vertex(l1)
				inner0 = l0
				inner1 = l1
			var outer0 := inner0 + s0 * w0 * side_sign
			var outer1 := inner1 + s1 * w1 * side_sign
			# PLAFONUL DE CADERE, si de ce e chiar AICI. Latimea umarului se
			# calculeaza deja cu `SHOULDER_MAX_DROP` (vezi `_shoulder_width`,
			# care spune "acelasi plafon ca la emitere") — dar la emitere nu era
			# niciunul: cota exterioara mergea unde o ducea `_terrain_mesh_y`,
			# oricat de jos. Jumatatea asta a reparatiei lipsea.
			#
			# Ce iese fara plafon, masurat pe Cappadocia in elice (0.788-0.962,
			# unde soseaua trece de trei ori peste acelasi teren): `_terrain_mesh_y`
			# extrapoleaza si intoarce cota ALTUI etaj, deci umarul sare in sus
			# sau in jos cu metri intre doi indecsi vecini. La 0.905 asta facea o
			# treapta de +2.52 m pe carosabil — un zid, nu un umar — si
			# ProbeLaneClear il raporta ca `Shoulders` de-a curmezisul drumului.
			#
			# Se plafoneaza in AMANDOUA sensurile: sub asfalt e caderea (plafon
			# vechi), peste asfalt umarul n-are ce cauta deloc — buza interioara
			# e chiar la cota soselei, deci un exterior mai SUS decat ea e
			# intotdeauna un artefact de extrapolare.
			var road0 := inner0.y
			var road1 := inner1.y
			outer0.y = clampf(_terrain_mesh_y(outer0.x, outer0.z) - SHOULDER_SINK,
				road0 - SHOULDER_MAX_DROP, road0)
			outer1.y = clampf(_terrain_mesh_y(outer1.x, outer1.z) - SHOULDER_SINK,
				road1 - SHOULDER_MAX_DROP, road1)
			# U-ul urmeaza latimea REALA, altfel textura se intinde exact acolo
			# unde banda se lateste.
			# FUSTA: sub marginea exterioara, pana in teren.
			#
			# `SHOULDER_MAX_DROP` opreste banda la 2.5 m sub asfalt, ca sa nu
			# devina perdea verticala de zeci de metri (vezi antetul lui). Dar
			# acolo unde terenul chiar e mai jos de atat, ce ramanea era o buza
			# de pietris ATARNATA, cu aer sub ea: masurat pe Serengeti F, la
			# frac 0.690 marginea statea la y=6.86 cu solul la 2.30, deci 4.56 m
			# de gol. Masina care iesea de pe drum trecea PE SUB umar si ajungea
			# sub harta (raportat de dezvoltator: "daca cazi de pe o serpentina
			# pe alta cazi sub drum"). Terenul era acolo — lipsea peretele care
			# leaga banda de el.
			# PLAFONATA, si asta nu e cosmetica: masurat pe toata pista, fusta
			# se cere in 200 de puncte, iar cea mai adanca cadere e 21.05 m la
			# frac 0.518. O perdea de pietris de 21 m e chiar greseala pe care o
			# descrie antetul lui SHOULDER_MAX_DROP (zidul de 38 m de pe
			# Cappadocia): acolo unde terenul e ATAT de jos, golul nu mai e
			# treaba umarului — e o rapa, si se rezolva din teren.
			# Fusta inchide doar treapta mica, aia in care chiar pica o roata.
			var skirt0 := _terrain_mesh_y(outer0.x, outer0.z) - SHOULDER_SINK
			var skirt1 := _terrain_mesh_y(outer1.x, outer1.z) - SHOULDER_SINK
			var drop0 := outer0.y - skirt0
			var drop1 := outer1.y - skirt1
			var need_skirt := (drop0 > SHOULDER_SKIRT_MIN or drop1 > SHOULDER_SKIRT_MIN) \
				and maxf(drop0, drop1) <= SHOULDER_SKIRT_MAX
			if need_skirt:
				# Coboara pana in teren, cu o palma in plus ca sa intre in el
				# (aceeasi idee ca SHOULDER_SINK: doua suprafete care se
				# intersecteaza nu lasa treapta).
				var d0 := Vector3(outer0.x, minf(skirt0, outer0.y) - SHOULDER_SKIRT_BITE, outer0.z)
				var d1 := Vector3(outer1.x, minf(skirt1, outer1.y) - SHOULDER_SKIRT_BITE, outer1.z)
				var sc := INNER_SHADE_SKIRT
				if side_sign < 0.0:
					st.set_color(sc); st.set_uv(Vector2(0, v0)); st.add_vertex(outer0)
					st.set_color(sc); st.set_uv(Vector2(1, v0)); st.add_vertex(d0)
					st.set_color(sc); st.set_uv(Vector2(0, v1)); st.add_vertex(outer1)
					st.set_color(sc); st.set_uv(Vector2(1, v0)); st.add_vertex(d0)
					st.set_color(sc); st.set_uv(Vector2(1, v1)); st.add_vertex(d1)
					st.set_color(sc); st.set_uv(Vector2(0, v1)); st.add_vertex(outer1)
				else:
					st.set_color(sc); st.set_uv(Vector2(0, v0)); st.add_vertex(outer0)
					st.set_color(sc); st.set_uv(Vector2(0, v1)); st.add_vertex(outer1)
					st.set_color(sc); st.set_uv(Vector2(1, v0)); st.add_vertex(d0)
					st.set_color(sc); st.set_uv(Vector2(1, v0)); st.add_vertex(d0)
					st.set_color(sc); st.set_uv(Vector2(0, v1)); st.add_vertex(outer1)
					st.set_color(sc); st.set_uv(Vector2(1, v1)); st.add_vertex(d1)
			var u_shoulder := maxf(w0, w1) / tile
			# Gradient de vertex color: mai INCHIS la contactul cu asfaltul
			# (praful batatorit de lansat rotile), plin spre nisip. Face umarul
			# sa citeasca a tranzitie de material, nu a banda decupata.
			const INNER_SHADE := Color(0.82, 0.82, 0.84)
			# Peste gradient, petele de praf: singura variatie a umarului care
			# ajunge sigur pe ecran, fiindca nu trece prin mipmap (vezi nota de
			# la SHOULDER_TILE). Se calculeaza din distanta parcursa, deci
			# capatul unui segment si inceputul urmatorului dau aceeasi valoare
			# si banda nu se rupe.
			var p0 := _shoulder_patch(i, side_sign)
			var p1 := _shoulder_patch(j, side_sign)
			var in_c0 := INNER_SHADE * p0
			var in_c1 := INNER_SHADE * p1
			var out_c0 := Color(p0, p0, p0)
			var out_c1 := Color(p1, p1, p1)
			# Winding-ul se inverseaza cu latura, altfel una din benzi iese cu
			# fata in jos si dispare la cull.
			var uo := u_shoulder
			if side_sign < 0.0:
				st.set_color(in_c0)
				st.set_uv(Vector2(0, v0)); st.add_vertex(inner0)
				st.set_color(out_c0)
				st.set_uv(Vector2(uo, v0)); st.add_vertex(outer0)
				st.set_color(in_c1)
				st.set_uv(Vector2(0, v1)); st.add_vertex(inner1)
				st.set_color(out_c0)
				st.set_uv(Vector2(uo, v0)); st.add_vertex(outer0)
				st.set_color(out_c1)
				st.set_uv(Vector2(uo, v1)); st.add_vertex(outer1)
				st.set_color(in_c1)
				st.set_uv(Vector2(0, v1)); st.add_vertex(inner1)
			else:
				st.set_color(in_c0)
				st.set_uv(Vector2(0, v0)); st.add_vertex(inner0)
				st.set_color(in_c1)
				st.set_uv(Vector2(0, v1)); st.add_vertex(inner1)
				st.set_color(out_c0)
				st.set_uv(Vector2(uo, v0)); st.add_vertex(outer0)
				st.set_color(out_c0)
				st.set_uv(Vector2(uo, v0)); st.add_vertex(outer0)
				st.set_color(in_c1)
				st.set_uv(Vector2(0, v1)); st.add_vertex(inner1)
				st.set_color(out_c1)
				st.set_uv(Vector2(uo, v1)); st.add_vertex(outer1)
	st.index()
	st.generate_normals()
	# Praf: intre asfalt si nisip ca valoare, ca sa faca tranzitia, nu un al
	# treilea ton care sa sara in ochi.
	var dust_override: Variant = theme_flag("dust_color")
	var dust: Color = dust_override if dust_override != null \
		else theme_ground_tint.darkened(0.25)
	# Winding-ul e tinut corect pe ambele laturi (vezi mai sus), deci umerii
	# suporta CULL_BACK — banda care margineste toata pista nu se mai
	# rasterizeaza pe ambele fete.
	# PIETRIS, nu nisip. Umarul are alt material decat terenul de langa el —
	# praf batatorit cu pietre iesite din el, cum se vede in orice fotografie de
	# drum de desert. Cat timp imprumuta textura nisipului, singura lui
	# diferenta fata de teren era culoarea, si banda citea ca vopsea.
	#
	# CU COLIZIUNE: banda e rampa de reintrare pe sosea, nu doar o culoare.
	#
	# PAVAJ in loc de pietris, pe teme care il cer (`shoulder_texture` +
	# `shoulder_color`): pe strazile Jodhpur-ului banda e trotuarul de lespezi.
	# Culoarea materialului se imparte la media dalei in tema, ca la asfalt.
	# Implicitele = exact banda de pietris de pana acum, deci celelalte piste au
	# acelasi material (aceeasi cheie de cache) la bit.
	var sh_color: Variant = theme_flag("shoulder_color", null)
	if sh_color != null:
		dust = sh_color as Color
	_add_mesh_with_collision(st.commit(), dust,
		_tex(String(theme_flag("shoulder_texture",
			"res://assets/textures/surface_gravel.png"))), 1.0, 0.5,
		BaseMaterial3D.CULL_BACK, null, null, true, null, "Shoulders")
	if pav_own and pav_any:
		st_pav.index()
		st_pav.generate_normals()
		var pc := paved_level_color
		pc.a = 1.0
		_add_mesh_with_collision(st_pav.commit(), pc,
			_tex(String(theme_flag("shoulder_texture",
				"res://assets/textures/surface_gravel.png"))), 1.0, 0.5,
			BaseMaterial3D.CULL_BACK, null, null, true, null, "Trotuar")
	if pav_own and paved_patches.size() >= 3:
		# placile din afara traseului: plasa si corpul LOR (`TrotuarCurte`), cu exact aceleasi argumente
		# de material ca trotuarul (aceeasi cheie de cache, deci acelasi material). Separat, nu in plasa
		# `Trotuar`: lipite acolo, ii largeau cutia si Jolt cuantiza altfel varfurile, iar o cusatura
		# dintre doua patrulatere de pe B se deschidea cu ~0,25 mm (ProbeSfTrotuar, nisip peste placa).
		var st_pp := SurfaceTool.new()
		st_pp.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pt := paved_level_tint
		for k in range(0, paved_patches.size() - 2, 3):
			for v: Vector3 in [paved_patches[k], paved_patches[k + 1], paved_patches[k + 2]]:
				st_pp.set_color(pt)
				st_pp.set_uv(Vector2(v.x, v.z) / tile)
				st_pp.add_vertex(v)
		st_pp.index()
		st_pp.generate_normals()
		var pc2 := paved_level_color
		pc2.a = 1.0
		_add_mesh_with_collision(st_pp.commit(), pc2,
			_tex(String(theme_flag("shoulder_texture",
				"res://assets/textures/surface_gravel.png"))), 1.0, 0.5,
			BaseMaterial3D.CULL_BACK, null, null, true, null, "TrotuarCurte")


## Un patrulater al trotuarului (`paved_level_zones`): `a0`/`a1` marginea dinspre
## carosabil, `b0`/`b1` cea dinspre case, la indicii i / j. Winding-ul ca la
## pragul plat (fata in sus pe ambele laturi). Aceeasi ordine da si fata
## verticala a bordurii (a = jos, b = sus) vizibila dinspre carosabil.
static func _paved_quad(st: SurfaceTool, side_sign: float, a0: Vector3, b0: Vector3,
		a1: Vector3, b1: Vector3, ca0: Color, cb0: Color, ca1: Color, cb1: Color,
		ua: float, ub: float, v0: float, v1: float) -> void:
	if side_sign < 0.0:
		st.set_color(ca0); st.set_uv(Vector2(ua, v0)); st.add_vertex(a0)
		st.set_color(cb0); st.set_uv(Vector2(ub, v0)); st.add_vertex(b0)
		st.set_color(ca1); st.set_uv(Vector2(ua, v1)); st.add_vertex(a1)
		st.set_color(cb0); st.set_uv(Vector2(ub, v0)); st.add_vertex(b0)
		st.set_color(cb1); st.set_uv(Vector2(ub, v1)); st.add_vertex(b1)
		st.set_color(ca1); st.set_uv(Vector2(ua, v1)); st.add_vertex(a1)
	else:
		st.set_color(ca0); st.set_uv(Vector2(ua, v0)); st.add_vertex(a0)
		st.set_color(ca1); st.set_uv(Vector2(ua, v1)); st.add_vertex(a1)
		st.set_color(cb0); st.set_uv(Vector2(ub, v0)); st.add_vertex(b0)
		st.set_color(cb0); st.set_uv(Vector2(ub, v0)); st.add_vertex(b0)
		st.set_color(ca1); st.set_uv(Vector2(ua, v1)); st.add_vertex(a1)
		st.set_color(cb1); st.set_uv(Vector2(ub, v1)); st.add_vertex(b1)


## Cat de lat trebuie sa fie umarul intr-un punct ca panta lui sa ramana sub
## SHOULDER_MAX_SLOPE_DEG.
##
## Se masoara intai cu latimea minima, apoi se corecteaza — o singura iteratie,
## nu o cautare: terenul se schimba lent pe cativa metri, deci a doua estimare a
## caderii e deja buna, iar diferenta ramasa o inghite marja dintre 25° si cele
## 45° de la care panta ar deveni perete.
##
## Pe o RAPA declarata banda nu se lateste deloc. Acolo prapastia e chiar
## subiectul: rapa exista tocmai ca terenul care urmareste soseaua sa NU umple
## golul in care e gandita drama fly-off-ului (vezi _ravines()). Un rambleu de
## 4 m pe buza ei ar da inapoi exact ce sapa ea — asa ca acolo ramane muchie, si
## din rapa iesi cum ai iesit mereu: cu repunerea.
func _shoulder_width(i: int, side_sign: float) -> float:
	var frac := _dists[i] / _dists[baked.size()] if _dists[baked.size()] > 0.0 else 0.0
	if _sampler.ravine_at(frac, side_sign):
		return SHOULDER_WIDTH
	var base: Vector3 = baked[i]
	var lat := _side_at(i) * side_sign
	var max_tan := tan(deg_to_rad(SHOULDER_MAX_SLOPE_DEG))
	# Latimea minima poate veni din tema. Formula de mai jos deriva umarul din
	# CADEREA terenului de langa banda — corect cat timp drumul taie o panta,
	# dar pe un platou plat (Cappadocia) caderea e ~0 si banda ramane la minimul
	# de 1.3 m, adica invizibila. Criticul orb a citit exact asta: "a wide flat
	# featureless apron ... no edge, no camber, no shoulder, nothing marking
	# where road stops and desert starts". Nu e un bug de calcul: pe drumul de
	# pamant din Cappadocia acostamentul de pietris CHIAR e lat, si atunci
	# latimea e o proprietate a drumului, nu una dedusa din relief.
	var w_min: float = float(theme_flag("shoulder_min_width", SHOULDER_WIDTH))
	# TROTUARUL pe ferestre de tur (cheia `shoulder_width_zones`, Array de
	# Vector3(de_la, pana_la, latime); de_la > pana_la trece peste start).
	# Jodhpur: pe strazile orasului fasia de ~3 m dintre asfalt si case iesea
	# nisip de teren (criticii orbi pe H, E, C, valul 1) — acolo latimea minima
	# a umarului devine latimea trotuarului, iar textura lui de tema il face
	# pavaj. Rampa de SHOULDER_ZONE_RAMP m la capete, ca banda sa nu sara in
	# trepte intre doua puncte vecine. Nimic fizic nou: umarul exista deja cu
	# coliziune si sta pe teren; `is_on_road` nu-l citeste (pedeapsa de offroad
	# ramane exact cea de dinainte, pe nisipul pe care il acopera).
	var zones: Variant = theme_flag("shoulder_width_zones", null)
	if zones != null:
		var total_m := maxf(_dists[baked.size()], 0.001)
		for z: Vector3 in zones:
			var ramp := TrackSideSampler._ring_window(frac, z.x, z.y,
				SHOULDER_ZONE_RAMP / total_m)
			if ramp > 0.0:
				w_min = maxf(w_min, lerpf(w_min, z.z, ramp))
	var w := w_min
	# Pragul plat (`level_shoulder_zones`) muta inceputul pantei in afara; la
	# fel trotuarul de pe latura asta (`paved_level_zones`).
	var lvl := _level_shoulder_at(i, side_sign)
	for _pass in 2:
		var p := base + lat * (width_at_index(i) + lvl + w)
		# Acelasi plafon ca la emitere: latimea se calculeaza pentru caderea
		# pe care umarul chiar o construieste, nu pentru fundul unui gol.
		var drop := minf(base.y - _terrain_mesh_y(p.x, p.z) + SHOULDER_SINK,
			SHOULDER_MAX_DROP)
		w = clampf(drop / max_tan, w_min, SHOULDER_MAX_WIDTH)
	return w


## Nuanta petei de praf la un indice de pe traseu, ca factor in jurul lui 1.0.
##
## CENTRATA pe 1.0 (de aici `- 0.5`), nu doar intunecatoare: o pata care numai
## scade ar cobori luminozitatea medie a benzii cu jumatate din amplitudine si
## ar strica expunerea umarului fara ca nimeni sa observe de ce.
##
## Numarul de pete se calculeaza din lungimea REALA a pistei si se foloseste
## modulo, ca pata de la kilometrul zero sa fie aceeasi cu cea de dinaintea
## liniei de start. Fara asta, bucla ar avea o cusatura vizibila intr-un singur
## loc — genul de artefact care se vede o data la trei tururi si nu se explica.
func _shoulder_patch(idx: int, side_sign: float) -> float:
	var total: float = _dists[_dists.size() - 1]
	var buckets := maxi(1, int(round(total / SHOULDER_PATCH_LENGTH)))
	var t := _dists[idx] / total * float(buckets)
	var b := floori(t)
	var f := smoothstep(0.0, 1.0, t - float(b))
	var a := _patch_step(b % buckets, side_sign)
	var c := _patch_step((b + 1) % buckets, side_sign)
	return 1.0 + SHOULDER_PATCH_DEPTH * (lerpf(a, c, f) - 0.5)


## Treapta de nuanta a unei pete — hash determinist din indice, nu rng.
## Un artefact nu are voie sa se schimbe fiindca altul de langa el a consumat
## extrageri (aceeasi regula ca in generate_palette_atlas).
func _patch_step(bucket: int, side_sign: float) -> float:
	var h := (bucket * 374761393) ^ (int(side_sign + 2.0) * 668265263)
	h = (h ^ (h >> 13)) * 1274126177
	var v := float((h ^ (h >> 16)) & 0xFFFF) / 65535.0
	return floorf(v * float(SHOULDER_PATCH_STEPS)) \
		/ float(SHOULDER_PATCH_STEPS - 1)


## Urme de cauciucuri pe linia de curse — decal-uri de geometrie (val 4c).
##
## Trucul de sol al BBR2: urmele pictate pe traseu spun "pe aici se merge" si
## rup uniformitatea asfaltului exact unde se uita jucatorul. Fasiile stau la
## +0.025 m peste asfalt (sub linia de mijloc, 0.045) si folosesc SINGURA
## textura cu alpha real din lume (decal_tracks.png) — suprafata acoperita e
## deliberat mica: doua fasii de 0.34 m pe zonele de viraj + franare, nu covor.
##
## Urmele se aseaza pe INTERIORUL virajului (linia de apex), decalate spre
## inainte ca sa acopere si franarea. Alpha-ul creste/scade la capetele
## fiecarei serii prin vertex color — urmele apar si dispar gradual, nu taiat.
##
## ############################################################################
## PE DRUM AFANAT (road_is_loose) NU SE COACE NIMIC. Nici o urma, nici o poteca.
##
## Versiunea de dinainte facea invers: pe drumul nepavat intindea o poteca pe
## TOT turul, ca semn ca pe acolo circula lume. Ca imagine statica era corect; in
## joc, prima reactie a fost "urmele astea nu-s ale nimanui". Si chiar nu erau:
## pista se nastea cu doua dare desenate pe ea, identice tur de tur, indiferent
## pe unde treceai tu sau AI-ul. Pe o suprafata pe care masinile lasa urme REALE
## in fiecare cadru (SandTrail, depusa cat timp rulezi), o urma coapta nu se
## adauga la ele — le contrazice: cea coapta nu se schimba niciodata, deci o
## recunosti ca decor imediat ce ai vazut-o de doua ori.
##
## Pe asfalt urmele coapte raman, si nu e o inconsecventa: acolo masinile lasa
## urme doar cand DERAPEAZA (Car._drop_skid_marks), si alea se sting. Fara stratul
## copt, virajele ar fi curate ca in ziua turnarii asfaltului. Regula, pe scurt:
## coci ce masinile nu pot produce, si lasa in seama lor ce pot.
## ############################################################################
## Jumatatea de latime a unei fasii de urma si ecartamentul lor, in metri:
## latimea anvelopei si distanta dintre roti.
const TIRE_HALF_W: float = 0.17
const TIRE_GAUGE: float = 0.85
## Cati metri de drum acopera o repetitie a texturii de urma, pe lungime.
const TIRE_TILE: float = 1.4

func _build_tire_marks() -> void:
	# Vezi antetul: pe suprafata afanata urmele sunt treaba masinilor.
	if road_is_loose():
		return
	var n := baked.size()
	if n < 20:
		return
	# 1. Ce indecsi primesc urme: virajele reale + 10 pasi de franare inainte.
	var strength: Array[float] = []
	strength.resize(n)
	var offset_sign: Array[float] = []
	offset_sign.resize(n)
	for i in n:
		var before := (baked[i] - baked[(i - 3 + n) % n]).normalized()
		var after := (baked[(i + 3) % n] - baked[i]).normalized()
		if before.angle_to(after) < 0.10:
			continue
		var turn := signf(before.cross(after).y)
		for k in range(-10, 5):
			var idx := (i + k + n) % n
			strength[idx] = 1.0
			offset_sign[idx] = turn
	# Pe portiunile de PAMANT ale unei bucle cu asfalt (`_dirt_ranges`) nu se
	# coace nimic, ca pe un drum de pamant intreg (vezi antetul). Se scoate
	# INAINTE de rampele de alpha, ca urmele de pe asfalt sa se stinga gradual
	# la marginea intervalului, nu taiate.
	if has_dirt_ranges():
		for i in n:
			if _road_dirt(i):
				strength[i] = 0.0
	# 2. Rampa de alpha la capete: 4 pasi de aparitie/disparitie.
	var alpha: Array[float] = []
	alpha.resize(n)
	for i in n:
		if strength[i] <= 0.0:
			continue
		var run_in := 0
		while run_in < 4 and strength[(i - run_in - 1 + n) % n] > 0.0:
			run_in += 1
		var run_out := 0
		while run_out < 4 and strength[(i + run_out + 1) % n] > 0.0:
			run_out += 1
		alpha[i] = minf(float(mini(run_in, run_out) + 1) / 4.0, 1.0)
	# 3. Geometria: doua fasii (ecartamentul rotilor) pe linia de apex.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Peste COROANA, nu peste cota axei. Cei 0.025 m de dinainte erau masurati
	# fata de curba soselei, iar bombarea o ridica pe sub ei cu pana la 0.03 —
	# adica exact pe banda de rulare, unde stau urmele, asfaltul trecea PESTE
	# decal si le ingropa. Fasiile erau in scena, in numaratoarea de triunghiuri,
	# si invizibile de cand exista coroana. Ramane loc sub linia de mijloc (0.045).
	var lift := Vector3.UP * (ROAD_CROWN + 0.008)
	var emitted := false
	for i in n:
		var j := (i + 1) % n
		if alpha[i] <= 0.0 and alpha[j] <= 0.0:
			continue
		if _road_gap(i, j) or _road_ice(i, j) or _road_dirt(i, j):
			continue
		# Linia de apex: spre interiorul virajului, nu pe axa drumului.
		var lane0 := -offset_sign[i] * width_at_index(i) * 0.35
		var lane1 := -offset_sign[j] * width_at_index(j) * 0.35
		var v0 := _dists[i] / TIRE_TILE
		var v1 := _dists[i + 1] / TIRE_TILE
		for wheel: float in [-TIRE_GAUGE, TIRE_GAUGE]:
			var c0 := baked[i] + _side_at(i) * (lane0 + wheel) + lift
			var c1 := baked[j] + _side_at(j) * (lane1 + wheel) + lift
			# Forma urmei — clopotul care o stinge spre margini — vine din ALFA
			# TEXTURII; vertex color-ul poarta doar rampa de la capetele seriei.
			var half := _side_at(i) * TIRE_HALF_W
			var col0 := Color(1, 1, 1, alpha[i])
			var col1 := Color(1, 1, 1, alpha[j])
			st.set_color(col0)
			st.set_uv(Vector2(0.0, v0)); st.add_vertex(c0 - half)
			st.set_color(col1)
			st.set_uv(Vector2(0.0, v1)); st.add_vertex(c1 - half)
			st.set_color(col0)
			st.set_uv(Vector2(1.0, v0)); st.add_vertex(c0 + half)
			st.set_color(col0)
			st.set_uv(Vector2(1.0, v0)); st.add_vertex(c0 + half)
			st.set_color(col1)
			st.set_uv(Vector2(0.0, v1)); st.add_vertex(c1 - half)
			st.set_color(col1)
			st.set_uv(Vector2(1.0, v1)); st.add_vertex(c1 + half)
			emitted = true
	if not emitted:
		return
	# Fara normale, materialul (care e luminat per pixel) primea vectorul nul si
	# fasiile se colorau doar din ambianta — inca un motiv pentru care nu se
	# vedeau. Sunt plane orizontale, deci normalele ies toate in sus si costa un
	# singur pas de generare la construirea pistei.
	st.generate_normals()
	var inst := MeshInstance3D.new()
	inst.name = "TireMarks"
	inst.mesh = st.commit()
	inst.material_override = _decal_material()
	add_child(inst)


## Materialul decal-urilor — UNUL singur, cache-uit. Transparenta alpha e
## costul pe care garda nu-l masoara (vezi water.gdshader), deci sta izolata
## aici, pe o suprafata totala de cativa zeci de m².
var _decal_mat: StandardMaterial3D

func _decal_material() -> StandardMaterial3D:
	if _decal_mat != null:
		return _decal_mat
	_decal_mat = StandardMaterial3D.new()
	_decal_mat.albedo_texture = _tex("res://assets/textures/decal_tracks.png")
	_decal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_decal_mat.vertex_color_use_as_albedo = true # rampa de alpha la capete
	_decal_mat.roughness = 1.0
	_decal_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_decal_mat.cull_mode = BaseMaterial3D.CULL_BACK
	return _decal_mat


## Latimea benzii de bordura, in metri.
const KERB_WIDTH: float = 0.9
## O repetitie de textura la 3.5 m. Nu 1.2 (scara reala a petelor din beton):
## bordura e o banda de 0.9 m, deci si mai ingusta pe ecran decat umarul, si
## cade in aceeasi capcana de mipmap — vezi nota de la SHOULDER_TILE. La 3.5 m
## pata de beton e mai mare decat adevarul, dar se VEDE, si asta e tot rostul ei.
const KERB_TILE: float = 3.5

## Cat de tare variaza uzura de la o bucata de bordura la alta (factor in jurul
## lui 1.0). Bordurile sunt turnate si vopsite bucata cu bucata, deci decolorarea
## e per bucata, nu continua — variatia asta e geometrica, deci supravietuieste
## mipmap-ului acolo unde textura nu.
const KERB_WEAR_DEPTH: float = 0.14

## AO discret pe muchia dinspre exterior: bordura citeste a beton turnat cu
## grosime, nu a banda de plastic lipita pe asfalt.
const KERB_EDGE_SHADE: Color = Color(0.86, 0.86, 0.86)

## Culorile bordurii, IMPARTITE la media texturii de uzura (0.940, vezi
## process_class_textures.surfaces()). Textura se inmulteste peste ele, deci fara
## corectia asta benzile ar iesi cu 6% mai inchise si si-ar pierde din rolul de
## "citesti virajul de departe". Asa se schimba doar uniformitatea lor.
const KERB_RED: Color = Color(0.904, 0.160, 0.106)
const KERB_WHITE: Color = Color(0.979, 0.979, 0.979)

## Pe ce indici ai bordura (1) — scris de `_build_kerbs` cu ACELEASI conditii ca
## mesh-ul, citit de [method kerb_at]. Gol = pista fara borduri.
var _kerb_idx: PackedByteArray = PackedByteArray()


## E punctul `pos` (de langa indexul `index` al buclei principale) pe o bordura?
## Banda e KERB_WIDTH lata, inauntrul marginii soselei, pe ambele laturi; exista
## doar unde `_build_kerbs` a pus mesh. Ieftin: un test pe octet, apoi o
## proiectie. Il foloseste masina ca sa scuture suspensia pe bordura.
func kerb_at(index: int, pos: Vector3) -> bool:
	var n := _kerb_idx.size()
	if n == 0:
		return false
	var i := ((index % n) + n) % n
	if _kerb_idx[i] == 0:
		return false
	var lat := absf((pos - baked[i]).dot(_side_at(i)))
	var w := width_at_index(i)
	return lat <= w and lat >= w - KERB_WIDTH


## Bordurile rosu-alb de pe marginile virajelor stranse.
##
## UN SINGUR mesh pentru amandoua culorile, nu doua: culoarea vine acum din
## vertex color, iar materialul e comun. Inainte erau doua materiale (rosu plat
## si alb plat) fara nicio textura pe ele — singurele suprafete mari din cadru
## ramase pe culoare pura, si se vedea. Acum sunt un material texturat, deci si
## garda de draw call-uri scade cu unu.
##
## Amplasarea NU s-a schimbat: bordurile stau tot doar pe virajele reale
## (curbura peste 0.08 rad). Nu sunt decor, sunt SEMNAL — daca ar margini toata
## pista, n-ar mai spune nimic despre unde se franeaza.
func _build_kerbs() -> void:
	_kerb_idx = PackedByteArray()
	# Un drum de nisip n-are borduri turnate. Semnalul lor — "aici se franeaza",
	# citit de departe — NU se pierde: pe virajele aceleiasi piste raman
	# chevron-urile (_build_chevrons), umarul de pietris (_build_shoulders) si,
	# de acum, poteca batatorita care se muta spre interiorul virajului
	# (_build_tire_marks). Trei semnale geometrice in loc de unul pictat.
	#
	# DOAR pe nisip, nu pe orice suprafata afanata: pe drumul de ZAPADA
	# bordurile raman — sunt mobilier turnat care iese de sub stratul alb, nu
	# vopsea pe el, iar pe o suprafata altfel uniform alba sunt singurul semnal
	# saturat de franare (brief-ul Baikal le cere explicit pe virajele malului).
	if road_surface == "dirt":
		return
	# Nici un drum public de munte n-are, si din acelasi motiv: bordura rosu-alb
	# e mobilier de CIRCUIT. Pe Alpii ea era chiar „marginea rosie" cea mai
	# vizibila din vederea soferului — mai vizibila decat gardul, fiindca sta pe
	# asfalt, in ax, pe toata durata virajului. Un drum care traverseaza pasuni
	# si serpentine de cornisa se termina in pietris si iarba, nu intr-o dunga
	# vopsita. Semnalul de franare ramane pe chevron-uri si pe umar, ca la
	# drumul de nisip. Vezi "kerbs" in themes().
	if not theme_flag("kerbs", true):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := baked.size()
	var lift := Vector3.UP * 0.04
	var u_in := KERB_WIDTH / KERB_TILE
	var emitted := false
	for i in range(0, n, 2):
		# curbura locala: unghiul dintre directia dinainte si cea de dupa
		var before := (baked[i] - baked[(i - 3 + n) % n]).normalized()
		var after := (baked[(i + 3) % n] - baked[i]).normalized()
		if before.angle_to(after) < 0.08:
			continue
		var j := (i + 2) % n
		# Fara borduri nici pe portiunile de pamant ale unei bucle cu asfalt
		# (`_dirt_ranges`): bordura rosu-alb e mobilier turnat, ca pe un drum de
		# pamant intreg (vezi sus).
		if _road_gap(i, j) or _road_ice(i, j) or _road_dirt(i, j):
			continue
		var v0 := _dists[i] / KERB_TILE
		var v1 := _dists[mini(i + 2, n)] / KERB_TILE
		var block := i / 2
		var wear := 1.0 + KERB_WEAR_DEPTH * (_patch_step(block, 1.0) - 0.5)
		var tint := (KERB_RED if block % 2 == 0 else KERB_WHITE) * wear
		var edge := tint * KERB_EDGE_SHADE
		for side_sign: float in [-1.0, 1.0]:
			var e0 := baked[i] + _side_at(i) * width_at_index(i) * side_sign + lift
			var e1 := baked[j] + _side_at(j) * width_at_index(j) * side_sign + lift
			var in0 := e0 - _side_at(i) * KERB_WIDTH * side_sign
			var in1 := e1 - _side_at(j) * KERB_WIDTH * side_sign
			st.set_color(edge)
			st.set_uv(Vector2(0.0, v0)); st.add_vertex(e0)
			st.set_uv(Vector2(0.0, v1)); st.add_vertex(e1)
			st.set_color(tint)
			st.set_uv(Vector2(u_in, v0)); st.add_vertex(in0)
			st.set_uv(Vector2(u_in, v0)); st.add_vertex(in0)
			st.set_color(edge)
			st.set_uv(Vector2(0.0, v1)); st.add_vertex(e1)
			st.set_color(tint)
			st.set_uv(Vector2(u_in, v1)); st.add_vertex(in1)
			emitted = true
		# Segmentul i..j (i, i+1) are bordura: indexul masinii poate cadea pe oricare.
		if _kerb_idx.is_empty():
			_kerb_idx.resize(n)
		_kerb_idx[i] = 1
		_kerb_idx[(i + 1) % n] = 1
	if not emitted:
		return
	st.generate_normals()
	var inst := MeshInstance3D.new()
	inst.name = "Kerbs"
	inst.mesh = st.commit()
	# albedo ALB: culoarea vine din vertex color, textura o moduleaza. Aceeasi
	# mecanica ca la teren si din acelasi motiv — orice culoare pusa aici s-ar
	# inmulti peste rosu si l-ar impinge in saturatie, unde uzura dispare.
	inst.material_override = _flat_material(Color.WHITE,
		_tex("res://assets/textures/surface_kerb.png"), 0.9, 0.3)
	add_child(inst)

## Lumea din jurul soselei: peretii de canion si decorul imprastiat.
##
## Amandoua traiesc in fisiere separate ([TrackCliffs], [TrackDecor]) si cer
## sloturi de la [member _sampler]. Motivul e la fel de mult organizatoric cat
## tehnic: track.gd e fisierul pe care il atinge toata lumea, iar decorul e
## partea care se itereaza cel mai des.
## Radacinile decorului generat (faleze + scatter), tinute minte ca chevron-urile
## sa poata intreba "e ceva mare aici?" fara sa scaneze toata scena.
var _decor_roots: Array[Node3D] = []


func _build_world_decor() -> void:
	_decor_roots.clear()
	var cliffs := TrackCliffs.build(_sampler, theme_flag("cliffs", false),
		_world_seed(), _cliff_clearings(), _gorge_ranges(),
		String(theme_flag("rock_class", "")), bool(theme_flag("cliffs_gorge_only", false)))
	add_child(cliffs)
	_decor_roots.append(cliffs)
	# FALEZELE DECLARATE ca noduri [CliffFace]: geometrie reala, nu versant de
	# camp. Grila de teren are 7.92 m de celula, deci o faleza ceruta campului
	# iese panta oricat de vertical ar fi cerutul (masurat pe cornisa Cappadociei:
	# campul cade 25 m in 2 m, mesh-ul intinde caderea pe 6 m si greseste cu
	# 13.8 m). Se construiesc DUPA teren, fiindca talpa lor se coase pe
	# suprafata LUI.
	var faces := CliffFace.build_all(self, _sampler,
		Callable(self, "_terrain_mesh_y"))
	add_child(faces)
	_decor_roots.append(faces)
	# Decorul primeste amprentele falezelor deja asezate. De asta ordinea celor
	# doua apeluri nu mai e doar o conventie: falezele TREBUIE construite intai.
	# Nuanta de roca a lumii, INAINTE de build: se aplica pe fiecare stanca la
	# asezare. Alb = neatinsa, deci pistele fara steag raman identice.
	var rock_tint: Variant = theme_flag("rock_tint", null)
	TrackDecor.set_rock_tint(rock_tint as Color if rock_tint != null
		else Color.WHITE)
	TrackDecor.set_rock_class(String(theme_flag("rock_class", "")))
	# Pe gheata nu se pune decor de margine (vezi TrackDecor.set_frac_veto);
	# Callable gol pe pistele fara gheata, deci nimic nu se schimba acolo.
	TrackDecor.set_frac_veto(Callable(self, "is_ice_at")
		if not _ice_ranges().is_empty() else Callable())
	_set_decor_veg_exclusions()
	var decor := TrackDecor.build(_sampler, theme_flag("decor", "scatter"),
		_world_seed(), Callable(self, "_flat_material"),
		theme_flag("props", "desert"),
		cliffs.get_meta(TrackCliffs.FOOTPRINT_META, []) as Array)
	add_child(decor)
	_decor_roots.append(decor)
	# Coroana molizilor din benzi (`TrackDecor._add_pine`, clasa `pine_needles`) pe
	# clasa ceruta de tema, daca o cere. Transfagarasan: `tf_jneapan`, ca molizii
	# pusi pe POI-uri; pe `pine_needles` iesau oliv sub soarele cald. Doar nodurile
	# `Pine*` (trunchiurile sunt `Trunk_*`), deci restul decorului ramane neatins;
	# fara cheie, nimic nu se schimba.
	_stipple_band_pines(decor, String(theme_flag("pine_stipple_glb", "")))
	var pine_cls := String(theme_flag("pine_crown_class", ""))
	if not pine_cls.is_empty():
		var pine_mat := Palette.triplanar_class_material(pine_cls)
		# Doar ~65 % dintre molizi, alesi deterministic dupa pozitie: tot padurea pe
		# aceeasi clasa citea ca un singur ton verde-inchis de la un capat la altul.
		# Restul trec pe ATLAS (`world_material`, ca stolurile cu tri_class ""), NU
		# raman pe `pine_needles`: clasa aceea nu mai exista pe pista de cand toti
		# molizii sunt pe tf_jneapan, deci lasata ar fi fost un material in plus.
		var pine_share: int = int(theme_flag("pine_crown_class_pct", 65))
		for node in Palette._walk(decor):
			if node is MeshInstance3D and String(node.name).begins_with("Pine"):
				var pp := (node as MeshInstance3D).global_position
				if posmod(hash(Vector2i(roundi(pp.x * 10.0), roundi(pp.z * 10.0))), 100) < pine_share:
					(node as MeshInstance3D).material_override = pine_mat
				else:
					(node as MeshInstance3D).material_override = Palette.world_material()
	# Scenografia DUPA benzile statistice, si tot in `_decor_roots`: semnele
	# chevron si gardurile isi cauta loc liber printre obstacolele de acolo, iar
	# un tetrapod sau un zid de cetate e cel putin la fel de solid ca o stanca.
	var scen := TrackScenography.build(_sampler, _scenography(), _world_seed(),
		_sampler.mean_road_y() + sea_level_offset)
	add_child(scen)
	_decor_roots.append(scen)
	_bake_decor(cliffs, decor, scen)
	# Iarba densa de margine (prototip): fire-geometrie pe banda de langa
	# asfalt, cu vant in shader si topire cu distanta. NU intra in
	# _decor_roots (n-are volum, nimic nu trebuie s-o ocoleasca) si nici in
	# coacere (e deja MultiMesh pe celule). Vezi TrackGrass.
	if bool(theme_flag("dense_grass", false)):
		# Degajare in jurul prop-urilor de sol (vezi GRASS_CLEAR_MODELS):
		# opt-in prin steagul de tema, ca pistele fara el sa nu plateasca nici
		# macar traversarea lui DecorManual.
		var prop_clear := PackedVector4Array()
		if bool(theme_flag("dense_grass_prop_clear", false)):
			prop_clear = _grass_prop_exclusions()
		var grass := TrackGrass.build(_sampler, _world_seed(), theme_ground_tint,
			float(theme_flag("dense_grass_max_y", 1e9)),
			theme_flag("dense_grass_tip", Color(0, 0, 0, 0)) as Color,
			bool(theme_flag("dense_grass_carpet", false)),
			prop_clear)
		add_child(grass)


## Ce nu are voie sa acopere covorul de vegetatie Monument Valley (vezi
## `TrackDecor._build_mv_carpet`): cercuri (x, z, raza) si ferestre pe traseu.
## Pe orice alta tema le GOLESTE (statice: altfel o pista ar mosteni ce a lasat
## cealalta in acelasi proces, cum face probe_decor care le parcurge pe toate).
##
## - culoarele bolovanilor care cad (`Traseu` sub fiecare marker din
##   Hazarduri): cerc de 6 m la fiecare 3 m de traseu;
## - arcul (`_arch_fracs`): cerc de 14 m pe axa drumului;
## - albia G2 (marker cu `water_half`): cerc de 16 m;
## - piesele mari din DecorManual (cladiri, turnuri, mese): jumatate de diagonala
##   x 0.8 + 1 m. Plantele, pietrele, gardurile, stalpii, caii NU resping covorul
##   (palcurile de mana si covorul se aduna, nu se exclud);
## - grila de start: d in [-15, +30] m fata de linia de start.
const VEG_SOFT_STEMS: Array[String] = ["sagebrush", "juniper", "rabbitbrush",
	"yucca", "tumbleweed", "talus", "horse", "raven", "sheep", "fence",
	"telegraph", "pole", "boulder", "rock", "hoodoo"]

const OKI_VEG_SOFT_STEMS: Array[String] = ["fukugi", "cycad", "bougainvillea",
	"hibiscus", "pandanus", "fan_palm", "ryukyu_pine", "banyan", "egret",
	"water_buffalo", "cane", "turtle", "coral_stone_wall", "sabani", "clutter",
	"fishing_net", "convex_mirror", "vending", "tetrapod"]

## Cercul de excludere a vegetatiei procedurale pentru o piesa din DecorManual pe
## Okinawa: (x, z, raza) sau Vector3(NAN, ...) pentru plante/animale/ziduri joase
## (`OKI_VEG_SOFT_STEMS`), care se amesteca cu covorul. Scos din bucla de mai jos
## ca sa-l poata chema si coacerea decorului (tools/bake_okinawa_manifest.gd).
func _oki_veg_circle_for(on3: Node3D) -> Vector3:
	var ostem := on3.scene_file_path.get_file().get_basename().to_lower()
	for sub in OKI_VEG_SOFT_STEMS:
		if ostem.contains(sub):
			return Vector3(NAN, NAN, NAN)
	var oaabb := _visual_aabb(on3)
	if oaabb.size == Vector3.ZERO:
		return Vector3(NAN, NAN, NAN)
	var ohalf := Vector2(oaabb.size.x, oaabb.size.z).length() * 0.5
	var ogp := on3.global_position
	return Vector3(ogp.x, ogp.z, ohalf * 0.8 + 1.0)


func _set_decor_veg_exclusions() -> void:
	var circles := PackedVector3Array()
	var windows: Array[Vector2] = []
	if String(theme_flag("props", "desert")) == "okinawa" and _sampler != null:
		# Covorul Okinawa (vezi `TrackDecor._build_oki_carpet`): marea, grila de
		# start si piesele mari din DecorManual (casele, zidurile, turnurile,
		# stancile — plantele, animalele si zidurile joase de corali se amesteca).
		TrackDecor.set_oki_sea(_sampler.mean_road_y() + sea_level_offset)
		var otot := _sampler.total_length()
		windows.append(Vector2(otot - 20.0, otot))
		windows.append(Vector2(0.0, 35.0))
		var oman := get_node_or_null("DecorManual")
		if oman != null:
			var ostack: Array[Node] = [oman]
			while not ostack.is_empty():
				var on: Node = ostack.pop_back()
				var on3 := on as Node3D
				if on3 != null and on3 != oman and on3.visible and not on3.scene_file_path.is_empty():
					var ocirc := _oki_veg_circle_for(on3)
					if not is_nan(ocirc.x):
						circles.append(ocirc)
					continue
				# Stoluri FlockProp coapte din WorldProp (tools/bake_okinawa_decor.py):
				# poarta cercurile pe care nodurile originale le-ar fi dat.
				# Citite netipizat, ca in `_prop_contact_discs` (#717): in editor
				# stolul are script-substitut, care da null pentru exporturile
				# nescrise, iar bucla tipizata pe null cade cu segfault.
				if on is FlockProp:
					var fcircles: Variant = on.get("veg_circles")
					if fcircles is PackedVector3Array:
						circles.append_array(fcircles)
				for oc in on.get_children():
					ostack.append(oc)
	if String(theme_flag("props", "desert")) == "monumentvalley" and _sampler != null:
		var total := _sampler.total_length()
		windows.append(Vector2(total - 15.0, total))
		windows.append(Vector2(0.0, 30.0))
		var haz := get_node_or_null("Hazarduri")
		if haz != null:
			for m in haz.get_children():
				var tr := m.get_node_or_null("Traseu") as Path3D
				if tr != null and tr.curve != null:
					var pts := tr.curve.get_baked_points()
					var last := Vector3(INF, 0.0, INF)
					for pt in pts:
						var g := tr.global_transform * pt
						if last.x == INF or Vector2(g.x - last.x, g.z - last.z).length() >= 3.0:
							circles.append(Vector3(g.x, g.z, 6.0))
							last = g
				elif m is Marker3D and m.get("water_half") != null:
					var gm := (m as Marker3D).global_position
					circles.append(Vector3(gm.x, gm.z, 16.0))
		for frac in _arch_fracs():
			var ai := clampi(int(frac * float(_sampler.point_count())), 0,
				_sampler.point_count() - 1)
			var ap := _sampler.baked_point(ai)
			circles.append(Vector3(ap.x, ap.z, 14.0))
		var man := get_node_or_null("DecorManual")
		if man != null:
			var stack: Array[Node] = [man]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				var n3 := n as Node3D
				if n3 != null and n3 != man and n3.visible \
						and not n3.scene_file_path.is_empty():
					var stem := n3.scene_file_path.get_file().get_basename().to_lower()
					var soft := false
					for sub in VEG_SOFT_STEMS:
						if stem.contains(sub):
							soft = true
							break
					if not soft:
						var aabb := _visual_aabb(n3)
						if aabb.size != Vector3.ZERO:
							var half := Vector2(aabb.size.x, aabb.size.z).length() * 0.5
							var gp := n3.global_position
							circles.append(Vector3(gp.x, gp.z, half * 0.8 + 1.0))
					continue # un GLB instantiat se trateaza ca un singur obiect
				for c in n.get_children():
					stack.append(c)
	TrackDecor.set_veg_exclusions(circles, windows)


## Coace vizualul falezelor si al decorului in MultiMesh-uri.
##
## Aici, si nu in cei doi constructori, fiindca decizia e una de POLITICA a
## pistei, nu de continut: amandoi produc noduri, iar daca maine mai apare un
## generator de decor va trebui copt la fel, din acelasi loc. Tot de aici vine
## si portita `--no-batch`, care exista ca sondele sa poata masura A/B pe
## aceeasi build (tools/ProbeFrame.tscn).
##
## Scenografia intra si ea, desi prima intentie a fost s-o las pe dinafara —
## "piese putine si mari, castig mic". Masuratoarea a contrazis intentia: pe
## Okinawa manual sunt 524 de piese si ele sunt costul dominant al pistei, nu
## decorul. O piesa cu parti pe clase de material diferite nu e o problema
## pentru coacere: fiecare parte isi are grupul ei, fiindca cheia contine si
## materialul.
##
## ORDINEA CONTEAZA: chevron-urile si gardul se aseaza dupa `_build_world_decor`
## si isi cauta loc liber cu `_collect_obstacles`. Daca coacerea s-ar face dupa
## ei, ar cauta printre noduri care intre timp au disparut in buffere.
## Molizii din benzile de decor (`TrackDecor._add_pine`, conurile `Pine_A..D` din
## `trees/alpine_pines.glb`) inlocuiti cu arborele PUNCTAT de aceeasi talie: `glb_fmt` %
## litera ("res://.../spruce_%s.glb"), maparea din `WorldProp.CLASSES_BY_MODEL`.
##
## De ce aici si nu in `TrackDecor`: plasatorul alpin (si deci `PINE_PATH`) e al Alpilor
## (Track09, banc de test), care trebuie sa ramana neschimbati; tema care cere steagul
## (Transfagarasan) isi schimba doar arborii ei, dupa asezare. Pozitia, rotirea, scara si
## colizorul (cilindrul trunchiului, pe `holder`) raman cele trase de banda.
##
## Masa de departe (`*_Crown`) se SCOATE, nu se ascunde: `TrackDecorBatch.bake` coace si
## nodurile ascunse (lectia Stromboli), iar un arbore pus ca nod e mereu „de aproape".
## Gol = nimic (toate celelalte piste).
func _stipple_band_pines(decor: Node3D, glb_fmt: String) -> void:
	if glb_fmt.is_empty():
		return
	# Ierarhia lui `_add_pine`: holder (cu colizorul) > containerul lui `pick_from_glb`
	# (scara) > `Pine_X` (> `Trunk_X`). Intai se aduna, apoi se inlocuieste: lista din
	# `_walk` ar tine noduri deja eliberate.
	var pines: Array[MeshInstance3D] = []
	for node in Palette._walk(decor):
		if node is MeshInstance3D and String(node.name).begins_with("Pine_"):
			pines.append(node as MeshInstance3D)
	var cache := {}
	for mi in pines:
		var letter := String(mi.name).substr(5, 1).to_lower()
		var path := glb_fmt % letter
		if not cache.has(path):
			cache[path] = load(path) if ResourceLoader.exists(path) else null
		var ps := cache[path] as PackedScene
		var box := mi.get_parent() as Node3D
		if ps == null or box == null or box.get_parent() == null:
			continue
		var tree := ps.instantiate() as Node3D
		tree.transform = box.transform * mi.transform
		var holder := box.get_parent()
		holder.add_child(tree)
		# `Palette.apply_class_materials` nu stie de ATLAS_PREFIX (e al lui WorldProp): nodurile
		# pe atlas raman nemapate, deci primesc oricum `world_material()`.
		var classes := {}
		var mapping: Dictionary = WorldProp.CLASSES_BY_MODEL.get(path.get_file().get_basename(), {})
		for part: String in mapping:
			if String(mapping[part]) != Palette.ATLAS_PREFIX:
				classes[part] = mapping[part]
		Palette.apply_class_materials(tree, classes)
		var crowns: Array[Node] = []
		for part in Palette._walk(tree):
			if part is MeshInstance3D and Palette.is_crown_material((part as MeshInstance3D).material_override):
				crowns.append(part)
		for c in crowns:
			c.get_parent().remove_child(c)
			c.free()
		for part in Palette._walk(tree):
			if part is MeshInstance3D and Palette.is_core_material((part as MeshInstance3D).material_override):
				Palette.shade_core(part as MeshInstance3D)
		holder.remove_child(box)
		box.free()


func _bake_decor(cliffs: Node3D, decor: Node3D, scen: Node3D) -> void:
	if OS.get_cmdline_user_args().has("--no-batch"):
		return
	TrackDecorBatch.bake(cliffs)
	TrackDecorBatch.bake(decor, decor.get_node_or_null(^"Sway") as SwayDriver)
	TrackDecorBatch.bake(scen)

func _build_excavator(frac: float, spec: Dictionary = {}) -> void:
	# Modelul vine din spec (`model` pe HazardMarker); fara el e excavatorul de
	# azi, rusted_digger integral pe rust_metal. Un model declarat fara
	# `tri_class` trece pe clasele pe PARTI, ca bolovanul cu model
	# (`_build_rockfall`). Rigul altui model trebuie sa stea in ±0.1 m fata de
	# rusted_digger: cutia bratului e potrivita de mana (excavator_hazard.gd).
	const RIG := "res://assets/models/vehicles/rusted_digger.glb"
	var path := String(spec.get("model", RIG))
	if not ResourceLoader.exists(path):
		return
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p := baked[idx]
	var dir := (baked[(idx + 1) % n] - p).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var excavator := ExcavatorHazard.new()
	# Era un excavator de PLASTIC din tema "lada de nisip". Cel nou e construit
	# la scara lumii — corpul lui de 3.73 m e practic cat cel vechi inmultit cu
	# 0.75, deci scara devine 1.0 si colizoarele se recalibreaza in hazard.
	excavator.model_scene = load(path)
	# Colizoarele raman ale rigului de referinta (vezi `collider_scene`).
	if path != RIG and ResourceLoader.exists(RIG):
		excavator.collider_scene = load(RIG)
	excavator.model_scale = 1.0
	excavator.model_class = String(spec.get("tri_class",
		"" if spec.has("model") else "rust_metal"))
	excavator.ai_dice = bool(spec.get("excavator_ai_dice", false))
	excavator.soft_contact = bool(spec.get("excavator_soft_contact", false))
	add_child(excavator)
	# Corpul sta PE marginea soselei (blocheaza banda exterioara),
	# bratul coboara spre centru — lasa o strecuratoare pe interior.
	var park := p + side * (width_at(frac) * 0.8)
	excavator.look_at_from_position(park, p, Vector3.UP) # bratul spre drum

## Dinozaurul de plastic: landmark care "priveste" cursa de pe margine.
func _build_dino(frac: float, side_sign: float) -> void:
	const PATH := "res://assets/models/props/dino_bones.glb"
	if not ResourceLoader.exists(PATH):
		return
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p := baked[idx]
	var side := _side_at(idx) * side_sign
	var dino := StaticBody3D.new()
	dino.add_to_group("dinos")
	# Era un dinozaur de PLASTIC din tema "lada de nisip". Acum e un schelet
	# fosilizat partial dezgropat — acelasi rol de reper, dar unul dintre cele
	# mai puternice clisee vizuale ale desertului american.
	var scene := load(PATH) as PackedScene
	var model := _extract_glb_node(scene, "Dino_Skeleton")
	if model == null:
		return
	var aabb := model_aabb(model)
	dino.add_child(model)
	Palette.apply_world_material(model)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	# Inaltimea masurata; raza din amprenta pe X, NU din diagonala — silueta are
	# coada lunga (9 m pe Z la modelul actual), iar un cilindru care s-o acopere
	# ar fi un gard invizibil de 4.5 m raza langa sosea.
	cyl.radius = maxf(aabb.size.x * 0.5, 0.5)
	cyl.height = maxf(aabb.size.y, 0.5)
	shape.shape = cyl
	shape.position = Vector3.UP * (aabb.position.y + aabb.size.y * 0.5)
	dino.add_child(shape)
	add_child(dino)
	# 12 m de la marginea asfaltului, nu 6: la 6 statea in banda in care
	# TrackCliffs ridica peretii (OFFSET_OUTER 1.2 .. CORNER 5.0) si silueta
	# s-ar fi pierdut in stanca. Un sit de sapaturi nu sta oricum pe acostament.
	var stand := p + side * (width_at(frac) + 12.0)
	# Chiar la nivelul solului, nu la cota drumului. Comentariul de aici spunea
	# deja "la nivelul solului", dar terenul nu-l onora: statea la o cota fixa in
	# lume, deci pe portiunile inaltate landmark-ul ramanea suspendat in aer.
	stand.y = _sampler.ground_y(stand.x, stand.z)
	dino.look_at_from_position(stand, Vector3(p.x, stand.y, p.z), Vector3.UP)
	_scatter_bones(scene, stand, frac)


## Oase razlete in jurul scheletului. Fara ele, un schelet singur pe nisip
## citeste ca o statuie; cu ele, locul citeste ca un SIT — si asta e diferenta
## dintre un obiect si un moment de pe tur. Costa 24-36 de triunghiuri bucata.
func _scatter_bones(scene: PackedScene, center: Vector3, frac: float) -> void:
	const PICKS := ["Bone_A", "Bone_B", "Bone_C"]
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + int(frac * 1000.0)
	for i in range(7):
		var bone := _extract_glb_node(scene, PICKS[rng.randi_range(0, 2)])
		if bone == null:
			continue
		# Inel in jurul scheletului, nu peste el: sub 6 m ar intra in coaste.
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(6.0, 16.0)
		var spot := center + Vector3(cos(ang), 0.0, sin(ang)) * dist
		spot.y = _sampler.ground_y(spot.x, spot.z) - 0.08 # putin ingropate
		add_child(bone)
		Palette.apply_world_material(bone)
		bone.global_position = spot
		bone.rotation = Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.0,
			TAU), rng.randf_range(-0.25, 0.25))

## Arcada de stanca peste sosea — singurul landmark prin care TRECI, nu pe
## langa care treci.
##
## Nu poate merge prin _LANDMARKS din doua motive: alea se aseaza lateral, la
## `half_width + gap`, iar asta straddleaza drumul; si coliziunea nu poate veni
## din AABB, fiindca AABB-ul unei arcade include golul si ar zidi soseaua.
## Proxy-urile `Arch_L_col` / `Arch_R_col` din GLB sunt raspunsul — aceeasi
## conventie ca la cliff_wall. Traversa NU primeste coliziune: nicio masina
## n-ar trebui s-o atinga, iar o forma concava acolo e o capcana.
func _build_arch(frac: float) -> void:
	# Modelul arcadei e cheie de tema (`arch_model`); implicitul e vechiul
	# `rock_arch.glb`, deci toate celelalte piste raman bit-identice.
	var PATH := String(theme_flag("arch_model",
		"res://assets/models/rocks/rock_arch.glb"))
	if not ResourceLoader.exists(PATH):
		return
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p := baked[idx]
	var dir := (baked[(idx + 1) % n] - p).normalized()
	var body := StaticBody3D.new()
	body.add_to_group("arches")
	var model := (load(PATH) as PackedScene).instantiate() as Node3D
	# Proxy-urile de coliziune ies din arborele vizual si devin cutii.
	for child in model.get_children():
		var nm := String(child.name)
		if not nm.ends_with("_col"):
			continue
		var mi := child as MeshInstance3D
		model.remove_child(child)
		if mi != null and mi.mesh != null:
			var aabb := mi.mesh.get_aabb()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = aabb.size
			shape.shape = box
			shape.position = mi.position + aabb.position + aabb.size * 0.5
			body.add_child(shape)
		child.queue_free()
	# Un arc fara proxy-uri `_col` (kitul Monument Valley) isi ia colizorul din
	# mesh-ul lui: trimesh pe perete si grohotis, FARA calota (placa de sus, la
	# 11,5+ m, peste golul de 8,95 m). Concav e ok aici: golul masurat e 15,45 m,
	# iar soseaua (semilatime 5,5 m) trece la 2,4 m de intradosul picioarelor.
	if body.get_child_count() == 0:
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).ends_with("_Cap") or mi.mesh == null:
				continue
			var trimesh := mi.mesh.create_trimesh_shape()
			if trimesh == null:
				continue
			var tshape := CollisionShape3D.new()
			tshape.shape = trimesh
			tshape.transform = mi.transform
			body.add_child(tshape)
		# Si CAMERA trebuie oprita de arc: puntea (9-13 m) e peste capul masinii
		# dar sub camera de joc (10 m sus, 12,5 m in spate), iar fara asta
		# `ProbeCameraSolid` gaseste camera in spatele puntii la frac 0.438-0.442
		# (masina iese de sub arc si dispare in perete). Pe layerul de blocare,
		# `ChaseCamera._unclip` o trage in fata puntii, ca la portile din Kyoto.
		body.collision_layer |= CAMERA_BLOCKER_LAYER
	body.add_child(model)
	add_child(body)
	# Arcada e integral roca — primeste trim sheet-ul de clasa. Piatra
	# LOCULUI: pe temele cu `rock_class` declarat (granitul alpin, pe Baikal)
	# ia clasa aia, altfel gresia canionului — o arcada de gresie portocalie
	# peste un lac inghetat se vedea din prima captura.
	#
	# `arch_classes` (prefix -> clasa) bate `rock_class`: un arc spart pe noduri
	# (perete / grohotis / calota) isi ia clasa pe parti, ca orizontul.
	var arch_classes: Dictionary = theme_flag("arch_classes", {})
	var arch_cls := String(theme_flag("rock_class", ""))
	if not arch_classes.is_empty():
		Palette.apply_class_materials(model, arch_classes)
	elif arch_cls.is_empty():
		Palette.apply_rock_material(model)
	else:
		Palette.apply_triplanar_class(model, arch_cls)
	var stand := p
	stand.y = _sampler.ground_y(p.x, p.z)
	body.global_position = stand
	# Deschiderea arcadei e pe X-ul modelului, deci privirea se aliniaza cu
	# directia de mers: soseaua trece prin gol, nu pe langa un picior.
	body.global_basis = Basis.looking_at(dir, Vector3.UP)


## Clasele de suprafata ale portalului de mina (#130). Prefixele sunt numele
## pieselor din GLB; "tri:" = proiectie triplanara in spatiul lumii, ca movila
## sa-si continue straturile in faleza de care se sprijina.
## Ce nu apare aici (Portal_Trim, MineCart_Trim) cade pe atlas: gura minei
## traieste din intuneric plat, iar minereul din culoarea de material desfacut.
## Id-uri de sonda pentru prop-urile hero care NU sunt in `_LANDMARKS`. Stau
## peste intervalul tabelului ca sa nu se ciocneasca de el.
const SHOT_MINE: int = 20

## Clasele de suprafata ale lui props_junk.glb (butoaie, lazi, cauciucuri).
##
## Constanta exista INAINTE de consumatorul ei, si intentionat: din #131
## butoaiele si lazile au UV-uri REALE (se misca — sunt bump-abile — deci
## triplanarul de lume le-ar face textura sa inoate). Cine le pune pe pista
## (issue #7) TREBUIE sa treaca prin `Palette.apply_class_materials` cu maparea
## asta. Cu `apply_world_material`, atlasul citit pe UV-uri reale ar matura
## toata paleta si un butoi ar iesi in dungi, inclusiv prin sloturile magenta.
## Cauciucurile lipsesc din tabel deliberat: negrul curat E cauciucul.
const PROPS_JUNK_CLASSES := {
	"Barrel_": "rust_metal",
	"Crate_": "wood",
}

const _MINE_CLASSES := {
	"Portal_Rock": "tri:rock",
	"Portal_Wood": "wood",
	"MineRail_Wood": "wood", "MineRail_Metal": "rust_metal",
	"MineCart_Wood": "wood", "MineCart_Metal": "rust_metal",
}

## Intrare de mina lipita de peretele de faleza, cu sina si vagonet asezate
## separat — de aia sunt trei GRUPURI in GLB si nu unul. Din #130 fiecare grup
## e la randul lui spart pe clase de material, deci se extrag dupa PREFIX.
func _build_mine(frac: float, side_sign: float) -> void:
	const PATH := "res://assets/models/buildings/mine_portal.glb"
	if not ResourceLoader.exists(PATH):
		return
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p := baked[idx]
	var side := _side_at(idx) * side_sign
	var scene := load(PATH) as PackedScene
	var portal := _extract_glb_group(scene, "Portal")
	if portal == null:
		return
	var body := StaticBody3D.new()
	body.add_to_group("mines")
	# Portalul nu e un `_LANDMARKS`, dar e tot un prop hero care merita verificat
	# in cadru. Id de sonda peste intervalul tabelului (vezi `shot_id`).
	body.set_meta("shot_id", SHOT_MINE)
	var aabb := model_aabb(portal)
	body.add_child(portal)
	# Cutie pe amprenta portalului: e o masa compacta, deci AABB-ul e corect
	# aici (spre deosebire de bratul excavatorului, vezi ONBOARDING).
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = aabb.size
	shape.shape = box
	shape.position = aabb.position + aabb.size * 0.5
	body.add_child(shape)
	add_child(body)
	Palette.apply_class_materials(portal, _MINE_CLASSES)
	var stand := p + side * (width_at(frac) + 16.0)
	stand.y = _sampler.ground_y(stand.x, stand.z)
	body.look_at_from_position(stand, Vector3(p.x, stand.y, p.z), Vector3.UP)
	# Sina iese din gura minei spre drum; vagonetul rasturnat langa ea.
	for pair: Array in [["MineRail", 7.0, 0.0], ["MineCart", 5.0, 3.2]]:
		var piece := _extract_glb_group(scene, String(pair[0]))
		if piece == null:
			continue
		var spot := stand - side * float(pair[1]) \
			+ side.cross(Vector3.UP).normalized() * float(pair[2])
		spot.y = _sampler.ground_y(spot.x, spot.z)
		add_child(piece)
		Palette.apply_class_materials(piece, _MINE_CLASSES)
		piece.look_at_from_position(spot, Vector3(p.x, spot.y, p.z), Vector3.UP)
	_build_mine_camp(stand, side)


## Gramada de unelte din jurul gurii de mina: butoaie, lazi, cauciucuri.
##
## Pozitiile sunt SCRISE, nu trase la sorti — asta e toata diferenta dintre un
## set si scatter. Decorul procedural imprastie deja obiecte pe toata pista;
## ce nu avea pista era un loc unde obiectele stau IMPREUNA si spun ceva
## ("aici s-a descarcat vagonetul"). Un cluster citit corect valoreaza cat
## douazeci de butoaie presarate, si costa de douazeci de ori mai putin.
##
## Sistemul de coordonate e cel al sinei de deasupra: `toward` = metri spre
## sosea fata de gura minei, `along` = metri lateral (pozitiv in aceeasi parte
## ca vagonetul, ca gramada sa se stranga in jurul lui). `yaw` e rotatia in
## grade fata de directia „cu fata la drum" — la un butoi conteaza doar ca
## piesele vecine sa nu iasa aliniate ca la raft.
## Cele doua ACCENTE de culoare (#149) stau amandoua aici, si asta e regula, nu
## intamplarea: style_bible §1 lasa masinilor monopolul suprafetelor saturate,
## deci o pata de rosu sau de albastru in decor e o resursa care se cheltuie pe
## un set, ca sa-i tragi ochiul acolo. Imprastiate pe margine ar concura chiar
## lucrul pe care trebuie sa-l urmaresti — masina din fata.
##
## Containerul e lipit de peretele minei dinadins: `painted_metal` se citeste
## RECE pe nisip, deci are nevoie de o structura langa el. Singur pe dune ar
## arata a greseala de paleta.
const _MINE_CAMP := [
	# Punctul de descarcare, langa vagonet: doua butoaie si o lada.
	{"node": "Barrel_A", "toward": 4.3, "along": 4.5, "yaw": 15.0, "bump": true, "shape": "cylinder"},
	{"node": "Barrel_B", "toward": 3.5, "along": 5.4, "yaw": -40.0, "bump": true, "shape": "cylinder"},
	{"node": "Crate_A", "toward": 5.4, "along": 5.1, "yaw": 24.0, "bump": true},
	{"node": "Tarp_A", "toward": 4.9, "along": 6.3, "yaw": -8.0},
	# Depozitul, lipit de peretele minei, pe partea cealalta a sinei.
	{"node": "TyreStack", "toward": 7.6, "along": -3.4, "yaw": 0.0, "bump": true, "shape": "cylinder"},
	{"node": "Crate_B", "toward": 9.2, "along": -2.6, "yaw": -18.0, "bump": true},
	{"node": "Tyre", "toward": 6.0, "along": -4.5, "yaw": 0.0, "bump": true, "shape": "cylinder"},
	{"node": "Container_A", "toward": 8.4, "along": -4.6, "yaw": 8.0},
]


func _build_mine_camp(stand: Vector3, side: Vector3) -> void:
	const PATH := "res://assets/models/props/props_junk.glb"
	if not ResourceLoader.exists(PATH):
		return
	var scene := load(PATH) as PackedScene
	var along := side.cross(Vector3.UP).normalized()
	# Cu fata la drum, adica invers decat `side` (care arata dinspre sosea spre
	# mina). Butoaiele n-au fata, dar lazile au muchii, si un rand de cutii
	# paralele cu drumul citeste altfel decat unul pieziș.
	var base_yaw := atan2(-side.x, -side.z)
	for item: Dictionary in _MINE_CAMP:
		var piece := _extract_glb_node(scene, String(item["node"]))
		if piece == null:
			continue
		# Clasele, NU atlasul: butoaiele si lazile au UV-uri reale din #131, iar
		# `apply_world_material` ar citi atlasul pe ele si le-ar face dungi prin
		# toata paleta. Cauciucurile nu sunt in tabel si cad pe atlas — negrul
		# curat E cauciucul (vezi PROPS_JUNK_CLASSES).
		Palette.apply_class_materials(piece, PROPS_JUNK_CLASSES)
		add_child(piece)
		var spot := stand - side * float(item["toward"]) \
			+ along * float(item["along"])
		spot.y = _sampler.ground_y(spot.x, spot.z)
		piece.global_position = spot
		piece.rotation.y = base_yaw + deg_to_rad(float(item["yaw"]))
		# Butoaiele, lazile si cauciucurile se imprastie (#7, #489): pana acum
		# erau fantome — masina trecea prin ele. Prelata (plata) si containerul
		# (prea mare pentru pragul din BumpProp) raman cum erau. Butoaiele si
		# cauciucurile sunt cilindri (`shape`): lovite, se rostogolesc; lazile raman cutii.
		if bool(item.get("bump", false)):
			BumpProp.wrap(piece, {"shape": String(item.get("shape", "box"))})

## Tabel de landmark-uri hero. id -> model GLB + cum se aseaza:
##   gap    = cat de departe de marginea soselei sta (m)
##   col    = forma de coliziune ("cyl" / "box" / "none")
##   radius = raza cilindrului, DOAR pentru "cyl" (vezi mai jos de ce ramane)
##   spin   = primeste scriptul windmill.gd (roata "Blades" care se invarte)
##
## Ce NU mai sta aici: inaltimea si latimea. Se citesc din AABB-ul modelului, ca
## la clustere si cactusi (vezi comentariul din track_decor._add_cluster) —
## regenerezi GLB-ul cu alte cote si coliziunea le urmeaza singura.
##
## Tabelul avea cotele scrise de mana si DOUA din ele erau deja gresite:
## benzinaria era declarata 6.0 pe Z cand modelul are 6.58 (0.58 m de cladire
## prin care treceai), iar moara 9.0 cand turnul are 10.10. Nimic nu le verifica,
## fiindca nimic nu compara un numar dintr-un dictionar cu geometria.
##
## Raza ramane in tabel pentru ca NU e o masuratoare, e o decizie: un turn pe
## patru picioare are amprenta de ~4.6 m, dar vrem sa lovesti picioarele, nu un
## cilindru gras care inghite spatiul dintre ele.
const _LANDMARKS := {
	# "tri_class": tot subarborele primeste clasa triplanara respectiva —
	# doar pentru assets dintr-un singur material dominant (turnul e integral
	# metal ruginit). Cele cu mai multe materiale trec prin "classes" + parti
	# numite, ca village_house.
	0: {"path": "res://assets/models/buildings/water_tower.glb",
		"gap": 10.0, "col": "cyl", "radius": 2.4, "spin": false,
		"tri_class": "rust_metal"},
	# Benzinaria: patru clase de suprafata. Ce ramane pe atlas (Gas_Trim) ramane
	# din motive — geamurile isi iau adancimea falsa din slotul cel mai inchis,
	# iar panoul, fascia rosie si steaua sunt accente de culoare pe care o
	# textura le-ar sterge.
	1: {"path": "res://assets/models/buildings/gas_station.glb",
		"gap": 9.0, "col": "box", "spin": false,
		"classes": {"Gas_Wood": "wood", "Gas_Rust": "rust_metal",
			"Gas_Concrete": "concrete"}},
	# Moara: lemn SI metal, deci nu poate lua o clasa "pe tot subarborele" ca
	# turnul. Piesele Mill_Wood/Mill_Metal/Blades au UV-uri reale (proiectie
	# cubica); Mill_Trim ramane pe atlas — vana albastra e singurul accent de
	# culoare al morii, iar apa din jgheab e un slot, nu o textura.
	# ATENTIE: `Blades` se roteste, deci UV-uri reale, NU triplanar de lume.
	2: {"path": "res://assets/models/buildings/windmill.glb",
		"gap": 11.0, "col": "cyl", "radius": 1.6, "spin": true,
		"classes": {"Mill_Wood": "wood", "Mill_Metal": "rust_metal",
			"Blades": "rust_metal"}},
	3: {"path": "res://assets/models/signs/route66_sign.glb",
		"gap": 3.5, "col": "none", "spin": false},
	# Ecran de drive-in: 20.6 m lat si 10.8 m inalt, cel mai lat lucru construit
	# de pe pista. Sta departe de sosea nu ca sa nu-l lovesti, ci ca sa incapa in
	# cadru — de la 9 m ai doar tabla in fata.
	# Doar scheletul primeste textura. Fata ecranului RAMANE pe atlas: e cea mai
	# deschisa si cea mai curata suprafata din cadru, si asta e tot rostul
	# obiectului — o textura de metal peste ea ar face-o inca un perete ruginit.
	4: {"path": "res://assets/models/buildings/drive_in_screen.glb",
		"gap": 15.0, "col": "box", "spin": false,
		"classes": {"DriveIn_Metal": "rust_metal"}},
	# Stalpul GAS: 13.7 m, cel mai INALT. Raza mica intentionat — vrem sa lovesti
	# stalpul, nu un cilindru de 1.9 m in jurul unui obiect subtire.
	5: {"path": "res://assets/models/signs/gas_pole_sign.glb",
		"gap": 5.0, "col": "cyl", "radius": 0.55, "spin": false},
	# Casa de sat (Okinawa) — PILOTUL texturilor de clasa: partile House_Roof/
	# House_Plaster/House_Stone au UV-uri reale si primesc texturile din
	# assets/textures/classes/ prin cheia "classes"; lemnaria si nisipul raman
	# pe atlas. Raza de coliziune acopera cladirea, nu limba de nisip — poti
	# rula peste marginea curtii, dar nu prin casa.
	6: {"path": "res://assets/models/buildings/village_house.glb",
		"gap": 10.0, "col": "cyl", "radius": 2.6, "spin": false,
		"classes": {"House_Roof": "roof_tiles", "House_Plaster": "plaster",
			"House_Stone": "stone_wall"}},
	# --- Okinawa (#102 / #103) ------------------------------------------------
	#
	# Farul: 9.1 m, cel mai inalt reper al insulei. Raza 1.1 acopera TURNUL, nu
	# soclul de piatra de 1.6 — poti calca treapta soclului, dar nu treci prin
	# turn. Sta departe (12 m) fiindca rolul lui e sa se vada de pe jumatate de
	# tur; de la 5 m nu mai vezi decat benzi rosii.
	7: {"path": "res://assets/models/buildings/lighthouse.glb",
		"gap": 12.0, "col": "cyl", "radius": 1.1, "spin": false,
		"classes": {"Lighthouse_Stone": "stone_wall",
			"Lighthouse_White": "plaster"}},
	# Poarta de piatra: singurul landmark peste care se TRECE, deci "none".
	# O cutie de coliziune pusa pe deschiderea ei ar fi zidit drumul, iar
	# stalpii stau oricum dincolo de marginea asfaltului prin `gap`.
	8: {"path": "res://assets/models/structures/stone_gate_torii.glb",
		"gap": 1.2, "col": "none", "spin": false,
		"classes": {"Torii_Stone": "stone_wall", "Torii_Roof": "roof_tiles"}},
	# Perechea de shisa: DOUA id-uri, nu unul cu doua modele. `_build_landmark`
	# aseaza tot ce e intr-un GLB la o singura pozitie, deci perechea se face
	# din doua intrari puse pe laturi opuse la aceeasi fractie (vezi
	# `Track05._landmark_spots`). Traditia: gura deschisa in dreapta.
	9: {"path": "res://assets/models/props/shisa_statue.glb",
		"gap": 2.2, "col": "box", "spin": false,
		"classes": {"Shisa_Base": "stone_wall", "Shisa_Stone": "concrete"}},
	10: {"path": "res://assets/models/props/shisa_statue_closed.glb",
		"gap": 2.2, "col": "box", "spin": false,
		"classes": {"Shisa_Base": "stone_wall", "Shisa_Stone": "concrete"}},
	# Zidul gusuku: cutie de coliziune, nu cilindru — un zid de 8 m e lung, iar
	# un cilindru in jurul lui ar fi inghitit jumatate de sosea.
	11: {"path": "res://assets/models/structures/gusuku_wall.glb",
		"gap": 4.5, "col": "box", "spin": false,
		"classes": {"Gusuku_Wall": "stone_wall"}},
	# --- Desert -----------------------------------------------------------
	#
	# Baraca minerului. Casa de sat (id 6) e tot o cladire mica, dar e Okinawa —
	# tigla, tencuiala, piatra de gusuku — deci nu se refoloseste pe desert.
	# `Shack_Trim` (usa, geamul, pragul) NU e mapat si cade pe atlas, dinadins:
	# usa si geamul sunt cele mai inchise suprafete din obiect, iar contrastul
	# lor cu lemnul spalat de soare e ce face silueta sa se citeasca de la 60 m.
	# O textura de lemn peste ele le-ar aduce la valoarea peretelui.
	#
	# Id 12, nu 7: baraca s-a nascut pe id 7 (#150) in acelasi timp in care
	# farul insulei si-l lua tot pe 7 (#103), pe alta ramura. Insula a pastrat
	# 7-11 fiindca `Track05._landmark_spots` le referea deja din COD; baraca era
	# referita doar din datele lui Track01, deci ea s-a mutat. Cand adaugi un
	# landmark nou, ia urmatorul id LIBER si verifica intai ramurile deschise.
	12: {"path": "res://assets/models/buildings/miner_shack.glb",
		"gap": 12.0, "col": "box", "spin": false,
		"classes": {"Shack_Wood": "wood", "Shack_Roof": "rust_metal"}},
	# --- Alpii (#223) ---------------------------------------------------------
	#
	# Kitul alpin (#226) e INTEGRAL pe atlasul de paleta — vezi antetul lui
	# build_alpine_buildings.py. Deci NICIUNA dintre intrarile de mai jos n-are
	# "classes": culoarea vine din sloturi, iar a le da texturi de clasa ar
	# insemna sa re-exportam GLB-uri care sunt deja corecte, ca sa castigam un
	# detaliu pe care ceata il inghite oricum la 90 m.
	#
	# Biserica: 14 m cu tot cu turla, cel mai inalt lucru construit din sat si
	# reperul lui de franare. Sta la 11 m — de la 5 m turla iese din cadru si
	# reperul devine un zid alb (aceeasi lectie ca la ecranul de drive-in).
	13: {"path": "res://assets/models/buildings/alpine_church.glb",
		"gap": 11.0, "col": "cyl", "radius": 2.2, "spin": false},
	# Chalet-urile: cutie, nu cilindru. Sunt dreptunghiulare si LATE (14.1 x
	# 11.1 m cel mare), iar un cilindru in jurul lor ar inghiti curtea.
	14: {"path": "res://assets/models/buildings/mountain_chalet_large.glb",
		"gap": 9.0, "col": "box", "spin": false},
	15: {"path": "res://assets/models/buildings/mountain_chalet_small.glb",
		"gap": 7.5, "col": "box", "spin": false},
	# Statia de telecabina: 14 m lata, se aseaza pe culme. `gap` mic (6 m)
	# fiindca acolo drumul trece pe un umar ingust — la 12 m ar pluti pe panta
	# de dincolo de creasta.
	16: {"path": "res://assets/models/buildings/cable_car_station.glb",
		"gap": 6.0, "col": "box", "spin": false},
	# Pilonul: 18.2 m, cel mai INALT obiect din joc. Raza 0.9 acopera stalpul,
	# nu bratele de sus — vrem sa lovesti piciorul, ca la stalpul GAS.
	17: {"path": "res://assets/models/structures/cable_car_pylon.glb",
		"gap": 8.0, "col": "cyl", "radius": 0.9, "spin": false},
	# Podul peste parau: se TRECE pe langa el, deci fara coliziune proprie —
	# parapetii lui sunt geometrie decorativa langa drum, iar un colizor acolo
	# ar strange soseaua exact unde pista are nevoie de latime.
	18: {"path": "res://assets/models/structures/stream_bridge.glb",
		"gap": 2.0, "col": "none", "spin": false},
	# Indicatorul de drum alpin: reper mic, fara coliziune, ca semnul Route 66.
	19: {"path": "res://assets/models/signs/alpine_signpost.glb",
		"gap": 3.0, "col": "none", "spin": false},
}

## Prop "hero" asezat cu intentie pe marginea pistei, ca reper vizual
## (style_bible §7: landmark dominant la cateva secunde; NICIODATA inalt in
## apexul virajului). Turnul de apa/moara stau retrase, cu coliziune; semnul
## e doar vizual. Moara primeste windmill.gd ca sa i se invarta roata.
func _build_landmark(frac: float, side_sign: float, id: int) -> void:
	if not _LANDMARKS.has(id):
		return
	var info: Dictionary = _LANDMARKS[id]
	var path: String = info["path"]
	if not ResourceLoader.exists(path):
		return
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var p := baked[idx]
	var side := _side_at(idx) * side_sign
	var model := (load(path) as PackedScene).instantiate() as Node3D
	# Masurat INAINTE de set_script si de orice scalare — pe urma nodul "Blades"
	# al morii ajunge sa fie rotit de windmill.gd si AABB-ul n-ar mai fi al
	# pozitiei de repaus.
	var aabb := model_aabb(model)
	if info["spin"]:
		model.set_script(load("res://scenes/props/windmill.gd"))
	var root: Node3D
	if info["col"] == "none":
		root = Node3D.new()
	else:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		if info["col"] == "box":
			var box := BoxShape3D.new()
			box.size = aabb.size
			shape.shape = box
			# Centrat pe AABB-ul real, nu presupus simetric fata de origine:
			# benzinaria e decalata pe Z fata de pivotul ei.
			shape.position = aabb.position + aabb.size * 0.5
		else: # "cyl"
			var cyl := CylinderShape3D.new()
			cyl.radius = info["radius"]
			cyl.height = aabb.size.y
			shape.shape = cyl
			shape.position = Vector3.UP * (aabb.position.y + aabb.size.y * 0.5)
		body.add_child(shape)
		root = body
	root.add_to_group("landmarks")
	# Eticheta pentru sonde: ca `snapshot.gd --landmark=` sa poata cere un prop
	# anume in loc sa ghiceasca fractia la care il prinde in cadru. Nu are
	# niciun rol de gameplay.
	root.set_meta("shot_id", id)
	root.add_child(model)
	add_child(root)
	# Atlasul comun pe tot subarborele (fara el, GLB-ul iese alb). Moara si-l
	# aplica singura in _ready, dar celelalte prop-uri il primesc aici.
	# Landmark-urile cu "classes" isi mapeaza partile pe texturile de clasa;
	# "tri_class" imbraca tot subarborele intr-o clasa triplanara (assets
	# dintr-un singur material); nodurile nemapate cad pe atlas.
	if info.has("classes"):
		Palette.apply_class_materials(root, info["classes"])
	elif info.has("tri_class"):
		Palette.apply_triplanar_class(root, info["tri_class"])
	else:
		Palette.apply_world_material(root)
	var stand := p + side * (width_at(frac) + float(info["gap"]))
	# Impins lateral daca ar cadea in canal, nu sters: un landmark e asezat DE
	# MANA la o fractie anume (vezi _landmark_spots), deci disparitia lui tacuta
	# ar fi mai rea decat mutarea. Se cauta primul loc pe raza lui care nu mai e
	# apa; daca nici la dublul distantei nu e uscat, atunci chiar se renunta.
	#
	# Fara pasul asta, o cabana declarata la 0.941 pe Alpii ajungea sa pluteasca
	# peste albia paraului de la 0.937 — cota ei venea din ground_y, adica de pe
	# fundul rapei, iar cladirea ramanea in aer deasupra apei.
	if _sampler.channel_mix(stand.x, stand.z) > 0.3:
		var pushed := false
		for step in range(1, 7):
			var probe := p + side * (width_at(frac) + float(info["gap"])
				+ float(step) * 8.0)
			if _sampler.channel_mix(probe.x, probe.z) <= 0.3:
				stand = probe
				pushed = true
				break
		if not pushed:
			root.queue_free()
			return
	# Chiar la nivelul solului, nu la cota drumului. Comentariul de aici spunea
	# deja "la nivelul solului", dar terenul nu-l onora: statea la o cota fixa in
	# lume, deci pe portiunile inaltate landmark-ul ramanea suspendat in aer.
	stand.y = _sampler.ground_y(stand.x, stand.z)
	root.look_at_from_position(stand, Vector3(p.x, stand.y, p.z), Vector3.UP)

func _build_hose(frac: float) -> void:
	# Modelul sursei e TEMATIC, si poate lipsi cu totul. Pe Okinawa banda uda
	# vine din mare, deci o conducta de santier langa ea ar fi fost o piesa
	# importata din alta pista — `WaterHose` accepta `model == null` si ramane
	# doar cu balta si zona de grip taiat.
	var path: String = theme_flag("hose_model",
		"res://assets/models/props/pipe_leak.glb")
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var dir := (baked[(idx + 1) % n] - baked[idx]).normalized()
	var hose := WaterHose.new()
	# Era un FURTUN DE GRADINA care traversa soseaua intr-un canion de desert.
	# Conducta sparta face acelasi lucru mecanic — banda uda, grip aproape zero —
	# dar apartine peisajului.
	if not path.is_empty() and ResourceLoader.exists(path):
		hose.model = _extract_glb_node(load(path) as PackedScene, "Pipe_Broken")
	hose.road_width = width_at(frac) * 2.0
	add_child(hose)
	hose.global_position = baked[idx]
	hose.global_basis = Basis.looking_at(dir, Vector3.UP) # +X = marginea din dreapta


## Valul care spala soseaua (#106). E acelasi hazard de apa ca furtunul — banda
## uda si taierea de grip vin amandoua din `WaterHazard` — doar ca sursa se misca
## si uda doar cat trece.
func _build_wave_surge(frac: float, travel_sign: float = 1.0) -> void:
	var n := baked.size()
	if n == 0:
		return
	# Fara mare in tema, valul nu se construieste DELOC — si spune de ce.
	#
	# Pana la #247 asta nu se putea intampla: valul se declara numai din cod, iar
	# singura pista care il cerea era o insula. De cand se poate pune din editor
	# (`custom_wave_fracs`), un val cerut pe Dunele ar fi iesit o creasta de apa
	# plutind peste desert, la o cota luata din senin — vizibil absurd, dar tacut
	# in cod. Refuzul cu mesaj e conventia pistelor: scurtaturile prost desenate
	# se plang tot in Output, in loc sa se construiasca gresit.
	if not theme_flag("water", false):
		push_warning(("%s: val cerut la fractia %.3f, dar tema '%s' n-are mare "
			+ "— valul se sare (are nevoie de o linie a apei)")
			% [track_name, frac, theme_decor])
		return
	var idx := int(frac * float(n)) % n
	var wave := WaveSurge.new()
	# Directia de mers: perpendicular pe sosea, dinspre larg spre uscat. Nu se
	# alege la zar — pe un dig marea vine de pe o parte anume, iar un val care
	# porneste din interiorul insulei ar fi absurd.
	#
	# `travel_sign` (-1 = spre stanga, vezi HazardMarker.wave_travel): decizia
	# dezvoltatorului, #609. `_side_at` e DREAPTA drumului, deci +1 = creasta
	# merge spre dreapta. Tot restul valului (spuma, stropi, imbrancitura) se
	# ia din `travel_dir`, deci un singur semn le intoarce pe toate.
	wave.travel_dir = _side_at(idx) * (-1.0 if travel_sign < 0.0 else 1.0)
	wave.sweep = width_at(frac) * 3.2
	wave.road_width = width_at(frac) * 2.0
	# Creasta cat DOUA latimi de drum. Nu e o cifra de gust: la o latime de drum
	# valul citea din masina ca un obiect care pluteste pe asfalt (captura din
	# #106), fiindca ochiul il compara cu marginile soselei. Peste ele, devine ce
	# trebuie sa fie — o portiune de drum acoperita de mare.
	wave.crest_length = width_at(frac) * 4.0
	# Linia apei, ca la tromba: fara ea valul traverseaza orizontal la cota
	# soselei si pluteste in aer cat e in larg. Aceeasi despartire ca peste tot —
	# cotele terenului le stie pista, nu hazardul.
	# Tema are mare (verificat la intrare), deci linia apei exista.
	wave.water_y = _sampler.mean_road_y() + sea_level_offset
	# Apa de pe drum e chiar MAREA: acelasi material, deci acelasi turcoaz,
	# aceeasi spuma animata si zero materiale in plus la numaratoarea garzii.
	# La adancime ~0 shaderul da nisip ud cu spuma peste el — exact ce ramane
	# in urma unui val care a trecut peste dig.
	wave.film_material = _water_material()
	# Defazaj derivat din fractie, ca doua valuri pe aceeasi pista sa nu bata la
	# unison — acelasi truc ca la SlidingHazard.
	wave.phase = fposmod(frac * 2.3, 1.0)
	# Pozitia INAINTE de add_child: `add_child` declanseaza `_ready`, iar acolo
	# valul isi retine ancora. Asezat dupa, ancora ar fi ramas la originea pistei
	# si valul ar fi maturat acolo — vezi nota de pe `WaveSurge._anchor`.
	wave.position = baked[idx]
	add_child(wave)

## Tromba de mini-typhoon care matura soseaua.
##
## Ce ii da pista si ce isi calculeaza singura: aici se hotaraste DOAR unde sta,
## incotro matura si unde e apa. Cat de sus arunca, cat tine masina in aer si pe
## unde o aduce inapoi sunt in hazard, fiindca sunt reglaje de feel; cotele
## terenului sunt aici, fiindca hazardul n-are acces la sampler — aceeasi
## despartire ca la `TrainHazard.ground_drop` si la pilonii podului.
func _build_typhoon(frac: float) -> void:
	var n := baked.size()
	var idx := int(frac * float(n)) % n
	var typhoon := TyphoonHazard.new()
	typhoon.name = "Typhoon%03d" % idx
	typhoon.road_half_width = half_width
	# Directia de maturat: perpendicular pe sosea. Ca la val, nu se alege la zar —
	# o tromba vine dinspre larg, nu din mijlocul insulei.
	typhoon.travel_dir = _side_at(idx)
	# Maturarea trece de ambele margini ale asfaltului cu o marja buna: tromba
	# trebuie sa se DEPARTEZE vizibil, nu doar sa iasa de pe banda. Cu 3.2 x
	# jumatatea de latime, capetele cad la ~22 m de axa, adica pe apa de o parte
	# si pe plaja de cealalta — acolo unde o vezi cum ridica altceva.
	typhoon.sweep = width_at(frac) * 3.2
	typhoon.phase = fposmod(frac * 2.3, 1.0)
	# Linia apei, in spatiul PISTEI si nu al trombei — vezi nota de pe
	# TyphoonHazard.water_y pentru de ce e altfel decat la podul mobil.
	typhoon.water_y = _sampler.mean_road_y() + sea_level_offset
	# Pozitia INAINTE de add_child, nu dupa. `add_child` declanseaza `_ready`, iar
	# `_ready` isi retine punctul de ancorare — asezat dupa, ancora ar fi ramas la
	# originea pistei si tromba ar fi maturat acolo. Exact capcana in care cazuse
	# `_build_wave_surge`, care scria pozitia dupa si apoi si-o suprascria in
	# fiecare cadru — reparata odata cu ancora valului.
	typhoon.position = baked[idx]
	add_child(typhoon)


## Popice pe marginile DESCHISE ale pistei (interior la nivelul solului,
## unde nu sunt pereti): delimitatoare fizice — stau cuminti pana le lovesti.
## Cele trei siluete din marker_post.glb si cat de des apare fiecare.
## Cel rupt e rar intentionat: daca fiecare al treilea stalp e frant, marginea
## drumului nu mai citeste ca marcaj, ci ca ruina.
const _MARKER_PICKS := [
	{"node": "Marker_A", "weight": 0.55}, # drept
	{"node": "Marker_B", "weight": 0.32}, # inclinat, lovit de o masina
	{"node": "Marker_C", "weight": 0.13}, # rupt la jumatate
]


## Betele cu stegulete ale DRUMULUI DE GHEATA (`_ice_ranges`).
##
## Pe gheata nu exista asfalt, borduri sau gard: culoarul e marcat cu bete de
## lemn infipte in gheata la ~20 m, cu un stegulet rosu in varf — asa arata
## un drum de iarna pe Baikal, si asa citeste jucatorul unde e „soseaua" pe o
## placa turcoaz fara margini. Steguletele flutura toate in ACEEASI directie —
## cea a vantului din tema — deci sunt si o informatie de gameplay: vezi de
## unde bate inainte sa te loveasca.
##
## Doua mesh-uri (lemn + rosu), fara coliziune: un bat de 6 cm nu e un
## obstacol, e un reper. Nimic pe pistele fara gheata.
const ICE_FLAG_SPACING_M: float = 20.0

func _build_ice_flags() -> void:
	if _ice_ranges().is_empty() or baked.is_empty():
		return
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wind_v: Variant = theme_flag("wind", null)
	var flutter := Vector3(1, 0, 0)
	if wind_v != null and (wind_v as Vector3).length() > 0.01:
		flutter = (wind_v as Vector3)
		flutter.y = 0.0
		flutter = flutter.normalized()
	var n := baked.size()
	var total := _dists[n]
	var d := 0.0
	var idx := 0
	var count := 0
	while d < total:
		while idx + 1 < _dists.size() and _dists[idx + 1] < d:
			idx += 1
		var i := idx % n
		if not is_ice_at(frac_at(i)) or _road_gap(i) \
				or _in_ice_field(frac_at(i)):
			d += ICE_FLAG_SPACING_M
			continue
		var dir := (baked[(i + 1) % n] - baked[i]).normalized()
		var side := _side_at(i)
		var on_axis := baked[i] + dir * (d - _dists[i])
		for sgn: float in [-1.0, 1.0]:
			var base := on_axis + side * (width_at_index(i) + 1.3) * sgn
			base.y -= 0.12 # infipt in placa, nu plutind la cota drumului
			_emit_ice_flag(wood, cloth, base, side, flutter)
			count += 1
		d += ICE_FLAG_SPACING_M
	if count == 0:
		return
	wood.generate_normals()
	cloth.generate_normals()
	var w := MeshInstance3D.new()
	w.name = "IceFlagSticks"
	w.mesh = wood.commit()
	w.material_override = _flat_material(Palette.color(Palette.WOOD_WEATHERED))
	add_child(w)
	var c := MeshInstance3D.new()
	c.name = "IceFlags"
	c.mesh = cloth.commit()
	c.material_override = _flat_material(Palette.color(Palette.KERB_RED))
	add_child(c)


func _emit_ice_flag(wood: SurfaceTool, cloth: SurfaceTool, base: Vector3,
		side: Vector3, flutter: Vector3) -> void:
	const H := 1.45
	const R := 0.035
	# Batul: prisma cu 4 fete (fara capace — nu se vad).
	var ax := side * R
	var az := side.cross(Vector3.UP).normalized() * R
	var top := base + Vector3.UP * H
	var corners := [base + ax + az, base - ax + az, base - ax - az, base + ax - az]
	for k in 4:
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % 4]
		var au := a + Vector3.UP * H
		var bu := b + Vector3.UP * H
		wood.add_vertex(a); wood.add_vertex(b); wood.add_vertex(au)
		wood.add_vertex(au); wood.add_vertex(b); wood.add_vertex(bu)
	# Steguletul: triunghi care pleaca din varf pe directia vantului.
	var tip := top + flutter * 0.42
	var low := top - Vector3.UP * 0.26
	cloth.add_vertex(top); cloth.add_vertex(tip); cloth.add_vertex(low)
	cloth.add_vertex(top); cloth.add_vertex(low); cloth.add_vertex(tip)


func _build_markers() -> void:
	if not ResourceLoader.exists("res://assets/models/signs/marker_post.glb"):
		return
	var scene := load("res://assets/models/signs/marker_post.glb") as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + 7 # alt sir decat decorul si orizontul
	var loop_poly := PackedVector2Array()
	for p in _points():
		loop_poly.append(Vector2(p.x, p.z))
	var n := baked.size()
	var placed := 0
	for i in range(0, n, 4): # un stalp la ~12m de margine deschisa
		if placed >= 110:
			break
		for side_sign: float in [-1.0, 1.0]:
			var edge := baked[i] + _side_at(i) * width_at_index(i) * side_sign
			var exterior := not Geometry2D.is_point_in_polygon(
				Vector2(edge.x, edge.z), loop_poly)
			if exterior or edge.y > 1.0:
				continue # acolo sunt pereti; stalpii marcheaza doar golurile
			if _road_gap(i) or _road_ice(i) or _bridge_mix(i) > 0.05:
				continue # pe pod: parapetul tine locul popicilor
			var model := _extract_glb_node(scene, _marker_variant(rng))
			if model == null:
				continue
			# Materialul comun PE MODEL, nu pe pista. `apply_world_material` pune
			# material_override pe tot subarborele primit — dat pe `self`, ar
			# rescrie asfaltul, bordurile si liniile cu UV-uri de atlas pe care
			# ele nu le au. Tiparul e cel din track_decor: cate un apel per
			# instanta, materialul fiind oricum partajat.
			Palette.apply_world_material(model)
			var marker := RoadMarker.new()
			marker.model = model
			add_child(marker)
			# Rotire pe verticala: banda reflectorizanta se intoarce spre drum.
			# Fara asta, jumatate din stalpi si-ar arata spatele.
			marker.rotation.y = atan2(-_side_at(i).x * side_sign,
				-_side_at(i).z * side_sign)
			var spot := edge + _side_at(i) * side_sign * 1.7
			# Stalpii scapasera de bug-ul plutirii doar din NOROC: linia de mai
			# sus sare peste sloturile inaltate, care erau exact cele afectate.
			# Acum stau pe sol prin constructie, nu prin coincidenta.
			spot.y = _sampler.ground_y(spot.x, spot.z) + 0.2
			if _skip_wet_marker(i, spot - Vector3.UP * 0.2):
				marker.queue_free()
				continue
			marker.global_position = spot
			placed += 1


## Opt-in pe tema (`markers_skip_water`, implicit false): stalpii de bordura si
## chevron-urile NU se pun unde solul e sub apa unei rape declarate
## (`custom_ravine_water`): pe Kyoto POI F stateau in iaz. Markerii se construiesc
## INAINTEA apei, deci regula se judeca pe intervalul rapei si pe cota, nu pe
## celulele ude (`_ravine_wet` e inca gol aici). Pe pistele fara cheie nu ruleaza.
func _skip_wet_marker(i: int, p: Vector3) -> bool:
	if not bool(theme_flag("markers_skip_water", false)):
		return false
	var specs := _ravine_water()
	if specs.is_empty():
		return false
	var ravines := _ravines()
	var total := _dists[baked.size()]
	var g := _sampler.ground_y(p.x, p.z)
	for spec in specs:
		var ri := int(spec.x)
		if ri < 0 or ri >= ravines.size():
			continue
		var r: Vector4 = ravines[ri]
		if TrackSideSampler._ring_window(_dists[i] / total, r.x, r.y, 0.0001) <= 0.0:
			continue
		if g < spec.y + 0.05:
			return true
	return false


func _marker_variant(rng: RandomNumberGenerator) -> String:
	var roll := rng.randf()
	var acc := 0.0
	for pick: Dictionary in _MARKER_PICKS:
		acc += float(pick["weight"])
		if roll < acc:
			return String(pick["node"])
	return String(_MARKER_PICKS[0]["node"])


## Semne chevron inaintea virajelor stranse: comunicare de gameplay, nu decor.
## De la 60-80 m, din chase cam, directia virajului trebuie citita inainte sa
## se vada virajul (brieful din docs/asset_briefs/chevron_sign.md).
const CHEVRON_PATH := "res://assets/models/signs/chevron_sign.glb"
## Sub pragul asta de rotatie cumulata pe fereastra de ~30 m nu e "viraj
## strans", e curgere — un semn acolo ar fi zgomot (style_bible §3).
const CHEVRON_TURN_MIN: float = 0.8    # rad (~46°)
## De aici in sus virajul primeste panoul triplu, nu pe cel simplu.
## 1.0, nu 1.3: la 1.3 niciun viraj de pe Dunele nu lua panoul mare, iar din
## chase cam, la 27 m, panoul simplu abia se anunta. Virajele de ~60° pe
## fereastra de 30 m sunt exact cele in care intri prea repede.
const CHEVRON_TURN_TRIPLE: float = 1.0 # rad (~57°)
## Semnul sta INAINTEA intrarii in viraj: la ~30 m/s, o secunda de reactie.
const CHEVRON_LEAD: float = 28.0
const CHEVRON_GAP: float = 2.6         # m de la marginea asfaltului
const CHEVRON_MAX: int = 12
## Cat poate aluneca semnul de-a lungul drumului ca sa iasa dintre stanci.
## Rulat DUPA decor tocmai ca sa poata face asta: prima versiune se construia
## inaintea decorului si primul semn de pe Dunele a iesit ingropat in faleza.
const CHEVRON_SLIDE: Array[float] = [0.0, -3.0, 3.0, -6.0, 6.0, -9.0, -12.0,
	-15.0] # metri fata de avansul nominal; negativ = si mai devreme
## Cat de departe de marginea oricarei piese de decor trebuie sa stea STALPUL
## semnului. Doar anti-suprapunere — vizibilitatea o dau liniile de vedere.
const CHEVRON_CLEAR: float = 0.6
## Punctele de pe traseu (metri in urma semnului) din care semnul trebuie sa
## se vada neacoperit. 15 = "il citesti cand ridici piciorul de pe acceleratie",
## 30 = "il vezi din zona de franare".
const CHEVRON_EYES: Array[float] = [15.0, 30.0]


## Cotitura SEMNATA a fiecarui pas de pe traseu, in radiani: + stanga, - dreapta.
##
## Insumata pe o fereastra da „cat de tare intoarce drumul aici", si din ea ies
## amandoua deciziile de amplasare care se uita la forma soselei: semnele de
## chevron cauta maximele (viraje), gardul cauta minimele (drepte).
func _turn_angles() -> PackedFloat32Array:
	var n := baked.size()
	var ang := PackedFloat32Array()
	ang.resize(n)
	for i in n:
		var d0 := baked[i] - baked[(i - 1 + n) % n]
		var d1 := baked[(i + 1) % n] - baked[i]
		d0.y = 0.0
		d1.y = 0.0
		if d0.length_squared() < 1e-8 or d1.length_squared() < 1e-8:
			ang[i] = 0.0
			continue
		ang[i] = asin(clampf(d0.normalized().cross(d1.normalized()).y, -1.0, 1.0))
	return ang


func _build_chevrons() -> void:
	if not ResourceLoader.exists(CHEVRON_PATH):
		return
	var scene := load(CHEVRON_PATH) as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + 11 # alt sir decat stalpii si decorul
	var n := baked.size()
	if n < 8 or _dists.size() <= n:
		return
	# Piesele de decor destul de mari cat sa ascunda un semn de 1.6 m, ca
	# amprente convexe in XZ. Se strang O DATA, nu per candidat.
	var obstacles: Array[PackedVector2Array] = []
	for decor_root in _decor_roots:
		_collect_obstacles(decor_root, obstacles)
	var spacing := _dists[n] / float(n)
	var ang := _turn_angles()
	var look := maxi(1, int(30.0 / spacing))
	var lead := maxi(1, int(CHEVRON_LEAD / spacing))
	var placed := 0
	var i := lead # nu incepe inainte de linia de start: semnul ar intra in poarta
	while i < n and placed < CHEVRON_MAX:
		var total := 0.0
		for k in look:
			total += ang[(i + k) % n]
		if absf(total) < CHEVRON_TURN_MIN:
			i += 1
			continue
		if _place_chevron(scene, rng, (i - lead + n) % n, total, obstacles):
			placed += 1
		# Sari peste viraj plus un respiro — altfel un S lung ar insira
		# cate un semn la fiecare 3 m si semnalul ar redeveni zgomot.
		i += look + int(40.0 / spacing)


## Aduna piesele de decor ca amprente convexe in plan XZ: colturile AABB-ului
## LOCAL trecute prin transformarea globala, apoi convex hull. Amprenta
## ORIENTATA, nu AABB global: sectiunile de faleza stau diagonal in viraje —
## exact unde stau si semnele — iar cutia lor axata se umfla peste tot
## coridorul drumului si "suprapune" semne care stau de fapt la metri de
## fata zidului (asa au murit toate candidatele la a doua incercare; prima
## murise de cercuri). Doar piesele care pot acoperi PANOUL (0.8-1.6 m):
## scatterul marunt ascunde cel mult stalpii.
func _collect_obstacles(node: Node, out: Array[PackedVector2Array]) -> void:
	for c in node.get_children():
		if c.is_queued_for_deletion():
			continue # variante de GLB "sterse" in cadrul curent, inca in arbore
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			_add_obstacle(mi.get_aabb(), mi.global_transform, out)
		elif c is MultiMeshInstance3D:
			# Decorul copt (TrackDecorBatch) nu mai are cate un nod per prop:
			# amprentele se citesc din buffer, instanta cu instanta. Fara
			# ramura asta sonda ar gasi ZERO obstacole in decor si semnele s-ar
			# aseza iar in falezele din spatele lor — bug-ul pentru care exista
			# functia in primul rand.
			var mmi := c as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm != null and mm.mesh != null:
				var local := mm.mesh.get_aabb()
				for i in mm.instance_count:
					_add_obstacle(local,
						mmi.global_transform * mm.get_instance_transform(i),
						out)
		_collect_obstacles(c, out)


## Amprenta ORIENTATA a unei cutii, proiectata in plan. Extrasa din
## `_collect_obstacles` cand decorul a capatat a doua reprezentare (noduri si
## buffere): aceeasi matematica, doua surse.
func _add_obstacle(aabb: AABB, xf: Transform3D,
		out: Array[PackedVector2Array]) -> void:
	if (xf * aabb).size.y < 1.2:
		return
	var pts := PackedVector2Array()
	for cx in 2:
		for cy in 2:
			for cz in 2:
				var corner := aabb.position + Vector3(
					aabb.size.x * cx, aabb.size.y * cy, aabb.size.z * cz)
				var g := xf * corner
				pts.append(Vector2(g.x, g.z))
	out.append(Geometry2D.convex_hull(pts))


## Un semn pentru virajul care incepe la `at0 + lead`. `turn` semnat: + stanga,
## - dreapta. Semnul prefera pozitia nominala, dar decorul nu stie de el
## (generatorul e orb la ce vine dupa el — docs/decor_manual.md), asa ca
## CANDIDEAZA de-a lungul drumului si, daca tot exteriorul e zidit, trece pe
## interiorul virajului — un semn pe interior tot comunica directia; unul
## ingropat in stanca nu comunica nimic.
## Modelul e desenat spre STANGA (varful pe +X, adica stanga soferului care ii
## vede fata); virajele la dreapta il oglindesc cu scale.x = -1 — Godot
## intoarce backface culling dupa determinantul transformarii, deci oglindirea
## e legala pentru geometrie statica.
func _place_chevron(scene: PackedScene, rng: RandomNumberGenerator,
		at0: int, turn: float, obstacles: Array[PackedVector2Array]) -> bool:
	var n := baked.size()
	var spacing := _dists[n] / float(n)
	var out_sign := 1.0 if turn > 0.0 else -1.0
	for side_mult: float in [1.0, -1.0]: # intai exteriorul, apoi interiorul
		for slide in CHEVRON_SLIDE:
			var i := (at0 + int(slide / spacing) + n) % n
			var stand := baked[i] + _side_at(i) \
				* (width_at_index(i) + CHEVRON_GAP) * out_sign * side_mult
			var ground := _sampler.ground_y(stand.x, stand.z)
			if absf(ground - baked[i].y) > 2.0:
				continue # sectiune inaltata: ar pluti sau ar cadea sub drum
			if not _chevron_spot_clear(stand, i, obstacles):
				continue
			if _skip_wet_marker(i, Vector3(stand.x, ground, stand.z)):
				continue
			var variant := "Chevron_A"
			if absf(turn) < CHEVRON_TURN_TRIPLE:
				# Acelasi motiv ca la stalpi: unul din vreo sase e lovit, ca
				# marginea sa citeasca a loc trait, nu a ruina.
				variant = "Chevron_C" if rng.randf() < 0.18 else "Chevron_B"
			var model := _extract_glb_node(scene, variant)
			if model == null:
				return false
			Palette.apply_world_material(model)
			if turn < 0.0:
				model.scale.x = -1.0
			var root := Node3D.new()
			root.add_child(model)
			add_child(root)
			stand.y = ground
			# -Z al semnului (fata cu chevronele) se intoarce IMPOTRIVA sensului
			# de mers: semnul vorbeste cu cine vine spre el, nu cu cine a trecut.
			var dir := (baked[(i + 1) % n] - baked[i]).normalized()
			root.look_at_from_position(stand, stand - dir, Vector3.UP)
			# Semnul se IMPRASTIE la contact (dec 2026, SurveyGhosts): pana acum era
			# fantoma pe toate pistele, la 1,5-2,5 m de asfalt — exact unde ajunge cine
			# iese larg din viraj, adica cine se uita la el. Se impacheteaza RADACINA,
			# nu modelul: pe virajele la dreapta modelul e oglindit (scale.x = -1), iar
			# un corp rigid nu poate purta o reflexie in bazis; radacina are doar rotatie.
			# Panoul TRIPLU (Chevron_A) trece de plafonul de 2 m in plan al decorului
			# mic: e o tabla subtire pe doi stalpi, nu o piesa mare, deci plafonul se
			# ridica doar pentru semn. Daca pista si-a atins plafonul de corpuri
			# lovibile, semnul ramane SOLID (hull), nu fantoma.
			if BumpProp.wrap(root, {"max_footprint": 3.2}) == null:
				var body := StaticBody3D.new()
				body.name = "Chevron_col"
				if TrackDecor.add_hull_collision(body, root, true):
					root.add_child(body)
					body.transform = root.transform.affine_inverse()
				else:
					body.free()
			return true
	return false


## Gard de ranch pe portiunile DREPTE: textura de margine, nu reper.
##
## Oglinda semnelor de chevron — aceeasi fereastra de curbura din
## `_turn_angles`, dar cautand minimele in loc de maxime. Gardul are nevoie de
## o dreapta ca sa citeasca drept: pe un viraj, module rigide de 4 m ar taia
## coarda si ar iesi un poligon, nu o curba.
const FENCE_PATH := "res://assets/models/structures/fence_ranch.glb"
## Peste atata cotitura cumulata pe fereastra nu mai e dreapta.
## 0.22 -> 0.40: Dunele n-are aproape nicio dreapta adevarata, e un circuit din
## curbe inlantuite. La pragul strict incapeau 7 randuri pe tot turul, adica
## gardul se citea ca un accident, nu ca un element al lumii. Un gard pe o
## curba lunga si lina se descurca: modulele de 4 m taie coarda cu centimetri.
const FENCE_STRAIGHT_MAX: float = 0.40   # rad (~23°)
## Cat de lunga trebuie sa fie dreapta ca sa incapa un rand care se citeste.
const FENCE_RUN_MIN: float = 18.0
const FENCE_GAP: float = 5.2             # m de la marginea asfaltului
const FENCE_PITCH: float = 3.94          # lungimea modulului (masurata din GLB)
const FENCE_ROWS_MAX: int = 16
const FENCE_MODULES_MIN: int = 3
const FENCE_MODULES_MAX: int = 6
## Cat trebuie sa stea un modul departe de orice piesa de decor.
const FENCE_CLEAR: float = 1.0
## Cat de mult poate urca/cobori terenul sub un modul fata de cota soselei
## inainte sa renuntam: un gard care intra in deal arata mai rau decat lipsa lui.
const FENCE_STEP_MAX: float = 1.6
## Variantele si cat de des apar. Cel rupt e rar din acelasi motiv ca la stalpii
## de marcaj: daca fiecare al treilea modul e frant, nu mai citesti un gard, ci
## o ruina.
const _FENCE_PICKS := [
	{"node": "Fence_A", "weight": 0.58},
	{"node": "Fence_B", "weight": 0.30},
	{"node": "Fence_C", "weight": 0.12},
]


func _build_fences() -> void:
	# Gard de RANCH, deci doar pe temele de desert. Fara poarta asta ajungea si
	# pe Okinawa — lemn de ferma texana pe o insula tropicala, chiar langa un
	# torii de piatra. Legat de setul de prop-uri, nu de numele pistei, ca la
	# banda `far` din track_decor.
	if theme_flag("props", "desert") != "desert":
		return
	if not ResourceLoader.exists(FENCE_PATH):
		return
	var scene := load(FENCE_PATH) as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed() + 23 # alt sir decat stalpii, decorul si semnele
	var n := baked.size()
	if n < 8 or _dists.size() <= n:
		return
	var obstacles: Array[PackedVector2Array] = []
	for decor_root in _decor_roots:
		_collect_obstacles(decor_root, obstacles)
	var spacing := _dists[n] / float(n)
	var ang := _turn_angles()
	var need := maxi(2, int(FENCE_RUN_MIN / spacing))
	var rows := 0
	var i := 0
	# Se merge din pas in pas si se pune un rand ORIUNDE incape, nu unul per
	# portiune dreapta.
	#
	# Varianta initiala cauta portiuni drepte si aseza un singur rand in
	# mijlocul fiecareia, apoi sarea peste toata portiunea. Consecinta perversa:
	# cand pragul de „drept" s-a relaxat ca sa incapa mai mult gard, portiunile
	# au devenit mai LUNGI si mai PUTINE, deci gardul a scazut de la 31 de
	# module la 3. Un criteriu mai permisiv trebuie sa dea mai mult, nu mai
	# putin — daca da mai putin, bucla masoara altceva decat crezi.
	while i < n and rows < FENCE_ROWS_MAX:
		var count := rng.randi_range(FENCE_MODULES_MIN, FENCE_MODULES_MAX)
		var span := maxi(need, int(float(count) * FENCE_PITCH / spacing))
		# E destul de drept pe toata lungimea randului?
		var total := 0.0
		for k in span:
			total += ang[(i + k) % n]
		if absf(total) > FENCE_STRAIGHT_MAX:
			i += 1
			continue
		# Alternam latura intre randuri: un gard mereu pe aceeasi parte citeste
		# ca o imprejmuire de pista, nu ca peisaj locuit.
		var first := 1.0 if rows % 2 == 0 else -1.0
		if _place_fence_row(scene, rng, i, count, first, obstacles) \
				or _place_fence_row(scene, rng, i, count, -first, obstacles):
			rows += 1
			# Respiro dupa un rand asezat: garduri cap la cap pe tot turul ar
			# citi ca imprejmuire, nu ca ferma.
			i += span + int(22.0 / spacing)
		else:
			i += 1
	if rows == 0 and n > 0:
		# Tacerea ar fi arata ca o alegere de design (lectia din _build_horizon).
		print("%s: niciun rand de gard (fara drepte destul de lungi sau libere)"
			% track_name)


## Un rand de module. Intoarce false daca nu incape — apelantul incearca cealalta
## latura. Randul e totul sau nimic: un gard din care lipsesc bucati la mijloc
## citeste ca eroare, nu ca uzura (pentru uzura exista `Fence_C`).
func _place_fence_row(scene: PackedScene, rng: RandomNumberGenerator,
		start: int, count: int, side_sign: float,
		obstacles: Array[PackedVector2Array]) -> bool:
	var n := baked.size()
	var spacing := _dists[n] / float(n)
	var step := maxi(1, int(FENCE_PITCH / spacing))
	var spots: Array[Vector3] = []
	var yaws: Array[float] = []
	for m in count:
		var idx := (start + m * step) % n
		var dir := (baked[(idx + 1) % n] - baked[idx]).normalized()
		var spot := baked[idx] + _side_at(idx) * (width_at_index(idx) + FENCE_GAP) * side_sign
		var ground := _sampler.ground_y(spot.x, spot.z)
		if absf(ground - baked[idx].y) > FENCE_STEP_MAX:
			return false
		if not _spot_free(Vector2(spot.x, spot.z), obstacles, FENCE_CLEAR):
			return false
		spot.y = ground
		spots.append(spot)
		# Modulul se intinde pe X-ul lui local, deci X-ul trebuie sa cada pe
		# directia drumului. Pentru rotation.y = t, basis.x = (cos t, 0, -sin t).
		yaws.append(atan2(-dir.z, dir.x))
	for m in count:
		var model := _extract_glb_node(scene, _fence_variant(rng))
		if model == null:
			return false
		Palette.apply_world_material(model)
		# Gardul e SOLID (dec 2026, SurveyGhosts): sta la 5,2 m de asfalt, adica
		# dincolo de umarul pe care te intorci pe drum, si masina trecea prin el ca
		# prin aer. Modulul de 4 m e prea lung pentru BumpProp (plafon 2 m), iar 96
		# de piese lovibile pe Dunele ar manca plafonul pistei (128) inaintea
		# decorului de pe margine. Hull pe fiecare parte vizibila: stalpi + sipci.
		var root := StaticBody3D.new()
		root.name = "Fence_col"
		root.add_child(model)
		TrackDecor.add_hull_collision(root, model, true)
		add_child(root)
		root.global_position = spots[m]
		root.rotation.y = yaws[m]
	return true


func _fence_variant(rng: RandomNumberGenerator) -> String:
	var roll := rng.randf()
	var acc := 0.0
	for pick: Dictionary in _FENCE_PICKS:
		acc += float(pick["weight"])
		if roll < acc:
			return String(pick["node"])
	return String(_FENCE_PICKS[0]["node"])


## Punctul e destul de departe de toate amprentele de decor?
static func _spot_free(p: Vector2, obstacles: Array[PackedVector2Array],
		clearance: float) -> bool:
	for hull in obstacles:
		if Geometry2D.is_point_in_polygon(p, hull):
			return false
		for e in hull.size():
			var closest := Geometry2D.get_closest_point_to_segment(
				p, hull[e], hull[(e + 1) % hull.size()])
			if closest.distance_to(p) < clearance:
				return false
	return true


## Locul e bun daca semnul (1) nu se suprapune cu nicio piesa de decor si
## (2) SE VEDE din pozitiile de apropiere — liniile de vedere de la sofer la
## semn nu taie nicio amprenta de decor. O stanca LANGA sau IN SPATELE
## semnului e in regula (e chiar fundal bun); doar una intre sofer si semn
## il face inutil. Asta e diferenta fata de testul radial initial, care pe
## Dunele respingea aproape tot: banda "hug" captuseste drumul cu stanci.
func _chevron_spot_clear(stand: Vector3, at: int,
		obstacles: Array[PackedVector2Array]) -> bool:
	var p := Vector2(stand.x, stand.z)
	if not _spot_free(p, obstacles, CHEVRON_CLEAR):
		return false
	var n := baked.size()
	var spacing := _dists[n] / float(n)
	for back_m: float in CHEVRON_EYES:
		var k := (at - int(back_m / spacing) + n) % n
		var line := PackedVector2Array([Vector2(baked[k].x, baked[k].z), p])
		for hull in obstacles:
			if not Geometry2D.intersect_polyline_with_polygon(line, hull).is_empty():
				return false
	return true

## Jumatatea laturii peretilor invizibili ai lumii, de la CENTROIDUL traseului (m). Implicit 420,
## cifra de pe toate pistele; o pista o ridica doar cand bucla trece de ea (vezi mai jos).
@export var world_half_extent_m: float = 420.0

## Marginea LUMII: patru pereti INVIZIBILI care opresc masina sa iasa din
## harta. Inainte era rama de scanduri a unei lazi de nisip (tema "jucarii in
## sandbox"); tema desert a devenit canion, iar o rama de placaj la 380m
## contrazicea direct citirea. Coliziunea ramane — doar decorul dispare.
## Bariera sta DINCOLO de silueta de la orizont, ca sa nu se loveasca de ea
## nimeni in mod normal: e plasa de siguranta, nu element de pista.
##
## [member world_half_extent_m] muta peretii mai departe pe O pista anume: San Francisco B200
## (podul rosu, nov 2026) are malul celalalt cu intoarcerea-balon la ~449 m de centroid (memoria
## `ziduri-invizibile-ale-lumii`: peretele se masoara de la CENTROID, deci mutarea buclei nu ajuta —
## centroidul se muta cu ea).
func _build_world_bounds() -> void:
	var centroid := _centroid()
	var half_extent := world_half_extent_m
	for side_idx in 4:
		var outward := [Vector3(0, 0, -1), Vector3(1, 0, 0),
			Vector3(0, 0, 1), Vector3(-1, 0, 0)][side_idx] as Vector3
		var wall := StaticBody3D.new()
		wall.add_to_group("world_bounds")
		add_child(wall)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var span := half_extent * 2.0 + 40.0
		box.size = Vector3(span, 30.0, 2.0) if absf(outward.z) > 0.5 \
			else Vector3(2.0, 30.0, span)
		shape.shape = box
		shape.position = Vector3(centroid.x, 14.0, centroid.z) \
			+ outward * half_extent
		wall.add_child(shape)

## Mesh doar vizual (fara coliziune) — pentru linii de start, borduri etc.
func _add_visual_mesh(mesh: ArrayMesh, color: Color) -> void:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = _flat_material(color)
	add_child(inst)

## Calea GLB-ului de poarta pentru pista asta, dupa toate suprascrierile:
## intai ce cere pista, apoi ce cere tema, apoi poarta implicita.
func _gate_model_path() -> String:
	if not gate_model.is_empty():
		return _resolve_uid(gate_model)
	return _resolve_uid(String(theme_flag("gate_model", DEFAULT_GATE_MODEL)))


## Traduce un "uid://..." in calea "res://..." pe care o are in spate.
##
## Butonul de fisier din Inspector scrie UID, nu cale (asa a iesit Baikal cu
## `uid://blx1lq0lx0dml` in loc de calea GLB-ului). Ambele incarca la fel, dar
## restul codului COMPARA si verifica existenta pe cale — cu un UID, verificarea
## de mai jos ar fi picat pe modelul implicit desi assetul era acolo. Se
## normalizeaza o data, in punctul in care intra in sistem.
static func _resolve_uid(path: String) -> String:
	if not path.begins_with("uid://"):
		return path
	var id := ResourceUID.text_to_id(path)
	if id == ResourceUID.INVALID_ID or not ResourceUID.has_id(id):
		return path
	return ResourceUID.get_id_path(id)


func _build_start_gate() -> void:
	# Poarta de start din Blender, scalata pe latimea pistei; picioarele
	# au coliziune. Fallback pe stalpii procedurali daca lipseste modelul.
	#
	# Era o arcada de jucarie din tema abandonata "lada de nisip", pe TOATE
	# pistele, si primul lucru pe care il vezi la countdown.
	var gate_path := _gate_model_path()
	if gate_path == "none":
		return
	if not gate_path.is_empty() and not ResourceLoader.exists(gate_path):
		# Un GLB scris gresit in Inspector nu are voie sa lase pista fara poarta
		# in tacere: se vede in Output si se cade pe cea implicita.
		push_warning("Poarta de start lipseste: %s — se foloseste cea implicita."
			% gate_path)
		gate_path = DEFAULT_GATE_MODEL
	if ResourceLoader.exists(gate_path):
		var target_width := (width_at_index(0) + 1.2) * 2.0
		var gate := StaticBody3D.new()
		gate.add_to_group("start_gate")
		var model := (load(gate_path) as PackedScene).instantiate() as Node3D
		# Latimea si inaltimea se MASOARA. Aici erau trei literale (22.8 si 8.7
		# de doua ori) copiate din bbox-ul modelului de atunci; un GLB de alta
		# marime se scala gresit si ramanea cu coliziunea in aer, fara eroare.
		var aabb := model_aabb(model)
		var model_w := maxf(aabb.size.x, 0.001)
		var s := target_width / model_w
		var gate_h := aabb.size.y * s
		model.scale = Vector3.ONE * s
		gate.add_child(model)
		# Atlasul comun. Arcada veche isi aducea materialul ei, deci mergea fara
		# apelul asta; poarta noua are UV-uri spre sloturi si iese gresit fara el.
		Palette.apply_world_material(model)
		for sx: float in [-1.0, 1.0]:
			var pillar := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.4, gate_h, 1.6)
			pillar.shape = box
			# 0.9 = jumatate din grosimea cutiei (0.7) plus 0.2 marja, ca stalpul
			# de coliziune sa stea in interiorul siluetei, nu peste ea.
			pillar.position = Vector3(sx * (target_width * 0.5 - 0.9),
				gate_h * 0.5, 0)
			gate.add_child(pillar)
		add_child(gate)
		gate.global_position = baked[0]
		# MINUS start_direction: poarta se uita INAPOI, spre masinile care vin.
		#
		# looking_at intoarce -Z spre directia ceruta, iar contractul assetului e
		# "fata spre +Y in Blender" = tot -Z in Godot. Cu directia de mers, cele
		# doua se compun si fata pleaca IN JOSUL pistei: la countdown vedeai
		# spatele panoului si zabrelele stalpilor inclinate invers.
		gate.global_basis = Basis.looking_at(-start_direction(), Vector3.UP)
		return
	var side := _side_at(0)
	for s in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.8, 6.0, 0.8)
		pillar.mesh = box
		pillar.position = baked[0] + side * (width_at_index(0) + 0.8) * s + Vector3.UP * 3.0
		pillar.material_override = _flat_material(Color(0.9, 0.9, 0.95))
		add_child(pillar)
	var bar := MeshInstance3D.new()
	var bar_box := BoxMesh.new()
	bar_box.size = Vector3((width_at_index(0) + 1.2) * 2.0, 0.7, 0.9)
	bar.mesh = bar_box
	bar.position = baked[0] + Vector3.UP * 6.0
	bar.basis = Basis.looking_at(start_direction(), Vector3.UP)
	bar.material_override = _flat_material(Color(0.95, 0.55, 0.1))
	add_child(bar)

# ---------------------------------------------- interogari (AI + progres)

# Toate interogarile primesc `route` ca ULTIM parametru, cu 0 implicit.
#
# Nu e o preferinta de stil: asa fiecare apel existent din joc — car.gd,
# race.gd, ai_controller.gd, hazardele, sondele — continua sa insemne exact ce
# insemna, iar rutele devin o adaugire in loc de o rescriere. Un parametru pus
# primul ar fi cerut atins fiecare apel, adica exact felul in care se strecoara
# regresiile intr-un sistem de progres.

## Ruta cu indexul dat, sau bucla principala daca indexul e in afara.
func route_at(route: int) -> TrackRoute:
	if route >= 0 and route < routes.size():
		return routes[route]
	return routes[0] if not routes.is_empty() else null

## Banda asta e uda? Cat timp masina e pe ea, grip-ul lateral scade.
##
## Permanent (`r.wet`) SAU doar in ploaie (`r.rain_sensitive`, citit din
## flag-ul global `rain_wet` scris de RainCycle) — vezi TrackBranch.rain_wet
## pentru o banda a carei suprafata reala se schimba cu vremea.
func route_is_wet(route: int) -> bool:
	var r := route_at(route)
	return r != null and (r.wet or (r.rain_sensitive and rain_wet))


## Plafonul de viteza al benzii, ca fractie (1 = neatins). Ruta 0 = 1.
func route_speed_factor(route: int) -> float:
	var r := route_at(route)
	return 1.0 if r == null or route == 0 else r.speed_factor


## Culoarea prafului ridicat de pe o banda SECUNDARA: pamantul ei, nu solul.
func route_dust_color(route: int) -> Color:
	var r := route_at(route)
	if r == null or route == 0:
		return road_dust_color()
	return _branch_dirt_color(r)


## Portiunile UDE de pe traseul principal: (frac_start, frac_end).
##
## Pana la #246, „ud" exista doar ca proprietate a unei SCURTATURI
## (`TrackBranch.wet`) — adica se putea uda un ocol intreg, dar nu 80 de metri
## de drum principal. Asta lasa pe dinafara chiar cazul interesant: o portiune
## umeda pe linia pe care oricum mergi, care iti schimba traiectoria si decizia
## de turbo fara sa-ti ofere o ruta alternativa.
##
## Intervale, nu fractii punctuale, si acelasi tipar ca `_gorge_ranges()`: udul
## e o STARE a drumului pe o distanta, nu un obiect asezat undeva. De aceea nu
## intra nici in [HazardMarker] — vezi nota din antetul lui despre ce se
## declara ca nod si ce nu.
##
## Un interval poate trece peste linia de start (ex. 0.95 -> 0.05): se trateaza
## ca doua bucati, ca la sectoarele de latime.
func _wet_ranges() -> Array[Vector2]:
	return []


## Cat de alunecos e udul pe pista asta. Vezi `Car.SLIP_GRIP_WET`.
##
## In tema, nu constanta in cod, fiindca „ud" inseamna altceva pe o sosea de
## munte decat pe un dig batut de valuri. 0 = implicitul masinii.
func wet_grip() -> float:
	return float(theme_flag("wet_grip", 0.0))


## Cat de mult se intuneca asfaltul la fractia asta, ca factor multiplicativ
## (1.0 = neatins). Vezi `_build_road`.
##
## Marginile se sting NETED, pe `WET_FADE`, dintr-un motiv practic: o trecere
## brusca ar desena o dunga transversala perfect dreapta peste sosea — exact
## tiparul de „prag poligonal" pe care restul generatorului il evita peste tot
## (vezi trecerea uscat -> fund de mare din sampler).
func _wet_shade(frac: float) -> Color:
	var segs := _wet_ranges()
	if segs.is_empty():
		return Color.WHITE
	var f := fposmod(frac, 1.0)
	var best := 0.0
	for seg in segs:
		best = maxf(best, _wet_weight(f, seg))
	if best <= 0.0:
		return Color.WHITE
	# Asfaltul ud e mai inchis SI mai rece (apa trage spre albastru-cenusiu).
	var dark := lerpf(1.0, WET_DARKEN, best)
	return Color(dark, dark, lerpf(1.0, WET_DARKEN + 0.06, best))


## Cat de „in interval" e fractia, cu marginile estompate. 0..1.
func _wet_weight(f: float, seg: Vector2) -> float:
	var d := _wet_distance_inside(f, seg)
	if d <= 0.0:
		return 0.0
	return clampf(d / WET_FADE, 0.0, 1.0)


## Cat de departe de cel mai apropiat capat al intervalului se afla fractia,
## masurat pe interior, in fractii de tur. Negativ (0) daca e in afara.
func _wet_distance_inside(f: float, seg: Vector2) -> float:
	var inside := false
	if seg.x <= seg.y:
		inside = f >= seg.x and f <= seg.y
	else:
		inside = f >= seg.x or f <= seg.y # trece peste linia de start
	if not inside:
		return 0.0
	var to_start := fposmod(f - seg.x, 1.0)
	var to_end := fposmod(seg.y - f, 1.0)
	return minf(to_start, to_end)


## Flag global de ud, scris de [RainCycle] (Fiordland, brief §3 „Faza de
## ploaie"). Cat timp e true, TOT drumul principal e ud — nu doar
## `custom_wet_ranges` — exact ca faza de ploaie care uda tot turul, nu o
## portiune declarata.
##
## E citit DOAR din `is_wet_at`, ca sa ramana o SINGURA cale de ud in `Car`
## (comentariul din car.gd, langa `wet_here`, e explicit: banda uda "se
## reinnoieste in fiecare cadru", deci un flag e suficient — un al doilea
## mecanism de aquaplanare ar fi insemnat doua feluri de a pierde grip-ul,
## tunate separat, care ar fi divergat). O pista fara niciun [RainCycle] in
## scena nu scrie niciodata acest camp — ramane `false`, deci `is_wet_at` se
## comporta identic cu inainte.
var rain_wet: bool = false

## E uda soseaua principala la fractia asta?
##
## Se intreaba pe FRACTIE, nu pe indice de punct copt: intervalele se declara in
## fractii ca sa supravietuiasca unei modificari de traseu, exact ca restul
## reperelor.
func is_wet_at(frac: float) -> bool:
	if rain_wet:
		return true
	var f := fposmod(frac, 1.0)
	for seg in _wet_ranges():
		if seg.x <= seg.y:
			if f >= seg.x and f <= seg.y:
				return true
		# Interval care trece peste linia de start.
		elif f >= seg.x or f <= seg.y:
			return true
	return false


## Portiunile de GHEATA de pe traseul principal: (frac_start, frac_end).
##
## Sora udului (`_wet_ranges`), cu doua diferente care conteaza amandoua:
##
## 1. Grip-ul e MULT mai jos (vezi `ice_grip`, ~1.5 fata de 3.6 la ud): pe ud
##    aluneci dar tii linia; pe gheata drift-ul devine modul principal de
##    condus, nu unealta de viraj. Asta e chiar promisiunea pistei Baikal
##    (docs/track_briefs/baikal.md §0).
## 2. Nu e o STARE a asfaltului, e ALTA SUPRAFATA: pe interval soseaua se
##    construieste ca banda de gheata (material propriu, fara linie de mijloc,
##    borduri, umeri sau urme de cauciuc — vezi `_road_ice`), iar culoarul
##    e marcat cu bete cu stegulete, ca un drum de gheata adevarat.
##
## Un interval poate trece peste linia de start, ca la ud.
func _ice_ranges() -> Array[Vector2]:
	return []


## Intervalele (fractii de tur) pe care carosabilul e PUNTE DE LEMN: scena
## Kiyomizu de pe Kyoto (brief kyoto.md §2 randul C: „o punte de lemn de 12 m").
## Vin din tema (`wood_deck_ranges`); o tema fara cheie da lista goala, deci
## soseaua celorlalte piste ramane bit-identica. Coliziunea si fizica nu se
## schimba: doar mesh-ul vizibil al fasiei trece pe [method _wood_deck_material],
## iar fusta ei intra in `ChannelDeckSides` (lemn inchis, [method _deck_color]).
func _wood_deck_ranges() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for r in theme_flag("wood_deck_ranges", []):
		out.append(r as Vector2)
	return out


## Culoarea tablierului (parapetul `WallDeck` si fusta `ChannelDeckSides`).
## Implicit betonul CONCRETE de pana acum; Kyoto cere lemn inchis
## (`deck_color`). Acelasi material pentru amandoua, deci zero materiale noi.
func _deck_color() -> Color:
	return theme_flag("deck_color", Palette.color(Palette.CONCRETE)) as Color


## Lemnul deschis al puntii (fata scenei Kiyomizu) si al trambulinei de la
## capatul ei: UN material, impartit de amandoua (vezi garda de materiale).
## Scandurile din clasa `wood` (assets/textures/classes/wood.png, media sRGB
## 0,49/0,39/0,28) ridicate spre hinoki cald cu `wood_deck_color`. Scara:
## textura are 5 scanduri pe repetitie, iar UV-ul soselei repeta la 3,5 m —
## `uv1_scale` 1,9 da scanduri de ~37 cm, de-a latul drumului.
var _wood_deck_mat: StandardMaterial3D = null

func _wood_deck_material() -> StandardMaterial3D:
	if _wood_deck_mat != null:
		return _wood_deck_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_color = theme_flag("wood_deck_color", Color.WHITE) as Color
	mat.albedo_texture = _tex("res://assets/textures/classes/wood.png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = Vector3(1.9, 1.9, 1.0)
	mat.roughness = 0.9
	mat.metallic_specular = 0.2
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wood_deck_mat = mat
	return mat


## Intervalele de suprafata AFANATA de pe traseul principal (cenusa, nisip
## negru adanc). Acelasi tipar ca `_ice_ranges`, si dinadins: e acelasi fel de
## lucru — o portiune pe care grip-ul e altul — deci merita acelasi mecanism,
## nu inca unul care s-ar tuna separat.
##
## Diferenta fata de gheata e doar de intensitate: gheata e sub apa ca grip
## (SLIP_GRIP_ICE), afanatul sta intre asfalt si ud.
func _loose_ranges() -> Array[Vector2]:
	return []


## Cat de alunecoasa e gheata pe pista asta. Reper: asfalt 8, ud 3.6, drift 2.
## In tema, ca si `wet_grip`; 0 = implicitul din Car.SLIP_GRIP_ICE.
func ice_grip() -> float:
	return float(theme_flag("ice_grip", 0.0))


func is_ice_at(frac: float) -> bool:
	return _frac_in_ranges(frac, _ice_ranges())


## Puntea de lemn de la fractia data SUNA a scandura (bucla `plank_rattle` a CarAudio)? Doar
## daca tema / pista o cere (`wood_deck_voice`, San Francisco: pontonul); altfel nu, deci
## puntea Kiyomizu de pe Kyoto ramane cum era. Intervalele sunt aceleasi cu ale mesh-ului
## (`wood_deck_ranges`): sunetul urmeaza exact scandura desenata. Cache la primul apel:
## CarAudio intreaba la fiecare tick.
func is_wood_deck_voice_at(frac: float) -> bool:
	if _wood_voice_ranges.is_empty() and not _wood_voice_ready:
		_wood_voice_ready = true
		if bool(theme_flag("wood_deck_voice", false)):
			_wood_voice_ranges = _wood_deck_ranges()
	return not _wood_voice_ranges.is_empty() and _frac_in_ranges(frac, _wood_voice_ranges)

var _wood_voice_ranges: Array[Vector2] = []
var _wood_voice_ready: bool = false


## Cat de putin tine cenusa / nisipul adanc. Reper: asfalt 8, ud 3.6, drift 2.
## Brief-ul Stromboli cere 0.85x pe cenusa, adica ~6.8 pe scara asta.
## 0 = nu se schimba nimic (implicitul masinii).
func loose_grip() -> float:
	return float(theme_flag("loose_grip", 0.0))


## `is_loose_at` raspunde pe grip: intervalele de PAMANT (`_dirt_ranges`) sunt
## afanate prin definitie, deci intra aici si primesc `loose_grip` pe aceeasi
## cale din Car — nu exista un al doilea mecanism de grip pentru pamant.
func is_loose_at(frac: float) -> bool:
	return _frac_in_ranges(frac, _loose_ranges()) \
		or _frac_in_ranges(frac, _dirt_ranges())


## Intervalele (fractii de tur) pe care soseaua e DRUM DE PAMANT, pe o pista al
## carei carosabil de baza e asfalt: (frac_start, frac_end), ca la
## `_ice_ranges`, cu trecere peste linia de start permisa. Monument Valley:
## asfalt pe A, B, H si pamant rosu pe C-G, pe ACEEASI bucla.
##
## Spre deosebire de `road_surface` (o alegere pe toata pista) si de
## `_loose_ranges` (doar grip, nimic vizibil), intervalul asta schimba TOT ce
## tine de suprafata, pe portiune:
##   - mesh-ul soselei — materialul drumului de pamant, in `DirtRoad`
##     (`_build_road`, +1 material, doar daca lista nu e goala);
##   - marcajele — fara linie de mijloc, borduri sau urme coapte (marcajele
##     unui drum nepavat n-au sens, ca pe `road_surface = "dirt"`);
##   - masinile — praf si urme de rulare cat timp ruleaza pe interval
##     (`Car._on_loose_ground`, via `road_is_loose_at`) si `loose_grip` din tema
##     (via `is_loose_at`).
##
## Lista goala (implicitul) lasa pista bit-identica cu cea de dinainte.
func _dirt_ranges() -> Array[Vector2]:
	return []


## E drumul de pamant la fractia asta? (intervalele din `_dirt_ranges`)
func is_dirt_at(frac: float) -> bool:
	return _frac_in_ranges(frac, _dirt_ranges())


## Pista are cel putin un interval de pamant?
func has_dirt_ranges() -> bool:
	return not _dirt_ranges().is_empty()


## Segmentul dintre indicii `i` si `j` e pe pamant (vezi `_dirt_ranges`)? Pe
## INDICI ca `_road_ice`: generatorii de „mobilier" (linie, borduri, urme) il
## intreaba cu aceleasi capete ca mesh-ul soselei, deci marcajul se opreste
## exact unde se schimba materialul, nu cu un segment mai devreme sau mai tarziu.
## Pe o pista cu drum de pamant INTREG (`road_is_loose`) intoarce false: acolo
## mobilierul se opreste din alt loc si intervalele n-au obiect.
func _road_dirt(i: int, j: int = -1) -> bool:
	if road_is_loose() or _dirt_ranges().is_empty():
		return false
	if is_dirt_at(frac_at(i)):
		return true
	return j >= 0 and is_dirt_at(frac_at(j))


## Portiunile de TREPTE de pe traseul principal: (frac_start, frac_end).
##
## „Ruina ca si carosabil" (Machu Picchu, brief §3 „Treptele Drumului Incas"):
## treptele NU exista in coliziune. Geometria pe care calca raycast-ul
## suspensiei ramane panta lina — o treapta reala de 25 cm e un prag, si
## memoria `suprafete-cu-goluri-si-praguri` spune ce se intampla: raza rotii
## cade in orice gol si pragul devine zid. Treptele traiesc doar in mesh-ul
## vizual si intr-un zgomot vertical periodic pe raycast (vezi
## `Car.STEP_NOISE_M`/`STEP_PITCH_M`): vibratia se simte si se aude, dar nu
## costa viteza.
##
## Acelasi tipar ca udul/gheata/afanatul: o STARE a drumului pe o distanta,
## declarata in fractii ca sa supravietuiasca modificarilor de traseu.
func _step_ranges() -> Array[Vector2]:
	return []


func is_steps_at(frac: float) -> bool:
	return _frac_in_ranges(frac, _step_ranges())


## Grupul comun al "portilor de banda": orice nod care poate inchide o
## scurtatura se inscrie aici in `_ready`, indiferent de tip sau de adancimea
## in subarbore. Inlocuieste vechea cautare `get_children() + is LavaFlowHazard`
## (Stromboli), care nu vedea nimic ce nu era copil DIRECT al pistei si nu
## putea sti despre o a doua clasa de poarta (Jodhpur, `CowGate`) fara sa
## primeasca fiecare tip nou scris in codul lui `Track`.
const BRANCH_GATE_GROUP: StringName = &"branch_gate"

## Grupul "ascultatorilor de tur" (Piste vii, dec 2026): orice nod al pistei care
## vrea sa stie cand INCEPE un tur se inscrie aici si expune
## `on_lap_started(lap_no: int, total_laps: int)`. Race il cheama la GO (turul 1)
## si la fiecare trecere a liniei de catre jucator (inclusiv cea de sosire, cu
## `lap_no > total_laps`). Acelasi tipar cu duck typing ca `BRANCH_GATE_GROUP`:
## generalizeaza apelul scris de mana `LavaFlowHazard.on_lap_completed()` din
## `Race._on_player_lap`, ca un eveniment nou (`LapEvent`) sa fie doar un nod pus
## in scena, fara cod in Race.
const LAP_LISTENER_GROUP: StringName = &"lap_listeners"

## Distanta (m, de la capul benzii) pana la poarta ingustata (`AlleyGate`) de
## pe banda data; INF daca banda n-are poarta. Cautat o singura data, prin
## duck typing (`branch_index` + `gate_dist_m` + `half_opening_m`) — logica
## portii nu se atinge. Consumat de AIController (linia strans pe axa inainte
## de poarta) si de Car.respawn (nu se repune intre furca si poarta).
## Pe pistele fara AlleyGate intoarce mereu INF, deci nimic nu se schimba.
var _alley_gate_cache: Dictionary = {}
var _alley_gate_scanned: bool = false

func branch_gate(route: int) -> Node:
	if not _alley_gate_scanned:
		_alley_gate_scanned = true
		for n in find_children("*", "Node3D", true, false):
			if "branch_index" in n and "gate_dist_m" in n and "half_opening_m" in n:
				_alley_gate_cache[int(n.branch_index)] = n
	return _alley_gate_cache.get(route, null)


## Mai e practicabila banda secundara cu indexul dat?
##
## Implicit DA — pistele care n-au nimic care sa inchida o banda nu simt
## nimic. Pe Stromboli raspunde `LavaFlowHazard`: limba creste tur de tur si
## de la stadiul 3 ruta scurta e zid. Pe Jodhpur raspunde `CowGate`: vaca se
## culca in gura ulicioarei o data pe ciclu.
##
## Generalizat sa citeasca orice nod din grupul `BRANCH_GATE_GROUP` care are
## `branch_index` si `shortcut_open()` — duck typing, nu o lista de clase
## cunoscute, ca o poarta noua sa nu ceara alta modificare aici. Portile sunt
## cautate prin `get_tree().get_nodes_in_group`, deci pot sta oriunde in
## scena (LavaFlowHazard era copil direct al pistei; CowGate atarna sub un
## Marker3D langa gura scurtaturii). DACA DOUA PORTI declara acelasi
## `branch_index`, castiga prima gasita — nu e cazul azi (o singura poarta pe
## banda), dar merita spus explicit.
##
## Intrebarea o pune AIController la fiecare cadru, nu o data pe cursa: o
## banda se poate inchide IN TIMPUL cursei, si un AI care a decis la turul 1
## ca merge pe scurta ar intra in zid mai tarziu (lava la turul 3, vaca la
## urmatorul ciclu de 47 s).
func branch_is_open(index: int) -> bool:
	if not is_inside_tree():
		return true
	for node in get_tree().get_nodes_in_group(BRANCH_GATE_GROUP):
		if not (node is Node3D):
			continue
		if not ("branch_index" in node) or not node.has_method("shortcut_open"):
			continue
		if int(node.branch_index) == index:
			return bool(node.shortcut_open())
	return true


## Se poate CONDUCE pe banda acum? Pentru ruta, ceasul de offroad si repunere.
##
## Diferit de `branch_is_open` doar la portile care declara `lane_passable()`:
## mareea de pe Ha Long (cererea dezvoltatorului, 11 dec 2026: „vreau doar sa
## trec prin apa si sa ma incetineasca"). Cu apa sus, banda ramane INCHISA ca
## decizie pentru AI (`branch_is_open`), dar jucatorul care intra e pe banda:
## `resolve_route` il comuta, deci nu porneste ceasul de offroad si nu primeste
## plafonul de iarba — doar apa (`TideHazard.wade_speed_factor`). Inainte, banda
## inchisa nu era ruta, iar terasa inundata se socotea iarba: 45% din plafon si
## repunere dupa 3 s. Vaca si lava raman ziduri: n-au metoda, deci raspunsul e
## `branch_is_open`, bit-identic.
func branch_is_passable(index: int) -> bool:
	if not is_inside_tree():
		return true
	for node in get_tree().get_nodes_in_group(BRANCH_GATE_GROUP):
		if not (node is Node3D):
			continue
		if not ("branch_index" in node) or not node.has_method("shortcut_open"):
			continue
		if int(node.branch_index) == index:
			if node.has_method("lane_passable") and bool(node.lane_passable()):
				return true
			return bool(node.shortcut_open())
	return true


## Fractia cade intr-unul din intervale? Intervalele au voie sa treaca peste
## linia de start (seg.x > seg.y), de-asta nu e o simpla comparatie.
##
## Scos in comun fiindca gheata si afanatul faceau exact aceeasi bucla; a
## treia suprafata pe interval ar fi copiat-o a treia oara.
func _frac_in_ranges(frac: float, ranges: Array[Vector2]) -> bool:
	var f := fposmod(frac, 1.0)
	for seg in ranges:
		if seg.x <= seg.y:
			if f >= seg.x and f <= seg.y:
				return true
		elif f >= seg.x or f <= seg.y:
			return true
	return false


## VANTUL: acceleratie (m/s^2) aplicata masinii la fractia data.
##
## Vine din tema (`wind`, un Vector3 in coordonate de lume) si sufla doar pe
## portiunile de gheata — pe mal il opresc casele, padurea, faleza. Rafalele
## sunt un zgomot lent peste valoarea de baza (`wind_gust`, fractie 0..1), cu
## FAZA din pozitia pe tur, ca doua masini din acelasi loc sa simta aceeasi
## rafala. Zero pe orice pista fara vant declarat, deci nimic nu se schimba.
func wind_at(frac: float, time_s: float) -> Vector3:
	var base: Variant = theme_flag("wind", null)
	if base == null or not is_ice_at(frac):
		return Vector3.ZERO
	var w: Vector3 = base
	var gust := float(theme_flag("wind_gust", 0.0))
	if gust > 0.0:
		var g := sin(time_s * 0.7 + frac * 40.0) * 0.6 			+ sin(time_s * 1.9 + frac * 13.0) * 0.4
		w *= 1.0 + gust * g
	return w


## Punctul de pe axa benzii. Inlocuieste accesul direct la `baked[i]` din codul
## de cursa — pe o scurtatura, indexul inseamna alt vector.
func point_at(index: int, route: int = 0) -> Vector3:
	var r := route_at(route)
	if r == null or r.count() == 0:
		return Vector3.ZERO
	return r.baked[r.wrap_index(index)]

func closest_index(from_index: int, pos: Vector3, route: int = 0) -> int:
	var r := route_at(route)
	return r.closest_index(from_index, pos) if r != null else 0

func closest_index_global(pos: Vector3, route: int = 0) -> int:
	var r := route_at(route)
	return r.closest_index_global(pos) if r != null else 0

## Cat de departe INAINTE poate sari indexul la o recautare (fractie de tur).
## Peste atat, „inapoi pe drum" la sute de metri in fata nu mai e o scurtatura
## prin iarba, ci altceva (o cadere, o teleportare) — ramane pe mana plasei de
## siguranta din Race, nu a trackerului.
const REACQUIRE_MAX_AHEAD_FRAC: float = 0.25

## Indexul tinut de masina, recautat GLOBAL cand fereastra locala l-a pierdut.
##
## `closest_index` cauta doar -8..+24 puncte in jurul celui vechi, si asta e
## voit (indexul nu teleporteaza). Dar dupa o taietura prin iarba — mai ales
## peste o serpentina, unde drumul se intoarce langa el insusi — fereastra
## ramane agatata intr-un minim local in urma masinii. Masurat cu
## ProbeOffroadIndex (#496): 134 din 10800 de taieturi, pe 10 piste, lasau
## indexul cu 225-430 m in urma; `is_on_road` raspundea „iarba" pe asfalt, iar
## plafonul ramanea la `offroad_speed_factor` (45%) pana la turul urmator.
##
## Se accepta doar un index la care pozitia e CHIAR pe drum (lateral si la
## etaj, `is_on_road`), deci iarba in sine nu muta nimic; si doar inapoi sau
## inainte cu cel mult `REACQUIRE_MAX_AHEAD_FRAC` din tur. Altfel intoarce
## indexul primit, neschimbat. Scanare completa (O(n)) — apelantul o rareste.
func reacquire_index(index: int, pos: Vector3, route: int = 0) -> int:
	var r := route_at(route)
	if r == null or r.baked.is_empty():
		return index
	var g := r.closest_index_global(pos)
	if g == index or not is_on_road(g, pos, route):
		return index
	if r.closed:
		var n := r.baked.size()
		var ahead := ((g - index) % n + n) % n
		if ahead <= n / 2 and ahead > int(float(n) * REACQUIRE_MAX_AHEAD_FRAC):
			return index
	return g

func frac_at(index: int, route: int = 0) -> float:
	var r := route_at(route)
	return r.frac_at(index) if r != null else 0.0

## Punctul de repunere pe pista: centrul soselei cu `backoff_m` metri INAINTE
## de checkpoint-ul dat, orientat in sensul cursei. Retragerea da spatiu de
## elan — repus exact pe buza crestei, ai cadea din nou, iar bucla aia ar
## bloca cursa (exact ce nu vrem).
func recovery_transform(index: int, backoff_m: float,
		route: int = 0) -> Transform3D:
	var r := route_at(route)
	if r == null:
		return Transform3D.IDENTITY
	if route == 0:
		var clamped := _clamp_respawn_past_gap(index, backoff_m)
		if clamped >= 0:
			return r.recovery_transform(clamped, 0.0)
		backoff_m = _runup_backoff(index, backoff_m)
	return r.recovery_transform(index, backoff_m)


## Retragerea de repunere ridicata astfel incat masina sa porneasca la cel putin
## `respawn_runup_m` metri inaintea buzei unei sarituri (canal cu elan declarat),
## daca n-a trecut inca golul. Intoarce `backoff_m` neschimbat cand regula nu se
## aplica: niciun canal cu `respawn_runup_m`, masina e deja dincolo de buza de
## aterizare, sau retragerea ei ajunge deja destul de departe. Cresterea e
## relativa la `backoff_m`, deci reincercarile `_clear_recovery_transform` (care
## mai retrag cu 4 m) merg mai departe decat punctul minim, nu pe loc.
func _runup_backoff(index: int, backoff_m: float) -> float:
	if _channels.is_empty():
		return backoff_m
	var n := baked.size()
	if n < 2 or _dists.size() <= n or _dists[n] <= 0.0:
		return backoff_m
	var spacing := _dists[n] / float(n)
	for ch: Dictionary in _channels:
		var runup := float(ch.get("respawn_runup_m", 0.0))
		if runup <= 0.0 or not bool(ch.get("jump", false)) or bool(ch.get("ford", false)):
			continue
		var near: int = ch["near"]
		var far: int = ch["far"]
		# Pozitia masinii fata de buza de plecare, in indici, cu semn (pe bucla).
		var rel := posmod(index - near + n / 2, n) - n / 2
		if rel > posmod(far - near, n):
			continue # a trecut golul: regula lui respawn_past_gap, nu a elanului
		# +1 pas: recovery_transform rotunjeste retragerea in jos la un numar intreg de puncte.
		var need := (float(rel) * spacing) + runup + spacing
		if need > backoff_m:
			backoff_m = need
	return backoff_m


## Cat de departe DUPA buza de aterizare se opreste o repunere care ar fi cazut
## inapoi in golul unei sarituri (canal cu `respawn_past_gap`). 5 m: destul cat
## masina sa stea pe asfalt plin, nu pe muchia peretelui de la buza.
const GAP_RESPAWN_CLEAR_M: float = 5.0
## Pana unde (m dupa buza de aterizare) o masina conteaza ca "a trecut golul"
## pentru regula de mai sus. Dincolo, retragerea de 12-14 m nu mai ajunge la gol.
const GAP_RESPAWN_WINDOW_M: float = 60.0


## Indexul de repunere oprit dupa buza de aterizare, sau -1 daca regula nu se
## aplica (niciun canal cu `respawn_past_gap`, masina n-a trecut golul, sau
## retragerea nu ajunge la el). Vezi [member TrackChannel.respawn_past_gap].
## Acelasi pas pe index ca [method TrackRoute.recovery_transform], ca tinta
## comparata sa fie exact cea pe care ar fi ales-o repunerea.
func _clamp_respawn_past_gap(index: int, backoff_m: float) -> int:
	if _channels.is_empty():
		return -1
	var n := baked.size()
	if n < 2 or _dists.size() <= n or _dists[n] <= 0.0:
		return -1
	var spacing := _dists[n] / float(n)
	var steps := int(backoff_m / maxf(spacing, 0.001))
	var window := int(GAP_RESPAWN_WINDOW_M / spacing)
	var clear := maxi(ceili(GAP_RESPAWN_CLEAR_M / spacing), 1)
	for ch: Dictionary in _channels:
		if not bool(ch.get("respawn_past_gap", false)) \
				or not bool(ch.get("jump", false)) or bool(ch.get("ford", false)):
			continue
		var far: int = ch["far"]
		# Cati indici e masina DINCOLO de buza de aterizare (pe bucla).
		var past := posmod(index - far, n)
		if past > window or past - steps >= clear:
			continue
		return posmod(far + clear, n)
	return -1

## Indicii (pe bucla) ai buzei de decolare a fiecarei sarituri peste canal.
## Ii citeste pilotul AI care nu tine talpa pe podea (`AiSkill.straight_speed`):
## la o saritura apasa tot, ca un om — altfel nu trece golul si ajunge la
## repunere (masurat pe Monument Valley, albia G2: Bronz 7 din 10 repuneri acolo).
func jump_takeoff_indices() -> Array[int]:
	var out: Array[int] = []
	for ch: Dictionary in _channels:
		if bool(ch.get("jump", false)) and not bool(ch.get("ford", false)):
			out.append(int(ch["near"]))
	return out

## E indexul (pe bucla) in elanul unei sarituri care cere AI-ului sa nu
## traverseze pe langa vecin? Vezi [member TrackChannel.ai_keep_side_run_m].
## Fals pe orice pista fara canal care declara elanul (toate, in afara de
## Jodhpur).
func ai_keep_side_at(index: int) -> bool:
	if _channels.is_empty():
		return false
	var n := baked.size()
	if n < 2 or _dists.size() <= n or _dists[n] <= 0.0:
		return false
	var spacing := _dists[n] / float(n)
	for ch: Dictionary in _channels:
		var run_m := float(ch.get("ai_keep_side_run_m", 0.0))
		if run_m <= 0.0 or not bool(ch.get("jump", false)):
			continue
		var before := posmod(int(ch["near"]) - index, n)
		if float(before) * spacing <= run_m:
			return true
	return false

func lateral_distance(index: int, pos: Vector3, route: int = 0) -> float:
	var r := route_at(route)
	return r.lateral_distance(index, pos) if r != null else 1e9

## Pozitia unui punct in SPATIUL BENZII buclei principale: (metri de-a lungul
## soselei, metri lateral de ax, cu semn — pozitiv spre dreapta sensului).
## Proiectie pe segmentul de la indexul dat, deci ieftina si fara cautare:
## apelantul aduce indexul pe care oricum il intretine (Car.road_index).
## E exact spatiul in care sunt intinse UV-urile soselei (_build_road), deci
## si cel in care scrie masca de uzura.
func road_coords(index: int, pos: Vector3) -> Vector2:
	var n := baked.size()
	if n < 2:
		return Vector2.ZERO
	var i := ((index % n) + n) % n
	var j := (i + 1) % n
	var a := baked[i]
	var seg := baked[j] - a
	var seg_len := seg.length()
	var t := 0.0
	if seg_len > 0.001:
		t = clampf((pos - a).dot(seg) / (seg_len * seg_len), 0.0, 1.0)
	return Vector2(_dists[i] + seg_len * t, (pos - a).dot(_side_at(i)))

## Depune uzura in masca drumului de zapada, la pozitia rotii date in lume.
## Pe pistele fara foaie de uzura si in afara soselei nu face nimic — masca
## acopera doar carosabilul, iar o roata pe camp isi lasa urma prin SandTrail.
func stamp_wear(index: int, pos: Vector3, strength: float = 1.0) -> void:
	if _road_wear == null:
		return
	var rc := road_coords(index, pos)
	if absf(rc.y) > width_at_index(index) + 0.5:
		return
	_road_wear.stamp(rc.x, rc.y, strength)

## Consumatori EXTERNI de uzura (ex. LeafCarpet, Kyoto): noduri cu
## `stamp_road(dist_m, lateral_m)`. Spre deosebire de foaia de zapada de mai sus
## (legata de `road_surface == "snow"` si scrisa doar pe teren `loose`), asta
## merge pe orice suprafata: masina cheama `stamp_wear_sinks` indiferent de sosea.
var wear_sinks: Array[Node] = []

func register_wear_sink(sink: Node) -> void:
	if sink != null and not wear_sinks.has(sink):
		wear_sinks.append(sink)

func has_wear_sinks() -> bool:
	return not wear_sinks.is_empty()

## Depune roata la `pos` (lume) in toti consumatorii inregistrati. Doar pe
## carosabil (aceeasi regula ca stamp_wear).
func stamp_wear_sinks(index: int, pos: Vector3) -> void:
	if wear_sinks.is_empty():
		return
	var rc := road_coords(index, pos)
	if absf(rc.y) > width_at_index(index) + 0.5:
		return
	for sink in wear_sinks:
		if is_instance_valid(sink):
			sink.call("stamp_road", rc.x, rc.y)

## Esti pe asfalt, sau pe iarba lenta?
##
## Cea mai importanta intrebare de latime din joc: de ea atarna penalizarea de
## offroad (45% viteza), repunerea si anti-blocajul AI-ului. Pe o pista cu
## profil, marginea trebuie sa fie cea LOCALA — altfel o portiune largita ar
## penaliza masina care merge pe asfaltul ei propriu, iar una stramta ar lasa-o
## sa taie prin iarba la viteza plina.
func is_on_road(index: int, pos: Vector3, route: int = 0) -> bool:
	var r := route_at(route)
	if r == null:
		return false
	# TROTUARUL e drum (decizia dezvoltatorului, Jodhpur POI H): pe tema care
	# declara `shoulder_zones_are_road`, fasia pavata din `shoulder_width_zones`
	# se adauga la latimea „pe drum". Fara cheia asta `paved` e 0 si ramurile de
	# mai jos sunt EXACT cele de dinainte (dovedit cu tools/sv_on_road_diff.gd).
	var paved := _paved_shoulder_at(index) if route == 0 else 0.0
	# TROTUARUL PE LATURA (`paved_level_zones`, San Francisco): latura o da
	# semnul pozitiei fata de ax. Fara zone, `paved` ramane exact cel de sus.
	if route == 0 and not paved_level_zones.is_empty() and baked.size() > 1:
		var bi := posmod(index, baked.size())
		var lat_s := (pos - baked[bi]).dot(_side_at(bi))
		paved = maxf(paved, _paved_level_at(bi, 1.0 if lat_s >= 0.0 else -1.0))
	if route != 0 or (_width_profile().is_empty() and paved <= 0.0):
		return r.is_on_road(index, pos)
	if paved > 0.0:
		if r.lateral_distance(index, pos) > width_at_index(index) + paved + 0.5:
			return false
		return not r.is_other_level(index, pos)
	# Si LATERAL, si VERTICAL — pe AMANDOUA ramurile. Ramura cu profil de latime
	# a fost scrisa inainte de pistele care trec peste ele insele si compara doar
	# in plan; cand a venit pasajul de la Chongqing, testul vertical a intrat in
	# TrackRoute.is_on_road, adica numai pe ramura CEALALTA. Pe un pasaj drept nu
	# s-a vazut (etajele se suprapun cateva zeci de metri). Pe o elice se vede:
	# masurat cu ProbeHelix, un punct fix deasupra spirei de jos, la +17.33 m,
	# raspundea "sunt pe drumul asta" — deci checkpoint-ul se innoia pe spira de
	# jos in timp ce masina urca pe cea de sus, si repunerea urmatoare era un
	# cadou de o tura. Track10/11/12 declara toate custom_width_segments, deci
	# toate trei rulau ramura oarba pe verticala.
	if r.lateral_distance(index, pos) > width_at_index(index) + 0.5:
		return false
	return not r.is_other_level(index, pos)

## Latimea de trotuar care conteaza ca drum la indexul dat (0 in afara
## ferestrelor, sau pe orice tema fara `shoulder_zones_are_road`). Aceleasi
## ferestre si aceeasi rampa ca umarul desenat (`_shoulder_width`), dar doar
## latimea DECLARATA a trotuarului, nu si latirea dupa caderea terenului:
## pedeapsa se ridica numai pe ce e pavat prin decizie.
##
## Cache per index: `is_on_road` se cheama de cateva ori pe cadru per masina.
var _paved_cache: PackedFloat32Array = PackedFloat32Array()
var _paved_n := -1

func _paved_shoulder_at(index: int) -> float:
	if _paved_n != baked.size():
		_paved_n = baked.size()
		_paved_cache = PackedFloat32Array()
		if not bool(theme_flag("shoulder_zones_are_road", false)):
			return 0.0
		var zones: Variant = theme_flag("shoulder_width_zones", null)
		var n := baked.size()
		if zones == null or n < 2:
			return 0.0
		if _dists.size() <= n:
			_paved_n = -1 # traseul inca nu e copt de tot: reincearca
			return 0.0
		_paved_cache.resize(n)
		var total_m := maxf(_dists[n], 0.001)
		for i in n:
			var frac := _dists[i] / total_m
			var w := 0.0
			for z: Vector3 in zones:
				var ramp := TrackSideSampler._ring_window(frac, z.x, z.y,
					SHOULDER_ZONE_RAMP / total_m)
				w = maxf(w, z.z * ramp)
			_paved_cache[i] = w
	if _paved_cache.is_empty():
		return 0.0
	return _paved_cache[posmod(index, _paved_cache.size())]

func lookahead_point(index: int, ahead_m: float, lateral_frac: float,
		route: int = 0) -> Vector3:
	var r := route_at(route)
	if r == null:
		return Vector3.ZERO
	# Latimea de la indexul TINTA, nu de la cel curent — si doar pe bucla
	# principala, fiindca profilul e declarat in fractii de tur. O scurtatura
	# isi pastreaza latimea ei (vezi TrackRoute.half_width).
	var hw := -1.0
	if route == 0 and not _width_profile().is_empty():
		var steps := int(ahead_m / maxf(curve.bake_interval, 0.001))
		hw = width_at_index(index + steps)
	return r.lookahead_point(index, ahead_m, lateral_frac, curve.bake_interval, hw)


## Cat de aproape de capetele unei scurtaturi se mai poate comuta pe ea.
##
## La intrare, scurtatura si soseaua principala pornesc din ACELASI punct si se
## departeaza treptat, deci nu exista o linie peste care sa treci. Fereastra e
## zona in care intrebarea "pe care dintre ele esti?" are sens.
const BRANCH_SNAP_RANGE: float = 45.0
## Cat de clar trebuie sa fii mai aproape de cealalta banda ca sa comuti.
## Fara histereza, o masina exact la mijloc ar oscila intre rute la 60 Hz.
const BRANCH_HYSTERESIS: float = 1.5


## De la ce distanta incepe un AI hotarat sa tinteasca spre scurtatura.
##
## Mai mare decat BRANCH_SNAP_RANGE cu intentie: comutarea de ruta se face pe
## proximitate laterala, deci masina trebuie sa apuce sa se MUTE pe banda
## cealalta inainte ca despicatura sa se termine. Cu o raza egala, AI-ul ar
## incepe sa vireze exact cand ar fi trebuit sa fie deja acolo.
const BRANCH_LURE_RANGE: float = 70.0
## Cat de departe DUPA furca (m, pe bucla) mai momeste o banda cu
## `lure_before_entry_only`: banda pleaca tangent si sta pe asfaltul buclei
## ~25 m, deci o masina abia trecuta de indexul furcii e inca pe ea.
const BRANCH_LURE_GRACE_M: float = 15.0

## E masina in raza de momeala a vreunei furci? Acelasi cerc ca la
## `branch_lure` (fara ocolurile de pedeapsa, care nu se momesc), dar fara
## scanarea benzii: e intrebat in fiecare cadru de zarul de scurtatura
## (`AIController._shortcut_dice_tick`), care are nevoie doar de „se apropie o
## furca", nu de punctul-tinta.
func fork_in_range(pos: Vector3) -> bool:
	for bi in range(1, routes.size()):
		var b := routes[bi]
		if b.detour or b.baked.is_empty():
			continue
		if pos.distance_to(b.baked[0]) <= BRANCH_LURE_RANGE:
			return true
	return false


## Punct-tinta care duce spre intrarea unei scurtaturi.
##
## Intoarce [code]Vector3.INF[/code] daca nu e nicio bifurcatie in fata — asa
## apelantul stie sa-si pastreze tinta obisnuita, fara sa mai intrebe nimic.
func branch_lure(pos: Vector3, ahead_m: float, main_index: int = -1) -> Vector3:
	for bi in range(1, routes.size()):
		var b := routes[bi]
		# Opt-in (TrackBranch.lure_before_entry_only): doar inainte de furca
		# (plus o toleranta), nu si dupa ce masina a ramas pe bucla.
		if b.lure_before_entry_only and main_index >= 0:
			var past := fposmod(frac_at(main_index) - b.entry_frac, 1.0)
			var grace := BRANCH_LURE_GRACE_M / maxf(route_at(0).length(), 1.0)
			if past > grace and past < 0.5:
				continue
		# Un ocol de pedeapsa nu se momeste niciodata: se ia doar cand banda
		# directa e inchisa, si atunci decide ceasul hazardului prin
		# `AiController._span_line`. Vezi `TrackRoute.detour`.
		if b.detour:
			continue
		if pos.distance_to(b.baked[0]) > BRANCH_LURE_RANGE:
			continue
		var bidx := b.closest_index_global(pos)
		# Acelasi test de etaj ca la `resolve_route`, si din acelasi motiv:
		# raza de momeala e 3D, dar 70 m acopera doua etaje de spirala.
		if b.is_other_level(bidx, pos):
			continue
		return b.lookahead_point(bidx, ahead_m, 0.0, curve.bake_interval)
	return Vector3.INF


## Pe ce ruta si la ce index e masina acum. Intoarce (ruta, index).
##
## Se cheama in fiecare cadru din [code]Car[/code], deci calea obisnuita —
## nicio scurtatura in apropiere — trebuie sa fie ieftina: o iesire imediata.
##
## Comutarea recalculeaza indexul cu o scanare completa pe ruta noua, si asta e
## si motivul pentru care scurtatura poate taia ORICAT. Cautarea locala
## obisnuita are o fereastra de ~72 m in lungul traseului; o revenire care sare
## mai mult de-atat ar lasa indexul agatat in urma, iar fractia de tur ar
## ingheta. Scanarea se face o singura data per comutare, nu per cadru.
func resolve_route(route: int, index: int, pos: Vector3) -> Vector2i:
	if routes.size() < 2:
		return Vector2i(route, index)
	if route == 0:
		for bi in range(1, routes.size()):
			var b := routes[bi]
			if pos.distance_to(b.baked[0]) > BRANCH_SNAP_RANGE:
				continue
			var bidx := b.closest_index_global(pos)
			if bidx == 0:
				continue # inca inainte de despicare
			# [b]Si la ACELASI ETAJ.[/b] `lateral_distance` e 2D prin proiect
			# (o banda urca, deci cota difera de la un capat la altul), iar
			# raza de comutare e 3D — dar 45 m de raza acopera doua etaje ale
			# unei spirale. Rampa de serviciu a pasajului rotativ sta la y 39
			# fix peste cheiul de la y 7, si masurat pe ProbeRace masinile de
			# pe chei comutau pe ea: 2-3 repuneri pe cursa la frac 0.50, cu
			# masina „pe o banda" aflata la 32 m deasupra ei. Memoria
			# `pista-peste-pista` — de fiecare data cand pista trece peste ea
			# insasi, testul care lipseste e cel vertical.
			if b.is_other_level(bidx, pos):
				continue
			# O banda INCHISA (vaca culcata in gura, lava) nu e ruta: nu comuta
			# pe ea pe proximitate. Masurat pe Track17: ulicioara pleaca tangent
			# si sta pe asfaltul buclei ~25 m, iar plutonul era comutat pe ea
			# cu vaca deja culcata — se oprea in vaca, iar vaca (regula de
			# siguranta) nu se mai putea ridica: 23-45 repuneri/cursa.
			#
			# Exceptia: o poarta care declara `lane_passable()` (mareea de pe
			# Ha Long) inchide banda doar pentru DECIZIA AI-ului; cine intra
			# totusi trece prin apa, incetinit — e pe banda, nu pe iarba.
			if not branch_is_passable(bi):
				continue
			if b.lateral_distance(bidx, pos) + BRANCH_HYSTERESIS \
					< routes[0].lateral_distance(index, pos):
				return Vector2i(bi, bidx)
		return Vector2i(0, index)
	var cur := route_at(route)
	if cur == null:
		return Vector2i(0, index)
	var last := cur.count() - 1
	var near_end := index >= last - 1 \
		or pos.distance_to(cur.baked[last]) < BRANCH_SNAP_RANGE * 0.5
	if near_end:
		return Vector2i(0, routes[0].closest_index_global(pos))
	# Iesire de siguranta: ai parasit banda si esti clar mai aproape de sosea.
	# Fara ea, o masina impinsa de pe banc ar ramane legata de o ruta pe care
	# nu mai e, cu tot ce inseamna asta pentru checkpoint si pozitie.
	if cur.lateral_distance(index, pos) > cur.half_width * 2.5:
		var mi := routes[0].closest_index_global(pos)
		if routes[0].lateral_distance(mi, pos) < cur.lateral_distance(index, pos):
			return Vector2i(0, mi)
	return Vector2i(route, index)

func spawn_transforms(count: int) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var n := baked.size()
	for i in count:
		var back_m := 8.0 + float(i / 2) * 8.0
		var idx := ((n - int(back_m / curve.bake_interval)) % n + n) % n
		var side := (-1.0 if i % 2 == 0 else 1.0) * width_at_index(idx) * 0.4
		var pos := baked[idx] + _side_at(idx) * side + Vector3.UP * 0.5
		var dir := (baked[(idx + 1) % n] - baked[idx]).normalized()
		result.append(Transform3D(Basis.looking_at(dir, Vector3.UP), pos))
	return result
