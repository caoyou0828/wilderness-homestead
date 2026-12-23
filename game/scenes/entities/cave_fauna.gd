extends RefCounted
## 由晶岩守卫共用寻路、击退和伤害结算。锁定攻击落点后，预警与命中共用一份几何数据。
const Painter := preload("res://scenes/entities/cave_fauna_art.gd")
const SPECIES := {
	"flint_bug": {
		"name":"燧石滚甲", "hp":0.70, "speed":1.25, "color":Color("#f8b456"),
		"range":119.0, "delay":0.68, "rest":1.65, "damage":0.86,
		"tip":"侧移躲开滚撞，撞上岩石后会僵直"
	},
	"capling": {
		"name":"幽光菌灵", "hp":0.66, "speed":0.88, "color":Color("#76f5bf"),
		"range":139.0, "delay":1.03, "rest":2.15, "damage":0.72,
		"tip":"孢子锁定脚下，离开绿圈"
	},
	"prism_wisp": {
		"name":"棱晶浮灵", "hp":0.61, "speed":1.06, "color":Color("#bfa3ff"),
		"range":188.0, "delay":0.96, "rest":2.38, "damage":0.88,
		"tip":"紫色光路固定后侧移，岩石可挡住射线"
	},
	"ember_wyrm": {
		"name":"熔脊地龙", "hp":1.08, "speed":0.95, "color":Color("#ff865a"),
		"range":143.0, "delay":1.10, "rest":2.05, "damage":1.03,
		"tip":"连续三处地火，横穿火线避开爆发"
	},
	"abyss_warden": {
		"name":"深渊守门人", "hp":1.62, "speed":0.95, "color":Color("#ffd473"),
		"range":182.0, "delay":1.18, "rest":1.8, "damage":1.12,
		"tip":"留意锤击和放射状裂光，半血后裂光分为六道"
	}
}
var id: String
var stats: Dictionary
var speed: float
var tint: Color
var pattern := ""
var origin := Vector2.ZERO
var targets: Array[Vector2] = []
var radius := 0.0
var _dash_speed := 0.0
var _dash_hit := false
var _burst_index := 0
var _burst_timer := 0.0
var _recoil := 0.0
var _volley := 0
var _power := 0
var _enraged := false

func configure(mob, kind: String) -> void:
	id = kind
	stats = SPECIES[kind]
	tint = stats.color
	speed = stats.speed
	mob.creature_id = kind
	mob.display_name = stats.name
	mob.combat_tip = stats.tip
	mob.max_hp = roundi(mob.max_hp * stats.hp)

func drop_loot(w: MainWorld, pos: Vector2) -> void:
	match id:
		"capling":
			w.spawn_dropped_item(pos, "glowcap", 1)
			if randf() < 0.38:
				w.spawn_dropped_item(pos, "slime_gel", 1)
		"flint_bug":
			w.spawn_dropped_item(pos, "carapace", 1)
			if randf() < 0.30:
				w.spawn_dropped_item(pos, "glow_dust", 1)
		"prism_wisp":
			w.spawn_dropped_item(pos, "echo_shard", 1)
		"ember_wyrm":
			w.spawn_dropped_item(pos, "iron_ore", randi_range(1, 2))
			if randf() < 0.28:
				w.spawn_dropped_item(pos, "rock_shell", 1)
		"abyss_warden":
			w.spawn_dropped_item(pos, "raw_diamond", 2)
			w.spawn_dropped_item(pos, "echo_shard", 3)

# 射线与孢子可越过湖面，遇到石柱、矿石和岩壁截断。冲锋使用实际脚印。
func _limit(w: MainWorld, from: Vector2, to: Vector2, grounded := false) -> Vector2:
	var steps := maxi(1, ceili(from.distance_to(to) / 6.0))
	var last := from
	for i in range(1, steps + 1):
		var at := from.lerp(to, float(i) / steps)
		var p := w.world_to_tile(at)
		if not w.caves.layout.tiles.has(p) or w.caves.layout.props.has(p):
			break
		if grounded and not w.is_circle_walkable(at, 8):
			break
		last = at
	return last

func wind_up(mob, w: MainWorld, hero: Vector2) -> bool:
	var at: Vector2 = mob.position
	var distance := at.distance_to(hero)
	if distance > float(stats.range):
		return false
	var grounded := id in ["flint_bug", "ember_wyrm"]
	if _limit(w, at, hero, grounded).distance_to(hero) > 5.0:
		return false
	origin = at
	targets.clear()
	var dir := at.direction_to(hero) if distance > 0.1 else Vector2.DOWN
	_enraged = id == "abyss_warden" and mob.hp * 2 <= mob.max_hp
	match id:
		"flint_bug":
			pattern = "dash"
			radius = 18.0
			targets.append(_limit(w, at, at + dir * 146.0, true))
		"capling":
			pattern = "spore"
			radius = 33.0
			targets.append(hero)
		"prism_wisp":
			pattern = "beam"
			radius = 13.0
			targets.append(_limit(w, at, at + dir * 222.0))
		"ember_wyrm":
			pattern = "fire"
			radius = 27.0
			for i in range(3):
				var target := at + dir * (maxf(0.0, distance - 39.0) + 39.0 * i)
				if _limit(w,at,target,true).distance_to(target) < 5.0:
					targets.append(target)
		"abyss_warden":
			_volley += 1
			if distance < 67 and _volley % 2 == 1:
				pattern = "quake"
				radius = 79.0 if _enraged else 65.0
				targets.append(at)
			else:
				pattern = "beam"
				radius = 14.0
				var count := 6 if _enraged else 4
				for i in count:
					var end := at + dir.rotated(TAU * i / count) * 206.0
					targets.append(_limit(w,at,end))
	if targets.is_empty():
		return false
	mob._charge_total = float(stats.delay) * (0.81 if _enraged else 1.0)
	mob.charge = mob._charge_total
	return true

func _impact(w: MainWorld, at: Vector2, direction: Vector2) -> void:
	w.spawn_hit_particles(at, tint, 12)
	var hero := w.player.position
	if hero.distance_to(at) <= radius and _limit(w, at, hero).distance_to(hero) < 4.0:
		w.player.take_damage(_power, direction)

func strike(mob, w: MainWorld, damage: int) -> void:
	_power = roundi(damage * stats.damage)
	mob.cooldown = float(stats.rest) * (0.81 if _enraged else 1.0)
	_recoil = 0.34
	var hero := w.player.position
	match pattern:
		"dash":
			_dash_speed = 350.0
			_dash_hit = false
			SfxManager.play("swing")
		"spore", "quake":
			SfxManager.play("water" if pattern == "spore" else "mine")
			_impact(w, targets[0], origin.direction_to(hero))
		"fire":
			_burst_index = 0
			_burst_timer = 0.01
			SfxManager.play("enemy_shatter", 0.12, -4)
		"beam":
			SfxManager.play("intro_chime", 0.08, -5)
			w.spawn_hit_particles(origin, tint, 12)
			for end in targets:
				if end.distance_squared_to(origin) < 1.0:
					continue
				var foot := Geometry2D.get_closest_point_to_segment(hero,origin,end)
				if foot.distance_to(hero) <= radius:
					w.player.take_damage(_power, origin.direction_to(hero))
					break

func advance(mob, w: MainWorld, dt: float) -> bool:
	if _dash_speed > 0.0:
		var to: Vector2 = targets[0]
		var step: Vector2 = mob.position.move_toward(to, _dash_speed * dt)
		var blocked := not w.is_circle_walkable(step, 8.0)
		if not blocked:
			mob.position = step
			mob.step += dt * 22.0
		if not blocked and not _dash_hit and step.distance_to(w.player.position) < radius:
			_dash_hit = true
			w.player.take_damage(_power,origin.direction_to(to))
		if blocked or mob.position.distance_to(to) < 1.0:
			_dash_speed = 0.0
			_recoil = 0.58 if to.distance_to(origin) < 141 else 0.26
			w.spawn_hit_particles(mob.position,tint,9)
		return true
	if _burst_timer > 0.0:
		_burst_timer -= dt
		if _burst_timer <= 0.0:
			var at := targets[_burst_index]
			_burst_index += 1
			_burst_timer = 0.19 if _burst_index < targets.size() else 0.0
			_impact(w,at,origin.direction_to(at))
		return true
	_recoil = maxf(0, _recoil - dt)
	return _recoil > 0.0

func paint(mob) -> void:
	if mob.hp > 0:
		Painter.warning(mob, self, _burst_index if _burst_timer > 0.0 else 0, _burst_timer > 0.0)
	Painter.body(mob, self, _dash_speed > 0.0)
