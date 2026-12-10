class_name FitLabel
extends Label
## Eticheta pe un rand care isi micsoreaza fontul pana cand textul (tradus)
## incape in latimea ei, de la `max_font_size` in jos pana la `min_font_size`.
## Meniurile "carte postala" au litere mari in casete fixe, iar germana si
## franceza sunt cu o treime mai lungi decat engleza; elipsa ar taia cuvantul
## (ProbeLocalization, contractul D, o prinde), deci textul se strange.
##
## `clip_text` e pornit ca latimea minima sa nu creasca odata cu textul (altfel
## un cuvant lung ar impinge tot randul afara din ecran); incadrarea de aici
## garanteaza ca nu se taie nimic cat timp `min_font_size` ajunge.

var max_font_size := 32
var min_font_size := 12


func _init() -> void:
	clip_text = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_TRANSLATION_CHANGED:
		fit.call_deferred()
	elif what == NOTIFICATION_DRAW:
		# `text = ...` din cod nu anunta nimic; desenul, da. Reincadrarea se
		# amana (nu se schimba fontul in mijlocul desenului) si se opreste
		# singura: a doua oara marimea e deja cea buna.
		if _wanted_size() != get_theme_font_size("font_size"):
			fit.call_deferred()


## Textul nou + reincadrarea (dupa `text = ...` din cod).
func set_fit_text(value: String) -> void:
	text = value
	fit()


func fit() -> void:
	if not is_inside_tree():
		return
	var fs := _wanted_size()
	if get_theme_font_size("font_size") != fs:
		add_theme_font_size_override("font_size", fs)


func _wanted_size() -> int:
	var font := get_theme_font("font")
	var shown := atr(text)
	var fs := max_font_size
	# Randul nu are voie sa creasca peste inaltimea lui de design: in japoneza
	# Noto sta in lantul fontului si `get_height` ia maximul pe lant, deci la
	# acelasi corp eticheta ar fi cu o treime mai inalta si ar impinge coloana
	# afara din ecran. Corpul scade pana cand randul are inaltimea din engleza.
	var design_h := PostcardStyle.base_height(font, max_font_size)
	while fs > min_font_size and (font.get_height(fs) > design_h + 0.5
			or (size.x > 0.0 and _width(font, shown, fs) > size.x)):
		fs -= 1
	return fs


static func _width(font: Font, shown: String, fs: int) -> float:
	var w := 0.0
	for line in shown.split("\n"):
		w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return w
