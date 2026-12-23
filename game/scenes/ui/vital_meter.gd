extends ProgressBar
## 黄铜压边，十段彩釉。文字和数值由 HUD 维护，低饱食脉冲只更新填充色。
var tint:=Color("#ed5360"):
	set(value):
		if tint!=value:
			tint=value
			queue_redraw()

func _ready() -> void:
	show_percentage=false
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("background",StyleBoxEmpty.new())
	add_theme_stylebox_override("fill",StyleBoxEmpty.new())
	value_changed.connect(func(_amount:float):queue_redraw())

func _draw() -> void:
	var width:=floorf(size.x)
	var y:=floorf((size.y-16)/2)
	var ink:=Color("#1b1426")
	var gold:=Color("#c28850")
	draw_rect(Rect2(0,y+2,width,12),ink)
	draw_rect(Rect2(2,y,width-4,16),ink)
	draw_rect(Rect2(1,y+3,width-2,9),gold)
	draw_rect(Rect2(3,y+1,width-6,13),gold)
	draw_rect(Rect2(4,y+1,width-8,1),Color("#f0ca84"))
	draw_rect(Rect2(3,y+3,width-6,10),Color("#2f1b32"))
	var filled:=roundf((width-8.0)*ratio)
	if filled>0:
		draw_rect(Rect2(4,y+4,filled,8),tint.darkened(.3))
		draw_rect(Rect2(4,y+4,filled,6),tint)
		draw_rect(Rect2(4,y+4,filled,2),tint.lightened(.44))
		draw_rect(Rect2(4+filled-1,y+5,1,5),tint.lightened(.58))
	for i in range(1,10):
		var x:=roundf(4+(width-8)*i*.1)
		draw_rect(Rect2(x,y+3,1,10),Color("#24152b99"))
	for x in [1,width-3]:
		draw_rect(Rect2(x,y+7,2,2),Color("#ffeea3"))
