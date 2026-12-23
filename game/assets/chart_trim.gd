extends "res://assets/pixel_brush.gd"
## 菜单、航海图、常驻栏和望云台共用的木刻件。
const EDGE:=Color("#321f32")
const GOLD:=Color("#dfa35b")
const LIT:=Color("#fff0ac")
const SADDLE:=Color("#814336")
const TEAL:=Color("#305366")
const PALE:=Color("#ead5a3")
static var _cache:={}

static func plate(cols:int,rows:int,kind:="panel") -> Texture2D:
	var key:=kind+"%d/%d"%[cols,rows]
	if not _cache.has(key):
		var p=new(cols,rows)
		p._inlay(kind)
		_cache[key]=p.texture(2)
	return _cache[key]

static func panel_style(kind:="panel",margin:=12) -> StyleBoxTexture:
	var sb:=StyleBoxTexture.new()
	sb.texture=plate(36,32,kind)
	for side in 4:
		sb.set_texture_margin(side,16)
		sb.set_content_margin(side,margin)
	sb.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return sb

static func icon_for(id:String) -> Texture2D:
	if not _cache.has(id):
		var p=new(14,14)
		p._emblem(id)
		_cache[id]=p.texture(2)
	return _cache[id]

static func compass(diameter:=70) -> Texture2D:
	var key:="compass"+str(diameter)
	if not _cache.has(key):
		var p=new(diameter,diameter)
		p._rose(diameter/2)
		_cache[key]=p.texture()
	return _cache[key]

static func button(b:Button,bright:=false) -> void:
	var styles:Dictionary={"normal":"jade" if bright else "button","hover":"lit","pressed":"jade","disabled":"dim","focus":"lit"}
	for state in styles:
		b.add_theme_stylebox_override(state,panel_style(styles[state],8))
	b.add_theme_color_override("font_color",LIT if bright else Color("#ffebcc"))
	b.add_theme_color_override("font_hover_color",Color("#fff7da"))
	b.add_theme_color_override("font_focus_color",Color("#fff9df"))
	b.add_theme_color_override("font_disabled_color",Color("#ad9290"))
	b.add_theme_constant_override("outline_size",3)
	b.add_theme_color_override("font_outline_color",EDGE)
	b.add_theme_constant_override("icon_max_width",26)

func _inlay(kind:String) -> void:
	var panel_col:=Color("#342337f4")
	var rim:=GOLD
	var stripe:=Color("#794347")
	match kind:
		"panel":
			panel_col=Color("#26263df3")
			stripe=Color("#66404c")
		"paper":
			panel_col=Color("#f5dfaf")
			stripe=Color("#c78952")
			rim=Color("#ffdda2")
		"lit":
			panel_col=Color("#804842")
			stripe=Color("#bf6949")
			rim=LIT
		"button":
			panel_col=Color("#512e40")
			stripe=Color("#8d4f46")
		"jade":
			panel_col=Color("#20525a")
			stripe=Color("#448979")
		"dim":
			panel_col=Color("#332435")
			stripe=Color("#523143")
			rim=Color("#987261")
	# 角部逐层收口。横纵边的木纹在平铺接缝处对齐。
	box(4,0,w-8,h,EDGE)
	box(0,4,w,h-8,EDGE)
	box(1,2,w-2,h-4,EDGE)
	box(2,1,w-4,h-2,EDGE)
	box(2,2,w-4,h-4,stripe)
	box(3,1,w-6,1,rim)
	box(1,4,1,h-9,rim)
	box(w-2,4,1,h-9,rim.darkened(.26))
	box(3,h-3,w-6,1,rim.darkened(.22))
	box(3,3,w-6,h-7,EDGE)
	box(4,4,w-8,h-9,panel_col)
	for x in range(7,w-8,6):
		box(x,2,3,1,rim.darkened(.22))
		dot(x+2,h-4,stripe.darkened(.19))
	for a in [-1,1]:
		for b in [-1,1]:
			var x:=4 if a<0 else w-5
			var y:=4 if b<0 else h-6
			box(x-2,y-2,5,5,EDGE)
			box(x-1,y-2,3,5,rim)
			box(x-2,y-1,5,3,rim)
			box(x-1,y-1,3,3,SADDLE)
			dot(x,y,LIT)
			line(x-a*2,y+b,x-a*4,y+b,rim)
			dot(x-a*5,y+b,rim)
			dot(x+a,y-b*3,rim)
	if kind in ["lit","button","jade"]:
		box(6,4,w-12,1,panel_col.lightened(.15))
		box(6,h-6,w-12,1,panel_col.darkened(.18))

func _emblem(id:String) -> void:
	match id:
		"heart":
			poly([1,4,3,2,5,2,7,4,9,2,11,2,13,4,13,7,7,14,1,7],EDGE)
			poly([2,4,3,3,5,3,7,5,9,3,11,3,12,5,12,7,7,13,2,7],Color("#b42e53"))
			poly([2,4,3,3,5,3,7,5,9,3,11,3,12,5,11,7,7,11,2,7],Color("#ff5d5d"))
			box(3,4,3,1,LIT)
			box(3,5,1,2,LIT)
			dot(10,4,Color("#ffc490"))
		"wheat":
			line(1,12,11,2,EDGE,2)
			line(2,12,11,3,GOLD)
			for i in 4:
				var t:=i*2
				for s in [-1,1]:
					var x:int=5+t+s*2
					var y:int=9-t+s
					oval(x,y,2,2,EDGE)
					oval(x,y,1,1,Color("#ffa73e"))
					dot(x,y-1,LIT)
			line(1,11,2,6,Color("#a9c95b"),2)
		"coin":
			oval(7,7,6,6,EDGE)
			oval(7,7,5,5,Color("#c06f39"))
			oval(7,6,5,4,GOLD)
			ring(7,6,4,4,LIT)
			box(6,4,2,5,SADDLE)
			box(7,4,1,4,LIT)
		"book":
			panel(1,2,12,11,EDGE,PALE)
			box(6,3,2,9,SADDLE)
			for x in [2,8]:
				for y in [4,6,8]:
					box(x,y,3,1,GOLD.darkened(.25))
		"ship":
			line(6,0,6,11,EDGE,2)
			poly([5,1,5,8,0,8],LIT)
			poly([8,1,8,8,13,8],PALE)
			poly([0,9,13,9,10,13,3,13],GOLD)
			box(2,11,10,1,SADDLE)
			box(0,13,13,1,Color("#81c2bc"))
		"sun":
			for i in 8:
				var d:=Vector2.RIGHT.rotated(i*TAU/8)
				var a:=Vector2i((d*4).round())
				var b:=Vector2i((d*6).round())
				line(7+a.x,7+a.y,7+b.x,7+b.y,LIT)
			oval(7,7,3,3,GOLD)
			oval(6,6,2,2,LIT)
		_:
			ring(7,7,5,5,GOLD)
			sparkle(7,7,LIT,3)

func _rose(r:int) -> void:
	var ink:=Color("#71433a")
	for k in [4,6]:
		ring(r,r,r-k,r-k,ink)
	for j in 32:
		var a:=j*TAU/32
		var u:=Vector2i((Vector2.RIGHT.rotated(a)*(r-5)).round())
		var v:=Vector2i((Vector2.RIGHT.rotated(a)*(r-7-(3 if j%4==0 else 0))).round())
		line(r+v.x,r+v.y,r+u.x,r+u.y,ink)
	for i in 8:
		var d:=Vector2.RIGHT.rotated(i*TAU/8)
		var t:=Vector2i((d*(r-1 if i%2==0 else roundi(r*.57))).round())
		for side in [-1,1]:
			var v:=Vector2i((d.orthogonal()*side*r*.18).round())
			var c:Color=Color("#a24034") if i==6 else TEAL
			poly([r,r,r+t.x,r+t.y,r+v.x,r+v.y],c if side>0 else GOLD)
			line(r+t.x,r+t.y,r+v.x,r+v.y,ink)
	oval(r,r,4,4,ink)
	oval(r,r,2,2,LIT)
