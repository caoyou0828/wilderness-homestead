extends RefCounted
## 岸线的采样数据由地表和移动共用，不依赖区块是否已绘制。
const SIZE := WorldGenerator.CHUNK_SIZE
const TILE := WorldGenerator.TILE_SIZE
const MARGIN := 2
const WIDTH := SIZE + MARGIN * 2
const DRY := -32.0
const CHANNEL_TILES := ["water","waterfall","pier","bridge"]
const SURFACE_TILES := ["water","grass","savanna_grass","forest_floor","rock_ground","sand"]

class Section:
	var mask := Image.create(WIDTH, WIDTH, false, Image.FORMAT_RGBA8)
	var area := Rect2i()
	var first_tile: Vector2i

var world: MainWorld
var sections := {}

func _init(owner_world: MainWorld) -> void:
	world = owner_world

func section(coord: Vector2i) -> Section:
	if sections.has(coord):
		return sections[coord]
	var data := Section.new()
	var chunk := world._ensure_chunk(coord.x,coord.y)
	data.first_tile = coord * SIZE - Vector2i.ONE * MARGIN
	var wet := Rect2i()
	for y in WIDTH:
		for x in WIDTH:
			var t := data.first_tile + Vector2i(x,y)
			var local := Vector2i(x-MARGIN,y-MARGIN)
			var tile: String
			if not chunk.is_empty() and local.x>=0 and local.y>=0 and local.x<SIZE and local.y<SIZE:
				tile = chunk.tiles[local.y*SIZE+local.x]
			else:
				tile = world.get_outdoor_tile_type(t.x,t.y)
			if tile not in CHANNEL_TILES:
				continue
			if tile == "bridge":
				# 仅桥跨下面有水，两端桥台仍是陆地。
				if world.get_outdoor_tile_type(t.x-1,t.y) != "bridge" or world.get_outdoor_tile_type(t.x+1,t.y) != "bridge":
					continue
			var ocean := world.generator.get_biome_at_tile(t.x,t.y) == "ocean"
			if tile == "pier" and not ocean:
				continue # 栈桥伸到沙滩上的部分不能在入口处产生水线。
			data.mask.set_pixel(x,y,Color(1,1 if ocean else 0,1 if tile=="water" else 0))
			var cell := Rect2i(local,Vector2i.ONE)
			wet = wet.merge(cell) if wet.has_area() else cell
	if wet.has_area():
		data.area = wet.grow(1).intersection(Rect2i(0,0,SIZE,SIZE))
	sections[coord] = data
	return data

# 与 river_bank.gdshader 的四次双线性取样等价，按格心展开三次 B 样条。
static func _weights(f: float) -> Vector4:
	var s := 1.0-f
	return Vector4(s*s*s,4.0-6.0*f*f+3.0*f*f*f,4.0-6.0*s*s+3.0*s*s*s,f*f*f)/6.0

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
	for j in 4:
		for i in 4:
			var cell := data.mask.get_pixel(base.x+i-1,base.y+j-1)
			var weight := wx[i]*wy[j]
			water += cell.r * weight
			sea += cell.g * weight
	# 浅水与泥岸交界为零。保留静态弯曲，忽略像素颗粒和动态浪花。
	var bend := sin(pos.dot(Vector2(.053,.096))) + .5*sin(pos.dot(Vector2(-.15,.063)))
	var salt := smoothstep(.08,.88,sea/maxf(.01,water))
	return (water-.48)*52.0 + bend + salt*1.8 - 1.625

func contact(pos: Vector2, radius: float) -> float:
	if world.in_interior or world.on_expedition:
		return DRY
	# 河岸只看脚底，沿用完整身体半径会在岸上提前停下。
	return depth(pos) + minf(2.5,radius)
