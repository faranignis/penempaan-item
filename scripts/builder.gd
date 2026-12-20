extends RefCounted
# Helper untuk membangun dunia low-poly dari primitif (tanpa aset eksternal).


static func mat(color: Color, emissive: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, collide: bool = false, emissive: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(color, emissive)
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	return mi


static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, color: Color, sides: int = 6, collide: bool = false, emissive: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat(color, emissive)
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r_bot, r_top)
		sh.height = h
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	return mi


# Dinding tak terlihat (hanya tabrakan)
static func wall(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)


static func tree(parent: Node3D, pos: Vector3, s: float = 1.0) -> Node3D:
	var t := Node3D.new()
	t.position = pos
	parent.add_child(t)
	cyl(t, 0.18 * s, 0.25 * s, 1.6 * s, Vector3(0, 0.8 * s, 0), Color(0.4, 0.27, 0.15), 6, true)
	cyl(t, 0.0, 1.3 * s, 2.2 * s, Vector3(0, 2.5 * s, 0), Color(0.18, 0.45, 0.2), 6)
	cyl(t, 0.0, 1.0 * s, 1.8 * s, Vector3(0, 3.6 * s, 0), Color(0.22, 0.52, 0.24), 6)
	return t


static func rock(parent: Node3D, pos: Vector3, s: float = 1.0) -> void:
	var r := box(parent, Vector3(1.2, 0.9, 1.0) * s, pos + Vector3(0, 0.35 * s, 0), Color(0.5, 0.5, 0.52), true)
	r.rotation.y = pos.x * 0.7


static func house(parent: Node3D, pos: Vector3, size: Vector3, wall_col: Color, roof_col: Color) -> void:
	box(parent, size, pos + Vector3(0, size.y * 0.5, 0), wall_col, true)
	var r := cyl(parent, 0.0, size.x * 0.72, size.y * 0.55, pos + Vector3(0, size.y + size.y * 0.27, 0), roof_col, 4)
	r.rotation.y = PI / 4.0
	box(parent, Vector3(0.9, 1.5, 0.1), pos + Vector3(0, 0.75, size.z * 0.5 + 0.03), Color(0.35, 0.22, 0.12))
	box(parent, Vector3(0.7, 0.7, 0.1), pos + Vector3(size.x * 0.3, 1.6, size.z * 0.5 + 0.03), Color(0.7, 0.85, 0.95), false, 0.3)


# Manusia low-poly. Menghadap +Z. Lengan: ArmL / ArmR (pivot di bahu).
static func humanoid(shirt: Color, hair: Color = Color(0.15, 0.1, 0.08), skin: Color = Color(0.9, 0.72, 0.55), pants: Color = Color(0.25, 0.22, 0.3)) -> Node3D:
	var n := Node3D.new()
	box(n, Vector3(0.6, 0.75, 0.35), Vector3(0, 1.05, 0), shirt)
	box(n, Vector3(0.36, 0.36, 0.36), Vector3(0, 1.62, 0), skin)
	box(n, Vector3(0.08, 0.08, 0.1), Vector3(0, 1.6, 0.21), skin.darkened(0.15))
	box(n, Vector3(0.4, 0.12, 0.4), Vector3(0, 1.84, -0.01), hair)
	box(n, Vector3(0.24, 0.65, 0.28), Vector3(-0.16, 0.33, 0), pants)
	box(n, Vector3(0.24, 0.65, 0.28), Vector3(0.16, 0.33, 0), pants)
	for s in [-1, 1]:
		var arm := Node3D.new()
		arm.name = "ArmR" if s == 1 else "ArmL"
		arm.position = Vector3(0.42 * s, 1.38, 0)
		n.add_child(arm)
		box(arm, Vector3(0.18, 0.62, 0.18), Vector3(0, -0.28, 0), shirt.darkened(0.12))
		box(arm, Vector3(0.16, 0.16, 0.16), Vector3(0, -0.65, 0), skin)
	return n
