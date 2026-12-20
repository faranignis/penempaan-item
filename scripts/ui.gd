extends CanvasLayer
# Semua UI dibangun lewat kode: HUD, tombol sentuh, panel tempa/pelayanan/tas.

const TouchControls = preload("res://scripts/touch_controls.gd")
const BAR_W := 600.0

signal action_pressed
signal attack_pressed
signal move_changed(v: Vector2)
signal look_delta(dx: float)
signal panel_changed(open: bool)

var root: Control
var touch
var top_label: Label
var weapon_label: Label
var hp_bar: ProgressBar
var toast_label: Label
var action_btn: Button
var attack_btn: Button
var panel: PanelContainer
var panel_box: VBoxContainer
var panel_open := false
var _toast_tween: Tween
var _use_artifact := false

var _mg_active := false
var _mg_round := 0
var _mg_rounds := 5
var _mg_scores: Array = []
var _mg_t := 0.0
var _mg_marker: ColorRect
var _mg_info: Label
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

	# HUD kiri atas
	var tl := VBoxContainer.new()
	tl.position = Vector2(16, 10)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tl)
	top_label = Label.new()
	tl.add_child(top_label)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(280, 22)
	hp_bar.show_percentage = false
	hp_bar.max_value = 100
	hp_bar.value = 100
	tl.add_child(hp_bar)
	weapon_label = Label.new()
	tl.add_child(weapon_label)

	# tombol kanan atas
	var topr := HBoxContainer.new()
	topr.add_theme_constant_override("separation", 10)
	root.add_child(topr)
	topr.add_child(_btn("Tas", open_inventory.bind("")))
	topr.add_child(_btn("Simpan", _save))
	_anchor_tr(topr, 250, 56, 16, 10)

	# tombol aksi kanan bawah
	action_btn = _btn("", func(): action_pressed.emit())
	action_btn.visible = false
	root.add_child(action_btn)
	_anchor_br(action_btn, 320, 84, 24, 140)
	attack_btn = _btn("SERANG", func(): attack_pressed.emit())
	attack_btn.visible = false
	root.add_child(attack_btn)
	_anchor_br(attack_btn, 260, 100, 24, 24)

	touch.blockers = [topr, action_btn, attack_btn]

	# toast
	toast_label = Label.new()
	toast_label.anchor_left = 0.12
	toast_label.anchor_right = 0.88
	toast_label.anchor_top = 0.12
	toast_label.anchor_bottom = 0.12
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
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func set_prompt(t: String) -> void:
	if t == "" or panel_open:
		action_btn.visible = false
	else:
		action_btn.visible = true
		action_btn.text = t


func set_attack_visible(v: bool) -> void:
	attack_btn.visible = v and not panel_open


func set_hp(h: int, m: int) -> void:
	hp_bar.max_value = m
	hp_bar.value = h


func _process(delta: float) -> void:
	top_label.text = "Hari %d  %02d:%02d    Emas: %d\nPandai Besi Lv %d  (XP %d/%d)" % [
		GS.day, int(GS.hour), int((GS.hour - floorf(GS.hour)) * 60.0), GS.gold,
		GS.level, GS.xp, GS.xp_needed()]
	var w = GS.best_weapon()
	if w == null:
		weapon_label.text = "Senjata: tangan kosong"
	else:
		weapon_label.text = "Senjata: %s  (dur %d)" % [w["name"], w["dur"]]
	if _mg_active:
		_mg_t += delta * (0.7 + _mg_round * 0.18)
		_mg_marker.position.x = pingpong(_mg_t, 1.0) * (BAR_W - 8.0)


# ---------- panel ----------
func _open_panel(title: String) -> VBoxContainer:
	if panel != null:
		panel.queue_free()
		panel = null
	_mg_active = false
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 560)
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 16)
	panel.add_child(m)
	panel_box = VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 10)
	m.add_child(panel_box)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", Color(1, 0.8, 0.35))
	panel_box.add_child(t)
	if not panel_open:
		panel_open = true
		touch.enabled = false
		touch.reset()
		panel_changed.emit(true)
	action_btn.visible = false
	attack_btn.visible = false
	return panel_box


func close_panel() -> void:
	_mg_active = false
	if panel != null:
		panel.queue_free()
		panel = null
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
	box.add_child(_lbl("Bahan: " + GS.mats_text(GS.mats)))
	_close_btn(box)


func _start_forge(rname: String) -> void:
	if not GS.can_craft(rname):
		return
	var blessed := false
	if _use_artifact and GS.take_artifact():
		blessed = true
	GS.pay_mats(rname)
	_run_minigame("Menempa " + rname, 5, _after_forge.bind(rname, blessed))


func _after_forge(avg: float, rname: String, blessed: bool) -> void:
	var bonus := 8.0 if blessed else 0.0
	var q := clampi(int(avg + GS.level * 1.5 + bonus), 5, 100)
	GS.craft(rname, q, blessed)
	var extra := " (berkah artefak)" if blessed else ""
	open_forge("Jadi! %s kualitas %d%s" % [rname, q, extra])
	GS.advance(1.0)


func _start_repair_own(item_id: int) -> void:
	if not GS.use_mat("besi", 1):
		return
	_run_minigame("Memperbaiki barang", 3, _after_repair_own.bind(item_id))


func _after_repair_own(avg: float, item_id: int) -> void:
	var m: String = GS.repair_item(item_id, avg)
	open_forge(m)
	GS.advance(0.5)


# ---------- minigame menempa ----------
func _zone_width() -> float:
	return 0.22 + minf(float(GS.level), 10.0) * 0.012


func _run_minigame(title: String, rounds: int, done: Callable) -> void:
	var box := _open_panel(title)
	_mg_rounds = rounds
	_mg_round = 0
	_mg_scores = []
	_mg_t = randf() * 2.0
	_mg_done = done
	_mg_info = _lbl("Tekan PALU! saat penanda putih ada di zona emas.  (pukulan 1/%d)" % rounds)
	box.add_child(_mg_info)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 40)
	box.add_child(spacer)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(BAR_W, 48)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.12, 0.1)
	bg.size = Vector2(BAR_W, 48)
	bar.add_child(bg)
	var zw := _zone_width()
	var zone := ColorRect.new()
	zone.color = Color(1, 0.75, 0.2)
	zone.size = Vector2(BAR_W * zw, 48)
	zone.position = Vector2(BAR_W * (0.5 - zw / 2.0), 0)
	bar.add_child(zone)
	_mg_marker = ColorRect.new()
	_mg_marker.color = Color(1, 1, 1)
	_mg_marker.size = Vector2(8, 48)
	bar.add_child(_mg_marker)
	box.add_child(bar)
	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer2)
	var hit := Button.new()
	hit.text = "PALU!"
	hit.custom_minimum_size = Vector2(0, 120)
	hit.add_theme_font_size_override("font_size", 40)
	hit.pressed.connect(_mg_hit)
	box.add_child(hit)
	_mg_active = true


func _mg_hit() -> void:
	if not _mg_active:
		return
	var p := pingpong(_mg_t, 1.0)
	var err := absf(p - 0.5) * 2.0
	var zw := _zone_width()
	var score := clampf(100.0 * (1.0 - err / (zw * 2.5)), 0.0, 100.0)
	_mg_scores.append(score)
	_mg_round += 1
	var fb := "Meleset!"
	if score > 85.0:
		fb = "SEMPURNA!"
	elif score > 60.0:
		fb = "Bagus"
	elif score > 35.0:
		fb = "Kurang pas"
	if _mg_round >= _mg_rounds:
		_mg_active = false
		var total := 0.0
		for s in _mg_scores:
			total += float(s)
		_mg_done.call(total / float(_mg_scores.size()))
	else:
		_mg_info.text = "%s   (pukulan %d/%d)" % [fb, _mg_round + 1, _mg_rounds]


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
	box.add_child(_lbl("Bahan: " + GS.mats_text(GS.mats)))
	_close_btn(box)


func _do_serve_buy(cid: int) -> void:
	var m: String = GS.serve_buy(cid)
	open_counter(m)


func _start_repair_customer(cid: int) -> void:
	if not GS.use_mat("besi", 1):
		return
	_run_minigame("Servis barang pelanggan", 3, _after_repair_customer.bind(cid))


func _after_repair_customer(avg: float, cid: int) -> void:
	var m: String = GS.finish_repair(cid, avg)
	open_counter(m)
	GS.advance(0.5)


# ---------- tas ----------
func open_inventory(msg: String = "") -> void:
	var box := _open_panel("Tas & Gudang")
	if msg != "":
		box.add_child(_lbl(msg, Color(0.6, 1, 0.6)))
	box.add_child(_lbl("Bahan: " + GS.mats_text(GS.mats)))
	box.add_child(_lbl("Artefak yang rusak laku murah. Perbaiki di landasan dulu agar harganya naik.", Color(0.8, 0.8, 0.8)))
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


func _do_sell(id: int) -> void:
	var m: String = GS.sell_item(id)
	open_inventory(m)
