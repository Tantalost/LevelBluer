extends RefCounted
## Shared readable CRT chrome. No textures, flashing, or screen distortion.
const FONT = preload("res://assets/fonts/DigitalDisco.ttf")
const TITLE = preload("res://assets/fonts/PressStart2P-Regular.ttf")
const BG := Color("0b141c")
const PANEL := Color("152630")
const TEXT := Color("e3eee5")
const MUTED := Color("a0b7bb")
const TEAL := Color("85d9c3")
const GOLD := Color("e5c88a")

class ObjectiveStar extends Control:
	var earned: bool = false
	func _draw() -> void:
		var points: PackedVector2Array = []
		var radius: float = minf(size.x, size.y) * 0.46
		for index: int in 10:
			points.append(size * 0.5 + Vector2.from_angle(-PI / 2 + index * PI / 5) * radius * (1.0 if index % 2 == 0 else 0.44))
		draw_colored_polygon(points, Color("FFB648") if earned else Color("173058"))
		points.append(points[0])
		draw_polyline(points, Color("F3ECD6") if earned else Color("4FE0D4"), 2)

class JournalCheck extends Control:
	var complete: bool = false
	func _draw() -> void:
		var color: Color = Color("#33D17A") if complete else Color("#64878B")
		var origin: Vector2 = Vector2(4, 8)
		draw_rect(Rect2(origin, Vector2(26, 26)), color, false, 2.0)
		if complete:
			draw_polyline(PackedVector2Array([origin + Vector2(5, 12), origin + Vector2(11, 18), origin + Vector2(23, 3)]), color, 4.0)

static func journal_check(complete: bool) -> Control:
	var mark: JournalCheck = JournalCheck.new()
	mark.name = "CompletionMark"
	mark.complete = complete
	mark.set_meta("complete", complete)
	mark.custom_minimum_size = Vector2(38, 40)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark

static func box(fill: Color = PANEL, border: Color = Color("3b626a"), padding: int = 18) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = border
	b.set_border_width_all(1)
	b.border_width_top = 2
	b.set_content_margin_all(padding)
	b.shadow_color = Color(0, 0, 0, 0.25)
	b.shadow_size = 4
	b.shadow_offset = Vector2(3, 4)
	return b

## Lightweight shared pause chrome; the paused scene remains visible behind it.
static func pause_panel(unit: float = 1.0) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(Color("0A1730",.86),Color("8FF0E6",.38),ceili(22*unit))
	style.set_border_width_all(1)
	style.set_corner_radius_all(ceili(20*unit))
	style.corner_detail = 8
	style.shadow_color = Color("050B18",.32)
	style.shadow_size = ceili(18*unit)
	style.shadow_offset = Vector2(0,6*unit)
	return style

## Style existing pause controls without changing their callbacks or touch targets.
static func style_pause_button(button: Button, primary: bool = false, unit: float = 1.0) -> void:
	for state: String in ["normal","hover","pressed","focus"]:
		var fill: Color = Color("153B37",.62) if primary else Color("102040",.22)
		if state in ["hover","pressed"]: fill = Color("153B37",.88)
		var border: Color = Color("4FE0D4",.65) if primary else Color("8FF0E6",.16)
		if state == "focus":
			fill = Color.TRANSPARENT
			border = Color("8FF0E6",.8)
		var style: StyleBoxFlat = box(fill,border,ceili(12*unit))
		style.set_border_width_all(1)
		style.set_corner_radius_all(ceili(12*unit))
		style.shadow_size = 0
		button.add_theme_stylebox_override(state,style)
	for state: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,Color("8FF0E6") if primary else Color("F3ECD6"))

## Shared beveled pages for the Worlds and Missions journals.
static func journal_box(fill: Color, border: Color, padding: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = box(fill, border, padding)
	style.set_border_width_all(2)
	style.border_width_bottom = 5
	style.set_corner_radius_all(12)
	style.corner_detail = 1
	style.shadow_size = 6
	return style

static func label(text: String, font_size: int = 24, color: Color = TEXT, heading: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", TITLE if heading else FONT)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, callback: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(100, 48)
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 24)
	style_button(b, primary)
	if text.to_lower() in ["back", "previous", "resources", "review lesson"]:
		b.add_theme_color_override("font_color", Color("#BDD6FF"))
		b.add_theme_stylebox_override("normal", box(Color("#102040"), Color("#516F9D"), 10))
		b.add_theme_stylebox_override("hover", box(Color("#BDD6FF"), Color("#4F8CFF"), 10))
		b.add_theme_stylebox_override("pressed", box(Color("#94B9EA"), Color("#4F8CFF"), 10))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if callback.is_valid():
		b.pressed.connect(callback)
	return b

## Reapply the same terminal chrome to existing controls without replacing signals.
static func style_button(b: Button, primary: bool = false) -> void:
	b.add_theme_color_override("font_color", BG if primary else TEXT)
	b.add_theme_color_override("font_hover_color", BG)
	b.add_theme_color_override("font_pressed_color", BG)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_stylebox_override("normal", box(TEAL if primary else PANEL, TEAL if primary else Color("3b626a"), 10))
	b.add_theme_stylebox_override("hover", box(TEAL, TEXT, 10))
	b.add_theme_stylebox_override("pressed", box(GOLD, TEXT, 10))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD, 0))
	b.add_theme_stylebox_override("disabled", box(BG, Color("29424b"), 10))

static func column(parent: Node, spacing: int = 14) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", spacing)
	parent.add_child(c)
	return c

static func lock_topic(button: Button, reason: String) -> void:
	button.disabled = true
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	button.tooltip_text = reason
	button.text = "LOCKED / " + button.text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var style := box(Color("1b2027"), Color("48505a"), 10)
	style.content_margin_left = 48
	button.add_theme_stylebox_override("disabled", style)
	button.add_theme_color_override("font_disabled_color", Color("aeb5bd"))
	var icon := IntelPixelIcon.new()
	icon.name = "LockIcon"
	icon.kind = IntelPixelIcon.Kind.LOCK
	icon.ink_override = Color("aeb5bd")
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = 10
	icon.offset_right = 38
	icon.offset_top = -14
	icon.offset_bottom = 14
	button.add_child(icon)

static func panel(parent: Node, fill: Color = PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(fill))
	parent.add_child(p)
	return p

static func scroll_column(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var content := column(scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return content

static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

## Apply to new roadmap/quiz controls only; preserve authored sizes on resize.
static func fit_touch(root: Control) -> void:
	var viewport: Vector2 = root.get_viewport_rect().size
	var window: Vector2 = Vector2(root.get_window().size)
	var physical: float = maxf(0.25, minf(window.x / viewport.x, window.y / viewport.y))
	for child: Node in root.find_children("*", "Control", true, false):
		var control: Control = child as Control
		if control is Label or control is Button:
			if not control.has_meta("touch_font"):
				control.set_meta("touch_font", control.get_theme_font_size("font_size"))
			control.add_theme_font_size_override("font_size", maxi(int(control.get_meta("touch_font")), ceili(16 / physical)))
		if control is Button:
			if not control.has_meta("touch_size"):
				control.set_meta("touch_size", control.custom_minimum_size)
			var original: Vector2 = control.get_meta("touch_size")
			control.custom_minimum_size = Vector2(maxf(original.x, 48 / physical), maxf(original.y, 48 / physical))
			if not control.text.contains("\n") and control.text.length() <= 16:
				control.autowrap_mode = TextServer.AUTOWRAP_OFF
				control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, control.get_theme_font("font").get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x + 28)

static func shell(host: Control, title: String, back: Callable) -> Dictionary:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	var margin := SafeAreaContainer.new()
	margin.extra_margin = 24
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	host.add_child(margin)
	var layout := column(margin, 20)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	layout.add_child(header)
	var back_button := button("BACK", back)
	back_button.custom_minimum_size.x = 110
	header.add_child(back_button)
	var name_label := label(title, 20, TEXT, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(name_label)
	var crt := ColorRect.new()
	crt.name = "CRTOverlay"
	crt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){ float line = step(0.68, fract(FRAGCOORD.y / 3.0)); vec2 p = UV * 2.0 - 1.0; float edge = pow(max(abs(p.x), abs(p.y)), 5.0); COLOR = vec4(0.01,0.04,0.04, line * 0.045 + edge * 0.16); }"
	var mat := ShaderMaterial.new()
	mat.shader = shader
	crt.material = mat
	crt.visible = true
	host.add_child(crt)
	return {"layout": layout, "back": back_button, "title": name_label, "crt": crt}
