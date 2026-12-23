extends RefCounted
## 徒手、近战和弓箭。攻击力与饱食消耗沿用物品表，命中后才扣除近战耐久。
var actor: FarmPlayer

func _init(owner: FarmPlayer) -> void:
	actor = owner

func punch(t: Vector2i) -> void:
	SfxManager.play("swing")
	var dmg := roundi(7.0 * GameManager.get_damage_multiplier())
	try_melee_attack(dmg, "punch")
	var world = GameManager.world_node
	if world != null and not world.in_interior:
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

func aim_from_bow(target: Vector2) -> Vector2:
	var offset := target - (actor.global_position + Vector2(0,-15))
	return offset.normalized() if offset.length_squared() > 4.0 else actor.facing

func shoot(item: Dictionary, powered: bool = false) -> bool:
	if not GameManager.remove_item("arrow", 1):
		SfxManager.play("error")
		EventBus.toast_requested.emit("缺少【羽箭】！请按 Tab 手搓或在货摊购买。", Color("#ffb74d"))
		return false
	var origin := actor.global_position + Vector2(0,-15)
	var direction := actor.facing
	var dmg := _damage(item, 24)
	if powered:
		dmg = maxi(dmg + 4, roundi(float(dmg) * 1.35))
	GameManager.world_node.spawn_arrow(origin + direction * 12.0, direction, dmg, powered)
	if powered:
		actor.on_action_impact(0.92, direction)
		GameManager.world_node.overlay_root.impact(origin + direction * 14.0, direction, "arrow", false)
		SfxManager.play("bow_power", 0.05, -0.5)
	else:
		actor.motion.impulse_squash(1.0)
		SfxManager.play("bow_shoot")
	actor.survival.spend_hunger(float(item.get("hunger_cost", 0.6)))
	GameManager.damage_tool_in_slot(GameManager.selected_slot, 1)
	return true

func try_melee_attack(damage: int, override_tool: String = "") -> bool:
	if GameManager.world_node != null and GameManager.world_node.in_interior:
		return false
	var hit_any := false
	var held = GameManager.get_selected_item()
	var tool := String(ItemDB.get_item(held.id).get("tool_type","")) if held!=null else ""
	var thrust := held!=null and String(held.id).ends_with("_spear")
	var hit_tool := override_tool if not override_tool.is_empty() else ("spear" if thrust else tool)
	var reach := 65.0 if thrust else 54.0
	for mob in GameManager.world_node.creatures_near(actor.global_position, reach):
		if not is_instance_valid(mob) or not mob.is_visible_in_tree() or mob.is_queued_for_deletion() or mob.hp <= 0:
			continue
		var diff: Vector2 = mob.global_position - actor.global_position
		var dist := diff.length()
		if dist>reach or (dist>=14.0 and diff.normalized().dot(actor.facing)<0.15):
			continue
		# 枪尖可够到两格外，贴身仍有容错，远处只刺中瞄准线附近的目标。
		if thrust and absf(diff.cross(actor.facing))>19.0:
			continue
		mob.take_damage(damage, actor.facing, hit_tool)
		if held!=null and held.id=="venom_spear":
			mob.slow = 3.0
		if GameManager.world_node != null:
			var contact: Vector2 = mob.global_position + Vector2(0, -12)
			GameManager.world_node.spawn_hit_particles(contact, Color("#ff8a65"), 5)
			GameManager.world_node.overlay_root.impact(contact, actor.facing, "melee", mob.hp <= 0)
		hit_any = true
	if hit_any:
		actor.on_action_impact(1.15, actor.facing)
	return hit_any
