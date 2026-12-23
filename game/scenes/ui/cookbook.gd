extends "res://scenes/ui/book_base.gd"
signal fire_craft_requested(dish: String)
## 随身手册只读取现有配方，点击半成品可沿生产链回溯。查阅期间不改变投料。
const TABS := {
	"cookpot": "锅中菜", "classic": "家常菜", "grain_mill": "研磨",
	"kneading_board": "揉面", "pickle_crock": "腌制", "fryer": "油炸",
	"bakery": "烘焙", "dairy": "乳品", "compost_bin": "堆肥", "campfire": "篝火"
}
const BUFFS := {"warm":"暖身", "cool":"清凉", "hunger_save":"耐饿", "speed":"加速", "feast":"盛宴", "seaglow":"海萤照明", "angler":"钓手专注"}
const PER_PAGE := 14
var station := "cookpot"
var index := 0
var rows: Array = []
var history: Array[Dictionary] = []

var _loaded_station := ""
var _loaded_items: Array = []
var _family_example: Dictionary = {}

func open_modal(group := "cookpot", target := {}, contents := []) -> void:
	GameManager.ui_modal_open = true
	visible = true
	history.clear()
	_loaded_station = group
	_loaded_items = contents
	_family_example = {}
	var dish := String(target.get("output",""))
	if group=="cookpot" and not dish.is_empty() and not ItemDB.sources.has(dish):
		group = "classic"
		if target.has("ingredients"):
			_family_example[dish] = target.ingredients
	_select(group if TABS.has(group) else "cookpot", dish, target.get("ingredients",[]))

func _per_page() -> int:
	return 8 if station=="compost_bin" else PER_PAGE

func _entries(tab: String) -> Array:
	if tab=="campfire":
		return ItemDB.fire_recipes
	return ItemDB.cookpot_recipes if tab=="classic" else ItemDB.preparations[tab]

func _select(tab: String, item_id := "", inputs := []) -> void:
	station = tab
	rows = _entries(tab)
	if tab=="classic" and not _family_example.is_empty():
		rows = rows.duplicate(true)
		for r in rows:
			if _family_example.has(r.output):
				r.example = _family_example[r.output]
	index = 0
	for j in rows.size():
		if rows[j].output==item_id and (inputs.is_empty() or tab=="classic" or inputs==rows[j].ingredients):
			index = j
			break
	queue_redraw()

func _activate(key: String) -> void:
	var arg := key.get_slice("/",1)
	match key.get_slice("/",0):
		"fire":
			if station=="campfire":
				fire_craft_requested.emit(rows[index].output)
		"tab":
			history.clear()
			_select(arg)
		"slot":
			index = int(arg)
		"link":
			history.append({"tab":station,"index":index})
			_select(ItemDB.sources[arg], arg)
		"use":
			var r: Dictionary = ItemDB.uses[rows[index].output][int(arg)]
			history.append({"tab":station,"index":index})
			_select(r.station,r.output,r.ingredients)
		"back":
			var previous: Dictionary = history.pop_back()
			_select(previous.tab)
			index = previous.index
		"prev", "next":
			index = (index/_per_page()+(-1 if key=="prev" else 1))*_per_page()
	queue_redraw()

func _button(key: String, box: Rect2, name_text: String) -> void:
	_regions[key] = box
	_panel(box, LEAF if key==_hover else EDGE, HONEY)
	_center(box.position.x,box.get_center().y,box.size.x,name_text,14,PAPER)

func _draw() -> void:
	_book_frame()
	_sprite(ArtDB.get_item_icon("tomato_noodles"),46,38,2)
	_label(80,37,200,"农庄美食手册",24,PAPER)
	_label(286,38,484,"点选配方查看用料，点击带箭头的原料追溯做法",16,HONEY)
	_label(770,38,198,"K / Esc   合上手册",14,Color("#f0c896"),HORIZONTAL_ALIGNMENT_RIGHT)
	var x := 16
	for tab in TABS:
		var key := "tab/"+String(tab)
		_regions[key] = Rect2(x,73,105,43)
		_panel(_regions[key],LEAF if tab==station else Color("#693931"),HONEY if tab==station or key==_hover else EDGE)
		_sprite(ArtDB.get_item_icon("meatballs" if tab=="classic" else tab),x+18,95,1)
		_center(x+30,94,73,"%s  %d" % [TABS[tab],_entries(tab).size()],15,PAPER)
		x += 109
	_draw_index()
	_draw_recipe(rows[index])

func _draw_index() -> void:
	_panel(Rect2(15,125,486,495),DARK,Color("#b76438"))
	var page := index/_per_page()
	var pages := ceili(float(rows.size())/_per_page())
	var single := rows.size()<=8 or station=="compost_bin"
	for i in range(page*_per_page(),mini((page+1)*_per_page(),rows.size())):
		var r: Dictionary = rows[i]
		var k := i%_per_page()
		var x := 26 if single else 26+234*(k%2)
		var y := 136 + (k*54 if single else k/2*60)
		var key := "slot/%d" % i
		var box := Rect2(x,y,464 if single else 230,50 if single else 56)
		_regions[key] = box
		_panel(box,LEAF if i==index else Color("#623630"), HONEY if key==_hover or i==index else Color("#854731"))
		_sprite(ArtDB.get_item_icon(r.output),x+30,y+int(box.size.y/2),2)
		var label := ItemDB.get_item_name(r.output)
		if int(r.get("count",1))>1:
			label += " ×%d" % r.count
		_label(x+57,y+int(box.size.y/2),169,label,16,PAPER)
		if single:
			var ingredients: Array = r.example if station=="classic" else r.ingredients
			_label(x+213,y+25,240,KitchenRules.names(ingredients),13,HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
	if pages>1:
		if page>0:
			_button("prev",Rect2(29,565,100,37),"上一页")
		if page<pages-1:
			_button("next",Rect2(387,565,100,37),"下一页")
		_center(138,583,240,"第 %d / %d 页    ·    共 %d 道" % [page+1,pages,rows.size()],15,HONEY)
	else:
		_center(25,590,466,"家常菜列出一种示例搭配，可更换同类配料" if station=="classic" else "同一种成品可有多种配方，按每批实际产量列出",14,HONEY)

func _draw_recipe(r: Dictionary) -> void:
	_panel(Rect2(509,125,596,495),PAPER,Color("#bd703e"),3)
	var item := ItemDB.get_item(r.output)
	var count := int(r.get("count",1))
	var ingredients: Array = r.example if station=="classic" else r.ingredients
	var machine := "cookpot" if station=="classic" else station
	_panel(Rect2(527,143,82,82),Color("#f9d89e"),Color("#c68c51"))
	_sprite(ArtDB.get_item_icon(r.output),568,184,3)
	_label(625,160,348,"%s ×%d" % [item.name,count],23,INK)
	_label(625,191,445,"%s  ·  %s  ·  每份 %d 金" % [ItemDB.get_item_name(machine),KitchenRules.estimate(int(r.get("minutes",KitchenRules.FAMILY_MINUTES if station=="classic" else 0))),ItemDB.get_sell_price(r.output)],15,FADED)
	if not history.is_empty():
		_button("back",Rect2(989,142,98,32),"返回上级")
	var summary := String(item.desc)
	if item.has("hunger"):
		summary = "饱食 +%d    生命 +%d" % [item.hunger,item.get("hp",0)]
		if item.has("buff"):
			summary += "    %s %d 秒" % [BUFFS[item.buff],item.buff_duration]
	_label(625,215,459,summary,14,LEAF)
	draw_rect(Rect2(530,237,552,2),Color("#cf9b5f"))
	_label(532,259,195,"示例配料" if station=="classic" else "每批用料",17,INK)
	_label(747,259,250,"来源",15,FADED)
	var count_tray := machine==_loaded_station and not _loaded_items.is_empty()
	_label(914,259,163,"盘内＋背包 / 需要" if count_tray else "背包 / 需要",14,FADED,HORIZONTAL_ALIGNMENT_RIGHT)
	var amounts := KitchenRules.amounts(ingredients)
	var shortage := []
	var y := 278
	for id in amounts:
		var box := Rect2(527,y,560,47)
		var key := "link/"+String(id)
		var link := ItemDB.sources.has(id)
		if link:
			_regions[key] = box
		draw_rect(box,Color("#f8d28c") if key==_hover else Color("#f7dfb4"))
		_sprite(ArtDB.get_item_icon("fiber" if id==KitchenRules.ORGANIC else id),552,y+23,2)
		_label(580,y+23,153,KitchenRules.ingredient_name(id),16,INK)
		var source := "干草、野花、蘑菇、苹果或作物" if id==KitchenRules.ORGANIC else KitchenRules.source(id)
		_label(747,y+23,223,source+("  › 查看" if link else ""),14,LEAF if link else FADED)
		var have := KitchenRules.inventory_count(id)
		if count_tray:
			for placed in _loaded_items:
				if id==placed or (id==KitchenRules.ORGANIC and KitchenRules.is_organic(placed)):
					have += 1
		for i in range(amounts[id]-have):
			shortage.append(id)
		_label(971,y+23,102,"%d / %d" % [have,amounts[id]],15,LEAF if have>=amounts[id] else Color("#ad4534"),HORIZONTAL_ALIGNMENT_RIGHT)
		y += 52
	if station=="campfire":
		_button("fire",Rect2(891,464,187,39),"在制作工坊中查看")
		var perk := "靠近燃烧的篝火，在工坊制作。"
		if item.get("buff")=="seaglow":
			perk = "随身照亮 4.5 格，防止黑暗侵袭。"
		elif item.get("buff")=="angler":
			perk = "垂钓少等三成，收竿多 0.8 秒。"
		_label(532,449,545,perk,15,LEAF)
	else:
		_draw_uses(r.output,y)
	if station=="classic":
		_label(532,502,550,r.hint,14,FADED)
	elif station=="compost_bin":
		_label(532,502,550,"任意有机料可以混合。堆肥在耕地上使用，每份地力 +25。",14,LEAF)
	elif station=="campfire":
		_label(532,484,348,"材料齐全" if shortage.is_empty() else "还缺  "+KitchenRules.names(shortage),14,LEAF if shortage.is_empty() else Color("#ad4534"))
	else:
		_label(532,502,550,"材料数量齐全，可在对应设备中制作。" if shortage.is_empty() else "还缺  "+KitchenRules.names(shortage),14,LEAF if shortage.is_empty() else FADED)
	_panel(Rect2(527,527,560,76),Color("#f3d49e"),Color("#d7a366"))
	_sprite(ArtDB.get_item_icon(machine),566,565,2)
	for craft in ItemDB.recipes:
		if craft.output!=machine:
			continue
		var parts: Array[String] = []
		for id in craft.ingredients:
			parts.append("%s ×%d" % [ItemDB.get_item_name(id),craft.ingredients[id]])
		_label(604,552,472,"建造%s    ·    %s" % [ItemDB.get_item_name(machine),"Tab 徒手制作" if craft.station=="hand" else "靠近工作台按 Tab"],16,INK)
		_label(604,580,470,"、".join(parts),14,FADED)
		break

# 从配料追到原料，也能跳到使用当前成品的后续配方。
func _draw_uses(output: String, y: int) -> void:
	var next_steps: Array = ItemDB.uses.get(output,[])
	if next_steps.is_empty() or y>=480:
		return
	_label(531,y+10,540,"还能做什么   ·   点击查看下一道配方",14,FADED)
	for i in mini(next_steps.size(),3*((490-y-20)/35)):
		var recipe: Dictionary = next_steps[i]
		var key := "use/%d" % i
		var box := Rect2(527+(i%3)*188,y+21+(i/3)*35,184,32)
		_regions[key] = box
		_panel(box,Color("#f8d28c") if key==_hover else Color("#fae5b5"),Color("#d3a065"),1)
		_sprite(ArtDB.get_item_icon(recipe.output),int(box.position.x)+19,int(box.get_center().y),1)
		var name_text := ItemDB.get_item_name(recipe.output)
		if int(recipe.count)>1:
			name_text += " ×%d" % recipe.count
		_label(box.position.x+37,box.get_center().y,142,name_text+"  ›",14,LEAF)
