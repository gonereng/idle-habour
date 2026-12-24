extends RefCounted
## Drawing helpers for the placeholder art. Every function draws on the canvas item `c`.
## World positions are isometric: one step in x goes down right, one step in y goes down left.

static func iso(x: float, y: float, z := 0.0) -> Vector2:
	return Vector2((x - y) * 32.0, (x + y) * 16.0 - z)


static func poly(c: CanvasItem, pts: Array, color: Color) -> void:
	var p := PackedVector2Array()
	for q in pts:
		if p.is_empty() or p[-1].distance_squared_to(q) > 0.01:
			p.append(q)
	if p.size() > 1 and p[0].distance_squared_to(p[-1]) < 0.01:
		p.remove_at(p.size() - 1)
	if p.size() >= 3:
		c.draw_colored_polygon(p, color)


static func ellipse(c: CanvasItem, at: Vector2, rx: float, ry: float, color: Color, from := 0.0, to := TAU) -> void:
	var p := PackedVector2Array()
	var n := 20
	for i in (n if to - from >= TAU else n + 1):
		var a := from + (to - from) * i / n
		p.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(p, color)


static func curve(a: Vector2, m: Vector2, b: Vector2, n := 8) -> Array:
	var out := []
	for i in n + 1:
		var t := float(i) / n
		out.append(a.lerp(m, t).lerp(m.lerp(b, t), t))
	return out


static func shade(c: CanvasItem, x: float, y: float, w: float, d: float) -> void:
	poly(c, [iso(x, y + d), iso(x + w, y + d), iso(x + w + .55, y + d - .3), iso(x + w + .55, y - .3), iso(x + w, y)], Color("#24402f45"))


## o: win = windows on the gable [u, z], wl = windows on the long side, step = stepped gable, lit = lights on
static func house(c: CanvasItem, x: float, y: float, w: float, d: float, h: float, rh: float, wall: Array, roof: Array, o := {}) -> void:
	shade(c, x, y, w, d)
	var x2 := x + w
	var y2 := y + d
	var m := y + d / 2.0
	poly(c, [iso(x, y2), iso(x2, y2), iso(x2, y2, h), iso(x, y2, h)], Color(wall[0]))
	var e := [iso(x2, y2), iso(x2, y), iso(x2, y, h)]
	if o.get("step", false):
		for i in 4:
			var z := h + rh * (i + 1) / 4.0 + 2.0
			e.append(iso(x2, y + d / 2 * i / 4.0, z))
			e.append(iso(x2, y + d / 2 * (i + 1) / 4.0, z))
		for i in [3, 2, 1, 0]:
			var z: float = h + rh * (i + 1) / 4.0 + 2.0
			e.append(iso(x2, y2 - d / 2 * (i + 1) / 4.0, z))
			e.append(iso(x2, y2 - d / 2 * i / 4.0, z))
	else:
		e.append(iso(x2, m, h + rh))
	e.append(iso(x2, y2, h))
	poly(c, [iso(x - .04, y2 + .07, h - 3), iso(x2, y2 + .07, h - 3), iso(x2, m, h + rh), iso(x - .04, m, h + rh)], Color(roof[0]))
	poly(c, [iso(x - .04, m + .1, h + rh * .8), iso(x2, m + .1, h + rh * .8), iso(x2, m, h + rh), iso(x - .04, m, h + rh)], Color(roof[1]))
	poly(c, e, Color(wall[1]))
	for q in o.get("win", [[.28, h * .5], [.72, h * .5], [.5, h + rh * .3]]):
		var u: float = y + d * q[0]
		poly(c, [iso(x2, u + .11, q[1]), iso(x2, u - .11, q[1]), iso(x2, u - .11, q[1] + 8), iso(x2, u + .11, q[1] + 8)], Color("#2b3f4a"))
	var glass := Color("#ffe19a") if o.get("lit", false) else Color("#33505c")
	for q in o.get("wl", [[.3, h * .42], [.7, h * .42]]):
		var u: float = x + w * q[0]
		poly(c, [iso(u - .1, y2, q[1]), iso(u + .1, y2, q[1]), iso(u + .1, y2, q[1] + 8), iso(u - .1, y2, q[1] + 8)], glass)
	poly(c, [iso(x2, m + .13, 0), iso(x2, m - .13, 0), iso(x2, m - .13, 11), iso(x2, m + .13, 11)], Color("#4b2e20"))


static func tree(c: CanvasItem, a: Vector2, s: float, kind: int) -> void:
	ellipse(c, a + Vector2(9 * s, 0), 13 * s, 5 * s, Color("#24402f3d"))
	c.draw_rect(Rect2(a.x - 1.5 * s, a.y - 9 * s, 3 * s, 9 * s), Color("#6b4a30"))
	if kind == 1:
		for i in 3:
			var w := (12 - i * 3) * s
			var t := a.y - (7 + i * 8) * s
			poly(c, [Vector2(a.x - w, t), Vector2(a.x + w, t), Vector2(a.x, t - 15 * s)], Color("#33684a"))
			poly(c, [Vector2(a.x - w, t), Vector2(a.x + w * .05, t), Vector2(a.x, t - 15 * s)], Color("#4b8659"))
	else:
		for q in [[3, -17, 10, "#4d7d3f"], [-4, -16, 9, "#6a9b48"], [0, -23, 8.5, "#77a951"], [-3, -25, 4.5, "#97c263"]]:
			c.draw_circle(a + Vector2(q[0], q[1]) * s, q[2] * s, Color(q[3]))


static func box(c: CanvasItem, x: float, y: float, w: float, d: float, h: float, top: String, left: String, right: String, z := 0.0) -> void:
	poly(c, [iso(x, y + d, z), iso(x + w, y + d, z), iso(x + w, y + d, z + h), iso(x, y + d, z + h)], Color(left))
	poly(c, [iso(x + w, y + d, z), iso(x + w, y, z), iso(x + w, y, z + h), iso(x + w, y + d, z + h)], Color(right))
	poly(c, [iso(x, y, z + h), iso(x + w, y, z + h), iso(x + w, y + d, z + h), iso(x, y + d, z + h)], Color(top))


const CRATE := {
	"fish": ["#a9d3e0", "#b98a55", "#8f663a"], "plank": ["#eebc78", "#cf924e", "#a56c35"],
	"grain": ["#f2cf5b", "#d8ad3a", "#b08a28"], "bread": ["#d9934a", "#b98a55", "#8f663a"],
	"barrel": ["#a8743f", "#8a5a30", "#6b4423"], "salt": ["#f6f8f8", "#b98a55", "#8f663a"],
	"wool": ["#fbf7ec", "#e4dcc8", "#c8bda3"], "cloth": ["#8e4a86", "#74386d", "#5b2a55"],
}


static func pile(c: CanvasItem, g: String, x: float, y: float, share: float) -> void:
	var q: Array = CRATE[g]
	for i in mini(6, ceili(clampf(share, 0, 1) * 6)):
		var r := 0 if i < 3 else 1 if i < 5 else 2
		var j := i if i < 3 else i - 3 if i < 5 else 0
		box(c, x + j * .36 + r * .18 - .17, y - .17, .34, .34, 7, q[0], q[1], q[2], r * 7.0)


## Small symbols for goods, coins and books, also used by the interface. `s` is the size in pixels.
static func icon(c: CanvasItem, id: String, at: Vector2, s: float) -> void:
	var k := s / 20.0
	var o := at - Vector2(10, 10) * k
	var v := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	match id:
		"fish":
			ellipse(c, v.call(8, 10), 7 * k, 4.6 * k, Color("#4c97b5"))
			poly(c, [v.call(13, 10), v.call(19, 5), v.call(19, 15)], Color("#3a7f9c"))
			c.draw_circle(v.call(4.5, 9), 1.2 * k, Color.WHITE)
		"plank":
			poly(c, [v.call(1, 11), v.call(13, 5), v.call(19, 8), v.call(7, 14)], Color("#e6ad68"))
			poly(c, [v.call(1, 11), v.call(7, 14), v.call(7, 18), v.call(1, 15)], Color("#a8672f"))
			poly(c, [v.call(7, 14), v.call(19, 8), v.call(19, 12), v.call(7, 18)], Color("#c4833f"))
		"grain":
			for i in 3:
				var x := 5.0 + i * 5
				c.draw_line(v.call(10, 19), v.call(x, 6), Color("#b08a28"), 1.4 * k)
				ellipse(c, v.call(x, 5.5), 2.2 * k, 4.5 * k, Color("#f0c541"))
		"bread":
			ellipse(c, v.call(10, 11), 9 * k, 6 * k, Color("#b9702f"))
			ellipse(c, v.call(10, 10), 8 * k, 4.8 * k, Color("#dc9a50"))
			for i in 3:
				c.draw_line(v.call(5.5 + i * 4, 8), v.call(7.5 + i * 4, 12), Color("#fbe3b5"), 1.5 * k)
		"barrel":
			poly(c, [v.call(5, 2), v.call(15, 2), v.call(17.5, 10), v.call(15, 18), v.call(5, 18), v.call(2.5, 10)], Color("#a8743f"))
			c.draw_line(v.call(3.6, 6), v.call(16.4, 6), Color("#5d4a3a"), 2 * k)
			c.draw_line(v.call(3.6, 14), v.call(16.4, 14), Color("#5d4a3a"), 2 * k)
		"salt":
			poly(c, [v.call(4, 6), v.call(16, 6), v.call(17.5, 12), v.call(15, 19), v.call(5, 19), v.call(2.5, 12)], Color("#a8743f"))
			ellipse(c, v.call(10, 5.5), 6.4 * k, 3 * k, Color("#f6f8f8"))
			ellipse(c, v.call(9, 4), 4 * k, 1.8 * k, Color("#4c97b5"))
		"wool":
			for q in [[6, 11, 4.6], [14, 11, 4.6], [10, 7.5, 4.8], [10, 13, 4.8]]:
				c.draw_circle(v.call(q[0], q[1]), q[2] * k, Color("#e9e1cd"))
			c.draw_arc(v.call(10, 10.5), 3.4 * k, 0, 4.6, 12, Color("#a99c7e"), 1.3 * k)
		"cloth":
			poly(c, [v.call(2, 7), v.call(14, 3), v.call(18, 8), v.call(18, 14), v.call(6, 18), v.call(2, 13)], Color("#74386d"))
			poly(c, [v.call(2, 7), v.call(14, 3), v.call(18, 8), v.call(6, 12)], Color("#a65a9d"))
		"coin":
			c.draw_circle(v.call(10, 10), 8.5 * k, Color("#c98a1c"))
			c.draw_circle(v.call(10, 10), 6.8 * k, Color("#ffcf4d"))
			c.draw_line(v.call(10, 6.5), v.call(10, 13.5), Color("#c98a1c"), 2 * k)
		"book":
			poly(c, [v.call(3, 3), v.call(16, 3), v.call(16, 16), v.call(3, 16)], Color("#a93a2c"))
			poly(c, [v.call(4.5, 14), v.call(17, 14), v.call(17, 18), v.call(4.5, 18)], Color("#f3ead6"))
			c.draw_line(v.call(6, 3), v.call(6, 16), Color("#7d2519"), 1.6 * k)
		"lock":
			c.draw_arc(v.call(10, 8), 4 * k, PI, TAU, 10, Color("#dfe7ea"), 2.2 * k)
			c.draw_rect(Rect2(v.call(4.5, 8), Vector2(11, 9) * k), Color("#ffd45c"))
		"up":
			c.draw_circle(v.call(10, 10), 9 * k, Color("#ffd45c"))
			poly(c, [v.call(10, 4), v.call(15.5, 10.5), v.call(12, 10.5), v.call(12, 15.5), v.call(8, 15.5), v.call(8, 10.5), v.call(4.5, 10.5)], Color("#17303a"))
