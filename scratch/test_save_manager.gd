## test_save_manager.gd — Phase 6A SaveManager & Settings Persistence Tests
## Uses isolated user://p6a_test_* filenames only and cleans up its own artifacts.
extends SceneTree

const TEST_SAVE := "user://p6a_test_savegame.json"
const TEST_TEMP := "user://p6a_test_savegame.tmp"
const TEST_BAK := "user://p6a_test_savegame.bak"
const TEST_SETTINGS := "user://p6a_test_settings.cfg"

var passed: int = 0
var failed: int = 0


func assert_true(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] " + msg)
	else:
		failed += 1
		printerr("  [FAIL] " + msg)


func _cleanup_test_files() -> void:
	for p in [
		TEST_SAVE, TEST_TEMP, TEST_BAK, TEST_SETTINGS,
		TEST_SETTINGS + ".bak", TEST_SETTINGS + ".tmp", TEST_SETTINGS + ".old",
		TEST_SETTINGS + ".copytmp", TEST_SETTINGS + ".bak.copytmp",
		TEST_SAVE + ".old", TEST_SAVE + ".copytmp", TEST_SAVE + ".tmp",
		TEST_BAK + ".old", TEST_BAK + ".copytmp"
	]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _exit_tree() -> void:
	_cleanup_test_files()
	var sm = root.get_node_or_null("SaveManager") if root else null
	if sm:
		sm._debug_fail_next_settings_rename = false
		sm._debug_fail_next_heal_copy = false
		sm._settings_dirty = false
		sm.auto_persist_settings = false
		sm.reset_default_paths()


func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.flush()
		f.close()


func _init() -> void:
	print("=== PHASE 6A: SAVEMANAGER & SETTINGS PERSISTENCE SUITE ===")
	call_deferred("_run_all")


func _run_all() -> void:
	change_scene_to_file("res://scene/levels/nexus_city.tscn")
	await process_frame
	await process_frame

	var sm = root.get_node_or_null("SaveManager")
	var mf = root.get_node_or_null("MissionFlow")
	assert_true(sm != null and mf != null, "SaveManager and MissionFlow autoloads present")

	_cleanup_test_files()
	sm.set_storage_paths(TEST_SAVE, TEST_TEMP, TEST_BAK, TEST_SETTINGS)

	# 1. Missing save
	assert_true(not sm.has_valid_save(), "1. has_valid_save() is false when save file is missing")
	var missing_res: Dictionary = sm.read_save_data()
	assert_true(not bool(missing_res.get("ok", true)) and bool(missing_res.get("missing", false)),
		"1b. read_save_data() reports missing cleanly without error crash")

	# 2. Valid save write / read
	var write_res: Dictionary = sm.write_save_data({
		"active_mission_id": "M01",
		"slot_tag": "slot_alpha",
		"flags": {"clues": 3}
	})
	assert_true(bool(write_res.get("ok", false)), "2. write_save_data() succeeds cleanly")
	assert_true(not FileAccess.file_exists(TEST_TEMP), "2b. Temp file removed after atomic rename")
	assert_true(sm.has_valid_save(), "2c. has_valid_save() true after write")
	var read_res: Dictionary = sm.read_save_data()
	assert_true(bool(read_res.get("ok", false)) and int(read_res["data"].get("schema_version", 0)) == 1 and read_res["data"].get("slot_tag", "") == "slot_alpha",
		"2d. read_save_data() returns matching schema_version=1 and payload")

	# 3. Invalid JSON (primary corrupt, no backup yet)
	_cleanup_test_files()
	_write_raw(TEST_SAVE, "{ broken_json: [1, 2, ")
	assert_true(not sm.has_valid_save(), "3. has_valid_save() false for malformed JSON without backup")
	var corrupt_res: Dictionary = sm.read_save_data()
	assert_true(not bool(corrupt_res.get("ok", true)) and not String(corrupt_res.get("error", "")).is_empty(),
		"3b. read_save_data() fails cleanly on corrupted JSON with diagnostic error")

	# 4. Invalid root type
	_cleanup_test_files()
	_write_raw(TEST_SAVE, "[1, 2, 3]")
	assert_true(not sm.has_valid_save(), "4. has_valid_save() rejects JSON Array root")
	var root_res: Dictionary = sm.read_save_data()
	assert_true(not bool(root_res.get("ok", true)) and "Invalid save root type" in String(root_res.get("error", "")),
		"4b. read_save_data() rejects non-Dictionary root")

	# 5. Unsupported schema version (also verify backup does not silently overwrite future save)
	_cleanup_test_files()
	sm.write_save_data({"slot_tag": "v1_old"})
	sm.write_save_data({"slot_tag": "v1_bak_source"}) # Creates backup of v1_old
	_write_raw(TEST_SAVE, JSON.stringify({"schema_version": 99, "slot_tag": "future_v99"}))
	assert_true(not sm.has_valid_save(), "5. has_valid_save() rejects unsupported schema version 99")
	var ver_res: Dictionary = sm.read_save_data()
	assert_true(not bool(ver_res.get("ok", true)) and "Unsupported schema version" in String(ver_res.get("error", "")),
		"5b. read_save_data() reports unsupported schema version clearly")
	var raw_future := FileAccess.get_file_as_string(TEST_SAVE)
	assert_true("future_v99" in raw_future, "5c. Future/unsupported save file is preserved untouched")

	# 6. Backup recovery when primary becomes corrupted
	_cleanup_test_files()
	sm.write_save_data({"slot_tag": "backup_slot_A"})
	sm.write_save_data({"slot_tag": "primary_slot_B"}) # Backup now holds backup_slot_A
	_write_raw(TEST_SAVE, "{corrupt_after_power_loss")
	assert_true(sm.has_valid_save(), "6. has_valid_save() stays true via valid backup when primary corrupts")
	var sig_capture: Array = [false, "unset"]
	var sig_cb := func(ok_val: bool, err_val: String) -> void:
		sig_capture[0] = ok_val
		sig_capture[1] = err_val
	sm.save_loaded.connect(sig_cb)
	var rec_res: Dictionary = sm.read_save_data()
	sm.save_loaded.disconnect(sig_cb)
	assert_true(bool(rec_res.get("ok", false)) and bool(rec_res.get("recovered_from_backup", false)),
		"6b. read_save_data() marks recovered_from_backup=true")
	assert_true(rec_res["data"].get("slot_tag", "") == "backup_slot_A",
		"6c. Recovered exact previous valid save from backup")
	assert_true(String(rec_res.get("error", "")) == "" and not String(rec_res.get("warning", "")).is_empty() and bool(rec_res.get("healed_primary", false)),
		"6d2. Backup recovery normalizes error='', populates warning, sets healed_primary=true")
	assert_true(sig_capture[0] == true and String(sig_capture[1]) == "",
		"6d3. Backup recovery emits save_loaded(true, '')")
	var post_rec: Dictionary = sm.read_save_data()
	assert_true(bool(post_rec.get("ok", false)) and not bool(post_rec.get("recovered_from_backup", true)),
		"6d. Primary save healed automatically on disk from backup")

	# 7. Failed write does not destroy previous valid save
	_cleanup_test_files()
	sm.write_save_data({"slot_tag": "safe_existing"})
	var bad_ver_write: Dictionary = sm.write_save_data({"schema_version": 42, "slot_tag": "bad"})
	assert_true(not bool(bad_ver_write.get("ok", true)), "7. Invalid schema write fails cleanly")
	sm.temp_path = "user://nonexistent_dir_p6a_xyz/blocked.tmp"
	var bad_io_write: Dictionary = sm.write_save_data({"slot_tag": "unwritable_tmp"})
	sm.temp_path = TEST_TEMP
	assert_true(not bool(bad_io_write.get("ok", true)), "7b. Unwritable temp path write fails cleanly")
	var intact_res: Dictionary = sm.read_save_data()
	assert_true(bool(intact_res.get("ok", false)) and intact_res["data"].get("slot_tag", "") == "safe_existing",
		"7c. Previous valid save remains intact after failed writes")

	# 8 & 9 & 10. Settings missing defaults, invalid validation, and MissionFlow save/load
	_cleanup_test_files()
	sm.auto_persist_settings = true
	var def_settings: Dictionary = sm.load_settings()
	assert_true(is_equal_approx(float(def_settings["master_volume_db"]), 0.0) and is_equal_approx(float(def_settings["mouse_sensitivity_scale"]), 1.0) and not bool(def_settings["fullscreen_enabled"]),
		"9. Missing settings file cleanly returns defaults (0.0 dB, 1.0x, windowed)")

	_write_raw(TEST_SETTINGS, "[audio]\nmaster_volume_db=99.0\n[controls]\nmouse_sensitivity_scale=-4.5\n[display]\nfullscreen_enabled=\"invalid_string\"\n")
	var clamped_s: Dictionary = sm.load_settings()
	assert_true(is_equal_approx(float(clamped_s["master_volume_db"]), 0.0) and is_equal_approx(float(clamped_s["mouse_sensitivity_scale"]), 0.4) and not bool(clamped_s["fullscreen_enabled"]),
		"10. Out-of-range settings clamped and invalid types rejected safely")

	_write_raw(TEST_SETTINGS, "[audio]\nmaster_volume_db=\"bad\"\n[controls]\nmouse_sensitivity_scale=9.5\n")
	var clamped_s2: Dictionary = sm.load_settings()
	assert_true(is_equal_approx(float(clamped_s2["master_volume_db"]), 0.0) and is_equal_approx(float(clamped_s2["mouse_sensitivity_scale"]), 2.0),
		"10b. Corrupt float string falls back to default and upper sensitivity clamps to 2.0")

	_cleanup_test_files()
	var pre_writes: int = sm.settings_write_count
	mf.set_audio_volume_db(-14.0)
	mf.set_mouse_sensitivity_scale(1.65)
	mf.set_fullscreen_enabled(true)
	assert_true(sm.settings_write_count == pre_writes and not FileAccess.file_exists(TEST_SETTINGS),
		"8a. Rapid setting updates debounce instead of synchronous per-change writes")
	await create_timer(0.35).timeout
	assert_true(sm.settings_write_count == pre_writes + 1 and FileAccess.file_exists(TEST_SETTINGS),
		"8. MissionFlow rapid setting updates coalesce into one debounced write to settings.cfg")
	mf.set_audio_volume_db(-9.0)
	var flush_res: Dictionary = sm.flush_pending_settings()
	assert_true(bool(flush_res.get("ok", false)) and bool(flush_res.get("flushed", false)) and is_equal_approx(float(sm.load_settings()["master_volume_db"]), -9.0),
		"8d. flush_pending_settings() commits dirty settings immediately on shutdown")
	mf.set_audio_volume_db(-14.0)
	sm.flush_pending_settings()
	mf._applying_saved_settings = true
	mf.master_volume_db = 0.0
	mf.mouse_sensitivity_scale = 1.0
	mf.fullscreen_enabled = false
	mf._applying_saved_settings = false
	mf.apply_saved_settings()
	assert_true(is_equal_approx(mf.master_volume_db, -14.0) and is_equal_approx(mf.mouse_sensitivity_scale, 1.65) and mf.fullscreen_enabled == true,
		"8b. MissionFlow.apply_saved_settings() loads and applies persisted settings")
	if AudioServer.bus_count > 0:
		assert_true(is_equal_approx(AudioServer.get_bus_volume_db(0), -14.0), "8c. Loaded audio volume applied to AudioServer")

	# 11. Delete save removes save/temp/bak and preserves settings
	sm.write_save_data({"slot_tag": "to_delete"})
	sm.write_save_data({"slot_tag": "to_delete_2"})
	var del_res: Dictionary = sm.delete_save()
	assert_true(bool(del_res.get("ok", false)) and not sm.has_valid_save(), "11. delete_save() clears primary and backup saves")
	assert_true(FileAccess.file_exists(TEST_SETTINGS), "11b. delete_save() preserves user settings.cfg")

	# 12. New Game / restart_case never deletes settings
	mf.reset_full_case_state(false)
	mf.restart_case(true)
	await process_frame
	await process_frame
	assert_true(FileAccess.file_exists(TEST_SETTINGS), "12. New Game / restart_case preserves settings file")
	var after_ng: Dictionary = sm.load_settings()
	assert_true(is_equal_approx(float(after_ng["master_volume_db"]), -14.0) and is_equal_approx(float(after_ng["mouse_sensitivity_scale"]), 1.65) and bool(after_ng["fullscreen_enabled"]),
		"12b. Saved preferences remain intact after New Game reset")

	# 13. Settings backup recovery when primary settings.cfg corrupts
	_cleanup_test_files()
	sm.save_settings({"master_volume_db": -11.0, "mouse_sensitivity_scale": 1.4, "fullscreen_enabled": true})
	sm.save_settings({"master_volume_db": -3.0, "mouse_sensitivity_scale": 0.8, "fullscreen_enabled": false}) # Backs up -11.0
	_write_raw(TEST_SETTINGS, "[broken_cfg\nmaster_volume_db=")
	var rec_cfg: Dictionary = sm.load_settings()
	assert_true(is_equal_approx(float(rec_cfg["master_volume_db"]), -11.0) and is_equal_approx(float(rec_cfg["mouse_sensitivity_scale"]), 1.4) and bool(rec_cfg["fullscreen_enabled"]),
		"13. Corrupt settings.cfg recovers prior valid preferences from settings.cfg.bak")
	assert_true(not sm.last_warning.is_empty() and sm.last_error == "",
		"13b. Settings backup recovery sets warning cleanly without error")

	# 14. Failed settings rename rollback preserves prior valid settings.cfg
	_cleanup_test_files()
	sm.save_settings({"master_volume_db": -6.0, "mouse_sensitivity_scale": 1.2, "fullscreen_enabled": false})
	sm._debug_fail_next_settings_rename = true
	var fail_cfg_save: Dictionary = sm.save_settings({"master_volume_db": -25.0, "mouse_sensitivity_scale": 1.9, "fullscreen_enabled": true})
	var after_fail_cfg: Dictionary = sm.load_settings()
	assert_true(not bool(fail_cfg_save.get("ok", true)) and is_equal_approx(float(after_fail_cfg["master_volume_db"]), -6.0) and is_equal_approx(float(after_fail_cfg["mouse_sensitivity_scale"]), 1.2),
		"14. Failed settings.cfg rename preserves previous valid settings via rollback")

	# 15. Malformed non-numeric/null schema_version classified as corruption (recovers from backup)
	_cleanup_test_files()
	sm.write_save_data({"slot_tag": "valid_bak_v1"})
	sm.write_save_data({"slot_tag": "valid_primary_v1"})
	_write_raw(TEST_SAVE, JSON.stringify({"schema_version": "corrupt_str", "slot_tag": "bad_str"}))
	assert_true(sm.has_valid_save(), "15. Non-numeric schema_version treated as corrupt (backup eligible)")
	var bad_ver_rec: Dictionary = sm.read_save_data()
	assert_true(bool(bad_ver_rec.get("ok", false)) and bool(bad_ver_rec.get("recovered_from_backup", false)) and bad_ver_rec["data"].get("slot_tag", "") == "valid_bak_v1",
		"15b. Non-numeric schema_version recovers cleanly from valid backup")
	var null_val: Dictionary = sm.validate_save_dictionary({"schema_version": null})
	assert_true(not bool(null_val.get("ok", true)) and not bool(null_val.get("unsupported_version", true)),
		"15c. Null schema_version rejected as malformed (unsupported_version=false)")

	# 16. Failed backup self-heal leaves error='' and healed_primary=false with temp cleanup
	_cleanup_test_files()
	sm.write_save_data({"slot_tag": "heal_fail_bak"})
	sm.write_save_data({"slot_tag": "heal_fail_pri"})
	_write_raw(TEST_SAVE, "{corrupt_for_heal_test")
	sm._debug_fail_next_heal_copy = true
	var heal_fail_res: Dictionary = sm.read_save_data()
	assert_true(bool(heal_fail_res.get("ok", false)) and bool(heal_fail_res.get("recovered_from_backup", false)) and not bool(heal_fail_res.get("healed_primary", true)),
		"16. Backup recovery succeeds even if healing primary write fails (healed_primary=false)")
	assert_true(String(heal_fail_res.get("error", "")) == "" and not String(heal_fail_res.get("warning", "")).is_empty() and not FileAccess.file_exists(TEST_SAVE + ".copytmp"),
		"16b. Failed primary heal preserves error='', reports warning, cleans .copytmp")

	# 17. delete_save() cleans .copytmp and .old artifacts while keeping settings + settings backup
	_cleanup_test_files()
	sm.save_settings({"master_volume_db": -5.0, "mouse_sensitivity_scale": 1.1, "fullscreen_enabled": false})
	sm.save_settings({"master_volume_db": -8.0, "mouse_sensitivity_scale": 1.3, "fullscreen_enabled": true})
	_write_raw(TEST_SAVE + ".old", "old_artifact")
	_write_raw(TEST_SAVE + ".copytmp", "copytmp_artifact")
	_write_raw(TEST_BAK + ".copytmp", "bak_copytmp_artifact")
	sm.delete_save()
	assert_true(not FileAccess.file_exists(TEST_SAVE + ".old") and not FileAccess.file_exists(TEST_SAVE + ".copytmp") and not FileAccess.file_exists(TEST_BAK + ".copytmp"),
		"17. delete_save() removes stale .old and .copytmp save artifacts")
	assert_true(FileAccess.file_exists(TEST_SETTINGS) and FileAccess.file_exists(TEST_SETTINGS + ".bak"),
		"17b. delete_save() preserves both settings.cfg and settings.cfg.bak")

	# Restore clean defaults and clean up isolated test artifacts only
	_cleanup_test_files()
	sm._settings_dirty = false
	sm.auto_persist_settings = false
	mf._applying_saved_settings = true
	mf.set_audio_volume_db(0.0)
	mf.set_mouse_sensitivity_scale(1.0)
	mf.set_fullscreen_enabled(false)
	mf._applying_saved_settings = false
	sm.reset_default_paths()

	print("SAVE MANAGER RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	quit(1 if failed > 0 else 0)
