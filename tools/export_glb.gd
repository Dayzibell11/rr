extends SceneTree
## ส่งออกแผนที่ทั้งโรงเรียนเป็น blender/school.glb โดยใช้ mesh ร่วมกัน (ไม่รวมคอลลิชัน ไฟในห้อง และแผ่นกระจกสำหรับมองไกล)
## godot --path . -s tools/export_glb.gd     (ห้ามใส่ --headless เพราะโหมดนั้นไม่เก็บตำแหน่งของ MultiMesh)
var g := {"asset": {"version": "2.0", "generator": "export_glb.gd"}, "scene": 0, "scenes": [{"name": "School", "nodes": [0]}], "nodes": [], "meshes": [], "materials": [], "textures": [], "images": [], "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}], "accessors": [], "bufferViews": [], "buffers": [], "extensionsUsed": ["KHR_texture_transform", "EXT_texture_webp"], "extensionsRequired": ["EXT_texture_webp"]}
var out: FileAccess; var pos := 0; var mats := {}; var tx := {}; var ms := {}; var n_inst := 0

func view(b: PackedByteArray, target := 0) -> int:
	var v := {"buffer": 0, "byteOffset": pos, "byteLength": b.size()}
	if target: v["target"] = target
	while b.size() % 4: b.append(0)
	out.store_buffer(b); pos += b.size(); g.bufferViews.append(v); return g.bufferViews.size() - 1

func acc(b: PackedByteArray, n: int, ct: int, ty: String, target: int, box: Variant = null) -> int:
	var a := {"bufferView": view(b, target), "componentType": ct, "count": n, "type": ty}
	if box != null: var e: Vector3 = box.end; a["min"] = [box.position.x, box.position.y, box.position.z]; a["max"] = [e.x, e.y, e.z]
	g.accessors.append(a); return g.accessors.size() - 1

func tex(t: Texture2D) -> int:
	var p := t.resource_path
	if not tx.has(p): g.images.append({"name": p.get_file().get_basename(), "mimeType": "image/webp", "bufferView": view(FileAccess.get_file_as_bytes(p))}); g.textures.append({"sampler": 0, "extensions": {"EXT_texture_webp": {"source": g.images.size() - 1}}}); tx[p] = g.textures.size() - 1
	return tx[p]

func lin(c: Color) -> Array: var l := c.srgb_to_linear(); return [l.r, l.g, l.b, c.a]

func mat(m: Material) -> int:
	if mats.has(m): return mats[m]
	var r := {"name": m.resource_path.get_file().get_basename() if m.resource_path.begins_with("res://materials") else m.resource_name, "pbrMetallicRoughness": {}}; var b: Dictionary = r.pbrMetallicRoughness
	if m is StandardMaterial3D:
		b["baseColorFactor"] = lin(m.albedo_color); b["roughnessFactor"] = m.roughness; b["metallicFactor"] = m.metallic; var tt := {"KHR_texture_transform": {"scale": [m.uv1_scale.x, m.uv1_scale.y]}}
		if m.albedo_texture and m.albedo_texture.resource_path.ends_with(".webp"): b["baseColorTexture"] = {"index": tex(m.albedo_texture), "extensions": tt}
		if m.normal_enabled and m.normal_texture: r["normalTexture"] = {"index": tex(m.normal_texture), "scale": m.normal_scale, "extensions": tt}
		if m.emission_enabled:
			var e := lin(m.emission); r["emissiveFactor"] = [e[0], e[1], e[2]] if m.emission_texture == null else [1, 1, 1]
			if m.emission_texture: r["emissiveTexture"] = {"index": tex(m.emission_texture), "extensions": tt}
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR: r["alphaMode"] = "MASK"; r["alphaCutoff"] = m.alpha_scissor_threshold
		elif m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: r["alphaMode"] = "BLEND"
		r["doubleSided"] = m.cull_mode == BaseMaterial3D.CULL_DISABLED
	else: # ธง (shader)
		r.name = "flag"; r["doubleSided"] = true; b["roughnessFactor"] = .9; b["metallicFactor"] = 0
		for p in m.shader.get_shader_uniform_list(): var v: Variant = m.get_shader_parameter(p.name); if v is Texture2D: b["baseColorTexture"] = {"index": tex(v)}
	g.materials.append(r); mats[m] = g.materials.size() - 1; return mats[m]

func mesh(s: Mesh, over: Material, nm: String) -> int:
	var k := [s, over]; if ms.has(k): return ms[k]
	var pr := []
	for i in s.get_surface_count():
		var m: Material = over if over else s.surface_get_material(i)
		if m.resource_path.ends_with("/blob.tres"): continue
		var a := s.surface_get_arrays(i); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n := v.size(); var box := AABB(v[0], Vector3.ZERO)
		for q in v: box = box.expand(q)
		if m.resource_path.get_file() in ["leaves.tres", "frond.tres"]: # ใบไม้: ใช้ normal ตามแผ่นจริง โปรแกรมอื่นจะได้ไม่เรนเดอร์เป็นสีดำ
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ii: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for j in range(0, ii.size(), 3): var fn := (v[ii[j + 2]] - v[ii[j]]).cross(v[ii[j + 1]] - v[ii[j]]).normalized(); nn[ii[j]] = fn; nn[ii[j + 1]] = fn; nn[ii[j + 2]] = fn
			a[Mesh.ARRAY_NORMAL] = nn
		var at := {"POSITION": acc(v.to_byte_array(), n, 5126, "VEC3", 34962, box), "NORMAL": acc(a[Mesh.ARRAY_NORMAL].to_byte_array(), n, 5126, "VEC3", 34962)}
		if a[Mesh.ARRAY_TEX_UV]: at["TEXCOORD_0"] = acc(a[Mesh.ARRAY_TEX_UV].to_byte_array(), n, 5126, "VEC2", 34962)
		if a[Mesh.ARRAY_COLOR] and m is StandardMaterial3D and m.vertex_color_use_as_albedo:
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var last := Color(); var ll := last.srgb_to_linear()
			for j in n:
				if c[j] != last: last = c[j]; ll = last.srgb_to_linear()
				c[j] = ll
			at["COLOR_0"] = acc(c.to_byte_array(), n, 5126, "VEC4", 34962)
		# Godot เรียงสามเหลี่ยมตามเข็ม glTF ทวนเข็ม
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(n))
		for j in range(0, ix.size(), 3): var w := ix[j + 1]; ix[j + 1] = ix[j + 2]; ix[j + 2] = w
		pr.append({"attributes": at, "indices": acc(ix.to_byte_array(), ix.size(), 5125, "SCALAR", 34963), "material": mat(m)})
	if pr.is_empty(): ms[k] = -1; return -1
	g.meshes.append({"name": nm, "primitives": pr}); ms[k] = g.meshes.size() - 1; return ms[k]

func node(p: int, nm: String, t: Transform3D, me := -1) -> int:
	var n := {"name": nm}; var s := t.basis.get_scale()
	if t != Transform3D():
		if absf(t.basis.x.normalized().dot(t.basis.y.normalized())) + absf(t.basis.y.normalized().dot(t.basis.z.normalized())) + absf(t.basis.x.normalized().dot(t.basis.z.normalized())) > .01: push_warning("เฉือน: " + nm)
		var q := t.basis.get_rotation_quaternion()
		if t.origin != Vector3.ZERO: n["translation"] = [snappedf(t.origin.x, .0001), snappedf(t.origin.y, .0001), snappedf(t.origin.z, .0001)]
		if not q.is_equal_approx(Quaternion.IDENTITY): n["rotation"] = [q.x, q.y, q.z, q.w]
		if not s.is_equal_approx(Vector3.ONE): n["scale"] = [s.x, s.y, s.z]
	if me >= 0: n["mesh"] = me
	g.nodes.append(n); var i: int = g.nodes.size() - 1
	if p >= 0: g.nodes[p].get_or_add("children", []).append(i)
	return i

var txt := {}; var tm_mats := {}
func text_mesh(c: Label3D) -> int:
	var k := "%s|%s|%s|%s|%s" % [c.text, c.font_size, c.pixel_size, c.modulate, c.font.resource_path if c.font else ""]; if txt.has(k): return txt[k]
	var mk := c.modulate.to_html(false); if not tm_mats.has(mk): var lm := StandardMaterial3D.new(); lm.resource_name = "text_" + mk; lm.albedo_color = c.modulate; tm_mats[mk] = lm
	var tm := TextMesh.new(); tm.text = c.text; tm.font = c.font; tm.font_size = c.font_size; tm.pixel_size = c.pixel_size; tm.depth = 0; tm.curve_step = 8; tm.horizontal_alignment = c.horizontal_alignment; tm.vertical_alignment = c.vertical_alignment; tm.material = tm_mats[mk]
	txt[k] = mesh(tm, tm_mats[mk], "text_" + c.text.left(40)) if tm.get_surface_count() and tm.get_faces().size() else -1; return txt[k]

func walk(src: Node, dst: int) -> void:
	for c in src.get_children():
		if c is CollisionObject3D or c is Light3D or c.name in ["Far", "HallFar"]: continue
		if c is MultiMeshInstance3D:
			var mm: MultiMesh = c.multimesh; var nm: String = mm.mesh.resource_path.get_file().get_basename() if mm.mesh.resource_path.begins_with("res://props") else String(c.name); var me := mesh(mm.mesh, null, nm)
			if me < 0: continue
			for i in mm.instance_count: node(dst, nm, c.transform * mm.get_instance_transform(i), me); n_inst += 1
		elif c is MeshInstance3D and c.mesh: walk(c, node(dst, c.name, c.transform, mesh(c.mesh, c.material_override, "%s_%s" % [src.name if src.name != "Detail" else src.get_parent().name, c.name])))
		elif c is Label3D:
			var me := text_mesh(c)
			if me >= 0: node(dst, "text", c.transform, me)
		elif c is Node3D: walk(c, node(dst, c.name, c.transform))

func _initialize() -> void:
	if DisplayServer.get_name() == "headless": push_error("ต้องรันโดยไม่ใส่ --headless"); quit(1); return
	var t0 := Time.get_ticks_msec(); var s: Node3D = load("res://map/school.tscn").instantiate(); DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://blender")); var tmp := "res://blender/_bin.tmp"; out = FileAccess.open(tmp, FileAccess.WRITE)
	walk(s, node(-1, "School", Transform3D())); out.close(); g.buffers = [{"byteLength": pos}]
	var js := JSON.stringify(g, "", false).to_utf8_buffer(); while js.size() % 4: js.append(32)
	var f := FileAccess.open("res://blender/school.glb", FileAccess.WRITE); f.store_32(0x46546C67); f.store_32(2); f.store_32(12 + 8 + js.size() + 8 + pos); f.store_32(js.size()); f.store_32(0x4E4F534A); f.store_buffer(js); f.store_32(pos); f.store_32(0x004E4942); f.store_buffer(FileAccess.get_file_as_bytes(tmp)); f.close(); DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	print("school.glb: ของ %d ชิ้น  mesh %d  วัสดุ %d  ภาพ %d  โหนด %d  %.1f MB  %d ms" % [n_inst, g.meshes.size(), g.materials.size(), g.images.size(), g.nodes.size(), (js.size() + pos) / 1e6, Time.get_ticks_msec() - t0]); s.free(); quit()
