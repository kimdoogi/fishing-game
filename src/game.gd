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
	"bait": {"name": "미끼 손질", "desc": "입질이 빨라지고 같은 종의 큰 놈이 잘 문다", "prices": [150, 600, 1800]},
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
var fullness := 100.0         # 0 starving .. 100 full
var snacks: Dictionary = {"kimbap": 1, "cup_noodle": 0}
var buffs: Dictionary = {}    # buff id -> seconds left

var boat_name := ""

func ship_name() -> String:
	return boat_name if not boat_name.is_empty() else str(Data.BOATS.get(boat, {}).get("name", "배"))


func rename_boat(id: String, value: String) -> bool:
	var clean := value.strip_edges().replace("\n", " ").replace("\r", " ").replace("\t", " ").left(18)
	if boat == "" or boat != id or clean.is_empty():
		return false
	boat_name = clean
	changed.emit()
	return true


const MASTER_LESSON := "이게 내가 쓰는 상급 미끼라네. 폭풍 해협에 들어서거든 한번 써 보게. 얕은 바다에선 좀처럼 보기 힘든 녀석이 물지도 모르지."

const NOTES := {
	"bait_lesson": ["고수의 미끼 손질법", MASTER_LESSON],
	"sighting": ["안개 속 은갈치호", "사라진 배가 안개 속에 떠 있다. 옆에 배를 묶고 선미 선실을 조사해 보자."],
	"ghost_chest": ["선실의 보급 상자", "기름종이에 싸인 미끼 두 개를 건져 가방에 보관했다."],
	"bottle": ["유리병 속 해도", "닳은 종이의 북서쪽, 산호 여울에 붉은 ×가 있다. ‘야자섬 사이로 부러진 돛대가 보이면 닻을 내려라.’"],
	"wreck": ["난파선의 선원 수첩", "선원의 유해 곁에 놓인 수첩. ‘선명은 은갈치호. 안개 군도 등대 너머에서 어제도 우리와 같은 이름의 배를 봤다.’"],
	"ghost": ["은갈치호의 마지막 일지", "선미 선실에서 선장의 유해 곁에 남은 일지를 찾았다. ‘선미의 창백한 어군은 유령멸치다. 한 마리를 어창에 넣고 뇌광 미끼로 손질해라. 폭풍 해협에서 그것을 물었던 청새치의 등에는 번개가 흘렀다.’"],
	"legend": ["낚시왕의 첫 전설", "은갈치호가 놓쳤던 번개를 먹은 청새치를 낚았다. 크기와 포획 기록이 도감에 남았다."],
}
var discoveries: Array[String] = []
var harbor_hooks := 0
var bait_stock := {"medium": 0, "high": 0, "storm": 0}
var selected_bait := "basic"
var seen_high_bait := false
var _hook_rng := RandomNumberGenerator.new()


func discover(id: String) -> void:
	if NOTES.has(id) and not discoveries.has(id):
		discoveries.append(id)
		if id == "ghost_chest":
			bait_stock["high"] += 2
		changed.emit()


func bait_known(id: String) -> bool:
	match id:
		"high": return discoveries.has("bait_lesson")
		"storm": return discoveries.has("ghost")
	return id in ["basic", "medium"]


func equip_bait(id: String) -> bool:
	if not bait_known(id): return false
	if id != "basic" and bait_stock.get(id, 0) <= 0:
		return false
	selected_bait = id
	return true


## Only the host rolls a hook and spends the crew's bait.
func hook_result(zone: String, bait: String, near_ghost: bool) -> String:
	if not bait_known(bait) or (bait != "basic" and bait_stock.get(bait, 0) <= 0):
		return "no_bait"
	if not Data.bait_water_ok(zone, bait):
		return "wrong_water"
	if zone == "harbor" and bait == "medium" and not discoveries.has("bottle"):
		harbor_hooks += 1
		if harbor_hooks >= 4 or (harbor_hooks > 1 and _hook_rng.randf() < 0.25):
			discover("bottle")
			return "bottle"
	var fish := Data.pick(zone, _hook_rng, bait, near_ghost)
	if fish.is_empty():
		return "wrong_water"
	if bait != "basic":
		bait_stock[bait] -= 1
		if selected_bait == bait and bait_stock[bait] == 0:
			selected_bait = "basic"
		changed.emit()
	return fish["id"]


func buy_bait(id: String) -> bool:
	if id not in ["medium", "high"] or not bait_known(id):
		return false
	var price: int = Data.BAITS[id]["price"]
	if money < price:
		return false
	money -= price
	bait_stock[id] += 1
	changed.emit()
	return true


func bait_ingredients(id: String) -> Array:
	if id == "basic" or not bait_known(id):
		return []
	var picked: Array[int] = []
	var items: Array = []
	for slot in int(Data.BAITS[id].get("fish_needed", 1)):
		var index := _cheapest_bait_fish(id, picked)
		if index < 0:
			return []
		picked.append(index)
		items.append(hold[index])
	return items


func _cheapest_bait_fish(id: String, picked: Array[int]) -> int:
	var cheapest := -1
	for i in hold.size():
		var item: Dictionary = hold[i]
		if i in picked or item["id"].begins_with("junk") or item["id"] == Data.LEGEND_ID:
			continue
		match id:
			"medium", "high":
				if id == "high" and item["price"] < 350:
					continue
			"storm":
				if not discoveries.has("ghost") or item["id"] != "fish_ghost_anchovy":
					continue
			_:
				return -1
		if cheapest < 0 or item["price"] < hold[cheapest]["price"]:
			cheapest = i
	return cheapest


func craft_bait(id: String, ingredients: Array) -> bool:
	var required := bait_ingredients(id)
	if required.is_empty() or required != ingredients:
		return false
	for fish in required:
		hold.erase(fish)
	bait_stock[id] += 1 if id == "storm" else 3
	changed.emit()
	return true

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


# --- Save / sync -------------------------------------------------------------
# The crew dictionary is both the save file's "crew" block and what the host
# sends to everyone when shared state changes. Personal state (hunger, snacks,
# buffs) belongs to each player and travels separately.

const SAVE_VERSION := 1


func crew_dict(with_chart := true) -> Dictionary:
	var d := {
		"money": money, "hold": hold.duplicate(true), "boat": boat, "boat_name": boat_name, "fuel": fuel, "stamina": stamina,
		"levels": levels.duplicate(), "bonus_fish": bonus_fish, "dex": dex.duplicate(true),
		"rewarded": rewarded.duplicate(),
		"discoveries": discoveries.duplicate(), "harbor_medium_hooks": harbor_hooks, "bait_stock": bait_stock.duplicate(),
	}
	if with_chart:
		d["explored"] = chart_blob()
		var t: Array = []
		for p in trail:
			t.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
		d["trail"] = t
	return d


func load_crew(d: Dictionary) -> void:
	discoveries.clear()
	for note in d.get("discoveries", []):
		if NOTES.has(note):
			discoveries.append(note)
	harbor_hooks = int(d.get("harbor_medium_hooks", 0))
	for id in bait_stock:
		bait_stock[id] = maxi(0, int(d.get("bait_stock", {}).get(id, 0)))
	if not bait_known(selected_bait) or (selected_bait != "basic" and bait_stock[selected_bait] == 0):
		selected_bait = "basic"
	money = int(d.get("money", money))
	hold = d.get("hold", hold).duplicate(true)
	for it in hold:
		it["cm"] = float(it.get("cm", 0.0))
		it["price"] = int(it.get("price", 0))
	boat = d.get("boat", boat)
	boat_name = str(d.get("boat_name", "")).left(18)
	fuel = float(d.get("fuel", fuel))
	stamina = float(d.get("stamina", stamina))
	for k in d.get("levels", {}):
		levels[k] = int(d["levels"][k])
	bonus_fish = d.get("bonus_fish", bonus_fish)
	dex = d.get("dex", dex).duplicate(true)
	for id in dex:
		dex[id]["count"] = int(dex[id].get("count", 0))
		dex[id]["best"] = float(dex[id].get("best", 0.0))
	rewarded = []
	for r in d.get("rewarded", []):
		rewarded.append(int(r))
	if d.has("explored"):
		load_chart(d["explored"])
	if d.has("trail"):
		trail.clear()
		for p in d["trail"]:
			trail.append(Vector2(float(p[0]), float(p[1])))
	changed.emit()


## The exploration grid, compressed and base64'd (a few hundred bytes).
func chart_blob() -> String:
	return Marshalls.raw_to_base64(explored.compress(FileAccess.COMPRESSION_DEFLATE))


func load_chart(blob: String) -> void:
	var raw := Marshalls.base64_to_raw(blob)
	var grid := raw.decompress(map_w * map_h, FileAccess.COMPRESSION_DEFLATE)
	if grid.size() == map_w * map_h:
		explored = grid
		explored_version += 1


func personal_dict() -> Dictionary:
	return {"fullness": snappedf(fullness, 0.1), "snacks": snacks.duplicate(), "buffs": buffs.duplicate(), "bait": selected_bait,
		"seen_high_bait": seen_high_bait}


func load_personal(d: Dictionary) -> void:
	seen_high_bait = bool(d.get("seen_high_bait", false))
	selected_bait = "basic"
	equip_bait(d.get("bait", "basic"))
	fullness = float(d.get("fullness", 100.0))
	snacks = {"kimbap": 0, "cup_noodle": 0}
	for k in d.get("snacks", {}):
		snacks[k] = int(d["snacks"][k])
	buffs = {}
	for k in d.get("buffs", {}):
		buffs[k] = float(d["buffs"][k])
	changed.emit()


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
	if boat_tier() == 0:
		# On foot: the harbour is home, everywhere else needs the first boat.
		if zone == "harbor":
			return ""
		return "배가 없다 — 낚시점에서 나룻배부터 사자"
	if boat_tier() < need[0]:
		var who := ""
		for id in Data.BOAT_ORDER:
			if Data.BOATS[id]["tier"] == need[0]:
				who = Data.BOATS[id]["name"]
		return "이 배로는 %s에 못 간다 — %s 이상 필요" % [Data.ZONES[zone]["name"], who]
	if hull_level() < need[1]:
		var armor: int = Data.BOATS[boat]["armor"]
		if armor > 0:
			return "%s에 들어가려면 선체 보강 %d단계를 더 사야 한다 (이 배는 %d단계 내장)" % [
				Data.ZONES[zone]["name"], need[1] - armor, armor]
		return "%s에 들어가려면 선체 보강 %d단계가 필요하다" % [Data.ZONES[zone]["name"], need[1]]
	return ""


## Hull reinforcement that counts for zones: what was bought plus what the boat has built in.
func hull_level() -> int:
	return level("hull") + (Data.BOATS[boat]["armor"] if boat != "" else 0)


## Galley gear on the current boat.
func has_kit(kind: String) -> bool:
	return boat != "" and Data.BOATS[boat]["kit"].has(kind)


# --- Hunger ------------------------------------------------------------------

## 0 fine, 1 peckish (<30), 2 hungry (<10), 3 drained (0).
func hunger_stage() -> int:
	if fullness <= 0.0:
		return 3
	if fullness < 10.0:
		return 2
	if fullness < 30.0:
		return 1
	return 0


const HUNGER_NAMES: Array = ["", "출출하다", "배고프다", "기운이 없다"]


## Burn `dt` seconds of hunger at activity multiplier `mul`; cold zones add ×1.4
## unless warmed. Also counts buffs down.
func tick_hunger(dt: float, mul: float, cold: bool) -> void:
	if cold and not buffs.has("warm"):
		mul *= 1.4
	if buffs.has("hearty"):
		mul *= 0.6
	var before := hunger_stage()
	fullness = maxf(0.0, fullness - Data.FULL_DRAIN * mul * dt / 60.0)
	var ended := false
	for b in buffs.keys():
		buffs[b] -= dt
		if buffs[b] <= 0.0:
			buffs.erase(b)
			ended = true
	if ended or hunger_stage() != before:
		changed.emit()


func reel_mul() -> float:
	var k: float = [1.0, 0.9, 0.75, 0.75][hunger_stage()]
	return k * (1.1 if buffs.has("fresh") else 1.0)


func walk_mul() -> float:
	return 0.8 if hunger_stage() >= 2 else 1.0


func can_run() -> bool:
	return hunger_stage() < 3


func cast_cap() -> float:
	return 0.7 if hunger_stage() >= 3 else 1.0


func recover_mul() -> float:
	var k := 0.5 if hunger_stage() >= 1 else 1.0
	return k * (1.5 if buffs.has("rested") else 1.0)


func add_buff(id: String, secs: float) -> void:
	buffs[id] = maxf(buffs.get(id, 0.0), secs)


func buy_snack(id: String) -> bool:
	var sn: Dictionary = Data.SNACKS[id]
	if money < sn["price"] or snacks.get(id, 0) >= sn["max"]:
		return false
	money -= sn["price"]
	snacks[id] = snacks.get(id, 0) + 1
	changed.emit()
	return true


## How full a dish made from these hold items would make you.
func food_value(food_id: String, items: Array) -> float:
	var f: Dictionary = Data.FOODS[food_id]
	var full: Array = f["full"]
	var cm := 0.0
	for it in items:
		cm += it["cm"]
	return minf(full[2], full[0] + full[1] * cm)


## Can `food_id` be made at `station` right now? "" if yes, else why not.
func cook_block(food_id: String, station: String) -> String:
	var f: Dictionary = Data.FOODS[food_id]
	if not Data.STATION_CAN.get(station, []).has(f["station"]):
		return "%s이(가) 필요하다" % Data.STATION_NAMES.get(f["station"], f["station"])
	if f.has("snack") and snacks.get(f["snack"], 0) <= 0:
		return "%s이(가) 없다 — 수산시장 매점에서 사 오자" % Data.SNACKS[f["snack"]]["name"]
	if edible().size() < f["fish"]:
		return "물고기가 %d마리 필요하다" % f["fish"]
	return ""


## Hold items that can be eaten (not junk), cheapest first.
func edible() -> Array:
	var out: Array = []
	for it in hold:
		if not String(it.get("id", "")).begins_with("junk_"):
			out.append(it)
	out.sort_custom(func(a, b): return sale_price(a) < sale_price(b))
	return out


## Eat: uses the snack or the given hold items. Returns {"name", "gain", "buffs": [ids]}.
func eat(food_id: String, items: Array = []) -> Dictionary:
	var f: Dictionary = Data.FOODS[food_id]
	if f.has("snack"):
		snacks[f["snack"]] = snacks.get(f["snack"], 0) - 1
	for it in items:
		hold.erase(it)
	var gain := minf(food_value(food_id, items), 100.0 - fullness)
	fullness = minf(100.0, fullness + food_value(food_id, items))
	var got: Array = []
	for b in f["buffs"]:
		add_buff(b[0], b[1])
		got.append(b[0])
	# A fine fish eaten raw is a treat.
	if food_id == "sashimi" and items.size() > 0:
		var fish := Data.fish_by_id(items[0]["id"])
		if not fish.is_empty() and Data.stars(fish) >= 3:
			add_buff("fresh", 180.0)
			got.append("fresh")
	var name: String = f["name"]
	if food_id == "sashimi" and items.size() == 1:
		name = "%s회" % items[0]["name"]
	elif food_id == "grilled" and items.size() == 1:
		name = "%s 구이" % items[0]["name"]
	changed.emit()
	return {"name": name, "gain": gain, "buffs": got, "icon": f["icon"]}


## Take these items out of the hold, matching by species, size and variant
## (they may be copies that came over the network).
func remove_items(items: Array) -> void:
	for it in items:
		for i in hold.size():
			var h: Dictionary = hold[i]
			if h["id"] == it["id"] and absf(float(h["cm"]) - float(it["cm"])) < 0.01 \
					and h.get("variant", "normal") == it.get("variant", "normal"):
				hold.remove_at(i)
				break
	changed.emit()


## A nap in the bunk.
func nap() -> void:
	stamina = stamina_max()
	add_buff("rested", 300.0)
	changed.emit()


func can_buy_boat(id: String) -> bool:
	return Data.BOATS[id]["tier"] > boat_tier() and money >= Data.BOATS[id]["price"]


func buy_boat(id: String) -> bool:
	if not can_buy_boat(id):
		return false
	money -= Data.BOATS[id]["price"]
	boat = id
	boat_name = ""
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
	if fish["id"] == Data.LEGEND_ID:
		discover("legend")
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
