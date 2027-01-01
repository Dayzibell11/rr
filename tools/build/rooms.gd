extends RefCounted
## การจัดห้องแต่ละประเภท — พิกัดในห้อง: s = ตามแนวผนังประตู, b = ลึกเข้าไปจากประตู
## ผนัง: b0 = ผนังประตู, bD = ผนังหน้าต่าง, s0 = ผนังหน้าห้อง(กระดาน), sL = ผนังหลังห้อง
const L := preload("lib.gd")

class Room:
	var id := ""; var name := ""; var type := ""; var bld := ""; var fl := 0
	var o := Vector2.ZERO; var ds := Vector2.RIGHT; var db := Vector2.DOWN
	var L := 9.0; var D := 9.0; var y := 0.0; var H := 3.4
	var doors := []; var mb := L_MB.new(); var far := L_MB.new(); var items := {}; var col; var n := 0
	func p(s: float, b: float) -> Vector2: return o + ds * s + db * b
	func p3(s: float, b: float, h: float) -> Vector3: var q := p(s, b); return Vector3(q.x, y + h, q.y)
	func dir(f: Vector2) -> Vector2: return ds * f.x + db * f.y
const L_MB = preload("lib.gd").MB

const F := Vector2(1, 0); const B := Vector2(-1, 0); const U := Vector2(0, 1); const D_ := Vector2(0, -1)
var props := {}; var atlas := {}

## วัสดุพื้น/ผนัง/ฝ้า ตามประเภทห้อง
func finish(t: String) -> Array:
	match t:
		"wcm", "wcf", "shower": return ["wcfloor", "walltile", "ceilplain"]
		"music", "studio", "assembly", "av", "buddha": return ["carpet", "wallpaint", "ceiltile"]
		"dance", "fit": return ["woodfloor", "wallpaint", "ceiltile"]
		"director", "meeting", "museum", "library": return ["woodfloor", "wallpaint", "ceiltile"]
		"stair", "hall": return ["granito", "wallpaint", "ceilplain"]
		"canteen", "lobby", "lounge", "office", "coop": return ["granito", "wallpaint", "ceiltile"]
		"robot", "com": return ["granito", "wallpaint", "ceiltile"]
		"plain", "store", "gymroom": return ["terrazzo", "wallpaint", "ceilplain"]
	return ["terrazzo", "wallpaint", "ceiltile"]

func put(r: Room, k: String, s: float, b: float, f := F, h := 0.0, solid := true) -> void:
	var c: Vector3 = props[k].col
	if c != Vector3.ZERO or k in ["chair", "stool", "bluechair", "ochair"]:
		for d in r.doors: # เว้นทางเดินหน้าประตูเสมอ
			if absf(s - d[0]) < d[1] / 2 + .45 + maxf(c.x, c.z) * .3 and b < 1.5 + maxf(c.x, c.z) * .3: return
	var w := r.dir(f); var yaw := atan2(w.x, w.y); var pos := r.p3(s, b, h)
	if not r.items.has(k): r.items[k] = []
	r.items[k].append(Transform3D(Basis(Vector3.UP, yaw), pos))
	if solid and c != Vector3.ZERO: r.col.box(pos + Vector3(0, c.y / 2, 0), c, yaw)

func at(r: Room, wall: String, a: float, off: float) -> Array:
	match wall:
		"s0": return [off, a, F]
		"sL": return [r.L - off, a, B]
		"b0": return [a, off, U]
	return [a, r.D - off, D_]

func putw(r: Room, k: String, wall: String, a: float, off: float, h := 0.0) -> void:
	var q := at(r, wall, a, off); put(r, k, q[0], q[1], q[2], h)

## เรียงของชิดผนังตั้งแต่ a0 ถึง a1
func along(r: Room, k: String, wall: String, a0: float, a1: float, step: float, off := -1.0) -> void:
	if off < 0: off = (props[k].col as Vector3).z / 2 + .14
	var n := int(floor((a1 - a0) / step + .001)); var g := (a1 - a0 - n * step) / 2
	for i in n: putw(r, k, wall, a0 + g + (i + .5) * step, off)

func wallpic(r: Room, wall: String, a: float, h: float, w: float, hh: float, img: String, mat := "atlas", depth := .125, back := "darkwood") -> void:
	var q := at(r, wall, a, depth); var nn := r.dir(q[2]); var right := Vector2(nn.y, -nn.x)
	var c := r.p3(q[0], q[1], h); var R := Vector3(right.x, 0, right.y) * w / 2; var u := Vector3(0, hh / 2, 0); var z := Vector3(nn.x, 0, nn.y)
	var t: Array = atlas[img]; r.mb.image(mat, c - R - u, c + R - u, c + R + u, c - R + u, Rect2(t[0] / 2048.0, t[1] / 2048.0, t[2] / 2048.0, t[3] / 2048.0))
	if back != "": r.mb.box(back, c - z * (depth - .1) / 2 - z * .004, Vector3(w + .06, hh + .06, depth - .1), atan2(nn.x, nn.y))

func lights(r: Room, step := 3.0) -> void:
	var a := maxi(1, int(round(r.L / step))); var c := maxi(1, int(round(r.D / step)))
	for i in a:
		for j in c: put(r, "lamp", (i + .5) * r.L / a, (j + .5) * r.D / c, F, r.H, false)

func acs(r: Room, n := 2) -> void:
	for i in n: putw(r, "ac", "sL", (i + .5) * r.D / n, .1, r.H - .35)

func curtains(r: Room) -> void:
	if not r.has_meta("wins"): return
	for w in r.get_meta("wins"):
		for e in [-1, 1]:
			var s: float = w[0] + e * (w[1] / 2 + .12)
			if s > .35 and s < r.L - .35:
				var k := "curtain"; if not r.items.has(k): r.items[k] = []
				var d := r.dir(U); var t := Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)) * Basis.from_scale(Vector3(.8, w[3] - w[2] + .4, 1)), r.p3(s, r.D - .2, w[2] - .2)); r.items[k].append(t)

func symbols(r: Room, h := 2.95) -> void: # ชาติ ศาสนา พระมหากษัตริย์
	var c := r.D / 2
	wallpic(r, "s0", c, h, .56, .42, "flag"); wallpic(r, "s0", c - .62, h, .4, .5, "wheel"); wallpic(r, "s0", c + .62, h, .4, .5, "royal")

func front(r: Room, scr: String, chalk: String) -> void:
	var c := r.D / 2
	symbols(r); wallpic(r, "s0", c, 1.62, 1.92, 1.08, scr, "screen", .17, "dark")
	wallpic(r, "s0", c - 2.35, 1.6, 2.5, 1.2, chalk, "atlas", .13, "alu") 
	# ไวท์บอร์ดอีกข้าง
	var q := r.p3(.13, c + 2.35, 1.6); var n := r.dir(F); r.mb.box("alu", q, Vector3(2.5, 1.26, .03), atan2(n.x, n.y)); r.mb.box("white", q + Vector3(n.x, 0, n.y) * .012, Vector3(2.42, 1.18, .02), atan2(n.x, n.y))
	r.mb.box("alu", r.p3(.17, c + 2.35, .97), Vector3(2.4, .03, .1), atan2(n.x, n.y)); r.mb.box("alu", r.p3(.17, c - 2.35, .97), Vector3(2.4, .03, .1), atan2(n.x, n.y))
	putw(r, "speaker", "s0", .6, .1, 2.6); putw(r, "speaker", "s0", r.D - .6, .1, 2.6)

func office_set(r: Room, s0: float, s1: float, b0: float, b1: float) -> void:
	var s := s0 + .8
	while s + .7 <= s1:
		var b := b0 + .9
		while b + .9 <= b1: put(r, "odesk", s, b, U); put(r, "ochair", s, b - .7, U); b += 2.2
		s += 1.9

func furnish(r: Room) -> void:
	var W := r.L; var D := r.D; var n := r.n
	match r.type:
		"class": # ห้องเรียนมาตรฐาน 40 ที่นั่ง
			front(r, ["scr_math", "scr_sci", "scr_eng", "scr_thai"][n % 4], ["chalk_a", "chalk_b"][n % 2])
			for c in 4:
				for e in 2:
					for w in 5:
						var s := 2.95 + w * 1.06; var b := 1.35 + c * (D - 2.7) / 3.0 + (e - .5) * .64
						put(r, "desk", s, b, B); put(r, "chair", s + .5, b, B)
						if (w * 7 + c * 3 + e + n) % 3 == 0: put(r, "deskset_books", s, b, B)
			put(r, "tdesk", 1.35, D - 1.3, F); put(r, "ochair", .75, D - 1.3, F); put(r, "podium", 1.2, 2.5, F); put(r, "globe", 1.3, D - .85, F, .77)
			wallpic(r, "sL", D / 2, 1.85, 4.6, 1.15, ["bb_a", "bb_b", "bb_c", "bb_d"][n % 4], "atlas", .13); wallpic(r, "sL", D - 1.1, 1.85, .8, 1.1, "duty", "atlas", .12); wallpic(r, "sL", 1.1, 1.9, 1.35, .93, "table", "atlas", .12)
			along(r, "lockers", "sL", 2.0, D - 1.5, 1.52); put(r, "shelf_low", W - .32, D - .8, B); put(r, "bin", W - .4, 1.75, B); putw(r, "broom", "sL", .3, .22)
			putw(r, "clock", "sL", D / 2, .1, 2.75); acs(r); lights(r); curtains(r)
			for i in 2:
				for j in 2: put(r, "fan", W * (.38 + .36 * i), D * (.3 + .4 * j), F, r.H, false)
		"chem", "phys", "bio":
			front(r, "scr_sci", "chalk_b"); var na := int((W - 4.2) / 2.5); var nb := int((D - 2.2) / 3.1)
			for i in na:
				for j in nb:
					var s := 4.0 + i * 2.5; var b := 2.0 + (j + .5) * (D - 3.0) / nb
					put(r, "labbench", s, b, U)
					for x in [-.75, 0, .75]: put(r, "stool", s + x, b + .95, D_); put(r, "stool", s + x, b - .95, U)
					if r.type == "bio": put(r, "microscope", s - .5, b + .3, U, .9); put(r, "microscope", s + .5, b - .3, D_, .9)
			put(r, "labbench", 1.9, D / 2, F); put(r, "fumehood", 1.2, D - .7, D_) ; along(r, "chemshelf" if r.type == "chem" else "cabinet", "sL", 1.0, D - .8, 1.35); put(r, "skeleton" if r.type == "bio" else "globe", 2.6, D - .8, D_, 0.0 if r.type == "bio" else .0)
			wallpic(r, "sL", 2.2, 2.6, 2.4, 1.2, "periodic"); wallpic(r, "s0", .7, 1.6, .7, 1.0, "safety"); wallpic(r, "sL", D - 1.8, 2.55, 2.8, .7, "bb_b"); put(r, "extinguisher", .2, 1.6, F); lights(r, 3.3); acs(r, 3); curtains(r)
		"com", "lang":
			front(r, "scr_eng", "chalk_a"); var na := int((W - 3.4) / 1.5); var nb := int((D - 1.6) / 2.0)
			for i in na:
				for j in nb:
					var b := 1.25 + (j + .5) * (D - 2.1) / nb; var s := 3.3 + i * 1.5
					put(r, "pcdesk", s, b, B)
					for x in [-.4, .4]: put(r, "bluechair", s + .62, b + x, B)
			put(r, "tdesk", 1.5, D - 1.4, F); put(r, "ochair", .8, D - 1.4, F); put(r, "rack", W - .6, D - .7, B); wallpic(r, "sL", D / 2, 1.9, 4, 1, "bb_c" if r.type == "lang" else "bb_d"); lights(r); acs(r); curtains(r); put(r, "bin", W - .4, 1.8, B)
		"music": # วงดนตรีสากล
			symbols(r); put(r, "drums", 2.0, D / 2, F); put(r, "piano", 1.2, 1.9, F); along(r, "guitar", "s0", D - 2.6, D - .6, .5, .25); along(r, "shelf", "sL", .8, D - .8, 1.25)
			for i in int((W - 5.5) / 1.3):
				for j in int((D - 2.6) / 1.2): put(r, "bluechair", 4.4 + i * 1.3, 1.9 + j * 1.2, B); put(r, "mstand", 3.9 + i * 1.3, 1.9 + j * 1.2, F)
			putw(r, "speaker", "s0", 1.0, .1, 2.3); putw(r, "speaker", "s0", D - 1.0, .1, 2.3); lights(r); acs(r); curtains(r)
		"thaimusic":
			symbols(r)
			r.mb.box("redcarpet", r.p3(W / 2, D / 2 + .3, .012), Vector3(absf(r.dir(Vector2(W - 3, D - 3)).x), .02, absf(r.dir(Vector2(W - 3, D - 3)).y)))
			for i in int((W - 3) / 2.1): put(r, "ranat", 2.6 + i * 2.1, 2.6, U); put(r, "khong", 2.6 + i * 2.1, 4.9, D_)
			for i in int((W - 3) / 1.6): put(r, "taphon", 2.4 + i * 1.6, D - 1.9, D_)
			along(r, "cabinet", "sL", 1, D - 1, .95); put(r, "altar", .6, D / 2, F); lights(r); acs(r); curtains(r)
		"dance":
			along(r, "mirror", "s0", .6, D - .6, 1.92, .1); along(r, "locker_tall", "sL", 1.8, D - 1, 1.25); put(r, "mannequin_khon", W - 1.3, 1.2 if W < 12 else 2.4, B); put(r, "mannequin_khon", W - 1.3, D - .9, B); lights(r); acs(r); curtains(r); putw(r, "speaker", "s0", .4, .1, 2.8)
		"art":
			symbols(r)
			for i in int((W - 2.4) / 1.7):
				for j in int((D - 2.4) / 1.9): put(r, "easel", 2.2 + i * 1.7, 2.0 + j * 1.9, B if j % 2 else F); put(r, "stool", 2.2 + i * 1.7 + (-.8 if j % 2 else .8), 2.0 + j * 1.9, F)
			along(r, "shelf", "sL", 1.0, D - .5, 1.25); put(r, "kitchen", 1.3, D - .6, D_); wallpic(r, "s0", D / 2, 1.6, 4, 1, "bb_a"); lights(r); acs(r); curtains(r)
		"home": # คหกรรม
			symbols(r)
			for i in int((W - 3) / 2.6):
				for j in int((D - 2.6) / 2.3): put(r, "kitchen" if j % 2 == 0 else "worktable", 2.6 + i * 2.6, 2.2 + j * 2.3, D_ if j % 2 == 0 else U)
			along(r, "sewing", "bD", 1.0, W - 1.0, 1.5); along(r, "cabinet", "sL", 1.6, D - 1, .95); wallpic(r, "s0", D / 2, 1.6, 4, 1, "bb_b"); lights(r); acs(r); curtains(r)
		"coop": # สหกรณ์
			put(r, "counter", 1.6, D - 2.0, F); put(r, "vending", W - .7, 1.9, B); put(r, "vending", W - .7, 3.0, B); wallpic(r, "s0", D / 2, 1.9, 2.4, 1.2, "menu")
			for i in int((W - 4) / 1.9):
				for j in int((D - 2.4) / 1.9): put(r, "shelf_lib", 3.6 + i * 1.9, 2.4 + j * 1.9, U)
			lights(r); acs(r); curtains(r)
		"guidance", "teacher", "office":
			symbols(r, 2.8) if r.type != "teacher" else null
			office_set(r, 1.4, W - 1.2, 1.9, D - .6); along(r, "cabinet", "sL", 1.0, D - .6, .95); put(r, "plant", .6, D - .6, F); put(r, "cooler", .45, 1.6, F)
			wallpic(r, "s0", D / 2, 1.75, minf(3.6, D * .6), .9, "bb_d"); putw(r, "clock", "s0", D - 1.0, .1, 2.5); lights(r); acs(r, 1); curtains(r)
		"nurse": # ห้องพยาบาล
			for i in int((W - 2.0) / 1.9): put(r, "bed", 1.5 + i * 1.9, D - 1.3, D_); put(r, "screen_med", 2.45 + i * 1.9, D - 1.3, F)
			put(r, "odesk", W / 2, 2.6, U); put(r, "ochair", W / 2, 1.95, U); along(r, "chemshelf", "sL", 1.2, D - 2.8, 1.25); put(r, "cooler", .45, 2.0, F); wallpic(r, "s0", D / 2, 1.7, 2.4, .6, "bb_b"); lights(r); acs(r, 1); curtains(r)
		"scout":
			symbols(r); put(r, "flags", .7, D / 2, F); along(r, "cabinet", "sL", 1, D - 1, .95)
			for i in int((W - 3) / 2.2):
				for j in int((D - 2.6) / 1.9): put(r, "worktable", 2.8 + i * 2.2, 2.3 + j * 1.9, U); put(r, "stool", 2.4 + i * 2.2, 3.0 + j * 1.9, U); put(r, "stool", 3.2 + i * 2.2, 3.0 + j * 1.9, U)
			lights(r); curtains(r)
		"robot": # หุ่นยนต์ / STEM / Maker
			front(r, "scr_sci", "chalk_b")
			for i in int((W - 3.6) / 2.4):
				for j in int((D - 2.4) / 2.2):
					var s := 3.8 + i * 2.4; var b := 2.1 + j * 2.2; put(r, "worktable", s, b, U); put(r, "robot", s - .4, b, U, .78); put(r, "robot", s + .45, b, F, .78)
					for x in [-.5, .5]: put(r, "stool", s + x, b + .75, D_); put(r, "stool", s + x, b - .75, U)
			along(r, "printer3d", "sL", 2, D - 1, 1.0, .5); along(r, "shelf", "bD", W - 4.2, W - .4, 1.25) if W > 12 else null; lights(r); acs(r); curtains(r)
		"av", "lecture": # ห้องบรรยาย/โสตทัศนศึกษา
			front(r, "scr_math", "chalk_a"); put(r, "podium", 1.6, 2.2, F); var nb := int((D - 2.6) / .58)
			for i in int((W - 4.6) / 1.05):
				for j in nb:
					var b := (D - nb * .58) / 2 + (j + .5) * .58
					if absf(b - D / 2) > .62: put(r, "theater", 4.2 + i * 1.05, b, B)
			lights(r); acs(r, 3); curtains(r)
		"assembly": # หอประชุม: เวที + เก้าอี้
			var n3 := r.dir(F); var yw := atan2(n3.x, n3.y); r.mb.box("woodfloor", r.p3(1.9, D / 2, .3), Vector3(D - .3, .6, 3.6), yw); r.col.box(r.p3(1.9, D / 2, .3), Vector3(D - .3, .6, 3.6), yw)
			for e in [[1.2, .2], [D - 1.2, .2]]: r.mb.box("woodfloor", r.p3(3.95, e[0], .15), Vector3(1.6, .3, .6), yw); r.col.box(r.p3(3.95, e[0], .15), Vector3(1.6, .3, .6), yw)
			wallpic(r, "s0", D / 2, 2.0, 5.2, 2.5, "stage", "screen", .2, "dark"); put(r, "podium", 2.6, 2.2, F, .6); put(r, "flags", .9, D - 1.6, F, .6); put(r, "altar", .8, 1.4, F, .6)
			for e in [.8, D - .8]: r.items.get_or_add("stagecurtain", []).append(Transform3D(Basis(Vector3.UP, yw) * Basis.from_scale(Vector3(1.2, r.H - .6, 1)), r.p3(.35, e, .6)))
			var nb := int((D - 2.4) / .58)
			for i in int((W - 6.8) / 1.0):
				for j in nb:
					var b := (D - nb * .58) / 2 + (j + .5) * .58
					if absf(b - D / 2) > .7: put(r, "theater", 6.0 + i * 1.0, b, B)
			lights(r, 3.4); acs(r, 3); curtains(r)
		"museum": # หอเกียรติยศ
			symbols(r); along(r, "trophy", "s0", .6, D - .6, 1.85); along(r, "trophy", "sL", .6, D - .6, 1.85); put(r, "flags", W / 2, D - .8, D_)
			for i in int((W - 5) / 2.6): put(r, "trophy", 3.5 + i * 2.6, D / 2 + .6, U)
			put(r, "sofa", W / 2 - 1.2, D - 2.6, D_); put(r, "sofa", W / 2 + 1.2, D - 2.6, D_); lights(r); acs(r); curtains(r)
		"director": # ห้องผู้อำนวยการ
			symbols(r, 2.75); put(r, "tdesk", 1.9, D / 2 + .5, F); put(r, "ochair", 1.0, D / 2 + .5, F); put(r, "flags", .5, D - 1.0, F); put(r, "sofa", W - 1.0, D - 2.2, B); put(r, "sofa1", W - 2.6, D - .8, D_); put(r, "coffee", W - 2.5, D - 2.2, F); put(r, "trophy", W - 1.4, .5, U) ; along(r, "shelf", "s0", .5, 2.2, 1.25); put(r, "plant", W - .6, D - .6, B); lights(r); acs(r, 1); curtains(r)
		"meeting":
			wallpic(r, "s0", D / 2, 1.7, 2.2, 1.24, "scr_eng", "screen", .17, "dark"); symbols(r, 2.75); var m := maxi(1, int((W - 2.4) / 5.4))
			for i in m:
				var s := 1.6 + (i + .5) * (W - 2.4) / m; put(r, "ctable", s, D / 2 + .3, U)
				for k in 5: put(r, "ochair", s - 1.8 + k * .9, D / 2 + 1.5, D_); put(r, "ochair", s - 1.8 + k * .9, D / 2 - .9, U)
			put(r, "plant", .6, D - .6, F); put(r, "plant", W - .6, D - .6, B); lights(r); acs(r, 1); curtains(r)
		"buddha": # ห้องจริยธรรม
			put(r, "altar", .7, D / 2, F); symbols(r, 2.9)
			for i in int((W - 3.4) / .95):
				for j in int((D - 2.4) / .9): put(r, "cushion", 2.8 + i * .95, 1.8 + j * .9, B)
			along(r, "shelf", "sL", 1.0, D - .6, 1.25); lights(r); acs(r); curtains(r)
		"library":
			put(r, "counter", 2.0, 2.6, F) if W > 12 else null; along(r, "shelf", "s0", 4.2 if W > 12 else .8, D - .4, 1.22); along(r, "shelf", "sL", .8, D - .4, 1.22); wallpic(r, "s0", 2.2, 2.3, 1.2, 1.2, "read")
			for i in int((W * .5 - 1.6) / 1.5):
				for j in int((D - 3.0) / 2.05): put(r, "shelf_lib", W * .5 + .8 + i * 1.5, 2.6 + j * 2.05, F)
			for i in maxi(1, int((W * .5 - 3.0) / 2.6)):
				for j in int((D - 3.4) / 2.2):
					var s := 3.6 + i * 2.6; var b := 3.9 + j * 2.2
					if s > W * .5 - .6: continue
					put(r, "table4", s, b, U)
					for x in [-.4, .4]: put(r, "chair", s + x, b + .65, D_); put(r, "chair", s + x, b - .65, U)
			lights(r); acs(r, 3); curtains(r); put(r, "beanbag", 1.6, D - 1.2, F); put(r, "beanbag", 2.6, D - 1.0, F)
		"lounge": # Co-working
			for i in int((W - 1.6) / 2.7):
				for j in int((D - 2.6) / 2.7):
					var s := 1.9 + i * 2.7; var b := 2.8 + j * 2.7
					if (i + j) % 3 == 2: put(r, "beanbag", s, b); put(r, "beanbag", s + .9, b + .3)
					else:
						put(r, "roundtable", s, b)
						for a in 4: var v := Vector2.from_angle(a * PI / 2); put(r, "bluechair", s + v.x * .85, b + v.y * .85, -v)
			along(r, "sofa", "bD", 1, W - 1, 2.0); put(r, "vending", W - .7, 2.2, B); put(r, "plant", .6, D - .6); wallpic(r, "s0", D / 2, 1.8, 4, 1, "bb_d"); lights(r); acs(r); curtains(r)
		"canteen":
			along(r, "stall", "sL", .8, D - .6, 3.05, 1.5) if W > 12 else null; along(r, "stall", "bD", 1.0, W - 4.5, 3.05, 1.4) if W > 15 else null
			for i in int((W - 5.5) / 2.35):
				for j in int((D - 4.2) / 2.05): put(r, "mess", 1.8 + i * 2.35, 2.5 + j * 2.05, U)
			put(r, "cooler", .45, 2.2, F); put(r, "bin", .5, 3.4, F); wallpic(r, "s0", D / 2, 2.2, 2.4, 1.2, "wcsign"); lights(r, 3.6); curtains(r)
			for i in 3: put(r, "fan", W * (.2 + .25 * i), D * .45, F, r.H, false)
		"wcm", "wcf":
			var n_ := int((D - 2.2) / 1.05); var sw := minf(1.45, W * .45); var ss := W - sw # แถวห้องน้ำ
			for i in n_ + 1:
				var b := D - .1 - i * 1.05; var c := r.p3(ss + sw / 2, b, 1.05); var v := r.dir(F); r.mb.box("fab_navy" if r.type == "wcm" else "pink", c, Vector3(sw - .1, 1.9, .03), atan2(v.x, v.y) + PI / 2); r.col.box(c, Vector3(sw - .1, 1.9, .04), atan2(v.x, v.y) + PI / 2)
				if i < n_:
					put(r, "toilet", W - .5, b - .52, B); var q := r.p3(ss + .02, b - .88, 1.05); r.mb.box("white", q, Vector3(.38, 1.9, .03), atan2(v.x, v.y)); 
					var dd := r.dir(Vector2(.55, -.8).normalized()); r.mb.box("white", r.p3(ss + .28, b - .28, 1.05), Vector3(.62, 1.9, .025), atan2(v.x, v.y) + .95)
			if r.type == "wcm":
				for i in maxi(1, int((D - 4.2) / .8)): putw(r, "urinal", "s0", 3.6 + i * .8, .22)
			for i in 2: putw(r, "sink", "s0", 1.5 + i * .85, .37)
			lights(r, 2.6)
		"shower":
			for i in int((D - 2.2) / 1.2): var b := 2.0 + i * 1.2; var v := r.dir(F); r.mb.box("blue", r.p3(W - .7, b, 1.05), Vector3(1.2, 1.9, .03), atan2(v.x, v.y) + PI / 2); r.mb.bar("steel", r.p3(W - .12, b + .6, 2.1), r.p3(W - .5, b + .6, 2.15), .03); r.mb.cyl("steel", r.p3(W - .5, b + .6, 2.08), .09, .03)
			along(r, "locker_tall", "s0", 1.6, D - .5, 1.25); for i in 2: put(r, "bench", W * .45, D * (.45 + .3 * i), F)
			lights(r, 2.6)

		"fit": # ฟิตเนส
			along(r, "treadmill", "bD", .8, W - .8, 1.3, 1.4); along(r, "mirror", "s0", 1, D - 2.6, 1.95, .1); along(r, "weights", "sL", 1.4, D - 2.6, 1.9, .5)
			for i in int((W - 4) / 1.5): put(r, "bike", 2.4 + i * 1.5, D * .45, D_)
			lights(r); acs(r); curtains(r)
		"pingpong":
			for i in int((W - 1.6) / 4.2):
				for j in maxi(1, int((D - 2.0) / 3.4)): put(r, "pingpong", 2.6 + i * 4.2, 2.6 + j * 3.4, U)
			put(r, "bench", 1.4, D - .6, D_); put(r, "cabinet", W - .6, D - .5, B); lights(r); curtains(r)
		"martial": # เทควันโด/ยูโด
			for i in int((W - 1.6) / 2): for j in int((D - 1.6) / 1): put(r, "mat" if (i + j) % 2 else "mat_red", 1.8 + i * 2.0, 1.5 + j * 1.0, U)
			put(r, "bag", W - 1.0, D - 1.1); put(r, "bag", W - 2.0, D - 1.1); along(r, "mirror", "s0", .8, D - .6, 1.95, .1); wallpic(r, "sL", D / 2, 1.9, 1.6, 1.6, "sport"); lights(r); curtains(r)
		"sportstore":
			along(r, "ballrack", "bD", .6, W - .6, 1.6); along(r, "shelf", "sL", 1.0, D - .8, 1.25); along(r, "cabinet", "s0", 1.0, D - .8, .95); put(r, "mat", W / 2, D / 2, U); lights(r)
		"locker":
			along(r, "locker_tall", "s0", .8, D - .4, 1.25); along(r, "locker_tall", "sL", .8, D - .4, 1.25); put(r, "bench", W / 2, D / 2, F); put(r, "bench", W / 2, D / 2 + 1.9 if D > 6.5 else D / 2, F); lights(r)
		"studio":
			wallpic(r, "s0", D / 2, 1.7, 4.4, 2.2, "stage", "atlas", .15, "dark"); put(r, "tdesk", 2.0, D / 2, F); put(r, "ochair", 1.2, D / 2, F); put(r, "mstand", 4.2, D / 2, B); put(r, "mstand", 4.2, D / 2 + 1.2, B); put(r, "rack", W - .6, D - .8, B); put(r, "pcdesk", W - 1.4, D / 2, F); put(r, "ochair", W - .7, D / 2, B); along(r, "speaker", "sL", 2, D - 2, 1.6, .1); lights(r); acs(r, 1); curtains(r)
		"store":
			along(r, "shelf", "s0", .4, D - .4, 1.22); along(r, "cabinet", "sL", .4, D - .4, .95); lights(r)
		"lobby":
			put(r, "counter", 2.0, D * .5, F) if W > 9 else null; put(r, "flags", W - 1.0, D * .55, B) if W > 9 else null; put(r, "sofa", W - 1.0, D * .3, B) if W > 9 else null; put(r, "plant", .6, D - .7, F); put(r, "plant", W - .6, D - .7, B); lights(r, 3.6)
		"kite": # ห้องมุมอาคาร (ผนังเฉียง)
			put(r, "roundtable", W / 2, 5.2)
			for a in 4: var v := Vector2.from_angle(a * PI / 2 + PI / 4); put(r, "bluechair", W / 2 + v.x * .9, 5.2 + v.y * .9, -v)
			put(r, "shelf_low", W / 2 - 1.9, 8.0, Vector2(.5, -.86)); put(r, "shelf_low", W / 2 + 1.9, 8.0, Vector2(-.5, -.86)); put(r, "plant", W / 2, 9.0, D_); put(r, "lamp", W / 2, 3.2, F, r.H, false); put(r, "lamp", W / 2, 6.4, F, r.H, false)
		"guard": # ป้อมยาม
			put(r, "odesk", W / 2, D - .9, U); put(r, "ochair", W / 2, D - 1.6, U); put(r, "cabinet", .6, D - 1.4, F); put(r, "ac", W / 2, D - .1, D_, r.H - .35); lights(r)
		"stairlobby":
			put(r, "extinguisher", .25, 1.0, F)
		_: lights(r)
