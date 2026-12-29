class_name GameHUD
extends CanvasLayer

## Cross-platform HUD for Highvale (Emerald Basin & Twin Fangs):
## Shows Biome, Elevation, Compass, 24h Clock, and live Character Animation State
## (Idle / Walking / Sprinting / Crouching / Jumping / Swimming), plus weather & teleport controls.

@export var player_path: NodePath
@export var weather_path: NodePath
@export var touch_controls_path: NodePath

var _player: Node3D = null
var _weather: Node = null
var _touch_controls: Control = null

var _biome_label: Label
var _stats_label: Label
var _state_label: Label
var _dock_panel: PanelContainer
var _dock_body: HBoxContainer
var _toggle_btn: Button
var _time_slider: HSlider
var _cycle_btn: Button
var _dock_expanded: bool = true

func _ready() -> void:
	if not player_path.is_empty():
		_player = get_node_or_null(player_path) as Node3D
	if not weather_path.is_empty():
		_weather = get_node_or_null(weather_path)
	if not touch_controls_path.is_empty():
		_touch_controls = get_node_or_null(touch_controls_path) as Control

	_dock_expanded = not (OS.has_feature("android") or OS.has_feature("mobile"))
	_build_top_left_readout()
	_build_bottom_dock()

func _build_top_left_readout() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(14.0, 14.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.12, 0.78)
	style.border_color = Color(0.75, 0.84, 0.92, 0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)

	_biome_label = Label.new()
	_biome_label.text = "Emerald Meadow"
	_biome_label.add_theme_font_size_override("font_size", 15)
	_biome_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))

	_stats_label = Label.new()
	_stats_label.text = "19 m ASL  |  N  |  10:12"
	_stats_label.add_theme_font_size_override("font_size", 12)
	_stats_label.add_theme_color_override("font_color", Color(0.74, 0.84, 0.92))

	_state_label = Label.new()
	_state_label.text = "Idle  •  50 Trees  •  50 Stones  •  50 Details"
	_state_label.add_theme_font_size_override("font_size", 11)
	_state_label.add_theme_color_override("font_color", Color(0.58, 0.84, 0.76))

	vbox.add_child(_biome_label)
	vbox.add_child(_stats_label)
	vbox.add_child(_state_label)
	panel.add_child(vbox)
	add_child(panel)

func _build_bottom_dock() -> void:
	_dock_panel = PanelContainer.new()
	_dock_panel.anchor_left = 0.0
	_dock_panel.anchor_right = 1.0
	_dock_panel.anchor_top = 1.0
	_dock_panel.anchor_bottom = 1.0
	_dock_panel.offset_left = 12.0
	_dock_panel.offset_right = -12.0
	_dock_panel.offset_bottom = -10.0
	_dock_panel.offset_top = -54.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.12, 0.82)
	style.border_color = Color(0.75, 0.84, 0.92, 0.24)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	_dock_panel.add_theme_stylebox_override("panel", style)

	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)

	_toggle_btn = _make_btn("Controls" if not _dock_expanded else "Hide", func() -> void:
		_dock_expanded = not _dock_expanded
		_dock_body.visible = _dock_expanded
		_toggle_btn.text = "Hide" if _dock_expanded else "Controls"
	)
	outer.add_child(_toggle_btn)

	_dock_body = HBoxContainer.new()
	_dock_body.visible = _dock_expanded
	_dock_body.add_theme_constant_override("separation", 6)
	_dock_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 5)

	for w in [["Clear", "clear"], ["Cloudy", "overcast"], ["Rain", "rain"], ["Storm", "storm"], ["Snow", "snow"], ["Fog", "fog"]]:
		var mode: String = w[1]
		inner.add_child(_make_btn(w[0], func() -> void:
			if _weather and _weather.has_method("set_weather"):
				_weather.call("set_weather", mode)
		))

	_time_slider = HSlider.new()
	_time_slider.min_value = 0.0
	_time_slider.max_value = 24.0
	_time_slider.step = 0.1
	_time_slider.value = 10.2
	_time_slider.custom_minimum_size = Vector2(88.0, 22.0)
	_time_slider.focus_mode = Control.FOCUS_NONE
	_time_slider.value_changed.connect(func(v: float) -> void:
		if _weather and _weather.has_method("set_hour"):
			_weather.call("set_hour", v)
	)
	inner.add_child(_time_slider)

	_cycle_btn = _make_btn("Play", func() -> void:
		if _weather:
			var next_state := not bool(_weather.get("auto_cycle"))
			_weather.set("auto_cycle", next_state)
			_cycle_btn.text = "Pause" if next_state else "Play"
	)
	inner.add_child(_cycle_btn)

	for lm in [
		["Spawn", TerrainMath.SPAWN_X, TerrainMath.SPAWN_Z],
		["Swim", TerrainMath.LAKE_CENTER_X, TerrainMath.LAKE_CENTER_Z],
		["Falls", TerrainMath.river_center_x(TerrainMath.WATERFALL_Z), TerrainMath.WATERFALL_Z + 22.0],
		["Cavern", TerrainMath.CAVE_CENTER_X, TerrainMath.CAVE_CENTER_Z + 12.0],
		["Peak", 96.0, -164.0],
	]:
		var lx: float = lm[1]
		var lz: float = lm[2]
		inner.add_child(_make_btn(lm[0], func() -> void:
			if _player and _player.has_method("teleport_to"):
				_player.call("teleport_to", lx, lz)
		))

	inner.add_child(_make_btn("Crouch", func() -> void:
		if _player and _player.has_method("toggle_crouch"):
			_player.call("toggle_crouch")
	))

	inner.add_child(_make_btn("Roll", func() -> void:
		if _player and _player.has_method("trigger_dodge"):
			_player.call("trigger_dodge")
	))

	if _touch_controls:
		inner.add_child(_make_btn("Touch", func() -> void:
			_touch_controls.visible = not _touch_controls.visible
		))

	scroll.add_child(inner)
	_dock_body.add_child(scroll)
	outer.add_child(_dock_body)
	_dock_panel.add_child(outer)
	add_child(_dock_panel)

func _make_btn(label: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	btn.pressed.connect(callback)
	return btn

func _heading_label(yaw_rad: float) -> String:
	var deg := fposmod(-rad_to_deg(yaw_rad), 360.0)
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx := int(round(deg / 45.0)) % 8
	return dirs[idx]

func _process(_delta: float) -> void:
	if _player:
		var px := _player.global_position.x
		var pz := _player.global_position.z
		var py := _player.global_position.y
		_biome_label.text = TerrainMath.classify_biome(px, pz, py)
		var yaw: float = float(_player.call("get_yaw")) if _player.has_method("get_yaw") else 0.0
		var anim_s: String = str(_player.call("get_anim_state")) if _player.has_method("get_anim_state") else "Idle"
		var hour := 10.2
		if _weather:
			hour = float(_weather.get("hour_of_day"))
			if bool(_weather.get("auto_cycle")) and _time_slider:
				_time_slider.set_value_no_signal(hour)
		var hh := int(floor(hour)) % 24
		var mm := int(floor((hour - floor(hour)) * 60.0)) % 60
		_stats_label.text = "%d m ASL  |  %s  |  %02d:%02d" % [int(round(py)), _heading_label(yaw), hh, mm]
		_state_label.text = "%s  •  C Crouch/Dive  •  E Roll  •  Space Jump  •  Shift Run" % anim_s
