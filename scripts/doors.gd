extends Node
## เปิดประตูอัตโนมัติเมื่อผู้เล่นเดินเข้าใกล้ (ทุกบานอยู่ในกลุ่ม "doors")
@export var player: Node3D
@export var open_distance := 2.3
var _d := []
var _t := 0.0

func _ready() -> void:
	for n in get_tree().get_nodes_in_group("doors"): _d.append([n, n.get_meta("center"), n.transform.basis, float(n.get_meta("open")), 0.0])

func _process(dt: float) -> void:
	var p := player.global_position
	for d in _d:
		var c: Vector3 = d[1]
		if d[4] == 0.0 and (absf(c.x - p.x) > 4.0 or absf(c.z - p.z) > 4.0): continue
		var near := absf(c.y - 1.0 - p.y) < 2.2 and Vector2(c.x - p.x, c.z - p.z).length() < open_distance
		var v := move_toward(d[4], 1.0 if near else 0.0, dt * 2.6)
		if v != d[4]: d[4] = v; (d[0] as Node3D).transform.basis = Basis(Vector3.UP, d[3] * smoothstep(0.0, 1.0, v)) * (d[2] as Basis)
