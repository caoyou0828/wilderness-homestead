extends RefCounted
## 建筑占地、搭建、拆卸及燃料消耗。
const ENCLOSURE_SPECS := {
	"barn": {"shelter_px": 80, "gate_w": 64, "trough_off": Vector2(38, 92), "trough_w": 56},
	"stable": {"shelter_px": 80, "gate_w": 64, "trough_off": Vector2(38, 92), "trough_w": 58},
	"coop": {"shelter_px": 64, "gate_w": 58, "trough_off": Vector2(30, 74), "trough_w": 44},
	"pigpen": {"shelter_px": 56, "gate_w": 58, "trough_off": Vector2(30, 64), "trough_w": 46},
	"hutch": {"shelter_px": 56, "gate_w": 46, "trough_off": Vector2(94, 62), "trough_w": 40},
	"kennel": {"shelter_px": 56, "gate_w": 46, "trough_off": Vector2(98, 63), "trough_w": 38},
}

var world: MainWorld
var _campfire_chunks: Dictionary = {}
var _sprinkler_chunks: Dictionary = {}
var _coverage := {}
var moving:Dictionary = {}

func _init(owner: MainWorld) -> void:
	world = owner

func reset() -> void:
	moving={}
	_coverage.clear()
	_campfire_chunks.clear()
	_sprinkler_chunks.clear()

func sprinkler_chunks() -> Array:
	return _sprinkler_chunks.keys()

func index_structure(chunk: String, id: String) -> void:
	if id in ["campfire", "stone_furnace"]:
		_campfire_chunks[chunk] = true
	elif int(ItemDB.get_item(id).get("sprinkler_size", 0)) > 0:
		_sprinkler_chunks[chunk] = true

func _reindex_chunk(chunk: String, structures: Dictionary) -> void:
	_campfire_chunks.erase(chunk)
	_sprinkler_chunks.erase(chunk)
	for structure in structures.values():
		index_structure(chunk, structure.id)

func tick_campfires_and_furnaces(delta: float) -> void:
	var camp_rate := (1.35 if TimeManager.is_wet_weather() else 1.0) * TimeManager.speed_multiplier
	var furnace_idle_rate := 0.15 * TimeManager.speed_multiplier
	for ckey in _campfire_chunks.keys():
		var cdata: Dictionary = world.chunks.get(ckey, {})
		if cdata.is_empty():
			continue
		var structs: Dictionary = cdata["structures"]
		var parts := String(ckey).split(",")
		var cx := int(parts[0])
		var cy := int(parts[1])
		for skey in structs.keys():
			var s: Dictionary = structs[skey]
			var sid := String(s.get("id", ""))
			if sid in ["campfire", "stone_furnace"]:
				var old_fuel := float(s.get("fuel", 0.0))
				if old_fuel > 0.0:
					var rate := camp_rate if sid == "campfire" else furnace_idle_rate
					var new_fuel := maxf(0.0, old_fuel - rate * delta)
					s["fuel"] = new_fuel
					if old_fuel > 0.0 and new_fuel <= 0.0:
						var sp := String(skey).split(",")
						world.views.refresh_at(cx * MainWorld.CHUNK_SIZE + int(sp[0]), cy * MainWorld.CHUNK_SIZE + int(sp[1]), "structure")

	# 室内熔炉余火缓慢衰减
	for skey2 in world.interior_data.get("structures", {}).keys():
		var s2: Dictionary = world.interior_data["structures"][skey2]
		if s2.get("id", "") == "stone_furnace":
			var of2 := float(s2.get("fuel", 0.0))
			if of2 > 0.0:
				var nf2 := maxf(0.0, of2 - furnace_idle_rate * delta)
				s2["fuel"] = nf2
				if nf2 <= 0.0:
					world.views.refresh_indoor_structure(skey2)

func get_structure_info_at(tx: int, ty: int) -> Dictionary:
	if world.in_interior:
		var istructs: Dictionary = world.interior_data.get("structures", {})
		for ikey: String in istructs:
			var ax := int(ikey.get_slice(",", 0))
			var ay := int(ikey.get_slice(",", 1))
			var s: Dictionary = istructs[ikey]
			var sz := get_structure_size(String(s.get("id", "")))
			if tx >= ax and tx < ax + sz.x and ty >= ay and ty < ay + sz.y:
				return {"anchor": Vector2i(ax, ay), "data": s}
		return {}

	return outdoor_structure(tx,ty)

# 建筑从锚点向右下延伸。每个目标区块至多读取自己、西、北和西北四个锚点表一次。
# 表里保留结构原始字典的引用，开关门、燃料、物品栏等更新不会滞后。
func _index_footprints(coord: Vector2i) -> Dictionary:
	var result := {}
	var size := MainWorld.CHUNK_SIZE
	var bounds := Rect2i(coord * size, Vector2i.ONE * size)
	for cy in range(coord.y - 1, coord.y + 1):
		for cx in range(coord.x - 1, coord.x + 1):
			var chunk := world.chunk_stream.ensure_chunk(cx, cy)
			if chunk.is_empty():
				continue
			for key: String in chunk.structures:
				var anchor := Vector2i(cx * size + int(key.get_slice(",", 0)), cy * size + int(key.get_slice(",", 1)))
				var data: Dictionary = chunk.structures[key]
				var cells := get_structure_size(data.id)
				var area := bounds.intersection(Rect2i(anchor, cells))
				if not area.has_area():
					continue
				var pixels := Vector2(cells * MainWorld.TILE_SIZE)
				var base := Vector2(anchor * MainWorld.TILE_SIZE)
				var info := {"anchor":anchor, "data":data, "min_corner":base + Vector2(5, pixels.y * 0.28), "max_corner":base + pixels - Vector2(5,4)}
				for y in range(area.position.y, area.end.y):
					for x in range(area.position.x, area.end.x):
						result[Vector2i(x, y)] = info
	_coverage[coord] = result
	return result

func _changed(anchor: Vector2i) -> void:
	var coord := anchor / MainWorld.CHUNK_SIZE
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		_coverage.erase(coord + offset)

func outdoor_structure(tx: int, ty: int) -> Dictionary:
	var cell := Vector2i(tx, ty)
	var coord := cell / MainWorld.CHUNK_SIZE
	var table: Dictionary = _coverage[coord] if _coverage.has(coord) else _index_footprints(coord)
	return table.get(cell, {})

static func structure_size(sid: String) -> Vector2i:
	if sid == "shop_stall" or sid == "indoor_bed":
		return Vector2i(2, 2)
	if sid == "farmhouse":
		return Vector2i(3, 3)
	if sid == "ruin_chest":
		return Vector2i(1, 1)
	var def := ItemDB.get_item(sid)
	var arr: Array = def.get("size", [1, 1])
	return Vector2i(int(arr[0]), int(arr[1]))

func get_structure_size(sid: String) -> Vector2i:
	return structure_size(sid)

func _count_farmhouses() -> int:
	var n := 0
	for cdata: Dictionary in world.chunks.values():
		for s: Dictionary in cdata.get("structures", {}).values():
			if String(s.get("id", "")) == "farmhouse":
				n += 1
	return n

func _refresh_fence_neighbors(tx: int, ty: int) -> void:
	for off: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var nx := tx + off.x
		var ny := ty + off.y
		var info := get_structure_info_at(nx, ny)
		if not info.is_empty() and String(info.data.get("id", "")) in ["wood_fence", "wood_gate"]:
			world.views.refresh_at(info.anchor.x, info.anchor.y, "structure")

const PAVING := ["wood_floor","slate_path","pebble_path"]
const BUILD_REACH := 7.0
const WIND_LIGHT_RANGE := 4.0
var _guard_cells: Array[Vector2i] = []

func guard_offsets() -> Array[Vector2i]:
	if _guard_cells.is_empty():
		for y in range(-3,4):
			for x in range(-3,4):
				if x*x+y*y <= 3.5*3.5:
					_guard_cells.append(Vector2i(x,y))
	return _guard_cells

# 奇数边长吸附到格心，偶数边长吸附到最近的网格线。预览、落点共用这个计算。
func aim(point: Vector2, item: String) -> Vector2i:
	var offset := Vector2(get_structure_size(item) - Vector2i.ONE) * 0.5
	return Vector2i((point / MainWorld.TILE_SIZE - offset).floor())

# 按经过格线的先后补齐快速拖动跳过的格子，拐角保持四连通，反向拖动沿原路返回。
func stroke_cells(start: Vector2i, target: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var span := (target - start).abs()
	var step := (target - start).sign()
	var at := start
	var moved := Vector2i.ZERO
	while at != target:
		var across := (moved.x * 2 + 1) * span.y
		var down := (moved.y * 2 + 1) * span.x
		if across < down or (across == down and step.x > 0):
			at.x += step.x
			moved.x += 1
		else:
			at.y += step.y
			moved.y += 1
		cells.append(at)
	return cells

func in_reach(at: Vector2i, item: String) -> bool:
	var p := world.player.global_position / MainWorld.TILE_SIZE
	var b := Vector2(at)
	var nearest := p.clamp(b,b+Vector2(get_structure_size(item)))
	return p.distance_squared_to(nearest) <= BUILD_REACH*BUILD_REACH

func _cell_error(at: Vector2i, blocks: bool, ignore: Variant) -> String:
	var tile := world.get_tile_type(at.x,at.y)
	if world.in_interior:
		if tile=="indoor_wall":
			return "超出房间边界"
		if tile=="indoor_mat" or (at.y==MainWorld.INTERIOR_H-2 and at.x in [6,7] and blocks):
			return "请留出农舍门口"
	else:
		if world.mountain.trailhead.distance_squared_to(at)<6.25:
			return "靠近云巅山门"
		for entrance: Vector2i in world.caves.entrances:
			if entrance.distance_squared_to(at)<6.25:
				return "靠近矿洞入口"
		if Rect2i(world.generator.shop_anchor-Vector2i.ONE,Vector2i(4,4)).has_point(at):
			return "请留出月影商店的平台"
		if tile in MainWorld.SOLID_TERRAIN or tile in ["bridge","pier"]:
			return "水面、山壁与桥上不能建造"
	var existing:=get_structure_info_at(at.x,at.y)
	if not existing.is_empty() and not is_same(existing.data,ignore):
		return "与已有建筑重叠"
	if not world.get_crop_at(at.x,at.y).is_empty():
		return "这里有作物"
	if not world.get_prop_at(at.x,at.y).is_empty():
		return "请先清理地面资源"
	if not blocks:
		return ""
	if world.player != null:
		var base := Vector2(at * MainWorld.TILE_SIZE)
		var foot := world.player.global_position
		if foot.distance_squared_to(foot.clamp(base,base+Vector2.ONE*MainWorld.TILE_SIZE)) < 8.5*8.5:
			return "请先走出建筑范围"
	if not world.in_interior:
		var other := outdoor_structure(at.x,at.y-1)
		if not other.is_empty() and not is_same(other.data,ignore):
			if other.data.id=="farmhouse" and other.anchor+Vector2i(1,3)==at:
				return "请留出农舍门口"
			if other.data.id=="tent" and other.anchor+Vector2i(0,2)==at:
				return "请留出帐篷入口"
	return ""

# 预览传入 blocked 收集每个冲突格。落地时重新检查，遇到第一个障碍就返回。
func placement_error(tx: int, ty: int, item_id: String, blocked: Variant = null, ignore: Variant = null) -> String:
	var idef := ItemDB.get_item(item_id)
	if idef.is_empty() or idef.get("category", "") != "structure":
		return "该物品不能放置"
	if item_id == "crab_pot":
		return "" if world.fishery.can_place(Vector2i(tx, ty)) else "蟹笼要放在紧挨岸边或桥面的空水格"
	if world.in_interior:
		if idef.get("ranch",false) or idef.get("outdoor",false) or idef.get("is_floor_tile",false) or item_id in ["farmhouse","campfire","sprinkler_t1","sprinkler_t2","sprinkler_t3","tent","wood_fence","wood_gate"]:
			return "只能放置在室外"
	elif idef.get("indoor",false):
		return "请在农舍内放置"
	if item_id=="trap" and (world.in_interior or not world.has_nearby_prop(tx,ty,"rabbit_burrow",3.5)):
		return "请在野兔洞 3.5 格内放笼"
	var paving := bool(idef.get("is_floor_tile",false))
	if paving and world.get_tile_type(tx,ty) in PAVING:
		return "这里已铺路，先用斧或镐收回"
	var sz := get_structure_size(item_id)
	var first := ""
	var blocks := not paving and bool(idef.get("blocks",true))
	for y in range(ty,ty+sz.y):
		for x in range(tx,tx+sz.x):
			var at := Vector2i(x,y)
			var reason := _cell_error(at,blocks,ignore)
			if not reason.is_empty():
				if blocked==null:
					return reason
				blocked.append(at)
				if first.is_empty():
					first = reason
	if item_id in ["farmhouse","tent"]:
		var door := Vector2i(tx+int(item_id=="farmhouse"),ty+sz.y)
		var obstacle:=get_structure_info_at(door.x,door.y)
		if world.is_tile_blocked(door.x,door.y) and (ignore==null or not is_same(obstacle.get("data"),ignore)):
			if blocked!=null:
				blocked.append(door)
			return "农舍门前需要一格通道" if item_id=="farmhouse" else "帐篷入口需要一格通道"
	return first

# 拖动期间建筑仍在原地工作，预览只忽略它自己的旧占地。松手通过检查后再一次更新两端。
func begin_move(cell:Vector2i) -> String:
	moving={}
	if world.on_expedition or world.ranch.flying:
		return ""
	var src:=get_structure_info_at(cell.x,cell.y)
	if src.is_empty():
		return ""
	var id:String=src.data.id
	if src.data.get("indestructible",false) or ItemDB.get_item(id).get("category")!="structure":
		return "固定设施不能移动"
	if id in ["crab_pot","trap"]:
		return "捕捉设备绑定了落点，请先按 E 收取，再拆下重放"
	if not in_reach(src.anchor,id):
		return "靠近建筑后再移动"
	if id in ENCLOSURE_SPECS and world.ranch.occupancy(world.ranch.key_at(src.anchor))>0:
		return "请先在牧场手册里把动物迁到其他圈舍"
	moving={"anchor":src.anchor,"data":src.data,"offset":cell-src.anchor,"indoor":world.in_interior}
	return ""

func move_target(point:Vector2) -> Vector2i:
	return world.world_to_tile(point)-Vector2i(moving.offset)

func move_error(dst:Vector2i,blocked:Variant=null) -> String:
	if moving.is_empty() or world.in_interior!=moving.indoor or world.on_expedition or world.ranch.flying:
		return "已离开搬动区域"
	var src:Vector2i=moving.anchor
	var data:Dictionary=moving.data
	if not is_same(get_structure_info_at(src.x,src.y).get("data"),data):
		return "原建筑已改变"
	if not in_reach(src,data.id) or not in_reach(dst,data.id):
		return "原址和新址都要在建造范围内"
	if src==dst:
		return ""
	if data.id in ENCLOSURE_SPECS and world.ranch.occupancy(world.ranch.key_at(src))>0:
		return "圈舍中还有动物"
	return placement_error(dst.x,dst.y,data.id,blocked,data)

func finish_move(point:Vector2) -> String:
	if moving.is_empty():
		return ""
	var dst:=move_target(point)
	var error:=move_error(dst)
	var src:Vector2i=moving.anchor
	var data:Dictionary=moving.data
	moving={}
	if error!="" or src==dst:
		return error
	if world.in_interior:
		var entries:Dictionary=world.interior_data.structures
		entries.erase("%d,%d"%[src.x,src.y])
		entries["%d,%d"%[dst.x,dst.y]]=data
	else:
		var stream=world.chunk_stream
		var old_chunk:=world.chunk_stream.at_tile(src.x,src.y)
		var new_chunk:=world.chunk_stream.at_tile(dst.x,dst.y)
		if old_chunk.is_empty() or new_chunk.is_empty():
			return "该区域尚未加载"
		var old_key:=world.ranch.key_at(src)
		var new_key:=world.ranch.key_at(dst)
		if world.ranch.yards.has(old_key):
			if world.ranch.yards.has(new_key):
				return "目标处还有牧场设施"
			world.ranch.yards[new_key]=world.ranch.yards[old_key]
			world.ranch.yards.erase(old_key)
		old_chunk.structures.erase(stream.local_key(src.x,src.y))
		new_chunk.structures[stream.local_key(dst.x,dst.y)]=data
		for chunk:Dictionary in [old_chunk,new_chunk]:
			chunk.dirty=true
			chunk.erase("_habitats")
			_reindex_chunk("%d,%d"%[chunk.cx,chunk.cy],chunk.structures)
		_changed(src)
		_changed(dst)
		if data.id in ["farmhouse","tent"]:
			var entrance:=Vector2i(1,3) if data.id=="farmhouse" else Vector2i(0,2)
			var old_door:=world.tile_to_world_center(src+entrance)
			var new_door:=world.tile_to_world_center(dst+entrance)
			if world.player.respawn_position.is_equal_approx(old_door):
				world.player.respawn_position=new_door
			if world.outdoor_return_pos.is_equal_approx(old_door):
				world.outdoor_return_pos=new_door
	world.views.remove(src,"structure")
	if world.in_interior or world.chunk_stream.is_chunk_active(dst.x/MainWorld.CHUNK_SIZE,dst.y/MainWorld.CHUNK_SIZE):
		world.views.spawn("structure",dst,data)
	if data.id in ["wood_fence","wood_gate"]:
		_refresh_fence_neighbors(src.x,src.y)
		_refresh_fence_neighbors(dst.x,dst.y)
	# 挪动不重新点火、喷淋或开工，也不经过背包、掉落物。
	SfxManager.play("chop")
	return ""

func can_place_structure(tx: int, ty: int, item_id: String) -> bool:
	return placement_error(tx, ty, item_id).is_empty()

func place_structure(tx: int, ty: int, item_id: String, audible := true) -> bool:
	if not can_place_structure(tx, ty, item_id):
		return false
	var idef := ItemDB.get_item(item_id)
	if bool(idef.get("is_floor_tile", false)):
		var floor_sp := world.split_tile(tx,ty)
		var floor_chunk := world.chunk_stream.ensure_chunk(floor_sp[0],floor_sp[1])
		if not floor_chunk.has("underlay"):
			floor_chunk.underlay = {}
		floor_chunk.underlay["%d,%d"%[floor_sp[2],floor_sp[3]]] = world.get_tile_type(tx,ty)
		world.set_tile_type(tx, ty, item_id)
		if audible:
			SfxManager.play("chop")
		return true

	var sdict := {"id": item_id}
	if item_id == "campfire":
		sdict["fuel"] = 120.0
		world.voyage.remember("fire")
	elif item_id == "stone_furnace":
		sdict["fuel"] = 0.0
	elif item_id == "chest":
		var inv := []
		inv.resize(16)
		sdict["inventory"] = inv
	elif ItemDB.preparations.has(item_id):
		sdict["slots"] = [null, null, null, null]
	elif item_id in ["wood_fence", "wood_gate"]:
		sdict["gate_open"] = false

	# 室内放置家具设施
	if world.in_interior:
		world.interior_data["structures"]["%d,%d" % [tx, ty]] = sdict
		world.views.spawn("structure", Vector2i(tx, ty), sdict)
		SfxManager.play("chop")
		return true

	var sp := world.split_tile(tx, ty)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	var lkey := "%d,%d" % [sp[2], sp[3]]
	var ckey := "%d,%d" % [sp[0], sp[1]]

	index_structure(ckey, item_id)
	if item_id == "tent" and world.player != null:
		world.player.respawn_position = world.tile_to_world_center(Vector2i(tx, ty + 2))
		EventBus.toast_requested.emit("帐篷已搭建，复活点已更新至此！", Color("#81c784"))
	elif item_id == "farmhouse" and world.player != null:
		world.player.respawn_position = world.tile_to_world_center(Vector2i(tx + 1, ty + 3))
		EventBus.toast_requested.emit("温馨农舍木屋已落成！靠近按 E 即可推门进屋，复活点已绑定至门前。", Color("#ffe082"))

	if idef.get("ranch",false):
		world.ranch.build(item_id,Vector2i(tx,ty))
	cdata["structures"][lkey] = sdict
	_changed(Vector2i(tx, ty))
	cdata.erase("_habitats")
	cdata["dirty"] = true
	if item_id == "crab_pot":
		world.fishery.pots[Vector2i(tx,ty)] = sdict
		EventBus.toast_requested.emit("已下笼 · 手持香草鱼饵、海带、溪鱼、花蛤或蚯蚓按 E 投饵。",Color("#93edec"))
	if world.chunk_stream.is_chunk_active(sp[0], sp[1]):
		world.views.spawn("structure", Vector2i(tx, ty), sdict)
	if item_id in ["wood_fence", "wood_gate"]:
		_refresh_fence_neighbors(tx, ty)

	# 洒水器放置当天立即自动喷淋一次周围农田
	if item_id == "crab_pot":
		SfxManager.play("water")
	elif int(idef.get("sprinkler_size", 0)) > 0:
		world.trigger_sprinkler_at(tx, ty, item_id, true)
	elif audible:
		SfxManager.play("chop")
	return true

func dismantle_structure(tx: int, ty: int) -> bool:
	var sinfo := get_structure_info_at(tx, ty)
	if sinfo.is_empty():
		var surface := world.get_tile_type(tx,ty)
		if not world.in_interior and surface in PAVING:
			var sp0 := world.split_tile(tx,ty)
			var ground := world.chunk_stream.ensure_chunk(sp0[0],sp0[1])
			var key := "%d,%d"%[sp0[2],sp0[3]]
			var underlay: Dictionary = ground.get("underlay",{})
			var old := String(underlay.get(key,ItemDB.get_biome(world.get_biome_at(tx,ty)).get("ground_tile","grass")))
			if not underlay.has(key) and Rect2i(world.generator.shop_anchor-Vector2i.ONE,Vector2i(4,4)).has_point(Vector2i(tx,ty)):
				return false
			underlay.erase(key)
			world.set_tile_type(tx,ty,old)
			world.spawn_dropped_item(world.tile_to_world_center(Vector2i(tx,ty)),surface,1)
			SfxManager.play("chop")
			return true
		return false
	var sdata: Dictionary = sinfo["data"]
	if bool(sdata.get("indestructible", false)):
		EventBus.toast_requested.emit("固定设施无法拆除。", Color("#ffb74d"))
		return false

	var anchor: Vector2i = sinfo["anchor"]
	var sid := String(sdata.get("id", ""))

	if not sdata.get("showcase",[]).is_empty():
		EventBus.toast_requested.emit("请先按 E 取回里面的藏品，再收回家具。",Color("#ffcf80"))
		return false
	if sid == "crab_pot" and sdata.has("catch"):
		EventBus.toast_requested.emit("笼内有饵或渔获，收取后可以整笼收回。", Color("#ffcf80"))
		return false
	if not world.in_interior and not world.ranch.can_remove(world.ranch.key_at(anchor)):
		return false
	if sdata.has("job"):
		EventBus.toast_requested.emit("请先等加工完成并领取成品，再拆除设备。", Color("#ffb74d"))
		return false
	if sid == "farmhouse" and world.interior_data.get("structures", {}).size() > 1 and _count_farmhouses() <= 1:
		EventBus.toast_requested.emit("请先取走农舍木屋内部摆放的家具与木箱后再拆除最后一栋木屋！", Color("#ef5350"))
		return false

	var center_pos := world.tile_to_world_center(anchor)
	if sdata.has("inventory"):
		for slot in sdata["inventory"]:
			if slot != null:
				world.spawn_dropped_item(center_pos, String(slot["id"]), int(slot["count"]), true, int(slot.get("quality",0)))
	if sdata.has("slots"):
		for slot in sdata["slots"]:
			if slot != null:
				world.spawn_dropped_item(center_pos, String(slot["id"]), int(slot["count"]), true, int(slot.get("quality",0)))

	if world.in_interior:
		world.interior_data["structures"].erase("%d,%d" % [anchor.x, anchor.y])
		world.views.remove(anchor, "structure")
		# 室内拆除整件返还建筑道具，方便自由挪位置摆家具！
		world.spawn_dropped_item(center_pos, sid, 1)
		SfxManager.play("chop")
		EventBus.toast_requested.emit("已收回室内设施：%s" % ItemDB.get_item_name(sid), Color("#81c784"))
		return true

	var sp := world.split_tile(anchor.x, anchor.y)
	var cdata := world.chunk_stream.ensure_chunk(sp[0], sp[1])
	var lkey := "%d,%d" % [sp[2], sp[3]]
	cdata["structures"].erase(lkey)
	_changed(anchor)
	cdata.erase("_habitats")
	_reindex_chunk("%d,%d" % [sp[0], sp[1]], cdata.structures)
	cdata["dirty"] = true
	world.views.remove(anchor, "structure")
	if sid in ["wood_fence", "wood_gate"]:
		_refresh_fence_neighbors(anchor.x, anchor.y)

	if sid == "crab_pot":
		world.fishery.pots.erase(anchor)
		world.collect_forage(world.player.position, {sid:1})
		SfxManager.play("water")
		return true

	# 所有自建室外建筑统一无损整件收回，方便自由调整农场与牧场布局
	world.spawn_dropped_item(center_pos, sid, 1)
	SfxManager.play("chop")
	var tint_msg := Color("#81d4fa") if sid in ["sprinkler_t1", "sprinkler_t2", "sprinkler_t3"] else Color("#a5d6a7")
	EventBus.toast_requested.emit("已收回 %s（可重新摆放）" % ItemDB.get_item_name(sid), tint_msg)
	return true
