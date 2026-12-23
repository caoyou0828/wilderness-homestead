extends Node2D
## 舵手只在靠港时出现。订单在每个七日周期的第一天确定，换季也不会临时换货。
const Ship:=preload("res://scenes/world/merchant_ship.gd")
const Art:=preload("res://assets/captain_art.gd")
const PARCELS:=[["wood",5,38,"补一块舷板"],["fiber",5,32,"给缆绳换芯"],["stone",4,32,"压舱石"],["rope",2,44,"捆好邮包"]]
const SPECIAL:={"spring":["surf_clam",3,68,"船上的蛤蜊汤"],"summer":["mackerel",2,97,"给船员加餐"],"autumn":["fall_salmon",2,121,"秋日烟熏鲑"],"winter":["ice_smelt",2,95,"冬汐银鳞"]}
const SEASONS:={"spring":"春风一起，礁缝里全是新壳。低潮去南岸摸花蛤，别扎了手。","summer":"暑天的鱼喜欢躲在深处。涨潮时去外礁看看，金带鲔该来了。","autumn":"秋雨把霞纹鲑送到了瀑布脚下。那里水急，握稳你的竿子。","winter":"海风钻骨，把炉火添旺些。冰晶公鱼可不怕冷，下雪天去试试。"}
const SOURCES:={
	"wood":"用斧头砍树取木，林缘的树枝堆也别漏掉。",
	"fiber":"从草丛里收集干草，沿家园外的小路就能找到。",
	"stone":"沿河拾取碎石，或带上镐头去敲石块。",
	"rope":"每三份干草可搓一根草绳，按 Tab 打开制作。",
	"surf_clam":"退潮时在南岸潮池摸花蛤，也可以在近海沙湾撒网。",
	"mackerel":"清晨去近海沙湾抛竿，遇到成群的鱼影也能撒网。",
	"fall_salmon":"秋雨天去瀑下急潭或内陆湖，挂饵更容易上钩。",
	"ice_smelt":"冬天去河道或内陆湖找找，下雪时它们更活跃。",
}
var world: MainWorld
var week:=-1
var finished:=0
var meetings:=0
var met_day:=0
var page:=0
var model_claimed:=false
var sprites:Array[Texture2D]=[]
var _elapsed:=0.0

func _ready() -> void:
	position=(Vector2(WorldGenerator.Island.DOCK)+Vector2(-0.43,-0.18))*MainWorld.TILE_SIZE
	z_index=4
	hide()
	var painter=Art.new(32,40)
	for i in 4:
		sprites.append(painter.draw_sailor(i%2==1,i>=2))

func reset(info:Dictionary) -> void:
	week=int(info.get("week",-1))
	finished=int(info.get("finished",0))
	meetings=int(info.get("meetings",0))
	met_day=int(info.get("met_day",0))
	model_claimed=bool(info.get("model",false))
	hide()
	_roll_week()

func _roll_week() -> void:
	var current:=maxi(0,(TimeManager.day-1)/7)
	if current!=week:
		finished=0
		week=current

func snapshot() -> Dictionary:
	_roll_week()
	return {"week":week,"finished":finished,"meetings":meetings,"met_day":met_day,"model":model_claimed}

func docked() -> bool:
	if world.generator==null or world.generator.island==null or world.in_interior or world.on_expedition:
		return false
	var minute:=TimeManager.time_of_day*1440.0
	return minute>=Ship.ARRIVE and minute<Ship.DEPART

func nearby() -> bool:
	return docked() and not world.ranch.flying and world.player!=null and position.distance_squared_to(world.player.global_position)<pow(3.1*MainWorld.TILE_SIZE,2)

func aimed(pos:Vector2) -> bool:
	return nearby() and Rect2(position+Vector2(-18,-46),Vector2(36,49)).has_point(pos)

# 站到船头时 E 直接搭话，右键始终按鼠标指向操作。
func can_greet(pos:Vector2, use_nearby:bool) -> bool:
	if not nearby() or world.fishery.pots.has(world.world_to_tile(pos)):
		return false
	return (use_nearby and position.distance_to(world.player.global_position)<=1.65*MainWorld.TILE_SIZE) or aimed(pos)

func greet() -> void:
	if not nearby(): return
	_roll_week()
	page=0
	if met_day!=TimeManager.day:
		meetings+=1
		met_day=TimeManager.day
	EventBus.open_home_book.emit("captain",Vector2i.ZERO,{})

func sayings() -> Array:
	var speech: Array=[]
	if world.voyage.golden_sail():
		speech.append("金帆在雾里也显眼！航线都走熟了，哪天你也带我去兜个风吧。")
	elif world.voyage.trips>0:
		speech.append("你从塔港带回的那盏航灯，隔着半片雾也认得出来。夜里点着吧。")
	elif world.voyage.entries.has("reply"):
		speech.append("海图收到了吧？浅礁别硬闯，两盏灯都点亮再向塔港靠。")
	elif world.voyage.gift<0:
		speech.append("叫我老潮就行。这船只载货。若想自己出海，按 N 给我捎份小礼吧。")
	else:
		speech.append("有你的包裹！等我把货搬完，八点二十再翻翻日志。")
	if TimeManager.is_wet_weather():
		speech.append("今早浪头高，茶都洒了一半。雨停后去海滩走一圈，说不定能拾到瓶中信。")
	if world.voyage.entries.has("home"):
		speech.append("昨晚从海上望见你家窗口的灯了。漂了这么久，总算有地方落脚了。")
	if not world.ranch.herd.is_empty():
		speech.append("昨儿隔着风就听见你家院里热闹。给小家伙们也留点好吃的。")
	speech.append(SEASONS[TimeManager.get_season()])
	speech.append("外海有座火山岛。晴夜站上望云台，偶尔能瞧见山口映红了云。")
	return speech

func orders() -> Array:
	_roll_week()
	return [PARCELS[week%PARCELS.size()],SPECIAL[TimeManager.season_on(week*7+1)]]

func order_info(i:int) -> Dictionary:
	var order:Array=orders()[i]
	var done:bool=(finished & (1<<i))!=0
	var held:=GameManager.count_item(order[0])
	var reward:="tide_plan" if i==0 else "fish_bait"
	var amount:=1 if i==0 else 5
	var prize:=ItemDB.get_item_name(reward)
	if amount>1: prize+=" ×%d"%amount
	return {"id":order[0],"need":order[1],"gold":order[2],"name":order[3],
		"source":SOURCES[order[0]],"done":done,"held":held,"ready":held>=order[1],
		"reward":reward,"amount":amount,"prize":"%d 金  +  "%order[2]+prize}

func port_status() -> String:
	var minute:=TimeManager.time_of_day*1440.0
	if minute<Ship.ARRIVE:
		return "今早 07:50 靠岸，先备好货物吧。"
	if minute<Ship.DEPART:
		return "老潮已到栈桥，08:30 离港。"
	if (TimeManager.day%7)==0:
		return "本周的船已离港，明早换新单。"
	return "今天已离港，明早 07:50 再见。"

func action(key:String) -> String:
	if not nearby(): return "商船已经离港。"
	if key=="talk":
		page=(page+1)%sayings().size()
		return ""
	if key=="model":
		if model_claimed or not world.voyage.golden_sail(): return ""
		model_claimed=true
		var over:=GameManager.bag.add_or_drop("golden_model",1)
		EventBus.inventory_changed.emit()
		return "金帆船模留在你脚边。" if over else "收到了金帆船模。"
	if key not in ["order/0","order/1"]: return ""
	var i:=int(key.get_slice("/",1))
	var order:=order_info(i)
	if order.done: return "这份委托已经交过了。"
	if not GameManager.remove_item(order.id,order.need): return "背包里的物资还不够。"
	finished |= 1<<i
	GameManager.add_gold(order.gold)
	var left:=GameManager.bag.add_or_drop(order.reward,order.amount)
	EventBus.inventory_changed.emit()
	SfxManager.play("intro_chime")
	return "已付 %d 金。物品%s。"%[order.gold,"放在脚边" if left else "已装进背包"]

func tick(dt:float) -> void:
	visible=docked() and world.player!=null and world.player.global_position.distance_squared_to(position)<2000*2000
	if visible:
		_elapsed+=dt
		queue_redraw()

func paint(c:CanvasItem, foot:Vector2, t:float, zoom:float) -> void:
	var sip:=fmod(t,5.0)>3.9
	var frame:=int(fmod(t,3.4)>3.22)+int(sip)*2
	c.draw_texture_rect(sprites[frame],Rect2(foot-Vector2(16,38)*zoom,Vector2(32,40)*zoom),false)
	for i in 3:
		var a:=fposmod(i*0.32+t*0.55,1.0)
		var p:=foot+Vector2(4+roundf(sin(a*5+t)*1.6),-17-int(sip)*5-floorf(8*a))*zoom
		c.draw_rect(Rect2(p,Vector2(1.5,1.2)*zoom),Color(1,0.94,0.86,(1-a)*0.82))

func _draw() -> void:
	paint(self,Vector2.ZERO,_elapsed,1.2)
	var label:="老潮  E" if nearby() else "老潮"
	draw_rect(Rect2(-23,-64,46,16),Color("#352339eb"))
	draw_string(ThemeDB.fallback_font,Vector2(-23,-52),label,HORIZONTAL_ALIGNMENT_CENTER,46,11,Color("#ffdb8c"))
