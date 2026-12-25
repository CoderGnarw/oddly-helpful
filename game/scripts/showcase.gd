class_name Showcase
extends Node3D
## Dressed render-proof sample (Art Directive, Task 2).
##
## Builds the four proof subjects the Task 2 PR must show rendering in-engine:
## one house, one street corner, the workshop corner with its workbench, and
## one character. Every imported prop is run through the Restyle pass so it
## reads toward the warm pastel palette, and the scene carries the cozy
## lighting recipe (warm directional sun, sky ambient, glow, soft fog) so a
## plain screenshot reads as a cozy indie game with no UI.
##
## Layout runs along the X axis so each subject has its own camera pose. The
## screenshot harness (tools/screenshot.gd) drives poses by name and captures
## one PNG per subject.

var PALETTE: Palette = Palette.new()

# Subject spacing along X.
const HOUSE_X := -20.0
const STREET_X := -8.0
const WORKSHOP_X := 5.0
const CHARACTER_X := 18.0

# Kenney/Quaternius models are authored small; these scales bring them to
# human-readable size so the camera (a few metres away) sees them clearly.
const HOUSE_SCALE := Vector3(3.5, 3.5, 3.5)
const STREET_SCALE := Vector3(3.0, 3.0, 3.0)
const WORKSHOP_SCALE := Vector3(2.5, 2.5, 2.5)
const CHARACTER_SCALE := Vector3(2.0, 2.0, 2.0)

var _camera: Camera3D
var _poses: Dictionary = {}


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_house()
	_build_street_corner()
	_build_workshop_corner()
	_build_character()
	_setup_camera()
	_diag_build()


## Diagnostics for the render harness: report total mesh count, scene bounds,
## and camera poses. Surfaced via the render step so a mis-scaled or missing
## subject is visible without a GPU.
func _diag_build() -> void:
	var all_meshes: Array = _collect_meshes(self)
	print("DIAG total_mesh_instances=%d" % all_meshes.size())
	var scene_min := Vector3(1e9, 1e9, 1e9)
	var scene_max := Vector3(-1e9, -1e9, -1e9)
	for m in all_meshes:
		var aabb: AABB = m.get_aabb()
		var gp: AABB = m.global_transform * aabb
		var corner_min: Vector3 = gp.position
		var corner_max: Vector3 = gp.position + gp.size
		scene_min = Vector3(min(scene_min.x, corner_min.x), min(scene_min.y, corner_min.y), min(scene_min.z, corner_min.z))
		scene_max = Vector3(max(scene_max.x, corner_max.x), max(scene_max.y, corner_max.y), max(scene_max.z, corner_max.z))
	print("DIAG scene_bounds min=%s max=%s" % [str(scene_min), str(scene_max)])
	for pose in _poses.keys():
		var p: Dictionary = _poses[pose]
		print("DIAG pose=%s cam_pos=%s look=%s" % [pose, str(p["pos"]), str(p["look"])])


func _collect_meshes(node: Node) -> Array:
	var out: Array = []
	for child in node.get_children():
		if child is MeshInstance3D:
			out.append(child)
		out += _collect_meshes(child)
	return out


## Build the cozy WorldEnvironment: warm cream sky dome, Filmic tonemap,
## soft glow, warm low-density fog, warm ambient. The sky is a large dome
## mesh (not just an Environment background) because the Compatibility
## renderer reliably renders mesh geometry but can drop Environment sky
## backgrounds in a windowed capture.
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = PALETTE.soft_sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = PALETTE.cream_paper
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_strength = 0.8
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = PALETTE.honey_light
	env.fog_light_energy = 0.5
	env.fog_density = 0.004
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Sky dome: a large flattened sphere with a vertical gradient from soft
	# sky at the top to honey at the horizon. Rendered as geometry so it
	# always shows in every renderer.
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 100.0
	sphere.height = 200.0
	sphere.width_segments = 24
	sphere.height_segments = 16
	dome.mesh = sphere
	dome.position = Vector3(0.0, 50.0, 0.0)
	dome.scale = Vector3(1.0, 0.5, 1.0)
	dome.material_override = _make_sky_dome_material()
	add_child(dome)

	# Warm late-afternoon sun: honey tint, low angle for long soft shadows.
	var sun := DirectionalLight3D.new()
	sun.light_color = PALETTE.honey_light
	sun.light_energy = 1.5
	sun.rotation = Vector3(deg_to_rad(48.0), deg_to_rad(-35.0), deg_to_rad(0.0))
	sun.shadow_enabled = true
	add_child(sun)

	# A warm lamp glow for the workshop corner.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(WORKSHOP_X, 4.0, -1.5)
	lamp.light_color = PALETTE.butter_yellow
	lamp.light_energy = 3.0
	lamp.omni_range = 8.0
	lamp.omni_attenuation = 1.0
	add_child(lamp)

## Build a sky-dome gradient material: soft sky at the top fading to honey
## at the horizon. Uses a shader material so the gradient follows view angle.
func _make_sky_dome_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/sky_dome_shader.gdsh") as Shader
	mat.set_shader_parameter("top_color", PALETTE.soft_sky)
	mat.set_shader_parameter("horizon_color", PALETTE.honey_light)
	mat.set_shader_parameter("side_color", PALETTE.warm_wood)
	mat.set_shader_parameter("dome_height", 100.0)
	mat.cull_mode = 0  # CULL_MODE_DISABLED: render the dome from both sides.
	return mat


func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 80.0)
	plane.material = MaterialLibrary.make_material(PALETTE, PALETTE.sage_green, "plaster")
	ground.mesh = plane
	ground.position = Vector3(0.0, 0.0, 0.0)
	ground.rotation.x = deg_to_rad(-90.0)
	add_child(ground)


## One house: a Kenney suburban facade, restyled.
func _build_house() -> void:
	var scene := load("res://assets/models/kenney/street/building-type-a.glb") as PackedScene
	if scene == null:
		push_warning("Showcase: house asset missing")
		return
	var inst := scene.instantiate() as Node3D
	inst.position = Vector3(HOUSE_X, 0.0, 0.0)
	inst.scale = HOUSE_SCALE
	add_child(inst)
	Restyle.restyle_tree(inst, PALETTE, "plaster")


## One street corner: a road tile, a streetlight, a tree and a bench, all
## restyled, so the corner reads as a real dressed street.
func _build_street_corner() -> void:
	var road := _add_asset("res://assets/models/quaternius/street/Street_Straight.obj", Vector3(STREET_X, 0.02, 0.0), STREET_SCALE, "asphalt")
	var light := _add_asset("res://assets/models/quaternius/street/Streetlight_Single.obj", Vector3(STREET_X - 4.0, 0.0, -3.0), STREET_SCALE, "metal")
	var tree := _add_asset("res://assets/models/kenney/street/tree-oak.glb", Vector3(STREET_X + 4.0, 0.0, -4.0), STREET_SCALE, "foliage")
	var bench := _add_asset("res://assets/models/kenney/street/bench.glb", Vector3(STREET_X + 4.0, 0.0, 3.0), STREET_SCALE, "wood")


## The workshop corner with its workbench: workbench, table, chair, shelving,
## lamp, rug and a box, restyled to read as a cozy organized mess.
func _build_workshop_corner() -> void:
	_add_asset("res://assets/models/kenney/workshop/stoolbar.glb", Vector3(WORKSHOP_X, 0.0, -2.0), WORKSHOP_SCALE, "wood")
	_add_asset("res://assets/models/kenney/workshop/table.glb", Vector3(WORKSHOP_X + 3.0, 0.0, -2.0), WORKSHOP_SCALE, "wood")
	_add_asset("res://assets/models/kenney/workshop/chair.glb", Vector3(WORKSHOP_X + 3.0, 0.0, 2.0), WORKSHOP_SCALE, "wood")
	_add_asset("res://assets/models/kenney/workshop/kitchencabinet.glb", Vector3(WORKSHOP_X - 3.0, 0.0, -3.0), WORKSHOP_SCALE, "painted_wood")
	_add_asset("res://assets/models/kenney/workshop/lamproundtable.glb", Vector3(WORKSHOP_X + 3.0, 0.0, -3.0), WORKSHOP_SCALE, "metal")
	_add_asset("res://assets/models/kenney/workshop/ruground.glb", Vector3(WORKSHOP_X, 0.01, 0.0), WORKSHOP_SCALE, "fabric")
	_add_asset("res://assets/models/kenney/workshop/cardboardboxclosed.glb", Vector3(WORKSHOP_X - 2.0, 0.0, 2.0), WORKSHOP_SCALE, "paper")


## One character: a Kenney blocky townsfolk, restyled, standing on the ground.
func _build_character() -> void:
	var scene := load("res://assets/models/kenney/characters/character-a.glb") as PackedScene
	if scene == null:
		push_warning("Showcase: character asset missing")
		return
	var inst := scene.instantiate() as Node3D
	inst.position = Vector3(CHARACTER_X, 0.0, 0.0)
	inst.scale = CHARACTER_SCALE
	add_child(inst)
	Restyle.restyle_tree(inst, PALETTE, "fabric")


## Load an asset, place it, restyle it, and return the placed node (or null).
## Handles both PackedScene (GLB/GLTF) and raw Mesh (OBJ) resources.
func _add_asset(path: String, pos: Vector3, scale: Vector3, role: String) -> Node3D:
	var res := load(path)
	if res == null:
		push_warning("Showcase: asset missing at " + path)
		return null
	var inst: Node3D
	if res is PackedScene:
		inst = (res as PackedScene).instantiate() as Node3D
	elif res is Mesh:
		inst = MeshInstance3D.new()
		(inst as MeshInstance3D).mesh = res as Mesh
	else:
		push_warning("Showcase: unsupported asset type at " + path)
		return null
	if inst == null:
		push_warning("Showcase: asset did not instantiate at " + path)
		return null
	inst.position = pos
	inst.scale = scale
	add_child(inst)
	Restyle.restyle_tree(inst, PALETTE, role)
	return inst


func _setup_camera() -> void:
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.current = true
	# Cameras sit a few metres from each subject at a comfortable eye height,
	# framing the subject with sky/ground visible around it.
	_poses["house"] = {"pos": Vector3(HOUSE_X - 7.0, 4.0, 7.0), "look": Vector3(HOUSE_X, 3.0, 0.0)}
	_poses["street"] = {"pos": Vector3(STREET_X - 5.0, 4.0, 6.0), "look": Vector3(STREET_X, 2.0, 0.0)}
	_poses["workshop"] = {"pos": Vector3(WORKSHOP_X - 5.0, 4.0, 6.0), "look": Vector3(WORKSHOP_X, 1.5, -1.0)}
	_poses["character"] = {"pos": Vector3(CHARACTER_X - 4.0, 3.0, 5.0), "look": Vector3(CHARACTER_X, 1.5, 0.0)}


## Apply a named camera pose. Returns true if the pose exists.
func apply_pose(name: String) -> bool:
	if not _poses.has(name):
		return false
	var p: Dictionary = _poses[name]
	_camera.position = p["pos"]
	var target: Vector3 = p["look"]
	_camera.look_at(target, Vector3.UP)
	return true


## The list of named poses, for the screenshot harness to iterate.
func pose_names() -> Array:
	return _poses.keys()
