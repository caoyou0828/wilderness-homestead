extends RefCounted
## 海岸、飞行边界和雾层共享同一条等高线，距离单位为格。
const SIZE := 384
const CENTER := Vector2(SIZE / 2, SIZE / 2)
const HOME := Vector2i(192, 352)
const SPAWN := HOME + Vector2i(0, 6)
const SHOP := HOME + Vector2i(6, 3)
const DOCK := HOME + Vector2i(7, 8)
const FOG_LIMIT := 4.5
const BEACH_WIDTH := 7.2

var noise: FastNoiseLite
var phase: float
var land_chunks := {}
var fog: Image
var forms: Dictionary
var lakes := {}
var approaches: Dictionary

func _init(coast: FastNoiseLite, angle: float, landforms: Dictionary, paths: Dictionary, chunk_size: int) -> void:
	noise = coast
	phase = angle
	forms = landforms
	approaches = paths
	_chart_coast(chunk_size)
	# 两条支流从高地湖泊流向海湾。主河经家园瀑布汇入西侧池塘。
	_river(110, 132, 376, [160, 199, 245, 282])
	_river(265, 85, 376, [112, 149, 188, 224, 260, 299])
	_river(HOME.x - 9, 48, HOME.y + 1, [78, 116, 154, 201, 244, 280, 319, HOME.y - 2])
	_basin(Vector2i(183, 52), Vector2(14, 10), "water")
	_basin(Vector2i(110, 132), Vector2(19, 12), "water")
	_basin(Vector2i(265, 85), Vector2(13, 16), "water")
	_basin(Vector2i(183, 180), Vector2(19, 10), "water")
	_basin(Vector2i(62, 216), Vector2(12, 18), "water")
	_basin(Vector2i(297, 246), Vector2(12, 9), "water")
	_basin(Vector2i(CENTER),Vector2(13,9),"mountain")
	for y in range(201,206):
		for x in range(190,195):
			forms.erase(Vector2i(x,y))
			approaches[Vector2i(x,y)]=true

func inland(tile: Vector2) -> float:
	var p := tile - CENTER
	var radius := p.length()
	if radius < 136.0:
		return 160.0 - radius
	var a := p.angle() + phase
	var coast := 161.0 + 8.0 * sin(5.0*a) + 5.0 * cos(9.0*a) + 3.0 * sin(16.0*a)
	coast += 6.0 * noise.get_noise_2d(tile.x, tile.y)
	# 南港留一段平缓沙洲，保证不同种子下栈桥和进港航线都在水上。
	var harbor := (1.0 - smoothstep(10.0, 37.0, absf(p.x))) * smoothstep(132.0, 145.0, p.y)
	return lerpf(coast - radius, float(DOCK.y) - tile.y, harbor)

func in_fog(tile: Vector2) -> bool:
	return inland(tile) <= -FOG_LIMIT

func beach_width_at(tile: Vector2) -> float:
	# 家园门前耕地与初始果林保留草甸（y <= 355），两侧海湾及环岛海岸全面拓宽沙滩
	var near_home := (1.0 - smoothstep(9.0, 18.0, absf(tile.x - float(HOME.x)))) * (1.0 - smoothstep(float(HOME.y) + 2.2, float(HOME.y) + 4.2, tile.y))
	return lerpf(BEACH_WIDTH, 3.8, near_home)

func _chart_coast(chunk_size: int) -> void:
	# 每格一个灰度采样点，整张图只在进入世界时上传一次。
	fog = Image.create(SIZE, SIZE, false, Image.FORMAT_R8)
	for y in SIZE:
		for x in SIZE:
			var d := -inland(Vector2(x+0.5,y+0.5))
			if d > 0.0:
				fog.set_pixel(x, y, Color(clampf(d / (FOG_LIMIT * 2.0), 0, 1), 0, 0))
			else:
				land_chunks[Vector2i(x/chunk_size,y/chunk_size)] = true

func _basin(center: Vector2i, radii: Vector2, kind: String) -> void:
	var bounds := Vector2i((radii * 1.3).ceil())
	for dy in range(-bounds.y, bounds.y + 1):
		for dx in range(-bounds.x, bounds.x + 1):
			var p := center + Vector2i(dx,dy)
			var distance := (Vector2(dx,dy) / radii).length()
			if distance > 1.0 + 0.32 * noise.get_noise_2d(p.x*1.7, p.y*1.7):
				continue
			if not approaches.has(p) and not forms.has(p):
				forms[p] = kind
			if kind == "water" and forms.get(p) == "water":
				lakes[p] = true

func _river(base: int, source: int, end: int, bridges: Array) -> void:
	var x := base
	for y in range(source, end + 1):
		var distance := 999
		for row in bridges:
			distance = mini(distance, mini(absi(y - row), absi(y - row - 1)))
		var home := base == HOME.x - 9
		var strength := smoothstep(0, 18, y - source)
		if home:
			strength *= 1.0 - smoothstep(HOME.y - 26, HOME.y - 12, y)
		var target := base + roundi(strength * (9.0 * sin(y * 0.073 + phase + base) + 8.0 * noise.get_noise_2d(base,y)))
		if home:
			var bend := smoothstep(152,174,y)*(1.0-smoothstep(205,228,y))
			target=roundi(lerpf(target,171.0,bend))
		if distance > 1:
			x += clampi(target - x, -1, 1)
		if distance == 0:
			for dx in range(-3,5):
				var p := Vector2i(x+dx, y)
				if dx in [-1,0,1,2]:
					forms[p] = "bridge"
				else:
					approaches[p] = true
		elif (home and y in [94, 263, HOME.y + 1]) or (not home and y == source + 36):
			for dx in range(-3,5):
				forms[Vector2i(x+dx, y)] = "waterfall" if dx in [0,1] else "cliff"
			for dx in [0,1]:
				forms[Vector2i(x+dx, y+1)] = "water"
		else:
			for dx in range(3 if distance > 2 and noise.get_noise_2d(x,y) > 0.1 else 2):
				forms[Vector2i(x+dx, y)] = "water"
