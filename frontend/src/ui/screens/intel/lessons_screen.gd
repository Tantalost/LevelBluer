class_name LessonsScreen
extends BaseScreen
## A preview never grants access. The same account rules gate both actions.
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const NAVY: Color = Color("050B18")
const BLUE: Color = Color("2E6BFF")
const CYAN: Color = Color("4FE0D4")
const ICE: Color = Color("8FF0E6")
const CREAM: Color = Color("F3ECD6")
const GREEN: Color = Color("33D17A")
const CAST: Array[String] = ["John","Amani","Stephanie","Sir Rham","Mika"]
const SHEETS: Array[String] = ["chapter1_john","story_amani_poses","story_liza_poses","","story_mika_poses"]
const POSES: Array[int] = [0,4,3,3,1]
const QUESTIONS: Array[String] = [
	"Which email is after your password?",
	"Why does this text need your code?",
	"Would you trust the voice on the call?",
	"Is that really a school coordinator?",
	"Would you open the free gift file?",
]
const SYMBOLS: Array[IntelPixelIcon.Kind] = [IntelPixelIcon.Kind.ENVELOPE,IntelPixelIcon.Kind.CHAT,IntelPixelIcon.Kind.PHONE,IntelPixelIcon.Kind.BADGE,IntelPixelIcon.Kind.FOLDER]

var account: Object
var _modules: Array[Dictionary] = []
var _cards: Array[Button] = []
var _selected_index: int = 0
var _transition: Tween
var _entry_pending: bool = false
var _stage: Control
var _journey_backdrop: JourneyBackdrop
var _poster: Control
var _shadow: TextureRect
var _portrait: TextureRect
var _offline_icon: IntelPixelIcon
var _feature: Feature
var _back: Action
var _school: Action
var _practice: Action
var _heading: Label
var _tile: Action
var _checkpoint: Action
var _details: Action
var _detail: Control
var _detail_hint: String
var _pretest_result: String
var _checkpoint_goal: String
var _required: Array = []
var _unit: float = 1.0

# The same angled edge ties the five tabs, title strip and action buttons together.
static func ribbon(canvas: Control, area: Rect2, cut: float, fill: Color) -> void:
	var low: Vector2 = area.position
	var high: Vector2 = area.end
	canvas.draw_colored_polygon(PackedVector2Array([
		low+Vector2(cut,0),Vector2(high.x,low.y),high-Vector2(cut,0),Vector2(low.x,high.y)
	]),fill)

static func line(canvas: Control, copy: String, area: Rect2, pixels: int, color: Color, center: bool = false) -> void:
	if copy.is_empty(): return
	var font: Font = UI.FONT
	var width: float = font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	if width > area.size.x:
		pixels = maxi(12,floori(pixels*area.size.x/width))
		width = font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	var point: Vector2 = area.position
	if center: point.x += (area.size.x-width)*0.5
	point.y += (area.size.y-font.get_height(pixels))*0.5+font.get_ascent(pixels)
	canvas.draw_string(font,point.round(),copy,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)

# Temporary artwork on TransitionManager's input veil. Both directions sample
# the same motion. The navigation callback runs when the artwork fills the view.
class Passage extends Control:
	var progress: float = 0.0:
		set(value):
			progress = value
			queue_redraw()
	var origin: Rect2
	var icon: IntelPixelIcon
	var shear: float

	func _init(source: Control) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		origin = source.get_global_rect()
		if source is IntelPixelIcon:
			icon = IntelPixelIcon.new()
			icon.kind = source.kind
			icon.ink_override = NAVY
			icon.size = Vector2.ONE * 128
			add_child(icon)
		elif source is HudGeoButton:
			shear = source.shear

	func _draw() -> void:
		if size.x <= 0 or size.y <= 0: return
		if icon == null:
			_draw_ribbon()
		else:
			_draw_signal()

	func _draw_ribbon() -> void:
		var spread: float = smoothstep(0.0, 0.49, progress)
		var slide: float = smoothstep(0.5, 1.0, progress)
		var full: Rect2 = Rect2(-size.x * 0.34, -8, size.x * 1.68, size.y + 16)
		var area: Rect2 = Rect2(origin.position.lerp(full.position, spread), origin.size.lerp(full.size, spread))
		area.position.x += size.x * 1.42 * slide
		var cut: float = lerpf(minf(shear, origin.size.x * 0.35), size.x * 0.27, spread)
		var tip: float = lerpf(origin.size.y, cut, spread)
		var p: Vector2 = area.position
		var q: Vector2 = area.end
		var edge: PackedVector2Array = [
			Vector2(p.x + cut * 0.5 * spread, p.y + area.size.y * 0.5), Vector2(p.x + cut, p.y),
			Vector2(q.x, p.y), Vector2(q.x - tip, q.y), Vector2(p.x + cut * (1.0 - spread), q.y)
		]
		draw_colored_polygon(edge, BLUE)
		edge.append(edge[0])
		draw_polyline(edge, CYAN, 3.0 + 12.0 * spread)
		# Echo the halftone and parallel edges of the live Journey backdrop.
		var unit: float = area.size.y / 42.0
		for row: int in 9:
			for col: int in 15 - row:
				var pos: Vector2 = Vector2(q.x - tip * 0.39 - unit * (col + row * 0.5), p.y + unit * (row + 1))
				var dot: float = unit * (0.37 - (row + col) * 0.021)
				draw_circle(pos, dot, Color("1643C0"), 8)
				draw_circle(area.get_center() * 2.0 - pos, dot, Color("1643C0"), 8)
		for i: int in 3:
			var stripe: float = area.size.x * (0.019 + 0.023 * i)
			var band: Rect2 = Rect2(p.x + stripe, p.y, cut + 4.0 + 7.0 * spread, area.size.y)
			LessonsScreen.ribbon(self, band, cut, ICE if i == 0 else Color("1643C0"))
		var panel: Rect2 = area.grow_individual(-tip, 0, -tip, 0)
		var pixels: int = roundi(minf(size.y * 0.19, area.size.y * 0.46))
		var shadow: Rect2 = Rect2(panel.position + Vector2(0.46, 0.38) * unit, panel.size)
		LessonsScreen.line(self, "LESSONS", shadow, pixels, Color("103CCB"), true)
		LessonsScreen.line(self, "LESSONS", panel, pixels, CREAM, true)

	func _draw_signal() -> void:
		var expand: float = smoothstep(0.0, 0.49, progress)
		var reveal: float = smoothstep(0.50, 1.0, progress)
		var point: Vector2 = origin.get_center().lerp(size * 0.5, expand)
		var radius: float = size.length() * 0.52
		var outside: float = radius * expand
		var inside: float = radius * reveal
		if reveal == 0.0:
			if outside > 0.0: draw_circle(point, outside, NAVY)
		else:
			# An expanding aperture uncovers the live map or module opening.
			var thickness: float = radius + 4.0 - inside
			draw_arc(point, inside + thickness * 0.5, 0.0, TAU, 128, NAVY, thickness)
		var rim: float = outside if reveal == 0.0 else inside
		if rim > 1.0:
			draw_arc(point, rim, 0, TAU, 96, CYAN, 5.0)
		var unit: float = minf(size.y, size.x * 0.57)
		var disc: float = lerpf(origin.size.y * 0.5, unit * 0.165, expand) * (1.0 - smoothstep(0.5, 0.69, progress))
		icon.visible = disc > 3
		if not icon.visible: return
		draw_circle(point, disc, CYAN)
		var spin: float = progress * PI
		for i: int in 6:
			var angle: float = spin + i * TAU / 6.0
			draw_arc(point, disc * 1.22, angle, angle + 0.76, 16, BLUE, disc * 0.055)
			draw_circle(point + Vector2.from_angle(-spin + i * TAU / 6.0) * disc * 1.46, disc * 0.045, CREAM)
		# The icon atlas reserves empty pixel rows below each glyph.
		var baseline: float = 2.5 if icon.kind in [IntelPixelIcon.Kind.ENVELOPE, IntelPixelIcon.Kind.BADGE] else 1.0 if icon.kind == IntelPixelIcon.Kind.FOLDER else 2.0
		icon.scale = Vector2.ONE * disc * 1.22 / icon.size.x
		icon.position = point - Vector2(64, 64 - baseline * 8 * expand) * icon.scale

class JourneyBackdrop extends Control:
	var number: String = "01"
	var phase: float = 0.0
	var focus: Vector2
	var unit: float = 1.0
	var shift: float = 0.0:
		set(value):
			shift = value
			queue_redraw()
	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		clip_contents = true
		resized.connect(queue_redraw)
	func _process(delta: float) -> void:
		if not is_visible_in_tree() or SettingsService.reduced_motion: return
		var last: int = int(phase*24)
		phase = fmod(phase+delta,TAU*10)
		if last != int(phase*24): queue_redraw()
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(Vector2.ZERO,size),Color("071A4C"))
		LessonsScreen.ribbon(self,Rect2(-w*0.4,0,w*1.04,h),w*0.27,NAVY)
		LessonsScreen.ribbon(self,Rect2(w*0.36,0,w,h),w*0.23,Color("103CCB"))
		LessonsScreen.ribbon(self,Rect2(w*0.37,0,w,h),w*0.23,Color("1956F7"))
		LessonsScreen.ribbon(self,Rect2(w*0.73,0,w*0.65,h),w*0.19,Color("158EFF"))
		draw_circle(focus,h*0.405,Color("51E8E0"))
		var angle: float = 0.0 if SettingsService.reduced_motion else phase*0.2
		for i: int in 3:
			var start: float = angle+i*2.1
			draw_arc(focus,h*(0.426+i*0.015),start,start+1.65,66,Color(ICE,0.85),3.0*unit,true)
			draw_circle(focus+Vector2.from_angle(start)*h*(0.426+i*0.015),6*unit,CREAM)
		# Offset, pulsing dot screen over the blue field.
		for row: int in 22:
			for col: int in 18:
				var p: Vector2 = Vector2(w-(col+0.5*(row%2))*18*unit,h*0.15+row*18*unit)
				var ink: float = clampf(1.0-col/17.0+0.1*sin(angle*5+row*0.45),0,1)
				if ink>0.1: draw_circle(p,ink*5*unit,Color("003897",0.45),8)
		var digits: Rect2 = Rect2(w*0.45,h*0.04+shift*unit,w*0.25,h*0.57)
		LessonsScreen.line(self,number,digits,roundi(332*unit),Color(ICE,0.65),true)
		for i: int in 5:
			var d: float = i*17*unit
			LessonsScreen.ribbon(self,Rect2(w-200*unit+d,0,125*unit,h*0.38),116*unit,Color(CREAM,0.7))
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(w,0),Vector2(w,h*0.095),Vector2(0,h*0.16)]),NAVY)
		draw_colored_polygon(PackedVector2Array([Vector2(0,h*0.91),Vector2(w,h*0.70),size,Vector2(0,h)]),Color("031546"))

class Action extends Button:
	var caption: String
	var note: String
	var fill: Color = Color("102040")
	var ink: Color = CREAM
	var unit: float = 1.0
	var pixels: int = 30
	var min_text: int = 20
	func _ready() -> void:
		for state: String in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
			add_theme_stylebox_override(state,StyleBoxEmpty.new())
		pressed.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
	func describe(primary: String, secondary: String = "") -> void:
		caption = primary
		note = secondary
		accessibility_name = caption + (". " + note if not note.is_empty() else "")
		queue_redraw()
	func _draw() -> void:
		var area: Rect2 = Rect2(Vector2.ZERO,size)
		var cut: float = minf(18*unit,size.y*0.24)
		var color: Color = Color("132749") if disabled else (fill.lightened(0.2) if button_pressed else fill)
		var fg: Color = Color("BAC9E3") if disabled else ink
		LessonsScreen.ribbon(self,area,cut,ICE if has_focus() and not disabled else color.lightened(0.23))
		LessonsScreen.ribbon(self,area.grow(-2),cut,color)
		var body: Rect2 = area.grow_individual(-cut-5,0,-cut-5,0)
		if not note.is_empty():
			body.position.y += area.size.y*0.05
			body.size.y *= 0.45
			LessonsScreen.line(self,note,Rect2(body.position+Vector2(0,body.size.y),body.size),maxi(min_text,roundi(25*unit)),fg,true)
		LessonsScreen.line(self,caption,body,maxi(min_text,roundi(pixels*unit)),fg,true)

class ModuleTab extends Action:
	var index: int
	var symbol: IntelPixelIcon
	var preview: Button
	var selected: bool
	var passed: bool
	var locked: bool
	func _draw() -> void:
		var cut: float = size.y*0.29
		var rect: Rect2 = Rect2(Vector2.ZERO,size)
		var color: Color = CREAM if selected else (Color("0C2045") if locked else Color("103691"))
		var fg: Color = NAVY if selected else (Color("AAC3EC") if locked else Color.WHITE)
		var accent: Color = Color("164FE3") if selected else (GREEN if passed else ICE)
		if selected:
			LessonsScreen.ribbon(self,Rect2(Vector2(8,6)*unit,size),cut,CYAN)
		LessonsScreen.ribbon(self,rect,cut,CREAM if selected else Color("235397"))
		LessonsScreen.ribbon(self,rect.grow(-2),cut,color)
		LessonsScreen.ribbon(self,Rect2(0,0,cut+9*unit,size.y),cut,accent if not locked or selected else Color("315A93"))
		var start: float = cut+13*unit
		var number_width: float = size.x*0.145
		LessonsScreen.line(self,"%02d" % (index+1),Rect2(start,0,number_width,size.y),roundi(57*unit),accent if not locked or selected else fg)
		var left: float = start+number_width+15*unit
		draw_line(Vector2(left-8*unit,size.y*0.72),Vector2(left+5*unit,size.y*0.28),accent,2*unit,true)
		var right: float = size.x-cut-59*unit
		LessonsScreen.line(self,caption,Rect2(left+14*unit,0,right-left-18*unit,size.y),roundi(39*unit),fg)
		if passed:
			draw_polyline(PackedVector2Array([Vector2(right+6*unit,size.y*0.5),Vector2(right+17*unit,size.y*0.62),Vector2(right+40*unit,size.y*0.36)]),accent,5*unit,true)
		if selected:
			var mid: Vector2 = Vector2(size.x-cut*0.5,size.y*0.5)
			draw_colored_polygon(PackedVector2Array([mid+Vector2(-6,-17)*unit,mid+Vector2(20,0)*unit,mid+Vector2(-6,17)*unit]),CREAM)

class Feature extends Control:
	var subject: String
	var student: String
	var summary: String
	var progress: Array[bool] = []
	var unit: float = 1.0
	var requirement: String
	var min_text: int
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var edge: float = 32*unit
		var pad: float = 18*unit
		var badge: float = 34*unit
		var start: float = badge*0.85
		var base: float = h-48*unit
		draw_colored_polygon(PackedVector2Array([Vector2(edge,start),Vector2(w+160,start-22*unit),Vector2(w+160,h+130*unit),Vector2(-edge,h+130*unit)]),Color(NAVY,0.96))
		LessonsScreen.ribbon(self,Rect2(edge,0,200*unit,badge),12*unit,CYAN)
		LessonsScreen.line(self,student,Rect2(edge,0,200*unit,badge),maxi(min_text,roundi(28*unit)),NAVY,true)
		var title_box: Rect2 = Rect2(edge,badge-1,w-edge-pad,base-badge-35*unit)
		LessonsScreen.line(self,subject,title_box,roundi(78*unit),CREAM)
		LessonsScreen.line(self,summary,Rect2(edge,base-37*unit,w-edge-pad,34*unit),maxi(min_text,roundi(30*unit)),Color("BDD6FF"))
		if not requirement.is_empty():
			LessonsScreen.line(self,requirement,Rect2(edge,base,w-edge-pad,44*unit),maxi(min_text,roundi(28*unit)),ICE)
			return
		var width: float = (w-edge-pad)*0.51/6.0
		for i: int in progress.size():
			LessonsScreen.ribbon(self,Rect2(edge+i*width,base+17*unit,width-5*unit,13*unit),5*unit,GREEN if progress[i] else Color("294979"))
		LessonsScreen.line(self,"%d / 6 LESSONS" % progress.count(true),Rect2(edge+width*6+14*unit,base,w-edge-width*6-pad-14*unit,44*unit),maxi(min_text,roundi(28*unit)),ICE)

func _ready() -> void:
	if account == null: account = PlayerManager

	_journey_backdrop = JourneyBackdrop.new()
	_journey_backdrop.name = "JourneyBackdrop"
	add_child(_journey_backdrop)
	_journey_backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var safe: SafeAreaContainer = SafeAreaContainer.new()
	safe.extra_margin = 18
	add_child(safe)
	safe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_stage = Control.new()
	safe.add_child(_stage)
	_poster = Control.new()
	_poster.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.add_child(_poster)
	_shadow = _art(true)
	_portrait = _art(false)
	_offline_icon = IntelPixelIcon.new()
	_offline_icon.ink_override = NAVY
	_poster.add_child(_offline_icon)
	_feature = Feature.new()
	_feature.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.add_child(_feature)
	_back = _action("Back","< BACK",func() -> void: Router.request_back())
	_heading = UI.label("LEARNING JOURNEY",36,CREAM)
	_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stage.add_child(_heading)
	_school = _action("SchoolContent","SCHOOL CONTENT",_open_school_content)
	_practice = _action("RecommendedPractice","PRACTICE",func() -> void: Router.push(&"lesson_player",{"practice":true}))
	_practice.fill = Color("102C70")
	_practice.ink = ICE
	_modules = LessonCatalog.modules()
	for i: int in _modules.size():
		var tab: ModuleTab = ModuleTab.new()
		tab.name = "Module%d" % (i+1)
		tab.index = i
		tab.caption = str(_modules[i].title).to_upper()
		tab.pressed.connect(_select.bind(i))
		_stage.add_child(tab)
		tab.symbol = IntelPixelIcon.new()
		tab.symbol.name = "ModuleStatusIcon"
		tab.add_child(tab.symbol)
		# Keep locked modules disabled. Their separate preview can only update this screen.
		tab.preview = Button.new()
		tab.preview.name = "Preview"
		tab.preview.flat = true
		tab.preview.accessibility_name = "Preview locked module " + tab.caption
		for state: String in ["normal","hover","pressed","focus"]:
			tab.preview.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		tab.preview.pressed.connect(_select.bind(i))
		tab.add_child(tab.preview)
		tab.preview.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_cards.append(tab)
	_tile = _action("OpenModule","START",_on_open_pressed)
	_tile.fill = CYAN
	_tile.ink = NAVY
	_tile.pixels = 32
	_checkpoint = _action("Checkpoint","CHECKPOINT",func() -> void: _open_checkpoint(_selected_index))
	_checkpoint.fill = Color("1443BA")
	_details = _action("Details","DETAILS",_toggle_detail)
	_detail = Control.new()
	_detail.name = "ModuleDetail"
	_detail.draw.connect(_draw_detail)
	_stage.add_child(_detail)
	_detail.hide()
	_stage.resized.connect(_stage_resized)
	# A physical resize at the same aspect can leave the logical stage unchanged.
	get_viewport().size_changed.connect(_stage_resized,CONNECT_DEFERRED)
	AssetManager.sync_finished.connect(_sync_portrait)
	_refresh_list_ui()

func _art(shadow: bool) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var shader: Shader = Shader.new()
	shader.code = """shader_type canvas_item;
		uniform bool shadow_layer;
		uniform float reveal : hint_range(0.0,1.0) = 0.0;
		uniform vec2 frame_size = vec2(1.0);
		varying vec2 frame_uv;
		void vertex() {
			// Use the drawn frame, since the sheet UVs also include the other poses.
			frame_uv = VERTEX / max(frame_size, vec2(1.0));
		}
		void fragment() {
			if (shadow_layer) {
				COLOR.rgb = vec3(0.015,0.10,0.5);
			} else if (reveal < 1.0) {
				vec3 ink = mix(vec3(0.018,0.04,0.11),vec3(0.04,0.16,0.45),frame_uv.y);
				vec2 dot_uv = fract(FRAGCOORD.xy / 6.0) - 0.5;
				ink.b += 0.17 * (1.0 - smoothstep(0.12,0.32,length(dot_uv)));
				float edge = mix(-0.08,1.08,reveal) - dot(frame_uv,vec2(0.27,0.73));
				vec3 paint = mix(ink,COLOR.rgb,smoothstep(-0.01,0.01,edge));
				COLOR.rgb = mix(paint,vec3(0.56,1.0,0.94),1.0-smoothstep(0.005,0.04,abs(edge)));
			}
		}"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("shadow_layer",shadow)
	rect.material = mat
	_poster.add_child(rect)
	return rect

func _action(id: String, title: String, handler: Callable) -> Action:
	var button: Action = Action.new()
	button.name = id
	button.describe(title)
	button.pressed.connect(handler)
	_stage.add_child(button)
	return button

func _stage_resized() -> void:
	# Container sizes become available after the router's on_enter call.
	# Never let a tween write a destination from before a safe-area resize.
	_stop_transition()
	_layout()
	if _entry_pending and _stage.size.y>0:
		_entry_pending = false
		if not SettingsService.reduced_motion: _sweep(true)

func _layout() -> void:
	if not is_node_ready() or _stage.size.y<=0: return
	var w: float = _stage.size.x
	var h: float = _stage.size.y
	var u: float = minf(h/684.0,w/1244.0)
	_unit = u
	var touch: float = ceilf(48.0/maxf(0.35,get_viewport().get_final_transform().get_scale().y))
	var top: float = maxf(touch,66*u)
	var start: float = top+24*u
	var gap: float = 12*u
	var tab_height: float = (h-start-4*gap)/5.0
	var right: float = w*0.445
	var width: float = w-right
	var bottom: float = maxf(78*u,touch)
	var poster_height: float = (h-start)*1.09
	var center: float = w*0.787
	_journey_backdrop.unit = u
	_journey_backdrop.focus = _stage.position+Vector2(center,h*0.426)
	_journey_backdrop.queue_redraw()
	_place(_back,0,0,160*u,top)
	var action_w: float = w*0.19
	_place(_school,w-2*action_w-gap,0,action_w,top)
	_place(_practice,w-action_w,0,action_w,top)
	_heading.position = Vector2(181*u,0)
	_heading.size = Vector2(w-action_w*2-210*u,top)
	_heading.add_theme_font_size_override("font_size",roundi(46*u))
	for i: int in _cards.size():
		var tab: ModuleTab = _cards[i] as ModuleTab
		var x: float = (4-i)*13*u
		_place(tab,x,start+i*(tab_height+gap),right-75*u+(26*u if tab.selected else 0.0),tab_height)
		tab.symbol.size = Vector2.ONE*48*u
		tab.symbol.position = Vector2(tab.size.x-tab_height*0.29-56*u,(tab_height-tab.symbol.size.y)*0.5)
	_poster.size = Vector2.ONE*poster_height*1.2
	_poster.pivot_offset = Vector2(_poster.size.x*0.72,0)
	_poster.position = Vector2(center-_poster.size.x*0.5,top+4*u)
	for rect: TextureRect in [_shadow,_portrait]:
		if rect.texture == null: continue
		var ratio: float = float(rect.texture.get_width())/rect.texture.get_height()
		rect.size = Vector2(poster_height*ratio,poster_height)
		rect.position = Vector2((_poster.size.x-rect.size.x)*0.5,0)
	(_portrait.material as ShaderMaterial).set_shader_parameter("frame_size",_portrait.size)
	_shadow.position = _portrait.position+Vector2(14,6)*u
	_offline_icon.size = Vector2.ONE*235*u
	_offline_icon.position = Vector2(_poster.size.x*0.5-_offline_icon.size.x*0.5,65*u)
	_feature.unit = u
	_feature.min_text = ceili(touch/3)
	_feature.size = Vector2(width,211*u)
	_feature.position = Vector2(right,h-bottom-_feature.size.y-gap)
	_feature.queue_redraw()
	_detail.position = Vector2(right,start)
	_detail.size = Vector2(width,h-bottom-gap-start)
	_detail.queue_redraw()
	_place(_tile,right,h-bottom,width*0.413,bottom)
	_place(_checkpoint,right+width*0.413+gap,h-bottom,width*0.355,bottom)
	_place(_details,right+width*0.768+gap*2,h-bottom,width*0.232-gap*2,bottom)

func _place(button: Action,x: float,y: float,w: float,h: float) -> void:
	button.unit = _unit
	button.min_text = ceili(15.0/maxf(0.35,get_viewport().get_final_transform().get_scale().y))
	button.position = Vector2(x,y).round()
	button.size = Vector2(w,h).round()
	button.queue_redraw()

func _open_school_content() -> void:
	Router.push(&"school_content")

func on_enter(_args: Dictionary) -> void:
	_journey_backdrop.set_process(true)
	_refresh_list_ui()
	if not SettingsService.reduced_motion:
		_entry_pending = _stage.size.y<=0
		if not _entry_pending: _sweep(true)

func on_resume() -> void:
	_journey_backdrop.set_process(true)
	# Pretest results explicitly route to the player. Returning here only refreshes access.
	_refresh_list_ui(true)

func settle_entry() -> void:
	_entry_pending = false
	_stop_transition()
	_layout()

func _refresh_list_ui(show_unlock: bool = false) -> void:
	var unlocked_index: int = -1
	var recommendation: Dictionary = LessonCatalog.practice_recommendation(account)
	_practice.visible = not Router.is_tutorial
	_practice.disabled = recommendation.is_empty()
	_practice.describe("PRACTICE","Pretest required" if recommendation.is_empty() else str(recommendation.title))
	for i: int in _cards.size():
		var tab: ModuleTab = _cards[i] as ModuleTab
		var accessible: bool = _is_unlocked(i)
		if show_unlock and tab.locked and accessible and unlocked_index == -1:
			unlocked_index = i
		tab.locked = not accessible
		tab.disabled = tab.locked
		tab.preview.visible = tab.locked
		tab.passed = account.has_lesson_post_quiz(_module_id(i))
		tab.symbol.kind = IntelPixelIcon.Kind.LOCK if tab.locked else SYMBOLS[i]
		tab.symbol.visible = not tab.passed
		tab.accessibility_name = "%d. %s. %s" % [i+1,tab.caption,"Locked. Preview" if tab.locked else ("Checkpoint passed" if tab.passed else "Available")]
	_select(unlocked_index if unlocked_index >= 0 else _selected_index,false)
	if unlocked_index >= 0 and not SettingsService.reduced_motion:
		_sweep(false,true)

func _sync_portrait(_ok: bool = true) -> void:
	var pose: int = POSES[_selected_index]
	var picture: Texture2D
	if _selected_index == 3:
		picture = AssetManager.get_rham_portrait(pose)
	else:
		var sheet: Texture2D = AssetManager.get_texture(SHEETS[_selected_index])
		if sheet != null:
			var cell: Vector2 = sheet.get_size()/Vector2(3,2)
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(Vector2(pose%3,int(pose/3))*cell,cell)
			atlas.filter_clip = true
			picture = atlas
	_portrait.texture = picture
	_shadow.texture = picture
	_offline_icon.visible = picture == null
	_offline_icon.kind = SYMBOLS[_selected_index]
	_layout()

func _select(index: int, animate: bool = true) -> void:
	if index<0 or index>=_modules.size(): return
	var changed: bool = _selected_index != index
	_stop_transition()
	_selected_index = index
	if _detail.visible: _toggle_detail()
	var id: String = _module_id(index)
	var locked: bool = not _is_unlocked(index)
	var passed: bool = account.has_lesson_post_quiz(id)
	var route: Dictionary = account.diagnostic_route(id)
	var cleared: bool = route.route=="cleared"
	for i: int in _cards.size():
		var tab: ModuleTab = _cards[i] as ModuleTab
		tab.selected = index==i
		tab.symbol.ink_override = NAVY if tab.selected else (UI.MUTED if tab.locked else ICE)
		tab.queue_redraw()
	var done: int = account.get_lesson_progress(id)
	_journey_backdrop.number = "%02d" % (index+1)
	_feature.student = CAST[index].to_upper()
	_feature.subject = str(_modules[index].domain).to_upper()
	_feature.summary = str(_modules[index].desc)+"."
	_feature.requirement = ""
	_feature.progress.clear()
	for i: int in 6: _feature.progress.append(account.lesson_completed(id,i))
	var entry: String = "CONTINUE" if done>0 else "START LESSONS"
	if locked:
		entry = "LOCKED"
		_feature.requirement = "Clear %s to unlock." % str(_modules[index-1].title)
	elif _needs_pretest(index): entry = "START PRETEST"
	elif _is_complete(index) or passed or cleared: entry = "REVIEW"
	_tile.disabled = locked
	_tile.describe(entry)
	_checkpoint.disabled = locked or not account.can_take_checkpoint(id)
	var status: String = "Locked" if _checkpoint.disabled else ("Passed" if passed else ("Optional" if cleared else "Ready"))
	_checkpoint.describe("CHECKPOINT",status)
	_checkpoint.fill = Color("153B37") if passed else Color("1443BA")
	_describe_detail(id,route,locked,passed)
	_set_reveal(0.0 if locked else 1.0)
	_sync_portrait()
	if changed and animate and not SettingsService.reduced_motion: _sweep(false)

func _set_reveal(amount: float) -> void:
	(_portrait.material as ShaderMaterial).set_shader_parameter("reveal",amount)

func _sweep(entering: bool, newly_unlocked: bool = false) -> void:
	_transition = create_tween().set_parallel()
	if not _tile.disabled:
		_set_reveal(0.0)
		var duration: float = 0.86 if newly_unlocked else 0.54
		_transition.tween_method(_set_reveal,0.0,1.0,duration).set_delay(0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(_journey_backdrop,"shift",0.0,0.28).from(-100.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var start: Vector2 = _poster.position
	_transition.tween_property(_poster,"position",start,0.32).from(start+Vector2(210,-28)*_unit).set_delay(0.12 if entering else 0.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_transition.tween_property(_poster,"modulate:a",1.0,0.14).from(0.0)
	_transition.tween_property(_feature,"position:x",_feature.position.x,0.26).from(_feature.position.x+124*_unit).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if entering:
		for i: int in _cards.size():
			var tab: Button = _cards[i]
			var target_x: float = tab.position.x
			tab.position.x = -tab.size.x-100
			_transition.tween_property(tab,"position:x",target_x,0.25).set_delay(0.04*i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _stop_transition() -> void:
	if _transition != null:
		_transition.kill()
		_transition = null
		_set_reveal(0.0 if _tile.disabled else 1.0)
	_poster.modulate.a = 1.0
	_journey_backdrop.shift = 0.0

func _describe_detail(id: String, route: Dictionary, locked: bool, passed: bool) -> void:
	var demo: bool = AuthService.has_demo_access()
	_required = [] if locked else (range(_feature.progress.size()) if demo else route.required_lessons)
	_checkpoint_goal = "Best  %d / 25" % account.lesson_post_quiz_scores[id] if passed else "20 / 25 TO PASS"
	_pretest_result = "Optional" if demo else "Not taken"
	if int(route.get("total",0)) > 0 and route.has("correct"):
		_pretest_result = "%d / %d   (%d%%)" % [route.correct,route.total,roundi(100.0*route.correct/route.total)]
	elif AuthService.has_module_pretest(id): _pretest_result = "Done • No score"
	_detail_hint = "Finish each quiz and simulation."
	if locked: _detail_hint = _feature.requirement
	elif demo: _detail_hint = "Demo opens all lessons. Progress is earned."
	elif passed: _detail_hint = "Checkpoint passed! Replay any lesson."
	elif route.route == "cleared": _detail_hint = "Pretest cleared! All lessons are optional."
	elif not _checkpoint.disabled: _detail_hint = "Ready for the checkpoint? Test your skills."
	elif _needs_pretest(_selected_index): _detail_hint = "Take the pretest to find your starting point."
	elif route.route == "targeted":
		var remaining: PackedStringArray = []
		for i: int in _required:
			if not _feature.progress[i]: remaining.append("%02d" % (i+1))
		_detail_hint = "Still needed  /  " + " + ".join(remaining)
	_detail.accessibility_name = "%s. %s. %d of 6 lessons complete. %s. Pretest %s. Checkpoint %s. %s" % [
		_feature.subject, _feature.summary, _feature.progress.count(true), _detail_hint, _pretest_result, _checkpoint.note, _checkpoint_goal]

func _draw_detail() -> void:
	var w: float = _detail.size.x
	var h: float = _detail.size.y
	var title: String = str(_modules[_selected_index].title).to_upper()
	var small: int = maxi(_feature.min_text,roundi(29*_unit))
	# Leave a diagonal window onto the active portrait or locked silhouette.
	_detail.draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(w*0.67,0),Vector2(w*0.57,h*0.34),Vector2(0,h*0.34)]),NAVY)
	ribbon(_detail,Rect2(0,0,w*0.50,h*0.095),14*_unit,CYAN)
	line(_detail,"MODULE %02d  /  %s" % [_selected_index+1,_feature.student],Rect2(w*0.035,0,w*0.43,h*0.095),small,NAVY,true)
	line(_detail,title,Rect2(w*0.035,h*0.10,w*0.55,h*0.14),roundi(52*_unit),CREAM)
	line(_detail,_feature.subject,Rect2(w*0.035,h*0.23,w*0.50,h*0.09),small,ICE)
	_detail.draw_rect(Rect2(0,h*0.34,w,h*0.66),NAVY)
	ribbon(_detail,Rect2(0,h*0.34,w,h*0.11),14*_unit,BLUE)
	line(_detail,QUESTIONS[_selected_index],Rect2(w*0.035,h*0.34,w*0.93,h*0.11),roundi(34*_unit),Color.WHITE,true)

	var count: int = _feature.progress.count(true)
	line(_detail,"%d / 6 DONE" % count,Rect2(w*0.03,h*0.46,w*0.27,h*0.16),small,CREAM)
	for i: int in _feature.progress.size():
		var cell: Rect2 = Rect2(w*(0.32+i*0.11),h*0.485,w*0.105,h*0.11)
		var done: bool = _feature.progress[i]
		var active: bool = i in _required
		var fill: Color = GREEN if done else (CYAN if active else Color("173058"))
		ribbon(_detail,cell,11*_unit,fill)
		if done:
			_detail.draw_polyline(PackedVector2Array([cell.position+cell.size*Vector2(0.28,0.49),cell.position+cell.size*Vector2(0.44,0.69),cell.position+cell.size*Vector2(0.74,0.29)]),NAVY,6*_unit,true)
		else:
			line(_detail,"%02d" % (i+1),cell,roundi(32*_unit),NAVY if active else ICE,true)
	line(_detail,_detail_hint,Rect2(w*0.03,h*0.62,w*0.94,h*0.095),small,ICE,true)
	for i: int in 2:
		var x: float = w*(0.01+i*0.49)
		ribbon(_detail,Rect2(x,h*0.75,w*0.48,h*0.24),18*_unit,Color("102040") if i==0 else Color("153B37"))
		var label: String = "PRETEST" if i==0 else "CHECKPOINT / "+_checkpoint.note.to_upper()
		line(_detail,label,Rect2(x+w*0.04,h*0.765,w*0.40,h*0.09),small,ICE,true)
		line(_detail,_pretest_result if i==0 else _checkpoint_goal,Rect2(x+w*0.04,h*0.85,w*0.40,h*0.12),roundi(34*_unit),CREAM,true)

func _toggle_detail() -> void:
	_detail.visible = not _detail.visible
	_details.describe("CLOSE" if _detail.visible else "DETAILS")
	_poster.scale = Vector2.ONE * (0.60 if _detail.visible else 1.0)
	_detail.queue_redraw()
	_feature.visible = not _detail.visible

func can_go_back() -> bool:
	if _detail.visible:
		_toggle_detail()
		return false
	return true

func on_exit() -> void:
	_entry_pending = false
	_journey_backdrop.set_process(false)
	_stop_transition()

func _module_id(index: int) -> String:
	return str(_modules[index].id) if index >= 0 and index < _modules.size() else ""

func _is_complete(index: int) -> bool:
	return account.get_lesson_progress(_module_id(index)) >= LessonCatalog.lesson_count(_module_id(index))

func _is_unlocked(index: int) -> bool:
	return index >= 0 and index < _modules.size() and account.can_access_lesson_module(_module_id(index))

func _needs_pretest(index: int) -> bool:
	return _is_unlocked(index) and not _is_complete(index) and not AuthService.has_module_pretest(_module_id(index)) and not AuthService.has_demo_access()

func _open_checkpoint(index: int) -> void:
	if _is_unlocked(index) and account.can_take_checkpoint(_module_id(index)):
		Router.push(&"lesson_player", {"module_id": _module_id(index), "review": true, "post_quiz": true})

func module_entry(module_id: String) -> StringName:
	var index: int = LessonCatalog.module_ids().find(module_id)
	return &"pretest" if index >= 0 and _needs_pretest(index) else &"lesson_player"

func _on_open_pressed() -> void:
	if _tile.disabled or not _is_unlocked(_selected_index):
		return
	var id: String = _module_id(_selected_index)
	var symbol: IntelPixelIcon = (_cards[_selected_index] as ModuleTab).symbol
	var args: Dictionary = {"module_id": id, "review": _is_complete(_selected_index), "module_opening": true}
	Router.push_lesson_page(module_entry(id), args, symbol)
