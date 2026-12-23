extends RefCounted
## 岛屿独立进度。日期以总天数保存，商船回信沿用商店的到货时刻。
const Chart := preload("res://scripts/sea_chart.gd")
const REPAIRS := {"wood":8, "rope":2, "stone":4}
const GIFTS := ["田园", "赶海", "远征"]
const BONUS := ["compost", "fish_bait", "salt"]
const ISLAND_ONLY := ["shore","bottle","sent","reply","hull","return"]
const ENTRIES := {
	"shore":["潮声又起","fan_shell","海水从鞋尖退去。东边那座挂风铃的小店，竟和梦里一模一样。"],
	"fire":["第一夜的火光","campfire","火苗一起，紫雾便往树后缩了缩。我把湿透的外衣晾在了火边。"],
	"harvest":["泥土的气味","radish","手上全是泥。今天，我终于能吃上自己种的东西了。"],
	"catch":["银鳞","fishing_rod","水面一晃，掌心多了条活蹦乱跳的小家伙。记下水域，明天再来。"],
	"pet":["脚步声","fiber","身边传来细碎的脚步声。我给这位新住客也留了份晚饭。"],
	"ruin":["旧营地","copper_ingot","旧箱盖上刻着两盏灯和一座塔。有人在这里等过回家的船。"],
	"bottle":["瓶中信","kelp","纸条只剩一行字迹。『看见两盏浮灯都亮了，再朝高塔去。』"],
	"ship":["海盐味的钱袋","shipping_bin","昨夜放进箱子的货已经取走了，钱袋上打了个漂亮的水手结。"],
	"home":["窗里窗外","farmhouse","海风把窗棂吹得咯咯响。我翻了个身，头一回在自己的床上睡着了。"],
	"season":["换季","wheat","翻到新的一页，连海风的味道都变了。该把下一季的种子找出来了。"],
	"peak":["望云台","cloud_herb","云缝开了一瞬。海的那头，群岛像一串散落的珍珠。"],
	"deep":["岩层的心跳","echo_shard","深渊安静下来。我把耳朵贴近石壁，听到了很远很远的潮声。"],
	"sent":["托海风捎去","rope","我给过路的水手留了份薄礼，在纸上画下梦里的白帆。"],
	"reply":["老潮的回信","salt","『船不渡客，海图可以送你。修好栈桥边的旧船，跟着浮灯走。』"],
	"hull":["白帆升起","wood","旧木板换好了。抓住缆绳的一刻，我才发现自己的手在发抖。"],
	"return":["归港","tide_lamp","岸边亮起一点暖光。从海上回望小岛，才发觉这里像家。"]
}
const CLUES := {
	"shore":"在翠汐初岛的南岸醒来。",
	"fire":"在制作页找篝火。带上木头和石头，在平地上放下第一座篝火。",
	"harvest":"种下一粒种子，浇水，等它成熟后亲手收获。按 G 查看采收工具。",
	"catch":"试着钓鱼、撒网、下蟹笼，或在海边赶海。按 L 查各水域的渔获。",
	"pet":"建好畜舍，在商店买一只动物，或带着牵引绳去野外结识新朋友。",
	"ruin":"在荒野寻找残破的石柱，打开附近尚未被人发现的旧箱子。",
	"bottle":"雨后沿沙滩走一走。捡起潮水送来的漂流瓶。",
	"ship":"把准备出售的东西放进出货箱，等第二天收钱。",
	"home":"盖好农舍后，进屋在自己的床上睡一晚。",
	"season":"在这里生活到换季的那一天。",
	"peak":"穿过云巅山的三段山路。在山顶的望云台停下来远眺。",
	"deep":"下到矿洞第十层，解开机关，打开深渊宝箱。",
	"sent":"带上一件薄礼去南岸月影商店或栈桥，在雾海回信页寄出。",
	"reply":"寄信后，次日早上八点二十分，商船会把回信送来。",
	"hull":"读过回信，带着木头、草绳和石头到南岸修船。",
	"return":"在航海图上点亮两盏浮灯，抵达塔港后，在南岸确认启航。"
}
var world: MainWorld
var entries := {}
var pages: Array[String] = []
var gift := -1
var trips := 0
var seals := 0
var last_day := 0
var last_bonus := false
var plan_day := 0
var chart: Chart
var _fish := {}

func _init(owner: MainWorld) -> void:
	world = owner

func reset(data: Dictionary) -> void:
	pages.clear()
	entries = {}
	var saved: Dictionary = data.get("entries",{})
	for key: String in ENTRIES:
		if world.generator.island == null and key in ISLAND_ONLY:
			continue
		pages.append(key)
		if saved.has(key):
			entries[key] = int(saved[key])
	gift = int(data.get("gift",-1))
	trips = int(data.get("trips",0))
	seals = int(data.get("seals",0))
	last_day = int(data.get("last_day",0))
	last_bonus = bool(data.get("last_bonus",false))
	plan_day = 0
	chart = null
	_fish.clear()
	for area: Dictionary in ItemDB.fisheries.zones.values():
		for gear in ["rod","net","pot"]:
			_fish.merge(area.get(gear,{}))
	if world.generator.island != null:
		remember("shore")
	if int(data.get("plan_day",0)) == TimeManager.day and can_plan():
		var plan := get_chart()
		for dest in data.get("steps",[]):
			if not plan.move(int(dest)):
				plan.reset()
				break
	sync_mail(false)

func snapshot() -> Dictionary:
	var result := {"entries":entries.duplicate(), "gift":gift, "trips":trips, "seals":seals,
		"last_day":last_day, "last_bonus":last_bonus}
	if chart != null and plan_day == TimeManager.day and not chart.steps.is_empty() and can_plan():
		result.plan_day = plan_day
		result.steps = chart.steps.duplicate()
	return result

func remember(key: String) -> void:
	if not entries.has(key) and key in pages:
		entries[key] = TimeManager.day

func sync_mail(notify := true) -> void:
	if not entries.has("sent") or entries.has("reply"):
		return
	var due := int(entries.sent) + 1
	if TimeManager.day < due or (TimeManager.day == due and not GameManager.economy.ship_delivered()):
		return
	entries.reply = due
	if notify:
		SfxManager.play("intro_chime")
		EventBus.toast_requested.emit("月影商船捎来了回信。按 N 展开雾铃浅礁的海图。", Color("#8eefdf"))

func at_port() -> bool:
	if world.generator.island == null or world.player == null or world.in_interior or world.on_expedition or world.ranch.flying:
		return false
	var p := world.player.global_position / MainWorld.TILE_SIZE
	var shop := Vector2(WorldGenerator.Island.SHOP) + Vector2.ONE
	var dock := Vector2(WorldGenerator.Island.DOCK)
	return p.distance_to(shop) <= 3.4 or p.distance_to(dock) <= 3.1

func on_skiff(point: Vector2) -> bool:
	if not entries.has("hull") or not at_port():
		return false
	# 只响应船身与帆，保留相邻水格和已经布下的蟹笼交互。
	var offset := point - world.atmosphere.skiff.global_position
	if Rect2(-23,-12,46,17).has_point(offset) or Rect2(-16,-44,32,32).has_point(offset):
		return not world.fishery.pots.has(world.world_to_tile(point))
	return false

func matches(kind: int, id: String) -> bool:
	match kind:
		0: return ItemDB.get_item(id).has("harvest")
		1: return _fish.has(id)
		2: return id in ["cloud_tea","echo_shard"]
	return false

# 让玩家预览并切换具体那一格，避免自动消耗高星作物或稀有渔获。
func offers(kind: int) -> Array[int]:
	var found: Array[int] = []
	var slots := GameManager.inventory
	for i in slots.size():
		if slots[i] != null and matches(kind,slots[i].id) and int(slots[i].count) > 0:
			found.append(i)
	found.sort_custom(func(a: int,b: int):
		return ItemDB.slot_price(slots[a]) < ItemDB.slot_price(slots[b]))
	return found

func send(kind: int, slot: int, id: String, grade: int) -> bool:
	if gift != -1 or not at_port() or slot < 0 or slot >= GameManager.inventory.size():
		return false
	var stack = GameManager.inventory[slot]
	if stack == null or stack.id != id or int(stack.get("quality",0)) != grade or int(stack.count) < 1 or not matches(kind,id):
		return false
	gift = kind
	remember("sent")
	GameManager.consume_slot(slot,1)
	SfxManager.play("pickup")
	return true

func repair() -> bool:
	sync_mail()
	if not entries.has("reply") or entries.has("hull") or not at_port() or not GameManager.has_ingredients(REPAIRS):
		return false
	GameManager.bag.consume_materials(REPAIRS,1)
	remember("hull")
	EventBus.inventory_changed.emit()
	SfxManager.play("chop")
	return true

func can_plan() -> bool:
	return world.generator.island != null and entries.has("hull") and last_day < TimeManager.day

func get_chart() -> Chart:
	if chart == null or plan_day != TimeManager.day:
		chart = Chart.new(trips)
		plan_day = TimeManager.day
	return chart

func has_seal(index: int) -> bool:
	return (seals & (1 << index)) != 0

func golden_sail() -> bool:
	return seals == (1 << Chart.ROUTES.size()) - 1

# 每次回到雾铃浅礁都可再取一盏，错过漂流箱也保留基础奖励。
static func reward(index: int) -> Dictionary:
	match index:
		1: return {"fish_bait":4}
		2: return {"compost":2}
	return {"tide_lamp":1}

func manifest(index: int, bonus: bool) -> Dictionary:
	var cargo := reward(index)
	if bonus:
		var id: String = BONUS[gift]
		cargo[id] = int(cargo.get(id,0)) + 2
	return cargo

static func contents(cargo: Dictionary) -> String:
	var labels := PackedStringArray()
	for key: String in cargo:
		labels.append("%s ×%d" % [ItemDB.get_item_name(key),cargo[key]])
	return "、".join(labels)

# 路线完成后仍可撤步，点“启航并返港”才提交。禁止异地交付、跨日沿用与重复领取。
func sail() -> String:
	if not can_plan() or not at_port() or plan_day != TimeManager.day or chart == null or not chart.arrived():
		return ""
	last_bonus = (chart.marks & Chart.CARGO) != 0
	var cargo := manifest(chart.index,last_bonus)
	if chart.perfect() and not has_seal(chart.index):
		seals |= 1 << chart.index
		if golden_sail():
			cargo.golden_model = 1
			world.harbor.model_claimed=true
	trips += 1
	last_day = TimeManager.day
	remember("return")
	chart = null
	var dropped := false
	for key: String in cargo:
		if GameManager.bag.add_or_drop(key,cargo[key]) > 0:
			dropped = true
	EventBus.inventory_changed.emit()
	return contents(cargo) + ("（余量在脚边）" if dropped else "")

func objective() -> String:
	if world.generator.island == null:
		return "漂流手记  %d / %d" % [entries.size(),pages.size()]
	if gift < 0:
		if at_port():
			return "月影商店 · 选择一份薄礼"
		if not entries.has("fire") and TimeManager.day == 1:
			return "篝火 · 木头 %d/3  石头 %d/4" % [mini(GameManager.count_item("wood"),3),mini(GameManager.count_item("stone"),4)]
		return "雾海回信 · 去南岸月影商店"
	if not entries.has("reply"):
		return "商船回信 · %s 08:20" % ("明早" if TimeManager.day == int(entries.sent) else "今早")
	if not entries.has("hull"):
		return "备齐材料 · 去南岸修船"
	if last_day >= TimeManager.day:
		return "已返港 · 明日再航"
	if trips == 0:
		return "白帆待发 · 南岸栈桥"
	return "再航 · " + Chart.ROUTES[trips % Chart.ROUTES.size()].name
