class_name TrackSideSampler
extends RefCounted
## Singura sursa de adevar pentru "unde e loc langa drum".
##
## Toti generatorii de decor (faleze, prop-uri, garduri) cer sloturi de aici in
## loc sa-si refaca propria matematica peste [code]baked[/code]. Doua motive:
##   - regulile de siguranta (apex, franare, distanta fata de alta bucla a
##     pistei) se scriu O DATA si se aplica peste tot;
##   - esantionarea se face in ARC-LENGTH, nu pe indici. Punctele coapte sunt
##     la ~3m distanta pe drept, dar in viraje stranse se inghesuie; a numara
##     indici ar da prop-uri dese in viraje si rare pe drepte, exact invers
##     decat vrem.
##
## Nimeni nu modifica starea de aici — samplerul e read-only dupa constructie.

## Peste pragul asta de curbura normalizata, slotul e "apex": nimic inalt, si
## falezele se retrag ca sa ramana loc de depasire.
##
## Calibrat pe Dunele, nu ales din burta: curbura acolo e p50=0.04, p90=0.11,
## p99=0.29, max=0.43. Prima valoare incercata (0.55) era peste maximul pistei,
## deci NICIUN slot nu se marca vreodata ca apex — regula exista in cod dar nu
## se aplica nicaieri. La 0.18 prinde ultimele ~5% dintre puncte, adica exact
## virajele stranse.
const APEX_CURVATURE: float = 0.18
## Cat de departe in fata se cauta un viraj ca sa marchezi zona de franare.
const BRAKING_LOOKAHEAD_M: float = 25.0
## Cat de dese sunt punctele testate cand se cauta cea mai apropiata bucla de
## pista. Stride 1 = exact ca vechea bucla din track.gd; costa O(n) per apel,
## dar apelurile sunt cateva sute la generare, o singura data.
const CLEARANCE_STRIDE: int = 1

# --- campul de inaltime al terenului ---
## Cat de departe de sosea terenul mai sta exact la cota drumului.
const GROUND_FLAT_RADIUS: float = 45.0
## Peste cati metri se trece de la cota drumului la dunele libere.
const GROUND_BLEND_LEN: float = 70.0
## Raza in care o bucata de sosea mai conteaza pentru inaltimea terenului.
## Trebuie sa acopere TOATA zona de blend (45+70=115), altfel raman puncte fara
## nicio pondere si ar trebui inventata o cota pentru ele.
const GROUND_ROAD_RADIUS: float = 130.0
## Latimea "varfului" ponderii. Sub ea domina punctul cel mai apropiat; peste,
## intra si vecinii. Tinuta >= pasul de esantionare (~6 m), altfel terenul
## capata margele: un cocoas mic in dreptul fiecarui punct copt.
const GROUND_WEIGHT_SOFT: float = 7.0
## Din 2 in 2 puncte coapte = ~6 m.
const GROUND_STRIDE: int = 2
## Cat sta nisipul sub cota asfaltului (buza umarului).
const GROUND_DROP: float = 0.30
## Pe cati metri dincolo de marginea asfaltului terenul e legat de cota LOCALA a
## drumului, in loc de media ponderata.
##
## Media Shepard descrie CORIDORUL, nu marginea: pe o creasta ea sta sub asfalt,
## intr-o vale peste el. Masurat pe Dunele, treapta de la buza soselei la nisip
## iesea intre 0.12 m si 1.32 m in loc de GROUND_DROP — adica un prag pe care
## masina nu-l mai urca la loc dupa ce iese de pe drum (16 profile masurate, 8
## peste 0.15 m). Langa drum raspunsul corect e cota drumului de ACOLO; media
## conteaza abia cand terenul se desprinde de el.
##
## 15 m si nu mai mult: pe pistele care se auto-intersecteaza (Dunele trece la
## ~40 m de ea insasi) cele doua ramuri raman fiecare peste 15 m distanta una de
## alta, deci nu exista punct in care "cea mai apropiata" sa sara de pe una pe
## alta si sa lase o muchie. Vezi ground_y pentru de ce media exista.
const GROUND_LOCK_LEN: float = 15.0

# --- tarmul insulei (doar cand _far_drop > 0) ---
## Cat de departe INAUNTRUL poligonului de control se intinde plaja. Banda e
## asimetrica intentionat: partea uscata e scurta, ca interiorul buclei sa
## ramana ferm uscat (anti-atol, vezi ground_y), iar cea dinspre larg e lunga,
## ca panta pana la -26 m sa citeasca a recif, nu a zid scufundat.
const SHORE_BAND_IN: float = 30.0
## Cat de departe in larg se termina coborarea spre fundul marii.
const SHORE_BAND_OUT: float = 60.0

## Banda efectiva, pe care tema o poate strange (cheile `shore_band_in/out`).
##
## Constantele de mai sus descriu un ATOL: recif care se intinde lenes spre
## larg, potrivit pe Okinawa. O insula vulcanica tanara are tarmul ABRUPT —
## conul intra direct in apa. Cu 30+60 m, plaja de pe Stromboli iesea la
## ~90 m de sosea, deci pedeapsa "intri in mare" nu se putea intampla.
##
## Se seteaza dupa constructie, din Track.rebuild; pistele care nu declara
## nimic raman exact pe valorile vechi.
var shore_in: float = SHORE_BAND_IN
var shore_out: float = SHORE_BAND_OUT
## Malul lagunei, la fel de reglabil ca tarmul (theme "lagoon_band_in/out").
## Implicitul (25 + 45 m) e o plaja de atol; un chei de oras cade in apa in
## cativa metri — cu banda lenesa, terasa de sub cornisa se topea in laguna
## cu 20 m inainte de linia apei (masurat cu ProbeTerrace pe Chongqing).
var lagoon_in: float = LAGOON_BAND_IN
var lagoon_out: float = LAGOON_BAND_OUT
## De la cati metri dincolo de marginea asfaltului incepe sapatura lagunei si
## pe cati metri coboara (theme "lagoon_inner/lagoon_rim"). Implicitul (8+30)
## e plaja de atol; pe Chongqing apa golfului trebuie sa vina pana sub buza
## tablierului (1.5+8), altfel podul peste golf are un prag de namol de 14 m
## pe fiecare parte inainte de linia apei.
var lagoon_inner: float = LAGOON_INNER
var lagoon_rim: float = LAGOON_RIM

# --- laguna dinauntrul buclei (doar cand _lagoon_depth > 0) ---
## Banda de tarm a lagunei, oglinda lui SHORE_BAND_*: IN = spre apa, OUT = spre
## uscat. Mai stramta decat a tarmului exterior fiindca panta e mai scurta —
## laguna e mica si putin adanca, deci trecerea plaja -> apa se face pe zeci de
## metri, nu pe o suta.
const LAGOON_BAND_IN: float = 25.0
const LAGOON_BAND_OUT: float = 45.0

# --- racorduri netede intre campuri de inaltime ---
## Min/max-urile dure dintre campuri (rapa vs. teren, banda secundara vs. fund
## de mare, dune vs. podeaua vailor) lasau cute C0: discontinuitati de panta
## care, la un pas de grila de ~8 m, se citesc ca muchii drepte trase cu rigla
## (issue #97). k = latimea racordului, in metri.
const SMOOTH_RAVINE_K: float = 3.0
const SMOOTH_BRANCH_K: float = 2.0
const SMOOTH_FLOOR_K: float = 0.8

## Rapa: de la cati metri dincolo de marginea asfaltului incepe saparea.
const RAVINE_INNER: float = 4.0
## Peste cati metri se coboara pana la fundul rapei.
const RAVINE_RIM: float = 16.0
## Margini line pe traseu, in fractii de tur.
const RAVINE_FADE_FRAC: float = 0.02

## Rapa de CORNISA: aceeasi taietura, dar cu buza lipita de asfalt.
##
## Implicitul (4 + 16) descrie o VALE de sub o creasta de fly-off: acolo golul
## trebuie sa fie sub traiectorie, la 20 m lateral, iar buza lina e o calitate —
## cine rateaza saritura aluneca in ea, nu se opreste intr-un perete.
##
## Pe un drum de munte descrie insa exact lucrul gresit. Masurat pe traversarea
## Alpilor, taind profilul terenului perpendicular pe sosea: primii 10 m de
## langa asfalt coborau 1.1-1.4 m, adica o pajiste in panta, si abia pe la 20 m
## incepea caderea. Din masina, „prapastia" citea ca un accident de teren —
## puteai iesi cu doua roti pe iarba fara consecinte, ceea ce anuleaza tot ce ar
## trebui sa comunice lipsa parapetului. Cu cornisa, acelasi profil da -5 m pe
## buza si -17 m la cinci metri lateral.
##
## Cu buza la 0.5 m de asfalt si racord pe 6 m, marginea drumului chiar e
## marginea lumii. Nu se schimba implicitul, fiindca rapele de fly-off de pe
## celelalte piste sunt bine asa: se cere per rapa, cu `cornice`.
const RAVINE_CORNICE_INNER: float = 0.5
const RAVINE_CORNICE_RIM: float = 6.0
## Viaduct: cat de departe DINCOLO de axa ajunge buza interioara (metri peste
## jumatatea latimii) si cat de scurt e racordul pana la fund. Cu 1.5 + 2.5,
## chiar sub axa sapatura e la ~85% din adancime; sub tablier nu se vede.
const RAVINE_VIADUCT_OVERHANG: float = 1.5
const RAVINE_VIADUCT_RIM: float = 2.5

## Cornisa TAIATA VERTICAL (scarp): acelasi gol, dar peretele cade drept.
##
## O cornisa obisnuita (0.5 + 6) e o buza urmata de o PANTA: masurat pe
## geometria reala (ProbeBalloon, profilul falezei), terenul tine cota soselei
## pana la 7 m de ax, coboara pe inca 6-7 m si abia la ~13 m se aseaza pe
## podea. Pentru un drum de munte e exact bine — cazi de pe el.
##
## Nu si cand ceva trebuie sa URCE pe langa faleza. Un balon ancorat pe podeaua
## vaii se ridica DREPT si intra in peretele care se apleaca peste el: masurat
## pe colturile cosului de 4.8 m, se infunda dupa 1 m din cei 30 de cursa, si
## ar ajunge sus la 9.6 m in afara asfaltului. Panta nu e un detaliu de stil
## acolo, e ce face hazardul imposibil.
##
## Cu racordul strans la 1.2 m, peretele de sub buza cade drept: podeaua incepe
## la ~2 m de marginea asfaltului, deci coloana de deasupra tarusului e libera
## si cosul chiar ajunge in banda. Se cere PER RAPA (`custom_scarp_ravines`),
## nu se schimba implicitul: celelalte cornise (Baikal, Stromboli, Chongqing)
## sunt bune cu panta lor.
const RAVINE_SCARP_RIM: float = 1.2
## Racordul neted al taieturii verticale. `SMOOTH_RAVINE_K` (3 m) ar rotunji
## inapoi chiar muchia pe care o cerem — la o taietura de 1.2 m, un racord de
## 3 m e mai lat decat peretele.
const SMOOTH_SCARP_K: float = 0.4

# --- masivele declarate (ruda pe PLUS a rapelor) ---
## Banda de protectie a asfaltului: sub PEAK_ROAD_CLEAR de la marginea soselei
## muntele e stins complet, la PEAK_ROAD_FULL e la putere plina. NU e cosmetica:
## fara ea conul ar trece PESTE asfaltul care il traverseaza. Efectul secundar e
## chiar cel dorit: intre doua diagonale de serpentina la ~45 m una de alta
## ramane un val de teren la jumatatea distantei — citirea de drum taiat in
## coasta muntelui.
const PEAK_ROAD_CLEAR: float = 6.0
const PEAK_ROAD_FULL: float = 32.0
## Netezimea racordului munte-teren, aceeasi familie cu SMOOTH_* (issue #97).
const SMOOTH_PEAK_K: float = 4.0

var _baked: PackedVector3Array
var _dists: PackedFloat32Array
var _loop_poly: PackedVector2Array
## Latimea de referinta a soselei — media, cand exista un profil pe sectoare.
##
## Ramane pentru raspunsurile care NU au un loc anume in vedere (vezi
## [method half_width]); tot ce stie UNDE se afla trece prin [member _widths].
var _half_width: float
## Jumatatea latimii la fiecare punct copt, sau goala cand pista are latime
## constanta.
##
## Goala inseamna „intreaba `_half_width`", nu „latime zero": pe pistele fara
## profil declarat nu se aloca nimic si nu se schimba niciun raspuns.
var _widths: PackedFloat32Array
var _total_len: float
## Curbura precalculata per index — se cere de multe ori, se calculeaza o data.
var _curvature: PackedFloat32Array
## Cat din relieful de dune (mare + detaliu) ramane: 1.0 = comportamentul vechi,
## bit-identic; 0.0 = camp departat PLAT la cota medie a soselei. Cheia de tema
## `dune_scale` (Carrara: o cariera nu sta intr-un camp de dune).
var dune_scale: float = 1.0
## Faza zgomotului de dune, ca terenul sa difere de la o pista la alta.
var _dune_phase: float = 0.0
## Campul de dune: FBM de simplex, instantiat O DATA — ground_y se apeleaza de
## zeci de mii de ori la generare si nu are voie sa construiasca obiecte.
var _noise: FastNoiseLite
## Cota medie a drumului — ancora campului DEPARTAT (vezi ground_y).
var _mean_y: float = 0.0
## Rapele declarate: (frac_start, frac_end, adancime, latura).
var _ravines: Array[Vector4] = []
## Indicii rapelor care sunt CORNISE (buza lipita de asfalt). Vezi
## RAVINE_CORNICE_INNER.
var _cornices: Array[int] = []
## Care rape sunt VIADUCTE: terenul coboara si SUB sosea, nu doar langa ea.
## Vezi _carve_ravines.
var _viaducts: Array[int] = []
## Care CORNISE sunt taiate VERTICAL (indici de rapa). Vezi RAVINE_SCARP_RIM:
## peretele cade drept, ca sa ramana liber culoarul pe care urca ceva de jos.
var _scarps: Array[int] = []
## PODEAUA unei rape, cota ABSOLUTA (indice de rapa -> y): sapatura nu coboara
## sub ea. O cornisa cu podea e o faleza cu un chei la picior — terasa uscata
## dintre faleza si apa (Chongqing, D: Hongya Dong sta pe ea). Fara podea,
## rapa se masoara de la cota drumului si, pe o coborare de 30 m, capatul de
## jos iesea sub apa: lac direct sub buza. Vezi _carve_ravines.
var _floors: Dictionary = {}
## PANTA podelei, in metri de cadere la fiecare 100 m dincolo de buza (indice de
## rapa -> metri). Zero = podea plata, comportamentul dinainte.
##
## O podea absoluta e o MASA: tine aceeasi cota de la buza pana la marginea
## rapei. Masurat din ochiul soferului pe cornisa Cappadociei, exact asta se
## vedea — o treapta mica dupa umar, apoi podea pana la orizont, si baloanele
## pareau ca plutesc peste un ses, nu ca urca dintr-o vale. Ochiul citeste
## adancimea din faptul ca terenul CONTINUA sa coboare, nu din cifra de la buza.
## Cu panta, fundul se duce mai jos cu cat e mai departe, deci silueta coboara
## monoton pana in ceata.
var _floor_slopes: Dictionary = {}
## LATIMEA unei rape, in metri de la buza (indice de rapa -> metri). Fara ea,
## saparea se intinde lateral la infinit: `lat` satureaza la RAVINE_RIM metri
## dincolo de buza si ramane 1 pana la marginea hartii, iar `_smin` nu poate
## decat sa coboare. Consecinta masurata pe cornisa Cappadociei (ProbeValley):
## fundul statea la 14 m pe 200 m de raza, o masa perfect plata, si CELE TREI
## noduri de mal opus n-aveau niciun efect — rapa le stergea. O faleza fara mal
## de dincolo citeste ca bordura de sant, fiindca ochiul n-are cu ce compara
## adancimea: un canion are DOI pereti.
##
## Cu latimea data, saparea se stinge dupa atatia metri si terenul de dincolo
## (varfuri, dune) redevine liber sa urce.
var _ravine_widths: Dictionary = {}
## Cat de adanc cade campul DEPARTAT sub media soselei. 0 = uscat (desert,
## padure); > 0 = fund de mare (insula). Vezi ground_y.
var _far_drop: float = 0.0
## Puncte de pe benzile SECUNDARE (scurtaturi). Terenul le urmeaza cota ca pe a
## soselei, iar decorul le ocoleste — altfel scurtatura ar pluti peste fundul de
## mare si i-ar rasari palmieri prin mijloc.
var _extra: PackedVector3Array = PackedVector3Array()
## Conturul lagunei din INTERIORUL buclei, in plan XZ. Gol = pista n-are laguna.
var _lagoon_poly: PackedVector2Array = PackedVector2Array()
## Cat de adanc sapa laguna sub media soselei. Vezi ground_y.
var _lagoon_depth: float = 0.0
## Canalele navigabile care TAIE soseaua. Rezolvate de Track — vezi
## [method Track._resolve_channels] pentru forma dictionarului.
var _channels: Array[Dictionary] = []
## Masivele declarate: (x, z, raza, cota varfului IN LUME). Terenul urmareste
## soseaua peste tot, deci interiorul unei bucle care URCA ramane o campie —
## muntele pe care pista pretinde ca se catara nu exista pana nu e declarat.
var _peaks: Array[Vector4] = []
## Masivele-INSULA: acelasi Vector4, dar ridicate DUPA rape, din terenul deja
## sapat — vezi [member TerrainPeak.island] si [method _lift_island_peaks].
## Se seteaza de Track dupa constructie (ca `shore_in`), nu prin constructor:
## lista e goala pe orice pista fara noduri cu flagul, si atunci `ground_y` nu
## se schimba cu nimic (verificat la bit pe Track16 si Track09, 21 sep 2026).
var late_peaks: Array[Vector4] = []
## DEBLEELE declarate: (frac_start, frac_end, cota ABSOLUTA a buzei, latura
## +-1). Vezi [method _lift_cuttings]. Se seteaza de Track dupa constructie,
## ca [member late_peaks]: goala pe orice pista fara ele, deci `ground_y` nu se
## schimba cu nimic acolo.
var cuttings: Array[Vector4] = []
## LIMBILE DE MAL: (indice de rapa, fractia centrului, semilungime pe sosea m,
## latime dincolo de marginea asfaltului m). Pe portiunea declarata rapa NU
## sapa deloc, deci terenul ramane la cota umarului, ca o peninsula de iarba in
## lac. Se racordeaza pe [constant CAPE_BLEND] si pe sosea, si lateral. Se
## seteaza de Track dupa constructie, ca [member cuttings]: goala pe orice pista
## fara ele, deci `ground_y` nu se schimba cu nimic acolo.
##
## De ce nu ajunge sa muti buza (`inner`) mai departe: chiar cu tinta egala cu
## terenul, `_smin` cu k = 3 coboara cota cu k/4 = 0,75 m. Pe Kyoto POI F asta
## punea malul de langa asfalt fix la cota iazului (-1,0), iar carul Gion
## Matsuri statea in odihna in apa. Limba scoate sapatura cu totul.
var ravine_capes: Array[Vector4] = []
## Racordul limbii de mal (m), pe sosea si lateral: o celula de grila (7,92 m),
## altfel marginea iese o treapta pe o singura coarda.
const CAPE_BLEND: float = 8.0
## ABRUPTURILE declarate ([TerrainBluff]): cate 15 numere pe abrupt, in ordinea
## din [method TerrainBluff.spec]. Se seteaza de Track dupa constructie, ca
## [member cuttings]: goala pe orice pista fara noduri, deci `ground_y` nu se
## schimba cu nimic acolo. Vezi [method _carve_bluffs].
var bluffs: PackedFloat32Array = PackedFloat32Array()
## PLATOURI DE BANC declarate ([code]custom_bench_patches[/code] pe pista): dreptunghiuri
## in plan, plate la o cota data, care INLOCUIESC campul din ele. Doua platouri
## alaturate cu cote diferite si margine DURA intre ele (soft = 0) fac o TREAPTA —
## fata verticala a unui gradon. Se seteaza de Track dupa constructie, ca
## [member bluffs]: lista goala pe orice pista fara ele, deci `ground_y` nu se
## schimba cu nimic acolo. Vezi [method _apply_benches].
##
## Fiecare element e un Dictionary: `x0`, `x1`, `z0`, `z1` (lume, z0 < z1), `lvl`
## (PackedVector2Array de (x, cota SOSELEI), liniar pe portiuni, fixat la capete) si
## `soft` (Vector4: cat se stinge in afara marginii vest / est / nord(-z) / sud(+z);
## 0 = margine dura).
var bench_patches: Array = []
## Rape cu racord STRANS (indici in `_ravines`, ca `_scarps`, dar fara sa schimbe buza):
## doar `SMOOTH_SCARP_K` in loc de `SMOOTH_RAVINE_K`. Motivul, masurat pe Carrara (C): `_smin`
## cu k = 3 coboara cota cu k / 4 = 0,75 m chiar si unde tinta = cota soselei (inaintea buzei),
## deci pe TOATA lungimea rapei marginea asfaltului cade 1,05 m (0,75 + GROUND_DROP) — un
## perete de 1 m pentru roata, in care masinile alunecate din cotul ud ramaneau blocate
## (ProbeRace: [blocaj] la 0.37-0.38, prezent si in versiunea de dinainte). Cu 0,4 abaterea e
## de 0,1 m. Lista goala pe orice pista fara ea: `ground_y` nu se schimba nicaieri altundeva.
var tight_ravines: Array[int] = []
const BLUFF_STRIDE := 15
## Pe cati metri, dincolo de `road_clear_m`, abruptul creste de la zero la plin.
const BLUFF_ROAD_FADE: float = 8.0
## Latimea rampei dintre doua terase (m): sub doua celule de grila, ca treapta
## sa iasa o singura coarda de mesh, adica un rand de case lipsa, nu o panta.
const BLUFF_RISER_M: float = 4.0
## Forma comuna a debleelor: (umar plat la cota drumului dincolo de asfalt,
## panta peretelui in m/m, cat de departe de asfalt tine ridicatura inainte sa
## se stinga in campul din jur). Vezi [method _lift_cuttings].
var cutting_shape: Vector3 = Vector3(5.5, 1.3, 40.0)
## Volumele SCOBITE declarate: (x, z, raza, podea), plus grosimea peretelui in
## lista paralela [member _hollow_walls] — Vector4 e deja plin.
## Vezi [TerrainHollow] si [method _carve_hollows].
var _hollows: Array[Vector4] = []
var _hollow_walls: PackedFloat32Array = PackedFloat32Array()


## PASAJE PE PILONI: intervalele de tur (fractii, ca la rape) in care soseaua
## e un tablier in aer, peste un alt tronson al ACELEIASI piste. Vezi
## [method ground_y] pentru ce se schimba — si de ce nu se poate altfel.
##
## Masca e pe indexul copt (1 = pe pasaj), coapta o data: `ground_y` se
## cheama pe fiecare nod al grilei de teren si pe fiecare punct de decor, deci
## un test pe intervale in bucla interioara ar fi costat mai mult decat masca.
var _over_mask: PackedByteArray = PackedByteArray()
## Cate puncte coapte NU sunt pe pasaj — daca e zero, masca se ignora, altfel
## media terenului n-ar mai avea din ce se face.
var _ground_points: int = 0

# --- grila de accelerare a lui ground_y ---
## SCANAREA DIN `ground_y`, PE CELULE (timpul de incarcare, oct 2026).
##
## `ground_y` parcurgea la fiecare apel toate punctele coapte (din 2 in 2), ca
## sa adune media ponderata a cotelor si sa gaseasca punctul cel mai apropiat.
## Se cheama de zeci de mii de ori la constructia unei piste (discuri de umbra
## sub decor, umeri, apa, teren, iarba), iar bucla era 70% din cost: masurat
## pe Fiordland, 124.506 apeluri numai din discurile de contact, 9,8 s din
## 14 s doar in scanare (tools/ProbeLoadTime.tscn).
##
## Grila nu schimba NICIUN raspuns. Asta e contractul, nu o aproximare:
##   - media: ponderea e nula dincolo de GROUND_ROAD_RADIUS, iar lista unei
##     celule de interogare tine TOATE punctele de sub raza (vezi
##     `_ground_query_candidates`). Candidatii se parcurg CRESCATOR dupa
##     index, deci suma de float-uri se face in aceeasi ordine ca in bucla
##     veche;
##   - punctul cel mai apropiat: daca e sub raza, e si cel global (tot ce a
##     ramas pe dinafara e mai departe de raza). Altfel nu exista nicio
##     pondere pe toata pista si se cauta pe inele (`_ground_nearest_far`).
## Verificat la bit fata de scanarea completa (`use_ground_grid = false`) pe
## toate pistele, cu tools/ProbeTrackHash.tscn.
static var use_ground_grid: bool = true
## Celulele de stocare ale punctelor coapte. Marimea lor nu schimba niciun
## raspuns, doar cat de multe galeti se citesc la construirea listelor.
const GROUND_GRID_CELL: float = 66.0
## Marja pentru rotunjirea de la marginea celulelor.
const GROUND_GRID_MARGIN: float = 0.5
var _gg_built: bool = false
## Celula -> indicii coapti (multipli de GROUND_STRIDE) din ea, crescator.
var _gg_buckets: Dictionary = {}
## Toti indicii vizitati de scanarea completa, in ordinea ei.
var _gg_all: PackedInt32Array = PackedInt32Array()


func _ground_grid_build() -> void:
	_gg_built = true
	_gg_all = PackedInt32Array()
	_gg_buckets = {}
	_gq_cache = {}
	_hq_cache = {}
	var n := _baked.size()
	var i := 0
	while i < n:
		_gg_all.append(i)
		var c := Vector2i(floori(_baked[i].x / GROUND_GRID_CELL),
			floori(_baked[i].z / GROUND_GRID_CELL))
		# Citire, append, scriere inapoi: un PackedInt32Array e valoare, iar
		# append pe ce intoarce `get` ar scrie intr-o copie.
		var arr: PackedInt32Array = _gg_buckets.get(c, PackedInt32Array())
		arr.append(i)
		_gg_buckets[c] = arr
		if i == 0:
			_gg_min = c
			_gg_max = c
		else:
			_gg_min = Vector2i(mini(_gg_min.x, c.x), mini(_gg_min.y, c.y))
			_gg_max = Vector2i(maxi(_gg_max.x, c.x), maxi(_gg_max.y, c.y))
		i += GROUND_STRIDE


## CELULA DE INTEROGARE (timpul de incarcare, oct 2026, al doilea pas).
##
## Grila de mai sus da, pe fiecare apel, toate punctele dintr-un bloc de 5 x 5
## celule de 66 m — un patrat de 330 m, desi ponderea e nula dincolo de 130 m.
## Pe Serengeti asta insemna 217 puncte parcurse pe apel; bucla era 7,1 s din
## cele ~11,5 s petrecute in `ground_y` la constructia pistei (masurat headless,
## 172 de mii de apeluri, dintre care 122.826 numai pentru iarba deasa).
##
## Aici lista se face pe o celula mica (16 m) si pastreaza doar punctele aflate
## la cel mult `GROUND_ROAD_RADIUS + GROUND_GRID_MARGIN` de DREPTUNGHIUL celulei,
## deci de orice punct din ea. Contractul ramane cel al grilei: aceiasi indici
## care au pondere, crescator, deci aceeasi suma la bit; iar cel mai apropiat
## punct e sigur cel global daca e sub GROUND_ROAD_RADIUS, fiindca tot ce a
## ramas pe dinafara e la peste 130,5 m. Punctele mascate de pasaje ies din
## lista de la constructie, nu din bucla.
const GROUND_QUERY_CELL: float = 16.0
var _gq_cache: Dictionary = {}
## Scobiturile care pot atinge celula, crescator — vezi `_carve_hollows`.
var _hq_cache: Dictionary = {}
## Cutia celulelor de 66 m ocupate: limita cautarii pe inele.
var _gg_min: Vector2i = Vector2i.ZERO
var _gg_max: Vector2i = Vector2i.ZERO


func _ground_query_candidates(qc: Vector2i, skip_over: bool) -> PackedInt32Array:
	var hit: Variant = _gq_cache.get(qc)
	if hit != null:
		return hit
	var x0 := float(qc.x) * GROUND_QUERY_CELL
	var z0 := float(qc.y) * GROUND_QUERY_CELL
	var x1 := x0 + GROUND_QUERY_CELL
	var z1 := z0 + GROUND_QUERY_CELL
	var reach := GROUND_ROAD_RADIUS + GROUND_GRID_MARGIN
	var reach_sq := reach * reach
	var out := PackedInt32Array()
	for bz in range(floori((z0 - reach) / GROUND_GRID_CELL),
			floori((z1 + reach) / GROUND_GRID_CELL) + 1):
		for bx in range(floori((x0 - reach) / GROUND_GRID_CELL),
				floori((x1 + reach) / GROUND_GRID_CELL) + 1):
			var b: Variant = _gg_buckets.get(Vector2i(bx, bz))
			if b == null:
				continue
			for i: int in b:
				if skip_over and _over_mask[i] == 1:
					continue
				var p := _baked[i]
				var ex := maxf(maxf(x0 - p.x, p.x - x1), 0.0)
				var ez := maxf(maxf(z0 - p.z, p.z - z1), 0.0)
				if ex * ex + ez * ez < reach_sq:
					out.append(i)
	out.sort()
	_gq_cache[qc] = out
	return out


## Construieste dinainte listele lenese ale celulelor in care cad punctele.
## Dupa asta `ground_y` nu mai scrie nimic in sampler pentru punctele astea,
## deci se poate chema de pe mai multe fire (vezi TrackGrass._Deferred).
## Celula se calculeaza cu exact aceeasi expresie ca in `ground_y`.
func warm_ground_cells(points: Array[Vector3]) -> void:
	if not _gg_built:
		_ground_grid_build()
	if not use_ground_grid:
		return
	var skip_over := _ground_points > 0 and _ground_points < _baked.size()
	for p in points:
		var wx: float = p.x
		var wz: float = p.z
		var qc := Vector2i(floori(wx / GROUND_QUERY_CELL),
			floori(wz / GROUND_QUERY_CELL))
		_ground_query_candidates(qc, skip_over)
		if not _hollows.is_empty():
			_hollows_near(qc)


## Cel mai apropiat punct copt, pentru interogarile DEPARTE de sosea (niciun
## punct sub GROUND_ROAD_RADIUS, deci nicio pondere: conteaza doar el).
##
## Inainte, cazul asta refacea scanarea completa a pistei. Aici se cauta pe
## inele de celule de 66 m in jurul punctului si se opreste cand cel mai bun
## gasit e strict mai aproape decat marginea blocului cercetat — orice punct
## de dincolo e mai departe. La egalitate castiga indicele mai mic, exact ca
## bucla crescatoare cu `<` strict a scanarii complete.
func _ground_nearest_far(wx: float, wz: float, skip_over: bool) -> int:
	var cx := floori(wx / GROUND_GRID_CELL)
	var cz := floori(wz / GROUND_GRID_CELL)
	var kmax := maxi(maxi(cx - _gg_min.x, _gg_max.x - cx),
		maxi(cz - _gg_min.y, _gg_max.y - cz))
	var best_sq := INF
	var best_i := -1
	var k := 0
	while true:
		for dz in range(-k, k + 1):
			var step := 1 if (dz == -k or dz == k) else maxi(2 * k, 1)
			var dx := -k
			while dx <= k:
				var b: Variant = _gg_buckets.get(Vector2i(cx + dx, cz + dz))
				if b != null:
					for i: int in b:
						if skip_over and _over_mask[i] == 1:
							continue
						var p := _baked[i]
						var ex := p.x - wx
						var ez := p.z - wz
						var d_sq := ex * ex + ez * ez
						if d_sq < best_sq or (d_sq == best_sq and i < best_i):
							best_sq = d_sq
							best_i = i
				dx += step
		if k >= kmax:
			return best_i
		if best_i >= 0:
			var edge := minf(
				minf(wx - float(cx - k) * GROUND_GRID_CELL,
					float(cx + k + 1) * GROUND_GRID_CELL - wx),
				minf(wz - float(cz - k) * GROUND_GRID_CELL,
					float(cz + k + 1) * GROUND_GRID_CELL - wz)) - GROUND_GRID_MARGIN
			if edge > 0.0 and best_sq < edge * edge:
				return best_i
		k += 1
	return best_i


func _bake_overpass_mask(overpasses: Array[Vector2]) -> void:
	var n := _baked.size()
	_over_mask = PackedByteArray()
	_over_mask.resize(n)
	_over_mask.fill(0)
	_ground_points = n
	if overpasses.is_empty() or _total_len <= 0.0:
		return
	for i in n:
		var f := _dists[i] / _total_len
		for r in overpasses:
			var inside := (f >= r.x and f <= r.y) if r.x <= r.y \
				else (f >= r.x or f <= r.y)
			if inside:
				_over_mask[i] = 1
				_ground_points -= 1
				break


## E indexul copt pe un pasaj pe piloni? Consumat de Track pentru fusta
## tablierului, parapet si umeri — aceeasi masca, o singura definitie.
func on_overpass(i: int) -> bool:
	return not _over_mask.is_empty() and _over_mask[i] == 1


func _init(baked: PackedVector3Array, dists: PackedFloat32Array,
		control_points: Array[Vector3], half_width: float,
		dune_phase: float = 0.0, ravines: Array[Vector4] = [],
		far_drop: float = 0.0,
		extra_corridors: PackedVector3Array = PackedVector3Array(),
		lagoon_poly: PackedVector2Array = PackedVector2Array(),
		lagoon_depth: float = 0.0,
		channels: Array[Dictionary] = [],
		peaks: Array[Vector4] = [],
		cornices: Array[int] = [],
		widths: PackedFloat32Array = PackedFloat32Array(),
		carve_corridors: PackedVector3Array = PackedVector3Array(),
		viaducts: Array[int] = [],
		overpasses: Array[Vector2] = [],
		floors: Array[Vector2] = [],
		hollows: Array[Vector4] = [],
		hollow_walls: PackedFloat32Array = PackedFloat32Array(),
		scarps: Array[int] = [],
		ravine_widths: Array[Vector2] = [],
		floor_slopes: Array[Vector2] = []) -> void:
	_baked = baked
	for fl in floors:
		_floors[int(fl.x)] = fl.y
	for rw in ravine_widths:
		_ravine_widths[int(rw.x)] = rw.y
	for fs in floor_slopes:
		_floor_slopes[int(fs.x)] = fs.y
	_dists = dists
	_half_width = half_width
	_widths = widths
	_dune_phase = dune_phase
	_ravines = ravines
	_far_drop = far_drop
	_extra = extra_corridors
	_carve = carve_corridors
	_lagoon_poly = lagoon_poly
	_lagoon_depth = lagoon_depth
	_channels = channels
	_peaks = peaks
	_hollows = hollows
	_hollow_walls = hollow_walls
	_cornices = cornices
	_viaducts = viaducts
	_scarps = scarps
	_total_len = dists[baked.size()] if dists.size() > baked.size() else 0.0
	_bake_overpass_mask(overpasses)
	_loop_poly = PackedVector2Array()
	for p in control_points:
		_loop_poly.append(Vector2(p.x, p.z))
	var sum_y := 0.0
	for p in baked:
		sum_y += p.y
	_mean_y = sum_y / float(maxi(baked.size(), 1))
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	# Octava de baza ~200 m (dealuri), inca doua pana la ~50 m (ondulatii).
	# Sub 50 m nu coboram: grila de teren e la 7.9 m si ar aparea aliasing.
	_noise.frequency = 0.005
	_noise.fractal_octaves = 3
	# Seed derivat din faza veche: pistele raman diferite intre ele, iar 0
	# ramane 0 (Dunele isi pastreaza samanta implicita).
	_noise.seed = int(roundf(dune_phase * 1000.0))
	_bake_curvature()


## Numarul de puncte coapte — util consumatorilor care itereaza direct.
func point_count() -> int:
	return _baked.size()


## Distanta (m, in 3D) de la `p` la cel mai apropiat punct copt al soselei, cu
## cautarea pe grila din `_ground_nearest_far` (cel mai apropiat in plan, apoi
## distanta reala, cu tot cu diferenta de cota). Nascuta pentru stolurile de
## arbori punctati (FlockProp, Machu Picchu dec 2026): ce sta departe de sosea
## (fundul vaii, 20-70 m sub drum) poarta masa de departe, nu cardurile.
func road_distance(p: Vector3) -> float:
	if not _gg_built:
		_ground_grid_build()
	var i := _ground_nearest_far(p.x, p.z, false) if use_ground_grid else -1
	if i < 0:
		var best := INF
		for k in _baked.size():
			var d := Vector2(_baked[k].x - p.x, _baked[k].z - p.z).length_squared()
			if d < best:
				best = d
				i = k
	return p.distance_to(_baked[i]) if i >= 0 else INF


## Lungimea totala a turului, in metri.
func total_length() -> float:
	return _total_len


## Jumatatea de latime a soselei — offseturile se dau fata de MARGINE, dar
## unii consumatori au nevoie si de distanta pana la axa.
##
## Cand pista are latime variabila, asta e MEDIA. Cine stie langa ce bucata de
## drum se afla trebuie sa cheme [method half_width_at], nu functia asta:
## raspunsul de aici e bun pentru bugete si praguri globale, nu pentru asezat
## ceva pe marginea drumului.
func half_width() -> float:
	return _half_width


## Jumatatea de latime la un index din punctele coapte.
##
## Pe o pista fara profil declarat, [member _widths] e goala si raspunsul e
## acelasi peste tot — deci nicio pista existenta nu se schimba.
func half_width_at(i: int) -> float:
	var n := _widths.size()
	if n == 0:
		return _half_width
	return _widths[((i % n) + n) % n]


## Cota terenului la o pozitie din lume. SURSA UNICA pentru tot ce se aseaza pe sol.
##
## Inainte, terenul era aplatizat la o cota CONSTANTA IN LUME (-0.3) in timp ce
## tot restul se aseza la cota drumului. Pe Dunele, unde 71% din traseu e peste
## 3 m si varful e la 19 m, asta insemna ca benzinaria, turnul si moara pluteau
## in aer — iar sub asfalt erau 16 m de gol la creasta, ascunsi doar partial de
## fusta de 3 m. Nu plutea decorul, plutea lumea.
##
## Acum terenul URMAREste drumul: exact la cota lui in primii 45 m, apoi se
## pierde in dune peste urmatorii 70.
##
## Ponderare cu SUPORT COMPACT, nu Shepard clasic:
##   - (1 - d/R)^4 taie orice munca peste 130 m;
##   - 1/(d^2 + soft^2) face ca ramura CEA MAI APROPIATA sa domine in loc sa fie
##     mediata cu una departata.
## Conteaza pe pistele care se auto-intersecteaza: pe Dunele, punctul (-82,11,-92)
## are la ~31 m lateral ramura de intoarcere, cu 8.6 m mai jos. Cu ponderile astea
## ramura departata trage in jos ~0.5 m (sub umar, invizibil); cu "cel mai apropiat
## punct" simplu ar fi iesit o muchie de cutit de 8.6 m.
func ground_y(wx: float, wz: float) -> float:
	var num := 0.0
	var den := 0.0
	var near_sq := INF
	var near_i := 0
	var r_sq := GROUND_ROAD_RADIUS * GROUND_ROAD_RADIUS
	var soft_sq := GROUND_WEIGHT_SOFT * GROUND_WEIGHT_SOFT
	var n := _baked.size()
	if n == 0:
		return -GROUND_DROP
	# PASAJELE nu trag terenul. Media de mai jos e in XZ: la o incrucisare
	# suprapusa (etaj jos la 5 m, tablier la 20 m) terenul s-ar aseza la MEDIA
	# lor — ingropa etajul de jos si lasa tablierul in aer pe nimic. Punctele
	# de pe pasaj ies si din media, si din cautarea celui mai apropiat punct
	# (altfel lacatul local ar ridica terenul la cota tablierului chiar sub el).
	# Terenul urmeaza deci doar ce sta pe pamant; tablierul isi aduce fusta si
	# pilonii lui. Vezi docs/track_briefs/chongqing.md §7.1.
	var skip_over := _ground_points > 0 and _ground_points < n
	# Intai doar punctele care pot avea pondere (vezi `_ground_query_candidates`):
	# aceiasi indici care conteaza, in aceeasi ordine, deci aceeasi suma la bit.
	if not _gg_built:
		_ground_grid_build()
	if use_ground_grid:
		# Celula mica: doar punctele care pot avea pondere (vezi
		# `_ground_query_candidates`). Daca niciunul nu e sub raza, nu exista
		# pondere nicaieri pe pista si conteaza doar cel mai apropiat punct.
		var cand := _ground_query_candidates(Vector2i(
			floori(wx / GROUND_QUERY_CELL), floori(wz / GROUND_QUERY_CELL)),
			skip_over)
		for i in cand:
			var p := _baked[i]
			var dx := p.x - wx
			var dz := p.z - wz
			var d_sq := dx * dx + dz * dz
			if d_sq < near_sq:
				near_sq = d_sq
				near_i = i
			if d_sq < r_sq:
				var u := 1.0 - sqrt(d_sq) / GROUND_ROAD_RADIUS
				var w := (u * u) * (u * u) / (d_sq + soft_sq)
				num += w * p.y
				den += w
		if not (near_sq < r_sq):
			near_i = _ground_nearest_far(wx, wz, skip_over)
			var pn := _baked[near_i]
			var ndx := pn.x - wx
			var ndz := pn.z - wz
			near_sq = ndx * ndx + ndz * ndz
	else:
		# Referinta: scanarea completa, cum era inainte de orice grila.
		for i in _gg_all:
			if skip_over and _over_mask[i] == 1:
				continue
			var p := _baked[i]
			var dx := p.x - wx
			var dz := p.z - wz
			var d_sq := dx * dx + dz * dz
			if d_sq < near_sq:
				near_sq = d_sq
				near_i = i
			if d_sq < r_sq:
				var u := 1.0 - sqrt(d_sq) / GROUND_ROAD_RADIUS
				var w := (u * u) * (u * u) / (d_sq + soft_sq)
				num += w * p.y
				den += w
	var road_level := (num / den) if den > 0.0 else _mean_y
	var dist := sqrt(near_sq)
	# Langa asfalt, cota LOCALA a drumului bate media (vezi GROUND_LOCK_LEN).
	# Distanta e cea perpendiculara pe axa, nu cea pana la punctul copt: pasul de
	# esantionare e ~6 m, deci pe mijlocul drumului "cel mai apropiat punct" poate
	# fi la 3 m si lacatul s-ar slabi chiar acolo unde trebuie sa fie ferm.
	var local := _local_road(wx, wz, near_i)
	var lock := 1.0 - smoothstep(0.0, GROUND_LOCK_LEN,
		maxf(local.x - half_width_at(near_i), 0.0))
	if lock > 0.0:
		road_level = lerpf(road_level, local.y, lock)
	var t := clampf((dist - GROUND_FLAT_RADIUS) / GROUND_BLEND_LEN, 0.0, 1.0)
	# Campul departat se ancoreaza la media cotelor drumului, NU la zero: altfel
	# toata pista ar sta pe un platou cu o faleza de 19 m la 115 m distanta. Cu
	# media, desertul ondulează IMPREUNA cu traseul — creasta citeste ca mesa,
	# portiunile joase ca vai.
	# Clamp NETED la podeaua vailor: cel dur lasa lacuri perfect plate cu
	# margine de rigla acolo unde dunele coboara sub -1 m (issue #97).
	var far_level := _mean_y + _smax(_dunes(wx, wz), -1.0, SMOOTH_FLOOR_K)
	# INTERIORUL buclei ramane uscat, oricat de departe de sosea ar fi.
	#
	# Fara conditia asta, o insula iesea ca o panglica de nisip lata de 230 m
	# care urmareste drumul, cu mare in mijlocul circuitului — la propriu, un
	# atol. Se vede imediat dintr-o captura de sus si deloc din masina, motiv
	# pentru care merita spus: singurul lucru care o prinde e sa te uiti.
	#
	# Poligonul e cel al punctelor de control, deja folosit de _build_walls ca sa
	# decida ce margine e exterioara. O singura definitie pentru "inauntru".
	if _far_drop > 0.0:
		# Insula: dincolo de coridorul pistei, terenul devine FUND DE MARE.
		#
		# Fara asta o pista de insula e imposibila, si nu dintr-un motiv estetic:
		# campul departat se ancoreaza la media cotelor soselei, deci nu coboara
		# niciodata sub ea. Un plan de apa peste el e ori complet ingropat (cota
		# mica), ori inunda si soseaua (cota mare) — nu exista pozitie din care
		# sa iasa o insula.
		#
		# Trecerea uscat -> fund de mare a fost booleana (is_point_in_polygon):
		# 26 m de treapta verticala, instant, de-a lungul COARDELOR dintre
		# punctele de control — un prag poligonal drept prin nisip, vizibil in
		# orice captura de sus (issue #98). Acum e o plaja: distanta semnata
		# fata de poligon, netezita pe o banda asimetrica — SHORE_BAND_IN spre
		# uscat (interiorul ramane uscat, anti-atol), SHORE_BAND_OUT spre larg.
		#
		# Relieful de fund pastreaza doar un sfert din amplitudinea dunelor. Nu e
		# cosmetica: adancimea trebuie sa treaca DECIS de pragul dincolo de care
		# apa nu-si mai schimba culoarea (Track.SEA_NEAR_DEPTH). Cu dune la
		# amplitudine plina, adancimea oscila peste si sub prag, iar grila fina de
		# tarm se emitea pe toata suprafata marii — masurat: 12 800 de triunghiuri
		# in loc de ~2 000.
		var shore := _shore_mix(wx, wz)
		if shore > 0.0:
			var seabed := _mean_y - _far_drop \
				+ _smax(_dunes(wx, wz), -1.0, SMOOTH_FLOOR_K) * 0.25
			far_level = lerpf(far_level, seabed, shore)
	var y := lerpf(road_level, far_level, t * t)
	# Detaliul foloseste ACEEASI masca de coridor ca amestecul mare: zero pe
	# banda plata a soselei, plin dincolo de blend. Inainte de _lift_branches,
	# ca bancurile scurtaturilor sa ramana netede.
	y += _detail_dunes(wx, wz) * (t * t)
	# Masivele INAINTE de benzi si de taieturi: poteca unei scurtaturi isi
	# re-aseaza terenul peste flancul muntelui, iar rapele taie si prin el.
	y = _lift_peaks(y, wx, wz, dist, near_i)
	y = _lift_branches(y, wx, wz, road_level, dist, near_i)
	y = _carve_branches(y, wx, wz, dist, near_i)
	y = _carve_lagoon(y, dist, wx, wz, near_i)
	y = _carve_ravines(y, road_level, dist, near_i, wx, wz) - GROUND_DROP
	# Platourile de banc DUPA rape si INAINTEA debleelor: inlocuiesc campul din
	# dreptunghiurile lor (vezi _apply_benches). Lista goala = `y` neatins.
	if not bench_patches.is_empty():
		y = _apply_benches(y, wx, wz)
	# Debleele DUPA rape: ridica doar latura opusa golului (o rapa declarata pe
	# aceeasi latura ar fi umpluta la loc), si inaintea plafonului de scobitura.
	y = _lift_cuttings(y, local, near_i, wx, wz)
	# Insulele DUPA rape: un varf care trebuie sa iasa din mare nu poate sta
	# inaintea sapaturii care face marea. Lista e goala pe pistele fara ele.
	y = _lift_island_peaks(y, wx, wz, dist, near_i)
	y = _carve_channel(y, wx, wz, local.x, local.y, half_width_at(near_i))
	# ULTIMA, si un PLAFON, nu inca un camp: scobitura trebuie sa bata tot ce
	# ridica teren (media soselei, lacatul local, masivele, benzile), altfel un
	# singur drum care trece pe deasupra golului il umple la loc. Vezi
	# _carve_hollows — pe pistele fara scobituri declarate nu se schimba nimic.
	y = _carve_hollows(y, wx, wz)
	# Abrupturile: tot un PLAFON, dupa scobituri — dar CU banda de protectie a
	# asfaltului (vezi TerrainBluff). Lista goala pe orice pista fara ele.
	return _carve_bluffs(y, wx, wz, dist, near_i)


## Distanta perpendiculara pana la axa soselei si cota drumului acolo, ca
## Vector2(distanta, y).
##
## Se uita la SEGMENTELE din jurul punctului copt cel mai apropiat, nu la punctul
## in sine: cu pasul de esantionare (~6 m) si cota lui, terenul de langa drum ar
## iesi in trepte de latimea unui segment — pe o panta de 12% asta inseamna
## praguri de 0.7 m exact acolo unde vrem racord.
func _local_road(wx: float, wz: float, near_i: int) -> Vector2:
	var n := _baked.size()
	var p := Vector2(wx, wz)
	var best_d := INF
	var best_y := _baked[near_i].y
	# Cele doua segmente care ating punctul: [near-stride, near] si [near, near+stride].
	# near_i vine din bucla cu pasul GROUND_STRIDE, deci e mereu un capat de segment.
	for k: int in [-GROUND_STRIDE, 0]:
		var i0 := ((near_i + k) % n + n) % n
		var i1 := (i0 + GROUND_STRIDE) % n
		var a := _baked[i0]
		var b := _baked[i1]
		var a2 := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - a2
		var len_sq := ab.length_squared()
		var t := 0.0 if len_sq <= 0.0 else clampf((p - a2).dot(ab) / len_sq, 0.0, 1.0)
		var d := p.distance_to(a2 + ab * t)
		if d < best_d:
			best_d = d
			best_y = lerpf(a.y, b.y, t)
	return Vector2(best_d, best_y)


## Ridica terenul spre masivele declarate — vezi [member _peaks].
##
## Fiecare masiv e un dom: cota varfului inmultita cu un profil neted care
## moare la raza declarata. Se combina cu terenul existent prin max NETED
## (aceeasi lectie #97 ca la podeaua vailor: min/max dur = muchie de rigla),
## apoi TOT rezultatul e mascat de banda de protectie a asfaltului, ca muntele
## sa nu treaca peste drumul care il traverseaza. Peste profil se adauga
## acelasi zgomot de dune ca in campul departat, altfel flancul iese un con
## de strung.
func _lift_peaks(y: float, wx: float, wz: float, dist: float,
		near_i: int) -> float:
	if _peaks.is_empty():
		return y
	var mask := smoothstep(PEAK_ROAD_CLEAR, PEAK_ROAD_FULL,
		dist - half_width_at(near_i))
	if mask <= 0.0:
		return y
	var peak := -INF
	for v in _peaks:
		var d := Vector2(wx - v.x, wz - v.y).length()
		if d >= v.z:
			continue
		var f := 1.0 - smoothstep(0.0, 1.0, d / v.z)
		peak = maxf(peak, v.w * f)
	if peak == -INF:
		return y
	peak += _dunes(wx, wz) * 0.5
	return lerpf(y, _smax(y, peak, SMOOTH_PEAK_K), mask)


## Ridica masivele-INSULA ([member late_peaks]) din terenul DEJA sapat.
##
## Diferenta fata de [method _lift_peaks] nu e doar momentul (dupa rape), ci
## si compunerea: acolo e `_smax(y, cota * profil)`, care merge cand terenul
## din jur e la cota medie a soselei — profilul moare la 0 sub teren si nu se
## vede. Pe fundul unei rape la -30 m, acelasi `_smax(-30, 0)` ar da 0 pe TOT
## discul razei: o clatita la nivelul marii cu un dom pe ea, nu o insula.
## Aici domul e un BLEND: la centru cota declarata, la raza terenul existent,
## profilul acelasi smoothstep — deci linia apei se taie unde profilul
## atinge adancimea locala (la -30 m si cota 70: la ~0,66 din raza), iar sub
## apa flancul continua pana la fund, ca un munte adevarat. Banda de
## protectie a asfaltului ramane (o insula la 85 m de drum n-o simte).
func _lift_island_peaks(y: float, wx: float, wz: float, dist: float,
		near_i: int) -> float:
	if late_peaks.is_empty():
		return y
	var mask := smoothstep(PEAK_ROAD_CLEAR, PEAK_ROAD_FULL,
		dist - half_width_at(near_i))
	if mask <= 0.0:
		return y
	var out := y
	for v in late_peaks:
		var d := Vector2(wx - v.x, wz - v.y).length()
		if d >= v.z:
			continue
		var f := 1.0 - smoothstep(0.0, 1.0, d / v.z)
		var top := v.w + _dunes(wx, wz) * 0.5
		out = maxf(out, lerpf(y, maxf(y, top), f))
	return lerpf(y, out, mask)


## Scobeste volumele declarate — vezi [TerrainHollow].
##
## Oglinda lui [method _lift_peaks], dar cu doua diferente care nu sunt de
## simetrie:
##
## 1. E un PLAFON, nu un camp amestecat. Un masiv se compune cu terenul prin
##    `_smax` fiindca amandoua sunt oferte de inaltime; o scobitura e o
##    interdictie: [b]aici nu are voie sa fie piatra peste cota asta[/b]. Cu un
##    lerp, orice camp destul de puternic (lacatul local al unui drum de
##    deasupra — vezi GROUND_LOCK_LEN) ar fi umplut golul inapoi.
##
## 2. NU are banda de protectie a asfaltului. La masive banda exista ca muntele
##    sa nu treaca peste drumul care il traverseaza; aici ar fi exact pe dos —
##    drumul care traverseaza golul (kickerul de iesire de pe Cappadocia,
##    frac 0.96+) e chiar cel care il umplea. Protectia soselei o face podeaua:
##    scobitura nu coboara NICIODATA sub `floor`, iar podeaua se pune sub cota
##    celei mai joase bucati de drum dinauntru.
##
## `minf`, nu `_smin`: tinta e o suprafata deja C1 in plan (smoothstep pe perete)
## si constanta pe verticala, deci nu apare cuta pe care o rezolva _smin — iar un
## _smin ar fi coborat podeaua cu k/4 uniform, adica ar fi sapat sub drum.
## Coboara terenul sub profilul abrupturilor declarate — vezi [TerrainBluff].
##
## Pe directia de cadere `s` (de la buza): taluz liniar pe `run`, apoi terase
## plane legate de rampe de [constant BLUFF_RISER_M], ultima tinuta pana la
## `length`. Se compune ca la [method _carve_hollows] (plafonul interpolat intre
## teren si profil, apoi `minf`), deci nu ridica nimic. Diferenta: banda de
## protectie a asfaltului, pentru ca abruptul sta langa un drum pe care nu-l
## traverseaza — sub `road_clear` de la margine e stins complet.
func _carve_bluffs(y: float, wx: float, wz: float, dist: float,
		near_i: int) -> float:
	if bluffs.is_empty():
		return y
	var edge := dist - half_width_at(near_i)
	var k := 0
	while k + BLUFF_STRIDE <= bluffs.size():
		var rx := wx - bluffs[k]
		var rz := wz - bluffs[k + 1]
		var dx := bluffs[k + 2]
		var dz := bluffs[k + 3]
		var s := rx * dx + rz * dz
		var lat := absf(rz * dx - rx * dz)
		var half_w := bluffs[k + 5]
		var side_fade := bluffs[k + 6]
		var length := bluffs[k + 12]
		var end_fade := bluffs[k + 13]
		var clear := bluffs[k + 14]
		if s > 0.0 and s < length + end_fade and lat < half_w + side_fade:
			var mix := (1.0 - smoothstep(half_w, half_w + side_fade, lat)) 				* (1.0 - smoothstep(length, length + end_fade, s)) 				* smoothstep(clear, clear + BLUFF_ROAD_FADE, edge)
			if mix > 0.0:
				var crest := bluffs[k + 4]
				var run := bluffs[k + 7]
				var foot := crest - bluffs[k + 8]
				var c := foot
				if s < run:
					c = lerpf(crest, foot, s / run)
				else:
					var tread := maxf(bluffs[k + 9], 1.0)
					var rise := bluffs[k + 10]
					var last := bluffs[k + 11] - 1.0
					var u := (s - run) / tread
					var step := floorf(u)
					if step >= last:
						c = foot - rise * last
					else:
						var riser := minf(BLUFF_RISER_M, tread * 0.5) / tread
						var ramp := clampf((u - step - (1.0 - riser)) / riser, 0.0, 1.0)
						c = foot - rise * (step + ramp)
				y = minf(y, lerpf(y, c, mix))
		k += BLUFF_STRIDE
	return y


## Cota SOSELEI data de profilul liniar pe portiuni `pts` (Vector2(x, cota)) la x.
static func _pw_level(pts: PackedVector2Array, x: float) -> float:
	var n := pts.size()
	if n == 0:
		return 0.0
	if x <= pts[0].x:
		return pts[0].y
	if x >= pts[n - 1].x:
		return pts[n - 1].y
	for i in range(1, n):
		if x <= pts[i].x:
			var a := pts[i - 1]
			var b := pts[i]
			return lerpf(a.y, b.y, (x - a.x) / maxf(b.x - a.x, 1e-6))
	return pts[n - 1].y


## Aplica platourile de banc ([member bench_patches]) peste camp.
##
## De ce exista, cu masuratoarea in fata (Carrara, pasul 4). Terenul trece prin
## [method ground_y] si ajunge pe o grila de 7.92 m; un gradon de marmura e o FATA
## de 6-9 m, deci grila o intinde pe o celula intreaga (~50 grade). Fata o taie
## abia randurile FINE ale terenului ([code]Track._build_terrain[/code] subimparte
## randul/coloana care contine o margine dura), dar ele au nevoie ca CAMPUL sa
## aiba treapta chiar acolo — iar campul urmareste soseaua, deci intre doua drumuri
## vecine face o panta, nu doua platouri. Platoul spune explicit: aici cota e
## asta, pana la marginea asta.
##
## E un INLOCUITOR, nu un plafon (`lerp`, nu `minf`): bancul de sus ridica si cel
## de jos coboara. Nu are banda de protectie a asfaltului, fiindca platoul se
## declara doar acolo unde cota lui = cota soselei de langa el (generatorul o
## citeste din traseu), deci langa drum inlocuieste cu aceeasi valoare.
func _apply_benches(y: float, wx: float, wz: float) -> float:
	for p: Dictionary in bench_patches:
		var soft: Vector4 = p["soft"]
		var x0: float = p["x0"]
		var x1: float = p["x1"]
		var z0: float = p["z0"]
		var z1: float = p["z1"]
		if wx < x0 - soft.x or wx > x1 + soft.y or wz < z0 - soft.z or wz > z1 + soft.w:
			continue
		var m := 1.0
		if wx < x0:
			m *= smoothstep(x0 - soft.x, x0, wx)
		elif wx > x1:
			m *= 1.0 - smoothstep(x1, x1 + soft.y, wx)
		if wz < z0:
			m *= smoothstep(z0 - soft.z, z0, wz)
		elif wz > z1:
			m *= 1.0 - smoothstep(z1, z1 + soft.w, wz)
		if m <= 0.0:
			continue
		y = lerpf(y, _pw_level(p["lvl"], wx) - GROUND_DROP, m)
	return y


## Marginile DURE ale platourilor, in coordonate de lume: `z` = valori pe care
## cade o treapta orientata E-V (muchie nord/sud cu soft 0), `x` = idem N-S.
## Track subimparte randurile / coloanele grilei care le contin.
func bench_hard_edges() -> Dictionary:
	var zs := PackedFloat32Array()
	var xs := PackedFloat32Array()
	for p: Dictionary in bench_patches:
		var soft: Vector4 = p["soft"]
		if soft.z <= 0.0:
			zs.append(float(p["z0"]))
		if soft.w <= 0.0:
			zs.append(float(p["z1"]))
		if soft.x <= 0.0:
			xs.append(float(p["x0"]))
		if soft.y <= 0.0:
			xs.append(float(p["x1"]))
	return {"z": zs, "x": xs}


func _carve_hollows(y: float, wx: float, wz: float) -> float:
	if _hollows.is_empty():
		return y
	# Doar scobiturile care pot atinge celula: celelalte ar fi iesit oricum pe
	# `d >= outer`, iar ordinea ramane crescatoare (plafonul depinde de `y`-ul
	# curent, deci ordinea conteaza). Serengeti are 66 — erau 1,8 s pe pista.
	var near: PackedInt32Array
	if use_ground_grid:
		near = _hollows_near(Vector2i(floori(wx / GROUND_QUERY_CELL),
			floori(wz / GROUND_QUERY_CELL)))
	else:
		near = PackedInt32Array(range(_hollows.size()))
	for hi in near:
		var h: Vector4 = _hollows[hi]
		var wall := _hollow_walls[hi] if hi < _hollow_walls.size() else 0.0
		var d := Vector2(wx - h.x, wz - h.y).length()
		var outer := h.z + wall
		if d >= outer:
			continue
		# 1 in ax, 0 dincolo de perete. Peretele isi pastreaza grosimea: pana la
		# raza nominala golul e plin, si abia dupa incepe sa se inchida.
		var mix := 1.0 - smoothstep(h.z, outer, d)
		if mix <= 0.0:
			continue
		# Plafonul urca de la podea (in ax) la infinit (in perete): la mix=1
		# terenul nu poate depasi podeaua, la mix->0 nu e limitat deloc.
		# Interpolarea e pe PLAFON, nu pe rezultat, ca peretele sa iasa o palnie
		# neteda in loc de o treapta la raza.
		var ceiling := lerpf(y, h.w, mix)
		y = minf(y, ceiling)
	return y


## Indicii scobiturilor al caror disc exterior (raza + perete) poate atinge
## celula de interogare, crescator. Vezi `_carve_hollows`.
func _hollows_near(qc: Vector2i) -> PackedInt32Array:
	var hit: Variant = _hq_cache.get(qc)
	if hit != null:
		return hit
	var x0 := float(qc.x) * GROUND_QUERY_CELL
	var z0 := float(qc.y) * GROUND_QUERY_CELL
	var x1 := x0 + GROUND_QUERY_CELL
	var z1 := z0 + GROUND_QUERY_CELL
	var out := PackedInt32Array()
	for hi in _hollows.size():
		var h: Vector4 = _hollows[hi]
		var wall := _hollow_walls[hi] if hi < _hollow_walls.size() else 0.0
		var reach := h.z + wall + GROUND_GRID_MARGIN
		var ex := maxf(maxf(x0 - h.x, h.x - x1), 0.0)
		var ez := maxf(maxf(z0 - h.y, h.y - z1), 0.0)
		if ex * ex + ez * ez < reach * reach:
			out.append(hi)
	_hq_cache[qc] = out
	return out


## Pe cata fractie de tur se stinge un debleu la capete.
##
## Mai scurt decat la rape (RAVINE_FADE_FRAC, ~40 m pe 2 km): debleul se
## termina de obicei acolo unde drumul a ajuns deja la cota buzei, deci nu mai
## are ce ridica, si o stingere lunga ar lasa pe ultimii 40 m un taluz moale
## exact sub peretele care trebuie sa citeasca drept.
const CUT_FADE_FRAC: float = 0.01
## Pe cati metri, dincolo de `cutting_shape.z`, ridicatura se stinge in camp.
const CUT_FADE_M: float = 16.0


## DEBLEUL: soseaua taiata IN teren, cu peretele urcand pe o latura pana la o
## buza la cota absoluta. Perechea pe PLUS a rapei-cornisa: rapa coboara
## terenul de langa asfalt, debleul il ridica.
##
## De ce exista (Jodhpur, fantana in trepte, brief §2 randul C): rampele
## coboara 9 m spre fundul unei gropi, iar peretele gropii trebuie sa urce
## CHIAR langa rampa, pe latura dinspre exterior, pana la cota orasului.
## Terenul URMAREste soseaua (lacatul local, GROUND_LOCK_LEN), deci langa o
## rampa care coboara el coboara cu ea: fara ridicatura asta groapa iesea o vale
## de 100 m care se adancea odata cu drumul, nu o fantana. Scobitura
## ([TerrainHollow]) nu ajuta: e un PLAFON, poate doar cobori.
##
## [b]Umarul nu e de gust, e rezolutia grilei.[/b] Terenul se randeaza pe o
## grila de ~7.9 m (Track.TERRAIN_CELL), iar suprafata dintre doua noduri e o
## coarda. Daca un nod de langa asfalt e deja pe perete, coarda dintre el si
## nodul de sub sosea urca PESTE asfalt, adica un prag pe carosabil (memoria
## `suprafete-cu-goluri-si-praguri`: peste 0.3 m e zid). Pe o dreapta aliniata
## cu grila, pragul maxim la marginea asfaltului e
## `max_a a*(celula - a - umar) * panta / celula`: cu umarul 5.5 si panta 1.3
## iese 0.24 m. Sub ~5 m umar trece de 0.3.
##
## Forma: `min(buza, drum - GROUND_DROP + panta * max(0, d - umar))`, unde `d`
## e distanta de la marginea asfaltului. Liniar pe portiuni (min/max, fara
## produs de profile), ca peretele sa fie o fata plana, nu o curba aproximata
## de celule (memoria `suprafete-din-placi-plane`). Se aplica doar cu `max`
## (ridica, nu sapa) si doar pe latura declarata a punctelor al caror cel mai
## apropiat punct de sosea e IN intervalul debleului — un drum vecin (bazarul
## de langa buza fantanii) nu e atins.
func _lift_cuttings(y: float, local: Vector2, near_i: int,
		wx: float, wz: float) -> float:
	if cuttings.is_empty():
		return y
	var f := _dists[near_i] / _total_len if _total_len > 0.0 else 0.0
	var d := local.x - half_width_at(near_i)
	for c in cuttings:
		var along := _ring_window(f, c.x, c.y, CUT_FADE_FRAC)
		if along <= 0.0:
			continue
		if signf(c.w) != _side_sign_at(near_i, wx, wz):
			continue
		var reach := 1.0 - smoothstep(0.0, 1.0,
			clampf((d - cutting_shape.z) / CUT_FADE_M, 0.0, 1.0))
		if reach <= 0.0:
			continue
		var wall := local.y - GROUND_DROP \
			+ cutting_shape.y * maxf(0.0, d - cutting_shape.x)
		var target := minf(c.z, wall)
		if target <= y:
			continue
		y = lerpf(y, target, along * reach)
	return y


## Cat de departe de axa unei benzi secundare terenul mai sta la cota ei.
##
## MULT mai stramt decat pentru sosea (45 m + 70 m blend), si asta e chiar
## ideea. Prima versiune baga punctele scurtaturii in acelasi camp Shepard ca
## soseaua: bancul de nisip ridica atunci o limba de teren lata de 230 m, care
## umplea golful pe care tocmai il taia. Ceea ce trebuia sa fie o fasie de nisip
## in apa iesea un istm, iar scurtatura nu se mai citea ca alegere.
const BRANCH_FLAT_RADIUS: float = 11.0
const BRANCH_BLEND_LEN: float = 16.0


## Cat de departe de marginea soselei principale poate ridicatura unei benzi
## secundare sa treaca PESTE cota drumului. Sub atat, e plafonata la ea.
##
## Nu e o cifra de stil, e o reparatie. Pe Okinawa v2 scurtatura se desprinde
## chiar din varful crestei, deci pe primii ~30 m banda si soseaua sunt vecine
## SI la cote diferite (banda ramane pe creasta, soseaua incepe sa coboare).
## Ridicatura benzii lua atunci si asfaltul principal cu ea: o pana de nisip
## crestea din mijlocul drumului chiar la despicatura, si sonda de cursa gasea
## AI intepenit acolo la fiecare tur, atingand TerrainBody. Cat timp toate
## scurtaturile au fost sub cota soselei (bancul de nisip din Okinawa, la
## nivelul marii), bug-ul n-avea cum sa apara.
const BRANCH_LIFT_CLEAR: float = 12.0


## Cota benzii in loc de cota celui mai apropiat punct COPT (opt-in, pe pista:
## `Track.branch_smooth_level`).
##
## `_lift_branches`/`_carve_branches` luau `y` al celui mai apropiat punct din
## lista (la fiecare GROUND_STRIDE-ul al treilea punct, adica ~4 m). Pe o banda
## in panta aia e o SCARA: terenul de langa banda sta pe trepte de
## `panta * 4 m`, iar peste planul real al benzii iese cand 0,4-0,9 m sub el,
## cand 0,5 m deasupra. Pe scurtatura Stromboli (17%) asta era un prag de pana
## la 0,9 m la marginea drumului: de pe teren nu mai puteai urca inapoi pe
## banda (#616). Cu flagul pornit, cota se interpoleaza liniar pe segmentul cel
## mai apropiat, deci terenul urmareste panta benzii. Oprit = bit-identic.
var smooth_branch_level: bool = false


## Cel mai apropiat punct al listei `pts` (strans la GROUND_STRIDE) fata de
## (wx, wz): (distanta^2, cota). Cu `smooth_branch_level`, punctul se proiecteaza
## pe segmentele vecine si cota se interpoleaza.
func _nearest_level(pts: PackedVector3Array, wx: float, wz: float) -> Vector2:
	var m := pts.size()
	var near_sq := INF
	var level := 0.0
	var best_k := 0
	var k := 0
	while k < m:
		var q := pts[k]
		var dx := q.x - wx
		var dz := q.z - wz
		var d_sq := dx * dx + dz * dz
		if d_sq < near_sq:
			near_sq = d_sq
			level = q.y
			best_k = k
		k += GROUND_STRIDE
	if not smooth_branch_level or near_sq == INF:
		return Vector2(near_sq, level)
	for nb in [best_k - GROUND_STRIDE, best_k + GROUND_STRIDE]:
		if nb < 0 or nb >= m:
			continue
		var a := pts[best_k]
		var b := pts[nb]
		var sx := b.x - a.x
		var sz := b.z - a.z
		var seg_sq := sx * sx + sz * sz
		# Segmentul dintre doua benzi diferite (lista e concatenata) nu exista.
		if seg_sq < 0.0001 or seg_sq > 36.0:
			continue
		var t := clampf(((wx - a.x) * sx + (wz - a.z) * sz) / seg_sq, 0.0, 1.0)
		var px := a.x + sx * t - wx
		var pz := a.z + sz * t - wz
		var d2 := px * px + pz * pz
		if d2 < near_sq:
			near_sq = d2
			level = lerpf(a.y, b.y, t)
	return Vector2(near_sq, level)


## Ridica terenul la cota benzilor secundare, dar doar chiar langa ele.
func _lift_branches(y: float, wx: float, wz: float,
		road_level: float, road_dist: float, near_i: int) -> float:
	var m := _extra.size()
	if m == 0:
		return y
	var reach := BRANCH_FLAT_RADIUS + BRANCH_BLEND_LEN
	var reach_sq := reach * reach
	var nl := _nearest_level(_extra, wx, wz)
	var near_sq := nl.x
	var level := nl.y
	if near_sq > reach_sq:
		return y
	var d := sqrt(near_sq)
	var t := clampf((d - BRANCH_FLAT_RADIUS) / BRANCH_BLEND_LEN, 0.0, 1.0)
	# max, nu lerp pur: banda nu SAPA niciodata terenul, doar il ridica. Acolo
	# unde trece peste uscat mai inalt (racordurile cu soseaua), ramane uscatul.
	# Neted, ca racordul banc-de-nisip -> fund de mare sa nu aiba muchie.
	var lifted := _smax(y, lerpf(level, y, t * t), SMOOTH_BRANCH_K)
	# ...dar niciodata peste soseaua principala cand suntem chiar pe ea. Vezi
	# BRANCH_LIFT_CLEAR: plafonul se ridica de la cota drumului la ridicatura
	# libera pe primii metri de dincolo de asfalt, deci nu apare nicio treapta
	# la marginea lui.
	var room := clampf((road_dist - half_width_at(near_i)) / BRANCH_LIFT_CLEAR,
		0.0, 1.0)
	return minf(lifted, lerpf(road_level, lifted, room))


## Punctele coapte ale benzilor care se conduc PE teren (drum de tara, pietris)
## — pentru ele terenul se si SAPA pana la cota benzii, nu doar se ridica.
## Vezi _carve_branches. Bancul de nisip din Okinawa nu e aici.
var _carve: PackedVector3Array = PackedVector3Array()


## Coboara terenul la cota benzilor de pe uscat, chiar langa ele.
##
## `_lift_branches` doar RIDICA (max neted), si asta e corect pentru un banc de
## nisip: e sub apa prin definitie, iar uscatul din jurul racordurilor trebuie
## sa ramana uscat. Dar un drum de tara desenat printr-un deal ramanea sub deal:
## masurat pe scurtatura din cod a Alpilor, 58 din 90 de puncte coapte erau sub
## teren, cu pana la 4.9 m — banda exista in fizica si era invizibila (sonda:
## tools/probe_branch.gd). Un drum de pe uscat e o suprafata pe care terenul o
## INTALNESTE din ambele parti, deci aici se si sapa.
##
## Aceeasi raza plata si acelasi racord ca la ridicare, ca banda sa aiba o
## singura forma de coridor. Langa soseaua principala nu se sapa (BRANCH_LIFT_CLEAR,
## din acelasi motiv ca la ridicare, cu semn schimbat: nu se scoate pamantul de
## sub marginea asfaltului).
func _carve_branches(y: float, wx: float, wz: float, road_dist: float,
		near_i: int) -> float:
	var m := _carve.size()
	if m == 0:
		return y
	var reach := BRANCH_FLAT_RADIUS + BRANCH_BLEND_LEN
	var reach_sq := reach * reach
	var nl := _nearest_level(_carve, wx, wz)
	var near_sq := nl.x
	var level := nl.y
	# Terenul sta putin SUB banda (BRANCH_DROP), ca sub sosea (GROUND_DROP):
	# grila de teren e la ~8 m si intre noduri planul ei se abate de la curba
	# benzii — fara marja, colturi de pajiste rasareau prin drum (vazut pe
	# captura: o pana verde peste banda). Marginea benzii coboara pana sub
	# nivelul asta si se ingroapa in teren, deci linia vizibila a drumului e
	# INTERSECTIA celor doua suprafete, nu o muchie de mesh — vezi
	# Track._build_branch_dirt.
	level -= BRANCH_DROP
	if near_sq > reach_sq or level >= y:
		return y
	var d := sqrt(near_sq)
	var t := smoothstep(0.0, 1.0,
		clampf((d - BRANCH_FLAT_RADIUS) / BRANCH_BLEND_LEN, 0.0, 1.0))
	var carved := lerpf(level, y, t)
	var room := clampf((road_dist - half_width_at(near_i)) / BRANCH_CARVE_CLEAR,
		0.0, 1.0)
	return lerpf(y, carved, room)


## Pe cati metri dincolo de marginea asfaltului se aprinde saparea benzii.
## Mai STRANS decat BRANCH_LIFT_CLEAR (12 m), si nu din neatentie: ridicarea
## trebuia tinuta departe de drum ca sa nu creasca o pana de nisip prin asfalt;
## saparea are grija doar sa nu scoata pamantul de sub buza asfaltului, iar
## pentru asta ajung cativa metri. Cu 12 m, o banda care coboara abrupt de pe
## sosea (scurtatura Alpilor: -4 m in primii 18 m) ramanea sub teren pe tot
## racordul — masina iesea de pe asfalt direct intr-un mal.
const BRANCH_CARVE_CLEAR: float = 4.0
## Cat sta terenul sub planul unei benzi de pe uscat. Vezi _carve_branches.
const BRANCH_DROP: float = 0.25


## De la cati metri dincolo de marginea asfaltului incepe malul lagunei, si pe
## cati metri coboara pana la fund. Aceleasi doua roluri ca RAVINE_INNER /
## RAVINE_RIM, si nu din simetrie: laguna TREBUIE sa poata veni pana langa drum.
##
## Prima versiune o aplica pe campul departat, adica in spatele coridorului
## soselei (45 m plat + 70 m de racord). Sigur, dar inutil: coridorul manca
## 115 m din fiecare margine a unui interior de ~350x300 m, deci din laguna
## ramanea o balta in mijloc, iar insula citea ca o plaja uriasa cu o baltoaca.
## Ca RAPA, apa urca pana la 15 m de axa drumului si insula redevine un inel.
const LAGOON_INNER: float = 8.0
const LAGOON_RIM: float = 30.0


## Sapa laguna din interiorul buclei.
##
## Regula anti-atol din ground_y exista fiindca o insula careia ii apare mare in
## mijloc din GRESEALA e imposibil de vazut din masina. Dar o insula INELARA in
## jurul unei lagune e o lume in sine, si atunci golul din mijloc e chiar
## subiectul pistei. Diferenta e ca aici e cerut explicit, cu un contur.
##
## `lerpf` simplu, nu `_smin`: tinta e prin constructie sub y, iar amestecul e
## produsul a doua smoothstep-uri, deci racordul e deja C1. Un _smin ar mai fi
## scazut k/4 = 0.75 m uniform pe toata suprafata lagunei, degeaba.
func _carve_lagoon(y: float, road_dist: float, wx: float, wz: float,
		near_i: int) -> float:
	if _lagoon_depth <= 0.0 or _lagoon_poly.size() < 3:
		return y
	var lat := smoothstep(0.0, 1.0,
		clampf((road_dist - half_width_at(near_i) - lagoon_inner) / lagoon_rim,
			0.0, 1.0))
	if lat <= 0.0:
		return y
	var lag := _lagoon_mix(wx, wz)
	if lag <= 0.0:
		return y
	# Un sfert din amplitudinea dunelor, ca la fundul de mare: adancimea trebuie
	# sa ramana DECIS sub Track.SEA_NEAR_DEPTH ca laguna sa fie turcoaz de mic
	# adanc pe toata suprafata, nu albastru de larg pe petice.
	var bed := _mean_y - _lagoon_depth \
		+ _smax(_dunes(wx, wz), -1.0, SMOOTH_FLOOR_K) * 0.25
	return lerpf(y, bed, lag * lat)


## Sapa canalele navigabile care taie soseaua.
##
## E SINGURA taietura de teren care nu ocoleste asfaltul, si asta e chiar rostul
## ei. Rapa (`_carve_ravines`) incepe la RAVINE_INNER metri dincolo de marginea
## drumului, laguna la LAGOON_INNER — amandoua ca sa nu apara o groapa sub roti.
## Un canal insa TREBUIE sa treaca pe dedesubt: soseaua il sare pe un pod, iar
## golul de sub pod e continutul gimmick-ului, nu un accident.
##
## Consecinta pe care o plateste apelantul: portiunea de sosea de deasupra apei
## nu mai are teren sub ea. Cine cere un canal cere si structura care sustine
## drumul acolo — vezi [method Track._build_lift_bridge].
##
## Fundul e PLAT (cota drumului minus `depth`), nu ondulat ca fundul de mare:
## un senal navigabil e dragat. In plus, un fund plat garanteaza acelasi pescaj
## pe toata lungimea, deci vaporul nu iese din apa la un capat.
## Cati metri de racord are malul vadului de o parte si de alta a asfaltului.
##
## Fara racord albia s-ar sapa si SUB carosabil, iar drumul ar ramane o panglica
## suspendata peste transee (masurat pe Serengeti POI C: 2.7 m de gol sub roti).
## Cu el, sapatura se stinge pe ultimii metri dinainte de marginea drumului, deci
## asfaltul isi pastreaza patul si masina intra in apa, nu in aer.
const FORD_ROAD_BLEND: float = 7.0

## Cu cati metri sub cota asfaltului ramane patul vadului pe banda.
##
## E chiar ADANCIMEA APEI de pe drum: suprafata canalului sta la
## `water_y_drop` sub sosea, iar patul la cifra asta, deci diferenta lor e
## stratul prin care trec rotile. Brief-ul POI C cere ~30 cm.
const FORD_BED_SINK: float = 0.35


func _carve_channel(y: float, wx: float, wz: float, road_dist: float = INF,
		road_y: float = 0.0, road_half: float = 0.0) -> float:
	for ch in _channels:
		var o: Vector3 = ch["origin"]
		# Groapa circulara (vezi TrackChannel.pit): acelasi profil de mal, dar
		# radial fata de taietura, nu in lungul unei axe. Adancimea se masoara
		# tot de la cota DRUMULUI de acolo (o.y), ca la albie.
		if bool(ch.get("pit", false)):
			var rr := Vector2(wx - o.x, wz - o.z).length()
			var mix := 1.0 - smoothstep(float(ch["water_half"]),
				float(ch["water_half"]) + float(ch["bank"]), rr)
			if mix > 0.0:
				y = _smin(y, o.y - float(ch["depth"]) * mix, SMOOTH_RAVINE_K)
			continue
		var along: Vector2 = ch["along2"]
		var across: Vector2 = ch["across2"]
		var d := Vector2(wx - o.x, wz - o.z)
		# `t` = cat de departe pe canal, `s` = cat de departe de axa lui (adica
		# masurat IN LUNGUL soselei, fiindca cele doua sunt perpendiculare).
		var t := absf(d.dot(along))
		var reach: float = ch["reach"]
		if t > reach:
			continue
		var s := absf(d.dot(across))
		var water_half: float = ch["water_half"]
		var lat := 1.0 - smoothstep(water_half, water_half + float(ch["bank"]), s)
		if lat <= 0.0:
			continue
		# Capetele se sting in terenul din jur. Fara stingere, canalul s-ar
		# termina cu un perete drept in mijlocul marii — se vede din elicopter si
		# deloc din masina, exact clasa de artefact pe care o descrie ground_y
		# despre atolii aparuti din greseala.
		var run := 1.0 - smoothstep(reach - float(ch["fade"]), reach, t)
		if run <= 0.0:
			continue
		var target := o.y - float(ch["depth"]) * lat * run
		# VAD: sub carosabil sapatura se stinge, altfel drumul ramane suspendat
		# peste propria albie. Racordul e pe distanta perpendiculara la ax, nu pe
		# indice: la un pas de esantionare de ~6 m, o masca pe indici ar lasa
		# praguri de latimea unui segment exact pe malul prin care se intra.
		if bool(ch.get("ford", false)) and road_dist < INF:
			# Patul soselei se reface pana SUB cota ei, nu pana la ea: apa
			# vadului sta la `water_y_drop` sub asfalt, iar daca patul ar urca
			# exact la road_y toate patratele de apa de pe carosabil ar iesi
			# uscate si suprafata s-ar autoculega (masurat: 0 quad-uri umede pe
			# banda). Cu buza la road_y - FORD_BED_SINK raman cei ~30 cm de apa
			# prin care se trece.
			var over := 1.0 - smoothstep(road_half, road_half + FORD_ROAD_BLEND,
				road_dist)
			if over > 0.0:
				target = lerpf(target, road_y - FORD_BED_SINK, over)
		y = _smin(y, target, SMOOTH_RAVINE_K)
		# Opt-in per canal (`TrackChannel.respect_branch`, Fiordland PodetChasm):
		# in coridorul unei benzi secundare canalul nu coboara terenul sub cota
		# benzii — aceeasi garda ca in _carve_ravines. Opt-in fiindca, aplicata
		# tuturor canalelor, schimba terenul Alpilor si Stromboli (masurat).
		if bool(ch.get("respect_branch", false)):
			var bf := _branch_floor_at(wx, wz)
			if bf.x > -INF and bf.y < 1.0:
				y = lerpf(maxf(y, bf.x), y, bf.y)
	return y


## Cat de „in canal" e un punct, in 0..1. Peste ~0.3 nu se mai planteaza nimic:
## un palmier semanat de benzile statistice ale lui [TrackDecor] ar rasari din
## apa, fiindca imprastierea nu stie nimic despre taieturile de teren.
func channel_mix(wx: float, wz: float) -> float:
	var best := 0.0
	for ch in _channels:
		var o: Vector3 = ch["origin"]
		if bool(ch.get("pit", false)):
			var rr := Vector2(wx - o.x, wz - o.z).length()
			best = maxf(best, 1.0 - smoothstep(float(ch["water_half"]),
				float(ch["water_half"]) + float(ch["bank"]), rr))
			continue
		var d := Vector2(wx - o.x, wz - o.z)
		var t := absf(d.dot(ch["along2"] as Vector2))
		var reach: float = ch["reach"]
		if t > reach:
			continue
		var s := absf(d.dot(ch["across2"] as Vector2))
		var water_half: float = ch["water_half"]
		var lat := 1.0 - smoothstep(water_half, water_half + float(ch["bank"]), s)
		var run := 1.0 - smoothstep(reach - float(ch["fade"]), reach, t)
		best = maxf(best, lat * run)
	return best


## Suntem intr-o rapa declarata la fractia si latura date?
##
## Publica pentru ca sonda de anti-blocaj trebuie sa sara sloturile de rapa —
## altfel ar testa "cad intr-o groapa" in loc de "ma prinde o imbinare de faleza".
func ravine_at(frac: float, side_sign: float) -> bool:
	for r in _ravines:
		if not is_zero_approx(r.w) and signf(r.w) != signf(side_sign):
			continue
		if _ring_window(frac, r.x, r.y, RAVINE_FADE_FRAC) > 0.0:
			return true
	return false


## Cota medie a drumului — reper pentru nuantarea terenului dupa inaltimea
## RELATIVA. Cea absoluta functiona doar cat timp terenul statea in jurul lui zero.
func mean_road_y() -> float:
	return _mean_y


## Adancimea maxima declarata, ca podeaua lumii sa fie pusa sub ea.
##
## Include si laguna, desi nu e o rapa: consumatorul (podeaua de coliziune din
## _build_environment) intreaba de fapt "cat de jos poate cobori terenul sub
## sosea", iar o laguna sapata sub media soselei e exact asta. Fara ea, podeaua
## ar putea taia prin fundul lagunei.
## Plafonul inferior impus de banda secundara cea mai apropiata:
## (cota benzii - BRANCH_DROP, cat ramane liber 0..1). (-INF, 1) = nicio banda
## in raza. Aceeasi masura ca garda din _carve_ravines.
func _branch_floor_at(wx: float, wz: float) -> Vector2:
	if _carve.is_empty():
		return Vector2(-INF, 1.0)
	var reach := BRANCH_FLAT_RADIUS + BRANCH_BLEND_LEN
	var nl := _nearest_level(_carve, wx, wz)
	var near_sq := nl.x
	var level := nl.y
	if near_sq > reach * reach:
		return Vector2(-INF, 1.0)
	var t := smoothstep(0.0, 1.0,
		clampf((sqrt(near_sq) - BRANCH_FLAT_RADIUS) / BRANCH_BLEND_LEN, 0.0, 1.0))
	return Vector2(level - BRANCH_DROP, t)


func max_ravine_depth() -> float:
	var d := _lagoon_depth
	for r in _ravines:
		d = maxf(d, r.z)
	# Canalul se masoara de la cota DRUMULUI de acolo, nu de la media pistei, iar
	# consumatorul vrea „cat de jos poate cobori terenul sub sosea". Pe o portiune
	# de drum care sta peste medie, diferenta chiar conteaza.
	for ch in _channels:
		var o: Vector3 = ch["origin"]
		d = maxf(d, float(ch["depth"]) + (o.y - _mean_y))
	return d


## Sapa rapele declarate in campul de inaltime.
##
## Fara ele, terenul care urmareste soseaua umple exact golul in care era gandita
## drama fly-off-ului: zbori de pe creasta si aterizezi linistit pe nisip.
func _carve_ravines(y: float, road_level: float, dist: float, near_i: int,
		wx: float, wz: float) -> float:
	if _ravines.is_empty():
		return y
	# Protectia benzii: o rapa taie DE-A LUNGUL soselei principale, iar o
	# scurtatura care traverseaza acea fasie (drumul vechi din Chasm,
	# Fiordland) nu are cum sa se declare in `custom_ravines` — rapa nu stie
	# de ea. Fara garda asta, `_smin` de mai jos alege mereu rapa (mai jos
	# decat orice carare), si terenul de LANGA banda cade brusc chiar in
	# raza ei protejata (`_carve_branches`, BRANCH_FLAT_RADIUS): masina care
	# atinge marginea celor 2-3 m de carosabil pica intr-un perete de rapa,
	# nu pe un taluz. Masurat pe Fiordland (ProbeRace): 13+ [blocaj] la
	# aceeasi pozitie, viteza 0, in raza benzii.
	#
	# Solutia nu e sa oprim rapa (sapatura ramane reala langa banda — asta e
	# chiar riscul crucii), ci sa nu lasam saparea sa treaca DINCOLO de cota
	# benzii chiar sub ea insasi: `branch_floor` e un plafon inferior aplicat
	# doar in raza platului benzii, care se stinge exact ca `_carve_branches`.
	var branch_floor := -INF
	var branch_room := 1.0
	if not _carve.is_empty():
		var reach := BRANCH_FLAT_RADIUS + BRANCH_BLEND_LEN
		var reach_sq := reach * reach
		var nl := _nearest_level(_carve, wx, wz)
		var near_sq := nl.x
		var level := nl.y
		if near_sq <= reach_sq:
			var d := sqrt(near_sq)
			var t := smoothstep(0.0, 1.0,
				clampf((d - BRANCH_FLAT_RADIUS) / BRANCH_BLEND_LEN, 0.0, 1.0))
			branch_floor = level - BRANCH_DROP
			branch_room = t
	var f := _dists[near_i] / _total_len if _total_len > 0.0 else 0.0
	for ri in _ravines.size():
		var r: Vector4 = _ravines[ri]
		if not is_zero_approx(r.w) and signf(r.w) != _side_sign_at(near_i, wx, wz):
			continue
		var along := _ring_window(f, r.x, r.y, RAVINE_FADE_FRAC)
		if along <= 0.0:
			continue
		var cornice := _cornices.has(ri)
		var inner := RAVINE_CORNICE_INNER if cornice else RAVINE_INNER
		var rim := RAVINE_CORNICE_RIM if cornice else RAVINE_RIM
		# Taietura verticala: acelasi inner (buza lipita de asfalt), dar
		# racordul strans, ca peretele sa cada drept. Vezi RAVINE_SCARP_RIM —
		# se cere doar unde ceva trebuie sa urce pe langa faleza.
		var scarp := _scarps.has(ri)
		if scarp:
			rim = RAVINE_SCARP_RIM
		if _viaducts.has(ri):
			# VIADUCT: golul e si sub asfalt. O rapa obisnuita lasa terenul de
			# sub sosea la cota ei (lacatul de langa drum), deci o cornisa pe
			# ambele parti iesea o CREASTA de stanca de 13 m cu drumul pe
			# muchie — de pe gheata se vedea un zid, nu arcade. Aici buza
			# interioara trece dincolo de axa (inner negativ), cu racordul
			# scurt: sub tablier terenul e la fund, iar pilele din kit
			# (DecorManual) au unde sa stea. Tablierul soselei isi are fusta si
			# coliziunea lui (ROAD_THICKNESS), deci nu ramane nimic in aer.
			inner = -(half_width_at(near_i) + RAVINE_VIADUCT_OVERHANG)
			rim = RAVINE_VIADUCT_RIM
		var lat := smoothstep(0.0, 1.0,
			clampf((dist - half_width_at(near_i) - inner) / rim, 0.0, 1.0))
		# Cat din sapatura se mai aplica AICI (1 in rapa, 0 dincolo de latime).
		var fade := 1.0
		if _ravine_widths.has(ri):
			# MALUL DE DINCOLO: saparea se stinge dupa latimea ceruta, ca
			# terenul de peste vale sa poata urca inapoi. Racordul se ia egal
			# cu latimea peretelui (`rim`), ca fundul sa nu se termine cu o
			# treapta — un mal care sare vertical din fund arata ca un zid de
			# piscina, nu ca versantul opus.
			var w := float(_ravine_widths[ri])
			var edge := half_width_at(near_i) + inner + w
			fade = 1.0 - smoothstep(0.0, 1.0,
				clampf((dist - edge) / maxf(rim, 1.0), 0.0, 1.0))
			lat *= fade
		var target := road_level - r.z * along * lat
		if _floors.has(ri):
			# Podeaua e absoluta, nu relativa la drum: cheiul sta la aceeasi
			# cota pe toata lungimea cornisei, oricat coboara soseaua.
			var floor_y := float(_floors[ri])
			if _floor_slopes.has(ri):
				# ...dar poate sa CADA cu departarea de buza. Vezi
				# _floor_slopes: o podea plata citeste ca masa, si atunci
				# adancimea de la buza nu se mai vede din ochiul soferului.
				var out := maxf(dist - half_width_at(near_i) - inner, 0.0)
				floor_y -= float(_floor_slopes[ri]) * out * 0.01
			target = maxf(target, floor_y)
		# min: rapa SAPA, nu ridica. Altfel o rapa pe o portiune joasa ar
		# construi un dig in loc de o groapa. Neted: buza rapei era o cusatura
		# C0 trasa cu rigla peste RAVINE_RIM (16 m ~ doua celule de grila).
		# Racordul: la o taietura de 1.2 m, cei 3 m impliciti ar rotunji inapoi
		# chiar muchia ceruta (racordul ar fi mai lat decat peretele).
		#
		# DINCOLO de latime sapatura nu se aplica deloc (lerp cu `fade`), nu
		# doar "sapa zero": cu lat = 0 tinta e chiar road_level, si min-ul de
		# mai jos RETEZA la cota drumului orice relief de peste vale. Masurat pe
		# Cappadocia, POI C: trei TerrainPeak de 70-75 m declarate ca mal opus
		# dadeau teren plat la 30.3 (= cota drumului) chiar in centrul lor, si
		# singurul "mal" ramanea o panza de faleza. Fara latime declarata, fade
		# e 1 si comportamentul e cel dinainte.
		var carved := _smin(y, target, SMOOTH_SCARP_K if (scarp or tight_ravines.has(ri))
			else SMOOTH_RAVINE_K)
		if not ravine_capes.is_empty():
			fade *= 1.0 - _cape_weight(ri, near_i, dist)
		y = lerpf(y, carved, fade)
	# Vezi garda de mai sus: in tot coridorul benzii (branch_room -> 0 in plat,
	# lerp spre 1 in banda de racord), rapa nu are voie sa coboare terenul sub
	# cota benzii insesi — pe TOATE rapele odata, nu doar pe cea curenta din
	# bucla, ca grila de teren (~7.9 m) sa nu prinda un nod neprotejat intre
	# doua rape care se ating. Afara din coridor (branch_room -> 1) ramane
	# neschimbata.
	if branch_floor > -INF and branch_room < 1.0:
		y = lerpf(maxf(y, branch_floor), y, branch_room)
	return y


## Cat din rapa `ri` scoate limba de mal in punctul dat (1 = deloc sapat). Vezi
## [member ravine_capes].
func _cape_weight(ri: int, near_i: int, dist: float) -> float:
	var w := 0.0
	for c in ravine_capes:
		if int(c.x) != ri:
			continue
		var d := absf(_dists[near_i] - c.y * _total_len)
		d = minf(d, _total_len - d)
		var along := 1.0 - smoothstep(0.0, 1.0,
			clampf((d - c.z) / CAPE_BLEND, 0.0, 1.0))
		var lat := 1.0 - smoothstep(0.0, 1.0,
			clampf((dist - half_width_at(near_i) - c.w) / CAPE_BLEND, 0.0, 1.0))
		w = maxf(w, along * lat)
	return w


## Pe ce parte a drumului cade un punct, fata de indexul dat.
func _side_sign_at(idx: int, wx: float, wz: float) -> float:
	var s := side_at(idx)
	var p := _baked[idx]
	return signf(Vector2(s.x, s.z).dot(Vector2(wx - p.x, wz - p.z)))


## 0 = uscat, 1 = fund de mare, cu smoothstep pe banda [-IN, +OUT] in jurul
## poligonului de control. Distanta semnata: minimul pe cele 24 de segmente,
## semnul din is_point_in_polygon (negativ inauntru). ~24 segmente x zeci de
## mii de apeluri la generare = neglijabil, si numai pe pistele cu apa.
func _shore_mix(wx: float, wz: float) -> float:
	if _loop_poly.size() < 3:
		return 1.0
	var p := Vector2(wx, wz)
	var d_sq := INF
	var n := _loop_poly.size()
	for i in n:
		var q := Geometry2D.get_closest_point_to_segment(
			p, _loop_poly[i], _loop_poly[(i + 1) % n])
		d_sq = minf(d_sq, p.distance_squared_to(q))
	var sd := sqrt(d_sq)
	if Geometry2D.is_point_in_polygon(p, _loop_poly):
		sd = -sd
	return smoothstep(-shore_in, shore_out, sd)


## 0 = uscat, 1 = fundul lagunei. Oglinda lui _shore_mix, cu semnul invers:
## acolo "inauntrul buclei" inseamna uscat, aici "inauntrul conturului" inseamna
## apa. Poligonul are ~16 laturi, deci costul e de acelasi ordin, si numai pe
## pistele care chiar declara o laguna.
func _lagoon_mix(wx: float, wz: float) -> float:
	var p := Vector2(wx, wz)
	var d_sq := INF
	var n := _lagoon_poly.size()
	for i in n:
		var q := Geometry2D.get_closest_point_to_segment(
			p, _lagoon_poly[i], _lagoon_poly[(i + 1) % n])
		d_sq = minf(d_sq, p.distance_squared_to(q))
	var sd := sqrt(d_sq)
	if not Geometry2D.is_point_in_polygon(p, _lagoon_poly):
		sd = -sd
	return smoothstep(-lagoon_out, lagoon_in, sd)


## Distanta cu semn (m) de la un punct la CONTURUL lagunei: pozitiva inauntrul
## poligonului, negativa in afara, 1e9 fara laguna. E cifra din spatele lui
## `_lagoon_mix`, expusa ca atare fiindca CRUSTA DE SODA (tema serengeti,
## `lagoon_crust_*` in Track._build_terrain) e o banda de teren masurata in
## metri de la mal, nu o fractie din amestecul de adancime.
func lagoon_signed_dist(wx: float, wz: float) -> float:
	var n := _lagoon_poly.size()
	if n < 3:
		return 1e9
	var p := Vector2(wx, wz)
	var d_sq := INF
	for i in n:
		var q := Geometry2D.get_closest_point_to_segment(
			p, _lagoon_poly[i], _lagoon_poly[(i + 1) % n])
		d_sq = minf(d_sq, p.distance_squared_to(q))
	var sd := sqrt(d_sq)
	if not Geometry2D.is_point_in_polygon(p, _lagoon_poly):
		sd = -sd
	return sd


## Minim neted polinomial: coincide cu minf departe de intersectie, rotunjeste
## muchia pe o banda de ~k metri. Rezultatul e <= minf(a, b), deci "sapa, nu
## ridica" ramane adevarat oriunde se foloseste in loc de minf.
static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## Maxim neted — oglinda lui _smin; rezultatul e >= maxf(a, b).
static func _smax(a: float, b: float, k: float) -> float:
	return -_smin(-a, -b, k)


## Fereastra circulara [f0,f1] cu margini line. f1 < f0 = trece peste linia de start.
static func _ring_window(f: float, f0: float, f1: float, fade: float) -> float:
	var span := fposmod(f1 - f0, 1.0)
	var into := fposmod(f - f0, 1.0)
	if into > span:
		return 0.0
	return clampf(minf(into, span - into) / maxf(fade, 0.0001), 0.0, 1.0)


## Dunele campului departat.
##
## A fost suma a trei sinusoide (2.2/2.0/1.3, lungimi de unda 200-520 m) —
## un cofraj de oua cu perioada vizibila, care citea procedural indiferent
## cat de fin era esantionat (issue #96). FBM-ul de simplex da forme
## neregulate, ca relieful modelat de mana.
##
## Amplitudinea 7.0 e calibrata prin masurare (tools/probe_noise_amp.gd, grile
## de 200x200 pe 3 seed-uri): fractalul are varfuri la ~±0.8 si rms ~0.27.
## La 7.0 varfurile ies ~5.5 m — anvelopa vechilor sinusoide — iar rms-ul
## ~1.9 m fata de 2.3 m inainte; vaile adanci le reteaza oricum clamp-ul
## de -1 m din ground_y.
func _dunes(wx: float, wz: float) -> float:
	return _noise.get_noise_2d(wx, wz) * 7.0 * dune_scale


## Dune MICI: zgomot de detaliu la ~11 m lungime de unda, ±0.35 m amplitudine.
##
## _dunes() da forma mare (sute de metri); asta da textura de relief pe care o
## vezi din masina — la pasul de teren de ~8 m, valurile astea devin FORME cu
## lumina si umbra proprie, nu doar nuante. Frecvente necomensurabile, ca sa nu
## apara tipar de grila; faza pistei intra in ambele, ca terenul sa difere
## intre piste.
##
## Traieste in SAMPLER, nu in _build_terrain: tot ce citeste ground_y (teren,
## coliziune, faleze, decor, landmark-uri) vede acelasi relief — nimic nu
## pluteste peste valuri si nimic nu se ingroapa in ele.
## Amplitudinea (±0.35 m) e departe de pragul de ±3.5 m/50 m din style_bible
## §11.3, deci masinile care ies de pe drum nu sar.
func _detail_dunes(wx: float, wz: float) -> float:
	return (sin(wx * 0.57 + _dune_phase * 3.0) \
		* cos(wz * 0.61 - _dune_phase) * 0.22 \
		+ sin((wx + wz) * 0.43 + _dune_phase * 5.0) * 0.13) * dune_scale


## Punctele benzilor secundare, pentru consumatorii care isi fac propria
## evitare spatiala (iarba densa isi construieste un cos de cautare din ele —
## clearance_at ar fi O(n) per smoc, si smocurile sunt mii).
func extra_points() -> PackedVector3Array:
	return _extra


## Un punct copt al axei pistei (pentru limite, iteratii proprii).
func baked_point(i: int) -> Vector3:
	var n := _baked.size()
	return _baked[((i % n) + n) % n]


## Versorul lateral (spre dreapta sensului de mers) la un index dat.
func side_at(i: int) -> Vector3:
	var n := _baked.size()
	var dir := (_baked[(i + 1) % n] - _baked[i]).normalized()
	return dir.cross(Vector3.UP).normalized()


## Curbura locala normalizata in [0..1]: 0 = drept, 1 = ac de par.
func curvature_at(index: int) -> float:
	var n := _curvature.size()
	if n == 0:
		return 0.0
	return _curvature[((index % n) + n) % n]


## Distanta laterala minima fata de ORICE punct al pistei.
##
## Nu e acelasi lucru cu offsetul slotului: Dunele se auto-intersecteaza (in
## sud-vest curba trece la ~40m de ea insasi), deci o banda de decor de 26m de
## pe o bucla poate ateriza fix pe soseaua celeilalte. Verificarea asta e
## singura care prinde cazul.
func clearance_at(pos: Vector3) -> float:
	var nearest_sq := INF
	var n := _baked.size()
	var i := 0
	while i < n:
		var dx := _baked[i].x - pos.x
		var dz := _baked[i].z - pos.z
		nearest_sq = minf(nearest_sq, dx * dx + dz * dz)
		i += CLEARANCE_STRIDE
	# Si benzile secundare: un palmier plantat in mijlocul scurtaturii ar fi un
	# zid invizibil pe singura linie alternativa din pista.
	var m := _extra.size()
	var k := 0
	while k < m:
		var ex := _extra[k].x - pos.x
		var ez := _extra[k].z - pos.z
		nearest_sq = minf(nearest_sq, ex * ex + ez * ez)
		k += CLEARANCE_STRIDE
	return sqrt(nearest_sq)


## Sloturi pe o BANDA laterala, la pas constant in arc-length, cu offset
## aleator in intervalul dat. Pentru decor imprastiat (pietre, cactusi, tufe).
##
## `rng` e consumat determinist: acelasi seed -> acelasi peisaj.
func sample_band(spacing_m: float, offset_min: float, offset_max: float,
		rng: RandomNumberGenerator) -> Array[TrackDecorSpec]:
	var out: Array[TrackDecorSpec] = []
	if _total_len <= 0.0 or spacing_m <= 0.0:
		return out
	var d := 0.0
	while d < _total_len:
		for side_sign: float in [-1.0, 1.0]:
			var off := rng.randf_range(offset_min, offset_max)
			var spec := _make_spec(d, side_sign, off)
			if spec != null:
				out.append(spec)
		# jitter longitudinal: altfel iese un gard de prop-uri echidistante
		d += spacing_m * rng.randf_range(0.75, 1.25)
	return out


## Sloturi pe MARGINEA drumului, la pas fix si offset fix — fara niciun jitter.
## Pentru faleze: sectiunile trebuie sa se atinga cap la cap, iar o variatie
## de pas ar lasa fisuri (vizibile, si — mai rau — capcane de coliziune).
func sample_edge(spacing_m: float, offset: float) -> Array[TrackDecorSpec]:
	var out: Array[TrackDecorSpec] = []
	if _total_len <= 0.0 or spacing_m <= 0.0:
		return out
	var d := 0.0
	while d < _total_len:
		for side_sign: float in [-1.0, 1.0]:
			var spec := _make_spec(d, side_sign, offset)
			if spec != null:
				out.append(spec)
		d += spacing_m
	return out


## Intervalele (start_m, end_m) in care marginea e "inchisa", adica unde vechea
## regula de perete cerea gard: pe exteriorul circuitului mereu, pe interior
## doar unde soseaua e inaltata. Falezele se aseaza exact aici, iar popicele
## marcheaza restul — ambele citesc aceeasi sursa, deci nu se pot contrazice.
func wall_segments(side_sign: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := _baked.size()
	if n == 0:
		return out
	var run_start := -1.0
	for i in n:
		var j := (i + 1) % n
		var b0 := _baked[i] + side_at(i) * half_width_at(i) * side_sign
		var b1 := _baked[j] + side_at(j) * half_width_at(j) * side_sign
		var mid := (b0 + b1) * 0.5
		var closed := (not Geometry2D.is_point_in_polygon(
			Vector2(mid.x, mid.z), _loop_poly)) or mid.y > 1.0
		if closed and run_start < 0.0:
			run_start = _dists[i]
		elif not closed and run_start >= 0.0:
			out.append(Vector2(run_start, _dists[i]))
			run_start = -1.0
	if run_start >= 0.0:
		out.append(Vector2(run_start, _total_len))
	return out


## Distanta `d` (in metri, pe traseu) cade intr-unul din intervale?
static func in_segments(d: float, segments: Array[Vector2]) -> bool:
	for seg in segments:
		if d >= seg.x and d <= seg.y:
			return true
	return false


# ------------------------------------------------------------------ intern

## Construieste un slot la distanta `d` pe traseu. Intoarce null daca locul e
## respins (prea aproape de alta bucla a pistei).
func _make_spec(d: float, side_sign: float, offset: float) -> TrackDecorSpec:
	var idx := _index_at_distance(d)
	var n := _baked.size()
	var base := _baked[idx]
	var along := (_baked[(idx + 1) % n] - base).normalized()
	var side := along.cross(Vector3.UP).normalized() * side_sign
	var hw := half_width_at(idx)
	var pos := base + side * (hw + offset)
	# PUNCTUL UNIC prin care trec toate falezele si tot decorul. Era `base.y`,
	# adica exact cota drumului — de aici plutea tot ce se aseza langa o portiune
	# inaltata. Vezi ground_y() pentru diagnosticul complet.
	pos.y = ground_y(pos.x, pos.z)

	# Respins daca ar cadea peste alta bucla a pistei. Marja de 1m: vrem sa
	# permitem slotul propriu (care e la exact half_width + offset), dar nu unul
	# care s-a apropiat de o sosea vecina.
	if clearance_at(pos) < hw + offset - 1.0:
		return null
	# ...si daca ar cadea in canal. Slotul isi ia cota din ground_y, deci un
	# palmier de acolo n-ar pluti: ar creste de pe fundul senalului, cu coroana
	# sub linia apei.
	if channel_mix(pos.x, pos.z) > 0.3:
		return null

	var spec := TrackDecorSpec.new()
	spec.position = pos
	spec.normal_out = side
	spec.along = along
	spec.index = idx
	spec.frac = d / _total_len if _total_len > 0.0 else 0.0
	spec.side_sign = side_sign
	spec.offset = offset
	spec.is_exterior = not Geometry2D.is_point_in_polygon(
		Vector2(pos.x, pos.z), _loop_poly)
	spec.is_elevated = base.y > 1.0
	spec.is_apex = curvature_at(idx) > APEX_CURVATURE
	spec.is_braking = _braking_ahead(d)
	spec.is_ravine = ravine_at(spec.frac, side_sign)
	return spec


## Indexul punctului copt de la distanta `d` pe traseu. Cauta binar in _dists,
## care e monoton crescator.
func _index_at_distance(d: float) -> int:
	var n := _baked.size()
	if n == 0:
		return 0
	var lo := 0
	var hi := n - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if _dists[mid] <= d:
			lo = mid
		else:
			hi = mid - 1
	return lo


## Exista un viraj stramt in urmatorii BRAKING_LOOKAHEAD_M metri?
func _braking_ahead(d: float) -> bool:
	var step := 4.0
	var scanned := 0.0
	while scanned < BRAKING_LOOKAHEAD_M:
		scanned += step
		var probe := fmod(d + scanned, _total_len) if _total_len > 0.0 else d
		if curvature_at(_index_at_distance(probe)) > APEX_CURVATURE:
			return true
	return false


## Curbura per index, o singura data la constructie.
##
## Se masoara unghiul dintre directia dinainte si cea de dupa, peste o baza de
## ~9m (3 puncte coapte) — destul de larg cat sa nu tresara la zgomotul de
## bake, destul de strans cat sa prinda un ac de par. Normalizat astfel incat
## un viraj de 90° pe baza aia sa dea ~1.0.
func _bake_curvature() -> void:
	var n := _baked.size()
	_curvature = PackedFloat32Array()
	_curvature.resize(n)
	if n < 7:
		return
	for i in n:
		var before := (_baked[i] - _baked[(i - 3 + n) % n]).normalized()
		var after := (_baked[(i + 3) % n] - _baked[i]).normalized()
		_curvature[i] = clampf(before.angle_to(after) / (PI * 0.5), 0.0, 1.0)
