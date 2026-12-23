extends RefCounted
## Shared pixel rig. All poses use a foot pivot. Right-facing joints are mirrored for left.
const TOPS := ["sea", "berry", "leaf", "sun"]
const STRIDE := [0, 0.72, 1.0, 0.72, 0, -0.72, -1.0, -0.72]
const LIFT := [0, 0, 0, 0, 0, 2, 3, 2]
const BOUNCE := [1, 1, 0, 0, 1, 1, 0, 0]
const REST := Vector2(0, -18)
const Timing := preload("res://scenes/entities/farmer_motion.gd")
var atlas: Dictionary
var _canvas: CanvasItem
var _base := Transform2D.IDENTITY
var _upper := Transform2D.IDENTITY
var _upper_local := Transform2D.IDENTITY
var _color: Color
var _face: String
var _skin: int
var _shirt: String
var _pants: String
var _boots: String
var _ring: String
var _hand: Vector2
var _grip := 0.0
var _tool_tip := Vector2.ZERO

func _init(sprites: Dictionary) -> void:
	atlas = sprites

static func _ease_out_cubic(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	var inv := 1.0 - c
	return 1.0 - inv * inv * inv

static func _ease_in_out_cubic(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return 4.0 * c * c * c if c < 0.5 else 1.0 - pow(-2.0 * c + 2.0, 3.0) * 0.5

func _part(id: String, at: Vector2, tint: Color = Color.WHITE) -> void:
	_canvas.draw_texture(atlas[id], at, _color * tint)

func _slot(eq: Dictionary, slot: String, fallback := "") -> String:
	var item = eq.get(slot)
	if item is Dictionary:
		return String(item.get("id", fallback))
	return fallback

const SKIN_ARM_TONES := [Color("#f5b882"), Color("#eea287"), Color("#cc784e"), Color("#8c493b")]
const SLEEVE_ARM_TONES := {
	"winter_coat": Color("#5d5bc2"),
	"diamond_armor": Color("#30adbf"),
	"linen_tunic": Color("#48a3b5")
}
const PANTS_TONES := {
	"plain": Color("#415476"),
	"work_pants": Color("#45475c"),
	"ranger_leggings": Color("#386943")
}

func _pants_col() -> Color:
	return PANTS_TONES.get(_pants, Color("#415476"))

func _arm_fill_col() -> Color:
	if SLEEVE_ARM_TONES.has(_shirt):
		return SLEEVE_ARM_TONES[_shirt]
	return SKIN_ARM_TONES[clampi(_skin, 0, SKIN_ARM_TONES.size() - 1)]

func _leg(x: float, lift: float, side_stride: float, far: bool, crouch_y: float = 0.0) -> void:
	var tint := Color("#c6b4bd") if far else Color.WHITE
	var foot := Vector2(x + side_stride, -6.0 - lift)
	var hip := Vector2(x, -13.0 + crouch_y * 0.65)
	var bend := (lift * 0.72 + crouch_y * 0.35) if _face == "right" else 0.0
	var knee := hip.lerp(foot, 0.48) + Vector2(bend, crouch_y * 0.15)
	var pcol := _pants_col() * tint * _color
	_canvas.draw_line(hip, knee, Color("#342135") * tint * _color, 5.0)
	_canvas.draw_line(knee, foot + Vector2(0.0, 2.0), Color("#342135") * tint * _color, 4.0)
	_canvas.draw_line(hip, knee, pcol, 2.6)
	_canvas.draw_line(knee, foot + Vector2(0.0, 2.0), pcol.darkened(0.12), 2.0)
	_part("leg_" + _pants, knee - Vector2(3.0, 3.0), tint)
	_part("boot_" + _boots + "_" + _face, foot - Vector2(3.0, 0.0), tint)

func _riding_legs(body: Vector2, mount_id: String, side: bool, _back: bool) -> void:
	var spread := 9.2 if mount_id == "ox" else (7.8 if mount_id == "falcon" else 7.6)
	var trim_col := Color("#e9c46a")
	var pcol := _pants_col() * _color
	if side:
		# 侧面骑姿：近侧腿屈膝前踩马镫，自然贴合坐骑腹侧鞍毯（鞍垫已由 MountPainter 分层绘制）
		var hip := body + Vector2(0.0, -12.0)
		var knee := body + Vector2(5.5, -8.5)
		var foot := body + Vector2(4.0, -1.5)
		_canvas.draw_line(hip, knee, Color("#342135") * _color, 5.2)
		_canvas.draw_line(knee, foot, Color("#342135") * _color, 4.2)
		_canvas.draw_line(hip, knee, pcol, 2.8)
		_canvas.draw_line(knee, foot, pcol.darkened(0.12), 2.1)
		_part("leg_" + _pants, knee - Vector2(3, 3))
		_part("boot_" + _boots + "_right", foot - Vector2(3, 1))
		# 垂挂镫皮与金属马镫
		if mount_id != "falcon":
			_canvas.draw_line(hip + Vector2(1, 0), foot + Vector2(0, 1.5), Color("#4a2d1b") * _color, 1.2)
			_canvas.draw_rect(Rect2(foot + Vector2(-1.5, 2.0), Vector2(4.5, 2.0)), trim_col * _color)
	else:
		# 正面/背面骑姿：双腿自然分跨坐骑两侧
		for s in [-1.0, 1.0]:
			var hip := body + Vector2(s * 3.0, -12)
			var knee := body + Vector2(s * spread, -8.5)
			var foot := body + Vector2(s * (spread + 0.8), -2.5)
			_canvas.draw_line(hip, knee, Color("#342135") * _color, 4.8)
			_canvas.draw_line(knee, foot, Color("#342135") * _color, 3.8)
			_canvas.draw_line(hip, knee, pcol, 2.5)
			_canvas.draw_line(knee, foot, pcol.darkened(0.12), 1.9)
			_part("leg_" + _pants, knee - Vector2(3, 3))
			_part("boot_" + _boots + "_" + _face, foot - Vector2(3, 1))

func _arm(from: Vector2, end: Vector2, far: bool, show_hand: bool = true) -> void:
	var shade := Color("#c7b4bf") if far else Color.WHITE
	var mid := from.lerp(end, 0.47)
	# 肘部微屈，避免手臂变成笔直一根棍子
	var arm_dir := end - from
	var bend_dir := Vector2(-arm_dir.y, arm_dir.x).normalized() if arm_dir.length_squared() > 1.0 else Vector2.ZERO
	var elbow := mid + bend_dir * (1.2 if _face == "right" else 0.6)
	var acol := _arm_fill_col() * _color * shade
	_canvas.draw_line(from, elbow, Color("#342135") * _color * shade, 4.0)
	_canvas.draw_line(elbow, end, Color("#342135") * _color * shade, 3.8)
	_canvas.draw_line(from, elbow, acol, 2.1)
	_canvas.draw_line(elbow, end, acol.lightened(0.05), 1.9)
	_part("sleeve_" + _shirt, elbow - Vector2(3.0, 4.0), shade)
	if show_hand:
		_part("hand_%d" % _skin, end - Vector2(3.0, 3.0), shade)

func _draw_cloak(cloak_id: String, body: Vector2, side: bool, back: bool, mb: float, sb: float, db: float, ride_mb: float, mounted: bool, flying_fast: bool, phase: float, elapsed: float, idle_weight: float) -> void:
	var key := "mantle_" + cloak_id
	if not atlas.has(key):
		return
	var tex: Texture2D = atlas[key]
	var sheet: Texture2D = tex.atlas if tex is AtlasTexture else tex
	var reg: Rect2 = tex.region if tex is AtlasTexture else Rect2(Vector2.ZERO, tex.get_size())
	var sz: Vector2 = sheet.get_size()
	if sz.x <= 0.0 or sz.y <= 0.0:
		return

	# 领口紧贴肩颈固定不脱位，仅下摆随速度与气流向后拉展、波浪飘动
	var anchor := body + Vector2(-10.2 if side else -10.0, -23.0)
	var w := reg.size.x
	var h := reg.size.y
	var u0 := reg.position.x / sz.x
	var u1 := reg.end.x / sz.x

	var speed_energy := clampf(
		mb * 0.55 + sb * 0.58 + db * 0.90 + (ride_mb * (1.15 if flying_fast else 0.72) if mounted else 0.0),
		0.0,
		1.55
	)
	var wave_freq := lerpf(3.2, 14.0, clampf(speed_energy, 0.0, 1.0))
	var segs := 6
	var cols := PackedColorArray([_color, _color, _color, _color])

	var prev_l := Vector2.ZERO
	var prev_r := Vector2.ZERO
	var prev_v := 0.0
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		# 顶部 0..0.18 为领口区，完全锁定在肩颈上；往下平滑过渡为飘动布料
		var flex := pow(maxf(0.0, (t - 0.18) / 0.82), 1.42)
		var w_phase := elapsed * wave_freq - t * 5.0
		var v := (reg.position.y + h * t) / sz.y
		var lx := anchor.x
		var rx := anchor.x + w
		var py := anchor.y + h * t

		if side:
			# 侧面：领口贴紧肩颈，中下摆随速度向背后舒展并带布料行波与轻微上扬
			var trail_x := -(speed_energy * 11.0 + 0.8 * idle_weight) * flex
			var lift_y := -(speed_energy * 4.4) * flex
			var ripple_y := sin(w_phase) * (0.45 + speed_energy * 2.1) * flex
			var ripple_x := cos(w_phase) * (0.35 + speed_energy * 1.15) * flex
			var hem_flare := speed_energy * 1.6 * flex
			lx += trail_x + ripple_x - hem_flare
			rx += trail_x * 0.86 + ripple_x * 0.85
			py += lift_y + ripple_y
		else:
			# 正面 / 背面：领口居中贴肩，下摆对称外张、随步伐轻微左右摆动并有上下微涌
			var sway_x := (sin(phase - t * 2.6) * mb * 2.1 + sin(w_phase) * (0.5 + speed_energy * 1.35)) * flex
			var flare := (speed_energy * 2.2 + 0.35 * sin(w_phase + 0.7)) * flex
			var lift_y := (-speed_energy * (2.8 if back else 1.8) + cos(w_phase) * (0.35 + speed_energy * 1.15)) * flex
			lx += sway_x - flare
			rx += sway_x + flare
			py += lift_y

		var cur_l := Vector2(lx, py)
		var cur_r := Vector2(rx, py)
		if i > 0:
			var pts := PackedVector2Array([prev_l, prev_r, cur_r, cur_l])
			var uvs := PackedVector2Array([
				Vector2(u0, prev_v),
				Vector2(u1, prev_v),
				Vector2(u1, v),
				Vector2(u0, v)
			])
			_canvas.draw_polygon(pts, cols, uvs, sheet)
		prev_l = cur_l
		prev_r = cur_r
		prev_v = v

func _draw_hand() -> void:
	_part("hand_%d" % _skin, _hand - Vector2(3.0, 3.0))
	if not _ring.is_empty():
		var c := Color(String(ItemDB.get_item(_ring).get("visual_color", "#fff2c2")))
		_canvas.draw_rect(Rect2(_hand, Vector2(2, 2)), c * _color)
		_canvas.draw_rect(Rect2(_hand, Vector2.ONE), Color.WHITE * _color)

func _slash_phase(u: float) -> float:
	return smoothstep(Timing.SLASH_CONTACT - 0.13, Timing.SLASH_CONTACT + 0.13, u)

func _thrust_phase(u: float) -> float:
	return smoothstep(0.16, Timing.SLASH_CONTACT, u) * (1.0 - smoothstep(0.39, 0.68, u))

func _bow_draw(u: float) -> float:
	return smoothstep(0.0, Timing.BOW_RELEASE, u) * (1.0 - smoothstep(Timing.BOW_RELEASE, Timing.BOW_RELEASE + 0.075, u))

func _swing_arc(aim: Vector2, progress: float, kind: String, combo: int, id: String) -> void:
	if progress < 0.18 or progress > 0.69:
		return
	var weapon := kind in ["weapon", "sickle"]
	var u := _slash_phase(progress) if weapon else _ease_out_cubic((progress - 0.22) / 0.27)
	var fade := smoothstep(0.18, 0.29, progress) * (1.0 - smoothstep(0.42, 0.69, progress))
	if fade < 0.015:
		return
	var radius := 41.0 if kind == "weapon" else 33.0
	var sweep := float(combo) if weapon else 1.0
	var end := aim.angle() + (lerpf(-1.22, 1.50, u) * sweep if weapon else lerpf(-1.48,0.28,u))
	var length := (1.91 if weapon else 1.12) * minf(1.0, u * 2.4)
	var origin := Vector2(0.0, -13.0)
	var tint := Color("#ffbc63")
	if kind == "pickaxe" or id.begins_with("diamond_"):
		tint = Color("#61eaff")
	elif kind == "sickle" or id == "venom_spear":
		tint = Color("#aefa78")
	elif weapon and not id.begins_with("gold_"):
		tint = Color("#99cfff")
	if id.ends_with("_spear"):
		var tip := origin + aim * (27.0 + 31.0 * _thrust_phase(progress))
		_canvas.draw_line(tip-aim*29, tip, Color(1,1,0.94,fade)*_color, 1.6)
		for side in [-1.0, 1.0]:
			var offset: Vector2 = aim.orthogonal() * side
			_canvas.draw_colored_polygon(PackedVector2Array([tip, tip-aim*19+offset*6, tip-aim*7+offset*3]),Color(tint,fade*0.9)*_color)
			_canvas.draw_line(tip-aim*24+offset*5,tip-aim*7+offset*4,Color(1,1,0.93,fade)*_color,1.3)
		return
	if length < 0.02:
		return
	# 剑光向尾端收细，亮边与刃尖同时经过瞄准方向。
	var last := Vector2.from_angle(end - sweep * length)
	var width := 0.2
	for i in range(1, 17):
		var k := i / 16.0
		var next := Vector2.from_angle(end - sweep * length * (1.0 - k))
		var broad := (7.2 if weapon else 4.2) * k * fade + 0.2
		var band := PackedVector2Array([origin+last*radius,origin+next*radius,
			origin+next*(radius-broad),origin+last*(radius-width)])
		_canvas.draw_colored_polygon(band, Color(tint, k*0.72*fade)*_color)
		_canvas.draw_line(origin+last*radius,origin+next*radius,Color(1,1,0.90,k*fade)*_color,0.65+1.85*k)
		if k > 0.35:
			_canvas.draw_line(origin+last*(radius+3.5),origin+next*(radius+3.5),Color(tint, k*fade*0.76)*_color,1.0)
		last = next
		width = broad

func _pose_hand(id: String, kind: String, body: Vector2, swing: float, action: String, u: float, aim: Vector2, combo: int, idle_sway: float, elapsed: float) -> void:
	var side := _face == "right"
	_hand = body + Vector2(8.0, -12.0 + idle_sway)
	_grip = 0.28 + idle_sway * 0.04
	if side:
		_hand.x = body.x + (4.0 if id.is_empty() else 9.0) - swing * 3.8
		_hand.y += absf(swing) * 0.8
	else:
		_hand.y += swing * 2.4
	if kind in ["axe", "pickaxe", "hoe", "sickle", "weapon", "fishing_rod", "torch"]:
		_hand.x += 2.0
		_grip = 0.4 if kind != "torch" else 0.2
		_grip -= swing * 0.14
	if kind == "watering_can":
		_grip = 0.03 - swing * 0.08
	if kind == "bow":
		_grip = 0.12
	match action:
		"axe", "pickaxe", "hoe", "sickle", "weapon", "charge":
			# 非对称发力节奏：慢蓄力抬手 -> 爆发下劈/横斩 -> 短暂跟进 -> 平滑收招
			var raise := smoothstep(0.0, 0.24, u)
			var strike := _ease_out_cubic((u - 0.22) / 0.20)
			var relax := _ease_in_out_cubic((u - 0.56) / 0.44)
			var jitter := Vector2.ZERO
			if action == "charge":
				raise = _ease_out_cubic(u)
				strike = 0.0
				relax = 0.0
				if u > 0.65:
					jitter = Vector2(sin(elapsed * 32.0), cos(elapsed * 27.0)) * (0.45 * (u - 0.65) / 0.35)
			var high := Vector2(5.5, -30.5)
			var raise_grip := -0.78
			var target := Vector2(0.0, -15.0) + aim * 14.5
			var angle := aim.angle() + PI * 0.5
			if _face == "up":
				angle = lerpf(0.0, aim.angle() + PI * 0.5, 0.35)
				target = Vector2(3.0, -23.0) + aim * 6.0
			elif _face == "down":
				angle = 2.62 + aim.x * 0.35
				target = Vector2(5.5, -6.5) + aim * 5.0
			if id.ends_with("_spear"):
				raise = smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.39, 0.75, u))
				strike = _thrust_phase(u)
				high = Vector2(0.0, -16.0) - aim * 6.5
				raise_grip = aim.angle() + PI * 0.5
				angle = raise_grip
				target = Vector2(0.0, -15.0) + aim * 21.0
			elif kind in ["weapon","sickle"]:
				var sweep := lerpf(-1.22, 1.18, _slash_phase(u)) * combo
				high = Vector2(0.0, -14.0) + aim.rotated(sweep) * (12.0 + 4.0 * sin(_slash_phase(u)*PI))
				raise_grip = aim.angle() + PI*0.5 + sweep
				raise = smoothstep(0.0, 0.19, u)
				strike = 0.0
			_hand = _hand.lerp(_hand.lerp(high, raise).lerp(target, strike), 1.0 - relax) + jitter
			_grip = lerpf(_grip, lerpf(lerpf(_grip, raise_grip, raise), angle, strike), 1.0 - relax)
		"watering_can", "refill":
			var tilt := _ease_out_cubic(u / 0.28) * (1.0 - _ease_in_out_cubic((u - 0.60) / 0.40))
			_hand += Vector2(2.5, -4.5 if action == "watering_can" else 5.0) * tilt
			_grip = (0.72 if action == "watering_can" else -0.32) * tilt
		"bow", "bow_charge":
			var draw_u := _ease_out_cubic(u) if action == "bow_charge" else _bow_draw(u)
			var kick := 0.0 if action == "bow_charge" else sin(PI * clampf((u-Timing.BOW_RELEASE) / 0.17, 0, 1))
			_hand = Vector2(0.0, -17.0) + aim * (12.0 + 2.0 * draw_u - 2.5 * kick)
			_grip = aim.angle()
		"plant", "pick", "place", "eat", "punch", "whistle":
			var curve := _ease_out_cubic(u / 0.35) * (1.0 - _ease_in_out_cubic((u - 0.45) / 0.55))
			var at := Vector2(6.0, -5.0) + aim * 5.5
			if action == "pick":
				curve = smoothstep(0.0, Timing.PICK_CONTACT - 0.12, u) * (1.0 - smoothstep(Timing.PICK_CONTACT, 1.0, u))
				at = Vector2(1.5, -5.5) + aim * 11.0
			elif action == "eat":
				at = Vector2(5.0, -23.0)
				curve = sin(u * PI)
			elif action == "whistle":
				at = Vector2(3.0, -25.0) + Vector2(sin(u * TAU * 3.0) * 1.0, -absf(sin(u * PI)) * 2.0)
				curve = sin(u * PI)
			elif action == "punch":
				curve = smoothstep(0.06,0.27,u) * (1.0 - smoothstep(0.34,0.86,u))
				if combo < 0:
					# 反手出拳时主手收防
					at = body + Vector2(2.0, -17.0)
				else:
					at = REST + aim * 16.5
			_hand = _hand.lerp(at, curve)
		"cast", "float", "bite", "reel":
			_hand = Vector2(7.0, -16.0 + idle_sway * 0.6)
			var angled := aim.angle() + PI * 0.5
			if action == "cast":
				var c := _ease_out_cubic(u / 0.62)
				_hand += Vector2(2.0 * c, -3.5 * sin(u * PI))
				_grip = lerpf(-0.65, angled, c)
			elif action == "reel":
				var r := _ease_out_cubic(u / 0.80)
				_hand += Vector2(-1.5 * r, -2.0 * sin(u * PI))
				_grip = lerpf(angled, -0.50, r)
			elif action == "bite":
				_hand.y += sin(elapsed * 26.0) * 1.1
				_grip = angled - 0.22 + sin(elapsed * 26.0) * 0.08
			else:
				_grip = angled - 0.22 + sin(elapsed * 2.6) * 0.03

func _held(id: String, kind: String, action: String, u: float, time: float, aim: Vector2) -> void:
	if id == "cast_net" and action in ["cast","float","reel"]:
		return
	if id.is_empty() or action in ["pick", "place", "plant", "punch"]:
		return
	var tool: Texture2D = atlas.get("tool_" + String(ItemDB.get_item(id).get("visual_base", id)))
	if kind == "sickle":
		tool = ArtDB.kitchen["tool_sickle"]
	if tool == null:
		var tex := ArtDB.get_item_icon(id)
		if tex != null:
			var d := 12.0 if action == "eat" else 14.0
			_canvas.draw_texture_rect(tex, Rect2(_hand - Vector2(d * 0.5, d * 0.5), Vector2(d, d)), false, _color)
		return
	var pivot := Vector2(12, 21)
	if kind == "watering_can":
		pivot = Vector2(3, 9)
	elif kind == "bow":
		pivot = Vector2(12, 15)
	elif kind == "fishing_rod":
		pivot = Vector2(11, 23)
	var local := Transform2D(_grip, _hand)
	_canvas.draw_set_transform_matrix(_upper * local)
	if kind == "bow" and action in ["bow", "bow_charge"]:
		# 裁去静止弓弦，弦、拉弦手和羽箭使用同一个拉距。
		_canvas.draw_texture_rect_region(tool,Rect2(-9,-15,13,30),Rect2(3,0,13,30),_color)
		var bdraw := _ease_out_cubic(u) if action == "bow_charge" else _bow_draw(u)
		var nock := Vector2(-9.0 - bdraw*11.0, 0)
		for side in [-1,1]:
			_canvas.draw_line(Vector2(-9,14*side),nock,Color("#fff4d3")*_color,1.0)
		if action == "bow_charge" or u < Timing.BOW_RELEASE:
			var full := action == "bow_charge" and u >= 0.999
			_canvas.draw_line(nock,nock+Vector2(26,0),Color("#fff3a8" if full else "#ffe1a0")*_color,2.0 if full else 1.6)
			_canvas.draw_colored_polygon(PackedVector2Array([nock+Vector2(29 if full else 28,0),nock+Vector2(22,-3.4 if full else -3.0),nock+Vector2(22,3.4 if full else 3.0)]),Color("#fff59d" if full else "#ebfeff")*_color)
			_canvas.draw_line(nock-Vector2(2,2),nock+Vector2(3,0),Color("#ffb300" if full else "#ff7961")*_color,2)
			if full:
				var tip_p := nock + Vector2(27.5, 0)
				var gl := 3.2 + sin(time * 16.0) * 1.1
				_canvas.draw_line(tip_p - Vector2(gl, 0), tip_p + Vector2(gl, 0), Color("#fffde7") * _color, 1.4)
				_canvas.draw_line(tip_p - Vector2(0, gl), tip_p + Vector2(0, gl), Color("#ffd54f") * _color, 1.4)
	else:
		_canvas.draw_texture(tool, -pivot, _color)
	if id in ["fang_spear","venom_spear"]:
		_canvas.draw_line(Vector2(0,-20),Vector2(0,-12),Color("#a2ed60" if id=="venom_spear" else "#ffe296")*_color,2.5)
	if kind == "torch":
		_canvas.draw_texture_rect(ArtDB.valley["fire_%d" % (floori(time * 12) % 8)], Rect2(-6, -26, 12, 16), false, _color)
	_canvas.draw_set_transform_matrix(_upper)
	_tool_tip = _upper_local * local * (Vector2(18, 1) - pivot)
	if action == "watering_can" and u > 0.22 and u < 0.88:
		var spout := local * (Vector2(25, 6) - pivot)
		for j in 8:
			var v := fmod(u * 3.2 + j * 0.128, 1.0)
			var to := Vector2(0, -4) + aim * 30.0 + Vector2(j % 3 * 3 - 4, 4)
			var pos := spout.lerp(to, v) - Vector2(0, 6.0 * sin(PI * v))
			_canvas.draw_rect(Rect2(pos, Vector2(2, 3)), Color("#b1f6ff") * _color)

func paint(canvas: CanvasItem, origin: Vector2, direction: String, equipment: Dictionary, look: Dictionary, scale: float, tint: Color, pose: Dictionary) -> Vector2:
	_canvas = canvas
	_color = tint
	_face = "right" if direction == "left" else direction
	var mirror := -1.0 if direction == "left" else 1.0
	var sq := clampf(float(pose.get("squash", 0.0)), -0.22, 0.22)
	var flip_sq := clampf(float(pose.get("flip_squeeze", 1.0)), 0.45, 1.0)
	var sx := scale * mirror * flip_sq * (1.0 - sq * 0.65)
	var sy := scale * (1.0 + sq * 0.75)
	_base = Transform2D(0.0, Vector2(sx, sy), 0.0, origin)
	_canvas.draw_set_transform_matrix(_base)

	_skin = int(look.skin)
	_shirt = _slot(equipment, "shirt", TOPS[int(look.shirt)])
	_pants = _slot(equipment, "pants", "plain")
	_boots = _slot(equipment, "boots", "plain")
	_ring = _slot(equipment, "ring")
	var hat := _slot(equipment, "hat")
	var cloak := _slot(equipment, "cloak")
	var elapsed := float(pose.get("time", 0.0))
	var riding := String(pose.get("riding", ""))
	var mounted := not riding.is_empty()
	var has_continuous := pose.has("gait_phase")
	var step := -1 if mounted else int(pose.get("step", -1))
	var phase := float(pose.get("gait_phase", 0.0))
	var mb := 0.0 if mounted else float(pose.get("move_blend", 1.0 if step >= 0 else 0.0))
	var running := bool(pose.get("sprint", false))
	var sb := float(pose.get("sprint_blend", 1.0 if running else 0.0))
	var snb := float(pose.get("sneak_blend", 0.0))
	var ride_moving := bool(pose.get("ride_moving", false))
	var ride_mb := float(pose.get("ride_move_blend", 1.0 if ride_moving else 0.0))
	var dash := float(pose.get("dash", 0.0))
	var db := float(pose.get("dash_blend", 1.0 if dash > 0.0 else 0.0))
	var pose_tilt := float(pose.get("tilt", 0.0))
	var combo := int(pose.get("combo", 1))
	var u := float(pose.get("progress", 0.0))
	var action := String(pose.get("action", ""))
	var id := String(pose.get("id", ""))
	var kind := String(ItemDB.get_item(id).get("tool_type", ""))
	var aim: Vector2 = pose.get("aim", Vector2.DOWN)
	aim.x *= mirror
	var side := _face == "right"
	var back := _face == "up"

	# 连续步态周期（老调用方未传 gait_phase 时回退到原数组）
	var swing := 0.0
	var jump := 0.0
	if not mounted:
		if has_continuous:
			swing = sin(phase) * mb
			jump = pow(absf(cos(phase)), 1.25) * mb * lerpf(1.15, 2.35, sb) * (1.0 - snb * 0.65)
		elif step >= 0:
			swing = float(STRIDE[step])
			jump = float(BOUNCE[step]) * (2.0 if running else 1.0)

	# 身体前倾、下蹲与动作跟随
	var lean := lerpf(0.55, 2.35, sb) * mb + db * 3.8 + snb * 1.4
	if mounted:
		var air_or_fast := 1.0 if riding == "falcon" else sb
		lean = lerpf(0.45, lerpf(1.4, 2.8, air_or_fast), ride_mb)
	var crouch := snb * 2.4 + db * 3.6
	var action_tilt := 0.0
	if action in ["plant", "pick", "place", "refill"]:
		var ac := sin(u * PI)
		crouch += 4.2 * ac
		lean += ac * 2.6
		action_tilt += 0.14 * ac
	elif action in ["axe", "pickaxe", "hoe", "sickle", "weapon", "punch"]:
		var windup := smoothstep(0.0, 0.24, u) * (1.0 - smoothstep(0.22, 0.40, u))
		var strike_u := _ease_out_cubic((u - 0.22) / 0.20) * (1.0 - _ease_in_out_cubic((u - 0.56) / 0.44))
		crouch += 2.4 * strike_u - 0.8 * windup
		lean += 2.6 * strike_u - 1.2 * windup
		action_tilt += 0.16 * strike_u - 0.11 * windup
	elif action == "charge":
		var cu := _ease_out_cubic(u)
		crouch += cu * 2.4
		action_tilt -= 0.09 * cu
	elif action in ["bow", "bow_charge"]:
		var draw_u := _ease_out_cubic(u) if action == "bow_charge" else _bow_draw(u)
		lean -= 1.3 * draw_u
		crouch += 1.2 * draw_u
		action_tilt -= 0.08 * draw_u
	elif action == "whistle":
		var wu := sin(u * PI)
		crouch -= 1.6 * wu
		action_tilt -= 0.08 * wu

	# 连续柔和呼吸（待机与纸娃娃均有细腻呼吸感，不再 0/1 跳变）
	var idle_weight := 1.0 - clampf(mb + ride_mb * 0.7, 0.0, 1.0)
	var breath_body := sin(elapsed * 2.8) * 0.45 * idle_weight
	var breath_head := sin(elapsed * 2.8 - 0.55) * 0.65 * idle_weight
	var idle_sway := sin(elapsed * 2.8 - 0.9) * 0.50 * idle_weight

	var body := Vector2(lean if side else 0.0, crouch - jump + breath_body)

	# 脚底阴影（随起跳微缩）
	if not mounted:
		var sh_scale := 1.0 - clampf(jump * 0.04, 0.0, 0.14)
		if absf(sh_scale - 1.0) > 0.005:
			var sh_mat := Transform2D(0.0, Vector2(sh_scale, sh_scale), 0.0, Vector2(0.0, 0.0))
			_canvas.draw_set_transform_matrix(_base * sh_mat)
			_part("foot_shadow", Vector2(-12.0, -5.0))
			_canvas.draw_set_transform_matrix(_base)
		else:
			_part("foot_shadow", Vector2(-12.0, -5.0))

	# 腿部绘制在 _base（保证落脚紧贴地面）
	if mounted:
		_riding_legs(body, riding, side, back)
	else:
		var feet := lerpf(3.2, 5.4, sb) * (1.0 - snb * 0.35)
		for i in [-1, 1]:
			var leg_lift := 0.0
			var leg_stride := 0.0
			if has_continuous:
				var leg_phase := phase + (PI if i < 0 else 0.0)
				leg_lift = maxf(0.0, cos(leg_phase)) * mb * lerpf(2.8, 4.5, sb) * (1.0 - snb * 0.45)
				if side:
					leg_stride = sin(leg_phase) * mb * feet
				else:
					leg_lift += maxf(0.0, -sin(leg_phase)) * mb * 1.1
			elif step >= 0:
				leg_lift = float(LIFT[(step + (4 if i < 0 else 0)) % 8])
				if running:
					leg_lift *= 1.5
				if not side:
					leg_lift += maxf(0.0, -swing * i) * 1.5
				leg_stride = swing * i * feet if side else 0.0
			if side:
				var plant := sin(PI*u) if action in ["weapon","bow","punch","axe","pickaxe","hoe"] else 0.0
				leg_stride += i * 2.5 * plant * (1.0 - mb)
				leg_stride = lerpf(leg_stride, i * 6.3, db)
				leg_lift = lerpf(leg_lift, 2.5 if i < 0 else 0.0, db)
			_leg(i * (1.0 if side else 3.0), leg_lift, leg_stride, i < 0 and side, crouch)

	# 上半身围绕髋关节做自然倾斜与动作旋转
	var torso_rot := 0.0
	if mounted:
		torso_rot = lerpf(0.02, 0.075, ride_mb) + action_tilt * 0.7
	elif side:
		torso_rot = 0.045 * mb + 0.075 * sb + 0.13 * db + 0.055 * snb + pose_tilt * mirror * 0.55 + action_tilt
	else:
		torso_rot = sin(phase) * 0.032 * mb + pose_tilt * 0.45 + (action_tilt * 0.35 * signf(aim.x if absf(aim.x) > 0.1 else 1.0))
	torso_rot = clampf(torso_rot, -0.26, 0.28)
	var hip_pivot := body + Vector2(0.0, -12.0)
	_upper_local = Transform2D(0.0, hip_pivot) * Transform2D(torso_rot, Vector2.ZERO) * Transform2D(0.0, -hip_pivot)
	_upper = _base * _upper_local
	_canvas.draw_set_transform_matrix(_upper)

	# 头部、帽子、斗篷带相位滞后（二次运动）
	var head_lag := (pow(absf(cos(phase - 0.55)), 1.2) * mb * lerpf(0.55, 1.1, sb)) if (has_continuous and not mounted) else 0.0
	var hat_lag := (pow(absf(cos(phase - 0.90)), 1.2) * mb * lerpf(0.45, 0.95, sb)) if (has_continuous and not mounted) else 0.0
	var head_fwd := (lerpf(0.3, 1.25, sb) * mb + db * 1.2) if side else 0.0
	if mounted and side:
		head_fwd = 1.0 * ride_mb
	var head := body + Vector2(head_fwd, -40.0 - breath_head - head_lag * 0.55)
	var blink := int(fmod(elapsed + 0.4, 3.71) < 0.11 or pose.get("hurt", false))
	var hair_key := "hair_%s_%d_%d" % [_face, int(look.style), int(look.hair)]

	var hat_sway := sin(phase - 0.85) * mb * lerpf(0.8, 1.8, sb) if (has_continuous and not mounted) else 0.0
	var flying_fast := mounted and (riding == "falcon" or running)
	if not cloak.is_empty() and not back:
		_draw_cloak(cloak, body, side, back, mb, sb, db, ride_mb, mounted, flying_fast, phase, elapsed, idle_weight)

	_pose_hand(id, kind, body, swing, action, u, aim, combo, idle_sway, elapsed)

	# 副手自然摆动与挥砍平衡配合
	var far_hand := body + Vector2(-8.0, -12.0 - swing * 2.4 - idle_sway * 0.8)
	if side:
		far_hand = body + Vector2(2.0 + swing * 5.2, -13.0 + absf(swing) * 0.7 - idle_sway * 0.6)
	if mounted and action.is_empty():
		var rein_bob := sin(elapsed * lerpf(6.5, 11.0, sb)) * lerpf(0.3, 1.2, ride_mb)
		if side:
			_hand = body + Vector2(9.5, -14.0 + rein_bob)
			far_hand = body + Vector2(8.0, -15.0 + rein_bob)
		else:
			_hand = body + Vector2(6.0, -13.0 + rein_bob)
			far_hand = body + Vector2(-6.0, -13.0 + rein_bob)
		# 绘制手握的皮质缰绳精确连接至坐骑笼头衔铁（将 _base 坐标转换到 _upper 局部空间）
		var rein_col := Color("#4e2d1a") * _color
		if pose.has("bridle_local") and (side or not back):
			var br: Vector2 = _upper_local.affine_inverse() * Vector2(pose["bridle_local"])
			if side:
				_canvas.draw_line(_hand, br, rein_col, 1.45)
				_canvas.draw_line(far_hand, br + Vector2(0, -1), rein_col, 1.2)
			else:
				_canvas.draw_line(_hand, br + Vector2(4.0, 0.0), rein_col, 1.3)
				_canvas.draw_line(far_hand, br + Vector2(-4.0, 0.0), rein_col, 1.3)
		elif side:
			var bridle := body + Vector2(18.0 if riding == "horse" else 16.0, -11.0)
			_canvas.draw_line(_hand, bridle, rein_col, 1.4)
			_canvas.draw_line(far_hand, bridle + Vector2(0, -1), rein_col, 1.2)
		elif not back:
			_canvas.draw_line(_hand, body + Vector2(8.0, -5.0), rein_col, 1.3)
			_canvas.draw_line(far_hand, body + Vector2(-8.0, -5.0), rein_col, 1.3)
	elif action in ["bow", "bow_charge"]:
		var bdraw2 := _ease_out_cubic(u) if action == "bow_charge" else _bow_draw(u)
		far_hand = _hand - aim * (9.0 + 10.5 * bdraw2)
	elif action == "weapon" and id.ends_with("_spear"):
		far_hand = far_hand.lerp(_hand - aim * 10.0, _thrust_phase(u))
	elif action in ["charge", "cast", "float", "bite", "reel"]:
		far_hand = _hand + Vector2(-4.0, 2.0)
	elif action == "punch" and combo < 0:
		var pc := smoothstep(0.06,0.27,u) * (1.0 - smoothstep(0.34,0.86,u))
		far_hand = far_hand.lerp(REST + aim * 16.5, pc)
	elif action in ["axe", "pickaxe", "hoe", "sickle", "weapon", "punch"]:
		var windup := smoothstep(0.0, 0.24, u) * (1.0 - smoothstep(0.22, 0.40, u))
		var strike_u := _ease_out_cubic((u - 0.22) / 0.20) * (1.0 - _ease_in_out_cubic((u - 0.56) / 0.44))
		far_hand += Vector2(3.0 * windup - 4.5 * strike_u, -2.5 * windup + 2.0 * strike_u)

	_arm(body + Vector2(-5.0, -20.0), far_hand, true)
	if back:
		_arm(body + Vector2(5.0, -20.0), _hand, false)
		if not (mounted and action.is_empty()):
			_held(id, kind, action, u, elapsed, aim)
	_part("coat_%s_%s" % [_shirt, _face], body + Vector2(-8.0, -24.0))
	if back and not cloak.is_empty():
		_draw_cloak(cloak, body, side, back, mb, sb, db, ride_mb, mounted, flying_fast, phase, elapsed, idle_weight)
	_part("face_%s_%d_%d" % [_face, _skin, blink], head + Vector2(-12.0, 0.0))
	_part(hair_key, head + Vector2(-12.0, 0.0))
	if not hat.is_empty():
		_part(hat + "_" + _face, head + Vector2(-14.0 - hat_sway * 0.25, -3.0 - hat_lag * 0.55))
	if not back:
		_arm(body + Vector2(2.0 if side else 5.0, -19.0), _hand, false, false)
		if not (mounted and action.is_empty()):
			_held(id, kind, action, u, elapsed, aim)
		_draw_hand()
	elif not _ring.is_empty():
		_draw_hand()
	if action in ["axe", "pickaxe", "hoe", "sickle", "weapon"]:
		_canvas.draw_set_transform_matrix(_base)
		_swing_arc(aim, u, kind, combo, id)
	_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	_canvas = null
	return _base * _tool_tip
