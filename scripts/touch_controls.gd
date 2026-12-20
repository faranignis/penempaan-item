extends Control
# Joystick virtual (separuh kiri layar) dan geser kamera (separuh kanan layar).

signal moved(v: Vector2)
signal looked(dx: float)

const RADIUS := 90.0

var enabled := true
var blockers: Array = []
var move_idx := -1
var look_idx := -1
var base := Vector2.ZERO
var knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func reset() -> void:
	move_idx = -1
	look_idx = -1
	moved.emit(Vector2.ZERO)
	queue_redraw()


func _blocked(pos: Vector2) -> bool:
	for b in blockers:
		if b.visible and b.get_global_rect().has_point(pos):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _blocked(event.position):
				return
			var half := get_viewport_rect().size.x * 0.45
			if event.position.x < half and move_idx == -1:
				move_idx = event.index
				base = event.position
				knob = event.position
				queue_redraw()
			elif event.position.x >= half and look_idx == -1:
				look_idx = event.index
		else:
			if event.index == move_idx:
				move_idx = -1
				moved.emit(Vector2.ZERO)
				queue_redraw()
			elif event.index == look_idx:
				look_idx = -1
	elif event is InputEventScreenDrag:
		if event.index == move_idx:
			var d: Vector2 = event.position - base
			if d.length() > RADIUS:
				d = d.normalized() * RADIUS
			knob = base + d
			moved.emit(d / RADIUS)
			queue_redraw()
		elif event.index == look_idx:
			looked.emit(event.relative.x)


func _draw() -> void:
	if not enabled:
		return
	if move_idx != -1:
		draw_circle(base, RADIUS, Color(1, 1, 1, 0.12))
		draw_circle(knob, 38.0, Color(1, 1, 1, 0.35))
	else:
		var sz := get_viewport_rect().size
		draw_circle(Vector2(170, sz.y - 150), RADIUS, Color(1, 1, 1, 0.06))
