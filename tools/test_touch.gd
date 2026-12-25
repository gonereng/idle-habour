extends SceneTree
## Plays with real touch events: xvfb-run godot --path . -s tools/test_touch.gd
## Overwrites the save game, so run it with its own HOME.

const Map = preload("res://src/map.gd")
var main
var failed := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "FAILED  ") + what)
	failed += 0 if ok else 1


func touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = root.get_final_transform() * at
	e.pressed = down
	Input.parse_input_event(e)
	for i in 3:
		await process_frame


func tap(at: Vector2) -> void:
	await touch(at, true)
	await touch(at, false)
	await create_timer(.5).timeout


func start() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(.4).timeout


func button(text: String, node: Node = main.ui) -> Button:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and text in c.text:
			return c
		var b := button(text, c)
		if b:
			return b
	return null


func spot(id: String) -> Vector2:
	var q: Array = Map.SPOTS[id]
	return main.to_screen(q[0], q[1], q[2])


func _run() -> void:
	for f in ["user://harbour.json", "user://harbour.json.bak"]:
		DirAccess.remove_absolute(f)
	await start()
	main.Txt.setup("en")
	main.ui.show_title(false)
	await tap(spot("fish"))
	check(not main.started and main.ui.open_id == "", "the town cannot be tapped behind the title")
	await tap(button("Play").get_global_rect().get_center())
	await create_timer(.6).timeout
	check(main.started and main.ui._safe.visible, "the play button starts the game")
	main.sim.s.coins = 1000.0
	await tap(spot("fish"))
	check(main.ui.open_id == "fish", "tap opens the fisher's hut")
	await tap(button("+1 level").get_global_rect().get_center())
	check(main.sim.s.goods.fish.lv == 1 and main.sim.busy("fish") and main.sim.s.coins < 1000, "tap on the button starts building")
	check(button("Building") != null and button("Building").disabled, "the button shows the building time")
	await create_timer(3.2).timeout
	check(main.sim.s.goods.fish.lv == 2 and not main.sim.busy("fish"), "the level is finished after 3 seconds")
	check(main.sound._last.has("buy") and main.sound._sea.playing, "buying makes its own sound over the ambience")
	var cam: Vector2 = main.cam
	await tap(button("+1 level").get_global_rect().position + Vector2(-60, 5))
	check(main.ui.open_id == "fish" and main.cam == cam, "taps on the sheet do not reach the map")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.ui.open_id == "", "back button closes the sheet")
	var from := Vector2(200, 600)
	await touch(from, true)
	for i in 10:
		var e := InputEventScreenDrag.new()
		e.position = root.get_final_transform() * (from + Vector2(0, -10 * (i + 1)))
		e.relative = Vector2(0, -10) * root.get_final_transform().get_scale()
		Input.parse_input_event(e)
		await process_frame
	await touch(from + Vector2(0, -100), false)
	check(main.cam.y > cam.y + 40 and main.ui.open_id == "", "dragging moves the map and opens nothing")
	check(main.sound._music.playing, "music plays")
	main.ui.settings()
	await create_timer(.2).timeout
	var bar: HSlider = main.ui.find_children("*", "HSlider", true, false)[0]
	await tap(bar.get_global_rect().position + Vector2(2, bar.size.y / 2))
	check(main.sim.s.music < .1 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "the slider mutes the music")
	var shot := root.get_texture().get_image()
	shot.save_png("user://settings.png")
	main.ui.back()
	main.cam = Vector2(100, 120)
	for i in 60:
		if main.sim.ship_ready(0):
			break
		main.sim.s.goods.fish.stock = 20.0
		if main.sim.s.ships[0].st == "dock":
			main.sim._fill_from_stock(main.sim.s.ships[0])
		await create_timer(.2).timeout
	await tap(spot("ship0"))
	check(main.sim.s.ship_n == 1 and main.sim.s.books == 1, "tap loads the ship and brings a book")
	main.save()
	var level: int = main.sim.s.goods.fish.lv
	main.sim.s.last -= 0
	main.queue_free()
	await create_timer(.3).timeout
	# pretend the phone was closed for two hours
	var d = JSON.parse_string(FileAccess.get_file_as_string("user://harbour.json"))
	d.last -= 7200
	var f := FileAccess.open("user://harbour.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	await start()
	check(main.sim.s.goods.fish.lv == level and main.sim.s.books == 1 and main.sim.s.music < .1, "the save survives a restart")
	check(main.ui._dialogs.is_empty(), "welcome back waits for the title screen")
	main.Txt.setup("en")
	main.ui.show_title(true)
	await tap(button("Continue").get_global_rect().get_center())
	await create_timer(.6).timeout
	check(main.sim.s.offer > 1000 and main.ui._dialogs.size() == 1, "two hours away: welcome back with coins")
	var before: float = main.sim.s.coins
	var offer: float = main.sim.s.offer
	main.Txt.setup("en")
	await tap((button("Collect", main.ui._dialogs[0].node) if button("Collect", main.ui._dialogs[0].node) else button("Einsammeln")).get_global_rect().get_center())
	check(main.sim.s.offer == 0 and main.sim.s.coins >= before + offer, "collecting pays out")
	print("%d failed" % failed)
	quit(failed)
