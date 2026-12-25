extends SceneTree
## Simulated player. Checks the pace of the game without graphics:
##   godot --headless --path . -s tools/play_week.gd -- [days] [ads] [seed]
## Four visits of 8 minutes a day, as in the design document.

const Sim = preload("res://src/sim.gd")
const VISITS := [8.0, 12.5, 17.5, 21.5]
const VISIT_SEC := 480.0
const DT := 0.1

var sim
var now := 0.0
var longest_wait := 0.0
var longest_info := ""


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var days := int(a[0]) if a.size() > 0 else 10
	var ads := a.size() > 1 and a[1] == "ads"
	sim = Sim.new(Sim.load_balance())
	if a.size() > 3:   # try another curve
		sim.b.build_time.power = float(a[3])
	sim.rng.seed = int(a[2]) if a.size() > 2 else 1
	sim.researched.connect(func(id): note("research  " + id))
	var last := 0.0
	var stage := 1
	for day in days:
		for hour in VISITS:
			now = day * 86400.0 + hour * 3600.0
			if last > 0.0:
				sim.come_back(now - last)
				sim.collect_offer(2.0 if ads else 1.0)
			var t := 0.0
			var next := 0.0
			while t < VISIT_SEC:
				sim.step(DT)
				t += DT
				now += DT
				for ship in sim.s.ships:
					if ship.st == "dock" and ship.t > longest_wait:
						longest_wait = ship.t
						longest_info = "day %d, order %s, held %s" % [day + 1, sim.order_of(ship), ship.held]
				if t >= next:
					next += 1.0
					act(str(day), ads)
					if t > VISIT_SEC - 2.0:
						queue_up()
				if sim.stage() != stage:
					stage = sim.stage()
					note("STAGE     %d" % stage)
			last = now
		print("  end of day %d: %s coins, %s/s, %d ships, %d of 16 research, levels %s" % [day + 1, num(sim.s.coins),
			num(sim.flow()), sim.s.stats.ships, sim.s.res.done.size(), sim.goods.map(func(g): return "%d/%d" % [sim.s.goods[g].lv, sim.s.goods[g].car_lv])])
	print("longest time a ship waited: %d s (%s)" % [longest_wait, longest_info])
	quit()


func num(x: float) -> String:
	return String.num_scientific(snappedf(x, pow(10.0, floorf(log(maxf(x, 1.0)) / log(10.0)) - 2.0)))


func note(t: String) -> void:
	print("day %d %02d:%02d  %s" % [int(now / 86400) + 1, int(now / 3600) % 24, int(now / 60) % 60, t])


func act(day: String, ads: bool) -> void:
	for i in sim.s.ships.size():
		sim.load_ship(i)
	sim.take_goal()
	sim.open_chest("free", day)
	if ads:
		sim.open_chest("ad", day)
		sim.start_boost()
		if sim.s.res.left > 1800.0:
			sim.cut_research(day)
	# Books go to the first open project; a full project starts as soon as it can.
	var save_for := 0.0
	for q in sim.open_projects():
		sim.give_books(q.id)
		if sim.s.res.cur == "" and sim.books_in(q.id) >= q.books:
			if not sim.start_research(q.id):
				save_for = maxf(save_for, q.coins)
	if sim.has("harbour") and sim.can_found() and sim.s.goods.cloth.lv > 0:
		note("NEW HARBOUR possible after earning %s, income %s/s" % [num(sim.s.total), num(sim.flow())])
		sim.found_harbour()
		return
	for n in 20:
		if not shop(save_for):
			break


## Before leaving, the player gives every building something to do.
func queue_up() -> void:
	for g in sim.goods:
		if sim.s.goods[g].lv > 0 and not sim.busy(g):
			for n in range(10, 0, -1):
				if sim.deal(g, n).cost <= sim.s.coins * .5:
					sim.buy(g, n)
					break


## Buys whatever pays for itself fastest, like an attentive player would.
func shop(save_for: float) -> bool:
	var budget: float = sim.s.coins - save_for
	for g in sim.goods:
		if sim.is_open(g) and sim.s.goods[g].lv == 0 and not sim.busy(g):
			if budget >= sim.cost_at(g, 0):
				note("built     " + g)
				return sim.buy(g)
	var base: float = sim.flow()
	var best := ""
	var score := 0.0
	for g in sim.goods:
		if sim.s.goods[g].lv == 0:
			continue
		var k: String = g if sim.prod(g) <= sim.haul(g) else g + "_c"
		if sim.busy(k):
			continue
		var c: float = sim.cost_at(k, sim.level(k))
		if c > budget:
			continue
		sim._add_levels(k, 1)
		var gain: float = sim.flow() - base
		sim._add_levels(k, -1)
		var v: float = maxf(gain, base * 0.002) / c
		if v > score:
			score = v
			best = k
	for k in ["ware", "pier"]:
		if not sim.busy(k) and sim.level(k) < 12 and sim.cost_at(k, sim.level(k)) < budget * 0.15:
			best = k
	return best != "" and sim.buy(best)
