@tool
class_name TrackFromPath
extends Track
## Pista custom editabila VIZUAL in editorul Godot:
##  1. deschide scena (ex. Track01.tscn)
##  2. selecteaza nodul copil "Path" — apar gizmo-urile curbei in viewport
##  3. trage punctele / adauga puncte noi (toolbar-ul Path3D de sus)
##  4. bifeaza "Regenerate" in Inspector pe nodul radacina -> pista se
##     reconstruieste pe loc (asfalt, pereti, borduri, decor, tot)
##  5. salveaza scena — doar curba se salveaza; restul se genereaza mereu
##
## MUNTI SI DEALURI: adauga noduri [TerrainPeak] oriunde sub radacina si
## trage-le in viewport — X/Z = unde sta masivul, Y = cota varfului, raza in
## Inspector. La Regenerate terenul se ridica spre ele; asfaltul ramane mereu
## la cota curbei (banda de protectie din TrackSideSampler._lift_peaks).
##
## SCURTATURI: adauga noduri [TrackBranch] (tot Path3D) si deseneaza doar
## MIJLOCUL benzii — capetele se lipesc singure de bucla principala. Latimea si
## `wet` sunt in Inspector; vezi antetul lui TrackBranch pentru de ce o
## scurtatura fara contragreutate nu e o decizie, ci un cadou.
##
## Nota: generatorul isi face propriile tangente netede (Catmull-Rom) din
## POZITIILE punctelor — manerele bezier ale curbei sunt ignorate.

@export var custom_name: String = "Pista noua"
@export_enum("forest", "desert", "island", "baikal", "stromboli", "chongqing",
	"cappadocia", "serengeti", "machupicchu", "fiordland", "jodhpur", "kyoto",
	"monumentvalley", "okinawa", "transfagarasan", "halong", "carrara", "angkor",
	"sanfrancisco") var custom_theme: String = "forest"
@export var custom_half_width: float = 7.0
## Samanta lumii procedurale, separata de numele de afisare. Gol = samanta vine
## din `custom_name` (comportamentul vechi, bit-identic). Se pune cand numele de
## afisare poate sa se schimbe (Monument Valley: nume de UI de decis, brief
## §3.1.1) fara sa remestece decorul. Vezi Track.world_seed_name.
@export var custom_world_seed_name: String = ""
## Unghiul soarelui pentru pista asta, cand tema nu-l nimereste.
##
## (0,0,0) = lasa tema in pace, deci pistele care nu-l ating nu se schimba.
## x = elevatia (negativ), y = azimutul. Sta AICI, ca nod editabil, si nu doar
## in tema, fiindca e reglaj de PISTA: depinde de directia in care merge chiar
## traseul asta, si traseul se muta din editor. Cand s-a mutat ultima data,
## azimutul din tema a ramas pe traseul vechi si umbrele au iesit din cadru.
## Se masoara cu tools/ProbeCappAzimut (baleiaza cercul pe tot turul) si cu
## tools/ProbeCappUmbraCadru (duce varful umbrei si il cauta pe banda).
##
## Pe Cappadocia (-17, 25) compromisul e masurat pe POZA, ca abatere de
## luminanta pe carosabil, si NU e curat pe toate fractiile:
##                  frac 0.06   frac 0.10
##   azimut vechi      34.52       23.99
##   azimut nou        24.32       25.05
## 0.06 pierde mai mult decat castiga 0.10. Se accepta fiindca benzile de la
## 0.06 erau facute de un soare de VEST care raka in lungul drumului — adica de
## chiar greseala care muta rasaritul din vale. Izolat prin rulare cu azimutul
## nou si elevatia veche: la 0.06 cifra e 24.15 la orice elevatie, deci
## pierderea vine din azimut, nu din inaltarea soarelui. Elevatia (13 -> 17)
## aduce singurul castig real: la 0.10, 20.34 -> 25.05, fiindca scurteaza
## umbrele cat sa cada PE banda in loc sa treaca pe langa ea.
@export var custom_sun_rotation_deg: Vector3 = Vector3.ZERO
## Stratul de culoare de SUB drum (Valea Rosie pe Cappadocia).
##
## Alpha 0 = stins, deci restul pistelor nu se schimba. Tinteaza terenul de sub
## `custom_strata_line`, cu `custom_strata_fade` metri de cota pentru degrade.
## E oglinda lui rock_band_tint din teme, care tinteaza PESTE o cota.
## Cotele se aleg din histograma terenului, nu din ochi: tools/ProbeCappStrat.
@export var custom_strata_tint: Color = Color(0, 0, 0, 0)
@export var custom_strata_line: float = 0.0
@export var custom_strata_fade: float = 12.0
## BENZILE ORIZONTALE de deasupra stratului de baza (Valea Rosie, brief §1:
## "faleze in benzi roz-crem-rosu"). Lista goala = stins, deci restul pistelor
## nu se schimba cu un pixel.
##
## Fiecare Vector4 e (cota_de_jos, cota_de_sus, fade_in_metri, rezervat), cu
## tenta de pe aceeasi pozitie din `custom_strata_band_tints`. Se aplica de jos
## in sus, dupa `custom_strata_tint`: o banda de sus acopera coada celei de
## dedesubt — stratigrafie, nu amestec.
##
## Cotele NU se aleg din ochi, si nici latimile. Doua masuratori sunt
## obligatorii inainte (amandoua au rasturnat planul initial pe Cappadocia, vezi
## nota din Track._build_terrain):
##   1. Cate randuri de vertecsi are suprafata tintita pe VERTICALA. Sub un rand
##      la ~5 m de cota, o banda nu poate avea muchie — Gouraud o intinde pe
##      toata fata (memoria `benzi-vertex-color-bisect`). Scarpul rapei 0 de pe
##      Cappadocia are ZERO randuri intermediare (o celula de 7.9 m pentru 15-33
##      m de cadere), deci acolo benzile sunt imposibile, nu doar nereglate.
##   2. La ce DISTANTA DE CAMERA ajunge suprafata in cadrele reale de joc, fata
##      de `fog_begin`/`fog_end` ale temei. Malul opus al Vaii Rosii e la
##      225-300 m, cu ceata 90 -> 250 m: 97% ceata la frac 0.27. Vertecsii se
##      coloreaza corect si pe ecran nu ajunge nimic.
@export var custom_strata_bands: Array[Vector4] = []
@export var custom_strata_band_tints: Array[Color] = []
## ETAJUL DE PESTE O COTA, de pe nodul pistei (mecanismul alpin `rock_band_tint`
## / `rock_line` / `rock_fade` din Track.themes(), fara sa fie in tema): pe
## Serengeti e iarba VERDE de altitudine — padurea de ceata (POI D), buza si
## craterul —, adica o proprietate a MUNTELUI (cota absoluta), nu a fractiei.
## Alpha 0 = nesetat, tema ramane bit-identica.
@export var custom_rock_band_tint: Color = Color(0, 0, 0, 0)
@export var custom_rock_line: float = 0.0
@export var custom_rock_fade: float = 12.0
## PUNTE DE LEMN pe traseul principal (scandurile clasei `wood` pe carosabil, aceeasi geometrie si
## coliziune): intervale (frac_start, frac_end) pe INDICE. Cheia de tema `wood_deck_ranges`
## (puntea Kiyomizu de pe Kyoto), declarata de PISTA: pontonul San Francisco. Gol = tema neatinsa.
@export var custom_wood_deck_ranges: Array[Vector2] = []
## Culoarea scandurilor (cheia de tema `wood_deck_color`); alfa 0 = cea a temei.
@export var custom_wood_deck_color: Color = Color(0, 0, 0, 0)
## Scandurile se si AUD (cheia de tema `wood_deck_voice`): bucla `plank_rattle` a CarAudio cat
## jucatorul ruleaza pe interval. Implicit nu: puntea Kiyomizu ramane muta ca inainte.
@export var custom_wood_deck_voice: bool = false
## Din ce e facut drumul — schimba materialul, marcajele si urmele lasate de
## masini. Vezi Track.road_surface (e o alegere a PISTEI, nu a temei).
@export_enum("asphalt", "dirt", "snow") var custom_road_surface: String = "asphalt"
## Poarta de start a pistei — GLB-ul ales cu butonul de fisier.
##
## Gol = ce cere tema, si daca nici tema nu cere nimic, poarta implicita.
## Scrie "none" de mana ca sa NU ai poarta deloc.
##
## Modelul se scaleaza singur pe latimea soselei si isi ia coliziunea pe
## picioare din bbox, deci orice arcada merge fara cifre de potrivit. Atlasul
## comun se aplica automat, asa ca GLB-ul are nevoie de UV-uri spre sloturi
## de paleta ca restul assetelor — vezi docs/style_bible.md §4.
@export_file("*.glb") var custom_gate_model: String = ""
## Cota marii, RELATIV la media cotelor soselei (doar tema "island").
## Vezi Track.sea_level_offset — nu e o cota absoluta in lume.
@export var custom_sea_level_offset: float = -7.0
@export var custom_ramp_fracs: Array[float] = []
@export var custom_hazard_fracs: Array[float] = []
## Conducta sparta care pulseaza apa peste drum (fractii 0..1).
@export var custom_hose_fracs: Array[float] = []
## Situl cu schelet de dinozaur: fiecare Vector2 = (fractie, parte ±1).
@export var custom_dino_spots: Array[Vector2] = []
## Arcade de stanca prin care trece soseaua (fractii 0..1).
@export var custom_arch_fracs: Array[float] = []
## Defilee: intervale (frac_start, frac_end) unde falezele strang drumul de
## ambele parti — inalte, apropiate, fara ferestre. Momentul-semnatura (#28).
@export var custom_gorge_ranges: Array[Vector2] = []
## Valuri care spala soseaua: fractii pe tur (#247).
##
## Cere o tema cu MARE (`water`) — valul isi ia linia apei de acolo. Pe o pista
## fara mare, se sare cu un avertisment in Output, in loc sa iasa o creasta de
## apa plutind peste desert.
@export var custom_wave_fracs: Array[float] = []
## Portiuni UDE de sosea: intervale (frac_start, frac_end) unde grip-ul lateral
## scade si asfaltul se vede mai inchis la culoare (#246).
##
## Spre deosebire de `wet` de pe o scurtatura, astea sunt pe traseul PRINCIPAL:
## nu-ti dau o ruta alternativa, iti schimba linia pe drumul pe care oricum
## mergi. Un interval poate trece peste linia de start (ex. 0.95 -> 0.05).
@export var custom_wet_ranges: Array[Vector2] = []
## Portiuni de GHEATA pe traseul principal: intervale (frac_start, frac_end).
## Alta suprafata, nu asfalt ud: grip mult mai jos (drift-ul devine modul de
## condus), banda proprie fara borduri/linie/umeri, culoar marcat cu bete cu
## stegulete, si vantul temei sufla doar aici. Vezi Track._ice_ranges.
@export var custom_ice_ranges: Array[Vector2] = []

## Intervalele de suprafata AFANATA (cenusa, nisip negru adanc). Vezi
## Track._loose_ranges. Pe Stromboli: plaja de la B si buza+coborarea D-E.
@export var custom_loose_ranges: Array[Vector2] = []

## Intervalele de DRUM DE PAMANT pe o pista cu asfalt: (frac_start, frac_end), cu
## trecere peste linia de start permisa. Spre deosebire de `custom_road_surface`
## (toata pista) si de `custom_loose_ranges` (doar grip), schimba si ce se vede:
## soseaua primeste materialul drumului de pamant, dispar linia de mijloc,
## bordurile si urmele coapte, iar masinile ridica praf si lasa urme pe interval.
## Grip-ul vine din `loose_grip` al temei, pe aceeasi cale ca la loose. Vezi
## Track._dirt_ranges. Lista goala = pista nu se schimba cu un bit.
@export var custom_dirt_ranges: Array[Vector2] = []

## Intervalele de TREPTE (ruina ca si carosabil, Machu Picchu POI B). Vezi
## Track._step_ranges: coliziunea ramane panta lina, treptele sunt doar in
## vizual + vibratia de ±3 cm pe raycast-ul suspensiei (Car.STEP_NOISE_M).
@export var custom_step_ranges: Array[Vector2] = []
## Intrari de mina lipite de perete: fiecare Vector2 = (fractie, parte ±1).
@export var custom_mine_spots: Array[Vector2] = []
## Caruselul: morisca cu vane care matura soseaua (gimmick de timing).
@export var custom_carousel_fracs: Array[float] = []
## Deviatorul: bariera oblica care iti schimba traiectoria (gimmick de linie).
@export var custom_deflector_fracs: Array[float] = []
## Creasta de fly-off: te arunca in aer, cu plasa de respawn dedesubt.
@export var custom_flyoff_fracs: Array[float] = []
## [b]ATENTIE la comentarii in .tscn.[/b] O linie care incepe cu `#` INTRE
## proprietatile unui nod TAIE TACUT tot ce urmeaza: parserul se opreste acolo
## si restul proprietatilor raman pe implicit, fara nicio eroare. S-a masurat
## pe Track13: un bloc de 8 randuri de comentariu inaintea lui
## `custom_loose_ranges` a facut ca acela sa ajunga `[]` — adica grip-ul de
## 0.8x de pe molozul POI D nu s-a aplicat niciodata, desi valoarea era scrisa
## in fisier. Documentatia unei valori se pune AICI, langa export, nu in .tscn.
##
## Culoare cu o SINGURA trecere: (frac_start, frac_end, linie cu semn -1..1).
## Pentru blocajele de decor care inchid soseaua si lasa o fanta pe o parte
## anume — pilotii sunt trimisi acolo, in loc sa aleaga malul dupa
## personalitate ca la `_lane_bias`. Vezi Track.lane_forced_at.
@export var custom_lane_corridors: Array[Vector3] = []
## Sector cu obstacol PE AXA si trecere pe AMBELE parti: (frac_start, frac_end, |linie| minima 0..1).
## Pilotul se tine de margine, pe malul lui de personalitate — ca la trenul pe sens de pe Baikal,
## dar declarat de pista (stalpii din sala galeriei Carrara, brief §2 POI D). Vezi Track.lane_bias_at.
@export var custom_lane_bias: Array[Vector3] = []
## Landmark-uri hero: fiecare Vector3 = (fractie, parte ±1, id-model din
## _LANDMARKS). Desert: 0=turn apa, 1=benzinarie, 2=moara, 3=semn Route 66,
## 4=ecran drive-in, 5=stalp GAS, 12=baraca minerului.
## Okinawa: 6=casa de sat, 7=far, 8=poarta torii, 9/10=shisa (gura deschisa /
## inchisa), 11=zid gusuku.
@export var custom_landmarks: Array[Vector3] = []
## Rapele: (frac_start, frac_end, adancime_m, latura ±1 sau 0 = ambele).
## Terenul urmareste soseaua peste tot; aici il sapam inapoi, ca sa existe unde
## sa cazi. Fara o rapa sub un fly-off, zbori si aterizezi linistit pe nisip.
@export var custom_ravines: Array[Vector4] = []
## Care dintre rapele de mai sus sunt CORNISE (indici in `custom_ravines`):
## buza cade la jumatate de metru de asfalt, ca pe un drum de munte sau pe un
## viaduct — nu valea lina de sub un fly-off. Vezi Track._cornice_ravines.
@export var custom_cornice_ravines: Array[int] = []
## Care dintre rapele de mai sus sunt VIADUCTE (indici in `custom_ravines`):
## terenul coboara si SUB sosea, tablierul ramane in aer, iar pilele/arcadele
## din kit se pun sub el (Baikal, viaductul Circum-Baikal). Se combina cu
## `custom_cornice_ravines` (cazi de pe margine). Vezi Track._viaduct_ravines.
@export var custom_viaduct_ravines: Array[int] = []
## Marja plasei de repunere a viaductelor (m dincolo de amprenta tablierului).
## Negativ (implicit) = [constant Track.VIADUCT_NET_MARGIN], deci nicio pista
## existenta nu se schimba. Vezi [method Track._viaduct_net_margin].
@export var custom_viaduct_net_margin: float = -1.0
## Elanul plasei de repunere, per viaduct: (indice in `custom_ravines`, metri
## inapoi). Fara intrare = 16 (comportamentul vechi). Vezi
## [method Track._viaduct_net_backoff].
@export var custom_viaduct_net_backoffs: Array[Vector2] = []
## Care dintre CORNISE sunt taiate VERTICAL (indici in `custom_ravines`):
## peretele de sub buza cade drept, nu in panta. Se cere doar unde ceva urca pe
## langa faleza — baloanele ancorate de sub cornisa Vaii Rosii. Vezi
## Track._scarp_ravines.
@export var custom_scarp_ravines: Array[int] = []
## PODELE de rapa: (indice in `custom_ravines`, cota ABSOLUTA y). Sapatura nu
## coboara sub cota — o cornisa cu podea e o faleza cu un chei uscat la picior
## (Chongqing D: Hongya Dong sta pe el, apa incepe dincolo). Vezi
## Track._ravine_floors.
@export var custom_ravine_floors: Array[Vector2] = []
## PLATOURI DE BANC: dreptunghiuri plate care inlocuiesc campul de teren — doua
## alaturate, cu cote diferite si margine DURA intre ele, fac o treapta verticala
## (fata unui gradon de cariera). Fiecare element e un Dictionary cu cheile `x0`, `x1`,
## `z0`, `z1` (coordonate de LUME, z0 < z1), `lvl` (PackedVector2Array de (x, cota
## SOSELEI); liniar pe portiuni, fixat la capete) si `soft` (Vector4: cat se stinge
## in afara marginii vest / est / nord / sud, 0 = margine dura). Terenul randeaza
## treapta cu randuri fine ([constant Track.BENCH_FINE_DIV]) pe randul si coloana care
## contin o margine dura, deci fata iese aproape verticala — la grila de 7.92 m ar fi
## o panta de ~50 grade. Margini dure pot fi doar E-V sau N-S (aliniate la axele
## lumii). Vezi [method TrackSideSampler._apply_benches]. Generat de
## `tools/gen_carrara_route.py`.
@export var custom_bench_patches: Array[Dictionary] = []
## Rape cu racord strans (indici in `custom_ravines`): marginea asfaltului nu mai cade 1 m
## inaintea buzei. Vezi [member TrackSideSampler.tight_ravines].
@export var custom_tight_ravines: Array[int] = []

## LATIMEA rapelor: (indice de rapa, metri de la buza). Vezi
## Track._ravine_widths. Fara ea saparea se intinde lateral la infinit si valea
## n-are mal opus — faleza citeste ca bordura de sant.
@export var custom_ravine_widths: Array[Vector2] = []
## LIMBI DE MAL: (indice de rapa, fractia centrului, semilungime pe sosea m,
## latime dincolo de marginea asfaltului m). Acolo rapa nu sapa: terenul ramane
## la cota umarului (Kyoto F: odihna carului Gion Matsuri pe malul iazului).
## Vezi TrackSideSampler.ravine_capes.
@export var custom_ravine_capes: Array[Vector4] = []
## Vezi [method Track._ravine_floor_slopes].
@export var custom_ravine_floor_slopes: Array[Vector2] = []
## APA intr-o rapa: (indice in `custom_ravines`, cota ABSOLUTA a apei, metri
## de elan la repunere). Pe o tema fara mare rapa ramane altfel uscata. Vezi
## Track._build_ravine_water.
@export var custom_ravine_water: Array[Vector3] = []
## GARDURI pe marginile soselei principale, pe intervale de fractii (x, y).
## Acelasi model ca `TrackBranch.edge_fence` (stalpi + rigle + panouri), cu
## perete nevazut daca `custom_road_fence_solid`. Primul consumator: vadul de
## pe Ha Long. Vezi Track._build_road_fences.
@export var custom_road_fence_ranges: Array[Vector2] = []
@export var custom_road_fence: PackedScene
@export var custom_road_fence_solid: bool = true
@export var custom_road_fence_board_every: int = 2
## STILURI de apa (optional). Fiecare Dictionary: "ravines": Array[int] (indicii
## din `custom_ravines`) si/sau "channels": true, plus chei de tema `water_*`
## care se suprascriu pentru acele ape (ex. `water_shallow_rgb`, `water_foam`,
## `water_crest`, `water_wave_amp_k`). Gol = toate apele iau tema. Vezi
## Track._water_styles.
@export var custom_water_styles: Array[Dictionary] = []
## DEBLEE: (frac_start, frac_end pe LUNGIME, cota ABSOLUTA a buzei, latura
## +-1). Soseaua taiata in teren: pe latura data peretele urca de la umar pana
## la buza. Perechea pe plus a rapei-cornisa. Vezi
## TrackSideSampler._lift_cuttings.
@export var custom_cuttings: Array[Vector4] = []
## Forma debleelor: (umar plat dincolo de asfalt m, panta peretelui m/m,
## intindere m). Umarul sub ~5 m lasa un prag pe marginea asfaltului din cauza
## grilei de teren de 7.9 m — vezi TrackSideSampler._lift_cuttings.
@export var custom_cutting_shape: Vector3 = Vector3(5.5, 1.3, 40.0)
## PARAPET DECLARAT: (frac_start, frac_end, regim RAIL_*, latura +-1 sau 0).
## Vezi Track._rail_segments — pe o pista fara gard (`walls: false`) singurul
## regim cu efect e RAIL_POSTS: stalpi rari pe buza, fara coliziune.
@export var custom_rail_segments: Array[Vector4] = []
## PARAPET CU COLIZIUNE: (frac_start, frac_end, latura +-1 sau 0 = ambele, STIL:
## 0 beton alb-rosu, 1 buza de stanca, 2 berma de moloz, 3 balustrada de gresie). Fractiile
## sunt pe LUNGIME. Vezi Track._build_parapets. Gol = fara.
@export var custom_parapets: Array[Vector4] = []
## APA declarata, ca poligon in plan XZ (coordonate de lume): se sapa la
## `lagoon_depth` sub media soselei, cu mal lin (TrackSideSampler.LAGOON_*).
## E singurul fel de a pune apa DOAR pe o parte a lumii: `seabed_drop` inunda
## tot exteriorul buclei (insula), iar un oras la confluenta are apa pe doua
## laturi si dealuri pe celelalte. Gol = fara. Vezi Track._lagoon_points.
@export var custom_lagoon: Array[Vector2] = []
## PASAJE PE PILONI: intervale de tur (fractii x..y) in care soseaua trece in
## aer PESTE un alt tronson al aceleiasi piste. Terenul nu urca dupa tablier,
## tablierul primeste fusta + parapet, pilonii vin din DecorManual. Vezi
## Track._overpass_ranges.
@export var custom_overpass_ranges: Array[Vector2] = []
## Bolovani care cad de pe faleza.
@export var custom_rockfall_fracs: Array[float] = []
## Treceri de cale ferata. Trenul ucide la contact si te repune.
@export var custom_train_fracs: Array[float] = []
## Tren PE SENS: sina in lungul soselei, trenul vine din fata (Baikal, viaduct).
## Cere o portiune dreapta (~100 m) — sina se scurteaza singura la cat e drept.
@export var custom_train_along_fracs: Array[float] = []
## Torosuri (Baikal): creste de gheata peste culoar, kicker-e naturale mici
## (0.75 m). Vezi Track._build_hummock.
@export var custom_hummock_fracs: Array[float] = []
## Campuri de placi crapate (Baikal): intervale (frac_start, frac_end) pe care
## gheata se sparge in placi Voronoi cu fisuri de apa neagra si placi „vii"
## care se inclina si se rup. Au sens doar pe o portiune din
## `custom_ice_ranges`. Vezi IceFieldHazard.
@export var custom_ice_field_ranges: Array[Vector2] = []
## Sectoare cu latime proprie: (frac_start, frac_end, half_width). Restul
## pistei ramane la `custom_half_width`, iar trecerea se face pe o rampa de
## Track.WIDTH_RAMP_M metri de fiecare parte — deci un sector mai scurt decat
## doua rampe nu-si atinge niciodata latimea ceruta. Vezi Track.width_at.
@export var custom_width_segments: Array[Vector3] = []
## Strangeri locale PESTE sectoare: (frac_start, frac_end, half_width), cu
## rampa proprie de Track.PINCH_RAMP_M din latimea locala. Vezi
## Track._width_pinches (portile Jodhpur, dopul de 7 m).
@export var custom_width_pinches: Array[Vector3] = []
## Regenerate vine din Track (checkbox-ul e mostenit); aici doar ne aplicam
## intai exporturile custom_* si curba de pornire. Citirea punctelor din
## nodul "Path" traieste tot in Track — orice pista o are, nu doar asta.
func _editor_regenerate() -> void:
	_apply_custom()
	_ensure_starter_curve()
	rebuild()

func _ready() -> void:
	_apply_custom()
	_ensure_starter_curve()
	super._ready()

func _apply_custom() -> void:
	track_name = custom_name
	if not custom_world_seed_name.is_empty():
		world_seed_name = custom_world_seed_name
	half_width = custom_half_width
	road_surface = custom_road_surface
	sea_level_offset = custom_sea_level_offset
	apply_theme(custom_theme)
	# DUPA apply_theme: aici e suprascrierea pistei peste ce cere tema.
	gate_model = custom_gate_model

## Abaterile pistei de la tema ei, din nodurile editabile de mai sus.
##
## Se construieste doar ce e chiar setat: un dictionar gol inseamna "tema
## nemodificata", si `_with_overrides` intoarce atunci baza neatinsa. Asa
## pistele care nu ating cheile astea raman bit-identice.
func _theme_overrides() -> Dictionary:
	var over := {}
	if custom_sun_rotation_deg != Vector3.ZERO:
		over["sun_rotation_deg"] = custom_sun_rotation_deg
	if custom_strata_tint.a > 0.0:
		over["strata_tint"] = custom_strata_tint
		over["strata_line"] = custom_strata_line
		over["strata_fade"] = custom_strata_fade
	if not custom_strata_bands.is_empty():
		over["strata_bands"] = custom_strata_bands
		over["strata_band_tints"] = custom_strata_band_tints
	if custom_rock_band_tint.a > 0.0:
		over["rock_band_tint"] = custom_rock_band_tint
		over["rock_line"] = custom_rock_line
		over["rock_fade"] = custom_rock_fade
	if not custom_wood_deck_ranges.is_empty():
		over["wood_deck_ranges"] = custom_wood_deck_ranges
	if custom_wood_deck_color.a > 0.0:
		over["wood_deck_color"] = custom_wood_deck_color
	if custom_wood_deck_voice:
		over["wood_deck_voice"] = true
	return over


func _ramp_fracs() -> Array[float]:
	return custom_ramp_fracs

func _hazard_fracs() -> Array[float]:
	return custom_hazard_fracs

func _hose_fracs() -> Array[float]:
	return custom_hose_fracs

func _dino_spots() -> Array[Vector2]:
	return custom_dino_spots

func _arch_fracs() -> Array[float]:
	return custom_arch_fracs

func _gorge_ranges() -> Array[Vector2]:
	return custom_gorge_ranges

func _wet_ranges() -> Array[Vector2]:
	return custom_wet_ranges

func _ice_ranges() -> Array[Vector2]:
	return custom_ice_ranges

func _loose_ranges() -> Array[Vector2]:
	return custom_loose_ranges

func _dirt_ranges() -> Array[Vector2]:
	return custom_dirt_ranges

func _step_ranges() -> Array[Vector2]:
	return custom_step_ranges


func _wave_fracs() -> Array[float]:
	return custom_wave_fracs

func _mine_spots() -> Array[Vector2]:
	return custom_mine_spots

func _carousel_fracs() -> Array[float]:
	return custom_carousel_fracs

func _deflector_fracs() -> Array[float]:
	return custom_deflector_fracs

func _flyoff_fracs() -> Array[float]:
	return custom_flyoff_fracs

func _lane_corridors() -> Array[Vector3]:
	return custom_lane_corridors

func _lane_bias_sectors() -> Array[Vector3]:
	return custom_lane_bias

func _landmark_spots() -> Array[Vector3]:
	return custom_landmarks

func _ravines() -> Array[Vector4]:
	return custom_ravines


func _bench_patches() -> Array:
	return custom_bench_patches


func _tight_ravines() -> Array[int]:
	return custom_tight_ravines


func _rail_segments() -> Array[Vector4]:
	return custom_rail_segments

func _parapet_segments() -> Array[Vector4]:
	return custom_parapets

func _cornice_ravines() -> Array[int]:
	return custom_cornice_ravines

func _viaduct_ravines() -> Array[int]:
	return custom_viaduct_ravines

func _viaduct_net_backoff(ri: int) -> float:
	for v in custom_viaduct_net_backoffs:
		if int(v.x) == ri:
			return v.y
	return 16.0

func _viaduct_net_margin() -> float:
	return custom_viaduct_net_margin if custom_viaduct_net_margin >= 0.0 		else VIADUCT_NET_MARGIN

func _scarp_ravines() -> Array[int]:
	return custom_scarp_ravines

func _ravine_floors() -> Array[Vector2]:
	return custom_ravine_floors


func _ravine_widths() -> Array[Vector2]:
	return custom_ravine_widths


func _ravine_capes() -> Array[Vector4]:
	return custom_ravine_capes


func _ravine_floor_slopes() -> Array[Vector2]:
	return custom_ravine_floor_slopes


func _ravine_water() -> Array[Vector3]:
	return custom_ravine_water


func _road_fences() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if custom_road_fence == null:
		return out
	for r in custom_road_fence_ranges:
		out.append({"from": r.x, "to": r.y, "scene": custom_road_fence,
			"solid": custom_road_fence_solid, "solid_lead": 0.0,
			"board_every": custom_road_fence_board_every})
	return out


func _water_styles() -> Array[Dictionary]:
	return custom_water_styles


func _cuttings() -> Array[Vector4]:
	return custom_cuttings


func _cutting_shape() -> Vector3:
	return custom_cutting_shape


func _lagoon_points() -> Array[Vector2]:
	if custom_lagoon.is_empty():
		return super()
	return custom_lagoon

func _overpass_ranges() -> Array[Vector2]:
	return custom_overpass_ranges

func _rockfall_fracs() -> Array[float]:
	return custom_rockfall_fracs

func _train_fracs() -> Array[float]:
	return custom_train_fracs

func _ice_field_ranges() -> Array[Vector2]:
	return custom_ice_field_ranges

func _train_along_fracs() -> Array[float]:
	return custom_train_along_fracs

func _hummock_fracs() -> Array[float]:
	return custom_hummock_fracs

func _width_segments() -> Array[Vector3]:
	return custom_width_segments

func _width_pinches() -> Array[Vector3]:
	return custom_width_pinches

## Daca curba lipseste sau are prea putine puncte, o umplem cu un circuit
## de pornire decent — ai de unde sa incepi sa tragi de puncte.
func _ensure_starter_curve() -> void:
	var path := get_node_or_null("Path") as Path3D
	if path == null:
		path = Path3D.new()
		path.name = "Path"
		add_child(path)
		if Engine.is_editor_hint():
			path.owner = get_tree().edited_scene_root
	if path.curve != null and path.curve.point_count >= 3:
		return
	var starter := Curve3D.new()
	for p in [Vector3(0, 0, 0), Vector3(70, 0, 0), Vector3(110, 2, -35),
			Vector3(105, 5, -85), Vector3(60, 2, -115), Vector3(-10, 0, -110),
			Vector3(-50, 3, -75), Vector3(-45, 1, -30)]:
		starter.add_point(p)
	path.curve = starter
