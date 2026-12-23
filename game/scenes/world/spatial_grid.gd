extends RefCounted
## 只做粗筛，命中方向、距离、可见性等仍由调用方判断。单元边界按世界坐标向下取整。
const SPAN := 192.0
var _buckets := {}
var _locations := {}

func clear() -> void:
	_buckets.clear()
	_locations.clear()

func put(item, at: Vector2) -> void:
	var cell := Vector2i((at / SPAN).floor())
	if _locations.has(item):
		if _locations[item] == cell:
			return
		erase(item)
	_locations[item] = cell
	if not _buckets.has(cell):
		_buckets[cell] = []
	_buckets[cell].append(item)

func erase(item) -> void:
	if not _locations.has(item):
		return
	var cell: Vector2i = _locations[item]
	var bucket: Array = _buckets[cell]
	bucket.erase(item)
	if bucket.is_empty():
		_buckets.erase(cell)
	_locations.erase(item)

func nearby(at: Vector2, radius: float) -> Array:
	var offset := Vector2.ONE * radius
	return within(Rect2(at - offset, offset * 2.0))

func within(area: Rect2) -> Array:
	var result := []
	if _buckets.is_empty():
		return result
	var lo := Vector2i((area.position / SPAN).floor())
	var hi := Vector2i((area.end / SPAN).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var cell := Vector2i(x, y)
			if _buckets.has(cell):
				result.append_array(_buckets[cell])
	return result
