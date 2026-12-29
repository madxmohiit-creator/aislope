class_name MinimapHUD
extends Control

## Procedural topographic minimap for Emerald Basin & Twin Fangs.
## Plots exact MultiMeshInstance3D tree/stone coordinates, hillshaded elevation,
## swimmable Azure Lagoon, river channel, rotating player arrow + FOV cone,
## clickable landmark teleport pins (L/W/C/T), and 220m/680m zoom toggle.

@export var player_path: NodePath

const MAP_SIZE_PX: float = 164.0
const TEX_RES: int = 200
const LOCAL_RADIUS_M: float = 110.0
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
		{ "label": "L", "name": "Azure Lagoon", "x": TerrainMath.LAKE_CENTER_X, "z": TerrainMath.LAKE_CENTER_Z, "color": Color(0.24, 0.80, 0.98) },
		{ "label": "W", "name": "Cascade Falls", "x": TerrainMath.river_center_x(TerrainMath.WATERFALL_Z), "z": TerrainMath.WATERFALL_Z + 22.0, "color": Color(0.45, 0.88, 1.0) },
		{ "label": "C", "name": "East Cavern", "x": TerrainMath.CAVE_CENTER_X, "z": TerrainMath.CAVE_CENTER_Z + 12.0, "color": Color(0.95, 0.68, 0.32) },
		{ "label": "T", "name": "Mount Valen", "x": 96.0, "z": -164.0, "color": Color(0.86, 0.93, 0.99) },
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

func toggle_zoom() -> void:
	_full_map = not _full_map
	queue_redraw()

func _bake_terrain_texture() -> void:
	var img := Image.create(TEX_RES, TEX_RES, false, Image.FORMAT_RGBA8)
	var span: float = TerrainMath.WORLD_HALF_SIZE * 2.0
	var sun_dir := Vector3(-0.60, 0.58, -0.55).normalized()

	for py in range(TEX_RES):
		var wz := (float(py) / float(TEX_RES - 1)) * span - TerrainMath.WORLD_HALF_SIZE
		for px in range(TEX_RES):
			var wx := (float(px) / float(TEX_RES - 1)) * span - TerrainMath.WORLD_HALF_SIZE
			var h := TerrainMath.sample_height(wx, wz)
			var n := TerrainMath.sample_normal(wx, wz, 3.0)
			var shade := clampf(n.dot(sun_dir) * 0.55 + 0.55, 0.42, 1.18)

			var col := Color(0.24, 0.39, 0.20)
			if wx < -50.0 and wz > -60.0 and wz < 90.0:
				col = col.lerp(Color(0.35, 0.42, 0.19), 0.58)
			if h >= 24.0 and h < 58.0:
				col = col.lerp(Color(0.14, 0.25, 0.15), clampf((h - 24.0) / 14.0, 0.0, 1.0))
			if h >= 58.0:
				col = col.lerp(Color(0.38, 0.40, 0.44), clampf((h - 58.0) / 14.0, 0.0, 1.0))
			if h >= 72.0 and rad_to_deg(acos(clampf(n.y, -1.0, 1.0))) < 64.0:
				col = col.lerp(Color(0.86, 0.91, 0.96), clampf((h - 72.0) / 16.0, 0.0, 1.0))

			var wd := TerrainMath.water_depth_at(wx, wz)
			if wd > 0.05:
				var deep_t := clampf(wd / 5.5, 0.0, 1.0)
				col = Color(0.16, 0.54, 0.64).lerp(Color(0.05, 0.24, 0.40), deep_t)
				shade = 1.0
			elif TerrainMath.distance_to_lake(wx, wz) < TerrainMath.LAKE_RADIUS * 1.24 and h < TerrainMath.WATER_LEVEL + 2.0:
				col = Color(0.68, 0.60, 0.46)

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
	return Vector2(half + ((wx - center_x) / view_r) * half, half + ((wz - center_z) / view_r) * half)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_handle_click(event.position)

func _handle_click(pos: Vector2) -> void:
	if pos.y >= MAP_SIZE_PX:
		toggle_zoom()
		accept_event()
		return
	var view_r := FULL_RADIUS_M if _full_map else LOCAL_RADIUS_M
	var cx := 0.0 if _full_map else (_player.global_position.x if _player else TerrainMath.SPAWN_X)
	var cz := 0.0 if _full_map else (_player.global_position.z if _player else TerrainMath.SPAWN_Z)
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
	var cx := 0.0 if _full_map else (_player.global_position.x if _player else TerrainMath.SPAWN_X)
	var cz := 0.0 if _full_map else (_player.global_position.z if _player else TerrainMath.SPAWN_Z)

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
		draw_rect(map_rect, Color(0.08, 0.11, 0.15, 1.0))
		if cu1 > cu0 and cv1 > cv0:
			var src := Rect2(cu0 * TEX_RES, cv0 * TEX_RES, (cu1 - cu0) * TEX_RES, (cv1 - cv0) * TEX_RES)
			var dst_x := ((cu0 - u0) / (u1 - u0)) * MAP_SIZE_PX
			var dst_y := ((cv0 - v0) / (v1 - v0)) * MAP_SIZE_PX
			var dst_w := ((cu1 - cu0) / (u1 - u0)) * MAP_SIZE_PX
			var dst_h := ((cv1 - cv0) / (v1 - v0)) * MAP_SIZE_PX
			draw_texture_rect_region(_terrain_tex, Rect2(dst_x, dst_y, dst_w, dst_h), src)

	var dot_scale := 0.72 if _full_map else 0.96
	for layer in _instance_layers:
		var pts: PackedVector2Array = layer["points"]
		var col: Color = layer["color"]
		var r: float = float(layer["radius"]) * dot_scale
		for p in pts:
			var mp := _world_to_map(p.x, p.y, cx, cz, view_r)
			if map_rect.has_point(mp):
				draw_circle(mp, r, col)

	for lm in _landmarks:
		var mp := _world_to_map(float(lm["x"]), float(lm["z"]), cx, cz, view_r)
		mp.x = clampf(mp.x, 9.0, MAP_SIZE_PX - 9.0)
		mp.y = clampf(mp.y, 9.0, MAP_SIZE_PX - 9.0)
		draw_circle(mp, 7.5, Color(0.06, 0.08, 0.11, 0.92))
		draw_arc(mp, 7.5, 0.0, TAU, 16, lm["color"], 1.6)
		if _font:
			draw_string(_font, mp + Vector2(-4.0, 4.0), str(lm["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.96))

	if _player:
		var pm := _world_to_map(_player.global_position.x, _player.global_position.z, cx, cz, view_r)
		if map_rect.has_point(pm):
			var yaw: float = float(_player.call("get_yaw")) if _player.has_method("get_yaw") else 0.0
			var fwd := Vector2(-sin(yaw), -cos(yaw))
			var right := Vector2(cos(yaw), -sin(yaw))
			draw_colored_polygon(PackedVector2Array([pm, pm + (fwd * 24.0 + right * 11.0), pm + (fwd * 24.0 - right * 11.0)]), Color(0.98, 0.85, 0.45, 0.22))
			draw_colored_polygon(PackedVector2Array([pm + fwd * 8.0, pm - fwd * 5.0 + right * 5.0, pm - fwd * 2.5, pm - fwd * 5.0 - right * 5.0]), Color(1.0, 0.92, 0.55, 1.0))

	draw_rect(map_rect, Color(0.75, 0.82, 0.90, 0.35), false, 1.2)
	if _font:
		draw_string(_font, Vector2(MAP_SIZE_PX * 0.5 - 4.0, 12.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.98, 1.0, 0.92))
		var zoom_label := "680 m (Full)" if _full_map else "220 m (Local)"
		draw_string(_font, Vector2(8.0, MAP_SIZE_PX + 15.0), zoom_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.90, 0.96, 0.92))
		draw_string(_font, Vector2(MAP_SIZE_PX - 46.0, MAP_SIZE_PX + 15.0), "Zoom", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.78, 0.98, 0.95))
