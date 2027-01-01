extends BaseScreen
## Shared story presentation. Chapter data and phone activities are injected per case.
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const VoicePlayer = preload("res://src/gameplay/decision/story_voice_player.gd")
var _voice: VoicePlayer = VoicePlayer.new()
var _line_voice: String = ""
var _voice_page_times: Array[float] = []
var _voice_page_offset: int = 0
var _voice_waiting_for_continue: bool = false
var Chapter: GDScript = preload("res://src/gameplay/decision/survey_chapter.gd")
const Phone: GDScript = preload("res://src/gameplay/decision/survey_phone.gd")
const Puzzle = preload("res://src/gameplay/decision/investigation_puzzle.gd")
const Practice: GDScript = preload("res://src/gameplay/decision/tutorial_phone.gd")
const Perks: GDScript = preload("res://src/gameplay/decision/story_perks.gd")
const ReportView: GDScript = preload("res://src/ui/components/investigation_report.gd")
const ReportRules: GDScript = preload("res://src/gameplay/decision/investigation_report_rules.gd")
var _report: Control
var _perk_panel: PanelContainer
var _perk_body: VBoxContainer
var _perk_button: Button
var _star_result_scroll: ScrollContainer
var state: Dictionary = {}
var replay: bool = false
var _active: bool = false
var _paused: bool = false
var _backgrounded: bool = false
var _suspended: bool = false
var _sending: bool = false
var _time_waiting: bool = false
var _time_transition: bool = false
var _testing: bool = false
var _owner: String = ""
var _signed_owner: bool = false
var _bg: TextureRect
var _display_art: String = ""
var _thought_override: bool = false
var _thought_target: bool = false
var _thought_amount: float = 0.0
var _thought_tween: Tween
var _background_focus: ShaderMaterial
var _cast_focus: ShaderMaterial
# Source-image coordinates keep the painted John sharp without duplicating him.
const PAINTED_FOCUS: Dictionary[String, Vector4] = {
	"chapter2_empty_clubroom":Vector4(0.77,0.35,0.21,0.48),
	"story_bg_john_desk_night":Vector4(0.34,0.45,0.24,0.38),
	"story_bg_john_bed_night":Vector4(0.33,0.49,0.29,0.32),
	"chapter1_john_rushing":Vector4(0.43,0.48,0.31,0.56),
	"opening_john_reaching_phone_v1":Vector4(0.42,0.77,0.45,0.26),
}
var _story_art_override: String = ""
var _portrait: TextureRect
var _cast_stage: Control
var _cast: Dictionary[String, TextureRect] = {}
var _poses: Dictionary[String, int] = {"john":0, "eric":0, "jobert":0}
var _focus: Tween
var _chat_started: bool = false
var _chat_speaker: String = "john"
var _resume_chat: bool = false
var _chat_cue: float = -1.0
var _area: Control
var _header: HBoxContainer
var _heading: Label
var _phone: Control
var _journal: PanelContainer
var _journal_body: VBoxContainer
var _guide_button: Button
var _hint_button: Button
var _app_shortcuts: HBoxContainer
var _dialogue: PanelContainer
var _speaker: Label
var _line: RichTextLabel
var _advance_button: Button
var _caption_black: ColorRect
var _from_inbox: bool = false
var _memory_overlay: ColorRect
var _flashback: bool = false
var _caption: Label
var _caption_next: Button
var _menu: PanelContainer
var _menu_backdrop: ColorRect
var _menu_body: VBoxContainer
var _menu_title: Label
var _seal: Practice.SealArt
var _typing: Tween
var _motion: Tween
var _seq: int = 0
var _sentences: PackedStringArray = []
var _sentence: int = 0
var _reveal: PuzzleReveal
var _skip_intro: Button
var _played_opening: bool = false
var _resume_guide: bool = false
var _resume_mail: String = ""
var _reveal_tween: Tween
var _revealing: bool = false
var _resume_reveal: bool = false
var _results: ChapterCelebration
var _result_actions: HBoxContainer
var _result_secondary: HBoxContainer
var _result_tween: Tween
var _result_audio: AudioStreamPlayer
var _approach_audio: AudioStreamPlayer
var _celebrate_pending: bool = false

## A vector-only title treatment: no downloaded artwork or extra scene manager.
class InvestigationReveal extends Control:
	var case_title: String = "CASE 01 / THE SURVEY"
	var tagline: String = "Every message leaves a trace."
	const FONT: Font = preload("res://assets/fonts/DigitalDisco.ttf")
	var gentle: bool = false
	var elapsed: float = 0.0:
		set(value):
			elapsed = value
			queue_redraw()

	func _text(value: String, center: Vector2, pixels: int, color: Color) -> void:
		var width: float = FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		var origin: Vector2 = center + Vector2(-width * 0.5, FONT.get_ascent(pixels) * 0.36)
		draw_string_outline(FONT, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 6, Color("050B18", color.a))
		draw_string(FONT, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)

	func _draw() -> void:
		var fade: float = smoothstep(0.0, 0.35, elapsed) * (1.0 - smoothstep(3.55, 4.0, elapsed))
		var unit: float = minf(size.x / 1280.0, size.y / 720.0)
		var center: Vector2 = size * 0.5
		var arrive: float = smoothstep(0.5, 1.02, elapsed)
		var depart: float = smoothstep(3.35, 3.95, elapsed)
		var offset: float = 0.0 if gentle else (1.0 - arrive + depart) * 160 * unit
		draw_rect(Rect2(Vector2.ZERO, size), Color("050B18", fade * 0.3))
		# Broken orbital traces and a layered glass dossier, not full-width bars.
		var radius: float = 218 * unit
		for ring: int in 3:
			var turn: float = 0.0 if gentle else elapsed * (0.10 if ring % 2 == 0 else -0.08)
			draw_arc(center, radius + ring * 16 * unit, turn + 0.15, turn + 2.5, 64, Color("4FE0D4", fade * 0.18), 2 * unit, true)
			draw_arc(center, radius + ring * 16 * unit, turn + PI, turn + 5.6, 64, Color("FFB648", fade * 0.14), unit, true)
		var box: Rect2 = Rect2(center - Vector2(520, 128) * unit + Vector2(offset, 0), Vector2(1040, 256) * unit)
		_plate(box.grow(16 * unit), Color("102040", fade * 0.32), Color("4FE0D4", fade * 0.16), 32 * unit)
		_plate(box, Color("050B18", fade * 0.84), Color("4FE0D4", fade * 0.62), 26 * unit)
		for row: int in 14:
			var y: float = box.position.y + 14 * unit + row * 17 * unit
			draw_line(Vector2(box.position.x + 28 * unit, y), Vector2(box.end.x - 28 * unit, y), Color("8FF0E6", fade * 0.035), unit)
		_brackets(box.grow(8 * unit), 24 * unit, Color("4FE0D4", fade), 3 * unit)
		for side: float in [-1.0, 1.0]:
			for tick: int in 5:
				var p: Vector2 = center + Vector2(side * (405 + tick * 12), 72) * unit
				draw_line(p, p + Vector2(8, -16) * unit, Color("FFB648", fade * 0.7), 3 * unit)
		var title_alpha: float = smoothstep(0.72, 1.02, elapsed) * fade
		var pop: float = 1.0 if gentle else lerpf(1.1, 1.0, arrive)
		var title_center: Vector2 = center + Vector2(-offset, -28 * unit)
		_text("INVESTIGATION", title_center + Vector2(0, 4 * unit), maxi(16, int(90 * unit * pop)), Color("2E6BFF", title_alpha * 0.45))
		_text("INVESTIGATION", title_center, maxi(16, int(90 * unit * pop)), Color("F3ECD6", title_alpha))
		_text("M O D E", center + Vector2(0, 57 * unit), maxi(14, int(37 * unit)), Color("4FE0D4", smoothstep(1.0, 1.3, elapsed) * fade))
		_text(case_title, center + Vector2(0, -174 * unit), maxi(12, int(24 * unit)), Color("8FF0E6", fade))
		_text(tagline, center + Vector2(0, 175 * unit), maxi(14, int(30 * unit)), Color("F3ECD6", smoothstep(1.35, 1.7, elapsed) * fade))
		var rail: Rect2 = Rect2(center + Vector2(-100, 214) * unit, Vector2(200, 3) * unit)
		draw_rect(rail, Color("173058", fade))
		rail.size.x *= smoothstep(0.5, 3.3, elapsed)
		draw_rect(rail, Color("4FE0D4", fade))
		if not gentle:
			var sweep: float = fmod(elapsed * 0.42, 1.0)
			var x: float = lerpf(box.position.x + 30 * unit, box.end.x - 30 * unit, sweep)
			draw_line(Vector2(x, box.position.y + 15 * unit), Vector2(x, box.end.y - 15 * unit), Color("8FF0E6", sin(sweep * PI) * fade * 0.18), 3 * unit)

	func _plate(rect: Rect2, fill: Color, edge: Color, cut: float) -> void:
		var points: PackedVector2Array = PackedVector2Array([rect.position + Vector2(cut, 0), Vector2(rect.end.x, rect.position.y), rect.end - Vector2(0, cut), rect.end - Vector2(cut, 0), Vector2(rect.position.x, rect.end.y), rect.position + Vector2(0, cut)])
		draw_colored_polygon(points, fill)
		points.append(points[0])
		draw_polyline(points, edge, 1.5, true)

	func _brackets(rect: Rect2, length: float, color: Color, weight: float) -> void:
		for corner: Vector2 in [Vector2.ZERO, Vector2(1,0), Vector2.ONE, Vector2(0,1)]:
			var p: Vector2 = rect.position + rect.size * corner
			var direction: Vector2 = Vector2.ONE - corner * 2
			draw_polyline(PackedVector2Array([p + Vector2(direction.x * length, 0), p, p + Vector2(0, direction.y * length)]), color, weight, true)

# Draw in a 1280 x 720 safe frame. Every position is a function of the reveal clock,
# so pause, skip and motion preferences affect all the moving parts together.
class PuzzleReveal extends InvestigationReveal:
	var opening: String = ""
	var collecting: bool = false
	var grade: Dictionary = {}
	var source: GDScript
	var chapter_number: int = 0
	const CYAN: Color = Color("4FE0D4")
	const GOLD: Color = Color("FFB648")
	const PAPER: Color = Color("F3ECD6")
	const NAVY: Color = Color("0A1730")

	func cues() -> Array:
		if opening == "report_desk":
			return ReportView.SUBMISSIONS[chapter_number] if collecting else ReportView.OPENINGS[chapter_number]
		return Puzzle.COLLECTIONS[opening] if collecting else Puzzle.OPENINGS[opening]

	func seek(seconds: float) -> void:
		elapsed = seconds
		self_modulate.a = (smoothstep(0.0,0.30,seconds) if gentle else 1.0)*(1.0-smoothstep(1.94,2.25,seconds))

	func _draw() -> void:
		if opening.is_empty():
			super._draw()
			return
		var unit: float = minf(size.x/1280.0,size.y/720.0)
		var t: float = 1.65 if gentle else elapsed
		draw_rect(Rect2(-global_position,get_viewport_rect().size),Color("050B18"))
		draw_set_transform(size*0.5,0,Vector2.ONE*unit)
		for i: int in 12:
			draw_circle(Vector2(0,-44),510-i*34,Color(CYAN,0.012))
		for i: int in range(-12,13):
			var x: float = i*48
			draw_line(Vector2(x,-220),Vector2(x,234),Color(CYAN,0.05))
			if absi(i)<5: draw_line(Vector2(-586,x),Vector2(586,x),Color(CYAN,0.05))
		var spread: float = 560*smoothstep(0.0,0.62,t)
		for side: float in [-1.0,1.0]:
			draw_line(Vector2(165*side,-219),Vector2(side*maxf(165,spread),-219),Color(CYAN,0.5),2)
			for i: int in 9:
				var p: Vector2 = Vector2(side*(spread-8*i),-43)
				draw_line(p-Vector2(0,10),p+Vector2(0,10),Color(CYAN,0.55-i*0.055),3)
		var center: Vector2 = Vector2(0,-48)
		if opening == "report_desk":
			var tag: String = "REPORT   /   %02d" % chapter_number
			if collecting: tag = "SUBMITTED   /   %02d" % chapter_number
			_text(tag,Vector2(0,-219),30,GOLD if collecting else CYAN)
			if collecting: _impact(center,t)
			match chapter_number:
				1: _threads(center,t)
				2: _reply(center,t)
				3: _intercept(center,t)
				4: _citations(center,t)
		elif collecting:
			_text("EVIDENCE COLLECTED",Vector2(0,-219),32,GOLD)
			_collection(center,t)
		else:
			_text("INVESTIGATION   /   %02d" % chapter_number,Vector2(0,-219),26,CYAN)
			match opening:
				"highlight": _mail(center,t)
				"compare": _scanner(center,t)
				"expand": _circuit(center,t)
				"case_note": _rewind(center,t)
		var reveal: float = smoothstep(0.44,0.92,t)
		var title: Vector2 = Vector2(0,154+(1-reveal)*32)
		var labels: Array = cues()
		var caption: String = labels[1]
		if opening == "report_desk" and collecting and chapter_number == 1:
			if grade.score == grade.total: caption = "All three email threads match the records."
		_text(labels[0],title+Vector2(0,5),64,Color("2E6BFF",reveal*0.65))
		_text(labels[0],title,64,Color(PAPER,reveal))
		_text(caption,Vector2(0,223),32,Color(CYAN,smoothstep(0.8,1.08,t)))

	func _beam(a: Vector2,b: Vector2,tint: Color) -> void:
		draw_line(a,b,Color(tint,0.09),17,true)
		draw_line(a,b,Color(tint,0.26),8,true)
		draw_line(a,b,tint,3,true)

	func _impact(c: Vector2,t: float) -> void:
		# The impact lands with the success cue. All effects share the pause-aware reveal clock.
		var impact: float = clampf((t-0.92)/0.60,0.0,1.0)
		if impact > 0.0 and impact < 1.0:
			for i: int in 30:
				var ray: Vector2 = Vector2.from_angle(TAU*i/30.0)*Vector2(2.1,1.0)
				var near: float = 92+impact*(116+i%4*17)
				var tint: Color = GOLD if i%3==0 else CYAN
				draw_line(c+ray*near,c+ray*(near+32*(1-impact)),Color(tint,1-impact),3,true)

	func _envelope(p: Vector2, tint: Color) -> void:
		draw_rect(Rect2(p-Vector2(30,20),Vector2(60,40)),NAVY)
		draw_rect(Rect2(p-Vector2(30,20),Vector2(60,40)),tint,false,3)
		draw_polyline(PackedVector2Array([p-Vector2(30,20),p+Vector2(0,3),p+Vector2(30,-20)]),tint,3,true)

	func _pulse(p: Vector2, tint: Color) -> void:
		draw_circle(p,20,Color(tint,0.14))
		draw_circle(p,10,tint)
		draw_circle(p,5,PAPER)

	func _threads(c: Vector2, t: float) -> void:
		var join: float = smoothstep(0.25,0.92,t)
		var sheet: Vector2 = c+Vector2(182+155*(1-join),0)
		_plate(Rect2(sheet-Vector2(159,132),Vector2(318,264)),NAVY,CYAN,20)
		_text("MATCHED" if collecting else "EMAIL FILES",sheet-Vector2(0,90),28,CYAN)
		for i: int in 3:
			var y: float = (i-1)*90
			var tint: Color = [CYAN,GOLD,Color("72A8FF")][i]
			var start: Vector2 = c+Vector2(-310,y)
			_envelope(start-Vector2(58,0),tint)
			var finish: Vector2 = sheet+Vector2(-159,y)
			var travel: float = smoothstep(i*0.13,0.66+i*0.13,t)
			var end: Vector2 = start.lerp(finish,travel if collecting else 0.54*travel)
			end.y += sin(t*5+i*2)*32*travel*(1.0-travel if collecting else 1.0)
			var previous: Vector2 = start
			for j: int in range(1,17):
				var u: float = j/16.0
				var point: Vector2 = start.lerp(end,u)+Vector2(0,sin(u*TAU)*34*(1-join if collecting else 1.0))
				_beam(previous,point,tint)
				previous = point
			draw_circle(finish,10,tint,false,3,true)
			_pulse(end,tint)
			if not collecting:
				_text(["CAPTURE","SENDER","QUOTE"][i],sheet+Vector2(0,48*i-28),31,PAPER)
		if collecting:
			var score: int = int(grade.score)
			_text("%d / %d" % [roundi(score*join),grade.total],sheet,55,PAPER)
			for k: int in int(grade.total):
				var lit: bool = k < roundi(score*join)
				draw_rect(Rect2(sheet+Vector2(-123+k*28,59),Vector2(22,24)),CYAN if lit else Color("173058"))

	func _reply(c: Vector2, t: float) -> void:
		var travel: float = smoothstep(0.1,0.92,t)
		var mask: float = smoothstep(0.65,1.12,t)
		var start: Vector2 = c-Vector2(210,0)
		_plate(Rect2(start-Vector2(237,120),Vector2(237,240)),NAVY,CYAN,16)
		_text("PRIVATE DATA" if collecting else "OUTBOX",start-Vector2(119,82),28,CYAN)
		if collecting:
			for i: int in 4:
				var row: Vector2 = start+Vector2(-119,-31+i*37)
				_text(["FULL NAME","SECTION","MOBILE","ADDRESS"][i],row,24,PAPER)
				draw_rect(Rect2(row-Vector2(96,12),Vector2(192*mask,24)),GOLD)
		else:
			_envelope(start+Vector2(-119,18),PAPER)
		for i: int in 2:
			var side: int = i*2-1
			var target: Vector2 = c+Vector2(39,side*73)
			var bend: Vector2 = c+Vector2(-94,0)
			var tint: Color = GOLD if collecting and i==1 else CYAN
			if collecting and i==0: tint = Color("446689")
			if i==1: _beam(start,bend,tint)
			_beam(bend,target,tint)
			_plate(Rect2(target-Vector2(0,54),Vector2(419,108)),NAVY,tint,14)
			_envelope(target+Vector2(57,0),tint)
			var label: String = "FROM" if i==0 else "REPLY-TO"
			var hit: bool = collecting and i==1 and travel>=1.0
			_text(label,target+Vector2(256,-23 if hit else 0),31,tint)
			if hit:
				var host: String = str(source.message("fake").reply).get_slice("@",1)
				draw_string(ThemeDB.fallback_font,target+Vector2(94,26),host,HORIZONTAL_ALIGNMENT_CENTER,316,23,PAPER)
			if not collecting or i==1:
				var pos: Vector2 = start.lerp(bend,travel*2) if travel<0.5 else bend.lerp(target,travel*2-1)
				_pulse(pos,tint)

	func _intercept(c: Vector2, t: float) -> void:
		var travel: float = smoothstep(0.03,0.92,t)
		var start: Vector2 = c+Vector2(-391,-25)
		var stop: Vector2 = start+Vector2(858,0)
		for i: int in 3:
			var left: Vector2 = start+Vector2(i*286,0)
			var right: Vector2 = left+Vector2(286,0)
			if collecting:
				_beam(left,right,CYAN)
				continue
			var unfold: float = smoothstep(i*0.22,0.48+i*0.22,t)
			right = left.lerp(right,unfold)
			_beam(left,left.lerp(right,0.42),CYAN)
			_beam(right.lerp(left,0.42),right,CYAN)
			_text("?",left.lerp(right,0.5),32,Color(GOLD,unfold))
		for i: int in 4:
			var p: Vector2 = start+Vector2(i*286,0)
			if i>0 and not collecting:
				var appear: float = smoothstep((i-1)*0.22,0.48+(i-1)*0.22,t)
				if appear<=0: continue
				p.y -= (1-appear)*72
			var tint: Color = GOLD if i==3 else CYAN
			_plate(Rect2(p-Vector2(56,50),Vector2(112,100)),NAVY,tint,18)
			match i:
				0: _envelope(p,tint)
				1: _text("...",p-Vector2(0,10),54,PAPER)
				2: _text(">>",p,43,PAPER)
				3:
					draw_arc(p-Vector2(0,7),17,PI,TAU,24,tint,5,true)
					draw_rect(Rect2(p-Vector2(25,7),Vector2(50,32)),tint)
					draw_circle(p+Vector2(0,7),5,NAVY)
			var label: String = ["PAYOUT","SHORT LINK","REDIRECT","LOGIN"][i]
			_text("FAKE LOGIN" if collecting and i==3 else label,p+Vector2(0,105),29,tint)
		if not collecting: return
		var shield: float = smoothstep(0.62,0.92,t)
		_pulse(start.lerp(stop,travel),PAPER)
		var center: Vector2 = stop+Vector2(0,-58*(1-shield))
		var points: PackedVector2Array = []
		for v: Vector2 in [Vector2(0,-78),Vector2(77,-52),Vector2(66,28),Vector2(0,81),Vector2(-66,28),Vector2(-77,-52)]:
			points.append(center+v)
		draw_colored_polygon(points,Color("153B37",shield))
		points.append(points[0])
		draw_polyline(points,Color(CYAN,shield),6,true)
		draw_polyline(PackedVector2Array([center+Vector2(-34,0),center+Vector2(-9,23),center+Vector2(37,-26)]),Color(PAPER,shield),11,true)

	func _citations(c: Vector2, t: float) -> void:
		var sheet: Vector2 = c+Vector2(0,87*(1-smoothstep(0.0,0.51,t)))
		_plate(Rect2(sheet-Vector2(404,133),Vector2(808,266)),NAVY,CYAN,19)
		_text("CASE NOTES   /   DRAFT" if not collecting else "CASE NOTES   /   SOURCES",sheet-Vector2(0,95),28,CYAN)
		for i: int in 3:
			var row: Vector2 = sheet+Vector2(-370,-43+i*65)
			var text: String = ["Status proves who sent it.","Only Eric knew about coffee.","A typo proves the same author."][i]
			if not collecting:
				text = ["Who was online","Who knew about the coffee","What spelling appeared twice"][i]
			var written: float = smoothstep(i*0.19,0.55+i*0.19,t)
			var width: float = FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
			draw_string(FONT,row+Vector2(0,9),text.left(roundi(text.length()*written)) if not collecting else text,HORIZONTAL_ALIGNMENT_LEFT,-1,30,PAPER)
			if not collecting:
				_text("?",row+Vector2(632,0),36,GOLD)
				continue
			var cut: float = smoothstep(i*0.23,0.42+i*0.23,t)
			draw_line(row,row+Vector2(width*cut,0),Color("FF5C5C"),5,true)
			var pin: float = smoothstep(0.39+i*0.21,0.8+i*0.21,t)
			var tab: Vector2 = row+Vector2(632+190*(1-pin),0)
			_plate(Rect2(tab-Vector2(114,24),Vector2(228,48)),Color("153B37",pin),Color(CYAN,pin),8)
			_text(["TIMELINE","CLUB CHAT","EMAILS"][i],tab,26,Color(CYAN,pin))

	func _collection(c: Vector2,t: float) -> void:
		_impact(c,t)
		match opening:
			"highlight": _seal_mail(c,t)
			"compare": _stamp_address(c,t)
			"expand": _expose_host(c,t)
			"case_note": _lock_times(c,t)

	func _seal_mail(c: Vector2,t: float) -> void:
		var close: float = smoothstep(0.54,0.92,t)
		var tab: Vector2 = c+Vector2(-230,22-52*close)
		_plate(Rect2(tab,Vector2(176,55)),Color("173058"),CYAN,12)
		_plate(Rect2(tab+Vector2(0,27),Vector2(460,75+52*close)),NAVY,CYAN,12)
		for i: int in 3:
			var slide: float = smoothstep(0.10*i,0.47+0.10*i,t)
			var offset: float = i-1
			var pos: Vector2 = c+Vector2(offset*lerpf(600,159,slide),100*(1-slide)-62+close*26)
			var card: Rect2 = Rect2(pos-Vector2(74,66),Vector2(148,147))
			_plate(card,Color("102040"),CYAN,11)
			var mail: Rect2 = Rect2(pos-Vector2(24,50),Vector2(48,31))
			draw_rect(mail,GOLD,false,3)
			draw_polyline(PackedVector2Array([mail.position,mail.get_center()+Vector2(0,4),mail.position+Vector2(48,0)]),GOLD,3,true)
			_text(["HIDDEN PAY","DEADLINE","BIRTH DATE"][i],pos+Vector2(0,8),24,PAPER)
		var top: float = 68-69*close
		_plate(Rect2(c+Vector2(-248,top),Vector2(496,133-top)),Color("153B37"),CYAN,16)
		_text("SURVEY   /   03 OF 03",c+Vector2(-32,(top+133)/2),26,PAPER)
		var seal: Vector2 = c+Vector2(175,64)
		var hit: float = smoothstep(0.70,0.92,t)
		if hit>0:
			var radius: float = lerpf(102,45,hit)
			draw_circle(seal,radius,Color(GOLD,hit))
			draw_circle(seal,radius-6,Color(NAVY,hit),false,3,true)
			draw_polyline(PackedVector2Array([seal+Vector2(-20,-1),seal+Vector2(-5,14),seal+Vector2(21,-14)]),Color(NAVY,hit),8,true)

	func _stamp_address(c: Vector2,t: float) -> void:
		var align: float = smoothstep(0.0,0.54,t)
		var lens: float = smoothstep(0.33,0.80,t)
		for i: int in 2:
			var pos: Vector2 = c+Vector2((2*i-1)*(208+350*(1-align)),-14)
			var tint: Color = CYAN if i==0 else GOLD
			var address: String = source.MESSAGES[i].address
			_plate(Rect2(pos-Vector2(194,110),Vector2(388,213)),NAVY,tint,17)
			var font: Font = ThemeDB.fallback_font
			var letter: int = address.find(".",address.find("@"))-1
			var left: float = pos.x-font.get_string_size(address,HORIZONTAL_ALIGNMENT_LEFT,-1,27).x*0.5
			var x: float = left+font.get_string_size(address.left(letter),HORIZONTAL_ALIGNMENT_LEFT,-1,27).x
			x += font.get_string_size(address[letter],HORIZONTAL_ALIGNMENT_LEFT,-1,27).x*0.5
			draw_string(font,Vector2(left,pos.y-54),address,HORIZONTAL_ALIGNMENT_LEFT,-1,27,PAPER)
			draw_line(Vector2(x-10,pos.y-46),Vector2(x+10,pos.y-46),Color(tint,lens),4)
			var focus: Vector2 = Vector2(lerpf(pos.x-100,x,lens),pos.y+12)
			draw_circle(focus,56,Color(tint,0.12))
			draw_circle(focus,48,tint,false,4,true)
			draw_string(font,focus+Vector2(-48,21),address[letter],HORIZONTAL_ALIGNMENT_CENTER,96,62,Color(tint,lens))
		var stamp: float = smoothstep(0.74,0.92,t)
		if stamp>0:
			var p: Vector2 = c+Vector2(208,101-260*(1-stamp))
			var rect: Rect2 = Rect2(p-Vector2(127,31),Vector2(254,62))
			_plate(rect,GOLD,PAPER,6)
			draw_rect(rect.grow(-6),NAVY,false,3)
			draw_string(FONT,p+Vector2(-118,11),"MISMATCH",HORIZONTAL_ALIGNMENT_CENTER,236,32,NAVY)

	func _expose_host(c: Vector2,t: float) -> void:
		var travel: float = smoothstep(0.04,0.87,t)
		var split: float = smoothstep(0.84,1.16,t)
		var box: Rect2 = Rect2(c-Vector2(360,72),Vector2(720,144))
		_plate(box,NAVY,CYAN,20)
		_text("LOGIN HOST",c-Vector2(0,111),30,CYAN)
		draw_string(ThemeDB.fallback_font,c+Vector2(-350,16),str(source.DESTINATION).get_slice("/",2),HORIZONTAL_ALIGNMENT_CENTER,700,44,GOLD)
		if split<1.0:
			for side: float in [-1.0,1.0]:
				var edge: Vector2 = c+Vector2(380*side,0)
				var p: Vector2 = c+Vector2(side*380*(1-travel),0)
				var cover: Rect2 = Rect2(c+Vector2(-180+side*(180+740*split),-73),Vector2(360,146))
				draw_rect(cover,Color("102040",1-split))
				draw_rect(cover,Color(CYAN,1-split),false,2)
				draw_line(edge,p,Color(CYAN,1-split),6,true)
				draw_circle(p,23,Color(CYAN,0.25*(1-split)))
				draw_circle(p,10,Color(PAPER,1-split))
		else:
			_brackets(box.grow(12),22,GOLD,4)
		if travel<0.96: _text("?",c,55,PAPER)
		if split>0: _text("DISPLAYED   /   "+str(source.DISPLAY_URL).get_slice("/",2),c+Vector2(0,119),29,Color(PAPER,split))

	func _lock_times(c: Vector2,t: float) -> void:
		var lock: float = smoothstep(0.06,0.84,t)
		var link: float = smoothstep(0.72,1.10,t)
		var earlier: String = source.TIMELINE[0].time.left(5)
		var later: String = source.TIMELINE[3].time.left(5)
		for i: int in 2:
			var side: float = i*2-1
			var dial: Vector2 = c+Vector2(side*273,-14)
			draw_circle(dial,111,NAVY)
			draw_circle(dial,110,CYAN,false,3,true)
			for j: int in 36:
				var dir: Vector2 = Vector2.UP.rotated(j*TAU/36+side*(1-lock)*TAU)
				draw_line(dial+dir*101,dial+dir*(83 if j%3==0 else 95),CYAN,3)
			var hand: Vector2 = Vector2.UP.rotated(side*(1-lock)*TAU)
			draw_circle(dial+hand*110,9,GOLD)
			_text(earlier if i==0 else later,dial,42,PAPER)
			_text("SURVEY REPLY" if i==0 else "PRIZE EMAIL",dial+Vector2(0,146),28,CYAN)
			var pin: Vector2 = dial-Vector2(side*111,0)
			if link>0:
				_beam(pin,pin-Vector2(side*162*link,0),GOLD)
				_beam(pin-Vector2(0,24*link),pin+Vector2(0,24*link),GOLD)
		if link>0.45:
			var pos: Vector2 = c-Vector2(0,14)
			_plate(Rect2(pos-Vector2(97,40),Vector2(194,80)),NAVY,GOLD,12)
			_text("2 MIN",pos,39,GOLD)

	func _mail(c: Vector2,t: float) -> void:
		var pop: float = smoothstep(0.05,0.4,t)
		var snap: float = smoothstep(0.36,0.95,t)
		var half: Vector2 = Vector2(126,75)*(0.55+pop*0.45-snap*0.33)
		var center: Vector2 = c + Vector2(0,(1-pop)*80+snap*25)
		var env: Rect2 = Rect2(center-half,half*2)
		var flap: Vector2 = center+Vector2(0,half.y*lerpf(0.35,-1.94,smoothstep(0.28,0.54,t)))
		_plate(env,NAVY,CYAN,6)
		for side: float in [-1.0,1.0]:
			_beam(center+Vector2(side*half.x,-half.y),flap,CYAN)
			draw_line(center+Vector2(side*half.x,half.y),center+Vector2(0,-half.y*0.32),CYAN,2,true)
		if snap <= 0: return
		var sheet: Rect2 = Rect2(center-Vector2(half.x*0.77,half.y+snap*59),Vector2(half.x*1.54,half.y+snap*59))
		draw_rect(sheet,PAPER)
		for i: int in 3:
			var line_start: Vector2 = sheet.position+Vector2(13,14+16*i)
			draw_line(line_start,line_start+Vector2(sheet.size.x-26-i*10,0),NAVY,5)
		var fold: PackedVector2Array = [env.position,center+Vector2(0,half.y*0.40),Vector2(env.end.x,env.position.y)]
		draw_colored_polygon(PackedVector2Array([fold[0],fold[1],fold[2],env.end,Vector2(env.position.x,env.end.y)]),NAVY)
		draw_polyline(fold,CYAN,3,true)
		draw_rect(env,CYAN,false,2)
		for i: int in 14:
			var ray: Vector2 = Vector2.from_angle(i*TAU/14)
			draw_line(c+ray*210*snap,c+ray*290*snap,Color(GOLD,1-snap),3)
		var link: float = smoothstep(0.76,1.23,t)
		for side: float in [-1.0,1.0]:
			var pos: Vector2 = c+Vector2(side*296*snap,side*42*snap-76*sin(snap*PI))
			var origin: Vector2 = center+Vector2(half.x*side,0)
			var pin: Vector2 = pos-Vector2(side*115,0)
			if link>0:
				_beam(origin,origin.lerp(pin,link),GOLD)
				draw_circle(origin.lerp(pin,link),6,PAPER)
			_plate(Rect2(pos-Vector2(115,37),Vector2(230,74)),NAVY,GOLD,12)
			_text("FREE PASS" if side<0 else "60 SECONDS",pos,30,PAPER)

	func _scanner(c: Vector2,t: float) -> void:
		var aligned: float = smoothstep(0.05,0.65,t)
		for side: float in [-1.0,1.0]:
			var pos: Vector2 = c+Vector2(side*(189+430*(1-aligned)),side*85*(1-aligned))
			var panel: Rect2 = Rect2(pos-Vector2(163,98),Vector2(326,196))
			_plate(panel,NAVY,CYAN,16)
			_text("[ CLUB ]",pos-Vector2(54,53),31,PAPER)
			for i: int in 4:
				var a: Vector2 = pos+Vector2(-134,-10+i*23)
				draw_line(a,a+Vector2([246,194,256,131][i],0),Color(CYAN,0.50),9)
		var scan: float = smoothstep(0.47,1.62,t)
		var lens: Vector2 = c+Vector2(lerpf(-288,202,scan),-10-28*sin(PI*scan))
		_beam(lens+Vector2(54,54),lens+Vector2(116,116),GOLD)
		draw_circle(lens,82,Color(GOLD,0.18))
		draw_circle(lens,74,Color("050B18"))
		draw_circle(lens,72,GOLD,false,5,true)
		draw_circle(lens,61,Color(GOLD,0.35),false,2,true)
		draw_string(ThemeDB.fallback_font,lens+Vector2(-56,23),"@",HORIZONTAL_ALIGNMENT_CENTER,112,74,PAPER)

	func _circuit(c: Vector2,t: float) -> void:
		var points: PackedVector2Array = [c+Vector2(-410,58),c+Vector2(-255,58),c+Vector2(-255,-65),c+Vector2(-55,-65),c+Vector2(-55,58),c+Vector2(137,58),c+Vector2(137,-65),c+Vector2(350,-65)]
		var progress: float = smoothstep(0.16,1.52,t)*7
		for i: int in 7:
			var a: Vector2 = points[i]
			var b: Vector2 = points[i+1]
			draw_line(a,b,Color("284969"),9,true)
			if progress>i: _beam(a,a.lerp(b,minf(1,progress-i)),CYAN)
		for i: int in range(1,7):
			var p: Vector2 = points[i]
			var turn: float = (1-smoothstep(i-1.0,i,progress))*PI*0.5
			draw_circle(p,35,NAVY)
			draw_circle(p,32,CYAN if progress>=i else Color("48718F"),false,3,true)
			for j: int in [-1,1]:
				draw_line(p,p+p.direction_to(points[i+j]).rotated(turn)*34,CYAN,5,true)
		var segment: int = mini(6,int(progress))
		var pulse: Vector2 = points[segment].lerp(points[segment+1],progress-segment)
		draw_circle(pulse,20,Color(CYAN,0.25))
		draw_circle(pulse,9,PAPER)
		var end: Vector2 = points[7]
		draw_circle(end,48,NAVY)
		draw_circle(end,46,GOLD,false,4,true)
		_text("?",end,54,GOLD)
		if progress>=7: draw_circle(end,46+100*(t-1.52),Color(GOLD,1-smoothstep(1.52,2.08,t)),false,3,true)

	func _rewind(c: Vector2,t: float) -> void:
		var dial: Vector2 = c-Vector2(174,0)
		var rewind: float = smoothstep(0.07,1.60,t)
		draw_circle(dial,139,NAVY)
		draw_circle(dial,136,Color("305376"),false,3,true)
		draw_arc(dial,135,-PI/2-rewind*5.2,-PI/2,96,CYAN,5,true)
		for i: int in 60:
			var dir: Vector2 = Vector2.UP.rotated(i*TAU/60)
			draw_line(dial+dir*125,dial+dir*(103 if i%5==0 else 117),PAPER if i%5==0 else CYAN,3)
		_beam(dial,dial+Vector2.UP.rotated(-rewind*TAU*1.6)*95,GOLD)
		_beam(dial,dial+Vector2.UP.rotated(-1.2-rewind)*59,PAPER)
		draw_circle(dial,9,GOLD)
		draw_line(c+Vector2(30,-118),c+Vector2(30,118),CYAN,3)
		for i: int in 3:
			var slide: float = smoothstep(0.22+i*0.27,0.67+i*0.27,t)
			var pin: Vector2 = c+Vector2(30,88-88*i)
			var p: Vector2 = pin+Vector2(190+640*(1-slide),0)
			draw_circle(pin,8,GOLD if slide>=1 else NAVY)
			_plate(Rect2(p-Vector2(154,32),Vector2(308,64)),NAVY,CYAN,10)
			_text(["PRIZE EMAIL","CHAT LOG","INBOX"][i],p,30,PAPER)

class ChapterCelebration extends InvestigationReveal:
	var star_mode: bool = false
	var assist_status: String = "unknown"
	var award: int = 0
	var balance: int = 0
	var replaying: bool = false
	var action_space: float = 130.0
	var shown_award: int = 0
	var shown_balance: int = 0

	func _readable(pixels: float, minimum: float = 14.0) -> int:
		var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
		return ceili(maxf(pixels, minimum / physical))

	func _draw() -> void:
		var unit: float = minf(size.x / 1000.0, (size.y - action_space) / 355.0)
		var center: Vector2 = Vector2(size.x * 0.5, 0)
		var ink: StyleBoxFlat = StyleBoxFlat.new()
		ink.bg_color = Color("050B18", 0.94)
		ink.border_color = Color("4FE0D4", 0.65)
		ink.set_border_width_all(2)
		ink.set_corner_radius_all(24)
		ink.shadow_color = Color("050B18", 0.65)
		ink.shadow_size = 18
		draw_style_box(ink, Rect2(Vector2.ZERO, size))
		if star_mode:
			shown_award = award
			shown_balance = balance
			return
		var alpha: float = smoothstep(0.0, 0.55, elapsed)
		var lift: float = 0.0 if gentle else (1.0 - smoothstep(0.0, 0.65, elapsed)) * 18 * unit
		_text(case_title + " / " + assist_status.to_upper(), center + Vector2(0, 36 * unit), _readable(20 * unit, 12), Color("8FF0E6", alpha))
		_text("CHAPTER COMPLETE", center + Vector2(0, 92 * unit + lift), _readable(64 * unit, 30), Color("F3ECD6", alpha))
		var seal_center: Vector2 = center + Vector2(0, 153 * unit)
		draw_circle(seal_center - Vector2(110 * unit, 0), 16 * unit, Color("153B37"))
		draw_polyline(PackedVector2Array([seal_center + Vector2(-118,-1) * unit, seal_center + Vector2(-112,5) * unit, seal_center + Vector2(-102,-7) * unit]), Color("4FE0D4"), 3 * unit, true)
		_text("EXHIBIT SEALED", seal_center + Vector2(18 * unit,0), _readable(28 * unit), Color("4FE0D4", alpha))
		var progress: float = 1.0 if gentle else smoothstep(0.75, 2.8, elapsed)
		shown_award = roundi(award * progress)
		shown_balance = balance - award + shown_award
		var reward: Rect2 = Rect2(center + Vector2(-190, 193) * unit, Vector2(380, 104) * unit)
		var reward_style: StyleBoxFlat = StyleBoxFlat.new()
		reward_style.bg_color = Color("153B37", 0.8)
		reward_style.border_color = Color("FFB648", 0.45)
		reward_style.set_border_width_all(1)
		reward_style.set_corner_radius_all(12)
		draw_style_box(reward_style, reward)
		_text("+%d" % shown_award, center + Vector2(0, 236 * unit), _readable(65 * unit, 34), Color("FFB648"))
		_text("CREDITS EARNED" if not replaying else "REPLAY / NO REWARD", center + Vector2(0, 278 * unit), _readable(19 * unit, 12), Color("F3ECD6"))
		_text("03", center + Vector2(-330, 225) * unit, _readable(46 * unit, 24), Color("8FF0E6"))
		_text("EVIDENCE BUNDLES", center + Vector2(-330, 265) * unit, _readable(17 * unit, 12), Color("F3ECD6"))
		_text(str(shown_balance), center + Vector2(330, 225) * unit, _readable(46 * unit, 24), Color("FFB648"))
		_text("WALLET BALANCE", center + Vector2(330, 265) * unit, _readable(17 * unit, 12), Color("F3ECD6"))
		var detail: String = "Replay complete. Your original rewards are unchanged." if replaying else "%d completion  +  %d clean-work bonus" % [100, maxi(0, award - 100)]
		_text(detail, center + Vector2(0, 331 * unit), _readable(22 * unit), Color("8FF0E6"))
		if not gentle and not replaying:
			for coin: int in 5:
				var flight: float = (elapsed - 0.8 - coin * 0.22) / 0.85
				if flight > 0.0 and flight < 1.0:
					var point: Vector2 = center + Vector2(lerpf(130, 330, flight), 205 - sin(flight * PI) * 54) * unit
					draw_circle(point, 9 * unit, Color("FFB648"))
					draw_circle(point, 5 * unit, Color("F3ECD6"), false, 1.5 * unit)
		if not gentle and elapsed < 5.5:
			for i: int in 40:
				var time: float = maxf(0.0, elapsed - 0.3 - (i % 5) * 0.06)
				var side: float = -1.0 if i % 2 == 0 else 1.0
				var origin: Vector2 = Vector2(size.x * 0.5 + side * (size.x * 0.34 + time * (20 + i % 7 * 11)), 25 + time * (22 + i % 9 * 8) + time * time * 8)
				var tint: Color = Color("FFB648") if i % 3 == 0 else Color("4FE0D4")
				tint.a = (1.0 - smoothstep(3.8, 5.5, elapsed)) * 0.8
				if Rect2(Vector2(8,8), size - Vector2(16,16)).has_point(origin):
					draw_set_transform(origin, time * side + i)
					draw_rect(Rect2(Vector2.ZERO, Vector2(5, 10) * maxf(unit, 0.7)), tint)
			draw_set_transform(Vector2.ZERO)

func _ready() -> void:
	add_child(_voice)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fallback: ColorRect = ColorRect.new()
	fallback.color = Color("173058")
	fallback.mouse_filter = MOUSE_FILTER_IGNORE
	fallback.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(fallback)
	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_bg)
	_setup_thought_focus()
	_caption_black = ColorRect.new()
	_caption_black.color = Color.BLACK
	_caption_black.mouse_filter = MOUSE_FILTER_IGNORE
	_caption_black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_caption_black.hide()
	add_child(_caption_black)
	var safe: SafeAreaContainer = SafeAreaContainer.new()
	safe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	safe.extra_margin = 14
	add_child(safe)
	_area = Control.new()
	safe.add_child(_area)
	_cast_stage = Control.new()
	_cast_stage.mouse_filter = MOUSE_FILTER_IGNORE
	_cast_stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_area.add_child(_cast_stage)
	for person: String in ["john", "eric", "jobert", "amani", "liza", "sir rham", "mika"]:
		var actor: TextureRect = TextureRect.new()
		actor.name = person.capitalize()
		actor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		actor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		actor.mouse_filter = MOUSE_FILTER_IGNORE
		_cast_stage.add_child(actor)
		_cast[person] = actor
		if person != "john":
			actor.material = _cast_focus
			actor.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait = _cast["john"]
	_phone = Phone.new()
	_area.add_child(_phone)
	_phone.evidence_changed.connect(_evidence_changed)
	_phone.thought_requested.connect(_thought)
	_phone.phase_finished.connect(_phase_finished)
	_phone.chat_speaker_changed.connect(_chat_focus)
	_phone.view_changed.connect(_phone_view_changed)
	_phone.story_art_changed.connect(_story_art_changed)
	_journal = UI.panel(_area, Color("0A1730", 0.92))
	var journal_style: StyleBoxFlat = UI.box(Color("0A1730", 0.90), Color("173058"), 20)
	journal_style.set_corner_radius_all(18)
	journal_style.border_width_left = 4
	journal_style.border_color = Color("4FE0D4", 0.65)
	_journal.add_theme_stylebox_override("panel", journal_style)
	_journal_body = UI.scroll_column(_journal)
	_app_shortcuts = HBoxContainer.new()
	_app_shortcuts.add_theme_constant_override("separation", 12)
	_area.add_child(_app_shortcuts)
	_app_shortcuts.add_child(_button("MAIL", func() -> void: _phone._open_mail()))
	_app_shortcuts.add_child(_button("NOTEPAD", func() -> void: _phone._open_notes()))
	_app_shortcuts.add_child(_button("CAPTURE", func() -> void: _phone.take_photo()))
	_app_shortcuts.add_child(_button("INBOX", func() -> void: _phone._inbox()))
	_dialogue = UI.panel(_area, Color("050B18", 0.82))
	var box: StyleBoxFlat = UI.box(Color("050B18", 0.86), Color("173058"), 24)
	box.set_corner_radius_all(22)
	_dialogue.add_theme_stylebox_override("panel", box)
	var dialogue_body: VBoxContainer = UI.column(_dialogue, 10)
	_speaker = UI.label("John", 24, Color("4FE0D4"))
	_speaker.add_theme_color_override("font_color", Color("101623"))
	var speaker_style: StyleBoxFlat = UI.box(Color("4FE0D4"), Color("4FE0D4"), 8)
	speaker_style.set_corner_radius_all(10)
	_speaker.add_theme_stylebox_override("normal", speaker_style)
	_speaker.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_speaker.autowrap_mode = TextServer.AUTOWRAP_OFF
	dialogue_body.add_child(_speaker)
	var row: HBoxContainer = HBoxContainer.new()
	dialogue_body.add_child(row)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	_line = RichTextLabel.new()
	_line.add_theme_font_override("normal_font", UI.FONT)
	_line.add_theme_color_override("default_color", Color("F3ECD6"))
	_line.size_flags_horizontal = SIZE_EXPAND_FILL
	_line.size_flags_vertical = SIZE_EXPAND_FILL
	_line.add_theme_constant_override("line_separation", 6)
	row.add_child(_line)
	_advance_button = _button("›", _advance)
	_advance_button.size_flags_vertical = SIZE_SHRINK_END
	_advance_button.tooltip_text = "Reveal this sentence / next sentence"
	_advance_button.accessibility_name = "Continue dialogue"
	row.add_child(_advance_button)
	_memory_overlay = ColorRect.new()
	_memory_overlay.name = "FlashbackGray"
	_memory_overlay.mouse_filter = MOUSE_FILTER_STOP
	var memory_shader: Shader = Shader.new()
	memory_shader.code = """shader_type canvas_item;
		uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
		void fragment() {
			vec3 source = texture(scene, SCREEN_UV).rgb;
			float gray = dot(source, vec3(0.299, 0.587, 0.114));
			COLOR = vec4(vec3(gray * 0.42 + 0.06), 1.0);
		}"""
	var memory_material: ShaderMaterial = ShaderMaterial.new()
	memory_material.shader = memory_shader
	_memory_overlay.material = memory_material
	_memory_overlay.hide()
	_area.add_child(_memory_overlay)
	_caption = UI.label("", 44, Color("F3ECD6"))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.hide()
	_area.add_child(_caption)
	_caption_next = _button("›", _advance)
	_caption_next.accessibility_name = "Continue to John's arrival"
	_caption_next.hide()
	_area.add_child(_caption_next)
	_header = HBoxContainer.new()
	_results = ChapterCelebration.new()
	_results.name = "ChapterCelebration"
	_results.mouse_filter = MOUSE_FILTER_IGNORE
	_results.hide()
	_area.add_child(_results)
	_result_actions = HBoxContainer.new()
	_result_actions.add_theme_constant_override("separation", 16)
	_results.add_child(_result_actions)
	var next_chapter: Button = _button("NEXT CHAPTER", _next_chapter)
	next_chapter.name = "NextChapter"
	next_chapter.disabled = true
	next_chapter.tooltip_text = "Continue to the next available chapter."
	next_chapter.add_theme_color_override("font_disabled_color", Color("F3ECD6", 0.65))
	var unavailable: StyleBoxFlat = UI.box(Color("173058", 0.7), Color("173058"), 10)
	unavailable.set_corner_radius_all(16)
	next_chapter.add_theme_stylebox_override("disabled", unavailable)
	_result_actions.add_child(next_chapter)
	var upgrades: Button = _button("PERKS", _open_upgrades)
	upgrades.name = "Upgrades"
	var primary: StyleBoxFlat = UI.box(Color("2E6BFF"), Color("8FF0E6"), 10)
	primary.set_corner_radius_all(16)
	upgrades.add_theme_stylebox_override("normal", primary)
	_result_actions.add_child(upgrades)
	_result_secondary = HBoxContainer.new()
	_result_secondary.add_theme_constant_override("separation", 12)
	_results.add_child(_result_secondary)
	_result_secondary.add_child(_button("MODULES", _leave))
	_result_secondary.add_child(_button("REPLAY", _replay))
	_result_audio = AudioStreamPlayer.new()
	_result_audio.bus = &"Master"
	_result_audio.stream = load("res://assets/audio/bgm/chapter_complete.wav") as AudioStreamWAV
	add_child(_result_audio)
	_result_audio.finished.connect(func() -> void: AudioManager.set_story_duck(self, 1.0))
	_reveal = PuzzleReveal.new()
	_reveal.name = "InvestigationReveal"
	_reveal.mouse_filter = MOUSE_FILTER_IGNORE
	_reveal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_reveal.hide()
	_area.add_child(_reveal)
	_skip_intro = _button("Skip", _finish_investigation_reveal)
	_skip_intro.accessibility_name = "Skip puzzle opening"
	_skip_intro.hide()
	_reveal.add_child(_skip_intro)
	_header.add_theme_constant_override("separation", 14)
	_area.add_child(_header)
	_header.add_child(_button("BACK", _leave))
	_heading = UI.label("CHAPTER 1 / THE SURVEY", 22, Color("F3ECD6"))
	_heading.add_theme_color_override("font_outline_color", Color("050B18"))
	_heading.add_theme_constant_override("outline_size", 4)
	_heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header.add_child(_heading)
	_perk_button = _button("PERKS", _open_perks)
	_header.add_child(_perk_button)
	_header.add_child(_button("MENU", _toggle_menu))
	_menu_backdrop = ColorRect.new()
	_menu_backdrop.color = Color("050B18", 0.40)
	_menu_backdrop.mouse_filter = MOUSE_FILTER_STOP
	_menu_backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_area.add_child(_menu_backdrop)
	_menu_backdrop.hide()
	_menu = UI.panel(_area, Color("050B18"))
	_menu.add_theme_stylebox_override("panel", UI.pause_panel())
	_menu_body = UI.column(_menu, 12)
	_menu_title = UI.label("PAUSED", 26, Color("8FF0E6"))
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_body.add_child(_menu_title)
	_menu_body.add_child(_menu_button("Resume", _toggle_menu))
	_menu_body.add_child(_menu_button("Settings", _settings))
	_menu_body.add_child(_menu_button("Save & return", _leave))
	_menu.hide()
	_perk_panel = UI.panel(_area)
	_perk_panel.hide()
	_perk_body = UI.scroll_column(_perk_panel)
	_area.resized.connect(_layout)
	AssetManager.sync_finished.connect(_art_ready)
	SettingsService.settings_changed.connect(_settings_changed)
	AuthService.session_changed.connect(_session_changed)
	PlayerManager.progress_changed.connect(_refresh_reward_receipt)

func _menu_button(caption: String, callback: Callable) -> Button:
	var button: Button = _button(caption, callback)
	UI.style_pause_button(button,caption == "Resume")
	return button

func _button(caption: String, callback: Callable) -> Button:
	var button: Button = UI.button(caption, callback)
	var style: StyleBoxFlat = UI.box(Color("0A1730",0.95), Color("4FE0D4"), 12)
	style.set_corner_radius_all(22)
	button.add_theme_stylebox_override("normal", style)
	var hover: StyleBoxFlat = style.duplicate() as StyleBoxFlat
	hover.bg_color = Color("153B37")
	var pressed: StyleBoxFlat = style.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("2E6BFF")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_hover_color", Color("F3ECD6"))
	button.add_theme_color_override("font_pressed_color", Color("F3ECD6"))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button

func on_enter(args: Dictionary) -> void:
	_from_inbox = bool(args.get("from_inbox", false))
	_resume_reveal = false
	_played_opening = false
	_resume_guide = false
	_celebrate_pending = false
	_testing = bool(args.get("test", false))
	_owner = AuthService.participant_code()
	_signed_owner = AuthService.is_signed_in()
	replay = bool(args.get("replay", false))
	var chapter_id: String = str(args.get("chapter_id", "mod_01_ch_01"))
	Chapter = PlayerManager.story_definition(chapter_id)
	if Chapter == null or not PlayerManager.story_unlocked(chapter_id):
		_active = false
		hide()
		return
	var phone_script: GDScript = {2:preload("res://src/gameplay/decision/advisor_phone.gd"), 3:preload("res://src/gameplay/decision/payout_phone.gd"), 4:preload("res://src/gameplay/decision/prize_phone.gd")}.get(Chapter.NUMBER, Phone)
	if Chapter.get("PHONE_PATH") is String:
		phone_script = load(str(Chapter.get("PHONE_PATH"))) as GDScript
	if _phone.get_script() != phone_script:
		_phone.stop()
		_area.remove_child(_phone)
		_phone.queue_free()
		_phone = phone_script.new()
		_area.add_child(_phone)
		_area.move_child(_phone, _journal.get_index())
		_phone.evidence_changed.connect(_evidence_changed)
		_phone.thought_requested.connect(_thought)
		_phone.phase_finished.connect(_phase_finished)
		_phone.chat_speaker_changed.connect(_chat_focus)
		_phone.view_changed.connect(_phone_view_changed)
		_phone.story_art_changed.connect(_story_art_changed)
	_phone.reset_introduction()
	state = PlayerManager.begin_story_attempt(chapter_id, replay, not _testing)
	if state.is_empty():
		_active = false
		hide()
		return
	_active = true
	_paused = false
	_menu.hide()
	_menu_backdrop.hide()
	_perk_panel.hide()
	show()
	_render()

func _render() -> void:
	_seq += 1
	_thought_override = false
	_story_art_override = ""
	_stop_tweens()
	_results.hide()
	_caption_black.hide()
	_caption_black.modulate.a = 1.0
	_caption.hide()
	_caption_next.hide()
	_heading.modulate.a = 1.0
	_perk_button.visible = str(state.get("phase", "day")) != "done" and not (state.get("perk_run", {}).get("loadout", []) as Array).is_empty()
	UI.clear(_journal_body)
	_guide_button = null
	_hint_button = null
	if is_instance_valid(_report):
		_report.get_parent().remove_child(_report)
		_report.queue_free()
	_report = null
	_seal = null
	_phone.stop()
	_phone.hide()
	_chat_started = false
	_chat_cue = -1.0
	_poses = {"john":0, "eric":0, "jobert":0, "amani":0, "liza":0, "sir rham":0, "mika":0}
	if state["phase"] == "day":
		for index: int in range(int(state["beat"]) + 1):
			var previous: Dictionary = Chapter.STORY[index]
			_poses[_actor_id(str(previous["who"]))] = int(previous.get("face", 0))
	_journal.hide()
	_portrait.show()
	_dialogue.show()
	_sending = false
	_speaker.text = ("Stephanie" if _protagonist() == "liza" else _protagonist().capitalize()) + " · Thinking"
	var phase: String = str(state["phase"])
	_app_shortcuts.visible = phase in ["notes", "capture"]
	for index: int in _app_shortcuts.get_child_count():
		(_app_shortcuts.get_child(index) as Control).visible = (index < 2 and phase == "notes") or (index >= 2 and phase == "capture")
	var night: bool = phase != "day" or Chapter.STORY[int(state["beat"])].get("time", "day") == "night"
	_heading.text = "CHAPTER %d / " % Chapter.NUMBER + ("NIGHT" if night else "DAY") + (" / REPLAY" if replay else "")
	if Chapter.get("MORNING") == true:
		_heading.text = "CHAPTER %d / " % Chapter.NUMBER + ("INVESTIGATION" if Chapter.TASKS.has(phase) or phase == "seal" else "MORNING") + (" / REPLAY" if replay else "")
	if Chapter.get("DAY_LABEL") is String:
		var chapter_module: int = int(str(Chapter.ID).get_slice("_", 1))
		var day_label: String = str(Chapter.get("DAY_LABEL")) if phase == "day" else "INVESTIGATION"
		_heading.text = "MODULE %d / CHAPTER %d / %s" % [chapter_module, Chapter.NUMBER, day_label] + (" / REPLAY" if replay else "")
	if phase == "done": _heading.text = ""
	if phase == "day":
		var beat: Dictionary = Chapter.STORY[int(state["beat"])]
		_speaker.text = str(beat["who"])
		_set_line((str(beat["caption"]) + " " if beat.has("caption") else "") + str(beat["line"]), str(beat.get("voice", "")))
		if bool(beat.get("mail", false)) and not _is_caption_sentence():
			_phone.configure_chapter("read", state)
		elif beat.has("call") and not _is_caption_sentence():
			_phone.configure_chapter("call", state)
	elif Chapter.TASKS.has(phase):
		_portrait.hide()
		_journal.show()
		_journal.tooltip_text = str(Chapter.TASKS[phase].tip)
		var progress_row: HBoxContainer = HBoxContainer.new()
		_journal_body.add_child(progress_row)
		if Chapter.ID == "mod_01_ch_02":
			var live_star: UI.ObjectiveStar = UI.ObjectiveStar.new()
			live_star.name = "LiveObjectiveStar"
			live_star.custom_minimum_size = Vector2(28,28) / maxf(0.25,get_viewport().get_final_transform().get_scale().y)
			live_star.size_flags_vertical = SIZE_SHRINK_CENTER
			live_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			progress_row.add_child(live_star)
		var task_text: VBoxContainer = UI.column(progress_row, 4)
		task_text.size_flags_horizontal = SIZE_EXPAND_FILL
		var task_title: Label = UI.label(str(Chapter.TASKS[phase].title), 24, Color("4FE0D4"))
		task_title.set_meta("task_title", true)
		task_text.add_child(task_title)
		var summary: Label = UI.label(_evidence_summary(), 22, Color("F3ECD6"))
		summary.name = "EvidenceSummary"
		summary.size_flags_horizontal = SIZE_EXPAND_FILL
		task_text.add_child(summary)
		if Chapter.ID == "mod_01_ch_02":
			var goal: Label = UI.label(str(Chapter.STAR_GOALS[phase]).get_slice(" / ",1),20,Color("8FF0E6"))
			goal.name = "LiveStarGoal"
			task_text.add_child(goal)
		if Chapter.ID in ["mod_01_ch_01","mod_01_ch_02","mod_01_ch_03","mod_01_ch_04"] and phase in ["highlight","compare","expand","case_note"]:
			_guide_button = _button("Guide", _toggle_puzzle_guide)
			_guide_button.autowrap_mode = TextServer.AUTOWRAP_OFF
			progress_row.add_child(_guide_button)
		_hint_button = _button("Hint", _hint)
		_hint_button.autowrap_mode = TextServer.AUTOWRAP_OFF
		progress_row.add_child(_hint_button)
		if Chapter.get("SIDE_PHONE") == true:
			var steps: HBoxContainer = HBoxContainer.new()
			steps.name = "DeliverySteps"
			_journal_body.add_child(steps)
			for task: String in Chapter.TASKS:
				var label: Label = UI.label(str(Chapter.TASKS[task].title).get_slice(" / ",0) + " " + {"reveal":"Inspect","expand":"Expand","verify":"Compare"}.get(task,task),20)
				label.size_flags_horizontal = SIZE_EXPAND_FILL
				label.set_meta("delivery_step",str(Chapter.TASKS[task].field))
				steps.add_child(label)
		_phone.configure_chapter(phase, state)
		_update_delivery_steps()
		_update_live_star()
		_set_line(str(Chapter.TASKS[phase].line), str(Chapter.TASKS[phase].get("voice", "")))
	elif phase == "seal":
		if Chapter.has_method("report_definition"):
			_build_report()
			_cast_stage.hide()
			_layout()
			_layout.call_deferred()
			_apply_pause()
			return
		_journal.show()
		_journal_body.add_child(UI.label("EXHIBIT %02d / %s" % [Chapter.NUMBER, Chapter.TITLE.to_upper()], 28, Color("4FE0D4")))
		_journal_body.add_child(UI.label(Chapter.EVIDENCE, 24))
		for id: String in Chapter.suspicious_ids():
			_journal_body.add_child(_button("REVIEW / " + str(Chapter.message(id)["subject"]), _review_capture.bind(id)))
		_seal = Practice.SealArt.new()
		_journal_body.add_child(_seal)
		_journal_body.add_child(_button("SEAL EXHIBIT", _seal_exhibit))
		_set_line(Chapter.SEAL_LINE, str(Chapter.SEAL_VOICE) if Chapter.get("SEAL_VOICE") is String else "")
	elif phase == "sleep":
		_set_line(Chapter.SLEEP_LINE, str(Chapter.SLEEP_VOICE) if Chapter.get("SLEEP_VOICE") is String else "")
	elif phase == "closing":
		_set_line(Chapter.END_CAPTION, str(Chapter.get("END_VOICE")) if Chapter.get("END_VOICE") is String else "")
	else:
		_show_results()
	_load_art()
	_layout()
	# Wrapped caption minimum height settles after its first width assignment.
	_layout.call_deferred()
	if not SettingsService.reduced_motion:
		_motion = create_tween().set_parallel(true)
		_motion.finished.connect(func() -> void: _motion = null)
		for control: Control in [_dialogue, _journal, _phone]:
			control.modulate.a = 0.0
			_motion.tween_property(control, "modulate:a", 1.0, 0.22)
	else:
		for control: Control in [_dialogue, _journal, _phone]: control.modulate.a = 1.0
	_apply_pause()

func _review_capture(id: String) -> void:
	if not _can_act() or _sending or not state["captures"].has(id): return
	var panel: PanelContainer = _journal_body.get_node_or_null("CaptureReview") as PanelContainer
	if panel != null:
		_journal_body.remove_child(panel)
		panel.queue_free()
	panel = UI.panel(_journal_body, Color("F3ECD6"))
	panel.name = "CaptureReview"
	var contents: VBoxContainer = UI.column(panel, 8)
	var entry: Dictionary = Chapter.message(id)
	contents.add_child(UI.label("SAVED CAPTURE / " + str(entry["address"]), 24, Color("101623")))
	var texture: Texture2D = _phone._previews.get(id)
	if texture != null:
		var photo: TextureRect = TextureRect.new()
		photo.texture = texture
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.custom_minimum_size.y = 250
		contents.add_child(photo)
	else:
		contents.add_child(UI.label(str(entry["subject"]) + "\n\n" + str(entry["phrase"]), 24, Color("101623")))
	_layout()
	(_journal_body.get_parent() as ScrollContainer).ensure_control_visible.call_deferred(panel)

func _show_results() -> void:
	_results.star_mode = Chapter.ID in PlayerManager.StoryRewards.IDS
	if is_instance_valid(_star_result_scroll):
		_results.remove_child(_star_result_scroll)
		_star_result_scroll.queue_free()
		_star_result_scroll = null
	_results.case_title = "CASE %02d / %s" % [Chapter.NUMBER, Chapter.TITLE.to_upper()]
	var next_button: Button = _result_actions.get_child(0) as Button
	next_button.text = "NEXT CHAPTER"
	var next_definition: GDScript = PlayerManager.story_definition(_next_chapter_id())
	next_button.tooltip_text = "Continue to " + str(next_definition.TITLE) if next_definition != null else "Return to chapter selection."
	if next_definition == null:
		next_button.text = "CHAPTER SELECT"
	_journal.hide()
	_portrait.hide()
	_dialogue.hide()
	_heading.text = ""
	_results.award = 0 if replay else int(state["reward"])
	if _results.star_mode:
		_results.award = 0 # Confirmed/pending amounts are shown explicitly below.
		_build_star_results()
		next_button.add_theme_stylebox_override("normal", UI.box(Color("2E6BFF"), UI.TEAL, 12))
		(_result_actions.get_child(1) as Button).add_theme_stylebox_override("normal", UI.box(Color("0A1730"), UI.TEAL, 12))
	_results.balance = PlayerManager.credits
	_results.replaying = replay
	_results.assist_status = Perks.status(state.get("perk_run", {}), state.get("hint_used", false))
	_results.gentle = SettingsService.reduced_motion
	_results.accessibility_name = "Chapter complete. Three evidence bundles sealed. %d credits earned. Wallet balance %d." % [_results.award, _results.balance]
	_results.show()
	_results.elapsed = 6.0
	if _celebrate_pending:
		_celebrate_pending = false
		_results.elapsed = 0.0
		_result_tween = create_tween()
		_result_tween.finished.connect(func() -> void: _result_tween = null)
		_result_tween.tween_property(_results, "elapsed", 6.0, 6.0)
		if SettingsService.music_enabled and SettingsService.music_volume > 0 and SettingsService.master_volume > 0:
			_result_audio.volume_linear = SettingsService.music_volume / 100.0 * 0.65
			AudioManager.set_story_duck(self, 0.22)
			_result_audio.play()

func _refresh_reward_receipt() -> void:
	if not _active or state.get("phase", "") != "done" or _owner != AuthService.participant_code() or _signed_owner != AuthService.is_signed_in(): return
	var label: Label = find_child("StoryRewardSummary", true, false) as Label
	if is_instance_valid(label): label.text = PlayerManager.story_reward_summary(Chapter.ID)
	_results.balance = PlayerManager.credits
	_results.queue_redraw()

func _build_star_results() -> void:
	_star_result_scroll = ScrollContainer.new()
	_star_result_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_results.add_child(_star_result_scroll)
	var body: VBoxContainer = UI.column(_star_result_scroll, 6)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	body.add_child(UI.label("CHAPTER COMPLETE / YOUR OBJECTIVES", ceili(20 / physical), UI.TEAL))
	var reward_summary: Label = UI.label(PlayerManager.story_reward_summary(Chapter.ID), ceili(17 / physical), UI.GOLD)
	reward_summary.name = "StoryRewardSummary"
	body.add_child(reward_summary)
	var earned: Array[String] = PlayerManager.story_stars(Chapter.ID)
	for id: String in Chapter.STAR_IDS:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		body.add_child(row)
		var star: UI.ObjectiveStar = UI.ObjectiveStar.new()
		star.earned = id in earned
		star.custom_minimum_size = Vector2(32,32) / physical
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(star)
		var status: String = "EARNED" if id in earned else ("RETRY OBJECTIVE" if state.get("star_tracking", false) else "REPLAY TO ATTEMPT")
		var line: Label = UI.label(str(Chapter.STAR_GOALS[id]).get_slice(" / ", 0) + " — " + status, ceili(16 / physical), UI.TEXT if id in earned else UI.MUTED)
		line.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(line)

func _open_upgrades() -> void:
	if not _can_act() or state.get("phase") != "done": return
	await Router.push(&"upgrades")

func _evidence_summary() -> String:
	var task: Dictionary = Chapter.TASKS.get(str(state.phase), {"field":"captures","total":3})
	var result: String = "%d / %d collected" % [state[task.field].size(), int(task.total)]
	if Chapter.ID == "mod_01_ch_02" and Chapter.STAR_GOALS.has(str(state.phase)):
		var status: String = "STAR AVAILABLE" if not str(state.phase) in state.get("star_blocked",[]) else "RETRY FOR STAR"
		if status == "STAR AVAILABLE" and state[task.field].size() >= int(task.total): status = "STAR READY AT COMPLETION"
		result += " · " + status
	return result

func _update_live_star() -> void:
	var star: UI.ObjectiveStar = _journal_body.find_child("LiveObjectiveStar",true,false) as UI.ObjectiveStar
	if star == null: return
	var phase: String = str(state.phase)
	var task: Dictionary = Chapter.TASKS[phase]
	star.earned = phase not in state.get("star_blocked",[]) and state[task.field].size() >= int(task.total)
	star.modulate = Color("FF5C5C") if phase in state.get("star_blocked",[]) else Color.WHITE
	star.queue_redraw()

func _next_chapter_id() -> String:
	var explicit_next: Variant = Chapter.get("NEXT_CHAPTER")
	if explicit_next is String: return explicit_next
	return "mod_01_ch_%02d" % (Chapter.NUMBER + 1) if Chapter.NUMBER < 5 else ""

func _next_chapter() -> void:
	if not _can_act() or not state.get("completed", false): return
	var next_id: String = _next_chapter_id()
	if PlayerManager.story_definition(next_id) == null:
		Router.push(&"module_stages", {"module_index":int(Chapter.ID.get_slice("_", 1)) - 1,"chapters":true})
	elif PlayerManager.story_unlocked(next_id):
		Router.push(&"confrontation" if PlayerManager.story_definition(next_id).get("HEARING") == true else &"upgrades", {"deploy":true, "chapter_id":next_id, "replay":PlayerManager.chapter_progress.get(next_id, {}).get("completed", false)})

func _set_line(text: String, voice: String = "") -> void:
	_voice.clear_clip()
	_voice.telephone = state.get("phase") == "day" and Chapter.STORY[int(state.beat)].has("call") and str(Chapter.STORY[int(state.beat)].get("who","")).begins_with("Jobert")
	_voice_waiting_for_continue = false
	_voice.suspend_clip(not _can_act())
	_line_voice = voice
	_voice_page_times.clear()
	var timings: Variant = Chapter.get("VOICE_TIMINGS")
	if timings is Dictionary:
		for time: Variant in timings.get(voice.get_file(), []):
			_voice_page_times.append(float(time))
	# Presentation pages leave authored beat IDs (and existing saves) unchanged.
	_sentences.clear()
	_sentence = 0
	var boundary: RegEx = RegEx.new()
	boundary.compile("(?<=[.!?…])\\s+|\\n+")
	var start: int = 0
	for match_result: RegExMatch in boundary.search_all(text):
		var sentence: String = text.substr(start, match_result.get_start() - start).strip_edges()
		if not sentence.is_empty(): _sentences.append(sentence)
		start = match_result.get_end()
	var tail: String = text.substr(start).strip_edges()
	if not tail.is_empty(): _sentences.append(tail)
	if _sentences.is_empty(): _sentences.append("")
	# Without measured cuts, keep the complete spoken line visible together.
	# Silent opening captions still require Continue before narration begins.
	if not voice.is_empty() and _voice_page_times.is_empty():
		var caption_pages: int = 0
		if state.get("phase") == "day":
			var caption_text: String = str(Chapter.STORY[int(state.get("beat", 0))].get("caption", "")).strip_edges()
			if not caption_text.is_empty(): caption_pages = boundary.search_all(caption_text).size() + 1
		if caption_pages < _sentences.size():
			var spoken: String = " ".join(_sentences.slice(caption_pages))
			_sentences.resize(caption_pages)
			_sentences.append(spoken)
	_voice_page_offset = maxi(0, _sentences.size() - _voice_page_times.size())
	_show_sentence()

func _show_sentence() -> void:
	if _typing != null and _typing.is_valid(): _typing.kill()
	var text: String = _sentences[_sentence]
	var wait_for_action: bool = state.get("phase") == "day" and bool(Chapter.STORY[int(state.beat)].get("voice_after_action",false)) and (int(_phone.state.get("beat",-1)) != int(state.beat) or not _phone.phase_ready())
	if wait_for_action: text = "Send the login-page screenshot to Jobert."
	_flashback = Chapter.ID == "mod_01_ch_01" and _thought_override and text.begins_with("At the time, it felt like")
	_memory_overlay.visible = _flashback
	_line.text = text
	_line.scroll_to_line(0)
	_line.visible_characters = -1
	var was_caption: bool = _caption_black.visible
	var caption: bool = _is_caption_sentence()
	# Let the message open onto the chapter location under its first time caption.
	var opening: bool = _from_inbox and caption and state.phase == "day" and state.beat == 0
	_caption_black.color = Color("050B18", 0.60) if opening else Color.BLACK
	_caption_black.visible = caption
	_caption.visible = caption or _flashback
	_caption_next.visible = caption or _flashback
	_caption_next.accessibility_name = "Continue to the next scene" if _flashback and _phone.phase_ready() else "Return to inbox" if _flashback else "Continue"
	# Preserve the header spacer so Menu stays at the upper-right corner.
	_heading.modulate.a = 0.0 if caption else 1.0
	_dialogue.visible = not caption and not _flashback and not is_instance_valid(_phone.puzzle)
	if caption:
		# Opening time cards stay silent; an explicitly voiced ending starts here.
		if state.get("phase") == "closing" and not _line_voice.is_empty():
			_voice.play_clip(_line_voice)
			_line_voice = ""
		if state.get("phase") == "closing": _resume_voice_page()
		_speaker.text = ""
		_perk_button.hide()
		_cast_stage.hide()
		_caption.text = text
		_caption.modulate.a = 1.0 if opening else 0.0
		if not opening:
			_typing = create_tween()
			_typing.tween_property(_caption, "modulate:a", 1.0, 0.2 if SettingsService.reduced_motion else 0.65)
			_typing.finished.connect(func() -> void: _typing = null)
		_update_advance()
		_update_story_presentation()
		return
	if not _line_voice.is_empty() and not wait_for_action:
		_voice.play_clip(_line_voice)
		_line_voice = ""
	_resume_voice_page()
	if _flashback:
		_caption.text = text
		_caption.modulate.a = 1.0 if SettingsService.reduced_motion else 0.0
		if not SettingsService.reduced_motion:
			_typing = create_tween()
			_typing.tween_property(_caption,"modulate:a",1.0,0.4)
			_typing.finished.connect(func() -> void: _typing = null)
		_layout()
		_apply_pause()
		return
	_phone.set_locked(not _can_act() or _sending)
	if was_caption:
		_perk_button.visible = not (state.get("perk_run", {}).get("loadout", []) as Array).is_empty()
		_speaker.text = str(Chapter.STORY[int(state["beat"])]["who"])
		if state.phase == "day" and Chapter.STORY[int(state.beat)].get("mail", false): _phone.configure_chapter("read", state)
		_load_art()
	elif state.phase == "day" and (Chapter.STORY[int(state.beat)].has("sentence_faces") or Chapter.STORY[int(state.beat)].has("approach_art")):
		_load_art()
	if SettingsService.text_speed != "instant":
		_line.visible_characters = 0
		_typing = create_tween()
		_typing.tween_property(_line, "visible_characters", text.length(), text.length() / (32.0 * SettingsService.text_speed_multiplier()))
		_typing.finished.connect(func() -> void:
			_typing = null
			_update_advance())
	_update_advance()
	_update_story_presentation()

func _is_caption_sentence() -> bool:
	if state.get("phase") == "closing": return true
	if state.get("phase") != "day": return false
	var caption: String = str(Chapter.STORY[int(state.get("beat", 0))].get("caption", ""))
	if caption.is_empty(): return false
	var boundary: RegEx = RegEx.new()
	boundary.compile("(?<=[.!?…])\\s+|\\n+")
	return _sentence <= boundary.search_all(caption.strip_edges()).size()

func _update_advance() -> void:
	_caption_next.disabled = not _can_act() or _sending
	var typed: bool = _line.visible_characters < 0 or _line.visible_characters >= _line.text.length()
	var last: bool = _sentence >= _sentences.size() - 1
	_advance_button.text = "›" if typed else "…"
	_advance_button.disabled = not _can_act() or _sending
	if typed and last and (Chapter.TASKS.has(state.get("phase")) or state.get("phase") == "seal"):
		_advance_button.visible = false
	else:
		_advance_button.visible = true
	if typed and last and state.get("phase") == "day" and Chapter.STORY[int(state.beat)].get("mail", false):
		_advance_button.disabled = not _phone.phase_ready() or not _can_act()
	if typed and last and state.get("phase") == "sleep" and Chapter.get("EPILOGUE_PHONE") == true:
		if not _phone.visible:
			_phone.configure_chapter("epilogue",state)
			_layout.call_deferred()
		_advance_button.disabled = not _phone.phase_ready() or not _can_act()
	if typed and last and _is_chat_beat():
		_advance_button.disabled = true
		if not _chat_started and _chat_cue < 0.0 and _can_act():
			# Let the last sentence land, including with instant text enabled.
			_chat_cue = 0.85

func _process(delta: float) -> void:
	if _time_waiting and _can_present() and not _voice.pending_or_playing():
		_begin_time_card()
	if _time_waiting or _time_transition: return
	_sync_voice_page()
	if _chat_cue < 0.0 or not _can_act() or _voice.pending_or_playing(): return
	_chat_cue -= delta
	if _chat_cue <= 0.0:
		_chat_cue = -1.0
		_chat_started = true
		_open_chat(_seq)

func _sync_voice_page() -> void:
	if _voice_page_times.is_empty() or not _can_act() or not _voice.playing or _voice.stream_paused:
		return
	var position: float = _voice.get_playback_position()
	var next: int = _sentence - _voice_page_offset + 1
	if next > 0 and next < _voice_page_times.size() and position >= maxf(0.0, _voice_page_times[next] - .06):
		_voice_waiting_for_continue = true
		_voice.suspend_clip(true)
		_voice.seek_clip(_voice_page_times[next])
		if _approach_audio != null: _approach_audio.stream_paused = true

func _resume_voice_page() -> void:
	_voice_waiting_for_continue = false
	var page: int = _sentence - _voice_page_offset
	if page >= 0 and page < _voice_page_times.size(): _voice.seek_clip(_voice_page_times[page])
	_voice.suspend_clip(not _can_act())

func _is_chat_beat() -> bool:
	if state.get("phase") == "sleep" and Chapter.get("SLEEP_CHAT") is Array: return true
	return state.get("phase") == "day" and bool(Chapter.STORY[int(state.get("beat", 0))].get("chat", false))

func _open_chat(generation: int) -> void:
	if generation != _seq or not _active or not _is_chat_beat(): return
	_phone.configure_chapter("chat", state)
	_dialogue.hide()
	_chat_focus("John", 0)
	_layout()
	_apply_pause()

func _chat_focus(person: String, pose: int) -> void:
	_chat_speaker = _actor_id(person)
	_poses[_chat_speaker] = pose
	_load_art()

func _advance() -> void:
	if not _can_act() or _sending:
		return
	if _flashback:
		if not _phone.phase_ready():
			_set_line("%d of %d messages read — check the remaining messages in the inbox." % [(state.get("read",[]) as Array).size(),Chapter.MESSAGES.size()])
			_apply_pause()
			return
		# A completed inbox must advance through the normal saved-beat transition,
		# not restart the afternoon narration and require another round of taps.
		_flashback = false
		_memory_overlay.hide()
	if _line.visible_characters >= 0 and _line.visible_characters < _line.text.length():
		if _typing != null and _typing.is_valid(): _typing.kill()
		_line.visible_characters = -1
		_update_advance()
		return
	if _sentence < _sentences.size() - 1:
		_sentence += 1
		_show_sentence()
		return
	if state["phase"] == "day":
		if _is_chat_beat() and (not _chat_started or not _phone.visible or not _phone.phase_ready()): return
		if Chapter.STORY[int(state.beat)].get("mail", false) and not _phone.phase_ready(): return
		if Chapter.STORY[int(state.beat)].has("transition_after"):
			_time_waiting = true
			_sending = true
			_apply_pause()
			return
		if int(state["beat"]) < Chapter.STORY.size() - 1:
			state["beat"] = int(state["beat"]) + 1
		else:
			_start_investigation_reveal()
			return
	elif state["phase"] == "sleep":
		if Chapter.get("EPILOGUE_PHONE") == true and (not _phone.visible or not _phone.phase_ready()): return
		if _is_chat_beat() and (not _chat_started or not _phone.phase_ready()): return
		if not Chapter.END_CAPTION.is_empty(): state.phase = "closing"
		else:
			state["completed"] = true
			state = Chapter.clean(state)
			_celebrate_pending = true
	elif state.phase == "closing":
		state.completed = true
		state = Chapter.clean(state)
		_celebrate_pending = true
	else:
		return
	_save()
	_render()

func _begin_time_card() -> void:
	_time_waiting = false
	_time_transition = true
	_voice.clear_clip()
	if _motion != null and _motion.is_valid(): _motion.kill()
	_caption_black.modulate.a = 0.0
	_caption_black.show()
	_caption.text = str(Chapter.STORY[int(state.beat)].transition_after)
	_caption.modulate.a = 0.0
	_caption_next.hide()
	_motion = create_tween()
	_motion.tween_interval(0.25)
	_motion.tween_property(_caption_black,"modulate:a",1.0,0.05 if SettingsService.reduced_motion else 0.55)
	_motion.tween_callback(func() -> void:
		for control: Control in [_dialogue,_phone,_cast_stage,_app_shortcuts]: control.hide()
		_caption.show())
	_motion.tween_property(_caption,"modulate:a",1.0,0.05 if SettingsService.reduced_motion else 0.35)
	_motion.tween_interval(1.6)
	_motion.tween_property(_caption,"modulate:a",0.0,0.05 if SettingsService.reduced_motion else 0.4)
	_motion.tween_callback(_finish_time_card)
	_apply_pause()

func _finish_time_card() -> void:
	if not _can_present(): return
	state.beat = mini(int(state.beat)+1,Chapter.STORY.size()-1)
	_save()
	_render()
	# The next scene fades up beneath the same overlay, without a second transition owner.
	_sending = true
	_time_transition = true
	_voice.suspend_clip(true)
	_caption_black.modulate.a = 1.0
	_caption_black.show()
	if _motion != null and _motion.is_valid(): _motion.kill()
	for control: Control in [_dialogue,_phone,_journal]: control.modulate.a = 1.0
	_motion = create_tween()
	_motion.finished.connect(func() -> void: _motion = null)
	_motion.tween_property(_caption_black,"modulate:a",0.0,0.05 if SettingsService.reduced_motion else 0.5)
	_motion.tween_callback(func() -> void:
		_caption_black.hide()
		_caption_black.modulate.a = 1.0
		_time_transition = false
		_sending = false
		_apply_pause())
	_apply_pause()

func _evidence_changed(snapshot: Dictionary) -> void:
	if not _can_act(): return
	var phase: String = state.phase
	var collected: bool = false
	if is_instance_valid(_phone.puzzle) and not is_instance_valid(_phone.guide) and Puzzle.COLLECTIONS.has(phase):
		var task: Dictionary = Chapter.TASKS[phase]
		collected = state[task.field].size() < task.total and snapshot[task.field].size() == task.total
	# The screen records hints and the phone records mistakes. Keep both for this attempt.
	if snapshot.has("star_blocked"):
		if Chapter.ID in PlayerManager.StoryRewards.IDS:
			for objective: String in snapshot.star_blocked:
				PlayerManager.StoryRewards.block(state, Chapter.ID, objective)
		else:
			state.star_blocked = snapshot.star_blocked.duplicate()
	if snapshot.has("hotspot_order"): state.hotspot_order = snapshot.hotspot_order.duplicate()
	for field: String in ["read", "sorted", "flags", "domains", "captures", "mistakes"]:
		state[field] = snapshot[field]
	if Chapter.ID == "mod_01_ch_02":
		state.headers = snapshot.headers
		state.report_draft = snapshot.report_draft
		state.comparison_seen = snapshot.get("comparison_seen",[]).duplicate()
	if Chapter.ID == "mod_01_ch_03":
		for field: String in ["revealed","expanded","hotspots","reviewed"]: state[field] = snapshot[field]
	if Chapter.ID == "mod_01_ch_04":
		for field: String in ["timeline_order","timeline_checked","connections","wrong_pairs","notes","minutes_draft","event_draft","claimed"]: state[field] = snapshot[field]
	if Chapter.ID in ["mod_03_ch_01","mod_03_ch_03"]:
		for field: String in ["call_started","call_ended","call_received"]: state[field] = snapshot[field]
	if Chapter.ID == "mod_03_ch_03": state.alert_read = snapshot.alert_read
	var summary: Label = _journal_body.find_child("EvidenceSummary", true, false) as Label
	if summary != null: summary.text = _evidence_summary()
	_update_guide_button()
	_update_live_star()
	_update_delivery_steps()
	_save()
	_update_advance()
	if collected:
		# Let the phone finish any companion captures and John's inbox reaction before locking input.
		_celebrate_evidence.call_deferred(phase,_seq)

func _celebrate_evidence(phase: String, sequence: int) -> void:
	if not _active or sequence != _seq or state.phase != phase or _revealing: return
	if _phone.phase_ready(): _play_puzzle_reveal(phase,true)

func _update_delivery_steps() -> void:
	if Chapter.get("SIDE_PHONE") != true: return
	for node: Node in _journal_body.find_children("*","Label",true,false):
		if not node.has_meta("delivery_step"): continue
		var complete: bool = not (state.get(str(node.get_meta("delivery_step")),[]) as Array).is_empty()
		(node as Label).add_theme_color_override("font_color",Color("33D17A") if complete else Color("8FF0E6"))
		var base: String = (node as Label).text.trim_prefix("✓ ")
		(node as Label).text = ("✓ " if complete else "") + base
		(node as Label).accessibility_name = base + (", completed" if complete else ", not completed")

func _thought(text: String) -> void:
	if not _can_act(): return
	if (Chapter.NUMBER >= 2 or Chapter.get("FULL_WIDTH_INVESTIGATION") == true) and Chapter.TASKS.has(state.phase):
		_phone.show_feedback(text)
		return
	_speaker.text = ("Stephanie" if _protagonist() == "liza" else _protagonist().capitalize()) + " · Thinking"
	_thought_override = true
	var clip: String = ""
	if Chapter.ID == "mod_01_ch_01":
		clip = Chapter.FEEDBACK_VOICES.get(text, "")
		for entry: Dictionary in Chapter.MESSAGES:
			if entry.get("thought") == text:
				clip = str(entry.voice)
				break
	_set_line(text, clip)
	_update_story_presentation()

func _phase_finished() -> void:
	if not _can_act() or not _phone.phase_ready(): return
	if state.phase == "day" and bool(Chapter.STORY[int(state.beat)].get("voice_after_action",false)):
		_show_sentence()
		_layout()
	if state.phase == "sleep" and (_is_chat_beat() or Chapter.get("EPILOGUE_PHONE") == true):
		_advance()
		return
	if state["phase"] == "day":
		if _is_chat_beat():
			_advance()
			return
		if Chapter.ID in ["mod_03_ch_01","mod_03_ch_02","mod_03_ch_03","mod_03_ch_04","mod_04_ch_01","mod_04_ch_02","mod_04_ch_03","mod_04_ch_04","mod_05_ch_01","mod_05_ch_02","mod_05_ch_03","mod_05_ch_04"]:
			_advance() # The call Continue advances one dialogue page, preserving unread thoughts.
			return
		# Reading mail must not silently discard John's remaining thoughts.
		_update_advance()
		return
	state["phase"] = Chapter.TASKS.get(str(state.phase), {}).get("next", "seal")
	_save()
	_render()
	# Only a live transition into the desktop starts the film. Restoring a draft just renders it.
	if state.phase == "seal" and is_instance_valid(_report):
		_play_puzzle_reveal("report_desk")

func _open_perks() -> void:
	if not _can_act() or _sending or _is_caption_sentence(): return
	_paused = true
	_menu_backdrop.show()
	_perk_panel.show()
	UI.clear(_perk_body)
	_perk_body.add_child(UI.label("CHAPTER LOADOUT / OPTIONAL ASSISTS", 28, UI.TEAL))
	_perk_body.add_child(UI.label("General guidance and reviewing your evidence do not cost stars. Answer-revealing hints warn you first." if Chapter.ID in PlayerManager.StoryRewards.IDS else "Using a perk removes the clean-work bonus, not the base chapter reward.", 24))
	var run: Dictionary = state.get("perk_run", {})
	for id: String in Perks.ids(run.get("loadout", []), 2):
		var available: bool = Perks.allowed(run, id, "story_chapter", str(state.phase), state.captures)
		var button: Button = _button(str(Perks.DATA[id].name).to_upper() + (" / USE" if available else " / UNAVAILABLE"), _use_perk.bind(id))
		button.disabled = not available
		_perk_body.add_child(button)
		_perk_body.add_child(UI.label(str(Perks.DATA[id].limit) + " · Used %d" % int(run.get("uses", {}).get(id, 0)), 22, UI.MUTED))
	_perk_body.add_child(_button("CLOSE", _close_perks))
	_layout()
	_apply_pause()
	(_perk_body.get_child(_perk_body.get_child_count() - 1) as Button).grab_focus()

func _close_perks() -> void:
	_perk_panel.hide()
	_menu_backdrop.hide()
	_paused = false
	_apply_pause()
	_perk_button.grab_focus()

func _use_perk(id: String) -> void:
	if not _active or not _perk_panel.visible or _backgrounded or _suspended or _owner != AuthService.participant_code() or _signed_owner != AuthService.is_signed_in(): return
	var run: Dictionary = state.get("perk_run", {})
	if not Perks.activate(run, id, "story_chapter", str(state.phase), int(state.beat), state.captures): return
	# Commit usage before revealing help; closing/reloading cannot refund a use.
	if id == "perspective" and Chapter.ID in PlayerManager.StoryRewards.IDS and Chapter.ID != "mod_01_ch_01":
		PlayerManager.StoryRewards.block(state, Chapter.ID, PlayerManager.StoryRewards.hint_objective(Chapter.ID, str(state.phase)))
	_save()
	UI.clear(_perk_body)
	_perk_body.add_child(UI.label(str(Perks.DATA[id].name).to_upper() + " / ASSIST RECORDED", 28, UI.TEAL))
	if id == "recap":
		_perk_body.add_child(UI.label(_recap_text(), 26))
	elif id == "perspective":
		var hints: Dictionary = {"sort":"Compare what each sender wants from John. Does an expected school update ask for the same things as a paid survey?", "highlight":"Separate the promised reward from the action demanded. What is missing about payment, and what makes checking the offer difficult?", "notes":"A display name can sound official. The address after @ tells you which email service actually hosts the mailbox. Keep that distinction in your notes.", "capture":"A useful exhibit needs context: who sent it, what it is about, and the complete request. Leave all three visible."}
		hints.merge({"compare":"Compare the exact domain, how the reader is addressed, and who signs the message. A matching subject prefix is not a difference.", "report":"Check the sixth character of the domain carefully. Is it a letter or a number?", "headers":"From is the displayed sender address. Reply-To controls where a reply goes. Subject is the title."})
		hints.merge({"reveal":"Hold the link and compare the displayed wallet domain with the short-link service underneath.", "expand":"Turn the tiles to connect the path. Run the trace and read the host in the destination address.", "flaws":"Compare the known wallet domain with the address bar. HTTP and the security indicator describe the same connection issue; branding clues support the address findings."})
		hints.merge({"timeline":"Compare hours, minutes and seconds. Eric is at :45, Jobert at :50, then the prize at the next minute.", "board":"Everyone could read the coffee comment. Match exact text and intervals; do not infer a sender from presence status.", "case_note":"08:12 to 08:14 gives the minute interval. Name the survey confirmation reply, not a person."})
		var hint_text: String = str(Chapter.TASKS.get(str(state.phase), {}).get("tip", "Compare the request with your order.")) if Chapter.get("FULL_WIDTH_INVESTIGATION") == true else str(hints.get(str(state.phase), ""))
		_perk_body.add_child(UI.label(hint_text, 26))
	elif id == "reference":
		var columns: HBoxContainer = HBoxContainer.new()
		columns.add_theme_constant_override("separation", 18)
		_perk_body.add_child(columns)
		for index: int in 2:
			var column: VBoxContainer = UI.column(columns, 12)
			column.size_flags_horizontal = SIZE_EXPAND_FILL
			var picker: OptionButton = OptionButton.new()
			picker.custom_minimum_size.y = 64
			picker.add_theme_font_override("font", UI.FONT)
			picker.add_theme_font_size_override("font_size", 24)
			for message_id: String in state.captures: picker.add_item(str(Chapter.message(message_id).subject))
			picker.selected = index
			column.add_child(picker)
			var copy: Label = UI.label("", 26)
			column.add_child(copy)
			var ids: Array = state.captures.duplicate()
			picker.item_selected.connect(func(selected: int) -> void: copy.text = _reference_text(str(ids[selected])))
			copy.text = _reference_text(str(ids[index]))
	_perk_body.add_child(_button("CLOSE", _close_perks))
	_layout()
	(_perk_body.get_child(_perk_body.get_child_count() - 1) as Button).grab_focus()

func _reference_text(id: String) -> String:
	var message: Dictionary = Chapter.message(id)
	return "FROM / %s\n\n%s\n\n%s\n\n%s" % [message.address, message.subject, message.body, message.get("phrase", "")]

func _recap_text() -> String:
	var lines: PackedStringArray = []
	var last: int = int(state.beat) if state.phase == "day" else Chapter.STORY.size() - 1
	for index: int in range(maxi(0, last - 5), last + 1):
		var beat: Dictionary = Chapter.STORY[index]
		var spoken: String = str(beat.line)
		if state.phase == "day" and index == last:
			var first_spoken_sentence: int = 1 if beat.has("caption") else 0
			spoken = " ".join(_sentences.slice(first_spoken_sentence, _sentence))
			spoken += " " + (_line.text if _line.visible_characters < 0 else _line.text.left(_line.visible_characters))
		lines.append(str(beat.who) + ": " + spoken)
	return "RECENTLY ENCOUNTERED\n\n" + "\n\n".join(lines)

func _toggle_puzzle_guide() -> void:
	if not _can_act() or not is_instance_valid(_phone.puzzle): return
	if is_instance_valid(_phone.guide):
		_phone._close_guide()
	else:
		_phone.show_guide()

func _update_guide_button() -> void:
	if not is_instance_valid(_guide_button) or not _guide_button.is_inside_tree(): return
	var practicing: bool = is_instance_valid(_phone.guide)
	_guide_button.visible = is_instance_valid(_phone.puzzle) and not _phone.phase_ready()
	_guide_button.text = "Skip guide" if practicing else "Guide"
	_hint_button.visible = not practicing
	var summary: Label = _journal_body.find_child("EvidenceSummary",true,false) as Label
	summary.text = "Practice  /  Follow the gold corners. Your stars are safe." if practicing else _evidence_summary()
	for id: String in ["LiveObjectiveStar","LiveStarGoal"]:
		var item: Control = _journal_body.find_child(id,true,false) as Control
		if item != null: item.visible = not practicing

func _hint(confirmed: bool = false) -> void:
	if is_instance_valid(_phone.guide): return
	if not _can_act(): return
	if Chapter.ID in PlayerManager.StoryRewards.IDS and not PlayerManager.StoryRewards.hint_objective(Chapter.ID, str(state.phase)).is_empty():
		if not confirmed:
			_paused = true
			_menu_backdrop.show()
			_perk_panel.show()
			UI.clear(_perk_body)
			_perk_body.add_child(UI.label("REVEAL A HINT?", 28, UI.GOLD))
			_perk_body.add_child(UI.label("This reveals part of the solution. The current objective cannot earn a star on this run. Previously earned stars and other objectives stay unchanged. The hint is free.", 26))
			_perk_body.add_child(_button("REVEAL HINT", func() -> void:
				_close_perks()
				_hint(true)))
			_perk_body.add_child(_button("KEEP TRYING", _close_perks))
			_layout()
			_apply_pause()
			return
		PlayerManager.StoryRewards.block(state, Chapter.ID, PlayerManager.StoryRewards.hint_objective(Chapter.ID, str(state.phase)))
	state["hint_used"] = true
	var run: Dictionary = state.get("perk_run", {})
	if not run.is_empty():
		run["builtin_hints"] = int(run.get("builtin_hints", 0)) + 1
		Perks.record(run, "builtin_hint", str(state.phase), int(state.beat))
	_save()
	if is_instance_valid(_phone.puzzle):
		_update_live_star()
		_phone.puzzle.feedback(str(Chapter.TASKS[state.phase].tip),UI.GOLD)
		return
	if Chapter.get("FULL_WIDTH_INVESTIGATION") == true:
		_thought(str(Chapter.TASKS.get(str(state.phase), {}).get("tip", "Compare the request with your own order.")))
		return
	if Chapter.NUMBER in [3,4]:
		_thought(str(Chapter.TASKS.get(str(state.phase), {}).get("tip", "Keep the link and page findings together.")))
		return
	if Chapter.NUMBER == 2:
		_thought({"compare":"Compare the domain, wording and signature. The club subject prefix is shared by both.", "report":"The new domain uses digit 1 where the genuine domain has lowercase L.", "headers":"From: sender. Reply-To: reply destination. Subject: title."}.get(str(state.phase), "Keep the context with the evidence."))
		return
	if state["phase"] == "capture" and is_instance_valid(_phone._camera):
		_phone._camera.frame = Rect2(0.02,0.02,0.96,0.96)
		_phone._camera._commit()
	_thought({"sort":"The three survey messages deserve a closer look. Compare their demands with the school updates you were expecting.", "highlight":"Look for unspecified pay, pressure not to verify, and unexplained requests for personal details. A typo is only supporting context.", "notes":"Read the address after @. Two survey senders use gmail.com; the coordinator uses yahoo.com. That alone does not prove a scam.", "capture":"Include the entire sender, subject and request. Framing assistance is available when a message is open."}.get(str(state["phase"]), "Keep each clue connected to its context."))

func _report_definition() -> Dictionary:
	var definition: Dictionary = Chapter.report_definition(state)
	definition["chapter"] = Chapter.NUMBER
	definition["caption"] = Chapter.SEAL_LINE.replace("\n"," ")
	if Chapter.NUMBER != 1: return definition
	var best: Dictionary = state.get("report", {}).get("best", {})
	var amount: int = 50 + int(floor(50.0 * int(best.get("score", 0)) / 9.0))
	var paid: int = int(PlayerManager.story_paid.get(Chapter.ID, {}).get("base", 0))
	definition["reward_notice"] = "Base reward  %d / 100 CR   ·   %d CR left to award" % [maxi(paid, amount), maxi(0, amount - paid)]
	return definition

func _build_report() -> void:
	_voice_waiting_for_continue = false
	_update_story_presentation()
	_dialogue.hide()
	_portrait.hide()
	_journal.hide()
	_report = ReportView.new()
	_area.add_child(_report)
	_report.size = _area.size
	_area.move_child(_report, _reveal.get_index())
	_report.draft_changed.connect(_report_draft)
	_report.submit_requested.connect(_report_submit)
	_report.continue_requested.connect(_report_continue)
	_report.retry_requested.connect(_report_retry)
	_report.configure(_report_definition(), state.get("report", {}), _phone._previews)

func _report_draft(snapshot: Dictionary) -> void:
	if not _can_act() or _sending or state.phase != "seal": return
	if snapshot.view != "results": _voice.clear_clip()
	state.report = ReportRules.clean(_report_definition(), snapshot)
	_save()

func _report_submit() -> void:
	if not _can_act() or _sending or state.phase != "seal" or not Chapter.complete_evidence(state): return
	if state.get("report",{}).get("view","") == "results": return
	state.report = ReportRules.submit(_report_definition(), state.get("report", {}))
	_save()
	_report.configure(_report_definition(), state.report, _phone._previews)
	_play_puzzle_reveal("report_desk",true)

func _report_continue() -> void:
	if not _can_act() or _sending or state.phase != "seal" or not Chapter.complete_evidence(state): return
	var report: Dictionary = state.get("report",{})
	if report.get("view") != "results" or report.get("latest",{}).is_empty(): return
	_sending = true
	_voice.clear_clip()
	_report.set_locked(true)
	_seal = Practice.SealArt.new()
	_report.show_seal(_seal)
	_animate_seal()

func _report_retry() -> void:
	if not _can_act() or _sending or state.phase != "seal" or Chapter.NUMBER != 1: return
	var original: Dictionary = state.duplicate(true)
	state = Chapter.fresh()
	state.read = original.read.duplicate()
	state.beat = Chapter.STORY.size() - 1
	state.phase = "sort"
	state.report = original.get("report", {}).duplicate(true)
	state.report.view = "report"
	state.report.draft = {}
	state.report.findings = {}
	state.report.work = {}
	state.report.section = 0
	state.report.revision = int(state.report.get("revision", 0)) + 1
	var retry_loadout: Array[String] = []
	state.perk_run = Perks.new_run(PlayerManager.learning_id(), retry_loadout, replay, true, Chapter.ID)
	_phone._previews.clear()
	_save()
	_render()

func _seal_exhibit() -> void:
	if Chapter.has_method("report_definition"):
		_report_continue()
		return
	if not _can_act() or _sending or state["phase"] != "seal" or not Chapter.complete_evidence(state): return
	_sending = true
	_phone.set_locked(true)
	_animate_seal()

func _animate_seal() -> void:
	if _motion != null and _motion.is_valid(): _motion.kill()
	var generation: int = _seq
	_motion = create_tween()
	_motion.tween_property(_seal, "progress", 1.0, 0.05 if SettingsService.reduced_motion else 1.4)
	_motion.tween_callback(func() -> void:
		if not _active or generation != _seq: return
		state["sealed"] = true
		state["phase"] = "sleep"
		_save()
		_render())
	_update_advance()

func _save() -> void:
	if _owner == AuthService.participant_code() and _signed_owner == AuthService.is_signed_in():
		PlayerManager.save_story_attempt(state, replay, not _testing, Chapter.ID)
		if Chapter.ID == "mod_01_ch_01":
			state.star_bonus_awarded = int(PlayerManager.story_checkpoint(Chapter.ID, replay).get("star_bonus_awarded", 0))

func _replay() -> void:
	if not _can_act(): return
	replay = true
	_played_opening = false
	_phone.reset_introduction()
	_phone._previews.clear()
	state = PlayerManager.begin_story_attempt(Chapter.ID, true, not _testing)
	_render()

# Keep the legacy cast key so saved poses and hosted asset IDs remain compatible.
func _actor_id(person: String) -> String:
	return "liza" if person.to_lower() == "stephanie" else person.to_lower()

func _protagonist() -> String:
	return _actor_id(str(Chapter.get("PROTAGONIST"))) if Chapter.get("PROTAGONIST") is String else "john"

func _load_art() -> void:
	if state.is_empty(): return
	if is_instance_valid(_report): return
	var phase: String = str(state["phase"])
	var beat: Dictionary = Chapter.STORY[int(state["beat"])]
	var location: String = str(beat["bg"]) if phase == "day" else Chapter.NIGHT_BACKGROUND
	var background_id: String = "story_bg_" + location
	if Chapter.get("BACKGROUND_ASSET") is String:
		background_id = str(beat.get("art",Chapter.get("BACKGROUND_ASSET"))) if phase == "day" else str(Chapter.get("BACKGROUND_ASSET"))
	if not _story_art_override.is_empty(): background_id = _story_art_override
	# The approach illustration covers the first spoken pages; the final page reveals the gate.
	var show_approach: bool = phase == "day" and beat.has("approach_art") and not _is_caption_sentence() and _sentence < _sentences.size() - 1
	var approach: Texture2D = AssetManager.get_texture(str(beat.approach_art)) if show_approach else null
	var scene_art: Texture2D = null
	if phase == "day" and beat.has("scene_art") and not _is_caption_sentence() and not (beat.get("scene_art_before_chat",false) and _chat_started):
		scene_art = AssetManager.get_texture(str(beat.scene_art))
		if scene_art != null: background_id = str(beat.scene_art)
	_bg.texture = approach if approach != null else AssetManager.get_texture(background_id)
	_display_art = str(beat.approach_art) if approach != null else background_id
	if _active and show_approach and beat.has("approach_sfx"):
		if _approach_audio == null:
			_approach_audio = AudioStreamPlayer.new()
			_approach_audio.bus = &"SFX"
			_approach_audio.volume_db = -12.0
			add_child(_approach_audio)
		if not _approach_audio.has_stream_playback():
			_approach_audio.stream = load(beat.approach_sfx) as AudioStream
			_approach_audio.play()
		_approach_audio.stream_paused = not _can_act() or _voice_waiting_for_continue
	elif _approach_audio != null:
		_approach_audio.stop()
	var person: String = _actor_id(str(beat["who"])) if phase == "day" else _protagonist()
	if _chat_started and _is_chat_beat():
		# Chat senders are remote, not physical actors in John's room.
		person = _protagonist()
	else:
		if _cast.has(person): _poses[person] = int(beat.get("face", 0)) if phase == "day" else 2
		if phase == "day" and beat.has("sentence_faces"):
			var faces: Array = beat.sentence_faces
			var line_index: int = _sentence - (1 if beat.has("caption") else 0)
			_poses[person] = int(faces[clampi(line_index, 0, faces.size() - 1)])
	var present: Array[String] = [_protagonist()]
	if phase == "day" and location == "hallway_day": present = ["john", "eric"]
	if phase == "day" and location == "clubroom": present = ["john", "eric", "jobert"]
	if phase == "day" and beat.has("cast"): present.assign(beat.cast)
	# Includes the lead-in and phone home, not only the open chat app.
	if _is_chat_beat(): present = [_protagonist()]
	# John is already seated in the night artwork; never overlay a second John.
	_cast_stage.visible = approach == null and scene_art == null and not _is_caption_sentence() and location not in ["john_desk_night", "john_bed_night", "intro_morning"] and phase in ["day", "seal", "sleep"]
	if Chapter.get("SIDE_PHONE") == true and Chapter.TASKS.has(phase):
		_cast_stage.show()
		_poses[_protagonist()] = 4
	if _first_person_phone(): _cast_stage.hide()
	_bg.modulate = Color(0.45,0.45,0.5) if _first_person_phone() else Color.WHITE
	if _first_person_phone() and location in ["john_desk_night","john_bed_night"] and _bg.texture != null:
		# Use the room's desk/window area, avoiding a third-person John behind his own hands.
		var room: AtlasTexture = AtlasTexture.new()
		room.atlas = _bg.texture
		room.region = Rect2(room.atlas.get_size() * Vector2(0.68,0),room.atlas.get_size() * Vector2(0.32,1))
		_bg.texture = room
	for id: String in _cast:
		_cast[id].visible = present.has(id)
		_cast[id].texture = _actor_texture(id, _poses[id])
		if id == person and phase == "day" and beat.has("portrait_art"):
			var portrait_art: Texture2D = AssetManager.get_texture(str(beat.portrait_art))
			if portrait_art != null:
				# Frame the authored pose from head to knees, at dialogue-portrait scale.
				var portrait_crop: AtlasTexture = AtlasTexture.new()
				portrait_crop.atlas = portrait_art
				portrait_crop.region = Rect2(portrait_art.get_size() * Vector2(0.1,0), portrait_art.get_size() * Vector2(0.8,0.72))
				_cast[id].texture = portrait_crop
	_portrait = _cast.get(person, _cast[_protagonist()])
	_cast_stage.move_child(_portrait, _cast_stage.get_child_count() - 1)
	if _focus != null and _focus.is_valid(): _focus.kill()
	_focus = create_tween().set_parallel(true)
	_focus.finished.connect(func() -> void: _focus = null)
	for id: String in _cast:
		var light: Color = Color.WHITE if id == person else Color(0.42, 0.46, 0.52, 1.0)
		if SettingsService.reduced_motion:
			_cast[id].modulate = light
		else:
			_focus.tween_property(_cast[id], "modulate", light, 0.22)
	if SettingsService.reduced_motion: _focus.kill()
	_layout()
	_update_story_presentation()

func _setup_thought_focus() -> void:
	var shader: Shader = Shader.new()
	shader.code = """shader_type canvas_item;
		uniform float strength = 0.0;
		uniform vec4 focus_area = vec4(0.0);
		varying vec4 tint;
		void vertex() { tint = COLOR; }
		void fragment() {
			vec4 original = texture(TEXTURE, UV);
			vec2 step_uv = TEXTURE_PIXEL_SIZE * 2.0 * strength;
			vec4 soft = vec4(0.0);
			// Compact Gaussian kernel; linear filtering prevents doubled pixel edges.
			for (int x = -2; x <= 2; x++) {
				float wx = x == 0 ? 6.0 : (abs(x) == 1 ? 4.0 : 1.0);
				for (int y = -2; y <= 2; y++) {
					float wy = y == 0 ? 6.0 : (abs(y) == 1 ? 4.0 : 1.0);
					soft += texture(TEXTURE,UV+vec2(float(x),float(y))*step_uv) * wx * wy / 256.0;
				}
			}
			float outside = 1.0;
			if (focus_area.z > 0.0) {
				outside = smoothstep(0.85,1.2,length((UV-focus_area.xy)/focus_area.zw));
			}
			float amount = strength * outside;
			COLOR = mix(original, vec4(soft.rgb * 0.84,soft.a),amount) * tint;
		}"""
	_background_focus = ShaderMaterial.new()
	_background_focus.shader = shader
	_bg.material = _background_focus
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_cast_focus = ShaderMaterial.new()
	_cast_focus.shader = shader

func _story_mood() -> String:
	var phase: String = str(state.get("phase","day"))
	# The shared report is still an investigation, before the chapter reward.
	if Chapter.has_method("report_definition") and phase == "seal": return "mystery"
	if phase in ["done","seal"]: return "resolve"
	if phase in ["sleep","closing"]: return "mystery"
	if phase != "day": return "mystery"
	# Reading backwards restores the authored passage after a save/resume.
	for index: int in range(int(state.get("beat",0)), -1, -1):
		var beat: Dictionary = Chapter.STORY[index]
		if beat.has("mood"): return str(beat.mood)
	return "calm"

func _update_story_presentation() -> void:
	if state.is_empty() or not is_instance_valid(_background_focus): return
	if _active:
		AudioManager.set_story_mood(self, _story_mood())
	var beat: Dictionary = Chapter.STORY[int(state.get("beat",0))]
	var phase: String = str(state.get("phase","day"))
	var internal: bool = _thought_override or (phase == "day" and bool(beat.get("thought",false))) or (phase != "day" and _protagonist() == "john" and (Chapter.TASKS.has(phase) or phase in ["seal","sleep"]))
	var focused: bool = _active and internal and _protagonist() == "john" and not _is_caption_sentence() and phase != "done" and not _revealing
	if focused: _speaker.text = "John · Thinking"
	_background_focus.set_shader_parameter("focus_area", PAINTED_FOCUS.get(_display_art,Vector4.ZERO))
	if _first_person_phone():
		focused = true
		_background_focus.set_shader_parameter("focus_area",Vector4.ZERO)
	if focused == _thought_target and not SettingsService.reduced_motion: return
	_thought_target = focused
	if _thought_tween != null and _thought_tween.is_valid(): _thought_tween.kill()
	if SettingsService.reduced_motion:
		_set_thought_amount(1.0 if focused else 0.0)
	else:
		_thought_tween = create_tween()
		_thought_tween.tween_method(_set_thought_amount, _thought_amount, 1.0 if focused else 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_thought_tween.finished.connect(func() -> void: _thought_tween = null)

func _set_thought_amount(value: float) -> void:
	_thought_amount = value
	_background_focus.set_shader_parameter("strength", value)
	_cast_focus.set_shader_parameter("strength", value)
	# No extra texture samples during ordinary dialogue or after leaving the scene.
	_bg.material = _background_focus if value > 0.001 else null
	for person: String in _cast:
		_cast[person].material = _cast_focus if value > 0.001 and person != "john" else null

func _actor_texture(person: String, face: int) -> Texture2D:
	if person == "sir rham":
		return AssetManager.get_rham_portrait(face)
	if person == "john" and face == 6:
		var laugh: Texture2D = AssetManager.get_texture("story_john_laugh")
		if laugh != null:
			var sprite: AtlasTexture = AtlasTexture.new()
			sprite.atlas = laugh
			sprite.region = Rect2(Vector2.ZERO, laugh.get_size())
			var padding: float = maxf(0.0, laugh.get_height() * 608.0 / 550.0 - laugh.get_width())
			sprite.margin = Rect2(Vector2(padding * 0.5, 0), Vector2(padding, 0))
			return sprite
		# An offline first launch still has a happy pose until art sync completes.
		face = 1
	var texture: Texture2D = AssetManager.get_texture("story_rham_poses" if person == "sir rham" else "story_" + person + "_poses" if person in ["amani","liza","mika"] else "chapter1_" + person)
	if person in ["amani","liza","sir rham","mika"] and texture != null:
		var amani: AtlasTexture = AtlasTexture.new()
		amani.atlas = texture
		var cell: Vector2 = texture.get_size() / Vector2(3, 2)
		var pose: int = clampi(face, 0, 5)
		amani.region = Rect2(Vector2(pose % 3, int(pose / 3)) * cell, cell)
		amani.filter_clip = true
		return amani
	if texture != null and texture.get_width() == 1536 and texture.get_height() == 1024:
		var split: int = {"john":512,"eric":524,"jobert":546}[person]
		# Whole-body acting sheets have wider lower-row gestures. Use authored
		# gutters instead of cutting a hand at an assumed 512px cell boundary.
		var columns: PackedInt32Array = PackedInt32Array([0,512,1024,1536])
		if face >= 3:
			columns = PackedInt32Array([0,528,992,1536]) if person == "john" else PackedInt32Array([0,560,992,1536])
		var column: int = face % 3
		var left: int = columns[column]
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(left, 0 if face < 3 else split, columns[column + 1] - left, split if face < 3 else 1024 - split)
		# Give every pose an identical logical canvas and horizontal anchor;
		# changing gesture must not make the character scale or jump sideways.
		atlas.margin = Rect2(Vector2(48 + left - column * 512, 0), Vector2(608,550) - atlas.region.size)
		atlas.filter_clip = true
		return atlas
	return null

func _story_art_changed(asset_id: String) -> void:
	_story_art_override = asset_id
	_bg.texture = AssetManager.get_texture(asset_id)

func _art_ready(_success: bool) -> void:
	_load_art()

func _layout() -> void:
	if not is_instance_valid(_area): return
	var w: float = _area.size.x
	var h: float = _area.size.y
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	var touch: float = maxf(48, 48 / physical)
	_header.position = Vector2.ZERO
	_header.size = Vector2(w,touch)
	_skip_intro.size = Vector2(touch*2.1,touch)
	_skip_intro.position = _area.size - _skip_intro.size - Vector2.ONE*8
	_skip_intro.add_theme_font_size_override("font_size",ceili(18/physical))
	var has_phone: bool = _phone.visible
	var phase: String = str(state.get("phase", "day"))
	var top: float = touch + 16
	var investigation: bool = Chapter.TASKS.has(phase)
	var task_height: float = touch + (34 if Chapter.ID == "mod_01_ch_02" else 20) / physical
	var phone_top: float = top + (task_height + 10 if investigation else 0.0)
	var puzzle_open: bool = has_phone and is_instance_valid(_phone.puzzle)
	var survey_phone: bool = has_phone and _phone.uses_handset() and not puzzle_open
	if investigation and phase == "highlight" and Chapter.ID == "mod_01_ch_01":
		_dialogue.visible = not puzzle_open and not _flashback
	var compact_mail: bool = survey_phone and investigation and h*physical < 570
	_heading.self_modulate.a = 0.0 if compact_mail else 1.0
	_header.mouse_filter = MOUSE_FILTER_IGNORE if survey_phone else MOUSE_FILTER_PASS
	var perk_index: int = 1 if survey_phone else 2
	if _perk_button.get_index() != perk_index: _header.move_child(_perk_button,perk_index)
	_phone.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	if survey_phone:
		# Give the phone its own full-height column between John's text and Menu.
		var right_edge: float = w - maxf(86,62/physical)
		_phone.position = Vector2(w * 0.475,0)
		_phone.size = Vector2(right_edge - _phone.position.x,h)
	else:
		_phone.position = Vector2(w * 0.49, phone_top)
		_phone.size = Vector2(w * 0.51, h - phone_top)
	_phone._metrics()
	_app_shortcuts.position = Vector2(0, top)
	_app_shortcuts.size = Vector2(w * 0.46, touch)
	var actors: Array[TextureRect] = []
	# Iterate canonical names, not draw order: switching focus never moves a slot.
	for person: String in ["john", "eric", "jobert", "amani", "liza", "sir rham", "mika"]:
		if _cast[person].visible: actors.append(_cast[person])
	var stage_width: float = w * (0.49 if has_phone else 1.0)
	var actor_width: float = stage_width * (0.95 if actors.size() == 1 else (0.83 if has_phone else 0.68))
	var actor_height: float = minf(h - top, actor_width * 550.0 / 608.0)
	if phase == "day" and Chapter.STORY[int(state.beat)].has("portrait_art"):
		# Show the hands-on-knees gesture above the dialogue instead of covering it.
		actor_height = maxf(100,(h - top) * 0.72)
	for index: int in actors.size():
		var center: float = stage_width * (float(index + 1) / float(actors.size() + 1))
		actors[index].position = Vector2(center - actor_width * 0.5, top if phase == "day" and Chapter.STORY[int(state.beat)].has("portrait_art") else h - actor_height)
		actors[index].size = Vector2(actor_width, actor_height)
	var dialogue_height: float = maxf(h * (0.34 if has_phone else 0.27), (185.0 if has_phone else 130.0) / physical)
	_dialogue.position = Vector2(0,h - dialogue_height)
	_dialogue.size = Vector2(w * 0.47 if has_phone else w, dialogue_height)
	var dialogue_style: StyleBoxFlat = _dialogue.get_theme_stylebox("panel") as StyleBoxFlat
	dialogue_style.set_content_margin_all(12 / physical if _first_person_phone() else 24)
	if _first_person_phone():
		# A centered close-up with a compact subtitle rail; controls stay above the dialogue.
		var subtitle_height: float = 92 / physical
		var composing_attachment: bool = bool(Chapter.STORY[int(state.beat)].get("voice_after_action",false)) and not _phone.phase_ready()
		if _chat_started or composing_attachment: subtitle_height = 0.0
		_dialogue.position = Vector2(w * 0.04,h - subtitle_height)
		_dialogue.size = Vector2(w * 0.92,subtitle_height)
		var available_height: float = maxf(110 / physical, h - top - subtitle_height - 10 / physical)
		var phone_width: float = minf(w * 0.86, minf(980 / physical, available_height * 2.15))
		var phone_height: float = minf(available_height, phone_width / 1.95)
		_phone.position = Vector2((w - phone_width) * 0.5, top + (available_height - phone_height) * 0.5)
		_phone.size = Vector2(phone_width, phone_height)
		_phone._metrics()
		_cast_stage.hide()
		if _chat_started or composing_attachment: _dialogue.hide()
	_journal.position = Vector2(0,top)
	_journal.size = Vector2(w * 0.44, minf(240 / physical, _dialogue.position.y - top - 16))
	var journal_style: StyleBoxFlat = _journal.get_theme_stylebox("panel") as StyleBoxFlat
	for edge: String in ["left", "right", "top", "bottom"]:
		journal_style.set("content_margin_" + edge, (10.0 / physical) if investigation else 20.0)
	if investigation:
		_journal.position = Vector2(w * 0.49, top)
		_journal.size = Vector2(w * 0.51, task_height)
		if survey_phone:
			_journal.position = Vector2(0,top)
			_journal.size = Vector2(w*0.46,task_height)
			_app_shortcuts.position.y = top + task_height + 8/physical
			if compact_mail:
				journal_style.content_margin_top = 0
				journal_style.content_margin_bottom = 0
				var start: float = (144 if _perk_button.visible else 68)/physical
				_journal.position = Vector2(start,0)
				_journal.size = Vector2(w*0.47 - start,touch)
				_app_shortcuts.position.y = top
	if investigation and (puzzle_open or Chapter.NUMBER >= 2 or Chapter.get("FULL_WIDTH_INVESTIGATION") == true):
		_phone.position = Vector2(w * 0.02, phone_top)
		_phone.size = Vector2(w * 0.96, h - phone_top)
		_phone._metrics()
		_journal.position = Vector2(w * 0.02, top)
		_journal.size = Vector2(w * 0.96, task_height)
		_dialogue.hide()
	if Chapter.get("SIDE_PHONE") == true and has_phone:
		# A readable upright close-up: short landscape screens crop the lower
		# handset rather than shrinking its touch controls into a miniature phone.
		var delivery_width: float = minf(w * .48,maxf(300 / physical,minf(380 / physical,(h - top) * .60)))
		_phone.position = Vector2(w * .52 + (w * .48 - delivery_width) * .5,top)
		_phone.size = Vector2(delivery_width,h - top)
		_phone._metrics()
		if investigation:
			_journal.position = Vector2(0,top)
			_journal.size = Vector2(w * .49,112 / physical)
			var lead_height: float = maxf(80 / physical,h - top - 122 / physical)
			var lead_width: float = minf(w * .48,lead_height * 1.1)
			_cast[_protagonist()].position = Vector2(w * .245 - lead_width * .5,h - lead_height)
			_cast[_protagonist()].size = Vector2(lead_width,lead_height)
	if phase in ["seal", "done"]:
		_journal.position = Vector2(w * 0.12,top)
		_journal.size = Vector2(w * 0.76,h - top - (dialogue_height + 16 if phase == "seal" else 6))
	if is_instance_valid(_report):
		_report.position = Vector2(0, top)
		_report.size = Vector2(w, maxf(100, h - top))
		_dialogue.hide()
		_portrait.hide()
	for node: Node in _area.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if is_instance_valid(_report) and _report.is_ancestor_of(button): continue
		if survey_phone and _phone.is_ancestor_of(button): continue
		button.custom_minimum_size.y = touch
		button.add_theme_font_size_override("font_size", maxi(20, int(16 / physical)))
	for node: Node in _header.get_children():
		if node is Button:
			var button: Button = node as Button
			button.autowrap_mode = TextServer.AUTOWRAP_OFF
			button.custom_minimum_size.x = button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x + 32
	for node: Node in _app_shortcuts.get_children():
		var button: Button = node as Button
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.custom_minimum_size.x = button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x + 32
	(_journal_body.get_parent() as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if investigation else ScrollContainer.SCROLL_MODE_AUTO
	for node: Node in _journal_body.find_children("*", "Label", true, false):
		(node as Label).add_theme_font_size_override("font_size", maxi(24, int(18 / physical)))
		if investigation:
			(node as Label).add_theme_font_size_override("font_size", ceili((18.0 if node.has_meta("task_title") else 14.0) / physical))
			if compact_mail:
				var task: Label = node as Label
				task.add_theme_font_size_override("font_size",ceili(14/physical))
				if task.has_meta("task_title"): task.text = {"sort":"Sort mail","highlight":"Find clues","notes":"Trace senders","capture":"Save evidence"}[phase]
			elif Chapter.ID == "mod_01_ch_01" and node.has_meta("task_title"):
				(node as Label).text = Chapter.TASKS[phase].title
		if node.has_meta("compact_instruction"):
			(node as Label).visible = h * physical >= 500
		if node.has_meta("delivery_step"):
			(node as Label).add_theme_font_size_override("font_size",ceili(14 / physical))
	_line.add_theme_font_size_override("normal_font_size", maxi(32,int((24.0 if has_phone else 28.0) / physical)))
	if _first_person_phone(): _line.add_theme_font_size_override("normal_font_size",ceili(20 / physical))
	_speaker.add_theme_font_size_override("font_size", maxi(24,int(18 / physical)))
	_heading.add_theme_font_size_override("font_size", maxi(20,int(14 / physical)))
	_advance_button.custom_minimum_size = Vector2.ONE * touch
	_advance_button.add_theme_font_size_override("font_size", ceili(28 / physical))
	_caption.add_theme_font_size_override("font_size", ceili(clampf(w * physical * 0.035, 28, 44) / physical))
	_caption.size = Vector2(w * 0.80, h * 0.30)
	_caption.position = Vector2(w * 0.10, h * 0.35)
	_memory_overlay.position = -_area.global_position
	_memory_overlay.size = get_viewport_rect().size
	if _flashback: _dialogue.hide()
	_caption_next.custom_minimum_size = Vector2.ONE * touch
	_caption_next.size = Vector2.ONE * touch
	_caption_next.position = Vector2((w - touch) * 0.5, h * 0.72)
	_caption_next.add_theme_font_size_override("font_size", ceili(28 / physical))
	# Re-evaluate after touch minima shrink when returning from a compact viewport.
	_header.size = Vector2(w,touch)
	_layout_menu(w, h, physical)
	_perk_panel.position = Vector2(w * 0.07, top)
	_perk_panel.size = Vector2(w * 0.86, h - top - 12)
	_layout_results(w, h, top, physical)

func _first_person_phone() -> bool:
	return not state.is_empty() and state.get("phase") == "day" and _phone.visible and bool(Chapter.STORY[int(state.beat)].get("first_person",false)) and not _is_caption_sentence()

func _layout_menu(w: float, h: float, physical: float) -> void:
	var padding: float = 20 / physical
	var gap: float = 10 / physical
	var width: float = minf(380 / physical, w - padding * 2)
	var style: StyleBoxFlat = _menu.get_theme_stylebox("panel") as StyleBoxFlat
	for edge: String in ["left", "right", "top", "bottom"]: style.set("content_margin_" + edge, padding)
	_menu_body.add_theme_constant_override("separation", int(gap))
	_menu_title.add_theme_font_size_override("font_size", ceili(20 / physical))
	_menu_title.custom_minimum_size.y = 36 / physical
	for node: Node in _menu_body.get_children():
		if node is Button:
			var button: Button = node as Button
			button.custom_minimum_size = Vector2(0, 48 / physical)
			button.autowrap_mode = TextServer.AUTOWRAP_OFF
			button.add_theme_font_size_override("font_size", ceili(24 / physical))
	var height: float = padding * 2 + 36 / physical + 3 * (48 / physical + gap)
	_menu.size = Vector2(width, height)
	_menu.position = (Vector2(w, h) - _menu.size) * 0.5

func _layout_results(w: float, h: float, top: float, physical: float) -> void:
	var card_width: float = minf(w * 0.88, 1100 / physical)
	_results.position = Vector2((w - card_width) * 0.5, top + 8)
	_results.size = Vector2(card_width, h - top - 24 / physical)
	var primary_height: float = (48.0 if _results.star_mode else 64.0) / physical
	var secondary_height: float = 48.0 / physical
	var gap: float = (8.0 if _results.star_mode else 12.0) / physical
	_results.action_space = primary_height + secondary_height + gap * 3
	if is_instance_valid(_star_result_scroll):
		_star_result_scroll.position = Vector2(16, 12) / physical
		_star_result_scroll.size = Vector2(_results.size.x - 32 / physical, maxf(40, _results.size.y - _results.action_space - 24 / physical))
	var margin: float = 28.0 / physical
	var action_width: float = minf(_results.size.x - margin * 2, 760 / physical)
	_result_actions.position = Vector2((_results.size.x - action_width) * 0.5, _results.size.y - _results.action_space + gap)
	_result_actions.size = Vector2(action_width, primary_height)
	_result_actions.add_theme_constant_override("separation", ceili(16 / physical))
	_result_secondary.position = Vector2((_results.size.x - action_width) * 0.5, _results.size.y - secondary_height - gap)
	_result_secondary.size = Vector2(action_width, secondary_height)
	_result_secondary.add_theme_constant_override("separation", ceili(16 / physical))
	for row: HBoxContainer in [_result_actions, _result_secondary]:
		for node: Node in row.get_children():
			var button: Button = node as Button
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			button.autowrap_mode = TextServer.AUTOWRAP_OFF
			button.custom_minimum_size = Vector2(0, primary_height if row == _result_actions else secondary_height)
			button.add_theme_font_size_override("font_size", ceili((20.0 if row == _result_actions else 15.0) / physical))
			for state_name: String in ["normal", "hover", "pressed"]:
				var button_style: StyleBoxFlat = button.get_theme_stylebox(state_name) as StyleBoxFlat
				if button_style != null: button_style.set_corner_radius_all(10)
	_results.queue_redraw()

func _can_act() -> bool:
	return not _revealing and _can_present()

func _can_present() -> bool:
	return _active and not _paused and not _backgrounded and not _suspended and _owner == AuthService.participant_code() and _signed_owner == AuthService.is_signed_in()

func _phone_view_changed() -> void:
	_refresh_app_shortcuts()
	if not _played_opening and is_instance_valid(_phone.puzzle):
		if is_instance_valid(_phone.guide):
			_play_puzzle_reveal(str(state.phase))
		else:
			# A resumed finding already has progress. Replaying its guide is optional.
			_played_opening = true

func _play_puzzle_reveal(task: String, collected: bool = false) -> void:
	if task != "report_desk": _played_opening = true
	_revealing = true
	_reveal.opening = task
	_reveal.collecting = collected
	_reveal.source = Chapter
	_reveal.chapter_number = Chapter.NUMBER
	if task == "report_desk" and collected: _reveal.grade = state.report.latest
	_reveal.gentle = SettingsService.reduced_motion
	_reveal.seek(0.0)
	_reveal.mouse_filter = MOUSE_FILTER_STOP
	_reveal.show()
	_skip_intro.accessibility_name = "Skip evidence celebration" if collected else "Skip puzzle opening"
	if task == "report_desk":
		_skip_intro.accessibility_name = "Skip report submission" if collected else "Skip report opening"
	_skip_intro.show()
	var cues: Array = _reveal.cues()
	_reveal_tween = create_tween()
	if _reveal.gentle:
		_reveal_tween.tween_method(_reveal.seek,0.0,2.25,0.65)
	else:
		_reveal_tween.tween_callback(AudioManager.play_sfx.bind(cues[2]))
		_reveal_tween.tween_method(_reveal.seek,0.0,0.92,0.92)
		_reveal_tween.tween_callback(AudioManager.play_sfx.bind(cues[3]))
		_reveal_tween.tween_method(_reveal.seek,0.92,2.25,1.33)
	_reveal_tween.finished.connect(_finish_investigation_reveal)
	_apply_pause()

func _start_investigation_reveal() -> void:
	_stop_tweens()
	# Comparison is the first investigation task. Give it just one entrance.
	if Chapter.ID == "mod_01_ch_02":
		_play_puzzle_reveal("compare")
		return
	_revealing = true
	_reveal.gentle = SettingsService.reduced_motion
	_reveal.case_title = "CASE %02d / %s" % [Chapter.NUMBER, Chapter.TITLE.to_upper()]
	_reveal.tagline = {2:"A familiar name. An unfamiliar destination.", 3:"FOLLOW THE LINK / Read the destination. Not the promise.",4:"CONNECT THE PATTERN / Reconstruct the morning."}.get(Chapter.NUMBER, "Every message leaves a trace.")
	if Chapter.get("INVESTIGATION_TAGLINE") is String: _reveal.tagline = Chapter.get("INVESTIGATION_TAGLINE")
	_reveal.elapsed = 0.0
	_reveal.show()
	for control: Control in [_dialogue, _journal, _phone, _app_shortcuts]: control.hide()
	_phone.set_locked(true)
	_reveal_tween = create_tween()
	_reveal_tween.tween_property(_reveal, "elapsed", 0.55, 0.55)
	_reveal_tween.tween_callback(func() -> void: AudioManager.play_sfx("ui_transition"))
	_reveal_tween.tween_property(_reveal, "elapsed", 1.05, 0.5)
	_reveal_tween.tween_callback(func() -> void: AudioManager.play_sfx("loading_ready"))
	_reveal_tween.tween_property(_reveal, "elapsed", 4.0, 2.95)
	_reveal_tween.finished.connect(_finish_investigation_reveal)
	_apply_pause()

func _finish_investigation_reveal() -> void:
	if not _revealing or not _can_present(): return
	var submitted: bool = _reveal.opening == "report_desk" and _reveal.collecting
	_cancel_investigation_reveal()
	if state.phase != "day":
		_apply_pause()
		_layout()
		if submitted:
			_voice.telephone = false
			_voice.play_clip(Chapter.SEAL_VOICE)
		return
	state["phase"] = Chapter.FIRST_PHASE
	_save()
	_render()

func _cancel_investigation_reveal() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid(): _reveal_tween.kill()
	_reveal_tween = null
	_revealing = false
	if is_instance_valid(_reveal):
		_reveal.hide()
		_reveal.opening = ""
		_reveal.collecting = false
		_reveal.grade = {}
		_reveal.source = null
		_reveal.self_modulate.a = 1.0
		_reveal.mouse_filter = MOUSE_FILTER_IGNORE
		_skip_intro.hide()
	AudioManager.set_story_duck(self, 1.0)

func _toggle_menu() -> void:
	if not _active: return
	if _perk_panel.visible:
		_close_perks()
		return
	_paused = not _paused
	_menu.visible = _paused
	_menu_backdrop.visible = _paused
	if _paused:
		_layout()
		(_menu_body.get_child(1) as Button).grab_focus()
	else:
		(_header.get_child(_header.get_child_count() - 1) as Button).grab_focus()
	_apply_pause()

func _apply_pause() -> void:
	var locked: bool = not _can_act()
	if is_instance_valid(_report): _report.set_locked(locked or _sending)
	AudioManager.pause_story_music(self, not _can_present())
	_voice.suspend_clip(locked or _voice_waiting_for_continue or _time_transition)
	if _approach_audio != null and _approach_audio.has_stream_playback():
		_approach_audio.stream_paused = locked or _voice_waiting_for_continue
	_perk_button.disabled = locked or _sending
	if _result_tween != null and _result_tween.is_valid():
		if locked: _result_tween.pause()
		else: _result_tween.play()
	if is_instance_valid(_result_audio):
		_result_audio.stream_paused = locked
		if _result_audio.playing: AudioManager.set_story_duck(self, 1.0 if locked else 0.22)
	for row: HBoxContainer in [_result_actions, _result_secondary]:
		for node: Node in row.get_children():
			(node as Button).disabled = locked
	if _revealing:
		AudioManager.set_story_duck(self, 0.3 if _can_present() else 1.0)
		if _reveal_tween != null and _reveal_tween.is_valid():
			if _can_present(): _reveal_tween.play()
			else: _reveal_tween.pause()
	_refresh_app_shortcuts()
	_phone.set_locked(locked or _sending or _flashback)
	for tween: Tween in [_typing,_motion,_focus,_thought_tween]:
		if tween != null and tween.is_valid():
			if locked: tween.pause()
			else: tween.play()
	_update_advance()

func _refresh_app_shortcuts() -> void:
	if not is_instance_valid(_app_shortcuts): return
	_update_guide_button()
	if Chapter.ID == "mod_01_ch_01" and state.get("phase","") == "highlight":
		_layout()
	for node: Node in _app_shortcuts.get_children():
		(node as Button).disabled = not _can_act() or _sending or ((node as Button).text == "CAPTURE" and not is_instance_valid(_phone._camera))

func _settings_changed() -> void:
	if is_instance_valid(_results):
		_results.gentle = SettingsService.reduced_motion
		_results.queue_redraw()
	if is_instance_valid(_result_audio):
		_result_audio.volume_linear = SettingsService.music_volume / 100.0 * 0.65 if SettingsService.music_enabled else 0.0
		if not SettingsService.music_enabled or SettingsService.music_volume <= 0:
			_result_audio.stop()
			AudioManager.set_story_duck(self, 1.0)
	if is_instance_valid(_reveal):
		_reveal.gentle = SettingsService.reduced_motion
		_reveal.queue_redraw()
	if SettingsService.text_speed == "instant":
		if _typing != null and _typing.is_valid(): _typing.kill()
		_line.visible_characters = -1
		_caption.modulate.a = 1.0
	if SettingsService.reduced_motion and not _sending:
		if is_instance_valid(_report): _report.finish_motion()
		if _motion != null and _motion.is_valid(): _motion.kill()
		for control: Control in [_dialogue, _journal, _phone]: control.modulate.a = 1.0
		_load_art()
	_apply_pause()

func _settings() -> void:
	await Router.push(&"settings")

func _leave() -> void:
	if not _active: return
	_save()
	await Router.replace(&"stage_select")

func consume_back() -> bool:
	if _paused:
		_toggle_menu()
	else:
		_leave()
	return true

func _session_changed(_signed_in: bool) -> void:
	if _owner != AuthService.participant_code() or _signed_owner != AuthService.is_signed_in():
		AudioManager.release_story_music(self)
		_active = false
		_stop_tweens()
		_phone.stop()
		hide()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT: _backgrounded = true
		NOTIFICATION_APPLICATION_FOCUS_IN: _backgrounded = false
		NOTIFICATION_APPLICATION_PAUSED: _suspended = true
		NOTIFICATION_APPLICATION_RESUMED: _suspended = false
		_: return
	if is_node_ready(): _apply_pause()

func _stop_tweens() -> void:
	_time_waiting = false
	_time_transition = false
	_voice.clear_clip()
	if _approach_audio != null:
		_approach_audio.stop()
	if _result_tween != null and _result_tween.is_valid(): _result_tween.kill()
	_result_tween = null
	if is_instance_valid(_result_audio): _result_audio.stop()
	_cancel_investigation_reveal()
	for tween: Tween in [_typing,_motion,_focus]:
		if tween != null and tween.is_valid(): tween.kill()
	_typing = null
	_motion = null

func on_exit() -> void:
	AudioManager.release_story_music(self)
	if _thought_tween != null and _thought_tween.is_valid(): _thought_tween.kill()
	_set_thought_amount(0.0)
	_thought_target = false
	_resume_reveal = _revealing and state.get("phase","") == "day"
	_resume_guide = is_instance_valid(_phone.guide)
	_resume_mail = str(_phone.selected) if _resume_guide and state.phase == "highlight" else ""
	_resume_chat = _chat_started and _phone.visible and _is_chat_beat()
	_active = false
	_seq += 1
	if is_instance_valid(_report): _report.set_locked(true)
	_stop_tweens()
	_phone.stop()
	hide()

func on_resume() -> void:
	if _owner != AuthService.participant_code() or _signed_owner != AuthService.is_signed_in(): return
	_active = true
	_paused = false
	_menu.hide()
	_menu_backdrop.hide()
	_perk_panel.hide()
	show()
	if _resume_reveal:
		_resume_reveal = false
		_start_investigation_reveal()
		return
	if _resume_chat:
		_phone.show()
		_load_art()
		_layout()
		_apply_pause()
		return
	if _resume_guide:
		_resume_guide = false
		_phone.reset_introduction()
		_render()
		if not _resume_mail.is_empty(): _phone._select(_resume_mail)
		if is_instance_valid(_phone.puzzle) and not is_instance_valid(_phone.guide): _phone.show_guide()
		return
	_render()

func _exit_tree() -> void:
	AudioManager.release_story_music(self)
	if _thought_tween != null and _thought_tween.is_valid(): _thought_tween.kill()
	_stop_tweens()
