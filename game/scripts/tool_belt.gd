class_name ToolBelt
extends RefCounted
## The wrong-tool outcome engine (I1, S8).
##
## Systemic layer: tools and objects carry tags in data files. Given a
## tool, an object's tags and its id, resolve_outcome() deterministically
## picks one of the five canonical outcomes:
##   correct, crooked, temporary, funny, new_problem, secret
## Deterministic per (tool, object) pair, so playtests are reproducible
## and modders can extend the tables in tools.json without code.
## Authored signature gags live in the job code on top of this layer.
## The right tool always works, and is always obtainable first (I6).


static func data_for(tool_id: String) -> Dictionary:
	var list: Array = GameConfig.tools.get("tools", [])
	for entry in list:
		if entry is Dictionary and str(entry.get("id", "")) == tool_id:
			return entry
	return {}


static func is_odd(tool_id: String) -> bool:
	var data := data_for(tool_id)
	return bool(data.get("odd", false))


static func resolve_outcome(tool_id: String, object_tags: Array, object_id: String) -> String:
	if tool_id.is_empty() or data_for(tool_id).is_empty():
		return "funny"
	# Authored shelf beats, the showcase repair in Job 2.
	if object_id == "shelf":
		if tool_id == "mallet":
			return "crooked"
		if tool_id == "duct_tape":
			return "temporary"
		if tool_id == "mystery_wrench":
			# Correct but unremarkable here. The secret is the mystery
			# wrench on the final stage, handled by the repair target.
			return "correct"
	var data := data_for(tool_id)
	var good_tags: Array = data.get("good_tags", [])
	var odd_tags: Array = data.get("odd_tags", [])
	if _intersects(good_tags, object_tags):
		if tool_id == "duct_tape":
			return "temporary"
		return "correct"
	if _intersects(odd_tags, object_tags):
		# Stable hash roll: the same tool on the same object always
		# misbehaves the same way, which is how players learn it.
		var roll := absi((object_id + ":" + tool_id).hash()) % 100
		if roll < 35:
			return "crooked"
		if roll < 60:
			return "temporary"
		if roll < 85:
			return "funny"
		return "new_problem"
	return "funny"


static func _intersects(a: Array, b: Array) -> bool:
	for item_a in a:
		for item_b in b:
			if str(item_a) == str(item_b):
				return true
	return false
