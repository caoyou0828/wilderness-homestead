class_name ArrowProjectile
extends Node2D
## 远程木弓/铁弓射出的飞行羽箭

var direction: Vector2 = Vector2.RIGHT
var speed: float = 470.0
var damage: int = 24
var powered: bool = false
var _traveled: float = 0.0
var _max_range: float = 360.0
var _age: float = 0.0

func setup(start_pos: Vector2, dir: Vector2, dmg: int, is_powered: bool = false) -> void:
	global_position = start_pos
	direction = dir.normalized()
	rotation = direction.angle()
	damage = dmg
	powered = is_powered
	speed = 640.0 if powered else 470.0
	_max_range = 450.0 if powered else 360.0

func _physics_process(delta: float) -> void:
	if TimeManager.paused or GameManager.ui_modal_open:
		return
	var step := direction * speed * delta
	global_position += step
	_traveled += step.length()
	_age += delta
	if powered:
		queue_redraw()

	# 检测命中怪物/野兔（忽略白天隐身未激活的夜间生物）
	for mob in GameManager.world_node.creatures_near(global_position + Vector2(0, 10), 19.0):
		if not is_instance_valid(mob) or not mob.is_visible_in_tree() or mob.is_queued_for_deletion() or mob.hp <= 0:
			continue
		if global_position.distance_to(mob.global_position + Vector2(0, -10)) <= (19.0 if powered else 17.0):
			mob.take_damage(damage, direction, "arrow_power" if powered else "arrow")
			if GameManager.world_node != null:
				GameManager.world_node.spawn_hit_particles(global_position, Color("#ffe082") if powered else Color("#ffcc80"), 11 if powered else 7)
				GameManager.world_node.overlay_root.impact(global_position, direction, "arrow", powered or mob.hp <= 0)
			queue_free()
			return

	# 检测阻挡障碍物（树、矿石、未开栅栏）
	var world = GameManager.world_node
	if world != null:
		var t: Vector2i = world.world_to_tile(global_position)
		if world.get_tile_type(t.x, t.y) != "water" and world.is_tile_blocked(t.x, t.y, false):
			world.spawn_hit_particles(global_position, Color("#bcaaa4"), 5)
			queue_free()
			return

	if _traveled >= _max_range:
		queue_free()

func _draw() -> void:
	if powered:
		draw_colored_polygon(PackedVector2Array([Vector2(-62, 0), Vector2(-6, -3.4), Vector2(-6, 3.4)]), Color("#ffd54f88"))
		draw_colored_polygon(PackedVector2Array([Vector2(-44, 0), Vector2(-4, -1.8), Vector2(-4, 1.8)]), Color("#fff9c4cc"))
		for s: float in [-1.0, 1.0]:
			var w1: float = sin(_age * 36.0) * 2.4 * s
			draw_line(Vector2(-34, w1), Vector2(-6, -w1 * 0.5), Color(1.0, 0.96, 0.72, 0.65), 1.3)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-38,0),Vector2(-9,-1.4),Vector2(-9,1.4)]),Color("#ffed9277"))
	draw_line(Vector2(-12, 0), Vector2(6, 0), Color("#ffe082") if powered else Color("#d7ccc8"), 2.2 if powered else 2.0)
	draw_line(Vector2(-18, 0), Vector2(-10, 0), Color(1.0, 1.0, 1.0, 0.55 if powered else 0.35), 1.6)
	var tip_c := Color("#fffde7") if powered else Color("#eceff1")
	var wing_c := Color("#ffe082") if powered else Color("#cfd8dc")
	draw_polygon(
		PackedVector2Array([Vector2(10.5 if powered else 9.0, 0), Vector2(3, -3.6 if powered else -3.2), Vector2(3, 3.6 if powered else 3.2)]),
		PackedColorArray([tip_c, wing_c, wing_c])
	)
	draw_line(Vector2(-12, 0), Vector2(-15, -3), Color("#ffb300") if powered else Color("#ef5350"), 1.6)
	draw_line(Vector2(-12, 0), Vector2(-15, 3), Color("#ffb300") if powered else Color("#ef5350"), 1.6)
