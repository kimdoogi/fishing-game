extends Node
## Crew-wide state: the shared wallet, what is in the hold, and what has been bought.
## One instance, owned by main. Everything here is what a save file (and later the
## host's authoritative state) will hold.

signal changed

const Data := preload("res://src/data.gd")

const HOLD_PER_LEVEL := 6
const FUEL_PER_LEVEL := 3.0
const BONUS := 1.5

## Each upgrade has three levels; `prices[level]` is the cost of the next one.
const UPGRADES: Dictionary = {
	"rod": {"name": "낚싯대", "desc": "지친 물고기를 더 빨리 감는다", "prices": [300, 900, 2500]},
	"reel": {"name": "릴", "desc": "더 멀리 던지고 줄이 길어진다", "prices": [250, 800, 2200]},
	"line": {"name": "낚싯줄", "desc": "장력이 천천히 올라 잘 안 끊어진다", "prices": [200, 700, 2000]},
	"bait": {"name": "미끼", "desc": "입질이 빨라지고 큰 놈이 잘 문다", "prices": [150, 600, 1800]},
	"engine": {"name": "엔진", "desc": "배가 빨라진다", "prices": [800, 2400, 6000]},
	"hold": {"name": "어창", "desc": "물고기를 6마리 더 싣는다", "prices": [500, 1500, 4000]},
	"tank": {"name": "연료 탱크", "desc": "연료 +3분. 더 멀리 나갔다 올 수 있다", "prices": [600, 1800, 4500]},
	"hull": {"name": "선체 보강", "desc": "1단계 유빙 해역 · 2단계 심연 해구 · 3단계 지도 밖", "prices": [6000, 15000, 40000]},
}
const ORDER: Array = ["rod", "reel", "line", "bait", "engine", "hold", "tank", "hull"]

var money := 0
var hold: Array = []          # each: {"name", "id", "cm", "price", "variant"}
var boat := ""                # owned boat id, "" while still fishing from the pier
var fuel := 0.0               # minutes left in the tank
var stamina := 0.0            # rowboat: minutes of rowing left
var levels: Dictionary = {}
var bonus_fish := ""          # today's sought-after species sells for BONUS x
var dex: Dictionary = {}      # species id -> {"count": int, "best": float, "variants": {id: true}}
var rewarded: Array = []      # encyclopedia milestones already paid

## Sea chart: which 50 m cells have been seen, and the dotted trail behind the boat.
const MAP_MIN := Vector2(-1750.0, -4250.0)
const MAP_MAX := Vector2(1750.0, 1300.0)
const CELL := 50.0
const SIGHT := 320.0
var map_w := int((MAP_MAX.x - MAP_MIN.x) / CELL)
var map_h := int((MAP_MAX.y - MAP_MIN.y) / CELL)
var explored := PackedByteArray()
var explored_version := 0
var trail: Array[Vector2] = []


func _init() -> void:
	for key in ORDER:
		levels[key] = 0
	explored.resize(map_w * map_h)
	reveal(Vector2.ZERO, 700.0)
	# The town and the hills behind it are home: always on the chart.
	for y in map_h:
		for x in map_w:
			if MAP_MIN.y + (y + 0.5) * CELL > 40.0:
				explored[y * map_w + x] = 1


## Mark everything within `radius` of a world x/z point as seen.
func reveal(p: Vector2, radius := SIGHT) -> void:
	var changed_any := false
	var c0 := Vector2i(floori((p.x - radius - MAP_MIN.x) / CELL), floori((p.y - radius - MAP_MIN.y) / CELL))
	var c1 := Vector2i(floori((p.x + radius - MAP_MIN.x) / CELL), floori((p.y + radius - MAP_MIN.y) / CELL))
	for y in range(maxi(c0.y, 0), mini(c1.y, map_h - 1) + 1):
		for x in range(maxi(c0.x, 0), mini(c1.x, map_w - 1) + 1):
			var centre := MAP_MIN + Vector2(x + 0.5, y + 0.5) * CELL
			if centre.distance_to(p) <= radius and explored[y * map_w + x] == 0:
				explored[y * map_w + x] = 1
				changed_any = true
	if changed_any:
		explored_version += 1


func seen(p: Vector2) -> bool:
	var x := floori((p.x - MAP_MIN.x) / CELL)
	var y := floori((p.y - MAP_MIN.y) / CELL)
	if x < 0 or y < 0 or x >= map_w or y >= map_h:
		return false
	return explored[y * map_w + x] == 1


func add_trail(p: Vector2) -> void:
	if trail.is_empty() or trail[-1].distance_to(p) > 30.0:
		trail.append(p)
		if trail.size() > 600:
			trail.remove_at(0)


func level(key: String) -> int:
	return levels.get(key, 0)


func max_level(key: String) -> int:
	return UPGRADES[key]["prices"].size()


## Cost of the next level, or -1 when maxed.
func next_price(key: String) -> int:
	var lv := level(key)
	if lv >= max_level(key):
		return -1
	return UPGRADES[key]["prices"][lv]


func buy(key: String) -> bool:
	var price := next_price(key)
	if price < 0 or money < price:
		return false
	money -= price
	levels[key] = level(key) + 1
	changed.emit()
	return true


func hold_capacity() -> int:
	var base: int = Data.BOATS[boat]["hold"] if boat != "" else Data.DOCK_HOLD
	return base + HOLD_PER_LEVEL * level("hold")


func boat_tier() -> int:
	return Data.BOATS[boat]["tier"] if boat != "" else 0


func fuel_max() -> float:
	if boat == "" or Data.BOATS[boat]["fuel"] <= 0.0:
		return 0.0
	return Data.BOATS[boat]["fuel"] + FUEL_PER_LEVEL * level("tank")


func stamina_max() -> float:
	return Data.BOATS[boat]["stamina"] if boat != "" else 0.0


## "" when the current boat may enter the zone, else why not.
func zone_block(zone: String) -> String:
	var need: Array = Data.ZONE_NEEDS.get(zone, [1, 0])
	if boat_tier() < need[0]:
		var who := ""
		for id in Data.BOAT_ORDER:
			if Data.BOATS[id]["tier"] == need[0]:
				who = Data.BOATS[id]["name"]
		return "이 배로는 %s에 못 간다 — %s 이상 필요" % [Data.ZONES[zone]["name"], who]
	if level("hull") < need[1]:
		return "%s에 들어가려면 선체 보강 %d단계가 필요하다" % [Data.ZONES[zone]["name"], need[1]]
	return ""


func can_buy_boat(id: String) -> bool:
	return Data.BOATS[id]["tier"] > boat_tier() and money >= Data.BOATS[id]["price"]


func buy_boat(id: String) -> bool:
	if not can_buy_boat(id):
		return false
	money -= Data.BOATS[id]["price"]
	boat = id
	fuel = fuel_max()
	stamina = stamina_max()
	changed.emit()
	return true


## Top up at the berth. Pays for what it can; returns [minutes, cost].
func refuel() -> Array:
	stamina = stamina_max()
	var want := fuel_max() - fuel
	if want <= 0.01:
		return [0.0, 0]
	var afford := float(money) / float(Data.FUEL_PRICE)
	var got := minf(want, afford)
	var cost := int(ceil(got * Data.FUEL_PRICE))
	fuel += got
	money -= cost
	changed.emit()
	return [got, cost]


## Towed home: the tow costs a share of the hold. Returns the fee.
func tow_fee() -> int:
	return maxi(100, int(round(hold_value() * Data.TOW_SHARE)))


func pay_tow() -> int:
	var fee := mini(tow_fee(), money + hold_value())
	var from_money := mini(fee, money)
	money -= from_money
	var rest := fee - from_money
	# Whatever the wallet can't cover is paid in fish, cheapest first.
	if rest > 0:
		hold.sort_custom(func(a, b): return a["price"] < b["price"])
		while rest > 0 and not hold.is_empty():
			rest -= hold[0]["price"]
			hold.remove_at(0)
	fuel = maxf(fuel, fuel_max() * 0.25)
	stamina = stamina_max()
	changed.emit()
	return fee


## Note a landed fish in the encyclopedia. Says whether it was a first, a record,
## a first of its variant, and any milestone prize it unlocked.
func record(fish: Dictionary, cm: float, variant := "normal") -> Dictionary:
	var entry: Dictionary = dex.get(fish["id"], {"count": 0, "best": 0.0, "variants": {}})
	var first: bool = entry["count"] == 0
	var best: bool = not first and cm > entry["best"]
	var new_variant: bool = not entry["variants"].has(variant)
	entry["count"] += 1
	entry["best"] = maxf(entry["best"], cm)
	entry["variants"][variant] = true
	dex[fish["id"]] = entry
	var prize := 0
	if first:
		for r in Data.DEX_REWARDS:
			var need: int = r[0] if r[0] > 0 else Data.FISH.size()
			if dex.size() >= need and not rewarded.has(r[0]):
				rewarded.append(r[0])
				prize += r[1]
				money += r[1]
	changed.emit()
	return {"new": first, "record": best, "new_variant": new_variant and variant != "normal", "prize": prize}


## Giant / gold / rainbow catches across all species (not the ordinary ones).
func variants_caught() -> int:
	var n := 0
	for e in dex.values():
		for v in e["variants"]:
			if v != "normal":
				n += 1
	return n


func caught(id: String) -> bool:
	return dex.has(id)


func add_catch(fish: Dictionary, cm: float, price: int, variant := "normal") -> bool:
	if hold.size() >= hold_capacity():
		return false
	hold.append({"name": fish["name"], "id": fish["id"], "cm": cm, "price": price, "variant": variant})
	changed.emit()
	return true


func sale_price(item: Dictionary) -> int:
	if item["name"] == bonus_fish:
		return int(round(item["price"] * BONUS))
	return item["price"]


func hold_value() -> int:
	var total := 0
	for item in hold:
		total += sale_price(item)
	return total


func sell_all() -> int:
	var total := hold_value()
	money += total
	hold.clear()
	changed.emit()
	return total
