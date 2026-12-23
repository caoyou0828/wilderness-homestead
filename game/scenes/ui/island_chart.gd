extends Control
## 海图上的所有交互都经同一份缩放和平移变换；标记图标保持屏幕尺寸。
const Ink:=preload("res://assets/nautical_art.gd")
const Trim:=preload("res://assets/chart_trim.gd")
const NAMES:=Color("#4c2831")
var world:MainWorld
var chart:Texture2D
var zoom:=1.0
var pan:=Vector2.ZERO
var hover:Label

func bind(w:MainWorld,status:Label,base:Texture2D) -> void:
	world=w
	hover=status
	chart=base
	clip_contents=true
	custom_minimum_size=Vector2(464,464)
	size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape=Control.CURSOR_CROSS
	mouse_exited.connect(func():hover.text="滚轮缩放  ·  中键拖动")
	EventBus.map_markers_changed.connect(queue_redraw)

func _px() -> float:
	return size.x*zoom/world.generator.size

func tile_at(pos:Vector2) -> Vector2i:
	var last:=world.generator.size-1
	return Vector2i(((pos-pan)/_px()).floor()).clamp(Vector2i.ZERO,Vector2i(last,last))

func focus_at(new_scale:float,target:Vector2) -> void:
	var old:=zoom
	zoom=clampf(new_scale,1.0,6.0)
	pan=(target-(target-pan)*(zoom/old)).clamp(size*(1.0-zoom),Vector2.ZERO)
	queue_redraw()

func center_player() -> void:
	zoom=3.0
	pan=(size*.5-_hero()*_px()).clamp(size*(1.0-zoom),Vector2.ZERO)
	queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_MIDDLE:
			pan=(pan+event.relative).clamp(size*(1.0-zoom),Vector2.ZERO)
			queue_redraw()
		var tile:=tile_at(event.position)
		hover.text="坐标 %d, %d     ×%.1f"%[tile.x,tile.y,zoom]
	elif event is InputEventMouseButton and event.pressed:
		var tile:=tile_at(event.position)
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:focus_at(zoom*1.35,event.position)
			MOUSE_BUTTON_WHEEL_DOWN:focus_at(zoom/1.35,event.position)
			MOUSE_BUTTON_LEFT:GameManager.add_or_cycle_map_marker(tile.x,tile.y)
			MOUSE_BUTTON_RIGHT:GameManager.remove_map_marker_near(tile.x,tile.y)
			MOUSE_BUTTON_MIDDLE:pass
			_:return
		accept_event()

func _hero() -> Vector2:
	var p:Vector2=world.player.global_position
	if world.mountain.active:
		p=world.mountain.return_pos
	elif world.caves.active:
		p=world.caves.return_pos
	elif world.in_interior:
		p=world.outdoor_return_pos
	return p/WorldGenerator.TILE_SIZE

func _symbol(tile:Vector2,id:String,label:="",color:=Color.WHITE) -> void:
	var p:=(pan+tile*_px()).round()
	if not Rect2(Vector2.ZERO,size).grow(30).has_point(p):
		return
	var off:=Vector2(9,16) if id in ["pin","flag"] else Vector2(9,9)
	draw_texture(Ink.mark(id,color),p-off)
	if label!="":
		var at:=p+Vector2(-52,19 if id!="flag" else 11)
		at.x=clampf(at.x,-20,size.x-84)
		draw_string_outline(ThemeDB.fallback_font,at,label,HORIZONTAL_ALIGNMENT_CENTER,104,12,4,Color("#fff0c3"))
		draw_string(ThemeDB.fallback_font,at,label,HORIZONTAL_ALIGNMENT_CENTER,104,12,NAMES)

func _draw() -> void:
	if world==null or chart==null:
		return
	draw_texture_rect(chart,Rect2(pan,size*zoom),false)
	var gen:=world.generator
	var scale_px:=_px()
	draw_set_transform(pan)
	if gen.island!=null:
		# 商船停靠线只标在南港外侧。
		var origin:=Vector2(WorldGenerator.Island.DOCK)+Vector2(-3,2)
		var last:=origin
		for j in 46:
			var t:=(j+1.0)/46
			var end:=origin+Vector2(-121*t,8*sin(t*2.6)-3*t)
			if j%2==0 and gen.island.fog.get_pixelv(Vector2i(end)).r>.01:
				draw_line(last*scale_px,end*scale_px,NAMES,1.6)
			last=end
		draw_texture(Trim.icon_for("ship"),(origin+Vector2(-90,5))*scale_px-Vector2(14,14))
	world.fishery.draw_pots(self,Vector2.ONE*scale_px)
	draw_set_transform(Vector2.ZERO)
	for key:String in world.ranch.yards:
		var yard:Dictionary=world.ranch.yards[key]
		if yard.id in world.ranch.ENCLOSURE_IDS:
			_symbol(Vector2(world.ranch.yard_rect_tiles(key).get_center()),"barn")
	for chunk in world.chunks.values():
		for key:String in chunk.get("structures",{}):
			if chunk.structures[key].get("id","")=="farmhouse":
				var local:=Vector2i(int(key.get_slice(",",0)),int(key.get_slice(",",1)))
				var tile:=Vector2i(chunk.cx,chunk.cy)*WorldGenerator.CHUNK_SIZE+local+Vector2i.ONE
				_symbol(Vector2(tile),"home","农舍" if zoom>1.5 else "")
	_symbol(Vector2(world.mountain.trailhead),"peak","中央云巅")
	for i in world.caves.entrances.size():
		_symbol(Vector2(world.caves.entrances[i]),"cave",world.caves.Layout.NAMES[i],world.caves.Art.GEM[i])
	_symbol(Vector2(gen.shop_anchor+Vector2i.ONE),"shop","月影商店" if zoom>=1.8 else "")
	if world.player!=null:
		_symbol(world.player.respawn_position/WorldGenerator.TILE_SIZE,"camp")
	for m in GameManager.map_markers:
		_symbol(Vector2(m.tx+.5,m.ty+.5),"flag",String(m.get("label","")),Color(String(m.get("color","#bd4854"))))
	if world.player!=null:
		_symbol(_hero(),"pin")
	if zoom<=1 and gen.island!=null:
		draw_texture(Trim.compass(66),Vector2(15,20))
		draw_string(ThemeDB.fallback_font,Vector2(16,16),"北",HORIZONTAL_ALIGNMENT_CENTER,64,13,NAMES)
	draw_rect(Rect2(Vector2.ZERO,size),Ink.INK,false,4)
	draw_rect(Rect2(Vector2.ONE*4,size-Vector2.ONE*8),Color(Ink.INK,.7),false,1)
