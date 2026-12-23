extends RefCounted
## 只处理可丢弃的基础数据。主线程不等任务完成，已激活或已修改的区块永远优先。
## 三类键互不重叠，分别为室外坐标、矿洞(编号,层,周期,版本)和山道层数。
const Features := preload("res://scripts/chunk_features.gd")
const Layout := preload("res://scripts/cave_generator.gd")
const Ridge := preload("res://scripts/ridge_layout.gd")
var _thread := Thread.new()
var _wake := Semaphore.new()
var _mutex := Mutex.new()
var _generator: WorldGenerator
var _wanted := {}
var _done := {}
var _ending := false
var _running := false
var _serial: Array[Vector2i] = []
var _resume_key = null
var last_transition := ""

func record_transition(place: String, source: String, start_us: int) -> void:
	last_transition = "%s%s %.1fms" % [place, source, (Time.get_ticks_usec() - start_us) / 1000.0]

func start(generator: WorldGenerator, resume_key = null) -> void:
	stop()
	_generator = generator
	last_transition = ""
	_ending = false
	if OS.has_feature("web") and not OS.has_feature("threads"):
		return
	_wake = Semaphore.new()
	_running = _thread.start(_run, Thread.PRIORITY_LOW) == OK
	if _running and typeof(resume_key) != TYPE_NIL:
		# 主线程恢复室外落点期间，先算存档所在层。门口预取清单不能取消它。
		_resume_key = resume_key
		request(typeof(resume_key), [resume_key])

func stop() -> void:
	if _running:
		_mutex.lock()
		_ending = true
		_mutex.unlock()
		_wake.post()
		_thread.wait_to_finish()
	_running = false
	_serial.clear()
	_wanted.clear()
	_done.clear()
	_generator = null
	_resume_key = null

# 替换一个区域的意向清单，转身或换层时取消过期请求。队列只缓存当前邻域。
func request(kind: int, keys: Array) -> void:
	if _generator == null or (not _running and kind != TYPE_VECTOR2I):
		return
	_mutex.lock()
	for key in _wanted.keys():
		if typeof(key) == kind and (kind != typeof(_resume_key) or key != _resume_key):
			_wanted.erase(key)
			if not keys.has(key):
				_done.erase(key)
	for key in keys:
		_wanted[key] = true
	_mutex.unlock()
	if _running:
		_wake.post()
	else:
		_serial.assign(keys)

# 无线程的 Web 导出或线程创建失败时只预取区块，不在走路时同步生成整座矿洞。
func advance_serial() -> void:
	while not _serial.is_empty():
		var key: Vector2i = _serial.pop_front()
		if _wanted.has(key) and not _done.has(key):
			_done[key] = _build(key)
			return

# 边缘的河岸蒙版会读相邻区块；缺数据时先做别的工作，绝不在主线程等锁外计算。
func preparing_border(coord: Vector2i) -> bool:
	_mutex.lock()
	for y in range(coord.y - 1, coord.y + 2):
		for x in range(coord.x - 1, coord.x + 2):
			var key := Vector2i(x, y)
			if _wanted.has(key) and not _done.has(key):
				_mutex.unlock()
				return true
	_mutex.unlock()
	return false

func take(key):
	_mutex.lock()
	var result = _done.get(key)
	if typeof(key) == typeof(_resume_key) and key == _resume_key:
		_resume_key = null
	_done.erase(key)
	_wanted.erase(key)
	_mutex.unlock()
	return result

func _run() -> void:
	while true:
		_wake.wait()
		while true:
			_mutex.lock()
			if _ending:
				_mutex.unlock()
				return
			var job = null
			for key in _wanted:
				if not _done.has(key):
					job = key
					break
			_mutex.unlock()
			if typeof(job) == TYPE_NIL:
				break
			var result = _build(job)
			_mutex.lock()
			if _wanted.has(job) and not _ending:
				_done[job] = result
			_mutex.unlock()

func _build(key):
	if key is Vector2i:
		var data := _generator.generate_chunk(key.x, key.y)
		Features.prepare(data, _generator.seed_value)
		return data
	if key is Vector4i:
		return cave_room(_generator.seed_value, key)
	if key is int:
		return ridge_route(_generator.seed_value, key)
	return null

func ridge_route(seed_value: int, level: int) -> Ridge:
	var route := Ridge.new()
	route.generate(seed_value, level)
	return route

func cave_room(seed_value: int, key: Vector4i) -> Dictionary:
	var layout := Layout.new()
	layout.generate(seed_value, key.x, key.y, key.z, key.w)
	var paths := AStarGrid2D.new()
	paths.region = Rect2i(0, 0, layout.width, layout.width)
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	paths.update()
	paths.fill_solid_region(paths.region, true)
	for p in layout.tiles:
		if layout.tiles[p] == "floor" and not layout.props.has(p):
			paths.set_point_solid(p, false)
	return {"layout": layout, "paths": paths}
