class_name PlayerController
extends CarController
## Tastatura, maneta (gamepad) si starea touch din GameState.
##
## Doua feluri de comenzi, tratate diferit:
##   - DIGITALE (taste, crucea manetei, butoanele touch) dau -1/0/+1: volanul
##     trece prin rampa de mai jos, altfel o atingere smuceste masina;
##   - ANALOGICE (stick-ul si triggerele manetei) dau orice valoare intre 0 si
##     1: mana le netezeste singura, deci trec direct, doar cu zona moarta.
## Fara maneta atinsa, comenzile sunt bit cu bit cele de dinainte de gamepad
## (ProbeGamepad, contractul E).
##
## SURSA comenzilor (`pad`, `keyboard`, `touch`). Implicit omul asculta de
## oriunde: orice tasta, orice maneta, touch-ul — asa e cu un singur om, iar
## atunci se citesc actiunile din InputMap, ca inainte. Cu mai multi oameni
## fiecare primeste sursa LUI (`HumanSeat`): actiunile din InputMap asculta de
## toate dispozitivele deodata, deci aici se citesc pe dispozitiv, dupa aceleasi
## legaturi din `project.godot` (un buton remapat ramane remapat pentru toti).

## Orice maneta conectata.
const ANY_PAD := -1
## Nicio maneta: omul acesta conduce doar din tastatura.
const NO_PAD := -2

## Maneta de la care asculta: numarul dispozitivului, ANY_PAD sau NO_PAD.
var pad: int = ANY_PAD
## Asculta si tastatura.
var keyboard: bool = true
## Asculta si butoanele de pe ecran (`GameState.touch_*`).
var touch: bool = true
## Tastele omului, pe tastatura impartita: actiune -> lista de taste, fiecare un
## `Vector2i(tasta fizica, partea tastaturii)` (vezi KEYS_P1 / KEYS_P2). Gol =
## toate tastele legate in InputMap (WASD si sagetile deodata), ca la un om.
var keys: Dictionary = {}

## Tastatura impartita (tastele alese de dezvoltator, 18 dec 2026). Shift si
## Ctrl exista de doua ori pe tastatura, iar aici partea conteaza: Shift STANG e
## driftul lui P1, Shift DREPT al lui P2. Sunt taste modificatoare cu rost: o
## tastatura obisnuita „pierde" a treia sau a patra litera apasata deodata
## (ghosting), dar modificatoarele trec mereu.
const KEYS_P1 := {
	&"accelerate": [Vector2i(KEY_W, KEY_LOCATION_UNSPECIFIED)],
	&"brake": [Vector2i(KEY_S, KEY_LOCATION_UNSPECIFIED)],
	&"steer_left": [Vector2i(KEY_A, KEY_LOCATION_UNSPECIFIED)],
	&"steer_right": [Vector2i(KEY_D, KEY_LOCATION_UNSPECIFIED)],
	&"drift": [Vector2i(KEY_SHIFT, KEY_LOCATION_LEFT)],
	&"turbo": [Vector2i(KEY_SPACE, KEY_LOCATION_UNSPECIFIED)],
	&"reset": [Vector2i(KEY_R, KEY_LOCATION_UNSPECIFIED)],
}
const KEYS_P2 := {
	&"accelerate": [Vector2i(KEY_UP, KEY_LOCATION_UNSPECIFIED)],
	&"brake": [Vector2i(KEY_DOWN, KEY_LOCATION_UNSPECIFIED)],
	&"steer_left": [Vector2i(KEY_LEFT, KEY_LOCATION_UNSPECIFIED)],
	&"steer_right": [Vector2i(KEY_RIGHT, KEY_LOCATION_UNSPECIFIED)],
	&"drift": [Vector2i(KEY_SHIFT, KEY_LOCATION_RIGHT)],
	&"turbo": [Vector2i(KEY_CTRL, KEY_LOCATION_RIGHT)],
	&"reset": [Vector2i(KEY_BACKSPACE, KEY_LOCATION_UNSPECIFIED)],
}

## Tastele tinute acum, cu partea lor: `Vector2i(tasta fizica, parte)` -> true.
## `Input` stie doar ca „un Shift" e apasat, nu care; partea vine numai in
## eveniment, deci omul cu taste proprii si le urmareste singur.
var _keys_down: Dictionary = {}

## Cat dureaza pana volanul ajunge de la 0 la 1 cand apesi (tasta/buton).
## Un buton da -1/0/+1: fara netezire, o atingere smuceste masina.
@export var steer_ramp_in: float = 0.10
## Cat dureaza eliberarea (0 sau spre centru): putin mai repede decat intrarea.
@export var steer_ramp_out: float = 0.06
## Dezactivat = volanul brut (sondele si comparatiile A/B).
@export var steer_smoothing: bool = true

## Zona moarta a stick-ului: sub ea, stick-ul conteaza drept centrat. Un stick
## lasat liber nu se intoarce exact la zero (uzura, arcul), iar fara zona moarta
## masina ar trage usor intr-o parte. De la marginea zonei pana la capat,
## valoarea se intinde iar pe 0..1, ca virajul sa porneasca lin, nu cu un salt.
@export_range(0.0, 0.9, 0.01) var stick_deadzone: float = 0.2
## Curba stick-ului: 1 = liniar, peste 1 = mai fin in jurul centrului (corectii
## mici pe dreapta), cu virajul plin tot la capat.
@export_range(0.5, 3.0, 0.05) var stick_curve: float = 1.0
## Zona moarta a triggerelor (gaz / frana). Mai mica decat a stick-ului: un
## trigger se intoarce curat la zero, dar un deget sprijinit pe el apasa putin.
@export_range(0.0, 0.9, 0.01) var trigger_deadzone: float = 0.1

var _steer_out: float = 0.0

## Netezeste volanul DIGITAL (butoane/taste dau -1/0/+1): intra in ~0.1 s,
## iese putin mai repede, iar la inversarea sensului trece prin zero IMEDIAT
## (altfel ar fi inertie: ai da dreapta si masina ar mai vira stanga o clipa).
func update(delta: float) -> void:
	var target := _raw_steer()
	if not steer_smoothing:
		_steer_out = target
		return
	if target != 0.0 and _steer_out != 0.0 and signf(target) != signf(_steer_out):
		_steer_out = 0.0
	var rate := 1.0 / maxf(steer_ramp_in, 0.001)
	if absf(target) < absf(_steer_out):
		rate = 1.0 / maxf(steer_ramp_out, 0.001)
	_steer_out = move_toward(_steer_out, target, rate * delta)

func get_steer() -> float:
	# Castiga comanda mai apasata: stick-ul trece direct (fara rampa), tastele
	# si crucea raman pe valoarea netezita. Cu stick-ul liber, `stick` e 0 si
	# rezultatul e exact `_steer_out`.
	var stick := _stick_steer()
	return stick if absf(stick) > absf(_steer_out) else _steer_out

## Stick-ul stang, cu zona moarta si curba. +1 = stanga, ca la `_raw_steer`.
func _stick_steer() -> float:
	var raw := _strength(&"steer_stick_left") - _strength(&"steer_stick_right")
	var amount := past_deadzone(absf(raw), stick_deadzone)
	if amount <= 0.0:
		return 0.0
	amount = pow(amount, stick_curve)
	return clampf(signf(raw) * amount * GameState.steer_sensitivity, -1.0, 1.0)

## Apasarea unei comenzi (0..1) dincolo de zona moarta, reintinsa pe 0..1.
## O tasta sau un buton dau exact 1.
static func past_deadzone(raw: float, deadzone: float) -> float:
	if raw <= deadzone:
		return 0.0
	return minf((raw - deadzone) / maxf(1.0 - deadzone, 0.001), 1.0)

## Gazul sau frana: tasta = 1, triggerul = cat e apasat.
func _pedal(action: StringName) -> float:
	return past_deadzone(_strength(action), trigger_deadzone)


## True cand omul asculta de oriunde (un singur om): se citeste InputMap direct.
func _shared_input() -> bool:
	return pad == ANY_PAD and keyboard and keys.is_empty()


func _enter_tree() -> void:
	# Tastele proprii se urmaresc si in pauza: una ridicata cat jocul sta ar
	# ramane altfel „apasata" la reluare. (`update` e chemat de masina, nu de
	# motor, deci controllerul nu conduce in pauza.)
	if not keys.is_empty():
		process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if keys.is_empty():
		return
	var key := event as InputEventKey
	if key == null or key.echo:
		return
	var id := Vector2i(key.physical_keycode, key.location)
	if key.pressed:
		_keys_down[id] = true
	else:
		# La ridicare partea poate lipsi: cade orice varianta a tastei.
		for location in [KEY_LOCATION_UNSPECIFIED, KEY_LOCATION_LEFT, KEY_LOCATION_RIGHT]:
			if location == key.location or key.location == KEY_LOCATION_UNSPECIFIED:
				_keys_down.erase(Vector2i(key.physical_keycode, location))


func _notification(what: int) -> void:
	# Fereastra a pierdut focusul: ridicarile nu mai ajung aici.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_keys_down.clear()


## True daca tasta `spec` din `keys` e tinuta. Fara parte ceruta, oricare.
func _spec_down(spec: Vector2i) -> bool:
	if spec.y != KEY_LOCATION_UNSPECIFIED:
		return _keys_down.has(spec)
	return _keys_down.has(spec) or _keys_down.has(Vector2i(spec.x, KEY_LOCATION_LEFT)) \
		or _keys_down.has(Vector2i(spec.x, KEY_LOCATION_RIGHT))


func _spec_matches(spec: Vector2i, key: InputEventKey) -> bool:
	return key.physical_keycode == spec.x \
		and (spec.y == KEY_LOCATION_UNSPECIFIED or key.location == spec.y)


## True daca evenimentul e RESET-ul omului acestuia: tasta lui, maneta lui.
func is_reset_event(event: InputEvent) -> bool:
	if not listens_to(event):
		return false
	var key := event as InputEventKey
	if key != null and not keys.is_empty():
		if not key.pressed or key.echo:
			return false
		for spec: Vector2i in keys.get(&"reset", []):
			if _spec_matches(spec, key):
				return true
		return false
	return event.is_action_pressed("reset")


## True daca evenimentul vine de la sursa omului acestuia (RESET, pauza).
func listens_to(event: InputEvent) -> bool:
	if event is InputEventKey:
		if not keyboard or keys.is_empty():
			return keyboard
		for action: StringName in keys:
			for spec: Vector2i in keys[action]:
				if _spec_matches(spec, event as InputEventKey):
					return true
		return false
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return pad == ANY_PAD or event.device == pad
	return touch


## Cat de apasata e actiunea (0..1), fara zona moarta a actiunii.
func _strength(action: StringName) -> float:
	if _shared_input():
		return Input.get_action_raw_strength(action)
	return _own_strength(action)


func _held(action: StringName) -> bool:
	if _shared_input():
		return Input.is_action_pressed(action)
	return _own_strength(action) >= 0.5


## Actiunea citita NUMAI de la sursa omului: legaturile ei din InputMap, luate
## pe rand si intrebate pe dispozitivul lui.
func _own_strength(action: StringName) -> float:
	var best := 0.0
	if keyboard and not keys.is_empty():
		for spec: Vector2i in keys.get(action, []):
			if _spec_down(spec):
				best = 1.0
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			if keyboard and keys.is_empty() and _key_down(event as InputEventKey):
				best = 1.0
		elif event is InputEventJoypadButton:
			for id in _pads():
				if Input.is_joy_button_pressed(id, (event as InputEventJoypadButton).button_index):
					best = 1.0
		elif event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			for id in _pads():
				var value := Input.get_joy_axis(id, motion.axis)
				# Legatura spune si SENSUL axei (stick stanga = valori negative).
				if value * motion.axis_value > 0.0:
					best = maxf(best, absf(value))
	return best


func _pads() -> Array[int]:
	if pad >= 0:
		return [pad]
	if pad == ANY_PAD:
		return Input.get_connected_joypads()
	return []


static func _key_down(key: InputEventKey) -> bool:
	if key.physical_keycode != KEY_NONE:
		return Input.is_physical_key_pressed(key.physical_keycode)
	return Input.is_key_pressed(key.keycode)

func _raw_steer() -> float:
	# get_axis(negativ, pozitiv): steer_left da +1 = viraj stanga.
	var steer := Input.get_axis("steer_right", "steer_left") if _shared_input() \
		else _own_strength(&"steer_left") - _own_strength(&"steer_right")
	if touch and absf(GameState.touch_steer) > 0.0:
		# Pe ecran -1 inseamna stanga; in fizica stanga e +1 — inversam.
		steer = -GameState.touch_steer
	# Sensibilitatea imblanzeste raspunsul "totul sau nimic" de pe touch.
	return clampf(steer * GameState.steer_sensitivity, -1.0, 1.0)

func get_throttle() -> float:
	# Tastele dau frana / gaz intregi; triggerele manetei, cat sunt apasate
	# (fizica inmulteste forta cu `throttle`, deci jumatate de trigger =
	# jumatate de forta).
	var brake := _pedal("brake")
	if brake > 0.0:
		return -brake
	# TURBO-ul si DRIFT-ul de pe touch, si DRIFT-ul de oriunde, cer gaz intreg
	# (vezi mai jos). Regula bate un trigger apasat pe jumatate: altfel gazul
	# ar sari de la 10% la 100% in clipa in care ridici degetul de pe trigger.
	var gas := _pedal("accelerate")
	if gas > 0.0 and gas < 1.0 and (_touch(GameState.touch_turbo) or is_drift_pressed()):
		return 1.0
	if gas > 0.0:
		return gas
	# Touch: acceleratie EXPLICITA, pe butonul ^ din dreapta-jos (decizia
	# dezvoltatorului, oct 2026, dupa primul test pe iPhone). Inainte mergea pe
	# auto-accelerate — orice deget pe ecran insemna gaz — dar atunci butonul
	# din mockup n-ar fi facut nimic: mergeai la fel si fara sa-l atingi.
	# Frana BATE gazul: daca tii amandoua (degetul mare pe granita), vrei sa
	# incetinesti. `throttle < 0` franeaza cat mergi inainte si devine
	# marsarier cand aproape ai oprit — o singura comanda pentru amandoua.
	if _touch(GameState.touch_brake):
		return -1.0
	if _touch(GameState.touch_gas):
		return 1.0
	# TURBO implica gaz: altfel ai arde bara stand pe loc, iar TURBO si ^ nu
	# pot fi tinute simultan cu acelasi deget mare.
	if _touch(GameState.touch_turbo):
		return 1.0
	# DRIFT implica gaz, din acelasi motiv ca TURBO: pe touch toate butoanele
	# de actiune stau sub degetul mare drept, deci DRIFT nu poate fi tinut
	# odata cu ^. Istoric (oct 2026): implica gaz (#552) -> nu implica, ca sa
	# poti frana in drift (#559) -> DRIFT singur = frana de mana (#578) ->
	# inapoi la gaz (26 oct). Ce s-a schimbat intre timp: driftul tine viteza
	# doar cu gaz (`drift_momentum_keep`, #579), iar AI-ul drifteaza mereu
	# cu gazul apasat. Masurat in ProbeDriftEntry --drift-throttle=, la 85%
	# din vmax dupa 1 s de drift: cu gaz 99% din viteza, pe inertie 27%, cu
	# frana 9% si masina intoarsa cu spatele. Adica pe telefon fiecare drift
	# era o oprire de urgenta cu piruieta, iar AI-ul parea ca „n-are
	# problema". Virajul strans vine acum din maparea CTR (arcul strans), nu
	# din frana; iar cine vrea totusi sa franeze derapand tine v (sau S pe
	# tastatura): frana bate gazul, vezi mai sus. Si pe tastatura la fel, ca
	# testul de pe desktop sa simta exact ce simte telefonul.
	if is_drift_pressed():
		return 1.0
	return 0.0

func is_drift_pressed() -> bool:
	return _held(&"drift") or _touch(GameState.touch_drift)

func is_turbo_pressed() -> bool:
	return _held(&"turbo") or _touch(GameState.touch_turbo)


## Un buton de pe ecran conteaza doar pentru omul care asculta touch-ul.
func _touch(flag: bool) -> bool:
	return touch and flag
