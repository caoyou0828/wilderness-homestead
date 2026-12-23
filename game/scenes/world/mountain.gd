extends Node2D
## 三段山道共用世界时间，树、妖和掉落物分别按山段保存。
const Art := preload("res://scenes/world/mountain_art.gd")
const Beast := preload("res://scenes/entities/ridge_beast.gd")
const AMBUSHES := [[75,57,39,22],[92,78,62,48,34,20],[]]
const Ridge := preload("res://scripts/ridge_layout.gd")
const LENGTHS := Ridge.LENGTHS
const OLD_LENGTHS := [50,56,31]
const Spirit := preload("res://scenes/entities/tree_spirit.gd")
const Animal := preload("res://scenes/entities/creature.gd")
const Outlook := preload("res://scenes/world/outlook.gd")
const TOP := Ridge.TOP
const NEST := Vector2i(18,10)
const LEVELS := ["南麓松径","紫岚山腰","云海之巅"]
const GATES := [Vector2i(21,8),Vector2i(23,8)]
var world: MainWorld
var level := 0
var active: bool:
	get: return level>0
var trailhead := Vector2i(-99,-99)
var return_pos := Vector2.ZERO
var actors := Node2D.new()
var ground := {}
var props := {}
var trees := {}
var patrols:=[]
var bottom: Vector2i
var history := {}
var state := {}
var egg_day := 0
var _vista_buff_day := 0
var nest: Node2D
var marker: Node2D
var sky := Node2D.new()
var _gate_lamps:Array[PointLight2D]=[]
var weather := preload("res://scenes/world/mountain_weather.gd").new()
var sea := ColorRect.new()
var _slopes := {}
var _route: Ridge
var rockface:=ColorRect.new()
var mist := ColorRect.new()
var lookout := Outlook.new()
var magic := preload("res://scenes/world/mountain_magic.gd").new()
var routes := preload("res://scenes/ui/mountain_routes.gd").new()
var paths := AStarGrid2D.new()

func _ready() -> void:
	hide()
	z_index=-6
	actors.z_as_relative=false
	actors.y_sort_enabled=true
	add_child(actors)
	for direction in [-1,1]:
		var lamp:=PointLight2D.new()
		lamp.texture=ArtDB.get_light_texture()
		lamp.texture_scale=1.14
		lamp.color=Color("#ffb55f")
		lamp.energy=0.0
		_gate_lamps.append(lamp)
		add_child(lamp)
	sky.show_behind_parent=true
	add_child(sky)
	sky.draw.connect(func():
		if active:
			Art.skyline(sky,level))
	sea.show_behind_parent=true
	sea.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var under:=ShaderMaterial.new()
	under.shader=preload("res://scenes/world/cloud_sea.gdshader")
	under.set_shader_parameter("vista",true)
	sea.material=under
	add_child(sea)
	rockface.show_behind_parent=true
	rockface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var wall:=ShaderMaterial.new()
	wall.shader=preload("res://scenes/world/mountain_flank.gdshader")
	rockface.material=wall
	add_child(rockface)
	mist.z_index=14
	mist.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://scenes/world/cloud_sea.gdshader")
	mist.material=mat
	add_child(mist)
	weather.mountain=self
	add_child(weather)
	add_child(lookout)
	magic.mountain=self
	add_child(routes)
	routes.chosen.connect(_travel)

var _sky_phase := ""
var _lamp_time := 0.0

func _process(_dt: float) -> void:
	if is_instance_valid(marker):
		marker.visible=not world.in_interior
	if not active:
		return
	# 山道急弯处，面前的松冠渐隐，避免遮住角色和攻击预警（仅检测视野附近松树以节省开销）。
	var ppos := world.player.position
	for p in trees:
		var tree: Node2D=trees[p]
		var offset:=tree.position-ppos
		if absf(offset.x) > 440.0 or absf(offset.y) > 360.0:
			if tree.modulate.a < 0.999:
				tree.modulate.a = 1.0
			continue
		var hidden:=absf(offset.x)<37 and offset.y>=0 and offset.y<(145 if p in GATES else 106)
		if not hidden and offset.length_squared()<420*420:
			for beast in patrols:
				if not beast.chasing:
					continue
				var cover: Vector2=tree.position-beast.position
				if absf(cover.x)<42 and cover.y>=0 and cover.y<105:
					hidden=true
					break
		tree.modulate.a=move_toward(tree.modulate.a,0.33 if hidden else 1.0,_dt*5.0)
	var view:=get_viewport_rect().size
	var ctrans:=get_canvas_transform()
	var trans:=ctrans.affine_inverse()
	sky.transform=trans.scaled_local(view/Vector2(640,360))
	mist.position=trans.origin
	mist.size=view*trans.get_scale()
	var mist_mat := mist.material as ShaderMaterial
	if level >= 2:
		var holes := world.forage.mist_clear_uniforms(ctrans, view)
		mist_mat.set_shader_parameter("lantern_a", holes[0])
		mist_mat.set_shader_parameter("lantern_b", holes[1])
	else:
		mist_mat.set_shader_parameter("lantern_a", Vector4.ZERO)
		mist_mat.set_shader_parameter("lantern_b", Vector4.ZERO)
	sea.size=mist.size
	sea.position=mist.position
	var night:=TimeManager.night_weight()
	_lamp_time+=_dt
	for i in 2:
		var lamp:=_gate_lamps[i]
		var sign_x:=i*2-1
		lamp.position=world.tile_to_world_center(TOP)+(Vector2(sign_x*116,-56) if level==3 else Vector2(sign_x*56,-48))
		lamp.energy=(.16+night*.94)*(.96+sin(_lamp_time*2.7+i)*.04)
	sea.modulate=Color.WHITE.lerp(Color("#5d6494"),night)
	mist.modulate=sea.modulate
	if _sky_phase!=TimeManager.get_phase():
		_sky_phase=TimeManager.get_phase()
		sky.queue_redraw()
	sky.modulate=Color.WHITE.lerp(Color("#c8d4fb"),night)
	weather.advance(_dt)

func setup(data: Dictionary) -> void:
	_slopes.clear()
	_route = null
	paths = AStarGrid2D.new()
	rockface.material.set_shader_parameter("slices", null)
	history=data.get("history",{}).duplicate(true)
	magic.restore(data)
	if not data.has("route_version"):
		for key in history:
			var old: Dictionary=history[key]
			for drop in old.drops:
				var point:=_remap(Vector2(drop.pos[0],drop.pos[1]),int(key))
				drop.pos=[point.x,point.y]
			var relocated:={}
			for cell in old.hp:
				var pair:=String(cell).trim_prefix("(").trim_suffix(")").split(",")
				if pair.size()==2:
					var tile:=Vector2i(int(pair[0]),int(pair[1]))
					var mapped:=_remap(world.tile_to_world_center(tile),int(key))
					relocated[str(world.world_to_tile(mapped))]=old.hp[cell]
			old.hp=relocated
	egg_day=int(data.get("egg_day",0))
	var outside: Array=data.get("outside",[0,0])
	return_pos=Vector2(outside[0],outside[1])
	var base := Vector2i(192,202) if world.generator.island!=null else world.generator.home+Vector2i(0,-17)
	# 旧档在山门处可能已有建筑。优先沿山脚寻找空位。
	trailhead=base
	for i in 100:
		var p:=base+Vector2i((i%11+1)/2*(1 if (i%11)%2==0 else -1),i/11)
		if world.get_tile_type(p.x,p.y) in MainWorld.SOLID_TERRAIN or not world.get_structure_info_at(p.x,p.y).is_empty() or not world.get_crop_at(p.x,p.y).is_empty():
			continue
		if world.caves.entrances.any(func(v): return p.distance_to(v)<4) or not world.is_circle_walkable(world.tile_to_world_center(p+Vector2i.DOWN),8.5):
			continue
		trailhead=p
		break
	var sp:=world.split_tile(trailhead.x,trailhead.y)
	world.chunk_stream.erase_prop(world.chunk_stream.ensure_chunk(sp[0],sp[1]), "%d,%d"%[sp[2],sp[3]])
	marker=Node2D.new()
	marker.position=world.tile_to_world_center(trailhead)
	marker.draw.connect(Art.arch.bind(marker))
	world.ysort_root.add_child(marker)

func title() -> String:
	return "中央云巅 · "+LEVELS[level-1]

func snapshot() -> Dictionary:
	if active:
		for child in actors.get_children():
			if child.has_meta("animal"):
				_save_animal(child,state,child.get_meta("animal"))
		state.drops=DroppedItem.snapshot_all(actors)
	return {"magic_rank":magic.rank,"charm":[magic.drop.x,magic.drop.y],"route_version":2,"level":level,"history":history.duplicate(true),"egg_day":egg_day,"outside":[return_pos.x,return_pos.y]}

func _clear() -> void:
	world.forage.reset()
	weather.clear_tracks()
	state.drops=DroppedItem.snapshot_all(actors)
	for child in actors.get_children():
		if child!=world.player:
			actors.remove_child(child)
			child.queue_free()
	patrols.clear()
	trees.clear()
	ground = {}
	props.clear()

func reset() -> void:
	routes.close()
	if active:
		lookout.close()
		_clear()
		level=0
		hide()
		world.ysort_root.process_mode=PROCESS_MODE_INHERIT
		world.ysort_root.show()
		world.player.reparent(world.ysort_root)
		world.terrain_root.show()
		world.atmosphere.show()

func _place(pos: Vector2) -> void:
	var hero=world.player
	world.overlay_root.reset()
	hero.reset_motion()
	hero.position=world.safe_standing_position(pos)
	hero._camera.configure(Vector2i(46,bottom.y+7) if active else Vector2i.ZERO)
	hero._camera.reset_smoothing()
	hero._camera.force_update_scroll()
	world.ambient_modulate.color=world._get_effective_ambient()
	EventBus.interior_changed.emit(active)
	_process(0.0)

func leave() -> void:
	if not active:
		return
	reset()
	_place(return_pos)
	world.chunk_stream.update_active_chunks(true)

func highest_unlocked() -> int:
	if not cleared(1) or magic.rank<1:
		return 1
	return 3 if cleared(2) and magic.rank>=2 else 2

func _travel(n: int) -> void:
	if active or not _near(trailhead) or n>highest_unlocked():
		return
	if n==1:
		enter(1)
	else:
		magic.warp(n)

func complete_warp(n: int) -> void:
	if n==0:
		leave()
		_notice("已返回中央云巅山门。")
		return
	# 山顶捷径落在巨巢和望云台之间，不必再走山顶步道。
	var landing:=world.tile_to_world_center(TOP+Vector2i(-2,3)) if n==3 else Vector2.ZERO
	enter(n,landing)

func quick_return() -> void:
	if level<2 or GameManager.ui_modal_open or TimeManager.paused:
		return
	magic.warp(0)

func enter(next: int,pos:=Vector2.ZERO) -> void:
	if next<1 or next>3 or world.caves.active or world.in_interior or world.ranch.riding!="":
		return
	if next>highest_unlocked():
		return
	var start_us := Time.get_ticks_usec()
	var descending:=level>next
	if active:
		_clear()
	else:
		return_pos=world.player.position
		world.ranch.cancel_summon()
		world.chunk_stream.suspend_attacks()
		world.player.reparent(actors)
		world.ysort_root.hide()
		world.ysort_root.process_mode=PROCESS_MODE_DISABLED
		world.terrain_root.hide()
		world.atmosphere.hide()
	level=next
	show()
	if not history.has(str(level)):
		history[str(level)]={"hp":{},"spirits":[-1,-1],"drops":[],"animals":{}}
	state=history[str(level)]
	var source := _build()
	_prepare_routes(true)
	world.forage.on_mountain(self)
	for drop in state.drops:
		var safe:=world.safe_standing_position(Vector2(drop.pos[0],drop.pos[1]))
		drop.pos=[safe.x,safe.y]
		DroppedItem.restore(actors,drop)
	mist.material.set_shader_parameter("altitude",float(level))
	sea.material.set_shader_parameter("altitude",float(level))
	sky.queue_redraw()
	queue_redraw()
	_place(pos if pos!=Vector2.ZERO else world.tile_to_world_center(TOP+Vector2i.DOWN*2 if descending else bottom+Vector2i.UP))
	_notice(title())
	world.preparation.record_transition("山道", source, start_us)

# 保留旧路线中的相对高度和横向偏移，两个关口、巨巢坐标不变。
func _remap(pos: Vector2,n: int) -> Vector2:
	var y:=pos.y/32.0-.5
	if y<=12:
		return pos
	var t:=clampf((y-12)/(OLD_LENGTHS[n-1]-16.0),0,1)
	var old_x: float=22.0+sin(t*TAU*(1 if n==3 else 2))*[8.0,-9.0,5.0][n-1]
	var new_y: float=y+t*(LENGTHS[n-1]-OLD_LENGTHS[n-1])
	return pos+Vector2(Ridge.center_at(new_y,n)-old_x,new_y-y)*32

func center(y: float) -> float:
	return Ridge.center_at(y, level)

func section(y: float) -> Vector4:
	return _route.section(y)

func on_slope(pos: Vector2, margin: float) -> bool:
	return _route != null and _route.on_slope(pos, margin)

func prepare_nearby(chunk: Vector2i) -> void:
	var offset := trailhead / WorldGenerator.CHUNK_SIZE - chunk
	_prepare_routes(absi(offset.x) <= 2 and absi(offset.y) <= 2)

func _prepare_routes(near_gate: bool) -> void:
	var wanted: Array[int] = []
	if near_gate:
		for n in range(1, LENGTHS.size() + 1):
			if not _slopes.has(n):
				wanted.append(n)
	world.preparation.request(TYPE_INT, wanted)

func _build() -> String:
	var source := "复用"
	if not _slopes.has(level):
		var prepared = world.preparation.take(level)
		source = "预取" if prepared != null else "现场"
		_slopes[level] = prepared if prepared != null else world.preparation.ridge_route(world.generator.seed_value, level)
	_route = _slopes[level]
	bottom = _route.bottom
	ground = _route.ground
	paths = _route.paths
	rockface.position = Vector2(-384, 0)
	rockface.size = Vector2(2240, _route.profile.size() * 2)
	rockface.material.set_shader_parameter("slices", _route.texture())
	rockface.material.set_shader_parameter("extent", rockface.size)
	rockface.material.set_shader_parameter("level", float(level))
	for p in _route.candidates:
		if not props.has(p + Vector2i.UP):
			_tree(p, -1)
	if level<3:
		for i in 2:
			if int(state.spirits[i])<0:
				_tree(GATES[i],i)
	else:
		for p in [Vector2i(16,8),Vector2i(28,9),Vector2i(27,13),Vector2i(17,22)]:
			if ground.has(p):
				_tree(p,-1)
		nest=Node2D.new()
		nest.position=world.tile_to_world_center(NEST)
		nest.draw.connect(func(): Art.egg(nest,TimeManager.day>=egg_day))
		actors.add_child(nest)
	_route.apply_obstacles(props, level == 3 or cleared(level))
	for i in 2:
		if int(state.spirits[i])>0:
			_summon(i)
	for i in (1 if level==3 else 3):
		if int(state.animals.get(str(i),1))<=0:
			continue
		var y:=bottom.y-6-i*int((bottom.y-20)/3)
		var mob:=Animal.new()
		actors.add_child(mob)
		mob.setup("wild_rabbit" if i!=1 else "deer",world.tile_to_world_center(Vector2i(roundi(center(y)),y)))
		mob.hp=int(state.animals.get(str(i),mob.hp))
		mob.set_meta("animal",str(i))
		mob.tree_exiting.connect(_save_animal.bind(mob,state,str(i)))

	_spawn_beasts(TimeManager.day,false)
	return source

func _spawn_beasts(day: int,dawn: bool) -> void:
	var rows: Array=AMBUSHES[level-1]
	for i in rows.size():
		var key:="beast_%d"%i
		var defeated:=int(state.animals.get(key+"_day",-1))
		if defeated>=day or (dawn and defeated<0):
			continue
		var y: int=rows[i]
		var spawn:=world.tile_to_world_center(Vector2i(roundi(center(y)),y))
		if dawn and spawn.distance_to(world.player.position)<320:
			continue
		if defeated>=0:
			state.animals.erase(key)
			state.animals.erase(key+"_day")
		var beast:=Beast.new()
		beast.setup(self,key,spawn,i+1 if level==1 else i+5)
		actors.add_child(beast)
		patrols.append(beast)
		beast.tree_exiting.connect(patrols.erase.bind(beast))

func _save_animal(mob,record: Dictionary,key: String) -> void:
	record.animals[key]=mob.hp

func _tree(p: Vector2i,index: int) -> void:
	var health:=100 if index<0 else (250 if level==1 else 480)
	var hp:=int(state.hp.get(str(p),health))
	if hp<=0:
		return
	props[p]={"type":"tree","hp":hp,"max_hp":health,"index":index}
	var tree:=Node2D.new()
	tree.position=world.tile_to_world_center(p)
	tree.draw.connect(Art.tree.bind(tree,p,level,index))
	actors.add_child(tree)
	trees[p]=tree

func _summon(i: int) -> void:
	var spirit:=Spirit.new()
	spirit.mount=self
	spirit.index=i
	spirit.position=world.tile_to_world_center(GATES[i])
	actors.add_child(spirit)

func walkable(p: Vector2i) -> bool:
	return ground.has(p) and (p.y>TOP.y or level==3 or cleared(level))

func cleared(n: int) -> bool:
	var s: Array=history.get(str(n),{}).get("spirits",[-1,-1])
	return int(s[0])==0 and int(s[1])==0

func crash_tree_near(probe: Vector2, dir: Vector2) -> bool:
	for p in trees:
		var tree: Node2D = trees[p]
		if not is_instance_valid(tree) or tree.position.distance_to(probe) > 25.0:
			continue
		var bend := (1.0 if dir.x >= 0.0 else -1.0) * 0.12
		tree.rotation = bend
		tree.create_tween().tween_property(tree, "rotation", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
		var elder: bool = props.has(p) and int(props[p].index) >= 0
		world.spawn_hit_particles(tree.position - Vector2(0, 34), Color("#cd95ef") if elder else Color("#8ab863"), 12)
		world.overlay_root.impact(tree.position - Vector2(0, 14), dir, "axe", false)
		return true
	return false

func chop(p: Vector2i,tool: String,power: int,tier: int) -> bool:
	if not props.has(p):
		return false
	var prop: Dictionary=props[p]
	var i: int=prop.index
	if tool!="axe" or (i>=0 and tier<(3 if level==1 else 5)):
		_notice("需要斧头" if i<0 else "需要铁斧或更高等级的斧头" if level==1 else "需要钻石神斧")
		return false
	SfxManager.play("chop")
	var at:=world.tile_to_world_center(p)
	world.spawn_hit_particles(at,Color("#cd95ef") if i>=0 else Color("#a6bc72"))
	var tree: Node2D=trees[p]
	var direction:=1.0 if at.x>=world.player.position.x else -1.0
	tree.rotation=direction*0.055
	prop.hp-=power
	state.hp[str(p)]=prop.hp
	EventBus.floating_text_requested.emit(at-Vector2(0,37),"-%d"%power,Color("#ffcf8b"))
	if prop.hp<=0:
		trees.erase(p)
		props.erase(p)
		paths.set_point_solid(p,false)
		if i>=0:
			tree.queue_free()
			world.spawn_hit_particles(at-Vector2(0,45),Color("#e49fff"),18)
			state.spirits[i]=Spirit.HEALTH[level-1]
			_summon(i)
			_notice("古木苏醒了！躲开脚下的缠根。")
		else:
			var fall:=tree.create_tween()
			fall.tween_property(tree,"rotation",direction*1.38,0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fall.parallel().tween_property(tree,"modulate:a",0.0,0.15).set_delay(0.21)
			fall.tween_callback(tree.queue_free)
			world.spawn_dropped_item(at,"wood",3)
			if randf() < 0.65:
				world.spawn_dropped_item(at,"tree_seed",1)
			if level == 2 and randf() < 0.25:
				world.spawn_dropped_item(at,"cloud_herb",1)
	else:
		tree.create_tween().tween_property(tree,"rotation",0.0,0.16)
	return true

func new_day(day: int) -> void:
	if active:
		_spawn_beasts(day,true)
	for tree in trees.values():
		tree.queue_redraw()
	if level==3 and day>=egg_day:
		nest.queue_redraw()

func _near(p: Vector2i,r:=72.0) -> bool:
	return world.player.position.distance_to(world.tile_to_world_center(p))<=r

func hint() -> String:
	if world.in_interior or world.caves.active or world.ranch.flying:
		return ""
	if not active:
		if not _near(trailhead):
			return ""
		return "[E] 选择登山地点 · 已解锁"+LEVELS[highest_unlocked()-1] if highest_unlocked()>1 else "[E] 登上中央云巅"
	if magic.pending() and _can_collect():
		return "[E] 拾取魔法护符"
	if _near(bottom):
		return "[E] 返回岛上" if level==1 else "[E] 下山一段   [Shift+E] 直返岛上"
	var nearby := world.forage.hint()
	if not nearby.is_empty() and not _near(TOP) and not (level==3 and _near(NEST)):
		return nearby
	if level==3:
		if _near(NEST):
			return "[E] 拾取巨隼蛋" if TimeManager.day>=egg_day else "巨巢将在 %d 天后迎来新蛋"%(egg_day-TimeManager.day)
		if _near(TOP):
			return "[E] 远眺雾海外的群岛 · 领悟今日云巅澄明" if _vista_buff_day < TimeManager.day else "[E] 远眺雾海外的群岛"
		return "西北侧有巨巢 · 沿路向北抵达望云台"
	if magic.pending():
		return "拾取浅紫树妖留下的魔法护符 · 小地图紫色标记"
	if cleared(level):
		return "[E] 前往"+LEVELS[level] if _near(TOP) else "封印已解 · 沿山道向上"
	if state.spirits.max()>0:
		return "打败苏醒的树妖 · 留意脚下的缠根"
	return "砍倒山门两侧的古木 · "+("至少需要铁斧" if level==1 else "需要钻石神斧")

func _can_collect() -> bool:
	return world.player.position.distance_to(magic.drop)<=72 or _near(TOP)

func interact() -> bool:
	if magic.phase!=magic.Phase.IDLE:
		return true
	if world.in_interior or world.caves.active or world.ranch.flying:
		return false
	if not active:
		if not _near(trailhead):
			return false
		if world.ranch.riding!="":
			_notice("请先下坐骑再登山。")
		elif highest_unlocked()>1:
			routes.open(highest_unlocked(),LEVELS)
		else:
			enter(1)
	elif magic.pending() and _can_collect():
		magic.collect()
	elif _near(bottom):
		if level==1:
			leave()
		elif Input.is_key_pressed(KEY_SHIFT):
			quick_return()
		else:
			enter(level-1)
	elif level==3 and _near(NEST):
		if TimeManager.day<egg_day:
			_notice(hint())
		elif GameManager.add_item("falcon_egg",1)==0:
			egg_day=TimeManager.day+5
			nest.queue_redraw()
			SfxManager.play("pickup")
			_notice("获得巨隼蛋！带到兽厩孵化 4 天，再喂肉 3 天。")
		else:
			_notice("背包已满，蛋还在巢中。")
	elif _near(TOP):
		if level==3:
			lookout.open()
			world.voyage.remember("peak")
			if _vista_buff_day < TimeManager.day:
				_vista_buff_day = TimeManager.day
				GameManager.modify_stats(20.0, 15.0)
				GameManager.apply_food_buff("speed", 120.0)
				GameManager.apply_food_buff("hunger_save", 120.0)
				SfxManager.play("intro_dawn", 0.03, -2.5)
				EventBus.toast_requested.emit("凭栏远眺云海群岛 · 心旷神怡！恢复 20 生命、15 饱食，获得 120 秒疾步与耐饿保暖！", Color("#b5efff"))
		elif cleared(level):
			enter(level+1)
		else:
			_notice(hint())
	else:
		return world.forage.interact()
	return true

func _notice(message: String) -> void:
	EventBus.toast_requested.emit(message,Color("#f3dcff"))

# 树冠也可点击，仍以树根与角色的实际距离判定能否砍伐。
func aim(cursor: Vector2,limit: float) -> Vector2i:
	for p in GATES:
		if props.has(p) and props[p].index>=0:
			var root:=world.tile_to_world_center(p)
			if root.distance_to(world.player.position)<=limit and Rect2(root-Vector2(32,146),Vector2(64,158)).has_point(cursor):
				return p
	return Vector2i(-1,-1)

func inspect(p: Vector2i) -> Dictionary:
	if not props.has(p):
		return {}
	var t: Dictionary=props[p]
	return {"title":"山松" if t.index<0 else "浅紫封门古木" if level==1 else "森紫封门古木",
		"detail":"耐久 %d / %d  ·  %s"%[t.hp,t.max_hp,"斧头" if t.index<0 else "铁斧及以上" if level==1 else "钻石神斧"],"hp_ratio":float(t.hp)/t.max_hp}

func minimap_terrain(c: Control) -> void:
	var scale_px:=c.size/Vector2(46,bottom.y+5)
	var hillside: Color=[Color("#497964"),Color("#686186"),Color("#97bfde")][level-1]
	for p in ground:
		c.draw_rect(Rect2(Vector2(p)*scale_px,scale_px+Vector2.ONE),Color("#eac482") if ground[p] else hillside)

func minimap_markers(c: Control) -> void:
	var scale_px := c.size/Vector2(46,bottom.y+5)
	world.forage.minimap(c,scale_px)
	for beast in patrols:
		if is_instance_valid(beast) and beast.hp>0 and beast.position.distance_to(world.player.position)<300.0:
			c.draw_circle(beast.position/32*scale_px,2,Color("#ff745e"))
	for p in [TOP,bottom]:
		c.draw_circle((Vector2(p)+Vector2.ONE*0.5)*scale_px,4,Color("#f1aeff") if p==TOP else Color("#78ecfe"))
	if level==3 and TimeManager.day>=egg_day:
		c.draw_circle(Vector2(NEST)*scale_px,3,Color("#ffdf82"))
	if magic.pending():
		c.draw_circle(magic.drop/32*scale_px,4,Color("#b241ff"))
	c.draw_circle(world.player.position/32*scale_px,3,Color.WHITE)

func _draw() -> void:
	if active:
		Art.trail(self)
