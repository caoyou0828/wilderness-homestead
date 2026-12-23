extends "res://assets/pixel_brush.gd"
## 地图底纸和木轴按打开时的世界数据绘制。旗标、玩家和缩放不触发重采样。
const INK:=Color("#673b35")
const INK_BLUE:=Color("#355364")
const LIT:=Color("#ffefb7")
const SEA:=Color("#61a0a8")
const PALETTE:={"home_meadow":Color("#97b760"),"grassland":Color("#c9c471"),"deep_forest":Color("#468863"),"rocky_mine":Color("#958580"),"ocean":SEA}
const TINTS:={"water":SEA,"waterfall":Color("#98d5d4"),"bridge":Color("#d5793e"),"pier":Color("#d5793e"),"wood_floor":Color("#bf7943"),"pebble_path":Color("#cdc2ad"),"slate_path":Color("#847580"),"mountain":Color("#a699ad"),"sand":Color("#eac685"),"tilled_dry":Color("#9a6245"),"tilled_wet":Color("#805645"),"cliff":Color("#625267")}
static var _symbols:={}

static func mark(id:String,color:=Color.WHITE) -> Texture2D:
	var key:=id+color.to_html()
	if not _symbols.has(key):
		var art=new(18,18)
		art._pin(id,color)
		_symbols[key]=art.texture()
	return _symbols[key]

static func shaft() -> Texture2D:
	if not _symbols.has("scroll"):
		var p=new(408,15)
		p.panel(0,2,408,11,INK,Color("#ac5934"))
		p.box(2,4,404,2,Color("#e29a53"))
		p.panel(12,1,384,13,INK,Color("#d99353"))
		p.box(14,2,380,9,Color("#ebbc79"))
		p.box(14,4,380,3,LIT)
		for j in range(22,392,15):
			p.box(j,8,4+j%6,1,Color("#c08246"))
			p.dot(j+1,6,Color("#f9da91"))
		for x in [6,392]:
			p.panel(x,0,10,15,INK,Color("#bb6239"))
			p.box(x+2,2,6,2,LIT)
			p.box(x+2,6,6,6,Color("#ebaa59"))
			p.box(x+3,9,4,4,INK)
			p.dot(x+4,9,LIT)
		_symbols.scroll=p.texture(2)
	return _symbols.scroll

var _atlas:ImageTexture
var _stamps:={}
const PAPER:=Color("#dec08c")

func _paper(gen) -> void:
	var length:int=gen.size
	img.fill(PAPER)
	if gen.island!=null:
		var fog:Image=gen.island.fog
		for y in length:
			for x in length:
				var f:=fog.get_pixel(x,y).r
				if f<=0:
					continue
				var col:=Color("#92bab4")
				if f<.12:
					col=INK
				elif f<.35:
					col=Color("#fae2aa")
				elif f<.68:
					col=Color("#bad1bf")
				img.set_pixel(x,y,col)
	var ink:=Color("#c29966")
	for i in range(0,length,16):
		for j in range(0,length,3):
			dot(i,j,ink if i%64==0 else Color("#d2af7b"))
			dot(j,i,ink if i%64==0 else Color("#d2af7b"))
	# 留下斑驳纸纤维和暗礁边的小浪线。未知陆地不绘制生态分区、资源和建筑。
	var rng:=RandomNumberGenerator.new()
	rng.seed=15522
	for i in length*5:
		var x:=rng.randi_range(0,length-1)
		var y:=rng.randi_range(0,length-1)
		var c:=img.get_pixel(x,y)
		if c==Color("#92bab4") and i%9==0:
			box(x,y,3,1,Color("#6d9696"))
			box(x+3,y+1,4,1,Color("#7ba0a3"))
		else:
			box(x,y,1+i%3,1,c.darkened(.048))
	# 空白处淡墨勾出几缕未散的海雾，不透露资源和生物群落。
	for i in 61:
		var x:=rng.randi_range(17,length-18)
		var y:=rng.randi_range(17,length-18)
		var shade:=Color("#d2ae7b")
		if gen.island!=null and gen.island.fog.get_pixel(x,y).r>0:
			continue
		if Vector2(x,y).distance_to(Vector2.ONE*length*.5)>length*.355:
			continue
		for stroke in [-1,0,1]:
			var width:=rng.randi_range(4,11)
			var base:=x+rng.randi_range(-9,3)
			box(base,y+stroke*2,width,1,shade)
			if stroke==0:
				box(base-3,y,2,1,shade)
				box(base+width,y-1,2,1,shade)

# 每次打开只更新揭开的新区块和铺装、耕作改变的地块。探索几百个区块的旧档也无需在开图时生成地物。
func base_map(world) -> Texture2D:
	var gen:WorldGenerator=world.generator
	for key in _stamps:
		if not world.explored_chunks.has(key):
			_atlas=null
			break
	if _atlas==null:
		_stamps.clear()
		_paper(gen)
	var changed:=false
	const N:=WorldGenerator.CHUNK_SIZE
	for key:String in world.explored_chunks:
		var chunk:Dictionary=world.chunks.get(key,{})
		var loaded:=not chunk.is_empty()
		var stamp:=hash(chunk.tiles) if loaded else -1
		if _stamps.get(key)==stamp:
			continue
		var origin:=Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)))*N
		if origin.x<0 or origin.y<0 or origin.x+N>w or origin.y+N>h:
			continue
		_stamps[key]=stamp
		changed=true
		var tiles:PackedStringArray=chunk.get("tiles",PackedStringArray())
		var biomes:PackedStringArray=chunk.get("biomes",PackedStringArray())
		for i in N*N:
			var p:=origin+Vector2i(i%N,i/N)
			var biome:=biomes[i] if loaded else gen.get_biome_at_tile(p.x,p.y)
			if gen.island!=null and biome=="ocean" and (not loaded or tiles[i]!="pier"):
				continue
			var ground:=tiles[i] if loaded else gen.map_surface(p)
			var color:Color=TINTS.get(ground,PALETTE.get(biome,PAPER))
			if (p.x*37+p.y*73+p.x*p.y)%19==0:
				color=color.lightened(.11)
			img.set_pixelv(p,color)
		_sketch(origin,gen)
	if _atlas==null:
		_atlas=ImageTexture.create_from_image(img)
	elif changed:
		_atlas.update(img)
	return _atlas

func _sketch(origin:Vector2i,gen:WorldGenerator) -> void:
	var seed_bits:=absi(hash(origin))
	if seed_bits%4==0:
		return
	var x:=origin.x+5+seed_bits%6
	var y:=origin.y+6+(seed_bits/7)%5
	var biome:=gen.get_biome_at_tile(x,y)
	if biome not in ["deep_forest","rocky_mine","grassland"]:
		return
	# 笔触只落在相同底色的地块内，避开窄河、桥、耕地和路面。
	var base:Color=PALETTE[biome]
	var tint:=Color.hex(base.lightened(.11).to_rgba32())
	for dy in range(-4,4):
		for dx in range(-4,5):
			var sample:=img.get_pixel(x+dx,y+dy)
			if not sample.is_equal_approx(base) and not sample.is_equal_approx(tint):
				return
	match biome:
		"deep_forest":
			for offset in [-2,2]:
				var a:int=x+offset
				var b:int=y+offset/2
				line(a,b-3,a,b+2,Color("#2c6250"))
				for j in 3:
					box(a-1,b-1+j,3,1,Color("#2d684c"))
				box(a-1,b-2,1,3,Color("#84b268"))
		"rocky_mine":
			line(x-4,y+2,x,y-3,Color("#70505c"))
			line(x,y-3,x+4,y+2,Color("#735461"))
			line(x,y-1,x-2,y+2,Color("#ccb49c"))
			dot(x,y-2,LIT)
			dot(x-1,y-1,LIT)
		"grassland":
			for i in [-2,2]:
				line(x+i-1,y-1,x+i,y+1,Color("#988f53"))
				dot(x+i+1,y,Color("#87844d"))

func _pin(id:String,c:Color) -> void:
	match id:
		"camp":
			poly([0,15,9,1,17,15],INK_BLUE)
			poly([3,14,9,4,14,14],Color("#ffeaac"))
			poly([9,5,10,14,14,14],Color("#49a8a5"))
			box(7,11,3,4,INK_BLUE)
		"peak":
			poly([0,14,5,6,7,7,11,1,17,15],INK_BLUE)
			poly([7,14,11,4,16,14],Color("#8fa8b3"))
			poly([8,8,11,4,14,9,11,8,10,9],LIT)
		"shop","home","barn":
			panel(2,6,14,10,INK,Color("#fce095"))
			var roof:=Color("#925780") if id=="shop" else (Color("#4b8660") if id=="barn" else Color("#d86242"))
			poly([0,9,2,3,9,1,16,3,17,10],INK)
			poly([1,8,3,4,9,2,15,4,16,9],roof)
			box(7,11,4,5,INK)
			dot(4,11,INK_BLUE)
			dot(13,11,INK_BLUE)
			if id=="shop":
				for x in [3,8,13]:
					box(x,6,2,3,LIT)
		"cave":
			oval(9,11,8,6,INK)
			oval(9,11,6,5,Color("#3e344a"))
			box(1,14,17,4,Color.TRANSPARENT)
			poly([6,7,9,1,12,7,9,10],c)
			dot(8,5,Color.WHITE)
		"flag":
			box(3,1,2,16,INK)
			poly([4,1,16,5,4,12],INK)
			poly([5,2,13,5,5,10],c)
			dot(6,3,LIT)
		"pin":
			poly([3,7,9,17,15,7],INK)
			oval(9,7,6,6,INK)
			oval(9,7,5,5,LIT)
			oval(9,7,4,4,Color("#eb3b38"))
			box(7,4,2,2,Color.WHITE)
		_:
			panel(2,3,14,13,INK,c)
			box(4,4,9,1,c.lightened(.37))
			box(5,7,4,2,c.darkened(.12))
			dot(11,10,c.darkened(.23))
