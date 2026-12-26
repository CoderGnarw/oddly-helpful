extends Node3D
## Main: builds the street, wires systems together, owns job flow.
##
## The single scene (main.tscn) is just this root node. The world is
## constructed by the builders below using WorldBuilder helpers, which
## keeps the whole street readable in one file for a beginner. Gameplay
## truth lives in GameState; this script routes signals between the
## player (hands), targets (repairs, cleaning), residents (dialogue),
## the HUD (presentation) and the save system.
##
## Layout (metres, +Z toward the workshop back wall):
##   workshop interior z 3..11, door on south wall z=3
##   street east-west around z=0
##   Herbert's house and open garage across the street, z -8..-13
##   two decorative facades west, trees and lamps along the street

const HoldableScript := preload("res://scripts/holdable.gd")
const RepairScript := preload("res://scripts/repair_target.gd")
const CleanScript := preload("res://scripts/cleanable.gd")
const NpcScript := preload("res://scripts/collector_npc.gd")
const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")

const LOG_PATH := "user://oddly-helpful.log"
const SETTINGS_PATH := "user://settings.cfg"
const SPAWN_POS := Vector3(0, 0.2, 8.3)
const SPAWN_YAW := PI  # face the job board on the workshop back wall

var player: Node3D
var hud: CanvasLayer
var sun_light: DirectionalLight3D

var herbert: Node3D
var wanda: Node3D
var pip: Node3D

var holdables_by_id: Dictionary = {}
var sorting_ids: Array = []
var display_ids: Array = []
var repair_by_id: Dictionary = {}
var clean_by_id: Dictionary = {}
var shelf_target: Node3D
var stool_target: Node3D
var mug_cleanable: Node3D
var chair_body: StaticBody3D
var parcel_body: StaticBody3D
var decor_nodes: Dictionary = {}
var zones: Array = []
var display_slots: Array = []
var rep_sign: Label3D

var started: bool = false
var previous_unclean_shutdown: bool = false
var settings: Dictionary = {}
var _loading_settings: bool = false

# Task 3: shared palette and scale table for dressing the real game world.
# The palette is the single source of truth (ART_GUIDE.md); every placed
# asset is restyled through Restyle.restyle_tree() toward these swatches.
var PALETTE: Palette = Palette.new()

# Debug flag for the Art Showcase proof harness. When true (default), the
# "Art Showcase (Look Proof)" button is visible on the title screen. Once
# all look gates pass (Task 3 approved), set this to false to hide the
# button from the shipped build. The showcase scene itself stays in the
# build for debugging but is not reachable from the UI when hidden.
const SHOWCASE_DEBUG_ENABLED := true

## Scale table: calibrated in real-world metres (same calibration as the
## showcase SCALE_TABLE). Each scale is derived from the asset's native
## size (measured from its AABB at scale 1.0) to hit the target size.
const SCALE_TABLE := {
	"house": Vector3(6.0, 6.0, 6.0),
	"street": Vector3(1.0, 1.0, 1.0),
	"lamp": Vector3(3.2, 3.2, 3.2),
	"tree": Vector3(1.0, 1.0, 1.0),
	"bench": Vector3(1.5, 1.5, 1.5),
	"fence": Vector3(1.5, 1.5, 1.5),
	"planter": Vector3(1.5, 1.5, 1.5),
	"bush": Vector3(1.0, 1.0, 1.0),
	"furniture": Vector3(1.5, 1.5, 1.5),
	"character": Vector3(0.7, 0.7, 0.7),
}

var dialogue_lines: Array = []
var dialogue_index: int = 0
var dialogue_name_text: String = ""
var dialogue_portrait: String = "H"
var dialogue_on_finish: Callable = Callable()

var card_current_job: String = ""
var board_selection: String = ""

var progress_counter: int = 0
var last_seen_progress: int = 0
var stuck_elapsed: float = 0.0
var autosave_pending: bool = false
var autosave_timer: float = 0.0


func _ready() -> void:
	add_to_group("game_main")
	seed(20261225)
	_load_settings()
	previous_unclean_shutdown = _detect_previous_crash()
	_log_line("session_started version=" + GameConfig.version)
	_build_environment()
	_build_street_scene()
	_build_workshop()
	_build_collector_place()
	_build_residents()
	_build_player()
	_build_hud()
	_connect_signals()
	_apply_settings_to_systems()
	hud.call("set_version_text", GameConfig.version)
	# Hide the Art Showcase proof button if the debug flag is off (all
	# look gates passed). The scene stays in the build for debugging.
	if not SHOWCASE_DEBUG_ENABLED:
		hud.call("set_showcase_visible", false)
	if previous_unclean_shutdown and not _is_smoke_test():
		hud.call("show_crash_dialog")
	_refresh_all_hud()
	var args := OS.get_cmdline_user_args()
	if args.has("--smoke-test"):
		await _run_smoke_test()
		return
	_log_line("title_shown")


func _is_smoke_test() -> bool:
	return OS.get_cmdline_user_args().has("--smoke-test")


func _run_smoke_test() -> void:
	started = true
	player.set("game_started", true)
	player.set("controls_locked", false)
	hud.call("hide_title")
	await get_tree().create_timer(1.5).timeout
	print("SMOKE_TEST_PASS version=%s holdables=%d repairs=%d" % [
		GameConfig.version, holdables_by_id.size(), repair_by_id.size()
	])
	_log_line("clean_shutdown smoke")
	get_tree().quit(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_capture_world_state()
		if started:
			GameState.save_game("autosave")
		_log_line("clean_shutdown window_close")
		get_tree().quit()


# ------------------------------------------------------------ settings

func _load_settings() -> void:
	settings = {
		"master_vol": 1.0,
		"music_vol": 0.7,
		"sfx_vol": 1.0,
		"fov": 75.0,
		"text_percent": 100.0,
		"bob": true,
		"smoothing": true,
		"subtitles": true,
		"free_rotate": false,
		"fullscreen": false,
		"quality": 1,
		"key_interact": 69,
		"key_notebook": 81,
		"key_backpack": 4194306,
	}
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for key in settings.keys():
			if cfg.has_section_key("settings", key):
				settings[key] = cfg.get_value("settings", key, settings[key])


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in settings.keys():
		cfg.set_value("settings", key, settings[key])
	cfg.save(SETTINGS_PATH)


func _apply_settings_to_systems() -> void:
	_loading_settings = true
	hud.call("set_option_values", settings)
	_loading_settings = false
	_apply_options_from_hud(false)


func _apply_options_from_hud(save_it: bool) -> void:
	if _loading_settings:
		return
	settings = hud.call("get_option_values")
	AudioFx.master_vol = float(settings.get("master_vol", 1.0))
	AudioFx.music_vol = float(settings.get("music_vol", 0.7))
	AudioFx.sfx_vol = float(settings.get("sfx_vol", 1.0))
	AudioFx.apply_volumes()
	hud.set("subtitles_enabled", bool(settings.get("subtitles", true)))
	if player != null:
		player.call(
			"set_camera_options",
			float(settings.get("fov", 75.0)),
			bool(settings.get("bob", true)),
			bool(settings.get("smoothing", true)),
			bool(settings.get("free_rotate", false))
		)
	hud.call("apply_text_scale", float(settings.get("text_percent", 100.0)) / 100.0)
	_apply_quality(int(settings.get("quality", 1)))
	if not _is_smoke_test() and DisplayServer.get_name() != "headless":
		if bool(settings.get("fullscreen", false)):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_apply_rebinds()
	if save_it:
		_save_settings()


func _apply_quality(index: int) -> void:
	var scales := [0.75, 1.0, 1.2]
	var clamped := clampi(index, 0, 2)
	get_tree().root.content_scale_factor = float(scales[clamped])
	if sun_light != null:
		sun_light.shadow_enabled = clamped > 0


func _apply_rebinds() -> void:
	if hud == null:
		return
	var codes: Dictionary = hud.get("rebind_codes")
	for action in ["interact", "notebook", "backpack"]:
		_apply_rebind_action(action, int(codes.get(action, 69)))


func _apply_rebind_action(action: String, code: int) -> void:
	if not InputMap.has_action(action):
		return
	InputMap.action_erase_events(action)
	var event := InputEventKey.new()
	event.physical_keycode = code
	InputMap.action_add_event(action, event)


func _on_rebind_changed(action: String, code: int) -> void:
	_apply_rebind_action(action, code)
	settings = hud.call("get_option_values")
	_save_settings()
	hud.call("show_toast", Strings.t("autosaved_msg"))


# ------------------------------------------------------------------ log

func _detect_previous_crash() -> bool:
	if not FileAccess.file_exists(LOG_PATH):
		return false
	var text := FileAccess.get_file_as_string(LOG_PATH)
	var last_start := text.rfind("session_started")
	var last_clean := text.rfind("clean_shutdown")
	return last_start > last_clean and last_start >= 0


func _log_line(message: String) -> void:
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line(message)
		file.close()


# ------------------------------------------------------------ environment

func _build_environment() -> void:
	# Cozy lighting recipe (matches the showcase): warm cream-horizon
	# procedural sky, Filmic tonemap, soft glow, warm low-density fog,
	# warm sky ambient. This is the configuration that produces lit,
	# cozy renders in the Compatibility renderer.
	var environment := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = PALETTE.soft_sky
	sky_mat.sky_horizon_color = PALETTE.honey_light
	sky_mat.ground_horizon_color = PALETTE.warm_wood
	sky_mat.ground_bottom_color = PALETTE.ink_brown
	sky_mat.sun_angle_max = 1.05
	var sky := Sky.new()
	sky.sky_material = sky_mat
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.3
	environment.glow_strength = 0.8
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_hdr_threshold = 1.0
	environment.fog_enabled = true
	environment.fog_light_color = PALETTE.honey_light
	environment.fog_light_energy = 0.6
	environment.fog_density = 0.004
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "Sun"
	sun_light.rotation_degrees = Vector3(-50, -38, 0)
	sun_light.light_color = PALETTE.honey_light
	sun_light.light_energy = 1.5
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 80.0
	add_child(sun_light)

	# Warm workshop lamp glow for the interior.
	var lamp_glow := OmniLight3D.new()
	lamp_glow.position = Vector3(0, 2.9, 7)
	lamp_glow.light_color = PALETTE.butter_yellow
	lamp_glow.light_energy = 0.9
	lamp_glow.omni_range = 7.0
	add_child(lamp_glow)


func _interactable(body: StaticBody3D, kind: String) -> StaticBody3D:
	body.collision_layer = 4
	body.collision_mask = 0
	body.add_to_group("interactables")
	body.set_meta("interact_kind", kind)
	return body


func _box(name_text: String, size: Vector3, pos: Vector3, color: Color, rot_y: float = 0.0) -> StaticBody3D:
	return WorldBuilder.add_static_box(self, name_text, size, pos, color, rot_y)


## Task 3: place a real imported asset (GLB PackedScene or OBJ Mesh),
## restyle it toward the palette, and return the placed node. Used to
## replace graybox visual meshes with dressed assets while keeping the
## collision bodies (built separately) that define the playable space.
## Returns null if the asset is missing or unsupported.
func _dress_asset(path: String, pos: Vector3, scale: Vector3, role: String, rot_y: float = 0.0) -> Node3D:
	var res := load(path)
	if res == null:
		push_warning("Dress: asset missing at " + path)
		return null
	var inst: Node3D
	if res is PackedScene:
		inst = (res as PackedScene).instantiate() as Node3D
	elif res is Mesh:
		inst = MeshInstance3D.new()
		(inst as MeshInstance3D).mesh = res as Mesh
	else:
		push_warning("Dress: unsupported asset type at " + path)
		return null
	if inst == null:
		push_warning("Dress: asset did not instantiate at " + path)
		return null
	inst.position = pos
	inst.scale = scale
	inst.rotation.y = rot_y
	add_child(inst)
	Restyle.restyle_tree(inst, PALETTE, role)
	return inst


# ------------------------------------------------------------- the street

func _build_street_scene() -> void:
	# Ground, street strip and sidewalks. Tops: grass 0, street 0.03.
	_box("Ground", Vector3(46, 0.22, 32), Vector3(0, -0.11, -2), Color(0.72, 0.80, 0.66, 1.0))
	_box("Street", Vector3(46, 0.06, 6.5), Vector3(0, 0.0, -1.5), Color(0.78, 0.70, 0.62, 1.0))
	_box("SidewalkNorth", Vector3(46, 0.1, 1.6), Vector3(0, 0.02, -5.4), Color(0.92, 0.87, 0.76, 1.0))
	_box("SidewalkSouth", Vector3(46, 0.1, 1.6), Vector3(0, 0.02, 2.4), Color(0.92, 0.87, 0.76, 1.0))
	# Real road tile dresses the street strip (asphalt role).
	_dress_asset("res://assets/models/quaternius/street/Street_Straight.obj", Vector3(0, 0.03, -1.5), SCALE_TABLE["street"], "asphalt", 0.0)
	# Curb ramps (the step-over made visible): at both door crossings.
	for cross_x in [-0.0, 7.0]:
		var ramp := _box("CurbRamp", Vector3(1.8, 0.07, 0.9), Vector3(cross_x, 0.05, 1.75), WorldBuilder.WOOD)
		ramp.rotation.x = deg_to_rad(-9.0)
	# Garden beds and a low fence along the south side.
	_box("GardenBed", Vector3(7, 0.18, 1.1), Vector3(-4.5, 0.06, 3.4), Color(0.62, 0.50, 0.38, 1.0))
	# Real flower clumps dress the garden bed (paintable paper role).
	for i in range(4):
		_dress_asset("res://assets/models/quaternius/nature/Flower_1_Clump.obj", Vector3(-6.8 + float(i) * 1.6, 0.18, 3.4), SCALE_TABLE["bush"], "paper", float(i) * 0.3)
	# Dressed street furniture: benches along the sidewalk.
	_dress_asset("res://assets/models/kenney/street/bench.glb", Vector3(-2.0, 0, 2.95), SCALE_TABLE["bench"], "wood", 0.0)
	_dress_asset("res://assets/models/kenney/street/bench.glb", Vector3(4.0, 0, 2.95), SCALE_TABLE["bench"], "wood", PI)
	# Low fence along the south sidewalk edge.
	_dress_asset("res://assets/models/kenney/street/fence-low.glb", Vector3(-6.0, 0, 3.2), SCALE_TABLE["fence"], "wood", 0.0)
	_dress_asset("res://assets/models/kenney/street/fence-low.glb", Vector3(2.0, 0, 3.2), SCALE_TABLE["fence"], "wood", 0.0)
	# Planters with foliage for street corner warmth.
	_dress_asset("res://assets/models/kenney/street/planter.glb", Vector3(-8.0, 0, 2.95), SCALE_TABLE["planter"], "earth", 0.0)
	_dress_asset("res://assets/models/kenney/street/planter.glb", Vector3(10.0, 0, 2.95), SCALE_TABLE["planter"], "earth", 0.0)
	# Bushes for soft street edge detail.
	_dress_asset("res://assets/models/quaternius/nature/Bush_Small.obj", Vector3(-10.0, 0, -4.0), SCALE_TABLE["bush"], "foliage", 0.0)
	_dress_asset("res://assets/models/quaternius/nature/Bush_Small.obj", Vector3(12.5, 0, -4.0), SCALE_TABLE["bush"], "foliage", 0.0)
	_build_tree(Vector3(-9, 0, -5.8))
	_build_tree(Vector3(14.5, 0, -5.8))
	_build_tree(Vector3(-6.5, 0, 4.6))
	_build_lamp(Vector3(-3.5, 0, -4.6))
	_build_lamp(Vector3(9.5, 0, -4.6))
	# Two soft clouds, far above the play space.
	for cloud_pos in [Vector3(-9, 14, -16), Vector3(10, 15, -20)]:
		var cloud := Node3D.new()
		cloud.position = cloud_pos
		add_child(cloud)
		WorldBuilder.add_sphere_mesh(cloud, Vector3.ZERO, 1.4, Color(1, 1, 1, 0.95), Vector3(1.8, 0.45, 0.8))
		WorldBuilder.add_sphere_mesh(cloud, Vector3(1.5, 0.15, 0.2), 1.0, Color(1, 1, 1, 0.95), Vector3(1.5, 0.4, 0.7))


func _build_tree(pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	add_child(tree)
	# Collision stays as the graybox capsule (defines walkable space).
	var trunk := StaticBody3D.new()
	trunk.collision_layer = 1
	trunk.collision_mask = 0
	tree.add_child(trunk)
	WorldBuilder.add_collision(trunk, WorldBuilder.capsule_shape(0.28, 2.4), Vector3(0, 1.2, 0))
	# Real dressed tree asset replaces the graybox cylinder/sphere visuals.
	_dress_asset("res://assets/models/quaternius/nature/BirchTree_1.obj", Vector3.ZERO, SCALE_TABLE["tree"], "foliage", 0.0)


func _build_lamp(pos: Vector3) -> void:
	var lamp := Node3D.new()
	lamp.position = pos
	add_child(lamp)
	# Collision capsule stays (player cannot walk through the post).
	var post := StaticBody3D.new()
	post.collision_layer = 1
	post.collision_mask = 0
	lamp.add_child(post)
	WorldBuilder.add_collision(post, WorldBuilder.capsule_shape(0.12, 3.0), Vector3(0, 1.5, 0))
	# Real dressed streetlight asset replaces the graybox cylinder/sphere.
	_dress_asset("res://assets/models/quaternius/street/Streetlight_Single.obj", Vector3.ZERO, SCALE_TABLE["lamp"], "metal", 0.0)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 3.1, 0)
	glow.light_color = WorldBuilder.HONEY
	glow.light_energy = 0.55
	glow.omni_range = 5.0
	glow.shadow_enabled = false
	lamp.add_child(glow)


# -------------------------------------------------------------- workshop

func _build_workshop() -> void:
	# Floor top at y=0.12. Back wall z=11, front (door) wall z=3.
	_box("WorkshopFloor", Vector3(11, 0.24, 8), Vector3(0, 0, 7), WorldBuilder.WOOD)
	_box("WorkBackWall", Vector3(11, 3.4, 0.3), Vector3(0, 1.7, 11), WorldBuilder.CREAM)
	_box("WorkLeftWall", Vector3(0.3, 3.4, 8), Vector3(-5.5, 1.7, 7), WorldBuilder.CREAM)
	_box("WorkRightWall", Vector3(0.3, 3.4, 8), Vector3(5.5, 1.7, 7), Color(0.96, 0.89, 0.79, 1.0))
	# Front wall: two segments, a lintel over the door, glass windows.
	_box("WorkFrontLeft", Vector3(4.6, 3.4, 0.3), Vector3(-3.2, 1.7, 3), WorldBuilder.CREAM)
	_box("WorkFrontRight", Vector3(4.6, 3.4, 0.3), Vector3(3.2, 1.7, 3), WorldBuilder.CREAM)
	_box("DoorLintel", Vector3(1.8, 0.9, 0.3), Vector3(0, 2.95, 3), WorldBuilder.CREAM)
	for side_x in [-3.4, 3.4]:
		_box("WindowSill", Vector3(1.7, 0.9, 0.3), Vector3(side_x, 0.55, 3), WorldBuilder.CREAM)
		_box("WindowHeader", Vector3(1.7, 0.7, 0.3), Vector3(side_x, 3.05, 3), WorldBuilder.CREAM)
		var glass := _box("WindowGlass", Vector3(1.7, 1.25, 0.06), Vector3(side_x, 1.62, 3), WorldBuilder.SKY)
		for child in glass.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).material_override = WorldBuilder.material(WorldBuilder.SKY, 0.35)
				(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		WorldBuilder.add_box_mesh(glass, Vector3(1.8, 0.08, 0.1), Vector3(0, 0, 0.1), WorldBuilder.WOOD_DARK)
	# Threshold ramp at the door (step-over, H10).
	var threshold := _box("Threshold", Vector3(1.8, 0.07, 0.8), Vector3(0, 0.1, 2.9), WorldBuilder.WOOD)
	threshold.rotation.x = deg_to_rad(-8.0)
	# Beams and a partial roof: dollhouse-open toward the front for sun.
	for beam_x in [-4.4, -1.5, 1.5, 4.4]:
		WorldBuilder.add_box_mesh(self, Vector3(0.22, 0.26, 8), Vector3(beam_x, 3.45, 7), WorldBuilder.WOOD_DARK)
	WorldBuilder.add_box_mesh(self, Vector3(11.4, 0.14, 4.6), Vector3(0, 3.62, 8.9), WorldBuilder.TERRA)
	WorldBuilder.add_label(self, Strings.t("sign_workshop"), Vector3(0, 3.05, 2.78), 0.0045, 72, WorldBuilder.TERRA, PI)
	# Warm workshop lamp glow ball (visual; the OmniLight is in _build_environment).
	WorldBuilder.add_sphere_mesh(self, Vector3(0, 3.05, 7), 0.16, PALETTE.butter_yellow)
	var dust := WorldBuilder.make_particles(self, Vector3(1.5, 2.2, 7.5), 22, 5.0, Color(1.0, 0.93, 0.75, 0.8), false)
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0.03
	dust.initial_velocity_max = 0.1
	dust.scale_amount_min = 0.02
	dust.scale_amount_max = 0.05
	_build_job_board()
	_build_workbench()
	_build_catalog_table()
	_build_bunk()
	_build_mug_table()
	_build_workshop_decor()
	# Curiosity props within the first minute (Q4).
	_make_workshop_prop({"id": "workshop_duck", "name_key": "obj_workshop_duck", "mesh_kind": "duck", "material": "plush", "size_class": "small", "mass": 0.4, "tags": ["plush", "soft_tap"]}, Vector3(4.2, 1.22, 7.4), 0.6)
	_make_workshop_prop({"id": "wood_block", "name_key": "obj_wood_block", "mesh_kind": "wood_block", "material": "wood", "size_class": "small", "mass": 0.8, "tags": ["wood"]}, Vector3(1.3, 0.24, 6.2), 0.4)
	_make_workshop_prop({"id": "watering_can", "name_key": "obj_can", "mesh_kind": "watering_can", "material": "metal", "size_class": "small", "mass": 1.4, "tags": ["metal"]}, Vector3(-1.5, 0.3, 5.2), -0.5)
	# The workshop's own odd system, lovingly labelled (J6).
	WorldBuilder.add_label(self, Strings.t("notebook_egg"), Vector3(-5.3, 2.5, 8.5), 0.003, 44, WorldBuilder.INK, PI / 2.0)


func _build_job_board() -> void:
	var board := _interactable(_box("JobBoard", Vector3(3.8, 1.6, 0.12), Vector3(0, 1.8, 10.8), Color(0.72, 0.55, 0.38, 1.0)), "board")
	for i in range(3):
		var card_x := -1.2 + float(i) * 1.2
		var card := WorldBuilder.add_box_mesh(board, Vector3(0.92, 1.15, 0.03), Vector3(card_x, -0.05, -0.09), WorldBuilder.CREAM, Vector3(0, 0, deg_to_rad(-4.0 + float(i) * 4.0)))
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pin := WorldBuilder.add_sphere_mesh(board, Vector3(card_x, 0.42, -0.13), 0.045, WorldBuilder.TERRA)
		pin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var job_titles := [Strings.t("job1_title"), Strings.t("job2_title"), Strings.t("job3_title")]
	for i in range(3):
		var card_x2 := -1.2 + float(i) * 1.2
		WorldBuilder.add_label(board, job_titles[i], Vector3(card_x2, 0.18, -0.14), 0.0028, 44, WorldBuilder.INK, PI)
	WorldBuilder.add_label(board, Strings.t("board_label"), Vector3(0, 0.62, -0.14), 0.0038, 56, WorldBuilder.WOOD_DARK, PI)
	rep_sign = WorldBuilder.add_label(self, "", Vector3(3.4, 2.75, 10.82), 0.0032, 52, WorldBuilder.TERRA, PI)


func _build_workbench() -> void:
	# Collision body stays; real Kenney workbench asset dresses the visual.
	var top := _box("WorkbenchTop", Vector3(1.7, 0.14, 3.6), Vector3(4.55, 1.0, 8.2), WorldBuilder.WOOD_DARK)
	_dress_asset("res://assets/models/kenney/workshop/stoolbar.glb", Vector3(4.55, 1.0, 8.2), SCALE_TABLE["furniture"], "wood", 0.0)


func _build_catalog_table() -> void:
	# Collision body stays; real Kenney table dresses the visual.
	var table := _box("CatalogTable", Vector3(1.5, 0.12, 1.3), Vector3(-4.4, 0.85, 4.6), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/workshop/table.glb", Vector3(-4.4, 0.85, 4.6), SCALE_TABLE["furniture"], "wood", 0.0)
	var book := _interactable(_box("CatalogBook", Vector3(0.62, 0.09, 0.46), Vector3(-4.4, 0.96, 4.6), WorldBuilder.TERRA), "catalog")
	book.rotation.z = deg_to_rad(6.0)
	WorldBuilder.add_box_mesh(book, Vector3(0.54, 0.03, 0.38), Vector3(0, 0.05, 0), WorldBuilder.CREAM)
	WorldBuilder.add_label(book, Strings.t("sign_catalog"), Vector3(0, 0.1, 0), 0.0025, 40, WorldBuilder.INK, 0.0, true)
	# Parcel waiting spot by the door, empty until a parcel arrives.
	parcel_body = _interactable(_box("Parcel", Vector3(0.58, 0.42, 0.46), Vector3(1.55, 0.32, 2.1), Color(0.82, 0.68, 0.5, 1.0)), "parcel")
	WorldBuilder.add_box_mesh(parcel_body, Vector3(0.6, 0.07, 0.12), Vector3(0, 0.05, 0), WorldBuilder.ROSE)
	parcel_body.visible = false
	parcel_body.collision_layer = 0


func _build_bunk() -> void:
	# Collision body stays; real Kenney bookcase dresses the bunk area.
	var frame := _interactable(_box("BunkFrame", Vector3(1.5, 0.5, 2.7), Vector3(-4.6, 0.42, 9.6), WorldBuilder.WOOD), "bunk")
	_dress_asset("res://assets/models/kenney/workshop/bookcaseclosed.glb", Vector3(-4.6, 0.42, 9.6), SCALE_TABLE["furniture"], "wood", 0.0)


func _build_mug_table() -> void:
	# Collision body stays; real Kenney table dresses the visual.
	var table := _box("MugTable", Vector3(1.3, 0.1, 1.3), Vector3(-3.7, 0.8, 8.6), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/workshop/tableround.glb", Vector3(-3.7, 0.8, 8.6), SCALE_TABLE["furniture"], "wood", 0.0)
	mug_cleanable = _make_mug_cleanable(Vector3(-3.7, 0.85, 8.6))


func _build_workshop_decor() -> void:
	# Workshop decor props: real Kenney assets replace graybox meshes.
	# These are cosmetic unlocks (arrived_cosmetics), so they start invisible
	# and become visible when purchased via the catalog.
	var poster := Node3D.new()
	poster.name = "DecorPoster"
	poster.position = Vector3(5.3, 2.0, 7.0)
	add_child(poster)
	_dress_asset("res://assets/models/kenney/workshop/lampwall.glb", Vector3.ZERO, SCALE_TABLE["furniture"], "metal", 0.0)
	decor_nodes["poster"] = poster

	var plant := Node3D.new()
	plant.name = "DecorPlant"
	plant.position = Vector3(-4.4, 0.99, 4.05)
	add_child(plant)
	_dress_asset("res://assets/models/kenney/props/planter.glb", Vector3.ZERO, SCALE_TABLE["planter"], "earth", 0.0)
	decor_nodes["plant"] = plant

	var rug := Node3D.new()
	rug.name = "DecorRug"
	rug.position = Vector3(0, 0.135, 6.0)
	add_child(rug)
	_dress_asset("res://assets/models/kenney/workshop/ruground.glb", Vector3.ZERO, SCALE_TABLE["furniture"], "fabric", 0.0)
	decor_nodes["rug"] = rug

	var kettle := Node3D.new()
	kettle.name = "DecorKettle"
	kettle.position = Vector3(4.55, 1.07, 9.4)
	add_child(kettle)
	_dress_asset("res://assets/models/kenney/workshop/barrel.glb", Vector3.ZERO, SCALE_TABLE["furniture"], "wood", 0.0)
	for node in decor_nodes.values():
		(node as Node3D).visible = false


# ------------------------------------------------------- collector's place

func _build_collector_place() -> void:
	_build_house_and_facades()
	_build_garage()
	_build_broken_shelf()
	_build_rocking_chair()
	_build_stool()
	_place_garage_objects()


func _build_house_and_facades() -> void:
	# Herbert's house: collision body stays (defines the solid mass), real
	# Kenney building asset dresses the visual facade.
	var facade := _box("PinnHouse", Vector3(10, 3.9, 3.2), Vector3(1.5, 1.95, -10.2), WorldBuilder.CREAM)
	_dress_asset("res://assets/models/kenney/street/building-type-a.glb", Vector3.ZERO, SCALE_TABLE["house"], "plaster", 0.0)
	WorldBuilder.add_label(self, Strings.t("sign_herbert_house"), Vector3(1.5, 3.45, -8.55), 0.004, 60, WorldBuilder.TERRA, 0.0)
	# Decorated non-enterable facades for street depth (T1): real Kenney
	# buildings replace the graybox boxes, collision stays.
	var facade_assets := [
		{"pos": Vector3(-7.5, 1.8, -10.6), "asset": "res://assets/models/kenney/street/building-type-c.glb", "rot": 0.0},
		{"pos": Vector3(-14.5, 1.8, -10.6), "asset": "res://assets/models/kenney/street/building-type-e.glb", "rot": 0.0},
		{"pos": Vector3(17.0, 1.8, -10.6), "asset": "res://assets/models/kenney/street/building-type-h.glb", "rot": 0.0},
	]
	for facade_data in facade_assets:
		var body := _box("Facade", Vector3(5.4, 3.6, 2.6), facade_data["pos"], WorldBuilder.CREAM)
		_dress_asset(str(facade_data["asset"]), Vector3.ZERO, SCALE_TABLE["house"], "plaster", float(facade_data["rot"]))


func _build_garage() -> void:
	# Open-front garage at x 5.6..12.6, z -12.8..-7.8. Floor top y=0.12.
	_box("GarageFloor", Vector3(7.2, 0.24, 5.4), Vector3(9.1, 0, -10.3), Color(0.86, 0.81, 0.72, 1.0))
	_box("GarageBack", Vector3(7.2, 3.3, 0.3), Vector3(9.1, 1.65, -12.8), Color(0.96, 0.89, 0.79, 1.0))
	_box("GarageRight", Vector3(0.3, 3.3, 5.4), Vector3(12.6, 1.65, -10.3), WorldBuilder.CREAM)
	_box("GarageLeft", Vector3(0.3, 3.3, 5.4), Vector3(5.6, 1.65, -10.3), WorldBuilder.CREAM)
	_box("GarageBeam", Vector3(7.2, 0.6, 0.3), Vector3(9.1, 3.0, -7.8), WorldBuilder.WOOD_DARK)
	WorldBuilder.add_box_mesh(self, Vector3(7.8, 0.16, 6.0), Vector3(9.1, 3.75, -10.3), WorldBuilder.TERRA, Vector3(deg_to_rad(4), 0, 0))
	# Love shelf + Herbert's chair, memory shelf, heavy corner, yellow crate.
	_build_shelf_unit(Vector3(6.9, 0.12, -12.35), 2.4)
	_build_shelf_unit(Vector3(10.9, 0.12, -12.35), 2.4)
	_box("LoveSpotMat", Vector3(2.6, 0.04, 1.5), Vector3(6.9, 0.14, -11.9), WorldBuilder.ROSE)
	_box("MemorySpotMat", Vector3(2.6, 0.04, 1.5), Vector3(10.9, 0.14, -11.9), WorldBuilder.SKY)
	_box("HeavyCornerMat", Vector3(2.7, 0.04, 2.2), Vector3(11.1, 0.14, -8.8), Color(0.62, 0.68, 0.60, 1.0))
	_build_yellow_crate(Vector3(6.5, 0.12, -8.7))
	_build_display_shelf()
	WorldBuilder.add_label(self, Strings.t("zone_love"), Vector3(6.9, 2.95, -12.6), 0.0035, 54, WorldBuilder.TERRA)
	WorldBuilder.add_label(self, Strings.t("zone_memory"), Vector3(10.9, 2.95, -12.6), 0.0035, 54, WorldBuilder.TERRA)
	WorldBuilder.add_label(self, Strings.t("zone_heavy"), Vector3(11.1, 2.6, -8.8), 0.003, 44, WorldBuilder.WOOD_DARK)
	WorldBuilder.add_label(self, Strings.t("zone_display"), Vector3(5.85, 2.7, -10.0), 0.0032, 48, WorldBuilder.TERRA, PI / 2.0)
	zones = [
		{"id": "love", "center": Vector3(6.9, 1.1, -11.9), "size": Vector3(2.8, 2.4, 1.8)},
		{"id": "memory", "center": Vector3(10.9, 1.1, -11.9), "size": Vector3(2.8, 2.4, 1.8)},
		{"id": "heavy", "center": Vector3(11.1, 0.6, -8.8), "size": Vector3(2.9, 1.6, 2.4)},
		{"id": "odd", "center": Vector3(6.5, 0.7, -8.7), "size": Vector3(1.9, 1.8, 1.9)},
		{"id": "display", "center": Vector3(6.1, 1.4, -10.0), "size": Vector3(1.5, 2.4, 3.3)},
	]
	# Herbert's beloved chair in front of the love shelf: collision stays,
	# real Kenney chair dresses the visual.
	var chair_seat := _box("HerbertChairSeat", Vector3(0.75, 0.12, 0.7), Vector3(6.9, 0.68, -11.35), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/house/chair.glb", Vector3(6.9, 0.68, -11.35), SCALE_TABLE["furniture"], "wood", 0.0)


func _build_shelf_unit(base_pos: Vector3, width: float) -> void:
	var unit := Node3D.new()
	unit.position = base_pos
	add_child(unit)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	unit.add_child(body)
	# Collision is planks plus back only (never a solid block), so the
	# placement ghost can land objects on the shelves themselves.
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(width, 2.2, 0.07)), Vector3(0, 1.1, -0.08))
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(0.09, 2.2, 0.5)), Vector3(-width / 2.0, 1.1, 0.15))
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(0.09, 2.2, 0.5)), Vector3(width / 2.0, 1.1, 0.15))
	for shelf_y in [0.55, 1.25, 1.95]:
		WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(width, 0.08, 0.5)), Vector3(0, shelf_y, 0.15))
	# Real Kenney bookcase dresses the shelf unit visual.
	_dress_asset("res://assets/models/kenney/garage/bookcaseopen.glb", Vector3.ZERO, SCALE_TABLE["furniture"], "wood", 0.0)


func _build_yellow_crate(pos: Vector3) -> void:
	var crate := Node3D.new()
	crate.position = pos
	add_child(crate)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	crate.add_child(body)
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(1.2, 0.8, 1.1)), Vector3(0, 0.4, 0))
	# Real Kenney crate dresses the yellow crate visual.
	_dress_asset("res://assets/models/kenney/garage/cardboardboxclosed.glb", Vector3.ZERO, SCALE_TABLE["furniture"], "paper", 0.0)
	WorldBuilder.add_label(crate, Strings.t("zone_odd"), Vector3(0, 1.15, 0.62), 0.003, 44, WorldBuilder.WOOD_DARK)


func _build_display_shelf() -> void:
	var shelf := Node3D.new()
	shelf.position = Vector3(6.0, 0.12, -10.0)
	add_child(shelf)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	shelf.add_child(body)
	# Planks, back and ends only: display objects must land on planks.
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(0.07, 2.3, 2.9)), Vector3(-0.25, 1.15, 0))
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(0.5, 2.3, 0.09)), Vector3(0.05, 1.15, -1.42))
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(0.5, 2.3, 0.09)), Vector3(0.05, 1.15, 1.42))
	for plank_y in [0.72, 1.38, 2.04]:
		WorldBuilder.add_collision(body, WorldBuilder.box_shape(Vector3(0.5, 0.08, 2.9)), Vector3(0.05, plank_y, 0))
	# Real Kenney shelf dresses the display shelf visual.
	_dress_asset("res://assets/models/kenney/garage/sidetable.glb", Vector3.ZERO, SCALE_TABLE["furniture"], "wood", 0.0)
	display_slots.clear()
	for i in range(10):
		display_slots.append(Vector3(6.08, 1.42, -11.25 + float(i) * 0.27))


func _build_broken_shelf() -> void:
	var root := StaticBody3D.new()
	root.name = "BrokenShelf"
	root.position = Vector3(8.9, 0.12, -10.2)
	root.rotation.y = -0.1
	add_child(root)
	root.collision_layer = 4
	root.collision_mask = 0
	root.add_to_group("interactables")
	root.set_meta("interact_kind", "repair")
	WorldBuilder.add_collision(root, WorldBuilder.box_shape(Vector3(1.35, 1.95, 0.55)), Vector3(0, 0.98, 0))
	WorldBuilder.add_box_mesh(root, Vector3(0.09, 1.95, 0.45), Vector3(-0.6, 0.98, 0), WorldBuilder.WOOD_DARK)
	WorldBuilder.add_box_mesh(root, Vector3(0.09, 1.95, 0.45), Vector3(0.6, 0.98, 0), WorldBuilder.WOOD_DARK)
	for shelf_y in [0.35, 0.95, 1.55]:
		WorldBuilder.add_box_mesh(root, Vector3(1.28, 0.08, 0.45), Vector3(0, shelf_y, 0), WorldBuilder.WOOD)
	# Damage meshes (repair feedback): cracked plank, sad bracket, screws.
	var crack := WorldBuilder.add_box_mesh(root, Vector3(0.85, 0.05, 0.1), Vector3(-0.1, 1.02, 0.26), Color(0.35, 0.24, 0.16, 1.0), Vector3(0, 0, deg_to_rad(-14)))
	var bracket := WorldBuilder.add_box_mesh(root, Vector3(0.1, 0.3, 0.06), Vector3(0.45, 1.35, 0.24), Color(0.55, 0.56, 0.58, 1.0), Vector3(0, 0, deg_to_rad(24)))
	var screws := WorldBuilder.add_box_mesh(root, Vector3(0.3, 0.06, 0.06), Vector3(-0.35, 1.62, 0.25), Color(0.62, 0.63, 0.66, 1.0))
	# Herbert's hopeful duct tape, visible from the start.
	var tape := WorldBuilder.add_box_mesh(root, Vector3(0.75, 0.14, 0.05), Vector3(-0.12, 1.0, 0.3), Color(0.78, 0.78, 0.8, 1.0), Vector3(0, 0, deg_to_rad(-16)))
	tape.name = "DuctTapePatch"
	var fx := WorldBuilder.make_particles(root, Vector3(0, 1.2, 0.45), 20, 0.8, WorldBuilder.HONEY, true)
	root.set_script(RepairScript)
	root.call("setup", {
		"id": "shelf",
		"name_key": "shelf_name",
		"tags": ["furniture", "wood", "screw"],
		"allows_temp_progress": true,
		"crooked_degrees": 3.0,
		"stages": [
			{"name_key": "shelf_stage_1", "tools": ["screwdriver"], "seconds": 2.4},
			{"name_key": "shelf_stage_2", "tools": ["wrench"], "seconds": 2.4},
			{"name_key": "shelf_stage_3", "tools": ["wrench"], "seconds": 2.6},
		],
	}, [crack, bracket, screws], tape, null, fx)
	repair_by_id["shelf"] = root
	shelf_target = root
	root.connect("repaired", _on_repair_repaired)
	root.connect("stage_changed", _on_repair_stage_changed)


func _build_rocking_chair() -> void:
	var body := _interactable(_box("RockingChair", Vector3(0.8, 1.25, 0.85), Vector3(7.7, 0.55, -11.6), WorldBuilder.WOOD), "chair")
	chair_body = body
	body.rotation.y = 0.45
	body.rotation.z = deg_to_rad(9.0)  # lateral travel, permanently
	# Real Kenney lounge chair dresses the rocking chair visual.
	_dress_asset("res://assets/models/kenney/house/loungechair.glb", Vector3.ZERO, SCALE_TABLE["furniture"], "wood", 0.45)


func _build_stool() -> void:
	var root := StaticBody3D.new()
	root.name = "WorkshopStool"
	root.position = Vector3(2.2, 0.12, 7.6)
	add_child(root)
	root.collision_layer = 4
	root.collision_mask = 0
	root.add_to_group("interactables")
	root.set_meta("interact_kind", "repair")
	WorldBuilder.add_collision(root, WorldBuilder.box_shape(Vector3(0.62, 0.72, 0.62)), Vector3(0, 0.36, 0))
	WorldBuilder.add_cylinder_mesh(root, Vector3(0, 0.66, 0), 0.3, 0.09, WorldBuilder.WOOD_DARK)
	var broken_leg := WorldBuilder.add_cylinder_mesh(root, Vector3(0.34, 0.3, 0.1), 0.045, 0.62, WorldBuilder.WOOD, Vector3(0, 0, deg_to_rad(38)))
	for leg_pos in [Vector3(-0.2, 0.3, -0.2), Vector3(-0.2, 0.3, 0.2), Vector3(0.2, 0.3, -0.2)]:
		WorldBuilder.add_cylinder_mesh(root, leg_pos, 0.045, 0.62, WorldBuilder.WOOD)
	# The "new problem" side effect: a bonus leg, sticking out sideways.
	var extra_leg := WorldBuilder.add_cylinder_mesh(root, Vector3(0.42, 0.45, -0.18), 0.04, 0.55, WorldBuilder.WOOD, Vector3(deg_to_rad(70), 0, deg_to_rad(35)))
	extra_leg.visible = false
	var fx := WorldBuilder.make_particles(root, Vector3(0, 0.6, 0.25), 16, 0.8, WorldBuilder.HONEY, true)
	root.set_script(RepairScript)
	root.call("setup", {
		"id": "stool",
		"name_key": "stool_name",
		"tags": ["furniture", "wood", "screw"],
		"allows_temp_progress": false,
		"crooked_degrees": 4.0,
		"stages": [{"name_key": "stool_stage_1", "tools": ["wrench"], "seconds": 2.2}],
	}, [broken_leg], null, extra_leg, fx)
	repair_by_id["stool"] = root
	stool_target = root
	root.connect("repaired", _on_repair_repaired)


func _make_mug_cleanable(pos: Vector3) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.name = "DirtyMug"
	root.position = pos
	add_child(root)
	root.collision_layer = 4
	root.collision_mask = 0
	root.add_to_group("interactables")
	root.set_meta("interact_kind", "clean")
	WorldBuilder.add_collision(root, WorldBuilder.box_shape(Vector3(0.24, 0.26, 0.24)), Vector3(0, 0.13, 0))
	WorldBuilder.add_cylinder_mesh(root, Vector3(0, 0.13, 0), 0.11, 0.26, WorldBuilder.CREAM)
	WorldBuilder.add_cylinder_mesh(root, Vector3(0.17, 0.13, 0), 0.018, 0.16, WorldBuilder.CREAM, Vector3(0, 0, deg_to_rad(90)))
	var dirt_color := Color(0.52, 0.42, 0.3, 1.0)
	var dirt_a := WorldBuilder.add_box_mesh(root, Vector3(0.2, 0.09, 0.03), Vector3(0, 0.1, 0.105), dirt_color)
	var dirt_b := WorldBuilder.add_box_mesh(root, Vector3(0.03, 0.16, 0.18), Vector3(0.105, 0.14, 0), dirt_color)
	var dirt_c := WorldBuilder.add_box_mesh(root, Vector3(0.16, 0.05, 0.03), Vector3(-0.02, 0.2, 0.105), dirt_color)
	var fx := WorldBuilder.make_particles(root, Vector3(0, 0.25, 0.15), 18, 0.9, WorldBuilder.SKY, true)
	root.set_script(CleanScript)
	root.call("setup", {"id": "mug", "name_key": "mug_name", "tags": ["dirt", "cleaning", "food"]}, [dirt_a, dirt_b, dirt_c], fx)
	clean_by_id["mug"] = root
	root.connect("cleaned", _on_cleaned)
	return root


# -------------------------------------------------------------- holdables

func _visual_params(mesh_kind: String, data: Dictionary) -> Dictionary:
	match mesh_kind:
		"duck":
			return {"size": Vector3(0.38, 0.34, 0.46), "color": WorldBuilder.BUTTER}
		"teapot":
			return {"size": Vector3(0.34, 0.28, 0.34), "color": WorldBuilder.ROSE}
		"candlestick":
			return {"size": Vector3(0.16, 0.36, 0.16), "color": Color(0.85, 0.68, 0.35, 1.0)}
		"fence_photo":
			return {"size": Vector3(0.34, 0.27, 0.06), "color": WorldBuilder.WOOD_DARK}
		"racket":
			return {"size": Vector3(0.34, 0.52, 0.07), "color": WorldBuilder.WOOD}
		"screw_jar":
			return {"size": Vector3(0.22, 0.27, 0.22), "color": WorldBuilder.SKY}
		"toolbox":
			return {"size": Vector3(0.47, 0.27, 0.25), "color": WorldBuilder.TERRA}
		"crate":
			return {"size": Vector3(0.5, 0.42, 0.5), "color": WorldBuilder.WOOD}
		"lawnmower":
			return {"size": Vector3(0.7, 0.56, 0.5), "color": WorldBuilder.SAGE}
		"hum_lamp":
			return {"size": Vector3(0.34, 0.6, 0.34), "color": WorldBuilder.BUTTER}
		"button_box":
			return {"size": Vector3(0.3, 0.17, 0.22), "color": WorldBuilder.WOOD}
		"cushion":
			return {"size": Vector3(0.38, 0.15, 0.34), "color": WorldBuilder.ROSE}
		"wood_block":
			return {"size": Vector3(0.36, 0.19, 0.24), "color": WorldBuilder.WOOD}
		"watering_can":
			return {"size": Vector3(0.32, 0.32, 0.32), "color": WorldBuilder.SAGE}
		"spoon":
			var rank := int(data.get("size_rank", 1))
			return {"size": Vector3(0.17, 0.12, 0.34), "rank": rank, "color": Color(0.8, 0.81, 0.84, 1.0)}
		"bottle_cap":
			var cap_color := WorldBuilder.TERRA if str(data.get("id", "")).contains("red") else WorldBuilder.SKY
			return {"size": Vector3(0.15, 0.11, 0.15), "color": cap_color}
		"glove":
			return {"size": Vector3(0.19, 0.09, 0.23), "color": Color(0.45, 0.65, 0.62, 1.0)}
		"big_button":
			return {"size": Vector3(0.17, 0.11, 0.17), "color": WorldBuilder.WOOD_DARK}
		"thimble":
			return {"size": Vector3(0.13, 0.13, 0.13), "color": Color(0.8, 0.81, 0.84, 1.0)}
		"marble":
			return {"size": Vector3(0.13, 0.13, 0.13), "color": WorldBuilder.SKY}
		"tiny_key":
			return {"size": Vector3(0.19, 0.07, 0.13), "color": Color(0.85, 0.68, 0.35, 1.0)}
	return {"size": Vector3(0.3, 0.3, 0.3), "color": WorldBuilder.WOOD}


func _make_holdable(data: Dictionary, pos: Vector3, rot_y: float) -> RigidBody3D:
	var mesh_kind := str(data.get("mesh_kind", "box"))
	var params := _visual_params(mesh_kind, data)
	var size: Vector3 = params["size"]
	var color: Color = params["color"]
	var merged := data.duplicate(true)
	merged["half_height"] = size.y * 0.5
	if not merged.has("size_class"):
		merged["size_class"] = "small"
	if not merged.has("mass"):
		merged["mass"] = 0.5
	if not merged.has("tags"):
		merged["tags"] = [str(merged.get("material", "wood"))]
	var body := RigidBody3D.new()
	body.name = "Holdable_" + str(merged.get("id", "item"))
	body.set_script(HoldableScript)
	body.collision_layer = 2
	body.collision_mask = 3
	body.position = pos
	body.rotation.y = rot_y
	add_child(body)
	body.call("setup", merged)
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(size))
	_build_holdable_visual(body, mesh_kind, size, color, params, data)
	body.add_to_group("holdables")
	body.set_meta("interact_kind", "holdable")
	holdables_by_id[str(merged.get("id", ""))] = body
	return body


func _make_workshop_prop(data: Dictionary, pos: Vector3, rot_y: float) -> RigidBody3D:
	if str(data.get("mesh_kind", "")) == "duck":
		var params := _visual_params("duck", data)
		params["size"] = Vector3(0.3, 0.28, 0.37)
		var merged := data.duplicate(true)
		merged["mesh_kind"] = "duck_small"
		# Reuse the duck builder through a temporary param pass below.
		var body := _make_holdable_with_params(merged, pos, rot_y, params)
		return body
	return _make_holdable(data, pos, rot_y)


func _make_holdable_with_params(data: Dictionary, pos: Vector3, rot_y: float, params: Dictionary) -> RigidBody3D:
	var size: Vector3 = params["size"]
	var merged := data.duplicate(true)
	merged["half_height"] = size.y * 0.5
	var body := RigidBody3D.new()
	body.name = "Holdable_" + str(merged.get("id", "item"))
	body.set_script(HoldableScript)
	body.collision_layer = 2
	body.collision_mask = 3
	body.position = pos
	body.rotation.y = rot_y
	add_child(body)
	body.call("setup", merged)
	WorldBuilder.add_collision(body, WorldBuilder.box_shape(size))
	_build_holdable_visual(body, "duck", size, params["color"], params, data)
	body.add_to_group("holdables")
	body.set_meta("interact_kind", "holdable")
	holdables_by_id[str(merged.get("id", ""))] = body
	return body


func _add_torus(parent: Node, pos: Vector3, inner: float, outer: float, color: Color, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 10
	mesh.material = WorldBuilder.material(color)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _build_holdable_visual(body: Node3D, mesh_kind: String, size: Vector3, color: Color, params: Dictionary, data: Dictionary) -> void:
	match mesh_kind:
		"duck", "duck_small":
			WorldBuilder.add_sphere_mesh(body, Vector3.ZERO, 0.17, color, Vector3(1.0, 0.85, 1.2))
			WorldBuilder.add_sphere_mesh(body, Vector3(0, 0.13, 0.17), 0.105, color)
			WorldBuilder.add_box_mesh(body, Vector3(0.11, 0.045, 0.09), Vector3(0, 0.11, 0.28), WorldBuilder.TERRA)
			WorldBuilder.add_sphere_mesh(body, Vector3(-0.06, 0.16, 0.24), 0.018, WorldBuilder.INK)
			WorldBuilder.add_sphere_mesh(body, Vector3(0.06, 0.16, 0.24), 0.018, WorldBuilder.INK)
		"teapot":
			WorldBuilder.add_sphere_mesh(body, Vector3.ZERO, 0.16, color, Vector3(1.05, 0.85, 1.05))
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, 0.13, 0), 0.07, 0.05, WorldBuilder.WOOD_DARK)
			WorldBuilder.add_cylinder_mesh(body, Vector3(0.19, 0.05, 0), 0.03, 0.17, color, Vector3(0, 0, deg_to_rad(-55)))
			_add_torus(body, Vector3(-0.18, 0.02, 0), 0.055, 0.085, WorldBuilder.WOOD_DARK, Vector3(0, 0, deg_to_rad(90)))
		"candlestick":
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, -0.13, 0), 0.07, 0.05, color)
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, -0.04, 0), 0.028, 0.14, color)
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, 0.09, 0), 0.032, 0.13, WorldBuilder.CREAM)
			WorldBuilder.add_sphere_mesh(body, Vector3(0, 0.19, 0), 0.028, WorldBuilder.BUTTER, Vector3(0.7, 1.5, 0.7))
		"fence_photo":
			WorldBuilder.add_box_mesh(body, size, Vector3.ZERO, color)
			WorldBuilder.add_box_mesh(body, Vector3(0.26, 0.19, 0.065), Vector3(0, 0, 0.004), WorldBuilder.CREAM)
			for picket_i in range(4):
				WorldBuilder.add_box_mesh(body, Vector3(0.025, 0.13, 0.07), Vector3(-0.08 + float(picket_i) * 0.055, -0.01, 0.006), WorldBuilder.SAGE)
		"racket":
			_add_torus(body, Vector3(0, 0.12, 0), 0.115, 0.165, color, Vector3(deg_to_rad(90), 0, 0), Vector3(1.0, 1.0, 1.3))
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, -0.17, 0), 0.022, 0.24, WorldBuilder.WOOD_DARK)
		"screw_jar":
			var glass := WorldBuilder.add_cylinder_mesh(body, Vector3.ZERO, 0.1, 0.24, color)
			glass.material_override = WorldBuilder.material(Color(0.8, 0.92, 1.0, 0.45))
			for screw_i in range(3):
				WorldBuilder.add_box_mesh(body, Vector3(0.09, 0.025, 0.025), Vector3(-0.03 + float(screw_i) * 0.035, -0.05 + float(screw_i) * 0.045, 0.02), Color(0.62, 0.63, 0.66, 1.0), Vector3(0, deg_to_rad(float(screw_i) * 40.0), 0))
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, 0.14, 0), 0.105, 0.04, WorldBuilder.TERRA)
		"toolbox":
			WorldBuilder.add_box_mesh(body, size, Vector3.ZERO, color)
			WorldBuilder.add_box_mesh(body, Vector3(0.3, 0.05, 0.06), Vector3(0, 0.17, 0), WorldBuilder.INK)
			WorldBuilder.add_box_mesh(body, Vector3(0.12, 0.08, 0.02), Vector3(0, 0.03, 0.13), WorldBuilder.BUTTER)
		"crate":
			WorldBuilder.add_box_mesh(body, size, Vector3.ZERO, color)
			WorldBuilder.add_box_mesh(body, Vector3(size.x + 0.02, 0.07, size.z + 0.02), Vector3(0, size.y * 0.5 - 0.04, 0), WorldBuilder.WOOD_DARK)
			WorldBuilder.add_box_mesh(body, Vector3(size.x + 0.02, 0.07, size.z + 0.02), Vector3(0, -size.y * 0.5 + 0.04, 0), WorldBuilder.WOOD_DARK)
		"lawnmower":
			WorldBuilder.add_box_mesh(body, Vector3(0.62, 0.26, 0.42), Vector3(0, 0.02, 0), color)
			WorldBuilder.add_box_mesh(body, Vector3(0.3, 0.18, 0.26), Vector3(-0.05, 0.22, 0), WorldBuilder.WOOD_DARK)
			for wheel_pos in [Vector3(-0.24, -0.2, 0.18), Vector3(0.24, -0.2, 0.18), Vector3(-0.24, -0.2, -0.18), Vector3(0.24, -0.2, -0.18)]:
				WorldBuilder.add_cylinder_mesh(body, wheel_pos, 0.09, 0.05, WorldBuilder.INK, Vector3(deg_to_rad(90), 0, 0))
			for handle_x in [-0.18, 0.18]:
				WorldBuilder.add_cylinder_mesh(body, Vector3(handle_x, 0.32, -0.38), 0.022, 0.62, Color(0.62, 0.63, 0.66, 1.0), Vector3(deg_to_rad(48), 0, 0))
		"hum_lamp":
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, -0.24, 0), 0.13, 0.05, WorldBuilder.WOOD_DARK)
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, -0.02, 0), 0.025, 0.42, WorldBuilder.WOOD_DARK)
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, 0.24, 0), 0.13, 0.18, color, Vector3.ZERO, 0.07)
			WorldBuilder.add_sphere_mesh(body, Vector3(0, 0.16, 0), 0.045, WorldBuilder.HONEY)
		"button_box":
			WorldBuilder.add_box_mesh(body, size, Vector3.ZERO, color)
			for button_i in range(4):
				WorldBuilder.add_cylinder_mesh(body, Vector3(-0.08 + float(button_i) * 0.055, 0.095, -0.04 + float(button_i % 2) * 0.08), 0.024, 0.018, [WorldBuilder.TERRA, WorldBuilder.SKY, WorldBuilder.BUTTER, WorldBuilder.SAGE][button_i])
		"cushion":
			WorldBuilder.add_box_mesh(body, size, Vector3.ZERO, color)
			WorldBuilder.add_sphere_mesh(body, Vector3(0, 0.06, 0), 0.035, WorldBuilder.WOOD_DARK)
		"wood_block":
			WorldBuilder.add_box_mesh(body, size, Vector3.ZERO, color, Vector3(0, 0, deg_to_rad(3)))
		"watering_can":
			WorldBuilder.add_cylinder_mesh(body, Vector3.ZERO, 0.13, 0.24, color)
			WorldBuilder.add_cylinder_mesh(body, Vector3(0.18, 0.05, 0), 0.028, 0.24, color, Vector3(0, 0, deg_to_rad(-55)))
			_add_torus(body, Vector3(-0.05, 0.14, 0), 0.07, 0.1, color, Vector3(0, 0, deg_to_rad(90)))
		"spoon":
			var rank := int(params.get("rank", 1))
			var length := 0.2 + float(rank) * 0.05
			WorldBuilder.add_sphere_mesh(body, Vector3(0, 0, length * 0.32), 0.045 + float(rank) * 0.008, color, Vector3(0.75, 0.3, 1.15))
			WorldBuilder.add_box_mesh(body, Vector3(0.028, 0.014, length), Vector3(0, 0, -length * 0.28), color)
		"bottle_cap":
			WorldBuilder.add_cylinder_mesh(body, Vector3.ZERO, 0.05, 0.025, color)
			WorldBuilder.add_cylinder_mesh(body, Vector3(0, 0.014, 0), 0.04, 0.01, WorldBuilder.CREAM)
		"glove":
			WorldBuilder.add_box_mesh(body, Vector3(0.12, 0.035, 0.14), Vector3(0, 0, -0.02), color)
			for finger_i in range(4):
				WorldBuilder.add_box_mesh(body, Vector3(0.022, 0.03, 0.08), Vector3(-0.045 + float(finger_i) * 0.03, 0, 0.09), color)
		"big_button":
			WorldBuilder.add_cylinder_mesh(body, Vector3.ZERO, 0.06, 0.03, color)
			for hole_pos in [Vector3(-0.02, 0.018, -0.02), Vector3(0.02, 0.018, -0.02), Vector3(-0.02, 0.018, 0.02), Vector3(0.02, 0.018, 0.02)]:
				WorldBuilder.add_cylinder_mesh(body, hole_pos, 0.008, 0.008, WorldBuilder.INK)
		"thimble":
			WorldBuilder.add_cylinder_mesh(body, Vector3.ZERO, 0.042, 0.06, color, Vector3.ZERO, 0.026)
		"marble":
			WorldBuilder.add_sphere_mesh(body, Vector3.ZERO, 0.045, color)
		"tiny_key":
			_add_torus(body, Vector3(-0.06, 0, 0), 0.018, 0.032, color, Vector3(deg_to_rad(90), 0, 0))
			WorldBuilder.add_box_mesh(body, Vector3(0.11, 0.018, 0.018), Vector3(0.03, 0, 0), color)
			WorldBuilder.add_box_mesh(body, Vector3(0.018, 0.018, 0.045), Vector3(0.075, 0, 0.025), color)
		_:
			WorldBuilder.add_box_mesh(body, size, Vector3.ZERO, color)


func _place_garage_objects() -> void:
	# Garage interior dressing: real Kenney garage furniture fills the space
	# with chaotic object piles (Job 1 location). Collision bodies for the
	# furniture are added via _box() so the player cannot walk through them;
	# the visual meshes are real dressed assets.
	_box("GarageTable1", Vector3(1.5, 0.12, 1.3), Vector3(8.0, 0.85, -9.5), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/garage/table.glb", Vector3(8.0, 0.85, -9.5), SCALE_TABLE["furniture"], "wood", 0.0)
	_box("GarageTable2", Vector3(1.3, 0.1, 1.3), Vector3(11.5, 0.8, -10.5), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/garage/sidetable.glb", Vector3(11.5, 0.8, -10.5), SCALE_TABLE["furniture"], "wood", 0.0)
	_box("GarageCabinet", Vector3(1.2, 2.0, 0.4), Vector3(5.8, 1.0, -12.5), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/garage/kitchencabinet.glb", Vector3(5.8, 1.0, -12.5), SCALE_TABLE["furniture"], "painted_wood", 0.0)
	_box("GarageCabinetCorner", Vector3(1.2, 2.0, 0.4), Vector3(12.2, 1.0, -12.5), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/garage/kitchencabinetcornerround.glb", Vector3(12.2, 1.0, -12.5), SCALE_TABLE["furniture"], "painted_wood", 0.0)
	_box("GarageBarrel1", Vector3(0.6, 1.0, 0.6), Vector3(6.5, 0.5, -8.5), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/garage/barrel.glb", Vector3(6.5, 0.5, -8.5), SCALE_TABLE["furniture"], "wood", 0.0)
	_box("GarageBarrel2", Vector3(0.6, 1.0, 0.6), Vector3(11.8, 0.5, -9.0), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/garage/barrel.glb", Vector3(11.8, 0.5, -9.0), SCALE_TABLE["furniture"], "wood", 0.0)
	_box("GarageBox1", Vector3(0.8, 0.8, 0.8), Vector3(7.5, 0.4, -11.0), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/garage/cardboardboxopen.glb", Vector3(7.5, 0.4, -11.0), SCALE_TABLE["furniture"], "paper", 0.0)
	_box("GarageBox2", Vector3(0.8, 0.8, 0.8), Vector3(10.5, 0.4, -9.2), WorldBuilder.WOOD)
	_dress_asset("res://assets/models/kenney/garage/cardboardboxclosed.glb", Vector3(10.5, 0.4, -9.2), SCALE_TABLE["furniture"], "paper", 0.0)
	var sorting: Array = GameConfig.jobs.get("sorting_objects", [])
	var start_positions := {
		"duck": Vector3(8.4, 0.42, -9.2),
		"teapot": Vector3(9.4, 0.32, -10.6),
		"candlestick": Vector3(11.1, 0.32, -8.8),
		"fence_photo": Vector3(10.2, 0.3, -11.6),
		"racket": Vector3(7.4, 0.42, -10.2),
		"screw_jar": Vector3(6.9, 0.76, -12.1),
		"toolbox": Vector3(10.9, 0.8, -12.2),
		"crate": Vector3(9.8, 0.38, -9.0),
		"lawnmower": Vector3(8.8, 0.45, -8.9),
		"hum_lamp": Vector3(11.2, 0.47, -9.4),
		"button_box": Vector3(6.6, 0.32, -9.6),
		"cushion": Vector3(10.6, 0.25, -11.2),
	}
	for entry in sorting:
		if entry is Dictionary:
			var obj_id := str(entry.get("id", ""))
			sorting_ids.append(obj_id)
			var pos: Vector3 = start_positions.get(obj_id, Vector3(9, 0.4, -10))
			_make_holdable(entry, pos, float(obj_id.hash() % 5) * 0.4)
	var display: Array = GameConfig.jobs.get("display_objects", [])
	var display_positions := [
		Vector3(7.8, 0.3, -8.6), Vector3(8.5, 0.28, -11.8), Vector3(10.4, 0.24, -10.9),
		Vector3(7.1, 0.26, -9.8), Vector3(11.5, 0.26, -10.2), Vector3(8.1, 0.22, -12.0),
		Vector3(9.9, 0.26, -8.5), Vector3(7.5, 0.24, -11.2), Vector3(10.9, 0.24, -9.6),
		Vector3(8.7, 0.22, -11.0),
	]
	for i in range(display.size()):
		var entry2 = display[i]
		if entry2 is Dictionary:
			var obj_id2 := str(entry2.get("id", ""))
			display_ids.append(obj_id2)
			var pos2: Vector3 = display_positions[i % display_positions.size()]
			_make_holdable(entry2, pos2, float(i) * 0.7)


# -------------------------------------------------------------- residents

func _make_person(npc_id: String, pos: Vector3, shirt: Color, pants: Color, hat: Color, person_scale: float, waypoints: Array, speed: float) -> Node3D:
	var npc := Node3D.new()
	npc.name = "NPC_" + npc_id
	npc.set_script(NpcScript)
	npc.set("npc_id", npc_id)
	npc.set("display_name_key", npc_id + "_name")
	npc.set("shirt_color", shirt)
	npc.set("pants_color", pants)
	npc.set("hat_color", hat)
	npc.set("person_scale", person_scale)
	npc.set("waypoints", waypoints)
	npc.set("wander_speed", speed)
	npc.position = pos
	add_child(npc)
	return npc


func _build_residents() -> void:
	herbert = _make_person("herbert", Vector3(9.3, 0.12, -11.9), WorldBuilder.TERRA, Color(0.46, 0.55, 0.48, 1.0), WorldBuilder.BUTTER, 1.06, [], 0.0)
	wanda = _make_person("wanda", Vector3(-4, 0.12, -4.4), WorldBuilder.SAGE, WorldBuilder.ROSE, WorldBuilder.SKY, 0.94,
		[Vector3(-6, 0.12, -4.4), Vector3(5, 0.12, -4.4), Vector3(7, 0.12, -6.0), Vector3(-4, 0.12, -6.0)], 0.8)
	pip = _make_person("pip", Vector3(-2, 0.12, 1.2), WorldBuilder.BUTTER, WorldBuilder.TERRA, WorldBuilder.ROSE, 0.66,
		[Vector3(-3, 0.12, 1.0), Vector3(3, 0.12, 1.0), Vector3(3.5, 0.12, -3.2), Vector3(-3, 0.12, -3.2)], 1.25)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PlayerScript)
	player.position = SPAWN_POS
	player.rotation.y = SPAWN_YAW
	add_child(player)
	for npc in [herbert, wanda, pip]:
		if npc != null:
			npc.set("player_ref", player)


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(HudScript)
	add_child(hud)


func _connect_signals() -> void:
	player.connect("interact_tapped", _on_player_interact_tapped)
	player.connect("hold_updated", _on_player_hold_updated)
	player.connect("hold_released", _on_player_hold_released)
	player.connect("item_placed", _on_item_placed)
	player.connect("item_picked", _on_item_picked)
	player.connect("item_stored", _on_item_stored)
	player.connect("item_retrieved", _on_item_retrieved)
	player.connect("backpack_notice", _on_backpack_notice)
	player.connect("tool_changed", _on_tool_changed)
	hud.connect("new_game_pressed", _start_new_game)
	hud.connect("continue_pressed", _start_continue)
	hud.connect("quit_pressed", _quit_game)
	hud.connect("save_slot_pressed", _save_to_slot)
	hud.connect("load_slot_pressed", _load_from_slot)
	hud.connect("catalog_buy_pressed", _buy_catalog_item)
	hud.connect("card_accept_pressed", _accept_current_card)
	hud.connect("card_next_pressed", _next_job_card)
	hud.connect("card_close_pressed", _close_card)
	hud.connect("options_changed", func() -> void: _apply_options_from_hud(true))
	hud.connect("rebind_changed", _on_rebind_changed)
	hud.connect("showcase_pressed", _on_showcase_pressed)


## Switch the running game to the Art Showcase proof scene. The showcase is a
## standalone Node3D scene that builds the same 5 look-proof subjects shown in
## the PR screenshots (house, street corner, workshop corner, character,
## combined pose). It is the look-gate proof harness for Task 2: the shipped
## game scenes are still graybox until Task 3, so the showcase is the only place
## the restyled assets can be seen in the real build. It stays in the build
## until all look gates pass.
func _on_showcase_pressed() -> void:
	AudioFx.play("ui_open", 0.6)
	get_tree().change_scene_to_file("res://showcase.tscn")


# ------------------------------------------------------------ game flow

var card_mode: String = ""
var card_opened_msec: int = 0
var dialogue_seconds: float = 0.0


func _process(delta: float) -> void:
	if not started:
		return
	_handle_panel_keys()
	_update_modal_locks()
	_update_prompt_and_progress()
	_refresh_all_hud()
	_update_stuck_hint(delta)
	if hud.call("is_dialogue_visible"):
		dialogue_seconds += delta
		if dialogue_seconds > 12.0:
			# Walked away mid-conversation: close kindly, no rewards lost.
			hud.call("hide_dialogue")
			dialogue_lines = []
			dialogue_index = 0
			dialogue_on_finish = Callable()
			dialogue_seconds = 0.0
	if autosave_pending:
		autosave_timer += delta
		if autosave_timer > 2.0:
			autosave_pending = false
			autosave_timer = 0.0
			_capture_world_state()
			GameState.save_game("autosave")


func _handle_panel_keys() -> void:
	if hud.call("is_card_visible"):
		if Input.is_action_just_pressed("interact") and Time.get_ticks_msec() - card_opened_msec > 300:
			_accept_current_card()
		return
	if hud.call("is_catalog_visible"):
		var catalog: Array = GameConfig.economy_value("catalog", [])
		for i in range(catalog.size()):
			if Input.is_action_just_pressed("tool_%d" % (i + 1)):
				_buy_catalog_item(str(catalog[i].get("id", "")))
				break
		return
	if Input.is_action_just_pressed("options"):
		if hud.call("is_options_visible"):
			hud.call("hide_options")
		else:
			hud.call("show_options")
		AudioFx.play("ui_open", 0.7)
		return
	if hud.call("is_options_visible"):
		return
	if Input.is_action_just_pressed("notebook"):
		if hud.call("is_notebook_visible"):
			hud.call("hide_notebook")
		else:
			_show_notebook()
			AudioFx.play("ui_open", 0.7)


func _update_modal_locks() -> void:
	var modal: bool = hud.call("any_modal_visible")
	player.set("controls_locked", modal)
	player.set("tools_locked", modal)
	if modal and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_notebook() -> void:
	var status := Strings.t("notebook_status", {
		"day": GameState.day,
		"buttons": GameState.buttons,
		"level": GameState.reputation_name(),
	})
	var body_text := status + "\n\n" + Strings.t("controls_card") + "\n\n" + Strings.t("notebook_egg")
	var hints_text := Strings.t("notebook_no_hints")
	if not GameState.hints_seen.is_empty():
		var lines: Array = []
		for i in range(GameState.hints_seen.size()):
			lines.append("%d. %s" % [i + 1, Strings.t(str(GameState.hints_seen[i]))])
		hints_text = "\n".join(lines)
	hud.call("show_notebook", body_text, hints_text)


func _start_new_game() -> void:
	GameState.reset_defaults()
	_apply_state_to_world()
	_begin_run()
	hud.call("show_toast", Strings.t("first_toast"))
	_capture_world_state()
	GameState.save_game("autosave")
	_log_line("new_game_started")


func _start_continue() -> void:
	if GameState.load_game("autosave"):
		_apply_state_to_world()
		_begin_run()
		hud.call("show_toast", Strings.t("day_started", {"day": GameState.day}))
		_log_line("continue_loaded")
	else:
		_start_new_game()
		hud.call("show_toast", Strings.t("continue_missing_msg"))


func _begin_run() -> void:
	started = true
	player.set("game_started", true)
	player.set("controls_locked", false)
	hud.call("hide_title")
	hud.call("hide_crash_dialog")
	AudioFx.start_music()
	_note_progress()


func _quit_game() -> void:
	if started:
		_capture_world_state()
		GameState.save_game("autosave")
	_log_line("clean_shutdown quit")
	get_tree().quit()


func _save_to_slot(slot: String) -> void:
	if not started:
		return
	_capture_world_state()
	if GameState.save_game(slot):
		var number := int(slot.trim_prefix("slot"))
		hud.call("show_toast", Strings.t("save_done_msg", {"n": number}))
		AudioFx.play("ui_click")


func _load_from_slot(slot: String) -> void:
	if started:
		return
	var number := int(slot.trim_prefix("slot"))
	if GameState.load_game(slot):
		_apply_state_to_world()
		_begin_run()
		hud.call("show_toast", Strings.t("save_loaded_msg", {"n": number}))
		_log_line("slot_loaded " + slot)
	else:
		hud.call("set_title_status", Strings.t("save_missing_msg", {"n": number}))


func _autosave_soon() -> void:
	autosave_pending = true
	autosave_timer = 0.0


func _capture_world_state() -> void:
	if player == null:
		return
	for holdable_id in holdables_by_id.keys():
		var body = holdables_by_id[holdable_id]
		if body != null and body.has_method("get_state_dict"):
			GameState.object_states[str(holdable_id)] = body.call("get_state_dict")
	for repair_id in repair_by_id.keys():
		var target = repair_by_id[repair_id]
		if target != null and target.has_method("get_state_dict"):
			GameState.repair_states[str(repair_id)] = target.call("get_state_dict")
	for clean_id in clean_by_id.keys():
		var cleanable = clean_by_id[clean_id]
		if cleanable != null and cleanable.has_method("get_state_dict"):
			GameState.clean_states[str(clean_id)] = cleanable.call("get_state_dict")
	GameState.inventory_ids = player.call("backpack_ids")
	var pos := player.global_position
	GameState.player_pos = [pos.x, pos.y, pos.z]
	GameState.player_yaw = float(player.get("_yaw_current"))


func _apply_state_to_world() -> void:
	var saved_pos := Vector3(SPAWN_POS.x, SPAWN_POS.y, SPAWN_POS.z)
	var pos_array: Array = GameState.player_pos
	if pos_array.size() == 3:
		saved_pos = Vector3(float(pos_array[0]), float(pos_array[1]), float(pos_array[2]))
	player.call("reset_to_spawn", saved_pos, GameState.player_yaw)
	for holdable_id in holdables_by_id.keys():
		var body = holdables_by_id[holdable_id]
		var state: Dictionary = GameState.object_states.get(str(holdable_id), {})
		if body != null and not state.is_empty() and body.has_method("apply_state_dict"):
			body.call("apply_state_dict", state)
	player.call("restore_backpack", GameState.inventory_ids, holdables_by_id)
	for repair_id in repair_by_id.keys():
		var target = repair_by_id[repair_id]
		var repair_state: Dictionary = GameState.repair_states.get(str(repair_id), {})
		if target != null and not repair_state.is_empty() and target.has_method("apply_state_dict"):
			target.call("apply_state_dict", repair_state)
	for clean_id in clean_by_id.keys():
		var cleanable = clean_by_id[clean_id]
		var clean_state: Dictionary = GameState.clean_states.get(str(clean_id), {})
		if cleanable != null and not clean_state.is_empty() and cleanable.has_method("apply_state_dict"):
			cleanable.call("apply_state_dict", clean_state)
	for decor_id in decor_nodes.keys():
		(decor_nodes[decor_id] as Node3D).visible = GameState.arrived_cosmetics.has(str(decor_id))
	_set_parcel_visible(not GameState.ready_parcels.is_empty())
	player.call("refresh_tools")
	_refresh_all_hud()


func _set_parcel_visible(on: bool) -> void:
	if parcel_body == null:
		return
	parcel_body.visible = on
	parcel_body.collision_layer = 4 if on else 0


func _refresh_all_hud() -> void:
	_update_objective_hud()
	_update_tool_hud()
	_update_backpack_hud()
	_refresh_reputation_sign()


func _note_progress() -> void:
	progress_counter += 1


func _update_stuck_hint(delta: float) -> void:
	if GameState.active_job == "":
		stuck_elapsed = 0.0
		last_seen_progress = progress_counter
		return
	if progress_counter != last_seen_progress:
		last_seen_progress = progress_counter
		stuck_elapsed = 0.0
		return
	stuck_elapsed += delta
	if stuck_elapsed > 180.0:
		stuck_elapsed = 0.0
		var hint_key := _next_hint_for_job(GameState.active_job)
		if hint_key != "":
			GameState.hints_seen.append(hint_key)
			hud.call("show_toast", Strings.t("hint_notebook_msg"))
			_note_progress()


func _objective_text() -> String:
	var job_id := GameState.active_job
	if job_id == "":
		return Strings.t("objective_none")
	if job_id == "job1_system":
		if bool(_eval_job1().get("done", false)):
			return Strings.t("objective_job1_done")
		return Strings.t("objective_job1")
	if job_id == "job2_persuasion":
		if shelf_target != null and bool(shelf_target.get("done")):
			return Strings.t("objective_job2_done")
		var stage_key := "shelf_stage_1"
		if shelf_target != null:
			stage_key = str(shelf_target.call("current_stage_name_key"))
		return Strings.t("objective_job2", {"stage": Strings.t(stage_key)})
	if job_id == "job3_display":
		var placed := int(_eval_job3().get("placed", 0))
		if bool(_eval_job3().get("done", false)):
			return Strings.t("objective_job3_done")
		return Strings.t("objective_job3", {"n": placed})
	return Strings.t("objective_none")


func _update_objective_hud() -> void:
	if hud != null:
		hud.call("set_objective", _objective_text())


func _update_tool_hud() -> void:
	if player != null and hud != null:
		hud.call("set_tool_text", player.call("tool_display_text"))


func _update_backpack_hud() -> void:
	if player == null or hud == null:
		return
	var backpack: Array = player.get("backpack")
	var capacity := int(GameConfig.feel_value("backpack_capacity", 8))
	var lines: Array = [Strings.t("backpack_title", {"n": backpack.size(), "max": capacity})]
	if backpack.is_empty():
		lines.append(Strings.t("backpack_empty_line"))
	else:
		for body in backpack:
			lines.append("- " + str(body.call("display_name")))
	if bool(player.call("is_holding")):
		lines.append(Strings.t("inventory_hands", {"name": str(player.call("held_display_name"))}))
	hud.call("set_backpack_text", "\n".join(lines))


func _refresh_reputation_sign() -> void:
	if rep_sign == null:
		return
	var text := Strings.t("rep_sign", {
		"level": GameState.reputation_name(),
		"day": GameState.day,
		"buttons": GameState.buttons,
	})
	if rep_sign.text != text:
		rep_sign.text = text


func _update_prompt_and_progress() -> void:
	if hud.call("any_modal_visible") or hud.call("is_dialogue_visible"):
		hud.call("hide_prompt")
		hud.call("set_progress", -1.0, "")
		return
	var target_info: Dictionary = player.call("current_target")
	var root: Node = target_info.get("root")
	var kind := str(target_info.get("kind", ""))
	if bool(player.call("is_holding")):
		var text := Strings.t("prompt_place_or_drop")
		if bool(player.get("placement_visible")):
			if bool(player.get("placement_valid")):
				text = Strings.t("prompt_place_ok")
			else:
				text = Strings.t("prompt_place_blocked")
		hud.call("show_prompt", text + "\n" + Strings.t("prompt_toss_rotate"))
		hud.call("set_progress", -1.0, "")
		return
	if root == null or kind == "":
		hud.call("hide_prompt")
		hud.call("set_progress", -1.0, "")
		return
	match kind:
		"holdable":
			hud.call("show_prompt", Strings.t("prompt_grab", {"name": str(root.call("display_name"))}))
			hud.call("set_progress", -1.0, "")
		"repair":
			var target_name := str(root.call("display_name"))
			if bool(root.get("done")):
				hud.call("show_prompt", Strings.t("prompt_repair_done", {"name": target_name}))
				hud.call("set_progress", 1.0, target_name)
			else:
				var tool_name := _tool_display_name(str(player.call("get_tool_id")))
				hud.call("show_prompt", Strings.t("prompt_repair_hold", {"tool": tool_name}))
				var frac := float(root.get("progress"))
				if frac > 0.02:
					hud.call("set_progress", frac, Strings.t("repairing_label"))
				else:
					hud.call("set_progress", -1.0, "")
		"clean":
			if bool(root.get("done")):
				hud.call("show_prompt", Strings.t("prompt_clean_done"))
				hud.call("set_progress", 1.0, str(root.call("display_name")))
			elif bool(root.get("sprayed")):
				hud.call("show_prompt", Strings.t("prompt_clean_wipe"))
				hud.call("set_progress", maxf(0.15, float(root.get("cleanliness"))), Strings.t("cleaning_label"))
			else:
				hud.call("show_prompt", Strings.t("prompt_clean_spray"))
				hud.call("set_progress", -1.0, "")
		"npc":
			hud.call("show_prompt", Strings.t("prompt_talk", {"name": str(root.call("display_name"))}))
			hud.call("set_progress", -1.0, "")
		"board":
			hud.call("show_prompt", Strings.t("prompt_board"))
			hud.call("set_progress", -1.0, "")
		"catalog":
			hud.call("show_prompt", Strings.t("prompt_catalog"))
			hud.call("set_progress", -1.0, "")
		"bunk":
			hud.call("show_prompt", Strings.t("prompt_bunk"))
			hud.call("set_progress", -1.0, "")
		"parcel":
			hud.call("show_prompt", Strings.t("prompt_parcel"))
			hud.call("set_progress", -1.0, "")
		"chair":
			hud.call("show_prompt", Strings.t("prompt_chair"))
			hud.call("set_progress", -1.0, "")
		_:
			hud.call("hide_prompt")
			hud.call("set_progress", -1.0, "")


func _tool_display_name(tool_id: String) -> String:
	var data := ToolBelt.data_for(tool_id)
	return Strings.t(str(data.get("name_key", "tool_wrench_name")))


func _toast_later(text: String, delay_seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(delay_seconds)
	tween.tween_callback(func() -> void: hud.call("show_toast", text))


# ---------------------------------------------------------------- dialogue

func _queue_dialogue(name_text: String, line_keys: Array, portrait: String, on_finish: Callable = Callable()) -> void:
	if line_keys.is_empty():
		return
	dialogue_lines = line_keys.duplicate()
	dialogue_index = 0
	dialogue_name_text = name_text
	dialogue_portrait = portrait
	dialogue_on_finish = on_finish
	_show_dialogue_line()


func _show_dialogue_line() -> void:
	dialogue_seconds = 0.0
	var key := str(dialogue_lines[dialogue_index])
	hud.call("show_dialogue", dialogue_name_text, Strings.t(key), dialogue_portrait)


func _advance_dialogue() -> void:
	dialogue_index += 1
	if dialogue_index < dialogue_lines.size():
		_show_dialogue_line()
		AudioFx.play("ui_click", 0.5)
		return
	hud.call("hide_dialogue")
	dialogue_lines = []
	dialogue_index = 0
	var finish := dialogue_on_finish
	dialogue_on_finish = Callable()
	if finish.is_valid():
		finish.call()


func _next_hint_for_job(job_id: String) -> String:
	var hints_by_job := {
		"job1_system": ["herbert_hint_job1_1", "herbert_hint_job1_2", "herbert_hint_job1_3"],
		"job2_persuasion": ["herbert_hint_job2_1", "herbert_hint_job2_2"],
		"job3_display": ["herbert_hint_job3_1", "herbert_hint_job3_2"],
	}
	var hints: Array = hints_by_job.get(job_id, [])
	for hint_key in hints:
		if not GameState.hints_seen.has(str(hint_key)):
			return str(hint_key)
	return ""


# ------------------------------------------------------------ interactions

func _on_player_interact_tapped(target: Object, kind: String) -> void:
	if hud.call("is_dialogue_visible"):
		_advance_dialogue()
		return
	AudioFx.play("ui_click", 0.45)
	match kind:
		"holdable":
			player.call("pick_up", target)
		"repair":
			_repair_tap(target)
		"clean":
			_clean_tap(target)
		"npc":
			_talk_to_npc(target)
		"board":
			_open_job_board()
		"catalog":
			_open_catalog()
		"bunk":
			_sleep()
		"parcel":
			_open_parcel()
		"chair":
			_chair_interact()


func _on_player_hold_updated(target: Object, kind: String, dt: float) -> void:
	var tool_id := str(player.call("get_tool_id"))
	if kind == "repair":
		var result: Dictionary = target.call("apply_tool", tool_id, dt)
		_after_repair_result(target, result, tool_id)
	elif kind == "clean":
		var clean_result: Dictionary = target.call("apply_tool", tool_id, dt)
		_after_clean_result(target, clean_result, tool_id)


func _on_player_hold_released(_target: Object, _kind: String) -> void:
	hud.call("set_progress", -1.0, "")


func _repair_tap(target: Object) -> void:
	if bool(target.get("done")):
		hud.call("show_toast", Strings.t("prompt_repair_done", {"name": str(target.call("display_name"))}))
		return
	var tool_id := str(player.call("get_tool_id"))
	var result: Dictionary = target.call("apply_tool", tool_id, 0.06)
	_after_repair_result(target, result, tool_id)


func _after_repair_result(target: Object, result: Dictionary, tool_id: String) -> void:
	var outcome := str(result.get("outcome", "funny"))
	var progressed := bool(result.get("progressed", false))
	if bool(result.get("announce", false)):
		_feedback_for_outcome(outcome, str(result.get("message_key", "outcome_funny")), tool_id, str(target.get("target_id")))
	if progressed:
		_note_progress()
	hud.call("set_progress", float(result.get("progress_frac", 0.0)), Strings.t("repairing_label"))
	if bool(result.get("stage_done", false)) and not bool(result.get("finished", false)):
		var stage_text := Strings.t(str(result.get("completed_stage_key", "")))
		hud.call("show_toast", Strings.t("repair_stage_done", {"stage": stage_text}))
		_note_progress()
	if bool(result.get("finished", false)):
		var target_id := str(target.get("target_id"))
		if target_id == "shelf" and bool(result.get("secret", false)) and bool(target.get("secret_used")):
			if bool(GameState.flags.get("shelf_secret_bonus", false)):
				hud.call("show_toast", Strings.t("secret_found_toast", {"n": int(GameConfig.economy_value("discovery_bonus", 15))}))
			else:
				hud.call("show_toast", Strings.t("outcome_correct"))
		elif target_id == "stool" and bool(GameState.flags.get("stool_bonus_given", false)):
			hud.call("show_toast", Strings.t("stool_bonus_msg", {"n": int(GameConfig.economy_value("small_bonus", 5))}))
		else:
			hud.call("show_toast", Strings.t("outcome_correct"))
		hud.call("show_subtitle", Strings.t("sub_repair_done"))
		_update_objective_hud()


func _feedback_for_outcome(outcome: String, message_key: String, tool_id: String, _target_id: String) -> void:
	hud.call("show_toast", Strings.t(message_key))
	if outcome == "correct":
		return
	AudioFx.play_tool_sound(tool_id)
	if outcome == "funny" and tool_id == "mallet":
		hud.call("show_subtitle", Strings.t("sub_squeak"))
	if outcome == "secret":
		hud.call("show_subtitle", Strings.t("sub_success"))


func _clean_tap(target: Object) -> void:
	if bool(target.get("done")):
		hud.call("show_toast", Strings.t("prompt_clean_done"))
		return
	var tool_id := str(player.call("get_tool_id"))
	var result: Dictionary = target.call("apply_tool", tool_id, 0.06)
	_after_clean_result(target, result, tool_id)


func _after_clean_result(_target: Object, result: Dictionary, tool_id: String) -> void:
	if bool(result.get("announce", false)):
		hud.call("show_toast", Strings.t(str(result.get("message_key", "outcome_funny"))))
		if bool(result.get("sprayed_now", false)):
			hud.call("show_subtitle", Strings.t("sub_spray"))
		elif str(result.get("outcome", "")) not in ["correct", "needs_spray"] and tool_id != "mallet":
			AudioFx.play_tool_sound(tool_id)
	if bool(result.get("progressed", false)):
		_note_progress()
		hud.call("set_progress", float(result.get("progress_frac", 0.0)), Strings.t("cleaning_label"))
	elif bool(result.get("sprayed_now", false)):
		hud.call("set_progress", 0.15, Strings.t("spraying_label"))
	if bool(result.get("finished", false)):
		_note_progress()


func _on_repair_repaired(target_id: String) -> void:
	_note_progress()
	_autosave_soon()
	if target_id == "stool" and not bool(GameState.flags.get("stool_bonus_given", false)):
		GameState.flags["stool_bonus_given"] = true
		GameState.buttons += int(GameConfig.economy_value("small_bonus", 5))
		_refresh_reputation_sign()
	if target_id == "shelf":
		var shelf = repair_by_id.get("shelf", null)
		if shelf != null and bool(shelf.get("secret_used")) and not bool(GameState.flags.get("shelf_secret_bonus", false)):
			GameState.flags["shelf_secret_bonus"] = true
			if not GameState.secrets_found.has("job2_persuasion"):
				GameState.secrets_found.append("job2_persuasion")
			GameState.buttons += int(GameConfig.economy_value("discovery_bonus", 15))
			_refresh_reputation_sign()
	_update_objective_hud()


func _on_repair_stage_changed(_target_id: String) -> void:
	_note_progress()
	_update_objective_hud()


func _on_cleaned(_clean_id: String) -> void:
	_note_progress()
	if not bool(GameState.flags.get("clean_bonus_given", false)):
		GameState.flags["clean_bonus_given"] = true
		GameState.buttons += int(GameConfig.economy_value("small_bonus", 5))
		hud.call("show_toast", Strings.t("clean_bonus_msg", {"n": int(GameConfig.economy_value("small_bonus", 5))}))
		_refresh_reputation_sign()
	_autosave_soon()


func _on_item_picked(_body: Object) -> void:
	_note_progress()


func _on_item_placed(_body: Object) -> void:
	_note_progress()
	_autosave_soon()
	_update_objective_hud()
	_update_backpack_hud()


func _on_item_stored(_body: Object) -> void:
	_note_progress()
	_autosave_soon()
	_update_backpack_hud()


func _on_item_retrieved(_body: Object) -> void:
	_note_progress()
	_update_backpack_hud()


func _on_backpack_notice(text: String) -> void:
	hud.call("show_toast", text)
	_update_backpack_hud()


func _on_tool_changed(tool_id: String) -> void:
	var data := ToolBelt.data_for(tool_id)
	hud.call("show_toast", Strings.t("tool_selected", {
		"tool": Strings.t(str(data.get("name_key", "tool_wrench_name"))),
		"desc": Strings.t(str(data.get("desc_key", "tool_wrench_desc"))),
	}) if false else "%s - %s" % [
		Strings.t(str(data.get("name_key", "tool_wrench_name"))),
		Strings.t(str(data.get("desc_key", "tool_wrench_desc"))),
	])
	_update_tool_hud()


func _chair_interact() -> void:
	var tool_id := str(player.call("get_tool_id"))
	var near_herbert := herbert != null and player.global_position.distance_to(herbert.global_position) < 8.0
	if tool_id == "mallet":
		AudioFx.play("plush_pickup", 0.9, 0.75)
		hud.call("show_subtitle", Strings.t("sub_squeak"))
		if chair_body != null:
			var rest := deg_to_rad(9.0)
			var tween := create_tween()
			tween.tween_property(chair_body, "rotation:z", rest + deg_to_rad(5.0), 0.1)
			tween.tween_property(chair_body, "rotation:z", rest - deg_to_rad(3.0), 0.16)
			tween.tween_property(chair_body, "rotation:z", rest, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		if near_herbert:
			_queue_dialogue(Strings.t("herbert_name"), ["chair_mallet_line"], "H")
		else:
			hud.call("show_toast", Strings.t("chair_mallet_line"))
	else:
		if near_herbert:
			_queue_dialogue(Strings.t("herbert_name"), ["chair_line"], "H")
		else:
			_queue_dialogue(Strings.t("chair_name"), ["chair_line"], "C")


# --------------------------------------------------------------- residents

func _talk_to_npc(npc: Object) -> void:
	var npc_id := str(npc.get_meta("npc_id", "herbert")) if npc.has_meta("npc_id") else "herbert"
	var name_text := str(npc.call("display_name"))
	var portrait := name_text.left(1)
	if npc_id == "herbert":
		_talk_herbert(name_text, portrait)
	elif npc_id == "wanda":
		var lines: Array = []
		if GameState.jobs_completed.size() > 0 and not bool(GameState.flags.get("wanda_referral_heard", false)):
			GameState.flags["wanda_referral_heard"] = true
			lines = ["wanda_greet_1", "wanda_referral"]
		elif int(GameState.flags.get("wanda_talks", 0)) % 2 == 0:
			lines = ["wanda_greet_1"]
		else:
			lines = ["wanda_greet_2"]
		GameState.flags["wanda_talks"] = int(GameState.flags.get("wanda_talks", 0)) + 1
		GameState.remember("wanda", "talked", 2)
		_queue_dialogue(name_text, lines, portrait)
	else:
		var pip_lines: Array = ["pip_greet_1"] if int(GameState.flags.get("pip_talks", 0)) % 2 == 0 else ["pip_greet_2"]
		GameState.flags["pip_talks"] = int(GameState.flags.get("pip_talks", 0)) + 1
		GameState.remember("pip", "talked", 3)
		_queue_dialogue(name_text, pip_lines, portrait)


func _talk_herbert(name_text: String, portrait: String) -> void:
	GameState.remember("herbert", "talked", 1)
	var ready_job := ""
	var ready_eval := {"ready": false, "stars": 0, "secret": false}
	if GameState.active_job != "":
		ready_eval = _job_ready_eval(GameState.active_job)
		if bool(ready_eval.get("ready", false)):
			ready_job = GameState.active_job
	var lines: Array = []
	var finish := Callable()
	if ready_job != "":
		var done_keys := {
			"job1_system": "herbert_done_job1",
			"job2_persuasion": "herbert_done_job2",
			"job3_display": "herbert_done_job3",
		}
		var secret_keys := {
			"job1_system": "herbert_secret_job1",
			"job2_persuasion": "herbert_secret_job2",
			"job3_display": "herbert_secret_job3",
		}
		lines.append(str(done_keys.get(ready_job, "herbert_greet_1")))
		if bool(ready_eval.get("secret", false)):
			lines.append(str(secret_keys.get(ready_job, "herbert_greet_2")))
		var job_id := ready_job
		var stars := int(ready_eval.get("stars", 1))
		var secret := bool(ready_eval.get("secret", false))
		finish = func() -> void: _complete_job(job_id, stars, secret)
	elif not bool(GameState.flags.get("met_herbert", false)):
		GameState.flags["met_herbert"] = true
		lines = ["herbert_intro_1", "herbert_intro_2", "herbert_intro_3"]
		GameState.remember("herbert", "met", 5)
		_note_progress()
	elif GameState.active_job != "":
		var active_keys := {
			"job1_system": "herbert_active_job1",
			"job2_persuasion": "herbert_active_job2",
			"job3_display": "herbert_active_job3",
		}
		lines.append(str(active_keys.get(GameState.active_job, "herbert_greet_1")))
		var hint_key := _next_hint_for_job(GameState.active_job)
		if hint_key != "":
			lines.append(hint_key)
			if not GameState.hints_seen.has(hint_key):
				GameState.hints_seen.append(hint_key)
			finish = func() -> void: hud.call("show_toast", Strings.t("hint_notebook_msg"))
	else:
		var jobs_done := 0
		var record: Dictionary = GameState.resident_memory.get("herbert", {})
		jobs_done = int(record.get("jobs_done", 0))
		if jobs_done <= 0:
			lines = ["herbert_greet_1", "herbert_greet_2"]
		else:
			lines = ["herbert_after_job_1", "herbert_referral_hint"]
	_queue_dialogue(name_text, lines, portrait, finish)


# -------------------------------------------------------------------- jobs

func _zone_of(pos: Vector3) -> String:
	for zone in zones:
		var center: Vector3 = zone["center"]
		var size: Vector3 = zone["size"]
		if absf(pos.x - center.x) <= size.x * 0.5 and absf(pos.y - center.y) <= size.y * 0.5 and absf(pos.z - center.z) <= size.z * 0.5:
			return str(zone["id"])
	return ""


func _eval_job1() -> Dictionary:
	var total := maxi(1, sorting_ids.size())
	var placed := 0
	var correct := 0
	var secret := false
	for obj_id in sorting_ids:
		var body = holdables_by_id.get(str(obj_id), null)
		if body == null:
			continue
		var zone := _zone_of(body.global_position)
		if zone != "":
			placed += 1
		var desired := str(body.get("desired_zone"))
		if zone != "" and zone == desired:
			correct += 1
		if str(obj_id) == "duck" and zone == "love":
			var cushion = holdables_by_id.get("cushion", null)
			if cushion != null and body.global_position.distance_to(cushion.global_position) < 1.1:
				secret = true
	var accuracy := float(correct) / float(total)
	var stars := 0
	if placed >= total:
		if accuracy >= 0.99:
			stars = 3
		elif accuracy >= 0.66:
			stars = 2
		elif accuracy >= 0.4:
			stars = 1
	return {"done": stars >= 1, "stars": stars, "placed": placed, "correct": correct, "secret": secret}


func _eval_job2() -> Dictionary:
	if shelf_target == null or not bool(shelf_target.get("done")):
		return {"done": false, "stars": 0, "secret": false}
	var wrong := int(shelf_target.get("wrong_count"))
	var secret := bool(shelf_target.get("secret_used"))
	var stars := 3
	if wrong == 1:
		stars = 2
	elif wrong >= 2:
		stars = 1
	if secret:
		stars = 3
	return {"done": true, "stars": stars, "secret": secret}


func _eval_job3() -> Dictionary:
	var placed_bodies: Array = []
	for obj_id in display_ids:
		var body = holdables_by_id.get(str(obj_id), null)
		if body != null and _zone_of(body.global_position) == "display":
			placed_bodies.append(body)
	var placed := placed_bodies.size()
	var stars := 0
	if placed >= 10:
		var total_distance := 0.0
		for body in placed_bodies:
			var best := 99.0
			for slot in display_slots:
				best = minf(best, body.global_position.distance_to(slot))
			total_distance += best
		var average := total_distance / maxf(1.0, float(placed))
		stars = 3 if average < 0.55 else 2
	elif placed >= 7:
		stars = 2
	elif placed >= 3:
		stars = 1
	var secret := _spoons_in_order(placed_bodies)
	return {"done": stars >= 1, "stars": stars, "placed": placed, "secret": secret}


func _spoons_in_order(placed_bodies: Array) -> bool:
	var spoons: Array = []
	for body in placed_bodies:
		var obj_id := str(body.get("object_id"))
		if obj_id.begins_with("display_spoon"):
			spoons.append({"rank": int(body.get("size_rank")), "x": body.global_position.x})
	if spoons.size() < 3:
		return false
	for i in range(spoons.size()):
		for j in range(spoons.size()):
			if i == j:
				continue
			var a: Dictionary = spoons[i]
			var b: Dictionary = spoons[j]
			# Smaller rank (smaller spoon) must sit at smaller x.
			if int(a["rank"]) < int(b["rank"]) and float(a["x"]) > float(b["x"]):
				return false
	return true


func _job_ready_eval(job_id: String) -> Dictionary:
	var result := {"ready": false, "done": false, "stars": 0, "secret": false}
	match job_id:
		"job1_system":
			result = _eval_job1()
		"job2_persuasion":
			result = _eval_job2()
		"job3_display":
			result = _eval_job3()
	result["ready"] = bool(result.get("done", false))
	return result


func _complete_job(job_id: String, stars: int, secret: bool) -> void:
	if GameState.jobs_completed.has(job_id):
		return
	var data := GameConfig.job_by_id(job_id)
	var fee := int(data.get("base_fee", 30))
	var tip_table: Array = GameConfig.economy_value("star_tip", [0, 5, 15, 30])
	var tip := int(tip_table[clampi(stars, 0, tip_table.size() - 1)]) if not tip_table.is_empty() else 0
	var bonus := 0
	var secret_new := false
	if secret and not GameState.secrets_found.has(job_id):
		GameState.secrets_found.append(job_id)
		bonus = int(GameConfig.economy_value("discovery_bonus", 15))
		secret_new = true
	var total := fee + tip + bonus
	GameState.buttons += total
	GameState.rep_xp += stars * 10 + 5
	GameState.jobs_completed[job_id] = maxi(1, stars)
	GameState.active_job = ""
	var record: Dictionary = GameState.resident_memory.get("herbert", {})
	record["jobs_done"] = int(record.get("jobs_done", 0)) + 1
	record["mood"] = clampi(int(record.get("mood", 50)) + 8 + stars * 4, 0, 100)
	record["would_recommend"] = true
	var notable: Array = record.get("notable", [])
	var note := "job_" + job_id
	if not notable.has(note):
		notable.append(note)
	record["notable"] = notable
	GameState.resident_memory["herbert"] = record
	GameState.remember("herbert", "job_done_" + job_id, 5)
	var bonus_part := Strings.t("bonus_part", {"n": bonus}) if bonus > 0 else ""
	hud.call("show_toast", Strings.t("paid_toast", {
		"fee": fee, "tip": tip, "bonus": bonus_part, "total": total,
	}))
	hud.call("show_subtitle", Strings.t("sub_success"))
	AudioFx.play("success_sting", 0.8)
	_refresh_reputation_sign()
	_note_progress()
	card_current_job = ""
	_advance_day()
	var day_delay := 2.9
	if secret_new:
		_toast_later(Strings.t("secret_found_toast", {"n": bonus}), day_delay)
		day_delay += 2.9
	_toast_later(Strings.t("day_started", {"day": GameState.day}), day_delay)
	_capture_world_state()
	GameState.save_game("autosave")
	var all_job_ids: Array = GameConfig.job_ids()
	var all_done := all_job_ids.size() > 0
	for check_id in all_job_ids:
		if not GameState.jobs_completed.has(str(check_id)):
			all_done = false
	if all_done and not bool(GameState.flags.get("ending_shown", false)):
		GameState.flags["ending_shown"] = true
		_queue_dialogue(
			Strings.t("herbert_name"),
			["herbert_end_1", "herbert_end_2", "herbert_end_3"],
			"H",
			func() -> void: _show_ending_card()
		)
	_update_objective_hud()


func _show_ending_card() -> void:
	card_mode = "ending"
	card_current_job = ""
	card_opened_msec = Time.get_ticks_msec()
	hud.call("show_card", Strings.t("ending_title"), Strings.t("ending_text"), false)


func _advance_day() -> void:
	GameState.day += 1
	for item_id in GameState.pending_parcels:
		GameState.ready_parcels.append(str(item_id))
	GameState.pending_parcels = []
	_set_parcel_visible(not GameState.ready_parcels.is_empty())
	_refresh_reputation_sign()
	_update_objective_hud()


func _sleep() -> void:
	_advance_day()
	_capture_world_state()
	GameState.save_game("autosave")
	hud.call("show_toast", Strings.t("sleep_toast", {"day": GameState.day}))
	AudioFx.play("ui_open", 0.8)
	_note_progress()


# ---------------------------------------------------------------- job board

func _uncompleted_jobs() -> Array:
	var out: Array = []
	for job_id in GameConfig.job_ids():
		if not GameState.jobs_completed.has(str(job_id)):
			out.append(str(job_id))
	return out


func _open_job_board() -> void:
	if GameState.active_job != "":
		card_mode = "active"
		card_current_job = GameState.active_job
		_show_card_for_job(card_current_job, false)
		return
	var uncompleted := _uncompleted_jobs()
	if uncompleted.is_empty():
		card_mode = "ending"
		card_current_job = ""
		card_opened_msec = Time.get_ticks_msec()
		hud.call("show_card", Strings.t("ending_title"), Strings.t("ending_text"), false)
		return
	card_mode = "accept"
	if not uncompleted.has(board_selection):
		board_selection = str(uncompleted[0])
	card_current_job = board_selection
	_show_card_for_job(card_current_job, uncompleted.size() > 1)


func _show_card_for_job(job_id: String, show_next: bool) -> void:
	var data := GameConfig.job_by_id(job_id)
	var body := str(data.get("briefing_key", ""))
	var body_text := Strings.t(body)
	if card_mode == "accept":
		body_text += "\n\n" + Strings.t("job_card_accept_hint")
	card_opened_msec = Time.get_ticks_msec()
	hud.call("show_card", Strings.t(str(data.get("title_key", "job1_title"))), body_text, show_next)


func _next_job_card() -> void:
	var uncompleted := _uncompleted_jobs()
	if uncompleted.is_empty() or GameState.active_job != "":
		return
	var index := uncompleted.find(board_selection)
	index = (index + 1) % uncompleted.size()
	board_selection = str(uncompleted[index])
	card_current_job = board_selection
	card_mode = "accept"
	_show_card_for_job(card_current_job, uncompleted.size() > 1)
	AudioFx.play("ui_click", 0.8)


func _accept_current_card() -> void:
	if card_mode == "accept" and card_current_job != "":
		GameState.active_job = card_current_job
		_capture_world_state()
		GameState.save_game("autosave")
		hud.call("show_toast", Strings.t("job_card_accepted", {
			"title": Strings.t(str(GameConfig.job_by_id(card_current_job).get("title_key", ""))),
		}))
		AudioFx.play("success_sting", 0.6)
		_note_progress()
	_close_card()
	_update_objective_hud()


func _close_card() -> void:
	hud.call("hide_card")
	card_current_job = ""
	card_mode = ""


# ------------------------------------------------------------ catalog/parcel

func _catalog_item(item_id: String) -> Dictionary:
	var catalog: Array = GameConfig.economy_value("catalog", [])
	for entry in catalog:
		if entry is Dictionary and str(entry.get("id", "")) == item_id:
			return entry
	return {}


func _open_catalog() -> void:
	_refresh_catalog_panel(Strings.t("catalog_hint"))
	AudioFx.play("ui_open", 0.8)


func _refresh_catalog_panel(status_text: String) -> void:
	var catalog: Array = GameConfig.economy_value("catalog", [])
	var entries: Array = []
	for i in range(catalog.size()):
		var entry: Dictionary = catalog[i]
		var item_id := str(entry.get("id", ""))
		var owned := GameState.bought_items.has(item_id)
		var label := "%d. %s - %d %s" % [
			i + 1,
			Strings.t(str(entry.get("name_key", ""))),
			int(entry.get("price", 0)),
			Strings.t("currency_name"),
		]
		if owned:
			label += " (" + Strings.t("catalog_owned") + ")"
		entries.append({"id": item_id, "label": label, "disabled": owned})
	var balance := Strings.t("notebook_status", {
		"day": GameState.day,
		"buttons": GameState.buttons,
		"level": GameState.reputation_name(),
	})
	hud.call("set_catalog", entries, balance + "\n" + status_text)


func _buy_catalog_item(item_id: String) -> void:
	if not hud.call("is_catalog_visible"):
		return
	var item := _catalog_item(item_id)
	if item.is_empty():
		return
	if GameState.bought_items.has(item_id):
		_refresh_catalog_panel(Strings.t("catalog_owned"))
		return
	var price := int(item.get("price", 0))
	if GameState.buttons < price:
		_refresh_catalog_panel(Strings.t("catalog_poor_msg"))
		AudioFx.play("ui_click", 0.6, 0.8)
		return
	GameState.buttons -= price
	GameState.bought_items.append(item_id)
	GameState.pending_parcels.append(item_id)
	_refresh_catalog_panel(Strings.t("catalog_bought_msg"))
	_refresh_reputation_sign()
	AudioFx.play("success_sting", 0.7)
	_autosave_soon()


func _open_parcel() -> void:
	if GameState.ready_parcels.is_empty():
		return
	var arriving := GameState.ready_parcels.duplicate()
	GameState.ready_parcels = []
	_set_parcel_visible(false)
	var last_name := ""
	for item_id in arriving:
		var item := _catalog_item(str(item_id))
		var item_name := Strings.t(str(item.get("name_key", "")))
		last_name = item_name
		if str(item.get("kind", "")) == "tool":
			var tool_id := str(item.get("tool_id", ""))
			if not GameState.owned_tools.has(tool_id):
				GameState.owned_tools.append(tool_id)
			player.call("refresh_tools")
		else:
			GameState.arrived_cosmetics.append(str(item_id))
			if decor_nodes.has(str(item_id)):
				(decor_nodes[str(item_id)] as Node3D).visible = true
	AudioFx.play("success_sting", 0.9)
	hud.call("show_toast", Strings.t("parcel_opened_msg", {"name": last_name}))
	var last_item := _catalog_item(str(arriving[arriving.size() - 1])) if not arriving.is_empty() else {}
	if str(last_item.get("kind", "")) == "tool":
		_toast_later(Strings.t("tool_unlocked_msg", {"name": Strings.t(str(last_item.get("name_key", "")))}), 2.9)
	_capture_world_state()
	GameState.save_game("autosave")
	_note_progress()
	_refresh_reputation_sign()
