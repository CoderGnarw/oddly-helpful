extends RigidBody3D
## A thing the player can pick up: RigidBody3D plus game tags.
##
## Tags drive everything above the mesh: material picks the layered
## foley (A6), size_class decides one-hand, two-hand, drag or backpack,
## love/memory/odd tags feed Herbert's sorting system, desired_zone is
## the soft scoring target (S5). The mesh and collision are built by
## main.gd; this script owns behavior while held, stored or dropped.

var object_id: String = ""
var display_name_key: String = ""
var material_name: String = "wood"
var size_class: String = "small"  # small | medium | heavy | very_heavy
var half_height: float = 0.2
var tags: Array = []
var desired_zone: String = ""
var love_score: int = 0
var memory_score: int = 0
var oddness: int = 0
var size_rank: int = 0

var is_held: bool = false
var is_stored: bool = false
var _last_sound_msec: int = 0
var _normal_layer: int = 2


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 6
	var physics_mat := PhysicsMaterial.new()
	physics_mat.roughness = 0.9
	physics_mat.bounce = 0.05  # cozy physics: almost no bounce (H7)
	physics_material_override = physics_mat
	linear_damp_mode = RigidBody3D.DAMPING_MODE_COMBINE
	angular_damp_mode = RigidBody3D.DAMPING_MODE_COMBINE
	body_entered.connect(_on_body_entered)


func setup(data: Dictionary) -> void:
	object_id = str(data.get("id", object_id))
	display_name_key = str(data.get("name_key", display_name_key))
	material_name = str(data.get("material", material_name))
	size_class = str(data.get("size_class", size_class))
	half_height = float(data.get("half_height", half_height))
	tags = data.get("tags", tags)
	desired_zone = str(data.get("desired_zone", ""))
	love_score = int(data.get("love", 0))
	memory_score = int(data.get("memory", 0))
	oddness = int(data.get("odd", 0))
	size_rank = int(data.get("size_rank", 0))
	mass = float(data.get("mass", 1.0))
	linear_damp = 0.5
	angular_damp = 1.4


func display_name() -> String:
	return Strings.t(display_name_key)


func is_two_hand() -> bool:
	return size_class == "heavy" or size_class == "very_heavy"


func is_drag_only() -> bool:
	return size_class == "very_heavy"


func can_go_in_backpack() -> bool:
	return size_class == "small"


func set_held(on: bool) -> void:
	is_held = on
	if on:
		# Frozen kinematically while held: the player script eases the
		# body toward the hold anchor, giving the soft wobble (H1).
		# On release it leaves the hands with real physics.
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		sleeping = false
	else:
		freeze = false
		sleeping = false


func store_in_backpack() -> void:
	is_stored = true
	is_held = false
	freeze = true
	visible = false
	collision_layer = 0
	collision_mask = 0
	sleeping = true


func take_out_of_backpack(at: Vector3) -> void:
	is_stored = false
	visible = true
	collision_layer = _normal_layer
	collision_mask = 3  # layers 1 (world) and 2 (other holdables)
	global_position = at
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze = false
	sleeping = false


func get_state_dict() -> Dictionary:
	return {
		"pos": [global_position.x, global_position.y, global_position.z],
		"rot": [rotation.x, rotation.y, rotation.z],
		"hidden": is_stored,
	}


func apply_state_dict(data: Dictionary) -> void:
	var pos: Array = data.get("pos", [])
	if pos.size() == 3:
		global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	var rot: Array = data.get("rot", [])
	if rot.size() == 3:
		rotation = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if bool(data.get("hidden", false)):
		store_in_backpack()


func _on_body_entered(_body: Node) -> void:
	if is_held or is_stored:
		return
	var now := Time.get_ticks_msec()
	if now - _last_sound_msec < 200:
		return
	if linear_velocity.length() < 0.7:
		return
	_last_sound_msec = now
	AudioFx.play_material(material_name, "putdown", 0.7)
