class_name AIController
extends CarController
## Creier AI: urmareste soseaua cu doua puncte de tintire (aproape = directie,
## departe = anticiparea virajului) si isi alege linia pe interiorul virajului.
## Foloseste ACELEASI comenzi ca jucatorul — fara viteza trisata, fara teleport
## (principiul de design nr. 5, "AI onest"): tot ce are in plus e ca nu greseste
## pedala.
##
## Doua lucruri il tin pe pista, ambele masurate cu tools/probe_race.gd:
##  · franeaza PROPORTIONAL cu cat de stramt e virajul care vine, nu binar in
##    ultima clipa (inainte: 4-13 izbituri de perete per masina per cursa);
##  · cand nu mai PROGRESEAZA, iese in marsarier VIRAT, nu drept inapoi in
##    obstacolul care l-a oprit, si dupa cateva incercari cere repunerea pe
##    pista. Fara asta o masina proptita in butucul caruselului statea acolo
##    pana la finalul cursei — marsarierul drept o punea la loc in acelasi
##    stalp, iar plasa de siguranta din race.gd nu o vedea (e proptita PE
##    sosea, iar aceea prinde doar impotmolirile din afara ei).

## Cat de departe se uita, ca fractie din viteza. Fix, cum era inainte, e gresit
## in ambele sensuri: la 30 m/s intri in viraj fara sa-l fi vazut, la 8 m/s
## tintesti dincolo de el si tai coltul.
const LOOKAHEAD_NEAR_FACTOR: float = 0.62
const LOOKAHEAD_NEAR_MIN: float = 9.0
const LOOKAHEAD_NEAR_MAX: float = 22.0
const LOOKAHEAD_FAR_FACTOR: float = 1.7
const LOOKAHEAD_FAR_MIN: float = 26.0
const LOOKAHEAD_FAR_MAX: float = 62.0

## Peste unghiul asta, viraj plin. Unde INCEPE virajul (`AiSkill.corner_soft`),
## cat din viteza ramane in el (`corner_speed_floor`) si cat trage linia spre
## interior (`inside_bias`) sunt ale pilotului: vezi `skill`.
const CORNER_HARD: float = 1.10
const LINE_MAX: float = 0.8
## Cat se poate abate linia de la culoarul impus (`lane_forced_at`), in aceleasi
## unitati ca `line`: fractie din semilatime. 0.06 pe semilatimea de 9 m a
## pietei = ±0.54 m, adica jocul dintre doua masini pe aceeasi fanta.
const FORCED_SLACK: float = 0.06
## Depasire. Fara ochi pentru celelalte masini, un AI mai rapid ramanea lipit
## de bara autobuzului din fata, pe ACEEASI linie, pana la finalul cursei —
## arata prost si transforma orice masina lenta intr-un dop de pluton. Blocajul
## din fata ii muta acum LINIA (tinta laterala), nu pedalele: aceleasi comenzi
## cinstite, doar alt culoar — principiul 5, fara viteza trisata.
## Spatiu lateral intre AXELE masinilor la trecere. Cele mai late corpuri au
## ~2.1 m, deci 2.6 lasa ~jumatate de metru intre caroserii.
const AVOID_CLEARANCE_M: float = 2.6
## Fereastra de detectie in fata, ca fractie din viteza (m la m/s), cu limite.
## Toate trei se inmultesc cu `AiSkill.overtake_reach` (1.0 = exact acestea).
const AVOID_WINDOW_FACTOR: float = 1.1
const AVOID_WINDOW_MIN: float = 14.0
const AVOID_WINDOW_MAX: float = 34.0
## Sub distanta asta mutarea de linie e completa; spre marginea ferestrei se
## estompeaza, ca sa nu smuceasca volanul pentru o masina aflata la 30 m.
const AVOID_FULL_M: float = 10.0
## Doar cine INCHIDE pe cel din fata are motiv sa schimbe banda...
const AVOID_MIN_CLOSING: float = 0.5
## ...cu exceptia coliziunii iminente: sub atatia metri ocolim indiferent de
## viteze, altfel doua masini cu aceeasi tinta de viteza merg bara la bara.
const AVOID_TAIL_M: float = 9.0

## Cati dintre AI iau scurtatura, cand pista are una: `AiSkill.shortcut_chance`.
##
## Nici 0%, nici 100%. La zero, bifurcatia n-ar exista pentru jucator ca decizie
## — n-ar avea cu cine sa se compare. La suta la suta, plutonul ar merge tot pe
## acolo si linia principala ar ramane goala. Cu ~40% (profilul implicit), la
## fiecare tur vezi masini alegand diferit, ceea ce e chiar informatia de care
## ai nevoie ca sa decizi tu.
## Cat de mult incetineste AI-ul pe o banda uda.
const WET_SPEED_FACTOR: float = 0.78

## Anti-blocaj. Blocajul se masoara in PROGRES pe traseu, nu in viteza: o masina
## care se freaca de un obstacol cu 5 m/s nu e "in miscare", e blocata.
const PROGRESS_WINDOW: float = 2.0
const PROGRESS_MIN_M: float = 12.0
## Plasa rapida, pentru izbitura frontala care opreste masina pe loc.
const STALL_SPEED: float = 1.5
const STALL_TIME: float = 0.9
const REVERSE_TIME: float = 0.9
const RECOVER_TIME: float = 0.7
## Dupa atatea manevre esuate, cerem repunerea pe pista: mai bine 2 secunde
## pierdute decat o masina scoasa din cursa pentru totdeauna.
const MAX_ATTEMPTS: int = 3

## Usa de piatra (`SlidingHazard.Motion.USA`, Cappadocia POI F): singurul
## obstacol din joc care sta INCHIS pe banda directa cateva secunde, cu un
## ocol alaturi. Pilotul ii citeste ceasul (`door_blocks_in`) si decide ca un
## om: daca la sosire poarta va fi inchisa, ia ocolul — indiferent de
## `prefers_shortcut`, fiindca aici nu e o preferinta de linie, e zid.
##
## De ce nu ajunge `_avoid_line` sau `lane_forced_at`: prima vede doar
## masini, a doua da un culoar FIX; usa n-are culoar liber cand e inchisa,
## are doar ocolul. Acelasi motiv pentru care pasajul rotativ are `_span_line`.
##
## Raza de citire: ocolul se despica INAINTE de poarta, iar momeala
## (`Track.branch_lure`) lucreaza doar in `BRANCH_LURE_RANGE` de capul benzii,
## deci decizia trebuie luata cand usa e inca la zeci de metri. 120 m la
## ~25 m/s = ~5 s, mai putin decat orice stare a usii (deschisa 10 s, inchisa
## 6 s), deci predictia nu se poate rasuci intre decizie si sosire.
const DOOR_REACH_M: float = 120.0
## Marja pe estimarea sosirii: un pilot care franeaza pe viraj ajunge mai
## tarziu decat `along / speed`; se intreaba si „dar peste inca o secunda?".
const DOOR_ETA_SLACK: float = 1.0

## Animal care traverseaza si cere cedare de trecere (`SlidingHazard.ai_yields`,
## ursul de pe Transfagarasan). Pilotul face ce face un om: de la 55 m, daca ursul
## e (sau va fi, la sosire) pe asfalt, ridica piciorul la CROSSING_CAP_MS si isi
## muta linia pe partea libera. NU se opreste: prima varianta (oprire in fata,
## ca la usa de piatra) a pus 6 masini coada in fata ursului, 3-5 repuneri pe
## cursa si viteza medie de la 30 la 24 m/s (ProbeRace Transfagarasan, 3 seed-uri)
## — asfaltul are 14 m, ursul ocupa ~2 m, deci exista mereu un loc pe langa el.
const CROSSING_BRAKE_M: float = 55.0
const CROSSING_CAP_MS: float = 14.0
## Cat de departe de centrul ursului trebuie sa treaca linia: jumatate de urs,
## jumatate de masina si o palma de aer.
const CROSSING_CLEAR_M: float = 3.4

## Torentul in pulsuri (Fiordland, `torrent_cycle.gd`, scurtatura Chasm): cat
## de departe (m, pe BUCLA PRINCIPALA) se citeste torentul inainte de furca —
## brief: „decizia se ia la furca, la ~80 m de perdea". 120 m la viteza
## minima realista de decizie (~11 m/s, ca la DOOR_REACH_M/AI_REACH_M) da
## ~11 s, mai mult decat un ciclu tipic de torent (14 s), deci decizia nu se
## poate rasuci intre "e liber" si "vine pulsul" chiar inainte de furca —
## acelasi motiv ca DOOR_REACH_M/TunnelSignalHazard.AI_REACH_M.
const TORRENT_REACH_M: float = 120.0
## Fractia din viteza curenta la care AI-ul presupune ca va merge, in cel mai
## rau caz, pe banda scurtaturii pana la perdea (virajele de la furca). Vezi
## `_torrent_blocks_branch`.
const TORRENT_BRANCH_SLOW: float = 0.6
## Zona (m, inainte de furca) in care linia e trasa ferm spre PARTEA OPUSA
## benzii cand torentul blocheaza — vezi `_torrent_lane_keep`.
##
## TREBUIE sa acopere `Track.BRANCH_SNAP_RANGE` (45 m): asta e raza in care
## `resolve_route` comuta ruta pe PROXIMITATE LATERALA, independent de
## steering — o zona de siguranta mai stramta decat 45 m ar lasa "gaura" intre
## unde `_torrent_lane_keep` inca nu actioneaza si unde `resolve_route` poate
## deja comuta. Bug gasit prin sonda (`probe_fiord_torent.gd`): cu 25 m aici,
## `take_branch` era corect fals (verificat cu trace direct: `blocks_in`
## prezicea SURGE corect la eta~3.7s), dar `resolve_route` comutase masina pe
## ruta 1 la ~20 m de furca — in afara zonei de 25 m, deci linia nu mai era
## trasa spre partea opusa la timp. 50 m = 45 (BRANCH_SNAP_RANGE) + 5 m marja.
const TORRENT_LANE_REACH_M: float = 50.0
## Tranzitie scurta la intrarea in zona — acelasi tipar ca SIGNAL_LANE_EASE_M.
const TORRENT_LANE_EASE_M: float = 8.0
## Cat de ferm se trage linia spre partea opusa benzii, ca fractie din
## LINE_MAX. 0.9 = aproape la limita, dar nu smucit (LINE_MAX insusi).
const TORRENT_LANE_TARGET_FRAC: float = 0.9
## Cine a ratat ocolul (a decis „deschisa" si s-a inselat, sau a fost
## imbrancit pe langa despicare) franeaza si ASTEAPTA in fata usii inchise,
## in loc sa intre in ea, sa se deblocheze in marsarier de trei ori si sa
## ceara repunere. De la distanta asta viteza-tinta coboara liniar spre zero.
const DOOR_BRAKE_M: float = 30.0
## Unde se opreste, masurat de la axa usii pana la botul masinii (raza pietrei
## 1.5 m + o lungime de masina).
const DOOR_STOP_M: float = 6.0

## Semaforul tunelului (Fiordland, brief §3 „Regula AI onest si semaforul"):
## AI-ul NU trece pe rosu — regula trebuie sa fie simpla si vizibil corecta,
## nu un profil de risc. Acelasi tipar ca usa de piatra (DOOR_*), dar fara
## ocol: singura alegere e sa astepte la linie.
##
## De ce nu se reutilizeaza direct `_door_closed_ahead`/`door_wait`: usa are
## un OCOL (banda cealalta), deci pilotul care rateaza fereastra alege intre
## „astept" si „ma duc pe alta banda" — cod care testeaza `car.route == 0` si
## cauta pe grupul usilor. Semaforul n-are banda alternativa (brief: „poarta
## cu decizie, nu cu orar" — decizia e a JUCATORULUI, AI-ul n-o are), deci
## arborele de decizie e mai simplu: gaseste cel mai apropiat semafor din
## fata, intreaba daca va fi rosu la sosire, si daca da, franeaza pana la
## linie si asteapta. Un al doilea camp (`_signal_block_m`), nu acelasi ca
## usa, ca cititorul sa vada dintr-o privire ca sunt DOUA mecanisme, nu unul
## impartit prin steaguri.
## Runda 3, punctul 2: coordonatorul a cerut sa aleg intre (a) un prag care
## scaleaza cu numarul de masini oprite in zona, sau (b) o zona de
## CONSTIENTIZARE mai lata (120 m) cu franare pe decelerarea normala a AI-ului.
## Aleg (b): e mai simplu de verificat (o singura cifra, nu un numarator live
## de masini) si mai robust — franarea proportionala de mai jos
## (`-(speed-target)/6.0`) deja scaleaza distanta de franare cu viteza, deci o
## zona mai lata inseamna doar ca AI-ul incepe sa reactioneze mai devreme, nu
## ca matematica de franare se schimba. Runda 2 folosea 40 m cu `red_hold`=18s
## (fata de 12s in runda 1) fara sa creasca — pe pista lunga (runda 3, ~2000m)
## masinile ajung la semafor cu viteza de croaziera mult mai mare (drepte
## lungi), deci 40 m insemna sub 2s de reactie la 25+ m/s. 120 m da ~5s la
## aceeasi viteza, comparabil cu DOOR_REACH_M (120m) de la usa de piatra.
const SIGNAL_BRAKE_M: float = 120.0
## Runda 2 (Fiordland): pe asfalt UD, distanta de franare declarata mai sus
## nu ajunge — e calibrata pe grip de uscat. Coordonatorul a diagnosticat
## corect: `RainCycle` uda TOT drumul (`Track.is_wet_at` intoarce true peste
## tot cat `rain_wet` e pornit), inclusiv urcarea de 7% spre linia de oprire de
## la portalul de est, iar AI-ul franeaza cu aceeasi distanta ca pe uscat si
## aluneca in coada — masurat: 11 repuneri langa semafor pe 16 seed-uri uscate
## fata de 3 pe linia de baza, si 16-33 blocaje/seed cu ploaia fortata.
## Fix: distanta de reactie se INMULTESTE cu 1.5 cand drumul de sub masina e
## ud — `track.is_wet_at(frac)` e informatie pe care un sofer o vede (asfaltul
## lucios, cauciucul care nu mai muscă), deci ramane "AI onest": nu i se da
## niciun bit despre semafor sau despre ciclul ploii, doar aceeasi citire de
## suprafata pe care o foloseste deja `route_is_wet` pentru viteza-tinta.
## Nimic altceva nu se schimba in franare — nici franarea proportionala, nici
## coada, nici pragurile semaforului insusi.
const SIGNAL_BRAKE_WET_FACTOR: float = 1.5
## Unde se opreste botul fata de linia de oprire (TunnelSignalHazard.
## ai_decision_point() e deja "linia, cu marja inapoi" — aici mai punem doar
## jumatate de lungime de masina, ca botul sa nu treaca de ea).
const SIGNAL_STOP_M: float = 2.0
## Cat de repede pleaca dupa ce prinde verde: fara isteric la volan (accelerare
## normala), dar fara nicio ezitare — franarea de mai sus il tine deja oprit
## EXACT la linie, deci "plecarea" e doar gazul normal din codul de pedale.
##
## Marja de "scurgere" a franarii: cat de mult sub linie (m) mai conteaza
## masina blocata de semafor, DACA e inca rosu. Franarea `target -> 0` e
## asimptotica, nu instanta — o masina mai are 2-4 m/s de elan exact cand
## indexul ei trece punctul de decizie. Masurat cu tools/probe_fiord_semafor.gd:
## fara marja, 2-8 treceri-pe-rosu pe 150s cu 1-2s de rosu inca ramas (nu
## coincidenta de esantionare — vezi RED_EDGE_S din sonda, care le desparte).
const SIGNAL_STOP_LEAK_M: float = 4.0
## Runda 2, punctul 3 (coada): cat spatiu se lasa fata de mașina OPRITA din
## fata, in coada de la semafor. Coordonatorul a diagnosticat corect ca
## presiunea de coada (nu franarea proprie) era sursa scurgerii peste linie
## masurate mai sus — cu 8 masini pe o banda de 7 m, fara nicio notiune de
## "cine e in fata mea si s-a oprit", fiecare AI tintea DOAR linia, iar
## mașina din spate (care nu vede coada, doar linia) intra in cea din fata.
const SIGNAL_QUEUE_GAP_M: float = 5.0
## Sub cat de mare viteza se considera o masina "oprita" pentru scopul cozii
## (nu 0 exact — fizica tremura langa zero).
const SIGNAL_QUEUE_STOPPED_SPEED: float = 1.0

## Reproiectare (banda de autocar, brief `docs/track_briefs/fiordland.md` §3
## „optiunea 0", 22 sep 2026): dupa 4 runde esuate cu OPRIREA completa a unei
## flote de 8 AI la o singura banda (coada se scurgea peste linie, 11 treceri
## pe rosu pe 16 seed-uri — vezi istoricul in TunnelSignalHazard), gimmick-ul
## devine banda de autocar FARA oprire. `TunnelSignalHazard.mode == LANE`
## (implicit) inlocuieste TOT blocul SIGNAL_BRAKE_M/SIGNAL_STOP_M/coada de mai
## sus cu o singura regula: cat lampa e rosie ("autocar in tunel sau intra in
## <= clear_hold s"), AI-ul tine banda DREAPTA in zona tunelului — nu franeaza,
## nu se opreste, nu face coada. `mode == STOP` (vechi) ramane pe codul de mai
## sus, nefolosit pe pistele noi, pastrat pentru sonde de regresie.
##
## De ce nu se reutilizeaza `_fireball_line`/`_span_line` direct: ambele
## intorc un OFSET FIX derivat din geometria hazardului lor (gura gheizerului,
## poarta rotativa); aici tinta e o BANDA (jumatate de sosea), nu un punct, iar
## decizia depinde de `is_red()`, nu de o faza calculata local — mai simplu sa
## se scrie separat decat sa se generalizeze tiparul pentru un singur hazard.
##
## Zona in care se aplica REGULA: de la SIGNAL_LANE_REACH_M inainte de linia
## de oprire (portalul de est) pana la capatul tunelului (portalul de vest,
## `tunnel_length` mai departe) — brief: „de la AI_REACH_M inainte de
## portalul de est pana la portalul de vest".
##
## NU se foloseste `TunnelSignalHazard.AI_REACH_M` (130 m) direct — mult mai
## mare aici, dupa masuratori repetate cu sonda pe Track16 (tunelul e UD
## permanent, `custom_wet_ranges` — grip lateral redus, acelasi motiv pentru
## care franarea veche avea SIGNAL_BRAKE_WET_FACTOR): la 130 m, si chiar la
## 250 m, o masina care intra in zona aproape de axa nu reuseste sa convearga
## fizic la tinta pana la portalul de vest — masurat, acelasi seed, run
## repetat: uneori converge curat (Kai: -2.0 -> +3.0 in 40 m), alteori ramane
## „lipita" de axa (-0.1..+0.3 m) pe zeci de metri, cu semnul comandat corect
## (`line_out`) dar pozitia REALA neschimbata — semn de grip limitat pe
## asfaltul ud, nu de logica gresita (ProbeRace documenteaza chiar el
## nedeterminismul fizicii intre rulari identice). Zona larga (350 m,
## aproape 1/6 din pista) da orice masina destul drum sa convearga chiar si
## in cel mai lent caz observat.
const SIGNAL_LANE_REACH_M: float = 350.0
## Cat de aproape de intrarea in zona se face tranzitia liniei (m): scurt
## dinadins — regula trebuie sa fie STRICTA (veto „AI onest": 0 masini pe
## banda stanga pe rosu), nu o preferinta care se instaleaza incet pe toata
## zona. O tranzitie prea lunga ar lasa AI-ul in banda gresita chiar la
## intrarea in tunel daca rosul apare chiar cand masina trece de punctul de
## decizie.
const SIGNAL_LANE_EASE_M: float = 12.0
## Centrul benzii DREPTE (m fata de axa, semn ca `side_at`: pozitiv = dreapta
## sensului de mers).
##
## Runda 3 (geometrie, coordonator): tunelul a crescut la semilatime 4.5
## (9 m). Citirea corecta a rundei 2 — masurat, regula de banda era ACTIVA
## in 100% din ejectari si vitezele (42-59 m/s) sunt de coliziune bruta, nu
## de sincronizare: cu autocarul (3.6 m) la -2.0 si masina (2.2 m) la +1.5
## pe un tunel de 8 m, marginile lor erau la doar 0.6 m distanta — orice
## clatinare pe asfalt ud (custom_wet_ranges) insemna contact cu un corp
## CINEMATIC (masa infinita, memoria `corp-cinematic-aparut-in-masina`):
## depenetrare violenta, nu o eroare de linie. Fixul e marja, nu regula.
## +2.0 acum (ocupa +0.9..+3.1 cu semilatimea masinii ~1.1 m) fata de
## autocarul la -2.4 (ocupa -3.9..-0.9): 1.8 m intre ele, de trei ori
## marja veche (0.6 m).
const SIGNAL_RIGHT_LANE_M: float = 2.0

var track: Track
## Cat de bine conduce (issue #682): marja in viraj, linia, turbo, drift,
## scurtatura, depasirea, greselile. Implicit = AI-ul de dinainte de niveluri,
## bit cu bit. `Race._spawn_cars` il pune din `AiSkill.for_race()`.
var skill: AiSkill = AiSkill.implicit()
## Greselile vizibile (`AiSkill.mistake_chance`): zarul lor e PROPRIU, separat
## de rng-ul cursei, ca un nivel cu greseli sa nu mute zarurile celorlalti
## (linia, scurtatura, rocket start-ul, `speed_scale`) — aceeasi grila pe
## acelasi seed la orice nivel. Nul cand nivelul nu greseste.
var _mistake_rng: RandomNumberGenerator = null
## Virajul curent a fost deja „judecat" (zarul de greseala s-a dat).
var _corner_armed: bool = true
## Greseala in curs: 0 niciuna, 1 franare tarzie, 2 linie ratata.
var _mistake_kind: int = 0
## Cat mai tine franarea tarzie (s).
var _mistake_left: float = 0.0
## Doar pentru sonde: cate greseli a facut, pe tipuri [tarzie, linie].
var mistakes_done: Array[int] = [0, 0]

## ZARUL DE NIVEL (`AiSkill.hazard_dice` / `shortcut_dice`): un zar cu 6 fete,
## dat o data per TRECERE pe langa un hazard si o data per APROPIERE de o furca.
## Are rng PROPRIU, din acelasi motiv ca `_mistake_rng`: un nivel cu zar nu muta
## zarurile cursei (grila, linia, rocket start-ul raman aceleasi pe acelasi seed).
## Nul pe profilul implicit, care nu da cu zarul deloc.
var _dice_rng: RandomNumberGenerator = null
## Ceasul zarului (s de `update`): o „trecere" = cat timp hazardul e intrebat
## fara o pauza mai lunga de DICE_PASS_GAP_S. Asa nu trebuie ca fiecare hazard
## sa-si anunte singur „am trecut": cine n-a mai fost intrebat 3 s a fost lasat
## in urma, iar la turul urmator zarul se da din nou.
var _dice_now: float = 0.0
const DICE_PASS_GAP_S: float = 3.0
## Per hazard (cheie: instance id): verdictul trecerii curente (true = il
## citeste) si cand a fost intrebat ultima oara.
var _haz_reads: Dictionary = {}
var _haz_asked: Dictionary = {}
## Cand a fost ultima oara in raza unei furci (acelasi tipar de „trecere").
var _fork_asked: float = -INF
var _dice_hooked: bool = false
## Doar pentru sonde: zarurile date (1-6), in ordine, pe fiecare fel.
var hazard_rolls: Array[int] = []
var shortcut_rolls: Array[int] = []
## Linia "de personalitate" a pilotului: fiecare are alt culoar preferat pe
## portiunile drepte. Peste ea se adauga tragerea spre interiorul virajului.
var line_offset: float = 0.0
## Toate masinile din cursa (referinta partajata la lista din race.gd), ca
## pilotul sa vada cine ii sta in fata. Goala in sondele care nu o dau — atunci
## depasirea pur si simplu nu se activeaza.
var traffic: Array[Car] = []

var _steer: float = 0.0
var _throttle: float = 1.0
var _drift: bool = false
var _turbo: bool = false

var _stall_time: float = 0.0
var _last_index: int = -1
## Ruta pe care se stia masina la ultima masuratoare de progres.
var _last_route: int = 0
## Ia sau nu scurtatura, decis o data pe cursa.
##
## Nu toti o iau, si asta e chiar poanta: principiul 5 din CLAUDE.md cere AI
## ONEST — variatie prin LINII diferite, nu prin viteza trisata. O bifurcatie
## pe care jumatate din pluton o alege altfel produce depasiri reale, fara sa
## dea nimanui un avantaj artificial.
var prefers_shortcut: bool = false
var _progress_m: float = 0.0
var _progress_timer: float = 0.0
## Metri pana la o usa de piatra care VA FI inchisa cand ajungem la ea, pe
## banda pe care suntem. INF = nicio usa in fata (sau usa deschisa la sosire).
var _door_block_m: float = INF
## Indexul de traseu al fiecarei usi, pe ruta 0 — scanare completa o data,
## nu per cadru (cheie: instance id).
var _door_index: Dictionary = {}
var _crossing_block_m: float = INF
var _crossing_index: Dictionary = {}
var _crossing_node: SlidingHazard = null
var _crossing_side: float = 0.0
## Indexul pe BUCLA PRINCIPALA al furcii fiecarui torent (cheie: instance
## id) — scanare completa o data, ca la usi/semafoare.
var _torrent_index: Dictionary = {}
## Semnul lateral (fata de axa buclei principale, la furca) pe care se
## departeaza banda torentului — vezi `_torrent_lane_keep`. Cheie: instance
## id, calculat o data (geometria furcii nu se schimba in timpul cursei).
var _torrent_side_sign: Dictionary = {}
## Metri pana la semaforul din fata care VA FI rosu cand ajungem la linia de
## oprire. INF = niciunul in raza de decizie, sau va fi verde la sosire.
var _signal_block_m: float = INF
## Indexul de traseu al fiecarui semafor gasit (ca la usi: scanat o data per
## instanta, cheie = instance id).
var _signal_index: Dictionary = {}
## Camionul care vine din FATA (`BusHazard.ai_reads_lane`, Carrara): cat de
## departe (m, pe axa) se citeste corpul VIZIBIL al camionului. Un om il vede de
## la 50-100 m pe rampa (brief §2.0); la ~30 m/s inchiderea cu camionul e de
## ~38 m/s, deci 90 m = ~2.4 s.
static var bus_reach_m: float = 90.0
## Distanta in linie dreapta (m) de la care se vede camionul peste gol (terasa de sus -> cea de jos) ...
static var bus_sight_m: float = 110.0
## Cat de mult trage tinta spre marginea opusa camionului cand virajul e strans (0 = deloc, 2 = complet la severitate 0.5).
static var bus_corner_hug: float = 2.0
## ... cu conditia sa nu fie mai departe de atat PE AXA (ca sa nu citeasca un camion din alta zona a pistei).
const BUS_FAR_ALONG_M: float = 260.0
## Dupa ce centrul camionului a trecut de noi cu atatia metri, linia se desface.
const BUS_PASSED_M: float = 9.0
## Cat de repede (1/s) se instaleaza / se desface banda opusa camionului.
static var bus_blend_rate: float = 1.8
## Jumatatea latimii masinii pentru calculul culoarului liber + marja.
const BUS_CAR_HALF_M: float = 1.1
static var bus_margin_m: float = 0.35
## Reducere MODERATA de viteza in ac (fractia vitezei-tinta) cat banda opusa e
## instalata: nu franare in coada, doar ridicat piciorul in viraj strans.
static var bus_corner_speed: float = 1.0
## Fara derapaj / turbo cat banda opusa camionului e instalata (blend > 0.3).
static var bus_no_drift: bool = true
var _bus_best_blend: float = 0.0
var _bus_idx: Dictionary = {}
var _bus_blend: Dictionary = {}
var _bus_latched: Dictionary = {}
var _bus_tline: Dictionary = {}
## Partea aleasa pentru un corp care merge in sensul cursei (`ai_same_direction`),
## fixata la prima citire: +1 dreapta, -1 stanga.
var _bus_side: Dictionary = {}
## Lateralul tramvaiului la tick-ul trecut (cheie = instance id), ca sa se vada
## INCOTRO se muta pe latime (intra pe ax dintr-o strada laterala).
var _bus_prev_tl: Dictionary = {}
## Ruta pe care s-a citit ultima oara fiecare corp (doar `ai_same_direction`): la trecerea de pe
## scurtatura pe bucla (gura serpentinelor SF, tramvaiul 2) indexul, lateralul si partea aleasa
## erau in coordonatele RUTEI VECHI, deci masina isi schimba brusc partea si intra in coada lui.
var _bus_route: Dictionary = {}
## Comutator de sonda pentru resetarea de mai sus (A/B in tools/probe_sf_watch.gd).
static var bus_reset_on_route: bool = true
## Pe cate secunde inainte se rezerva drumul lateral al unui corp care intra
## pe ax sau iese de pe el (doar `ai_same_direction`).
const BUS_LAT_LOOKAHEAD_S: float = 1.5
var _bus_speed_scale: float = 1.0
var _bus_trace: bool = OS.get_environment("BUS_TRACE") == "1"
var _exc_trace: bool = OS.get_environment("EXC_TRACE") == "1"

## Excavatorul (`ExcavatorHazard.ai_dice`, Carrara): la apropiere AI-ul da cu
## zarul O DATA PER TRECERE — 1-3 ocoleste pe banda libera, 4-6 trece pe sub brat
## si ii asuma riscul, ca jucatorul. Zarul E decizia, nu informatia: AI-ul nu
## citeste faza bratului. Sasiul (mereu solid) se ocoleste in ambele cazuri.
const EXC_REACH_M: float = 120.0
const EXC_PASSED_M: float = 14.0
const EXC_BLEND_RATE: float = 1.5
const EXC_MARGIN_M: float = 0.4
var _exc_info: Dictionary = {}
var _exc_choice: Dictionary = {}
var _exc_blend: Dictionary = {}
var _exc_rng: RandomNumberGenerator = null
## Blocat de bratul coborat (ramura 4-6 a zarului): masina ASTEAPTA la brat, nu face marsarier — ca la usa de
## piatra / semafor (`_watch_progress` reseteaza ferestrele). Fara asta, deblocarea dadea marsarier virat spre
## berma si masina ramanea cocotata pe ea (ProbeCarrara pe Track23: 6 din 7 repuneri la brat). Plafon de timp:
## o asteptare care depaseste o faza de brat (3.2 s) + marja trece la deblocarea obisnuita.
const EXC_WAIT_CAP_S: float = 5.0
var _exc_hold: bool = false
var _exc_hold_time: float = 0.0
## Zarurile date, pentru sonde: [rezultat 1-6, ...] in ordinea trecerilor.
var dice_log: Array[int] = []
## „Renunta dupa o asteptare": o masina care a dat 4-6 si sta aproape oprita in fata bratului (sau in coloana
## din spatele altei masini, pana la EXC_WAIT_ZONE_M) cumuleaza timp; la EXC_GIVE_UP_S pierde pariul si ia
## banda libera pana la sfarsitul trecerii. Nu citeste faza bratului (fara informatie ascunsa).
## 3.5 s = o faza inchisa a bratului (3.2 s) + marja: oricine a asteptat o faza completa a vazut pariul pierdut.
const EXC_GIVE_UP_S: float = 3.5
const EXC_WAIT_ZONE_M: float = 30.0
var _exc_wait: Dictionary = {}
## Doar pentru sonde: per renuntare {t (s fizice de la start), pilot, along, key}.
var give_up_log: Array[Dictionary] = []
## Doar pentru sonde: `false` = AI-ul ignora tubul (garda trebuie sa prinda
## contacte cu el — altfel nu e armata).
var reads_shishi: bool = true
## Per tub (cheie: instance id): indexul de pista, semnul lateral al pivotului,
## angajamentul pe banda exterioara si cat de instalata e linia (0..1).
var _shishi_index: Dictionary = {}
var _shishi_sign: Dictionary = {}
var _shishi_latched: Dictionary = {}
var _shishi_blend: Dictionary = {}
## Doar pentru sonde: `false` = AI-ul ignora daruma-otoshi (garda trebuie sa prinda
## contacte cu discul — altfel nu e armata).
var reads_daruma: bool = true
## La fel pentru carul de festival (`gion_matsuri_hazard.gd`): `false` = AI-ul il ignora
## (garda trebuie sa prinda contacte cu el). Citeste prin aceeasi cale ca daruma.
var reads_gion: bool = true
## Per daruma (cheie: instance id): indexul de pista si decizia luata la intrarea in
## raza — {lift: bool, clear_at: float (ceas propriu, s)}.
var _daruma_index: Dictionary = {}
var _daruma_state: Dictionary = {}
var _daruma_now: float = 0.0
## Doar pentru sonde: `false` = AI-ul ignora leul shishimai (garda trebuie sa prinda
## contacte cu el — altfel nu e armata).
var reads_shishimai: bool = true
## Per leu (cheie: instance id): indexul de pista, semnul lateral al lui +X local fata
## de dreapta soselei, banda aleasa (m, + = dreapta), cat de instalata e (0..1) si
## timpul pana la urmatoarea re-evaluare (s).
var _shishimai_index: Dictionary = {}
var _shishimai_sign: Dictionary = {}
var _shishimai_lane: Dictionary = {}
var _shishimai_blend: Dictionary = {}
var _shishimai_timer: Dictionary = {}
var _unstick_timer: float = 0.0
var _unstick_reversing: bool = false
var _unstick_steer: float = 0.0
var _attempts: int = 0
## Masina pe care o ocolim acum si partea aleasa (-1 stanga, +1 dreapta).
## Tinem minte ALEGEREA per blocaj: fara histereza, un autobuz pe axa ar face
## urmaritorul sa penduleze stanga-dreapta la fiecare centimetru de deriva.
var _avoid_car: Car = null
var _avoid_side: float = 0.0
## Perechea de gheizere pe care o traversam acum si culoarul ales pentru ea.
##
## Se tine minte din acelasi motiv ca `_avoid_car`: fara angajament, pilotul
## pendula. Masurat pe ProbeRace, doua cadre consecutive cereau side=-1 si
## side=+1 (perechea cea mai apropiata se schimba, si fiecare are alta faza),
## deci masina smucea stanga-dreapta in loc sa treaca prin culoarul liber.
var _fb_pair: Node = null
var _fb_side: float = 0.0
## Pentru sonde: linia finala a cadrului (fractie din semilatime, + = dreapta), dupa toate regulile.
var probe_line: float = 0.0
## Plafonul de viteza cat pilotul e inca pe partea care arde a unui hazard de foc care il cere
## (`FireStatueHazard.ai_wrong_side_speed`). INF = fara plafon. Vezi `_fireball_line`.
var _fb_speed_cap: float = INF
## Indexul de traseu al fiecarui hazard din grup, per ruta: vezi `_fb_index_of`.
var _fb_idx: Dictionary = {}
## Pasajul rotativ pe care suntem angajati acum, si pe ce parte l-am luat.
## Se tine minte din acelasi motiv ca `_fb_pair`: raspunsul „deschis / inchis"
## chiar se schimba sub masina (rotatia tine 4 s), iar un culoar ales si tinut
## bate unul recalculat impecabil in fiecare cadru si niciodata urmat.
var _span_node: Node = null
var _span_side: float = 0.0

## Muchia fara parapet (`Track.ai_drop_edges`, fantana din Jodhpur): limitele
## liniei pe cadrul curent, in aceleasi fractii ca `line`. In afara unei
## muchii declarate sunt exact ±LINE_MAX, deci tot ce le citeste (inclusiv
## `_avoid_line`) face ce facea inainte — bit cu bit, pe orice alta pista.
var _line_lo: float = -LINE_MAX
var _line_hi: float = LINE_MAX
## Latura muchiei (-1 stanga, +1 dreapta, 0 = nicio muchie aici).
var _drop_side: float = 0.0
## Cat de departe in fata/spate (m, pe directia masinii) e „alaturi" pentru
## regula de a nu inchide usa (`_drop_alongside`): o lungime de caroserie si
## ceva — cine e la 8 m in fata se ocoleste cu `_avoid_line`, nu se striveste.
const DROP_ALONGSIDE_M: float = 6.5
## Cat din viteza-tinta ramane intr-un viraj plin cu muchia pe EXTERIOR.
const DROP_OUTSIDE_SPEED: float = 0.8
## Marginea (m, de la marginea asfaltului la axa masinii) pe partea OPUSA
## muchiei, in zona declarata: o caroserie si ceva.
const DROP_FAR_MARGIN_M: float = 1.4

func configure(race_track: Track, rng: RandomNumberGenerator,
		cars: Array[Car] = []) -> void:
	track = race_track
	traffic = cars
	line_offset = rng.randf_range(-0.28, 0.28)
	# Cu zar de scurtatura, tragerea de aici e doar starea de pornire (aceeasi
	# sansa, fete / 6): decizia adevarata se da la fiecare furca, vezi
	# `_shortcut_dice_tick`. `rng.randf()` se consuma oricum, ca grila sa fie
	# aceeasi pe acelasi seed la orice nivel.
	var chance := skill.shortcut_chance
	if skill.shortcut_dice > 0:
		chance = float(skill.shortcut_dice) / 6.0
	if race_track != null and race_track.ai_shortcut_chance >= 0.0:
		chance = race_track.ai_shortcut_chance
	prefers_shortcut = rng.randf() < chance
	# Zarul de nivel: ca la greseli, samanta vine din STAREA rng-ului cursei
	# (citirea nu-l avanseaza). Nul pe profilul implicit.
	_dice_rng = null
	_haz_reads.clear()
	_haz_asked.clear()
	_fork_asked = -INF
	if skill.hazard_dice > 0 or skill.shortcut_dice > 0:
		_dice_rng = RandomNumberGenerator.new()
		_dice_rng.seed = hash([rng.state, line_offset, "zar"])
	# Zarul greselilor: din STAREA rng-ului cursei (citirea nu-l avanseaza), deci
	# determinist pe seed, fara sa consume nimic din el.
	_mistake_rng = null
	if skill.mistake_chance > 0.0:
		_mistake_rng = RandomNumberGenerator.new()
		_mistake_rng.seed = hash([rng.state, line_offset])
	# A/B pentru ProbeRace: AI_REACTS=0 stinge reactia la lovituri (nu consuma rng).
	var react_mode := OS.get_environment("AI_REACTS")
	reacts = react_mode != "0"
	# Ablatie pentru ProbeRace: doar clatinarea, sau doar ranchiuna.
	if react_mode == "wobble":
		grudge_s = 0.0
	elif react_mode == "grudge":
		wobble_max = 0.0

func update(delta: float) -> void:
	if track == null or car == null:
		return
	var speed := car.horizontal_speed()
	_react_tick(delta)
	_watch_progress(delta, speed)
	# Ceasul zarului merge si in deblocare: o masina care a stat blocata langa
	# un hazard mai mult de o „trecere" da din nou cu zarul cand porneste.
	_dice_now += delta
	if _unstick_timer > 0.0:
		_drive_unstick(delta)
		return
	_shortcut_dice_tick()

	# --- unde merge drumul ---
	var idx := car.road_index
	var far := track.lookahead_point(idx, _lookahead_far(speed), 0.0, car.route)
	var fwd := -car.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	# unghi cu semn fata de UP: pozitiv = tinta e la stanga = steer pozitiv
	var a_far := _angle_to(fwd, far)
	# 0 pe drept, 1 in virajul cel mai stramt.
	var severity := clampf(
		(absf(a_far) - skill.corner_soft) / (CORNER_HARD - skill.corner_soft), 0.0, 1.0)
	_mistake_tick(severity, delta)

	# --- linia: pe interiorul virajului care vine ---
	# _side_at (deci si lateral_frac) e pozitiv spre DREAPTA soselei, iar un
	# a_far pozitiv inseamna viraj la stanga: interiorul e in sens invers.
	var line := clampf(line_offset - signf(a_far) * severity * _inside_bias(),
		-LINE_MAX, LINE_MAX)
	# Muchie fara parapet (apa fantanii, Jodhpur): linia nu mai merge cu roata
	# pe buza. No-op cand pista nu declara nimic aici (limitele raman ±LINE_MAX).
	_drop_limits(idx, speed)
	line = clampf(line, _line_lo, _line_hi)
	# Sector cu hazard PE AXA (trenul pe sens de pe Baikal): pilotul se tine
	# de margine, pe partea lui de personalitate. Zero peste tot in rest.
	var keep_off := track.lane_bias_at(idx)
	if keep_off > 0.0:
		var side_pref := signf(line_offset) if absf(line_offset) > 0.02 else 1.0
		line = side_pref * maxf(absf(line), keep_off)
	# Blocaj de decor cu o SINGURA fanta (piata din Goreme, Cappadocia POI A):
	# un zid continuu de oale de la -9.0 la +5.6, cu trecerea doar in dreapta.
	#
	# De ce nu se rezolva din `_avoid_line`: aia se uita NUMAI la `traffic`,
	# adica la celelalte masini. Decorul static nu exista pentru ea, deci
	# pilotul isi urma linia de curse drept in zid, tur de tur — 25 de repuneri
	# pe 3 seed-uri, masurat. Si nici `lane_bias_at` nu ajunge: aia da o
	# MARIME si lasa malul pe seama personalitatii, ceea ce e corect pentru
	# trenul de pe Baikal (liber pe amandoua partile) si gresit aici, unde
	# malul ales gresit e zid.
	#
	# Se citeste aici, dar se IMPUNE dupa `_avoid_line` (vezi mai jos): altfel
	# ocolirea unei masini lente muta linia inapoi in zid. Masurat: cu impunerea
	# doar inainte, seed 4 tinea o masina intr-o bucla de 14 repuneri, lovind
	# teancurile la lat 3.1-3.7 m — adica taman unde o dusese ocolirea.
	var forced := track.lane_forced_at(idx)
	if absf(forced) > 0.001:
		line = clampf(forced, -LINE_MAX, LINE_MAX)
	# Gheizerele de foc din craterul Stromboli: culoarul liber se SCHIMBA in
	# timp, deci nu se poate rezolva cu `lane_bias_at` (aia tine pilotul pe o
	# parte FIXA, bun pentru un tren pe axa, inutil aici).
	#
	# Fara asta pilotii intrau direct in coloane. Masurat cu ProbeRace pe felia
	# craterului (0.45-0.50), A/B in acelasi worktree cu gheizerele stinse:
	#   stinse:  21.1 m/s,  0 pereti,  3 repuneri
	#   aprinse: 10.2 m/s, 33 pereti, 53 repuneri, nimeni peste 0.5 tururi
	# Adica exact esecul caruselului: un hazard pe care AI-ul nu-l poate citi
	# devine ambuteiaj. Cu linia de mai jos + gurile departate: 2 pereti, 14
	# repuneri, masini care termina tururi.
	# Ranchiuna (vezi `_grudge_line`): ne asezam langa cel care ne-a lovit, dar
	# INAINTE de regulile de siguranta de mai jos, care au ultimul cuvant.
	line = _grudge_line(idx, line, keep_off, delta)
	line = _fireball_line(speed, line)
	# Pasajul rotativ (Chongqing, brief §2 POI F): la fel ca gheizerele, culoarul
	# liber se schimba IN TIMP — deschis se trece pe axa, inchis pe rampa de
	# serviciu — deci nici aici `lane_bias_at` nu ajuta (aia tine pilotul pe o
	# parte fixa). Vezi `RotatingSpanHazard.ai_safe_side`.
	line = _span_line(speed, line)
	# Cineva mai lent pe culoarul nostru? Linia se muta pe langa el.
	line = _avoid_line(idx, speed, line, keep_off)
	line = _crossing_line(idx, line)
	# Banda de autocar (Fiordland, brief §3 „optiunea 0"): pe rosu, in zona
	# tunelului, banda dreapta e IMPUSA — vine dupa ocolirea de trafic
	# (`_avoid_line`) fiindca e regula de siguranta cu veto, nu o preferinta
	# de linie; o masina care tocmai a inceput sa ocoleasca pe stanga in zona
	# trebuie trasa inapoi pe dreapta, nu invers.
	line = _signal_lane_keep(idx, speed, line)
	# Torentul in pulsuri (Fiordland, scurtatura Chasm): cand blocheaza,
	# linia e trasa ferm spre partea OPUSA benzii chiar la furca — plasa de
	# siguranta impotriva comutarii pe proximitate a lui `Track.resolve_route`
	# (vezi antetul `_torrent_lane_keep`). Vine dupa `_avoid_line`, ca ocolirea
	# unei masini din trafic sa nu impinga linia inapoi spre banda.
	line = _torrent_lane_keep(idx, speed, line)
	# Shishi-odoshi (Kyoto): tubul care bate peste interiorul drumului. NU se
	# franeaza pentru el — doar trece pe banda exterioara (vezi `_shishi_line`).
	line = _shishi_line(idx, speed, line)
	# Shishimai (Kyoto, POI H): leul danseaza lateral peste sosea, dar nu o inchide —
	# ramane mereu un culoar. NU se franeaza: se alege banda libera pe fereastra de
	# sosire (vezi `_shishimai_line`).
	line = _shishimai_line(idx, speed, line)
	# Camionul care vine din fata (Carrara): banda opusa lui. Dupa ocolirea de
	# trafic (regula de siguranta), inainte de culoarul unic care are ultimul cuvant.
	line = _bus_line(idx, speed, line, severity)
	line = _exc_line(idx, line)
	# CULOARUL UNIC are ultimul cuvant. Pe restul pistei ocolirea poate folosi
	# toata latimea; intr-un blocaj cu o singura fanta, orice metru in afara
	# fantei e zid, deci linia se strange inapoi in ea. Fereastra e ingusta
	# (+5.75..+7.00 m masurat la 0.0297), asa ca se lasa doar o toleranta mica
	# in jurul culoarului — destul cat doua masini sa nu se atinga, prea putin
	# cat sa iasa vreuna din fanta.
	if absf(forced) > 0.001:
		var lo := forced - FORCED_SLACK
		var hi := forced + FORCED_SLACK
		line = clampf(line, minf(lo, hi), maxf(lo, hi))
		line = clampf(line, -LINE_MAX, LINE_MAX)
	# Obstacol STATIC pe axa cu trecere pe ambele parti (stalpii salii, Carrara POI D): marginea aleasa
	# ramane podea tare dupa toate ajustarile (ocolire, ranchiuna, camion), nu doar punct de plecare —
	# altfel depasirea muta linia spre axa, adica in stalp. Partea ramane cea pe care e linia acum.
	var floor_off := track.lane_floor_at(idx)
	if floor_off > 0.0:
		var floor_side := signf(line) if absf(line) > 0.01 \
			else (signf(line_offset) if absf(line_offset) > 0.02 else 1.0)
		line = floor_side * clampf(absf(line), floor_off, LINE_MAX)
	line = _alley_gate_line(idx, line)
	# Despartitorul mobil de pe podul rosu (San Francisco 1d): culoarul liber
	# CURENT e regula de siguranta cu veto, dupa ocolire si ranchiuna. No-op pe
	# orice pista fara `MovableMedianHazard.ai_reads_corridor`.
	line = _median_line(idx, speed, line)
	# Muchia fara parapet are ultimul cuvant, dupa ocolire: nici depasirea nu
	# trece pe buza, nici nu inchide usa celui de langa noi spre apa.
	if _drop_side != 0.0:
		line = _drop_alongside(idx, line)
	probe_line = line
	var near := track.lookahead_point(idx, _lookahead_near(speed), line, car.route)
	# Bifurcatia: cine a decis ca o ia, tinteste banda cealalta cat timp cele
	# doua sunt inca lipite. Comutarea propriu-zisa de ruta o face Car, pe
	# proximitate laterala — aici doar ne mutam acolo la timp.
	# `prefers_shortcut` se trage o data pe cursa, dar o scurtatura poate fi
	# INCHISA la un moment dat (limba de lava de pe Stromboli, care creste tur
	# de tur). De-asta se intreaba pista de fiecare data, nu doar la start:
	# fara asta, un AI care a decis la turul 1 "o iau pe scurta" intra in zid
	# la turul 3.
	_door_block_m = _door_closed_ahead(speed)
	_crossing_block_m = _crossing_ahead(speed)
	# Semaforul tunelului: se citeste INDEPENDENT de usa de piatra (nu e o
	# ramura a aceleiasi decizii — sunt doua mecanisme, brief-uri diferite),
	# dar cu ACELASI tipar: distanta pana la linie, sau INF daca drumul e
	# liber la sosire.
	_signal_block_m = _signal_red_ahead(speed)
	var take_branch := prefers_shortcut and car.route == 0 and track.branch_is_open(1) \
		and not _torrent_blocks_branch(speed)
	# Usa de piatra inchisa la sosire: ocolul nu mai e o preferinta, e singurul
	# drum. Vezi DOOR_REACH_M.
	if car.route == 0 and _door_block_m < INF:
		take_branch = true
	_alley_approach = false
	if take_branch:
		var lure := track.branch_lure(car.global_position, _lookahead_near(speed), idx)
		if lure != Vector3.INF:
			near = lure
			# Momit spre o banda cu poarta ingustata: de la capul benzii,
			# tinta e pe axa portii si viteza se plafoneaza (vezi mai jos).
			if track.branch_gate(1) != null:
				var br := track.route_at(1)
				var bi := br.closest_index_global(car.global_position)
				near = _alley_gate_aim_on(1, bi, near)
				if br.dists[bi] <= float(track.branch_gate(1).gate_dist_m):
					_alley_approach = true
	if car.route != 0:
		near = _alley_gate_aim_on(car.route, idx, near)
	base_steer = clampf(_angle_to(fwd, near) * 2.2, -1.0, 1.0)
	# Clatinarea de dupa lovitura se adauga la volan (zero cand nu a fost niciuna).
	_steer = clampf(base_steer + wobble_now, -1.0, 1.0)

	# --- pedale: viteza-tinta din cat de stramt e ce urmeaza ---
	var target := car.max_speed * lerpf(1.0, skill.corner_speed_floor, _brake_severity(severity))
	# Muchie fara parapet pe EXTERIORUL virajului (iesirea din virajul de
	# intrare in fantana, apa pe stanga unui viraj la dreapta): iesirea larga
	# duce spre apa, deci pilotul intra mai incet. Fals peste tot unde nu e
	# declarata o muchie (`_drop_side` = 0).
	if _drop_side != 0.0 and signf(a_far) == _drop_side:
		target *= lerpf(1.0, DROP_OUTSIDE_SPEED, severity)
	# Poarta ingustata a ulicioarei: de la desprinderea benzii pana dupa
	# poarta, cu plafon de viteza — ca sa aiba timp sa se aseze pe axa.
	if _alley_approach:
		target = minf(target, ALLEY_GATE_SPEED)
	# Coloana la poarta ingustata: cine e in spate urmareste masina din fata
	# pe fereastra portii, nu intra peste ea in gol. Vezi ALLEY_FOLLOW_*.
	var gate_follow := _alley_gate_follow(idx)
	_gate_hold = gate_follow < 1.0
	if gate_follow < INF:
		target = minf(target, gate_follow)
	# Pe banda uda ridica piciorul, ca un sofer.
	#
	# Fara asta AI-ul intra pe bancul de nisip cu viteza de asfalt, aluneca si
	# iese in apa: masurat, 27% din timp in afara soselei si tururile scadeau de
	# la 2.5 la 1.6. Nu era o problema de fizica — grip-ul taiat isi facea exact
	# treaba — ci de sofer care nu se uita la suprafata.
	if track.route_is_wet(car.route):
		target *= WET_SPEED_FACTOR
	# Usa inchisa in fata, fara ocol la indemana: opreste si asteapta sa se
	# deschida. Vezi DOOR_BRAKE_M.
	var door_wait := _door_block_m < DOOR_BRAKE_M
	# Rosu la sosire: franeaza si opreste EXACT la linie — brief §3, "AI
	# onest si semaforul": niciun AI nu trece pe rosu, indiferent de cat de
	# mult ar castiga jucatorul trecand. Vezi SIGNAL_BRAKE_M/SIGNAL_STOP_M.
	#
	# Runda 2 (Fiordland): pe ud, fereastra de reactie se largeste cu
	# SIGNAL_BRAKE_WET_FACTOR — vezi comentariul de la constanta. Se citeste
	# UD la pozitia CURENTA a masinii (`idx`), nu la linia de oprire: un sofer
	# simte asfaltul de sub el acum, nu ghiceste starea de la 100 m in fata.
	var signal_brake_m := SIGNAL_BRAKE_M
	if track.is_wet_at(track.frac_at(idx, car.route)):
		signal_brake_m *= SIGNAL_BRAKE_WET_FACTOR
	var signal_wait := _signal_block_m < signal_brake_m
	if signal_wait:
		var stop_m := maxf(_signal_block_m - SIGNAL_STOP_M, 0.0)
		# Runda 2, punctul 3: coada. Fara asta fiecare AI tintea DOAR linia —
		# cel din spate accelera spre linie exact cand cel din fata era deja
		# oprit langa ea, si-l impingea peste ea (diagnosticul coordonatorului
		# pentru cele 43-72 contacte/150s masurate initial).
		stop_m = minf(stop_m, _signal_queue_gap(idx))
		target = minf(target, stop_m * 1.2)
	if door_wait:
		target = minf(target, maxf(_door_block_m - DOOR_STOP_M, 0.0) * 1.2)
	if _crossing_block_m < CROSSING_BRAKE_M:
		target = minf(target, CROSSING_CAP_MS)
	# Daruma-otoshi (Kyoto): discul traverseaza TOATA soseaua, deci nu exista banda
	# libera — se scapa prin timing. Ridic piciorul ca sa trec DUPA disc (niciodata
	# pana la oprire: plafonul are podea), sau trec inainte de lovitura.
	target = minf(target, _daruma_cap(idx, speed))
	# Statuile de foc (Angkor): pe partea care arde, cu statuia aproape — vezi `_fireball_line`.
	target = minf(target, _fb_speed_cap)
	# Zid de praf (Monument Valley, HaboobHazard): in miezul lui un sofer prudent
	# ridica piciorul cu ~10%. Fara viteza trisata si fara vedere speciala — vezi
	# `speed_zone_scale`.
	var zone_scale := speed_zone_scale()
	target *= zone_scale
	target *= _bus_speed_scale
	# In zona de prudenta banda de toleranta de 6% dispare: viteza reala a masinilor
	# sta sub `max_speed` (drag), deci cu banda tinta redusa cu 10% nu ar fi
	# frant niciodata (masurat pe ProbeHaboob: -2,6% fata de -10% cerut).
	var brake_band := 1.0 if zone_scale < 0.999 else 1.06
	if speed > target * brake_band:
		# Franare proportionala cu depasirea, nu o smucitura fixa.
		_throttle = clampf(-(speed - target) / 6.0, -1.0, -0.15)
	else:
		_throttle = 1.0
	# Cat de tare apasa pe drept (`AiSkill.straight_speed`): peste o parte din
	# viteza de varf a masinii lui, ridica piciorul. Nu pe turbo (fara gaz,
	# turbo-ul nu impinge) si nu pe profilul implicit (1.0). Nici in elanul unei
	# sarituri: acolo apasa tot, ca sa treaca golul (vezi `_jump_run_up`).
	if skill.straight_speed < 1.0 and _throttle > 0.0 and not car.is_boosting \
			and speed > car.max_speed * car.speed_scale * skill.straight_speed \
			and not _jump_run_up(idx):
		_throttle = 0.0
	# Oprit in fata usii: nici gaz, nici marsarier. Fara ramura asta, tinta
	# zero ar da `_throttle = -0.15` la nesfarsit si masina ar da inapoi pana
	# in pluton.
	if door_wait and target < 1.0 and speed < 2.0:
		_throttle = 0.0
	# Oprit in spatele celui blocat in poarta ingustata: la fel.
	if _gate_hold and speed < 2.0:
		_throttle = 0.0
	# Oprit la linia de oprire: nici gaz, nici marsarier, exact ca la usa —
	# altfel tinta zero ar franeaza la nesfarsit spre spate in pluton.
	if signal_wait and target < 1.0 and speed < 2.0:
		_throttle = 0.0

	# --- drift (handbrake) pe viraje sustinute: si vireaza, si umple bara ---
	# Eliberat si cand pilotul CONTRAVOLANEAZA: cu maparea CTR (oct 2026),
	# volanul in sens opus nu mai intoarce masina in drift, doar largeste
	# alunecarea — deci corectia spre exterior nu vine pana nu lasi frana de
	# mana. Exact ce face un om: prinde spatele eliberand butonul. Fara regula
	# asta pilotul statea cu frana trasa si contravolan plin si iesea pe iarba
	# (ProbeRace Track0: offroad 6-13% fata de 0-1% pe main).
	if bus_no_drift and _bus_best_blend > 0.3:
		# Camion din fata in banda opusa: linia curata conteaza mai mult decat
		# umplerea barei; derapajul de la iesirea din ac matura masina peste
		# axa (masurat in ProbeCarrara, T3 start).
		_drift = false
	elif not _drift:
		if severity > skill.drift_severity and speed > car.drift_min_speed * 1.2:
			_drift = true
	elif severity < 0.12 or speed < car.drift_min_speed * 0.7 			or (car.is_drifting and _steer * car.drift_dir < -0.15):
		_drift = false

	# --- turbo: pe drept, si oprit inainte de viraj, ca sa nu-l irosim in perete
	if not _turbo:
		# Aprinderea: pe drept (`turbo_corner_cut` 0.25 -> severitate 0). Un pilot
		# care il tine si in viraj il si aprinde in curba — vezi AiSkill.
		if car.turbo_charge > skill.turbo_min_charge \
				and severity <= maxf(skill.turbo_corner_cut - 0.25, 0.0) and _throttle > 0.0 \
				and not (bus_no_drift and _bus_best_blend > 0.3):
			_turbo = true
	elif car.turbo_charge < 0.05 or severity > skill.turbo_corner_cut:
		_turbo = false
	# Un sofer prudent in zid nu arde turbo: altfel tinta redusa nu s-ar vedea in
	# viteza reala (turbo-ul depaseste plafonul).
	if zone_scale < 0.999:
		_turbo = false
	# La fel cat ridica piciorul ca sa treaca pe partea libera a unei statui de foc.
	if _fb_speed_cap < INF:
		_turbo = false

# ------------------------------------------------------------ zarul de nivel

## Un zar cu 6 fete, din rng-ul propriu al zarului de nivel. Samanta de rezerva
## (pilot + linie) e pentru sondele care nu trec prin `configure`.
func _dice() -> RandomNumberGenerator:
	if _dice_rng == null:
		_dice_rng = RandomNumberGenerator.new()
		_dice_rng.seed = hash("zar|%.5f|%s" % [
			line_offset, car.pilot_name if car != null else ""])
	return _dice_rng


func _roll_d6() -> int:
	return _dice().randi_range(1, 6)


## CITESTE pilotul hazardul asta, la trecerea asta? (`AiSkill.hazard_dice`)
##
## Se cheama din fiecare cititor de hazard, in clipa in care hazardul a intrat
## in raza lui de decizie si pilotul ar face ceva pentru el. Prima intrebare a
## unei treceri da cu zarul; raspunsul se TINE pana la sfarsitul trecerii (cat
## timp hazardul e intrebat fara o pauza de DICE_PASS_GAP_S) — fara asta, un
## zar dat in fiecare cadru ar iesi „citeste" in prima zecime de secunda la
## orice nivel. `false` = pilotul trece pe nevazute: cititorul se poarta exact
## ca si cum hazardul n-ar fi acolo, iar ce urmeaza e pariu (poate scapa, poate
## fi lovit), ca la jucatorul care nu s-a uitat.
##
## Profilul implicit (`hazard_dice` 0) raspunde mereu `true`, fara zar si fara
## stare: AI-ul de dinainte de niveluri, bit cu bit.
##
## CE NU INTRA SUB ZAR, dinadins — un zid nu e un pariu, e un zid:
##   - usa de piatra (Cappadocia) si semaforul in modul STOP: inchis = perete;
##   - decorul fix cu o singura fanta / stalpii (`lane_forced_at`,
##     `lane_floor_at`, `lane_bias_at`), muchia fara parapet, poarta ulicioarei;
##   - corpul care merge in SENSUL cursei (tramvaiul SF, `ai_same_direction`):
##     e trafic lent, se depaseste, nu se ghiceste;
##   - despartitorul mobil de pe podul SF (`_median_line`): e parapet intre
##     benzi, se vede si se tine pe partea lui, nu se nimereste;
##   - banda inchisa a unei scurtaturi (`Track.branch_is_open`: lava, vaca);
##   - zonele de prudenta (praful din Monument Valley) si asfaltul ud.
func _reads_hazard(hz: Object) -> bool:
	if skill.hazard_dice <= 0:
		return true
	if not _dice_hooked:
		# Pacalit o data, a doua oara se uita: vezi `_on_dice_respawn`.
		_dice_hooked = true
		if car != null and not car.respawned.is_connected(_on_dice_respawn):
			car.respawned.connect(_on_dice_respawn)
	var key := hz.get_instance_id()
	if not _haz_reads.has(key) \
			or _dice_now - float(_haz_asked[key]) > DICE_PASS_GAP_S:
		var roll := _roll_d6()
		hazard_rolls.append(roll)
		_haz_reads[key] = roll <= skill.hazard_dice
	_haz_asked[key] = _dice_now
	return bool(_haz_reads[key])


## Dupa o repunere, pilotul se uita la hazardele trecerii in curs: cine a
## pariat, a pierdut si a fost repus in fata aceluiasi hazard nu mai intra a
## doua oara pe nevazute. Fara asta, un zar pierdut langa un hazard cu ciclu
## scurt putea tine masina in bucla de repuneri (acelasi verdict „nu citesc",
## aceeasi lovitura). La trecerea urmatoare zarul se da din nou, normal.
##
## Ceasul intrebarii se improspateaza si el: aruncarea + tranzitia de repunere
## pot tine mai mult de DICE_PASS_GAP_S, iar fara asta prima intrebare de dupa
## repunere ar fi „o trecere noua" si ar da iar cu zarul, in fata aceluiasi
## hazard. Hazardele ramase departe in urma nu simt nimic: pana ajunge iar la
## ele, pauza a trecut oricum.
func _on_dice_respawn(_c: Car) -> void:
	for key: int in _haz_reads:
		_haz_reads[key] = true
		_haz_asked[key] = _dice_now


## Zarul de scurtatura (`AiSkill.shortcut_dice`): la fiecare apropiere de o
## furca, pilotul da din nou cu zarul daca o ia. Aceeasi notiune de „trecere"
## ca la hazarde: o apropiere = cat sta in raza furcii, fara pauza.
##
## Schimba doar `prefers_shortcut`; tot restul (banda inchisa, torentul, usa de
## piatra, poarta ingustata) decide exact ca inainte, pe deasupra.
func _shortcut_dice_tick() -> void:
	if skill.shortcut_dice <= 0 or car.route != 0:
		return
	if not track.fork_in_range(car.global_position):
		return
	if _dice_now - _fork_asked > DICE_PASS_GAP_S:
		_roll_shortcut()
	_fork_asked = _dice_now


## O aruncare a zarului de scurtatura: pune `prefers_shortcut`.
func _roll_shortcut() -> void:
	if track != null and track.ai_shortcut_chance >= 0.0:
		# Pista cu sansa proprie (gura ingusta din Jodhpur): sansa ei, nu a
		# nivelului — dar tot per apropiere.
		prefers_shortcut = _dice().randf() < track.ai_shortcut_chance
		return
	var roll := _roll_d6()
	shortcut_rolls.append(roll)
	prefers_shortcut = roll <= skill.shortcut_dice


# --------------------------------------------------------------- depasirea

## Muta linia tinta pe langa cea mai apropiata masina care ne blocheaza
## culoarul. Intoarce linia nemodificata cand drumul e liber.
##
## Decizia se ia mereu fata de linia de BAZA (personalitate + interiorul
## virajului), nu fata de cea deja mutata: baza nu se schimba in timpul
## depasirii, deci nici verdictul "imi sta in drum / nu-mi sta" — fara asta,
## prima mutare reusita ar curata blocajul din propriul test si linia ar
## pendula intre cele doua raspunsuri la 60 Hz.
## Muta linia pe culoarul pe care gheizerul va fi JOS cand ajungem noi acolo.
##
## Intreaba perechea cea mai apropiata din fata cu `ahead` = timpul nostru de
## sosire, nu cu „acum": la 25 m/s, o pereche la 30 m se schimba de doua ori
## pana ajungem. Raspunsul e despre momentul sosirii.
##
## Se aplica doar in raza de decizie a perechii (`AI_REACH_M`) si doar cat timp
## e IN FATA — dupa ce am trecut de ea, linia se intoarce la ce cerea virajul.
## Indexul de traseu al unui hazard din grupul gheizerelor, TINUT MINTE.
##
## `closest_index_global` scaneaza toata curba coapta (1.338 de puncte pe Angkor), iar cititorul
## intreba in fiecare cadru, pentru fiecare hazard din grup: 4 statui x 7 piloti = 28 de scanari
## pe cadru, ~37.000 de distante in GDScript, pentru un raspuns care nu se schimba — hazardele din
## grup stau pe loc. Cheia tine si ruta (indicii sunt per ruta) si pozitia (o sonda care muta
## hazardul primeste un index nou).
func _fb_index_of(g: Node3D) -> int:
	return _static_index_of(g, g.global_position)


## Acelasi cache, pentru orice punct FIX al unui hazard (nu neaparat originea
## lui): poarta pasajului rotativ (`RotatingSpanHazard.ai_decision_point`).
##
## Pasajul a scapat de cache-ul de mai sus si costa, masurat pe Chongqing (11 dec
## 2026, `tools/ProbeHitch.tscn`): pasul de fizica 11,8 ms cu el, 4,8 ms fara —
## ~7 ms pe pas, adica 6 piloti x o scanare a curbei intregi, in fiecare cadru.
func _static_index_of(g: Node3D, pos: Vector3) -> int:
	var per_route: Dictionary = _fb_idx.get_or_add(car.route, {})
	var key := g.get_instance_id()
	var hit: Variant = per_route.get(key)
	if hit != null and (hit[0] as Vector3).distance_squared_to(pos) < 0.01:
		return int(hit[1])
	var idx: int = track.closest_index_global(pos, car.route)
	per_route[key] = [pos, idx]
	return idx


func _fireball_line(speed: float, line: float) -> float:
	_fb_speed_cap = INF
	var geysers := get_tree().get_nodes_in_group(FireballGeyser.AI_GROUP)
	if geysers.is_empty():
		return line
	# Distanta se masoara PE AXA DRUMULUI, nu pe directia botului.
	#
	# Prima versiune folosea `to.dot(-basis.z)` si rata perechile: craterul e o
	# bucla, deci o pereche la 30 m de drum sta mult in lateral fata de unde
	# priveste masina, iar proiectia iesea mica. Masurat pe ProbeRace, pilotul
	# „vedea" gheizerul abia de la 0.2-9.4 m — prea tarziu ca sa mai schimbe
	# culoarul. Pe indici de traseu, 30 m de drum inseamna 30 m de drum si in
	# viraj.
	var n_pts: int = track.route_at(car.route).count()
	var my_idx: int = car.road_index
	var bake: float = track.curve.bake_interval
	# Grupul tine si statuile care scuipa foc (`FireStatueHazard`, Angkor): alta clasa, aceleasi
	# doua intrebari (`safe_side`, `ai_line_offset`), deci acelasi cititor.
	var best: Node3D = null
	var best_d := INF
	var best_reach := FireballGeyser.AI_REACH_M
	for node in geysers:
		var g := node as Node3D
		if g == null or not g.has_method(&"safe_side"):
			continue
		var g_idx: int = _fb_index_of(g)
		var d_idx := g_idx - my_idx
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := float(d_idx) * bake
		# Raza de decizie e a hazardului, daca si-o declara (`FireStatueHazard.ai_reach_m`): un sir
		# de hazarde care alterneaza partile cere privirea pana la urmatorul, nu 34 m ficsi.
		#
		# Raza declarata e in metri REALI pe axa (`_arc_to`), nu in `d_idx * bake_interval`:
		# `bake_interval` e un maxim, pe Angkor punctele coapte stau la 2,0 m, nu la 3,0, deci cei
		# „34 m” ai gheizerelor sunt acolo 22,7 m de drum. Gheizerele raman pe unitatea lor veche
		# (pe ea stau liniile de baza de pe Stromboli). Produsul e mereu >= arcul, deci filtrul
		# ieftin de dinainte nu pierde nimic.
		var reach := FireballGeyser.AI_REACH_M
		if g.has_method(&"ai_reach_m"):
			reach = float(g.call(&"ai_reach_m"))
			if along >= 0.0 and along <= reach * 2.0:
				along = _arc_to(track.route_at(car.route), my_idx, d_idx, bake)
		# Doar ce e in FATA si in raza de decizie.
		if along < 0.0 or along > reach:
			continue
		# Zarul de nivel: perechea asta, la trecerea asta, pe nevazute?
		if not _reads_hazard(g):
			continue
		if along < best_d:
			best_d = along
			best = g
			best_reach = reach
	if best == null:
		_fb_pair = null
		return line
	# Timpul pana ajungem. Cu viteza mica, plafonat: la 2 m/s „sosirea" ar fi
	# peste 15 s si raspunsul ar fi despre alt ciclu.
	var ahead := clampf(best_d / maxf(speed, 6.0), 0.0, 6.0)
	var side := 0.0
	if _fb_pair == best and absf(_fb_side) > 0.01:
		# Deja angajati pe perechea asta: TINEM culoarul ales.
		#
		# Reevaluarea in fiecare cadru era exact bug-ul: la 25 m/s masina
		# strabate raza de decizie in ~1.4 s, adica o treime de ciclu, deci
		# raspunsul „corect" chiar se schimba sub ea. Un culoar ales tarziu si
		# tinut bate unul recalculat impecabil si niciodata urmat.
		side = _fb_side
	else:
		side = float(best.call(&"safe_side", ahead))
		_fb_pair = best
		_fb_side = side
	if absf(side) < 0.01:
		return line
	# Cat de lateral: se DERIVA din geometria perechii, nu se alege (vezi
	# `FireballGeyser.ai_line_offset` — culoarul liber tine de la marginea
	# drumului pana la buza zonei de impact, iar masina sta la mijlocul lui).
	var target := clampf(side * float(best.call(&"ai_line_offset")), -LINE_MAX, LINE_MAX)
	# MUTARE PROGRESIVA, ca la `_avoid_line`: aproape = mutare completa, departe
	# = abia schitata.
	#
	# Prima versiune intorcea `target` direct si a fost masurata ca fiind mai rea
	# decat nimic: la 30 m de gheizer pilotul smucea volanul dintr-o data, iesea
	# de pe sosea si se bloca INAINTE sa ajunga la crater (lat 0.6 m -> 5.8 m ->
	# 12.2 m in trei zecimi de secunda). Numarul lateral era corect; saltul spre
	# el nu.
	# INCA PE PARTEA CARE ARDE: ridica piciorul, daca hazardul o cere.
	#
	# In templul vertical din Angkor statuile stau pe o elice de 26 m raza, iar cele din zid
	# (exteriorul virajului) cer mutarea spre INTERIOR. La 28-30 m/s masina e la limita de
	# aderenta: linia ceruta era +3,1 m si masina ramanea la -1..-2 m, cu gazul la podea si cu
	# turbo-ul aprins (urma din ProbeRace `--angkor-trace`). Linia era corecta; viteza nu-i dadea
	# voie s-o tina. Un om ridica piciorul pana trece pe partea libera — plafonul asta face la fel
	# si cade in clipa in care masina e in culoar.
	if best.has_method(&"ai_wrong_side_speed") and best.has_method(&"ai_clear_lateral"):
		var lat: float = (car.global_position - track.point_at(my_idx, car.route)).dot(
			track.route_at(car.route).side_at(my_idx))
		if lat * side < float(best.call(&"ai_clear_lateral")):
			_fb_speed_cap = float(best.call(&"ai_wrong_side_speed"))
	var t := clampf(1.0 - best_d / FireballGeyser.AI_REACH_M, 0.0, 1.0)
	# Hazardul poate cere mutarea COMPLETA mai devreme (`ai_full_at_m`): intre doua statui de foc de
	# pe parti opuse sunt 42 m, iar masina raspunde la o linie noua in ~1 s — cu rampa care se
	# incheie abia la hazard, pilotul ajungea la el inca pe partea care arde.
	if best.has_method(&"ai_full_at_m"):
		var full_at := float(best.call(&"ai_full_at_m"))
		t = clampf((best_reach - best_d) / maxf(best_reach - full_at, 0.01), 0.0, 1.0)
	return lerpf(line, target, t)



## Muta linia pe culoarul pe care pasajul rotativ va fi TRECABIL cand ajungem
## noi acolo: pe axa cat e deschis, pe rampa de serviciu cat e inchis.
##
## Aceeasi forma ca `_fireball_line`, si din acelasi motiv (vezi
## `RotatingSpanHazard.ai_safe_side` pentru ce s-a masurat fara ea): distanta pe
## AXA DRUMULUI, nu pe directia botului, fiindca nodul e pe o spirala si o
## proiectie pe bot ar raporta metri gresiti exact in curba; intrebarea se pune
## cu timpul nostru de sosire; iar culoarul ales se TINE, nu se recalculeaza.
##
## Mutarea e progresiva ca la gheizere: departe abia schitata, aproape completa.
## Un salt direct pe tinta a fost deja masurat ca fiind mai rau decat nimic pe
## craterul Stromboli — volanul smucit scotea masina de pe sosea inainte sa
## ajunga la hazard.
func _span_line(speed: float, line: float) -> float:
	var spans := get_tree().get_nodes_in_group(RotatingSpanHazard.AI_GROUP)
	if spans.is_empty():
		return line
	var n_pts: int = track.route_at(car.route).count()
	var my_idx: int = car.road_index
	var bake: float = track.curve.bake_interval
	var best: RotatingSpanHazard = null
	var best_d := INF
	for node in spans:
		var sp := node as RotatingSpanHazard
		if sp == null:
			continue
		# Fata de POARTA, nu fata de originea nodului: aia sta la mijlocul
		# golului, cu ~42 m mai in aval decat linia de bariere. Vezi
		# `RotatingSpanHazard.AI_REACH_M`.
		var s_idx: int = _static_index_of(sp, sp.ai_decision_point())
		var d_idx := s_idx - my_idx
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := float(d_idx) * bake
		if along < 0.0 or along > RotatingSpanHazard.AI_REACH_M:
			continue
		if not _reads_hazard(sp):
			continue
		if along < best_d:
			best_d = along
			best = sp
	if best == null:
		_span_node = null
		return line
	var ahead := clampf(best_d / maxf(speed, 6.0), 0.0, 6.0)
	var side := 0.0
	if _span_node == best and absf(_span_side) > 0.01:
		side = _span_side
	else:
		side = best.ai_safe_side(ahead)
		_span_node = best
		_span_side = side
	if absf(side) < 0.01:
		return line
	var target := clampf(side * best.ai_line_offset(), -LINE_MAX, LINE_MAX)
	var t := clampf(1.0 - best_d / RotatingSpanHazard.AI_REACH_M, 0.0, 1.0)
	return lerpf(line, target, t)

## Shishi-odoshi (Kyoto, `shishi_odoshi_hazard.gd`): cat de departe (m) se citeste
## unghiul tubului. La ~20 m/s sunt 7 s — deci tubul se citeste in toata faza
## de umplere, nu doar la lovitura.
const SHISHI_REACH_M: float = 150.0
## Cat de incet presupunem ca ajungem, in cel mai rau caz, la tub (fractie din
## viteza curenta; virajele dinaintea lui il pot incetini). Sosirea e o
## FEREASTRA [rapid, lent], nu un moment (memoria `eta-cu-viteza-curenta-minte-
## pe-banda-cu-viraje`).
const SHISHI_SLOW: float = 0.7
## Cel mai repede ajunge la fractia asta din viteza de croaziera a masinii, iar
## cel mai lent nu coboara sub SLOW_FLOOR din ea (accelereaza pe drum).
const SHISHI_FAST: float = 0.95
const SHISHI_SLOW_FLOOR: float = 0.55
## Cat de repede (1/s) se instaleaza / se desface linia exterioara. Pe 1 s la
## 25 m/s: o mutare de 25 m, nu un smucit.
const SHISHI_BLEND_RATE: float = 1.2
## Dupa tub, cati metri mai tine linia exterioara (lungimea masinii).
const SHISHI_PASSED_M: float = 4.0

## Banda de autocar (Fiordland, brief §3 „optiunea 0" — vezi comentariul de la
## SIGNAL_LANE_EASE_M): cat un TunnelSignalHazard `mode == LANE` e ACTIV
## (rosu ACUM, sau va prinde masina inauntru — vezi `active` mai jos) si masina
## e in ZONA lui (de la SIGNAL_LANE_REACH_M inainte de linia de oprire pana la
## capatul tunelului), linia e IMPUSA pe banda dreapta — brief: „AI-ul care e
## in zona tunelului tine banda dreapta; pe verde (si fara sa-l prinda rosul
## inauntru) are toata latimea".
##
## Runda 2 (coordonator): declansator ANTICIPAT, nu doar `is_red()` chiar
## acum — o masina intrata pe verde chiar inainte sa vina rosul altfel n-ar
## avea niciun motiv sa tina dreapta pana cand lampa CHIAR se schimba, desi un
## sofer care socoteste "ies eu la timp?" ar sti dinainte. `blocks_in(eta)` cu
## eta = timpul pana la PORTALUL DE VEST (nu pana la linie) raspunde exact la
## intrebarea aia, cu acelasi bit pe care il are un om (lampa + viteza
## proprie) — „AI onest", nu informatie in plus.
##
## Regula e STRICTA (veto „AI onest": 0 masini pe banda stanga pe rosu), nu o
## preferinta care se instaleaza treptat ca la gheizere/pasaj — tranzitia
## (`SIGNAL_LANE_EASE_M`) e scurta, doar cat sa nu smuceasca volanul chiar la
## intrarea in zona, nu o ezitare de zeci de metri.
##
## De ce se citeste pe ORICE ruta (fara filtrul `car.route == 0` de la usa de
## piatra): semaforul n-are un ocol pe alta banda — zona lui e chiar drumul
## principal prin tunel, deci se aplica indiferent de ruta curenta.
func _signal_lane_keep(idx: int, speed: float, line: float) -> float:
	var signals := get_tree().get_nodes_in_group(TunnelSignalHazard.AI_GROUP)
	if signals.is_empty():
		return line
	var r := track.route_at(car.route)
	if r == null:
		return line
	var n_pts := r.count()
	var bake: float = track.curve.bake_interval
	for node in signals:
		var sig := node as TunnelSignalHazard
		if sig == null or sig.mode != TunnelSignalHazard.Mode.LANE:
			continue
		var key := sig.get_instance_id()
		if not _signal_index.has(key):
			_signal_index[key] = track.closest_index_global(
				sig.ai_decision_point(), car.route)
		var d_idx: int = int(_signal_index[key]) - idx
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := float(d_idx) * bake
		# Zona: de la SIGNAL_LANE_REACH_M INAINTE de linie (along pozitiv, ne
		# apropiem) pana la capatul tunelului (along negativ pana la
		# -tunnel_length, deja angajati in tunel — semnul lui `along` scade pe
		# masura ce trecem de linie, la fel ca la usa de piatra si la semafor
		# in modul STOP).
		if along > SIGNAL_LANE_REACH_M or along < -sig.tunnel_length:
			continue
		# Zarul de nivel: pilotul care nu se uita la lampa la trecerea asta isi
		# tine linia si pariaza ca nu vine autocarul. Regula stricta de mai jos
		# (0 masini pe stanga pe rosu) ramane a profilului implicit si a celor
		# care au citit lampa.
		if not _reads_hazard(sig):
			continue
		# Runda 2 (coordonator): declansator ANTICIPAT, nu doar reactiv la
		# `is_red()` chiar acum. Un sofer care se apropie de tunel nu se uita
		# doar la lampa in clipa actuala, ci socoteste "daca intru ACUM, ies
		# inainte sa vina rosul?" — exact `blocks_in()`, deja folosit de
		# `_signal_red_ahead` pentru decizia veche de franare, aplicat aici cu
		# ETA pana la PORTALUL DE VEST (capatul tunelului), nu pana la linia de
		# oprire: intrebarea nu e "ajunge rosul la mine", e "ajunge rosul
		# INAUNTRU cat sunt eu acolo". Acelasi bit pe care il are un om (lampa +
		# propria viteza) — „AI onest".
		#
		# Distanta pana la portalul de vest: `along` e distanta pana la LINIE
		# (portalul de est), iar tunelul se intinde pana la `along ==
		# -tunnel_length` — deci distanta ramasa pana la capat e
		# `along + tunnel_length`, valabila si inainte de linie (along > 0,
		# inca n-am intrat) si dupa (along < 0, deja inauntru).
		var dist_to_west := along + sig.tunnel_length
		var eta_west := dist_to_west / maxf(speed, 10.0)
		var active := sig.is_red() or sig.blocks_in(eta_west)
		if not active:
			continue
		var hw: float = track.width_at_index(idx) if car.route == 0 \
			else r.half_width
		# BUG GASIT runda 2 (vezi TunnelSignalHazard.tunnel_half_width):
		# width_at_index() poate raporta semilatimea sectorului DINAINTE
		# (rampa de tranzitie de 30 m se aplica dupa capatul lui, catre
		# half_width GLOBAL) chiar in interiorul tunelului declarat, langa
		# linie -- masurat, `hw=6.5` in loc de 4.0 in tot tunelul. Plafonam
		# cu semilatimea REALA a tunelului, cunoscuta de hazard, nu dedusa
		# din profilul de latime (care ramane corect pentru restul pistei).
		hw = minf(hw, sig.tunnel_half_width)
		hw = maxf(hw, 0.001)
		var target := clampf(SIGNAL_RIGHT_LANE_M / hw, 0.0, LINE_MAX)
		# Tranzitie scurta la INTRAREA in zona (along aproape de
		# SIGNAL_LANE_REACH_M); in restul zonei (inclusiv tot tunelul), linia
		# e ferm pe tinta.
		var t := clampf(
			(SIGNAL_LANE_REACH_M - along) / SIGNAL_LANE_EASE_M, 0.0, 1.0)
		var result := lerpf(line, target, t)
		if OS.get_environment("SIGNAL_LANE_TRACE") == "1":
			var actual_lat := r.side_at(idx).dot(car.global_position - r.baked[r.wrap_index(idx)])
			print("[signal-lane] %s along=%.1f hw=%.2f target=%.3f t=%.2f line_in=%.3f line_out=%.3f actual_lat=%.2f red=%s blocks_in=%.1fs" %
				[car.pilot_name, along, hw, target, t, line, result, actual_lat,
					sig.is_red(), eta_west])
		return result
	return line

## Lungimea de arc (m) de la indexul `idx` la `idx + d_idx` pe ruta `r`, cu semn
## (negativ = punctul e in spatele nostru). Suma segmentelor coapte, nu un
## produs cu `bake_interval`. Dincolo de 600 de pasi intoarce o valoare uriasa:
## apelantul oricum ignora tot ce e mai departe de raza lui.
func _arc_to(r: TrackRoute, idx: int, d_idx: int, bake: float) -> float:
	var steps := absi(d_idx)
	if steps > 600:
		return signf(float(d_idx)) * 1.0e6
	var n := r.count()
	var total := 0.0
	var sgn := 1 if d_idx >= 0 else -1
	var i := idx
	for _k in steps:
		var a: Vector3 = r.baked[((i % n) + n) % n]
		var b: Vector3 = r.baked[(((i + sgn) % n) + n) % n]
		total += a.distance_to(b)
		i += sgn
	return total * float(sgn)


## Shishi-odoshi: cand tubul va bate in fereastra mea de sosire, ma mut pe linia
## exterioara (banda libera de langa pivot). Niciodata frana.
##
## Citeste doar ce vede si un om: unghiul tubului (`blocks_between` pe ceasul lui)
## si propria viteza. Angajamentul se TINE (latch) pana trec de tub — fara el,
## linia ar oscila in clipa in care fereastra de pericol trece pe langa estimare.
func _shishi_line(idx: int, speed: float, line: float) -> float:
	if not reads_shishi:
		return line
	var nodes := get_tree().get_nodes_in_group(ShishiOdoshiHazard.AI_GROUP)
	if nodes.is_empty():
		return line
	var r := track.route_at(car.route)
	if r == null or r.count() == 0:
		return line
	var n_pts := r.count()
	var bake: float = track.curve.bake_interval
	var dt := get_physics_process_delta_time()
	for node in nodes:
		var hz := node as ShishiOdoshiHazard
		if hz == null:
			continue
		var key := hz.get_instance_id()
		if not _shishi_index.has(key):
			var hi := track.closest_index_global(hz.ai_decision_point(), car.route)
			_shishi_index[key] = hi
			_shishi_sign[key] = signf(r.side_at(hi).dot(
				hz.global_transform.basis.x * float(hz.side)))
		var d_idx: int = int(_shishi_index[key]) - idx
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		# Metri REALI pe axa pana la tub, nu `d_idx * bake_interval`: bake_interval
		# e un MAXIM, punctele coapte se indesesc langa nodurile curbei, iar eroarea
		# masurata aici a fost de 16 m din 42 — destul cat sa angajezi banda
		# exterioara cu o secunda prea tarziu.
		var along := _arc_to(r, idx, d_idx, bake)
		var in_zone := along <= SHISHI_REACH_M and along >= -SHISHI_PASSED_M
		# Zarul de nivel: pe nevazute = ca si cum tubul n-ar fi in raza.
		if in_zone and not _reads_hazard(hz):
			in_zone = false
		if not in_zone:
			_shishi_latched.erase(key)
		elif not _shishi_latched.has(key):
			var ahead := maxf(along, 0.0)
			# Sosirea e o FEREASTRA, si viteza de ACUM nu o ancoreaza: la iesirea din
			# viraj masina accelereaza (masurat: un pilot care vedea 15 m/s la 150 m
			# a ajuns cu 33 si s-a angajat pe exterior abia la 42 m — prea tarziu).
			# Un pilot isi stie masina: cel mai repede = viteza ei de croaziera,
			# cel mai lent = o fractie din viteza de acum sau din croaziera.
			var cruise: float = car.max_speed * car.speed_scale
			var eta_fast := ahead / maxf(maxf(speed, cruise * SHISHI_FAST), 10.0)
			var eta_slow := ahead / maxf(maxf(speed * SHISHI_SLOW, cruise * SHISHI_SLOW_FLOOR), 8.0)
			if hz.blocks_between(eta_fast, eta_slow):
				_shishi_latched[key] = true
				if OS.get_environment("SHISHI_TRACE") == "1":
					print("[shishi] %s angajat along=%.1f v=%.1f eta=[%.2f, %.2f] ceas=%.2f" % [car.pilot_name, along, speed, eta_fast, eta_slow, hz.clock()])
		var blend: float = _shishi_blend.get(key, 0.0)
		blend = move_toward(blend,
			1.0 if _shishi_latched.has(key) else 0.0, dt * SHISHI_BLEND_RATE)
		_shishi_blend[key] = blend
		if blend <= 0.0:
			continue
		var hw: float = maxf(track.width_at_index(idx) if car.route == 0 			else r.half_width, 0.001)
		var target := clampf(
			float(_shishi_sign[key]) * absf(hz.ai_safe_lane_m()) / hw,
			-LINE_MAX, LINE_MAX)
		return lerpf(line, target, blend)
	return line


## Camionul care vine din fata (`BusHazard.ai_reads_lane`): AI-ul citeste
## aceleasi lucruri ca un om — POZITIA corpului vizibil (nu faza ascunsa, nu
## ceasul) — si trece pe banda opusa lui pana il depaseste. Tiparul e al lui
## `_shishi_line` / `_signal_lane_keep`: latch + amestec, NICIODATA frana in
## coada (memoria `franare-de-coada-blocaj-reciproc`). In ac se poate ridica
## usor piciorul (`bus_corner_speed`).
##
## Culoarul liber se calculeaza din laterala REALA a camionului la fiecare tick
## (in ac corpul de 8 m inclina si laterala se schimba): intre marginea lui
## interioara (+ semilatimea masinii + marja) si marginea asfaltului.
func _bus_line(idx: int, speed: float, line: float, severity: float) -> float:
	_bus_speed_scale = 1.0
	_bus_best_blend = 0.0
	var buses := get_tree().get_nodes_in_group(BusHazard.AI_GROUP)
	if buses.is_empty():
		return line
	var r := track.route_at(car.route)
	if r == null or r.count() == 0:
		return line
	var n_pts := r.count()
	var bake: float = track.curve.bake_interval
	var dt := get_physics_process_delta_time()
	var best_blend := 0.0
	for node in buses:
		var bus := node as BusHazard
		if bus == null:
			continue
		var key := bus.get_instance_id()
		var target_blend := 0.0
		if bus.ai_same_direction and bus_reset_on_route and int(_bus_route.get(key, car.route)) != car.route:
			_bus_idx.erase(key)
			_bus_side.erase(key)
			_bus_prev_tl.erase(key)
		_bus_route[key] = car.route
		var tline: float = _bus_tline.get(key, 0.0)
		if bus.is_hidden():
			_bus_prev_tl.erase(key)
		else:
			var tp := bus.body_position()
			var bi: int
			if _bus_idx.has(key) and track.is_on_road(int(_bus_idx[key]), tp, car.route):
				bi = track.closest_index(int(_bus_idx[key]), tp, car.route)
			else:
				bi = track.closest_index_global(tp, car.route)
			_bus_idx[key] = bi
			var d_idx := bi - idx
			if d_idx < -n_pts / 2:
				d_idx += n_pts
			elif d_idx > n_pts / 2:
				d_idx -= n_pts
			var along := _arc_to(r, idx, d_idx, bake)
			var rd := r.baked[r.wrap_index(bi + 1)] - r.baked[r.wrap_index(bi)]
			rd.y = 0.0
			var fwd := bus.body_forward()
			fwd.y = 0.0
			var dir_dot := rd.normalized().dot(fwd.normalized()) 				if rd.length_squared() > 1e-6 and fwd.length_squared() > 1e-6 else 0.0
			var oncoming := dir_dot < -0.2
			# Tramvaiul SF merge in SENSUL cursei: il citeste doar daca e in fata
			# (pana trece de el cu BUS_PASSED_M), niciodata un corp ramas in urma.
			if bus.ai_same_direction and dir_dot > 0.2:
				oncoming = true
			var tl := r.side_at(bi).dot(tp - r.baked[r.wrap_index(bi)])
			var hw_t: float = maxf(track.width_at_index(bi) if car.route == 0 				else r.half_width, 0.001)
			var on_road := absf(tl) < hw_t + 1.5
			# Banda ocupata pe latime: corpul acum si unde va fi peste
			# BUS_LAT_LOOKAHEAD_S. Doar in sensul cursei (tramvaiul care intra pe
			# ax din strada laterala ii taie calea masinii care trece pe langa el,
			# masurat: toate contactele erau la intrare); altfel tl_lo = tl_hi = tl.
			var tl_lo := tl
			var tl_hi := tl
			if bus.ai_same_direction:
				var prev_tl: float = _bus_prev_tl.get(key, tl)
				_bus_prev_tl[key] = tl
				var tl_fut := tl + clampf((tl - prev_tl) / maxf(dt, 1e-3), -8.0, 8.0) 					* BUS_LAT_LOOKAHEAD_S
				tl_lo = minf(tl, tl_fut)
				tl_hi = maxf(tl, tl_fut)
			# Vazut: pe axa pana la `bus_reach_m`, SAU in linie dreapta pana la `bus_sight_m` cand mai e de
			# mers pana la el cel mult BUS_FAR_ALONG_M — de pe terasa de sus se vede camionul de pe cea de
			# jos peste gol (brief §2: "il vezi de pe terasa de sus, alegi interiorul acului").
			var planar := Vector2(car.global_position.x - tp.x, car.global_position.z - tp.z).length()
			# `ai_branch_reach_m` > 0 (tramvaiul din gura scurtaturii SF): de pe o ruta SECUNDARA il
			# citeste doar pe atatia metri de drum, fara privirea peste gol — altfel AI-ul din serpentine
			# se aseza pe linia lui inca din ace (masurat: oprit in strat). Pe bucla, ca pana acum.
			# Implicit 0 = valorile globale peste tot.
			var seen := along <= bus_reach_m or (planar <= bus_sight_m and along <= BUS_FAR_ALONG_M)
			if bus.ai_branch_reach_m > 0.0 and car.route != 0:
				seen = along <= bus.ai_branch_reach_m
			# Zarul de nivel se da doar pentru corpul care vine din FATA (pariu pe
			# banda). Cel care merge in sensul cursei e trafic lent: se depaseste
			# mereu, nu se ghiceste — vezi `_reads_hazard`.
			if oncoming and on_road and seen and along >= -BUS_PASSED_M \
					and (bus.ai_same_direction or _reads_hazard(bus)):
				_bus_latched[key] = true
			else:
				_bus_latched.erase(key)
				_bus_side.erase(key)
			if _bus_latched.has(key):
				target_blend = 1.0
				var ext := bus.body_half_width() + bus_margin_m
				# lateral cu semn, + = dreapta. Banda libera e de partea unde
				# ramane mai mult loc intre camion si marginea asfaltului.
				var room_right := hw_t - 0.2 - (tl_hi + ext)
				var room_left := (tl_lo - ext) - (-hw_t + 0.2)
				var side := 1.0 if room_right >= room_left else -1.0
				if bus.ai_same_direction and dir_dot > 0.2:
					# Pe ax locul e egal: fiecare trece pe partea pe care e deja
					# (fata de corp), ca plutonul sa se desparta in doua. Daca acolo
					# nu incape o masina, pe cealalta.
					if not _bus_side.has(key):
						var ci := r.closest_index(idx, car.global_position)
						var car_lat := r.side_at(ci).dot(car.global_position - r.baked[ci])
						var want := 1.0 if car_lat >= tl else -1.0
						var room := room_right if want > 0.0 else room_left
						if room < BUS_CAR_HALF_M * 2.0:
							want = -want
						_bus_side[key] = want
					# Cat e inca IN SPATELE cozii, schimba partea daca tramvaiul i-o
					# inchide (iese spre marginea aceea). Alaturi de el nu: acolo
					# schimbarea ar insemna sa vireze in el.
					var keep := float(_bus_side[key])
					var room_keep := room_right if keep > 0.0 else room_left
					var room_other := room_left if keep > 0.0 else room_right
					if room_keep < BUS_CAR_HALF_M * 2.0 + 0.4 and room_other > room_keep \
							and along > bus.body_half_length() + 4.0:
						keep = -keep
						_bus_side[key] = keep
					side = keep
				var lo: float
				var hi: float
				if side > 0.0:
					lo = tl_hi + ext + BUS_CAR_HALF_M
					hi = hw_t - 0.2 - BUS_CAR_HALF_M
				else:
					hi = tl_lo - ext - BUS_CAR_HALF_M
					lo = -hw_t + 0.2 + BUS_CAR_HALF_M
				var lat := (lo + hi) * 0.5 if lo < hi else (hi if side > 0.0 else lo)
				# In viraj masina aluneca spre exterior (ProbeCarrara pe Track23: tinta +1.9 m, ajunge la
				# -1.3 m la apexul acului), deci tinteste mai spre marginea opusa camionului cand
				# severitatea virajului creste.
				if lo < hi and bus_corner_hug > 0.0:
					var edge := hi - 0.25 if side > 0.0 else lo + 0.25
					lat = lerpf(lat, edge, clampf(severity * bus_corner_hug, 0.0, 1.0))
				tline = clampf(lat / hw_t, -LINE_MAX, LINE_MAX)
				_bus_tline[key] = tline
		var blend: float = _bus_blend.get(key, 0.0)
		blend = move_toward(blend, target_blend, dt * bus_blend_rate)
		_bus_blend[key] = blend
		if _bus_trace and (blend > 0.0 or target_blend > 0.0):
			var bp := bus.body_position()
			var rr := track.route_at(car.route)
			var ci := rr.closest_index(idx, car.global_position)
			print("[bus] f=%d %s blend=%.2f tline=%.2f line=%.2f carlat=%.2f v=%.1f frac=%.3f latched=%s" % [
				Engine.get_physics_frames(), car.pilot_name, blend, tline, line,
				rr.side_at(ci).dot(car.global_position - rr.baked[ci]), speed,
				track.frac_at(idx, car.route), str(_bus_latched.has(key))])
		if blend > 0.0:
			line = lerpf(line, tline, blend)
			best_blend = maxf(best_blend, blend)
	_bus_best_blend = best_blend
	if best_blend > 0.0 and bus_corner_speed < 1.0:
		_bus_speed_scale = lerpf(1.0, bus_corner_speed, best_blend * severity)
	return line


## DESPARTITORUL MOBIL (podul rosu, San Francisco, brief §7 pasul 1d): bariera
## de beton dintre sensuri, mutata pe diagonala de un camion lent
## (`MovableMedianHazard`). Linia se strange in culoarul liber de pe banda
## noastra: intre fata barierei (sau a camionului) si parapetul exterior, cu
## semilatimea masinii + `median_margin_m`.
##
## AI ONEST: culoarul e cel de ACUM — pozitia vizibila a barierei pe fereastra
## pe care o vede si jucatorul in fata (`median_read_s` secunde de drum, intre
## 12 si 50 m), cea mai stransa fata din fereastra. Nu citeste faza camionului
## si nici unde va fi bariera. Cu S-ul care se misca la 4 m/s, in 1,3 s
## fereastra ramane in urma cu ~5 m — marja acopera.
##
## Implicit nimic: nodul intra in grup doar cu `ai_reads_corridor`, deci pe
## orice pista fara el functia iese la prima linie (Carrara, Machu Picchu &
## co. neschimbate). Sabotajul (`ai_reads_corridor` stins sau `ai_static_read`)
## e masurat in tools/probe_sf_pod.gd.
static var median_read_s: float = 1.3
static var median_margin_m: float = 0.5
var _median_trace: bool = OS.get_environment("MEDIAN_TRACE") == "1"

func _median_line(idx: int, speed: float, line: float) -> float:
	var nodes := get_tree().get_nodes_in_group(MovableMedianHazard.AI_GROUP)
	if nodes.is_empty():
		return line
	var r := track.route_at(car.route)
	if r == null or r.count() < 2:
		return line
	var ci := r.closest_index(idx, car.global_position)
	var base := r.baked[ci]
	var side := r.side_at(ci)
	var rd := r.baked[r.wrap_index(ci + 1)] - base
	rd.y = 0.0
	if rd.length_squared() < 1e-6:
		return line
	for node in nodes:
		var m := node as MovableMedianHazard
		if m == null:
			continue
		var inv := m.global_transform.affine_inverse()
		var local := inv * car.global_position
		if absf(local.z) > m.deck_half_width + 4.0:
			continue
		var dir_local := inv.basis * rd.normalized()
		# Doar in lungul coridorului (nu in intoarcere): pana la 60 de grade, ca
		# iesirea dintr-un viraj spre despartitor sa fie deja stransa in culoar.
		if absf(dir_local.x) < 0.5:
			continue
		var dir_s := signf(dir_local.x)
		var lane_side := float(m.plus_dir_side) * dir_s
		var ahead := clampf(speed * median_read_s, 12.0, 50.0)
		var cor := m.corridor(local, lane_side, dir_s, ahead)
		if cor == Vector2.INF:
			continue
		var zlo := cor.x + (BUS_CAR_HALF_M + median_margin_m)
		var zhi := cor.y - (BUS_CAR_HALF_M + median_margin_m)
		var la := side.dot(m.global_transform * Vector3(local.x, local.y, zlo) - base)
		var lb := side.dot(m.global_transform * Vector3(local.x, local.y, zhi) - base)
		var lo := minf(la, lb)
		var hi := maxf(la, lb)
		var steps := int(_lookahead_near(speed) / maxf(track.curve.bake_interval, 0.001))
		var hw: float = maxf(track.width_at_index(idx + steps) if car.route == 0 			else r.half_width, 0.5)
		var lat := line * hw
		lat = (lo + hi) * 0.5 if lo > hi else clampf(lat, lo, hi)
		if _median_trace and Engine.get_physics_frames() % 15 == 0:
			print("[median] %s s=%.1f z=%.2f side=%+d coridor z[%.2f, %.2f] lat[%.2f, %.2f] linie %.2f -> %.2f m (hw %.1f)" % [
				car.pilot_name, local.x, local.z, int(lane_side), cor.x, cor.y, lo, hi,
				line * hw, lat, hw])
		line = clampf(lat / hw, -1.0, 1.0)
	return line


## Excavatorul cu zar: vezi comentariul de la `EXC_REACH_M`. Geometria (unde e
## brat-ul si sasiul in coordonatele soselei) se calculeaza o data per masina.
func _exc_line(idx: int, line: float) -> float:
	_exc_hold = false
	var nodes := get_tree().get_nodes_in_group(ExcavatorHazard.AI_GROUP)
	if nodes.is_empty():
		return line
	var r := track.route_at(car.route)
	if r == null or r.count() == 0:
		return line
	var n_pts := r.count()
	var bake: float = track.curve.bake_interval
	var dt := get_physics_process_delta_time()
	for node in nodes:
		var exc := node as ExcavatorHazard
		if exc == null:
			continue
		var key := exc.get_instance_id()
		if not _exc_info.has(key):
			var ei := track.closest_index_global(exc.global_position, car.route)
			var side := r.side_at(ei)
			var center := r.baked[r.wrap_index(ei)]
			var corners := exc.ai_box_corners()
			var span := {}
			for part: String in ["arm", "body"]:
				var lo := 1.0e9
				var hi := -1.0e9
				for c: Vector3 in corners[part]:
					var l := side.dot(c - center)
					lo = minf(lo, l)
					hi = maxf(hi, l)
				span[part] = Vector2(lo, hi)
			var hw_e: float = maxf(track.width_at_index(ei) if car.route == 0 				else r.half_width, 0.001)
			var body: Vector2 = span["body"]
			var arm: Vector2 = span["arm"]
			var blocked_lo := minf(body.x, arm.x)
			var blocked_hi := maxf(body.y, arm.y)
			# sasiul sta pe partea cu laterala medie mai departe de axa
			var body_side := 1.0 if (body.x + body.y) >= 0.0 else -1.0
			# banda libera: partea cu mai mult loc, miezul ei
			var room_left := (blocked_lo - EXC_MARGIN_M) - (-hw_e + 0.2)
			var room_right := (hw_e - 0.2) - (blocked_hi + EXC_MARGIN_M)
			var free_lat: float
			if room_left >= room_right:
				var hi_f := blocked_lo - EXC_MARGIN_M - BUS_CAR_HALF_M
				var lo_f := -hw_e + 0.2 + BUS_CAR_HALF_M
				free_lat = (lo_f + hi_f) * 0.5 if lo_f < hi_f else hi_f
			else:
				var lo_f2 := blocked_hi + EXC_MARGIN_M + BUS_CAR_HALF_M
				var hi_f2 := hw_e - 0.2 - BUS_CAR_HALF_M
				free_lat = (lo_f2 + hi_f2) * 0.5 if lo_f2 < hi_f2 else lo_f2
			# "trec": ating banda bratului, dar nu sasiul (mereu solid)
			var pass_lat := (body.x - EXC_MARGIN_M - BUS_CAR_HALF_M) if body_side > 0.0 				else (body.y + EXC_MARGIN_M + BUS_CAR_HALF_M)
			_exc_info[key] = {"idx": ei, "hw": hw_e, "free": free_lat,
				"pass": pass_lat, "body_side": body_side}
		var info: Dictionary = _exc_info[key]
		var d_idx: int = int(info["idx"]) - idx
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := _arc_to(r, idx, d_idx, bake)
		var choice: int = _exc_choice.get(key, 0)
		if along <= EXC_REACH_M and along >= -EXC_PASSED_M:
			if choice == 0:
				if _exc_rng == null:
					_exc_rng = RandomNumberGenerator.new()
					_exc_rng.seed = hash("%.5f|%s|%.2f" % [line_offset, car.pilot_name, car.mass])
				var roll := _exc_rng.randi_range(1, 6)
				dice_log.append(roll)
				# Fara nivel: 1-3 ocoleste (jumatate-jumatate, ca pana acum). Cu
				# nivel, fetele care ocolesc sunt ale pilotului (`hazard_dice`).
				var avoid_faces := skill.hazard_dice if skill.hazard_dice > 0 else 3
				choice = 1 if roll <= avoid_faces else 2
				_exc_choice[key] = choice
		elif choice != 0 and (along < -EXC_PASSED_M or along > EXC_REACH_M + 40.0):
			_exc_choice.erase(key)
			_exc_wait.erase(key)
			choice = 0
		# asteptarea pariului pierdut (masina din coloana conteaza si ea)
		if choice == 2 and along > -2.0 and along < EXC_WAIT_ZONE_M and car.horizontal_speed() < 3.0:
			var waited: float = float(_exc_wait.get(key, 0.0)) + dt
			_exc_wait[key] = waited
			if waited >= EXC_GIVE_UP_S:
				choice = 1
				_exc_choice[key] = 1
				_exc_wait.erase(key)
				give_up_log.append({"t": snappedf(Engine.get_physics_frames() / 60.0, 0.1), "pilot": car.pilot_name,
					"along": along, "key": key})
		elif choice != 1:
			_exc_wait.erase(key)
		# in fata bratului (ramura "trece"), aproape oprita: asteapta, nu da inapoi
		if choice == 2 and along > -2.0 and along < 9.0 and car.horizontal_speed() < 3.0:
			_exc_hold = true
		var blend: float = _exc_blend.get(key, 0.0)
		blend = move_toward(blend, 1.0 if choice != 0 else 0.0, dt * EXC_BLEND_RATE)
		_exc_blend[key] = blend
		if blend <= 0.0:
			continue
		var hw: float = float(info["hw"])
		var lat_now := line * hw
		var lat_goal: float
		var last_choice: int = int(_exc_info[key].get("last", 0))
		if choice != 0:
			_exc_info[key]["last"] = choice
			last_choice = choice
		if last_choice == 1:
			lat_goal = float(info["free"])
		else:
			# trece: isi tine linia, dar nu intra in sasiu
			lat_goal = lat_now
			if float(info["body_side"]) > 0.0:
				lat_goal = minf(lat_now, float(info["pass"]))
			else:
				lat_goal = maxf(lat_now, float(info["pass"]))
		if _exc_trace and Engine.get_physics_frames() % 6 == 0:
			print("[exc] f=%d %s choice=%d along=%.1f blend=%.2f line_in=%.2f goal=%.2f lat_goal=%.2f free=%.2f pass=%.2f" % [
				Engine.get_physics_frames(), car.pilot_name, last_choice, along, blend, line,
				clampf(lat_goal / hw, -LINE_MAX, LINE_MAX), lat_goal, float(info["free"]), float(info["pass"])])
		return lerpf(line, clampf(lat_goal / hw, -LINE_MAX, LINE_MAX), blend)
	return line


## Daruma-otoshi (Kyoto, `daruma_otoshi_hazard.gd`): cat de departe (m) se citeste
## ciocanul tras inapoi. Telegraful dureaza ~3,5 s, deci la ~25 m/s se vede de la
## 90 m; 140 m acopera si perioada de repaus, ca sa ne putem pregati.
const DARUMA_REACH_M: float = 140.0
## Cat de jos coboara plafonul de viteza (fractie din croaziera): niciodata oprire.
const DARUMA_FLOOR: float = 0.5
## Dupa turn, cati metri mai tine decizia (lungimea masinii + amprenta discului).
const DARUMA_PASSED_M: float = 8.0
## Marja de siguranta peste sfarsitul ferestrei de pericol (s).
const DARUMA_EXTRA_S: float = 0.2

## Inmultitorul tintei de viteza din zonele care cer prudenta (grupul
## `ai_speed_zones`, metoda `ai_speed_scale_at(pos) -> float`). 1.0 cand nu e nicio
## zona in scena (grup gol = zero cost). Citeste doar ce poate simti si un om:
## unde se afla masina fata de zona.
const AI_SPEED_ZONE_GROUP: StringName = &"ai_speed_zones"

func speed_zone_scale() -> float:
	var nodes := get_tree().get_nodes_in_group(AI_SPEED_ZONE_GROUP)
	if nodes.is_empty():
		return 1.0
	var scale := 1.0
	for node in nodes:
		if node.has_method("ai_speed_scale_at"):
			scale = minf(scale, float(node.call("ai_speed_scale_at", car.global_position)))
	return scale


## Daruma-otoshi: cand discul va traversa in FEREASTRA mea de sosire [rapid, lent]
## (`blocks_between`), aleg intre doua lucruri, o singura data, si tin alegerea:
##   - ridic piciorul si ajung DUPA ce discul a eliberat soseaua (daca viteza
##     necesara nu coboara sub `DARUMA_FLOOR` din croaziera);
##   - altfel nu ating nimic: ajung inaintea loviturii (plafon fara efect).
## Citeste doar ce vede si un om: ciocanul tras (ceasul hazardului prin
## `window_rel`) si propria viteza. Intoarce plafonul de viteza (INF = niciunul).
func _daruma_cap(idx: int, speed: float) -> float:
	# Doua feluri de hazard cu ceas pe sosea citesc prin aceeasi cale: discul daruma
	# (traverseaza intr-o secunda) si carul de festival Gion Matsuri (traverseaza incet,
	# in ~5 s). Contractul e acelasi: `ai_decision_point`, `blocks_between`, `window_rel`,
	# `ai_margin`. Apelurile merg prin `call`, fiindca cele doua clase nu au parinte comun
	# (daruma ramane neatinsa).
	var nodes: Array[Node] = []
	if reads_daruma:
		nodes.append_array(get_tree().get_nodes_in_group(DarumaOtoshiHazard.AI_GROUP))
	if reads_gion:
		nodes.append_array(get_tree().get_nodes_in_group(GionMatsuriHazard.AI_GROUP))
	if nodes.is_empty():
		return INF
	var r := track.route_at(car.route)
	if r == null or r.count() == 0:
		return INF
	var n_pts := r.count()
	var bake: float = track.curve.bake_interval
	_daruma_now += get_physics_process_delta_time()
	var cap := INF
	var cruise: float = car.max_speed * car.speed_scale
	for node in nodes:
		var hz := node as Node3D
		if hz == null:
			continue
		var margin: float = float(hz.get("ai_margin"))
		# Podeaua plafonului de viteza: fiecare hazard o poate cobori (carul de festival
		# ocupa soseaua ~4 s, nu ~1 s ca discul, deci ridicarea trebuie sa mearga mai jos).
		var floor_frac := DARUMA_FLOOR
		var own_floor: Variant = hz.get("ai_floor")
		if own_floor != null:
			floor_frac = float(own_floor)
		var key := hz.get_instance_id()
		if not _daruma_index.has(key):
			_daruma_index[key] = track.closest_index_global(hz.call(&"ai_decision_point") as Vector3, car.route)
		var d_idx: int = int(_daruma_index[key]) - idx
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := _arc_to(r, idx, d_idx, bake)
		if along > DARUMA_REACH_M or along < -DARUMA_PASSED_M:
			_daruma_state.erase(key)
			continue
		# Zarul de nivel: pe nevazute nu ridica piciorul, trece cum vine.
		if not _reads_hazard(hz):
			continue
		if not _daruma_state.has(key):
			var ahead := maxf(along, 0.0)
			var eta_fast := ahead / maxf(maxf(speed, cruise * SHISHI_FAST), 10.0)
			var eta_slow := ahead / maxf(maxf(speed * SHISHI_SLOW, cruise * SHISHI_SLOW_FLOOR), 8.0)
			var st := {"lift": false, "clear_at": 0.0}
			if bool(hz.call(&"blocks_between", eta_fast, eta_slow)):
				var w: Vector2 = hz.call(&"window_rel", eta_fast)
				var wait_v := ahead / maxf(w.y + margin + DARUMA_EXTRA_S, 0.1)
				if wait_v >= cruise * floor_frac:
					st["lift"] = true
					st["clear_at"] = _daruma_now + w.y
				if OS.get_environment("DARUMA_TRACE") == "1":
					print("[daruma] %s along=%.1f v=%.1f eta=[%.2f, %.2f] fereastra=[%.2f, %.2f] -> %s" % [car.pilot_name, along, speed, eta_fast, eta_slow, w.x, w.y, "RIDIC" if st["lift"] else "TREC"])
			_daruma_state[key] = st
		var state: Dictionary = _daruma_state[key]
		if not state["lift"] or along < 0.0:
			continue
		var left: float = float(state["clear_at"]) - _daruma_now + margin + DARUMA_EXTRA_S
		if left <= 0.0:
			continue
		cap = minf(cap, maxf(along / left, cruise * floor_frac))
	return cap


## Shishimai (Kyoto, `shishimai_hazard.gd`): de cat de departe (m) se vede leul si pana
## cat dupa el (m) tine decizia. La ~25 m/s, 90 m = 3,5 s: destul sa vezi dansul si,
## in ultimele 1,4 s, ghemuirea dinaintea atacului.
const SHISHIMAI_REACH_M: float = 90.0
const SHISHIMAI_PASSED_M: float = 6.0
## Cat de repede se muta linia pe banda aleasa (1/s).
const SHISHIMAI_BLEND_RATE: float = 3.5
## La cat timp re-evaluez banda (s): leul se misca, fereastra mea se ingusteaza.
const SHISHIMAI_REEVAL_S: float = 0.12
## Semilatimea masinii + eroarea de urmarire a liniei (m).
const SHISHIMAI_CAR_HALF_M: float = 1.6

## Shishimai: leul ocupa o fasie de ~3 m dintr-o sosea de 14 m si se misca dupa un
## ritm pe care il vede si un om (dansul lateral; ghemuirea si capul intors anunta
## atacul). Citesc doar atat: unde va fi fasia in FEREASTRA mea de sosire [rapid,
## lent] (nu la un singur moment: `eta-cu-viteza-curenta-minte-pe-banda-cu-viraje`)
## si aleg banda libera cea mai apropiata de linia mea. Nu franez. Atacul intra in
## prezicere doar dupa ce telegraful lui a inceput (`center_seen_at`).
func _shishimai_line(idx: int, speed: float, line: float) -> float:
	if not reads_shishimai:
		return line
	var nodes := get_tree().get_nodes_in_group(ShishimaiHazard.AI_GROUP)
	if nodes.is_empty():
		return line
	var r := track.route_at(car.route)
	if r == null or r.count() == 0:
		return line
	var n_pts := r.count()
	var bake: float = track.curve.bake_interval
	var dt := get_physics_process_delta_time()
	var cruise: float = car.max_speed * car.speed_scale
	for node in nodes:
		var hz := node as ShishimaiHazard
		if hz == null:
			continue
		var key := hz.get_instance_id()
		if not _shishimai_index.has(key):
			var hi := track.closest_index_global(hz.ai_decision_point(), car.route)
			_shishimai_index[key] = hi
			var sg := signf(r.side_at(hi).dot(hz.global_transform.basis.x))
			_shishimai_sign[key] = sg if sg != 0.0 else 1.0
		var d_idx: int = int(_shishimai_index[key]) - idx
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := _arc_to(r, idx, d_idx, bake)
		if along > SHISHIMAI_REACH_M or along < -SHISHIMAI_PASSED_M:
			_shishimai_lane.erase(key)
			_shishimai_blend.erase(key)
			_shishimai_timer.erase(key)
			continue
		# Zarul de nivel: pe nevazute isi tine linia prin dansul leului.
		if not _reads_hazard(hz):
			continue
		var hw: float = maxf(track.width_at_index(idx) if car.route == 0 			else r.half_width, 0.001)
		var sgn: float = _shishimai_sign[key]
		var timer: float = float(_shishimai_timer.get(key, 0.0)) - dt
		if timer <= 0.0 or not _shishimai_lane.has(key):
			timer = SHISHIMAI_REEVAL_S
			# Fereastra de sosire in gabaritul leului: intru cand botul meu ajunge la
			# nasul lui, ies cand coada mea trece de coada lui; cel mai repede = viteza
			# de croaziera, cel mai lent = o fractie din viteza de acum.
			var scale := hz.model_scale
			var enter := maxf(along - (hz.hit_front * scale + 1.5), 0.0)
			var leave := maxf(along + (hz.hit_back * scale + 1.5), 0.0)
			var v_fast := maxf(maxf(speed, cruise * SHISHI_FAST), 10.0)
			var v_slow := maxf(maxf(speed * SHISHI_SLOW, cruise * SHISHI_SLOW_FLOOR), 8.0)
			var t0 := enter / v_fast
			var t1 := leave / v_slow
			var lane_max := LINE_MAX * hw
			var mine := line * hw * sgn # linia mea, in cadrul leului (+X local)
			var occ := hz.occupied_interval(t0, t1)
			var prev: float = float(_shishimai_lane.get(key, mine))
			# histerezis: raman pe banda aleasa cat timp ramane (macar pe jumatate) libera
			if _shishimai_lane.has(key) and hz.clearance(prev, SHISHIMAI_CAR_HALF_M, occ) >= hz.ai_lane_margin * 0.5:
				_shishimai_lane[key] = prev
			else:
				_shishimai_lane[key] = hz.ai_choose_lane(mine, SHISHIMAI_CAR_HALF_M, t0, t1, lane_max)
			if OS.get_environment("SHISHIMAI_TRACE") == "1":
				print("[shishimai] %s along=%.1f v=%.1f t=[%.2f, %.2f] ocupat=[%.1f, %.1f] linia=%.1f -> banda=%.1f ceas=%.2f" % [car.pilot_name, along, speed, t0, t1, occ.x, occ.y, mine, float(_shishimai_lane[key]), hz.clock()])
		_shishimai_timer[key] = timer
		var blend: float = move_toward(float(_shishimai_blend.get(key, 0.0)), 1.0, dt * SHISHIMAI_BLEND_RATE)
		_shishimai_blend[key] = blend
		var target := clampf(float(_shishimai_lane[key]) * sgn / hw, -LINE_MAX, LINE_MAX)
		return lerpf(line, target, blend)
	return line


func _avoid_line(idx: int, speed: float, line: float, keep_off: float) -> float:
	if traffic.is_empty():
		return line
	var r := track.route_at(car.route)
	if r == null or r.count() == 0:
		return line
	var n := r.count()
	var reach := skill.overtake_reach
	var window := clampf(speed * AVOID_WINDOW_FACTOR * reach,
		AVOID_WINDOW_MIN * reach, AVOID_WINDOW_MAX * reach)

	# Cel mai apropiat blocaj DIN FATA, pe aceeasi ruta. O masina de pe
	# scurtatura traieste in alt spatiu de indecsi — comparatia n-ar avea sens.
	var best: Car = null
	var best_ahead := window
	for other in traffic:
		if other == null or other == car or not is_instance_valid(other):
			continue
		if other.route != car.route:
			continue
		var d := other.road_index - idx
		if r.closed:
			if d > n / 2:
				d -= n
			elif d < -n / 2:
				d += n
		var ahead_m := float(d) * track.curve.bake_interval
		if ahead_m <= 0.0 or ahead_m > best_ahead:
			continue
		if speed - other.horizontal_speed() < AVOID_MIN_CLOSING \
				and ahead_m > AVOID_TAIL_M:
			continue
		best = other
		best_ahead = ahead_m
	if best == null:
		_avoid_car = null
		return line

	# Unde sta blocajul pe latimea soselei, in aceleasi fractii ca `line`.
	var bidx: int = best.road_index
	var hw := track.width_at_index(bidx) if car.route == 0 else r.half_width
	hw = maxf(hw, 0.001)
	var blocker_lat := r.side_at(bidx).dot(
		best.global_position - r.baked[r.wrap_index(bidx)]) / hw
	var gap_frac := AVOID_CLEARANCE_M / hw
	# Histereza pe iesire: odata pornita ocolirea, n-o abandonam pentru ca
	# blocajul a derivat la fix un gabarit de linia noastra.
	var clear_frac := gap_frac * (1.25 if _avoid_car == best else 1.0)
	if absf(blocker_lat - line) >= clear_frac:
		_avoid_car = null
		return line

	# Partea de trecere: cea cu mai mult asfalt (candidatul mai aproape de axa),
	# pastrata cat tine acelasi blocaj daca inca incape.
	var cand_l := blocker_lat - gap_frac
	var cand_r := blocker_lat + gap_frac
	# `_line_lo`/`_line_hi` = ±LINE_MAX peste tot in afara unei muchii fara
	# parapet (`Track.ai_drop_edges`), deci testul e cel vechi.
	var l_ok := cand_l >= _line_lo
	var r_ok := cand_r <= _line_hi
	var target: float
	# In elanul unei sarituri (`Track.ai_keep_side_at`), cu blocajul LANGA
	# noi (sub AVOID_TAIL_M): trecerea e pe partea pe care suntem deja. Regula
	# „mai aproape de axa" de mai jos ar trimite masina de pe margine prin
	# caroseria vecinului — si doua masini frecate una de alta ajung la buza
	# prea lente. Vezi `TrackChannel.ai_keep_side_run_m`.
	if car.route == 0 and best_ahead < AVOID_TAIL_M and track.ai_keep_side_at(idx):
		var my_lat := r.side_at(idx).dot(
			car.global_position - r.baked[r.wrap_index(idx)]) / hw
		if my_lat < blocker_lat and l_ok:
			_avoid_side = -1.0
		elif my_lat >= blocker_lat and r_ok:
			_avoid_side = 1.0
		_avoid_car = best
	if _avoid_car == best and _avoid_side < 0.0 and l_ok:
		target = cand_l
	elif _avoid_car == best and _avoid_side > 0.0 and r_ok:
		target = cand_r
	elif l_ok and (not r_ok or absf(cand_l) <= absf(cand_r)):
		target = cand_l
		_avoid_side = -1.0
	elif r_ok:
		target = cand_r
		_avoid_side = 1.0
	else:
		# Drum prea ingust pentru orice ocolire: ramanem pe linie, in spate.
		_avoid_car = null
		return line
	# Sector cu hazard pe axa (trenul de pe Baikal): nu traversam axa ca sa
	# depasim — mai bine cateva secunde in spatele autobuzului decat sub tren.
	if keep_off > 0.0 and absf(line) > 0.01 and signf(target) != signf(line):
		_avoid_car = null
		return line
	_avoid_car = best

	# Aproape = mutare completa; departe = abia schitata.
	var t := clampf((window - best_ahead) / maxf(window - AVOID_FULL_M, 0.001),
		0.0, 1.0)
	return lerpf(line, clampf(target, _line_lo, _line_hi), t)

## Limitele liniei pe muchia fara parapet (`Track.ai_drop_edges`). In afara
## unei muchii declarate: ±LINE_MAX si `_drop_side` = 0, adica exact ce era.
##
## Marginea se masoara de la marginea asfaltului la AXA masinii si se
## converteste in fractie pe latimea cea mai INGUSTA dintre aici si punctul de
## tintire: tinta de aproape se pune pe latimea de la indexul ei (vezi
## `Track.lookahead_point`), iar la intrarea in fantana soseaua se strange de
## la 6,5 la 4,5 m chiar la iesirea din viraj — o fractie calculata pe 6,5 ar
## cadea la 1,6 m de buza pe 4,5.
func _drop_limits(idx: int, speed: float) -> void:
	_line_lo = -LINE_MAX
	_line_hi = LINE_MAX
	_drop_side = 0.0
	if car.route != 0:
		return
	var edge := track.ai_drop_edge_at(idx)
	if edge.x == 0.0:
		return
	var steps := int(_lookahead_near(speed) / maxf(track.curve.bake_interval, 0.001))
	# Cea mai INGUSTA latime pana la tinta, nu doar capetele: sectoarele de
	# latime din fantana au trepte de 2 m (6,5 -> 4,5) la 0.133, 0.163 si
	# 0.217, iar o linie calculata pe latimea de aici ducea masina pe
	# portiunea lata drept in treapta.
	var hw := track.width_at_index(idx)
	for k in range(1, steps + 1):
		hw = minf(hw, track.width_at_index(idx + k))
	hw = maxf(hw, 0.001)
	var lim := clampf(1.0 - edge.y / hw, 0.0, LINE_MAX)
	# Si partea cealalta, cu o margine mica: pe dreapta fantanii umarul e sub
	# buza asfaltului (0,3-0,5 m, adica perete la urcare), iar o masina
	# impinsa acolo de regula de mai jos se infunda — masurat.
	var far_lim := clampf(1.0 - DROP_FAR_MARGIN_M / hw, 0.0, LINE_MAX)
	_drop_side = edge.x
	if edge.x < 0.0:
		_line_lo = -lim
		_line_hi = far_lim
	else:
		_line_hi = lim
		_line_lo = -far_lim

## Nu inchide usa: in zona cu muchie fara parapet, o masina ALATURI de noi
## (sub DROP_ALONGSIDE_M pe directia de mers) ramane cu culoarul ei — linia
## noastra nu se apropie de ea sub AVOID_CLEARANCE_M, fie ca vine de la
## tragerea spre apex, fie de la o ocolire. Spre apa, mereu, ca sa nu
## impingem vecinul in ea; spre perete, cand vecinul e deja la limita lui,
## fiindca ocolirea care nu mai are voie pe stanga (limita de mai sus) trece
## pe dreapta, iar vecinul de acolo era impins peste treapta de latime, sub
## buza, unde se infunda (masurat: Tu il impingea pe Vex de la -1,2 la
## +5,9 m, seed 11).
##
## De ce nu ajunge `_avoid_line`: aia vede doar ce e IN FATA. Masurat pe
## Track17 (seed 3, cu decorul bazarului): Luna (masina grea) e cu 0,5 m in
## fata lui Tu, pe dreapta lui, la 25 m de acul de la fund; tragerea spre
## interior (apa) o muta spre stanga si-l impinge pe Tu, care e deja langa
## muchie, in apa — Luna nu-l vede, fiindca e alaturi, nu in fata.
func _drop_alongside(idx: int, line: float) -> float:
	var r := track.route_at(0)
	if r == null or r.count() == 0:
		return line
	var hw := maxf(track.width_at_index(idx), 0.001)
	var base_pt := r.baked[r.wrap_index(idx)]
	var side := r.side_at(idx)
	var fwd := -car.global_transform.basis.z
	var my_lat := side.dot(car.global_position - base_pt) / hw
	var gap_frac := AVOID_CLEARANCE_M / hw
	var out := line
	for other in traffic:
		if other == null or other == car or not is_instance_valid(other):
			continue
		if other.route != 0:
			continue
		var d := other.global_position - car.global_position
		if absf(fwd.dot(d)) > DROP_ALONGSIDE_M:
			continue
		var o_lat := side.dot(other.global_position - base_pt) / hw
		# Cel mult cat suntem ACUM: regula opreste inchiderea usii, nu ne
		# impinge spre marginea cealalta (pe dreapta fantanii e un umar sub
		# buza asfaltului, iar o masina impinsa acolo se infunda — masurat).
		# Spre muchie: mereu. Spre partea opusa: doar cand vecinul de acolo nu
		# mai are unde sa se dea (e la un gabarit de limita lui) — altfel, in
		# plutonul din virajul de intrare, regula tinea masinile de pe stanga
		# lipite de muchie (masurat: 26 de treceri cu roata pe buza fata de 7).
		var toward_drop := (o_lat < my_lat) == (_drop_side < 0.0)
		if o_lat < my_lat:
			if toward_drop or o_lat <= _line_lo + gap_frac:
				out = maxf(out, minf(o_lat + gap_frac, minf(my_lat, _line_hi)))
		else:
			if toward_drop or o_lat >= _line_hi - gap_frac:
				out = minf(out, maxf(o_lat - gap_frac, maxf(my_lat, _line_lo)))
	return clampf(out, _line_lo, _line_hi)

## Metri pana la prima usa de piatra de pe banda noastra care va fi INCHISA
## cand ajungem la ea (INF daca nu e niciuna, sau va fi deschisa). Doar pe
## ruta 0: ocolul e tocmai banda pe care usa nu exista, iar `closest_index`
## al usii pe ocol ar cadea la un capat al lui si ar frana degeaba.
func _door_closed_ahead(speed: float) -> float:
	if car.route != 0:
		return INF
	var doors := get_tree().get_nodes_in_group(SlidingHazard.DOOR_GROUP)
	if doors.is_empty():
		return INF
	var n_pts: int = track.route_at(0).count()
	var bake: float = track.curve.bake_interval
	var best := INF
	for node in doors:
		var door := node as SlidingHazard
		if door == null:
			continue
		var key := door.get_instance_id()
		if not _door_index.has(key):
			_door_index[key] = track.closest_index_global(door.ai_decision_point(), 0)
		var d_idx: int = int(_door_index[key]) - car.road_index
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := float(d_idx) * bake
		if along < 0.0 or along > DOOR_REACH_M or along >= best:
			continue
		var eta := along / maxf(speed, 6.0)
		if door.door_blocks_in(eta) or door.door_blocks_in(eta + DOOR_ETA_SLACK):
			best = along
	return best

## Metri pana la primul animal care traverseaza (cu `ai_yields`) si care va fi pe
## asfalt cand ajungem la el; INF daca nu e niciunul sau va fi parcat. Doar ruta 0.
func _crossing_ahead(speed: float) -> float:
	if car.route != 0:
		return INF
	# Pilotul prudent (`AiSkill.yields_to_animals`) cedeaza la ORICE animal care
	# traverseaza, nu doar la cele care o cer.
	var list := get_tree().get_nodes_in_group(SlidingHazard.TRAVERSE_GROUP
		if skill.yields_to_animals else SlidingHazard.CROSSING_GROUP)
	if list.is_empty():
		return INF
	var n_pts: int = track.route_at(0).count()
	var bake: float = track.curve.bake_interval
	var best := INF
	_crossing_node = null
	for node in list:
		var hz := node as SlidingHazard
		if hz == null:
			continue
		var key := hz.get_instance_id()
		if not _crossing_index.has(key):
			_crossing_index[key] = track.closest_index_global(hz.ai_decision_point(), 0)
		var d_idx: int = int(_crossing_index[key]) - car.road_index
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := float(d_idx) * bake
		if along < 0.0 or along > DOOR_REACH_M or along >= best:
			continue
		# Zarul de nivel: pe nevazute nu cedeaza, trece cu talpa jos.
		if not _reads_hazard(hz):
			continue
		var eta := along / maxf(speed, 6.0)
		if hz.crossing_blocks_in(eta) or hz.crossing_blocks_in(eta + DOOR_ETA_SLACK):
			best = along
			_crossing_node = hz
	return best


## Linia pe partea libera a animalului care traverseaza: aceeasi idee ca
## `_avoid_line`, dar obstacolul e un `SlidingHazard`, nu o masina. Pozitia lui se
## citeste LIVE (se vede cum merge), iar partea aleasa ramane aceeasi cat tine
## trecerea: se prefera cea pe care suntem deja, daca incape pe asfalt.
func _crossing_line(idx: int, line: float) -> float:
	if _crossing_node == null or _crossing_block_m >= CROSSING_BRAKE_M:
		_crossing_side = 0.0
		return line
	var r := track.route_at(car.route)
	var bidx: int = int(_crossing_index.get(_crossing_node.get_instance_id(), idx))
	var hw := maxf(track.width_at_index(bidx), 0.001)
	var bear_lat := r.side_at(bidx).dot(
		_crossing_node.global_position - r.baked[r.wrap_index(bidx)]) / hw
	var gap := CROSSING_CLEAR_M / hw
	if absf(bear_lat - line) >= gap and _crossing_side == 0.0:
		return line
	if _crossing_side == 0.0:
		_crossing_side = 1.0 if line >= bear_lat else -1.0
		# partea aleasa nu incape pe asfalt -> cealalta
		var t := bear_lat + _crossing_side * gap
		if t > _line_hi or t < _line_lo:
			_crossing_side = -_crossing_side
	return clampf(bear_lat + _crossing_side * gap, _line_lo, _line_hi)

## Torentul in pulsuri (Fiordland, brief „Torentul in pulsuri"): scurtatura
## Chasm e blocata cand ajungem la perdea in mijlocul unui PULS. Diferit de
## usa de piatra/semafor: aici NU exista franare/asteptare — cine e blocat
## pur si simplu NU ia scurtatura in ciclul asta, ia bucla principala (vezi
## `take_branch` mai sus, unde asta e un AND simplu pe conditia existenta).
##
## AI ONEST: exact aceleasi trei bituri pe care le are jucatorul la furca —
## FAZA torentului (vizibila: fir subtire/anunt/plin), DISTANTA pana la
## furca si PROPRIA viteza (ca sa estimeze ETA, cum ar face un sofer la
## volan). Niciun bit despre ceasul intern, despre ploaie, sau despre cat
## mai are perdeaua — `TorrentCycle.blocks_in()` face exact calculul cu care
## un om ar decide „ies eu la timp inainte sa vina puslul", nu-i da AI-ului
## raspunsul direct.
##
## Aceeasi forma ca `_door_closed_ahead`: distanta pe bucla pana la furca,
## ETA din viteza curenta, `blocks_in` cu marja de o secunda SI cu marja de
## traversare (`cross_s()` — daca ajunge la timp dar pulsul vine cat inca e
## SUB perdea, tot e blocat).
func _torrent_blocks_branch(speed: float) -> bool:
	if car.route != 0:
		return false
	var torrents := get_tree().get_nodes_in_group(TorrentCycle.AI_GROUP)
	if torrents.is_empty():
		return false
	var n_pts: int = track.route_at(0).count()
	var bake: float = track.curve.bake_interval
	for node in torrents:
		var torrent := node as TorrentCycle
		if torrent == null or torrent.branch_index != 1:
			continue
		var key := torrent.get_instance_id()
		if not _torrent_index.has(key):
			_torrent_index[key] = track.closest_index_global(
				torrent.ai_decision_point(), 0)
		var d_idx: int = int(_torrent_index[key]) - car.road_index
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := float(d_idx) * bake
		if along < 0.0 or along > TORRENT_REACH_M:
			continue
		# Zarul de nivel: pe nevazute nu socoteste pulsul — daca are de gand sa
		# ia scurtatura, o ia si pariaza ca trece inainte de perdea.
		if not _reads_hazard(torrent):
			continue
		# Metri pe BANDA de la intrare pana la perdea: `branch_frac` e
		# fractia din lungimea rutei, deci `branch_frac * route.length()`.
		var branch_route := track.route_at(1)
		var along_branch := 0.0
		if branch_route != null:
			along_branch = torrent.branch_frac * branch_route.length()
		# Sosirea NU e un moment, e o FEREASTRA: cel mai devreme ajung daca tin
		# viteza de acum; cel mai tarziu daca virajele benzii (raza 19 m la
		# furca) ma incetinesc la TORRENT_BRANCH_SLOW din ea. Un om la volan
		# socoteste la fel („ajung in 4-6 s, pulsul vine in 5 — nu intru").
		# Cu un singur moment + 1 s slack, masurat pe scena unita: 5 intrari
		# de AI in puls din 30 (memoria: eta cu viteza curenta minte pe o
		# banda cu viraje). Aceleasi informatii ca jucatorul, doar cu marja.
		var v := maxf(speed, 6.0)
		var eta_fast := (along + along_branch) / v
		var eta_slow := along / v + along_branch / (v * TORRENT_BRANCH_SLOW)
		if torrent.blocks_between(eta_fast, eta_slow + DOOR_ETA_SLACK):
			return true
	return false

## Trage linia spre partea OPUSA benzii torentului, aproape de furca, cand
## torentul blocheaza — plasa de siguranta pentru `_torrent_blocks_branch`.
##
## GASIT PRIN SONDA (`probe_fiord_torent.gd`, verificarea AI onest): cu doar
## `take_branch=false` (steering-ul normal tinteste bucla, fara sa mai
## priveasca spre lure-ul benzii), `Track.resolve_route` tot putea comuta
## masina pe ruta 1 — comutarea de ruta se face pe PROXIMITATE LATERALA
## (banda mai apropiata decat bucla + o histereza de 1.5 m), independent de
## ce a decis AI-ul sa faca cu volanul. O masina cu personalitate de linie
## (`line_offset`) sau impinsa de trafic (`_avoid_line`, care ruleaza INAINTE
## de bifurcatie) putea sa fie, la metri de furca, marginal mai aproape de
## banda decat de axa buclei — si comuta ruta desi `take_branch` era fals in
## fiecare cadru. Masurat: 5 intrari AI in SURGE pe 4 seed-uri inainte de fix.
##
## Fix: acelasi tipar ca `_signal_lane_keep` (linie IMPUSA intr-o zona
## ingusta din fata unui hazard cu veto) — cand blocat, langa furca
## (`TORRENT_LANE_REACH_M`), linia e trasa ferm spre partea opusa benzii, ca
## nicio combinatie de personalitate+trafic sa nu mai ajunga mai aproape de
## banda decat de axa. Se aplica DUPA `_avoid_line` (acelasi motiv ca la
## semafor: e regula de siguranta cu veto, nu preferinta de linie).
func _torrent_lane_keep(idx: int, speed: float, line: float) -> float:
	if car.route != 0:
		return line
	var torrents := get_tree().get_nodes_in_group(TorrentCycle.AI_GROUP)
	if torrents.is_empty():
		return line
	var n_pts: int = track.route_at(0).count()
	var bake: float = track.curve.bake_interval
	for node in torrents:
		var torrent := node as TorrentCycle
		if torrent == null or torrent.branch_index != 1:
			continue
		var key := torrent.get_instance_id()
		if not _torrent_index.has(key):
			_torrent_index[key] = track.closest_index_global(
				torrent.ai_decision_point(), 0)
		var fork_idx: int = int(_torrent_index[key])
		if not _torrent_side_sign.has(key):
			# Semnul lateral al benzii fata de axa buclei, la furca: banda
			# torentului e mereu departe de axa (nu pe axa), deci un singur
			# esantion (primul punct al ei) da semnul stabil pentru toata cursa.
			var branch_route := track.route_at(1)
			var sgn := 1.0
			if branch_route != null and not branch_route.baked.is_empty():
				var side := track.route_at(0).side_at(fork_idx)
				var to_branch := branch_route.baked[0] - track.route_at(0).baked[fork_idx]
				sgn = signf(side.dot(to_branch))
				if sgn == 0.0:
					sgn = 1.0
			_torrent_side_sign[key] = sgn
		var d_idx: int = fork_idx - idx
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := float(d_idx) * bake
		# Zona: de la TORRENT_LANE_REACH_M inainte de furca pana chiar la ea
		# (along negativ inseamna am trecut deja de indexul furcii pe ruta 0 —
		# nu ar trebui sa se intample cat suntem pe ruta 0, dar tratam la fel
		# ca semaforul: fara cod separat pentru "deja angajati").
		if along > TORRENT_LANE_REACH_M or along < 0.0:
			continue
		var blocked := _torrent_blocks_branch(speed)
		if not blocked:
			continue
		var opposite_sign: float = -float(_torrent_side_sign[key])
		var target := opposite_sign * LINE_MAX * TORRENT_LANE_TARGET_FRAC
		var t := clampf((TORRENT_LANE_REACH_M - along) / TORRENT_LANE_EASE_M, 0.0, 1.0)
		line = lerpf(line, target, t)
	return line

## Metri pana la semaforul din fata care VA FI rosu cand ajungem la linia de
## oprire, SAU pe care nu am cum sa-l traversam complet inainte sa vina rosul
## (INF daca niciunul in raza, sau drumul e limpede — vezi runda 2, punctul 2
## mai jos). Aceeasi forma ca `_door_closed_ahead`, dar FARA filtrul de ruta:
## semaforul n-are un ocol pe alta banda, deci se citeste pe orice ruta pe
## care se afla masina.
##
## „AI onest si semaforul" (brief §3): nu se cere niciun bit in plus fata de
## ce vede si jucatorul — lampa (prin hazard), distanta pana la linie si
## PROPRIA viteza (ca sa estimeze cat ii ia sa traverseze — un om ar face
## acelasi calcul la volan).
func _signal_red_ahead(speed: float) -> float:
	var signals := get_tree().get_nodes_in_group(TunnelSignalHazard.AI_GROUP)
	if signals.is_empty():
		return INF
	var r := track.route_at(car.route)
	if r == null:
		return INF
	var n_pts := r.count()
	var bake: float = track.curve.bake_interval
	var best := INF
	for node in signals:
		var sig := node as TunnelSignalHazard
		if sig == null:
			continue
		# Reproiectare (banda de autocar): franarea/coada de mai jos sunt
		# contractul VECHI (mode STOP). Pe LANE (implicit), AI-ul nu se opreste
		# niciodata la semafor — vezi `_signal_lane_keep` pentru regula noua.
		if sig.mode != TunnelSignalHazard.Mode.STOP:
			continue
		var key := sig.get_instance_id()
		if not _signal_index.has(key):
			_signal_index[key] = track.closest_index_global(
				sig.ai_decision_point(), car.route)
		var d_idx: int = int(_signal_index[key]) - car.road_index
		if d_idx < -n_pts / 2:
			d_idx += n_pts
		elif d_idx > n_pts / 2:
			d_idx -= n_pts
		var along := float(d_idx) * bake
		# SIGNAL_STOP_LEAK_M: o masina care franeaza spre 0 nu se opreste chiar
		# PE linie — mai are cativa metri de elan cand indexul ei trece de
		# punctul de decizie (masurat: 2-4 m/s la 1-2s de rosu ramas, adica
		# exact "along" trecand de 0 inainte ca viteza sa fi ajuns la zero).
		# Fara marja, `_signal_block_m` sare la INF EXACT in clipa cand mai
		# conteaza, gazul se elibereaza, si masina "se scurge" peste linie cat
		# inca e rosu. Cat ramane rosu, un mic exces sub linie tot conteaza
		# blocat — nu schimba nimic pentru masinile normale (care se opresc
		# mult inainte de linie), doar prinde coada franarii.
		if along < -SIGNAL_STOP_LEAK_M or along > TunnelSignalHazard.AI_REACH_M \
				or along >= best:
			continue
		var eta := maxf(along, 0.0) / maxf(speed, 6.0)
		# Aceeasi marja ca la usa: un pilot care franeaza pe viraj ajunge mai
		# tarziu decat `along / speed` — se intreaba si peste inca o secunda.
		var arrives_on_red := sig.blocks_in(eta) or sig.blocks_in(eta + DOOR_ETA_SLACK) \
			or (along < 0.0 and sig.is_red())
		# Runda 3, punctul 3: „intru doar daca pot iesi" devine CONSERVATOR.
		# Runda 2 folosea `max(speed, 10)` — un PLAFON DE JOS, care presupunea
		# optimist ca o masina rapida la decizie ramane rapida tot tunelul.
		# Masurat: 7-9 contacte-pe-verde/seed (ar trebui 0) — exact simptomul
		# unei mașini care a decis "ies la timp" pe viteza de pe apropiere
		# (25-30+ m/s), dar incetineste real in tunel (banda uda, coridorul pe
		# dreapta, coada) sub cat presupusese la intrare.
		# Fix: PLAFON DE SUS la 18 m/s — viteza REALA in tunelul ud si in
		# coridorul ingust nu trece de-atat, indiferent cat de repede vine
		# masina pe apropiere. `min(speed, 18)`, nu `max(speed, 10)`: o masina
		# la 30 m/s pe apropiere e tratata ca 18 in tunel (conservator), una la
		# 8 m/s ramane la 8 (nu se umfla optimist la 10 ca inainte). Marja
		# crescuta la 2.0 s (de la 1.0), cerut explicit.
		# Doar la APROPIERE (along >= 0): o masina care a trecut deja linia e
		# angajata — nu mai are sens sa "decida" ca nu poate iesi cand e deja
		# in tunel (ar franao la mijloc, cu tunnel_length intreg in formula in
		# loc de distanta ramasa — mult mai periculos decat orice intarziere).
		var cant_clear := false
		if not arrives_on_red and along >= 0.0:
			var green_left_at_arrival := sig.green_seconds_left() - eta
			var cross_needed := sig.tunnel_length / minf(speed, 18.0) + 2.0
			cant_clear = green_left_at_arrival < cross_needed
		if arrives_on_red or cant_clear:
			best = along
	return best

## Runda 2, punctul 3: cat mai am pana la mașina OPRITA din fata mea, in coada
## de la semafor — INF daca nu e nicio mașina oprita in fata (pe raza de
## `SIGNAL_BRAKE_M`, aceeasi fereastra ca semaforul insusi). Aplicat DOAR cat
## `signal_wait` e activ (vezi `update()`): tinta de frana devine
## `min(distanta_pana_la_linie, distanta_pana_la_masina_oprita - GAP)`, ca
## fiecare AI sa se opreasca in spatele celui dinaintea lui, nu doar in
## spatele liniei — coada se formeaza pe randuri, in loc sa se comprime prin
## impingere fizica (diagnosticul coordonatorului: asta era sursa reala a
## scurgerii peste linie, nu franarea proprie).
##
## Masurata pe AXA DRUMULUI (ca la `_avoid_line`), nu pe distanta euclidiana:
## intr-un tunel drept diferenta e mica, dar tiparul ramane consistent cu
## restul fisierului.
func _signal_queue_gap(idx: int) -> float:
	if traffic.is_empty():
		return INF
	var r := track.route_at(car.route)
	if r == null:
		return INF
	var n := r.count()
	var best := INF
	for other in traffic:
		if other == null or other == car or not is_instance_valid(other):
			continue
		if other.route != car.route:
			continue
		if other.horizontal_speed() >= SIGNAL_QUEUE_STOPPED_SPEED:
			continue # conteaza doar cele deja OPRITE -- o masina care inca se
			# apropie nu e "coada", e inca in propria ei franare
		var d := other.road_index - idx
		if r.closed:
			if d > n / 2:
				d -= n
			elif d < -n / 2:
				d += n
		var ahead_m := float(d) * track.curve.bake_interval
		if ahead_m <= 0.0 or ahead_m > SIGNAL_BRAKE_M:
			continue
		best = minf(best, ahead_m)
	if best == INF:
		return INF
	return maxf(best - SIGNAL_QUEUE_GAP_M, 0.0)

# ------------------------------------------------------ greselile vizibile
#
# `AiSkill.mistake_chance`: la intrarea in fiecare viraj, un zar. Doua feluri de
# greseala, amandoua de VAZUT de pe grila si amandoua doar prin comenzile
# obisnuite (principiul 5): franarea tarzie (cateva zecimi de secunda nu vede
# virajul, apoi franeaza tare in el si iese larg) si linia ratata (intra pe
# exterior in loc de apex). Pe profilul implicit zarul nu exista
# (`_mistake_rng` nul), deci nimic de aici nu se executa.

## Severitatea de la care virajul „a inceput" (se da zarul) si sub care s-a
## terminat (se rearmeaza zarul pentru urmatorul).
const MISTAKE_ENTRY_SEV: float = 0.3
const MISTAKE_REARM_SEV: float = 0.1
## Cat tine franarea tarzie (s) si cat de mult din viraj „vede" in timpul ei.
## Punctul departat de tintire e la 1.5-2 s de viraj, deci 0.8 s de neatentie
## muta franarea cu ~jumatate din distanta ei, nu o sterge.
const MISTAKE_LATE_S: float = 0.8
const MISTAKE_LATE_SCALE: float = 0.35
## Linia ratata: tragerea spre interior devine tragere spre EXTERIOR, cu
## jumatate din forta (intra larg, nu in parapet).
const MISTAKE_WIDE_BIAS: float = -0.5

func _mistake_tick(severity: float, delta: float) -> void:
	if _mistake_rng == null:
		return
	if _mistake_left > 0.0:
		_mistake_left -= delta
	if _mistake_kind == 1 and _mistake_left <= 0.0:
		_mistake_kind = 0
	if severity < MISTAKE_REARM_SEV:
		_corner_armed = true
		_mistake_kind = 0
		return
	if not _corner_armed or severity < MISTAKE_ENTRY_SEV:
		return
	_corner_armed = false
	if _mistake_rng.randf() >= skill.mistake_chance:
		return
	if _mistake_rng.randf() < 0.5:
		_mistake_kind = 1
		_mistake_left = MISTAKE_LATE_S
	else:
		_mistake_kind = 2
	mistakes_done[_mistake_kind - 1] += 1

## Severitatea dupa care se franeaza: cea reala, sau mult mai mica in timpul
## unei franari tarzii.
func _brake_severity(severity: float) -> float:
	if _mistake_kind == 1:
		return severity * MISTAKE_LATE_SCALE
	return severity

## Tragerea spre interior a pilotului, sau spre exterior cand rateaza linia.
func _inside_bias() -> float:
	if _mistake_kind == 2:
		return skill.inside_bias * MISTAKE_WIDE_BIAS
	return skill.inside_bias

## Cati metri inainte de buza unei sarituri apasa tot pilotul care altfel nu
## tine talpa pe podea. 150 m la ~28 m/s = 5 s: destul cat sa ajunga la viteza
## de varf chiar si dupa virajul dinaintea elanului.
const JUMP_RUN_UP_M: float = 150.0
## Buzele de decolare ale pistei (`Track.jump_takeoff_indices`), citite o data.
var _jump_takeoffs: Array[int] = []
var _jump_takeoffs_read: bool = false

## E masina (pe bucla principala) in elanul unei sarituri peste canal?
func _jump_run_up(idx: int) -> bool:
	if not _jump_takeoffs_read:
		_jump_takeoffs_read = true
		_jump_takeoffs = track.jump_takeoff_indices()
	if _jump_takeoffs.is_empty() or car.route != 0:
		return false
	var n := track.baked.size()
	var bake: float = track.curve.bake_interval
	for near in _jump_takeoffs:
		var before := posmod(near - idx, n)
		if float(before) * bake <= JUMP_RUN_UP_M:
			return true
	return false

## Sansa de rocket start a pilotului de pe masina asta (`Race._go`). Masinile
## fara creier AI (jucatorul) au sansa implicita — dar Race nu le-o cere.
static func rocket_chance_of(c: Car) -> float:
	var ai := c.controller as AIController
	if ai == null:
		return AiSkill.implicit().rocket_start_chance
	return ai.skill.rocket_start_chance

func _lookahead_near(speed: float) -> float:
	return clampf(speed * LOOKAHEAD_NEAR_FACTOR,
		LOOKAHEAD_NEAR_MIN, LOOKAHEAD_NEAR_MAX)

func _lookahead_far(speed: float) -> float:
	return clampf(speed * LOOKAHEAD_FAR_FACTOR,
		LOOKAHEAD_FAR_MIN, LOOKAHEAD_FAR_MAX)

func _angle_to(fwd: Vector3, point: Vector3) -> float:
	var to_point := point - car.global_position
	to_point.y = 0.0
	if to_point.length_squared() < 0.001:
		return 0.0
	return fwd.signed_angle_to(to_point.normalized(), Vector3.UP)

# ------------------------------------------------------------- anti-blocaj

## Progresul se masoara pe TRASEU (indexul de pe curba), nu in metri parcursi:
## o masina care se invarte pe loc sau se freaca de un perete macina metri fara
## sa avanseze in cursa.
func _watch_progress(delta: float, speed: float) -> void:
	_hook_respawn()
	if _unstick_timer > 0.0:
		return
	# Asteptarea in fata usii de piatra e progres zero DELIBERAT, nu blocaj:
	# altfel plasa de stall ar porni marsarierul dupa 0.9 s si, dupa trei
	# incercari, repunerea — adica exact ce evita asteptarea.
	if _door_block_m < DOOR_BRAKE_M:
		_reset_progress()
		return
	# Acelasi scutire pentru asteptarea la semafor: altfel dupa 0.9 s de rosu
	# AI-ul ar incepe manevra de deblocare (marsarier virat) STAND la linie,
	# ar rata verdele care oricum vine, si dupa 3 incercari s-ar repune singur
	# — exact defectul pe care semaforul cu iesire nu trebuie sa-l aiba.
	if _signal_block_m < SIGNAL_BRAKE_M:
		_reset_progress()
		return
	# Si asteptarea in coloana la poarta ingustata (`_alley_gate_follow`):
	# masina din fata isi face singura manevra; a noastra doar asteapta.
	if _gate_hold:
		_reset_progress()
		return
	# Asteptarea sub brat (excavator cu zar): vezi EXC_WAIT_CAP_S.
	if _exc_hold:
		_exc_hold_time += delta
		if _exc_hold_time < EXC_WAIT_CAP_S:
			_reset_progress()
			return
	else:
		_exc_hold_time = 0.0
	# Plasa rapida: izbitura frontala care opreste masina pe loc.
	if speed < STALL_SPEED:
		_stall_time += delta
		if _stall_time > STALL_TIME:
			_begin_unstick()
			return
	else:
		_stall_time = 0.0

	var n := track.baked.size()
	if _last_index < 0:
		_last_index = car.road_index
		_last_route = car.route
	# Schimbarea de ruta reindexeaza masina complet: indexul de pe scurtatura
	# n-are nicio relatie cu cel de pe bucla principala. Fara resetarea asta,
	# saltul s-ar citi ca "n-a avansat deloc" (sau ca mers inapoi), iar AI-ul
	# ar intra in manevra de deblocare exact in clipa in care tocmai a intrat
	# pe scurtatura — apoi, dupa trei incercari, s-ar repune singur.
	if car.route != _last_route:
		_last_route = car.route
		_last_index = car.road_index
		_progress_timer = 0.0
		_progress_m = 0.0
		return
	var d := car.road_index - _last_index
	if d > n / 2:
		d -= n
	elif d < -n / 2:
		d += n
	_last_index = car.road_index
	_progress_m += float(d) * track.curve.bake_interval
	_progress_timer += delta
	if _progress_timer < PROGRESS_WINDOW:
		return
	if _progress_m < PROGRESS_MIN_M:
		_begin_unstick()
	else:
		_attempts = 0 # merge cursa; uitam incercarile vechi
	_reset_progress()

## Repunerea muta masina pe traseu (inapoi, uneori zeci de metri — vezi
## `Track.ai_progress_reset_on_respawn`). Fereastra de progres de dinainte nu
## mai spune nimic despre masina de acum: se incepe una noua, fara incercarile
## vechi si fara o manevra de deblocare ramasa pe jumatate. Doar pe pistele
## care cer asta; in rest semnalul nici nu se leaga.
var _respawn_hooked: bool = false

func _hook_respawn() -> void:
	if _respawn_hooked or car == null or track == null:
		return
	_respawn_hooked = true
	if track.ai_progress_reset_on_respawn:
		car.respawned.connect(_on_car_respawned)

func _on_car_respawned(_c: Car) -> void:
	_unstick_timer = 0.0
	_unstick_reversing = false
	_attempts = 0
	_reset_progress()

func _reset_progress() -> void:
	_progress_timer = 0.0
	_progress_m = 0.0
	_stall_time = 0.0
	_last_index = car.road_index if car != null else -1

func _begin_unstick() -> void:
	_reset_progress()
	_attempts += 1
	if _attempts > MAX_ATTEMPTS:
		# Am incercat cinstit si tot suntem infipti — cerem repunerea.
		_attempts = 0
		_unstick_timer = 0.0
		# Runda 3, punctul 2: diagnostic optional (AI_UNSTICK_TRACE=1), ca sa
		# se poata deosebi „paznicul de progres a cerut repunerea" de o
		# RespawnZone (cascada Stirling, canalul Bowen, mare/rau) — semnalul
		# `respawned` nu duce cine a chemat-o. Raporteaza si starea celui mai
		# apropiat semafor din fata: daca e rosu sau la cate secunde de la
		# ultimul verde, ca sa se vada daca masina statea intr-o coada legitima
		# la semafor cand paznicul a decis ca "nu progreseaza".
		if OS.get_environment("AI_UNSTICK_TRACE") == "1":
			var frac := track.frac_at(car.road_index, car.route) \
				if track != null else -1.0
			var sig_state := "fara semafor in grup"
			for node in get_tree().get_nodes_in_group(TunnelSignalHazard.AI_GROUP):
				var sig := node as TunnelSignalHazard
				if sig == null:
					continue
				sig_state = "rosu" if sig.is_red() else \
					"verde(%.1fs ramase)" % sig.green_seconds_left()
				break
			print("[unstick-respawn] %s frac=%.3f pos=(%.0f,%.0f,%.0f) semafor=%s"
				% [car.pilot_name, frac, car.global_position.x,
					car.global_position.y, car.global_position.z, sig_state])
		car.respawn()
		return
	# Directia in care trebuie sa ajunga botul: spre centrul soselei, in fata.
	var fwd := -car.global_transform.basis.z
	fwd.y = 0.0
	var to_center := _angle_to(fwd.normalized(),
		track.lookahead_point(car.road_index, 8.0, 0.0, car.route))
	# Semnul de virare cand mergem INAINTE. Zero (perfect aliniati) tot trebuie
	# sa devina o alegere, altfel manevra iese in linie dreapta inapoi in acelasi
	# obstacol — exact bucla pe care o reparam.
	_unstick_steer = signf(to_center) if absf(to_center) > 0.05 else 1.0
	_unstick_reversing = true
	_unstick_timer = REVERSE_TIME

func _drive_unstick(delta: float) -> void:
	_unstick_timer -= delta
	_drift = false
	_turbo = false
	if _unstick_reversing:
		_throttle = -1.0
		# In marsarier, Car inverseaza efectul virajului (reverse_sign), deci
		# semnul se inverseaza si aici ca botul sa plece TOT spre centru.
		_steer = -_unstick_steer
		if _unstick_timer <= 0.0:
			_unstick_reversing = false
			_unstick_timer = RECOVER_TIME
	else:
		_throttle = 1.0
		_steer = _unstick_steer
		if _unstick_timer <= 0.0:
			_reset_progress()

# ------------------------------------------------------ reactia la lovituri
#
# (docs/feel_checklist.md: ai-reacts). Doua lucruri, ambele DOAR prin iesirile
# proprii ale pilotului: volanul si linia tinta. Nu se atinge nicio plafon de
# viteza, nicio aderenta, niciun gaz: principiul 5, AI onest.
#
#  - clatinare + contravirare: dupa o lovitura de la o masina, volanul primeste un
#    termen aditiv: primul lob contra rotatiei imprimate de lovitura, apoi un
#    depasire mai mica, care se stinge. Se vede ca soferul prinde masina.
#  - ranchiuna: cel care ne-a lovit (atacatorul, dupa cine se apropia mai mult
#    pe linia de contact) devine tinta liniei noastre cateva secunde: ne
#    asezam LANGA el, la un culoar distanta, cat timp e aproape si in fata. Fara
#    gaz in plus si fara contact intentionat: doar presiune laterala. Apoi uita.
#
# Linia de ranchiuna se aplica INAINTE de toate regulile de siguranta ale pistei
# (gheizere, semafor, culoar unic, muchie fara parapet): acelea au ultimul cuvant.

## Comutatorul intregii functii (A/B in ProbeRace: AI_REACTS=0 o stinge; =wobble
## sau =grudge lasa doar jumatatea respectiva).
@export var reacts: bool = true
## Sub aceasta schimbare de viteza (m/s) o lovitura nu declanseaza nimic.
@export var react_min_strength: float = 4.0
## La aceasta schimbare de viteza clatinarea atinge amplitudinea maxima.
@export var react_full_strength: float = 12.0
## Amplitudinea maxima a termenului aditiv de volan (volanul merge pe [-1, 1]).
@export var wobble_max: float = 0.3
## Perioada clatinarii (s) si constanta de stingere (s). Primul lob e contravirarea.
@export var wobble_period_s: float = 0.6
@export var wobble_decay_s: float = 0.35
## Clatinarea e un efect de viteza mare: sub `wobble_min_speed` (m/s) nu se aplica, iar
## pana la `wobble_min_speed + wobble_speed_ramp` creste liniar. In hairpin-uri si pe
## manevre lente volanul oricum e la limita, iar lovitura se rezolva de la sine.
@export var wobble_min_speed: float = 8.0
@export var wobble_speed_ramp: float = 10.0
## Dupa atata timp clatinarea se taie de tot (exp(-1.4/0.35) ~ 2%).
@export var wobble_duration_s: float = 1.4
## Cat tine ranchiuna (s).
@export var grudge_s: float = 4.0
## Cota minima din apropierea totala pe linia de contact ca celalalt sa fie
## atacatorul. Frontal egal (50%) nu naste ranchiuna la nimeni.
@export var grudge_attacker_share: float = 0.6
## Ranchiuna apasa doar cat atacatorul e la mai putin de atatia metri IN FATA...
@export var grudge_reach_m: float = 28.0
## ...si pana la atatia metri in spatele botului (alaturi inca conteaza).
@export var grudge_behind_m: float = 3.0
## Distanta laterala (m, intre axe) la care ne asezam langa el. Peste
## AVOID_CLEARANCE_M * 1.25 = 3.25 (pragul cu histereza al `_avoid_line`), ca
## ocolirea sa nu vada un blocaj in culoarul nostru si sa ne traga inapoi spre el.
@export var grudge_gap_m: float = 3.4
## Cat de repede intra / iese linia de ranchiuna (1/s): fara smucituri de volan.
@export var grudge_blend_rate: float = 2.5

## Observabile pentru sonde/depanare.
var react_count: int = 0
## Cate ranchiuni s-au nascut si cate secunde a apasat linia de ranchiuna (blend > 0.5).
var grudge_count: int = 0
var grudge_active_s: float = 0.0
var wobble_now: float = 0.0
var base_steer: float = 0.0
var grudge_car: Car = null
var grudge_left: float = 0.0
var grudge_blend: float = 0.0
var grudge_line: float = 0.0

var _react_hooked: bool = false
var _pending_hit: Array = []
var _hist: Array[Dictionary] = [{}, {}, {}]
var _hist_i: int = 0
var _wobble_t: float = INF
var _wobble_amp: float = 0.0
var _wobble_sign: float = 1.0
var _grudge_side: float = 0.0


func _hook_react() -> void:
	if _react_hooked or car == null:
		return
	_react_hooked = true
	car.impact.connect(_on_car_impact)
	car.respawned.connect(func(_c: Car) -> void: _react_clear())


func _react_clear() -> void:
	_pending_hit = []
	_wobble_t = INF
	wobble_now = 0.0
	grudge_car = null
	grudge_left = 0.0
	grudge_blend = 0.0
	_grudge_side = 0.0


func _on_car_impact(_c: Car, kind: StringName, strength: float, normal: Vector3,
		_point: Vector3, other: Node) -> void:
	if not reacts or kind != &"car" or strength < react_min_strength:
		return
	if not _pending_hit.is_empty() and float(_pending_hit[0]) >= strength:
		return
	_pending_hit = [strength, normal, other]


## Apelat la inceputul fiecarui `update`: istoricul vitezelor, lovitura de
## procesat, cronometrele clatinarii si ale ranchiunii.
func _react_tick(delta: float) -> void:
	if not reacts:
		if _wobble_t < INF or grudge_car != null or grudge_blend > 0.0:
			_react_clear()
		return
	_hook_react()
	# Vitezele orizontale la inceputul tick-ului, pentru TOATE masinile din
	# cursa: `impact` se emite in `Car._process_contacts`, INAINTEA lui
	# `update`, deci vitezele celui mai nou slot sunt deja post-lovitura; cele de
	# dinainte sunt in slotul cel mai vechi (2 tick-uri in urma).
	_hist_i = (_hist_i + 1) % 3
	var cur := _hist[_hist_i]
	cur.clear()
	cur[car] = Vector3(car.linear_velocity.x, 0.0, car.linear_velocity.z)
	for other in traffic:
		if other != null and other != car and is_instance_valid(other):
			cur[other] = Vector3(other.linear_velocity.x, 0.0, other.linear_velocity.z)
	if not _pending_hit.is_empty():
		_process_hit(_pending_hit)
		_pending_hit = []
	if _wobble_t < wobble_duration_s:
		_wobble_t += delta
		wobble_now = _wobble_sign * _wobble_amp \
			* exp(-_wobble_t / maxf(wobble_decay_s, 0.01)) \
			* sin(TAU * _wobble_t / maxf(wobble_period_s, 0.05))
		wobble_now *= clampf((car.horizontal_speed() - wobble_min_speed)
			/ maxf(wobble_speed_ramp, 0.01), 0.0, 1.0)
	else:
		wobble_now = 0.0
	if grudge_left > 0.0:
		grudge_left -= delta
		if grudge_left <= 0.0 or grudge_car == null \
				or not is_instance_valid(grudge_car):
			grudge_left = 0.0
			grudge_car = null


func _process_hit(hit: Array) -> void:
	var strength := float(hit[0])
	var normal := hit[1] as Vector3
	var other := hit[2] as Car
	react_count += 1
	# --- clatinare: primul lob CONTRA rotatiei imprimate de lovitura ---
	var yaw := car.angular_velocity.y
	var sgn := 0.0
	if absf(yaw) >= 0.5:
		sgn = -signf(yaw)
	else:
		# Fara rotatie vizibila: contra impingerii laterale (am fost impinsi spre
		# dreapta => volan spre stanga, adica pozitiv).
		sgn = signf(Vector3(normal.x, 0.0, normal.z).dot(car.global_transform.basis.x))
		if sgn == 0.0:
			sgn = 1.0
	var amp := wobble_max * clampf((strength - react_min_strength)
		/ maxf(react_full_strength - react_min_strength, 0.01), 0.3, 1.0)
	var decayed := 0.0
	if _wobble_t < wobble_duration_s:
		decayed = _wobble_amp * exp(-_wobble_t / maxf(wobble_decay_s, 0.01))
	if amp >= decayed:
		_wobble_amp = amp
		_wobble_sign = sgn
		_wobble_t = 0.0
	# --- ranchiuna: doar fata de un atacator real, un alt pilot (nu trafic) ---
	if other == null or other == car or not is_instance_valid(other) or other.finished:
		return
	if not (other.is_player or other.controller is AIController):
		return
	var n := Vector3(normal.x, 0.0, normal.z)
	if n.length_squared() < 1e-6:
		return
	n = n.normalized()
	var old: Dictionary = _hist[(_hist_i + 1) % 3]
	if not old.has(car) or not old.has(other):
		return
	var toward_me := maxf((old[car] as Vector3).dot(-n), 0.0)
	var toward_other := maxf((old[other] as Vector3).dot(n), 0.0)
	var total := toward_me + toward_other
	if total < 0.5:
		return
	if toward_other / total >= grudge_attacker_share:
		grudge_car = other
		grudge_left = grudge_s
		grudge_count += 1
		# Claxonul de jucarie al celui pagubit (pozitional; pauza o tine AudioManager).
		# Prin arbore, nu prin identificatorul autoload-ului: scriptul trebuie sa se
		# compileze si in modul `--script` (vezi hazardele).
		var audio := get_node_or_null(^"/root/AudioManager")
		if audio != null:
			audio.honk(car.get_instance_id(), car.global_position)


## Linia de ranchiuna: ne asaza langa atacator, la `grudge_gap_m` intre axe, pe
## partea pe care suntem deja. Intoarce `line` nemodificata cand nu e cazul.
## Se cheama INAINTEA regulilor de siguranta ale pistei (ele au ultimul cuvant).
func _grudge_line(idx: int, line: float, keep_off: float, delta: float) -> float:
	var want := false
	var target := grudge_line
	if reacts and grudge_car != null and grudge_left > 0.0 \
			and _door_block_m >= DOOR_BRAKE_M and _signal_block_m >= SIGNAL_BRAKE_M \
			and not _gate_hold and not _alley_approach \
			and grudge_car.route == car.route:
		var r := track.route_at(car.route)
		if r != null and r.count() > 0:
			var n := r.count()
			var d := grudge_car.road_index - idx
			if r.closed:
				if d > n / 2:
					d -= n
				elif d < -n / 2:
					d += n
			var ahead_m := float(d) * track.curve.bake_interval
			if ahead_m >= -grudge_behind_m and ahead_m <= grudge_reach_m:
				var bidx: int = grudge_car.road_index
				var hw := track.width_at_index(bidx) if car.route == 0 else r.half_width
				hw = maxf(hw, 0.001)
				var off_lat := r.side_at(bidx).dot(
					grudge_car.global_position - r.baked[r.wrap_index(bidx)]) / hw
				var my_lat := r.side_at(idx).dot(
					car.global_position - r.baked[r.wrap_index(idx)]) / hw
				var gap_frac := grudge_gap_m / hw
				var cand_l := off_lat - gap_frac
				var cand_r := off_lat + gap_frac
				var l_ok := cand_l >= _line_lo
				var r_ok := cand_r <= _line_hi
				if _grudge_side == 0.0:
					_grudge_side = -1.0 if my_lat < off_lat else 1.0
				if _grudge_side < 0.0 and not l_ok and r_ok:
					_grudge_side = 1.0
				elif _grudge_side > 0.0 and not r_ok and l_ok:
					_grudge_side = -1.0
				if (_grudge_side < 0.0 and l_ok) or (_grudge_side > 0.0 and r_ok):
					target = cand_l if _grudge_side < 0.0 else cand_r
					# Sector cu hazard pe axa: nu traversam axa ca sa tinem ranchiuna.
					if not (keep_off > 0.0 and absf(line) > 0.01
							and signf(target) != signf(line)):
						want = true
						# Departe = abia schitata, aproape = plina.
						target = lerpf(line, target, clampf(
							(grudge_reach_m - ahead_m)
							/ maxf(grudge_reach_m - 8.0, 0.001), 0.0, 1.0))
	if not want:
		_grudge_side = 0.0
	grudge_blend = move_toward(grudge_blend, 1.0 if want else 0.0,
		delta * grudge_blend_rate)
	if want:
		grudge_line = target
	if grudge_blend <= 0.0:
		return line
	if grudge_blend > 0.5:
		grudge_active_s += delta
	return clampf(lerpf(line, grudge_line, grudge_blend), _line_lo, _line_hi)

func get_steer() -> float:
	return _steer

func get_throttle() -> float:
	return _throttle

func is_drift_pressed() -> bool:
	return _drift

func is_turbo_pressed() -> bool:
	return _turbo


## Poarta ingustata a unei benzi (`AlleyGate`, ulicioara Jodhpur): golul are
## 4 m, masina 2,1, deci marja e +-0,95 m. Linia de cursa obisnuita (pana la
## +-LINE_MAX din semilatimea benzii de 3,2 = +-2,56 m) ducea masina cu
## 1-1,5 m langa axa si botul la 8-13 grade: masurat pe 16 seed-uri, 10
## ejectari de perete, toate pe stalpii portii. Pe ultimii
## ALLEY_GATE_APPROACH_M inainte de poarta si pana la ALLEY_GATE_AFTER_M dupa,
## linia se strange pe axa, la (golul - jumatatea caroseriei - marja) din
## semilatimea benzii. Doar pe benzile care AU poarta (Track.branch_gate).
const ALLEY_GATE_APPROACH_M: float = 25.0
const ALLEY_GATE_AFTER_M: float = 6.0
const ALLEY_GATE_MARGIN_M: float = 0.3

## Linia stransa singura nu ajunge (masurat, runda 2): masina iese din curba
## buclei pe dreapta benzii (+1,5 m) si, cu tinta de urmarire la 15-20 m in
## fata, corecteaza prea incet — ajunge la poarta tot la +1,4 m. Pe fereastra
## de apropiere tinta devine punctul de pe AXA benzii chiar dupa poarta, deci
## unghiul de corectie creste pe masura ce poarta se apropie.
const ALLEY_GATE_AIM_T: float = 0.55
const ALLEY_GATE_AIM_MIN_M: float = 6.0
const ALLEY_GATE_AIM_MAX_M: float = 14.0

## Viteza maxima pe apropierea portii ingustate (m/s). Masurat (runda 2):
## AI-ul ajungea la poarta cu 25-35 m/s si nu mai avea timp sa corecteze
## +1,5 m din curba buclei in cei ~14 m dintre comutare si poarta.
const ALLEY_GATE_SPEED: float = 15.0
var _alley_approach: bool = false

func _alley_gate_aim_on(route: int, idx: int, near: Vector3) -> Vector3:
	var gate := track.branch_gate(route)
	if gate == null:
		return near
	var r := track.route_at(route)
	if r == null or r.dists.is_empty():
		return near
	var d: float = r.dists[clampi(idx, 0, r.dists.size() - 1)]
	var gd := float(gate.gate_dist_m)
	if d < gd - ALLEY_GATE_APPROACH_M or d > gd:
		return near
	_alley_approach = true
	# Urmarire pura pe AXA benzii, cu distanta de tinta proportionala cu
	# viteza (stabila: o tinta fixa dupa poarta oscila +-1,4 m, masurat).
	var aim_d := d + clampf(car.horizontal_speed() * ALLEY_GATE_AIM_T,
		ALLEY_GATE_AIM_MIN_M, ALLEY_GATE_AIM_MAX_M)
	var j := idx
	while j < r.baked.size() - 1 and r.dists[j] < aim_d:
		j += 1
	return r.baked[j]


## Coloana la poarta ingustata (runda 3, POI D Jodhpur): ultimul [blocaj]
## ramas pe ulicioara era a doua masina (autobuz) care intra in poarta de 4 m
## peste prima, deja lenta sau blocata in ea — doua caroserii de 2,2+ m intr-un
## gol in care incape una. Pe fereastra portii (ALLEY_GATE_APPROACH_M inainte,
## ALLEY_FOLLOW_EXIT_M dupa), viteza-tinta se leaga de masina din fata de pe
## ACEEASI banda: viteza ei plus un termen proportional cu golul peste
## ALLEY_FOLLOW_GAP_M; sub ALLEY_FOLLOW_STOPPED_SPEED se opreste la gol.
## AI onest: citeste doar pozitia si viteza masinii din fata, pe care un sofer
## le vede. Doar pe benzile care AU poarta (`Track.branch_gate`), deci pe
## pistele fara `AlleyGate` intoarce mereu INF.
const ALLEY_FOLLOW_GAP_M: float = 9.0
const ALLEY_FOLLOW_EXIT_M: float = 10.0
const ALLEY_FOLLOW_REACH_M: float = 35.0
const ALLEY_FOLLOW_K: float = 0.8
const ALLEY_FOLLOW_STOPPED_SPEED: float = 3.0
var _gate_hold: bool = false

func _alley_gate_follow(idx: int) -> float:
	if traffic.is_empty():
		return INF
	var gr := car.route
	if gr == 0:
		if not _alley_approach:
			return INF
		gr = 1
	var gate := track.branch_gate(gr)
	if gate == null:
		return INF
	var r := track.route_at(gr)
	if r == null or r.dists.is_empty():
		return INF
	var gd := float(gate.gate_dist_m)
	var my_d: float
	if car.route == gr:
		my_d = r.dists[clampi(idx, 0, r.dists.size() - 1)]
	else:
		var bi := r.closest_index_global(car.global_position)
		my_d = r.dists[bi]
		if bi == 0:
			my_d = -car.global_position.distance_to(r.baked[0])
	if my_d < gd - ALLEY_GATE_APPROACH_M or my_d > gd + ALLEY_GATE_AFTER_M:
		return INF
	var cap := INF
	for other in traffic:
		if other == null or other == car or not is_instance_valid(other):
			continue
		if other.route != gr:
			continue
		var od: float = r.dists[clampi(other.road_index, 0, r.dists.size() - 1)]
		if od > gd + ALLEY_FOLLOW_EXIT_M:
			continue
		var gap := od - my_d
		if gap <= 0.0 or gap > ALLEY_FOLLOW_REACH_M:
			continue
		var room := maxf(gap - ALLEY_FOLLOW_GAP_M, 0.0)
		var v := other.horizontal_speed()
		if v < ALLEY_FOLLOW_STOPPED_SPEED:
			cap = minf(cap, room * 1.2)
		else:
			cap = minf(cap, v + room * ALLEY_FOLLOW_K)
	return cap


func _alley_gate_line(idx: int, line: float) -> float:
	if car.route == 0:
		return line
	var gate := track.branch_gate(car.route)
	if gate == null:
		return line
	var r := track.route_at(car.route)
	if r == null or r.dists.is_empty():
		return line
	var d: float = r.dists[clampi(idx, 0, r.dists.size() - 1)]
	var gd := float(gate.gate_dist_m)
	if d < gd - ALLEY_GATE_APPROACH_M or d > gd + ALLEY_GATE_AFTER_M:
		return line
	var half_body := 1.05
	if car.data != null:
		half_body = car.data.body_width * 0.5
	var room := maxf(float(gate.half_opening_m) - half_body - ALLEY_GATE_MARGIN_M, 0.0)
	var k := room / maxf(r.half_width, 0.1)
	return clampf(line, -k, k)
