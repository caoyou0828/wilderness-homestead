extends Control
## 钓鱼的节拍和纪录牌共用一块 HUD 空间，避免遮住鱼漂。UI 动画不取用世界随机流。
const INK:=Color("#351f35")
const SEA:=Color("#214856")
const GOLD:=Color("#ffcb69")
const MINT:=Color("#85f0cc")
const PAPER:=Color("#ffefca")
var record:={}
var age:=0.0
var was_active:=false
var clock:=0.0

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	EventBus.fish_record.connect(_highlight)
	EventBus.world_ready.connect(func(): record.clear(); queue_redraw())

func _highlight(id:String,mm:int,first:bool,crown:bool) -> void:
	record={"id":id,"mm":mm,"first":first,"crown":crown}
	age=0.0
	SfxManager.play("intro_chime",0.02,-4.0)
	queue_redraw()

func _process(dt:float) -> void:
	var p=GameManager.player_node
	var active:bool=is_instance_valid(p) and p.fishing.state=="tug"
	if not visible or not GameManager.in_game or TimeManager.paused or GameManager.ui_modal_open:
		return
	if active or not record.is_empty():
		clock+=dt
		if not active:
			age+=dt
			if age>3.45: record.clear()
		queue_redraw()
	elif was_active:
		queue_redraw()
	was_active=active

func _label(at:Vector2,txt:String,px:int,col:Color) -> void:
	draw_string(get_theme_default_font(),at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _panel(box:Rect2) -> void:
	draw_rect(box.grow(4),Color("#2514258c"))
	draw_rect(box.grow(2),INK)
	draw_rect(box,GOLD)
	draw_rect(box.grow(-2),SEA)
	draw_rect(box.grow(-6),Color("#284e5a"))
	for x in [box.position.x,box.end.x-5]:
		for y in [box.position.y,box.end.y-5]:
			draw_rect(Rect2(x,y,5,5),INK)
			draw_rect(Rect2(x+1,y+1,3,3),PAPER)

func _draw() -> void:
	var p=GameManager.player_node
	if not is_instance_valid(p): return
	var fish=p.fishing
	if fish.state=="tug":
		draw_set_transform(Vector2(floorf(size.x*0.5)-211,42))
		_panel(Rect2(0,0,422,118))
		draw_texture_rect(ArtDB.get_item_icon(fish.catch_id),Rect2(12,10,40,40),false)
		_label(Vector2(60,34),"拉锯   ·   "+ItemDB.get_item_name(fish.catch_id),18,PAPER)
		_label(Vector2(295,34),"命中  %d / 2"%mini(2,fish.beats.count(1)),16,MINT)
		draw_rect(Rect2(24,54,374,23),INK)
		var scale_x:float=368.0/float(fish.TUG_TIME)
		for i in 3:
			var x:float=27+scale_x*fish.BEATS[i]
			var end:float=fish.BEATS[i]+fish.window
			var hit:bool=fish.beats[i]==1
			var missed:bool=not hit and (fish.beats[i]!=0 or fish._timer>end)
			var bright:bool=absf(fish._timer-fish.BEATS[i])<=fish.window
			var col:=MINT if hit else Color("#bb5c4f") if missed else GOLD if bright else Color("#428d87")
			draw_rect(Rect2(x-fish.window*scale_x,57,2*fish.window*scale_x,17),col)
			_label(Vector2(x-5,71),"✓" if hit else "×" if missed else str(i+1),14,INK if bright or hit else Color.WHITE)
		var marker:=Vector2(27+roundf(fish._timer*scale_x),49)
		draw_rect(Rect2(marker-Vector2(2,0),Vector2(5,33)),INK)
		draw_rect(Rect2(marker,Vector2(2,33)),GOLD)
		for i in 5:
			draw_rect(Rect2(marker+Vector2(i-4,i),Vector2(10-i*2,1)),GOLD)
		_label(Vector2(47,102),"亮区里点左键 / 空格，每个区域限一次",15,PAPER)
	elif not record.is_empty():
		var dy:=roundf(24.0-94*pow(1-smoothstep(0,0.24,age),2)-108*smoothstep(3.05,3.45,age))
		draw_set_transform(Vector2(floorf(size.x*0.5)-162,dy))
		_panel(Rect2(0,0,324,82))
		draw_rect(Rect2(14,12,58,57),INK)
		draw_rect(Rect2(16,14,54,53),Color("#509991"))
		draw_texture_rect(ArtDB.get_item_icon(record.id),Rect2(19,17,48,48),false)
		if record.crown:
			_crown(Vector2(88,18))
			_label(Vector2(121,34),"皇冠尺寸",18,GOLD)
		else:
			_label(Vector2(88,34),"发现新水产" if record.first else "刷新体长纪录",18,GOLD)
		_label(Vector2(88,62),"%s   %.1f cm"%[ItemDB.get_item_name(record.id),record.mm/10.0],17,PAPER)
		_label(Vector2(273,32),"[L]",13,MINT)
		for i in 44:
			var k:=(age-0.12-float(i%7)*0.065)*0.53
			if k<=0 or k>=1: continue
			var dir:=1 if i%2==1 else -1
			var extent:=165+int(k*(44+posmod(i*31,131))+sin(i*2.3+k*12)*5)
			var pos:=Vector2(162+dir*extent,63-(72+posmod(i*79,173))*k+322*k*k).round()
			var col:Color=[MINT,GOLD,Color("#f78876"),PAPER,Color("#8dc9ff")][i%5]
			var alpha:=1-smoothstep(.51,1,k)
			if i%4==0:
				var span:=roundf(4+2*cos(i+k*21))
				draw_rect(Rect2(pos-Vector2(1,span),Vector2(3,2*span+1)),Color(col,alpha))
				draw_rect(Rect2(pos-Vector2(span,1),Vector2(2*span+1,3)),Color(col,alpha))
				draw_rect(Rect2(pos-Vector2.ONE,Vector2(3,3)),Color(PAPER,alpha))
			else:
				var chip:=Vector2(3+absf(cos(i+k*20))*4,3+i%4).round()
				draw_rect(Rect2(pos+Vector2(1,2),chip),Color(INK,alpha*.63))
				draw_rect(Rect2(pos,chip),Color(col,alpha))

func _crown(at:Vector2) -> void:
	for side in [-1,0,1]:
		var point:=at+Vector2(12+side*10,0 if side==0 else 3)
		for j in 4:
			draw_rect(Rect2(point+Vector2(-j-1,j*2),Vector2(3+j*2,2)),GOLD)
		draw_rect(Rect2(point-Vector2(1,2),Vector2(3,3)),PAPER)
	draw_rect(Rect2(at+Vector2(1,8),Vector2(23,7)),Color("#df813f"))
	draw_rect(Rect2(at+Vector2(1,8),Vector2(23,3)),GOLD)
	draw_rect(Rect2(at+Vector2(1,15),Vector2(23,2)),GOLD)
	draw_rect(Rect2(at+Vector2(10,9),Vector2(5,5)),MINT)
