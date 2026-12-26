extends CanvasLayer
class_name GameHUD

signal start_game_pressed(vehicle_idx: int)
signal vehicle_selected(vehicle_idx: int)
signal time_toggle_pressed
signal camera_toggle_pressed
signal sound_toggle_pressed
signal teleport_requested(pos: Vector3, rot_y: float, label: String)
signal waypoint_requested(pos: Vector3, label: String)
signal waypoint_cleared
signal interact_pressed
signal jump_pressed

# Live multi-touch + keyboard control outputs read by Main.gd
var throttle: float = 0.0
var brake_val: float = 0.0
var steer_val: float = 0.0
var handbrake: bool = false
var boost: bool = false
var horn: bool = false
var pedestrian_mode: bool = false
var foot_move: Vector2 = Vector2.ZERO
var foot_sprint: bool = false
var foot_sprint_touch: bool = false
var look_delta: float = 0.0
var _look_finger: int = -1
var _look_last_x: float = 0.0

# Multi-touch finger assignment map: finger_index -> action_name
var _finger_actions: Dictionary = {}
var _wheel_finger: int = -1
var _wheel_steer: float = 0.0
var _wheel_angle_rad: float = 0.0
var _wheel_prev_ang: float = 0.0
var _steer_mode_wheel: bool = true

const MAX_WHEEL_RAD: float = 4.18879 # 240 degrees each way

var _map_data: Dictionary = {}
var _selected_splash_idx: int = 0

# UI references
var minimap: MinimapControl
var full_map: MinimapControl
var lbl_street: Label
var lbl_area: Label
var lbl_speed: Label
var lbl_gear: Label
var lbl_wp: Label
var lbl_toast: Label
var rpm_bar: ColorRect
var turbo_bar: ColorRect
var btn_time: Button
var btn_sound: Button
var btn_steer_mode: Button

var wheel_panel: Control
var wheel_sprite: TextureRect
var arrows_box: HBoxContainer
var ctrl_left: PanelContainer
var ctrl_right: PanelContainer
var ctrl_gas: PanelContainer
var ctrl_brake: PanelContainer
var ctrl_drift: PanelContainer
var ctrl_boost: PanelContainer
var ctrl_horn: PanelContainer
var foot_up: PanelContainer
var foot_down: PanelContainer
var foot_left: PanelContainer
var foot_right: PanelContainer
var foot_controls: Control
var foot_action_controls: Control
var btn_interact: Button
var btn_jump: Button
var btn_sprint: Button

var splash_panel: ColorRect
var garage_panel: ColorRect
var map_panel: ColorRect
var photos_panel: ColorRect
var _ui_theme: Theme
var _toast_timer: float = 0.0

func setup_hud(map_data: Dictionary) -> void:
	_map_data = map_data
	var font_path := "res://assets/fonts/Cairo-Bold.ttf"
	if ResourceLoader.exists(font_path):
		var cairo_font := ResourceLoader.load(font_path) as Font
		if cairo_font != null:
			_ui_theme = Theme.new()
			_ui_theme.default_font = cairo_font
	_build_top_hud()
	_build_touch_controls()
	_build_foot_controls()
	_build_toast()
	_build_garage_modal()
	_build_map_modal()
	_build_splash()
	_build_photo_gallery()


func _apply_ui_theme(control: Control) -> void:
	if _ui_theme != null:
		control.theme = _ui_theme

func _make_panel_style(bg: Color, border_col: Color = Color(1, 1, 1, 0.18), radius: int = 12, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _make_btn(text: String, bg: Color, min_sz: Vector2, font_sz: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _make_panel_style(bg, Color(1, 1, 1, 0.22), 10, 1))
	b.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.12), Color(0.98, 0.75, 0.14), 10, 2))
	b.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.15), Color(0.98, 0.75, 0.14), 10, 2))
	return b

func _make_touch_pad(title: String, bg: Color, border_col: Color, sz: Vector2, font_sz: int = 18) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = sz
	pc.add_theme_stylebox_override("panel", _make_panel_style(bg, border_col, 16, 2))
	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	pc.add_child(lbl)
	return pc

func _build_top_hud() -> void:
	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_apply_ui_theme(root)
	root.add_theme_constant_override("margin_left", 18)
	root.add_theme_constant_override("margin_right", 18)
	root.add_theme_constant_override("margin_top", 12)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hbox)

	# LEFT SIDE: Toolbar + Speedometer neatly stacked vertically (ZERO overlap!)
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 8)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(left_col)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 6)
	left_col.add_child(toolbar)

	var btn_car := _make_btn("السيارات", Color(0.76, 0.44, 0.05, 0.90), Vector2(88, 42), 15)
	btn_car.pressed.connect(func(): _open_modal(garage_panel))
	toolbar.add_child(btn_car)

	var btn_map := _make_btn("الخريطة", Color(0.08, 0.13, 0.22, 0.85), Vector2(80, 42), 15)
	btn_map.pressed.connect(_open_full_map)
	toolbar.add_child(btn_map)

	btn_time = _make_btn("نهار", Color(0.08, 0.13, 0.22, 0.85), Vector2(64, 42), 15)
	btn_time.pressed.connect(func(): time_toggle_pressed.emit())
	toolbar.add_child(btn_time)

	var btn_cam := _make_btn("كاميرا", Color(0.08, 0.13, 0.22, 0.85), Vector2(68, 42), 15)
	btn_cam.pressed.connect(func(): camera_toggle_pressed.emit())
	toolbar.add_child(btn_cam)

	btn_sound = _make_btn("صوت", Color(0.08, 0.13, 0.22, 0.85), Vector2(58, 42), 15)
	btn_sound.pressed.connect(func(): sound_toggle_pressed.emit())
	toolbar.add_child(btn_sound)

	# Speedometer card right under toolbar
	var speed_panel := PanelContainer.new()
	speed_panel.custom_minimum_size = Vector2(165, 68)
	speed_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	speed_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.16, 0.82), Color(1, 1, 1, 0.16), 12, 1))
	left_col.add_child(speed_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	speed_panel.add_child(sv)

	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	sv.add_child(sh)

	lbl_speed = Label.new()
	lbl_speed.text = "0"
	lbl_speed.add_theme_font_size_override("font_size", 28)
	lbl_speed.add_theme_color_override("font_color", Color.WHITE)
	sh.add_child(lbl_speed)

	var unit_lbl := Label.new()
	unit_lbl.text = "كم/س"
	unit_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	unit_lbl.add_theme_font_size_override("font_size", 13)
	unit_lbl.add_theme_color_override("font_color", Color(0.8, 0.84, 0.9))
	sh.add_child(unit_lbl)

	var spc := Control.new()
	spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(spc)

	lbl_gear = Label.new()
	lbl_gear.text = "N"
	lbl_gear.add_theme_font_size_override("font_size", 20)
	lbl_gear.add_theme_color_override("font_color", Color(0.98, 0.75, 0.14))
	sh.add_child(lbl_gear)

	var rpm_bg := ColorRect.new()
	rpm_bg.custom_minimum_size = Vector2(140, 5)
	rpm_bg.color = Color(1, 1, 1, 0.15)
	sv.add_child(rpm_bg)
	rpm_bar = ColorRect.new()
	rpm_bar.size = Vector2(28, 5)
	rpm_bar.color = Color(0.22, 0.78, 0.96)
	rpm_bg.add_child(rpm_bar)

	var t_bg := ColorRect.new()
	t_bg.custom_minimum_size = Vector2(140, 5)
	t_bg.color = Color(1, 1, 1, 0.15)
	sv.add_child(t_bg)
	turbo_bar = ColorRect.new()
	turbo_bar.size = Vector2(140, 5)
	turbo_bar.color = Color(0.96, 0.62, 0.08)
	t_bg.add_child(turbo_bar)

	# CENTER: Street Name & District GTA Banner
	var center_box := VBoxContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(center_box)

	var loc_panel := PanelContainer.new()
	loc_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	loc_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.16, 0.80), Color(0.96, 0.62, 0.08, 0.85), 12, 2))
	center_box.add_child(loc_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 1)
	loc_panel.add_child(lv)

	lbl_street = Label.new()
	lbl_street.text = "شارع الزبيري"
	lbl_street.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_street.add_theme_font_size_override("font_size", 18)
	lbl_street.add_theme_color_override("font_color", Color.WHITE)
	lv.add_child(lbl_street)

	lbl_area = Label.new()
	lbl_area.text = "قرب ميدان التحرير • وسط صنعاء"
	lbl_area.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_area.add_theme_font_size_override("font_size", 12)
	lbl_area.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
	lv.add_child(lbl_area)

	lbl_wp = Label.new()
	lbl_wp.visible = false
	lbl_wp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_wp.add_theme_font_size_override("font_size", 12)
	lbl_wp.add_theme_color_override("font_color", Color(0.98, 0.78, 0.16))
	lv.add_child(lbl_wp)

	# RIGHT SIDE: Satellite GTA Minimap Radar (clickable to open Full Map!)
	var map_btn_wrap := PanelContainer.new()
	map_btn_wrap.custom_minimum_size = Vector2(146, 146)
	map_btn_wrap.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.14), Color(0.96, 0.62, 0.08), 14, 2))
	hbox.add_child(map_btn_wrap)

	minimap = MinimapControl.new()
	minimap.custom_minimum_size = Vector2(138, 138)
	minimap.setup(_map_data, false)
	map_btn_wrap.add_child(minimap)

	var radar_tap := Button.new()
	radar_tap.flat = true
	radar_tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	radar_tap.pressed.connect(_open_full_map)
	minimap.add_child(radar_tap)

func _build_touch_controls() -> void:
	# Bottom Left: Large Realistic Interactive Steering Wheel (264x264!) + switch to Arrows
	var left_anchor := VBoxContainer.new()
	left_anchor.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_apply_ui_theme(left_anchor)
	left_anchor.offset_left = 20
	left_anchor.offset_bottom = -14
	left_anchor.offset_top = -325
	left_anchor.offset_right = 310
	left_anchor.alignment = BoxContainer.ALIGNMENT_END
	left_anchor.add_theme_constant_override("separation", 6)
	add_child(left_anchor)

	btn_steer_mode = _make_btn("تبديل: أسهم", Color(0.08, 0.13, 0.22, 0.72), Vector2(104, 30), 13)
	btn_steer_mode.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn_steer_mode.pressed.connect(_toggle_steer_mode)
	left_anchor.add_child(btn_steer_mode)

	wheel_panel = Control.new()
	wheel_panel.custom_minimum_size = Vector2(264, 264)
	wheel_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_anchor.add_child(wheel_panel)

	wheel_sprite = TextureRect.new()
	wheel_sprite.texture = load("res://assets/textures/steering_wheel.png")
	wheel_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wheel_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wheel_sprite.size = Vector2(264, 264)
	wheel_sprite.pivot_offset = Vector2(132, 132)
	wheel_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_panel.add_child(wheel_sprite)

	arrows_box = HBoxContainer.new()
	arrows_box.visible = false
	arrows_box.add_theme_constant_override("separation", 12)
	left_anchor.add_child(arrows_box)

	ctrl_left = _make_touch_pad("◀", Color(0.08, 0.13, 0.22, 0.72), Color(1, 1, 1, 0.28), Vector2(84, 84), 28)
	ctrl_right = _make_touch_pad("▶", Color(0.08, 0.13, 0.22, 0.72), Color(1, 1, 1, 0.28), Vector2(84, 84), 28)
	arrows_box.add_child(ctrl_left)
	arrows_box.add_child(ctrl_right)

	# Bottom Right: Auxiliary row (Horn, Turbo, Drift) + Realistic Pedals (Brake/R, Gas)
	var right_anchor := VBoxContainer.new()
	right_anchor.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_apply_ui_theme(right_anchor)
	right_anchor.offset_right = -24
	right_anchor.offset_bottom = -20
	right_anchor.offset_left = -280
	right_anchor.offset_top = -230
	right_anchor.alignment = BoxContainer.ALIGNMENT_END
	right_anchor.add_theme_constant_override("separation", 10)
	add_child(right_anchor)

	var aux_row := HBoxContainer.new()
	aux_row.alignment = BoxContainer.ALIGNMENT_END
	aux_row.add_theme_constant_override("separation", 8)
	right_anchor.add_child(aux_row)

	ctrl_horn = _make_touch_pad("بوري", Color(0.12, 0.18, 0.28, 0.75), Color(1, 1, 1, 0.25), Vector2(66, 46), 14)
	ctrl_boost = _make_touch_pad("تيربو", Color(0.82, 0.44, 0.04, 0.78), Color(0.98, 0.78, 0.18, 0.8), Vector2(74, 46), 14)
	ctrl_drift = _make_touch_pad("جلنط", Color(0.04, 0.46, 0.72, 0.78), Color(0.35, 0.78, 0.98, 0.8), Vector2(74, 46), 14)
	aux_row.add_child(ctrl_horn)
	aux_row.add_child(ctrl_boost)
	aux_row.add_child(ctrl_drift)

	var pedal_row := HBoxContainer.new()
	pedal_row.alignment = BoxContainer.ALIGNMENT_END
	pedal_row.add_theme_constant_override("separation", 14)
	right_anchor.add_child(pedal_row)

	ctrl_brake = _make_touch_pad("فرامل\nR", Color(0.76, 0.16, 0.16, 0.76), Color(0.98, 0.45, 0.45, 0.8), Vector2(88, 92), 16)
	ctrl_gas = _make_touch_pad("بنزين", Color(0.06, 0.62, 0.42, 0.78), Color(0.28, 0.90, 0.66, 0.85), Vector2(84, 128), 18)
	pedal_row.add_child(ctrl_brake)
	pedal_row.add_child(ctrl_gas)


func _build_foot_controls() -> void:
	foot_controls = VBoxContainer.new()
	foot_controls.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot_controls.offset_left = 22
	foot_controls.offset_bottom = -18
	foot_controls.offset_top = -218
	foot_controls.offset_right = 232
	foot_controls.alignment = BoxContainer.ALIGNMENT_END
	foot_controls.add_theme_constant_override("separation", 4)
	add_child(foot_controls)

	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	foot_controls.add_child(top_row)
	var top_spacer := Control.new()
	top_spacer.custom_minimum_size.x = 68
	top_row.add_child(top_spacer)
	foot_up = _make_touch_pad("▲", Color(0.08, 0.16, 0.25, 0.82), Color(0.38, 0.68, 0.88, 0.8), Vector2(68, 62), 24)
	top_row.add_child(foot_up)

	var middle_row := HBoxContainer.new()
	middle_row.alignment = BoxContainer.ALIGNMENT_CENTER
	middle_row.add_theme_constant_override("separation", 4)
	foot_controls.add_child(middle_row)
	foot_left = _make_touch_pad("◀", Color(0.08, 0.16, 0.25, 0.82), Color(0.38, 0.68, 0.88, 0.8), Vector2(68, 62), 24)
	foot_right = _make_touch_pad("▶", Color(0.08, 0.16, 0.25, 0.82), Color(0.38, 0.68, 0.88, 0.8), Vector2(68, 62), 24)
	middle_row.add_child(foot_left)
	middle_row.add_child(foot_right)

	var bottom_row := HBoxContainer.new()
	bottom_row.alignment = BoxContainer.ALIGNMENT_CENTER
	foot_controls.add_child(bottom_row)
	var bottom_spacer := Control.new()
	bottom_spacer.custom_minimum_size.x = 68
	bottom_row.add_child(bottom_spacer)
	foot_down = _make_touch_pad("▼", Color(0.08, 0.16, 0.25, 0.82), Color(0.38, 0.68, 0.88, 0.8), Vector2(68, 62), 24)
	bottom_row.add_child(foot_down)

	foot_action_controls = HBoxContainer.new()
	foot_action_controls.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	foot_action_controls.offset_right = -22
	foot_action_controls.offset_bottom = -24
	foot_action_controls.offset_left = -400
	foot_action_controls.offset_top = -100
	foot_action_controls.alignment = BoxContainer.ALIGNMENT_END
	foot_action_controls.add_theme_constant_override("separation", 10)
	add_child(foot_action_controls)
	btn_jump = _make_btn("قفز", Color(0.10, 0.32, 0.55, 0.9), Vector2(84, 62), 17)
	btn_jump.pressed.connect(func(): jump_pressed.emit())
	foot_action_controls.add_child(btn_jump)
	btn_sprint = _make_btn("ركض", Color(0.12, 0.30, 0.22, 0.92), Vector2(84, 62), 16)
	btn_sprint.button_down.connect(func(): foot_sprint_touch = true)
	btn_sprint.button_up.connect(func(): foot_sprint_touch = false)
	foot_action_controls.add_child(btn_sprint)
	btn_interact = _make_btn("اركب السيارة", Color(0.82, 0.48, 0.06, 0.94), Vector2(148, 62), 16)
	btn_interact.pressed.connect(func(): interact_pressed.emit())
	foot_action_controls.add_child(btn_interact)
	foot_controls.visible = false
	foot_action_controls.visible = false

func set_pedestrian_mode(enabled: bool) -> void:
	pedestrian_mode = enabled
	wheel_panel.visible = not enabled and _steer_mode_wheel
	arrows_box.visible = not enabled and not _steer_mode_wheel
	btn_steer_mode.visible = not enabled
	ctrl_gas.get_parent().get_parent().visible = not enabled
	foot_controls.visible = enabled
	foot_action_controls.visible = true
	btn_jump.visible = enabled
	btn_sprint.visible = enabled
	foot_sprint_touch = false
	look_delta = 0.0
	_look_finger = -1
	_clear_all_touches()
	throttle = 0.0
	brake_val = 0.0
	steer_val = 0.0
	foot_move = Vector2.ZERO
	set_interaction_hint(true)

func set_interaction_hint(can_enter: bool) -> void:
	if btn_interact != null:
		if pedestrian_mode:
			btn_interact.text = "اركب السيارة" if can_enter else "اقترب من السيارة"
			btn_interact.disabled = not can_enter
		else:
			btn_interact.text = "انزل من السيارة"
			btn_interact.disabled = false

func _toggle_steer_mode() -> void:
	_steer_mode_wheel = not _steer_mode_wheel
	wheel_panel.visible = _steer_mode_wheel
	arrows_box.visible = not _steer_mode_wheel
	btn_steer_mode.text = "تبديل: أسهم" if _steer_mode_wheel else "تبديل: دركسون"
	_wheel_finger = -1
	_wheel_steer = 0.0
	_wheel_angle_rad = 0.0

func _build_toast() -> void:
	lbl_toast = Label.new()
	_apply_ui_theme(lbl_toast)
	lbl_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lbl_toast.offset_top = -62
	lbl_toast.offset_bottom = -24
	lbl_toast.offset_left = -220
	lbl_toast.offset_right = 220
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_toast.add_theme_font_size_override("font_size", 16)
	lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.95, 0.76))
	lbl_toast.add_theme_stylebox_override("normal", _make_panel_style(Color(0.05, 0.08, 0.15, 0.92), Color(0.96, 0.62, 0.08, 0.8), 18, 2))
	lbl_toast.visible = false
	add_child(lbl_toast)

func show_toast(msg: String) -> void:
	if lbl_toast == null:
		return
	lbl_toast.text = msg
	lbl_toast.visible = true
	_toast_timer = 2.4

func _build_garage_modal() -> void:
	garage_panel = ColorRect.new()
	garage_panel.color = Color(0.02, 0.04, 0.09, 0.82)
	garage_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_ui_theme(garage_panel)
	garage_panel.visible = false
	add_child(garage_panel)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	garage_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 380)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.16, 0.96), Color(0.96, 0.62, 0.08, 0.7), 18, 2))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	title.text = "معرض سيارات صنعاء"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	head.add_child(title)
	var close_btn := _make_btn("إغلاق", Color(0.22, 0.28, 0.38), Vector2(80, 38), 15)
	close_btn.pressed.connect(func(): garage_panel.visible = false)
	head.add_child(close_btn)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)

	for i in range(YemeniVehicle.CATALOG.size()):
		var v: Dictionary = YemeniVehicle.CATALOG[i]
		var txt := "%s\n%s\nالسرعة: %d كم/س" % [v["name"], v["tagline"], int(v["max_kmh"])]
		var b := _make_btn(txt, Color(0.12, 0.17, 0.27), Vector2(280, 118), 15)
		var idx := i
		b.pressed.connect(func():
			vehicle_selected.emit(idx)
			garage_panel.visible = false
		)
		grid.add_child(b)

func _build_map_modal() -> void:
	map_panel = ColorRect.new()
	map_panel.color = Color(0.02, 0.04, 0.09, 0.86)
	map_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_ui_theme(map_panel)
	map_panel.visible = false
	add_child(map_panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	map_panel.add_child(margin)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.16, 0.96), Color(0.96, 0.62, 0.08, 0.7), 18, 2))
	margin.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	var title := Label.new()
	title.text = "خريطة وسط صنعاء — اضغط لتحديد مسار أو اختر معلماً"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	head.add_child(title)

	var clear_btn := _make_btn("إلغاء المسار", Color(0.25, 0.20, 0.12), Vector2(100, 36), 14)
	clear_btn.pressed.connect(func(): waypoint_cleared.emit())
	head.add_child(clear_btn)

	var close_btn := _make_btn("إغلاق", Color(0.22, 0.28, 0.38), Vector2(76, 36), 14)
	close_btn.pressed.connect(func(): map_panel.visible = false)
	head.add_child(close_btn)

	var map_credit := Label.new()
	map_credit.text = "بيانات الطرق والمباني © OpenStreetMap contributors — ODbL 1.0"
	map_credit.add_theme_font_size_override("font_size", 10)
	map_credit.add_theme_color_override("font_color", Color(0.68, 0.75, 0.84))
	vb.add_child(map_credit)

	var body_h := HBoxContainer.new()
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_theme_constant_override("separation", 12)
	vb.add_child(body_h)

	full_map = MinimapControl.new()
	full_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	full_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	full_map.setup(_map_data, true)
	full_map.map_tapped.connect(func(wpos: Vector3):
		waypoint_requested.emit(wpos, "نقطة مخصصة في صنعاء")
	)
	body_h.add_child(full_map)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(310, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_child(scroll)

	var lm_list := VBoxContainer.new()
	lm_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lm_list.add_theme_constant_override("separation", 6)
	scroll.add_child(lm_list)

	for lm in _map_data.get("landmarks", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		lm_list.add_child(row)

		var nm := Label.new()
		nm.text = str(lm["n"])
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 14)
		row.add_child(nm)

		var pos := Vector3(float(lm["tx"]), 0.85, float(lm["tz"]))
		var rot := float(lm["ta"])
		var label_str := str(lm["n"])

		var b_gps := _make_btn("مسار", Color(0.08, 0.32, 0.48), Vector2(56, 32), 13)
		b_gps.pressed.connect(func():
			waypoint_requested.emit(pos, label_str)
			map_panel.visible = false
		)
		row.add_child(b_gps)

		var b_go := _make_btn("انتقال", Color(0.80, 0.48, 0.06), Vector2(60, 32), 13)
		b_go.pressed.connect(func():
			teleport_requested.emit(pos, rot, label_str)
			map_panel.visible = false
		)
		row.add_child(b_go)

func _build_splash() -> void:
	splash_panel = ColorRect.new()
	splash_panel.color = Color(0.03, 0.05, 0.10, 0.80)
	splash_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_ui_theme(splash_panel)
	add_child(splash_panel)

	# Real archive photograph of Sana'a is used as the title-screen backdrop.
	var hero_texture: Texture2D = null
	if ResourceLoader.exists("res://assets/photos/sanaa_street.jpg"):
		hero_texture = ResourceLoader.load("res://assets/photos/sanaa_street.jpg") as Texture2D
	if hero_texture != null:
		var hero := TextureRect.new()
		hero.texture = hero_texture
		hero.set_anchors_preset(Control.PRESET_FULL_RECT)
		hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hero.modulate = Color(1.0, 1.0, 1.0, 0.56)
		hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
		splash_panel.add_child(hero)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	splash_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 360)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.16, 0.95), Color(0.96, 0.62, 0.08, 0.85), 20, 2))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := Label.new()
	title.text = "صنعاء GTA 3D — عيش شوارع العاصمة"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.98, 0.78, 0.16))
	vb.add_child(title)

	var desc := Label.new()
	desc.text = "فيزياء سيارات حقيقية بنظام تعليق 4 عجلات في شوارع وسط صنعاء الحقيقية (الزبيري، التحرير، السايلة، باب اليمن)"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
	vb.add_child(desc)

	var car_row := HBoxContainer.new()
	car_row.alignment = BoxContainer.ALIGNMENT_CENTER
	car_row.add_theme_constant_override("separation", 10)
	vb.add_child(car_row)

	var car_btns: Array[Button] = []
	for i in range(YemeniVehicle.CATALOG.size()):
		var v: Dictionary = YemeniVehicle.CATALOG[i]
		var b := _make_btn("%s\n%d كم/س" % [v["name"], int(v["max_kmh"])], Color(0.14, 0.20, 0.30), Vector2(158, 92), 14)
		var idx := i
		b.pressed.connect(func():
			_selected_splash_idx = idx
			for k in range(car_btns.size()):
				var col := Color(0.75, 0.45, 0.06) if k == idx else Color(0.14, 0.20, 0.30)
				car_btns[k].add_theme_stylebox_override("normal", _make_panel_style(col, Color(0.98, 0.75, 0.14) if k == idx else Color(1,1,1,0.2), 10, 2 if k == idx else 1))
		)
		car_btns.append(b)
		car_row.add_child(b)
	# Highlight Shas default
	car_btns[0].add_theme_stylebox_override("normal", _make_panel_style(Color(0.75, 0.45, 0.06), Color(0.98, 0.75, 0.14), 10, 2))

	var photos_btn := _make_btn("شاهد صور صنعاء الحقيقية", Color(0.10, 0.28, 0.38), Vector2(0, 42), 15)
	photos_btn.pressed.connect(func():
		photos_panel.visible = true
		_clear_all_touches()
	)
	vb.add_child(photos_btn)

	var start_btn := _make_btn("انطلق في شوارع صنعاء", Color(0.92, 0.58, 0.06), Vector2(0, 56), 20)
	start_btn.add_theme_color_override("font_color", Color(0.05, 0.07, 0.12))
	start_btn.pressed.connect(func():
		splash_panel.visible = false
		start_game_pressed.emit(_selected_splash_idx)
	)
	vb.add_child(start_btn)


func _build_photo_gallery() -> void:
	photos_panel = ColorRect.new()
	photos_panel.color = Color(0.015, 0.025, 0.055, 0.97)
	photos_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_ui_theme(photos_panel)
	photos_panel.visible = false
	add_child(photos_panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	photos_panel.add_child(margin)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.085, 0.14, 0.99), Color(0.96, 0.62, 0.08, 0.72), 18, 2))
	margin.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var header := HBoxContainer.new()
	vb.add_child(header)
	var title := Label.new()
	title.text = "صور توثيقية من صنعاء"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.98, 0.78, 0.16))
	header.add_child(title)

	var close_btn := _make_btn("إغلاق", Color(0.22, 0.28, 0.38), Vector2(76, 36), 14)
	close_btn.pressed.connect(func(): photos_panel.visible = false)
	header.add_child(close_btn)

	var intro := Label.new()
	intro.text = "صور أرشيفية حقيقية للمقارنة البصرية مع عالم اللعبة. تاريخ كل صورة واسم المصور وترخيصها موضح أسفلها."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 12)
	intro.add_theme_color_override("font_color", Color(0.78, 0.83, 0.9))
	vb.add_child(intro)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var photo_list := VBoxContainer.new()
	photo_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	photo_list.add_theme_constant_override("separation", 12)
	scroll.add_child(photo_list)

	var photo_records: Array[Dictionary] = [
		{
			"path": "res://assets/photos/sanaa_street.jpg",
			"title": "شارع وسوق من صنعاء",
			"credit": "تصوير Ferdinand Reus • 15 يناير 2009 • CC BY-SA 2.0",
		},
		{
			"path": "res://assets/photos/bab_al_yemen.jpg",
			"title": "باب اليمن — صنعاء القديمة",
			"credit": "تصوير Jialiang Gao • صورة أرشيفية من 1999 • CC BY-SA 2.5",
		},
		{
			"path": "res://assets/photos/old_city_street.jpg",
			"title": "مباني صنعاء القديمة",
			"credit": "تصوير Rod Waddington • 2 يونيو 2015 • CC BY-SA 2.0",
		},
	]

	for record in photo_records:
		var photo_card := PanelContainer.new()
		photo_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.19, 0.98), Color(1, 1, 1, 0.12), 12, 1))
		photo_list.add_child(photo_card)

		var photo_box := VBoxContainer.new()
		photo_box.add_theme_constant_override("separation", 5)
		photo_card.add_child(photo_box)

		var photo_title := Label.new()
		photo_title.text = str(record["title"])
		photo_title.add_theme_font_size_override("font_size", 16)
		photo_title.add_theme_color_override("font_color", Color.WHITE)
		photo_box.add_child(photo_title)

		var photo_path := str(record["path"])
		var photo_texture: Texture2D = null
		if ResourceLoader.exists(photo_path):
			photo_texture = ResourceLoader.load(photo_path) as Texture2D
		if photo_texture != null:
			var image_view := TextureRect.new()
			image_view.texture = photo_texture
			image_view.custom_minimum_size = Vector2(0, 176)
			image_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			image_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			image_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
			photo_box.add_child(image_view)
		else:
			var missing := Label.new()
			missing.text = "الصورة ستظهر في نسخة البناء بعد تنزيل أصول Wikimedia Commons."
			missing.custom_minimum_size = Vector2(0, 64)
			missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			missing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			missing.add_theme_color_override("font_color", Color(0.72, 0.76, 0.83))
			photo_box.add_child(missing)

		var credit := Label.new()
		credit.text = str(record["credit"])
		credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		credit.add_theme_font_size_override("font_size", 11)
		credit.add_theme_color_override("font_color", Color(0.7, 0.77, 0.86))
		photo_box.add_child(credit)

func _open_modal(panel: ColorRect) -> void:
	garage_panel.visible = false
	map_panel.visible = false
	photos_panel.visible = false
	panel.visible = true
	_clear_all_touches()

func _open_full_map() -> void:
	_open_modal(map_panel)

func _is_modal_open() -> bool:
	return splash_panel.visible or garage_panel.visible or map_panel.visible or photos_panel.visible

func _clear_all_touches() -> void:
	_finger_actions.clear()
	_wheel_finger = -1
	_wheel_steer = 0.0
	_wheel_angle_rad = 0.0

func _input(event: InputEvent) -> void:
	if _is_modal_open():
		return

	if pedestrian_mode:
		if event is InputEventScreenTouch:
			var foot_idx: int = event.index
			if event.pressed:
				var foot_pos: Vector2 = event.position
				if foot_up.get_global_rect().has_point(foot_pos):
					_finger_actions[foot_idx] = "foot_up"
				elif foot_down.get_global_rect().has_point(foot_pos):
					_finger_actions[foot_idx] = "foot_down"
				elif foot_left.get_global_rect().has_point(foot_pos):
					_finger_actions[foot_idx] = "foot_left"
				elif foot_right.get_global_rect().has_point(foot_pos):
					_finger_actions[foot_idx] = "foot_right"
				elif not foot_action_controls.get_global_rect().has_point(foot_pos) and not foot_controls.get_global_rect().has_point(foot_pos) and foot_pos.x > get_viewport().get_visible_rect().size.x * 0.42:
					_look_finger = foot_idx
					_look_last_x = foot_pos.x
			else:
				_finger_actions.erase(foot_idx)
				if foot_idx == _look_finger:
					_look_finger = -1
		elif event is InputEventScreenDrag and event.index == _look_finger:
			look_delta += event.position.x - _look_last_x
			_look_last_x = event.position.x
		return

	if event is InputEventScreenTouch:
		var idx: int = event.index
		var pos: Vector2 = event.position
		if event.pressed:
			if _steer_mode_wheel and wheel_panel.get_global_rect().grow(28.0).has_point(pos):
				_wheel_finger = idx
				var r := wheel_panel.get_global_rect()
				var center := r.position + r.size * 0.5
				_wheel_prev_ang = (pos - center).angle()
			elif (not _steer_mode_wheel) and ctrl_left.get_global_rect().has_point(pos):
				_finger_actions[idx] = "left"
			elif (not _steer_mode_wheel) and ctrl_right.get_global_rect().has_point(pos):
				_finger_actions[idx] = "right"
			elif ctrl_gas.get_global_rect().has_point(pos):
				_finger_actions[idx] = "gas"
			elif ctrl_brake.get_global_rect().has_point(pos):
				_finger_actions[idx] = "brake"
			elif ctrl_drift.get_global_rect().has_point(pos):
				_finger_actions[idx] = "drift"
			elif ctrl_boost.get_global_rect().has_point(pos):
				_finger_actions[idx] = "boost"
			elif ctrl_horn.get_global_rect().has_point(pos):
				_finger_actions[idx] = "horn"
		else:
			if idx == _wheel_finger:
				_wheel_finger = -1
				_wheel_steer = 0.0
			_finger_actions.erase(idx)

	elif event is InputEventScreenDrag:
		if event.index == _wheel_finger:
			_update_wheel_from_pos(event.position)

func _update_wheel_from_pos(pos: Vector2) -> void:
	var r := wheel_panel.get_global_rect()
	var center := r.position + r.size * 0.5
	var offset := pos - center
	if offset.length() < 18.0:
		return
	var cur_ang := offset.angle()
	var diff := wrapf(cur_ang - _wheel_prev_ang, -PI, PI)
	_wheel_prev_ang = cur_ang
	_wheel_angle_rad = clampf(_wheel_angle_rad + diff, -MAX_WHEEL_RAD, MAX_WHEEL_RAD)
	# Clockwise rotation (+rad) = Right turn (-steer); Counter-clockwise (-rad) = Left turn (+steer)
	_wheel_steer = clampf(-_wheel_angle_rad / MAX_WHEEL_RAD, -1.0, 1.0)


func consume_look_delta() -> float:
	var value := look_delta
	look_delta = 0.0
	return value

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			lbl_toast.visible = false

	if pedestrian_mode:
		var foot_vals := _finger_actions.values()
		var horizontal := (1.0 if foot_vals.has("foot_right") else 0.0) - (1.0 if foot_vals.has("foot_left") else 0.0)
		var vertical := (1.0 if foot_vals.has("foot_down") else 0.0) - (1.0 if foot_vals.has("foot_up") else 0.0)
		horizontal += (1.0 if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) else 0.0)
		vertical += (1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0)
		foot_move = Vector2(horizontal, vertical).limit_length(1.0)
		foot_sprint = foot_sprint_touch or Input.is_key_pressed(KEY_SHIFT)
		throttle = 0.0
		brake_val = 0.0
		steer_val = 0.0
		handbrake = false
		boost = false
		horn = false
		return

	# Combine Multi-Touch + Keyboard inputs smoothly
	var vals := _finger_actions.values()
	var t_gas := vals.has("gas") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var t_brk := vals.has("brake") or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var t_left := vals.has("left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var t_right := vals.has("right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	handbrake = vals.has("drift") or Input.is_key_pressed(KEY_SPACE)
	boost = vals.has("boost") or Input.is_key_pressed(KEY_SHIFT)
	horn = vals.has("horn") or Input.is_key_pressed(KEY_H)

	throttle = 1.0 if t_gas else 0.0
	brake_val = 1.0 if t_brk else 0.0

	var target_steer := 0.0
	if _wheel_finger != -1:
		target_steer = _wheel_steer
		steer_val = move_toward(steer_val, target_steer, delta * 14.0)
	else:
		# Smooth realistic self-centering return when you let go of the steering wheel!
		_wheel_angle_rad = move_toward(_wheel_angle_rad, 0.0, delta * 7.5)
		target_steer = (1.0 if t_left else 0.0) - (1.0 if t_right else 0.0)
		steer_val = move_toward(steer_val, target_steer, delta * (8.0 if target_steer != 0.0 else 9.0))

	# Rotate the large steering wheel sprite realistically (±240 degrees!)
	if wheel_sprite != null:
		if _wheel_finger != -1:
			wheel_sprite.rotation = _wheel_angle_rad
		else:
			wheel_sprite.rotation = -steer_val * MAX_WHEEL_RAD

func update_telemetry(v: YemeniVehicle, loc: Dictionary, wp_active: bool, wp_label: String, wp_dist: int, traffic: Array, wp_pos: Vector3, delta: float = 0.016, actor_pos: Vector3 = Vector3.ZERO, actor_rot: float = 0.0, pedestrian: bool = false) -> void:
	var display_pos := actor_pos if pedestrian else v.global_position
	var display_rot := actor_rot if pedestrian else v.rotation.y
	lbl_speed.text = "—" if pedestrian else str(int(round(v.speed_kmh)))
	lbl_gear.text = "شخص" if pedestrian else ("R" if v.current_gear == -1 else ("N" if v.current_gear == 0 else str(v.current_gear)))
	rpm_bar.size.x = 140.0 * (0.0 if pedestrian else clampf(v.rpm_norm, 0.05, 1.0))
	turbo_bar.size.x = 140.0 * (0.0 if pedestrian else clampf(v.turbo_charge / 100.0, 0.0, 1.0))

	lbl_street.text = str(loc.get("street", "شارع الزبيري"))
	lbl_area.text = "على الأقدام • %s" % str(loc.get("area", "وسط صنعاء")) if pedestrian else "قرب %s • %s" % [str(loc.get("area", "التحرير")), str(v.spec["name"])]

	lbl_wp.visible = wp_active
	if wp_active:
		lbl_wp.text = "الوجهة: %s (%d م)" % [wp_label, wp_dist]

	minimap.update_state(display_pos, display_rot, traffic, wp_active, wp_pos, delta)
	if map_panel.visible:
		full_map.update_state(display_pos, display_rot, traffic, wp_active, wp_pos, delta)
