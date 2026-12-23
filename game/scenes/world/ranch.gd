extends Node
## 牧场数据独立于视野区块，远处只结算每日账目。
signal requested(page: String, key: String)
const CAP := {"coop":6,"barn":4,"pigpen":4,"hutch":6,"kennel":4,"stable":3}
const EGGS := {"wild_egg":"silkie","water_egg":"duck","owl_egg":"owl","falcon_egg":"falcon","live_bunny":"bunny","piglet":"pig"}
const ACCESSORIES := {"ox":["plow","icebag"],"horse":["shoes"],"falcon":["harness"]}
const MODES := {"home":"留家","follow":"随行","stay":"待命"}
const TRAP_BAITS := ["carrot", "radish", "daikon", "lettuce"]
const TRAP_SAFE_PLAYER_DIST := 6.0 * 32.0
var _trap_spawn_cd := {}
var w
var yards := {}
var herd := {}
var views := {}
var serial := 0
var last_day := 0
var last_weather := ""
var bash_delay := 0.0
var horn_pose := 0.0
var _bash_clock := -1.0
var _bash_dir := Vector2.ZERO
var _bash_enemy
var _bash_check := 0.0
const Attack := preload("res://scenes/entities/wild_attack.gd")
const ConstructionScript := preload("res://scenes/world/construction.gd")
const ENCLOSURE_IDS := ["coop", "barn", "pigpen", "hutch", "kennel", "stable"]
const FEED_SLOTS_ENCLOSURE := 8
const FEED_SLOTS_TROUGH := 12
var plow_delay := 0.0
var riding := ""
var bound := ""
var summoning_uid := ""
var _summon_timer := 0.0
var flying := false
var height := 0.0
var poison := 0.0
var web := 0.0
var marked := {}
var timer := 0.0
var scan := 0.0
var rice := []
var last_pet := -1
var message := ""
var nests := {}
var _nest_grid := preload("res://scenes/world/spatial_grid.gd").new()
var _nest_positions := {}
var exhausted := false

func reset(world, state: Dictionary) -> void:
	w = world
	for v in views.values():
		if is_instance_valid(v):
			v.queue_free()
	views.clear()
	herd = state.get("herd",{}).duplicate(true)
	yards = state.get("yards",{}).duplicate(true)
	serial = int(state.get("serial",0))
	last_day = int(state.get("day",TimeManager.day))
	last_weather = state.get("weather",TimeManager.weather)
	last_pet = int(state.get("pet",-1))
	_nest_grid.clear()
	_nest_positions.clear()
	nests = state.get("nests",{}).duplicate(true)
	for key in nests.keys():
		if nests[key].id=="falcon_egg":
			nests.erase(key)
		else:
			_index_nest(key)
	bound = state.get("bound","")
	riding = ""
	summoning_uid = ""
	_summon_timer = 0.0
	flying = false
	height = 0.0
	timer = 0.0
	bash_delay = 0.0
	_end_bash()
	plow_delay = 0.0
	poison = 0.0
	var legacy_dung := {"bird_dung":"manure","goose_dung":"manure","sheep_dung":"manure","rabbit_dung":"manure","pig_dung":"cow_dung"}
	for y in yards.values():
		for s in y.get("goods", []):
			if legacy_dung.has(s.get("id","")):
				s.id = legacy_dung[s.id]
	web = 0.0
	rice.clear()
	marked.clear()
	_trap_spawn_cd.clear()
	message = ""

func snapshot() -> Dictionary:
	return {"herd":herd,"yards":yards,"day":last_day,"weather":last_weather,"serial":serial,"pet":last_pet,"bound":bound,"nests":nests}.duplicate(true)

func say(s: String) -> bool:
	message = s
	EventBus.toast_requested.emit(s,Color("#ffdf9d"))
	return false

func key_at(t: Vector2i) -> String:
	return "%d,%d"%[t.x,t.y]

func tile(key: String) -> Vector2i:
	return Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)))

func pos(key: String) -> Vector2:
	if yards.has(key) and w != null:
		var r := yard_rect_tiles(key)
		return (Vector2(r.position) + Vector2(r.size) * 0.5) * float(WorldGenerator.TILE_SIZE)
	return w.tile_to_world_center(tile(key))

func yard_rect_tiles(key: String) -> Rect2i:
	var t := tile(key)
	if not yards.has(key):
		return Rect2i(t, Vector2i.ONE)
	return Rect2i(t, ConstructionScript.structure_size(String(yards[key].get("id", ""))))

func yard_rect_px(key: String) -> Rect2:
	var r := yard_rect_tiles(key)
	var ts := float(WorldGenerator.TILE_SIZE)
	return Rect2(Vector2(r.position) * ts, Vector2(r.size) * ts)

func enclosure_yard_rect(key: String) -> Rect2:
	if not yards.has(key):
		return Rect2()
	var id := String(yards[key].get("id", ""))
	if not ConstructionScript.ENCLOSURE_SPECS.has(id):
		return Rect2()
	var spec: Dictionary = ConstructionScript.ENCLOSURE_SPECS[id]
	var full := yard_rect_px(key)
	var sh := float(spec.shelter_px)
	return Rect2(full.position.x + 22.0, full.position.y + sh + 16.0, maxf(24.0, full.size.x - 44.0), maxf(24.0, full.size.y - sh - 34.0))

func enclosure_trough_pos(key: String) -> Vector2:
	if not yards.has(key):
		return pos(key)
	var id := String(yards[key].get("id", ""))
	if not ConstructionScript.ENCLOSURE_SPECS.has(id):
		return pos(key)
	var spec: Dictionary = ConstructionScript.ENCLOSURE_SPECS[id]
	var full := yard_rect_px(key)
	return full.position + spec.trough_off + Vector2(float(spec.trough_w) * 0.5, 22.0)

func _rect_tile_distance(a: Rect2i, b: Rect2i) -> float:
	var dx := maxi(0, maxi(a.position.x - (b.end.x - 1), b.position.x - (a.end.x - 1)))
	var dy := maxi(0, maxi(a.position.y - (b.end.y - 1), b.position.y - (a.end.y - 1)))
	return Vector2(dx, dy).length()

func _enclosure_near_water(key: String) -> bool:
	var r := yard_rect_tiles(key)
	for y in range(r.position.y - 1, r.end.y + 1):
		for x in range(r.position.x - 1, r.end.x + 1):
			if r.has_point(Vector2i(x, y)):
				continue
			if w.get_tile_type(x, y) == "water":
				return true
	return false

func ensure_feed_slots(key: String) -> Array:
	if not yards.has(key):
		return []
	var y: Dictionary = yards[key]
	var id := String(y.get("id", ""))
	var cap := FEED_SLOTS_TROUGH if id == "trough" else (FEED_SLOTS_ENCLOSURE if id in ENCLOSURE_IDS else 0)
	if cap <= 0:
		return []
	if not y.has("feed_slots") or not (y["feed_slots"] is Array):
		var arr := []
		arr.resize(cap)
		y["feed_slots"] = arr
	elif y["feed_slots"].size() < cap:
		y["feed_slots"].resize(cap)
	return y["feed_slots"]

func has_feed_slot_items(key: String) -> bool:
	if not yards.has(key):
		return false
	for s in yards[key].get("feed_slots", []):
		if s != null and int(s.get("count", 0)) > 0:
			return true
	return false

func feed_slot_used(key: String) -> int:
	if not yards.has(key):
		return 0
	var used := 0
	for s in yards[key].get("feed_slots", []):
		if s != null and int(s.get("count", 0)) > 0:
			used += 1
	return used

func open_feed_trough(key: String) -> bool:
	if not yards.has(key):
		return false
	var slots := ensure_feed_slots(key)
	if slots.is_empty():
		return false
	EventBus.open_chest_requested.emit({
		"inventory": slots,
		"feed_trough": true,
		"yard_key": key,
		"yard_id": String(yards[key].get("id", "trough"))
	})
	return true

func close_to(key: String, distance := 4.0) -> bool:
	if w == null or w.player == null or w.in_interior or w.on_expedition:
		return false
	var r := yard_rect_px(key)
	var ppos: Vector2 = w.player.global_position
	var nearest := ppos.clamp(r.position, r.end)
	return ppos.distance_to(nearest) <= distance * 32.0

func is_near_animal(a: Dictionary, distance := 6.0) -> bool:
	if w == null or w.player == null or w.in_interior or w.on_expedition:
		return false
	if close_to(a.home, distance) or a.mode == "follow" or a.uid == riding:
		return true
	var ppos: Vector2 = w.player.global_position
	var max_px := distance * 32.0
	if a.mode == "stay" and a.has("stay") and a.stay.size() >= 2:
		if ppos.distance_to(Vector2(float(a.stay[0]), float(a.stay[1]))) <= max_px:
			return true
	var v = views.get(a.uid, null)
	if v != null and is_instance_valid(v) and ppos.distance_to(v.global_position) <= max_px:
		return true
	return false

func build(id: String, t: Vector2i) -> void:
	var rec := {"id":id,"feed":0.0,"pasture":true,"goods":[],"bait":false,"bait_item":"","caught":false,"auto":true,"rot":0,"built":TimeManager.day}
	var cap := FEED_SLOTS_TROUGH if id == "trough" else (FEED_SLOTS_ENCLOSURE if id in ENCLOSURE_IDS else 0)
	if cap > 0:
		var arr := []
		arr.resize(cap)
		rec["feed_slots"] = arr
	yards[key_at(t)] = rec

func trap_has_bunny(key: String) -> bool:
	if not yards.has(key):
		return false
	var y: Dictionary = yards[key]
	if bool(y.get("caught", false)):
		return true
	for s in y.get("goods", []):
		if String(s.get("id", "")) == "live_bunny" and int(s.get("count", 0)) > 0:
			return true
	return false

func bait_trap(key: String, preferred_id: String = "") -> bool:
	if not yards.has(key):
		return false
	var y: Dictionary = yards[key]
	if y.id != "trap":
		return false
	if trap_has_bunny(key):
		return say("笼里已经有捕获的野兔了，先收取吧！")
	if bool(y.get("bait", false)):
		return say("捕兔笼里已经放好诱饵了，请远离等待野兔靠近。")
	var t: Vector2i = tile(key)
	if not w.has_nearby_prop(t.x, t.y, "rabbit_burrow", 3.5):
		return say("捕兔笼必须在野兔洞附近（3.5 格内）才能诱捕野兔。")
	var used := ""
	if preferred_id != "" and preferred_id in TRAP_BAITS and GameManager.count_item(preferred_id) > 0:
		used = preferred_id
	else:
		for candidate: String in TRAP_BAITS:
			if GameManager.count_item(candidate) > 0:
				used = candidate
				break
	if used == "":
		return say("需要胡萝卜、白萝卜、生萝卜或生菜作为诱饵。")
	if not GameManager.remove_item(used, 1):
		return false
	y["bait"] = true
	y["bait_item"] = used
	y["caught"] = false
	_trap_spawn_cd[key] = randf_range(9.0, 15.0)
	w.views.refresh_at(t.x, t.y, "structure")
	SfxManager.play("pickup")
	say("已放上【%s】，请离开陷阱 6 格以上静候野兔慢慢靠近…" % ItemDB.get_item_name(used))
	return true

func can_remove(key: String) -> bool:
	if not yards.has(key):
		return true
	var y: Dictionary = yards[key]
	if occupancy(key)>0 or not y.goods.is_empty() or y.feed>=1.0 or y.bait or bool(y.get("caught", false)) or y.rot>0 or has_feed_slot_items(key):
		return say("还有动物、待收物资或饲料槽物品，请清空后再拆除。")
	yards.erase(key)
	_trap_spawn_cd.erase(key)
	return true

func nearby_all(key: String, id: String) -> Array[String]:
	var matches: Array[String] = []
	var origin := yard_rect_tiles(key)
	for other in yards:
		if other == key:
			continue
		if yards[other].id == id and _rect_tile_distance(origin, yard_rect_tiles(other)) < 10.01:
			matches.append(other)
	matches.sort_custom(func(a: String, b: String): return _rect_tile_distance(origin, yard_rect_tiles(a)) < _rect_tile_distance(origin, yard_rect_tiles(b)))
	return matches

func nearby(key: String, id: String) -> String:
	var all := nearby_all(key, id)
	return "" if all.is_empty() else all[0]

func effective_id(a: Dictionary) -> String:
	var c: Dictionary = ItemDB.animals[a.id]
	return c.tame_to if c.tame_to!="" else a.id

func find_other_home(uid: String) -> String:
	if not herd.has(uid):
		return ""
	var a: Dictionary = herd[uid]
	var target := effective_id(a)
	for k in yards:
		if k!=a.home and space(k, target):
			return k
	return ""

func relocate(uid: String, target_key: String = "") -> bool:
	if not herd.has(uid):
		return false
	var a: Dictionary = herd[uid]
	var dest := target_key if target_key!="" else find_other_home(uid)
	if dest=="" or dest==a.home or not space(dest, effective_id(a)):
		return say("没有可用的空闲同类住处。")
	a.home = dest
	remove_view(uid)
	say("已将"+ItemDB.animals[a.id].name+"迁至 "+dest+"。")
	return true

func dismiss(uid: String) -> bool:
	if not herd.has(uid):
		return false
	var a: Dictionary = herd[uid]
	for s in a.get("bag", []):
		if s!=null:
			return say("请先清空坐骑驮包再放生。")
	if uid==riding:
		stop_ride()
	var refunded := false
	if a.get("saddle", false):
		store_good(a.home, a.id+"_saddle")
		refunded = true
	if String(a.get("gear", ""))!="":
		store_good(a.home, a.gear)
		refunded = true
	var label: String = ItemDB.animals[a.id].name
	herd.erase(uid)
	remove_view(uid)
	if bound==uid:
		bound = ""
		for other in herd.values():
			if ItemDB.animals[other.id].category=="mount" and other.state=="DOMESTICATED":
				bound = other.uid
				break
	say("已放生"+label+("，鞍具配件已存回原住处。" if refunded else "。"))
	return true

func occupancy(key: String) -> int:
	var count := 0
	for a in herd.values():
		if a.home==key:
			count += 1
	return count

func space(key: String, id: String) -> bool:
	if not yards.has(key):
		return false
	var home: String = ItemDB.animals[id].home
	return yards[key].id==home and occupancy(key)<int(CAP.get(home,0)) and (id!="duck" or _enclosure_near_water(key))

func vacancy(id: String) -> String:
	for k in yards:
		if space(k,id):
			return k
	return ""

func admit(key: String, id: String, days := 0, young := false, egg := false) -> Dictionary:
	if not space(key,id):
		return {}
	serial += 1
	var uid := "a%d"%serial
	var c: Dictionary = ItemDB.animals[id]
	var a := {"uid":uid,"id":id,"home":key,"age":0 if young else 3,"days":days,"progress":0,
		"state":"TAMING" if days>0 else "DOMESTICATED","egg":egg,"fed":false,"treat":"","clock":0,"bond":0,
		"hp":c.hp,"injury":0,"mode":"home","last_feed":-1,"saddle":false,"gear":"","bag":[],
		"energy":100.0,"born":TimeManager.day,"stay":[0,0],"origin":id}
	a.bag.resize(16 if id=="ox" else (4 if id=="horse" else 0))
	herd[uid] = a
	w.voyage.remember("pet")
	if c.category=="mount" and bound.is_empty():
		bound = uid
	return a

func buy(id: String) -> bool:
	var c: Dictionary = ItemDB.animals[id]
	var k := vacancy(id)
	if k.is_empty():
		return say("请先建有空位的"+ItemDB.get_item_name(c.home)+("，养鸭须紧邻水边。" if id=="duck" else "。"))
	if c.price<=0 or GameManager.gold<c.price:
		return say("金币不足。")
	admit(k,id)
	GameManager.add_gold(-c.price)
	say(c.name+"已送到"+ItemDB.get_item_name(c.home))
	return true

func hatch(key: String, item: String) -> bool:
	var id: String = EGGS[item]
	if not space(key,id):
		return say("没有对应空位。家鸭需要临水禽舍。")
	if not GameManager.remove_item(item,1):
		return say("缺少"+ItemDB.get_item_name(item))
	var egg := item.ends_with("_egg")
	var days: int = {"silkie":2,"duck":2,"owl":3,"falcon":4,"pig":3,"bunny":1}[id]
	admit(key,id,days,id=="falcon",egg)
	return true

func deposit(key: String, qty: int) -> bool:
	var y: Dictionary = yards[key]
	if qty<0:
		var n := floori(y.feed)
		if n<=0:
			if y.feed>0.0:
				say("仅剩 %.1f 份散草留在槽内，不阻碍拆舍。"%y.feed)
			return false
		y.feed -= n-GameManager.add_item("fiber",n)
		if y.feed>0.0 and y.feed<1.0:
			say("已取回整份干草，余下 %.1f 份散草保留在槽内。"%y.feed)
		return true
	var count := mini(qty,GameManager.count_item("fiber"))
	if count<=0 or not GameManager.remove_item("fiber",count):
		return say("割草或收割黄金麦穗可以得到干草。")
	y.feed += count
	return true

func feed(a: Dictionary, id: String) -> bool:
	var c: Dictionary = ItemDB.animals[a.id]
	if a.injury>0:
		return say("动物正在休养，请使用止血绷带治疗或等待自然恢复。")
	if a.egg or a.treat!="" or not id in c.preferred:
		return say("请选未喂过的动物和它喜欢的食物。")
	if not GameManager.remove_item(id,1):
		return say("缺少"+ItemDB.get_item_name(id))
	a.treat = id
	if c.category=="helper" and a.state=="DOMESTICATED":
		_build_bond(a,2)
	a.energy = minf(100.0,a.energy+40.0)
	if is_instance_valid(views.get(a.uid)):
		views[a.uid].enjoy_food()
	return true

func recover(a: Dictionary) -> void:
	a.hp = ItemDB.animals[a.id].hp
	a.injury = 0
	a.energy = 100.0

func store_good(key: String, id: String, qty := 1, quality := 0, age := 0.0) -> void:
	var goods: Array = yards[key].goods
	var band := GameManager.fresh_band(age)
	for s in goods:
		if s.id==id and int(s.get("quality",0))==quality and GameManager.fresh_band(float(s.get("age",0.0)))==band:
			GameManager.merge_stack_age(s, qty, age)
			s.count += qty
			return
	var entry := {"id":id,"count":qty,"quality":quality}
	if age>0.001:
		entry["age"] = snappedf(age, 0.01)
	goods.append(entry)

func collect(key: String) -> void:
	var goods: Array = yards[key].goods
	for s in goods.duplicate():
		var meta := {"quality":int(s.get("quality",0))}
		if float(s.get("age",0.0))>0.001:
			meta["age"] = float(s.age)
		s.count = GameManager.add_item(s.id,int(s.count),meta)
		if s.count<=0:
			goods.erase(s)
	if yards[key].id == "trap" and not goods.any(func(s): return String(s.get("id", "")) == "live_bunny" and int(s.get("count", 0)) > 0):
		yards[key]["caught"] = false
		var tt := tile(key)
		w.views.refresh_at(tt.x, tt.y, "structure")
	if not goods.is_empty():
		say("背包已满，剩余物品已保留。")

func release(uid: String, choice: String) -> void:
	if not herd.has(uid):
		return
	var a: Dictionary = herd[uid]
	var c: Dictionary = ItemDB.animals[a.id]
	if c.category!="stock" or a.age<3 or a.state!="DOMESTICATED":
		return
	if choice=="coin":
		GameManager.add_gold(roundi(maxi(100,c.price)*0.6))
	else:
		for entry in c.drops:
			store_good(a.home,entry.get_slice(":",0),int(entry.get_slice(":",1)))
	herd.erase(uid)
	remove_view(uid)

func _consume_from_slots(slots: Array, accepted: Array) -> String:
	var best_idx := -1
	var best_score := 99999999
	for i in range(slots.size()):
		var s = slots[i]
		if s == null or int(s.get("count", 0)) <= 0:
			continue
		var sid := String(s.get("id", ""))
		if sid not in accepted:
			continue
		# 优先吃低星级、保鲜期更久的食物，保护高星级食材
		var score := int(s.get("quality", 0)) * 1000 - int(float(s.get("age", 0.0)) * 10.0)
		if score < best_score:
			best_score = score
			best_idx = i
	if best_idx < 0:
		return ""
	var chosen: Dictionary = slots[best_idx]
	var eaten := String(chosen["id"])
	chosen["count"] = int(chosen["count"]) - 1
	if int(chosen["count"]) <= 0:
		slots[best_idx] = null
	return eaten

func _trough_sources_for(home_key: String) -> Array[String]:
	var keys: Array[String] = []
	if yards.has(home_key) and String(yards[home_key].get("id", "")) in ENCLOSURE_IDS:
		keys.append(home_key)
	for tk in nearby_all(home_key, "trough"):
		keys.append(tk)
	return keys

func _auto_feed_preferred(a: Dictionary, c: Dictionary) -> String:
	var accepted: Array = []
	for fid in ItemDB.animals[a.id].preferred:
		if fid not in accepted:
			accepted.append(fid)
	for fid in c.preferred:
		if fid not in accepted:
			accepted.append(fid)
	if accepted.is_empty():
		return ""
	for src_key in _trough_sources_for(a.home):
		var slots: Array = yards[src_key].get("feed_slots", [])
		if slots.is_empty():
			continue
		var eaten := _consume_from_slots(slots, accepted)
		if eaten != "":
			a.treat = eaten
			a.energy = minf(100.0, float(a.get("energy", 100.0)) + 40.0)
			if w != null:
				var st := tile(src_key)
				w.views.refresh_at(st.x, st.y, "structure")
			return eaten
	return ""

func yard_needs_feed(key: String) -> bool:
	if not yards.has(key):
		return false
	var y: Dictionary = yards[key]
	var yid := String(y.get("id", ""))
	if yid not in ["coop", "barn", "pigpen", "hutch"]:
		return false
	var has_stock := false
	for a in herd.values():
		if a.home == key and ItemDB.animals[a.id].category == "stock":
			has_stock = true
			break
	if not has_stock:
		return false
	var free_graze: bool = bool(y.pasture) and TimeManager.weather == "sunny" and TimeManager.get_season() != "winter"
	if free_graze:
		return false
	if float(y.get("feed", 0.0)) >= 0.5:
		return false
	for src_key in _trough_sources_for(key):
		for s in yards[src_key].get("feed_slots", []):
			if s != null and int(s.get("count", 0)) > 0:
				return false
	for feeder in nearby_all(key, "trough"):
		for sk in nearby_all(feeder, "silo"):
			if float(yards[sk].get("feed", 0.0)) >= 0.5:
				return false
	return true

func eat(a: Dictionary, c: Dictionary, graze: bool) -> bool:
	if a.egg:
		return true
	if a.state=="TAMING":
		return a.treat!=""
	if a.treat!="":
		return true
	if c.category!="stock":
		return a.age>=3
	if graze:
		return true
	var y: Dictionary = yards[a.home]
	var silos: Array[String] = []
	for feeder in nearby_all(a.home,"trough"):
		for s in nearby_all(feeder,"silo"):
			if not silos.has(s):
				silos.append(s)
	var available: float = y.feed
	for s in silos:
		available += yards[s].feed
	var trough_sources := _trough_sources_for(a.home)
	for tk in trough_sources:
		for sl in yards[tk].get("feed_slots", []):
			if sl != null and String(sl.get("id", "")) == "fiber":
				available += float(int(sl.get("count", 0)))
	if available<c.feed:
		return false
	var need: float = c.feed
	var local := minf(y.feed,need)
	y.feed -= local
	need -= local
	for s in silos:
		if need<=0.0001:
			break
		var take := minf(yards[s].feed,need)
		yards[s].feed -= take
		need -= take
	# 也可直接食用舍内饲料槽或周围 10 格饲料槽里的干草（fiber）
	for tk in trough_sources:
		if need <= 0.0001:
			break
		var slots: Array = yards[tk].get("feed_slots", [])
		while need > 0.0001 and _consume_from_slots(slots, ["fiber"]) != "":
			if need >= 1.0:
				need -= 1.0
			else:
				y.feed += 1.0 - need
				need = 0.0
	return true

func daily(day: int) -> void:
	rice.clear()
	while last_day<day:
		var season := TimeManager.season_on(last_day)
		var grazing := last_weather=="sunny" and season!="winter"
		last_day += 1
		age_containers()
		for key in yards:
			var yard: Dictionary = yards[key]
			if yard.rot>0:
				var rot_out := nearby(key,"collector")
				store_good(key if rot_out=="" else rot_out,"spoiled",yard.rot)
				yard.rot = 0
			if yard.id=="hive" and season!="winter" and (last_day-int(yard.built))%2==0:
				var honey_out := nearby(key,"collector")
				store_good(key if honey_out=="" else honey_out,"honey")
		for uid in herd.keys():
			var a: Dictionary = herd[uid]
			var c: Dictionary = ItemDB.animals[a.id]
			if c.tame_to!="":
				c = ItemDB.animals[c.tame_to]
			var y: Dictionary = yards[a.home]
			if a.injury>0:
				a.injury -= 1
				if a.injury<=0:
					recover(a)
				continue
			var pasture: bool = grazing and y.pasture
			if not a.egg and a.treat == "":
				_auto_feed_preferred(a, c)
			a.fed = eat(a,c,pasture)
			if not a.fed:
				continue
			var favorite: bool = a.treat!=""
			a.treat = ""
			if a.state=="TAMING":
				a.progress += 1
				if a.progress>=a.days:
					a.state = "DOMESTICATED"
					a.egg = false
					a.id = c.animal_id
					recover(a)
					say(c.name+"已完成驯化或孵化！")
				continue
			if a.age<3:
				a.age += 1
				continue
			var output := nearby(a.home,"collector")
			if output=="":
				output = a.home
			if c.manure!="":
				store_good(output,c.manure,2 if a.id=="cow" else 1)
			if c.category=="helper" and a.mode=="home":
				if a.id=="badger":
					clean_edges(a.home)
				if randf()<0.32:
					store_good(output,{"dog":"bone","cat":"feather","badger":"copper_ore","owl":"worm"}[a.id])
			if c.category!="stock":
				continue
			a.clock += 1
			if a.id=="duck" and pasture:
				rice.append(tile(a.home))
			for product in c.produce:
				if int(a.clock)%int(product.get_slice(":",1))!=0 or (a.id=="pig" and not pasture):
					continue
				var id: String = product.get_slice(":",0)
				var q := 0
				if ItemDB.get_item(id).get("animal_product",false):
					q = SoilRules.grade(80 if favorite else 50,randi_range(0,99))
				store_good(output,id,randi_range(1,2) if id in ["wool","truffle"] else 1,q)
			var chance := 0.25 if a.id=="bunny" else (0.10 if a.id=="pig" else 0.05)
			if y.auto and randf()<chance and space(a.home,a.id):
				var newborn := admit(a.home,a.id,0,true)
				if not newborn.is_empty():
					newborn.parent = a.uid
	last_weather = TimeManager.weather

func paddy_bonus(t: Vector2i) -> bool:
	for origin in rice:
		if origin.distance_to(t)<=5:
			return true
	return false

func clean_edges(key: String) -> void:
	var origin := tile(key)
	for dx in range(-4,5):
		for dy in range(-4,5):
			var t := origin+Vector2i(dx,dy)
			var prop: Dictionary = w.get_prop_at(t.x,t.y)
			if prop.get("type","") in ["grass_tuft","pebble_pile"]:
				var sp = w._split_tile(t.x,t.y)
				var chunk = w._ensure_chunk(sp[0],sp[1])
				w.chunk_stream.erase_prop(chunk, "%d,%d"%[sp[2],sp[3]])
				chunk.dirty = true
				w._remove_view(t,"prop")
				store_good(key,"worm")
				return

func age_food(slots: Array, amount: float) -> void:
	for i in slots.size():
		var s = slots[i]
		if s==null:
			continue
		var d := ItemDB.get_item(s.id)
		if d.get("category")!="food" or s.id in ["honey","jerky","kimchi"] or s.id.begins_with("pickl"):
			continue
		s["age"] = float(s.get("age",0))+amount
		if s.age>=12:
			slots[i] = {"id":"spoiled","count":s.count}

func cat_preservation_rate(at: Vector2i) -> float:
	for a in herd.values():
		if a.id=="cat" and a.state=="DOMESTICATED" and tile(a.home).distance_to(at)<=8+bond_tier(a):
			return 0.75
	return 1.0

func age_goods(goods: Array, amount: float) -> void:
	age_food(goods, amount)
	var merged: Array = []
	for s in goods:
		if s==null:
			continue
		var placed := false
		for m in merged:
			if m.id==s.id and int(m.get("quality",0))==int(s.get("quality",0)) and GameManager.fresh_band(float(m.get("age",0.0)))==GameManager.fresh_band(float(s.get("age",0.0))):
				GameManager.merge_stack_age(m, int(s.count), float(s.get("age",0.0)))
				m.count += int(s.count)
				placed = true
				break
		if not placed:
			merged.append(s)
	goods.clear()
	goods.append_array(merged)

func age_containers() -> void:
	for a in herd.values():
		if a.id=="ox" or a.id=="horse":
			age_food(a.bag,0.5 if a.gear=="icebag" else 1.0)
	for key in yards:
		var y: Dictionary = yards[key]
		if not y.goods.is_empty():
			age_goods(y.goods, cat_preservation_rate(tile(key)))
		if y.has("feed_slots") and y.feed_slots is Array:
			age_food(y.feed_slots, cat_preservation_rate(tile(key)))
	for ck in w.chunks:
		var chunk: Dictionary = w.chunks[ck]
		for sk in chunk.structures:
			var box: Dictionary = chunk.structures[sk]
			if box.id!="chest":
				continue
			var at := tile(ck)*16+tile(sk)
			age_food(box.get("inventory",[]),cat_preservation_rate(at))
			chunk.dirty = true
	for sk in w.interior_data.get("structures",{}):
		var box: Dictionary = w.interior_data.structures[sk]
		if box.id=="chest":
			age_food(box.get("inventory",[]),0.5)

func command(a: Dictionary, mode: String) -> void:
	if a.state!="DOMESTICATED" or a.injury>0 or a.id=="cat" or (w.in_interior or w.on_expedition):
		say("请在室外指挥健康的随行伙伴。狸花猫只留家。")
		return
	if mode=="follow":
		for other in herd.values():
			if other.mode=="follow":
				other.mode = "home"
				remove_view(other.uid)
	a.mode = mode
	remove_view(a.uid)
	a.stay = [w.player.global_position.x,w.player.global_position.y]

func bond_tier(a: Dictionary) -> int:
	var points:=int(a.get("bond",0))
	return 2 if points>=14 else (1 if points>=6 else 0)

func _build_bond(a:Dictionary,amount:int) -> void:
	var before:=bond_tier(a)
	a.bond=mini(14,int(a.get("bond",0))+amount)
	if bond_tier(a)>before:
		say("%s 和你%s了！%s"%[ItemDB.animals[a.id].name,["","熟悉","亲密"][bond_tier(a)],bond_effect(a)])

func bond_effect(a:Dictionary) -> String:
	var tier:=bond_tier(a)
	match a.id:
		"badger": return "寻矿范围 %d 格"%(10+tier)
		"cat": return "保鲜范围 %d 格"%(8+tier)
		_: return "叼取范围 %d 像素"%(192+26*tier)

func pet(a: Dictionary) -> void:
	if a.get("id","")!="cat" or a.get("state","")!="DOMESTICATED" or a.injury>0:
		return
	if last_pet==TimeManager.day or not close_to(a.home,6):
		say("每天靠近狸花猫可抚摸一次。")
		return
	last_pet = TimeManager.day
	_build_bond(a,1)
	if is_instance_valid(views.get(a.uid)):
		views[a.uid].enjoy_food()
	GameManager.apply_food_buff("cat_rest",TimeManager.DAY_DURATION*0.5)
	say("呼噜呼噜！半天内饱食消耗减少 15%。")

func follower(id: String) -> bool:
	for a in herd.values():
		if a.id==id and a.mode=="follow" and a.injury<=0:
			return true
	return false

func is_mount_gear_item(item_id: String) -> String:
	for mid in ACCESSORIES:
		if item_id == mid + "_saddle" or item_id in ACCESSORIES[mid]:
			return mid
	return ""

func equip(a: Dictionary, gear: String) -> bool:
	var valid: bool = (gear == a.id + "_saddle") or (gear in ACCESSORIES.get(a.id, []))
	if not valid:
		return say("该配件不适用于" + ItemDB.animals[a.id].name + "。")
	if (gear == a.id + "_saddle" and bool(a.get("saddle", false))) or String(a.get("gear", "")) == gear:
		return say("已经装配了" + ItemDB.get_item_name(gear) + "。")
	if not GameManager.remove_item(gear, 1):
		return say("按 Tab 制作" + ItemDB.get_item_name(gear))
	if gear == a.id + "_saddle":
		a["saddle"] = true
	else:
		var old_gear := String(a.get("gear", ""))
		if old_gear != "":
			if GameManager.add_item(old_gear, 1) > 0:
				store_good(a.home, old_gear)
		a["gear"] = gear
	SfxManager.play("equip")
	var v = views.get(a.uid, null)
	if v != null and is_instance_valid(v):
		v.queue_redraw()
	say("已为%s装配%s！" % [ItemDB.animals[a.id].name, ItemDB.get_item_name(gear)])
	return true

func try_equip_held_gear(item_id: String) -> bool:
	var mount_id := is_mount_gear_item(item_id)
	if mount_id == "":
		return false
	var candidate: Dictionary = {}
	var any_owned: Dictionary = {}
	for a in herd.values():
		if a.id != mount_id or a.state != "DOMESTICATED":
			continue
		any_owned = a
		var fitted: bool = bool(a.get("saddle", false)) if item_id == mount_id + "_saddle" else String(a.get("gear", "")) == item_id
		if fitted:
			continue
		if a.uid == riding:
			candidate = a
			break
		if is_near_animal(a, 6.0):
			candidate = a
			break
	if not candidate.is_empty():
		return equip(candidate, item_id)
	if not any_owned.is_empty():
		var already: bool = bool(any_owned.get("saddle", false)) if item_id == mount_id + "_saddle" else String(any_owned.get("gear", "")) == item_id
		if already:
			say("%s已经装配了%s。" % [ItemDB.animals[mount_id].name, ItemDB.get_item_name(item_id)])
		else:
			say("靠近%s或兽厩再按 E / V 装配%s。" % [ItemDB.animals[mount_id].name, ItemDB.get_item_name(item_id)])
		return true
	say("还没有已驯养的%s，无法装配%s。" % [ItemDB.animals[mount_id].name, ItemDB.get_item_name(item_id)])
	return true

func cancel_summon() -> void:
	summoning_uid = ""
	_summon_timer = 0.0

func available_mounts() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for a in herd.values():
		if ItemDB.animals[a.id].category == "mount":
			list.append(a)
	list.sort_custom(func(x: Dictionary, y: Dictionary):
		var rx := 0 if x.uid == riding else (1 if x.uid == bound else 2)
		var ry := 0 if y.uid == riding else (1 if y.uid == bound else 2)
		if rx != ry:
			return rx < ry
		return int(x.uid.substr(1)) < int(y.uid.substr(1))
	)
	return list

func _spawn_mount_view_at(a: Dictionary, at_pos: Vector2):
	var view = preload("res://scenes/entities/domestic.gd").new()
	views[a.uid] = view
	w.ysort_root.add_child(view)
	view.setup(self, a, w.safe_standing_position(at_pos))
	view.target = at_pos
	return view

func _can_ride_mount(a: Dictionary, show_toast: bool = true) -> bool:
	if a.state != "DOMESTICATED" or a.age < 3 or a.injury > 0 or not a.saddle:
		if show_toast:
			say("需要已成年、健康并装好鞍具的坐骑。")
		return false
	if a.id == "falcon" and a.energy < 15:
		if show_toast:
			say("巨隼需要休息或喂肉。")
		return false
	return true

func mount(uid: String) -> bool:
	cancel_summon()
	if riding != "":
		if riding == uid:
			if flying and not w.is_circle_walkable(w.player.global_position, 8.5):
				return say("下方有障碍，飞到空地再按 R 降落。")
			stop_ride()
			return true
		if flying and not w.is_circle_walkable(w.player.global_position, 8.5):
			return say("下方有障碍，飞到空地再切换坐骑。")
		stop_ride()
	if (w.in_interior or w.on_expedition) or not herd.has(uid):
		return say("请在室外按 V 或长按 R 选择坐骑。")
	var a: Dictionary = herd[uid]
	if not _can_ride_mount(a):
		return false
	bound = uid
	riding = uid
	flying = a.id == "falcon"
	remove_view(uid)
	return true

func summon_mount(uid: String) -> bool:
	if (w.in_interior or w.on_expedition) or not herd.has(uid):
		return say("请在室外按 V 或长按 R 选择坐骑。")
	if riding != "":
		if riding == uid:
			if flying and not w.is_circle_walkable(w.player.global_position, 8.5):
				return say("下方有障碍，飞到空地再按 R 降落。")
			stop_ride()
			return true
		if flying and not w.is_circle_walkable(w.player.global_position, 8.5):
			return say("下方有障碍，飞到空地再切换坐骑。")
		stop_ride()
	var a: Dictionary = herd[uid]
	if not _can_ride_mount(a):
		return false
	bound = uid
	summoning_uid = uid
	_summon_timer = 1.65
	if w.player != null:
		w.player.motion.play("whistle", w.player.facing, 0.48)
		SfxManager.play("whistle", 0.02, 4.0)
		EventBus.floating_text_requested.emit(w.player.global_position + Vector2(0, -30), "哔—♪ 召唤%s" % ItemDB.animals[a.id].name, Color("#ffe082"))
		var ppos: Vector2 = w.player.global_position
		var view
		if views.has(uid) and is_instance_valid(views[uid]):
			view = views[uid]
			if view.global_position.distance_to(ppos) > 220.0:
				var approach_dir: Vector2 = (view.global_position - ppos).normalized()
				view.global_position = ppos + approach_dir * 180.0
		else:
			var from_dir: Vector2 = (-w.player.facing).rotated(randf_range(-0.6, 0.6))
			if from_dir.length_squared() < 0.01:
				from_dir = Vector2.LEFT
			var spawn_p: Vector2 = ppos + from_dir.normalized() * 145.0
			view = _spawn_mount_view_at(a, spawn_p)
			if a.id != "falcon":
				view.global_position = spawn_p
		if view.global_position.distance_to(ppos) <= 44.0:
			# 已经就在身边，急促呼哨后立刻上骑
			_summon_timer = 0.28
	return true

func stop_ride() -> void:
	cancel_summon()
	_end_bash()
	var old_uid := riding
	riding = ""
	flying = false
	height = 0
	if w != null and w.player != null:
		w.player.set_flight_height(0.0)
		w.player.z_index = 0
		if old_uid != "" and herd.has(old_uid) and not (w.in_interior or w.on_expedition):
			var a: Dictionary = herd[old_uid]
			var drop_pos: Vector2 = w.safe_standing_position(w.player.global_position)
			a.mode = "stay"
			a.stay = [drop_pos.x, drop_pos.y]
			remove_view(old_uid)
			_spawn_mount_view_at(a, drop_pos)

func mount_speed() -> float:
	if riding=="":
		return 1.0
	var a: Dictionary = herd[riding]
	return ItemDB.animals[a.id].speed+(0.15 if a.gear=="shoes" else 0.0)

func ride_id() -> String:
	return "" if riding=="" else herd[riding].id

func _end_bash() -> void:
	_bash_clock = -1.0
	_bash_enemy = null
	horn_pose = 0.0
	_bash_check = 0.0

func _tick_bash(dt: float) -> void:
	var motion: Vector2 = w.player.movement.move_velocity
	if not w.player.is_sprinting or motion.length() < 55.0:
		_end_bash()
		return
	var at: Vector2 = w.player.global_position
	var forward := motion.normalized()
	if _bash_clock < 0.0:
		_bash_check -= dt
		if bash_delay > 0.0 or _bash_check > 0:
			return
		_bash_check = 0.06
		var best := 85.0
		for mob in w.creatures_near(at, best):
			if not mob.has_method("hostile_now") or not mob.is_visible_in_tree() or mob.is_queued_for_deletion():
				continue
			if not mob.hostile_now() and mob.creature_id != "oak_boar":
				continue
			if mob.creature_id == "crab" and not mob.reveal:
				continue
			var off: Vector2 = mob.global_position - at
			if off.dot(forward) > 12 and absf(off.cross(forward)) < 24.0 and off.length() < best:
				best = off.length()
				_bash_enemy = mob
		if _bash_enemy == null:
			return
		_bash_dir = forward
		_bash_clock = 0.0
		SfxManager.play("wild_dash", 0.1, -4)
	if forward.dot(_bash_dir) < 0.6:
		_end_bash()
		return
	_bash_clock += dt
	horn_pose = smoothstep(0, 0.11, _bash_clock) - smoothstep(0.15, 0.25, _bash_clock) * 1.6 + smoothstep(0.26, 0.42, _bash_clock) * 0.6
	if _bash_clock >= 0.13 and _bash_clock <= 0.25 and is_instance_valid(_bash_enemy) and not _bash_enemy.is_queued_for_deletion() and _bash_enemy.visible:
		var offset: Vector2 = _bash_enemy.global_position - at
		if offset.dot(_bash_dir) >= 0.0 and offset.dot(_bash_dir) <= 51.0 and absf(offset.cross(_bash_dir)) <= 22.0 and Attack.clear_path(w, at, at + offset):
			_bash_enemy.take_damage(int(ItemDB.animals.ox.power), _bash_dir, "ox")
			w.spawn_hit_particles(at + offset + Vector2.UP * 9, Color("#ffe49a"), 12)
			SfxManager.play("wild_impact")
			_bash_enemy = null
	if _bash_clock >= 0.42:
		_end_bash()
		bash_delay = 0.58

func draw_bash(canvas: CanvasItem) -> void:
	if _bash_clock < 0:
		return
	var t := clampf((_bash_clock - 0.09) / 0.25, 0, 1)
	var p := _bash_dir * 29.0 + Vector2.UP * 12.0
	if _bash_clock < 0.12:
		canvas.draw_arc(p, 6.0 + horn_pose * 7.0, 0, TAU, 14, Color("#ffdf8599"), 1.5)
	elif t < 1.0:
		for i in 3:
			var angle := _bash_dir.angle()
			canvas.draw_arc(p, 10 + i * 4 + t * 8, angle - 0.88, angle + 0.88, 15, Color(1.0,0.87,0.52,1.0-t), 2.5 - i * 0.6)

func injure(a: Dictionary, damage: int) -> void:
	if a.injury>0 or a.id in ["cat","owl"]:
		return
	a.hp = maxi(0,int(a.hp)-damage)
	if a.hp<=0:
		a.mode = "home"
		a.injury = 3 if ItemDB.animals[a.id].category=="mount" else 2
		if a.uid==riding:
			stop_ride()
			w.player.global_position = w.safe_standing_position(w.player.global_position)
		say(ItemDB.animals[a.id].name+"需要休养 %d 天，也可用绷带立即恢复。"%a.injury)

func closest_mob():
	var target = null
	var reach := 150.0 if GameManager.count_item("whistle")>0 else 110.0
	var best := reach
	var point: Vector2 = w.player.get_global_mouse_position()
	for m in w.creatures_near(w.player.global_position, reach):
		if not m.is_visible_in_tree() or m.is_queued_for_deletion() or not ItemDB.animals.has(m.creature_id):
			continue
		if m.creature_id not in ["dog","horse","badger","cat","bison","wild_goat","wild_rabbit","oak_boar","bee"] or (m.creature_id == "bee" and m.looted):
			continue
		var d: float = m.global_position.distance_to(w.player.global_position)
		if d>reach or (d>110 and m.creature_id not in ["dog","horse","badger","cat","bison"]):
			continue
		var rank: float = minf(100.0,m.global_position.distance_to(point))*0.7+d*0.3
		if rank<best:
			best = rank
			target = m
	return target

func roster_page() -> String:
	for a in herd.values():
		if ItemDB.animals[a.id].home in ["kennel","stable"]:
			return "team"
	return "guide" if herd.is_empty() else "stock"

func context_hint() -> String:
	if w==null or (w.in_interior or w.on_expedition):
		return ""
	if riding!="":
		if flying:
			return "巡风巨隼   耐力 %d%%    [R] 空地降落   [长按R] 换骑"%herd[riding].energy
		var rid := ride_id()
		if rid=="ox":
			var plow_tip := "[按住T] 翻耕3格   " if herd[riding].gear=="plow" else ""
			return "草原驮牛   "+plow_tip+"[Shift] 冲刺撞击   [R] 下骑(留原地)   [长按R] 换骑   [V] 驮包"
		if rid=="horse":
			return "疾风骏马   [Shift] 疾驰   [R] 下骑(留原地)   [长按R] 换骑   [V] 驮包"
	for k in _near_nests(2.5):
		if int(nests[k].day)<=TimeManager.day:
			return "[F] 拾取鸟巢：%s"%ItemDB.get_item_name(nests[k].id)
	var m = closest_mob()
	if m!=null:
		var id: String = m.creature_id
		var cfg: Dictionary = ItemDB.animals[id]
		if id=="bee" and not m.looted:
			return "[F] 采摘野蜜（会激怒周围蜂群）"
		if id=="wild_rabbit":
			return "[F] 捕兔提示（在野兔洞旁放笼并加萝卜）   [按住C] 潜行靠近"
		if id=="oak_boar" and m.cub and GameManager.count_item("lead")==0:
			return "[F] 抱走野猪幼崽（注意母猪反击）   [按住C] 潜行靠近"
		if id in ["oak_boar","wild_goat","bison","dog","horse","badger","cat"]:
			var rope_tip := "需套绳+" if id in ["oak_boar","wild_goat"] else "偏好："
			return "[F] 驯养%s（%s%s）   [按住C] 潜行靠近"%[cfg.name,rope_tip,KitchenRules.names(cfg.preferred)]
	return ""

func forage() -> void:
	if (w.in_interior or w.on_expedition) or flying:
		return
	var m = closest_mob()
	if m!=null:
		var id: String = m.creature_id
		var cfg: Dictionary = ItemDB.animals[id]
		var target: String = cfg.tame_to if cfg.tame_to!="" else id
		if id=="bee":
			if not m.looted:
				m.looted = true
				w.chunk_stream.population.harvest(m)
				give("honey")
				m.anger()
			return
		if id=="oak_boar" and m.cub and GameManager.count_item("lead")==0:
			m.cub = false
			w.chunk_stream.population.harvest(m)
			give("piglet")
			m.anger()
			return
		if id=="wild_rabbit":
			say("在野兔洞 3.5 格内放置活捕笼并放入萝卜，人离开 6 格以上等野兔慢慢靠近落网。")
			return
		if id in ["oak_boar","wild_goat","bison","dog","horse","badger","cat"]:
			var home := vacancy(target)
			if home=="":
				say("需要有空位的"+ItemDB.get_item_name(cfg.home))
				return
			var rope := id in ["oak_boar","wild_goat"]
			if rope and GameManager.count_item("lead")==0:
				say("需要套绳和合适的诱饵。")
				return
			var food := ""
			for candidate in cfg.preferred:
				if GameManager.count_item(candidate)>0:
					food = candidate
					break
			if food=="":
				say("请带上"+KitchenRules.names(cfg.preferred)+"中的一种。")
				return
			var a := admit(home,target,cfg.days)
			a.origin = id
			a.id = id
			a.treat = food
			GameManager.remove_item(food)
			if rope:
				GameManager.remove_item("lead")
			m.leave_population()
			say(cfg.name+"已送回农场，需要喂养 %d 天。"%cfg.days)
			return
	for k in _near_nests(2.5):
		if int(nests[k].day)<=TimeManager.day:
			give(nests[k].id)
			nests[k].day = TimeManager.day+5
			return
	say("靠近动物按 F 投喂或拾取巢蛋。按 V 查看驯养要求。")

func give(id: String) -> void:
	if GameManager.add_item(id)>0:
		w.spawn_dropped_item(w.player.global_position,id,1)
	say("获得"+ItemDB.get_item_name(id))

func _index_nest(key: String) -> void:
	var center := pos(key)
	_nest_positions[key] = center
	_nest_grid.put(key, center)

func _near_nests(tiles: float) -> Array:
	var result := []
	var at: Vector2 = w.player.global_position
	var radius := tiles * WorldGenerator.TILE_SIZE
	for key in _nest_grid.nearby(at, radius):
		if at.distance_squared_to(_nest_positions[key]) <= radius * radius:
			result.append(key)
	return result

func place_nest(zone: String, t: Vector2i) -> void:
	var key := key_at(t)
	if nests.has(key):
		return
	if w.get_tile_type(t.x,t.y)=="sand":
		var part: Array = w.split_tile(t.x,t.y)
		var chunk: Dictionary = w.chunk_stream.ensure_chunk(part[0],part[1])
		if chunk.get("shore_returns",{}).has("%d,%d"%[part[2],part[3]]):
			return
	var id := {"grassland":"wild_egg","deep_forest":"owl_egg"}.get(zone,"") as String
	if w._near_water(t.x,t.y) and zone!="rocky_mine":
		id = "water_egg"
	if id!="":
		nests[key] = {"id":id,"day":0}
		_index_nest(key)

func remove_view(uid: String) -> void:
	if views.has(uid):
		views[uid].queue_free()
		views.erase(uid)

func _process(delta: float) -> void:
	if not GameManager.in_game or w==null or w.player==null or GameManager.ui_modal_open or TimeManager.paused:
		return
	if (w.in_interior or w.on_expedition):
		cancel_summon()
		if riding!="":
			stop_ride()
		for uid in views.keys():
			remove_view(uid)
		return
	if summoning_uid != "":
		if not herd.has(summoning_uid) or not _can_ride_mount(herd[summoning_uid], false):
			cancel_summon()
		else:
			_summon_timer -= delta
			var sv = views.get(summoning_uid, null)
			var arrived: bool = sv != null and is_instance_valid(sv) and sv.global_position.distance_to(w.player.global_position) <= 34.0
			if _summon_timer <= 0.0 or (arrived and w.player.motion.action != "whistle"):
				var suid := summoning_uid
				cancel_summon()
				if mount(suid):
					w.spawn_hit_particles(w.player.global_position, Color("#ffe082"), 6)
					SfxManager.play("equip", 0.06)
	if poison>0:
		var n := ceili(poison)
		poison = maxf(0,poison-delta)
		if n>ceili(poison):
			w.player.take_damage(1,Vector2.ZERO,true)
	web = maxf(0,web-delta)
	if flying:
		height = move_toward(height,48,delta*95)
		w.player.set_flight_height(height)
		w.player.z_index = 15
		var a: Dictionary = herd[riding]
		a.energy = maxf(0,a.energy-delta*(1.6 if a.gear=="harness" else 2.0))
		if a.energy<=0:
			stop_ride()
			w.player.global_position = w.safe_standing_position(w.player.global_position)
			say("巨隼体力耗尽，已在附近空地降落。")
	bash_delay = maxf(0,bash_delay-delta)
	if ride_id() == "ox":
		_tick_bash(delta)
	plow_delay = maxf(0,plow_delay-delta)
	timer -= delta
	if timer>0:
		return
	timer = 0.25
	_tick_traps(0.25)
	for a in herd.values():
		if a.id=="falcon" and a.uid!=riding:
			a.energy = minf(100,a.energy+1)
		var home := pos(a.home)
		if a.mode=="follow":
			home = w.player.global_position
		if a.mode=="stay":
			home = Vector2(a.stay[0],a.stay[1])
		var view_far: bool = (not views.has(a.uid)) or (is_instance_valid(views[a.uid]) and views[a.uid].global_position.distance_to(w.player.global_position) > 700.0)
		if a.uid==riding or a.egg or (home.distance_to(w.player.global_position)>880 and view_far):
			remove_view(a.uid)
			continue
		if not views.has(a.uid):
			var view = preload("res://scenes/entities/domestic.gd").new()
			views[a.uid] = view
			w.ysort_root.add_child(view)
			var start := home
			if a.mode != "stay":
				var pen := enclosure_yard_rect(a.home)
				if pen.has_area():
					var idx := int(a.uid.substr(1))
					var fx := fposmod(float(idx) * 0.381966, 0.82) + 0.09
					var fy := fposmod(float(idx) * 0.618034, 0.72) + 0.14
					start = pen.position + Vector2(pen.size.x * fx, pen.size.y * fy)
				else:
					var angle := int(a.uid.substr(1))*2.39996
					start = home+Vector2.RIGHT.rotated(angle)*53.0
			view.setup(self,a,w.safe_standing_position(start))
		views[a.uid].target = home
	if riding!="" and ride_id()=="ox":
		var ox: Dictionary = herd[riding]
		if ox.gear=="plow" and plow_delay<=0 and Input.is_key_pressed(KEY_T):
			if GameManager.hunger<=5.0:
				say("饱食度不足，无法继续驱使驮牛翻耕。")
				plow_delay = 1.0
			else:
				var center: Vector2i = w.world_to_tile(w.player.global_position)
				var side := Vector2i.RIGHT if absf(w.player.facing.y)>0.5 else Vector2i.DOWN
				var tilled := 0
				for i in range(-1,2):
					var t := center+side*i
					if w.get_tile_type(t.x,t.y) in ["grass","savanna_grass","forest_floor"]:
						if w.till_tile(t.x,t.y,true):
							tilled += 1
				if tilled>0:
					GameManager.modify_stats(0.0, -0.25 * float(tilled))
					plow_delay = 0.45
	scan -= 0.25
	if scan<=0:
		scan = 3.0
		marked.clear()
		if follower("badger"):
			var p: Vector2i = w.world_to_tile(w.player.global_position)
			var range_tiles:=10
			for member in herd.values():
				if member.id=="badger" and member.mode=="follow" and member.injury<=0:
					range_tiles=maxi(range_tiles,10+bond_tier(member))
			for x in range(p.x-range_tiles,p.x+range_tiles+1):
				for y in range(p.y-range_tiles,p.y+range_tiles+1):
					var type: String = w.get_prop_at(x,y).get("type","")
					if p.distance_to(Vector2i(x,y))<=range_tiles and ("ore" in type or "rock" in type or "vein" in type):
						marked[Vector2i(x,y)] = true

func draw_overlay(canvas: Node2D) -> void:
	if (w.in_interior or w.on_expedition):
		return
	for k in _near_nests(18.0):
		if nests[k].day<=TimeManager.day:
			var p: Vector2 = _nest_positions[k]
			canvas.draw_texture(ArtDB.animals["nest"],p-Vector2(16,20))
			if p.distance_squared_to(w.player.global_position) <= 80.0 * 80.0:
				canvas.draw_string(ThemeDB.fallback_font,p-Vector2(38,18),"F "+ItemDB.get_item_name(nests[k].id),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#fffad0"))
	for t in marked:
		canvas.draw_arc(w.tile_to_world_center(t),16,0,TAU,20,Color("#ffe471"),2)
	if follower("badger"):
		canvas.draw_arc(w.player.global_position,(3-scan)*108,0,TAU,60,Color(1,0.8,0.4,scan/4),1)

func _tick_traps(dt: float) -> void:
	if w == null or w.player == null or w.in_interior or w.on_expedition or TimeManager.get_phase() != "day":
		return
	var ppos: Vector2 = w.player.global_position
	for key_any in yards:
		var key := String(key_any)
		var y: Dictionary = yards[key]
		if String(y.get("id", "")) != "trap":
			continue
		if not bool(y.get("bait", false)) or trap_has_bunny(key):
			continue
		var trap_pos := pos(key)
		var p_dist := ppos.distance_to(trap_pos)
		if p_dist > 960.0:
			continue
		var creatures: Array = w.creatures_near(trap_pos, 360.0)
		if p_dist < TRAP_SAFE_PLAYER_DIST:
			for mob in creatures:
				if is_instance_valid(mob) and not mob.is_queued_for_deletion() and String(mob.creature_id) == "wild_rabbit" and String(mob._trap_target_key) == key:
					mob.spook_from_trap(ppos)
			continue
		# 只在人远离陷阱、且未超出加载视野时吸引附近野兔
		var already_approaching := false
		var best_rabbit = null
		var best_d := 340.0
		var nearby_count := 0
		for mob in creatures:
			if not is_instance_valid(mob) or mob.is_queued_for_deletion() or String(mob.creature_id) != "wild_rabbit":
				continue
			var md: float = mob.global_position.distance_to(trap_pos)
			if md <= 340.0:
				nearby_count += 1
			if String(mob._trap_target_key) == key:
				already_approaching = true
				break
			if md > 340.0:
				continue
			if bool(mob._hidden_in_burrow):
				mob._burrow_hide_timer = minf(float(mob._burrow_hide_timer), 2.5)
				continue
			if String(mob.state) in ["flee", "stunned", "approach_trap"]:
				continue
			if md < best_d:
				best_d = md
				best_rabbit = mob
		if already_approaching:
			continue
		if best_rabbit != null:
			best_rabbit._trap_target_key = key
			best_rabbit.state = "approach_trap"
			best_rabbit._nap_timer = 0.0
			best_rabbit._graze_timer = 0.0
			best_rabbit._trap_sniff_phase = 0.0
			best_rabbit.visible = true
			best_rabbit.modulate.a = 1.0
		elif nearby_count == 0:
			var t_cd := float(_trap_spawn_cd.get(key, 10.0)) - dt
			if t_cd <= 0.0:
				var burrow: Dictionary = w.find_nearest_prop_pos(trap_pos, "rabbit_burrow", 3.8 * 32.0)
				if not burrow.is_empty():
					var rabbit = w.chunk_stream.lure_rabbit(burrow.pos)
					if rabbit != null:
						rabbit._trap_target_key = key
						rabbit.state = "approach_trap"
						rabbit.modulate.a = 0.25
						w.spawn_hit_particles(burrow.pos, Color("#9c7853"), 5)
				_trap_spawn_cd[key] = randf_range(12.0, 18.0)
			else:
				_trap_spawn_cd[key] = t_cd
