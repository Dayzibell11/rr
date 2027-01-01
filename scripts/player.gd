extends CharacterBody3D
## ตัวละครมุมมองบุคคลที่หนึ่ง: คีย์บอร์ด/เมาส์ + จอสัมผัส (ซ้าย = เดิน, ขวา = หันมอง)
@export var walk_speed := 3.6
@export var run_speed := 7.5
@export var jump_speed := 4.6
@export var fly_speed := 26.0
@onready var cam: Camera3D = $Camera3D
var fly := false
var running := false
var stick := Vector2.ZERO       # จอยสติ๊กบนจอ
var want_jump := false
var fly_up := 0.0
var _stick_id := -1
var _look_id := -1
var _stick_from := Vector2.ZERO
var _bob := 0.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x < get_viewport().get_visible_rect().size.x * 0.42 and _stick_id < 0: _stick_id = e.index; _stick_from = e.position; stick = Vector2.ZERO
			elif _look_id < 0: _look_id = e.index
		else:
			if e.index == _stick_id: _stick_id = -1; stick = Vector2.ZERO
			if e.index == _look_id: _look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == _stick_id: stick = ((e.position - _stick_from) / 90.0).limit_length(1.0)
		elif e.index == _look_id: look(e.relative * 0.0052)
	elif e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: look(e.relative * 0.0024)
	elif e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_F: set_fly(not fly)

func look(d: Vector2) -> void:
	rotation.y -= d.x; cam.rotation.x = clampf(cam.rotation.x - d.y, -1.5, 1.5)

func set_fly(on: bool) -> void:
	fly = on; $CollisionShape3D.disabled = on; velocity = Vector3.ZERO
	if on and position.y < 12: position.y += 30; cam.rotation.x = -0.5
	elif not on: cam.rotation.x = 0.0

func warp(p: Vector3, yaw: float) -> void:
	if fly: set_fly(false)
	global_position = p; rotation.y = yaw; cam.rotation.x = 0; velocity = Vector3.ZERO; reset_physics_interpolation()

## ระยะใกล้ของกล้อง: เดินในห้องต้องชิดได้ แต่บินสูงเพิ่มระยะเพื่อให้ความลึกละเอียด พื้นไกล ๆ ไม่กระพริบ
func _process(_dt: float) -> void:
	cam.near = clampf((cam.global_position.y - 18.0) * 0.05, 0.1, 1.0) if fly else 0.1

func _physics_process(dt: float) -> void:
	var k := func(a: Key, b: Key) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var i := stick if typing else (stick + Vector2(k.call(KEY_D, KEY_RIGHT) - k.call(KEY_A, KEY_LEFT), k.call(KEY_S, KEY_DOWN) - k.call(KEY_W, KEY_UP))).limit_length(1.0)
	var run := running or (Input.is_key_pressed(KEY_SHIFT) and not typing)
	if fly:
		var up: float = fly_up + (0.0 if typing else k.call(KEY_SPACE, KEY_E) - k.call(KEY_CTRL, KEY_Q))
		position += (cam.global_basis * Vector3(i.x, 0, i.y) + Vector3.UP * up) * fly_speed * (2.5 if run else 1.0) * dt; position.y = clampf(position.y, 1.0, 320.0); return
	var v := basis * Vector3(i.x, 0, i.y) * (run_speed if run else walk_speed); var a := 12.0 if is_on_floor() else 3.0
	velocity.x = lerpf(velocity.x, v.x, minf(1, a * dt)); velocity.z = lerpf(velocity.z, v.z, minf(1, a * dt))
	if is_on_floor():
		if want_jump or (Input.is_physical_key_pressed(KEY_SPACE) and not typing): velocity.y = jump_speed
	else: velocity.y -= 12.0 * dt
	want_jump = false
	_step_up(dt); move_and_slide()
	if position.y < -20: warp(Vector3(0, 0.3, 30), 0)
	var sp := Vector2(velocity.x, velocity.z).length(); _bob += sp * dt * 1.9; cam.position.y = 1.58 + (sin(_bob * 2.0) * 0.02 * minf(sp / 3.6, 1.0) if is_on_floor() else 0.0)

## ก้าวขึ้นขอบเตี้ย ๆ (พื้นอาคาร ขั้นเวที อัฒจันทร์) อัตโนมัติ
func _step_up(dt: float) -> void:
	var h := Vector3(velocity.x, 0, velocity.z) * dt
	if not is_on_floor() or h.length_squared() < 1e-6 or not test_move(global_transform, h): return
	var hh := h.normalized() * maxf(h.length(), 0.08); var t := global_transform.translated(Vector3.UP * 0.46)
	if test_move(global_transform, Vector3.UP * 0.46) or test_move(t, hh): return
	var c := KinematicCollision3D.new()
	if test_move(t.translated(hh), Vector3.DOWN * 0.46, c) and c.get_normal().y > 0.7:
		var y := 0.46 - c.get_travel().length()
		if y > 0.02: global_position.y += y + 0.01
