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
	var raw := Input.get_action_raw_strength("steer_stick_left") \
		- Input.get_action_raw_strength("steer_stick_right")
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
	return past_deadzone(Input.get_action_raw_strength(action), trigger_deadzone)

func _raw_steer() -> float:
	# get_axis(negativ, pozitiv): steer_left da +1 = viraj stanga.
	var steer := Input.get_axis("steer_right", "steer_left")
	if absf(GameState.touch_steer) > 0.0:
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
	if gas > 0.0 and gas < 1.0 and (GameState.touch_turbo or is_drift_pressed()):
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
	if GameState.touch_brake:
		return -1.0
	if GameState.touch_gas:
		return 1.0
	# TURBO implica gaz: altfel ai arde bara stand pe loc, iar TURBO si ^ nu
	# pot fi tinute simultan cu acelasi deget mare.
	if GameState.touch_turbo:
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
	return Input.is_action_pressed("drift") or GameState.touch_drift

func is_turbo_pressed() -> bool:
	return Input.is_action_pressed("turbo") or GameState.touch_turbo
