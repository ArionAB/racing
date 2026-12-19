class_name RaceView
extends RefCounted
## Vederea unui om de pe ecranul impartit, in afara de primul: camera lui,
## HUD-ul lui de sofer si starea care la primul om sta direct in `Race`
## (contrasens, timpii de tur). Primul om ramane pe membrii lui `Race`
## (`camera`, `hud`, `_wrong_way`...), neschimbati fata de cursa cu un om.

var car: Car
## Slotul masinii in `Race.cars` / `_progress`.
var slot: int = 0
var camera: ChaseCamera
var hud: RaceHUD
var position_watch: Node
var wrong_way: bool = false
var wrong_way_clock: float = 0.0
var lap_start_ms: int = -1
var best_lap_ms: int = -1
