extends CanvasLayer
# Semua UI dibangun lewat kode: HUD, tombol sentuh, panel tempa/pelayanan/tas/toko,
# dan overlay minigame menempa (kamera FPS diatur oleh main.gd lewat sinyal forge_view).

const TouchControls = preload("res://scripts/touch_controls.gd")
const BAR_W := 640.0
const MAT_COLORS := {
	"besi": Color(0.72, 0.74, 0.8),
	"kayu": Color(0.6, 0.42, 0.22),
	"kulit": Color(0.78, 0.6, 0.38),
	"perak": Color(0.85, 0.92, 1.0),
}

signal action_pressed
signal attack_pressed
signal move_changed(v: Vector2)
signal look_delta(dx: float)
signal panel_changed(open: bool)
signal forge_view(on: bool, piece_type: String, progress: float)
signal forge_hit(score: float, round_idx: int, rounds: int)

var root: Control
var hud: Control
var touch
var left_col: VBoxContainer
var name_label: Label
var lvl_label: Label
var hp_bar: ProgressBar
var xp_bar: ProgressBar
var weapon_label: Label
var gold_label: Label
var time_label: Label
var objective_label: Label
var toast_label: Label
var action_btn: Button
var attack_btn: Button
var panel: PanelContainer
var panel_box: VBoxContainer
var panel_open := false
var _mat_count := {}
var _toast_tween: Tween
var _use_artifact := false

var mg_root: Control
var _mg_active := false
var _mg_round := 0
var _mg_rounds := 5
var _mg_scores: Array = []
var _mg_t := 0.0
var _mg_marker: ColorRect
var _mg_zone_w := 0.25
var _mg_info: Label
var _mg_title: Label
var _mg_title_text := ""
var _mg_done: Callable


func _ready() -> void:
	layer = 5
	var th := Theme.new()
	th.default_font_size = 22
	root = Control.new()
	root.theme = th
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	touch = TouchControls.new()
	root.add_child(touch)
	touch.moved.connect(func(v): move_changed.emit(v))
	touch.looked.connect(func(dx): look_delta.emit(dx))

	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_left_column()
	_build_top_right()

	# tombol aksi kanan bawah
	action_btn = _btn("", func(): action_pressed.emit())
	action_btn.visible = false
	hud.add_child(action_btn)
	_anchor_br(action_btn, 320, 84, 24, 140)
	attack_btn = _btn("SERANG", func(): attack_pressed.emit())
	attack_btn.visible = false
	hud.add_child(attack_btn)
	_anchor_br(attack_btn, 260, 100, 24, 24)

	# tujuan (petunjuk) di tengah atas
	objective_label = Label.new()
	objective_label.anchor_left = 0.25
	objective_label.anchor_right = 0.75
	objective_label.anchor_top = 0.0
	objective_label.anchor_bottom = 0.0
	objective_label.offset_left = 0
	objective_label.offset_right = 0
	objective_label.offset_top = 8
	objective_label.offset_bottom = 70
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 20)
	objective_label.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 6)
	objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(objective_label)

	touch.blockers = [left_col, gold_label.get_parent(), action_btn, attack_btn]

	# toast
	toast_label = Label.new()
	toast_label.anchor_left = 0.2
	toast_label.anchor_right = 0.8
	toast_label.anchor_top = 0.16
	toast_label.anchor_bottom = 0.16
	toast_label.offset_left = 0
	toast_label.offset_right = 0
	toast_label.offset_top = 0
	toast_label.offset_bottom = 60
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.add_theme_font_size_override("font_size", 26)
	toast_label.add_theme_color_override("font_outline_color", Color.BLACK)
	toast_label.add_theme_constant_override("outline_size", 8)
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.modulate.a = 0.0
	root.add_child(toast_label)


# ---------- HUD ----------
func _card(parent: Control, min_w: float) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(min_w, 0)
	parent.add_child(pc)
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 10)
	pc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	return v


func _bar(col: Color, h: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(250, h)
	b.show_percentage = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	b.add_theme_stylebox_override("fill", sb)
	return b


func _build_left_column() -> void:
	left_col = VBoxContainer.new()
	left_col.position = Vector2(14, 10)
	left_col.add_theme_constant_override("separation", 8)
	hud.add_child(left_col)

	# kartu nickname
	var nc := _card(left_col, 270)
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 26)
	name_label.add_theme_color_override("font_color", Color(1, 0.82, 0.38))
	nc.add_child(name_label)
	lvl_label = Label.new()
	lvl_label.add_theme_font_size_override("font_size", 18)
	nc.add_child(lvl_label)
	hp_bar = _bar(Color(0.85, 0.2, 0.2), 18)
	hp_bar.max_value = 100
	hp_bar.value = 100
	nc.add_child(hp_bar)
	xp_bar = _bar(Color(0.3, 0.6, 1.0), 8)
	nc.add_child(xp_bar)

	# tombol Toko dan Tas
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	left_col.add_child(row)
	var sb := _btn("Toko", open_store)
	sb.custom_minimum_size = Vector2(131, 56)
	row.add_child(sb)
	var bb := _btn("Tas", open_inventory)
	bb.custom_minimum_size = Vector2(131, 56)
	row.add_child(bb)

	# kartu bahan
	var mc := _card(left_col, 270)
	var mt := Label.new()
	mt.text = "BAHAN"
	mt.add_theme_font_size_override("font_size", 16)
	mt.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	mc.add_child(mt)
	for k in GS.MAT_NAMES:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		var sw := ColorRect.new()
		sw.color = MAT_COLORS.get(k, Color.WHITE)
		sw.custom_minimum_size = Vector2(18, 18)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(sw)
		var nm := Label.new()
		nm.text = GS.MAT_NAMES[k]
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(nm)
		var cnt := Label.new()
		cnt.text = "0"
		_mat_count[k] = cnt
		r.add_child(cnt)
		mc.add_child(r)
	weapon_label = Label.new()
	weapon_label.add_theme_font_size_override("font_size", 17)
	weapon_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	mc.add_child(weapon_label)


func _build_top_right() -> void:
	var tc := VBoxContainer.new()
	tc.add_theme_constant_override("separation", 6)
	hud.add_child(tc)
	gold_label = Label.new()
	gold_label.add_theme_font_size_override("font_size", 30)
	gold_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_label.add_theme_color_override("font_outline_color", Color.BLACK)
	gold_label.add_theme_constant_override("outline_size", 6)
	tc.add_child(gold_label)
	time_label = Label.new()
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	time_label.add_theme_color_override("font_outline_color", Color.BLACK)
	time_label.add_theme_constant_override("outline_size", 6)
	tc.add_child(time_label)
	var sv := _btn("Simpan", _save)
	sv.custom_minimum_size = Vector2(150, 48)
	sv.size_flags_horizontal = Control.SIZE_SHRINK_END
	tc.add_child(sv)
	_anchor_tr(tc, 250, 140, 14, 10)


# ---------- util ----------
func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(110, 56)
	b.pressed.connect(cb)
	return b


func _anchor_br(c: Control, w: float, h: float, mx: float, my: float) -> void:
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_right = -mx
	c.offset_left = -mx - w
	c.offset_bottom = -my
	c.offset_top = -my - h


func _anchor_tr(c: Control, w: float, h: float, mx: float, my: float) -> void:
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 0.0
	c.anchor_bottom = 0.0
	c.offset_right = -mx
	c.offset_left = -mx - w
	c.offset_top = my
	c.offset_bottom = my + h


func _lbl(t: String, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(700, 0)
	return l


func _save() -> void:
	GS.save_game()
	toast("Game tersimpan.")


func toast(t: String) -> void:
	toast_label.text = t
	toast_label.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.8)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func set_prompt(t: String) -> void:
	if t == "" or panel_open:
		action_btn.visible = false
	else:
		action_btn.visible = true
		action_btn.text = t


func set_attack_visible(v: bool) -> void:
	attack_btn.visible = v and not panel_open


func set_objective(t: String) -> void:
	objective_label.text = t


func set_hp(h: int, m: int) -> void:
	hp_bar.max_value = m
	hp_bar.value = h


func _process(delta: float) -> void:
	name_label.text = GS.nickname
	lvl_label.text = "Pandai Besi Lv %d   (XP %d/%d)" % [GS.level, GS.xp, GS.xp_needed()]
	xp_bar.max_value = GS.xp_needed()
	xp_bar.value = GS.xp
	gold_label.text = "Emas  %d" % GS.gold
	time_label.text = "Hari %d   %02d:%02d" % [GS.day, int(GS.hour), int((GS.hour - floorf(GS.hour)) * 60.0)]
	for k in _mat_count:
		_mat_count[k].text = str(int(GS.mats.get(k, 0)))
	var w = GS.best_weapon()
	if w == null:
		weapon_label.text = "Senjata: tangan kosong"
	else:
		weapon_label.text = "Senjata: %s (dur %d)" % [w["name"], w["dur"]]
	touch.enabled = not panel_open
	if _mg_active:
		_mg_t += delta * (0.7 + _mg_round * 0.18)
		_mg_marker.position.x = pingpong(_mg_t, 1.0) * (BAR_W - 8.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and panel_open and mg_root == null:
		close_panel()


func _unhandled_key_input(event: InputEvent) -> void:
	if panel_open and mg_root == null and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_panel()
		return
	if _mg_active and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_mg_hit()


# ---------- panel ----------
func _free_panel_node() -> void:
	if panel != null:
		panel.queue_free()
		panel = null


func _open_panel(title: String) -> VBoxContainer:
	_free_panel_node()
	_clear_mg()
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 560)
	root.add_child(panel)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -410
	panel.offset_right = 410
	panel.offset_top = -290
	panel.offset_bottom = 290
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 16)
	panel.add_child(m)
	panel_box = VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 10)
	m.add_child(panel_box)
	var head := HBoxContainer.new()
	panel_box.add_child(head)
	var t := Label.new()
	t.text = title
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", Color(1, 0.8, 0.35))
	head.add_child(t)
	var xb := _btn("X", close_panel)
	xb.custom_minimum_size = Vector2(76, 56)
	head.add_child(xb)
	if not panel_open:
		panel_open = true
		touch.enabled = false
		touch.reset()
		panel_changed.emit(true)
	action_btn.visible = false
	attack_btn.visible = false
	return panel_box


func close_panel() -> void:
	_clear_mg()
	_free_panel_node()
	if panel_open:
		panel_open = false
		touch.enabled = true
		touch.reset()
		panel_changed.emit(false)


func _scroll(box: VBoxContainer) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 240)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	return list


func _close_btn(box: VBoxContainer) -> void:
	var b := _btn("Tutup", close_panel)
	b.custom_minimum_size = Vector2(0, 60)
	box.add_child(b)


# ---------- landasan tempa ----------
func open_forge(result_msg: String = "") -> void:
	var box := _open_panel("Landasan Tempa")
	if result_msg != "":
		box.add_child(_lbl(result_msg, Color(0.6, 1, 0.6)))
	var arts := GS.count_artifacts_intact()
	if arts > 0:
		var cb := CheckBox.new()
		cb.text = "Pakai artefak sebagai inti tempa (kualitas +8, nilai x1.6)  [punya %d]" % arts
		cb.button_pressed = _use_artifact
		cb.toggled.connect(func(v): _use_artifact = v)
		box.add_child(cb)
	var list := _scroll(box)
	list.add_child(_lbl("— Tempa baru —", Color(1, 0.8, 0.35)))
	for rname in GS.RECIPES:
		var r: Dictionary = GS.RECIPES[rname]
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 56)
		if GS.level < int(r["level"]):
			b.text = "%s  (butuh Lv %d)" % [rname, r["level"]]
			b.disabled = true
		else:
			b.text = "%s   bahan: %s" % [rname, GS.mats_text(r["mats"])]
			b.disabled = not GS.can_craft(rname)
		b.pressed.connect(_start_forge.bind(rname))
		list.add_child(b)
	list.add_child(_lbl("— Perbaiki barangmu (butuh 1 Besi) —", Color(1, 0.8, 0.35)))
	var any_broken := false
	for it in GS.items:
		if int(it["dur"]) < int(it["max_dur"]):
			any_broken = true
			var b2 := Button.new()
			b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b2.custom_minimum_size = Vector2(0, 56)
			b2.text = "%s  (dur %d/%d)" % [it["name"], it["dur"], it["max_dur"]]
			b2.disabled = int(GS.mats.get("besi", 0)) < 1
			b2.pressed.connect(_start_repair_own.bind(int(it["id"])))
			list.add_child(b2)
	if not any_broken:
		list.add_child(_lbl("Tidak ada barang yang perlu diperbaiki."))
	box.add_child(_lbl("Kurang bahan? Beli di Toko (tombol kiri atas).", Color(0.8, 0.8, 0.8)))
	_close_btn(box)


func _start_forge(rname: String) -> void:
	if not GS.can_craft(rname):
		return
	var blessed := false
	if _use_artifact and GS.take_artifact():
		blessed = true
	GS.pay_mats(rname)
	var ptype: String = GS.RECIPES[rname]["type"]
	_run_minigame("Menempa " + rname, 5, _after_forge.bind(rname, blessed), ptype, 0.0)


func _after_forge(avg: float, rname: String, blessed: bool) -> void:
	var bonus := 8.0 if blessed else 0.0
	var q := clampi(int(avg + GS.level * 1.5 + bonus), 5, 100)
	GS.craft(rname, q, blessed)
	var extra := " (berkah artefak)" if blessed else ""
	open_forge("Jadi! %s kualitas %d%s" % [rname, q, extra])
	GS.advance(1.0)


func _start_repair_own(item_id: int) -> void:
	var idx := GS.item_index(item_id)
	if idx == -1 or not GS.use_mat("besi", 1):
		return
	var ptype: String = GS.items[idx]["type"]
	_run_minigame("Memperbaiki barang", 3, _after_repair_own.bind(item_id), ptype, 0.4)


func _after_repair_own(avg: float, item_id: int) -> void:
	var m: String = GS.repair_item(item_id, avg)
	open_forge(m)
	GS.advance(0.5)


# ---------- minigame menempa (kamera FPS diatur main.gd) ----------
func _zone_width() -> float:
	return 0.22 + minf(float(GS.level), 10.0) * 0.012


func _run_minigame(title: String, rounds: int, done: Callable, piece_type: String, start_progress: float) -> void:
	_free_panel_node()
	_clear_mg()
	_mg_rounds = rounds
	_mg_round = 0
	_mg_scores = []
	_mg_t = randf() * 2.0
	_mg_done = done
	_mg_title_text = title
	_mg_zone_w = _zone_width()
	hud.visible = false

	mg_root = Control.new()
	mg_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mg_root)
	mg_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ketuk di mana saja untuk memalu (tak terlihat)
	var tap := Button.new()
	tap.flat = true
	tap.modulate = Color(1, 1, 1, 0)
	mg_root.add_child(tap)
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.button_down.connect(_mg_hit)

	_mg_title = Label.new()
	_mg_title.anchor_left = 0.1
	_mg_title.anchor_right = 0.9
	_mg_title.offset_left = 0
	_mg_title.offset_right = 0
	_mg_title.offset_top = 14
	_mg_title.offset_bottom = 64
	_mg_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mg_title.add_theme_font_size_override("font_size", 34)
	_mg_title.add_theme_color_override("font_outline_color", Color.BLACK)
	_mg_title.add_theme_constant_override("outline_size", 8)
	_mg_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg_root.add_child(_mg_title)

	_mg_info = Label.new()
	_mg_info.anchor_left = 0.2
	_mg_info.anchor_right = 0.8
	_mg_info.anchor_top = 0.28
	_mg_info.anchor_bottom = 0.28
	_mg_info.offset_left = 0
	_mg_info.offset_right = 0
	_mg_info.offset_top = 0
	_mg_info.offset_bottom = 70
	_mg_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mg_info.add_theme_font_size_override("font_size", 46)
	_mg_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_mg_info.add_theme_constant_override("outline_size", 10)
	_mg_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mg_info.text = "Ketuk saat penanda di zona emas!"
	_mg_info.add_theme_font_size_override("font_size", 30)
	mg_root.add_child(_mg_info)

	var bar := Control.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -BAR_W / 2.0
	bar.offset_right = BAR_W / 2.0
	bar.offset_top = -190
	bar.offset_bottom = -142
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg_root.add_child(bar)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.08, 0.07, 0.85)
	bg.size = Vector2(BAR_W, 48)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bg)
	var zone := ColorRect.new()
	zone.color = Color(1, 0.75, 0.2)
	zone.size = Vector2(BAR_W * _mg_zone_w, 48)
	zone.position = Vector2(BAR_W * (0.5 - _mg_zone_w / 2.0), 0)
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(zone)
	var perfect := ColorRect.new()
	perfect.color = Color(1, 0.95, 0.6)
	perfect.size = Vector2(BAR_W * _mg_zone_w * 0.3, 48)
	perfect.position = Vector2(BAR_W * (0.5 - _mg_zone_w * 0.15), 0)
	perfect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(perfect)
	_mg_marker = ColorRect.new()
	_mg_marker.color = Color(1, 1, 1)
	_mg_marker.size = Vector2(8, 48)
	_mg_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_mg_marker)

	var hit := Button.new()
	hit.text = "PALU!"
	hit.add_theme_font_size_override("font_size", 42)
	mg_root.add_child(hit)
	_anchor_br(hit, 300, 130, 30, 24)
	hit.button_down.connect(_mg_hit)

	_mg_update_title()
	forge_view.emit(true, piece_type, start_progress)
	_mg_active = true


func _mg_update_title() -> void:
	_mg_title.text = "%s   (%d/%d)" % [_mg_title_text, mini(_mg_round + 1, _mg_rounds), _mg_rounds]


func _clear_mg() -> void:
	_mg_active = false
	if mg_root != null:
		mg_root.queue_free()
		mg_root = null
		hud.visible = true
		forge_view.emit(false, "", 0.0)


func _mg_hit() -> void:
	if not _mg_active:
		return
	var p := pingpong(_mg_t, 1.0)
	var err := absf(p - 0.5) * 2.0
	var score := clampf(100.0 * (1.0 - err / (_mg_zone_w * 2.5)), 0.0, 100.0)
	_mg_scores.append(score)
	_mg_round += 1
	forge_hit.emit(score, _mg_round, _mg_rounds)
	var fb := "Meleset!"
	var col := Color(1, 0.4, 0.4)
	if score > 85.0:
		fb = "SEMPURNA!"
		col = Color(1, 0.95, 0.4)
	elif score > 60.0:
		fb = "Bagus!"
		col = Color(0.6, 1, 0.5)
	elif score > 35.0:
		fb = "Kurang pas"
		col = Color(1, 0.75, 0.4)
	_mg_info.text = fb
	_mg_info.add_theme_font_size_override("font_size", 56)
	_mg_info.add_theme_color_override("font_color", col)
	if _mg_round >= _mg_rounds:
		_mg_active = false
		var total := 0.0
		for s in _mg_scores:
			total += float(s)
		_finish_mg(total / float(_mg_scores.size()))
	else:
		_mg_update_title()


func _finish_mg(avg: float) -> void:
	await get_tree().create_timer(0.9).timeout
	if mg_root == null:
		return
	_clear_mg()
	_mg_done.call(avg)


# ---------- meja pelayanan ----------
func open_counter(msg: String = "") -> void:
	var box := _open_panel("Meja Pelayanan")
	if msg != "":
		box.add_child(_lbl(msg, Color(0.6, 1, 0.6)))
	if GS.customers.is_empty():
		box.add_child(_lbl("Belum ada pelanggan. Tidur di kasur untuk memulai hari baru."))
	var list := _scroll(box)
	for c in GS.customers:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 70)
		var cid := int(c["id"])
		if c["kind"] == "buy":
			l.text = "%s mencari %s kualitas minimal %d.\nBayar %d emas." % [c["npc"], c["want_name"], c["min_q"], c["offer"]]
			b.text = "Jual"
			b.disabled = GS.find_item_for(c) == -1
			b.pressed.connect(_do_serve_buy.bind(cid))
		else:
			var it: Dictionary = c["item"]
			l.text = "%s membawa %s (kualitas %d, dur %d/100).\nUpah %d emas, butuh 1 Besi." % [c["npc"], it["name"], it["quality"], it["dur"], c["fee"]]
			b.text = "Perbaiki"
			b.disabled = int(GS.mats.get("besi", 0)) < 1
			b.pressed.connect(_start_repair_customer.bind(cid))
		row.add_child(l)
		row.add_child(b)
		list.add_child(row)
	box.add_child(_lbl("Tombol Jual aktif kalau tasmu punya barang yang cocok.", Color(0.8, 0.8, 0.8)))
	_close_btn(box)


func _do_serve_buy(cid: int) -> void:
	var m: String = GS.serve_buy(cid)
	open_counter(m)


func _start_repair_customer(cid: int) -> void:
	var ci := GS.customer_index(cid)
	if ci == -1 or not GS.use_mat("besi", 1):
		return
	var ptype: String = GS.customers[ci]["item"]["type"]
	_run_minigame("Servis barang pelanggan", 3, _after_repair_customer.bind(cid), ptype, 0.4)


func _after_repair_customer(avg: float, cid: int) -> void:
	var m: String = GS.finish_repair(cid, avg)
	open_counter(m)
	GS.advance(0.5)


# ---------- tas ----------
func open_inventory(msg: String = "") -> void:
	var box := _open_panel("Tas")
	if msg != "":
		box.add_child(_lbl(msg, Color(0.6, 1, 0.6)))
	var nrow := HBoxContainer.new()
	nrow.add_theme_constant_override("separation", 10)
	var nl := Label.new()
	nl.text = "Nama:"
	nrow.add_child(nl)
	var le := LineEdit.new()
	le.text = GS.nickname
	le.max_length = 16
	le.custom_minimum_size = Vector2(0, 48)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_submitted.connect(_set_nick)
	nrow.add_child(le)
	box.add_child(nrow)
	box.add_child(_lbl("Artefak rusak laku murah. Perbaiki di landasan dulu agar harganya naik.", Color(0.8, 0.8, 0.8)))
	var list := _scroll(box)
	if GS.items.is_empty():
		list.add_child(_lbl("Tas kosong. Tempa sesuatu atau berburu!"))
	for it in GS.items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var tag := ""
		if it["blessed"]:
			tag = " [berkah]"
		l.text = "%s%s\nKualitas %d   Dur %d/%d   Nilai %d" % [it["name"], tag, it["quality"], it["dur"], it["max_dur"], GS.item_value(it)]
		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 70)
		b.text = "Jual %d" % GS.sell_price(it)
		b.pressed.connect(_do_sell.bind(int(it["id"])))
		row.add_child(l)
		row.add_child(b)
		list.add_child(row)
	_close_btn(box)


func _set_nick(t: String) -> void:
	var n := t.strip_edges()
	if n == "":
		n = "Pandai Besi"
	GS.nickname = n
	toast("Nama diubah: " + n)


func _do_sell(id: int) -> void:
	var m: String = GS.sell_item(id)
	open_inventory(m)


# ---------- toko bahan ----------
func open_store(msg: String = "") -> void:
	var box := _open_panel("Toko Bahan")
	if msg != "":
		box.add_child(_lbl(msg, Color(0.6, 1, 0.6)))
	box.add_child(_lbl("Emas: %d" % GS.gold, Color(1, 0.85, 0.3)))
	var list := _scroll(box)
	for k in GS.MAT_NAMES:
		var price: int = int(GS.MAT_PRICE[k])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var sw := ColorRect.new()
		sw.color = MAT_COLORS.get(k, Color.WHITE)
		sw.custom_minimum_size = Vector2(22, 22)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sw)
		var l := Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text = "%s   %d emas / buah   (punya %d)" % [GS.MAT_NAMES[k], price, int(GS.mats.get(k, 0))]
		row.add_child(l)
		var b1 := _btn("+1", _do_buy.bind(k, 1))
		b1.custom_minimum_size = Vector2(90, 60)
		b1.disabled = GS.gold < price
		row.add_child(b1)
		var b5 := _btn("+5", _do_buy.bind(k, 5))
		b5.custom_minimum_size = Vector2(90, 60)
		b5.disabled = GS.gold < price * 5
		row.add_child(b5)
		list.add_child(row)
	box.add_child(_lbl("Bahan juga bisa didapat gratis dari berburu di Hutan.", Color(0.8, 0.8, 0.8)))
	_close_btn(box)


func _do_buy(k: String, n: int) -> void:
	var m: String = GS.buy_mat(k, n)
	open_store(m)
