extends StaticBody3D
## A cleanable thing: spray first, then wipe (S3).
##
## Dirt is staged decal meshes that shrink away in satisfying steps
## (S4) only after spraying. Wiping before spraying explains the order
## instead of punishing it. Wrong tools get ToolBelt flavour outcomes,
## including a squeak from objects that would rather be toys.

signal cleaned(clean_id: String)

var clean_id: String = ""
var display_name_key: String = ""
var tags: Array = ["dirt", "cleaning"]

var sprayed: bool = false
var cleanliness: float = 0.0  # 0..1
var done: bool = false
var wrong_count: int = 0

var dirt_nodes: Array = []
var dirt_initial_scales: Array = []
var particles: CPUParticles3D

var _sound_timer: float = 0.0
var _announce_msec: int = 0
var _last_quarter: int = -1


func setup(data: Dictionary, dirt: Array, fx: CPUParticles3D) -> void:
	clean_id = str(data.get("id", ""))
	display_name_key = str(data.get("name_key", ""))
	tags = data.get("tags", tags)
	dirt_nodes = dirt
	particles = fx
	dirt_initial_scales.clear()
	for node in dirt_nodes:
		if node is Node3D:
			dirt_initial_scales.append((node as Node3D).scale)
		else:
			dirt_initial_scales.append(Vector3.ONE)
	_update_dirt_visuals()


func display_name() -> String:
	return Strings.t(display_name_key)


func apply_tool(tool_id: String, dt: float) -> Dictionary:
	var result := {
		"outcome": "funny",
		"message_key": "outcome_funny",
		"announce": false,
		"progressed": false,
		"progress_frac": cleanliness,
		"finished": false,
		"sprayed_now": false,
	}
	if done:
		result["outcome"] = "correct"
		result["message_key"] = "outcome_correct"
		result["progress_frac"] = 1.0
		return result
	if tool_id == "spray":
		result["outcome"] = "correct"
		result["message_key"] = "outcome_correct"
		if not sprayed:
			sprayed = true
			result["announce"] = true
			result["sprayed_now"] = true
			AudioFx.play("tool_spray")
			result["progress_frac"] = 0.15
			_restart_particles()
		return result
	if tool_id == "cloth":
		if not sprayed:
			result["outcome"] = "needs_spray"
			result["message_key"] = "outcome_needs_spray"
			var now := Time.get_ticks_msec()
			if now - _announce_msec > 1400:
				_announce_msec = now
				result["announce"] = true
			return result
		result["outcome"] = "correct"
		result["message_key"] = "outcome_correct"
		cleanliness = clampf(cleanliness + dt / 2.2, 0.0, 1.0)
		result["progressed"] = true
		result["progress_frac"] = cleanliness
		_sound_timer += dt
		if _sound_timer > 0.45:
			_sound_timer = 0.0
			AudioFx.play("tool_wipe", 0.8)
		var quarter := int(cleanliness * 4.0)
		if quarter != _last_quarter and cleanliness < 1.0:
			_last_quarter = quarter
			_restart_particles()
		_update_dirt_visuals()
		if cleanliness >= 1.0:
			_finish(result)
		return result
	# Anything else is an odd-tool moment on a dirty object.
	var outcome := ToolBelt.resolve_outcome(tool_id, tags, clean_id)
	result["outcome"] = outcome
	match outcome:
		"correct":
			result["message_key"] = "outcome_correct"
		"temporary":
			result["message_key"] = "outcome_temporary"
		"crooked":
			result["message_key"] = "outcome_crooked"
		"new_problem":
			result["message_key"] = "outcome_new_problem"
		"secret":
			result["message_key"] = "outcome_secret"
		_:
			result["message_key"] = "outcome_funny"
	var now_ms := Time.get_ticks_msec()
	if now_ms - _announce_msec > 1200:
		_announce_msec = now_ms
		result["announce"] = true
		wrong_count += 1
		if tool_id == "mallet":
			AudioFx.play("plush_pickup", 0.8, 0.8)
	return result


func _finish(result: Dictionary) -> void:
	done = true
	cleanliness = 1.0
	result["finished"] = true
	result["progress_frac"] = 1.0
	_update_dirt_visuals()
	_restart_particles()
	AudioFx.play("repair_done")
	cleaned.emit(clean_id)


func _update_dirt_visuals() -> void:
	var count := maxi(1, dirt_nodes.size())
	for i in range(dirt_nodes.size()):
		var node = dirt_nodes[i]
		if not (node is Node3D):
			continue
		var node3d := node as Node3D
		var segment := clampf(cleanliness * float(count) - float(i), 0.0, 1.0)
		node3d.visible = segment < 1.0 and not done
		var initial: Vector3 = dirt_initial_scales[i] if i < dirt_initial_scales.size() else Vector3.ONE
		node3d.scale = initial * (1.0 - segment * 0.96)


func _restart_particles() -> void:
	if particles != null:
		particles.restart()


func get_state_dict() -> Dictionary:
	return {"sprayed": sprayed, "cleanliness": cleanliness, "done": done, "wrong_count": wrong_count}


func apply_state_dict(data: Dictionary) -> void:
	sprayed = bool(data.get("sprayed", false))
	cleanliness = clampf(float(data.get("cleanliness", 0.0)), 0.0, 1.0)
	done = bool(data.get("done", false))
	wrong_count = int(data.get("wrong_count", 0))
	_update_dirt_visuals()
