class_name TouchControls
extends Control

## Multi-touch virtual thumbstick, RUN, DUCK (crouch/dive), ROLL (dodge), and JUMP buttons for Android (.apk).

@export var player_path: NodePath

const STICK_RADIUS: float = 54.0
const KNOB_RADIUS: float = 22.0
const ACTION_BTN_R: float = 34.0

var _player: Node = null
var _stick_touch_id: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_vec: Vector2 = Vector2.ZERO
var _sprint_active: bool = false
var _crouch_active: bool = false
var _font: Font = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	if not player_path.is_empty():
		_player = get_node_or_null(player_path)
	visible = OS.has_feature("android") or OS.has_feature("mobile")
	_update_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_layout()

func _update_layout() -> void:
	_stick_origin = Vector2(96.0, maxf(180.0, size.y - 122.0))
	queue_redraw()

func _jump_center() -> Vector2:
	return Vector2(size.x - 84.0, maxf(180.0, size.y - 122.0))

func _sprint_center() -> Vector2:
	return Vector2(size.x - 166.0, maxf(180.0, size.y - 90.0))

func _crouch_center() -> Vector2:
	return Vector2(size.x - 90.0, maxf(180.0, size.y - 204.0))

func _roll_center() -> Vector2:
	return Vector2(size.x - 166.0, maxf(180.0, size.y - 172.0))

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			if pos.distance_to(_jump_center()) <= ACTION_BTN_R + 10.0:
				if _player and _player.has_method("trigger_jump"):
					_player.call("trigger_jump")
				get_viewport().set_input_as_handled(); return
			if pos.distance_to(_roll_center()) <= ACTION_BTN_R * 0.8 + 10.0:
				if _player and _player.has_method("trigger_dodge"):
					_player.call("trigger_dodge")
				get_viewport().set_input_as_handled(); return
			if pos.distance_to(_sprint_center()) <= ACTION_BTN_R * 0.85 + 10.0:
				_sprint_active = not _sprint_active
				if _player: _player.set("touch_sprint", _sprint_active)
				queue_redraw(); get_viewport().set_input_as_handled(); return
			if pos.distance_to(_crouch_center()) <= ACTION_BTN_R * 0.85 + 10.0:
				_crouch_active = not _crouch_active
				if _player: _player.set("touch_crouch", _crouch_active)
				queue_redraw(); get_viewport().set_input_as_handled(); return
			if _stick_touch_id == -1 and pos.distance_to(_stick_origin) <= STICK_RADIUS * 1.45:
				_stick_touch_id = event.index
				_update_stick(pos)
				get_viewport().set_input_as_handled()
		else:
			if event.index == _stick_touch_id:
				_stick_touch_id = -1; _stick_vec = Vector2.ZERO
				if _player: _player.set("touch_move", Vector2.ZERO)
				queue_redraw(); get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _stick_touch_id:
		_update_stick(event.position); get_viewport().set_input_as_handled()

func _update_stick(pos: Vector2) -> void:
	_stick_vec = ((pos - _stick_origin) / STICK_RADIUS).limit_length(1.0)
	if _player: _player.set("touch_move", _stick_vec)
	queue_redraw()

func _draw() -> void:
	draw_circle(_stick_origin, STICK_RADIUS, Color(0.08, 0.11, 0.15, 0.42))
	draw_arc(_stick_origin, STICK_RADIUS, 0.0, TAU, 36, Color(0.86, 0.92, 0.98, 0.42), 2.0)
	draw_circle(_stick_origin + _stick_vec * (STICK_RADIUS * 0.72), KNOB_RADIUS, Color(0.92, 0.95, 0.98, 0.65))

	var jc := _jump_center()
	draw_circle(jc, ACTION_BTN_R, Color(0.14, 0.30, 0.42, 0.62))
	draw_arc(jc, ACTION_BTN_R, 0.0, TAU, 28, Color(0.76, 0.90, 0.98, 0.68), 2.0)
	if _font: draw_string(_font, jc + Vector2(-18.0, 5.0), "JUMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.95))

	var sc := _sprint_center()
	draw_circle(sc, ACTION_BTN_R * 0.80, Color(0.20, 0.56, 0.38, 0.76) if _sprint_active else Color(0.10, 0.14, 0.18, 0.58))
	draw_arc(sc, ACTION_BTN_R * 0.80, 0.0, TAU, 28, Color(0.82, 0.90, 0.96, 0.58), 1.8)
	if _font: draw_string(_font, sc + Vector2(-15.0, 4.0), "RUN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.95))

	var cc := _crouch_center()
	draw_circle(cc, ACTION_BTN_R * 0.78, Color(0.68, 0.44, 0.18, 0.76) if _crouch_active else Color(0.10, 0.14, 0.18, 0.58))
	draw_arc(cc, ACTION_BTN_R * 0.78, 0.0, TAU, 28, Color(0.88, 0.90, 0.94, 0.58), 1.8)
	if _font: draw_string(_font, cc + Vector2(-20.0, 4.0), "DUCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.95))

	var rc := _roll_center()
	draw_circle(rc, ACTION_BTN_R * 0.76, Color(0.32, 0.24, 0.48, 0.62))
	draw_arc(rc, ACTION_BTN_R * 0.76, 0.0, TAU, 28, Color(0.84, 0.78, 0.96, 0.64), 1.8)
	if _font: draw_string(_font, rc + Vector2(-18.0, 4.0), "ROLL", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.95))
