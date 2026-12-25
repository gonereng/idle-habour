extends Control
## Everything that lies on top of the map: numbers, the building sheet and dialogs.

const Txt = preload("res://src/txt.gd")
const Pen = preload("res://src/pen.gd")
const SEA := Color("#0f6473")
const INK := Color("#17303a")
const SOFT := Color("#526a72")
const TINT := Color("#e4f1f0")
const BRICK := Color("#a93a2c")
const LINE := Color("#d5e2e2")


class Icon extends Control:
	var id := ""
	func _init(what: String, px := 22) -> void:
		id = what
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		Pen.icon(self, id, size / 2, minf(size.x, size.y))


var main
var sim: get = _sim
var font: Font = load("res://fonts/alegreya-sans-latin-500-normal.woff2")
var bold: Font = load("res://fonts/alegreya-sans-latin-800-normal.woff2")
var fancy: Font = load("res://fonts/grenze-gotisch-latin-600-normal.woff2")
var open_id := ""

var _safe := MarginContainer.new()
var _hud := {}
var _sheet := PanelContainer.new()
var _body := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _shape := ""             # layout of the open sheet; it is rebuilt when this changes
var _live := []              # callables that refresh the open sheet
var _found := ""
var _dialogs := []
var _tick := 0.0
var _title: Control


func _sim():
	return main.sim


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = _make_theme()
	_build_hud()
	_build_sheet()
	get_viewport().size_changed.connect(_fit)
	_fit()


# ---------- building blocks ----------

func _flat(color: Color, radius := 10, px := 14, py := 8) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.content_margin_left = px
	b.content_margin_right = px
	b.content_margin_top = py
	b.content_margin_bottom = py
	return b


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 17
	t.set_color("font_color", "Label", INK)
	_style_type(t, "Button", SEA, Color.WHITE)
	for v in [["Plain", TINT, INK], ["Dark", Color("#0a3540c8"), Color.WHITE], ["White", Color.WHITE, INK], ["Red", BRICK, Color.WHITE]]:
		t.set_type_variation(v[0], "Button")
		_style_type(t, v[0], v[1], v[2])
	t.set_stylebox("panel", "PanelContainer", _flat(Color.WHITE, 16, 16, 12))
	t.set_stylebox("background", "ProgressBar", _flat(TINT, 4, 0, 0))
	t.set_stylebox("fill", "ProgressBar", _flat(Color("#2f93a0"), 4, 0, 0))
	var line := StyleBoxLine.new()
	line.color = LINE
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 13)
	return t


func _style_type(t: Theme, type: String, back: Color, ink: Color) -> void:
	t.set_font("font", type, bold)
	t.set_stylebox("normal", type, _flat(back))
	t.set_stylebox("hover", type, _flat(back))
	t.set_stylebox("pressed", type, _flat(back.darkened(.18)))
	t.set_stylebox("disabled", type, _flat(TINT if type in ["Button", "Plain"] else back))
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, type, ink)
	t.set_color("font_disabled_color", type, Color("#7d9399") if type in ["Button", "Plain"] else ink)


func _label(text := "", px := 17, color := INK, f: Font = null, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -1)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	if f:
		l.add_theme_font_override("font", f)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


func _button(text: String, act: Callable, style := "Button") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = style
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(func(): main.sound.tap())
	b.pressed.connect(act)
	return b


func _wide(b: Button) -> Button:
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	return b


func _bar(h := 6) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1
	p.step = 0
	p.custom_minimum_size = Vector2(30, h)
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p


func _box(vertical: bool, gap: int, children := []) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	b.mouse_filter = MOUSE_FILTER_IGNORE
	for c in children:
		b.add_child(c)
	return b


# ---------- top of the screen ----------

func _build_hud() -> void:
	var fade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color("#0a3540d9"), Color("#0a354000")])
	g.fill_to = Vector2(0, 1)
	fade.texture = g
	fade.mouse_filter = MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	fade.custom_minimum_size.y = 190
	add_child(fade)
	_hud.fade = fade
	fade.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_safe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_safe.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_safe)
	_safe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.title = _label("", 21, Color.WHITE, fancy, false)
	_hud.coins = _label("", 36, Color.WHITE, bold, false)
	_hud.rate = _label("", 15, Color.WHITE, null, false)
	_hud.books = _label("", 15, Color.WHITE, bold, false)
	_hud.goal = _button("", func():
		var c: float = sim.take_goal()
		if c > 0:
			main.overlay.pop("ware", "+" + Txt.num(c), true)
			main.sound.play("coins")
			main.save()
			refresh(), "Red")
	_hud.goal.custom_minimum_size = Vector2(205, 46)
	_hud.goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud.goal.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hud.goal.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_hud.goal.add_theme_font_size_override("font_size", 16)
	_hud.boost = _button("", func(): main.ads.show_ad("boost", func(ok):
		if ok:
			sim.count_ad("boost")
			sim.start_boost()), "White")
	_hud.boost.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hud.boost.add_theme_font_size_override("font_size", 15)
	_hud.gear = _button("", settings, "Dark")
	_hud.gear.size_flags_horizontal = SIZE_SHRINK_END
	_hud.found = _button("", found_dialog, "Red")
	_hud.found.size_flags_horizontal = SIZE_SHRINK_END
	var left := _box(true, 0, [_hud.title, _hud.coins, _hud.rate, _box(false, 5, [Icon.new("book", 16), _hud.books]), _hud.goal])
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	var right := _box(true, 8, [_hud.gear, _hud.boost, _hud.found])
	var row := _box(false, 10, [left, right])
	row.size_flags_vertical = SIZE_SHRINK_BEGIN
	_safe.add_child(row)


## Keeps clear of camera holes and rounded corners.
func _fit() -> void:
	var view := get_viewport_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	var top := 0.0
	var low := 0.0
	if OS.has_feature("mobile") and win.y > 0:
		var a := DisplayServer.get_display_safe_area()
		top = maxf(0, a.position.y) * view.y / win.y
		low = maxf(0, win.y - a.end.y) * view.y / win.y
	for q in [["left", 14.0], ["right", 14.0], ["top", 10 + top], ["bottom", 12 + low]]:
		_safe.add_theme_constant_override("margin_" + q[0], int(q[1]))
	_place_sheet.call_deferred()


func _process(dt: float) -> void:
	_tick -= dt
	if _tick <= 0:
		_tick = .15
		refresh()


func refresh() -> void:
	_hud.title.text = Txt.t("title") + (" · " + Txt.t("harbour_n", [sim.s.harbours + 1]) if sim.s.harbours else "")
	_hud.coins.text = Txt.num(sim.s.coins)
	_hud.rate.text = Txt.t("rate", [Txt.small(sim.flow() * sim.pace())])
	_hud.books.text = Txt.t("books_of", [sim.s.books, sim.shelf()])
	_hud.gear.text = Txt.t("settings")
	_hud.found.visible = sim.has("harbour")
	_hud.found.text = Txt.t("r_harbour")
	_hud.found.theme_type_variation = "Red" if sim.can_found() else "Dark"
	var i: int = sim.goal_index()
	var ok: bool = i >= 0 and sim.goal_done(i)
	_hud.goal.text = Txt.t("goals_done") if i < 0 else goal_text(i) + "\n" + (Txt.t("goal_take", [Txt.num(sim.goal_prize())]) if ok else "+" + Txt.t("coins", [Txt.num(sim.goal_prize())]))
	_hud.goal.disabled = not ok
	_hud.goal.theme_type_variation = "White" if ok else "Red"
	var sub: String
	if sim.s.boost > 0:
		sub = Txt.t("left", [Txt.clock(sim.s.boost)])
	elif sim.s.pause > 0:
		sub = Txt.t("again_in", [ceili(sim.s.pause)])
	else:
		sub = Txt.t("boost_ad")
	_hud.boost.text = Txt.t("boost") + "\n" + sub
	_hud.boost.disabled = not sim.can_boost()
	if open_id:
		var shape := _sheet_shape()
		if shape != _shape:
			_shape = shape
			_fill_sheet()
		for f in _live:
			f.call()
		_place_sheet()


func goal_text(i: int) -> String:
	var g: Dictionary = sim.b.goals[i]
	match g.id:
		"level": return Txt.t("goal_level", [Txt.t("b_" + g.of), int(g.n)])
		"build": return Txt.t("goal_build", [Txt.t("b_" + g.of)])
		"total": return Txt.t("goal_total", [Txt.num(g.n)])
		"ships", "research":
			var one: String = {"ships": "goal_ship1", "research": "goal_research1"}[g.id]
			return Txt.t(one) if g.n == 1 else Txt.t("goal_" + g.id, [int(g.n)])
	return Txt.t("goal_" + g.id)


# ---------- title screen ----------

## Lies over the running town, so the player sees their own harbour.
func show_title(has_save: bool) -> void:
	if _title:
		_title.queue_free()
	_hud.fade.visible = false
	_safe.visible = false
	_title = Control.new()
	add_child(_title)
	_title.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_title.mouse_filter = MOUSE_FILTER_STOP
	for low in [false, true]:   # darker at the top and bottom, the town stays clear in between
		var shade := TextureRect.new()
		var g := GradientTexture2D.new()
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([Color("#0a3540f0"), Color("#0a354000")])
		g.fill_from = Vector2(0, 1 if low else 0)
		g.fill_to = Vector2(0, 0 if low else 1)
		shade.texture = g
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.mouse_filter = MOUSE_FILTER_IGNORE
		_title.add_child(shade)
		shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		shade.anchor_top = .62 if low else 0.0
		shade.anchor_bottom = 1.0 if low else .42
	var name := _label(Txt.t("title"), 62, Color.WHITE, fancy, false)
	var line := _label(Txt.t("tagline"), 19, Color("#e4f1f0"), null, false)
	var parts := [name, line]
	if has_save:
		var place: String = Txt.t("stage_%d" % sim.stage())
		if sim.s.harbours:
			place += " · " + Txt.t("harbour_n", [sim.s.harbours + 1])
		parts.append(_label(place, 17, Color("#ffe08a"), bold, false))
	for l in parts:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var play := _button(Txt.t("continue" if has_save else "play"), main.start_game, "Red")
	play.custom_minimum_size = Vector2(230, 62)
	play.add_theme_font_size_override("font_size", 24)
	play.size_flags_horizontal = SIZE_SHRINK_CENTER
	var lang := _button(Txt.t("other_lang"), func():
		sim.s.lang = "en" if Txt.lang == 1 else "de"
		Txt.setup(sim.s.lang)
		main.save()
		show_title(has_save), "Dark")
	lang.custom_minimum_size = Vector2(120, 46)
	lang.size_flags_horizontal = SIZE_SHRINK_CENTER
	var version := _label("Version " + str(ProjectSettings.get_setting("application/config/version")), 14, Color("#ffffffb0"), null, false)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	var frame := MarginContainer.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	_title.add_child(frame)
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_top", _safe.get_theme_constant("margin_top") + 60)
	frame.add_theme_constant_override("margin_bottom", _safe.get_theme_constant("margin_bottom") + 14)
	frame.add_child(_box(true, 12, [_box(true, 2, parts), gap, play, lang, version]))


func hide_title() -> void:
	_hud.fade.visible = true
	_safe.visible = true
	var t := _title
	_title = null
	t.mouse_filter = MOUSE_FILTER_IGNORE
	for b in t.find_children("*", "Button", true, false):
		b.mouse_filter = MOUSE_FILTER_IGNORE
	var tw := t.create_tween()
	tw.tween_property(t, "modulate:a", 0.0, .4)
	tw.tween_callback(t.queue_free)


# ---------- the sheet at the bottom ----------

func _build_sheet() -> void:
	_sheet.visible = false
	_sheet.mouse_filter = MOUSE_FILTER_STOP
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 4)
	_scroll.add_child(_body)
	_sheet.add_child(_scroll)
	add_child(_sheet)


func _place_sheet() -> void:
	if not _sheet.visible:
		return
	var view := get_viewport_rect().size
	var w := minf(480, view.x - 20)
	var h := minf(_body.get_combined_minimum_size().y, view.y * .56)
	_scroll.custom_minimum_size = Vector2(0, h)
	_sheet.size = Vector2(w, h + 24)
	_sheet.position = Vector2((view.x - w) / 2, view.y - h - 24 - _safe.get_theme_constant("margin_bottom"))


func show_sheet(id: String) -> void:
	open_id = id
	_found = ""
	_shape = ""
	_scroll.scroll_vertical = 0
	_sheet.visible = id != ""
	refresh()


## Android back button. True if something was closed.
func back() -> bool:
	if _dialogs:
		var d = _dialogs.back()
		d.cancel.call()
		return true
	if open_id:
		show_sheet("")
		return true
	return false


func _sheet_shape() -> String:
	var base := "%s|%d|%s|" % [open_id, Txt.lang, _found]
	if open_id == "scholar":
		var s: String = base + sim.s.res.cur + str(sim.research_waits_for_goods()) + str(sim.s.books) + str(sim.s.res.done.size())
		for q in sim.open_projects():
			s += "%s%d%s" % [q.id, sim.books_in(q.id), sim.can_start(q.id)]
		return s
	if open_id == "chest":
		return base + "%s%s%s" % [sim.chest_free("free", main.today()), sim.chest_free("ad", main.today()), sim.s.chest.deco]
	if open_id.begins_with("ship"):
		var ship: Dictionary = sim.s.ships[int(open_id.right(1))]
		return base + "%s%d%d" % [ship.st, ship.pick, sim.s.ship_n]
	if sim.goods.has(open_id):
		return base + "%s%s" % [sim.is_open(open_id), sim.s.goods[open_id].lv > 0]
	return base


func _head(title: String) -> Label:
	var x := _button("×", show_sheet.bind(""), "Plain")
	x.add_theme_font_size_override("font_size", 26)
	x.custom_minimum_size = Vector2(46, 46)
	x.size_flags_vertical = SIZE_SHRINK_BEGIN
	var sub := _label("", 15, SOFT)
	var col := _box(true, 0, [_label(title, 22, INK, bold), sub])
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_child(_box(false, 8, [col, x]))
	return sub


func _fill_sheet() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_live.clear()
	if open_id == "scholar":
		_fill_scholar()
	elif open_id == "chest":
		_fill_chest()
	elif open_id.begins_with("ship"):
		_fill_orders(int(open_id.right(1)))
	elif sim.goods.has(open_id) and not sim.is_open(open_id):
		_fill_locked()
	else:
		_fill_upgrades()


func _fill_locked() -> void:
	var need: String = sim.b.goods[open_id].research
	_head(Txt.t("b_" + open_id)).text = Txt.t("locked", [Txt.t("r_" + need)])
	_body.add_child(_label(Txt.t("locked_what")))
	_body.add_child(_label(Txt.t("sells_for", [Txt.num(sim.price(open_id))]), 15, SOFT))
	_body.add_child(_wide(_button(Txt.t("to_scholar"), func():
		show_sheet("scholar")
		main.look_at_spot("scholar"))))


func _fill_upgrades() -> void:
	var id := open_id
	var sub := _head(Txt.t("b_" + id))
	var keys := [id]
	if sim.goods.has(id):
		if sim.s.goods[id].lv > 0:
			keys.append(id + "_c")
		_live.append(func(): _workshop_status(id, sub))
	elif id == "pier":
		_live.append(func():
			var s: Dictionary = sim.s.ships[0]
			sub.text = Txt.t("next_ship", [maxi(1, ceili(sim.ship_wait() / sim.pace() - s.t))]) if s.st == "gone" else Txt.t({"dock": "ship_waits", "in": "ship_comes", "out": "ship_leaves"}[s.st]))
	else:
		sub.text = Txt.t("in_stock")
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 12)
		for g in sim.goods:
			if sim.s.goods[g].lv > 0:
				var l := _label("", 15, INK, null, false)
				flow.add_child(_box(false, 4, [Icon.new(g, 18), l]))
				_live.append(func(): l.text = "%s / %s" % [Txt.num(sim.s.goods[g].stock), Txt.num(sim.keep_of(g))])
		_body.add_child(flow)
	if not sim.goods.has(id) or sim.s.goods[id].lv > 0:
		var seg := _box(false, 4)
		for q in [[1, "×1"], [10, "×10"], [0, Txt.t("max")]]:
			var b := _button(q[1], func():
				sim.s.qty = q[0]
				refresh())
			b.custom_minimum_size = Vector2(56, 40)
			seg.add_child(b)
			_live.append(func(): b.theme_type_variation = "Button" if sim.s.qty == q[0] else "Plain")
		_body.add_child(seg)
	for k in keys:
		_upgrade_row(k)


func _workshop_status(id: String, sub: Label) -> void:
	var bad := false
	if sim.s.goods[id].lv == 0:
		sub.text = Txt.t("not_built")
	elif sim.is_full(id):
		sub.text = Txt.t("storage_full")
		bad = true
	elif sim.missing_ingredient(id) != "":
		sub.text = Txt.t("missing", [Txt.t(sim.missing_ingredient(id))])
		bad = true
	else:
		sub.text = Txt.t("storage", [Txt.num(sim.s.goods[id].buf), Txt.num(sim.room(id))])
	sub.add_theme_color_override("font_color", BRICK if bad else SOFT)


func _upgrade_row(k: String) -> void:
	_body.add_child(HSeparator.new())
	var carrier := k.ends_with("_c")
	var name := _label(Txt.t("carrier" if carrier else "b_" + k), 17, INK, bold)
	var what := _label("", 15, SOFT)
	var bar := _bar()
	var mile := _label("", 14, SOFT, null, false)
	var mile_row := _box(false, 8, [bar, mile])
	var job_bar := _bar()
	var job := _label("", 14, SOFT, null, false)
	var col := _box(true, 1, [name, what, mile_row, _box(false, 8, [job_bar, job])])
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	var b := _button("", func():
		var before: int = sim.level(k)
		if sim.buy(k, sim.s.qty):
			var doubled: bool = k not in ["ware", "pier"] and sim.milestone_mult(sim.level(k)) > sim.milestone_mult(before)
			main.sound.play("double" if doubled else "buy")
			if carrier:
				main.overlay.pop(k.trim_suffix("_c"), Txt.t("level", [sim.level(k)]))
			main.save()
			refresh())
	b.custom_minimum_size = Vector2(122, 54)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	_body.add_child(_box(false, 12, [col, b]))
	_live.append(func():
		var lv: int = sim.level(k)
		var d: Dictionary = sim.deal(k, sim.s.qty)
		name.text = Txt.t("carrier" if carrier else "b_" + k) + (" · " + Txt.t("level", [lv]) if lv else "")
		what.text = _effect(k)
		var next: int = 0 if k in ["ware", "pier"] or lv == 0 else sim.next_milestone(lv)
		mile_row.visible = next > 0
		if next:
			var from := 0.0
			for m in sim.b.milestones:
				if m <= lv:
					from = m
			bar.value = (lv - from) / (next - from)
			mile.text = Txt.t("doubles_at", [next])
		job.visible = not carrier
		job_bar.visible = sim.busy(k)
		if sim.busy(k):
			var left: float = sim.s.jobs[k].left
			var clock := Txt.clock(left / sim.pace())
			job_bar.value = 1.0 - left / sim.build_sec(k, lv)
			job.text = Txt.t("next_level", [lv + 1, clock]) if lv else Txt.t("first_level", [clock])
			b.text = Txt.t("building") + "\n" + Txt.clock(sim.job_left(k) / sim.pace())
			b.disabled = true
			return
		job.text = Txt.t("takes", [Txt.clock(sim.build_sum(k, lv, d.n) / sim.pace())])
		b.text = Txt.num(ceilf(d.cost)) + "\n" + (Txt.t("build") if lv == 0 else Txt.t("plus_level" if d.n == 1 else "plus_levels", [d.n]))
		b.disabled = sim.s.coins < d.cost)


func _effect(k: String) -> String:
	if k == "ware":
		return Txt.t("keeps", [Txt.num(sim.capacity())])
	if k == "pier":
		return Txt.t("ship_every", [roundi(sim.ship_wait())])
	if k.ends_with("_c"):
		var g := k.trim_suffix("_c")
		return Txt.t("carries", [Txt.small(sim.haul(g)), Txt.small(sim.load_size(g))])
	if sim.s.goods[k].lv == 0:
		var from := Txt.goods_list(sim.b.goods[k].needs)
		return (Txt.t("locked", [from]) + ". " if from else "") + Txt.t("sells_for", [Txt.num(sim.price(k))])
	if sim.b.goods[k].needs.is_empty():
		return Txt.t("makes", [Txt.small(sim.prod(k))])
	return Txt.t("makes_from", [Txt.small(sim.prod(k)), Txt.goods_list(sim.b.goods[k].needs)])


# ---------- ship orders ----------

func _fill_orders(i: int) -> void:
	var ship: Dictionary = sim.s.ships[i]
	var sub := _head(Txt.t("orders"))
	if ship.st != "dock":
		sub.text = Txt.t("ship_leaves")
		return
	for n in ship.orders.size():
		var o: Dictionary = ship.orders[n]
		_body.add_child(HSeparator.new())
		var goods := _box(true, 2)
		for g in o:
			var l := _label("", 17, INK, null, false)
			goods.add_child(_box(false, 6, [Icon.new(g), l]))
			_live.append(func():
				if ship.st == "dock":
					l.text = "%s / %s  %s" % [Txt.num(minf(ship.held.get(g, 0.0), o[g])) if ship.pick == n else "0", Txt.num(o[g]), Txt.t(g)])
		goods.add_child(_box(false, 6, [Icon.new("coin"), _label(Txt.num(sim.order_value(o)), 17, INK, bold, false)]))
		goods.size_flags_horizontal = SIZE_EXPAND_FILL
		var b := _button(Txt.t("chosen" if ship.pick == n else "choose"), func():
			sim.pick_order(i, n)
			refresh())
		b.disabled = ship.pick == n
		b.custom_minimum_size.x = 110
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		_body.add_child(_box(false, 10, [goods, b]))


# ---------- scholar ----------

func _fill_scholar() -> void:
	var sub := _head(Txt.t("b_scholar"))
	var full: bool = main.shelf_blocked()
	sub.text = Txt.t("shelf_full", [sim.s.books]) if full else Txt.t("shelf", [sim.s.books, sim.shelf()])
	sub.add_theme_color_override("font_color", BRICK if full else SOFT)
	var cur: String = sim.s.res.cur
	if cur:
		_running(cur)
	var av: Array = sim.open_projects()
	for q in av:
		_project_row(q, cur != "")
	if cur and av:
		_body.add_child(_label(Txt.t("one_project"), 14, SOFT))
	var names := func(list: Array) -> String: return ", ".join(list.map(func(x): return Txt.t("r_" + x)))
	var later: Array = sim.later_projects().map(func(q): return q.id)
	if later:
		_body.add_child(_label(Txt.t("later", [names.call(later)]), 14, SOFT))
	if sim.s.res.done:
		_body.add_child(_label(Txt.t("finished", [names.call(sim.s.res.done)]), 14, SOFT))


func _running(cur: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(TINT, 12, 12, 10))
	var left := _label("", 17, INK, bold, false)
	var bar := _bar(8)
	bar.add_theme_stylebox_override("background", _flat(Color.WHITE, 4, 0, 0))
	var col := _box(true, 6, [_box(false, 8, [_label(Txt.t("r_" + cur), 17, INK, bold), left]), _label(Txt.t("w_" + cur), 15, SOFT), bar])
	p.add_child(col)
	_body.add_child(p)
	var sec: float = sim.project(cur).sec
	if sim.research_waits_for_goods():
		var l := _label("", 15, BRICK, bold)
		col.add_child(l)
		_live.append(func(): l.text = Txt.t("waits_goods", [Txt.goods_list(sim.s.res.wants)]))
	else:
		var b := _wide(_button("", func(): main.ads.show_ad("research", func(ok):
			if ok:
				sim.count_ad("research")
				sim.cut_research(main.today())
				main.save()), "White"))
		b.add_theme_font_size_override("font_size", 15)
		col.add_child(b)
		_live.append(func():
			b.text = Txt.t("cut", [sim.cuts_left(main.today())])
			b.visible = sim.s.res.left >= sim.b.research_ad.min_left
			b.disabled = not sim.can_cut(main.today()))
	_live.append(func():
		left.text = Txt.t("time_left", [Txt.clock(sim.s.res.left)])
		bar.value = 1.0 - sim.s.res.left / sec)


func _project_row(q: Dictionary, busy: bool) -> void:
	_body.add_child(HSeparator.new())
	var given: int = sim.books_in(q.id)
	var need: int = int(q.books) - given
	var bar := _bar()
	bar.value = given / float(q.books)
	var col := _box(true, 1, [_label("%s · %s" % [Txt.t("r_" + q.id), Txt.span(q.sec)], 17, INK, bold), _label(Txt.t("w_" + q.id), 15, SOFT)])
	if q.goods:
		col.add_child(_label(Txt.t("and_goods", [Txt.goods_list(q.goods)]), 15, SOFT))
	col.add_child(_box(false, 8, [bar, _label(Txt.t("books_of", [given, int(q.books)]), 14, SOFT, null, false)]))
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	var n := mini(sim.s.books, need)
	var b := _button("", func():
		if need > 0:
			sim.give_books(q.id)
		else:
			sim.start_research(q.id)
		main.sound.play("book")
		main.save()
		refresh())
	b.custom_minimum_size = Vector2(130, 54)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 15)
	b.disabled = n == 0 if need > 0 else not sim.can_start(q.id)
	var coins := Txt.num(q.coins)
	if need > 0:
		b.text = (Txt.t("no_books") if n == 0 else Txt.t("add_book") if n == 1 else Txt.t("add_books", [n])) + "\n" + Txt.t("then_coins", [coins])
	else:
		b.text = Txt.t("ready" if busy else "start") + "\n" + Txt.t("coins", [coins])
	_body.add_child(_box(false, 12, [col, b]))


# ---------- chest ----------

func _fill_chest() -> void:
	_head(Txt.t("b_chest")).text = Txt.t("chest_sub")
	if _found:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _flat(TINT, 12, 12, 12))
		p.add_child(_label(_found, 20, INK, bold))
		_body.add_child(p)
	for o in sim.chest_odds():
		var pct := _label("%d%%" % o[1], 21, SEA, bold, false)
		pct.custom_minimum_size.x = 52
		_body.add_child(_box(false, 6, [pct, _label(Txt.t("odd_" + o[0], [Txt.num(sim.chest_coins())] if o[0] == "coins" else []), 16)]))
	_body.add_child(_label(Txt.t("deco_count", [sim.s.chest.deco.size(), sim.b.decorations.size()]), 14, SOFT))
	var day: String = main.today()
	var free: bool = sim.chest_free("free", day)
	var ad: bool = sim.chest_free("ad", day)
	var b := _wide(_button(Txt.t("chest_free" if free else "chest_ad" if ad else "chest_none"), func():
		if free:
			_open_chest("free")
		else:
			main.ads.show_ad("chest", func(ok):
				if ok:
					sim.count_ad("chest")
					_open_chest("ad"))))
	b.disabled = not free and not ad
	_body.add_child(b)


func _open_chest(kind: String) -> void:
	var r: Dictionary = sim.open_chest(kind, main.today())
	if r.is_empty():
		return
	var parts := []
	if r.books:
		parts.append(Txt.t("n_books", [r.books]))
	if r.coins:
		parts.append(Txt.t("coins", [Txt.num(r.coins)]))
	if r.deco:
		parts.append(Txt.t("d_" + r.deco))
	_found = Txt.t("found", [", ".join(parts)])
	main.map.lid = 2.6
	main.sound.play("chest")
	main.save()
	refresh()


# ---------- dialogs ----------

## Opens a window in the middle. `cancel` runs on the Android back button.
func _dialog(title: String, parts: Array, cancel := Callable()) -> Dictionary:
	var shade := ColorRect.new()
	shade.color = Color("#06222bb0")
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = minf(420, get_viewport_rect().size.x - 36)
	p.add_theme_stylebox_override("panel", _flat(Color.WHITE, 16, 20, 20))
	center.add_child(p)
	p.add_child(_box(true, 10, [_label(title, 25, INK, bold)] + parts))
	var d := {"node": shade}
	d.close = func():
		if d in _dialogs:
			_dialogs.erase(d)
			shade.queue_free()
	d.cancel = cancel if cancel.is_valid() else d.close
	_dialogs.append(d)
	return d


func welcome(r: Dictionary) -> void:
	for d in _dialogs.filter(func(x): return x.get("kind", "") == "welcome"):
		d.close.call()
	var parts := []
	if r.sec > 0:
		var t: String = Txt.t("away", [Txt.span(r.sec)])
		if r.capped:
			t += " " + Txt.t("away_cap", [int(sim.away_limit() / 3600)])
		parts.append(_label(t))
	parts.append(_label(Txt.t("coins", [Txt.num(sim.s.offer)]), 38, INK, bold))
	if r.books > 0:
		parts.append(_label(Txt.t("away_books", [r.books])))
	if r.done != "":
		parts.append(_label(Txt.t("away_res", [Txt.t("r_" + r.done)]), 17, SEA, bold))
	var box := []
	var take := func(times: float):
		var c: float = sim.collect_offer(times)
		if c > 0:
			main.overlay.pop("ware", "+" + Txt.num(c), true)
			main.sound.play("coins")
		box[0].close.call()
		main.save()
	parts.append(_wide(_button(Txt.t("double_ad"), func(): main.ads.show_ad("away", func(ok):
		if ok:
			sim.count_ad("away")
			take.call(2.0)))))
	parts.append(_wide(_button(Txt.t("collect"), take.bind(1.0), "Plain")))
	var d := _dialog(Txt.t("welcome"), parts, take.bind(1.0))
	d.kind = "welcome"
	box.append(d)


func test_ad(done: Callable) -> void:
	var bar := _bar(10)
	var box := []
	var end := func(ok: bool):
		if box[0] in _dialogs:
			box[0].close.call()
			done.call(ok)
	box.append(_dialog(Txt.t("ad_title"), [_label(Txt.t("ad_text")), bar, _wide(_button(Txt.t("ad_skip"), end.bind(false), "Plain"))], end.bind(false)))
	var tw := bar.create_tween()
	tw.tween_property(bar, "value", 1.0, 5.0)
	tw.tween_callback(end.bind(true))


func found_dialog() -> void:
	var box := []
	var parts := [_label(Txt.t("found_text"))]
	if sim.can_found():
		parts.append(_wide(_button(Txt.t("found_yes"), func():
			box[0].close.call()
			show_sheet("")
			sim.found_harbour()
			main.sound.play("stage")
			main.save(), "Red")))
	else:
		parts.append(_label(Txt.t("found_need", [Txt.num(sim.founding_target()), Txt.num(sim.s.total)]), 17, BRICK, bold))
	parts.append(_wide(_button(Txt.t("cancel"), func(): box[0].close.call(), "Plain")))
	box.append(_dialog(Txt.t("found_new"), parts))


func settings() -> void:
	var box := []
	var st: Dictionary = sim.s.stats
	var parts := [
		_label("%s · %s" % [Txt.t("stage_%d" % sim.stage()), Txt.t("stats", [int(st.play / 60), st.visits, st.ships])], 15, SOFT),
		_wide(_button(Txt.t("language"), func():
			sim.s.lang = "en" if Txt.lang == 1 else "de"
			Txt.setup(sim.s.lang)
			main.save()
			box[0].close.call()
			refresh()
			settings(), "Plain")),
	]
	for q in ["music", "sound"]:
		parts.append(_volume_row(q))
	if OS.is_debug_build():   # never part of a store version
		parts.append(_label(Txt.t("tools"), 17, INK, bold))
		if main.map.has_pack():
			parts.append(_wide(_button(Txt.t("look_pack" if sim.s.pack else "look_drawn"), func():
				sim.s.pack = not sim.s.pack
				main.save()
				box[0].close.call(), "Plain")))
		for q in [["skip1", main.come_back_test.bind(3600.0)], ["skip8", main.come_back_test.bind(28800.0)],
				["new_day", func():
					sim.s.chest.day = ""
					sim.s.res.day = ""],
				["gift", func():
					sim.earn(sim.flow() * 3600)
					sim.add_books(10)]]:
			parts.append(_wide(_button(Txt.t(q[0]), func():
				box[0].close.call()
				q[1].call()
				refresh(), "Plain")))
	var reset := _wide(_button(Txt.t("reset"), func(): pass, "Plain"))
	var armed := [false]
	reset.pressed.connect(func():
		if not armed[0]:
			armed[0] = true
			reset.text = Txt.t("reset_sure")
			reset.theme_type_variation = "Red"
			return
		box[0].close.call()
		show_sheet("")
		main.start_over())
	parts.append(reset)
	parts.append(_wide(_button(Txt.t("close"), func(): box[0].close.call())))
	box.append(_dialog(Txt.t("settings"), parts))


func _volume_row(key: String) -> Control:
	var l := _label(Txt.t(key), 17, INK, bold, false)
	l.custom_minimum_size.x = 92
	var h := HSlider.new()
	h.max_value = 1.0
	h.step = 0.05
	h.value = sim.s[key]
	h.custom_minimum_size.y = 44
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	h.focus_mode = FOCUS_NONE
	h.add_theme_stylebox_override("slider", _flat(TINT, 5, 0, 5))
	for s in ["grabber_area", "grabber_area_highlight"]:
		h.add_theme_stylebox_override(s, _flat(Color("#2f93a0"), 5, 0, 5))
	for s in ["grabber", "grabber_highlight"]:
		h.add_theme_icon_override(s, _knob())
	h.value_changed.connect(func(v):
		sim.s[key] = v
		main.sound.set_volumes())
	h.drag_ended.connect(func(_c):
		if key == "sound":
			main.sound.play("coins")   # lets the player hear the new level
		main.save())
	return _box(false, 8, [l, h])


static var _knob_image: ImageTexture

static func _knob() -> ImageTexture:
	if _knob_image == null:
		var img := Image.create_empty(28, 28, false, Image.FORMAT_RGBA8)
		for x in 28:
			for y in 28:
				var d := Vector2(x - 13.5, y - 13.5).length()
				img.set_pixel(x, y, Color(SEA, clampf(14.0 - d, 0, 1)))
		_knob_image = ImageTexture.create_from_image(img)
	return _knob_image
