extends CanvasLayer
## HUD: notebook-and-corkboard interface built in code (A9).
##
## Every panel is a friendly paper object, never a software dashboard:
## prompt line, repair progress ring (a paper bar, honestly labelled),
## dialogue box with portrait medallion, notebook, job card, catalog,
## options and title screen. All sentences arrive resolved from the
## strings file via main.gd; this script only presents them.
## Non-interactive controls ignore the mouse so clicks reach the
## player's "click to grab the mouse" handling underneath.

signal new_game_pressed
signal continue_pressed
signal quit_pressed
signal save_slot_pressed(slot: String)
signal load_slot_pressed(slot: String)
signal catalog_buy_pressed(item_id: String)
signal card_accept_pressed
signal card_next_pressed
signal card_close_pressed
signal options_changed
signal rebind_changed(action: String, code: int)
signal showcase_pressed

const PAPER := Color(1.0, 0.953, 0.878, 0.96)
const PAPER_SOFT := Color(1.0, 0.953, 0.878, 0.88)
const INK := Color(0.365, 0.251, 0.216, 1.0)
const TERRA := Color(0.878, 0.471, 0.337, 1.0)
const SAGE := Color(0.616, 0.745, 0.612, 1.0)
const HONEY := Color(1.0, 0.851, 0.627, 1.0)

var prompt_panel: PanelContainer
var prompt_label: Label
var progress_panel: PanelContainer
var progress_label: Label
var progress_bar: ProgressBar
var dialogue_panel: PanelContainer
var dialogue_name: Label
var dialogue_text: Label
var portrait_label: Label
var toast_label: Label
var subtitle_label: Label
var objective_label: Label
var objective_panel: PanelContainer
var backpack_label: Label
var backpack_panel: PanelContainer
var tool_label: Label
var tool_panel: PanelContainer

var title_panel: ColorRect
var title_version_label: Label
var showcase_button_ref: Control
var notebook_panel: PanelContainer
var notebook_body: Label
var notebook_hints: Label
var card_panel: PanelContainer
var card_title: Label
var card_body: Label
var card_next_button: Button
var catalog_panel: PanelContainer
var catalog_entries: VBoxContainer
var catalog_status: Label
var crash_panel: PanelContainer
var options_panel: PanelContainer

var opt_master: HSlider
var opt_music: HSlider
var opt_sfx: HSlider
var opt_fov: HSlider
var opt_text: HSlider
var opt_bob: CheckBox
var opt_smooth: CheckBox
var opt_subtitles: CheckBox
var opt_free_rotate: CheckBox
var opt_fullscreen: CheckBox
var opt_quality: OptionButton
var title_status_label: Label

var subtitles_enabled: bool = true
var rebind_codes: Dictionary = {"interact": 69, "notebook": 81, "backpack": 4194306}
var capturing_action: String = ""

var _toast_timer: float = 0.0
var _subtitle_timer: float = 0.0
var _text_controls: Array = []
var _text_base_sizes: Dictionary = {}
var _rebind_buttons: Dictionary = {}


func _ready() -> void:
	_build_game_hud()
	_build_notebook()
	_build_card()
	_build_catalog()
	_build_options()
	_build_title()
	_build_crash_dialog()
	set_game_hud_visible(false)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		toast_label.modulate.a = clampf(_toast_timer / 0.8, 0.0, 1.0)
		if _toast_timer <= 0.0:
			toast_label.visible = false
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			subtitle_label.visible = false


func _input(event: InputEvent) -> void:
	if capturing_action == "":
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		get_viewport().set_input_as_handled()
		if key_event.physical_keycode == KEY_ESCAPE:
			capturing_action = ""
			_refresh_rebind_buttons()
			return
		var action := capturing_action
		capturing_action = ""
		rebind_codes[action] = int(key_event.physical_keycode)
		_refresh_rebind_buttons()
		rebind_changed.emit(action, int(key_event.physical_keycode))


# ------------------------------------------------------------- builders

func _style(bg: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style


func _panel(parent: Node, bg: Color = PAPER) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(bg))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel


func _place(control: Control, al: float, at: float, ar: float, ab: float, l: float, t: float, r: float, b: float) -> void:
	control.anchor_left = al
	control.anchor_top = at
	control.anchor_right = ar
	control.anchor_bottom = ab
	control.offset_left = l
	control.offset_top = t
	control.offset_right = r
	control.offset_bottom = b


func _label(parent: Node, text: String, size: int, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	_register_text_control(label, size)
	return label


func _button(parent: Node, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 38)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_stylebox_override("normal", _style(Color(1.0, 0.961, 0.906, 1.0)))
	button.add_theme_stylebox_override("hover", _style(HONEY))
	button.add_theme_stylebox_override("pressed", _style(SAGE))
	parent.add_child(button)
	_register_text_control(button, 17)
	return button


func _register_text_control(control: Control, base_size: int) -> void:
	_text_controls.append(control)
	_text_base_sizes[control] = base_size


func _build_game_hud() -> void:
	objective_panel = _panel(self, PAPER_SOFT)
	_place(objective_panel, 0, 0, 0, 0, 14, 14, 400, 92)
	objective_label = _label(objective_panel, "", 16, HORIZONTAL_ALIGNMENT_LEFT, true)

	toast_label = _label(self, "", 20, HORIZONTAL_ALIGNMENT_CENTER, true)
	toast_label.add_theme_color_override("font_outline_color", PAPER)
	toast_label.add_theme_constant_override("outline_size", 6)
	_place(toast_label, 0.5, 0, 0.5, 0, -340, 18, 340, 78)
	toast_label.visible = false

	tool_panel = _panel(self, PAPER_SOFT)
	_place(tool_panel, 1, 1, 1, 1, -320, -66, -14, -14)
	tool_label = _label(tool_panel, "", 17, HORIZONTAL_ALIGNMENT_RIGHT)

	backpack_panel = _panel(self, PAPER_SOFT)
	_place(backpack_panel, 0, 1, 0, 1, 14, -166, 310, -14)
	backpack_label = _label(backpack_panel, "", 15, HORIZONTAL_ALIGNMENT_LEFT, true)

	prompt_panel = _panel(self)
	_place(prompt_panel, 0.5, 1, 0.5, 1, -330, -66, 330, -18)
	prompt_label = _label(prompt_panel, "", 18, HORIZONTAL_ALIGNMENT_CENTER)

	progress_panel = _panel(self)
	_place(progress_panel, 0.5, 1, 0.5, 1, -180, -118, 180, -70)
	var progress_box := VBoxContainer.new()
	progress_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_panel.add_child(progress_box)
	progress_label = _label(progress_box, "", 15, HORIZONTAL_ALIGNMENT_CENTER)
	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 100.0
	progress_bar.value = 0.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(280, 16)
	progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_bar.add_theme_stylebox_override("background", _style(Color(0.92, 0.87, 0.76, 1.0)))
	progress_bar.add_theme_stylebox_override("fill", _style(TERRA))
	progress_box.add_child(progress_bar)
	progress_panel.visible = false

	subtitle_label = _label(self, "", 16, HORIZONTAL_ALIGNMENT_CENTER, true)
	subtitle_label.add_theme_color_override("font_color", PAPER)
	subtitle_label.add_theme_color_override("font_outline_color", INK)
	subtitle_label.add_theme_constant_override("outline_size", 5)
	_place(subtitle_label, 0.5, 1, 0.5, 1, -320, -196, 320, -158)
	subtitle_label.visible = false

	dialogue_panel = _panel(self)
	_place(dialogue_panel, 0.5, 1, 0.5, 1, -380, -178, 380, -84)
	var dialogue_row := HBoxContainer.new()
	dialogue_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_row.add_theme_constant_override("separation", 12)
	dialogue_panel.add_child(dialogue_row)
	var portrait_panel := _panel(dialogue_row, HONEY)
	portrait_panel.custom_minimum_size = Vector2(66, 66)
	portrait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_label = _label(portrait_panel, "H", 30, HORIZONTAL_ALIGNMENT_CENTER)
	portrait_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var dialogue_col := VBoxContainer.new()
	dialogue_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_row.add_child(dialogue_col)
	dialogue_name = _label(dialogue_col, "", 16)
	dialogue_text = _label(dialogue_col, "", 18, HORIZONTAL_ALIGNMENT_LEFT, true)
	dialogue_panel.visible = false


func _build_notebook() -> void:
	notebook_panel = _panel(self)
	notebook_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(notebook_panel, 0.5, 0.5, 0.5, 0.5, -290, -250, 290, 250)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	notebook_panel.add_child(box)
	_label(box, Strings.t("notebook_title"), 26, HORIZONTAL_ALIGNMENT_CENTER)
	notebook_body = _label(box, "", 16, HORIZONTAL_ALIGNMENT_LEFT, true)
	_label(box, Strings.t("notebook_hints_title"), 19)
	notebook_hints = _label(box, "", 16, HORIZONTAL_ALIGNMENT_LEFT, true)
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	box.add_child(save_row)
	for i in range(1, 4):
		var slot_button := _button(save_row, Strings.t("title_save_slot", {"n": i}))
		slot_button.pressed.connect(_emit_save_slot.bind("slot%d" % i))
	var close_button := _button(box, Strings.t("opt_close"))
	close_button.pressed.connect(func() -> void: hide_notebook())
	notebook_panel.visible = false


func _build_card() -> void:
	card_panel = _panel(self)
	card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(card_panel, 0.5, 0.5, 0.5, 0.5, -350, -250, 350, 250)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card_panel.add_child(box)
	card_title = _label(box, "", 28, HORIZONTAL_ALIGNMENT_CENTER)
	card_body = _label(box, "", 17, HORIZONTAL_ALIGNMENT_LEFT, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var accept_button := _button(row, Strings.t("job_card_accept_hint"))
	accept_button.pressed.connect(func() -> void: card_accept_pressed.emit())
	card_next_button = _button(row, Strings.t("job_card_next"))
	card_next_button.pressed.connect(func() -> void: card_next_pressed.emit())
	var close_button := _button(row, Strings.t("job_card_close"))
	close_button.pressed.connect(func() -> void: card_close_pressed.emit())
	card_panel.visible = false


func _build_catalog() -> void:
	catalog_panel = _panel(self)
	catalog_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(catalog_panel, 0.5, 0.5, 0.5, 0.5, -320, -270, 320, 270)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	catalog_panel.add_child(box)
	_label(box, Strings.t("catalog_title"), 26, HORIZONTAL_ALIGNMENT_CENTER)
	_label(box, Strings.t("catalog_hint"), 14, HORIZONTAL_ALIGNMENT_CENTER, true)
	catalog_entries = VBoxContainer.new()
	catalog_entries.add_theme_constant_override("separation", 6)
	box.add_child(catalog_entries)
	catalog_status = _label(box, "", 15, HORIZONTAL_ALIGNMENT_CENTER, true)
	var close_button := _button(box, Strings.t("opt_close"))
	close_button.pressed.connect(func() -> void: hide_catalog())
	catalog_panel.visible = false


func _build_options() -> void:
	options_panel = _panel(self)
	options_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(options_panel, 0.5, 0.5, 0.5, 0.5, -310, -290, 310, 290)
	var scroll := ScrollContainer.new()
	options_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 9)
	scroll.add_child(box)
	_label(box, Strings.t("options_title"), 26, HORIZONTAL_ALIGNMENT_CENTER)
	opt_master = _slider_row(box, "opt_master", 0.0, 1.0, 0.05)
	opt_music = _slider_row(box, "opt_music", 0.0, 1.0, 0.05)
	opt_sfx = _slider_row(box, "opt_sfx", 0.0, 1.0, 0.05)
	opt_fov = _slider_row(box, "opt_fov", 60.0, 110.0, 1.0)
	opt_text = _slider_row(box, "opt_text_size", 80.0, 160.0, 5.0)
	opt_bob = _check_row(box, "opt_bob")
	opt_smooth = _check_row(box, "opt_smooth")
	opt_subtitles = _check_row(box, "opt_subtitles")
	opt_free_rotate = _check_row(box, "opt_free_rotate")
	opt_fullscreen = _check_row(box, "opt_fullscreen")
	var quality_row := HBoxContainer.new()
	box.add_child(quality_row)
	_label(quality_row, Strings.t("opt_quality"), 16)
	opt_quality = OptionButton.new()
	opt_quality.add_item(Strings.t("opt_quality_low"))
	opt_quality.add_item(Strings.t("opt_quality_medium"))
	opt_quality.add_item(Strings.t("opt_quality_high"))
	opt_quality.selected = 1
	quality_row.add_child(opt_quality)
	for action_key in ["interact", "notebook", "backpack"]:
		var row := HBoxContainer.new()
		box.add_child(row)
		_label(row, Strings.t("opt_rebind_" + action_key), 16)
		var button := _button(row, OS.get_keycode_string(int(rebind_codes[action_key])))
		button.pressed.connect(_start_capture.bind(action_key))
		_rebind_buttons[action_key] = button
	var close_button := _button(box, Strings.t("opt_close"))
	close_button.pressed.connect(func() -> void: hide_options())
	for slider in [opt_master, opt_music, opt_sfx, opt_fov, opt_text]:
		(slider as HSlider).value_changed.connect(func(_v: float) -> void: options_changed.emit())
	for check in [opt_bob, opt_smooth, opt_subtitles, opt_free_rotate, opt_fullscreen]:
		(check as CheckBox).toggled.connect(func(_on: bool) -> void: options_changed.emit())
	opt_quality.item_selected.connect(func(_i: int) -> void: options_changed.emit())
	options_panel.visible = false


func _slider_row(parent: Node, label_key: String, min_v: float, max_v: float, step: float) -> HSlider:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := _label(row, Strings.t(label_key), 16)
	label.custom_minimum_size = Vector2(170, 0)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.custom_minimum_size = Vector2(220, 28)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	return slider


func _check_row(parent: Node, label_key: String) -> CheckBox:
	var check := CheckBox.new()
	check.text = Strings.t(label_key)
	check.add_theme_font_size_override("font_size", 16)
	check.add_theme_color_override("font_color", INK)
	parent.add_child(check)
	_register_text_control(check, 16)
	return check


func _build_title() -> void:
	title_panel = ColorRect.new()
	title_panel.color = Color(1.0, 0.953, 0.878, 0.9)
	title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(title_panel)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_panel.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	_label(box, Strings.t("app_title"), 54, HORIZONTAL_ALIGNMENT_CENTER)
	_label(box, Strings.t("app_subtitle"), 21, HORIZONTAL_ALIGNMENT_CENTER)
	title_version_label = _label(box, "", 15, HORIZONTAL_ALIGNMENT_CENTER)
	var new_button := _button(box, Strings.t("title_new_game"))
	new_button.pressed.connect(func() -> void: new_game_pressed.emit())
	var continue_button := _button(box, Strings.t("title_continue"))
	continue_button.pressed.connect(func() -> void: continue_pressed.emit())
	var save_row := HBoxContainer.new()
	save_row.alignment = BoxContainer.ALIGNMENT_CENTER
	save_row.add_theme_constant_override("separation", 8)
	box.add_child(save_row)
	for i in range(1, 4):
		var slot_button := _button(save_row, Strings.t("title_load_slot", {"n": i}))
		slot_button.pressed.connect(_emit_load_slot.bind("slot%d" % i))
	var quit_button := _button(box, Strings.t("title_quit"))
	quit_button.pressed.connect(func() -> void: quit_pressed.emit())
	var showcase_button := _button(box, Strings.t("showcase_button"))
	showcase_button.pressed.connect(func() -> void: showcase_pressed.emit())
	showcase_button_ref = showcase_button
	title_status_label = _label(box, Strings.t("title_hint"), 15, HORIZONTAL_ALIGNMENT_CENTER, true)


## Hide or show the Art Showcase proof-harness button on the title screen.
## Used by the SHOWCASE_DEBUG_ENABLED flag: once all look gates pass, the
## button is hidden from the shipped build (the scene stays for debugging).
func set_showcase_visible(visible: bool) -> void:
	if showcase_button_ref != null:
		showcase_button_ref.visible = visible


func _build_crash_dialog() -> void:
	crash_panel = _panel(self)
	crash_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(crash_panel, 0.5, 0.5, 0.5, 0.5, -300, -170, 300, 170)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	crash_panel.add_child(box)
	_label(box, Strings.t("crash_title"), 26, HORIZONTAL_ALIGNMENT_CENTER)
	_label(box, Strings.t("crash_text"), 16, HORIZONTAL_ALIGNMENT_LEFT, true)
	var close_button := _button(box, Strings.t("crash_close"))
	close_button.pressed.connect(func() -> void: crash_panel.visible = false)
	crash_panel.visible = false


# -------------------------------------------------------------- public

func set_version_text(version: String) -> void:
	title_version_label.text = Strings.t("version_text", {"version": version})


func set_game_hud_visible(on: bool) -> void:
	objective_panel.visible = on
	tool_panel.visible = on
	backpack_panel.visible = on
	if not on:
		prompt_panel.visible = false
		dialogue_panel.visible = false
		progress_panel.visible = false


func show_title() -> void:
	title_panel.visible = true
	set_game_hud_visible(false)


func hide_title() -> void:
	title_panel.visible = false
	set_game_hud_visible(true)


func is_title_visible() -> bool:
	return title_panel != null and title_panel.visible


func show_prompt(text: String) -> void:
	prompt_label.text = text
	prompt_panel.visible = not text.is_empty() and not dialogue_panel.visible


func hide_prompt() -> void:
	prompt_panel.visible = false


func set_progress(fraction: float, label_text: String) -> void:
	if fraction < 0.0:
		progress_panel.visible = false
		return
	progress_panel.visible = true
	progress_label.text = label_text
	progress_bar.value = clampf(fraction, 0.0, 1.0) * 100.0


func show_dialogue(name_text: String, body_text: String, portrait_letter: String) -> void:
	dialogue_name.text = name_text
	dialogue_text.text = body_text
	portrait_label.text = portrait_letter.left(1).to_upper()
	dialogue_panel.visible = true
	prompt_panel.visible = false


func hide_dialogue() -> void:
	dialogue_panel.visible = false


func is_dialogue_visible() -> bool:
	return dialogue_panel.visible


func show_toast(text: String) -> void:
	toast_label.text = text
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	_toast_timer = 3.4


func show_subtitle(text: String) -> void:
	if not subtitles_enabled:
		return
	subtitle_label.text = text
	subtitle_label.visible = true
	_subtitle_timer = 2.6


func set_objective(text: String) -> void:
	objective_label.text = text


func set_tool_text(text: String) -> void:
	tool_label.text = text


func set_backpack_text(text: String) -> void:
	backpack_label.text = text


func show_notebook(body_text: String, hints_text: String) -> void:
	notebook_body.text = body_text
	notebook_hints.text = hints_text
	notebook_panel.visible = true


func hide_notebook() -> void:
	notebook_panel.visible = false


func is_notebook_visible() -> bool:
	return notebook_panel.visible


func show_card(title: String, body: String, show_next: bool) -> void:
	card_title.text = title
	card_body.text = body
	card_next_button.visible = show_next
	card_panel.visible = true


func hide_card() -> void:
	card_panel.visible = false


func is_card_visible() -> bool:
	return card_panel.visible


func set_catalog(entries: Array, status_text: String) -> void:
	for child in catalog_entries.get_children():
		catalog_entries.remove_child(child)
		child.queue_free()
	for entry in entries:
		if entry is Dictionary:
			var button := _button(catalog_entries, str(entry.get("label", "")))
			button.disabled = bool(entry.get("disabled", false))
			button.pressed.connect(_emit_catalog_buy.bind(str(entry.get("id", ""))))
	catalog_status.text = status_text
	catalog_panel.visible = true


func hide_catalog() -> void:
	catalog_panel.visible = false


func is_catalog_visible() -> bool:
	return catalog_panel.visible


func show_options() -> void:
	options_panel.visible = true


func hide_options() -> void:
	capturing_action = ""
	_refresh_rebind_buttons()
	options_panel.visible = false


func is_options_visible() -> bool:
	return options_panel.visible


func show_crash_dialog() -> void:
	crash_panel.visible = true


func hide_crash_dialog() -> void:
	crash_panel.visible = false


func any_modal_visible() -> bool:
	return (title_panel != null and title_panel.visible) or notebook_panel.visible \
		or card_panel.visible or catalog_panel.visible or options_panel.visible \
		or crash_panel.visible


func set_option_values(values: Dictionary) -> void:
	opt_master.value = float(values.get("master_vol", 1.0))
	opt_music.value = float(values.get("music_vol", 0.7))
	opt_sfx.value = float(values.get("sfx_vol", 1.0))
	opt_fov.value = float(values.get("fov", 75.0))
	opt_text.value = float(values.get("text_percent", 100.0))
	opt_bob.button_pressed = bool(values.get("bob", true))
	opt_smooth.button_pressed = bool(values.get("smoothing", true))
	opt_subtitles.button_pressed = bool(values.get("subtitles", true))
	opt_free_rotate.button_pressed = bool(values.get("free_rotate", false))
	opt_fullscreen.button_pressed = bool(values.get("fullscreen", false))
	opt_quality.selected = clampi(int(values.get("quality", 1)), 0, 2)
	subtitles_enabled = opt_subtitles.button_pressed
	for action_key in rebind_codes.keys():
		if values.has("key_" + action_key):
			rebind_codes[action_key] = int(values["key_" + action_key])
	_refresh_rebind_buttons()


func get_option_values() -> Dictionary:
	return {
		"master_vol": opt_master.value,
		"music_vol": opt_music.value,
		"sfx_vol": opt_sfx.value,
		"fov": opt_fov.value,
		"text_percent": opt_text.value,
		"bob": opt_bob.button_pressed,
		"smoothing": opt_smooth.button_pressed,
		"subtitles": opt_subtitles.button_pressed,
		"free_rotate": opt_free_rotate.button_pressed,
		"fullscreen": opt_fullscreen.button_pressed,
		"quality": opt_quality.selected,
		"key_interact": int(rebind_codes.get("interact", 69)),
		"key_notebook": int(rebind_codes.get("notebook", 81)),
		"key_backpack": int(rebind_codes.get("backpack", 4194306)),
	}


func apply_text_scale(factor: float) -> void:
	for control in _text_controls:
		if control is Label or control is Button or control is CheckBox:
			var base := int(_text_base_sizes.get(control, 16))
			(control as Control).add_theme_font_size_override(
				"font_size", maxi(8, int(round(float(base) * factor)))
			)


func _start_capture(action: String) -> void:
	capturing_action = action
	_refresh_rebind_buttons()


func _refresh_rebind_buttons() -> void:
	for action_key in _rebind_buttons.keys():
		var button: Button = _rebind_buttons[action_key]
		if action_key == capturing_action:
			button.text = Strings.t("opt_press_key")
		else:
			button.text = OS.get_keycode_string(int(rebind_codes.get(action_key, 69)))


func set_title_status(text: String) -> void:
	if title_status_label != null:
		title_status_label.text = text


func _emit_save_slot(slot: String) -> void:
	save_slot_pressed.emit(slot)


func _emit_load_slot(slot: String) -> void:
	load_slot_pressed.emit(slot)


func _emit_catalog_buy(item_id: String) -> void:
	catalog_buy_pressed.emit(item_id)
