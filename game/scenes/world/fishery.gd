extends RefCounted
## 水域由落点判定。抛竿、下网与投笼时锁定当时的潮汐、时间和渔获。
const SEA := ["bay","reef"]
const POT_BAITS := {"fish_bait":240,"worm":240,"stream_fish":300,"surf_clam":300,"kelp":360}
const POT := "crab_pot"
const NO_SPOT := Vector2i(-1,-1)
var world: MainWorld
var netted := {}
var pots := {}
# 体长为游戏图鉴的采样范围和皇冠线，单位 cm。记录按毫米整数保存。
const LENGTH := {
	"stream_fish":[8,28,25],"crucian":[12,41,38],"reed_carp":[25,105,96],
	"brook_trout":[16,68,61],"fall_salmon":[35,125,112],"ice_smelt":[6,24,22],
	"rain_catfish":[26,140,129],"river_eel":[29,116,105],"pond_loach":[6,27,24],
	"river_prawn":[3,16,15],"mitten_crab":[4,15,14],"pond_snail":[1,7,6.5],
	"sardine":[9,31,28],"flatfish":[18,78,70],"mackerel":[18,64,58],
	"red_bream":[23,91,82],"striped_tuna":[62,225,208],"moon_squid":[14,79,71],
	"tiger_prawn":[9,33,30],"blue_crab":[7,27,25],"rock_lobster":[22,62,57],
	"oyster":[5,18,16],"sea_urchin":[4,13,12],"little_octopus":[7,31,28],
	"glass_eel":[17,78,70],"cave_shrimp":[3,13,12],"firefin":[21,98,90],
	"surf_clam":[2,11,10],"fiddler_crab":[2,8,7.5],"sea_bass":[24,116,104],
	"crystal_fish":[11,46,42]
}
const RARE := ["striped_tuna","moon_squid","firefin","glass_eel","fall_salmon"]
var landings := {}
var lengths := {}
var _size_rng:=RandomNumberGenerator.new()
var _rng := RandomNumberGenerator.new()

func _init(owner: MainWorld) -> void:
	world = owner
	_rng.randomize()
	_size_rng.randomize()

func reset(data: Dictionary) -> void:
	pots.clear()
	landings = data.get("landings",{}).duplicate()
	lengths = data.get("lengths",{}).duplicate()
	netted = data.get("netted",{}).duplicate()
	for key in netted.keys():
		if int(netted[key]) != TimeManager.day:
			netted.erase(key)

func measure(id:String) -> int:
	if not LENGTH.has(id): return 0
	var span:Array=LENGTH[id]
	return roundi(10.0*lerpf(span[0],span[1],pow(_size_rng.randf(),1.35)))

func best_size(id:String,count:int) -> int:
	var best:=0
	for i in count:
		best=maxi(best,measure(id))
	return best

func crown(id:String) -> int:
	return roundi(LENGTH[id][2]*10) if LENGTH.has(id) else 0

func needs_tug(id:String, mm:int) -> bool:
	return id in RARE or (LENGTH.has(id) and mm>=crown(id))

func record(id:String,count:int,measured:=0) -> void:
	if count<=0 or not LENGTH.has(id):
		return
	var first:=not landings.has(id)
	landings[id]=int(landings.get(id,0))+count
	world.voyage.remember("catch")
	var best:=measured if measured>0 else best_size(id,count)
	if best>int(lengths.get(id,0)):
		lengths[id]=best
		EventBus.fish_record.emit(id,best,first,best>=crown(id))

func zone(tile: Vector2i) -> String:
	if world.caves.active:
		return "deep" if world.caves.depth >= 6 else "cave"
	var gen := world.generator
	if gen.get_biome_at_tile(tile.x,tile.y) == "ocean":
		if gen.island != null and gen.island.inland(Vector2(tile)+Vector2.ONE*0.5) <= -2.0:
			return "reef"
		return "bay"
	for dy in range(1,4):
		for dx in range(-1,2):
			if gen._landforms.get(tile+Vector2i(dx,-dy)) == "waterfall":
				return "falls"
	if gen._is_home_pond(tile.x,tile.y):
		return "pond"
	if gen.island != null and gen.island.lakes.has(tile):
		return "lake"
	return "stream"

func _key(tile: Vector2i) -> String:
	return "%d,%d" % [tile.x,tile.y]

# 静态位置进入区块缓存。被撒网惊散的鱼群次日重新出现，水母也同步隐藏。
func school_site(tile: Vector2i) -> bool:
	var gen := world.generator
	if gen.get_biome_at_tile(tile.x,tile.y) == "ocean":
		if gen.island != null and tile == WorldGenerator.Island.DOCK + Vector2i(-1,3):
			return true
		return WorldGenerator.Shore.shoal(gen,tile)
	# 水瀑下和池塘南沿各留一群，入门时能看出两种淡水环境的区别。
	if tile == gen.home + Vector2i(-8,4) or tile == gen.home + Vector2i(-8,6):
		return true
	return posmod(hash(Vector3i(tile.x,tile.y,gen.seed_value ^ 0x251a)),16) == 0

func visible_school(tile: Vector2i) -> bool:
	return int(netted.get(_key(tile),0)) != TimeManager.day and not pots.has(tile)

func school(tile: Vector2i) -> bool:
	return not world.on_expedition and school_site(tile) and visible_school(tile)

func net_spot(tile: Vector2i, origin: Vector2) -> Vector2i:
	if world.on_expedition or world.in_interior:
		return NO_SPOT
	for offset in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var candidate: Vector2i = tile + offset
		if origin.distance_to(world.tile_to_world_center(candidate)) > 4 * WorldGenerator.TILE_SIZE:
			continue
		if world.get_tile_type(candidate.x,candidate.y) == "water" and school(candidate):
			return candidate
	return NO_SPOT

func _conditions(area: String, grouped: bool, bait: String) -> Dictionary:
	var flags := {}
	if area in ["cave","deep"]:
		flags.echo = world.caves.effects.echo_left > 0
	else:
		flags[TimeManager.get_season()] = true
		flags.morning = TimeManager.time_of_day < 4.0/24.0
		flags.day = TimeManager.get_phase() == "day"
		flags.dark = not flags.day
		flags.rain = TimeManager.is_raining()
		flags.snow = TimeManager.is_snowing()
		if area in SEA:
			flags.low = WorldGenerator.Shore.low_tide()
			flags.high = not flags.low
	flags.shoal = grouped
	if not bait.is_empty():
		flags["bait" if bait == "fish_bait" else bait] = true
	return flags

func catch_pool(area: String, method: String, grouped: bool, bait: String) -> Dictionary:
	var table: Dictionary = ItemDB.fisheries.zones[area][method]
	var flags := _conditions(area,grouped,bait)
	var result := {}
	for id: String in table:
		var weight := float(table[id])
		var factors: Dictionary = ItemDB.fisheries.peaks.get(id,{})
		for key: String in factors:
			if key.ends_with("_only"):
				if not flags.get(key.trim_suffix("_only"),false):
					weight = 0
					break
			elif flags.get(key,false):
				weight *= float(factors[key])
		if weight > 0:
			result[id] = weight
	return result

func roll(tile: Vector2i, method: String, bait := "") -> String:
	var pool := catch_pool(zone(tile),method,method!="pot" and school(tile),bait)
	var total := 0.0
	for weight: float in pool.values():
		total += weight
	var pick := _rng.randf() * total
	for id: String in pool:
		pick -= pool[id]
		if pick <= 0:
			return id
	return pool.keys().back()

func inspect_water(tile: Vector2i) -> Dictionary:
	if not world.on_expedition and world.generator.in_fog(world.tile_to_world_center(tile)):
		return {"title":"裂雾", "detail":"鱼漂会消失在雾里，请向近处抛竿"}
	var area := zone(tile)
	var grouped := school(tile)
	var title: String = ItemDB.fisheries.zones[area].name
	if area in SEA:
		title += " · " + ("低潮" if WorldGenerator.Shore.low_tide() else "涨潮")
	if grouped:
		title += " · 夜光水母" if area in SEA and TimeManager.is_night() else " · 鱼群"
	var tool = GameManager.get_selected_item()
	var held := String(tool.id) if tool != null else ""
	var method := "rod"
	var help := "Shift + 左键可挂饵"
	var bait := ""
	if held == "cast_net" and not world.on_expedition:
		method = "net"
		help = "左键撒网 · 次日补充" if grouped else "瞄准成群的鱼影撒网"
	elif (held == POT or POT_BAITS.has(held)) and not world.on_expedition:
		method = "pot"
		if held == POT:
			help = "左键下笼 · E 投饵" if can_place(tile) else "蟹笼需紧挨岸边或桥面"
		else:
			bait = held
			help = "%s下笼 · %s" % [ItemDB.get_item_name(held),KitchenRules.estimate(POT_BAITS[held])]
	elif grouped:
		help = "涨潮双鱼 · 也可撒网" if area in SEA and not WorldGenerator.Shore.low_tide() else "咬钩更快 · 也可撒网"
	elif world.caves.active:
		help = "晶簇共鸣会吸引珍稀鱼"
	if method == "rod" and Input.is_key_pressed(KEY_SHIFT) and GameManager.count_item("fish_bait") > 0:
		bait = "fish_bait"
		help = "挂饵抛竿 · 咬钩更快"
	var pool := catch_pool(area,method,grouped and method != "pot",bait)
	var ids := pool.keys()
	ids.sort_custom(func(a,b): return pool[a] > pool[b])
	var names := PackedStringArray()
	for i in mini(3,ids.size()):
		names.append(ItemDB.get_item_name(ids[i]))
	var mode: String = {"pot":"笼捕","net":"撒网","rod":"垂钓"}[method]
	return {"title":title, "detail":"%s · %s\n%s    [L] 图鉴"%[mode,"、".join(names),help]}

func can_place(tile: Vector2i) -> bool:
	if world.in_interior or world.on_expedition or world.get_tile_type(tile.x,tile.y) != "water":
		return false
	if world.generator.in_fog(world.tile_to_world_center(tile)) or not world.get_structure_info_at(tile.x,tile.y).is_empty():
		return false
	if tile.x < 0 or tile.y < 0 or tile.x >= world.generator.size or tile.y >= world.generator.size:
		return false
	for dir in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		var bank: Vector2i = tile + dir
		if not world.is_tile_blocked(bank.x,bank.y) and world.is_circle_walkable(world.tile_to_world_center(bank),8.5):
			return true
	return false

func ready(pot: Dictionary) -> bool:
	return pot.has("catch") and TimeManager.game_minutes() >= float(pot.finish)

func pot_hint(pot: Dictionary) -> String:
	if ready(pot):
		return "[E] 收取%s ×%d" % [ItemDB.get_item_name(pot["catch"]),int(pot.amount)]
	if pot.has("catch"):
		var mins := ceili(float(pot.finish)-TimeManager.game_minutes())
		return "%s作饵 · 还需 %s" % [ItemDB.get_item_name(pot.bait),KitchenRules.estimate(mins)]
	var slot = GameManager.get_selected_item()
	if slot != null and POT_BAITS.has(slot.id):
		return "[E] 投入%s ×1   [Shift+E] 收回空笼" % ItemDB.get_item_name(slot.id)
	return "手持鱼饵、蚯蚓、溪鱼、花蛤或海带按 E 投饵 · Shift+E 收回空笼"

func tend(tile: Vector2i, pot: Dictionary) -> void:
	if not pot.has("catch") and Input.is_key_pressed(KEY_SHIFT):
		world.dismantle_structure(tile.x,tile.y)
		return
	if ready(pot):
		var id := String(pot["catch"])
		var amount := int(pot.amount)
		var remaining := GameManager.add_item(id,amount)
		if remaining < amount:
			record(id,amount-remaining)
			world.overlay_root.pickup(world.tile_to_world_center(tile),id,amount-remaining,0)
			SfxManager.play("pickup")
		if remaining == 0:
			for key in ["catch","amount","bait","finish"]:
				pot.erase(key)
		else:
			pot.amount = remaining
			EventBus.toast_requested.emit("背包已满，余下的渔获留在笼中。",Color("#ffcf75"))
	elif pot.has("catch"):
		EventBus.toast_requested.emit(pot_hint(pot),Color("#a8e3ff"))
		return
	else:
		var slot = GameManager.get_selected_item()
		if slot == null or not POT_BAITS.has(slot.id):
			EventBus.toast_requested.emit(pot_hint(pot),Color("#ffc780"))
			return
		var bait := String(slot.id)
		pot["catch"] = roll(tile,"pot",bait)
		pot.bait = bait
		pot.amount = 2 if bait in ["fish_bait","worm"] and _rng.randf() < 0.28 else 1
		pot.finish = TimeManager.game_minutes() + POT_BAITS[bait]
		GameManager.consume_slot(GameManager.selected_slot,1)
		SfxManager.play("water")
		EventBus.toast_requested.emit(pot_hint(pot),Color("#92ede1"))
	var parts := world.split_tile(tile.x,tile.y)
	var chunk := world.chunk_stream.ensure_chunk(parts[0],parts[1])
	chunk.dirty = true
	world.views.refresh_at(tile.x,tile.y,"structure")
	world.player.motion.play("pick",world.player.position.direction_to(world.tile_to_world_center(tile)),0.30)

func mark_netted(tile: Vector2i) -> void:
	netted[_key(tile)] = TimeManager.day

func draw_pots(canvas: Control, scale_px: Vector2) -> void:
	for tile: Vector2i in pots:
		var center := (Vector2(tile) + Vector2.ONE*0.5) * scale_px
		var color := Color("#ffd55d") if ready(pots[tile]) else Color("#88e6fd")
		canvas.draw_rect(Rect2(center - Vector2(2.5,2.5),Vector2(5,5)),Color("#22213b"))
		canvas.draw_rect(Rect2(center - Vector2(1.5,1.5),Vector2(3,3)),color)
