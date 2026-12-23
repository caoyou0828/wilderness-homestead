extends RefCounted
## 海岸用自己的坐标散列。保留原有陆地随机序列、树木、船道与岸线碰撞。
const NAMES := {
	"shell_fan":"彩扇贝壳", "sea_wrack":"搁浅海带", "drift_log":"漂流木",
	"clam_pool":"潮池花蛤", "sand_crab":"招潮蟹", "coconut_palm":"椰子树",
	"drift_bottle":"海潮漂流瓶", "flotsam_chest":"沉船漂流箱"
}
const COLORS := {
	"shell_fan":Color("#ffbcb5"), "sea_wrack":Color("#71d098"), "drift_log":Color("#d6955a"),
	"clam_pool":Color("#99edfc"), "sand_crab":Color("#ff7f52"), "coconut_palm":Color("#e8cf6c"),
	"drift_bottle":Color("#84f5e8"), "flotsam_chest":Color("#f0c265")
}
const LOOT := {
	"shell_fan":{"fan_shell":1}, "sea_wrack":{"kelp":2}, "drift_log":{"wood":2,"fiber":1},
	"clam_pool":{"surf_clam":2}, "sand_crab":{"fiddler_crab":1}, "coconut_palm":{"coconut":2}
}
const REGEN_DAYS := {
	"clam_pool":1, "sand_crab":1, "shell_fan":2, "sea_wrack":2, "drift_log":3, "coconut_palm":3
}
const HARBOR := {
	Vector2i(-4,-1):"coconut_palm", Vector2i(10,-1):"coconut_palm",
	Vector2i(-1,1):"shell_fan", Vector2i(-4,1):"sand_crab",
	Vector2i(4,1):"clam_pool", Vector2i(4,-1):"drift_log"
}

static func resource(offset: Vector2i, depth: float, roll: int) -> String:
	if HARBOR.has(offset):
		return HARBOR[offset]
	if absi(offset.x) <= 11 and absi(offset.y) <= 3:
		return ""
	# 拓宽后的沙滩留出更多开阔沙地，大幅降低招潮蟹与地物密度。
	if depth < 2.1:
		if roll < 24: return "clam_pool"
		if roll < 40: return "sand_crab"
		if roll < 68: return "sea_wrack"
		if roll < 96: return "shell_fan"
	elif depth < 4.6:
		if roll < 20: return "drift_log"
		if roll < 42: return "shell_fan"
		if roll < 50: return "sand_crab"
	else:
		if roll < 22: return "coconut_palm"
		if roll < 34: return "drift_log"
	return ""

# 时间由 06:00 算起，每十二小时一个周期。海湾低潮时露出潮池，涨潮时鱼群靠岸。
static func low_tide() -> bool:
	return fposmod(TimeManager.time_of_day * 24.0, 12.0) < 4.0

static func tide_text() -> String:
	return "低潮 · 赶海" if low_tide() else "涨潮 · 海钓"

static func tide_height() -> float:
	# 08:00 / 20:00 最低，潮高不足四分之一时露出花蛤。
	return 0.5-0.5*cos((TimeManager.time_of_day*24.0-2.0)*TAU/12.0)

static func tide_status() -> Dictionary:
	var cycle_h := fposmod(TimeManager.time_of_day * 24.0, 12.0)
	var is_low := cycle_h < 4.0
	var prog := (cycle_h / 4.0) if is_low else ((cycle_h - 4.0) / 8.0)
	var left_h := (4.0 - cycle_h) if is_low else (12.0 - cycle_h)
	var total_mins := maxi(10, int(round(left_h * 6.0)) * 10)
	var hh := total_mins / 60
	var mm := total_mins % 60
	var left_txt := ("%d时%02d分" % [hh, mm]) if (hh > 0 and mm > 0) else (("%d小时" % hh) if hh > 0 else ("%d分钟" % mm))
	var next_name := "涨潮" if is_low else "退潮"
	return {
		"low": is_low,
		"progress": clampf(prog, 0.0, 1.0),
		"height": tide_height(),
		"label": "%s · %s后%s" % ["退潮赶海" if is_low else "涨潮海钓", left_txt, next_name]
	}

# 画面中的鱼影、鼠标预览与实际抛竿共用同一个鱼群判定（降低密度，凸显鱼群热点）。
static func shoal(generator, tile: Vector2i) -> bool:
	if generator.island == null or generator.get_biome_at_tile(tile.x,tile.y) != "ocean":
		return false
	if tile == generator.spawn_tile + Vector2i(1,3):
		return true
	if posmod(hash(Vector3i(tile.x,tile.y,generator.seed_value ^ 977)), 23) != 0:
		return false
	var depth: float = -generator.island.inland(Vector2(tile)+Vector2.ONE*0.5)
	return depth > 0.35 and depth < 2.8

static func can_pick(kind: String, data: Dictionary, hero) -> bool:
	match kind:
		"coconut_palm":
			return TimeManager.day - int(data.get("picked_day", -5)) >= REGEN_DAYS.coconut_palm
		"clam_pool": return low_tide()
		"sand_crab":
			return hero != null and hero.movement.is_sneaking and hero.movement.dash_remaining <= 0.0
	return NAMES.has(kind)

static func hint(kind: String, data: Dictionary, hero) -> String:
	if not can_pick(kind, data, hero):
		match kind:
			"sand_crab": return "招潮蟹怕脚步声，按住 [C] 慢走靠近，再按 [E] 捕捉"
			"clam_pool": return "涨潮淹没了花蛤 · 06:00–10:00 或 18:00–22:00 再来"
			"coconut_palm": return "椰子还需 %d 天成熟 · 斧头可伐木" % (int(data.get("picked_day", -5)) + REGEN_DAYS.coconut_palm - TimeManager.day)
	match kind:
		"sand_crab": return "保持慢走 · [E] 捕捉招潮蟹 · 搭配青椰做焗蟹"
		"clam_pool": return "[E] 低潮摸花蛤 · 涨潮后换鱼竿试试"
		"coconut_palm": return "[E] 摘椰子 · 每 3 天结果 · 斧头可伐木"
		"drift_log": return "[E] 拆漂流木 · 木头和干草"
		"drift_bottle": return "[E] 拾取海潮漂流瓶 · 雨后潮水冲来的远海信物"
		"flotsam_chest": return "[E] 开启沉船漂流箱 · 雨后浪潮冲上岸的意外收获"
	return "[E] 捡起%s" % NAMES.get(kind, "")

static func gather(w, chunk: Dictionary, local: String, tile: Vector2i) -> bool:
	var prop: Dictionary = chunk.props[local]
	var kind: String = prop.type
	if not can_pick(kind, prop, w.player):
		return false
	var center: Vector2 = w.tile_to_world_center(tile)
	if kind in ["drift_bottle", "flotsam_chest"]:
		w.chunk_stream.erase_prop(chunk, local)
		w.views.remove(tile, "prop")
		chunk.dirty = true
		if kind == "drift_bottle":
			w.voyage.remember("bottle")
			var gold_b := randi_range(16, 34)
			GameManager.add_gold(gold_b)
			var bloot := {"fan_shell": randi_range(1, 2), ItemDB.random_seasonal_seed(TimeManager.get_season()): randi_range(2, 3)}
			if randf() < 0.35:
				bloot["echo_shard"] = 1
			w.collect_forage(center, bloot)
			w.spawn_hit_particles(center - Vector2(0, 6), COLORS[kind], 10)
			SfxManager.play("intro_chime", 0.06, -5.0)
			EventBus.toast_requested.emit("开启海潮漂流瓶！发现 +%d 金币与远海冲来的种子信物。" % gold_b, Color("#84f5e8"))
		else:
			var gold_c := randi_range(40, 82)
			GameManager.add_gold(gold_c)
			var cloot := {"wood": 3, "fan_shell": 2}
			cloot["iron_ingot" if randf() < 0.45 else "copper_ingot"] = randi_range(1, 2)
			if randf() < 0.40:
				cloot["echo_shard"] = 1
			w.collect_forage(center, cloot)
			w.spawn_hit_particles(center - Vector2(0, 8), COLORS[kind], 15)
			w.overlay_root.impact(center - Vector2(0, 8), Vector2.UP, "lantern", true)
			SfxManager.play("chest_open")
			EventBus.toast_requested.emit("开启沉船漂流箱！获得 +%d 金币、金属锭与海岸物资！" % gold_c, Color("#ffe082"))
		return true
	if kind == "coconut_palm":
		prop.picked_day = TimeManager.day
		w.views.refresh_at(tile.x,tile.y,"prop")
	else:
		w.chunk_stream.erase_prop(chunk, local)
		w.views.remove(tile,"prop")
		if not chunk.has("shore_returns"):
			chunk.shore_returns = {}
		chunk.shore_returns[local] = {"type":kind, "day":TimeManager.day+REGEN_DAYS[kind]}
	chunk.dirty = true
	w.collect_forage(center,LOOT[kind])
	if kind in ["clam_pool","sand_crab"]:
		for id in LOOT[kind]:
			w.fishery.record(id,LOOT[kind][id])
	w.spawn_hit_particles(center-Vector2(0,5),COLORS[kind],6)
	SfxManager.play("water" if kind in ["clam_pool","sand_crab"] else "pickup")
	return true
