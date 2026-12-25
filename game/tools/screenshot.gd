extends SceneTree
## Headless-safe screenshot harness for the Task 2 render proof.
##
## Loads the showcase scene, drives each named camera pose, waits for the
## frame to actually draw (RenderingServer.frame_post_draw), and saves one
## PNG per pose. It is run WINDOWED (not --headless): --headless swaps in a
## dummy renderer with no framebuffer, so get_texture().get_image() returns an
## empty image. On CI the windowed Godot run on windows-latest draws for real.
##
## Usage:
##   godot --path game --rendering-driver opengl3 -s res://tools/screenshot.gd -- <out_dir>
## Everything after the bare `--` is passed to OS.get_cmdline_user_args().

var _out_dir: String = "screenshots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		_out_dir = args[0]
	var showcase_scene := load("res://showcase.tscn") as PackedScene
	if showcase_scene == null:
		push_error("screenshot.gd: could not load res://showcase.tscn")
		quit(2)
	var showcase := showcase_scene.instantiate() as Showcase
	if showcase == null:
		push_error("screenshot.gd: showcase did not instantiate")
		quit(2)
	root.add_child(showcase)
	# Let the scene settle: build + first frames so lighting converges.
	for i in 30:
		await process_frame
	# Render the showcase scene's first real frame before capturing.
	await RenderingServer.frame_post_draw
	var poses := showcase.pose_names()
	var saved := 0
	for pose in poses:
		if not showcase.apply_pose(pose):
			continue
		# Wait a few frames per pose so the camera and any lights settle.
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img == null or img.is_empty():
			push_error("screenshot.gd: empty image for pose " + str(pose))
			continue
		var path: String = _out_dir.rstrip("/") + "/" + pose + ".png"
		var err := img.save_png(path)
		if err != OK:
			push_error("screenshot.gd: save_png failed for " + path)
			continue
		print("SCREENSHOT_OK %s %dx%d" % [path, img.get_width(), img.get_height()])
		saved += 1
	print("SCREENSHOT_DONE saved=%d poses=%d" % [saved, poses.size()])
	quit(0 if saved > 0 else 3)
