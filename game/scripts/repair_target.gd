extends StaticBody3D
## A repairable thing: hold-to-use repairs with triple feedback (S1, S2).
##
## Feedback is mandatory and layered: damage meshes shrink away as work
## lands, particles burst at milestones, foley ticks along, and the
## object finishes with a wobble-settle. Multi-step targets (Job 2's
## shelf) run stages in order: unscrew, replace part, reassemble.
## Wrong tools route through ToolBelt outcomes: crooked tilts (and stays
## tilted, proudly), temporary leaves the tape patch visible, funny
## does a little gag bounce, new_problem reveals a fixable side effect,
## secret is the clever shortcut. Nothing here can soft-lock: the
## correct tool always eventually works (I6).

signal repaired(target_id: String)
signal stage_changed(target_id: String)

var target_id: String = ""
var display_name_key: String = ""
var tags: Array = []
var stages: Array = []  # [{name_key, tools:[ids], seconds:float}]
var allows_temp_progress: bool = false
var crooked_degrees: float = 3.0

var current_stage: int = 0
var progress: float = 0.0
var done: bool = false
var wrong_count: int = 0
var crooked_applied: bool = false
var temp_used_by_player: bool = false
var problem_applied: bool = false
var secret_used: bool = false

var damage_nodes: Array = []
var damage_initial_scales: Array = []
var tape_patch: Node3D
var problem_node: Node3D
var particles: CPUParticles3D

var _base_rotation_z: float = 0.0
var _tick_timer: float = 0.0
var _gag_msec: int = 0
var _temp_counted: bool = false
var _last_quarter: int = -1


func setup(data: Dictionary, damage: Array, tape: Node3D, problem: Node3D, fx: CPUParticles3D) -> void:
	target_id = str(data.get("id", ""))
	display_name_key = str(data.get("name_key", ""))
	tags = data.get("tags", [])
	stages = data.get("stages", [])
	allows_temp_progress = bool(data.get("allows_temp_progress", false))
	crooked_degrees = float(data.get("crooked_degrees", 3.0))
	damage_nodes = damage
	tape_patch = tape
	problem_node = problem
	particles = fx
	_base_rotation_z = rotation.z
	damage_initial_scales.clear()
	for node in damage_nodes:
		if node is Node3D:
			damage_initial_scales.append((node as Node3D).scale)
		else:
			damage_initial_scales.append(Vector3.ONE)
	_update_damage_visuals()


func stage_count() -> int:
	return stages.size()


func current_stage_data() -> Dictionary:
	if stages.is_empty():
		return {}
	var clamped := clampi(current_stage, 0, stages.size() - 1)
	var entry = stages[clamped]
	return entry if entry is Dictionary else {}


func current_stage_name_key() -> String:
	return str(current_stage_data().get("name_key", ""))


func current_stage_tools() -> Array:
	return current_stage_data().get("tools", [])


func display_name() -> String:
	return Strings.t(display_name_key)


func overall_progress() -> float:
	if stages.is_empty():
		return 1.0 if done else 0.0
	if done:
		return 1.0
	return (float(current_stage) + progress) / float(stages.size())


## Called every physics frame while the player holds Interact.
## Returns a result dictionary the HUD/main turns into prompts and lines.
func apply_tool(tool_id: String, dt: float) -> Dictionary:
	var result := {
		"outcome": "funny",
		"message_key": "outcome_funny",
		"announce": false,
		"progressed": false,
		"progress_frac": progress,
		"stage_done": false,
		"finished": false,
		"secret": false,
	}
	if done:
		result["outcome"] = "correct"
		result["message_key"] = "outcome_correct"
		result["progress_frac"] = 1.0
		return result
	var outcome := ToolBelt.resolve_outcome(tool_id, tags, target_id)
	# Authored beats: the mystery wrench invents a bonus leg on the
	# stool, and on the shelf's final stage it is the secret solution.
	if target_id == "stool" and tool_id == "mystery_wrench":
		outcome = "new_problem"
	if target_id == "shelf" and tool_id == "mystery_wrench" and current_stage >= stages.size() - 1:
		outcome = "secret"
	result["outcome"] = outcome
	match outcome:
		"correct":
			result["message_key"] = "outcome_correct"
			_add_progress(dt, result)
		"temporary":
			result["message_key"] = "outcome_temporary"
			if not _temp_counted:
				_temp_counted = true
				temp_used_by_player = true
				wrong_count += 1
				result["announce"] = true
				if tape_patch != null:
					tape_patch.visible = true
			if allows_temp_progress:
				_add_progress(dt * 0.55, result)
		"crooked":
			result["message_key"] = "outcome_crooked"
			if not crooked_applied:
				crooked_applied = true
				wrong_count += 1
				result["announce"] = true
				rotation.z = _base_rotation_z + deg_to_rad(crooked_degrees)
				_restart_particles()
		"funny":
			result["message_key"] = "outcome_funny"
			var now := Time.get_ticks_msec()
			if now - _gag_msec > 900:
				_gag_msec = now
				result["announce"] = true
				_gag_bounce()
		"new_problem":
			result["message_key"] = "outcome_new_problem"
			if not problem_applied:
				problem_applied = true
				wrong_count += 1
				result["announce"] = true
				if problem_node != null:
					problem_node.visible = true
				_restart_particles()
		"secret":
			result["message_key"] = "outcome_secret"
			secret_used = true
			result["secret"] = true
			if not result.get("announced_secret", false):
				result["announce"] = true
				result["announced_secret"] = true
			_add_progress(dt * 3.0, result)
	result["progress_frac"] = progress
	return result


func _add_progress(amount_seconds: float, result: Dictionary) -> void:
	var stage_seconds := float(current_stage_data().get("seconds", 2.5))
	if stage_seconds <= 0.05:
		stage_seconds = 2.5
	progress = clampf(progress + amount_seconds / stage_seconds, 0.0, 1.0)
	result["progressed"] = true
	result["progress_frac"] = progress
	_tick_timer += amount_seconds
	if _tick_timer > 0.35:
		_tick_timer = 0.0
		AudioFx.play("repair_tick", 0.7)
	var quarter := int(progress * 4.0)
	if quarter != _last_quarter and progress > 0.01 and progress < 1.0:
		_last_quarter = quarter
		_restart_particles()
	_update_damage_visuals()
	if progress >= 1.0:
		result["stage_done"] = true
		result["completed_stage_key"] = current_stage_name_key()
		current_stage += 1
		progress = 0.0
		_temp_counted = false
		_last_quarter = -1
		if current_stage >= stages.size():
			_finish(result)
		else:
			# Small settle between stages: the object approves, briefly.
			_settle_wobble()
			stage_changed.emit(target_id)
			result["finished"] = done


func _finish(result: Dictionary) -> void:
	done = true
	result["finished"] = true
	result["progress_frac"] = 1.0
	for node in damage_nodes:
		if node is Node3D:
			(node as Node3D).visible = false
	if problem_node != null:
		# A proper finish cleans up side effects; mistakes are fixable (Q3).
		problem_node.visible = false
		problem_applied = false
	_restart_particles()
	AudioFx.play("repair_done")
	_settle_wobble()
	repaired.emit(target_id)


func _update_damage_visuals() -> void:
	if damage_nodes.is_empty() or stages.is_empty():
		return
	var overall := overall_progress()
	var total := float(damage_nodes.size())
	for i in range(damage_nodes.size()):
		var node = damage_nodes[i]
		if not (node is Node3D):
			continue
		var node3d := node as Node3D
		var segment := clampf(overall * total - float(i), 0.0, 1.0)
		node3d.visible = segment < 1.0 and not done
		var initial: Vector3 = damage_initial_scales[i] if i < damage_initial_scales.size() else Vector3.ONE
		node3d.scale = initial * (1.0 - segment * 0.96)


func _settle_wobble() -> void:
	var rest := _base_rotation_z
	if crooked_applied:
		rest = _base_rotation_z + deg_to_rad(crooked_degrees)
	var tween := create_tween()
	var start := rotation.z + deg_to_rad(1.6)
	tween.tween_property(self, "rotation:z", start, 0.12)
	tween.tween_property(self, "rotation:z", rest, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _gag_bounce() -> void:
	var rest := rotation.z
	var tween := create_tween()
	tween.tween_property(self, "rotation:z", rest + deg_to_rad(2.2), 0.09)
	tween.tween_property(self, "rotation:z", rest - deg_to_rad(1.2), 0.12)
	tween.tween_property(self, "rotation:z", rest, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _restart_particles() -> void:
	if particles != null:
		particles.restart()


func get_state_dict() -> Dictionary:
	return {
		"stage": current_stage,
		"progress": progress,
		"done": done,
		"wrong_count": wrong_count,
		"crooked": crooked_applied,
		"temp_by_player": temp_used_by_player,
		"problem": problem_applied,
		"secret": secret_used,
	}


func apply_state_dict(data: Dictionary) -> void:
	current_stage = clampi(int(data.get("stage", 0)), 0, maxi(0, stages.size()))
	progress = clampf(float(data.get("progress", 0.0)), 0.0, 1.0)
	done = bool(data.get("done", false))
	wrong_count = int(data.get("wrong_count", 0))
	crooked_applied = bool(data.get("crooked", false))
	temp_used_by_player = bool(data.get("temp_by_player", false))
	problem_applied = bool(data.get("problem", false))
	secret_used = bool(data.get("secret", false))
	rotation.z = _base_rotation_z + (deg_to_rad(crooked_degrees) if crooked_applied else 0.0)
	if tape_patch != null and temp_used_by_player:
		tape_patch.visible = true
	if problem_node != null:
		problem_node.visible = problem_applied and not done
	_update_damage_visuals()
	if done:
		for node in damage_nodes:
			if node is Node3D:
				(node as Node3D).visible = false
