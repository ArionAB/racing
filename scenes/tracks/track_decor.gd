class_name TrackDecor
extends RefCounted
## Decorul din jurul soselei: pietre, cactusi, tufe, mese, copaci.
##
## DOUA STRATEGII, dupa tema:
##
## [b]desert[/b] — BENZI paralele cu drumul, esantionate in arc-length. Fiecare
## banda are propriul offset, pas si continut, iar prop-urile se aseaza in
## grupuri cu goluri intre ele. Asa se obtine senzatia de canion: decorul
## URMEAZA drumul si il strange, in loc sa fie presarat prin peisaj.
##
## [b]forest[/b] — esantionare prin respingere intr-un dreptunghi, codul vechi.
## Padurea nu are nevoie sa stranga drumul, iar schimbarea ar fi rescris doua
## piste care arata bine.
##
## De ce s-a schimbat: metoda veche respingea orice pozitie mai apropiata de 15m
## de axa, deci nu PUTEA produce "lipit de drum" — de asta decorul parea rar desi
## erau 80 de prop-uri.
##
## Materialele NU se creeaza aici: `mat_provider` e cache-ul de culoare din
## [code]track.gd[/code] ([code]_flat_material[/code]). Daca decorul si-ar face
## materiale proprii, garda de draw call-uri din [code]tools/probe_decor.gd[/code]
## ar deveni oarba exact acolo unde conteaza cel mai mult.

## --- Tema forest: esantionare prin respingere (cod vechi) ---
const MAX_PLACED: int = 80
const MAX_ATTEMPTS: int = 400
const NEAR_MARGIN: float = 8.0
const FAR_LIMIT: float = 90.0

## --- Tema desert: benzi paralele cu drumul ---
##
## Tinta e 18-25 prop-uri / 100 m (style_bible §7), adica ~210-290 pe un tur de
## Dunele (1175 m) — fata de 80 cat producea metoda veche pe toata suprafata.
##
## ATENTIE la pas: numarul final NU e lungimea / pas. Fiecare slot se produce pe
## AMBELE laturi, gruparea adauga 2-5 sateliti, iar jitterul longitudinal mai
## strecoara sloturi. Prima incercare (pas 9/7/14) a scos 882 de prop-uri, de
## patru ori peste tinta, si a spart pragul de triunghiuri din garda. Pasii de
## mai jos sunt calibrati pe numaratoarea reala, nu pe calculul naiv.
##
## `off_min`/`off_max` sunt distante fata de MARGINEA asfaltului, nu fata de axa.
## `collide` fals inseamna mesh fara corp fizic: treci prin el.
const BANDS := [
	# Lipita de drum. Da ingustimea canionului, dar NU exista fizic — style_bible
	# §2 cere prop-uri la 2-4m, iar la distanta aia coliziunea ar face cursa
	# nejucabila (is_on_road taie viteza deja de la 7.5m de axa).
	{"name": "hug", "off_min": 1.5, "off_max": 4.0, "spacing": 9.0,
		"collide": false, "cluster": 0.30},
	# Prima banda cu coliziune. La 4m de margine, primul contact posibil e la 11m
	# de axa — adica 3.5m DUPA ce ai incasat deja penalizarea de offroad.
	{"name": "mid", "off_min": 4.0, "off_max": 11.0, "spacing": 17.0,
		"collide": true, "cluster": 0.50},
	# Fundal apropiat: piese mari, dese.
	{"name": "back", "off_min": 11.0, "off_max": 26.0, "spacing": 24.0,
		"collide": true, "cluster": 0.45},
	# Fundal DEPARTAT — stratul care lipsea (#147).
	#
	# Masurat in vederea soferului: benzile se opreau la 26 m, iar siluetele de
	# orizont incep la 150 m de centroid cu 95 m degajare fata de sosea. Intre
	# ele nu era NIMIC, si banda aia goala umple jumatate din cadru pe portiunile
	# unde falezele stau doar pe o parte (dreapta pistei Dunele: 85% acoperire
	# fata de 97% pe stanga, cu felii intregi sub 30%). Exact diferenta dintre
	# panourile BEFORE si AFTER din conceptul de referinta: nu lipseau obiecte
	# langa drum, lipsea un PLAN INTERMEDIAR.
	#
	# Rara si fara coliziune intentionat: la 26-58 m esti demult in afara
	# soselei, iar un colizor acolo nu e gameplay, e o capcana in care te
	# opresti dupa un fly-off ratat.
	#
	# `props_only`: pe insula banda asta ar cadea in MARE. Poarta e pe setul de
	# prop-uri, nu pe numele temei — aceeasi separare "ce" / "unde" ca la `build`.
	# Lista, nu un singur nume: muntele o cere din exact acelasi motiv ca
	# desertul (padurea de pe flancuri E masa care da scara), iar fara ea
	# Alpii pierdeau tocmai stratul dintre 26 m si siluetele de orizont.
	#
	# Pas 52 -> 32 si grupare 0.25 -> 0.40: la 52 iesea o piesa la ~30 m de
	# traseu, adica exact cat sa se vada ca sunt puse cu pipeta. Referinta are
	# formatiuni CONTINUE, nu jaloane — drumul trebuie sa arate sapat intr-un
	# masiv, nu pus pe o campie cu pietre presarate.
	{"name": "far", "off_min": 26.0, "off_max": 58.0, "spacing": 32.0,
		"collide": false, "cluster": 0.40, "props_only": ["desert", "alpine", "baikal"]},
]
## Pasii din `BANDS` sunt calibrati pe DESERT, unde tinta e masa continua de
## canion: drumul trebuie sa arate sapat intr-un masiv, nu pus pe o campie cu
## pietre presarate. Alte seturi de prop-uri cer alta densitate si o declara aici.
##
## Insula ramane la pasii dinaintea indesirii, din doua motive care nu tin de
## estetica: un palmier costa de cateva ori cat o stanca de canion (banyan 4852
## de triunghiuri fata de ~230), iar Okinawa e deja pista cea mai grea din
## proiect. Aceeasi densitate ca pe desert ar duce-o direct in plafon.
## Cheile suprascrise sunt aceleasi ca in `BANDS` (`spacing`, `cluster`).
## Gruparea conteaza la fel de mult ca pasul: prima incercare suprascria doar
## pasul si Okinawa tot a crescut cu 26.000 de triunghiuri, fiindca `cluster`
## ramasese cel de desert si fiecare prop principal trage dupa el 2-5 sateliti.
const BAND_OVERRIDES := {
	"island": {
		"mid": {"spacing": 25.0, "cluster": 0.45},
		"back": {"spacing": 42.0, "cluster": 0.35},
	},
	# Okinawa (Track20): ACELEASI sloturi ca insula (stancile de corali raman
	# unde erau), vegetatia vine din covorul `_build_oki_carpet`.
	"okinawa": {
		"mid": {"spacing": 25.0, "cluster": 0.45},
		"back": {"spacing": 42.0, "cluster": 0.35},
	},
	# Muntele merge in DIRECTIA OPUSA insulei: mai des, nu mai rar.
	#
	# O padure de conifere e, prin definitie, o masa continua — la densitatea
	# de desert ies molizi razleti pe pajiste, adica parc, nu padure (vazut pe
	# prima captura din vederea soferului: se numarau copacii). Isi permite
	# densitatea fiindca piesele sunt IEFTINE: un molid costa 192-340 de
	# triunghiuri, fata de 4852 cat costa un banyan pe insula.
	#
	# Gruparea urcata la 0.55/0.60 face restul: coniferele cresc in pilcuri,
	# nu la distante egale. Pe banda lipita de drum gruparea ramane JOASA
	# (0.30, ca in BANDS) — un pilc acolo ar fi un zid la 2 m de asfalt.
	# Pasii au crescut o data, cand crestele de orizont (#225) au adaugat
	# geometrie si pista a trecut pragul: 12/15/19 -> 14/17/21. Nu s-a taiat
	# din DENSITATE ci din numarul brut de piese, iar diferenta pe ecran e
	# invizibila — gruparea ramane la 0.55-0.60, deci padurea are in
	# continuare pilcuri, doar ca pilcurile sunt cu ~15% mai putine.
	"alpine": {
		"mid": {"spacing": 14.0, "cluster": 0.55},
		"back": {"spacing": 17.0, "cluster": 0.60},
		"far": {"spacing": 21.0, "cluster": 0.55},
	},
}

## Cati sateliti primeste un prop cand pica zarul de grupare, si in ce raza.
const CLUSTER_MIN: int = 2
const CLUSTER_MAX: int = 5
const CLUSTER_RADIUS: float = 3.5
## In zonele de franare banda lipita se goleste si cea de mijloc se retrage.
const BRAKING_MIN_OFFSET: float = 8.0


## Construieste tot decorul si il intoarce sub un singur nod.
##
## `mode` vine din tema pistei (Track.themes(), cheia "decor"), nu din numele
## temei. Inainte era chiar numele — `if theme == "desert"` — ceea ce lega
## strategia de asezare de o pista anume: o tema noua care voia benzi trebuia
## sa se prefaca ca e desert sau sa adauge inca un `or`.
##   "bands"   — benzi paralele cu drumul, densitatea din style_bible §7
##   "scatter" — esantionare prin respingere in dreptunghi (metoda veche)
##   "none"    — nimic procedural (oras asezat de mana, Chongqing)
##
## `mat_provider` = Callable(Color) -> StandardMaterial3D.
## `props` alege CE se aseaza; `mode` alege UNDE. Sunt doua decizii separate,
## si trebuiau sa fie: insula foloseste aceeasi strategie de benzi ca desertul
## (densitatea din style_bible §7 e cea corecta), dar cu palmieri in loc de
## cactusi. Cat timp ambele veneau din acelasi sir "desert", nu se putea una
## fara cealalta.
static func build(sampler: TrackSideSampler, mode: String, seed_value: int,
		mat_provider: Callable, props: String = "desert",
		blockers: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = "Decor"
	# Un singur nod misca toata vegetatia. Se pune primul, ca _add_scatter sa-l
	# gaseasca dupa nume fara sa-l caram prin sase semnaturi de functie.
	var sway := SwayDriver.new()
	sway.name = "Sway"
	root.add_child(sway)
	if sampler.point_count() == 0 or mode == "none":
		return root
	if mode == "bands":
		_build_bands(root, sampler, seed_value, mat_provider, props, blockers)
	else:
		_build_scattered(root, sampler, seed_value, mat_provider)
	# Decorul iese de aici cate un nod per prop, cum a fost mereu. Cine il coace
	# in MultiMesh e Track._build_world_decor, dupa ce l-a primit — vezi
	# TrackDecorBatch pentru de ce coacerea e o trecere separata si nu se emite
	# direct in buffere.
	return root


## Benzi paralele cu drumul. Continutul lor vine din `props`, nu de aici.
static func _build_bands(root: Node3D, sampler: TrackSideSampler,
		seed_value: int, mat_provider: Callable, props: String,
		blockers: Array = []) -> void:
	# Evidenta stancilor SOLIDE deja asezate (x, z, raza siluetei). Traverseaza
	# toate benzile fiindca un buzunar se poate forma si intre benzi.
	var solids: Array[Vector3] = []
	# Monument Valley: plantele benzii se "usuca" (extrageri de rng fara
	# instante), covorul de dupa bucla e singura vegetatie. Vezi `_mv_dry`.
	# `--mv-legacy-scatter`: vechea vegetatie (slot cu un singur tip), pentru
	# capturi A/B inainte/dupa si pentru sonde. Fara steag, covorul.
	var carpet := props == "monumentvalley" and \
		not OS.get_cmdline_user_args().has("--mv-legacy-scatter")
	_mv_dry = carpet
	# Okinawa: aceeasi idee ca la Monument — slotul benzii pastreaza stancile si
	# maruntisurile, dar arborii/tufele lui sunt "uscate" (aceleasi extrageri de
	# rng, nicio instanta), iar vegetatia o da covorul de dupa bucla.
	var oki := props == "okinawa"
	_oki_dry = oki
	for band in BANDS:
		# Benzile cerute de un anumit set de prop-uri (vezi `far`) nu apar pe
		# celelalte teme.
		if band.has("props_only") and not (props in (band["props_only"] as Array)):
			continue
		# Un rng PER BANDA: asa poti itera pe densitatea benzii de mijloc fara sa
		# se mute si pietricelele de langa drum.
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + hash(band["name"])

		var container := Node3D.new()
		container.name = "Band_%s" % band["name"]
		root.add_child(container)

		var step: float = float(band["spacing"])
		var clump: float = float(band["cluster"])
		var over: Dictionary = BAND_OVERRIDES.get(props, {})
		if over.has(band["name"]):
			var b: Dictionary = over[band["name"]]
			step = float(b.get("spacing", step))
			clump = float(b.get("cluster", clump))

		var skip := 0
		for spec in sampler.sample_band(step, band["off_min"],
				band["off_max"], rng):
			# Golurile sunt la fel de importante ca prop-urile: fara ele iese un
			# covor uniform, nu ritmul "ingramadit / gol" din referinta.
			if skip > 0:
				skip -= 1
				continue
			if not _allowed(spec, band):
				continue
			if _inside_blocker(spec.position, blockers):
				continue
			_place_band_prop(container, spec, band, rng, mat_provider, props,
				false, sampler, solids, blockers)
			if rng.randf() < clump:
				_place_satellites(container, sampler, spec, band, rng, mat_provider,
					props, solids, blockers)
				skip = 2
	if carpet:
		_mv_dry = false
		_build_mv_carpet(root, sampler, seed_value, blockers)
	if oki:
		_oki_dry = false
		_build_oki_carpet(root, sampler, seed_value, blockers)


## Cati metri liberi trebuie sa ramana intre marginea asfaltului si silueta unei
## stanci solide din banda lipita de drum.
##
## 2 m, si cifra vine din penalizarea de offroad, nu din estetica: `is_on_road`
## taie viteza de la 7.5 m de axa, adica la 0.5 m dupa marginea asfaltului. Cu
## umarul asta, prima piatra pe care o poti atinge sta la 2 m dincolo de linia
## unde ai incasat deja penalizarea — destul cat sa scoti o roata pe nisip si sa
## te intorci, cum a fost mereu intentia benzii.
const HUG_SHOULDER: float = 2.0
## Marja peste prag la impingere, si toleranta la verificarea de dupa.
const SHOULDER_EPS: float = 0.05

## Cat spatiu liber trebuie sa ramana intre siluetele a doua stanci SOLIDE.
## Masina are 1.8 m latime; 2.6 m ii lasa loc sa treaca printre ele fara sa se
## infiga. Sub pragul asta, a doua stanca ramane fantoma — vezi _claim().
const SOLID_GAP: float = 2.6


## Argumentul `shoulder` pentru _add_canyon_rock: unde e drumul si incotro e
## afara. Gol daca n-avem sampler (apelanti vechi) — atunci regula nu se aplica.
static func _shoulder(sampler: TrackSideSampler, spec: TrackDecorSpec,
		solids: Array[Vector3], blockers: Array = []) -> Dictionary:
	if sampler == null:
		return {}
	return {"sampler": sampler, "out": spec.normal_out, "gap": HUG_SHOULDER,
		"solids": solids, "blockers": blockers}


## Punctul cade in interiorul unei amprente de faleza?
##
## Ce rezolva: falezele si decorul se construiesc independent, iar samplerul
## aseaza prop-urile pe cota terenului fara sa stie ca acolo sta deja un perete
## de 10 m. Masurat pe Dunele (tools/probe_decor_overlap.gd), 313 piese ajungeau
## INTEGRAL in interiorul unei sectiuni de faleza — tufe, pietricele, chiar si
## stanci mici.
##
## Efectul nu e "nu se vad, deci nu conteaza". O piesa ingropata are fete care
## cad exact pe suprafata gazdei, iar doua suprafete coplanare se bat pe
## adancime: la 60 km/h asta citeste ca peretele ar fi transparent si s-ar vedea
## ceva prin el. Vegetatia agraveaza, fiindca materialul ei e fara backface
## culling (Palette.foliage_material) — deci se vede si pe dos.
##
## Dreptunghi orientat, nu cerc: o sectiune are 15 m latime si ~6 m adancime, iar
## un cerc circumscris ei ar goli o raza de 8 m in jurul fiecarui perete, adica
## exact fasia de nisip pe care decorul trebuie s-o umple.
##
## `EDGE_KEEP` UMFLA dreptunghiul, nu il strange, si asta e o corectie masurata:
## testul se face pe punctul slotului, dar piesa care ajunge acolo are si ea
## marime. Cu marginea stransa cu 0.4 m mai ramaneau 93 de piese ingropate, mai
## ales tufe si stanci mici a caror geometrie intra in perete desi originea lor
## statea in afara. Umflata cu 0.7 m, un prop cu raza tipica de sub un metru nu
## mai are cum sa ajunga cu jumatate din el in piatra.
##
## Nu mai mult: piesele lipite de BAZA peretelui sunt bune, ascund linia de
## contact dintre stanca si nisip. Se taie ce intra in perete, nu ce se sprijina
## de el.
const EDGE_KEEP: float = -0.7

static func _inside_blocker(pos: Vector3, blockers: Array) -> bool:
	for b: Dictionary in blockers:
		var d: Vector3 = pos - (b["pos"] as Vector3)
		d.y = 0.0
		if absf(d.dot(b["right"])) > float(b["hx"]) - EDGE_KEEP:
			continue
		if absf(d.dot(b["fwd"])) > float(b["hz"]) - EDGE_KEEP:
			continue
		return true
	return false


## Regulile de siguranta, citite din steagurile pe care le-a calculat samplerul.
static func _allowed(spec: TrackDecorSpec, band: Dictionary) -> bool:
	# Rapa declarata: acolo terenul e sapat intentionat, ca sa existe unde sa cazi.
	# Un cactus plutind peste prapastie ar strica exact efectul.
	if spec.is_ravine:
		return false
	# Veto-ul pistei pe fractie (vezi set_frac_veto): pe drumul de gheata al
	# Baikalului nu cresc pini pe placa.
	if _frac_veto.is_valid() and bool(_frac_veto.call(spec.frac)):
		return false
	if spec.is_braking:
		# 8m liberi in zonele de franare (style_bible §7).
		if band["name"] == "hug":
			return false
		if spec.offset < BRAKING_MIN_OFFSET:
			return false
	# Nimic inalt in apex pe partea interioara: acolo se citeste iesirea din viraj.
	if spec.is_apex and not spec.is_exterior and band["name"] != "hug":
		return false
	return true


## Piesele marunte din jurul unui prop principal.
##
## O GRUPARE ARE CEL MULT O PIESA SOLIDA — cea principala. Satelitii se pun cu
## `satellite = true`, iar stancile se uita la steagul asta si raman fantoma.
##
## Nu e o scutire de dragul performantei, e regula care tine umarul jucabil: o
## grupare imprastie 2-5 sateliti intr-o raza de 3.5 m, si trei bolovani solizi
## atat de aproape incadreaza un buzunar in care masina se infige. Ce lovesti
## ramane piatra cea mai mare din grup; prin cele mici din jurul ei treci fara
## sa observi ca n-au fizica, fiindca tocmai te-a oprit sora lor.
static func _place_satellites(parent: Node3D, sampler: TrackSideSampler,
		spec: TrackDecorSpec, band: Dictionary, rng: RandomNumberGenerator,
		mat_provider: Callable, props: String,
		solids: Array[Vector3] = [], blockers: Array = []) -> void:
	var count := rng.randi_range(CLUSTER_MIN, CLUSTER_MAX)
	# Marginea benzii, in distanta fata de AXA drumului. Un satelit nu are voie
	# sa treaca de ea, oricat de norocos ar fi unghiul lui.
	var floor_dist := sampler.half_width() + float(band["off_min"])
	for i in count:
		var sat := TrackDecorSpec.new()
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(1.0, CLUSTER_RADIUS)
		sat.position = spec.position + Vector3(cos(angle), 0.0, sin(angle)) * dist
		# Imprastierea alege un unghi LIBER in jurul propului principal, deci
		# jumatate din unghiuri trag satelitul SPRE sosea — pana la 3.5 m, dintr-o
		# banda care incepe la 1.5 m de asfalt. Rezultatul se vedea in joc: pe
		# Dunele, cinci stanci aveau silueta peste asfalt (pana la 0.80 m in
		# banda de rulare), si toate erau sateliti. Bookkeeping-ul de mai jos
		# (`sat.offset`) nici nu observa — el aduna o medie, nu masoara unde a
		# ajuns piesa.
		#
		# Aici se masoara distanta REALA pana la cea mai apropiata bucla de sosea
		# (inclusiv scurtaturi si portiunea care trece pe langa ea insasi), iar
		# satelitul prea apropiat se impinge inapoi pe raza lui, in loc sa fie
		# aruncat: un gol in grupare s-ar vedea, o piesa mutata cu 40 cm nu.
		var slack := sampler.clearance_at(sat.position) - floor_dist
		if slack < 0.0:
			var out_dir := (sat.position - spec.position)
			out_dir.y = 0.0
			if out_dir.length() > 0.001:
				sat.position -= out_dir.normalized() * (dist * 2.0)
			if sampler.clearance_at(sat.position) < floor_dist:
				continue
		# ...si nici in canal, din acelasi motiv pentru care nu are voie nici
		# slotul principal (vezi TrackSideSampler._make_spec). Verificarea de
		# acolo NU acopera satelitii: ei se imprastie pana la CLUSTER_RADIUS
		# DUPA ce parintele a trecut testul, deci un slot bun de pe malul rapei
		# putea arunca o piesa dincolo de buza. Asa a ajuns o cabana sa pluteasca
		# peste albia paraului din Alpii — se vede in snapshots/alpii.png de la
		# prima randare a canalului.
		if sampler.channel_mix(sat.position.x, sat.position.z) > 0.3:
			continue
		# Satelitul s-a imprastiat pana la CLUSTER_RADIUS fata de propul principal,
		# deci cota lui nu mai e cea masurata acolo.
		sat.position.y = sampler.ground_y(sat.position.x, sat.position.z)
		sat.normal_out = spec.normal_out
		sat.along = spec.along
		sat.index = spec.index
		sat.frac = spec.frac
		sat.side_sign = spec.side_sign
		sat.offset = spec.offset + dist * 0.5
		sat.is_exterior = spec.is_exterior
		sat.is_elevated = spec.is_elevated
		sat.is_apex = spec.is_apex
		sat.is_braking = spec.is_braking
		if _inside_blocker(sat.position, blockers):
			continue
		_place_band_prop(parent, sat, band, rng, mat_provider, props, true,
			sampler, solids, blockers)


## Ce se aseaza intr-o banda. Sateliti = piese mai mici decat propul principal.
static func _place_band_prop(parent: Node3D, spec: TrackDecorSpec,
		band: Dictionary, rng: RandomNumberGenerator, mat_provider: Callable,
		props: String, satellite: bool = false,
		sampler: TrackSideSampler = null,
		solids: Array[Vector3] = [], blockers: Array = []) -> void:
	if props == "island" or props == "okinawa":
		# Fractia se transmite fiindca UN prop insular depinde de sector
		# (trestia de zahar). Restul o ignora — vezi CANE_FRAC_MIN.
		_place_island_prop(parent, spec.position, band, rng, mat_provider,
			satellite, spec.frac)
		return
	if props == "alpine":
		_place_alpine_prop(parent, spec, band, rng, mat_provider, satellite)
		return
	if props == "baikal":
		_place_baikal_prop(parent, spec, band, rng, mat_provider, satellite)
		return
	if props == "stromboli":
		_place_stromboli_prop(parent, spec, band, rng, mat_provider, satellite)
		return
	if props == "monumentvalley":
		_place_monumentvalley_prop(parent, spec, band, rng, mat_provider,
			satellite, sampler, solids, blockers)
		return
	var pos := spec.position
	match band["name"]:
		"hug":
			# Banda lipita de drum avea DOAR scatter — tufe si pietricele de sub
			# 1 m, care la 30 m in fata masinii dispar in nisip. O treime din ea
			# primeste acum stanci mici de canion: singurele obiecte de langa
			# asfalt care au silueta peste linia orizontului si strang cadrul.
			#
			# Astea SUNT solide, spre deosebire de restul benzii. Regula "banda
			# lipita n-are fizica" s-a scris cand in ea intrau doar pietricele sub
			# 60 cm, unde a trece prin ele nu se vede. Stancile mici au ajuns aici
			# mai tarziu si sunt alt obiect: masurate pe Dunele, 80 din 131 au raza
			# siluetei peste 0.80 m, adica bolovani de 1.6-3 m latime prin care
			# masina trecea ca prin aer.
			#
			# Ce ramane din regula veche e motivul ei adevarat — UMARUL. O stanca
			# solida lipita de asfalt transforma o roata scoasa pe nisip in oprire,
			# si aia chiar ar fi nejucabila. De asta stancile primesc fizica dar
			# cer HUG_SHOULDER metri liberi de la marginea asfaltului pana la
			# silueta lor, iar cine nu-i are se impinge in afara pana ii are (vezi
			# `shoulder` in _add_canyon_rock). Restul benzii — scatter si frunzis —
			# ramane fantoma, ca inainte.
			if rng.randf() < 0.34 and _add_canyon_rock(
					parent, pos, rng, "S", not satellite, 0.75, 1.35, 0.85, 1.25,
					_shoulder(sampler, spec, solids, blockers)):
				return
			# Jumatate din rest primeste frunzis din kit in locul scatter-ului,
			# din exact acelasi motiv pentru care s-au adaugat stancile mici:
			# piesele din desert_scatter stau sub 60 cm si nu urca peste linia
			# solului. Un smoc de 1 m o rupe. Scatter-ul ramane in amestec —
			# e de zece ori mai ieftin si tine media de triunghiuri jos pe
			# banda cea mai numeroasa de pe pista.
			if rng.randf() < 0.40 and _add_kit_plant(
					parent, pos, rng, KIT_SMALL_PLANTS, 0.70, 1.10):
				return
			_add_scatter(parent, pos, rng, mat_provider)
		"mid":
			var roll := rng.randf()
			if satellite or roll < 0.30:
				# FANTOMA, spre deosebire de stancile din banda lipita de drum, si
				# spre deosebire de surorile lor M/L din aceeasi banda. Nu din
				# obisnuinta: le-am facut solide si sonda de reintrare a picat.
				#
				# Banda asta e coridorul prin care te intorci pe sosea dupa ce ai
				# iesit pe nisip, si e si cea mai deasa. Solide, stancile mici se
				# aduna: la fractia 0.83 pe Dunele iesisera TREI intr-un cerc de
				# 2.8 m, exact peste linia de reintrare, si masina nu mai urca
				# inapoi in 8 secunde (tools/ProbeReentry.tscn, singurul caz picat
				# dintr-o pista care trecea integral). Piesele M si L din aceeasi
				# banda sunt rare si raman solide, deci ce lovesti aici e tot o
				# piatra adevarata — doar ca una mare, nu un pluton de pietre mici.
				if not _add_canyon_rock(parent, pos, rng, "S", false):
					_add_cluster(parent, pos, rng, ["Cluster_S1", "Cluster_S2"],
						false, mat_provider)
			elif roll < 0.44:
				_add_cactus(parent, pos, rng, mat_provider)
			elif roll < 0.58:
				# Vegetatia din kit imparte cu cactusul felia care era numai a
				# lui. Cactusul ramane semnatura pistei, dar un desert in care
				# SINGURA planta e saguaro citeste ca desen animat: foaia de
				# referinta are tufe si evantaie intre ei.
				if not _add_kit_plant(parent, pos, rng, KIT_BIG_PLANTS,
						0.90, 1.35):
					_add_cactus(parent, pos, rng, mat_provider)
			elif roll < 0.80:
				if not _add_canyon_rock(parent, pos, rng, "M", true,
						0.80, 1.30, 0.85, 1.25, _shoulder(sampler, spec, solids, blockers)):
					_add_cluster(parent, pos, rng, ["Cluster_M1", "Cluster_M2"],
						true, mat_provider)
			elif roll < 0.836:
				# Accentul vertical. Cifrele astea (3.6% aici, 5.5% pe banda
				# indepartata) sunt CALIBRATE PE NUMARATOARE, nu alese din ochi:
				# la 6%/12% ieseau 10 copaci pe Dunele si 12 pe Stramtoarea,
				# adica ~35% din tot bugetul de vegetatie pentru piesa cea mai
				# scumpa din biblioteca (3.278 si 2.851 de triunghiuri, fata de
				# ~260 media unei plante). Sase-sapte pe tur raman un reper;
				# zece incep sa fie tapet, si tapetul asta costa cat 130 de
				# smocuri de iarba.
				if not _add_dead_tree(parent, pos, rng):
					_add_cluster(parent, pos, rng, ["Cluster_M1", "Cluster_M2"],
						true, mat_provider)
			else:
				# Bolovanii netezi raman in amestec, in minoritate: doua limbaje
				# de forma pe aceeasi pista citesc ca geologie, unul singur ca
				# tipar.
				_add_cluster(parent, pos, rng, ["Cluster_M1", "Cluster_M2"],
					true, mat_provider)
		"far":
			# Plan intermediar: mase MARI si rare, nimic marunt. Un cactus sau o
			# pietricica la 40 m nu se vede — ar fi triunghiuri platite degeaba.
			# Amprenta si inaltimea urca amandoua: la distanta aia o stanca de
			# marimea celor de langa drum citeste ca o pietricica, si tocmai
			# scara e ce da adancimea (formatiunile stratificate din referinta).
			#
			# Exceptia de la "nimic marunt": copacul mort. La 26-58 m nu e
			# marunt — 8 m de silueta neagra pe cer, exact ce sparge sirul de
			# mase orizontale din foaia de referinta. Fara coliziune, ca toata
			# banda.
			if rng.randf() < 0.055 and _add_dead_tree(parent, pos, rng, false):
				return
			if not _add_canyon_rock(parent, pos, rng, "L", false,
					1.05, 1.85, 1.35, 2.10):
				_add_cluster(parent, pos, rng, ["Cluster_L1"], false, mat_provider)
		_:
			var roll2 := rng.randf()
			if satellite or roll2 < 0.30:
				if not _add_canyon_rock(parent, pos, rng, "M", not satellite,
						0.80, 1.30, 0.85, 1.25, _shoulder(sampler, spec, solids, blockers)):
					_add_cluster(parent, pos, rng, ["Cluster_M1", "Cluster_M2"],
						true, mat_provider)
			elif roll2 < 0.72:
				# Aici statea mesa procedurala din cutii. Stancile mari de
				# canion ii iau locul cu aceeasi intentie (silueta dominanta in
				# fundalul apropiat), dar pe textura de roca si cu trepte reale.
				if not _add_canyon_rock(parent, pos, rng, "L", true,
						0.85, 1.25, 0.85, 1.25, _shoulder(sampler, spec, solids, blockers)):
					_add_cluster(parent, pos, rng, ["Cluster_L1"], true,
						mat_provider)
			elif roll2 < 0.86:
				_add_cluster(parent, pos, rng, ["Cluster_L1"], true, mat_provider)
			elif roll2 < 0.94:
				_add_cactus(parent, pos, rng, mat_provider)
			else:
				if not _add_kit_plant(parent, pos, rng, KIT_BIG_PLANTS,
						1.00, 1.45):
					_add_cactus(parent, pos, rng, mat_provider)


## --- Set de prop-uri: Monument Valley (Track19) -----------------------------
##
## Pana aici o tema cu `props` necunoscut cadea pe ramura de desert (saguaro,
## gard de ranch din Track.gd). Monument Valley n-are saguaro (cresc la 400 km
## sud, brief §0.1) si nici ranch: aici cresc salvia, ienuparul si
## rabbitbrush-ul, in TUFE grupate, si bolovani de gresie.
##
## Vegetatia si bolovanii vin din kitul `monumentvalley/` (PR #455): salvia,
## ienuparul, yucca si rabbitbrush din `plants/`, grupurile de bolovani din
## `rocks/talus_boulders_*`. Pana la kit, scatterul folosea piese de imprumut:
## smocurile din megakit (conuri verde-galbui plate), `cappadocia/plants/
## shrub_dry.glb` si `rock_cluster.glb` pe clasa `rock` (alta nuanta decat
## gresia pistei). Bolovanii mari prin `_add_canyon_rock` (clasa de roca a temei
## = `mv_sandstone`) raman neschimbati.
##
## Piesele kitului sunt GLB cu MAI MULTE noduri (trunchi + frunzis, tulpina +
## flori), deci nu trec prin `pick_from_glb` (care pastreaza un singur nod): se
## instantiaza intregi, iar clasele pe noduri vin din `MV_PLANT_CLASSES`. Restul
## nodurilor raman pe materialul lumii (atlasul), deja pe pista. Fantome, ca tot
## frunzisul (treci prin ele): ienuparul nu are corp aici, spre deosebire de
## DecorManual, fiindca sta la 1.4+ m de asfalt cu sutele.
const MV_KIT_DIR: String = "res://assets/models/monumentvalley/"

## (fisier, pondere). Salvia domina (e planta locului), rabbitbrush e accentul
## galben, yucca rar.
const MV_SMALL_PLANTS: Array = [
	["plants/sagebrush.glb", 5.0], ["plants/rabbitbrush.glb", 2.0],
	["plants/yucca.glb", 1.0],
]
## Banda de mijloc si mai departe: si ienuparul (4 m, singura umbra a pistei).
const MV_BIG_PLANTS: Array = [
	["plants/sagebrush.glb", 4.0], ["plants/rabbitbrush.glb", 2.0],
	["plants/juniper.glb", 2.0], ["plants/yucca.glb", 1.0],
]
const MV_TALUS: Array[String] = ["rocks/talus_boulders_a.glb",
	"rocks/talus_boulders_b.glb"]

## Aceeasi clasa de salvie ca la DecorManual (`WorldProp.CLASSES_BY_THEME`), ca
## scatterul si piesele puse de mana sa fie aceeasi planta.
## Ienuparul (dec 2026) e arbore cu coroana punctata: aceeasi mapare ca DecorManual
## (`WorldProp.MV_JUNIPER`). In MultiMesh nu exista LOD pe instanta, deci covorul
## poarta infatisarea de aproape (miez + carduri); masa de departe se ascunde in
## `_mv_parts`, ca la arborii pusi ca nod.
const MV_PLANT_CLASSES := {
	"sagebrush": {"Sagebrush_Foliage": Palette.TRI_PREFIX + "mv_sage"},
	"juniper": WorldProp.MV_JUNIPER,
}
const MV_TALUS_CLASSES := {"Talus_Scree": Palette.TRI_PREFIX + "mv_sandstone"}


## O planta din kit, aleasa ponderat. `false` daca fisierul lipseste, ca
## apelantul sa cada pe vechiul prop.
static func _add_mv_plant(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, picks: Array, s_min: float,
		s_max: float) -> bool:
	var total := 0.0
	for pick: Array in picks:
		total += float(pick[1])
	var roll := rng.randf() * total
	var path := String((picks[picks.size() - 1] as Array)[0])
	for pick: Array in picks:
		roll -= float(pick[1])
		if roll <= 0.0:
			path = String(pick[0])
			break
	var full := MV_KIT_DIR + path
	if not ResourceLoader.exists(full):
		return false
	if _mv_dry:
		# Aceleasi doua extrageri ca mai jos (unghi, scara), ca sirul de rng al
		# benzii sa nu se mute: vezi covorul de vegetatie.
		rng.randf_range(0.0, TAU)
		rng.randf_range(s_min, s_max)
		return true
	var kept := (load(full) as PackedScene).instantiate() as Node3D
	parent.add_child(kept)
	# Infipta 10 cm, ca `_add_kit_plant`: baza plata pe panta lasa o muchie de aer.
	kept.position = pos + Vector3.UP * -0.10
	kept.rotation.y = rng.randf_range(0.0, TAU)
	kept.scale = Vector3.ONE * rng.randf_range(s_min, s_max)
	Palette.apply_class_materials(kept, MV_PLANT_CLASSES.get(
		path.get_file().get_basename(), {}))
	return true


## Un grup de bolovani din kit, pe clasa `mv_sandstone`. Cu `collide`, hull pe
## grup (un singur corp, ca la `_add_cluster`).
static func _add_mv_talus(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, collide: bool) -> bool:
	var full := MV_KIT_DIR + MV_TALUS[rng.randi_range(0, MV_TALUS.size() - 1)]
	if not ResourceLoader.exists(full):
		return false
	var kept := (load(full) as PackedScene).instantiate() as Node3D
	var holder: Node3D = StaticBody3D.new() if collide else Node3D.new()
	parent.add_child(holder)
	holder.add_child(kept)
	kept.scale = Vector3.ONE * rng.randf_range(0.9, 1.4)
	Palette.apply_class_materials(kept, MV_TALUS_CLASSES)
	if collide:
		add_hull_collision(holder as StaticBody3D, kept)
	holder.rotation.y = rng.randf_range(0.0, TAU)
	holder.position = pos + Vector3.UP * -0.2
	return true


## Un CIOC de tufe (2-4 bucati in 2.2 m): vegetatia de aici nu creste singura, ci
## in petice, ca in poze. Fantoma (treci prin ea), ca tot frunzisul.
static func _add_shrub_clump(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, s_min: float, s_max: float) -> bool:
	var n := rng.randi_range(2, 4)
	var placed := false
	for i in n:
		var off := Vector3(rng.randf_range(-2.2, 2.2), 0.0, rng.randf_range(-2.2, 2.2))
		if _add_mv_plant(parent, pos + off, rng, MV_SMALL_PLANTS, s_min, s_max):
			placed = true
	return placed


## Cat de departe de marginea LOCALA a asfaltului incepe decorul Monument
## Valley: raza celei mai late piese mici (Fan_A scalat ~1.1) plus o margine.
const MV_ROAD_CLEAR_M: float = 1.4


static func _place_monumentvalley_prop(parent: Node3D, spec: TrackDecorSpec,
		band: Dictionary, rng: RandomNumberGenerator, mat: Callable,
		satellite: bool, sampler: TrackSideSampler, solids: Array[Vector3],
		blockers: Array) -> void:
	var pos := spec.position
	# Marginea benzii se calculeaza in amonte cu `sampler.half_width()`, adica
	# MEDIA latimii. Pe Track19 G are 8 m fata de media de 7, deci sateliti si
	# smocuri ajungeau cu pana la 0.60 m peste asfalt (probe_decor_overlap, 8
	# piese). Aici se masoara fata de latimea LOCALA. Garda sta doar pe ramura
	# asta: mutata in `_place_satellites` ar schimba consumul de RNG si ar
	# reaseza decorul validat pe toate pistele cu `custom_width_segments`.
	if sampler != null and sampler.clearance_at(pos) \
			< sampler.half_width_at(spec.index) + MV_ROAD_CLEAR_M:
		return
	match band["name"]:
		"hug":
			# Lipit de asfalt: pietre mici (solide, cu umarul de 2 m) si smocuri.
			if rng.randf() < 0.30 and _add_canyon_rock(parent, pos, rng, "S",
					not satellite, 0.70, 1.20, 0.80, 1.20,
					_shoulder(sampler, spec, solids, blockers)):
				return
			if rng.randf() < 0.45 and _add_mv_plant(parent, pos, rng,
					MV_SMALL_PLANTS, 0.90, 1.40):
				return
			if not _add_mv_plant(parent, pos, rng, MV_SMALL_PLANTS, 0.90, 1.40):
				_add_scatter(parent, pos, rng, mat)
		"mid":
			var roll := rng.randf()
			if satellite or roll < 0.22:
				# Fantoma: banda e coridorul de reintrare pe sosea.
				if not _add_canyon_rock(parent, pos, rng, "S", false):
					if not _add_mv_talus(parent, pos, rng, false):
						_add_cluster(parent, pos, rng,
							["Cluster_S1", "Cluster_S2"], false, mat)
			elif roll < 0.62:
				if not _add_shrub_clump(parent, pos, rng, 1.0, 1.6):
					_add_kit_plant(parent, pos, rng, KIT_BIG_PLANTS, 0.90, 1.35)
			elif roll < 0.76:
				if not _add_mv_plant(parent, pos, rng, MV_BIG_PLANTS, 1.00, 1.50):
					_add_kit_plant(parent, pos, rng, KIT_BIG_PLANTS, 0.90, 1.35)
			else:
				if not _add_canyon_rock(parent, pos, rng, "M", true,
						0.80, 1.30, 0.85, 1.25,
						_shoulder(sampler, spec, solids, blockers)):
					if not _add_mv_talus(parent, pos, rng, true):
						_add_cluster(parent, pos, rng,
							["Cluster_M1", "Cluster_M2"], true, mat)
		"far":
			# Plan intermediar: mase mari si rare (siluete), cu cate un peteci
			# de tufe printre ele.
			if rng.randf() < 0.25 and _add_shrub_clump(parent, pos, rng, 1.3, 2.0):
				return
			if not _add_canyon_rock(parent, pos, rng, "L", false,
					1.05, 1.85, 1.35, 2.10):
				if not _add_mv_talus(parent, pos, rng, false):
					_add_cluster(parent, pos, rng, ["Cluster_L1"], false, mat)
		_:
			var roll2 := rng.randf()
			if satellite or roll2 < 0.40:
				if not _add_canyon_rock(parent, pos, rng, "M", not satellite,
						0.80, 1.30, 0.85, 1.25,
						_shoulder(sampler, spec, solids, blockers)):
					_add_cluster(parent, pos, rng, ["Cluster_M1", "Cluster_M2"],
						true, mat)
			elif roll2 < 0.80:
				if not _add_canyon_rock(parent, pos, rng, "L", true,
						0.85, 1.25, 0.85, 1.25,
						_shoulder(sampler, spec, solids, blockers)):
					if not _add_mv_talus(parent, pos, rng, true):
						_add_cluster(parent, pos, rng, ["Cluster_L1"], true, mat)
			else:
				_add_shrub_clump(parent, pos, rng, 1.1, 1.8)


## --- Covorul de vegetatie Monument Valley ------------------------------------
##
## PROBLEMA (4 critici orbi, 4 POI-uri diferite): langa drum vegetatia era rara si
## la intervale aproape egale, "linie punctata". Cauza era chiar aici: benzile
## `hug`/`mid` dau un slot la ~9/17 m pe fiecare parte, cu un zar de grupare de
## 30-50% si UN singur tip de planta per slot. Diorama (brief §9.0) are alt
## ritm: PALCURI de 3-6 plante MIXTE (ienupar inchis + salvie gri-verde +
## rabbitbrush galben, una mare si cateva mici), cu goluri neregulate intre ele,
## incepand la 2-4 m de bordura si continuand la 8-12 si 15-25 m.
##
## Asa ca vegetatia asta NU mai vine din slotul benzii. `_place_monumentvalley_prop`
## isi pastreaza TOATE extragerile de rng (piatra, zar, satelit — deci stancile
## raman exact unde erau), dar plantele lui sunt "uscate" (`_mv_dry`: consuma
## aceleasi extrageri, nu instantiaza nimic), iar covorul de mai jos e singura
## sursa de vegetatie. Doar pe Monument Valley: nicio alta tema nu trece pe aici.
##
## Totul e fantoma (fara coliziune): covorul nu poate schimba nici fizica, nici
## ProbeRace.
static var _mv_dry: bool = false
## Okinawa: arborii/tufele slotului de banda sunt "uscati" (vezi `_build_bands`).
static var _oki_dry: bool = false
## Cercuri (x, z, raza) unde covorul nu planteaza: culoarele bolovanilor care
## cad, cercul arcului, albia G2, piesele mari din DecorManual. Le pune Track
## inainte de `build` (vezi `set_veg_exclusions`); goale pe alte piste.
static var _veg_circles: PackedVector3Array = PackedVector3Array()
## Ferestre (d_min, d_max) in metri PE TRASEU unde nu planteaza (grila de start).
static var _veg_windows: Array[Vector2] = []

## Pasul dintre palcuri, pe o parte a drumului: (pondere, min, max) in metri.
## Mediu ~7 m, dar 60% sunt palcuri strans legate (2.5-6 m), 12% goluri de 14-30 m
## — neregularitatea e continutul, nu zgomotul.
const MV_GAP_MIX: Array = [[0.60, 2.5, 6.0], [0.28, 6.0, 14.0], [0.12, 14.0, 30.0]]
## Distanta palcului fata de MARGINEA asfaltului: (pondere, min, max).
const MV_OFFSET_MIX: Array = [[0.38, 2.8, 6.0], [0.37, 6.0, 13.0], [0.25, 13.0, 25.0]]
## Stratul departat, rar: (min, max) pentru offset si pas.
const MV_FAR_OFFSET: Vector2 = Vector2(25.0, 46.0)
const MV_FAR_GAP: Vector2 = Vector2(16.0, 44.0)
## Cat de strans pot sta doua plante dintr-un palc (m, centru la centru).
const MV_PLANT_SEP: float = 1.5
const MV_PEBBLES: Array[String] = ["Pebbles_A", "Pebbles_B"]


static func set_veg_exclusions(circles: PackedVector3Array,
		windows: Array[Vector2]) -> void:
	_veg_circles = circles
	_veg_windows = windows


static func _mix_pick(rng: RandomNumberGenerator, mix: Array) -> float:
	var roll := rng.randf()
	for row: Array in mix:
		roll -= float(row[0])
		if roll <= 0.0:
			return rng.randf_range(float(row[1]), float(row[2]))
	var last: Array = mix[mix.size() - 1]
	return rng.randf_range(float(last[1]), float(last[2]))


static func _in_veg_exclusion(p: Vector3, pad: float) -> bool:
	for c in _veg_circles:
		var dx := p.x - c.x
		var dz := p.z - c.y
		var r := c.z + pad
		if dx * dx + dz * dz < r * r:
			return true
	return false


## `sampler.clearance_at` scaneaza TOATE punctele coapte (~1100 + scurtaturile)
## la fiecare apel; covorul il cheama de ~8.000 de ori, adica ~0.8 s din
## incarcarea pistei. Aici: grila de 16 m peste aceleasi puncte, iar intrebarea
## "mai aproape de `thresh` decat soseaua?" se rezolva in 3x3 celule. Acelasi
## raspuns ca `clearance_at(p) < thresh` cat timp thresh <= MV_GRID_CELL.
const MV_GRID_CELL: float = 16.0
static var _mv_road_grid: Dictionary = {}


static func _mv_road_grid_build(sampler: TrackSideSampler) -> void:
	_mv_road_grid.clear()
	var pts: Array[Vector3] = []
	for i in sampler.point_count():
		pts.append(sampler.baked_point(i))
	for e in sampler.extra_points():
		pts.append(e)
	for q in pts:
		var k := Vector2i(int(floorf(q.x / MV_GRID_CELL)), int(floorf(q.z / MV_GRID_CELL)))
		# Pachetele de tip Packed* se copiaza la citire din Dictionary: se
		# scoate, se completeaza si se pune la loc.
		var cell: PackedVector2Array = _mv_road_grid.get(k, PackedVector2Array())
		cell.append(Vector2(q.x, q.z))
		_mv_road_grid[k] = cell


static func _mv_near_road(p: Vector3, thresh: float) -> bool:
	var cx := int(floorf(p.x / MV_GRID_CELL))
	var cz := int(floorf(p.z / MV_GRID_CELL))
	var t2 := thresh * thresh
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var arr = _mv_road_grid.get(Vector2i(cx + dx, cz + dz))
			if arr == null:
				continue
			for v: Vector2 in arr:
				var ax := v.x - p.x
				var az := v.y - p.z
				if ax * ax + az * az < t2:
					return true
	return false


static func _in_veg_window(d: float) -> bool:
	for w in _veg_windows:
		if d >= w.x and d <= w.y:
			return true
	return false


## Un palc: o planta mare in centru + 2-5 mai mici in 0.9-2.6 m, mixate pe
## culori (verde inchis = ienupar, gri-verde = salvie, galben = rabbitbrush),
## plus 0-3 pietricele/blocuri mici in jur. Intoarce cate plante a asezat.
static func _mv_clump(parent: Node3D, sampler: TrackSideSampler,
		spec: TrackDecorSpec, off: float, rng: RandomNumberGenerator,
		blockers: Array, far: bool) -> int:
	var hw := sampler.half_width_at(spec.index)
	var inner_apex := spec.is_apex and not spec.is_exterior
	var count := 3
	var roll := rng.randf()
	if roll > 0.30:
		count = 4
	if roll > 0.65:
		count = 5
	if roll > 0.90:
		count = 6
	if far:
		count = mini(count, 4)
	# Anchor-ul: ienuparul (4 m, singura umbra a pistei) doar la distanta si nu
	# pe interiorul unui apex (acolo se citeste iesirea din viraj); altfel o
	# salvie mare. Unul din trei palcuri are ienupar.
	var picks: Array[String] = []
	if off >= 5.5 and not inner_apex and rng.randf() < 0.34:
		picks.append("plants/juniper.glb")
	else:
		picks.append("plants/sagebrush.glb")
	for i in count - 1:
		var r2 := rng.randf()
		if r2 < 0.74:
			picks.append("plants/sagebrush.glb")
		elif r2 < 0.88:
			picks.append("plants/rabbitbrush.glb")
		else:
			picks.append("plants/yucca.glb")
	# Rabbitbrush-ul e ACCENTUL (punct galben viu, ~15% din plante), niciodata
	# planta mare a palcului; baza e salvia gri-verde si ienuparul inchis. Un
	# palc de 5+ fara galben primeste unul in jumatate din cazuri.
	if count >= 5 and not picks.has("plants/rabbitbrush.glb") and rng.randf() < 0.5:
		picks[picks.size() - 1] = "plants/rabbitbrush.glb"
	var placed: Array[Vector3] = []
	var center := spec.position
	var tries := 0
	var i := 0
	while i < picks.size() and tries < 24:
		tries += 1
		var path := picks[i]
		var p := center
		if i > 0:
			var ang := rng.randf_range(0.0, TAU)
			# Aproape de drum palcul e STRANS (plante mari lipite), departe se rareste.
			var dist := rng.randf_range(1.5, 2.8) if off < 10.0 else rng.randf_range(1.8, 4.0)
			p = center + Vector3(cos(ang), 0.0, sin(ang)) * dist
			p.y = sampler.ground_y(p.x, p.z)
		var is_juniper := path.ends_with("juniper.glb")
		var margin := 4.0 if is_juniper else 2.2
		if _mv_near_road(p, hw + margin):
			continue
		if sampler.channel_mix(p.x, p.z) > 0.3:
			continue
		if _inside_blocker(p, blockers) or _in_veg_exclusion(p, 0.5):
			continue
		var too_close := false
		for q in placed:
			var ddx := q.x - p.x
			var ddz := q.z - p.z
			if ddx * ddx + ddz * ddz < MV_PLANT_SEP * MV_PLANT_SEP:
				too_close = true
				break
		if too_close:
			continue
		# Scara tinta e a dioramei, nu a kitului: acolo o salvie e ~1/4 din latimea
		# soselei (3.5 m); kitul vine la 1.4 m. Cu scara 1.0 capturile aratau tufe
		# de jucarie lipite de nisip. Ienuparul, dimpotriva, ramane MIC si jos
		# (verdictul criticului D: un ienupar mare, verde saturat, in prim-plan
		# racea toata scena) — 2.6-3.5 m, nu 6.
		var s_lo := 1.9 if i == 0 else 1.2
		var s_hi := 2.6 if i == 0 else 1.9
		if is_juniper:
			s_lo = 0.75
			s_hi = 1.00
		elif path.ends_with("rabbitbrush.glb"):
			s_lo = 1.5
			s_hi = 2.2
		elif path.ends_with("yucca.glb"):
			s_lo = 1.4
			s_hi = 2.0
		_mv_emit_plant(p, rng, path, s_lo, s_hi)
		placed.append(p)
		i += 1
	if placed.is_empty():
		return 0
	# Pietricele si blocuri mici printre tufe (talusul pistei, la scara mica).
	var stones := rng.randi_range(0, 3)
	for k in stones:
		var ang2 := rng.randf_range(0.0, TAU)
		var d2 := rng.randf_range(1.8, 4.6)
		var sp := center + Vector3(cos(ang2), 0.0, sin(ang2)) * d2
		sp.y = sampler.ground_y(sp.x, sp.z)
		if _mv_near_road(sp, hw + 1.4) or sampler.channel_mix(sp.x, sp.z) > 0.3:
			continue
		if _inside_blocker(sp, blockers) or _in_veg_exclusion(sp, 0.3):
			continue
		_mv_add_stone(sp, rng)
	return placed.size()


## --- Emisie directa in MultiMesh ----------------------------------------------
##
## Covorul are ~3.000 de piese, iar ca noduri (instantiate + clase de material +
## coacere in TrackDecorBatch) costa ~3 s la incarcarea pistei. Aici NU se
## creeaza noduri: fiecare tip de piesa se instantiaza O SINGURA DATA ca sablon
## (se culeg partile: mesh, material, transformarea lui in radacina), iar
## instantele se aduna in buffere pe (parte x celula de 120 m). Celula tine
## culling-ul de frustum util (un MultiMesh se deseneaza intreg sau deloc).
## Oglindire nu exista (scale pozitiva), deci nu se aplica `_flipped_mesh`.
## Instantele astea nu mai trec prin TrackDecorBatch (nu sunt MeshInstance3D).
const MV_CELL_M: float = 120.0
static var _mv_tpl: Dictionary = {}
static var _mv_buf: Dictionary = {}


## Partile unui sablon: [{name, mesh, mat, xf, shadow}], `xf` relativ la radacina
## (transformarea radacinii nu intra: plasarea o inlocuieste, ca pe noduri).
static func _mv_parts(key: String) -> Array:
	if _mv_tpl.has(key):
		return _mv_tpl[key]
	var parts: Array = []
	var node: Node3D = null
	if key.begins_with("peb:"):
		node = pick_from_glb("res://assets/models/scatter/desert_scatter.glb",
			key.trim_prefix("peb:"))
		if node != null:
			Palette.apply_world_material(node)
	elif key.begins_with("oki:") or key.begins_with("old:"):
		node = _oki_template(key)
	else:
		var full := MV_KIT_DIR + key
		if ResourceLoader.exists(full):
			node = (load(full) as PackedScene).instantiate() as Node3D
			if key.begins_with("rocks/"):
				Palette.apply_class_materials(node, MV_TALUS_CLASSES)
			else:
				Palette.apply_class_materials(node, MV_PLANT_CLASSES.get(
					key.get_file().get_basename(), {}))
				_mv_hide_crowns(node)
	if node != null:
		_mv_collect(node, Transform3D.IDENTITY, true, parts)
		node.free()
	_mv_tpl[key] = parts
	return parts


## Arbore punctat in covor: masa de departe (`*_Crown`) nu intra in MultiMesh
## (`_mv_collect` sare nodurile ascunse), ramane miezul + cardurile.
static func _mv_hide_crowns(n: Node) -> void:
	for c in n.get_children():
		_mv_hide_crowns(c)
	var mi := n as MeshInstance3D
	if mi != null and Palette.is_crown_material(mi.material_override):
		mi.visible = false
	elif mi != null and Palette.is_core_material(mi.material_override):
		Palette.shade_core(mi)


static func _mv_collect(n: Node3D, xf: Transform3D, is_root: bool,
		out: Array) -> void:
	var here := xf if is_root else xf * n.transform
	if n is MeshInstance3D and n.visible:
		var mi := n as MeshInstance3D
		if mi.mesh != null and mi.material_override != null:
			out.append({"name": String(mi.name), "mesh": mi.mesh,
				"mat": mi.material_override, "xf": here,
				"shadow": mi.cast_shadow})
	for c in n.get_children():
		if c is Node3D:
			_mv_collect(c as Node3D, here, false, out)


static func _mv_emit(key: String, pos: Vector3, rot_y: float, scale: float) -> void:
	var parts := _mv_parts(key)
	var place := Transform3D(Basis(Vector3.UP, rot_y) * Basis.from_scale(
		Vector3(scale, scale, scale)), pos)
	var cx := int(floorf(pos.x / MV_CELL_M))
	var cz := int(floorf(pos.z / MV_CELL_M))
	for i in parts.size():
		var part: Dictionary = parts[i]
		var gk := "%s|%d|%d|%d" % [key, i, cx, cz]
		if not _mv_buf.has(gk):
			_mv_buf[gk] = {"part": part, "cell": "%d_%d" % [cx, cz],
				"xforms": []}
		(_mv_buf[gk]["xforms"] as Array).append(place * (part["xf"] as Transform3D))


## Aceleasi extrageri de rng ca vechiul `_add_mv_plant` (pick, unghi, scara),
## ca layout-ul sa ramana cel validat.
static func _mv_emit_plant(pos: Vector3, rng: RandomNumberGenerator, path: String,
		s_min: float, s_max: float) -> void:
	rng.randf()
	var rot := rng.randf_range(0.0, TAU)
	var sc := rng.randf_range(s_min, s_max)
	_mv_emit(path, pos + Vector3.UP * -0.10, rot, sc)


## Piatra mica: blocuri de talus la 0.28-0.50 din scara (un maldar de ~1.5 m) pe
## clasa gresiei, sau pietricele din scatter (material de lume, ca in banda hug).
static func _mv_add_stone(pos: Vector3, rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.55:
		var tkey := String(MV_TALUS[rng.randi_range(0, MV_TALUS.size() - 1)])
		if not _mv_parts(tkey).is_empty():
			var sc := rng.randf_range(0.28, 0.50)
			var rot := rng.randf_range(0.0, TAU)
			_mv_emit(tkey, pos + Vector3.UP * -0.08, rot, sc)
			return
	var pkey := "peb:" + MV_PEBBLES[rng.randi_range(0, MV_PEBBLES.size() - 1)]
	if _mv_parts(pkey).is_empty():
		return
	var rot2 := rng.randf_range(0.0, TAU)
	var sc2 := rng.randf_range(1.8, 3.0)
	_mv_emit(pkey, pos + Vector3.UP * -0.08, rot2, sc2)


## Buffer -> MultiMeshInstance3D-uri (unul per parte x celula).
static func _mv_flush(parent: Node3D) -> void:
	for gk: String in _mv_buf:
		var g: Dictionary = _mv_buf[gk]
		var xforms: Array = g["xforms"]
		var part: Dictionary = g["part"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part["mesh"]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		# Numele pastreaza partea sursa: probe_decor atribuie dupa prefix.
		mmi.name = "%s_%s" % [part["name"], g["cell"]]
		mmi.multimesh = mm
		mmi.material_override = part["mat"]
		mmi.cast_shadow = part["shadow"]
		parent.add_child(mmi)
	# Bufferul NU se goleste aici: `tools/probe_scatter_bands.gd` il citeste
	# (transformarile din MultiMesh se citesc zero in headless). Se goleste la
	# inceputul urmatorului covor.


## Parcurge drumul pe fiecare parte cu pasi neregulati si aseaza palcuri.
## Densitatea e modulata de un zgomot de joasa frecventa (palcuri dese vs goluri
## lungi), peste amestecul de pasi. Doua treceri pe parte: strat apropiat (2.8-25 m)
## si strat departat, rar (25-46 m).
static func _build_mv_carpet(root: Node3D, sampler: TrackSideSampler,
		seed_value: int, blockers: Array) -> void:
	var container := Node3D.new()
	container.name = "Band_carpet"
	root.add_child(container)
	_mv_buf.clear()
	_mv_road_grid_build(sampler)
	var total := sampler.total_length()
	if total <= 0.0:
		return
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + 7919
	noise.frequency = 1.0 / 90.0
	var si := 0
	for side_sign: float in [-1.0, 1.0]:
		for far: bool in [false, true]:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value + hash("mv_carpet_%d" % si)
			si += 1
			var d := rng.randf_range(0.0, 8.0)
			while d < total:
				var gap: float
				if far:
					gap = rng.randf_range(MV_FAR_GAP.x, MV_FAR_GAP.y)
				else:
					gap = _mix_pick(rng, MV_GAP_MIX)
					# Zgomot -> factor 0.65 (des) .. 1.9 (rar), pe ~90 m.
					gap *= remap(noise.get_noise_1d(d + side_sign * 400.0),
						-1.0, 1.0, 0.6, 1.5)
				d += gap
				if d >= total:
					break
				if _in_veg_window(d):
					continue
				var off := _mix_pick(rng, MV_OFFSET_MIX)
				if far:
					off = rng.randf_range(MV_FAR_OFFSET.x, MV_FAR_OFFSET.y)
				var spec := sampler._make_spec(d, side_sign, off)
				if spec == null or spec.is_ravine:
					continue
				if _frac_veto.is_valid() and bool(_frac_veto.call(spec.frac)):
					continue
				if _mv_near_road(spec.position,
						sampler.half_width_at(spec.index) + MV_ROAD_CLEAR_M):
					continue
				_mv_clump(container, sampler, spec, off, rng, blockers, far)
	_mv_flush(container)


## --- Set de prop-uri: insula de recif ---------------------------------------
##
## Aceleasi trei benzi, alt continut. Cat timp island_scatter.glb si
## coral_rock.glb nu exista (etapa de assets), fiecare piesa cade pe o primitiva
## colorata din sloturile insulare — NU pe cele de desert. Un cactus pe un recif
## e mai rau decat o tufa provizorie, si ar fi trecut nesanctionat de orice
## sonda: garda numara triunghiuri, nu bunul-simt botanic.
##
## Cand GLB-urile apar, pick_from_glb le gaseste singur si primitivele dispar.
const ISLAND_SCATTER: String = "res://assets/models/scatter/island_scatter.glb"
const ISLAND_ROCKS: String = "res://assets/models/rocks/coral_rock.glb"
const ISLAND_CLUTTER: String = "res://assets/models/scatter/beach_clutter.glb"
const ISLAND_CANE: String = "res://assets/models/plants/sugar_cane_clump.glb"

## Arborii insulei.
##
## Densitatea (ferestrele de probabilitate din `_place_island_prop`) e reglata pe
## BUGET, nu pe cat de plina arata banda. Un arbore real costa 1400-4900 de
## triunghiuri fata de ~60 cat costa cilindrul + sfera pe care le inlocuieste,
## deci trecerea la assets adevarate a urcat pista de la 270k la 474k — peste
## pragul de alarma din `probe_decor`. Coborata la 24%/34%, banda arata la fel de
## locuita si intra in buget. Cifra se re-verifica la orice model nou de arbore.
##
## Ponderile dintre specii NU sunt egale: cocotierul e silueta implicita a
## coastei, banyanul e rar tocmai ca sa ramana un reper ("langa copacul mare"),
## iar pandanusul si palmierul aplecat dau varietatea de la nivelul ochiului.
##
## `collide` = raza cilindrului de coliziune in jurul trunchiului, 0.0 pentru
## piesele prin care treci. Pandanusul e o tufa, deci n-are; banyanul e singurul
## destul de gros cat sa opreasca o masina fara sa para nedrept.
const ISLAND_TREES := [
	{"path": "res://assets/models/trees/coconut_palm.glb", "weight": 0.42,
		"scale_min": 0.85, "scale_max": 1.15, "collide": 0.45},
	{"path": "res://assets/models/trees/beach_palm_bent.glb", "weight": 0.22,
		"scale_min": 0.90, "scale_max": 1.25, "collide": 0.40},
	{"path": "res://assets/models/trees/pandanus.glb", "weight": 0.26,
		"scale_min": 0.85, "scale_max": 1.30, "collide": 0.0},
	{"path": "res://assets/models/trees/banyan.glb", "weight": 0.10,
		"scale_min": 0.90, "scale_max": 1.20, "collide": 1.10},
]

## Maparea de clase pentru TOT decorul insular, intr-un singur loc.
##
## `apply_class_materials` potriveste pe PREFIX de nume, deci "Coral_Rock"
## acopera toate cele opt variante si "Tetrapod" pe toate trei. Ce nu e aici
## (frunzis, scatter, accente) cade pe materialul lumii, si asa trebuie: are
## UV-uri colapsate pe sloturi de paleta.
const ISLAND_CLASSES := {
	"Palm_Bark": "bark",
	"BentPalm_Bark": "bark",
	"Pandanus_Bark": "bark",
	"Banyan_Bark": "bark",
	# Banianul punctat de pe Track20 (okinawa/plants/banyan_tree.glb, dec 2026): aceeasi
	# scoarta cu UV-uri. Pe Track08 nu exista nod cu numele asta.
	"OkiBanyan_Trunk": "bark",
	"Coral_Rock": Palette.TRI_PREFIX + "coral_rock",
	"Tetrapod": "concrete",
	"Sea_Wall": "concrete",
	"Sabani_Hull": "wood",
	# Pontonul din golful urcarii (Track08, decor manual): aceleasi scanduri
	# ca bordajul sabani, deci aceeasi clasa — nu un material nou.
	"Pier_Wood": "wood",
}

## Maparea de clase pentru kitul Baikal — DOAR piesele dintr-un singur
## material. Nu e o scapare ca satul si vehiculele lipsesc: o clasa triplanara
## pusa pe tot corpul STERGE culorile din sloturi, iar casele isi tin
## acoperisurile, ferestrele si caciulile de zapada exact acolo. Torosii,
## bolovanii si faleza sunt insa un singur material de sus pana jos, deci
## textura pictata nu acopera nimic — iar lichenii si adancimea gheții stau in
## vertex colors, care se inmultesc peste clasa (SurfaceTool le pastreaza).
##
## Gheata pe `ice_bloc` (aceeasi dala pictata ca lacul, la scara de piesa si
## cu tenta slotului — vezi CLASS_TINT in palette.gd; pe `ice` curat, torosii
## ieseau piatra sparta palida), roca pe `alpine_granite` (Olkhonul e aceeasi
## geologie de sisturi ca Alpii, nu gresia rosiatica din `rock`).
## Pinul siberian nu mai e aici din dec 2026 (`PineCrown`/`PineSnow` pe
## `pine_needles`/`snow`): e arbore cu coroana punctata, mapat in
## WorldProp.CLASSES_BY_MODEL (vezi `_place_from_set`).
const BAIKAL_CLASSES := {
	"Toros": Palette.TRI_PREFIX + "ice_bloc",
	"IceShards": Palette.TRI_PREFIX + "ice_bloc",
	"IceBlockStack": Palette.TRI_PREFIX + "ice_bloc",
	"IceSlabCracked": Palette.TRI_PREFIX + "ice_bloc",
	"Grotto_Ice": Palette.TRI_PREFIX + "ice_bloc",
	"Icicle": Palette.TRI_PREFIX + "ice_bloc",
	# Naledi — poalele de gheata ale Stancii Samanului. Craca de marmura
	# ramane pe atlas: dala ei pictata (_marble) e deja acolo.
	"Shaman_Ice": Palette.TRI_PREFIX + "ice_bloc",
	"CliffFaceOlkhon_Ice": Palette.TRI_PREFIX + "ice_bloc",
	"Tunnel_Bore_Ice": Palette.TRI_PREFIX + "ice_bloc",
	"Viaduct_Arch_Ice": Palette.TRI_PREFIX + "ice_bloc",
	"BoulderLichen": Palette.TRI_PREFIX + "alpine_granite",
	# --- Roca insulei -----------------------------------------------------
	#
	# In #313 grota, coltii Samanului si faleza au ramas pe atlas, fiindca dala
	# alpina la scara ei (6.25 m/repetitie) citea ca zidarie de cetate pe
	# suprafete de 12-20 m aflate la 2 m de drum. Concluzia de atunci — "raman
	# pe stratele pictate" — trata scara ca pe o constanta. Nu e: `olkhon_marble`
	# e aceeasi dala la 9 m/repetitie si cu galbenul scos (Palette.CLASS_TINT),
	# adica un strat de ~1.3 m in loc de ~0.9 m. Ce ramanea altfel era o fata de
	# marmura complet PLATA in cadru, langa gheata care are deja textura.
	#
	# `Cliff_` sunt sectiunile din `rocks/cliff_wall.glb` asezate de mana la
	# grota. Piesa e desenata pentru canion — stratele ei sunt gresie
	# portocalie COAPTA IN SLOTURI (ROCK_DARK/SAND_SHADOW), deci pe zapada
	# ieseau doua blocuri ruginii langa gheata turcoaz. Clasa le inlocuieste cu
	# roca insulei; vertex colors (AO) raman dedesubt. Track10 e singura pista
	# care aseaza piesa asta de mana — daca alta o va aseza pe desert, maparea
	# trebuie mutata pe tema, nu lasata globala.
	"Shaman_Crag": Palette.TRI_PREFIX + "olkhon_marble",
	"Grotto_Rock": Palette.TRI_PREFIX + "olkhon_marble",
	"CliffFaceOlkhon": Palette.TRI_PREFIX + "olkhon_marble",
	"Cliff_": Palette.TRI_PREFIX + "olkhon_marble",
	# --- Calea ferata Circum-Baikal ---------------------------------------
	#
	# Zidaria taiata (portal, galerie, nisa, pile, arcade, capete) pe
	# `cut_stone`. Patul de cale ferata (`RailDeck`, bucata separata de la
	# export — vezi build_baikal_railway.py) ramane pe ATLAS, deliberat:
	# traversele au 24 cm si sinele 12 cm, iar o banda atat de ingusta
	# primeste ~15 texeli pe pixel, deci GPU-ul alege un mip mic si orice dala
	# iese plata (lectia masurata pe pietrisul umarului, style_bible §14).
	# Pe piese inguste variatia trebuie sa vina din vertex colors, nu din
	# textura — de aceea sina libera (`rail_track.glb`) nici nu se sparge.
	"Tunnel_Portal": Palette.TRI_PREFIX + "cut_stone",
	"Tunnel_Bore": Palette.TRI_PREFIX + "cut_stone",
	"Tunnel_Niche": Palette.TRI_PREFIX + "cut_stone",
	"Viaduct_Pier": Palette.TRI_PREFIX + "cut_stone",
	"Viaduct_Arch": Palette.TRI_PREFIX + "cut_stone",
	"Viaduct_End": Palette.TRI_PREFIX + "cut_stone",
	# --- Trenul ------------------------------------------------------------
	#
	# Caroseria NU are clasa: verdele, dunga galbena si geamurile sunt sloturi
	# din atlas, iar o clasa triplanara le-ar sterge pe toate (regula din
	# #313). Ce se sparge la export sunt exact partile dintr-un singur
	# material: sasiul cu boghiurile — otel unsuros, deci `rust_metal` — si
	# gheata de pe acoperis. Amandoua se aplica in spatiul OBIECTULUI
	# (PathMover -> Palette.apply_object_class_materials), altfel textura ar
	# ramane pe loc in lume in timp ce trenul trece prin ea.
	"TrainFrame": Palette.TRI_PREFIX + "rust_metal",
	"TrainIce": Palette.TRI_PREFIX + "ice_bloc",
	# Caroseria ramane pe atlas, dar cu FINISAJ de tabla vopsita: singurul
	# lucru care lipsea vizual la 20 m nu era tiparul, ci faptul ca tabla
	# raspundea la soarele jos ca zapada de langa ea (vezi Palette.FINISHES).
	"Baikal_Loco": Palette.FINISH_PREFIX + "vehicle",
	"Baikal_Carriage": Palette.FINISH_PREFIX + "vehicle",
	"Khivus_": Palette.FINISH_PREFIX + "vehicle",
}

## Maparea de clase pentru Stromboli: piesele incandescente + suprafetele.
##
## Partea de LAVA, neschimbata din #325: toate poarta slotul 30 in albedo si
## primesc acelasi finisaj `lava` — o masca de emisie pe slot (vezi
## Palette.FINISHES), deci crapaturile ard iar crusta ramane stinsa. UN material
## partajat intre limba, gurile craterului si bombe: garda numara materialele,
## deci unul, nu trei. Corpul cuvei (`Crater_Bowl`) NU e in lista de lava
## dinadins, ca ocluzia teraselor sa nu primeasca niciun strop de emisie.
## Atentie la prefixe: "Lava_Stage" nu prinde "Lava_Slab_" (placile sparte
## raman decor stins), iar "Bomb_" prinde toate cele trei marimi.
##
## --- Partea de SUPRAFETE (august 2026) --------------------------------------
##
## Pana acum Stromboli era singura pista cu kit propriu si ZERO clase de
## suprafata: Okinawa are ISLAND_CLASSES, Baikal are BAIKAL_CLASSES, iar aici
## cele 36 de GLB-uri stateau integral pe atlasul comun — adica fatade, bazalt
## si trunchiuri, toate cu culoare plata, exact ce descrie style_bible §4 ca
## fiind diferenta masurata fata de Reckless Racing 3 / Beach Buggy Racing.
##
## Doua masuratori au decis forma listei de mai jos, si ele sunt motivul pentru
## care nu e mai lunga:
##
## 1. UV-urile kitului sunt COLAPSATE pe un punct (masurat pe toate cele 36 de
##    fisiere: u_min == u_max pe partile de mai jos, iar v e 0.5000 fara
##    exceptie). Deci clasele NU pot fi pe UV-uri reale — `class_material` ar
##    citi un singur texel si fata ar ramane la fel de plata. Toate intrarile
##    sunt triplanare (`TRI_PREFIX`), scarile in Palette.CLASS_TRIPLANAR_SCALE.
##
## 2. O clasa triplanara STERGE culorile din sloturi (regula din #313, repetata
##    in BAIKAL_CLASSES). De aceea primesc clasa DOAR partile care matura UN
##    SINGUR slot de atlas — alea sunt monocrome, deci textura nu acopera nimic.
##    Partile care matura 2-4 sloturi isi tin culoarea pictata acolo si RAMAN pe
##    atlas: `House_A/B/C` (obloane albastre pe var, 4 sloturi), `Church_Body`
##    (3), `Ape_Body` (3), `Chevron_Post` (rosu/alb, 3), `Donkey` (3),
##    `Fumarole_*` (depunerile de sulf, 3), `Pot_Cluster` (4),
##    `Bougainvillea_*` (florile CAR_RED pe verde, 3). Alea nu sunt scapari:
##    pe fiecare, textura ar fi costat exact accentul pentru care exista piesa.
##
## AO-ul din vertex colors ramane dedesubt in toate cazurile (SurfaceTool il
## pastreaza, iar materialele de clasa au `vertex_color_use_as_albedo`).
## Clasele pieselor construite DIRECT IN SCENA pe Cappadocia (POI D).
##
## Modulul de faleza vine din kit si isi ia clasa prin CLASSES_BY_MODEL, care e
## cheiat pe numele FISIERULUI .glb. Treptele de strat si grohotisul din runda 3
## nu sunt insa GLB-uri: sunt `BoxMesh`-uri scrise in .tscn, fiindca profilul
## modulului NU are trepte de scobit (masurat cu ProbeCappProf2: fata merge
## neted de la z=-3.82 la z=-1.20 pe 12.4 m, deci „benzile" de pe captura sunt
## exclusiv textura). Un mesh fara fisier .glb nu are `scene_file_path`, deci
## nu poate fi prins de CLASSES_BY_MODEL — ii trebuie o intrare pe NUME.
##
## Zero materiale in plus: `red_valley_tuff` e deja pe pista, purtata de cele
## 148 de module de faleza. Treptele se grupeaza in ACELASI material, deci intra
## in acelasi draw call ca peretele din care ies.
const CAPPADOCIA_CLASSES := {
	"Treapta_": Palette.TRI_PREFIX + "red_valley_tuff",
	"Buza_Strat": Palette.TRI_PREFIX + "red_valley_tuff",
	"Talus_": Palette.TRI_PREFIX + "red_valley_tuff",
}

const STROMBOLI_CLASSES := {
	# --- Incandescentele --------------------------------------------------
	#
	# Pe SHADER din august 2026, nu pe finisajul de atlas. Verdictul
	# dezvoltatorului pe captura: limba de lava era „niste dungi portocalii" —
	# corecta ca slot, moarta ca imagine. Un rau de lava care nu curge si
	# gheizere care nu pulseaza nu citesc ca lava, oricat de bine ar fi ales
	# slotul. Vezi assets/shaders/lava.gdshader (+1 material, 0 draw calls).
	"Lava_Stage": Palette.SHADER_PREFIX + "lava",
	"Crater_Vents": Palette.SHADER_PREFIX + "lava",
	"Bomb_": Palette.SHADER_PREFIX + "lava",
	# --- Bazaltul si scoria: `volcanic_rock` ------------------------------
	#
	# Clasa exista din #337 si e deja tenta corecta pentru insula (aceeasi dala
	# ca `rock`, impinsa spre cenusiu-rece si coborata mult — vezi
	# Palette.CLASS_TINT), dar pana acum se folosea DOAR pe terenul procedural
	# si pe faleze, prin `rock_class` din tema. Niciun prop nu o purta, desi
	# bolovanii de bazalt sunt piesa cea mai des repetata din pista (172 de
	# instante, masurat cu probe_decor) — adica exact suprafata pe care se uita
	# jucatorul cel mai mult.
	#
	# Toate maturau slotul 20 (VOLCANIC_BLACK) si atat, deci sunt monocrome.
	# Proiectia e in spatiul LUMII: piesele stau pe loc, iar stratele curg
	# continuu dintr-un bolovan in faleza de langa el — acelasi efect pentru
	# care rock_material e triplanar pe canion.
	"Basalt_": Palette.TRI_PREFIX + "volcanic_rock",
	"Scoria_": Palette.TRI_PREFIX + "volcanic_rock",
	"Lava_Slab_": Palette.TRI_PREFIX + "volcanic_rock",
	"Coast_Cliff_": Palette.TRI_PREFIX + "volcanic_rock",
	"Terrace_Wall_": Palette.TRI_PREFIX + "volcanic_rock",
	# Cuva craterului si soclul Strombolicchio: aceeasi roca, si e chiar
	# argumentul pentru clasa — cuva e „piesa de rezistenta vizuala" a pistei
	# (brief §5.2), adica ultimul loc unde ne permitem o suprafata plata.
	# `Crater_Bowl` prinde corpul; gurile raman pe finisajul de lava fiindca
	# "Crater_Vents" e prefix mai LUNG si castiga (vezi Palette._class_for).
	"Crater_Bowl": Palette.TRI_PREFIX + "volcanic_rock",
	"Stack_Rock": Palette.TRI_PREFIX + "volcanic_rock",
	"Terrace_Stone": Palette.TRI_PREFIX + "volcanic_rock",
	# --- Varul satului eolian: `plaster` ----------------------------------
	#
	# Zidurile, treptele si edicola matura toate SINGURUL slot 22 (FOAM_WHITE),
	# deci n-au ce pierde. Casele NU sunt aici — ele au obloanele in sloturi.
	"Wall_": Palette.TRI_PREFIX + "village_plaster",
	"Alley_Stairs": Palette.TRI_PREFIX + "village_plaster",
	"Shrine_Body": Palette.TRI_PREFIX + "village_plaster",
	# `Lighthouse_White` NU e aici, desi farul Strombolicchio e tot var: acelasi
	# nume de nod il are si `buildings/lighthouse.glb`, landmark-ul 7 al
	# Okinawei, care are deja "plaster" prin tabelul lui de landmark (track.gd).
	# Maparea asta e GLOBALA, deci ar fi mutat si farul insulei pe clasa noua —
	# masurat: Track10 lua un material procedural in plus. Farul Stromboli
	# ramane pe `plaster` prin acelasi tabel de landmark-uri, adica exact
	# culoarea de dinainte; diferenta fata de casele satului e sub pragul la
	# care merita un al doilea material.
	# CASELE si BISERICA, adaugate in august 2026 dupa verdictul pe captura
	# („nici casele nu au material pus pe ele"). In PR-ul precedent le-am lasat
	# pe atlas fiindca matura 3-4 sloturi, iar regula spune ca o clasa
	# triplanara sterge sloturile. Regula e buna; aplicarea a fost gresita —
	# n-am masurat CAT din suprafata sta pe fiecare slot. Masurat acum, pe arie
	# de triunghi:
	#
	#   House_A      slot 22 = 90%   (18: 5%, 5: 3%, 9: 2%)
	#   House_B      slot 22 = 94%
	#   House_C      slot 22 = 96%
	#   Church_Body  slot 22 = 98%
	#   Church_Tower slot 22 = 91%   (5: 9%)
	#
	# Adica varul e casa, iar obloanele sunt 1-9% din arie. Am tinut 90+% din
	# fatada plata ca sa protejez 5% de accent — schimbul invers fata de cel
	# corect.
	#
	# DE CE ERAU PLATE, cauza reala: slotul 22 e FOAM_WHITE, iar masca de
	# detaliu (generate_palette_atlas.gd) ii da 0.20 — „spuma: cea mai curata
	# suprafata din decor". Corect pentru creasta de val la Okinawa; pe
	# Stromboli acelasi slot tine VARUL satului, deci toate cele 27 de case
	# mosteneau instructiunea „ramai imaculata". Nu era o omisiune, era un slot
	# reutilizat intre doua piste cu nevoi opuse. Clasa `plaster` ocoleste masca
	# fiindca aduce textura ei.
	#
	# Obloanele NU se pierd: vezi `_split_shutters` mai jos, care le muta pe un
	# nod propriu ramas pe atlas. Zero materiale noi (plaster exista deja).
	# Nume EXACTE, nu prefixul "House_": ala prinde si `House_Sand`/`House_Stone`
	# din village_house.glb (Okinawa, Dunele) — masurat, Track08 lua un material
	# in plus.
	"House_A": Palette.TRI_PREFIX + "village_plaster",
	"House_B": Palette.TRI_PREFIX + "village_plaster",
	"House_C": Palette.TRI_PREFIX + "village_plaster",
	# `Church_Tower` e doar la Stromboli (Khuzhir are Dome/Roof), deci se poate
	# mapa global. `Church_Body` EXISTA IN AMANDOUA si se mapeaza pe fisier,
	# in CLASSES_BY_MODEL — vezi nota de acolo.
	"Church_Tower": Palette.TRI_PREFIX + "village_plaster",
	# --- Betonul portului: `concrete` -------------------------------------
	#
	# Dana din Ginostra (slot 8). Scara si treptele raman pe atlas: `Pier_Stairs`
	# matura 2 sloturi.
	"Pier_Slab": Palette.TRI_PREFIX + "concrete",
	# --- Fierul ruginit: `rust_metal` -------------------------------------
	#
	# Bolarzii si inelele danei (slot 10), singura piesa de metal a portului.
	"Pier_Fittings": Palette.TRI_PREFIX + "rust_metal",
	# --- Scoarta: `bark` --------------------------------------------------
	#
	# Trunchiurile de maslin si de smochin (`Olive_Trunk_`, `Fig_Trunk`) au iesit
	# de aici in dec 2026: arborii au COROANA PUNCTATA (noduri `StrOlive_*` /
	# `StrFig_*`, tools/blender/build_stromboli_trees.py) si maparea lor, cu tot
	# cu scoarta, e `WorldProp.STR_OLIVE` / `STR_FIG` (vezi `_stromboli_classes`).
	# --- Frunzisul: `macchia` ---------------------------------------------
	#
	# Pana in august 2026 TOT frunzisul pistei statea pe atlas, adica pe o
	# singura culoare plata per slot. Masurat cu o sonda pe GLB-uri: din cele
	# 9 piese de planta/arbore, doar cele 3 TRUNCHIURI de mai sus aveau clasa;
	# coroanele, tufele, paletele de prickly pear si trestia — niciuna. Pe
	# captura de sofer se vedea imediat: tufa de ginestra iesea un BLOB GALBEN
	# uniform langa un teren cu textura fotografica.
	#
	# NU era o problema de masca de detaliu (capcana din memoria „slot
	# reutilizat": slotul 22 al varului chiar are 0.20). Sloturile de
	# vegetatie, 13 si 21, au 0.45 — deci primeau detaliu, doar ca detaliul
	# ala e granulatia de ROCA a atlasului, care pe o tufa citeste praf, nu
	# frunze. Ce lipsea era o textura care sa arate a frunzis, adica o clasa.
	#
	# Regula „o clasa triplanara sterge sloturile" se aplica si aici, deci
	# decizia se ia pe ARIE, nu pe numarul de sloturi maturate — acelasi
	# criteriu care a mutat casele pe `plaster` (masurat cu o sonda pe
	# triunghiuri, vezi nota lor de mai sus):
	#
	#   Cane_Clump      slot 21 = 100%
	#   Caper_Bush      slot 13 = 100%
	#   Fig_Canopy      slot 21 = 100%      (pana in dec 2026, vezi mai jos)
	#   Olive_Canopy_A  slot 13 = 100%      (la fel B; idem)
	#   Ginestra_A      slot 21 =  87%, slot 13 = 13%    (la fel B: 86/14)
	#   Prickly_A       slot 21 =  98%, slot 23 =  2%
	#   Prickly_B       slot 21 =  91%, slot 23 =  9%
	#   Vine_Row        slot 21 =  55%, slot  9 = 45%
	#
	# Primele patru sunt monocrome: clasa n-are ce sterge — dar „monocrom" nu
	# inseamna „verde": `Caper_Bush` sta integral pe slotul 13
	# (DRY_VEGETATION, #AF9F4E), adica GALBEN-OLIV. Tufele galbene de pe
	# captura de sofer erau ea, nu ginestra; merita spus, fiindca prima citire
	# a capturii le-a confundat si era cat pe ce sa scoata din lista exact
	# planta care avea cea mai mare nevoie de textura.
	#
	# Prickly pear si ginestra intra si ele: 87-98% din arie e frunzis, iar
	# restul (fructul, respectiv floarea) se pierde in dala. E acelasi schimb
	# ca la case — nu tii 90% din suprafata plata ca sa protejezi 10% de
	# accent. Daca floarea ginestrei ajunge sa conteze, solutia nu e sa lasi
	# tufa plata, e s-o rupi pe un nod propriu (vezi `_split_shutters`).
	#
	# VINE_ROW nu intra, si e singura piesa unde masuratoarea chiar spune „nu":
	# 55/45 nu e un accent pe un fond, sunt DOUA materiale pe acelasi corp
	# (frunza si aracii de lemn). O clasa pusa pe tot ar imbraca lemnul in
	# frunze. Lemnul ei primeste in schimb `wood`, exact ca trunchiurile de
	# mai sus — dar asta cere piese NUMITE in GLB (azi e un singur mesh
	# `Vine_Row`), deci e o schimbare de asset, nu de mapare. Ramane pe atlas
	# pana atunci.
	# `Cane_Clump` NU e aici, desi trestia de pe Stromboli ar merita clasa la
	# fel ca restul: numele se cioneste cu `Cane_Clump_A/B/C` din
	# `props/sugar_cane.glb` (lanul Okinawei), iar maparea asta e GLOBALA si
	# potrivirea e pe PREFIX — trestia de zahar ar fi luat frunzis mediteranean
	# si Track08 un material in plus. Sta in `WorldProp.CLASSES_BY_MODEL`,
	# care se cheie pe fisier. Aceeasi capcana ca la `Church_Body`.
	# Doua tente pe ACEEASI dala, dupa slotul pe care statea piesa — altfel
	# clasa ar fi sters distinctia pe care paleta o facea deja: verdele
	# suculent (slot 21) si tufa arsa de soare (slot 13). Costa zero
	# triunghiuri si un material, si e chiar ce spune un flanc mediteranean
	# despre cat de uscata e panta.
	# Coroanele maslinului si smochinului (`Olive_Canopy_` -> macchia_dry,
	# `Fig_Canopy` -> macchia) au iesit in dec 2026: sunt carduri punctate, cu
	# culoarea in varf (maslinul pastreaza familia galben-oliv a lui macchia_dry).
	"Prickly_": Palette.TRI_PREFIX + "macchia",             # slot 21, ambele
	"Ginestra_": Palette.TRI_PREFIX + "macchia",            # 87% slot 21
	"Caper_Bush": Palette.TRI_PREFIX + "macchia_dry",       # slot 13
	# --- Lemnaria: `wood` -------------------------------------------------
	#
	# Bena tricicletei si bustenii de rulare ai barcii mici (slot 9). Corpurile
	# barcilor raman pe atlas — bordajul alb si dunga colorata sunt sloturi.
	"Ape_Bed": Palette.TRI_PREFIX + "wood",
	"Boat_Rollers": Palette.TRI_PREFIX + "wood",
}


## Maparea de clase pentru Chongqing: BETONUL orasului, plus piatra si rugina.
##
## Pana acum Track12 folosea `"props": "stromboli"` in tema, adica imprumuta
## maparea unei insule vulcanice pentru un oras — iar cele 49 de GLB-uri ale
## kitului propriu (652 de instante asezate in Track12.tscn) stateau integral
## pe atlasul comun. Exact situatia descrisa in STROMBOLI_CLASSES inainte de
## partea de suprafete, si aceeasi masuratoare o rezolva.
##
## Trei cifre au decis lista de mai jos (tools/probe_cq_slots.gd):
##
## 1. UV-urile kitului sunt COLAPSATE, ca pe Stromboli: `v` e 0.5000 pe TOATE
##    cele 51 de noduri, iar `u` are cate o valoare per slot maturat (2..12
##    valori distincte). Deci nicio clasa nu poate merge pe UV-uri reale —
##    `class_material` ar citi un singur texel. Toate intrarile sunt triplanare.
##
## 2. Ce se vede de fapt: cele trei `shophouse_` sunt 35% din instantele
##    asezate (84+74+73 din 652), iar felinarele si `cliff_railing` inca 18%.
##    Fatadele NU sunt un detaliu de fundal, sunt peretii coridorului prin care
##    se conduce — adica exact suprafata pe care „culoare plata" se vede cel
##    mai mult (style_bible §4).
##
## 3. Unde sta aria pe fatade, masurat pe inaltime: slotul 29 tine parterul
##    (y 0..3.1), slotul 8 etajele (y 2.9..5.8), slotul 20 acoperisul
##    (y 5.75..7.6) si slotul 30 firmele aprinse. Sloturile 8 si 29 nu sunt
##    doua materiale, sunt ACELASI perete de beton taiat pe orizontala din
##    motive de compozitie — impreuna 83-90% din arie pe cele trei case.
##
## De aceea fatadele merg prin RUPTURA DE ACCENTE cu doua sloturi pastrate
## (`WorldProp.ACCENT_SPLIT`, vezi `Palette.split_accents`), nu prin maparea de
## aici: o clasa pusa pe tot corpul ar fi sters si acoperisul si firmele, adica
## fix semnalul de noapte al pistei. Aici raman piesele MONOCROME, unde clasa
## nu acopera nimic.
##
## `Chevron_Post` NU e in lista, desi kitul Chongqing are si el o piesa cu
## numele asta: `chevron_post.glb` de pe Stromboli poarta acelasi nume de nod,
## iar maparea e GLOBALA si potrivirea pe PREFIX (aceeasi capcana ca la
## `Church_Body` si `Cane_Clump`). Oricum ar pica testul: 44/42/15 pe trei
## sloturi nu e un accent pe un fond.
const CHONGQING_CLASSES := {
	# --- Betonul infrastructurii: `city_concrete` -------------------------
	#
	# Piesele care matura UN SINGUR slot de beton, deci n-au ce pierde. Sunt
	# si cele mai apropiate de ochi: pilonii si parapetul marginesc carosabilul.
	"ParapetModule": Palette.TRI_PREFIX + "city_concrete",   # 94% slot 8
	"PrefabSlab": Palette.TRI_PREFIX + "city_concrete",      # 91% slot 8
	"PillarRound": Palette.TRI_PREFIX + "city_concrete",     # 84% slot 8
	# --- Piatra scarilor Shibati: `stone_wall` ----------------------------
	#
	# 90% pe slotul 3, si e coborarea-semnatura a pistei (brief §1): treptele
	# se vad de foarte aproape, in cadere. `stone_wall` si nu `city_concrete`
	# fiindca sursa lui e o scanare de zidarie — randuri de piatra, ce e chiar
	# subiectul unei strazi-scara vechi (acelasi argument ca la `cut_stone`
	# pe viaductul Circum-Baikal).
	"StoneStairway": Palette.TRI_PREFIX + "old_stone",       # 90% slot 3
	# `Bollard` (84% slot 3) NU intra, desi trece pragul de arie: masurat,
	# stalpul are 0.40 m latime. E fix banda ingusta din style_bible §4 — la
	# latimea aia ii revin ~15 texeli pe pixel, GPU-ul alege un mip mic si
	# textura iese PLATA oricat de corecta ar fi maparea. Aceeasi lectie ca
	# pietrisul umarului si ca `Jib`-ul de mai jos. Variatia pe piese inguste
	# trebuie sa vina din vertex colors, nu din dala.
	# --- Metalul santierului: `rust_metal` --------------------------------
	#
	# Macaraua e reperul vertical al pistei si containerele stau pe chei, in
	# gramezi. Amandoua pe slotul 10 in proportie dominanta; restul (slot 8 la
	# macara, 29 la container) e acelasi gri de beton, deci ruginirea lui nu
	# schimba citirea piesei.
	"TowerCrane": Palette.TRI_PREFIX + "rust_metal",         # 76% slot 10
	# `Container` (73% slot 10) NU e aici, desi ar merita clasa: numele se
	# cioneste cu `Container_A` din `props/props_junk.glb`, gunoiul comun
	# TUTUROR pistelor, iar maparea asta e GLOBALA si potrivirea pe PREFIX.
	# Verificat pe fisier, nu presupus. Sta in `WorldProp.CLASSES_BY_MODEL`,
	# care se cheie pe numele GLB-ului. Aceeasi capcana ca la `Church_Body`,
	# `Cane_Clump` si `House_`.
	# `Jib` (bratul macaralei, 61% slot 10) NU intra: e la 22 m inaltime
	# (vezi kitul, memoria „Kit assets Chongqing"), deci pe ecran are latimea
	# unei zabrele — exact banda ingusta pe care granulatia se pierde in
	# mipmap si textura nu ajunge niciodata sa se vada (style_bible §4).
}

## Fractiile pe care creste trestia de zahar (sectorul 7, `Track05.SECTORS`).
##
## Ratele de aparitie (0.32/0.38/0.34 pe cele trei benzi) sunt reglate pe
## BUGETUL de triunghiuri, nu pe cat de des arata bine: la 0.45/0.55/0.50 lanul
## punea 39 de smocuri, adica 46 000 de triunghiuri pentru un decor prin care
## treci. Cu ~27 de smocuri sectorul citeste la fel si costa cu o treime mai
## putin.
##
## Trestia e singurul prop legat de un SECTOR anume, nu imprastiat pe tot turul:
## un lan care apare si langa far, si in port, nu mai spune nimic despre unde
## esti — adica pierde exact rolul pentru care exista sectorul. De-aia
## `_place_island_prop` primeste fractia; restul prop-urilor o ignora.
const CANE_FRAC_MIN: float = 0.68
const CANE_FRAC_MAX: float = 0.88

static func _place_island_prop(parent: Node3D, pos: Vector3, band: Dictionary,
		rng: RandomNumberGenerator, mat: Callable, satellite: bool,
		frac: float = -1.0) -> void:
	# Sectorul trestiei e al lui Track08; pe Okinawa trestia o pune POI C, de mana.
	var in_cane := frac >= CANE_FRAC_MIN and frac <= CANE_FRAC_MAX and not _oki_dry
	match band["name"]:
		"hug":
			# Lipit de drum: iarba de plaja, lemn adus de apa, pietre de corali.
			# In sectorul trestiei, marginea drumului e chiar lanul.
			if in_cane and not satellite and rng.randf() < 0.32 \
					and _add_sugar_cane(parent, pos, rng):
				return
			_add_island_scatter(parent, pos, rng, mat)
		"mid":
			var roll := rng.randf()
			if in_cane and not satellite and roll < 0.38 \
					and _add_sugar_cane(parent, pos, rng):
				return
			if satellite or roll < 0.30:
				_add_island_scatter(parent, pos, rng, mat)
			elif roll < 0.42:
				# Viata de plaja: lazi, plute, oale. Rara si doar pe banda din
				# mijloc — langa asfalt ar fi citit ca gunoi aruncat pe sosea.
				if not _add_beach_clutter(parent, pos, rng):
					_add_island_scatter(parent, pos, rng, mat)
			elif roll < 0.66:
				_add_island_tree(parent, pos, rng, mat)
			else:
				_add_coral_rock(parent, pos, rng, mat, true)
		_:
			var roll2 := rng.randf()
			if in_cane and not satellite and roll2 < 0.34 \
					and _add_sugar_cane(parent, pos, rng):
				return
			if satellite or roll2 < 0.38:
				_add_coral_rock(parent, pos, rng, mat, true)
			elif roll2 < 0.72:
				_add_island_tree(parent, pos, rng, mat)
			else:
				_add_coral_rock(parent, pos, rng, mat, true)


## ############################################################################
## LUMEA ALPINA
##
## Padurea de conifere (#222) e masa vizuala a pistei: patru talii de molid
## intr-un GLB (`alpine_pines.glb`), asezate dupa DISTANTA fata de drum, nu la
## intamplare. Regula vine din frustumul camerei (vezi memoria
## "inaltimea-obiectelor-si-camera"): un obiect de 13 m lipit de asfalt e un
## zid care taie cadrul, acelasi obiect la 25 m e silueta care da scara.
## De aceea banda lipita primeste doar puiul (4.8 m), mijlocul taliile mici si
## medii, iar cei mari traiesc departe.
##
## Coeziunea vine din rocile REFOLOSITE, nu din modele noi: granitul e aceeasi
## clasa de material ca stanca de canion (rock_material triplanar), doar
## nuantata de tema. Un munte nu are nevoie de o roca proprie ca sa fie munte.

## Piesele mici ale lumii alpine, in kitul de vegetatie deja existent. Alese
## dintre cele care NU citesc a desert: smocurile si rozetele merg pe pajiste,
## evantaiele si scrub-ul uscat nu.
const ALPINE_TUFTS: Array[String] = ["Tuft_A", "Tuft_B", "Tuft_C", "Tuft_D",
	"Rosette_A"]

## Gardul de pasune si tufa alpina, din kitul alpin (#226).
const ALPINE_SHRUB_PATH: String = "res://assets/models/plants/alpine_shrub.glb"
const ALPINE_FENCE_PATH: String = "res://assets/models/structures/wooden_fence.glb"
const ALPINE_FENCE_PICKS: Array[String] = ["Fence_A", "Fence_B"]
const ALPINE_HAY_PATH: String = "res://assets/models/props/hay_bale.glb"
const ALPINE_FLOWERS_PATH: String = "res://assets/models/flowers/flower_cluster.glb"
const ALPINE_WOOD_PATH: String = "res://assets/models/props/wood_stack.glb"
const ALPINE_SNOW_PATH: String = "res://assets/models/scatter/snow_patch.glb"
## Peste ce cota apar peticele de zapada ramase in umbra. Sub linia zapezii din
## tema (72 m) DELIBERAT: petice razlete care coboara pe vaiugi sunt exact ce
## face limita zapezii sa citeasca a zona, nu a linie trasa cu rigla.
const SNOW_PATCH_MIN_Y: float = 58.0

## Coniferele (#222), pe talii. Alegerea se face dupa BANDA, nu la intamplare —
## vezi antetul sectiunii pentru de ce inaltimea depinde de distanta.
const PINE_PATH: String = "res://assets/models/trees/alpine_pines.glb"
## Langa asfalt: doar puiul de 4.8 m. Peste atat, coroana intra in cadru si
## acopera apexul urmator.
const PINE_SMALL: Array[String] = ["Pine_D"]
## Banda de mijloc: taliile care dau padure fara sa inchida orizontul.
const PINE_MID: Array[String] = ["Pine_A", "Pine_D", "Pine_A", "Pine_B"]
## Departe: masa adevarata, inclusiv molidul de 13 m.
const PINE_FAR: Array[String] = ["Pine_B", "Pine_C", "Pine_A", "Pine_C"]
## Materialele coniferului, pe prefix de nod: coroana texturata, restul
## (trunchiul) pe atlas. Prima clasa de VEGETATIE — pana aici texturile de
## clasa erau doar piatra/lemn/metal, iar coroana pe un singur slot verde
## era exact "culoarea plata" din diagnosticul BBR2 (CLAUDE.md, texturi).
const PINE_CLASSES: Dictionary = {"Pine": "tri:pine_needles"}

## Pista de aterizare a POI-ului H (Fiordland): fasii CONCRETE/FOAM_WHITE
## scrise de mana in Track16.tscn (gen_decor_fiord_h.gd), fara GLB. Fara
## intrare aici, `Palette.apply_class_materials` (world_prop.gd._ready,
## ruleaza pe TOT subarborele DecorManual) nu recunoaste prefixul
## "pistaAvioane*" si cade pe `world_material()` — atlasul de paleta intins
## pe UV-ul implicit al unui BoxMesh iese ca dungi curcubeu, nu ca beton
## (runda 5, gasit abia in captura: `material_override` scris direct in
## .tscn e suprascris necondiționat la _ready, nu ajunge sa se vada
## niciodata). Prefixul lung ("pistaAvioaneconcrete" vs "pistaAvioanefoam")
## castiga in `_class_for`, deci cele doua tipuri de placi ajung pe clase
## diferite desi impart radacina "pistaAvioane".
const FIORDLAND_AIRSTRIP_CLASSES: Dictionary = {
	"pistaAvioaneconcrete": "tri:concrete",
	"pistaAvioanefoam_white": "tri:village_plaster",
}


## Decorul de banda al muntelui de vara.
##
## Regula de compozitie (style_bible §7, si lectia gruparii din track08):
## piesele MICI stau langa drum, masa vine de departe. Diferenta fata de desert
## e ca aici masa e VERTICALA (stanca pe flanc), nu orizontala.
static func _place_alpine_prop(parent: Node3D, spec: TrackDecorSpec,
		band: Dictionary, rng: RandomNumberGenerator, mat: Callable,
		satellite: bool) -> void:
	var pos := spec.position
	match band["name"]:
		"hug":
			# Lipit de asfalt: iarba, pietre si cel mult un pui de molid.
			# Nimic inalt — un obiect mare la 1.5 m de drum acopera apexul.
			var roll := rng.randf()
			# Petic de zapada, DOAR la altitudine (#225). Nu e decor pus
			# oriunde: sub SNOW_PATCH_MIN_Y ar fi zapada pe pajistea din vale
			# in august. Verificat pe cota reala a punctului, nu pe fractie —
			# fractiile se muta cand se muta traseul, cotele nu mint.
			if pos.y >= SNOW_PATCH_MIN_Y and roll < 0.20 \
					and _add_simple_prop(parent, ALPINE_SNOW_PATH, "SnowPatch",
						pos, rng, 0.5, 1.0, -0.04):
				return
			if roll < 0.26 and _add_canyon_rock(parent, pos, rng, "S",
					not satellite, 0.55, 1.00, 0.65, 1.00):
				return
			if roll < 0.36 and not satellite and _add_pine(
					parent, pos, rng, PINE_SMALL, false, 0.55, 0.85):
				return
			# Florile de pajiste: numai in vale, si RARE.
			#
			# Sunt semnatura de "pasune alpina in august", dar costa 496 de
			# triunghiuri bucata — de doua ori cat un molid, fiindca fiecare
			# floare are tulpina si cap propriu. La 20% din banda lipita ieseau
			# 67 de smocuri si 33 232 de triunghiuri, adica pista peste prag.
			# La 6% raman ~20, destule cat sa le vezi in viraje lente si
			# suficient de putine cat sa nu fie covor.
			if pos.y < SNOW_PATCH_MIN_Y and roll >= 0.36 and roll < 0.42 \
					and not satellite \
					and _add_simple_prop(parent, ALPINE_FLOWERS_PATH,
						"FlowerCluster", pos, rng, 0.7, 1.2, -0.06):
				return
			if roll < 0.62 and _add_alpine_shrub(parent, pos, rng, 0.6, 0.95):
				return
			if not _add_kit_plant(parent, pos, rng, ALPINE_TUFTS, 0.75, 1.15):
				_add_scatter(parent, pos, rng, mat)
		"mid":
			var roll := rng.randf()
			if satellite or roll < 0.16:
				# Fantoma, ca sora ei din desert si din acelasi motiv: banda
				# asta e coridorul de reintrare pe sosea (vezi comentariul de
				# la "mid" din _place_band_prop).
				#
				# Felia a scazut de la 26% la 16% cand crestele de orizont au
				# impins pista peste prag (402 583 fata de 400 000). Aici a
				# fost taietura fiindca e cea mai putin vizibila: pietre mici
				# la 4-11 m de asfalt, in spatele carora sta oricum padurea.
				if not _add_canyon_rock(parent, pos, rng, "S", false):
					_add_scatter(parent, pos, rng, mat)
			elif roll < 0.58:
				# Inima padurii: aici incepe masa de conifere.
				if not _add_pine(parent, pos, rng, PINE_MID, true, 0.80, 1.15):
					_add_kit_plant(parent, pos, rng, ALPINE_TUFTS)
			elif roll < 0.72:
				if not _add_alpine_shrub(parent, pos, rng, 0.85, 1.30):
					_add_kit_plant(parent, pos, rng, ALPINE_TUFTS)
			elif roll < 0.755:
				# Stiva de lemne: urma de om pe marginea drumului. Rara —
				# la a cincea aparitie pe tur ar fi tapet, la a doua e "aici
				# taie cineva lemne".
				# SOLIDA (dec 2026, SurveyGhosts): bustenii stivuiti erau fantoma la
				# 3,5 m de asfalt. Piesa e rara (3,5% din banda), deci nu se aduna
				# in plutonul care a picat ProbeReentry la stancile mici.
				if not _add_simple_prop(parent, ALPINE_WOOD_PATH, "WoodStack",
						pos, rng, 0.85, 1.15, -0.05, true):
					_add_kit_plant(parent, pos, rng, ALPINE_TUFTS)
			elif roll < 0.92:
				_add_kit_plant(parent, pos, rng, ALPINE_TUFTS, 0.90, 1.35)
			else:
				_add_canyon_rock(parent, pos, rng, "M", true)
		_:
			# Departe: padurea plina si stanca de deasupra limitei ei. Aici stau
			# molizii mari — la 25 m+ de drum silueta lor da SCARA muntelui, in
			# loc sa taie cadrul cum ar face-o langa asfalt.
			#
			# Proportia inclina DECIS spre conifere, si e o alegere de buget cu
			# acoperire: la densitatea alpina, prima incercare (52% pini, 30%
			# stanca) a scos pista la 400 078 de triunghiuri — 78 peste prag.
			# Un molid costa 192-340, o stanca de canion 200-600 si vine cu
			# hull de coliziune. Deci padurea mai deasa se plateste subtiind
			# STANCA, nu copacii: la fel de multa masa pe ecran, mai putini
			# triunghiuri, si un flanc care citeste a padure de munte in loc de
			# grohotis cu brazi.
			var roll2 := rng.randf()
			if roll2 < 0.66:
				if not _add_pine(parent, pos, rng, PINE_FAR, true, 0.90, 1.35):
					_add_canyon_rock(parent, pos, rng, "M", true)
			elif satellite or roll2 < 0.78:
				_add_canyon_rock(parent, pos, rng, "M", true)
			elif roll2 < 0.84:
				_add_canyon_rock(parent, pos, rng, "L", true)
			elif roll2 < 0.94:
				if not _add_alpine_shrub(parent, pos, rng, 1.0, 1.6):
					_add_kit_plant(parent, pos, rng, ALPINE_TUFTS, 1.0, 1.5)
			else:
				_add_kit_plant(parent, pos, rng, ALPINE_TUFTS, 1.0, 1.5)


## Un conifer. SOLID pe taliile mari, fantoma pe pui.
##
## Un molid de 10-13 m prin care treci citeste ca bug — aceeasi judecata ca la
## copacul mort din desert. Puiul de 4.8 m ramane fantoma fiindca traieste in
## banda lipita de drum, unde un obstacol solid transforma o roata scoasa pe
## iarba in oprire (vezi regula umarului de la stanci).
##
## Coliziunea e pe TRUNCHI, nu pe coroana: un cilindru subtire in ax. Cu hull-ul
## intregului model, coroana de 3.7 m devine un perete pe care il atingi cu
## bara fara sa fi atins copacul — si pe o pista cu padure deasa asta ar face
## marginea drumului o cursa de obstacole invizibile.
## ---------------------------------------------------------------- scatter pe DATE
##
## Lista de piese a unei teme, in loc de "zarul" hardcodat pe benzi (vezi mai jos
## cum arata varianta veche, pastrata ca rezerva). O intrare = un asset:
##
##   glb        calea sub assets/models/, fara extensie (un fisier pe piesa)
##   bands      pe ce benzi poate cadea: "hug" (1.5-4 m de asfalt), "mid"
##              (4-11 m), "back" (11-26 m), "far" (26-58 m)
##   weight     frecventa RELATIVA fata de celelalte intrari eligibile pe aceeasi
##              banda — 3.0 iese de trei ori mai des decat 1.0
##   scale      [min, max], scara uniforma trasa la sorti per instanta
##   collide    "trunk" (cilindru subtire in ax, ca la conifere — treci prin
##              coroana, nu prin trunchi), "hull" (hull convex pe forma reala,
##              ca la stanci) sau "none" (fantoma: frunzis, smocuri)
##   sway       true = material de frunzis + leganare in vant (numai pe plante)
##   satellite  true = poate fi si piesa MICA din jurul unui prop principal
##              (tufe, bolovani); copacii nu, ca sa nu rasara un larice de 14 m
##              la un metru de alt larice
##   sink       cati metri se infige in pamant (implicit 0.10, ca baza plata
##              sa nu lase o muchie de aer pe partea din vale a pantei)
##
## Adaugi un asset = adaugi o linie. Schimbi frecventa = schimbi un numar. Ce
## NU decide lista: plafonul de triunghiuri/materiale (il numara probe_decor,
## ruleaza-l dupa orice schimbare de ponderi) si ce e COMPOZITIE (case, serge,
## corturi, vehicule) — aia sta in decorul manual, nu se trage la sorti.
##
## Iarna pe Baikal: larice fara ace, mesteacan cu trunchi alb, pin siberian
## (singurul verde, 12-18 m — numai pe benzile departate, ca sa nu iasa din
## cadrul camerei langa drum), bolovani cu licheni, tufe si smocuri uscate iesind
## din zapada. Toate din kitul Baikal (docs/track_briefs/baikal.md §5.5).
## Piesele dintr-un singur material (bolovani, coroana/zapada pinilor) isi iau
## clasa pictata prin BAIKAL_CLASSES; restul raman pe atlasul comun.
##
## PONDERILE SUNT DICTATE DE COST, nu de brief. Brief-ul vrea laricele ca masa
## principala a padurii, dar laricele din kit e construit din ~290 de beam-uri
## (ramuri reale, fiindca iarna e transparent) si costa 13 140 de triunghiuri —
## de 60 de ori un conifer alpin (~220) si de 15 ori pinul siberian (874).
## Masurat cu ponderea "de masa" (3.0): 55 de larici = 723 000 de triunghiuri,
## pista la 1.26 M. De aceea masa padurii o face pinul (874) si laricele e
## ACCENT (0.5), pana la o varianta de larice pentru scatter (planuri
## incrucisate, ~300 tri — exact ce spune brief-ul §6, "3 planuri pe copac").
## Mesteacanul (4 368) la fel, accent. Cand apare laricele ieftin, urci ponderea
## si rulezi probe_decor; nu e nimic altceva de schimbat.
## FLANCUL VULCANULUI (Stromboli). Piesele vin din kitul de panta —
## docs/asset_briefs/stromboli_slope_kit.md, 12 fisiere.
##
## Trei lucruri de stiut inainte sa umbli la ponderi:
##
## 1. `node` alege O VARIANTA dintr-un GLB multi-nod. Fara el s-ar instantia
##    fisierul intreg, adica AMANDOI maslinii odata (5 m si 7 m, in acelasi
##    punct). Kitul asta are variante in aproape fiecare fisier, deci cheia e
##    regula, nu exceptia.
##
## 2. Ponderile urmeaza ETAJELE conului, nu gustul: masline si vita jos
##    (serpentinele C), ginestra si scoria la mijloc, doar roca sus. Cine
##    planteaza manual peste decorul asta gaseste deja densitatea potrivita
##    pentru fiecare etaj.
##
## 3. Bugetele sunt de BANDA: piesele se inmultesc cu sutele. De-asta
##    `caper_bush` (96 tris) are pondere mare si `olive_tree` (808) mica —
##    nu fiindca maslinii ar fi mai rari pe insula, ci fiindca ii platesti
##    de zece ori mai scump.
const SCATTER_STROMBOLI: Array[Dictionary] = [
	# --- etajul de jos: terase, masline, vita ---------------------------------
	# Arborii au coroana punctata (dec 2026): trunchi + miez + carduri. Masa de
	# departe (`*_Crown`) NU se ia: in MultiMesh nu exista LOD pe instanta, deci
	# arborele poarta mereu infatisarea de aproape, ca arborii pusi ca nod (unde
	# WorldProp o ascunde). Ascunsa n-ar fi ajuns: `TrackDecorBatch.bake` coace
	# si nodurile ascunse — pe captura ieseau perne galbene pline.
	{"glb": "stromboli/trees/olive_tree", "node": "StrOlive_A_Trunk",
		"extra": ["StrOlive_A_Core", "StrOlive_A_Leaves"],
		"bands": ["mid", "back"],
		"weight": 1.4, "scale": [0.85, 1.15], "collide": "trunk"},
	{"glb": "stromboli/trees/olive_tree", "node": "StrOlive_B_Trunk",
		"extra": ["StrOlive_B_Core", "StrOlive_B_Leaves"],
		"bands": ["back", "far"],
		"weight": 1.0, "scale": [0.85, 1.20], "collide": "trunk"},
	{"glb": "stromboli/trees/fig_tree", "node": "StrFig_Trunk",
		"extra": ["StrFig_Core", "StrFig_Leaves"],
		"bands": ["mid", "back"],
		"weight": 0.8, "scale": [0.85, 1.15], "collide": "trunk"},
	# --- tufaris: ieftin, deci des ---------------------------------------------
	{"glb": "stromboli/plants/caper_bush", "node": "Caper_Bush",
		"bands": ["hug", "mid"], "weight": 4.0, "scale": [0.7, 1.3],
		"collide": "none", "sway": true, "satellite": true},
	{"glb": "stromboli/plants/ginestra_bush", "node": "Ginestra_A",
		"bands": ["mid", "back"], "weight": 2.2, "scale": [0.8, 1.2],
		"collide": "none", "sway": true},
	{"glb": "stromboli/plants/ginestra_bush", "node": "Ginestra_B",
		"bands": ["hug", "mid"], "weight": 2.6, "scale": [0.8, 1.2],
		"collide": "none", "sway": true, "satellite": true},
	{"glb": "stromboli/plants/prickly_pear", "node": "Prickly_A",
		"bands": ["mid", "back"], "weight": 1.2, "scale": [0.85, 1.15],
		"collide": "hull"},
	{"glb": "stromboli/plants/prickly_pear", "node": "Prickly_B",
		"bands": ["hug", "mid"], "weight": 1.6, "scale": [0.85, 1.15],
		"collide": "none", "satellite": true},
	{"glb": "stromboli/plants/cane_clump", "node": "Cane_Clump",
		"bands": ["mid", "back"], "weight": 0.9, "scale": [0.8, 1.25],
		"collide": "none", "sway": true, "class": "macchia"},
	# --- roca: bazalt spart jos, scorie sus ------------------------------------
	{"glb": "stromboli/rocks/basalt_boulder", "node": "Basalt_C",
		"bands": ["hug", "mid"], "weight": 3.0, "scale": [0.7, 1.3],
		"collide": "hull", "satellite": true},
	{"glb": "stromboli/rocks/basalt_boulder", "node": "Basalt_B",
		"bands": ["mid", "back"], "weight": 2.0, "scale": [0.8, 1.2],
		"collide": "hull"},
	{"glb": "stromboli/rocks/basalt_boulder", "node": "Basalt_A",
		"bands": ["back", "far"], "weight": 1.2, "scale": [0.85, 1.25],
		"collide": "hull"},
	{"glb": "stromboli/rocks/scoria_rock", "node": "Scoria_C",
		"bands": ["hug", "mid"], "weight": 2.4, "scale": [0.7, 1.3],
		"collide": "none", "satellite": true},
	{"glb": "stromboli/rocks/scoria_rock", "node": "Scoria_B",
		"bands": ["mid", "back"], "weight": 1.8, "scale": [0.8, 1.2],
		"collide": "hull"},
	{"glb": "stromboli/rocks/scoria_rock", "node": "Scoria_A",
		"bands": ["back", "far"], "weight": 1.0, "scale": [0.85, 1.2],
		"collide": "hull"},
	{"glb": "stromboli/rocks/lava_slab_broken", "node": "Lava_Slab_C",
		"bands": ["mid", "back"], "weight": 1.0, "scale": [0.8, 1.2],
		"collide": "hull"},
	{"glb": "stromboli/rocks/lava_slab_broken", "node": "Lava_Slab_B",
		"bands": ["back", "far"], "weight": 0.8, "scale": [0.85, 1.2],
		"collide": "hull"},
]


const SCATTER_BAIKAL: Array[Dictionary] = [
	{"glb": "baikal/trees/larch_winter_a", "bands": ["mid", "back", "far"],
		"weight": 0.5, "scale": [0.85, 1.25], "collide": "trunk"},
	{"glb": "baikal/trees/birch_winter_b", "bands": ["mid"],
		"weight": 1.0, "scale": [0.8, 1.1], "collide": "trunk"},
	{"glb": "baikal/trees/pine_siberian_a", "bands": ["mid", "back", "far"],
		"weight": 3.0, "scale": [0.85, 1.15], "collide": "trunk"},
	{"glb": "baikal/rocks/boulder_lichen_a", "bands": ["hug", "mid"],
		"weight": 1.5, "scale": [0.6, 1.4], "collide": "hull",
		"satellite": true},
	{"glb": "baikal/plants/shrub_snow", "bands": ["hug", "mid"],
		"weight": 2.5, "scale": [0.8, 1.3], "collide": "none", "sway": true,
		"satellite": true},
	{"glb": "baikal/plants/grass_tuft_dry", "bands": ["hug"],
		"weight": 4.0, "scale": [0.7, 1.2], "collide": "none", "sway": true,
		"satellite": true},
]


## O piesa din lista unei teme, pe banda data. Intoarce `false` daca nimic nu e
## eligibil sau fisierul lipseste (checkout fara assets) — apelantul cade atunci
## pe plasatorul vechi, ca pista sa ramana jucabila.
##
## Satelitii aleg doar dintre intrarile cu `satellite: true` de pe banda lor;
## daca banda n-are niciuna (padurea departata e numai copaci), iau din TOATE
## intrarile-satelit — un bolovan langa un pin e mai bine decat nimic.
## `classes`: maparea nume-de-piesa -> clasa de material, a TEMEI care cheama.
## Parametru si nu constanta fiindca functia e comuna (Baikal si Stromboli):
## pana in august 2026 aici era scris `BAIKAL_CLASSES`, deci prop-urile
## imprastiate ale Strombolilui erau masurate cu maparea altei piste si nu
## primeau NICIODATA o clasa — de-aia tot frunzisul iesea plat, chiar dupa ce
## piesele fusesera mapate in STROMBOLI_CLASSES.
static func _place_from_set(parent: Node3D, set: Array, band_name: String,
		pos: Vector3, rng: RandomNumberGenerator, satellite: bool,
		classes: Dictionary = BAIKAL_CLASSES) -> bool:
	var picks: Array = []
	for e: Dictionary in set:
		if not (e.get("bands", []) as Array).has(band_name):
			continue
		if satellite and not bool(e.get("satellite", false)):
			continue
		picks.append(e)
	if picks.is_empty() and satellite:
		for e: Dictionary in set:
			if bool(e.get("satellite", false)):
				picks.append(e)
	if picks.is_empty():
		return false
	var entry: Dictionary = TrackScenography._weighted(picks, rng)
	var path := "res://assets/models/" + String(entry["glb"]) + ".glb"
	if not ResourceLoader.exists(path):
		return false
	# `node`: o SINGURA varianta din GLB-urile multi-nod (kitul Stromboli are
	# variante in aproape fiecare fisier). Fara asta s-ar instantia fisierul
	# intreg — adica amandoi maslinii in acelasi punct.
	#
	# `extra`: nodurile care merg IMPREUNA cu el, in aceeasi instanta. Un copac
	# e trunchi + coroana in noduri separate, si n-au sens unul fara altul.
	var model: Node3D = null
	var pick_name := String(entry.get("node", ""))
	if pick_name.is_empty():
		model = (load(path) as PackedScene).instantiate() as Node3D
	else:
		model = pick_from_glb(path, pick_name)
		if model == null:
			return false
		for extra_name in (entry.get("extra", []) as Array):
			var side := pick_from_glb(path, String(extra_name))
			if side != null:
				model.add_child(side)
	if model == null:
		return false
	var sr: Array = entry.get("scale", [1.0, 1.0])
	var s := rng.randf_range(float(sr[0]), float(sr[1]))
	model.scale = Vector3.ONE * s
	var holder: Node3D = model
	match String(entry.get("collide", "none")):
		"trunk":
			# Acelasi cilindru ca la _add_pine: raza trunchiului, nu a coroanei.
			var body := StaticBody3D.new()
			body.add_child(model)
			var aabb := Track.model_aabb(model)
			var cyl := CylinderShape3D.new()
			cyl.height = aabb.size.y
			cyl.radius = maxf(aabb.size.x * 0.13, 0.22)
			var col := CollisionShape3D.new()
			col.shape = cyl
			col.position = Vector3(0.0, aabb.size.y * 0.5, 0.0)
			body.add_child(col)
			holder = body
		"hull":
			var body := StaticBody3D.new()
			body.add_child(model)
			add_hull_collision(body, model)
			holder = body
	parent.add_child(holder)
	holder.position = pos - Vector3.UP * float(entry.get("sink", 0.10))
	holder.rotation.y = rng.randf_range(0.0, TAU)
	# `class`: clasa pusa pe TOATA instanta, cand numele piesei nu poate intra
	# in maparea globala. Cazul de azi e `Cane_Clump` (trestia Strombolilui):
	# numele e PREFIX pentru `Cane_Clump_A/B/C` din `sugar_cane_clump.glb`,
	# lanul manual al Okinawei, care trece prin `prop_classes()` — o intrare
	# globala ar fi imbracat si trestia de zahar in macchia. Aici clasa e
	# legata de INTRAREA din set, deci de pista, nu de nume.
	var forced := String(entry.get("class", ""))
	if bool(entry.get("sway", false)):
		# Frunzisul care se leagana: dubla-fata (foile de 0 grosime dispar pe
		# jumatate altfel) SI pe clasa, daca piesa e mapata. Pana in august
		# 2026 aici era doar `apply_foliage_material`, care pune materialul
		# atlasului si deci STERGEA orice clasa — tufele ieseau blob-uri de o
		# singura culoare oricat de bine ar fi fost mapate.
		if forced.is_empty():
			Palette.apply_foliage_class_materials(model, classes)
		else:
			Palette.apply_foliage_class_material(model, forced)
		model.set_meta(TrackDecorBatch.SWAY_META, true)
	elif not forced.is_empty():
		Palette.apply_triplanar_class(model, forced)
	else:
		# Prin mapare, nu direct pe atlas: bolovanii cu licheni isi iau clasa
		# pictata, restul cade oricum pe materialul lumii (apply_class_materials
		# face exact asta pentru nemapate).
		var stipple := _stipple_classes(path.get_file().get_basename())
		if stipple.is_empty():
			Palette.apply_class_materials(model, classes)
		else:
			var merged := classes.duplicate()
			merged.merge(stipple, true)
			Palette.apply_class_materials(model, merged)
			_strip_stipple_crown(model)
	return true


## Maparea scatter-ului Stromboli: STROMBOLI_CLASSES plus arborii punctati
## (`WorldProp.STR_OLIVE` / `STR_FIG`, aceeasi mapare ca nodurile din scena).
static var _str_classes: Dictionary = {}

static func _stromboli_classes() -> Dictionary:
	if _str_classes.is_empty():
		_str_classes = STROMBOLI_CLASSES.duplicate()
		_str_classes.merge(WorldProp.STR_OLIVE)
		_str_classes.merge(WorldProp.STR_FIG)
	return _str_classes


## Arbore cu COROANA PUNCTATA in decorul din benzi (pinul siberian al Baikalului, dec
## 2026): maparea lui e in `WorldProp.CLASSES_BY_MODEL` (globala, o citesc si nodurile din
## scena), nu in maparea temei. Doar modelele care au carduri (`LEAF_PREFIX`) — un model
## obisnuit din CLASSES_BY_MODEL (clasele lui de nod din scena) nu se amesteca aici. Nodurile
## pe atlas raman nemapate (`apply_class_materials` nu stie de ATLAS_PREFIX; nemapat =
## materialul lumii, adica tot atlasul).
static func _stipple_classes(stem: String) -> Dictionary:
	var out := {}
	var mapping: Dictionary = WorldProp.CLASSES_BY_MODEL.get(stem, {})
	if not mapping.values().has(Palette.LEAF_PREFIX):
		return out
	for part: String in mapping:
		if String(mapping[part]) != Palette.ATLAS_PREFIX:
			out[part] = mapping[part]
	return out


## Arborele punctat din benzi e mereu „de aproape" (decorul copt n-are LOD pe distanta):
## masa de departe (`*_Crown`) se SCOATE — `TrackDecorBatch.bake` coace si nodurile ascunse
## (lectia Stromboli) — iar cardurile nu arunca umbra (o arunca miezul), ca in
## `FlockProp._add_stipple`.
static func _strip_stipple_crown(root: Node) -> void:
	var crowns: Array[Node] = []
	for node in Palette._walk(root):
		var mi := node as MeshInstance3D
		if mi == null:
			continue
		if Palette.is_crown_material(mi.material_override):
			crowns.append(mi)
		elif Palette.is_leaf_material(mi.material_override):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif Palette.is_core_material(mi.material_override):
			Palette.shade_core(mi)
	for c in crowns:
		c.get_parent().remove_child(c)
		c.free()


## Iarna pe Baikal: piesele vin din SCATTER_BAIKAL (lista de mai sus). Ce urmeaza
## dupa primul `if` e plasatorul vechi — aceleasi piese ca la alpin, fara ce nu
## are ce cauta in februarie — si ramane DOAR ca rezerva pentru un checkout fara
## kitul Baikal (larice, mesteceni, bolovani cu licheni).
## FLANCUL MEDITERANEAN (Stromboli). Totul vine din SCATTER_STROMBOLI; nu mai
## exista ramura de rezerva ca la Baikal, fiindca nu exista set mai vechi de pe
## care sa cada — pana acum pista imprumuta props-urile insulare (palmieri si
## coral), care n-au ce cauta pe un vulcan eolian.
##
## Daca setul nu da nimic (checkout fara kit), cade pe scatter-ul generic:
## pietricele, adica exact ce ai vrea sa vezi in locul unui palmier.
static func _place_stromboli_prop(parent: Node3D, spec: TrackDecorSpec,
		band: Dictionary, rng: RandomNumberGenerator, mat: Callable,
		satellite: bool) -> void:
	if _place_from_set(parent, SCATTER_STROMBOLI, String(band["name"]),
			spec.position, rng, satellite, _stromboli_classes()):
		return
	_add_scatter(parent, spec.position, rng, mat)


static func _place_baikal_prop(parent: Node3D, spec: TrackDecorSpec,
		band: Dictionary, rng: RandomNumberGenerator, mat: Callable,
		satellite: bool) -> void:
	var pos := spec.position
	if _place_from_set(parent, SCATTER_BAIKAL, String(band["name"]), pos, rng,
			satellite):
		return
	match band["name"]:
		"hug":
			var roll := rng.randf()
			if roll < 0.28 and _add_simple_prop(parent, ALPINE_SNOW_PATH,
					"SnowPatch", pos, rng, 0.6, 1.2, -0.04):
				return
			if roll < 0.52 and _add_canyon_rock(parent, pos, rng, "S",
					not satellite, 0.55, 1.00, 0.65, 1.00):
				return
			if roll < 0.68 and not satellite and _add_pine(
					parent, pos, rng, PINE_SMALL, false, 0.55, 0.85):
				return
			if not _add_kit_plant(parent, pos, rng, ALPINE_TUFTS, 0.7, 1.0):
				_add_scatter(parent, pos, rng, mat)
		"mid":
			var roll := rng.randf()
			if satellite or roll < 0.20:
				if not _add_canyon_rock(parent, pos, rng, "S", false):
					_add_scatter(parent, pos, rng, mat)
			elif roll < 0.72:
				if not _add_pine(parent, pos, rng, PINE_MID, true, 0.80, 1.15):
					_add_canyon_rock(parent, pos, rng, "M", true)
			elif roll < 0.84:
				_add_kit_plant(parent, pos, rng, ALPINE_TUFTS, 0.85, 1.2)
			else:
				_add_canyon_rock(parent, pos, rng, "M", true)
		_:
			var roll2 := rng.randf()
			if roll2 < 0.70:
				if not _add_pine(parent, pos, rng, PINE_FAR, true, 0.90, 1.35):
					_add_canyon_rock(parent, pos, rng, "M", true)
			elif satellite or roll2 < 0.86:
				_add_canyon_rock(parent, pos, rng, "M", true)
			else:
				_add_canyon_rock(parent, pos, rng, "L", true)


static func _add_pine(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, picks: Array[String],
		collide: bool, s_min: float = 0.85, s_max: float = 1.20) -> bool:
	var name_pick: String = picks[rng.randi_range(0, picks.size() - 1)]
	var kept := pick_from_glb(PINE_PATH, name_pick)
	if kept == null:
		return false
	var s := rng.randf_range(s_min, s_max)
	var holder: Node3D = StaticBody3D.new() if collide else Node3D.new()
	parent.add_child(holder)
	holder.add_child(kept)
	kept.scale = Vector3.ONE * s
	# Coroana pe clasa `pine_needles` (ace pictate, triplanar in spatiul
	# lumii), trunchiul — copilul `Trunk_X` din GLB — pe atlas (WOOD). Un
	# singur material pe toata padurea, oricate scari ar avea instantele;
	# vertex color-ul copt (AO + gradient) se inmulteste peste textura.
	Palette.apply_class_materials(kept, PINE_CLASSES)
	if collide:
		var body := holder as StaticBody3D
		var shape := CylinderShape3D.new()
		var aabb := Track.model_aabb(kept)
		shape.height = aabb.size.y
		# Raza trunchiului, nu a coroanei: ~11% din raza bazei (vezi
		# build_alpine_pines.py), cu un minim ca sa ramana palpabil.
		shape.radius = maxf(aabb.size.x * 0.13, 0.22)
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3(0.0, aabb.size.y * 0.5, 0.0)
		body.add_child(col)
	holder.rotation.y = rng.randf_range(0.0, TAU)
	# Infipt 12 cm: baza conica lasa altfel o muchie de aer pe partea din vale.
	holder.position = pos + Vector3.UP * -0.12
	return true


## Un prop marunt de pe atlas, fara coliziune: flori, petic de zapada, stiva de
## lemne. Exista ca sa nu se scrie a treia oara aceleasi opt linii.
##
## FARA `apply_foliage_material` si fara steagul de legănare, spre deosebire de
## tufe: o stiva de lemne care se unduie in vant ar fi exact detaliul care
## strica iluzia, iar un petic de zapada la fel. Frunzisul se leagana pentru ca
## e frunzis, nu pentru ca e mic.
static func _add_simple_prop(parent: Node3D, path: String, node_name: String,
		pos: Vector3, rng: RandomNumberGenerator,
		s_min: float, s_max: float, sink: float, collide: bool = false) -> bool:
	var kept := pick_from_glb(path, node_name)
	if kept == null:
		return false
	# `collide`: hull pe piesa, sub un corp static care tine pozitia si rotatia (ca
	# `_add_mv_talus`). Implicit fantoma, cum au fost mereu petele de zapada si florile.
	var holder: Node3D = parent
	if collide:
		holder = StaticBody3D.new()
		holder.name = "%s_col" % node_name
		parent.add_child(holder)
		holder.position = pos + Vector3.UP * sink
		holder.rotation.y = rng.randf_range(0.0, TAU)
	holder.add_child(kept)
	if not collide:
		kept.position = pos + Vector3.UP * sink
		kept.rotation.y = rng.randf_range(0.0, TAU)
	kept.scale = Vector3.ONE * rng.randf_range(s_min, s_max)
	Palette.apply_world_material(kept)
	if collide:
		add_hull_collision(holder as StaticBody3D, kept)
	return true


## Tufa de ienupar alpin. Fantoma, ca tot frunzisul.
static func _add_alpine_shrub(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, s_min: float = 0.85,
		s_max: float = 1.25) -> bool:
	var kept := pick_from_glb(ALPINE_SHRUB_PATH, "AlpineShrub")
	if kept == null:
		return false
	parent.add_child(kept)
	kept.position = pos + Vector3.UP * -0.08
	kept.rotation.y = rng.randf_range(0.0, TAU)
	kept.scale = Vector3.ONE * rng.randf_range(s_min, s_max)
	Palette.apply_foliage_material(kept)
	kept.set_meta(TrackDecorBatch.SWAY_META, true)
	return true


## Maruntisuri de plaja, fara coliziune.
static func _add_island_scatter(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, mat: Callable) -> void:
	# Alegere PONDERATA, nu uniforma, si motivul e bugetul: banda lipita de drum
	# pune ~460 de piese pe tur, iar busteanul costa 50 de triunghiuri fata de
	# 120-160 cat costa celelalte. Cu 40% busteni media coboara de la 127 la
	# ~105, adica 12 000 de triunghiuri pe tur — exact marja care tinea pista
	# peste pragul de alarma. Vizual nu se pierde nimic: pe o plaja chiar e mai
	# mult lemn adus de apa decat tufe.
	const PICKS := ["Driftwood", "Driftwood", "Beach_Grass", "Coral_Pebbles",
		"Hibiscus"]
	var kept := pick_from_glb(ISLAND_SCATTER,
		PICKS[rng.randi_range(0, PICKS.size() - 1)])
	if kept == null:
		_add_tropical_bush(parent, pos, rng, mat)
		return
	parent.add_child(kept)
	kept.position = pos + Vector3.UP * -0.15
	kept.rotation.y = rng.randf_range(0.0, TAU)
	kept.scale = Vector3.ONE * rng.randf_range(1.4, 2.1)
	Palette.apply_world_material(kept)


## Tufa subtropicala: hibiscusul cu flori rosii, sau — daca GLB-ul lipseste —
## sfera provizorie de dinainte.
##
## Hibiscusul e singurul rosu NATURAL din decorul insulei, deci merita sa fie
## tufa implicita si nu doar o piesa de scatter printre altele: pata de culoare
## e ce citeste ochiul la 30 m, nu forma frunzei.
static func _add_tropical_bush(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, mat: Callable) -> void:
	const HIBISCUS := "res://assets/models/plants/hibiscus_bush.glb"
	if _oki_dry:
		rng.randf_range(0.0, TAU)
		rng.randf_range(0.75, 1.15)
		return
	if ResourceLoader.exists(HIBISCUS):
		var model := (load(HIBISCUS) as PackedScene).instantiate() as Node3D
		parent.add_child(model)
		model.position = pos + Vector3.UP * -0.12
		model.rotation.y = rng.randf_range(0.0, TAU)
		model.scale = Vector3.ONE * rng.randf_range(0.75, 1.15)
		Palette.apply_world_material(model)
		return
	var bush := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	var r := rng.randf_range(0.5, 0.95)
	sphere.radius = r
	sphere.height = r * 1.3 # mai inalta decat lata: tufa de plaja, nu bolovan
	# Rezolutia se seteaza EXPLICIT. Implicit SphereMesh e 64x32 = 4224 de
	# triunghiuri pentru o tufa de 60 cm (CLAUDE.md, constrangeri mobile).
	#
	# 6x2 = ~24 de triunghiuri, nu 8x4 = ~80. Diferenta pare marunta pana o
	# inmultesti cu 461, cati intra pe banda lipita de drum la 1944 m: masurat,
	# 36 880 de triunghiuri, adica 42% din TOATA pista, pentru niste bile care
	# oricum dispar la prima transa de assets. Un placeholder n-are voie sa
	# consume bugetul lucrului pe care il inlocuieste.
	sphere.radial_segments = 6
	sphere.rings = 2
	bush.mesh = sphere
	bush.position = pos + Vector3.UP * (r * 0.35 - 0.3)
	var tint := float(rng.randi_range(0, 2)) / 2.0 * 0.16
	bush.material_override = mat.call(
		Palette.color(Palette.TROPICAL_GREEN).lightened(tint))
	parent.add_child(bush)


## Trestia de zahar. Intoarce false daca GLB-ul lipseste, ca apelantul sa poata
## pune altceva in loc — un lan cu goluri e mai rau decat unul mai rar.
static func _add_sugar_cane(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator) -> bool:
	const PICKS := ["Cane_Clump_A", "Cane_Clump_B", "Cane_Clump_C"]
	var kept := pick_from_glb(ISLAND_CANE,
		PICKS[rng.randi_range(0, PICKS.size() - 1)])
	if kept == null:
		return false
	parent.add_child(kept)
	# Ingropat 20 cm: tulpinile pornesc dintr-un punct, iar la cota exacta a
	# solului se vede rozeta de la baza si smocul pare pus pe jos.
	kept.position = pos + Vector3.UP * -0.20
	kept.rotation.y = rng.randf_range(0.0, TAU)
	kept.scale = Vector3.ONE * rng.randf_range(0.85, 1.20)
	# Fara coliziune, deliberat: treci PRIN lan. Trestia e o perdea vizuala, si
	# un zid invizibil la marginea drumului ar transforma un decor intr-o
	# pedeapsa.
	Palette.apply_world_material(kept)
	return true


## Viata de plaja: lazi, plute de plasa, oale de awamori, rastele, busteni.
static func _add_beach_clutter(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator) -> bool:
	const PICKS := ["Fishing_Crate", "Net_Floats", "Awamori_Pot",
		"Bamboo_Rack", "Driftwood_Log"]
	var kept := pick_from_glb(ISLAND_CLUTTER,
		PICKS[rng.randi_range(0, PICKS.size() - 1)])
	if kept == null:
		return false
	parent.add_child(kept)
	kept.position = pos + Vector3.UP * -0.06
	kept.rotation.y = rng.randf_range(0.0, TAU)
	kept.scale = Vector3.ONE * rng.randf_range(0.95, 1.25)
	Palette.apply_world_material(kept)
	return true


## Arborii insulei: cocotier, palmier aplecat, pandanus, banyan.
##
## Inlocuieste palmierul provizoriu din cilindru + sfera. Fata de scatter,
## arborii se instantiaza INTREGI (nu prin `pick_from_glb`): fiecare fisier e
## un ansamblu de doua piese — scoarta pe clasa `bark` si frunzisul pe atlas —
## iar a pastra doar un nod ar fi lasat un trunchi fara coroana.
##
## Alegerea e ponderata (vezi ISLAND_TREES), nu uniforma: patru specii in
## proportii egale citesc ca o gradina botanica, nu ca o coasta.
static func _add_island_tree(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, mat: Callable) -> void:
	var roll := rng.randf()
	var acc := 0.0
	var spec: Dictionary = ISLAND_TREES[0]
	for entry: Dictionary in ISLAND_TREES:
		acc += float(entry["weight"])
		if roll <= acc:
			spec = entry
			break
	var path: String = spec["path"]
	if _oki_dry:
		# Aceleasi trei extrageri ca pe calea cu instanta (scara, unghi): stancile
		# vecine din banda raman unde erau.
		rng.randf_range(float(spec["scale_min"]), float(spec["scale_max"]))
		rng.randf_range(0.0, TAU)
		return
	if ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		var s := rng.randf_range(float(spec["scale_min"]),
			float(spec["scale_max"]))
		var radius := float(spec["collide"]) * s
		var holder: Node3D
		if radius > 0.0:
			# Coliziune doar pe TRUNCHI, nu pe coroana: altfel treci prin
			# frunzele care atarna peste drum si te opresti in aer.
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			var aabb := Track.model_aabb(model)
			cyl.radius = radius
			cyl.height = maxf(aabb.size.y * 0.55, 1.0) * s
			shape.shape = cyl
			shape.position = Vector3.UP * (cyl.height * 0.5)
			body.add_child(shape)
			holder = body
		else:
			holder = Node3D.new()
		parent.add_child(holder)
		holder.add_child(model)
		holder.position = pos + Vector3.UP * -0.10
		holder.rotation.y = rng.randf_range(0.0, TAU)
		holder.scale = Vector3.ONE * s
		Palette.apply_class_materials(model, ISLAND_CLASSES)
		return
	_add_palm_placeholder(parent, pos, rng, mat)


## Palmier provizoriu: trunchi inclinat + coroana. Rezerva pentru cand
## coconut_palm.glb & co lipsesc — nu se sterge, e plasa de siguranta care tine
## pista jucabila pe un checkout fara assets.
##
## Inclinarea nu e cosmetica — palmierii de coasta cresc spre lumina, deci un
## pluton de trunchiuri perfect verticale citeste imediat ca geometrie generata.
static func _add_palm_placeholder(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, mat: Callable) -> void:
	var h := rng.randf_range(4.5, 7.0) # style_bible §2: palmieri 4-7 m
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = pos
	holder.rotation.y = rng.randf_range(0.0, TAU)

	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.28
	cyl.height = h
	cyl.radial_segments = 5
	cyl.rings = 0
	trunk.mesh = cyl
	trunk.position = Vector3(0, h * 0.5, 0)
	trunk.rotation.z = rng.randf_range(-0.22, 0.22)
	trunk.material_override = mat.call(Palette.color(Palette.WOOD_WEATHERED))
	holder.add_child(trunk)

	var crown := MeshInstance3D.new()
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = rng.randf_range(1.3, 1.9)
	crown_mesh.height = crown_mesh.radius * 1.1
	crown_mesh.radial_segments = 7
	crown_mesh.rings = 2
	crown.mesh = crown_mesh
	# Urmeaza varful trunchiului inclinat, altfel coroana pluteste langa el.
	crown.position = Vector3(sin(trunk.rotation.z) * -h, h, 0)
	crown.material_override = mat.call(Palette.color(Palette.TROPICAL_GREEN))
	holder.add_child(crown)


## Stanca de corali / bazalt. Placi joase si late, nu bolovani.
static func _add_coral_rock(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, mat: Callable, collide: bool) -> void:
	var kept := pick_from_glb(ISLAND_ROCKS,
		"Coral_Rock_%02d" % rng.randi_range(1, 8))
	var h := rng.randf_range(0.8, 2.6)
	var node: Node3D
	if kept != null:
		node = kept
		# Clasa `coral_rock` (triplanar), NU materialul lumii. Cu atlasul,
		# stancile ieseau cu capacele negre si peretii PORTOCALII: `strata_slots`
		# alterneaza sloturi pe inele, iar cel din mijloc era `rock_dark`
		# (#67421F) — gresia canionului, adica exact culoarea de care fugim pe o
		# insula. Prins pe snapshot de joc, nu in Blender: acolo previzualizarea
		# aplica textura de clasa, deci arata corect.
		# Okinawa: calcarul gri-crem al pistei (`ok_limestone`, deja pe pista), nu
		# gresia inchisa a insulei generice. Doar pe tema okinawa (`_oki_dry` e
		# adevarat doar cat se construiesc benzile ei): Track08 ramane identic.
		var rock_classes := ISLAND_CLASSES
		if _oki_dry:
			rock_classes = ISLAND_CLASSES.duplicate()
			rock_classes["Coral_Rock"] = Palette.TRI_PREFIX + "ok_limestone"
		Palette.apply_class_materials(kept, rock_classes)
		var mi_glb := _first_mesh(kept)
		if mi_glb != null and mi_glb.mesh != null:
			h = mi_glb.mesh.get_aabb().size.y
	else:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		# Late si turtite: raftul de bazalt sapat de mare, nu o piatra rotunda.
		box.size = Vector3(rng.randf_range(1.8, 4.2), h,
			rng.randf_range(1.6, 3.8))
		mi.mesh = box
		mi.position = Vector3.UP * h * 0.5
		mi.material_override = mat.call(
			Palette.color(Palette.VOLCANIC_BLACK).lightened(
				float(rng.randi_range(0, 2)) / 2.0 * 0.14))
		node = mi
	if not collide:
		parent.add_child(node)
		node.position = pos + Vector3.UP * -0.2
		node.rotation.y = rng.randf_range(0.0, TAU)
		return
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.add_child(node)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(h * 0.6, 0.7)
	shape.shape = sphere
	shape.position = Vector3.UP * h * 0.4
	body.add_child(shape)
	body.rotation.y = rng.randf_range(0.0, TAU)
	body.position = pos + Vector3.UP * -0.2


## Tema forest: esantionare prin respingere in dreptunghi (codul dinainte).
static func _build_scattered(root: Node3D, sampler: TrackSideSampler,
		seed_value: int, mat_provider: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var n := sampler.point_count()
	var bounds_min := sampler.baked_point(0)
	var bounds_max := bounds_min
	for i in n:
		var p := sampler.baked_point(i)
		bounds_min = bounds_min.min(p)
		bounds_max = bounds_max.max(p)

	var placed := 0
	var attempts := 0
	while placed < MAX_PLACED and attempts < MAX_ATTEMPTS:
		attempts += 1
		var pos := Vector3(
			rng.randf_range(bounds_min.x - 50.0, bounds_max.x + 50.0),
			0.0,
			rng.randf_range(bounds_min.z - 50.0, bounds_max.z + 50.0))
		# Bug latent, nereclamat: cota era hardcodata 0.0, in timp ce terenul de
		# padure statea la -0.3 plus dune de ±5 m. Copacii de pe Serpentina si
		# Muntele pluteau sau erau ingropati de cand exista pistele alea.
		pos.y = sampler.ground_y(pos.x, pos.z)
		var nearest := sampler.clearance_at(pos)
		if nearest < sampler.half_width() + NEAR_MARGIN or nearest > FAR_LIMIT:
			continue
		placed += 1
		if rng.randf() < 0.7:
			_add_tree(root, pos, rng, mat_provider)
		elif rng.randf() < 0.5:
			_add_glb_rock(root, pos, rng, mat_provider)
		else:
			_add_rock(root, pos, rng, mat_provider)


# ------------------------------------------------------------ prop-uri

## Biblioteca de stanci de canion (canyon_rocks.glb), pe trei clase de marime.
##
## Inlocuieste doua surse care faceau tot desertul sa arate la fel: cei cinci
## elipsoizi netezi din rock_cluster.glb si mesa procedurala de mai jos, care
## era trei cutii suprapuse pe materialul de paleta — fara textura de roca si
## cu muchii perfect drepte. Stancile astea au TREPTE cu buza vizibila si moloz
## la baza; buza e ce se citeste de la 100 m, cand granulatia texturii s-a topit
## in mipmap.
const CANYON_PATH: String = "res://assets/models/rocks/canyon_rocks.glb"
const CANYON_S: Array[String] = ["Canyon_S1", "Canyon_S2", "Canyon_S3",
	"Canyon_S4", "Canyon_S5", "Canyon_S6", "Canyon_S7", "Canyon_S8"]
const CANYON_M: Array[String] = ["Canyon_M1", "Canyon_M2", "Canyon_M3",
	"Canyon_M4", "Canyon_M5", "Canyon_M6"]
const CANYON_L: Array[String] = ["Canyon_L1", "Canyon_L2", "Canyon_L3",
	"Canyon_L4"]

## A DOUA biblioteca de stanci, pe aceleasi trei clase de marime: formatiuni
## ROTUNJITE compuse din Stylized Nature MegaKit (vezi
## tools/blender/build_megakit_rocks.py).
##
## De ce doua si nu una mai mare: `canyon_rocks.glb` are un singur limbaj de
## forma — lespezi suprapuse cu buza, sedimentar erodat in trepte. Optsprezece
## variante ale aceluiasi limbaj tot ca UN tipar citesc de la 60 km/h, fiindca
## ochiul recunoaste GRAMATICA formei inainte sa numere piesele. Masele de
## gresie rotunjite sunt cealalta gramatica din acelasi peisaj; alternanta lor
## e ce transforma "un mesh reciclat" in geologie.
const KIT_ROCK_PATH: String = "res://assets/models/rocks/megakit_rocks.glb"
const KIT_S: Array[String] = ["Kit_S1", "Kit_S2", "Kit_S3", "Kit_S4",
	"Kit_S5", "Kit_S6"]
const KIT_M: Array[String] = ["Kit_M1", "Kit_M2", "Kit_M3", "Kit_M4",
	"Kit_M5", "Kit_M6"]
const KIT_L: Array[String] = ["Kit_L1", "Kit_L2", "Kit_L3", "Kit_L4"]

## Cat din stanci vin din kit. O treime, si cifra are doua justificari care
## trag in aceeasi directie:
##   - estetic: treapta cu buza a canyon_rocks e silueta care se citeste de la
##     100 m, cand granulatia texturii s-a topit in mipmap. Ea ramane familia
##     dominanta; masele rotunjite sunt contrapunctul, nu inlocuitorul.
##   - buget: chiar si dupa colaps, o formatiune din kit costa ~30% peste
##     echivalentul ei de canion (98/601/970 fata de 70/449/748 tris pe clasele
##     S/M/L). Pe Stramtoarea, unde intra ~200 de stanci, fiecare punct de cota
##     in plus se vede in garda.
const KIT_ROCK_SHARE: float = 0.35

## Din ce biblioteca vine o stanca din clasa `cls` ("S", "M" sau "L").
## Intoarce [cale, variante].
static func _rock_source(cls: String, kit: bool) -> Array:
	match cls:
		"S":
			return [KIT_ROCK_PATH, KIT_S] if kit else [CANYON_PATH, CANYON_S]
		"M":
			return [KIT_ROCK_PATH, KIT_M] if kit else [CANYON_PATH, CANYON_M]
		_:
			return [KIT_ROCK_PATH, KIT_L] if kit else [CANYON_PATH, CANYON_L]


## O stanca de canion din clasa de marime `cls` ("S", "M", "L"). Intoarce
## `false` daca AMBELE biblioteci lipsesc, ca apelantul sa cada pe vechiul prop
## in loc sa lase un gol.
##
## Inaltimea se scaleaza SEPARAT de amprenta (`h`), si asta e ce da varietate
## reala: aceeasi silueta la 0.8 si la 1.35 pe verticala citeste ca doua stanci
## diferite, gratis. Textura NU se intinde odata cu ea — clasa de roca e
## triplanara in spatiul LUMII, deci straturile raman la scara lumii indiferent
## cum e scalata instanta. Fara asta, o stanca turtita ar avea straturi turtite
## si s-ar vedea imediat ca e aceeasi piesa reciclata. Din acelasi motiv cele
## doua biblioteci se pot amesteca fara sa se vada cusatura: ambele iau aceeasi
## roca, proiectata in aceeasi lume.
static func _add_canyon_rock(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, cls: String, collide: bool,
		h_min: float = 0.80, h_max: float = 1.30,
		s_min: float = 0.85, s_max: float = 1.25,
		shoulder: Dictionary = {}) -> bool:
	# UN SINGUR numar pentru AMBELE decizii (ce biblioteca, ce varianta), si
	# asta nu e microoptimizare — e conditia ca masuratoarea sa insemne ceva.
	#
	# Prima incercare punea un `rng.randf() < KIT_ROCK_SHARE` inaintea alegerii
	# variantei. Sirul rng al benzii decide insa si cand pica gruparea
	# (`_build_bands`), iar fiecare grupare trage dupa ea 2-5 sateliti. Un
	# singur numar consumat in plus a deplasat tot sirul: Dunele a sarit de la
	# 230 la 398 de stanci fara ca nimic din densitatea CERUTA sa se schimbe, si
	# cifra din garda a devenit imposibil de citit (cat e decor nou, cat e sir
	# deplasat?). Cu un `randi()` in locul vechiului `randi_range()` — amandoua
	# scot exact un numar din generator — asezarea ramane bit-identica fata de
	# inainte, deci diferenta raportata e strict ce am adaugat.
	var draw := rng.randi()
	var kit := float(draw % 1000) / 1000.0 < KIT_ROCK_SHARE
	var kept := _pick_rock(cls, kit, draw)
	if kept == null:
		# O biblioteca lipsa nu trebuie sa lase gol slotul cat timp cealalta e
		# acolo: fallback pe familia opusa inainte de a raporta esec.
		kept = _pick_rock(cls, not kit, draw)
	if kept == null:
		return false
	var s := rng.randf_range(s_min, s_max)
	var h := rng.randf_range(h_min, h_max)
	# Scalarea se aplica INAINTE de orice masuratoare: raza siluetei depinde de
	# ea, si de raza depinde daca stanca incape cu umarul cerut.
	kept.scale = Vector3(s, s * h, s)
	if not shoulder.is_empty():
		var fit := _fit_shoulder(kept, pos, shoulder)
		pos = fit[0]
		collide = fit[1]
	var holder: Node3D
	if collide:
		holder = StaticBody3D.new()
	else:
		holder = Node3D.new()
	parent.add_child(holder)
	holder.add_child(kept)
	# Clasa de roca a lumii: gresie de canion implicit, sisturi alpine pe
	# munte. Steagul bate nuanta — o textura de granit ADEVARATA face ce
	# incerca `rock_tint` sa aproximeze, si o face mai bine (vezi #227 pentru
	# de ce nuanta era o compensare peste doua straturi calde).
	if _rock_class.is_empty():
		Palette.apply_rock_material(kept)
		_tint_rock(kept)
	else:
		Palette.apply_triplanar_class(kept, _rock_class)
	if collide:
		add_hull_collision(holder as StaticBody3D, kept)
	holder.rotation.y = rng.randf_range(0.0, TAU)
	# Infipta putin in nisip: fusta de moloz din model ascunde linia de contact
	# doar daca stanca chiar intra in teren.
	holder.position = pos + Vector3.UP * -0.25
	return true


## Nuanta de roca a lumii curente, ca factor peste albedo. Gol = neatinsa.
##
## Rocile din `megakit_rocks` / `canyon_rocks` au gresia rosiatica a desertului
## COAPTA in vertex colors, iar materialul de clasa le foloseste ca albedo
## (`vertex_color_use_as_albedo`). Pe un munte alpin aia iese portocaliu — s-a
## vazut din prima captura de sus.
##
## Rezolvarea nu e o roca noua (aia ar fi 20 de GLB-uri de granit pentru o
## diferenta de NUANTA), ci acelasi material de clasa cu `albedo_color` mutat.
##
## Costa UN material in plus pe pistele care cer nuanta, si zero pe restul:
## `Palette.tinted_rock_material` il cache-uieste per culoare, deci toate
## stancile alpine impart o singura instanta. S-a incercat intai
## `set_instance_shader_parameter("albedo_tint", ...)` — nu face nimic:
## StandardMaterial3D nu declara uniforma aia, iar apelul e ignorat in tacere,
## adica exact soiul de "reparatie" care trece de o sonda care numara instante
## si pica pe o captura de ecran.
## Veto pe FRACTIE: `Callable(frac) -> bool`, true = nu se pune nimic acolo.
## Setat de Track inainte de build (ca nuanta de roca), gol pe pistele fara
## nevoie. Rostul: portiuni de traseu unde benzile statistice n-au ce cauta —
## drumul de gheata (decorul ar sta pe placa, la larg) — fara sa stie samplerul
## de ele si fara sa carre inca un parametru prin toate semnaturile.
static var _frac_veto: Callable = Callable()

static func set_frac_veto(veto: Callable) -> void:
	_frac_veto = veto

static var _rock_tint: Color = Color.WHITE
## Clasa de textura a stancilor lumii curente. Gol = `rock` (gresia de canion)
## plus eventuala nuanta. Cand e setata, ea BATE nuanta: o piatra care chiar e
## alta piatra n-are nevoie de un filtru de culoare peste ea.
static var _rock_class: String = ""

static func set_rock_tint(tint: Color) -> void:
	_rock_tint = tint


static func set_rock_class(cls: String) -> void:
	_rock_class = cls


static func _tint_rock(model: Node3D) -> void:
	if _rock_tint == Color.WHITE:
		return
	var mat := Palette.tinted_rock_material(_rock_tint)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = mat
	if model is MeshInstance3D:
		(model as MeshInstance3D).material_override = mat


## Impinge stanca in afara pana cand intre marginea asfaltului si silueta ei
## raman `gap` metri liberi. Intoarce [pozitie, poate_fi_solida].
##
## Raza se ia din colturile AABB-ului, nu din latimea lui: holderul primeste
## dupa aceea o rotatie libera pe Y, deci singura marime care nu minte e cea mai
## departata distanta orizontala fata de origine.
##
## Cand nici dupa impingere nu incape (traseul trece pe langa el insusi, si
## impingerea intr-o parte apropie de cealalta bucla), stanca ramane FANTOMA in
## loc sa fie stearsa: un gol in banda se vede, o stanca prin care treci intr-un
## loc anume nu — si e exact compromisul de dinainte, doar ca acum e exceptia,
## nu regula.
static func _fit_shoulder(model: Node3D, pos: Vector3,
		shoulder: Dictionary) -> Array:
	var sampler: TrackSideSampler = shoulder["sampler"]
	var aabb := Track.model_aabb(model)
	var far_x := maxf(absf(aabb.position.x), absf(aabb.end.x))
	var far_z := maxf(absf(aabb.position.z), absf(aabb.end.z))
	var radius := sqrt(far_x * far_x + far_z * far_z)
	var need := sampler.half_width() + float(shoulder["gap"]) + radius
	var have := sampler.clearance_at(pos)
	var solids: Array[Vector3] = shoulder["solids"]
	if have >= need:
		return _claim(pos, radius, solids)
	var out: Vector3 = shoulder["out"]
	out.y = 0.0
	if out.length() < 0.001:
		return [pos, false]
	# Impinsa cu o palma peste prag, si verificata cu aceeasi palma de toleranta.
	# Fara ea impingerea aterizeaza EXACT pe prag, iar verificarea de dupa pica pe
	# ultimul bit al virgulei mobile: 33 de stanci din 98 ramaneau fantoma desi
	# incapusera.
	var moved := pos + out.normalized() * (need - have + SHOULDER_EPS)
	moved.y = sampler.ground_y(moved.x, moved.z)
	if sampler.clearance_at(moved) < need - SHOULDER_EPS:
		return [pos, false]
	# Impingerea e SPRE exterior, adica exact acolo unde stau falezele (1.2-6 m
	# de asfalt). Fara verificarea asta, regula umarului muta stancile din banda
	# lipita fix in interiorul peretelui de canion.
	if _inside_blocker(moved, shoulder.get("blockers", [])):
		return [pos, false]
	return _claim(moved, radius, solids)


## Stanca devine solida doar daca lasa loc de trecere fata de toate stancile
## solide de pana acum. Altfel ramane fantoma, pe pozitia ei.
##
## Regula asta n-a fost o precautie, a fost un diagnostic. Impingerea de mai sus
## muta stancile "in afara", ceea ce PE INTERIORUL unui viraj strans le apropie
## intre ele: razele converg spre centrul curbei. La fractia 0.83 pe Dunele au
## iesit asa trei stanci de banda lipita adunate intr-un cerc de 2.8 m, fix peste
## linia pe care sonda de reintrare aduce masina inapoi pe sosea — si masina n-a
## mai iesit de acolo in 8 secunde.
##
## Cine ramane fantoma nu e o pierdere vizuala: e a doua sau a treia piatra
## dintr-un pachet a carui prima piatra e solida. Lovesti pachetul, doar ca nu te
## poti infige in el.
static func _claim(pos: Vector3, radius: float,
		solids: Array[Vector3]) -> Array:
	for s in solids:
		var d := Vector2(s.x - pos.x, s.y - pos.z).length()
		if d - radius - s.z < SOLID_GAP:
			return [pos, false]
	solids.append(Vector3(pos.x, pos.z, radius))
	return [pos, true]


## Coliziune pe SILUETA modelului: un singur poliedru convex per mesh, calculat
## din geometria lui reala.
##
## Ce inlocuieste: un cilindru cu raza `max(amprenta) * 0.40`. Cifra aia e mai
## mica decat cercul inscris in amprenta (0.50), si o stanca de canion nici nu e
## rotunda — e o lespede in trepte, mai lata pe o axa decat pe cealalta. Cele
## doua erori se adunau: masurat cu raze prin fizica, pe Dunele TOATE stancile
## cu corp aveau silueta neacoperita, in medie cu 0.60 m si pana la 0.93 m.
## Adica exact ce se vede in joc — botul masinii intra in piatra si se opreste
## abia acolo, ca si cum stanca ar fi pe jumatate fantoma.
##
## De ce hull convex si nu o cutie pe AABB: cutia ar avea problema simetrica, ar
## umfla siluetele rotunjite din kit cu pana la 40% in colturi, adica ziduri
## invizibile. Hull-ul urmareste forma reala in ambele familii.
##
## De ce nu trimesh (`create_trimesh_shape`): o stiva in trepte ar da zeci de
## colturi concave in care masina se agata, si e forma cea mai scumpa la contact.
## Convexul umple crestaturile dintre trepte — la nivelul solului asta chiar e
## ce vrei, masina atinge treapta cea mai iesita si aluneca pe langa ea.
## Acelasi rationament ca la falezele din `TrackCliffs._add_collision`.
##
## Punctele se aduc in spatiul CORPULUI cu transformarile din arbore, nu prin
## `global_transform`: decorul se construieste detasat de scena, unde
## transformarile globale inca nu inseamna nimic. Scalarea instantei (inclusiv
## cea neuniforma, pe inaltime) intra astfel direct in puncte — nu ramane pe
## nodul de coliziune, unde formele convexe scalate sunt teren alunecos.
## `only_visible` sare peste mesh-urile stinse. Nu e un detaliu de confort:
## GLB-urile multi-varianta din decorul manual se aseaza stingand variantele
## nefolosite (`visible = false`, vezi docs/decor_manual.md), iar un colizor
## construit din ele ar fi un ZID INVIZIBIL — exact clasa de bug pe care nici
## garda de materiale, nici o captura n-o prind.
##
## `skip_parts`: nume de noduri de mesh care NU primesc hull (implicit nimic, deci
## comportamentul de dinainte). Nascut pe zidul fortului Jodhpur: fantele de
## tragere (`Wall_Glow`) sunt placi aproape plane INAUNTRUL hull-ului pietrei,
## iar Jolt refuza hull-ul lor la unele rotatii („Hull building failed, point 7
## had an error of 0.019") — eroare in log la fiecare incarcare, fara niciun
## castig de coliziune.
static func add_hull_collision(body: StaticBody3D, model: Node3D,
		only_visible: bool = false, skip_parts: Array = []) -> bool:
	if body == null or model == null:
		return false
	var added := false
	for entry in _hull_meshes(model, model.transform, [], only_visible):
		var mi: MeshInstance3D = entry[0]
		var xform: Transform3D = entry[1]
		if not skip_parts.is_empty() and skip_parts.has(String(mi.name)):
			continue
		var src := _hull_points(mi.mesh)
		if src.is_empty():
			continue
		var pts := PackedVector3Array()
		pts.resize(src.size())
		for i in src.size():
			pts[i] = xform * src[i]
		var hull := ConvexPolygonShape3D.new()
		hull.points = pts
		var shape := CollisionShape3D.new()
		shape.shape = hull
		body.add_child(shape)
		added = true
	return added


## Mesh-urile VIZIBILE dintr-un model, fiecare cu transformarea lui pana la
## parintele lui. Publica fiindca decorul manual (`world_prop.gd`) construieste
## si colizoare TRIMESH pentru piesele prin care se TRECE (arcade, tuneluri,
## porti), si are nevoie de exact aceeasi plimbare prin arbore ca hull-urile.
static func visible_meshes(model: Node3D, xform: Transform3D) -> Array:
	return _hull_meshes(model, xform, [], true)


## Cache pe RESURSA de mesh, nu pe instanta: cele 34 de variante din cele doua
## biblioteci se repeta de sute de ori pe o pista, iar calculul hull-ului e
## singura parte scumpa. Scalarea difera de la o instanta la alta, dar ea se
## aplica pe punctele deja calculate (vezi add_hull_collision), deci nu strica
## refolosirea.
static var _hull_cache: Dictionary = {}

static func _hull_points(mesh: Mesh) -> PackedVector3Array:
	if mesh == null:
		return PackedVector3Array()
	var key := mesh.get_rid()
	if _hull_cache.has(key):
		return _hull_cache[key]
	# `simplify=false`, adica hull-ul EXACT peste varfurile mesh-ului, nu
	# aproximarea VHACD. Simplificarea e tentanta (mai putine plane = contact mai
	# ieftin) si pe stancile M/L n-a schimbat nimic masurabil, dar pe cele mici
	# taie din forma: masurat, doua stanci S ramaneau cu 0.70 si 0.85 m de silueta
	# in afara colizorului — exact bug-ul pe care il reparam aici. Hull-ul exact
	# peste 70-750 de triunghiuri e oricum o forma mica.
	var src := mesh.create_convex_shape(true, false) as ConvexPolygonShape3D
	var pts := PackedVector3Array() if src == null else src.points
	_hull_cache[key] = pts
	return pts


## Mesh-urile din model, fiecare cu transformarea lui pana la radacina data.
static func _hull_meshes(node: Node, xform: Transform3D,
		out: Array = [], only_visible: bool = false) -> Array:
	var spatial_self := node as Node3D
	if only_visible and spatial_self != null and not spatial_self.visible:
		return out
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		out.append([mi, xform])
	for c in node.get_children():
		var spatial := c as Node3D
		_hull_meshes(c, xform * spatial.transform if spatial != null else xform,
			out, only_visible)
	return out


## Varianta se alege din CIFRELE DE SUS ale aceluiasi numar din care s-a ales
## biblioteca (cifrele de jos) — vezi nota de la _add_canyon_rock.
static func _pick_rock(cls: String, kit: bool, draw: int) -> Node3D:
	var src := _rock_source(cls, kit)
	var picks: Array = src[1]
	return pick_from_glb(String(src[0]),
		String(picks[(draw / 1000) % picks.size()]))


## --- Vegetatie din Stylized Nature MegaKit -----------------------------------
##
## Ce rezolva: desert_scatter.glb are cinci piese sub 40 de triunghiuri, toate
## sub 60 cm. Sunt corecte ca filler si costa aproape nimic, dar n-au SILUETA —
## la 30 m in fata masinii dispar in nisip, si banda lipita de drum ramane
## optic goala desi are peste o suta de obiecte in ea. Smocurile din kit au
## 0.85-1.45 m: rup linia solului, adica fac exact treaba pentru care banda
## exista.
##
## Toate se instantiaza cu `Palette.foliage_material()` — acelasi atlas, doar
## fara backface culling, fiindca geometria kitului e din foi deschise. Vezi
## nota de la foliage_material() pentru de ce nu s-a mers pe Solidify.
const KIT_PLANT_PATH: String = "res://assets/models/plants/megakit_plants.glb"
## Langa asfalt: nimic peste ~1 m inaltime reala dupa scalare. Un obiect mai
## inalt la 1.5 m de drum ar acoperi apexul urmator.
const KIT_SMALL_PLANTS: Array[String] = ["Tuft_A", "Tuft_B", "Tuft_C",
	"Tuft_D", "Fan_A", "Fan_C", "Rosette_A"]
## Banda de mijloc si mai departe: mase care se vad de la 20 m.
const KIT_BIG_PLANTS: Array[String] = ["Scrub_A", "Fan_B", "Tuft_B", "Tuft_D"]
## Singurul accent VERTICAL din vegetatie. Rar prin constructie (vezi
## _place_band_prop): un copac mort e memorabil la a treia aparitie pe tur si
## tapet la a douazecea, si costa 3.100-3.600 de triunghiuri bucata.
const KIT_DEAD_TREES: Array[String] = ["Dead_A", "Dead_B"]


## O planta din kit, FARA coliziune (ca tot frunzisul: treci prin ea).
## Intoarce `false` daca biblioteca lipseste, ca apelantul sa cada pe vechiul
## prop.
static func _add_kit_plant(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, picks: Array[String],
		s_min: float = 0.85, s_max: float = 1.20) -> bool:
	var name_pick: String = picks[rng.randi_range(0, picks.size() - 1)]
	var kept := pick_from_glb(KIT_PLANT_PATH, name_pick)
	if kept == null:
		return false
	parent.add_child(kept)
	# Infipta 10 cm: modelele au baza plata, iar pe un teren cu panta o baza
	# plata asezata exact pe cota lasa o muchie de aer pe partea din vale.
	kept.position = pos + Vector3.UP * -0.10
	kept.rotation.y = rng.randf_range(0.0, TAU)
	kept.scale = Vector3.ONE * rng.randf_range(s_min, s_max)
	Palette.apply_foliage_material(kept)
	kept.set_meta(TrackDecorBatch.SWAY_META, true)
	return true


## Copac mort: accentul vertical al peisajului de desert.
##
## Spre deosebire de restul vegetatiei, asta e un corp INCHIS (3% muchii de
## contur, doar varfurile de creanga), deci merge pe materialul obisnuit al
## lumii si NU se leagana — un trunchi uscat de 8 m care se indoaie in vant ar
## fi exact detaliul care strica iluzia in loc s-o construiasca.
##
## Primeste coliziune pe trunchi: la 8 m inaltime si langa drum, un copac prin
## care treci citeste ca bug, nu ca decor.
static func _add_dead_tree(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, collide: bool = true) -> bool:
	var name_pick: String = KIT_DEAD_TREES[
		rng.randi_range(0, KIT_DEAD_TREES.size() - 1)]
	var kept := pick_from_glb(KIT_PLANT_PATH, name_pick)
	if kept == null:
		return false
	var s := rng.randf_range(0.72, 1.05)
	var holder: Node3D = StaticBody3D.new() if collide else Node3D.new()
	parent.add_child(holder)
	holder.add_child(kept)
	kept.scale = Vector3.ONE * s
	Palette.apply_world_material(kept)
	if collide:
		# Doar trunchiul, nu si coroana de crengi: un cilindru pe amprenta
		# crengilor ar fi un zid invizibil de 7 m latime in jurul copacului.
		var aabb := Track.model_aabb(kept)
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.38 * s
		cyl.height = maxf(aabb.size.y, 1.0)
		var shape := CollisionShape3D.new()
		shape.shape = cyl
		shape.position = Vector3.UP * (aabb.position.y + aabb.size.y * 0.5)
		holder.add_child(shape)
	holder.rotation.y = rng.randf_range(0.0, TAU)
	holder.position = pos + Vector3.UP * -0.25
	return true


## O piesa marunta din desert_scatter.glb, FARA coliziune.
##
## Astea sunt cele mai numeroase de pe pista (peste 100), asa ca nu primesc corp
## fizic: sunt un MeshInstance3D pus direct sub container. Vizual strang drumul,
## fizic nu exista — vezi comentariul de la banda "hug".
static func _add_scatter(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, mat: Callable) -> void:
	const PICKS := ["Bush_A", "Bush_B", "Pebbles_A", "Pebbles_B", "Grass_Tuft"]
	var name_pick: String = PICKS[rng.randi_range(0, PICKS.size() - 1)]
	var kept := pick_from_glb("res://assets/models/scatter/desert_scatter.glb", name_pick)
	if kept == null:
		_add_dry_bush(parent, pos, rng, mat)
		return
	parent.add_child(kept)
	kept.position = pos + Vector3.UP * -0.15
	kept.rotation.y = rng.randf_range(0.0, TAU)
	# Supradimensionate cu ~70%: la scara reala (tufa de 60cm, pietricica de 30cm)
	# pur si simplu nu se vad de la inaltimea camerei, si banda lipita de drum
	# ramane goala. style_bible §2 cere oricum obiectele cu 10-20% peste scara —
	# aici mergem mai departe pentru ca astea sunt piesele care STRANG cadrul.
	kept.scale = Vector3.ONE * rng.randf_range(1.4, 2.1)
	Palette.apply_world_material(kept)
	# Doar ce are frunze se leagana. O pietricica scuturata de vant ar fi exact
	# genul de detaliu care strica iluzia in loc s-o construiasca.
	#
	# Se pune un SEMN, nu se inregistreaza direct la SwayDriver: pana la
	# coacere nu se stie in ce buffer si la ce index va ajunge tufa asta, iar
	# dupa coacere nodul nu mai exista ca sa fie intrebat. Vezi TrackDecorBatch.
	if name_pick.begins_with("Bush") or name_pick == "Grass_Tuft":
		kept.set_meta(TrackDecorBatch.SWAY_META, true)


## Un grup de bolovani din rock_cluster.glb.
##
## Coliziunea, cand exista, e o SINGURA sfera pe grup — nu una per piatra.
## Falezele aduc deja ~130 de forme; aici nu mai cheltuim.
static func _add_cluster(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, picks: Array, collide: bool,
		mat: Callable) -> void:
	var name_pick: String = picks[rng.randi_range(0, picks.size() - 1)]
	var kept := pick_from_glb("res://assets/models/rocks/rock_cluster.glb", name_pick)
	if kept == null:
		_add_glb_rock(parent, pos, rng, mat)
		return
	var s := rng.randf_range(0.9, 1.3)
	if not collide:
		parent.add_child(kept)
		kept.position = pos + Vector3.UP * -0.2
		kept.rotation.y = rng.randf_range(0.0, TAU)
		kept.scale = Vector3.ONE * s
		Palette.apply_rock_material(kept)
		return
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.add_child(kept)
	kept.scale = Vector3.ONE * s
	Palette.apply_rock_material(kept)
	# Raza din AABB-ul real, nu dintr-un tabel: regenerezi GLB-ul cu alte cote si
	# coliziunea le urmeaza singura.
	var mi := _first_mesh(kept)
	var radius := 1.2 * s
	var height := 2.0 * s
	if mi != null and mi.mesh != null:
		var aabb := mi.mesh.get_aabb()
		radius = maxf(aabb.size.x, aabb.size.z) * 0.38 * s
		height = aabb.size.y * s
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(radius, 0.4)
	shape.shape = sphere
	shape.position = Vector3.UP * height * 0.42
	body.add_child(shape)
	body.rotation.y = rng.randf_range(0.0, TAU)
	body.position = pos + Vector3.UP * -0.2


## Instantiaza un GLB, pastreaza un singur nod si anuleaza offsetul lui din
## fisier (variantele sunt exportate una langa alta pentru vizualizare).
##
## PUBLIC dinadins: il folosesc si TrackCliffs, si TrackScenography. A stat cu
## underscore in timp ce doua clase din afara il chemau oricum — adica era deja
## interfata, doar ca nu scria nicaieri.
##
## CU CACHE din august 2026: decuparea variantei din GLB-ul intreg se face O
## DATA per (fisier, varianta) si rezultatul se impacheteaza intr-un
## PackedScene minuscul; apelurile urmatoare doar il instantiaza. Inainte,
## fiecare piesa plasata instantia TOATA scena GLB si arunca fratii — tivul de
## pe Track08 instantia de ~1000 de ori megakit_plants ca sa pastreze cate un
## smoc, si incarcarea pistei ajunsese la ~10 s. Cache-ul e pe PackedScene
## (RefCounted), nu pe noduri vii, ca sa nu ramana instante orfane la iesire.
## Mesh-urile raman resurse partajate intre instante, deci gruparea din
## TrackDecorBatch.bake() nu se schimba.
static var _pick_cache: Dictionary = {}


static func pick_from_glb(path: String, node_name: String) -> Node3D:
	var key := path + "::" + node_name
	if not _pick_cache.has(key):
		_pick_cache[key] = _pack_pick(path, node_name)
	var packed: PackedScene = _pick_cache[key]
	if packed == null:
		return null
	return packed.instantiate() as Node3D


static func _pack_pick(path: String, node_name: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		return null
	var container := (load(path) as PackedScene).instantiate() as Node3D
	var kept: Node3D = null
	for child in container.get_children():
		if child.name == node_name:
			kept = child
		else:
			# remove_child INAINTE de queue_free (tiparul din
			# Track._extract_glb_node): eliberarea e amanata pana la sfarsitul
			# cadrului, iar cine masoara scena in acelasi cadru — cum face
			# Track._collect_obstacles pentru chevron-uri — vedea ~5.000 de
			# variante-fantoma suprapuse peste fiecare piesa plasata.
			container.remove_child(child)
			child.queue_free()
	if kept == null:
		container.queue_free()
		return null
	container.position = -kept.position
	# pack() salveaza doar nodurile cu owner setat — fara pasul asta scena
	# impachetata ar fi containerul gol, si fiecare piesa ar disparea tacut.
	_set_owner_deep(kept, container)
	var packed := PackedScene.new()
	if packed.pack(container) != OK:
		# Nu se stie sa esueze pe un subarbore de GLB, dar daca totusi o face,
		# piesa e prea importanta ca sa dispara: intoarcem null si apelantul
		# cade pe fallback-ul lui obisnuit (primitive colorate).
		container.free()
		return null
	container.free()
	return packed


static func _set_owner_deep(node: Node, new_owner: Node) -> void:
	node.owner = new_owner
	for c in node.get_children():
		_set_owner_deep(c, new_owner)


static func _first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	for c in node.get_children():
		var found := _first_mesh(c)
		if found != null:
			return found
	return null


static func _add_tree(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator,
		mat: Callable) -> void:
	var tree := StaticBody3D.new()
	parent.add_child(tree)
	tree.position = pos + Vector3.UP * -0.3 # din iarba
	var scale_factor := rng.randf_range(0.8, 1.5)
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.25
	trunk_mesh.bottom_radius = 0.35
	trunk_mesh.height = 1.4 * scale_factor
	# CylinderMesh implicit are 64 de laturi si 4 inele. Un trunchi de copac
	# low-poly n-are nevoie de mai mult de 8 laturi si un inel.
	trunk_mesh.radial_segments = 8
	trunk_mesh.rings = 1
	trunk.mesh = trunk_mesh
	trunk.position = Vector3.UP * 0.7 * scale_factor
	trunk.material_override = mat.call(Color(0.45, 0.3, 0.18))
	tree.add_child(trunk)
	var crown := MeshInstance3D.new()
	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.0 # con
	crown_mesh.bottom_radius = 1.6 * scale_factor
	crown_mesh.height = 3.2 * scale_factor
	crown_mesh.radial_segments = 9 # numar impar: silueta nu iese simetrica
	crown_mesh.rings = 1
	crown.mesh = crown_mesh
	crown.position = Vector3.UP * (1.4 * scale_factor + 1.6 * scale_factor)
	# verde in 4 trepte: padurea are 4 materiale de coroana, nu unul per copac
	var green := 0.45 + float(rng.randi_range(0, 3)) / 3.0 * 0.20
	crown.material_override = mat.call(Color(0.2, green, 0.22))
	tree.add_child(crown)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.4
	cyl.height = 2.5
	shape.shape = cyl
	shape.position = Vector3.UP * 1.25
	tree.add_child(shape)


static func _add_rock(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator,
		mat: Callable) -> void:
	var rock := StaticBody3D.new()
	parent.add_child(rock)
	rock.position = pos + Vector3.UP * -0.2
	rock.rotation.y = rng.randf_range(0.0, TAU)
	var size := rng.randf_range(0.8, 2.2)
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size, size * 0.7, size * 0.8)
	mesh_inst.mesh = box
	mesh_inst.position = Vector3.UP * size * 0.3
	mesh_inst.rotation.z = rng.randf_range(-0.2, 0.2)
	mesh_inst.material_override = mat.call(Color(0.55, 0.55, 0.58))
	rock.add_child(mesh_inst)
	var shape := CollisionShape3D.new()
	var col_box := BoxShape3D.new()
	col_box.size = Vector3(size, size, size * 0.8)
	shape.shape = col_box
	shape.position = Vector3.UP * size * 0.3
	rock.add_child(shape)


## Cactus saguaro din cactus.glb (Blender): trei siluete distincte — fara brate,
## un brat, doua brate — cu coliziune pe trunchi. Modelul aduce UV-uri catre
## slotul de paleta si AO copt in vertex colors; ii inlocuim materialul cu cel
## UNIC al lumii, deci cactusii se grupeaza cu restul decorului in foarte putine
## draw call-uri (vezi docs/blender_export.md).
##
## Variatia NU mai vine din culoare: paleta are un singur verde, prin constructie
## — asta e chiar scopul atlasului. Vine din silueta, rotatie si o scalare mica.
## Inaltimile din model (2.85 / 3.50 / 4.40 m) sunt deja in intervalul cerut de
## style_bible §2, asa ca nu le scalam agresiv — altfel ies din interval.
static func _add_cactus(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator,
		mat: Callable) -> void:
	if not ResourceLoader.exists("res://assets/models/plants/cactus.glb"):
		_add_dry_bush(parent, pos, rng, mat)
		return
	var container := (load("res://assets/models/plants/cactus.glb") as PackedScene) \
		.instantiate() as Node3D
	var picks: Array[String] = ["Cactus_A", "Cactus_B", "Cactus_C"]
	var keep_name: String = picks[rng.randi_range(0, picks.size() - 1)]
	var kept: Node3D = null
	for child in container.get_children():
		if child.name == keep_name:
			kept = child
		else:
			child.queue_free()
	if kept == null:
		container.queue_free()
		_add_dry_bush(parent, pos, rng, mat)
		return
	var body := StaticBody3D.new()
	parent.add_child(body)
	# Banda e ingusta intentionat: variantele acopera deja 2.85-4.40 m, iar
	# style_bible §2 cere 2.8-4.5. O scalare mai generoasa scoate exemplarele
	# extreme din interval — masurat cu tools/probe_decor.gd: 0.92 -> 2.63 m,
	# 0.98 -> 2.79 m (sub prag), 1.03 -> 4.53 m (peste prag).
	# Variatia vine din silueta si rotatie, nu din scara.
	var s := rng.randf_range(0.99, 1.02)
	container.scale = Vector3.ONE * s
	container.position = -kept.position * s # variantele sunt exportate in origine
	body.add_child(container)
	Palette.apply_world_material(container)
	# Inaltimea se citeste din model: regenerezi GLB-ul cu alte cote si coliziunea
	# o urmeaza singura, fara tabel de inaltimi hardcodat.
	var h := 3.2
	var mi := kept as MeshInstance3D
	if mi != null and mi.mesh != null:
		h = mi.mesh.get_aabb().size.y * s
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.34
	cyl.height = h
	shape.shape = cyl
	shape.position = Vector3.UP * h * 0.5
	body.add_child(shape)
	body.rotation.y = rng.randf_range(0.0, TAU)
	body.position = pos + Vector3.UP * -0.3


static func _add_glb_rock(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, mat: Callable) -> void:
	if not ResourceLoader.exists("res://assets/models/rocks/rocks.glb"):
		_add_rock(parent, pos, rng, mat)
		return
	var container := (load("res://assets/models/rocks/rocks.glb") as PackedScene) \
		.instantiate() as Node3D
	var picks: Array[String] = ["rock_small", "rock_medium", "rock_large"]
	var keep_name: String = picks[rng.randi_range(0, 2)]
	var kept: Node3D = null
	for child in container.get_children():
		if child.name == keep_name:
			kept = child
		else:
			child.queue_free()
	if kept == null:
		container.queue_free()
		_add_rock(parent, pos, rng, mat)
		return
	var body := StaticBody3D.new()
	parent.add_child(body)
	var s := rng.randf_range(0.55, 0.85)
	container.scale = Vector3.ONE * s
	container.position = -kept.position * s # anuleaza asezarea "una langa alta"
	body.add_child(container)
	# Inaltimea din AABB, nu dintr-un tabel. Cele trei cifre scrise de mana
	# (2.0 / 3.5 / 5.0) se nimereau exacte, dar rocks.glb e un asset vechi fara
	# UV pe sloturi si urmeaza sa fie scos — cand se intampla, coliziunea nu
	# trebuie sa ramana potrivita pe geometria care a plecat.
	var h: float = 3.5 * s
	var mi_rock := _first_mesh(kept)
	if mi_rock != null and mi_rock.mesh != null:
		h = mi_rock.mesh.get_aabb().size.y * s
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = h * 0.45
	shape.shape = sphere
	shape.position = Vector3.UP * h * 0.4
	body.add_child(shape)
	body.rotation.y = rng.randf_range(0.0, TAU)
	body.position = pos + Vector3.UP * -0.3


## Tufa uscata: doar vizual, treci prin ea.
static func _add_dry_bush(parent: Node3D, pos: Vector3,
		rng: RandomNumberGenerator, mat: Callable) -> void:
	var bush := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	var r := rng.randf_range(0.4, 0.8)
	sphere.radius = r
	sphere.height = r
	# Implicit SphereMesh e 64x32 = 4224 triunghiuri — pentru o tufa de 40cm,
	# adica geometria unei planete pe ceva cat o roata. La 8x4 ramane rotunda
	# la orice viteza de trecere si costa 64.
	sphere.radial_segments = 8
	sphere.rings = 4
	bush.mesh = sphere
	bush.position = pos + Vector3.UP * (r * 0.3 - 0.3)
	# Slotul de vegetatie uscata din paleta, in 3 trepte de nuanta (nu continuu,
	# altfel fiecare tufa ar cere material propriu).
	var tint := float(rng.randi_range(0, 2)) / 2.0 * 0.18
	bush.material_override = mat.call(
		Palette.color(Palette.DRY_VEGETATION).lightened(tint))
	parent.add_child(bush)


## --- Covorul de vegetatie Okinawa (Track20) ----------------------------------
##
## Tema `okinawa` pornise ca o copie a lui `island`, deci scatterul procedural
## punea pe ea vegetatia insulei generice (36 cocotieri, 14 palmieri aplecati,
## 8 banyani, 10 pandanusi, 95 hibiscusi). Brief-ul (okinawa.md §0.1) scoate
## cocotierul ca arbore dominant. Aici vocabularul e al kitului nou, pe tiparul
## covorului Monument Valley: slotul benzii isi pastreaza stancile de corali si
## maruntisurile (`_oki_dry` consuma aceleasi extrageri de rng pentru arbori si
## tufe, fara instante), iar vegetatia vine din palcuri emise direct in
## MultiMesh, pe celule de 120 m (culling).
##
## Totul e FANTOMA (fara coliziune): covorul nu poate schimba nici fizica, nici
## ProbeRace. Arborii cu corp (primul rand de langa drum) sunt piese de mana ale
## POI-urilor, in DecorManual.
##
## ZONELE: POI-urile pun decor manual pe fractiile lor si covorul nu are voie sa
## le umple. `OKI_ZONES` da, pe fiecare parte a drumului, distanta minima fata de
## MARGINEA asfaltului si densitatea; ce e in DecorManual (cladiri, ziduri,
## turnuri) respinge si el covorul, prin `Track._set_decor_veg_exclusions`.
const OKI_KIT_DIR: String = "res://assets/models/okinawa/"
const OKI_OLD_DIR: String = "res://assets/models/"
const OKI_FUKUGI: Array[String] = ["oki:plants/fukugi_tree_a.glb",
	"oki:plants/fukugi_tree_b.glb", "oki:plants/fukugi_tree_c.glb"]
const OKI_PINE: String = "oki:plants/ryukyu_pine.glb"
const OKI_CYCAD: String = "oki:plants/cycad.glb"
const OKI_FAN: String = "oki:plants/fan_palm.glb"
const OKI_BOUG: String = "oki:plants/bougainvillea.glb"
## Banianul punctat (dec 2026): fisier nou al kitului; `trees/banyan.glb` ramane al Track08.
const OKI_BANYAN: String = "oki:plants/banyan_tree.glb"
const OKI_PANDANUS: String = "old:trees/pandanus.glb"
const OKI_HIBISCUS: String = "old:plants/hibiscus_bush.glb"
const OKI_NOTCH: Array[String] = ["oki:rocks/notch_rock_a.glb",
	"oki:rocks/notch_rock_b.glb", "oki:rocks/notch_rock_c.glb"]

## Pasul dintre palcuri (m, pe o parte a drumului): (pondere, min, max). Palcurile
## de fukugi sunt mari, deci pasul e mai lung decat la salvia din Monument.
const OKI_GAP_MIX: Array = [[0.55, 4.0, 9.0], [0.30, 9.0, 20.0], [0.15, 20.0, 45.0]]
## Distanta palcului fata de MARGINEA asfaltului: (pondere, min, max).
const OKI_OFFSET_MIX: Array = [[0.30, 3.0, 8.0], [0.40, 8.0, 16.0], [0.30, 16.0, 30.0]]
const OKI_FAR_OFFSET: Vector2 = Vector2(30.0, 62.0)
const OKI_FAR_GAP: Vector2 = Vector2(14.0, 34.0)
## Cat de aproape de marginea LOCALA a asfaltului poate fi centrul unui tufis.
const OKI_ROAD_CLEAR_M: float = 2.2
## Sub cota asta (m peste mare) terenul e fasie de plaja: pandanus, cicade.
const OKI_COAST_TOP: float = 2.6

## Zonele (fractie pe distanta). `l`/`r` = stanga/dreapta in sensul cursei:
## `min` = distanta minima fata de marginea asfaltului (palcurile mai apropiate
## sunt mutate dincolo), `dens` = probabilitatea de a pastra un loc, `low` = doar
## tufe/pandanus, fara arbori. Motivele (contractul okinawa_poi_gauntlet.md):
##   A  satul/portul: dreapta e satul (case pana la ~60 m) -> covor doar dincolo;
##      stanga e plaja de 60 m -> tufe si pandanus, nimic inalt.
##   B  aleea de fukugi de mana (2 randuri la 10-13 m) + zid + case -> dincolo de 22 m.
##   C  campurile de trestie pe dreapta la 8-60 m; palatul trebuie sa se vada.
##   D  zidurile gusuku, palatul la 26 m stanga -> dincolo de 30 m.
##   E  cornisa (stanga cade in mare de la ~0.55), farul la 54 m stanga.
##   F  podul 0.6365-0.7018 (canal): nimic intre 0.630 si 0.710.
##   G  fasia de plaja; tromba 0.755-0.80 (rataceste pe +-20 m) -> mai rar, mai departe.
##   H  digul: stanga apa si tetrapozi, dreapta golful -> doar tufe joase.
const OKI_ZONES: Array = [
	{"f": [0.0, 0.1023],
		"l": {"min": 6.0, "dens": 0.60, "low": true},
		"r": {"min": 62.0, "dens": 0.55, "low": false}},
	{"f": [0.1023, 0.205],
		"l": {"min": 22.0, "dens": 0.65, "low": false},
		"r": {"min": 22.0, "dens": 0.65, "low": false}},
	{"f": [0.205, 0.333],
		"l": {"min": 10.0, "dens": 0.55, "low": false},
		"r": {"min": 62.0, "dens": 0.55, "low": false}},
	{"f": [0.333, 0.474],
		"l": {"min": 30.0, "dens": 0.50, "low": false},
		"r": {"min": 30.0, "dens": 0.50, "low": false}},
	{"f": [0.474, 0.55],
		"l": {"min": 28.0, "dens": 0.55, "low": false},
		"r": {"min": 14.0, "dens": 0.55, "low": false}},
	{"f": [0.55, 0.63],
		"l": {"min": 14.0, "dens": 0.45, "low": false},
		"r": {"min": 14.0, "dens": 0.45, "low": false}},
	{"f": [0.63, 0.71],
		"l": {"min": 14.0, "dens": 0.0, "low": true},
		"r": {"min": 14.0, "dens": 0.0, "low": true}},
	{"f": [0.71, 0.737],
		"l": {"min": 10.0, "dens": 0.55, "low": false},
		"r": {"min": 10.0, "dens": 0.55, "low": false}},
	{"f": [0.737, 0.755],
		"l": {"min": 9.0, "dens": 0.55, "low": true},
		"r": {"min": 9.0, "dens": 0.55, "low": true}},
	{"f": [0.755, 0.80],
		"l": {"min": 16.0, "dens": 0.40, "low": true},
		"r": {"min": 16.0, "dens": 0.40, "low": true}},
	{"f": [0.80, 0.824],
		"l": {"min": 9.0, "dens": 0.55, "low": true},
		"r": {"min": 9.0, "dens": 0.55, "low": true}},
	{"f": [0.824, 0.974],
		"l": {"min": 14.0, "dens": 0.35, "low": true},
		"r": {"min": 14.0, "dens": 0.40, "low": true}},
	{"f": [0.974, 1.001],
		"l": {"min": 6.0, "dens": 0.60, "low": true},
		"r": {"min": 62.0, "dens": 0.55, "low": false}},
]
## Cota marii (y absolut), pusa de Track inainte de `build`.
static var _oki_sea_y: float = 0.05


static func set_oki_sea(y: float) -> void:
	_oki_sea_y = y


static func _oki_zone(frac: float, side_sign: float) -> Dictionary:
	for z: Dictionary in OKI_ZONES:
		var f: Array = z["f"]
		if frac >= float(f[0]) and frac < float(f[1]):
			return z["l"] if side_sign < 0.0 else z["r"]
	return {}


## Sablonul unei piese (nod instantiat, cu clasele de material puse). Cheia:
## "oki:<cale in assets/models/okinawa/>" sau "old:<cale in assets/models/>".
static func _oki_template(key: String) -> Node3D:
	var rel := key.substr(4)
	var full := (OKI_KIT_DIR if key.begins_with("oki:") else OKI_OLD_DIR) + rel
	if not ResourceLoader.exists(full):
		return null
	var node := (load(full) as PackedScene).instantiate() as Node3D
	var stem := rel.get_file().get_basename()
	if key.begins_with("oki:"):
		# Nodurile marcate ATLAS_PREFIX raman pe materialul lumii (= atlasul): pentru
		# `apply_class_materials` asta inseamna "fara intrare in mapare".
		var cls: Dictionary = {}
		var all: Dictionary = WorldProp.CLASSES_OKINAWA.get(stem, {}).duplicate()
		# Arborii cu coroana punctata (fukugi, pinul Ryukyu, banianul; dec 2026) sunt mapati in
		# CLASSES_BY_MODEL, ca sa-i gaseasca si stolurile (`FlockProp._stipple_parts`).
		all.merge(WorldProp.CLASSES_BY_MODEL.get(stem, {}))
		for node_name: String in all:
			if String(all[node_name]) != Palette.ATLAS_PREFIX:
				cls[node_name] = all[node_name]
		# Trunchiul banianului e pe scoarta cu UV-uri din ISLAND_CLASSES (pe nodurile din
		# DecorManual o pune WorldProp din `prop_classes()`), nu in CLASSES_BY_MODEL.
		if stem == "banyan_tree":
			cls["OkiBanyan_Trunk"] = ISLAND_CLASSES["OkiBanyan_Trunk"]
		Palette.apply_class_materials(node, cls)
		_oki_stipple_parts(node)
	elif stem == "pandanus":
		Palette.apply_class_materials(node, ISLAND_CLASSES)
	else:
		Palette.apply_world_material(node)
	return node


## Arbore punctat in covor: un MultiMesh n-are LOD pe instanta, deci covorul poarta
## infatisarea de aproape, ca arborii pusi ca nod. Masa de departe (`*_Crown`) se
## ascunde (`_mv_collect` sare nodurile ascunse); cardurile nu arunca umbra (shaderul
## le strange oricum in pasa de umbra, o arunca miezul), ca in `FlockProp._add_stipple`.
static func _oki_stipple_parts(n: Node) -> void:
	for c in n.get_children():
		_oki_stipple_parts(c)
	var mi := n as MeshInstance3D
	if mi == null:
		return
	if Palette.is_crown_material(mi.material_override):
		mi.visible = false
	elif Palette.is_leaf_material(mi.material_override):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif Palette.is_core_material(mi.material_override):
		Palette.shade_core(mi)


## Un loc bun pentru o planta? (departe de asfalt, pe uscat, nu in canal, nu pe
## o piesa de mana, nu lipit de alta planta din acelasi palc).
static func _oki_try(sampler: TrackSideSampler, p: Vector3, hw: float,
		margin: float, sep: float, placed: Array[Vector3],
		blockers: Array) -> bool:
	if _mv_near_road(p, hw + margin):
		return false
	if sampler.channel_mix(p.x, p.z) > 0.3:
		return false
	if p.y - _oki_sea_y < 0.4:
		return false
	if _inside_blocker(p, blockers) or _in_veg_exclusion(p, 0.5):
		return false
	for q in placed:
		var dx := q.x - p.x
		var dz := q.z - p.z
		if dx * dx + dz * dz < sep * sep:
			return false
	return true


static func _oki_put(sampler: TrackSideSampler, rng: RandomNumberGenerator,
		key: String, center: Vector3, dist: float, hw: float, margin: float,
		sep: float, s_lo: float, s_hi: float, placed: Array[Vector3],
		blockers: Array) -> bool:
	var p := center
	if dist > 0.0:
		var ang := rng.randf_range(0.0, TAU)
		p = center + Vector3(cos(ang), 0.0, sin(ang)) * dist
		p.y = sampler.ground_y(p.x, p.z)
	if not _oki_try(sampler, p, hw, margin, sep, placed, blockers):
		return false
	_mv_emit_plant(p, rng, key, s_lo, s_hi)
	placed.append(p)
	return true


static func _oki_fukugi(rng: RandomNumberGenerator) -> String:
	return OKI_FUKUGI[rng.randi_range(0, OKI_FUKUGI.size() - 1)]


## Tufele de subcrescut: cicade si hibiscus (cate un petec rosu), la scara
## dioramei (kitul vechi vine mic: hibiscusul de 0.9 m nu se vede la 30 m).
static func _oki_under(sampler: TrackSideSampler, rng: RandomNumberGenerator,
		center: Vector3, dist: float, hw: float, placed: Array[Vector3],
		blockers: Array) -> void:
	if rng.randf() < 0.35:
		_oki_put(sampler, rng, OKI_CYCAD, center, dist, hw, 2.6, 1.8, 1.1, 1.6,
			placed, blockers)
	else:
		_oki_put(sampler, rng, OKI_HIBISCUS, center, dist, hw, 2.2, 1.4, 1.6, 2.3,
			placed, blockers)


## Un palc de fukugi (3-6 arbori in ~4.5 m, unul mai mare) cu subcrescut.
static func _oki_grove(sampler: TrackSideSampler, rng: RandomNumberGenerator,
		spec: TrackDecorSpec, hw: float, blockers: Array,
		placed: Array[Vector3]) -> void:
	var n := rng.randi_range(3, 6)
	var c := spec.position
	var tries := 0
	var i := 0
	while i < n and tries < 20:
		tries += 1
		var big := i == 0
		var dist := 0.0 if i == 0 else rng.randf_range(1.8, 4.8)
		if _oki_put(sampler, rng, _oki_fukugi(rng), c, dist, hw, 5.0, 2.3,
				1.10 if big else 0.90, 1.35 if big else 1.20, placed, blockers):
			i += 1
	for k in rng.randi_range(1, 3):
		_oki_under(sampler, rng, c, rng.randf_range(2.5, 6.0), hw, placed, blockers)


## Un sir scurt de fukugi (3-5, la 3.6-5 m unul de altul), paralel cu drumul —
## perdea de vant, nu gradina. Indoit usor, cu jitter, ca sa nu fie rigla.
static func _oki_row(sampler: TrackSideSampler, rng: RandomNumberGenerator,
		spec: TrackDecorSpec, hw: float, blockers: Array,
		placed: Array[Vector3]) -> void:
	var n := rng.randi_range(3, 5)
	var step := rng.randf_range(3.6, 5.0)
	var bend := rng.randf_range(-0.12, 0.12)
	var start := -0.5 * step * float(n - 1)
	for i in n:
		var t := start + step * float(i)
		var p := spec.position + spec.along * t \
			+ spec.normal_out * (bend * t + rng.randf_range(-0.6, 0.6))
		p.y = sampler.ground_y(p.x, p.z)
		if _oki_try(sampler, p, hw, 5.0, 2.4, placed, blockers):
			_mv_emit_plant(p, rng, _oki_fukugi(rng), 0.95, 1.30)
			placed.append(p)
	if rng.randf() < 0.5:
		_oki_under(sampler, rng, spec.position, rng.randf_range(2.0, 5.0), hw,
			placed, blockers)


## Cicade/hibiscus in petec (3-5), cu cate o bougainvillea rara.
static func _oki_shrubs(sampler: TrackSideSampler, rng: RandomNumberGenerator,
		spec: TrackDecorSpec, hw: float, blockers: Array,
		placed: Array[Vector3]) -> void:
	var n := rng.randi_range(3, 5)
	var tries := 0
	var i := 0
	while i < n and tries < 18:
		tries += 1
		var dist := 0.0 if i == 0 else rng.randf_range(1.5, 3.8)
		var r := rng.randf()
		var ok := false
		if r < 0.28:
			ok = _oki_put(sampler, rng, OKI_CYCAD, spec.position, dist, hw, 2.6,
				1.8, 1.1, 1.7, placed, blockers)
		elif r < 0.90:
			ok = _oki_put(sampler, rng, OKI_HIBISCUS, spec.position, dist, hw, 2.2,
				1.4, 1.6, 2.4, placed, blockers)
		else:
			ok = _oki_put(sampler, rng, OKI_BOUG, spec.position, dist, hw, 2.6,
				2.0, 1.3, 1.8, placed, blockers)
		if ok:
			i += 1


## Pandanus (kit vechi, ~1.6x) in grup de 2-4 cu cate o cicada.
static func _oki_pandanus(sampler: TrackSideSampler, rng: RandomNumberGenerator,
		spec: TrackDecorSpec, hw: float, blockers: Array,
		placed: Array[Vector3]) -> void:
	var n := rng.randi_range(2, 4)
	var tries := 0
	var i := 0
	while i < n and tries < 14:
		tries += 1
		var dist := 0.0 if i == 0 else rng.randf_range(2.2, 4.5)
		if _oki_put(sampler, rng, OKI_PANDANUS, spec.position, dist, hw, 3.2, 2.6,
				1.40, 1.85, placed, blockers):
			i += 1
	if rng.randf() < 0.6:
		_oki_put(sampler, rng, OKI_CYCAD, spec.position, rng.randf_range(3.0, 5.5),
			hw, 2.6, 1.8, 1.1, 1.6, placed, blockers)


## Un singur exemplar mare (pin / banyan / palmier-evantai), cu 1-2 tufe la poale.
static func _oki_hero(sampler: TrackSideSampler, rng: RandomNumberGenerator,
		key: String, spec: TrackDecorSpec, hw: float, blockers: Array,
		placed: Array[Vector3]) -> void:
	var s_lo := 1.0
	var s_hi := 1.3
	var margin := 7.0
	if key == OKI_BANYAN:
		s_lo = 1.4
		s_hi = 1.75
		margin = 9.0
	elif key == OKI_PINE:
		s_lo = 0.9
		s_hi = 1.25
	elif key == OKI_FAN:
		margin = 5.0
	if _oki_put(sampler, rng, key, spec.position, 0.0, hw, margin, 3.0, s_lo,
			s_hi, placed, blockers):
		for k in rng.randi_range(1, 2):
			_oki_under(sampler, rng, spec.position, rng.randf_range(2.5, 5.0), hw,
				placed, blockers)


static func _oki_clump(sampler: TrackSideSampler, rng: RandomNumberGenerator,
		spec: TrackDecorSpec, off: float, low_only: bool, blockers: Array) -> void:
	var hw := sampler.half_width_at(spec.index)
	var coastal := spec.position.y - _oki_sea_y < OKI_COAST_TOP
	# Tabel de ponderi (nume, pondere), filtrat dupa distanta fata de asfalt:
	# arbori de la 6 m, pini de la 9, banyan de la 14. Lipit de drum: tufe.
	var table: Array = []
	if low_only or off < 6.0:
		table = [["shrubs", 2.4], ["boug", 0.35]]
		if off >= 4.0:
			table.append(["pandanus", 1.6 if coastal else 0.2])
	elif coastal:
		table = [["grove", 1.6], ["row", 0.8], ["shrubs", 2.2], ["pandanus", 2.0],
			["pine", 0.5 if off >= 9.0 else 0.0], ["fan", 0.25], ["boug", 0.35]]
	else:
		table = [["grove", 3.0], ["row", 1.3], ["shrubs", 2.0], ["pandanus", 0.25],
			["pine", 1.1 if off >= 9.0 else 0.0],
			["banyan", 0.35 if off >= 14.0 else 0.0], ["fan", 0.15], ["boug", 0.45]]
	var total := 0.0
	for row: Array in table:
		total += float(row[1])
	var roll := rng.randf() * total
	var kind: String = (table[table.size() - 1] as Array)[0]
	for row: Array in table:
		roll -= float(row[1])
		if roll <= 0.0:
			kind = row[0]
			break
	var placed: Array[Vector3] = []
	match kind:
		"grove":
			_oki_grove(sampler, rng, spec, hw, blockers, placed)
		"row":
			_oki_row(sampler, rng, spec, hw, blockers, placed)
		"pandanus":
			_oki_pandanus(sampler, rng, spec, hw, blockers, placed)
		"pine":
			_oki_hero(sampler, rng, OKI_PINE, spec, hw, blockers, placed)
		"banyan":
			_oki_hero(sampler, rng, OKI_BANYAN, spec, hw, blockers, placed)
		"fan":
			_oki_hero(sampler, rng, OKI_FAN, spec, hw, blockers, placed)
		"boug":
			var n := rng.randi_range(2, 3)
			for i in n:
				_oki_put(sampler, rng, OKI_BOUG, spec.position,
					0.0 if i == 0 else rng.randf_range(2.0, 3.2), hw, 2.6, 2.0,
					1.3, 1.8, placed, blockers)
		_:
			_oki_shrubs(sampler, rng, spec, hw, blockers, placed)


## Stanci-ciuperca rare in apa putin adanca de langa mal (nu pe drum, nu in canal,
## nu intre 0.62 si 0.72 unde e podul). Fantoma, ca restul covorului; cele cu
## corp sunt piesele de mana ale POI-urilor E/F/G/H.
const OKI_NOTCH_MAX: int = 6


static func _oki_notches(sampler: TrackSideSampler, seed_value: int,
		total: float, blockers: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + hash("oki_notch")
	var placed: Array[Vector3] = []
	var d := rng.randf_range(20.0, 60.0)
	while d < total and placed.size() < OKI_NOTCH_MAX:
		d += rng.randf_range(8.0, 22.0)
		if d >= total:
			break
		var frac := d / total
		if (frac > 0.62 and frac < 0.72) or _in_veg_window(d):
			continue
		var side_sign := -1.0 if rng.randf() < 0.65 else 1.0
		var off := rng.randf_range(14.0, 110.0)
		var spec := sampler._make_spec(d, side_sign, off)
		if spec == null:
			continue
		var p := spec.position
		var depth := _oki_sea_y - p.y
		# apa de 0.4-6 m adancime (platforma se prabuseste repede: la G fundul e la
		# -2.5 m la 20 m de asfalt, la H la -4.7 m; stanca sta pe nisa, nu pe fund)...
		if depth < 0.4 or depth > 6.0:
			continue
		# ...cu uscat la <= 22 m spre drum ("langa mal", nu in larg)
		var s1 := p - spec.normal_out * 10.0
		var s2 := p - spec.normal_out * 22.0
		if sampler.ground_y(s1.x, s1.z) - _oki_sea_y < 0.3 \
				and sampler.ground_y(s2.x, s2.z) - _oki_sea_y < 0.3:
			continue
		if _mv_near_road(p, sampler.half_width_at(spec.index) + 10.0):
			continue
		if _inside_blocker(p, blockers) or _in_veg_exclusion(p, 6.0):
			continue
		var too_close := false
		for q in placed:
			if Vector2(q.x - p.x, q.z - p.z).length() < 45.0:
				too_close = true
				break
		if too_close:
			continue
		var key := OKI_NOTCH[rng.randi_range(0, OKI_NOTCH.size() - 1)]
		# Nisa de la baza sta la ~0.4 m: se aseaza cu nisa la linia apei.
		_mv_emit(key, Vector3(p.x, _oki_sea_y - 0.35, p.z),
			rng.randf_range(0.0, TAU), rng.randf_range(0.65, 1.0))
		placed.append(p)


static func _build_oki_carpet(root: Node3D, sampler: TrackSideSampler,
		seed_value: int, blockers: Array) -> void:
	var container := Node3D.new()
	container.name = "Band_carpet"
	root.add_child(container)
	_mv_buf.clear()
	_mv_road_grid_build(sampler)
	var total := sampler.total_length()
	if total <= 0.0:
		return
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + 7919
	noise.frequency = 1.0 / 110.0
	var si := 0
	for side_sign: float in [-1.0, 1.0]:
		for far: bool in [false, true]:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value + hash("oki_carpet_%d" % si)
			si += 1
			var d := rng.randf_range(0.0, 10.0)
			while d < total:
				var gap: float
				if far:
					gap = rng.randf_range(OKI_FAR_GAP.x, OKI_FAR_GAP.y)
				else:
					gap = _mix_pick(rng, OKI_GAP_MIX)
					# Zgomotul de joasa frecventa: pete dese / goluri lungi.
					gap *= remap(noise.get_noise_1d(d + side_sign * 500.0),
						-1.0, 1.0, 0.6, 1.6)
				d += gap
				if d >= total:
					break
				# Extragerile se fac INAINTE de orice `continue`, ca un veto sa nu
				# mute restul sirului de rng.
				var off := _mix_pick(rng, OKI_OFFSET_MIX)
				if far:
					off = rng.randf_range(OKI_FAR_OFFSET.x, OKI_FAR_OFFSET.y)
				var keep_roll := rng.randf()
				var shift := rng.randf_range(0.0, 14.0)
				if _in_veg_window(d):
					continue
				var zone := _oki_zone(d / total, side_sign)
				if zone.is_empty() or keep_roll > float(zone["dens"]):
					continue
				var zmin := float(zone["min"])
				if off < zmin:
					off = zmin + shift
				var spec := sampler._make_spec(d, side_sign, off)
				if spec == null or spec.is_ravine:
					continue
				if _mv_near_road(spec.position,
						sampler.half_width_at(spec.index) + OKI_ROAD_CLEAR_M):
					continue
				if spec.position.y - _oki_sea_y < 0.4:
					continue
				if _inside_blocker(spec.position, blockers) \
						or _in_veg_exclusion(spec.position, 0.5):
					continue
				_oki_clump(sampler, rng, spec, off, bool(zone["low"]), blockers)
	_oki_notches(sampler, seed_value, total, blockers)
	_mv_flush(container)
