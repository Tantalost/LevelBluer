extends "res://src/ui/screens/intel/lesson_illustration.gd"
## A short, non-interactive preview of the attack. Only the player opens the map.
signal finished

const CLUES: Dictionary = {
	"phishing": "Check the sender.",
	"smishing": "Keep your code private.",
	"vishing": "Call back on a known number.",
	"pretexting": "Verify their role.",
	"baiting": "Check the file type.",
}
const DURATION: float = 2.2
var module: Dictionary
var _skip: Button
var _unit: float
var _origin: Vector2
var _paused: bool = false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	accessibility_name = "%s. %s" % [module.domain,CLUES[module.domain]]
	_skip = UI.button("SKIP",_finish)
	_skip.name = "Skip"
	add_child(_skip)
	_skip.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	resized.connect(_fit_skip)
	_fit_skip()

func _fit_skip() -> void:
	var pixel: float = 1.0 / maxf(0.25,get_viewport().get_final_transform().get_scale().y)
	_skip.add_theme_font_size_override("font_size",maxi(30,ceili(16*pixel)))
	_skip.size = Vector2(maxf(130,78*pixel),maxf(62,48*pixel)).ceil()
	_skip.position = size-_skip.size
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED: _paused = true
	if what == NOTIFICATION_APPLICATION_RESUMED: _paused = false

func _finish() -> void:
	if not is_processing(): return
	set_process(false)
	finished.emit()

func _process(delta: float) -> void:
	if _paused or not is_visible_in_tree(): return
	var previous: float = _time
	_time += minf(delta,0.06)
	if SettingsService.reduced_motion:
		if _time >= 0.7: _finish()
		return
	if _time >= DURATION:
		_finish()
		return
	if previous < 0.36 and _time >= 0.36: AudioManager.play_sfx("ui_notification")
	if previous < 1.08 and _time >= 1.08: AudioManager.play_sfx("command_snap")
	if _frame != int(_time*30.0):
		_frame = int(_time*30.0)
		queue_redraw()

func _canvas() -> void:
	draw_set_transform(_origin,0.0,Vector2.ONE*_unit)

# Rasterize pixel lettering at viewport resolution, including on non-integer scales.
func _word(text: String, pos: Vector2, height: float, width: float, color: Color, center: bool = false) -> void:
	var font: Font = UI.FONT
	var px: int = maxi(1,roundi(height*_unit))
	var span: float = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if span > width*_unit:
		px = maxi(1,floori(px*width*_unit/span))
		span = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var point: Vector2 = _origin + pos*_unit
	point.y += (font.get_ascent(px)-font.get_descent(px))*0.5
	if center: point.x -= span*0.5
	draw_set_transform(Vector2.ZERO)
	draw_string(font,point.round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	_canvas()

func _slash(x: float,y: float,w: float,h: float,cut: float,ink: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x+cut,y),Vector2(x+w,y),Vector2(x+w-cut,y+h),Vector2(x,y+h)]),ink)

func _draw() -> void:
	_unit = minf(size.x/320.0,size.y/180.0)
	if _unit <= 0.0: return
	_origin = (size-Vector2(320,180)*_unit)*0.5
	var still: bool = SettingsService.reduced_motion
	var t: float = 1.8 if still else _time
	var impact: float = smoothstep(0.94,1.16,t)
	# Bleed the background outside the safe area. Skip and the lettering stay inside.
	draw_rect(Rect2(-global_position,get_viewport_rect().size),NIGHT)
	_canvas()
	_slash(-164,-100,382,380,164,Color("102D88"))
	_slash(-168,-100,380,380,164,BLUE)
	for i: int in 5:
		_slash(244+i*4,-100,167,380,164,Color(TEAL,0.55-i*0.09))
	for row: int in 9:
		for col: int in 12:
			if col+row<13: _box(320-col*5-row%2*2,row*5,2,2,Color("123468"))
	_disc(77,90,66,SKY)
	_disc(77,90,61,TEAL)
	for i: int in 3:
		var start: float = t*0.7+i*TAU/3.0
		draw_arc(Vector2(77,90),70,start,start+1.5,36,PAPER,0.9,true)
	var enter: float = 1.0-smoothstep(0.0,0.33,t)
	_origin.y += roundf(enter*90.0)*_unit
	_canvas()
	match str(module.domain):
		"phishing","smishing","vishing":
			_handset(t)
			match str(module.domain):
				"phishing": _inbox(t,impact)
				"smishing": _sms(t,impact)
				"vishing": _call(t,impact)
		"pretexting": _badge(t,impact)
		"baiting": _gift(t,impact)
	_origin.y -= roundf(enter*90.0)*_unit
	_canvas()
	var x: float = 157.0 + 44.0*enter
	_slash(x,46,135,16,5,TEAL)
	_word(module.id.right(2)+"  /  "+str(module.title).to_upper(),Vector2(x+67,54),10,124,NIGHT,true)
	if impact > 0.0:
		var slide: float = 48.0*(1.0-impact)
		_word(str(module.domain).to_upper(),Vector2(x+slide+1,88),34,156,BLUE)
		_word(str(module.domain).to_upper(),Vector2(x+slide,86),34,156,PAPER)
		_word(CLUES[module.domain],Vector2(x+slide,116),12,154,SKY)
	else:
		for i: int in 19:
			var bar: float = 4.0+absf(sin(t*10+i*0.52))*17.0
			_box(x+i*7,87-bar*0.5,4,bar,TEAL)
	_box(x,102,147,1,Color("244675"))
	_box(x,102,147*impact,1,SKY)
	if not still and t>2.0:
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(-global_position,get_viewport_rect().size),Color(NIGHT,smoothstep(2.0,DURATION,t)))

func _handset(t: float) -> void:
	_box(49,25,67,138,Color("0D337F"))
	_box(43,23,68,134,NIGHT)
	_box(48,19,58,142,NIGHT)
	_box(46,24,62,132,Color("51699E"))
	_box(48,25,58,130,NIGHT)
	_box(43,46,3,17,INK)
	_box(70,28,14,3,INK)
	_box(65,150,24,2,SKY)
	_word("9:41",Vector2(52,30),6,16,PAPER)
	for i: int in 3: _box(89+i*2,32-i,1,i+1,PAPER)
	_box(97,29,6,4,PAPER)
	_box(98,30,3,2,TEAL)
	if module.domain=="phishing":
		var count: int = clampi(1+floori((t-0.25)/0.12),0,5)
		_word("INBOX",Vector2(52,43),10,35,PAPER)
		_disc(96,43,6,RED)
		_word(str(count),Vector2(96,43),8,10,PAPER,true)

func _inbox(t: float,hit: float) -> void:
	for i: int in 5:
		var k: float = smoothstep(0.25+i*0.12,0.44+i*0.12,t)
		if k <= 0: continue
		var x: float = roundf(51+(1-k)*70)
		var y: float = 53+i*18
		_tile(x,y,52,15,INK)
		draw_set_transform(_origin+Vector2(x+9,y+8)*_unit,0,Vector2.ONE*_unit*0.55)
		_mail(0,0,SKY)
		_canvas()
		_box(x+19,y+4,26,2,PAPER)
		_box(x+19,y+9,18+(i%3)*4,2,Color("758ABE"))
	if hit > 0.0:
		var y: float = roundf(110-25*hit)
		_tile(23,y,108,30,GOLD)
		_mail(39,y+15,PAPER)
		_word("REWARD!",Vector2(56,y+10),12,68,NIGHT)
		_word("Sign in now",Vector2(56,y+21),9,68,NIGHT)

func _sms(t: float,hit: float) -> void:
	_word("SMS",Vector2(51,43),9,18,PAPER)
	_word("Unknown",Vector2(74,43),7,29,SKY)
	if t>0.28:
		var x: float = roundf(37+35*(1-smoothstep(0.28,0.48,t)))
		_tile(x,56,76,32,BLUE)
		_box(x+3,87,6,4,BLUE)
		_word("Delivery",Vector2(x+7,65),11,64,PAPER)
		_word("on hold",Vector2(x+7,78),11,64,PAPER)
	if t>0.54 and hit==0:
		_tile(52,98,29,13,INK)
		for i: int in 3: _disc(59+i*7,104,2,SKY if i==int(t*10)%3 else BLUE)
	if hit>0.0:
		var y: float = roundf(96+(1-hit)*18)
		_tile(29,y,99,34,PAPER)
		_box(32,y+33,6,5,PAPER)
		_word("Send your code",Vector2(35,y+10),10,88,NIGHT)
		_word("track.example",Vector2(35,y+23),9,88,Color("163FBC"))
		_box(35,y+28,73,1,BLUE)

func _call(t: float,hit: float) -> void:
	_word("INCOMING",Vector2(77,45),8,50,SKY,true)
	_disc(77,73,20,BLUE)
	_disc(77,68,7,PAPER)
	_disc(77,86,11,PAPER)
	_box(63,88,28,10,NIGHT)
	for side: int in [-1,1]:
		for i: int in 2:
			var angle: float = 0.0 if side==1 else PI
			draw_arc(Vector2(77,73),26+i*6+2*sin(t*15),angle-0.5,angle+0.5,10,NIGHT,2,true)
	_word("UNKNOWN",Vector2(77,102),9,51,PAPER,true)
	if hit==0.0:
		_disc(62,126,9,RED)
		_disc(92,126,9,JADE)
		_box(57,123,11,3,PAPER)
		_box(56,125,4,4,PAPER)
		_box(65,125,4,4,PAPER)
		_box(87,120,5,4,NIGHT)
		_box(87,124,3,3,NIGHT)
		_box(89,126,4,3,NIGHT)
		_box(92,128,3,3,NIGHT)
		_box(94,126,4,5,NIGHT)
	else:
		_tile(22,114,110,26,INK)
		for i: int in 27:
			var amp: float = 2+roundf(absf(sin(t*14+i*1.9)*sin(i*0.23))*9*hit)
			_box(25+i*4,127-amp,2,amp*2,GOLD if i%6==0 else SKY)

func _badge(t: float,hit: float) -> void:
	for side: int in [-1,1]:
		var start: Vector2 = Vector2(77+side*23,-30)
		draw_line(start,Vector2(77,45),NIGHT,12)
		draw_line(start,Vector2(77,45),BLUE,6)
	_tile(29,38,96,103,PAPER)
	_box(29,38,96,20,INK)
	_tile(71,31,12,12,SKY)
	_word("SCHOOL ID",Vector2(77,49),12,89,PAPER,true)
	_disc(54,82,18,BLUE)
	_disc(54,78,6,PAPER)
	_disc(54,94,10,PAPER)
	for i: int in 8: _box(79+i*5,68,2+i%2,18,NIGHT)
	_box(79,92,33,3,INK)
	_word("COORDINATOR",Vector2(77,115),11,89,NIGHT,true)
	if hit==0.0:
		var y: float = 58+smoothstep(0.27,1.0,t)*70
		_box(22,y,110,3,JADE)
		if t>0.72:
			for i: int in 4: _box(36+sin(i*2+t*16)*9,70+i*6,36,3,INK)
	else:
		_disc(54,82,18,NIGHT)
		_word("?",Vector2(54,82),29,30,GOLD,true)
		_tile(18,104,118,26,RED)
		_word("UNVERIFIED",Vector2(77,117),15,110,NIGHT,true)

func _gift(t: float,hit: float) -> void:
	var lift: float = smoothstep(0.64,0.98,t)
	var lid: float = roundf(75-lift*50)
	var shake: float = roundf(3*sin(t*27)*(1-lift))
	_disc(62+shake,lid-12,12,RED)
	_disc(92+shake,lid-12,12,RED)
	_disc(62+shake,lid-12,6,INK)
	_disc(92+shake,lid-12,6,INK)
	_tile(23+shake,lid,108,19,BLUE)
	_box(66+shake,lid,22,19,RED)
	if lift>0:
		var y: float = roundf(99-lift*52)
		_tile(54,y,46,62,PAPER)
		_box(82,y,18,16,INK)
		_word(".EXE",Vector2(77,y+29),13,44,NIGHT,true)
		for i: int in 10:
			var ray: Vector2 = Vector2.from_angle(i*TAU/10.0)
			var p: Vector2 = Vector2(77,72)+ray*(35+lift*11+hit*10)
			p.y += 10*maxf(0,t-1.05)
			_box(p.x,p.y,4,4,GOLD if i%2 else SKY)
	_tile(30,93,94,51,BLUE)
	_box(67,93,20,50,RED)
	_tile(48,106,58,23,GOLD)
	_word("FREE",Vector2(77,118),15,55,NIGHT,true)
