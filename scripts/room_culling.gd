extends Node
## แสดงของในห้องเฉพาะชั้นเดียวกับกล้อง ±1 ชั้น (ชั้นอื่นเห็นเป็นกระจกทึบ) ช่วยให้ลื่นบนมือถือ
var _r := []
var _t := 1.0

func _ready() -> void:
	for n in get_tree().get_nodes_in_group("rooms"):
		var far: GeometryInstance3D = n.get_node_or_null("Far"); _r.append([n.get_node("Detail"), far, n.get_meta("center"), far.visibility_range_begin if far else 0.0, true])

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.2: return
	_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	for r in _r:
		var p: Vector3 = r[2]; var on := absf(p.y + 1.6 - c.y) < 5.6 and absf(p.x - c.x) < 62.0 and absf(p.z - c.z) < 62.0
		if on != r[4]:
			r[4] = on; r[0].visible = on
			if r[1]: r[1].visibility_range_begin = r[3] if on else 0.0
