extends RefCounted
## 绘制瞄准、采集、蓄力、建筑半透明鬼影与服务范围（洒水器网格 / 牧场 10 格联动圈 / 捕兔洞范围）预览。
const TILE_SIZE := WorldGenerator.TILE_SIZE
const ConstructionScript := preload("res://scenes/world/construction.gd")
const RANCH_RANGE_COLORS := {
	"silo": Color("#ffd54f"),
	"trough": Color("#81c784"),
	"collector": Color("#4dd0e1"),
}

var actor: FarmPlayer

func _init(owner: FarmPlayer) -> void:
	actor = owner

func _draw_field_range(canvas: Node2D, world: MainWorld, id: String, at: Vector2i) -> void:
	if world.in_interior:
		return
	if id=="wind_lantern":
		var base := world.tile_to_world_center(at)+Vector2(0,TILE_SIZE*0.5-4)
		var radius := ConstructionScript.WIND_LIGHT_RANGE * TILE_SIZE
		canvas.draw_circle(base, radius, Color("#ffd67924"))
		canvas.draw_arc(base, radius, 0, TAU, 64, Color("#ffe79fda"), 1.4)
	elif id=="straw_guard":
		for offset in world.construction.guard_offsets():
			if offset==Vector2i.ZERO:
				continue
			var cell:Vector2i=at+offset
			var ground:=Rect2(Vector2(cell*TILE_SIZE),Vector2.ONE*TILE_SIZE)
			var planted:=not world.get_crop_at(cell.x,cell.y).is_empty()
			canvas.draw_rect(ground.grow(-1),Color("#87d96765") if planted else Color("#ffca712d"))
			canvas.draw_rect(ground.grow(-1),Color("#daffa5d0") if planted else Color("#ffde8c6b"),false)

func _draw_ranch_service_range(canvas: Node2D, world, sid: String, anchor: Vector2i) -> void:
	if not RANCH_RANGE_COLORS.has(sid) or world.in_interior:
		return
	var sz := ConstructionScript.structure_size(sid)
	var center := (Vector2(anchor) + Vector2(sz) * 0.5) * float(TILE_SIZE)
	var col: Color = RANCH_RANGE_COLORS[sid]
	var radius := 10.0 * float(TILE_SIZE)
	canvas.draw_circle(center, radius, Color(col.r, col.g, col.b, 0.08))
	canvas.draw_arc(center, radius, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.65), 1.5)
	var rect_self := Rect2i(anchor, sz)
	for ykey: String in world.ranch.yards:
		var other_id := String(world.ranch.yards[ykey].get("id", ""))
		var linked := false
		if sid == "silo":
			linked = other_id == "trough"
		elif sid == "trough":
			linked = other_id in world.ranch.ENCLOSURE_IDS or other_id == "silo"
		elif sid == "collector":
			linked = other_id in world.ranch.ENCLOSURE_IDS or other_id == "hive"
		if not linked:
			continue
		var other_rect: Rect2i = world.ranch.yard_rect_tiles(ykey)
		if world.ranch._rect_tile_distance(rect_self, other_rect) < 10.01:
			var o_center: Vector2 = world.ranch.pos(ykey)
			canvas.draw_line(center, o_center, Color(col.r, col.g, col.b, 0.72), 1.8)
			canvas.draw_circle(o_center, 5.0, Color(col.r, col.g, col.b, 0.85))

func _draw_structure_ghost(canvas: Node2D, item_id: String, anchor: Vector2i, ok: bool) -> void:
	var sz := ConstructionScript.structure_size(item_id)
	var tex: Texture2D = ArtDB.get_prop_texture(item_id)
	if tex == null:
		return
	var tint := Color(0.86, 1.0, 0.88, 0.72) if ok else Color(1.0, 0.48, 0.48, 0.56)
	var origin := Vector2(anchor * TILE_SIZE)
	if ConstructionScript.ENCLOSURE_SPECS.has(item_id):
		canvas.draw_texture(tex, origin - Vector2(0.0, WorldPropView.ROOF_PAD), tint)
	elif item_id == "crab_pot":
		canvas.draw_texture(tex, origin, tint)
	else:
		var tsz := tex.get_size()
		var foot := Vector2((anchor.x + sz.x * 0.5) * TILE_SIZE, (anchor.y + sz.y) * TILE_SIZE - 4.0)
		canvas.draw_texture(tex, foot + Vector2(-tsz.x * 0.5, -tsz.y + 4.0), tint)

func draw(canvas: Node2D) -> void:
	var world = GameManager.world_node
	if GameManager.ui_modal_open or world == null or world.ranch.flying:
		return
	var lifting:bool = not world.construction.moving.is_empty()
	var selected = world.construction.moving.data if lifting else GameManager.get_selected_item()
	var pending := actor.primary_action.pending
	if pending.get("action", "") == "gather":
		var gpos: Vector2 = world.tile_to_world_center(pending.tile) + Vector2(0, -14)
		var gprog := clampf(1.0 - float(pending.remaining) / maxf(0.05, float(pending.duration)), 0.0, 1.0)
		canvas.draw_arc(gpos, 11.0, 0.0, TAU, 20, Color(0.08, 0.08, 0.10, 0.65), 3.2)
		canvas.draw_arc(gpos, 11.0, -PI * 0.5, -PI * 0.5 + TAU * gprog, 20, Color("#a5d6a7").lerp(Color("#ffd54f"), gprog), 2.4)
		return
	if selected!=null and ItemDB.get_item(selected.id).get("tool_type") in ["fishing_rod","cast_net"]:
		if actor.fishing.state.is_empty() and not world.in_interior:
			var spot: Vector2i = world.world_to_tile(actor.mouse_in_world())
			if selected.id == "cast_net":
				var nearest: Vector2i = world.fishery.net_spot(spot,actor.global_position)
				var allowed: bool = nearest != world.fishery.NO_SPOT and actor.fishing.cast_error(world,actor.global_position,nearest).is_empty()
				var center: Vector2 = world.tile_to_world_center(nearest if allowed else spot)
				canvas.draw_arc(center,23,0,TAU,24,Color("#89ffbf") if allowed else Color("#ff906e"),1.7)
				return
			var at: Vector2 = world.tile_to_world_center(spot)
			if world.get_tile_type(spot.x,spot.y)=="water":
				var ok := actor.fishing.cast_error(world, actor.global_position, spot).is_empty()
				canvas.draw_arc(at,9.0,0,TAU,16,Color("#feecad") if ok else Color("#f46955"),1.4)
				if ok and world.fishery.school(spot):
					canvas.draw_arc(at,13.0,0,TAU,20,Color("#a9ffff"),1.6)
		return

	# 1. 鼠标悬停已放置洒水器 / 牧场自动设施时：显示精准覆盖网格或 10 格服务范围与连线
	var mpos := actor.mouse_in_world()
	if not lifting and mpos.distance_to(actor.global_position) <= 9.0 * TILE_SIZE:
		var mt: Vector2i = world.world_to_tile(mpos)
		var hover_struct: Dictionary = world.get_structure_info_at(mt.x, mt.y)
		if not hover_struct.is_empty():
			var hsid := String(hover_struct["data"].get("id", ""))
			var h_anchor: Vector2i = hover_struct["anchor"]
			var sp_offsets := ItemDB.get_sprinkler_offsets(hsid)
			if not sp_offsets.is_empty():
				for off in sp_offsets:
					var srect := Rect2(Vector2((h_anchor.x + off.x) * TILE_SIZE, (h_anchor.y + off.y) * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
					canvas.draw_rect(srect, Color(0.20, 0.75, 1.0, 0.20), true)
					canvas.draw_rect(srect, Color(0.35, 0.88, 1.0, 0.70), false, 1.1)
			elif RANCH_RANGE_COLORS.has(hsid):
				_draw_ranch_service_range(canvas, world, hsid, h_anchor)
			elif selected==null or ItemDB.get_item(selected.id).get("category")!="structure":
				_draw_field_range(canvas,world,hsid,h_anchor)
		elif not world.get_crop_at(mt.x, mt.y).is_empty() or not world.get_prop_at(mt.x, mt.y).is_empty():
			var hrect := Rect2(Vector2(mt.x * TILE_SIZE, mt.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			canvas.draw_rect(hrect, Color(1.0, 1.0, 1.0, 0.25), false, 1.0)

	# 2. 正在蓄力的高阶锄头 / 水壶金色多格预览框，或长弓蓄力准星线
	if actor.charged_tools.charging:
		if actor.charged_tools.mode == "bow":
			var bow_from := actor.global_position + Vector2(0.0, -15.0) + actor.facing * 18.0
			var bow_prog := clampf(actor.charged_tools.elapsed / actor.charged_tools.BOW_READY_TIME, 0.0, 1.0)
			var full := bow_prog >= 1.0
			var len := lerpf(42.0, 96.0, bow_prog)
			var tip := bow_from + actor.facing * len
			var line_col := Color(1.0, 0.88, 0.32, 0.72) if full else Color(0.88, 0.96, 1.0, 0.36 + bow_prog * 0.24)
			canvas.draw_line(bow_from, tip, line_col, 1.8 if full else 1.2)
			var ortho := actor.facing.orthogonal()
			var wing := 5.5 if full else 4.2
			canvas.draw_polyline(PackedVector2Array([
				tip - actor.facing * 6.5 + ortho * wing,
				tip,
				tip - actor.facing * 6.5 - ortho * wing
			]), Color("#fff8c4") if full else line_col, 1.8 if full else 1.4)
			return
		var aoe_tiles := actor.charged_tools.get_charged_aoe_tiles()
		var charged := actor.charged_tools.elapsed >= actor.charged_tools.READY_TIME
		var fill_c := Color(1.0, 0.85, 0.22, 0.30) if charged else Color(1.0, 0.96, 0.70, 0.16)
		var line_c := Color(1.0, 0.90, 0.30, 0.92) if charged else Color(1.0, 0.95, 0.65, 0.55)
		for at in aoe_tiles:
			var arect := Rect2(Vector2(at.x * TILE_SIZE, at.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			canvas.draw_rect(arect, fill_c, true)
			canvas.draw_rect(arect, line_c, false, 1.5)
		return

	# 3. 建筑放置（全建筑半透明鬼影 + 洒水器网格 + 牧场 10 格联动圈 + 禽舍邻水/捕兔洞提示）
	var tt := actor.get_target_tile()
	if selected != null:
		var item_id := String(selected["id"])
		var idef := ItemDB.get_item(item_id)
		var cat := String(idef.get("category", ""))
		if cat == "structure":
			if world.on_expedition:
				return
			tt = world.construction.move_target(mpos) if lifting else world.construction.aim(mpos,item_id)
			if lifting:
				var src:Vector2i=world.construction.moving.anchor
				var cells:=ConstructionScript.structure_size(item_id)
				canvas.draw_rect(Rect2(Vector2(src*TILE_SIZE),Vector2(cells*TILE_SIZE)),Color("#ffda89b5"),false,2)
			_draw_field_range(canvas,world,item_id,tt)
			var held_sp_offsets := ItemDB.get_sprinkler_offsets(item_id)
			for off2 in held_sp_offsets:
				var wrect := Rect2(Vector2((tt.x + off2.x) * TILE_SIZE, (tt.y + off2.y) * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
				canvas.draw_rect(wrect, Color(0.20, 0.75, 1.0, 0.22), true)
				canvas.draw_rect(wrect, Color(0.40, 0.90, 1.0, 0.72), false, 1.1)
			if RANCH_RANGE_COLORS.has(item_id):
				_draw_ranch_service_range(canvas, world, item_id, tt)
			elif item_id == "trap" and not world.in_interior:
				var binfo: Dictionary = world.find_nearest_prop_pos(world.tile_to_world_center(tt), "rabbit_burrow", 8.0 * TILE_SIZE)
				if not binfo.is_empty():
					canvas.draw_arc(binfo.pos, 3.5 * TILE_SIZE, 0.0, TAU, 36, Color("#ffd54f", 0.72), 1.5)

			var blocked: Array[Vector2i] = []
			var reason: String
			if lifting:
				reason=world.construction.move_error(tt,blocked)
			else:
				reason=world.construction.placement_error(tt.x,tt.y,item_id,blocked) if world.construction.in_reach(tt,item_id) else "超出建造距离"
			var ok := reason.is_empty()
			var sz := ConstructionScript.structure_size(item_id)
			var rect := Rect2(Vector2(tt.x * TILE_SIZE, tt.y * TILE_SIZE), Vector2(sz.x * TILE_SIZE, sz.y * TILE_SIZE))
			var fill := Color("#5cf1c230") if ok or not blocked.is_empty() else Color("#ed50504a")
			var border := Color(0.3, 1.0, 0.45, 0.90) if ok else Color(1.0, 0.35, 0.35, 0.90)
			canvas.draw_rect(rect, fill, true)
			if not bool(idef.get("is_floor_tile", false)):
				_draw_structure_ghost(canvas, item_id, tt, ok)
			else:
				canvas.draw_texture(ArtDB.get_tile_texture(item_id),rect.position,Color(1,1,1,0.7))
			for x in range(1,sz.x):
				canvas.draw_line(rect.position+Vector2(x*TILE_SIZE,0),rect.position+Vector2(x*TILE_SIZE,rect.size.y),Color("#d2ffcb70"))
			for y in range(1,sz.y):
				canvas.draw_line(rect.position+Vector2(0,y*TILE_SIZE),rect.position+Vector2(rect.size.x,y*TILE_SIZE),Color("#d2ffcb70"))
			for cell in blocked:
				var origin := Vector2(cell*TILE_SIZE)
				canvas.draw_rect(Rect2(origin,Vector2.ONE*TILE_SIZE),Color("#cc3233ac"))
				canvas.draw_line(origin+Vector2(9,9),origin+Vector2(23,23),Color("#fff1b8"),2.0)
				canvas.draw_line(origin+Vector2(23,9),origin+Vector2(9,23),Color("#fff1b8"),2.0)
			canvas.draw_rect(rect, border, false, 1.6)
			var txt := reason if not ok else "左键放置  "+ItemDB.get_item_name(item_id)
			if ok and lifting:
				txt = "拖到新位置 · 右键取消" if tt==world.construction.moving.anchor else "松开中键移到这里 · 右键取消"
			elif ok and (idef.get("is_floor_tile",false) or item_id=="wood_fence"):
				txt += " · 按住连铺 ×%d"%int(selected.get("count",1))
			elif ok and item_id=="straw_guard":
				txt += " · 清晨地力 +1"
			elif ok and item_id=="wind_lantern":
				txt += " · 照亮 4 格"
			if blocked.size()>1:
				txt += " · %d 格受阻"%blocked.size()
			if sz.x>1 or sz.y>1:
				txt = "%d×%d  "%[sz.x,sz.y]+txt
			var font := ThemeDB.fallback_font
			var span := font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+18
			var visible_area := canvas.get_canvas_transform().affine_inverse() * canvas.get_viewport_rect().grow(-8)
			var door_marked:=(item_id=="farmhouse" and blocked.has(tt+Vector2i(1,3))) or (item_id=="tent" and blocked.has(tt+Vector2i(0,2)))
			var p := Vector2(rect.get_center().x-span/2,rect.end.y+5+(TILE_SIZE if door_marked else 0))
			var hud_line := visible_area.end.y - 102.0*Preferences.ui_scale/canvas.get_canvas_transform().get_scale().y
			if p.y+21 > hud_line:
				p.y = minf(hud_line-21,rect.position.y-26)
			p = p.clamp(visible_area.position,visible_area.end-Vector2(span,21)).round()
			canvas.draw_rect(Rect2(p,Vector2(span,21)),Color("#37212bf1"))
			canvas.draw_rect(Rect2(p,Vector2(span,21)),border,false,1)
			canvas.draw_string(font,p+Vector2(0,15),txt,HORIZONTAL_ALIGNMENT_CENTER,span,12,Color("#f8ebbe") if ok else Color("#ffae99"))
			if item_id in ["farmhouse","tent"] or ConstructionScript.ENCLOSURE_SPECS.has(item_id):
				var gate := Vector2(rect.position.x+TILE_SIZE*.5 if item_id=="tent" else rect.get_center().x,rect.end.y-6)
				for line in 4:
					canvas.draw_rect(Rect2(gate+Vector2(-line*2,line*-2),Vector2(line*4+2,2)),Color("#ffed85"))
			if item_id == "coop" and ok and not world.in_interior:
				var near_w := false
				for wy in range(tt.y - 1, tt.y + sz.y + 1):
					for wx in range(tt.x - 1, tt.x + sz.x + 1):
						if wx >= tt.x and wx < tt.x + sz.x and wy >= tt.y and wy < tt.y + sz.y:
							continue
						if world.get_tile_type(wx, wy) == "water":
							near_w = true
							break
					if near_w:
						break
				if near_w:
					canvas.draw_rect(Rect2(rect.position + Vector2(4, -18), Vector2(104, 15)), Color("#183848d8"))
					canvas.draw_string(ThemeDB.fallback_font, rect.position + Vector2(6, -7), "✓ 邻水 · 可养家鸭", HORIZONTAL_ALIGNMENT_LEFT, 100, 10, Color("#8ef7ff"))
			return
		elif cat in ["tool", "seed"] or idef.has("fertility_bonus"):
			var rect2 := Rect2(Vector2(tt.x * TILE_SIZE, tt.y * TILE_SIZE), Vector2(TILE_SIZE, TILE_SIZE))
			var color := Color(1.0, 0.95, 0.65, 0.46)
			if idef.has("fertility_bonus"):
				var allowed: bool = world.get_tile_type(tt.x,tt.y) in ["tilled_wet","tilled_dry"] and world.get_fertility(tt.x,tt.y) < 100
				color = Color("#c1f872") if allowed else Color("#f88570")
			if idef.get("plant_tree",false):
				var valid: bool = world.cultivation.can_plant_tree(tt.x,tt.y)
				color = Color("#a9f883") if valid else Color("#f88570")
				if valid:
					canvas.draw_texture(ArtDB.get_prop_texture("tree_sapling"),rect2.position,Color(1,1,1,0.65))
			if cat == "seed" and idef.has("crop_id"):
				var c := ItemDB.get_crop(idef.crop_id)
				var valid: bool = world.sowing_error(tt.x, tt.y, c).is_empty()
				color = Color("#aff288") if valid else Color("#f88570")
				if valid:
					var spr := ArtDB.get_crop_texture(c.id, 1)
					canvas.draw_texture(spr, rect2.position + Vector2(16 - spr.get_width()/2, 31 - spr.get_height()), Color(1, 1, 1, 0.58))
			canvas.draw_rect(rect2, color, false, 1.3)
