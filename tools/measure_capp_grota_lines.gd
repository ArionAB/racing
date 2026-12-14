extends Node
## Grota v2, runda 4: masoara linia peretilor VECHI din gura, sali si ocol,
## inainte ca `apply_capp_grota_v2.py` sa-i scoata. Rezultatul
## (`tools/_capp_grota_v2_lines.json`) e citit de `gen_capp_grota_v2.gd`, care
## pune fata peretelui nou pe aceeasi linie: spatiul de condus si coliziunea
## raman unde le stiu masinile (AI-ul, sondele de banda), se schimba piatra.
##
## Pe fiecare punct al axei, pe fiecare parte: raze laterale la 0.6 / 1.5 /
## 3.0 / 5.0 m deasupra drumului, prima lovitura intr-un corp de PERETE
## (prefixele din WALL_PREFIX; coloanele, soclurile, lumanarile si grohotisul
## din fata se sar). Distanta = minimul pe inaltimi. Plus tavanul: raza in sus.
##
## Rulare (o data, pe scena cu peretii vechi):
##   godot --headless --path . res://tools/MeasureCappGrotaLines.tscn
const OUT := "res://tools/_capp_grota_v2_lines.json"
const ZONES := [
	{"group": "F1_Gura", "route": 0, "f0": 0.6577, "f1": 0.6846},
	{"group": "F2_Sala1", "route": 0, "f0": 0.6846, "f1": 0.7143},
	{"group": "F4_Sala2", "route": 0, "f0": 0.7383, "f1": 0.7660},
	{"group": "F5_Ocol", "route": 1, "f0": 0.0, "f1": 1.0},
]
const WALL_PREFIX := ["perete", "poala", "firida", "toc", "alcova", "usapinch"]
const CEIL_PREFIX := ["tavan", "fronton"]
const HEIGHTS := [0.6, 1.5, 3.0, 5.0]
const REACH := 30.0


func _starts(nm: String, pre: Array) -> bool:
	for p: String in pre:
		if nm.begins_with(p):
			return true
	return false


func _cast(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, pre: Array) -> float:
	var excl: Array[RID] = []
	for _k in 64:
		var q := PhysicsRayQueryParameters3D.create(a, b)
		q.exclude = excl
		q.hit_back_faces = false
		var h := space.intersect_ray(q)
		if h.is_empty():
			return -1.0
		var o: Object = h["collider"]
		var nm := String((o as Node).name) if o is Node else ""
		if _starts(nm, pre):
			return (h["position"] as Vector3).distance_to(a)
		excl.append(h["rid"])
	return -1.0


func _ready() -> void:
	await get_tree().process_frame
	var track := (load("res://scenes/tracks/Track13.tscn") as PackedScene).instantiate() as Track
	add_child(track)
	for _i in 30:
		await get_tree().physics_frame
	var space := get_viewport().world_3d.direct_space_state
	var out := {}
	for z: Dictionary in ZONES:
		var r = track.routes[int(z["route"])]
		var n: int = r.count()
		var i0 := int(round(float(z["f0"]) * n))
		var i1 := mini(int(round(float(z["f1"]) * n)), r.baked.size() - 1)
		var sides := {"1": [], "-1": []}
		var ceil := []
		for i in range(i0, i1 + 1):
			var c: Vector3 = r.baked[i]
			var fw: Vector3 = r.baked[mini(i + 1, r.baked.size() - 1)] - r.baked[maxi(i - 1, 0)]
			fw.y = 0.0
			fw = fw.normalized()
			var side := Vector3(fw.z, 0.0, -fw.x)
			for sgn: int in [1, -1]:
				var best := INF
				for h: float in HEIGHTS:
					var a := c + Vector3.UP * h
					var d := _cast(space, a, a + side * float(sgn) * REACH, WALL_PREFIX)
					if d > 0.0:
						best = minf(best, d)
				(sides[str(sgn)] as Array).append(best if best < INF else -1.0)
			var a2 := c + Vector3.UP * 2.0
			var dc := _cast(space, a2, a2 + Vector3.UP * 40.0, CEIL_PREFIX)
			ceil.append(dc + 2.0 if dc > 0.0 else -1.0)
		out[z["group"]] = {"route": z["route"], "i0": i0, "i1": i1, "n": n,
			"sides": sides, "ceil": ceil}
		print("%s: route %d, i %d..%d" % [z["group"], z["route"], i0, i1])
	var fa := FileAccess.open(OUT, FileAccess.WRITE)
	fa.store_string(JSON.stringify(out, "  "))
	fa.close()
	get_tree().quit()
