extends SceneTree
## Genereaza SFX-urile placeholder (sinteza retro-arcade) in res://assets/audio/.
## Ruleaza cu:
##   godot --headless --path . --script res://tools/generate_sfx.gd
## WAV mono 22050Hz/16-bit. Adaptat din racing 2D: fara sunete de items,
## plus contact intre masini (bump) si aterizare dupa saritura (land).

const RATE: int = 22050

var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 20260718
	DirAccess.make_dir_recursive_absolute("res://assets/audio")
	_save("engine_loop", _engine_loop())
	_save("boost", _sweep_whoosh(0.45, 180.0, 850.0, 0.3))
	_save("drift_start", _drift_start())
	_save("drift_level", _drift_level())
	_save("backfire", _backfire())
	_save("wall_hit", _thud(0.13, 80.0, 45.0, 0.8))
	_save("bump", _thud(0.1, 110.0, 70.0, 0.55))
	_save("land", _land())
	_save("count_beep", _tone(0.1, 440.0, 10.0))
	_save("go_beep", _tone(0.3, 880.0, 6.0))
	_save("skid_loop", _skid_loop())
	# --- hazarde. Niciun hazard nu scotea sunet pana acum. ---
	# Huruit lung si jos, ca avertisment inainte sa cada bolovanul.
	_save("rock_warn", _thud(0.55, 60.0, 42.0, 0.5))
	# Impactul: mai lung si mai puternic decat wall_hit, cu cadere de frecventa
	# mai mare — o piatra de doua tone, nu tabla.
	_save("rock_impact", _thud(0.35, 130.0, 40.0, 0.95))
	_save("train_horn", _train_horn())
	# Clopotul de trecere la nivel: ascutit, ca sa taie prin motor.
	_save("crossing_bell", _tone(0.18, 1050.0, 14.0))
	# Vuietul trombei: bucla lunga, larga, fara nicio inaltime recognoscibila.
	_save("typhoon_roar", _typhoon_roar())
	# Valul care spala digul. ADAUGAT LA SFARSIT, si nu e o chestiune de ordine
	# estetica: `rng` e un singur sir semanat o data, deci orice sunet inserat mai
	# sus decaleaza zgomotul tuturor celor de dupa el si rescrie fisiere pe care
	# nu le-a atins nimeni.
	_save("wave_wash", _wave_wash())
	# Avalansa. TOT LA SFARSIT, din acelasi motiv ca valul: `rng` e un singur sir
	# semanat o data, deci orice sunet inserat mai sus rescrie fisiere pe care
	# nu le-a atins nimeni.
	#
	# Doua sunete, fiindca avalansa are doua momente distincte, spre deosebire de
	# tromba (care e acolo tot timpul, cu un singur vuiet):
	#   - huruitul de pe versant, IN BUCLA, care creste cat timp se apropie. E
	#     singurul avertisment pe care il primesti si pedeapsa e iesirea din
	#     cursa, deci trebuie sa fie audibil inainte sa se vada ceva.
	#   - impactul, o data, cand te inghite.
	_save("avalanche_rumble", _avalanche_rumble())
	# Mai jos si mai lung decat rock_impact: nu e o piatra care cade pe tabla, e
	# o masa care te acopera. Fara varf ascutit — energia e in coada, nu in atac.
	_save("avalanche_hit", _thud(0.85, 95.0, 24.0, 1.0))
	# Trosnetul ghetii (campul de placi, Baikal). TOT LA SFARSIT — `rng` e un
	# singur sir semanat o data, orice sunet inserat mai sus rescrie fisiere
	# neatinse. Un singur fisier pentru ambele momente: hazardul il canta la
	# pitch ~1.35 ca avertisment (placa se inclina) si la ~0.62 la rupere.
	_save("ice_crack", _ice_crack())
	# Stropul de apa (intrarea in vad / parau / mare, vezi Car._enter_water).
	# TOT LA SFARSIT, din acelasi motiv: `rng` e un singur sir semanat o data.
	_save("splash", _splash())
	# Daruma-otoshi (Kyoto, Track18 POI F). TOT LA SFARSIT, acelasi motiv: `rng`
	# e un singur sir. „TOC"-ul ciocanului de lemn si frecarea discului.
	_save("daruma_toc", _daruma_toc())
	_save("daruma_slide", _daruma_slide())
	# Shishimai (Kyoto, Track18 POI H). TOT LA SFARSIT, acelasi motiv: `rng` e un singur
	# sir. Muzica (flaut fue + taiko, bucla de exact un ciclu de 9 s: toba mare cade pe
	# atac) si clampanitul falcii de lemn.
	_save("shishimai_music", _shishimai_music())
	_save("shishimai_clack", _shishimai_clack())
	# Carul de festival Gion Matsuri (Kyoto, Track18 POI F). TOT LA SFARSIT, acelasi
	# motiv: `rng` e un singur sir. Doua bucle: muzica de telegraf (taiko + kane) si
	# scartaitul rotilor de lemn la traversare.
	_save("gion_bayashi", _gion_bayashi())
	_save("gion_wheels", _gion_wheels())
	# Tabla pe tabla la ciocnirea intre masini (#500). TOT LA SFARSIT: `rng` e
	# un singur sir, orice sunet inserat mai sus rescrie fisiere neatinse.
	_save("metal_hit", _metal_hit())
	# Ciripitul de la eliberarea franei de mana (iesirea din drift). Ultimul
	# consumator al lui `rng`: orice sunet inserat mai sus rescrie fisiere
	# neatinse.
	_save("drift_end", _drift_end())
	# Sunete de EVENIMENT (impact in straturi, hartaieli, aterizare, claxon, stingere,
	# hazarde, decor lovit). Au `rng_ev` PROPRIU: nu consuma din `rng`, deci cele 29
	# de fisiere de mai sus raman identice bit-pentru-bit. Vezi blocul de la sfarsit.
	_save_event_sounds()
	# Sunetul Angkorului (Track24). Generator PROPRIU (`rng_an`), apelat dupa toate
	# celelalte: nu consuma din `rng` / `rng_ev`, deci nicio alta intrare nu se rescrie.
	_save_angkor_sounds()
	# Sunetul San Francisco-ului (Track25). Generator PROPRIU (`rng_sf`), apelat ultimul:
	# nu consuma din celelalte siruri, deci niciun fisier de mai sus nu se rescrie.
	_save_sf_sounds()
	print("SFX generate in res://assets/audio/")
	quit()


## Cauciucul care se prinde iar la iesirea din drift: 80 ms, zgomot filtrat
## plus un ton care CADE (1400 -> 700 Hz) — inversul lui drift_start, care e
## doar zgomot in stingere. Atac de ~7 ms ca sa nu pocneasca, coada patratica.
func _drift_end() -> PackedFloat32Array:
	var n := int(RATE * 0.08)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		lp = lp * 0.5 + (rng.randf() * 2.0 - 1.0) * 0.5
		var freq := lerpf(1400.0, 700.0, t)
		phase += TAU * freq / float(RATE)
		var env := minf(t * 12.0, 1.0) * (1.0 - t) * (1.0 - t)
		out[i] = (lp * 0.35 + sin(phase) * 0.45) * env * 0.9
	return out

## Tabla pe tabla (#500): clinchet metalic, nu bufnitura. Patru moduri
## NEARMONICE (ca o placa de tabla, nu ca o coarda: 1 : 2,3 : 3,6 : 5,2), cele
## inalte stinse mai repede; peste ele un hartait de zgomot de ~40 ms (zgarietura
## la contact) si un pic de corp jos, ca sa nu sune a clopotel. ~0,35 s.
## Jocul il reda cu volum si pitch dupa impuls (Car._process_contacts).
func _metal_hit() -> PackedFloat32Array:
	var n := int(RATE * 0.35)
	var out := PackedFloat32Array()
	out.resize(n)
	var freqs := [520.0, 1196.0, 1872.0, 2704.0]
	var decays := [11.0, 16.0, 24.0, 34.0]
	var gains := [0.45, 0.35, 0.25, 0.18]
	var hp := 0.0
	var prev := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var ring := 0.0
		for k in freqs.size():
			ring += sin(TAU * float(freqs[k]) * t) * exp(-t * float(decays[k])) \
				* float(gains[k])
		# Zgarietura: zgomot trecut-sus (diferenta de esantioane), doar la atac.
		var nz := rng.randf() * 2.0 - 1.0
		hp = nz - prev
		prev = nz
		var scrape := hp * 0.5 * exp(-t * 55.0)
		var body := sin(TAU * 140.0 * t) * exp(-t * 30.0) * 0.35
		var attack := minf(float(i) / (RATE * 0.0015), 1.0)
		out[i] = clampf((ring + scrape + body) * attack, -1.0, 1.0)
	return _peak_norm(out, 0.9)

## „TOC" de lemn pe lemn: un bloc de lemn, nu o bubuitura. Trei moduri
## NEARMONICE (raport ~1 : 1,9 : 3,1), care se sting repede (mai repede cele
## inalte), peste un click de 2 ms si un corp jos de 150 Hz. Atac instantaneu,
## coada de ~0,15 s: „sec".
func _daruma_toc() -> PackedFloat32Array:
	const DUR := 0.3
	var n := int(RATE * DUR)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var m1 := sin(TAU * 410.0 * t) * exp(-t * 38.0)
		var m2 := sin(TAU * 780.0 * t) * exp(-t * 55.0) * 0.6
		var m3 := sin(TAU * 1270.0 * t) * exp(-t * 80.0) * 0.4
		var body := sin(TAU * lerpf(190.0, 120.0, minf(t / 0.05, 1.0)) * t) * exp(-t * 30.0) * 0.55
		lp = lp * 0.55 + (rng.randf() * 2.0 - 1.0) * 0.45
		var click := lp * exp(-t * 600.0) * 1.1
		out[i] = clampf((m1 + m2 + m3 + body + click) * 0.7, -1.0, 1.0)
	return out


## Clampanitul falcii de lemn a leului: doua lovituri iuti (KA-CHIK, 45 ms intre ele),
## moduri inalte si nearmonice care se sting repede -- mai uscat si mai ascutit decat
## „TOC"-ul daruma. Fara corp jos: lemn subtire pe lemn subtire.
func _shishimai_clack() -> PackedFloat32Array:
	const DUR := 0.22
	var n := int(RATE * DUR)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for hit in 2:
		var t0 := 0.0 if hit == 0 else 0.045
		var gain := 1.0 if hit == 0 else 0.7
		var i0 := int(t0 * float(RATE))
		for i in range(i0, n):
			var t := float(i - i0) / float(RATE)
			var m1 := sin(TAU * 920.0 * t) * exp(-t * 75.0)
			var m2 := sin(TAU * 1730.0 * t) * exp(-t * 110.0) * 0.6
			var m3 := sin(TAU * 2640.0 * t) * exp(-t * 150.0) * 0.4
			lp = lp * 0.4 + (rng.randf() * 2.0 - 1.0) * 0.6
			var click := lp * exp(-t * 900.0) * 0.9
			out[i] = clampf(out[i] + (m1 + m2 + m3 + click) * 0.55 * gain, -1.0, 1.0)
	return out


## Muzica leului, bucla de EXACT 9 s (= `cycle_seconds` din ShishimaiHazard, deci
## `play(cycle_time)` o pastreaza in faza cu atacul): taiko pe pulsul de 80 BPM, flaut
## fue pe o pentatonica, o rulada de toba si un tril tot mai strans in telegraf
## (5,4-6,8 s), tacere de un timp si DON-ul mare exact la 6,8 s (atacul).
func _shishimai_music() -> PackedFloat32Array:
	const DUR := 9.0
	var n := int(RATE * DUR)
	var out := PackedFloat32Array()
	out.resize(n)
	# taiko: pulsul (DON la inceput de masura, don la mijloc)
	for bar in 3:
		_add_taiko(out, float(bar) * 3.0, 1.0, 100.0, 52.0, 6.5)
		_add_taiko(out, float(bar) * 3.0 + 1.5, 0.55, 130.0, 70.0, 9.0)
	# rulada din telegraf: lovituri tot mai dese si mai tari
	var t := 5.45
	var gap := 0.26
	while t < 6.72:
		var u := (t - 5.45) / (6.72 - 5.45)
		_add_taiko(out, t, lerpf(0.35, 0.85, u), 150.0, 95.0, 14.0)
		t += gap
		gap = maxf(gap * 0.88, 0.075)
	# DON-ul mare al atacului
	_add_taiko(out, 6.8, 1.35, 88.0, 40.0, 3.6)
	# flaut fue: [start, durata, frecventa]
	var notes := [
		[0.05, 0.70, 880.0], [0.80, 0.30, 784.0], [1.15, 0.30, 659.0], [1.50, 0.95, 587.0],
		[2.65, 0.32, 587.0], [3.02, 0.32, 659.0], [3.40, 0.70, 784.0], [4.18, 0.70, 880.0],
		[4.95, 0.42, 988.0],
		[7.25, 0.50, 880.0], [7.80, 0.40, 784.0], [8.28, 0.65, 659.0],
	]
	for nt in notes:
		_add_fue(out, nt[0], nt[1], nt[2], 0.34)
	# trilul din telegraf: B5 <-> D6, tot mai iute, crescendo, taiat inainte de DON
	var tt := 5.45
	var step := 0.22
	var hi := false
	while tt < 6.72:
		var uu := (tt - 5.45) / (6.72 - 5.45)
		_add_fue(out, tt, minf(step * 1.05, 6.72 - tt), 1175.0 if hi else 988.0,
			lerpf(0.22, 0.42, uu))
		hi = not hi
		tt += step
		step = maxf(step * 0.9, 0.07)
	return out


## Adauga o lovitura de taiko in `out` la `start` secunde: corp cu cadere de
## frecventa + pocnitura de atac, `decay` = cat de repede se stinge.
func _add_taiko(out: PackedFloat32Array, start: float, gain: float, f0: float,
		f1: float, decay: float) -> void:
	var i0 := int(start * float(RATE))
	var len := int(RATE * minf(0.9, 6.0 / decay))
	var phase := 0.0
	var lp := 0.0
	for j in len:
		var i := i0 + j
		if i >= out.size():
			break
		var t := float(j) / float(RATE)
		phase += TAU * lerpf(f0, f1, minf(t / 0.08, 1.0)) / float(RATE)
		lp = lp * 0.7 + (rng.randf() * 2.0 - 1.0) * 0.3
		var v := sin(phase) * exp(-t * decay) * 0.8 + lp * exp(-t * 55.0) * 0.5
		out[i] = clampf(out[i] + v * gain * 0.8, -1.0, 1.0)


## Adauga o nota de flaut fue: sinus + armonica a 2-a, vibrato lent, atac suflat
## (zgomot filtrat scurt) si o inflorire a amplitudinii.
func _add_fue(out: PackedFloat32Array, start: float, dur: float, freq: float,
		gain: float) -> void:
	var i0 := int(start * float(RATE))
	var len := int(RATE * dur)
	var phase := 0.0
	var lp := 0.0
	for j in len:
		var i := i0 + j
		if i >= out.size():
			break
		var t := float(j) / float(RATE)
		var u := float(j) / float(maxi(len, 1))
		var vib := 1.0 + 0.012 * sin(TAU * 5.2 * t) * minf(t / 0.2, 1.0)
		phase += TAU * freq * vib / float(RATE)
		lp = lp * 0.8 + (rng.randf() * 2.0 - 1.0) * 0.2
		var env := minf(t / 0.05, 1.0) * minf((dur - t) / 0.06, 1.0)
		env *= 0.85 + 0.15 * sin(PI * u)
		var tone := sin(phase) + 0.35 * sin(2.0 * phase) + 0.12 * sin(3.0 * phase)
		var breath := lp * (0.35 * exp(-t * 14.0) + 0.06)
		out[i] = clampf(out[i] + (tone * 0.5 + breath) * env * gain, -1.0, 1.0)


## Discul de lemn care aluneca pe sosea: frecare, adica zgomot filtrat cu taietura
## care coboara pe masura ce discul incetineste, modulat in amplitudine de un
## „stick-slip" lent (~23 Hz) si cu o coborare de volum in 1,3 s. Fara inaltime.
func _daruma_slide() -> PackedFloat32Array:
	const DUR := 1.3
	var n := int(RATE * DUR)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var u := float(i) / float(n)
		var white := rng.randf() * 2.0 - 1.0
		var k := lerpf(0.55, 0.9, u)
		lp = lp * k + white * (1.0 - k)
		lp2 = lp2 * 0.8 + lp * 0.2
		var stick := 0.65 + 0.35 * sin(TAU * lerpf(30.0, 14.0, u) * float(i) / float(RATE))
		var env := minf(u / 0.03, 1.0) * pow(1.0 - u, 1.6)
		out[i] = clampf((lp + lp2 * 0.6) * stick * env * 1.6, -1.0, 1.0)
	return out


## Muzica de telegraf a carului (Gion bayashi, redusa la esential): 4 batai de 0,75 s,
## adica o bucla de 3 s. Kane (gong mic de bronz) „kon-chiki-chin" cu trei moduri
## nearmonice, peste taiko: „don" jos (cade de la 95 la 62 Hz) pe 1 si 3, „ka" de
## margine (zgomot filtrat scurt) pe 2 si pe sincopa. Cozile care depasesc bucla se
## aduna la inceput, ca sa nu pocneasca la intoarcere.
func _gion_bayashi() -> PackedFloat32Array:
	const DUR := 3.0
	const TAIL := 1.2
	var n := int(RATE * DUR)
	var total := n + int(RATE * TAIL)
	var buf := PackedFloat32Array()
	buf.resize(total)
	# kane: (moment, inaltime Hz, volum)
	var kane := [[0.0, 1480.0, 0.9], [0.375, 1960.0, 0.5], [0.75, 1480.0, 0.7],
		[1.5, 1960.0, 0.9], [1.875, 1480.0, 0.5], [2.25, 1960.0, 0.8]]
	for k in kane:
		var i0 := int(RATE * float(k[0]))
		var f: float = k[1]
		for j in int(RATE * 1.1):
			var t := float(j) / float(RATE)
			var m := sin(TAU * f * t) * exp(-t * 6.5)
			m += sin(TAU * f * 2.41 * t) * exp(-t * 9.0) * 0.55
			m += sin(TAU * f * 3.93 * t) * exp(-t * 14.0) * 0.3
			var click := (rng.randf() * 2.0 - 1.0) * exp(-t * 400.0) * 0.5
			buf[i0 + j] += (m + click) * float(k[2]) * 0.34
	# taiko „don" (pe 1 si 3) si „ka" (pe 2, 4 si sincopa)
	for t0 in [0.0, 1.5]:
		var i0 := int(RATE * t0)
		var phase := 0.0
		for j in int(RATE * 0.9):
			var t := float(j) / float(RATE)
			var freq := lerpf(95.0, 62.0, minf(t / 0.18, 1.0))
			phase += TAU * freq / float(RATE)
			var body := sin(phase) * exp(-t * 5.5)
			var skin := (rng.randf() * 2.0 - 1.0) * exp(-t * 60.0) * 0.35
			buf[i0 + j] += (body * 0.95 + skin) * 0.85
	var lp := 0.0
	for t0 in [0.75, 2.25, 2.625]:
		var i0 := int(RATE * t0)
		for j in int(RATE * 0.12):
			var t := float(j) / float(RATE)
			var white := rng.randf() * 2.0 - 1.0
			lp = lp * 0.45 + white * 0.55
			buf[i0 + j] += lp * exp(-t * 38.0) * 0.55 + sin(TAU * 240.0 * t) * exp(-t * 45.0) * 0.4
	var out := PackedFloat32Array()
	out.resize(n)
	for i in total:
		out[i % n] += buf[i]
	return _peak_norm(out, 0.8)


## Roti de lemn pe pamant batut: huruit jos cu pulsatia rotatiei (~3,3 Hz), peste el
## un scartait cu un glissando lent si vibrato, modulat in amplitudine neregulat.
## Fara inaltime clara. Capatul se topeste in inceput (bucla fara pocnet).
func _gion_wheels() -> PackedFloat32Array:
	const DUR := 2.4
	var n := int(RATE * DUR)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf() * 2.0 - 1.0
		lp = lp * 0.97 + white * 0.03
		lp2 = lp2 * 0.8 + white * 0.2
		var roll := 0.55 + 0.45 * sin(TAU * 3.3 * t)
		var rumble := lp * 11.0 * roll
		var freq := 210.0 + 70.0 * sin(TAU * 0.42 * t) + 6.0 * sin(TAU * 7.0 * t)
		phase += TAU * freq / float(RATE)
		# unda aproape dreptunghiulara: armonice impare, ca lemnul care scartaie
		var creak := sin(phase) + sin(phase * 3.0) * 0.45 + sin(phase * 5.0) * 0.2
		var gate := clampf(0.5 + 0.9 * sin(TAU * 0.83 * t + 1.3) * sin(TAU * 0.31 * t), 0.0, 1.0)
		raw[i] = rumble * 0.8 + creak * gate * 0.22 + lp2 * 0.05
	var fade := int(n * 0.15)
	var out := PackedFloat32Array()
	out.resize(n - fade)
	for i in out.size():
		out[i] = raw[i]
	for i in fade:
		var k := float(i) / float(fade)
		out[i] = raw[i] * k + raw[out.size() + i] * (1.0 - k)
	return _peak_norm(out, 0.5)


## Scaleaza la un varf dat: sinteza de mai sus aduna straturi si ar taia la +-1.
func _peak_norm(a: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in a:
		m = maxf(m, absf(v))
	var out := PackedFloat32Array()
	out.resize(a.size())
	for i in a.size():
		out[i] = a[i] * peak / m
	return out


## Trosnet de gheata: pocnetul (atac de zgomot de 8 ms) urmat de „coborarea"
## fisurii — un sweep rezonant 340->70 Hz care se stinge in ~0.35 s, cu un
## huruit jos dedesubt. Gheata reala pocneste intai ascutit (fisura sparge
## suprafata), apoi sunetul fuge in placa si se ingroasa — de-aia sweep-ul,
## nu un simplu thud.
## Plesnetul apei: un „plop" scurt si jos (masa care intra), peste care se
## sparge un sfarait de stropi — zgomot filtrat cu taietura care COBOARA in
## timp (stropii mari cad primii, pulberea fina ramane in aer). Fara nicio
## inaltime tonala: apa n-are nota, are doar atac si coada.
func _splash() -> PackedFloat32Array:
	const DUR := 0.55
	var n := int(RATE * DUR)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var body := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var white := rng.randf() * 2.0 - 1.0
		# Sfaraitul: filtrul se inchide pe masura ce trece timpul.
		var k := lerpf(0.35, 0.92, t)
		lp = lp * k + white * (1.0 - k)
		var hiss := lp * (1.0 - t) * (1.0 - t) * 1.6
		# Plopul: o cadere de frecventa 240 -> 70 Hz in primele 90 ms.
		var f := lerpf(240.0, 70.0, minf(t / 0.16, 1.0))
		phase += TAU * f / float(RATE)
		body = sin(phase) * maxf(1.0 - t / 0.18, 0.0) * 0.7
		# Atac instantaneu, coada de un sfert de secunda.
		var env := minf(float(i) / (RATE * 0.004), 1.0)
		out[i] = clampf((hiss + body) * env * 0.8, -1.0, 1.0)
	return out


func _ice_crack() -> PackedFloat32Array:
	var n := int(RATE * 0.42)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		# pocnetul: zgomot filtrat-sus, doar primele ~8 ms
		var snap := 0.0
		if t < 0.008:
			snap = (rng.randf() * 2.0 - 1.0) * (1.0 - t / 0.008) * 0.9
		# fisura: sinus cu frecventa in cadere si amortizare exponentiala
		var freq := lerpf(340.0, 70.0, minf(t / 0.3, 1.0))
		phase += freq / float(RATE)
		var body := sin(TAU * phase) * exp(-t * 9.0) * 0.7
		# huruitul placii: zgomot trecut prin low-pass grosier
		lp = lp * 0.93 + (rng.randf() * 2.0 - 1.0) * 0.07
		var rumble := lp * exp(-t * 6.0) * 0.5
		out[i] = clampf(snap + body + rumble, -1.0, 1.0)
	return out


## Saw 110Hz + octava cu tremolo; cicluri intregi in 0.5s -> loop fara click.
func _engine_loop() -> PackedFloat32Array:
	var n := int(RATE * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var saw := 2.0 * fposmod(t * 110.0, 1.0) - 1.0
		var saw2 := 2.0 * fposmod(t * 220.0, 1.0) - 1.0
		var tremolo := 0.85 + 0.15 * sin(TAU * 8.0 * t)
		out[i] = (saw * 0.5 + saw2 * 0.22) * tremolo * 0.5
	return out

func _drift_start() -> PackedFloat32Array:
	var n := int(RATE * 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		lp = lp * 0.7 + (rng.randf() * 2.0 - 1.0) * 0.3
		out[i] = lp * (1.0 - t) * 0.8
	return out

func _drift_level() -> PackedFloat32Array:
	var n := int(RATE * 0.09)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		out[i] = signf(sin(TAU * 700.0 * t)) * exp(-t * 18.0) * 0.35
	return out

func _backfire() -> PackedFloat32Array:
	var n := int(RATE * 0.32)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var freq := lerpf(95.0, 55.0, minf(t / 0.1, 1.0))
		phase += freq / float(RATE)
		var thump := sin(TAU * phase) * exp(-t * 14.0)
		var gate := 1.0 if sin(TAU * 28.0 * t) > 0.2 else 0.0
		var sputter := (rng.randf() * 2.0 - 1.0) * gate * exp(-t * 6.0) * 0.4
		out[i] = thump * 0.7 + sputter
	return out

## Bufnitura cu pitch descendent + click de zgomot la atac.
func _thud(dur: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var freq := lerpf(f0, f1, minf(t / dur, 1.0))
		phase += freq / float(RATE)
		var thud := sin(TAU * phase) * exp(-t * 22.0)
		var click := (rng.randf() * 2.0 - 1.0) * exp(-t * 90.0) * 0.5
		out[i] = (thud * 0.8 + click) * amp
	return out

## Cornul trenului: doua tonuri deodata, la o cvinta. Un singur ton suna a
## claxon de masina; intervalul e ce face sunetul sa citeasca drept "tren".
func _train_horn() -> PackedFloat32Array:
	var low := _tone(1.2, 165.0, 1.6)
	var high := _tone(1.2, 220.0, 1.6)
	var out := PackedFloat32Array()
	out.resize(low.size())
	for i in low.size():
		out[i] = clampf((low[i] * 0.6 + high[i] * 0.45), -1.0, 1.0)
	return out


## Aterizare: bufnitura joasa + praf (zgomot filtrat scurt).
func _land() -> PackedFloat32Array:
	var out := _thud(0.1, 70.0, 40.0, 0.7)
	var n := int(RATE * 0.15)
	var dust := PackedFloat32Array()
	dust.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		lp = lp * 0.8 + (rng.randf() * 2.0 - 1.0) * 0.2
		dust[i] = lp * (1.0 - t) * 0.4
	out.append_array(dust)
	return out

## Scrasnet de cauciuc in bucla: zgomot filtrat cu un "vaiet" tonal slab.
## Zgomotul nu are faza, deci bucla se inchide fara click.
func _skid_loop() -> PackedFloat32Array:
	var n := int(RATE * 0.4)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		lp = lp * 0.6 + (rng.randf() * 2.0 - 1.0) * 0.4
		var whine := sin(TAU * 900.0 * t) * 0.12 # 900*0.4=360 cicluri intregi
		out[i] = (lp * 0.5 + whine) * 0.55
	return out

## Vuietul mini-typhoon-ului: bucla de 2 s care nu are inaltime.
##
## Doua straturi peste zgomot alb, si niciunul dintre ele nu e o nota:
##   - un filtru trece-jos foarte lent (`lp`) da huruitul de fond;
##   - unul mai putin lent (`hp` scazut din zgomotul brut) da suieratul.
## Amestecul lor pulseaza cu 0.7 Hz, ca sa nu para o statica de radio.
##
## FARA SINUSOIDA, si asta e important. Toate celelalte bucle din fisier au un
## ton in ele (motorul are saw-ul, scrasnetul are 900 Hz). O tromba cu ton
## citeste ca sirena sau ca turbina de avion — adica exact ca un obiect
## FABRICAT, iar asta e singurul hazard de pe pista care trebuie sa fie natural.
##
## Capetele se suprapun in fondu (ultimele 15%), altfel bucla pocneste la
## reluare: zgomotul e aleator, deci ultima esantion si prima nu au nicio sansa
## sa se potriveasca. La celelalte bucle problema se rezolva alegand frecvente cu
## cicluri intregi in durata — aici n-ai ce numara, deci se rezolva la montaj.
func _typhoon_roar() -> PackedFloat32Array:
	const DUR := 2.0
	var n := int(RATE * DUR)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var lp := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf() * 2.0 - 1.0
		lp = lp * 0.985 + white * 0.015      # huruit
		mid = mid * 0.86 + white * 0.14      # suierat
		var swell := 0.75 + 0.25 * sin(TAU * 0.7 * t)
		raw[i] = (lp * 7.0 + (mid - lp) * 0.45) * swell * 0.5
	# Fondu-incrucisat peste cusatura.
	var fade := int(n * 0.15)
	var out := PackedFloat32Array()
	out.resize(n - fade)
	for i in out.size():
		out[i] = raw[i]
	for k in fade:
		var w := float(k) / float(fade)
		out[k] = raw[k] * w + raw[out.size() + k] * (1.0 - w)
	return out

func _tone(dur: float, freq: float, decay: float) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var attack := minf(t / 0.005, 1.0)
		out[i] = signf(sin(TAU * freq * t)) * exp(-t * decay) * attack * 0.35
	return out

func _sweep_whoosh(dur: float, f0: float, f1: float, noise_amt: float) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var frac := t / dur
		phase += lerpf(f0, f1, frac) / float(RATE) # faza acumulata, fara click
		lp = lp * 0.75 + (rng.randf() * 2.0 - 1.0) * 0.25
		out[i] = (sin(TAU * phase) * 0.5 + lp * noise_amt) * sin(PI * frac)
	return out

## Vuietul valului: bucla de 2.4 s, zgomot filtrat cu doua benzi.
##
## Diferenta fata de vuietul trombei nu e de intensitate, e de SPECTRU. Tromba e
## huruit (aproape tot sub 100 Hz, cu un suierat subtire deasupra); apa e
## SISAIT — energia sta sus, in banda in care se aude spuma. De aici cele doua
## filtre: un trece-jos foarte lent pentru corpul valului si un trece-banda mult
## mai deschis pentru spuma, amestecat invers fata de tromba.
##
## Pulsul lent (0.45 Hz) e ce face bucla sa nu citeasca a static de radio: apa
## vine si se retrage. Capetele se suprapun in fondu-incrucisat, ca la tromba —
## zgomotul e aleator, deci ultimul esantion si primul n-au nicio sansa sa se
## potriveasca.
func _wave_wash() -> PackedFloat32Array:
	const DUR := 2.4
	var n := int(RATE * DUR)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var lp := 0.0
	var hiss := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf() * 2.0 - 1.0
		lp = lp * 0.975 + white * 0.025       # corpul de apa
		hiss = hiss * 0.55 + white * 0.45     # spuma
		var swell := 0.55 + 0.45 * sin(TAU * 0.45 * t)
		raw[i] = (lp * 3.2 + hiss * 0.55) * swell * 0.55
	var fade := int(n * 0.15)
	var out := PackedFloat32Array()
	out.resize(n - fade)
	for i in out.size():
		out[i] = raw[i]
	for i in fade:
		var k := float(i) / float(fade)
		out[i] = raw[i] * k + raw[out.size() + i] * (1.0 - k)
	return out


## Huruitul avalansei: bucla lunga, foarte joasa, fara nicio inaltime.
##
## Diferenta fata de `_typhoon_roar`, care ar fi fost usor de reciclat: tromba
## are suierat (banda medie, `mid`), fiindca e aer. Zapada si roca nu suiera —
## e masa care se rostogoleste, deci energia sta jos si ce se aude peste huruit
## sunt POCNETE, nu sibilante. De aici filtrul mai lent (0.992, adica taie mai
## sus decat cei 0.985 ai trombei) si stratul de impacturi rare.
func _avalanche_rumble() -> PackedFloat32Array:
	const DUR := 2.4
	var n := int(RATE * DUR)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var lp := 0.0
	var crack := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf() * 2.0 - 1.0
		lp = lp * 0.992 + white * 0.008        # corpul de masa
		# Pocnetele: zgomot lasat sa treaca doar cand depaseste un prag, apoi
		# lasat sa se stinga. Rare si neregulate, ca bolovanii care se ciocnesc.
		var hit: float = white if absf(white) > 0.985 else 0.0
		crack = crack * 0.90 + hit * 0.10
		var swell := 0.7 + 0.3 * sin(TAU * 0.35 * t)
		raw[i] = (lp * 9.0 + crack * 2.2) * swell * 0.5
	var fade := int(n * 0.15)
	var out := PackedFloat32Array()
	out.resize(n - fade)
	for i in out.size():
		out[i] = raw[i]
	for i in fade:
		var k := float(i) / float(fade)
		out[i] = raw[i] * k + raw[out.size() + i] * (1.0 - k)
	return out


## Sunetele inlocuite cu inregistrari generate (ElevenLabs) NU se mai suprascriu: catalogul
## spune cine e sursa fiecarui fisier, iar generatorul scrie doar ce mai e al lui.
var _own: Dictionary = {}
var _foreign_read := false


func _is_foreign(name: String) -> bool:
	if not _foreign_read:
		_foreign_read = true
		var parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string("res://tools/audio/catalog.json"))
		if parsed is Dictionary:
			for s: Dictionary in (parsed as Dictionary).get("sunete", []):
				if String(s.get("sursa", "")).begins_with("tools/generate_sfx"):
					_own[String(s["fisier"])] = true
	# Fara rand in catalog = scos din joc (motoarele vechi): nu se reinvie.
	return not _own.has(name + ".wav")


func _save(name: String, data: PackedFloat32Array) -> void:
	if _is_foreign(name):
		print("  sarit: %s.wav nu mai e al generatorului (vezi tools/audio/catalog.json)" % name)
		return
	var path := "res://assets/audio/%s.wav" % name
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Nu pot scrie " + path)
		return
	var data_size := data.size() * 2
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + data_size)
	f.store_buffer("WAVE".to_ascii_buffer())
	f.store_buffer("fmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(1)
	f.store_16(1)
	f.store_32(RATE)
	f.store_32(RATE * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data_size)
	for s in data:
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		if v < 0:
			v += 65536
		f.store_16(v)
	print("  %s (%d samples)" % [path, data.size()])


# ======================================================================
# SUNETE DE EVENIMENT (impact-layers, scrape/rub, land, claxon, stingere,
# hazarde, decor). Bloc separat, cu generator de zgomot PROPRIU: adaugarea lor
# nu atinge sirul `rng` al sunetelor vechi.
# ======================================================================

var rng_ev := RandomNumberGenerator.new()


func _save_event_sounds() -> void:
	rng_ev.seed = 20261022
	# Trei straturi de impact (usor / mediu / puternic), cate doua variante.
	_save("impact_tap_a", _impact_tap(0))
	_save("impact_tap_b", _impact_tap(1))
	_save("impact_crunch_a", _impact_crunch(0))
	_save("impact_crunch_b", _impact_crunch(1))
	_save("impact_crash_a", _impact_crash(0))
	_save("impact_crash_b", _impact_crash(1))
	# Hartaielile: in bucla, volumul si pitch-ul vin din joc.
	_save("scrape_loop", _scrape_loop())
	_save("rub_loop", _rub_loop())
	_save("land_heavy", _land_heavy())
	_save("toy_horn", _toy_horn())
	_save("stinger_up", _stinger(true))
	_save("stinger_down", _stinger(false))
	_save("hazard_barrier_hit", _hazard_barrier_hit())
	_save("hazard_bus_hit", _hazard_bus_hit())
	_save("prop_knock_a", _prop_knock(0))
	_save("prop_knock_b", _prop_knock(1))


func _ev_noise() -> float:
	return rng_ev.randf() * 2.0 - 1.0


## Atingere de plastic: un „tac" scurt si sec. Trei moduri inalte care se sting
## repede, un click de zgomot trece-sus si un corp mic de ~200 Hz. Variantele
## difera prin frecvente, ca doua atingeri la rand sa nu sune identic.
func _impact_tap(variant: int) -> PackedFloat32Array:
	var n := int(RATE * 0.1)
	var out := PackedFloat32Array()
	out.resize(n)
	var f1: float = [880.0, 1010.0][variant]
	var f2: float = [1900.0, 2150.0][variant]
	var f3: float = [3100.0, 3420.0][variant]
	var prev := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var nz := _ev_noise()
		var hp := nz - prev
		prev = nz
		var modes := sin(TAU * f1 * t) * exp(-t * 55.0) * 0.5 \
			+ sin(TAU * f2 * t) * exp(-t * 85.0) * 0.35 \
			+ sin(TAU * f3 * t) * exp(-t * 120.0) * 0.2
		var click := hp * exp(-t * 450.0) * 0.7
		var body := sin(TAU * 210.0 * t) * exp(-t * 60.0) * 0.4
		var attack := minf(float(i) / (RATE * 0.0008), 1.0)
		out[i] = (modes + click + body) * attack
	return _peak_norm(out, 0.85)


## Crancanit de plastic care cedeaza: zgomot cu taietura care COBOARA (incepe
## ascutit, se intuneca), cu pocnituri rare peste el (bucatile care sar) si un
## corp jos. ~0,26 s. Mai mult zgomot decat ton: nu are inaltime.
func _impact_crunch(variant: int) -> PackedFloat32Array:
	var n := int(RATE * 0.26)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var crk := 0.0
	var p_crack: float = [0.012, 0.018][variant]
	var body_f: float = [125.0, 150.0][variant]
	for i in n:
		var t := float(i) / float(RATE)
		var k := float(i) / float(n)
		lp += lerpf(0.75, 0.12, minf(k * 1.6, 1.0)) * (_ev_noise() - lp)
		if rng_ev.randf() < p_crack * (1.0 - k):
			crk = _ev_noise()
		crk *= 0.82
		var env := exp(-t * 11.0)
		var body := sin(TAU * lerpf(body_f, body_f * 0.55, minf(t / 0.12, 1.0)) * t) \
			* exp(-t * 26.0) * 0.55
		var attack := minf(float(i) / (RATE * 0.001), 1.0)
		out[i] = (lp * 0.9 * env + crk * 0.7 * env + body) * attack
	return _peak_norm(out, 0.9)


## Izbitura mare: bubuitura joasa (78 -> 38 Hz), un val de zgomot care se
## intuneca si se rupe in pocnituri (jucaria care se sparge), si un inel slab de
## tabla/plastic dur. Coada de ~0,5 s: energia e in atac, nu in coada.
func _impact_crash(variant: int) -> PackedFloat32Array:
	var n := int(RATE * 0.55)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var crk := 0.0
	var phase := 0.0
	var f0: float = [78.0, 92.0][variant]
	var ring_a: float = [430.0, 510.0][variant]
	var ring_b: float = [1130.0, 1290.0][variant]
	for i in n:
		var t := float(i) / float(RATE)
		var k := float(i) / float(n)
		phase += lerpf(f0, f0 * 0.48, minf(t / 0.3, 1.0)) / float(RATE)
		var thump := sin(TAU * phase) * exp(-t * 8.0) * 0.95
		lp += lerpf(0.55, 0.08, minf(k * 1.3, 1.0)) * (_ev_noise() - lp)
		if rng_ev.randf() < 0.03 * (1.0 - k):
			crk = _ev_noise()
		crk *= 0.8
		var debris := (lp * 0.8 + crk * 0.55) * exp(-t * 5.5)
		var ring := (sin(TAU * ring_a * t) * 0.6 + sin(TAU * ring_b * t) * 0.4) \
			* exp(-t * 14.0) * 0.18
		var attack := minf(float(i) / (RATE * 0.001), 1.0)
		out[i] = (thump + debris + ring) * attack
	return _peak_norm(out, 0.92)


## Roade un perete: zgomot trecut printr-un filtru trece-banda (~0,8-2,5 kHz) cu o
## modulatie ASPRA si neregulata (maruntisul de zgarieturi), plus o rezonanta de
## tabla subtire. IN BUCLA: fara ton stabil in afara rezonantei, deci se inchide
## prin suprapunere (primii 25% in fondu cu un capat in plus), ca typhoon_roar.
## Jocul ii da pitch (viteza de razuire) si volum.
func _scrape_loop() -> PackedFloat32Array:
	var n := int(RATE * 0.8)
	var fade := int(n * 0.25)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp1 := 0.0
	var lp2 := 0.0
	var rasp := 0.0
	var rasp_v := 0.0
	for i in n + fade:
		var t := float(i) / float(RATE)
		var nz := _ev_noise()
		lp1 += 0.38 * (nz - lp1)
		lp2 += 0.07 * (lp1 - lp2)
		var band := lp1 - lp2 # trece-banda grosolan
		# Asprimea: o tinta care se schimba la ~25 Hz, netezita.
		if i % 880 == 0:
			rasp_v = 0.55 + rng_ev.randf() * 0.7
		rasp += 0.02 * (rasp_v - rasp)
		var ring := sin(TAU * 2350.0 * t) * 0.07 + sin(TAU * 1480.0 * t) * 0.05
		raw[i] = band * 1.3 * rasp + ring * rasp
	return _peak_norm(_loop_crossfade(raw, n, fade), 0.8)


## Frecare plastic pe plastic intre doua caroserii: mai joasa si mai moale decat
## scrasnetul de perete. Zgomot trece-jos (~900 Hz) cu „sacadari" (stick-slip)
## ritmice la ~38 Hz — ce da senzatia de doua suprafete care se prind si scapa.
## IN BUCLA, aceeasi suprapunere de capete.
func _rub_loop() -> PackedFloat32Array:
	var n := int(RATE * 0.8)
	var fade := int(n * 0.25)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	var lp_b := 0.0
	for i in n + fade:
		var t := float(i) / float(RATE)
		var nz := _ev_noise()
		lp += 0.14 * (nz - lp)
		lp_b += 0.45 * (nz - lp_b)
		var slip := 0.55 + 0.45 * sin(TAU * 38.0 * t + sin(TAU * 3.1 * t) * 2.0)
		raw[i] = (lp * 2.2 + (lp_b - lp) * 0.5) * slip
	return _peak_norm(_loop_crossfade(raw, n, fade), 0.8)


## Capetele unei bucle de zgomot: `raw` are n + fade esantioane; primele `fade`
## se amesteca cu cele in plus de la coada, ca ultima esantion sa curga in prima
## fara click.
func _loop_crossfade(raw: PackedFloat32Array, n: int, fade: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = raw[i]
	for i in fade:
		var k := float(i) / float(fade)
		out[i] = raw[i] * k + raw[n + i] * (1.0 - k)
	return out


## Aterizare grea (peste ~10 m/s cadere): bubuitura de 62 -> 28 Hz si un
## zdranganit de suspensie (zgomot trece-banda, doua sacadari) deasupra. Se
## adauga PESTE land.wav, nu il inlocuieste.
func _land_heavy() -> PackedFloat32Array:
	var n := int(RATE * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		phase += lerpf(62.0, 28.0, minf(t / 0.35, 1.0)) / float(RATE)
		var boom := sin(TAU * phase) * exp(-t * 7.0)
		var nz := _ev_noise()
		lp += 0.4 * (nz - lp)
		lp2 += 0.08 * (lp - lp2)
		var rattle := (lp - lp2) * (exp(-t * 14.0) + 0.6 * exp(-(t - 0.09) * (t - 0.09) * 9000.0))
		var attack := minf(float(i) / (RATE * 0.002), 1.0)
		out[i] = (boom * 0.9 + rattle * 0.8) * attack
	return _peak_norm(out, 0.9)


## Claxon de jucarie: „pa-PIP" din doua note de unda patrata filtrata (apasi o
## para de cauciuc), a doua cu un sfert de ton mai sus. Fara vibrato. ~0,3 s.
func _toy_horn() -> PackedFloat32Array:
	var n := int(RATE * 0.32)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase_a := 0.0
	var phase_b := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var second := t >= 0.13
		var f := 520.0 if not second else 655.0
		var tt := t if not second else t - 0.13
		var len_s := 0.12 if not second else 0.19
		phase_a += f / float(RATE)
		phase_b += f * 1.5 / float(RATE) # cvinta: claxonul are doua gatuiri
		var sq := (1.0 if fmod(phase_a, 1.0) < 0.5 else -1.0) * 0.6 \
			+ (1.0 if fmod(phase_b, 1.0) < 0.5 else -1.0) * 0.3
		lp += 0.28 * (sq - lp)
		var env := minf(tt / 0.006, 1.0) * clampf((len_s - tt) / 0.02, 0.0, 1.0)
		out[i] = lp * env
	return _peak_norm(out, 0.45)


## Stinger de pozitie: ascendent = trei note de arpegiu scurte (urcare), descendent
## = doua note cazute cu o alunecare de pitch (coborare). Unda triunghi cu un pic
## de armonica a treia, ca sa taie prin motor fara sa sune a beep de countdown.
## ~0,3-0,4 s fiecare.
func _stinger(up: bool) -> PackedFloat32Array:
	var notes: Array = [659.0, 831.0, 988.0] if up else [622.0, 466.0]
	var step := 0.085 if up else 0.12
	var dur := (step * float(notes.size())) + (0.12 if up else 0.14)
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var idx := mini(int(t / step), notes.size() - 1)
		var tt := t - float(idx) * step
		var f: float = notes[idx]
		var last := idx == notes.size() - 1
		if not up and last:
			f *= lerpf(1.0, 0.94, minf(tt / 0.14, 1.0)) # alunecarea finala
		phase += f / float(RATE)
		var tri := absf(fmod(phase, 1.0) * 4.0 - 2.0) - 1.0
		var h3 := sin(TAU * phase * 3.0) * 0.18
		var env := minf(tt / 0.004, 1.0) * exp(-tt * (7.0 if last else 14.0))
		out[i] = (tri * 0.8 + h3) * env * clampf((dur - t) / 0.03, 0.0, 1.0)
	return _peak_norm(out, 0.6)


## Bariera glisanta lovita: „BONC" de plastic gol/lemn — trei moduri nearmonice
## joase (330 / 610 / 980 Hz) si un corp de 140 Hz, cu un clinchet scurt la
## atac. Mai plin si mai lent decat un tap, mai putin metalic decat tabla.
func _hazard_barrier_hit() -> PackedFloat32Array:
	var n := int(RATE * 0.36)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var nz := _ev_noise()
		var hp := nz - prev
		prev = nz
		var modes := sin(TAU * 330.0 * t) * exp(-t * 16.0) * 0.55 \
			+ sin(TAU * 610.0 * t) * exp(-t * 24.0) * 0.4 \
			+ sin(TAU * 980.0 * t) * exp(-t * 36.0) * 0.25
		var body := sin(TAU * lerpf(160.0, 110.0, minf(t / 0.08, 1.0)) * t) \
			* exp(-t * 28.0) * 0.6
		var click := hp * exp(-t * 300.0) * 0.5
		var attack := minf(float(i) / (RATE * 0.001), 1.0)
		out[i] = (modes + body + click) * attack
	return _peak_norm(out, 0.9)


## Autobuzul te loveste: masa mare — o bubuitura de 95 -> 45 Hz, tabla larga care
## suna jos (inel de 175 / 340 Hz) si un scartait scurt de suspensie la coada.
## Mai lung si mai grav decat bariera: se simte greutatea.
func _hazard_bus_hit() -> PackedFloat32Array:
	var n := int(RATE * 0.55)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		phase += lerpf(95.0, 45.0, minf(t / 0.3, 1.0)) / float(RATE)
		var thump := sin(TAU * phase) * exp(-t * 9.0)
		var panel := (sin(TAU * 175.0 * t) * 0.6 + sin(TAU * 340.0 * t) * 0.4) \
			* exp(-t * 12.0) * 0.5
		lp += 0.3 * (_ev_noise() - lp)
		var squeak_gate := clampf((t - 0.12) * 20.0, 0.0, 1.0) * exp(-maxf(t - 0.12, 0.0) * 8.0)
		var squeak := sin(TAU * (1250.0 + 140.0 * sin(TAU * 7.0 * t)) * t) * squeak_gate * 0.06
		var scuff := lp * exp(-t * 18.0) * 0.5
		var attack := minf(float(i) / (RATE * 0.0015), 1.0)
		out[i] = (thump + panel + scuff + squeak) * attack
	return _peak_norm(out, 0.92)


## Decor usor lovit (con, cutie, panou): doua „tac"-uri de lemn/plastic la 30 ms
## unul de altul (se loveste de el insusi), mai scurt si mai sec decat tap-ul
## de impact. Variantele: lemn mai gol (a) si plastic mai ascutit (b).
func _prop_knock(variant: int) -> PackedFloat32Array:
	var n := int(RATE * 0.16)
	var out := PackedFloat32Array()
	out.resize(n)
	var f: float = [520.0, 740.0][variant]
	var prev := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var nz := _ev_noise()
		var hp := nz - prev
		prev = nz
		var v := 0.0
		for hit in 2:
			var tt := t - float(hit) * 0.03
			if tt < 0.0:
				continue
			var g := 1.0 if hit == 0 else 0.55
			v += g * (sin(TAU * f * tt) * exp(-tt * 55.0) * 0.6
				+ sin(TAU * f * 2.1 * tt) * exp(-tt * 80.0) * 0.3
				+ hp * exp(-tt * 500.0) * 0.5)
		out[i] = v
	return _peak_norm(out, 0.8)


# ======================================================================
# SUNETUL ANGKORULUI (Track24): tunet, trambita elefantului, scartaitul
# radacinilor, jungla de fundal. Generator de zgomot PROPRIU, ca sa nu atinga
# sirurile `rng` / `rng_ev` ale sunetelor vechi.
# ======================================================================

var rng_an := RandomNumberGenerator.new()


func _save_angkor_sounds() -> void:
	rng_an.seed = 20261109
	_save("thunder_roll", _thunder_roll())
	_save("thunder_crack", _thunder_crack())
	_save("elephant_trumpet", _elephant_trumpet())
	_save("root_creak", _root_creak())
	_save("jungle_bed", _jungle_bed())
	_save("rain_leaves", _rain_leaves())
	# Gongul de templu (GongHazard). ULTIMUL consumator al lui `rng_an`: inserat mai sus ar
	# fi rescris fisierele de dupa el.
	_save("gong_hit", _gong_hit())


func _an_noise() -> float:
	return rng_an.randf() * 2.0 - 1.0


## Huruitul tunetului, 3 s: zgomot maro (trece-jos), cu taietura care COBOARA
## (900 -> 160 Hz) si o infasuratoare de cateva „valuri" care se rostogolesc si
## se sting, plus un bas de ~48 Hz. Telefonul nu reda basul, deci miezul e in
## jur de 150-600 Hz, unde se aude.
func _thunder_roll() -> PackedFloat32Array:
	var n := int(RATE * 3.0)
	var out := PackedFloat32Array()
	out.resize(n)
	var bumps: Array = []
	for k in 5:
		bumps.append([0.25 + float(k) * 0.42 + rng_an.randf() * 0.25,
			0.5 + rng_an.randf() * 0.5, 2.4 + rng_an.randf() * 2.0])
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var cutoff := lerpf(900.0, 160.0, minf(t / 2.6, 1.0))
		var a := 1.0 - exp(-TAU * cutoff / float(RATE))
		lp1 += a * (_an_noise() - lp1)
		lp2 += a * (lp1 - lp2)
		var env := 0.0
		for b in bumps:
			var tb: float = t - float(b[0])
			if tb > 0.0:
				env += float(b[1]) * (1.0 - exp(-tb * 18.0)) * exp(-tb * float(b[2]))
		var sub := sin(TAU * 48.0 * t) * 0.25 * exp(-t * 1.1)
		var fade_out := clampf((3.0 - t) / 0.5, 0.0, 1.0)
		out[i] = (lp2 * 5.0 + sub) * env * fade_out
	return _peak_norm(out, 0.85)


## Trasnetul apropiat, 1.7 s: pocnet ascutit (zgomot trece-sus, ~8 ms atac) peste
## cateva trosnituri, apoi un huruit mai scurt decat `thunder_roll`.
func _thunder_crack() -> PackedFloat32Array:
	var n := int(RATE * 1.7)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var crackle := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var nz := _an_noise()
		var hp := nz - prev
		prev = nz
		var snap := hp * exp(-t * 28.0) * minf(t / 0.008, 1.0)
		if i % 260 == 0:
			crackle = rng_an.randf() * exp(-t * 3.5)
		var crack := _an_noise() * crackle * exp(-t * 6.0) * 0.5
		var cutoff := lerpf(700.0, 140.0, minf(t / 1.5, 1.0))
		var a := 1.0 - exp(-TAU * cutoff / float(RATE))
		lp1 += a * (nz - lp1)
		lp2 += a * (lp1 - lp2)
		var rumble := lp2 * 5.0 * (1.0 - exp(-t * 40.0)) * exp(-t * 2.2) \
			* (0.75 + 0.25 * sin(TAU * 3.1 * t))
		out[i] = snap * 1.2 + crack + rumble * 0.9
	return _peak_norm(out, 0.9)


## Trambita elefantului, 1.2 s: o nota bogata in armonice al carei pitch urca
## repede (360 -> 640 Hz), se tine cu vibrato si coboara, peste zgomot de suflu
## si un mormait amplitudine-modulat la 26 Hz la inceput si la sfarsit.
func _elephant_trumpet() -> PackedFloat32Array:
	var dur := 1.2
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var f: float
		if t < 0.18:
			f = lerpf(360.0, 640.0, t / 0.18)
		else:
			f = lerpf(640.0, 470.0, (t - 0.18) / (dur - 0.18))
		f *= 1.0 + 0.018 * sin(TAU * 7.0 * t) * clampf((t - 0.15) * 4.0, 0.0, 1.0)
		phase += f / float(RATE)
		var v := 0.0
		for h in range(1, 9):
			if f * float(h) < 9000.0:
				v += sin(TAU * phase * float(h) + float(h) * 0.7) / pow(float(h), 1.15)
		lp += 0.5 * (_an_noise() - lp)
		var growl := 0.5 + 0.5 * sin(TAU * 26.0 * t)
		var ends := clampf(1.0 - minf(t, dur - t) / 0.25, 0.0, 1.0)
		var env := minf(t / 0.03, 1.0) * clampf((dur - t) / 0.3, 0.0, 1.0)
		var body := v * (1.0 - 0.45 * ends * growl)
		out[i] = (body * 0.5 + lp * 0.28) * env
	return _peak_norm(out, 0.85)


## Scartaitul radacinii / pietrei, 1.1 s: frecare cu „priza si alunecare" (un tren
## de impulsuri a carui rata pluteste intre 22 si 55 Hz, cu tremur), trecut printr-o
## rezonanta de lemn (~320 Hz), cu un chiauit subtire deasupra. Urca usor si se
## stinge: o sarcina care cedeaza, nu o usa.
func _root_creak() -> PackedFloat32Array:
	var dur := 1.1
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var squeak_ph := 0.0
	var w := TAU * 320.0 / float(RATE)
	var r := 0.985
	for i in n:
		var t := float(i) / float(RATE)
		var rate := lerpf(22.0, 55.0, t / dur) * (1.0 + 0.35 * sin(TAU * 2.3 * t)) \
			* (0.9 + 0.2 * rng_an.randf())
		ph += rate / float(RATE)
		var saw := fposmod(ph, 1.0)
		var pulse := pow(1.0 - saw, 4.0) * 2.0 - 0.4
		var x := pulse + _an_noise() * 0.18
		var y := x + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		squeak_ph += (1150.0 + 260.0 * t / dur + 40.0 * sin(TAU * 9.0 * t)) / float(RATE)
		var squeak := sin(TAU * squeak_ph) * 0.12 * clampf(sin(PI * t / dur), 0.0, 1.0)
		var env := minf(t / 0.08, 1.0) * clampf((dur - t) / 0.35, 0.0, 1.0)
		out[i] = (y * 0.045 + squeak) * env
	return _peak_norm(out, 0.8)


## Jungla de fundal, 8 s IN BUCLA, discreta: trei voci de greieri/cicade
## (purtatoare 3.6 / 4.4 / 5.2 kHz, modulate la 38-52 Hz, cu umflari lente cu un
## numar INTREG de cicluri in 8 s, deci bucla se inchide fara click), cateva
## ciripituri de pasari (zvacniri 2.2 -> 3.4 kHz) si un „hu" indepartat, jos.
## Varful la 0.5: stratul nu trebuie sa acopere motorul.
func _jungle_bed() -> PackedFloat32Array:
	var dur := 8.0
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var carriers := [3600.0, 4400.0, 5200.0]
	var mods := [38.0, 45.0, 52.0]
	var swells := [3.0, 5.0, 4.0]
	for i in n:
		var t := float(i) / float(RATE)
		var v := 0.0
		for k in 3:
			var swell := 0.5 + 0.5 * sin(TAU * float(swells[k]) * t / dur + float(k) * 2.1)
			swell = swell * swell
			var chirp := maxf(sin(TAU * float(mods[k]) * t), 0.0)
			v += sin(TAU * float(carriers[k]) * t) * chirp * swell * 0.33
		out[i] = v
	# pasari: [moment, f0, f1, durata silaba, cate silabe]
	var birds := [[0.9, 2200.0, 3400.0, 0.11, 3], [2.7, 2800.0, 2300.0, 0.16, 2],
		[4.6, 2400.0, 3600.0, 0.09, 4], [6.2, 3000.0, 2500.0, 0.13, 2]]
	for b in birds:
		for s in int(b[4]):
			var t0: float = float(b[0]) + float(s) * (float(b[3]) + 0.07)
			var m0 := int(t0 * RATE)
			var ml := int(float(b[3]) * RATE)
			for j in ml:
				if m0 + j >= n:
					break
				var u := float(j) / float(ml)
				var f: float = lerpf(float(b[1]), float(b[2]), u)
				out[m0 + j] += sin(TAU * f * (float(j) / float(RATE))) * sin(PI * u) * 0.5
	var h0 := int(3.6 * RATE)
	var hl := int(0.5 * RATE)
	for j in hl:
		var u := float(j) / float(hl)
		var tt := float(j) / float(RATE)
		out[h0 + j] += sin(TAU * (420.0 - 60.0 * u) * tt) * sin(PI * u) * 0.35
	return _peak_norm(out, 0.5)


## Ploaie pe frunze, 4 s IN BUCLA: zgomot trece-banda (picurul mare de pe frunza)
## cu picaturi ascutite aruncate la intamplare. Se inchide prin suprapunerea
## capetelor, ca celelalte bucle de zgomot.
func _rain_leaves() -> PackedFloat32Array:
	var n := int(RATE * 4.0)
	var fade := int(n * 0.2)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp1 := 0.0
	var lp2 := 0.0
	var drop := 0.0
	for i in n + fade:
		var nz := _an_noise()
		lp1 += 0.55 * (nz - lp1)
		lp2 += 0.06 * (nz - lp2)
		var band := lp1 - lp2
		if rng_an.randf() < 0.004:
			drop = 0.5 + rng_an.randf() * 0.7
		drop *= 0.985
		raw[i] = band * 0.8 + _an_noise() * drop * 0.5
	return _peak_norm(_loop_crossfade(raw, n, fade), 0.6)


## Gongul de bronz al templului (GongHazard), 3 s: zece partiale NEARMONICE (rapoartele unei
## placi circulare de bronz batute in mijloc, nu ale unei coarde), fiecare dublat cu un
## frate dezacordat cu 0,4-1,6 Hz — batai lente, „respiratia" bronzului. Fundamentala la
## 98 Hz tine cel mai mult (-35 dB la 3 s, unde fisierul se inchide), partialele de sus se
## sting in zecimi de secunda. Atacul: 4 ms, cu un bufnet de ciocan inmuiat (zgomot trece-jos, 40 ms) si o
## alunecare in jos de 1,5% a inaltimii in primele 0,25 s (metalul care se aseaza). Se
## acordeaza din `GongHazard.pitch`, deci fisierul ramane unul singur.
func _gong_hit() -> PackedFloat32Array:
	var dur := 3.0
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0 := 98.0
	var ratios := [1.0, 1.47, 2.09, 2.56, 2.99, 3.53, 4.23, 5.11, 6.02, 7.37]
	var amps := [1.0, 0.62, 0.55, 0.38, 0.33, 0.24, 0.2, 0.14, 0.1, 0.07]
	# Timpul de cadere la 1/e (s), mai scurt spre partialele de sus.
	var taus := [0.75, 0.62, 0.55, 0.42, 0.36, 0.28, 0.22, 0.16, 0.12, 0.09]
	var beats := [0.4, 0.7, 1.1, 0.9, 1.6, 1.3, 0.8, 1.5, 1.2, 1.0]
	var phases := PackedFloat32Array()
	phases.resize(ratios.size() * 2)
	for k in phases.size():
		phases[k] = rng_an.randf() * TAU
	var acc := PackedFloat32Array()
	acc.resize(phases.size())
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var glide := 1.0 + 0.015 * exp(-t / 0.08)
		var v := 0.0
		for k in ratios.size():
			var f := f0 * float(ratios[k]) * glide
			var env := float(amps[k]) * exp(-t / float(taus[k]))
			acc[k * 2] += f / float(RATE)
			acc[k * 2 + 1] += (f + float(beats[k])) / float(RATE)
			v += env * (sin(TAU * acc[k * 2] + phases[k * 2]) 				+ 0.7 * sin(TAU * acc[k * 2 + 1] + phases[k * 2 + 1]))
		# Bufnetul ciocanului inmuiat: zgomot trece-jos, stins in ~40 ms.
		lp += 0.08 * (_an_noise() - lp)
		var thump := lp * 6.0 * exp(-t / 0.04)
		var attack := minf(t / 0.004, 1.0)
		var tail := clampf((dur - t) / 0.25, 0.0, 1.0)
		out[i] = (v * attack + thump) * tail
	return _peak_norm(out, 0.85)


# ======================================================================
# SAN FRANCISCO (Track25, brief san_francisco.md §5.6): clopotul celor doua
# tramvaie, zumzetul cablului din canal, scandurile pontonului, golful
# (pescarusi, lei de mare, papagali). Generator PROPRIU (`rng_sf`), apelat ultimul.
# Nimic esantionat, nicio melodie: clopotul e un gong mecanic lovit de doua sau
# de trei ori pe aceeasi nota.
# ======================================================================

var rng_sf := RandomNumberGenerator.new()


func _save_sf_sounds() -> void:
	rng_sf.seed = 20261117
	_save("cable_bell_climb", _cable_bell(640.0, [0.0, 0.24], [1.0, 0.85]))
	_save("cable_bell_mouth", _cable_bell(880.0, [0.0, 0.15, 0.30], [1.0, 0.8, 0.9]))
	_save("cable_hum", _cable_hum())
	_save("plank_rattle", _plank_rattle())
	_save("gull_call", _gull_call())
	_save("sea_lion_bark", _sea_lion_bark())
	_save("parrot_squawk", _parrot_squawk())


func _sf_noise() -> float:
	return rng_sf.randf() * 2.0 - 1.0


## Clopotul tramvaiului: un gong mic de bronz lovit de un ciocanel, de 2-3 ori pe ACEEASI
## nota (fara melodie). Fiecare lovitura = cinci moduri nearmonice (rapoartele unui clopot
## mic: 1 / 2,02 / 2,76 / 4,07 / 5,40), cele de sus se sting mai repede, plus clicul
## metalic al ciocanelului (zgomot derivat, ~3 ms). Telefonul nu reda sub ~300 Hz, deci
## nota sta la 640 Hz (urcarea, doua lovituri rare) si la 880 Hz (gura, trei dese): cele
## doua tramvaie se deosebesc dupa ureche. Coada se topeste pe ultimele 0,25 s.
func _cable_bell(f0: float, strikes: Array, gains: Array) -> PackedFloat32Array:
	var dur := float(strikes[strikes.size() - 1]) + 1.3
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var ratios := [1.0, 2.02, 2.76, 4.07, 5.40]
	var amps := [1.0, 0.55, 0.42, 0.24, 0.16]
	var decays := [3.0, 4.2, 5.8, 8.5, 12.0]
	for k in strikes.size():
		var i0 := int(RATE * float(strikes[k]))
		var g := float(gains[k])
		var prev := 0.0
		for j in n - i0:
			var t := float(j) / float(RATE)
			var v := 0.0
			for m in 5:
				v += sin(TAU * f0 * float(ratios[m]) * t + float(m) * 0.9) \
					* float(amps[m]) * exp(-t * float(decays[m]))
			var nz := _sf_noise()
			var click := (nz - prev) * exp(-t * 330.0) * 0.6
			prev = nz
			out[i0 + j] += (v * minf(t / 0.002, 1.0) + click) * g
	for i in n:
		var t := float(i) / float(RATE)
		out[i] *= clampf((dur - t) / 0.25, 0.0, 1.0)
	return _peak_norm(out, 0.85)


## Zumzetul cablului din canalul dintre sine, 4 s IN BUCLA: cablul de otel care alearga
## pe role sub strada. Un huruit cu fundamentala de 110 Hz si sapte armonice tari (telefonul
## aude 220-770 Hz), batut lent (0,5 Hz) si tremurat de role (6 Hz), un sisait de banda
## (zgomot trece-banda) si un tic moale de rola la fiecare 0,5 s. Toate componentele
## tonale au un numar INTREG de cicluri in 4 s; zgomotul se inchide prin suprapunerea
## capetelor. Varful la 0,5, ca jungla Angkorului: e strat de fundal.
func _cable_hum() -> PackedFloat32Array:
	const DUR := 4.0
	var n := int(RATE * DUR)
	var fade := int(n * 0.15)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp1 := 0.0
	var lp2 := 0.0
	var tick := 0.0
	var tick_every := int(RATE * 0.5)
	for i in n + fade:
		var t := float(i % n) / float(RATE)
		var beat := 0.75 + 0.25 * sin(TAU * 0.5 * t)
		var flutter := 0.85 + 0.15 * sin(TAU * 6.0 * t + 0.7)
		var hum := 0.0
		for h in range(1, 8):
			hum += sin(TAU * 110.0 * float(h) * t + float(h) * 1.3) / pow(float(h), 0.6)
		var nz := _sf_noise()
		lp1 += 0.35 * (nz - lp1)
		lp2 += 0.05 * (nz - lp2)
		var band := lp1 - lp2
		if (i % n) % tick_every == 0:
			tick = 1.0
		tick *= 0.9975
		var tick_v := sin(TAU * 340.0 * t) * tick * tick * 0.35
		raw[i] = hum * 0.42 * beat * flutter + band * 0.55 * beat + tick_v
	return _peak_norm(_loop_crossfade(raw, n, fade), 0.5)


## Scandurile pontonului sub roti, 1 s IN BUCLA (la pitch 1: ~16 batai/s; CarAudio urca
## pitch-ul cu viteza, deci si ritmul): fiecare scandura = un toc de lemn (doua
## rezonante, ~360 si ~860 Hz: lemn mic, de jucarie, peste ce reda un telefon) cu un
## clic de zgomot, cu tempo si volum usor neregulate si cate o scandura slaba care bate de doua ori. Peste ele, un
## scartait lent al pontonului (dinte de fierastrau 140 -> 175 Hz, cu poarta). Cozile
## care trec de capat se aduna la inceput (bucla fara pocnet).
func _plank_rattle() -> PackedFloat32Array:
	const DUR := 1.0
	const TAIL := 0.1
	var n := int(RATE * DUR)
	var total := n + int(RATE * TAIL)
	var buf := PackedFloat32Array()
	buf.resize(total)
	var knocks := 16
	for k in knocks:
		var t0 := clampf((float(k) + 0.25 * _sf_noise()) / float(knocks), 0.0, DUR - 0.001)
		var g := 0.7 + 0.3 * rng_sf.randf()
		var hits := 2 if rng_sf.randf() < 0.22 else 1
		var f1 := 340.0 + 40.0 * rng_sf.randf()
		var f2 := 820.0 + 90.0 * rng_sf.randf()
		for hh in hits:
			var i0 := int(RATE * (t0 + float(hh) * 0.018))
			var gh := g * (1.0 if hh == 0 else 0.45)
			for j in int(RATE * 0.06):
				if i0 + j >= total:
					break
				var t := float(j) / float(RATE)
				var wood := sin(TAU * f1 * t) * exp(-t * 45.0) + sin(TAU * f2 * t) * exp(-t * 70.0) * 0.6
				var click := _sf_noise() * exp(-t * 600.0) * 0.5
				buf[i0 + j] += (wood + click) * gh
	var ph := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		ph += lerpf(140.0, 175.0, t / DUR) / float(RATE)
		var saw := fposmod(ph, 1.0) * 2.0 - 1.0
		var gate := sin(PI * clampf((t - 0.35) / 0.4, 0.0, 1.0))
		buf[i] += saw * gate * gate * 0.12
	var out := PackedFloat32Array()
	out.resize(n)
	for i in total:
		out[i % n] += buf[i]
	return _peak_norm(out, 0.6)


## Pescarusul: trei strigate, primul lung (0,32 s), apoi doua scurte. Fiecare = o nota
## bogata in armonice care urca scurt (1500 -> 1900 Hz) si cade (-> 1100 Hz), cu
## rugozitate (modulatie de amplitudine la 55 Hz) si suflu. Fara bas: se aude din cer.
func _gull_call() -> PackedFloat32Array:
	var cries := [[0.0, 0.32, 1.0], [0.40, 0.18, 0.8], [0.64, 0.2, 0.7]]
	var n := int(RATE * 1.1)
	var out := PackedFloat32Array()
	out.resize(n)
	for c in cries:
		var i0 := int(RATE * float(c[0]))
		var ln := float(c[1])
		var ph := 0.0
		var lp := 0.0
		for j in int(RATE * ln):
			if i0 + j >= n:
				break
			var t := float(j) / float(RATE)
			var u := t / ln
			var f: float = lerpf(1500.0, 1900.0, u / 0.2) if u < 0.2 \
				else lerpf(1900.0, 1100.0, (u - 0.2) / 0.8)
			ph += f / float(RATE)
			var v := 0.0
			for h in range(1, 7):
				if f * float(h) < 10000.0:
					v += sin(TAU * ph * float(h)) / pow(float(h), 0.9)
			var rough := 0.65 + 0.35 * sin(TAU * 55.0 * t)
			lp += 0.4 * (_sf_noise() - lp)
			var env := sin(PI * u) * minf(u / 0.08, 1.0)
			out[i0 + j] += (v * rough * 0.4 + lp * 0.15) * env * float(c[2])
	return _peak_norm(out, 0.8)


## Leul de mare: trei latraturi scurte (~0,18 s), nota joasa si aspra (260 -> 200 Hz)
## cu armonice pana la ~2 kHz (pe telefon se aude prin ele), mormait de 35 Hz pe
## amplitudine si suflu ragusit. Al doilea si al treilea, mai slabe.
func _sea_lion_bark() -> PackedFloat32Array:
	var barks := [[0.0, 0.2, 1.0, 260.0], [0.32, 0.17, 0.85, 245.0], [0.62, 0.19, 0.75, 255.0]]
	var n := int(RATE * 1.1)
	var out := PackedFloat32Array()
	out.resize(n)
	for b in barks:
		var i0 := int(RATE * float(b[0]))
		var ln := float(b[1])
		var ph := 0.0
		var lp := 0.0
		for j in int(RATE * ln):
			if i0 + j >= n:
				break
			var t := float(j) / float(RATE)
			var u := t / ln
			ph += lerpf(float(b[3]), 200.0, u) / float(RATE)
			var v := 0.0
			for h in range(1, 10):
				v += sin(TAU * ph * float(h) + float(h) * 0.4) / float(h)
			var growl := 0.6 + 0.4 * sin(TAU * 35.0 * t)
			lp += 0.25 * (_sf_noise() - lp)
			var env := minf(u / 0.1, 1.0) * pow(1.0 - u, 1.5)
			out[i0 + j] += (v * growl * 0.5 + lp * 0.35) * env * float(b[2])
	return _peak_norm(out, 0.8)


## Papagalul: doua tipete aspre (1,8 -> 2,7 kHz, cu vibrato rapid de 30 Hz si zgomot) si
## un sporovait de trei ciripituri scurte. Strident, dar scurt: se aude doar langa parc.
func _parrot_squawk() -> PackedFloat32Array:
	var calls := [[0.0, 0.2, 1.0, 1800.0, 2700.0], [0.27, 0.24, 0.9, 2100.0, 2500.0],
		[0.62, 0.05, 0.6, 2600.0, 3100.0], [0.70, 0.05, 0.55, 2400.0, 2900.0],
		[0.78, 0.06, 0.5, 2700.0, 3200.0]]
	var n := int(RATE * 0.95)
	var out := PackedFloat32Array()
	out.resize(n)
	for c in calls:
		var i0 := int(RATE * float(c[0]))
		var ln := float(c[1])
		var ph := 0.0
		var lp := 0.0
		for j in int(RATE * ln):
			if i0 + j >= n:
				break
			var t := float(j) / float(RATE)
			var u := t / ln
			ph += lerpf(float(c[3]), float(c[4]), sin(PI * u)) * (1.0 + 0.15 * sin(TAU * 30.0 * t)) \
				/ float(RATE)
			var v := 0.0
			for h in range(1, 4):
				v += sin(TAU * ph * float(h)) / float(h)
			lp += 0.6 * (_sf_noise() - lp)
			out[i0 + j] += (v * 0.45 + lp * 0.3) * sin(PI * u) * float(c[2])
	return _peak_norm(out, 0.75)
