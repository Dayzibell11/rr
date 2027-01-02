extends SceneTree
## ตัวสร้างแผนที่ทั้งหมด -> materials/*.tres  props/*.res  map/*.scn  map/school.tscn  map/rooms.json
## รัน:  godot --path . -s tools/build/build_map.gd     (ต้องมีจอ/GPU ไม่ใช้ --headless)
const Lib := preload("lib.gd")
const MB := preload("lib.gd").MB
const Rooms := preload("rooms.gd")
const Props := preload("props.gd")
const FH := 3.9      # ความสูงต่อชั้น
const CH := 3.4      # ความสูงฝ้า
const BASE := 0.15
const T := 0.2       # ความหนาผนัง
const NEAR := 38.0   # ระยะแสดงห้องภายใน
const NEAR_ITEM := 24.0
const LC := 3.2      # ความกว้างทางเดินในอาคารที่ต่อไปยังสะพานเชื่อม
const LINK := 1      # ชั้นที่มีสะพานเชื่อม (1 = ชั้น 2)

var mats := {}; var props := {}; var atlas := {}; var R: Rooms
var index := []      # รายชื่อห้องสำหรับเมนูวาร์ป
var school: Node3D
var font: Font

class Bld:
	var id := ""; var name := ""; var no := 0; var y0 := 0.15; var floors := 4
	var shell := MB_.new(); var hall := []; var hallfar := []; var col := []; var rooms := []; var doors := []; var labels := []; var items := []; var hall_lights := []
	func _init(i: String, n: String, k: int, f: int) -> void:
		id = i; name = n; no = k; floors = f
		for q in f: hall.append(MB_.new()); hallfar.append(MB_.new()); col.append(Col_.new()); items.append({})
const MB_ := preload("lib.gd").MB
const Col_ := preload("lib.gd").Col

func v3(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
func yaw_of(f: Vector2) -> float: return atan2(f.x, f.y)
func yaw_x(d: Vector2) -> float: return atan2(-d.y, d.x)

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	atlas = JSON.parse_string(FileAccess.get_file_as_string("res://map/atlas.json")); mats = Lib.make_mats(); font = load("res://fonts/Kanit-SemiBold.ttf")
	var P := Props.new(); P.atlas = atlas; P.mats = mats; props = P.build()
	R = Rooms.new(); R.props = props; R.atlas = atlas
	school = Node3D.new(); school.name = "School"
	bake = "dump" in OS.get_cmdline_user_args(); Lib.LM.on = true
	if bake: _dump_start()
	elif FileAccess.file_exists("res://tools/build/light_inst.bin"): inst_light = FileAccess.get_file_as_bytes("res://tools/build/light_inst.bin")
	_academic(); _gym(); _small(); _site()
	if bake: _dump_end()
	elif inst_light.size() != inst_i: push_error("แสงอบไม่ตรงกับแผนที่ (%d/%d ชิ้น) ให้รัน tools/bake.sh ใหม่" % [inst_light.size(), inst_i])
	var ps := PackedScene.new(); ps.pack(school); ResourceSaver.save(ps, "res://map/school.tscn")
	FileAccess.open("res://map/rooms.json", FileAccess.WRITE).store_string(JSON.stringify(index))
	print("สร้างเสร็จ: ", index.size(), " ห้อง  ", Time.get_ticks_msec() - t0, " ms"); quit()

# ================= ส่งออกให้ตัวอบแสง (tools/bake_light.cpp) =================
var bake := false; var inst_light := PackedByteArray(); var inst_i := 0; var D: FileAccess; var dm := {}; var dmats := []
func _dump_start() -> void: D = FileAccess.open("res://tools/build/bake.bin", FileAccess.WRITE)
func _dump_mesh(m: Mesh) -> int:
	if dm.has(m): return dm[m]
	var n := dm.size(); dm[m] = n; var vs := PackedVector3Array(); var ms := PackedInt32Array()
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c = a[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var k := m.surface_get_material(i).resource_name; var base := _dump_mat(k)
		for q in range(0, ix.size(), 3):
			vs.append(v[ix[q]]); vs.append(v[ix[q + 1]]); vs.append(v[ix[q + 2]]); var g := 255
			if c and k in ["plain", "metal"]: g = int(clampf((c[ix[q]] as Color).srgb_to_linear().get_luminance(), 0, 1) * 255)
			ms.append(base | g << 8)
	D.store_32(1); D.store_32(ms.size()); D.store_buffer(vs.to_byte_array()); D.store_buffer(ms.to_byte_array()); return n
func _dump_mat(k: String) -> int:
	for i in dmats.size(): if dmats[i][0] == k: return i
	var m: StandardMaterial3D = mats[k]; var g := m.albedo_color.srgb_to_linear().get_luminance()
	if m.albedo_texture and k != "blob":
		var im := m.albedo_texture.get_image().duplicate() as Image
		if im.is_compressed(): im.decompress()
		im.clear_mipmaps(); im.resize(8, 8, Image.INTERPOLATE_TRILINEAR); var t := 0.0
		for p in 64: t += im.get_pixel(p % 8, p / 8).srgb_to_linear().get_luminance() / 64
		g *= t
	var o: String = Lib.MATS[k][6] if Lib.MATS[k].size() > 6 else ""; dmats.append([k, g, {"glass": 1, "blob": 1, "water": 1, "leaf": 2}.get(o, 0)]); return dmats.size() - 1
func _dump_inst(m: Mesh, ts: Array, lit: bool) -> void:
	var n := _dump_mesh(m); var b := m.get_aabb(); D.store_32(2); D.store_32(n); D.store_32(ts.size()); D.store_32(1 if lit else 0)
	for v in [b.position, b.size]: D.store_float(v.x); D.store_float(v.y); D.store_float(v.z)
	for t: Transform3D in ts: for q in [t.basis.x, t.basis.y, t.basis.z, t.origin]: D.store_float(q.x); D.store_float(q.y); D.store_float(q.z)
func _dump_end() -> void:
	D.store_32(3); D.store_32(Lib.LM.rec.size() / 16); D.store_buffer(Lib.LM.rec.to_byte_array()); D.store_32(4); D.store_32(dmats.size())
	for m in dmats: D.store_float(m[1]); D.store_32(m[2])
	if "names" in OS.get_cmdline_user_args(): print(dmats.map(func(m): return m[0]))
	D.store_32(0); D.close(); print("  แสงอบ: ", Lib.LM.rec.size() / 16, " ระนาบ สูง ", Lib.LM.ny, " พิกเซล  ของ ", inst_i, " ชิ้น")

# ================= ผนัง =================
## A->B, P = ทิศด้านใน. ops: {s,w,y0,y1,k}  k = door/glassdoor/gap/win/arch
func wall(b: Bld, fl: int, A: Vector2, Bp: Vector2, P: Vector2, y: float, c: Dictionary, ops: Array) -> void:
	var len := A.distance_to(Bp); var d := (Bp - A) / len
	ops.sort_custom(func(a, e): return a.s < e.s)
	_face(c.mbp, c.mp, A, d, len, P, T / 2, y, y + c.hp, y, ops)
	if c.has("skirt"): _face(c.mbp, "skirt", A, d, len, P, T / 2 + .012, y, y + .1, y, ops)
	if c.get("mn", "") != "": _face(c.mbn, c.mn, A, d, len, -P, T / 2, y + c.get("yn", 0.0), y + c.hn, y, ops)
	var col: Lib.Col = b.col[fl]; var x := 0.0; var yaw := yaw_x(d); var top: float = maxf(c.hp, c.hn)
	for o in ops:
		if o.k in ["door", "gap", "glassdoor"]:
			var a: float = o.s - o.w / 2
			if a > x + .01: col.box(v3(A + d * (x + a) / 2, y + top / 2), Vector3(a - x, top, T), yaw)
			if top - o.y1 > .05: col.box(v3(A + d * o.s, y + (o.y1 + top) / 2), Vector3(o.w, top - o.y1, T), yaw)
			x = o.s + o.w / 2
	if len > x + .01: col.box(v3(A + d * (x + len) / 2, y + top / 2), Vector3(len - x, top, T), yaw)
	for o in ops: _opening(b, fl, A, d, P, y, c, o)

func _face(mb: MB, mat: String, A: Vector2, d: Vector2, len: float, N: Vector2, off: float, y0: float, y1: float, y: float, ops: Array) -> void:
	var base := A + N * off; var flip := d.dot(Vector2(N.y, -N.x)) < 0
	var strip := func(xa: float, xb: float, ya: float, yb: float) -> void:
		ya = maxf(ya, y0); yb = minf(yb, y1)
		if xb - xa < .004 or yb - ya < .004: return
		var p := base + d * (xb if flip else xa); var q := base + d * (xa if flip else xb); var u := len - xb if flip else xa
		mb.quad(mat, v3(p, ya), v3(q, ya), v3(q, yb), v3(p, yb), Vector2(u, ya))
	var x := 0.0
	for o in ops:
		strip.call(x, o.s - o.w / 2, y0, y1); strip.call(o.s - o.w / 2, o.s + o.w / 2, y0, y + o.y0); strip.call(o.s - o.w / 2, o.s + o.w / 2, y + o.y1, y1); x = o.s + o.w / 2
	strip.call(x, len, y0, y1)

func obar(mb: MB, mat: String, A: Vector2, d: Vector2, s0: float, s1: float, y0: float, y1: float, th: float, off := 0.0) -> void:
	var n := Vector2(-d.y, d.x); mb.box(mat, v3(A + d * (s0 + s1) / 2 + n * off, (y0 + y1) / 2), Vector3(absf(s1 - s0), y1 - y0, th), yaw_x(d))

func _opening(b: Bld, fl: int, A: Vector2, d: Vector2, P: Vector2, y: float, c: Dictionary, o: Dictionary) -> void:
	var x0: float = o.s - o.w / 2; var x1: float = o.s + o.w / 2; var ya: float = y + o.y0; var yb: float = y + o.y1; var h := T / 2; var jm: String = c.get("mn", "") if c.get("mn", "") != "" else c.mp; var sh := b.shell
	var p0 := A + d * x0; var p1 := A + d * x1
	sh.quadn(jm, v3(p0 - P * h, ya), v3(p0 + P * h, ya), v3(p0 + P * h, yb), v3(p0 - P * h, yb), v3(d, 0)); sh.quadn(jm, v3(p1 - P * h, ya), v3(p1 + P * h, ya), v3(p1 + P * h, yb), v3(p1 - P * h, yb), v3(-d, 0))
	sh.quadn(jm, v3(p0 - P * h, yb), v3(p1 - P * h, yb), v3(p1 + P * h, yb), v3(p0 + P * h, yb), Vector3.DOWN)
	if o.y0 > .01: sh.quadn("trim", v3(p0 - P * h, ya), v3(p1 - P * h, ya), v3(p1 + P * h, ya), v3(p0 + P * h, ya), Vector3.UP)
	if o.k == "gap": return
	var fr := "darkwood" if o.k == "door" else "alu"; var f := .055
	obar(sh, fr, A, d, x0, x0 + f, ya, yb, T * .5); obar(sh, fr, A, d, x1 - f, x1, ya, yb, T * .5); obar(sh, fr, A, d, x0 + f, x1 - f, yb - f, yb, T * .5)
	var G: MB = c.get("gm", b.hall[fl]); var Gf: MB = c.get("gf", b.hallfar[fl])
	var pane := func(m: MB, mat: String, a: float, e: float, q0: float, q1: float, off: float) -> void:
		var u := A + d * a - P * off; var w := A + d * e - P * off; m.quadn(mat, v3(u, q0), v3(w, q0), v3(w, q1), v3(u, q1), v3(-P, 0))
	if o.k in ["win", "arch", "blind"]:
		obar(sh, fr, A, d, x0 + f, x1 - f, ya, ya + f, T * .5)
		var m := maxi(1, int(round(o.w / .85)))
		for k in range(1, m): var xx: float = x0 + o.w * k / m; obar(sh, fr, A, d, xx - .022, xx + .022, ya + f, yb - f, T * .35)
		if o.y1 - o.y0 > 1.45: obar(sh, fr, A, d, x0 + f, x1 - f, yb - .5, yb - .46, T * .35)
		pane.call(G, "glass", x0, x1, ya, yb, .0); pane.call(Gf, "glassfar", x0, x1, ya, yb, .03)
		if o.k == "arch": # โค้งครึ่งวงกลมด้านนอก
			var r: float = o.w / 2; var n := 7; var base := A - P * (h + .006); var cc := x0 + r
			for k in n * 2:
				var a0 := PI * k / (n * 2); var a1 := PI * (k + 1) / (n * 2); var q0 := Vector2(cc - cos(a0) * r, yb - r + sin(a0) * r); var q1 := Vector2(cc - cos(a1) * r, yb - r + sin(a1) * r)
				sh.quadn(c.mn, v3(base + d * q0.x, q0.y), v3(base + d * q1.x, q1.y), v3(base + d * q1.x, yb + .01), v3(base + d * q0.x, yb + .01), v3(-P, 0), Vector2(x0, yb))
				var e0 := Vector2(cc - cos(a0) * (r + .16), yb - r + sin(a0) * (r + .16)); var e1 := Vector2(cc - cos(a1) * (r + .16), yb - r + sin(a1) * (r + .16)); var bb := A - P * (h + .03)
				sh.quadn("trim", v3(bb + d * q0.x, q0.y), v3(bb + d * q1.x, q1.y), v3(bb + d * e1.x, e1.y), v3(bb + d * e0.x, e0.y), v3(-P, 0))
	else: # ประตู
		pane.call(Gf, "glassfar" if o.k == "glassdoor" else "darkwood", x0, x1, ya, yb, .0)
		var nl := 2 if o.w > 1.3 else 1; var k := "doorglass" if o.k == "glassdoor" else ("door80" if nl == 2 else "door100"); var lw: float = {"doorglass": 1.1, "door80": .8, "door100": 1.0}[k]; var iw: float = o.w - f * 2
		for e in nl:
			var dd := d if e == 0 else -d; var hp := A + d * ((x0 + f) if e == 0 else (x1 - f)); var yw := yaw_x(dd); var t := Basis(Vector3.UP, yw + PI / 2).x
			b.doors.append({"fl": fl, "k": k, "t": Transform3D(Basis(Vector3.UP, yw) * Basis.from_scale(Vector3(iw / nl / lw, (o.y1 - f) / (2.1 if k != "doorglass" else 2.4), 1)), v3(hp, y)), "open": 1.5 if Vector2(t.x, t.z).dot(P) > 0 else -1.5, "c": v3(A + d * o.s, y + 1)})

func outline(b: Bld, mb: MB, pts: Array, mat: String, y0: float, h: float, out: float, th: float) -> void: # คิ้ว/กันตกตามเส้นรอบรูป
	for i in pts.size():
		var a: Vector2 = pts[i]; var e: Vector2 = pts[(i + 1) % pts.size()]; var d := (e - a).normalized(); var L := a.distance_to(e)
		mb.box(mat, v3((a + e) / 2, y0 + h / 2), Vector3(L + th, h, th), yaw_x(d))

func hip(mb: MB, c: Vector2, d: Vector2, len: float, wid: float, y: float, h: float, mat: String) -> void: # หลังคาปั้นหยา
	var n := Vector2(-d.y, d.x); var a := len / 2; var w := wid / 2; var r := maxf(0, a - w)
	var A := v3(c - d * a + n * w, y); var B := v3(c + d * a + n * w, y); var C := v3(c + d * a - n * w, y); var D := v3(c - d * a - n * w, y); var R0 := v3(c - d * r, y + h); var R1 := v3(c + d * r, y + h)
	mb.quadn(mat, A, B, R1, R0, v3(n, .5)); mb.quadn(mat, D, C, R1, R0, v3(-n, .5)); mb.quadn(mat, B, C, R1, R1, v3(d, .5)); mb.quadn(mat, D, A, R0, R0, v3(-d, .5))
	mb.box("trim", v3(c, y - .12), Vector3(len + .1, .24, wid + .1), yaw_x(d)); mb.bar("trim", R0, R1 + Vector3(.001, 0, 0), .22)
	for e in [[A, R0], [D, R0], [B, R1], [C, R1]]: mb.bar("trim", e[0], e[1], .16)

# ================= ห้อง / แถวห้อง =================
func new_room(b: Bld, fl: int, type: String, name: String, o: Vector2, ds: Vector2, db: Vector2, L: float, D: float, y: float) -> Rooms.Room:
	var r := Rooms.Room.new(); r.type = type; r.name = name; r.bld = b.name; r.fl = fl + 1; r.o = o; r.ds = ds; r.db = db; r.L = L; r.D = D; r.y = y; r.H = CH; r.col = b.col[fl]; r.n = b.rooms.size()
	var k := 1
	for q in b.rooms: if q.fl == r.fl: k += 1
	r.id = "%d%d%02d" % [b.no, fl + 1, k]; b.rooms.append(r); return r

func ceil_floor(r: Rooms.Room, mb: MB, pts: PackedVector2Array, y: float, fm: String, cm: String, col: Lib.Col) -> void:
	if fm != "": mb.poly(fm, pts, y); col.poly(pts, y)
	if cm != "": mb.poly(cm, pts, y + CH, false)

func stair(b: Bld, fl: int, o: Vector2, ds: Vector2, db: Vector2, w: float, D: float, y: float) -> void:
	var top := fl == b.floors - 1; var run := 3.6; var land := 2.0; var bs := D - .1 - land - run; var mb: MB = b.hall[fl]; var col: Lib.Col = b.col[fl]
	var p := func(s: float, q: float, h: float) -> Vector3: return v3(o + ds * s + db * q, h)
	var rect := func(s0: float, s1: float, b0: float, b1: float) -> PackedVector2Array: return PackedVector2Array([o + ds * s0 + db * b0, o + ds * s1 + db * b0, o + ds * s1 + db * b1, o + ds * s0 + db * b1])
	ceil_floor(null, mb, rect.call(0, w, 0, D if fl == 0 else bs), y, "granito", "", col); mb.poly("ceilplain", rect.call(0, w, 0, D if top else bs), y + CH, false, true)
	if fl > 0: mb.quadn("trim", p.call(0, bs, y - .5), p.call(w, bs, y - .5), p.call(w, bs, y), p.call(0, bs, y), v3(db, 0))
	var m := w / 2
	if not top:
		var hh := FH / 2; var n := 12; var r := hh / n; var t := run / n
		for f in 2:
			var s0 := .1 if f == 0 else m + .06; var s1 := m - .06 if f == 0 else w - .1
			for i in n:
				var b0 := bs + i * t if f == 0 else bs + run - i * t; var b1 := b0 + (t if f == 0 else -t); var yy := y + f * hh + i * r
				mb.quadn("trim", p.call(s0, b0, yy), p.call(s1, b0, yy), p.call(s1, b0, yy + r), p.call(s0, b0, yy + r), v3(db, 0) * (-1 if f == 0 else 1))
				mb.quadn("terrazzo", p.call(s0, b0, yy + r), p.call(s1, b0, yy + r), p.call(s1, b1, yy + r), p.call(s0, b1, yy + r), Vector3.UP)
			var ya := y + f * hh; var ba := bs if f == 0 else bs + run; var bb := bs + run if f == 0 else bs
			col.quad(p.call(s0 - .1, ba, ya), p.call(s1 + .06, ba, ya), p.call(s1 + .06, bb, ya + hh), p.call(s0 - .1, bb, ya + hh))
			mb.quadn("ceilplain", p.call(s0, ba, ya - .18), p.call(s1, ba, ya - .18), p.call(s1, bb, ya + hh - .18), p.call(s0, bb, ya + hh - .18), Vector3.DOWN)
			for s in [s0, s1]: mb.quadn("trim", p.call(s, ba, ya - .18), p.call(s, bb, ya + hh - .18), p.call(s, bb, ya + hh + .02), p.call(s, ba, ya + .1), v3(ds, 0) * (1 if s == s1 else -1))
			var rs := m - .1 if f == 0 else m + .1
			mb.bar("darkwood", p.call(rs, ba, ya + .95), p.call(rs, bb, ya + hh + .95), .06)
			for i in 5: var q := lerpf(ba, bb, (i + .3) / 4.6); var yq := ya + hh * (i + .3) / 4.6; mb.bar("steel", p.call(rs, q, yq), p.call(rs, q, yq + .95), .035)
		mb.poly("granito", rect.call(.1, w - .1, bs + run, D - .1), y + hh, true); mb.poly("ceilplain", rect.call(.1, w - .1, bs + run, D - .1), y + hh - .18, false); mb.quadn("trim", p.call(.1, bs + run, y + hh - .18), p.call(w - .1, bs + run, y + hh - .18), p.call(w - .1, bs + run, y + hh), p.call(.1, bs + run, y + hh), v3(-db, 0))
		col.quad(p.call(0, bs + run, y + hh), p.call(w, bs + run, y + hh), p.call(w, D, y + hh), p.call(0, D, y + hh)); col.quad(p.call(m, bs + .25, y), p.call(m, bs + run, y), p.call(m, bs + run, y + FH + 1), p.call(m, bs + .25, y + FH + 1))
	else:
		mb.bar("darkwood", p.call(.1, bs, y + 1.0), p.call(m + .1, bs, y + 1.0), .06); col.box(p.call(m / 2, bs, y + .5), Vector3(m, 1, .08), yaw_x(ds)); col.quad(p.call(m, bs, y), p.call(m, bs + run, y), p.call(m, bs + run, y + 1), p.call(m, bs, y + 1))
		for i in 5: mb.bar("steel", p.call(.15 + i * m / 4.2, bs, y), p.call(.15 + i * m / 4.2, bs, y + 1), .035)
	label(b, fl, "บันได  ชั้น %d" % (fl + 1), p.call(w / 2, .12, y + 2.9), -db, 15)

func label(b: Bld, fl: int, text: String, pos: Vector3, n: Vector2, dist := 18.0, size := .0022, color := Color("#fff4cf")) -> void:
	b.labels.append({"fl": fl, "t": text, "p": pos, "y": yaw_of(n), "d": dist, "s": size, "c": color})

## แถวห้อง: ผนังประตูอยู่ที่ b=0
func row(b: Bld, fl: int, o: Vector2, ds: Vector2, db: Vector2, D: float, bays: Array, opt: Dictionary) -> void:
	var y := b.y0 + fl * FH; var s := 0.0; var sh := b.shell; var rs := []; var ext: String = opt.get("ext", "stone" if fl == 0 else "plaster"); var base := -b.y0 if fl == 0 else 0.0; var total := 0.0
	for q in bays: total += q.w
	for q in bays: # สร้างห้อง พื้น ฝ้า
		var r: Rooms.Room = null; var a := o + ds * s; var e: Vector2 = a + ds * q.w
		if q.k == "stair": stair(b, fl, a, ds, db, q.w, D, y)
		else:
			r = new_room(b, fl, q.k, q.get("n", ""), a, ds, db, q.w, D, y); var fn: Array = R.finish(q.k)
			ceil_floor(r, r.mb, PackedVector2Array([a, e, e + db * D, a + db * D]), y, fn[0], fn[2], b.col[fl])
		rs.append(r); s += q.w
	s = 0.0
	for i in bays.size():
		var q: Dictionary = bays[i]; var r: Rooms.Room = rs[i]; var a := o + ds * s; var e: Vector2 = a + ds * q.w; var mb: MB = r.mb if r else b.hall[fl]; var fn: Array = R.finish(q.k); var hp := CH if r or fl == b.floors - 1 else FH
		var gm: MB = r.mb if r else b.hall[fl]; var gf: MB = r.far if r else b.hallfar[fl]
		if r and not q.get("open", false): # ผนังฝั่งทางเดิน
			var ops := []; var ds_: Array = q.get("doors", []); 
			if ds_.is_empty(): ds_ = [[1.0, 1.0], [q.w - 1.0, 1.0]] if q.k == "class" else ([[q.w / 2, 1.7]] if q.w > 7 else [[q.w / 2, 1.0]])
			for d in ds_: ops.append({"s": d[0], "w": d[1], "y0": 0.0, "y1": 2.2, "k": "door"})
			r.doors = ds_
			if q.k == "assembly" and ds_[0][0] < 4: # ให้เวทีอยู่ฝั่งตรงข้ามประตู
				r.set_meta("flip", true)
			if opt.get("corrwin", false) and q.w > 7 and not q.k in ["wcm", "wcf"]: # ช่องหน้าต่างฝั่งระเบียง
				var x := 1.75 if ds_.size() == 2 else .5; var xe: float = q.w - x
				if ds_.size() == 2: ops.append({"s": q.w / 2, "w": xe - x, "y0": 1.15, "y1": 2.55, "k": "win"})
				else: ops.append({"s": (x + q.w / 2 - 1.1) / 2, "w": q.w / 2 - 1.1 - x, "y0": 1.15, "y1": 2.55, "k": "win"}); ops.append({"s": q.w - (x + q.w / 2 - 1.1) / 2, "w": q.w / 2 - 1.1 - x, "y0": 1.15, "y1": 2.55, "k": "win"})
			wall(b, fl, a, e, db, y, {"mp": fn[1], "mbp": mb, "hp": CH, "mn": opt.get("corr", "wallpaint"), "mbn": sh, "hn": CH, "skirt": 1, "gm": gm, "gf": gf}, ops)
			var dc: float = ds_[0][0]; label(b, fl, r.name, v3(a + ds * (dc if q.w < 7 or ds_.size() < 3 else q.w / 2) - db * .135, y + 2.52), -db); label(b, fl, "ห้อง " + r.id, v3(a + ds * dc - db * .135, y + 2.33), -db, 11, .0013, Color.WHITE)
			sh.box("fab_navy", v3(a + ds * dc - db * .115, y + 2.46), Vector3(1.75 if r.name.length() > 9 else 1.3, .42, .03), yaw_x(ds))
			index.append({"id": r.id, "name": r.name, "b": b.name, "f": fl + 1, "t": r.type, "p": _v(r.p3(ds_[0][0], 1.1, 0.1)), "y": snappedf(yaw_of(-(ds * (q.w / 2 - ds_[0][0]) + db * (D / 2 - .6))), .01), "c": _v(r.p3(q.w / 2, D / 2, 0))})
		elif r: index.append({"id": r.id, "name": r.name, "b": b.name, "f": fl + 1, "t": r.type, "p": _v(r.p3(q.w / 2, 1.0, 0.1)), "y": snappedf(yaw_of(-db), .01), "c": _v(r.p3(q.w / 2, D / 2, 0))})
		# ผนังด้านนอก + หน้าต่าง
		var wo := []; var wins := []; var arch: bool = opt.get("arch", false) and fl == 0
		if q.has("front"): wo = [{"s": q.w / 2, "w": 2.3, "y0": 0.0, "y1": 2.5, "k": "glassdoor"}, {"s": q.w / 2 - 2.0, "w": 1.5, "y0": .1, "y1": 2.5, "k": "win"}, {"s": q.w / 2 + 2.0, "w": 1.5, "y0": .1, "y1": 2.5, "k": "win"}]
		elif q.k == "stair": wo = [{"s": q.w / 2, "w": 2.0, "y0": .9 if fl == b.floors - 1 else FH / 2 + .95, "y1": 2.5 if fl == b.floors - 1 else FH / 2 + 1.7, "k": "win"}]
		elif q.k in ["wcm", "wcf", "shower", "locker"]: wo = [{"s": q.w / 2, "w": minf(1.6, q.w - 1), "y0": 2.15, "y1": 2.75, "k": "win"}]
		elif opt.get("windows", true):
			var n := maxi(1, int(round(q.w / 3.0))); var g: float = q.w / n
			for k in n: var ww := minf(1.5 if arch else 2.1, g - .8); var z := {"s": (k + .5) * g, "w": ww, "y0": .9, "y1": 2.75, "k": "arch" if arch else "win"}; wo.append(z); wins.append([z.s, ww, z.y0, z.y1])
		if r: r.set_meta("wins", wins)
		wall(b, fl, a + db * D, e + db * D, -db, y, {"mp": fn[1], "mbp": mb, "hp": hp, "mn": ext, "mbn": sh, "hn": FH, "yn": base, "skirt": 1, "gm": gm, "gf": gf}, wo)
		if fl > 0 and not wins.is_empty():
			for z in wo: sh.box("trim", v3(a + ds * z.s + db * (D + .3), y + 2.86), Vector3(z.w + .3, .07, .45), yaw_x(ds)); sh.box("trim", v3(a + ds * z.s + db * (D + .14), y + .86), Vector3(z.w + .2, .08, .12), yaw_x(ds))
		sh.box("trim" if fl > 0 else ext, v3(a + db * (D + .12), y + FH / 2 + base / 2), Vector3(.45, FH - base, .3), yaw_x(ds))
		if i == bays.size() - 1: sh.box("trim" if fl > 0 else ext, v3(e + db * (D + .12), y + FH / 2 + base / 2), Vector3(.45, FH - base, .3), yaw_x(ds))
		# ผนังกั้นห้อง
		if i > 0:
			var l: Rooms.Room = rs[i - 1]; var lt: Array = R.finish(bays[i - 1].k); wall(b, fl, a, a + db * D, ds, y, {"mp": fn[1], "mbp": mb, "hp": hp, "mn": lt[1], "mbn": l.mb if l else b.hall[fl], "hn": CH if l or fl == b.floors - 1 else FH, "skirt": 1}, [])
		s += q.w
	sh.box("trim", v3(o + ds * total / 2 + db * (D + .14), y + FH - .16), Vector3(total + .5, .32, .42), yaw_x(ds))
	for side in 2:
		var en: Dictionary = opt.get("ends", [{}, {}])[side]
		if en.is_empty(): continue
		var r: Rooms.Room = rs[0] if side == 0 else rs[-1]; var q: Dictionary = bays[0] if side == 0 else bays[-1]; var a := o if side == 0 else o + ds * total; var n := ds if side == 0 else -ds; var e: bool = en.get("ext", false); var fn: Array = R.finish(q.k)
		var ops := []
		if e and en.get("blind", true):
			var k := maxi(1, int(round(D / 3.4)))
			for j in k: ops.append({"s": (j + .5) * D / k, "w": 1.9, "y0": .9, "y1": 2.75, "k": "blind"})
		wall(b, fl, a, a + db * D, n, y, {"mp": fn[1], "mbp": r.mb if r else b.hall[fl], "hp": CH if r or fl == b.floors - 1 else FH, "mn": "", "mbn": sh, "hn": FH, "skirt": 1}, [])
		if e: # หน้าต่างหลอก (ภายในเป็นผนังทึบ)
			_face(sh, ext, a, db, D, -n, T / 2, y + base, y + FH, y, [])
			for z in ops:
				var c: Vector2 = a + db * z.s - n * (T / 2 + .02); sh.box("alu", v3(c, y + 1.82), Vector3(2.0, 1.95, .05), yaw_x(db)); sh.box("glassfar", v3(c - n * .02, y + 1.82), Vector3(1.86, 1.81, .05), yaw_x(db)); sh.box("alu", v3(c - n * .03, y + 1.82), Vector3(.05, 1.85, .06), yaw_x(db))
			sh.box("trim", v3(a + db * D / 2 - n * .14, y + FH - .16), Vector3(D + .5, .32, .42), yaw_x(db))
		elif en.has("mb"): _face(en.mb, "wallpaint", a, db, D, -n, T / 2, y, y + CH, y, [])

func _v(p: Vector3) -> Array: return [snappedf(p.x, .01), snappedf(p.y, .01), snappedf(p.z, .01)]

# ================= ปีกอาคารเรียน (ระเบียงหันเข้าสวน) =================
func wing(b: Bld, pts: Array, out_sign: float, plan: Array, roof: String, arch: bool, hip_last: float) -> void:
	var cw := 2.8; var dp := 12.0; var sh := b.shell; var nfl := b.floors; var ds := []; var ns := []; var ln := []
	for i in 3: var d: Vector2 = (pts[i + 1] - pts[i]).normalized(); ds.append(d); ns.append(Vector2(-d.y, d.x) * out_sign); ln.append(pts[i].distance_to(pts[i + 1]))
	for fl in nfl:
		var y := b.y0 + fl * FH; var kites := []; var mb: MB = b.hall[fl]; var col: Lib.Col = b.col[fl]
		for i in 2: # ห้องมุมเฉียง
			var P1: Vector2 = pts[i + 1]; var n1: Vector2 = ns[i]; var n2: Vector2 = ns[i + 1]; var bis := (n1 + n2).normalized(); var A := P1 + n1 * cw; var C := P1 + n2 * cw; var E1 := P1 + n1 * dp; var E2 := P1 + n2 * dp; var M := P1 + bis * dp / cos(PI / 8)
			var kn: Array = plan[fl].kite[i]; var r := new_room(b, fl, "kite", kn[0], A, (C - A).normalized(), bis, A.distance_to(C), 9.6, y); r.doors = [[r.L / 2, 1.0]]; kites.append(r)
			ceil_floor(r, r.mb, PackedVector2Array([A, E1, M, E2, C]), y, "woodfloor", "ceiltile", col)
			wall(b, fl, A, C, bis, y, {"mp": "wallpaint", "mbp": r.mb, "hp": CH, "mn": "wallpaint", "mbn": sh, "hn": CH, "gm": r.mb, "gf": r.far}, [{"s": r.L / 2, "w": 1.0, "y0": 0.0, "y1": 2.2, "k": "door"}])
			for w in [[E1, M], [M, E2]]:
				var wd: Vector2 = (w[1] - w[0]).normalized(); var wn := Vector2(-wd.y, wd.x); if wn.dot(bis) > 0: wn = -wn
				var wl: float = w[0].distance_to(w[1]); wall(b, fl, w[0], w[1], wn, y, {"mp": "wallpaint", "mbp": r.mb, "hp": CH, "mn": "stone" if fl == 0 else "plaster", "mbn": sh, "hn": FH, "yn": -b.y0 if fl == 0 else 0.0, "skirt": 1, "gm": r.mb, "gf": r.far}, [{"s": wl / 2, "w": 2.0, "y0": .9, "y1": 2.75, "k": "win"}])
				sh.box("trim", v3((w[0] + w[1]) / 2 - wn * .14, y + FH - .16), Vector3(wl + .4, .32, .42), yaw_x(wd))
			sh.box("trim" if fl else "stone", v3(M + bis * .05, y + FH / 2), Vector3(.5, FH, .5), yaw_of(bis))
			label(b, fl, r.name, v3((A + C) / 2 - bis * .135, y + 2.5), -bis); sh.box("fab_navy", v3((A + C) / 2 - bis * .115, y + 2.48), Vector3(1.5, .34, .03), yaw_x(r.ds))
			index.append({"id": r.id, "name": r.name, "b": b.name, "f": fl + 1, "t": "kite", "p": _v(r.p3(r.L / 2, 1.2, .1)), "y": snappedf(yaw_of(-bis), .01), "c": _v(r.p3(r.L / 2, 3.4, 0))})
			mb.poly("terrazzo", PackedVector2Array([P1, A, C]), y); col.poly(PackedVector2Array([P1, A, C]), y); mb.poly("ceilplain", PackedVector2Array([P1, A, C]), y + CH, false)
		for i in 3:
			var o: Vector2 = pts[i]; var d: Vector2 = ds[i]; var n: Vector2 = ns[i]; var l: float = ln[i]; var en := [{}, {}]
			if i == 0: en = [{"ext": true}, {"mb": kites[0].mb}]
			elif i == 1: en = [{"mb": kites[0].mb}, {"mb": kites[1].mb}]
			else: en = [{"mb": kites[1].mb}, {"ext": true}]
			row(b, fl, o + n * cw, d, n, dp - cw, plan[fl].rows[i], {"ends": en, "corrwin": true, "arch": arch and i > 0})
			var q := PackedVector2Array([o, o + d * l, o + d * l + n * cw, o + n * cw]); mb.poly("terrazzo", q, y); col.poly(q, y); mb.poly("ceilplain", q, y + CH, false)
			# คาน เสา ราวระเบียง
			sh.box("trim", v3(o + d * l / 2 + n * .05, y + FH - .3), Vector3(l + .2, .62, .3), yaw_x(d))
			if fl == 0: sh.box("trim", v3(o + d * l / 2, .07), Vector3(l, .15, .06), yaw_x(d))
			else:
				sh.box("plaster", v3(o + d * l / 2, y + .36), Vector3(l, .72, .12), yaw_x(d)); sh.box("trim", v3(o + d * l / 2, y + .74), Vector3(l, .06, .2), yaw_x(d)); sh.box("steel", v3(o + d * l / 2, y + 1.05), Vector3(l, .05, .05), yaw_x(d)); col.box(v3(o + d * l / 2, y + .55), Vector3(l, 1.1, .12), yaw_x(d))
			var s := 0.0
			for bay in plan[fl].rows[i] + [{"w": 0}]:
				sh.box("trim" if fl else "stone", v3(o + d * s + n * .05, y + FH / 2), Vector3(.42, FH, .42), yaw_x(d)); col.box(v3(o + d * s + n * .05, y + FH / 2), Vector3(.42, FH, .42), yaw_x(d)); s += bay.w
			if fl > 0 and i != 1 and not (i == 2 and fl == LINK and b.no in [3, 4]): # ราวปลายระเบียง (ช่องสะพานเชื่อมเปิดไว้)
				var e := o if i == 0 else o + d * l; sh.box("plaster", v3(e + n * cw / 2, y + .5), Vector3(cw, 1.0, .12), yaw_x(n)); col.box(v3(e + n * cw / 2, y + .55), Vector3(cw, 1.1, .12), yaw_x(n))
	# ดาดฟ้า + หลังคา
	var top := b.y0 + nfl * FH; var c8 := 1 / cos(PI / 8); var b1 := ((ns[0] + ns[1]) as Vector2).normalized(); var b2 := ((ns[1] + ns[2]) as Vector2).normalized(); var poly := [pts[0], pts[1], pts[2], pts[3], pts[3] + ns[2] * dp, pts[2] + b2 * dp * c8, pts[1] + b1 * dp * c8, pts[0] + ns[0] * dp]
	sh.poly("concrete", PackedVector2Array(poly), top); outline(b, sh, poly, "trim", top, .8, 0, .22)
	hip(sh, pts[0] + ds[0] * (ln[0] * .5 - .5) + ns[0] * dp / 2, ds[0], ln[0] - 3, dp - 1.2, top + 1.0, 2.6, roof); hip(sh, pts[2] + ds[2] * (ln[2] * .5 + .5) + ns[2] * dp / 2, ds[2], ln[2] - 2, dp - 1.2, top + 1.0, 2.6, roof)
	sh.box("plaster", v3(pts[0] + ds[0] * (ln[0] * .5 - .5) + ns[0] * dp / 2, top + .5), Vector3(ln[0] - 3.4, 1.0, dp - 1.6), yaw_x(ds[0])); sh.box("plaster", v3(pts[2] + ds[2] * (ln[2] * .5 + .5) + ns[2] * dp / 2, top + .5), Vector3(ln[2] - 2.4, 1.0, dp - 1.6), yaw_x(ds[2]))
	for k in 5: shell_item(b, "hvac", pts[1] + ds[1] * (3 + k * 3.2) + ns[1] * 8.5, top, ns[1])

func shell_item(b: Bld, k: String, p: Vector2, y: float, f: Vector2, fl := -1, sc := 1.0) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw_of(f)).scaled(Vector3.ONE * sc), v3(p, y)); var key := maxi(fl, 0) if fl >= 0 else b.floors - 1; b.items[key].get_or_add(k, []).append(t)
	var c: Vector3 = props[k].col; if fl >= 0 and c != Vector3.ZERO: b.col[key].box(v3(p, y + c.y / 2), c, yaw_of(f))

# ================= สะพานเชื่อม =================
## ทางเดินรูปตัว L ในอาคารโถง จากโถงกลางไปประตูสะพานที่มุมหน้าสองฝั่ง
func _link_hall(b: Bld, pt: Callable, ex: Vector2, f: Vector2, hw: float, hd: float, y: float, to: Array) -> void:
	var fl := LINK; var mb: MB = b.hall[fl]; var sh := b.shell; var col: Lib.Col = b.col[fl]; var w := {"mp": "wallpaint", "mbp": mb, "hp": CH, "mn": "plaster", "mbn": sh, "hn": FH, "skirt": 1}
	for z in [[-hw, 9, hw, 9 + LC], [-hw, 9 + LC, -hw + LC, hd], [hw - LC, 9 + LC, hw, hd]]:
		var q := PackedVector2Array([pt.call(z[0], z[1]), pt.call(z[2], z[1]), pt.call(z[2], z[3]), pt.call(z[0], z[3])]); mb.poly("granito", q, y); col.poly(q, y); mb.poly("ceilplain", q, y + CH, false)
	for k in 7: b.items[fl].get_or_add("lamp", []).append(Transform3D(Basis(Vector3.UP, yaw_x(ex)), v3(pt.call((k - 3) * (hw - LC / 2) / 3.0, 9 + LC / 2), y + CH)))
	for i in 2:
		var e: float = [-1, 1][i]
		wall(b, fl, pt.call(9 * e, 9), pt.call(hw * e, 9), f, y, {"mp": "wallpaint", "mbp": mb, "hp": CH, "mn": "wallpaint", "mbn": sh, "hn": CH, "skirt": 1}, [])
		var wo := []; for k in 4: wo.append({"s": (k + .5) * (hd - 9) / 4, "w": 2.1, "y0": .9, "y1": 2.75, "k": "win"})
		wall(b, fl, pt.call(hw * e, 9), pt.call(hw * e, hd), -ex * e, y, w, wo)
		for z in wo: sh.box("trim", v3(pt.call((hw + .3) * e, 9 + z.s), y + 2.86), Vector3(2.4, .07, .45), yaw_x(f)); sh.box("trim", v3(pt.call((hw + .14) * e, 9 + z.s), y + .86), Vector3(2.3, .08, .12), yaw_x(f))
		wall(b, fl, pt.call(hw * e, hd), pt.call((hw - LC) * e, hd), -f, y, w, [{"s": LC / 2, "w": 2.2, "y0": 0.0, "y1": 2.5, "k": "glassdoor"}])
		sh.box("trim", v3(pt.call((hw + .14) * e, (9 + hd) / 2), y + FH - .16), Vector3(hd - 8.5, .32, .42), yaw_x(f)); sh.box("trim", v3(pt.call((hw - LC / 2) * e, hd + .14), y + FH - .16), Vector3(LC + .5, .32, .42), yaw_x(ex)); sh.box("trim", v3(pt.call(hw * e, hd + .12), y + FH / 2), Vector3(.45, FH, .3), yaw_x(ex))
		var c: Vector2 = pt.call((hw - LC / 2) * e, hd); sh.box("fab_navy", v3(c - f * .115, y + 2.83), Vector3(2.6, .36, .03), yaw_x(ex)); label(b, fl, "สะพานเชื่อม » " + to[i], v3(c - f * .135, y + 2.83), -f, 22)
		var c2: Vector2 = pt.call(9.05 * e, 9); sh.box("fab_navy", v3(c2 + ex * e * 1.6 + f * .115, y + 2.6), Vector3(2.6, .36, .03), yaw_x(ex)); label(b, fl, ("« " if e > 0 else "") + "ไป" + to[i] + (" »" if e < 0 else ""), v3(c2 + ex * e * 1.6 + f * .135, y + 2.6), f, 22)
		for k in 2: b.items[fl].get_or_add("lamp", []).append(Transform3D(Basis(Vector3.UP, yaw_x(f)), v3(pt.call((hw - LC / 2) * e, 9 + LC + 2.5 + k * 5), y + CH)))
		b.hall_lights.append(pt.call((hw - LC) * e, 9 + LC))
		for z in [["bb_a" if e < 0 else "bb_c", pt.call(15 * e, 9), f, 3.6, .9], ["bb_b" if e < 0 else "bb_d", pt.call(20.5 * e, 9), f, 3.6, .9], ["read", pt.call((hw - LC) * e, 9 + LC + 2.4), ex * e, 1.1, 1.1], ["sport", pt.call((hw - LC) * e, 9 + LC + 4.2), ex * e, 1.1, 1.1]]:
			var g: Vector2 = z[1] + z[2] * .125; mb.box("darkwood", v3(g - z[2] * .01, y + 1.65), Vector3(z[3] + .1, z[4] + .1, .03), yaw_x(z[2].orthogonal())); img(mb, z[0], v3(g, y + 1.65), z[2], z[3], z[4])

## สะพานหลังคากระจก: p = แนวกึ่งกลาง, พื้นสูง y, กว้าง w  (ใต้สะพานเป็นทางเดินมีหลังคา)
func bridge(p: Array, y: float, w := 2.7) -> void:
	var L := []; var Rr := []; var h := w / 2; var rl := []; var rr := []
	for i in p.size():
		var d0: Vector2 = (p[i] - p[maxi(i - 1, 0)]).normalized(); var d1: Vector2 = (p[mini(i + 1, p.size() - 1)] - p[i]).normalized()
		if i == 0: d0 = d1
		if i == p.size() - 1: d1 = d0
		var n := (d0 + d1).normalized().orthogonal(); var m := 1.0 / maxf(.3, n.dot(d0.orthogonal())); L.append(p[i] + n * h * m); Rr.append(p[i] - n * h * m); rl.append(p[i] + n * (h + .3) * m); rr.append(p[i] - n * (h + .3) * m)
	var run := 0.0
	for i in p.size() - 1:
		var q := PackedVector2Array([L[i], L[i + 1], Rr[i + 1], Rr[i]]); var l: float = p[i].distance_to(p[i + 1]); var d: Vector2 = (p[i + 1] - p[i]) / l; var n := d.orthogonal()
		G.poly("pavers", q, y); G.poly("trim", q, y - .34, false); GC.poly(q, y); GC.poly(q, y - .34); G.poly("redpave", q, .05)
		for s in [[L, rl, 1.0], [Rr, rr, -1.0]]:
			var a: Vector2 = s[0][i]; var e: Vector2 = s[0][i + 1]; var m := (a + e) / 2; var sl := a.distance_to(e)
			G.box("trim", v3(m + n * .06 * s[2], y - .14), Vector3(sl + .05, .44, .14), yaw_x(d)); G.box("glassgreen", v3(m, y + .58), Vector3(sl, .9, .02), yaw_x(d)); G.box("steel", v3(m, y + 1.08), Vector3(sl + .03, .06, .07), yaw_x(d)); GC.box(v3(m, y + .6), Vector3(sl + .05, 1.2, .1), yaw_x(d))
			G.quadn("glassgreen", v3(s[1][i], y + 2.72), v3(s[1][i + 1], y + 2.72), v3(p[i + 1], y + 3.3), v3(p[i], y + 3.3), Vector3.UP); G.bar("alu", v3(a, y + 2.74), v3(e, y + 2.74), .13)
		G.bar("alu", v3(p[i], y + 3.3), v3(p[i + 1], y + 3.3), .12); G.box("lamp", v3((p[i] + p[i + 1]) / 2, y + 3.2), Vector3(l - .6, .04, .09), yaw_x(d))
		var k := maxi(1, int(round(l / 2.2)))
		for j in k + 1:
			if j == k and i < p.size() - 2: continue
			var t := float(j) / k; var c: Vector2 = p[i].lerp(p[i + 1], t)
			for s in [[L, rl], [Rr, rr]]:
				var a: Vector2 = s[0][i].lerp(s[0][i + 1], t); var o: Vector2 = s[1][i].lerp(s[1][i + 1], t); G.bar("alu", v3(o, y + 2.72), v3(c, y + 3.3), .07)
				if j % 2 == 0 or j == k: G.cyl("alu", v3(a, y), .05, 2.72, 8)
		# เสารับสะพาน
		var g := maxi(1, int(round(l / 6.5)))
		for j in range(1, g):
			for s in [L, Rr]: var c: Vector2 = s[i].lerp(s[i + 1], float(j) / g); var z := c.lerp(p[i].lerp(p[i + 1], float(j) / g), .12); G.cyl("trim", v3(z, 0), .2, y - .34, 14); GC.box(v3(z, 1.9), Vector3(.34, 3.8, .34), yaw_x(d))
		run += l

## ลานพักกระจกปลายอาคารอำนวยการ เชื่อมสะพานสองเส้นเข้ากับทางเดินในอาคาร (e = ฝั่ง -1/1)
func bridge_hub(e: float, y: float) -> void:
	var x0 := 27.1; var x1 := 31.5; var z0 := 47.7; var z1 := 52.3; var q := PackedVector2Array([Vector2(x0 * e, z0), Vector2(x1 * e, z0), Vector2(x1 * e, z1), Vector2(x0 * e, z1)]); var bx := 29.3; var h := 1.35
	G.poly("pavers", q, y); G.poly("trim", q, y - .34, false); GC.poly(q, y); GC.poly(q, y - .34); G.poly("redpave", q, .05)
	for s in [[Vector2(x0, z0), Vector2(bx - h, z0)], [Vector2(bx + h, z0), Vector2(x1, z0)], [Vector2(x1, z0), Vector2(x1, z1)], [Vector2(x1, z1), Vector2(bx + h, z1)], [Vector2(bx - h, z1), Vector2(x0, z1)]]:
		var a := Vector2(s[0].x * e, s[0].y); var b := Vector2(s[1].x * e, s[1].y); var l := a.distance_to(b); var d := (b - a) / l; var m := (a + b) / 2
		G.box("glassgreen", v3(m, y + .58), Vector3(l, .9, .02), yaw_x(d)); G.box("steel", v3(m, y + 1.08), Vector3(l + .03, .06, .07), yaw_x(d)); GC.box(v3(m, y + .6), Vector3(l + .05, 1.2, .1), yaw_x(d))
	for s in [[x0, z0, x1, z0], [x1, z0, x1, z1], [x1, z1, x0, z1]]: var a := Vector2(s[0] * e, s[1]); var b := Vector2(s[2] * e, s[3]); var d := (b - a).normalized(); G.box("trim", v3((a + b) / 2, y - .17), Vector3(a.distance_to(b) + .1, .5, .14), yaw_x(d)); G.bar("alu", v3(a, y + 3.36), v3(b, y + 3.36), .14)
	G.quadn("glassgreen", v3(Vector2(x0 * e, z0 - .3), y + 3.45), v3(Vector2((x1 + .3) * e, z0 - .3), y + 3.45), v3(Vector2((x1 + .3) * e, z1 + .3), y + 3.45), v3(Vector2(x0 * e, z1 + .3), y + 3.45), Vector3.UP)
	for k in 5: var z := lerpf(z0, z1, k / 4.0); G.bar("alu", Vector3(x0 * e, y + 3.4, z), Vector3(x1 * e, y + 3.4, z), .07)
	for z in [z0, z1]: G.cyl("trim", Vector3(x1 * e, 0, z), .22, y - .34, 14); GC.box(Vector3(x1 * e, 1.9, z), Vector3(.38, 3.8, .38)); G.cyl("alu", Vector3(x1 * e, y, z), .06, 3.4, 8); G.cyl("alu", Vector3((x0 + .1) * e, y, z), .06, 3.4, 8)
	G.box("lamp", Vector3(bx * e, y + 3.33, 50), Vector3(2.4, .04, .12))

# ================= อาคารโถงกลาง (atrium) =================
func block(b: Bld, c: Vector2, f: Vector2, W: float, D: float, plan: Array, big: bool, to: Array) -> void:
	var ex := Vector2(f.y, -f.x); var pt := func(x: float, z: float) -> Vector2: return c + ex * x + f * z
	var sh := b.shell; var hw := W / 2; var hd := D / 2; var rw := hw - 5.5
	for k in 4: b.hall_lights.append(pt.call([-7.5, 0, 7.5, 0][k], [0, -7.5, 0, 7.5][k]))
	for fl in b.floors:
		var y := b.y0 + fl * FH; var N: Array = plan[fl]; var mb: MB = b.hall[fl]; var col: Lib.Col = b.col[fl]; var ends := [{"ext": true}, {"ext": true}]
		row(b, fl, pt.call(-hw, -9), ex, -f, hd - 9, [{"w": rw, "k": N[0][0], "n": N[0][1], "doors": [[rw - 1.6, 1.7]]}, {"w": 5.0, "k": "stair"}, {"w": 3.0, "k": "wcm", "n": "ห้องน้ำชาย"}, {"w": 3.0, "k": "wcf", "n": "ห้องน้ำหญิง"}, {"w": rw, "k": N[1][0], "n": N[1][1], "doors": [[1.6, 1.7]]}], {"ends": ends, "arch": true})
		var fm := {"w": 11.0, "k": N[6][0], "n": N[6][1]}
		if fl == 0: fm["open"] = true; fm["front"] = true
		var lc := LC if fl == LINK else 0.0; if fl == LINK: ends = [{"mb": mb}, {"mb": mb}]; _link_hall(b, pt, ex, f, hw, hd, y, to)
		row(b, fl, pt.call(-hw + lc, 9 + lc), ex, f, hd - 9 - lc, [{"w": rw - lc, "k": N[2][0], "n": N[2][1], "doors": [[rw - lc - 1.6, 1.7]]}, fm, {"w": rw - lc, "k": N[3][0], "n": N[3][1], "doors": [[1.6, 1.7]]}], {"ends": ends, "arch": true})
		row(b, fl, pt.call(-9, -9), f, -ex, hw - 9, [{"w": 18.0, "k": N[4][0], "n": N[4][1]}], {"arch": true}); row(b, fl, pt.call(9, -9), f, ex, hw - 9, [{"w": 18.0, "k": N[5][0], "n": N[5][1]}], {"arch": true})
		for z in [[-9, -9, 9, -6], [-9, 6, 9, 9], [-9, -6, -6, 6], [6, -6, 9, 6]] + ([[-6, -6, 6, 6]] if fl == 0 else []):
			var q := PackedVector2Array([pt.call(z[0], z[1]), pt.call(z[2], z[1]), pt.call(z[2], z[3]), pt.call(z[0], z[3])]); mb.poly("granito", q, y); col.poly(q, y)
			if z[2] - z[0] < 11.9 or fl > 0 or z[1] != -6: mb.poly("ceilplain", q, y + CH, false)
		for k in 4: # ขอบโถง ราวกระจก เสา
			var a: Vector2 = pt.call([-6, 6, 6, -6][k], [-6, -6, 6, 6][k]); var e: Vector2 = pt.call([6, 6, -6, -6][k], [-6, 6, 6, -6][k]); var d := (e - a).normalized(); var m := (a + e) / 2
			mb.box("trim", v3(m, y + (CH + FH) / 2 + .02), Vector3(12.3, FH - CH + .04, .3), yaw_x(d)); mb.cyl("trim", v3(a, y), .32, CH, 16); mb.cyl("gold", v3(a, y), .36, .12, 16); col.box(v3(a, y + 1.7), Vector3(.6, 3.4, .6))
			if fl > 0: mb.box("glassgreen", v3(m, y + .55), Vector3(11.6, .95, .02), yaw_x(d)); mb.box("steel", v3(m, y + 1.06), Vector3(11.7, .06, .06), yaw_x(d)); col.box(v3(m, y + .55), Vector3(12, 1.1, .1), yaw_x(d))
			for g in [-4.5, 0, 4.5]: b.items[fl].get_or_add("lamp", []).append(Transform3D(Basis(Vector3.UP, yaw_x(d)), v3(m + d * g - Vector2(-d.y, d.x) * 1.5, y + CH)))
		if fl == 0:
			mb.cyl("darkwood", v3(c, y), 2.6, .02, 40); mb.cyl("gold", v3(c, y + .004), 2.35, .02, 40); var g := atlas.emblem as Array; var R_ := v3(ex, 0) * 2.2; var U_ := v3(-f, 0) * 2.2; var cc := v3(c, y + .03); mb.image("atlas", cc - R_ - U_, cc + R_ - U_, cc + R_ + U_, cc - R_ + U_, Rect2(g[0] / 2048.0, g[1] / 2048.0, g[2] / 2048.0, g[3] / 2048.0))
			for k in 4: var sx: float = [-4.2, 4.2, 4.2, -4.2][k]; var sz: float = [-4.2, -4.2, 4.2, 4.2][k]; shell_item(b, "plant", pt.call(sx, sz), y, f, 0, 1.5); shell_item(b, "sofa", pt.call(sx * .62, sz * 1.02), y, f * (-1 if sz > 0 else 1), 0)
	var top := b.y0 + b.floors * FH
	for z in [[-hw, -hd, hw, -6], [-hw, 6, hw, hd], [-hw, -6, -6, 6], [6, -6, hw, 6]]: sh.poly("concrete", PackedVector2Array([pt.call(z[0], z[1]), pt.call(z[2], z[1]), pt.call(z[2], z[3]), pt.call(z[0], z[3])]), top)
	outline(b, sh, [pt.call(-hw, -hd), pt.call(hw, -hd), pt.call(hw, hd), pt.call(-hw, hd)], "trim", top, .9, 0, .25)
	outline(b, sh, [pt.call(-6, -6), pt.call(6, -6), pt.call(6, 6), pt.call(-6, 6)], "trim", top - .5, 1.3, 0, .25) # สกายไลท์
	sh.box("glassgreen", v3(c, top + .85), Vector3(12.2, .05, 12.2), yaw_x(ex))
	for k in 7: sh.box("alu", v3(pt.call(-6 + k * 2, 0), top + .88), Vector3(.1, .12, 12.2), yaw_x(ex)); sh.box("alu", v3(pt.call(0, -6 + k * 2), top + .88), Vector3(12.2, .12, .1), yaw_x(ex))
	var hz := hd - 6.5; var sw := hw * .5
	for k in [-1, 0, 1]: var w := 17.0 if k == 0 else sw; var x: float = k * (hw - sw / 2 - .3); var up := 1.8 if k == 0 else .9; sh.box("plaster", v3(pt.call(x, hz), top + up / 2), Vector3(w - .6, up, 11.4), yaw_x(ex)); hip(sh, pt.call(x, hz), ex if w > 12 else f, maxf(w, 12.0), minf(w, 12.0), top + up + .2, 3.0, "rooforange")
	for i in 8:
		for j in 3:
			for e in [-1, 1]: shell_item(b, "solarpanel", pt.call(e * (9.5 + i * 1.12) if absf(9.5 + i * 1.12) < hw - 1.5 else e * 9.5, -hd + 3.0 + j * 2.3), top, f)
	for i in 4: shell_item(b, "hvac", pt.call(-6 + i * 4, -hd + 2), top, f)
	# มุขหน้า: เสา + หน้าจั่ว + ป้าย
	var ph := top if big else b.y0 + 2 * FH; var nx := 6 if big else 4; var half := 9.0 if big else 6.5; var zf := hd + 3.6; var rr := .55 if big else .42
	sh.poly("granito", PackedVector2Array([pt.call(-half - 1, hd), pt.call(half + 1, hd), pt.call(half + 1, zf + 1), pt.call(-half - 1, zf + 1)]), b.y0); b.col[0].poly(PackedVector2Array([pt.call(-half - 1, hd), pt.call(half + 1, hd), pt.call(half + 1, zf + 1), pt.call(-half - 1, zf + 1)]), b.y0)
	sh.box("trim", v3(pt.call(0, hd + 2.3), b.y0 / 2 - .01), Vector3(half * 2 + 2.04, b.y0, 4.64), yaw_x(ex)); sh.box("granito", v3(pt.call(0, zf + 1.25), .037), Vector3(half * 2 + 2, .075, .5), yaw_x(ex))
	for i in nx:
		var x := -half + i * 2 * half / (nx - 1); var p: Vector2 = pt.call(x, zf); sh.box("trim", v3(p, b.y0 + .2), Vector3(rr * 2.6, .4, rr * 2.6), yaw_x(ex)); sh.cyl("trim", v3(p, b.y0 + .4), rr, ph - b.y0 - 1.0, 18, rr * .86); sh.box("trim", v3(p, ph - .45), Vector3(rr * 2.7, .3, rr * 2.7), yaw_x(ex)); b.col[0].box(v3(p, 2), Vector3(rr * 1.8, 4, rr * 1.8), yaw_x(ex))
	sh.box("trim", v3(pt.call(0, hd + 2.1), ph + .5), Vector3(half * 2 + 2, 1.6, 4.6), yaw_x(ex))
	var pa := v3(pt.call(-half - 1, hd + 4.45), ph + 1.3); var pb := v3(pt.call(half + 1, hd + 4.45), ph + 1.3); var pc := v3(pt.call(0, hd + 4.45), ph + (4.4 if big else 3.2)); sh.quadn("plaster", pa, pb, pc, pc, v3(f, 0))
	var bk := v3(-f * (5.2 if big else 4.4), 0); sh.quadn("rooforange", pa + v3(f, 0) * .3, pa + bk, pc + bk, pc + v3(f, 0) * .3, Vector3.UP); sh.quadn("rooforange", pb + bk, pb + v3(f, 0) * .3, pc + v3(f, 0) * .3, pc + bk, Vector3.UP); sh.bar("trim", pa + v3(f, 0) * .25, pc + v3(f, 0) * .25, .3); sh.bar("trim", pb + v3(f, 0) * .25, pc + v3(f, 0) * .25, .3)
	if big: img(sh, "sign", v3(pt.call(0, hd + 4.44), ph + .5), f, 11.2, 1.4); img(sh, "emblem", v3(pt.call(0, hd + 4.47), ph + 2.45), f, 1.7, 1.7)
	else: label(b, 0, b.name, v3(pt.call(0, hd + 4.46), ph + .5), f, 160, .011, Color("#26345f"))

func img(mb: MB, k: String, c: Vector3, n: Vector2, w: float, h: float, mat := "atlas") -> void:
	var t: Array = atlas[k]; var r := Vector3(n.y, 0, -n.x) * w / 2; var u := Vector3(0, h / 2, 0); var z := v3(n, 0) * .01; mb.image(mat, c - r - u + z, c + r - u + z, c + r + u + z, c - r + u + z, Rect2(t[0] / 2048.0, t[1] / 2048.0, t[2] / 2048.0, t[3] / 2048.0))

# ================= บันทึกอาคาร =================
func mi(parent: Node, name: String, mesh: Mesh, end := 0.0, begin := 0.0, shadow := true) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.name = name; n.mesh = mesh; n.visibility_range_end = end; n.visibility_range_begin = begin; n.visibility_range_end_margin = 2.0 if end > 0 else 0.0
	if not shadow: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bake and name not in ["Far", "HallFar", "Flag"] and not name.begins_with("Door"): _dump_inst(mesh, [Transform3D.IDENTITY], false)
	parent.add_child(n); return n

func mm(parent: Node, k: String, ts: Array, end := 0.0, shadow := false) -> void:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.mesh = props[k].mesh; m.instance_count = ts.size()
	if bake: _dump_inst(m.mesh, ts, true)
	for i in ts.size():
		var g := inst_light[inst_i] / 128.0 if inst_i < inst_light.size() else 1.0; inst_i += 1
		m.set_instance_transform(i, ts[i]); m.set_instance_color(i, Color(g, g, g))
	var n := MultiMeshInstance3D.new(); n.name = k; n.multimesh = m; n.visibility_range_end = end
	if not shadow: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)

func save_bld(b: Bld, far_all := 0.0) -> void:
	var nd := Node3D.new(); nd.name = b.id; mi(nd, "Shell", b.shell.mesh(mats))
	for fl in b.floors:
		var F := Node3D.new(); F.name = "Floor%d" % (fl + 1); nd.add_child(F)
		if not b.hall[fl].empty(): mi(F, "Hall", b.hall[fl].mesh(mats), 75)
		if not b.hallfar[fl].empty(): mi(F, "HallFar", b.hallfar[fl].mesh(mats), 0, 75, false)
		if b.id in ["Hall", "Science", "Library"]: # ไฟโถงกลาง
			for p in b.hall_lights: var li := OmniLight3D.new(); li.name = "HallLight"; li.position = v3(p, b.y0 + fl * FH + 2.7); li.omni_range = 9.5; li.omni_attenuation = .7; li.light_energy = .25; li.light_color = Color("#fff3de"); li.light_specular = .2; li.distance_fade_enabled = true; li.distance_fade_begin = 30.0; F.add_child(li, true)
		for k in b.items[fl]: mm(F, k, b.items[fl][k], 0.0 if k in ["hvac", "solarpanel"] else 60.0)
		for r in b.rooms:
			if r.fl != fl + 1: continue
			if r.has_meta("flip"):
				r.o += r.ds * r.L; r.ds = -r.ds; r.doors = r.doors.map(func(d): return [r.L - d[0], d[1]])
				r.set_meta("wins", r.get_meta("wins").map(func(w): return [r.L - w[0], w[1], w[2], w[3]]))
			R.furnish(r); var q := Node3D.new(); q.name = "Room_%s" % r.id; q.set_meta("room_name", r.name); q.set_meta("room_type", r.type); F.add_child(q); var big := maxf(r.L, r.D) / 2; q.add_to_group("rooms", true); q.set_meta("center", r.p3(r.L / 2, r.D / 2, 0)); var de := Node3D.new(); de.name = "Detail"; q.add_child(de)
			mi(de, "Mesh", r.mb.mesh(mats), NEAR + big, 0, false)
			if not r.far.empty(): mi(q, "Far", r.far.mesh(mats), 0, NEAR + big, false)
			if r.type != "guard": # ไฟในห้อง (ไม่มีเงา, หรี่หายเมื่ออยู่ไกล)
				var na := clampi(int(round(r.L / 7.0)), 1, 3); var nb := clampi(int(round(r.D / 8.0)), 1, 2)
				for i in na:
					for j in nb:
						var li := OmniLight3D.new(); li.name = "Light%d%d" % [i, j]; li.position = r.p3(r.L * (i + .5) / na, r.D * (j + .5) / nb, CH - .7); li.omni_range = 8.0; li.omni_attenuation = .7; li.light_energy = .3; li.light_color = Color("#fff3de"); li.light_specular = .25; li.distance_fade_enabled = true; li.distance_fade_begin = 24.0; li.distance_fade_length = 8.0; de.add_child(li)
			for k in r.items: mm(de, k, r.items[k], (NEAR if k in ["lamp", "curtain"] else NEAR_ITEM) + big)
		var body := StaticBody3D.new(); body.name = "Collision"; F.add_child(body); var cs := CollisionShape3D.new(); cs.name = "Shape"; cs.shape = b.col[fl].shape(); body.add_child(cs)
		var ld := Node3D.new(); ld.name = "Labels"; F.add_child(ld); var i := 0
		for l in b.labels:
			if l.fl != fl: continue
			var t := Label3D.new(); t.text = l.t; t.font = font; t.font_size = 72; t.outline_size = 0; t.pixel_size = l.s; t.modulate = l.c; t.position = l.p; t.rotation.y = l.y; t.visibility_range_end = l.d; t.double_sided = false; t.shaded = false; t.name = "Label%d" % i; i += 1; ld.add_child(t)
		var dn := Node3D.new(); dn.name = "Doors"; F.add_child(dn); i = 0
		for d in b.doors:
			if d.fl != fl: continue
			var m := mi(dn, "Door%d" % i, props[d.k].mesh, 46, 0, false); i += 1; m.transform = d.t; (_dump_inst(m.mesh, [d.t], false) if bake else null); m.add_to_group("doors", true); m.set_meta("open", d.open); m.set_meta("center", d.c)
	own(nd, nd); var ps := PackedScene.new(); ps.pack(nd); var path := "res://map/%s.scn" % b.id; ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS)
	var inst: Node = load(path).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE); school.add_child(inst); inst.owner = school; print("  ", b.name, ": ", b.rooms.size(), " ห้อง")

func own(n: Node, o: Node) -> void:
	for c in n.get_children(): c.owner = o; own(c, o)

# ================= ผังอาคารเรียน =================
func cls(g: int, a: int, n: int, w := 9.0) -> Array:
	var o := []; for i in n: o.append({"w": w, "k": "class", "n": "ม.%d/%d" % [g, a + i]})
	return o
func sp(l: Array, w := 9.0) -> Array:
	var o := []; for i in l: o.append({"w": w, "k": i[0], "n": i[1]})
	return o
func mid(l: float, k: String, n: String) -> Array: return [{"w": l - 14.2, "k": k, "n": n}, {"w": 4.6, "k": "wcm", "n": "ห้องน้ำชาย"}, {"w": 4.6, "k": "wcf", "n": "ห้องน้ำหญิง"}, {"w": 5.0, "k": "stair"}]

func _academic() -> void:
	var st := [{"w": 6.0, "k": "stair"}]; var dl := 14.0 * sqrt(2.0)
	var kn := [["ห้องพักครู ม.ต้น", "มุมอ่านหนังสือ"], ["สภานักเรียน", "ห้องพักครู"], ["ห้องโครงงาน", "มุมติวเพื่อน"], ["ห้องเก็บสื่อ", "ชมรมวรรณศิลป์"]]
	var rk := func(fl: int) -> Array: return [[kn[fl][0]], [kn[fl][1]]]
	# อาคาร 1 (ตะวันตกเฉียงเหนือ) ม.ต้น
	var f1 := [["scout", "ห้องลูกเสือ"], ["home", "ห้องคหกรรม"], ["art", "ห้องศิลปะ"], ["thaimusic", "ห้องดนตรีไทย"], ["dance", "ห้องนาฏศิลป์"], ["coop", "สหกรณ์โรงเรียน"], ["guidance", "ห้องแนะแนว"], ["nurse", "ห้องพยาบาล"]]
	var plan := []
	for fl in 4: plan.append({"kite": rk.call(fl), "rows": [st + (sp(f1.slice(0, 4)) if fl == 0 else cls(fl, 1, 4)), mid(dl, "teacher", "หมวดวิชา ชั้น %d" % (fl + 1)), sp(f1.slice(4)) if fl == 0 else cls(fl, 5, 4)]})
	var b := Bld.new("Building1", "อาคาร 1", 1, 4); wing(b, [Vector2(-80, -24), Vector2(-80, -66), Vector2(-66, -80), Vector2(-30, -80)], -1, plan, "roofnavy", false, 0); save_bld(b)
	# อาคาร 2 (ตะวันออกเฉียงเหนือ) ม.ปลาย
	f1 = [["com", "คอมพิวเตอร์ 1"], ["com", "คอมพิวเตอร์ 2"], ["robot", "ห้องหุ่นยนต์ & AI"], ["lang", "ห้อง Sound Lab"], ["music", "ห้องดนตรีสากล"], ["studio", "สตูดิโอถ่ายทำ"], ["av", "ห้องโสตทัศนฯ"], ["robot", "ห้อง STEM"]]; plan = []
	for fl in 4: plan.append({"kite": rk.call(fl), "rows": [st + (sp(f1.slice(0, 4)) if fl == 0 else cls(fl + 3, 1, 4)), mid(dl, "teacher", "หมวดวิชา ชั้น %d" % (fl + 1)), sp(f1.slice(4)) if fl == 0 else cls(fl + 3, 5, 4)]})
	b = Bld.new("Building2", "อาคาร 2", 2, 4); wing(b, [Vector2(80, -24), Vector2(80, -66), Vector2(66, -80), Vector2(30, -80)], 1, plan, "roofnavy", false, 0); save_bld(b)
	# อาคาร 3-4 (ด้านหน้า)
	var lg := [["lang", "ห้องภาษาอังกฤษ"], ["lang", "ห้องภาษาจีน"], ["lang", "ห้องภาษาญี่ปุ่น"], ["lang", "ห้องภาษาฝรั่งเศส"], ["lang", "ห้องภาษาเกาหลี"], ["lang", "ห้องภาษาเยอรมัน"]]; plan = []
	for fl in 4: plan.append({"kite": rk.call(fl), "rows": [sp(lg.slice(0, 4)) if fl == 3 else cls(fl + 1, 9, 4), mid(dl, "teacher", "ห้องพักครู ชั้น %d" % (fl + 1)), sp(lg.slice(4)) if fl == 3 else cls(fl + 1, 13, 2)]})
	b = Bld.new("Building3", "อาคาร 3", 3, 4); wing(b, [Vector2(-80, 24), Vector2(-80, 60), Vector2(-66, 74), Vector2(-48, 74)], 1, plan, "rooforange", true, 0); save_bld(b)
	lg = [["class", "ห้องคณิตศาสตร์ 1"], ["class", "ห้องคณิตศาสตร์ 2"], ["class", "ห้องภาษาไทย"], ["class", "ห้องสังคมศึกษา"], ["meeting", "ห้องประชุมย่อย"], ["lounge", "Co-Learning"]]; plan = []
	for fl in 4: plan.append({"kite": rk.call(fl), "rows": [sp(lg.slice(0, 4)) if fl == 3 else cls(fl + 4, 9, 4), mid(dl, "teacher", "ห้องพักครู ชั้น %d" % (fl + 1)), sp(lg.slice(4)) if fl == 3 else cls(fl + 4, 13, 2)]})
	b = Bld.new("Building4", "อาคาร 4", 4, 4); wing(b, [Vector2(80, 24), Vector2(80, 60), Vector2(66, 74), Vector2(48, 74)], -1, plan, "rooforange", true, 0); save_bld(b)
	# อาคารหอประชุม (เหนือ) [หลังซ้าย, หลังขวา, หน้าซ้าย, หน้าขวา, ซ้าย, ขวา, กลางหน้า]
	b = Bld.new("Hall", "อาคารหอประชุม", 5, 4); block(b, Vector2(0, -64), Vector2(0, 1), 54, 44, [
		[["assembly", "หอประชุมเล็ก 1"], ["assembly", "หอประชุมเล็ก 2"], ["museum", "หอเกียรติยศ"], ["office", "ทะเบียน-วัดผล"], ["canteen", "โรงอาหาร 2"], ["lounge", "โถงกิจกรรม"], ["lobby", "โถงต้อนรับ"]],
		[["av", "ห้องบรรยาย 1"], ["av", "ห้องบรรยาย 2"], ["meeting", "ห้องประชุมใหญ่"], ["buddha", "ห้องจริยธรรม"], ["library", "ห้องสืบค้น"], ["lounge", "Co-Working Space"], ["meeting", "ห้องรับรอง"]],
		[["av", "ห้องบรรยาย 3"], ["av", "ห้องบรรยาย 4"], ["com", "คอมพิวเตอร์ 3"], ["com", "คอมพิวเตอร์ 4"], ["robot", "Maker Space"], ["art", "แกลเลอรีศิลปะ"], ["teacher", "ห้องวิชาการ"]],
		[["music", "ห้องวงโยธวาทิต"], ["music", "ห้องขับร้องประสานเสียง"], ["dance", "ห้องนาฏศิลป์ใหญ่"], ["dance", "ห้องการแสดง"], ["thaimusic", "วงปี่พาทย์"], ["studio", "สตูดิโอใหญ่"], ["lounge", "ระเบียงพักผ่อน"]]], true, ["อาคารวิทยาศาสตร์", "อาคารหอสมุด"]); save_bld(b)
	b = Bld.new("Science", "อาคารวิทยาศาสตร์", 6, 4); var pl := [[["canteen", "โรงอาหาร โซน A"], ["canteen", "โรงอาหาร โซน B"], ["canteen", "โรงอาหาร โซน C"], ["canteen", "โรงอาหาร โซน D"], ["canteen", "โรงอาหารกลาง"], ["coop", "มินิมาร์ท"], ["lobby", "โถงอาคารวิทย์"]]]
	for z in [["chem", "เคมี"], ["phys", "ฟิสิกส์"], ["bio", "ชีววิทยา"]]: var l := []; (func(): for i in 6: l.append([z[0], "ปฏิบัติการ%s %d" % [z[1], i + 1]])).call(); l.append(["teacher", "ห้องเตรียม%s" % z[1]]); pl.append(l)
	block(b, Vector2(-69, 0), Vector2(1, 0), 44, 46, pl, false, ["อาคารอำนวยการ", "อาคารหอประชุม"]); save_bld(b)
	b = Bld.new("Library", "อาคารหอสมุด", 7, 4); block(b, Vector2(69, 0), Vector2(-1, 0), 44, 46, [
		[["library", "หอสมุดกลาง โซน 1"], ["library", "หอสมุดกลาง โซน 2"], ["library", "หนังสือต่างประเทศ"], ["library", "วารสาร"], ["lounge", "คาเฟ่หนังสือ"], ["library", "มุมเยาวชน"], ["lobby", "โถงหอสมุด"]],
		[["library", "หนังสืออ้างอิง"], ["library", "ห้องอ่านเงียบ"], ["meeting", "ห้องติวกลุ่ม 1"], ["meeting", "ห้องติวกลุ่ม 2"], ["com", "E-Library"], ["av", "ห้องฉายภาพยนตร์"], ["lounge", "มุมพักผ่อน"]],
		[["com", "คอมพิวเตอร์ 5"], ["com", "คอมพิวเตอร์ 6"], ["robot", "AI Lab"], ["robot", "IoT Lab"], ["com", "ศูนย์ ICT"], ["lang", "ศูนย์ภาษา"], ["office", "ห้องผู้ดูแลระบบ"]],
		[["art", "ห้องจิตรกรรม"], ["art", "ห้องประติมากรรม"], ["home", "ห้องอาหาร-ขนม"], ["home", "ห้องตัดเย็บ"], ["lecture", "ห้องสัมมนา"], ["lounge", "ลานสร้างสรรค์"], ["teacher", "ห้องพักครูศิลป์"]]], false, ["อาคารหอประชุม", "อาคารอำนวยการ"]); save_bld(b)
	_admin()

func _admin() -> void:
	var b := Bld.new("Admin", "อาคารอำนวยการ", 8, 3); var c := Vector2(0, 50); var sh := b.shell; var X := Vector2(1, 0); var Z := Vector2(0, 1); var w := 8.25
	var n := [[["office", "ประชาสัมพันธ์"], ["office", "ห้องการเงิน"], ["office", "ห้องธุรการ"], ["nurse", "ห้องพยาบาลกลาง"], ["meeting", "ห้องรับรองแขก"], ["office", "ฝ่ายปกครอง"], ["office", "งานบุคคล"], ["guidance", "งานแนะแนว"]],
		[["director", "ห้องผู้อำนวยการ"], ["director", "รองฯ วิชาการ"], ["director", "รองฯ บริหาร"], ["director", "รองฯ กิจการ"], ["meeting", "ห้องประชุม 1"], ["meeting", "ห้องประชุม 2"], ["office", "เลขานุการ"], ["office", "แผนงาน"], ["meeting", "ห้องประชุมบอร์ด"], ["lounge", "โถงพักคอย"]],
		[["office", "สมาคมผู้ปกครอง"], ["office", "ศิษย์เก่า"], ["office", "ประกันคุณภาพ"], ["office", "วิเทศสัมพันธ์"], ["studio", "ห้องกระจายเสียง"], ["com", "ห้องอบรมครู"], ["store", "ห้องเอกสาร"], ["store", "ห้องพัสดุ"], ["museum", "หอประวัติ"], ["lounge", "ห้องพักครูรวม"]]]
	for fl in 3:
		var N: Array = n[fl]; var y := b.y0 + fl * FH; var en := [{"ext": true}, {"ext": true}]; var mk := func(i: int) -> Dictionary: return {"w": w, "k": N[i][0], "n": N[i][1]}
		var cf := {"w": 12.0, "k": "lobby", "n": "โถงหน้า", "open": true, "front": true} if fl == 0 else {"w": 12.0, "k": N[8][0], "n": N[8][1]}; var cb := {"w": 12.0, "k": "lobby", "n": "โถงหลัง", "open": true, "front": true} if fl == 0 else {"w": 12.0, "k": N[9][0], "n": N[9][1]}
		row(b, fl, c + Vector2(-27, 1.6), X, Z, 7.4, [mk.call(0), mk.call(1), {"w": 4.5, "k": "wcm", "n": "ห้องน้ำชาย"}, cf, {"w": 4.5, "k": "wcf", "n": "ห้องน้ำหญิง"}, mk.call(2), mk.call(3)], {"ends": en, "arch": true})
		row(b, fl, c + Vector2(-27, -1.6), X, -Z, 7.4, [mk.call(4), mk.call(5), {"w": 4.5, "k": "stair"}, cb, {"w": 4.5, "k": "stair"}, mk.call(6), mk.call(7)], {"ends": en, "arch": true})
		var q := PackedVector2Array([c + Vector2(-27, -1.6), c + Vector2(27, -1.6), c + Vector2(27, 1.6), c + Vector2(-27, 1.6)]); ceil_floor(null, b.hall[fl], q, y, "granito", "ceilplain", b.col[fl])
		for e in [-1, 1]: wall(b, fl, c + Vector2(27 * e, -1.6), c + Vector2(27 * e, 1.6), X * -e, y, {"mp": "wallpaint", "mbp": b.hall[fl], "hp": CH, "mn": "stone" if fl == 0 else "plaster", "mbn": sh, "hn": FH, "yn": -b.y0 if fl == 0 else 0.0}, [{"s": 1.6, "w": 2.2, "y0": 0.0, "y1": 2.5, "k": "glassdoor"} if fl == LINK else {"s": 1.6, "w": 1.8, "y0": .9, "y1": 2.7, "k": "win"}])
		if fl == LINK:
			for e in [-1, 1]: sh.box("fab_navy", v3(c + Vector2(26.885 * e, 0), y + 2.86), Vector3(3.1, .44, .03), yaw_x(Z)); label(b, fl, "สะพานเชื่อม » %s / %s" % (["วิทยาศาสตร์", "อาคาร 3"] if e < 0 else ["หอสมุด", "อาคาร 4"]), v3(c + Vector2(26.865 * e, 0), y + 2.86), X * -e, 22, .0019)
		for i in 9: b.items[fl].get_or_add("lamp", []).append(Transform3D(Basis.IDENTITY, v3(c + Vector2(-24 + i * 6, 0), y + CH)))
	var top := b.y0 + 3 * FH; var o := [c + Vector2(-27, -9), c + Vector2(27, -9), c + Vector2(27, 9), c + Vector2(-27, 9)]; sh.poly("concrete", PackedVector2Array(o), top); outline(b, sh, o, "trim", top, .8, 0, .22)
	for k in [-1, 0, 1]: var up := 2.0 if k == 0 else .9; sh.box("plaster", v3(c + Vector2(k * 19, 1), top + up / 2), Vector3(13.4 if k else 14.4, up, 13)); hip(sh, c + Vector2(k * 19, 1), X, 14.5 if k else 15.5, 14, top + up + .2, 3.4 if k else 4.2, "rooforange" if k else "roofnavy")
	# มุขจอดรถ
	for x in [-7, 7]:
		for z in [15.5, 11]: sh.box("stone", v3(c + Vector2(x, z), 1.9), Vector3(1.1, 3.8, 1.1)); b.col[0].box(v3(c + Vector2(x, z), 1.9), Vector3(1.1, 3.8, 1.1))
	sh.box("trim", v3(c + Vector2(0, 13), 4.35), Vector3(16.5, 1.0, 8.2)); sh.box("concrete", v3(c + Vector2(0, 13), 4.88), Vector3(15.6, .1, 7.4)); outline(b, sh, [c + Vector2(-8, 9.3), c + Vector2(8, 9.3), c + Vector2(8, 16.8), c + Vector2(-8, 16.8)], "trim", 4.9, .7, 0, .2)
	img(sh, "sign", Vector3(0, 4.35, c.y + 17.1), Z, 7.2, .9); label(b, 0, "อาคารอำนวยการ", Vector3(0, 12.3, c.y + 9.24), Z, 160, .0095, Color("#26345f")); save_bld(b)

# ================= โรงยิม =================
func _gym() -> void:
	var b := Bld.new("Gym", "โรงยิมเนเซียม", 9, 2); var c := Vector2(241, 66); var f := Vector2(-1, 0); var ex := Vector2(0, 1); var sh := b.shell; var pt := func(x: float, z: float) -> Vector2: return c + ex * x + f * z
	var H := 13.5; var mb: MB = b.hall[0]; var col: Lib.Col = b.col[0]; var y := b.y0; var ends := [{"ext": true}, {"ext": true}]
	row(b, 0, pt.call(-32, 27), ex, f, 11, [{"w": 14.0, "k": "fit", "n": "ฟิตเนส"}, {"w": 5.0, "k": "wcm", "n": "ห้องน้ำชาย"}, {"w": 5.0, "k": "wcf", "n": "ห้องน้ำหญิง"}, {"w": 16.0, "k": "lobby", "n": "โถงโรงยิม", "open": true, "front": true}, {"w": 5.0, "k": "stair"}, {"w": 5.0, "k": "office", "n": "ห้องพักครูพละ"}, {"w": 14.0, "k": "pingpong", "n": "ห้องเทเบิลเทนนิส"}], {"ends": ends, "ext": "brick"})
	row(b, 1, pt.call(-32, 27), ex, f, 11, [{"w": 14.0, "k": "martial", "n": "ห้องเทควันโด"}, {"w": 5.0, "k": "store", "n": "ห้องเก็บถ้วยรางวัล"}, {"w": 5.0, "k": "office", "n": "ห้องควบคุมเสียง"}, {"w": 16.0, "k": "lounge", "n": "ห้องรับรองนักกีฬา"}, {"w": 5.0, "k": "stair"}, {"w": 5.0, "k": "teacher", "n": "ห้องกรรมการ"}, {"w": 14.0, "k": "dance", "n": "ห้องแอโรบิก"}], {"ends": ends, "ext": "plaster"})
	# ห้องด้านข้างสนาม
	row(b, 0, pt.call(-24, 24), -f, -ex, 8, [{"w": 14.0, "k": "martial", "n": "ห้องยูโด"}, {"w": 12.0, "k": "locker", "n": "ล็อกเกอร์ชาย"}, {"w": 10.0, "k": "shower", "n": "ห้องอาบน้ำชาย"}, {"w": 12.0, "k": "sportstore", "n": "ห้องอุปกรณ์กีฬา"}, {"w": 14.0, "k": "store", "n": "ห้องเก็บเวที"}], {"ends": [{"ext": true, "blind": false}, {"ext": true}], "ext": "brick"})
	row(b, 0, pt.call(24, 24), -f, ex, 8, [{"w": 14.0, "k": "fit", "n": "ห้องเวทเทรนนิ่ง"}, {"w": 12.0, "k": "locker", "n": "ล็อกเกอร์หญิง"}, {"w": 10.0, "k": "shower", "n": "ห้องอาบน้ำหญิง"}, {"w": 12.0, "k": "nurse", "n": "ห้องปฐมพยาบาล"}, {"w": 14.0, "k": "locker", "n": "ห้องแต่งตัวนักแสดง"}], {"ends": [{"ext": true, "blind": false}, {"ext": true}], "ext": "brick"})
	for e in [-1, 1]:
		var q := PackedVector2Array([pt.call(24 * e, -38), pt.call(32.2 * e, -38), pt.call(32.2 * e, 24), pt.call(24 * e, 24)]); sh.poly("concrete", q, y + FH); outline(b, sh, [q[0], q[1], q[2], q[3]], "trim", y + FH, .6, 0, .16)
	# สนาม
	var A := func(x0: float, z0: float, x1: float, z1: float) -> PackedVector2Array: return PackedVector2Array([pt.call(x0, z0), pt.call(x1, z0), pt.call(x1, z1), pt.call(x0, z1)])
	mb.poly("maple", A.call(-24, -38, 24, 27), y); mb.poly("granito", A.call(-32, 24, -24, 27), y); mb.poly("granito", A.call(24, 24, 32, 27), y); col.poly(A.call(-32, 24, 32, 27), y); col.poly(A.call(-24, -38, 24, 24), y)
	var ln := func(x0: float, z0: float, x1: float, z1: float, m := "line", hh := .006) -> void: mb.poly(m, A.call(x0, z0, x1, z1), y + hh)
	var rect := func(x0: float, z0: float, x1: float, z1: float, m: String) -> void: ln.call(x0, z0, x1, z0 + .05, m); ln.call(x0, z1 - .05, x1, z1, m); ln.call(x0, z0, x0 + .05, z1, m); ln.call(x1 - .05, z0, x1, z1, m)
	var arc := func(x: float, z: float, r: float, a0: float, a1: float, m: String) -> void:
		for k in 24: var t0 := lerpf(a0, a1, k / 24.0); var t1 := lerpf(a0, a1, (k + 1) / 24.0); mb.poly(m, PackedVector2Array([pt.call(x + cos(t0) * r, z + sin(t0) * r), pt.call(x + cos(t1) * r, z + sin(t1) * r), pt.call(x + cos(t1) * (r - .05), z + sin(t1) * (r - .05)), pt.call(x + cos(t0) * (r - .05), z + sin(t0) * (r - .05))]), y + .007)
	mb.poly("court_blue", A.call(-7.5, -18, 7.5, 10), y + .003)
	for e in [-1, 1]: mb.poly("red", A.call(-2.45, -4 + e * 14, 2.45, -4 + e * 8.2), y + .005); rect.call(-2.45, minf(-4 + e * 14, -4 + e * 8.2), 2.45, maxf(-4 + e * 14, -4 + e * 8.2), "line"); arc.call(0, -4 + e * 8.2, 1.8, 0, TAU, "line"); arc.call(0, -4 + e * 12.42, 6.75, PI * .0 if e < 0 else PI, PI if e < 0 else TAU, "line"); shell_item(b, "hoop", pt.call(0, -4 + e * 15.0), y, -f * e, 0)
	rect.call(-7.5, -18, 7.5, 10, "line"); ln.call(-7.5, -4.025, 7.5, -3.975); arc.call(0, -4, 1.8, 0, TAU, "line"); rect.call(-4.5, -13, 4.5, 5, "lineyellow")
	for x in [-5, 5]: rect.call(x - 3.05, 12.2, x + 3.05, 22.9 + .7, "line"); ln.call(x - .025, 12.2, x + .025, 23.6); shell_item(b, "bnet", pt.call(x, 17.9), y, f, 0)
	# อัฒจันทร์ 7 ขั้น
	for e in [-1, 1]:
		for k in 7:
			var x0 := 14.5 + k * 1.15; var hh := .42 * (k + 1); mb.box("blue" if k % 2 == 0 else "court_blue", v3(pt.call(e * (x0 + .575), -4), y + hh / 2), Vector3(1.15, hh, 34), yaw_x(ex)); col.box(v3(pt.call(e * (x0 + .575), -4), y + hh / 2), Vector3(1.15, hh, 34), yaw_x(ex))
			for s in 54: if absf(-20.4 + s * .62 + 9.2) > .6 and absf(-20.4 + s * .62 - 1.3) > .6: shell_bleacher(b, pt.call(e * (x0 + .7), -20.4 + s * .62), y + hh, ex * -e)
			for s in [-9.2, 1.3, ]: mb.box("yellow", v3(pt.call(e * (x0 - .12), s), y + hh - .21), Vector3(.28, .01, 1.0), yaw_x(ex)); mb.box("concrete", v3(pt.call(e * (x0 - .14), s), y + hh - .32), Vector3(.3, .21, 1.0), yaw_x(ex)); col.box(v3(pt.call(e * (x0 - .14), s), y + hh - .32), Vector3(.3, .21, 1.0), yaw_x(ex))
	# เวที
	mb.box("woodfloor", v3(pt.call(0, -33.5), y + .55), Vector3(26, 1.1, 9), yaw_x(ex)); col.box(v3(pt.call(0, -33.5), y + .55), Vector3(26, 1.1, 9), yaw_x(ex)); img(mb, "stage", v3(pt.call(0, -37.7), y + 5.2), f, 15, 7.5, "screen")
	for e in [-1, 1]:
		for k in 4: mb.box("darkwood", v3(pt.call(e * 14.2, -30.2 - k * .38), y + .14 * (k + 1)), Vector3(2.4, .28 * (k + 1), .38), yaw_x(ex)); col.box(v3(pt.call(e * 14.2, -30.2 - k * .38), y + .14 * (k + 1)), Vector3(2.4, .28 * (k + 1), .38), yaw_x(ex))
		for k in 3: b.items[0].get_or_add("stagecurtain", []).append(Transform3D(Basis(Vector3.UP, yaw_x(ex)) * Basis.from_scale(Vector3(1.4, 7.5, 1)), v3(pt.call(e * (8.8 + k * 1.5), -37.2), y + 1.1)))
	shell_item(b, "podium", pt.call(5, -31), y + 1.1, f, 0); shell_item(b, "flags", pt.call(-7, -36), y + 1.1, f, 0); shell_item(b, "altar", pt.call(8, -36), y + 1.1, f, 0)
	# ผนังสนาม: เหนือห้องด้านข้าง มีช่องแสง
	for e in [-1, 1]:
		var w0: Vector2 = pt.call(24 * e, -38); var w1: Vector2 = pt.call(24 * e, 24); var wo := []
		for k in 9: wo.append({"s": 4 + k * 6.3, "w": 4.2, "y0": 2.2, "y1": 5.0, "k": "win"})
		_face(mb, "wallpaint", w0, (w1 - w0).normalized(), 62, ex * -e, T / 2, y + CH, y + FH, y, []); wall(b, 1, w0, w1, ex * -e, y + FH, {"mp": "wallpaint", "mbp": mb, "hp": H - FH, "mn": "plaster", "mbn": sh, "hn": H - FH, "gm": mb, "gf": b.hallfar[0]}, wo)
		wall(b, 1, w1, pt.call(24 * e, 27), ex * -e, y + 2 * FH, {"mp": "wallpaint", "mbp": mb, "hp": H - 2 * FH, "mn": "plaster", "mbn": sh, "hn": H - 2 * FH}, [])
		for k in 6: mb.box("steel", v3(pt.call(e * 23.7, -36 + k * 11.5), y + H / 2), Vector3(.35, H, .4), yaw_x(ex)) if k != 5 else null
	wall(b, 0, pt.call(-24, -38), pt.call(24, -38), f, y, {"mp": "wallpaint", "mbp": mb, "hp": H + 3, "mn": "brick", "mbn": sh, "hn": H + 3, "yn": -y}, [])
	# ผนังหน้าเหนือชั้น 2 และแกลเลอรีชั้น 2
	var y2 := y + FH; mb.poly("granito", A.call(-32, 24, 32, 27), y2); b.col[1].poly(A.call(-32, 24, 32, 27), y2); mb.poly("ceilplain", A.call(-32, 24, 32, 27), y + CH, false); mb.box("trim", v3(pt.call(0, 24), y2 - .25), Vector3(64, .55, .3), yaw_x(ex)); mb.poly("ceilplain", A.call(-32, 24, -24, 27), y2 + CH, false); mb.poly("ceilplain", A.call(24, 24, 32, 27), y2 + CH, false)
	mb.box("glassgreen", v3(pt.call(0, 24.05), y2 + .55), Vector3(64, .95, .02), yaw_x(ex)); mb.box("steel", v3(pt.call(0, 24.05), y2 + 1.06), Vector3(64, .06, .06), yaw_x(ex)); b.col[1].box(v3(pt.call(0, 24.05), y2 + .55), Vector3(64, 1.1, .1), yaw_x(ex))
	for e in [-1, 1]:
		for fl in 2: wall(b, fl, pt.call(32 * e, 24), pt.call(32 * e, 27), ex * -e, y + fl * FH, {"mp": "wallpaint", "mbp": mb, "hp": FH, "mn": "brick" if fl == 0 else "plaster", "mbn": sh, "hn": FH, "yn": -y if fl == 0 else 0.0}, [])
		wall(b, 1, pt.call(24 * e, 24), pt.call(32 * e, 24), f, y2, {"mp": "wallpaint", "mbp": mb, "hp": FH, "mn": "plaster", "mbn": sh, "hn": FH}, [])
	_face(mb, "wallpaint", pt.call(-24, 27), ex, 48, -f, .1, y + 2 * FH - .5, y + H + 3, y, []); _face(sh, "plaster", pt.call(-24, 27), ex, 48, f, .1, y + 2 * FH, y + H + 3, y, [])
	sh.poly("concrete", A.call(-32.2, 24, 32.2, 38.2), y + 2 * FH); outline(b, sh, [pt.call(-32, 24), pt.call(32, 24), pt.call(32, 38), pt.call(-32, 38)], "trim", y + 2 * FH, .7, 0, .25)
	# หลังคาโค้ง + โครงถัก
	var n := 16; var R0 := func(k: float) -> Array: var t := k / n * 2 - 1; return [t * 25.2, y + H + 3.2 * (1 - t * t)]
	for k in n:
		var p: Array = R0.call(k); var q: Array = R0.call(k + 1)
		for lay in 2: var h: float = lay * -.25; sh.quadn("metalroof", v3(pt.call(p[0], 29.5), p[1] + h), v3(pt.call(p[0], -40), p[1] + h), v3(pt.call(q[0], -40), q[1] + h), v3(pt.call(q[0], 29.5), q[1] + h), Vector3.UP if lay == 0 else Vector3.DOWN)
		for z in [29.5, -40]: sh.quadn("trim", v3(pt.call(p[0], z), p[1] - .5), v3(pt.call(q[0], z), q[1] - .5), v3(pt.call(q[0], z), q[1] + .1), v3(pt.call(p[0], z), p[1] + .1), v3(f, 0) * (1 if z > 0 else -1))
		for j in 7: var z := -35.0 + j * 10; mb.bar("steel", v3(pt.call(p[0] * .95, z), p[1] - .45), v3(pt.call(q[0] * .95, z), q[1] - .45), .18); mb.bar("steel", v3(pt.call(p[0] * .95, z), p[1] - 1.6), v3(pt.call(q[0] * .95, z), q[1] - 1.6), .16); mb.bar("steel", v3(pt.call(p[0] * .95, z), p[1] - 1.6), v3(pt.call(q[0] * .95, z), q[1] - .45), .09)
	for i in 5:
		for j in 7: var p: Array = R0.call(3.0 + i * 2.5); b.items[0].get_or_add("lamp", []).append(Transform3D(Basis(Vector3.UP, 0).scaled(Vector3(2, 1, 2.4)), v3(pt.call(p[0], -30 + j * 8.5), p[1] - 1.75)))
	img(mb, "score", v3(pt.call(0, 26.85), y + 10), -f, 8, 2, "screen"); img(mb, "sport", v3(pt.call(-23.8, 20), y + 7), ex, 3, 3)
	# กันสาดหน้า + ป้าย
	for k in 12: # ผนังโค้งด้านหน้า
		var t0 := k / 12.0 * 2 - 1; var t1 := (k + 1) / 12.0 * 2 - 1; var z0 := 38.2 + 5.0 * (1 - t0 * t0); var z1 := 38.2 + 5.0 * (1 - t1 * t1); var a: Vector2 = pt.call(t0 * 32, z0); var e: Vector2 = pt.call(t1 * 32, z1)
		sh.quadn("metalroof", v3(a, y + 2 * FH + .1), v3(e, y + 2 * FH + .1), v3(pt.call(t1 * 32, 38), y + 2 * FH + .5), v3(pt.call(t0 * 32, 38), y + 2 * FH + .5), Vector3.UP); sh.quadn("trim", v3(a, y + 2 * FH - .7), v3(e, y + 2 * FH - .7), v3(e, y + 2 * FH + .1), v3(a, y + 2 * FH + .1), v3(f, 0)); sh.quadn("ceilplain", v3(a, y + 2 * FH - .7), v3(e, y + 2 * FH - .7), v3(pt.call(t1 * 32, 38), y + 2 * FH - .5), v3(pt.call(t0 * 32, 38), y + 2 * FH - .5), Vector3.DOWN)
		if k > 0: sh.cyl("trim", v3(pt.call(t0 * 32, z0 - .6), 0), .35, y + 2 * FH - .6, 14); col.box(v3(pt.call(t0 * 32, z0 - .6), 2), Vector3(.6, 4, .6))
	label(b, 0, "โรงยิมเนเซียม", v3(pt.call(0, 43.35), y + 2 * FH - .3), f, 220, .009, Color("#26345f")); index.append({"id": "9000", "name": "สนามกลางโรงยิม", "b": b.name, "f": 1, "t": "arena", "p": _v(v3(pt.call(-11, 20), y + .1)), "y": snappedf(yaw_of(f), .01), "c": _v(v3(pt.call(0, 8), y))}); save_bld(b)

func shell_bleacher(b: Bld, p: Vector2, y: float, f: Vector2) -> void: b.items[0].get_or_add("bleacher", []).append(Transform3D(Basis(Vector3.UP, yaw_of(f)), v3(p, y)))

# ================= อาคารเล็ก =================
func _small() -> void:
	var X := Vector2(1, 0); var Z := Vector2(0, 1)
	# อาคารสระว่ายน้ำ
	var b := Bld.new("PoolHouse", "อาคารสระว่ายน้ำ", 10, 1); var en := [{"ext": true}, {"ext": true}]; row(b, 0, Vector2(206, -43), X, -Z, 7, [{"w": 9.0, "k": "locker", "n": "ล็อกเกอร์ชาย"}, {"w": 6.0, "k": "shower", "n": "อาบน้ำชาย"}, {"w": 7.0, "k": "nurse", "n": "ไลฟ์การ์ด-ปฐมพยาบาล"}, {"w": 6.0, "k": "shower", "n": "อาบน้ำหญิง"}, {"w": 9.0, "k": "locker", "n": "ล็อกเกอร์หญิง"}], {"ends": en, "corr": "plaster"})
	var q := [Vector2(206, -50), Vector2(243, -50), Vector2(243, -41), Vector2(206, -41)]; b.shell.poly("concrete", PackedVector2Array(q), BASE + FH); b.shell.poly("ceilplain", PackedVector2Array([Vector2(206, -43), Vector2(243, -43), Vector2(243, -41), Vector2(206, -41)]), BASE + CH, false); outline(b, b.shell, q, "trim", BASE + CH, .9, 0, .2); b.shell.rect("granito", 206, -43, 243, -41, BASE); b.col[0].poly(PackedVector2Array([Vector2(206, -43), Vector2(243, -43), Vector2(243, -41), Vector2(206, -41)]), BASE)
	for i in 7: b.shell.cyl("trim", Vector3(206.3 + i * 6.07, 0, -41.3), .2, BASE + CH, 10)
	save_bld(b)
	# โรงกีฬาในร่ม หลังคาโค้ง
	b = Bld.new("SportsShed", "โรงกีฬาในร่ม", 11, 1); row(b, 0, Vector2(219, -94), Z, -X, 18, [{"w": 24.0, "k": "pingpong", "n": "โรงเทเบิลเทนนิส", "doors": [[6, 1.7], [18, 1.7]]}, {"w": 6.0, "k": "sportstore", "n": "ห้องอุปกรณ์เทนนิส"}, {"w": 6.0, "k": "locker", "n": "ห้องพักนักกีฬา"}], {"ends": en, "ext": "brick", "corr": "plaster"}); var n := 14
	for k in n:
		var t0 := PI * k / n; var t1 := PI * (k + 1) / n; var p0 := Vector2(210 - cos(t0) * 9.8, BASE + FH - .2 + sin(t0) * 4.5); var p1 := Vector2(210 - cos(t1) * 9.8, BASE + FH - .2 + sin(t1) * 4.5)
		b.shell.quadn("metalroof", Vector3(p0.x, p0.y, -57.5), Vector3(p0.x, p0.y, -94.5), Vector3(p1.x, p1.y, -94.5), Vector3(p1.x, p1.y, -57.5), Vector3.UP); for z in [-57.6, -94.4]: b.shell.quadn("trim", Vector3(p0.x, BASE + FH - .3, z), Vector3(p1.x, BASE + FH - .3, z), Vector3(p1.x, p1.y, z), Vector3(p0.x, p0.y, z), Vector3(0, 0, 1 if z > -70 else -1))
	save_bld(b)
	# ป้อมยาม
	for e in [[-1, "GuardWest", "ป้อม รปภ. 1", 12], [1, "GuardEast", "ป้อม รปภ. 2", 13]]:
		b = Bld.new(e[1], "ประตูโรงเรียน", e[3], 1); row(b, 0, Vector2(13.0 * e[0] - (4 if e[0] < 0 else 0), 106), X, Z, 4, [{"w": 4.0, "k": "guard", "n": e[2]}], {"ends": en, "ext": "stone", "corr": "stone"}); hip(b.shell, Vector2(13.0 * e[0] + (2 if e[0] > 0 else -2), 108), X, 5.4, 5.2, BASE + FH, 1.4, "rooforange"); save_bld(b)

# ================= ภายนอก =================
var G := MB_.new(); var GC := Col_.new(); var S := {}
func sput(k: String, x: float, z: float, yaw := 0.0, sc := 1.0, y := 0.0, solid := true) -> void:
	S.get_or_add("%s|%d|%d" % [k, int(floor(x / 130)), int(floor(z / 130))], []).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(x, y, z)))
	var c: Vector3 = props[k].col; if solid and c != Vector3.ZERO: GC.box(Vector3(x, y + c.y * sc / 2, z), c * sc, yaw)
func ring(m: String, c: Vector2, sl: float, r0: float, r1: float, y: float, n := 24) -> void: # วงแหวนทรงลู่วิ่ง (sl = ครึ่งทางตรง)
	var P := func(r: float, i: int) -> Vector2: return c + (Vector2(cos(PI * i / n), sin(PI * i / n)) * r + Vector2(0, sl) if i <= n else Vector2(cos(PI * (i - 1) / n), sin(PI * (i - 1) / n)) * r - Vector2(0, sl))
	var tot := 2 * n + 2
	for i in tot:
		var j := (i + 1) % tot; var a: Vector2 = P.call(r0, i); var b: Vector2 = P.call(r1, i); var e: Vector2 = P.call(r1, j); var d: Vector2 = P.call(r0, j); if b.distance_to(e) < .001: continue
		G.poly(m, PackedVector2Array([a, b, e, d]) if r0 > .01 else PackedVector2Array([a, b, e]), y)
func arcl(m: String, c: Vector2, r: float, a0: float, a1: float, w: float, y: float, n := 20) -> void:
	for k in n: var s := lerpf(a0, a1, float(k) / n); var e := lerpf(a0, a1, float(k + 1) / n); G.poly(m, PackedVector2Array([c + Vector2.from_angle(s) * r, c + Vector2.from_angle(e) * r, c + Vector2.from_angle(e) * (r - w), c + Vector2.from_angle(s) * (r - w)]), y)
func frame(m: String, x0: float, z0: float, x1: float, z1: float, w: float, y: float) -> void: G.rect(m, x0, z0, x1, z0 + w, y); G.rect(m, x0, z1 - w, x1, z1, y); G.rect(m, x0, z0 + w, x0 + w, z1 - w, y); G.rect(m, x1 - w, z0 + w, x1, z1 - w, y)
func lawn(pts: PackedVector2Array, hedge := false) -> void:
	G.poly("grass", pts, .1)
	for i in pts.size(): var a := pts[i]; var b := pts[(i + 1) % pts.size()]; G.box("trim", v3((a + b) / 2, .06), Vector3(a.distance_to(b) + .14, .13, .14), yaw_x((b - a).normalized()))
func lawnr(x0: float, z0: float, x1: float, z1: float) -> void: lawn(PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]))
func hedge(a: Vector2, b: Vector2, h := .8, w := .8) -> void: G.box("hedge", v3((a + b) / 2, h / 2 + .05), Vector3(a.distance_to(b), h, w), yaw_x((b - a).normalized())); GC.box(v3((a + b) / 2, h / 2), Vector3(a.distance_to(b), h, w), yaw_x((b - a).normalized()))

const FX0 := -113.0; const FX1 := 294.0; const FZ0 := -110.0; const FZ1 := 113.0   # รั้วโรงเรียน
func _site() -> void:
	var g := RandomNumberGenerator.new(); g.seed = 5
	var X := Vector2(1, 0); var px0 := 212.0; var px1 := 237.0; var pz0 := -37.0; var pz1 := 13.0 # สระ 25x50
	var M := Lib.MAPR; Lib.LM.add(Vector3(M.position.x, .13, M.position.y), Vector3(M.size.x, 0, 0), Vector3(0, 0, M.size.y), Vector3.UP, Lib.LM.gm, Lib.LM.GW, Lib.LM.GH)
	G.flat = []; Lib.LM.res = .6; G.rect("pavers", FX0, FZ0, px0, FZ1, -.06); G.rect("pavers", px1, FZ0, FX1, FZ1, -.06)   # แผ่นรองกันรอยแยก
	# พื้นรวม (เว้นช่องสระ)
	for r in [[FX0, FZ0, FX1, pz0], [FX0, pz1, FX1, FZ1], [FX0, pz0, px0, pz1], [px1, pz0, FX1, pz1]]: G.rect("pavers", r[0], r[1], r[2], r[3], 0); GC.poly(PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]), 0)
	for r in [[-1600, -1600, 1800, FZ0], [-1600, FZ1, 1800, 1600], [-1600, FZ0, FX0, FZ1], [FX1, FZ0, 1800, FZ1]]: G.rect("farground", r[0], r[1], r[2], r[3], -.03); GC.poly(PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]), 0)
	# ----- ถนนรอบโรงเรียน -----
	for r in [[-900, 118, 1100, 130], [-900, -128, 1100, -117], [300, -900, 311, 900], [-148, -900, -119, 900]]: G.rect("asphalt", r[0], r[1], r[2], r[3], .02 if r[0] < -800 else .01)
	for z in [[FZ1, 118], [-117, FZ0]]: G.rect("redpave", FX0, z[0], FX1, z[1], .03)
	for x in [[FX1, 300], [-119, FX0]]: G.rect("redpave", x[0], FZ0, x[1], FZ1, .03)
	for i in 90: var x := -890 + i * 22.0; G.rect("lineyellow", x, 123.9, x + 6, 124.1, .05); G.rect("line", x, -122.6, x + 6, -122.4, .05)
	for i in 80: var z := -890 + i * 22.0; G.rect("line", 305.4, z, 305.6, z + 6, .05); if absf(z - 124) > 10 and absf(z + 122) > 10: G.rect("line", -126.6, z, -126.4, z + 6, .05); G.rect("line", -140.6, z, -140.4, z + 6, .05)
	for r in [[-136, -110], [-890, -130], [136, 890]]:
		if r[0] == -136: lawnr(-135.5, -112, -131.5, 112)
		else: lawnr(-135.5, r[0], -131.5, r[1])
	for s in 14: G.rect("line", -148 + s * 2.1 + .3, 112, -147 + s * 2.1 + .2, 116, .05); G.rect("line", -148 + s * 2.1 + .3, -115, -147 + s * 2.1 + .2, -111, .05)
	# ----- วงเวียนหน้า ทางเข้า ลานจอด -----
	G.rect("asphalt", -108, 92, 98, 104, .02); G.rect("asphalt", -9, 86, 9, 118, .025); arcl("asphalt", Vector2(0, 76), 17, 0, TAU, 11.5, .03, 48); G.rect("asphalt", -17, 60, 17, 68, .022); G.rect("asphalt", -12, 84, 12, 94, .028)
	G.rect("asphalt", -3.2, 104, -3.1, 104.1, .03)
	G.cyl("redpave", Vector3(0, 0, 76), 5.6, .12, 40); G.cyl("grass", Vector3(0, .01, 76), 5.2, .14, 40); G.cyl("granito", Vector3(0, .05, 76), 3.3, .5, 36); G.cyl("pooltile", Vector3(0, .5, 76), 2.9, .06, 36); G.cyl("granito", Vector3(0, .5, 76), .8, .7, 20, .4); G.cyl("granito", Vector3(0, 1.2, 76), .3, .12, 24, 1.5); G.cyl("water", Vector3(0, 1.3, 76), 1.35, .03, 24); G.cyl("granito", Vector3(0, 1.3, 76), .2, .7, 14, .12); GC.box(Vector3(0, .5, 76), Vector3(6, 1, 6), .785); GC.box(Vector3(0, .5, 76), Vector3(6, 1, 6))
	for k in 12: var a := TAU * k / 12; sput("topiary", cos(a) * 4.4, 76 + sin(a) * 4.4, 0, .55, .1)
	lawnr(-1.4, 95, 1.4, 117); hedge(Vector2(0, 96), Vector2(0, 103), .6, 1.4); hedge(Vector2(0, 110), Vector2(0, 116.4), .6, 1.4)
	for e in [-1, 1]: # สวนปาล์มหน้าโรงเรียน
		lawn(PackedVector2Array([Vector2(12 * e, 91.4), Vector2(18 * e, 84), Vector2(38 * e, 84), Vector2(44 * e, 91.4)])); hedge(Vector2(13.5 * e, 90.6), Vector2(18.6 * e, 84.8), .7); hedge(Vector2(20 * e, 84.8), Vector2(37 * e, 84.8), .5)
		for p in [[18, 88], [23, 87], [28, 89], [33, 87], [38, 89]]: sput("palm_fat", p[0] * e, p[1], g.randf() * 6, g.randf_range(.9, 1.15))
		lawnr(minf(19 * e, 52 * e), 104.5, maxf(19 * e, 52 * e), 112); for p in [24, 33, 42]: sput("tree_big", p * e, 108, g.randf() * 6, g.randf_range(.85, 1.05))
		lawnr(minf(54 * e, 97 * e), 107, maxf(54 * e, 97 * e), 112)
		for k in 11: var x: float = e * (52 + k * 4.2); sput("tree_b", x, 110, g.randf() * 6, g.randf_range(.9, 1.2))
		for k in 15: var x: float = e * (20 + k * 2.6); G.rect("line", x - .06, 99, x + .06, 104, .045)
		for k in [1, 2, 4, 5, 8, 11, 12]: sput(["car_white", "car_dark", "car_silver", "car_red"][(k + (e + 1)) % 4], e * (21.3 + k * 2.6), 101.4, PI if k % 3 else 0.0)
		sput("palm_fat", 30 * e, 66, 0, .9); sput("palm_fat", 34 * e, 70, 2, 1); sput("palm_fat", 40 * e, 66, 3, .95); lawnr(minf(29 * e, 46 * e), 60, maxf(29 * e, 46 * e), 80); hedge(Vector2(29.6 * e, 61), Vector2(29.6 * e, 79), .6); sput("tree_a", 36 * e, 76, 1, .9); sput("shrub", 32 * e, 74); sput("shrub", 43 * e, 63)
	_fence()
	# ----- ลานวงกลมกลาง -----
	for k in 9: arcl("stonedark" if k % 2 else "pavers", Vector2.ZERO, 37.0 - k * 3.6, 0, TAU, 3.6 if k < 8 else 8.2, .02, 72)
	for k in 9: arcl("trim", Vector2.ZERO, 37.0 - k * 3.6, 0, TAU, .14, .045, 72)
	for k in 24: var a := TAU * k / 24; var d := Vector2.from_angle(a); var n := d.orthogonal() * .11; G.poly("trim", PackedVector2Array([d * 9 + n, d * 37 + n, d * 37 - n, d * 9 - n]), .04)
	G.cyl("granito", Vector3.ZERO, 8.2, .05, 56); G.cyl("gold", Vector3(0, .01, 0), 6.1, .05, 56); G.cyl("granito", Vector3(0, .02, 0), 5.9, .05, 56); G.cyl("stonedark", Vector3(0, .03, 0), 4.0, .05, 48); var em: Array = atlas.emblem; G.image("atlas", Vector3(-2.6, .1, 2.6), Vector3(2.6, .1, 2.6), Vector3(2.6, .1, -2.6), Vector3(-2.6, .1, -2.6), Rect2(em[0] / 2048.0, em[1] / 2048.0, em[2] / 2048.0, em[3] / 2048.0))
	for q in 4: # แปลงสวนโค้งสี่ทิศ
		var a0 := PI / 4 + q * PI / 2 - .42; var P := PackedVector2Array(); for k in 11: P.append(Vector2.from_angle(a0 + .84 * k / 10) * 26)
		for k in 11: P.append(Vector2.from_angle(a0 + .84 * (10 - k) / 10) * 17.5)
		lawn(P); var m := a0 + .42
		for k in 10: hedge(Vector2.from_angle(a0 + .05 + .74 * k / 10) * 25.2, Vector2.from_angle(a0 + .05 + .74 * (k + 1) / 10) * 25.2, .55, .6); hedge(Vector2.from_angle(a0 + .05 + .74 * k / 10) * 18.3, Vector2.from_angle(a0 + .05 + .74 * (k + 1) / 10) * 18.3, .45, .5)
		var c := Vector2.from_angle(m) * 21.7; G.cyl("gold", v3(c, .1), 1.6, .25, 24); G.cyl("hedge", v3(c, .2), 1.45, .3, 24); sput("topiary", c.x, c.y, 0, 1.2, .3)
		for e in [-.3, .3]: var z := Vector2.from_angle(m + e) * 21.7; sput("topiary", z.x, z.y, 0, .8, .1); sput("shrub", z.x + .8, z.y + .8, 0, .7, .1)
		for e in [-.52, .52]: var z := Vector2.from_angle(m + e) * 31; sput("bench", z.x, z.y, yaw_of(-z)); var z2 := Vector2.from_angle(m + e * .8) * 34; sput("lamppost", z2.x, z2.y, yaw_of(-z2))
	# ----- ทางเดินหลังคากระจก -----
	var by := BASE + LINK * FH
	for e in [-1, 1]:
		bridge([Vector2(25.4 * e, -42), Vector2(25.4 * e, -39), Vector2(43 * e, -20.4), Vector2(46 * e, -20.4)], by) # หอประชุม - วิทยาศาสตร์ / หอสมุด
		bridge([Vector2(46 * e, 20.4), Vector2(43 * e, 20.4), Vector2(29.3 * e, 44.6), Vector2(29.3 * e, 47.7)], by) # วิทยาศาสตร์ / หอสมุด - อำนวยการ
		bridge_hub(e, by); bridge([Vector2(29.3 * e, 52.3), Vector2(29.3 * e, 55), Vector2(44.8 * e, 75.4), Vector2(48 * e, 75.4)], by, 2.6) # อำนวยการ - อาคาร 3 / 4
	# ----- สวนในอาคาร 4 แปลง -----
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var c := Vector2(54 * sx, -52 * sz if sz > 0 else 47); var hz := 24.0 if sz > 0 else 20.0; if sz < 0: c.y = 47
			for q in 4: # สี่เหลี่ยมคางหมูสี่ด้าน เหลือทางเดินรูปกากบาท
				var d := Vector2.from_angle(q * PI / 2); var t := d.orthogonal(); var L := 21.0 if q % 2 == 0 else hz; var w := 20.0 if q % 2 == 1 else hz - 1; var k := minf(L, w); var P := PackedVector2Array([c + d * 6.5 + t * 3.0, c + d * 6.5 - t * 3.0, c + d * (k - 1) - t * (k - 4.5), c + d * (k - 1) + t * (k - 4.5)])
				var ok := true; for p in P: if absf(p.x) > 78 or (sz > 0 and p.y < -78): ok = false
				if not ok: continue
				lawn(P); hedge(P[0], P[1], .5, .5); sput("tree_a", (c + d * (k * .62)).x, (c + d * (k * .62)).y, g.randf() * 6, g.randf_range(.75, .95), .1)
				for e in [-.45, .45]: var p: Vector2 = c + d * (k * .78) + t * (k * e); sput("palm", p.x, p.y, g.randf() * 6, g.randf_range(.9, 1.15), .1); var p2: Vector2 = c + d * (k * .5) + t * (k * e * .55); sput("shrub", p2.x, p2.y, g.randf() * 6, 1, .1)
			G.cyl("stonedark", v3(c, 0), 5.6, .04, 32); G.cyl("granito", v3(c, 0), 2.2, .55, 8); G.cyl("pooltile", v3(c, .5), 1.9, .07, 8); G.cyl("granito", v3(c, .5), .3, .7, 12); G.cyl("granito", v3(c, 1.15), .2, .12, 16, .9); GC.box(v3(c, .5), Vector3(3.8, 1.2, 3.8)); for k in 4: var a := PI / 4 + k * PI / 2; sput("bench", c.x + cos(a) * 4.4, c.y + sin(a) * 4.4, -a - PI / 2)
			for k in 2: sput("umbrella", c.x + (14 if k else -14) * .9, c.y + (11 if k else -11) * .9, 0, 1)
	# ----- เสาธง -----
	var fp := Vector2(97.5, 1); G.cyl("stonedark", v3(fp, 0), 3.2, .15, 8); G.cyl("granito", v3(fp, .15), 2.3, .2, 8); G.cyl("granito", v3(fp, .35), 1.3, .3, 8); G.cyl("steel", v3(fp, .6), .13, 21, 12, .06); G.ball("gold", v3(fp, 21.7), .22, 12); GC.box(v3(fp, .3), Vector3(2.4, .7, 2.4))
	_field(); _courts(Vector4(px0, pz0, px1, pz1)); _trees(g); _city(g)
	for r in [[103, 91, 196, 107]]: # ลานจอดรถใต้สนาม
		G.rect("asphalt", r[0], r[1], r[2], r[3], .02); for k in 34: var x := 105 + k * 2.7; G.rect("line", x - .06, 91, x + .06, 96, .045); G.rect("line", x - .06, 102, x + .06, 107, .045)
		for k in [0, 1, 2, 5, 6, 8, 9, 11, 13, 14, 17, 19, 20, 22, 25, 26, 29, 31]: sput(["car_white", "car_dark", "car_silver", "car_red"][(k * 7) % 4], 106.35 + k * 2.7, 93.6, PI if k % 2 else 0.0)
		for k in 3: sput("bus", 112 + k * 4.6, 102.6, .0)
	G.rect("asphalt", 198, 100, 290, 108, .02); G.rect("asphalt", 283, -106, 291, 108, .024)
	var n := Node3D.new(); n.name = "Site"; G.cut_flat(); mi(n, "Ground", G.mesh(mats)); var i := 0
	for key in S:
		var k: String = key.split("|")[0]; mm(n, k, S[key], 160.0 if k in ["bench", "shrub", "umbrella", "lamppost"] else 0.0, true); n.get_child(-1).name = "%s_%d" % [k, i]; i += 1
	var body := StaticBody3D.new(); body.name = "Collision"; n.add_child(body); var cs := CollisionShape3D.new(); cs.name = "Shape"; cs.shape = GC.shape(); body.add_child(cs)
	# ธงโบก
	var fm := PlaneMesh.new(); fm.size = Vector2(5.4, 3.6); fm.subdivide_width = 24; fm.subdivide_depth = 4; fm.orientation = PlaneMesh.FACE_Z; var fl := mi(n, "Flag", fm); fl.position = v3(fp, 19.3) + Vector3(2.8, 0, 0); var sm := ShaderMaterial.new(); sm.shader = load("res://scripts/flag.gdshader"); fl.material_override = sm
	own(n, n); var ps := PackedScene.new(); ps.pack(n); ResourceSaver.save(ps, "res://map/Site.scn", ResourceSaver.FLAG_COMPRESS); var inst: Node = load("res://map/Site.scn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE); school.add_child(inst); inst.owner = school

func _fence() -> void: # รั้ว + ประตู
	var gates := {"S": [[-9.5, 9.5], [99, 105]], "N": [[92, 102]]}
	var seg := func(a: Vector2, b: Vector2) -> void:
		var d := (b - a).normalized(); var l := a.distance_to(b); G.box("stone", v3((a + b) / 2, .35), Vector3(l, .7, .3), yaw_x(d)); G.box("trim", v3((a + b) / 2, .73), Vector3(l, .08, .4), yaw_x(d)); G.box("dark", v3((a + b) / 2, 1.95), Vector3(l, .05, .05), yaw_x(d)); GC.box(v3((a + b) / 2, 1.2), Vector3(l, 2.4, .3), yaw_x(d)); var k := int(l / 4)
		for i in k + 1: var p := a + d * l * i / maxi(k, 1); G.box("trim", v3(p, 1.1), Vector3(.45, 2.2, .45), yaw_x(d)); G.box("trim", v3(p, 2.25), Vector3(.6, .12, .6), yaw_x(d))
		for i in int(l / .4): G.box("wiredark", v3(a + d * (i + .5) * .4, 1.35), Vector3(.025, 1.25, .025), yaw_x(d))
	var run := func(x0: float, x1: float, z: float, gs: Array) -> void:
		var x := x0
		for q in gs: seg.call(Vector2(x, z), Vector2(q[0], z)); x = q[1]
		seg.call(Vector2(x, z), Vector2(x1, z))
	run.call(FX0, FX1, FZ1, gates.S); run.call(FX0, FX1, FZ0, gates.N); seg.call(Vector2(FX0, FZ0), Vector2(FX0, FZ1)); seg.call(Vector2(FX1, FZ0), Vector2(FX1, FZ1))
	# ซุ้มประตูหน้า
	for e in [-1, 1]: G.box("stone", Vector3(10.6 * e, 3.0, FZ1), Vector3(2.2, 6, 1.6)); G.box("trim", Vector3(10.6 * e, 6.1, FZ1), Vector3(2.6, .3, 2.0)); GC.box(Vector3(10.6 * e, 3, FZ1), Vector3(2.2, 6, 1.6)); G.box("dark", Vector3(8.2 * e, 1.0, FZ1 - .9), Vector3(2.4, 1.7, .06))
	G.box("trim", Vector3(0, 7.0, FZ1), Vector3(23.6, 1.9, 1.3)); hip(G, Vector2(0, FZ1), Vector2(1, 0), 24.6, 2.8, 8.15, 1.1, "rooforange"); img(G, "sign", Vector3(0, 7.0, FZ1 + .66), Vector2(0, 1), 13.6, 1.7); img(G, "sign_en", Vector3(0, 7.0, FZ1 - .66), Vector2(0, -1), 13.6, 1.7)
	# ป้ายโรงเรียนริมถนน
	G.box("granito", Vector3(-62, 1.3, FZ1 + .6), Vector3(17, 2.6, .9)); GC.box(Vector3(-62, 1.3, FZ1 + .6), Vector3(17, 2.6, .9)); img(G, "sign", Vector3(-61, 1.75, FZ1 + 1.06), Vector2(0, 1), 12, 1.5); img(G, "sign_en", Vector3(-61, .7, FZ1 + 1.06), Vector2(0, 1), 6, .75); img(G, "emblem", Vector3(-68.4, 1.35, FZ1 + 1.06), Vector2(0, 1), 1.9, 1.9)

func _field() -> void: # ลู่ 400 ม. 8 ลู่ + สนามฟุตบอล 105x68
	var c := Vector2(150, -2); var sl := 42.195; G.rect("grass", 102, -95, 198, 90, .03); ring("rubber", c, sl, 36.5, 46.3, .06); ring("grass", c, sl, 0.001, 36.5, .05) ; G.rect("rubber", 103.7, -66, 108, 40, .055)
	for e in [-1, 1]: # ครึ่งวงกลมหัวสนาม
		var P := PackedVector2Array(); for k in 25: P.append(c + Vector2(cos(PI * k / 24) * 36.3, e * (sl + sin(PI * k / 24) * 36.3)))
		P.append(c + Vector2(-36.3, e * sl)) if false else null; G.poly("rubber", P, .065)
		G.rect("rubber", c.x - 36.3, minf(c.y + e * sl, c.y + e * 20), c.x + 36.3, maxf(c.y + e * sl, c.y + e * 20), .064)
		G.rect("pavers", c.x + 14, c.y + e * 58 - 1.4, c.x + 23, c.y + e * 58 + 1.4, .075); for k in 2: G.rect("line", c.x - 6 + k * 12, c.y + e * 54, c.x - 5.9 + k * 12, c.y + e * 72, .075)
	for k in 9: ring("linethin", c, sl, 36.5 + k * 1.22, 36.55 + k * 1.22, .09, 32)
	G.rect("line", c.x - 46.3, c.y - .05, c.x - 36.5, c.y + .05, .1); G.rect("line", c.x + 36.5, c.y + 38, c.x + 46.3, c.y + 38.1, .1)
	var x0 := c.x - 34; var x1 := c.x + 34; var z0 := c.y - 52.5; var z1 := c.y + 52.5; var y := .115
	G.rect("turf_b", x0 - 1.6, z0 - 1.6, x1 + 1.6, z1 + 1.6, .085)
	for k in 14: G.rect("turf_a" if k % 2 else "turf_b", x0, z0 + k * 7.5, x1, z0 + k * 7.5 + 7.5, .092)
	frame("line", x0, z0, x1, z1, .12, y); G.rect("line", x0, c.y - .06, x1, c.y + .06, y); arcl("line", c, 9.15, 0, TAU, .12, y, 48); arcl("line", c, .25, 0, TAU, .25, y, 12)
	for e in [-1, 1]:
		var z: float = c.y + e * 52.5; for w in [[20.16, 16.5], [9.16, 5.5]]: frame("line", c.x - w[0], minf(z, z - e * w[1]), c.x + w[0], maxf(z, z - e * w[1]), .12, y)
		var pc := Vector2(c.x, z - e * 11); arcl("line", pc, .2, 0, TAU, .2, y, 12); var h := .926; arcl("line", pc, 9.15, (-PI / 2 if e > 0 else PI / 2) - h, (-PI / 2 if e > 0 else PI / 2) + h, .12, y); sput("goal", c.x, z, PI if e < 0 else 0.0, 1, .1); 
		for q in [-3.66, 3.66]: GC.box(Vector3(c.x + q, 1.2, z), Vector3(.14, 2.4, .14)); arcl("line", Vector2(c.x + signf(q) * 34, z), 1, 0, TAU, .0, y, 4)
		for q in [-1, 1]: sput("floodlight", c.x + q * 50, c.y + e * 46, -q * PI / 2); G.box("white", Vector3(c.x + q * 30, .4, z + e * 9), Vector3(1.2, .8, .5)) if q > 0 else null
	# อัฒจันทร์ริมลู่ + ศาลาน้ำเงิน
	for k in 5: G.box("concrete", Vector3(101.4 - k * .8, .22 * (k + 1), 32), Vector3(.8, .44 * (k + 1), 26)); GC.box(Vector3(101.4 - k * .8, .22 * (k + 1), 32), Vector3(.8, .44 * (k + 1), 26)); G.box(["blue", "white"][k % 2], Vector3(101.4 - k * .8, .44 * (k + 1) + .03, 32), Vector3(.5, .06, 25.6))
	for z in [20, 28.5, 36, 44]: G.cyl("steel", Vector3(97.6, 0, z), .09, 5.2, 8); G.bar("steel", Vector3(97.6, 5.2, z), Vector3(102.6, 5.6, z), .12)
	G.quadn("canopy", Vector3(97, 5.2, 19), Vector3(97, 5.2, 45), Vector3(103, 5.7, 45), Vector3(103, 5.7, 19), Vector3.UP)
	for p in [[107, -88], [113, -88], [107, -83], [113, -83]]: G.cyl("trim", Vector3(p[0], 0, p[1]), .16, 3.1, 10)
	G.rect("granito", 106, -89, 114, -82, .08); hip(G, Vector2(110, -85.5), Vector2(1, 0), 9.6, 8, 3.2, 2, "roofnavy"); sput("bench", 110, -87, 0, 1, .08); sput("bench", 110, -84, PI, 1, .08)

func _courts(p: Vector4) -> void:
	# สระว่ายน้ำ 50 ม. 10 ลู่
	var d := -1.5; var y := .0
	G.poly("pooltile", PackedVector2Array([Vector2(p.x, p.y), Vector2(p.z, p.y), Vector2(p.z, p.w), Vector2(p.x, p.w)]), d); GC.poly(PackedVector2Array([Vector2(p.x, p.y), Vector2(p.z, p.y), Vector2(p.z, p.w), Vector2(p.x, p.w)]), d); G.rect("water", p.x, p.y, p.z, p.w, -.14)
	for w in [[Vector2(p.x, p.y), Vector2(p.z, p.y), Vector3(0, 0, 1)], [Vector2(p.x, p.w), Vector2(p.z, p.w), Vector3(0, 0, -1)], [Vector2(p.x, p.y), Vector2(p.x, p.w), Vector3(1, 0, 0)], [Vector2(p.z, p.y), Vector2(p.z, p.w), Vector3(-1, 0, 0)]]: G.quadn("pooltile", v3(w[0], d), v3(w[1], d), v3(w[1], 0), v3(w[0], 0), w[2]); GC.quad(v3(w[0], d), v3(w[1], d), v3(w[1], 0), v3(w[0], 0))
	frame("walltile", p.x - 1.2, p.y - 1.2, p.z + 1.2, p.w + 1.2, 1.2, .03); frame("court_blue", p.x - .3, p.y - .3, p.z + .3, p.w + .3, .3, .04); G.rect("wcfloor", 204, -41, 245, p.y - 1.2, .02); G.rect("wcfloor", 204, p.w + 1.2, 245, 20, .02); G.rect("wcfloor", 204, p.y - 1.2, p.x - 1.2, p.w + 1.2, .02); G.rect("wcfloor", p.z + 1.2, p.y - 1.2, 245, p.w + 1.2, .02)
	for k in 10: var x := p.x + 1.25 + k * 2.5; G.rect("fab_navy", x - .13, p.y + 1, x + .13, p.w - 1, d + .01); sput("startblock", x, p.y - .6, 0, 1, .03); if k > 0: G.box("red" if k in [1, 9] else "yellow", Vector3(x - 1.25, -.12, (p.y + p.w) / 2), Vector3(.1, .1, 50))
	for k in 6: G.box("walltile", Vector3(p.x + 1.2, d + .125 + k * .25 - .0, p.w - 2.2 + k * .36), Vector3(2.4, .25, .36 + (5 - k) * 0.0)) ; 
	GC.quad(Vector3(p.x, d, p.w - 2.6), Vector3(p.x + 2.4, d, p.w - 2.6), Vector3(p.x + 2.4, 0, p.w), Vector3(p.x, 0, p.w)); G.quadn("walltile", Vector3(p.x + 2.4, d, p.w - 2.4), Vector3(p.x + 2.4, d, p.w), Vector3(p.x + 2.4, 0, p.w), Vector3(p.x + 2.4, d, p.w - 2.4), Vector3(1, 0, 0))
	sput("lifeguard", p.z + 3, -12, -PI / 2)
	for k in 5: G.box("concrete", Vector3(207.6 - k * .8, .2 * (k + 1), -12), Vector3(.8, .4 * (k + 1), 46)); GC.box(Vector3(207.6 - k * .8, .2 * (k + 1), -12), Vector3(.8, .4 * (k + 1), 46)); G.box("blue", Vector3(207.6 - k * .8, .4 * (k + 1) + .03, -12), Vector3(.5, .06, 45))
	for k in 7: # หลังคาผ้าใบ 7 ช่วง
		var z0 := -36.0 + k * 7; var n := 8; G.cyl("steel", Vector3(203, 0, z0 + 3.5), .14, 7.4, 10)
		for i in n:
			for j in 4:
				var P := func(u: float, v: float) -> Vector3: return Vector3(202.4 + u * 8.6, 5.0 + 1.9 * sin(PI * v) * (1 - u * .45) + .5 * (1 - u), z0 + v * 7)
				G.quadn("canopy", P.call(j / 4.0, i / float(n)), P.call((j + 1) / 4.0, i / float(n)), P.call((j + 1) / 4.0, (i + 1) / float(n)), P.call(j / 4.0, (i + 1) / float(n)), Vector3.UP)
		G.bar("steel", Vector3(203, 6.6, z0 + 3.5), Vector3(211, 5.9, z0 + 3.5), .1); G.bar("steel", Vector3(203, 3.5, z0 + 3.5), Vector3(207.5, 6.0, z0 + 3.5), .08)
	# เทนนิส / บาส
	var tennis := func(cx: float, cz: float) -> void:
		G.rect("court_blue", cx - 5.5, cz - 11.9, cx + 5.5, cz + 11.9, .05); frame("linethin", cx - 5.485, cz - 11.885, cx + 5.485, cz + 11.885, .07, .06)
		for e in [-1, 1]: G.rect("linethin", cx + e * 4.115 - .03, cz - 11.88, cx + e * 4.115 + .03, cz + 11.88, .06); G.rect("linethin", cx - 4.1, cz + e * 6.4 - .03, cx + 4.1, cz + e * 6.4 + .03, .06)
		G.rect("linethin", cx - .03, cz - 6.4, cx + .03, cz + 6.4, .06); sput("tnet", cx, cz)
	G.rect("court_green", 226, -95, 281, -56, .03); for k in 3: tennis.call(236.0 + k * 17.5, -75.5)
	G.rect("court_green", 251, -51, 276, 26, .03); tennis.call(263.5, 9)
	var bx := 263.5; var bz := -29.0; G.rect("court_blue", bx - 9, bz - 16, bx + 9, bz + 16, .045); frame("linethin", bx - 7.5, bz - 14, bx + 7.5, bz + 14, .06, .055); G.rect("linethin", bx - 7.5, bz - .03, bx + 7.5, bz + .03, .055); arcl("linethin", Vector2(bx, bz), 1.8, 0, TAU, .06, .055, 32)
	for e in [-1, 1]: G.rect("court_green", bx - 2.45, minf(bz + e * 14, bz + e * 8.2), bx + 2.45, maxf(bz + e * 14, bz + e * 8.2), .05); frame("linethin", bx - 2.45, minf(bz + e * 14, bz + e * 8.2), bx + 2.45, maxf(bz + e * 14, bz + e * 8.2), .06, .057); arcl("linethin", Vector2(bx, bz + e * 8.2), 1.8, 0, TAU, .06, .057, 32); arcl("linethin", Vector2(bx, bz + e * 12.4), 6.75, PI if e > 0 else 0.0, TAU if e > 0 else PI, .06, .057, 32); sput("hoop", bx, bz + e * 15.0, PI if e > 0 else 0.0)
	# รั้วตาข่าย
	for r in [[226, -95, 281, -56], [251, -51, 276, 26]]:
		for s in [[r[0], r[1], r[2], r[1]], [r[0], r[3], r[2], r[3]], [r[2], r[1], r[2], r[3]], [r[0], r[1], r[0], r[3]]]:
			var a := Vector2(s[0], s[1]); var b := Vector2(s[2], s[3]); var t := (b - a).normalized(); var l := a.distance_to(b); var k := int(l / 3)
			for i in k + 1: G.box("green", v3(a + t * l * i / k, 1.75), Vector3(.07, 3.5, .07))
			var gap := 3.2 if s[1] == r[3] and s[3] == r[3] else 0.0 # ช่องทางเข้า
			for h in [.1, 1.2, 2.4, 3.5]: G.box("green", v3(a + t * (l - gap) / 2, h), Vector3(l - gap, .05, .05), yaw_x(t))
			for i in int((l - gap) / .6): G.box("wiregreen", v3(a + t * (i + .5) * .6, 1.8), Vector3(.014, 3.4, .014))
			GC.box(v3(a + t * (l - gap) / 2, 1.75), Vector3(l - gap, 3.5, .1), yaw_x(t))
			if gap > 0: G.box("green", v3(b - t * gap, 1.75), Vector3(.1, 3.5, .1))

func _trees(g: RandomNumberGenerator) -> void:
	var line := func(a: Vector2, b: Vector2, step: float, k: String, s0: float, s1: float, skip := []) -> void:
		var l := a.distance_to(b); var n := int(l / step)
		for i in n + 1:
			var p := a + (b - a) * (float(i) / n); var ok := true
			for q in skip: if p.x > q[0] and p.x < q[1]: ok = false
			if ok: sput(k, p.x + g.randf_range(-.4, .4), p.y + g.randf_range(-.3, .3), g.randf() * 6.28, g.randf_range(s0, s1))
	lawnr(-111, -108, -97, 104); line.call(Vector2(-108, -104), Vector2(-108, 100), 6, "palm_fat", .9, 1.15); line.call(Vector2(-101, -100), Vector2(-101, 100), 9, "tree_a", .7, .95); hedge(Vector2(-111.5, -105), Vector2(-111.5, 104), 1.1, .8)
	line.call(Vector2(-133.5, -108), Vector2(-133.5, 108), 7.5, "tree_b", 1.1, 1.4); line.call(Vector2(-116, -106), Vector2(-116, 108), 8, "tree_b", 1, 1.3)
	lawnr(-94, -108, 90, -103.5); line.call(Vector2(-92, -106), Vector2(88, -106), 6, "tree_b", 1, 1.4); line.call(Vector2(105, -106), Vector2(290, -106), 6, "tree_b", 1, 1.4); lawnr(104, -108, 281, -104)
	G.rect("asphalt", -94, -102, 92, -96, .02); for k in 20: if k % 4 != 3: sput(["car_white", "car_silver", "car_dark", "car_red"][(k * 5) % 4], -84 + k * 2.8, -99, PI if k % 2 else 0.0)
	for k in 3: sput("bus", 52 + k * 12, -99, PI / 2)
	line.call(Vector2(103, 110), Vector2(290, 110), 5, "tree_b", 1, 1.35, [[97, 107]]); lawnr(106, 108.5, 197, 112); lawnr(199, 108.5, 281, 112); lawnr(291.5, -108, 293.4, 108); line.call(Vector2(292.4, -104), Vector2(292.4, 106), 5.5, "tree_a", .6, .85); line.call(Vector2(296.5, -106), Vector2(296.5, 108), 9, "palm", 1, 1.3)
	line.call(Vector2(-105, 115.6), Vector2(290, 115.6), 7, "tree_b", 1, 1.3, [[-75, -50], [-14, 14], [97, 107]]); line.call(Vector2(-108, -114), Vector2(290, -114), 8, "tree_b", 1, 1.3, [[90, 104]])
	for e in [-1, 1]: line.call(Vector2(94.2, 8 * e), Vector2(94.2, 84 * e), 7, "palm", .8, 1) if e < 0 else line.call(Vector2(94.2, 50), Vector2(94.2, 84), 7, "palm", .8, 1)
	line.call(Vector2(199.5, -50), Vector2(199.5, 30), 7, "tree_b", .9, 1.2); line.call(Vector2(247.8, -48), Vector2(247.8, 24), 8, "tree_b", .9, 1.1); line.call(Vector2(278.8, -50), Vector2(278.8, 24), 7, "tree_b", .9, 1.2)
	for k in 9: sput("lamppost", 99.5, -84 + k * 21, PI / 2 if k % 2 else -PI / 2); sput("lamppost", -95, -90 + k * 22, -PI / 2)
	for k in 5: sput("umbrella", 101.2 + (k % 2) * .5, -60 + k * 7, 0, .9)

func _city(g: RandomNumberGenerator) -> void: # ย่านรอบโรงเรียน
	var blk := func(x: float, z: float) -> void:
		if x > -155 and x < 318 and z > -134 and z < 136: return
		if absf(z - 124) < 14 or absf(z + 122) < 14 or absf(x - 305) < 14 or absf(x + 133) < 24: return
		var r := g.randf(); var far := maxf(absf(x - 90) - 210, absf(z) - 120)
		if r < .5: sput("tree_city", x, z, g.randf() * 6, g.randf_range(.9, 1.7), 0, false); sput("tree_city", x + 6, z + 5, g.randf() * 6, g.randf_range(.8, 1.5), 0, false); sput("tree_city", x - 5, z + 4, g.randf() * 6, g.randf_range(.8, 1.5), 0, false)
		elif r < .72: sput("house_a", x, z, g.randi() % 4 * PI / 2, g.randf_range(.9, 1.2)); GC.box(Vector3(x, 2, z), Vector3(9, 4, 9))
		elif r < .87: sput("house_b", x, z, g.randi() % 4 * PI / 2, g.randf_range(.9, 1.2)); GC.box(Vector3(x, 3, z), Vector3(9, 6, 9))
		else:
			var h := 12.0 if far < 90 or g.randf() < .7 else g.randf_range(24, 78); h = round(h / 3) * 3; G.box("city", Vector3(x, h / 2, z), Vector3(12, h, 12)); G.box("concrete", Vector3(x, h + .2, z), Vector3(12.4, .5, 12.4)); G.box("white", Vector3(x + 3, h + 1.2, z), Vector3(2, 2, 2)); GC.box(Vector3(x, h / 2, z), Vector3(12, h, 12))
	Lib.LM.res = 3.0
	for i in 64:
		for j in 60: var x := -540 + i * 19.5; var z := -570 + j * 19.5; if maxf(absf(x - 90) - 210, absf(z) - 120) < 400: blk.call(x + g.randf_range(-3, 3), z + g.randf_range(-3, 3))
