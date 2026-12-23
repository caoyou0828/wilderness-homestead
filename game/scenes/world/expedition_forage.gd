extends Node2D
## 山路和洞室共享的非阻挡采集点。点位由地形决定，存档只记下一次可用的日期。
const LANTERN := "wind_lantern"
const EMPTY := Vector2i(-1,-1)
const DAYS := {"cloud_herb":2, "snow_lotus":5, "wind_lantern":1}
const TINT := {
	"cloud_herb":Color("#e4a6ff"), "snow_lotus":Color("#9eeaff"),
	"ember_moss":Color("#ff9b59"), "crystal_bloom":Color("#e8acf9"), "spring_pool":Color("#8beca8"),
	"glowcap":Color("#67fff2"), "wind_lantern":Color("#ffcf71")
}
const CAVE_FINDS := {
	"ember_moss":["热岩苔","汲取地热 · 保暖 90 秒，恢复 12 饱食"],
	"crystal_bloom":["石英花","触碰花蕊 · 获得回声晶片，探明矿脉 18 秒"],
	"spring_pool":["岩隙清泉","饮用泉水 · 恢复 22 生命和 8 饱食"]
}
var world: MainWorld
var sites := {}
var _ready_days := {}
var _lights := {}
var _lit_anim := {}
var _clock := 0.0
var _next_frame := 0.0

func _ready() -> void:
	z_index = -3
	reset()

func reset() -> void:
	hide()
	set_process(false)
	for light in _lights.values():
		light.queue_free()
	_lights.clear()
	_lit_anim.clear()
	sites.clear()
	_ready_days = {}
	_clock = 0.0
	_next_frame = 0.0

func _start(data: Dictionary) -> void:
	reset()
	if not data.has("forage"):
		data.forage = {}
	_ready_days = data.forage
	show()
	set_process(true)
	queue_redraw()

func on_mountain(m) -> void:
	_start(m.state)
	# 只用开阔路肩，保留古木、敌人伏击点、巨巢和关口的空间。
	var rows: Array = [[64,30],[85,41],[22]][m.level-1]
	for y in range(int(m.bottom.y)-5,13,-1):
		var lamp := y in rows
		var summit_flower: bool = m.level==3 and y in [17,30]
		if not lamp and not summit_flower and (y%7!=3 or rows.any(func(row): return absi(y-row)<4)):
			continue
		var sign_x := 1 if (y/7)%2 == 0 else -1
		for dx in [3*sign_x,-3*sign_x,2*sign_x,-2*sign_x]:
			var p := Vector2i(roundi(m.center(y))+dx,y)
			if not m.ground.has(p) or m.props.has(p) or m.state.hp.has(str(p)):
				continue
			if sites.keys().any(func(other): return p.distance_to(other)<3.0):
				continue
			sites[p] = LANTERN if lamp else "snow_lotus" if summit_flower else "cloud_herb"
			if lamp:
				var light := PointLight2D.new()
				light.texture = ArtDB.get_light_texture()
				light.texture_scale = 1.85
				light.color = Color("#ffc67c")
				light.energy = 0.88
				light.position = world.tile_to_world_center(p)-Vector2(0,16)
				var already_lit := not available(p)
				light.enabled = already_lit
				_lights[p] = light
				_lit_anim[p] = 1.0 if already_lit else 0.0
				add_child(light)
			break

func in_cave(c) -> void:
	_start(c.state)
	for p in c.layout.fungi:
		sites[p] = "glowcap"
	sites.merge(c.layout.colonies)

func available(p: Vector2i) -> bool:
	return sites.has(p) and TimeManager.day >= int(_ready_days.get(str(p),0))

func lit_near(at: Vector2) -> bool:
	for p in _lights:
		if not available(p) and at.distance_squared_to(world.tile_to_world_center(p)) < 104.0*104.0:
			return true
	return false

func _nearest() -> Vector2i:
	var best := 55.0
	var chosen := EMPTY
	var cursor := world.world_to_tile(world.player.get_global_mouse_position())
	for p in sites:
		if not available(p):
			continue
		var d := world.player.position.distance_to(world.tile_to_world_center(p))
		if p == cursor and d <= FarmPlayer.INTERACT_TILES * WorldGenerator.TILE_SIZE:
			return p
		if d < best:
			chosen = p
			best = d
	return chosen

func hint() -> String:
	var p := _nearest()
	if p == EMPTY:
		return ""
	if sites[p] == LANTERN:
		return "[E] 点亮听风灯 · 回 12 生命、8 饱食，获得 20 秒加速"
	if CAVE_FINDS.has(sites[p]):
		return "[E] " + CAVE_FINDS[sites[p]][1]
	return "[E] 采集" + ItemDB.get_item_name(sites[p])

func inspect(p: Vector2i) -> Dictionary:
	if not sites.has(p):
		return {}
	var id: String = sites[p]
	if CAVE_FINDS.has(id):
		var description_s: String = "[E] " + CAVE_FINDS[id][1] if available(p) else "矿洞重塑后恢复"
		return {"title":CAVE_FINDS[id][0],"detail":description_s}
	if id == LANTERN:
		var description := "灯火守护附近，驱散山岚薄雾并能取暖避暗 · 明早可再次点亮" if not available(p) else "按 E 点灯驱散周边薄雾，恢复 12 生命、8 饱食，顺风加速 20 秒"
		return {"title":"听风灯","detail":description}
	if not available(p):
		return {}
	var note := "矿洞重塑后重新长出" if id == "glowcap" else "每 %d 天再生" % DAYS[id]
	return {"title":ItemDB.get_item_name(id), "detail":"[E] 采集 · " + note}

func interact() -> bool:
	var p := _nearest()
	if p == EMPTY:
		return false
	return world.player.primary_action.start_hand_gather(p)

func gather(p: Vector2i) -> bool:
	if not available(p):
		return false
	var kind: String = sites[p]
	var at := world.tile_to_world_center(p)
	_ready_days[str(p)] = TimeManager.day + int(DAYS.get(kind,3))
	if kind == LANTERN:
		_lights[p].enabled = true
		_lit_anim[p] = 0.08
		GameManager.modify_stats(12,8)
		GameManager.apply_food_buff("speed",20.0)
		world.overlay_root.impact(at-Vector2(0,21),Vector2.UP,"lantern",true)
		SfxManager.play("chest_open",0.04,-4.0)
		var lamp_msg := "驱雾顺风 · 20 秒" if world.mountain.level >= 2 else "顺风 · 20 秒"
		EventBus.floating_text_requested.emit(at-Vector2(0,42),lamp_msg,TINT[LANTERN])
	elif CAVE_FINDS.has(kind):
		match kind:
			"spring_pool":
				GameManager.modify_stats(22,8)
				SfxManager.play("water")
			"ember_moss":
				GameManager.modify_stats(0,12)
				GameManager.apply_food_buff("warm",90.0)
				SfxManager.play("pickup")
			"crystal_bloom":
				world.collect_forage(at,{"echo_shard":1})
				world.caves.effects.resonate(at,18.0)
				SfxManager.play("intro_chime")
		EventBus.floating_text_requested.emit(at-Vector2(0,36),CAVE_FINDS[kind][1].get_slice(" · ",1),TINT[kind])
	else:
		world.collect_forage(at,{kind:1})
		SfxManager.play("pickup")
	world.spawn_hit_particles(at-Vector2(0,10),TINT[kind],9)
	queue_redraw()
	return true

func minimap(canvas: Control, scale_px: Vector2) -> void:
	for p in sites:
		var id: String = sites[p]
		var pos := (Vector2(p)+Vector2.ONE*0.5)*scale_px
		if id==LANTERN:
			canvas.draw_circle(pos,3.4,Color("#42283b"))
			canvas.draw_circle(pos,2.25,TINT[id] if available(p) else Color("#fffddb"))
		elif CAVE_FINDS.has(id) and available(p) and world.player.position.distance_to(world.tile_to_world_center(p))<340:
			canvas.draw_arc(pos,2.5,0,TAU,6,TINT[id],1.5)
		elif available(p) and (id=="snow_lotus" or world.player.position.distance_to(world.tile_to_world_center(p))<220):
			canvas.draw_circle(pos,1.75,TINT[id])

func mist_clear_uniforms(canvas_xform: Transform2D, view_size: Vector2) -> Array[Vector4]:
	var res: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return res
	var slot_i := 0
	var world_rad := 178.0
	var screen_rad := (world_rad * canvas_xform.get_scale().x) / maxf(view_size.y, 1.0)
	for p in _lights:
		if slot_i >= 2:
			break
		var strength := float(_lit_anim.get(p, 0.0))
		if strength <= 0.005:
			continue
		var wpos := world.tile_to_world_center(p) - Vector2(0, 14)
		var spos := canvas_xform * wpos
		var uv := spos / view_size
		res[slot_i] = Vector4(uv.x, uv.y, clampf(screen_rad, 0.14, 0.55), strength)
		slot_i += 1
	return res

func _process(dt: float) -> void:
	if TimeManager.paused or GameManager.ui_modal_open or not GameManager.in_game:
		return
	_clock += dt
	for p in _lights:
		var is_lit := not available(p)
		_lights[p].enabled = is_lit
		_lit_anim[p] = move_toward(float(_lit_anim.get(p, 0.0)), 1.0 if is_lit else 0.0, dt * 1.55)
	if _clock < _next_frame:
		return
	_next_frame = _clock + 1.0/18.0
	queue_redraw()

func _draw() -> void:
	if sites.is_empty():
		return
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(72)
	for p in sites:
		var at := world.tile_to_world_center(p)
		if not view.has_point(at):
			continue
		var id: String = sites[p]
		var is_ready := available(p)
		if CAVE_FINDS.has(id):
			_cave_find(at,id,is_ready)
			continue
		if not is_ready and id!=LANTERN:
			continue
		var phase := _clock + at.x*0.03
		var tint: Color = TINT[id]
		var key := "lamp_cold" if id==LANTERN and is_ready else id
		var tex: Texture2D = ArtDB.expedition[key]
		var foot := at+Vector2(0,9)
		var sprite_pos := foot-Vector2(tex.get_width()*0.5,tex.get_height())
		var bow := sin(phase*1.8)*0.04 if id in ["cloud_herb","snow_lotus"] else 0.0
		draw_set_transform(foot,bow)
		draw_texture(tex, sprite_pos-foot)
		draw_set_transform(Vector2.ZERO)
		var center := at-Vector2(0,20 if id==LANTERN else 6)
		if id=="glowcap" or (id==LANTERN and not is_ready):
			var r := 25.0+sin(phase*3.0)*3.0
			draw_texture_rect(ArtDB.get_glow(),Rect2(center-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(tint,0.52))
		if id==LANTERN and is_ready:
			draw_arc(center, 7.0+sin(phase*4.0),0,TAU,4,Color("#ffe5a8"),1.5)
		elif id=="cloud_herb" and not TimeManager.is_night():
			var near := 1.0-smoothstep(12.0,75.0,world.player.position.distance_to(at))
			var wing := center+Vector2(cos(phase*2.0)*(11+near*12), -9-absf(sin(phase*3.1))*6-near*16)
			var span := 1.5+absf(cos(phase*14.0))*2.0
			for s in [-1,1]:
				draw_circle(wing+Vector2(s*span,-1),span,Color("#583875"))
				draw_circle(wing+Vector2(s*span,-2),maxf(1,span-0.9),tint)
		else:
			for i in 4:
				var u := fposmod(phase*0.50 + i*0.25,1.0)
				var pos := center+Vector2(sin(phase*1.7+i*3.7)*12,-u*21)
				draw_rect(Rect2(pos.round(),Vector2(2,2)),Color(tint,sin(u*PI)))


func _cave_find(at: Vector2, id: String, live: bool) -> void:
	var phase := _clock*2.0 + at.x*0.08
	var color: Color = TINT[id] if live else Color("#695369")
	var edge := Color("#20162f")
	draw_set_transform(at,0,Vector2(1,0.53))
	draw_circle(Vector2.ZERO,16,edge)
	draw_circle(Vector2.ZERO,14,Color("#47455b"))
	if id == "spring_pool":
		draw_circle(Vector2.ZERO,11,Color("#316772") if live else Color("#34354e"))
		if live:
			var ripple := fposmod(phase*0.54,1.0)
			draw_arc(Vector2.ZERO,2+ripple*9,0,TAU,14,Color(color,1-ripple),1.8)
	draw_set_transform(Vector2.ZERO)
	for i in 7:
		var angle := TAU*i/7.0
		var pt := at + Vector2(12*cos(angle),6*sin(angle))
		draw_circle(pt,3,edge)
		draw_circle(pt-Vector2(0,1),2,Color("#988a9b"))
	if live:
		draw_texture_rect(ArtDB.get_glow(),Rect2(at-Vector2(32,38),Vector2(64,64)),false,Color(color,0.42))
	for i in 5:
		var angle := TAU*i/5.0
		var pt := at + Vector2(8*cos(angle),4*sin(angle))
		match id:
			"ember_moss":
				draw_circle(pt,6,edge)
				draw_circle(pt-Vector2(0,1),5,color.darkened(0.42))
				if live:
					draw_circle(pt-Vector2(0,4),2.4,color)
			"crystal_bloom":
				var end := pt + Vector2(6*cos(angle),-12+6*sin(angle)) if live else pt
				draw_line(at,end,edge,8)
				draw_line(at,end,color.darkened(0.25),5)
				draw_line(at,end-Vector2(1,1),color,2)
		if live:
			var u := fposmod(phase*0.38+i*0.2,1.0)
			var mote := pt+Vector2(sin(phase+i)*3,-4-u*22)
			draw_rect(Rect2(mote.round(),Vector2(2,3)),Color(color.lightened(0.25),sin(PI*u)))
	if live and id=="crystal_bloom":
		draw_circle(at-Vector2(0,9),5,edge)
		draw_circle(at-Vector2(0,9),3,Color.WHITE)
