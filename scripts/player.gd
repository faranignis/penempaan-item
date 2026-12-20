extends CharacterBody3D

const Builder = preload("res://scripts/builder.gd")

signal died
signal hp_changed(hp: int, max_hp: int)

var hp := 100
var max_hp := 100
var move_input := Vector2.ZERO
var cam_yaw := 0.0
var frozen := false
var vis: Node3D
var arm_r: Node3D
var pivot: Node3D
var cam: Camera3D
var _inv := 0.0
var _atk_cd := 0.0


func _ready() -> void:
	add_to_group("player")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)

	vis = Builder.humanoid(Color(0.75, 0.3, 0.2), Color(0.25, 0.15, 0.08))
	add_child(vis)
	arm_r = vis.get_node("ArmR")
	# palu di tangan kanan
	Builder.box(arm_r, Vector3(0.1, 0.1, 0.6), Vector3(0, -0.65, 0.3), Color(0.4, 0.27, 0.15))
	Builder.box(arm_r, Vector3(0.22, 0.22, 0.32), Vector3(0, -0.65, 0.62), Color(0.55, 0.57, 0.6))
	# apron
	Builder.box(vis, Vector3(0.5, 0.6, 0.05), Vector3(0, 0.95, 0.2), Color(0.35, 0.25, 0.18))

	pivot = Node3D.new()
	pivot.position = Vector3(0, 1.5, 0)
	add_child(pivot)
	cam = Camera3D.new()
	cam.position = Vector3(0, 0, 5.5)
	cam.fov = 65.0
	pivot.add_child(cam)
	cam.make_current()
	heal_full()


func heal_full() -> void:
	max_hp = 100 + GS.level * 10
	hp = max_hp
	hp_changed.emit(hp, max_hp)


func hurt(d: int) -> void:
	if _inv > 0.0:
		return
	_inv = 0.7
	hp -= d
	hp_changed.emit(maxi(hp, 0), max_hp)
	var s := vis.scale
	var tw := create_tween()
	tw.tween_property(vis, "scale", s * 1.12, 0.05)
	tw.tween_property(vis, "scale", s, 0.1)
	if hp <= 0:
		died.emit()


func attack() -> void:
	if _atk_cd > 0.0 or frozen:
		return
	_atk_cd = 0.45
	arm_r.rotation.x = -2.4
	var tw := create_tween()
	tw.tween_property(arm_r, "rotation:x", 0.0, 0.3)
	var fwd := Vector3(sin(vis.rotation.y), 0, cos(vis.rotation.y))
	var dmg := GS.weapon_damage()
	var hit := false
	for m in get_tree().get_nodes_in_group("monster"):
		var to: Vector3 = m.global_position - global_position
		to.y = 0
		var dist := to.length()
		if dist < 2.6 and (dist < 0.6 or fwd.dot(to.normalized()) > 0.3):
			m.take_damage(dmg)
			hit = true
	if hit:
		GS.use_weapon()


func _physics_process(delta: float) -> void:
	_inv -= delta
	_atk_cd -= delta
	if Input.is_key_pressed(KEY_LEFT):
		cam_yaw += 1.8 * delta
	if Input.is_key_pressed(KEY_RIGHT):
		cam_yaw -= 1.8 * delta
	pivot.rotation = Vector3(-0.38, cam_yaw, 0)

	var inp := Vector2.ZERO
	if not frozen:
		inp = move_input
		var k := Vector2(
			float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
			float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
		if k != Vector2.ZERO:
			inp = k.limit_length(1.0)

	var dir := Vector3(inp.x, 0, inp.y).rotated(Vector3.UP, cam_yaw)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 24.0 * delta
	velocity.x = dir.x * 5.5
	velocity.z = dir.z * 5.5
	if dir.length() > 0.1:
		vis.rotation.y = lerp_angle(vis.rotation.y, atan2(dir.x, dir.z), 12.0 * delta)
		vis.position.y = absf(sin(Time.get_ticks_msec() * 0.012)) * 0.06
	else:
		vis.position.y = 0.0
	move_and_slide()
