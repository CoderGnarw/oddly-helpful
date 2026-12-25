extends Node
## GameState autoload: the serializable truth of the run (P8).
##
## Everything the player changed lives here as plain data: Buttons, day,
## jobs, object transforms, repair stages, what residents remember.
## Presentation (meshes, particles, HUD) reads this state; it never owns
## a second copy of the truth. That split is what makes saves trivial
## and a future co-op mode possible without a rewrite.
##
## Saves are JSON under user://saves/. On Windows user:// resolves into
## the user's AppData folder, so saves survive reinstalls and updates
## and never sit next to the exe (P5). Slots: autosave, slot1..slot3,
## plus backup1/backup2 rotation before the autosave is overwritten.

signal state_changed

const SAVE_VERSION := 1
const SAVE_DIR := "user://saves"

var buttons: int = 25
var rep_xp: int = 0
var day: int = 1
var active_job: String = ""
var jobs_completed: Dictionary = {}        # job id -> stars (0..3, done is >= 1)
var inventory_ids: Array = []              # holdable ids currently in the backpack
var owned_tools: Array = ["wrench", "screwdriver", "spray", "cloth"]
var bought_items: Array = []               # catalog ids ever bought
var pending_parcels: Array = []            # bought, waiting for tomorrow morning
var ready_parcels: Array = []              # arrived, waiting at the door to open
var arrived_cosmetics: Array = []          # cosmetic ids now decorating the workshop
var secrets_found: Array = []              # job ids (or fix ids) with secret solved
var hints_seen: Array = []                 # string keys Herbert already shared
var flags: Dictionary = {}                 # misc story flags, incl. "met_herbert"
var object_states: Dictionary = {}         # holdable id -> {pos, rot, hidden}
var repair_states: Dictionary = {}         # target id -> stage/progress visual flags
var clean_states: Dictionary = {}          # cleanable id -> {sprayed, cleanliness}
var player_pos: Array = [0.0, 1.8, 8.5]
var player_yaw: float = 0.0
var resident_memory: Dictionary = {}


func _ready() -> void:
	reset_defaults()


func reset_defaults() -> void:
	buttons = int(GameConfig.economy_value("starting_buttons", 25))
	rep_xp = 0
	day = 1
	active_job = ""
	jobs_completed = {}
	inventory_ids = []
	owned_tools = ["wrench", "screwdriver", "spray", "cloth"]
	bought_items = []
	pending_parcels = []
	ready_parcels = []
	arrived_cosmetics = []
	secrets_found = []
	hints_seen = []
	flags = {}
	object_states = {}
	repair_states = {}
	clean_states = {}
	player_pos = [0.0, 1.8, 8.5]
	player_yaw = 0.0
	resident_memory = {
		"herbert": {"jobs_done": 0, "mood": 50, "notable": [], "would_recommend": false},
		"wanda": {"jobs_done": 0, "mood": 55, "notable": [], "would_recommend": false},
		"pip": {"jobs_done": 0, "mood": 70, "notable": [], "would_recommend": false},
	}
	state_changed.emit()


func to_dict() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"buttons": buttons,
		"rep_xp": rep_xp,
		"day": day,
		"active_job": active_job,
		"jobs_completed": jobs_completed.duplicate(true),
		"inventory_ids": inventory_ids.duplicate(true),
		"owned_tools": owned_tools.duplicate(true),
		"bought_items": bought_items.duplicate(true),
		"pending_parcels": pending_parcels.duplicate(true),
		"ready_parcels": ready_parcels.duplicate(true),
		"arrived_cosmetics": arrived_cosmetics.duplicate(true),
		"secrets_found": secrets_found.duplicate(true),
		"hints_seen": hints_seen.duplicate(true),
		"flags": flags.duplicate(true),
		"object_states": object_states.duplicate(true),
		"repair_states": repair_states.duplicate(true),
		"clean_states": clean_states.duplicate(true),
		"player_pos": player_pos.duplicate(true),
		"player_yaw": player_yaw,
		"resident_memory": resident_memory.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	reset_defaults()
	buttons = int(data.get("buttons", buttons))
	rep_xp = int(data.get("rep_xp", 0))
	day = maxi(1, int(data.get("day", 1)))
	active_job = str(data.get("active_job", ""))
	jobs_completed = _dict_or(data, "jobs_completed", {})
	inventory_ids = _array_or(data, "inventory_ids", [])
	owned_tools = _array_or(data, "owned_tools", owned_tools)
	bought_items = _array_or(data, "bought_items", [])
	pending_parcels = _array_or(data, "pending_parcels", [])
	ready_parcels = _array_or(data, "ready_parcels", [])
	arrived_cosmetics = _array_or(data, "arrived_cosmetics", [])
	secrets_found = _array_or(data, "secrets_found", [])
	hints_seen = _array_or(data, "hints_seen", [])
	flags = _dict_or(data, "flags", {})
	object_states = _dict_or(data, "object_states", {})
	repair_states = _dict_or(data, "repair_states", {})
	clean_states = _dict_or(data, "clean_states", {})
	player_pos = _array_or(data, "player_pos", player_pos)
	player_yaw = float(data.get("player_yaw", 0.0))
	resident_memory = _dict_or(data, "resident_memory", resident_memory)
	# Older saves miss newer residents; top them up with friendly defaults.
	for resident in ["herbert", "wanda", "pip"]:
		if not resident_memory.has(resident):
			resident_memory[resident] = {"jobs_done": 0, "mood": 50, "notable": [], "would_recommend": false}
	state_changed.emit()


func _dict_or(data: Dictionary, key: String, fallback: Dictionary) -> Dictionary:
	var value = data.get(key, fallback)
	if value is Dictionary:
		return value.duplicate(true)
	return fallback


func _array_or(data: Dictionary, key: String, fallback: Array) -> Array:
	var value = data.get(key, fallback)
	if value is Array:
		return value.duplicate(true)
	return fallback.duplicate(true)


func reputation_index() -> int:
	return GameConfig.reputation_level_index(rep_xp)


func reputation_name() -> String:
	return GameConfig.reputation_level_name(reputation_index())


func remember(resident: String, event: String, mood_delta: int = 0) -> void:
	if not resident_memory.has(resident):
		resident_memory[resident] = {"jobs_done": 0, "mood": 50, "notable": [], "would_recommend": false}
	var record: Dictionary = resident_memory[resident]
	var notable: Array = record.get("notable", [])
	if not notable.has(event):
		notable.append(event)
	record["notable"] = notable
	record["mood"] = clampi(int(record.get("mood", 50)) + mood_delta, 0, 100)
	resident_memory[resident] = record
	state_changed.emit()


func slot_path(slot: String) -> String:
	return SAVE_DIR + "/" + slot + ".json"


func has_save(slot: String = "autosave") -> bool:
	return FileAccess.file_exists(slot_path(slot))


func save_game(slot: String = "autosave") -> bool:
	_ensure_save_dir()
	if slot == "autosave":
		_rotate_backups()
	var path := slot_path(slot)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not open save file: " + path)
		return false
	file.store_line(JSON.stringify(to_dict(), "\t"))
	file.close()
	return true


func load_game(slot: String = "autosave") -> bool:
	if not has_save(slot):
		if slot != "autosave" and has_save("autosave"):
			return load_game("autosave")
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	if parsed is Dictionary:
		from_dict(parsed)
		return true
	push_warning("Save file is not valid JSON: " + slot_path(slot))
	return false


func _ensure_save_dir() -> void:
	var dir := DirAccess.open("user://")
	if dir != null and not dir.dir_exists("saves"):
		dir.make_dir("saves")


func _rotate_backups() -> void:
	var auto := slot_path("autosave")
	var b1 := slot_path("backup1")
	var b2 := slot_path("backup2")
	if FileAccess.file_exists(b1):
		_copy_file(b1, b2)
	if FileAccess.file_exists(auto):
		_copy_file(auto, b1)


func _copy_file(from_path: String, to_path: String) -> void:
	var text := FileAccess.get_file_as_string(from_path)
	var file := FileAccess.open(to_path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()
