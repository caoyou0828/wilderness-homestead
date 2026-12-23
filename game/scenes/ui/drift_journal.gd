extends "res://scenes/ui/book_base.gd"
## 漂流日志共用手册的缩放与鼠标命中规则。翻页不会推进时间或抽取随机数。
const Voyage := preload("res://scenes/world/voyage.gd")
const Chart := preload("res://scripts/sea_chart.gd")
const Art := preload("res://scenes/ui/voyage_art.gd")
const SEA := Color("#245365")
const TEAL := Color("#286c69")
const MINT := Color("#8bead9")
const RULE := Color("#deb77e")
const RUST := Color("#9d452c")
const AREA := Vector2(38,120)
const SIDE := 70
const OPTIONS := [
	["田园", "一份田间收成", "radish","萝卜、土豆等作物均可。按 G 查生长日历。"],
	["赶海", "一份水产", "surf_clam","低潮时在南岸潮池按 E 摸花蛤。也可交鱼虾。"],
	["远征", "云岚茶或回声晶片", "echo_shard","云岚草两份可制茶，或去矿洞敲回声晶簇。"]
]
var logbook: Voyage
var _page := "mail"
var _entry := ""
var _gift := 0
var _offer := 0
var _slots: Array[int] = []
var _preview := {}
var _note := ""
var _hint := -1
var _elapsed := 0.0
var _frame := 0
var _prize := ""
var _seal_message := ""
var _paragraphs := {}
var _replay: Chart
var _replay_start := 0.0

func open_modal(world: MainWorld, prefer_chart := false) -> void:
	logbook = world.voyage
	logbook.sync_mail(false)
	_page = "mail" if world.generator.island != null else "notes"
	if prefer_chart and logbook.can_plan():
		_page = "chart"
	_note = ""
	_prize = ""
	_seal_message = ""
	_replay = null
	_hint = -1
	_entry = ""
	for key: String in logbook.entries:
		if _entry.is_empty() or int(logbook.entries[key]) >= int(logbook.entries[_entry]):
			_entry = key
	_gift = 0
	if logbook.gift < 0:
		for k in OPTIONS.size():
			if not logbook.offers(k).is_empty():
				_gift = k
				break
		_select_offer(0)
	GameManager.ui_modal_open = true
	show()
	queue_redraw()

func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	if _replay != null and _elapsed - _replay_start > _replay.steps.size()*0.19+0.65:
		_finish_replay()
	if _frame != int(_elapsed*12.0):
		_frame = int(_elapsed*12.0)
		queue_redraw()

func _select_offer(i: int) -> void:
	_slots = logbook.offers(_gift)
	_preview = {}
	if _slots.is_empty():
		return
	_offer = posmod(i,_slots.size())
	var slot := _slots[_offer]
	var item: Dictionary = GameManager.inventory[slot]
	_preview = {"slot":slot,"id":item.id,"grade":int(item.get("quality",0))}

func _to_page(name: String) -> void:
	_page = name
	_note = ""
	_hint = -1
	_hover = ""
	_regions.clear()
	queue_redraw()

func _finish_replay() -> void:
	_replay = null
	_to_page("mail")
	SfxManager.play("intro_dawn",0.02,-4)

func _activate(key: String) -> void:
	if _replay != null:
		_finish_replay()
		return
	var arg := key.get_slice("/",1)
	match key.get_slice("/",0):
		"tab": _to_page(arg)
		"meet":
			if _page=="orders" and logbook.world.harbor.nearby():
				logbook.world.harbor.greet()
				return
		"entry": _entry = arg
		"gift":
			_gift = int(arg)
			_select_offer(0)
			_note = ""
		"cycle": _select_offer(_offer+1)
		"send":
			if not _preview.is_empty() and logbook.send(_gift,_preview.slot,_preview.id,_preview.grade):
				_entry = "sent"
				_to_page("mail")
			else:
				_select_offer(0)
				_note = "物品已变动，请重新选择。"
		"repair":
			if logbook.repair():
				_entry = "hull"
				_to_page("chart")
			else:
				_note = "请带齐修船材料，前往南岸栈桥。"
		"move": _move(int(arg))
		"undo","restart","hint":
			if not logbook.can_plan():
				return
			var plan := logbook.get_chart()
			_hint = -1
			_note = ""
			if key=="undo":
				plan.undo()
			elif key=="restart":
				plan.reset()
			else:
				var route := plan.solution()
				if route.size() + plan.steps.size() > plan.budget:
					_note = "余下步数不够了。撤几步或重新规划。"
				elif not route.is_empty():
					_hint = route.front()
					_note = "金框指向下一格，沿途的漂流箱可以绕过。"
		"sail":
			var departure := logbook.chart
			var old_seals := logbook.seals
			_prize = logbook.sail()
			if not _prize.is_empty():
				if old_seals != logbook.seals:
					_seal_message = "三枚印章集齐！南岸的船换上了朝阳金帆。" if logbook.golden_sail() else "最短航线带回漂流箱，获得一枚新印章！"
				_entry = "return"
				_replay = departure
				_replay_start = _elapsed
				_to_page("mail")
				SfxManager.play("water")
			else:
				_note = "请到月影商店或栈桥旁启航。"
	queue_redraw()

func steer(code: int) -> bool:
	if _page != "chart" or not logbook.can_plan():
		return false
	var direction := Vector2i.ZERO
	match code:
		KEY_LEFT, KEY_A: direction = Vector2i.LEFT
		KEY_RIGHT, KEY_D: direction = Vector2i.RIGHT
		KEY_UP, KEY_W: direction = Vector2i.UP
		KEY_DOWN, KEY_S: direction = Vector2i.DOWN
		KEY_BACKSPACE:
			_activate("undo")
			return true
		_: return false
	_move(Chart.number(Chart.cell(logbook.get_chart().current)+direction))
	return true

func _move(target: int) -> void:
	if not logbook.can_plan():
		return
	var plan := logbook.get_chart()
	var before := plan.marks
	_hint = -1
	if plan.move(target):
		_note = ""
		if plan.arrived():
			_note = "两盏浮灯已点亮。航线就绪！"
		elif before != plan.marks:
			_note = "发现漂流箱，返港时一并带回。" if plan.tile(target)=="$" else "浮灯亮了！"
		if not _note.is_empty():
			SfxManager.play("intro_chime",0.04,-7.0)
	elif plan.arrived():
		_note = "航线已连通。可以启航，也可以撤回上一步。"
	elif plan.steps.size() == plan.budget:
		_note = "已用完步数。按退格键撤回或重新规划。"
	elif plan.tile(target) == "#":
		_note = "礁石挡住了航道。"
	elif target == plan.finish and (plan.marks & Chart.LIGHTS) != Chart.LIGHTS:
		_note = "先点亮两盏浮灯，才能进塔港。"
	else:
		_note = "每次只能向上、下、左、右走一格。"
	queue_redraw()

func _button(key: String, r: Rect2, caption: String, active := false, enabled := true, px := 16) -> void:
	if enabled:
		_regions[key] = r
	var face := TEAL if active else Color("#603431")
	if key == _hover and enabled:
		face = face.lightened(0.16)
	_panel(r,face if enabled else Color("#79634f"),HONEY if active or key == _hover else Color("#af734a"))
	_center(r.position.x,r.get_center().y,r.size.x,caption,px,PAPER if enabled else Color("#f5dec1"))

func _prose(x: float, y: float, width: int, txt: String, px := 17, col := INK) -> void:
	var cache_key := "%d/%d/%s" % [width,px,txt]
	if not _paragraphs.has(cache_key):
		_paragraphs[cache_key] = _wrap(txt,width,px)
	for line: String in _paragraphs[cache_key]:
		_label(x,y,width+3,line,px,col)
		y += px+10

func _wrap(txt: String, width: int, px: int) -> PackedStringArray:
	var font := get_theme_default_font()
	var lines := PackedStringArray()
	var line := ""
	var i := 0
	while i<txt.length():
		var group := txt[i]
		i += 1
		# 把开引号、正文和相邻的句末符号当作一组，避免标点单独换行。
		if group in "『「（“" and i<txt.length():
			group += txt[i]
			i += 1
		while i<txt.length() and txt[i] in "。？！、，：；』」）”":
			group += txt[i]
			i += 1
		if not line.is_empty() and font.get_string_size(line+group,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
			lines.append(line)
			line = ""
		line += group
	lines.append(line)
	return lines

func _draw() -> void:
	if logbook == null:
		return
	_book_frame()
	_sprite(ArtDB.get_item_icon("fan_shell"),46,38,2)
	_label(78,37,156,"漂流日志",24,PAPER)
	if _replay != null:
		_label(230,38,595,("金帆出港" if logbook.golden_sail() else "白帆出港") + "    /    " + Chart.ROUTES[_replay.index].name,18,HONEY)
		_button("skip",Rect2(834,21,137,35),"直接返港",true)
		_draw_replay()
		return
	if logbook.world.generator.island != null:
		_button("tab/mail",Rect2(193,21,108,35),"雾海回信",_page=="mail")
		var label := "航海图" if logbook.can_plan() else "今日已航" if logbook.trips>0 else "航海图 · 待修船"
		_button("tab/chart",Rect2(309,21,133,35),label,_page=="chart",logbook.can_plan(),15)
		_button("tab/orders",Rect2(450,21,112,35),"商团委托",_page=="orders")
	_button("tab/notes",Rect2(570,21,123,35),"手记  %d / %d" % [logbook.entries.size(),logbook.pages.size()],_page=="notes")
	_label(701,38,269,"%s %d 日   %s     N / Esc 合上" % [TimeManager.get_season_cn(),TimeManager.get_season_day(),TimeManager.get_clock_string()],15,HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
	if _page=="chart" and logbook.can_plan():
		_draw_chart(logbook.get_chart())
	elif _page=="notes":
		_draw_notes()
	elif _page=="orders":
		_draw_orders()
	else:
		_draw_mail()

# 日志只作备货清单。站在船头可直接转到对话，交付只在老潮那里进行。
func _draw_orders() -> void:
	var captain:=logbook.world.harbor
	var first:=captain.order_info(0)
	var second:=captain.order_info(1)
	_panel(Rect2(15,72,480,548),DARK,EDGE)
	Art.banner(self,Rect2(24,81,462,173),_elapsed,true,logbook.golden_sail())
	captain.paint(self,Vector2(122,247),_elapsed,3.5)
	_label(43,292,421,"老潮的备货单   /   第 %d 周"%(captain.week+1),23,HONEY)
	_label(43,342,421,"南岸栈桥     07:50 – 08:30",19,PAPER)
	_label(43,382,421,captain.port_status(),17,MINT)
	draw_rect(Rect2(43,413,416,2),EDGE)
	_label(43,454,421,"把货放进背包，到月影商店南边的木桥找我。",16,PAPER)
	_label(43,487,421,"两份委托可以分开交，每周各收一次。",16,PAPER)
	if captain.nearby():
		_button("meet",Rect2(43,535,416,52),"和老潮聊聊",true)
	else:
		_center(38,559,432,"靠岸后在老潮身边按 E 交货",17,HONEY)
	_panel(Rect2(510,72,594,548),PAPER,RULE,3)
	_label(539,114,535,"本周委托",23,INK)
	_label(784,114,286,"第 %d 天换新单"%(captain.week*7+8),16,FADED,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 2:
		var job:Dictionary=first if i==0 else second
		var y:=151+i*205
		var amount:int=job.need if job.done else mini(job.held,job.need)
		var color:Color=LEAF if job.done or job.ready else RUST
		var status:="已交付" if job.done else "已备齐" if job.ready else "还缺 %d"%[job.need-amount]
		_panel(Rect2(535,y,543,188),Color("#f9e1b2"),RULE)
		_sprite(ArtDB.get_item_icon(job.id),585,y+55,3)
		_label(637,y+35,310,job.name,20,INK)
		_label(944,y+35,111,status,16,color,HORIZONTAL_ALIGNMENT_RIGHT)
		_label(637,y+73,253,"%s    %d / %d"%[ItemDB.get_item_name(job.id),amount,job.need],17,color)
		for j in int(job.need):
			var slot:=Rect2(947+j*22,y+67,16,10)
			_panel(slot,TEAL if j<amount else PAPER,LEAF if j<amount else RULE,1)
		_label(555,y+117,510,job.source,16,FADED)
		_label(555,y+157,508,"报酬    "+job.prize,16,TEAL)
	_center(534,585,544,"水产的水域、季节和渔具可在 L 键山海图鉴里查到。",15,FADED)

func _draw_mail() -> void:
	var entries := logbook.entries
	var done := logbook.last_day >= TimeManager.day
	_panel(Rect2(15,72,480,548),DARK,EDGE)
	Art.banner(self,Rect2(24,81,462,173),_elapsed,entries.has("return"),logbook.golden_sail())
	_label(43,287,416,"翠汐初岛   /   南岸栈桥",21,PAPER)
	var keys := ["sent","reply","hull","return"]
	var text := ["寄出薄礼","收到海图","修复帆船","雾铃浅礁首航"]
	var active := true
	for i in keys.size():
		var y := 337+i*48
		if i<3:
			draw_rect(Rect2(52,y,2,48),Color("#986144"))
		var ok := entries.has(keys[i])
		var color := MINT if ok else HONEY if active else Color("#c5a088")
		draw_circle(Vector2(53,y),8,color)
		if not ok:
			draw_circle(Vector2(53,y),5,DARK)
		_label(79,y,230,text[i],17,color)
		_label(295,y,164,"第 %d 天" % entries[keys[i]] if ok else "进行中" if active else "待开启",15,color,HORIZONTAL_ALIGNMENT_RIGHT)
		if not ok:
			active = false
	draw_rect(Rect2(40,517,425,1),EDGE)
	if entries.has("hull"):
		for i in Chart.ROUTES.size():
			var stamped := logbook.has_seal(i)
			var x := 35 + i*145
			_panel(Rect2(x,530,134,33),TEAL if stamped else DARK,HONEY if stamped else EDGE)
			_center(x,546,134,("★  " if stamped else "◇  ") + Chart.ROUTES[i].name,15,HONEY if stamped else Color("#d7a483"))
		_center(26,588,460,"朝阳金帆已升起   ·   三条航线都已盖章" if logbook.golden_sail() else "带箱走最短航线可盖章，集齐三枚换上朝阳金帆。",15,HONEY)
	elif not entries.has("fire"):
		_label(42,546,425,"扎营备忘   ·   Tab 制作篝火，木头 ×3  石头 ×4",15,HONEY)
		_label(42,579,425,"往北开垦草地，往西找淡水，往东是月影商店。",15,PAPER)
	else:
		_label(42,546,425,"赶海备忘   ·   海边的潮池在低潮时能摸到花蛤。",15,HONEY)
		_label(42,579,425,"按 L 查水产，点进食谱就能找到篝火做法。",15,PAPER)
	_panel(Rect2(508,72,597,548),PAPER,RULE,3)
	if logbook.gift < 0:
		_draw_gifts()
	elif not entries.has("reply"):
		_label(545,124,524,"信已寄出",26,INK)
		_prose(545,182,505,"我把薄礼包好，搁在风铃下。想问问那位从雾里来的船长，有没有见过梦里的白帆。")
		_label(545,288,530,"回信将在第 %d 天 08:20 送到。" % (int(entries.sent)+1),20,TEAL)
		_label(545,333,536,"不用在港口等。到货后，在任何地方按 N 都能查收。",16,FADED)
		_parts(393)
	elif not entries.has("hull"):
		_label(545,119,523,"风铃下的回信",26,INK)
		_prose(545,175,501,"『礼物收到了。我们的船只渡货，不渡人。栈桥东边的白帆船还能修。两盏浮灯亮起时，雾里会有一座小塔替你指路。』")
		_label(545,267,508,"—— 潮汐商团舵手  老潮",16,FADED,HORIZONTAL_ALIGNMENT_RIGHT)
		_parts(305)
		var enough := GameManager.has_ingredients(Voyage.REPAIRS)
		_button("repair",Rect2(544,538,522,52),"修复帆船  ·  扣除上列材料" if logbook.at_port() and enough else "请带齐材料到南岸栈桥",true,logbook.at_port() and enough,18)
	elif done:
		_label(545,123,524,"金帆归港" if logbook.golden_sail() else "白帆归港",28,INK)
		var last: String = Chart.ROUTES[(logbook.trips-1)%Chart.ROUTES.size()].name
		_label(545,171,519,"%s   ·   第 %d 次归航   ·   %s" % [last,logbook.trips,"带回漂流箱" if logbook.last_bonus else "顺利抵达"],17,TEAL)
		_prose(545,221,510,Voyage.ENTRIES["return"][2] if logbook.trips==1 else "缆绳又套回旧木桩。隔着风声，我听到了岸上那串风铃。")
		var manifest := logbook.manifest((logbook.trips-1)%Chart.ROUTES.size(),logbook.last_bonus)
		_sprite(ArtDB.get_item_icon(manifest.keys().front()),803,344,4)
		_center(535,430,540,_prize if not _prize.is_empty() else Voyage.contents(manifest),16,LEAF)
		var tips := {"tide_lamp":"雾铃航灯放下后常亮，可用斧头收回。","fish_bait":"持竿按 Shift + 左键挂饵，提高稀有鱼上钩机会。","compost":"手持堆肥点左键施肥，给一格耕地增加 25 地力。"}
		_center(535,473,540,tips[manifest.keys().front()],16,FADED)
		if not _seal_message.is_empty():
			_center(535,512,540,_seal_message,16,RUST)
		_center(535,555,540,"明日航线   ·   "+Chart.ROUTES[logbook.trips%Chart.ROUTES.size()].name,20,INK)
	else:
		_label(545,124,510,"风向正好",27,INK)
		var next := logbook.trips % Chart.ROUTES.size()
		var reward := Voyage.reward(next)
		var forecast := ["浅礁间又响起了风铃。循着灯火走，去给岸上的家添一盏灯。","海湾里浮起两弯月亮。水面银光闪闪，正是鱼群觅食的好时候。","星光洒在曲折的水道里。塔港的人把沤好的海藻装了船，等你带回田里。"]
		_prose(545,192,506,"旧船已修好。先在海图上试着绘出航线，找齐两盏浮灯，再向雾中的塔港进发。" if logbook.trips==0 else forecast[next])
		_sprite(ArtDB.get_item_icon(reward.keys().front()),803,317,4)
		_center(532,410,545,"首航带回雾铃航灯，照亮家园，不用添柴。" if logbook.trips==0 else "第 %d 航   ·   返港带回 %s" % [logbook.trips+1,Voyage.contents(reward)],17,TEAL)
		_center(532,458,545,"每天可出航一次。途中错过的漂流箱不会影响归港。",15,FADED)
		_button("tab/chart/start",Rect2(544,529,522,55),"展开航海图  ·  "+Chart.ROUTES[next].name,true,true,18)

func _parts(y: int) -> void:
	_label(544,y,517,"修船材料    /    只需一次",18,TEAL)
	draw_rect(Rect2(545,y+20,516,2),RULE)
	var i := 0
	for id: String in Voyage.REPAIRS:
		var need: int = Voyage.REPAIRS[id]
		var have := GameManager.count_item(id)
		var x := 552+i*174
		_sprite(ArtDB.get_item_icon(id),x+48,y+68,2)
		_label(x,y+117,167,"%s  %d / %d" % [ItemDB.get_item_name(id),have,need],16,LEAF if have>=need else RUST)
		i += 1
	_label(544,y+167,534,"只取背包材料。草绳可用三份干草在 Tab 徒手搓成。",15,FADED)

func _draw_gifts() -> void:
	_label(540,112,528,"给雾中的船长",25,INK)
	_label(836,114,233,"老潮在栈桥  07:50 – 08:30",14,TEAL,HORIZONTAL_ALIGNMENT_RIGHT)
	_label(540,151,530,"只寄一次。你选的薄礼将决定今后每趟漂流箱里的特产。",16,FADED)
	for i in OPTIONS.size():
		var row := Rect2(540,181+i*71,530,62)
		var key := "gift/%d"%i
		_regions[key] = row
		var active := _gift == i
		_panel(row,TEAL if active else Color("#f8d49e") if key==_hover else Color("#f6dfb3"),TEAL if active else RULE)
		var y := row.get_center().y
		_sprite(ArtDB.get_item_icon(OPTIONS[i][2]),573,int(y),2)
		_label(610,y,60,OPTIONS[i][0],18,HONEY if active else RUST)
		_label(680,y,174,OPTIONS[i][1],16,PAPER if active else INK)
		_label(854,y,197,"漂流箱  "+ItemDB.get_item_name(Voyage.BONUS[i])+" ×2",14,PAPER if active else FADED,HORIZONTAL_ALIGNMENT_RIGHT)
	_label(541,421,537,OPTIONS[_gift][3],15,TEAL)
	var selected := not _preview.is_empty()
	if selected:
		_sprite(ArtDB.get_item_icon(_preview.id),562,474,1)
		var name := ItemDB.get_item_name(_preview.id) + "★".repeat(_preview.grade)
		_label(587,474,322,"寄出 %s ×1   ·   第 %d 格" % [name,_preview.slot+1],16,INK)
		if _slots.size()>1:
			_button("cycle",Rect2(907,454,161,40),"换一份  %d/%d" % [_offer+1,_slots.size()],false,true,15)
	else:
		_label(541,475,529,"背包里还没有这类物品。",16,RUST)
	var at_port := logbook.at_port()
	_center(537,518,538,_note if not _note.is_empty() else "仅扣上面这一份   ·   次日 08:20 收信",15,FADED)
	_button("send",Rect2(540,545,530,48),"寄出薄礼" if selected and at_port else "请到南岸月影商店或栈桥" if not at_port else "请先准备一份薄礼",true,at_port and selected,17)

func _note_icon(key: String) -> Texture2D:
	if key=="bottle":
		return ArtDB.get_prop_texture("drift_bottle")
	return ArtDB.get_item_icon(Voyage.ENTRIES[key][1])

func _draw_notes() -> void:
	_panel(Rect2(15,72,545,548),DARK,EDGE)
	_panel(Rect2(572,72,533,548),PAPER,RULE,3)
	var i := 0
	var rows := ceili(logbook.pages.size()/2.0)
	for key: String in logbook.pages:
		var r := Rect2(28+262*(i/rows),86+65*(i%rows),254,59)
		var known := logbook.entries.has(key)
		var tag := "entry/"+key
		var face := TEAL if _entry==key else Color("#75423b") if _hover==tag else Color("#553032")
		_regions[tag] = r
		_panel(r,face if known or key==_entry or _hover==tag else DARK,HONEY if key==_entry else EDGE)
		var x := int(r.position.x)
		var y := int(r.position.y)
		if known:
			_sprite(_note_icon(key),x+27,y+29,1)
		else:
			_center(x+8,y+29,38,"◇",19,Color("#cf9572"))
		_label(x+50,y+20,192,Voyage.ENTRIES[key][0],16,PAPER if known or key==_entry else Color("#d7a483"))
		_label(x+50,y+42,192,"第 %d 天" % logbook.entries[key] if known else "查看线索  ›",13,MINT if known or key==_entry else Color("#c39371"))
		i += 1
	if logbook.world.generator.island == null:
		_center(25,468,523,"旧山谷   ·   这里只记录山谷里的十件事",17,HONEY)
		_center(25,511,523,"海上航线可以在海岛世界体验。",15,PAPER)
	Art.banner(self,Rect2(588,88,501,189),_elapsed,logbook.trips>0,logbook.golden_sail())
	if not _entry.is_empty():
		var data: Array = Voyage.ENTRIES[_entry]
		var unlocked := logbook.entries.has(_entry)
		_label(612,323,430,"第 %d 天" % logbook.entries[_entry] if unlocked else "线索   ·   尚未记录",16,TEAL)
		_label(612,378,411,data[0],27,INK)
		_sprite(_note_icon(_entry),1032,356,3)
		draw_rect(Rect2(612,415,455,2),RULE)
		_prose(612,459,456,data[2] if unlocked else Voyage.CLUES[_entry],19)
	else:
		_center(589,414,495,"留下第一段值得记住的时光。",18,FADED)
	_center(583,577,510,"每次初遇，都会留在这本手记里。",15,FADED)

func _spot(i: int) -> Vector2:
	return AREA + Vector2(Chart.cell(i))*SIDE + Vector2.ONE*SIDE*0.5

func _draw_chart(plan: Chart) -> void:
	_panel(Rect2(15,72,676,548),Color("#192d41"),Color("#c8864e"))
	_label(38,96,410,"南岸出发   /   " + Chart.ROUTES[plan.index].name,18,PAPER)
	_label(449,96,217,"第 %d 航" % (logbook.trips+1),15,HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
	_panel(Rect2(702,72,403,548),PAPER,RULE)
	for i in Chart.WIDTH*Chart.HEIGHT:
		var center := _spot(i)
		var r := Rect2(center-Vector2.ONE*SIDE*0.5,Vector2.ONE*SIDE)
		var target := "move/%d"%i
		var valid := not plan.arrived() and plan.steps.size()<plan.budget and plan.navigable(plan.current,i,plan.marks)
		var tint := SEA if i%2==0 else Color("#205063")
		if valid:
			_regions[target] = r
			tint = Color("#389688") if target==_hover else Color("#2c7779")
		draw_rect(r.grow(-1),tint)
		var ripples := sin(i+_elapsed)*4.0
		Art.box(self,r.position.x+10+ripples,r.position.y+13,10+i%8,2,Color("#b8e2ef40"))
		Art.box(self,r.position.x+32-ripples,r.position.y+56,17,2,Color("#74bac84d"))
		if valid:
			draw_rect(r.grow(-2),HONEY if _hint==i else MINT,false,4 if _hint==i else 1)
	var from := plan.origin
	for dest in plan.steps:
		draw_dashed_line(_spot(from),_spot(dest),Color("#dbd09a"),2,7)
		from = dest
	for i in Chart.WIDTH*Chart.HEIGHT:
		var p := _spot(i)
		match plan.tile(i):
			"#": Art.reef(self,p)
			"A","B":
				var lit := (plan.marks & plan.flag(i)) != 0
				if plan.current != i:
					Art.buoy(self,p+Vector2(0,4),lit,_elapsed)
				_center(p.x-32,p.y+23,64,"已点亮" if lit else "浮灯",12,MINT if lit else HONEY)
			"$":
				if (plan.marks & Chart.CARGO)==0:
					_sprite(ArtDB.coast.cargo,int(p.x),int(p.y)-4,1)
					_center(p.x-32,p.y+22,64,"漂流箱",12,PAPER)
			"T":
				if not plan.arrived():
					Art.tower(self,p+Vector2(0,18),(plan.marks & Chart.LIGHTS)==Chart.LIGHTS,_elapsed)
				_center(p.x-32,p.y+24,64,"塔港",12,HONEY)
			"S":
				_center(p.x-32,p.y+23,64,"南岸",12,PAPER)
	Art.boat(self,_spot(plan.current)+Vector2(0,11),_elapsed,true,logbook.golden_sail())
	_label(38,569,632,_note if not _note.is_empty() else "点相邻亮格，或用 WASD / 方向键逐格航行。退格键撤回。",16,HONEY if not _note.is_empty() else PAPER)
	_label(38,599,632,"当天的路线随进度保存，隔日清空。规划路线不扣物资。",14,MINT)
	var lamps := int((plan.marks & 1)!=0)+int((plan.marks & 2)!=0)
	var loaded := (plan.marks & Chart.CARGO)!=0
	_label(730,115,344,"航行计划",24,INK)
	_label(730,163,344,"余下 %d 步   /   共 %d 步" % [plan.budget-plan.steps.size(),plan.budget],19,TEAL)
	draw_rect(Rect2(730,189,342,6),RULE)
	draw_rect(Rect2(730,189,342.0*(plan.budget-plan.steps.size())/plan.budget,6),TEAL)
	_label(730,228,344,"点亮浮灯   %d / 2     →     抵达塔港" % lamps,17,LEAF if lamps==2 else RUST)
	draw_rect(Rect2(730,253,342,2),RULE)
	var prize := Voyage.contents(Voyage.reward(plan.index))
	_label(730,286,344,"返港奖励    "+prize,17,INK)
	_label(730,324,344,("已打捞" if loaded else "可选漂流箱")+"    "+ItemDB.get_item_name(Voyage.BONUS[logbook.gift])+" ×2",16,TEAL if loaded else FADED)
	var medal := "★ 本线已盖章" if logbook.has_seal(plan.index) else "★ 启航可盖章" if plan.perfect() else "◇ 金帆挑战"
	_label(730,369,342,"%s   ·   带箱 %d 步抵达" % [medal,plan.perfect_steps],16,TEAL if plan.perfect() or logbook.has_seal(plan.index) else RUST)
	_label(730,402,342,"浮灯顺序不限，可折返。每天出航一次。",15,FADED)
	_button("undo",Rect2(729,438,103,43),"撤一步",false,not plan.steps.is_empty())
	_button("restart",Rect2(845,438,104,43),"重画",false,not plan.steps.is_empty())
	_button("hint",Rect2(962,438,111,43),"指路",false,not plan.arrived())
	var at_port := logbook.at_port()
	_center(718,515,368,"已在港口" if at_port else "到南岸月影商店或栈桥旁确认出发",16,LEAF if at_port else RUST)
	_button("sail",Rect2(729,546,344,49),"启航并返港" if plan.arrived() else "先连通航线",true,at_port and plan.arrived(),18)

# 结算只在启航时发生。演出重放已确认的每一步，关闭手册不影响本日奖励。
func _draw_replay() -> void:
	_panel(Rect2(16,73,1088,546),DARK,EDGE)
	var progress := minf((_elapsed-_replay_start)/0.19,_replay.steps.size())
	var n := floori(progress)
	var track := _replay.steps
	var marks := 0
	var prev := _replay.origin
	var shift := Vector2(208,0)
	for k in n:
		marks |= _replay.flag(track[k])
		prev = track[k]
	for i in Chart.WIDTH*Chart.HEIGHT:
		var p := _spot(i)+shift
		var r := Rect2(p-Vector2.ONE*35,Vector2.ONE*70)
		draw_rect(r,SEA if i%2==0 else Color("#205063"))
		Art.box(self,p.x-25+sin(_elapsed*3+i)*6,p.y-18,20,2,Color("#83dedc58"))
		match _replay.tile(i):
			"#": Art.reef(self,p)
			"A","B": Art.buoy(self,p,(marks & _replay.flag(i))!=0,_elapsed)
			"$":
				if (marks & Chart.CARGO)==0:
					_sprite(ArtDB.coast.cargo,int(p.x),int(p.y),1)
			"T": Art.tower(self,p+Vector2(0,16),(marks & Chart.LIGHTS)==Chart.LIGHTS,_elapsed)
	var pos := _spot(prev)+shift
	if n<track.size():
		pos = pos.lerp(_spot(track[n])+shift,progress-n)
	for i in range(maxi(0,n-4),n):
		var a := _spot(_replay.origin if i==0 else track[i-1])+shift
		draw_dashed_line(a,_spot(track[i])+shift,Color("#a1f0e3ac"),3,6)
	Art.boat(self,pos+Vector2(0,10),_elapsed,true,logbook.golden_sail())
	_center(55,580,1010,"看见岸上的灯了。" if n==track.size() else "潮水托起小船，风铃声渐渐远去。",18,HONEY)
