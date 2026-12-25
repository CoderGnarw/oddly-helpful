extends Node
## AudioFx autoload: layered foley and music playback (A6).
##
## Every holdable names a material (wood, metal, fabric, plush) and must
## have pickup and putdown sounds for it, or the object does not ship.
## Sounds are pooled players so overlapping knocks never cut each other
## off. Volumes come from the options menu via apply_volumes(); the bus
## layout stays the engine default, which keeps this file beginner-proof.

const SFX_NAMES: Array = [
	"wood_pickup", "wood_putdown",
	"metal_pickup", "metal_putdown",
	"fabric_pickup", "fabric_putdown",
	"plush_pickup", "plush_putdown",
	"tool_mallet", "tool_wrench", "tool_tape", "tool_spray", "tool_wipe",
	"repair_tick", "repair_done", "success_sting",
	"ui_click", "ui_open",
]

var streams: Dictionary = {}
var players: Array = []
var next_player: int = 0
var music_player: AudioStreamPlayer

var master_vol: float = 1.0
var music_vol: float = 0.7
var sfx_vol: float = 1.0


func _ready() -> void:
	for i in range(10):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		players.append(player)
	for sound_name in SFX_NAMES:
		var path := "res://assets/audio/%s.wav" % sound_name
		if ResourceLoader.exists(path):
			streams[sound_name] = load(path)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	add_child(music_player)
	var music_path := "res://assets/audio/music_loop.wav"
	if ResourceLoader.exists(music_path):
		var stream = load(music_path) as AudioStreamWAV
		if stream != null:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = int(stream.get_length() * float(stream.mix_rate))
			music_player.stream = stream
	apply_volumes()


func apply_volumes() -> void:
	if music_player != null:
		music_player.volume_db = _to_db(master_vol * music_vol)


func play(sound_name: String, vol: float = 1.0, pitch: float = 1.0) -> void:
	if not streams.has(sound_name) or players.is_empty():
		return
	var player: AudioStreamPlayer = players[next_player]
	next_player = (next_player + 1) % players.size()
	player.stream = streams[sound_name]
	player.volume_db = _to_db(master_vol * sfx_vol * vol)
	player.pitch_scale = pitch * randf_range(0.96, 1.04)
	player.play()


func play_material(material_name: String, kind: String, vol: float = 1.0) -> void:
	play(material_name + "_" + kind, vol)


func play_tool_sound(tool_id: String) -> void:
	match tool_id:
		"mallet":
			play("tool_mallet")
		"wrench", "screwdriver", "mystery_wrench":
			play("tool_wrench")
		"duct_tape":
			play("tool_tape")
		"spray":
			play("tool_spray")
		"cloth":
			play("tool_wipe")
		_:
			play("ui_click", 0.6)


func start_music() -> void:
	if music_player != null and music_player.stream != null and not music_player.playing:
		music_player.play()


func _to_db(linear: float) -> float:
	return linear_to_db(maxf(0.001, linear))
