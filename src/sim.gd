extends RefCounted
## The complete rules of the game, without any graphics.
## All state lives in the dictionary `s`, so saving is one JSON call.
## Numbers come from data/balance.json.

signal sold(good: String, coins: float)
signal upgraded(key: String, level: int)     # one level of a building is finished
signal researched(id: String)
signal ship_docked(index: int)
signal ship_loaded(index: int, coins: float, books: int)

const SAVE_VERSION := 1

var b: Dictionary          # balance data
var s: Dictionary          # saved state
var goods: Array           # good ids; ingredients always come before what is made from them
var rng := RandomNumberGenerator.new()
var _res := {}             # research id -> data


func _init(balance: Dictionary) -> void:
	b = balance
	goods = b.goods_order
	for r in b.research:
		_res[r.id] = r
	rng.randomize()
	s = fresh()


static func load_balance(path := "res://data/balance.json") -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


# ---------- state ----------

func fresh() -> Dictionary:
	var d := {
		"v": SAVE_VERSION, "coins": 0.0, "total": 0.0, "harbours": 0, "guild": 0,
		"ware": 1, "pier": 1, "books": 0, "goods": {}, "ships": [_new_ship()], "ship_n": 0,
		"jobs": {},   # building -> {n: levels still to build, left: seconds until the next one}
		"res": {"done": [], "put": {}, "cur": "", "left": 0.0, "wants": {}, "day": "", "cuts": 0},
		"chest": {"day": "", "free": 0, "ad": 0, "deco": []},
		"got": [], "boost": 0.0, "pause": 0.0, "permit": false, "offer": 0.0, "last": 0.0, "qty": 1,
		"music": 0.7, "sound": 0.8, "pack": true,
		"lang": "", "stats": {"play": 0.0, "visits": 0, "days": [], "ships": 0, "chests": 0, "ads": {}, "total": 0.0},
	}
	for g in goods:
		d.goods[g] = _new_good()
	d.goods.fish.lv = 1
	d.goods.fish.stock = 6.0
	d.goods.fish.buf = 2.0
	return d


func _new_good() -> Dictionary:
	return {"lv": 0, "car_lv": 1, "stock": 0.0, "buf": 0.0, "car": [0.0, 0.0], "cargo": [0.0, 0.0]}


func _new_ship() -> Dictionary:
	return {"st": "in", "t": 0.0, "orders": [], "pick": 0, "held": {}}


func to_json(unix_now: float) -> String:
	s.last = unix_now
	return JSON.stringify(s)


## Reads a save. Missing keys get their start value, so older saves keep working.
func from_json(text: String) -> bool:
	var d = JSON.parse_string(text)
	if not (d is Dictionary) or int(d.get("v", 0)) != SAVE_VERSION:
		return false
	s = _merge(fresh(), d)
	for ship in s.ships:
		ship.pick = int(ship.pick)
	for job in s.jobs.values():
		job.n = int(job.n)
	return true


func _merge(base: Dictionary, over: Dictionary) -> Dictionary:
	for k in over:
		if not base.has(k):
			base[k] = over[k]
		elif base[k] is Dictionary and over[k] is Dictionary:
			base[k] = _merge(base[k], over[k])
		elif base[k] is int and over[k] is float:   # JSON knows no whole numbers
			base[k] = int(over[k])
		else:
			base[k] = over[k]
	return base


# ---------- values ----------

func has(id: String) -> bool:
	return id in s.res.done


func pace() -> float:
	return b.boost.factor if s.boost > 0.0 else 1.0


func milestone_mult(level: int) -> float:
	var m := 1.0
	for x in b.milestones:
		if level >= x:
			m *= 2.0
	return m


func next_milestone(level: int) -> int:
	for x in b.milestones:
		if x > level:
			return int(x)
	return 0


func income_mult() -> float:
	var m: float = pow(b.harbour_bonus, s.harbours) * (1.0 + b.guild.bonus * s.guild)
	return m * b.permit_bonus if s.permit else m


## Price of one unit in town.
func price(g: String) -> float:
	return b.goods[g].price * income_mult() * (b.market_bonus if has("market") else 1.0)


## What the workshop could make per second.
func prod(g: String) -> float:
	var lv: int = s.goods[g].lv
	return b.goods[g].base * lv * milestone_mult(lv) * (2.0 if g == "fish" and has("nets") else 1.0)


func carriers() -> int:
	return 2 if has("second") else 1


func load_size(g: String) -> float:
	var lv: int = s.goods[g].car_lv
	return b.goods[g].load * lv * milestone_mult(lv)


## What the carriers could bring per second.
func haul(g: String) -> float:
	return load_size(g) / b.goods[g].trip * carriers()


func room(g: String) -> float:
	return load_size(g) * b.room_loads * (1.5 if has("carts") else 1.0)


func capacity() -> float:
	return round(b.warehouse.start * pow(b.warehouse.effect, s.ware - 1))


## How much of a good the warehouse holds back. Slow, valuable goods get about a minute of production.
func keep_of(g: String) -> float:
	if b.goods[g].price >= b.warehouse.slow_price:
		return min(capacity(), ceil(prod(g) * b.warehouse.slow_seconds) + 2.0)
	return capacity()


func ship_wait() -> float:
	return max(b.pier.min_wait, b.pier.wait * pow(b.pier.effect, s.pier - 1))


func shelf() -> int:
	return int(b.books.shelf[2 if has("library") else 1 if has("shelf") else 0])


## Steady rates of the whole chain at normal speed:
## good -> {made, net}, where net is what is left after other workshops took their ingredients.
func rates() -> Dictionary:
	var r := {}
	for g in goods:
		var made := 0.0
		if s.goods[g].lv > 0:
			made = min(prod(g), haul(g))
			for i in b.goods[g].needs:
				made = min(made, r[i].net / b.goods[g].needs[i])
			for i in b.goods[g].needs:
				r[i].net -= made * b.goods[g].needs[i]
		r[g] = {"made": made, "net": made}
	return r


## Coins per second from selling in town, without ships.
func flow() -> float:
	var r := rates()
	var sum := 0.0
	for g in goods:
		sum += r[g].net * price(g)
	return sum


func is_open(g: String) -> bool:
	return b.goods[g].research == "" or has(b.goods[g].research)


## Follows the buildings and not the research, so every new harbour grows up again.
func stage() -> int:
	var n := 1
	for needed in b.stages:
		for g in needed:
			if s.goods[g].lv == 0:
				return n
		n += 1
	return n


## The ingredient that holds a workshop back, or "". Short gaps between two deliveries do not count.
func missing_ingredient(g: String) -> String:
	if s.goods[g].lv == 0 or is_full(g):
		return ""
	for i in b.goods[g].needs:
		if s.goods[i].stock < b.goods[g].needs[i] * 0.05 and rates()[g].made < min(prod(g), haul(g)) * 0.85:
			return i
	return ""


func is_full(g: String) -> bool:
	return s.goods[g].lv > 0 and s.goods[g].buf >= room(g) * 0.98


# ---------- upgrades ----------
# Keys: a good ("fish"), its carrier ("fish_c"), "ware" or "pier".

func level(k: String) -> int:
	if k == "ware" or k == "pier":
		return s[k]
	if k.ends_with("_c"):
		return s.goods[k.trim_suffix("_c")].car_lv
	return s.goods[k].lv


func _add_levels(k: String, n: int) -> void:
	if k == "ware" or k == "pier":
		s[k] += n
	elif k.ends_with("_c"):
		s.goods[k.trim_suffix("_c")].car_lv += n
	else:
		s.goods[k].lv += n


func can_use(k: String) -> bool:
	if k == "ware" or k == "pier":
		return true
	if k.ends_with("_c"):
		return s.goods[k.trim_suffix("_c")].lv > 0
	return is_open(k)


## Price of going from level `lv` to the next one.
func cost_at(k: String, lv: int) -> float:
	if k == "ware":
		return b.warehouse.cost * pow(b.warehouse.growth, lv - 1)
	if k == "pier":
		return b.pier.cost * pow(b.pier.growth, lv - 1)
	var g := k.trim_suffix("_c")
	var d: Dictionary = b.goods[g]
	if lv == 0:
		return d.build
	var first: float = d.get("level_cost", d.build * b.level_cost_share)
	if k.ends_with("_c"):
		first *= b.carrier_cost_share
	return first * pow(b.growth, lv - 1)


## How many levels the chosen amount buys (0 = as many as possible) and what they cost.
func deal(k: String, qty: int) -> Dictionary:
	var lv := level(k)
	if lv == 0:
		return {"n": 1, "cost": cost_at(k, 0)}
	var n := 0
	var cost := 0.0
	while n < (qty if qty > 0 else 500):
		var c := cost_at(k, lv + n)
		if qty == 0 and n > 0 and cost + c > s.coins:
			break
		cost += c
		n += 1
	return {"n": n, "cost": cost}


## Seconds for building one level on top of level `lv`. Carriers are hired at once.
func build_sec(k: String, lv: int) -> float:
	return 0.0 if k.ends_with("_c") else b.build_time.first * pow(maxi(1, lv), b.build_time.power)


func build_sum(k: String, lv: int, n: int) -> float:
	var sum := 0.0
	for i in n:
		sum += build_sec(k, lv + i)
	return sum


func busy(k: String) -> bool:
	return s.jobs.has(k)


## Seconds until everything ordered for this building is finished.
func job_left(k: String) -> float:
	return s.jobs[k].left + build_sum(k, level(k) + 1, s.jobs[k].n - 1) if busy(k) else 0.0


## The builders of every building work at the same time, level by level.
func _build(sec: float, quiet := false) -> void:
	for k in s.jobs.keys():
		var job: Dictionary = s.jobs[k]
		job.left -= sec
		while job.left <= 0.0:
			_add_levels(k, 1)
			job.n -= 1
			if job.n > 0:
				job.left += build_sec(k, level(k))
			else:
				s.jobs.erase(k)
			if not quiet:
				upgraded.emit(k, level(k))
			if job.n <= 0:
				break


## Pays at once; the levels of a building follow one by one.
func buy(k: String, qty := 1) -> bool:
	if not can_use(k) or busy(k):
		return false
	var d := deal(k, qty)
	if s.coins < d.cost:
		return false
	s.coins -= d.cost
	if k.ends_with("_c"):
		_add_levels(k, d.n)
	else:
		s.jobs[k] = {"n": d.n, "left": build_sec(k, level(k))}
	return true


func earn(x: float) -> void:
	s.coins += x
	s.total += x
	s.stats.total += x


func add_books(n: int) -> int:
	var k := clampi(n, 0, maxi(0, shelf() - s.books))
	s.books += k
	return k


# ---------- research ----------

func project(id: String) -> Dictionary:
	if id == "guild":
		return {"id": "guild", "sec": b.guild.sec, "books": b.guild.books + b.guild.books_step * s.guild,
			"coins": max(1000.0, flow() * b.guild.coin_seconds), "goods": {}, "need": []}
	return _res[id]


## Projects that can take books now.
func open_projects() -> Array:
	var out := []
	for r in b.research:
		if has(r.id) or s.res.cur == r.id:
			continue
		if r.need.all(has):
			out.append(r)
	if has("harbour") and s.res.cur != "guild":   # keeps books useful when all research is done
		out.append(project("guild"))
	return out


func later_projects() -> Array:
	return b.research.filter(func(r): return not has(r.id) and s.res.cur != r.id and not r.need.all(has))


func books_in(id: String) -> int:
	return int(s.res.put.get(id, 0))


func give_books(id: String) -> int:
	var q := project(id)
	if has(id) or s.res.cur == id or not q.need.all(has):
		return 0
	var n := mini(s.books, int(q.books) - books_in(id))
	s.books -= n
	s.res.put[id] = books_in(id) + n
	return n


func can_start(id: String) -> bool:
	var q := project(id)
	return s.res.cur == "" and not has(id) and q.need.all(has) and books_in(id) >= q.books and s.coins >= q.coins


func start_research(id: String) -> bool:
	if not can_start(id):
		return false
	var q := project(id)
	s.coins -= q.coins
	s.res.cur = id
	s.res.left = float(q.sec)
	s.res.wants = q.goods.duplicate()
	return true


func research_waits_for_goods() -> bool:
	return s.res.cur != "" and not s.res.wants.is_empty()


func _study(sec: float) -> void:
	if s.res.cur == "" or research_waits_for_goods():
		return
	s.res.left -= sec
	if s.res.left > 0.0:
		return
	var id: String = s.res.cur
	s.res.cur = ""
	s.res.left = 0.0
	if id == "guild":
		s.guild += 1
		s.res.put.erase("guild")
	else:
		s.res.done.append(id)
		if id == "pier2":
			s.ships.append(_new_ship())
	researched.emit(id)


# ---------- ships ----------

func _make_order() -> Dictionary:
	var have := goods.filter(func(g): return s.goods[g].lv > 0)
	var r := rates()
	# The newest goods are asked for more often, and every ship takes one to three kinds.
	var want := {}
	var n := mini(rng.randi_range(1, b.ship.max_goods), have.size())
	while want.size() < n:
		var i := maxi(rng.randi_range(0, have.size() - 1), rng.randi_range(0, have.size() - 1))
		want[have[i]] = 0
	for g in want:
		var f := rng.randf_range(0.45, 0.85)
		# Never more than about a minute of production, so no order takes forever.
		want[g] = maxf(2.0, roundf(minf(keep_of(g), maxf(5.0, r[g].made * b.ship.order_seconds)) * f))
	return want


func order_value(order: Dictionary) -> float:
	var sum := 0.0
	for g in order:
		sum += order[g] * price(g)
	return round(sum * b.ship.pay)


func order_of(ship: Dictionary) -> Dictionary:
	return ship.orders[ship.pick] if ship.st == "dock" else {}


func ship_ready(i: int) -> bool:
	var ship: Dictionary = s.ships[i]
	if ship.st != "dock":
		return false
	var o := order_of(ship)
	for g in o:
		if ship.held.get(g, 0.0) < o[g] - 0.001:
			return false
	return true


## Switches between the two offered orders. Goods already set aside go back to the warehouse.
func pick_order(i: int, pick: int) -> void:
	var ship: Dictionary = s.ships[i]
	if ship.st != "dock" or pick == ship.pick or pick >= ship.orders.size():
		return
	for g in ship.held:
		s.goods[g].stock += ship.held[g]
	ship.pick = pick
	ship.held = {}
	_fill_from_stock(ship)


func _fill_from_stock(ship: Dictionary) -> void:
	var o := order_of(ship)
	for g in o:
		var n: float = min(o[g], floor(s.goods[g].stock))
		ship.held[g] = n
		s.goods[g].stock -= n


func load_ship(i: int) -> float:
	if not ship_ready(i):
		return 0.0
	var ship: Dictionary = s.ships[i]
	var coins := order_value(order_of(ship))
	earn(coins)
	var got := add_books(int(b.ship.books))
	ship.st = "out"
	ship.t = 0.0
	ship.held = {}
	s.ship_n += 1
	s.stats.ships += 1
	ship_loaded.emit(i, coins, got)
	return coins


func _step_ship(i: int, dt: float) -> void:
	var ship: Dictionary = s.ships[i]
	ship.t += dt
	match ship.st:
		"in":
			if ship.t >= b.pier.sail:
				ship.st = "dock"
				ship.t = 0.0
				ship.pick = 0
				ship.held = {}
				ship.orders = [_make_order()]
				if has("choice"):
					ship.orders.append(_make_order())
				_fill_from_stock(ship)
				ship_docked.emit(i)
		"dock":
			if has("master") and ship.t >= b.ship.auto_delay:
				load_ship(i)
		"out":
			if ship.t >= b.pier.sail:
				ship.st = "gone"
				ship.t = 0.0
		"gone":
			if ship.t >= ship_wait() / pace():
				ship.st = "in"
				ship.t = 0.0


# ---------- the running town ----------

## Shares out what a carrier brings: research first, then ships, then the warehouse.
## Research and ships together leave at least a quarter for the workshops, so nothing can block for good.
func _deliver(g: String, n: float) -> void:
	n -= _to_research(g, n * b.ship.reserve)
	n -= _to_ships(g, n * b.ship.reserve)
	var d: Dictionary = s.goods[g]
	var keep: float = clampf(keep_of(g) - d.stock, 0.0, n)
	d.stock += keep
	n -= keep
	# The warehouse is full: the rest may finish orders before it is sold.
	n -= _to_research(g, n)
	n -= _to_ships(g, n)
	if n > 0.001:
		var c := n * price(g)
		earn(c)
		sold.emit(g, c)


func _to_research(g: String, n: float) -> float:
	if not s.res.wants.has(g) or n <= 0.0:
		return 0.0
	var k: float = min(n, s.res.wants[g])
	s.res.wants[g] -= k
	if s.res.wants[g] <= 0.001:
		s.res.wants.erase(g)
	return k


func _to_ships(g: String, n: float) -> float:
	var used := 0.0
	for ship in s.ships:
		var o := order_of(ship)
		if o.has(g) and n - used > 0.0:
			var k: float = clampf(o[g] - ship.held.get(g, 0.0), 0.0, n - used)
			ship.held[g] = ship.held.get(g, 0.0) + k
			used += k
	return used


func step(dt: float) -> void:
	if s.boost > 0.0:
		s.boost = max(0.0, s.boost - dt)
	elif s.pause > 0.0:
		s.pause = max(0.0, s.pause - dt)
	var p := pace()
	for g in goods:
		if s.goods[g].lv > 0:
			_step_good(g, dt, p)
	_study(dt)
	_build(dt * p)
	for i in s.ships.size():
		_step_ship(i, dt)


func _step_good(g: String, dt: float, p: float) -> void:
	var d: Dictionary = s.goods[g]
	var info: Dictionary = b.goods[g]
	var made: float = clampf(room(g) - d.buf, 0.0, prod(g) * p * dt)
	for i in info.needs:
		made = min(made, s.goods[i].stock / info.needs[i])
	for i in info.needs:
		s.goods[i].stock -= made * info.needs[i]
	d.buf += made
	var size := load_size(g)
	for c in carriers():
		if d.car[c] == 0.0:
			if c == 1 and d.car[0] > 0.0 and d.car[0] < 0.3:
				continue   # the two carriers keep some distance
			if d.buf < min(size * 0.5, prod(g) * info.trip * 0.5) or d.buf <= 0.0:
				continue
			d.cargo[c] = min(size, d.buf)
			d.buf -= d.cargo[c]
		var before: float = d.car[c]
		d.car[c] += dt * p / info.trip
		if before < 0.5 and d.car[c] >= 0.5:
			var n: float = d.cargo[c]
			d.cargo[c] = 0.0
			_deliver(g, n)
		if d.car[c] >= 1.0:
			d.car[c] = 0.0


# ---------- time away ----------

func away_rate() -> float:
	return b.away.rate_watch if has("night") else b.away.rate


func away_limit() -> float:
	return (b.away.hours_long if has("voyages") else b.away.hours) * 3600.0


## Works out what happened while the game was closed. Coins wait in `s.offer` until collected.
func come_back(sec: float) -> Dictionary:
	sec = maxf(0.0, sec)
	var counted := minf(sec, away_limit())
	var out := {"sec": sec, "capped": sec > away_limit(), "books": 0, "done": ""}
	var r := rates()
	# Every finished level raises the income for the rest of the time away.
	var gone := 0.0
	while gone < counted and not s.jobs.is_empty():
		var part := counted - gone
		for job in s.jobs.values():
			part = minf(part, maxf(job.left, 0.01))
		s.offer += flow() * part * away_rate()
		_build(part, true)
		gone += part
	s.offer += flow() * (counted - gone) * away_rate()
	_build(sec - counted, true)
	if has("master"):
		out.books = add_books(int(counted / b.books.away_seconds))
	# Deliveries for research go on while away, at the same reduced pace as the income.
	var wait := 0.0
	if research_waits_for_goods():
		for g in s.res.wants.keys():
			var speed: float = r[g].made * b.ship.reserve * away_rate()
			var brought := speed * sec
			if brought >= s.res.wants[g]:
				wait = maxf(wait, s.res.wants[g] / speed)
				s.res.wants.erase(g)
			else:
				s.res.wants[g] -= brought
	var cur: String = s.res.cur
	_study(sec - wait)
	if cur != "" and s.res.cur == "":
		out.done = cur
	for g in goods:
		var d: Dictionary = s.goods[g]
		if d.lv > 0:
			d.stock = maxf(d.stock, minf(keep_of(g), d.stock + r[g].net * counted))
	s.boost = max(0.0, s.boost - sec)
	if s.boost == 0.0:
		s.pause = max(0.0, s.pause - sec)
	return out


func collect_offer(times := 1.0) -> float:
	var c: float = s.offer * times
	s.offer = 0.0
	earn(c)
	return c


# ---------- optional ad rewards, chest and goals ----------

func count_ad(kind: String) -> void:
	s.stats.ads[kind] = int(s.stats.ads.get(kind, 0)) + 1


func can_boost() -> bool:
	return s.boost <= 0.0 and s.pause <= 0.0


func start_boost() -> void:
	if can_boost():
		s.boost = float(b.boost.seconds)
		s.pause = float(b.boost.pause)


func cuts_left(day: String) -> int:
	return int(b.research_ad.per_day) - (s.res.cuts if s.res.day == day else 0)


func can_cut(day: String) -> bool:
	return s.res.cur != "" and not research_waits_for_goods() and s.res.left >= b.research_ad.min_left and cuts_left(day) > 0


func cut_research(day: String) -> void:
	if not can_cut(day):
		return
	if s.res.day != day:
		s.res.day = day
		s.res.cuts = 0
	s.res.cuts += 1
	_study(b.research_ad.seconds)


func chest_free(kind: String, day: String) -> bool:
	return s.chest.day != day or s.chest[kind] == 0


func chest_coins() -> float:
	return max(b.chest.coin_min, round(flow() * b.chest.coin_seconds))


func missing_deco() -> Array:
	return b.decorations.filter(func(d): return d not in s.chest.deco)


func chest_odds() -> Array:
	return b.chest.odds_all_deco if missing_deco().is_empty() else b.chest.odds


func open_chest(kind: String, day: String) -> Dictionary:
	if not chest_free(kind, day):
		return {}
	if s.chest.day != day:
		s.chest.day = day
		s.chest.free = 0
		s.chest.ad = 0
	s.chest[kind] = 1
	s.stats.chests += 1
	var x := rng.randf() * 100.0
	var what := "coins"
	for o in chest_odds():
		if x < o[1]:
			what = o[0]
			break
		x -= o[1]
	match what:
		"books":
			var n := add_books(int(b.chest.books))
			var c: float = round(chest_coins() * (b.chest.books - n) / b.chest.books)
			earn(c)
			return {"books": n, "coins": c, "deco": ""}
		"deco":
			var m := missing_deco()
			var d: String = m[rng.randi_range(0, m.size() - 1)]
			s.chest.deco.append(d)
			return {"books": 0, "coins": 0.0, "deco": d}
	var coins := chest_coins()
	earn(coins)
	return {"books": 0, "coins": coins, "deco": ""}


func goal_index() -> int:
	for i in b.goals.size():
		if i not in s.got:
			return i
	return -1


func goal_done(i: int) -> bool:
	var g: Dictionary = b.goals[i]
	match g.id:
		"level": return level(g.of) >= g.n
		"build": return level(g.of) >= 1
		"ships": return s.stats.ships >= g.n
		"chest": return s.stats.chests >= g.n
		"research": return s.res.done.size() >= g.n
		"total": return s.stats.total >= g.n
		"founded": return s.harbours >= g.n
	return false


func goal_prize() -> float:
	return round(max(20.0 + s.got.size() * 30.0, flow() * b.goal_seconds))


func take_goal() -> float:
	var i := goal_index()
	if i < 0 or not goal_done(i):
		return 0.0
	var c := goal_prize()
	s.got.append(i)
	earn(c)
	return c


# ---------- founding a new harbour ----------

## The first move is paid for by its research. Later moves need this harbour to have earned enough,
## otherwise the player could collect the bonus again and again without playing.
func founding_target() -> float:
	return 0.0 if s.harbours == 0 else b.next_harbour.earn * pow(b.next_harbour.growth, s.harbours - 1)


func can_found() -> bool:
	return has("harbour") and s.total >= founding_target()


func found_harbour() -> bool:
	if not can_found():
		return false
	var f := fresh()
	for k in ["chest", "got", "permit", "stats", "lang", "music", "sound", "pack", "qty", "boost", "pause"]:
		f[k] = s[k]
	f.harbours = s.harbours + 1
	f.res.done = s.res.done
	f.res.day = s.res.day
	f.res.cuts = s.res.cuts
	if has("pier2"):
		f.ships.append(_new_ship())
	s = f
	return true
