extends Node
## GameConfig autoload: loads every tunable JSON file in game/data/.
##
## House rule (P7): feel, economy, jobs and tools are data, not code.
## The owner tweaks numbers in those files; scripts read them here with
## sensible fallbacks, so a deleted line softens a value instead of
## breaking the build. MODDING.md explains each file in plain words.

var feel: Dictionary = {}
var economy: Dictionary = {}
var jobs: Dictionary = {}
var tools: Dictionary = {}
var version: String = "0.1.0-dev"


func _ready() -> void:
	feel = _load_json("res://data/feel.json")
	economy = _load_json("res://data/economy.json")
	jobs = _load_json("res://data/jobs.json")
	tools = _load_json("res://data/tools.json")
	if FileAccess.file_exists("res://version.txt"):
		version = FileAccess.get_file_as_string("res://version.txt").strip_edges()
		if version.is_empty():
			version = "0.1.0-dev"


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Config file missing: " + path)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_warning("Config file is not a JSON object: " + path)
	return {}


func feel_value(key: String, fallback):
	return feel.get(key, fallback)


func economy_value(key: String, fallback):
	return economy.get(key, fallback)


func job_ids() -> Array:
	var out: Array = []
	for job in jobs.get("jobs", []):
		if job is Dictionary:
			out.append(str(job.get("id", "")))
	return out


func job_by_id(job_id: String) -> Dictionary:
	for job in jobs.get("jobs", []):
		if job is Dictionary and str(job.get("id", "")) == job_id:
			return job
	return {}


func reputation_level_index(xp: int) -> int:
	var levels: Array = economy.get("reputation_levels", [])
	var index := 0
	for i in range(levels.size()):
		var entry = levels[i]
		if entry is Dictionary and xp >= int(entry.get("xp", 0)):
			index = i
	return index


func reputation_level_name(index: int) -> String:
	var levels: Array = economy.get("reputation_levels", [])
	if levels.is_empty():
		return "?"
	var clamped := clampi(index, 0, levels.size() - 1)
	var entry = levels[clamped]
	if entry is Dictionary:
		return Strings.t(str(entry.get("name_key", "rep_0")))
	return "?"
