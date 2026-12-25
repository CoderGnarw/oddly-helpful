extends Node3D
## A resident: rounded chibi person built from simple shapes (A5).
##
## Heritage roles share this one script: Herbert stands at the job site
## watching and reacting live (T4); Wanda and Pip wander simple street
## loops and greet by memory (T3). Personality comes from idle sway,
## head-turning toward the player and dialogue, never from a run cycle.
## The interaction Area3D is what the player's ray finds; main.gd reads
## the interact_kind meta and routes the conversation.

var npc_id: String = "herbert"
var display_name_key: String = "herbert_name"
var shirt_color: Color = Color(0.878, 0.471, 0.337, 1.0)
var pants_color: Color = Color(0.463, 0.553, 0.478, 1.0)
var hat_color: Color = Color(0.969, 0.863, 0.435, 1.0)
var skin_color: Color = Color(1.0, 0.875, 0.769, 1.0)
var person_scale: float = 1.0
var waypoints: Array = []
var wander_speed: float = 0.9
var wait_seconds: float = 2.0

var player_ref: Node3D
var visual_root: Node3D

var _time: float = 0.0
var _waypoint_index: int = 0
var _wait_timer: float = 0.0


func _ready() -> void:
	add_to_group("interactables")
	set_meta("interact_kind", "npc")
	set_meta("npc_id", npc_id)
	scale = Vector3.ONE * person_scale
	visual_root = Node3D.new()
	visual_root.name = "Visuals"
	add_child(visual_root)
	_build_person()
	var area := Area3D.new()
	area.name = "InteractArea"
	area.monitoring = false
	area.monitorable = true
	area.collision_layer = 4
	area.collision_mask = 0
	add_child(area)
	WorldBuilder.add_collision(area, WorldBuilder.capsule_shape(0.5, 1.9), Vector3(0, 1.0, 0))


func _build_person() -> void:
	# Legs, body, arms, head, hat, eyes: simple shapes, big readable forms.
	WorldBuilder.add_cylinder_mesh(visual_root, Vector3(-0.13, 0.32, 0), 0.09, 0.64, pants_color)
	WorldBuilder.add_cylinder_mesh(visual_root, Vector3(0.13, 0.32, 0), 0.09, 0.64, pants_color)
	WorldBuilder.add_capsule_mesh(visual_root, Vector3(0, 1.08, 0), 0.33, 1.05, shirt_color)
	WorldBuilder.add_capsule_mesh(visual_root, Vector3(-0.44, 1.18, 0), 0.09, 0.62, shirt_color, Vector3(0, 0, deg_to_rad(18)))
	WorldBuilder.add_capsule_mesh(visual_root, Vector3(0.44, 1.18, 0), 0.09, 0.62, shirt_color, Vector3(0, 0, deg_to_rad(-18)))
	WorldBuilder.add_sphere_mesh(visual_root, Vector3(0, 1.82, 0), 0.30, skin_color)
	WorldBuilder.add_sphere_mesh(visual_root, Vector3(-0.11, 1.87, 0.26), 0.038, WorldBuilder.INK)
	WorldBuilder.add_sphere_mesh(visual_root, Vector3(0.11, 1.87, 0.26), 0.038, WorldBuilder.INK)
	WorldBuilder.add_sphere_mesh(visual_root, Vector3(0, 1.79, 0.30), 0.055, Color(0.94, 0.76, 0.65, 1.0))
	# Hat with a brim, sized by person so Herbert reads "serious collector".
	WorldBuilder.add_cylinder_mesh(visual_root, Vector3(0, 2.09, 0), 0.43, 0.05, hat_color)
	WorldBuilder.add_cylinder_mesh(visual_root, Vector3(0, 2.20, 0), 0.27, 0.22, hat_color)
	if npc_id == "herbert":
		# Very serious eyebrows: two ink boxes, angled with intent.
		WorldBuilder.add_box_mesh(visual_root, Vector3(0.16, 0.035, 0.03), Vector3(-0.11, 1.97, 0.28), WorldBuilder.INK, Vector3(0, 0, deg_to_rad(-10)))
		WorldBuilder.add_box_mesh(visual_root, Vector3(0.16, 0.035, 0.03), Vector3(0.11, 1.97, 0.28), WorldBuilder.INK, Vector3(0, 0, deg_to_rad(10)))


func _process(delta: float) -> void:
	_time += delta
	if visual_root != null:
		var bob_speed := 2.2 if _is_wandering() else 1.5
		visual_root.position.y = absf(sin(_time * bob_speed)) * 0.035
		visual_root.rotation.z = sin(_time * 1.5) * 0.02
	if _update_wander(delta):
		return
	_face_player(delta)


func _is_wandering() -> bool:
	return waypoints.size() >= 2 and _wait_timer <= 0.0


func _update_wander(delta: float) -> bool:
	if waypoints.size() < 2:
		return false
	if _wait_timer > 0.0:
		_wait_timer -= delta
		_face_player(delta)
		return true
	var target: Vector3 = waypoints[_waypoint_index]
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.3:
		_waypoint_index = (_waypoint_index + 1) % waypoints.size()
		_wait_timer = wait_seconds * randf_range(0.7, 1.4)
		_face_player(delta)
		return true
	var direction := to_target.normalized()
	global_position += direction * wander_speed * delta
	global_position.y = 0.0
	_turn_toward(atan2(direction.x, direction.z), delta)
	return true


func _face_player(delta: float) -> void:
	if player_ref == null:
		return
	var to_player := player_ref.global_position - global_position
	to_player.y = 0.0
	if to_player.length() < 0.15:
		return
	_turn_toward(atan2(to_player.x, to_player.z), delta)


func _turn_toward(target_yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 3.5))


func display_name() -> String:
	return Strings.t(display_name_key)
