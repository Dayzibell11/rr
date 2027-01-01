extends SceneTree
## ถ่ายภาพตรวจงาน: godot --path . -s tools/test/shots.gd -- ไฟล์.json โฟลเดอร์ปลายทาง
## json: [{n, p:[x,y,z], t:[x,y,z], fov, ortho, ui}] หรือ {n, room:"1201"}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var list: Array = JSON.parse_string(FileAccess.get_file_as_string(a[0])); var m: Node = load("res://main.tscn").instantiate(); root.add_child(m)
	var pl: Node3D = m.get_node("Player"); pl.set_physics_process(false); var cam := Camera3D.new(); cam.far = 1500; root.add_child(cam); var rooms: Array = JSON.parse_string(FileAccess.get_file_as_string("res://map/rooms.json")); var env: Environment = m.get_node("WorldEnvironment").environment
	await process_frame
	for s in list:
		m.get_node("UI").visible = s.has("ui"); cam.fov = s.get("fov", 72); cam.near = s.get("near", .1)
		if s.has("ortho"): cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = s.ortho; env.fog_enabled = false; m.get_node("Sun").directional_shadow_max_distance = 700
		else: cam.projection = Camera3D.PROJECTION_PERSPECTIVE; env.fog_enabled = true
		m.get_node("Sun").directional_shadow_max_distance = s.get("sd", 90)
		if s.has("room"):
			for r in rooms: if r.id == s.room: pl.warp(Vector3(r.p[0], r.p[1], r.p[2]), r.y); cam.current = false; cam.global_position = Vector3(r.p[0], r.p[1] + 1.55, r.p[2]); cam.rotation = Vector3(s.get("pitch", -.08), r.y + s.get("dy", 0.0), 0)
		else:
			cam.global_position = Vector3(s.p[0], s.p[1], s.p[2]); var t := Vector3(s.t[0], s.t[1], s.t[2]); cam.look_at(t, Vector3.FORWARD if s.has("ortho") else Vector3.UP); pl.global_position = cam.global_position - Vector3(0, 1.58, 0)
		cam.current = true
		for k in s.get("wait", 4): await process_frame
		RenderingServer.force_draw(); var im := root.get_texture().get_image(); im.save_png("%s/%s.png" % [a[1], s.n]); print(s.n, " draw=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tri=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
