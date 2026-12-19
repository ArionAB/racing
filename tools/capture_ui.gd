extends Node
## CaptureUi — poza unui ecran de meniu, pentru comparatia cu macheta
## (docs/ui_redesign/). Ruleaza CU FEREASTRA (randarea nu merge headless):
##
##   Godot --path . --resolution 1440x720 res://tools/CaptureUi.tscn -- \
##       --screen=main|quick|cup|career|career_sheet --out=C:/cale/poza.png \
##       [--locale=de] [--mobile] [--demo] [--cup=1] [--world=1]
##
## --mobile  meniul ca pe telefon (fara QUIT), ca in macheta.
## --demo    cariera cu medalii (cam 30 de puncte), ca macheta; altfel save gol.
## --cup=N   pagina cupei N (0..3); --world=N pagina lumii N.
## --track=ID  pista aleasa la deschiderea QUICK RACE (ex. kyoto, ca macheta).
## --scroll=PX derularea grilei QUICK RACE (dupa deschidere).
## --ai=N    nivelul adversarilor (0 BRONZE, 1 SILVER, 2 GOLD), ca in macheta.
## --players=N  PLAYERS din QUICK RACE (1 sau 2).
## Setarile si cariera merg intr-un folder temporar (ProbeTmp), nu in save-ul real.

const ProbeTmp := preload("res://tools/probe_tmp.gd")
const MENU := "res://scenes/main_menu/main_menu.gd"

class MobileMenu extends "res://scenes/main_menu/main_menu.gd":
	var mobile := false
	func _has_platform_feature(tag: String) -> bool:
		if tag == "mobile":
			return mobile
		return super(tag)

var _tmp := ""
var _real_settings := ""
var _real_career := ""


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_tmp = ProbeTmp.make("capture_ui")
	_real_settings = GameState.settings_path
	_real_career = Career.save_path
	GameState.settings_path = _tmp + "settings.cfg"
	Career.save_path = _tmp + "career.cfg"
	WorldCupSave.path_override = _tmp + WorldCupSave.FILE_NAME
	Career.load_progress()
	# Invitatia la turul ghidat ar acoperi meniul in captura.
	GameState.tutorial_done = true
	if args.has("locale"):
		Localization.set_locale(String(args["locale"]))
	if args.has("demo"):
		_seed_demo()
	if args.has("cupsave"):
		var cup := GameState.WORLD_CUPS[0] as WorldCup
		var pts: Array[int] = [11, 13, 4]
		var rivals: Array[int] = [1, 2]
		WorldCupSave.store(cup, GameState.ai_level, 2, pts, rivals, 0)
	if args.has("cup"):
		GameState.champ_cup = GameState.WORLD_CUPS[int(args["cup"])]

	var menu := MobileMenu.new()
	menu.mobile = args.has("mobile")
	add_child(menu)
	await get_tree().process_frame
	var screen := String(args.get("screen", "main"))
	if args.has("ai"):
		GameState.ai_level = int(args["ai"])
	if args.has("players"):
		GameState.quick_race_players = int(args["players"])
	if args.has("track"):
		GameState.selected_track = TrackInfo.index_of_id(StringName(args["track"]))
	match screen:
		"quick":
			var quick := _find(menu, "TrackSelectPanel")
			menu.call("_show_panel", quick)
			if args.has("scroll"):
				for i in 4:
					await get_tree().process_frame
				(quick.find_child("TrackScroll", true, false) as ScrollContainer).scroll_vertical \
					= int(args["scroll"])
		"cup":
			menu.call("_show_panel", _find(menu, "WorldCupPanel"))
		"career", "career_sheet":
			var career := _find(menu, "CareerPanel")
			if args.has("world"):
				career.call("show_world", int(args["world"]))
			menu.call("_show_panel", career)
			if screen == "career_sheet":
				await get_tree().process_frame
				career.call("_open_sheet", &"monument_valley")
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var out := String(args.get("out", "user://capture_ui.png"))
	img.save_png(out)
	print("capture_ui: %s %dx%d -> %s" % [screen, img.get_width(), img.get_height(), out])
	_cleanup()
	get_tree().quit()


func _find(root: Node, cls: String) -> Node:
	for n in root.find_children("*", cls, true, false):
		return n
	for n in root.get_children():
		if n.get_script() != null and (n.get_script() as Script).get_global_name() == cls:
			return n
	return null


## Cam ce arata macheta: multe aururi, cateva arginturi si bronzuri.
func _seed_demo() -> void:
	var medals := [3, 3, 3, 2, 3, 3, 1, 3, 2, 3, 1]
	var i := 0
	for world in Career.worlds():
		for id in world.tracks:
			if i < medals.size():
				Career.set_race_medal(id, medals[i])
				if i % 3 == 0:
					Career.set_bonus(id)
			i += 1


func _cleanup() -> void:
	GameState.settings_path = _real_settings
	Career.save_path = _real_career
	WorldCupSave.path_override = ""
	ProbeTmp.remove(_tmp)


func _exit_tree() -> void:
	if _tmp != "":
		_cleanup()
		_tmp = ""
