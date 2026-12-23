class_name KitchenRules
extends RefCounted
## 每台设施持有独立的四格投料盘和一批待领取的成品。所有修改都在验证完成后进行。
const ORGANIC := "@organic"
const FAMILY_MINUTES := 16
const MAX_JOB_MINUTES := 240 # 游戏时钟，常速 60 秒
const ROAST_MINUTES := 8

static func is_organic(id: String) -> bool:
	return id in ["fiber","wild_flower","mushroom","apple","wild_cherry","peach","pear","mandarin","chestnut"] or ItemDB.get_item(id).has("harvest")

static func accepts(station: String, id: String) -> bool:
	if station=="cookpot":
		return ItemDB.can_put_in_cookpot(id)
	if station=="compost_bin" and is_organic(id):
		return true
	for r in ItemDB.preparations.get(station,[]):
		if r.ingredients.has(id):
			return true
	return false

static func ingredient_name(id: String) -> String:
	return "有机料" if id==ORGANIC else ItemDB.get_item_name(id)

static func amounts(ingredients: Array) -> Dictionary:
	var counts := {}
	for id in ingredients:
		counts[id] = int(counts.get(id,0))+1
	return counts

static func _all_sources() -> Array:
	var list: Array = [GameManager.inventory]
	for arr in GameManager.nearby_chests():
		list.append(arr)
	return list

static func inventory_count(id: String) -> int:
	var total := 0
	for arr in _all_sources():
		for slot in arr:
			if slot == null:
				continue
			if id == ORGANIC:
				if is_organic(slot.id):
					total += int(slot.count)
			elif slot.id == id:
				total += int(slot.count)
	return total

static func missing_from_bag(need: Array) -> Array:
	var counts := amounts(need)
	var missing := []
	for id in counts:
		for i in range(counts[id]-inventory_count(id)):
			missing.append(id)
	return missing

static func names(ids: Array) -> String:
	var counts := amounts(ids)
	var labels: Array[String] = []
	for id in counts:
		labels.append(ingredient_name(id) + (" ×%d" % counts[id] if counts[id]>1 else ""))
	return "、".join(labels)

static func source(id: String) -> String:
	if id==ORGANIC:
		return "干草、野花、蘑菇、果树收获物或田间收获物"
	if id=="cooking_oil":
		return "手摇石磨或货摊"
	if ItemDB.sources.has(id):
		return ItemDB.get_item_name(ItemDB.sources[id])
	if ItemDB.get_item(id).has("source"):
		return ItemDB.get_item(id).source
	if id=="apple":
		return "夏秋采摘山苹果树"
	if id=="berry":
		return "野外采集或种植"
	if id=="mushroom":
		return "林地采集"
	if id=="spoiled":
		return "猪圈的沤料槽"
	if id=="monster_meat":
		return "暗林毒蛛"
	if id=="manure":
		return "畜舍收集、野兔/野猪或货摊"
	if id=="wet_dung":
		return "家鸭（禽舍收集）"
	if id=="cow_dung":
		return "奶牛或家猪（畜舍收集）"
	if ItemDB.get_item(id).has("fertility_bonus"):
		return "畜舍收集"
	for a in ItemDB.animals.values():
		for field in ["produce","drops"]:
			for entry in a[field]:
				if entry.get_slice(":",0)==id:
					return a.name
	if id=="salt":
		return "货摊 · 物资"
	if id=="manure":
		return "野兔、野猪或货摊"
	if id=="bone_meal":
		return "击败史莱姆/幽影蝠，或用兽骨磨制"
	if id=="stream_fish":
		return "钓鱼"
	if id=="raw_meat":
		return "狩猎"
	var def := ItemDB.get_item(id)
	if def.has("harvest"):
		return ItemDB.format_crop_seasons(def.harvest) + "种植"
	return "野外采集"

static func duration(minutes: int) -> String:
	if minutes<=0:
		return "即食"
	return "游戏 %d 分" % minutes

static func estimate(minutes: int) -> String:
	if minutes <= 0:
		return "即食"
	return "%s · 常速约 %d 秒" % [duration(minutes), ceili(minutes * TimeManager.DAY_DURATION / 1440.0)]

static func furnace_duration(unit_minutes: int, batches: int) -> int:
	return mini(MAX_JOB_MINUTES, unit_minutes + (batches - 1) * maxi(4,unit_minutes / 2))

static func job_for(output: String, count: int, minutes: int) -> Dictionary:
	var length := clampi(minutes,0,MAX_JOB_MINUTES)
	return {"output":output,"count":count,"finish":TimeManager.game_minutes()+length,"minutes":length,"pace":2}

# 旧档按原配方及完成比例换算一次，已完成或背包满后剩下的成品随时可取。
static func migrate_job(station: Dictionary) -> void:
	if not station.has("job") or station.job.get("pace",0)==2:
		return
	var job: Dictionary = station.job
	var original := maxi(1,int(job.get("minutes",MAX_JOB_MINUTES)))
	var target := mini(MAX_JOB_MINUTES,original)
	var now := TimeManager.game_minutes()
	if station.id=="stone_furnace":
		for recipe in ItemDB.furnace_recipes:
			if recipe.output==job.output:
				target = furnace_duration(recipe.minutes,ceili(float(job.count)/recipe.count))
				break
	elif station.id=="campfire":
		target = ROAST_MINUTES*int(job.count)
	else:
		if station.id=="cookpot":
			target = FAMILY_MINUTES
		# 早期批次可能只存产出，或按玩家放料的顺序记录原料。
		var ingredients=job.get("ingredients",[])
		var matched:=false
		var fallback:=0
		for recipe in ItemDB.preparations.get(station.id,[]):
			if recipe.output!=job.output:
				continue
			fallback=maxi(fallback,int(recipe.minutes))
			if ingredients is Array and amounts(recipe.ingredients)==amounts(ingredients):
				target = int(recipe.minutes)
				matched=true
				break
		if not matched and fallback>0:
			target=fallback
	var fraction := clampf((float(job.finish)-now)/original,0,1)
	job.minutes = mini(original,mini(MAX_JOB_MINUTES,target))
	job.finish = now+fraction*job.minutes
	job.pace = 2

static func ids(slots: Array) -> Array[String]:
	var present: Array[String] = []
	for s in slots:
		if s != null:
			present.append(s.id)
	return present

# 多重集匹配，重复的三份有机料需要实际的三件物品。
static func plan(recipe: Dictionary, present: Array) -> Dictionary:
	var need: Array = recipe.ingredients.duplicate()
	for id in present:
		if need.has(id):
			need.erase(id)
		elif need.has(ORGANIC) and is_organic(id):
			need.erase(ORGANIC)
		else:
			return {}
	return {"recipe":recipe, "missing":need}

static func result(station: String, slots: Array) -> Dictionary:
	var present := ids(slots)
	if present.is_empty():
		return {}
	for recipe in ItemDB.preparations.get(station, []):
		var p := plan(recipe,present)
		if not p.is_empty() and p.missing.is_empty():
			return recipe
	if station=="cookpot" and present.size()>=2:
		for id in present:
			if not accepts(station,id):
				return {}
		return {"output":ItemDB.evaluate_cookpot(present),"count":1,"minutes":FAMILY_MINUTES,"station":station,"family":true,"ingredients":present}
	return {}

static func choices(station: String, slots: Array) -> Array[Dictionary]:
	var present := ids(slots)
	var list: Array[Dictionary] = []
	for recipe in ItemDB.preparations.get(station,[]):
		var p := plan(recipe,present)
		if p.is_empty():
			continue
		var available := find_sources(p.missing)
		p["can_fill"] = available.size()==p.missing.size()
		p["score"] = p.missing.size() + (0 if p.can_fill else 10)
		list.append(p)
	if station=="cookpot" and present.size()<4 and not list.any(func(p): return p.missing.is_empty()):
		list.append_array(_family_choices(present))
	list.sort_custom(func(a,b): return a.score < b.score)
	return list

# 家常菜可以换料。每类优先拿背包中便宜的实际食材，再用示例原料提示缺口。
# 按类别而非 80 多种原料枚举。每种搭配都经实际下锅判定，防止与精确配方冲突。
static func _family_tag(id: String) -> String:
	var tags: Dictionary = ItemDB.get_item(id).get("cook_tags",{})
	for role in ["pumpkin","mushroom","meat","fruit","grain","veggie"]:
		if tags.has(role):
			return role
	return ""

static func _family_choices(present: Array) -> Array[Dictionary]:
	var exemplars := {}
	var dishes := {}
	for rule in ItemDB.cookpot_recipes:
		dishes[rule.output] = true
		for id in rule.example:
			exemplars[_family_tag(id)] = id
	var inventory := []
	for arr in _all_sources():
		for slot in arr:
			if slot != null and accepts("cookpot", slot.id):
				inventory.append(slot)
	inventory.sort_custom(func(a,b): return _cost(a)<_cost(b))
	var pools := []
	for role in exemplars:
		var pool := []
		for slot in inventory:
			if _family_tag(slot.id)==role:
				for i in range(mini(4-pool.size(),int(slot.count))):
					pool.append(slot.id)
		while pool.size()<4:
			pool.append(exemplars[role])
		pools.append(pool)
	var best := {}
	_try_family(present,[],pools,0,0,best,dishes,ItemDB.evaluate_cookpot(present))
	var suggestions: Array[Dictionary] = []
	for rule in ItemDB.cookpot_recipes:
		if best.has(rule.output):
			suggestions.append(best[rule.output])
	return suggestions

static func _try_family(present: Array, extra: Array, pools: Array, start_at: int, used: int, best: Dictionary, dishes: Dictionary, current: String) -> void:
	for i in range(start_at,pools.size()):
		var number := used if i==start_at else 0
		var more := extra+[pools[i][number]]
		var ingredients := present+more
		if ingredients.size()>=2:
			var output := ItemDB.evaluate_cookpot(ingredients)
			if dishes.has(output) and output!=current:
				var shortage := missing_from_bag(more)
				var score := more.size()+5+(0 if shortage.is_empty() else 10+shortage.size())
				if not best.has(output) or score < int(best[output].score):
					var recipe := {"station":"cookpot","output":output,"count":1,"minutes":FAMILY_MINUTES,"ingredients":ingredients,"family":true}
					best[output] = {"recipe":recipe,"missing":more,"can_fill":shortage.is_empty(),"score":score}
		if ingredients.size()<4:
			_try_family(present,more,pools,i,number+1,best,dishes,current)

static func _cost(slot: Dictionary) -> int:
	return int(slot.get("quality",0))*10000+ItemDB.slot_price(slot)

# 优先使用低品质、低售价材料。同一格能取多份，取料前先验证所有库存。
static func find_in_bag(need: Array) -> Array[int]:
	var taken := {}
	var indices: Array[int] = []
	for id in need:
		var best := -1
		var min_cost := 10000000
		for i in GameManager.inventory.size():
			var slot = GameManager.inventory[i]
			if slot == null or int(slot.count)<=int(taken.get(i,0)):
				continue
			if slot.id != id and not (id==ORGANIC and is_organic(slot.id)):
				continue
			var cost := _cost(slot)
			if cost < min_cost:
				best = i
				min_cost = cost
		if best < 0:
			return []
		taken[best] = int(taken.get(best,0))+1
		indices.append(best)
	return indices

static func put(structure: Dictionary, idx: int) -> bool:
	if structure.has("job") or idx < 0 or idx>=GameManager.inventory.size():
		return false
	var slot = GameManager.inventory[idx]
	var empty: int = structure.slots.find(null)
	if empty<0 or slot==null or not accepts(structure.id,slot.id):
		return false
	structure.slots[empty] = slot.duplicate(true)
	structure.slots[empty].count = 1
	GameManager.consume_slot(idx,1)
	return true

# 优先使用背包，其次附近木箱；同来源优先低品质、低售价材料。
static func find_sources(need: Array) -> Array[Dictionary]:
	var sources := _all_sources()
	var taken := {}
	var picks: Array[Dictionary] = []
	for id in need:
		var best_src := -1
		var best_idx := -1
		var min_cost := 100000000
		for si in sources.size():
			var arr: Array = sources[si]
			for i in arr.size():
				var slot = arr[i]
				var tkey := "%d:%d" % [si, i]
				if slot == null or int(slot.count) <= int(taken.get(tkey, 0)):
					continue
				if slot.id != id and not (id == ORGANIC and is_organic(slot.id)):
					continue
				# 优先消耗背包（si=0），同级再比品质与价格
				var cost := si * 1000000 + _cost(slot)
				if cost < min_cost:
					min_cost = cost
					best_src = si
					best_idx = i
		if best_src < 0:
			return []
		var chosen_k := "%d:%d" % [best_src, best_idx]
		taken[chosen_k] = int(taken.get(chosen_k, 0)) + 1
		picks.append({"arr": sources[best_src], "idx": best_idx})
	return picks

static func put_from(structure: Dictionary, arr: Array, idx: int) -> bool:
	if structure.has("job") or idx < 0 or idx >= arr.size():
		return false
	var slot = arr[idx]
	var empty: int = structure.slots.find(null)
	if empty < 0 or slot == null or not accepts(structure.id, slot.id):
		return false
	structure.slots[empty] = slot.duplicate(true)
	structure.slots[empty].count = 1
	if is_same(arr, GameManager.inventory):
		GameManager.consume_slot(idx, 1)
	else:
		slot["count"] = int(slot["count"]) - 1
		if int(slot["count"]) <= 0:
			arr[idx] = null
		EventBus.inventory_changed.emit()
	return true

static func fill(structure: Dictionary, recipe: Dictionary) -> bool:
	if structure.has("job") or recipe.station != structure.id:
		return false
	var p := plan(recipe,ids(structure.slots))
	if p.is_empty() or p.missing.is_empty():
		return false
	for id in p.missing:
		if id!=ORGANIC and not accepts(structure.id,id):
			return false
	var picks := find_sources(p.missing)
	if picks.size()!=p.missing.size() or picks.size() > structure.slots.count(null):
		return false
	for pick in picks:
		if not put_from(structure, pick.arr, int(pick.idx)):
			return false
	return true

static func withdraw(structure: Dictionary, idx: int) -> bool:
	if idx<0 or idx>=structure.slots.size():
		return false
	var slot = structure.slots[idx]
	if slot==null:
		return false
	var meta := {"quality":int(slot.quality)} if slot.has("quality") else {}
	if GameManager.add_item(slot.id,1,meta)!=0:
		return false
	structure.slots[idx] = null
	return true

static func minutes_left(structure: Dictionary) -> int:
	if not structure.has("job"):
		return 0
	return maxi(0, ceili(float(structure.job.finish) - TimeManager.game_minutes() - 0.000001))

static func status(structure: Dictionary) -> String:
	if not structure.has("job"):
		return "待投料" if ids(structure.get("slots",[])).is_empty() else "已投料"
	var left := minutes_left(structure)
	var name := ItemDB.get_item_name(structure.job.output)
	return name + (" · 可领取" if left==0 else " · 剩余 "+estimate(left))

static func start(structure: Dictionary) -> bool:
	if structure.has("job"):
		return false
	var recipe := result(structure.id,structure.slots)
	if recipe.is_empty() or recipe.output=="wet_goop":
		return false
	structure.slots.fill(null)
	structure["job"] = job_for(recipe.output,recipe.count,recipe.minutes)
	structure.job.ingredients = recipe.ingredients
	if int(recipe.minutes)==0:
		collect(structure)
	EventBus.inventory_changed.emit()
	return true

static func collect(structure: Dictionary) -> bool:
	if not structure.has("job") or minutes_left(structure)>0:
		return false
	var job: Dictionary = structure.job
	var leftover := GameManager.add_item(job.output,int(job.count))
	if leftover>0:
		job.count = leftover
		EventBus.toast_requested.emit("背包空间不足，余下成品仍在设备里。",Color("#ffba7b"))
		return false
	structure.erase("job")
	EventBus.toast_requested.emit("已取得%s ×%d" % [ItemDB.get_item_name(job.output),job.count],Color("#ffe78e"))
	SfxManager.play("cook_done")
	return true
