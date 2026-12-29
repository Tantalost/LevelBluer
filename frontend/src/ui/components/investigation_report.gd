extends PanelContainer
## Report desktop. The chapter controller owns grading, saves and progression.
signal draft_changed(snapshot: Dictionary)
signal submit_requested
signal retry_requested
signal continue_requested
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const Terminal: GDScript = preload("res://src/ui/components/terminal_workspace.gd")
const SCREEN: Color = Color("d2dff4")
const SHADOW: Color = Color("06152c")
const Rules: GDScript = preload("res://src/gameplay/decision/investigation_report_rules.gd")
const INK: Color = Color("101623")
const CREAM: Color = Color("F3ECD6")
const CYAN: Color = Color("4FE0D4")
## Title, instruction or finding, launch cue and impact cue for each report.
const OPENINGS: Dictionary = {
	1: ["LOOSE THREADS", "Match each email to its sender and exact words.", "command_open", "command_snap"],
	2: ["TEST REPLY", "Which inbox would receive your details?", "ui_notification", "command_send"],
	3: ["BROKEN LINK", "Rebuild the route before you stop the login.", "command_open", "command_ready"],
	4: ["UNVERIFIED DRAFT", "Which claims go beyond the records?", "command_type", "command_snap"],
}
const SUBMISSIONS: Dictionary = {
	1: ["REPORT FILED", "Check each match against the original email.", "command_type", "ui_confirm"],
	2: ["REPLY TRACED", "Reply-To points outside the school.", "command_send", "ui_success"],
	3: ["LOGIN BLOCKED", "The real destination differs from the label.", "ui_transition", "command_snap"],
	4: ["SOURCES ATTACHED", "The records show a pattern, not a sender.", "command_type", "ui_success"],
}
var definition: Dictionary = {}
var snapshot: Dictionary = {}
var selected: String = ""
var locked: bool = false
var previews: Dictionary = {}
var body: VBoxContainer
var workspace: HBoxContainer
var footer: HBoxContainer
var physical: float = 1.0
var _scroll_positions: Dictionary = {}
var compact: bool = false
var _active_slot: String = ""
var _peek: String = ""
var _editing: bool = false
var _sealing: bool = false
var _motion: Tween
var _keyboard: Typing
var _effect: String = ""
var _notice: String = ""
var _guide_on: bool = true
var _scan: int = 0
var _simulating: bool = false
var _route: Trace
const TEAL: Color = Color("226864")
const GOLD: Color = Color("FFCA75")

class SourceFile extends Button:
	var owner_id: int
	var record: String
	func _get_drag_data(_at: Vector2) -> Variant:
		if disabled: return null
		var preview: Label = Terminal.label(text,get_theme_font_size("font_size"),CYAN)
		preview.custom_minimum_size.x = size.x
		preview.add_theme_stylebox_override("normal",Terminal.frame_style(SHADOW,CYAN))
		set_drag_preview(preview)
		return {"report_owner":owner_id,"item":record}

# The route carries a simulated message or request. It never opens a real address.
class Trace extends Control:
	var stops: int = 2
	var shield: int = -1
	var progress: float = 0.0:
		set(value):
			progress = value
			queue_redraw()
	func _draw() -> void:
		var u: float = size.y/44.0
		var start: Vector2 = Vector2(21*u,size.y*0.5)
		var step: Vector2 = Vector2.RIGHT * (size.x-42*u)/(stops-1)
		var limit: int = shield if shield >= 0 else stops-1
		var head: Vector2 = start + step * limit * progress
		draw_dashed_line(start,start+step*(stops-1),Color("647b9f"),2*u,6*u)
		if progress > 0: draw_line(start,head,CYAN,3*u)
		for i: int in stops:
			var point: Vector2 = start+step*i
			var color: Color = GOLD if shield == i else CYAN if i <= progress*limit else Color("92a8ca")
			draw_circle(point,10*u,SHADOW)
			draw_circle(point,9*u,color,false,2*u)
			if shield == i:
				draw_line(point+Vector2(-4,-4)*u,point+Vector2(4,4)*u,color,3*u)
				draw_line(point+Vector2(-4,4)*u,point+Vector2(4,-4)*u,color,3*u)
			else: draw_circle(point,4*u,color)
		if progress < 1.0:
			draw_rect(Rect2(head-Vector2(12,8)*u,Vector2(24,16)*u),CREAM)
			draw_polyline(PackedVector2Array([head+Vector2(-12,-8)*u,head+Vector2(0,1)*u,head+Vector2(12,-8)*u]),INK,2*u)

# First-person keyboard overlay. The rows share the same pixel grid as the hands.
class Typing extends Control:
	var phase: float = 0.0:
		set(value):
			phase = value
			queue_redraw()
	func _draw() -> void:
		var unit: float = minf(size.x / 260.0,size.y / 142.0)
		var rise: float = minf(1.0, minf(phase * 6, (1.0-phase) * 6))
		draw_set_transform(Vector2(size.x * 0.5, size.y - rise * 46 * unit), 0, Vector2.ONE * unit)
		draw_rect(Rect2(-102,0,204,52),Color("050c1b"))
		draw_rect(Rect2(-100,2,200,47),Color("577496"))
		draw_rect(Rect2(-98,4,196,44),Color("1a2c4b"))
		var tick: int = int(phase * 18)
		for y: int in 4:
			for x: int in 15:
				var pos: Vector2 = Vector2(-96 + x*12 + y*3,6+y*10)
				draw_rect(Rect2(pos,Vector2(11,9)),Color("0b1730"))
				draw_rect(Rect2(pos,Vector2(10,7)),Color("6698b5"))
				draw_rect(Rect2(pos+Vector2(2,2),Vector2(3+(x+y)%3,1)),Color("b3e4e8"))
				draw_rect(Rect2(pos+Vector2(2,3),Vector2(1,2)),Color("b3e4e8"))
		draw_rect(Rect2(-35,46,70,6),Color("77a6bd"))
		for side: int in [-1,1]:
			var wrist: Vector2 = Vector2(side * (44 + roundf(sin(phase*23+side)*4)),30+roundf(sin(phase*18+side)*2))
			draw_set_transform(Vector2(size.x*0.5,size.y-rise*46*unit)+wrist*unit,side*0.19,Vector2(side,1)*unit)
			_hand(tick,side)

	func _hand(tick: int, side: int) -> void:
		var edge: Color = Color("261d38")
		var shadow: Color = Color("855776")
		var skin: Color = Color("cc876f")
		var light: Color = Color("fbb982")
		for finger: int in 4:
			var down: bool = (tick % 2 == 0) == (side == 1) and finger == (tick / 2) % 4
			var tip: Vector2 = Vector2(-14+finger*9,[-17,-21,-18,-12][finger] + (4 if down else 0))
			draw_rect(Rect2(tip+Vector2(-1,1),Vector2(10,24)),edge)
			draw_rect(Rect2(tip+Vector2(1,-1),Vector2(6,3)),edge)
			draw_rect(Rect2(tip+Vector2(0,2),Vector2(8,22)),shadow)
			draw_rect(Rect2(tip+Vector2(0,2),Vector2(7,20)),skin)
			draw_rect(Rect2(tip+Vector2(1,0),Vector2(6,6)),light)
			draw_rect(Rect2(tip+Vector2(2,1),Vector2(4,3)),Color("ffe0ac"))
			draw_rect(Rect2(tip+Vector2(1,8),Vector2(5,1)),shadow)
		draw_rect(Rect2(-17,0,41,30),edge)
		draw_rect(Rect2(-15,0,37,29),shadow)
		draw_rect(Rect2(-15,0,33,24),skin)
		for x: int in range(-14,16,9):
			draw_rect(Rect2(x,1,6,3),light)
			draw_rect(Rect2(x+6,0,1,9),shadow)
		draw_rect(Rect2(-25,6,11,12),edge)
		draw_rect(Rect2(-24,7,12,9),skin)
		draw_rect(Rect2(-23,7,8,3),light)
		draw_rect(Rect2(-19,13,12,6),skin)
		draw_rect(Rect2(-12,19,30,30),skin)

# Full-bleed desktop behind the safe-area windows. Drawn only on layout changes.
func _draw() -> void:
	var bounds: Vector2 = get_viewport_rect().size
	var unit: float = bounds.y / 180.0
	var width: int = ceili(bounds.x / unit)
	draw_set_transform(-global_position,0,Vector2.ONE * unit)
	for y: int in range(0,180,3):
		draw_rect(Rect2(0,y,width,3),Color("20355c").lerp(Color("739db8"),float(y)/180))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 102
	for i: int in 95:
		draw_rect(Rect2(rng.randi_range(0,width),rng.randi_range(1,91),1,1),Color("779aba"))
	for layer: int in 3:
		var color: Color = [Color("344e76"), Color("1b3256"),Color("091933")][layer]
		var x: int = 0
		while x < width:
			var w: int = rng.randi_range(10,26)
			var y: int = rng.randi_range(60,112) + layer * 26
			draw_rect(Rect2(x,y,w,181-y),color)
			draw_rect(Rect2(x+2,y-4,w-7,4),color)
			draw_rect(Rect2(x+4,y-11,1,10),color)
			for floor_y: int in range(y+4,180,7):
				for col: int in range(x+2,x+w-2,4):
					if rng.randf() < 0.27: draw_rect(Rect2(col,floor_y,2,3),Color("a8d8da",0.27))
			x += w
	draw_set_transform(Vector2.ZERO)

class EvidenceCard extends Button:
	var item_id: String = ""
	var report: Control
	var kind: String = ""
	var placed: bool = false
	func _ready() -> void:
		clip_contents = true
		resized.connect(_layout)
		var item: Dictionary = report.definition.items[item_id]
		var type_label: Label = report._label(report._kind_name(kind).to_upper(), self, 12, Color("365b63"))
		type_label.name = "Kind"
		type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		type_label.add_theme_color_override("font_color", report._kind_color(kind))
		var heading: Label = report._label(str(item.title), self, 17, INK)
		heading.name = "Title"
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.max_lines_visible = 2
		heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var status: Label = report._label("IN REPORT" if placed else "TAP TO INSPECT", self, 12, Color("173058"))
		status.name = "Status"
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.max_lines_visible = 1
		status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_layout.call_deferred()
	func _layout() -> void:
		if not is_node_ready(): return
		var u: float = 1.0 / report.physical
		for key: String in ["Kind", "Title", "Status"]:
			var label: Label = get_node(key)
			var positions: Dictionary = {"Kind":10.0,"Title":68.0,"Status":110.0} if report.compact else {"Kind":15.0,"Title":103.0,"Status":158.0}
			var heights: Dictionary = {"Kind":16.0,"Title":39.0,"Status":18.0} if report.compact else {"Kind":18.0,"Title":45.0,"Status":20.0}
			var y: float = positions[key]
			var height: float = heights[key]
			label.position = Vector2(12, y) * u
			label.size = Vector2(maxf(1, size.x - 24 * u), height * u)
		queue_redraw()
	func _draw() -> void:
		var u: float = 1.0 / report.physical
		var accent: Color = report._kind_color(kind)
		draw_rect(Rect2(0,0,size.x,4*u),accent)
		var center: Vector2 = Vector2(size.x * 0.5, (46 if report.compact else 65) * u)
		draw_set_transform(center, 0.0, Vector2.ONE * u * (0.75 if report.compact else 1.0))
		draw_rect(Rect2(-29,-24,58,48), Color(accent,0.12))
		if kind == "capture":
			draw_rect(Rect2(-21,-12,42,28),accent,false,2)
			draw_rect(Rect2(-13,-18,13,6),accent,false,2)
			draw_arc(Vector2(0,2),9,0,TAU,24,accent,2)
			draw_rect(Rect2(13,-8,4,4),accent)
		elif kind == "sender":
			draw_rect(Rect2(-21,-16,42,32),accent,false,2)
			draw_circle(Vector2(-10,-5),5,accent)
			draw_arc(Vector2(-10,10),7,PI,TAU,16,accent,2)
			for y: int in [-7,0,7]: draw_line(Vector2(2,y),Vector2(15,y),accent,2)
		else:
			for x: int in [-18,5]:
				draw_rect(Rect2(x,-12,13,15),accent)
				draw_polyline(PackedVector2Array([Vector2(x+11,3),Vector2(x+8,10),Vector2(x+2,14)]),accent,3)
		draw_set_transform(Vector2.ZERO)
		var divider: float = 108 if report.compact else 153
		draw_line(Vector2(12,divider)*u,Vector2(size.x-12*u,divider*u),Color("b7b6a5"),u)
	func _get_drag_data(_at: Vector2) -> Variant:
		if disabled or report.locked: return null
		var preview: Label = UI.label(str(report.definition.items[item_id].title), ceili(16 / report.physical), CREAM)
		preview.custom_minimum_size.x = 170 / report.physical
		set_drag_preview(preview)
		return {"report_owner":report.get_instance_id(), "item":item_id}

class ReportSlot extends Button:
	var slot_id: String = ""
	var report: Control
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return not disabled and not report.locked and data is Dictionary and data.get("report_owner",-1) == report.get_instance_id() and report._fits(slot_id,str(data.get("item","")))
	func _drop_data(_at: Vector2, data: Variant) -> void:
		if _can_drop_data(_at, data): report._connect_file(slot_id, str(data.item))

func _ready() -> void:
	set_meta("owns_responsive_metrics", true)
	set_notify_transform(true)
	get_viewport().size_changed.connect(_resize)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED: queue_redraw()

func configure(config: Dictionary, saved: Dictionary, captures: Dictionary = {}) -> void:
	_reset_focus()
	_effect = "open"
	if definition.get("id", "") != config.get("id", ""):
		selected = ""
		_scroll_positions.clear()
	definition = config
	snapshot = Rules.clean(definition, saved)
	previews = captures
	if not selected.is_empty() and (not definition.items.has(selected) or not definition.items[selected].get("available", false)): selected = ""
	_render()

func _resize() -> void:
	if not definition.is_empty() and not _sealing: _render.call_deferred()

func _kind_name(kind: String) -> String:
	return str({"capture":"Message capture","sender":"Sender note","excerpt":"Excerpt"}.get(kind,kind.capitalize()))

func _kind_color(kind: String) -> Color:
	return {"capture":Color("244c80"), "sender":Color("205a57"), "excerpt":Color("865500")}.get(kind, INK)

func _button(text: String, callback: Callable, parent: Control, primary: bool = false) -> Button:
	var button: Button = UI.button(text, callback, primary)
	button.custom_minimum_size = Vector2(0, 48 / physical)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", ceili(16 / physical))
	for state: String in ["normal","hover","pressed","disabled","focus"]:
		var fill: Color = Color("2E6BFF") if primary else Color("102040")
		if state == "pressed": fill = Color("173058")
		if state == "disabled": fill = Color("0A1730")
		if primary and state != "pressed": fill = Color("11665f")
		var style: StyleBoxFlat = Terminal.frame_style(Color.TRANSPARENT if state == "focus" else fill, CYAN if state == "focus" or primary else Color("738eaf"), ceili(6 / physical))
		style.border_color = Color.TRANSPARENT if state == "focus" else style.border_color
		style.border_width_bottom = ceili(3/physical)
		button.add_theme_stylebox_override(state, style)
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: button.add_theme_color_override(key, CREAM)
	button.disabled = locked
	button.add_theme_font_override("font",Terminal.FONT)
	button.add_theme_font_size_override("font_size",ceili((21 if compact else 25)/physical))
	parent.add_child(button)
	return button

func _label(text: String, parent: Control, pixels: float = 17, ink: Color = CREAM) -> Label:
	var label: Label = Terminal.label(text, ceili((pixels+4)/physical), ink)
	parent.add_child(label)
	return label

func _render() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or definition.is_empty() or _sealing: return
	physical = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	compact = get_viewport_rect().size.y * physical < 530
	if _motion != null: _motion.kill()
	_simulating = false
	_route = null
	_keyboard = null
	for node: Node in find_children("*", "ScrollContainer", true, false):
		if node.get_meta("scroll_key","") == "board": _scroll_positions.board = (node as ScrollContainer).scroll_vertical
	UI.clear(self)
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	queue_redraw()
	var desktop: HBoxContainer = HBoxContainer.new()
	add_child(desktop)
	desktop.add_theme_constant_override("separation",ceili((6 if compact else 16)/physical))
	var shortcuts: VBoxContainer = UI.column(desktop,ceili((7 if compact else 18)/physical))
	shortcuts.custom_minimum_size.x = (70 if compact else 105)/physical
	_shortcut(shortcuts,"Files",IntelPixelIcon.Kind.FOLDER,_view.bind("board"),snapshot.view == "board")
	_shortcut(shortcuts,"Report",IntelPixelIcon.Kind.CODEX,_return_to_report,snapshot.view == "report")
	if _unchanged():
		_shortcut(shortcuts,"Review",IntelPixelIcon.Kind.BADGE,_last_review,snapshot.view == "results")
	body = UI.column(desktop,ceili((4 if compact else 12)/physical))
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	if not compact:
		var header: HBoxContainer = HBoxContainer.new()
		body.add_child(header)
		var title: Label = _label("C:\\JOHN\\CASE_%02d\\%s" % [definition.get("chapter",1),str(definition.title).to_upper()],header,19)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		title.max_lines_visible = 1
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_label("REPORT REVIEW" if snapshot.view == "results" else "%02d / 03 FILED" % _filed_count(),header,18,CYAN).autowrap_mode = TextServer.AUTOWRAP_OFF
	workspace = HBoxContainer.new()
	workspace.size_flags_vertical = SIZE_EXPAND_FILL
	workspace.add_theme_constant_override("separation",ceili((5 if compact else 12)/physical))
	body.add_child(workspace)
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation",ceili(6/physical))
	body.add_child(footer)
	if snapshot.view == "board":
		if selected.is_empty() or (size.x * physical >= 720 and not compact): _board()
		if not selected.is_empty(): _inspect()
		_button("RETURN TO REPORT",_return_to_report,footer,true)
	else:
		for index: int in definition.sections.size():
			var part: Dictionary = definition.sections[index]
			var tab: Button = _button("%02d" % (index+1), _section.bind(index), footer, index == snapshot.section)
			tab.custom_minimum_size.x = (48 if compact else 65)/physical
			tab.size_flags_horizontal = SIZE_SHRINK_BEGIN
			tab.accessibility_name = "Finding %d. %s" % [index+1,part.title]
			var reviewing: bool = snapshot.view == "results"
			if _complete(part) or reviewing:
				var marker: ColorRect = ColorRect.new()
				marker.color = GOLD if reviewing and not _supported(part,snapshot.latest) else CYAN
				marker.mouse_filter = MOUSE_FILTER_IGNORE
				tab.add_child(marker)
				marker.set_anchors_preset(PRESET_BOTTOM_WIDE)
				marker.offset_top = -4/physical
		if snapshot.view == "results": _results()
		else:
			_report()
			if _editing or not _complete(_part()):
				var guide: Button = _button("HIDE\nGUIDE" if _guide_on else "SHOW\nGUIDE",_toggle_guide,shortcuts,_guide_on)
				guide.name = "ToggleGuide"
	var scanlines: Control = Control.new()
	scanlines.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(scanlines)
	if snapshot.view == "report" and _part().get("game") != "redact":
		_wire_fields(scanlines)
	scanlines.draw.connect(Terminal.draw_scanlines.bind(scanlines))
	set_locked(locked)
	for node: Node in find_children("*", "ScrollContainer", true, false):
		if node.get_meta("scroll_key","") == "board": (node as ScrollContainer).set_deferred("scroll_vertical",int(_scroll_positions.get("board",0)))
	_effect = ""

func _wire_fields(overlay: Control) -> void:
	# The two windows scroll independently. Keep the endpoints on the visible rows.
	for node: Node in workspace.find_children("*","ScrollContainer",true,false):
		(node as ScrollContainer).get_v_scroll_bar().value_changed.connect(overlay.queue_redraw.unbind(1))
	var lane: int = 0
	for node: Node in workspace.find_children("Slot_*","Button",true,false):
		var port: ReportSlot = node as ReportSlot
		if port == null: continue
		var field: String = port.slot_id
		var id: String = snapshot.work.get(field,snapshot.draft.get(field,""))
		var pending: bool = not _part().has("inputs") and _fits(field,_peek)
		if pending: id = _peek
		if field.begins_with("stop_") and field == "stop_" + str(snapshot.work.get("stop","")): id = "shield"
		if id.is_empty(): continue
		var source: SourceFile = workspace.find_child("File_"+id,true,false) as SourceFile
		if source == null: continue
		source.item_rect_changed.connect(overlay.queue_redraw)
		port.item_rect_changed.connect(overlay.queue_redraw)
		# Bound arguments alone do not distinguish signal connections in Godot.
		overlay.draw.connect(func() -> void: _draw_wire(overlay,source,port,lane,pending))
		lane += 1

func _draw_wire(overlay: Control, source: SourceFile, port: ReportSlot, lane: int, pending: bool) -> void:
	var a: Rect2 = source.get_global_rect()
	var b: Rect2 = port.get_global_rect()
	for row: Control in [source,port]:
		var clip: ScrollContainer = row.get_parent().get_parent() as ScrollContainer
		if not clip.get_global_rect().has_point(row.get_global_rect().get_center()): return
	var start: Vector2 = Vector2(a.end.x,a.get_center().y)-overlay.global_position
	var end: Vector2 = Vector2(b.position.x,b.get_center().y)-overlay.global_position
	var bend: float = lerpf(start.x,end.x,0.4 if lane == 0 else 0.65)
	var wire: PackedVector2Array = PackedVector2Array([start,Vector2(bend,start.y),Vector2(bend,end.y),end])
	var color: Color = GOLD if pending or lane == 1 else CYAN
	var unit: float = (0.75 if compact else 1.0)/physical
	overlay.draw_polyline(wire,SHADOW,6*unit)
	overlay.draw_polyline(wire,color,3*unit)
	for tip: Vector2 in [start,end]:
		overlay.draw_circle(tip,7*unit,SHADOW)
		overlay.draw_circle(tip,4*unit,color)

func _filed_count() -> int:
	var count: int = 0
	for section: Dictionary in definition.sections:
		if _complete(section): count += 1
	return count

func _animate(control: Control, property: String, start: float, end: float, duration: float) -> void:
	if _effect == "" or locked or get_node("/root/SettingsService").reduced_motion: return
	if _motion == null or not _motion.is_valid(): _motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	control.set_indexed(property,start)
	_motion.tween_property(control,property,end,duration)

func _complete(section: Dictionary) -> bool:
	for slot: Dictionary in section.slots:
		if not snapshot.draft.has(slot.id): return false
	return snapshot.findings.has(section.id)

func _return_to_report() -> void:
	if locked: return
	_reset_focus()
	_view("report")

func _reset_focus() -> void:
	_active_slot = ""
	_notice = ""
	_peek = ""
	selected = ""
	_editing = false

func _shortcut(parent: Control, caption: String, kind: IntelPixelIcon.Kind, action: Callable, active: bool) -> void:
	var icon: Button = _button(caption,action,parent)
	icon.custom_minimum_size.y = (60 if compact else 94)/physical
	icon.alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.text = ""
	for key: String in ["normal","hover","focus","disabled"]:
		icon.add_theme_stylebox_override(key,Terminal.box(Color("1b436b99") if active else Color.TRANSPARENT,Color("85dff5") if active else Color.TRANSPARENT))
	var symbol: IntelPixelIcon = IntelPixelIcon.new()
	symbol.kind = kind
	symbol.ink_override = CYAN if active else Color("c2ddff")
	icon.add_child(symbol)
	symbol.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	symbol.offset_bottom = -23/physical
	var label: Label = _label(caption.to_upper(),icon,15 if compact else 19)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_shadow_color",SHADOW)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	label.offset_top = -25/physical
	icon.accessibility_name = caption

func _unchanged() -> bool:
	return not snapshot.latest.is_empty() and snapshot.latest.answers == snapshot.draft and snapshot.latest.findings == snapshot.findings

func _last_review() -> void:
	if locked: return
	_reset_focus()
	snapshot.section = 0
	_view("results")

func _column(parent: Control, key: String = "board", form: bool = false) -> VBoxContainer:
	var offset: MarginContainer = MarginContainer.new()
	offset.size_flags_horizontal = SIZE_EXPAND_FILL
	offset.size_flags_stretch_ratio = 1.2 if form else 1.0
	parent.add_child(offset)
	if not compact:
		offset.add_theme_constant_override("margin_top" if form else "margin_bottom",ceili(23/physical))
		offset.add_theme_constant_override("margin_right",ceili(9/physical))
	var window: PanelContainer = PanelContainer.new()
	var frame: StyleBoxFlat = Terminal.frame_style(SCREEN if form else Color("142844"),SHADOW,ceili(3/physical))
	frame.shadow_size = ceili(3/physical)
	frame.shadow_color = Color("04091999")
	frame.shadow_offset = Vector2(5,6)/physical
	window.add_theme_stylebox_override("panel",frame)
	offset.add_child(window)
	if _effect == "open":
		_animate(window,"scale:y",0.72,1,0.28 if form else 0.2)
		_animate(window,"modulate:a",0.0,1,0.22)
	elif _effect == "miss" and form:
		_animate(window,"modulate:g",0.62,1,0.36)
		_animate(window,"modulate:b",0.62,1,0.36)
	var stack: VBoxContainer = UI.column(window,0)
	var bar: PanelContainer = PanelContainer.new()
	bar.add_theme_stylebox_override("panel",Terminal.frame_style(Color("335da7") if form else Color("314774"),Color("728dd1"),0))
	stack.add_child(bar)
	var title: String = {"board":"DOCUMENTS","inspect":"FILE VIEWER","question":"SOURCE VIEWER","summary":"RECEIPT","feedback":"REVIEW","report":"REPORT"}.get(key,"REPORT")
	if key.begins_with("app_"): title = key.trim_prefix("app_")
	if form and key != "inspect": title += "   /   %02d OF 03" % [snapshot.section + 1]
	var ribbon: HBoxContainer = HBoxContainer.new()
	bar.add_child(ribbon)
	var caption: Label = _label("  " + title,ribbon,14 if compact else 18,Color.WHITE)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	for i: int in 3:
		var indicator: ColorRect = ColorRect.new()
		indicator.custom_minimum_size = Vector2.ONE * (8 if compact else 12)/physical
		indicator.size_flags_vertical = SIZE_SHRINK_CENTER
		indicator.color = [Color("7195c7"),Color("92c3e8"),Color("ee666e")][i]
		ribbon.add_child(indicator)
	ribbon.add_spacer(false).size_flags_horizontal = SIZE_SHRINK_END
	var padding: MarginContainer = MarginContainer.new()
	padding.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(padding)
	for edge: String in ["left","right","top","bottom"]:
		padding.add_theme_constant_override("margin_"+edge,ceili((4 if compact else 17)/physical))
	var column: VBoxContainer = UI.scroll_column(padding)
	column.add_theme_constant_override("separation",ceili((3 if compact else 12)/physical))
	column.size_flags_vertical = SIZE_EXPAND_FILL
	(column.get_parent() as ScrollContainer).set_meta("scroll_key",key)
	return column

func _board() -> void:
	var column: VBoxContainer = _column(workspace)
	var count: int = 0
	for item: Dictionary in definition.items.values():
		if item.get("available",false): count += 1
	if not compact:
		_label("CASE FILES  /  %02d RECORDS" % count, column, 15, Color("8FF0E6"))
		_label("Tap a record to read it in full.",column,16,CREAM)
	var grid: GridContainer = GridContainer.new()
	var split: bool = not compact and (snapshot.view == "report" or not selected.is_empty())
	var available: float = (size.x * physical - (80 if compact else 130)) * (0.45 if split else 1.0) - 65
	grid.columns = clampi(int(available / 165.0),1,4)
	grid.add_theme_constant_override("h_separation", ceili(12/physical))
	grid.add_theme_constant_override("v_separation", ceili(14/physical))
	column.add_child(grid)
	for id: String in definition.items:
		var item: Dictionary = definition.items[id]
		if not item.get("available", false): continue
		var card: EvidenceCard = EvidenceCard.new()
		card.item_id = id
		card.report = self
		card.kind = str(item.type)
		card.placed = id in snapshot.draft.values()
		card.name = "Evidence_" + id
		card.accessibility_name = _kind_name(card.kind) + ". " + str(item.title) + ". " + str(item.source) + (". In report." if card.placed else "")
		card.custom_minimum_size = Vector2(0,(134 if compact else 184)/physical)
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		var paper: Color = Color("baebe5") if card.kind == "sender" else SCREEN
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style: StyleBoxFlat = UI.box(Color.TRANSPARENT if state == "focus" else paper, CYAN if selected == id or state == "focus" else Color("a49a7c"),0)
			style.set_border_width_all(ceili((3 if selected == id else 1)/physical))
			style.set_corner_radius_all(ceili(3/physical))
			style.shadow_offset = Vector2(2,4)/physical
			card.add_theme_stylebox_override(state,style)
		card.pressed.connect(_select.bind(id))
		grid.add_child(card)

func _inspect() -> void:
	var column: VBoxContainer = _column(workspace,"inspect",true)
	var item: Dictionary = definition.items[selected]
	_label("EXHIBIT / " + _kind_name(str(item.type)).to_upper(),column,14,_kind_color(str(item.type)))
	_label(str(item.title),column,22,INK)
	_label(str(item.source),column,16,Color("365b63"))
	var texture: Texture2D = previews.get(str(item.get("capture_id", ""))) as Texture2D
	if texture != null:
		var image: TextureRect = TextureRect.new()
		image.texture = texture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size.y = 150/physical
		column.add_child(image)
	_label(str(item.text),column,18,INK)
	if selected in snapshot.draft.values(): _label("Linked to your report",column,14,TEAL)
	_button("BACK TO EVIDENCE", _clear_selection,column)

func _report() -> void:
	var section: Dictionary = definition.sections[snapshot.section]
	if _complete(section) and not _editing:
		_filed(section)
		return
	match section.get("game","threads"):
		"threads": _threads(section)
		"scanner": _scanner(section)
		"mail": _mail(section)
		"exposure": _exposure(section)
		"button","redirect": _path(section)
		"intercept": _intercept(section)
		"redact": _redact(section)

func _filed(section: Dictionary) -> void:
	var desk: VBoxContainer = _column(workspace,"app_ATTACHMENTS")
	_label(str(section.statement),desk,17 if compact else 22,CYAN)
	for slot: Dictionary in section.slots:
		var item: Dictionary = definition.items[snapshot.draft[slot.id]]
		_label(str(item.title),desk,16 if compact else 20,GOLD)
		_label(str(item.text),desk,15 if compact else 18)
	var paper: VBoxContainer = _column(workspace,"report",true)
	_heading(paper,"MY REPORT   /   %02d" % (snapshot.section+1),str(section.title))
	var sentence: Label = _label(_sentence(section,snapshot.draft,snapshot.findings),paper,19 if compact else 26,INK)
	if _effect == "write" and not locked and not get_node("/root/SettingsService").reduced_motion:
		_keyboard = Typing.new()
		_keyboard.mouse_filter = MOUSE_FILTER_STOP
		add_child(_keyboard)
		footer.modulate.a = 0.0
		var duration: float = clampf(sentence.text.length()*0.034,1.15,2.1)
		_motion = create_tween().set_parallel()
		_motion.tween_property(_keyboard,"phase",1.0,duration)
		sentence.visible_ratio = 0.0
		_motion.tween_property(sentence,"visible_ratio",1.0,duration*0.72).set_delay(duration*0.14)
		_motion.chain().tween_callback(_typing_done)
	_label("Supporting records",paper,15,TEAL)
	for slot: Dictionary in section.slots:
		var item: Dictionary = definition.items[snapshot.draft[slot.id]]
		_label("•  " + _summary(item),paper,16 if compact else 19,INK)
	_button("REVISE",_edit,footer)
	var next: int = _next_unfinished()
	if next < 0: _button("SUBMIT REPORT",_open_or_submit,footer,true)
	else: _button("NEXT FINDING  >",_section.bind(next),footer,true)

func _sentence(section: Dictionary, answers: Dictionary, findings: Dictionary) -> String:
	if definition.id == "survey_report_v1":
		for slot: Dictionary in section.slots:
			if answers.get(slot.id) != slot.answer:
				var mail: String = answers.get(section.slots[0].id,"")
				if mail != "": return "I filed “%s” under %s." % [definition.items[mail].title,str(section.title).to_lower()]
	return str(section.choices[findings[section.id]]) if findings.has(section.id) else "No finding recorded."

func _typing_done() -> void:
	footer.modulate.a = 1.0
	if is_instance_valid(_keyboard): _keyboard.queue_free()
	_keyboard = null

func finish_motion() -> void:
	if _motion != null and _motion.is_valid() and not _sealing: _render()

func _part() -> Dictionary:
	return definition.sections[snapshot.section]

func _heading(panel: VBoxContainer, tag: String, title: String) -> void:
	if not compact: _label(tag,panel,16,TEAL)
	_label(title,panel,17 if compact else 24,INK)

func _summary(item: Dictionary) -> String:
	match item.type:
		"sender": return str(item.text).get_slice("\n",0)
		"excerpt": return "“" + str(item.text).left(36).strip_edges() + ("…" if str(item.text).length() > 36 else "") + "”"
	return str(item.title)

func _tile(button: Button, parent: Control, bright: bool, active: bool) -> void:
	var edge: Color = Color("6783a4") if bright else Color("527198")
	var fill: Color = Color("eff5ff") if bright else SHADOW
	var ink: Color = INK if bright else CREAM
	if active:
		edge = TEAL if bright else GOLD
		fill = Color("afe3dd") if bright else Color("453755")
		if not bright: ink = GOLD
	for key: String in ["normal","hover","pressed","disabled","focus"]:
		var style: StyleBoxFlat = Terminal.frame_style(Color.TRANSPARENT if key == "focus" else fill,Color.TRANSPARENT if key == "focus" else edge,ceili((3 if compact else 9)/physical))
		style.border_width_left = ceili((6 if active else 3)/physical)
		button.add_theme_stylebox_override(key,style)
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_disabled_color","font_focus_color"]: button.add_theme_color_override(key,ink)
	button.custom_minimum_size.y = (48 if compact else 75)/physical
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.add_theme_font_override("font",Terminal.FONT)
	button.add_theme_font_size_override("font_size",ceili((19 if compact else 24)/physical))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(button)

func _source(parent: Control, id: String, text: String) -> void:
	var source: SourceFile = SourceFile.new()
	source.record = id
	source.owner_id = get_instance_id()
	source.name = "File_" + id
	source.text = ("> " if _peek == id else "") + text
	source.pressed.connect(_pick.bind(id))
	_tile(source,parent,false,_peek == id)

func _socket(parent: Control, id: String, caption: String, value: String, active: bool = false) -> void:
	var port: ReportSlot = ReportSlot.new()
	port.report = self
	port.slot_id = id
	port.name = "Slot_" + id
	port.text = ("+ " if value.is_empty() else "") + caption
	if value != "": port.text += "  /  " + value
	port.pressed.connect(_slot_tapped.bind(id))
	_tile(port,parent,true,active or _fits(id,_peek))

func _trace(parent: VBoxContainer, stops: int = 2, shield: int = -1) -> void:
	_route = Trace.new()
	_route.stops = stops
	_route.shield = shield
	_route.custom_minimum_size.y = (26 if compact else 52)/physical
	parent.add_child(_route)
	if _effect == "link":
		_route.progress = 1.0
		_animate(_route,"progress",0.0,1.0,0.35)

func _toggle_guide() -> void:
	if locked or _simulating: return
	_guide_on = not _guide_on
	_render()

func _action(caption: String, hint: String, ready: bool, target: String = "") -> void:
	var message: String = hint if _guide_on else ""
	var status: Label = _label(_notice if _notice != "" else message,footer,15 if compact else 19,CYAN if _notice == "" else GOLD)
	if _guide_on:
		status.add_theme_stylebox_override("normal",Terminal.frame_style(SHADOW,TEAL,ceili(2/physical)))
		status.size_flags_vertical = SIZE_FILL
		status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# Highlight the entire group of available controls, never a particular answer.
		if target != "":
			for node: Node in workspace.find_children(target,"Button",true,false):
				var tile: Button = node as Button
				var accent: Color = CYAN if tile is SourceFile else TEAL
				for state: String in ["normal","hover"]:
					(tile.get_theme_stylebox(state) as StyleBoxFlat).border_color = accent
	status.name = "Instruction"
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	status.size_flags_stretch_ratio = 1.75
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_shadow_color",SHADOW)
	if ready:
		var action: Button = _button(caption,_run_game,footer,true)
		action.name = "RunGame"
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _threads(section: Dictionary) -> void:
	var current: Dictionary = {}
	var filled: int = 0
	for slot: Dictionary in section.slots:
		if snapshot.draft.has(slot.id): filled += 1
		if slot.id == _active_slot or (current.is_empty() and not snapshot.draft.has(slot.id)): current = slot
	if current.is_empty(): current = section.slots[0]
	var files: VBoxContainer = _column(workspace,"app_INBOX  /  " + str(current.label).to_upper())
	var thread: VBoxContainer = _column(workspace,"app_THREAD " + str(snapshot.section+1),true)
	_label(str(section.statement),files,15 if compact else 20,CYAN).name = "ReportStatement"
	for id: String in current.options:
		var item: Dictionary = definition.items[id]
		var text: String = _summary(item)
		if id in snapshot.draft.values() and snapshot.draft.get(current.id) != id: text = "IN USE  /  " + text
		_source(files,id,text)
	_heading(thread,"WIRE THE RECORDS",section.title)
	for i: int in section.slots.size():
		var slot: Dictionary = section.slots[i]
		var assigned: String = snapshot.draft.get(slot.id,"")
		var name_tag: String = ["Email","From","Quote"][i]
		_socket(thread,slot.id,name_tag,_summary(definition.items[assigned]) if assigned != "" else "",slot.id == current.id)
	var inspect: String = _peek if _peek != "" else snapshot.draft.get(section.slots[0].id,"")
	if inspect != "":
		var record: Dictionary = definition.items[inspect]
		_label(str(record.text),files,15 if compact else 18,CREAM)
		if _peek != "": _button("OPEN ORIGINAL",_select.bind(inspect),files)
	if not compact: _trace(thread,3)
	var instruction: String = ["Tap the email that fits the finding.","Tap the sender of that email.","Tap the quote that supports the finding."][section.slots.find(current)]
	if _peek != "": instruction = "Tap the lit field to connect. Tap the file again to cancel."
	elif filled == 3 and _active_slot == "": instruction = "File the thread or tap a field to change it."
	elif filled == 0: instruction += " You can also drag it across."
	instruction = "%d/3 linked   %s" % [filled,instruction]
	_action("FILE THREAD",instruction,filled == 3 and _peek == "","File_*" if _peek == "" and filled < 3 else "")

func _scan_row(files: VBoxContainer) -> RichTextLabel:
	var row: RichTextLabel = RichTextLabel.new()
	row.fit_content = true
	row.scroll_active = false
	row.bbcode_enabled = true
	row.add_theme_font_override("normal_font",Terminal.FONT)
	row.add_theme_font_size_override("normal_font_size",ceili((24 if compact else 34)/physical))
	row.add_theme_color_override("default_color",CREAM)
	files.add_child(row)
	return row

func _highlight_domain(domain: String, color: Color) -> String:
	return "%s[bgcolor=#%s][color=#06152c]%s[/color][/bgcolor]%s" % [domain.left(_scan),color.to_html(false),domain[_scan],domain.substr(_scan+1)]

func _scanner(_section_data: Dictionary) -> void:
	var files: VBoxContainer = _column(workspace,"app_SENDER SCAN")
	var lens: VBoxContainer = _column(workspace,"app_MAGNIFIER",true)
	var real: String = str(definition.items.original.text).get_slice("@",1)
	var fake: String = str(definition.items.new.text).get_slice("@",1)
	_scan = int(snapshot.work.get("cursor","0"))
	_label("SAVED   /   Sir Rham",files,15 if compact else 19,CYAN)
	var earlier: RichTextLabel = _scan_row(files)
	_label("INCOMING   /   Club Advisor",files,15 if compact else 19,GOLD)
	var incoming: RichTextLabel = _scan_row(files)
	_heading(lens,"DOMAIN COMPARISON","Line up the changed character.")
	var readout: Label = _label("",lens,26 if compact else 40,INK)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var slider: HSlider = HSlider.new()
	slider.name = "Scanner"
	slider.max_value = fake.length()-1
	slider.step = 1
	slider.value = _scan
	slider.custom_minimum_size.y = 48/physical
	lens.add_child(slider)
	var update: Callable = func(value: float) -> void:
		_scan = int(value)
		earlier.text = _highlight_domain(real,CYAN)
		incoming.text = _highlight_domain(fake,GOLD)
		readout.text = "%02d   /   %s   >   %s" % [_scan+1,real[_scan].to_upper(),fake[_scan].to_upper()]
	update.call(slider.value)
	slider.value_changed.connect(update)
	slider.drag_ended.connect(func(_changed_value: bool) -> void: _save_scan())
	var arrows: HBoxContainer = HBoxContainer.new()
	lens.add_child(arrows)
	for step: int in [-1,1]:
		_button("<" if step == -1 else ">",_move_lens.bind(slider,step),arrows)
	var compare: String = "2/2   When the characters differ, tap Flag Change."
	_action("FLAG CHANGE",compare if snapshot.work.has("cursor") else "1/2   Slide the lens or tap an arrow to compare.",true)
	slider.value_changed.connect(func(_value: float) -> void:
		_notice = ""
		var status: Label = footer.get_node("Instruction")
		status.text = compare if _guide_on else ""
		status.add_theme_color_override("font_color",CYAN))

func _move_lens(slider: HSlider, step: int) -> void:
	if locked: return
	slider.value += step
	_save_scan()

func _save_scan() -> void:
	if locked or _part().id != "identity": return
	if snapshot.work.get("cursor") != str(_scan): snapshot.findings.erase(_part().id)
	snapshot.work.cursor = str(_scan)
	_store_draft()

func _mail(section: Dictionary) -> void:
	var files: VBoxContainer = _column(workspace,"app_MESSAGE HEADERS")
	var mail: VBoxContainer = _column(workspace,"app_TEST REPLY",true)
	for id: String in section.inputs.recipient:
		var record: Dictionary = definition.items[id]
		_source(files,id,str(record.title) + "\n" + str(record.text))
	_trace(files)
	_heading(mail,"LOCAL SIMULATION","Route a dummy reply.")
	var destination: String = snapshot.work.get("recipient","")
	_socket(mail,"recipient","To",str(definition.items[destination].text) if destination != "" else "")
	_label("Subject   /   Re: Club update\nBody   /   Test message only",mail,15 if compact else 20,INK)
	var tip: String = "1/3   Tap the header that directs replies."
	if _peek != "": tip = "2/3   Tap To to address the dummy reply."
	elif destination != "": tip = "3/3   Test Reply shows which inbox gets it."
	_action("TEST REPLY",tip,destination != "","File_*" if _peek == "" and destination == "" else "")

func _exposure(section: Dictionary) -> void:
	var files: VBoxContainer = _column(workspace,"app_INCOMING EMAIL")
	var form: VBoxContainer = _column(workspace,"app_DATA EXPOSURE",true)
	_label(str(definition.items.request.text),files,15 if compact else 19)
	_heading(form,"PRIVACY CHECK","Flag every detail requested.")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	form.add_child(grid)
	var marked: int = 0
	for field: String in section.inputs:
		var flagged: bool = snapshot.work.has(field)
		if flagged: marked += 1
		var tile: Button = Button.new()
		tile.text = ("! " if flagged else "+ ") + field
		tile.pressed.connect(_toggle_mark.bind(field,"flag"))
		_tile(tile,grid,true,flagged)
	_action("CHECK FLAGS","1/2   Read the email. Tap a detail it asks for." if marked == 0 else "2/2   Flag all requests, then check. Tap again to undo.",true)

func _path(section: Dictionary) -> void:
	var files: VBoxContainer = _column(workspace,"app_LINK LOG")
	var path: VBoxContainer = _column(workspace,"app_TRACE BUILDER",true)
	var fields: Array = section.inputs.keys()
	for id: String in section.inputs[fields[0]]:
		var item: Dictionary = definition.items[id]
		_source(files,id,str(item.text))
	_trace(files,3)
	_heading(path,"OFFLINE RECONSTRUCTION","Rebuild the wallet button." if section.game == "button" else "Check where the short link leads.")
	var linked: int = 0
	for field: String in section.inputs:
		var id: String = snapshot.work.get(field,"")
		_socket(path,field,field,str(definition.items[id].text) if id != "" else "")
		if id != "": linked += 1
	var tip: String = ["Tap an address in the link log.","Match the other field with a different address.","Run Trace to test both connections."][linked]
	if _peek != "": tip = "Tap the field that describes this address."
	_action("RUN TRACE","%d/2 linked   %s" % [linked,tip],linked == 2,"File_*" if _peek == "" and linked < 2 else "")

func _intercept(section: Dictionary) -> void:
	var files: VBoxContainer = _column(workspace,"app_INTERCEPT")
	var path: VBoxContainer = _column(workspace,"app_ROUTE MONITOR",true)
	_label("Block the fake login endpoint before any details leave.",files,16 if compact else 22,CYAN)
	_source(files,"shield","[ + ]   STOP MARKER")
	var point: String = snapshot.work.get("stop","")
	_trace(files,3,section.inputs.stop.find(point))
	_label("Known domain\npocketwallet.example",files,15 if compact else 19)
	for id: String in section.inputs.stop:
		_socket(path,"stop_"+id,"STOP" if id == point else str(definition.items[id].title),definition.items[id].text,id == point)
	var tip: String = "1/3   Tap Stop Marker to block a login."
	if _peek != "": tip = "2/3   Tap the unsafe login address on the right."
	elif point != "": tip = "3/3   Run Route to test your stop."
	_action("RUN ROUTE",tip,point != "","File_shield" if _peek == "" and point == "" else "")

func _redact(section: Dictionary) -> void:
	var files: VBoxContainer = _column(workspace,"app_CASE RECORDS")
	var editor: VBoxContainer = _column(workspace,"app_CORRECTION",true)
	var cut: String = section.id + "_cut"
	for id: String in section.options:
		var item: Dictionary = definition.items[id]
		_source(files,id,str(item.text).replace("\n","  /  "))
	var source: String = snapshot.work.get(section.id,"")
	_socket(files,section.id,"Cite",str(definition.items[source].title) if source != "" else "")
	_heading(editor,"FACT CHECK","Cross out the accusation.")
	for i: int in section.lines.size():
		var removed: bool = snapshot.work.get(cut) == str(i)
		var line: Button = Button.new()
		line.name = "Claim%d" % i
		line.text = str(section.lines[i])
		line.pressed.connect(_toggle_mark.bind(cut,str(i)))
		_tile(line,editor,true,removed)
		if removed:
			var strike: ColorRect = ColorRect.new()
			strike.color = Color("a12b3c")
			strike.mouse_filter = MOUSE_FILTER_IGNORE
			line.add_child(strike)
			strike.anchor_top = 0.5
			strike.anchor_bottom = 0.5
			strike.anchor_right = 1.0
			strike.offset_top = -1.5/physical
			strike.offset_bottom = 1.5/physical
	var tip: String = "1/4   Tap the unsupported claim to cross it out."
	var target: String = "Claim*"
	if _peek != "":
		tip = ("3/4   " if snapshot.work.has(cut) else "") + "Tap Cite to attach this record."
		target = "Slot_*"
	elif snapshot.work.has(cut):
		tip = "2/4   Tap a record that backs the remaining facts." if source == "" else "4/4   Check your edit and citation."
		target = "File_*" if source == "" else ""
	elif source != "": tip = "Source attached. Tap the unsupported claim."
	_action("CHECK EDIT",tip,source != "" and snapshot.work.has(cut),target)

func _pick(id: String) -> void:
	if locked or _simulating: return
	_peek = "" if _peek == id else id
	_notice = ""
	_render()

func _fits(slot: String, id: String) -> bool:
	if _simulating or id == "": return false
	var part: Dictionary = _part()
	if slot.begins_with("stop_"): return id == "shield" and part.id == "risk" and slot.trim_prefix("stop_") in part.inputs.stop
	if part.has("inputs"): return id in part.inputs.get(slot,[])
	for thread: Dictionary in definition.sections:
		for field: Dictionary in thread.slots:
			if field.id == slot and definition.items.has(id):
				return definition.items[id].available and definition.items[id].type == definition.items[field.answer].type
	return false

func _connect_file(slot: String, id: String) -> void:
	if locked or _simulating: return
	if not _fits(slot,id):
		_notice = "Check the field type and try again."
		_render()
		return
	var part: Dictionary = _part()
	if not part.has("inputs"):
		place(slot,id)
		return
	if slot.begins_with("stop_"):
		snapshot.work.stop = slot.trim_prefix("stop_")
	else:
		for field: String in part.inputs:
			if snapshot.work.get(field) == id: snapshot.work.erase(field)
		snapshot.work[slot] = id
	_modified()

func _toggle_mark(field: String, value: String) -> void:
	if locked or _simulating: return
	if snapshot.work.get(field) == value: snapshot.work.erase(field)
	else: snapshot.work[field] = value
	_modified()

func _modified() -> void:
	snapshot.findings.erase(_part().id)
	_reset_focus()
	_effect = "link"
	_changed()

func _run_game() -> void:
	if locked or _simulating: return
	var part: Dictionary = _part()
	if part.get("game") == "scanner": snapshot.work.cursor = str(_scan)
	if not part.has("inputs"):
		for slot: Dictionary in part.slots:
			if not snapshot.draft.has(slot.id): return
		_write(part.supported)
		return
	if _route != null and not get_node("/root/SettingsService").reduced_motion:
		_simulating = true
		set_locked(false)
		if _motion != null: _motion.kill()
		_route.progress = 0
		_motion = create_tween()
		_motion.tween_property(_route,"progress",1.0,0.72)
		_motion.tween_callback(_resolve)
	else: _resolve()

func _resolve() -> void:
	_simulating = false
	if locked or _sealing or not is_inside_tree(): return
	var part: Dictionary = _part()
	if Rules.solved(part,snapshot.work):
		snapshot.draft[part.id] = part.answer
		_write(part.supported)
		return
	match part.game:
		"scanner": _notice = "Those letters match. Scan the domain before the dot."
		"mail": _notice = "Test went to %s. Follow Reply-To." % str(definition.items[snapshot.work.recipient].text)
		"exposure": _notice = "Flag only details named in the request."
		"button": _notice = "Separate the printed label from the held link."
		"redirect": _notice = "Compare the expanded address with the wallet reference."
		"intercept": _notice = "Earlier stop. Identify the actual login host."
		"redact":
			_notice = "Look for a claim of identity or exclusive knowledge."
			if snapshot.work.get(part.id + "_cut") == part.solution[part.id + "_cut"]:
				_notice = "Good edit. Cite the source behind the remaining facts."
	_effect = "miss"
	_changed()

func _next_unfinished() -> int:
	for index: int in definition.sections.size():
		if not _complete(definition.sections[index]): return index
	return -1

func _write(index: int) -> void:
	if locked: return
	snapshot.findings[definition.sections[snapshot.section].id] = index
	_reset_focus()
	_effect = "write"
	_changed()

func _edit() -> void:
	if locked: return
	_reset_focus()
	_editing = true
	_view("report")

func _results() -> void:
	var grade: Dictionary = snapshot.latest
	var section: Dictionary = definition.sections[snapshot.section]
	var desk: VBoxContainer = _column(workspace,"summary")
	var survey: bool = definition.id == "survey_report_v1"
	_label("%d / %d  RECORDS MATCHED" % [grade.score,grade.total],desk,19 if compact else 28,CYAN)
	var supported_count: int = 0
	for part: Dictionary in definition.sections:
		if _supported(part,grade): supported_count += 1
	_label("%d / 3  FINDINGS SUPPORTED" % supported_count,desk,15 if compact else 19,CYAN if supported_count == 3 else GOLD)
	if survey:
		if not snapshot.first.is_empty() and not snapshot.best.is_empty():
			_label("First  %d/9     Best  %d/9" % [snapshot.first.score,snapshot.best.score],desk,16 if compact else 19)
		_label(str(definition.get("reward_notice","")),desk,16 if compact else 18,GOLD)
	if definition.has("caption"): _label("John   /   " + str(definition.caption),desk,16 if compact else 20)
	if survey: _button("RETRY INVESTIGATION",_retry,desk)
	var paper: VBoxContainer = _column(workspace,"feedback",true)
	_heading(paper,"FINDING %02d" % (snapshot.section+1),str(section.title))
	var choice: int = grade.findings.get(section.id,-1)
	var supported: bool = _supported(section,grade)
	if choice >= 0: _label(_sentence(section,grade.answers,grade.findings),paper,17 if compact else 21,INK)
	for slot: Dictionary in section.slots:
		var matched: bool = grade.correct.get(slot.id,false)
		if not matched:
			_label(str(slot.label) + "  /  Check " + _summary(definition.items[slot.answer]),paper,16 if compact else 18,Color("973f28"))
	_label("SUPPORTED" if supported else "REVIEW THIS FINDING",paper,15 if compact else 17,TEAL if supported else Color("973f28"))
	_label(str(section.explanation),paper,16 if compact else 20,INK)
	_button("EDIT FINDING",_edit,footer)
	if snapshot.section < definition.sections.size()-1: _button("NEXT  >",_section.bind(snapshot.section+1),footer)
	_button("SEAL REPORT",_continue,footer,true)

func _supported(part: Dictionary, grade: Dictionary) -> bool:
	if grade.findings.get(part.id,-1) != part.supported: return false
	for slot: Dictionary in part.slots:
		if not grade.correct.get(slot.id,false): return false
	return true

func show_seal(seal: Control) -> void:
	_sealing = true
	if _motion != null: _motion.kill()
	UI.clear(self)
	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	var dialog: PanelContainer = PanelContainer.new()
	dialog.add_theme_stylebox_override("panel",Terminal.frame_style(Color("203f87"),Color("8dade1"),ceili(14/physical)))
	center.add_child(dialog)
	var stack: VBoxContainer = UI.column(dialog)
	seal.custom_minimum_size = Vector2(220,150)/physical
	stack.add_child(seal)
	var progress: ProgressBar = ProgressBar.new()
	progress.min_value = 0.0
	progress.max_value = 1.0
	progress.step = 0.01
	progress.show_percentage = false
	progress.custom_minimum_size.y = 10/physical
	progress.add_theme_stylebox_override("background",Terminal.box(SHADOW,SCREEN))
	progress.add_theme_stylebox_override("fill",Terminal.box(CYAN,SCREEN))
	stack.add_child(progress)
	seal.draw.connect(func() -> void: progress.value = seal.get("progress"))
	_label("SEALING REPORT",stack,20,CYAN).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _select(id: String) -> void:
	if locked or not definition.items.has(id) or not definition.items[id].get("available", false): return
	selected = id
	snapshot.view = "board"
	_render()

func _clear_selection() -> void:
	if locked: return
	selected = ""
	_view("board")

func _slot_tapped(id: String) -> void:
	if locked or _simulating: return
	if selected != "": _connect_file(id,selected)
	elif _peek != "": _connect_file(id,_peek)
	elif not _part().has("inputs"):
		_active_slot = id
		_notice = ""
		_render()
	else:
		var field: String = "stop" if id.begins_with("stop_") else id
		if snapshot.work.has(field):
			snapshot.work.erase(field)
			_modified()
		else:
			_notice = "Choose a source on the left first."
			_render()

func place(slot: String, item: String) -> void:
	if locked or _simulating: return
	if not item.is_empty() and not _fits(slot,item): return
	for part: Dictionary in definition.sections:
		for field: Dictionary in part.slots:
			if field.id == slot: snapshot.findings.erase(part.id)
			if item != "" and snapshot.draft.get(field.id) == item:
				snapshot.draft.erase(field.id)
				snapshot.findings.erase(part.id)
	if item.is_empty(): snapshot.draft.erase(slot)
	else: snapshot.draft[slot] = item
	_reset_focus()
	_effect = "link"
	_changed()

func _store_draft() -> void:
	snapshot.revision += 1
	draft_changed.emit(snapshot.duplicate(true))

func _changed() -> void:
	_store_draft()
	_render()

func _view(view: String) -> void:
	if locked: return
	snapshot.view = view
	_changed()

func _section(index: int) -> void:
	if locked: return
	_reset_focus()
	_effect = "open"
	snapshot.section = index
	_changed()

func _open_or_submit() -> void:
	if locked: return
	if snapshot.view == "board": _view("report")
	else: submit_requested.emit()

func _retry() -> void:
	if not locked: retry_requested.emit()

func _continue() -> void:
	if not locked: continue_requested.emit()

func set_locked(value: bool) -> void:
	if value != locked and _motion != null and _motion.is_valid():
		if value: _motion.pause()
		else: _motion.play()
	locked = value
	for node: Node in find_children("*", "Button", true, false):
		(node as Button).disabled = locked or _simulating
	for node: Node in find_children("*", "HSlider", true, false):
		(node as HSlider).editable = not locked
	if locked and get_viewport().gui_is_dragging(): get_viewport().gui_cancel_drag()
