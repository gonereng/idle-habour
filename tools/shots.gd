extends SceneTree
## Takes pictures of the game in different states:
##   xvfb-run godot --path . -s tools/shots.gd -- <folder> [day of the simulated game]
## Never touches a real save when run with its own HOME.

var main
var dir := ""


func _init() -> void:
	dir = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func shot(name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir + "/" + name + ".png")


func _run() -> void:
	root.size = Vector2i(608, 1320)
	if load("res://src/main.gd") == null or not load("res://src/main.gd").can_instantiate():
		quit(1)
		return
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	var s = main.sim
	s.s.lang = "en"
	main.Txt.setup("en")
	await shot("0_title")
	main.start_game()
	await create_timer(1.0).timeout
	await shot("1_start")
	main.ui.show_sheet("fish")
	await shot("2_fish_sheet")
	s.s.coins = 500.0
	s.buy("fish")
	s.buy("ware")
	s.buy("plank")
	await create_timer(1.2).timeout
	await shot("21_building")
	s.s.coins = 0.0
	main.ui.show_sheet("grain")
	await shot("3_locked")
	# a town in stage 2
	s.s.res.done = ["nets", "carts", "farming", "second"]
	for g in ["fish", "plank", "grain", "bread"]:
		s.s.goods[g].lv = 30
		s.s.goods[g].car_lv = 28
	s.earn(80000.0)
	s.s.ware = 6
	s.s.books = 9
	s.s.res.put = {"cooperage": 12, "master": 6}
	main.ui.show_sheet("scholar")
	await create_timer(3.0).timeout
	await shot("4_scholar")
	main.ui.show_sheet("")
	main.zoom = .85
	await create_timer(4.0).timeout
	await shot("5_stage2_wide")
	# everything built, stage 3
	s.s.res.done = s.b.research.map(func(r): return r.id)
	for g in s.goods:
		s.s.goods[g].lv = 60
		s.s.goods[g].car_lv = 58
	s.s.ware = 12
	s.earn(1e9)
	s.s.chest.deco = s.b.decorations.duplicate()
	s.s.ships.append(s._new_ship())
	await create_timer(8.0).timeout
	await shot("6_stage3_wide")
	main.zoom = 1.5
	main.cam = Vector2(120, 150)
	await create_timer(.5).timeout
	await shot("7_stage3_close")
	s.s.pack = false
	await shot("71_drawn_close")
	s.s.pack = true
	main.Txt.setup("de")
	main.come_back_test(5 * 3600.0)
	await shot("8_welcome_de")
	main.ui.back()
	main.ui.show_sheet("chest")
	await shot("9_chest_de")
	main.ui.show_sheet("")
	main.started = false
	main.overlay.visible = false
	main.cam = Vector2(60, 95)
	main.zoom = 1.15
	main.ui.show_title(true)
	await shot("91_title_de")
	quit()
