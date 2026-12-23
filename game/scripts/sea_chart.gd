extends RefCounted
## 在海图上规划逐格航程。只有驶入点亮的塔港才结算，试航、撤步均不触碰背包。
const WIDTH := 9
const HEIGHT := 6
const LIGHTS := 3
const CARGO := 4
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]
const ROUTES := [
	{"name":"雾铃浅礁", "rows":[
		"..#...#.T", "..#.B....", ".A..##.#.", ".#.....#.", "...#.$...", "S..#..#.."
	]},
	{"name":"双月湾", "rows":[
		"...$.#..T", ".##..#.##", "..A#...B.", "#..#.##..", ".#...#...", "S..#...#."
	]},
	{"name":"沉星水道", "rows":[
		".B...#..T", ".#.#...#.", "...#.#...", ".##$.##A.", "....#..#.", "S.#...#.."
	]}
]

var index := 0
var origin: int
var finish: int
var perfect_steps: int
var budget: int
var steps: Array[int] = []
var marks := 0
var current: int:
	get: return steps.back() if not steps.is_empty() else origin

func _init(number: int) -> void:
	index = posmod(number, ROUTES.size())
	for pos in WIDTH * HEIGHT:
		match tile(pos):
			"S": origin = pos
			"T": finish = pos
	# 取含漂流箱的最短航线，另留两步余地。求解与实际移动使用相同规则。
	perfect_steps = solution(true).size()
	budget = perfect_steps + 2

func tile(pos: int) -> String:
	if pos < 0 or pos >= WIDTH * HEIGHT:
		return "#"
	return ROUTES[index].rows[pos / WIDTH][pos % WIDTH]

static func cell(pos: int) -> Vector2i:
	return Vector2i(pos % WIDTH, pos / WIDTH)

static func number(p: Vector2i) -> int:
	if p.x < 0 or p.x >= WIDTH or p.y < 0 or p.y >= HEIGHT:
		return -1
	return p.x + p.y * WIDTH

func flag(pos: int) -> int:
	match tile(pos):
		"A": return 1
		"B": return 2
		"$": return CARGO
	return 0

func arrived() -> bool:
	return current == finish and (marks & LIGHTS) == LIGHTS

func perfect() -> bool:
	return arrived() and (marks & CARGO) != 0 and steps.size() == perfect_steps

func navigable(pos: int, target: int, mask: int) -> bool:
	if cell(pos).distance_squared_to(cell(target)) != 1 or tile(target) == "#":
		return false
	return target != finish or (mask & LIGHTS) == LIGHTS

func move(target: int) -> bool:
	if arrived() or steps.size() >= budget or not navigable(current, target, marks):
		return false
	steps.append(target)
	marks |= flag(target)
	return true

func undo() -> void:
	if not steps.is_empty():
		steps.pop_back()
		marks = 0
		for pos in steps:
			marks |= flag(pos)

func reset() -> void:
	steps.clear()
	marks = 0

# 搜索状态包含两盏灯与漂流箱，允许沿已走过的水道折返。
func solution(with_cargo := false) -> Array[int]:
	var start := Vector2i(current, marks)
	var queue: Array[Vector2i] = [start]
	var parent := {start:start}
	var route: Array[int] = []
	var head := 0
	while head < queue.size():
		var state := queue[head]
		head += 1
		if state.x == finish:
			if not with_cargo or (state.y & CARGO) != 0:
				while state != start:
					route.push_front(state.x)
					state = parent[state]
				return route
			continue
		for heading in DIRECTIONS:
			var target := number(cell(state.x) + heading)
			if not navigable(state.x, target, state.y):
				continue
			var next := Vector2i(target, state.y | flag(target))
			if not parent.has(next):
				parent[next] = state
				queue.append(next)
	return route
