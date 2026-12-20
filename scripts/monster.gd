extends CharacterBody3D

const Builder = preload("res://scripts/builder.gd")

var kind := "goblin"
var mob_name := "Goblin"
var hp := 40
var speed := 3.0
var dmg := 7
var drops := {}
var art_chance := 0.0
var vis: Node3D
var player = null
var _cd := 0.0


func setup(k: String, p: Vector3) -> void:
	kind = k
	position = p
	var col := Color(0.35, 0.6, 0.3)
	var sc := Vector3(1, 1, 1)
	match k:
		"goblin":
			mob_name = "Goblin Tambang"
			hp = 40
			speed = 3.0
			dmg = 7
			col = Color(0.35, 0.6, 0.3)
			drops = {"besi": [1, 2], "kayu": [0, 1]}
			art_chance = 0.06
		"serigala":
			mob_name = "Serigala Abu"
			hp = 30
			speed = 4.6
			dmg = 9
			col = Color(0.5, 0.5, 0.56)
			sc = Vector3(0.8, 0.7, 1.35)
			drops = {"kulit": [1, 2]}
			art_chance = 0.05
		"golem":
			mob_name = "Golem Batu"
			hp = 110
			speed = 2.0
			dmg = 16
			col = Color(0.45, 0.4, 0.55)
			sc = Vector3(1.6, 1.6, 1.6)
			drops = {"perak": [1, 1], "besi": [1, 3]}
			art_chance = 0.22
	add_to_group("monster")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 * maxf(sc.x, 1.0)
	cap.height = 1.4 * maxf(sc.y, 1.0)
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	vis = Node3D.new()
	vis.scale = sc
	add_child(vis)
	Builder.box(vis, Vector3(0.8, 0.9, 0.5), Vector3(0, 0.8, 0), col)
	Builder.box(vis, Vector3(0.5, 0.45, 0.45), Vector3(0, 1.45, 0.05), col.lightened(0.1))
	Builder.box(vis, Vector3(0.1, 0.1, 0.06), Vector3(-0.12, 1.5, 0.3), Color(1, 0.2, 0.1), false, 2.0)
	Builder.box(vis, Vector3(0.1, 0.1, 0.06), Vector3(0.12, 1.5, 0.3), Color(1, 0.2, 0.1), false, 2.0)
	Builder.box(vis, Vector3(0.22, 0.6, 0.22), Vector3(-0.2, 0.3, 0), col.darkened(0.2))
	Builder.box(vis, Vector3(0.22, 0.6, 0.22), Vector3(0.2, 0.3, 0), col.darkened(0.2))


func take_damage(d: int) -> void:
	hp -= d
	var s := vis.scale
	var tw := create_tween()
	tw.tween_property(vis, "scale", s * 1.25, 0.06)
	tw.tween_property(vis, "scale", s, 0.1)
	if hp <= 0 and is_in_group("monster"):
		remove_from_group("monster")
		var got := {}
		for k in drops:
			var r: Array = drops[k]
			var n := randi_range(int(r[0]), int(r[1]))
			if n > 0:
				got[k] = n
		GS.give_loot(mob_name, got, randf() < art_chance)
		queue_free()


func _physics_process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 24.0 * delta
	_cd -= delta
	var dir := Vector3.ZERO
	if player != null:
		var to: Vector3 = player.global_position - global_position
		to.y = 0
		var dist := to.length()
		if dist < 14.0 and dist > 1.5:
			dir = to.normalized()
		if dist <= 1.9 and _cd <= 0.0:
			_cd = 1.2
			player.hurt(dmg)
		if dir != Vector3.ZERO:
			vis.rotation.y = lerp_angle(vis.rotation.y, atan2(dir.x, dir.z), 10.0 * delta)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()
