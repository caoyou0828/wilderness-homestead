extends RefCounted
## 楼层种子只控制布局，采矿、机关和战斗进度另存为差量。
const NAMES := ["灰岩矿井","幽蓝洞窟","赤烬深坑"]
const TYPES := ["天然大厅","双洞室","环形矿道","地下湖泊","蜂巢洞窟","断裂峡谷","废弃矿场","水晶洞穴","古代遗迹","深渊祭坛","菌光湿地","玄武岩林","双流暗河","悬桥断层"]
const Geology := preload("res://scripts/cave_geology.gd")
const VERSION := 2
const EXITS := {"shaft":"绞盘吊笼", "cart":"斜井矿车", "ferry":"暗河渡筏", "portal":"折光星门", "altar":"深渊祭坛"}
const TASKS := {"rune":"点亮符文", "gear":"收集齿轮", "shard":"敲碎紫晶石", "sluice":"扳下水闸", "chime":"按序敲响石钟", "switch":"接通道岔"}
const BELLS := ["一 · 泉声", "二 · 森声", "三 · 星声"]
const CHIMES := [Color("#75eaff"), Color("#aaf98a"), Color("#ffd673")]
const NEW_THEMES := [[10],[10,12],[10,11],[10,12,13],[11,12,13],[10,11,13],[11,12,13],[11,12,13],[11,13],[]]
const SIZES := [40,44,48,48,52,52,56,56,60,64]
const THEMES := [[0,1,2,6],[0,1,3,6],[1,2,4,6],[2,3,4,5,6],[3,4,5,6,8],[3,4,5,6,7,8],[3,4,5,6,7,8],[4,5,7,8],[5,7,8],[9]]
const QUESTS := [["dig"],["dig","rune"],["dig","gear"],["rune","hunt","dig"],["gear","rune"],["shard","hunt"],["gear","shard"],["rune","hunt","shard"],["rune","gear","hunt","shard"],["hunt"]]
const ROCKS := [[35,50],[40,55],[45,60],[45,65],[50,70],[50,70],[55,75],[55,80],[60,85],[65,90]]
const ORES := {
	"copper_vein":{1:[10,16],2:[8,12]},
	"iron_vein":{2:[4,8],3:[10,16],4:[8,12],5:[6,10]},
	"gold_vein":{4:[3,5],5:[5,8],6:[8,12],7:[10,14],8:[12,16]},
	"diamond_vein":{9:[3,5],10:[5,8]}}
const GUARDS := [[2,3],[3,4],[3,5],[4,6],[5,7],[5,8],[6,9],[7,10],[8,11],[9,12]]
const HEALTH := [35,40,55,70,90,115,140,170,200,240,300]
const DAMAGE := [5,6,8,10,12,14,16,18,21,24,28]
const DIRS := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
var width: int
var theme: int
var entry: Vector2i
var gate: Vector2i
var tiles := {}
var props := {}
var tasks := {}
var quests := []
var guards := []
var fungi: Array[Vector2i] = []
var colonies := {}
var geodes := {}
var bridges := {}
var apron := {}
var exit_dir := Vector2i.UP
var habitats := {}
var flooded := {}
var centers: Array[Vector2i] = []
var bells: Array[Vector2i] = []
var enemies := {}
var passage := "shaft"
var modern := true
var rng := RandomNumberGenerator.new()
var threshold := 15

func _count(pair: Array) -> int:
	return rng.randi_range(pair[0],pair[1])

func _shape(p: Vector2) -> String:
	var x := absf(p.x)
	var y := absf(p.y)
	var r := p.length()
	if r > 1.03:
		return "wall"
	match theme:
		0: return "floor" if r < 0.94 else "wall"
		1: return "wall" if x < 0.12 and y > 0.16 else "floor"
		2: return "wall" if r < 0.44 else "floor"
		3: return "lake" if r < 0.60 and y > 0.09 else "floor"
		4: return "wall" if (p.snapped(Vector2.ONE*0.52)-p).length() < 0.13 else "floor"
		5: return "rift" if absf(p.x+0.25*sin(p.y*4)) < 0.16 and absf(y-0.42)>0.09 else "floor"
		6: return "wall" if absf(fposmod(x,0.44)-0.22)<0.09 and absf(y-0.4)<0.25 else "floor"
		7: return "lake" if absf(r-0.54)<0.12 and minf(x,y)>0.09 else "floor"
		8: return "wall" if absf(maxf(x,y)-0.53)<0.08 and minf(x,y)>0.15 else "floor"
		9: return "rift" if absf(r-0.55)<0.13 and minf(x,y)>0.10 else "floor"
	return "floor"

func _walk(from: Vector2i) -> Array:
	var queue := [from]
	var seen := {from:true}
	var n := 0
	while n < queue.size():
		var p: Vector2i = queue[n]
		n += 1
		for dir in DIRS:
			var q: Vector2i = p+dir
			if not seen.has(q) and tiles.get(q)=="floor" and not props.has(q):
				seen[q]=true
				queue.append(q)
	return queue

func _shuffle(a: Array) -> void:
	for i in range(a.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var temp = a[i]
		a[i] = a[j]
		a[j] = temp

func generate(seed_val: int, mine: int, depth: int, cycle: int, version := VERSION) -> void:
	modern = version >= VERSION
	var level := depth-1
	width = SIZES[level]
	var key := hash(Vector3i(seed_val,mine,depth))
	rng.seed = hash(Vector2i(key,cycle))
	var pool: Array = THEMES[level].duplicate()
	if modern:
		pool.append_array(NEW_THEMES[level])
	var favorite: int = [6,3,8][mine]
	if favorite in pool:
		pool.erase(favorite)
		pool.push_front(favorite)
	theme = pool[posmod(key+cycle,pool.size())]
	var last := ""
	for k in depth:
		var options: Array = QUESTS[k].duplicate()
		if options.size()>1:
			options.erase(last)
		last = options[posmod(hash(Vector3i(seed_val,mine,k))+cycle,options.size())]
	quests = [last]
	if depth==9:
		var more: Array = QUESTS[level].duplicate()
		more.erase(last)
		quests.append(more[rng.randi()%more.size()])
	for i in range(1,15):
		if rng.randf()<0.08+0.02*(i-1):
			threshold=i
			break
	if modern:
		# 三座矿井分别从开凿、引水、调轨起步。只换主题和任务，矿种和首层强度不变。
		if depth == 1 and mine == 1:
			theme = [3,10,12][posmod(key+cycle,3)]
			quests = ["sluice"]
		elif depth == 1 and mine == 2:
			theme = [6,11,13][posmod(key+cycle,3)]
			quests = ["gear"]
		_select_passage(depth, key + cycle)
		Geology.new().build(self, hash(Vector2i(key, cycle)), mine, depth)
	else:
		_legacy_terrain(depth)
	_populate(level,depth)

# 同一重塑周期内，旧存档已到访的层仍沿用原先的随机序列和坐标。
func _legacy_terrain(depth: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.115
	var turn := rng.randi_range(0,3)*PI/2
	var center := Vector2.ONE*width/2.0
	entry = Vector2i(center + Vector2.DOWN.rotated(-turn)*width*0.34)
	gate = Vector2i(center) if depth==10 else Vector2i(center - Vector2.DOWN.rotated(-turn)*width*0.34)
	for y in range(2,width-2):
		for x in range(2,width-2):
			var v := Vector2i(x,y)
			var jitter := Vector2(noise.get_noise_2d(x,y),noise.get_noise_2d(x+80,y))*0.105
			var kind := _shape((Vector2(v)-center).rotated(turn)/(width*0.46)+jitter)
			if v.distance_to(entry)<3.7 or v.distance_to(gate)<3:
				kind="floor"
			if kind!="wall":
				tiles[v]=kind

func _select_passage(depth: int, roll: int) -> void:
	if depth == 10:
		passage = "altar"
		return
	if "dig" in quests:
		threshold = clampi(threshold, 3, 6 + depth)
		passage = "shaft"
	elif theme in Geology.WATER_THEMES and not (theme == 7 and "rune" in quests):
		quests[0] = "sluice"
		passage = "ferry"
	elif theme == 6 or "gear" in quests:
		quests[quests.find("gear") if "gear" in quests else 0] = "switch"
		passage = "cart"
	elif "rune" in quests or (theme in [8, 9] and roll % 2 == 0):
		quests[quests.find("rune") if "rune" in quests else 0] = "chime"
		passage = "portal"
	elif "shard" in quests:
		passage = "portal"
	else:
		passage = "cart" if roll % 2 else "shaft"

func _populate(level: int, depth: int) -> void:
	var area := _walk(entry)
	if not gate in area:
		# 极端噪声夹断石桥时沿两条直角线开凿通路。
		var cursor := entry
		while cursor!=gate:
			cursor += Vector2i(signi(gate.x-cursor.x),0) if cursor.x!=gate.x else Vector2i(0,signi(gate.y-cursor.y))
			tiles[cursor]="floor"
		area=_walk(entry)
	var connected := {}
	for p in area:
		connected[p]=true
	for p in tiles.keys():
		if tiles[p]=="floor" and not connected.has(p):
			tiles.erase(p)
			bridges.erase(p)
			habitats.erase(p)
	var free := area.filter(func(p): return p.distance_to(entry)>4 and p.distance_to(gate)>2 and not bridges.has(p) and not apron.has(p))
	_shuffle(free)
	# 矿石仅占四周畅通的地块。每次放置后保留一圈可绕行的道路。
	var counts := {}
	for ore in ORES:
		if ORES[ore].has(depth):
			counts[ore]=_count(ORES[ore][depth])
	counts.rock = _count(ROCKS[level])
	_place_ore(counts,free)
	if modern:
		_protect_objectives()
	free=free.filter(func(p): return not props.has(p))
	_shuffle(free)
	for quest in quests:
		var n := 0
		match quest:
			"gear": n=4
			"rune": n=rng.randi_range(2,4)
			"shard","chime","switch": n=3
			"sluice": n=2
		for i in n:
			var target: Vector2i
			if quest=="shard":
				var ordinary := props.keys().filter(func(v): return props[v].type=="rock" and not tasks.has(v))
				target=ordinary[rng.randi()%ordinary.size()]
			elif modern:
				target = _spread_pick(free, tasks.keys(), 0)
			else:
				target=free.pop_back()
			tasks[target]=quest
			if quest == "chime":
				bells.append(target)
	for i in _count(GUARDS[level]):
		if not modern:
			guards.append(free.pop_back())
			continue
		# 祭坛卫士从中心石台现身，其他魔物仍分散在各支洞。
		var p := gate + Vector2i.DOWN if i == 0 and depth == 10 else _spread_pick(free, guards, 7)
		guards.append(p)
		enemies[p] = _monster(p, i, depth)
	_place_discoveries(free,depth)
	if modern:
		_place_colonies(free,depth)

# 小洞室里连片矿脉可能用尽宽敞的格子。留足任务石，即使遇到极窄的地形也不额外堵路。
func _protect_objectives() -> void:
	var required := threshold if "dig" in quests else 3 if "shard" in quests else 0
	if required == 0:
		return
	var rocks := 0
	for p in props:
		if props[p].type == "rock":
			rocks += 1
	if rocks >= required:
		return
	for p in props.keys():
		if props[p].type != "rock":
			props[p] = WorldGenerator.make_prop_dict("rock")
			rocks += 1
			if rocks == required:
				return
	if "dig" in quests:
		threshold = rocks
	if rocks == 0 or "shard" in quests:
		var index := quests.find("dig") if "dig" in quests else quests.find("shard")
		quests[index] = "chime" if "chime" not in quests else "rune"
		if passage == "shaft":
			passage = "portal"

func _place_ore(counts: Dictionary, free: Array) -> void:
	var at := 0
	for ore in counts:
		var cluster := []
		for i in counts[ore]:
			while true:
				var p: Vector2i
				if not cluster.is_empty():
					p=cluster.pop_back()
				elif at<free.size():
					p=free[at]
					at+=1
				else:
					break
				if p.distance_to(entry)<=4 or p.distance_to(gate)<=2 or props.has(p) or bridges.has(p) or apron.has(p):
					continue
				var clear := true
				for y in range(-1,2):
					for x in range(-1,2):
						var q := p+Vector2i(x,y)
						if tiles.get(q)!="floor" or props.has(q):
							clear=false
				if not clear:
					continue
				props[p]=WorldGenerator.make_prop_dict(ore)
				if ore!="rock" and i%3!=2:
					cluster.append(p+DIRS[rng.randi()%4]*2)
				break

# 在打乱过的候选点中尽量分散关键目标，优先落在洞室中，避免机关堵在狭窄路口。
func _spread_pick(free: Array, occupied: Array, safety: int) -> Vector2i:
	var best := -INF
	var index := 0
	for i in mini(72, free.size()):
		var p: Vector2i = free[i]
		var dist := minf(p.distance_to(entry) - safety, p.distance_to(gate))
		for other in occupied:
			dist = minf(dist, p.distance_to(other))
		var in_room := centers.any(func(center): return p.distance_to(center) < 4.5)
		var score := dist + (2.0 if in_room else 0.0)
		if score > best:
			index = i
			best = score
	return free.pop_at(index)

func _monster(p: Vector2i, index: int, depth: int) -> String:
	if index == 0:
		return "abyss_warden" if depth == 10 else "crystal_guard"
	if index == 1 and depth < 3:
		return "capling" if theme in Geology.WATER_THEMES else "flint_bug"
	if habitats.get(p) == "moss" or DIRS.any(func(d): return tiles.get(p + d) == "lake"):
		return "capling"
	if depth >= 4 and (habitats.get(p) == "quartz" or theme == 7):
		return "prism_wisp"
	var pool := ["flint_bug","capling","crystal_guard"]
	if depth >= 3:
		pool.append("prism_wisp")
	if depth >= 5:
		pool.append("ember_wyrm")
		if theme in Geology.CHASM_THEMES:
			pool.append("ember_wyrm")
	return pool[rng.randi_range(0,pool.size()-1)]

func raise_bridge() -> void:
	for p in flooded:
		tiles[p] = "floor"
		bridges[p] = flooded[p]

# 主布局和守卫已生成完毕。仅在原有可达空地及未分配任务的普通石上附加内容。
func _place_discoveries(free: Array, depth: int) -> void:
	var rocks: Array = []
	for p in props:
		if props[p].type=="rock" and not tasks.has(p):
			rocks.append(p)
	_shuffle(rocks)
	var nearest := entry
	var best := INF
	for p: Vector2i in rocks:
		if p.distance_squared_to(entry)<best:
			nearest = p
			best = p.distance_squared_to(entry)
	if nearest != entry:
		geodes[nearest] = true
	for p: Vector2i in rocks:
		if geodes.size() >= 3 + depth/3:
			break
		if not geodes.keys().any(func(other): return p.distance_to(other)<6.0):
			geodes[p] = true
	# 优先长在靠墙、临水处，给梯子、机关和守卫留出交互空间。
	for p: Vector2i in free:
		if fungi.size() >= 4 + depth/2 + (4 if theme == 10 else 0):
			break
		if p.distance_to(gate)<4:
			continue
		if habitats.get(p) != "moss" and not DIRS.any(func(d): return tiles.get(p+d)!="floor"):
			continue
		if tasks.keys().any(func(other): return p.distance_to(other)<3.5) or guards.any(func(other): return p.distance_to(other)<2.5):
			continue
		if not fungi.any(func(other): return p.distance_to(other)<5):
			fungi.append(p)

# 只让适合的自然资源在对应地貌中生长。远离通关机关，作为探索支洞的回报。
func _place_colonies(free: Array, depth: int) -> void:
	for p: Vector2i in free:
		if colonies.size() >= (2 if depth >= 4 else 1):
			return
		if p.distance_to(gate) < 6 or p.distance_to(entry) < 7 or p in fungi:
			continue
		var kind := ""
		if habitats.get(p) == "basalt" or DIRS.any(func(d): return tiles.get(p+d) == "rift"):
			kind = "ember_moss"
		elif DIRS.any(func(d): return tiles.get(p+d) == "lake" and not flooded.has(p+d)):
			kind = "spring_pool"
		elif habitats.get(p) == "quartz":
			kind = "crystal_bloom"
		if kind.is_empty() or kind in colonies.values():
			continue
		if colonies.keys().any(func(other): return p.distance_to(other) < 9.0):
			continue
		if tasks.keys().any(func(other): return p.distance_to(other) < 3.5) or fungi.any(func(other): return p.distance_to(other) < 3.0):
			continue
		if guards.any(func(other): return p.distance_to(other) < 2.5):
			continue
		colonies[p] = kind
