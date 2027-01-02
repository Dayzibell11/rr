extends CanvasLayer
## เมนูบนจอ: ชื่อสถานที่, รายชื่อห้อง (วาร์ป), แผนที่, โดรน, คุณภาพภาพ, ปุ่มสัมผัส
@export var player: CharacterBody3D
@export var sun: DirectionalLight3D
const MAP := Rect2(-125, -125, 440, 255)   # พื้นที่จริงที่ภาพ minimap ครอบ (เมตร)
var rooms := []
var place: Label; var sub: Label; var panel: PanelContainer; var list: ItemList; var find: LineEdit; var pick: OptionButton; var big: PanelContainer; var mapimg: TextureRect; var mini: TextureRect; var dot: Control; var dot2: Control; var knob: Control; var base: Control
var q := 1
var tl: VBoxContainer; var jb: Button; var dn: Button; var qb: Button; var fov := 0.0; var _slow := 0; var _sec := 0.0

func _ready() -> void:
	rooms = JSON.parse_string(FileAccess.get_file_as_string("res://map/rooms.json"))
	var th := Theme.new(); th.default_font = load("res://fonts/Kanit-Regular.ttf"); th.default_font_size = 20
	for s in [["normal", Color(.1, .14, .27, .82)], ["hover", Color(.17, .23, .42, .9)], ["pressed", Color(.85, .62, .2, .95)], ["focus", Color(0, 0, 0, 0)]]: th.set_stylebox(s[0], "Button", box(s[1])); th.set_stylebox(s[0], "OptionButton", box(s[1]))
	th.set_stylebox("panel", "PanelContainer", box(Color(.07, .1, .2, .94), 16)); th.set_stylebox("panel", "ItemList", box(Color(1, 1, 1, .05)))
	var root := Control.new(); root.theme = th; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	tl = VBoxContainer.new(); tl.position = Vector2(22, 16); tl.mouse_filter = Control.MOUSE_FILTER_IGNORE; tl.add_theme_constant_override("separation", -4); root.add_child(tl)
	place = lab("", 30); place.add_theme_font_override("font", load("res://fonts/Kanit-SemiBold.ttf")); sub = lab("", 18); tl.add_child(place); tl.add_child(sub)
	var tr := HBoxContainer.new(); tr.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16); tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN; tr.add_theme_constant_override("separation", 8); root.add_child(tr)
	btn(tr, "ไปที่ห้อง", func(): toggle(panel)); btn(tr, "แผนที่", func(): toggle(big)); btn(tr, "โดรน", func(): player.set_fly(not player.fly)); qb = btn(tr, "ภาพ: กลาง", Callable()); qb.pressed.connect(func(): q = (q + 1) % 3; _slow = -99; quality())
	# แผนที่ย่อ
	var tex: Texture2D = load("res://tex/minimap.webp") if ResourceLoader.exists("res://tex/minimap.webp") else null
	mini = TextureRect.new(); mini.texture = tex; mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; mini.custom_minimum_size = Vector2(232, 134); mini.size = mini.custom_minimum_size; mini.position = Vector2(22, 84); mini.modulate.a = .92; mini.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(mini); dot = mark(mini)
	# ปุ่มสัมผัส
	if DisplayServer.is_touchscreen_available():
		base = ring(150, Color(1, 1, 1, .16)); root.add_child(base); knob = ring(64, Color(1, 1, 1, .45)); base.add_child(knob); base.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE, 50)
		var br := HBoxContainer.new(); br.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 30); br.grow_horizontal = Control.GROW_DIRECTION_BEGIN; br.grow_vertical = Control.GROW_DIRECTION_BEGIN; br.add_theme_constant_override("separation", 12); root.add_child(br)
		var rb := btn(br, "วิ่ง", Callable()); rb.toggle_mode = true; rb.toggled.connect(func(v): player.running = v); dn = btn(br, "ลง", Callable()); dn.button_down.connect(func(): player.fly_up = -1); dn.button_up.connect(func(): player.fly_up = 0); jb = btn(br, "กระโดด", Callable()); jb.button_down.connect(func(): player.want_jump = true; player.fly_up = 1); jb.button_up.connect(func(): player.fly_up = 0)
		for b in [rb, dn, jb]: b.custom_minimum_size = Vector2(84, 76)
	else:
		var h := lab("WASD เดิน  •  Shift วิ่ง  •  Space กระโดด  •  F โดรน  •  Esc ปล่อยเมาส์", 16); h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 18); root.add_child(h)
	# หน้าต่างรายชื่อห้อง
	panel = PanelContainer.new(); panel.visible = false; panel.anchor_left = .5; panel.anchor_right = .5; panel.anchor_top = .1; panel.anchor_bottom = .94; panel.offset_left = -330; panel.offset_right = 330; root.add_child(panel); var vb := VBoxContainer.new(); panel.add_child(vb); var hb := HBoxContainer.new(); vb.add_child(hb)
	pick = OptionButton.new(); pick.custom_minimum_size = Vector2(230, 52); pick.add_item("ทุกอาคาร"); var seen := {}
	for r in rooms: if not seen.has(r.b): seen[r.b] = 1; pick.add_item(r.b)
	pick.item_selected.connect(func(_i): fill()); hb.add_child(pick); find = LineEdit.new(); find.placeholder_text = "ค้นหา เช่น ม.4/2, เคมี, โรงยิม"; find.size_flags_horizontal = Control.SIZE_EXPAND_FILL; find.text_changed.connect(func(_t): fill()); hb.add_child(find); btn(hb, "ปิด", func(): toggle(panel))
	list = ItemList.new(); list.size_flags_vertical = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("v_separation", 14); list.gui_input.connect(_list_input); vb.add_child(list); fill()
	# แผนที่ใหญ่
	big = PanelContainer.new(); big.visible = false; big.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE); big.grow_horizontal = Control.GROW_DIRECTION_BOTH; big.grow_vertical = Control.GROW_DIRECTION_BOTH; root.add_child(big); var v2 := VBoxContainer.new(); big.add_child(v2); mapimg = TextureRect.new(); mapimg.texture = tex; mapimg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; mapimg.custom_minimum_size = Vector2(800, 800 * MAP.size.y / MAP.size.x); v2.add_child(mapimg); dot2 = mark(mapimg)
	mapimg.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: warp_map(e.position)); v2.add_child(lab("แตะบนแผนที่เพื่อวาร์ปไปจุดนั้น", 18)); btn(v2, "ปิด", func(): toggle(big))
	quality(); get_tree().root.size_changed.connect(layout); layout()
	for a in OS.get_cmdline_user_args(): # เริ่มในห้องที่เลือก เช่น  -- start=1204
		if a.begins_with("start="):
			for r in rooms: if r.id == a.substr(6): go.call_deferred(r)
		elif a.begins_with("at="): # หรือพิกัด  -- at=x,y,z,ทิศ
			var v := a.substr(3).split_floats(","); player.warp.call_deferred(Vector3(v[0], v[1], v[2]), v[3])

## จัดหน้าจอให้พอดีทั้งแนวนอนและแนวตั้ง (จอสัมผัสใช้ตัวใหญ่ขึ้น)
func layout() -> void:
	var w := get_tree().root; var tall := w.size.y > w.size.x; var s := Vector2i(1000, 560) if DisplayServer.is_touchscreen_available() else Vector2i(1280, 720); w.content_scale_size = Vector2i(s.y, s.x) if tall else s
	var cam: Camera3D = player.get_node("Camera3D"); if fov == 0.0: fov = cam.fov
	cam.fov = minf(fov + 20, 90) if tall else fov; tl.position.y = 80 if tall else 16; mini.position.y = tl.position.y + 68
	var wide := get_viewport().get_visible_rect().size.x; panel.offset_right = minf(330, wide / 2 - 8); panel.offset_left = -panel.offset_right; mapimg.custom_minimum_size = Vector2(1, MAP.size.y / MAP.size.x) * minf(800, wide - 48); big.reset_size(); big.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE); quality()

func box(c: Color, m := 12) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(10); s.set_content_margin_all(m); return s
func lab(t: String, s: int) -> Label: var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", s); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .65)); l.add_theme_constant_override("outline_size", 6); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
func btn(p: Node, t: String, f: Callable) -> Button: var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(0, 52); p.add_child(b); (b.pressed.connect(f) if f.is_valid() else null); return b
func ring(s: float, c: Color) -> Panel: var p := Panel.new(); var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(int(s / 2)); p.add_theme_stylebox_override("panel", b); p.size = Vector2(s, s); p.custom_minimum_size = p.size; p.mouse_filter = Control.MOUSE_FILTER_IGNORE; return p
func mark(p: Control) -> Control: var d := Polygon2D.new(); d.polygon = PackedVector2Array([Vector2(0, -9), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)]); d.color = Color("#ff3b30"); var h := Control.new(); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(d); p.add_child(h); return h

func toggle(c: Control) -> void:
	var v := not c.visible; panel.visible = false; big.visible = false; c.visible = v
	if v: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else: find.release_focus()

func fill() -> void:
	list.clear(); var b := pick.get_item_text(pick.selected) if pick.selected > 0 else ""; var t := find.text.strip_edges().to_lower()
	for r in rooms:
		if b != "" and r.b != b: continue
		var s := "%s   —  %s ชั้น %d  (ห้อง %s)" % [r.name, r.b, r.f, r.id]
		if t != "" and not s.to_lower().contains(t): continue
		list.set_item_metadata(list.add_item(s), r)

## ลากนิ้วเพื่อเลื่อนรายชื่อ แตะแล้วปล่อยจึงไปห้องนั้น
var _drag := -1.0
func _list_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and _drag >= 0: _drag += absf(e.relative.y); list.get_v_scroll_bar().value -= e.relative.y
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _drag = 0.0; return
		var i := list.get_item_at_position(e.position, true); var tap := _drag >= 0 and _drag < 12; _drag = -1.0
		if tap and i >= 0: go(list.get_item_metadata(i))

func go(r: Dictionary) -> void: player.warp(Vector3(r.p[0], r.p[1], r.p[2]), r.y); panel.visible = false; find.release_focus()

func warp_map(p: Vector2) -> void:
	var w := MAP.position + p / mapimg.size * MAP.size; var h := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(w.x, 2.6, w.y), Vector3(w.x, -3, w.y)))
	player.warp(Vector3(w.x, (h.position.y if h else 0.0) + .1, w.y), player.rotation.y); big.visible = false

func quality() -> void:
	var v := get_viewport(); var k: float = [.62, .85, 1.0][q]
	if OS.has_feature("web"): k = minf(k, sqrt([4e5, 9e5, 2.2e6][q] / maxf(1, v.get_window().size.x * v.get_window().size.y))) # จอมือถือละเอียดมาก จำกัดจำนวนพิกเซลที่วาดจริง
	v.scaling_3d_scale = k; qb.text = "ภาพ: " + ["ลื่น", "กลาง", "สวย"][q];  v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]; sun.shadow_enabled = q > 0; shadow_range()

## โดรนเห็นไกลกว่า จึงขยายระยะเงาตามความสูง
func shadow_range() -> void: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = [50.0, 90.0, 140.0][q] + (clampf(player.position.y * 3.0, 0, 300) if player.fly else 0.0)

func _process(dt: float) -> void:
	if jb: dn.visible = player.fly; jb.text = "ขึ้น" if player.fly else "กระโดด"
	_sec += dt
	if _sec > 1.0: # เครื่องช้า: ลดคุณภาพภาพให้เอง (ถ้ายังไม่ได้เลือกเอง)
		_sec = 0.0; _slow = _slow + 1 if Engine.get_frames_per_second() < 26 else (0 if _slow > 0 else _slow)
		if _slow > 4 and q > 0 and OS.has_feature("web"): q -= 1; _slow = 0; quality()
	var p := player.global_position; var k := (Vector2(p.x, p.z) - MAP.position) / MAP.size
	for d in [[dot, mini], [dot2, mapimg]]: d[0].position = k.clamp(Vector2.ZERO, Vector2.ONE) * d[1].size; d[0].rotation = -player.rotation.y
	if knob: knob.position = Vector2(43, 43) + player.stick * 50
	if Engine.get_process_frames() % 12: return
	shadow_range()
	var best := 1e9; var b := {}
	for r in rooms:
		if absf(r.p[1] - .1 - p.y) > 1.5: continue
		var d := Vector2(r.c[0] - p.x, r.c[2] - p.z).length(); if d < best: best = d; b = r
	if best < 8.6: place.text = b.name; sub.text = "%s  ชั้น %d  ห้อง %s" % [b.b, b.f, b.id]
	else: place.text = "โรงเรียนรุ่งเรืองรัตน์วิทยา"; sub.text = "มุมมองโดรน" if player.fly else ("บริเวณ" + b.b if best < 30 else "บริเวณโรงเรียน")
