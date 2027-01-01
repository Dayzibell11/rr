extends RefCounted
## คลังเฟอร์นิเจอร์และของประกอบฉาก: ด้านหน้าของทุกชิ้นหันไปทาง +Z, จุดกำเนิดอยู่ที่พื้นกลางชิ้น
const L := preload("lib.gd")
var atlas := {}
var out := {}   # ชื่อ -> {mesh, col(Vector3 หรือ ZERO)}
var mats := {}

func uv(k: String) -> Rect2:
	var a: Array = atlas[k]; return Rect2(a[0] / 2048.0, a[1] / 2048.0, a[2] / 2048.0, a[3] / 2048.0)

func pic(m: L.MB, k: String, c: Vector3, w: float, h: float, mat := "atlas") -> void:
	m.image(mat, c + Vector3(-w / 2, -h / 2, 0), c + Vector3(w / 2, -h / 2, 0), c + Vector3(w / 2, h / 2, 0), c + Vector3(-w / 2, h / 2, 0), uv(k))

func blob(m: L.MB, w: float, d: float) -> void:
	m.image("blob", Vector3(-w / 2, .012, d / 2), Vector3(w / 2, .012, d / 2), Vector3(w / 2, .012, -d / 2), Vector3(-w / 2, .012, -d / 2), Rect2(0, 0, 1, 1))

func P(n: String, col: Vector3, f: Callable) -> void:
	var m := L.MB.new(); f.call(m)
	for k in ["leaves", "frond"]: # ใบด้านในและด้านล่างของพุ่มมืดกว่า ให้พุ่มดูมีมวล
		if not m.s.has(k): continue
		var q: L.Surf = m.s[k]; var a := Vector3.ONE * INF; var b := -a; q.c.clear()
		for v in q.v: a = a.min(v); b = b.max(v)
		for v in q.v: var d := (v - (a + b) / 2) / (b - a) * 2; var t := clampf(d.length() * .55 + d.y * .35 + .2, 0, 1) if k == "leaves" else clampf(Vector2(d.x, d.z).length() * .9 + .35, 0, 1); var g := lerpf(.38, .92, t); q.c.append(Color(g, g, g * .96))
	var mesh := m.mesh(mats); mesh.resource_name = n
	ResourceSaver.save(mesh, "res://props/%s.res" % n, ResourceSaver.FLAG_COMPRESS); mesh.take_over_path("res://props/%s.res" % n)
	out[n] = {"mesh": mesh, "col": col}

func V(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
func legs(m: L.MB, mat: String, x: float, z: float, h: float, t := .03) -> void:
	for a in [-x, x]:
		for b in [-z, z]: m.box(mat, V(a, h / 2, b), V(t, h, t))

func books(m: L.MB, x0: float, x1: float, y: float, z: float, h: float, u := 0.0) -> void:
	var w := x1 - x0; var s := w / (h * 4.0)
	m.image("books", V(x0, y, z), V(x1, y, z), V(x1, y + h, z), V(x0, y + h, z), Rect2(u, 0, s, 1))

func shelfbody(m: L.MB, w: float, h: float, d: float, rows: int, mat: String, both := false) -> void:
	m.box(mat, V(-w / 2 + .015, h / 2, 0), V(.03, h, d)); m.box(mat, V(w / 2 - .015, h / 2, 0), V(.03, h, d))
	m.box(mat, V(0, h / 2, 0 if both else -d / 2 + .01), V(w - .06, h, .02))
	for k in rows + 1:
		var y := .06 + k * (h - .1) / rows
		m.box(mat, V(0, y, 0), V(w - .06, .03, d))
		if k < rows:
			books(m, -w / 2 + .04, w / 2 - .04, y + .015, d / 2 - .06, (h - .1) / rows - .07, k * .23)
			if both:
				var o := m.xf; m.xf = o * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO); books(m, -w / 2 + .04, w / 2 - .04, y + .015, d / 2 - .06, (h - .1) / rows - .07, k * .31); m.xf = o

func seat(m: L.MB, fab: String, w: float, d: float) -> void: # โซฟา
	m.box(fab, V(0, .24, 0), V(w, .3, d)); m.box(fab, V(0, .6, -d / 2 + .1), V(w, .5, .2)); m.box(fab, V(-w / 2 + .08, .45, 0), V(.16, .4, d)); m.box(fab, V(w / 2 - .08, .45, 0), V(.16, .4, d)); m.box("dark", V(0, .04, 0), V(w - .1, .08, d - .1))

func car(m: L.MB, body: String) -> void:
	m.box(body, V(0, .58, 0), V(1.78, .5, 4.3)); m.box(body, V(0, .42, 0), V(1.7, .3, 4.5))
	var a := [V(-.82, .83, 1.0), V(.82, .83, 1.0), V(.82, .83, -1.75), V(-.82, .83, -1.75)]; var b := [V(-.68, 1.42, .25), V(.68, 1.42, .25), V(.68, 1.42, -1.25), V(-.68, 1.42, -1.25)]
	for k in 4: var j := (k + 1) % 4; m.quadn("glassfar", a[k], a[j], b[j], b[k], (a[k] + a[j]) / 2 * V(1, 0, 1) + V(0, 0, .35))
	m.quad(body, b[0], b[1], b[2], b[3])
	for x in [-.8, .8]:
		for z in [-1.35, 1.35]: m.xf = Transform3D(Basis(Vector3.FORWARD, PI / 2), V(x - .1, .33, z)); m.cyl("dark", Vector3.ZERO, .33, .2, 12); m.cyl("steel", V(0, -.01, 0), .18, .22, 8); m.xf = Transform3D.IDENTITY
	for x in [-.62, .62]: m.box("lamp", V(x, .66, 2.16), V(.35, .14, .04)); m.box("red", V(x, .7, -2.16), V(.35, .14, .04))
	m.box("white", V(0, .45, 2.26), V(.45, .13, .02)); m.box("white", V(0, .5, -2.26), V(.45, .13, .02)); blob(m, 2.4, 5.2)

func cards(m: L.MB, mat: String, c: Vector3, r: float, n: int, seed_: int) -> void: # พุ่มใบไม้
	var g := RandomNumberGenerator.new(); g.seed = seed_; var q := m.surf(mat)
	for k in n:
		var d := V(g.randfn(), g.randfn() * .8 + .15, g.randfn()).normalized(); var p := c + d * r * g.randf_range(.35, .78) * V(1, .78, 1)
		var s := r * g.randf_range(.62, .85); var ba := Basis(V(g.randfn(), g.randfn(), g.randfn()).normalized(), g.randf() * TAU); var b := q.v.size(); var ui := 0
		for e in [V(-1, -1, 0), V(1, -1, 0), V(1, 1, 0), V(-1, 1, 0)]:
			var v: Vector3 = p + ba * (e * s); q.v.append(v); q.n.append(((v - c) / V(1, .8, 1)).normalized() * .8 + Vector3.UP * .25); q.uv.append([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)][ui]); q.uv2.append(Vector2(.5, .5)); q.t.append_array([1, 0, 0, 1]); ui += 1
		q.i.append_array([b, b + 2, b + 1, b, b + 3, b + 2])

func palm(m: L.MB, h: float, r: float, n: int) -> void:
	m.cyl("palmbark", Vector3.ZERO, .3, .5, 9, .2, false); m.cyl("palmbark", V(0, .5, 0), .2, h - .5, 9, .15, false); var q := m.surf("frond")
	for k in n:
		var a := TAU * k * .381966; var el := lerpf(1.05, -.25, float(k) / n); var dir := V(cos(a), 0, sin(a)); var side := V(-sin(a), 0, cos(a)); var p := V(0, h, 0); var b := q.v.size(); var S := 5
		for j in S + 1:
			var t := float(j) / S; var ang := el - t * 1.35; var fw := dir * cos(ang) + Vector3.UP * sin(ang); var nn := (Vector3.UP * cos(ang) - dir * sin(ang)).normalized(); var w := r * .3
			for e in [-1, 1]: q.v.append(p + side * w * e - nn * .12 * r); q.n.append(nn * .7 + Vector3.UP * .3); q.uv.append(Vector2(t, (e + 1) * .5)); q.uv2.append(Vector2(.5, .5)); q.t.append_array([fw.x, fw.y, fw.z, 1])
			p += fw * r / S
		for j in S: var i := b + j * 2; q.i.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])

func build() -> Dictionary:
	# --- ห้องเรียน ---
	P("desk", V(.62, .75, .42), func(m): # โต๊ะนักเรียน: หน้าไม้ ขาเหล็ก มีช่องเก็บของ
		m.box("laminate", V(0, .74, 0), V(.62, .025, .42)); m.box("laminate", V(0, .6, -.02), V(.52, .015, .34)); m.box("grey", V(0, .66, .17), V(.52, .11, .012)); legs(m, "steel", .27, .17, .72); m.box("steel", V(-.27, .12, 0), V(.025, .025, .34)); m.box("steel", V(.27, .12, 0), V(.025, .025, .34)); m.box("steel", V(0, .12, .17), V(.52, .025, .025)); blob(m, .95, .75))
	P("chair", Vector3.ZERO, func(m):
		m.box("laminate", V(0, .44, .02), V(.4, .02, .38)); m.box("laminate", V(0, .74, -.19), V(.38, .2, .018)); legs(m, "steel", .17, .16, .43, .024)
		for x in [-.17, .17]: m.bar("steel", V(x, .43, -.16), V(x, .84, -.2), .024)
		blob(m, .6, .6))
	P("deskset_books", Vector3.ZERO, func(m): m.box("blue", V(-.12, .765, .02), V(.2, .025, .27), .1); m.box("white", V(.12, .757, 0), V(.19, .01, .26), -.15); m.box("yellow", V(.27, .758, .02), V(.01, .01, .15), .3))
	P("tdesk", V(1.5, .76, .7), func(m): m.box("darkwood", V(0, .75, 0), V(1.5, .035, .7)); m.box("darkwood", V(0, .42, .3), V(1.4, .6, .025)); m.box("darkwood", V(-.55, .38, -.02), V(.38, .7, .6)); m.box("darkwood", V(.72, .38, 0), V(.03, .72, .62)); m.box("dark", V(.1, .775, 0), V(.34, .015, .24)); m.bar("dark", V(.1, .78, .12), V(.1, .98, .18), .34, .012); m.box("white", V(-.45, .79, .05), V(.22, .05, .3), .1); m.box("red", V(-.45, .825, .05), V(.2, .02, .28), .2); blob(m, 1.9, 1.1))
	P("ochair", Vector3.ZERO, func(m): m.box("fab_navy", V(0, .48, 0), V(.48, .08, .46)); m.box("fab_navy", V(0, .84, -.22), V(.44, .55, .07)); m.cyl("dark", V(0, .1, 0), .03, .36, 6); m.box("dark", V(0, .09, 0), V(.56, .03, .05)); m.box("dark", V(0, .09, 0), V(.05, .03, .56)); m.box("dark", V(-.27, .66, 0), V(.04, .03, .3)); m.box("dark", V(.27, .66, 0), V(.04, .03, .3)); blob(m, .7, .7))
	P("podium", V(.6, 1.1, .45), func(m): m.box("darkwood", V(0, .55, 0), V(.6, 1.1, .42)); m.box("darkwood", V(0, 1.12, 0), V(.68, .04, .5)); pic(m, "emblem", V(0, .65, .215), .34, .34); m.bar("dark", V(0, 1.14, -.1), V(0, 1.42, .02), .015); blob(m, .9, .8))
	P("cabinet", V(.9, 1.85, .45), func(m): m.box("grey", V(0, .92, 0), V(.9, 1.85, .45)); m.box("white", V(-.225, .95, .23), V(.43, 1.7, .012)); m.box("white", V(.225, .95, .23), V(.43, 1.7, .012)); m.box("steel", V(-.04, .95, .245), V(.02, .18, .02)); m.box("steel", V(.04, .95, .245), V(.02, .18, .02)))
	P("lockers", V(1.5, 1.05, .42), func(m):
		m.box("grey", V(0, .52, 0), V(1.5, 1.05, .42)); var c := ["blue", "white", "yellow"]
		for i in 5:
			for j in 3: m.box("laminate" if (i + j) % 3 == 0 else c[(i + j) % 3], V(-.6 + i * .3, .2 + j * .33, .215), V(.27, .3, .012)); m.box("dark", V(-.51 + i * .3, .2 + j * .33, .225), V(.02, .06, .012)))
	P("locker_tall", V(1.2, 1.9, .5), func(m):
		m.box("grey", V(0, .95, 0), V(1.2, 1.9, .5))
		for i in 4:
			for j in 2: m.box("blue", V(-.45 + i * .3, .5 + j * .9, .255), V(.27, .84, .012)); m.box("steel", V(-.35 + i * .3, .5 + j * .9, .265), V(.02, .08, .012)))
	P("shelf", V(1.2, 1.9, .34), func(m): shelfbody(m, 1.2, 1.9, .34, 5, "laminate"))
	P("shelf_low", V(1.2, .95, .32), func(m): shelfbody(m, 1.2, .95, .32, 2, "laminate"))
	P("shelf_lib", V(1.8, 1.7, .6), func(m): shelfbody(m, 1.8, 1.7, .6, 4, "darkwood", true); blob(m, 2.1, 1.0))
	P("ac", Vector3.ZERO, func(m): m.box("white", V(0, 0, .12), V(1.05, .3, .22)); m.box("grey", V(0, -.13, .2), V(.92, .03, .08)); m.box("green", V(.4, .02, .232), V(.02, .02, .004)))
	P("fan", Vector3.ZERO, func(m): # พัดลมเพดาน
		m.cyl("white", V(0, -.45, 0), .012, .45, 6); m.cyl("white", V(0, -.55, 0), .13, .12, 12)
		for k in 3: m.xf = Transform3D(Basis(Vector3.UP, TAU * k / 3), V(0, -.5, 0)); m.box("white", V(.42, 0, 0), V(.6, .012, .13)); m.xf = Transform3D.IDENTITY)
	P("lamp", Vector3.ZERO, func(m): m.box("white", V(0, -.015, 0), V(1.22, .03, .32)); m.quad("lamp", V(-.58, -.032, -.13), V(.58, -.032, -.13), V(.58, -.032, .13), V(-.58, -.032, .13)))
	P("iboard", Vector3.ZERO, func(m): m.box("dark", V(0, 0, .04), V(1.96, 1.16, .08)); pass)
	P("bin", Vector3.ZERO, func(m):
		var c := ["green", "yellow", "blue"]
		for i in 3: m.cyl(c[i], V(-.34 + i * .34, 0, 0), .12, .5, 10, .15); m.cyl("dark", V(-.34 + i * .34, .5, 0), .155, .03, 10)
		blob(m, 1.2, .6))
	P("broom", Vector3.ZERO, func(m): # มุมอุปกรณ์ทำความสะอาด
		for i in 3: m.bar("laminate", V(-.2 + i * .2, .2, .05), V(-.2 + i * .2, 1.3, -.06), .022); m.box(["yellow", "red", "blue"][i], V(-.2 + i * .2, .12, .06), V(.16, .22, .05)))
	P("clock", Vector3.ZERO, func(m): m.box("dark", V(0, 0, .015), V(.36, .36, .03)); pic(m, "clock", V(0, 0, .032), .34, .34))
	P("speaker", Vector3.ZERO, func(m): m.box("dark", V(0, 0, .1), V(.2, .32, .18)))
	P("extinguisher", Vector3.ZERO, func(m): m.cyl("red", V(0, .55, .12), .075, .4, 10); m.cyl("dark", V(0, .95, .12), .03, .08, 6); m.box("white", V(0, 1.25, .01), V(.22, .22, .01)))
	P("plant", V(.4, .5, .4), func(m): m.cyl("white", Vector3.ZERO, .16, .42, 10, .21); cards(m, "leaves", V(0, .85, 0), .5, 7, 3); blob(m, .7, .7))
	P("globe", Vector3.ZERO, func(m): m.ball("blue", V(0, .26, 0), .15, 12); m.cyl("darkwood", Vector3.ZERO, .1, .03, 10); m.cyl("gold", V(0, .03, 0), .012, .1, 6))
	# --- วิทยาศาสตร์ ---
	P("labbench", V(2.4, .88, 1.2), func(m):
		m.box("white", V(0, .42, 0), V(2.2, .84, 1.0)); m.box("lineblack", V(0, .87, 0), V(2.4, .05, 1.2)); m.box("steel", V(0, .898, 0), V(.5, .008, .4)); m.box("dark", V(0, .9, 0), V(.42, .008, .32)); m.cyl("steel", V(0, .9, -.24), .018, .3, 6); m.bar("steel", V(0, 1.19, -.24), V(0, 1.15, -.06), .025)
		for x in [-1, 1]: m.cyl("glass", V(.75 * x, .9, .25), .07, .16, 10, .03); m.cyl("green", V(.75 * x, .902, .25), .064, .05, 10, .05); m.cyl("glass", V(.55 * x, .9, -.25), .045, .12, 10); m.cyl("red", V(.55 * x, .902, -.25), .04, .06, 10); m.box("laminate", V(.95 * x, .96, -.2), V(.26, .02, .07)); m.box("gold", V(.8 * x, .915, -.05), V(.05, .03, .05))
		for x in [-.8, 0, .8]: m.box("blue", V(x, .45, .505), V(.7, .7, .01)); m.box("blue", V(x, .45, -.505), V(.7, .7, .01))
		blob(m, 2.9, 1.7))
	P("stool", Vector3.ZERO, func(m): m.cyl("laminate", V(0, .6, 0), .17, .03, 12); legs(m, "steel", .11, .11, .6, .022); blob(m, .5, .5))
	P("microscope", Vector3.ZERO, func(m): m.box("dark", V(0, .02, 0), V(.16, .04, .2)); m.box("white", V(0, .17, -.07), V(.05, .3, .05)); m.box("dark", V(0, .12, .02), V(.13, .015, .13)); m.bar("dark", V(0, .2, .04), V(0, .4, -.04), .035))
	P("fumehood", V(1.5, 2.3, .8), func(m): m.box("white", V(0, .45, 0), V(1.5, .9, .8)); m.box("white", V(0, 2.0, 0), V(1.5, .6, .8)); m.box("white", V(-.72, 1.3, 0), V(.06, .8, .8)); m.box("white", V(.72, 1.3, 0), V(.06, .8, .8)); m.box("grey", V(0, 1.3, -.38), V(1.4, .8, .03)); m.box("glass", V(0, 1.45, .38), V(1.4, .5, .01)))
	P("chemshelf", V(1.2, 1.9, .4), func(m):
		m.box("white", V(0, .95, -.18), V(1.2, 1.9, .03)); m.box("white", V(-.59, .95, 0), V(.03, 1.9, .4)); m.box("white", V(.59, .95, 0), V(.03, 1.9, .4)); var c := ["orange", "green", "blue", "red", "yellow", "white"]
		for j in 5:
			m.box("white", V(0, .1 + j * .4, 0), V(1.2, .03, .4))
			if j < 4:
				for i in 7: m.cyl(c[(i * 2 + j) % 6], V(-.48 + i * .16, .115 + j * .4, .05), .05, .16 + .04 * ((i + j) % 3), 8, .035)
		m.box("glass", V(0, .95, .19), V(1.14, 1.8, .006)))
	P("skeleton", V(.45, 1.8, .4), func(m): # หุ่นกายวิภาค
		m.cyl("dark", Vector3.ZERO, .2, .04, 10); m.cyl("steel", V(0, 0, -.1), .015, 1.5, 6); m.ball("skin", V(0, 1.62, 0), .11, 10, 1.2); m.box("skin", V(0, 1.22, 0), V(.36, .5, .18)); m.box("red", V(-.06, 1.3, .095), V(.12, .16, .02)); m.box("pink", V(.08, 1.3, .095), V(.1, .2, .02)); m.box("yellow", V(0, 1.1, .095), V(.2, .14, .02))
		for x in [-1, 1]: m.cyl("skin", V(.1 * x, .1, 0), .055, .88, 8, .08); m.cyl("skin", V(.24 * x, .8, 0), .035, .6, 8, .05))
	# --- คอมพิวเตอร์ / ดนตรี / ศิลปะ ---
	P("pcdesk", V(1.6, .75, .7), func(m):
		m.box("white", V(0, .735, 0), V(1.6, .03, .7)); m.box("grey", V(0, .4, .3), V(1.5, .5, .02)); legs(m, "grey", .76, .3, .72, .04)
		for x in [-.4, .4]:
			m.box("dark", V(x, 1.06, .12), V(.56, .34, .025)); m.box("dark", V(x, .85, .14), V(.05, .2, .03)); m.box("dark", V(x, .756, .14), V(.22, .012, .16)); m.box("dark", V(x, .76, -.14), V(.42, .018, .14)); m.box("dark", V(x + .28, .76, -.14), V(.06, .02, .1)); m.box("dark", V(x + .3, .32, .05), V(.18, .4, .4))
			var o: Transform3D = m.xf; m.xf = Transform3D(Basis(Vector3.UP, PI), V(x, 1.06, .105)); pic(m, "pc_a" if x < 0 else "pc_b", Vector3.ZERO, .53, .31, "screen"); m.xf = o
		blob(m, 2.0, 1.1))
	P("bluechair", Vector3.ZERO, func(m): m.box("blue", V(0, .45, 0), V(.42, .03, .42)); m.box("blue", V(0, .7, -.2), V(.4, .34, .03)); legs(m, "steel", .18, .18, .44, .022); blob(m, .6, .6))
	P("rack", V(.6, 2.0, .8), func(m): m.box("dark", V(0, 1, 0), V(.6, 2, .8)); (func(): for i in 9: m.box("grey", V(0, .3 + i * .18, .405), V(.5, .13, .01)); m.box("green", V(.18, .3 + i * .18, .412), V(.02, .02, .004)); m.box("blue", V(.12, .3 + i * .18, .412), V(.02, .02, .004))).call())
	P("piano", V(1.5, 1.2, .65), func(m): m.box("lineblack", V(0, .6, -.15), V(1.5, 1.2, .35)); m.box("lineblack", V(0, .66, .15), V(1.5, .1, .35)); m.box("white", V(0, .715, .18), V(1.36, .015, .16)); (func(): for i in 30: if i % 7 != 2 and i % 7 != 6: m.box("lineblack", V(-.64 + i * .044, .727, .14), V(.02, .016, .09))).call(); m.box("lineblack", V(-.7, .3, .28), V(.07, .62, .07)); m.box("lineblack", V(.7, .3, .28), V(.07, .62, .07)); m.box("lineblack", V(0, .46, .75), V(.6, .06, .32)); m.box("lineblack", V(0, .22, .75), V(.5, .44, .05)); blob(m, 1.9, 1.2))
	P("drums", V(1.6, .9, 1.2), func(m):
		m.xf = Transform3D(Basis(Vector3.RIGHT, PI / 2), V(0, .32, -.2)); m.cyl("red", Vector3.ZERO, .3, .42, 16); m.cyl("white", V(0, .421, 0), .27, .004, 16); m.xf = Transform3D.IDENTITY
		for p in [V(-.28, .6, .05), V(.28, .6, .05), V(.62, .35, -.4), V(-.55, .55, -.4)]: m.cyl("red", p, .18, .2, 14); m.cyl("white", p + V(0, .2, 0), .18, .01, 14); m.cyl("steel", V(p.x, 0, p.z), .012, p.y, 5)
		for p in [V(-.75, 1.05, .1), V(.8, 1.15, .1)]: m.cyl("gold", p, .24, .012, 16); m.cyl("steel", V(p.x, 0, p.z), .012, p.y, 5)
		m.cyl("dark", V(0, .45, -.8), .17, .07, 12); m.cyl("steel", V(0, 0, -.8), .03, .45, 6))
	P("guitar", Vector3.ZERO, func(m): m.xf = Transform3D(Basis(Vector3.RIGHT, -.2), V(0, .1, .1)); m.ball("laminate", V(0, .25, 0), .2, 12); m.ball("laminate", V(0, .5, 0), .15, 12); m.box("darkwood", V(0, .85, .1), V(.055, .6, .03)); m.cyl("dark", V(0, 0, 0), .15, .03, 8); m.xf = Transform3D.IDENTITY)
	P("mstand", Vector3.ZERO, func(m): m.cyl("dark", Vector3.ZERO, .2, .02, 8); m.cyl("dark", Vector3.ZERO, .012, 1.1, 5); m.bar("dark", V(0, 1.0, .05), V(0, 1.3, -.08), .46, .015))
	P("ranat", V(1.3, .5, .5), func(m): # ระนาดเอก
		for k in 21: var t := (k - 10) / 10.0; m.box("darkwood", V(t * .58, .42 + t * t * .12, 0), V(.045, .018, .36 - absf(t) * .06))
		for k in 12: var t := (k - 5.5) / 5.5; m.box("gold" if k % 2 else "darkwood", V(t * .6, .3 + t * t * .11, .1), V(.11, .2, .02)); m.box("gold" if k % 2 else "darkwood", V(t * .6, .3 + t * t * .11, -.1), V(.11, .2, .02))
		m.box("darkwood", V(0, .1, 0), V(.3, .2, .24)); m.box("gold", V(0, .03, 0), V(.42, .05, .32)); m.box("fab_red", V(0, .03, -.6), V(.6, .05, .5)); blob(m, 1.6, .9))
	P("khong", V(1.5, .4, 1.5), func(m): # ฆ้องวง
		for k in 16: var a := PI * .25 + PI * 1.5 * k / 15.0 + PI / 2; var p := V(cos(a) * .7, .28, sin(a) * .7); m.cyl("gold", p, .11, .05, 12); m.cyl("gold", p + V(0, .05, 0), .035, .025, 8); m.cyl("darkwood", p * V(1, 0, 1), .02, .28, 5)
		for k in 15:
			var a := PI * .25 + PI * 1.5 * k / 15.0 + PI / 2; var b := a + PI * .1
			for r in [.57, .83]: m.bar("darkwood", V(cos(a) * r, .28, sin(a) * r), V(cos(b) * r, .28, sin(b) * r), .025)
		m.box("fab_red", V(0, .03, 0), V(.6, .05, .6)))
	P("taphon", V(.8, .6, .4), func(m): m.xf = Transform3D(Basis(Vector3.FORWARD, PI / 2), V(-.3, .45, 0)); m.cyl("darkwood", Vector3.ZERO, .15, .3, 14, .21); m.cyl("darkwood", V(0, .3, 0), .21, .3, 14, .15); m.cyl("white", V(0, .601, 0), .14, .006, 14); m.xf = Transform3D.IDENTITY; m.box("darkwood", V(-.2, .13, 0), V(.06, .26, .3)); m.box("darkwood", V(.2, .13, 0), V(.06, .26, .3)))
	P("easel", V(.7, 1.5, .6), func(m): m.bar("laminate", V(-.28, 0, .2), V(-.04, 1.6, -.05), .035); m.bar("laminate", V(.28, 0, .2), V(.04, 1.6, -.05), .035); m.bar("laminate", V(0, 0, -.45), V(0, 1.55, -.06), .035); m.xf = Transform3D(Basis(Vector3.RIGHT, -.15), V(0, 1.1, .1)); m.box("white", Vector3.ZERO, V(.6, .75, .02)); m.box("blue", V(-.05, .18, .012), V(.4, .22, .004)); m.box("green", V(0, -.1, .012), V(.5, .2, .004)); m.box("yellow", V(.15, .22, .015), V(.1, .1, .004)); m.xf = Transform3D.IDENTITY; m.box("laminate", V(0, .7, .13), V(.6, .03, .08)))
	P("worktable", V(1.8, .78, .9), func(m): m.box("laminate", V(0, .76, 0), V(1.8, .04, .9)); legs(m, "steel", .82, .38, .74, .05); m.box("steel", V(0, .15, .38), V(1.64, .03, .03)); m.box("steel", V(0, .15, -.38), V(1.64, .03, .03)); blob(m, 2.2, 1.3))
	P("robot", Vector3.ZERO, func(m): m.box("blue", V(0, .12, 0), V(.28, .08, .34)); m.box("dark", V(0, .19, -.03), V(.16, .06, .18)); m.bar("orange", V(0, .2, .05), V(0, .42, .1), .04); m.bar("orange", V(0, .42, .1), V(0, .34, .3), .035); (func(): for x in [-.17, .17]: m.box("dark", V(x, .06, 0), V(.05, .12, .36))).call())
	P("printer3d", V(.5, .5, .5), func(m): legs(m, "dark", .22, .22, .5, .03); m.box("dark", V(0, .03, 0), V(.46, .06, .46)); m.box("dark", V(0, .5, 0), V(.48, .04, .48)); m.box("orange", V(0, .12, 0), V(.1, .1, .1)); m.box("steel", V(0, .32, 0), V(.44, .02, .02)))
	P("kitchen", V(1.8, .88, .65), func(m): m.box("laminate", V(0, .42, 0), V(1.8, .84, .6)); m.box("lineblack", V(0, .87, 0), V(1.8, .05, .65)); m.box("steel", V(-.5, .9, 0), V(.6, .02, .4)); m.cyl("dark", V(-.64, .91, 0), .09, .02, 10); m.cyl("dark", V(-.36, .91, 0), .09, .02, 10); m.cyl("steel", V(-.36, .93, 0), .12, .13, 12); m.box("steel", V(.5, .898, .02), V(.5, .01, .4)); m.cyl("steel", V(.5, .9, -.22), .015, .28, 6); m.bar("steel", V(.5, 1.17, -.22), V(.5, 1.13, -.06), .022); m.box("white", V(.05, .95, 0), V(.25, .12, .2)); (func(): for x in [-.6, 0, .6]: m.box("white", V(x, .42, .305), V(.55, .72, .012)); m.box("steel", V(x, .72, .32), V(.2, .02, .02))).call())
	P("sewing", V(1.1, .78, .55), func(m): m.box("laminate", V(0, .76, 0), V(1.1, .03, .55)); legs(m, "dark", .5, .23, .74, .04); m.box("white", V(0, .8, 0), V(.42, .05, .18)); m.box("white", V(.16, .92, 0), V(.1, .22, .12)); m.box("white", V(0, 1.04, 0), V(.42, .1, .12)); m.box("white", V(-.17, .95, 0), V(.07, .12, .1)); m.cyl("red", V(.1, 1.09, 0), .025, .05, 8); blob(m, 1.4, .9))
	P("mirror", Vector3.ZERO, func(m): m.box("alu", V(0, 1.1, .015), V(1.9, 2.0, .02)); m.box("glassfar", V(0, 1.1, .028), V(1.84, 1.94, .006)); m.bar("laminate", V(-.95, .95, .2), V(.95, .95, .2), .045))
	P("mannequin_khon", V(.6, 1.9, .6), func(m): m.cyl("gold", Vector3.ZERO, .3, .1, 14); m.cyl("fab_green", V(0, .1, 0), .22, .8, 12, .15); m.cyl("fab_red", V(0, .9, 0), .15, .5, 12, .2); m.cyl("gold", V(0, .88, 0), .17, .08, 12); m.cyl("gold", V(0, 1.38, 0), .24, .05, 12, .1); m.ball("gold", V(0, 1.55, 0), .11, 12, 1.2); m.cyl("gold", V(0, 1.64, 0), .12, .5, 10, .005))
	# --- ห้องสมุด / สำนักงาน / พักผ่อน ---
	P("table4", V(1.6, .75, .9), func(m): m.box("laminate", V(0, .735, 0), V(1.6, .035, .9)); legs(m, "white", .74, .39, .72, .05); blob(m, 2.0, 1.3))
	P("roundtable", V(1.0, .75, 1.0), func(m): m.cyl("white", V(0, .72, 0), .55, .03, 18); m.cyl("grey", Vector3.ZERO, .05, .72, 8); m.cyl("grey", Vector3.ZERO, .28, .03, 12); blob(m, 1.5, 1.5))
	P("sofa", V(1.8, .8, .8), func(m): seat(m, "fab_blue", 1.8, .8); blob(m, 2.2, 1.2))
	P("sofa1", V(.9, .8, .8), func(m): seat(m, "fab_beige", .9, .8); blob(m, 1.3, 1.2))
	P("beanbag", V(.7, .4, .7), func(m): m.ball("orange", V(0, .25, 0), .42, 12, .7); blob(m, 1.1, 1.1))
	P("coffee", V(1.0, .42, .55), func(m): m.box("darkwood", V(0, .4, 0), V(1.0, .04, .55)); legs(m, "darkwood", .44, .22, .38, .05); m.box("white", V(.1, .43, 0), V(.2, .02, .28)); blob(m, 1.3, .9))
	P("counter", V(2.4, 1.05, .7), func(m): m.box("darkwood", V(0, .5, 0), V(2.4, 1.0, .6)); m.box("granito", V(0, 1.03, 0), V(2.5, .05, .7)); m.box("gold", V(0, .9, .305), V(2.4, .03, .01)); m.box("dark", V(.5, 1.28, -.1), V(.5, .32, .03)); m.box("dark", V(.5, 1.1, -.1), V(.06, .12, .04)))
	P("odesk", V(1.4, .75, .7), func(m): m.box("laminate", V(0, .735, 0), V(1.4, .03, .7)); m.box("white", V(0, .45, .32), V(1.34, .55, .02)); m.box("white", V(-.5, .36, 0), V(.36, .7, .55)); m.box("white", V(.68, .36, 0), V(.03, .72, .6)); m.box("dark", V(.1, 1.05, .15), V(.54, .33, .025)); m.box("dark", V(.1, .82, .16), V(.05, .16, .03)); m.box("dark", V(.1, .76, -.12), V(.42, .02, .14)); m.box("white", V(-.45, .8, .05), V(.24, .1, .3)); m.box("fab_blue", V(0, .98, .33), V(1.38, .5, .03)); blob(m, 1.8, 1.1))
	P("ctable", V(4.8, .76, 1.5), func(m): m.box("darkwood", V(0, .74, 0), V(4.8, .05, 1.5)); m.box("darkwood", V(-1.6, .36, 0), V(.7, .7, .7)); m.box("darkwood", V(1.6, .36, 0), V(.7, .7, .7)); (func(): for i in 5: m.box("dark", V(-1.8 + i * .9, .775, .5), V(.1, .02, .08)); m.bar("dark", V(-1.8 + i * .9, .78, .5), V(-1.8 + i * .9, .98, .58), .012); m.box("white", V(-1.8 + i * .9, .768, -.5), V(.21, .006, .3))).call(); blob(m, 5.3, 2.1))
	P("trophy", V(1.8, 2.0, .45), func(m):
		m.box("darkwood", V(0, 1, -.21), V(1.8, 2, .03)); m.box("darkwood", V(-.88, 1, 0), V(.04, 2, .45)); m.box("darkwood", V(.88, 1, 0), V(.04, 2, .45)); m.box("darkwood", V(0, .25, 0), V(1.8, .5, .45)); m.box("darkwood", V(0, 1.98, 0), V(1.8, .05, .45))
		for j in 3:
			m.box("glass", V(0, .98 + j * .48, 0), V(1.72, .01, .4))
			for i in 5: var p := V(-.66 + i * .33, .5 + j * .48 + .005, 0); m.cyl("darkwood", p, .06, .05, 8); m.cyl("gold", p + V(0, .05, 0), .015, .08, 6); m.cyl("gold", p + V(0, .13, 0), .03, .13 + .03 * ((i + j) % 3), 10, .075)
		m.box("glass", V(0, 1.24, .22), V(1.72, 1.45, .006)))
	P("flags", V(1.2, 2.2, .4), func(m): # ธงชาติ + ธงโรงเรียน
		for x in [-.4, .4]: m.cyl("gold", V(x, 0, 0), .15, .05, 12); m.cyl("gold", V(x, .05, 0), .016, 2.2, 8); m.ball("gold", V(x, 2.28, 0), .035, 8)
		pic(m, "flag", V(-.2, 1.85, .02), .55, .5); m.box("fab_navy", V(.62, 1.85, 0), V(.42, .5, .01)); pic(m, "emblem", V(.62, 1.85, .008), .3, .3))
	P("bed", V(.95, .5, 2.0), func(m): m.box("white", V(0, .48, 0), V(.9, .16, 1.95)); m.box("fab_blue", V(0, .57, .25), V(.92, .03, 1.3)); m.box("fab_white", V(0, .6, -.75), V(.6, .1, .35)); legs(m, "steel", .4, .9, .42, .04); m.box("steel", V(0, .7, -.98), V(.9, .5, .03)); blob(m, 1.3, 2.4))
	P("screen_med", V(1.6, 1.7, .1), func(m): (func(): for i in 3: m.box("fab_green", V(-.53 + i * .53, .95, .03 if i % 2 else -.03), V(.5, 1.4, .015)); m.box("steel", V(-.79 + i * .53, .85, 0), V(.025, 1.7, .025))).call(); m.box("steel", V(.79, .85, 0), V(.025, 1.7, .025)))
	P("altar", V(1.8, 1.0, .7), func(m): # โต๊ะหมู่บูชา (ไม่มีรูปบุคคล)
		for t in [[0, .9, -.1, .5], [-.55, .65, 0, .45], [.55, .65, 0, .45], [0, .55, .2, .5]]: m.box("gold", V(t[0], t[1] - .02, t[2]), V(t[3], .05, .36)); m.box("fab_red", V(t[0], t[1] / 2, t[2]), V(t[3] - .06, t[1] - .06, .3))
		m.cyl("gold", V(0, .9, -.1), .2, .08, 12, .15); m.cyl("gold", V(0, .98, -.1), .15, .22, 12, .08); m.ball("gold", V(0, 1.28, -.1), .08, 10); m.cyl("gold", V(0, 1.34, -.1), .04, .14, 8, .002)
		for x in [-.55, .55]: m.cyl("yellow", V(x, .65, 0), .05, .1, 8, .07); cards(m, "leaves", V(x, .86, 0), .16, 4, 5)
		m.cyl("gold", V(-.15, .55, .2), .03, .18, 6); m.cyl("gold", V(.15, .55, .2), .03, .18, 6); m.cyl("gold", V(0, .55, .2), .06, .08, 10))
	P("cushion", Vector3.ZERO, func(m): m.box("fab_navy", V(0, .03, 0), V(.5, .06, .5)))
	P("cooler", V(.9, 1.3, .5), func(m): m.box("steel", V(0, .65, 0), V(.9, 1.3, .45)); m.box("dark", V(0, .8, .2), V(.8, .03, .2)); (func(): for i in 3: m.box("blue", V(-.27 + i * .27, .98, .25), V(.05, .08, .08))).call())
	P("vending", V(.9, 1.85, .8), func(m): m.box("red", V(0, .92, 0), V(.9, 1.85, .78)); m.box("dark", V(-.1, 1.1, .395), V(.6, 1.2, .01)); (func(): for j in 4: for i in 5: m.cyl(["red", "green", "blue", "yellow", "orange"][(i + j) % 5], V(-.33 + i * .115, .62 + j * .28, .41), .035, .16, 8)).call(); m.box("white", V(.34, 1.1, .395), V(.14, .4, .012)); m.box("dark", V(-.05, .3, .395), V(.5, .18, .012)))
	P("bench", V(1.6, .45, .45), func(m): (func(): for i in 4: m.box("darkwood", V(0, .44, -.165 + i * .11), V(1.6, .04, .09))).call(); m.box("concrete", V(-.6, .21, 0), V(.12, .42, .42)); m.box("concrete", V(.6, .21, 0), V(.12, .42, .42)); blob(m, 2, .8))
	# --- โรงอาหาร / หอประชุม ---
	P("mess", V(1.8, .75, .75), func(m): m.box("white", V(0, .735, 0), V(1.8, .04, .75)); m.box("steel", V(-.6, .36, 0), V(.06, .72, .5)); m.box("steel", V(.6, .36, 0), V(.06, .72, .5)); (func(): for z in [-.62, .62]: m.box("orange", V(0, .45, z), V(1.8, .035, .28)); m.box("steel", V(-.6, .22, z * .8), V(.05, .05, .5)); m.box("steel", V(.6, .22, z * .8), V(.05, .05, .5)); m.box("steel", V(-.6, .22, z), V(.05, .44, .05)); m.box("steel", V(.6, .22, z), V(.05, .44, .05))).call(); m.cyl("red", V(0, .755, 0), .035, .14, 8); m.cyl("dark", V(.1, .755, 0), .03, .12, 8); blob(m, 2.2, 1.9))
	P("stall", V(2.8, 1.0, .8), func(m): # ร้านอาหาร
		m.box("steel", V(0, .48, 0), V(2.8, .96, .75)); m.box("granito", V(0, .98, 0), V(2.9, .05, .85)); m.box("glass", V(0, 1.25, .3), V(2.6, .45, .01)); m.box("steel", V(0, 1.49, .15), V(2.6, .02, .4))
		for i in 5: m.box("steel", V(-1.05 + i * .52, 1.03, .05), V(.44, .06, .34)); m.box(["orange", "green", "red", "yellow", "laminate"][i], V(-1.05 + i * .52, 1.065, .05), V(.38, .02, .28))
		for x in [-1.38, 1.38]: m.box("steel", V(x, 1.3, -.3), V(.05, 2.6, .05))
		m.xf = Transform3D(Basis(Vector3.RIGHT, .3), V(0, 2.5, .15)); m.box("fab_red", Vector3.ZERO, V(2.9, .03, 1.1)); m.xf = Transform3D.IDENTITY; pic(m, "menu", V(0, 2.05, -.28), 1.1, .55))
	P("theater", V(.56, .9, .5), func(m): m.box("fab_red", V(0, .42, .05), V(.48, .1, .45)); m.box("fab_red", V(0, .76, -.2), V(.48, .62, .09)); m.box("darkwood", V(-.27, .45, 0), V(.05, .32, .46)); m.box("darkwood", V(.27, .45, 0), V(.05, .32, .46)); m.box("dark", V(0, .18, 0), V(.3, .36, .1)))
	P("curtain", Vector3.ZERO, func(m): (func(): for i in 7: m.cyl("fab_beige", V(-.27 + i * .09, 0, 0), .05, 1, 6, .05, false)).call())
	P("stagecurtain", Vector3.ZERO, func(m): (func(): for i in 8: m.cyl("fab_red", V(-.49 + i * .14, 0, 0), .09, 1, 7, .09, false)).call())
	# --- ห้องน้ำ ---
	P("toilet", V(.4, .8, .65), func(m): m.cyl("white", V(0, 0, .05), .14, .38, 12, .19); m.cyl("white", V(0, .38, .08), .2, .035, 14); m.box("white", V(0, .58, -.22), V(.4, .4, .18)); m.box("steel", V(.28, .5, -.25), V(.02, .3, .03)))
	P("urinal", V(.36, 1.1, .3), func(m): m.box("white", V(0, .75, .05), V(.34, .7, .1)); m.cyl("white", V(0, .45, .15), .1, .2, 12, .17); m.cyl("steel", V(0, 1.1, .05), .02, .15, 6))
	P("sink", V(.8, .85, .5), func(m): m.box("granito", V(0, .82, 0), V(.8, .05, .52)); m.box("darkwood", V(0, .6, .2), V(.8, .4, .03)); m.cyl("white", V(0, .835, 0), .16, .04, 14, .2); m.cyl("steel", V(0, .84, -.19), .015, .16, 6); m.bar("steel", V(0, .99, -.19), V(0, .97, -.06), .02); m.box("alu", V(0, 1.5, -.245), V(.74, .9, .015)); m.box("glassfar", V(0, 1.5, -.235), V(.7, .86, .006)))
	# --- ประตู (ขอบบานพับอยู่ x=0) ---
	for d in [["door100", 1.0], ["door80", .8]]:
		var w: float = d[1]
		P(d[0], Vector3.ZERO, func(m): m.box("darkwood", V(w / 2, 1.05, 0), V(w - .02, 2.1, .04)); m.box("glassfar", V(w * .72, 1.45, 0), V(.14, .7, .046)); m.box("laminate", V(w / 2, .55, 0), V(w * .7, .5, .048)); m.box("steel", V(w - .09, 1.0, 0), V(.12, .02, .12)); m.box("steel", V(w / 2, .1, 0), V(w - .1, .14, .045)))
	P("doorglass", Vector3.ZERO, func(m): m.box("glass", V(.55, 1.2, 0), V(1.06, 2.3, .015)); m.box("alu", V(.55, .06, 0), V(1.1, .12, .05)); m.box("alu", V(.55, 2.35, 0), V(1.1, .1, .05)); m.box("alu", V(.03, 1.2, 0), V(.06, 2.4, .05)); m.box("alu", V(1.07, 1.2, 0), V(.06, 2.4, .05)); m.box("steel", V(.95, 1.1, 0), V(.03, .5, .12)))
	# --- กีฬา ---
	P("pingpong", V(2.74, .76, 1.52), func(m): m.box("blue", V(0, .75, 0), V(2.74, .03, 1.52)); m.box("line", V(0, .767, 0), V(2.74, .003, .03)); (func(): for z in [-.75, .75]: m.box("line", V(0, .767, z), V(2.74, .003, .03))).call(); m.box("white", V(0, .84, 0), V(.015, .15, 1.7)); legs(m, "dark", 1.0, .6, .73, .05); blob(m, 3.2, 2.0))
	P("treadmill", V(.8, 1.3, 1.9), func(m): m.box("dark", V(0, .12, 0), V(.75, .18, 1.8)); m.box("grey", V(0, .215, -.05), V(.5, .01, 1.5)); m.bar("grey", V(-.35, .2, .7), V(-.35, 1.25, .8), .06); m.bar("grey", V(.35, .2, .7), V(.35, 1.25, .8), .06); m.box("dark", V(0, 1.28, .78), V(.75, .3, .08)); blob(m, 1.2, 2.3))
	P("bike", V(.5, 1.2, 1.1), func(m): m.box("dark", V(0, .03, 0), V(.5, .06, 1.1)); m.bar("red", V(0, .05, -.1), V(0, .9, -.25), .07); m.box("dark", V(0, .94, -.27), V(.2, .06, .28)); m.bar("red", V(0, .05, .2), V(0, 1.1, .4), .07); m.box("dark", V(0, 1.12, .38), V(.5, .04, .06)); m.xf = Transform3D(Basis(Vector3.FORWARD, PI / 2), V(-.04, .32, .3)); m.cyl("steel", Vector3.ZERO, .26, .08, 16); m.xf = Transform3D.IDENTITY)
	P("weights", V(1.6, 1.0, .5), func(m): m.box("dark", V(0, .35, 0), V(1.6, .05, .4)); m.box("dark", V(0, .8, -.08), V(1.6, .05, .4)); m.box("dark", V(-.78, .5, 0), V(.05, 1, .5)); m.box("dark", V(.78, .5, 0), V(.05, 1, .5)); (func(): for j in 2: for i in 6: var p := V(-.62 + i * .25, .45 + j * .45, -.08 * j); m.box("steel", p, V(.03, .03, .2)); m.box("lineblack", p + V(0, 0, .11), V(.12, .12, .08)); m.box("lineblack", p + V(0, 0, -.11), V(.12, .12, .08))).call())
	P("mat", Vector3.ZERO, func(m): m.box("blue", V(0, .02, 0), V(1.98, .04, .98)))
	P("mat_red", Vector3.ZERO, func(m): m.box("red", V(0, .02, 0), V(1.98, .04, .98)))
	P("bag", V(.4, 1.8, .4), func(m): m.cyl("red", V(0, .7, 0), .17, 1.1, 12); m.cyl("steel", V(0, 1.8, 0), .015, 1.5, 5))
	P("ballrack", V(1.4, 1.1, .45), func(m): (func(): for j in 3: m.box("steel", V(0, .2 + j * .38, .2), V(1.4, .025, .025)); m.box("steel", V(0, .2 + j * .38, -.2), V(1.4, .025, .025)); (func(): for i in 5: m.ball(["orange", "white", "yellow"][j], V(-.54 + i * .27, .32 + j * .38, 0), .12, 10)).call()).call(); legs(m, "steel", .7, .2, 1.1, .03))
	P("hoop", V(.5, 3, .5), func(m): m.box("dark", V(0, .2, -1.2), V(.9, .4, 1.2)); m.bar("blue", V(0, .3, -1.1), V(0, 3.1, -.5), .16); m.bar("blue", V(0, 3.1, -.5), V(0, 3.3, .55), .12); m.box("white", V(0, 3.4, .62), V(1.8, 1.05, .04)); m.box("red", V(0, 3.2, .645), V(.6, .03, .004)); m.box("red", V(0, 3.62, .645), V(.6, .03, .004)); m.box("red", V(-.3, 3.41, .645), V(.03, .45, .004)); m.box("red", V(.3, 3.41, .645), V(.03, .45, .004)); (func(): for k in 14: var a := TAU * k / 14; var b := TAU * (k + 1) / 14; m.bar("orange", V(cos(a) * .23, 3.05, .9 + sin(a) * .23), V(cos(b) * .23, 3.05, .9 + sin(b) * .23), .02); m.bar("white", V(cos(a) * .23, 3.05, .9 + sin(a) * .23), V(cos(b) * .13, 2.62, .9 + sin(b) * .13), .008)).call())
	P("goal", Vector3.ZERO, func(m): m.bar("white", V(-3.66, 0, 0), V(-3.66, 2.44, 0), .12); m.bar("white", V(3.66, 0, 0), V(3.66, 2.44, 0), .12); m.bar("white", V(-3.72, 2.44, 0), V(3.72, 2.44, 0), .12); (func(): for x in [-3.66, 3.66]: m.bar("white", V(x, 2.44, 0), V(x, 2.1, -.9), .05); m.bar("white", V(x, 2.1, -.9), V(x, 0, -2), .05)).call(); (func(): for k in 25: var x := -3.66 + k * .305; m.bar("white", V(x, 2.1, -.9), V(x, 0, -2), .012)).call(); (func(): for k in 8: var t := k / 8.0; m.bar("white", V(-3.66, 2.1 * (1 - t), -.9 - 1.1 * t), V(3.66, 2.1 * (1 - t), -.9 - 1.1 * t), .012)).call())
	P("tnet", V(12.8, 1.0, .06), func(m): m.box("dark", V(-6.4, .53, 0), V(.08, 1.07, .08)); m.box("dark", V(6.4, .53, 0), V(.08, 1.07, .08)); m.box("white", V(0, .97, 0), V(12.8, .06, .02)); (func(): for k in 64: m.box("dark", V(-6.3 + k * .2, .5, 0), V(.008, .94, .004))).call(); (func(): for k in 6: m.box("dark", V(0, .08 + k * .15, 0), V(12.8, .008, .004))).call())
	P("bnet", V(6.2, 1.5, .06), func(m): m.cyl("steel", V(-3.05, 0, 0), .03, 1.55, 8); m.cyl("steel", V(3.05, 0, 0), .03, 1.55, 8); m.box("white", V(0, 1.52, 0), V(6.1, .06, .02)); (func(): for k in 40: m.box("dark", V(-3 + k * .154, 1.17, 0), V(.008, .7, .004))).call(); (func(): for k in 5: m.box("dark", V(0, .84 + k * .15, 0), V(6.1, .008, .004))).call())
	P("lifeguard", V(1, 2, 1), func(m): legs(m, "white", .4, .4, 1.6, .07); m.box("white", V(0, 1.6, 0), V(.9, .06, .9)); m.box("white", V(0, 2.0, -.42), V(.8, .7, .05)); (func(): for k in 4: m.box("white", V(0, .3 + k * .33, .42), V(.8, .05, .05))).call(); m.cyl("steel", V(0, 1.6, -.42), .03, 1.6, 6); m.cyl("fab_red", V(0, 2.9, 0), 1.1, .35, 10, .02))
	P("bleacher", Vector3.ZERO, func(m): m.box("white", V(0, .04, 0), V(.44, .06, .4)); m.box("white", V(0, .2, -.19), V(.44, .28, .04)))
	P("startblock", V(.6, .7, .7), func(m): m.box("blue", V(0, .33, 0), V(.55, .66, .6)); m.xf = Transform3D(Basis(Vector3.RIGHT, .15), V(0, .7, 0)); m.box("white", Vector3.ZERO, V(.6, .05, .7)); m.xf = Transform3D.IDENTITY)
	# --- ภายนอก ---
	P("tree_a", V(.5, 3, .5), func(m): m.cyl("bark", Vector3.ZERO, .3, 2.6, 9, .2, false); m.bar("bark", V(0, 2.4, 0), V(1.1, 4.4, .4), .17); m.bar("bark", V(0, 2.3, 0), V(-1.0, 4.4, -.5), .17); m.bar("bark", V(0, 2.5, 0), V(.1, 5, -.2), .15); cards(m, "leaves", V(.1, 5.2, 0), 2.9, 44, 1))
	P("tree_city", Vector3.ZERO, func(m): m.cyl("bark", Vector3.ZERO, .3, 3.5, 5, .2, false); cards(m, "leaves", V(0, 5, 0), 3.4, 15, 9))
	P("tree_b", V(.4, 3, .4), func(m): m.cyl("bark", Vector3.ZERO, .15, 2.4, 8, .09, false); cards(m, "leaves", V(0, 3.5, 0), 1.55, 24, 2))
	P("tree_big", V(.9, 3, .9), func(m): m.cyl("bark", Vector3.ZERO, .6, 3, 10, .42, false); (func(): for k in 5: var a := TAU * k / 5; m.bar("bark", V(0, 2.8, 0), V(cos(a) * 2.8, 5.6, sin(a) * 2.8), .28)).call(); cards(m, "leaves", V(0, 7, 0), 5.2, 90, 4))
	P("palm", V(.5, 4, .5), func(m): palm(m, 5.2, 3.0, 20))
	P("palm_fat", V(.7, 2, .7), func(m): m.cyl("palmbark", Vector3.ZERO, .42, 2.4, 10, .36, false); var o: Transform3D = m.xf; palm(m, 2.6, 3.4, 28); m.xf = o)
	P("shrub", V(.7, .6, .7), func(m): cards(m, "leaves", V(0, .45, 0), .62, 10, 7))
	P("topiary", V(.7, 1, .7), func(m): m.ball("hedge", V(0, .55, 0), .6, 14, .95))
	P("lamppost", V(.2, 3, .2), func(m): m.cyl("dark", Vector3.ZERO, .14, .5, 8, .07); m.cyl("dark", V(0, .5, 0), .05, 3.6, 8); m.bar("dark", V(0, 4.1, 0), V(0, 4.25, .7), .05); m.box("lamp", V(0, 4.2, .75), V(.22, .06, .5)))
	P("floodlight", V(.4, 5, .4), func(m): m.cyl("steel", Vector3.ZERO, .22, 17, 10, .12); m.box("steel", V(0, 17.2, 0), V(3.2, .15, .15)); (func(): for j in 2: for i in 5: m.box("dark", V(-1.2 + i * .6, 17 + j * .7, .15), V(.5, .5, .25)); m.box("lamp", V(-1.2 + i * .6, 17 + j * .7, .29), V(.42, .42, .03))).call())
	P("car_white", V(1.8, 1.4, 4.4), func(m): car(m, "white"))
	P("car_dark", V(1.8, 1.4, 4.4), func(m): car(m, "dark"))
	P("car_red", V(1.8, 1.4, 4.4), func(m): car(m, "red"))
	P("car_silver", V(1.8, 1.4, 4.4), func(m): car(m, "grey"))
	P("bus", V(2.5, 3.1, 10), func(m):
		m.box("white", V(0, 1.75, 0), V(2.5, 2.6, 10)); m.box("blue", V(0, .95, 0), V(2.52, .35, 10.02)); m.box("yellow", V(0, 1.16, 0), V(2.52, .06, 10.02)); m.box("glassfar", V(0, 2.15, -.2), V(2.53, .9, 9)); m.box("glassfar", V(0, 2.05, 5.0), V(2.3, 1.2, .04)); pic(m, "sign", V(0, 2.84, 5.01), 2.0, .25)
		for x in [-1.16, 1.16]:
			for z in [-3.2, 3.2]: m.xf = Transform3D(Basis(Vector3.FORWARD, PI / 2), V(x - .15, .5, z)); m.cyl("dark", Vector3.ZERO, .5, .3, 14); m.cyl("steel", V(0, -.01, 0), .26, .32, 10); m.xf = Transform3D.IDENTITY
		for x in [-.9, .9]: m.box("lamp", V(x, .8, 5.02), V(.4, .2, .04)); m.box("red", V(x, 1.0, -5.02), V(.3, .3, .04))
		blob(m, 3.3, 11.2))
	P("umbrella", V(1.2, .75, 1.2), func(m): m.cyl("granito", V(0, .7, 0), .6, .06, 16); m.cyl("granito", Vector3.ZERO, .2, .7, 10, .12); m.cyl("steel", Vector3.ZERO, .03, 2.6, 6); m.cyl("fab_green", V(0, 2.1, 0), 1.5, .5, 8, .02); (func(): for k in 4: var a := TAU * k / 4 + .4; m.cyl("granito", V(cos(a) * 1.05, 0, sin(a) * 1.05), .2, .44, 10)).call(); blob(m, 3, 3))
	P("solarpanel", Vector3.ZERO, func(m): m.xf = Transform3D(Basis(Vector3.RIGHT, .2), V(0, .45, 0)); m.box("steel", V(0, -.02, 0), V(1.05, .03, 1.75)); m.image("solar", V(-.52, .0, .87), V(.52, 0, .87), V(.52, 0, -.87), V(-.52, 0, -.87), Rect2(0, 0, 1, 1)); m.xf = Transform3D.IDENTITY; m.box("steel", V(-.45, .2, .6), V(.04, .3, .04)); m.box("steel", V(.45, .2, .6), V(.04, .3, .04)); m.box("steel", V(-.45, .3, -.6), V(.04, .6, .04)); m.box("steel", V(.45, .3, -.6), V(.04, .6, .04)))
	P("hvac", V(1.2, 1, .8), func(m): m.box("white", V(0, .55, 0), V(1.2, .95, .8)); m.box("dark", V(0, .03, 0), V(1, .06, .6)); m.box("grey", V(0, .55, .405), V(1.0, .75, .01)))
	P("house_a", Vector3.ZERO, func(m): m.box("plaster", V(0, 1.6, 0), V(9, 3.2, 8)); _gable(m, "rooforange", 10.4, 9.4, 3.2, 2.2); m.box("glassfar", V(-2.4, 1.6, 4.01), V(1.8, 1.2, .05)); m.box("darkwood", V(1.2, 1.05, 4.01), V(1, 2.1, .05)))
	P("house_b", Vector3.ZERO, func(m): m.box("plaster", V(0, 3, 0), V(8, 6, 9)); _gable(m, "roofnavy", 9.2, 10.4, 6, 2.2); (func(): for y in [1.6, 4.6]: m.box("glassfar", V(-2, y, 4.51), V(1.6, 1.3, .05)); m.box("glassfar", V(2, y, 4.51), V(1.6, 1.3, .05))).call(); m.box("trim", V(0, 3.1, 4.9), V(8, .2, 1)))
	return out

func _gable(m: L.MB, mat: String, w: float, d: float, y: float, h: float) -> void:
	var a := V(-w / 2, y, d / 2); var b := V(w / 2, y, d / 2); var c := V(w / 2, y, -d / 2); var e := V(-w / 2, y, -d / 2); var r := V(-w / 2 + d * .35, y + h, 0); var s := V(w / 2 - d * .35, y + h, 0)
	m.quad(mat, a, b, s, r); m.quad(mat, c, e, r, s); m.quad(mat, b, c, s, s); m.quad(mat, e, a, r, r)
