extends "res://scenes/ui/book_base.gd"
## 四季作物图鉴。点击日历选择假定播种日，预览不会种植、扣物品或改变时间。

const SEASON_COLORS := [Color("#59934e"), Color("#308778"), Color("#c56a31"), Color("#597da1")]
const SEASON_ICONS := ["tulip","summer_melon","pumpkin","snow_lotus"]

var season := "spring"
var selected := ""
var sow_day := 1
var fertility := SoilRules.DEFAULT
var plants: Array[Dictionary] = []
var _forecast := {}

func open_modal(crop_id: String = "", from_season: String = "", soil: int = SoilRules.DEFAULT) -> void:
	fertility = soil
	GameManager.ui_modal_open = true
	visible = true
	var c := ItemDB.get_crop(crop_id)
	var s := TimeManager.get_season() if from_season.is_empty() else from_season
	if not c.is_empty() and not c.seasons.has(s):
		s = String(c.seasons[0])
	_choose_season(s, crop_id)

func _choose_season(s: String, crop_id := "") -> void:
	season = s
	sow_day = TimeManager.get_season_day() if s == TimeManager.get_season() else 1
	plants = ItemDB.seasonal_crops(s)
	selected = crop_id if not crop_id.is_empty() else String(plants[0].id)
	_update_plan()

func _update_plan() -> void:
	_forecast = CropRules.forecast(ItemDB.get_crop(selected), season, sow_day, fertility)
	queue_redraw()

func _activate(key: String) -> void:
	if key.begins_with("season/"):
		_choose_season(key.get_slice("/", 1))
	elif key.begins_with("crop/"):
		selected = key.get_slice("/", 1)
		_update_plan()
	elif key in ["less","more"]:
		fertility=clampi(fertility+(-10 if key=="less" else 10),0,100)
		_update_plan()
	elif key.begins_with("day/"):
		sow_day = int(key.get_slice("/", 1))
		_update_plan()


func _draw() -> void:
	_book_frame()
	_sprite(ArtDB.get_item_icon("wheat"), 46, 38, 2)
	_label(79,37,205,"四季作物图鉴",24,PAPER)
	_label(290,38,430,"第 %d 年    %s %d 日    ·    每季 %d 天" % [TimeManager.get_year(), TimeManager.get_season_cn(), TimeManager.get_season_day(), TimeManager.DAYS_PER_SEASON],16,HONEY)
	_label(770,38,198,"G / Esc   合上图鉴",14,Color("#f0c896"),HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_index()
	_draw_entry(ItemDB.get_crop(selected))

func _draw_index() -> void:
	_panel(Rect2(15,72,432,548), Color("#41252a"), Color("#b76438"))
	for i in range(4):
		var s: String = TimeManager.SEASONS[i]
		var key := "season/" + s
		var r := Rect2(28 + 103*i,85,98,40)
		_regions[key] = r
		var on := season == s
		_panel(r, SEASON_COLORS[i] if on else Color("#6c3b30"), HONEY if on or key == _hover else Color("#94502f"))
		_sprite(ArtDB.get_item_icon(SEASON_ICONS[i]), int(r.position.x)+21, 105, 1)
		_center(r.position.x+36,104,54,ItemDB.SEASON_NAMES[s],16,PAPER)
	_label(31,148,250,"适合播种  ·  %d 种" % plants.size(),16,HONEY)
	_label(270,148,157,"全图鉴  %d 种" % ItemDB.crops.size(),14,Color("#e1b581"),HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(plants.size()):
		var c: Dictionary = plants[i]
		var x := 28 + i%3*137
		var y := 170 + i/3*55
		var key := "crop/" + String(c.id)
		var on: bool = selected == c.id
		_regions[key] = Rect2(x,y,132,50)
		var edge := HONEY if on or key == _hover else Color("#875035")
		_panel(_regions[key], Color("#ffe5a6") if on else Color("#794632" if key==_hover else "#58312c"),edge)
		_sprite(ArtDB.get_item_icon(c.produce_id),x+24,y+25,2)
		_label(x+49,y+16,82,c.name,14,INK if on else PAPER)
		var type := "复收" if int(c.regrow_days)>0 else "单收"
		_label(x+49,y+34,81,"%d 天  %s" % [c.grow_days,type],12,FADED if on else Color("#edbf8e"))
	draw_rect(Rect2(30,564,400,1),Color("#a35d40"))
	_center(25,586,410,"成熟后按指定方式采收   ·   Ctrl + 右键两次清株",14,PAPER)
	_center(25,605,410,"地力 0～29 贫瘠  ·  30～69 普通  ·  70～100 肥沃",13,Color("#e6ae81"))

func _draw_entry(c: Dictionary) -> void:
	_panel(Rect2(457,72,648,548),PAPER,Color("#edab60"),3)
	_sprite(ArtDB.get_item_icon(c.produce_id),509,120,3)
	_label(557,105,153,c.name,24,INK)
	_label(714,105,184,CropRules.KINDS[c.growth],16,LEAF)
	_label(558,135,322,"适种    " + ItemDB.format_crop_seasons(c.id),15,FADED)
	_sprite(ArtDB.get_item_icon(c.seed_id),895,106,1)
	_label(914,106,168,"种子  %d 金 / 袋" % c.seed_price,14,FADED)
	_label(886,135,195,"无星 %d 金  /  ★★★ %d 金" % [ItemDB.get_sell_price(c.produce_id),ItemDB.get_sell_price(c.produce_id,3)],14,INK)
	draw_rect(Rect2(479,157,604,37),Color("#f1d598"))
	_center(479,175,173,"基准 %d 天首收" % c.grow_days,17,INK)
	_center(652,175,234,CropRules.repeat_text(c),17,LEAF)
	_center(886,175,197,"基础产量  %s 个" % CropRules.yield_text(c),16,INK)
	_draw_stages(c)
	var tip:String=c.tip
	if SoilRules.GIANTS.has(c.id):
		tip="丰收奖  ·  同种 2×2 每株生长平均地力 ≥%d，全部成熟后首采加送三星%s。"%[SoilRules.GIANT_MIN,ItemDB.get_item_name(SoilRules.GIANTS[c.id])]
	_label(482,382,604,tip,14,INK)
	_label(482,402,604,_tip(c),13,LEAF)
	_label(482,422,604,SoilRules.crop_requirements(c),14,INK)
	draw_rect(Rect2(480,436,600,2),Color("#d9ac71"))
	_draw_calendar(c)

func _draw_stages(c: Dictionary) -> void:
	var count := 6 if int(c.regrow_days)>0 else 5
	var stride := 600 / count
	var soil := CropRules.underground(c)
	for i in range(count):
		var x := 481 + i * stride
		var center := x + stride / 2
		var mature := i == CropRules.MATURE
		var picked := i == CropRules.AFTER_PICK
		var badge := "采后" if picked else ("当天" if i == 0 else "%d 天" % c.stage_days[i])
		var cell := Rect2(x+3,207,stride-6,161)
		var tint := Color("#e0edaf") if mature else Color("#fae3b0")
		_panel(cell, tint, Color("#76a36a") if mature else Color("#e6c28b"), 2 if mature else 1)
		_center(x,222,stride,badge,14,LEAF if mature else FADED)
		var ground_y := 307 if soil else 319
		draw_rect(Rect2(x+8,ground_y,stride-16,4),Color("#c99356"))
		if soil:
			draw_rect(Rect2(x+8,ground_y+3,stride-16,25),Color("#703826"))
			_sprite(ArtDB.get_root_texture(c.id,i),center,ground_y+14,2)
		else:
			draw_rect(Rect2(x+8,ground_y+4,stride-16,8),Color("#a15d39"))
		_sprite(ArtDB.get_crop_texture(c.id,i),center,ground_y-32,2)
		var text := "留茬" if picked and c.growth=="cut" else "再生"
		if not picked:
			text = c.stage_names[i]
		_center(x,351,stride,text,15,LEAF if mature else INK)

func _tip(c: Dictionary) -> String:
	if CropRules.needs_trellis(c):
		return "播种时自动搭架，会挡路。Tab 制作藤架（木头 ×2、干草 ×1），清株返还。"
	if c.get("water_edge", false):
		return "相邻 8 格内有水面时自动灌溉。远离水岸也能种，需要正常浇水。"
	if c.growth == "flower":
		return "应季盛开时，周围 2 格内的瓜蔓、果丛、走茎和攀藤作物每次采收多得 1 个。"
	if c.growth == "runner":
		return "每采收两次走茎分株，额外获得 1 袋同种种子。附近的应季盛花也能为它增产。"
	if CropRules.benefits_from_flowers(c):
		return "不需藤架。采摘时，周围 2 格有应季盛花可增产 1 个，多株花不叠加。"
	if CropRules.underground(c):
		return "图中可见土层剖面。成熟后用锄头挖起整株，之后需重新播种。"
	if int(c.regrow_days) > 0:
		return "不需藤架。收获后继续浇水，原株就能再长，无需重新播种。"
	return "先锄地再播种。雨雪和洒水器可以代替手动浇水，采收后需要重新播种。"

func _draw_calendar(c: Dictionary) -> void:
	var first := int(_forecast.first)
	var n := TimeManager.DAYS_PER_SEASON
	var first_season := TimeManager.season_on(first)
	var first_dom := (first-1)%n + 1
	var total: int = _forecast.picks.size()
	_label(482,460,106,"播种试算",16,INK)
	for key in ["less","more"]:
		var x := 573 if key=="less" else 724
		_regions[key] = Rect2(x,446,38,28)
		_panel(_regions[key],Color("#ffce77") if key==_hover else Color("#eed69b"),Color("#c29151"),1)
		_center(x,459,38,"-10" if key=="less" else "+10",14,INK)
	_center(610,459,114,"地力 "+SoilRules.label(fertility),14,INK)
	var odds: Array = SoilRules.ODDS[SoilRules.band(fertility)]
	_label(768,460,313,"速度 %d%%    ·    二星及以上 %d%%" % [SoilRules.rate(c,fertility)*10,int(odds[2])+int(odds[3])],14,LEAF,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(1,n+1):
		var key := "day/%d" % i
		var sow := i==sow_day
		var pick: bool = _forecast.picks.has(i)
		var r := Rect2(481+(i-1)*20,482,19,32)
		_regions[key] = r
		var bg := Color("#ad502b") if sow else (LEAF if pick else Color("#efd399"))
		_panel(r,bg,INK if key==_hover else bg,1)
		_center(r.position.x,498,19,str(i),12,PAPER if pick or sow else INK)
	var certain := "%s %d 日首收" % [ItemDB.SEASON_NAMES[first_season],first_dom]
	if first>n*TimeManager.SEASONS.size():
		certain = "次年"+certain
	var note := "本季能收 %d 次" % total
	if total == 0:
		var inactive := first - (TimeManager.SEASONS.find(season)*n+sow_day) - int(_forecast.duration)
		note = "中途休眠 %d 天" % inactive if inactive > 0 else "跨季成熟"
	_label(482,541,173,"%s %d 日播种" % [ItemDB.SEASON_NAMES[season], sow_day],16,Color("#a74624"))
	_label(667,541,222,certain,16,LEAF)
	_label(868,541,211,note,16,INK,HORIZONTAL_ALIGNMENT_RIGHT)
	_panel(Rect2(479,566,604,37),Color("#f7dfab"),Color("#e9c38a"),1)
	_center(479,584,604,_sowing_tip(n-int(_forecast.duration)),14,FADED)

func _sowing_tip(deadline: int) -> String:
	if deadline<1:
		return "目前地力下，本季播种赶不上季内首收。可先施肥，或等到下个适种季。"
	return "点日期选播种日，绿色为采收日。每天浇水、不追加肥料，本季最迟 %d 日播。" % deadline
