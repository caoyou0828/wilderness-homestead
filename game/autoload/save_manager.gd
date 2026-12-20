extends Node
## 存档协调层。各槽独立，读旧档时仅迁移内存副本。
const Files := preload("res://systems/storage/save_files.gd")
const SAVE_DIR := Files.DIRECTORY
const MAX_SLOTS := Files.SLOT_COUNT
var files := Files.new()
var last_error := ""
var loaded_backup := 0
var _web_import_cb: Variant = null
var _pending_import_slot: int = 1

const LEGACY_CROP_DAYS := {
	"radish": 2, "berry_crop": 4, "wheat": 3, "summer_melon": 4,
	"pumpkin": 6, "winter_cabbage": 3
}

func get_slot_path(slot: int) -> String:
	return files.path(slot)

func has_save(slot: int) -> bool:
	return files.occupied(slot)

func _fail(message: String) -> bool:
	last_error = message
	EventBus.toast_requested.emit(message, Color("#ff9185"))
	return false

func auto_save() -> bool:
	if not GameManager.in_game or GameManager.world_node == null:
		return _fail("当前没有可保存的世界。")
	if DevMode.is_autosave_disabled():
		last_error = ""
		return true
	return save_game(GameManager.active_save_slot, true)

func save_game(slot: int, is_auto: bool = false) -> bool:
	if GameManager.world_node == null or not GameManager.in_game:
		return _fail("当前没有可保存的世界。")
	var payload := {
		"meta": {
			"version": ProjectSettings.get_setting("application/config/version", "0.1"),
			"saved_at": Time.get_datetime_string_from_system(false, true),
			"seed": GameManager.world_seed,
			"day": TimeManager.day,
			"gold": GameManager.gold
		},
		"time": TimeManager.serialize(),
		"player": GameManager.serialize_player(),
		"world": GameManager.world_node.serialize_world_deltas()
	}
	if not files.commit(slot, payload):
		return _fail("槽位 %d 保存失败：%s" % [slot, files.error])
	last_error = ""
	GameManager.active_save_slot = slot
	EventBus.game_saved.emit(slot)
	if not is_auto:
		EventBus.toast_requested.emit("进度已保存至存档槽 %d" % slot, Color("#81c784"))
	return true

func result_text(success: bool) -> String:
	if success and DevMode.is_autosave_disabled():
		return "DEV · 已跳过自动存档（未写入磁盘）"
	if success:
		return "✓ 已自动保存至存档槽 %d" % GameManager.active_save_slot
	return "保存失败 · 请按 Esc 重新保存或换一个槽位"

func _read_with_fallback(slot: int, copy: int = 0) -> Dictionary:
	if not files.valid_slot(slot) or copy < 0 or copy > Files.BACKUP_COUNT:
		return {}
	# 明确选择特定备份时不再改读其他版本。
	var end := copy + 1 if copy > 0 else Files.BACKUP_COUNT + 1
	for index in range(copy, end):
		var data := files.read(slot, index)
		if not data.is_empty():
			migrate_calendar(data)
			return {"data": data, "copy": index}
	return {}

func load_save_data(slot: int, copy: int = 0) -> Dictionary:
	var found := _read_with_fallback(slot, copy)
	loaded_backup = int(found.get("copy", 0))
	return found.get("data", {})

# 仅迁移读入内存的副本。保留旧存档的年份、季节、季内日和果树距上次采摘的天数。
func migrate_calendar(data: Dictionary) -> void:
	var clock: Dictionary = data.get("time", {})
	if not clock.has("day"):
		return
	var length := maxi(1, int(clock.get("days_per_season", 8)))
	var current := TimeManager.DAYS_PER_SEASON
	if length == current:
		return
	var elapsed := maxi(0, int(clock.day) - 1)
	var date := elapsed / length * current + mini(elapsed % length, current - 1) + 1
	var shift := date - int(clock.day)
	clock["days_per_season"] = current
	clock["day"] = date
	if data.has("meta"):
		data.meta["day"] = date
	var modified: Dictionary = data.get("world", {}).get("modified_chunks", {})
	for chunk in modified.values():
		# 老版六种作物的生长周期较短，按进度比例换算，保留成熟状态。
		if length == 8:
			for crop in chunk.get("crops", {}).values():
				var cid := String(crop.get("id", ""))
				if not LEGACY_CROP_DAYS.has(cid):
					continue
				var duration := int(ItemDB.get_crop(cid).grow_days)
				var fraction := float(crop.get("days_grown", 0)) / float(LEGACY_CROP_DAYS[cid])
				crop["days_grown"] = duration if crop.get("mature", false) else clampi(roundi(duration * fraction), 0, duration-1)
		for prop in chunk.get("props", {}).values():
			if prop.has("picked_day"):
				prop["picked_day"] = int(prop.picked_day) + shift

func get_slot_summary(slot: int, copy: int = 0) -> Dictionary:
	var found := _read_with_fallback(slot, copy)
	if found.is_empty():
		return {"exists": false, "occupied": has_save(slot), "slot": slot}
	var meta: Dictionary = found.data.meta
	return {
		"exists": true, "occupied": true, "slot": slot, "copy": found.copy,
		"day": int(meta.get("day", found.data.time.day)),
		"gold": int(meta.get("gold", 0)),
		"seed": int(meta.get("seed", 0)),
		"saved_at": String(meta.get("saved_at", ""))
	}

func has_backups(slot: int) -> bool:
	for index in range(1, Files.BACKUP_COUNT + 1):
		if FileAccess.file_exists(files.path(slot, index)):
			return true
	return false

func delete_save(slot: int) -> bool:
	if not files.erase(slot):
		return _fail(files.error)
	last_error = ""
	return true

func is_web() -> bool:
	return OS.has_feature("web")

func validate_save_dict(data: Variant) -> bool:
	return Files.Schema.accepts(data)

func export_slot_json(slot: int, copy: int = 0) -> String:
	var found := _read_with_fallback(slot, copy)
	if found.is_empty():
		return ""
	return JSON.stringify(found.data, "\t")

func import_slot_json(slot: int, json_text: String) -> Dictionary:
	var target_slot := clampi(slot, 1, MAX_SLOTS)
	var trimmed := json_text.strip_edges()
	if trimmed.is_empty():
		return {"ok": false, "slot": target_slot, "error": "存档文件为空"}
	var parser := JSON.new()
	if parser.parse(trimmed) != OK or not validate_save_dict(parser.data):
		return {"ok": false, "slot": target_slot, "error": "无效的存档 JSON 格式或缺少必要字段"}
	var parsed: Dictionary = parser.data
	migrate_calendar(parsed)
	if not files.commit(target_slot, parsed):
		return {"ok": false, "slot": target_slot, "error": files.error}
	last_error = ""
	var meta: Dictionary = parsed.get("meta", {})
	var clock: Dictionary = parsed.get("time", {})
	var day := int(meta.get("day", clock.get("day", 1)))
	var gold := int(meta.get("gold", 0))
	var msg := "已导入存档至 槽位 %d（第 %d 天 · %d 金，旧进度已自动备份）" % [target_slot, day, gold]
	EventBus.save_slots_changed.emit(target_slot, msg, true)
	if GameManager.in_game:
		EventBus.toast_requested.emit(msg, Color("#81c784"))
	return {"ok": true, "slot": target_slot, "day": day, "gold": gold, "message": msg}

func download_slot_on_web(slot: int, copy: int = 0) -> bool:
	var target_slot := clampi(slot, 1, MAX_SLOTS)
	var json_str := export_slot_json(target_slot, copy)
	if json_str.is_empty():
		var err_msg := "槽位 %d 无可导出的有效存档" % target_slot
		EventBus.save_slots_changed.emit(target_slot, err_msg, false)
		if GameManager.in_game:
			EventBus.toast_requested.emit(err_msg, Color("#ff9185"))
		return false
	if not is_web():
		return false
	var filename := "riftmist_slot_%d.json" % target_slot
	JavaScriptBridge.download_buffer(json_str.to_utf8_buffer(), filename, "application/json")
	var ok_msg := "已导出 槽位 %d（%s，可与桌面版互通）" % [target_slot, filename]
	EventBus.save_slots_changed.emit(target_slot, ok_msg, true)
	if GameManager.in_game:
		EventBus.toast_requested.emit(ok_msg, Color("#81c784"))
	return true

func request_import_slot_on_web(slot: int) -> bool:
	if not is_web():
		return false
	_pending_import_slot = clampi(slot, 1, MAX_SLOTS)
	if _web_import_cb == null:
		_web_import_cb = JavaScriptBridge.create_callback(_on_web_import_file)
	JavaScriptBridge.eval("""
		(function() {
			if (!window.HomesteadWeb) { window.HomesteadWeb = {}; }
			if (typeof window.HomesteadWeb.pickSaveFile !== 'function') {
				window.HomesteadWeb.pickSaveFile = function(cb) {
					var input = document.createElement('input');
					input.type = 'file';
					input.accept = '.json,application/json';
					input.style.display = 'none';
					input.onchange = function(ev) {
						var file = ev.target.files && ev.target.files[0];
						if (input.parentNode) { input.parentNode.removeChild(input); }
						if (!file) { return; }
						var reader = new FileReader();
						reader.onload = function(e) {
							cb(String(e.target.result || ''), String(file.name || ''));
						};
						reader.onerror = function() {
							cb('', String(file.name || ''));
						};
						reader.readAsText(file, 'utf-8');
					};
					document.body.appendChild(input);
					input.click();
				};
			}
		})();
	""", true)
	var win = JavaScriptBridge.get_interface("window")
	if win == null or win.HomesteadWeb == null:
		return false
	win.HomesteadWeb.pickSaveFile(_web_import_cb)
	return true

func _on_web_import_file(args: Array) -> void:
	var text := String(args[0]) if args.size() > 0 else ""
	var res := import_slot_json(_pending_import_slot, text)
	if not bool(res.get("ok", false)):
		var err_msg := "导入失败：" + String(res.get("error", "未知错误"))
		EventBus.save_slots_changed.emit(_pending_import_slot, err_msg, false)
		if GameManager.in_game:
			EventBus.toast_requested.emit(err_msg, Color("#ff9185"))
