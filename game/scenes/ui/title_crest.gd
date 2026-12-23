extends Control
const Trim:=preload("res://assets/chart_trim.gd")
const INK:=Color("#38213b")
const IVORY:=Color("#fff5ce")
const GOLD:=Color("#efaf57")

func _ready() -> void:
	custom_minimum_size=Vector2(390,196)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var center:=roundf(size.x*.5)
	var font:=ThemeDB.fallback_font
	draw_texture(Trim.compass(66),Vector2(center-33,-14))
	for side in [-1,1]:
		for i in 3:
			var y:=24+i*6
			var a:=Vector2(center+side*(39-2*i),y)
			var b:=Vector2(center+side*(131-i*25),y-i*2)
			draw_line(a+Vector2.DOWN,b+Vector2.DOWN,INK,4)
			draw_line(a,b,GOLD if i else IVORY,2)
		draw_rect(Rect2(center+side*142-3,21,7,7),INK)
		draw_rect(Rect2(center+side*142-2,22,5,5),GOLD)
	for j in 4:
		var left:=center-167+j*84
		var pos:=Vector2(left,125+int(j in [0,3])*3)
		var ch:="裂雾群岛"[j]
		draw_string_outline(font,pos+Vector2(1,5),ch,HORIZONTAL_ALIGNMENT_CENTER,84,77,13,INK)
		draw_string_outline(font,pos,ch,HORIZONTAL_ALIGNMENT_CENTER,84,77,11,INK)
		draw_string_outline(font,pos+Vector2(0,3),ch,HORIZONTAL_ALIGNMENT_CENTER,84,77,3,Color("#bf6840"))
		draw_string_outline(font,pos,ch,HORIZONTAL_ALIGNMENT_CENTER,84,77,2,GOLD)
		draw_string(font,pos-Vector2(0,1),ch,HORIZONTAL_ALIGNMENT_CENTER,84,77,IVORY)
	draw_texture(Trim.plate(111,23,"jade"),Vector2(center-111,144))
	draw_string_outline(font,Vector2(0,178),"漂 流 录",HORIZONTAL_ALIGNMENT_CENTER,size.x,30,5,INK)
	draw_string(font,Vector2(0,177),"漂 流 录",HORIZONTAL_ALIGNMENT_CENTER,size.x,30,IVORY)
