extends VBoxContainer
## Presentation only: authored positions, native touch scrolling, bounded zoom.
signal step_selected(index: int, step: int)
signal checkpoint_requested
const UI = preload("res://src/ui/screens/intel/study_ui.gd")
const PathNode = preload("res://src/ui/screens/intel/lesson_path_node.gd")
const Study: GDScript = preload("res://src/ui/screens/intel/lesson_study_content.gd")
const WORLD: Vector2 = Vector2(1480, 720)
const HUB: Vector2 = Vector2(740, 350)
const POINTS: Array[Vector2] = [Vector2(220, 190), Vector2(740, 80), Vector2(1260, 190), Vector2(1260, 510), Vector2(740, 620), Vector2(220, 510)]
const SATELLITES: Array[Vector2] = [Vector2(72, 112), Vector2(200, 0), Vector2(72, 112), Vector2(72, 112), Vector2(200, 0), Vector2(72, 112)]
var nodes: Array[Button] = []
var _scroll: ScrollContainer
var _extent: Control
var _canvas: WebCanvas
var _zoom: float = 0.75
var _preferred_zoom: float = 0.75
var _focus: int = 0
var _reveal: Tween
var _checkpoint: Button
var _zoom_label: Label
var _toolbar: HBoxContainer
var _hint: Label
var _celebration: Tween
var _delivery: Delivery
var _path_hint: String = ""

# Draw above the buttons in map coordinates so the flight tracks zoom and touch scrolling.
class Delivery extends Control:
	const CYAN: Color = Color("4FE0D4")
	const GOLD: Color = Color("FFB648")
	const PAPER: Color = Color("F3ECD6")
	const INK: Color = Color("050B18")
	var origin: Vector2
	var destination: Vector2
	var checkpoint: bool
	var title: String
	var elapsed: float = 0.0:
		set(value):
			elapsed = value
			queue_redraw()

	func flight(t: float) -> Vector2:
		var arc: float = 64.0 if destination.y < HUB.y else -64.0
		return origin.lerp(destination,t)+Vector2(0,sin(PI*t)*arc)

	func _draw() -> void:
		var reduced: bool = SettingsService.reduced_motion
		var t: float = 2.0 if reduced else elapsed
		var arrival: float = smoothstep(0.72,1.03,t)
		if not reduced and t<1.52:
			var progress: float = smoothstep(0,0.82,t)
			if progress<1.0:
				for i: int in 10:
					var p: Vector2 = flight(maxf(0,progress-i*0.019))
					draw_circle(p,12-i,Color(CYAN,0.64-i*0.06))
			var radius: float = 84.0 if checkpoint else 60.0
			if t<1.02:
				draw_circle(destination,radius,INK)
				draw_arc(destination,radius,-PI/2,TAU*progress-PI/2,48,GOLD,4)
				var top: Vector2 = destination-Vector2(0,9+arrival*21)
				draw_arc(top,18,PI,TAU,12,PAPER,9)
				draw_line(top+Vector2(18,0),top+Vector2(18,13),PAPER,9)
				draw_line(top-Vector2(18,0),destination+Vector2(-18,6),PAPER,9)
				draw_rect(Rect2(destination-Vector2(29,3),Vector2(58,36)),GOLD)
				draw_circle(destination+Vector2(0,11),6,INK)
				draw_rect(Rect2(destination+Vector2(-3,12),Vector2(6,11)),INK)
			if progress<1.0:
				var at: Vector2 = flight(progress)
				draw_rect(Rect2(at-Vector2(34,24),Vector2(68,48)),INK)
				draw_rect(Rect2(at-Vector2(30,20),Vector2(60,40)),PAPER)
				draw_polyline(PackedVector2Array([at-Vector2(30,18),at+Vector2(0,3),at+Vector2(30,-18)]),INK,5)
				draw_rect(Rect2(at-Vector2(6,4),Vector2(12,12)),CYAN)
			if t>0.8:
				var burst: float = (t-0.8)/0.72
				draw_arc(destination,radius+burst*85,0,TAU,48,Color(CYAN,1-burst),6)
				for i: int in 36:
					var dir: Vector2 = Vector2.from_angle(i*2.4)
					var point: Vector2 = destination+dir*(radius+(1-pow(1-burst,3))*(50+17*(i%5)))
					point.y += burst*burst*42
					var ink: Color = [CYAN,GOLD,PAPER][i%3]
					draw_rect(Rect2(point,Vector2.ONE*(11-burst*9)),Color(ink,1-burst))

class CheckpointNode extends Button:
	var ready_for_test: bool = false
	var passed: bool = false
	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var color: Color = Color("#33D17A") if passed else Color("#4FE0D4")
		if not ready_for_test:
			color = Color("#335074")
		var points: PackedVector2Array = []
		for i: int in 6:
			points.append(center + Vector2.from_angle(TAU * float(i) / 6 - PI / 6) * 118)
		draw_colored_polygon(points, Color("#0E2A28") if ready_for_test else Color("#0A1730"))
		points.append(points[0])
		draw_polyline(points, Color(color, 0.12), 12)
		draw_polyline(points, color, 2)
		if has_focus() or is_hovered():
			draw_arc(center, 124, 0, TAU, 48, Color("#FFB648"), 2)
	func _ready() -> void:
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

class WebCanvas extends Control:
	var inbox: bool = false
	var active_index: int = 0
	var reveal: float = 1.0:
		set(value):
			reveal = value
			queue_redraw()
	var progress: int = 0
	var completed_indices: Array[int] = []
	var pulse: float = -1.0:
		set(value):
			pulse = value
			queue_redraw()
	var from_index: int = 0
	var ready_for_test: bool = false
	var passed: bool = false
	var clock: float = 0.0
	func sequence_point(index: int, amount: float) -> Vector2:
		var target: Vector2 = POINTS[index + 1] if index < 5 else HUB
		var point: Vector2 = POINTS[index].lerp(target, amount)
		# Bow the upper routes below the two labels beside lesson 2.
		if index < 2:
			point.y += sin(amount * PI) * 65.0
		return point
	func _process(delta: float) -> void:
		if (ready_for_test or inbox) and is_visible_in_tree() and not SettingsService.reduced_motion:
			clock += delta
			queue_redraw()
	func _draw() -> void:
		for x: int in range(20, int(WORLD.x), 40):
			for y: int in range(20, int(WORLD.y), 40):
				draw_rect(Rect2(x, y, 2, 2), Color("#173058"))
		var hub_ink: Color = Color("#33D17A") if passed else Color("#4FE0D4")
		for i: int in POINTS.size():
			var target: Vector2 = HUB.lerp(POINTS[i], reveal)
			if ready_for_test:
				draw_line(HUB, target, Color(hub_ink, 0.08), 12)
				draw_line(HUB, target, Color(hub_ink, 0.2), 6)
				draw_line(HUB, target, hub_ink, 2)
				if not SettingsService.reduced_motion and not passed:
					var travel: float = fmod(clock * 0.35, 1.0)
					var spark: Vector2 = target.lerp(HUB, travel)
					draw_circle(spark, 7, Color(hub_ink, 0.2))
					draw_circle(spark, 3, hub_ink)
			else:
				draw_line(HUB, target, Color("#173058"), 1)
				if inbox and i in completed_indices:
					draw_line(target,HUB,Color("33D17A",0.48),3)
					var transit: float = 0.5 if SettingsService.reduced_motion else fmod(clock*0.30+i*0.17,1.0)
					var mail: Vector2 = target.lerp(HUB,transit)
					draw_rect(Rect2(mail-Vector2(13,9),Vector2(26,18)),Color("8FF0E6"))
					draw_polyline(PackedVector2Array([mail-Vector2(13,9),mail+Vector2(0,1),mail+Vector2(13,-9)]),Color("0A1730"),3)
				if inbox and i == active_index:
					var glow: float = 0.5 if SettingsService.reduced_motion else sin(clock*3.0)*0.25+0.55
					draw_rect(Rect2(target-Vector2(142,55),Vector2(284,110)),Color("4FE0D4",glow),false,3)
			if i < 5:
				var color: Color = Color("#33D17A") if i in completed_indices else Color("#335074")
				var route: PackedVector2Array = []
				for n: int in 25:
					route.append(sequence_point(i, float(n) / 24.0 * reveal))
				draw_polyline(route, color, 3)
				var arrow: Vector2 = sequence_point(i, 0.5)
				var direction: Vector2 = (sequence_point(i, 0.52) - sequence_point(i, 0.48)).normalized()
				draw_polyline(PackedVector2Array([arrow - direction.rotated(-0.6) * 12, arrow, arrow - direction.rotated(0.6) * 12]), color, 3)
			for step: int in [1, 2]:
				draw_line(target, target + SATELLITES[i] * Vector2(-1 if step == 1 else 1, 1) * reveal, Color("#33D17A") if i in completed_indices else Color("#335074"), 2)
		draw_arc(HUB, 132, 0, TAU, 48, Color(hub_ink, 0.25) if ready_for_test else Color("#173058"), 2)
		for i: int in 6:
			var indicator: Vector2 = HUB + Vector2.from_angle(TAU * float(i) / 6 - PI / 2) * 142
			draw_circle(indicator, 5, hub_ink if i in completed_indices else Color("#173058"))
		if reveal < 1:
			for i: int in 16:
				var p: Vector2 = HUB + Vector2.from_angle(TAU * float(i) / 16) * (40 + reveal * 210)
				draw_rect(Rect2(p, Vector2(7, 7)), Color(0.31, 0.88, 0.83, 1.0 - reveal))
		if pulse >= 0.0:
			var position_on_path: Vector2 = sequence_point(from_index, pulse)
			draw_circle(position_on_path, 12, Color("#4FE0D4"))
			draw_circle(position_on_path, 5, Color("#F3ECD6"))

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var tools_row: HBoxContainer = HBoxContainer.new()
	_toolbar = tools_row
	add_child(tools_row)
	_hint = UI.label("LEARN  /  QUIZ  /  SIMULATE", 22, Color("#8FF0E6"))
	_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tools_row.add_child(_hint)
	tools_row.add_theme_constant_override("separation", 12)
	tools_row.add_child(UI.button("FOCUS", focus_current))
	var minus: Button = UI.button("-", change_zoom.bind(-0.15))
	minus.custom_minimum_size.x = 56
	tools_row.add_child(minus)
	_zoom_label = UI.label("100%", 22)
	_zoom_label.custom_minimum_size.x = 80
	_zoom_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_zoom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tools_row.add_child(_zoom_label)
	var plus: Button = UI.button("+", change_zoom.bind(0.15))
	plus.custom_minimum_size.x = 56
	tools_row.add_child(plus)
	_scroll = ScrollContainer.new()
	_scroll.name = "WebViewport"
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	_extent = Control.new()
	_extent.size_flags_horizontal = SIZE_EXPAND_FILL
	_extent.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.add_child(_extent)
	_canvas = WebCanvas.new()
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	_canvas.size = WORLD
	_extent.add_child(_canvas)
	resized.connect(func() -> void:
		_fit_zoom()
		focus_current.call_deferred()
	)
	_fit_zoom.call_deferred()

func configure(module_id: String, lessons: Array[Dictionary], progress: int, selected: int, checks: Array[bool], tutorial: bool, passed: bool, account: Object = null) -> void:
	if account == null: account = PlayerManager
	if _reveal != null:
		_reveal.kill()
	_stop_delivery()
	UI.clear(_canvas)
	nodes.clear()
	_canvas.progress = progress
	_canvas.inbox = module_id == "mod_01"
	_canvas.active_index = selected
	_canvas.completed_indices.clear()
	for index: int in lessons.size():
		if account.lesson_completed(module_id, index): _canvas.completed_indices.append(index)
	_canvas.ready_for_test = account.can_take_checkpoint(module_id) and not tutorial
	_canvas.passed = passed
	_canvas.clock = 0
	_canvas.pulse = -1
	_canvas.reveal = 1.0
	_focus = selected
	var cleared: bool = account.diagnostic_route(module_id).route == "cleared"
	_hint.text = "CLEARED BY PRETEST / OPTIONAL LESSONS" if cleared else ("CHECKPOINT PASSED" if passed else ("REQUIRED LESSONS COMPLETE / CHECKPOINT READY" if _canvas.ready_for_test else "%d / 6 COMPLETED / SELECT A LESSON" % progress))
	if _canvas.inbox and not _canvas.ready_for_test and not cleared and not passed:
		_hint.text = "%d / 6 COMPLETE   ·   OPEN THE LIT CASE" % _canvas.completed_indices.size()
	_checkpoint = CheckpointNode.new()
	(_checkpoint as CheckpointNode).ready_for_test = _canvas.ready_for_test
	(_checkpoint as CheckpointNode).passed = passed
	_checkpoint.pressed.connect(func() -> void: checkpoint_requested.emit())
	_checkpoint.name = "ModuleCheckpoint"
	_checkpoint.position = HUB - Vector2(120, 120)
	_checkpoint.size = Vector2(240, 240)
	_checkpoint.disabled = not _canvas.ready_for_test
	_checkpoint.tooltip_text = "25 questions / 20 correct to pass" if _canvas.ready_for_test else "Complete required lessons, quizzes and simulations to unlock the checkpoint."
	_checkpoint.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		_checkpoint.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_canvas.add_child(_checkpoint)
	var hub_label: Label = UI.label("MODULE %s\nCHECKPOINT\n\n%s" % [module_id.right(2), "OPTIONAL" if cleared else ("PASSED" if passed else ("READY / ENTER" if _canvas.ready_for_test else "FINISH REQUIRED\nLESSONS"))], 24, Color("#F3ECD6") if _canvas.ready_for_test else UI.MUTED)
	_checkpoint.add_child(hub_label)
	hub_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hub_label.offset_left = 18
	hub_label.offset_right = -18
	hub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i: int in lessons.size():
		var finished: bool = account.lesson_completed(module_id, i)
		var locked: bool = (not account.can_access_lesson(module_id, i) and not tutorial) or (tutorial and i != 0)
		var status: String = account.lesson_status(module_id, i)
		var learn: Button = UI.button("%02d / %s\n%s" % [i + 1, str(lessons[i].title), status], _select_step.bind(i, 0))
		learn.name = "Lesson%d" % (i + 1)
		learn.size = Vector2(270, 96)
		learn.position = POINTS[i] - learn.size * 0.5
		learn.disabled = locked
		var color: Color = Color("#33D17A") if finished else (Color("#4FE0D4") if i == selected else Color("#335074"))
		var style: StyleBoxFlat = UI.box(Color("#0E2A28") if finished else Color("#102040"), color, 12)
		style.set_corner_radius_all(8)
		style.border_width_left = 5
		style.shadow_color = Color(color, 0.25)
		style.shadow_size = 7 if i == selected else 0
		learn.add_theme_stylebox_override("normal", style)
		var locked_style: StyleBoxFlat = UI.box(Color("#0A1730"), Color("#173058"), 12)
		locked_style.set_corner_radius_all(8)
		locked_style.border_width_left = 5
		learn.add_theme_stylebox_override("disabled", locked_style)
		if _canvas.inbox:
			var glyph: IntelPixelIcon = IntelPixelIcon.new()
			glyph.kind = [IntelPixelIcon.Kind.ENVELOPE,IntelPixelIcon.Kind.BADGE,IntelPixelIcon.Kind.SWAP,IntelPixelIcon.Kind.FOLDER,IntelPixelIcon.Kind.CODEX,IntelPixelIcon.Kind.LOCK][i]
			glyph.ink_override = UI.MUTED if locked else Color("8FF0E6")
			glyph.size = Vector2(48,48)
			glyph.position = Vector2(13,24)
			learn.add_child(glyph)
			learn.text = ""
			var title: String = Study.INBOX[i].title
			learn.accessibility_name = "%02d / %s / %s" % [i+1,title,status]
			var state: String = "Locked" if locked else str({"Available (demo)":"Demo","Cleared by pretest":"Cleared"}.get(status,status))
			var caption: Label = UI.label("%02d / %s" % [i+1,state],22,UI.MUTED if locked else Color("8FF0E6"))
			caption.position = Vector2(67,7)
			caption.size = Vector2(200,28)
			learn.add_child(caption)
			var subject: Label = UI.label(title,24,UI.MUTED if locked else Color("F3ECD6"))
			subject.position = Vector2(67,34)
			subject.size = Vector2(191,56)
			subject.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			learn.add_child(subject)
		learn.tooltip_text = "Complete the preceding required lesson first" if locked else status + (". Investigate the message." if _canvas.inbox else ". Read definitions and examples.")
		_canvas.add_child(learn)
		nodes.append(learn)
		for step: int in [1, 2]:
			var node: Button = PathNode.new()
			node.name = "Lesson%dStep%d" % [i + 1, step]
			node.set("kind", step)
			var complete: bool = finished or (i == selected and checks[step])
			node.set("complete", complete)
			node.disabled = locked or (not finished and (i != selected or not checks[step - 1]))
			node.set("ink", Color("#33D17A") if complete else (UI.MUTED if node.disabled else Color("#4FE0D4")))
			node.size = Vector2(72, 72)
			node.position = POINTS[i] + SATELLITES[i] * Vector2(-1 if step == 1 else 1, 1) - node.size * 0.5
			var node_style: StyleBoxFlat = UI.box(Color("#153B37") if complete else Color("#102040"), Color("#33D17A") if complete else Color("#4FE0D4"), 4)
			node_style.set_corner_radius_all(36)
			node.add_theme_stylebox_override("normal", node_style)
			node.add_theme_stylebox_override("hover", UI.box(Color("#173058"), Color("#FFB648"), 4))
			var locked_node_style: StyleBoxFlat = UI.box(Color("#0A1730"), Color("#173058"), 4)
			locked_node_style.set_corner_radius_all(36)
			node.add_theme_stylebox_override("disabled", locked_node_style)
			node.pressed.connect(_select_step.bind(i, step))
			node.tooltip_text = "Mini quiz" if step == 1 else "Simulation"
			_canvas.add_child(node)
			var label: Label = UI.label("Quiz" if step == 1 else "Simulation", 22, UI.MUTED if node.disabled else Color("#8FF0E6"))
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.position = node.position + Vector2(-24, 78)
			label.size = Vector2(120, 32)
			_canvas.add_child(label)
	_fit_zoom()
	_canvas.queue_redraw()

func _select_step(index: int, step: int) -> void:
	step_selected.emit(index, step)

func reveal_web() -> void:
	if SettingsService.reduced_motion:
		_canvas.reveal = 1.0
		return
	_canvas.reveal = 0.0
	_reveal = create_tween()
	_reveal.tween_property(_canvas, "reveal", 1.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for child: Node in _canvas.get_children():
		var control: Control = child as Control
		if control == null:
			continue
		var destination: Vector2 = control.position
		control.position = HUB - control.size * 0.5
		control.modulate.a = 0
		_reveal.parallel().tween_property(control, "position", destination, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_reveal.parallel().tween_property(control, "modulate:a", 1.0, 0.45)

func _stop_delivery() -> void:
	if _celebration != null:
		_celebration.kill()
	_clear_delivery()

func _clear_delivery() -> void:
	if not _path_hint.is_empty():
		_hint.text = _path_hint
		_hint.remove_theme_stylebox_override("normal")
		_path_hint = ""
	if is_instance_valid(_delivery):
		_delivery.hide()
		_delivery.queue_free()
		_delivery = null

func _announce() -> void:
	if not is_instance_valid(_delivery) or not _path_hint.is_empty(): return
	_path_hint = _hint.text
	_hint.text = "UNLOCKED    /    " + _delivery.title.to_upper()
	var badge: StyleBoxFlat = UI.box(Color("153B37"),Color("4FE0D4"),10)
	badge.border_width_left = 8
	_hint.add_theme_stylebox_override("normal",badge)

func _fly(seconds: float) -> void:
	if not is_instance_valid(_delivery): return
	_delivery.elapsed = seconds
	if seconds>=0.9: _announce()
	if not SettingsService.reduced_motion and seconds<=0.86:
		var travel: float = smoothstep(0,0.82,seconds)
		var point: Vector2 = _delivery.flight(travel)*_zoom+_canvas.position
		if not _delivery.checkpoint:
			point.y += SATELLITES[_focus].y*0.5*_zoom*travel
		_scroll.scroll_horizontal = maxi(0,roundi(point.x-_scroll.size.x*0.5))
		_scroll.scroll_vertical = maxi(0,roundi(point.y-_scroll.size.y*0.5))

func celebrate(index: int, unlocked: int = -1, checkpoint: bool = false) -> void:
	if _canvas.inbox:
		_stop_delivery()
		if unlocked<0 and not checkpoint:
			focus_current()
			return
		_delivery = Delivery.new()
		_delivery.mouse_filter = MOUSE_FILTER_IGNORE
		_delivery.size = WORLD
		_delivery.origin = POINTS[index]
		_delivery.checkpoint = checkpoint
		_delivery.destination = HUB if checkpoint else POINTS[unlocked]
		_delivery.title = "Module 1 checkpoint" if checkpoint else "%02d / %s" % [unlocked+1,Study.INBOX[unlocked].title]
		_delivery.accessibility_name = "Unlocked " + _delivery.title
		_canvas.add_child(_delivery)
		_celebration = create_tween()
		if SettingsService.reduced_motion:
			focus_current()
			_announce()
			_celebration.tween_interval(1.8)
		else:
			_celebration.tween_method(_fly,0.0,1.6,1.6)
			_celebration.tween_interval(1.2)
		_celebration.tween_callback(_clear_delivery)
		return
	if SettingsService.reduced_motion:
		focus_current()
		return
	_canvas.from_index = index
	_canvas.pulse = 0
	if _celebration != null:
		_celebration.kill()
	_celebration = create_tween()
	_celebration.tween_property(_canvas, "pulse", 1.0, 0.85)
	_celebration.tween_callback(func() -> void:
		_canvas.pulse = -1
		focus_current()
	)

func _fit_zoom() -> void:
	if _canvas == null:
		return
	# 72px satellites and 22px labels remain >=48px and >=16px on-device.
	var physical: float = maxf(0.25, minf(float(get_window().size.x) / get_viewport_rect().size.x, float(get_window().size.y) / get_viewport_rect().size.y))
	_zoom = clampf(_preferred_zoom, maxf(0.75, 16.0 / (22.0 * physical)), 2.5)
	_canvas.scale = Vector2.ONE * _zoom
	_extent.custom_minimum_size = WORLD * _zoom
	_zoom_label.text = "%d%%" % roundi(_zoom * 100)
	UI.fit_touch(_toolbar)
	_center_canvas.call_deferred()

func _center_canvas() -> void:
	_canvas.position.x = maxf(0, (_extent.size.x - WORLD.x * _zoom) * 0.5)
	_canvas.position.y = maxf(0, (_extent.size.y - WORLD.y * _zoom) * 0.5)

func change_zoom(delta: float) -> void:
	_preferred_zoom = _zoom + delta
	_fit_zoom()
	focus_current.call_deferred()

func focus_current() -> void:
	if _canvas == null:
		return
	_center_canvas()
	var focus: Vector2 = HUB if _canvas.ready_for_test else POINTS[clampi(_focus, 0, 5)]
	if _canvas.inbox and not _canvas.ready_for_test:
		focus.y += SATELLITES[clampi(_focus,0,5)].y*0.5
	var point: Vector2 = focus * _zoom + _canvas.position
	_scroll.scroll_horizontal = maxi(0, roundi(point.x - _scroll.size.x * 0.5))
	_scroll.scroll_vertical = maxi(0, roundi(point.y - _scroll.size.y * 0.5))
