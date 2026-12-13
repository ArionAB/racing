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
const T1: float = 0.7383

## Acostamentul dintre marginea drumului si piciorul peretelui: loc pentru
## bolovani si torte. Fata peretelui se umfla pana la +0.45 m spre drum, deci
## fata ramane la >= SHOULDER - 0.45 de margine.
const SHOULDER: float = 2.2
## Lungimea modulului pe linia peretelui (brief §3: 4.0 m + suprapunere).
const BAY_LEN: float = 4.0
## Bolta e modelata pe semideschiderea de 6 m (creasta la Z +6).
const VAULT_REF_SPAN: float = 6.0
## O nisa din cate module, in medie; doua nise nu stau niciodata alaturi.
const NICHE_EVERY: int = 3
## Pragul nisei, in spatiul piesei (de remasurat pe GLB-ul livrat).
const NICHE_SILL_Y: float = 0.55
const NICHE_SILL_Z: float = -0.35

## Fara perete si fara bolta in dreptul lacasurilor pietrei de moara: acolo
## peretele e chiar lacasul (`millstone_slot`), iar piatra iese din el.
const SLOT_CLEAR: float = 3.2
## O torta care ar ramane la mai putin de atat in fata fetei peretelui se muta
## spre drum (fata se umfla pana la +0.45 m).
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
}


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

	var i0 := int(round(T0 * float(n)))
	var i1 := int(round(T1 * float(n)))
	var counter := 0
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
			var w0: float = float(d0["hw"]) + SHOULDER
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
			var fwv: Vector3 = (fa0["fw"] as Vector3).lerp(fa1["fw"] as Vector3, t).normalized()
			var d := {"fw": fwv, "side": Vector3(fwv.z, 0.0, -fwv.x),
				"hw": lerpf(float(fa0["hw"]), float(fa1["hw"]), t)}
			var w: float = float(d["hw"]) + SHOULDER
			var near_slot := false
			for sl: Vector3 in slots:
				if Vector2(sl.x - p.x, sl.z - p.z).length() < SLOT_CLEAR:
					near_slot = true
			bay_idx += 1
			if near_slot:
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
			emit.call("g2perete_" + tag, "niche" if niche else "bay", p, b, "hull")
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
					"hull" if key == "boulder_c" else "none")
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
		var face: float = float(d["hw"]) + SHOULDER - 0.45
		if bd > face - TORCH_MIN_GAP:
			var c: Vector3 = d["c"]
			var dir := Vector3(tp.x - c.x, 0.0, tp.z - c.z).normalized()
			var np := Vector3(c.x, tp.y, c.z) + dir * (face - TORCH_MIN_GAP)
			moves.append("%s %.4f %.4f %.4f" % [t.name, np.x, np.y, np.z])

	var fa := FileAccess.open(OUT, FileAccess.WRITE)
	fa.store_string("\n".join(lines))
	fa.close()
	var fm := FileAccess.open("res://tools/_capp_grota_v2_moves.txt", FileAccess.WRITE)
	fm.store_string("\n".join(moves))
	fm.close()
	print("grota v2: %d module, %d torte mutate -> %s" % [counter, moves.size(), OUT])
	get_tree().quit()
