extends RefCounted
## 楼层种子只控制布局，采矿、机关和战斗进度另存为差量。
const NAMES := ["灰岩矿井","幽蓝洞窟","赤烬深坑"]
const TYPES := ["天然大厅","双洞室","环形矿道","地下湖泊","蜂巢洞窟","断裂峡谷","废弃矿场","水晶洞穴","古代遗迹","深渊祭坛"]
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

func generate(seed_val: int, mine: int, depth: int, cycle: int) -> void:
	var level := depth-1
	width = SIZES[level]
	var key := hash(Vector3i(seed_val,mine,depth))
	rng.seed = hash(Vector2i(key,cycle))
	var pool: Array = THEMES[level].duplicate()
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
	var free := area.filter(func(p): return p.distance_to(entry)>4 and p.distance_to(gate)>2)
	_shuffle(free)
	# 矿石仅占四周畅通的地块。每次放置后保留一圈可绕行的道路。
	var counts := {}
	for ore in ORES:
		if ORES[ore].has(depth):
			counts[ore]=_count(ORES[ore][depth])
	counts.rock = _count(ROCKS[level])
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
				if p.distance_to(entry)<=4 or p.distance_to(gate)<=2 or props.has(p):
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
	free=free.filter(func(p): return not props.has(p))
	_shuffle(free)
	for quest in quests:
		var n := 0
		match quest:
			"gear": n=4
			"rune": n=rng.randi_range(2,4)
			"shard": n=3
		for i in n:
			var target: Vector2i
			if quest=="shard":
				var ordinary := props.keys().filter(func(v): return props[v].type=="rock" and not tasks.has(v))
				target=ordinary[rng.randi()%ordinary.size()]
			else:
				target=free.pop_back()
			tasks[target]=quest
	for i in _count(GUARDS[level]):
		guards.append(free.pop_back())
