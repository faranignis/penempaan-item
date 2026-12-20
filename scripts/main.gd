extends Node3D
# Dunia: desa + bengkel (di origin) dan hutan berburu (digeser X=200).

const Builder = preload("res://scripts/builder.gd")
const PlayerScript = preload("res://scripts/player.gd")
const MonsterScript = preload("res://scripts/monster.gd")
const GameUI = preload("res://scripts/ui.gd")

const WILD := Vector3(200, 0, 0)

var player
var ui
var sun: DirectionalLight3D
var in_wild := false
var npc_root: Node3D
var monsters_root: Node3D
var interacts: Array = []
var current_interact := ""


func _ready() -> void:
	_build_environment()
	_build_village()
	_build_wild()
	npc_root = Node3D.new()
	add_child(npc_root)
	monsters_root = Node3D.new()
	add_child(monsters_root)

	player = PlayerScript.new()
	add_child(player)
	player.position = Vector3(0, 0.3, -1.0)
	ui = GameUI.new()
	add_child(ui)

	GS.customers_changed.connect(_rebuild_npcs)
	GS.message.connect(func(t): ui.toast(t))
	GS.exhausted.connect(_on_exhausted)
	GS.changed.connect(_update_light)
	player.hp_changed.connect(func(h, m): ui.set_hp(h, m))
	player.died.connect(_on_died)
	ui.action_pressed.connect(_do_action)
	ui.attack_pressed.connect(func(): player.attack())
	ui.move_changed.connect(func(v): player.move_input = v)
	ui.look_delta.connect(func(dx): player.cam_yaw -= dx * 0.008)
	ui.panel_changed.connect(func(open): player.frozen = open)

	ui.set_hp(player.hp, player.max_hp)
	_rebuild_npcs()
	_update_light()
	ui.toast("Selamat datang di bengkel! Tempa di landasan, layani pelanggan di meja, berburu bahan di hutan.")


func _process(delta: float) -> void:
	if in_wild and not ui.panel_open:
		GS.advance(delta * 0.04)
	_update_interact()
	ui.set_attack_visible(in_wild)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if ui.panel_open:
			return
		if event.keycode == KEY_E and current_interact != "":
			_do_action()
		elif event.keycode == KEY_SPACE and in_wild:
			player.attack()


# ---------- interaksi ----------
func _add_interact(id: String, pos: Vector3, wild: bool, marker: bool) -> void:
	interacts.append({"id": id, "pos": pos, "wild": wild})
	if marker:
		Builder.cyl(self, 0.7, 0.7, 0.04, pos + Vector3(0, 0.03, 0), Color(1, 0.8, 0.2), 16, false, 1.0)


func _label_for(id: String) -> String:
	match id:
		"forge":
			return "Tempa / Perbaiki"
		"counter":
			return "Layani Pelanggan (%d)" % GS.customers.size()
		"bed":
			return "Tidur (hari baru)"
		"gate":
			return "Berburu ke Hutan"
		"home":
			return "Pulang ke Bengkel"
	return ""


func _update_interact() -> void:
	var best := ""
	var best_d := 2.9
	var pp: Vector3 = player.global_position
	for it in interacts:
		if bool(it["wild"]) != in_wild:
			continue
		var p: Vector3 = it["pos"]
		var d := Vector2(p.x - pp.x, p.z - pp.z).length()
		if d < best_d:
			best_d = d
			best = it["id"]
	current_interact = best
	ui.set_prompt(_label_for(best))


func _do_action() -> void:
	match current_interact:
		"forge":
			ui.open_forge()
		"counter":
			ui.open_counter()
		"bed":
			_sleep()
		"gate":
			_enter_wild()
		"home":
			_leave_wild()


func _sleep() -> void:
	GS.sleep_day()
	player.heal_full()
	ui.toast("Hari %d dimulai. Pelanggan baru berdatangan." % GS.day)


func _enter_wild() -> void:
	if GS.hour >= 20.0:
		ui.toast("Sudah terlalu malam untuk berburu. Tidur dulu.")
		return
	in_wild = true
	player.velocity = Vector3.ZERO
	player.global_position = WILD + Vector3(0, 0.3, 30)
	_spawn_monsters()
	ui.toast("Hutan perburuan. Kalahkan monster untuk bahan dan artefak. Waktu terus berjalan!")


func _leave_wild() -> void:
	in_wild = false
	for c in monsters_root.get_children():
		c.queue_free()
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(0, 0.3, 18)
	ui.toast("Kembali ke desa.")


func _spawn_monsters() -> void:
	for c in monsters_root.get_children():
		c.queue_free()
	var kinds := ["goblin", "goblin", "goblin", "goblin", "serigala", "serigala", "serigala", "golem"]
	if GS.level >= 3:
		kinds.append("golem")
		kinds.append("serigala")
	for k in kinds:
		var m = MonsterScript.new()
		var p := Vector3(randf_range(-34, 34), 0.3, randf_range(-34, 16)) + WILD
		m.setup(k, p)
		monsters_root.add_child(m)


func _on_exhausted() -> void:
	ui.close_panel()
	if in_wild:
		_leave_wild()
	_sleep()
	ui.toast("Kamu kelelahan dan tertidur. Hari %d dimulai." % GS.day)


func _on_died() -> void:
	ui.close_panel()
	var loss := int(GS.gold * 0.1)
	GS.gold -= loss
	_leave_wild()
	player.heal_full()
	ui.toast("Kamu pingsan! Kehilangan %d emas." % loss)
	GS.advance(3.0)


# ---------- pelanggan (NPC visual) ----------
func _rebuild_npcs() -> void:
	for c in npc_root.get_children():
		c.queue_free()
	var shirts := [Color(0.3, 0.5, 0.8), Color(0.7, 0.7, 0.25), Color(0.5, 0.3, 0.6), Color(0.3, 0.65, 0.45)]
	var i := 0
	for c in GS.customers:
		var n := Builder.humanoid(shirts[i % shirts.size()])
		n.position = Vector3(0.5 + i * 1.4, 0, -3.0)
		n.rotation.y = PI
		npc_root.add_child(n)
		var tag := Label3D.new()
		var kind := "Beli" if c["kind"] == "buy" else "Servis"
		tag.text = "%s\n%s" % [c["npc"], kind]
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size = 0.008
		tag.font_size = 48
		tag.outline_size = 12
		tag.position = Vector3(0, 2.4, 0)
		n.add_child(tag)
		i += 1


# ---------- lingkungan ----------
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.5, 0.85)
	sm.sky_horizon_color = Color(0.75, 0.82, 0.9)
	sm.ground_horizon_color = Color(0.75, 0.82, 0.9)
	sm.ground_bottom_color = Color(0.3, 0.35, 0.3)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.82, 0.9)
	env.fog_density = 0.008
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 50.0
	add_child(sun)


func _update_light() -> void:
	var h := GS.hour
	var e := 1.0
	if h > 17.0:
		e = lerpf(1.0, 0.25, clampf((h - 17.0) / 5.0, 0.0, 1.0))
	sun.light_energy = e
	sun.light_color = Color(1, 0.95, 0.85).lerp(Color(1.0, 0.55, 0.35), clampf((h - 16.0) / 5.0, 0.0, 1.0))


# ---------- desa + bengkel ----------
func _build_village() -> void:
	# tanah
	Builder.box(self, Vector3(70, 0.5, 70), Vector3(0, -0.25, 0), Color(0.42, 0.62, 0.3), true)
	Builder.box(self, Vector3(4, 0.05, 22), Vector3(0, 0.03, 12), Color(0.72, 0.64, 0.48))
	Builder.wall(self, Vector3(1, 10, 72), Vector3(35.5, 5, 0))
	Builder.wall(self, Vector3(1, 10, 72), Vector3(-35.5, 5, 0))
	Builder.wall(self, Vector3(72, 10, 1), Vector3(0, 5, 35.5))
	Builder.wall(self, Vector3(72, 10, 1), Vector3(0, 5, -35.5))

	# bengkel: lantai, dinding belakang & samping, depan terbuka
	Builder.box(self, Vector3(14, 0.04, 10), Vector3(0, 0.02, -8), Color(0.45, 0.32, 0.2))
	Builder.box(self, Vector3(14.4, 4, 0.4), Vector3(0, 2, -13.2), Color(0.62, 0.5, 0.38), true)
	Builder.box(self, Vector3(0.4, 4, 10.4), Vector3(-7.2, 2, -8), Color(0.62, 0.5, 0.38), true)
	Builder.box(self, Vector3(0.4, 4, 10.4), Vector3(7.2, 2, -8), Color(0.62, 0.5, 0.38), true)
	# tiang depan + papan nama
	Builder.box(self, Vector3(0.4, 4, 0.4), Vector3(-7.0, 2, -2.9), Color(0.4, 0.27, 0.15), true)
	Builder.box(self, Vector3(0.4, 4, 0.4), Vector3(7.0, 2, -2.9), Color(0.4, 0.27, 0.15), true)
	Builder.box(self, Vector3(14.4, 0.9, 0.3), Vector3(0, 3.7, -2.9), Color(0.3, 0.2, 0.12))
	var sign3d := Label3D.new()
	sign3d.text = "PANDAI BESI"
	sign3d.font_size = 96
	sign3d.pixel_size = 0.01
	sign3d.position = Vector3(0, 3.7, -2.72)
	sign3d.modulate = Color(1, 0.8, 0.3)
	add_child(sign3d)

	# landasan
	Builder.box(self, Vector3(0.7, 0.5, 0.5), Vector3(-3.5, 0.25, -9), Color(0.3, 0.3, 0.33), true)
	Builder.box(self, Vector3(1.1, 0.18, 0.45), Vector3(-3.5, 0.59, -9), Color(0.45, 0.46, 0.5))
	Builder.box(self, Vector3(0.4, 0.14, 0.3), Vector3(-2.8, 0.59, -9), Color(0.45, 0.46, 0.5))
	_add_interact("forge", Vector3(-3.5, 0, -7.6), false, true)
	# tungku
	Builder.box(self, Vector3(2.2, 1.1, 1.3), Vector3(-5.6, 0.55, -12.0), Color(0.4, 0.4, 0.43), true)
	Builder.box(self, Vector3(1.4, 0.15, 0.8), Vector3(-5.6, 1.15, -12.0), Color(1.0, 0.5, 0.1), false, 2.5)
	Builder.box(self, Vector3(0.9, 3.0, 0.9), Vector3(-5.6, 2.6, -12.4), Color(0.35, 0.35, 0.38))
	var fire := OmniLight3D.new()
	fire.position = Vector3(-5.6, 1.8, -11.4)
	fire.light_color = Color(1.0, 0.55, 0.2)
	fire.light_energy = 2.5
	fire.omni_range = 9.0
	add_child(fire)
	# meja pelayanan
	Builder.box(self, Vector3(5, 1.0, 0.8), Vector3(4.0, 0.5, -5.2), Color(0.5, 0.35, 0.2), true)
	Builder.box(self, Vector3(5.3, 0.1, 1.1), Vector3(4.0, 1.05, -5.2), Color(0.62, 0.45, 0.28))
	_add_interact("counter", Vector3(3.0, 0, -3.8), false, false)
	# kasur
	Builder.box(self, Vector3(1.4, 0.4, 2.4), Vector3(5.6, 0.2, -11.6), Color(0.45, 0.3, 0.18), true)
	Builder.box(self, Vector3(1.3, 0.2, 2.2), Vector3(5.6, 0.5, -11.6), Color(0.75, 0.25, 0.25))
	Builder.box(self, Vector3(1.0, 0.15, 0.5), Vector3(5.6, 0.65, -12.4), Color(0.95, 0.95, 0.95))
	_add_interact("bed", Vector3(4.2, 0, -10.0), false, true)
	# pedang pajangan di dinding
	for i in 3:
		var x := -1.2 + i * 1.6
		Builder.box(self, Vector3(0.12, 1.3, 0.04), Vector3(x, 2.3, -12.95), Color(0.75, 0.78, 0.82))
		Builder.box(self, Vector3(0.5, 0.08, 0.06), Vector3(x, 1.6, -12.95), Color(0.5, 0.35, 0.15))
	# peti
	Builder.box(self, Vector3(0.9, 0.9, 0.9), Vector3(-0.5, 0.45, -12.2), Color(0.5, 0.36, 0.2), true)
	Builder.box(self, Vector3(0.8, 0.8, 0.8), Vector3(0.6, 0.4, -12.3), Color(0.55, 0.4, 0.22), true)

	# rumah tetangga
	Builder.house(self, Vector3(-18, 0, -6), Vector3(6, 3, 5), Color(0.85, 0.8, 0.7), Color(0.7, 0.25, 0.2))
	Builder.house(self, Vector3(18, 0, -8), Vector3(5, 3, 5), Color(0.8, 0.75, 0.65), Color(0.25, 0.4, 0.6))
	Builder.house(self, Vector3(-20, 0, 14), Vector3(5, 3, 5), Color(0.85, 0.82, 0.72), Color(0.55, 0.3, 0.2))

	# pohon & batu (acak, tetap sama tiap main)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 40:
		var p := Vector3(rng.randf_range(-33, 33), 0, rng.randf_range(-33, 33))
		if absf(p.x) < 10.0 and p.z > -14.0 and p.z < 26.0:
			continue
		if absf(p.x) > 14.0 and absf(p.x) < 24.0 and p.z > -12.0 and p.z < 18.0:
			continue
		Builder.tree(self, p, rng.randf_range(0.8, 1.4))
	for i in 12:
		var p := Vector3(rng.randf_range(-33, 33), 0, rng.randf_range(-33, 33))
		if absf(p.x) < 6.0 and p.z > -14.0:
			continue
		Builder.rock(self, p, rng.randf_range(0.6, 1.3))

	# gerbang ke hutan
	Builder.box(self, Vector3(0.8, 3.4, 0.8), Vector3(-2.4, 1.7, 24), Color(0.5, 0.5, 0.52), true)
	Builder.box(self, Vector3(0.8, 3.4, 0.8), Vector3(2.4, 1.7, 24), Color(0.5, 0.5, 0.52), true)
	Builder.box(self, Vector3(6.0, 0.7, 0.8), Vector3(0, 3.5, 24), Color(0.4, 0.27, 0.15))
	var gs := Label3D.new()
	gs.text = "HUTAN"
	gs.font_size = 72
	gs.pixel_size = 0.01
	gs.position = Vector3(0, 3.5, 23.55)
	gs.rotation.y = PI
	gs.modulate = Color(1, 0.85, 0.5)
	add_child(gs)
	_add_interact("gate", Vector3(0, 0, 21.5), false, true)


# ---------- hutan berburu ----------
func _build_wild() -> void:
	Builder.box(self, Vector3(90, 0.5, 90), WILD + Vector3(0, -0.25, 0), Color(0.22, 0.42, 0.24), true)
	Builder.wall(self, Vector3(1, 10, 92), WILD + Vector3(45.5, 5, 0))
	Builder.wall(self, Vector3(1, 10, 92), WILD + Vector3(-45.5, 5, 0))
	Builder.wall(self, Vector3(92, 10, 1), WILD + Vector3(0, 5, 45.5))
	Builder.wall(self, Vector3(92, 10, 1), WILD + Vector3(0, 5, -45.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	for i in 70:
		var p := Vector3(rng.randf_range(-43, 43), 0, rng.randf_range(-43, 43))
		if Vector2(p.x, p.z - 31.0).length() < 8.0:
			continue
		Builder.tree(self, WILD + p, rng.randf_range(0.9, 1.6))
	for i in 25:
		var p := Vector3(rng.randf_range(-43, 43), 0, rng.randf_range(-43, 43))
		if Vector2(p.x, p.z - 31.0).length() < 8.0:
			continue
		Builder.rock(self, WILD + p, rng.randf_range(0.7, 1.8))
	# batu portal pulang
	Builder.box(self, Vector3(1.6, 1.6, 1.6), WILD + Vector3(0, 0.8, 36), Color(0.5, 0.5, 0.55), true)
	Builder.box(self, Vector3(0.6, 1.2, 0.6), WILD + Vector3(0, 2.2, 36), Color(0.3, 0.6, 1.0), false, 2.5)
	_add_interact("home", WILD + Vector3(0, 0, 33.6), true, true)
