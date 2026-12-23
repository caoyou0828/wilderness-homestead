extends "res://scenes/ui/book_base.gd"
## 布置手册。界面内只转移一件，展示栏与普通储物分离，避免合成时自动消耗藏品。
const SIGNS := ["radish","wheat","corn","potato","rice","tomato","sunflower","lavender","wood","stone","iron_ingot","diamond","milk","egg","honey","wool","moon_squid","stream_fish","shell_compost","fiber","cooking_oil","salt","rope","echo_shard"]
const MINT := Color("#85e5ce")
const TEAL := Color("#276767")
const LINES := Color("#daba82")
const Room := preload("res://assets/room_art.gd")
var world: MainWorld
var station := {}
var mode := ""
var at := Vector2i.ZERO
var message := ""
var page := 0
var t := 0.0
var frame := 0

func open_modal(w: MainWorld, id: String, anchor: Vector2i, target: Dictionary) -> void:
	world=w
	mode=id
	at=anchor
	station=target
	message=""
	page=0
	_regions.clear()
	GameManager.ui_modal_open=true
	show()
	queue_redraw()

func _process(delta:float) -> void:
	if not visible or mode not in ["aquarium","captain"]:
		return
	t+=delta
	if frame!=int(t*20):
		frame=int(t*20)
		queue_redraw()

func _allowed(id:String) -> bool:
	return ItemDB.fish_dishes.has(id) if mode=="aquarium" else not ItemDB.get_item(id).is_empty()

func _slots() -> Array[int]:
	var slots:Array[int]=[]
	for i in GameManager.inventory.size():
		var s=GameManager.inventory[i]
		if s!=null and _allowed(s.id):
			slots.append(i)
	return slots

func _transfer(put:bool,i:int) -> void:
	var items:Array=station.get("showcase",[])
	if put:
		if i<0 or i>=GameManager.inventory.size() or items.size()>=(3 if mode=="aquarium" else 1):
			return
		var slot=GameManager.inventory[i]
		if slot==null or not _allowed(slot.id) or int(slot.count)<1:
			return
		var copy:Dictionary=slot.duplicate(true)
		copy.count=1
		items.append(copy)
		station.showcase=items
		GameManager.consume_slot(i,1)
		message="已放入 "+ItemDB.get_item_name(copy.id)
	else:
		if i<0 or i>=items.size():
			return
		var s:Dictionary=items[i]
		if GameManager.bag.add_item(s.id,1,s,false)>0:
			message="背包已满，藏品仍留在这里。"
			return
		items.remove_at(i)
		EventBus.inventory_changed.emit()
		message="已取回 "+ItemDB.get_item_name(s.id)
	SfxManager.play("pickup")
	world.views.refresh_at(at.x,at.y,"structure")

func _activate(key:String) -> void:
	var arg:=key.get_slice("/",1)
	if mode not in ["home_swatches","captain"]:
		var info:=world.get_structure_info_at(at.x,at.y)
		if not is_same(info.get("data"),station):
			close_modal()
			return
	match key.get_slice("/",0):
		"put","take": _transfer(key.begins_with("put"),int(arg))
		"sign":
			station.sign=arg
			world.views.refresh_at(at.x,at.y,"structure")
			message="已换成 "+ItemDB.get_item_name(arg)
		"wall","floor":
			var kind:=key.get_slice("/",0)
			world.interior_data.style[kind]=int(arg)
			world._interior_terrain.queue_redraw()
			message="已更换"+("墙纸" if kind=="wall" else "地板")+"，关上手册看新家。"
		"next": page+=1
		"prev": page=maxi(0,page-1)
		"talk","order","model":
			message=world.harbor.action(key)
	_regions.clear()
	queue_redraw()

func _button(key:String,r:Rect2,caption:String,on:=false,enabled:=true,px:=16) -> void:
	if enabled:
		_regions[key]=r
	var face:=TEAL if on else Color("#683937")
	_panel(r,face.lightened(0.12) if enabled and _hover==key else face if enabled else Color("#887363"),HONEY if on or _hover==key else EDGE)
	_center(r.position.x,r.get_center().y,r.size.x,caption,px,PAPER if enabled else Color("#f0d3ad"))

func _draw() -> void:
	if mode.is_empty(): return
	_book_frame()
	var captain:=mode=="captain"
	_sprite(ArtDB.get_item_icon("fan_shell" if captain else mode),48,38,2)
	_label(84,38,658,"潮汐商团   /   舵手老潮" if captain else "家园装扮   /   "+ItemDB.get_item_name(mode),23,PAPER)
	_label(748,38,222,"Esc 合上",15,HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
	_panel(Rect2(15,72,492,548),DARK,EDGE)
	_panel(Rect2(518,72,587,548),PAPER,LINES,3)
	match mode:
		"farm_sign": _draw_sign()
		"home_swatches": _draw_style()
		"captain": _draw_captain()
		_: _draw_case()
	if not message.is_empty():
		_center(531,593,562,message,15,TEAL)

func _draw_case() -> void:
	var tank:=mode=="aquarium"
	var capacity:=3 if tank else 1
	var items:Array=station.get("showcase",[])
	_label(42,111,411,"水中住客" if tank else "我的珍藏",24,PAPER)
	_label(350,112,127,"%d / %d"%[items.size(),capacity],18,HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
	var tex:=ArtDB.get_prop_texture(mode)
	var scale_by:=3 if tank or (not items.is_empty() and ItemDB.get_item(items[0].id).get("prize_crop",false)) else 4
	var pose:=Transform2D(0.0,Vector2.ONE*scale_by,0.0,_origin()+Vector2(260,347))
	draw_set_transform_matrix(pose)
	draw_texture(tex,Vector2(-tex.get_width()/2,-tex.get_height()+4))
	preload("res://assets/decor_art.gd").overlay(self,station,t,pose)
	draw_set_transform(_origin())
	for i in capacity:
		var y:=392+i*55
		_panel(Rect2(41,y,437,48),Color("#502f32"),EDGE)
		if i<items.size():
			var item:Dictionary=items[i]
			_sprite(ArtDB.get_item_icon(item.id),71,y+24,2)
			_label(101,y+24,245,ItemDB.get_item_name(item.id)+"★".repeat(clampi(int(item.get("quality",0)),0,3)),16,PAPER)
			_button("take/%d"%i,Rect2(372,y+6,93,36),"取回",true)
		else:
			_center(41,y+24,437,"空位置",15,Color("#e6b582"))
	if not tank:
		for i in SoilRules.GIANTS.size():
			var id:String=SoilRules.GIANTS.values()[i]
			_sprite(ArtDB.get_item_icon(id),101+i*106,484,2)
			_center(48+i*106,518,106,ItemDB.get_item_name(id),14,HONEY)
		_center(31,550,463,"同种 2×2，生长平均地力达到 90，全部成熟后采收。",14,PAPER)
	_center(24,585,474,"可养 31 种水产，入缸后保鲜。" if tank else "保留原物属性，取回后可拆除陈列台。",15,MINT)
	var slots:=_slots()
	var pages:=maxi(1,ceili(slots.size()/12.0))
	page=clampi(page,0,pages-1)
	_label(546,114,503,"从背包选一件",22,INK)
	_label(546,154,524,"点选后移入。满了可以先取回一件。",15,FADED)
	for j in mini(12,slots.size()-page*12):
		var i:=slots[j+page*12]
		var item:Dictionary=GameManager.inventory[i]
		var r:=Rect2(548+(j%2)*266,188+(j/2)*54,259,49)
		var key:="put/%d"%i
		_panel(r,Color("#efc184") if _hover==key else Color("#f7dfaf"),LINES)
		if items.size()<capacity: _regions[key]=r
		_sprite(ArtDB.get_item_icon(item.id),r.position.x+26,r.position.y+25,2)
		_label(r.position.x+53,r.position.y+16,198,ItemDB.get_item_name(item.id),15,INK)
		_label(r.position.x+53,r.position.y+35,190,"第 %d 格    ×%d    "%[i+1,item.count]+"★".repeat(clampi(int(item.get("quality",0)),0,3)),13,TEAL)
	if slots.is_empty():
		_center(540,330,544,"带些新鲜水产回来吧。" if tank else "背包里还没有藏品。",18,FADED)
	if pages>1:
		_button("prev",Rect2(555,524,120,40),"上一页",false,page>0)
		_center(677,544,270,"%d / %d"%[page+1,pages],16,FADED)
		_button("next",Rect2(954,524,120,40),"下一页",false,page+1<pages)

func _draw_sign() -> void:
	var active:=String(station.get("sign","radish"))
	_center(25,136,472,"木牌预览",23,HONEY)
	_sprite(ArtDB.get_prop_texture("farm_sign"),257,328,5)
	_sprite(ArtDB.get_item_icon(active),257,302,4)
	_center(25,507,472,ItemDB.get_item_name(active),21,PAPER)
	_center(25,556,472,"用图标标记田块、木箱和收集点。",16,MINT)
	_label(548,120,508,"挑一个标记",23,INK)
	for i in SIGNS.size():
		var id:String=SIGNS[i]
		var box:=Rect2(545+89*(i%6),175+92*(i/6),84,86)
		var key:="sign/"+id
		_regions[key]=box
		_panel(box,TEAL if active==id else Color("#efc282") if _hover==key else Color("#f7dead"),LINES)
		_sprite(ArtDB.get_item_icon(id),box.get_center().x,box.position.y+33,2)
		_center(box.position.x,box.position.y+68,84,ItemDB.get_item_name(id),13,PAPER if active==id else INK)

func _draw_style() -> void:
	_center(26,130,467,"窗前的家",22,HONEY)
	draw_texture_rect(world.farmhouse.room_tex(),Rect2(42,157,438,414),false)
	_center(23,585,477,"永久样册   ·   可随时重新搭配",15,MINT)
	for kind in ["wall","floor"]:
		var wall:bool=kind=="wall"
		var y:=122 if wall else 353
		var names:=Room.WALLS if wall else Room.FLOORS
		var colors:=Room.PAINT if wall else Room.BOARDS
		_label(551,y,430,"选择墙纸" if wall else "选择地板",21,INK)
		var chosen:=int(world.interior_data.style.get(kind,0))
		for i in 4:
			var r:=Rect2(549+(i%2)*264,y+34+(i/2)*80,253,71)
			_button(kind+"/"+str(i),r,"",i==chosen)
			_panel(Rect2(r.position+Vector2(12,12),Vector2(53,47)),colors[i],HONEY)
			for k in 4:
				var off:Vector2=r.position+Vector2(15,15)+Vector2(0 if not wall else 11*k,10*k if not wall else 0)
				draw_rect(Rect2(off,Vector2(2,41) if wall else Vector2(47,2)),colors[i].darkened(0.16))
			_label(r.position.x+85,r.get_center().y,159,names[i]+("  ✓" if i==chosen else ""),17,PAPER)

func _draw_captain() -> void:
	var captain:=world.harbor
	var lines:=captain.sayings()
	_panel(Rect2(30,86,461,225),Color("#2e4a60"),EDGE)
	for i in 12:
		draw_rect(Rect2(32,88+i*13,457,13),Color("#334464").lerp(Color("#f9b575"),float(i)/11))
	for i in 24:
		draw_rect(Rect2(40+i*83%413+roundf(sin(t+i)*3),248+i*29%55,13+i%12,2),Color("#91e1cd66"))
	preload("res://scenes/ui/voyage_art.gd").boat(self,Vector2(108,278),t,true,world.voyage.golden_sail())
	captain.paint(self,Vector2(265,299),t,5.0)
	_label(45,343,419,"老潮",24,HONEY)
	_label(242,344,227,"第 %d 次相遇"%captain.meetings,15,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var speech:String=lines[captain.page%lines.size()]
	for i in ceili(speech.length()/22.0):
		_label(47,390+31*i,425,speech.substr(i*22,22),18,PAPER)
	_button("talk",Rect2(45,525,196,51),"再聊两句",true)
	if world.voyage.golden_sail() and not captain.model_claimed:
		_button("model",Rect2(253,525,212,51),"领金帆船模")
	else:
		_label(255,550,213,"靠岸  07:50 – 08:30",15,HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
	_label(550,117,480,"商团的每周委托",24,INK)
	_label(552,157,513,"第 %d 周  ·  第 %d 天换新单  ·  每单限交一次"%[captain.week+1,captain.week*7+8],16,TEAL)
	for i in 2:
		var order:=captain.order_info(i)
		var y:=193+i*181
		var done:bool=order.done
		var held:int=order.held
		_panel(Rect2(547,y,529,165),Color("#f7dfaf"),LINES)
		_sprite(ArtDB.get_item_icon(order.id),601,y+62,3)
		_label(658,y+34,383,order.name,19,INK)
		var quantity:="已交齐 %d 份"%order.need if done else "%d / %d"%[held,order.need]
		_label(658,y+74,390,ItemDB.get_item_name(order.id)+"  "+quantity,16,LEAF if done or held>=order.need else FADED)
		_label(566,y+126,315,order.prize,15,FADED)
		_button("order/%d"%i,Rect2(885,y+103,173,46),"已交付" if done else "交付 ×%d"%order.need if held>=order.need else "尚缺 %d"%[order.need-held],true,not done and held>=order.need)
	_center(536,559,550,"图纸可在 Tab 的「家园装扮」中做成珊瑚彩窗屏风。",14,FADED)
