extends Node2D
## The harbour, seen from above in isometric view. Only draws; the rules live in sim.gd.
## Everything standing on the ground is an Item, sorted by depth, and can later be replaced by painted pictures.

const Pen = preload("res://src/pen.gd")
const BRICK := ["#c4553f", "#dd7a5e"]
const SLATE := ["#56707e", "#7893a0"]
const THATCH := ["#c9a45a", "#e2c47d"]
const HUES := [["#d9715a", "#a84434"], ["#f0e3c4", "#c9b48b"], ["#e2a45c", "#b57734"], ["#cf6350", "#9c3d2f"], ["#c9d7cf", "#94aba3"]]
const HUTS := [["#c9a06a", "#9a7444"], ["#e3d5b0", "#b9a67c"], ["#b98d5c", "#8a6238"]]

## Tap targets and label positions: [x, y, height, half width, half height]
const SPOTS := {
	"fish": [5.8, 8.0, 12, 46, 34], "plank": [2.1, 3.2, 20, 48, 40], "grain": [0.0, 7.6, 14, 64, 58],
	"bread": [3.0, 8.2, 16, 44, 36], "barrel": [2.6, 0.7, 16, 44, 38], "salt": [5.9, 2.1, 14, 42, 34],
	"wool": [1.8, -1.6, 10, 62, 46], "cloth": [5.4, -0.8, 18, 46, 40], "ware": [5.3, 4.1, 32, 50, 50],
	"pier": [8.8, 4.65, 0, 48, 24], "scholar": [3.5, 6.3, 24, 40, 40], "chest": [6.3, 6.25, 4, 26, 26],
	"ship0": [8.6, 2.9, 38, 52, 50], "ship1": [8.6, 6.35, 38, 52, 50],
}
## Label anchors in world units with height
const TAGS := {
	"fish": [5.8, 8.0, -22], "plank": [2.0, 3.2, 54], "grain": [-0.05, 6.75, 46], "bread": [3.05, 8.15, 48], "barrel": [2.6, 0.7, 48],
	"salt": [5.75, 2.25, -18], "wool": [2.3, -2.2, 40], "cloth": [5.4, -0.8, 52], "ware": [5.3, 4.1, 84],
	"pier": [9.0, 4.65, -26], "scholar": [3.45, 6.25, 58], "chest": [6.3, 6.25, -19],
}
const PATHS := {
	"fish": [[5.35, 7.3], [5.35, 5.3]], "plank": [[2.6, 3.6], [2.9, 4.9], [4.7, 5.05]],
	"grain": [[0.7, 6.95], [1.7, 7.1], [5.2, 7.1], [5.2, 5.4]], "bread": [[3.65, 8.1], [3.65, 7.2], [5.1, 7.2], [5.1, 5.4]],
	"barrel": [[3.3, 0.95], [4.2, 0.95], [4.2, 5.0], [4.7, 5.1]], "salt": [[6.45, 2.6], [6.45, 4.5], [5.9, 5.0]],
	"wool": [[3.0, -2.0], [4.15, -2.0], [4.15, 4.95], [4.7, 5.05]], "cloth": [[4.75, -0.3], [4.25, -0.1], [4.25, 5.0], [4.8, 5.1]],
}
const ROADS := [
	[[2.2, 3.5], [2.9, 4.9], [7.0, 5.05]], [[5.35, 8.2], [5.35, 5.0]], [[4.2, 5.0], [4.2, -4.0], [3.6, -9.0], [2.0, -24.0]],
	[[0.6, 7.1], [5.3, 7.1]], [[2.9, 4.9], [0.4, 5.5], [-8.0, 5.6], [-40.0, 8.0]], [[3.1, 0.95], [4.2, 0.95]],
	[[3.0, -2.0], [4.2, -2.0]], [[3.65, 8.2], [3.65, 7.1]], [[4.2, -0.2], [4.9, -0.2]],
]
const LOTS := [[2.0, 6.1], [4.95, 2.6], [3.4, 3.2], [4.25, 8.35], [5.3, 0.6], [3.5, 2.0], [0.4, 4.6], [1.0, 1.6],
	[3.45, 0.0], [5.1, -2.6], [-0.9, 4.7], [3.3, 9.7], [5.2, -4.0], [4.5, 9.6]]
const COAT := {
	"fish": ["#2d6f9e", "#f3e6c0"], "plank": ["#b8492f", "#5d7f3a"], "grain": ["#d6a93a", "#c9b27a"], "bread": ["#f3ead6", "#ffffff"],
	"barrel": ["#6b4a30", "#a93a2c"], "salt": ["#d8dfe2", "#6b4a7a"], "wool": ["#7c9a5a", "#efe6d0"], "cloth": ["#8e4a86", "#ffd45c"],
}

## Pictures of the art pack and the things only that look has: [picture, x, y, width]
const PACK := ["house_fish", "house_plank", "house_grain", "house_bread", "house_barrel", "house_salt", "house_wool", "house_cloth",
	"house_ware0", "house_ware1", "house_hut0", "house_hut1", "house_hut2", "house_brick0", "house_brick1", "house_brick2", "house_brick3", "house_brick4",
	"house_slate0", "house_slate1", "house_slate2", "house_slate3", "house_slate4", "tower", "bush1", "bush2", "bush3", "fir2", "fir3",
	"boulder1", "boulder2", "boulder3", "rock1", "rock2", "rock3", "rock4", "rock5", "reed1", "reed2", "reed3", "lantern", "wreck", "dolmen"]
const NATURE := [["dolmen", -3.4, 4.0, 62], ["boulder1", -2.4, 1.0, 46], ["boulder3", 1.0, -4.6, 40], ["boulder2", -2.6, 9.6, 44], ["wreck", 6.35, 10.2, 36],
	["rock1", 6.6, 9.4, 12], ["rock2", 6.75, 1.0, 14], ["rock4", 6.5, .6, 11], ["rock3", 6.6, -1.6, 13], ["rock5", 6.85, -1.2, 8], ["rock2", 6.3, 11.4, 14], ["rock4", 6.6, 8.7, 10],
	["reed1", 7.05, 9.9, 19], ["reed2", 7.05, 7.35, 15], ["reed3", 7.2, -.4, 13], ["reed1", 7.1, -2.6, 19], ["reed2", 6.8, 12.0, 16],
	["lantern", 4.65, 5.75, 17], ["lantern", 6.55, 5.55, 17], ["lantern", 2.3, 5.35, 17], ["lantern", 3.8, 5.45, 17], ["lantern", 4.9, 7.55, 17],
	["bush2", 1.4, 5.0, 17], ["bush3", 4.75, 1.7, 14], ["bush1", 2.1, 7.6, 24], ["bush3", 5.0, 6.7, 12]]


class Item extends Node2D:
	var art: Callable
	var live := false

	func _draw() -> void:
		# Art is written in map coordinates; the node itself only carries the depth.
		draw_set_transform(Vector2(0, -position.y))
		art.call(self)


var sim
var time := 0.0
var lid := 0.0                       # chest stays open while this runs down
var _ground := Item.new()
var _water := Item.new()
var _sorted := Node2D.new()
var _sky := Item.new()
var _items := {}                     # name -> Item
var _look := ""                      # what the static drawings show; they redraw when it changes
var _walkers := []
var _pics := {}


func _ready() -> void:
	_load_pack()
	_ground.art = _draw_ground
	_water.art = _draw_waves
	_sky.art = _draw_gulls
	_sorted.y_sort_enabled = true
	for n in [_ground, _water, _sorted, _sky]:
		add_child(n)
	_water.live = true
	_sky.live = true
	_plant_trees()
	for i in LOTS.size():
		_add("lot%d" % i, LOTS[i][0] + LOTS[i][1] + .3, _draw_lot.bind(i))
	for i in NATURE.size():
		_add("nature%d" % i, NATURE[i][1] + NATURE[i][2], _draw_nature.bind(NATURE[i]))
	_add("ware", 9.9, _draw_ware, true)
	_add("scholar", 10.1, _draw_scholar, true)
	_add("chest", 12.6, _draw_chest, true)
	_add("lighthouse", 26.4, _draw_lighthouse, true)
	var depth := {"fish": 13.35, "plank": 5.4, "grain": 6.9, "bread": 11.0, "barrel": 3.2, "salt": 8.3, "wool": .1, "cloth": 4.8}
	for g in depth:
		_add("w_" + g, depth[g], _draw_workshop.bind(g), true)
	for d in {"flowers": 11.4, "well": 10.8, "stall": 8.0, "swans": 17.0, "flags": 14.0}:
		_add("d_" + d, {"flowers": 11.4, "well": 10.8, "stall": 8.0, "swans": 17.0, "flags": 14.0}[d], _draw_deco.bind(d), d in ["swans", "flags"])
	_add("ship0", 11.4, _draw_ship.bind(0), true)
	_add("ship1", 15.2, _draw_ship.bind(1), true)
	for p in [[7.9, 8.6], [10.6, 10.2], [9.5, -.8], [9.6, 13.2], [16.4, 13.4], [8.6, -6.0]]:
		_add("boat%s" % p[0] + str(p[1]), p[0] + p[1], _draw_boat.bind(p[0], p[1]), true)
	for g in PATHS:
		for n in 2:
			var w := Item.new()
			w.art = _draw_walker.bind(g, n)
			w.live = true
			_sorted.add_child(w)
			_walkers.append([w, g, n])


func _add(id: String, depth: float, art: Callable, live := false) -> void:
	var it := Item.new()
	it.art = art
	it.live = live
	it.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	it.position.y = depth * 16.0
	_sorted.add_child(it)
	_items[id] = it


func _process(dt: float) -> void:
	if sim == null:
		return
	time += dt
	lid = maxf(0.0, lid - dt)
	var look := "%d %d %d %s %s" % [sim.stage(), _houses(), sim.s.harbours, sim.s.chest.deco, _pack()]
	if look != _look:
		_look = look
		_ground.queue_redraw()
		for it in _items.values():
			it.queue_redraw()
	_water.queue_redraw()
	_sky.queue_redraw()
	for it in _items.values():
		if it.live:
			it.queue_redraw()
	for q in _walkers:
		var on: bool = sim.s.goods[q[1]].lv > 0 and (q[2] == 0 or (sim.has("second") and sim.s.goods[q[1]].car[1] > 0.0))
		q[0].visible = on
		if on:
			var at := _walker_at(q[1], q[2])
			q[0].position.y = (at.x + at.y + .35) * 16.0
			q[0].queue_redraw()


# ---------- ground ----------

static func coast(y: float) -> float:
	return 6.9 + .35 * sin(y * .9 + 1) + .22 * sin(y * 2.1) + ((y - 6) * -.03 if y > 6 else 0.0)


func _shore(o: float) -> Array:
	var a := []
	for i in 265:
		var y := -26.0 + i * .25
		a.append(Pen.iso(coast(y) + o, y))
	return a


func _draw_ground(c: CanvasItem) -> void:
	for q in [[.75, "#4aaeb0"], [.42, "#8fd6cd"], [.24, "#f4efd8"], [.12, "#ecd6a0"], [-.22, "#a3c26d"]]:
		Pen.poly(c, _shore(q[0]) + [Pen.iso(-44, 40), Pen.iso(-44, -26)], Color(q[1]))
	for x in range(-24, 7):
		for y in range(-24, 30):
			if x + 1.3 < coast(y) and x + 1.3 < coast(y + 1):
				var t := posmod(x * 7 + y * 13, 5)
				if t != 0:
					Pen.poly(c, [Pen.iso(x, y), Pen.iso(x + 1, y), Pen.iso(x + 1, y + 1), Pen.iso(x, y + 1)],
						Color(["#a3c26d", "#9dbd68", "#a8c672", "#98b964", "#a1c06b"][t]))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 260:
		var y := r.randf_range(-9, 16)
		var x := r.randf_range(-9, coast(y) - .5)
		c.draw_rect(Rect2(Pen.iso(x, y), Vector2(2, 1.2)), Color("#c4d98c") if r.randf() < .5 else Color("#86ab58"))
	for q in [[17.0, "#b3925a"], [13.0, "#dcc08a"]]:
		for road in ROADS:
			var p := PackedVector2Array()
			for a in road:
				p.append(Pen.iso(a[0], a[1]))
				c.draw_circle(p[-1], q[0] / 2, Color(q[1]))
			c.draw_polyline(p, Color(q[1]), q[0])
	var st: int = sim.stage()
	if st >= 2:   # paved market square in front of the warehouse
		_paving(c, 4.3, 3.3, 2.4, 2.4)
	if st >= 3:   # stone quay
		for i in 26:
			var y := 1.2 + i * .3
			if y > 4.0 and y < 5.2:
				continue
			Pen.box(c, coast(y) - .15, y, .45, .29, 7, "#c9c2b0" if i % 2 else "#bfb7a3", "#8d8675", "#777060")
	# lighthouse island
	for q in [[1.35, "#3f9fa8"], [1.16, "#8fd6cd"], [1.04, "#f4efd8"], [.98, "#ecd6a0"], [.78, "#a9c672"]]:
		Pen.ellipse(c, Pen.iso(12.3, 14.1), 46 * q[0], 21 * q[0], Color(q[1]))
	var end := 9.7 if st >= 2 else 8.9
	var x := 7.0
	while x < end:
		for y in [4.3, 5.0]:
			c.draw_rect(Rect2(Pen.iso(x, y) - Vector2(2, 4), Vector2(4, 13)), Color("#4a3a2c"))
		x += .6
	Pen.poly(c, [Pen.iso(6.5, 5.05, 5), Pen.iso(end, 5.05, 5), Pen.iso(end, 5.05, 1), Pen.iso(6.5, 5.05, 1)], Color("#8a6238"))
	Pen.poly(c, [Pen.iso(end, 5.05, 5), Pen.iso(end, 4.25, 5), Pen.iso(end, 4.25, 1), Pen.iso(end, 5.05, 1)], Color("#6d4b2a"))
	var n := 0
	x = 6.5
	while x < end - .01:
		Pen.poly(c, [Pen.iso(x, 4.25, 5), Pen.iso(x + .185, 4.25, 5), Pen.iso(x + .185, 5.05, 5), Pen.iso(x, 5.05, 5)], Color("#c1935a") if n % 2 else Color("#b5874f"))
		x += .2
		n += 1


func _paving(c: CanvasItem, x: float, y: float, w: float, d: float) -> void:
	Pen.poly(c, [Pen.iso(x, y), Pen.iso(x + w, y), Pen.iso(x + w, y + d), Pen.iso(x, y + d)], Color("#cdb88f"))
	for i in 9:
		for j in 9:
			if (i + j) % 2:
				var a := x + i * w / 9
				var b := y + j * d / 9
				Pen.poly(c, [Pen.iso(a, b), Pen.iso(a + w / 10, b), Pen.iso(a + w / 10, b + d / 10), Pen.iso(a, b + d / 10)], Color("#bfa87d"))


func _draw_waves(c: CanvasItem) -> void:
	for i in 90:
		var y := -14.0 + fmod(i * .53, 40.0)
		var x := 7.9 + fmod(i * 2.37, 14.0)
		if x < coast(y) + .9 or (x < 10 and y > 4 and y < 5.4):
			continue
		var q := (sin(time * .8 + i * 1.9) + 1) / 2
		var a := Pen.iso(x, y)
		c.draw_polyline(PackedVector2Array([a - Vector2(7 * q + .1, 0), a - Vector2(0, 1.4), a + Vector2(7 * q + .1, 0)]), Color(1, 1, 1, q * .32), 1.6)


func _draw_gulls(c: CanvasItem) -> void:
	for i in 3:
		var u := time * .05 + i * .33
		var a := Vector2(sin(u * TAU) * 150 + 90, 60 + cos(u * TAU) * 46 + i * 18)
		var f := sin(time * 7 + i) * 3
		c.draw_polyline(PackedVector2Array([a + Vector2(-7, -f), a + Vector2(-3, -2), a, a + Vector2(3, -2), a + Vector2(7, -f)]), Color.WHITE, 1.8)


func _plant_trees() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var keep := [[2, 3.2, 1.3], [5.2, 4.2, 1.5], [5.8, 7.9, 1.2], [3.6, 6.2, 1.1], [5.9, 2.1, 1.1], [6.3, 6.2, .9], [0, 6.7, 1.3], [-.1, 8.4, 1.7],
		[3, 8.1, 1.2], [2.6, .7, 1.2], [1.6, -1.2, 1.7], [2.4, -2.2, 1.1], [5.5, -.8, 1.2]]
	for i in 1500:
		var x := r.randf_range(-22, 6.6)
		var y := r.randf_range(-22, 26)
		if x > coast(y) - .7:
			continue
		var at := Vector2(x, y)
		if keep.any(func(k): return at.distance_to(Vector2(k[0], k[1])) < k[2]) or LOTS.any(func(l): return at.distance_to(Vector2(l[0], l[1])) < .95):
			continue
		var on_road := false
		for road in ROADS:
			for j in road.size() - 1:
				var a := Vector2(road[j][0], road[j][1])
				var b := Vector2(road[j + 1][0], road[j + 1][1])
				if at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) < .6:
					on_road = true
		if on_road:
			continue
		var wood := x < -1.8 or y < -3.2 or y > 10.4 or (x < .6 and y < 4)
		if not wood and r.randf() < .75:
			continue
		var s := r.randf_range(.75, 1.25)
		var kind := 0 if r.randf() < .55 else 1
		_add("tree%d" % i, x + y, func(c):
			if _pack():
				_pack_tree(c, Pen.iso(x, y), s, kind, i)
			else:
				Pen.tree(c, Pen.iso(x, y), s, kind))


# ---------- art pack ----------

## Pictures made by tools/make_pack_art.py. They are not in the repository; without them the game draws its own art.
func _load_pack() -> void:
	for id in PACK:
		var path := "res://art/pack/%s.png" % id
		if ResourceLoader.exists(path):
			_pics[id] = load(path)


## Where the name of a place hangs. The houses of the pack are taller.
func tag(id: String) -> Array:
	var q: Array = TAGS[id]
	return [q[0], q[1], {"ware": 100, "scholar": 72, "plank": 68, "bread": 66, "barrel": 64, "cloth": 66, "wool": 54, "grain": 62}.get(id, q[2])] if _pack() else q


func has_pack() -> bool:
	return not _pics.is_empty()


func _pack() -> bool:
	return sim.s.pack and has_pack()


## Draws a picture standing on the ground at `at` (its bottom centre), `width` map pixels wide.
func _pic(c: CanvasItem, id: String, at: Vector2, width: float, flip := false) -> void:
	var tex: Texture2D = _pics[id]
	var size := Vector2(width, width * tex.get_height() / tex.get_width())
	c.draw_texture_rect(tex, Rect2(at - Vector2(width / 2, size.y), Vector2(-size.x if flip else size.x, size.y)), false)


func _house(c: CanvasItem, id: String, x: float, y: float, w: float, d: float, h: float, rh: float, wall: Array, roof: Array, o := {}) -> void:
	if not _pack():
		Pen.house(c, x, y, w, d, h, rh, wall, roof, o)
		return
	var a := Pen.iso(x + w / 2, y + d / 2) + Vector2(0, (w + d) * 7)
	var wide := (w + d) * (23.0 if id.begins_with("brick") or id.begins_with("slate") else 25.5)
	Pen.poly(c, [a + Vector2(-wide * .4, -1), a + Vector2(wide * .4, -1), a + Vector2(wide * .85, -wide * .32), a + Vector2(wide * .4, -wide * .5)], Color("#24402f45"))
	_pic(c, "house_" + id, a, wide)


## Trees of the pack are bushes on a trunk.
func _pack_tree(c: CanvasItem, a: Vector2, s: float, kind: int, n: int) -> void:
	Pen.ellipse(c, a + Vector2(8 * s, 0), 14 * s, 5 * s, Color("#24402f3d"))
	var top := (13.0 if kind == 0 else 9.0) * s
	c.draw_rect(Rect2(a.x - 2.6 * s, a.y - top, 5.2 * s, top + 1), Color("#3a2a22"))
	c.draw_rect(Rect2(a.x - 1.5 * s, a.y - top, 3 * s, top), Color("#8a6748"))
	if kind == 0:
		_pic(c, "bush%d" % (2 + n % 2), a - Vector2(0, 8 * s), 27 * s, n % 4 < 2)
	else:   # fir: three layers, smaller towards the top
		for i in 3:
			_pic(c, "fir%d" % (2 + (n + i) % 2), a - Vector2(0, (5 + i * 8) * s), (25 - i * 6.5) * s, (n + i) % 2 == 0)


func _draw_nature(c: CanvasItem, q: Array) -> void:
	if _pack():
		var a := Pen.iso(q[1], q[2])
		if q[0].begins_with("reed"):
			pass
		else:
			Pen.ellipse(c, a + Vector2(q[3] * .12, -1), q[3] * .5, q[3] * .16, Color("#24402f3d"))
		_pic(c, q[0], a + Vector2(0, 2), q[3])


# ---------- buildings ----------

func _houses() -> int:
	return mini([5, 9, 14][sim.stage() - 1], int(1.05 * log(1.0 + sim.s.total / 45.0) / log(2.0)))


func _draw_lot(c: CanvasItem, i: int) -> void:
	if i >= _houses():
		return
	var x: float = LOTS[i][0] - .45
	var y: float = LOTS[i][1] - .4
	if sim.stage() == 1:
		_house(c, "hut%d" % (i % 3), x, y, .9, .72, 11, 15, HUTS[i % 3], THATCH, {"win": [], "wl": [[.5, 3]]})
	else:
		var tall := 5 if sim.stage() == 3 else 0
		_house(c, ("slate%d" if i % 4 == 2 else "brick%d") % ((i + sim.s.harbours) % 5), x, y, .95, .75, 17 + i % 3 * 4 + tall, 17, HUES[(i + sim.s.harbours) % 5], SLATE if i % 4 == 2 else BRICK, {"step": true})


func _draw_ware(c: CanvasItem) -> void:
	var old: bool = sim.stage() == 1
	_house(c, "ware0" if old else "ware1", 4.55, 3.5, 1.55, 1.25, 24 if old else 31, 24 if old else 29, ["#b98d5c", "#8a6238"] if old else ["#cf6350", "#a13f30"],
		THATCH if old else SLATE, {"step": not old, "win": [[.2, 12], [.8, 12], [.5, 28]] if old else [[.2, 12], [.8, 12], [.2, 28], [.5, 28], [.8, 28], [.5, 44]],
		"wl": [[.2, 10], [.5, 10], [.8, 10]]})
	var n := 0
	for g in sim.goods:   # the two fullest corners show stock
		if sim.s.goods[g].lv > 0 and sim.s.goods[g].stock > 1 and n < 2:
			Pen.pile(c, g, [4.75, 6.15][n], [5.15, 5.3][n], sim.s.goods[g].stock / sim.keep_of(g))
			n += 1
	if sim.busy("ware"):
		_scaffold(c, 4.55, 3.5, 1.55, 1.25)


const SITES := {"plank": [1.35, 2.7, 1.35, .95], "grain": [-.6, 6.3, 1.1, .85], "bread": [2.5, 7.7, 1.1, .9], "barrel": [2.0, .2, 1.15, .9],
	"salt": [5.4, 1.65, 1.0, .8], "wool": [1.9, -2.6, 1.0, .8], "cloth": [4.85, -1.3, 1.15, .95], "fish": [5.3, 7.55, 1.0, .8]}


func _draw_workshop(c: CanvasItem, g: String) -> void:
	_workshop(c, g)
	if sim.busy(g):
		var q: Array = SITES[g]
		_scaffold(c, q[0], q[1], q[2], q[3])


## Poles, planks and a swinging hammer in front of a building the builders are working on.
func _scaffold(c: CanvasItem, x: float, y: float, w: float, d: float) -> void:
	var a := Pen.iso(x + w / 2, y + d / 2) + Vector2(0, (w + d) * 7 + 3)
	var half := (w + d) * 13.0
	var high := (w + d) * 19.0
	for i in 2:
		var z := high * (.42 + i * .42)
		c.draw_line(a + Vector2(-half, -z), a + Vector2(half, -z), Color("#3a2a22"), 5)
		c.draw_line(a + Vector2(-half + 1, -z), a + Vector2(half - 1, -z), Color("#d9a866"), 3)
	c.draw_line(a + Vector2(-half, 0), a + Vector2(0, -high * .42), Color("#8a6238"), 1.6)
	for u in [-1.0, 0.0, 1.0]:
		c.draw_line(a + Vector2(half * u, 1), a + Vector2(half * u, -high), Color("#3a2a22"), 4)
		c.draw_line(a + Vector2(half * u, 0), a + Vector2(half * u, -high + 1), Color("#b07c48"), 2.2)
	var hit := absf(sin(time * 5))
	var at := a + Vector2(half * .5, -high * .42 - 3)
	c.draw_set_transform(at - Vector2(0, c.position.y), -1.1 * hit)
	c.draw_line(Vector2.ZERO, Vector2(0, -13), Color("#6b4a30"), 2.4)
	c.draw_rect(Rect2(-5, -17, 10, 5), Color("#5d6b73"))
	c.draw_set_transform(Vector2(0, -c.position.y))
	if hit < .3:
		for i in 3:
			c.draw_circle(at + Vector2(-9 + i * 4, -13 - i * 2), 1.6, Color(1, .88, .54, 1 - hit * 3))


func _workshop(c: CanvasItem, g: String) -> void:
	var q: Array = SITES[g]
	var x: float = q[0]
	var y: float = q[1]
	var w: float = q[2]
	var d: float = q[3]
	var built: bool = sim.s.goods[g].lv > 0
	var open: bool = sim.is_open(g)
	if g == "grain":
		_field(c, -1.2, 7.55, 2.2, 1.8, built, open)
	if g == "wool":
		_pasture(c, .2, -1.7, 2.7, 1.5, built)
	if not built:
		_site(c, x, y, w, d, open)
		return
	var fill: float = sim.s.goods[g].buf / sim.room(g)
	match g:
		"fish":
			_house(c, "fish", x, y, w, d, 15, 15, ["#8fb3bd", "#6b929f"], THATCH, {"win": [[.25, 6]], "wl": [[.5, 5]]})
			Pen.pile(c, g, 5.05, 8.65, fill)
		"plank":
			_house(c, "plank", x, y, w, d, 17, 17, ["#c08a52", "#96652f"], THATCH, {"win": [[.25, 7]], "wl": [[.3, 6], [.7, 6]]})
			var a := Pen.iso(1.5, 4.05)
			for i in 4:
				c.draw_line(a + Vector2(-16 + i % 2 * 4, -2 - i * 4.5), a + Vector2(12 + i % 2 * 4, -2 - i * 4.5), Color("#8a5c34") if i % 2 else Color("#9c6b3f"), 5)
			Pen.pile(c, g, 2.05, 3.95, fill)
			var at := Pen.iso(2.72, 2.9, 10) + Vector2(7, 0)
			var teeth := []
			for i in 16:
				var r := 7.0 if i % 2 else 9.0
				teeth.append(at + Vector2.from_angle(i * PI / 8 + (time * 4 if _works(g) else 0.0)) * r)
			Pen.poly(c, teeth, Color("#dfe7ea"))
			c.draw_circle(at, 2, Color("#7c8a91"))
		"grain":
			_house(c, "grain", x, y, w, d, 16, 18, ["#a9512f", "#823a20"], THATCH, {"win": [[.5, 18]], "wl": [[.5, 5]]})
			Pen.pile(c, g, .0, 7.4, fill)
		"bread":
			_house(c, "bread", x, y, w, d, 18, 16, ["#f0dfba", "#cdb482"], ["#d07c3a", "#e59a58"], {"lit": true})
			_smoke(c, Pen.iso(2.8, 8.0, 40), _works(g))
			Pen.pile(c, g, 2.7, 8.85, fill)
		"barrel":
			_house(c, "barrel", x, y, w, d, 17, 15, ["#a57a4c", "#7d5832"], SLATE, {"win": [[.25, 7]], "wl": [[.3, 6], [.7, 6]]})
			for i in roundi(clampf(fill, 0, 1) * 5):
				var a := Pen.iso(2.15 + i * .3, 1.4)
				Pen.icon(c, "barrel", a - Vector2(0, 6), 13)
		"salt":
			_house(c, "salt", x, y, w, d, 17, 15, ["#dfe6e6", "#b3c1c4"], ["#8d6a86", "#a986a1"], {"win": [[.25, 7]], "wl": [[.3, 6], [.7, 6]]})
			_smoke(c, Pen.iso(5.7, 2, 38), _works(g))
			Pen.pile(c, g, 5.55, 2.7, fill)
		"wool":
			_house(c, "wool", x, y, w, d, 13, 15, ["#c9b48b", "#a08a5e"], THATCH, {"win": [], "wl": [[.5, 4]]})
			Pen.pile(c, g, 2.5, -1.6, fill)
		"cloth":
			_house(c, "cloth", x, y, w, d, 21, 18, ["#a9bccb", "#7f95a6"], BRICK, {"step": true})
			for i in 3:   # cloth on the line
				var a := Pen.iso(4.95 + i * .36, .0, 16)
				var s := sin(time * 2 + i) * 1.5
				Pen.poly(c, [a, a + Vector2(9, 4.5), a + Vector2(9 + s, 19), a + Vector2(s, 14.5)], Color(["#8e4a86", "#2d6f9e", "#c04a36"][i]))
			c.draw_line(Pen.iso(4.9, 0, 17), Pen.iso(6.05, 0, 17), Color("#f8efd8"), 1)
			for u in [4.9, 6.05]:
				c.draw_line(Pen.iso(u, 0), Pen.iso(u, 0, 18), Color("#6b4a30"), 2)
			Pen.pile(c, g, 5.2, .45, fill)


func _works(g: String) -> bool:
	return not sim.is_full(g) and sim.missing_ingredient(g) == ""


func _site(c: CanvasItem, x: float, y: float, w: float, d: float, open: bool) -> void:
	var pts := [Pen.iso(x, y), Pen.iso(x + w, y), Pen.iso(x + w, y + d), Pen.iso(x, y + d)]
	if open:   # cleared ground with four posts
		Pen.poly(c, pts, Color("#c7a468"))
		for p in pts:
			c.draw_rect(Rect2(p - Vector2(1.5, 10), Vector2(3, 10)), Color("#7a5230"))
		return
	if _pack():
		Pen.poly(c, pts, Color("#7f9a55"))
		_pic(c, "boulder2", Pen.iso(x + w * .4, y + d * .4) + Vector2(0, 4), 34)
		_pic(c, "bush1", Pen.iso(x + w * .8, y + d * .55) + Vector2(0, 7), 26)
		return
	# locked: old walls, overgrown
	Pen.poly(c, pts, Color("#7f9a55"))
	Pen.box(c, x + .1, y + .1, w - .2, .12, 9, "#a8a08c", "#8d8675", "#777060")
	Pen.box(c, x + .1, y + .1, .12, d - .2, 6, "#a8a08c", "#8d8675", "#777060")
	for i in 6:
		var a := Pen.iso(x + fmod(i * .37 + .2, w), y + fmod(i * .29 + .25, d))
		c.draw_circle(a - Vector2(0, 4), 5.0 + i % 3, Color("#5d8a44") if i % 2 else Color("#6f9c4e"))


func _field(c: CanvasItem, x: float, y: float, w: float, d: float, built: bool, open: bool) -> void:
	Pen.poly(c, [Pen.iso(x, y), Pen.iso(x + w, y), Pen.iso(x + w, y + d), Pen.iso(x, y + d)], Color("#b08d4e") if open else Color("#8aa65a"))
	var sway := sin(time * 1.3) * 1.2
	for i in 9:
		for j in 12:
			var a := Pen.iso(x + w * (j + .5) / 12, y + d * (i + .5) / 9)
			if built:
				c.draw_line(a, a + Vector2(sway, -9), Color("#d9ae3c") if (i + j) % 2 else Color("#efc957"), 3)
			elif not open and (i * 5 + j * 3) % 4 == 0:
				c.draw_line(a, a + Vector2(1, -6), Color("#6f9148"), 2)


func _pasture(c: CanvasItem, x: float, y: float, w: float, d: float, built: bool) -> void:
	Pen.poly(c, [Pen.iso(x, y), Pen.iso(x + w, y), Pen.iso(x + w, y + d), Pen.iso(x, y + d)], Color("#b5d07e"))
	if built:
		for i in 5:
			var u := x + .4 + fmod(i * .83, w - .8) + sin(time * .15 + i * 2) * .15
			var a := Pen.iso(u, y + .3 + fmod(i * .47, d - .5))
			Pen.ellipse(c, a + Vector2(2, 1), 8, 3, Color("#24402f40"))
			Pen.ellipse(c, a - Vector2(0, 5), 7, 4.6, Color("#fbf7ec"))
			c.draw_circle(a + Vector2(6.5 if i % 2 else -6.5, -6 + maxf(0, sin(time + i * 2)) * 2), 2.4, Color("#4a3f38"))
	var corners := [Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + d), Vector2(x, y + d)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		for h in [4, 8]:
			c.draw_line(Pen.iso(a.x, a.y, h), Pen.iso(b.x, b.y, h), Color("#8a6238"), 1.4)
		for j in 5:
			var p := a.lerp(b, j / 5.0)
			c.draw_line(Pen.iso(p.x, p.y), Pen.iso(p.x, p.y, 10), Color("#6b4a30"), 2)


func _smoke(c: CanvasItem, a: Vector2, on: bool) -> void:
	if on:
		for i in 3:
			var u := fmod(time * .25 + i / 3.0, 1.0)
			c.draw_circle(a + Vector2(u * 9, -u * 24), 3 + u * 5, Color(1, 1, 1, .5 * (1 - u)))


func _draw_scholar(c: CanvasItem) -> void:
	var on: bool = sim.s.res.cur != ""
	if _pack():
		var b := Pen.iso(3.45, 6.35) + Vector2(0, 8)
		Pen.ellipse(c, b + Vector2(12, -5), 38, 11, Color("#24402f45"))
		_pic(c, "tower", b, 64)
		if on:
			for i in 3:
				var u := fmod(time * .35 + i / 3.0, 1.0)
				c.draw_circle(b + Vector2(sin(u * 7 + i * 2) * 12, -68 - u * 22), 2.2, Color(1, .88, .6, 1 - u))
		return
	Pen.house(c, 3.05, 5.85, 1.05, .8, 20, 18, ["#e9dfc6", "#c4b38f"], ["#3f6b8c", "#6d97b3"], {"lit": on, "win": [[.22, 10], [.78, 10], [.5, 24]]})
	var a := Pen.iso(3.2, 6.75)
	c.draw_rect(Rect2(a.x - 9, a.y - 46, 18, 44), Color("#e9dfc6"))
	c.draw_rect(Rect2(a.x + 2, a.y - 46, 7, 44), Color("#c4b38f"))
	Pen.poly(c, [a + Vector2(-12, -45), a + Vector2(12, -45), a + Vector2(0, -70)], Color("#3f6b8c"))
	Pen.poly(c, [a + Vector2(1, -45), a + Vector2(12, -45), a + Vector2(0, -70)], Color("#2f526d"))
	c.draw_rect(Rect2(a.x - 3.5, a.y - 38, 7, 10), Color("#ffe19a") if on else Color("#33505c"))
	c.draw_circle(a + Vector2(0, -72), 2.6, Color("#ffd45c"))
	if on:
		for i in 3:
			var u := fmod(time * .35 + i / 3.0, 1.0)
			c.draw_circle(a + Vector2(sin(u * 7 + i * 2) * 7, -72 - u * 22), 1.9, Color(1, .88, .6, 1 - u))


func _draw_lighthouse(c: CanvasItem) -> void:
	var a := Pen.iso(12.3, 14.1)
	Pen.poly(c, [a + Vector2(6, 4), a + Vector2(52, -16), a + Vector2(46, -19), a + Vector2(2, 0)], Color("#24402f38"))
	Pen.poly(c, [a + Vector2(-12, 3), a + Vector2(12, 3), a + Vector2(8, -62), a + Vector2(-8, -62)], Color("#f3ead6"))
	for z in [8, 34]:
		var u: float = 11.6 - z * .06
		Pen.poly(c, [a + Vector2(-u, -z), a + Vector2(u, -z), a + Vector2(u - .8, -z - 13), a + Vector2(.8 - u, -z - 13)], Color("#c04a36"))
	Pen.poly(c, [a + Vector2(3, 3), a + Vector2(12, 3), a + Vector2(8, -62), a + Vector2(3, -62)], Color("#00000028"))
	c.draw_rect(Rect2(a.x - 11, a.y - 65, 22, 4), Color("#3b4a52"))
	c.draw_rect(Rect2(a.x - 6, a.y - 76, 12, 11), Color("#ffe08a") if sin(time * 1.5) > -.2 else Color("#cdb878"))
	Pen.poly(c, [a + Vector2(-9, -76), a + Vector2(9, -76), a + Vector2(0, -87)], Color("#98382a"))
	c.draw_rect(Rect2(a.x - 3, a.y - 7, 6, 10), Color("#4b2e20"))


func _draw_chest(c: CanvasItem) -> void:
	var a := Pen.iso(6.3, 6.25)
	var free: bool = sim.chest_free("free", Time.get_date_string_from_system())
	Pen.ellipse(c, a + Vector2(4, 3), 19, 6, Color("#24402f45"))
	if free and lid <= 0:
		a.y -= absf(sin(time * 2.6)) * 2.5
	var v := func(x: float, y: float) -> Vector2: return a + Vector2(x, y)
	Pen.poly(c, [v.call(-15, -10), v.call(5, -4), v.call(5, 6), v.call(-15, 0)], Color("#9a5f33"))
	Pen.poly(c, [v.call(5, -4), v.call(16, -10), v.call(16, 0), v.call(5, 6)], Color("#74431f"))
	if lid > 0:
		Pen.poly(c, [v.call(-15, -10), v.call(5, -4), v.call(16, -10), v.call(-4, -16)], Color("#ffe08a"))
		Pen.poly(c, [v.call(-15, -10), v.call(-4, -16), v.call(-4, -29), v.call(-15, -23)], Color("#74431f"))
		Pen.poly(c, [v.call(-4, -16), v.call(16, -10), v.call(16, -23), v.call(-4, -29)], Color("#b06f3c"))
		for i in 5:
			var u := fmod(time * .9 + i / 5.0, 1.0)
			c.draw_circle(v.call(sin(i * 2.4) * 14 * u, -14 - u * 30), 2.4, Color(1, .83, .36, 1 - u))
	else:
		Pen.poly(c, [v.call(-15, -10), v.call(-13, -17), v.call(-4, -19), v.call(12, -15), v.call(7, -12), v.call(5, -4)], Color("#b06f3c"))
		Pen.poly(c, [v.call(5, -4), v.call(7, -12), v.call(12, -15), v.call(16, -10)], Color("#8a522a"))
		c.draw_polyline(PackedVector2Array([v.call(-15, -10), v.call(5, -4), v.call(16, -10)]), Color("#ffd45c"), 2)
		c.draw_rect(Rect2(v.call(-7, -9), Vector2(5, 6)), Color("#ffd45c"))


func _draw_deco(c: CanvasItem, d: String) -> void:
	if d not in sim.s.chest.deco:
		return
	match d:
		"flowers":
			for p in [[4.35, 6.4], [2.5, 5.5], [4.4, 5.75]]:
				var a := Pen.iso(p[0], p[1])
				for i in 9:
					var q := a + Vector2((i % 3 - 1) * 8 + (3 if i > 5 else 0), (i / 3 - 1) * 5)
					c.draw_line(q, q - Vector2(0, 5), Color("#5f8f45"), 1.4)
					c.draw_circle(q - Vector2(0, 5), 2.6, Color(["#e8505b", "#ffd45c", "#f7f2ff", "#d878c8"][i % 4]))
		"well":
			var a := Pen.iso(4.6, 6.15)
			Pen.ellipse(c, a + Vector2(5, 2), 17, 6, Color("#24402f45"))
			c.draw_rect(Rect2(a.x - 12, a.y - 9, 24, 9), Color("#9aa5a6"))
			Pen.ellipse(c, a, 12, 5.5, Color("#9aa5a6"))
			Pen.ellipse(c, a - Vector2(0, 9), 12, 5.5, Color("#c5cdcc"))
			Pen.ellipse(c, a - Vector2(0, 9), 8.5, 3.6, Color("#2b6b7d"))
			for x in [-11, 8.4]:
				c.draw_rect(Rect2(a.x + x, a.y - 31, 2.6, 22), Color("#6b4a30"))
			Pen.poly(c, [a + Vector2(-16, -29), a + Vector2(16, -29), a + Vector2(9, -41), a + Vector2(-9, -41)], Color("#c4553f"))
		"stall":
			var a := Pen.iso(3.55, 4.3)
			Pen.ellipse(c, a + Vector2(5, 2), 22, 7, Color("#24402f45"))
			for x in [-17, 15]:
				c.draw_rect(Rect2(a.x + x, a.y - 28, 2.4, 28), Color("#6b4a30"))
			c.draw_rect(Rect2(a.x - 18, a.y - 15, 37, 12), Color("#a8743f"))
			for i in 6:
				c.draw_circle(a + Vector2(-13 + i * 5.4, -17), 2.7, Color(["#e8505b", "#8fbf4d", "#ffb84d"][i % 3]))
				Pen.poly(c, [a + Vector2(-20 + i * 6.8, -26), a + Vector2(-13.2 + i * 6.8, -26), a + Vector2(-10.6 + i * 5.4, -37), a + Vector2(-16 + i * 5.4, -37)],
					Color("#f8efd8") if i % 2 else Color("#2d6f9e"))
		"swans":
			for q in [[7.7, 9.3, 1], [8.2, 9.5, -1]]:
				var a := Pen.iso(q[0] + sin(time * .25 + q[0]) * .12, q[1])
				Pen.ellipse(c, a - Vector2(0, 1), 9, 4.6, Color.WHITE)
				c.draw_polyline(PackedVector2Array([a + Vector2(7 * q[2], -2), a + Vector2(10 * q[2], -7), a + Vector2(8 * q[2], -12)]), Color.WHITE, 2.6)
				c.draw_line(a + Vector2(8 * q[2], -12), a + Vector2(12 * q[2], -11), Color("#f08a3c"), 2)
		"flags":
			var p := []
			for i in 4:
				p.append(Pen.iso(6.8 + i * (.95 if sim.stage() > 1 else .66), 5.05, 5))
			for i in 4:
				c.draw_rect(Rect2(p[i] - Vector2(1, 26), Vector2(2, 26)), Color("#6b4a30"))
				if i < 3:
					for j in range(1, 4):
						var u := j / 4.0
						var a: Vector2 = p[i].lerp(p[i + 1], u) + Vector2(0, -25 + 16 * u * (1 - u))
						Pen.poly(c, [a - Vector2(3.4, 0), a + Vector2(3.4, 1), a + Vector2(sin(time * 3 + i + j), 8)], Color(["#c04a36", "#ffd45c", "#2d6f9e"][(i + j) % 3]))


# ---------- moving things ----------

func _walker_at(g: String, n: int) -> Vector2:
	var u: float = sim.s.goods[g].car[n]
	var back := u >= .5
	u = 2.0 - 2.0 * u if back else 2.0 * u
	var p := _along(g, u)
	return p + (Vector2(.16, -.1) if back else Vector2(-.05, .1))


func _along(g: String, u: float) -> Vector2:
	var path: Array = PATHS[g]
	var total := 0.0
	for i in path.size() - 1:
		total += Vector2(path[i][0], path[i][1]).distance_to(Vector2(path[i + 1][0], path[i + 1][1]))
	var r := clampf(u, 0, 1) * total
	for i in path.size() - 1:
		var a := Vector2(path[i][0], path[i][1])
		var b := Vector2(path[i + 1][0], path[i + 1][1])
		var l := a.distance_to(b)
		if r <= l or i == path.size() - 2:
			return a.lerp(b, minf(1.0, r / l))
		r -= l
	return Vector2.ZERO


func _draw_walker(c: CanvasItem, g: String, n: int) -> void:
	var u: float = sim.s.goods[g].car[n]
	var at := _walker_at(g, n)
	var ahead := _along(g, clampf((2.0 - 2.0 * u if u >= .5 else 2.0 * u) + (-.02 if u >= .5 else .02), 0, 1)) - _along(g, 2.0 - 2.0 * u if u >= .5 else 2.0 * u)
	var dir := -1.0 if ahead.x - ahead.y < -.0001 else 1.0
	var a := Pen.iso(at.x, at.y)
	c.draw_set_transform(a - Vector2(0, c.position.y), 0, Vector2(dir * 1.15, 1.15))
	var w := sin(time * 11) if u > 0 else 0.0
	Pen.ellipse(c, Vector2(-2, 0), 15, 4, Color("#24402f45"))
	Pen.poly(c, [Vector2(-17, -11), Vector2(-3, -11), Vector2(-5, -4), Vector2(-15, -4)], Color("#7a5230"))
	c.draw_line(Vector2(-4, -10), Vector2(5, -10), Color("#7a5230"), 1.6)
	if sim.s.goods[g].cargo[n] > 0:
		for q in [[0, 0], [1, 0], [.5, 1]]:
			c.draw_rect(Rect2(-15.5 + q[0] * 6, -16 - q[1] * 4, 5.4, 5), Color(Pen.CRATE[g][1]))
			c.draw_rect(Rect2(-15.5 + q[0] * 6, -16 - q[1] * 4, 5.4, 1.8), Color(Pen.CRATE[g][0]))
	c.draw_circle(Vector2(-10, -4), 4.8, Color("#3d2a1c"))
	c.draw_circle(Vector2(-10, -4), 3.4, Color("#a07446"))
	c.draw_line(Vector2(7, -8), Vector2(7 + w * 3, 0), Color("#3a3f55"), 2.6)
	c.draw_line(Vector2(7, -8), Vector2(7 - w * 3, 0), Color("#3a3f55"), 2.6)
	c.draw_rect(Rect2(3.6, -17, 7, 10.5), Color(COAT[g][0]))
	c.draw_circle(Vector2(7.4, -20), 3.4, Color("#f0c39b"))
	Pen.ellipse(c, Vector2(7.2, -22), 4.6, 1.7, Color(COAT[g][1]))
	Pen.ellipse(c, Vector2(7.2, -22.4), 2.8, 2.8, Color(COAT[g][1]), PI, TAU)


func _draw_ship(c: CanvasItem, i: int) -> void:
	if i >= sim.s.ships.size():
		return
	var s: Dictionary = sim.s.ships[i]
	if s.st == "gone":
		return
	var e := clampf(s.t / sim.b.pier.sail, 0, 1)
	var y: float = [2.9, 6.35][i]
	var side: float = [-1, 1][i]
	var off := 0.0
	if s.st == "in":
		off = 13.0 * (1 - e) * (1 - e)
	elif s.st == "out":
		off = 13.0 * e * e
	y += side * off
	var flip := -side if s.st != "out" else side
	var a := Pen.iso(8.6, y) + Vector2(0, sin(time * 1.6 + i) * 1.4)
	var st: int = sim.stage()
	var size: float = [.8, 1.0, 1.12][st - 1]
	var base := Vector2(0, -c.position.y)
	c.draw_set_transform(base + a, -.42)
	Pen.ellipse(c, Vector2(4, 8) * size, 52 * size, 14 * size, Color("#0f526166"))
	c.draw_set_transform_matrix(Transform2D(Vector2(flip * 1.12, flip * -.5) * size, Vector2(0, 1.12) * size, base + a))
	var hull := Pen.curve(Vector2(-42, -15), Vector2(-34, 9), Vector2(-22, 9)) + Pen.curve(Vector2(26, 9), Vector2(38, 7), Vector2(40, -20)) \
		+ [Vector2(24, -19), Vector2(20, -9), Vector2(-22, -9)]
	Pen.poly(c, hull, Color("#6b3f24"))
	for k in [-3, 2]:
		c.draw_polyline(PackedVector2Array(Pen.curve(Vector2(-34, k - 1), Vector2(0, k + 4), Vector2(36, k - 2))), Color("#8f5a34"), 2)
	c.draw_rect(Rect2(22, -24, 19, 5), Color("#c98b4e"))
	c.draw_rect(Rect2(-42, -19, 14, 4), Color("#c98b4e"))
	var stripe := Color("#2d6f9e") if "sails" in sim.s.chest.deco else Color("#b8402f")
	var masts := [[0.0, 1.0]] if st < 3 else [[-25.0, .62], [0.0, 1.0], [25.0, .62]]
	for m in masts:
		_sail(c, m[0], m[1], s.st != "dock", stripe)
	var p := Vector2(0, sin(time * 3) * 1.5)
	Pen.poly(c, [Vector2(1, -90), Vector2(-17, -85) + p, Vector2(1, -80)], Color("#b8402f"))
	c.draw_rect(Rect2(-.6, -90, 2, 13), Color("#4b2e20"))


func _sail(c: CanvasItem, x: float, k: float, up: bool, stripe: Color) -> void:
	var v := func(px: float, py: float) -> Vector2: return Vector2(x + px * k, -8 + (py + 8) * k)
	c.draw_line(v.call(0, -78), v.call(0, -8), Color("#4b2e20"), 4 * k)
	if up:
		var pts := [v.call(-27, -70), v.call(27, -70)] + Pen.curve(v.call(27, -70), v.call(31, -46), v.call(25, -25)) \
			+ Pen.curve(v.call(25, -25), v.call(0, -18), v.call(-25, -25)) + Pen.curve(v.call(-25, -25), v.call(-33, -46), v.call(-27, -70))
		Pen.poly(c, pts, Color("#f8efd8"))
		for q in [-17, 4]:
			Pen.poly(c, [v.call(q, -70), v.call(q + 12, -70), v.call(q + 12, -22), v.call(q, -22)], stripe)
	else:
		Pen.poly(c, [v.call(-28, -72), v.call(28, -72), v.call(28, -64), v.call(-28, -64)], Color("#f8efd8"))
		for q in [-17, 4]:
			Pen.poly(c, [v.call(q, -72), v.call(q + 11, -72), v.call(q + 11, -64), v.call(q, -64)], stripe)
	c.draw_line(v.call(-29, -72.5), v.call(29, -72.5), Color("#5a3a25"), 3 * k)


func _draw_boat(c: CanvasItem, x: float, y: float) -> void:
	var a := Pen.iso(x, y) + Vector2(0, sin(time * 1.3 + x) * 1.2)
	Pen.ellipse(c, a + Vector2(1, 4), 17, 5, Color("#0f526155"))
	Pen.poly(c, [a + Vector2(-15, -5), a + Vector2(16, -5), a + Vector2(11, 2), a + Vector2(4, 5), a + Vector2(-8, 5)], Color("#2d6f9e"))
	c.draw_rect(Rect2(a.x - 14, a.y - 6, 29, 2.4), Color("#f3e6c0"))
	c.draw_rect(Rect2(a.x - 1, a.y - 28, 2, 23), Color("#4b2e20"))
	Pen.poly(c, [a + Vector2(2, -27), a + Vector2(2, -9), a + Vector2(14, -9)], Color("#f8efd8"))
