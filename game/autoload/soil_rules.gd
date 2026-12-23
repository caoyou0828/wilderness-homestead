class_name SoilRules
extends RefCounted
## 地块存储整数地力。作物用 1/10 个生长日累加，避免截掉半速或加速部分。
const DEFAULT := 50
const GIANT_MIN := 90
const GIANTS := {"radish":"giant_radish","summer_melon":"giant_melon","pumpkin":"giant_pumpkin","winter_cabbage":"giant_cabbage"}

static func average(plant: Dictionary) -> int:
	var days:=int(plant.get("wet_days",0))
	return int(plant.get("soil_sum",0))/days if days>0 else 0

static func giant_eligible(plant: Dictionary) -> bool:
	return plant.get("mature",false) and not plant.get("prize_claimed",false) and average(plant)>=GIANT_MIN
const BANDS := ["贫瘠","普通","肥沃"]
const TOOLS := {"hand":"手摘","hoe":"锄头","sickle":"镰刀"}
const QUALITY_NAMES := ["无星", "★", "★★", "★★★"]
const PRICES := [100, 125, 160, 200]
# 无星、一星、二星、三星，按本茬生长期间的平均地力判定。
const ODDS := [[79,16,4,1],[54,32,12,2],[10,25,43,22]]

static func band(fertility: int) -> int:
	return 0 if fertility < 30 else (1 if fertility < 70 else 2)

static func label(fertility: int) -> String:
	return "%s %d" % [BANDS[band(fertility)],fertility]

static func rate(c: Dictionary, fertility: int) -> int:
	if fertility < int(c.get("min_fertility",0)):
		return 5
	return 12 if fertility >= 70 else 10

static func harvest_delta(c: Dictionary) -> int:
	return int(c.get("soil_return",0)) - int(c.get("soil_cost",0))

static func quality_name(q: int) -> String:
	return QUALITY_NAMES[clampi(q,0,3)]

static func grade(fertility: int, roll: int) -> int:
	var weights: Array = ODDS[band(fertility)]
	var threshold := 0
	for i in 4:
		threshold += int(weights[i])
		if roll < threshold:
			return i
	return 3

static func progress(plant: Dictionary) -> int:
	return int(plant.get("days_grown",0))*10 + int(plant.get("tenths",0))

static func remaining(c: Dictionary, plant: Dictionary, fertility: int) -> int:
	if plant.get("mature", false):
		return 0
	var target := int(c.regrow_days if plant.get("regrowing",false) else c.grow_days)
	return maxi(1, ceili(float(target*10-progress(plant))/rate(c,fertility)))

static func grow(c: Dictionary, plant: Dictionary, fertility: int, duck_bonus := false) -> void:
	if plant.get("mature",false):
		return
	var goal := int(c.regrow_days if plant.get("regrowing",false) else c.grow_days)*10
	var step := rate(c,fertility)
	if duck_bonus:
		var bonus := int(plant.get("duck_fraction",0))+step*15
		step += bonus/100
		plant.duck_fraction = bonus%100
	var amount := mini(goal, progress(plant)+step)
	plant["days_grown"] = amount / 10
	plant["tenths"] = amount % 10
	plant["soil_sum"] = int(plant.get("soil_sum",0)) + fertility
	plant["wet_days"] = int(plant.get("wet_days",0)) + 1
	plant["mature"] = amount >= goal
	if plant.mature:
		plant["quality"] = grade(average(plant),randi_range(0,99))

static func reset_cycle(plant: Dictionary) -> void:
	for key in ["quality","soil_sum","wet_days","tenths","duck_fraction","prize_claimed"]:
		plant.erase(key)

static func harvest_tip(c: Dictionary) -> String:
	match c.get("harvest_tool"):
		"hoe": return "锄头左键挖取"
		"sickle": return "镰刀左键收割"
	return "右键 / E 采收"

static func crop_requirements(c: Dictionary) -> String:
	var minimum := "%d" % c.min_fertility if c.min_fertility>0 else "不限"
	return "%s    ·    最低地力 %s    ·    每次采收地力 %+d" % [harvest_tip(c),minimum,harvest_delta(c)]

static func fertilizer_preview(item: Dictionary, fertility: int, plant: Dictionary) -> String:
	if fertility>=100:
		return "地力 100 · 已满，不消耗肥料"
	var after := mini(100,fertility+int(item.fertility_bonus))
	var info := "[左键] %s    地力 %d → %d（%s）" % [item.name,fertility,after,BANDS[band(after)]]
	if plant.is_empty():
		return info
	if plant.get("mature",false):
		return info+"    本茬星级已定"
	var c := ItemDB.get_crop(plant.id)
	if not ItemDB.is_crop_in_season(plant.id,TimeManager.get_season()):
		return info+"    休眠中"
	var before_rate := rate(c,fertility)*10
	var after_rate := rate(c,after)*10
	if before_rate==after_rate:
		return info+"    生长速度 %d%%" % after_rate
	return info+"    生长速度 %d%% → %d%%" % [before_rate,after_rate]
