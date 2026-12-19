extends SceneTree
## Headless check for SaveSchema-validated JSON export/import, backup rotation, lazy BGM synth, and Web CJK font setup.

const MusicLibrary := preload("res://systems/audio/music_library.gd")

var failures := 0

func check(cond: bool, reason: String) -> void:
	if not cond:
		push_error("save_transfer_check FAILED: " + reason)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var sm = root.get_node("SaveManager")
	var gm = root.get_node("GameManager")
	var slot := 3
	var backups := {}
	for copy in range(sm.Files.BACKUP_COUNT + 1):
		var p: String = sm.files.path(slot, copy)
		if FileAccess.file_exists(p):
			backups[p] = FileAccess.get_file_as_string(p)
	sm.delete_save(slot)

	# 1. Invalid inputs must be rejected by SaveSchema
	check(not sm.validate_save_dict("not a dict"), "non-dict rejected")
	check(not sm.validate_save_dict({"meta": {}}), "incomplete save dict rejected")
	var bad_empty: Dictionary = sm.import_slot_json(slot, "   ")
	check(not bool(bad_empty.get("ok", true)), "empty text import rejected")
	var bad_json: Dictionary = sm.import_slot_json(slot, "{broken")
	check(not bool(bad_json.get("ok", true)), "malformed json import rejected")

	# 2. Schema-valid legacy 8-day save imports cleanly, migrates calendar (8 -> 30 days/season), and round-trips
	var legacy_save := {
		"meta": {
			"version": "0.1",
			"saved_at": "2026-01-01 08:00:00",
			"seed": 424242,
			"day": 9,
			"gold": 321
		},
		"time": {
			"day": 9,
			"days_per_season": 8,
			"time_of_day": 0.25,
			"weather": "sunny"
		},
		"player": {
			"gold": 321,
			"hp": 100.0,
			"hunger": 150.0,
			"selected_slot": 0,
			"inventory": [{"id": "radish_seed", "count": 2}, null]
		},
		"world": {
			"landscape_version": 1,
			"in_interior": false,
			"explored_chunks": ["0,0"],
			"interior_structures": {},
			"drops": [],
			"ranch": {"serial": 1, "day": 9, "pet": 0, "herd": {}, "yards": {}, "nests": {}},
			"modified_chunks": {
				"0,0": {
					"tiles": [],
					"props": {},
					"fertility": {},
					"structures": {},
					"crops": {
						"1,1": {"id": "wheat", "days_grown": 2, "water_bank": 1.0, "quality": 0, "mature": false}
					}
				}
			}
		}
	}
	var res: Dictionary = sm.import_slot_json(slot, JSON.stringify(legacy_save))
	check(bool(res.get("ok", false)), "valid save import succeeds: " + String(res.get("error", "")))
	check(int(res.get("day", 0)) == 31, "legacy summer day 1 migrated to 30-day calendar (day 31)")
	check(int(res.get("gold", 0)) == 321, "gold preserved on import")

	var exported: String = sm.export_slot_json(slot)
	check(not exported.is_empty(), "exported json non-empty")
	var reparsed = JSON.parse_string(exported)
	check(sm.validate_save_dict(reparsed), "exported json passes SaveSchema validation")
	check(int(reparsed.get("meta", {}).get("seed", 0)) == 424242, "seed round-tripped")
	check(int(reparsed.get("time", {}).get("days_per_season", 0)) == 30, "migrated days_per_season persisted")

	# 3. Second import over same slot rotates previous save into .bak1 automatically
	var updated_save: Dictionary = reparsed.duplicate(true)
	updated_save.meta.gold = 999
	updated_save.player.gold = 999
	var res2: Dictionary = sm.import_slot_json(slot, JSON.stringify(updated_save))
	check(bool(res2.get("ok", false)), "second import overwrites cleanly")
	check(sm.has_backups(slot), "previous save rotated into history backup on import")
	var bak_summary: Dictionary = sm.get_slot_summary(slot, 1)
	check(bool(bak_summary.get("exists", false)) and int(bak_summary.get("gold", 0)) == 321, "backup 1 preserves prior gold")

	# 4. Single-threaded MusicLibrary lazy synthesis (Web mode path)
	var music := MusicLibrary.new()
	music._can_thread = false
	music.prepare()
	check(music._cache.is_empty(), "single-threaded prepare does not block by synthesizing all tracks")
	var spring_track := music.get_track("spring")
	check(spring_track is AudioStreamWAV, "single-threaded get_track synthesizes requested track on demand")
	check(music._cache.size() == 1, "only requested track is cached")

	# 5. Web CJK font installation check (verifies subset font when present in Web CI)
	var has_web_font := false
	for p in gm.WEB_FONT_PATHS:
		if ResourceLoader.exists(p) or FileAccess.file_exists(p):
			has_web_font = true
			break
	if has_web_font:
		check(gm.install_web_font(true), "install_web_font(true) loads generated CJK font")
		check(ThemeDB.fallback_font != null, "ThemeDB.fallback_font remains valid after install")
		var width := ThemeDB.fallback_font.get_string_size("裂雾群岛漂流录").x
		check(width > 10.0, "CJK glyphs measure non-zero width with web font")

	# Restore original slot state
	sm.delete_save(slot)
	for p in backups:
		var rf := FileAccess.open(p, FileAccess.WRITE)
		if rf != null:
			rf.store_string(backups[p])
			rf.close()

	if failures == 0:
		print("save_transfer_check: ALL CHECKS PASSED")
		quit(0)
	else:
		push_error("save_transfer_check: %d failure(s)" % failures)
		quit(1)
