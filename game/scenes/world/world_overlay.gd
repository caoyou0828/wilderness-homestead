extends Node2D
## 世界上的短时效果与提示。每帧由 MainWorld 驱动，暂停期间只推进飘字。
var world: MainWorld
var floating_texts: Array = []
var _burst_particles: Array = []
var _break_fx: Array = []
var _impacts: Array[Dictionary] = []
# 远离原点时，淡出末尾的三角形在世界坐标里会丢失精度。固定顶点，只变换绘制坐标。
var _ray_triangle := PackedVector2Array([Vector2(0,-1), Vector2(1,0), Vector2(0,1)])
var _ft_stagger_idx: int = 0

func _init(scene: MainWorld) -> void:
	world = scene
	name = "WorldOverlay"
	z_index = 20

func _ready() -> void:
	EventBus.floating_text_requested.connect(_on_floating_text_requested)

func reset() -> void:
	floating_texts.clear()
	_burst_particles.clear()
	_break_fx.clear()
	_impacts.clear()

const FLASH_COLORS := {
	"pickaxe": Color("#72e5ff"), "axe": Color("#ffbc69"), "hoe": Color("#fec46e"),
	"sickle": Color("#c6f58e"), "melee": Color("#ff8557"), "arrow": Color("#ffdc88"),
	"evade": Color("#7bfaff"), "resonance": Color("#9effed"), "lantern": Color("#ffcf76")
}

func impact(pos: Vector2, direction: Vector2, kind: String, strong := false) -> void:
	var duration := 0.23 if strong else 0.155
	_impacts.append({"pos":pos, "angle":direction.angle(), "kind":kind, "strong":strong,
		"age":0.0, "duration":duration, "color":FLASH_COLORS.get(kind, Color.WHITE)})

func pulse_tile(tile: Vector2i, origin: Vector2, water: bool) -> void:
	var center := world.tile_to_world_center(tile)
	var delay := minf(0.16, origin.distance_to(center) / 870.0)
	_impacts.append({"pos":center, "kind":"wave", "age":-delay, "duration":0.24,
		"color":Color("#92efff") if water else Color("#ffdb84")})

func pickup(at: Vector2, id: String, amount: int, line: int) -> void:
	_impacts.append({"kind":"pickup", "pos":at - Vector2(0,9), "icon":ArtDB.get_item_icon(id),
		"age":-0.07*line, "duration":0.26})
	var base_pos := world.player.global_position if world.player != null else at
	_on_floating_text_requested(base_pos - Vector2(0, 40), "+%d %s" % [amount, ItemDB.get_item_name(id)], Color("#fff59d"))

func break_prop(tile: Vector2i, kind: String, texture: Texture2D, fall_dir: float) -> void:
	if texture == null:
		texture = ArtDB.get_prop_texture(kind)
	if texture == null:
		return
	var pos := (Vector2(tile) + Vector2(0.5, 0.85)) * MainWorld.TILE_SIZE
	if kind in ["tree", "dead_tree", "coconut_palm"]:
		_break_fx.append({"kind": "tree", "tex": texture, "pos": pos, "dir": fall_dir, "age": 0.0, "dur": 0.38})
	else:
		_break_fx.append({"kind": "shatter", "tex": texture, "pos": pos, "age": 0.0, "dur": 0.28})

func tick(delta: float, advancing: bool) -> void:
	if advancing:
		_tick_burst_particles(delta)
		_tick_break_fx(delta)
		for i in range(_impacts.size()-1, -1, -1):
			_impacts[i].age += delta
			if _impacts[i].age >= _impacts[i].duration:
				_impacts.remove_at(i)
	if not floating_texts.is_empty():
		for i in range(floating_texts.size() - 1, -1, -1):
			floating_texts[i]["age"] += delta
			floating_texts[i]["pos"].y -= 20.0 * delta
			if float(floating_texts[i]["age"]) >= 1.35:
				floating_texts.remove_at(i)
	queue_redraw()

func _tick_break_fx(delta: float) -> void:
	for i in range(_break_fx.size() - 1, -1, -1):
		_break_fx[i]["age"] = float(_break_fx[i]["age"]) + delta
		if float(_break_fx[i]["age"]) >= float(_break_fx[i]["dur"]):
			_break_fx.remove_at(i)

func _tick_burst_particles(delta: float) -> void:
	for i in range(_burst_particles.size() - 1, -1, -1):
		var pt: Dictionary = _burst_particles[i]
		pt["age"] = float(pt["age"]) + delta
		pt["pos"] += pt["vel"] * delta
		pt["vel"] = (pt["vel"] as Vector2).move_toward(Vector2(0, 75.0), 210.0 * delta)
		if float(pt["age"]) >= float(pt["max_age"]):
			_burst_particles.remove_at(i)

func spawn_hit_particles(wpos: Vector2, col: Color, count: int = 8) -> void:
	for _i in range(count):
		var ang := randf_range(-PI * 0.95, -0.05) if randf() < 0.7 else randf() * TAU
		var spd := randf_range(38.0, 115.0)
		_burst_particles.append({
			"pos": wpos + Vector2(randf_range(-6.0, 6.0), randf_range(-10.0, 2.0)),
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"col": col.lightened(randf_range(-0.1, 0.2)),
			"size": randf_range(2.0, 3.6),
			"age": 0.0,
			"max_age": randf_range(0.28, 0.52)
		})

func _parse_pickup_label(text: String) -> Array:
	if not text.begins_with("+"):
		return []
	var sp := text.find(" ")
	if sp <= 1:
		return []
	var num_str := text.substr(1, sp - 1)
	if not num_str.is_valid_int():
		return []
	return [int(num_str), text.substr(sp + 1)]

func _on_floating_text_requested(wpos: Vector2, text: String, col: Color) -> void:
	# 1. 短时间内拾取多个同名物品时合并计数（如 +1 木头 与 +2 木头 -> +3 木头），减少刷屏遮挡
	var parsed := _parse_pickup_label(text)
	if not parsed.is_empty():
		var add_cnt: int = parsed[0]
		var item_tag: String = parsed[1]
		for ft in floating_texts:
			if float(ft["age"]) < 0.36 and ft.get("item_tag", "") == item_tag and (ft["pos"] as Vector2).distance_to(wpos) < 110.0:
				var new_cnt := int(ft.get("item_cnt", 0)) + add_cnt
				ft["item_cnt"] = new_cnt
				ft["text"] = "+%d %s" % [new_cnt, item_tag]
				ft["age"] = minf(float(ft["age"]), 0.08)
				return

	# 2. 同时获得多种不同物品或连续弹出提示词时，自动向上推开已有重叠条目并做轻微左右错位
	var pos := wpos
	var nearby_count := 0
	for ft in floating_texts:
		var p: Vector2 = ft["pos"]
		if absf(p.x - pos.x) < 92.0 and absf(p.y - pos.y) < 42.0:
			nearby_count += 1
	if nearby_count > 0:
		var offsets := [-18.0, 18.0, -9.0, 9.0, 0.0]
		pos.x += offsets[_ft_stagger_idx % offsets.size()]
		_ft_stagger_idx += 1
	for _pass in range(6):
		var bumped := false
		for ft in floating_texts:
			var p: Vector2 = ft["pos"]
			if absf(p.x - pos.x) < 76.0 and absf(p.y - pos.y) < 18.5:
				ft["pos"].y = minf(p.y, pos.y) - 19.0
				bumped = true
		if not bumped:
			break

	var entry := {
		"pos": pos,
		"text": text,
		"col": col,
		"age": 0.0
	}
	if not parsed.is_empty():
		entry["item_cnt"] = parsed[0]
		entry["item_tag"] = parsed[1]
	floating_texts.append(entry)

func _draw_impact(fx: Dictionary) -> void:
	if fx.age < 0.0:
		return
	var t: float = fx.age / fx.duration
	var fade := 1.0 - t
	if fade < 0.02:
		return
	var pos: Vector2 = fx.pos
	if fx.kind == "pickup":
		if world.player == null or fx.icon == null:
			return
		var hand: Vector2 = world.player.global_position + Vector2(0,-13) + world.player.facing*6.0
		if hand.distance_squared_to(pos) > 160.0*160.0:
			return
		var center := pos.lerp(hand, smoothstep(0.0,1.0,t)) - Vector2(0,17.0*sin(PI*t))
		var size := Vector2.ONE * (18.0 - 9.0*t*t)
		var alpha := 1.0 - smoothstep(0.72,1.0,t)
		draw_texture_rect(fx.icon,Rect2((center-size*0.5).round(),size),false,Color(1,1,1,alpha))
		return
	var color := Color(fx.color, fade)
	if fx.kind == "wave":
		draw_set_transform(pos, 0, Vector2(1,0.55))
		draw_arc(Vector2.ZERO, 3 + 14*sqrt(t), 0, TAU, 18, color, 1.0 + 2.0*fade)
		draw_set_transform(Vector2.ZERO)
		return
	var r := 22.0 if fx.strong else 14.0
	if fx.strong:
		draw_arc(pos, 4.0+r*sqrt(t), 0.0, TAU, 22, Color(color,fade*0.8), 1.1+1.5*fade)
	for i in 6:
		var angle := float(fx.angle) + PI/6 + i*TAU/6
		var at := pos + Vector2.from_angle(angle)*r*t*0.76
		var length := r * (1.0 if i%3 == 1 else 0.6) * fade
		draw_set_transform(at, angle, Vector2(length, 1.9*fade))
		draw_colored_polygon(_ray_triangle, color)
	draw_set_transform(Vector2.ZERO)
	draw_circle(pos, (4.5 if fx.strong else 3.0)*fade, Color(1,1,0.92,fade))

func _draw() -> void:
	for fx in _break_fx:
		var tex: Texture2D = fx["tex"]
		if tex == null:
			continue
		var u := clampf(float(fx["age"]) / maxf(0.01, float(fx["dur"])), 0.0, 1.0)
		var sz := tex.get_size()
		var pos: Vector2 = fx["pos"]
		if fx["kind"] == "tree":
			var angle := float(fx["dir"]) * (u * u) * 1.38
			var alpha := 1.0 - maxf(0.0, (u - 0.62) / 0.38)
			draw_set_transform(pos, angle, Vector2.ONE)
			draw_texture(tex, Vector2(-sz.x * 0.5, -sz.y + 4.0), Color(1, 1, 1, alpha))
			draw_set_transform(Vector2.ZERO)
		else:
			var hw := sz.x * 0.5
			var hh := sz.y * 0.5
			var alpha2 := 1.0 - u
			for qy in 2:
				for qx in 2:
					var sx := -1.0 if qx == 0 else 1.0
					var drift := Vector2(sx * (9.0 + qy * 4.0) * u, (-14.0 * u + 32.0 * u * u) - (1 - qy) * 5.0 * u)
					var src := Rect2(qx * hw, qy * hh, hw, hh)
					var dst := Rect2(pos + Vector2(-sz.x * 0.5 + qx * hw, -sz.y + 4.0 + qy * hh) + drift, Vector2(hw, hh))
					draw_texture_rect_region(tex, dst, src, Color(1, 1, 1, alpha2))

	world.ranch.draw_overlay(self)
	if world.player != null and world.player.has_method("draw_placement_preview"):
		world.player.draw_placement_preview(self)
	for fx in _impacts:
		_draw_impact(fx)

	for pt in _burst_particles:
		var a := clampf(1.0 - float(pt["age"]) / float(pt["max_age"]), 0.0, 1.0)
		var c: Color = pt["col"]
		c.a = a
		var sz := float(pt["size"])
		draw_rect(Rect2((pt["pos"] as Vector2) - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), c)

	var font := ThemeDB.fallback_font
	for ft in floating_texts:
		var alpha := clampf(1.35 - float(ft["age"]), 0.0, 1.0)
		var c2: Color = ft["col"]
		c2.a = alpha
		draw_string(font, ft["pos"] + Vector2(-77, 1), String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 156, 13, Color(0, 0, 0, alpha * 0.85))
		draw_string(font, ft["pos"] + Vector2(-78, 0), String(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, 156, 13, c2)
