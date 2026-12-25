extends Control
## Labels, ship bubbles and floating numbers on top of the map, always at readable size.

const Pen = preload("res://src/pen.gd")
const Txt = preload("res://src/txt.gd")
const Map = preload("res://src/map.gd")
const DARK := Color("#0a3540d0")
const RED := Color("#a93a2c")

var main
var font: Font
var bold: Font
var hits := []       # [Rect2, spot id], newest on top
var floats := []


func pop(spot: String, text: String, big := false) -> void:
	floats.append({"spot": spot, "s": text, "big": big, "t": 0.0})
	if floats.size() > 14:
		floats.pop_front()


func _process(dt: float) -> void:
	for f in floats:
		f.t += dt
	floats = floats.filter(func(f): return f.t < 1.8)
	queue_redraw()


func _draw() -> void:
	var sim = main.sim
	hits.clear()
	for id in Map.TAGS:
		_spot(sim, id)
	for i in sim.s.ships.size():
		if sim.s.ships[i].st == "dock":
			_bubble(sim, i)
	for f in floats:
		var q: Array = Map.SPOTS[f.spot]
		var at: Vector2 = main.to_screen(q[0], q[1], 46) - Vector2(0, f.t * 30)
		var a := clampf(2.6 - f.t * 1.5, 0, 1)
		var px := 24 if f.big else 16
		var w := bold.get_string_size(f.s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		at.x = clampf(at.x - w / 2, 8, maxf(8, size.x - w - 8))
		draw_string_outline(bold, at, f.s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(.04, .21, .25, a))
		draw_string(bold, at, f.s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, .88, .54, a) if f.big else Color(1, 1, 1, a))


func _spot(sim, id: String) -> void:
	var name := Txt.t("b_" + id)
	var icon := "up" if main.can_buy(id) else ""
	var color := DARK
	if sim.goods.has(id):
		if sim.s.goods[id].lv == 0:
			if not sim.is_open(id):
				icon = "lock"
				color = Color("#0a354090")
		elif sim.is_full(id):
			name += ": " + Txt.t("full")
			color = RED
		else:
			var m: String = sim.missing_ingredient(id)
			if m != "":
				name += ": " + Txt.t("needs", [Txt.t(m)])
				color = RED
	elif id == "scholar":
		name = Txt.t("scholar")
		if sim.s.res.cur != "":
			name += " …" if sim.research_waits_for_goods() else " " + Txt.clock(sim.s.res.left)
		if main.shelf_blocked():
			name = Txt.t("books_full")
			color = RED
	elif id == "chest":
		name = Txt.t("chest")
	elif id == "pier" and sim.s.ships.all(func(s): return s.st == "gone"):
		var t := 1e9
		for s in sim.s.ships:
			t = minf(t, sim.ship_wait() / sim.pace() - s.t)
		name = Txt.t("next_ship", [maxi(1, ceili(t))])
	if sim.busy(id) and color != RED:
		name += " " + Txt.clock(sim.job_left(id) / sim.pace())
	var q: Array = main.map.tag(id)
	var at: Vector2 = main.to_screen(q[0], q[1], q[2])
	var w := bold.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + (32 if icon else 14)
	var r := Rect2(at - Vector2(w / 2, 11), Vector2(w, 22))
	if not Rect2(Vector2.ZERO, size).intersects(r):
		return
	_plate(r, color)
	draw_string(bold, r.position + Vector2(7, 16), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	if sim.busy(id):   # progress of the level being built
		var done := clampf(1.0 - sim.s.jobs[id].left / sim.build_sec(id, sim.level(id)), 0, 1)
		draw_rect(Rect2(r.position.x + 7, r.end.y - 4, w - 14, 2), Color("#ffffff40"))
		draw_rect(Rect2(r.position.x + 7, r.end.y - 4, (w - 14) * done, 2), Color("#ffd45c"))
	if icon:
		Pen.icon(self, icon, Vector2(r.end.x - 12, at.y), 16)
	hits.append([r.grow(6), id])


func _bubble(sim, i: int) -> void:
	var ship: Dictionary = sim.s.ships[i]
	var o: Dictionary = sim.order_of(ship)
	var go: bool = sim.ship_ready(i)
	var lines := []
	if go:
		lines.append(["", Txt.t("tap_load")])
	else:
		for g in o:
			lines.append([g, "%s / %s" % [Txt.num(minf(ship.held.get(g, 0.0), o[g])), Txt.num(o[g])]])
	lines.append(["coin", ("+" if go else "") + Txt.num(sim.order_value(o))])
	if ship.orders.size() > 1 and not go:
		lines.append(["", "⇄ 2"])
	var w := 0.0
	for l in lines:
		w = maxf(w, font.get_string_size(l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + (22 if l[0] else 0))
	var h := lines.size() * 20.0 + 10
	var q: Array = Map.SPOTS["ship%d" % i]
	var at: Vector2 = main.to_screen(q[0], q[1], 104 if i == 0 else -34)   # the second one hangs below its ship
	var r := Rect2(at - Vector2(w / 2 + 10, h if i == 0 else 0.0), Vector2(w + 20, h))
	if at.x > -20 and at.x < size.x + 20:   # stay readable at the edge of the screen
		r.position.x = clampf(r.position.x, 6, maxf(6, size.x - r.size.x - 6))
	_plate(Rect2(r.position + Vector2(0, 2), r.size), Color("#0a354055"))
	_plate(r, RED if go else Color.WHITE)
	for j in lines.size():
		var p := r.position + Vector2(10, 5 + j * 20)
		var done: bool = o.has(lines[j][0]) and ship.held.get(lines[j][0], 0.0) >= o[lines[j][0]] - .001
		if lines[j][0]:
			Pen.icon(self, lines[j][0], p + Vector2(8, 10), 16)
			p.x += 22
		draw_string(bold if go or done else font, p + Vector2(0, 16), lines[j][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
			Color.WHITE if go else Color("#0f6473") if done else Color("#17303a"))
	hits.append([r, "ship%d" % i])


var _box := StyleBoxFlat.new()

func _plate(r: Rect2, color: Color) -> void:
	_box.bg_color = color
	_box.set_corner_radius_all(8)
	draw_style_box(_box, r)
