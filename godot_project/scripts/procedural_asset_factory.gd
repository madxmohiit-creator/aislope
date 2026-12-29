class_name ProceduralAssetFactory
extends RefCounted

## Builds distinct vertex-colored 3D ArrayMeshes for all 50 tree species,
## 50 stone archetypes, and 50 small environmental details.

static func _hex(h: String, fallback: Color = Color.WHITE) -> Color:
	return Color.html(h) if h.begins_with("#") else fallback

static func _emit_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.000001:
		n = Vector3.UP
	else:
		n = n.normalized()
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(c)

static func _add_taper_tube(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, segs: int, c0: Color, c1: Color) -> void:
	var axis := (p1 - p0)
	if axis.length_squared() < 0.0001:
		return
	var up := axis.normalized()
	var ref := Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.FORWARD
	var t1 := up.cross(ref).normalized()
	var t2 := up.cross(t1).normalized()
	for i in range(segs):
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		var d0 := t1 * cos(a0) + t2 * sin(a0)
		var d1 := t1 * cos(a1) + t2 * sin(a1)
		var v00 := p0 + d0 * r0
		var v01 := p0 + d1 * r0
		var v10 := p1 + d0 * r1
		var v11 := p1 + d1 * r1
		_emit_tri(st, v00, v01, v11, c0)
		_emit_tri(st, v00, v11, v10, c1)

static func _add_cone(st: SurfaceTool, base: Vector3, radius: float, height: float, segs: int, col_bot: Color, col_top: Color, droop: float = 0.0) -> void:
	var apex := base + Vector3(0.0, height, 0.0)
	for i in range(segs):
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		var p0 := base + Vector3(cos(a0) * radius, -droop * (1.0 if i % 2 == 0 else 0.35), sin(a0) * radius)
		var p1 := base + Vector3(cos(a1) * radius, -droop * (1.0 if (i + 1) % 2 == 0 else 0.35), sin(a1) * radius)
		_emit_tri(st, p0, p1, apex, col_top if i % 2 == 0 else col_bot)
		_emit_tri(st, p1, p0, base + Vector3(0.0, 0.12, 0.0), col_bot.darkened(0.22))

static func _add_icoball(st: SurfaceTool, center: Vector3, scale_v: Vector3, segs: int, rings: int, col_a: Color, col_b: Color, jitter: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var grid: Array = []
	for r in range(rings + 1):
		var v := float(r) / float(rings)
		var phi := v * PI
		var row: Array[Vector3] = []
		for s in range(segs):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var j := 1.0
			if jitter > 0.0 and r > 0 and r < rings:
				j += rng.randf_range(-jitter, jitter)
			row.append(center + Vector3(dir.x * scale_v.x * j, dir.y * scale_v.y * j, dir.z * scale_v.z * j))
		grid.append(row)

	for r in range(rings):
		var t := float(r) / float(rings)
		var col := col_b.lerp(col_a, t)
		for s in range(segs):
			var ns := (s + 1) % segs
			var p00: Vector3 = grid[r][s]
			var p01: Vector3 = grid[r][ns]
			var p10: Vector3 = grid[r + 1][s]
			var p11: Vector3 = grid[r + 1][ns]
			if r > 0:
				_emit_tri(st, p00, p01, p11, col.lightened(0.04 if s % 2 == 0 else -0.04))
			if r < rings - 1:
				_emit_tri(st, p00, p11, p10, col.darkened(0.04 if s % 2 == 0 else 0.0))

static func _add_box(st: SurfaceTool, center: Vector3, sz: Vector3, col: Color, yaw: float = 0.0) -> void:
	var h := sz * 0.5
	var b := Basis(Vector3.UP, yaw)
	var pts := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z),
		Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z),
		Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
	]
	for i in range(8):
		pts[i] = center + b * pts[i]
	var faces := [
		[0, 1, 2, 3], [4, 7, 6, 5],
		[0, 4, 5, 1], [2, 6, 7, 3],
		[1, 5, 6, 2], [3, 7, 4, 0],
	]
	for fi in range(6):
		var f: Array = faces[fi]
		var shade := col.lightened(0.10) if fi == 1 else (col.darkened(0.15) if fi == 0 else col)
		_emit_tri(st, pts[f[0]], pts[f[1]], pts[f[2]], shade)
		_emit_tri(st, pts[f[0]], pts[f[2]], pts[f[3]], shade)

static func _add_hex_prism(st: SurfaceTool, center: Vector3, r: float, h: float, col: Color, top_col: Color) -> void:
	var segs := 6
	var p0 := center - Vector3(0.0, h * 0.5, 0.0)
	var p1 := center + Vector3(0.0, h * 0.5, 0.0)
	_add_taper_tube(st, p0, p1, r, r * 0.94, segs, col.darkened(0.15), col)
	for i in range(segs):
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		var v0 := p1 + Vector3(cos(a0) * r * 0.94, 0.0, sin(a0) * r * 0.94)
		var v1 := p1 + Vector3(cos(a1) * r * 0.94, 0.0, sin(a1) * r * 0.94)
		_emit_tri(st, v0, v1, p1, top_col)

static func _add_blade(st: SurfaceTool, base: Vector3, height: float, width: float, lean: float, yaw: float, c_bot: Color, c_top: Color) -> void:
	var d := Vector3(cos(yaw), 0.0, sin(yaw))
	var s := Vector3(-sin(yaw), 0.0, cos(yaw)) * (width * 0.5)
	var mid := base + Vector3(0.0, height * 0.55, 0.0) + d * (lean * 0.35)
	var tip := base + Vector3(0.0, height, 0.0) + d * lean
	_emit_tri(st, base - s, base + s, mid + s * 0.55, c_bot)
	_emit_tri(st, base - s, mid + s * 0.55, mid - s * 0.55, c_bot)
	_emit_tri(st, mid - s * 0.55, mid + s * 0.55, tip, c_top)

# ---------------------------------------------------------------------------
# 50 DISTINCT TREES (Trunk + Wind-animated Canopy meshes)
# ---------------------------------------------------------------------------

static func build_tree_trunk(def: Dictionary, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var shape := str(def.get("shape", "spire_pine"))
	var th := float(def.get("trunkHeight", 9.0))
	var tr := float(def.get("trunkRadius", 0.35))
	var bark := _hex(str(def.get("trunkColor", "#523726")))
	var bark_dark := bark.darkened(0.24)

	if shape == "birch_clump":
		for k in range(3):
			var off := Vector3(rng.randf_range(-0.45, 0.45), 0.0, rng.randf_range(-0.45, 0.45))
			var lean := Vector3(rng.randf_range(-0.9, 0.9), th * rng.randf_range(0.78, 1.04), rng.randf_range(-0.9, 0.9))
			var mid := off + lean * 0.52 + Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))
			_add_taper_tube(st, off, mid, tr * 0.82, tr * 0.55, 6, bark_dark, bark)
			_add_taper_tube(st, mid, off + lean, tr * 0.55, tr * 0.16, 6, bark, bark.lightened(0.08))
	elif shape == "gnarled_alpine":
		var p0 := Vector3.ZERO
		var p1 := Vector3(rng.randf_range(-0.8, 0.8), th * 0.38, rng.randf_range(-0.8, 0.8))
		var p2 := p1 + Vector3(rng.randf_range(-1.1, 1.1), th * 0.36, rng.randf_range(-1.1, 1.1))
		var p3 := p2 + Vector3(rng.randf_range(-0.9, 0.9), th * 0.28, rng.randf_range(-0.9, 0.9))
		_add_taper_tube(st, p0, p1, tr * 1.35, tr * 0.82, 7, bark_dark, bark)
		_add_taper_tube(st, p1, p2, tr * 0.82, tr * 0.50, 6, bark, bark.lightened(0.05))
		_add_taper_tube(st, p2, p3, tr * 0.50, tr * 0.22, 6, bark, bark.lightened(0.08))
		_add_taper_tube(st, p1, p1 + Vector3(1.6, th * 0.32, 0.5), tr * 0.45, tr * 0.14, 5, bark, bark)
	elif shape == "dead_snag":
		var top := Vector3(rng.randf_range(-0.4, 0.4), th, rng.randf_range(-0.4, 0.4))
		_add_taper_tube(st, Vector3.ZERO, top * 0.55, tr * 1.25, tr * 0.72, 7, bark_dark, bark)
		_add_taper_tube(st, top * 0.55, top, tr * 0.72, tr * 0.22, 6, bark, bark.lightened(0.1))
		for bi in range(4):
			var bp := top * rng.randf_range(0.38, 0.85)
			var ang := float(bi) * 1.55 + rng.randf_range(-0.3, 0.3)
			var tip := bp + Vector3(cos(ang) * 2.1, rng.randf_range(0.5, 1.8), sin(ang) * 2.1)
			_add_taper_tube(st, bp, tip, tr * 0.36, tr * 0.08, 5, bark, bark.lightened(0.12))
	elif shape in ["broad_oak", "autumn_maple", "cherry_blossom", "umbrella_acacia", "weeping_willow"]:
		var fork := Vector3(0.0, th * 0.58, 0.0)
		_add_taper_tube(st, Vector3(0.0, -0.25, 0.0), fork, tr * 1.38, tr * 0.78, 8, bark_dark, bark)
		var branches := 4 if shape != "weeping_willow" else 5
		for bi in range(branches):
			var ang := (float(bi) / float(branches)) * TAU + rng.randf_range(-0.25, 0.25)
			var reach := rng.randf_range(1.6, 2.8)
			var tip := fork + Vector3(cos(ang) * reach, th * rng.randf_range(0.36, 0.54), sin(ang) * reach)
			_add_taper_tube(st, fork, tip, tr * 0.50, tr * 0.16, 5, bark, bark.lightened(0.06))
	else:
		# Conifers, cypress, cedar, palm
		var curve := Vector3(rng.randf_range(-0.3, 0.3), th * 0.55, rng.randf_range(-0.3, 0.3))
		_add_taper_tube(st, Vector3(0.0, -0.25, 0.0), curve, tr * 1.32, tr * 0.72, 7, bark_dark, bark)
		_add_taper_tube(st, curve, Vector3(0.0, th, 0.0), tr * 0.72, tr * 0.18, 6, bark, bark.lightened(0.06))

	return st.commit()

static func build_tree_canopy(def: Dictionary, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var shape := str(def.get("shape", "spire_pine"))
	var th := float(def.get("trunkHeight", 9.0))
	var ch := float(def.get("canopyHeight", 8.0))
	var cr := float(def.get("canopyRadius", 3.2))
	var tiers := int(def.get("canopyTiers", 3))
	var leaf := _hex(str(def.get("leafColor", "#234a2b")))
	var accent := _hex(str(def.get("leafAccentColor", "#3e7040")))

	if shape == "dead_snag":
		# Small mossy tuft at base only
		_add_icoball(st, Vector3(0.25, 0.25, 0.15), Vector3(0.65, 0.32, 0.55), 6, 4, Color("#4a6635"), Color("#344a27"), 0.22, seed_val)
		return st.commit()

	if shape == "tiered_spruce" or shape == "spire_pine":
		var start_y := th * (0.28 if shape == "tiered_spruce" else 0.38)
		var span := ch * 0.96
		for t in range(tiers):
			var frac := float(t) / float(max(1, tiers - 1))
			var y := start_y + frac * span * 0.78
			var r := cr * lerpf(1.08, 0.32, frac)
			var h := (span / float(max(1, tiers))) * (1.85 if shape == "tiered_spruce" else 1.55)
			var c_bot := leaf.darkened(lerpf(0.18, 0.0, frac))
			var c_top := leaf.lerp(accent, frac * 0.85)
			_add_cone(st, Vector3(0.0, y, 0.0), r, h, 8 if shape == "tiered_spruce" else 7, c_bot, c_top, 0.42 if shape == "tiered_spruce" else 0.16)
	elif shape == "cedar_fan":
		for t in range(tiers):
			var frac := float(t) / float(max(1, tiers - 1))
			var y := th * 0.42 + frac * ch * 0.74
			var r := cr * lerpf(1.05, 0.38, frac)
			_add_icoball(st, Vector3(rng.randf_range(-0.4, 0.4), y, rng.randf_range(-0.4, 0.4)), Vector3(r, ch * 0.18, r * 0.92), 7, 4, accent, leaf.darkened(0.12), 0.26, seed_val + t * 13)
	elif shape == "columnar_cypress":
		for t in range(tiers):
			var frac := float(t) / float(max(1, tiers - 1))
			var y := th * 0.28 + frac * ch * 0.74
			var r := cr * sin(clampf(0.25 + frac * 0.82, 0.0, 1.0) * PI)
			_add_icoball(st, Vector3(0.0, y, 0.0), Vector3(r, ch * 0.28, r), 7, 4, accent, leaf, 0.18, seed_val + t * 19)
	elif shape == "palm_reed":
		var crown := Vector3(0.0, th, 0.0)
		for fi in range(8):
			var ang := (float(fi) / 8.0) * TAU + rng.randf_range(-0.1, 0.1)
			var p_mid := crown + Vector3(cos(ang) * cr * 0.55, 0.95, sin(ang) * cr * 0.55)
			var p_tip := crown + Vector3(cos(ang) * cr * 1.18, -0.65, sin(ang) * cr * 1.18)
			var side := Vector3(-sin(ang), 0.0, cos(ang)) * 0.45
			_emit_tri(st, crown - side * 0.5, crown + side * 0.5, p_mid + side, leaf)
			_emit_tri(st, crown - side * 0.5, p_mid + side, p_mid - side, leaf)
			_emit_tri(st, p_mid - side, p_mid + side, p_tip, accent)
	elif shape == "weeping_willow":
		var top_y := th * 0.88
		_add_icoball(st, Vector3(0.0, top_y + 1.0, 0.0), Vector3(cr * 0.82, ch * 0.34, cr * 0.82), 8, 5, accent, leaf, 0.22, seed_val)
		for di in range(14):
			var ang := (float(di) / 14.0) * TAU
			var dist := cr * rng.randf_range(0.62, 1.02)
			var p_top := Vector3(cos(ang) * dist, top_y + 0.5, sin(ang) * dist)
			var p_bot := p_top + Vector3(cos(ang) * 0.25, -rng.randf_range(3.2, 5.6), sin(ang) * 0.25)
			_add_taper_tube(st, p_top, p_bot, 0.36, 0.12, 4, leaf, accent.darkened(0.1))
	elif shape == "umbrella_acacia":
		_add_icoball(st, Vector3(0.0, th * 0.96, 0.0), Vector3(cr, ch * 0.24, cr * 0.94), 9, 4, accent, leaf.darkened(0.12), 0.20, seed_val)
		for k in range(3):
			var ang := float(k) * 2.1
			_add_icoball(st, Vector3(cos(ang) * cr * 0.55, th * 0.86, sin(ang) * cr * 0.55), Vector3(cr * 0.58, ch * 0.20, cr * 0.58), 7, 4, accent, leaf, 0.22, seed_val + k * 7)
	elif shape == "birch_clump":
		for k in range(5):
			var ang := float(k) * 1.25 + rng.randf_range(-0.2, 0.2)
			var off := Vector3(cos(ang) * cr * 0.32, th * rng.randf_range(0.76, 1.08), sin(ang) * cr * 0.32)
			_add_icoball(st, off, Vector3(cr * rng.randf_range(0.45, 0.65), ch * rng.randf_range(0.28, 0.42), cr * rng.randf_range(0.45, 0.65)), 7, 4, accent, leaf, 0.22, seed_val + k * 17)
	elif shape == "gnarled_alpine":
		for k in range(4):
			var off := Vector3(rng.randf_range(-cr * 0.45, cr * 0.45), th * rng.randf_range(0.70, 1.05), rng.randf_range(-cr * 0.45, cr * 0.45))
			_add_icoball(st, off, Vector3(cr * 0.52, ch * 0.30, cr * 0.48), 7, 4, accent, leaf.darkened(0.1), 0.28, seed_val + k * 11)
	else:
		# broad_oak, autumn_maple, cherry_blossom
		_add_icoball(st, Vector3(0.0, th * 0.96, 0.0), Vector3(cr * 0.78, ch * 0.48, cr * 0.74), 8, 5, accent, leaf, 0.24, seed_val)
		for k in range(5):
			var ang := (float(k) / 5.0) * TAU + rng.randf_range(-0.2, 0.2)
			var off := Vector3(cos(ang) * cr * 0.48, th * rng.randf_range(0.74, 1.04), sin(ang) * cr * 0.48)
			_add_icoball(st, off, Vector3(cr * 0.48, ch * 0.34, cr * 0.46), 7, 4, accent if k % 2 == 0 else leaf.lightened(0.08), leaf.darkened(0.08), 0.22, seed_val + k * 23)

	return st.commit()

# ---------------------------------------------------------------------------
# 50 DISTINCT STONES & ROCKS
# ---------------------------------------------------------------------------

static func build_stone_mesh(def: Dictionary, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var shape := str(def.get("shape", "boulder"))
	var base := _hex(str(def.get("baseColor", "#70747a")))
	var accent := _hex(str(def.get("accentColor", "#9aa0a6")))
	var sx := float(def.get("scaleX", 1.8))
	var sy := float(def.get("scaleY", 1.2))
	var sz := float(def.get("scaleZ", 1.6))

	if shape == "basalt_hex":
		for k in range(5):
			var ang := float(k) * 1.28
			var dist := 0.0 if k == 0 else rng.randf_range(0.45, 0.85) * sx * 0.55
			var h := sy * (1.0 if k == 0 else rng.randf_range(0.42, 0.88))
			_add_hex_prism(st, Vector3(cos(ang) * dist, h * 0.4, sin(ang) * dist), sx * rng.randf_range(0.24, 0.38), h, base, accent)
	elif shape == "layered_shale":
		for l in range(4):
			var f := float(l) / 3.0
			var sc := lerpf(1.0, 0.62, f)
			_add_box(st, Vector3(rng.randf_range(-0.15, 0.15), f * sy * 0.65, rng.randf_range(-0.15, 0.15)), Vector3(sx * sc, sy * 0.28, sz * sc), base.lerp(accent, f * 0.7), rng.randf_range(-0.3, 0.3))
	elif shape == "slab":
		_add_icoball(st, Vector3.ZERO, Vector3(sx * 0.62, sy * 0.42, sz * 0.62), 7, 4, accent, base, 0.22, seed_val)
	elif shape == "spire":
		_add_cone(st, Vector3(0.0, -sy * 0.25, 0.0), maxf(sx, sz) * 0.48, sy * 1.2, 6, base.darkened(0.14), accent, 0.0)
		_add_cone(st, Vector3(sx * 0.28, -sy * 0.25, sz * 0.15), maxf(sx, sz) * 0.28, sy * 0.78, 5, base, accent, 0.0)
	elif shape == "monolith":
		_add_hex_prism(st, Vector3(0.0, sy * 0.35, 0.0), maxf(sx, sz) * 0.44, sy, base, accent)
	elif shape == "arch_cluster":
		_add_hex_prism(st, Vector3(-sx * 0.32, sy * 0.32, 0.0), sx * 0.24, sy * 0.9, base, base.lightened(0.08))
		_add_hex_prism(st, Vector3(sx * 0.32, sy * 0.30, 0.0), sx * 0.22, sy * 0.86, base, base.lightened(0.08))
		_add_box(st, Vector3(0.0, sy * 0.74, 0.0), Vector3(sx * 0.96, sy * 0.34, sz * 0.52), accent, 0.05)
	elif shape == "moss_cap" or shape == "glacial_erratic":
		_add_icoball(st, Vector3.ZERO, Vector3(sx * 0.54, sy * 0.50, sz * 0.54), 8, 5, base.lightened(0.06), base.darkened(0.15), 0.24, seed_val)
		_add_icoball(st, Vector3(0.0, sy * 0.28, 0.0), Vector3(sx * 0.46, sy * 0.24, sz * 0.46), 7, 4, accent, accent.darkened(0.1), 0.16, seed_val + 11)
	elif shape == "river_cobble":
		_add_icoball(st, Vector3.ZERO, Vector3(sx * 0.56, sy * 0.42, sz * 0.52), 8, 5, accent, base, 0.10, seed_val)
		_add_icoball(st, Vector3(sx * 0.38, -sy * 0.12, sz * 0.28), Vector3(sx * 0.26, sy * 0.22, sz * 0.24), 6, 4, base, accent, 0.10, seed_val + 5)
	else:
		_add_icoball(st, Vector3.ZERO, Vector3(sx * 0.56, sy * 0.52, sz * 0.54), 7, 5, accent, base.darkened(0.12), 0.26, seed_val)

	return st.commit()

# ---------------------------------------------------------------------------
# 50 DISTINCT SMALL ENVIRONMENTAL DETAILS
# ---------------------------------------------------------------------------

static func build_detail_mesh(def: Dictionary, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var shape := str(def.get("shape", "grass_tuft"))
	var c1 := _hex(str(def.get("color", "#40702a")))
	var c2 := _hex(str(def.get("secondaryColor", "#70a840")))
	var h := float(def.get("height", 0.65))
	var r := float(def.get("radius", 0.35))

	if shape == "grass_tuft":
		for i in range(6):
			var yaw := (float(i) / 6.0) * TAU + rng.randf_range(-0.25, 0.25)
			var off := Vector3(cos(yaw) * r * 0.32, 0.0, sin(yaw) * r * 0.32)
			_add_blade(st, off, h * rng.randf_range(0.75, 1.18), 0.11, rng.randf_range(0.12, 0.28), yaw, c1, c2)
	elif shape == "fern_rosette":
		for i in range(8):
			var yaw := (float(i) / 8.0) * TAU
			_add_blade(st, Vector3.ZERO, h * rng.randf_range(0.75, 1.05), 0.26, r * 1.15, yaw, c1, c2)
	elif shape == "wildflower_cluster":
		for i in range(5):
			var yaw := (float(i) / 5.0) * TAU + rng.randf_range(-0.2, 0.2)
			var off := Vector3(cos(yaw) * r * 0.55, 0.0, sin(yaw) * r * 0.55)
			var fh := h * rng.randf_range(0.78, 1.15)
			_add_blade(st, off, fh, 0.07, 0.10, yaw, c1, c1.lightened(0.08))
			_add_icoball(st, off + Vector3(cos(yaw) * 0.09, fh, sin(yaw) * 0.09), Vector3(0.09, 0.06, 0.09), 5, 3, c2, c2.darkened(0.1), 0.12, seed_val + i)
	elif shape == "reed_stalk":
		for i in range(5):
			var yaw := float(i) * 1.25
			var off := Vector3(cos(yaw) * r * 0.48, 0.0, sin(yaw) * r * 0.48)
			var rh := h * rng.randf_range(0.82, 1.15)
			_add_taper_tube(st, off, off + Vector3(0.05, rh, 0.02), 0.032, 0.018, 4, c1, c1.lightened(0.08))
			_add_taper_tube(st, off + Vector3(0.04, rh * 0.72, 0.02), off + Vector3(0.05, rh * 0.94, 0.02), 0.065, 0.055, 5, c2, c2)
	elif shape == "mushroom_cap":
		for i in range(3):
			var off := Vector3(rng.randf_range(-r * 0.5, r * 0.5), 0.0, rng.randf_range(-r * 0.5, r * 0.5))
			var mh := h * rng.randf_range(0.65, 1.15)
			_add_taper_tube(st, off, off + Vector3(0.0, mh * 0.7, 0.0), 0.055, 0.038, 5, c1, c1)
			_add_cone(st, off + Vector3(0.0, mh * 0.62, 0.0), r * 0.55, mh * 0.48, 7, c2.darkened(0.1), c2, 0.02)
	elif shape == "fallen_log" or shape == "driftwood":
		_add_taper_tube(st, Vector3(-r * 0.8, h * 0.32, 0.0), Vector3(r * 0.8, h * 0.28, 0.12), h * 0.46, h * 0.36, 7, c1.darkened(0.12), c1)
		_add_icoball(st, Vector3(0.0, h * 0.62, 0.0), Vector3(r * 0.42, h * 0.18, h * 0.38), 6, 3, c2, c2.darkened(0.12), 0.15, seed_val)
	elif shape == "tree_stump":
		_add_taper_tube(st, Vector3(0.0, -0.05, 0.0), Vector3(0.0, h, 0.0), r * 0.92, r * 0.68, 8, c1.darkened(0.14), c1)
		_add_hex_prism(st, Vector3(0.0, h - 0.02, 0.0), r * 0.64, 0.06, c2, c2)
	elif shape == "stone_cairn":
		var cy := 0.0
		for i in range(4):
			var sr := r * lerpf(0.92, 0.34, float(i) / 3.0)
			var sh := h * lerpf(0.28, 0.18, float(i) / 3.0)
			_add_icoball(st, Vector3(0.0, cy + sh * 0.5, 0.0), Vector3(sr, sh * 0.65, sr * 0.88), 6, 3, c2 if i % 2 == 0 else c1, c1.darkened(0.1), 0.14, seed_val + i)
			cy += sh * 0.92
	elif shape == "lily_pad":
		_add_hex_prism(st, Vector3(0.0, 0.03, 0.0), r, 0.06, c1, c1.lightened(0.06))
		if c2 != c1:
			_add_icoball(st, Vector3(0.0, 0.11, 0.0), Vector3(r * 0.22, 0.12, r * 0.22), 6, 3, c2, c2.lightened(0.1), 0.15, seed_val)
	elif shape == "campfire_ring":
		for i in range(8):
			var ang := (float(i) / 8.0) * TAU
			_add_icoball(st, Vector3(cos(ang) * r, 0.14, sin(ang) * r), Vector3(0.20, 0.16, 0.18), 5, 3, c1, c1.darkened(0.2), 0.16, seed_val + i)
		_add_cone(st, Vector3(0.0, 0.04, 0.0), r * 0.32, h * 0.95, 5, c2.darkened(0.15), c2.lightened(0.25), 0.0)
	elif shape == "crystal_shard":
		for i in range(4):
			var ang := float(i) * 1.55
			var off := Vector3(cos(ang) * r * 0.35, 0.0, sin(ang) * r * 0.35)
			var ch := h * (1.0 if i == 0 else rng.randf_range(0.48, 0.82))
			_add_cone(st, off, r * rng.randf_range(0.22, 0.36), ch, 5, c1, c2, 0.0)
	elif shape == "stepping_stone":
		_add_hex_prism(st, Vector3(0.0, h * 0.4, 0.0), r, h, c1, c2)
	elif shape == "shrub_berry" or shape == "bush_clump":
		_add_icoball(st, Vector3(0.0, h * 0.42, 0.0), Vector3(r * 0.82, h * 0.48, r * 0.82), 7, 4, c1.lightened(0.06), c1.darkened(0.14), 0.25, seed_val)
		for bi in range(4):
			var ang := float(bi) * 1.58
			_add_icoball(st, Vector3(cos(ang) * r * 0.56, h * 0.56, sin(ang) * r * 0.56), Vector3(r * 0.24, r * 0.20, r * 0.24), 5, 3, c2, c2.darkened(0.1), 0.14, seed_val + bi)
	else:
		_add_icoball(st, Vector3(0.0, h * 0.4, 0.0), Vector3(r, h * 0.4, r), 6, 4, c1, c2, 0.2, seed_val)

	return st.commit()
