extends RefCounted
## 山形、逐行山壁数据和树位只由种子和山段决定。交付给场景后，寻路和纹理由主线程独占。
const LENGTHS := [88,104,40]
const TOP := Vector2i(22,7)
var level: int
var bottom: Vector2i
var profile := PackedVector4Array()
var ground := {}
var candidates: Array[Vector2i] = []
var paths := AStarGrid2D.new()
var _upper: Array[Vector2i] = []
var _blocked: Array[Vector2i] = []
var _pixels := PackedFloat32Array()
var _texture: ImageTexture

func generate(seed_value: int, segment: int) -> void:
	level = segment
	bottom = Vector2i(22, LENGTHS[level - 1])
	_profile()
	paths.region = Rect2i(0, 0, 46, bottom.y + 5)
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	paths.update()
	paths.fill_solid_region(paths.region, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(seed_value, level))
	for y in range(5, bottom.y + 3):
		var line := section(y)
		var middle := center(y)
		for x in range(3, 42):
			var p := Vector2i(x, y)
			if not on_slope(Vector2(p * 32) + Vector2(16, 16), 10):
				continue
			var d := absf(x - middle)
			ground[p] = d < 2.2
			paths.set_point_solid(p, false)
			if y <= TOP.y:
				_upper.append(p)
			# 每个落脚格都消耗原来的随机数，树木是否被砍和相邻排斥留到入场时判断。
			var seedling := rng.randf() < 0.31
			if level < 3 and y > 13 and y < bottom.y and d > 3.2 + absf(line.w) * .45 and seedling:
				candidates.append(p)

func apply_obstacles(props: Dictionary, open: bool) -> void:
	for p in _blocked:
		paths.set_point_solid(p, false)
	_blocked.clear()
	if not open:
		_blocked.append_array(_upper)
	for p in props:
		if ground.has(p):
			_blocked.append(p)
	for p in _blocked:
		paths.set_point_solid(p, true)

func center(y: float) -> float:
	return center_at(y,level)

static func center_at(y: float,n: int) -> float:
	var t:=clampf((y-12)/(LENGTHS[n-1]-16.0),0,1)
	var phase: float=t*TAU*[3.5,4.0,1.5][n-1]+0.26*sin(t*TAU*2)
	var amp: float=[8.6,-9.3,5.5][n-1]
	return 22.0+amp*sin(phase)*(0.92+0.13*sin(t*TAU*1.5))

# 每两像素取一次山道横断面。绘制、落脚点、动物避崖都由这条曲线决定。
func section(y: float) -> Vector4:
	var x:=center(y)
	var slope:=(center(y+0.25)-center(y-0.25))*2.0
	var width:=6.5+0.52*sin(y*.47)+0.37*sin(y*.82)+0.55*absf(slope)
	width=lerpf(8.0 if level==3 else 6.5,width,smoothstep(11,16,y))
	width*=sqrt(maxf(0.0,1.0-pow(clampf((8.0-y)/3.8,0,1),2)))
	width*=sqrt(maxf(0.0,1.0-pow(clampf((y-bottom.y)/2.85,0,1),2)))
	var bias:=0.56*sin(y*.33)
	return Vector4((x-width+bias+.5)*32,(x+width+bias+.5)*32,(x+.5)*32,slope)

func on_slope(pos: Vector2,margin: float) -> bool:
	if pos.y<160+margin or pos.y>(bottom.y+3)*32-margin:
		return false
	for dy in [-margin,0.0,margin]:
		var row:=profile[clampi(roundi((pos.y+dy)*.5),0,profile.size()-1)]
		if pos.x<row.x+margin or pos.x>row.y-margin:
			return false
	return true

func _profile() -> void:
	var rows := (bottom.y + 28) * 16
	profile.resize(rows)
	_pixels.resize(rows * 8)
	# 仍取原来的 range(max(80,i-310),i,4)。把斜率项拆成行常数和样本项，
	# 按 k%4 维护四组滑动最值，避免在每条扫描线上重复遍历整段山壁。
	var lows := [[], [], [], []]
	var highs := [[], [], [], []]
	for i in rows:
		var line := section(i / 16.0 - .5)
		profile[i] = line
		var left := line.x
		var right := line.y
		if i > 80:
			var k := i - 1
			var lo: Array = lows[k % 4]
			var hi: Array = highs[k % 4]
			while not lo.is_empty() and profile[lo.back()].x + int(lo.back()) * .68 >= profile[k].x + k * .68:
				lo.pop_back()
			while not hi.is_empty() and profile[hi.back()].y - int(hi.back()) * .68 <= profile[k].y - k * .68:
				hi.pop_back()
			lo.append(k)
			hi.append(k)
			var first := maxi(80, i - 310)
			lo = lows[first % 4]
			hi = highs[first % 4]
			while lo[0] < first:
				lo.pop_front()
			while hi[0] < first:
				hi.pop_front()
			var a: int = lo[0]
			var b: int = hi[0]
			left = minf(left, profile[a].x - (i - a) * .68)
			right = maxf(right, profile[b].y + (i - b) * .68)
		var offset := i * 8
		_pixels[offset] = line.x
		_pixels[offset + 1] = line.y
		_pixels[offset + 2] = line.z
		_pixels[offset + 3] = line.w
		_pixels[offset + 4] = left
		_pixels[offset + 5] = right
		_pixels[offset + 6] = 0.0
		_pixels[offset + 7] = 1.0

func texture() -> ImageTexture:
	if _texture == null:
		var image := Image.create_from_data(2, profile.size(), false, Image.FORMAT_RGBAF, _pixels.to_byte_array())
		_texture = ImageTexture.create_from_image(image)
		_pixels.clear()
	return _texture
