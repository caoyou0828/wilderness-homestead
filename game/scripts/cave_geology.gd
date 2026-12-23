extends RefCounted
## 以入口、两条侧廊和几组支洞为骨架。矿坑用直角巷道，水洞、裂谷以桥跨越。
## 坐标先在入口向上的局部网格计算，最后旋转到该层的实际朝向。
const WATER_THEMES := [3, 7, 10, 12]
const CHASM_THEMES := [5, 9, 11, 13]
const BUILT_THEMES := [6, 8, 9]
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _size: int
var _last: int
var _theme: int
var _turn: int
var _cells := {}
var _paths := {}
var _spans := {}
var _sluice := []
var _chambers: Array[Vector2i] = []

func build(room, key: int, mine: int, depth: int) -> void:
	_rng.seed = key
	_noise.seed = _rng.randi()
	_noise.frequency = 0.135
	_turn = _rng.randi_range(0, 3)
	_size = room.width
	_last = _size - 1
	_theme = room.theme
	var mid := _size / 2
	var offset := _rng.randi_range(-_size / 9, _size / 9)
	var entry := Vector2i(mid + offset, _last - 5)
	var exit := Vector2i(mid - offset, 5)
	if depth == 10:
		exit = Vector2i(mid, mid)
	elif _theme in [1, 4, 5, 11, 13]:
		exit.x = roundi(_size * (0.26 if _rng.randf() < 0.5 else 0.74))
	_make_galleries(entry, exit)
	_shape_terrain(mine, depth, "sluice" in room.quests)
	# 主路最后一次铺设。支洞偶尔被岩柱隔开，主路和桥梁始终连通。
	for cell: Vector2i in _paths:
		if _cells.get(cell) in ["rift", "lake"]:
			_spans[cell] = _paths[cell]
		_cells[cell] = "floor"
	_clear_landing(entry, 4)
	_clear_landing(exit, 5 if depth == 10 else 3)
	_departure(room,exit)
	room.entry = _orient(entry)
	room.gate = _orient(exit)
	for cell: Vector2i in _cells:
		var tile := _orient(cell)
		room.tiles[tile] = _cells[cell]
		if _spans.has(cell):
			room.bridges[tile] = bool(_spans[cell]) != (_turn % 2 == 1)
		if _cells[cell] == "floor" and not _spans.has(cell) and not room.apron.has(tile):
			var patch := _habitat(cell, mine)
			if not patch.is_empty():
				room.habitats[tile] = patch
	for cell: Vector2i in _sluice:
		if _cells.get(cell) == "lake":
			room.flooded[_orient(cell)] = _turn % 2 == 1
	for center in _chambers:
		room.centers.append(_orient(center))

# 设施和落脚地一同生成。渡口后方开水湾，矿车巷向洞内延伸，星门架在整块石台上。
func _departure(room, exit: Vector2i) -> void:
	room.exit_dir = _orient(exit + Vector2i.UP) - _orient(exit)
	match room.passage:
		"ferry":
			for y in range(-3,2):
				for x in range(-5,6):
					var cell := exit + Vector2i(x,y)
					if not _inside(cell) or (y >= 0 and absi(x) > 3):
						continue
					if y < -1 or (y == -1 and absi(x) >= 2) or (y == 0 and absi(x) in [2,3]):
						if not _paths.has(cell) or y < -1:
							_cells[cell] = "lake"
							_spans.erase(cell)
						continue
					if absi(x) <= 1:
						_cells[cell] = "floor"
						_spans[cell] = false
						room.apron[_orient(cell)] = true
		"cart":
			for y in range(-3,7):
				for x in range(-1,2):
					var cell := exit + Vector2i(x,y)
					if not _inside(cell) or _cells.get(cell) in ["lake","rift"]:
						continue
					_cells[cell] = "floor"
					room.apron[_orient(cell)] = true
		"portal":
			_clear_landing(exit, 4)
			for y in range(-3,4):
				for x in range(-3,4):
					var cell := exit + Vector2i(x,y)
					if Vector2i(x,y).length_squared() <= 10 and _inside(cell):
						room.apron[_orient(cell)] = true

func _orient(p: Vector2i) -> Vector2i:
	match _turn:
		1: return Vector2i(_last - p.y, p.x)
		2: return Vector2i(_last - p.x, _last - p.y)
		3: return Vector2i(p.y, _last - p.x)
	return p

func _inside(p: Vector2i) -> bool:
	return p.x >= 2 and p.y >= 2 and p.x < _size - 2 and p.y < _size - 2

func _oval(at: Vector2i, rx: int, ry: int, kind: String, square := false) -> void:
	for y in range(at.y - ry - 2, at.y + ry + 3):
		for x in range(at.x - rx - 2, at.x + rx + 3):
			var cell := Vector2i(x, y)
			if not _inside(cell):
				continue
			var axis := Vector2(float(x - at.x) / rx, float(y - at.y) / ry).abs()
			var dist := maxf(axis.x, axis.y) if square else axis.length()
			var rim := _noise.get_noise_2d(x, y) * (0.08 if square else 0.28)
			if dist <= 1.0 + rim:
				_cells[cell] = kind

func _clear_landing(at: Vector2i, radius: int) -> void:
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var p := at + Vector2i(x, y)
			if _inside(p) and Vector2i(x, y).length() <= radius + 0.5:
				_cells[p] = "floor"
				_spans.erase(p)

func _corridor(a: Vector2i, b: Vector2i, radius: int) -> void:
	var diff := Vector2(b - a)
	if diff.is_zero_approx():
		return
	var across := absf(diff.x) > absf(diff.y)
	var bend := _rng.randf_range(-3.2, 3.2) if _theme not in BUILT_THEMES else 0.0
	var steps := ceili(diff.length() * 2.0)
	var normal := diff.orthogonal().normalized()
	for i in range(steps + 1):
		var u := float(i) / steps
		var at := Vector2i((Vector2(a) + diff * u + normal * sin(PI * u) * bend).round())
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				var p := at + Vector2i(x, y)
				if _inside(p):
					_paths[p] = across

func _link(a: Vector2i, b: Vector2i, radius := 1) -> void:
	if _theme in BUILT_THEMES:
		var elbow := Vector2i(a.x, b.y) if _rng.randf() < 0.5 else Vector2i(b.x, a.y)
		_corridor(a, elbow, radius)
		_corridor(elbow, b, radius)
	else:
		_corridor(a, b, radius)

func _make_galleries(entry: Vector2i, exit: Vector2i) -> void:
	var mid := _size / 2
	var rows := 4 if _size >= 52 else 3
	var space := roundi(_size * 0.14)
	var floorplan := _theme in BUILT_THEMES
	var left: Array[Vector2i] = []
	var right: Array[Vector2i] = []
	var line := _rng.randi_range(0, rows - 1)
	for i in rows:
		var t := float(i) / (rows - 1)
		var y := roundi(lerpf(_last - 8, 8, t))
		for side in [-1, 1]:
			var spread := roundi(_size * _rng.randf_range(0.205, 0.287))
			if _theme in [2, 7, 9]:
				spread = roundi(_size * (0.18 + sin(PI * t) * 0.12))
			var p := Vector2i(mid + side * spread, y + _rng.randi_range(-2, 2))
			var chain := left if side == -1 else right
			_link(entry if chain.is_empty() else chain.back(), p)
			chain.append(p)
			_chambers.append(p)
			var rx := space + _rng.randi_range(0, 2)
			var ry := space + _rng.randi_range(-1, 2)
			if _theme == 1:
				ry += 2
			_oval(p, rx, ry, "floor", floorplan)
			# 侧廊之外的盲洞，留出绕路觅食与避战的空间。
			if i == line or _theme in [4, 10, 11]:
				var nook := Vector2i(5 if side == -1 else _last - 5, clampi(p.y + (6 if i % 2 else -6), 5, _last - 5))
				_oval(nook, 4, 4, "floor")
				_link(p, nook)
				_chambers.append(nook)
		if i == line or (_theme in [4, 6, 8] and i % 2 == 0):
			_link(left[i], right[i])
	for chain in [left, right]:
		_link(chain.back(), exit)
	if _theme == 9:
		_link(left[rows / 2], exit)
		_link(right[rows / 2], exit)
		_oval(exit, space, space, "floor", true)
	if _theme in [0, 1, 3, 6, 8, 10]:
		var heart := Vector2i(mid, mid)
		_oval(heart, space + 2, space + 1, "floor", floorplan)
		_link(entry, heart)
		_link(heart, exit)
	if _theme in [2, 7, 9]:
		_link(left.back(), right.back())
	_oval(entry, space, 5, "floor")
	_oval(exit, space, 5, "floor")

func _shape_terrain(mine: int, depth: int, drain: bool) -> void:
	var mid := _size / 2
	var water := _theme in WATER_THEMES or drain
	var fault := _theme in CHASM_THEMES
	var pool := Vector2i(mid, mid)
	if _theme == 3:
		_oval(pool, _size / 5, _size / 5, "lake")
	elif _theme == 7:
		_oval(pool, _size / 5, _size / 5, "lake")
		_oval(pool, 4, 4, "floor")
		_link(_chambers[0], pool)
	elif _theme in [4, 10, 11]:
		for i in _chambers.size():
			var at := _chambers[i] + Vector2i(_rng.randi_range(-3, 3), _rng.randi_range(-3, 3))
			if _theme == 11 or (_theme == 4 and i % 2 == 0):
				_column(at, _rng.randi_range(1, 3))
			else:
				_oval(at, 3, 2, "lake")
	elif _theme == 0:
		for offset in [Vector2i(4, -3), Vector2i(-4, 3)]:
			_column(pool + offset, 2)
	elif _theme == 8:
		for x in [-5, 5]:
			for y in [-5, 5]:
				_column(pool + Vector2i(x, y), 2)
	if water or fault:
		var kind := "lake" if water else "rift"
		var amplitude := _rng.randf_range(1.8, 4.2)
		var phase := _rng.randf_range(-PI, PI)
		var bands := 2 if _theme in [12, 13] else 1
		for band in bands:
			var height := mid if bands == 1 else roundi(_size * (0.34 if band == 0 else 0.66))
			for x in range(2, _size - 2):
				var y := height + roundi(sin(x * 0.21 + phase + band) * amplitude)
				var radius := 2 if _theme in [5, 12, 13] else 1
				for dy in range(-radius, radius + 1):
					_cells[Vector2i(x, y + dy)] = kind
	# 其余洞室在侧边形成小水潭或落石坑，深层赤烬的裂隙更多。
	if not water and _theme != 9:
		var at := _chambers[_rng.randi_range(0, _chambers.size() - 1)]
		_oval(at + Vector2i(3, 2), 3, 3, "rift" if mine == 2 and depth > 3 else "lake")
	if drain:
		# 两端用横廊接到外环。开闸时仅把中间的水格改成栈道。
		var near_end := Vector2i(mid, mid + 5)
		var far_end := Vector2i(mid, mid - 5)
		_link(_chambers.front(), near_end)
		_link(far_end, _chambers.back())
		for x in range(mid - 1, mid + 2):
			for y in range(mid - 4, mid + 5):
				var cell := Vector2i(x, y)
				_cells[cell] = "lake"
				_paths.erase(cell)
				_sluice.append(cell)

func _column(at: Vector2i, radius: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var delta := Vector2i(dx, dy)
			if delta.length() <= radius + 0.3:
				_cells.erase(at + delta)

func _habitat(cell: Vector2i, mine: int) -> String:
	var wet := _noise.get_noise_2d(cell.x * 0.64 + 771, cell.y * 0.64)
	if wet > (0.04 if _theme == 10 else 0.23):
		return "moss"
	if wet < (-0.12 if mine == 2 or _theme == 11 else -0.37):
		return "basalt" if mine == 2 or _theme in [5, 11, 13] else "quartz"
	if _theme in [7, 8] and wet < -0.08:
		return "quartz"
	return ""
