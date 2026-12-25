extends SceneTree
## Rule checks: godot --headless --path . -s tools/test_rules.gd

const Sim = preload("res://src/sim.gd")
var failed := 0
var count := 0


func check(ok: bool, what: String) -> void:
	count += 1
	if not ok:
		failed += 1
		print("FAILED: " + what)


func near(a: float, b: float) -> bool:
	return absf(a - b) <= maxf(1.0, absf(b)) * 0.001


func town(done := [], lv := 0) -> RefCounted:
	var sim = Sim.new(Sim.load_balance())
	sim.rng.seed = 7
	sim.s.res.done = done.duplicate()
	if lv > 0:
		for g in sim.goods:
			sim.s.goods[g].lv = lv
			sim.s.goods[g].car_lv = lv
	return sim


func run(sim, sec: float) -> void:
	for i in int(sec * 10):
		sim.step(0.1)


func _init() -> void:
	# Prices from the design document
	var a = town()
	check(near(a.cost_at("plank", 0), 300) and near(a.cost_at("plank", 1), 135), "sawmill prices")
	check(near(a.cost_at("fish", 2), 11.9), "19% price growth")
	check(near(a.cost_at("plank_c", 1), 81), "carrier costs 60%")
	check(a.milestone_mult(9) == 1 and a.milestone_mult(10) == 2 and a.milestone_mult(200) == 128, "doubling levels")
	check(near(a.capacity(), 20) and near(a.ship_wait(), 24), "start of warehouse and pier")
	var sec := 0.0
	for r in a.b.research:
		sec += r.sec
	check(a.b.research.size() == 16 and near(sec / 3600.0, 64.95), "16 projects, 65 hours")

	# Buying
	a.s.coins = 100.0
	check(not a.buy("grain"), "farm needs research")
	check(not a.buy("plank"), "not enough coins")
	a.s.coins = 300.0
	check(a.buy("plank") and a.s.coins == 0.0 and a.level("plank") == 0 and a.busy("plank"), "the sawmill is paid and under construction")
	a._build(2.9)
	check(a.level("plank") == 0, "not finished before 3 seconds")
	a._build(0.2)
	check(a.level("plank") == 1 and not a.busy("plank"), "build the sawmill")
	var bt = town()
	bt.s.coins = 1e9
	check(near(bt.build_sec("fish", 1), 3) and near(bt.build_sec("fish", 2), 6) and near(bt.build_sec("fish", 50), 150), "later levels take longer")
	check(bt.buy("fish", 10) and near(bt.job_left("fish"), 165), "ten levels are ordered at once")
	var rest: float = bt.s.coins
	check(not bt.buy("fish") and bt.s.coins == rest, "no second order while building, and nothing is charged")
	bt._build(9.5)
	check(bt.level("fish") == 3 and near(bt.job_left("fish"), 155.5), "the levels arrive one by one")
	check(bt.buy("fish_c") and bt.level("fish_c") == 2 and bt.buy("ware") and bt.busy("ware"), "carriers come at once, other buildings build at the same time")
	var bu = town()
	check(bu.from_json(bt.to_json(0.0)) and bu.s.jobs.fish.n is int and near(bu.job_left("fish"), 155.5), "a building site survives saving")
	bt.s.goods.fish.car_lv = 40   # enough carriers, so that levels count
	var idle: float = bt.flow() * 3600 * bt.away_rate()
	bt.come_back(3600.0)
	check(bt.level("fish") == 11 and bt.level("ware") == 2 and bt.s.jobs.is_empty(), "building goes on while away")
	check(bt.s.offer > idle, "finished levels raise the income while away")
	bu.s.boost = 60.0
	bu.step(1.0)
	check(near(bu.job_left("fish"), 153.5), "double speed also helps the builders")
	a.s.coins = 1000.0
	var d: Dictionary = a.deal("fish", 0)
	check(d.cost <= 1000.0 and d.cost + a.cost_at("fish", 1 + d.n) > 1000.0, "max buys as many as possible")

	# Chain: with equal levels the cooper could eat every plank, still each good reaches ships
	var c = town([], 10)
	for g in c.goods:
		c.s.goods[g].stock = 0.0
	for g in c.goods:
		c.s.ships = [{"st": "dock", "t": 0.0, "orders": [{g: 20.0}], "pick": 0, "held": {}}]
		run(c, 240)
		check(c.ship_ready(0), "order for %s can always be filled" % g)
	for g in c.goods:
		check(c.s.goods[g].stock >= -0.001, "no negative stock of " + g)

	# Ships
	var e = town()
	e.s.ships = [{"st": "dock", "t": 0.0, "orders": [{"fish": 5.0}, {"fish": 3.0}], "pick": 0, "held": {"fish": 5.0}}]
	e.s.goods.fish.stock = 0.0
	e.pick_order(0, 1)
	check(near(e.s.ships[0].held.fish, 3) and near(e.s.goods.fish.stock, 2), "changing the order gives goods back")
	check(near(e.load_ship(0), 18) and e.s.books == 1, "a ship pays three times the price and a book")
	e.s.books = 10
	check(e.add_books(5) == 0, "a full shelf takes no books")

	# Research
	var f = town()
	f.s.books = 2
	f.s.coins = 200.0
	check(not f.start_research("nets"), "books first")
	f.give_books("nets")
	check(f.start_research("nets") and f.s.coins == 0.0, "start a project")
	run(f, 121)
	check(f.has("nets"), "project finishes")
	var h = town(["nets", "farming"], 1)
	h.s.res.put = {"cooperage": 12}
	h.s.coins = 40000.0
	h.start_research("cooperage")
	run(h, 5)
	check(h.research_waits_for_goods() and h.s.res.left == 3600.0, "clock waits for goods")
	h.come_back(3600 * 5)
	check(h.has("cooperage"), "goods arrive and research ends while away")

	# Time away
	var i = town()
	i.come_back(3600.0)
	check(near(i.s.offer, i.flow() * 1800.0), "half income while away")
	i.s.offer = 0.0
	i.come_back(3600.0 * 48)
	check(near(i.s.offer, i.flow() * 4.0 * 3600.0), "at most 8 hours count")

	# Chest, ads
	var j = town()
	check(not j.open_chest("free", "a").is_empty() and j.open_chest("free", "a").is_empty(), "one free chest a day")
	check(not j.open_chest("free", "b").is_empty(), "new chest the next day")
	j.s.res.cur = "library"
	j.s.res.left = 28800.0
	for n in 5:
		j.cut_research("a")
	check(near(j.s.res.left, 28800 - 3 * 1800), "three research ads a day")

	# New harbour
	var k = town(a.b.research.map(func(r): return r.id), 5)
	check(k.stage() == 3 and k.can_found() and k.found_harbour(), "found a harbour")
	check(k.stage() == 1 and k.has("harbour") and near(k.income_mult(), 1.5) and k.s.ships.size() == 2, "what stays and what resets")
	check(not k.can_found(), "the next one has to be earned")
	check(k.open_projects().size() == 1, "books stay useful")

	# Saving
	var text: String = k.to_json(1000.0)
	var l = town()
	check(l.from_json(text) and JSON.stringify(l.s) == text, "save and load give the same state")
	check(l.s.goods.fish.lv is int and not l.from_json("broken"), "whole numbers and broken saves")
	run(l, 60)

	print("%d checks, %d failed" % [count, failed])
	quit(1 if failed else 0)
