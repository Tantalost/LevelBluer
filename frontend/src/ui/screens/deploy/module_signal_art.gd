extends Control
## Story artwork lives behind the handset. All coordinates are relative to the safe body.
const UI = preload("res://src/ui/screens/intel/study_ui.gd")
const INK := Color("050B18")
const ICE := Color("8FF0E6")
const CYAN := Color("4FE0D4")
const CREAM := Color("F3ECD6")
const BLUE := Color("2E6BFF")
const HOOKS: Array[String] = [
	"John gets a paid survey.\nWho sent the offer?",
	"A delivery text asks Amani\nfor a code. Why?",
	"A caller warns Stephanie.\nIs her account at risk?",
	"A new coordinator?\nSir Rham checks the story.",
	"A free file lands in chat.\nShould Mika open it?"
]
const MODULE_TWO_TITLES: PackedStringArray = ["The Missing Delivery", "A Code I Didn't Request", "The Familiar Name", "Last Chance", "Keep the Code"]
const MODULE_THREE_TITLES: PackedStringArray = ["The Helpful Caller", "They Know My Name", "Don't Hang Up", "Call Back, Safely", "The Voice Loses Control"]
const MODULE_FIVE_TITLES: PackedStringArray = ["A Gift for the Club","Just Open It","Everyone Already Has It","Four Connections","Close the Connection"]
const MODULE_FOUR_TITLES: PackedStringArray = ["Here to Help", "A Consistent Story", "The Exception", "Ask the Real Office", "The Mask Holds"]
const SHEETS: Array[String] = ["chapter1_john", "story_amani_poses", "story_liza_poses", "", "story_mika_poses"]
const POSES: Array[int] = [5, 3, 5, 2, 3]

var margin_left: float
var margin_top: float
var unfold: float = 1.0
var inbox: bool = false
var chapter: int
var subject: String
var cover: Texture2D
var stars: int
var module_index: int = 0
var title: String
var domain: String
var reason: String
var chapters: Array[bool] = []
var lessons: String
var action: Rect2
var portrait: Texture2D
var sweep: float = 1.0:
	set(value):
		sweep = value
		queue_redraw()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	AssetManager.sync_finished.connect(sync_portrait)

func sync_portrait(_ok: bool = true) -> void:
	if inbox:
		cover = chapter_art(module_index, chapter)
	var pose: int = POSES[module_index]
	portrait = null
	if module_index == 3:
		portrait = AssetManager.get_rham_portrait(pose)
	else:
		var sheet: Texture2D = AssetManager.get_texture(SHEETS[module_index])
		if sheet != null:
			var cell: Vector2 = sheet.get_size() / Vector2(3, 2)
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(Vector2(pose % 3, int(pose / 3)) * cell, cell)
			atlas.filter_clip = true
			portrait = atlas
	queue_redraw()

static func chapter_title(module_index: int, index: int) -> String:
	match module_index:
		1: return MODULE_TWO_TITLES[index]
		2: return MODULE_THREE_TITLES[index]
		3: return MODULE_FOUR_TITLES[index]
		4: return MODULE_FIVE_TITLES[index]
		_: return ["The Survey", "The Advisor Email", "The Payout", "The Prize", "Confrontation"][index]

static func chapter_art(module_index: int, index: int) -> Texture2D:
	if module_index == 4:
		var definition: GDScript = PlayerManager.story_definition("mod_%02d_ch_%02d" % [module_index + 1, index + 1])
		if definition != null and definition.get("BACKGROUND_ASSET") is String:
			return AssetManager.get_texture(str(definition.get("BACKGROUND_ASSET")))
		return AssetManager.get_texture("module5_mystery_title_v1")
	if module_index == 3: return AssetManager.get_texture("story_bg_mod4_faculty_workroom_v1" if index == 0 else "story_bg_mod4_admin_reception_v1" if index == 1 else "story_bg_mod4_consultation_room_v1" if index == 2 else "story_bg_mod4_records_office_v1" if index == 3 else "story_bg_mod4_briefing_room_v1")
	if module_index == 2:
		var artwork: PackedStringArray = ["story_bg_mod3_briefing_classroom_v1", "story_bg_mod3_library_research_v1", "story_bg_mod3_rain_courtyard_v1", "story_bg_mod3_quiet_study_room_v1", "module3_mystery_title_v1"]
		return AssetManager.get_texture(artwork[clampi(index, 0, artwork.size() - 1)])
	if module_index == 1:
		var cover: Texture2D = AssetManager.get_texture("module2_chapter_%02d_cover_v1" % (index + 1))
		if cover != null: return cover
		return AssetManager.get_texture("story_bg_club_corridor_afternoon" if index == 2 else "story_bg_event_room_day")
	var covers: PackedStringArray = ["story_bg_john_desk_night", "story_chapter2_cover", "story_chapter3_cover", "story_chapter4_cover", "opening_collector_meeting_v2"]
	return AssetManager.get_texture(covers[clampi(index, 0, covers.size()-1)])

class Text:
	static func line(canvas: Control, copy: String, area: Rect2, pixels: float, color: Color, centered: bool = false) -> void:
		var font: Font = UI.FONT
		var pt: int = maxi(12, roundi(pixels))
		var width: float = font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x
		if width > area.size.x:
			pt = maxi(12, floori(pt * area.size.x / width))
			while pt > 12 and font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, pt).x > area.size.x:
				pt -= 1
		var baseline: float = area.position.y + (area.size.y - font.get_height(pt)) * 0.5 + font.get_ascent(pt)
		canvas.draw_string(font, Vector2(area.position.x, baseline).round(), copy,
			HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT, area.size.x, pt, color)

func _draw() -> void:
	if size.x < 1 or size.y < 1 or title.is_empty() or unfold <= 0.0: return
	var viewport: Rect2 = get_viewport_rect()
	var left: float = -margin_left
	var right: float = viewport.end.x + left
	var bottom: float = viewport.size.y - margin_top
	var w: float = size.x
	var h: float = size.y
	var offset: float = (unfold - 1.0) * viewport.size.x
	draw_set_transform(Vector2(offset, 0))
	draw_rect(Rect2(left, -5, viewport.size.x, bottom + 5), Color("123FC4"))
	var center: Vector2 = Vector2(w * 0.5, h * 0.493)
	var radius: float = minf(w * 0.249, h * 0.492)
	draw_circle(center, radius, BLUE)
	draw_circle(center, radius * 0.84, CYAN)
	for i: int in 3:
		var ring: float = radius * (0.94 + i * 0.085)
		var trim: float = acos(minf(1.0, center.y / ring))
		draw_arc(center, ring, -PI * 0.5 + trim, PI * 1.5 - trim, 96, Color(ICE, 0.6), 2)
	for i: int in 14:
		var start: Vector2 = Vector2(right - i * 36, 0)
		draw_line(start, start + Vector2(-h * 0.46, h), Color(ICE, 0.16), 2 if i % 4 else 10)
	for i: int in 6:
		var point: Vector2 = Vector2(right - (i * 93) % 350, h * (0.06 + i * 0.082))
		draw_rect(Rect2(point - Vector2(7, 1), Vector2(14, 2)), ICE)
		draw_rect(Rect2(point - Vector2(1, 7), Vector2(2, 14)), ICE)
	_skyline(right, bottom)
	# The diagonal night sky keeps the copy readable even on the widest poses.
	var edge: float = w * 0.42
	draw_colored_polygon([Vector2(left,-5), Vector2(edge,-5), Vector2(w * 0.30,bottom), Vector2(left,bottom)], INK)
	draw_line(Vector2(edge,-5), Vector2(w * 0.30,bottom), BLUE, 9)
	for row: int in 11:
		for col: int in 14:
			var dot: float = maxf(0.0, 6.0 - (row + col) * 0.36)
			draw_rect(Rect2(edge - row * 4 - 16 - col * 14, row * 14, dot, dot), Color("173058"))
	var shift: float = (1.0 - sweep) * w * 0.062
	if portrait != null:
		var height: float = minf(bottom * 1.16, w * 0.60)
		var width: float = height * portrait.get_width() / portrait.get_height()
		var dest: Rect2 = Rect2(w * 0.50 - width * 0.5 + shift, maxf(0, bottom - height), width, height)
		draw_texture_rect(portrait, Rect2(dest.position + Vector2(12, 5), dest.size), false, Color("061771"))
		draw_texture_rect(portrait, dest, false, Color.WHITE if reason.is_empty() or inbox else Color("182963"))
	else:
		Text.line(self, "%02d" % (module_index + 1), Rect2(w * 0.35, h * 0.15, w * 0.3, h * 0.55), h * 0.48, INK, true)
	draw_set_transform(Vector2(offset - shift * 0.55, 0))
	if inbox:
		var edge_x: float = action.end.x + w * 0.034
		draw_colored_polygon([Vector2(left,0), Vector2(edge_x + 16,0),
			Vector2(edge_x,bottom), Vector2(left,bottom)], Color(INK,0.94))
		_chapter_preview()
	else:
		_briefing(left, bottom)
	draw_set_transform(Vector2.ZERO)

func _skyline(right: float, bottom: float) -> void:
	var unit: float = size.y / 100.0
	for layer: int in 2:
		var x: float = right
		var i: int = 0
		while x > size.x * 0.29:
			var width: float = unit * (6 + (i * 7 + layer) % 9)
			var top: float = bottom - unit * (17 + (i * 13 + 4) % 27 - layer * 10)
			var color: Color = Color("0C2885") if layer == 0 else Color("081854")
			draw_rect(Rect2(x - width, top, width + 1, bottom - top), color)
			if i % 3 == 0:
				draw_line(Vector2(x - width * 0.5, top), Vector2(x - width * 0.5, top - unit * 8), color, 3)
			for floor_index: int in 6:
				if (floor_index + i) % 3 != 0:
					draw_rect(Rect2(x - width + unit, top + unit * (floor_index * 3 + 2), width * 0.36, unit), Color(ICE, 0.4))
			x -= width
			i += 1

func _chapter_preview() -> void:
	var x: float = action.position.x
	var h: float = action.position.y
	var w: float = action.size.x
	Text.line(self, "%s  /  %02d" % [title, chapter + 1], Rect2(x,h * 0.025,w,h * 0.095), 30, ICE)
	var photo: Rect2 = Rect2(x,h * 0.155,w,h * 0.421)
	draw_rect(photo.grow(3), CYAN)
	draw_rect(photo, Color("102040"))
	if cover != null:
		var source: Vector2 = cover.get_size()
		var crop: Vector2 = photo.size * minf(source.x / photo.size.x, source.y / photo.size.y)
		draw_texture_rect_region(cover, photo, Rect2((source - crop) * 0.5, crop))
	Text.line(self, subject, Rect2(x,h * 0.602,w,h * 0.135), 43, CREAM)
	if not reason.is_empty():
		var lines: PackedStringArray = reason.split("\n")
		for i: int in lines.size():
			Text.line(self, lines[i], Rect2(x,h * (0.76 + i * 0.09),w,h * 0.09), 28, Color("FFCC73"))
	else:
		Text.line(self, "CHAPTERS  %d/5" % chapters.count(true), Rect2(x,h * 0.766,w * 0.5,h * 0.11), 26, ICE)
		Text.line(self, "STARS  %d/3" % stars, Rect2(x + w * 0.6,h * 0.766,w * 0.4,h * 0.11), 26, Color("FFCC73"))

func _briefing(left: float, bottom: float) -> void:
	var x: float = action.position.x
	var w: float = action.size.x
	var h: float = action.position.y
	var label_size: float = clampf(maxf(size.y * 0.046, w * 0.062), 26, 34)
	draw_rect(Rect2(x, h * 0.05, w * 0.85, h * 0.084), CYAN)
	Text.line(self, "CASE %02d   /   %s" % [module_index + 1, domain], Rect2(x + 6, h * 0.05, w * 0.85 - 12, h * 0.084), label_size, INK, true)
	var words: PackedStringArray = title.split(" ", false, 1)
	var pixels: float = minf(h * 0.224, w * 1.80 / maxf(words[0].length(), words[-1].length()))
	for i: int in words.size():
		var area: Rect2 = Rect2(x, h * 0.24 + (i - 0.5) * minf(pixels * 0.87, h * 0.177), w, h * 0.18)
		Text.line(self, words[i], Rect2(area.position + Vector2(5, 5), area.size), pixels, Color("123FC4"))
		Text.line(self, words[i], area, pixels, CREAM if i == 0 else ICE)
	var lines: PackedStringArray = HOOKS[module_index].split("\n")
	draw_colored_polygon([Vector2(left,h * 0.535),Vector2(x + w * 1.1,h * 0.535),
		Vector2(x + w * 1.04,h * 0.72),Vector2(left,h * 0.72)], Color(INK, 0.95))
	for i: int in lines.size():
		Text.line(self, lines[i], Rect2(x, h * (0.552 + i * 0.076), w * 1.04, h * 0.07), label_size + 4, Color.WHITE)
	draw_colored_polygon([Vector2(left, h * 0.76), Vector2(x + w * 1.18, h * 0.76),
		Vector2(x + w * 1.05, bottom), Vector2(left, bottom)], Color(INK, 0.96))
	if not reason.is_empty():
		var parts: PackedStringArray = reason.split("\n")
		for i: int in parts.size():
			Text.line(self, parts[i], Rect2(x, h * (0.79 + i * 0.08), w, h * 0.08), label_size + 1, Color("FFCC73"))
		return
	Text.line(self, "CHAPTERS  %d/5" % chapters.count(true), Rect2(x,h * 0.778,w * 0.50,h * 0.08), label_size, CREAM)
	Text.line(self, lessons, Rect2(x + w * 0.56,h * 0.778,w * 0.44,h * 0.08), label_size - 1, Color("ACCAFA"))
	for i: int in chapters.size():
		var pos: Vector2 = Vector2(x + i * w * 0.20, h * 0.886)
		var dx: Vector2 = Vector2(w * 0.18, 0)
		var dy: Vector2 = Vector2(-5, h * 0.043)
		draw_colored_polygon([pos, pos + dx, pos + dx + dy, pos + dy], CYAN if chapters[i] else Color("294776"))
		if chapters[i]:
			var mid: Vector2 = pos + (dx + dy) * 0.5
			draw_polyline([mid + Vector2(-7,0),mid + Vector2(-2,5),mid + Vector2(7,-5)], INK, 3)

class Handset extends Control:
	var inbox: bool
	var list_top: float
	var wake: float = 1.0
	var boot_text: String = ""
	var pulse: float = 1.0

	func _signal() -> void:
		var origin: Vector2 = size * 0.5
		var alpha: float = sin(PI * pulse)
		for i: int in 3:
			var radius: float = size.y * (0.42 + pulse * 0.55 - i * 0.087)
			draw_arc(origin, radius, 0, TAU, 120, Color(CYAN, alpha * (0.5 - i * 0.13)), 2)
			draw_arc(origin, radius, pulse * TAU + i * PI, pulse * TAU + i * PI + 0.55, 24, Color(ICE, alpha), 6)
		for i: int in 64:
			var ray: Vector2 = Vector2.from_angle(TAU * i / 64.0)
			var pos: Vector2 = origin + ray * size.y * (0.38 + 0.35 * pulse)
			draw_line(pos, pos + ray * (38 if i % 4 == 0 else 11), Color(BLUE, alpha), 4)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 0 or h <= 0: return
		if pulse < 1.0: _signal()
		var frame: Rect2 = Rect2(Vector2.ZERO, size)
		var radius: int = roundi(w * 0.116)
		var rim: StyleBoxFlat = UI.box(INK, ICE, 0)
		rim.set_corner_radius_all(radius)
		rim.set_border_width_all(3)
		rim.shadow_color = Color("021344", 0.8)
		rim.shadow_size = 2
		rim.shadow_offset = Vector2(12, 10)
		for y: float in [0.21, 0.34, 0.47]:
			draw_rect(Rect2(w - 2 if y > 0.4 else -5.0, y * h, 7, h * 0.09), ICE)
		draw_style_box(rim, frame)
		var glass: StyleBoxFlat = UI.box(INK.lerp(Color("102040"), wake), Color("173058"), 0)
		glass.set_corner_radius_all(roundi(radius * 0.72))
		glass.set_border_width_all(2)
		glass.shadow_size = 0
		draw_style_box(glass, frame.grow(-w * 0.038))
		var lens: StyleBoxFlat = UI.box(INK, INK, 0)
		lens.shadow_size = 0
		lens.set_corner_radius_all(24)
		draw_style_box(lens, Rect2(w * 0.38,h * 0.042,w * 0.24,h * 0.038))
		draw_circle(Vector2(w * 0.565, h * 0.061), 4, Color("173058"))
		if wake <= 0: return
		var ink: Color = Color(ICE, wake)
		Text.line(self, "LB", Rect2(w * 0.10,h * 0.04,w * 0.2,h * 0.044), h * 0.044, ink)
		for i: int in 4:
			draw_rect(Rect2(w * (0.708 + i * 0.023), h * (0.075 - 0.007 * (i + 1)), w * 0.015, h * 0.007 * (i + 1)), ink)
		draw_rect(Rect2(w * 0.83,h * 0.052,w * 0.079,h * 0.021), ink, false, 2)
		draw_rect(Rect2(w * 0.842,h * 0.058,w * 0.048,h * 0.01), ink)
		draw_rect(Rect2(w * 0.36,h * 0.947,w * 0.28,4), ink)
		if not boot_text.is_empty():
			Text.line(self, boot_text, Rect2(w * 0.075,h * 0.425,w * 0.85,h * 0.12), w * 0.098, ink, true)
			draw_rect(Rect2(w * 0.15, h * 0.56, w * 0.70 * wake, 4), CYAN)
		else:
			var band: float = list_top - h * 0.105
			Text.line(self, "CHAPTERS" if inbox else "SELECT CASE", Rect2(w * 0.08,h * 0.085,w * 0.84,band),
				minf(w * 0.108,band * 0.84), CREAM, true)
			draw_rect(Rect2(w * 0.085,list_top - h * 0.021,w * 0.83,2), Color("365584"))

class AppFace extends Control:
	const SYMBOLS: Array[IntelPixelIcon.Kind] = [IntelPixelIcon.Kind.ENVELOPE, IntelPixelIcon.Kind.CHAT,
		IntelPixelIcon.Kind.PHONE, IntelPixelIcon.Kind.BADGE, IntelPixelIcon.Kind.FOLDER]
	const LABELS: Array[String] = ["MAIL", "TEXT", "CALLS", "ID", "FILES"]
	var inbox: bool
	var caption: String
	var status: String
	var index: int
	var selected: bool
	const RECEIVER: Array[String] = [
		".###........", "#####.......", "#####.......", "#####.......",
		".###........", ".####.......", "..####......", "...####..##.",
		"....########", ".....#######", ".......#####", "........###."
	]
	var glyph: IntelPixelIcon = IntelPixelIcon.new()
	var lock: IntelPixelIcon = IntelPixelIcon.new()

	func _init(id: int) -> void:
		index = id
		mouse_filter = MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		glyph.kind = SYMBOLS[index]
		glyph.visible = index != 2
		lock.kind = IntelPixelIcon.Kind.LOCK
		lock.ink_override = Color("FFB648")
		add_child(glyph)
		add_child(lock)
		resized.connect(fit)

	func fit() -> void:
		if inbox:
			lock.size = Vector2.ONE * (48 if size.x >= 300 else 32)
			lock.position = (Vector2(size.x * 0.915, size.y * 0.54) - lock.size * 0.5).round()
			return
		var wide: bool = index == 4
		var side: float = minf(size.y * (0.68 if wide else 0.61), size.x * 0.60)
		glyph.size = Vector2.ONE * side
		glyph.position = (size * Vector2(0.32 if wide else 0.50, 0.49 if wide else 0.405) - glyph.size * 0.5).round()
		lock.size = Vector2.ONE * 32
		lock.position = Vector2(size.x - 36, 3)

	func _draw() -> void:
		if inbox:
			_message()
			return
		var color: Color = ICE if selected else Color("BDD6FF")
		if lock.visible: color = Color("A2B4D7")
		if index == 2:
			var pixel: float = floorf(glyph.size.x / 17)
			var origin: Vector2 = (glyph.position + glyph.size * 0.5 - Vector2.ONE * (pixel * 6)).round()
			for row: int in RECEIVER.size():
				for col: int in RECEIVER[row].length():
					if RECEIVER[row][col] == "#":
						draw_rect(Rect2(origin + Vector2(col, row) * pixel, Vector2.ONE * pixel), color)
		else:
			glyph.ink_override = color
		var w: float = size.x
		var h: float = size.y
		if selected:
			draw_rect(Rect2(1,1,w - 2,h - 2), CYAN, false, 4)
			draw_colored_polygon([Vector2(0,h * 0.36),Vector2(13,h * 0.47),Vector2(0,h * 0.58)], CYAN)
		Text.line(self, "%02d" % (index + 1), Rect2(9,3,37,26), 22, color)
		var area: Rect2 = Rect2(w * 0.46,0,w * 0.34,h) if index == 4 else Rect2(6,h * 0.66,w - 12,h * 0.29)
		Text.line(self, LABELS[index], area, clampf(w * 0.215, 27, 34), CREAM if selected else color, true)

	func _message() -> void:
		var w: float = size.x
		var h: float = size.y
		var ink: Color = Color("ACC0DC") if lock.visible else CREAM
		var accent: Color = Color("FFB648") if lock.visible else ICE
		if selected:
			draw_rect(Rect2(0,0,5,h), CYAN)
		Text.line(self, "%02d    %s" % [index + 1, status],Rect2(w * 0.06,h * 0.06,w * 0.77,h * 0.34),
			minf(24, h * 0.28), accent)
		var lines: PackedStringArray = caption.split("\n")
		var line_height: float = h * 0.55 / lines.size()
		for i: int in lines.size():
			Text.line(self, lines[i],Rect2(w * 0.06,h * 0.385 + i * line_height,w * 0.805,line_height),
				minf(31,line_height * 1.06),ink)
		if not lock.visible:
			_arrow(accent)

	func _arrow(ink: Color) -> void:
		var unit: float = maxf(2,roundf(size.x / 110.0))
		for i: int in 7:
			var offset: Vector2 = Vector2(1.5 - absf(i - 3), i - 3.5)
			draw_rect(Rect2((Vector2(size.x * 0.93,size.y * 0.5) + offset * unit).round(),Vector2(2,1) * unit), ink)
