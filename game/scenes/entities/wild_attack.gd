extends RefCounted
## 一次完整出招。预警、动画、碰撞共用锁定时的位置与方向，攻击中途不追踪、不换目标。
## range 为起手距离，reach 为扇面半径、冲锋长度或落点半径，arc 为扇形半角（度）。
const MOVES := {
	"wolf": {"name":"伏身扑咬", "shape":"leap", "range":92, "reach":36, "arc":50, "wind":0.56, "active":0.30, "rest":0.65, "color":"#ffa35d", "tip":"前爪伏低时向侧面闪开，狼只咬落点前方。"},
	"dog": {"name":"护卫扑咬", "shape":"leap", "range":62, "reach":33, "arc":56, "wind":0.29, "active":0.26, "rest":0.39, "color":"#86e7c1", "tip":"随行时会跃向威胁，扑空也需要收势。"},
	"lynx": {"name":"掠草撕抓", "shape":"leap", "range":114, "reach":41, "arc":76, "wind":0.66, "active":0.35, "rest":0.78, "color":"#ffc765", "tip":"留意侧面绕行，向起跳点穿过去，避开落点的爪痕。"},
	"bison": {"name":"踏地挑角", "shape":"rush", "range":126, "reach":164, "width":22, "wind":0.94, "active":0.53, "rest":1.04, "color":"#ff934d", "kick":1.8, "tip":"蹄下扬尘后直冲，横移出土黄色冲道。撞树会晕。"},
	"oak_boar": {"name":"獠牙突进", "shape":"rush", "range":112, "reach":148, "width":18, "wind":0.71, "active":0.41, "rest":0.89, "color":"#ff8563", "kick":1.4, "tip":"别靠近幼崽。母猪低头后侧闪，诱它撞树。"},
	"rock_boar": {"name":"碎石冲锋", "shape":"rush", "range":134, "reach":178, "width":21, "wind":0.86, "active":0.46, "rest":1.04, "color":"#ff6e4b", "kick":1.7, "tip":"直线冲得很远，贴近岩块引它撞晕，再反击。"},
	"wild_goat": {"name":"腾身顶角", "shape":"leap", "range":91, "reach":37, "arc":47, "wind":0.67, "active":0.34, "rest":0.82, "color":"#ffc473", "kick":1.8, "tip":"抬前蹄后跃起顶角，横移或绕去身后。"},
	"bee": {"name":"回旋尾刺", "shape":"rush", "range":78, "reach":91, "width":13, "wind":0.57, "active":0.28, "rest":0.63, "color":"#ffce48", "poison":3.0, "tip":"看腹部的亮针，侧移避开直刺。中刺才会中毒。"},
	"bat": {"name":"折翼汲血", "shape":"rush", "range":116, "reach":142, "width":17, "wind":0.63, "active":0.36, "rest":0.73, "color":"#f799ff", "tip":"升高后沿直线俯冲，命中回血，怕火把和大蒜。"},
	"spider": {"name":"毒牙合刺", "shape":"arc", "range":43, "reach":48, "arc":57, "wind":0.56, "active":0.29, "rest":0.67, "color":"#caed6a", "poison":3.0, "tip":"近身会张开毒牙，绕后可躲。远处看蛛网落点。"},
	"web": {"name":"抛掷蛛网", "shape":"lob", "range":156, "reach":34, "wind":0.67, "active":0.52, "rest":0.74, "color":"#bfeaff", "tip":"离开白环再靠近。蛛网落地才会缠足，不附毒。"},
	"crab": {"name":"双螯合剪", "shape":"arc", "range":52, "reach":55, "arc":66, "wind":0.73, "active":0.33, "rest":0.91, "color":"#ff765a", "tip":"举螯时绕到背面，收钳后用镐破甲。"},
	"bear": {"name":"立身横扫", "shape":"arc", "range":62, "reach":68, "arc":88, "wind":0.87, "active":0.43, "rest":1.08, "color":"#ff974a", "kick":1.6, "tip":"站起时退出扇面，熊掌扫过前方半圈。"},
	"scorpion": {"name":"晶尾穿刺", "shape":"arc", "range":69, "reach":74, "arc":24, "wind":0.74, "active":0.34, "rest":0.83, "color":"#eb92ef", "poison":4.0, "tip":"尾钩竖直时侧移，窄扇面内的毒刺能扎得很远。"},
	"snapper": {"name":"探颈撕咬", "shape":"arc", "range":52, "reach":58, "arc":38, "wind":0.65, "active":0.30, "rest":0.93, "color":"#ffc066", "tip":"缩颈后向正前方咬出，侧后方安全。"},
	"forest_slime": {"name":"腾跃溅落", "shape":"splash", "range":102, "reach":39, "wind":0.62, "active":0.53, "rest":0.86, "color":"#99f4ad", "tip":"白天温顺，入暮主动扑跳。离开落点圆环即可。"},
}

var key := ""
var move: Dictionary = {}
var phase := ""
var elapsed := 0.0
var origin := Vector2.ZERO
var direction := Vector2.RIGHT
var destination := Vector2.ZERO
var clipped := false
var struck := false
var connected := false
var crashed := false
var target
var helper_id := ""
var force := 0
var _trail_time := 0.0
var _active_duration := 0.0

static func select(id: String, distance: float) -> String:
	return "web" if id == "spider" and distance > 43.0 else id

static func protected_area(world, point: Vector2) -> bool:
	var cell: Vector2i = world.world_to_tile(point)
	return world.get_biome_at(cell.x, cell.y) == "home_meadow"

static func clear_path(world, start: Vector2, end: Vector2, radius: float = 2.0) -> bool:
	var steps := maxi(1, ceili(start.distance_to(end) / 6.0))
	for i in range(1, steps):
		if not world.is_circle_walkable(start.lerp(end, float(i) / steps), radius):
			return false
	return true

func busy() -> bool:
	return phase != ""

func progress() -> float:
	if not busy():
		return 0.0
	var duration := float(move.wind if phase == "windup" else (_active_duration if phase == "strike" else move.rest))
	return clampf(elapsed / duration, 0.0, 1.0)

func cancel() -> void:
	phase = ""
	target = null
	helper_id = ""

func begin(actor, world, kind: String, victim, power: int, helper: String = "") -> bool:
	if busy() or not MOVES.has(kind) or not is_instance_valid(victim):
		return false
	key = kind
	move = MOVES[key]
	origin = actor.global_position
	var point: Vector2 = victim.global_position
	var distance := origin.distance_to(point)
	if distance > float(move.range) or (key != "dog" and protected_area(world, point)):
		return false
	direction = origin.direction_to(point)
	if direction == Vector2.ZERO:
		direction = Vector2.LEFT if actor.mirror else Vector2.RIGHT
	# 先截断路径，实体和地面的冲道共用终点。飞行者可掠过河面。
	destination = origin
	clipped = false
	var travel := 0.0
	match String(move.shape):
		"rush": travel = float(move.reach)
		"leap": travel = maxf(0.0, distance - float(move.reach) * 0.57)
		"splash": travel = distance
		"lob": destination = point
	if key not in ["bee", "bat"] and not clear_path(world, origin, point):
		return false
	if travel > 0.0:
		var steps := ceili(travel / 4.0)
		for i in range(1, steps + 1):
			var next := origin + direction * (travel * float(i) / steps)
			if not _can_move(world, next):
				clipped = true
				break
			destination = next
		if clipped and origin.distance_to(destination) + 15.0 < distance:
			return false
	target = victim
	helper_id = helper
	force = power
	struck = false
	connected = false
	crashed = false
	_trail_time = 0.0
	elapsed = 0.0
	phase = "windup"
	actor.mirror = direction.x < 0
	SfxManager.play("wild_warn_heavy" if float(move.wind) > 0.7 else "wild_warn", 0.09, -4.0)
	return true

func _can_move(world, point: Vector2) -> bool:
	if key != "dog" and protected_area(world, point):
		return false
	if key in ["bee", "bat"]:
		var edge := float(world.generator.size * WorldGenerator.TILE_SIZE) - 18.0
		return point == point.clamp(Vector2.ONE * 18, Vector2.ONE * edge) and not world.generator.in_fog(point)
	return world.is_circle_walkable(point, 7.5)

func _target_exists(world) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion() or not target.is_visible_in_tree():
		return false
	if key == "dog":
		return target.hp > 0
	if world.ranch.flying or protected_area(world, target.global_position):
		return false
	if helper_id != "":
		return world.ranch.views.get(helper_id) == target and world.ranch.herd.has(helper_id) and int(target.data.injury) == 0
	return target == world.player

# 冲锋只检查刚扫过的前沿；扑咬在落地后才张合，吐网和溅落仅在落点结算。
func _touches(previous: Vector2, current: Vector2, point: Vector2, t0: float, t: float) -> bool:
	match String(move.shape):
		"rush":
			var offset := point - origin
			var along := offset.dot(direction)
			return along >= (previous - origin).dot(direction) - 1.0 and along <= (current - origin).dot(direction) + 14.0 and absf(offset.cross(direction)) <= float(move.width)
		"lob", "splash":
			return t >= 1.0 and point.distance_to(destination) <= float(move.reach)
		"leap":
			if t < 0.70 or t0 > 0.93:
				return false
		"arc":
			if key == "bear":
				if t < 0.18 or t0 > 0.90:
					return false
			elif key == "scorpion":
				if t < 0.30 or t0 > 0.68:
					return false
			elif t < 0.49 or t0 > 0.79:
				return false
	var diff := point - destination
	var half := deg_to_rad(float(move.arc))
	var angle := direction.angle_to(diff)
	if diff.length() > float(move.reach) or absf(angle) > half:
		return false
	if key == "bear" or key == "lynx":
		# 用前后两帧扫过的角度做碰撞；爪锋经过以后再走进扇面也安全。
		var low := sweep_angle(key, t0)
		var high := sweep_angle(key, t)
		return angle >= low - 0.49 and angle <= high + 0.28
	if key == "scorpion":
		var peak := clampf(0.5, t0, t)
		return diff.length() <= 14.0 + (float(move.reach) - 13.0) * sin(PI * peak)
	return true

static func sweep_angle(kind: String, t: float) -> float:
	var half := deg_to_rad(float(MOVES[kind].arc))
	var u := (t - 0.70) / 0.23 if kind == "lynx" else (t - 0.18) / 0.70
	return lerpf(-half, half, clampf(u, 0, 1))

func _impact(actor, world, point: Vector2) -> void:
	struck = true
	var farm = world.ranch
	var knock := direction * float(move.get("kick", 1.0))
	var damage := maxi(1, roundi(force * 0.4)) if key == "web" else force
	if key == "dog":
		target.take_damage(damage, knock)
		connected = true
	elif helper_id != "":
		farm.injure(farm.herd[helper_id], damage)
		connected = true
	elif farm.riding != "":
		if world.player.survival.invulnerable_left <= 0.0 and not world.player.survival.is_sheltered():
			farm.injure(farm.herd[farm.riding], damage)
			world.player.survival.invulnerable_left = 0.65
			connected = true
	else:
		connected = world.player.take_damage(damage, knock)
		if connected and not world.player.survival.is_sheltered():
			if key == "web":
				farm.web = maxf(farm.web, 1.65)
				EventBus.floating_text_requested.emit(point + Vector2.UP * 40, "蛛网 · 减速", Color("#c9f4ff"))
			if move.has("poison"):
				farm.poison = maxf(farm.poison, float(move.poison))
				EventBus.floating_text_requested.emit(point + Vector2.UP * 40, "中毒", Color("#c2f477"))
	if connected:
		if key == "bat":
			var healed := mini(actor.max_hp - actor.hp, 6)
			actor.hp += healed
			if healed > 0:
				EventBus.floating_text_requested.emit(actor.global_position + Vector2.UP * 32, "+%d" % healed, Color("#f093ce"))
		world.spawn_hit_particles(point + Vector2.UP * 9, Color(move.color), 9)
		world.overlay_root.impact(point + Vector2.UP * 9, direction, "melee", knock.length() >= 1.4)
		SfxManager.play("wild_impact", 0.08, -1.5)

func _finish(actor, world, collision: bool) -> void:
	phase = "recover"
	elapsed = 0.0
	crashed = collision and key in ["oak_boar", "rock_boar", "bison"]
	if crashed:
		world.spawn_hit_particles(actor.global_position + direction * 12, Color("#ffdb92"), 12)
		SfxManager.play("stun_thud")
	elif move.shape in ["lob", "splash"]:
		world.spawn_hit_particles(destination, Color(move.color), 11)
		SfxManager.play("wild_splash", 0.07, -3.0)
	elif not connected:
		world.spawn_hit_particles(actor.global_position + direction * 13, Color("#debc8e"), 3)

func advance(actor, world, dt: float) -> void:
	var previous_t := progress()
	elapsed += dt
	var t := progress()
	if phase == "recover":
		if t >= 1.0:
			cancel()
		return
	if phase == "windup":
		if t >= 1.0:
			_active_duration = float(move.active)
			if move.shape == "rush" and clipped:
				_active_duration = maxf(0.10, _active_duration * origin.distance_to(destination) / float(move.reach))
			phase = "strike"
			elapsed = 0.0
			var cue := "wild_dash" if move.shape in ["rush", "leap"] else "wild_snap"
			SfxManager.play("wild_spit" if key == "web" else cue, 0.09, -2.5)
		return
	var previous: Vector2 = actor.global_position
	var blocked := false
	if move.shape in ["rush", "leap", "splash"]:
		var u := minf(1.0, t / 0.70) if move.shape == "leap" else t
		var goal := origin.lerp(destination, u)
		var steps := ceili(previous.distance_to(goal) / 4.0)
		for i in range(1, steps + 1):
			var next := previous.lerp(goal, float(i) / steps)
			if not _can_move(world, next):
				blocked = true
				break
			actor.global_position = next
		if move.shape == "rush" and key not in ["bee", "bat"]:
			_trail_time -= dt
			if _trail_time <= 0.0:
				world.spawn_hit_particles(previous - direction * 9, Color("#c29a74"), 3)
				_trail_time = 0.09
	if not struck and not blocked and _target_exists(world):
		var point: Vector2 = target.global_position
		if _touches(previous, actor.global_position, point, previous_t, t):
			if key in ["bee", "bat"] or clear_path(world, actor.global_position, point):
				_impact(actor, world, point)
	if blocked or t >= 1.0:
		_finish(actor, world, blocked or clipped)
