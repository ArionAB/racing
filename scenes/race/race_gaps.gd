class_name RaceGaps
extends RefCounted
## Ecartul fata de jucator la sosire, pentru ecranul de rezultate.
##
## Doua feluri de ecart, cu surse diferite:
##   * masina care a trecut linia INAINTEA jucatorului: diferenta exacta dintre
##     cele doua momente de sosire (negativa);
##   * masina care inca alearga cand jucatorul trece linia: ecartul de pe pista,
##     cum il masoara cronometrajul de curse — de cat timp a trecut jucatorul
##     prin punctul in care se afla ea acum. E o ESTIMARE a intarzierii cu care
##     va trece linia (presupune ca face restul drumului in ritmul jucatorului),
##     dar nu se sprijina pe viteza medie a nimanui: o masina la 40 m in spate pe
##     dreapta de sosire iese la ~1 s, nu la „5% din turul mediu".
##
## Pentru al doilea fel tine urma jucatorului: (progres, ceas) de fiecare data
## cand progresul lui atinge un maxim nou. Mersul inapoi si repunerile nu scriu
## nimic, deci `time_at` raspunde „cand a ajuns PRIMA data aici".

## Ecart necunoscut (masina din spate, fara urma jucatorului).
const UNKNOWN: int = -1

## Pasul urmei, in tururi: ~1000 de puncte pe tur, intre ele se interpoleaza.
const SAMPLE_STEP: float = 0.001

var _totals: PackedFloat64Array = PackedFloat64Array()
var _times: PackedFloat64Array = PackedFloat64Array()


## Chemat in fiecare tick al cursei cu progresul jucatorului (tururi + fractie)
## si ceasul cursei (s).
func record(total: float, clock_s: float) -> void:
	if _totals.is_empty() or total >= _totals[_totals.size() - 1] + SAMPLE_STEP:
		_totals.append(total)
		_times.append(clock_s)


## Sosirea jucatorului: ultimul punct al urmei, pus exact (momentul interpolat al
## trecerii liniei), ca ecartul unei masini lipite de el sa tinda la zero.
func close(total: float, finish_s: float) -> void:
	while not _totals.is_empty() and total <= _totals[_totals.size() - 1]:
		_totals.remove_at(_totals.size() - 1)
		_times.remove_at(_times.size() - 1)
	_totals.append(total)
	_times.append(finish_s)


func sample_count() -> int:
	return _totals.size()


## Ceasul la care jucatorul a ajuns prima data la progresul `total`. In afara
## urmei raspunde capatul cel mai apropiat; -1 daca urma e goala.
func time_at(total: float) -> float:
	var n := _totals.size()
	if n == 0:
		return -1.0
	if total <= _totals[0]:
		return _times[0]
	if total >= _totals[n - 1]:
		return _times[n - 1]
	var hi := _totals.bsearch(total) # primul index cu _totals[hi] >= total
	var lo := hi - 1
	var span := _totals[hi] - _totals[lo]
	var t := (total - _totals[lo]) / span if span > 0.0 else 0.0
	return lerpf(_times[lo], _times[hi], t)


## Ecartul estimat (ms, >= 0) al unei masini aflate la progresul `total` in
## clipa in care jucatorul trece linia la `player_finish_s`. -1 fara urma.
func behind_ms(total: float, player_finish_s: float) -> int:
	var passed := time_at(total)
	if passed < 0.0:
		return UNKNOWN
	return maxi(roundi((player_finish_s - passed) * 1000.0), 0)


## Ecartul exact (ms, cu semn) intre doua sosiri: negativ = inaintea jucatorului.
static func finished_ms(finish_s: float, player_finish_s: float) -> int:
	return roundi((finish_s - player_finish_s) * 1000.0)


## „-2.3", „+4.1", „+1:04.1": zecimi, ca timpii din HUD. Doar cifre si semne,
## deci acelasi text in toate limbile.
static func format(ms: int) -> String:
	var tenths := roundi(absf(float(ms)) / 100.0)
	var gap_sign := "-" if ms < 0 and tenths > 0 else "+"
	@warning_ignore("integer_division")
	var minutes := tenths / 600
	var rest := tenths % 600
	@warning_ignore("integer_division")
	var seconds := rest / 10
	if minutes > 0:
		return "%s%d:%02d.%d" % [gap_sign, minutes, seconds, rest % 10]
	return "%s%d.%d" % [gap_sign, seconds, rest % 10]
