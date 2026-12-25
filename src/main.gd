extends Node
## Connects rules, map and interface: time, saving, camera and taps.

const Sim = preload("res://src/sim.gd")
const Map = preload("res://src/map.gd")
const Pen = preload("res://src/pen.gd")
const Txt = preload("res://src/txt.gd")
const Ui = preload("res://src/ui.gd")
const Ads = preload("res://src/ads.gd")
const Sound = preload("res://src/sound.gd")
const Overlay = preload("res://src/overlay.gd")
const SAVE := "user://harbour.json"
const STEP := 0.05
const AWAY_AFTER := 60.0         # a longer gap counts as time away
const VIEW := Rect2(-330, -130, 660, 620)   # how far the middle of the screen may move

var sim
var map: Node2D
var ui
var ads
var overlay
var sound
var cam := Vector2(15, 140)
var zoom := 1.4
var started := false             # false while the title screen is shown
var _pending := {}               # what happened while away, shown after the title screen
var _last := 0.0
var _saved := 0.0
var _stage := 1
var _touches := {}
var _moved := 0.0
var _glide := Vector2.ZERO
var _pinched := false


func _ready() -> void:
	sim = Sim.new(Sim.load_balance())
	_load()
	Txt.setup(sim.s.lang)
	map = Map.new()
	map.sim = sim
	var back := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color("#5fb9b6"), Color("#2f93a0"), Color("#1c6f86")])
	g.gradient.offsets = PackedFloat32Array([0, .55, 1])
	g.fill_to = Vector2(1, 1)
	back.texture = g
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var under := CanvasLayer.new()
	under.layer = -1
	under.add_child(back)
	add_child(under)
	add_child(map)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Ui.new()
	ui.main = self
	overlay = Overlay.new()
	overlay.main = self
	overlay.font = ui.font
	overlay.bold = ui.bold
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(overlay)
	layer.add_child(ui)
	sound = Sound.new()
	sound.main = self
	add_child(sound)
	ads = Ads.new()
	ads.ui = ui
	add_child(ads)
	sim.sold.connect(func(_g, c): overlay.pop("ware", "+" + Txt.num(maxf(1, c))))
	sim.upgraded.connect(_upgraded)
	sim.researched.connect(func(id):
		overlay.pop("scholar", Txt.t("res_done", [Txt.t("r_" + id)]), true)
		effect("research"))
	sim.ship_docked.connect(func(_i): effect("ship_in", _ship_db()))
	sim.ship_loaded.connect(func(i, c, books):
		overlay.pop("ship%d" % i, "+" + Txt.num(c) + (" " + Txt.t("and_book") if books else ""), true)
		effect("ship_out", _ship_db()))
	overlay.visible = false
	cam = Vector2(60, 95)
	zoom = 1.15
	ui.show_title(sim.s.last > 0)
	_stage = sim.stage()
	_last = Time.get_unix_time_from_system()
	var gap: float = _last - sim.s.last if sim.s.last > 0 else 0.0
	_count_visit(gap > AWAY_AFTER or sim.s.last == 0)
	if gap > AWAY_AFTER:
		_come_back(gap)
	elif sim.s.offer >= 1:
		_welcome({"sec": 0.0, "capped": false, "books": 0, "done": ""})


func _upgraded(k: String, lv: int) -> void:
	overlay.pop(k, Txt.t("level", [lv]), lv == 1)
	var doubled: bool = k not in ["ware", "pier"] and sim.milestone_mult(lv) > sim.milestone_mult(lv - 1)
	effect("build" if lv == 1 else "double" if doubled else "buy", 0.0 if lv == 1 or doubled else -9.0)


## Sounds of the town stay silent behind the title screen.
func effect(id: String, db := 0.0) -> void:
	if started:
		sound.play(id, db)


## Ships that load themselves come all the time, so they are much quieter.
func _ship_db() -> float:
	return -11.0 if sim.has("master") else -2.0


## 0 = the middle of the screen is far inland, 1 = out at sea.
func sea_share() -> float:
	var x := (cam.x / 32.0 + cam.y / 16.0) / 2.0
	var y := (cam.y / 16.0 - cam.x / 32.0) / 2.0
	return smoothstep(-6.0, 1.5, x - Map.coast(y))


func today() -> String:
	return Time.get_date_string_from_system()


func _count_visit(new: bool) -> void:
	if new:
		sim.s.stats.visits += 1
	if today() not in sim.s.stats.days:
		sim.s.stats.days.append(today())


# ---------- time ----------

func _process(dt: float) -> void:
	var now := Time.get_unix_time_from_system()
	var gap := now - _last
	_last = now
	if gap > AWAY_AFTER:
		_count_visit(true)
		_come_back(gap)
	elif gap > 0:
		sim.s.stats.play += gap
		var left := gap
		while left > 0:   # small steps keep carriers exact, also after a short pause
			sim.step(minf(STEP, left))
			left -= STEP
	if sim.stage() != _stage:
		if sim.stage() > _stage:
			overlay.pop("ware", Txt.t("new_stage", [Txt.t("stage_%d" % sim.stage())]), true)
			effect("stage")
		_stage = sim.stage()
	if now - _saved > 5:
		save()
	if _touches.is_empty() and _glide.length() > 4:
		cam -= _glide * dt / zoom
		_glide *= exp(-5 * dt)
	cam = cam.clamp(VIEW.position, VIEW.end)
	map.scale = Vector2.ONE * zoom
	map.position = _middle() - cam * zoom


func come_back_test(sec: float) -> void:
	_come_back(sec)


func _come_back(sec: float) -> void:
	var r: Dictionary = sim.come_back(sec)
	if sim.s.offer >= 1 or r.done != "" or r.books > 0:
		_welcome(r)
	save()


func _welcome(r: Dictionary) -> void:
	if started:
		ui.welcome(r)
		return
	if _pending:   # away twice before the player tapped start
		r.sec += _pending.sec
		r.books += _pending.books
		r.capped = r.capped or _pending.capped
		r.done = r.done if r.done != "" else _pending.done
	_pending = r


## Leaves the title screen.
func start_game() -> void:
	if started:
		return
	started = true
	overlay.visible = true
	ui.hide_title()
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "cam", Vector2(15, 140), .7)
	tw.tween_property(self, "zoom", 1.4, .7)
	if _pending:
		ui.welcome(_pending)
		_pending = {}


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if sim:
				save()
		NOTIFICATION_WM_GO_BACK_REQUEST:   # Android back button
			if ui and not ui.back():
				save()
				get_tree().quit()


# ---------- saving ----------

## Writes to a second file first, so a crash while saving never destroys the old save.
func save() -> void:
	_saved = Time.get_unix_time_from_system()
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_error("Cannot save: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(sim.to_json(_saved))
	f.close()
	if FileAccess.file_exists(SAVE):
		DirAccess.copy_absolute(SAVE, SAVE + ".bak")
	DirAccess.rename_absolute(SAVE + ".tmp", SAVE)


func _load() -> void:
	for path in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(path) and sim.from_json(FileAccess.get_file_as_string(path)):
			return


func start_over() -> void:
	var keep := {}
	for k in ["lang", "music", "sound", "pack"]:
		keep[k] = sim.s[k]
	sim.s = sim.fresh()
	sim.s.merge(keep, true)
	_stage = 1
	_count_visit(true)
	save()


# ---------- camera and taps ----------

func _middle() -> Vector2:
	return get_viewport().get_visible_rect().size * Vector2(.5, .57)


func to_screen(x: float, y: float, z: float) -> Vector2:
	return map.position + Pen.iso(x, y, z) * map.scale.x


func look_at_spot(id: String) -> void:
	var q: Array = Map.SPOTS[id]
	var to := Pen.iso(q[0], q[1], q[2]) + Vector2(0, get_viewport().get_visible_rect().size.y * .2 / zoom)
	_glide = Vector2.ZERO
	create_tween().tween_property(self, "cam", to, .35).set_trans(Tween.TRANS_SINE)


func _unhandled_input(e: InputEvent) -> void:
	if not started:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			if _touches.is_empty():
				_moved = 0.0
				_pinched = false
			_touches[e.index] = e.position
			_glide = Vector2.ZERO
			_pinched = _pinched or _touches.size() > 1
		elif _touches.has(e.index):
			_touches.erase(e.index)
			if _touches.is_empty() and _moved < 12 and not _pinched and not e.canceled:
				_tap(e.position)
	elif e is InputEventScreenDrag and _touches.has(e.index):
		if _touches.size() == 1:
			_moved += e.relative.length()
			if _moved >= 12:
				cam -= e.relative / zoom
				_glide = e.velocity if not _pinched else Vector2.ZERO
		elif _touches.size() == 2:
			var other: Vector2 = _touches[_touches.keys().filter(func(k): return k != e.index)[0]]
			var before: float = _touches[e.index].distance_to(other)
			_zoom(e.position.distance_to(other) / maxf(1, before), (e.position + other) / 2)
		_touches[e.index] = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom(1.1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else .9, e.position)


func _zoom(by: float, at: Vector2) -> void:
	var z := clampf(zoom * by, .8, 2.4)
	cam += (at - _middle()) * (1 / zoom - 1 / z)
	zoom = z


func spot_at(p: Vector2) -> String:
	for i in range(overlay.hits.size() - 1, -1, -1):
		if overlay.hits[i][0].has_point(p):
			return overlay.hits[i][1]
	var best := ""
	var score := 1.0
	for id in Map.SPOTS:
		if id.begins_with("ship"):
			var i := int(id.right(1))
			if i >= sim.s.ships.size() or sim.s.ships[i].st != "dock":
				continue
		var q: Array = Map.SPOTS[id]
		var d: Vector2 = (p - to_screen(q[0], q[1], q[2])).abs() / (Vector2(q[3], q[4]) * zoom)
		if maxf(d.x, d.y) < score:
			score = maxf(d.x, d.y)
			best = id
	return best


func _tap(p: Vector2) -> void:
	var id := spot_at(p)
	if id != "" or ui.open_id != "":
		sound.tap()
	if id.begins_with("ship"):
		tap_ship(int(id.right(1)))
	elif id == "" or id == ui.open_id:
		ui.show_sheet("")
	else:
		ui.show_sheet(id)
		look_at_spot(id)


func tap_ship(i: int) -> void:
	if sim.load_ship(i) > 0:
		save()
		return
	var ship: Dictionary = sim.s.ships[i]
	if ship.st != "dock":
		return
	if ship.orders.size() > 1:
		ui.show_sheet("ship%d" % i)
		return
	var o: Dictionary = sim.order_of(ship)
	for g in o:
		if ship.held.get(g, 0.0) < o[g]:
			overlay.pop("ship%d" % i, Txt.t("more_needed", [Txt.t(g)]))
			sound.play("no")
			return


# ---------- what the yellow arrows show ----------

func shelf_blocked() -> bool:
	return sim.s.books >= sim.shelf() and sim.open_projects().any(func(q): return sim.books_in(q.id) < q.books)


func can_buy(id: String) -> bool:
	match id:
		"chest":
			return sim.chest_free("free", today())
		"scholar":
			return sim.open_projects().any(func(q):
				var need: int = int(q.books) - sim.books_in(q.id)
				return sim.can_start(q.id) or (need > 0 and (sim.s.books >= need or sim.s.books >= sim.shelf())))
		"ware", "pier":
			return not sim.busy(id) and sim.s.coins >= sim.cost_at(id, sim.level(id))
	return [id, id + "_c"].any(func(k): return sim.can_use(k) and not sim.busy(k) and sim.s.coins >= sim.cost_at(k, sim.level(k)))
