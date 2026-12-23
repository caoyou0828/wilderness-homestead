extends Node
## 全局偏好与存档分开保存。音量沿用原有 settings.json 的平铺字段。
signal ui_scale_changed
signal camera_scale_changed

const PATH := "user://settings.json"
const UI_MIN := 0.75
const UI_MAX := 1.35
const CAMERA_MIN := 0.70
const CAMERA_MAX := 1.60
const MODES := ["windowed", "borderless", "fullscreen"]

var ui_scale := 1.0
var camera_scale := 1.0
var soft_light := true
var display_mode := "windowed"
var intro_voice_lang := "zh" # "zh" | "en" | "off"
var favorites: Array[String] = []
var dev_mode_unlocked := false
var dev_mode_enabled := false
var audio := {"muted": false, "master_volume": 0.85, "bgm_volume": 0.65, "sfx_volume": 0.85, "ambient_volume": 0.70}
var _dirty := false
var _delay := 0.0

func _ready() -> void:
	set_process(false)
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(PATH):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(PATH)) != OK or not parser.data is Dictionary:
		return
	var data: Dictionary = parser.data
	for key in audio:
		if key == "muted":
			audio[key] = bool(data.get(key, false))
		else:
			audio[key] = _read_scale(data, key, float(audio[key]), 0.0, 1.0)
	ui_scale = _read_scale(data, "ui_scale", 1.0, UI_MIN, UI_MAX)
	camera_scale = _read_scale(data, "camera_scale", 1.0, CAMERA_MIN, CAMERA_MAX)
	soft_light=bool(data.get("soft_light",true))
	var lang_val = data.get("intro_voice_lang", "zh")
	if lang_val is String and lang_val in ["zh", "en", "off"]:
		intro_voice_lang = lang_val
	if data.get("favorites") is Array:
		for key in data.favorites:
			if key is String and not key.is_empty() and not favorites.has(key):
				favorites.append(key)
	dev_mode_unlocked = bool(data.get("dev_mode_unlocked", false))
	dev_mode_enabled = bool(data.get("dev_mode_enabled", false))
	if dev_mode_enabled:
		dev_mode_unlocked = true
	if not OS.has_feature("web") and data.get("display_mode") in MODES and data.display_mode != "windowed":
		apply_display_mode(data.display_mode, false)

func _read_scale(data: Dictionary, key: String, fallback: float, low: float, high: float) -> float:
	var value = data.get(key, fallback)
	if (value is int or value is float) and is_finite(value):
		return clampf(value, low, high)
	return fallback

func toggle_favorite(key: String) -> void:
	if favorites.has(key):
		favorites.erase(key)
	else:
		favorites.append(key)
	save()

func set_dev_mode_unlocked(value: bool) -> void:
	if dev_mode_unlocked == value:
		return
	dev_mode_unlocked = value
	save()

func set_dev_mode_enabled(value: bool) -> void:
	var changed := (dev_mode_enabled != value) or (value and not dev_mode_unlocked)
	dev_mode_enabled = value
	if value:
		dev_mode_unlocked = true
	if changed:
		save()

func set_ui_scale(value: float) -> void:
	ui_scale = clampf(value, UI_MIN, UI_MAX)
	ui_scale_changed.emit()
	queue_save()

func set_camera_scale(value: float) -> void:
	camera_scale = clampf(value, CAMERA_MIN, CAMERA_MAX)
	camera_scale_changed.emit()
	queue_save()

func set_intro_voice_lang(lang: String) -> void:
	if lang in ["zh", "en", "off"]:
		intro_voice_lang = lang
		queue_save()

func queue_save() -> void:
	_dirty = true
	_delay = 0.3
	set_process(true)

func _process(delta: float) -> void:
	_delay -= delta
	if _delay <= 0.0:
		save()

func _exit_tree() -> void:
	if _dirty:
		save()

func save() -> void:
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	var data := audio.duplicate()
	data.merge({
		"ui_scale": ui_scale,
		"camera_scale": camera_scale,
		"soft_light": soft_light,
		"display_mode": display_mode,
		"intro_voice_lang": intro_voice_lang,
		"favorites": favorites,
		"dev_mode_unlocked": dev_mode_unlocked,
		"dev_mode_enabled": dev_mode_enabled
	})
	var staging := PATH + ".tmp"
	var file := FileAccess.open(staging, FileAccess.WRITE)
	if file != null:
		var ok := file.store_string(JSON.stringify(data, "\t"))
		file.flush()
		var status := file.get_error()
		file.close()
		if ok and status == OK and DirAccess.rename_absolute(staging, PATH) == OK:
			_dirty = false
			return
	_dirty = true
	EventBus.toast_requested.emit("偏好设置写入失败，本次修改仅在游戏中生效。", Color("#ff9985"))

func apply_display_mode(mode_name: String, persist: bool = true) -> void:
	if OS.has_feature("web"):
		display_mode = "fullscreen" if mode_name in ["fullscreen", "borderless"] else "windowed"
		if DisplayServer.get_name() != "headless":
			GameManager.set_web_fullscreen(display_mode == "fullscreen")
		if persist:
			save()
		return
	display_mode = mode_name if mode_name in MODES else "windowed"
	if DisplayServer.get_name() != "headless":
		match display_mode:
			"windowed":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				var scr := DisplayServer.screen_get_usable_rect()
				var target := Vector2i(mini(1280, scr.size.x - 40), mini(720, scr.size.y - 60))
				if target.x >= 640 and target.y >= 360:
					DisplayServer.window_set_size(target)
					DisplayServer.window_set_position(scr.position + (scr.size - target) / 2)
			"borderless":
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			"fullscreen":
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	if persist:
		save()
