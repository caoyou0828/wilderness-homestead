extends Node2D
## 直接按当天的游戏分钟计算航程。切换场景、读档和加速都不重放送货。
const Island := WorldGenerator.Island
const TILE := WorldGenerator.TILE_SIZE
const ARRIVE := 110.0 # 07:50
const RESTOCK := TimeManager.DELIVERY_MINUTE
const DEPART := 150.0
const END := 200.0
const BERTH := Vector2(Island.DOCK) + Vector2(-3.4, 1.45)
var minute := 0.0
var elapsed := 0.0

static func position_at(t: float) -> Vector2:
	var approach := 1.0 - smoothstep(64.0, ARRIVE, t)
	var leave := smoothstep(DEPART, END, t)
	var offset := Vector2(11.0*(leave-approach), 7.5*(approach+sqrt(leave)))
	return (BERTH + offset) * TILE

func update_voyage(view: Rect2, clock: float) -> void:
	minute = TimeManager.time_of_day * 1440.0
	elapsed = clock
	position = position_at(minute).round()
	visible = minute >= 64.0 and minute < END and view.grow(240).has_point(position)
	if visible:
		queue_redraw()

func _draw() -> void:
	var bob := roundf(1.6*sin(elapsed*2.4))
	var moving := minute < ARRIVE or minute > DEPART
	for i in 13:
		var phase := fmod(i / 13.0 + elapsed*0.45, 1.0)
		var x := -58.0 + i * 9 - (phase*33 if moving else 0.0)
		var y := bob + 3 + sin(i*1.8+elapsed)*4.0 + 5*phase
		draw_rect(Rect2(roundf(x),roundf(y),10,2), Color(0.62,1,1,0.8*(1.0-phase)))
	draw_texture(ArtDB.coast.ship,Vector2(-70,-103+bob))
	for x in [-57,55]:
		draw_texture_rect(ArtDB.get_glow(),Rect2(x-20,-66+bob,40,40),false,Color(0.2,0.95,1,0.6))
	if minute < ARRIVE or minute >= RESTOCK:
		return
	var target := (Vector2(Island.SHOP) + Vector2(1,1.6)) * TILE - position
	var start := Vector2(19,-28+bob)
	var progress := (minute-ARRIVE)/(RESTOCK-ARRIVE)
	for i in 10:
		var t := clampf(progress - i*0.018, 0, 1)
		var at := start.lerp(target,t) - Vector2(0,60*sin(t*PI))
		draw_rect(Rect2(at.round(),Vector2(3,3)), Color(0.8,0.6,1,1-i*0.1))
	var parcel := (start.lerp(target,progress) - Vector2(0,60*sin(progress*PI))).round()
	draw_texture_rect(ArtDB.get_glow(),Rect2(parcel-Vector2.ONE*27,Vector2.ONE*54),false,Color(0.85,0.54,1,0.93))
	draw_texture(ArtDB.coast.cargo,parcel-Vector2(10,10))
