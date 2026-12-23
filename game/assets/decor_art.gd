extends "res://assets/pixel_brush.gd"
## 先用两像素块勾出家具轮廓，再按主岛的像素密度刻木纹、缝线和花叶。只在载入时绘制。
const INK:=Color("#382139")
const BARK:=Color("#723c36")
const OAK:=Color("#ad623c")
const OAK_HI:=Color("#e39854")
const SUN:=Color("#ffd17c")
const LINEN:=Color("#fff1bf")
const LEAF:=Color("#578244")
const LIME:=Color("#b1cf65")
const PINE:=Color("#28494b")
const TEAL:=Color("#4faca0")
const GLASS:=Color("#95eee1")
const BERRY:=Color("#cc4558")
const ROSE:=Color("#ff9271")
const SLATE:=Color("#766681")
const STONE:=Color("#b59b99")
const SHADE:=Color("#45203960")
const SIZE:={"slate_path":[32,32],"pebble_path":[32,32],"wood_arch":[48,40],"flower_box":[32,20],
	"wind_lantern":[22,36],"straw_guard":[24,32],"farm_sign":[20,24],"stone_bench":[32,17],
	"picnic_table":[48,32],"tea_table":[32,21],"wood_chair":[16,22],"bookshelf":[32,35],
	"woven_rug":[48,32],"aquarium":[48,32],"display_plinth":[18,24],"coral_screen":[32,37],
	"home_swatches":[18,18],"tide_plan":[18,18],"deep_relic":[18,18],"golden_model":[22,18]}

static func install(db) -> void:
	for id: String in SIZE:
		var brush = new(SIZE[id][0],SIZE[id][1])
		if id.ends_with("_path"):
			for v in 3:
				brush.road(id,v)
				db._tile_textures[id+"_"+str(v)] = brush.texture()
				if v==0:
					db._item_textures[id]=brush.icon()
					db._prop_textures[id]=db._tile_textures[id+"_0"]
			continue
		brush.paint(id)
		brush.finish(id)
		db._item_textures[id]=brush.icon()
		db._prop_textures[id]=brush.texture()

func beam(x:int,y:int,sx:int,sy:int) -> void:
	panel(x,y,sx,sy,INK,OAK)
	box(x+1,y+1,sx-2,1,OAK_HI)
	box(x+1,y+sy-2,sx-2,1,BARK)
	if sx>=7:
		dot(x+2,y+2,SUN)
		dot(x+sx-3,y+2,SUN)
	if sy>6:
		box(x+1,y+2,1,sy-5,OAK_HI)
		box(x+sx-2,y+2,1,sy-4,BARK)

func flower(x:int,y:int,c:Color) -> void:
	box(x-1,y-2,3,5,INK)
	box(x-2,y-1,5,3,INK)
	box(x,y-1,1,3,c)
	box(x-1,y,3,1,c)
	dot(x,y,SUN)

func road(id:String,v:int) -> void:
	var cobble:=id=="pebble_path"
	img.fill(Color("#836654") if cobble else Color("#665667"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=1679+v
	for i in 90:
		dot(rng.randi_range(0,31),rng.randi_range(0,31),[Color("#906c50"),Color("#63545d"),LEAF][i%3])
	var top:=0
	for j in (4 if cobble else 2):
		var span:=8 if cobble else (16+v-j*v*2)
		var left:=-2 if cobble and j%2 else 0
		while left<32:
			var dx:=rng.randi_range(7,11) if cobble else rng.randi_range(11,22)
			if (32-left-dx)<(6 if cobble else 10):
				dx=32-left
			var c:Color=[Color("#bca991"),Color("#a3949d"),Color("#acb5b3"),Color("#c5b696"),Color("#938997")][rng.randi_range(0,4)]
			if cobble:
				var rx:=dx/2
				var ry:=rng.randi_range(3,4)
				var x:=left+rx
				oval(x,top+4,rx,ry,Color("#5d505d"))
				oval(x,top+3,rx-1,ry-1,SLATE)
				oval(x,top+2,rx-1,ry-2,c)
				box(x-rx+2,top+1,rx,1,c.lightened(.47))
				dot(x+1,top+3,c.darkened(.11))
			else:
				panel(left,top,dx,span,Color("#504455"),SLATE,2)
				panel(left,top,dx,span-2,Color("#746171"),c,2)
				box(left+2,top+1,dx-4,1,c.lightened(.4))
				box(left+1,top+2,1,span-8,c.lightened(.28))
				box(left+2,top+span-4,dx-4,1,c.darkened(.16))
				for i in 9:
					var x:=left+rng.randi_range(2,dx-4)
					var y:=top+rng.randi_range(3,span-5)
					box(x,y,1+i%2,1,c.lightened(.13) if i%2==0 else c.darkened(.13))
				if rng.randi()%2==0:
					var x:=left+dx-4
					line(x,top,x-3,top+3,SLATE)
					line(x-3,top+3,x-2,top+6,c.darkened(.25))
			if (left+j+v)%3==0:
				oval(left+1,top+span-2,3,1,LEAF)
				box(left,top+span-3,2,1,LIME)
				dot(left+3,top+span-4,LEAF)
			left+=dx
		top+=span

func _ivy(x:int,y:int,length:int) -> void:
	for j in length:
		var u:=x+roundi(3*sin(j*.37))
		dot(u,y+j,PINE)
		if j%3==0:
			var side:=1 if j%2==0 else -1
			oval(u+side*2,y+j,3,2,PINE)
			oval(u+side*2,y+j-1,2,1,LEAF)
			box(u+side*3-1,y+j-2,2,1,LIME)

func _grass(x:int,y:int) -> void:
	for i in 5:
		var u:=x+i*2
		line(u,y,u+i-3,y-4-(i*5)%3,PINE)
		line(u+1,y,u+i-2,y-3-(i*5)%3,LIME if i%2==0 else LEAF)

# 二次刻画只针对不透明木色，同一件装饰的纹理和背包剪影由同一个图层生成。
func finish(id:String) -> void:
	w*=2
	h*=2
	img.resize(w,h,Image.INTERPOLATE_NEAREST)
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(id)
	for i in w*h/8:
		var x:=rng.randi_range(1,w-2)
		var y:=rng.randi_range(1,h-2)
		var c:=img.get_pixel(x,y)
		if c!=OAK and c!=OAK_HI and c!=BARK:
			continue
		var span:=rng.randi_range(1,5)
		var horizontal:=img.get_pixel(x-1,y)==c and img.get_pixel(x+1,y)==c and id not in ["wood_arch","wind_lantern","straw_guard"]
		for j in span:
			var u:=mini(w-1,x+j) if horizontal else x
			var v:=y if horizontal else mini(h-1,y+j)
			if img.get_pixel(u,v)!=c:break
			dot(u,v,c.lightened(.13) if i%2==0 else c.darkened(.17))
	match id:
		"wood_arch":
			_ivy(11,25,37)
			_ivy(83,22,29)
			for i in 16:
				var x:=4+i*6
				var y:=7+roundi(pow(absf((x-48)/44.0),2)*14)
				var depth:=5+(i*13)%11
				for j in depth:
					var dx:=x+roundi(sin(j+i)*1.3)
					var color:Color=[Color("#744876"),Color("#b96ec4"),Color("#f59bcb")][mini(2,j*3/depth)]
					box(dx-1,y+j,3 if j<depth-3 else 2,2,color)
					if j%3==0:dot(dx-1,y+j,Color("#ffe4da"))
				oval(x,y,3,2,PINE)
				box(x-2,y-2,4,2,LEAF)
				dot(x-1,y-2,LIME)
			for x in [6,78]:
				panel(x-3,64,18,5,INK,SLATE)
				box(x-2,65,16,1,Color("#dfb491"))
				box(x-1,70,13,2,STONE)
				dot(x+2,72,SLATE)
				dot(x+10,71,SLATE)
				_grass(x+5,76)
			box(47,18,2,11,BARK)
			panel(44,25,8,6,INK,OAK_HI)
			box(43,29,10,2,SUN)
			dot(47,32,INK)
		"wind_lantern":
			line(17,24,25,15,INK,3)
			line(16,24,24,16,OAK_HI)
			poly([19,21,25,17,33,17,40,21,40,23,19,23],INK)
			box(22,20,15,2,PINE)
			box(25,19,9,1,TEAL)
			for x in [24,34]:
				box(x,24,1,10,OAK_HI)
			box(24,34,12,1,BARK)
			box(11,46,6,2,BARK)
			box(11,47,6,1,SUN)
			_grass(13,68)
		"flower_box":
			_ivy(7,16,12)
			_ivy(50,14,17)
			box(16,29,29,1,OAK_HI)
			for i in 8:
				var x:=5+i*7
				var y:=10+i%4*2
				oval(x,y,2,2,[ROSE,BERRY,LINEN][i%3])
				dot(x,y,SUN)
				dot(x-1,y-1,LINEN)
		"farm_sign":
			for x in [3,35]:
				for y in [7,30]:
					box(x,y,2,2,INK)
					dot(x,y,SUN)
			box(7,10,21,1,Color("#f7d291"))
			box(10,25,23,1,Color("#daa064"))
			_ivy(35,6,12)
			_grass(20,46)
		"straw_guard":
			for x in range(14,33,3):
				box(x,3+(x%2),1,3,SUN)
				box(x,13,2,1,LINEN)
			box(17,19,2,3,INK)
			box(28,19,2,3,INK)
			box(14,22,4,1,ROSE)
			box(30,22,4,1,ROSE)
			dot(21,22,BARK)
			dot(26,22,BARK)
			box(20,31,1,11,PINE)
			for y in [34,38]:
				box(21,y,2,2,SUN)
			box(25,36,5,5,BERRY)
			for x in [25,27,29]:
				dot(x,36,LINEN)
			for i in 5:
				line(6,32,1,29+i*2,OAK_HI if i%2 else SUN)
				line(41,32,46,29+i*2,OAK_HI if i%2 else SUN)
			_grass(15,61)
		"stone_bench":
			box(3,12,57,1,Color("#e3c7b1"))
			box(5,16,53,1,Color("#907886"))
			for x in [7,43]:
				panel(x,21,14,4,INK,STONE)
				panel(x-2,28,18,4,INK,SLATE)
				box(x-1,29,15,1,STONE)
			for j in 17:
				var x:=rng.randi_range(5,57)
				dot(x,10+j%6,Color("#78687a") if j%2 else Color("#efdbb6"))
			_ivy(53,11,9)
			_grass(3,31)
		"woven_rug":
			for j in range(4,h-4,4):
				for x in [1,w-3]:
					dot(x,j,LINEN)
					dot(x+1,j+1,BARK)
			for x in range(11,w-10,5):
				box(x,6,2,1,LINEN)
				box(x,57,2,1,LINEN)
		"bookshelf":
			for k in 3:
				for j in 7:
					var x:=12+j*6
					var y:=8+k*18+j%3
					box(x,y,1,11-j%3,Color("#ffe8bc"))
					box(x+3,y,1,11-j%3,Color("#643347"))
			_ivy(57,3,17)

func paint(id:String) -> void:
	oval(w/2,h-2,w/2-1,2,SHADE)
	match id:
		"wood_arch":
			for x in [3,39]:
				beam(x,7,6,31)
				panel(x-1,32,8,6,INK,SLATE)
				box(x,33,6,1,STONE)
				box(x,18,4,2,BARK)
			beam(0,8,48,5)
			beam(4,4,40,6)
			for i in 13:
				var y:=int(4+pow(absf((i-6)/6.0),2)*4)
				oval(6+i*3,y,5,4,PINE)
				oval(6+i*3,y-1,4,2,LEAF)
				box(4+i*3,y-2,3,1,LIME)
			for i in 11:
				var x:=3+4*i
				var high:=4+int(absf(i-5)*0.85)
				var length:=3+(i*7)%5
				for j in length:
					box(x+(j%2),high+j,2,1,Color("#915797") if j<length-2 else Color("#e6a2dc"))
				dot(x,high+1,LINEN)
			for i in 5:
				oval(6+i%2,20+i*2,2,2,LEAF)
				dot(5+i%2,19+i*2,LIME)
		"flower_box":
			beam(2,10,28,8)
			beam(0,9,32,4)
			for x in [4,23]:
				box(x,11,3,7,BARK)
				dot(x+1,14,SUN)
			for i in 10:
				var high:=6+(i*17)%5
				oval(3+i*3,high,3,3,PINE)
				oval(3+i*3,high-1,2,2,LEAF)
				dot(2+i*3,high-2,LIME)
			for i in 7:
				flower(4+i*4,4+(i*7)%6,[BERRY,ROSE,LINEN,SUN][i%4])
		"wind_lantern":
			beam(5,3,4,31)
			beam(1,4,20,4)
			beam(3,28,8,6)
			box(14,7,1,4,INK)
			panel(11,10,8,9,INK,OAK)
			box(12,11,6,6,SUN)
			box(13,12,4,4,LINEN)
			box(10,10,10,2,PINE)
			box(10,17,10,2,PINE)
			dot(14,19,SUN)
			box(3,1,8,3,PINE)
			box(4,1,3,1,TEAL)
			box(7,0,1,2,SUN)
		"straw_guard":
			beam(10,10,4,21)
			beam(0,14,24,4)
			box(5,14,14,5,PINE)
			box(7,15,10,7,TEAL)
			for i in 7:
				box(6+2*i,20,1,3+i%2,OAK_HI)
			panel(6,5,12,10,INK,SUN,2)
			box(8,8,8,4,LINEN)
			dot(9,9,INK)
			dot(14,9,INK)
			box(11,11,2,1,BERRY)
			panel(6,1,12,6,INK,OAK_HI)
			box(7,4,10,2,BERRY)
			beam(2,5,20,4)
			box(8,13,9,2,BERRY)
			box(14,15,2,4,ROSE)
			flower(16,5,ROSE)
		"farm_sign":
			beam(8,8,4,15)
			beam(0,2,20,15)
			panel(2,4,16,11,BARK,Color("#edbb78"))
		"stone_bench":
			for x in [4,22]:
				panel(x,8,6,7,INK,SLATE)
				box(x+1,10,2,4,STONE)
			panel(0,4,32,7,INK,SLATE)
			box(1,5,30,3,STONE)
			box(2,5,28,1,Color("#f4d4ae"))
			box(21,5,7,1,LIME)
			box(24,6,5,1,LEAF)
		"picnic_table":
			# 长凳固定在横梁上，桌布下垂处留出暗红褶边。
			oval(24,29,23,3,SHADE)
			beam(2,6,44,5)
			for x in [5,35]:
				line(x,15,x+4,28,INK,4)
				line(x+4,15,x,28,INK,4)
				line(x+1,15,x+5,28,OAK,2)
				line(x+5,15,x+1,28,OAK_HI,2)
			beam(0,9,48,12)
			for i in 2:
				box(2,10+i*4,44,3,OAK_HI)
				box(2,13+i*4,44,1,BARK)
			beam(1,23,46,5)
			box(3,24,42,2,OAK_HI)
			for x in [5,40]:
				dot(x,25,INK)
				dot(x+2,25,INK)
			box(12,9,24,13,INK)
			for j in 6:
				for i in 7:
					var color:Color=[BERRY,ROSE,LINEN][i%2+j%2]
					box(13+3*i,9+j*2,3,2,color if j<4 else color.darkened(.23))
			for x in range(13,35,3):
				box(x,21,2,1,LINEN)
			oval(23,13,8,4,BARK)
			oval(23,12,8,3,LINEN)
			oval(21,11,5,3,BARK)
			oval(21,10,4,2,OAK_HI)
			for x in [18,21,24]:
				line(x,9,x+1,11,LINEN)
			oval(27,11,2,2,BERRY)
			dot(26,10,LINEN)
			box(27,8,2,1,LEAF)
			for x in [6,37]:
				panel(x+2,11,5,4,INK,LINEN)
				panel(x,9,6,7,INK,LINEN)
				box(x+1,10,4,2,BARK)
				dot(x+2,10,OAK_HI)
		"tea_table":
			for x in [3,w-8]:
				beam(x,11,5,9)
				box(x+1,17,3,1,SUN)
			beam(0,5,w,10)
			box(2,6,w-4,5,OAK_HI)
			box(9,5,14,9,BERRY)
			box(9,5,14,6,ROSE)
			box(10,6,1,8,SUN)
			box(21,6,1,8,SUN)
			oval(15,8,4,3,INK)
			oval(15,7,3,2,TEAL)
			line(12,7,10,5,PINE)
			box(13,4,5,1,LINEN)
			dot(15,3,PINE)
			for x in [4,24]:
				panel(x,7,4,4,BARK,LINEN)
				box(x+1,7,2,1,BARK)
		"wood_chair":
			for x in [2,10]:
				beam(x,3,4,18)
			beam(1,1,14,6)
			beam(0,10,16,7)
			box(2,10,12,4,BERRY)
			box(2,10,12,1,ROSE)
		"bookshelf":
			panel(2,3,28,30,INK,BARK)
			for x in [1,27]:
				beam(x,2,4,31)
			for row in 3:
				for j in 7:
					var n: int=posmod(row*3+j*7,5)
					var y:=10+row*9
					box(6+j*3,y-4-n%3,2,5+n%3,[TEAL,SUN,BERRY,SLATE,LEAF][n])
					box(6+j*3,y-1,2,1,LINEN)
				beam(3,11+row*9,26,4)
			beam(0,0,32,5)
		"woven_rug":
			for i in 14:
				box(0,2+i*2,48,1,SUN)
			panel(2,0,44,32,INK,BERRY)
			panel(4,2,40,28,SUN,PINE)
			panel(6,4,36,24,TEAL,BERRY)
			for x in [13,24,35]:
				for y in range(-7,8):
					var a:=5-int(abs(y)*0.78)
					box(x-a,16+y,a*2+1,1,SUN)
					if a>1: box(x-a+2,16+y,a*2-3,1,TEAL)
				dot(x,16,LINEN)
		"aquarium":
			panel(1,3,46,23,INK,PINE)
			for j in 18:
				box(3,5+j,42,1,Color("#58dfd7").lerp(Color("#225676"),j/17.0))
			for j in 8:
				var x:=5+(j*5)%40
				oval(x,22,4,2,SLATE)
				box(x-2,21,5,1,STONE)
			for x in [5,9,37,40]:
				for y in 9:
					box(x+y%3,22-y,1,1,LIME if y>5 else LEAF)
			box(4,6,40,1,GLASS)
			line(7,7,4,10,LINEN)
			line(11,7,5,13,GLASS)
			beam(0,1,48,4)
			beam(0,23,48,5)
			for x in [3,39]:
				beam(x,27,6,4)
		"display_plinth":
			panel(3,12,12,10,INK,SLATE)
			box(5,13,5,7,STONE)
			panel(1,18,16,5,INK,SLATE)
			box(2,19,14,1,STONE)
			panel(0,9,18,5,INK,SUN)
			box(1,10,16,2,BERRY)
			dot(8,15,SUN)
		"coral_screen":
			for panel_i in 3:
				var x:=1+panel_i*10
				var y:=3 if panel_i!=1 else 0
				beam(x,y,10,35-y)
				panel(x+1,y+3,8,25-y,INK,TEAL)
				for j in range(y+5,23):
					box(x+2,j,6,1,GLASS.lerp(Color("#315688"),(j-y-5)/18.0))
				oval(x+4,10+y,2,2,SUN)
				line(x+5,26,x+3,15+panel_i,BERRY,2)
				line(x+6,24,x+7,18,ROSE)
				line(x+2,23,x+3,19,ROSE)
				box(x+2,27,6,1,SUN)
		"tide_plan","home_swatches":
			panel(2,1,14,15,INK,LINEN)
			beam(0,0,18,4)
			beam(0,13,18,4)
			if id=="tide_plan":
				line(4,9,9,5,PINE)
				line(9,5,13,9,PINE)
				box(6,9,6,3,TEAL)
			else:
				for j in 3:
					box(4,5+j*3,10,2,[BERRY,OAK_HI,TEAL][j])
		"deep_relic":
			poly([1,12,4,3,11,0,17,6,14,15,5,17],INK)
			poly([3,11,5,4,10,2,15,6,13,14,6,15],SLATE)
			poly([5,4,11,2,14,6,9,9],PINE)
			line(8,4,12,8,GLASS)
			line(12,8,8,12,GLASS)
			line(8,12,5,8,GLASS)
			box(8,7,2,2,LINEN)
		"golden_model":
			beam(3,12,16,4)
			box(9,0,2,13,INK)
			box(11,0,5,2,BERRY)
			poly([0,11,8,1,8,12],OAK)
			poly([2,10,8,2,8,10],SUN)
			poly([11,2,19,11,11,12],OAK)
			poly([11,3,17,10,11,10],LINEN)
			box(1,11,20,2,INK)
			box(7,16,8,1,INK)

static func overlay(c:CanvasItem, station:Dictionary, t:float, outer:=Transform2D.IDENTITY) -> void:
	var sid:=String(station.id)
	if sid=="farm_sign":
		c.draw_texture_rect(ArtDB.get_item_icon(station.get("sign","radish")),Rect2(-11,-36,22,22),false)
	elif sid=="display_plinth" and not station.get("showcase",[]).is_empty():
		var s: Dictionary = station.showcase[0]
		var prize:=bool(ItemDB.get_item(s.id).get("prize_crop",false))
		if prize:
			c.draw_texture_rect(ArtDB.get_glow(),Rect2(-40,-80,80,80),false,Color(1,.71,.18,.32))
			c.draw_texture_rect(ArtDB.get_prop_texture(s.id),Rect2(-24,-65,48,48),false)
		else:
			c.draw_texture_rect(ArtDB.get_item_icon(s.id),Rect2(-16,-46,32,32),false)
		var q:=clampi(int(s.get("quality",0)),0,3)
		if q>0:
			c.draw_rect(Rect2(-q*5-1,-28,q*10+2,10),INK)
			for i in q:
				var x:=(i*2-q+1)*5
				c.draw_rect(Rect2(x-1,-27,2,6),SUN)
				c.draw_rect(Rect2(x-4,-25,8,2),SUN)
				c.draw_rect(Rect2(x-3,-23,6,2),SUN)
				for side in [-3,1]:
					c.draw_rect(Rect2(x+side,-21,2,2),OAK_HI)
				c.draw_rect(Rect2(x-1,-25,2,2),LINEN)
	elif sid=="wind_lantern":
		var swing:=roundf(sin(t*2.8)*2)
		c.draw_line(Vector2(8,-28),Vector2(8+swing,-20),SUN,1.5)
		c.draw_rect(Rect2(6+swing,-21,5,7),TEAL)
		c.draw_rect(Rect2(6+swing,-21,3,2),GLASS)
	elif sid=="aquarium":
		var fish:Array=station.get("showcase",[])
		for i in fish.size():
			var id:String=fish[i].id
			var resting:=id in ["pond_snail","oyster","sea_urchin","surf_clam"]
			var bottom:=resting or id in ["mitten_crab","fiddler_crab","blue_crab","river_prawn","tiger_prawn","rock_lobster","cave_shrimp"]
			var k:float=t*(0.58+i*0.12)+i*2.12
			var dir:=1 if cos(k)>0 else -1
			var pos:=Vector2(roundf(sin(k)*27),-40+i*6+roundf(sin(k*3)*2))
			if bottom:
				pos=Vector2(-21+i*21+roundf(6*sin(k)), -24)
				if resting:
					pos.x=-21+i*21
					dir=1
			var pose:=Transform2D(0.0,Vector2(dir,1),0.0,pos)
			c.draw_set_transform_matrix(outer*pose)
			c.draw_texture_rect(ArtDB.get_item_icon(id),Rect2(-10,-10,20,20),false)
			c.draw_set_transform_matrix(outer)
		for i in 6:
			var y:=fposmod(t*8+i*7,26)
			c.draw_rect(Rect2(-36+(13*i)%73+roundf(sin(y*0.5)),-20-roundf(y),2,2),Color("#e3ffffc0"))
