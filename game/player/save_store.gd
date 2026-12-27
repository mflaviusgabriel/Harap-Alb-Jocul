extends RefCounted

const Snapshot = preload("res://player/snapshot.gd")
const VERSION := 4
const MAX_BYTES := 2_000_000

var directory := "user://player-saves/"
var validate: Callable


func _valid_slot(slot: String) -> bool:
	return slot in ["quick", "manual1", "manual2", "manual3", "manual4", "manual5",
		"manual6", "auto1", "auto2", "auto3"]


func _path(slot: String) -> String:
	return directory.path_join(slot + ".json")


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"status":"empty"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {"status":"corrupt"}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {"status":"corrupt"}
	var data: Variant = parser.data
	if not data is Dictionary or not Snapshot.integer(data.get("schema_version"), 1, 2147483647):
		return {"status":"corrupt"}
	if data.schema_version > VERSION:
		return {"status":"future"}
	if not data.get("player") is Dictionary or not data.player.get("state") is Dictionary:
		return {"status":"corrupt"}
	if data.schema_version == 1:
		data = _migrate_v1(data)
	var argument_only: bool = data.schema_version == 2
	if argument_only:
		data = _migrate_v2(data)
	if data.schema_version == 3:
		data = _migrate_v3(data, argument_only)
	if data.schema_version != VERSION or not Snapshot.integer(data.get("order"), 0, 9_000_000_000_000_000) \
			or not Snapshot.integer(data.get("unix"), 0, 99_999_999_999) \
			or not data.get("title") is String or data.title.length() > 160 \
			or not data.get("thumbnail") is String or data.thumbnail.length() > 200000 \
			or data.player.state.has("essay") \
			or not data.player.state.get("essay_practice") is Dictionary \
			or data.player.state.essay_practice.has("submitted") or not validate.call(data.player):
		return {"status":"corrupt"}
	return {"status":"ok", "data":data}


func _migrate_v1(data: Dictionary) -> Dictionary:
	var migrated := data.duplicate(true)
	migrated.player.state["essay"] = ""
	migrated.schema_version = 2
	return migrated


func _migrate_v2(data: Dictionary) -> Dictionary:
	var migrated := data.duplicate(true)
	migrated.player.state["essay_practice"] = Snapshot.ESSAY_DEFAULT.duplicate(true)
	migrated.schema_version = 3
	return migrated


func _migrate_v3(data: Dictionary, argument_only: bool) -> Dictionary:
	var migrated := data.duplicate(true)
	var state: Dictionary = migrated.player.state
	var old: Variant = state.get("essay_practice")
	if not old is Dictionary or not old.get("submitted") is Array or not state.get("essay") is String:
		return data
	var attempts := {}
	for key in old.submitted:
		if not key is String or attempts.has(key):
			return data
		# Legacy slots remember the unlock, never the text actually submitted.
		attempts[key] = null
	var drafts := {}
	var recovered := ""
	if not state.essay.is_empty():
		# Before the final evaluation only the Poiana argument was editable.
		# In v3 the last selector in results need not be the authoring prompt.
		var origin: Variant = state.get("resume") if state.get("mode") == "revisit" else state
		if not argument_only and origin is Dictionary and origin.get("mode") == "results" \
				and origin.get("scene") != "poiana-albine":
			recovered = state.essay
		else:
			drafts.argument = state.essay
	state.erase("essay")
	state.essay_practice = {"prompt":old.get("prompt"), "mode":old.get("mode"),
		"attempts":attempts, "drafts":drafts, "recovered":recovered}
	migrated.schema_version = 4
	return migrated


func read(slot: String) -> Dictionary:
	if not _valid_slot(slot):
		return {"status":"corrupt"}
	var primary := _read(_path(slot))
	if primary.status in ["ok","future"]:
		return primary
	var backup := _read(_path(slot) + ".bak")
	if backup.status == "ok":
		backup.status = "recovered"
		return backup
	if backup.status == "future":
		return backup
	return {"status":"empty" if primary.status == "empty" and backup.status == "empty" else "corrupt"}


func slots(prefix: String) -> Array[String]:
	match prefix:
		"manual": return ["manual1","manual2","manual3","manual4","manual5","manual6"]
		"auto": return ["auto1","auto2","auto3"]
		_: return ["quick"]


func latest() -> Dictionary:
	var best := {}
	for slot in slots("manual") + slots("auto") + slots("quick"):
		var item := read(slot)
		if item.has("data") and (best.is_empty() or item.data.order > best.data.order):
			best = item
	return best


func rotate() -> String:
	var candidate := ""
	var oldest := INF
	for slot in slots("auto"):
		var item := read(slot)
		if item.status == "future":
			continue
		var order := float(item.data.order) if item.has("data") else -1.0
		if order < oldest:
			candidate = slot
			oldest = order
	return candidate


func write(slot: String, player: Dictionary, title: String, thumbnail: String) -> Error:
	if not _valid_slot(slot) or read(slot).status == "future":
		return ERR_INVALID_PARAMETER
	var base := ProjectSettings.globalize_path(_path(slot))
	var mkdir := DirAccess.make_dir_recursive_absolute(base.get_base_dir())
	if mkdir != OK:
		return mkdir
	var now := Time.get_unix_time_from_system()
	var best := latest()
	var order := int(now * 1000)
	if best.has("data"):
		order = maxi(order, int(best.data.order) + 1)
	var data := {"schema_version":VERSION, "order":order, "unix":int(now), "title":title,
		"thumbnail":thumbnail, "player":player}
	var temp := base + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.close()
	if _read(temp).status != "ok":
		return ERR_FILE_CORRUPT
	var primary := _read(base)
	var backup := base + ".bak"
	var moved := false
	if FileAccess.file_exists(base):
		if primary.status == "ok":
			if FileAccess.file_exists(backup):
				var remove := DirAccess.remove_absolute(backup)
				if remove != OK:
					return remove
			var retain := DirAccess.rename_absolute(base, backup)
			if retain != OK:
				return retain
			moved = true
		else:
			var remove := DirAccess.remove_absolute(base)
			if remove != OK:
				return remove
	var result := DirAccess.rename_absolute(temp, base)
	if result != OK and moved:
		# If restoring the primary fails, read() will still find the backup.
		DirAccess.rename_absolute(backup, base)
	return result

