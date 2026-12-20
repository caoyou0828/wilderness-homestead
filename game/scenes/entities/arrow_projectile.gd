class_name ArrowProjectile
extends Node2D
## 远程木弓/铁弓射出的飞行羽箭

var direction: Vector2 = Vector2.RIGHT
var speed: float = 470.0
var damage: int = 24
var _traveled: float = 0.0
var _max_range: float = 360.0

func setup(start_pos: Vector2, dir: Vector2, dmg: int) -> void:
	global_position = start_pos
	direction = dir.normalized()
	rotation = direction.angle()
	damage = dmg

func _physics_process(delta: float) -> void:
	if TimeManager.paused or GameManager.ui_modal_open:
		return
	var step := direction * speed * delta
	global_position += step
	_traveled += step.length()

	# 检测命中怪物/野兔（忽略白天隐身未激活的夜间生物）
	for mob in get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(mob) or not mob.is_visible_in_tree():
			continue
		if global_position.distance_to(mob.global_position + Vector2(0, -10)) <= 17.0:
			mob.take_damage(damage, direction)
			if GameManager.world_node != null:
				GameManager.world_node.spawn_hit_particles(global_position, Color("#ffcc80"), 7)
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
	draw_line(Vector2(-12, 0), Vector2(6, 0), Color("#d7ccc8"), 2.0)
	draw_line(Vector2(-18, 0), Vector2(-10, 0), Color(1.0, 1.0, 1.0, 0.35), 1.5)
	draw_polygon(
		PackedVector2Array([Vector2(9, 0), Vector2(3, -3.2), Vector2(3, 3.2)]),
		PackedColorArray([Color("#eceff1"), Color("#cfd8dc"), Color("#cfd8dc")])
	)
	draw_line(Vector2(-12, 0), Vector2(-15, -3), Color("#ef5350"), 1.5)
	draw_line(Vector2(-12, 0), Vector2(-15, 3), Color("#ef5350"), 1.5)
