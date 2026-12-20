extends RefCounted
## 徒手、近战和弓箭。攻击力与饱食消耗沿用物品表，命中后才扣除近战耐久。
var actor: FarmPlayer

func _init(owner: FarmPlayer) -> void:
	actor = owner

func punch() -> void:
	actor.motion.play("punch", actor.facing, 0.28)
	SfxManager.play("swing")
	var dmg := roundi(7.0 * GameManager.get_damage_multiplier())
	try_melee_attack(dmg)
	var world = GameManager.world_node
	if world != null and not world.in_interior:
		var t: Vector2i = actor.get_target_tile()
		if String(world.get_prop_at(t.x, t.y).get("type", "")) == "wild_hive":
			world.hit_prop(t.x, t.y, "hand", dmg, 1)

func _damage(item: Dictionary, base: int) -> int:
	return roundi(float(item.get("combat_damage", base)) * GameManager.get_damage_multiplier())

func strike_with_item(item: Dictionary, base: int) -> bool:
	if not try_melee_attack(_damage(item, base)):
		return false
	actor.survival.spend_hunger(float(item.get("hunger_cost", 0.9)))
	GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
	return true

func shoot(item: Dictionary, aim: Vector2) -> bool:
	if not GameManager.remove_item("arrow", 1):
		SfxManager.play("error")
		EventBus.toast_requested.emit("缺少【羽箭】！请按 Tab 手搓或在货摊购买。", Color("#ffb74d"))
		return false
	var origin := actor.global_position + Vector2(0, -12)
	var direction := (aim - origin).normalized()
	if direction.length_squared() < 0.01:
		direction = actor.facing
	GameManager.world_node.spawn_arrow(origin + direction * 12.0, direction, _damage(item, 24))
	SfxManager.play("bow_shoot")
	actor.survival.spend_hunger(float(item.get("hunger_cost", 0.6)))
	GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
	return true

func try_melee_attack(damage: int) -> bool:
	if GameManager.world_node != null and GameManager.world_node.in_interior:
		return false
	var hit_any := false
	var reach := 54.0
	for mob in actor.get_tree().get_nodes_in_group("creatures"):
		if not is_instance_valid(mob) or not mob.is_visible_in_tree():
			continue
		var diff: Vector2 = mob.global_position - actor.global_position
		var dist := diff.length()
		if dist <= reach:
			if dist < 14.0 or diff.normalized().dot(actor.facing) >= 0.15:
				var held = GameManager.get_selected_item()
				var tool := String(ItemDB.get_item(held.id).get("tool_type","")) if held!=null else ""
				mob.take_damage(damage, actor.facing,tool)
				if held!=null and held.id=="venom_spear":
					mob.slow = 3.0
				if GameManager.world_node != null:
					GameManager.world_node.spawn_hit_particles(mob.global_position + Vector2(0, -10), Color("#ff8a65"), 6)
				hit_any = true
	if hit_any:
		actor.on_action_impact(1.15)
	return hit_any
