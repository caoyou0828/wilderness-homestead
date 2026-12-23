extends RefCounted
## 以脚下为锚点。图鉴、伙伴、山道与野外共用同一套分镜和刀光。
const Attack := preload("res://scenes/entities/wild_attack.gd")
const INK := Color("#401c30")
const LIGHT := Color("#fff4cb")

static func pose(phase: String, t: float) -> int:
	if phase == "windup":
		return 0 if t < 0.23 else (1 if t < 0.58 else 2)
	if phase == "strike":
		return 3 + mini(3, floori(t * 4.0))
	return 7 if t < 0.42 else 8

static func _chevron(c: CanvasItem, x: float, y: float, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(x - 5, y - 4), Vector2(x, y), Vector2(x - 5, y + 4)])
	c.draw_polyline(pts, INK, 4)
	c.draw_polyline(pts, col, 2)

static func _burst(c: CanvasItem, p: Vector2, t: float, col: Color, count: int = 7) -> void:
	for i in count:
		var d := Vector2.RIGHT.rotated(TAU * float(i) / count + 0.27)
		var tip := p + d * ((17.0 if i % 2 else 11.0) * t + 4.0)
		c.draw_line(tip - d * (1.0 - t) * 7.0, tip, Color(col, (1.0 - t) * col.a), 2)

static func _mesh(c: CanvasItem, p: Vector2, radius: float, fade: float) -> void:
	var silk := Color(Color("#e1f6ff"), fade)
	for i in 8:
		c.draw_line(p, p + Vector2.RIGHT.rotated(i * PI / 4.0) * radius, silk, 1)
	for fraction in [0.35, 0.68, 1.0]:
		c.draw_arc(p, radius * fraction, 0, TAU, 9, silk, 1.5)

# 红边表示固定危险区域，亮条随蓄力推进。进攻方向旋转到局部 +X。
static func warning(c: CanvasItem, key: String, at: Vector2, dir: Vector2, length: float, t: float, released: bool = false) -> void:
	var spec: Dictionary = Attack.MOVES[key]
	var col := Color(spec.color)
	var fill := Color(col, 0.12 + t * 0.14)
	var border := Color(col.lightened(0.28), 0.94)
	var r := float(spec.reach)
	var end := Vector2(length, 0)
	c.draw_set_transform(at, dir.angle())
	match String(spec.shape):
		"rush":
			var w := float(spec.width)
			var box := Rect2(0, -w, length + 14.0, w * 2)
			c.draw_rect(box, fill)
			c.draw_rect(box, Color(INK, 0.73), false, 3)
			c.draw_rect(box, border, false, 1.4)
			for side: int in [-1, 1]:
				c.draw_line(Vector2(0, w * side), Vector2((length + 14) * t, w * side), LIGHT, 2)
			for i in range(28, int(length) + 12, 24):
				_chevron(c, float(i), 0, LIGHT if i < (length + 14) * t else col)
		"lob", "splash":
			c.draw_circle(end, r, fill)
			c.draw_arc(end, r, 0, TAU, 36, INK, 3.5)
			c.draw_arc(end, r, 0, TAU, 36, border, 1.6)
			c.draw_arc(end, maxf(2, r * (1.0 - t)), 0, TAU, 26, LIGHT, 1.5)
			for i in 4:
				var v := Vector2.RIGHT.rotated(i * PI * 0.5)
				c.draw_line(end + v * (r - 5.0), end + v * (r + 3.0), LIGHT, 2)
			if key == "web":
				_mesh(c, end, 10, 0.75)
		_:
			if length > 0.0:
				c.draw_dashed_line(Vector2.ZERO, end, Color(INK, 0.85), 3, 5)
				c.draw_dashed_line(Vector2.ZERO, end, border, 1.5, 5)
			var half := deg_to_rad(float(spec.arc))
			var outline := PackedVector2Array([end])
			for i in 21:
				outline.append(end + Vector2.RIGHT.rotated(lerpf(-half, half, i / 20.0)) * r)
			c.draw_colored_polygon(outline, fill)
			outline.append(end)
			c.draw_polyline(outline, Color(INK, 0.87), 3.4)
			c.draw_polyline(outline, border, 1.6)
			if t > 0.01:
				c.draw_arc(end, r - 3, -half, lerpf(-half, half, t), 18, LIGHT, 2)
			_chevron(c, length + r - 8, 0, col)
	c.draw_set_transform(Vector2.ZERO)
	if not released:
		var p := at + Vector2(0, -43)
		c.draw_rect(Rect2(p - Vector2(10, 2), Vector2(20, 5)), INK)
		c.draw_rect(Rect2(p - Vector2(9, 1), Vector2(18 * t, 3)), col.lightened(t * 0.4))

static func _height(key: String, phase: String, t: float) -> float:
	if key == "bee":
		return 9.0 + sin(t * TAU * 2) * 2.0
	if key == "bat":
		return 8.0 + (t * 14.0 if phase == "windup" else (maxf(0, 1.0 - t * 2.0) * 14.0 if phase == "strike" else 0.0))
	if phase != "strike":
		return 0.0
	if key == "forest_slime":
		return sin(PI * t) * 32
	if Attack.MOVES[key].shape == "leap":
		return sin(PI * minf(1.0, t / 0.7)) * (17.0 if key in ["lynx", "wild_goat"] else 11.0)
	return 0.0

static func body(c: CanvasItem, key: String, phase: String, t: float, dir: Vector2, foot: Vector2, tint: Color = Color.WHITE, crest: Color = Color.TRANSPARENT) -> void:
	var frame := pose(phase, t)
	var vertical := absf(dir.y) > absf(dir.x) and key != "forest_slime"
	var side_key := "strike/%s/%d" % [key, frame]
	var view_key := "strike/%s/%s/%d" % [key, "up" if dir.y < 0.0 else "down", frame] if vertical else side_key
	var tex: Texture2D = ArtDB.animals.get(view_key, ArtDB.animals.get(side_key))
	if tex == null:
		return
	var lifted := _height(key, phase, t)
	var weight := 1.0 if key in ["bison", "bear", "rock_boar"] else (0.55 if key == "bee" else 0.79)
	c.draw_set_transform(foot, 0, Vector2(1.0, 0.32))
	c.draw_circle(Vector2.ZERO, (18.0 - lifted * 0.21) * weight, Color("#23192d68"))
	var sign_x := -1.0 if not vertical and dir.x < 0 else 1.0
	var shift := 0.0
	if phase == "windup":
		shift = -3.0 * t
	elif phase == "strike" and Attack.MOVES[key].shape == "arc":
		shift = 6.0 * sin(t * PI)
	var pos := foot + dir * shift - Vector2(0, lifted)
	var tilt := dir.y * sign_x * (0.42 if phase == "strike" else 0.20)
	if vertical:
		tilt = -dir.x * signf(dir.y) * (0.48 if phase == "strike" else 0.26)
	var scale_by := (1.25 if key == "rock_boar" else 1.13) if crest.a > 0.0 else preload("res://assets/fauna_art.gd").size_of(key)
	c.draw_set_transform(pos.round(), tilt, Vector2(sign_x, 1) * scale_by)
	c.draw_texture(tex, Vector2(-36, -54), tint)
	if crest.a > 0.0:
		for i in 4:
			var p := Vector2(i*5-13,-17 + (4 if frame in [1,2,7] else 0))
			var apex := p + Vector2(-5,-8-i)
			c.draw_colored_polygon(PackedVector2Array([p,apex,p+Vector2(6,0)]),INK)
			c.draw_colored_polygon(PackedVector2Array([p+Vector2(1,0),apex+Vector2(2,2),p+Vector2(5,0)]),crest.darkened(0.23))
			c.draw_line(apex+Vector2(1,1),p+Vector2(4,-1),crest,1.3)
	c.draw_set_transform(Vector2.ZERO)

static func _slash(c: CanvasItem, angle: float, r: float, span: float, col: Color, thickness: float) -> void:
	for i in 8:
		var a := angle - span * float(8 - i) / 8.0
		var b := a + span / 8.0
		c.draw_line(Vector2.RIGHT.rotated(a) * r, Vector2.RIGHT.rotated(b) * r, Color(col, col.a * (i + 1) / 8.0), maxf(1.0, thickness * i / 7.0))

static func effects(c: CanvasItem, key: String, phase: String, t: float, foot: Vector2, dir: Vector2, end: Vector2, hit: bool) -> void:
	var spec: Dictionary = Attack.MOVES[key]
	var col := Color(spec.color)
	var r := float(spec.reach)
	var pivot := foot + Vector2.UP * 8
	if phase == "windup":
		if key in ["bison", "rock_boar", "oak_boar", "wild_goat"]:
			for i in 6:
				var u := fposmod(t * 2 + i * 0.17, 1.0)
				var p := foot - dir * (u * 21 + 6) - Vector2(0, sin(PI * u) * (4 + i % 3))
				c.draw_circle(p, 1 + u * 2, Color(Color("#e4bf91"), 1.0 - u))
		if t > 0.63:
			var glint := pivot + dir * 12.0 + Vector2.UP * (_height(key, phase, t) + (21 if key == "scorpion" else 6))
			_burst(c, glint, (t - 0.63) / 0.37, col, 4)
			c.draw_circle(glint, 1.9, LIGHT)
		return
	if phase == "recover":
		if spec.shape in ["splash", "lob"]:
			var u := minf(1.0, t * 2.3)
			c.draw_arc(end, r * (0.68 + u * 0.5), 0, TAU, 32, Color(col, 1.0 - u), 3)
			if key == "web":
				_mesh(c, end, r, 1.0 - t)
			else:
				_burst(c, end, u, col, 12)
		elif t < 0.36:
			_burst(c, pivot + dir * 22.0, t / 0.36, LIGHT if hit else Color("#ddbb9166"))
		return
	if key == "web":
		var p := pivot.lerp(end, t) + Vector2.UP * (sin(PI * t) * 25.0)
		c.draw_line(pivot, p, Color("#e5faff86"), 1)
		c.draw_circle(p, 4, Color("#a4d0e8"))
		_mesh(c, p, 5.0 + t * 8, 1.0)
		return
	var u := clampf((t - 0.55) / 0.45, 0, 1) if spec.shape == "leap" else t
	var alpha := sin(u * PI)
	c.draw_set_transform(pivot - Vector2(0, _height(key, phase, t)), dir.angle())
	if spec.shape in ["rush", "leap"]:
		for i in 4:
			var p := Vector2(-12 + 3 * i, (i - 1.5) * 5.0)
			c.draw_line(p, p - Vector2(11.0 + 17.0 * sin(t * PI), 0), Color(col, 0.73 * sin(t * PI)), 2)
	match key:
		"lynx", "bear":
			var swing := Attack.sweep_angle(key, t)
			for i in 3:
				_slash(c, swing - i * 0.05, r - 4 - i * 5, 1.2, Color(LIGHT if i == 1 else col, alpha), 3)
		"crab", "wolf", "dog", "snapper", "spider", "bat":
			for side: float in [-1.0, 1.0]:
				var front := (0.85 - 0.91 * smoothstep(0.0, 0.67, u)) * side
				var reach := 24.0 if key == "bat" else r - 4.0
				_slash(c, front, reach, -0.59 * side, Color(LIGHT, alpha), 4)
				_slash(c, front, reach - 3, -0.48 * side, Color(col, alpha), 2)
		"scorpion", "bee":
			var reach := 23.0 if key == "bee" else 13.0 + (r - 13) * sin(PI * t)
			c.draw_colored_polygon(PackedVector2Array([Vector2(9,-5), Vector2(reach,0), Vector2(9,5)]), Color(col, 0.85))
			c.draw_line(Vector2(12,0), Vector2(reach,0), LIGHT, 2)
		"wild_goat", "rock_boar", "oak_boar", "bison":
			_slash(c, 0.74, 24, 1.48, Color(LIGHT, alpha), 4)
			_slash(c, 0.65, 27, 1.3, Color(col, alpha), 2)
	c.draw_set_transform(Vector2.ZERO)

static func draw(c: Node2D, attack, foot: Vector2 = Vector2.ZERO, tint: Color = Color.WHITE, crest: Color = Color.TRANSPARENT) -> void:
	var t: float = attack.progress()
	var start: Vector2 = foot + (attack.origin - c.global_position)
	var end: Vector2 = foot + (attack.destination - c.global_position)
	if attack.phase == "windup" or (attack.phase == "strike" and attack.move.shape in ["lob", "leap", "splash"]):
		var released: bool = attack.phase == "strike"
		warning(c, attack.key, start, attack.direction, start.distance_to(end), 1.0 if released else t, released)
	body(c, attack.key, attack.phase, t, attack.direction, foot, tint, crest)
	effects(c, attack.key, attack.phase, t, foot, attack.direction, end, attack.connected)


static func ailments(c: CanvasItem, web: float, poison: float) -> void:
	if web > 0.0:
		var fade := minf(1.0, web * 3.0)
		c.draw_set_transform(Vector2(0,-1), 0.0, Vector2(1,0.48))
		_mesh(c, Vector2.ZERO, 16.0, fade * 0.75)
		c.draw_set_transform(Vector2.ZERO)
		for side: float in [-1.0,1.0]:
			c.draw_line(Vector2(-side * 10.0, -3),Vector2(side * 6.0, -12),Color(0.92,0.98,1.0,fade * 0.85),1.5)
	if poison > 0.0:
		for i in 5:
			var t := fposmod(1.0 - poison * 1.2 + i * 0.21,1.0)
			var dx := sin(i * 8.7 + t * 4.0) * 3.0 + (-10 if i % 2 else 10)
			var p := Vector2(dx, -8.0 - t * 26.0)
			var alpha := sin(PI * t) * minf(1, poison * 2.0)
			c.draw_circle(p, 2.4, Color(0.21,0.37,0.22,alpha))
			c.draw_circle(p, 1.65, Color(0.68,0.96,0.23,alpha))
			c.draw_circle(p - Vector2.ONE,0.75,Color(0.93,1,0.70,alpha))
