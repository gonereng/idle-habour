extends SceneTree
## Draws the app icon with the game's own art (needs a display, like shots.gd).

const Pen = preload("res://src/pen.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(432, 432)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var map = load("res://src/map.gd").new()
	var Sim = load("res://src/sim.gd")
	map.sim = Sim.new(Sim.load_balance())
	map.sim.s.goods.grain.lv = 1
	map.sim.s.goods.bread.lv = 1
	map.sim.s.ships[0].st = "out"
	RenderingServer.set_default_clear_color(Color("#2f93a0"))
	var ship = load("res://src/map.gd").Item.new()
	var waves = func(c):
		for i in 7:
			var a := Vector2(40 + i * 62, 330 + (i % 3) * 34)
			c.draw_polyline(PackedVector2Array([a - Vector2(20, 0), a - Vector2(0, 7), a + Vector2(20, 0)]), Color(1, 1, 1, .45), 5)
	ship.art = func(c):
		c.draw_set_transform(Vector2.ZERO)
		c.draw_circle(Vector2(216, 216), 150, Color("#5fb9b6"))
		waves.call(c)
	root.add_child(ship)
	var big := Node2D.new()
	big.scale = Vector2.ONE * 2.1
	var at := Pen.iso(8.6, 2.9)
	big.position = Vector2(216, 290) - at * 2.1
	var it = load("res://src/map.gd").Item.new()
	it.art = map._draw_ship.bind(0)
	big.add_child(it)
	root.add_child(big)
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png("res://art/icon_432.png")
	img.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	img.save_png("res://icon.png")
	var none := Image.create_empty(432, 432, false, Image.FORMAT_RGBA8)
	none.save_png("res://art/icon_front.png")
	map.free()
	quit()
