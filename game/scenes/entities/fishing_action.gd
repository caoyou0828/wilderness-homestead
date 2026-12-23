extends RefCounted
## Short, interruptible fishing action. Only an actual catch grants an item.
const CAST_TIME := 0.42
const BITE_WINDOW := 1.75
const REEL_TIME := 0.36
var state := ""
var target := Vector2.ZERO
var aim := Vector2.RIGHT
var _timer := 0.0
var _start := Vector2.ZERO
var _biting_after := 0.0
var _bite_window := BITE_WINDOW
const TUG_TIME := 2.55
const BEATS := [0.50,1.27,2.04]
var beats:Array[int]=[0,0,0]
var window:=0.21
var size_mm:=0
var challenge:=false
var _caught := false
var catch_id := "stream_fish"
var _shoal := false
var _catch_amount := 1
var _net := false
var _baited := false
var _slot: Variant
var _zone_name := ""
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func cancel() -> void:
	state = ""
	_caught = false
	_shoal = false
	_catch_amount = 1
	_net = false
	_baited = false
	_slot = null
	challenge=false
	size_mm=0
	beats.fill(0)

func cast_error(world, origin: Vector2, tile: Vector2i) -> String:
	if world.in_interior or world.get_tile_type(tile.x,tile.y)!="water":
		return "朝向河湖、近海或矿洞深潭的水面抛竿。"
	var spot: Vector2 = world.tile_to_world_center(tile)
	var selected = GameManager.get_selected_item()
	var reach := 5.0 if selected == null else float(ItemDB.get_item(selected.id).get("cast_tiles",5))
	if spot.distance_to(origin) > reach*WorldGenerator.TILE_SIZE:
		return "水面太远了，走近些再抛竿。"
	if not world.on_expedition and world.generator.in_fog(spot):
		return "裂雾遮住了鱼漂，向岸边的鱼群抛竿吧。"
	if not world.on_expedition and world.fishery.pots.has(tile):
		return "这格已经放了蟹笼，换一处水面吧。"
	var from: Vector2i = world.world_to_tile(origin)
	for k in range(1,10):
		var t: Vector2i = world.world_to_tile(origin.lerp(spot,k*0.1))
		if t != from and world.get_tile_type(t.x,t.y)!="water" and world.is_tile_blocked(t.x,t.y):
			return "有障碍挡住了鱼线，换个位置试试。"
	return ""

func press(world, player, tile: Vector2i) -> void:
	if state=="tug":
		tap()
		return
	if state=="bite" and challenge:
		state="tug"
		_timer=0.0
		beats.fill(0)
		window=0.25 if GameManager.active_buffs.has("angler") else 0.21
		SfxManager.play("water")
		return
	if state in ["reel","cast"] or _net:
		return
	if state in ["float","bite"]:
		_caught = state=="bite"
		state = "reel"
		_timer = 0.0
		SfxManager.play("water")
		return
	var slot = GameManager.get_selected_item()
	if GameManager.is_tool_broken(slot):
		SfxManager.play("error")
		EventBus.toast_requested.emit("渔具已破损，请先在【铁砧修补台】修补！", Color("#ef5350"))
		return
	var net: bool = slot.id == "cast_net"
	if net:
		tile = world.fishery.net_spot(tile,player.global_position)
		if tile == world.fishery.NO_SPOT:
			EventBus.toast_requested.emit("到地表，在 4 格内成群的鱼影上撒网。鱼群次日回来。",Color("#ffcc80"))
			return
	var reason := cast_error(world, player.global_position, tile)
	if not reason.is_empty():
		EventBus.toast_requested.emit(reason, Color("#ffcc80"))
		return
	_baited = not net and Input.is_key_pressed(KEY_SHIFT)
	if _baited and GameManager.count_item("fish_bait")<1:
		_baited = false
		EventBus.toast_requested.emit("缺少香草鱼饵，松开 Shift 即可普通抛竿。",Color("#ffcc80"))
		return
	_slot = slot
	_bite_window = BITE_WINDOW + float(ItemDB.get_item(slot.id).get("bite_bonus",0)) + (0.45 if _baited else 0.0)
	_net = net
	_start = player.global_position
	target = world.tile_to_world_center(tile)
	aim = _start.direction_to(target)
	player.facing = aim
	state = "cast"
	_caught = false
	_shoal = world.fishery.school(tile)
	_catch_amount = _rng.randi_range(2,4) if net else 1
	_timer = 0.0
	var area: String = world.fishery.zone(tile)
	_zone_name = ItemDB.fisheries.zones[area].name
	catch_id = world.fishery.roll(tile,"net" if net else "rod","fish_bait" if _baited else "")
	_biting_after = 0.44 if net else _rng.randf_range(1.55,3.65)
	if not net:
		if GameManager.active_buffs.has("angler"):
			_biting_after *= 0.7
			_bite_window += 0.8
		if _baited:
			_biting_after *= 0.67
		if _shoal:
			_biting_after *= 0.55
		if area in world.fishery.SEA and not WorldGenerator.Shore.low_tide():
			_biting_after *= 0.80
			# 以下竿时的潮位为准，跨过换潮时刻也保留双鱼奖励。
			if _shoal:
				_catch_amount = 2
	# 涨潮双鱼也先量好两条，以较大的那条决定是否拉锯，入册时沿用这次结果。
	size_mm = 0 if net else world.fishery.best_size(catch_id,_catch_amount)
	challenge = not net and world.fishery.needs_tug(catch_id,size_mm)
	SfxManager.play("swing")

# 每段仅计算一次点击，连续乱点不会反复得分。
func tap() -> void:
	if state!="tug": return
	var n:=clampi(floori((_timer-0.115)/0.77),0,2)
	if beats[n]!=0 or _timer<0.10:
		return
	beats[n]=1 if absf(_timer-BEATS[n])<=window else -1
	SfxManager.play("intro_chime" if beats[n]>0 else "water",0.01,-5)

func tick(delta: float, world, player) -> void:
	if state.is_empty():
		return
	var slot = GameManager.get_selected_item()
	if slot == null or not is_same(slot,_slot) or world.in_interior or _start.distance_to(player.global_position)>10.0:
		cancel()
		return
	_timer += delta
	match state:
		"cast":
			if _timer>=CAST_TIME:
				_timer = 0.0
				state = "float"
				world.spawn_hit_particles(target,Color("#a7eeff"),4)
				SfxManager.play("water")
		"float":
			if _timer>=_biting_after:
				state = "reel" if _net else "bite"
				_caught = _net
				_timer = 0.0
				SfxManager.play("water" if _net else "pickup")
		"bite":
			if _timer >= _bite_window:
				state = "reel"
				_timer = 0.0
				EventBus.toast_requested.emit("鱼跑了，下次看准鱼漂下沉再收竿。",Color("#ffcc80"))
		"tug":
			if _timer>=TUG_TIME:
				_caught=beats.count(1)>=2
				state="reel"
				_timer=0
				if not _caught:
					EventBus.toast_requested.emit("鱼挣脱了，鱼饵和鱼竿都没损耗。",Color("#ffcc80"))
		"reel":
			if _timer>=REEL_TIME:
				if _caught:
					if _baited and not GameManager.remove_item("fish_bait",1):
						EventBus.toast_requested.emit("背包里的鱼饵已用完，鱼儿脱钩了。",Color("#ffcc80"))
						cancel()
						return
					if _net:
						world.fishery.mark_netted(world.world_to_tile(target))
					world.fishery.record(catch_id,_catch_amount,size_mm)
					var leftover := GameManager.add_item(catch_id,_catch_amount)
					if leftover>0:
						world.spawn_dropped_item(player.global_position,catch_id,leftover,false)
					GameManager.damage_tool_in_slot(GameManager.selected_slot,1)
					SfxManager.play("pickup")
					EventBus.floating_text_requested.emit(player.global_position+Vector2(0,-43),"%s +%d"%[ItemDB.get_item_name(catch_id),_catch_amount],Color("#93f7ef"))
				cancel()

func prompt() -> String:
	if _net:
		return _zone_name + " · 正在收网，移动取消" if state == "reel" else _zone_name + " · 撒网中，移动取消"
	match state:
		"cast": return "抛竿中…"
		"float":
			if _catch_amount == 2:
				return "涨潮鱼群 · 双鱼上钩机会！"
			return _zone_name + (" · 鱼群聚集" if _shoal else "") + (" · 已挂饵" if _baited else "") + " · 留意鱼漂"
		"bite": return "大鱼上钩！点左键开始拉锯" if challenge else "鱼上钩了！按左键收竿"
		"tug": return "金色标记进入亮区时点左键或空格，三拍命中两次。"
		"reel": return "收线中…"
	return "[左键] 抛竿与收线   [Shift+左键] 挂饵 ×%d   [L] 山海图鉴" % GameManager.count_item("fish_bait")

func update_pose(pose: Dictionary) -> void:
	pose.action = "bite" if state=="tug" else state
	pose.aim = aim
	pose.progress = minf(1.0, _timer/(CAST_TIME if state=="cast" else REEL_TIME))

func draw_line_and_float(canvas: Node2D, tip: Vector2) -> void:
	var landing := target-canvas.global_position
	if _net:
		_draw_net(canvas,landing)
		return
	var end := landing
	if state=="tug":
		end+=Vector2(sin(_timer*11.0)*11.0,-absf(sin(_timer*8))*9)
		canvas.draw_texture(ArtDB.get_item_icon(catch_id),end-Vector2(12,14),Color(0.56,0.82,0.98,0.67))
	var u := clampf(_timer/CAST_TIME,0,1)
	if state=="cast":
		end = tip.lerp(landing,u) - Vector2(0,38*sin(PI*u))
	elif state=="reel":
		u = clampf(_timer/REEL_TIME,0,1)
		end = landing.lerp(tip,u) - Vector2(0,22*sin(PI*u))
	else:
		var phase := floori(_timer*12)%8
		end.y += (3+sin(_timer*24)*2) if state=="bite" else sin(_timer*5)
		canvas.draw_texture(ArtDB.valley["ripple_%d" % phase],landing-Vector2(14,5))
		if state=="bite":
			canvas.draw_circle(landing+Vector2(0,-24),7,Color("#542b35"))
			canvas.draw_rect(Rect2(landing+Vector2(-1,-29),Vector2(2,6)),Color("#ffdc62"))
			canvas.draw_rect(Rect2(landing+Vector2(-1,-22),Vector2(2,2)),Color("#fff184"))
	var last := tip
	for i in range(1,10):
		var k := i/9.0
		var next := tip.lerp(end,k)+Vector2(0,4*sin(k*PI))
		canvas.draw_line(last,next,Color("#fff6d4c0"),0.8)
		last = next
	canvas.draw_rect(Rect2(end.round()-Vector2(2,5),Vector2(4,6)),Color("#471f35"))
	canvas.draw_rect(Rect2(end.round()-Vector2(1,4),Vector2(2,3)),Color("#ff452d"))
	canvas.draw_rect(Rect2(end.round()-Vector2(1,1),Vector2(2,2)),Color.WHITE)
	if state=="reel" and _caught:
		canvas.draw_texture(ArtDB.get_item_icon(catch_id),end-Vector2(12,0))

func _draw_net(canvas: Node2D, landing: Vector2) -> void:
	var hand := Vector2(0,-15) + aim * 10
	var at := landing
	var spread := 1.0
	if state == "cast":
		var u := minf(1.0,_timer/CAST_TIME)
		at = hand.lerp(landing,u) - Vector2(0,32*sin(u*PI))
		spread = lerpf(0.18,1.0,u)
	elif state == "reel":
		var u := minf(1.0,_timer/REEL_TIME)
		at = landing.lerp(hand,u) - Vector2(0,15*sin(u*PI))
		spread = lerpf(1.0,0.22,u)
	canvas.draw_line(hand,at,Color("#ffe9a0"),1.2)
	var r := 25.0 * spread
	var rim := PackedVector2Array()
	for i in 12:
		var d := Vector2.from_angle(i*TAU/12) * Vector2(1.0,0.57)
		rim.append(at + d*r)
	canvas.draw_colored_polygon(rim,Color("#c3fcff52"))
	for i in 12:
		canvas.draw_line(rim[i],rim[(i+1)%12],Color("#f8e9bd"),1.5)
		canvas.draw_line(rim[i],rim[(i+5)%12],Color("#fff0c598"),1)
		canvas.draw_circle(rim[i],1.6,Color("#615062"))
	if state == "reel":
		canvas.draw_texture_rect(ArtDB.get_item_icon(catch_id),Rect2(at-Vector2(10,13),Vector2(20,20)),false)
