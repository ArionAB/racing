extends Node
## E LIBERA BANDA? Plimba gabaritul unei masini pe axul fiecarei benzi si
## raporteaza CE corp solid il atinge, pe nume.
##
##   godot --headless --fixed-fps 60 --path . res://tools/ProbeLaneClear.tscn -- --track=6
##   ... -- --track=6 --sabotaj   (autotest: pune un zid pe axa benzii si cere sa pice)
##
## De ce exista. Pe Cappadocia toate masinile se ingramadeau la frac ~0.80 si
## cursa nu se termina. Cauza: un corp solid pe AXA benzii, in elice. Toate
## corpurile generate erau anonime (`@StaticBody3D@34`), deci a fost nevoie de o
## ora ca sa afli care din 10. Sonda asta raspunde direct, cu numele corpului —
## `_add_mesh_with_collision` le boteaza acum pe toate.
##
## Regula: un corp de SOSEA (carosabil, umeri, tablier, kicker) e legitim sub
## roti si se ignora dupa nume; orice ALTCEVA care intersecteaza cutia caroseriei
## ridicata peste asfalt e un zid in mijlocul drumului.
##
## Sonda are DOUA intrebari, si a doua e cea care a prins blocajul real:
##
##   (a) e ceva solid IN gabaritul masinii, pe axa si pe doua fire laterale;
##   (b) e ceva solid INAINTEA masinii, pe directia de mers, la cotele
##       caroseriei — chiar daca in punctul curent e loc.
##
## (b) exista fiindca pe Cappadocia perdeaua de umeri statea DE-A CURMEZISUL
## drumului: in punctul masurat era aer, iar zidul la 2 m in fata. Cu numai (a),
## sonda iesea verde peste un drum inchis. Vezi memoria `masoara-inainte-nu-langa`.
##
## Limite: se testeaza axa si doua fire laterale la +-1/3 din semilatime, nu
## toata banda. Nu judeca pantele — o rampa cinstita pe care o urci nu apare
## fiindca e in lista de suprafete de rulare.

## Gabaritul masinii (X lateral, Y inaltime, Z lungime) — vezi CarData.
const CAR_SIZE := Vector3(2.2, 1.4, 4.2)
## Cat se ridica centrul cutiei peste asfalt. Jumatate din inaltime plus garda
## la sol: sub atat cutia freaca insusi carosabilul si totul iese "blocat".
const LIFT: float = 1.0
## Pasul pe fractie. 0.005 pe un tur de ~2 km inseamna o proba la ~10 m.
const STEP: float = 0.005
## Corpurile pe care se RULEAZA: contactul cu ele e normal, nu blocaj.
## Cat de departe in fata se intreaba. 6 m: mai mult decat lungimea masinii,
## destul cat un zid sa fie vazut inainte sa fie atins, si destul de putin cat
## un viraj normal sa nu iasa raportat ca obstacol.
const AHEAD_M: float = 6.0
## Sabotajul: un stalp solid PE AXA benzii, la fractia asta. Nu e decor — e
## martorul care arata ca garda chiar poate sa pice. O linie de baza care nu
## poate fi depasita nu masoara nimic, iar bazele de aici au fost coborate de
## doua ori (Cappadocia 15 -> 11 pe 5 sep 2026); fiecare coborare cere dovada
## ca pragul nou tot musca. Handoff §6: „un horn pe axa duce Cappadocia la 41,
## verdict REGRESIE, cod de iesire 1" — asta e mecanismul, scris in sonda.
const SABOTAGE_FRAC: float = 0.55
const SABOTAGE_SIZE := Vector3(6.0, 12.0, 6.0)

const DRIVABLE := [
	# `ChannelDeckSides` e acelasi tablier ca `RoadOverpassDeck`, redenumit pe
	# feat/capp-poi-b fara ca lista asta sa fie actualizata. Se tin AMANDOUA:
	# lista e citita si de pistele mai vechi, iar un nume scos de aici nu
	# raporteaza un blocaj — raporteaza SOSEAUA ca obstacol.
	"RoadTop", "RoadSides", "RoadOverpassDeck", "ChannelDeckSides", "Shoulders",
	# `TunnelShell` e parapetul de banda (`_build_branch_rails`), redenumit tot
	# pe feat/capp-poi-b. Aceeasi poveste ca `ChannelDeckSides` de mai sus.
	"BranchDeck", "BranchDirt", "BranchSand", "BranchRails", "TunnelShell",
	"Ramp", "ChannelKicker", "FlyoffRamp", "HummockBody",
	# Angkor (kit §1.4): radacina-rampa de la iesirea scurtaturii — suprafata de rulare (un plan).
	"RadacinaRampa_col",
	"IceSheet",
	# TERENUL. E podeaua de sub tot, deci contactul cu el nu e blocaj — dar
	# aparea la aproape fiecare proba si de aceea sonda iesea rosie pe TOATE
	# pistele: 393 din 414 raportari pe Alpi erau el.
	#
	# Motivul e o decizie deliberata din `track.gd`: forma lui e un trimesh cu
	# `backface_collision = true`, fiindca winding-ul mesh-ului de teren e
	# arbitrar. Un trimesh concav dublu-fatetat raporteaza suprapunere din
	# AMANDOUA partile, deci cutia care sta CALARE pe suprafata se suprapune cu
	# el chiar si cand terenul e exact podeaua pe care calci. O raza trasa de
	# sus in jos nu-l loveste deloc (porneste dinauntru) — confirmarea ca nu e
	# un deal peste drum.
	"TerrainBody",
	# Suprafetele de rulare ale hazardelor: se CALCA pe ele.
	#   `WaterFloor` / `Plates` — campul de gheata de pe Baikal
	#     (`ice_field_hazard.gd`): placile pe care treci si apa de sub ele.
	#   `ServiceRamp` / `Deck` / `Span` / `Gate` / `Load` / `Beam` — travee si
	#     rampe de pe Chongqing (`rotating_span_hazard.gd`). Lista asta era deja
	#     scrisa, corect, in `tools/probe_cq_drive.gd`; sonda de fata n-o stia,
	#     si de aceea raporta 205 blocaje pe o pista care se conduce.
	"WaterFloor", "Plates",
	"ServiceRamp", "Deck", "Span", "Gate", "Load", "Beam",
	# Tabliera lui LiftBridgeHazard (`_span.name = "LiftSpan"`, `lift_bridge_
	# hazard.gd`): pod mobil (Okinawa) SAU podet fix (`static_deck`, Chasm).
	# Numele exact nu se potrivea cu "Span" de mai sus (`has()` e potrivire
	# EXACTA, nu substring) — pe Okinawa n-a fost prins pana acum fiindca
	# traveea sta jos doar cateva secunde din ciclu, iar `static_deck` (nou,
	# Fiordland) o tine jos permanent, deci orice sonda statica o prinde
	# de fiecare data. Fara asta: 17 blocaje false la fiecare esantion pe
	# podetul Chasm (0.405-0.425), tabliera insasi raportata ca obstacol.
	"LiftSpan",
	# Panele de coliziune ale rampelor de la cele doua capete ale podului
	# (`_build_ramps`, `RampNear`/`RampFar` — inainte "Ramp", dar Godot nu
	# uniformizeaza in "Ramp2" un nume dat INAINTE de add_child() cand exista
	# deja un frate cu acelasi nume, revine tacut la formatul automat
	# nenumit). Fara ele: rampa e citita ca zid chiar acolo unde masina
	# trebuie sa urce pe tabliera.
	"RampNear", "RampFar",
]


func _ready() -> void:
	await get_tree().process_frame
	var only := -1
	var sabotage := false
	# `--scene=res://tools/Sonda*.tscn`: o strada sintetica care nu e in
	# TRACK_SCENES (sonda SF 1b, serpentinele). Fara linie de baza: raporteaza.
	var scene_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene_path = arg.trim_prefix("--scene=")
		elif arg.begins_with("--track="):
			# `resolve_track_arg`, nu `int()`: „Track12" devenea 12 = alta pista, in tacere.
			only = GameState.resolve_track_arg(arg.trim_prefix("--track="))
		elif arg == "--sabotaj":
			sabotage = true
	if only < 0 and scene_path.is_empty():
		push_error("ProbeLaneClear: cere --track=N sau --scene=res://...")
		get_tree().quit(1)
		return
	if scene_path.is_empty():
		scene_path = GameState.TRACK_SCENES[only]

	var scene := load(scene_path) as PackedScene
	var track := scene.instantiate() as Track
	get_tree().root.add_child(track)
	await get_tree().process_frame
	await get_tree().process_frame

	print("=== %s%s ===" % [GameState.track_label(only) if only >= 0 else scene_path.get_file(),
		" [SABOTAJ]" if sabotage else ""])
	if sabotage:
		_plant_wall(track)
		await get_tree().physics_frame
	var space := track.get_world_3d().direct_space_state
	var hits := 0
	for ri in track.routes.size():
		var r: TrackRoute = track.routes[ri]
		hits += _sweep(space, track, r)
	print("")
	# LINIE DE BAZA PER PISTA, nu prag zero.
	#
	# Sonda nu iese pe zero pe nicio pista si nu are cum: raporteaza si contacte
	# legitime (parapete la care treci razant, hazarde care CHIAR ingusteaza
	# banda, piese de decor lipite de margine). Un prag zero ar fi rosu mereu,
	# deci ignorat in doua saptamani — exact soarta pe care a avut-o pana acum.
	#
	# Ce conteaza e CRESTEREA: daca o pista raporta 21 si acum raporteaza 60,
	# ceva s-a mutat in banda. Cifrele de mai jos sunt masurate pe main la
	# 2 sep 2026, dupa ce suprafetele de rulare au fost scoase din raportare.
	# Cand cobori una legitim, actualizeaz-o AICI, in acelasi commit.
	var base: int = BASELINE.get(GameState.track_label(only), -1) if only >= 0 else -1
	if base < 0:
		print("VERDICT: %d probe blocate (pista fara linie de baza)" % hits)
		get_tree().quit(0)
		return
	if hits > base:
		print("VERDICT: REGRESIE — %d probe blocate, linia de baza e %d"
			% [hits, base])
		get_tree().quit(1)
		return
	if hits < base:
		print("VERDICT: OK — %d probe blocate, sub linia de baza (%d)."
			% [hits, base])
		print("         Coboara linia de baza in probe_lane_clear.gd.")
	else:
		print("VERDICT: OK — %d probe blocate, exact linia de baza" % hits)
	get_tree().quit(0)


## Cate raportari are fiecare pista pe main, dupa ce suprafetele de rulare au
## fost scoase. NU sunt zerouri si nu trebuie sa fie: o parte din ele sunt
## contacte legitime (parapete razante, hazarde care ingusteaza banda dinadins).
## Rostul lor e sa prinda CRESTEREA. Masurat 2 sep 2026.
## Cheia e eticheta intreaga (`GameState.track_label`), cu numarul scenei in ea:
## numele scurt s-ar putea repeta, numarul scenei nu.
##
## [b]Cappadocia: 15 -> 11 pe 5 sep 2026.[/b] Hornul crapat din POI D a fost
## SCOS din scena la turul 2 al dezvoltatorului (handoff §4.7), iar celelalte
## corpuri din banda au fost mutate in aceeasi sesiune. Masurat de 3 ori pe
## 5 sep, identic: **9** raportari — 6 la frac 0.030 (teancurile de oale din
## POI A, gimmick cu fanta de 4 m: `obstacol-pe-drum-poate-fi-gimmick`), 1 la
## 0.030 pe testul INAINTE si 2 la 0.970 pe buza `FlyoffRamp`. Baza e pusa la
## 11, adica 9 + marja 2: sub 9 nu se poate coborî fara sa scoti gimmickul, iar
## marja lasa loc unei singure piese noi pe margine fara alarma falsa.
## Verificat prin sabotaj (`--sabotaj`) pe 5 sep 2026: un stalp de 6x12x6 pe
## axa la frac 0.55 duce cifra de la 9 la 12 (trei fire laterale il vad, pe
## nume), verdict REGRESIE, cod de iesire 1.
## [b]Serengeti: linie de baza pusa la integrare, 8 sep 2026.[/b] Masurat de
## 3 ori pe starea de dupa merge-ul celor 8 POI-uri, identic: **7** raportari,
## toate cu numele lor in log si toate gimmick-uri intentionate —
## 1 la frac 0.145 (`Hipopotam2`, spinarea care iese din vad, brief §4),
## 3 la 0.765 (elefantul care traverseaza fundul craterului, `G_Elefant`:
## corpul lui e AnimatableBody3D creat la runtime, deci apare cu nume generat)
## si 3 la 0.870 (`FlyoffRamp`, kickerul din POI H).
## Baza e 9, adica 7 + marja 2: sub 7 nu se poate coborî fara sa scoti un
## gimmick, iar marja lasa loc unei singure piese noi pe margine fara alarma
## falsa. Pana acum pista NU avea linie de baza, deci sonda nu putea distinge
## un hazard voit de un corp ratacit in banda (memoria `garda-existenta-nerulata`).
## Verificat prin sabotaj (`--sabotaj`) in acelasi commit.
## [b]Machu Picchu: linie de baza pusa pe fundatie, 16 sep 2026.[/b] Masurat de
## 3 ori pe starea finala a fundatiei, identic: **18** raportari. Toate sunt
## atribuite unei piese intentionate:
##   - 11 la frac 0.940/0.945, sub `Hazarduri/BarnePodIncas` (podul basculant):
##     cele doua buze (`@StaticBody3D@34`, `@StaticBody3D@37`) si tablierul
##     `LiftSpan`. Sunt gimmickul insusi, raportat cu podul JOS.
##   - 7 la frac 0.500/0.505: [b]LAMELE[/b] (`Hazarduri/Lama1..4`, corpuri
##     `SlidingHazard`), nu podul de franghie. Prima redactare le atribuia
##     gresit lui `PodFranghie`; podul e la frac 0.549-0.565 si nu apare deloc
##     in raportare. Atribuirea gresita a fost prinsa de revizia adversariala
##     (memoria `justificarea-din-comentariu-se-verifica`) — cifra era buna,
##     explicatia nu, si exact explicatia e ce citeste urmatorul.
## [b]De ce 18 si nu 14:[/b] prima masuratoare s-a facut cand lamele aveau
## 53 cm (scala Blender neaplicata, vezi commit-ul de fix). Cu lamele la
## marimea reala de 1.66 m, sondele de la h=1.0 si h=1.6 le vad si ele — deci
## cresterea de la 14 la 18 e [b]corectitudine castigata, nu regresie[/b]:
## inainte garda nu vedea un obstacol care oricum nu exista mecanic.
## Baza e 20, adica 18 + marja 2, conventia de mai sus.
## [b]Atentie la cifra lead-ului: 15.[/b] A fost masurata pe main INAINTE de
## fundatie; alt set de corpuri, nu o regresie fata de ea.
## Verificat prin sabotaj (`--sabotaj`): stalpul de 6x12x6 pe axa la frac 0.55
## duce cifra peste baza, verdict REGRESIE, cod de iesire 1.
const BASELINE := {
	"Dunele (Track01)": 30,
	"Okinawa manual (Track08)": 18,
	# Alpii: SCOASA din lista de joc la swap-ul din 14 oct 2026 (Track21 i-a luat
	# indexul 2). Cheia RAMANE: `track_label` o compune din TRACK_NAMES +
	# numele scenei, deci nu se mai poate ajunge la ea prin index — dar Track09
	# e in continuare in repo ca banc de test si sondele il incarca PE CALE.
	# Stearsa, un `--only` pe Track09 ar primi baza -1 si ar trece cu orice cifra.
	"Alpii (Track09)": 21,
	"Baikal (Track10)": 70,
	# 191, nu 190: linia veche era deja depasita PE MAIN (masurat 192 cu
	# Track11 si lava neatinse, oct 2026) — a derivat la un merge fara ca
	# cineva s-o actualizeze, si `verify_local.sh` nu ruleaza garda asta, deci
	# n-a sarit nimeni. Asezarea lavei pe teren (#512) a coborat-o la 191:
	# crusta lipita de panta ocupa mai putin din banda decat placa plutitoare.
	# Blocajele raman in marea lor parte `stage_col` pe "Scurtatura de lava" —
	# adica GIMMICK-ul, limba care inchide ruta scurta, nu un defect.
	"Stromboli (Track11)": 191,
	"Chongqing (Track12)": 146,
	"Cappadocia (Track13)": 11,
	"Serengeti (Track14)": 9,
	"Machu Picchu (Track15)": 20,
	# Fiordland (Track16), masurat dupa fundatia de decor (DecorManual +
	# 8 zone, orizont, bus_model, avalansa) — 8 raportari, toate atribuite
	# geometriei INTENTIONATE a pistei: 3x TunnelPortal (tubul Homer,
	# frac 0.700), 3x ChannelKicker (kickerul Bowen, frac 0.850-0.855) si
	# 2x RoadTop pe scurtatura ("drumul vechi din padure", frac 0.895-0.900,
	# treapta scurtaturii). Niciuna dintre piesele plasate in acest val
	# (stirling_ledge, torrent_chute, chasm_bridge_rail,
	# traffic_light_pole) nu apare in raportare. Baza = 8, CIFRA MASURATA,
	# fara marja: o marja ascunde exact prima piesa pusa pe banda (memoria
	# garda-fara-linie-de-baza-iese-zero). Sabotaj verificat: 9 > 8 = REGRESIE.
	#
	# RIDICATA la 11 (podetul Chasm, TrackChannel + LiftBridgeHazard.
	# static_deck, frac ~0.406-0.424): +3 raportari noi, toate pe verificarea
	# INAINTE (coridorul din fata, care NU se filtreaza dupa DRIVABLE — "un
	# carosabil perpendicular pe directia de mers e tot un zid, oricum l-ar
	# chema", comentariul de mai jos), niciuna pe lateral (`lat=`), care ar
	# fi insemnat coliziune REALA in banda: RampNear la 0.400 (4.42 m),
	# RampFar la 0.420 (3.33 m si 2.99 m, doua inaltimi de raycast pe aceeasi
	# rampa). Exact clasa deja acceptata la Okinawa (Track08, baza 18):
	# rampele podurilor sunt geometrie ascendenta intentionata, nu zid — se
	# vad in fata razei fiindca sunt sosea, nu fiindca blocheaza. Masurat de
	# 3 ori, identic la bit (fara fizica implicata, doar geometrie statica).
	# Sabotaj (stalp pe banda, --sabotaj): 14 > 11 = REGRESIE, verificat.
	#
	# RIDICATA din nou la 13 (runda 3, podetul Chasm remutat pe portiunea
	# DREAPTA a soselei — frac 0.4007, sageata 0,018 m — ca sa nu mai poarte
	# masinile in banda in curba, cauza reala a repunerilor BridgeFall
	# gasita cu AI_UNSTICK_TRACE=1). Golul e acum mai scurt (19 m fata de
	# 37 m), deci rampele cad pe alte fractii si RampFar ajunge sa fie
	# vizibil la INCA o inaltime de raycast (0.4/1.0/1.6 in loc de 0.4/1.0):
	# +2 fata de runda precedenta, tot pe INAINTE, tot RampNear/RampFar, zero
	# pe lateral. Masurat de 3 ori, identic la bit. Sabotaj: 16 > 13 =
	# REGRESIE, verificat.
	"Fiordland (Track16)": 13,
	# Jodhpur (Track17), armat la fundatia gauntlet-ului de POI (ramura
	# jodhpur/poi-fundatie): 28 raportari, masurat de 5 ori la rand pe stari
	# succesive ale fundatiei (curat, DecorManual + 8 zone goale, CityFill),
	# identic de fiecare data. TOATE pe `AlleyGatePostA/B` (14 + 14) — stalpii
	# portii de 4 m din gura ulicioarei (`AlleyGate`, half_opening 2,0 pe banda
	# de 3,2): ingustarea e gimmick-ul scurtaturii, deci contact legitim, ca
	# oalele de pe Cappadocia. Nimic pe bucla principala. Baza = cifra
	# masurata, fara marja (vezi Fiordland mai sus): prima piesa pusa pe banda
	# de un constructor de POI trebuie sa pice garda. Sabotaj verificat.
	# +3 la integrarea reliefului (jodhpur/poi-integrare): `ChannelKicker`
	# pe INAINTE la 0.875-0.880 — rampa sariturii Devkund (G2), obstacolul
	# intentionat pe care se sare, ca RampNear/RampFar la Fiordland.
	"Jodhpur (Track17)": 31,
	# Kyoto (Track18), armat la traseul gol (§7 pasul 2-3, fara decor): 3
	# raportari, masurate de 3 ori, identic — 2 la frac 0.305 pe INAINTE
	# (`ChannelKicker`, trambulina sariturii de pe scena Kiyomizu, h=0.4 si
	# 1.0, obstacolul pe care se sare, ca la Devkund) si 1 la 0.585 pe INAINTE
	# (`TerrainBody` la 5,1 m, h=0.4: iesirea din arcul lui E, unde soseaua
	# coboara 10% si terenul de 7,9 m al grilei sta cu pana la 0,9 m peste
	# asfalt — vezi ProbeBuried, +0.93 m). Nimic in tunelul de torii. Baza =
	# cifra masurata, fara marja: prima piesa de decor pusa in banda trebuie sa
	# pice garda. Sabotaj (`--sabotaj`) verificat la armare.
	"Kyoto (Track18)": 3,
	# Monument Valley (Track19), armat la traseul gol cu hazardele (4 oct 2026):
	# 3 raportari, masurate de 3 ori, identic — 1 la frac 0.780 pe lateral
	# (`@AnimatableBody3D`, calul din G aflat la ceasul 0: hazard de traversare
	# INTENTIONAT, corp cinematic cu fanta pe banda larga de 8 m) si 2 la 0.835
	# pe INAINTE (`ChannelKicker`, trambulina sariturii peste albia secata G2 —
	# gol 8 m —, ca RampNear/RampFar la Fiordland). Era 4 cu golul de 12 m
	# (3 pe kicker); falezele DOAR in defileu (`cliffs_gorge_only`) n-au schimbat
	# cifra. Nimic pe bucla in rest. Baza =
	# cifra masurata, FARA marja: prima piesa de decor pusa in banda trebuie sa
	# pice garda. Sabotaj (`--sabotaj`) verificat la armare.
	"Monument Valley (Track19)": 3,
	# Okinawa (Track20), fundatia (traseu + pod + hazarde + decor provizoriu, 7 oct
	# 2026): 4 raportari, masurate de 3 ori, identic — toate la frac 0.665-0.670 pe
	# INAINTE si toate PODUL RIDICATOR, obstacolul intentionat al pistei: `RampNear`
	# (h=1.0, la 1.75 m), `LiftSpan` (h=1.6, la 3.67 m, traveea la ceasul de repaus) si
	# `RampFar` (h=0.4 si h=1.0, la 5.5-5.8 m, cealalta buza). Poarta provizorie de la 0.43
	# (torii scalat ca sa-i incapa 12 m de drum) a dat 18 raportari cat a fost la scara
	# uniforma 3.2 (golul dintre picioare ~6 m): corectata, zero. Baza = cifra masurata,
	# FARA marja: prima piesa de decor pusa in banda trebuie sa pice garda. Sabotaj
	# (`--sabotaj`) verificat la armare.
	"Okinawa (Track20)": 4,
	# Transfagarasan (Track21), fundatia (traseu + hazarde + apa + decor provizoriu, 10 oct
	# 2026): 2 raportari (cu gol de 12 m; 3 la gol 16 m), masurate de 3 ori, identic — toate la frac 0.675 pe INAINTE,
	# toate `ChannelKicker`, trambulina sariturii peste paraul Balea (G): obstacolul
	# intentionat al pistei (h=0.4 la 4,2 m si h=1.0 la 1,6 m). Portalurile provizorii
	# (`coliziune = none`), peretii de zapada si blocurile de langa ace NU intra in banda.
	# Baza = cifra masurata, FARA marja. Sabotaj (`--sabotaj`) verificat la armare.
	#
	# 2 -> 3 (14 oct 2026, nivel-tema, N12a): a treia raportare e URSUL (`Urs`, hazardul
	# de la 0.200: `AnimatableBody3D` la lat=+2.3, adica pe banda). Ursul are acum un
	# hit-box REAL (1,07 x 1,38 x 2,58 m; vaca avea ~0,24 x 0,48 x 0,85 m si practic
	# nu se lovea), iar sonda il vede corect ca obstacol pe banda principala. Decizia
	# dezvoltatorului (14 oct 2026) e (a): ursul ramane obstacol greu, deci cifra 3
	# e INTENTIONATA, nu o regresie. Baza = cifra masurata, FARA marja: un al patrulea
	# obstacol pe banda trebuie sa pice garda. Sabotaj (`--sabotaj`) verificat la armare.
	"Transfagarasan (Track21)": 3,
	# Ha Long (Track22), fundatia + pontoane + banda de maree (14 oct 2026):
	# O raportare, la frac 0.790 lat=+2.0, collider `@AnimatableBody3D@134` —
	# adica JONCA (SlidingHazard in TRAVERSARE). E obstacolul INTENTIONAT al
	# pistei, pe mijlocul podetului de plute: un corp care traverseaza
	# carosabilul prin design, exact ca `ChannelKicker` pe Track21.
	# Pontoanele NU intra in banda (placile lor sunt carosabil, nu obstacol).
	#
	# ARMAREA A GASIT UN DEFECT REAL, inchis inainte de a fixa cifra: banda de
	# maree era coborata 0.7 m sub drum si dadea **20 de blocaje** —
	# `TrackSideSampler._carve_branches` sapa terenul la cota benzii minus
	# `BRANCH_DROP` (0.25), dar la CAPETE `TrackBranch` racordeaza la cota
	# buclei, deci terenul rămâne sus si blocheaza intrarea (TerrainBody in
	# fata, la 0.09-5.3 m). Baleiat: 0.0 -> 1, 0.25 -> 17, 0.45 -> 13. Adica
	# ORICE cota proprie de banda blocheaza capetele. Banda sta acum pe cota
	# drumului, iar terasa "scufundata", daca o vrem, cere sapatura proprie
	# (`custom_hollows`) sau o rapa — nu o cota de banda.
	#
	# Baza = cifra masurata, FARA marja. Sabotaj verificat la armare.
	"Ha Long (Track22)": 1,
	# Carrara (Track23), armata la montajul valului 1 al kitului (27 oct 2026): 9 raportari,
	# masurate de 3 ori INAINTE de montaj si de 3 ori DUPA, identic. Toate sunt hazarde
	# intentionate ale pistei, niciuna din piesele montate: 4 la frac 0.050 (`@StaticBody3D`,
	# corpul EXCAVATORULUI pe dreapta piazzale-ului: lat=+1.7 si INAINTE la 2,59 m pe cele trei
	# inaltimi) si 5 la frac 0.685 (`@AnimatableBody3D`, CAMIONUL 2 pe banda lui, la intrarea
	# pe pod). Derrick-ul, sania, portalurile, viaductul si decorul din A/C/F nu apar.
	# Baza = cifra masurata, FARA marja. Sabotaj (`--sabotaj`) verificat la armare.
	# 9 -> 13 (31 oct 2026, sala galeriei D): cele 4 noi sunt STALPII salii, gimmick-ul de linie din
	# brief §2 POI D („doi stalpi lasati in picioare PE carosabil, alegi stanga sau dreapta"):
	# `D_StalpSala1_col` la 0.515 (lat +0.0 si -2.7: stalpul sta la -1.5) si `D_StalpSala2_col` la
	# 0.530 (lat +0.0 si +2.7: stalpul sta la +1.5). Sala are 16 m, deci sondele de +-1/3 cad la
	# +-2.7 m; fanta pe langa fiecare stalp e de 5 m pe o parte si 8 m pe cealalta (zona_d.HALL).
	"Carrara (Track23)": 13,
	# Angkor (Track24), armata la pasul 6 (brief angkor.md §7, 6 nov 2026): 7 raportari, masurate
	# de 2 ori, identic — TOATE pe turnurile Bayonului de pe terasa E (`Obstacole/BayonTurn0..2`,
	# frac 0.430-0.455): 2 + 2 pe lateral si 3 pe INAINTE (h 0.4/1.0/1.6). Turnurile PE carosabil
	# sunt hazardul-semnatura nr. 2 (decizia V2: langa axa, trecere pe ambele parti, podea de linie
	# 0,62 — `tools/probe_angkor_pas6.gd`), deci exceptie NUMITA, ca oalele de pe Cappadocia.
	# Balustradele de gresie de pe caile peste sant (stil 3) si perdeaua de liane nu apar. Baza =
	# cifra masurata, fara marja (memoria `garda-fara-linie-de-baza-iese-zero`).
	# Kitul Angkor (val 2, 6 nov 2026): +34 pe radacina-rampa de la iesirea scurtaturii
	# (`RadacinaRampa_col`, suprafata de rulare, scuzata pe nume ca podea): toate pe testul INAINTE la
	# h 0,4/1,0 — raza orizontala loveste panta de 17% in fata, ca la `FlyoffRamp`. 7 + 34 = 41.
	# Prin templu (19 nov 2026, B rescris: soseaua trece prin Angkor Wat, turul are 207 puncte de
	# control in loc de 201): 41 -> 48. Turnurile Bayonului dau acum 10 raportari in loc de 7 (aceleasi
	# trei corpuri, neatinse; statiile sondei cad in alte locuri pe un tur mai lung), iar cele 5
	# gonguri din templu dau 4 (`GongDisc`, frac 0.085 si 0.105): hazardul cerut de dezvoltator, pus PE
	# carosabil dinadins, cu o trecere curata pe fiecare rand (`tools/probe_angkor_templu.gd`, (f)).
	# In tub (0.076-0.113) nimic altceva: peretii stau pe marginea soselei. 34 + 10 + 4 = 48, masurat
	# de 2 ori.
	# Templul vertical (6 dec 2026, F rescris: rampa in spirala intr-un templu gol, 223 de puncte de
	# control): 48 -> 47. In F (frac 0,476-0,684) nicio raportare: zidurile si statuile de foc stau in
	# afara drumului, iar etajele elicei sunt la 16,8 m unul de altul (sonda nu ia tablierul de sus drept
	# obstacol). Restul sunt hazardele vechi, neatinse; statiile sondei cad altfel pe un tur mai lung. Prima varianta a
	# lui F (serpentina plata, nepublicata in main) ajunsese la 68, din care +17 `TerrainBody` pe
	# scurtatura, fiindca ridicase aterizarea sariturii la +13,4; aici capatul lui F e iar la +9,4.
	# Podul coborat (Piste vii, dec 2026): 47 -> 115. Toate cele +68 sunt `BaraBariera`, bariera
	# `TimedGate` din poarta-copac a galeriei Ta Prohm (25 m pe banda), INCHISA implicit (o deschide
	# placa de pe bucla, 6 s): pe testul INAINTE, la h 0,4/1,0/1,6, din statiile de dinaintea ei.
	# E zidul cerut, exceptie NUMITA ca turnurile Bayonului; restul celor 47 neatinse, masurat.
	# Stalpii barierei stau in trunchiul portii-copac si nu apar. Daca bariera pleaca, baza revine
	# la 47.
	"Angkor (Track24)": 115,
	# San Francisco (Track25), armata la pasul 2 (brief san_francisco.md §7, 11 nov 2026): traseul
	# gol, plus geometria gri a serpentinelor (straturile retrase 2 m, fatadele la 1 m, acostamentul
	# la cota drumului — `SerpentineGri`). 0 raportari, masurate de 2 ori. Baza = 0, fara marja: orice
	# corp in banda e acum o regresie. Sabotaj (`--sabotaj`) verificat la armare.
	# 0 -> 6 (12 nov 2026, pasul 5, tramvaiele): toate pe `@AnimatableBody3D`, corpurile celor
	# doua TRAMVAIE (BusHazard, pe ax, in sensul cursei) la ceasul de la incarcare — 3 la frac
	# 0.135 (tramvaiul 1, pe urcare: lat +0.0 si +-2.3) si 3 la 0.690 (tramvaiul 2, la gura
	# scurtaturii: lat +0.0 si +-2.1). Hazarde intentionate, ca CAMIONUL 2 de pe Carrara. Masurat
	# de 2 ori, identic. Fara marja; sabotaj (`--sabotaj`) verificat.
	# Runda 2 (13 nov 2026, tramvaiul 2 iese spre mal inaintea gurii): tot 6 — cele 3 ale
	# tramvaiului 2 sunt acum pe INAINTE la 0.670 (h 0.4/1.0/1.6, la 5,8 m), tot corpul lui.
	# B200 (15 nov 2026, brief §7 pasul 2b: bucla reconstruita in jurul PODULUI ROSU): 6 -> 50.
	# 38 sunt DESPARTITORUL MOBIL (`MovableMedianHazard`: `Bloc*` + `Camion`, hazardul semnatura al
	# podului), pe firul lateral de +3,3 m (o treime din semilatimea de 9,8 a benzii de pe tablier):
	# unde bariera sta pe partea ta (+-3,5 m fata de axa podului) banda se ingusteaza la 8,4 m prin
	# design, iar firul interior trece prin ea. La incarcare camionul e la capatul de E: 9 pe banda
	# spre oras (frac 0.020-0.035) si 29 pe cea spre larg (0.825-0.875), cu camionul la 0.875.
	# Restul: tramvaiul 1 pe strada rotita (9, la 0.165-0.170, faza noua 0.130) si tramvaiul 2 (3,
	# INAINTE la 0.635). Masurat de 2 ori, identic; fara marja. Sabotaj (`--sabotaj`): 53 > 50, pica.
	"San Francisco (Track25)": 50,
}


## Un stalp solid FIX PE AXA benzii principale — clasa de defect vanata:
## un corp de decor (layer implicit, nu suprafata de rulare) plantat in drum.
## Numele iese in raportare, deci se vede in log ca sonda l-a gasit pe nume.
func _plant_wall(track: Track) -> void:
	var r: TrackRoute = track.routes[0]
	var n := r.baked.size()
	var i := int(SABOTAGE_FRAC * float(n)) % n
	var p: Vector3 = r.baked[i]
	var body := StaticBody3D.new()
	body.name = "STALP_DE_SABOTAJ"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SABOTAGE_SIZE
	shape.shape = box
	body.add_child(shape)
	get_tree().root.add_child(body)
	body.global_position = p + Vector3.UP * (SABOTAGE_SIZE.y * 0.5)
	print("  [sabotaj] stalp %s la frac %.3f, %s"
		% [str(SABOTAGE_SIZE), SABOTAGE_FRAC, str(body.global_position)])


func _sweep(space: PhysicsDirectSpaceState3D, track: Track,
		r: TrackRoute) -> int:
	print("")
	print("  [%s]" % r.label)
	var n := r.baked.size()
	var shape := BoxShape3D.new()
	shape.size = CAR_SIZE
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collide_with_areas = false
	var bad := 0
	var f := 0.0
	while f < 1.0:
		var i := int(f * float(n)) % n
		var p: Vector3 = r.baked[i]
		var fwd := (r.baked[(i + 1) % n] - p)
		if fwd.length() < 0.001:
			f += STEP
			continue
		fwd = fwd.normalized()
		var side := fwd.cross(Vector3.UP).normalized()
		var half: float = track.width_at_index(i)
		for lat in [0.0, -half / 3.0, half / 3.0]:
			var basis := Basis(side, Vector3.UP, -fwd)
			q.transform = Transform3D(basis,
				p + Vector3.UP * LIFT + side * lat)
			var res := space.intersect_shape(q, 8)
			for hit in res:
				var body := hit.get("collider") as Node
				if body == null:
					continue
				var nm := String(body.name)
				# PERETELE TUNELULUI DE TORII (`ToriiTunnel`) e MARGINEA culoarului, nu un
				# obstacol in el: sta la +-3,2 m, chiar la semilatimea benzii. Firele laterale
				# ale sondei se iau din profilul BUCLEI (`width_at_index`: 7,5 pe E'), deci
				# cad la +-2,5 m si caroseria (+-1,1) ajunge in zid desi masina centrata nu-l
				# atinge. Se scuza DOAR pe firele laterale: pe axa si in coridorul din fata
				# peretele ramane urmarit, deci un perete cazut in mijlocul culoarului pica.
				# (Nu s-a corectat latimea firelor: ar muta rezultatele celorlalte piste —
				# Alpii 21 -> 23 pe proba — si garda nu e locul unei astfel de schimbari.)
				if nm == "PereteTunel" and lat != 0.0:
					continue
				# Lista de suprafete de rulare scuza numele, NU orice forma cu
				# numele ala. `Shoulders` e chiar corpul care a blocat elicea
				# (o perdea de 38 m atarnata peste gura stancii): daca l-am
				# scuza pe nume, garda ar tace exact la defectul pentru care a
				# fost scrisa. Deci se scuza doar cat timp sta JOS — o suprafata
				# pe care calci, nu un zid. Cutia e ridicata cu LIFT, deci orice
				# atinge peste ~1 m fata de asfalt nu mai e podea.
				if DRIVABLE.has(nm):
					var top: float = -1e9
					var aabb_ok := false
					for ch in body.get_children():
						if ch is CollisionShape3D and ch.shape != null:
							var g: Vector3 = (ch as Node3D).global_position
							top = maxf(top, g.y)
							aabb_ok = true
					if not aabb_ok or top <= p.y + 1.0:
						continue
					nm += " (ridicat la +%.1f m fata de asfalt)" % (top - p.y)
				print("    %.3f lat=%+.1f | %s" % [f, lat, nm])
				bad += 1
		# (b) coridorul din FATA, pe axa. Nu se filtreaza dupa lista de
		# suprafete de rulare: un carosabil perpendicular pe directia de mers
		# e tot un zid, oricum l-ar chema.
		for h in [0.4, 1.0, 1.6]:
			var origin: Vector3 = p + Vector3.UP * h
			var rq := PhysicsRayQueryParameters3D.create(
				origin, origin + fwd * AHEAD_M)
			var hit := space.intersect_ray(rq)
			if hit.is_empty():
				continue
			var body := hit.get("collider") as Node
			if body == null:
				continue
			var d: float = (hit["position"] as Vector3).distance_to(origin)
			print("    %.3f INAINTE h=%.1f | %s la %.2f m"
				% [f, h, String(body.name), d])
			bad += 1
		f += STEP
	return bad
