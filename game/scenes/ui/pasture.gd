extends "res://scenes/ui/book_base.gd"
var farm
var mode := "guide"
var home := ""
var choice := ""
var page := 0
var confirm := ""
var trading := false
var goods_page := 0
const TABS := {"guide":"动物图鉴","team":"口哨指令","stock":"我的牧场","home":"建筑管理","shop":"商队交易"}
const TIPS := {
	"hen":"每天产蛋，适合刚起步的农场。","duck":"禽舍须紧邻水面。放牧时让周围五格水稻加速 15%。",
	"goose":"夜间有敌人靠近时鸣叫示警。","cow":"每天两份浓厚厩肥。牛奶可用乳品桶做黄油和奶酪。",
	"sheep":"每三天产一至两份羊毛，可做冬衣。","pig":"晴天放牧找松露，日产浓厚厩肥。可投喂腐烂果蔬。",
	"goat":"靠近野山羊按 F，用套绳和生菜、食盐或盐砖牵回。","bunny":"在野兔洞旁放活捕笼加萝卜诱捕，再安置到兔笼。",
	"silkie":"草原找巢按 F 捡蛋，带去禽舍孵化。","dog":"随行时追堵猎物、叼回肉皮。留家时守卫畜舍。",
	"cat":"只留家。八格内室外木箱与畜舍减缓腐败 25%，每日可抚摸。",
	"badger":"随行时探查十格矿脉与岩蟹，留家时清理杂草碎石。",
	"owl":"林间拾蛋孵化。随行照明、标敌和拾取六格内物品。",
	"ox":"给草原野牛喂麦穗或干草。装铁犁后骑行按住 T 翻三格土。",
	"horse":"草原按 C 慢走接近，按 F 喂食。可以骑射和冲刺。",
	"falcon":"中央云巅山顶拾蛋孵四天，再喂肉三天。R 起降，空中不能作业。",
	"wild_rabbit":"受惊会逃回最近兔洞。须在洞口旁放活捕笼并加萝卜，远离等它靠近落网。",
	"pheasant":"受惊滑翔，挨打掉羽毛。草原与水岸的鸟巢可拾蛋。",
	"bison":"喂干草或小麦驯成驮牛。受击会激怒附近同伴，侧闪避开冲撞。",
	"wolf":"夜间结伴扑咬，带猎犬可分担攻击。","deer":"按住 C 慢走，或让猎犬追堵。",
	"oak_boar":"用土豆与套绳牵回。不带套绳时可抱幼崽，注意母猪反击。",
	"bee":"仅在野生蜂巢附近出现（最多8只），攻击或采蜜会激怒整巢蜂群。打破蜂巢可得蜂蜜和蜂后。","spider":"蛛网减速，毒咬持续伤血。",
	"beetle":"见光或受伤三秒后钻地消失。","wild_goat":"套绳加生菜或盐砖可牵回，注意躲开顶撞。",
	"crab":"伪装成矿脉，正面减伤。矿镐伤害翻倍，岩獾可识破。",
	"bat":"飞跃障碍并吸血。火把、灯光或蒜香烤肉能克制。"
}

func open_modal(r, tab: String, key: String) -> void:
	farm = r
	trading = tab=="shop"
	home = key
	farm.message = ""
	switch(tab)
	show()
	GameManager.ui_modal_open = true

func switch(tab: String) -> void:
	mode = tab
	page = 0
	goods_page = 0
	choice = ""
	confirm = ""
	queue_redraw()

func entries() -> Array:
	var ids := []
	if mode=="home":
		return farm.yards.keys()
	if mode in ["guide","shop"]:
		for id in ItemDB.animals:
			if mode=="guide" or ItemDB.animals[id].price>0:
				ids.append(id)
	else:
		for uid in farm.herd:
			var stock: bool = not ItemDB.animals[farm.herd[uid].id].home in ["kennel","stable"]
			if stock==(mode=="stock"):
				ids.append(uid)
	return ids

func button(key: String, x: int, y: int, width: int, title: String, active := true, on := false) -> void:
	var r := Rect2(x,y,width,35)
	if active:
		_regions[key] = r
	_panel(r,LEAF if on else (EDGE if active else Color("#887569")),HONEY if _hover==key or on else Color("#b67844"))
	_center(x,y+17,width,title,15,PAPER)

func _draw() -> void:
	if farm==null:
		return
	_book_frame()
	_sprite(ArtDB.animals.hen0,49,37,1)
	_label(84,38,240,"牧场与野外手册",23,PAPER)
	_label(373,38,600,"持有 %d 金      F 野外互动      V 口哨      R 上下骑      Esc 关闭"%GameManager.gold,16,HONEY)
	var x := 22
	for tab in TABS:
		button("tab/"+tab,x,74,208,TABS[tab],tab!="shop" or trading,tab==mode)
		x += 217
	var ids := entries()
	_panel(Rect2(16,120,360,495),DARK,EDGE)
	_panel(Rect2(385,120,718,495),PAPER,HONEY)
	if mode=="home" and choice=="" and ids.has(home):
		choice = home
		page = ids.find(home)/8
	if page*8>=ids.size():
		page = maxi(0,(ids.size()-1)/8)
	if not ids.has(choice) and not ids.is_empty():
		choice = ids[page*8]
	for i in range(page*8,mini(ids.size(),page*8+8)):
		var uid: String = ids[i]
		var y := 131+53*(i%8)
		var k := "pick/"+uid
		_regions[k] = Rect2(25,y,342,49)
		_panel(_regions[k],LEAF if uid==choice else Color("#693932"),HONEY if k==_hover or uid==choice else EDGE)
		var name_text := ""
		var note := ""
		if mode=="home":
			var id: String = farm.yards[uid].id
			_sprite(ArtDB.get_item_icon(id),55,y+24,2)
			name_text = ItemDB.get_item_name(id)
			note = uid
		else:
			var personal := mode in ["team","stock"]
			var id: String = farm.herd[uid].id if personal else uid
			var c: Dictionary = ItemDB.animals[id]
			_sprite(ArtDB.animals[id+"0"],55,y+22,1)
			name_text = c.name
			if personal:
				var a: Dictionary = farm.herd[uid]
				name_text += "  #"+uid.substr(1)
				note = status(a)
			elif mode=="shop":
				note = "%d 金"%c.price
			else:
				note = group(c)
		_label(88,y+24,176,name_text,16,PAPER)
		_label(235,y+24,119,note,14,HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
	button("prev",28,566,92,"上一页",page>0)
	button("next",261,566,100,"下一页",(page+1)*8<ids.size())
	_center(120,583,140,"%d / %d"%[page+1,maxi(1,ceili(ids.size()/8.0))],15,HONEY)
	if ids.is_empty():
		_label(420,190,640,"还没有记录。先按 Tab 制作畜舍，再去家园货摊购买动物。",18,INK)
		_label(420,247,640,"也可以先建兔笼，在野外野兔洞旁放活捕笼加萝卜，远离诱捕野兔。",16,LEAF)
		_label(420,290,630,"猎犬和猫住伙伴小屋，坐骑住兽厩。野外按 F 可以投喂或捡蛋。",16,LEAF)
	elif mode=="home":
		draw_yard(choice)
	else:
		var a: Dictionary = farm.herd[choice] if mode in ["team","stock"] else {}
		draw_animal(ItemDB.animals[choice if a.is_empty() else a.id],a)
	draw_rect(Rect2(405,556,676,2),Color("#d7ae74"))
	var hint: String = farm.message if farm.message!="" else "按 Tab 制作建筑与工具。靠近货摊打开商队，靠近畜舍按 E 管理。"
	_label(412,584,670,hint,15,FADED)

func group(c: Dictionary) -> String:
	return {"stock":"家畜","helper":"伙伴","mount":"坐骑","hostile":"敌对","neutral":"中立","timid":"胆小"}[c.category]

func status(a: Dictionary) -> String:
	if a.injury>0:
		return "休养中" if a.id not in farm.ACCESSORIES else "力竭"
	if a.state=="TAMING":
		return ("孵化 " if a.egg else "驯化 ")+"%d/%d"%[a.progress,a.days]
	if a.age<3:
		return "成长 %d/3"%a.age
	if a.uid==farm.riding:
		return "骑乘中"
	if a.home in farm.yards and farm.yards[a.home].id=="kennel":
		return farm.MODES[a.mode]
	return "已投喂" if a.treat!="" else ("吃饱" if a.fed else "待喂")

func draw_animal(c: Dictionary, a: Dictionary) -> void:
	_sprite(ArtDB.animals[c.animal_id+"0"],482,190,3)
	_label(566,161,492,c.name+"     "+group(c),23,INK)
	var zone: String = {"grassland":"草原","deep_forest":"森林","rocky_mine":"矿区","":"农场"}[c.zone]
	var note: String = zone+"   "+{"all":"全天","day":"白天","night":"黄昏及夜间","":""}[c.period]
	if c.home!="":
		note += "   住处  "+ItemDB.get_item_name(c.home)
	if not a.is_empty():
		note = "编号 "+a.uid+"     "+status(a)+"     生命 %d / %d    家在 "%[a.hp,c.hp]+a.home
	_label(566,201,500,note,16,FADED)
	_label(414,249,670,TIPS.get(c.animal_id,""),16,LEAF)
	var food := "偏好  "+KitchenRules.names(c.preferred) if not c.preferred.is_empty() else "野外生物"
	_label(414,287,666,food,16,INK)
	if a.is_empty():
		if c.home!="":
			var details := "即时入住" if c.days==0 else "驯养或孵化 %d 天"%c.days
			if c.category=="stock":
				details += "     日耗 %s 份干草"%str(c.feed)
			if c.manure!="":
				details += "     每份粪肥 +%d 地力"%ItemDB.get_item(c.manure).fertility_bonus
			_label(414,332,665,details,16,INK)
		if c.zone!="":
			_label(414,370,663,"生命 %d     攻击 %d     速度 %.1f 格/秒     警戒 %d 格"%[c.hp,c.power,c.speed,c.alert],16,INK)
		var output := []
		for product in c.produce:
			output.append(ItemDB.get_item_name(product.get_slice(":",0))+" / "+product.get_slice(":",1)+" 天")
		_label(414,410,660,"产物    "+"      ".join(output) if output.size() else "靠近按 F 互动，按住 C 慢走。",16,INK)
		var loot := []
		for part in c.drops:
			loot.append(part.get_slice(":",0))
		if loot.size():
			_label(414,448,660,"可取得    "+KitchenRules.names(loot),16,FADED)
		if mode=="shop":
			button("buy",418,492,300,"购买 "+c.name+"   %d 金"%c.price,true,true)
			_label(731,501,345,"切换到我的牧场可出售成年家畜",15,FADED)
		elif c.price>0:
			_label(414,510,660,"商队价格    %d 金"%c.price,16,LEAF)
		return
	var near: bool = farm.is_near_animal(a, 6.0)
	if not a.egg:
		var x := 414
		for food_id in c.preferred:
			button("feed/"+food_id,x,312,160,"喂"+ItemDB.get_item_name(food_id)+" ×%d"%GameManager.count_item(food_id),near and GameManager.count_item(food_id)>0 and a.treat=="")
			x += 166
	if a.injury>0:
		button("heal",415,367,262,"使用止血绷带",near)
		_label(690,384,380,"自然休养还需 %d 天，绷带可立即治愈。"%a.injury,15,FADED)
	if a.state=="TAMING":
		_label(414,421,657,"每天需手动投喂偏好食物一次，漏喂暂停进度；孵蛋不需要饲料。",16,LEAF)
	elif mode=="team" and a.injury<=0:
		if c.category=="mount":
			button("ride",415,365,160,"下骑" if farm.riding==a.uid else "召唤并骑乘")
			button("bag",584,365,155,"打开驮包",near and a.bag.size()>0)
			var gear: Array = [a.id+"_saddle"]+farm.ACCESSORIES[a.id]
			for i in gear.size():
				var fitted: bool = bool(a.get("saddle", false)) if i==0 else String(a.get("gear", ""))==gear[i]
				button("gear/"+gear[i],414+i*219,412,210,("已装 " if fitted else "装配 ")+ItemDB.get_item_name(gear[i]),not fitted and near,fitted)
			_label(414,475,654,"耐力 %d%%     驮包 %d 格     短按 R 上下骑 · 长按 R 选坐骑 · V 驮包"%[a.energy,a.bag.size()],15,FADED)
		elif a.id=="cat":
			button("pet",415,370,166,"抚摸狸花猫",near)
		else:
			var x := 415
			for m in farm.MODES:
				button("command/"+m,x,370,176,farm.MODES[m],true,a.mode==m)
				x += 186
	elif mode=="stock" and a.age>=3 and a.state=="DOMESTICATED":
		if trading:
			button("coin",415,380,208,"换 %d 金"%roundi(maxi(c.price,100)*0.6))
			button("meat",632,380,232,"换肉皮并送回畜舍")
		elif near:
			button("butcher",415,380,210,"持斧处理成年牲畜")
		if confirm in ["butcher","meat","coin"]:
			button("yes",415,431,224,"确认永久移除这只动物")
			button("cancel",651,431,135,"取消")
	if confirm=="dismiss":
		button("yes",414,505,250,"确认放生并永久移除",true,true)
		button("cancel",674,505,120,"取消")
	else:
		button("visit/"+a.home,414,505,185,"查看所在建筑",true,true)
		button("move",609,505,150,"迁至空舍",farm.find_other_home(a.uid)!="")
		button("dismiss",769,505,150,"放生/遣散",true)
		if not near:
			_label(928,523,170,"靠近可投喂装备",14,FADED)

func draw_yard(k: String) -> void:
	var y: Dictionary = farm.yards[k]
	var near: bool = farm.close_to(k)
	_sprite(ArtDB.animals["prop/"+y.id],468,181,2)
	_label(530,152,540,"%s    (%s)"%[ItemDB.get_item_name(y.id),k],21,INK)
	_label(530,185,550,ItemDB.get_item(y.id).desc,14,FADED)
	_label(530,214,550,("可操作" if near else "距离太远，仅可查看")+"    存草 %s    饲养 %d/%d"%[y.feed,farm.occupancy(k),farm.CAP.get(y.id,0)],15,LEAF)
	if y.id in ["coop","barn","pigpen","hutch","silo"]:
		button("hay",414,245,130,"添草 ×10",near)
		button("take",553,245,130,"取回干草",near)
		if y.id!="silo":
			button("graze",692,245,155,"放牧开" if y.pasture else "放牧关",near,y.pasture)
			button("breed",856,245,165,"添崽开" if y.auto else "添崽关",near,y.auto)
		_label(415,303,650,"晴天放牧免费吃草，冬天和雨雪天需干草。投喂偏好物可提升品质。",15,FADED)
	if y.id=="trap":
		if farm.trap_has_bunny(k):
			button("collect",420,268,315,"已捕获野兔！点击收入背包",near,true)
		elif y.bait:
			button("bait",420,268,345,"已放%s，远离6格等待野兔靠近…"%ItemDB.get_item_name(String(y.get("bait_item","carrot"))),false)
		else:
			button("bait",420,268,315,"放入萝卜（胡萝卜/白萝卜/生萝卜）",near)
	var x := 413
	if y.id=="pigpen":
		button("rot",415,329,258,"沤制手持作物（已放 %d）"%y.rot,near)
		x = 686
	for item in farm.EGGS:
		if ItemDB.animals[farm.EGGS[item]].home==y.id:
			button("hatch/"+item,x,329,202,"安置 "+ItemDB.get_item_name(item)+" ×%d"%GameManager.count_item(item),near and GameManager.count_item(item)>0)
			x += 210
	if y.id in ["kennel","stable","collector","trough","hive"]:
		_label(415,283,640,"伙伴、坐骑的投喂与指令在口哨页。自动设施服务范围为十格。",15,FADED)
	_label(415,397,380,"待取物资    %d 组"%y.goods.size(),18,INK)
	for i in range(goods_page*6,mini(goods_page*6+6,y.goods.size())):
		var slot: Dictionary = y.goods[i]
		var column := 415+(i%3)*221
		var row := 437+((i%6)/3)*39
		_sprite(ArtDB.get_item_icon(slot.id),column+16,row,1)
		_label(column+35,row,183,"%s %s ×%d"%[ItemDB.get_item_name(slot.id),SoilRules.quality_name(slot.quality) if slot.quality else "",slot.count],14,INK)
	button("collect",415,507,184,"全部收取",near and not y.goods.is_empty(),true)
	if y.goods.size()>6:
		button("goods",612,507,131,"下一批")
	button("roster",817,507,239,"查看动物",farm.CAP.has(y.id))

func _activate(key: String) -> void:
	var cmd := key.get_slice("/",0)
	var arg := key.get_slice("/",1)
	farm.message = ""
	var a: Dictionary = farm.herd.get(choice,{})
	var y: Dictionary = farm.yards.get(choice,{})
	if not cmd in ["butcher","meat","coin","dismiss","yes"]:
		confirm = ""
	match cmd:
		"tab": switch(arg)
		"pick":
			choice = arg
			goods_page = 0
		"next","prev":
			page += 1 if cmd=="next" else -1
			choice = entries()[page*8]
			goods_page = 0
		"visit":
			home = arg
			switch("home")
		"buy":
			if trading:
				farm.buy(choice)
		"roster":
			var k := choice
			switch("team" if y.id in ["kennel","stable"] else "stock")
			for uid in entries():
				if farm.herd[uid].home==k:
					choice = uid
					page = entries().find(uid)/8
					break
		"hay","take": farm.deposit(choice,10 if cmd=="hay" else -1)
		"graze": y.pasture = not y.pasture
		"breed": y.auto = not y.auto
		"goods": goods_page = (goods_page+1)%ceili(y.goods.size()/6.0)
		"collect":
			farm.collect(choice)
			goods_page = 0
		"rot":
			var slot = GameManager.get_selected_item()
			if slot!=null and ItemDB.get_item(slot.id).has("harvest") and ItemDB.get_item(slot.id).category=="food":
				GameManager.consume_slot(GameManager.selected_slot)
				y.rot += 1
			else:
				farm.say("先在快捷栏选中一种可食作物。")
		"bait":
			farm.bait_trap(choice)
		"hatch": farm.hatch(choice,arg)
		"command": farm.command(a,arg)
		"feed": farm.feed(a,arg)
		"pet": farm.pet(a)
		"heal":
			if GameManager.remove_item("bandage"):
				farm.recover(a)
			else:
				farm.say("需要止血绷带。")
		"gear": farm.equip(a,arg)
		"ride":
			if farm.mount(choice):
				close_modal()
		"bag":
			close_modal()
			EventBus.open_chest_requested.emit({"inventory":a.bag,"mount_bag":true})
		"move": farm.relocate(choice)
		"butcher","meat","coin","dismiss": confirm = cmd
		"yes":
			if confirm=="dismiss":
				if farm.dismiss(choice):
					choice = ""
			else:
				var tool = GameManager.get_selected_item()
				if confirm=="butcher" and (tool==null or ItemDB.get_item(tool.id).get("tool_type","")!="axe"):
					farm.say("请先手持斧头。")
				elif confirm=="butcher" or (trading and confirm in ["coin","meat"]):
					if confirm=="butcher":
						GameManager.damage_tool_in_slot(GameManager.selected_slot)
					farm.release(choice,confirm)
					choice = ""
			confirm = ""
	queue_redraw()
