extends Control
## A small illustrated reconstruction of the active example. No grading or input here.
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const NIGHT: Color = Color("050B18")
const BLUE: Color = Color("2E6BFF")
const SKY: Color = Color("8FF0E6")
const TEAL: Color = Color("4FE0D4")
const INK: Color = Color("102040")
const GOLD: Color = Color("FFB648")
const PAPER: Color = Color("FFF4CF")
const RED: Color = Color("FF606C")
const JADE: Color = Color("33D17A")
var topic: int
var slot: int
var opened: bool
var marked: bool
var done: bool
var choice: int
var _time: float = 0.0
var _frame: int = -1
var _travel: float
var _bob: float

func setup(index: int, example: int, state: Dictionary, mail: Dictionary) -> void:
	topic = index
	slot = example
	opened = state.opened
	marked = state.marked
	done = state.done
	choice = int(mail.get("correct",-1)) if done else int(state.miss)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	name = "Illustration"
	visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	set_process(is_visible_in_tree() and not SettingsService.reduced_motion)
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	if SettingsService.reduced_motion or (_time >= 0.8 and (topic>=5 or topic==3 or (topic==2 and choice>=0))):
		set_process(false)
	elif _frame == int(_time*24.0):
		return
	_frame = int(_time*24.0)
	queue_redraw()

func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(roundf(x),roundf(y),w,h),color)

func _tile(x: float, y: float, w: float, h: float, color: Color, border: Color = NIGHT) -> void:
	_box(x-1,y-1,w+2,h+2,border)
	_box(x,y,w,h,color)
	_box(x+1,y,w-2,1,color.lightened(0.35))
	_box(x+1,y+h-2,w-2,2,color.darkened(0.23))

func _caption(x: float, y: float, word: String, color: Color, height: int = 10) -> void:
	# Rasterize at UI size. Scaling an 8px font up with the sprite loses strokes.
	var unit: float = minf(size.x/168.0,size.y/64.0)
	var origin: Vector2 = (size-Vector2(168,64)*unit)*0.5
	var pixels: int = roundi(height*unit)
	var width: float = UI.FONT.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	draw_set_transform(Vector2.ZERO)
	draw_string(UI.FONT,(origin+Vector2(x,y)*unit-Vector2(width*0.5,0)).round(),word,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,color)
	draw_set_transform(origin,0.0,Vector2.ONE*unit)

func _disc(x: float, y: float, r: int, color: Color) -> void:
	for line: int in range(-r,r+1):
		var half: int = roundi(sqrt(r*r-line*line))
		_box(x-half,y+line,half*2+1,1,color)

func _mail(x: float,y: float,color: Color) -> void:
	_tile(x-11,y-7,22,15,color)
	for i: int in 5:
		_box(x-11+i*2,y-6+i*2,3,2,INK)
		_box(x+8-i*2,y-6+i*2,3,2,INK)
	_box(x-2,y+2,4,2,INK)

func _trail(a: Vector2,b: Vector2,color: Color) -> void:
	var steps: int = maxi(1,roundi(a.distance_to(b)/6.0))
	for i: int in steps:
		var point: Vector2 = a.lerp(b,float(i)/steps)
		_box(point.x,point.y,3,2,color)

func _draw() -> void:
	var unit: float = minf(size.x/168.0,size.y/64.0)
	if unit <= 0: return
	var still: bool = SettingsService.reduced_motion
	_travel = smoothstep(0,0.78,_time) if not still else 1.0
	_bob = 0.0 if still else roundf(sin(_time*3)*1.6)
	draw_rect(Rect2(Vector2.ZERO,size),NIGHT)
	draw_set_transform((size-Vector2(168,64)*unit)*0.5,0.0,Vector2.ONE*unit)
	var side: float = ceilf(size.x/unit*0.5)
	for n: int in 8:
		_box(84-side,n*8,side*2,8,Color("0C1637").lerp(Color("215075"),n/8.0))
	for i: int in 32:
		var x: int = posmod(i*71,168)
		var y: int = posmod(i*i*3+11*i,43)+2
		_box(x,y,1,1,SKY if i%3==0 else Color("557C99"))
	for i: int in range(-6,17):
		var h: int = posmod(i*37,14)+6
		_box(i*16,64-h,15,h,INK)
		for j: int in 3:
			_box(i*16+j*4+2,67-h,2,2,GOLD if posmod(i+j,5)==0 else Color("346495"))
	_box(84-side,60,side*2,4,NIGHT)
	match topic:
		0: _pass()
		1: _reply()
		2: _link()
		3: _file()
		4: _sort()
		5: _incident()

func _pass() -> void:
	for i: int in 14:
		var y: int = roundi(2+sin(i*PI/13)*5)
		_box(i*12,y,12,1,SKY)
		for j: int in 4:
			_box(i*12+j+2,y+j*2,8-j*2,2,[GOLD,RED,TEAL][i%3])
	var top: float = 18+_bob
	_tile(14,top,74,34,GOLD if slot==0 else TEAL)
	_box(17,top+3,53,27,PAPER)
	for i: int in 6: _box(72,top+3+i*5,1,3,INK)
	for i: int in 4: _box(76+i*3,top+5,1,23,INK)
	_caption(44,top+14,"FAIR" if slot==0 else "TEAM",INK,12)
	_caption(44,top+25,"PASS" if slot==0 else "FORM",INK,11)
	_disc(119,33,20,NIGHT)
	_disc(119,33,18,RED if marked else TEAL)
	_disc(119,33,15,PAPER)
	for i: int in 12:
		var tick: Vector2 = Vector2.from_angle(i*TAU/12)*13
		_box(118+tick.x,32+tick.y,2,2,INK)
	var minute: float = -PI/2
	if marked and not SettingsService.reduced_motion: minute += TAU*_travel
	draw_line(Vector2(119,33),Vector2(119,33)+Vector2.from_angle(minute)*11,INK,2)
	draw_line(Vector2(119,33),Vector2(126,37) if slot else Vector2(112,29),INK,2)
	_disc(119,33,2,RED)
	if marked or slot:
		_tile(100,46,40,13,RED if marked else TEAL)
		_caption(120,56,"10 MIN" if marked else "4 PM",NIGHT)

func _reply() -> void:
	var compare: bool = opened or slot==1
	var color: Color = GOLD if slot==0 else TEAL
	_tile(9,17,43,32,BLUE)
	_disc(30,27,6,PAPER)
	_box(20,36,21,8,PAPER)
	_box(23,34,15,3,PAPER)
	if not compare:
		_mail(81,32+_bob,PAPER)
		_tile(107,19,40,27,INK,SKY)
		_caption(127,38,"?",SKY,18)
		return
	for i: int in 2:
		var y: int = 16+i*30
		var hot: bool = done and i==1
		_trail(Vector2(50,33),Vector2(99,y),color if hot else Color("7594BF"))
		_tile(97,y-11,64,23,color if hot else INK, color if hot else SKY)
		_caption(129,y+3,["School","Passes"][i] if slot==0 else ["Email","Contacts"][i],NIGHT if hot else PAPER,11)
	var end: int = 46 if done else (16 if choice>=0 else 32)
	var t: float = _travel if choice>=0 else 0.58
	_mail(57+t*26,32+(end-32)*t+_bob,PAPER)

func _link() -> void:
	_tile(9,11,148,40,Color("3150A2"))
	_box(12,21,142,26,PAPER)
	for i: int in 3: _box(14+6*i,14,3,3,[RED,GOLD,TEAL][i])
	var host: String = "School portal"
	if slot: host = "vote.schoo1" if done else "Vote online"
	elif opened: host = "desk.example" if done else "Link preview"
	_caption(62,37,host,INK,12)
	_box(24,40,76,1,BLUE)
	var x: float = lerpf(114,130,_travel)
	if not done and choice < 0: x += _bob
	for i: int in 7: _box(x+10+i*2,41+i*2,6,6,INK)
	for i: int in 6: _box(x+12+i*2,42+i*2,3,4,GOLD)
	_disc(x,32,17,NIGHT)
	_disc(x,32,15,TEAL if done else GOLD)
	_disc(x,32,13,INK)
	if done:
		_caption(x,36,"1" if slot else "desk",SKY,11)
	else:
		_caption(x,36,"?",PAPER,14)

func _file() -> void:
	var peel: float = _travel if opened or slot else 0
	var x: float = 84-peel*33
	if peel>0:
		_tile(x+9+peel*21,18,55,30,RED if done else GOLD)
		_caption(x+37+peel*21,37,".docm" if slot else ".exe",NIGHT,13)
	_tile(x-22,7,44,49,PAPER)
	_box(x+9,7,13,12,Color("C8B994"))
	_box(x-15,14,19,3,BLUE)
	_box(x-15,21,29,2,Color("688BAA"))
	_box(x-15,26,24,2,Color("688BAA"))
	_tile(x-27,32,45,17,BLUE)
	_caption(x-5,44,"DOC" if slot else "PDF",Color.WHITE,12)

func _sort() -> void:
	var picked: bool = choice>=0
	for i: int in 3:
		var x: int = 32+52*i
		var color: Color = [SKY,GOLD,RED][i]
		_tile(x-21,28,42,26,INK,color)
		_box(x-17,32,34,5,NIGHT)
		_caption(x,49,["Keep","Verify","Report"][i],color)
	var move: float = _travel if picked else 0
	var x: float = 84+(choice-1)*52*move
	var y: float = 13+16*move+_bob
	_mail(x,y,PAPER)
	if picked and _travel>0.8:
		_disc(x+11,y-4,6,JADE if done else RED)
		_caption(x+11,y-1,"+" if done else "x",INK)

func _incident() -> void:
	var phone: bool = slot==3
	var sent: bool = slot==2
	var x: int = 58 if phone else 39
	_tile(x-23,6,46,52,INK,SKY)
	_box(x-20,11,40,40,Color("294685"))
	_box(x-7,54,14,1,PAPER)
	if phone and done:
		_caption(x,25,"Login",PAPER)
		_tile(x-17,29,34,16,RED)
		_caption(x,40,"Denied",NIGHT)
	elif phone:
		_caption(x,26,"Login?",PAPER)
		_tile(x-16,33,13,12,RED)
		_tile(x+3,33,13,12,TEAL)
		_caption(x-10,42,"x",INK)
		_caption(x+10,42,"+",INK)
	else:
		_disc(x,22,6,SKY)
		if done:
			_caption(x,38,"Reset" if sent else "Closed",PAPER)
		else:
			_box(x-14,32,28,8,PAPER)
		if sent and not done:
			for i: int in 5: _box(x-11+i*5,35,3,3,INK)
		_box(x-9,44,18,4,TEAL)
	if slot==0:
		for n: int in 2:
			_trail(Vector2(62,32),Vector2(103,16+n*30),SKY)
			_tile(101,7+n*29,52,19,INK,SKY)
			_caption(127,20+n*29,"Closed" if n==0 else "Sent",PAPER)
		return
	_trail(Vector2(x+24,32),Vector2(112,32),SKY)
	if sent and not done:
		for i: int in 3: _box(68+_travel*28+i*5,29,3,6,GOLD)
	_disc(128,32,20,NIGHT)
	_disc(128,32,18,JADE if done else (GOLD if sent or phone else SKY))
	_disc(128,32,15,INK)
	if done and phone:
		_box(118,29,21,6,RED)
	elif done:
		draw_polyline(PackedVector2Array([Vector2(119,31),Vector2(126,38),Vector2(138,25)]),SKY,4)
	else:
		_caption(128,38,"!" if sent or phone else "x",PAPER,18)

