extends RefCounted
## Shared app presentation only. Chapter controllers own content, read IDs and saves.
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")

## Optional presentation layer; it never handles input or changes an activity's state.
class PhoneHands extends Control:
	var phone: Control
	var shell: Control
	var holding: Texture2D
	var actions: Texture2D
	var gesture: String = "hold"
	var age: float = 0.0
	var typing: bool = false
	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		texture_filter = TEXTURE_FILTER_LINEAR
	func pulse(action: String) -> void:
		gesture = action
		age = 0.0
	func _process(delta: float) -> void:
		if not visible or not is_instance_valid(phone) or phone._locked: return
		age += delta
		if age > 0.28: gesture = "hold"
		queue_redraw()
	func _draw() -> void:
		if holding == null or not is_instance_valid(shell): return
		var selected: Texture2D = holding
		var source: Rect2 = Rect2(Vector2.ZERO, holding.get_size())
		var moving: bool = not phone._reduced_motion()
		var frame: int = -1
		if moving and typing and int(age * 5.0) % 2 == 0: frame = 0
		if moving and gesture in ["tap","send"]: frame = 1 if gesture == "tap" else 2
		if frame >= 0 and actions != null:
			selected = actions
			var cell: Vector2 = Vector2(actions.get_width() / 3.0, actions.get_height())
			source = Rect2(Vector2(cell.x * frame,0),cell)
		var height: float = shell.size.y * 1.55
		var width: float = height * 0.5
		var y: float = shell.position.y + shell.size.y - height * 0.79
		var lift: float = sin(age * PI / 0.28) * 3.0 if moving and age < 0.28 else 0.0
		var left: Rect2 = Rect2(Vector2(shell.position.x - width * 0.62,y),Vector2(width,height))
		var right: Rect2 = Rect2(Vector2(shell.position.x + shell.size.x - width * 0.38,y - lift),Vector2(width,height))
		draw_texture_rect_region(selected,left,Rect2(source.position,source.size * Vector2(0.5,1)))
		draw_texture_rect_region(selected,right,Rect2(source.position + Vector2(source.size.x * 0.5,0),source.size * Vector2(0.5,1)))

## Landscape handset skin; drawn by the existing shell, with no input or state ownership.
static func draw_handset(canvas: Control, unit: float, header_bottom: float) -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, canvas.size)
	var body: StyleBoxFlat = UI.box(Color("101623"), Color("647588"), 0)
	body.set_corner_radius_all(ceili(28 * unit))
	body.set_border_width_all(ceili(2 * unit))
	body.shadow_color = Color(0, 0, 0, 0.55)
	body.shadow_size = ceili(10 * unit)
	body.shadow_offset = Vector2(0, 5 * unit)
	canvas.draw_style_box(body, rect)
	var screen: Rect2 = Rect2(Vector2(32, 10) * unit, rect.size - Vector2(64, 20) * unit)
	var glass: StyleBoxFlat = UI.box(Color("F3ECD6"), Color("050B18"), 0)
	glass.set_corner_radius_all(ceili(15 * unit))
	glass.set_border_width_all(ceili(2 * unit))
	canvas.draw_style_box(glass, screen)
	var header: StyleBoxFlat = UI.box(Color("0A1730"), Color("0A1730"), 0)
	header.corner_radius_top_left = ceili(14 * unit)
	header.corner_radius_top_right = ceili(14 * unit)
	canvas.draw_style_box(header, Rect2(screen.position + Vector2.ONE * 2 * unit, Vector2(screen.size.x - 4 * unit, maxf(20 * unit, header_bottom - screen.position.y))))
	canvas.draw_circle(Vector2(16 * unit, rect.size.y * 0.37), 4 * unit, Color("173058"))
	canvas.draw_circle(Vector2(16 * unit, rect.size.y * 0.37), 1.5 * unit, Color("8FF0E6"))
	canvas.draw_line(Vector2(16 * unit, rect.size.y * 0.46), Vector2(16 * unit, rect.size.y * 0.62), Color("364657"), 4 * unit, true)
	canvas.draw_line(Vector2(rect.size.x - 15 * unit, rect.size.y * 0.38), Vector2(rect.size.x - 15 * unit, rect.size.y * 0.62), Color("647588"), 3 * unit, true)

## Draw the handset in screen pixels to keep its edge and glyphs crisp.
static func draw_portrait_phone(canvas: Control, physical: float, header: float, home: bool) -> void:
	var bounds: Rect2 = Rect2(Vector2.ZERO,canvas.size * physical)
	var w: float = bounds.size.x
	var h: float = bounds.size.y
	var pixel: float = 2.0 if h < 500 else 3.0
	var light: Color = Color("f1f0ff")
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE / physical)
	var skin: StyleBoxFlat = StyleBoxFlat.new()
	skin.anti_aliasing = false
	skin.shadow_color = Color("020817aa")
	skin.shadow_size = 6
	skin.shadow_offset = Vector2(1,3)
	for side: Rect2 in [Rect2(-pixel,h*0.19,pixel*2,h*0.07),Rect2(-pixel,h*0.29,pixel*2,h*0.08),Rect2(w-pixel,h*0.25,pixel*2,h*0.15)]:
		canvas.draw_rect(side.grow(1),Color("080919"))
		canvas.draw_rect(side,Color("727897"))
	var colors: Array[Color] = [Color("060712"),Color("8288a4"),Color("353951"),Color("050611"),Color("0e1021")]
	for layer: int in colors.size():
		skin.set_corner_radius_all(int((12-layer)*pixel))
		skin.bg_color = colors[layer]
		canvas.draw_style_box(skin,bounds.grow(-layer*pixel))
		skin.shadow_size = 0
	var rim: float = 4*pixel
	if not home:
		var bar: Rect2 = Rect2(rim,header-48,w-2*rim,48)
		canvas.draw_rect(bar,Color("222640"))
		canvas.draw_rect(Rect2(rim,header-pixel,w-2*rim,pixel),Color("4d537c"))
	var y: float = 19 if h < 500 else 30
	var lens: Vector2 = Vector2(w*0.5,y)
	skin.bg_color = Color("03040b")
	skin.set_corner_radius_all(int(3*pixel))
	canvas.draw_style_box(skin,Rect2(lens-Vector2(10,3)*pixel,Vector2(20,6)*pixel))
	canvas.draw_circle(lens+Vector2(6,0)*pixel,pixel*1.5,Color("303656"))
	canvas.draw_rect(Rect2(lens+Vector2(5,-1)*pixel,Vector2.ONE*pixel),Color("8a96d7"))
	var battery: Vector2 = Vector2(w-21*pixel,y-3*pixel)
	for i: int in 4:
		canvas.draw_rect(Rect2(battery+Vector2(-11+i*2.2,4-i*1.5)*pixel,Vector2(1.5,2+i*1.5)*pixel),light)
	canvas.draw_rect(Rect2(battery,Vector2(11,6)*pixel),light,false,pixel)
	canvas.draw_rect(Rect2(battery+Vector2(1.5,1.5)*pixel,Vector2(6,3)*pixel),light)
	canvas.draw_rect(Rect2(battery+Vector2(12,1)*pixel,Vector2(1,4)*pixel),light)
	canvas.draw_rect(Rect2(w*0.37,h-rim-4*pixel,w*0.26,2*pixel),Color("b2add4"))
	canvas.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

## Reusable phone-call presentation. The calling activity owns the clock and callbacks.

static func call_view(parent: Control, contact: String, portrait: Texture2D, incoming: bool, answer: Callable, handset: bool = false) -> Label:
	var panel: PanelContainer = UI.panel(parent, Color("102040"))
	panel.name = "PhoneCall"
	var physical: float = maxf(0.25,parent.get_viewport().get_final_transform().get_scale().y)
	panel.add_theme_stylebox_override("panel",UI.box(Color("102040"),Color("173058"),ceili(12 / physical)))
	var row: BoxContainer = VBoxContainer.new() if handset else HBoxContainer.new()
	if handset:
		panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		parent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",ceili(12 / physical))
	panel.add_child(row)
	if portrait != null:
		var face: TextureRect = TextureRect.new()
		face.name = "CallPortrait"
		face.texture = portrait
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.custom_minimum_size = Vector2(52,56) / physical
		if handset: face.size_flags_vertical = Control.SIZE_EXPAND_FILL
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(face)
	var body: VBoxContainer = UI.column(row,8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var caller: Label = UI.label(contact,ceili(26 / physical),Color("F3ECD6"))
	body.add_child(caller)
	if handset:
		caller.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caller.set_meta("mail_subject",true)
	var status: Label = UI.label("INCOMING CALL" if incoming else "CONNECTED · 00:00",ceili(16 / physical),Color("8FF0E6"))
	status.name = "CallStatus"
	if handset:
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.set_meta("mail_metadata",true)
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.add_child(status)
	if incoming:
		var button: Button = UI.button("ANSWER",answer,true)
		button.name = "AnswerCall"
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.custom_minimum_size = Vector2(100,48) / physical
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.add_theme_font_size_override("font_size",ceili(18 / physical))
		row.add_child(button)
	return status

static func attachment(parent: Control, texture: Texture2D) -> TextureRect:
	var picture: TextureRect = TextureRect.new()
	picture.name = "MessageAttachment"
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y = 200 / maxf(0.25,parent.get_viewport().get_final_transform().get_scale().y)
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)
	return picture

static func ordered_mail(entries: Array, read_ids: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for read_group: bool in [false, true]:
		for entry: Dictionary in entries:
			if read_ids.has(str(entry.get("id", ""))) == read_group:
				result.append(entry)
	return result

static func mail_row(parent: Control, entry: Dictionary, read: bool, action: Callable, number: int = 0) -> AppRow:
	var row: AppRow = AppRow.new()
	row.mail_number = number
	row.subject = str(entry.get("subject", "Message"))
	row.subtitle = str(entry.get("sender", "Unknown sender"))
	row.sender = str(entry.get("mobile_sender",""))
	row.preview = str(entry.get("body",""))
	row.read = read
	row.set_meta("message_id", str(entry.get("id", "")))
	row.accessibility_name = ("Message %d. " % number if number > 0 else "") + ("Read. " if read else "Unread. ") + row.subject + ". " + row.subtitle
	row.pressed.connect(action)
	parent.add_child(row)
	return row

static func contact_row(parent: Control, data: Dictionary, action: Callable) -> AppRow:
	var row: AppRow = AppRow.new()
	row.contact = true
	row.handset = bool(data.get("handset",false))
	row.subject = str(data.get("title", "Contact"))
	row.subtitle = str(data.get("subtitle", "View contact"))
	row.portrait = data.get("portrait") as Texture2D
	row.accessibility_name = row.subject + ". " + row.subtitle
	row.pressed.connect(action)
	parent.add_child(row)
	return row

static func contact_details(parent: Control, data: Dictionary) -> void:
	var physical: float = maxf(0.25, parent.get_viewport().get_final_transform().get_scale().y)
	var identity: PanelContainer = UI.panel(parent, Color("e1eeeb"))
	var handset: bool = bool(data.get("handset",false))
	identity.add_theme_stylebox_override("panel", UI.box(Color("e1eeeb"),Color("85c5d5"),ceili(14/physical)))
	if handset: identity.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var row: BoxContainer = VBoxContainer.new() if handset else HBoxContainer.new()
	row.add_theme_constant_override("separation",ceili(16/physical))
	identity.add_child(row)
	var portrait: Texture2D = data.get("portrait") as Texture2D
	if portrait != null:
		var image: TextureRect = TextureRect.new()
		image.texture = portrait
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(64,72)/physical
		if handset: image.custom_minimum_size.y = (72 if parent.get_viewport_rect().size.y*physical < 500 else 164)/physical
		row.add_child(image)
	var labels: VBoxContainer = UI.column(row,ceili(6/physical))
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_child(UI.label(str(data.get("title", "Contact")),ceili(24/physical),Color("101623")))
	labels.add_child(UI.label(str(data.get("subtitle", "Saved contact")),ceili(16/physical),Color("365b63")))
	if handset:
		for label: Label in labels.get_children(): label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		labels.get_child(0).set_meta("mail_subject",true)
		labels.get_child(1).set_meta("mail_metadata",true)
		if str(data.get("body","")) == "Saved contact: " + str(data.title): return
	var body: Label = UI.label(str(data.get("body", "No additional contact information saved.")),ceili(18/physical),Color("101623"))
	parent.add_child(body)

class AppRow extends Button:
	var handset: bool = false
	var sender: String = ""
	var preview: String = ""
	var snippet: Label
	var mail_number: int = 0
	var number_label: Label
	var subject: String = ""
	var subtitle: String = ""
	var read: bool = false
	var contact: bool = false
	var portrait: Texture2D
	var heading: Label
	var detail: Label
	var physical: float = 1.0
	func _ready() -> void:
		size_flags_horizontal = SIZE_EXPAND_FILL
		clip_contents = true
		for style: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(style, StyleBoxEmpty.new())
		heading = UI.label(subject, 24, Color("101623"))
		detail = UI.label(subtitle, 20, Color("365b63"))
		if handset:
			heading.add_theme_color_override("font_color",Color("f5f3ff"))
			detail.add_theme_color_override("font_color",Color("a7aed1"))
			detail.autowrap_mode = TextServer.AUTOWRAP_OFF
			detail.clip_text = true
		heading.max_lines_visible = 2
		detail.max_lines_visible = 1
		if sender != "":
			snippet = UI.label(preview,14,Color("a7aed1"))
			add_child(snippet)
			for line: Label in [heading,detail,snippet]:
				line.add_theme_font_override("font",UI.FONT)
				line.autowrap_mode = TextServer.AUTOWRAP_OFF
				line.clip_text = true
				line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				line.max_lines_visible = 1
			if not read: detail.text = sender
			detail.add_theme_color_override("font_color",Color("9ca5c1") if read else Color("bbafff"))
			heading.add_theme_color_override("font_color",Color("a5aac9") if read else Color("f5f3ff"))
		for label: Label in [heading, detail]:
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			add_child(label)
		if mail_number > 0 and not contact:
			number_label = UI.label(str(mail_number), 16, Color("101623"))
			number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			add_child(number_label)
		resized.connect(refresh)
		get_viewport().size_changed.connect(refresh.call_deferred)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		refresh.call_deferred()
	func refresh() -> void:
		if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(heading): return
		physical = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
		if sender != "":
			_layout_mail()
			return
		custom_minimum_size = Vector2(0, (76 if contact else 88) / physical)
		heading.add_theme_font_size_override("font_size", ceili(18 / physical))
		detail.add_theme_font_size_override("font_size", ceili(14 / physical))
		var left: float = 64 / physical
		heading.position = Vector2(left, (13 if contact else 10) / physical)
		heading.size = Vector2(maxf(1, size.x - left - (32 if contact else 12) / physical), (26 if contact else 42) / physical)
		detail.position = Vector2(left, (44 if contact else 60) / physical)
		detail.size = Vector2(heading.size.x, 20 / physical)
		if is_instance_valid(number_label):
			number_label.add_theme_font_size_override("font_size", ceili(16 / physical))
			number_label.position = Vector2(5, 7) / physical
			number_label.size = Vector2(50, 22) / physical
		queue_redraw()
	func _layout_mail() -> void:
		var small: bool = size.x * physical < 265
		var left: float = 38 if small else 59
		custom_minimum_size = Vector2(0,(76 if small else 90)/physical)
		var lines: Array[Label] = [detail,heading,snippet]
		for i: int in lines.size():
			var line: Label = lines[i]
			var pixels: int = [14,18,14][i] if small else [18,22,17][i]
			line.add_theme_font_size_override("font_size",ceili(pixels/physical))
			line.position = Vector2(left,(6+i*21 if small else 8+i*25))/physical
			line.size = Vector2(maxf(1,size.x*physical-left-(22 if i==0 else 4)),21 if small else 25)/physical
		number_label.add_theme_font_override("font",UI.FONT)
		number_label.add_theme_font_size_override("font_size",ceili((14 if small else 16)/physical))
		number_label.add_theme_color_override("font_color",Color("adb4d8"))
		number_label.position = Vector2(size.x-20/physical,detail.position.y)
		number_label.size = Vector2(20,20)/physical
		queue_redraw()

	func _draw_mail() -> void:
		var small: bool = size.x*physical < 265
		var r: float = (14 if small else 21)/physical
		var center: Vector2 = Vector2(r+4/physical,size.y/2)
		var initials: String = sender.left(1) + (sender.get_slice(" ",1).left(1) if " " in sender else "")
		draw_rect(Rect2(Vector2.ZERO,size),Color("38365f") if is_pressed() else Color("101324") if read else Color("20243e"))
		draw_circle(center,r,Color("32374f") if read else Color("474e7d"))
		draw_string(UI.FONT,center+Vector2(-r,r*0.32),initials,HORIZONTAL_ALIGNMENT_CENTER,r*2,ceili((13 if small else 19)/physical),Color("dbe0ff"))
		if not read:
			draw_circle(center+Vector2(0.74,0.74)*r,6/physical,Color("0e1021"))
			draw_circle(center+Vector2(0.74,0.74)*r,4/physical,Color("44ddb3"))
		draw_line(Vector2(detail.position.x,size.y-1/physical),Vector2(size.x,size.y-1/physical),Color("515884"),2/physical)

	func _draw() -> void:
		if sender != "":
			_draw_mail()
			return
		var paper: StyleBoxFlat = UI.box(Color("d9dcdb") if read else Color("fff7ed"), Color("4FE0D4") if has_focus() or is_pressed() else Color("aababa") if read else Color("85c5d5"), 0)
		paper.set_corner_radius_all(8)
		paper.shadow_size = 2
		draw_style_box(paper, Rect2(Vector2.ZERO, size).grow(-2))
		var tile: Rect2 = Rect2(Vector2(5, 5) / physical, Vector2(50 / physical, size.y - 10 / physical))
		var accent: Color = Color("9aa9a7") if read else Color("4fc6ca")
		if handset:
			draw_rect(Rect2(Vector2.ZERO,size),Color("38365f") if is_pressed() else Color("20243e"))
			draw_circle(tile.get_center(),25/physical,Color("474e7d"))
			draw_line(Vector2(heading.position.x,size.y-1/physical),Vector2(size.x,size.y-1/physical),Color("515884"),2/physical)
		else: draw_rect(tile, accent)
		if contact:
			if portrait != null:
				var picture: Rect2 = Rect2(tile.position.x + 3 / physical, tile.get_center().y - 24 / physical, 44 / physical, 48 / physical)
				var extent: Vector2 = portrait.get_size() * minf(picture.size.x / portrait.get_width(), picture.size.y / portrait.get_height())
				draw_texture_rect(portrait, Rect2(picture.get_center()-extent*0.5,extent), false)
			else:
				draw_circle(tile.get_center() + Vector2(0, -10 / physical), 9 / physical, Color("fff7ed"))
				draw_rect(Rect2(tile.get_center() + Vector2(-15, 3) / physical, Vector2(30, 19) / physical), Color("fff7ed"))
			var arrow: Vector2 = Vector2(size.x-17/physical,size.y*0.5)
			draw_polyline(PackedVector2Array([arrow+Vector2(-4,-6)/physical,arrow+Vector2(2,0)/physical,arrow+Vector2(-4,6)/physical]),Color("bbafff") if handset else Color("365b63"),2/physical)
			return
		var center: Vector2 = tile.get_center() + Vector2(0, 12 / physical if mail_number > 0 else 0.0)
		var ink: Color = Color("365b63")
		if read:
			draw_colored_polygon(PackedVector2Array([center + Vector2(-18, -9) / physical, center + Vector2(0, -25) / physical, center + Vector2(18, -9) / physical]), ink)
			draw_rect(Rect2(center + Vector2(-13, -18) / physical, Vector2(26, 25) / physical), Color("fff7ed"))
		draw_rect(Rect2(center + Vector2(-18, -9) / physical, Vector2(36, 25) / physical), Color("fff7ed"))
		draw_rect(Rect2(center + Vector2(-18, -9) / physical, Vector2(36, 25) / physical), ink, false, 2 / physical)
		draw_polyline(PackedVector2Array([center + Vector2(-18, -9) / physical, center + Vector2(0, 5) / physical, center + Vector2(18, -9) / physical]), ink, 2 / physical)

class Notifications extends Control:
	signal activated(data: Dictionary)
	var phone: Control
	var shell: Control
	var queue: Array[Dictionary] = []
	var seen: Dictionary = {}
	var current: Dictionary = {}
	var scope: String = ""
	var elapsed: float = 0.0
	var banner: Button
	var glyph: IntelPixelIcon
	var handset: bool = false

	func use_handset_theme() -> void:
		handset = true
		glyph.ink_override = Color("bbafff")
		banner.clip_text = true
		banner.autowrap_mode = TextServer.AUTOWRAP_OFF
		banner.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		for key: String in ["font_color","font_hover_color","font_pressed_color","font_disabled_color"]:
			banner.add_theme_color_override(key,Color("f5f3ff"))
		for key: String in ["normal","hover","pressed","disabled"]:
			var style: StyleBoxFlat = UI.box(Color("292e51"),Color("7981b4"),8)
			style.set_corner_radius_all(14)
			banner.add_theme_stylebox_override(key,style)

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		z_index = 20
		banner = UI.button("", _activate)
		banner.name = "PhoneNotification"
		banner.alignment = HORIZONTAL_ALIGNMENT_LEFT
		banner.add_theme_color_override("font_color", Color("101623"))
		banner.add_theme_color_override("font_disabled_color", Color("365b63"))
		for style: String in ["normal", "hover", "pressed", "disabled"]:
			var paper: StyleBoxFlat = UI.box(Color("fff7ed"), Color("4FE0D4"), 12)
			paper.set_corner_radius_all(12)
			banner.add_theme_stylebox_override(style, paper)
		add_child(banner)
		glyph = IntelPixelIcon.new()
		glyph.ink_override = Color("365b63")
		banner.add_child(glyph)
		banner.hide()
	func set_scope(value: String) -> void:
		if value == scope: return
		clear()
		scope = value
	func clear() -> void:
		seen.clear()
		dismiss()
	func dismiss() -> void:
		queue.clear()
		current.clear()
		elapsed = 0.0
		if is_instance_valid(banner): banner.hide()
	func enqueue(data: Dictionary) -> void:
		var id: String = str(data.get("id", ""))
		if id.is_empty() or seen.has(id): return
		seen[id] = true
		queue.append(data.duplicate(true))
	func _process(delta: float) -> void:
		if not is_instance_valid(phone) or not is_instance_valid(shell): return
		var paused: bool = bool(phone.get("_locked")) or not phone.is_visible_in_tree()
		banner.disabled = paused
		if paused: return
		if current.is_empty():
			if queue.is_empty(): return
			current = queue.pop_front()
			elapsed = 0.0
			banner.text = str(current.get("app", "MAIL")).to_upper() + " · " + str(current.get("sender", "New notification")) + "\n" + str(current.get("preview", ""))
			banner.icon = current.get("icon") as Texture2D
			glyph.visible = banner.icon == null
			glyph.kind = IntelPixelIcon.Kind.CHAT if str(current.get("app", "")).to_lower() in ["chat", "messages", "messenger"] else IntelPixelIcon.Kind.ENVELOPE
			banner.accessibility_name = banner.text + ". Tap to open."
			if handset:
				banner.text = str(current.get("sender","Mail")) + "\n" + str(current.get("preview",""))
			banner.show()
			var audio: Node = get_node_or_null("/root/AudioManager")
			if audio != null: audio.play_sfx(str(current.get("sound", "ui_notification")))
		elapsed += delta
		var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
		var reduced: bool = phone._reduced_motion()
		var enter: float = 1.0 if reduced else smoothstep(0.0, 0.28, elapsed)
		banner.add_theme_font_size_override("font_size", ceili(16 / physical))
		banner.size = Vector2(maxf(1, shell.size.x - 32 / physical), 82 / physical)
		if handset:
			var compact: bool = shell.size.y*physical < 500
			banner.add_theme_font_size_override("font_size",ceili((15 if compact else 20)/physical))
			banner.size = Vector2(shell.size.x - 32 / physical,(56 if compact else 72)/physical)
		glyph.position = Vector2(12 / physical, (banner.size.y - 26 / physical) * 0.5)
		glyph.size = Vector2.ONE * 26 / physical
		for style: String in ["normal", "hover", "pressed", "disabled"]:
			(banner.get_theme_stylebox(style) as StyleBoxFlat).content_margin_left = (48 if glyph.visible else 12) / physical
		banner.position = shell.position + Vector2(16, 38 - (1.0 - enter) * 18) / physical
		banner.modulate.a = enter
		var duration: float = maxf(0.8, float(current.get("duration", 2.4)))
		if not bool(current.get("sticky", false)) and elapsed >= duration:
			current.clear()
			banner.hide()
	func _activate() -> void:
		if current.is_empty() or bool(phone.get("_locked")) or not phone.is_visible_in_tree(): return
		var data: Dictionary = current.duplicate(true)
		current.clear()
		banner.hide()
		activated.emit(data)
