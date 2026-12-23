extends Node2D
## 地表只保留洞口。保留少量最近访问的地形，存档只记录和初始状态不同的内容。
const Layout := preload("res://scripts/cave_generator.gd")
const Sites := preload("res://scripts/mine_sites.gd")
const Guard := preload("res://scenes/entities/crystal_guard.gd")
const Art := preload("res://scenes/world/cave_art.gd")
var world: MainWorld
var paths := AStarGrid2D.new()
const ROOM_LIMIT := 3
var _rooms := {}
var ground: Node2D
var actors := Node2D.new()
var effects := preload("res://scenes/world/cave_effects.gd").new()
var gate_lamp: PointLight2D
var task_lamps := {}
var entrances := []
var lifts := [1,1,1]
var cleared := [false,false,false]
var cycle := 0
var states := {}
var state := {}
var active_id := -1
var active: bool:
	get: return active_id>=0
var depth := 0
var layout: Layout
var return_pos := Vector2.ZERO
var selected := 1
var selected_door := -1
var warned := false
var monsters := []
var surface: Node2D

func _ready() -> void:
	z_index=-7
	actors.z_as_relative=false
	actors.y_sort_enabled=true
	add_child(actors)
	effects.cave = self
	add_child(effects)

func reset() -> void:
	if active:
		_detach()
	_reset_rooms()
	selected=1
	selected_door=-1
	entrances.clear()
	monsters.clear()
	warned=false

func _reset_rooms() -> void:
	world.preparation.request(TYPE_VECTOR4I, [])
	for room in _rooms.values():
		room.ground.queue_free()
	_rooms.clear()
	ground = null
	paths = AStarGrid2D.new()

func room_key(id: int, floor_number: int) -> Vector4i:
	var key := "%d:%d" % [id, floor_number]
	# 缺版本号的已探明楼层沿用旧布局，尚未造访的楼层用当前版本。
	var version := int(states[key].get("layout_version", 1)) if states.has(key) else Layout.VERSION
	return Vector4i(id, floor_number, cycle, version)

func _request_floor(wanted: Array[Vector4i], id: int, floor_number: int) -> void:
	if floor_number < 1 or floor_number > 10:
		return
	var token := room_key(id, floor_number)
	if not _rooms.has(token) and not wanted.has(token):
		wanted.append(token)

func prepare_nearby(chunk: Vector2i) -> void:
	var wanted: Array[Vector4i] = []
	for id in entrances.size():
		var entrance: Vector2i = entrances[id]
		var offset := entrance / WorldGenerator.CHUNK_SIZE - chunk
		if absi(offset.x) > 2 or absi(offset.y) > 2:
			continue
		_request_floor(wanted, id, selected if selected_door == id else 1)
		_request_floor(wanted, id, 1)
		for n in range(3, int(lifts[id]) + 1, 3):
			_request_floor(wanted, id, n)
	world.preparation.request(TYPE_VECTOR4I, wanted)

func _activate_room(id: int, level: int) -> String:
	var token := room_key(id, level)
	var source := "复用"
	var room: Dictionary
	if _rooms.has(token):
		room = _rooms[token]
		_rooms.erase(token)
	else:
		var prepared = world.preparation.take(token)
		source = "预取" if prepared != null else "现场"
		room = prepared if prepared != null else world.preparation.cave_room(world.generator.seed_value, token)
		var canvas := Node2D.new()
		canvas.show_behind_parent = true
		canvas.draw.connect(Art.terrain.bind(canvas, room.layout, id))
		add_child(canvas)
		room.ground = canvas
	_rooms[token] = room
	if _rooms.size() > ROOM_LIMIT:
		var oldest: Vector4i = _rooms.keys()[0]
		_rooms[oldest].ground.queue_free()
		_rooms.erase(oldest)
	layout = room.layout
	paths = room.paths
	ground = room.ground
	ground.show()
	var wanted: Array[Vector4i] = []
	_request_floor(wanted, id, level + 1)
	_request_floor(wanted, id, level - 1)
	world.preparation.request(TYPE_VECTOR4I, wanted)
	return source

func setup(data: Dictionary) -> void:
	cycle=(TimeManager.day-1)/3
	lifts=data.get("lifts",[1,1,1]).duplicate()
	cleared=data.get("cleared",[false,false,false]).duplicate()
	states=data.get("states",{}).duplicate(true) if int(data.get("cycle",-1))==cycle else {}
	for pair in data.get("entrances",[]):
		entrances.append(Vector2i(pair[0],pair[1]))
	if entrances.is_empty():
		entrances=Sites.choose(world)
	surface=Node2D.new()
	surface.y_sort_enabled=true
	world.ysort_root.add_child(surface)
	for i in entrances.size():
		var p: Vector2i=entrances[i]
		Sites.reserve(world,p)
		var arch := Node2D.new()
		arch.position=world.tile_to_world_center(p)
		arch.draw.connect(Art.mouth.bind(arch,i))
		surface.add_child(arch)
	_spawn_surface()

func _spawn_surface() -> void:
	for i in entrances.size():
		_guard(surface,entrances[i]+Vector2i(1,2),0,"surface%d"%i,states)

func _guard(parent: Node2D,p: Vector2i,level: int,key: String,record: Dictionary) -> void:
	if int(record.get(key, 1)) <= 0:
		return
	var mob := Guard.new()
	mob.level=level
	mob.max_hp=Layout.HEALTH[level]
	if level > 0 and layout.enemies.has(p):
		mob.configure_species(layout.enemies[p])
	mob.hp=int(record.get(key, mob.max_hp))
	mob.position=world.tile_to_world_center(p)
	mob.changed.connect(func(value):
		record[key]=value
		if level>0 and value<=0:
			monsters.erase(mob)
			_check_gate())
	parent.add_child(mob)
	if level>0:
		monsters.append(mob)

func snapshot() -> Dictionary:
	if active:
		state.drops=DroppedItem.snapshot_all(actors)
	var data := {"cycle":cycle,"lifts":lifts,"cleared":cleared,"states":states,"active_id":active_id,
		"depth":depth,"return_pos":[return_pos.x,return_pos.y],"entrances":[]}
	for p in entrances:
		data.entrances.append([p.x,p.y])
	return data.duplicate(true)

func _process(_delta: float) -> void:
	if not GameManager.in_game or not is_instance_valid(surface):
		return
	surface.visible=not world.in_interior
	if active and not warned and TimeManager.day%3==0 and TimeManager.time_of_day>=0.9:
		warned=true
		_notice("矿壁在震动！天亮时矿洞会重塑，请收好掉落物。")

func new_day(day: int) -> void:
	var next := (day-1)/3
	if next==cycle:
		return
	if active:
		leave()
		world.player.survival.invulnerable_left=5.0
	cycle=next
	_reset_rooms()
	warned=false
	states.clear()
	for child in surface.get_children():
		if child is Guard:
			surface.remove_child(child)
			child.queue_free()
	_spawn_surface()
	if not world.on_expedition and not world.in_interior:
		prepare_nearby(world.world_to_tile(world.player.global_position) / WorldGenerator.CHUNK_SIZE)
	_notice("矿脉已重塑，升降机仍可使用。")

func _clear_room() -> void:
	ground.hide()
	world.forage.reset()
	effects.reset()
	gate_lamp = null
	task_lamps.clear()
	state.drops=DroppedItem.snapshot_all(actors)
	monsters.clear()
	for child in actors.get_children():
		if child!=world.player:
			actors.remove_child(child)
			child.queue_free()

func _detach() -> void:
	_clear_room()
	active_id=-1
	depth=0
	layout=null
	state={}
	world.ysort_root.process_mode=Node.PROCESS_MODE_INHERIT
	world.ysort_root.show()
	world.player.reparent(world.ysort_root)
	world.atmosphere.show()
	world.terrain_root.show()
	queue_redraw()

func _relocate(pos: Vector2) -> void:
	var hero = world.player
	hero.reset_motion()
	world.overlay_root.reset()
	hero.global_position=world.safe_standing_position(pos)
	hero._camera.configure(Vector2i.ONE*layout.width if active else Vector2i.ZERO)
	hero._camera.reset_smoothing()
	hero._camera.force_update_scroll()
	world.ambient_modulate.color=world._get_effective_ambient()
	queue_redraw()

func leave() -> void:
	if not active:
		return
	_detach()
	_relocate(return_pos)
	world.chunk_stream.update_active_chunks(true)
	EventBus.interior_changed.emit(false)

func enter(id: int,level: int,pos:=Vector2.ZERO,ascending:=false) -> void:
	if world.mountain.active or id<0 or id>=entrances.size() or level<1 or level>10 or world.in_interior:
		return
	var start_us := Time.get_ticks_usec()
	if active:
		if id!=active_id:
			return
		_clear_room()
	else:
		return_pos=world.player.global_position
		world.ranch.cancel_summon()
		world.chunk_stream.suspend_attacks()
		world.player.reparent(actors)
		world.ysort_root.hide()
		world.ysort_root.process_mode=Node.PROCESS_MODE_DISABLED
		world.terrain_root.hide()
		world.atmosphere.hide()
	active_id=id
	depth=level
	var key := "%d:%d"%[id,level]
	if not states.has(key):
		states[key]={"layout_version":Layout.VERSION,"rocks":{},"done":{},"digs":0,"open":false,"claimed":false,"drops":[]}
	state=states[key]
	var source := _activate_room(id, level)
	if _sluice_raised():
		layout.raise_bridge()
		for tile in layout.flooded:
			paths.set_point_solid(tile, false)
	for p in layout.props.keys():
		if state.rocks.has(str(p)):
			var health := int(state.rocks[str(p)])
			if health<=0:
				layout.props.erase(p)
				if layout.tiles.get(p) == "floor":
					paths.set_point_solid(p, false)
			else:
				layout.props[p].hp=health
	if state.has("ladder"):
		layout.gate=Vector2i(state.ladder[0],state.ladder[1])
	for p in layout.guards:
		_guard(actors,p,depth,str(p),state)
	for drop in state.drops:
		DroppedItem.restore(actors,drop)
	if depth in [3,6,9] and depth>int(lifts[id]):
		lifts[id]=depth
		_notice("升降机已接通 B%d，重塑后仍可直达。"%depth)
	var spawn := world.tile_to_world_center(layout.gate if ascending else layout.entry)
	if not ascending:
		spawn+=spawn.direction_to(world.tile_to_world_center(layout.gate))*42
	_relocate(pos if pos!=Vector2.ZERO else spawn)
	Art.illuminate(self)
	world.forage.in_cave(self)
	effects.enter()
	EventBus.interior_changed.emit(true)
	world.preparation.record_transition("矿洞", source, start_us)

func ambient() -> Color:
	var light: float=[0.78,0.75,0.68,0.65,0.62,0.57,0.52,0.48,0.44,0.40][depth-1]
	return Color(0.88,0.93,1.0)*light+Color(0,0,0,1.0-light)

func title() -> String:
	return "%s  B%d · %s"%[Layout.NAMES[active_id],depth,Layout.TYPES[layout.theme]]

func _notice(message: String) -> void:
	EventBus.toast_requested.emit(message,Color("#96f2ec"))

func _complete_task(p: Vector2i) -> void:
	var raise_bridge: bool = layout.tasks[p] == "sluice" and not _sluice_raised()
	state.done[str(p)]=true
	if task_lamps.has(p):
		task_lamps[p].queue_free()
		task_lamps.erase(p)
	if raise_bridge:
		layout.raise_bridge()
		for tile in layout.flooded:
			paths.set_point_solid(tile, false)
		ground.queue_redraw()
		EventBus.minimap_terrain_changed.emit()
		effects.refresh_water()
		_notice("水闸落下，中央栈桥已浮出水面！")

func _sluice_raised() -> bool:
	for p in layout.tasks:
		if layout.tasks[p] == "sluice" and state.done.has(str(p)):
			return true
	return false

func next_bell() -> int:
	for i in layout.bells.size():
		if not state.done.has(str(layout.bells[i])):
			return i
	return -1

func task_hint(p: Vector2i) -> String:
	var kind: String = layout.tasks[p]
	if kind == "chime":
		var index := layout.bells.find(p)
		if index != next_bell():
			return "石钟「%s」 · 先敲响「%s」" % [Layout.BELLS[index], Layout.BELLS[next_bell()]]
		return "[E] 敲响石钟「%s」" % Layout.BELLS[index]
	if kind == "shard":
		return "[左键] 用镐击碎封印紫晶"
	return "[E] " + Layout.TASKS[kind]

func passage_name() -> String:
	if depth == 10:
		return "深渊祭坛"
	return Layout.EXITS[layout.passage] if layout.modern else "下行梯"

func gate_hint() -> String:
	if not state.open:
		return _remaining()
	if depth == 10:
		return "[E] 返回地面" if state.claimed else "[E] 打开深渊宝箱"
	var label := "[E] %s下至 B%d" % [passage_name(), depth+1]
	if not layout.modern:
		return label
	var bonus: String = {"cart":"疾行 45 秒","ferry":"恢复 24 生命和 15 饱食","portal":"探矿 24 秒","shaft":"探矿 24 秒"}[layout.passage]
	return "%s   [Shift+E] 消耗 1 晶片，%s" % [label,bonus]

func _descend() -> void:
	var powered := layout.modern and Input.is_key_pressed(KEY_SHIFT)
	if powered and not GameManager.remove_item("echo_shard", 1):
		_notice("背包里需要 1 枚回声晶片。松开 Shift，按 E 即可下行。")
		return
	var passage := layout.passage
	SfxManager.play({"cart":"mine","ferry":"water","portal":"intro_chime","shaft":"charge_ready"}[passage])
	enter(active_id, depth + 1)
	if not powered:
		return
	match passage:
		"cart":
			GameManager.apply_food_buff("speed",45.0)
			_notice("矿车乘风 · 移速提升 45 秒")
		"ferry":
			GameManager.modify_stats(24,15)
			_notice("暗河甘泉 · 恢复 24 生命、15 饱食")
		_:
			effects.resonate(world.player.position,24.0)
			_notice("回声引路 · 本层矿脉显形 24 秒")

func rock_hit(p: Vector2i,prop: Dictionary) -> void:
	state.rocks[str(p)]=prop.hp
	for mob in monsters:
		if mob.position.distance_to(world.player.position)<280:
			mob._provoked=true
	if prop.hp>0:
		queue_redraw()
		return
	layout.props.erase(p)
	paths.set_point_solid(p,false)
	if layout.geodes.has(p):
		var at := world.tile_to_world_center(p)
		world.spawn_dropped_item(at,"echo_shard",1,false)
		effects.resonate(at)
		world.overlay_root.impact(at,Vector2.UP,"resonance",true)
		SfxManager.play("intro_chime",0.06,-6.0)
		_notice("回声晶片共鸣 · 小地图标出矿脉 12 秒")
	if prop.type=="rock" and "dig" in layout.quests and not state.open:
		state.digs+=1
		if state.digs>=layout.threshold:
			layout.gate=p
			state.ladder=[p.x,p.y]
			if is_instance_valid(gate_lamp):
				gate_lamp.position=world.tile_to_world_center(p)
	if layout.tasks.get(p)=="shard":
		_complete_task(p)
	_check_gate()
	queue_redraw()

func _remaining() -> String:
	var parts := PackedStringArray()
	for q in layout.quests:
		if q=="dig":
			if state.digs<layout.threshold:
				parts.append("开凿吊井 · 敲碎普通石 %d/%d"%[state.digs, layout.threshold] if layout.modern else "挖普通石找通道 · 已挖 %d 块"%state.digs)
		elif q=="hunt":
			if monsters.size()>0:
				parts.append("清除洞中魔物 · 剩 %d"%monsters.size())
		else:
			var total := 0
			var done := 0
			for p in layout.tasks:
				if layout.tasks[p]==q:
					total+=1
					if state.done.has(str(p)):
						done+=1
			if done<total:
				var verb: String=Layout.TASKS[q]
				if q == "chime":
					verb = "敲响石钟「%s」" % Layout.BELLS[next_bell()]
				parts.append("%s %d/%d"%[verb,done,total])
	return " · ".join(parts)

func _check_gate() -> void:
	if state.open or not _remaining().is_empty():
		return
	state.open=true
	if is_instance_valid(gate_lamp):
		gate_lamp.enabled=true
	world.overlay_root.impact(world.tile_to_world_center(layout.gate),Vector2.UP,"lantern",true)
	SfxManager.play("charge_ready",0.07,-4.0)
	effects.open_passage()
	_notice("封印已解除，去中央领取宝藏！" if depth==10 else "%s已就绪 · 前往小地图的金色标记。"%passage_name())
	queue_redraw()

func _near(p: Vector2i) -> bool:
	return world.player.global_position.distance_to(world.tile_to_world_center(p))<=68.0

func _door() -> int:
	for i in entrances.size():
		if _near(entrances[i]):
			if selected_door!=i:
				selected_door=i
				selected=1
			return i
	return -1

func _task():
	var nearest = null
	var best := 62.0
	for p in layout.tasks:
		if state.done.has(str(p)) or layout.tasks[p]=="shard":
			continue
		var dist := world.player.global_position.distance_to(world.tile_to_world_center(p))
		if dist<best:
			nearest=p
			best=dist
	return nearest

func hint() -> String:
	if world.in_interior or world.ranch.flying:
		return ""
	if not active:
		var id := _door()
		if id<0:
			selected=1
			return ""
		return "[E] %s · B%d%s"%[Layout.NAMES[id],selected,"   [Ctrl+E] 切换升降机楼层" if lifts[id]>1 else ""]
	if _near(layout.entry):
		return "[E] 返回地面" if depth==1 else "[E] 上一层    [Shift+E] 返回地面"
	var task = _task()
	if task!=null:
		return task_hint(task)
	var nearby := world.forage.hint()
	if not nearby.is_empty() and not (state.open and _near(layout.gate)):
		return nearby
	if not (state.open and _near(layout.gate)):
		var p := world.world_to_tile(world.player.get_global_mouse_position())
		if layout.geodes.has(p) and layout.props.has(p) and _near(p):
			return "[左键] 用镐敲碎青色晶簇，探明矿脉 12 秒"
	if not state.open:
		return _remaining()
	if _near(layout.gate):
		return gate_hint()
	return "沿青色标记返回" if state.claimed else ("前往金色宝箱" if depth==10 else "沿金色标记寻找"+passage_name())

func interact() -> bool:
	if world.in_interior:
		return false
	if not active:
		var id := _door()
		if id<0:
			return false
		if world.ranch.riding!="":
			_notice("请先下坐骑。")
		elif Input.is_key_pressed(KEY_CTRL):
			selected=3 if selected==1 else selected+3
			if selected>lifts[id]:
				selected=1
		else:
			enter(id,selected)
			selected=1
		return true
	if _near(layout.entry):
		if depth==1 or Input.is_key_pressed(KEY_SHIFT):
			leave()
		else:
			enter(active_id,depth-1,Vector2.ZERO,true)
		return true
	var task = _task()
	if task!=null:
		if layout.tasks[task] == "chime" and layout.bells.find(task) != next_bell():
			SfxManager.play("error")
			_notice(task_hint(task))
			return true
		_complete_task(task)
		var at:=world.tile_to_world_center(task)
		world.player.motion.play("pick",world.player.position.direction_to(at),0.28)
		world.overlay_root.impact(at-Vector2(0,8),Vector2.UP,"resonance",true)
		match layout.tasks[task]:
			"chime": SfxManager.play("stone_bell_%d"%layout.bells.find(task), 0.0)
			"sluice": SfxManager.play("water")
			"rune": SfxManager.play("charge_ready")
			_: SfxManager.play("mine")
		_check_gate()
		queue_redraw()
		return true
	if _near(layout.gate) and state.open:
		if depth<10:
			_descend()
		elif state.claimed:
			leave()
		else:
			state.claimed=true
			SfxManager.play("chest_open")
			var amount := 500 if cleared[active_id] else 1500
			if not cleared[active_id] or not world.voyage.entries.has("deep"):
				GameManager.bag.add_or_drop("deep_relic",1)
				EventBus.inventory_changed.emit()
			world.voyage.remember("deep")
			cleared[active_id]=true
			GameManager.add_gold(amount)
			_notice("深渊宝箱 · 获得 %d 金币"%amount)
			queue_redraw()
		return true
	return world.forage.interact()

func _draw() -> void:
	if active:
		Art.paint(self)
