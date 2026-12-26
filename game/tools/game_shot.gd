extends SceneTree
## In-game screenshot harness for the Task 3 dressed-world proof.
##
## Loads the real game scene (main.tscn), waits for the world to build,
## hides the HUD/title overlay, then drives a free camera to 6-8 key
## viewpoints around the dressed game world and saves one PNG per pose.
## Run WINDOWED (not --headless): --headless uses a dummy renderer with
## no framebuffer, so get_texture().get_image() returns an empty image.
##
## Usage:
##   godot --path game --rendering-driver opengl3 -s res://tools/game_shot.gd -- <out_dir>
## Everything after the bare `--` is passed to OS.get_cmdline_user_args().

var _out_dir: String = "screenshots"
var _cam: Camera3D

# Key viewpoints around the dressed game world. Each is a camera position
# and a look-at target, chosen to show the dressed scenes: workshop
# interior, street with houses/trees/lamps, collector's garage interior,
# and the house exterior.
const VIEWS := [
	{"name": "workshop_interior", "pos": Vector3(2.0, 2.0, 9.5), "look": Vector3(0.0, 1.5, 7.0)},
	{"name": "workshop_bench", "pos": Vector3(5.5, 1.8, 9.0), "look": Vector3(4.55, 1.0, 8.2)},
	{"name": "street_view", "pos": Vector3(0.0, 3.0, 5.0), "look": Vector3(0.0, 2.0, -8.0)},
	{"name": "street_houses", "pos": Vector3(-5.0, 4.0, 2.0), "look": Vector3(-7.5, 2.0, -10.6)},
	{"name": "house_exterior", "pos": Vector3(-3.0, 3.0, -6.0), "look": Vector3(1.5, 2.0, -10.2)},
	{"name": "garage_interior", "pos": Vector3(9.1, 2.5, -7.5), "look": Vector3(9.1, 1.5, -11.0)},
	{"name": "garage_piles", "pos": Vector3(8.0, 2.0, -9.0), "look": Vector3(7.5, 1.0, -11.0)},
	{"name": "street_corner", "pos": Vector3(7.0, 3.0, 4.0), "look": Vector3(9.5, 2.0, -4.6)},
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		_out_dir = args[0]
	var game_scene := load("res://main.tscn") as PackedScene
	if game_scene == null:
		push_error("game_shot.gd: could not load res://main.tscn")
		quit(2)
	var game := game_scene.instantiate() as Node3D
	if game == null:
		push_error("game_shot.gd: main scene did not instantiate")
		quit(2)
	root.add_child(game)
	# Let the world build and first frames render so lighting converges.
	for i in 45:
		await process_frame
	await RenderingServer.frame_post_draw
	# Hide the HUD/title overlay so screenshots show the world, not the UI.
	var hud := game.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false
	# Build a free camera for the capture poses.
	_cam = Camera3D.new()
	_cam.current = true
	game.add_child(_cam)
	var saved := 0
	for view in VIEWS:
		_cam.position = view["pos"]
		_cam.look_at(view["look"], Vector3.UP)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img == null or img.is_empty():
			push_error("game_shot.gd: empty image for view " + str(view["name"]))
			continue
		var path: String = _out_dir.rstrip("/") + "/" + str(view["name"]) + ".png"
		var err := img.save_png(path)
		if err != OK:
			push_error("game_shot.gd: save_png failed for " + path)
			continue
		print("SCREENSHOT_OK %s %dx%d" % [path, img.get_width(), img.get_height()])
		saved += 1
	print("SCREENSHOT_DONE saved=%d views=%d" % [saved, VIEWS.size()])
	quit(0 if saved > 0 else 3)
