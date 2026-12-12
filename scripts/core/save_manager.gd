class_name SaveManager
extends Node

signal save_recovered_from_backup()
signal save_reset_to_default()
signal save_completed(path: String)

const AUTO_SAVE_INTERVAL_SEC: float = 60.0

var save_path: String = "user://save.json"
var data: Dictionary = SaveSchema.create_default()

var _registry: ContentRegistry = null
var _auto_save_timer: Timer = null


func configure(p_save_path: String, p_registry: ContentRegistry = null) -> void:
	save_path = p_save_path
	_registry = p_registry


func _ready() -> void:
	_auto_save_timer = Timer.new()
	_auto_save_timer.wait_time = AUTO_SAVE_INTERVAL_SEC
	_auto_save_timer.autostart = true
	_auto_save_timer.one_shot = false
	_auto_save_timer.timeout.connect(_on_auto_save_timeout)
	add_child(_auto_save_timer)


func _on_auto_save_timeout() -> void:
	save_atomic(data)


func load_save() -> Dictionary:
	var primary_existed := FileAccess.file_exists(save_path)
	var primary := _try_read_json(save_path)
	if not primary.is_empty():
		data = SaveSchema.sanitize(primary, _registry)
		return data

	var bak_path := save_path + ".bak"
	var bak_existed := FileAccess.file_exists(bak_path)
	var backup := _try_read_json(bak_path)
	if not backup.is_empty():
		data = SaveSchema.sanitize(backup, _registry)
		save_recovered_from_backup.emit()
		return data

	data = SaveSchema.create_default()
	if primary_existed or bak_existed:
		save_reset_to_default.emit()
	return data


func save_atomic(payload: Dictionary = {}) -> bool:
	var to_save: Dictionary = data if payload.is_empty() else payload
	var sanitized := SaveSchema.sanitize(to_save, _registry)
	var json_text := JSON.stringify(sanitized, "\t")

	var abs_save := ProjectSettings.globalize_path(save_path)
	var abs_tmp := abs_save + ".tmp"
	var abs_bak := abs_save + ".bak"
	var abs_bak_tmp := abs_bak + ".tmp"
	DirAccess.make_dir_recursive_absolute(abs_save.get_base_dir())

	# 1. Write to .tmp
	var tmp_file := FileAccess.open(abs_tmp, FileAccess.WRITE)
	if tmp_file == null:
		return false
	tmp_file.store_string(json_text)
	tmp_file.flush()
	tmp_file.close()

	# 2. Self-verify .tmp by parsing back
	if _try_read_json(abs_tmp).is_empty():
		DirAccess.remove_absolute(abs_tmp)
		return false

	# 3. Backup existing valid save.json -> save.json.bak safely via save.json.bak.tmp
	if FileAccess.file_exists(abs_save):
		if not _try_read_json(abs_save).is_empty():
			if FileAccess.file_exists(abs_bak_tmp):
				DirAccess.remove_absolute(abs_bak_tmp)
			var bak_copy_err := DirAccess.copy_absolute(abs_save, abs_bak_tmp)
			if bak_copy_err != OK or _try_read_json(abs_bak_tmp).is_empty():
				if FileAccess.file_exists(abs_bak_tmp):
					DirAccess.remove_absolute(abs_bak_tmp)
				DirAccess.remove_absolute(abs_tmp)
				return false
			if FileAccess.file_exists(abs_bak):
				if DirAccess.remove_absolute(abs_bak) != OK:
					DirAccess.remove_absolute(abs_bak_tmp)
					DirAccess.remove_absolute(abs_tmp)
					return false
			if DirAccess.rename_absolute(abs_bak_tmp, abs_bak) != OK:
				if FileAccess.file_exists(abs_bak_tmp):
					DirAccess.remove_absolute(abs_bak_tmp)
				DirAccess.remove_absolute(abs_tmp)
				return false
		if DirAccess.remove_absolute(abs_save) != OK:
			DirAccess.remove_absolute(abs_tmp)
			return false

	# 4. Atomic rename .tmp -> save.json
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_save)
	if rename_err != OK:
		# Best-effort restore from backup if primary was removed
		if not FileAccess.file_exists(abs_save) and FileAccess.file_exists(abs_bak):
			DirAccess.copy_absolute(abs_bak, abs_save)
		DirAccess.remove_absolute(abs_tmp)
		return false

	data = sanitized
	save_completed.emit(save_path)
	return true


func _try_read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return {}
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {}
	if not (parser.data is Dictionary):
		return {}
	# Partial, unversioned saves are valid, but metadata alone must not
	# take precedence over a backup or replace it during the next save.
	for key in SaveSchema.create_default():
		if key != "version" and parser.data.has(key):
			return parser.data
	return {}
