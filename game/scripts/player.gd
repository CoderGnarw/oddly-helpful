extends CharacterBody3D
## First-person player: movement, camera comfort, carry and tools.
##
## Movement (H9 to H11): walk, sprint, crouch, automatic step-over via
## floor snap plus low threshold ramps in the world, and a modest hop
## that can never break a placement. Camera comfort options (head bob,
## FOV, smoothing) are plain values set from the options menu.
##
## Carry (H1 to H7): grabbing freezes a holdable kinematically and this
## script spring-eases it toward a hold anchor in front of the camera,
## which reads as a comfortable hold with a soft wobble. Releasing
## unfreezes it with real physics. Heavy things slow the walk and block
## sprinting; very heavy things drag along the ground at arm's length.
## Small things fit the backpack grid. Placement shows a ground ghost
## whose label says OK or Blocked in words, never color alone (C5).
##
## World interactions (talk, read, repair, clean) are detected here but
## decided by main.gd through signals, keeping gameplay truth in one
## place. This script only moves hands and feet.

signal interact_tapped(target: Object, kind: String)
signal hold_updated(target: Object, kind: String, dt: float)
signal hold_released(target: Object, kind: String)
signal item_picked(holdable: Object)
signal item_placed(holdable: Object)
signal item_stored(holdable: Object)
signal item_retrieved(holdable: Object)
signal backpack_notice(text: String)
signal backpack_changed
signal tool_changed(tool_id: String)

var controls_locked: bool = true
var tools_locked: bool = false
var game_started: bool = false

var fov_value: float = 75.0
var bob_enabled: bool = true
var smoothing_enabled: bool = true
var free_rotate: bool = false

var head: Node3D
var camera: Camera3D
var interact_ray: RayCast3D
var hold_anchor: Marker3D
var capsule: CapsuleShape3D

var held: RigidBody3D
var held_rotation_y: float = 0.0
var held_velocity: Vector3 = Vector3.ZERO
var backpack: Array = []
var tool_index: int = 0

var placement_valid: bool = false
var placement_visible: bool = false
var placement_point: Vector3 = Vector3.ZERO

var _yaw_target: float = 0.0
var _pitch_target: float = 0.0
var _yaw_current: float = 0.0
var _pitch_current: float = 0.0
var _crouch_amount: float = 0.0
var _bob_time: float = 0.0
var _bob_offset: float = 0.0
var _last_hold_target: Object
var _last_hold_kind: String = ""
var _was_interact_held: bool = false

var _ghost: MeshInstance3D
var _ghost_label: Label3D
var _ghost_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("player")
	collision_layer = 8  # own layer: held things should not shove the player
	collision_mask = 7   # world (1) + holdables (2) + interactables (4)
	floor_snap_length = 0.45
	floor_block_on_wall = true
	wall_min_slide_angle = deg_to_rad(15.0)
	safe_margin = 0.06

	capsule = CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.7
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position = Vector3(0, 0.85, 0)
	add_child(collision)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.62, 0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	camera.fov = fov_value
	camera.far = 200.0
	head.add_child(camera)

	interact_ray = RayCast3D.new()
	interact_ray.name = "InteractRay"
	interact_ray.target_position = Vector3(0, 0, -float(GameConfig.feel_value("reach", 3.4)))
	interact_ray.collision_mask = 7
	interact_ray.collide_with_bodies = true
	interact_ray.collide_with_areas = true
	head.add_child(interact_ray)

	hold_anchor = Marker3D.new()
	hold_anchor.name = "HoldAnchor"
	hold_anchor.position = Vector3(0.22, -0.28, -float(GameConfig.feel_value("hold_distance", 1.25)))
	head.add_child(hold_anchor)

	_build_ghost()
	_apply_camera_options()


func _build_ghost() -> void:
	var world: Node = get_parent()
	if world == null:
		return
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.albedo_color = Color(0.45, 0.8, 0.5, 0.55)
	_ghost = MeshInstance3D.new()
	_ghost.name = "PlacementGhost"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.55, 0.05, 0.55)
	_ghost.mesh = mesh
	_ghost.material_override = _ghost_mat
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	world.add_child(_ghost)
	_ghost_label = Label3D.new()
	_ghost_label.name = "PlacementLabel"
	_ghost_label.font_size = 64
	_ghost_label.pixel_size = 0.0035
	_ghost_label.modulate = WorldBuilder.CREAM
	_ghost_label.outline_size = 10
	_ghost_label.outline_modulate = WorldBuilder.INK
	_ghost_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ghost_label.visible = false
	world.add_child(_ghost_label)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sensitivity := float(GameConfig.feel_value("mouse_sensitivity", 0.0022))
		_yaw_target -= motion.relative.x * sensitivity
		_pitch_target = clampf(_pitch_target - motion.relative.y * sensitivity, -1.45, 1.45)
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return
		if button.button_index == MOUSE_BUTTON_LEFT:
			if game_started and not controls_locked and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif button.button_index == MOUSE_BUTTON_WHEEL_UP and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if not tools_locked:
				cycle_tool(-1)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if not tools_locked:
				cycle_tool(1)


func _process(delta: float) -> void:
	if smoothing_enabled:
		var weight := 1.0 - exp(-14.0 * delta)
		_yaw_current = lerp_angle(_yaw_current, _yaw_target, weight)
		_pitch_current = lerpf(_pitch_current, _pitch_target, weight)
	else:
		_yaw_current = _yaw_target
		_pitch_current = _pitch_target
	rotation.y = _yaw_current
	if head != null:
		head.rotation.x = _pitch_current
	if camera != null:
		camera.position = Vector3(sin(_bob_time) * 0.012 * _bob_offset, sin(_bob_time * 2.0) * 0.02 * _bob_offset, 0)


func _physics_process(delta: float) -> void:
	if not game_started:
		return
	_handle_tool_keys()
	_handle_carry_keys(delta)
	_handle_interact(delta)
	var target_crouch := 0.0
	if not controls_locked and Input.is_action_pressed("crouch"):
		target_crouch = 1.0
	_crouch_amount = move_toward(_crouch_amount, target_crouch, delta * 7.0)
	_move(delta)
	_update_held(delta)


func _move(delta: float) -> void:
	var input_dir := Vector2.ZERO
	var speed := float(GameConfig.feel_value("walk_speed", 4.2))
	if not controls_locked:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3.ZERO
	if input_dir.length() > 0.05:
		direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y))
		direction.y = 0.0
		direction = direction.normalized()
	var crouching := _crouch_amount > 0.5
	var sprinting := false
	if not controls_locked and Input.is_action_pressed("sprint") and not crouching and not is_holding_two_hand():
		sprinting = true
		speed = float(GameConfig.feel_value("sprint_speed", 6.8))
	elif crouching:
		speed = float(GameConfig.feel_value("crouch_speed", 2.3))
	elif is_holding_two_hand():
		speed *= float(GameConfig.feel_value("heavy_speed_multiplier", 0.55))
	var target_velocity := direction * speed
	var accel := 14.0 if is_on_floor() else 4.0
	velocity.x = lerpf(velocity.x, target_velocity.x, minf(1.0, accel * delta))
	velocity.z = lerpf(velocity.z, target_velocity.z, minf(1.0, accel * delta))
	if is_on_floor():
		if not controls_locked and Input.is_action_just_pressed("hop"):
			# A modest hop (H10): playful, never a puzzle breaker.
			velocity.y = float(GameConfig.feel_value("hop_velocity", 3.0))
		elif velocity.y < 0.0:
			velocity.y = -0.6
	else:
		velocity.y = maxf(-25.0, velocity.y - float(GameConfig.feel_value("gravity", 18.0)) * delta)
	move_and_slide()
	if head != null:
		head.position.y = lerpf(1.62, 1.04, _crouch_amount)
	# Gentle head bob tied to actual ground speed (H11).
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	if bob_enabled and is_on_floor() and planar_speed > 0.6 and not controls_locked:
		_bob_time += delta * planar_speed * 1.6
		_bob_offset = move_toward(_bob_offset, 1.0, delta * 5.0)
	else:
		_bob_offset = move_toward(_bob_offset, 0.0, delta * 5.0)
		_bob_time += delta * 2.0


func _handle_tool_keys() -> void:
	if controls_locked or tools_locked:
		return
	var owned: Array = GameState.owned_tools
	for i in range(7):
		if owned.size() <= i:
			break
		if Input.is_action_just_pressed("tool_%d" % (i + 1)):
			select_tool_index(i)


func _handle_carry_keys(delta: float) -> void:
	if controls_locked:
		return
	if Input.is_action_just_pressed("backpack"):
		toggle_backpack()
	if held == null:
		return
	if Input.is_action_just_pressed("toss"):
		toss_held()
	if Input.is_action_pressed("rotate_held"):
		if free_rotate:
			held_rotation_y += delta * 1.8
		elif Input.is_action_just_pressed("rotate_held"):
			held_rotation_y += deg_to_rad(float(GameConfig.feel_value("rotate_step_degrees", 45)))


func _handle_interact(delta: float) -> void:
	var interact_held := Input.is_action_pressed("interact") and not controls_locked
	var target := get_target_root(get_look_collider())
	var kind := get_interact_kind(get_look_collider())
	if Input.is_action_just_pressed("interact") and not controls_locked:
		if held != null:
			if placement_visible and placement_valid:
				place_held()
			else:
				drop_held()
		elif target != null and kind != "":
			interact_tapped.emit(target, kind)
	if interact_held and held == null and target != null and (kind == "repair" or kind == "clean"):
		hold_updated.emit(target, kind, delta)
		_last_hold_target = target
		_last_hold_kind = kind
	elif _was_interact_held and _last_hold_target != null:
		hold_released.emit(_last_hold_target, _last_hold_kind)
		_last_hold_target = null
		_last_hold_kind = ""
	_was_interact_held = interact_held


func _update_held(delta: float) -> void:
	if held == null:
		placement_visible = false
		placement_valid = false
		if _ghost != null:
			_ghost.visible = false
		if _ghost_label != null:
			_ghost_label.visible = false
		return
	var holdable = held
	var desired := hold_anchor.global_position
	# Pull the hold point in when a wall is closer than the anchor, so
	# carried things do not clip through the workshop (cozy, not magic).
	var space := get_world_3d().direct_space_state
	var from_pos := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from_pos, desired, 1)
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		var hit_point: Vector3 = hit["position"]
		var back := (from_pos - hit_point)
		if back.length() > 0.01:
			desired = hit_point + back.normalized() * 0.28
	if holdable.has_method("is_drag_only") and bool(holdable.call("is_drag_only")):
		var forward := -transform.basis.z
		forward.y = 0.0
		forward = forward.normalized()
		var drag_pos := global_position + forward * float(GameConfig.feel_value("drag_distance", 2.3))
		# Keep the height it was picked up at: it slides along its floor.
		drag_pos.y = holdable.global_position.y
		var previous: Vector3 = holdable.global_position
		holdable.global_position = drag_pos
		held_velocity = (drag_pos - previous) / maxf(delta, 0.001)
		holdable.rotation = Vector3(0, _yaw_current + held_rotation_y, holdable.rotation.z)
	else:
		var stiffness := float(GameConfig.feel_value("wobble_stiffness", 14.0))
		var damping := float(GameConfig.feel_value("wobble_damping", 6.0))
		var offset: Vector3 = desired - holdable.global_position
		held_velocity += (offset * stiffness - held_velocity * damping) * delta
		if held_velocity.length() > 9.0:
			held_velocity = held_velocity.normalized() * 9.0
		holdable.global_position += held_velocity * delta
		var forward2 := -transform.basis.z
		var right2 := transform.basis.x
		var tilt_x := clampf(held_velocity.dot(forward2) * -0.03, -0.18, 0.18) + _pitch_current * 0.3
		var tilt_z := clampf(held_velocity.dot(right2) * 0.035, -0.2, 0.2)
		holdable.rotation.x = lerpf(holdable.rotation.x, tilt_x, minf(1.0, delta * 8.0))
		holdable.rotation.z = lerpf(holdable.rotation.z, tilt_z, minf(1.0, delta * 8.0))
		holdable.rotation.y = lerp_angle(holdable.rotation.y, _yaw_current + held_rotation_y, minf(1.0, delta * 10.0))
	_update_ghost()


func _update_ghost() -> void:
	placement_visible = false
	placement_valid = false
	if _ghost == null or camera == null:
		return
	var from_pos := camera.global_position
	var forward := -camera.global_transform.basis.z
	var to_pos := from_pos + forward * 4.2
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		_ghost.visible = false
		_ghost_label.visible = false
		return
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	placement_point = point
	placement_visible = true
	placement_valid = normal.y > 0.55
	_ghost.visible = true
	_ghost_label.visible = true
	_ghost.global_position = point + normal * 0.04
	_ghost.rotation.y = _yaw_current + held_rotation_y
	if held != null:
		var half := float(held.get("half_height"))
		_ghost.scale = Vector3(1.0, 1.0, 1.0)
		_ghost_label.global_position = point + Vector3(0, half + 0.42, 0)
	if placement_valid:
		_ghost_mat.albedo_color = Color(0.45, 0.8, 0.5, 0.55)
		_ghost_label.text = Strings.t("placement_ok")
	else:
		_ghost_mat.albedo_color = Color(0.9, 0.45, 0.4, 0.55)
		_ghost_label.text = Strings.t("placement_blocked")


# ---------------------------------------------------------------- carry

func pick_up(body: RigidBody3D) -> bool:
	if held != null or body == null:
		return false
	held = body
	held_rotation_y = 0.0
	held_velocity = Vector3.ZERO
	body.call("set_held", true)
	AudioFx.play_material(str(body.get("material_name")), "pickup")
	item_picked.emit(body)
	return true


func drop_held() -> void:
	if held == null:
		return
	var body := held
	held = null
	body.call("set_held", false)
	body.linear_velocity = velocity * 0.15
	AudioFx.play_material(str(body.get("material_name")), "putdown", 0.35)


func toss_held() -> void:
	if held == null:
		return
	var body := held
	held = null
	body.call("set_held", false)
	var forward := -camera.global_transform.basis.z
	var direction := (forward + Vector3.UP * 0.22).normalized()
	var power := float(GameConfig.feel_value("toss_power", 4.6))
	body.linear_velocity = direction * power + velocity * 0.25
	# A gentle spin, derived from the id so it is the same every toss.
	var spin_seed := absi(str(body.get("object_id")).hash()) % 3
	body.angular_velocity = Vector3(0.6 + 0.3 * spin_seed, 0.4, 0.5)
	AudioFx.play_material(str(body.get("material_name")), "putdown", 0.5)


func place_held() -> void:
	if held == null:
		return
	var body := held
	held = null
	var target_yaw := _yaw_current + held_rotation_y
	if placement_visible:
		body.global_position = placement_point + Vector3.UP * (float(body.get("half_height")) + 0.03)
	body.rotation = Vector3(0, target_yaw, 0)
	body.call("set_held", false)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	AudioFx.play_material(str(body.get("material_name")), "putdown", 0.85)
	item_placed.emit(body)


func toggle_backpack() -> void:
	var capacity := int(GameConfig.feel_value("backpack_capacity", 8))
	if held != null:
		if not bool(held.call("can_go_in_backpack")):
			backpack_notice.emit(Strings.t("backpack_heavy_msg", {"name": _body_name(held)}))
			return
		if backpack.size() >= capacity:
			backpack_notice.emit(Strings.t("backpack_full_msg", {"n": backpack.size(), "max": capacity}))
			return
		var body := held
		held = null
		body.call("store_in_backpack")
		backpack.append(body)
		AudioFx.play("ui_click", 0.8)
		backpack_notice.emit(Strings.t("backpack_stored_msg", {"name": _body_name(body)}))
		item_stored.emit(body)
		backpack_changed.emit()
		return
	if backpack.is_empty():
		backpack_notice.emit(Strings.t("backpack_empty_msg"))
		return
	var body: RigidBody3D = backpack.pop_back()
	body.call("take_out_of_backpack", hold_anchor.global_position)
	body.rotation = Vector3(0, _yaw_current, 0)
	held = body
	held_rotation_y = 0.0
	held_velocity = Vector3.ZERO
	body.call("set_held", true)
	AudioFx.play_material(str(body.get("material_name")), "pickup")
	backpack_notice.emit(Strings.t("backpack_taken_msg", {"name": _body_name(body)}))
	item_retrieved.emit(body)
	backpack_changed.emit()


func restore_backpack(ids: Array, by_id: Dictionary) -> void:
	for old in backpack:
		if old is RigidBody3D:
			(old as RigidBody3D).call("take_out_of_backpack", global_position + Vector3(0, 1, 0))
	backpack.clear()
	if held != null:
		drop_held()
	for entry in ids:
		var body = by_id.get(str(entry), null)
		if body is RigidBody3D and not backpack.has(body):
			body.call("store_in_backpack")
			backpack.append(body)
	backpack_changed.emit()


func backpack_ids() -> Array:
	var out: Array = []
	for body in backpack:
		out.append(str(body.get("object_id")))
	return out


func _body_name(body: Object) -> String:
	if body != null and body.has_method("display_name"):
		return str(body.call("display_name"))
	return "?"


# ----------------------------------------------------------------- tools

func get_tool_id() -> String:
	var owned: Array = GameState.owned_tools
	if owned.is_empty():
		return "wrench"
	tool_index = clampi(tool_index, 0, owned.size() - 1)
	return str(owned[tool_index])


func select_tool_index(index: int) -> void:
	var owned: Array = GameState.owned_tools
	if index < 0 or index >= owned.size():
		return
	tool_index = index
	AudioFx.play("ui_click", 0.7, 1.1)
	tool_changed.emit(get_tool_id())


func cycle_tool(direction: int) -> void:
	var owned: Array = GameState.owned_tools
	if owned.is_empty():
		return
	var next := tool_index + direction
	if next < 0:
		next = owned.size() - 1
	if next >= owned.size():
		next = 0
	select_tool_index(next)


func refresh_tools() -> void:
	var owned: Array = GameState.owned_tools
	if owned.is_empty():
		tool_index = 0
	else:
		tool_index = clampi(tool_index, 0, owned.size() - 1)


func tool_display_text() -> String:
	var tool_id := get_tool_id()
	var data := ToolBelt.data_for(tool_id)
	var number := tool_index + 1
	return "%d. %s" % [number, Strings.t(str(data.get("name_key", "tool_wrench_name")))]


# ------------------------------------------------------------------ look

func get_look_collider() -> Object:
	if interact_ray != null and interact_ray.is_colliding():
		return interact_ray.get_collider()
	return null


func get_target_root(collider: Object) -> Node:
	var node: Node = collider as Node
	var guard := 0
	while node != null and guard < 10:
		if node.is_in_group("interactables") or node.is_in_group("holdables"):
			return node
		node = node.get_parent()
		guard += 1
	return collider as Node


func get_interact_kind(collider: Object) -> String:
	var root := get_target_root(collider)
	if root == null:
		return ""
	if root.has_meta("interact_kind"):
		return str(root.get_meta("interact_kind"))
	if root.is_in_group("holdables"):
		return "holdable"
	return ""


func current_target() -> Dictionary:
	var collider := get_look_collider()
	if collider == null:
		return {"root": null, "kind": ""}
	return {"root": get_target_root(collider), "kind": get_interact_kind(collider)}


func is_holding() -> bool:
	return held != null


func is_holding_two_hand() -> bool:
	if held == null:
		return false
	return bool(held.call("is_two_hand"))


func held_display_name() -> String:
	if held == null:
		return ""
	return _body_name(held)


func set_camera_options(p_fov: float, p_bob: bool, p_smoothing: bool, p_free_rotate: bool) -> void:
	fov_value = clampf(p_fov, 50.0, 115.0)
	bob_enabled = p_bob
	smoothing_enabled = p_smoothing
	free_rotate = p_free_rotate
	_apply_camera_options()


func _apply_camera_options() -> void:
	if camera != null:
		camera.fov = fov_value
	if not smoothing_enabled:
		_yaw_current = _yaw_target
		_pitch_current = _pitch_target


func reset_to_spawn(pos: Vector3, yaw: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_yaw_target = yaw
	_pitch_target = 0.0
	_yaw_current = yaw
	_pitch_current = 0.0
	rotation.y = yaw
	if held != null:
		drop_held()
