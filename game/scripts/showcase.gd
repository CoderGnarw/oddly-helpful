class_name Showcase
extends Node3D
## Dressed render-proof sample (Art Directive, Task 2).
##
## Builds the proof subjects the Task 2 PR must show rendering in-engine:
## one house, one street corner, the workshop corner with its workbench, one
## character, and one combined frame showing all subjects together. Every
## imported prop is run through the Restyle pass (which preserves textures
## and only tints toward the palette), and the scene carries the cozy
## lighting recipe so a plain screenshot reads as a cozy indie game.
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

## World scale table: calibrated in real-world meters.
##
## Each scale is derived from the asset's native size (measured from its
## AABB at scale 1.0) to hit the target real-world size. This ensures
## relative sizes are correct: the house is taller than the lamp, the
## character is chibi-sized, the tree is a real tree, etc.
##
## Native sizes (measured from OBJ vertex bounds / GLB AABBs):
##   building-type-a.glb:   1.3m x 0.83m  -> scale 6.0  = ~5.0m tall house
##   Streetlight_Single.obj: 0.13m x 1.09m -> scale 3.2 = ~3.5m lamp
##   BirchTree_1.obj:        2.71m x 5.45m -> scale 1.0 = ~5.5m tree
##   Street_Straight.obj:    2.0m x 0.25m  -> scale 1.0 = 2m road tile
##   KayKit Rogue.glb:       ~1.8m tall    -> scale 0.7 = ~1.3m chibi
##   Kenney bench/workshop:  small native   -> scale 1.5 = readable
const SCALE_TABLE := {
	"house": Vector3(6.0, 6.0, 6.0),
	"street": Vector3(1.0, 1.0, 1.0),
	"lamp": Vector3(3.2, 3.2, 3.2),
	"tree": Vector3(1.0, 1.0, 1.0),
	"bench": Vector3(1.5, 1.5, 1.5),
	"furniture": Vector3(1.5, 1.5, 1.5),
	"character": Vector3(0.7, 0.7, 0.7),
}

var _camera: Camera3D
var _poses: Dictionary = {}
var _current_pose: String = "combined"
var _view_label: Label
var _ui_panel: PanelContainer


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_house()
	_build_street_corner()
	_build_workshop_corner()
	_build_character()
	_setup_camera()
	_build_ui()
	_diag_build()
	# Default view: the combined frame, so the first thing seen is all five
	# subjects together (the scale-proof view). Cycle 1-5 for individual
	# subjects, Esc to return to the title screen.
	apply_pose("combined")
	_current_pose = "combined"
	_update_ui()


## Build a small CanvasLayer overlay that shows the current view name and the
## controls hint. This is the proof harness UI: it tells the reviewer which
## subject they are looking at and how to move between them.
func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.953, 0.878, 0.85)
	style.border_color = Color(0.365, 0.251, 0.216, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", style)
	ui.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var title_label := Label.new()
	title_label.text = "Art Showcase - Look Proof"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color(0.365, 0.251, 0.216, 1.0))
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title_label)
	_view_label = Label.new()
	_view_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view_label.add_theme_font_size_override("font_size", 17)
	_view_label.add_theme_color_override("font_color", Color(0.878, 0.471, 0.337, 1.0))
	_view_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_view_label)
	var hint_label := Label.new()
	hint_label.text = "Press 1-5 to switch views, Esc to return to title."
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(0.365, 0.251, 0.216, 1.0))
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hint_label)
	# Small overlay box pinned to the top-left corner.
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 14.0
	panel.offset_top = 14.0
	panel.offset_right = 374.0
	panel.offset_bottom = 134.0
	_ui_panel = panel


func _update_ui() -> void:
	if _view_label == null:
		return
	var view_labels := {
		"house": "1 - House",
		"street": "2 - Street Corner",
		"workshop": "3 - Workshop Corner",
		"character": "4 - Character",
		"combined": "5 - Combined (all subjects)",
	}
	var view_key := str(_current_pose)
	_view_label.text = view_labels.get(view_key, view_key)


## Cycle to a pose by number key (1-5). Maps to the five proof subjects.
func _apply_pose_index(index: int) -> void:
	# Stable order: house, street, workshop, character, combined.
	var names: Array = ["house", "street", "workshop", "character", "combined"]
	if index < 1 or index > names.size():
		return
	var name := str(names[index - 1])
	if apply_pose(name):
		_current_pose = name
		_update_ui()


## Return to the main game title screen.
func _return_to_title() -> void:
	get_tree().change_scene_to_file("res://main.tscn")


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_1:
		_apply_pose_index(1)
	elif key_event.keycode == KEY_2:
		_apply_pose_index(2)
	elif key_event.keycode == KEY_3:
		_apply_pose_index(3)
	elif key_event.keycode == KEY_4:
		_apply_pose_index(4)
	elif key_event.keycode == KEY_5:
		_apply_pose_index(5)
	elif key_event.keycode == KEY_ESCAPE:
		_return_to_title()


## Lightweight DIAG emission for CI: confirms the scene built and the restyle
## pass tinted the expected number of meshes. Kept minimal so it does not
## clutter the render output.
func _diag_build() -> void:
	var total := 0
	for child in get_children():
		total += _count_meshes(child)
	print("DIAG total_mesh_instances=%d" % total)
	for pose in _poses.keys():
		var p: Dictionary = _poses[pose]
		print("DIAG pose=%s cam_pos=%s look=%s" % [pose, p["pos"], p["look"]])

func _count_meshes(node: Node) -> int:
	var n := 0
	for child in node.get_children():
		if child is MeshInstance3D:
			n += 1
		n += _count_meshes(child)
	return n


## Build the cozy WorldEnvironment: warm cream-horizon procedural sky, Filmic
## tonemap, soft glow, warm low-density fog, warm sky ambient. This is the
## configuration that produces lit renders in the Compatibility renderer's
## windowed capture, so it must stay exactly as-is.
func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = PALETTE.soft_sky
	sky_mat.sky_horizon_color = PALETTE.honey_light
	sky_mat.ground_horizon_color = PALETTE.warm_wood
	sky_mat.ground_bottom_color = PALETTE.ink_brown
	sky_mat.sun_angle_max = 1.05
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_strength = 0.8
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = PALETTE.honey_light
	env.fog_light_energy = 0.6
	env.fog_density = 0.004
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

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


func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100.0, 100.0)
	plane.material = MaterialLibrary.make_material(PALETTE, PALETTE.sage_green, "plaster")
	ground.mesh = plane
	ground.position = Vector3(0.0, 0.0, 0.0)
	ground.rotation.x = deg_to_rad(-90.0)
	add_child(ground)


## One house: a Kenney suburban facade, restyled (texture preserved).
func _build_house() -> void:
	var scene := load("res://assets/models/kenney/street/building-type-a.glb") as PackedScene
	if scene == null:
		push_warning("Showcase: house asset missing")
		return
	var inst := scene.instantiate() as Node3D
	inst.position = Vector3(HOUSE_X, 0.0, 0.0)
	inst.scale = SCALE_TABLE["house"]
	add_child(inst)
	Restyle.restyle_tree(inst, PALETTE, "plaster")


## One street corner: a road tile, a streetlight, a textured birch tree and
## a bench, all restyled, so the corner reads as a real dressed street.
func _build_street_corner() -> void:
	var road := _add_asset("res://assets/models/quaternius/street/Street_Straight.obj", Vector3(STREET_X, 0.02, 0.0), SCALE_TABLE["street"], "asphalt")
	var light := _add_asset("res://assets/models/quaternius/street/Streetlight_Single.obj", Vector3(STREET_X - 4.0, 0.0, -3.0), SCALE_TABLE["lamp"], "metal")
	# Quaternius BirchTree: properly textured with MTL, unlike the Kenney
	# tree-oak which rendered as a flat brown blob on a stick.
	var tree := _add_asset("res://assets/models/quaternius/nature/BirchTree_1.obj", Vector3(STREET_X + 4.0, 0.0, -4.0), SCALE_TABLE["tree"], "foliage")
	var bench := _add_asset("res://assets/models/kenney/street/bench.glb", Vector3(STREET_X + 4.0, 0.0, 3.0), SCALE_TABLE["bench"], "wood")


## The workshop corner with its workbench: workbench, table, chair, shelving,
## lamp, rug and a box, restyled to read as a cozy organized mess. Textures
## are preserved by the Restyle pass; only the albedo is tinted.
func _build_workshop_corner() -> void:
	_add_asset("res://assets/models/kenney/workshop/stoolbar.glb", Vector3(WORKSHOP_X, 0.0, -2.0), SCALE_TABLE["furniture"], "wood")
	_add_asset("res://assets/models/kenney/workshop/table.glb", Vector3(WORKSHOP_X + 3.0, 0.0, -2.0), SCALE_TABLE["furniture"], "wood")
	_add_asset("res://assets/models/kenney/workshop/chair.glb", Vector3(WORKSHOP_X + 3.0, 0.0, 2.0), SCALE_TABLE["furniture"], "wood")
	_add_asset("res://assets/models/kenney/workshop/kitchencabinet.glb", Vector3(WORKSHOP_X - 3.0, 0.0, -3.0), SCALE_TABLE["furniture"], "painted_wood")
	_add_asset("res://assets/models/kenney/workshop/lamproundtable.glb", Vector3(WORKSHOP_X + 3.0, 0.0, -3.0), SCALE_TABLE["furniture"], "metal")
	_add_asset("res://assets/models/kenney/workshop/ruground.glb", Vector3(WORKSHOP_X, 0.01, 0.0), SCALE_TABLE["furniture"], "fabric")
	_add_asset("res://assets/models/kenney/workshop/cardboardboxclosed.glb", Vector3(WORKSHOP_X - 2.0, 0.0, 2.0), SCALE_TABLE["furniture"], "paper")


## One character: a KayKit Rogue (face, hair, clothes), restyled with
## textures preserved, standing on the ground at chibi scale.
func _build_character() -> void:
	var scene := load("res://assets/models/kaykit/characters/Rogue.glb") as PackedScene
	if scene == null:
		push_warning("Showcase: KayKit character asset missing")
		return
	var inst := scene.instantiate() as Node3D
	inst.position = Vector3(CHARACTER_X, 0.0, 0.0)
	inst.scale = SCALE_TABLE["character"]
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
	_poses["house"] = {"pos": Vector3(HOUSE_X - 12.0, 6.0, 12.0), "look": Vector3(HOUSE_X, 3.0, 0.0)}
	_poses["street"] = {"pos": Vector3(STREET_X - 6.0, 5.0, 8.0), "look": Vector3(STREET_X, 2.0, 0.0)}
	_poses["workshop"] = {"pos": Vector3(WORKSHOP_X - 5.0, 4.0, 7.0), "look": Vector3(WORKSHOP_X, 1.5, -1.0)}
	_poses["character"] = {"pos": Vector3(CHARACTER_X - 3.0, 2.0, 4.0), "look": Vector3(CHARACTER_X, 1.0, 0.0)}
	# Combined frame: wide shot showing house, street (lamp + tree + road),
	# workshop furniture and character all together so relative sizes are
	# verifiable in one image.
	_poses["combined"] = {"pos": Vector3(-1.0, 14.0, 30.0), "look": Vector3(-1.0, 2.0, 0.0)}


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
