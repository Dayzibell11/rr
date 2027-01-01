extends RefCounted
## ไลบรารีสร้าง mesh / คอลลิชัน / วัสดุ  (หน่วยเป็นเมตร, UV เป็นเมตร)

class Surf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var t := PackedFloat32Array()
	var i := PackedInt32Array()
	var c := PackedColorArray()

const GROUP := {"acrylic": "plain", "steel": "metal"}   # เทคเจอร์ -> วัสดุรวม
const NOAO := Rect2(0.5, 0.5, 0, 0)

class MB:
	var s := {}
	var xf := Transform3D.IDENTITY

	func surf(m: String) -> Surf:
		if not s.has(m): s[m] = Surf.new()
		return s[m]

	func empty() -> bool: return s.is_empty()

	func raw(m: String, p: Array, nn: Vector3, tg: Vector3, uvs: Array, uv2s: Array) -> void:
		var q := surf(m)
		var b := q.v.size()
		nn = (xf.basis * nn).normalized()
		tg = (xf.basis * tg).normalized()
		for k in p.size():
			q.v.append(xf * (p[k] as Vector3)); q.n.append(nn); q.uv.append(uvs[k]); q.uv2.append(uv2s[k])
			q.t.append_array([tg.x, tg.y, tg.z, 1.0])
		for k in range(1, p.size() - 1): q.i.append_array([b, b + k + 1, b + k])

	## a=ซ้ายล่าง b=ขวาล่าง c=ขวาบน d=ซ้ายบน เมื่อมองจากด้านหน้า
	func quad(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv0 := Vector2.ZERO, ao := NOAO) -> void:
		var w := a.distance_to(b); var w2 := d.distance_to(c); var h := a.distance_to(d)
		var nn := (b - a).cross(d - a)
		if nn.length_squared() < 1e-10: nn = (c - b).cross(d - b)
		var tg := b - a if w > 0.001 else c - d
		var o := (w - w2) * 0.5
		raw(m, [a, b, c, d], nn, tg, [Vector2(uv0.x, -uv0.y), Vector2(uv0.x + w, -uv0.y), Vector2(uv0.x + o + w2, -uv0.y - h), Vector2(uv0.x + o, -uv0.y - h)],
			[ao.position, Vector2(ao.end.x, ao.position.y), ao.end, Vector2(ao.position.x, ao.end.y)])

	## เหมือน quad แต่กลับด้านให้เองตามทิศ n
	func quadn(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uv0 := Vector2.ZERO, ao := NOAO) -> void:
		var nn := (b - a).cross(d - a)
		if nn.length_squared() < 1e-10: nn = (c - b).cross(d - b)
		if nn.dot(n) < 0: quad(m, b, a, d, c, uv0, ao)
		else: quad(m, a, b, c, d, uv0, ao)

	## รูปจาก atlas (r = UV 0..1)
	func image(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Rect2) -> void:
		raw(m, [a, b, c, d], (b - a).cross(d - a), b - a, [Vector2(r.position.x, r.end.y), r.end, Vector2(r.end.x, r.position.y), r.position], [Vector2(.5, .5), Vector2(.5, .5), Vector2(.5, .5), Vector2(.5, .5)])

	func box(m: String, c: Vector3, sz: Vector3, yaw := 0.0) -> void:
		var old := xf
		xf = xf * Transform3D(Basis(Vector3.UP, yaw), c)
		var x := sz.x / 2; var y := sz.y / 2; var z := sz.z / 2
		quad(m, Vector3(-x, -y, z), Vector3(x, -y, z), Vector3(x, y, z), Vector3(-x, y, z))
		quad(m, Vector3(x, -y, -z), Vector3(-x, -y, -z), Vector3(-x, y, -z), Vector3(x, y, -z))
		quad(m, Vector3(x, -y, z), Vector3(x, -y, -z), Vector3(x, y, -z), Vector3(x, y, z))
		quad(m, Vector3(-x, -y, -z), Vector3(-x, -y, z), Vector3(-x, y, z), Vector3(-x, y, -z))
		quad(m, Vector3(-x, y, z), Vector3(x, y, z), Vector3(x, y, -z), Vector3(-x, y, -z))
		quad(m, Vector3(-x, -y, -z), Vector3(x, -y, -z), Vector3(x, -y, z), Vector3(-x, -y, z))
		xf = old

	## แท่งระหว่างจุดสองจุด
	func bar(m: String, a: Vector3, b: Vector3, w: float, h := -1.0) -> void:
		if h < 0: h = w
		var d := b - a; var old := xf; var z := d.normalized()
		var up := Vector3.UP if absf(z.y) < 0.98 else Vector3.RIGHT
		var x := up.cross(z).normalized(); var y := z.cross(x)
		xf = xf * Transform3D(Basis(x, y, z), (a + b) / 2)
		box(m, Vector3.ZERO, Vector3(w, h, d.length()))
		xf = old

	func cyl(m: String, c: Vector3, r: float, h: float, seg := 10, r2 := -1.0, cap := true) -> void:
		if r2 < 0: r2 = r
		var q := surf(m); var b := q.v.size()
		for k in seg + 1:
			var a := TAU * k / seg; var d := Vector3(cos(a), 0, sin(a)); var nn := (xf.basis * (d + Vector3.UP * (r - r2) / maxf(h, .001))).normalized(); var tg := (xf.basis * Vector3(sin(a), 0, -cos(a))).normalized()
			for e in 2:
				q.v.append(xf * (c + d * (r if e == 0 else r2) + Vector3.UP * h * e)); q.n.append(nn); q.uv.append(Vector2(-a * r, -h * e)); q.uv2.append(Vector2(.5, .5)); q.t.append_array([tg.x, tg.y, tg.z, 1.0])
		for k in seg:
			var j := b + k * 2
			q.i.append_array([j, j + 2, j + 1, j + 1, j + 2, j + 3])
		if cap:
			var top := []; var bot := []; var uvt := []; var mid := []
			for k in seg:
				var a := TAU * k / seg
				top.append(c + Vector3(cos(-a) * r2, h, sin(-a) * r2)); bot.append(c + Vector3(cos(a) * r, 0, sin(a) * r)); uvt.append(Vector2(cos(a), sin(a)) * r); mid.append(Vector2(.5, .5))
			if r2 > .01: raw(m, top, Vector3.UP, Vector3.RIGHT, uvt, mid)
			raw(m, bot, Vector3.DOWN, Vector3.RIGHT, uvt, mid)

	func ball(m: String, c: Vector3, r: float, seg := 10, sy := 1.0) -> void:
		var q := surf(m); var b := q.v.size(); var rs := seg / 2
		for j in rs + 1:
			for k in seg + 1:
				var p := PI * j / rs; var a := TAU * k / seg; var d := Vector3(sin(p) * cos(a), cos(p), sin(p) * sin(a))
				q.v.append(xf * (c + d * r * Vector3(1, sy, 1))); q.n.append((xf.basis * d).normalized()); q.uv.append(Vector2(-a, p) * r); q.uv2.append(Vector2(.5, .5))
				var tg := (xf.basis * Vector3(sin(a), 0, -cos(a))).normalized(); q.t.append_array([tg.x, tg.y, tg.z, 1.0])
		for j in rs:
			for k in seg:
				var i := b + j * (seg + 1) + k
				q.i.append_array([i, i + seg + 1, i + 1, i + 1, i + seg + 1, i + seg + 2])

	## รูปหลายเหลี่ยมแนวราบ (พิกัด XZ)
	func poly(m: String, pts: PackedVector2Array, y: float, up := true, ao := false, uvrot := 0.0) -> void:
		var idx := Geometry2D.triangulate_polygon(pts)
		var q := surf(m); var b := q.v.size()
		var nn := (xf.basis * (Vector3.UP if up else Vector3.DOWN)).normalized(); var tg := (xf.basis * Vector3(cos(uvrot), 0, -sin(uvrot))).normalized()
		for k in pts.size():
			var p := pts[k]; q.v.append(xf * Vector3(p.x, y, p.y)); q.n.append(nn); q.uv.append(p.rotated(uvrot))
			q.uv2.append([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][k] if ao and pts.size() == 4 else Vector2(.5, .5)); q.t.append_array([tg.x, tg.y, tg.z, 1.0])
		for k in range(0, idx.size(), 3):
			var A := pts[idx[k]]; var B := pts[idx[k + 1]]; var C := pts[idx[k + 2]]
			# มองจากบน (x ขวา, z ลง): cross > 0 = ตามเข็ม = หน้าบนใน Godot
			var cw := (B - A).cross(C - A) > 0
			if cw == up: q.i.append_array([b + idx[k], b + idx[k + 1], b + idx[k + 2]])
			else: q.i.append_array([b + idx[k], b + idx[k + 2], b + idx[k + 1]])

	func rect(m: String, x0: float, z0: float, x1: float, z1: float, y: float, uvrot := 0.0) -> void:
		poly(m, PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]), y, true, false, uvrot)

	## รวมวัสดุสีพื้นที่ใช้เทคเจอร์เดียวกันเป็นผิวเดียว (สีอยู่ใน vertex color) เพื่อลด draw call
	func merged() -> Dictionary:
		var out := {}
		for m in s:
			var d: Array = MATS[m]; var g: String = GROUP.get(d[0], "") if d.size() < 7 else ""; var q: Surf = s[m]
			if g == "": out[m] = q; continue
			if not out.has(g): out[g] = Surf.new()
			var o: Surf = out[g]; var b := o.v.size(); o.v.append_array(q.v); o.n.append_array(q.n); o.uv2.append_array(q.uv2); o.t.append_array(q.t)
			for u in q.uv: o.uv.append(u)
			var c := Color(d[3]); var cs := PackedColorArray(); cs.resize(q.v.size()); cs.fill(c); o.c.append_array(cs)
			var ix := q.i.duplicate(); for k in ix.size(): ix[k] += b
			o.i.append_array(ix)
		return out

	func mesh(mats: Dictionary) -> ArrayMesh:
		var am := ArrayMesh.new(); var ss := merged()
		for m in ss:
			var q: Surf = ss[m]
			if q.i.is_empty(): continue
			var a := []; a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = q.v; a[Mesh.ARRAY_NORMAL] = q.n; a[Mesh.ARRAY_TANGENT] = q.t; a[Mesh.ARRAY_TEX_UV] = q.uv; a[Mesh.ARRAY_TEX_UV2] = q.uv2; a[Mesh.ARRAY_INDEX] = q.i
			if not q.c.is_empty(): a[Mesh.ARRAY_COLOR] = q.c
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			if not mats.has(m): push_error("no material " + m)
			am.surface_set_material(am.get_surface_count() - 1, mats[m]); am.surface_set_name(am.get_surface_count() - 1, m)
		return am

class Col:
	var f := PackedVector3Array()
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void: f.append_array([a, b, c, a, c, d])
	func box(c: Vector3, sz: Vector3, yaw := 0.0) -> void:
		var t := Transform3D(Basis(Vector3.UP, yaw), c); var p := []
		for k in 8: p.append(t * (sz * 0.5 * Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1)))
		for q in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5], [2, 3, 7, 6], [0, 1, 5, 4]]: quad(p[q[0]], p[q[1]], p[q[2]], p[q[3]])
	func poly(pts: PackedVector2Array, y: float) -> void:
		var idx := Geometry2D.triangulate_polygon(pts)
		for k in idx: f.append(Vector3(pts[k].x, y, pts[k].y))
	func shape() -> ConcavePolygonShape3D:
		var s := ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(f); return s

## ---------- วัสดุ ----------
## ชื่อ: [เทคเจอร์, ขนาดลายเป็นเมตร, ใช้ normal map, สี, roughness, metallic, ตัวเลือก]
const MATS := {
	"plain": ["acrylic", 2.0, false, "#ffffff", .55, 0, "vc"], "metal": ["steel", .6, false, "#ffffff", .4, .3, "vc"],
	"plaster": ["plaster", 2.5, true, "#e6dcc8", .92, 0], "wallpaint": ["wallpaint", 2.5, true, "#fdfaf0", .85, 0], "dado": ["wallpaint", 2.5, true, "#b9d3cf", .6, 0], "skirt": ["darkwood", .8, false, "#a89684", .6, 0],
	"stone": ["stone", 1.6, true, "#ffffff", .85, 0], "trim": ["plaster", 2.0, true, "#ebe7de", .8, 0], "terrazzo": ["terrazzo", 2.0, false, "#ffffff", .28, 0], "granito": ["granito", 1.2, true, "#ffffff", .2, 0],
	"woodfloor": ["woodfloor", 1.8, true, "#ffffff", .4, 0], "maple": ["maple", 2.4, false, "#ffffff", .22, 0], "carpet": ["carpet", 1.0, true, "#ffffff", 1, 0], "redcarpet": ["fabric", .5, true, "#9c1f2c", 1, 0],
	"ceiltile": ["ceiltile", 1.2, true, "#ffffff", .95, 0], "ceilplain": ["wallpaint", 2.5, false, "#ffffff", .95, 0], "walltile": ["walltile", 1.2, true, "#ffffff", .2, 0], "wcfloor": ["wcfloor", 1.2, true, "#ffffff", .45, 0],
	"rooforange": ["rooforange", 2.4, "roof_n", "#ffffff", .8, 0], "roofnavy": ["roofnavy", 2.4, "roof_n", "#ffffff", .7, 0], "metalroof": ["metalroof", 2.0, true, "#d5d9dd", .4, .4], "concrete": ["concrete", 4.0, true, "#d8d4cc", .95, 0], "solar": ["solar", 1.0, false, "#ffffff", .15, .3, "img"],
	"asphalt": ["asphalt", 4.0, true, "#c4c4c8", .95, 0], "pavers": ["pavers", 2.4, true, "#cfc8bb", .9, 0], "redpave": ["redpave", 1.6, true, "#ffffff", .9, 0], "brick": ["brick", 1.0, true, "#ffffff", .9, 0], "stonedark": ["pavers", 1.6, true, "#a08c74", .9, 0],
	"grass": ["grass", 3.0, true, "#c9c8a8", 1, 0], "turf_a": ["turf", 2.0, true, "#ffffff", 1, 0], "turf_b": ["turf", 2.0, true, "#c3d6b8", 1, 0], "rubber": ["rubber", 2.0, true, "#ffffff", .95, 0], "farground": ["grass", 14.0, false, "#9a9a78", 1, 0],
	"court_blue": ["acrylic", 3.0, true, "#2f6fb8", .8, 0], "court_green": ["acrylic", 3.0, true, "#3c8f6b", .8, 0], "line": ["acrylic", 3.0, false, "#ffffff", .7, 0], "lineyellow": ["acrylic", 3.0, false, "#f2c230", .7, 0], "lineblack": ["acrylic", 3.0, false, "#2b2b30", .5, 0],
	"pooltile": ["pooltile", 1.2, true, "#ffffff", .3, 0], "laminate": ["laminate", 1.0, false, "#ffffff", .45, 0], "darkwood": ["darkwood", 1.0, true, "#ffffff", .4, 0], "steel": ["steel", .6, false, "#ffffff", .35, .7], "alu": ["steel", .6, false, "#f3f3f1", .5, .15],
	"white": ["acrylic", 1.5, false, "#f6f6f3", .5, 0], "grey": ["acrylic", 1.5, false, "#8d9398", .6, 0], "dark": ["acrylic", 1.5, false, "#2c2e33", .5, 0], "red": ["acrylic", 1.5, false, "#c8322f", .5, 0], "blue": ["acrylic", 1.5, false, "#2b5fb0", .5, 0], "green": ["acrylic", 1.5, false, "#3a9152", .5, 0], "yellow": ["acrylic", 1.5, false, "#f0bf33", .5, 0], "orange": ["acrylic", 1.5, false, "#e67a2e", .5, 0], "gold": ["steel", .6, false, "#e2b64a", .3, .8], "pink": ["acrylic", 1.5, false, "#e29ab0", .6, 0], "skin": ["acrylic", 1.5, false, "#e5bd97", .8, 0],
	"fab_blue": ["fabric", .4, true, "#33558f", 1, 0], "fab_red": ["fabric", .4, true, "#a52c38", 1, 0], "fab_green": ["fabric", .4, true, "#4f8a68", 1, 0], "fab_beige": ["fabric", .4, true, "#d9c8a5", 1, 0], "fab_navy": ["fabric", .4, true, "#22305a", 1, 0], "fab_white": ["fabric", .4, true, "#ffffff", 1, 0], "canopy": ["fabric", .8, true, "#ffffff", .8, 0, "two"],
	"leaves": ["leaves", 0, false, "#a9b596", .9, 0, "leaf"], "frond": ["frond", 0, false, "#b9bf9f", .8, 0, "leaf"], "hedge": ["hedge", 1.2, true, "#c4cbb0", 1, 0], "bark": ["bark", 1.0, true, "#ffffff", 1, 0], "palmbark": ["palmbark", 1.2, true, "#ffffff", 1, 0],
	"books": ["books", 0, false, "#ffffff", .8, 0], "city": ["city", 24.0, false, "#dad6cd", .9, 0], "atlas": ["atlas", 0, false, "#ffffff", .7, 0], "screen": ["atlas", 0, false, "#ffffff", .3, 0, "emit"],
	"glass": ["", 1, false, "#b9d6dc2e", .06, .1, "glass"], "glassgreen": ["", 1, false, "#7fc3bd70", .08, .1, "glass"], "glassfar": ["", 1, false, "#5d7486", .12, .5, "two"], "water": ["", 3.0, "water_n", "#3fb4dcb0", .05, .1, "water"],
	"lamp": ["", 1, false, "#ffffff", .5, 0, "lamp"], "blob": ["", 1, false, "#00000078", 1, 0, "blob"],
}

static func make_mats() -> Dictionary:
	var out := {}
	# แผ่น AO สำหรับมุมห้อง (ใช้ผ่าน UV2) และเงาใต้เฟอร์นิเจอร์
	var ao := Image.create(64, 64, true, Image.FORMAT_L8); var bl := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var e := 1.0
			for d in [x, 63 - x, y, 63 - y]: e *= 1.0 - 0.42 * exp(-float(d) / 4.5)
			ao.set_pixel(x, y, Color(e, e, e))
			var q := Vector2(absf(x - 31.5), absf(y - 31.5)) / 31.5
			bl.set_pixel(x, y, Color(1, 1, 1, (1 - smoothstep(.35, 1.0, q.x)) * (1 - smoothstep(.35, 1.0, q.y))))
	ao.generate_mipmaps(); bl.generate_mipmaps()
	var aot := ImageTexture.create_from_image(ao); var blt := ImageTexture.create_from_image(bl)
	ResourceSaver.save(aot, "res://materials/_ao.res"); aot.take_over_path("res://materials/_ao.res"); ResourceSaver.save(blt, "res://materials/_blob.res"); blt.take_over_path("res://materials/_blob.res")
	for k in MATS:
		var d: Array = MATS[k]; if d.size() < 7 and GROUP.has(d[0]): continue
		var m := StandardMaterial3D.new(); var o: String = d[6] if d.size() > 6 else ""
		m.albedo_color = Color(d[3]); m.roughness = d[4]; m.metallic = d[5]; m.metallic_specular = .4
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if d[0] != "": m.albedo_texture = load("res://tex/%s.webp" % d[0])
		if d[1] > 0: m.uv1_scale = Vector3.ONE / float(d[1])
		if d[2]:
			m.normal_enabled = true; m.normal_texture = load("res://tex/%s.webp" % (d[2] if d[2] is String else d[0] + "_n"))
		if o == "vc": m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
		if o == "" or o == "vc":
			m.ao_enabled = true; m.ao_texture = aot; m.ao_on_uv2 = true; m.ao_light_affect = .55
		match o:
			"two": m.cull_mode = BaseMaterial3D.CULL_DISABLED
			"leaf":
				m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = .42; m.backlight_enabled = true; m.backlight = Color(.14, .18, .05)
			"glass":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED
			"water": m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.normal_scale = .5
			"lamp": m.emission_enabled = true; m.emission = Color("#fff6e0"); m.emission_energy_multiplier = 1.6
			"emit": m.emission_enabled = true; m.emission_texture = m.albedo_texture; m.emission = Color.BLACK; m.emission_energy_multiplier = .75
			"blob":
				m.albedo_texture = blt; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.render_priority = -1
		m.resource_name = k
		ResourceSaver.save(m, "res://materials/%s.tres" % k); m.take_over_path("res://materials/%s.tres" % k)
		out[k] = m
	return out
