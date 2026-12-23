extends RefCounted
## 独立多关节动物绘制器：
## - 四足动物：远侧双腿 → 躯干 → 近侧双腿 分层绘制，区分「四拍对角漫步」与「前后成对腾跃奔跑(脊柱俯仰+伸展收拢)」
## - 兔类：独立强壮后蹬腿 + 前爪，区分轻跳与大跨度受惊飞跃
## - 禽类：独立双足交替迈步，奔跑时前倾振翅
## - 蜜蜂：独立紧凑蜂身（缩小比例）+ 背部高频独立透明双翼（身体不随翅变形）
## - 蝙蝠/猫头鹰：独立躯干 + 双节曲腕扇动翅膀
## - 节肢/甲壳类：六足/四足交替三角步态

const OUTLINE := Color("#33202d")

const QUAD_RIGS := {
	"cow": {"hx": -9.5, "fx": 4.5, "hy": -11.0, "fy": -11.0, "w": 3.4, "c": Color("#fff7ea"), "h": Color("#4d3838"), "sw": 5.0, "sr": 8.2, "lw": 2.4, "lr": 4.8},
	"sheep": {"hx": -9.0, "fx": 4.0, "hy": -11.0, "fy": -11.0, "w": 3.0, "c": Color("#694c44"), "h": Color("#382927"), "sw": 4.6, "sr": 7.8, "lw": 2.4, "lr": 4.6},
	"pig": {"hx": -9.0, "fx": 4.0, "hy": -10.0, "fy": -10.0, "w": 3.0, "c": Color("#f7a399"), "h": Color("#8c5454"), "sw": 4.4, "sr": 7.6, "lw": 2.2, "lr": 4.4},
	"goat": {"hx": -8.5, "fx": 4.0, "hy": -11.0, "fy": -11.0, "w": 2.6, "c": Color("#f0dec2"), "h": Color("#3d2e2b"), "sw": 5.0, "sr": 8.8, "lw": 2.8, "lr": 5.4},
	"wild_goat": {"hx": -8.5, "fx": 4.0, "hy": -11.0, "fy": -11.0, "w": 2.6, "c": Color("#8a6d56"), "h": Color("#3d2e2b"), "sw": 5.2, "sr": 9.2, "lw": 2.8, "lr": 5.8},
	"dog": {"hx": -9.0, "fx": 4.0, "hy": -11.0, "fy": -11.0, "w": 2.8, "c": Color("#cc7a38"), "h": Color("#fae4c0"), "sw": 5.6, "sr": 10.2, "lw": 2.8, "lr": 6.0},
	"cat": {"hx": -8.0, "fx": 3.5, "hy": -9.0, "fy": -9.0, "w": 2.2, "c": Color("#ed9d42"), "h": Color("#fff0d9"), "sw": 5.0, "sr": 9.4, "lw": 2.6, "lr": 5.6},
	"badger": {"hx": -9.0, "fx": 3.5, "hy": -8.0, "fy": -8.0, "w": 2.8, "c": Color("#3b3438"), "h": Color("#292226"), "sw": 4.0, "sr": 7.0, "lw": 1.8, "lr": 3.6},
	"bison": {"hx": -10.0, "fx": 4.5, "hy": -11.0, "fy": -11.0, "w": 4.0, "c": Color("#4a2923"), "h": Color("#291b18"), "sw": 4.8, "sr": 8.4, "lw": 2.4, "lr": 4.8},
	"wolf": {"hx": -9.0, "fx": 4.0, "hy": -12.0, "fy": -12.0, "w": 2.8, "c": Color("#717a8f"), "h": Color("#3c414f"), "sw": 5.8, "sr": 10.8, "lw": 3.0, "lr": 6.4},
	"deer": {"hx": -8.5, "fx": 3.5, "hy": -12.0, "fy": -12.0, "w": 2.1, "c": Color("#d98041"), "h": Color("#3d2820"), "sw": 5.8, "sr": 11.2, "lw": 3.2, "lr": 6.8},
	"oak_boar": {"hx": -9.5, "fx": 4.0, "hy": -11.0, "fy": -11.0, "w": 3.2, "c": Color("#7a4235"), "h": Color("#291918"), "sw": 4.8, "sr": 8.8, "lw": 2.4, "lr": 5.0},
	"ox": {"hx": -10.0, "fx": 4.5, "hy": -11.0, "fy": -11.0, "w": 4.0, "c": Color("#ad6438"), "h": Color("#382824"), "sw": 4.8, "sr": 8.0, "lw": 2.4, "lr": 4.6},
	"horse": {"hx": -10.0, "fx": 3.5, "hy": -12.0, "fy": -12.0, "w": 2.9, "c": Color("#c26f3c"), "h": Color("#362622"), "sw": 5.8, "sr": 10.8, "lw": 3.2, "lr": 6.6}
}

const BIRD_RIGS := {
	"hen": {"x": -1.0, "y": -7.0, "c": Color("#e69b35"), "web": false, "wcol": Color("#e8d4b5")},
	"silkie": {"x": -1.0, "y": -7.0, "c": Color("#c98d2f"), "web": false, "wcol": Color("#c77a32")},
	"duck": {"x": -2.0, "y": -7.0, "c": Color("#e0822b"), "web": true, "wcol": Color("#9c8f7d")},
	"goose": {"x": -2.0, "y": -7.0, "c": Color("#de7326"), "web": true, "wcol": Color("#e6dfd1")},
	"pheasant": {"x": 0.0, "y": -7.0, "c": Color("#b56835"), "web": false, "wcol": Color("#8f603b")}
}

static func _draw_jointed_leg(
	canvas: CanvasItem,
	hip: Vector2,
	foot: Vector2,
	width: float,
	col: Color,
	hoof_col: Color,
	is_hind: bool,
	lift: float,
	tint: Color,
	sock_col: Color = Color(0, 0, 0, 0)
) -> void:
	var c := col * tint
	var hc := hoof_col * tint
	var out_c := OUTLINE * tint
	# 前腿膝盖略微前弯，后腿飞节自然向后折曲（真实动物后肢结构）
	var bend_x := (-2.2 - lift * 0.25) if is_hind else (1.8 + lift * 0.42)
	var knee := hip.lerp(foot, 0.50) + Vector2(bend_x, -lift * 0.25)
	canvas.draw_line(hip, knee, out_c, width + 2.2)
	canvas.draw_line(knee, foot, out_c, maxf(2.4, width + 1.6))
	canvas.draw_line(hip, knee, c, width)
	canvas.draw_line(hip + Vector2(-0.3, 0.4), knee + Vector2(-0.2, 0.0), c.lightened(0.16), maxf(1.0, width * 0.36))
	var lower_w := maxf(1.5, width - 0.5)
	canvas.draw_line(knee, foot, c.darkened(0.08), lower_w)
	if sock_col.a > 0.01:
		var s_top := knee.lerp(foot, 0.52)
		canvas.draw_line(s_top, foot, sock_col * tint, lower_w)
	var hw := width + 1.0
	canvas.draw_rect(Rect2(foot.x - hw * 0.5, foot.y - 1.3, hw, 2.7), out_c)
	canvas.draw_rect(Rect2(foot.x - hw * 0.36, foot.y - 0.9, hw * 0.74, 1.9), hc)
	canvas.draw_rect(Rect2(foot.x + hw * 0.05, foot.y - 0.9, hw * 0.28, 0.9), hc.lightened(0.22))

static func _leg_cycle_offset(p: float, stride: float, lift_h: float, blend: float) -> Vector2:
	# 摆动相（cos > 0）抬腿向前迈出；支撑相（cos <= 0）贴地平稳向后蹬推
	var sx := sin(p) * stride * blend
	var ly := maxf(0.0, cos(p)) * lift_h * blend
	return Vector2(sx, -ly)

static func draw_animal(
	canvas: CanvasItem,
	animal_id: String,
	phase: float,
	move_blend: float,
	run_blend: float,
	is_sleeping: bool,
	is_grazing: bool,
	tint: Color,
	windup_u: float = 0.0,
	rush_u: float = 0.0
) -> void:
	# 睡眠与低头吃草仍使用专属精绘帧（frame 2 / 3），在当前变换内叠柔和呼吸/咀嚼微动
	if is_sleeping:
		var sleep_tex: Texture2D = ArtDB.animals.get(animal_id + "3", ArtDB.animals.get(animal_id + "0"))
		if sleep_tex != null:
			var breath := sin(phase * 0.65)
			var sc := 0.60 if animal_id == "bee" else 1.0
			var pivot := Vector2(0.0, -4.0)
			var mat := Transform2D(0.0, pivot) * Transform2D(0.0, Vector2(sc * (1.0 + breath * 0.03), sc * (1.0 - breath * 0.03)), 0.0, Vector2.ZERO) * Transform2D(0.0, -pivot)
			_draw_tex_local(canvas, sleep_tex, mat, Vector2(-24.0, -34.0), tint)
		return
	if is_grazing:
		var graze_tex: Texture2D = ArtDB.animals.get(animal_id + "2", ArtDB.animals.get(animal_id + "0"))
		if graze_tex != null:
			var chew := sin(phase * 2.2)
			var sc := 0.60 if animal_id == "bee" else 1.0
			var pivot := Vector2(0.0, -10.0)
			var mat := Transform2D(0.0, pivot) * Transform2D(0.025 + chew * 0.022, Vector2(sc, sc), 0.0, Vector2.ZERO) * Transform2D(0.0, -pivot)
			_draw_tex_local(canvas, graze_tex, mat, Vector2(-24.0, -36.0 + chew * 0.55), tint)
		return

	var body_tex: Texture2D = ArtDB.animals.get(animal_id + "_body", ArtDB.animals.get(animal_id + "0"))
	if body_tex == null:
		return

	if QUAD_RIGS.has(animal_id):
		_draw_quadruped(canvas, animal_id, body_tex, phase, move_blend, run_blend, tint, windup_u, rush_u)
	elif animal_id in ["wild_rabbit", "bunny"]:
		_draw_hopper(canvas, body_tex, animal_id == "wild_rabbit", phase, move_blend, run_blend, tint)
	elif BIRD_RIGS.has(animal_id):
		_draw_bird(canvas, animal_id, body_tex, phase, move_blend, run_blend, tint)
	elif animal_id == "bee":
		_draw_bee(canvas, body_tex, phase, move_blend, run_blend, tint)
	elif animal_id in ["bat", "owl"]:
		_draw_winged_front(canvas, animal_id, body_tex, phase, move_blend, run_blend, tint, windup_u, rush_u)
	elif animal_id in ["spider", "beetle", "crab"]:
		_draw_crawler(canvas, animal_id, body_tex, phase, move_blend, run_blend, tint, windup_u, rush_u)
	elif ArtDB.animals.has(animal_id + "5"):
		var index := posmod(floori(phase * 2.0 / PI), 4)
		var frame := int([0,1,5,4][index]) if move_blend > 0.15 else 0
		if animal_id == "egret" and run_blend > 0.35:
			frame = 6 + index
		var bob := -absf(sin(phase)) * move_blend
		if animal_id in ["forest_slime", "squirrel", "quail"]:
			bob *= 3.5
		canvas.draw_texture(ArtDB.animals[animal_id + str(frame)], Vector2(-24, -36 + bob), tint)
	else:
		# 保底（如幼年巨隼等）：轻柔弹性绘制
		var bob := -absf(sin(phase)) * 2.0 * move_blend
		canvas.draw_texture(ArtDB.animals.get(animal_id + str(int(phase * 0.5) % 2 if move_blend > 0.15 else 0), body_tex), Vector2(-24.0, -36.0 + bob), tint)

# ==================== 1. 四足动物（四拍对角漫步 vs 成对飞奔腾跃） ====================

static func _draw_quadruped(
	canvas: CanvasItem,
	animal_id: String,
	body_tex: Texture2D,
	phase: float,
	mb: float,
	rb: float,
	tint: Color,
	windup_u: float,
	rush_u: float
) -> void:
	var r: Dictionary = QUAD_RIGS[animal_id]
	var hx: float = r["hx"]
	var fx: float = r["fx"]
	var hy: float = r["hy"]
	var fy: float = r["fy"]
	var lw: float = r["w"]
	var col: Color = r["c"]
	var far_col := col.darkened(0.28)
	var hoof: Color = r["h"]
	var far_hoof := hoof.darkened(0.22)

	var stride_w: float = r["sw"]
	var stride_r: float = r["sr"]
	var lift_w: float = r["lw"]
	var lift_r: float = r["lr"]
	var eff_rb := clampf(rb + rush_u * 0.9, 0.0, 1.0)

	# 漫步（四拍对角步：近前与远后同拍、远前与近后反拍）
	var wf_near := _leg_cycle_offset(phase, stride_w, lift_w, mb)
	var wh_far := _leg_cycle_offset(phase + 0.55, stride_w, lift_w, mb)
	var wf_far := _leg_cycle_offset(phase + PI, stride_w, lift_w, mb)
	var wh_near := _leg_cycle_offset(phase + PI + 0.55, stride_w, lift_w, mb)

	# 奔跑（回旋驰骋：前双腿成对前探、后双腿成对蹬伸，带明显腾空与发力张力）
	var rf_near := _leg_cycle_offset(phase, stride_r, lift_r, mb)
	var rf_far := _leg_cycle_offset(phase + 0.52, stride_r, lift_r, mb)
	var rh_near := _leg_cycle_offset(phase + PI + 0.14, stride_r, lift_r, mb)
	var rh_far := _leg_cycle_offset(phase + PI + 0.66, stride_r, lift_r, mb)

	# 平滑插值足端目标（走路与奔跑之间无缝过渡，无相位跳变）
	var f_near := wf_near.lerp(rf_near, eff_rb)
	var f_far := wf_far.lerp(rf_far, eff_rb)
	var h_near := wh_near.lerp(rh_near, eff_rb)
	var h_far := wh_far.lerp(rh_far, eff_rb)

	# 蓄力后缩时四肢压低抓地，冲刺时前肢前伸后肢猛蹬
	var crouch_y := windup_u * 2.6
	var idle_breath := sin(phase * 0.7) * 0.55 * (1.0 - mb)
	# 漫步平稳微起伏；奔跑有明显腾空弧线与脊柱前后俯仰波浪
	var walk_bob := -absf(sin(phase)) * 1.15 * mb
	var gallop_bob := (-maxf(0.0, sin(phase - 0.35)) * 4.2 - 0.8) * mb
	var body_y := lerpf(walk_bob, gallop_bob, eff_rb) + idle_breath + crouch_y
	var body_x := -windup_u * 2.6 + rush_u * 2.8

	var walk_pitch := sin(phase) * 0.025 * mb
	var gallop_pitch := -cos(phase - 0.25) * 0.125 * mb
	var pitch := lerpf(walk_pitch, gallop_pitch, eff_rb) - windup_u * 0.09 + rush_u * 0.11

	# 奔跑脊柱伸展/收拢弹性（四肢外张时躯干拉长，收腹时微弓）
	var spine_ext := sin(phase - 0.4) * 0.065 * mb * eff_rb
	var body_sx := 1.0 + spine_ext + rush_u * 0.06 - windup_u * 0.05
	var body_sy := 1.0 - spine_ext * 0.7 - rush_u * 0.04 + windup_u * 0.05

	var hip_h_far := Vector2(hx - 1.5 + body_x, hy + body_y * 0.75)
	var hip_f_far := Vector2(fx - 1.5 + body_x, fy + body_y * 0.75)
	var hip_h_near := Vector2(hx + 1.0 + body_x, hy + 0.8 + body_y * 0.75)
	var hip_f_near := Vector2(fx + 1.2 + body_x, fy + 0.8 + body_y * 0.75)

	var ground_y := -0.5
	var sock_near := Color("#f7ead9") if animal_id == "horse" else Color(0, 0, 0, 0)
	var sock_far := sock_near.darkened(0.24) if animal_id == "horse" else Color(0, 0, 0, 0)
	# 1. 远侧后腿 + 远侧前腿（在躯干后方）
	_draw_jointed_leg(canvas, hip_h_far, Vector2(hx - 1.5 + h_far.x, ground_y + h_far.y), lw, far_col, far_hoof, true, -h_far.y, tint, sock_far)
	_draw_jointed_leg(canvas, hip_f_far, Vector2(fx - 1.5 + f_far.x, ground_y + f_far.y), lw, far_col, far_hoof, false, -f_far.y, tint, sock_far)

	# 2. 像素躯干（带俯仰、腾空起伏与脊柱伸展）
	var pivot := Vector2(-2.0 + body_x, -16.0 + body_y)
	var local_mat := Transform2D(0.0, pivot) * Transform2D(pitch, Vector2(body_sx, body_sy), 0.0, Vector2.ZERO) * Transform2D(0.0, -pivot)
	_draw_tex_local(canvas, body_tex, local_mat, Vector2(-24.0 + body_x, -36.0 + body_y), tint)

	# 3. 近侧后腿 + 近侧前腿（在躯干前景，立体层次分明）
	_draw_jointed_leg(canvas, hip_h_near, Vector2(hx + 1.0 + h_near.x, ground_y + 0.8 + h_near.y), lw, col, hoof, true, -h_near.y, tint, sock_near)
	_draw_jointed_leg(canvas, hip_f_near, Vector2(fx + 1.2 + f_near.x, ground_y + 0.8 + f_near.y), lw, col, hoof, false, -f_near.y, tint, sock_near)

static func _draw_tex_local(canvas: CanvasItem, tex: Texture2D, mat: Transform2D, pos: Vector2, tint: Color) -> void:
	# 用 UV 多边形在当前矩阵内应用局部旋转/缩放，完全不破坏外层 draw_set_transform（镜像与挤压拉伸）
	var sheet: Texture2D = tex.atlas if tex is AtlasTexture else tex
	var reg: Rect2 = tex.region if tex is AtlasTexture else Rect2(Vector2.ZERO, tex.get_size())
	var sz: Vector2 = sheet.get_size()
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var w := reg.size.x
	var h := reg.size.y
	var u0 := reg.position.x / sz.x
	var v0 := reg.position.y / sz.y
	var u1 := reg.end.x / sz.x
	var v1 := reg.end.y / sz.y
	var pts := PackedVector2Array([
		mat * pos,
		mat * (pos + Vector2(w, 0.0)),
		mat * (pos + Vector2(w, h)),
		mat * (pos + Vector2(0.0, h))
	])
	var uvs := PackedVector2Array([
		Vector2(u0, v0),
		Vector2(u1, v0),
		Vector2(u1, v1),
		Vector2(u0, v1)
	])
	var cols := PackedColorArray([tint, tint, tint, tint])
	canvas.draw_polygon(pts, cols, uvs, sheet)

# ==================== 2. 跳跃兔类（轻跳漫步 vs 大跨度飞跃逃跑） ====================

static func _draw_hopper(canvas: CanvasItem, body_tex: Texture2D, wild: bool, phase: float, mb: float, rb: float, tint: Color) -> void:
	var c := (Color("#ad8664") if wild else Color("#fff8ea")) * tint
	var c_dark := c.darkened(0.24)
	var out_c := OUTLINE * tint
	# 跳跃相位：起跳(0..PI)腾空伸展，落地(PI..TAU)团身蓄力
	var air := maxf(0.0, sin(phase)) * mb
	var hop_h := air * lerpf(3.0, 8.5, rb)
	var pitch := -cos(phase) * lerpf(0.09, 0.24, rb) * mb
	var stretch := (air * 2.0 - 0.5) * lerpf(0.04, 0.11, rb) * mb
	var idle_b := sin(phase * 0.7) * 0.45 * (1.0 - mb)
	var by := -hop_h + idle_b

	# 后腿蹬伸向量（飞跃时大幅向后蹬开，落地时向前收拢）
	var kick_back := lerpf(3.2, 8.8, rb) * air
	var reach_fwd := lerpf(2.8, 7.6, rb) * air

	# 1. 远侧后腿 & 远侧前爪
	_draw_rabbit_hind(canvas, Vector2(-7.5, -7.5 + by * 0.85), Vector2(-9.5 - kick_back, -1.5 - hop_h * 0.55), c_dark, out_c)
	_draw_rabbit_front(canvas, Vector2(2.5, -6.5 + by * 0.85), Vector2(4.0 + reach_fwd, -1.5 - hop_h * 0.65), c_dark, out_c)

	# 2. 兔身贴图（随飞跃俯仰伸展）
	var pivot := Vector2(-2.0, -10.0 + by)
	var mat := Transform2D(0.0, pivot) * Transform2D(pitch, Vector2(1.0 + stretch, 1.0 - stretch * 0.7), 0.0, Vector2.ZERO) * Transform2D(0.0, -pivot)
	_draw_tex_local(canvas, body_tex, mat, Vector2(-24.0, -36.0 + by), tint)

	# 3. 近侧强壮后腿 & 近侧前爪
	_draw_rabbit_hind(canvas, Vector2(-5.5, -7.0 + by * 0.85), Vector2(-6.5 - kick_back * 0.9, -0.5 - hop_h * 0.5), c, out_c)
	_draw_rabbit_front(canvas, Vector2(4.5, -6.0 + by * 0.85), Vector2(5.5 + reach_fwd * 0.9, -0.5 - hop_h * 0.6), c, out_c)

static func _draw_rabbit_hind(canvas: CanvasItem, hip: Vector2, foot: Vector2, col: Color, out_c: Color) -> void:
	var knee := hip.lerp(foot, 0.45) + Vector2(2.5, -2.5)
	canvas.draw_line(hip, knee, out_c, 5.2)
	canvas.draw_line(knee, foot, out_c, 4.4)
	canvas.draw_line(hip, knee, col, 3.2)
	canvas.draw_line(knee, foot, col, 2.4)
	canvas.draw_line(foot, foot + Vector2(3.8, 0.2), out_c, 3.6)
	canvas.draw_line(foot, foot + Vector2(3.8, 0.2), col, 1.8)

static func _draw_rabbit_front(canvas: CanvasItem, sh: Vector2, paw: Vector2, col: Color, out_c: Color) -> void:
	canvas.draw_line(sh, paw, out_c, 4.0)
	canvas.draw_line(sh, paw, col, 2.2)

# ==================== 3. 地面双足禽类（稳步踱步 vs 前倾急奔振翅） ====================

static func _draw_bird(canvas: CanvasItem, animal_id: String, body_tex: Texture2D, phase: float, mb: float, rb: float, tint: Color) -> void:
	var r: Dictionary = BIRD_RIGS[animal_id]
	var bx: float = r["x"]
	var by_hip: float = r["y"]
	var leg_c: Color = r["c"] * tint
	var far_c := leg_c.darkened(0.24)
	var web: bool = r["web"]
	var out_c := OUTLINE * tint

	var stride := lerpf(4.4, 7.6, rb)
	var lift_h := lerpf(2.4, 4.8, rb)
	var l_far := _leg_cycle_offset(phase + PI, stride, lift_h, mb)
	var l_near := _leg_cycle_offset(phase, stride, lift_h, mb)

	var body_bob := -absf(sin(phase)) * lerpf(1.2, 2.4, rb) * mb + sin(phase * 0.7) * 0.4 * (1.0 - mb)
	var body_pitch := (0.04 * mb + 0.14 * rb * mb) + sin(phase) * 0.03 * mb
	var head_bob_x := cos(phase * 2.0) * 0.9 * mb * (1.0 - rb * 0.5)

	# 1. 远侧脚
	_draw_bird_leg(canvas, Vector2(bx - 1.5, by_hip + body_bob * 0.6), Vector2(bx - 1.5 + l_far.x, -0.5 + l_far.y), far_c, out_c, web)

	# 2. 禽类躯干
	var pivot := Vector2(bx, -12.0 + body_bob)
	var mat := Transform2D(0.0, pivot) * Transform2D(body_pitch, Vector2.ONE, 0.0, Vector2.ZERO) * Transform2D(0.0, -pivot)
	_draw_tex_local(canvas, body_tex, mat, Vector2(-24.0 + head_bob_x, -36.0 + body_bob), tint)

	# 3. 近侧脚
	_draw_bird_leg(canvas, Vector2(bx + 1.8, by_hip + body_bob * 0.6), Vector2(bx + 1.8 + l_near.x, 0.0 + l_near.y), leg_c, out_c, web)

	# 4. 惊慌奔跑时侧面翅羽拍打
	if rb > 0.25 and mb > 0.15:
		var wcol: Color = r["wcol"] * tint
		var flap := sin(phase * 2.0) * 5.5 * rb
		var root := Vector2(bx - 2.0, -12.0 + body_bob)
		var pts := PackedVector2Array([
			root,
			root + Vector2(-7.0, -3.0 + flap),
			root + Vector2(-9.5, 2.0 + flap * 0.8),
			root + Vector2(-2.0, 3.5)
		])
		canvas.draw_colored_polygon(pts, out_c)
		canvas.draw_colored_polygon(PackedVector2Array([
			root + Vector2(-0.5, 0.5),
			root + Vector2(-6.0, -2.0 + flap),
			root + Vector2(-8.0, 1.5 + flap * 0.8),
			root + Vector2(-2.0, 2.5)
		]), wcol)

static func _draw_bird_leg(canvas: CanvasItem, hip: Vector2, foot: Vector2, col: Color, out_c: Color, web: bool) -> void:
	var ankle := hip.lerp(foot, 0.52) + Vector2(-1.8, 0.0)
	canvas.draw_line(hip, ankle, out_c, 3.6)
	canvas.draw_line(ankle, foot, out_c, 3.4)
	canvas.draw_line(hip, ankle, col, 1.9)
	canvas.draw_line(ankle, foot, col, 1.7)
	var toe_w := 3.8 if web else 2.8
	canvas.draw_line(foot + Vector2(-1.4, 0.0), foot + Vector2(toe_w, 0.0), out_c, 3.2)
	canvas.draw_line(foot + Vector2(-1.2, 0.0), foot + Vector2(toe_w - 0.2, 0.0), col, 1.6)

# ==================== 4. 蜜蜂（缩小体型 + 稳固蜂身 + 高频独立透明双翼） ====================

static func _draw_bee(canvas: CanvasItem, body_tex: Texture2D, phase: float, mb: float, rb: float, tint: Color) -> void:
	# 整体缩小至 0.62 倍；双翼根部通过 body_mat 直接锚定在蜂背内部，确保任意倾角/扇动下严丝合缝且蜂身稳固不变形
	var sc := 0.62
	var hover_y := sin(phase * 0.85) * 2.2
	var pitch := 0.08 * mb + 0.14 * rb
	var wing_phase := phase * (4.2 if rb > 0.3 else 3.4)
	var flap_near := sin(wing_phase)
	var flap_far := sin(wing_phase + 0.72)

	var body_pivot := Vector2(0.0, -12.0 + hover_y)
	var body_mat := Transform2D(0.0, body_pivot) * Transform2D(pitch, Vector2(sc, sc), 0.0, Vector2.ZERO) * Transform2D(0.0, -body_pivot)
	# 蜂背轮廓顶边约在 local y=-18.5，将翼根略微嵌入 y=-16.5..-16.0 以杜绝任何缝隙
	var wing_root_far := body_mat * Vector2(-1.8, -16.8 + hover_y)
	var wing_root_near := body_mat * Vector2(0.6, -16.2 + hover_y)
	var base_back_ang := -2.02 + pitch # 昆虫透明翼朝背上方偏后掠展

	# 1. 远侧半透明上翼（在蜂背之后）
	_draw_bee_wing(canvas, wing_root_far, base_back_ang + flap_far * 0.62, 10.0, 4.4, Color(0.76, 0.94, 0.95, 0.72) * tint, tint)

	# 2. 稳固清晰的黄黑条纹蜂身（绝对不跟着翅膀弯曲变形！）
	_draw_tex_local(canvas, body_tex, body_mat, Vector2(-24.0, -36.0 + hover_y), tint)

	# 3. 近侧半透明亮翅（高频扇动并带极淡残影）
	_draw_bee_wing(canvas, wing_root_near, base_back_ang + 0.22 - flap_near * 0.72, 10.6, 4.8, Color(0.86, 0.98, 0.99, 0.84) * tint, tint)
	_draw_bee_wing(canvas, wing_root_near, base_back_ang + 0.22 - sin(wing_phase - 0.5) * 0.72, 9.8, 4.0, Color(0.92, 1.0, 1.0, 0.28) * tint, tint, false)

static func _draw_bee_wing(canvas: CanvasItem, root: Vector2, angle: float, len_w: float, wid_w: float, fill_col: Color, tint: Color, with_outline: bool = true) -> void:
	var dir := Vector2.from_angle(angle)
	var perp := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array()
	var segs := 10
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		# 翼根端略向内缩入(-0.08*len_w)，与蜂背无缝贴合
		var lx := (cos(a) * 0.5 + 0.42) * len_w
		var ly := sin(a) * wid_w * (0.62 + 0.38 * sin(a * 0.5))
		pts.append(root + dir * lx + perp * ly)
	if with_outline:
		canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.28, 0.40, 0.44, 0.70) * tint, 1.2)
	canvas.draw_colored_polygon(pts, fill_col)
	if with_outline:
		canvas.draw_line(root + dir * 0.8, root + dir * (len_w * 0.76), Color(1.0, 1.0, 1.0, 0.72) * tint, 1.1)

# ==================== 5. 正面展翼飞行生物（幽影蝠 / 猫头鹰：双节曲腕独立双翼） ====================

static func _draw_winged_front(canvas: CanvasItem, animal_id: String, body_tex: Texture2D, phase: float, mb: float, rb: float, tint: Color, windup_u: float, rush_u: float) -> void:
	var is_bat := (animal_id == "bat")
	var flap_in := sin(phase)
	var flap_out := sin(phase - 0.55)
	var bob := -flap_in * (2.6 + 1.4 * rb) - windup_u * 2.5
	var body_pitch := (0.06 * rb + 0.14 * rush_u - 0.10 * windup_u)

	# 1. 左右独立双节曲腕翅膀
	for side in [-1.0, 1.0]:
		var root := Vector2(side * 5.0, -15.5 + bob)
		var wrist := root + Vector2(side * 9.5, (-4.5 + flap_in * 8.5) * (1.1 if rb > 0.3 else 0.9))
		var tip := root + Vector2(side * 18.5, (-8.0 + flap_out * 14.5) * (1.15 if rb > 0.3 else 0.95))
		if is_bat:
			var mem := Color("#5c3c73") * tint
			var mem_hi := Color("#8c62ad") * tint
			var root_b := root + Vector2(0.0, 5.5)
			var wrist_b := wrist + Vector2(-side * 1.2, 6.8)
			var mid_tip_b := wrist.lerp(tip, 0.55) + Vector2(0.0, 6.8)
			# 两块凸翼膜分片（内翼 + 外翼），永不自交且扇动边缘自然弧曲
			var inner_quad := PackedVector2Array([root + Vector2(0.0, -1.8), wrist + Vector2(0.0, -1.8), wrist_b, root_b])
			var outer_tri := PackedVector2Array([wrist + Vector2(0.0, -1.8), tip, mid_tip_b, wrist_b])
			canvas.draw_colored_polygon(inner_quad, mem)
			canvas.draw_colored_polygon(outer_tri, mem.darkened(0.08))
			canvas.draw_polyline(PackedVector2Array([root_b, wrist_b, mid_tip_b, tip]), OUTLINE * tint, 1.8)
			canvas.draw_polyline(PackedVector2Array([root + Vector2(0.0, -1.5), wrist + Vector2(0.0, -1.5), tip]), OUTLINE * tint, 2.8)
			canvas.draw_polyline(PackedVector2Array([root + Vector2(0.0, -1.2), wrist + Vector2(0.0, -1.2), tip]), mem_hi, 1.5)
			canvas.draw_line(wrist, wrist_b, OUTLINE * tint, 1.2)
		else:
			var base := Color("#996c54") * tint
			var hi := Color("#c99b7b") * tint
			var dark := Color("#634234") * tint
			var root_b := root + Vector2(0.0, 6.5)
			var wrist_b := wrist + Vector2(-side * 1.4, 7.8)
			var tip_b := tip + Vector2(-side * 3.0, 5.5)
			var inner_quad := PackedVector2Array([root + Vector2(0.0, -2.0), wrist + Vector2(0.0, -2.0), wrist_b, root_b])
			var outer_quad := PackedVector2Array([wrist + Vector2(0.0, -2.0), tip, tip_b, wrist_b])
			canvas.draw_colored_polygon(inner_quad, base)
			canvas.draw_colored_polygon(outer_quad, base.darkened(0.06))
			canvas.draw_polyline(PackedVector2Array([root + Vector2(0.0, -2.0), wrist + Vector2(0.0, -2.0), tip, tip_b, wrist_b, root_b]), OUTLINE * tint, 1.8)
			canvas.draw_polyline(PackedVector2Array([root, wrist, tip]), hi, 2.0)
			for k in range(3):
				var p1 := root.lerp(tip, 0.35 + float(k) * 0.22)
				canvas.draw_line(p1, p1 + Vector2(-side * 1.8, 5.0), dark, 1.4)

	# 2. 躯干居中清晰呈现
	var pivot := Vector2(0.0, -15.0 + bob)
	var mat := Transform2D(0.0, pivot) * Transform2D(body_pitch, Vector2.ONE, 0.0, Vector2.ZERO) * Transform2D(0.0, -pivot)
	_draw_tex_local(canvas, body_tex, mat, Vector2(-24.0, -36.0 + bob), tint)

# ==================== 6. 多足节肢与甲壳类（真实交替三角步态） ====================

static func _draw_crawler(canvas: CanvasItem, animal_id: String, body_tex: Texture2D, phase: float, mb: float, rb: float, tint: Color, windup_u: float, rush_u: float) -> void:
	var leg_c := (Color("#42284a") if animal_id == "spider" else (Color("#1b4d4a") if animal_id == "beetle" else Color("#4a4659"))) * tint
	var out_c := OUTLINE * tint
	var count := 3 if animal_id == "beetle" else 4
	var amp := lerpf(3.2, 5.8, rb) * mb
	var lift_h := lerpf(2.2, 4.2, rb) * mb
	var bob := -absf(cos(phase * 1.25)) * 1.2 * mb + windup_u * 2.0

	# 交替三角步态：左右与前后相邻腿反相抬落，绝不齐刷刷平移
	for side in [-1.0, 1.0]:
		for k in range(count):
			var p := phase * 1.25 + (0.0 if ((k + (0 if side > 0 else 1)) % 2 == 0) else PI)
			var step_x := sin(p) * amp
			var lift := maxf(0.0, cos(p)) * lift_h
			var oy := (float(k) - float(count - 1) * 0.5) * (3.1 if count == 4 else 4.2)
			var hip := Vector2(side * 6.0, -13.5 + oy * 0.55 + bob)
			var knee := Vector2(side * (12.5 + float(k) * 0.8), -17.0 + oy * 0.85 - lift + bob * 0.6)
			var foot := Vector2(side * (16.0 + float(k) * 1.2) + step_x * 0.65, -7.5 + oy + (4.5 if animal_id == "crab" else 0.0) - lift * 0.45)
			canvas.draw_line(hip, knee, out_c, 3.6)
			canvas.draw_line(knee, foot, out_c, 3.2)
			canvas.draw_line(hip, knee, leg_c, 1.8)
			canvas.draw_line(knee, foot, leg_c.darkened(0.1), 1.5)

	var body_dx := -windup_u * 2.4 + rush_u * 3.0
	var body_pitch := sin(phase * 1.25) * 0.03 * mb
	var pivot := Vector2(body_dx, -14.0 + bob)
	var mat := Transform2D(0.0, pivot) * Transform2D(body_pitch, Vector2.ONE, 0.0, Vector2.ZERO) * Transform2D(0.0, -pivot)
	_draw_tex_local(canvas, body_tex, mat, Vector2(-24.0 + body_dx, -36.0 + bob), tint)
