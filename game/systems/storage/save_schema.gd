extends RefCounted
## 读档和写档共用同一套检查。老版本缺少的可选字段可按默认值载入，存在的字段应能安全使用。
const ITEM_NUMBERS := ["quality", "durability", "age", "water", "burn_left"]

static func accepts(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for section in ["meta", "time", "player", "world"]:
		if not data.get(section) is Dictionary:
			return false
	if not _number(data.meta.get("seed")) or not _numbers(data.meta, ["day", "gold"]):
		return false
	if not data.meta.get("saved_at", "") is String:
		return false
	var clock: Dictionary = data.time
	if not _positive_int(clock.get("day")) or not _positive_int(clock.get("days_per_season", 8)):
		return false
	if not _number(clock.get("time_of_day", 0)) or not clock.get("weather", "") is String:
		return false
	return _player(data.player) and _world(data.world)

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _positive_int(value: Variant) -> bool:
	return _number(value) and value > 0 and value == int(value)

static func _numbers(data: Dictionary, keys: Array) -> bool:
	for key in keys:
		if data.has(key) and not _number(data[key]):
			return false
	return true

static func _position(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1])

static func _slots(slots: Variant, allow_empty: bool = true) -> bool:
	if not slots is Array:
		return false
	for item in slots:
		if allow_empty and item == null:
			continue
		if not item is Dictionary or not item.get("id") is String or item.id.is_empty():
			return false
		if not _positive_int(item.get("count")) or not _numbers(item, ITEM_NUMBERS):
			return false
	return true

static func _player(player: Dictionary) -> bool:
	if not _numbers(player, ["hp", "hunger", "gold", "selected_slot"]):
		return false
	for key in ["pos", "respawn_pos"]:
		if player.has(key) and not _position(player[key]):
			return false
	if not _slots(player.get("inventory")) or not _slots(player.get("shipping_bin", [])):
		return false
	var equipment = player.get("equipment", {})
	if not equipment is Dictionary or not _slots(equipment.values()):
		return false
	for key in ["appearance", "active_buffs", "daily_shop_counts"]:
		var table = player.get(key, {})
		if not table is Dictionary or not _numbers(table, table.keys()):
			return false
	if not player.get("map_markers", []) is Array or not player.get("purchased_upgrades", []) is Array:
		return false
	for marker in player.get("map_markers", []):
		if not marker is Dictionary or not _number(marker.get("tx")) or not _number(marker.get("ty")):
			return false
		if not marker.get("label", "") is String or not marker.get("color", "") is String:
			return false
	return true

static func _records(table: Variant) -> bool:
	if not table is Dictionary:
		return false
	for key in table:
		if not table[key] is Dictionary or not table[key].get("id") is String:
			return false
	return true

static func _structures(table: Variant) -> bool:
	if not _records(table):
		return false
	for entry in table.values():
		if entry.id == "crab_pot" and not _pot(entry):
			return false
		if not _number(entry.get("fuel", 0)) or not _slots(entry.get("inventory", [])) or not _slots(entry.get("slots", [])):
			return false
		if not entry.get("tint", "") is String or not entry.get("badge", "") is String:
			return false
		if not entry.get("gate_open", false) is bool:
			return false
		if entry.has("sign") and (entry.id!="farm_sign" or not entry.sign is String or not ItemDB.items.has(entry.sign)):
			return false
		if entry.has("showcase"):
			if entry.id not in ["display_plinth","aquarium"] or not _slots(entry.showcase,false) or entry.showcase.size()>(3 if entry.id=="aquarium" else 1):
				return false
			for slot in entry.showcase:
				if slot.count!=1 or not ItemDB.items.has(slot.id) or (entry.id=="aquarium" and not ItemDB.fish_dishes.has(slot.id)):
					return false
		if entry.has("job"):
			var job = entry.job
			if not job is Dictionary or not _numbers(job,["pace","minutes"]) or not job.get("output") is String or not _number(job.get("finish")) or not _positive_int(job.get("count")):
				return false
	return true

static func _pot(pot: Dictionary) -> bool:
	if not pot.has("catch"):
		return not pot.has("amount") and not pot.has("bait") and not pot.has("finish")
	if not _positive_int(pot.get("amount")) or pot.amount > 2 or not _number(pot.get("finish")):
		return false
	if pot.get("bait") not in ["fish_bait","worm","stream_fish","surf_clam","kelp"]:
		return false
	for zone in ItemDB.fisheries.zones.values():
		if zone.get("pot",{}).has(pot["catch"]):
			return true
	return false

static func _chunk(chunk: Variant) -> bool:
	if not chunk is Dictionary or not chunk.get("tiles", []) is Array or not chunk.get("props", {}) is Dictionary:
		return false
	var floor_data=chunk.get("underlay",{})
	if not floor_data is Dictionary:
		return false
	for base in floor_data.values():
		if base not in ["grass","savanna_grass","forest_floor","rock_ground","sand","tilled_wet","tilled_dry"]:
			return false
	for prop in chunk.get("props", {}).values():
		if not prop is Dictionary or not _numbers(prop, ["hp", "max_hp", "picked_day", "grow_days", "growth"]):
			return false
		if prop.get("type") in ["tree","tree_sapling"] and prop.has("species") and not ItemDB.trees.has(prop.species):
			return false
		if not prop.get("planted",false) is bool:
			return false
	var returns = chunk.get("shore_returns", {})
	if not returns is Dictionary:
		return false
	for key in returns:
		var entry = returns[key]
		if not key is String or key.get_slice_count(",") != 2 or not entry is Dictionary or not _positive_int(entry.get("day")):
			return false
		if entry.get("type") not in WorldGenerator.Shore.NAMES or entry.type in ["coconut_palm", "drift_bottle", "flotsam_chest"]:
			return false
		for part in key.split(","):
			if not part.is_valid_int() or int(part)<0 or int(part)>=WorldGenerator.CHUNK_SIZE:
				return false
	var fertility = chunk.get("fertility", {})
	if not fertility is Dictionary or not _numbers(fertility, fertility.keys()):
		return false
	if not _records(chunk.get("crops", {})) or not _structures(chunk.get("structures", {})):
		return false
	for crop in chunk.get("crops", {}).values():
		if not _numbers(crop, ["days_grown", "water_bank", "quality"]):
			return false
	return true

static func _ranch(ranch: Variant) -> bool:
	if not ranch is Dictionary or not _numbers(ranch, ["serial", "day", "pet"]):
		return false
	for key in ["herd", "yards", "nests"]:
		if not _records(ranch.get(key, {})):
			return false
	for yard in ranch.get("yards", {}).values():
		if not _slots(yard.get("goods", []), false):
			return false
		if not _slots(yard.get("feed_slots", []), true):
			return false
	for animal in ranch.get("herd", {}).values():
		if not animal is Dictionary:
			return false
		var bond=animal.get("bond",0)
		if not _number(bond) or bond<0 or bond>14 or int(bond)!=bond:
			return false
		if not _slots(animal.get("bag", [])) or not _position(animal.get("stay", [0, 0])):
			return false
	return true

static func _forage(record: Dictionary) -> bool:
	var table = record.get("forage",{})
	if not table is Dictionary:
		return false
	for day in table.values():
		if not _positive_int(day):
			return false
	return true

static func _caves(data: Variant, size: int) -> bool:
	if not data is Dictionary or not data.get("entrances") is Array or data.entrances.size()>3:
		return false
	for point in data.entrances:
		if not _position(point) or not _positive_int(point[0]) or not _positive_int(point[1]) or point[0]>=size-1 or point[1]>=size-2:
			return false
	if not _number(data.get("cycle")) or not _position(data.get("return_pos")):
		return false
	if not _number(data.get("active_id")) or data.active_id!=int(data.active_id) or data.active_id < -1 or data.active_id>=data.entrances.size():
		return false
	if not _number(data.get("depth")) or (data.active_id>=0 and (not _positive_int(data.depth) or data.depth>10)):
		return false
	for field in ["lifts","cleared"]:
		if not data.get(field) is Array or data[field].size()!=3:
			return false
	for i in 3:
		if not _number(data.lifts[i]) or int(data.lifts[i]) not in [1,3,6,9] or not data.cleared[i] is bool:
			return false
	if not data.get("states") is Dictionary:
		return false
	for key in data.states:
		var layer=data.states[key]
		if String(key).begins_with("surface"):
			if not _number(layer):
				return false
			continue
		if not layer is Dictionary or not layer.get("rocks") is Dictionary or not layer.get("done") is Dictionary:
			return false
		var version = layer.get("layout_version", 1)
		if not _positive_int(version) or int(version) not in [1, 2]:
			return false
		if not _numbers(layer.rocks,layer.rocks.keys()) or not _number(layer.get("digs")) or not _forage(layer):
			return false
		if not layer.get("open") is bool or not layer.get("claimed") is bool or not _drops(layer.get("drops")):
			return false
		if layer.has("ladder") and not _position(layer.ladder):
			return false
		for field in layer:
			if String(field).begins_with("(") and not _number(layer[field]):
				return false
	return true

static func _drops(drops: Variant) -> bool:
	if not _slots(drops,false):
		return false
	for item in drops:
		var meta = item.get("meta", {})
		if not _position(item.get("pos")) or not _number(item.get("delay", 0)):
			return false
		if not meta is Dictionary or not _numbers(meta, ITEM_NUMBERS) or meta.has("count") or meta.has("id"):
			return false
	return true

static func _mountain(data: Variant) -> bool:
	if not data is Dictionary or not _position(data.get("outside")) or not _number(data.get("egg_day")):
		return false
	if not _number(data.get("level")) or data.level!=int(data.level) or data.level<0 or data.level>3:
		return false
	if data.has("magic_rank") or data.has("charm"):
		var rank=data.get("magic_rank")
		if not _number(rank) or rank!=int(rank) or rank<0 or rank>2 or data.level>rank+1:
			return false
		if not _position(data.get("charm")):
			return false
	if not data.get("history") is Dictionary:
		return false
	for key in data.history:
		var segment=data.history[key]
		if key not in ["1","2","3"] or not segment is Dictionary or not _drops(segment.get("drops")) or not _forage(segment):
			return false
		for field in ["hp","animals"]:
			if not segment.get(field) is Dictionary or not _numbers(segment[field],segment[field].keys()):
				return false
		if not segment.get("spirits") is Array or segment.spirits.size()!=2:
			return false
		for value in segment.spirits:
			if not _number(value) or int(value)!=value or value < -1:
				return false
	for previous in range(1,int(data.level)):
		if not data.history.has(str(previous)) or data.history[str(previous)].spirits.max()!=0 or data.history[str(previous)].spirits.min()!=0:
			return false
	return true

static func _voyage(data: Variant) -> bool:
	if not data is Dictionary or not data.get("entries",{}) is Dictionary:
		return false
	var entries: Dictionary = data.get("entries",{})
	for key in entries:
		if not key is String or not _positive_int(entries[key]):
			return false
	for key in ["gift","trips","last_day","plan_day","seals"]:
		var value = data.get(key,0)
		if not _number(value) or int(value) != value or value < (-1 if key == "gift" else 0):
			return false
	var gift := int(data.get("gift",-1))
	if gift >= 3 or (gift >= 0) != entries.has("sent") or not data.get("last_bonus",false) is bool:
		return false
	if (entries.has("reply") and gift < 0) or (entries.has("hull") and not entries.has("reply")):
		return false
	var sailed := int(data.get("trips",0)) > 0
	var route_count := preload("res://scripts/sea_chart.gd").ROUTES.size()
	if int(data.get("seals",0)) >= (1 << mini(int(data.get("trips",0)),route_count)):
		return false
	if sailed != entries.has("return") or sailed != (int(data.get("last_day",0)) > 0) or (sailed and not entries.has("hull")):
		return false
	var steps = data.get("steps",[])
	if not steps is Array or steps.size() > 100:
		return false
	if not steps.is_empty():
		if not entries.has("hull") or not _positive_int(data.get("plan_day")):
			return false
		var chart := preload("res://scripts/sea_chart.gd").new(int(data.get("trips",0)))
		for step in steps:
			if not _number(step) or step != int(step) or step < 0 or step >= chart.WIDTH * chart.HEIGHT or not chart.move(int(step)):
				return false
	return true

static func _world(world: Dictionary) -> bool:
	var harbor=world.get("harbor",{})
	if not harbor is Dictionary or not harbor.get("model",false) is bool:
		return false
	for key in ["week","finished","meetings","met_day"]:
		var n=harbor.get(key,0)
		if not _number(n) or int(n)!=n or n<0 or (key=="finished" and n>3):
			return false
	var style=world.get("house_style",{})
	if not style is Dictionary:
		return false
	for kind in ["wall","floor"]:
		var choice=style.get(kind,0)
		if not _number(choice) or int(choice)!=choice or choice<0 or choice>=4:
			return false
	if not _voyage(world.get("voyage",{})):
		return false
	var wild_returns = world.get("wild_returns", {})
	if not wild_returns is Dictionary:
		return false
	for slot in wild_returns:
		if not slot is String or not _positive_int(wild_returns[slot]):
			return false
		var fields: PackedStringArray = slot.split(":")
		if fields.size() not in [3,4] or (fields.size() == 4 and fields[3] != "loot"):
			return false
		if fields[0].get_slice_count(",") != 2 or fields[1].is_empty() or not fields[2].is_valid_int():
			return false
		for part in fields[0].split(","):
			if not part.is_valid_int() or int(part) < 0 or int(part) >= 384:
				return false
	var lengths=world.get("lengths",{})
	if not lengths is Dictionary:
		return false
	for id in lengths:
		if not ItemDB.fish_dishes.has(id) or not _positive_int(lengths[id]) or lengths[id]>10000:
			return false
	var landings = world.get("landings",{})
	if not landings is Dictionary:
		return false
	for fish in landings:
		if not fish is String or not _positive_int(landings[fish]):
			return false
	var netted = world.get("netted",{})
	if not netted is Dictionary:
		return false
	for key in netted:
		if not key is String or key.get_slice_count(",") != 2 or not _positive_int(netted[key]):
			return false
		for coord in key.split(","):
			if not coord.is_valid_int() or int(coord)<0 or int(coord)>=384:
				return false
	if world.has("shore_version") and not _positive_int(world.shore_version):
		return false
	if world.has("mountain") and not _mountain(world.mountain):
		return false
	if not _number(world.get("landscape_version", 1)) or not world.get("in_interior", false) is bool:
		return false
	if world.has("outdoor_return_pos") and not _position(world.outdoor_return_pos):
		return false
	if not world.get("explored_chunks", []) is Array or not _structures(world.get("interior_structures", {})):
		return false
	if not _drops(world.get("drops", [])):
		return false
	if world.has("caves") and not _caves(world.caves,384 if world.get("landscape_version",1)>=3 else 192):
		return false
	if not _ranch(world.get("ranch", {})) or not world.get("modified_chunks", {}) is Dictionary:
		return false
	for chunk in world.get("modified_chunks", {}).values():
		if not _chunk(chunk):
			return false
	return true
