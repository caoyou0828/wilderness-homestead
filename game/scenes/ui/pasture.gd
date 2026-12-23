extends "res://scenes/ui/book_base.gd"
const Attack := preload("res://scenes/entities/wild_attack.gd")
const AttackArt := preload("res://scenes/entities/wild_attack_art.gd")
const ZONES := {"grassland":"草原", "deep_forest":"森林", "rocky_mine":"矿区", "waterside":"淡水岸边", "beach":"沙滩", "":"农场"}
const FILTERS := {"all":"全部", "farm":"家养", "grassland":"草原", "deep_forest":"森林", "rocky_mine":"矿区", "water":"水岸"}
var _habitat := "all"
var _demo_time := 0.0
var _web_demo := false
var _step_frame := -1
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
	"quail":"两天产一枚斑点蛋，四天落羽。斑点蛋可配蜂蜜、食盐做蜜卤鹌鹑蛋。",
	"yak":"每两天产奶，四天剪毛。喜欢玉米、芜菁和盐砖。",
	"hen":"每天产蛋，适合刚起步的农场。","duck":"禽舍须紧邻水面。放牧时让周围五格水稻加速 15%。",
	"goose":"夜间有敌人靠近时鸣叫示警。","cow":"每天两份浓厚厩肥。牛奶可用乳品桶做黄油和奶酪。",
	"sheep":"每三天产一至两份羊毛，可做冬衣。","pig":"晴天放牧找松露，日产浓厚厩肥。可投喂腐烂果蔬。",
	"goat":"靠近野山羊按 F，用套绳和生菜、食盐或盐砖牵回。","bunny":"在野兔洞旁放活捕笼加萝卜诱捕，再安置到兔笼。",
	"silkie":"草原找巢按 F 捡蛋，带去禽舍孵化。","dog":"随行时追堵猎物、叼回肉皮。留家时守卫畜舍。",
	"cat":"只留家。八格内室外木箱与畜舍减缓腐败 25%，每日可抚摸。",
	"badger":"随行时探查十格矿脉与岩蟹，留家时清理杂草碎石。",
	"owl":"林间拾蛋孵化。随行照明、标敌和拾取六格内物品。",
	"ox":"给草原野牛喂麦穗或干草。装铁犁按住 T 翻地，按住 Shift 迎敌挑角。",
	"horse":"草原按 C 慢走接近，按 F 喂食。可以骑射和冲刺。",
	"falcon":"中央云巅山顶拾蛋孵四天，再喂肉三天。R 起降，空中不能作业。",
	"wild_rabbit":"受惊会逃回最近兔洞。须在洞口旁放活捕笼并加萝卜，远离等它靠近落网。",
	"pheasant":"受惊滑翔，挨打掉羽毛。草原与水岸的鸟巢可拾蛋。",
	"bison":"喂干草或小麦驯成驮牛。受击会激怒附近同伴，侧闪避开冲撞。",
	"wolf":"夜间结伴扑咬，带猎犬可分担攻击。","deer":"按住 C 慢走，或让猎犬追堵。",
	"oak_boar":"用土豆与套绳牵回。不带套绳时可抱幼崽，注意母猪反击。",
	"bee":"按 F 采蜜会激怒蜂群，打破野生蜂巢可得蜂蜜和蜂后。","spider":"蛛网减速，毒咬持续伤血。",
	"bear":"柔韧兽皮可在工作台缝成林行短披。受击后会反扑。",
	"otter":"水里会摆尾划水，回到岸上后偶尔抱鱼进食。",
	"lynx":"留意草地边缘的脚印。两张柔韧兽皮与一根草绳可缝成林行短披。",
	"scorpion":"尾钩发亮时向侧面避让。毒腺可制草药回血膏或蜂刺毒矛。",
	"snapper":"壳上的潮纹和苔色能帮助辨认。坚硬岩壳可用来打造重甲。",
	"forest_slime":"溅落只在落地瞬间造成伤害，跳起后及时离开绿圈。",
	"rock_boar":"晶石状的背刺能和森林野猪区分开。注意预留横向闪避空间。",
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
	if tab == "guide" and ItemDB.animals.has(key):
		choice = key
		page = floori(float(entries().find(choice)) / 8.0)
	show()
	GameManager.ui_modal_open = true

func switch(tab: String) -> void:
	_habitat = "all"
	_restart_demo()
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
			if mode == "guide" and _habitat != "all":
				var c: Dictionary = ItemDB.animals[id]
				if _habitat == "water":
					if c.zone not in ["beach", "waterside"]:
						continue
				elif _habitat == "farm":
					if c.category not in ["stock", "mount", "helper"]:
						continue
				elif c.zone != _habitat:
					continue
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
	_label(355,38,620,"持有 %d 金     F 野外互动     指向动物按 V 查阅     R 上下骑     Esc 关闭"%GameManager.gold,16,HONEY)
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
	if mode == "guide":
		var bx := 412
		for key: String in FILTERS:
			button("zone/" + key, bx, 566, 103, FILTERS[key], true, key == _habitat)
			bx += 112
		return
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
	var zone: String = ZONES.get(c.zone,"野外")
	var note: String = zone+"   "+{"all":"全天","day":"白天","night":"黄昏及夜间","":""}[c.period]
	if c.home!="":
		note += "   住处  "+ItemDB.get_item_name(c.home)
	if not a.is_empty():
		note = "编号 "+a.uid+"     "+status(a)+"     生命 %d / %d    家在 "%[a.hp,c.hp]+a.home
	_label(566,201,500,note,16,FADED)
	var ecology: Dictionary = ItemDB.wildlife.get(c.animal_id, {})
	if mode == "guide" and not ecology.is_empty():
		_draw_wild_guide(c, ecology)
		return
	_label(414,249,670,TIPS.get(c.animal_id, ecology.get("note","")),16,LEAF)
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
		if c.animal_id == "ox" and mode == "guide":
			_draw_ox_demo(c.power)
			return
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
	if mode=="team" and c.category=="helper" and a.state=="DOMESTICATED":
		var tier:int=farm.bond_tier(a)
		var points:=int(a.get("bond",0))
		draw_texture(ArtDB.animals["bond/"+str(tier)],Vector2(417,436))
		_label(438,426,629,"默契 · %s   %d / %d    %s"%[["初识","熟悉","亲密"][tier],points,6 if tier==0 else 14,farm.bond_effect(a)],17,LEAF)
		_label(414,459,660,"亲手喂一次喜爱的食物 +2，抚摸狸花猫 +1。达到 6、14 点时提升能力。",15,FADED)
	if confirm=="dismiss":
		button("yes",414,505,250,"确认放生并永久移除",true,true)
		button("cancel",674,505,120,"取消")
	else:
		button("visit/"+a.home,414,505,185,"查看所在建筑",true,true)
		button("move",609,505,150,"迁至空舍",farm.find_other_home(a.uid)!="")
		button("dismiss",769,505,150,"放生/遣散",true)
		if not near:
			_label(928,523,170,"靠近可投喂装备",14,FADED)

func _sprite_fit(tex: Texture2D, cx: int, cy: int, max_w: float, max_h: float) -> void:
	if tex == null:
		return
	var s := tex.get_size()
	var scale := minf(max_w / maxf(1.0, s.x), max_h / maxf(1.0, s.y))
	if scale >= 1.0:
		scale = floorf(scale)
	var draw_sz := (s * scale).round()
	draw_texture_rect(tex, Rect2(Vector2(cx, cy) - draw_sz * 0.5, draw_sz), false)

func draw_yard(k: String) -> void:
	var y: Dictionary = farm.yards[k]
	var near: bool = farm.close_to(k)
	_sprite_fit(ArtDB.get_prop_texture(y.id), 468, 181, 108.0, 82.0)
	_label(530,152,540,"%s    (%s)"%[ItemDB.get_item_name(y.id),k],21,INK)
	_label(530,185,550,ItemDB.get_item(y.id).desc,14,FADED)
	var slot_cap: int = int(farm.FEED_SLOTS_TROUGH) if y.id == "trough" else (int(farm.FEED_SLOTS_ENCLOSURE) if y.id in farm.ENCLOSURE_IDS else 0)
	var status_line := ("可操作" if near else "距离太远，仅可查看")+"    存草 %.1f    饲养 %d/%d"%[float(y.feed),farm.occupancy(k),farm.CAP.get(y.id,0)]
	if slot_cap > 0:
		status_line += "    饲料槽 %d/%d 格" % [farm.feed_slot_used(k), slot_cap]
	_label(530,214,550,status_line,15,LEAF)
	if y.id in ["coop","barn","pigpen","hutch","silo"]:
		button("hay",414,245,112,"添草 ×10",near)
		button("take",534,245,112,"取回干草",near)
		if y.id!="silo":
			button("graze",654,245,118,"放牧开" if y.pasture else "放牧关",near,y.pasture)
			button("breed",780,245,118,"添崽开" if y.auto else "添崽关",near,y.auto)
			button("feedbox",906,245,176,"饲料槽 (%d/%d)" % [farm.feed_slot_used(k), slot_cap],near,true)
		_label(415,296,660,"放入饲料槽的食物（动物爱吃的与不吃的都能放）每天会自动进食；晴天放牧免费吃草。",14,FADED)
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
		if slot_cap > 0:
			button("feedbox",414,245,230,"打开饲料槽 (%d/%d)" % [farm.feed_slot_used(k), slot_cap],near,true)
			_label(656,262,425,"放入任意物品，动物每天自动吃掉喜爱的食物与干草。",14,FADED)
		else:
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
		"zone":
			_habitat = arg
			page = 0
			choice = ""
			_restart_demo()
		"demo":
			_demo_time = 0.0
		"web":
			_web_demo = not _web_demo
			_demo_time = 0.0
		"tab": switch(arg)
		"pick":
			_restart_demo()
			choice = arg
			goods_page = 0
		"next","prev":
			_restart_demo()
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
		"feedbox":
			var target_k := choice
			close_modal()
			farm.open_feed_trough(target_k)
			return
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


func _restart_demo() -> void:
	_demo_time = 0.0
	_web_demo = false
	_step_frame = -1

func _process(delta: float) -> void:
	if not visible or mode != "guide" or (choice != "ox" and not ItemDB.wildlife.has(choice)):
		return
	_demo_time += delta
	var frame := floori(_demo_time * 24.0)
	if frame != _step_frame:
		_step_frame = frame
		queue_redraw()

func _draw_ox_demo(power: int) -> void:
	# 与骑乘挑角的三段时间对应，图鉴用三分之一速度展示抬角的伤害窗口。
	var t := fposmod(_demo_time / 3.0, 0.76)
	var phase := "windup" if t < 0.13 else ("strike" if t < 0.25 else "recover")
	var u := t / 0.13 if phase == "windup" else ((t - 0.13) / 0.12 if phase == "strike" else minf(1.0, (t - 0.25) / 0.17))
	var frame := AttackArt.pose(phase, u)
	_panel(Rect2(410,376,268,171),Color("#465134"),EDGE)
	_label(424,401,240,"冲刺挑角  ·  慢放",15,HONEY)
	var x := 502 + roundi(61.0 * smoothstep(0.07, 0.24, t))
	draw_line(Vector2(432,516), Vector2(654,516), Color("#899158"),3)
	_sprite(ArtDB.animals["strike/ox/%d" % frame], x, 468, 2)
	if phase == "strike":
		draw_arc(Vector2(x + 21,487), 34.0, 0.3 - 1.5 * u, 1.27 - 1.5 * u, 14, HONEY, 4)
	_label(699,407,370,"挑角伤害  %d" % power,20,INK)
	_label(699,449,370,"骑乘时按住 Shift 朝野猪或敌人冲刺。",16,INK)
	_label(699,480,370,"压头后保持直行，抬角时命中正前方。",16,LEAF)
	button("demo",699,506,134,"重新演示",true,true)

func _draw_wild_guide(c: Dictionary, info: Dictionary) -> void:
	var id: String = c.animal_id
	var size_hint := "独居" if info.max == 1 else "每群 %d–%d 只" % [info.min, info.max]
	var delay := "次日" if info.days == 1 else "%d–%d 天" % [info.days, int(info.days) + 1]
	var season_note := ""
	for key: String in ["spring", "summer", "autumn", "winter"]:
		if info.has(key):
			var season_name: String = {"spring":"春", "summer":"夏", "autumn":"秋", "winter":"冬"}[key]
			season_note += "    " + season_name + ("季蛰伏" if info[key] == 0 else "季较少" if info[key] < 1 else "季多见")
	_label(414,240,662,info.note,16,LEAF)
	_label(414,275,664,"生命 %d     攻击 %d     移速 %.1f 格/秒     警戒 %d 格" % [c.hp,c.power,c.speed,c.alert],16,INK)
	_label(414,307,665,"%s     补充时间 %s%s" % [size_hint, delay, season_note],16,FADED)
	var detail := String(TIPS.get(id, ""))
	if not c.preferred.is_empty():
		detail = "偏好  " + KitchenRules.names(c.preferred)
		if id in ["oak_boar", "wild_goat"]:
			detail += "     需套绳"
		if c.days > 0:
			detail += "     驯养 %d 天" % c.days
		if c.price > 0:
			detail += "     商队 %d 金" % c.price
	elif detail.is_empty():
		detail = "夜间出行请留意周围动静。" if c.period == "night" else "按住 C 潜行可以减少对胆小动物的惊扰。"
	_label(414,338,665,detail,15,INK)
	var loot := []
	for part: String in c.drops:
		var item := part.get_slice(":",0)
		if not loot.has(item):
			loot.append(item)
	var tip := "可取得  " + KitchenRules.names(loot) if not loot.is_empty() else String(TIPS.get(id, "可尝试驯养"))
	_label(414,370,665,tip,15,FADED)
	var scene_color: Color = {"deep_forest":Color("#244139"), "rocky_mine":Color("#40384b"), "beach":Color("#66514a"), "waterside":Color("#284454")}.get(c.zone, Color("#465134"))
	_panel(Rect2(410,394,268,153), scene_color, EDGE)
	draw_rect(Rect2(413,474,262,70), scene_color.lightened(0.12))
	for i in range(12):
		var p := Vector2(421 + i * 21, 483 + posmod(i * 37, 52))
		draw_line(p,p+Vector2(-4,-3),scene_color.lightened(0.23),2)
		draw_line(p,p+Vector2(3,-4),scene_color.lightened(0.23),2)
	if Attack.MOVES.has(id):
		_draw_move_demo("web" if id == "spider" and _web_demo else id)
	else:
		_draw_flock_demo(c, info)

func _draw_move_demo(key: String) -> void:
	var spec: Dictionary = Attack.MOVES[key]
	var total := float(spec.wind) + float(spec.active) + float(spec.rest)
	var offset := fposmod(_demo_time, total + 0.6)
	var phase := "windup"
	var t := offset / float(spec.wind)
	if offset >= float(spec.wind) + float(spec.active):
		phase = "recover"
		t = minf(1.0, (offset - float(spec.wind) - float(spec.active)) / float(spec.rest))
	elif offset >= float(spec.wind):
		phase = "strike"
		t = (offset - float(spec.wind)) / float(spec.active)
	var length := 0.0
	match String(spec.shape):
		"rush": length = float(spec.reach)
		"leap": length = float(spec.range) - float(spec.reach) * 0.57
		"lob","splash": length = minf(float(spec.range), 121.0)
	var start := _origin() + Vector2(451 + (178.0 - length) * 0.34, 478)
	var end := start + Vector2.RIGHT * length
	var move_t := 0.0
	if phase != "windup" and spec.shape != "lob":
		move_t = 1.0 if phase == "recover" else (minf(1, t / 0.7) if spec.shape == "leap" else t)
	var foot := start.lerp(end, move_t)
	if phase == "windup" or (phase == "strike" and spec.shape in ["lob","splash","leap"]):
		AttackArt.warning(self,key,start,Vector2.RIGHT,length,t if phase == "windup" else 1.0,phase == "strike")
	AttackArt.body(self,key,phase,t,Vector2.RIGHT,foot)
	AttackArt.effects(self,key,phase,t,foot,Vector2.RIGHT,end,false)
	draw_set_transform(_origin())
	var stage: String = {"windup":"蓄力", "strike":"出招", "recover":"收招"}[phase]
	_label(424,411,225,"动作演示   " + stage,14,HONEY)
	_label(697,411,375,spec.name,20,INK)
	_label(697,442,375,"蓄力 %.2f 秒     收招 %.2f 秒" % [spec.wind,spec.rest],15,FADED)
	draw_multiline_string(get_theme_default_font(), Vector2(697,478), String(spec.tip), HORIZONTAL_ALIGNMENT_LEFT, 375, 15, 2, LEAF)
	button("demo",698,506,134,"重新演示",true,true)
	if choice == "spider":
		button("web",845,506,202,"改看毒牙" if _web_demo else "改看抛网",true)

func _draw_flock_demo(c: Dictionary, info: Dictionary) -> void:
	var count := mini(3,int(info.max))
	_label(424,411,225,"野外观察",14,HONEY)
	for i in count:
		var u := _demo_time * 2.0 + i * 2.3
		var frame := 2 if sin(u * 0.4) > 0.55 else posmod(floori(u * 1.4),2)
		var x := 543 + roundi((float(i) - (count - 1) * 0.5) * 78 + sin(u) * 6)
		var y := 468 + (i % 2) * 22
		_sprite(ArtDB.animals[choice + str(frame)],x,y,2)
	_label(695,415,380,"观察与接近",19,INK)
	var text := String(TIPS.get(choice, ""))
	if text.is_empty():
		text = "同伴受惊也会传来警报。留出距离，等它们停下觅食再靠近。" if info.get("prey",false) else "沿栖息地边缘缓步靠近，停下来观察它的行动。"
	draw_multiline_string(get_theme_default_font(), Vector2(695,453), text, HORIZONTAL_ALIGNMENT_LEFT, 372, 16, 4, LEAF)
	_label(695,522,377,"按住 C 潜行    指向动物按 V 查阅",15,FADED)
