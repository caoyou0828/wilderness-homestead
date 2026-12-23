extends RefCounted
## 岸线的采样数据由地表和移动共用，不依赖区块是否已绘制。
const SIZE := WorldGenerator.CHUNK_SIZE
const TILE := WorldGenerator.TILE_SIZE
const MARGIN := 2
const WIDTH := SIZE + MARGIN * 2
const DRY := -32.0
const Features := preload("res://scripts/chunk_features.gd")
const SURFACE_TILES := ["water","grass","savanna_grass","forest_floor","rock_ground","sand"]

class Section:
	var mask := Image.create(WIDTH, WIDTH, false, Image.FORMAT_RGBA8)
	var area := Rect2i()
	var first_tile: Vector2i
	var samples := PackedByteArray()
	var texture: ImageTexture

	func _init() -> void:
		samples.resize(WIDTH * WIDTH)
		samples.fill(0)

	func channel_texture() -> ImageTexture:
		if texture == null:
			texture = ImageTexture.create_from_image(mask)
		return texture

var world: MainWorld
var sections := {}

func _init(owner_world: MainWorld) -> void:
	world = owner_world

func section(coord: Vector2i) -> Section:
	if sections.has(coord):
		return sections[coord]
	var data := Section.new()
	data.first_tile = coord * SIZE - Vector2i.ONE * MARGIN
	var wet := Rect2i()
	# 每个相邻块只取一次。边缘保留完整两圈采样，桥台仍按实时的左右格判断。
	var window := Rect2i(-MARGIN, -MARGIN, WIDTH, WIDTH)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var chunk := world.chunk_stream.ensure_chunk(coord.x + dx, coord.y + dy)
			var outside := chunk.is_empty()
			var cells := PackedByteArray() if outside else Features.channels(chunk)
			if not outside and cells.is_empty():
				continue
			var origin := Vector2i(dx, dy) * SIZE
			var region := window.intersection(Rect2i(origin, Vector2i.ONE * SIZE))
			for y in range(region.position.y, region.end.y):
				var row := (y - origin.y) * SIZE - origin.x
				for x in range(region.position.x, region.end.x):
					var value := (Features.SEA | Features.OPEN_WATER) if outside else cells[row + x]
					if value == 0:
						continue
					var local := Vector2i(x, y)
					if value & Features.SPAN:
						var t := coord * SIZE + local
						if world.get_outdoor_tile_type(t.x-1,t.y) != "bridge" or world.get_outdoor_tile_type(t.x+1,t.y) != "bridge":
							continue
					var pixel := local + Vector2i.ONE * MARGIN
					data.samples[pixel.y * WIDTH + pixel.x] = value & (Features.RIVER | Features.SEA)
					data.mask.set_pixel(pixel.x, pixel.y, Color(1, 1 if value & Features.SEA else 0, 1 if value & Features.OPEN_WATER else 0))
					var cell := Rect2i(local, Vector2i.ONE)
					wet = wet.merge(cell) if wet.has_area() else cell
	if wet.has_area():
		data.area = wet.grow(1).intersection(Rect2i(0,0,SIZE,SIZE))
	sections[coord] = data
	return data

# 与 river_bank.gdshader 的四次双线性取样等价，按格心展开三次 B 样条。
static func _weights(f: float) -> Vector4:
	var s := 1.0-f
	return Vector4(s*s*s,4.0-6.0*f*f+3.0*f*f*f,4.0-6.0*s*s+3.0*s*s*s,f*f*f)/6.0

func pool_center() -> Vector2:
	return world.tile_to_world_center(world.generator.home+Vector2i(-8,4))

func pool_depth(offset:Vector2,channel_depth:float) -> float:
	if absf(offset.x)>125.0 or absf(offset.y)>90.0:
		return channel_depth
	var basin:=(1.0-(offset/Vector2(103.5,76.0)).length())*81.0
	return lerpf(channel_depth,basin,smoothstep(-82.0,-56.0,offset.y))

func depth(pos: Vector2) -> float:
	var coord := Vector2i((pos / (SIZE*TILE)).floor())
	var data := section(coord)
	var tile := world.world_to_tile(pos)
	if not data.area.has_point(tile-coord*SIZE):
		return DRY
	# 桥面、栈桥、地板和耕地覆盖水层；瀑布、石壁另用实体碰撞。
	if world.get_outdoor_tile_type(tile.x,tile.y) not in SURFACE_TILES:
		return DRY
	var grid := pos / TILE - Vector2(data.first_tile) - Vector2.ONE * 0.5
	var base := Vector2i(grid.floor())
	var frac := grid - Vector2(base)
	var wx := _weights(frac.x)
	var wy := _weights(frac.y)
	var water := 0.0
	var sea := 0.0
	# 同一蒙版的紧凑碰撞副本。保留所有 16 个 B 样条样点，避开逐像素 Image 调用。
	var index := (base.y - 1) * WIDTH + base.x - 1
	for j in 4:
		for i in 4:
			var value := data.samples[index + i]
			if value != 0:
				var weight := wx[i] * wy[j]
				water += weight
				if value == 2:
					sea += weight
		index += WIDTH
	# 浅水与泥岸交界为零。保留静态弯曲，忽略像素颗粒和动态浪花。
	var bend := sin(pos.dot(Vector2(.053,.096))) + .5*sin(pos.dot(Vector2(-.15,.063)))
	var salt := smoothstep(.08,.88,sea/maxf(.01,water))
	return pool_depth(pos-pool_center(),(water-.48)*52.0) + bend + salt*1.8 - 1.625

func contact(pos: Vector2, radius: float) -> float:
	if world.in_interior or world.on_expedition:
		return DRY
	# 河岸只看脚底，沿用完整身体半径会在岸上提前停下。
	return depth(pos) + minf(2.5,radius)
