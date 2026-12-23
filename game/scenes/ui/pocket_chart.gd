extends RefCounted
## HUD 近岸图。底图随区块揭开，活动图标单独刷新。完整海图与近景共用图例。
const Ink:=preload("res://assets/nautical_art.gd")
const TILE:=WorldGenerator.TILE_SIZE
const CHUNK:=WorldGenerator.CHUNK_SIZE
const NEAR_TILES:=72
const DARK:=Color("#41253b")
const GOLD:=Color("#f1bd68")
var local_view:=true
var area:=Rect2()
var _paper:Texture2D
var _seed_key:=0

func bounds(world: MainWorld) -> Rect2:
	var length:=world.generator.size
	var span:=mini(length,NEAR_TILES) if local_view else length
	var center:Vector2=(world.player.global_position/TILE).snapped(Vector2.ONE*4)
	var start:=(center-Vector2.ONE*span*.5).clamp(Vector2.ZERO,Vector2.ONE*(length-span))
	return Rect2(start,Vector2.ONE*span)

func _parchment(gen:WorldGenerator) -> Texture2D:
	if _paper!=null and gen.get_instance_id()==_seed_key:
		return _paper
	_seed_key=gen.get_instance_id()
	var width:=gen.size/2
	var img:=Image.create(width,width,false,Image.FORMAT_RGB8)
	img.fill(Color("#e1bd80"))
	if gen.island!=null:
		var fog:Image=gen.island.fog
		for y in width:
			for x in width:
				var f:=fog.get_pixel(x*2,y*2).r
				if f>0.0:
					var hue:=Color("#72999e") if f>0.45 else (Color("#ffdfa0") if f>0.12 else Ink.INK)
					img.set_pixel(x,y,hue)
	for i in range(0,width,8):
		for j in range(0,width,2):
			img.set_pixel(i,j,img.get_pixel(i,j).darkened(.095))
			img.set_pixel(j,i,img.get_pixel(j,i).darkened(.095))
	_paper=ImageTexture.create_from_image(img)
	return _paper

func terrain(c:Control,world:MainWorld) -> void:
	var gen:=world.generator
	area=bounds(world)
	var ratio:=c.size/area.size
	c.draw_texture_rect_region(_parchment(gen),Rect2(Vector2.ZERO,c.size),Rect2(area.position*.5,area.size*.5))
	for y in range(int(area.position.y/CHUNK),ceili(area.end.y/CHUNK)):
		for x in range(int(area.position.x/CHUNK),ceili(area.end.x/CHUNK)):
			if not world.explored_chunks.has("%d,%d"%[x,y]):
				continue
			var src:=Rect2(Vector2(x,y)*CHUNK,Vector2.ONE*CHUNK).intersection(area)
			var rect:=Rect2((src.position-area.position)*ratio,src.size*ratio)
			if gen.minimap!=null:
				c.draw_texture_rect_region(gen.minimap,rect,Rect2(src.position*.5,src.size*.5))
			else:
				var biome:=gen.get_biome_at_tile(x*CHUNK+8,y*CHUNK+8)
				c.draw_rect(rect,Ink.PALETTE.get(biome,Ink.SEA))

func _mark(c:Control,at:Vector2,id:String,tint:=Color.WHITE,edge:=false) -> void:
	if not area.has_point(at) and not edge:
		return
	var p:=((at-area.position)*c.size/area.size).round()
	var offset:=Vector2(6,11) if id in ["pin","flag"] else Vector2(6,6)
	var origin:=(p-offset).clamp(Vector2.ONE,c.size-Vector2.ONE*13)
	c.draw_texture_rect(Ink.mark(id,tint),Rect2(origin,Vector2(12,12)),false)

func markers(c:Control,world:MainWorld) -> void:
	if not area.has_area():
		return
	var scale_px:=c.size/area.size
	c.draw_set_transform(-area.position*scale_px)
	world.fishery.draw_pots(c,scale_px)
	c.draw_set_transform(Vector2.ZERO)
	if world.mountain.trailhead.x>=0:
		_mark(c,Vector2(world.mountain.trailhead)+Vector2.ONE*.5,"peak")
	for i in world.caves.entrances.size():
		_mark(c,Vector2(world.caves.entrances[i])+Vector2.ONE*.5,"cave",world.caves.Art.GEM[i])
	var hero:=world.player.global_position/TILE
	var camp:Vector2=world.player.respawn_position/TILE
	if hero.distance_to(camp)>3:
		_mark(c,camp,"camp",Color.WHITE,true)
	_mark(c,Vector2(world.generator.shop_anchor+Vector2i.ONE),"shop")
	for pin in GameManager.map_markers:
		_mark(c,Vector2(pin.tx+.5,pin.ty+.5),"flag",Color(String(pin.get("color","#ffb74d"))))
	_mark(c,hero,"pin")
	_frame(c)

func room(c:Control,world:MainWorld) -> void:
	var cell:=floorf((c.size.x-4)/MainWorld.INTERIOR_W)
	var start:=((c.size-Vector2(MainWorld.INTERIOR_W,MainWorld.INTERIOR_H)*cell)*.5).floor()
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("#5a3542"))
	var walls:=Rect2(start,Vector2(MainWorld.INTERIOR_W,MainWorld.INTERIOR_H)*cell)
	c.draw_rect(walls,Color("#a66343"))
	var floor_rect:=walls.grow(-cell)
	c.draw_rect(floor_rect,Color("#e5ae70"))
	for x in [4,9]:
		c.draw_rect(Rect2(start+Vector2(cell*x,3),Vector2(cell*2,4)),Color("#b7ece6"))
	c.draw_rect(Rect2(start+Vector2(cell*6,cell*11),Vector2(cell*2,cell)),GOLD)
	for key:String in world.interior_data.structures:
		var obj:Dictionary=world.interior_data.structures[key]
		var at:=Vector2(int(key.get_slice(",",0)),int(key.get_slice(",",1)))
		var size:=Vector2(world.construction.get_structure_size(obj.id))
		var rect:=Rect2(start+at*cell,size*cell).grow(-.5)
		var tone:=Color("#8c4a42")
		match obj.id:
			"indoor_bed":tone=Color("#ffeed5")
			"woven_rug":tone=Color("#bb5447")
			"aquarium":tone=Color("#46bdbc")
			"display_plinth","coral_screen":tone=Color("#b47fa7")
		if obj.has("job"):
			tone=Color("#ffd653") if KitchenRules.minutes_left(obj)<=0 else Color("#627a89")
		c.draw_rect(rect,DARK)
		c.draw_rect(rect.grow(-1),tone)
	var foot:=(start+world.player.global_position/TILE*cell).round()
	c.draw_texture_rect(Ink.mark("pin"),Rect2(foot-Vector2(6,11),Vector2(12,12)),false)
	_frame(c)

func _frame(c:Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,c.size),DARK,false,3)
	c.draw_rect(Rect2(Vector2.ONE,c.size-Vector2.ONE*2),GOLD,false,1)
	for x in [1,c.size.x-5]:
		for y in [1,c.size.y-5]:
			c.draw_rect(Rect2(x,y,4,4),DARK)
			c.draw_rect(Rect2(x+1,y+1,2,2),GOLD)
