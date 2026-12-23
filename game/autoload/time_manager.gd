extends Node
## 时间、四季轮换（春/夏/秋/冬，每季 30 天）、昼夜光影曲线与天气循环管理器

const DAY_DURATION := 360.0
const DELIVERY_MINUTE := 140.0 # 从清晨 06:00 起算，08:20 到货
const DUSK_START := 0.60
const NIGHT_START := 0.75
const DAYS_PER_SEASON := 30
const SEASONS := ["spring", "summer", "autumn", "winter"]

var day: int = 1
var time_of_day: float = 0.05 # 0.0 = 清晨 06:00
var weather: String = "sunny" # "sunny" | "rainy" | "snowy"
var prev_weather: String = "sunny"
var paused: bool = true
var speed_multiplier: float = 1.0

var _last_phase: String = "day"
var _last_season: String = "spring"

func reset_for_new_game() -> void:
	day = 1
	time_of_day = 0.05
	weather = "sunny"
	prev_weather = "sunny"
	speed_multiplier = 1.0
	_last_phase = get_phase()
	_last_season = get_season()
	EventBus.season_changed.emit(_last_season)
	EventBus.weather_changed.emit(weather)
	EventBus.time_updated.emit(day, time_of_day, _last_phase)

func load_state(d: Dictionary) -> void:
	day = maxi(1, int(d.get("day", 1)))
	time_of_day = clampf(float(d.get("time_of_day", 0.05)), 0.0, 0.999)
	weather = String(d.get("weather", "sunny"))
	prev_weather = String(d.get("prev_weather", "sunny"))
	speed_multiplier = 1.0
	_last_phase = get_phase()
	_last_season = get_season()
	EventBus.season_changed.emit(_last_season)
	EventBus.weather_changed.emit(weather)
	EventBus.time_updated.emit(day, time_of_day, _last_phase)

func serialize() -> Dictionary:
	return {
		"day": day,
		"days_per_season": DAYS_PER_SEASON,
		"time_of_day": time_of_day,
		"weather": weather,
		"prev_weather": prev_weather
	}

func _process(delta: float) -> void:
	if paused or GameManager.ui_modal_open or DevMode.is_time_frozen():
		return
	time_of_day += (delta * speed_multiplier) / DAY_DURATION
	if time_of_day >= 1.0:
		var saved := advance_to_next_morning(false)
		EventBus.transition_requested.emit("dawn", {
			"title": "夜深拂晓 · %s 第 %d 天（%s）" % [get_season_cn(), get_season_day(), get_weather_cn()],
			"sub": SaveManager.result_text(saved), "save_failed": not saved
		})
		return
	var cur_phase := get_phase()
	if cur_phase != _last_phase:
		_last_phase = cur_phase
		if cur_phase == "dusk":
			EventBus.toast_requested.emit("黄昏降临，记得准备篝火或火把。", Color("#ffb74d"))
		elif cur_phase == "night":
			EventBus.toast_requested.emit("夜晚来临！请待在光源附近或回帐篷休息。", Color("#ef5350"))
	EventBus.time_updated.emit(day, time_of_day, cur_phase)

func season_on(date: int) -> String:
	var idx := ((maxi(1, date) - 1) / DAYS_PER_SEASON) % SEASONS.size()
	return SEASONS[idx]

func get_season() -> String:
	return season_on(day)

func get_year() -> int:
	return (day - 1) / (DAYS_PER_SEASON * SEASONS.size()) + 1

func get_season_day() -> int:
	return ((day - 1) % DAYS_PER_SEASON) + 1

func get_season_cn() -> String:
	return String(ItemDB.SEASON_NAMES.get(get_season(), "春季"))

func get_phase() -> String:
	if time_of_day < DUSK_START:
		return "day"
	elif time_of_day < NIGHT_START:
		return "dusk"
	return "night"

func get_phase_cn() -> String:
	match get_phase():
		"day":
			return "白天"
		"dusk":
			return "黄昏"
		_:
			return "夜晚"

func get_weather_cn() -> String:
	match weather:
		"rainy":
			return "雨天"
		"snowy":
			return "大雪"
		_:
			return "晴天"

func is_raining() -> bool:
	return weather == "rainy"

func is_snowing() -> bool:
	return weather == "snowy"

func is_wet_weather() -> bool:
	# 春夏秋降雨、冬季融雪均视为自然湿润农田
	return weather == "rainy" or weather == "snowy"

func was_wet_yesterday() -> bool:
	return prev_weather == "rainy" or prev_weather == "snowy"

func is_night() -> bool:
	return get_phase() == "night"

func can_sleep() -> bool:
	return time_of_day >= DUSK_START

# 使用连续的游戏分钟保存发酵、烘焙进度，跨天、跨年、读档和加速都共用同一时钟。
func game_minutes() -> float:
	return (day-1)*1440.0 + time_of_day*1440.0

func get_clock_string() -> String:
	var total_minutes := int(floor(time_of_day * 24.0 * 60.0)) + 6 * 60
	var hours := (total_minutes / 60) % 24
	var mins := (total_minutes % 60 / 10) * 10
	return "%02d:%02d" % [hours, mins]

func night_weight() -> float:
	# 与生存判定解耦，灯火在黄昏渐亮，日出前渐隐。
	var t := time_of_day
	if t < 0.12:
		return 0.32 * (1.0 - smoothstep(0.0, 0.075, t))
	return smoothstep(0.54, NIGHT_START, t) * (1.0 - 0.68 * smoothstep(0.93, 1.0, t))

func get_ambient_color() -> Color:
	var season := get_season()
	var noon := Color("#fcfff7")
	var dawn := Color("#f4c8ab")
	var sunset := Color("#ffbf95")
	var twilight := Color("#8a709a")
	var midnight := Color("#414a77")
	match season:
		"summer":
			noon = Color("#fff9df")
			sunset = Color("#ffa768")
		"autumn":
			noon = Color("#fff1dd")
			sunset = Color("#ffc294")
		"winter":
			noon = Color("#e4f0ff")
			dawn = Color("#dbcde3")
			sunset = Color("#e6b4bc")
			midnight = Color("#495583")
	if is_wet_weather():
		noon = noon.lerp(Color("#8faad1") if is_raining() else Color("#bbcde3"), 0.68)
		sunset = sunset.lerp(Color("#817caa"), 0.62)
		dawn = dawn.lerp(Color("#9aafd2"), 0.7)
		twilight = twilight.darkened(0.13)
		midnight = midnight.darkened(0.12)
	var t := time_of_day
	if t < 0.105:
		return dawn.lerp(noon, smoothstep(0.0, 0.105, t))
	if t < 0.60:
		return noon.lerp(sunset, smoothstep(0.46, 0.60, t))
	if t < 0.682:
		return sunset.lerp(twilight, smoothstep(0.60, 0.682, t))
	if t < NIGHT_START:
		return twilight.lerp(midnight, smoothstep(0.682, NIGHT_START, t))
	return midnight.lerp(dawn, smoothstep(0.93, 1.0, t))

func _roll_weather_for_season(season: String) -> String:
	var r := randf()
	match season:
		"spring":
			return "rainy" if r < 0.35 else "sunny"
		"summer":
			return "rainy" if r < 0.15 else "sunny"
		"autumn":
			return "rainy" if r < 0.20 else "sunny"
		"winter":
			return "snowy" if r < 0.35 else "sunny"
	return "sunny"

func advance_to_next_morning(slept_in_tent: bool) -> bool:
	day += 1
	time_of_day = 0.04
	_last_phase = "day"
	var cur_season := get_season()
	var season_switched := (cur_season != _last_season)
	if season_switched:
		_last_season = cur_season
		EventBus.season_changed.emit(cur_season)
	prev_weather = weather
	weather = _roll_weather_for_season(cur_season)
	EventBus.weather_changed.emit(weather)
	EventBus.time_updated.emit(day, time_of_day, _last_phase)
	return GameManager.settle_new_day(slept_in_tent, season_switched)

func set_time_of_day_dev(t: float) -> void:
	time_of_day = clampf(t, 0.0, 0.99)
	_last_phase = get_phase()
	EventBus.time_updated.emit(day, time_of_day, _last_phase)

func set_weather_dev(new_weather: String) -> void:
	if not (new_weather in ["sunny", "rainy", "snowy"]):
		return
	weather = new_weather
	EventBus.weather_changed.emit(weather)

func jump_to_day_dev(target_day: int) -> void:
	day = maxi(1, target_day)
	time_of_day = 0.05
	_last_phase = "day"
	var cur_season := get_season()
	var season_switched := (cur_season != _last_season)
	if season_switched:
		_last_season = cur_season
		EventBus.season_changed.emit(cur_season)
	prev_weather = weather
	weather = _roll_weather_for_season(cur_season)
	EventBus.weather_changed.emit(weather)
	EventBus.time_updated.emit(day, time_of_day, _last_phase)
	if GameManager.world_node != null:
		GameManager.world_node.on_new_day(day, is_wet_weather(), cur_season)
