class_name LoadingScreen
extends CanvasLayer

## Full-screen animated vector-art loading screen displaying res://assets/loading_banner.svg
## with Ken Burns slow zoom drift, floating atmospheric motes, spinning compass emblem,
## smooth progress bar tied to real WorldBuilder stages, and graceful fade-out reveal.

var _root: Control
var _banner: TextureRect
var _fx_overlay: _LoadingFX
var _stage_label: Label
var _pct_label: Label
var _bar_fill: ColorRect
var _bar_track: ColorRect

var _target_pct: float = 0.0
var _display_pct: float = 0.0
var _elapsed: float = 0.0
var _closing: bool = false
var _fade_alpha: float = 1.0
var _world_done: bool = false

func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Dark backdrop while SVG initializes
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.11, 0.18, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	# Panoramic vector art banner
	_banner = TextureRect.new()
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex: Texture2D = null
	if ResourceLoader.exists("res://assets/loading_banner.svg"):
		tex = load("res://assets/loading_banner.svg") as Texture2D
	if tex:
		_banner.texture = tex
	_root.add_child(_banner)

	# Animated mist/motes/compass overlay
	_fx_overlay = _LoadingFX.new()
	_fx_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fx_overlay)

	# Bottom progress dock
	var dock := Control.new()
	dock.anchor_left = 0.14
	dock.anchor_right = 0.86
	dock.anchor_top = 1.0
	dock.anchor_bottom = 1.0
	dock.offset_top = -108.0
	dock.offset_bottom = -34.0
	_root.add_child(dock)

	_stage_label = Label.new()
	_stage_label.text = "Initializing Emerald Basin..."
	_stage_label.position = Vector2(0.0, 2.0)
	_stage_label.add_theme_font_size_override("font_size", 15)
	_stage_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.94))
	dock.add_child(_stage_label)

	_pct_label = Label.new()
	_pct_label.text = "0%"
	_pct_label.anchor_left = 1.0
	_pct_label.anchor_right = 1.0
	_pct_label.offset_left = -64.0
	_pct_label.offset_top = 2.0
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_label.add_theme_font_size_override("font_size", 15)
	_pct_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.56, 0.98))
	dock.add_child(_pct_label)

	_bar_track = ColorRect.new()
	_bar_track.color = Color(0.08, 0.14, 0.21, 0.72)
	_bar_track.anchor_left = 0.0
	_bar_track.anchor_right = 1.0
	_bar_track.offset_top = 34.0
	_bar_track.offset_bottom = 44.0
	dock.add_child(_bar_track)

	_bar_fill = ColorRect.new()
	_bar_fill.color = Color(0.32, 0.78, 0.82, 0.98)
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_right = 0.0
	_bar_fill.offset_top = 0.0
	_bar_fill.offset_bottom = 10.0
	_bar_track.add_child(_bar_fill)

	var hint := Label.new()
	hint.text = "Tip: Walk into Azure Lagoon to swim  •  C / DUCK to crouch  •  E to dodge roll  •  Drag anywhere to look at the sky"
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.offset_top = 54.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94, 0.78))
	dock.add_child(hint)

func set_progress(pct: float, stage: String) -> void:
	_target_pct = clampf(pct, 0.0, 1.0)
	if _stage_label:
		_stage_label.text = stage

func mark_complete() -> void:
	_target_pct = 1.0
	_world_done = true
	if _stage_label:
		_stage_label.text = "Welcome to Highvale"

func _process(delta: float) -> void:
	_elapsed += delta
	_display_pct = lerpf(_display_pct, _target_pct, minf(1.0, delta * 6.0))
	if _world_done and _display_pct > 0.985:
		_display_pct = 1.0
		_closing = true

	if _bar_fill:
		_bar_fill.anchor_right = _display_pct
		_bar_fill.color = Color(0.28, 0.74, 0.80).lerp(Color(0.95, 0.80, 0.48), _display_pct * 0.55)
	if _pct_label:
		_pct_label.text = "%d%%" % int(round(_display_pct * 100.0))

	# Gentle Ken Burns breathing drift on vector art banner
	if _banner:
		var z := 1.0 + sin(_elapsed * 0.28) * 0.025 + _display_pct * 0.03
		_banner.pivot_offset = _banner.size * 0.5
		_banner.scale = Vector2(z, z)

	if _fx_overlay:
		_fx_overlay.elapsed = _elapsed
		_fx_overlay.queue_redraw()

	if _closing:
		_fade_alpha -= delta * 1.45
		_root.modulate.a = clampf(_fade_alpha, 0.0, 1.0)
		if _fade_alpha <= 0.0:
			visible = false
			set_process(false)
			queue_free()

class _LoadingFX extends Control:
	var elapsed: float = 0.0
	var _motes: Array[Vector4] = []

	func _init() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9091
		for _i in range(34):
			_motes.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.012, 0.035), rng.randf_range(1.6, 4.2)))

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 1.0 or h <= 1.0:
			return
		# Floating golden pollen/mist motes
		for m in _motes:
			var x := fposmod(m.x + elapsed * m.z * 0.35 + sin(elapsed * 0.9 + m.y * 8.0) * 0.015, 1.0) * w
			var y := fposmod(m.y - elapsed * m.z * 0.55, 1.0) * h
			var a := 0.24 + 0.20 * sin(elapsed * 2.2 + m.x * 12.0)
			draw_circle(Vector2(x, y), m.w, Color(1.0, 0.94, 0.78, a))

		# Spinning alpine compass loader emblem bottom-right above bar
		var center := Vector2(w * 0.5, h - 148.0)
		draw_arc(center, 18.0, 0.0, TAU, 36, Color(0.86, 0.94, 1.0, 0.22), 2.0)
		draw_arc(center, 18.0, elapsed * 2.4, elapsed * 2.4 + PI * 0.85, 24, Color(0.98, 0.84, 0.54, 0.92), 2.6)
		var needle := Vector2(cos(-elapsed * 1.4), sin(-elapsed * 1.4)) * 12.0
		draw_line(center - needle * 0.6, center + needle, Color(0.45, 0.88, 0.94, 0.85), 2.0)
		draw_circle(center, 2.5, Color(1.0, 0.96, 0.85, 0.95))
