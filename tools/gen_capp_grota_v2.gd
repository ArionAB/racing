extends Node
## Grota v2 (dec 2026): imbraca gatul cu piatra de moara (F3_Gat) in kitul
## fatetat cu straturi (`assets/models/cappadocia/grota/`, brief
## `docs/asset_briefs/cappadocia_grota_v2.md`), dupa referinta ceruta de
## dezvoltator (`docs/asset_briefs/img/capp_grota_v2/ref_chatgpt.png`).
##
## [b]Ce inlocuieste.[/b] Peretii gatului erau `hall_alcove` (lespedea cu oale)
## pusa in etaje, la scara 2.6, plus poala de la marginea drumului si ~200 de
## lespezi turtite ca grohotis: tot gatul era o singura piesa, de-aia citea
## „pereti simpli”. Aici:
##   - `cave_wall_bay` / `cave_wall_niche`: peretele, NESCALAT (nisele raman
##     nise), cu piciorul pe linia `hw + SHOULDER` de la ax;
##   - `cave_vault_haunch`: jumatatea de bolta de deasupra lui, scalata pe Z
##     cat sa ajunga in ax (semideschiderea reala e 4-7 m, piesa e pe 6 m);
##   - `cave_boulder_*`: bolovanii de pe acostament, in afara benzii;
##   - `cave_pot`: ulciorul de pe pragul fiecarei nise;
##   - `cave_timber_lintel`: grinda peste poarta cu roata, in locul lespezii.
##
## [b]Ce ramane.[/b] Lespezile de tavan (`tavangat`) si frontoanele raman: stau
## DEASUPRA boltii (creasta la 9 m, lespedea la 10.5 m) si nu se vad din drum,
## dar inchid cerul acolo unde bolta lipseste dinadins (in dreptul lacasurilor
## pietrei, unde piatra iese din perete). Tortele si luminile raman, mutate doar
## spre drum daca peretele nou le-ar inghiti (vezi `TORCH_MIN_GAP`).
##
## Fractiile sunt in spatiul generatoarelor F (`i / route.count()` pe
## `route.baked`), aceleasi ca in `gen_capp_f_gat.gd`.
##
## Rulare:
##   godot --headless --path . res://tools/GenCappGrotaV2.tscn
##   python tools/apply_capp_grota_v2.py
const OUT := "res://tools/_capp_grota_v2_nodes.txt"
const GROUP := "F3_Gat"

## Tubul: de la nasul ocolului pana la intrarea in sala 2 (masurat pe nodurile
## vechi `peretegat`, 0.7143..0.7383).
const T0: float = 0.7143
## Pe partea ocolului (sgn = -1: ocolul pleaca spre -side) tubul porneste DUPA
## nasul vechi (`nasOcol_*`, 0.7133-0.7162). ProbeRace, 5 seed-uri x 4 variante:
## toate ejectarile noi erau pe partea asta, la 4 m de ax, unde peretele nou
## intra in gura nasului; pe main nasul sta la 6.2 m si nu ejecta pe nimeni.
const T0_OCOL_SIDE: float = 0.7172
const T1: float = 0.7383

## Acostamentul dintre marginea drumului si piciorul peretelui: loc pentru
## bolovani si torte. Fata peretelui se umfla pana la +0.45 m spre drum, deci
## fata ramane la >= SHOULDER - 0.45 de margine.
const SHOULDER: float = 2.0
## Lungimea modulului pe linia peretelui (brief §3: 4.0 m + suprapunere).
const BAY_LEN: float = 4.0
## Bolta e modelata pe semideschiderea de 6 m (creasta la Z +6).
const VAULT_REF_SPAN: float = 6.0
## O nisa din cate module, in medie; doua nise nu stau niciodata alaturi.
const NICHE_EVERY: int = 3
## Pragul nisei, in spatiul piesei (de remasurat pe GLB-ul livrat).
const NICHE_SILL_Y: float = 0.55
const NICHE_SILL_Z: float = -0.75

## Fara perete si fara bolta in dreptul lacasurilor pietrei de moara: acolo
## peretele e chiar lacasul (`millstone_slot`), iar piatra iese din el.
const SLOT_CLEAR: float = 3.2
const BOX_SKIP_NEAR_SLOT := false
const SLOT_BOX_BACK: float = 1.5
## O torta care ar ramane la mai putin de atat in fata fetei peretelui se muta
## spre drum (fata se umfla pana la +0.45 m).
## Fereastra (in esantioane de ax, ~2 m) pe care peretele ia semilatimea maxima.
const HW_WINDOW: int = 0
## Cutia peretelui de coliziune (X de-a lungul, Y sus, Z grosime); se suprapune
## 0.3 m cu vecinii, ca rostul sa fie neted.
const ZID_SIZE := Vector3(4.3, 7.0, 1.2)
## Unghiul deflectorului de la gura tubului, spre exterior.
const DEFLECT_ANGLE: float = 0.384  # 22 de grade
## Pornirea tubului mai devreme in loc de deflector a dat MAI MULTE ejectari
## (9 la 0.710 in 5 curse, fata de 3): peretele cadea in calea celor care intra
## pe ocol. Deflectorul ramane, testat si el fata de coridorul ocolului.
const DEFLECTOR: bool = true
## Marja fata de marginea ocolului (`half_width` al rutei + atat).
const ROUTE_CLEAR: float = 2.0
## Cat iese fata peretelui spre drum (stalpul din runda 2 a kitului).
const FACE_BULGE: float = 0.90
const TORCH_MIN_GAP: float = 0.85

const RES := {
	"bay": "res://assets/models/cappadocia/grota/cave_wall_bay.glb",
	"niche": "res://assets/models/cappadocia/grota/cave_wall_niche.glb",
	"vault": "res://assets/models/cappadocia/grota/cave_vault_haunch.glb",
	"boulder_a": "res://assets/models/cappadocia/grota/cave_boulder_a.glb",
	"boulder_b": "res://assets/models/cappadocia/grota/cave_boulder_b.glb",
	"boulder_c": "res://assets/models/cappadocia/grota/cave_boulder_c.glb",
	"pot": "res://assets/models/cappadocia/grota/cave_pot.glb",
	"lintel": "res://assets/models/cappadocia/grota/cave_timber_lintel.glb",
	"tall_bay": "res://assets/models/cappadocia/grota/cave_wall_tall_bay.glb",
	"tall_niche": "res://assets/models/cappadocia/grota/cave_wall_tall_niche.glb",
	"vault_hall": "res://assets/models/cappadocia/grota/cave_vault_hall.glb",
	"pillar_hall": "res://assets/models/cappadocia/grota/cave_pillar_hall.glb",
	"rib_hall": "res://assets/models/cappadocia/grota/cave_rib_hall.glb",
	"portal": "res://assets/models/cappadocia/grota/cave_portal_half.glb",
	"slab": "res://assets/models/cappadocia/grota/cave_slab.glb",
}

## Runda 4 (14 dec 2026, cererea dezvoltatorului: „pune si in partile din grota
## unde lipseste"): gura, salile si ocolul, pe linia peretilor VECHI masurata de
## `measure_capp_grota_lines.gd` (`_capp_grota_v2_lines.json`): varful stalpilor
## noi sta unde era fata peretelui vechi, deci spatiul de condus ramane acelasi.
##   kind "tube": peretele de 5.2 m + bolta tubului (creasta 9.0);
##   kind "hall": peretele inalt (11.4) + bolta salii (creasta 15.2), sub
##                tavanele vechi (16-19 m), peste coloane si arcade.
## `drop`: prefixele pieselor vechi scoase DOAR unde un modul nou le acopera
## (pe aceeasi parte, in dreptul lui, la/in spatele fetei); grohotisul de pe
## acostament se scoate pe toata lungimea acoperita. Ce sta in goluri (intrarea
## ocolului, iesirea afara) ramane, ca sa nu se deschida gauri in munte.
## `keep_clear`: piese de care modulele nu se apropie (portalul gurii).
const LINES := "res://tools/_capp_grota_v2_lines.json"
const DROP_OUT := "res://tools/_capp_grota_v2_drop.txt"
const ZONES2 := [
	# head: primele esantioane raman vechi — fatada gurii, vazuta de afara,
	# e facuta din lespezile vechi; fara ele tubul nou statea in camp ca o
	# teava (captura 0.652).
	# head_drop: in fatada pastrata se scot totusi poala si grohotisul de jos:
	# fara continuarea lor (scoasa de modulele noi) capatul poalei din exteriorul
	# virajului statea in fata masinilor (ProbeRace, 20 de ture intai: 2
	# ejectari in `poalagura_799`, pe main 0).
	{"group": "F1_Gura", "kind": "tube", "win": 2, "head": 4,
		"head_drop": ["poalagura", "grohotisgura"],
		"drop": ["peretegura", "poalagura", "grohotisgura", "firidaGura", "nisaGura",
			"lumanareGura"],
		# doar portalul (arcada + tocul + intrarea); coloanele si soclurile
		# raman in fata peretelui nou, ca in sali
		"keep_clear": ["gura", "arcgura", "tocGura"]},
	{"group": "F2_Sala1", "kind": "hall", "win": 2,
		"drop": ["peretes1", "grohotiss1", "alcovas1"], "keep_clear": []},
	{"group": "F4_Sala2", "kind": "hall", "win": 2,
		"drop": ["peretes2", "grohotiss2", "nisas2", "nisalums2", "alcovas2"],
		"keep_clear": []},
	{"group": "F5_Ocol", "kind": "tube", "win": 1,
		"drop": ["pereteocol", "grohotisocol"], "keep_clear": ["usapinch"]},
]
## Linia masurata e valida intre atat (altfel e gol: intersectie, iesire).
const LINE_MIN: float = 5.0
const LINE_MAX: float = 14.5
## Runda 5 (14 dec 2026, „refa si pe ele"): in sali coloanele prismatice si
## arcadele de piatra deschisa ies. Coloana -> stalp cu dungi pe aceeasi talpa
## (scalat doar pe X/Z, coliziunea ramane hull, ca a coloanei); arcada care
## traversa drumul -> cate o nervura pe bolta, pe fiecare parte, la fractia ei.
## Arcadele mici dintre coloanele salii 2 si capitelurile lor ies fara inlocuitor.
const PILLAR_FROM := ["coloanaF2", "coloanas2", "coloanaGura"]
const PILLAR_HALF: float = 1.08        # jumatatea talpii stalpului nou (GLB)
const COLUMN_HALF: float = 1.175       # jumatatea talpii hall_column (GLB)
const RIB_FROM := ["arcF2", "arcadas1", "arcadas2", "arcGat"]
const RIB_GROUPS := ["F2_Sala1", "F3_Gat", "F4_Sala2"]
const DROP_PLAIN := ["arcmics2", "capitels2"]
## Piesele vechi din `hall_alcove` care raman (tavanele intersectiilor de 8-10 m,
## frontoanele, peretii vechi de la capete, soclurile, grohotisul) isi schimba
## doar modelul cu placa de roca (`cave_slab`, aceeasi cutie): scoase, ar fi
## lasat gauri spre cer (captura 0.705 cu lespezile de la gura gatului scoase).
## Lespezi de grohotis scoase pe nume (ProbeRace cu numele corpului lovit):
## fara piciorul arcadei `arcadas1` (pe main 25 de ejectari in 8 curse la
## 0.704) masinile ajungeau in gramada de lespezi din iesirea virajului
## (`grohotiss1_301/307`: 11 in 5 curse la 0.706; scoase ele, vecina `_308`:
## 6 in 5) — iese toata gramada; `grohotiss2_581` e punctul vechi de la 0.746,
## si pe main.
const DROP_NAMED := [["F2_Sala1", "grohotiss1_295"], ["F2_Sala1", "grohotiss1_301"],
	["F2_Sala1", "grohotiss1_302"], ["F2_Sala1", "grohotiss1_303"],
	["F2_Sala1", "grohotiss1_307"], ["F2_Sala1", "grohotiss1_308"],
	["F4_Sala2", "grohotiss2_581"]]
const RESKIN := ["tavan", "fronton", "perete", "grohotis", "soclu", "baza", "toc"]
const RESKIN_GROUPS := ["F1_Gura", "F2_Sala1", "F3_Gat", "F4_Sala2", "F5_Ocol"]
const RESKIN_OUT := "res://tools/_capp_grota_v2_reskin.txt"
## Raza in jurul pieselor `keep_clear` in care nu se pune modul.
const KEEP_CLEAR_R: float = 3.0
## Grohotisul (lespezi turtite pe acostament) are prefixul asta.
const DEBRIS := "grohotis"
## Decorul mic care, ramas in spatele fetei noi, s-ar vedea prin piatra.
const HIDE_IF_INSIDE := ["lumanare", "sfesnic"]


func zones_seed(g: String) -> int:
	return absi(hash(g)) % 97 + 3


func _hash(a: int, b: int, c: int) -> float:
	return float(absi((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) % 1000) / 1000.0


func _ready() -> void:
	await get_tree().process_frame
	var track := (load("res://scenes/tracks/Track13.tscn")
		as PackedScene).instantiate() as Track
	add_child(track)
	for _i in 8:
		await get_tree().process_frame
	var r := track.routes[0]
	var n := r.count()
	var lines := PackedStringArray()
	var moves := PackedStringArray()

	var frame := func(i: int) -> Dictionary:
		var ii := posmod(i, r.baked.size())
		var c: Vector3 = r.baked[ii]
		var fw: Vector3 = (r.baked[posmod(ii + 1, r.baked.size())]
			- r.baked[posmod(ii - 1, r.baked.size())])
		fw.y = 0.0
		fw = fw.normalized()
		return {"c": c, "fw": fw, "side": Vector3(fw.z, 0.0, -fw.x),
			"hw": track.width_at(float(i) / float(n))}

	var dm := track.get_node("DecorManual/" + GROUP)
	var slots: Array[Vector3] = []
	var torches: Array[Node3D] = []
	for ch in dm.get_children():
		var nm := String(ch.name)
		if nm.begins_with("lacas") and not nm.ends_with("_col"):
			slots.append((ch as Node3D).global_position)
		if (nm.begins_with("torta") or nm.begins_with("foc")) and ch is Node3D:
			torches.append(ch as Node3D)

	var emit_g := func(group: String, nm: String, key: String, pos: Vector3,
			basis: Basis, col: String) -> void:
		lines.append('[node name="%s" parent="DecorManual/%s" instance=ExtResource("g2_%s")]'
			% [nm, group, key])
		lines.append("transform = Transform3D(%.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.4f, %.4f, %.4f)" % [
			basis.x.x, basis.y.x, basis.z.x, basis.x.y, basis.y.y, basis.z.y,
			basis.x.z, basis.y.z, basis.z.z, pos.x, pos.y, pos.z])
		if col != "":
			lines.append('metadata/coliziune = "%s"' % col)
		lines.append("")
	var emit_body_g := func(group: String, nm: String, pos: Vector3, basis: Basis) -> void:
		lines.append('[node name="%s" type="StaticBody3D" parent="DecorManual/%s"]' % [nm, group])
		lines.append("transform = Transform3D(%.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.4f, %.4f, %.4f)" % [
			basis.x.x, basis.y.x, basis.z.x, basis.x.y, basis.y.y, basis.z.y,
			basis.x.z, basis.y.z, basis.z.z, pos.x, pos.y, pos.z])
		lines.append("")
		lines.append('[node name="g2forma" type="CollisionShape3D" parent="DecorManual/%s/%s"]' % [group, nm])
		lines.append('shape = SubResource("g2_zid")')
		lines.append("")

	var emit := func(nm: String, key: String, pos: Vector3, basis: Basis,
			col: String = "") -> void:
		lines.append('[node name="%s" parent="DecorManual/%s" instance=ExtResource("g2_%s")]'
			% [nm, GROUP, key])
		lines.append("transform = Transform3D(%.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.4f, %.4f, %.4f)" % [
			basis.x.x, basis.y.x, basis.z.x, basis.x.y, basis.y.y, basis.z.y,
			basis.x.z, basis.y.z, basis.z.z, pos.x, pos.y, pos.z])
		if col != "":
			lines.append('metadata/coliziune = "%s"' % col)
		lines.append("")

	# PERETELE DE COLIZIUNE: o cutie invizibila per modul, pe linia varfurilor
	# stalpilor, orientata pe tangenta liniei peretelui FARA jitter. Modulele
	# vizuale n-au corp: hull-urile lor convexe, rotite fiecare altfel, faceau
	# trepte la rosturi in care AI-ul se agata (ProbeRace: blocaje lipite de
	# `g2perete_*`), iar capatul primului modul statea frontal in palnie.
	var emit_body := func(nm: String, pos: Vector3, basis: Basis) -> void:
		lines.append('[node name="%s" type="StaticBody3D" parent="DecorManual/%s"]' % [nm, GROUP])
		lines.append("transform = Transform3D(%.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.4f, %.4f, %.4f)" % [
			basis.x.x, basis.y.x, basis.z.x, basis.x.y, basis.y.y, basis.z.y,
			basis.x.z, basis.y.z, basis.z.z, pos.x, pos.y, pos.z])
		lines.append("")
		lines.append('[node name="g2forma" type="CollisionShape3D" parent="DecorManual/%s/%s"]' % [GROUP, nm])
		lines.append('shape = SubResource("g2_zid")')
		lines.append("")

	# Coridorul celorlalte rute (ocolul): un modul nu are voie sa intre in el.
	# Prima rulare a pus primul perete din stanga in gura ocolului: masinile
	# care il luau treceau la ~8 m de ax si intrau in el cu 26-31 m/s
	# (ProbeRace, 3 seed-uri: ejectari la frac 0.714 care pe main nu exista).
	var other_routes: Array = []
	for ri in range(1, track.routes.size()):
		other_routes.append(track.routes[ri])
	var in_other_route := func(pts_test: Array) -> bool:
		for orr in other_routes:
			var lim: float = float(orr.half_width) + ROUTE_CLEAR
			for q: Vector3 in orr.baked:
				for pt: Vector3 in pts_test:
					if Vector2(q.x - pt.x, q.z - pt.z).length() < lim:
						return true
		return false

	var portal_drops := PackedStringArray()
	var i0 := int(round(T0 * float(n)))
	var i1 := int(round(T1 * float(n)))
	var counter := 0
	var filler := 0
	var wall_lines := {}   # sgn -> Array of {pos, basis, w}
	for sgn: float in [-1.0, 1.0]:
		# Linia piciorului peretelui, esantionata pe fiecare punct al axei;
		# modulele se pun la fiecare BAY_LEN masurat PE LINIA ASTA (pe
		# interiorul virajului e mai scurta decat axa), cu pozitia si cadrul
		# INTERPOLATE intre esantioane: pasul axei e ~2 m, iar pus doar pe
		# esantioane, sirul iesea cu goluri de 1-2 m intre module.
		var pts: Array[Vector3] = []
		var frs: Array[Dictionary] = []
		var cum: Array[float] = []
		for i in range(i0, i1 + 1):
			var d0: Dictionary = frame.call(i)
			# In palnia de la gura tubului (semilatimea scade de la 4.8 la 2 m pe
			# ~20 m) peretele urmeaza cea mai LATA semilatime din +-HW_WINDOW
			# esantioane: se deschide treptat in loc sa taie in unghi peste
			# masinile care intra largi (ProbeRace: ejectari la 0.714).
			var hw_max: float = float(d0["hw"])
			for k in range(-HW_WINDOW, HW_WINDOW + 1):
				hw_max = maxf(hw_max, track.width_at(float(i + k) / float(n)))
			d0["hw"] = hw_max
			var w0: float = hw_max + SHOULDER
			var p0: Vector3 = (d0["c"] as Vector3) + (d0["side"] as Vector3) * w0 * sgn
			if not pts.is_empty():
				var q: Vector3 = pts[pts.size() - 1]
				cum.append(cum[cum.size() - 1] + Vector2(p0.x - q.x, p0.z - q.z).length())
			else:
				cum.append(0.0)
			pts.append(p0)
			frs.append(d0)
		var total: float = cum[cum.size() - 1]
		var bay_idx := 0
		var last_niche := -10
		var placed: Array = []
		var first_bay := true
		var seg := 0
		var nbays := int(floor(total / BAY_LEN))
		var pad := (total - float(nbays) * BAY_LEN) * 0.5
		for kb in nbays:
			var s := pad + BAY_LEN * (float(kb) + 0.5)
			while seg < cum.size() - 2 and cum[seg + 1] < s:
				seg += 1
			var t := clampf((s - cum[seg]) / maxf(cum[seg + 1] - cum[seg], 1e-4), 0.0, 1.0)
			var p: Vector3 = pts[seg].lerp(pts[seg + 1], t)
			var fa0: Dictionary = frs[seg]
			var fa1: Dictionary = frs[seg + 1]
			# Modulul sta pe tangenta LINIEI PERETELUI, nu a axei: in palnie
			# cele doua difera, iar capetele modulului ieseau spre drum.
			var tang: Vector3 = pts[seg + 1] - pts[seg]
			tang.y = 0.0
			var fwv: Vector3 = tang.normalized()
			var d := {"fw": fwv, "side": Vector3(fwv.z, 0.0, -fwv.x),
				"hw": lerpf(float(fa0["hw"]), float(fa1["hw"]), t)}
			var w: float = float(d["hw"]) + SHOULDER
			var near_slot := false
			for sl: Vector3 in slots:
				if Vector2(sl.x - p.x, sl.z - p.z).length() < SLOT_CLEAR:
					near_slot = true
			bay_idx += 1
			if near_slot:
				# Langa lacas nu punem modul (vechiul lacas e piesa lui), dar
				# golul din spatele lui trebuie inchis: pe main il umpleau
				# peretii/poalele/grohotisul vechi, iar fara ei masinile intrau
				# dupa lacas (ProbeRace: blocaje la 0.721, lat 10). Doar cutie,
				# trasa inapoi SLOT_BOX_BACK ca sa nu intre in nisa rotii.
				var zs: Vector3 = -(d["side"] as Vector3) * sgn
				filler += 1
				emit_body.call("g2zid_lacas_%d" % filler,
					p + zs * (FACE_BULGE - ZID_SIZE.z * 0.5 - SLOT_BOX_BACK)
					+ Vector3.UP * (ZID_SIZE.y * 0.5 - 1.0),
					Basis((d["fw"] as Vector3) * sgn, Vector3.UP, zs))
				continue
			# Grila de 4 m ramane ancorata la T0 pe ambele parti (pornita mai
			# tarziu, se muta o cutie in gura lacasului: 35 de blocaje la 0.720);
			# pe partea ocolului doar sarim modulele dinaintea nasului.
			if sgn < 0.0 and float(i0 + seg) + t < T0_OCOL_SIDE * float(n):
				continue
			# Capetele modulului si varful stalpului (spre ax), plus spatele.
			var fwn: Vector3 = d["fw"]
			var tow: Vector3 = -(d["side"] as Vector3) * sgn
			if in_other_route.call([p, p + fwn * 2.15, p - fwn * 2.15,
					p + tow * FACE_BULGE, p - tow * 2.0]):
				continue
			# +Z al piesei priveste axul: Z = -side*sgn; X = fw*sgn (baza dreapta).
			var zf: Vector3 = -(d["side"] as Vector3) * sgn
			var xf: Vector3 = (d["fw"] as Vector3) * sgn
			var jit := (_hash(bay_idx, int(sgn), 1) - 0.5) * deg_to_rad(6.0)
			var b := Basis(xf, Vector3.UP, zf).rotated(Vector3.UP, jit)
			var niche := bay_idx - last_niche >= 2 \
				and _hash(bay_idx, int(sgn), 2) < 1.0 / float(NICHE_EVERY)
			if niche:
				last_niche = bay_idx
			counter += 1
			var tag := "%d" % counter
			emit.call("g2perete_" + tag, "niche" if niche else "bay", p, b, "none")
			var cb := Basis(xf, Vector3.UP, zf)
			# Langa un lacas cutia ar intra cu capatul (ZID_SIZE.x/2) in trecerea
			# rotii de moara (ProbeRace: blocaje la 0.720 pe doua cutii); acolo
			# lacasul vechi isi are coliziunea lui, deci peretele ramane doar vizual.
			var box_clear := true
			for sl: Vector3 in slots:
				if BOX_SKIP_NEAR_SLOT and Vector2(sl.x - p.x, sl.z - p.z).length() < SLOT_CLEAR + ZID_SIZE.x * 0.5:
					box_clear = false
			# Cutia (ZID_SIZE) are fata dinspre drum pe varful stalpilor.
			if box_clear:
				emit_body.call("g2zid_" + tag,
					p + zf * (FACE_BULGE - ZID_SIZE.z * 0.5) + Vector3.UP * (ZID_SIZE.y * 0.5 - 1.0), cb)
			if first_bay and DEFLECTOR and sgn > 0.0:
				# Deflectorul de la gura tubului: aceeasi cutie, in amonte,
				# rotita spre exterior, ca masina venita larg din palnie sa
				# alunece pe ea in loc sa loveasca frontal capatul peretelui.
				first_bay = false
				var fwd: Vector3 = d["fw"]
				var up_end: Vector3 = p - fwd * (BAY_LEN * 0.5)
				# Spre amonte si putin spre exterior (departe de ax).
				var dir: Vector3 = (-fwd * cos(DEFLECT_ANGLE) - zf * sin(DEFLECT_ANGLE)).normalized()
				var nrm: Vector3 = dir.cross(Vector3.UP)
				var xax := dir
				if nrm.dot(zf) < 0.0:
					xax = -dir
					nrm = xax.cross(Vector3.UP)
				var db := Basis(xax, Vector3.UP, nrm)
				var dc: Vector3 = up_end + dir * (ZID_SIZE.x * 0.5 - 0.3)
				if not in_other_route.call([dc, dc + dir * 2.15, dc - dir * 2.15]):
					emit_body.call("g2zid_gura_" + tag,
						up_end + dir * (ZID_SIZE.x * 0.5 - 0.3) + nrm * (FACE_BULGE - ZID_SIZE.z * 0.5)
							+ Vector3.UP * (ZID_SIZE.y * 0.5 - 1.0), db)
			var vb := Basis(b.x, b.y, b.z * (w / VAULT_REF_SPAN))
			emit.call("g2bolta_" + tag, "vault", p, vb, "none")
			placed.append({"p": p, "b": b, "w": w})
			if niche:
				emit.call("g2ulcior_" + tag, "pot",
					p + b.y * NICHE_SILL_Y + b.z * NICHE_SILL_Z,
					Basis(Vector3.UP, _hash(bay_idx, int(sgn), 3) * TAU), "none")
			# Bolovanii de pe acostament: unul mare lipit de perete, doi mai mici
			# spre drum. Toti raman la >= 0.5 m de marginea benzii (Z = SHOULDER).
			var nb := 1 + int(_hash(bay_idx, int(sgn), 4) * 2.99)
			for k in nb:
				var hk := _hash(bay_idx * 7 + k, int(sgn), 5)
				var hz := _hash(bay_idx * 7 + k, int(sgn), 6)
				var key := "boulder_c" if k == 0 else ("boulder_b" if hk > 0.5 else "boulder_a")
				var rad := {"boulder_a": 0.25, "boulder_b": 0.45, "boulder_c": 0.65}[key] as float
				var zmax := SHOULDER - 0.5 - rad
				var z := 0.45 + rad * 0.6 + (zmax - 0.45 - rad * 0.6) * hz if k > 0 \
					else 0.45 + rad * 0.5
				var xo := (hk - 0.5) * (BAY_LEN - 0.8)
				var bp: Vector3 = p + b.x * xo + b.z * z
				var bb := Basis(Vector3.UP, _hash(bay_idx, k, 7) * TAU) \
					.scaled(Vector3.ONE * (0.85 + 0.3 * _hash(bay_idx, k, 8)))
				emit.call("g2bolovan_%s_%d" % [tag, k], key, bp, bb,
					"none")
		wall_lines[sgn] = placed

	# Grinda peste poarta cu roata, in locul lespezii `buiandrugRoata`.
	var bu := dm.get_node_or_null("buiandrugRoata_371")
	for ch in dm.get_children():
		if String(ch.name).begins_with("buiandrugRoata") and ch is Node3D:
			bu = ch
	if bu != null:
		var bp: Vector3 = (bu as Node3D).global_position
		var best := i0
		var bd := INF
		for i in range(i0, i1 + 1):
			var dd := Vector2(r.baked[i].x - bp.x, r.baked[i].z - bp.z).length()
			if dd < bd:
				bd = dd
				best = i
		var d: Dictionary = frame.call(best)
		var lb := Basis(d["side"] as Vector3, Vector3.UP, d["fw"] as Vector3)
		emit.call("g2grinda_1", "lintel", bp, lb, "none")

	# Portalurile (runda 5): la capetele gatului, peretele de deasupra gurii
	# tubului, cate o jumatate pe parte, in cadrul boltii (Z scalat cu
	# piciorul/6, deci deschiderea cade pe profilul tubului). Fata in relief
	# (-X local) priveste sala: la T0 in amonte, la T1 in aval. Pe partea stanga
	# baza e oglindita (det < 0), ca fata sa priveasca tot sala.
	var portal_i: Array[int] = []
	for spec: Array in [[T0, 1.0], [T1, -1.0]]:
		var ip := int(round(float(spec[0]) * float(n)))
		portal_i.append(ip)
		var dp: Dictionary = frame.call(ip)
		var w: float = float(dp["hw"]) + SHOULDER
		for sgn: float in [-1.0, 1.0]:
			var zf: Vector3 = -(dp["side"] as Vector3) * sgn
			var xf: Vector3 = (dp["fw"] as Vector3) * float(spec[1])
			var pp: Vector3 = (dp["c"] as Vector3) + (dp["side"] as Vector3) * w * sgn
			var tow: Vector3 = zf
			var probe: Array = []
			for k in range(0, 7):
				probe.append(pp - tow * float(k))
			var blocked: bool = in_other_route.call(probe)
			print("  portal i=%d parte %+d: picior %.2f%s" % [ip, int(sgn), w,
				" (sarit: ruta ocolului)" if blocked else ""])
			if blocked:
				continue
			emit.call("g2portal_%d_%d" % [ip, int(sgn) + 1], "portal", pp,
				Basis(xf, Vector3.UP, zf * (w / VAULT_REF_SPAN)), "none")
	# Tortele si focurile lor: daca fata peretelui nou ar trece peste ele, se
	# muta spre ax pe aceeasi perpendiculara, pastrand inaltimea.
	for t in torches:
		var tp := t.global_position
		var best := i0
		var bd := INF
		for i in range(i0 - 20, i1 + 21):
			var dd := Vector2(r.baked[posmod(i, r.baked.size())].x - tp.x,
				r.baked[posmod(i, r.baked.size())].z - tp.z).length()
			if dd < bd:
				bd = dd
				best = i
		if best < i0 or best > i1:
			continue
		var d: Dictionary = frame.call(best)
		var face: float = float(d["hw"]) + SHOULDER - FACE_BULGE
		if bd > face - TORCH_MIN_GAP:
			var c: Vector3 = d["c"]
			var dir := Vector3(tp.x - c.x, 0.0, tp.z - c.z).normalized()
			var np := Vector3(c.x, tp.y, c.z) + dir * (face - TORCH_MIN_GAP)
			moves.append("%s %s %.4f %.4f %.4f" % [GROUP, t.name, np.x, np.y, np.z])

	# --- Runda 4: gura, salile, ocolul -------------------------------------
	var drops := portal_drops
	var lj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINES))
	var zone_mods := 0
	var pillars := 0
	var ribs := 0
	for z: Dictionary in ZONES2:
		var zg: String = z["group"]
		var zl: Dictionary = lj[zg]
		var ri: int = int(zl["route"])
		var rr = track.routes[ri]
		var zn: int = int(zl["n"])
		var zi0: int = int(zl["i0"])
		var hall: bool = z["kind"] == "hall"
		var zdm := track.get_node("DecorManual/" + zg)
		var zframe := func(i: int) -> Dictionary:
			var ii := clampi(i, 0, rr.baked.size() - 1)
			var c: Vector3 = rr.baked[ii]
			var fw: Vector3 = (rr.baked[mini(ii + 1, rr.baked.size() - 1)]
				- rr.baked[maxi(ii - 1, 0)])
			fw.y = 0.0
			fw = fw.normalized()
			var hw: float = float(rr.half_width) if ri > 0 else track.width_at(float(ii) / float(zn))
			return {"c": c, "fw": fw, "side": Vector3(fw.z, 0.0, -fw.x), "hw": hw}
		# Piesele de care nu ne apropiem.
		var clear_pts: Array[Vector3] = []
		for ch in zdm.get_children():
			if not ch is Node3D:
				continue
			var nm := String(ch.name)
			for kp: String in z["keep_clear"]:
				if nm.begins_with(kp):
					clear_pts.append((ch as Node3D).global_position)
		# Alte rute (coridorul lor ramane liber), ca la F3.
		var zother: Array = []
		for k in track.routes.size():
			if k != ri:
				zother.append(track.routes[k])
		var in_other := func(pts_test: Array) -> bool:
			for orr in zother:
				var lim: float = float(orr.half_width) + ROUTE_CLEAR
				for q: Vector3 in orr.baked:
					for pt: Vector3 in pts_test:
						if Vector2(q.x - pt.x, q.z - pt.z).length() < lim:
							return true
			return false
		var covered := {}       # "sgn:i" -> fata (distanta varfurilor de la ax)
		var zone_line := {}     # sgn -> linia netezita (fata per esantion, -1 = gol)
		for sgn: float in [-1.0, 1.0]:
			var raw: Array = (zl["sides"][str(int(sgn))] as Array).duplicate()
			var m := raw.size()
			for k in mini(int(z.get("head", 0)), m):
				raw[k] = -1.0
			var win: int = int(z["win"])
			# Mediana pe fereastra (lespezile vechi erau decalate), apoi medie.
			var med: Array = []
			for k in m:
				var v := float(raw[k])
				if v < LINE_MIN or v > LINE_MAX:
					med.append(-1.0)
					continue
				var vals: Array[float] = []
				for q in range(maxi(0, k - win), mini(m, k + win + 1)):
					var u := float(raw[q])
					if u >= LINE_MIN and u <= LINE_MAX:
						vals.append(u)
				vals.sort()
				med.append(vals[vals.size() / 2])
			var dline: Array = []
			for k in m:
				if float(med[k]) < 0.0:
					dline.append(-1.0)
					continue
				var acc := 0.0
				var cnt := 0
				for q in range(maxi(0, k - 1), mini(m, k + 2)):
					if float(med[q]) > 0.0:
						acc += float(med[q])
						cnt += 1
				dline.append(acc / float(cnt))
			zone_line[int(sgn)] = dline
			# Rulari continue de esantioane valide -> cate un sir de module.
			var k0 := 0
			while k0 < m:
				if float(dline[k0]) < 0.0:
					k0 += 1
					continue
				var k1 := k0
				while k1 + 1 < m and float(dline[k1 + 1]) > 0.0:
					k1 += 1
				var pts: Array[Vector3] = []
				var frs: Array[Dictionary] = []
				var cum: Array[float] = []
				for k in range(k0, k1 + 1):
					var d0: Dictionary = zframe.call(zi0 + k)
					d0["face"] = float(dline[k])
					d0["k"] = k
					var p0: Vector3 = (d0["c"] as Vector3) \
						+ (d0["side"] as Vector3) * (float(dline[k]) + FACE_BULGE) * sgn
					if not pts.is_empty():
						var q: Vector3 = pts[pts.size() - 1]
						cum.append(cum[cum.size() - 1] + Vector2(p0.x - q.x, p0.z - q.z).length())
					else:
						cum.append(0.0)
					pts.append(p0)
					frs.append(d0)
				var run0 := k0
				k0 = k1 + 1
				if pts.size() < 2:
					continue
				var total: float = cum[cum.size() - 1]
				var nb := maxi(1, int(round(total / BAY_LEN)))
				var step := total / float(nb)
				var seg := 0
				var last_niche := -10
				for kb in nb:
					var sv := step * (float(kb) + 0.5)
					while seg < cum.size() - 2 and cum[seg + 1] < sv:
						seg += 1
					var t := clampf((sv - cum[seg]) / maxf(cum[seg + 1] - cum[seg], 1e-4), 0.0, 1.0)
					var p: Vector3 = pts[seg].lerp(pts[seg + 1], t)
					var tang: Vector3 = pts[seg + 1] - pts[seg]
					tang.y = 0.0
					var fwv: Vector3 = tang.normalized()
					var sidev := Vector3(fwv.z, 0.0, -fwv.x)
					var face: float = lerpf(float(frs[seg]["face"]), float(frs[seg + 1]["face"]), t)
					var hw: float = lerpf(float(frs[seg]["hw"]), float(frs[seg + 1]["hw"]), t)
					var foot: float = face + FACE_BULGE
					var bidx := 1000 * zones_seed(zg) + int(sgn) * 300 + kb + k0 * 7
					var near := false
					for cp: Vector3 in clear_pts:
						if Vector2(cp.x - p.x, cp.z - p.z).length() < KEEP_CLEAR_R:
							near = true
					if near:
						continue
					var tow: Vector3 = -sidev * sgn
					if in_other.call([p, p + fwv * 2.15, p - fwv * 2.15, p + tow * FACE_BULGE]):
						continue
					var zf: Vector3 = -sidev * sgn
					var xf: Vector3 = fwv * sgn
					var jit := (_hash(bidx, int(sgn), 1) - 0.5) * deg_to_rad(6.0)
					var b := Basis(xf, Vector3.UP, zf).rotated(Vector3.UP, jit)
					var niche := kb - last_niche >= 2 \
						and _hash(bidx, int(sgn), 2) < 1.0 / float(NICHE_EVERY)
					if niche:
						last_niche = kb
					zone_mods += 1
					var tag := "%d" % zone_mods
					var wkey := ("tall_niche" if niche else "tall_bay") if hall \
						else ("niche" if niche else "bay")
					emit_g.call(zg, "g2perete_" + tag, wkey, p, b, "none")
					emit_body_g.call(zg, "g2zid_" + tag,
						p + zf * (FACE_BULGE - ZID_SIZE.z * 0.5)
						+ Vector3.UP * (ZID_SIZE.y * 0.5 - 1.0), Basis(xf, Vector3.UP, zf))
					# La intrarea in tub (dupa fatada veche pastrata) capatul primei
					# cutii sta in calea traficului: deflector rotit spre exterior, ca
					# la gura F3 (ProbeRace: o ejectare la 0.657 cu 39 m/s).
					if kb == 0 and int(z.get("head", 0)) > 0 and run0 == int(z["head"]):
						var up_end: Vector3 = p - fwv * (BAY_LEN * 0.5)
						var ddir: Vector3 = (-fwv * cos(DEFLECT_ANGLE) - zf * sin(DEFLECT_ANGLE)).normalized()
						var dn: Vector3 = ddir.cross(Vector3.UP)
						var dx := ddir
						if dn.dot(zf) < 0.0:
							dx = -ddir
							dn = dx.cross(Vector3.UP)
						emit_body_g.call(zg, "g2zid_gura_" + tag,
							up_end + ddir * (ZID_SIZE.x * 0.5 - 0.3) + dn * (FACE_BULGE - ZID_SIZE.z * 0.5)
							+ Vector3.UP * (ZID_SIZE.y * 0.5 - 1.0), Basis(dx, Vector3.UP, dn))
					var vb := Basis(b.x, b.y, b.z * (foot / VAULT_REF_SPAN))
					emit_g.call(zg, "g2bolta_" + tag, "vault_hall" if hall else "vault", p, vb, "none")
					if niche:
						emit_g.call(zg, "g2ulcior_" + tag, "pot",
							p + b.y * NICHE_SILL_Y + b.z * NICHE_SILL_Z,
							Basis(Vector3.UP, _hash(bidx, int(sgn), 3) * TAU), "none")
					# Bolovani pe acostament, intre fata si marginea drumului.
					var avail := foot - hw
					var nbo := 1 + int(_hash(bidx, int(sgn), 4) * 2.99)
					for kk in nbo:
						var hk := _hash(bidx * 7 + kk, int(sgn), 5)
						var hz := _hash(bidx * 7 + kk, int(sgn), 6)
						var key := "boulder_c" if kk == 0 else ("boulder_b" if hk > 0.5 else "boulder_a")
						var rad := {"boulder_a": 0.25, "boulder_b": 0.45, "boulder_c": 0.65}[key] as float
						var zmax := avail - 0.5 - rad
						if zmax < 0.45 + rad * 0.5:
							continue
						var zz := 0.45 + rad * 0.6 + (zmax - 0.45 - rad * 0.6) * hz if kk > 0 \
							else 0.45 + rad * 0.5
						var bp: Vector3 = p + b.x * ((hk - 0.5) * (BAY_LEN - 0.8)) + b.z * zz
						var bb := Basis(Vector3.UP, _hash(bidx, kk, 7) * TAU) \
							.scaled(Vector3.ONE * (0.85 + 0.3 * _hash(bidx, kk, 8)))
						emit_g.call(zg, "g2bolovan_%s_%d" % [tag, kk], key, bp, bb, "none")
					# Ce acopera modulul: esantioanele de linie la <= 2.6 m de el.
					for fr: Dictionary in frs:
						var fp: Vector3 = (fr["c"] as Vector3) \
							+ (fr["side"] as Vector3) * (float(fr["face"]) + FACE_BULGE) * sgn
						if Vector2(fp.x - p.x, fp.z - p.z).length() <= 2.6:
							covered["%d:%d" % [int(sgn), zi0 + int(fr["k"])]] = float(fr["face"])
		# Piesele vechi: scoase doar unde sunt acoperite. Grohotisul oriunde
		# pe portiunea acoperita; restul doar la/in spatele fetei (-1 m).
		var before := drops.size()
		for ch in zdm.get_children():
			if not ch is Node3D:
				continue
			var nm := String(ch.name)
			if nm.ends_with("_col") or nm.ends_with("_bump"):
				continue
			var droppable := false
			for dp: String in z["drop"]:
				if nm.begins_with(dp):
					droppable = true
			var hide_inside := false
			for hp: String in HIDE_IF_INSIDE:
				if nm.begins_with(hp):
					hide_inside = true
			var torch := nm.begins_with("torta") or nm.begins_with("foc") \
				or nm.begins_with("flacara")
			if not (droppable or hide_inside or torch):
				continue
			var gp := (ch as Node3D).global_position
			var bi := -1
			var bd := INF
			for i in range(maxi(0, zi0 - 3), mini(rr.baked.size(), zi0 + (zl["ceil"] as Array).size() + 3)):
				var dd := Vector2(rr.baked[i].x - gp.x, rr.baked[i].z - gp.z).length()
				if dd < bd:
					bd = dd
					bi = i
			# Piesa e mai aproape de alta ruta: nu e a zonei asteia.
			var other_closer := false
			for orr in zother:
				for q: Vector3 in orr.baked:
					if Vector2(q.x - gp.x, q.z - gp.z).length() < bd - 0.5:
						other_closer = true
						break
			if other_closer or bi < 0:
				continue
			var fd: Dictionary = zframe.call(bi)
			var lat: float = (gp - (fd["c"] as Vector3)).dot(fd["side"] as Vector3)
			var sg := 1 if lat >= 0.0 else -1
			var key2 := "%d:%d" % [sg, bi]
			var in_head := bi - zi0 < int(z.get("head", 0)) + 1
			var head_drop := false
			for hp2: String in z.get("head_drop", []):
				if nm.begins_with(hp2):
					head_drop = true
			if in_head and head_drop:
				drops.append("%s %s" % [zg, nm])
				continue
			if not covered.has(key2):
				continue
			var face2: float = covered[key2]
			if torch:
				if absf(lat) > face2 - TORCH_MIN_GAP:
					var c2: Vector3 = fd["c"]
					var dir := Vector3(gp.x - c2.x, 0.0, gp.z - c2.z).normalized()
					var np := Vector3(c2.x, gp.y, c2.z) + dir * (face2 - TORCH_MIN_GAP)
					moves.append("%s %s %.4f %.4f %.4f" % [zg, nm, np.x, np.y, np.z])
				continue
			if (droppable and (nm.begins_with(DEBRIS) or absf(lat) >= face2 - 1.0)) \
					or (hide_inside and absf(lat) > face2 - 0.3):
				drops.append("%s %s" % [zg, nm])
		if true:
			# Stalpii: pe talpa coloanei vechi, aceeasi orientare, Y neschimbat.
			# (si poarta de la capatul gurii: coloanele ei erau aceleasi prisme)
			for ch in zdm.get_children():
				if not ch is Node3D:
					continue
				var nm := String(ch.name)
				# corpurile de coliziune facute la incarcare (`*_col`) nu sunt piese
				if nm.ends_with("_col") or nm.ends_with("_bump"):
					continue
				var is_col := false
				for pf: String in PILLAR_FROM:
					if nm.begins_with(pf):
						is_col = true
				var plain := false
				for pf: String in DROP_PLAIN:
					if nm.begins_with(pf):
						plain = true
				if plain:
					drops.append("%s %s" % [zg, nm])
					continue
				if not is_col:
					continue
				var ob: Basis = (ch as Node3D).global_transform.basis
				var k := COLUMN_HALF * ob.x.length() / PILLAR_HALF
				var pb := Basis(ob.x.normalized() * k, Vector3.UP, ob.z.normalized() * k)
				pillars += 1
				emit_g.call(zg, "g2stalp_%d" % pillars, "pillar_hall",
					(ch as Node3D).global_position, pb, "hull")
				drops.append("%s %s" % [zg, nm])
			# Nervurile: la fractia fiecarei arcade vechi, pe fiecare parte unde
			# zona are perete (linia masurata), ca bolta: piciorul pe fata+bulge.
			var zm: int = (zl["ceil"] as Array).size()
			for gname: String in (RIB_GROUPS if hall else []):
				var gdm := track.get_node("DecorManual/" + gname)
				for ch in gdm.get_children():
					if not ch is Node3D:
						continue
					var nm := String(ch.name)
					if nm.ends_with("_col") or nm.ends_with("_bump"):
						continue
					var is_arch := false
					for pf: String in RIB_FROM:
						if nm.begins_with(pf):
							is_arch = true
					if not is_arch:
						continue
					var gp := (ch as Node3D).global_position
					var bi := -1
					var bd := INF
					for i in range(zi0, zi0 + zm):
						var dd := Vector2(rr.baked[i].x - gp.x, rr.baked[i].z - gp.z).length()
						if dd < bd:
							bd = dd
							bi = i
					if bi < 0 or bd > 6.0:
						continue
					var fd: Dictionary = zframe.call(bi)
					for sgn: float in [-1.0, 1.0]:
						var dl: Array = zone_line.get(int(sgn), [])
						var face := -1.0
						for dk in [0, -1, 1, -2, 2, -3, 3]:
							var kk: int = bi - zi0 + dk
							if kk >= 0 and kk < dl.size() and float(dl[kk]) > 0.0:
								face = float(dl[kk])
								break
						if face < 0.0:
							continue
						var foot: float = face + FACE_BULGE
						var sidev: Vector3 = fd["side"]
						var zf: Vector3 = -sidev * sgn
						var xf: Vector3 = (fd["fw"] as Vector3) * sgn
						var rp: Vector3 = (fd["c"] as Vector3) + sidev * foot * sgn
						ribs += 1
						emit_g.call(zg, "g2nerva_%d" % ribs, "rib_hall", rp,
							Basis(xf, Vector3.UP, zf * (foot / VAULT_REF_SPAN)), "none")
					drops.append("%s %s" % [gname, nm])
		print("  %s: %d piese vechi scoase" % [zg, drops.size() - before])

	# Placa de roca pe piesele vechi ramase (apply schimba doar modelul, si doar
	# la instantele `hall_alcove`; ce e in lista de scoase dispare oricum).
	var reskin := PackedStringArray()
	for gname: String in RESKIN_GROUPS:
		for ch in track.get_node("DecorManual/" + gname).get_children():
			var nm := String(ch.name)
			if nm.ends_with("_col") or nm.ends_with("_bump") or not ch is Node3D:
				continue
			for pf: String in RESKIN:
				if nm.begins_with(pf):
					reskin.append("%s %s" % [gname, nm])
					break
	var fr2 := FileAccess.open(RESKIN_OUT, FileAccess.WRITE)
	fr2.store_string("\n".join(reskin))
	fr2.close()
	print("grota v2: %d piese vechi candidate la placa de roca" % reskin.size())

	for dn: Array in DROP_NAMED:
		drops.append("%s %s" % [dn[0], dn[1]])
	var fd2 := FileAccess.open(DROP_OUT, FileAccess.WRITE)
	fd2.store_string("\n".join(drops))
	fd2.close()

	var fa := FileAccess.open(OUT, FileAccess.WRITE)
	fa.store_string("\n".join(lines))
	fa.close()
	var fm := FileAccess.open("res://tools/_capp_grota_v2_moves.txt", FileAccess.WRITE)
	fm.store_string("\n".join(moves))
	fm.close()
	print("grota v2: F3 %d module, zone %d module, %d stalpi, %d nervuri, %d torte mutate, %d scoase -> %s"
		% [counter, zone_mods, pillars, ribs, moves.size(), drops.size(), OUT])
	get_tree().quit()
