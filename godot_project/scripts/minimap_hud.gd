class_name MinimapHUD
extends Control

## Procedural topographic minimap plotting exact MultiMeshInstance3D coordinates,
## hillshaded terrain elevation, eroded river & lake, rotating player arrow + FOV cone,
## clickable landmark teleport pins (W/C/T), and 190m/560m zoom toggle.

@export var player_path: NodePath

const MAP_SIZE_PX: float = 164.0
const TEX_RES: int = 192
const LOCAL_RADIUS_M: float = 95.0
const FULL_RADIUS_M: float = TerrainMath.WORLD_HALF_SIZE

var _player: Node3D = null
var _terrain_tex: ImageTexture = null
var _instance_layers: Array[Dictionary] = []
var _full_map: bool = false
var _font: Font = null

var _landmarks: Array[Dictionary] = []

func _ready() -> void:
	custom_minimum_size = Vector2(MAP_SIZE_PX, MAP_SIZE_PX + 24.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	if not player_path.is_empty():
		_player = get_node_or_null(player_path) as Node3D

	_landmarks = [
		{ "label": "W", "name": "Waterfall Gorge", "x": TerrainMath.river_center_x(TerrainMath.WATERFALL_Z), "z": TerrainMath.WATERFALL_Z + 18.0, "color": Color(0.28, 0.78, 0.98) },
		{ "label": "C", "name": "Cliff Cavern", "x": TerrainMath.CAVE_CENTER_X, "z": TerrainMath.CAVE_CENTER_Z + 10.0, "color": Color(0.95, 0.68, 0.32) },
		{ "label": "T", "name": "Timberline Pass", "x": 42.0, "z": -128.0, "color": Color(0.84, 0.92, 0.98) },
	]
	_bake_terrain_texture()

func register_multimesh_instances(mm_inst: MultiMeshInstance3D, color: Color, dot_radius: float = 1.6) -> void:
	if mm_inst == null or mm_inst.multimesh == null:
		return
	var mm := mm_inst.multimesh
	var pts := PackedVector2Array()
	pts.resize(mm.instance_count)
	for i in range(mm.instance_count):
		var o := mm.get_instance_transform(i).origin
		pts[i] = Vector2(o.x, o.z)
	_instance_layers.append({
		"points": pts,
		"color": color,
		"radius": dot_radius,
	})

func set_player(p: Node3D) -> void:
	_player = p

func toggle_zoom() -> void:
	_full_map = not _full_map
	queue_redraw()

func _bake_terrain_texture() -> void:
	var img := Image.create(TEX_RES, TEX_RES, false, Image.FORMAT_RGBA8)
	var span: float = TerrainMath.WORLD_HALF_SIZE * 2.0
	var sun_dir := Vector3(-0.62, 0.58, -0.52).normalized()

	for py in range(TEX_RES):
		var wz := (float(py) / float(TEX_RES - 1)) * span - TerrainMath.WORLD_HALF_SIZE
		for px in range(TEX_RES):
			var wx := (float(px) / float(TEX_RES - 1)) * span - TerrainMath.WORLD_HALF_SIZE
			var h := TerrainMath.sample_height(wx, wz)
			var n := TerrainMath.sample_normal(wx, wz, 2.8)
			var shade := clampf(n.dot(sun_dir) * 0.55 + 0.55, 0.42, 1.18)

			var col := Color(0.24, 0.36, 0.20)
			if h >= 21.5 and h < 54.0:
				col = col.lerp(Color(0.14, 0.24, 0.14), clampf((h - 21.5) / 14.0, 0.0, 1.0))
			if h >= 54.0:
				col = col.lerp(Color(0.38, 0.40, 0.44), clampf((h - 54.0) / 14.0, 0.0, 1.0))
			if h >= 68.0 and rad_to_deg(acos(clampf(n.y, -1.0, 1.0))) < 64.0:
				col = col.lerp(Color(0.84, 0.89, 0.94), clampf((h - 68.0) / 16.0, 0.0, 1.0))

			var in_lake := TerrainMath.distance_to_lake(wx, wz) < TerrainMath.LAKE_RADIUS * 1.02
			var in_river := absf(wx - TerrainMath.river_center_x(wz)) < TerrainMath.river_half_width(wz) * 1.05 and h < TerrainMath.WATER_LEVEL + 1.6
			if in_lake or (in_river and wz >= TerrainMath.WATERFALL_Z):
				col = Color(0.13, 0.44, 0.58)
				shade = 1.0
			elif wz < TerrainMath.WATERFALL_Z and absf(wx - TerrainMath.river_center_x(wz)) < TerrainMath.river_half_width(wz) * 0.9:
				col = Color(0.20, 0.56, 0.72)
				shade = 1.0

			img.set_pixel(px, py, Color(
				clampf(col.r * shade, 0.0, 1.0),
				clampf(col.g * shade, 0.0, 1.0),
				clampf(col.b * shade, 0.0, 1.0),
				1.0
			))
	_terrain_tex = ImageTexture.create_from_image(img)

func _process(_delta: float) -> void:
	queue_redraw()

func _world_to_map(wx: float, wz: float, center_x: float, center_z: float, view_r: float) -> Vector2:
	var half := MAP_SIZE_PX * 0.5
	var nx := (wx - center_x) / view_r
	var nz := (wz - center_z) / view_r
	return Vector2(half + nx * half, half + nz * half)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_handle_click(event.position)

func _handle_click(pos: Vector2) -> void:
	var view_r := FULL_RADIUS_M if _full_map else LOCAL_RADIUS_M
	var cx := 0.0 if _full_map else (_player.global_position.x if _player else 10.0)
	var cz := 0.0 if _full_map else (_player.global_position.z if _player else 44.0)

	if pos.y >= MAP_SIZE_PX:
		toggle_zoom()
		return

	for lm in _landmarks:
		var mp := _world_to_map(float(lm["x"]), float(lm["z"]), cx, cz, view_r)
		if pos.distance_to(mp) < 13.0 and _player and _player.has_method("teleport_to"):
			_player.call("teleport_to", float(lm["x"]), float(lm["z"]))
			accept_event()
			return

	toggle_zoom()
	accept_event()

func _draw() -> void:
	var map_rect := Rect2(Vector2.ZERO, Vector2(MAP_SIZE_PX, MAP_SIZE_PX))
	draw_rect(Rect2(Vector2(-2, -2), Vector2(MAP_SIZE_PX + 4, MAP_SIZE_PX + 26)), Color(0.06, 0.08, 0.11, 0.88))

	var view_r := FULL_RADIUS_M if _full_map else LOCAL_RADIUS_M
	var cx := 0.0 if _full_map else (_player.global_position.x if _player else 10.0)
	var cz := 0.0 if _full_map else (_player.global_position.z if _player else 44.0)

	if _terrain_tex:
		var span := TerrainMath.WORLD_HALF_SIZE * 2.0
		var u0 := ((cx - view_r) + TerrainMath.WORLD_HALF_SIZE) / span
		var v0 := ((cz - view_r) + TerrainMath.WORLD_HALF_SIZE) / span
		var u1 := ((cx + view_r) + TerrainMath.WORLD_HALF_SIZE) / span
		var v1 := ((cz + view_r) + TerrainMath.WORLD_HALF_SIZE) / span
		var cu0 := clampf(u0, 0.0, 1.0)
		var cv0 := clampf(v0, 0.0, 1.0)
		var cu1 := clampf(u1, 0.0, 1.0)
		var cv1 := clampf(v1, 0.0, 1.0)
		draw_rect(map_rect, Color(0.09, 0.12, 0.16, 1.0))
		if cu1 > cu0 and cv1 > cv0:
			var src := Rect2(cu0 * TEX_RES, cv0 * TEX_RES, (cu1 - cu0) * TEX_RES, (cv1 - cv0) * TEX_RES)
			var dst_x := ((cu0 - u0) / (u1 - u0)) * MAP_SIZE_PX
			var dst_y := ((cv0 - v0) / (v1 - v0)) * MAP_SIZE_PX
			var dst_w := ((cu1 - cu0) / (u1 - u0)) * MAP_SIZE_PX
			var dst_h := ((cv1 - cv0) / (v1 - v0)) * MAP_SIZE_PX
			draw_texture_rect_region(_terrain_tex, Rect2(dst_x, dst_y, dst_w, dst_h), src)

	# Draw exact MultiMeshInstance3D coordinates
	var dot_scale := 0.75 if _full_map else 1.0
	for layer in _instance_layers:
		var pts: PackedVector2Array = layer["points"]
		var col: Color = layer["color"]
		var r: float = float(layer["radius"]) * dot_scale
		for p in pts:
			var mp := _world_to_map(p.x, p.y, cx, cz, view_r)
			if map_rect.has_point(mp):
				draw_circle(mp, r, col)

	# Landmark pins
	for lm in _landmarks:
		var mp := _world_to_map(float(lm["x"]), float(lm["z"]), cx, cz, view_r)
		mp.x = clampf(mp.x, 9.0, MAP_SIZE_PX - 9.0)
		mp.y = clampf(mp.y, 9.0, MAP_SIZE_PX - 9.0)
		draw_circle(mp, 7.5, Color(0.06, 0.08, 0.11, 0.92))
		draw_arc(mp, 7.5, 0.0, TAU, 16, lm["color"], 1.6)
		if _font:
			draw_string(_font, mp + Vector2(-4.0, 4.0), str(lm["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.96))

	# Player FOV cone & rotating direction arrow
	if _player:
		var pm := _world_to_map(_player.global_position.x, _player.global_position.z, cx, cz, view_r)
		if map_rect.has_point(pm):
			var yaw: float = float(_player.call("get_yaw")) if _player.has_method("get_yaw") else 0.0
			var fwd := Vector2(-sin(yaw), -cos(yaw))
			var right := Vector2(cos(yaw), -sin(yaw))
			var cone := PackedVector2Array([
				pm,
				pm + (fwd * 24.0 + right * 11.0),
				pm + (fwd * 24.0 - right * 11.0),
			])
			draw_colored_polygon(cone, Color(0.98, 0.85, 0.45, 0.22))
			var arrow := PackedVector2Array([
				pm + fwd * 8.0,
				pm - fwd * 5.0 + right * 5.0,
				pm - fwd * 2.5,
				pm - fwd * 5.0 - right * 5.0,
			])
			draw_colored_polygon(arrow, Color(1.0, 0.92, 0.55, 1.0))

	# Border & North marker
	draw_rect(map_rect, Color(0.75, 0.82, 0.90, 0.35), false, 1.2)
	if _font:
		draw_string(_font, Vector2(MAP_SIZE_PX * 0.5 - 4.0, 12.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.98, 1.0, 0.92))
		var zoom_label := "560 m (Full)" if _full_map else "190 m (Local)"
		draw_string(_font, Vector2(8.0, MAP_SIZE_PX + 15.0), zoom_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.90, 0.96, 0.92))
		draw_string(_font, Vector2(MAP_SIZE_PX - 46.0, MAP_SIZE_PX + 15.0), "Zoom", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.78, 0.98, 0.95))
