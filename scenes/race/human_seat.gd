class_name HumanSeat
extends RefCounted
## Un om din cursa: ce masina si ce sofer are si de unde isi citeste comenzile.
##
## `GameState.human_seats` gol inseamna UN om, ca intotdeauna: masina si soferul
## din garaj, orice tasta, orice maneta, touch-ul. Locurile se folosesc doar
## cand sunt mai multi oameni (split-screen), iar atunci fiecare are sursa lui:
## altfel o singura maneta ar conduce toate masinile.

## Index in `GameState.CAR_DATA`.
var car: int = 0
## Index in `GameState.DRIVER_DATA`.
var driver: int = 0
## Maneta omului: numarul dispozitivului, `PlayerController.ANY_PAD` (oricare)
## sau `PlayerController.NO_PAD` (niciuna: doar tastatura).
var pad: int = PlayerController.ANY_PAD
## Asculta si tastatura.
var keyboard: bool = true
## Asculta si butoanele de pe ecran.
var touch: bool = true


static func make(car_index: int, driver_index: int, pad_id: int, with_keyboard: bool,
		with_touch: bool = false) -> HumanSeat:
	var seat := HumanSeat.new()
	seat.car = car_index
	seat.driver = driver_index
	seat.pad = pad_id
	seat.keyboard = with_keyboard
	seat.touch = with_touch
	return seat
