## SaveManager — Phase 6A Hardened Versioned Persistence & Settings Foundation
## Handles atomic JSON progression saves (schema v1), backup recovery,
## debounced persistent user preferences via ConfigFile, and rollback-safe file replacement.
extends Node

signal save_completed(success: bool, error_message: String)
signal save_loaded(success: bool, error_message: String)
signal settings_loaded(settings: Dictionary)

const SCHEMA_VERSION: int = 1
const SETTINGS_DEBOUNCE_SEC: float = 0.25

const DEFAULT_SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_SETTINGS_BACKUP_PATH := "user://settings.cfg.bak"
const DEFAULT_SAVE_PATH := "user://savegame.json"
const DEFAULT_TEMP_PATH := "user://savegame.tmp"
const DEFAULT_BACKUP_PATH := "user://savegame.bak"

const DEFAULT_MASTER_VOLUME_DB: float = 0.0
const MIN_VOLUME_DB: float = -30.0
const MAX_VOLUME_DB: float = 0.0

const DEFAULT_MOUSE_SENS_SCALE: float = 1.0
const MIN_MOUSE_SENS_SCALE: float = 0.4
const MAX_MOUSE_SENS_SCALE: float = 2.0

const DEFAULT_FULLSCREEN_ENABLED: bool = false

static var instance = null

var settings_path: String = DEFAULT_SETTINGS_PATH
var settings_backup_path: String = DEFAULT_SETTINGS_BACKUP_PATH
var save_path: String = DEFAULT_SAVE_PATH
var temp_path: String = DEFAULT_TEMP_PATH
var backup_path: String = DEFAULT_BACKUP_PATH

## Disabled automatically during --script / --smoke-test / --perf-check runs unless explicitly enabled
## so automated tests never overwrite the player's real user://settings.cfg.
var auto_persist_settings: bool = true

var last_error: String = ""
var last_warning: String = ""
var last_recovery_used_backup: bool = false
var settings_write_count: int = 0

var _settings_dirty: bool = false
var _pending_settings: Dictionary = {}
var _settings_debounce_timer: Timer = null
var _debug_fail_next_settings_rename: bool = false
var _debug_fail_next_heal_copy: bool = false


func _init() -> void:
	instance = self
	auto_persist_settings = not _is_automated_cli_run()


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	auto_persist_settings = not _is_automated_cli_run()
	_ensure_settings_timer()


func _ensure_settings_timer() -> void:
	if _settings_debounce_timer and is_instance_valid(_settings_debounce_timer):
		return
	_settings_debounce_timer = Timer.new()
	_settings_debounce_timer.name = "SettingsDebounceTimer"
	_settings_debounce_timer.one_shot = true
	_settings_debounce_timer.wait_time = SETTINGS_DEBOUNCE_SEC
	_settings_debounce_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_debounce_timer.ignore_time_scale = true
	_settings_debounce_timer.timeout.connect(_on_settings_debounce_timeout)
	add_child(_settings_debounce_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _settings_dirty and auto_persist_settings:
			flush_pending_settings()


func _exit_tree() -> void:
	if _settings_debounce_timer and is_instance_valid(_settings_debounce_timer):
		if not _settings_debounce_timer.is_stopped():
			_settings_debounce_timer.stop()
	if _settings_dirty and auto_persist_settings:
		flush_pending_settings()


func _is_automated_cli_run() -> bool:
	var all_args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg in all_args:
		if arg == "--script" or arg == "--smoke-test" or arg == "--perf-check":
			return true
	return false


func set_storage_paths(p_save: String, p_temp: String, p_backup: String, p_settings: String, p_settings_backup: String = "") -> void:
	save_path = p_save
	temp_path = p_temp
	backup_path = p_backup
	settings_path = p_settings
	if not p_settings_backup.is_empty():
		settings_backup_path = p_settings_backup
	elif not p_settings.is_empty():
		settings_backup_path = p_settings + ".bak"
	else:
		settings_backup_path = ""


func reset_default_paths() -> void:
	save_path = DEFAULT_SAVE_PATH
	temp_path = DEFAULT_TEMP_PATH
	backup_path = DEFAULT_BACKUP_PATH
	settings_path = DEFAULT_SETTINGS_PATH
	settings_backup_path = DEFAULT_SETTINGS_BACKUP_PATH


func get_default_settings() -> Dictionary:
	return {
		"master_volume_db": DEFAULT_MASTER_VOLUME_DB,
		"mouse_sensitivity_scale": DEFAULT_MOUSE_SENS_SCALE,
		"fullscreen_enabled": DEFAULT_FULLSCREEN_ENABLED,
	}


func sanitize_settings(raw: Dictionary) -> Dictionary:
	var clean := get_default_settings()

	if raw.has("master_volume_db"):
		var v = raw["master_volume_db"]
		if (v is float or v is int) and is_finite(float(v)):
			clean["master_volume_db"] = clampf(float(v), MIN_VOLUME_DB, MAX_VOLUME_DB)

	if raw.has("mouse_sensitivity_scale"):
		var s = raw["mouse_sensitivity_scale"]
		if (s is float or s is int) and is_finite(float(s)):
			clean["mouse_sensitivity_scale"] = clampf(float(s), MIN_MOUSE_SENS_SCALE, MAX_MOUSE_SENS_SCALE)

	if raw.has("fullscreen_enabled"):
		var f = raw["fullscreen_enabled"]
		if f is bool:
			clean["fullscreen_enabled"] = f

	return clean


func _read_config_settings(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"ok": false, "missing": true, "error": "Settings file missing.", "settings": get_default_settings()}

	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return {"ok": false, "missing": false, "error": "Failed to parse '%s' (err=%d)." % [path, err], "settings": get_default_settings()}

	var raw := {}
	if cfg.has_section_key("audio", "master_volume_db"):
		raw["master_volume_db"] = cfg.get_value("audio", "master_volume_db", DEFAULT_MASTER_VOLUME_DB)
	if cfg.has_section_key("controls", "mouse_sensitivity_scale"):
		raw["mouse_sensitivity_scale"] = cfg.get_value("controls", "mouse_sensitivity_scale", DEFAULT_MOUSE_SENS_SCALE)
	if cfg.has_section_key("display", "fullscreen_enabled"):
		raw["fullscreen_enabled"] = cfg.get_value("display", "fullscreen_enabled", DEFAULT_FULLSCREEN_ENABLED)

	return {"ok": true, "missing": false, "error": "", "settings": sanitize_settings(raw)}


func load_settings() -> Dictionary:
	last_error = ""
	last_warning = ""
	var defaults := get_default_settings()

	var primary := _read_config_settings(settings_path)
	if bool(primary.get("ok", false)):
		var clean: Dictionary = primary["settings"]
		settings_loaded.emit(clean)
		return clean

	# Recover from valid backup if primary settings file is missing or corrupt.
	var bak := _read_config_settings(settings_backup_path)
	if bool(bak.get("ok", false)):
		var bak_clean: Dictionary = bak["settings"]
		var heal_err := _copy_file(settings_backup_path, settings_path)
		if heal_err != OK:
			last_warning = "Settings recovered from backup, but primary settings heal failed (err=%d)." % heal_err
		else:
			last_warning = "Settings unavailable/corrupt (%s); recovered from backup." % String(primary.get("error", ""))
		push_warning("[SaveManager] " + last_warning)
		settings_loaded.emit(bak_clean)
		return bak_clean

	if not bool(primary.get("missing", false)):
		last_warning = String(primary.get("error", "Corrupted settings file; using defaults."))
		push_warning("[SaveManager] " + last_warning)

	settings_loaded.emit(defaults)
	return defaults


func save_settings(raw_settings: Dictionary) -> Dictionary:
	last_error = ""
	last_warning = ""
	if settings_path.is_empty():
		last_error = "Settings path is empty."
		return {"ok": false, "error": last_error, "settings": get_default_settings()}

	var clean := sanitize_settings(raw_settings)
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume_db", clean["master_volume_db"])
	cfg.set_value("controls", "mouse_sensitivity_scale", clean["mouse_sensitivity_scale"])
	cfg.set_value("display", "fullscreen_enabled", clean["fullscreen_enabled"])

	var tmp_cfg := settings_path + ".tmp"
	var err := cfg.save(tmp_cfg)
	if err != OK:
		_remove_file_if_exists(tmp_cfg)
		last_error = "Failed to write temporary settings file '%s' (err=%d)." % [tmp_cfg, err]
		push_error("[SaveManager] " + last_error)
		return {"ok": false, "error": last_error, "settings": clean}

	# Reopen temporary settings file to validate before replacing primary or backup.
	var tmp_verify := _read_config_settings(tmp_cfg)
	if not bool(tmp_verify.get("ok", false)):
		_remove_file_if_exists(tmp_cfg)
		last_error = "Settings verification failed for '%s': %s" % [tmp_cfg, String(tmp_verify.get("error", ""))]
		push_error("[SaveManager] " + last_error)
		return {"ok": false, "error": last_error, "settings": clean}

	# Preserve previous valid settings in settings_backup_path (never overwrite backup with corrupt settings).
	if not settings_backup_path.is_empty() and FileAccess.file_exists(settings_path):
		var prev_verify := _read_config_settings(settings_path)
		if bool(prev_verify.get("ok", false)):
			var bak_err := _copy_file(settings_path, settings_backup_path)
			if bak_err != OK:
				_remove_file_if_exists(tmp_cfg)
				last_error = "Failed updating settings backup '%s' (err=%d)." % [settings_backup_path, bak_err]
				push_error("[SaveManager] " + last_error)
				return {"ok": false, "error": last_error, "settings": clean}

	var fail_sim := _debug_fail_next_settings_rename
	_debug_fail_next_settings_rename = false
	var move_err := ERR_FILE_CANT_WRITE if fail_sim else _replace_file_rollback_safe(tmp_cfg, settings_path)
	if move_err != OK:
		_remove_file_if_exists(tmp_cfg)
		last_error = "Failed to commit settings file '%s' (err=%d)." % [settings_path, move_err]
		push_error("[SaveManager] " + last_error)
		return {"ok": false, "error": last_error, "settings": clean}

	settings_write_count += 1
	return {"ok": true, "error": "", "settings": clean}


func save_settings_if_enabled(raw_settings: Dictionary) -> void:
	if not auto_persist_settings:
		return
	_pending_settings = sanitize_settings(raw_settings)
	_settings_dirty = true
	if is_inside_tree():
		_ensure_settings_timer()
		_settings_debounce_timer.start(SETTINGS_DEBOUNCE_SEC)
	else:
		flush_pending_settings()


func _on_settings_debounce_timeout() -> void:
	if _settings_dirty and auto_persist_settings:
		flush_pending_settings()


func flush_pending_settings() -> Dictionary:
	if _settings_debounce_timer and is_instance_valid(_settings_debounce_timer):
		if not _settings_debounce_timer.is_stopped():
			_settings_debounce_timer.stop()
	if not _settings_dirty:
		return {"ok": true, "flushed": false, "error": "", "settings": get_default_settings()}
	var to_write := _pending_settings.duplicate(true)
	_settings_dirty = false
	var res := save_settings(to_write)
	res["flushed"] = true
	return res


func validate_save_dictionary(raw_data: Variant) -> Dictionary:
	if not (raw_data is Dictionary):
		return {"ok": false, "error": "Invalid save root type; expected Dictionary.", "unsupported_version": false, "data": {}}

	var dict := raw_data as Dictionary
	if not dict.has("schema_version"):
		return {"ok": false, "error": "Missing required 'schema_version' field.", "unsupported_version": false, "data": {}}

	var ver_raw = dict["schema_version"]
	var ver_valid_num := (ver_raw is int) or (ver_raw is float and is_finite(float(ver_raw)) and is_equal_approx(float(ver_raw), roundf(float(ver_raw))))
	if not ver_valid_num:
		# Non-numeric / null / NaN / fractional schema_version represents file corruption, not a future schema.
		return {"ok": false, "error": "Malformed 'schema_version' value; save file corrupted.", "unsupported_version": false, "data": {}}

	var ver: int = int(roundf(float(ver_raw)))
	if ver != SCHEMA_VERSION:
		var is_future_schema := ver > SCHEMA_VERSION
		return {
			"ok": false,
			"error": "Unsupported schema version %d (expected %d)." % [ver, SCHEMA_VERSION],
			"unsupported_version": is_future_schema,
			"data": {}
		}

	var normalized := dict.duplicate(true)
	normalized["schema_version"] = ver
	return {"ok": true, "error": "", "unsupported_version": false, "data": normalized}


func _read_and_validate_json_file(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"ok": false, "missing": true, "unsupported_version": false, "error": "File does not exist: '%s'." % path, "data": {}}

	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		var err := FileAccess.get_open_error()
		return {"ok": false, "missing": false, "unsupported_version": false, "error": "Unable to open '%s' for read (err=%d)." % [path, err], "data": {}}

	var text := f.get_as_text()
	f.close()

	if text.strip_edges().is_empty():
		return {"ok": false, "missing": false, "unsupported_version": false, "error": "Save file '%s' is empty." % path, "data": {}}

	var json := JSON.new()
	var parse_err := json.parse(text)
	if parse_err != OK:
		return {
			"ok": false,
			"missing": false,
			"unsupported_version": false,
			"error": "Corrupted JSON in '%s' at line %d: %s" % [path, json.get_error_line(), json.get_error_message()],
			"data": {}
		}

	var check := validate_save_dictionary(json.data)
	check["missing"] = false
	return check


func has_valid_save() -> bool:
	var primary := _read_and_validate_json_file(save_path)
	if bool(primary.get("ok", false)):
		return true
	if bool(primary.get("unsupported_version", false)):
		return false
	var bak := _read_and_validate_json_file(backup_path)
	return bool(bak.get("ok", false))


func write_save_data(data: Variant) -> Dictionary:
	last_error = ""
	last_warning = ""
	last_recovery_used_backup = false

	if not (data is Dictionary):
		last_error = "Save failed: input data must be a Dictionary."
		push_error("[SaveManager] " + last_error)
		save_completed.emit(false, last_error)
		return {"ok": false, "error": last_error, "path": save_path}

	var payload := (data as Dictionary).duplicate(true)
	if not payload.has("schema_version"):
		payload["schema_version"] = SCHEMA_VERSION
	if not payload.has("saved_at_unix"):
		payload["saved_at_unix"] = int(Time.get_unix_time_from_system())

	var pre_check := validate_save_dictionary(payload)
	if not bool(pre_check.get("ok", false)):
		last_error = "Save rejected: " + String(pre_check.get("error", "Invalid save schema"))
		push_error("[SaveManager] " + last_error)
		save_completed.emit(false, last_error)
		return {"ok": false, "error": last_error, "path": save_path}

	var validated_payload: Dictionary = pre_check["data"]
	var json_text := JSON.stringify(validated_payload, "\t")
	if json_text.is_empty():
		last_error = "Save failed: JSON serialization produced empty output."
		push_error("[SaveManager] " + last_error)
		save_completed.emit(false, last_error)
		return {"ok": false, "error": last_error, "path": save_path}

	# Step 1-3: Write to temporary file, flush, and close.
	var tmp_file := FileAccess.open(temp_path, FileAccess.WRITE)
	if tmp_file == null:
		var open_err := FileAccess.get_open_error()
		last_error = "Save failed: unable to open temp file '%s' (err=%d)." % [temp_path, open_err]
		push_error("[SaveManager] " + last_error)
		save_completed.emit(false, last_error)
		return {"ok": false, "error": last_error, "path": save_path}

	tmp_file.store_string(json_text)
	tmp_file.flush()
	var write_err := tmp_file.get_error()
	tmp_file.close()
	if write_err != OK:
		_remove_file_if_exists(temp_path)
		last_error = "Save failed during temp write/flush '%s' (err=%d)." % [temp_path, write_err]
		push_error("[SaveManager] " + last_error)
		save_completed.emit(false, last_error)
		return {"ok": false, "error": last_error, "path": save_path}

	# Step 4: Reopen and validate temporary file before touching existing valid save or backup.
	var tmp_check := _read_and_validate_json_file(temp_path)
	if not bool(tmp_check.get("ok", false)):
		_remove_file_if_exists(temp_path)
		last_error = "Save aborted: temp verification failed (%s)." % String(tmp_check.get("error", ""))
		push_error("[SaveManager] " + last_error)
		save_completed.emit(false, last_error)
		return {"ok": false, "error": last_error, "path": save_path}

	# Step 5: Preserve previous valid primary save as backup (never overwrite valid backup with corrupt primary).
	if FileAccess.file_exists(save_path):
		var prev_check := _read_and_validate_json_file(save_path)
		if bool(prev_check.get("ok", false)):
			var bak_err := _copy_file(save_path, backup_path)
			if bak_err != OK:
				_remove_file_if_exists(temp_path)
				last_error = "Save aborted: failed updating backup '%s' (err=%d)." % [backup_path, bak_err]
				push_error("[SaveManager] " + last_error)
				save_completed.emit(false, last_error)
				return {"ok": false, "error": last_error, "path": save_path}

	# Step 6: Atomically replace primary save with validated temp file (with rollback).
	var replace_err := _replace_file_rollback_safe(temp_path, save_path)
	if replace_err != OK:
		_remove_file_if_exists(temp_path)
		last_error = "Save aborted: failed moving temp '%s' -> '%s' (err=%d)." % [temp_path, save_path, replace_err]
		push_error("[SaveManager] " + last_error)
		save_completed.emit(false, last_error)
		return {"ok": false, "error": last_error, "path": save_path}

	# Step 7: Verify final primary file on disk.
	var final_check := _read_and_validate_json_file(save_path)
	if not bool(final_check.get("ok", false)):
		last_error = "Save verification failed after commit: %s" % String(final_check.get("error", ""))
		push_error("[SaveManager] " + last_error)
		save_completed.emit(false, last_error)
		return {"ok": false, "error": last_error, "path": save_path}

	save_completed.emit(true, "")
	return {"ok": true, "error": "", "path": save_path}


func read_save_data() -> Dictionary:
	last_error = ""
	last_warning = ""
	last_recovery_used_backup = false

	var primary := _read_and_validate_json_file(save_path)
	if bool(primary.get("ok", false)):
		var ok_data: Dictionary = primary["data"]
		save_loaded.emit(true, "")
		return {
			"ok": true,
			"missing": false,
			"recovered_from_backup": false,
			"healed_primary": false,
			"error": "",
			"warning": "",
			"data": ok_data
		}

	# Do not silently overwrite or downgrade a future/unsupported schema file via backup.
	if bool(primary.get("unsupported_version", false)):
		last_error = String(primary.get("error", "Unsupported save version."))
		push_warning("[SaveManager] " + last_error)
		save_loaded.emit(false, last_error)
		return {
			"ok": false,
			"missing": false,
			"recovered_from_backup": false,
			"healed_primary": false,
			"error": last_error,
			"warning": "",
			"data": {}
		}

	# Primary is missing or corrupt — check valid backup recovery.
	var bak := _read_and_validate_json_file(backup_path)
	if bool(bak.get("ok", false)):
		var bak_data: Dictionary = bak["data"]
		var fail_heal := _debug_fail_next_heal_copy
		_debug_fail_next_heal_copy = false
		var heal_err := ERR_FILE_CANT_WRITE if fail_heal else _copy_file(backup_path, save_path)
		var healed := (heal_err == OK)
		last_recovery_used_backup = true
		var notice := ""
		if healed:
			notice = "Primary save unavailable/corrupt (%s); recovered from backup and healed primary save." % String(primary.get("error", ""))
		else:
			notice = "Primary save unavailable/corrupt (%s); recovered from backup, but primary on-disk heal failed (err=%d)." % [String(primary.get("error", "")), heal_err]
		last_warning = notice
		push_warning("[SaveManager] " + notice)
		save_loaded.emit(true, "")
		return {
			"ok": true,
			"missing": false,
			"recovered_from_backup": true,
			"healed_primary": healed,
			"error": "",
			"warning": notice,
			"data": bak_data
		}

	var is_missing := bool(primary.get("missing", false)) and bool(bak.get("missing", false))
	last_error = "No save file present." if is_missing else String(primary.get("error", "Corrupted save file."))
	if not is_missing:
		push_warning("[SaveManager] " + last_error)
	save_loaded.emit(false, last_error)
	return {
		"ok": false,
		"missing": is_missing,
		"recovered_from_backup": false,
		"healed_primary": false,
		"error": last_error,
		"warning": "",
		"data": {}
	}


func delete_save() -> Dictionary:
	last_error = ""
	last_warning = ""
	var errs: Array[String] = []
	var artifacts := [
		save_path,
		temp_path,
		backup_path,
		save_path + ".old",
		save_path + ".copytmp",
		backup_path + ".copytmp",
	]
	for p in artifacts:
		if p.is_empty():
			continue
		var err := _remove_file_if_exists(p)
		if err != OK:
			errs.append("'%s' (err=%d)" % [p, err])

	if not errs.is_empty():
		last_error = "Failed deleting save artifacts: " + ", ".join(errs)
		return {"ok": false, "error": last_error}
	return {"ok": true, "error": ""}


## Windows-safe file replacement: moves existing destination to .old before renaming src -> dst,
## rolling back .old -> dst if rename fails so the destination is never deleted without replacement.
func _replace_file_rollback_safe(src_user_path: String, dst_user_path: String) -> Error:
	if src_user_path.is_empty() or dst_user_path.is_empty() or not FileAccess.file_exists(src_user_path):
		return ERR_FILE_NOT_FOUND

	var src_abs := ProjectSettings.globalize_path(src_user_path)
	var dst_abs := ProjectSettings.globalize_path(dst_user_path)
	var old_user := dst_user_path + ".old"
	var old_abs := ProjectSettings.globalize_path(old_user)
	var moved_old := false

	if FileAccess.file_exists(old_user):
		DirAccess.remove_absolute(old_abs)

	if FileAccess.file_exists(dst_user_path):
		var mv_old_err := DirAccess.rename_absolute(dst_abs, old_abs)
		if mv_old_err != OK:
			return mv_old_err
		moved_old = true

	var rename_err := DirAccess.rename_absolute(src_abs, dst_abs)
	if rename_err != OK:
		if moved_old and FileAccess.file_exists(old_user):
			DirAccess.rename_absolute(old_abs, dst_abs)
		return rename_err

	if moved_old and FileAccess.file_exists(old_user):
		DirAccess.remove_absolute(old_abs)
	return OK


func _copy_file(src_user_path: String, dst_user_path: String) -> Error:
	var src := FileAccess.open(src_user_path, FileAccess.READ)
	if src == null:
		return FileAccess.get_open_error()
	var content := src.get_as_text()
	src.close()

	var copy_tmp := dst_user_path + ".copytmp"
	var dst := FileAccess.open(copy_tmp, FileAccess.WRITE)
	if dst == null:
		return FileAccess.get_open_error()
	dst.store_string(content)
	dst.flush()
	var w_err := dst.get_error()
	dst.close()
	if w_err != OK:
		_remove_file_if_exists(copy_tmp)
		return w_err

	var rep_err := _replace_file_rollback_safe(copy_tmp, dst_user_path)
	if rep_err != OK:
		_remove_file_if_exists(copy_tmp)
	return rep_err


func _remove_file_if_exists(user_path: String) -> Error:
	if user_path.is_empty() or not FileAccess.file_exists(user_path):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))
