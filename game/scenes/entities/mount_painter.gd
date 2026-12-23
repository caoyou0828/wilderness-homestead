extends RefCounted
## 四朝向分层坐骑绘制器（骏马 / 驮牛 / 巨隼）：让骑手真正坐在鞍上，带动态四肢/翅膀、尾巴、鞍垫、缰绳及配件外观

const OUTLINE := Color("#38222e")

static func _px_rect(canvas: CanvasItem, pos: Vector2, sz: Vector2, col: Color) -> void:
	canvas.draw_rect(Rect2(pos.round(), sz.round()), col)

static func _oval(canvas: CanvasItem, center: Vector2, rx: float, ry: float, col: Color) -> void:
	# 用多边形绘制椭圆，避免修改/重置画布当前 Transform（防止镜像与颠簸变换丢失）
	var pts := PackedVector2Array()
	var segs := 16
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	canvas.draw_colored_polygon(pts, col)

static func _outlined_ellipse(canvas: CanvasItem, center: Vector2, rx: float, ry: float, fill: Color, hi: Color, outline: Color = OUTLINE) -> void:
	var pts_out := PackedVector2Array()
	var pts_fill := PackedVector2Array()
	var pts_hi := PackedVector2Array()
	var segs := 18
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		var c := cos(a)
		var s := sin(a)
		pts_out.append(center + Vector2(c * (rx + 1.6), s * (ry + 1.6)))
		pts_fill.append(center + Vector2(c * rx, s * ry))
		pts_hi.append(center + Vector2(-rx * 0.14 + c * (rx * 0.68), -ry * 0.34 + s * (ry * 0.42)))
	canvas.draw_colored_polygon(pts_out, outline)
	canvas.draw_colored_polygon(pts_fill, fill)
	canvas.draw_colored_polygon(pts_hi, hi)

static func _draw_limb(canvas: CanvasItem, top: Vector2, knee: Vector2, hoof: Vector2, width: float, col: Color, hoof_col: Color, golden_shoe: bool = false) -> void:
	canvas.draw_line(top, knee, OUTLINE, width + 2.8)
	canvas.draw_line(knee, hoof, OUTLINE, width + 2.0)
	canvas.draw_line(top, knee, col, width)
	canvas.draw_line(knee, hoof, col.darkened(0.08), width - 0.6)
	var hw := width * 0.95
	_px_rect(canvas, hoof + Vector2(-hw * 0.5, -1.5), Vector2(hw, 3.6), OUTLINE)
	_px_rect(canvas, hoof + Vector2(-hw * 0.36, -1.0), Vector2(hw * 0.72, 2.3), hoof_col)
	if golden_shoe:
		_px_rect(canvas, hoof + Vector2(-hw * 0.42, 1.0), Vector2(hw * 0.84, 1.5), Color("#ffe066"))

static func get_rider_offset(rid: String, dir: String, bob: float, alt: float) -> Vector2:
	match rid:
		"ox":
			if dir == "right":
				return Vector2(-1.5, -16.0 + bob)
			elif dir == "left":
				return Vector2(1.5, -16.0 + bob)
			elif dir == "up":
				return Vector2(0.0, -16.0 + bob)
			return Vector2(0.0, -18.0 + bob)
		"falcon":
			if dir == "right":
				return Vector2(-2.0, -14.5 - alt + bob)
			elif dir == "left":
				return Vector2(2.0, -14.5 - alt + bob)
			elif dir == "up":
				return Vector2(0.0, -15.5 - alt + bob)
			return Vector2(0.0, -16.5 - alt + bob)
		_:
			# horse
			if dir == "right":
				return Vector2(-2.5, -15.0 + bob)
			elif dir == "left":
				return Vector2(2.5, -15.0 + bob)
			elif dir == "up":
				return Vector2(0.0, -16.0 + bob)
			return Vector2(0.0, -17.0 + bob)

static func draw_shadow(canvas: CanvasItem, rid: String, alt: float) -> void:
	var rx := 22.0 if rid == "ox" else (29.0 if rid == "falcon" else 20.0)
	var ry := 7.8 if rid == "falcon" else 6.5
	var shrink := clampf(1.0 - alt / 96.0, 0.44, 1.0)
	_oval(canvas, Vector2(0, 1.0), rx * shrink, ry * shrink, Color(0.14, 0.08, 0.16, 0.38 * shrink))

static func draw_world_mount(canvas: CanvasItem, rid: String, mirror: bool, phase: float, walking: bool, sprinting: bool, grazing: bool, sleeping: bool, has_saddle: bool, gear: String, alt: float, tint: Color = Color.WHITE) -> void:
	# 地面/停靠/漫游坐骑与骑乘形态共用完全一致的 1:1 比例与细节，避免上下骑大小突变
	var dir_s := -1.0 if mirror else 1.0
	var bob := 0.0
	var tilt := 0.0
	if sleeping:
		bob = 6.5 if rid != "falcon" else 4.5
	elif rid == "falcon" and (alt > 2.0 or sprinting):
		bob = sin(phase) * 3.2
		tilt = 0.055 if walking else 0.0
	elif walking:
		var amp := 2.4 if rid == "horse" else (1.8 if rid == "ox" else 2.2)
		bob = -absf(sin(phase)) * amp
		tilt = cos(phase) * 0.032
	else:
		bob = sin(phase * 0.85) * 0.45

	draw_shadow(canvas, rid, alt)
	var tf := Transform2D(tilt * dir_s, Vector2(dir_s, 1.0), 0.0, Vector2(0.0, -alt + bob))
	canvas.draw_set_transform_matrix(tf)
	if rid == "falcon":
		_draw_falcon_world(canvas, phase, walking, sprinting, grazing, sleeping, has_saddle, gear, alt, tint)
	else:
		_draw_quadruped_side(canvas, rid, phase, walking, sprinting, gear, tint, has_saddle, grazing, sleeping)
		if gear == "icebag" and rid == "ox" and has_saddle:
			_draw_icebag(canvas, Vector2(-15.5, -24.5), tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

static func draw_mount_back_layer(canvas: CanvasItem, rid: String, dir: String, phase: float, moving: bool, sprinting: bool, gear: String, alt: float, bob: float, tilt: float, tint: Color, horn_pose: float = 0.0) -> Dictionary:
	# 返回 {"bridle": Vector2, "saddle_y": float}（均在 canvas 本地坐标下）
	var side := (dir == "right" or dir == "left")
	var mirror := -1.0 if dir == "left" else 1.0
	var tf := Transform2D(tilt * mirror, Vector2(mirror, 1.0), 0.0, Vector2(0.0, -alt + bob))
	canvas.draw_set_transform_matrix(tf)
	var bridle := Vector2(15.0, -24.0)
	if rid == "falcon":
		bridle = _draw_falcon_back(canvas, dir, phase, moving, sprinting, gear, tint)
	elif dir == "down":
		bridle = _draw_quadruped_front_backlayer(canvas, rid, phase, moving, sprinting, gear, tint)
	elif dir == "up":
		bridle = _draw_quadruped_rear_backlayer(canvas, rid, phase, moving, sprinting, gear, tint, horn_pose)
	else:
		bridle = _draw_quadruped_side(canvas, rid, phase, moving, sprinting, gear, tint, true, false, false, horn_pose)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	return {"bridle": tf * bridle}

static func draw_mount_front_layer(canvas: CanvasItem, rid: String, dir: String, phase: float, moving: bool, sprinting: bool, gear: String, alt: float, bob: float, tilt: float, tint: Color, horn_pose: float = 0.0) -> void:
	var mirror := -1.0 if dir == "left" else 1.0
	var tf := Transform2D(tilt * mirror, Vector2(mirror, 1.0), 0.0, Vector2(0.0, -alt + bob))
	canvas.draw_set_transform_matrix(tf)
	if rid == "falcon":
		_draw_falcon_front(canvas, dir, phase, moving, gear, tint)
	elif dir == "down":
		_draw_quadruped_front_forelayer(canvas, rid, phase, moving, gear, tint, horn_pose)
	elif dir == "up":
		_draw_quadruped_rear_forelayer(canvas, rid, phase, moving, sprinting, gear, tint)
	else:
		# 侧面：绘制靠近镜头侧的冰袋配件（绑带紧贴鞍后）
		if gear == "icebag" and rid == "ox":
			_draw_icebag(canvas, Vector2(-15.5, -24.5), tint)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

# ==================== 四足坐骑（骏马 / 驮牛）侧面 ====================

static func _draw_quadruped_side(canvas: CanvasItem, rid: String, phase: float, moving: bool, sprinting: bool, gear: String, tint: Color, has_saddle: bool = true, grazing: bool = false, sleeping: bool = false, horn_pose: float = 0.0) -> Vector2:
	var is_ox := (rid == "ox")
	var coat := (Color("#ab6338") if is_ox else Color("#c16d3c")) * tint
	var coat_hi := (Color("#cb8454") if is_ox else Color("#dc8d54")) * tint
	var coat_dark := coat.darkened(0.24)
	var mane := (Color("#5c3523") if is_ox else Color("#4b2a1f")) * tint
	var hoof_col := Color("#3a2a26") * tint
	var golden_shoe := (gear == "shoes" and not is_ox)
	var leg_w := 4.4 if is_ox else 3.2
	var swing_amp := (1.0 if moving and not sleeping else 0.0) * (1.35 if sprinting else 0.80)
	var stride := func(off: float) -> Vector2:
		if not moving or sleeping:
			return Vector2.ZERO
		var s := sin(phase + off)
		var l := maxf(0.0, cos(phase + off))
		return Vector2(s * (7.8 if not is_ox else 5.6) * swing_amp, -l * (5.8 if not is_ox else 3.6) * swing_amp)
	# 区分慢步（四拍对角步）与疾驰（前对前探、后对蹬伸的回旋奔跑）
	var p_fn := 0.0
	var p_ff := 0.52 if sprinting else PI
	var p_hn := (PI + 0.14) if sprinting else (PI + 0.55)
	var p_hf := (PI + 0.66) if sprinting else 0.55

	# 1. 铁犁架（若驮牛装备铁犁则拖在臀后地面，不压住后腿）
	if is_ox and gear == "plow" and not sleeping:
		canvas.draw_line(Vector2(-14, -20), Vector2(-34, -4), OUTLINE, 4.2)
		canvas.draw_line(Vector2(-14, -20), Vector2(-34, -4), Color("#8a5832") * tint, 2.2)
		canvas.draw_line(Vector2(-16, -15), Vector2(-33, -2), Color("#5c3a20") * tint, 1.8)
		_px_rect(canvas, Vector2(-37, -7), Vector2(7, 8), OUTLINE)
		_px_rect(canvas, Vector2(-36, -6), Vector2(5, 6), Color("#a8b4bd") * tint)
		_px_rect(canvas, Vector2(-38, -1), Vector2(6, 2), Color("#dce5eb") * tint)

	# 2. 远侧双腿（睡眠时折收腹下；后腿飞节后弯、前腿膝盖前弯）
	if not sleeping:
		var f_back: Vector2 = stride.call(p_ff)
		var h_back: Vector2 = stride.call(p_hf)
		_draw_limb(canvas, Vector2(-12, -15), Vector2(-14.5 + h_back.x * 0.48, -7.5 + h_back.y * 0.45), Vector2(-13 + h_back.x, -1 + h_back.y), leg_w, coat_dark, hoof_col, golden_shoe)
		_draw_limb(canvas, Vector2(9, -15), Vector2(11.5 + f_back.x * 0.65, -7.5 + f_back.y * 0.55), Vector2(10 + f_back.x, -1 + f_back.y), leg_w, coat_dark, hoof_col, golden_shoe)

	# 3. 尾巴（随步伐摇摆）
	var tail_sway := sin(phase * (1.2 if moving else 0.55)) * (5.5 if sprinting else (1.2 if sleeping else 3.2))
	var tail_pts := PackedVector2Array([
		Vector2(-16, -23),
		Vector2(-23 - (3.0 if moving else 0.0), -18 + tail_sway * 0.4),
		Vector2(-25 - (5.0 if sprinting else 1.0), -11 + tail_sway)
	])
	canvas.draw_polyline(tail_pts, OUTLINE, 5.2 if not is_ox else 4.0)
	canvas.draw_polyline(tail_pts, mane, 3.0 if not is_ox else 2.2)
	if is_ox:
		_oval(canvas, tail_pts[2], 3.0, 2.4, mane)

	# 4. 身体躯干与肌肉层次线
	if is_ox:
		_outlined_ellipse(canvas, Vector2(-2, -18.5), 18.5, 9.8, coat, coat_hi)
		# 驮牛厚实肩峰与胸垂褶
		_outlined_ellipse(canvas, Vector2(9, -23.0), 8.2, 6.2, coat, coat_hi)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(11, -16), Vector2(18, -14), Vector2(15, -10), Vector2(9, -12)]), coat_dark)
		canvas.draw_line(Vector2(-10, -21), Vector2(-9, -13), coat_dark, 1.3)
	else:
		_outlined_ellipse(canvas, Vector2(-2, -19.0), 17.5, 8.2, coat, coat_hi)
		# 骏马胸肌弧度与后胯肌理线
		_outlined_ellipse(canvas, Vector2(11, -19.0), 7.2, 7.6, coat, coat_hi)
		canvas.draw_line(Vector2(-10.5, -21.5), Vector2(-9.5, -14.0), coat_dark, 1.2)
		canvas.draw_line(Vector2(7.5, -21.0), Vector2(8.5, -14.5), coat_dark, 1.2)

	# 5. 近侧双腿（与远侧反相；睡眠时收腿卧地）
	if sleeping:
		for tx in [-11.0, 10.0]:
			_outlined_ellipse(canvas, Vector2(tx, -10.5), 4.6, 2.4, coat_dark, coat)
			_px_rect(canvas, Vector2(tx + 2.5, -11.5), Vector2(3.0, 2.4), hoof_col)
	else:
		var h_near: Vector2 = stride.call(p_hn)
		var f_near: Vector2 = stride.call(p_fn)
		_draw_limb(canvas, Vector2(-10, -14), Vector2(-12.5 + h_near.x * 0.48, -7.5 + h_near.y * 0.45), Vector2(-11 + h_near.x, -1 + h_near.y), leg_w, coat, hoof_col, golden_shoe)
		_draw_limb(canvas, Vector2(11, -14), Vector2(13.5 + f_near.x * 0.65, -7.5 + f_near.y * 0.55), Vector2(12 + f_near.x, -1 + f_near.y), leg_w, coat, hoof_col, golden_shoe)
		if not is_ox:
			# 骏马白蹄袜细节
			for fpos in [Vector2(-11 + h_near.x, -3.5 + h_near.y), Vector2(12 + f_near.x, -3.5 + f_near.y)]:
				_px_rect(canvas, fpos + Vector2(-1.4, 0), Vector2(2.8, 2.2), Color("#f6e7d4") * tint)

	# 6. 马鞍鞍毯、金边铆钉与肚带（已装鞍时显示）
	if has_saddle:
		var blanket_col := (Color("#376775") if is_ox else Color("#8f3430")) * tint
		var blanket_hi := blanket_col.lightened(0.18)
		var trim_col := Color("#e9c46a") * tint
		_px_rect(canvas, Vector2(-12, -27.5), Vector2(18, 11.0), OUTLINE)
		_px_rect(canvas, Vector2(-11, -26.5), Vector2(16, 9.0), blanket_col)
		_px_rect(canvas, Vector2(-10, -26.0), Vector2(14, 2.0), blanket_hi)
		_px_rect(canvas, Vector2(-11, -19.2), Vector2(16, 1.6), trim_col)
		for rx in [-9.0, -3.0, 3.0]:
			_px_rect(canvas, Vector2(rx, -20.8), Vector2(1.2, 1.2), Color("#fff1a8") * tint)
		# 皮肚带与铜扣
		_px_rect(canvas, Vector2(-3.5, -19.5), Vector2(3.2, 10.2), Color("#4a2d1b") * tint)
		_px_rect(canvas, Vector2(-3.1, -14.5), Vector2(2.4, 2.0), trim_col)

	# 7. 颈部与头部（支持行进点头、低头吃草、闭眼安睡）
	var head_nod := sin(phase * 1.0) * (1.8 if moving else 0.4)
	var graze_drop := 9.0 + sin(phase * 3.2) * 1.1 if (grazing and not sleeping and not moving) else 0.0
	if is_ox:
		var head_c := Vector2(19.0 + horn_pose * 3.0 + graze_drop * 0.3, -22.5 + horn_pose * 7.0 + head_nod * 0.6 + graze_drop)
		_outlined_ellipse(canvas, head_c, 7.6, 6.4, coat, coat_hi)
		# 侧耳与内耳阴影
		_outlined_ellipse(canvas, head_c + Vector2(-4.5, -1.5), 2.8, 1.6, coat_dark, coat)
		# 双层高光弯牛角与深色角尖
		var h_pts := PackedVector2Array([head_c + Vector2(-2, -4), head_c + Vector2(-1 + horn_pose * 5.0, -10 + horn_pose * 3.0), head_c + Vector2(3 + horn_pose * 9.0, -12.5 + horn_pose * 7.5)])
		canvas.draw_polyline(h_pts, OUTLINE, 4.4)
		canvas.draw_polyline(h_pts, Color("#e8c374") * tint, 2.4)
		canvas.draw_line(head_c + Vector2(-1.6, -5), head_c + Vector2(-0.6, -9.8), Color("#fff5c4") * tint, 1.1)
		_px_rect(canvas, h_pts[2] - Vector2.ONE, Vector2(2.0, 2.0), Color("#473026") * tint)
		# 宽鼻吻 + 鼻孔 + 铜鼻环
		_outlined_ellipse(canvas, head_c + Vector2(5.5, 2.0), 4.2, 3.1, Color("#b98468") * tint, Color("#dfb298") * tint)
		_px_rect(canvas, head_c + Vector2(5.8, 1.4), Vector2(1.3, 1.3), Color("#4a2620") * tint)
		_px_rect(canvas, head_c + Vector2(7.8, 1.6), Vector2(1.2, 1.2), Color("#4a2620") * tint)
		canvas.draw_arc(head_c + Vector2(7.0, 4.2), 2.1, 0.0, TAU, 10, Color("#ffd559") * tint, 1.4)
		if sleeping:
			_px_rect(canvas, head_c + Vector2(1.0, -1.0), Vector2(3.2, 1.2), Color("#221c2a"))
		else:
			_px_rect(canvas, head_c + Vector2(1.5, -2.2), Vector2(2.3, 2.8), Color("#221c2a"))
			_px_rect(canvas, head_c + Vector2(2.4, -0.4), Vector2(1.1, 1.0), Color("#593220"))
			_px_rect(canvas, head_c + Vector2(1.7, -2.0), Vector2(1.1, 1.1), Color("#ffffeb"))
		if has_saddle:
			canvas.draw_line(head_c + Vector2(-2, -5), head_c + Vector2(3, 4), Color("#4e2c18") * tint, 1.6)
			canvas.draw_circle(head_c + Vector2(3.2, 3.8), 1.3, Color("#ffd966") * tint)
		return head_c + Vector2(4.0, 2.6)
	else:
		# 轮廓、毛色与鬃毛共用颈部法线，以便低头经过水平位置时仍有稳定的宽度。
		var neck_base := Vector2(9.0, -20.0)
		var neck_top := Vector2(15.0 + graze_drop * 0.75, -34.0 + head_nod + graze_drop * 1.45)
		var neck_dir := (neck_top - neck_base).normalized()
		var neck_out := Vector2(neck_dir.y, -neck_dir.x)
		var neck_pts := PackedVector2Array([neck_base, neck_top, neck_top - neck_out * 7.5, neck_base - neck_out * 7.5])
		canvas.draw_colored_polygon(neck_pts, OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([
			neck_base - neck_out * 1.2, neck_top - neck_out * 1.2,
			neck_top - neck_out * 6.3, neck_base - neck_out * 6.3
		]), coat)
		canvas.draw_line(neck_base - neck_out * 4.0, neck_top - neck_out * 4.0, coat_hi, 1.8)
		var mane_wave := sin(phase * 1.4) * (1.8 if moving else 0.3)
		var neck_mid := neck_base.lerp(neck_top, 0.5)
		var mane_pts := PackedVector2Array([
			neck_base + neck_out * 1.5,
			neck_mid + neck_out * (4.8 + mane_wave * 0.45),
			neck_top + neck_out * 3.0,
			neck_top - neck_out * 1.5,
			neck_base - neck_out * 1.4
		])
		canvas.draw_colored_polygon(mane_pts, mane)
		canvas.draw_line(neck_base + neck_out * 2.2, neck_mid + neck_out * (3.6 + mane_wave * 0.35), mane.lightened(0.18), 1.3)
		# 马头与额前白流星纹、鼻孔细节
		var hc := neck_top + Vector2(6.5, 1.0)
		_outlined_ellipse(canvas, hc, 6.2, 4.6, coat, coat_hi)
		_outlined_ellipse(canvas, hc + Vector2(5.2, 2.4), 4.1, 2.8, coat.darkened(0.08), coat)
		canvas.draw_line(hc + Vector2(-2.2, 1.8), hc + Vector2(1.8, 3.4), coat_dark, 1.1)
		# 尖耳与粉内耳
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(-3.5, -3.5), hc + Vector2(-2.0, -9.8), hc + Vector2(1.2, -4.5)]), OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(-2.5, -4.2), hc + Vector2(-1.8, -8.4), hc + Vector2(0.2, -4.6)]), coat)
		_px_rect(canvas, hc + Vector2(-1.8, -6.8), Vector2(1.1, 2.0), Color("#eba69d") * tint)
		if sleeping:
			_px_rect(canvas, hc + Vector2(0.5, -1.0), Vector2(3.0, 1.2), Color("#221c2a"))
		else:
			_px_rect(canvas, hc + Vector2(0.8, -2.0), Vector2(2.1, 2.6), Color("#221c2a"))
			_px_rect(canvas, hc + Vector2(1.7, -0.4), Vector2(1.0, 0.9), Color("#592f1e"))
			_px_rect(canvas, hc + Vector2(1.0, -1.8), Vector2(1.0, 1.0), Color("#ffffeb"))
		canvas.draw_line(hc + Vector2(2.6, -2.4), hc + Vector2(7.4, 0.6), Color("#fff3e3") * tint, 1.8)
		_px_rect(canvas, hc + Vector2(7.2, 2.2), Vector2(1.3, 1.3), Color("#381e18") * tint)
		if has_saddle:
			canvas.draw_line(hc + Vector2(-1.5, -3.5), hc + Vector2(4.2, 3.8), Color("#4e2c18") * tint, 1.4)
			canvas.draw_line(hc + Vector2(2.8, -1.2), hc + Vector2(4.2, 3.8), Color("#4e2c18") * tint, 1.2)
			canvas.draw_circle(hc + Vector2(5.0, 3.5), 1.4, Color("#ffe066") * tint)
		return hc + Vector2(5.0, 3.5)

static func _draw_icebag(canvas: CanvasItem, at: Vector2, tint: Color) -> void:
	# 紧贴鞍毯后缘的皮革绑带 + 蓝色冰袋包
	canvas.draw_line(at + Vector2(3, 1), at + Vector2(9, 1), Color("#4a2d1b") * tint, 2.0)
	_px_rect(canvas, at + Vector2(-5, -4), Vector2(10, 9), OUTLINE)
	_px_rect(canvas, at + Vector2(-4, -3), Vector2(8, 7), Color("#4fc3f7") * tint)
	_px_rect(canvas, at + Vector2(-4, -3), Vector2(8, 2), Color("#e1f5fe") * tint)
	_px_rect(canvas, at + Vector2(-1, -1), Vector2(2, 4), Color("#0277bd") * tint)

# ==================== 四足坐骑 正面（朝向镜头，头颈挡住骑手下半身） ====================

static func _draw_quadruped_front_backlayer(canvas: CanvasItem, rid: String, phase: float, moving: bool, sprinting: bool, gear: String, tint: Color) -> Vector2:
	var is_ox := (rid == "ox")
	var coat := (Color("#ab6338") if is_ox else Color("#c16d3c")) * tint
	var coat_hi := (Color("#cb8454") if is_ox else Color("#dc8d54")) * tint
	var leg_w := 4.4 if is_ox else 3.2
	var golden_shoe := (gear == "shoes" and not is_ox)
	var l_off := sin(phase) * (3.0 if sprinting else 2.0) if moving else 0.0
	var r_off := -l_off
	# 后腿略暗略宽
	_draw_limb(canvas, Vector2(-10 if is_ox else -8, -14), Vector2(-10 if is_ox else -8, -7), Vector2(-10 if is_ox else -8, -2 - maxf(0.0, r_off)), leg_w, coat.darkened(0.26), Color("#3a2a26") * tint, golden_shoe)
	_draw_limb(canvas, Vector2(10 if is_ox else 8, -14), Vector2(10 if is_ox else 8, -7), Vector2(10 if is_ox else 8, -2 - maxf(0.0, l_off)), leg_w, coat.darkened(0.26), Color("#3a2a26") * tint, golden_shoe)
	# 宽厚身躯
	_outlined_ellipse(canvas, Vector2(0, -18), 13.5 if is_ox else 11.2, 9.2 if is_ox else 8.4, coat, coat_hi)
	# 鞍毯边缘
	var bcol := (Color("#376775") if is_ox else Color("#8f3430")) * tint
	_px_rect(canvas, Vector2(-10, -26), Vector2(20, 4.5), OUTLINE)
	_px_rect(canvas, Vector2(-9, -25), Vector2(18, 2.8), bcol)
	return Vector2(0.0, -20.0)

static func _draw_quadruped_front_forelayer(canvas: CanvasItem, rid: String, phase: float, moving: bool, gear: String, tint: Color, horn_pose: float = 0.0) -> void:
	var is_ox := (rid == "ox")
	var coat := (Color("#ab6338") if is_ox else Color("#c16d3c")) * tint
	var coat_hi := (Color("#cb8454") if is_ox else Color("#dc8d54")) * tint
	var mane := (Color("#5c3523") if is_ox else Color("#4b2a1f")) * tint
	var leg_w := 4.4 if is_ox else 3.2
	var golden_shoe := (gear == "shoes" and not is_ox)
	var l_off := maxf(0.0, sin(phase) * 3.0) if moving else 0.0
	var r_off := maxf(0.0, -sin(phase) * 3.0) if moving else 0.0
	# 前腿在身前迈动
	_draw_limb(canvas, Vector2(-7 if is_ox else -5.5, -13), Vector2(-7 if is_ox else -5.5, -7), Vector2(-7 if is_ox else -5.5, -0.5 - l_off), leg_w, coat, Color("#3a2a26") * tint, golden_shoe)
	_draw_limb(canvas, Vector2(7 if is_ox else 5.5, -13), Vector2(7 if is_ox else 5.5, -7), Vector2(7 if is_ox else 5.5, -0.5 - r_off), leg_w, coat, Color("#3a2a26") * tint, golden_shoe)
	var nod := sin(phase) * (1.5 if moving else 0.3)
	if is_ox:
		var hc := Vector2(0, -18.5 + horn_pose * 5.5 + nod * 0.6)
		_outlined_ellipse(canvas, hc, 9.2, 6.8, coat, coat_hi)
		for s in [-1.0, 1.0]:
			var horn := PackedVector2Array([hc + Vector2(s * 6, -3), hc + Vector2(s * 12, -7), hc + Vector2(s * (11 + horn_pose*2), -12 + horn_pose*9)])
			canvas.draw_polyline(horn, OUTLINE, 4.0)
			canvas.draw_polyline(horn, Color("#ffdb92") * tint, 2.0)
			_px_rect(canvas, hc + Vector2(s * 4.5 - 1.0, -2.5), Vector2(2.0, 2.5), Color("#221c2a"))
		_outlined_ellipse(canvas, hc + Vector2(0, 3.0), 5.6, 3.2, Color("#b98468") * tint, Color("#d4a389") * tint)
		canvas.draw_arc(hc + Vector2(0, 5.5), 2.1, 0.0, TAU, 10, Color("#e8c35f") * tint, 1.3)
	else:
		var hc := Vector2(0, -23.0 + nod)
		# 鬃毛刘海
		_outlined_ellipse(canvas, hc + Vector2(0, -4.5), 5.2, 3.2, mane, mane.lightened(0.15))
		for s in [-1.0, 1.0]:
			canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(s * 3.5, -4), hc + Vector2(s * 6.0, -10), hc + Vector2(s * 1.2, -5.5)]), OUTLINE)
			canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(s * 3.5, -4.8), hc + Vector2(s * 5.2, -8.8), hc + Vector2(s * 1.8, -5.5)]), coat)
		_outlined_ellipse(canvas, hc, 5.8, 6.2, coat, coat_hi)
		_px_rect(canvas, hc + Vector2(-1.4, -3.5), Vector2(2.8, 5.0), Color("#f6e7d4") * tint)
		for s in [-1.0, 1.0]:
			_px_rect(canvas, hc + Vector2(s * 3.2 - 0.9, -2.0), Vector2(1.8, 2.3), Color("#221c2a"))
		canvas.draw_line(hc + Vector2(-5, 3.2), hc + Vector2(5, 3.2), Color("#4e2c18") * tint, 1.4)
		_px_rect(canvas, hc + Vector2(-2.2, 3.4), Vector2(4.4, 2.2), Color("#2b1e1b"))

# ==================== 四足坐骑 背面（背对镜头，臀部与尾巴在后） ====================

static func _draw_quadruped_rear_backlayer(canvas: CanvasItem, rid: String, phase: float, moving: bool, _sprinting: bool, gear: String, tint: Color, horn_pose: float = 0.0) -> Vector2:
	var is_ox := (rid == "ox")
	var coat := (Color("#ab6338") if is_ox else Color("#c16d3c")) * tint
	var coat_hi := (Color("#cb8454") if is_ox else Color("#dc8d54")) * tint
	var golden_shoe := (gear == "shoes" and not is_ox)
	var leg_w := 4.4 if is_ox else 3.2
	var nod := sin(phase) * (1.2 if moving else 0.2)
	# 耳朵 / 牛角从骑手肩侧露出来
	if is_ox:
		for s in [-1.0, 1.0]:
			var horn := PackedVector2Array([Vector2(s * 7, -26 + nod), Vector2(s * 13, -30 + nod), Vector2(s * (12 + horn_pose*4), -35 + nod + horn_pose*4)])
			canvas.draw_polyline(horn, OUTLINE, 4.0)
			canvas.draw_polyline(horn, Color("#ffdb92") * tint, 2.0)
	else:
		for s in [-1.0, 1.0]:
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(s * 4.5, -28 + nod), Vector2(s * 6.8, -36 + nod), Vector2(s * 1.8, -30 + nod)]), OUTLINE)
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(s * 4.5, -29 + nod), Vector2(s * 6.0, -34.6 + nod), Vector2(s * 2.4, -30 + nod)]), coat)
	# 前后腿
	var l_off := maxf(0.0, sin(phase) * 2.8) if moving else 0.0
	var r_off := maxf(0.0, -sin(phase) * 2.8) if moving else 0.0
	_draw_limb(canvas, Vector2(-7 if is_ox else -5.5, -13), Vector2(-7 if is_ox else -5.5, -7), Vector2(-7 if is_ox else -5.5, -0.5 - l_off), leg_w, coat, Color("#3a2a26") * tint, golden_shoe)
	_draw_limb(canvas, Vector2(7 if is_ox else 5.5, -13), Vector2(7 if is_ox else 5.5, -7), Vector2(7 if is_ox else 5.5, -0.5 - r_off), leg_w, coat, Color("#3a2a26") * tint, golden_shoe)
	_outlined_ellipse(canvas, Vector2(0, -17.5), 14.2 if is_ox else 11.8, 9.2 if is_ox else 8.4, coat, coat_hi)
	return Vector2(0.0, -26.0)

static func _draw_quadruped_rear_forelayer(canvas: CanvasItem, rid: String, phase: float, moving: bool, sprinting: bool, gear: String, tint: Color) -> void:
	var is_ox := (rid == "ox")
	var mane := (Color("#5c3523") if is_ox else Color("#4b2a1f")) * tint
	var sway := sin(phase * (1.2 if moving else 0.6)) * (5.5 if sprinting else 3.0)
	if is_ox and gear == "icebag":
		_draw_icebag(canvas, Vector2(0.0, -24.5), tint)
	if is_ox and gear == "plow":
		_px_rect(canvas, Vector2(-9, -6), Vector2(18, 4), OUTLINE)
		_px_rect(canvas, Vector2(-8, -5), Vector2(16, 2.5), Color("#9ea9b2") * tint)
	var tail := PackedVector2Array([Vector2(0, -22), Vector2(sway * 0.5, -14), Vector2(sway, -6)])
	canvas.draw_polyline(tail, OUTLINE, 5.2 if not is_ox else 4.0)
	canvas.draw_polyline(tail, mane, 3.0 if not is_ox else 2.2)

# ==================== 巡风巨隼（雄伟凶猛巨鹰形态：阔翼指羽、锐利钩喙怒眉、宽扇尾、健壮利爪） ====================

static func _draw_falcon_wing(canvas: CanvasItem, root: Vector2, side_s: float, inner_flap: float, outer_flap: float, gear: String, tint: Color, span_scale: float = 1.0, shade_mul: float = 1.0) -> void:
	var wing_col := Color("#455d87").darkened(1.0 - shade_mul) * tint
	var wing_hi := Color("#7d9fd1").darkened(1.0 - shade_mul) * tint
	var wing_mid := Color("#5b78ab").darkened(1.0 - shade_mul) * tint
	var wing_tip := Color("#212f4a") * tint
	var sp := span_scale

	# 腕关节与翼尖带相位滞后，模拟大型猛禽有力的鞭打式扇翅
	var wrist := root + Vector2(side_s * 17.5 * sp, (-11.0 + inner_flap * 15.5) * sp)
	var tip_base := root + Vector2(side_s * 36.5 * sp, (-21.0 + outer_flap * 29.0) * sp)

	# 1. 翼尖 5 根张开的指状初级飞羽（老鹰标志性轮廓）
	for f in range(5):
		var frac := float(f) / 4.0
		var f_len := lerpf(15.5, 9.5, frac) * sp
		var f_ang := lerpf(-0.22, 0.62, frac) + outer_flap * 0.22
		var dir_v := Vector2(side_s * cos(f_ang), sin(f_ang))
		var perp := Vector2(-dir_v.y * side_s, dir_v.x * side_s)
		var base_p := wrist.lerp(tip_base, lerpf(0.72, 1.0, 1.0 - frac * 0.55)) + Vector2(0.0, frac * 5.2 * sp)
		var end_p := base_p + dir_v * f_len
		var f_out := PackedVector2Array([
			base_p - perp * 2.5,
			end_p - perp * 1.1,
			end_p + dir_v * 2.2,
			end_p + perp * 1.3,
			base_p + perp * 2.6
		])
		var f_in := PackedVector2Array([
			base_p - perp * 1.3,
			end_p - perp * 0.5,
			end_p + dir_v * 0.9,
			end_p + perp * 0.6,
			base_p + perp * 1.4
		])
		canvas.draw_colored_polygon(f_out, OUTLINE)
		canvas.draw_colored_polygon(f_in, wing_tip if f < 3 else wing_col.darkened(0.22))

	# 2. 宽阔主翼面与次级飞羽
	var outer := PackedVector2Array([
		root + Vector2(-side_s * 1.5, -4.5),
		wrist + Vector2(0.0, -5.0 * sp),
		tip_base + Vector2(side_s * 2.5 * sp, -2.5 * sp),
		tip_base + Vector2(-side_s * 3.0 * sp, 11.5 * sp),
		wrist + Vector2(-side_s * 2.0 * sp, 15.0 * sp),
		root + Vector2(side_s * 7.5 * sp, 13.0 * sp),
		root + Vector2(-side_s * 1.0, 8.0)
	])
	canvas.draw_colored_polygon(outer, OUTLINE)
	var inner := PackedVector2Array([
		root + Vector2(0.0, -2.8),
		wrist + Vector2(0.0, -3.2 * sp),
		tip_base + Vector2(side_s * 0.8 * sp, -0.8 * sp),
		tip_base + Vector2(-side_s * 3.8 * sp, 9.6 * sp),
		wrist + Vector2(-side_s * 2.2 * sp, 13.0 * sp),
		root + Vector2(side_s * 7.0 * sp, 11.2 * sp),
		root + Vector2(0.0, 6.2)
	])
	canvas.draw_colored_polygon(inner, wing_col)

	# 3. 翼前缘厚实覆羽与银蓝高光棱
	var covert := PackedVector2Array([
		root + Vector2(side_s * 0.8, -2.2),
		wrist + Vector2(0.0, -2.4 * sp),
		tip_base + Vector2(-side_s * 2.5 * sp, 0.5 * sp),
		wrist + Vector2(0.0, 4.8 * sp),
		root + Vector2(side_s * 3.5 * sp, 3.8 * sp)
	])
	canvas.draw_colored_polygon(covert, wing_mid)
	var hi_ridge := PackedVector2Array([
		root + Vector2(side_s * 1.4, -1.6),
		wrist + Vector2(0.0, -1.6 * sp),
		wrist.lerp(tip_base, 0.65) + Vector2(0.0, 0.5 * sp),
		wrist + Vector2(0.0, 1.8 * sp),
		root + Vector2(side_s * 2.5 * sp, 1.2)
	])
	canvas.draw_colored_polygon(hi_ridge, wing_hi)

	# 4. 羽轴纹路与暗色羽缘
	for k in range(5):
		var u := 0.22 + float(k) * 0.16
		var p1 := root.lerp(tip_base, u) + Vector2(0.0, 2.0 * sp)
		var p2 := p1 + Vector2(-side_s * 3.2 * sp, 9.5 * sp)
		canvas.draw_line(p1, p2, wing_tip, 1.8)

	# 5. 舒风飞翼束带（金色翼肩护扣 + 飞扬金蓝风带）
	if gear == "harness":
		var clasp := root.lerp(wrist, 0.42) + Vector2(0.0, 2.0)
		_outlined_ellipse(canvas, clasp, 3.4, 2.4, Color("#e8b84b") * tint, Color("#fff0a8") * tint)
		canvas.draw_circle(clasp, 1.3, Color("#4dd0e1") * tint)
		var rb := root.lerp(wrist, 0.72) + Vector2(0.0, 6.2 * sp)
		var wave := sin(outer_flap * 3.2) * 3.8
		var ribbon := PackedVector2Array([
			rb,
			rb + Vector2(side_s * 6.5 * sp, 6.5 + wave),
			rb + Vector2(side_s * 12.5 * sp, 12.5 - wave * 0.8),
			rb + Vector2(side_s * 17.0 * sp, 16.0 + wave * 0.5)
		])
		canvas.draw_polyline(ribbon, Color("#4dd0e1", 0.75) * tint, 2.6)
		canvas.draw_polyline(ribbon, Color("#ffe082") * tint, 1.4)

static func _draw_eagle_tail(canvas: CanvasItem, root: Vector2, spread: float, tint: Color) -> void:
	var body_dark := Color("#23314d") * tint
	var body_mid := Color("#455d87") * tint
	var band_col := Color("#e8d4a2") * tint
	var outer := PackedVector2Array([
		root + Vector2(0.0, -4.5),
		root + Vector2(-20.0, -11.5 * spread),
		root + Vector2(-26.0, -3.5 * spread),
		root + Vector2(-24.5, 4.0 * spread),
		root + Vector2(-17.5, 8.5 * spread),
		root + Vector2(0.0, 4.0)
	])
	canvas.draw_colored_polygon(outer, OUTLINE)
	var inner := PackedVector2Array([
		root + Vector2(-1.2, -3.2),
		root + Vector2(-18.2, -9.4 * spread),
		root + Vector2(-23.8, -3.0 * spread),
		root + Vector2(-22.4, 3.2 * spread),
		root + Vector2(-16.2, 6.8 * spread),
		root + Vector2(-1.0, 2.6)
	])
	canvas.draw_colored_polygon(inner, body_mid)
	# 鹰尾招牌浅金横带与深色羽端
	var band := PackedVector2Array([
		root + Vector2(-13.0, -6.8 * spread),
		root + Vector2(-18.0, -8.5 * spread),
		root + Vector2(-20.5, 2.5 * spread),
		root + Vector2(-14.5, 5.2 * spread)
	])
	canvas.draw_colored_polygon(band, band_col)
	var tips := PackedVector2Array([
		root + Vector2(-17.8, -8.4 * spread),
		root + Vector2(-23.8, -3.0 * spread),
		root + Vector2(-22.4, 3.2 * spread),
		root + Vector2(-16.5, 6.2 * spread)
	])
	canvas.draw_colored_polygon(tips, body_dark)
	for k in [-1.0, 0.0, 1.0]:
		canvas.draw_line(root + Vector2(-3.0, k * 2.0), root + Vector2(-22.0, k * 6.0 * spread), OUTLINE, 1.2)

static func _draw_eagle_talon(canvas: CanvasItem, hip: Vector2, foot: Vector2, tucked: bool, tint: Color) -> void:
	var leg_c := Color("#e8a234") * tint
	var claw_c := Color("#231926") * tint
	var thigh_c := Color("#364a6e") * tint
	# 蓬松猛禽腿羽
	_outlined_ellipse(canvas, hip, 4.4, 4.0, thigh_c, Color("#5b78ab") * tint)
	canvas.draw_line(hip + Vector2(0.0, 2.0), foot, OUTLINE, 4.6)
	canvas.draw_line(hip + Vector2(0.0, 2.0), foot, leg_c, 2.6)
	if tucked:
		# 飞行收拢的锋利弯爪
		for off in [Vector2(3.5, 1.5), Vector2(1.0, 3.2), Vector2(-3.0, 2.2)]:
			canvas.draw_line(foot, foot + off, OUTLINE, 2.6)
			canvas.draw_line(foot, foot + off, leg_c, 1.4)
			canvas.draw_line(foot + off, foot + off + Vector2(1.4, 2.2), claw_c, 1.4)
	else:
		# 落地抓地雄鹰利爪
		for tx in [-4.5, 0.5, 5.2]:
			var toe_end := foot + Vector2(tx, 2.2)
			canvas.draw_line(foot, toe_end, OUTLINE, 2.8)
			canvas.draw_line(foot, toe_end, leg_c, 1.5)
			canvas.draw_line(toe_end, toe_end + Vector2(signf(tx) * 1.4, 1.6), claw_c, 1.4)

static func _draw_eagle_head_side(canvas: CanvasItem, hc: Vector2, sleeping: bool, tint: Color) -> Vector2:
	var crown_c := Color("#f5e8c8") * tint
	var crown_hi := Color("#fff9e6") * tint
	var beak_c := Color("#f09c2b") * tint
	var beak_hi := Color("#ffd966") * tint
	var beak_tip := Color("#5e2c0e") * tint
	var brow_c := Color("#202d45") * tint

	# 后掠炸裂冠羽与雄壮颈羽领环
	var ruff := PackedVector2Array([
		hc + Vector2(-9.5, 6.5),
		hc + Vector2(-13.5, 1.5),
		hc + Vector2(-10.5, -2.5),
		hc + Vector2(-13.0, -5.8),
		hc + Vector2(-6.5, -6.5),
		hc + Vector2(-9.0, -9.8),
		hc + Vector2(-2.0, -8.5),
		hc + Vector2(5.0, -5.5),
		hc + Vector2(4.5, 6.0),
		hc + Vector2(-3.5, 9.5)
	])
	canvas.draw_colored_polygon(ruff, OUTLINE)
	var ruff_in := PackedVector2Array([
		hc + Vector2(-8.0, 5.5),
		hc + Vector2(-11.4, 1.5),
		hc + Vector2(-9.0, -2.0),
		hc + Vector2(-10.8, -4.8),
		hc + Vector2(-5.5, -5.4),
		hc + Vector2(-7.2, -8.2),
		hc + Vector2(-1.5, -7.0),
		hc + Vector2(4.2, -4.4),
		hc + Vector2(3.6, 5.0),
		hc + Vector2(-3.0, 7.8)
	])
	canvas.draw_colored_polygon(ruff_in, crown_c)
	_outlined_ellipse(canvas, hc + Vector2(-0.5, -1.0), 7.6, 6.0, crown_c, crown_hi)

	# 粗壮锋利的猛禽大钩喙（带蜡膜与下弯尖钩）
	var beak_out := PackedVector2Array([
		hc + Vector2(5.2, -4.2),
		hc + Vector2(12.8, -2.2),
		hc + Vector2(16.2, 1.4),
		hc + Vector2(14.5, 5.8),
		hc + Vector2(11.4, 2.8),
		hc + Vector2(5.2, 3.6)
	])
	var beak_in := PackedVector2Array([
		hc + Vector2(5.8, -2.8),
		hc + Vector2(12.0, -1.2),
		hc + Vector2(14.6, 1.5),
		hc + Vector2(13.6, 4.2),
		hc + Vector2(11.0, 1.8),
		hc + Vector2(5.8, 2.4)
	])
	canvas.draw_colored_polygon(beak_out, OUTLINE)
	canvas.draw_colored_polygon(beak_in, beak_c)
	# 喙背高光与深色尖钩
	canvas.draw_line(hc + Vector2(6.5, -2.0), hc + Vector2(12.0, -0.5), beak_hi, 1.6)
	canvas.draw_line(hc + Vector2(13.2, 1.2), hc + Vector2(14.2, 4.2), beak_tip, 1.5)
	# 嘴裂线
	canvas.draw_line(hc + Vector2(6.0, 1.2), hc + Vector2(11.6, 1.6), OUTLINE, 1.3)

	# 凶猛压低眉骨 + 金琥珀鹰眼
	if sleeping:
		canvas.draw_line(hc + Vector2(0.2, -1.0), hc + Vector2(4.8, -0.5), OUTLINE, 1.8)
	else:
		# 锐利金眼
		_px_rect(canvas, hc + Vector2(1.0, -2.8), Vector2(3.6, 3.0), OUTLINE)
		_px_rect(canvas, hc + Vector2(1.5, -2.3), Vector2(2.6, 2.0), Color("#ffcf33") * tint)
		_px_rect(canvas, hc + Vector2(2.4, -2.1), Vector2(1.3, 1.7), Color("#18121f"))
		_px_rect(canvas, hc + Vector2(1.7, -2.1), Vector2(0.9, 0.9), Color("#ffffff"))
		# 压低的斜怒眉骨（立即呈现老鹰的威严凶猛）
		var brow := PackedVector2Array([
			hc + Vector2(-1.5, -5.2),
			hc + Vector2(6.2, -3.2),
			hc + Vector2(5.8, -1.6),
			hc + Vector2(-1.2, -3.2)
		])
		canvas.draw_colored_polygon(brow, brow_c)
	return hc + Vector2(-2.0, 3.0)

static func _draw_falcon_saddle_and_gear(canvas: CanvasItem, center: Vector2, has_saddle: bool, gear: String, tint: Color) -> void:
	if has_saddle:
		# 轻羽飞行皮鞍 + 金边胸带
		_px_rect(canvas, center + Vector2(-9.5, -9.5), Vector2(17.5, 8.5), OUTLINE)
		_px_rect(canvas, center + Vector2(-8.5, -8.5), Vector2(15.5, 6.5), Color("#6b362b") * tint)
		_px_rect(canvas, center + Vector2(-8.5, -3.6), Vector2(15.5, 1.6), Color("#e9c46a") * tint)
		canvas.draw_line(center + Vector2(6.0, -6.5), center + Vector2(14.5, 1.0), Color("#4e2c18") * tint, 2.4)
	if gear == "harness":
		# 舒风飞翼束带胸甲金扣与风纹绑带
		canvas.draw_line(center + Vector2(5.0, -7.0), center + Vector2(16.0, 2.5), Color("#e8b84b") * tint, 2.0)
		_outlined_ellipse(canvas, center + Vector2(11.5, -1.5), 3.2, 3.2, Color("#e8b84b") * tint, Color("#fff2b2") * tint)
		canvas.draw_circle(center + Vector2(11.5, -1.5), 1.4, Color("#4dd0e1") * tint)

static func _draw_falcon_back(canvas: CanvasItem, dir: String, phase: float, moving: bool, sprinting: bool, gear: String, tint: Color) -> Vector2:
	var spd_mul := 1.18 if sprinting else 1.0
	var inner_flap := sin(phase * spd_mul) * (1.0 if moving else 0.42)
	var outer_flap := sin(phase * spd_mul - 0.55) * (1.05 if moving else 0.46)
	var body_c := Color("#455d87") * tint
	var body_hi := Color("#7494c7") * tint
	var breast_c := Color("#f4e5c0") * tint
	var breast_hi := Color("#fff8e3") * tint

	if dir == "right" or dir == "left":
		# 远侧巨翼（宽阔舒展，层次压暗）
		_draw_falcon_wing(canvas, Vector2(-1.5, -21.5), -0.94, inner_flap * 0.92, outer_flap * 0.96, gear, tint, 1.16, 0.84)
		# 宽大扇形鹰尾
		_draw_eagle_tail(canvas, Vector2(-14.5, -15.5), 1.15 if sprinting else 1.0, tint)
		# 雄壮猛禽身躯与饱满胸羽
		_outlined_ellipse(canvas, Vector2(-0.5, -17.0), 20.5, 9.8, body_c, body_hi)
		_outlined_ellipse(canvas, Vector2(9.5, -14.0), 11.2, 6.8, breast_c, breast_hi)
		# 胸腹斑纹羽鳞
		for sx in [5.0, 9.5, 13.5]:
			canvas.draw_line(Vector2(sx, -13.0), Vector2(sx - 2.0, -10.5), Color("#9c7b52") * tint, 1.3)
		# 收拢利爪
		_draw_eagle_talon(canvas, Vector2(-5.5, -9.5), Vector2(-9.5, -5.5), true, tint)
		# 飞行鞍与飞翼束带
		_draw_falcon_saddle_and_gear(canvas, Vector2(-1.5, -17.5), true, gear, tint)
		# 凶猛鹰首（微微前探御风）
		var hc := Vector2(19.5, -24.5 + sin(phase * spd_mul) * 1.1)
		return _draw_eagle_head_side(canvas, hc, false, tint)
	else:
		# 正面 / 背面：霸气全展双翼（总翼展超 110px！）
		_draw_falcon_wing(canvas, Vector2(-12.5, -19.5), -1.0, inner_flap, outer_flap, gear, tint, 1.28, 1.0)
		_draw_falcon_wing(canvas, Vector2(12.5, -19.5), 1.0, inner_flap, outer_flap, gear, tint, 1.28, 1.0)
		_outlined_ellipse(canvas, Vector2(0.0, -18.0), 15.0, 10.2, body_c, body_hi)
		_draw_eagle_talon(canvas, Vector2(-6.5, -10.0), Vector2(-7.5, -5.5), true, tint)
		_draw_eagle_talon(canvas, Vector2(6.5, -10.0), Vector2(7.5, -5.5), true, tint)
		return Vector2(0.0, -25.0)

static func _draw_falcon_front(canvas: CanvasItem, dir: String, phase: float, moving: bool, gear: String, tint: Color) -> void:
	var inner_flap := sin(phase) * (1.0 if moving else 0.42)
	var outer_flap := sin(phase - 0.55) * (1.05 if moving else 0.46)
	var body_c := Color("#455d87") * tint
	var body_dark := Color("#23314d") * tint
	var breast_c := Color("#f4e5c0") * tint
	var breast_hi := Color("#fff8e3") * tint
	var beak_c := Color("#f09c2b") * tint
	var brow_c := Color("#202d45") * tint

	if dir == "right" or dir == "left":
		# 近侧巨翼展开在身侧下方，凸显翼展气势且不遮挡骑手与鹰头
		_draw_falcon_wing(canvas, Vector2(0.5, -15.5), -0.96, inner_flap * 0.40 + 0.52, outer_flap * 0.44 + 0.58, gear, tint, 1.08, 1.0)
	elif dir == "down":
		# 正面：雄壮蓬松鹰胸、金蓝飞翼胸带与极具威慑力的正面鹰脸
		var hc := Vector2(0.0, -20.5)
		_outlined_ellipse(canvas, hc + Vector2(0.0, 6.2), 12.6, 6.8, breast_c, breast_hi)
		if gear == "harness":
			canvas.draw_line(hc + Vector2(-9.5, 4.0), hc + Vector2(9.5, 4.0), Color("#e8b84b") * tint, 2.2)
			_outlined_ellipse(canvas, hc + Vector2(0.0, 5.2), 3.0, 3.0, Color("#e8b84b") * tint, Color("#fff2b2") * tint)
			canvas.draw_circle(hc + Vector2(0.0, 5.2), 1.3, Color("#4dd0e1") * tint)
		# 外张冠羽轮廓
		var crest := PackedVector2Array([
			hc + Vector2(-10.5, 1.5),
			hc + Vector2(-12.0, -4.5),
			hc + Vector2(-6.5, -8.5),
			hc + Vector2(0.0, -9.8),
			hc + Vector2(6.5, -8.5),
			hc + Vector2(12.0, -4.5),
			hc + Vector2(10.5, 1.5),
			hc + Vector2(0.0, 5.5)
		])
		canvas.draw_colored_polygon(crest, OUTLINE)
		_outlined_ellipse(canvas, hc, 8.8, 7.2, breast_c, breast_hi)
		# 双眼与倒八字压低凶眉
		for s in [-1.0, 1.0]:
			_px_rect(canvas, hc + Vector2(s * 4.2 - 1.6, -2.5), Vector2(3.2, 2.8), OUTLINE)
			_px_rect(canvas, hc + Vector2(s * 4.2 - 1.1, -2.0), Vector2(2.2, 1.8), Color("#ffcf33") * tint)
			_px_rect(canvas, hc + Vector2(s * 4.2 - 0.5, -1.8), Vector2(1.1, 1.5), Color("#18121f"))
			var brow := PackedVector2Array([
				hc + Vector2(s * 0.8, -2.6),
				hc + Vector2(s * 7.6, -5.0),
				hc + Vector2(s * 7.4, -3.2),
				hc + Vector2(s * 1.0, -1.2)
			])
			canvas.draw_colored_polygon(brow, brow_c)
		# 锐利下弯正面鹰喙
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(-3.2, -0.4), hc + Vector2(3.2, -0.4), hc + Vector2(0.0, 7.8)]), OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([hc + Vector2(-2.2, 0.3), hc + Vector2(2.2, 0.3), hc + Vector2(0.0, 6.2)]), beak_c)
		canvas.draw_line(hc + Vector2(0.0, 0.8), hc + Vector2(0.0, 4.8), Color("#ffd966") * tint, 1.3)
	else:
		# 背面：宽大扇形尾羽展开在骑手身后
		var tail_out := PackedVector2Array([Vector2(-14, -15), Vector2(-19, -2), Vector2(0, 2), Vector2(19, -2), Vector2(14, -15)])
		canvas.draw_colored_polygon(tail_out, OUTLINE)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-12.2, -13.8), Vector2(-16.5, -3.4), Vector2(0, 0.4), Vector2(16.5, -3.4), Vector2(12.2, -13.8)]), body_c)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-14.5, -7.0), Vector2(-16.5, -3.4), Vector2(0, 0.4), Vector2(16.5, -3.4), Vector2(14.5, -7.0)]), body_dark)
		canvas.draw_line(Vector2(-14.0, -7.2), Vector2(14.0, -7.2), Color("#e8d4a2") * tint, 2.2)

static func _draw_falcon_world(canvas: CanvasItem, phase: float, walking: bool, sprinting: bool, grazing: bool, sleeping: bool, has_saddle: bool, gear: String, alt: float, tint: Color) -> void:
	# 与骑乘形态完全统一的 1:1 巨鹰尺寸：地面停靠时昂首收翼立于利爪，召唤飞来时霸气展翼俯冲！
	var airborne := alt > 2.0 or sprinting
	var body_c := Color("#455d87") * tint
	var body_hi := Color("#7494c7") * tint
	var body_dark := Color("#23314d") * tint
	var breast_c := Color("#f4e5c0") * tint
	var breast_hi := Color("#fff8e3") * tint

	if airborne:
		var inner_flap := sin(phase * 1.15)
		var outer_flap := sin(phase * 1.15 - 0.55)
		_draw_falcon_wing(canvas, Vector2(-1.5, -21.5), -0.94, inner_flap * 0.92, outer_flap * 0.96, gear, tint, 1.16, 0.84)
		_draw_eagle_tail(canvas, Vector2(-14.5, -15.5), 1.12, tint)
		_outlined_ellipse(canvas, Vector2(-0.5, -17.0), 20.5, 9.8, body_c, body_hi)
		_outlined_ellipse(canvas, Vector2(9.5, -14.0), 11.2, 6.8, breast_c, breast_hi)
		_draw_eagle_talon(canvas, Vector2(-5.5, -9.5), Vector2(-9.5, -5.5), true, tint)
		_draw_falcon_saddle_and_gear(canvas, Vector2(-1.5, -17.5), has_saddle, gear, tint)
		_draw_eagle_head_side(canvas, Vector2(19.5, -24.5 + sin(phase) * 1.0), false, tint)
		_draw_falcon_wing(canvas, Vector2(0.5, -15.5), -0.96, inner_flap * 0.40 + 0.52, outer_flap * 0.44 + 0.58, gear, tint, 1.08, 1.0)
		return

	# 地面停靠 / 漫步 / 睡眠：同体型巨鹰雄姿
	var step_l := sin(phase) * 4.5 if (walking and not sleeping) else 0.0
	var lift_l := maxf(0.0, cos(phase)) * 3.0 if (walking and not sleeping) else 0.0
	var lift_r := maxf(0.0, -cos(phase)) * 3.0 if (walking and not sleeping) else 0.0

	# 宽大斜垂鹰尾
	_draw_eagle_tail(canvas, Vector2(-13.5, -14.5), 0.85 if sleeping else 0.95, tint)

	# 远侧利爪
	if not sleeping:
		_draw_eagle_talon(canvas, Vector2(-2.5, -12.0), Vector2(-3.0 - step_l, -2.0 - lift_r), false, tint)

	# 挺拔鹰身与洁白金胸
	_outlined_ellipse(canvas, Vector2(0.0, -19.5), 19.5, 10.6, body_c, body_hi)
	_outlined_ellipse(canvas, Vector2(10.0, -17.5), 10.8, 7.6, breast_c, breast_hi)
	for sx in [5.5, 9.5, 13.5]:
		canvas.draw_line(Vector2(sx, -16.5), Vector2(sx - 2.0, -13.5), Color("#9c7b52") * tint, 1.3)

	# 近侧利爪
	if not sleeping:
		_draw_eagle_talon(canvas, Vector2(4.5, -11.5), Vector2(4.5 + step_l, -1.5 - lift_l), false, tint)

	# 停靠时收拢于背侧的厚重鹰翼（漫步时略微半张维持平衡）
	var wing_lift := (-4.5 + sin(phase) * 3.5) if (walking and not sleeping) else 0.0
	var folded_out := PackedVector2Array([
		Vector2(6.5, -26.0),
		Vector2(-8.0, -27.5 + wing_lift * 0.5),
		Vector2(-24.5, -19.0 + wing_lift),
		Vector2(-28.0, -12.5 + wing_lift),
		Vector2(-15.5, -10.0 + wing_lift * 0.4),
		Vector2(3.5, -13.5)
	])
	var folded_in := PackedVector2Array([
		Vector2(5.2, -24.4),
		Vector2(-7.5, -25.8 + wing_lift * 0.5),
		Vector2(-22.5, -18.2 + wing_lift),
		Vector2(-25.6, -13.2 + wing_lift),
		Vector2(-14.5, -11.6 + wing_lift * 0.4),
		Vector2(2.8, -14.8)
	])
	canvas.draw_colored_polygon(folded_out, OUTLINE)
	canvas.draw_colored_polygon(folded_in, body_c)
	# 翼肩银蓝高光与深色层叠初级飞羽
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(4.5, -23.5),
		Vector2(-6.5, -24.5 + wing_lift * 0.5),
		Vector2(-15.0, -20.5 + wing_lift * 0.7),
		Vector2(-2.0, -19.5)
	]), body_hi)
	for k in range(4):
		var fx := -11.0 - float(k) * 3.4
		var fy := -19.0 + float(k) * 1.4 + wing_lift * (0.6 + float(k) * 0.1)
		canvas.draw_line(Vector2(fx, fy), Vector2(fx - 4.5, fy + 4.8), body_dark, 2.0)

	# 鞍具与舒风飞翼束带
	_draw_falcon_saddle_and_gear(canvas, Vector2(-1.5, -21.0), has_saddle, gear, tint)
	if gear == "harness":
		var rb := Vector2(-7.0, -17.5 + wing_lift * 0.5)
		var wave := sin(phase * 2.2) * 2.4
		var ribbon := PackedVector2Array([rb, rb + Vector2(-7.0, 4.0 + wave), rb + Vector2(-14.0, 7.5 - wave)])
		canvas.draw_polyline(ribbon, Color("#4dd0e1", 0.78) * tint, 2.4)
		canvas.draw_polyline(ribbon, Color("#ffe082") * tint, 1.3)

	# 昂首威严鹰头（警觉/打理羽毛时微扬点头）
	var head_scan := Vector2(1.2, -1.8 + sin(phase * 1.8) * 1.2) if (grazing and not sleeping) else Vector2(0.0, sin(phase * 0.85) * 0.6)
	var hc := Vector2(18.5, -27.5 if not sleeping else -23.0) + head_scan
	_draw_eagle_head_side(canvas, hc, sleeping, tint)
