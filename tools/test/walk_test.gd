extends SceneTree
## ทดสอบว่าเดินจากหน้าประตูโรงเรียนเข้าได้ทุกห้องจริง ด้วยแคปซูลผู้เล่นและคอลลิชันจริง (ไม่วาร์ป)
## godot --headless --path . -s tools/test/walk_test.gd
const C := 0.3
const H := 1.7
func _initialize() -> void:
	var m: Node = load("res://map/school.tscn").instantiate(); root.add_child(m); await physics_frame; await physics_frame
	var rooms: Array = JSON.parse_string(FileAccess.get_file_as_string("res://map/rooms.json")); var sp: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var cap := CapsuleShape3D.new(); cap.radius = .25; cap.height = H - .46; var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; var ray := PhysicsRayQueryParameters3D.new(); ray.hit_back_faces = true
	var fast := "--fast" in OS.get_cmdline_user_args(); var seen := {}; var cur := [Vector3(5, 0.02, 100)]; seen[Vector3i(roundi(5 / C), 0, roundi(100 / C))] = true; var t0 := Time.get_ticks_msec(); var need := {}
	for r in rooms: need[r.id] = false
	var grid := {}
	for r in rooms: grid.get_or_add(Vector2i(int(floor(r.p[0] / 4)), int(floor(r.p[2] / 4))), []).append(r); grid.get_or_add(Vector2i(int(floor(r.c[0] / 4)), int(floor(r.c[2] / 4))), []).append(r)
	var inner := {}; var i := 0; var left: int = rooms.size()
	while i < cur.size():
		var p: Vector3 = cur[i]; i += 1
		for d in [Vector3(C, 0, 0), Vector3(-C, 0, 0), Vector3(0, 0, C), Vector3(0, 0, -C)]:
			var n: Vector3 = p + d
			if n.x < -112 or n.x > 293 or n.z < -109 or n.z > 112: continue
			ray.from = n + Vector3(0, .5, 0); ray.to = n - Vector3(0, .6, 0); var h := sp.intersect_ray(ray)
			if h.is_empty(): continue
			n.y = h.position.y; var k := Vector3i(roundi(n.x / C), roundi(n.y / .5), roundi(n.z / C))
			if seen.has(k): continue
			q.transform = Transform3D(Basis(), n + Vector3(0, .46 + cap.height / 2, 0))
			if not sp.intersect_shape(q, 1).is_empty(): continue
			seen[k] = true; cur.append(n)
			for r in grid.get(Vector2i(int(floor(n.x / 4)), int(floor(n.z / 4))), []):
				if absf(r.p[1] - .1 - n.y) > .6: continue
				if Vector2(r.p[0] - n.x, r.p[2] - n.z).length() < .5 and not need[r.id]: need[r.id] = true; left -= 1
				if Vector2(r.c[0] - n.x, r.c[2] - n.z).length() < 1.6: inner[r.id] = true
	var bad := []; var shallow := []
	for r in rooms:
		if not need[r.id]: bad.append(r.id + " " + r.name)
		elif not inner.has(r.id): shallow.append(r.id + " " + r.name)
	print("จุดที่เดินถึง: ", cur.size(), "  เวลา ", Time.get_ticks_msec() - t0, " ms"); print("เข้าได้ ", rooms.size() - bad.size(), "/", rooms.size(), " ห้อง"); print("เข้าไม่ได้: ", bad); print("เข้าประตูได้แต่ไปไม่ถึงกลางห้อง: ", shallow); quit(1 if bad.size() else 0)
