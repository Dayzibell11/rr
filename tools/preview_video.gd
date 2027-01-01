extends SceneTree
## เรนเดอร์เฟรมวิดีโอพาชมโรงเรียน: godot --path . --fixed-fps 24 --resolution 1280x720 -s tools/preview_video.gd -- โฟลเดอร์ ช็อต [ทุกกี่เฟรม]
## แล้วรวมด้วย ffmpeg -framerate 24 -pattern_type glob -i 'โฟลเดอร์/*.jpg' -pix_fmt yuv420p preview.mp4
const FPS := 24
## [คำบรรยาย, วินาที, จุดกล้อง, จุดมอง, ระยะเงา]
const SHOTS := [
	["โรงเรียนรุ่งเรืองรัตน์วิทยา", 6.0, [[-150, 70, 150], [-75, 62, 165], [5, 48, 150]], [[20, 0, 0], [15, 0, 5], [5, 2, 20]], 320],
	["ทางเข้า และอาคารอำนวยการ", 4.5, [[6, 2.2, 108], [6, 2.2, 92], [9, 2.4, 78]], [[0, 5, 70], [0, 5, 60], [0, 6, 55]], 110],
	["ห้องเรียน", 4.0, [[0, 0, 0]], [], 60, "1204", -.35, .5],
	["ห้องปฏิบัติการเคมี", 3.5, [[0, 0, 0]], [], 60, "6205", -.3, .35],
	["ห้องคอมพิวเตอร์", 3.5, [[0, 0, 0]], [], 60, "2103", -.3, .35],
	["สะพานเชื่อมหลังคากระจก ชั้น 2", 7.0, [[25.4, 5.7, -50], [25.4, 5.7, -43.5], [25.8, 5.7, -39.2], [34.5, 5.7, -29.5], [42.4, 5.7, -21.2]], [[25.4, 5.5, -40], [26.5, 5.5, -36], [33, 5.4, -30], [44, 5.4, -19], [60, 5.4, -18]], 80],
	["หอสมุดกลาง", 3.5, [[0, 0, 0]], [], 60, "7104", -.3, .35],
	["ห้องดนตรีไทย", 3.0, [[0, 0, 0]], [], 60, "1106", -.25, .3],
	["โรงอาหาร", 3.0, [[0, 0, 0]], [], 60, "6108", -.25, .3],
	["โรงยิมเนเซียม", 4.5, [[223, 3.4, 55], [228, 2.9, 56], [234, 2.4, 57]], [[245, 2, 70], [250, 2, 70], [256, 3, 68]], 90],
	["สนามกีฬา และสระว่ายน้ำ", 5.0, [[120, 14, 75], [150, 20, 60], [182, 17, 36]], [[140, 0, 0], [180, 0, 0], [212, 0, -15]], 220],
	["เข้าได้ทุกห้อง 369 ห้อง", 5.0, [[30, 30, 60], [0, 62, 120], [-40, 95, 170]], [[0, 2, 0], [15, 0, 0], [45, 0, 0]], 380],
]
func at(a: Array, u: float) -> Vector3:
	var v := []; for q in a: v.append(Vector3(q[0], q[1], q[2]))
	if v.size() == 1: return v[0]
	var x := u * (v.size() - 1); var i := mini(int(x), v.size() - 2); var t := x - i
	return (v[i] as Vector3).cubic_interpolate(v[i + 1], v[maxi(i - 1, 0)], v[mini(i + 2, v.size() - 1)], t)
## ส่งตำแหน่งกล้องทุกเฟรมและประตูที่เปิดตามทางให้ tools/prerender.py (Blender Cycles)
func dump(path: String) -> void:
	var m: Node = load("res://main.tscn").instantiate(); var out := []; var rooms: Array = JSON.parse_string(FileAccess.get_file_as_string("res://map/rooms.json")); var seen := {}; var doors := []; var c := Node3D.new(); root.add_child(c); root.add_child(m)
	for s in SHOTS:
		var n := int(s[1] * FPS); var F := []; var rp := Vector3.ZERO; var ry := 0.0
		if s.size() > 5: for r in rooms: if r.id == s[5]: rp = Vector3(r.p[0], r.p[1] + 1.5, r.p[2]); ry = r.y
		for f in n:
			pose(c, s, float(f) / (n - 1), rp, ry); var t := c.transform; F.append([t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z])
			for d: Node3D in get_nodes_in_group("doors"):
				var q: Vector3 = d.get_meta("center")
				if not seen.has(d) and absf(q.y - t.origin.y) < 2.5 and Vector2(q.x - t.origin.x, q.z - t.origin.z).length() < 2.5: seen[d] = 1; var o := d.global_position; doors.append([o.x, o.y, o.z, d.get_meta("open")])
		out.append({"name": s[0], "frames": F})
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify({"fps": FPS, "fov": 68, "shots": out, "doors": doors})); print("กล้อง ", out.size(), " ช็อต  ประตู ", doors.size()); quit()
func pose(cam: Node3D, s: Array, u: float, rp: Vector3, ry: float) -> void:
	if s.size() > 5: var e := smoothstep(-.15, 1.15, u); cam.rotation = Vector3(-.1, ry + lerpf(s[6], s[7], e), 0); cam.position = rp - cam.basis.z * (.5 * e) * Vector3(1, 0, 1)
	else: var e := smoothstep(-.3, 1.3, u); e = (e - smoothstep(-.3, 1.3, 0)) / (smoothstep(-.3, 1.3, 1) - smoothstep(-.3, 1.3, 0)); cam.position = at(s[2], e); cam.look_at(at(s[3], e))
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a[1] == "cams": await process_frame; dump(a[0]); return
	var si := int(a[1]); var s: Array = SHOTS[si]; var skip := int(a[2]) if a.size() > 2 else 1
	var m: Node = load("res://main.tscn").instantiate(); root.add_child(m); var pl: Node3D = m.get_node("Player"); pl.set_physics_process(false); m.get_node("UI").visible = false
	var cam := Camera3D.new(); cam.far = 1500; cam.near = .1; cam.fov = 68; root.add_child(cam); m.get_node("Sun").directional_shadow_max_distance = s[4]; m.get_node("Sun").directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; root.msaa_3d = Viewport.MSAA_2X; root.scaling_3d_scale = 1.0
	var cl := CanvasLayer.new(); root.add_child(cl); var l := Label.new(); l.text = s[0]; l.add_theme_font_override("font", load("res://fonts/Kanit-SemiBold.ttf")); l.add_theme_font_size_override("font_size", 40); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .7)); l.add_theme_constant_override("outline_size", 10); l.position = Vector2(48, 628); cl.add_child(l)
	var black := ColorRect.new(); black.color = Color.BLACK; black.set_anchors_preset(Control.PRESET_FULL_RECT); cl.add_child(black)
	var rp := Vector3.ZERO; var ry := 0.0
	if s.size() > 5: for r in JSON.parse_string(FileAccess.get_file_as_string("res://map/rooms.json")): if r.id == s[5]: rp = Vector3(r.p[0], r.p[1] + 1.5, r.p[2]); ry = r.y
	RenderingServer.render_loop_enabled = false; var n := int(s[1] * FPS); var t0 := Time.get_ticks_msec(); var done := 0
	for f in range(-8, n):
		var u := clampf(float(f) / (n - 1), 0, 1)
		pose(cam, s, u, rp, ry)
		cam.near = clampf((cam.position.y - 6.0) * .04, .1, 1.0); cam.current = true; pl.global_position = cam.position - Vector3(0, 1.58, 0); black.color.a = clampf(maxf(1 - f / 7.0, 1 - (n - 1 - f) / 7.0), 0, 1)
		await process_frame
		if (f < 0 and f != -1) or f % skip: continue
		RenderingServer.force_draw(false)
		if f < 0: continue
		root.get_texture().get_image().save_jpg("%s/s%02d_%04d.jpg" % [a[0], si, f], .93); done += 1
	print("ช็อต ", si, " ", done, " เฟรม ", Time.get_ticks_msec() - t0, " ms"); quit()
