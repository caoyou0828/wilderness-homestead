extends "res://scenes/ui/book_base.gd"
## 根据真实渔获表整理索引。翻页不会抽取随机数，也不会更改当天的鱼群。
const METHODS := {"all":"全部渔具","rod":"垂钓","net":"撒网","pot":"蟹笼"}
const AREAS := {"all":"全水域","stream":"河道","falls":"瀑下","pond":"池塘","lake":"内陆湖","bay":"沙湾","reef":"外礁","cave":"地下湖","deep":"地热湖"}
const GEAR := {"rod":"fishing_rod","net":"cast_net","pot":"crab_pot"}
const PEAK := {"spring":"春天","summer":"夏天","autumn":"秋天","winter":"冬天",
	"morning":"清晨","day":"白天","dark":"黄昏至夜晚","rain":"雨天","snow":"雪天",
	"low":"低潮","high":"涨潮","shoal":"鱼群","bait":"香草鱼饵","echo":"晶簇共鸣",
	"kelp":"鲜海带","worm":"蚯蚓","stream_fish":"溪鱼","surf_clam":"花蛤"}
const WATERS := Color("#316667")
const PAPRIKA := Color("#ad432f")
const BOARD := Color("#41252a")
const GOLD := Color("#f1d598")
const MINT := Color("#8cedbe")

var _world: MainWorld
var _forest := false
var _area := "all"
var _method := "all"
var _fish := ""
var _tree := "oak"
var _list: Array[String] = []
var _available := {}
var _sources := {}

func open_modal(world: MainWorld, inspect_cursor: bool, recent: String = "") -> void:
	_world = world
	_area = "all"
	_method = "all"
	_index()
	var held = GameManager.get_selected_item()
	var item := String(held.id) if held != null else ""
	var def := ItemDB.get_item(item)
	if _sources.has(item):
		_forest = false
		_fish = item
	elif def.get("tool_type") == "fishing_rod" or item in ["cast_net","crab_pot","fish_bait"]:
		_forest = false
		_method = "net" if item == "cast_net" else "pot" if item == "crab_pot" else "rod" if def.get("tool_type") == "fishing_rod" else "all"
	elif def.has("tree_species"):
		_tree = def.tree_species
		_forest = true
	else:
		for species in ItemDB.trees:
			if item == ItemDB.trees[species].product:
				_tree = species
				_forest = true
				break
	if inspect_cursor and not world.in_interior:
		var tile := world.world_to_tile(world.get_global_mouse_position())
		var prop := world.get_prop_at(tile.x,tile.y)
		if not world.on_expedition and prop.get("type") in ["tree","tree_sapling"]:
			_forest = true
			_tree = world.generator.tree_species(tile,world.get_biome_at(tile.x,tile.y),prop)
		elif world.get_tile_type(tile.x,tile.y) == "water":
			_forest = false
			_area = world.fishery.zone(tile)
			if not world.on_expedition and world.fishery.pots.has(tile):
				_method = "pot"
				var pot: Dictionary = world.fishery.pots[tile]
				if world.fishery.ready(pot):
					_fish = pot["catch"]
	if _sources.has(recent):
		_forest=false
		_area="all"
		_method="all"
		_fish=recent
	_filter()
	GameManager.ui_modal_open = true
	show()

func _index() -> void:
	if not _sources.is_empty():
		return
	for zone: String in ItemDB.fisheries.zones:
		var profile: Dictionary = ItemDB.fisheries.zones[zone]
		for gear: String in GEAR:
			for id: String in profile.get(gear,{}):
				if not _sources.has(id):
					_sources[id] = {"rod":[],"net":[],"pot":[]}
				_sources[id][gear].append(zone)

func _filter() -> void:
	_list.clear()
	_available.clear()
	if _area != "all" and _method != "all" and not ItemDB.fisheries.zones[_area].has(_method):
		_method = "all"
	for area: String in ItemDB.fisheries.zones:
		if _area != "all" and _area != area:
			continue
		var profile: Dictionary = ItemDB.fisheries.zones[area]
		for gear: String in GEAR:
			if not profile.has(gear) or (_method != "all" and _method != gear):
				continue
			_available.merge(_world.fishery.catch_pool(area,gear,gear=="net",""))
			for id: String in profile[gear]:
				if id not in _list:
					_list.append(id)
	if _fish not in _list and not _list.is_empty():
		_fish = _list[0]
	queue_redraw()

func _activate(key: String) -> void:
	var value := key.get_slice("/",1)
	match key.get_slice("/",0):
		"dish":
			var recipe: Dictionary = ItemDB.fish_dishes.get(_fish,{})
			if not recipe.is_empty():
				EventBus.open_recipe_requested.emit(recipe.station,recipe)
		"tab": _forest = value == "trees"
		"method":
			_method = value
			if _area != "all" and not ItemDB.fisheries.zones[_area].has(value) and value != "all":
				_area = "all"
			_filter()
		"area":
			_area = value
			_filter()
		"fish": _fish = value
		"tree": _tree = value
	queue_redraw()

func _button(key: String, rect: Rect2, on: bool, title := "", px := 15) -> void:
	_regions[key] = rect
	var face := WATERS if on else Color("#774334") if _hover == key else Color("#58312c")
	_panel(rect,face,HONEY if on or key == _hover else Color("#875035"))
	if not title.is_empty():
		_center(rect.position.x,rect.get_center().y,rect.size.x,title,px,PAPER)

func _draw() -> void:
	_book_frame()
	_sprite(ArtDB.get_item_icon("maple_key" if _forest else "red_bream"),46,38,2)
	_label(78,37,162,"山海图鉴",24,PAPER)
	_button("tab/fish",Rect2(220,21,111,35),not _forest,"水产")
	_button("tab/trees",Rect2(340,21,111,35),_forest,"林木")
	var tide := "低潮" if WorldGenerator.Shore.low_tide() else "涨潮"
	_label(476,38,410,"%s %d 日   %s   %s   %s   %s" % [TimeManager.get_season_cn(),TimeManager.get_season_day(),TimeManager.get_clock_string(),TimeManager.get_weather_cn(),TimeManager.get_phase_cn(),tide],15,HONEY)
	_label(870,38,105,"L / Esc 合上",14,PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	_panel(Rect2(15,72,596,548),BOARD,Color("#b76438"))
	_panel(Rect2(619,72,486,548),PAPER,Color("#edab60"),3)
	if _forest:
		_tree_index()
		_tree_entry(ItemDB.trees[_tree])
	elif not _list.is_empty():
		_fish_index()
		_fish_entry()

func _fish_index() -> void:
	var n := 0
	for key: String in METHODS:
		_button("method/"+key,Rect2(26+n*104,84,99,34),_method==key,METHODS[key])
		n += 1
	var seen := 0
	for id in _sources:
		if _world.fishery.landings.has(id):
			seen += 1
	_center(445,101,150,"已捕获  %d / %d" % [seen,_sources.size()],16,HONEY)
	n = 0
	for key: String in AREAS:
		_button("area/"+key,Rect2(26+n*64,125,61,33),_area==key,AREAS[key],14)
		n += 1
	for i in _list.size():
		var id := _list[i]
		var x := 26 + i%6*96
		var y := 166 + i/6*68
		_button("fish/"+id,Rect2(x,y,92,64),id==_fish)
		_sprite(ArtDB.get_item_icon(id),x+46,y+23,2)
		if _world.fishery.lengths.get(id,0)>=_world.fishery.crown(id):
			_label(x+6,y+13,28,"★",16,HONEY)
		_center(x,y+53,92,ItemDB.get_item_name(id),14,PAPER if _available.has(id) else Color("#d5ae95"))
		if _world.fishery.landings.has(id):
			draw_circle(Vector2(x+10,y+11),3,MINT)
		if not _available.has(id):
			_label(x+66,y+12,23,"待",13,HONEY)
	_center(24,593,574,"%d 种符合筛选     绿点 · 捕获过     待 · 当前时段、季节或潮位不符" % _list.size(),14,PAPER)

func _fish_entry() -> void:
	var total := int(_world.fishery.landings.get(_fish,0))
	_panel(Rect2(640,91,92,88),Color("#c7e1c9"),Color("#74a07c"))
	_sprite(ArtDB.get_item_icon(_fish),686,135,4)
	_label(747,112,190,ItemDB.get_item_name(_fish),24,INK)
	_label(928,112,149,"累计捕获 %d" % total,15,FADED,HORIZONTAL_ALIGNMENT_RIGHT)
	_label(748,151,320,"单价 %d 金    ·    背包 %d 份" % [ItemDB.get_sell_price(_fish),GameManager.count_item(_fish)],16,LEAF)
	var conditions := PackedStringArray()
	var peaks := PackedStringArray()
	for flag: String in ItemDB.fisheries.peaks.get(_fish,{}):
		if flag.ends_with("_only"):
			conditions.append(PEAK[flag.trim_suffix("_only")])
		else:
			peaks.append(PEAK[flag])
	var notice := "全天可捕" if conditions.is_empty() else "仅限" + "、".join(conditions)
	draw_rect(Rect2(640,193,443,36),GOLD)
	_label(654,211,268,notice,17,INK)
	_label(912,211,156,"当前可捕" if _available.has(_fish) else "尚需等待",16,LEAF if _available.has(_fish) else PAPRIKA,HORIZONTAL_ALIGNMENT_RIGHT)
	var row := 0
	for gear: String in GEAR:
		var zones := PackedStringArray()
		for zone in _sources[_fish][gear]:
			zones.append(ItemDB.fisheries.zones[zone].name)
		var y := 255+37*row
		_sprite(ArtDB.get_item_icon(GEAR[gear]),656,y,1)
		_label(676,y,51,METHODS[gear],16,INK)
		_label(730,y,354,"、".join(zones) if not zones.is_empty() else "—",15,LEAF if not zones.is_empty() else FADED)
		row += 1
	_label(642,365,440,"更易遇到    " + ("、".join(peaks) if not peaks.is_empty() else "无特殊偏好"),15,LEAF)
	_lines(642,400,String(ItemDB.get_item(_fish).desc),15,INK)
	draw_rect(Rect2(641,447,440,2),Color("#d9ac71"))
	var length:=int(_world.fishery.lengths.get(_fish,0))
	var crown:=_world.fishery.crown(_fish)
	_label(642,469,132,"★ 皇冠" if length>=crown else "个人纪录",16,PAPRIKA if length>=crown else FADED)
	if ItemDB.fish_dishes.has(_fish):
		_button("dish",Rect2(778,452,300,35),true,"查看食谱   ·   "+ItemDB.get_item_name(ItemDB.fish_dishes[_fish].output)+"  ›")
	_label(642,497,440,"最大体长  %s     ·     皇冠线  %.1f cm" % ["%.1f cm"%(length/10.0) if length>0 else "未测量",crown/10.0],16,PAPRIKA if length>=crown else LEAF)
	_label(642,522,440,"稀有鱼与皇冠鱼要拉锯，左键或空格命中两拍。" if _fish in _world.fishery.RARE else "Shift + 左键挂饵。渔网对准 4 格内鱼群。",15,INK)
	_label(642,548,440,"蟹笼放在岸边水格，手持饵按 E，满笼再按 E。",15,INK)
	_label(642,574,440,"鱼饵或蚯蚓 4 小时，溪鱼或花蛤 5 小时，海带 6 小时。",15,INK)
	_label(642,599,440,"Shift + E 拆空笼    ·    地图金点为可收蟹笼",14,LEAF)

func _tree_index() -> void:
	_label(32,101,420,"林间采集    ·    %d 种可栽树木" % ItemDB.trees.size(),18,HONEY)
	_label(415,101,176,"绿色为当季可采",14,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var i := 0
	for species: String in ItemDB.trees:
		var profile: Dictionary = ItemDB.trees[species]
		var x := 26+i%2*289
		var y := 128+i/2*86
		_button("tree/"+species,Rect2(x,y,284,81),species==_tree)
		_sprite(ArtDB.get_item_icon(profile.product),x+38,y+39,2)
		_label(x+74,y+25,115,profile.name,18,PAPER)
		var in_season: bool = TimeManager.get_season() in profile.seasons
		_label(x+174,y+25,90,WorldGenerator.Trees.seasons(profile),15,MINT if in_season else HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
		_label(x+74,y+55,201,"%s ×%d   ·   间隔 %d 天" % [ItemDB.get_item_name(profile.product),profile.amount,profile.interval],14,PAPER)
		i += 1
	_center(26,575,572,"纯林中同种树木成片生长，混交林里能找到多种林产。",15,PAPER)
	_center(26,599,572,"瞄准树木按 L 可定位树种，按 E 采收，果实可在制作栏留种。",14,HONEY)

func _tree_entry(profile: Dictionary) -> void:
	_label(643,107,170,profile.name,24,INK)
	_label(803,108,277,profile.habitat,15,LEAF,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 4:
		var season: String = TimeManager.SEASONS[i]
		var ready: bool = season in profile.seasons
		var x := 639+i*112
		_panel(Rect2(x,137,106,157),Color("#e0edaf") if ready else Color("#f9e5b8"),LEAF if season==TimeManager.get_season() else Color("#d6ad66"))
		_center(x,154,106,ItemDB.SEASON_NAMES[season],15,LEAF if ready else FADED)
		var texture := ArtDB.tree_texture(_tree,season)
		var y := 270-texture.get_height()/2
		_sprite(texture,x+53,y,1)
		if ready:
			_sprite(ArtDB.tree_yield(_tree),x+53,y,1)
		_center(x,280,106,"可采" if ready else "休产",13,LEAF if ready else FADED)
	draw_rect(Rect2(640,308,442,48),GOLD)
	_sprite(ArtDB.get_item_icon(profile.product),664,332,2)
	_label(695,332,384,"%s ×%d    ·    %s每 %d 天采收一次" % [ItemDB.get_item_name(profile.product),profile.amount,WorldGenerator.Trees.seasons(profile),profile.interval],17,INK)
	_sprite(ArtDB.get_item_icon(profile.seed),660,386,1)
	_label(686,386,395,"%s   ·   %d 个生长日成树   ·   冬季休眠" % [ItemDB.get_item_name(profile.seed),profile.growth],15,LEAF)
	_sprite(ArtDB.get_item_icon("wood"),660,423,1)
	var drops := "木头 ×%d～%d" % [profile.wood[0],profile.wood[1]]
	for id in profile.timber:
		drops += "、%s ×%d" % [ItemDB.get_item_name(id),profile.timber[id]]
	_label(686,423,394,"伐木    " + drops,15,INK)
	_lines(642,465,profile.tip,15,INK)
	draw_rect(Rect2(641,514,440,2),Color("#d9ac71"))
	_label(642,540,440,"在草地或林地左键栽种，每棵树单独计算成熟日。",15,FADED)
	_label(642,567,440,"采收偶尔得到树种。砍伐成熟树也会带下林产。",15,FADED)
	_label(642,593,440,"秋天采收有机会多得一份。",15,LEAF)

func _lines(x: int, y: int, content: String, px: int, color: Color) -> void:
	var font := get_theme_default_font()
	var line := ""
	for ch in content:
		if font.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > 436:
			_label(x,y,442,line,px,color)
			y += px+6
			line = ""
		line += ch
	_label(x,y,442,line,px,color)
