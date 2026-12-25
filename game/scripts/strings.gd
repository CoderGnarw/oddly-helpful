extends Node
## Strings autoload: the one place player-facing text comes from (D5).
##
## The file game/strings/en.strings holds key=Text lines. Code never
## hardcodes a sentence; it asks for a key: Strings.t("job1_title").
## A missing key renders as [key] on screen instead of crashing, so a
## typo is visible in playtesting rather than fatal. Text sizes and
## languages are presentation concerns, which is why this loader exists:
## a future German file is a drop-in sibling of en.strings.

var texts: Dictionary = {}
const PATH := "res://strings/en.strings"


func _ready() -> void:
	_load_file(PATH)


func _load_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		push_warning("Strings file missing: " + path)
		return
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for raw_line in lines:
		var line := raw_line.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var eq := line.find("=")
		if eq <= 0:
			continue
		var key := line.substr(0, eq).strip_edges()
		var value := line.substr(eq + 1).strip_edges()
		# Authors write \n in the file to keep one sentence on one line.
		value = value.replace("\\n", "\n")
		texts[key] = value


func t(key: String, subs = null) -> String:
	var text := str(texts.get(key, "[%s]" % key))
	if subs is Dictionary:
		for sub_key in (subs as Dictionary).keys():
			text = text.replace("{" + str(sub_key) + "}", str(subs[sub_key]))
	return text


func has_key(key: String) -> bool:
	return texts.has(key)
