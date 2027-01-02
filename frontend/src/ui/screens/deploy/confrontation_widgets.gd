class_name ConfrontationWidgets
extends RefCounted
## Presentation-only controls. The screen owns progress, rewards and timing.
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const Case: GDScript = preload("res://src/gameplay/decision/confrontation_chapter.gd")
const BG: Color = Color("050b18")
const PANEL: Color = Color("0a1730")
const CARD: Color = Color("102040")
const BORDER: Color = Color("173058")
const CYAN: Color = Color("4fe0d4")
const CREAM: Color = Color("f3ecd6")
const INK: Color = Color("101623")
const GREEN: Color = Color("33d17a")
const ORANGE: Color = Color("ffb648")

## Draw-only motif. Its time comes from the hearing owner, never a second clock.
static func draw_voice_signal(canvas: Control, area: Rect2, time: float, gentle: bool, tint: Color, strength: float = 1.0) -> void:
	var clock: float = 0.0 if gentle else time
	var step: float = area.size.x / 48.0
	var trace: PackedVector2Array = []
	for index: int in 48:
		var fraction: float = float(index) / 47.0
		var envelope: float = sin(fraction * PI)
		var wave: float = sin(index * .72 - clock * 3.0) * sin(index * .19 + clock)
		var amplitude: float = area.size.y * .42 * envelope * wave * strength
		var point: Vector2 = area.position + Vector2(index * step, area.size.y * .5)
		var height: float = maxf(2.0, absf(amplitude) * 2.0)
		canvas.draw_rect(Rect2(point - Vector2(0,height * .5),Vector2(maxf(1.0,step * .55),height)),Color(tint,tint.a * .4))
		trace.append(point + Vector2(0,amplitude))
		trace.append(point + Vector2(step,amplitude))
	canvas.draw_polyline(trace,tint,maxf(1.0,area.size.y / 50.0),false)

## Source layers align inside the existing animation state and owner clock.
static func draw_document_layers(canvas: Control, area: Rect2, time: float, gentle: bool, tint: Color, separate: bool = false) -> void:
	var progress: float = 1.0 if gentle else smoothstep(0,.55,time)
	var offset: float = (.08 + progress * .16) if separate else (.24 - progress * .16)
	var page_size: Vector2 = area.size * Vector2(.56,.68)
	var thickness: float = maxf(1.0,area.size.y / 90.0)
	for index: int in 3:
		var shift: Vector2 = Vector2(index - 1,(index - 1) * .16) * area.size * offset
		var bounds: Rect2 = Rect2(area.get_center() - page_size * .5 + shift,page_size)
		canvas.draw_rect(bounds,Color(PANEL,.92))
		canvas.draw_rect(bounds,Color(tint,.35 + index * .25),false,thickness)
		for row: int in 3:
			var start: Vector2 = bounds.position + page_size * Vector2(.12,.27 + row * .19)
			canvas.draw_line(start,start + Vector2(page_size.x * (.6 if row == 1 else .76),0),Color(CREAM,.3),thickness)
		var corner: float = minf(page_size.x,page_size.y) * .16
		canvas.draw_line(bounds.position,bounds.position + Vector2(corner,0),tint,thickness * 2)
		canvas.draw_line(bounds.end,bounds.end - Vector2(0,corner),tint,thickness * 2)

## The advertised cover peels away from the requested action. Same owner clock;
## reduced motion keeps both labelled layers stationary and readable.
static func draw_paper_reveal(canvas: Control, area: Rect2, time: float, gentle: bool, labels: bool = true) -> void:
	var progress: float = 1.0 if gentle else smoothstep(0,.55,time)
	var u: float = unit(canvas)
	var page: Vector2 = area.size * Vector2(.58,.72)
	var under: Rect2 = Rect2(area.position + area.size * Vector2(.35,.22),page)
	var cover: Rect2 = Rect2(area.position + area.size * Vector2(lerpf(.31,.03,progress),.04),page)
	canvas.draw_style_box(UI.box(PANEL,CYAN,0),under)
	canvas.draw_style_box(UI.box(CREAM,CYAN,0),cover)
	var fold: float = minf(page.x,page.y)*.23
	canvas.draw_colored_polygon(PackedVector2Array([cover.end-Vector2(fold,0),cover.end-Vector2(0,fold),cover.end]),Color("8ff0e6"))
	for row: int in 3:
		var y: float = page.y * (.50 + row*.12)
		canvas.draw_line(cover.position+Vector2(page.x*.10,y),cover.position+Vector2(page.x*.75,y),Color(INK,.3),2*u)
		canvas.draw_line(under.position+Vector2(page.x*.62,y),under.position+Vector2(page.x*.88,y),Color(CYAN,.5),2*u)
	if labels:
		var pixels: int = maxi(12,mini(ceili(18*u),int(page.x/9)))
		canvas.draw_string(UI.FONT,cover.position+Vector2(page.x*.10,page.y*.29),"PREVIEW",HORIZONTAL_ALIGNMENT_LEFT,page.x*.8,pixels,INK)
		canvas.draw_string(UI.FONT,Vector2(under.position.x,under.end.y-8*u),"ACTION / INSTALL",HORIZONTAL_ALIGNMENT_CENTER,page.x,pixels,CYAN)

static func unit(control: Control) -> float:
	return 1.0 / maxf(0.25,control.get_viewport().get_final_transform().get_scale().y)

static func copy(text: String, u: float, color: Color = CREAM, pixels: int = 18) -> Label:
	return UI.label(text,ceili(pixels*u),color)

static func button(text: String, action: Callable, u: float, primary: bool = false) -> Button:
	var result: Button = UI.button(text,action,primary)
	result.custom_minimum_size = Vector2(64,48)*u
	result.add_theme_font_size_override("font_size",ceili(17*u))
	for state: String in ["normal","hover","pressed","focus"]:
		result.add_theme_stylebox_override(state,UI.box(Color("2e6bff") if primary else CARD,CYAN if state != "normal" else BORDER,ceili(8*u)))
	result.add_theme_color_override("font_color",CREAM)
	result.add_theme_color_override("font_hover_color",CREAM)
	result.add_theme_color_override("font_pressed_color",CREAM)
	return result

static func art(id: String, height: float) -> TextureRect:
	var image: TextureRect = TextureRect.new()
	image.texture = AssetManager.get_texture(id)
	image.custom_minimum_size.y = height
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.clip_contents = true
	return image

## Presentation only: one native touch target; the hearing owner supplies callbacks.
static func dossier_action(title: String, detail: String, status: String, kind: IntelPixelIcon.Kind, action: Callable, u: float, featured: bool = false, complete: bool = false) -> Button:
	var result: Button = button("", action, u)
	result.accessibility_name = "%s. %s. %s" % [title, status, detail]
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.custom_minimum_size.y = (94 if featured else 76) * u
	var accent: Color = GREEN if complete else (CYAN if featured else Color("8FAAC4"))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style: StyleBoxFlat = UI.journal_box(Color("0E2A28") if featured else CARD, accent if state != "normal" or featured else BORDER, 0)
		style.set_corner_radius_all(ceili(12 * u))
		style.corner_detail = 1
		style.shadow_size = ceili(3 * u)
		style.border_width_left = ceili(4 * u)
		if state == "pressed": style.bg_color = Color("153B37")
		if state == "focus": style.bg_color = Color.TRANSPARENT
		result.add_theme_stylebox_override(state, style)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, ceili(8 * u))
	var column: VBoxContainer = UI.column(margin, ceili(5 * u))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", ceili(10 * u))
	column.add_child(top)
	var icon: IntelPixelIcon = IntelPixelIcon.new()
	icon.kind = kind
	icon.ink_override = accent
	icon.custom_minimum_size = Vector2(20, 20) * u
	top.add_child(icon)
	var state_label: Label = copy(status if featured else title, u, accent if featured else CREAM, 14 if featured else 20)
	state_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(state_label)
	if featured: column.add_child(copy(title, u, CREAM, 24))
	column.add_child(copy(detail, u, Color("B6C9D6"), 16))
	return result

static func grayscale(image: TextureRect) -> void:
	var shader: Shader = Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){ vec4 c=texture(TEXTURE,UV); float g=dot(c.rgb,vec3(.299,.587,.114)); COLOR=vec4(vec3(g)*.78,c.a); }"
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	image.material = material

class JoiningImpact extends Control:
	var invitation: String = ""
	var effect_style: String = ""
	var protagonist: String = "John"
	var participants: PackedStringArray = ["John","Sir Rham","Eric","Dan","Mika","Jobert"]
	var backdrop: String = "hearing_debate_v1"
	# Presentation only: the screen advances this clock and owns all audio cues.
	const REVEAL_AT: float = 5.8
	const FINISH_AT: float = 9.8
	var elapsed: float = 0.0
	var connecting: bool = false
	var gentle: bool = false
	var reveal: TitleImpact
	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		clip_contents = true
		reveal = TitleImpact.new()
		reveal.effect_style = effect_style
		reveal.mouse_filter = MOUSE_FILTER_IGNORE
		reveal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(reveal)
		advance(elapsed,connecting,gentle)
	func advance(time: float, started: bool, reduced: bool) -> void:
		elapsed = time
		connecting = started
		gentle = reduced
		if is_instance_valid(reveal):
			reveal.visible = connecting and elapsed >= REVEAL_AT
			reveal.elapsed = maxf(0,elapsed-REVEAL_AT)
			reveal.gentle = gentle
			reveal.queue_redraw()
		queue_redraw()
	func line(text: String, y: float, pixels: int, color: Color) -> void:
		var u: float = ConfrontationWidgets.unit(self)
		draw_string(UI.FONT,Vector2(16*u,y),text,HORIZONTAL_ALIGNMENT_CENTER,size.x-32*u,ceili(pixels*u),color)
	func _draw() -> void:
		var u: float = ConfrontationWidgets.unit(self)
		draw_rect(Rect2(Vector2.ZERO,size),BG)
		if connecting and elapsed >= 5.2: return
		var background: Texture2D = AssetManager.get_texture(backdrop)
		if background != null: draw_texture_rect(background,Rect2(Vector2.ZERO,size),false,Color(1,1,1,.24))
		for index: int in 12:
			var x: float = size.x*index/11.0
			draw_line(Vector2(x,0),Vector2(x-size.x*.18,size.y),Color(BORDER,.55),u)
		if not connecting:
			var card: Rect2 = Rect2(size*Vector2(.13,.08),size*Vector2(.74,.84))
			draw_style_box(UI.box(PANEL,CYAN,ceili(10*u)),card)
			line(invitation if not invitation.is_empty() else ("YOUR CLUB HEARING IS READY" if protagonist == "Sir Rham" else "SIR RHAM INVITED YOU"),size.y*.23,18,CYAN)
			line("THE CLUB HEARING",size.y*.43,30,CREAM)
			line("Zoom meeting / "+protagonist,size.y*.62,19,CREAM)
			line("Your evidence is ready. So are they.",size.y*.79,17,CYAN)
			return
		if elapsed < 1.8:
			var center: Vector2 = size*Vector2(.5,.42)
			if effect_style == "voice_signal":
				ConfrontationWidgets.draw_voice_signal(self,Rect2(size * Vector2(.18,.22),size * Vector2(.64,.4)),elapsed,gentle,CYAN)
			elif effect_style == "document_verify":
				ConfrontationWidgets.draw_document_layers(self,Rect2(size * Vector2(.18,.12),size * Vector2(.64,.53)),elapsed,gentle,CYAN)
			elif effect_style == "paper_reveal":
				ConfrontationWidgets.draw_paper_reveal(self,Rect2(size * Vector2(.18,.10),size * Vector2(.64,.58)),elapsed,gentle)
			for ring: int in (0 if effect_style in ["voice_signal","document_verify","paper_reveal"] else 3):
				var radius: float = (25+ring*18)*u
				var angle: float = 0 if gentle else elapsed*(1.6+ring*.4)
				draw_arc(center,radius,angle,angle+TAU*(.65+ring*.08),64,Color(CYAN,1-ring*.25),2*u,true)
			line("JOINING THE HEARING",size.y*.77,24,CREAM)
			line("Connecting audio and video...",size.y*.91,16,CYAN)
			return
		line("CONNECTED / CLUB HEARING",size.y*.1,19,CYAN)
		var names: PackedStringArray = participants
		var gap: float = 10*u
		var area: Rect2 = Rect2(size.x*.12,size.y*.17,size.x*.76,size.y*.66)
		var columns: int = 2 if names.size() <= 4 else 3
		var cell: Vector2 = (area.size-Vector2((columns-1)*gap,gap))/Vector2(columns,2)
		for index: int in names.size():
			var arrival: float = 1.8+index*.45
			var live: bool = elapsed >= arrival
			var tile: Rect2 = Rect2(area.position+Vector2(index%columns,index/columns)*(cell+Vector2.ONE*gap),cell)
			if live and not gentle: tile.position.y += (1-smoothstep(arrival,arrival+.3,elapsed))*12*u
			draw_style_box(UI.box(CARD,CYAN if live else BORDER,ceili(6*u)),tile)
			if live:
				ConfrontationWidgets.draw_person(self,names[index],Rect2(tile.position+Vector2(4,2)*u,tile.size-Vector2(8,23)*u),0,Color.WHITE,true)
				draw_circle(tile.position+Vector2(10,10)*u,3*u,GREEN)
			draw_rect(Rect2(tile.position+Vector2(0,tile.size.y-23*u),Vector2(tile.size.x,23*u)),PANEL)
			draw_string(UI.FONT,tile.position+Vector2(8*u,tile.size.y-6*u),names[index] if live else "Connecting...",HORIZONTAL_ALIGNMENT_LEFT,tile.size.x-16*u,ceili(16*u),CREAM if live else CYAN)
		line("Everyone is here. " if elapsed >= 4.5 else "Participants are joining...",size.y*.95,18,CREAM)

class TitleImpact extends Control:
	var effect_style: String = ""
	var elapsed: float = 0.0
	var gentle: bool = false
	func _draw() -> void:
		if effect_style == "final_connection":
			_draw_final_connection()
			return
		if effect_style == "paper_reveal":
			_draw_paper_title()
			return
		if effect_style == "document_verify":
			_draw_document_title()
			return
		if effect_style == "voice_signal":
			_draw_voice_title()
			return
		draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
		var progress: float = clampf(elapsed/0.8,0,1)
		var gain: float = 1.0 if gentle else (1.4-0.4*ease(progress,0.3))
		var font_size: int = maxi(24,int(size.x/12.0))
		for index: int in 32:
			var p: Vector2 = Vector2(fmod(index*173.7,1000)/1000.0,fmod(index*97.1,600)/600.0)*size
			var radius: float = (3+index%8)*size.x/1000.0
			draw_circle(p,radius,Color("ff5c5c")*Color(0.5,0.15,0.15,0.7))
		draw_set_transform(size*Vector2(0.5,0.49),-0.08 if gentle else -0.13,Vector2.ONE*gain)
		var title: String = "CONFRONTATION"
		var width: float = UI.FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		draw_string(UI.FONT,Vector2(-width/2,0),title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("ff5c5c"))
		var rise: String = "ALL RISE!"
		var rise_size: int = int(font_size*1.12)
		width = UI.FONT.get_string_size(rise,HORIZONTAL_ALIGNMENT_LEFT,-1,rise_size).x
		draw_string(UI.FONT,Vector2(-width/2,font_size*0.7),rise,HORIZONTAL_ALIGNMENT_LEFT,-1,rise_size,CREAM)
		draw_set_transform(Vector2.ZERO)
		draw_string(UI.FONT,Vector2(size.x*.06,size.y*.88),"CHAPTER 05  /  THE HEARING",HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(18,int(size.y*.045)),CYAN)
		if not gentle and elapsed < .55:
			for index: int in 8:
				var y: float = size.y*(index/8.0)
				draw_line(Vector2(0,y),Vector2(size.x, y-size.y*.2),Color(CYAN,(.55-elapsed)*.3),2)

	func _draw_final_connection() -> void:
		var u: float = ConfrontationWidgets.unit(self)
		draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
		var backdrop: Texture2D = AssetManager.get_texture("hearing_debate_v1")
		if backdrop != null and elapsed < .45:
			draw_texture_rect(backdrop,Rect2(Vector2.ZERO,size),false,Color(1,1,1,1.0-smoothstep(0.0,.45,elapsed)))
		var caption: String = "FOUR CLAIMS CHALLENGED"
		var start: float = .35
		var end: float = 1.35
		if elapsed >= 1.35:
			caption = "ONE DETAIL REMAINS"
			start = 1.35
			end = 2.55
		if elapsed >= 2.55:
			caption = "FINAL CONNECTION"
			start = 2.55
			end = 4.2
		var alpha: float = smoothstep(start,start+.22,elapsed)*(1.0-smoothstep(end-.20,end,elapsed))
		var pixels: int = ceili(clampf(size.x/22.0,22*u,42*u))
		draw_string(UI.FONT,Vector2(16*u,size.y*.51),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x-32*u,pixels,Color(CREAM if elapsed < 2.55 else CYAN,alpha))
		if elapsed >= 1.9:
			var convergence: float = 1.0 if gentle else smoothstep(1.9,2.65,elapsed)
			var glow: float = smoothstep(1.9,2.65,elapsed)
			for side: float in [-1.0,1.0]:
				for index: int in 3:
					var origin: Vector2 = size*Vector2(.5+side*.43,.28+index*.21)
					var destination: Vector2 = size*Vector2(.5+side*.25,.67)
					draw_line(origin,origin.lerp(destination,convergence),Color(CYAN,.28*glow),u,true)
			var span: float = size.x*.25*convergence
			draw_line(size*Vector2(.5,.67)-Vector2(span,0),size*Vector2(.5,.67)+Vector2(span,0),Color(CYAN,.65*glow),2*u,true)
		if elapsed >= 2.55:
			draw_string(UI.FONT,Vector2(16*u,size.y*.80),"FOLLOW THE EVIDENCE",HORIZONTAL_ALIGNMENT_CENTER,size.x-32*u,ceili(16*u),Color(CREAM,alpha*.7))

	func _draw_paper_title() -> void:
		var u: float = ConfrontationWidgets.unit(self)
		draw_rect(Rect2(Vector2.ZERO,size),BG)
		ConfrontationWidgets.draw_paper_reveal(self,Rect2(size*Vector2(.03,.03),size*Vector2(.94,.88)),elapsed,gentle,false)
		var pixels: int = maxi(22,mini(ceili(42*u),int(size.x/17.0)))
		draw_style_box(UI.box(PANEL,CYAN,0),Rect2(size.x*.04,size.y*.29,size.x*.92,size.y*.37))
		draw_string(UI.FONT,Vector2(0,size.y*.44),"CLOSE THE CONNECTION",HORIZONTAL_ALIGNMENT_CENTER,size.x,pixels,CREAM)
		draw_string(UI.FONT,Vector2(0,size.y*.59),"LOOK BEHIND THE GIFT",HORIZONTAL_ALIGNMENT_CENTER,size.x,ceili(22*u),CYAN)
		draw_string(UI.FONT,Vector2(16*u,size.y*.94),"FINAL HEARING / MAKE YOUR ARGUMENT",HORIZONTAL_ALIGNMENT_CENTER,size.x-32*u,ceili(17*u),CYAN)

	func _draw_voice_title() -> void:
		var u: float = ConfrontationWidgets.unit(self)
		draw_rect(Rect2(Vector2.ZERO,size),BG)
		var settle: float = 1.0 if gentle else smoothstep(0,.8,elapsed)
		ConfrontationWidgets.draw_voice_signal(self,Rect2(size * Vector2(.04,.08),size * Vector2(.92,.22)),elapsed,gentle,Color(CYAN,.65),1.0 - settle * .55)
		ConfrontationWidgets.draw_voice_signal(self,Rect2(size * Vector2(.04,.64),size * Vector2(.92,.2)),elapsed,gentle,Color(CYAN,.35))
		var pixels: int = maxi(24,mini(ceili(44*u),int(size.x / 16.0)))
		var shift: float = 0 if gentle else (1.0-settle)*size.x*.08
		draw_style_box(UI.box(PANEL,CYAN,0),Rect2(size.x*.05,size.y*.30,size.x*.9,size.y*.34))
		draw_string(UI.FONT,Vector2(shift,size.y*.43),"THE VOICE",HORIZONTAL_ALIGNMENT_CENTER,size.x,pixels,CYAN)
		draw_string(UI.FONT,Vector2(-shift,size.y*.59),"LOSES CONTROL",HORIZONTAL_ALIGNMENT_CENTER,size.x,pixels,CREAM)
		draw_string(UI.FONT,Vector2(16*u,size.y*.93),"CHAPTER 05 / MAKE YOUR ARGUMENT",HORIZONTAL_ALIGNMENT_CENTER,size.x-32*u,ceili(17*u),CYAN)

	func _draw_document_title() -> void:
		var u: float = ConfrontationWidgets.unit(self)
		draw_rect(Rect2(Vector2.ZERO,size),BG)
		ConfrontationWidgets.draw_document_layers(self,Rect2(size * Vector2(.07,.02),size * Vector2(.86,.87)),elapsed,gentle,Color(CYAN,.65),true)
		var settle: float = 1.0 if gentle else smoothstep(0,.8,elapsed)
		var shift: float = (1.0-settle)*size.x*.08
		var pixels: int = maxi(24,mini(ceili(42*u),int(size.x / 17.0)))
		draw_style_box(UI.box(PANEL,CYAN,0),Rect2(size.x*.05,size.y*.30,size.x*.9,size.y*.34))
		draw_string(UI.FONT,Vector2(shift,size.y*.43),"THE MASK HOLDS",HORIZONTAL_ALIGNMENT_CENTER,size.x,pixels,CREAM)
		draw_string(UI.FONT,Vector2(-shift,size.y*.58),"VERIFY THE SOURCE",HORIZONTAL_ALIGNMENT_CENTER,size.x,ceili(22*u),CYAN)
		draw_string(UI.FONT,Vector2(16*u,size.y*.93),"CHAPTER 05 / MAKE YOUR ARGUMENT",HORIZONTAL_ALIGNMENT_CENTER,size.x-32*u,ceili(17*u),CYAN)

static func portrait_asset(person: String) -> String:
	if person == "Stephanie": return "story_liza_poses"
	if person == "Sir Rham": return "story_rham_poses"
	return "story_" + person.to_lower() + "_poses" if person in ["Amani","Stephanie","Mika","Dan"] else "chapter1_" + person.to_lower()

static func draw_person(canvas: Control, person: String, rect: Rect2, pose: int = 0, tint: Color = Color.WHITE, close_up: bool = false, grounded: bool = false) -> void:
	var sheet: Texture2D = AssetManager.get_rham_portrait(pose) if person == "Sir Rham" else AssetManager.get_texture(portrait_asset(person))
	if sheet == null:
		# Camera-off participants remain part of the remote hearing.
		canvas.draw_circle(rect.position+rect.size*Vector2(.5,.28),rect.size.y*.14,Color("173058"))
		canvas.draw_colored_polygon(PackedVector2Array([rect.position+rect.size*Vector2(.3,.48),rect.position+rect.size*Vector2(.7,.48),rect.end,rect.position+Vector2(0,rect.size.y)]),Color("173058"))
		return
	var split: float = float({"John":512.0,"Eric":524.0,"Jobert":546.0}.get(person,512.0))
	var source: Rect2 = Rect2((pose%3)*512,0 if pose < 3 else split,512,split if pose < 3 else 1024-split)
	if person in ["Amani","Stephanie","Sir Rham","Mika","Dan"]:
		var cell: Vector2 = sheet.get_size()/Vector2(3,2)
		source = Rect2(Vector2(pose%3,int(pose/3))*cell,cell)
		source.position.x += cell.x*.14
		source.size.x *= .72
	else:
		source.position.x += 100 if close_up else 38
	if person not in ["Amani","Stephanie","Sir Rham","Mika","Dan"]: source.size.x -= 200 if close_up else 76
	source.size.y *= 1.0 if grounded else .51 if close_up else .7
	if person == "Sir Rham":
		# Individual transparent portraits are not six-cell sheets.
		source = Rect2(Vector2.ZERO, sheet.get_size())
		if close_up:
			source.position.x = sheet.get_width() * .22
			source.size.x = sheet.get_width() * .56
			source.size.y *= .51 if not grounded else 1.0
		elif not grounded:
			# Keep the torso extending below the dialogue, instead of a floating bust.
			source.position.x = sheet.get_width() * .14
			source.size.x = sheet.get_width() * .72
	var ratio: float = minf(rect.size.x/source.size.x,rect.size.y/source.size.y)
	var image_size: Vector2 = source.size*ratio
	canvas.draw_texture_rect_region(sheet,Rect2(rect.position+Vector2((rect.size.x-image_size.x)*.5,rect.size.y-image_size.y if grounded else 0.0),image_size),source,tint)

class CommandAnimation extends Control:
	var protagonist: String = "John"
	var effect_style: String = ""
	## Owner-driven clock: no independent process/tween survives a paused hearing.
	signal finished
	signal sound_requested(id: String)
	enum State { ANTICIPATION, ENTER, TYPE, CONFIRM, RETURN, READY, EXECUTE }
	var step: State = State.ANTICIPATION
	var age: float = 0.0
	var running: bool = true
	var firing: bool = false
	var missed: bool = false
	var record_id: String = ""
	var gentle: bool = false
	var durations: PackedFloat32Array = [.25,.40,.80,.45,.70]
	var curves: PackedFloat32Array = [.25,.22,1.0,.3,.25]
	var sounds: PackedStringArray = ["command_open","command_snap","command_type","command_ready","command_send"]
	var sound_offsets: PackedFloat32Array = [0,0,0,0,0]
	var fire_duration: float = .32
	var fire_curve: float = 2.0
	var fire_sound: String = "command_send"
	var evidence_title: String = ""
	var target_fraction: Vector2 = Vector2(.4,.6)
	var source_fraction: Vector2 = Vector2(.4,.9)
	var cue_fired: bool = false
	var veil: ColorRect
	var terminal: PanelContainer
	var prompt: Label
	var command: Label
	var status: Label
	var u: float = 1.0
	var command_bounds: Rect2

	func _ready() -> void:
		name = "EvidenceCommandAnimation"
		mouse_filter = MOUSE_FILTER_STOP
		clip_contents = true
		u = ConfrontationWidgets.unit(self)
		veil = ColorRect.new()
		veil.name = "Backdrop"
		veil.mouse_filter = MOUSE_FILTER_IGNORE
		veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(veil)
		terminal = PanelContainer.new()
		terminal.name = "Terminal"
		terminal.mouse_filter = MOUSE_FILTER_IGNORE
		terminal.add_theme_stylebox_override("panel",UI.box(PANEL,CYAN,ceili(16*u)))
		if firing:
			terminal.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		add_child(terminal)
		var lines: VBoxContainer = UI.column(terminal,ceili(10*u))
		lines.mouse_filter = MOUSE_FILTER_IGNORE
		prompt = ConfrontationWidgets.copy(protagonist.to_upper()+"@HEARING  >  "+("VERIFY SOURCE" if effect_style in ["voice_signal","document_verify"] else "LOAD EVIDENCE"),u,CYAN,16)
		prompt.mouse_filter = MOUSE_FILTER_IGNORE
		lines.add_child(prompt)
		command = ConfrontationWidgets.copy("",u,CREAM,24)
		command.mouse_filter = MOUSE_FILTER_IGNORE
		command.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if firing:
			command.add_theme_color_override("font_color",CYAN)
			command.add_theme_color_override("font_outline_color",BG)
			command.add_theme_constant_override("outline_size",ceili(6*u))
		if firing: add_child(command)
		else: lines.add_child(command)
		status = ConfrontationWidgets.copy("",u,CYAN,16)
		status.mouse_filter = MOUSE_FILTER_IGNORE
		lines.add_child(status)
		step = State.EXECUTE if firing else State.ANTICIPATION
		paint()

	func duration() -> float:
		if firing: return maxf(.05,fire_duration)
		return maxf(.05,durations[step])

	func _cue() -> void:
		if cue_fired or step == State.READY: return
		var offset: float = 0 if firing else clampf(sound_offsets[step],0,duration())
		if age < offset: return
		cue_fired = true
		var id: String = fire_sound if firing else sounds[step]
		if not id.is_empty(): sound_requested.emit(id)

	func advance(delta: float) -> void:
		if not running: return
		var remaining: float = maxf(0,delta)
		_cue()
		while running:
			var consumed: float = minf(remaining,maxf(0,duration()-age))
			age += consumed
			remaining -= consumed
			_cue()
			if age < duration(): break
			if firing or step == State.RETURN:
				step = State.READY
				running = false
				paint()
				finished.emit()
				return
			step = (int(step)+1) as State
			age = 0
			cue_fired = false
			_cue()
			if remaining <= 0: break
		paint()

	func paint() -> void:
		if not is_instance_valid(terminal): return
		u = ConfrontationWidgets.unit(self)
		var progress: float = 1 if step == State.READY else clampf(age/duration(),0,1)
		var curve: float = fire_curve if firing else curves[mini(int(step),4)]
		var eased: float = ease(progress,curve)
		command.text = "> refute \""+evidence_title+"\"" if firing else "> evidence.load \""+evidence_title+"\""
		if effect_style == "hearing":
			command.hide()
		if effect_style == "voice_signal" and not firing: command.text = "> voice.verify \""+evidence_title+"\""
		if effect_style == "document_verify" and not firing: command.text = "> source.compare \""+evidence_title+"\""
		if effect_style == "paper_reveal" and not firing: command.text = "> reveal.action \""+evidence_title+"\""
		var width: float = minf(size.x-32*u,640*u)
		if firing: width = minf(width,UI.FONT.get_string_size(command.text,HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(24*u)).x+16*u)
		command.visible_ratio = (eased if step == State.TYPE and not gentle else 1.0)
		if step in [State.ANTICIPATION,State.ENTER]: command.visible_ratio = 0
		prompt.visible = not firing
		status.visible = not firing
		status.text = ["OPENING SESSION_","TERMINAL CONNECTED_","LOADING RECORD_","COMMAND READY","READY / TAP THE CLAIM","COMMAND READY","EXECUTE_"][step]
		terminal.size.x = width
		var height: float = terminal.get_combined_minimum_size().y
		if firing: height = UI.FONT.get_multiline_string_size(command.text,HORIZONTAL_ALIGNMENT_LEFT,width,ceili(24*u)).y
		var point: Vector2 = (size-Vector2(width,height))*.5
		terminal.modulate = Color.WHITE
		terminal.visible = not firing and step != State.ANTICIPATION
		veil.color = Color(BG,.62 if not firing else .16)
		if step == State.ENTER and not gentle:
			var overshoot: float = eased+sin(eased*PI)*.08
			point.x += (1-overshoot)*size.x
		elif step == State.RETURN:
			if not gentle: point.y = lerpf(point.y,size.y-height-4*u,eased)
			terminal.modulate.a = 1-eased
			veil.color.a *= 1-eased
		elif step == State.EXECUTE:
			var origin: Vector2 = size*source_fraction
			var target: Vector2 = size*target_fraction
			point = (target if gentle else origin.lerp(target,eased))-Vector2(width,height)*.5
			veil.color.a = .12
		# Snap movement to physical pixels; keep the complete command within the safe area.
		point.x = clampf(point.x,8*u,maxf(8*u,size.x-width-8*u)) if step != State.ENTER or gentle else point.x
		point.y = clampf(point.y,8*u,maxf(8*u,size.y-height-8*u))
		terminal.position = (point/(2*u)).round()*(2*u)
		terminal.size = Vector2(width,height)
		if firing:
			command.position = terminal.position
			command.size = Vector2(width,height)
		command_bounds = Rect2(terminal.position,Vector2(width,height))
		queue_redraw()

	func _draw() -> void:
		if effect_style == "hearing" and step == State.EXECUTE:
			var t: float = age/duration()
			var hit: Vector2 = size*target_fraction
			var start: Vector2 = size*source_fraction
			var flight: float = 1.0 if gentle else ease(minf(t/.56 if missed else t,1.0),1.4)
			var bounce: float = smoothstep(.56,1.0,t) if missed and not gentle else 0.0
			var tip: Vector2 = start.lerp(hit,flight)
			if missed and (t >= .56 or gentle):
				var red: Color = Color("ff5c5c")
				draw_rect(Rect2(Vector2.ZERO,size),Color(red,.22))
				var jolt: float = 0 if gentle else sin((t-.56)*26)*8*u
				var cut: PackedVector2Array = [Vector2.ZERO,size*Vector2(.41,0),size*Vector2(.28,1),Vector2(0,size.y)]
				draw_colored_polygon(cut,Color("3d101e"))
				ConfrontationWidgets.draw_person(self,protagonist,Rect2(jolt,0,size.x*.33,size.y),3,Color("ffb7b7"),false,true)
				draw_line(cut[1],cut[2],red,5*u)
				for sign_y: float in [-1.0,1.0]:
					var v: Vector2 = Vector2(34,34*sign_y)*u
					draw_line(hit-v,hit+v,BG,15*u)
					draw_line(hit-v,hit+v,red,8*u)
				if gentle: return
				tip += Vector2(-size.x*.22*bounce,size.y*.29*bounce-sin(PI*bounce)*size.y*.15)
			elif not gentle:
				var normal: Vector2 = (hit-start).normalized().orthogonal()*u
				for side: int in [-1,1]:
					draw_line(start+normal*side*21,tip,Color(CYAN,.6),3*u)
				draw_line(start,tip,CYAN,7*u)
				draw_line(start,tip,CREAM,3*u)
			var edge: float = clampf(size.x*.09,54*u,108*u)
			var tilt: float = 0 if gentle else .3*sin(PI*flight)-1.45*bounce
			draw_set_transform(tip,tilt,Vector2.ONE*(1+.24*sin(PI*flight)))
			RecordCard.paint(self,Vector2(edge,edge*1.08),record_id,1.0-bounce)
			return
		if step == State.ANTICIPATION:
			var p: float = clampf(age/duration(),0,1)
			if effect_style == "voice_signal":
				ConfrontationWidgets.draw_voice_signal(self,Rect2(size * Vector2(.06,.26),size * Vector2(.88,.46)),age,gentle,CYAN)
				return
			if effect_style == "document_verify":
				ConfrontationWidgets.draw_document_layers(self,Rect2(size * Vector2(.08,.12),size * Vector2(.84,.76)),age,gentle,CYAN)
				return
			if effect_style == "paper_reveal":
				ConfrontationWidgets.draw_paper_reveal(self,Rect2(size * Vector2(.08,.12),size * Vector2(.84,.76)),age,gentle)
				return
			for index: int in 7:
				var y: float = size.y*index/7.0
				var width: float = size.x if gentle else size.x*ease(p,curves[0])
				draw_rect(Rect2(0,y,width,5*u),Color(CYAN,.7*(1-p)))
		elif step == State.EXECUTE and not gentle:
			var p: float = clampf(age/duration(),0,1)
			var origin: Vector2 = size*source_fraction
			var target: Vector2 = size*target_fraction
			for index: int in 16:
				var trail: float = maxf(0,ease(p,fire_curve)-index*.025)
				var point: Vector2 = origin.lerp(target,trail)+Vector2((index%3-1)*10*u,0)
				if effect_style == "voice_signal": point.x += sin(index*.8-p*6.0)*14*u
				if effect_style == "document_verify" and index % 4 == 0:
					draw_rect(Rect2(point-Vector2(5,7)*u,Vector2(10,14)*u),Color(CYAN,(1-index/16.0)*.7),false,u)
				if effect_style == "paper_reveal" and index % 3 == 0:
					draw_rect(Rect2(point-Vector2(4,3)*u,Vector2(8,6)*u),Color(CREAM,(1-index/16.0)*.6))
				draw_rect(Rect2((point/(3*u)).round()*(3*u),Vector2.ONE*(3+index%3)*u),Color(CYAN,(1-index/16.0)*.7))
		elif step == State.CONFIRM:
			var p: float = clampf(age/duration(),0,1)
			var x: float = command_bounds.position.x+command_bounds.size.x*ease(p,curves[3])
			draw_rect(Rect2(x,command_bounds.position.y-6*u,10*u,3*u),CYAN)

class RebuttalImpact extends Control:
	var hit_fraction: Vector2 = Vector2(.47,.48)
	var effect_style: String = ""
	var protagonist: String = "John"
	var counter_art_id: String = "john_counter_lettered_v1"
	var elapsed: float = 0.0
	var gentle: bool = false
	var phrase: String = ""
	var evidence: String = ""
	func _draw() -> void:
		var u: float = ConfrontationWidgets.unit(self)
		draw_rect(Rect2(Vector2.ZERO,size),BG)
		if elapsed < .55:
			var hit: Vector2 = size*hit_fraction
			if effect_style == "voice_signal":
				var strength: float = 1.0 if gentle else 1.0-smoothstep(.22,.55,elapsed)
				ConfrontationWidgets.draw_voice_signal(self,Rect2(size * Vector2(.08,.60),size * Vector2(.84,.25)),elapsed,gentle,Color(CYAN,.75),strength)
			elif effect_style == "document_verify":
				ConfrontationWidgets.draw_document_layers(self,Rect2(size * Vector2(.10,.15),size * Vector2(.80,.7)),elapsed,gentle,CYAN,true)
			elif effect_style == "paper_reveal":
				ConfrontationWidgets.draw_paper_reveal(self,Rect2(size * Vector2(.10,.08),size * Vector2(.80,.8)),elapsed,gentle)
			if elapsed < .22:
				var flight: float = 1 if gentle else smoothstep(0,.22,elapsed)
				var command_point: Vector2 = (size*Vector2(.06,.88)).lerp(hit,flight)
				draw_string(UI.FONT,Vector2(20*u,command_point.y-28*u),"> refute \""+evidence+"\"",HORIZONTAL_ALIGNMENT_CENTER,size.x-40*u,ceili(23*u),CYAN)
				return
			var spread: float = 0 if gentle else clampf((elapsed-.22)/.33,0,1)
			if effect_style == "hearing" and not gentle:
				for i: int in 26:
					var ray: Vector2 = Vector2.from_angle(i*2.4)
					var tip: Vector2 = hit+ray*size.y*(.1+spread*(.4+i%5*.19))
					var length: float = (1.0-spread)*(20+i%6*16)*u
					var shard: PackedVector2Array = [tip,tip-ray*length,tip+ray.orthogonal()*length*.13]
					if length > u: draw_colored_polygon(shard,Color(ORANGE if i%3 else CYAN,1.0-spread))
			for index: int in 18:
				var direction: Vector2 = Vector2((index%6-2.5)*.4,(-1 if index%2 else 1)*.6)
				var pixel: Vector2 = hit+direction*(20+spread*size.x*.5)
				draw_rect(Rect2((pixel/(4*u)).round()*(4*u),Vector2.ONE*(4+index%3)*u),Color(CYAN,.8-spread*.6))
			if gentle:
				draw_string(UI.FONT,Vector2(20*u,hit.y),phrase,HORIZONTAL_ALIGNMENT_CENTER,size.x-40*u,ceili(24*u),ORANGE)
				return
			var words: PackedStringArray = phrase.split(" ")
			var center_x: float = hit.x if effect_style == "hearing" else size.x*.5
			var word_x: float = center_x-UI.FONT.get_string_size(phrase,HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(24*u)).x*.5
			for index: int in words.size():
				var origin: Vector2 = Vector2(word_x,hit.y)
				word_x += UI.FONT.get_string_size(words[index]+" ",HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(24*u)).x
				origin += Vector2((index-words.size()*.5)*spread*40,(-1 if index%2 else 1)*spread*80)*u
				draw_string(UI.FONT,origin,words[index],HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(24*u),Color(ORANGE,1-spread))
			return
		var progress: float = clampf((elapsed-.55)/.25,0,1)
		var counter_art: Texture2D = AssetManager.get_texture(counter_art_id) if not counter_art_id.is_empty() else null
		if counter_art == null:
			var slide: float = 0 if gentle else (1-progress)*size.x*.15
			for index: int in 14:
				var y: float = size.y*index/13.0
				draw_line(Vector2(0,y),Vector2(size.x,y-size.y*.2),Color(CYAN,.25),3*u)
			draw_colored_polygon(PackedVector2Array([Vector2(size.x*.45,0),Vector2(size.x,0),size,Vector2(size.x*.3,size.y)]),CARD)
			ConfrontationWidgets.draw_person(self,protagonist,Rect2(size.x*.43+slide,0,size.x*.57,size.y),5,Color.WHITE,true)
			draw_string_outline(UI.FONT,Vector2(24*u,size.y*.5),"COUNTER!",HORIZONTAL_ALIGNMENT_LEFT,size.x*.65,ceili(44*u),4,INK)
			draw_string(UI.FONT,Vector2(24*u,size.y*.5),"COUNTER!",HORIZONTAL_ALIGNMENT_LEFT,size.x*.65,ceili(44*u),CYAN)
			draw_string(UI.FONT,Vector2(24*u,size.y*.85),protagonist.to_upper()+" / CLAIM REFUTED +15",HORIZONTAL_ALIGNMENT_LEFT,size.x-48*u,ceili(18*u),CREAM)
			return
		var texture_size: Vector2 = counter_art.get_size()
		# Fit the complete lettered illustration so mobile ratios never crop COUNTER.
		var zoom: float = 1.0 if gentle else .96+progress*.04
		var scale_factor: float = minf(size.x/texture_size.x,size.y/texture_size.y)*zoom
		var image_size: Vector2 = texture_size*scale_factor
		draw_texture_rect(counter_art,Rect2((size-image_size)*.5,image_size),false)
		var footer_y: float = size.y * (.95 if effect_style in ["voice_signal","document_verify","paper_reveal"] else .87)
		draw_string_outline(UI.FONT,Vector2(size.x*.04,footer_y),"CLAIM REFUTED   /   +15",HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(20*u),ceili(3*u),INK)
		draw_string(UI.FONT,Vector2(size.x*.04,footer_y),"CLAIM REFUTED   /   +15",HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(20*u),CYAN)

class CastPanel extends Control:
	const OPENING_SECONDS: float = 2.4
	var backdrop: String = "hearing_debate_v1"
	var participants: PackedStringArray = ["John","Eric","Jobert"]
	var protagonist: String = "John"
	var speaker: String = "Jobert"
	var round_index: int = 0
	var u: float = 1.0
	var transition: float = 1.0
	var gentle: bool = false
	var reflecting: bool = false
	var pose_override: int = -1
	var arena: bool = false
	var entrance: float = 0.0
	var previous_angle: float = 0.0
	var speaker_angle: float = 0.0

	func focus_on(person: String, first: bool) -> void:
		var angle: float = TAU * participants.find(person) / participants.size()
		previous_angle = angle if first else _camera_angle()
		speaker_angle = previous_angle + wrapf(angle-previous_angle,-PI,PI)

	func _camera_angle() -> float:
		return speaker_angle if gentle else lerpf(previous_angle,speaker_angle,smoothstep(0,.48,transition))

	func _arena() -> void:
		# Project the seats and the desk from the same orbit, then push in on the floor speaker.
		var age: float = OPENING_SECONDS if gentle else OPENING_SECONDS-entrance
		var zoom: float = (1.0 if entrance <= 0 else 0.0) if gentle else 1.0-smoothstep(0,.68,entrance)
		var angle: float = _camera_angle() - (PI/6 if gentle else .45+.16*entrance/OPENING_SECONDS)*(1-zoom)
		var origin: Vector2 = size*Vector2(lerpf(.5,.245,zoom),lerpf(.63,1.23,zoom))
		var radii: Vector2 = size*Vector2(lerpf(.385,.235,zoom),lerpf(.205,.29,zoom))
		draw_rect(Rect2(Vector2.ZERO,size),Color(BG,lerpf(.96,.35,smoothstep(0,1.3,age))))
		var light: Vector2 = Vector2(origin.x,0)
		for side: int in [-1,1]:
			var ray: PackedVector2Array = [light,light+Vector2(side*size.x*.08,0),origin+Vector2(side*size.x*.33,0),origin]
			draw_colored_polygon(ray,Color(CYAN,.09*smoothstep(.38,1.0,age)))
		var seats: Array[Vector3] = []
		for index: int in participants.size():
			var a: float = TAU*index/participants.size()-angle
			seats.append(Vector3(sin(a),cos(a),index))
		seats.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.y < b.y)
		var trace: float = smoothstep(0,.91,age)
		for ring: int in 5:
			var rim: PackedVector2Array = []
			var radius: float = [1.0,.98,.81,.39,.33][ring]
			for mark: int in 80:
				rim.append(origin+Vector2.from_angle(mark*TAU/80.0-PI*.5)*radii*radius)
			if ring == 0:
				var apron: PackedVector2Array = rim.duplicate()
				for point: int in apron.size(): apron[point].y += size.y*.049
				draw_colored_polygon(apron,BG)
				draw_polyline(apron,Color(CYAN,.42*trace),2*u,true)
				draw_colored_polygon(rim,Color(PANEL,.97))
			rim.append(rim[0])
			var lit: PackedVector2Array = rim.slice(0,2+floori(trace*79))
			if ring == 1:
				draw_polyline(lit,Color(CYAN,.13),12*u,true)
				if trace < 1: draw_circle(lit[-1],5*u,CREAM)
			draw_polyline(lit,Color(CYAN,.9 if ring in [1,3] else .36),u*(3 if ring == 1 else 1),true)
		for mark: int in 48:
			var ray: Vector2 = Vector2.from_angle(mark*TAU/48.0)*radii
			draw_line(origin+ray*.83,origin+ray*(.96 if mark%4==0 else .88),Color(CYAN,.42*trace),2*u)
		if zoom < .6: _project_round(origin,radii,age,zoom)
		# Below the rail on entry, then behind the speaker in the close-up.
		if zoom < .75: seats.reverse()
		for seat: Vector3 in seats:
			var delay: float = .10+posmod(int(seat.z)-2,participants.size())*.125
			_seat(seat,origin,radii,zoom,smoothstep(delay,delay+.26,age))
		if zoom > 0:
			var shade: PackedVector2Array = [size*Vector2(.58,0),Vector2(size.x,0),size,size*Vector2(.38,1)]
			draw_colored_polygon(shade,Color(BG,.56*zoom))
			draw_line(shade[0],shade[3],Color(CYAN,.34*zoom),2*u)

	func _project_round(origin: Vector2, radii: Vector2, age: float, zoom: float) -> void:
		var lift: float = smoothstep(.57,1.06,age)
		var strength: float = lift*(1.0-smoothstep(.0,.6,zoom))
		if strength <= 0: return
		var focus: Vector2 = origin-Vector2(0,size.y*.052*lift)
		var base: Vector2 = radii*Vector2(.265,.27)
		var foot: Vector2 = origin+Vector2(0,base.y*.55)
		_beam(foot,base.x,1.45,size.y*.44,.27*strength)
		_beam(foot,base.x*.7,1.2,size.y*.30,.18*strength)
		for i: int in 26:
			var p: float = fposmod(i*.37+age*.55,1.0)
			var point: Vector2 = origin+Vector2(sin(i*7.3)*base.x*1.15,-p*size.y*.32)
			draw_line(point,point-Vector2(0,(3+i%6)*u),Color(CYAN,.72*strength*(1-p)),2*u)
		var pixels: int = ceili(minf(size.y*.143,size.x*.084))
		var text_at: Vector2 = focus+Vector2(-base.x,pixels*.45)
		draw_string_outline(UI.TITLE,text_at,"01",HORIZONTAL_ALIGNMENT_CENTER,base.x*2,pixels,ceili(8*u),Color(BG,strength))
		draw_string(UI.TITLE,text_at+Vector2(0,4*u),"01",HORIZONTAL_ALIGNMENT_CENTER,base.x*2,pixels,Color(CYAN,strength))
		draw_string(UI.TITLE,text_at,"01",HORIZONTAL_ALIGNMENT_CENTER,base.x*2,pixels,Color(CREAM,strength))
		for side: int in [-1,1]:
			for i: int in 3:
				var tip: Vector2 = focus+Vector2(side*(pixels*1.21+i*10*u),0)
				draw_polyline(PackedVector2Array([tip+Vector2(side*6,-9)*u,tip,tip+Vector2(side*6,9)*u]),Color(CYAN,strength*(1-i*.25)),3*u,true)

	func _beam(base: Vector2, half: float, taper: float, height: float, strength: float) -> void:
		var beam: PackedVector2Array = [base-Vector2(half,0),base+Vector2(half,0),base+Vector2(half*taper,-height),base-Vector2(half*taper,height)]
		var color: Color = Color(CYAN,strength)
		draw_polygon(beam,PackedColorArray([color,color,Color(CYAN,0),Color(CYAN,0)]))

	func _seat(seat: Vector3, origin: Vector2, radii: Vector2, zoom: float, lit: float) -> void:
		var person: String = participants[int(seat.z)]
		var depth: float = (1.0-seat.y)*.5
		var focus: float = smoothstep(.48,1,seat.y)*zoom
		var base: Vector2 = origin+Vector2(seat.x,-seat.y)*radii
		base.y += (1.0-zoom)*size.y*.095*maxf(-seat.y,0)
		base.y += zoom*size.y*(maxf(-seat.y,0)*.6+.12*focus-.39*smoothstep(.0,.42,seat.y)*(1-focus))
		var h: float = size.y*lerpf(.28+.08*depth+.11*zoom,1.04,focus)
		if base.y-h > size.y or base.x+h < 0 or base.x-h > size.x: return
		var w: float = minf(size.x*lerpf(.186,.49,focus),h*1.18)
		var tint: Color = Color(.67,.79,.91).lerp(Color(.25,.36,.53),zoom).lerp(Color.WHITE,focus)
		# Keep the right-hand testimony clear as the next witness leaves the shot.
		var opacity: float = 1.0-smoothstep(.37,.445,base.x/size.x)*zoom
		if opacity <= 0: return
		tint = Color("09162d").lerp(tint,lit)
		tint.a = opacity
		if zoom < .7:
			_beam(base,w*.48,.57,h*1.57,opacity*lit*(.18+.65*(1-lit)))
		var pose: int = 0
		if person == speaker:
			pose = pose_override if pose_override >= 0 else (1 if speaker == "Jobert" else 0)
		elif person == "Mika": pose = 2
		elif person == "John": pose = 4
		ConfrontationWidgets.draw_person(self,person,Rect2(base-Vector2(w*.5,h),Vector2(w,h)),pose,tint,false,true)
		var lip: Vector2 = base-Vector2(0,h*.09)
		var half: float = minf(size.x*.105,maxf(39*u,h*.45))
		var post: Vector2 = Vector2(half*.78,size.y*.095)
		var desk: PackedVector2Array = [lip-Vector2(half,0),lip+Vector2(half,0),lip+post,lip+Vector2(-post.x,post.y)]
		var edge: Color = Color(BORDER.lerp(CYAN,lit),opacity)
		draw_colored_polygon(desk,Color(PANEL.lerp(CARD,lit),opacity))
		draw_polyline(desk,edge,u)
		draw_line(desk[0],desk[1],Color(CYAN,.13*lit*opacity),9*u)
		draw_line(desk[0],desk[1],edge,3*u)
		draw_line(desk[3],desk[2],Color(BORDER,opacity),3*u)
		draw_line(lip+Vector2(-half*.26,post.y),lip+Vector2(half*.26,post.y),edge,3*u)
		if zoom < .2:
			draw_string(UI.FONT,lip+Vector2(-half,post.y*.66),person.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,half*2,ceili(clampf(size.y/u*.04,13,19)*u),Color(CREAM,lit))

	func _draw() -> void:
		var background: Texture2D = AssetManager.get_texture(backdrop)
		draw_rect(Rect2(Vector2.ZERO,size),BG)
		if background != null:
			var framing: Rect2 = Rect2(Vector2.ZERO,size)
			if arena and not reflecting and not gentle:
				framing = Rect2(-size*Vector2(.085+.08*sin(_camera_angle()),.035),size*Vector2(1.17,1.07))
			draw_texture_rect(background,framing,false)
		if arena and not reflecting:
			if size.x > 0 and size.y > 0: _arena()
			return
		for index: int in 12:
			var x: float = index*size.x/11
			draw_line(Vector2(x,0),Vector2(x-size.x*.22,size.y),Color(BORDER,.65),u)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x*.13,0),Vector2(size.x*.78,0),Vector2(size.x*.66,size.y),Vector2(size.x*.03,size.y)]),Color(.05,.16,.15,.28))
		var offset: float = 0 if gentle else (1-smoothstep(0,.4,transition))*40*u
		var pose: int = [1,5,2,3][round_index] if speaker == "Jobert" else 4 if speaker == protagonist else 0
		if pose_override >= 0: pose = clampi(pose_override,0,7 if speaker == "Sir Rham" else 5)
		if not reflecting: ConfrontationWidgets.draw_person(self,speaker,Rect2(size.x*.2+offset,-18*u,size.x*.49,size.y*1.15),pose)
		# A close-up sits in an angled broadcast frame, not a shared physical room.
		var inset: Rect2 = Rect2(size.x*.77,0,size.x*.23,size.y*.79)
		draw_rect(inset,Color(.06,.12,.25,.82))
		if not reflecting: ConfrontationWidgets.draw_person(self,speaker,inset,pose,Color.WHITE,true)
		draw_colored_polygon(PackedVector2Array([Vector2(inset.position.x,0),Vector2(inset.position.x+25*u,0),Vector2(inset.position.x,size.y*.79)]),PANEL)
		draw_line(Vector2(inset.position.x+25*u,0),Vector2(inset.position.x,size.y*.79),CREAM,3*u)
		draw_string(UI.FONT,Vector2(inset.position.x+12*u,size.y*.73),speaker.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(16*u),CREAM)
		var slot: int = 0
		for person: String in participants:
			if person == speaker: continue
			var tile: Rect2 = Rect2(8*u,34*u+slot*57*u,64*u,50*u)
			draw_rect(tile,BG)
			ConfrontationWidgets.draw_person(self,person,tile,0,Color(.4,.48,.56),true)
			draw_rect(tile,BORDER,false,u)
			slot += 1
		draw_string(UI.FONT,Vector2(12*u,22*u),"LIVE / CLUB HEARING",HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(14*u),CYAN)
		if AssetManager.get_texture(ConfrontationWidgets.portrait_asset(speaker)) == null:
			draw_string(UI.FONT,Vector2(size.x*.28,size.y*.43),"CAMERA OFF / "+speaker.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,ceili(20*u),CYAN)

## A card keeps its full rectangular touch area even when its illustration tilts.
class RecordCard extends Button:
	var record: String
	var lift: float = 0
	var lean: float = 0
	var start: Vector2 = Vector2.INF

	func _draw() -> void:
		var middle: Vector2 = size*.5
		middle.y -= size.y*.14*lift
		draw_set_transform(middle,lean*(1.0-lift),Vector2.ONE*(1.0+lift*.06))
		paint(self,size,record,lift)

	static func paint(canvas: Control, area: Vector2, id: String, active: float) -> void:
		var half: Vector2 = area*.5
		var s: float = minf(area.x,area.y)/80.0
		var cut: float = 10*s
		var face: PackedVector2Array = [Vector2(-half.x,-half.y+cut),-half+Vector2(cut,0),Vector2(half.x,-half.y),half-Vector2(0,cut),half-Vector2(cut,0),Vector2(-half.x,half.y),Vector2(-half.x,-half.y+cut)]
		var ink: Color = CREAM.lerp(INK,active)
		var accent: Color = CYAN.lerp(Color("0d6572"),active)
		var fill: Color = Color("132a4b").lerp(CREAM,active)
		var stroke: float = 3.5*s
		if active > 0:
			canvas.draw_polyline(face,Color(CYAN,active*.23),14*s,true)
			canvas.draw_polyline(face,Color(CYAN,active*.55),7*s,true)
		canvas.draw_colored_polygon(face.slice(0,6),fill)
		canvas.draw_polyline(face,Color("5081aa").lerp(CYAN,active),2.4*s,true)
		canvas.draw_line(Vector2(-half.x+cut,-half.y),Vector2(half.x*.55,-half.y),CYAN,4*s)
		var caption: String = ""
		var c: Vector2 = Vector2(0,-area.y*.11)
		match id:
			"domain":
				caption = "DOMAIN"
				canvas.draw_rect(Rect2(c-Vector2(21,14)*s,Vector2(42,28)*s),ink,false,stroke)
				canvas.draw_polyline(PackedVector2Array([c+Vector2(-20,-13)*s,c+Vector2(0,2)*s,c+Vector2(20,-13)*s]),ink,stroke,true)
				canvas.draw_circle(c+Vector2(18,11)*s,10*s,accent)
				canvas.draw_line(c+Vector2(18,5)*s,c+Vector2(18,12)*s,fill,stroke)
				canvas.draw_circle(c+Vector2(18,16)*s,1.8*s,fill)
			"coffee":
				caption = "CHAT"
				canvas.draw_rect(Rect2(c-Vector2(19,10)*s,Vector2(32,21)*s),ink,false,stroke)
				canvas.draw_arc(c+Vector2(14,0)*s,8*s,-PI*.5,PI*.5,14,ink,stroke,true)
				canvas.draw_line(c+Vector2(-23,17)*s,c+Vector2(18,17)*s,accent,stroke)
				for x: int in [-10,0,10]:
					canvas.draw_line(c+Vector2(x-4,-15)*s,c+Vector2(x-1,-22)*s,accent,stroke,true)
			"borrow":
				caption = "LOAN"
				canvas.draw_rect(Rect2(c-Vector2(22,12)*s,Vector2(44,24)*s),ink,false,stroke)
				canvas.draw_arc(c,7*s,0,TAU,24,accent,stroke,true)
				for x: int in [-15,15]: canvas.draw_circle(c+Vector2(x,0)*s,2.5*s,ink)
				canvas.draw_line(c+Vector2(-17,18)*s,c+Vector2(18,18)*s,accent,stroke)
			"short":
				caption = "LINK"
				for side: int in [-1,1]:
					canvas.draw_arc(c+Vector2(10,-8)*side*s,12*s,0,TAU,24,ink,stroke,true)
				canvas.draw_line(c+Vector2(-10,8)*s,c+Vector2(10,-8)*s,accent,stroke*1.3,true)
		canvas.draw_string(UI.FONT,Vector2(-half.x,half.y-8*s),caption,HORIZONTAL_ALIGNMENT_CENTER,area.x,ceili(15*s),ink)

class DebateStage extends Control:
	var case_data: GDScript = Case
	signal rebuttal_submitted(evidence: String, weak_point: String)
	signal evidence_requested
	signal evidence_picked(id: String)
	signal hold_requested
	signal reflection_finished
	var selected: String = ""
	var weak: String = ""
	var portraits: CastPanel
	var statement: Label
	var suffix: Label
	var name_strip: Label
	var target: Button
	var claim_text: RichTextLabel
	var load_button: Button
	var hold_button: Button
	var reflection_button: Button
	var thought_backdrop: ColorRect
	var thought_portrait: Control
	var claim_panel: PanelContainer
	var claim_stack: VBoxContainer
	var banner: Label
	var u: float = 1.0
	var round_index: int = 0
	var transition: float = 1.0
	var load_age: float = 1.0
	var reflecting: bool = false
	var entrance: float = 0.0
	var gentle: bool = false
	var _speaker: String = ""
	var arena: bool = false
	var alternate: Button
	var alternate_phrase: String = ""
	var alternate_text: RichTextLabel
	var selector: Control
	var cards: Array[RecordCard] = []
	var record_title: Label
	var instruction: Label
	var frozen: bool = false
	var line_age: float = 1
	var current_line: String = ""

	func build(scale_unit: float) -> void:
		u = scale_unit
		gentle = SettingsService.reduced_motion
		clip_contents = true
		portraits = CastPanel.new()
		portraits.u = u
		portraits.backdrop = str(case_data.PRESENTATION.get("backdrop","hearing_debate_v1"))
		portraits.participants = PackedStringArray(case_data.PRESENTATION.get("cast",["John","Eric","Jobert"]))
		portraits.arena = arena
		portraits.protagonist = str(case_data.PRESENTATION.get("protagonist","John"))
		portraits.round_index = round_index
		portraits.gentle = gentle
		portraits.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(portraits)
		# Reuse the story's focus treatment: only the already-drawn scene is softened.
		# The thinking portrait, dialogue and touch controls are drawn afterward.
		thought_backdrop = ColorRect.new()
		thought_backdrop.name = "ThoughtBackdrop"
		thought_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var thought_shader: Shader = Shader.new()
		thought_shader.code = """shader_type canvas_item;
			uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
			void fragment() {
				vec2 step_uv = SCREEN_PIXEL_SIZE * 3.0;
				vec3 soft = texture(scene, SCREEN_UV).rgb * 0.25;
				soft += texture(scene, SCREEN_UV + vec2(step_uv.x,0.0)).rgb * 0.125;
				soft += texture(scene, SCREEN_UV - vec2(step_uv.x,0.0)).rgb * 0.125;
				soft += texture(scene, SCREEN_UV + vec2(0.0,step_uv.y)).rgb * 0.125;
				soft += texture(scene, SCREEN_UV - vec2(0.0,step_uv.y)).rgb * 0.125;
				soft += texture(scene, SCREEN_UV + step_uv).rgb * 0.0625;
				soft += texture(scene, SCREEN_UV - step_uv).rgb * 0.0625;
				soft += texture(scene, SCREEN_UV + vec2(step_uv.x,-step_uv.y)).rgb * 0.0625;
				soft += texture(scene, SCREEN_UV + vec2(-step_uv.x,step_uv.y)).rgb * 0.0625;
				float grey = dot(soft,vec3(0.299,0.587,0.114));
				COLOR = vec4(vec3(grey * 0.70),1.0);
			}"""
		var thought_material: ShaderMaterial = ShaderMaterial.new()
		thought_material.shader = thought_shader
		thought_backdrop.material = thought_material
		thought_backdrop.hide()
		add_child(thought_backdrop)
		thought_portrait = Control.new()
		thought_portrait.name = "ThinkingSpeaker"
		thought_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thought_portrait.draw.connect(_draw_thinking_speaker)
		thought_portrait.hide()
		add_child(thought_portrait)
		claim_panel = PanelContainer.new()
		claim_panel.add_theme_stylebox_override("panel",UI.box(Color(.02,.04,.09,.82),Color(0,0,0,0),ceili(10*u)))
		add_child(claim_panel)
		claim_stack = UI.column(claim_panel,0)
		name_strip = ConfrontationWidgets.copy("",u,INK,17)
		name_strip.add_theme_stylebox_override("normal",UI.box(CREAM,CREAM,ceili(4*u)))
		claim_stack.add_child(name_strip)
		statement = ConfrontationWidgets.copy("",u,CREAM,21)
		claim_stack.add_child(statement)
		target = ConfrontationWidgets.button("",func() -> void: rebuttal_submitted.emit(selected,weak),u)
		target.name = "WeakPoint"
		target.alignment = HORIZONTAL_ALIGNMENT_LEFT
		target.custom_minimum_size.y = 48*u
		target.add_theme_font_size_override("font_size",ceili(23*u))
		for skin: String in ["normal","hover","pressed","focus","disabled"]:
			target.add_theme_stylebox_override(skin,UI.box(Color(0,0,0,0),Color(0,0,0,0),0))
		target.add_theme_color_override("font_color",ORANGE)
		target.add_theme_color_override("font_hover_color",CYAN)
		target.add_theme_color_override("font_pressed_color",CYAN)
		claim_stack.add_child(target)
		claim_text = RichTextLabel.new()
		claim_text.bbcode_enabled = true
		claim_text.fit_content = true
		claim_text.scroll_active = false
		claim_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		claim_text.add_theme_font_override("normal_font",UI.FONT)
		claim_text.add_theme_font_size_override("normal_font_size",ceili(22*u))
		claim_text.add_theme_color_override("default_color",CREAM)
		claim_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		claim_text.offset_top = 6*u
		claim_text.offset_bottom = -6*u
		target.add_child(claim_text)
		suffix = ConfrontationWidgets.copy("",u,CREAM,21)
		claim_stack.add_child(suffix)
		load_button = ConfrontationWidgets.button("",func() -> void: evidence_requested.emit(),u)
		load_button.name = "EvidenceCommand"
		load_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		load_button.add_theme_stylebox_override("normal",UI.box(Color("153b37"),CYAN,ceili(10*u)))
		var command_skin: StyleBoxFlat = UI.box(Color("153b37"),CYAN,ceili(12*u))
		load_button.add_theme_stylebox_override("normal",command_skin)
		load_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(load_button)
		hold_button = ConfrontationWidgets.button("HOLD",func() -> void: hold_requested.emit(),u)
		add_child(hold_button)
		reflection_button = ConfrontationWidgets.button("REPLAY DISCUSSION",func() -> void: reflection_finished.emit(),u,true)
		reflection_button.name = "ReplayDiscussion"
		reflection_button.hide()
		add_child(reflection_button)
		banner = ConfrontationWidgets.copy("",u,CREAM,30)
		banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		banner.add_theme_stylebox_override("normal",UI.box(Color("153b37"),CYAN,ceili(12*u)))
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(banner)
		if arena: _build_arena()
		resized.connect(_arrange)
		_arrange.call_deferred()

	func _build_arena() -> void:
		# Two independent, generous tap areas. Neither style gives away the contradiction.
		alternate = target.duplicate(0) as Button
		alternate.name = "OtherClaim"
		alternate_text = alternate.get_child(0) as RichTextLabel
		alternate.pressed.connect(func() -> void: rebuttal_submitted.emit(selected,alternate_phrase))
		claim_stack.add_child(alternate)
		claim_stack.move_child(alternate,target.get_index())
		claim_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		claim_stack.add_theme_constant_override("separation",ceili(6*u))
		var font_size: int = ceili(clampf(get_viewport_rect().size.x/u*.024,17,30)*u)
		for line: RichTextLabel in [claim_text,alternate_text]:
			line.add_theme_font_size_override("normal_font_size",font_size)
			line.fit_content = false
			line.offset_left = 18*u
			line.offset_right = -12*u
			line.offset_top = 9*u
			line.offset_bottom = -3*u
		for chip: Button in [alternate,target]:
			for skin: String in ["normal","hover","pressed","focus","disabled"]:
				var band: StyleBoxFlat = UI.box(Color("09172bf5") if skin != "pressed" else CARD,Color("80572d"),0)
				band.border_width_left = ceili(5*u)
				band.border_color = ORANGE if skin == "pressed" else Color("ba813c")
				band.skew = Vector2(.08,0)
				chip.add_theme_stylebox_override(skin,band)
		statement.add_theme_font_size_override("font_size",font_size)
		statement.add_theme_stylebox_override("normal",UI.box(Color("050b18db"),BORDER,ceili(12*u)))
		var plate: StyleBoxFlat = UI.box(CYAN,CYAN,ceili(6*u))
		plate.skew = Vector2(.18,0)
		name_strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		name_strip.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_strip.add_theme_stylebox_override("normal",plate)
		name_strip.add_theme_font_size_override("font_size",ceili(18*u))
		banner.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		banner.add_theme_constant_override("outline_size",ceili(7*u))
		banner.add_theme_color_override("font_outline_color",BG)
		banner.add_theme_color_override("font_color",CREAM)
		banner.add_theme_color_override("font_shadow_color",Color("177d8c"))
		banner.add_theme_constant_override("shadow_offset_y",ceili(4*u))
		banner.draw.connect(_title_wings)
		banner.add_theme_font_size_override("font_size",ceili(clampf(get_viewport_rect().size.x/u*.043,26,54)*u))
		selector = Control.new()
		selector.mouse_filter = Control.MOUSE_FILTER_IGNORE
		selector.draw.connect(_draw_selector)
		add_child(selector)
		move_child(selector,load_button.get_index())
		for id: String in case_data.ROUNDS[round_index].options:
			var card: RecordCard = RecordCard.new()
			card.record = id
			card.name = "Record_"+id
			card.accessibility_name = str(case_data.exhibit(id).title)
			for skin: String in ["normal","hover","pressed","focus","disabled"]:
				card.add_theme_stylebox_override(skin,StyleBoxEmpty.new())
			card.gui_input.connect(_card_input.bind(card))
			card.pressed.connect(evidence_picked.emit.bind(id))
			selector.add_child(card)
			cards.append(card)
		record_title = ConfrontationWidgets.copy("",u,CREAM,ceili(clampf(get_viewport_rect().size.x/u*.021,17,26)))
		record_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		selector.add_child(record_title)
		instruction = ConfrontationWidgets.copy("",u,CYAN,ceili(clampf(get_viewport_rect().size.x/u*.016,14,18)))
		instruction.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		selector.add_child(instruction)
		load_button.text = "INSPECT"
		load_button.accessibility_name = "Inspect evidence"
		load_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		for action: Button in [hold_button,load_button]:
			action.add_theme_font_size_override("font_size",ceili(17*u))
			for skin: String in ["normal","hover","pressed","focus","disabled"]:
				var shade: Color = Color("153b37") if action == load_button else CARD
				var panel: StyleBoxFlat = UI.box(shade.lightened(.18) if skin == "pressed" else shade,CYAN if action == load_button else Color("53739b"),ceili(4*u))
				panel.skew = Vector2(.1,0)
				action.add_theme_stylebox_override(skin,panel)

	func _title_wings() -> void:
		var span: float = UI.FONT.get_string_size(banner.text,HORIZONTAL_ALIGNMENT_LEFT,-1,banner.get_theme_font_size("font_size")).x*.5
		var gap: float = span+20*u
		for side: int in [-1,1]:
			var tip: Vector2 = banner.size*.5+Vector2(side*gap,0)
			var across: Vector2 = Vector2(side,0)
			var h: float = banner.size.y*.19
			for i: int in 3:
				var top: Vector2 = tip+across*i*h*.8
				banner.draw_line(top+Vector2(0,h),top+Vector2(side*h,-h),Color(CYAN,1.0-i*.25),h*.43,true)
			var end: Vector2 = tip+across*(banner.size.x*.46-gap)
			banner.draw_line(tip+across*h*3,end,CYAN,2*u)
			banner.draw_line(tip+across*h*3+Vector2(0,5*u),end+Vector2(0,5*u),Color(CYAN,.38),u)

	func _card_input(event: InputEvent, card: RecordCard) -> void:
		# Use the event coordinates from the phone's primary touch, including releases
		# over a neighboring card. Don't also fire the default button on release.
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return
		card.accept_event()
		if event.pressed:
			card.start = event.position
			return
		var drag: Vector2 = event.position-card.start
		card.start = Vector2.INF
		if event.canceled or absf(drag.y) > card.size.y or absf(drag.y) > maxf(20*u,absf(drag.x)): return
		var id: String = card.record
		if absf(drag.x) > 32*u:
			var options: Array = case_data.ROUNDS[round_index].options
			var from: int = options.find(selected if not selected.is_empty() else id)
			id = str(options[posmod(from+(-1 if drag.x > 0 else 1),options.size())])
		evidence_picked.emit(id)

	func _draw_selector() -> void:
		var width: float = selector.size.x
		selector.draw_rect(Rect2(Vector2.ZERO,selector.size),Color("050b18fa"))
		selector.draw_line(Vector2.ZERO,Vector2(width,0),Color(CYAN,.52),2*u)
		var x: float = record_title.position.x-12*u
		selector.draw_line(Vector2(x,selector.size.y*.18),Vector2(x,selector.size.y*.82),CYAN,3*u)

	func select_record(id: String) -> void:
		if selected != id:
			load_age = 0
			selected = id
		record_title.text = "Choose evidence" if id.is_empty() else str(case_data.exhibit(id).title)
		instruction.text = "Tap a card or swipe" if id.is_empty() else ("Listen for a contradiction" if weak.is_empty() else "Tap a claim to counter")
		if frozen: instruction.text = "Resume to counter"
		for card: RecordCard in cards:
			if card.record == id: selector.move_child(card,-1)
		_update_cards(0)

	func _update_cards(delta: float) -> void:
		for card: RecordCard in cards:
			var to: float = 1.0 if card.record == selected else 0.0
			if card.lift == to: continue
			card.lift = to if gentle or frozen else move_toward(card.lift,to,delta*6.5)
			card.queue_redraw()

	func launch_point(id: String) -> Vector2:
		for card: RecordCard in cards:
			if card.record == id:
				# The flying copy takes over until the screen rebuilds for the result.
				card.self_modulate.a = .16
				return card.get_global_rect().get_center()-Vector2(0,card.size.y*.14*card.lift)
		return load_button.get_global_rect().get_center()

	func _arrange_arena() -> void:
		var bar: float = clampf(size.y*.235,68*u,112*u)
		portraits.size = Vector2(size.x,size.y)
		var slide: float = 0 if gentle else 1-smoothstep(0,.32,line_age)
		var width: float = size.x*.56
		var available: float = size.y-bar
		claim_panel.size.x = width
		for chip: Button in [target,alternate]:
			if not chip.visible: continue
			var line: RichTextLabel = chip.get_child(0) as RichTextLabel
			var font_size: int = line.get_theme_font_size("normal_font_size")
			var rows: float = UI.FONT.get_multiline_string_size(line.get_parsed_text(),HORIZONTAL_ALIGNMENT_LEFT,maxf(1,width-31*u),font_size).y
			chip.custom_minimum_size.y = maxf(48*u,rows+23*u)
		claim_panel.size.y = claim_stack.get_combined_minimum_size().y
		claim_panel.position = Vector2(size.x-width-20*u+slide*size.x*.16,maxf(0,(available-claim_panel.size.y)*.53))
		claim_panel.modulate.a = 1-.9*slide
		selector.size = Vector2(size.x,bar)
		selector.position.y = available
		var button_size: Vector2 = Vector2(clampf(size.x*.122,81*u,144*u),maxf(50*u,bar*.58))
		hold_button.size = button_size
		hold_button.position = Vector2(size.x-10*u-button_size.x,available+(bar-button_size.y)*.5)
		load_button.size = button_size
		load_button.position = hold_button.position-Vector2(button_size.x+12*u,0)
		var step: float = clampf(size.x*.092,50*u,bar*.98)
		var card_size: Vector2 = Vector2(step-2*u,minf(step*1.15,bar*.96))
		for i: int in cards.size():
			var card: RecordCard = cards[i]
			var distance: float = i-(cards.size()-1)*.5
			card.lean = distance*.095
			card.position = Vector2(12*u+i*step,(bar-card_size.y)*.5+(absf(distance)-1.5)*bar*.075-4*u)
			card.size = card_size
		var text_x: float = step*cards.size()+40*u
		var field: float = maxf(1,load_button.position.x-text_x-12*u)
		record_title.position = Vector2(text_x,bar*.05)
		record_title.size = Vector2(field,bar*.56)
		instruction.position = Vector2(text_x,bar*.61)
		instruction.size = Vector2(field,bar*.32)
		var age: float = CastPanel.OPENING_SECONDS-entrance
		var sweep: float = 1 if gentle else smoothstep(.68,1.04,age)
		banner.position = Vector2((sweep-1)*size.x,0)
		banner.size = Vector2(size.x,size.y*.16)
		banner.modulate.a = 1 if gentle else sweep*smoothstep(.5,.8,entrance)

	func _arrange() -> void:
		if not is_instance_valid(portraits): return
		portraits.position = Vector2.ZERO
		if arena and not reflecting:
			_arrange_arena()
			return
		portraits.size = Vector2(size.x,maxf(0,size.y-58*u))
		thought_backdrop.size = portraits.size
		thought_portrait.size = portraits.size
		var width: float = size.x-16*u if arena and reflecting else size.x*.74
		claim_panel.position.x = 8*u
		claim_panel.size.x = width
		if target.visible:
			target.custom_minimum_size.y = maxf(64*u,claim_text.get_content_height()+12*u)
		var height: float = claim_stack.get_combined_minimum_size().y+20*u
		claim_panel.position.y = maxf(30*u,size.y-(8*u if reflecting else 66*u)-height)
		claim_panel.size = Vector2(width,height)
		if arena and reflecting: claim_panel.position.y = size.y-claim_panel.size.y-4*u
		load_button.position = Vector2(0,size.y-50*u)
		load_button.size = Vector2(size.x-92*u,50*u)
		hold_button.position = Vector2(size.x-84*u,size.y-50*u)
		hold_button.size = Vector2(84*u,50*u)
		reflection_button.size = Vector2(minf(270*u,size.x-32*u),52*u)
		reflection_button.position = (size-reflection_button.size)*.5
		var banner_x: float = 0 if gentle else maxf(0,(entrance-2.0)/.4)*size.x
		banner.position = Vector2(banner_x,portraits.size.y*.32)
		banner.size = Vector2(size.x,74*u)

	func _draw_thinking_speaker() -> void:
		var area: Vector2 = thought_portrait.size
		ConfrontationWidgets.draw_person(thought_portrait,portraits.protagonist,Rect2(area.x*.2,-18*u,area.x*.49,area.y*1.15),0)

	func show_statement(speaker: String, text: String, weak_point: String, armed: String, held: bool, face: int = -1, other: String = "", recall: bool = false) -> void:
		if _speaker != speaker:
			if arena: portraits.focus_on(speaker,_speaker.is_empty() or _speaker == "John")
			transition = 0
			_speaker = speaker
		weak = weak_point
		if arena:
			frozen = held
			if text != current_line:
				current_line = text
				line_age = 0
			if held: line_age = 1
			select_record(armed)
			alternate_phrase = other
			alternate.visible = not other.is_empty()
			alternate.accessibility_name = "Challenge: "+other
			alternate_text.text = "[color=#FFB648][u]"+other+"[/u][/color]"
			if not other.is_empty():
				if recall:
					alternate_text.text += text.trim_prefix(other)
					text = "Jobert earlier: “"+weak_point+"”"
				else:
					text = text.trim_prefix(other).strip_edges()
			selector.visible = not reflecting and entrance <= 0
			claim_panel.modulate = Color.WHITE
			statement.add_theme_font_size_override("font_size",ceili((17 if reflecting else clampf(size.x/u*.024,17,30))*u))
			statement.add_theme_stylebox_override("normal",UI.box(Color("050b18db"),BORDER,ceili((4 if reflecting else 12)*u)))
			hold_button.visible = not reflecting and entrance <= 0
		elif selected != armed: load_age = 0
		selected = armed
		name_strip.text = "  "+speaker.to_upper()+"  /  "+("THINKING" if reflecting else "ROUND %02d" % (round_index+1))
		var match_at: int = text.to_lower().find(weak_point.to_lower()) if not weak_point.is_empty() else -1
		statement.text = "" if match_at >= 0 else text
		target.text = ""
		# One large touch target contains the actual sentence, with an inline weak phrase.
		# Tapping nearby whitespace is the mobile precision alternative to aiming at letters.
		claim_text.text = text.substr(0,match_at)+"[color=#FFB648][u]"+text.substr(match_at,weak_point.length())+"[/u][/color]"+text.substr(match_at+weak_point.length()) if match_at >= 0 else ""
		suffix.text = ""
		statement.visible = not statement.text.is_empty()
		suffix.visible = not suffix.text.is_empty()
		target.visible = match_at >= 0
		target.disabled = weak_point.is_empty() or entrance > 0 or reflecting
		target.accessibility_name = "Challenge: "+weak_point
		if not arena: load_button.text = "> "+str(case_data.exhibit(armed).get("title","LOAD EVIDENCE"))+ ("  _" if armed.is_empty() else " / READY")
		hold_button.text = "RESUME" if held else "HOLD"
		portraits.speaker = speaker
		portraits.pose_override = (5 if face < 0 else face) if speaker == "Sir Rham" else face
		portraits.reflecting = reflecting
		thought_backdrop.visible = reflecting
		thought_portrait.visible = reflecting
		thought_portrait.queue_redraw()
		load_button.visible = not reflecting
		reflection_button.visible = reflecting
		if arena:
			load_button.visible = selector.visible
			target.disabled = target.disabled or held
			alternate.disabled = held or reflecting or entrance > 0
			claim_panel.visible = entrance <= 0
			_arrange()
		_arrange.call_deferred()
		portraits.queue_redraw()

	func animate(delta: float, remaining_entrance: float) -> void:
		if arena and remaining_entrance <= 0 and entrance <= 0 and minf(transition,minf(load_age,line_age)) > .55:
			return
		transition += delta
		load_age += delta
		entrance = remaining_entrance
		portraits.transition = transition
		portraits.queue_redraw()
		banner.visible = entrance > 0
		claim_panel.visible = entrance <= 0
		banner.text = "MAKE YOUR ARGUMENT!" if entrance > .8 else "LOAD YOUR EVIDENCE"
		target.disabled = weak.is_empty() or reflecting or entrance > 0
		load_button.disabled = entrance > 0
		if arena:
			portraits.entrance = entrance
			banner.text = "CROSS-EXAMINATION"
			selector.visible = not reflecting and entrance <= 0
			hold_button.visible = selector.visible
			load_button.visible = selector.visible
			alternate.disabled = reflecting or entrance > 0
			if entrance <= 0: line_age += delta
			_update_cards(delta)
		elif not gentle:
			load_button.modulate = Color.WHITE.lerp(CYAN,maxf(0,1-load_age/.5)*.4)
		_arrange()

class EvidenceDrawer extends PanelContainer:
	var case_data: GDScript = Case
	var exhibit_overrides: Dictionary = {}
	signal evidence_selected(id: String)
	signal closed
	var chosen: String = ""
	var u: float = 1.0
	var preview: VBoxContainer
	var select_button: Button
	var compare: bool = false
	var first: String = ""
	var tiles: Dictionary[String,Button] = {}
	var hinted: String = ""
	var body: BoxContainer
	var grid_scroll: ScrollContainer
	var grid: GridContainer
	var document: PanelContainer
	var footer: HBoxContainer
	var selection_label: Label
	var card_tags: Dictionary[String,Label] = {}
	var item_order: Array[String] = []

	func build(options: Array, scale_unit: float, hint: String = "", review: bool = false, comparison: bool = false) -> void:
		u = scale_unit
		compare = comparison
		hinted = hint
		add_theme_stylebox_override("panel",UI.box(PANEL,CYAN,ceili(12*u)))
		var layout: VBoxContainer = UI.column(self,ceili(10*u))
		var header: HBoxContainer = HBoxContainer.new()
		layout.add_child(header)
		var heading: Label = ConfrontationWidgets.copy("COMPARE EXHIBITS" if compare else "CASE RECORD",u,CREAM,22)
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(heading)
		header.add_child(ConfrontationWidgets.button("CLOSE",func() -> void: closed.emit(),u))
		body = BoxContainer.new()
		body.add_theme_constant_override("separation",ceili(12*u))
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		layout.add_child(body)
		grid_scroll = ScrollContainer.new()
		grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid_scroll.size_flags_stretch_ratio = .4
		body.add_child(grid_scroll)
		grid = GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation",ceili(8*u))
		grid.add_theme_constant_override("v_separation",ceili(8*u))
		grid_scroll.add_child(grid)
		grid.minimum_size_changed.connect(_fit_strip)
		for id: String in options:
			item_order.append(id)
			var item: Dictionary = exhibit_overrides.get(id,case_data.exhibit(id))
			var tile: Button = ConfrontationWidgets.button("",_select.bind(id),u)
			tile.custom_minimum_size = Vector2(180,132)*u
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.name = "Evidence_"+id
			tile.accessibility_name = str(item.title)
			for style: String in ["normal","hover","pressed","focus"]:
				tile.add_theme_stylebox_override(style,StyleBoxEmpty.new())
			grid.add_child(tile)
			tiles[id] = tile
			tile.draw.connect(_draw_card.bind(tile,id))
			var content: VBoxContainer = VBoxContainer.new()
			content.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(content)
			content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			content.offset_left = 12*u
			content.offset_top = 10*u
			content.offset_right = -12*u
			content.offset_bottom = -10*u
			content.add_theme_constant_override("separation",ceili(6*u))
			var badge: HBoxContainer = HBoxContainer.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			content.add_child(badge)
			var icon: EvidenceIcon = EvidenceIcon.new()
			icon.kind = id
			icon.custom_minimum_size = Vector2(38,32)*u
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_child(icon)
			var tag: Label = ConfrontationWidgets.copy("EXHIBIT %02d" % item_order.size(),u,CYAN,13)
			tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			badge.add_child(tag)
			card_tags[id] = tag
			var title: Label = ConfrontationWidgets.copy(str(item.title),u,CREAM,18)
			title.size_flags_vertical = Control.SIZE_EXPAND_FILL
			content.add_child(title)
			content.add_child(ConfrontationWidgets.copy(str(item.source),u,Color("a5bdcc"),13))
			content.minimum_size_changed.connect(_fit_card.bind(tile,content))
		document = PanelContainer.new()
		document.add_theme_stylebox_override("panel",UI.box(CREAM,Color("c4b99b"),ceili(14*u)))
		document.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		document.size_flags_vertical = Control.SIZE_EXPAND_FILL
		document.size_flags_stretch_ratio = .6
		body.add_child(document)
		preview = UI.scroll_column(document)
		preview.add_theme_constant_override("separation",ceili(8*u))
		footer = HBoxContainer.new()
		footer.add_theme_constant_override("separation",ceili(12*u))
		footer.visible = not review or compare
		layout.add_child(footer)
		selection_label = ConfrontationWidgets.copy("Select an exhibit",u,CREAM,17)
		selection_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		footer.add_child(selection_label)
		select_button = ConfrontationWidgets.button("LOAD EVIDENCE",_commit,u,true)
		select_button.custom_minimum_size.x = 190*u
		select_button.disabled = true
		footer.add_child(select_button)
		resized.connect(_arrange)
		_arrange()
		if not options.is_empty(): _select(chosen if chosen in options else str(options[0]))

	func _arrange() -> void:
		if not is_instance_valid(body): return
		var narrow: bool = size.x/u < 620
		body.vertical = narrow
		grid.columns = maxi(1,item_order.size()) if narrow else (2 if size.x/u >= 1050 else 1)
		grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if narrow else ScrollContainer.SCROLL_MODE_DISABLED
		grid_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if narrow else ScrollContainer.SCROLL_MODE_AUTO
		grid_scroll.size_flags_vertical = Control.SIZE_FILL if narrow else Control.SIZE_EXPAND_FILL
		grid_scroll.custom_minimum_size = Vector2(0,148*u if narrow else 0)
		grid_scroll.size_flags_stretch_ratio = .4
		document.size_flags_stretch_ratio = .6
		for tile: Button in tiles.values():
			tile.custom_minimum_size.x = (210 if narrow else 180)*u
			tile.queue_redraw()
		_fit_strip()

	func _fit_card(tile: Button, content: VBoxContainer) -> void:
		tile.custom_minimum_size.y = maxf(132*u,content.get_combined_minimum_size().y+20*u)

	func _fit_strip() -> void:
		if is_instance_valid(body) and body.vertical:
			grid_scroll.custom_minimum_size.y = maxf(148*u,grid.get_combined_minimum_size().y+16*u)

	func _draw_card(tile: Button, id: String) -> void:
		var cut: float = 12*u
		var edge: Vector2 = tile.size-Vector2.ONE*u
		var points: PackedVector2Array = [Vector2(u,u),Vector2(edge.x-cut,u),Vector2(edge.x,cut),edge,Vector2(cut,edge.y),Vector2(u,edge.y-cut),Vector2(u,u)]
		var selected: bool = id == chosen
		var accent: Color = CYAN if selected else (ORANGE if id == first else BORDER)
		tile.draw_colored_polygon(points,Color("153b37") if selected else CARD)
		tile.draw_polyline(points,accent,2*u,true)
		if tile.has_focus(): tile.draw_polyline(points,CREAM,2*u,true)

	func _refresh_cards() -> void:
		for id: String in tiles:
			var status: String = "EXHIBIT %02d" % (item_order.find(id)+1)
			if id == first: status = "PINNED"
			if id == chosen: status = "SELECTED"
			if id == hinted: status += " / HINT"
			card_tags[id].text = status
			card_tags[id].add_theme_color_override("font_color",ORANGE if id == hinted or id == first else CYAN)
			tiles[id].queue_redraw()

	func _select(id: String) -> void:
		if not tiles.has(id): return
		chosen = id
		_refresh_cards()
		UI.clear(preview)
		if compare and not first.is_empty():
			if first != id:
				var left: Dictionary = exhibit_overrides.get(first,case_data.exhibit(first))
				var right: Dictionary = exhibit_overrides.get(id,case_data.exhibit(id))
				var shared: String = preload("res://src/gameplay/decision/story_perks.gd").common_words(str(left.detail),str(right.detail))
				var match_line: String = "Shared words / " + shared if not shared.is_empty() else "Different wording / Compare the sources"
				preview.add_child(ConfrontationWidgets.copy(match_line,u,Color("14615c"),18))
			_detail(first)
		if first != id: _detail(id)
		(preview.get_parent() as ScrollContainer).scroll_vertical = 0
		var item: Dictionary = exhibit_overrides.get(id,case_data.exhibit(id))
		selection_label.text = str(item.title)
		select_button.disabled = compare and not first.is_empty()
		select_button.text = "PIN EXHIBIT" if compare and first.is_empty() else ("COMPARING" if compare else "LOAD EVIDENCE")
		if compare and not first.is_empty():
			selection_label.text = "Select another exhibit to compare" if first == id else "Two exhibits / Close when ready"

	func _detail(id: String) -> void:
		var item: Dictionary = exhibit_overrides.get(id,case_data.exhibit(id))
		preview.add_child(ConfrontationWidgets.copy(("PINNED / " if id == first else "")+str(item.source),u,Color("315b57"),14))
		var heading: HBoxContainer = HBoxContainer.new()
		heading.add_theme_constant_override("separation",ceili(12*u))
		preview.add_child(heading)
		var illustration: EvidenceIcon = EvidenceIcon.new()
		illustration.kind = id
		illustration.custom_minimum_size = Vector2(38,32)*u
		illustration.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heading.add_child(illustration)
		var title: Label = ConfrontationWidgets.copy(str(item.title),u,INK,21)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(title)
		var rule: HSeparator = HSeparator.new()
		preview.add_child(rule)
		preview.add_child(ConfrontationWidgets.copy(str(item.detail),u,INK,20))

	func _commit() -> void:
		if chosen.is_empty(): return
		if compare:
			if not first.is_empty(): return
			first = chosen
			_select(chosen)
		else: evidence_selected.emit(chosen)

class EvidenceIcon extends Control:
	var kind: String = "coffee"
	func _draw() -> void:
		var h: float = size.y
		var center: Vector2 = size*.5
		var document: Rect2 = Rect2(center-Vector2(h*.5,h*.42),Vector2(h,h*.84))
		draw_style_box(UI.box(Color("153b37"),CYAN,0),document)
		if kind in ["coffee","whisper","borrow"]:
			for index: int in 2:
				var bubble: Rect2 = Rect2(document.position+Vector2(h*.12,h*(.13+index*.3)),Vector2(h*.74,h*.21))
				draw_rect(bubble,CREAM if index == 0 else CYAN)
		elif kind in ["call","timeline","urgency"]:
			draw_arc(center,h*.29,0,TAU,32,CREAM,2)
			draw_line(center,center+Vector2(0,-h*.2),CYAN,3)
			draw_line(center,center+Vector2(h*.17,h*.08),CYAN,3)
		elif kind == "short":
			for offset: float in [-.2,.2]: draw_arc(center+Vector2(h*offset,0),h*.2,-.8,PI+.8,24,CYAN,4)
		elif kind in ["appointment","sources","request","notice","denial","correction","report"]:
			var page: Rect2 = Rect2(center-Vector2(h*.29,h*.33),Vector2(h*.58,h*.66))
			draw_rect(page,CREAM)
			for row: int in 3:
				var start: Vector2 = page.position+Vector2(h*.08,h*(.16+row*.14))
				draw_line(start,start+Vector2(h*(.28 if row == 2 else .42),0),INK,maxf(1,h*.025))
			draw_rect(Rect2(page.end-Vector2(h*.08,h*.08),Vector2.ONE*h*.12),CYAN)
		else:
			draw_line(document.position,document.get_center(),CREAM,2)
			draw_line(Vector2(document.end.x,document.position.y),document.get_center(),CREAM,2)
			draw_string(UI.FONT,center+Vector2(h*.08,h*.25),"Aa" if kind.begins_with("typo") else "@",HORIZONTAL_ALIGNMENT_CENTER,h*.35,int(h*.3),ORANGE)

class ClosingArgument extends VBoxContainer:
	var case_data: GDScript = Case
	signal frame_placed(id: String, slot: int)
	signal check_requested
	var selected: String = ""
	var page: int = 0
	var order: Array = []
	var u: float = 1.0
	var stage: HBoxContainer
	var instruction: Label
	var page_button: Button
	var beats: Array = []
	var beat_index: int = 0
	var result_shown: bool = false
	var result_correct: bool = false
	var confirm: Button
	var prompt: Label
	var progress: ProgressBar
	var choices: Array[Button] = []
	var error_age: float = -1.0
	var error_art: TextureRect

	func build(saved: Array, scale_unit: float) -> void:
		order = saved.duplicate()
		u = scale_unit
		add_theme_constant_override("separation",ceili(8*u))
		var authored: Variant = case_data.get("COMIC_BEATS")
		if authored is Array and not authored.is_empty():
			beats = authored
			_build_guided()
			return
		instruction = ConfrontationWidgets.copy("Tap a frame below, then tap its place in the story.",u)
		add_child(instruction)
		stage = HBoxContainer.new()
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.add_theme_constant_override("separation",ceili(8*u))
		add_child(stage)
		var pool: ScrollContainer = ScrollContainer.new()
		pool.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		pool.custom_minimum_size.y = 96*u
		add_child(pool)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation",ceili(8*u))
		pool.add_child(row)
		for index: int in [4,1,7,2,5,0,6,3]:
			var item: Dictionary = case_data.COMIC[index]
			var tile: Button = ConfrontationWidgets.button("",_select.bind(str(item.id)),u)
			tile.custom_minimum_size = Vector2(145,86)*u
			row.add_child(tile)
			var thumb: TextureRect = ConfrontationWidgets.art(str(item.art),0)
			thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tile.add_child(thumb)
			var tag: Label = ConfrontationWidgets.copy(str(item.title).trim_prefix(str(index+1).pad_zeros(2)+" / "),u,CREAM,16)
			tag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tag.add_theme_stylebox_override("normal",UI.box(Color(.02,.04,.09,.8),BORDER,ceili(6*u)))
			tile.add_child(tag)
		var footer: HBoxContainer = HBoxContainer.new()
		footer.add_theme_constant_override("separation",ceili(8*u))
		add_child(footer)
		page_button = ConfrontationWidgets.button("PAGE 1 / 2",_turn_page,u)
		page_button.custom_minimum_size.x = 155*u
		footer.add_child(page_button)
		var check_button: Button = ConfrontationWidgets.button("CHECK RECONSTRUCTION",func() -> void: check_requested.emit(),u,true)
		check_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		footer.add_child(check_button)
		_draw_slots()

	func _select(id: String) -> void:
		if not beats.is_empty():
			if result_shown: return
			selected = id
			confirm.disabled = false
			for choice: Button in choices:
				choice.button_pressed = str(choice.get_meta("frame_id")) == id
			return
		selected = id
		instruction.text = "Selected: "+str(case_data.frame(id).title).get_slice(" / ",1)+" / Tap a panel."
		if not str(case_data.frame(id).title).contains(" / "): instruction.text = "Selected: "+str(case_data.frame(id).title)+" / Tap a panel."

	func _turn_page() -> void:
		page = 1-page
		_draw_slots()

	func _draw_slots() -> void:
		if not beats.is_empty():
			_draw_beat()
			return
		UI.clear(stage)
		page_button.text = "PAGE %d / 2 / TURN" % (page+1)
		for index: int in range(page*3,page*3+3):
			var item: Dictionary = case_data.frame(str(order[index]))
			var slot: Button = ConfrontationWidgets.button("",_place.bind(index),u)
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.clip_contents = true
			stage.add_child(slot)
			var image: TextureRect = ConfrontationWidgets.art(str(item.get("art","")),0)
			image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			image.modulate = Color(.7,.7,.7)
			slot.add_child(image)
			var frame_title: String = str(item.get("title","? / PLACE FRAME"))
			if frame_title.contains(" / "): frame_title = frame_title.get_slice(" / ",1)
			var caption: Label = ConfrontationWidgets.copy("%02d / %s" % [index+1,frame_title],u,CREAM,16)
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			caption.add_theme_stylebox_override("normal",UI.box(Color(0.02,0.04,0.08,.8),CYAN,ceili(4*u)))
			caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			caption.offset_top = -44*u
			slot.add_child(caption)

	func _place(slot: int) -> void:
		if selected.is_empty(): return
		frame_placed.emit(selected,slot)

	func _build_guided() -> void:
		instruction = ConfrontationWidgets.copy("",u,CYAN,18)
		add_child(instruction)
		progress = ProgressBar.new()
		progress.max_value = beats.size()
		progress.show_percentage = false
		progress.custom_minimum_size.y = 6*u
		progress.add_theme_stylebox_override("background",UI.box(CARD,BORDER,0))
		progress.add_theme_stylebox_override("fill",UI.box(CYAN,CYAN,0))
		add_child(progress)
		prompt = ConfrontationWidgets.copy("",u,CREAM,22)
		prompt.custom_minimum_size.y = 54*u
		prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(prompt)
		stage = HBoxContainer.new()
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.add_theme_constant_override("separation",ceili(10*u))
		add_child(stage)
		confirm = ConfrontationWidgets.button("CONFIRM FRAME",_confirm_beat,u,true)
		add_child(confirm)
		_draw_beat()

	func _draw_beat() -> void:
		_clear_error_effect()
		UI.clear(stage)
		choices.clear()
		selected = ""
		result_shown = false
		result_correct = false
		beat_index = beats.size()
		var matched: int = 0
		for index: int in beats.size():
			if str(order[index]) == str(case_data.COMIC_ORDER[index]): matched += 1
			elif beat_index == beats.size(): beat_index = index
		progress.value = matched
		prompt.modulate = Color.WHITE
		if beat_index == beats.size():
			instruction.text = "STORY REBUILT / 6 OF 6"
			prompt.text = "The moments connect. Replay John's account with the records and admission in place."
			confirm.text = "CONTINUE TO RECONSTRUCTION"
			confirm.disabled = false
			var recap: Label = ConfrontationWidgets.copy("SURVEY  /  FALSE ADVISER  /  PAYOUT CALL\nPRIZE  /  HEARING  /  ADMISSION",u,CYAN,24)
			recap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			recap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			recap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			stage.add_child(recap)
			return
		instruction.text = "REBUILD THE STORY / %d OF %d · CHOOSE THE MATCHING FRAME" % [beat_index+1,beats.size()]
		prompt.text = str(beats[beat_index].prompt)
		confirm.text = "CONFIRM FRAME"
		confirm.disabled = true
		for id: String in beats[beat_index].options:
			var item: Dictionary = case_data.frame(id)
			var tile: Button = ConfrontationWidgets.button("",_select.bind(id),u)
			tile.name = "StoryFrame_"+id
			tile.set_meta("frame_id",id)
			tile.toggle_mode = true
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.custom_minimum_size.y = 90*u
			tile.clip_contents = true
			var title: String = str(item.title)
			if title.contains(" / "): title = title.get_slice(" / ",1)
			tile.accessibility_name = title
			stage.add_child(tile)
			choices.append(tile)
			var thumb: TextureRect = ConfrontationWidgets.art(str(item.art),0)
			tile.add_child(thumb)
			thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			thumb.offset_bottom = -48*u
			if id in ["survey","eric_alone","dan_prank","challenge","admission"]:
				var actor: Control = Control.new()
				actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
				thumb.add_child(actor)
				actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				actor.draw.connect(func() -> void:
					var cast: PackedStringArray = ["John","Eric","Jobert"] if id == "survey" else ["Eric"] if id == "eric_alone" else ["Dan"] if id == "dan_prank" else ["John"] if id == "challenge" else ["Jobert"]
					var width: float = actor.size.x*(.6 if cast.size() > 1 else 1.0)
					for index: int in cast.size():
						var face: int = 4 if cast[index] == "John" else 2 if cast[index] == "Jobert" else 0
						var left: float = actor.size.x*(-.1+index*.3) if cast.size() > 1 else 0.0
						ConfrontationWidgets.draw_person(actor,cast[index],Rect2(Vector2(left,0),Vector2(width,actor.size.y)),face,Color.WHITE,false,true))
				actor.resized.connect(actor.queue_redraw)
			var caption: Label = ConfrontationWidgets.copy(title,u,CREAM,18)
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			caption.add_theme_stylebox_override("normal",UI.box(Color(.02,.04,.09,.9),BORDER,ceili(4*u)))
			tile.add_child(caption)
			caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			caption.offset_top = -48*u
			var outline: Control = Control.new()
			outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(outline)
			outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			outline.draw.connect(func() -> void:
				var tint: Color = Color("FF5C5C") if result_shown and not result_correct else CYAN
				outline.draw_rect(Rect2(Vector2.ONE*2*u,outline.size-Vector2.ONE*4*u),tint if tile.button_pressed else BORDER,false,(3 if tile.button_pressed else 1)*u))
			tile.toggled.connect(func(_pressed: bool) -> void: outline.queue_redraw())
			outline.resized.connect(outline.queue_redraw)

	func show_result(correct: bool, explanation: String) -> void:
		result_shown = true
		result_correct = correct
		instruction.text = "MOMENT MATCHED" if correct else "CHECK THIS MEMORY"
		prompt.text = explanation
		prompt.modulate = GREEN if correct else Color("FF5C5C")
		_clear_error_effect()
		for tile: Button in choices:
			tile.disabled = true
			(tile.get_child(tile.get_child_count()-1) as Control).queue_redraw()
			if not correct and str(tile.get_meta("frame_id")) == selected:
				error_art = tile.get_child(0) as TextureRect
				error_age = 0.0
		advance_feedback(0.0,SettingsService.reduced_motion)
		if correct: progress.value = mini(beats.size(),int(progress.value)+1)
		confirm.text = "CONTINUE" if correct else "TRY AGAIN"
		confirm.disabled = false

	## Driven by the chapter's interactive clock, so pause/backgrounding freezes feedback.
	func advance_feedback(delta: float, gentle: bool) -> void:
		if error_age < 0.0 or not is_instance_valid(error_art): return
		error_age += delta
		if error_age >= .45:
			_clear_error_effect()
			return
		var strength: float = 1.0-smoothstep(.06,.45,error_age)
		error_art.modulate = Color.WHITE.lerp(Color(1.0,.38,.38),strength*.65)
		error_art.position.x = 0.0 if gentle else sin(error_age*TAU*9)*5*u*strength

	func _clear_error_effect() -> void:
		if is_instance_valid(error_art):
			error_art.modulate = Color.WHITE
			error_art.position.x = 0.0
		error_art = null
		error_age = -1.0

	func _confirm_beat() -> void:
		if result_shown:
			_draw_beat()
		elif beat_index == beats.size():
			check_requested.emit()
		elif not selected.is_empty():
			frame_placed.emit(selected,beat_index)

class MeetingLights extends Control:
	var elapsed: float = 0.0
	var gentle: bool = false
	var inactive_connections: int = 1
	var disconnect: bool = true
	var asset_id: String = "opening_collector_meeting_v2"
	var left_disconnect: bool = false
	var disconnect_at: float = 5.0
	var black_at: float = 8.0
	func _draw() -> void:
		var texture: Texture2D = AssetManager.get_texture(asset_id)
		if texture == null: texture = AssetManager.get_texture("opening_collector_meeting_v2")
		if texture == null: return
		var factor: float = minf(size.x/texture.get_width(),size.y/texture.get_height())
		var dimensions: Vector2 = texture.get_size()*factor
		var bounds: Rect2 = Rect2((size-dimensions)*.5,dimensions)
		draw_texture_rect(texture,bounds,false)
		if left_disconnect:
			# Four separately lit quarters; extinguish only the far-left connection.
			var dark: float = (1.0 if elapsed >= disconnect_at else 0.0) if gentle else smoothstep(disconnect_at,disconnect_at+1.2,elapsed)
			draw_rect(Rect2(bounds.position,Vector2(dimensions.x*.25,dimensions.y)),Color(0,0,0,dark))
			var fade: float = (1.0 if elapsed >= black_at else 0.0) if gentle else smoothstep(black_at,black_at+1.0,elapsed)
			draw_rect(bounds,Color(0,0,0,fade))
			return
		if disconnect and not gentle and elapsed > .3 and elapsed < 1.2:
			draw_rect(bounds,Color(0,0,0,.12+.12*sin(elapsed*14)))
		var dim: float = .92 if not disconnect or gentle else clampf((elapsed-1.2)/1.8,0,.92)
		if disconnect and not gentle and elapsed > .5 and elapsed < 2.3: dim = maxf(dim,.3+sin(elapsed*14)*.2)
		for connection: int in clampi(inactive_connections,1,4):
			var opacity: float = dim if connection == inactive_connections-1 else .92
			draw_rect(Rect2(bounds.position+Vector2(dimensions.x*(3-connection)*.25,0),Vector2(dimensions.x*.25,dimensions.y)),Color(0,0,0,opacity))

class RewardDisplay extends Control:
	var elapsed: float = 0.0
	var award: int = 0
	var balance: int = 0
	var gentle: bool = false
	var u: float = 1.0
	func _draw() -> void:
		var progress: float = 1.0 if gentle else smoothstep(.2,1.8,elapsed)
		var shown: int = roundi(award*progress)
		var reward: Rect2 = Rect2(0,0,size.x*.56,size.y)
		draw_style_box(UI.box(Color("153b37"),GREEN,0),reward)
		draw_string(UI.FONT,Vector2(0,size.y*.48),"+%d" % shown,HORIZONTAL_ALIGNMENT_CENTER,reward.size.x,ceili(38*u),ORANGE)
		draw_string(UI.FONT,Vector2(0,size.y*.78),"CREDITS EARNED",HORIZONTAL_ALIGNMENT_CENTER,reward.size.x,ceili(16*u),CREAM)
		var wallet_x: float = size.x*.65
		draw_string(UI.FONT,Vector2(wallet_x,size.y*.48),str(balance-award+shown),HORIZONTAL_ALIGNMENT_CENTER,size.x-wallet_x,ceili(30*u),CREAM)
		draw_string(UI.FONT,Vector2(wallet_x,size.y*.78),"WALLET",HORIZONTAL_ALIGNMENT_CENTER,size.x-wallet_x,ceili(16*u),CYAN)
		if not gentle and award > 0:
			for index: int in 4:
				var flight: float = (elapsed-.3-index*.16)/.8
				if flight > 0 and flight < 1:
					var point: Vector2 = Vector2(lerpf(size.x*.48,size.x*.8,flight),size.y*.5-sin(flight*PI)*size.y*.4)
					draw_circle(point,6*u,ORANGE)
					draw_circle(point,3*u,CREAM,false,u)
