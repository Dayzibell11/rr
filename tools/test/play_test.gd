extends SceneTree
## ทดสอบผู้เล่นตัวจริง (player.gd + doors.gd): ออกจากหน้าประตูโรงเรียน วิ่งตามทางไปถึงห้องปลายทางด้วยจอยสติ๊กจำลอง
## godot --headless --fixed-fps 60 --path . -s tools/test/play_test.gd -- 1401 9201
## ใส่ from=5203 เพื่อเริ่มจากห้องนั้น และ floor=2 เพื่อห้ามลงไปชั้นอื่น (ใช้ตรวจสะพานเชื่อม)
const C := 0.3
func _initialize() -> void:
	var m: Node = load("res://main.tscn").instantiate(); root.add_child(m); await physics_frame; await physics_frame
	var rooms: Array = JSON.parse_string(FileAccess.get_file_as_string("res://map/rooms.json")); var sp: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state; var pl: CharacterBody3D = m.get_node("Player"); var doors: Node = m.get_node("Doors")
	var goals := {}
	for r in rooms: if r.id in OS.get_cmdline_user_args(): goals[r.id] = r
	pl.warp(Vector3(-60, 200, 300), 0); pl.set_physics_process(false); await physics_frame
	var cap := CapsuleShape3D.new(); cap.radius = .32; cap.height = 1.24; var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; var ray := PhysicsRayQueryParameters3D.new(); ray.hit_back_faces = true
	var start := Vector3(5, .02, 100); var fl := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("floor="): fl = int(a.trim_prefix("floor="))
		if a.begins_with("from="):
			for r in rooms: if r.id == a.trim_prefix("from="): start = Vector3(r.p[0], r.p[1] - .1, r.p[2])
	var cur := [start]; var par := [-1]; var seen := {}; var found := {}; var i := 0
	while i < cur.size() and found.size() < goals.size():
		var p: Vector3 = cur[i]
		for d in [Vector3(C, 0, 0), Vector3(-C, 0, 0), Vector3(0, 0, C), Vector3(0, 0, -C), Vector3(C, 0, C), Vector3(-C, 0, C), Vector3(C, 0, -C), Vector3(-C, 0, -C)]:
			var n: Vector3 = p + d
			ray.from = n + Vector3(0, .5, 0); ray.to = n - Vector3(0, .6, 0); var h := sp.intersect_ray(ray)
			if h.is_empty(): continue
			n.y = h.position.y
			if fl and absf(n.y - .15 - (fl - 1) * 3.9) > .5: continue
			var k := Vector3i(roundi(n.x / C), roundi(n.y / .5), roundi(n.z / C))
			if seen.has(k): continue
			q.transform = Transform3D(Basis(), n + Vector3(0, .46 + .62, 0))
			if not sp.intersect_shape(q, 1).is_empty(): continue
			seen[k] = true; cur.append(n); par.append(i)
			for g in goals.values():
				if not found.has(g.id) and absf(g.p[1] - .1 - n.y) < .6 and Vector2(g.p[0] - n.x, g.p[2] - n.z).length() < .45: found[g.id] = cur.size() - 1
		i += 1
	var ok := 0
	pl.set_physics_process(true); pl.running = true
	for id in goals:
		if not found.has(id): print(id, " ไม่พบทาง"); continue
		var path := []; var j: int = found[id]
		while j >= 0: path.push_front(cur[j]); j = par[j]
		pl.warp(start + Vector3.UP * .1, 0); var at := 0; var low := 99.0; var ticks := 0; var still := 0; var opened := {}
		while at < path.size() - 1 and ticks < 9000 and still < 240:
			var p := pl.global_position; var o := at
			for s in range(at, mini(at + 12, path.size())): if Vector2(path[s].x - p.x, path[s].z - p.z).length() < .4 and absf(path[s].y - p.y) < .6: at = s
			still = 0 if at > o else still + 1
			var t: Vector3 = path[mini(at + 2, path.size() - 1)]; var v := Vector2(t.x - p.x, t.z - p.z); pl.rotation.y = lerp_angle(pl.rotation.y, atan2(-v.x, -v.y), .25); pl.stick = v.normalized().rotated(pl.rotation.y) * (1.0 if v.length() > .3 else .5)
			await physics_frame; ticks += 1; low = minf(low, pl.global_position.y)
			for d in doors._d: if d[4] > .9: opened[d[0]] = 1
		pl.stick = Vector2.ZERO; var good := at >= path.size() - 1; ok += int(good)
		print("%s %s: %s  ระยะ %.0f ม. เวลา %.0f วิ ความสูงปลายทาง %.1f ม. ต่ำสุดระหว่างทาง %.1f ม. ประตูที่เปิดเอง %d บาน%s" % [id, goals[id].name, "ถึง" if good else "ติด", path.size() * C * 1.2, ticks / 60.0, pl.global_position.y, low, opened.size(), "" if good else " ที่ " + str(pl.global_position)])
	print("ผ่าน ", ok, "/", goals.size()); quit(0 if ok == goals.size() else 1)
