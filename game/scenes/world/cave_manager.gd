extends Node2D
## 地表只保留洞口。地下按种子重建一层，存档只记录和初始状态不同的内容。
const Layout := preload("res://scripts/cave_generator.gd")
const Sites := preload("res://scripts/mine_sites.gd")
const Guard := preload("res://scenes/entities/crystal_guard.gd")
const Art := preload("res://scenes/world/cave_art.gd")
var world: MainWorld
var paths := AStarGrid2D.new()
var ground := Node2D.new()
var actors := Node2D.new()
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
	ground.show_behind_parent=true
	add_child(ground)
	ground.draw.connect(func():
		if active:
			Art.terrain(ground,layout,active_id))
	actors.z_as_relative=false
	actors.y_sort_enabled=true
	add_child(actors)

func reset() -> void:
	if active:
		_detach()
	selected=1
	selected_door=-1
	entrances.clear()
	monsters.clear()
	warned=false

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
	var hp := int(record.get(key,Layout.HEALTH[level]))
	if hp<=0:
		return
	var mob := Guard.new()
	mob.level=level
	mob.hp=hp
	mob.max_hp=Layout.HEALTH[level]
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
	warned=false
	states.clear()
	for child in surface.get_children():
		if child is Guard:
			surface.remove_child(child)
			child.queue_free()
	_spawn_surface()
	_notice("矿脉已重塑，升降机仍可使用。")

func _clear_room() -> void:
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
	ground.queue_redraw()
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
	if active:
		if id!=active_id:
			return
		_clear_room()
	else:
		return_pos=world.player.global_position
		world.ranch.cancel_summon()
		world.player.reparent(actors)
		world.ysort_root.hide()
		world.ysort_root.process_mode=Node.PROCESS_MODE_DISABLED
		world.terrain_root.hide()
		world.atmosphere.hide()
	active_id=id
	depth=level
	layout=Layout.new()
	layout.generate(world.generator.seed_value,id,depth,cycle)
	var key := "%d:%d"%[id,level]
	if not states.has(key):
		states[key]={"rocks":{},"done":{},"digs":0,"open":false,"claimed":false,"drops":[]}
	state=states[key]
	for p in layout.props.keys():
		if state.rocks.has(str(p)):
			var health := int(state.rocks[str(p)])
			if health<=0:
				layout.props.erase(p)
			else:
				layout.props[p].hp=health
	if state.has("ladder"):
		layout.gate=Vector2i(state.ladder[0],state.ladder[1])
	paths.region=Rect2i(0,0,layout.width,layout.width)
	paths.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	paths.update()
	paths.fill_solid_region(paths.region,true)
	for p in layout.tiles:
		if layout.tiles[p]=="floor" and not layout.props.has(p):
			paths.set_point_solid(p,false)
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
	ground.queue_redraw()
	Art.illuminate(self)
	EventBus.interior_changed.emit(true)

func ambient() -> Color:
	var light: float=[0.78,0.75,0.68,0.65,0.62,0.57,0.52,0.48,0.44,0.40][depth-1]
	return Color(0.88,0.93,1.0)*light+Color(0,0,0,1.0-light)

func title() -> String:
	return "%s  B%d · %s"%[Layout.NAMES[active_id],depth,Layout.TYPES[layout.theme]]

func _notice(message: String) -> void:
	EventBus.toast_requested.emit(message,Color("#96f2ec"))

func rock_hit(p: Vector2i,prop: Dictionary) -> void:
	state.rocks[str(p)]=prop.hp
	for mob in monsters:
		if mob.position.distance_to(world.player.position)<280:
			mob._provoked=true
	if prop.hp>0:
		return
	layout.props.erase(p)
	paths.set_point_solid(p,false)
	if prop.type=="rock" and "dig" in layout.quests and not state.open:
		state.digs+=1
		if state.digs>=layout.threshold:
			layout.gate=p
			state.ladder=[p.x,p.y]
	if layout.tasks.get(p)=="shard":
		state.done[str(p)]=true
	_check_gate()
	queue_redraw()

func _remaining() -> String:
	var parts := PackedStringArray()
	for q in layout.quests:
		if q=="dig":
			if state.digs<layout.threshold:
				parts.append("挖普通石找通道 · 已挖 %d 块（最多 15 块）"%state.digs)
		elif q=="hunt":
			if monsters.size()>0:
				parts.append("消灭晶岩守卫 剩%d"%monsters.size())
		else:
			var total := 0
			var done := 0
			for p in layout.tasks:
				if layout.tasks[p]==q:
					total+=1
					if state.done.has(str(p)):
						done+=1
			if done<total:
				var verb: String={"gear":"收集齿轮","rune":"点亮符文","shard":"敲碎紫晶石"}[q]
				parts.append("%s %d/%d"%[verb,done,total])
	return " · ".join(parts)

func _check_gate() -> void:
	if state.open or not _remaining().is_empty():
		return
	state.open=true
	_notice("封印已解除，去中央领取宝藏！" if depth==10 else "通道已开启，前往小地图的金色标记。")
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
		return "[E] 点亮符文" if layout.tasks[task]=="rune" else "[E] 拾取齿轮"
	if not state.open:
		return _remaining()
	if _near(layout.gate):
		if depth==10:
			return "[E] 返回地面" if state.claimed else "[E] 打开深渊宝箱"
		return "[E] 下至 B%d"%(depth+1)
	return "沿青色标记返回" if state.claimed else ("前往金色宝箱" if depth==10 else "沿金色标记下行")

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
		state.done[str(task)]=true
		SfxManager.play("mine")
		_check_gate()
		queue_redraw()
		return true
	if _near(layout.gate) and state.open:
		if depth<10:
			enter(active_id,depth+1)
		elif state.claimed:
			leave()
		else:
			state.claimed=true
			SfxManager.play("chest_open")
			var amount := 500 if cleared[active_id] else 1500
			cleared[active_id]=true
			GameManager.add_gold(amount)
			_notice("深渊宝箱 · 获得 %d 金币"%amount)
			queue_redraw()
		return true
	return false

func _draw() -> void:
	if active:
		Art.paint(self)
