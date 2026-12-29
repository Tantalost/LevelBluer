extends Control
## A close-up of a saved record. Only the owning phone can award evidence.
signal confirmed(choice: String)
signal inspected(field: String)
signal time_edited(minutes: String, event: String)
signal inbox_requested
signal continued

const UI = preload("res://src/ui/screens/intel/study_ui.gd")
const INK: Color = Color("050b18")
const PANEL: Color = Color("102040")
const LINE: Color = Color("305376")
const WHITE: Color = Color("f3ecd6")
const MUTED: Color = Color("a2bad4")
const CYAN: Color = Color("4fe0d4")
const GOLD: Color = Color("ffb648")
const RED: Color = Color("ff7777")
const FIELDS: Array[String] = ["domain","format","wording","signature"]
const SIDES: Array[Vector2i] = [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
# Four ports clockwise from north. Each tile has exactly two open ports.
const START: Array[int] = [6,12,3,9,5,3,12,5,3,10,6,9]
const OPENINGS: Dictionary = {
	"highlight":["TRACE THE PRESSURE","What makes this offer hard to question?","ui_notification","command_snap"],
	"compare":["INSPECT THE FORGERY","Two messages. Can you spot what changed?","command_open","command_ready"],
	"expand":["TRACE THE PAYOUT","Where does the promise of payment lead?","command_send","command_snap"],
	"case_note":["REWIND THE MORNING","Which records put the emails in order?","ui_transition","command_type"],
}
const COLLECTIONS: Dictionary = {
	"highlight":["PRESSURE PATTERN","Three survey emails linked.","command_type","ui_success"],
	"compare":["FORGERY EXPOSED","A digit replaced the letter in the school address.","command_snap","ui_success"],
	"expand":["DESTINATION REVEALED","The login leads to a different host.","command_send","ui_success"],
	"case_note":["TIMELINE CONFIRMED","Timing alone cannot identify the sender.","ui_transition","ui_success"],
}

var locked: bool = false:
	set(value):
		locked = value
		if value: _held = ""
var _task: String
var _data: Dictionary
var _targets: Dictionary[String, Rect2] = {}
var _held: String = ""
var _unit: float = 1.0
var _small: bool
var _age: float = 0.0
var _feedback: String = ""
var _tone: Color = CYAN
var _selection: Array[int] = []
var _field: int = 0
var _tiles: Array[int] = []
var _turning: int = -1
var _path: Array[int] = []
var _stop: int = 4
var _connected: bool = false
var _traced: bool = false
var _minutes: int = 0
var _from_minutes: float = 0.0
var _event: int = -1
var _dial: Rect2
var _scan: Rect2
var _letter: int = 0
var _centers: Array[PackedFloat32Array] = []
var _finished: bool = false
var _practice: bool = false

# The samples use the same controls as the case. No sample emits evidence to the phone.
func setup_practice(task: String) -> void:
	_practice = true
	var sample: Dictionary
	match task:
		"highlight":
			sample = {"number":1,"subject":"Free club pass","question":"What makes me rush?",
				"parts":["Get a free pass!","Club news","Hello, John.","Claim it in 60 seconds."],"pair":[0,3]}
		"compare":
			_field = 1
			sample = {"flags":[],"seen":[],"change":10,"samples":[
				["club@campus.example","club@campu5.example"],["[Club]","[Club]"]]}
		"expand":
			sample = {"short":"https://short.example/club","destination":"https://tickets.example/club",
				"display":"club.example","host":"tickets.example"}
		"case_note":
			sample = {"minutes":0,"event":-1,"records":[
				{"time":"08:37:00","label":"Club chat opened"},
				{"time":"08:39:00","label":"Pass request sent"},
				{"time":"08:39:50","label":"Member last seen"},
				{"time":"08:40:00"}]}
	setup(task,sample,false)
	name = "PracticeBoard"
	if task == "expand":
		_tiles.assign([6,12,3,9,5,10,5,10,3,10,6,9])
		_trace()
	confirmed.connect(func(_choice: String) -> void:
		AudioManager.play_sfx("ui_confirm")
		finish())

func setup(task: String, data: Dictionary, complete: bool) -> void:
	_task = task
	_data = data
	_finished = complete
	_tiles.assign(START)
	if task == "expand":
		_traced = complete
		if complete: _tiles.assign([6,6,12,9,10,9,3,10,3,10,6,9])
		_trace()
	elif task == "case_note":
		_minutes = clampi(int(data.minutes),0,5)
		_from_minutes = _minutes
		_event = int(data.event)
	elif task == "compare":
		_letter = int(data.change) if "domain" in data.flags else 4
	name = "InvestigationPuzzle"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	queue_redraw()

func feedback(message: String, tone: Color = RED) -> void:
	_feedback = message
	_tone = tone
	_age = 0.0
	queue_redraw()

func finish() -> void:
	_finished = true
	feedback("",CYAN)

func _process(delta: float) -> void:
	if locked or not is_visible_in_tree() or SettingsService.reduced_motion: return
	_age += delta
	if _age < 0.6 or (_practice and not _finished) or (_task == "expand" and not _path.is_empty()) or (_task == "compare" and _field != 0 and not _finished):
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if locked or event.device == InputEvent.DEVICE_ID_EMULATION: return
	if event is InputEventScreenTouch and event.index != 0: return
	if event is InputEventScreenDrag and event.index != 0: return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return
		var point: Vector2 = event.position / _unit
		if event.pressed:
			_held = _at(point)
			if _held == "dial" or _held.begins_with("lens") or _held.begins_with("glass"): _drag(point)
		else:
			var start: String = _held
			_held = ""
			if start != "" and start == _at(point) and not event.canceled: _activate(start)
		accept_event()
	elif (event is InputEventScreenDrag or event is InputEventMouseMotion) and not _held.is_empty():
		_drag(event.position / _unit)
		accept_event()

func _at(point: Vector2) -> String:
	for key: String in _targets:
		if _targets[key].has_point(point): return key
	return ""

func _drag(point: Vector2) -> void:
	if _finished and not _held.begins_with("lens"): return
	if _held == "dial":
		var v: Vector2 = point - _dial.get_center()
		if v.length() < _dial.size.y * 0.16: return
		var tick: int = posmod(roundi((-v.angle()-PI*0.5)*6.0/TAU),6)
		if _minutes != tick:
			_minutes = tick
			_from_minutes = tick
			_save_time()
	elif _held.begins_with("glass"):
		var centers: PackedFloat32Array = _centers[int(_held.right(1))]
		var nearest: int = 0
		for i: int in centers.size():
			if absf(point.x-centers[i]) < absf(point.x-centers[nearest]): nearest = i
		# Snap within a fingertip of the changed glyph.
		if absf(point.x-centers[_data.change]) <= 24: nearest = _data.change
		_letter = nearest
		feedback("")
	elif _held.begins_with("lens"):
		var index: int = clampi(floori((point.x-_scan.position.x)*4.0/_scan.size.x),0,3)
		if index == _field or (_practice and index != 0): return
		_field = index
		feedback("")
		inspected.emit(FIELDS[index])

func _save_time() -> void:
	feedback("")
	var label: String = "" if _event < 0 else str(_data.records[_event].label)
	time_edited.emit(str(_minutes),label)

func _activate(key: String) -> void:
	if locked: return
	if _practice:
		# Ignore a second tap on the previous step before the board redraws.
		if not _targets.has(key): return
		_targets.clear()
		queue_redraw()
	_turning = -1
	_from_minutes = _minutes
	if key == "next":
		continued.emit()
		return
	if key == "inbox":
		inbox_requested.emit()
		return
	if _finished or key == "dial" or key.begins_with("lens") or key.begins_with("glass"): return
	feedback("")
	if key == "check":
		match _task:
			"highlight":
				var match_pair: bool = _selection.has(_data.pair[0]) and _selection.has(_data.pair[1])
				if not match_pair:
					_selection.clear()
					feedback(_data.retry)
				confirmed.emit("request" if match_pair else "unrelated")
			"compare":
				if _field == 0 and _letter != _data.change:
					feedback("These letters match. Slide along the address to compare the rest.",GOLD)
				else: confirmed.emit(FIELDS[_field])
			"expand":
				if _connected:
					_traced = true
					AudioManager.play_sfx("ui_confirm")
				else: feedback("The trace stops at the amber port. Turn that tile or its neighbor.")
			"case_note": confirmed.emit("prize")
		return
	AudioManager.play_sfx("ui_click")
	match _task:
		"highlight":
			var index: int = key.to_int()
			if _selection.has(index): _selection.erase(index)
			elif _selection.size() < 2: _selection.append(index)
			else: feedback("Tap a lit phrase to release it first.",GOLD)
		"expand":
			if _traced:
				if key == "host": confirmed.emit("payout")
				else: feedback("That was the label in the email. Read the host after http:// in the trace.")
				return
			if key == "reset": _tiles.assign(START)
			else:
				var index: int = key.to_int()
				_turning = index
				_tiles[index] = ((_tiles[index] << 1) & 15) | (_tiles[index] >> 3)
			_trace()
		"case_note":
			if key in ["minus","plus"]: _minutes = clampi(_minutes + (1 if key == "plus" else -1),0,5)
			else: _event = key.to_int()
			_save_time()

func _trace() -> void:
	_path.clear()
	_connected = false
	var cell: Vector2i = Vector2i(0,1)
	var entry: int = 3
	while cell.x >= 0 and cell.x < 4 and cell.y >= 0 and cell.y < 3:
		var i: int = cell.x + 4 * cell.y
		_stop = i
		if _path.has(i) or (_tiles[i] & (1 << entry)) == 0: return
		_path.append(i)
		for side: int in 4:
			if side == entry or (_tiles[i] & (1 << side)) == 0: continue
			cell += SIDES[side]
			entry = (side+2)%4
			break
	_connected = cell == Vector2i(4,1)

# Layout is in physical pixels on compact screens and logical pixels above 720p.
func _draw() -> void:
	if _task.is_empty() or size.x < 1 or size.y < 1: return
	_unit = 1.0 / clampf(get_viewport().get_final_transform().get_scale().y,0.25,1.0)
	draw_set_transform(Vector2.ZERO,0,_unit*Vector2.ONE)
	var area: Rect2 = Rect2(Vector2.ZERO,size / _unit)
	_small = area.size.y < 350 or area.size.x < 930
	_targets.clear()
	draw_rect(area,INK)
	for x: int in range(0,int(area.size.x),32):
		draw_line(Vector2(x,0),Vector2(x,area.end.y),Color("10203a"))
	for y: int in range(0,int(area.size.y),32):
		draw_line(Vector2(0,y),Vector2(area.end.x,y),Color("10203a"))
	draw_rect(area,LINE,false,2)
	var pad: float = 7 if _small else 20
	var body: Rect2 = area.grow(-pad)
	var footer: Rect2 = Rect2(body.position.x,body.end.y-(48 if _small else 64),body.size.x,48 if _small else 64)
	body.size.y = footer.position.y - body.position.y - pad
	match _task:
		"highlight": _phrases(body,footer)
		"compare": _compare(body,footer)
		"expand": _route(body,footer)
		"case_note": _clock(body,footer)

func _box(r: Rect2, fill: Color, edge: Color, cut: float = 9.0) -> void:
	var a: Vector2 = r.position
	var b: Vector2 = r.end
	var points: PackedVector2Array = PackedVector2Array([a,Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),b,Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut),a])
	draw_colored_polygon(points,fill)
	draw_polyline(points,edge,1.5,true)

func _text(r: Rect2, value: String, tint: Color = WHITE, px: int = 21, centered: bool = false, font: Font = UI.FONT) -> void:
	# Render glyphs at the actual canvas size so compact screens retain their strokes.
	r = Rect2(r.position*_unit,r.size*_unit)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	var fs: int = roundi(px*_unit)
	var bounds: Vector2 = font.get_multiline_string_size(value,align,r.size.x,fs)
	while fs > 13*_unit and (bounds.y > r.size.y + 1 or bounds.x > r.size.x+1):
		fs -= 1
		bounds = font.get_multiline_string_size(value,align,r.size.x,fs)
	var origin: Vector2 = r.position + Vector2(0,(r.size.y-bounds.y)*0.5 + font.get_ascent(fs))
	draw_multiline_string(font,origin.round(),value,align,r.size.x,fs,-1,tint)
	draw_set_transform(Vector2.ZERO,0,_unit*Vector2.ONE)

func _button(key: String, r: Rect2, caption: String, enabled: bool = true, primary: bool = false) -> void:
	if enabled: _targets[key] = r
	var accent: Color = CYAN if enabled else LINE
	_box(r,accent if enabled and primary else PANEL,accent)
	_text(r.grow(-3),caption,INK if enabled and primary else WHITE if enabled else MUTED,17 if _small else 23,true)

func _footer(r: Rect2, help: String, action: String, enabled: bool = true, extra: String = "") -> void:
	if _practice:
		_coach(r,action)
		return
	var width: float = r.size.x * 0.24
	if not extra.is_empty():
		var other: Rect2 = Rect2(r.position,Vector2(width*0.6,r.size.y))
		_button(extra,other,extra.capitalize())
		r.position.x += other.size.x + 10
		r.size.x -= other.size.x + 10
	var info: Rect2 = Rect2(r.position,Vector2(r.size.x-width-12,r.size.y))
	var color: Color = _tone if not _feedback.is_empty() else CYAN
	_box(info,Color("0a1730"),LINE)
	draw_rect(Rect2(info.position,Vector2(4,info.size.y)),color)
	_text(info.grow_individual(-12,0,-6,0),help if _feedback.is_empty() else _feedback,color,16 if _small else 21)
	_button("next" if _finished else "check",Rect2(r.end.x-width,r.position.y,width,r.size.y),action,enabled,true)

func _coach(bar: Rect2, action: String) -> void:
	var step: int = 0
	var cues: Array[String]
	var keys: Array[String]
	match _task:
		"highlight":
			keys = ["0","3","check"]
			cues = ["Tap the offer to start a connection.","Tap the deadline to link it to the offer.",
				"The line joins your clues. Tap Link clues.","The reward gets your attention. The deadline rushes you."]
			step = _selection.size()
		"compare":
			keys = ["lens0","glass1","check"]
			cues = ["These prefixes match. Tap Sender to compare addresses.",
				"Tap the 5 in the new address or slide the lens over it.",
				"A 5 replaced the S. Tap Flag change.","Compare the other tabs too. Flag only differences."]
			step = 0 if _field == 1 else 2 if _letter == _data.change else 1
		"expand":
			keys = ["4","6","check","host"]
			cues = ["Tap the first tile to turn it toward the cyan line.","Follow the light. Turn the next broken tile.",
				"The path is complete. Tap Run trace.","Tap the site after https:// in the revealed link.",
				"Check the destination before trusting the link label."]
			step = 3 if _traced else 2 if _connected else 1 if not _path.is_empty() else 0
		"case_note":
			keys = ["plus","1","check"]
			cues = ["Tap + to rewind one minute from 08:40.","Tap the pass request that matches 08:39.",
				"Tap Save gap to record the interval.","One minute passed. A last-seen time cannot tell us who replied."]
			step = 2 if _event == 1 else 1 if _minutes == 1 else 0
	var target: String = "next" if _finished else keys[step]
	var width: float = bar.size.x * 0.24
	var button: Rect2 = Rect2(bar.end.x-width,bar.position.y,width,bar.size.y)
	var has_action: bool = target in ["check","next"]
	if has_action: _button(target,button,"Start case" if _finished else action,true,true)
	var focus: Rect2 = _targets[target]
	_targets.clear()
	_targets[target] = focus
	var info: Rect2 = bar
	if has_action: info.size.x -= width + 10
	_box(info,Color("0A1730"),CYAN if _finished else GOLD)
	var label: Rect2 = Rect2(info.position,Vector2(104 if _small else 156,info.size.y))
	_box(label,CYAN if _finished else GOLD,INK)
	_text(label,"Ready" if _finished else "Guide %d/%d" % [step+1,keys.size()],INK,16 if _small else 21,true)
	_text(info.grow_individual(-label.size.x-10,0,-6,0),cues.back() if _finished else cues[step],WHITE,16 if _small else 22)
	if _finished: return
	var alpha: float = 1.0 if SettingsService.reduced_motion else 0.8+0.2*cos(_age*5)
	var arm: float = minf(16,focus.size.y*0.25)
	for dir: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var corner: Vector2 = focus.get_center()+dir*(focus.size*0.5-Vector2.ONE*2)
		draw_polyline(PackedVector2Array([corner-Vector2(dir.x*arm,0),corner,corner-Vector2(0,dir.y*arm)]),Color(GOLD,alpha),4)

func _phrases(r: Rect2, bar: Rect2) -> void:
	var source: Rect2 = Rect2(r.position,Vector2(r.size.x*0.3,r.size.y))
	_box(source,Color("102040"),LINE)
	var p: float = 10 if _small else 20
	var x: float = source.position.x+p
	var w: float = source.size.x-2*p
	var icon: Rect2 = Rect2(x,source.position.y+p,30,20)
	draw_rect(icon,CYAN,false,2)
	draw_polyline(PackedVector2Array([icon.position,icon.get_center()+Vector2(0,2),Vector2(icon.end.x,icon.position.y)]),CYAN,2)
	_text(Rect2(x+40,icon.position.y,w-40,22),"MAIL   /   %02d" % int(_data.number),CYAN,16)
	_text(Rect2(x,icon.end.y+4,w,source.size.y*0.31),_data.subject,WHITE,18 if _small else 28)
	_text(Rect2(x,source.position.y+source.size.y*0.58,w,source.size.y*0.36),_data.question,GOLD,16 if _small else 23)
	var space: float = 16 if _small else 32
	var start: Vector2 = Vector2(source.end.x+space,r.position.y)
	var cell: Vector2 = (r.end-start-Vector2.ONE*space)*0.5
	var pins: PackedVector2Array = []
	for i: int in 4:
		var tile: Rect2 = Rect2(start+Vector2(i%2,i/2)*(cell+Vector2.ONE*space),cell)
		_targets[str(i)] = tile
		var chosen: bool = i in _selection
		var color: Color = CYAN if chosen else LINE
		_box(tile,Color("153b37") if chosen else PANEL,color)
		var pin: Vector2 = Vector2(tile.end.x if i%2==0 else tile.position.x,tile.get_center().y)
		draw_circle(pin,6,INK)
		draw_circle(pin,5,color,false,2)
		if chosen: pins.append(pin)
		var pad: float = 11 if _small else 22
		_text(tile.grow_individual(-pad,-2,-pad,-2),_data.parts[i],CYAN if chosen else WHITE,17 if _small else 24,true)
		if chosen: draw_rect(Rect2(tile.position,Vector2(tile.size.x-10,3)),CYAN)
	if pins.size() == 2:
		var mid: float = start.x+cell.x+space*0.5
		var points: PackedVector2Array = [pins[0],Vector2(mid,pins[0].y),Vector2(mid,pins[1].y),pins[1]]
		draw_polyline(points,Color(CYAN,0.2),8)
		draw_polyline(points,CYAN,3)
		if not SettingsService.reduced_motion:
			var t: float = minf(_age*6.0,2.99)
			draw_circle(points[int(t)].lerp(points[int(t)+1],fmod(t,1)),4,WHITE)
	var help: String = ["Tap a phrase to start the connection.","Now tap the phrase that goes with it.","Check the pair or tap a phrase to change it."][_selection.size()]
	_footer(bar,help,"Link clues",pins.size()==2,"inbox")

func _compare(r: Rect2, bar: Rect2) -> void:
	var tabs: float = 48 if _small else 66
	_scan = Rect2(r.position,Vector2(r.size.x,tabs))
	var field: String = FIELDS[_field]
	for i: int in 4:
		var part: Rect2 = Rect2(_scan.position+Vector2(r.size.x*i/4,0),Vector2(r.size.x/4,tabs))
		var saved: bool = FIELDS[i] in _data.flags
		_targets["lens"+str(i)] = part
		var label: String = ["Sender","Prefix","Wording","Signature"][i]
		_box(part.grow_individual(-2,0,-2,0),Color("153b37") if i==_field else PANEL,CYAN if i==_field else LINE)
		_text(part,("✓ " if saved else "")+label,CYAN if saved or i==_field else WHITE,17 if _small else 24,true)
		if FIELDS[i] in _data.seen: draw_circle(part.get_center()+Vector2(0,tabs/2-6),2.5,CYAN)
	var values: Array = _data.samples[_field]
	_centers.clear()
	for side: int in 2:
		var value: String = values[side]
		var doc: Rect2 = Rect2(r.position.x+side*(r.size.x/2+6),_scan.end.y+9,r.size.x/2-6,r.size.y-tabs-9)
		var tint: Color = CYAN if side==0 else GOLD
		_box(doc,Color("0a1730"),tint)
		var label_height: float = 25 if _small else 56
		_text(Rect2(doc.position,Vector2(doc.size.x,label_height)),"01   /   EARLIER EMAIL" if side==0 else "02   /   NEW EMAIL",tint,14 if _small else 19,true)
		var sample: Rect2 = doc.grow_individual(-8,-label_height,-8,-3)
		var fs: int = 18 if _small else 28
		if _field == 0:
			var font: Font = ThemeDB.fallback_font
			var width: float = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
			fs = mini(fs,floori(fs*sample.size.x/maxf(1,width+4)))
			_text(sample,value,WHITE,fs,true,font)
			var actual: int = roundi(fs*_unit)
			var left: float = sample.get_center().x-font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x/(2*_unit)
			var centers: PackedFloat32Array = []
			for i: int in value.length():
				var advance: float = font.get_string_size(value[i],HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x/_unit
				centers.append(left+advance/2)
				left += advance
			_centers.append(centers)
			var x: float = centers[_letter]
			if not _finished and field not in _data.flags: _targets["glass"+str(side)] = doc
			var focus: Rect2 = Rect2(x-fs*0.45,sample.get_center().y-fs*0.72,fs*0.9,fs*1.44)
			draw_rect(focus,Color(tint,0.13))
			draw_rect(focus,tint,false,2)
			if not _small:
				draw_line(Vector2(x,focus.end.y),Vector2(x,focus.end.y+18),tint,2)
				var lens: Vector2 = Vector2(x,focus.end.y+46)
				draw_circle(lens,28,INK)
				draw_circle(lens,28,tint,false,2,true)
				_text(Rect2(lens-Vector2(23,23),Vector2(46,46)),value[_letter],tint,29,true,font)
		else:
			_text(sample,value,WHITE,fs,true)
		if _field != 0 and not _finished and not SettingsService.reduced_motion:
			var x: float = doc.position.x+fmod(_age*0.42,1.0)*doc.size.x
			draw_line(Vector2(x,doc.position.y+3),Vector2(x,doc.end.y-3),Color(tint,0.18),3)
	var saved_here: bool = field in _data.flags
	var help: String = "Slide or tap across the tabs. Flag only a changed detail."
	if _field == 0:
		help = "Slide or tap along either address to find the changed letter."
		if _letter == _data.change: help = "Earlier email: lowercase L. New email: digit 1."
	if saved_here: help = "Saved. Move the lens to another field."
	if _finished: help = "Three changes saved. Anyone can copy a subject prefix."
	_footer(bar,help,"Continue" if _finished else "Saved" if saved_here else "Flag change",_finished or not saved_here)

func _route(r: Rect2, bar: Rect2) -> void:
	var step: float = minf(r.size.y/3,r.size.x*0.51/4)
	var origin: Vector2 = r.position+Vector2(30,(r.size.y-step*3)/2)
	var wire: float = clampf(step*0.07,3,8)
	var entry: Vector2 = origin+Vector2(0,step*1.5)
	var exit: Vector2 = entry+Vector2(step*4,0)
	draw_line(entry-Vector2(24,0),entry,CYAN,wire)
	draw_circle(entry-Vector2(24,0),6,CYAN)
	draw_line(exit,exit+Vector2(24,0),CYAN if _connected else GOLD,wire)
	draw_circle(exit+Vector2(24,0),6,CYAN if _connected else GOLD)
	for i: int in 12:
		var tile: Rect2 = Rect2(origin+Vector2(i%4,i/4)*step,Vector2.ONE*step)
		if not _traced: _targets[str(i)] = tile
		var active: bool = i in _path
		var stop: bool = not _connected and i == _stop
		var color: Color = CYAN if active else Color("6f8aad")
		_box(tile.grow(-3),Color("0e2a28") if active else PANEL,GOLD if stop else LINE,5)
		var center: Vector2 = tile.get_center()
		var turn: float = 0
		if i == _turning and not SettingsService.reduced_motion:
			turn = -PI*0.5 * pow(maxf(0,1-_age/0.18),3)
		for side: int in 4:
			if (_tiles[i] & (1 << side)) == 0: continue
			var end: Vector2 = center+Vector2(SIDES[side]).rotated(turn)*step*0.5
			draw_line(center,end,Color(color,0.22),wire*2.4)
			draw_line(center,end,color,wire)
		draw_circle(center,wire*1.55,INK)
		draw_circle(center,wire*1.35,color,false,2)
		if active and SettingsService.reduced_motion:
			draw_circle(center,wire*0.8,WHITE)
	if not SettingsService.reduced_motion and not _path.is_empty():
		var t: float = fmod(_age*4,_path.size()+0.5)
		var previous: Vector2 = entry
		for i: int in _path:
			var next: Vector2 = origin+(Vector2(i%4,i/4)+Vector2.ONE*0.5)*step
			if t < 1:
				var dot: Vector2 = previous.lerp(next,t)
				draw_circle(dot,wire*1.8,Color(CYAN,0.3))
				draw_circle(dot,wire*0.85,WHITE)
				break
			t -= 1
			previous = next
	var panel: Rect2 = Rect2(exit.x+42,r.position.y,r.end.x-exit.x-42,r.size.y)
	_box(panel,Color("0a1730"),LINE)
	if _traced and not _finished:
		var row: float = maxf(48,panel.size.y*0.28)
		_text(Rect2(panel.position+Vector2(8,0),Vector2(panel.size.x-16,panel.size.y-2*row)),_data.destination,GOLD,16 if _small else 21,true,ThemeDB.fallback_font)
		for i: int in 2:
			var key: String = "display" if i==0 else "host"
			var option: Rect2 = Rect2(panel.position.x+4,panel.end.y-(2-i)*row,panel.size.x-8,row)
			_targets[key] = option
			_box(option.grow(-2),PANEL,CYAN)
			_text(option,_data[key],WHITE,17 if _small else 22,true,ThemeDB.fallback_font)
		if _practice:
			_coach(bar,"")
			return
		_box(bar,PANEL,GOLD)
		var prompt: String = "Which site would receive the login? Tap the host from the revealed address."
		_text(bar.grow(-3),prompt if _feedback.is_empty() else _feedback,WHITE if _feedback.is_empty() else RED,16 if _small else 22,true)
		return
	var h: float = panel.size.y/4
	var lines: Array[String] = ["01   /   SAVED SHORT LINK",_data.short,"02   /   DESTINATION",_data.destination if _finished else "Trace ready" if _connected else "Hidden"]
	for i: int in 4:
		var rect: Rect2 = Rect2(panel.position.x+10,panel.position.y+h*i,panel.size.x-20,h)
		_text(rect,lines[i],CYAN if i%2==0 else GOLD if i==3 else WHITE,16 if _small else 21,true,UI.FONT if i%2==0 else ThemeDB.fallback_font)
	draw_line(panel.position+Vector2(12,2*h),panel.end-Vector2(12,2*h),LINE)
	var help: String = "Tap tiles to turn the path from the cyan input to the gold exit."
	if _connected: help = "Trace the saved redirect without opening the site."
	if _finished: help = "This host differs from pocketwallet.example. A short link alone proves nothing."
	_footer(bar,help,"Inspect page" if _finished else "Run trace",true,"" if _finished else "reset")

func _clock(r: Rect2, bar: Rect2) -> void:
	var left: float = r.size.x*0.43
	var center: Vector2 = r.position+Vector2(left/2,r.size.y/2)
	var radius: float = minf(r.size.y*0.47,(left-108)*0.5)
	_dial = Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2)
	var sweep: float = 1.0 if SettingsService.reduced_motion else 1-pow(maxf(0,1-_age/0.24),3)
	var angle: float = -PI*0.5-lerpf(_from_minutes,_minutes,sweep)*TAU/6
	draw_circle(center,radius,Color("0a1730"))
	draw_arc(center,radius,0,TAU,90,LINE,2,true)
	draw_arc(center,radius*0.72,0,TAU,90,LINE,1,true)
	draw_arc(center,radius*0.9,angle,-PI*0.5,72,CYAN,5,true)
	for i: int in 60:
		var arm: Vector2 = Vector2.UP.rotated(TAU*i/60)
		draw_line(center+arm*radius*0.96,center+arm*radius*(0.77 if i%10==0 else 0.91),WHITE if i%10==0 else LINE,2)
	draw_circle(center+Vector2.from_angle(angle)*radius*0.9,6,GOLD)
	var arrival: String = _data.records[3].time.left(5)
	var start: int = int(arrival.get_slice(":",1))
	_text(Rect2(center.x-radius*0.60,center.y-radius*0.52,radius*1.2,radius*0.28),arrival,GOLD,14 if _small else 22,true)
	_text(Rect2(center.x-radius*0.67,center.y-radius*0.23,radius*1.34,radius*0.43),"08:%02d" % (start-_minutes),WHITE,23 if _small else 44,true)
	_text(Rect2(center.x-radius*0.60,center.y+radius*0.23,radius*1.2,radius*0.28),"−%d min" % _minutes,CYAN,15 if _small else 23,true)
	if not _finished:
		_button("minus",Rect2(r.position.x,center.y-24,48,48),"−",_minutes>0)
		_button("plus",Rect2(r.position.x+left-48,center.y-24,48,48),"+",_minutes<5)
		_targets.dial = _dial
	for i: int in 3:
		var row: Rect2 = Rect2(r.position.x+left+12,r.position.y+i*r.size.y/3,r.size.x-left-12,r.size.y/3)
		var record: Dictionary = _data.records[i]
		if not _finished: _targets[str(i)] = row
		var active: bool = _event==i
		_box(row.grow(-2),Color("153b37") if active else PANEL,CYAN if active else LINE)
		_text(Rect2(row.position.x+8,row.position.y,row.size.x*0.29,row.size.y),record.time,GOLD,16 if _small else 24)
		_text(row.grow_individual(-row.size.x*0.32,0,-10,0),record.label,CYAN if active else WHITE,16 if _small else 23)
	var help: String = "Rewind from the 08:14 prize email to the earlier email. Turn the dial or tap +."
	if _minutes>0: help = "Pin the earlier email. Match the dial to its timestamp."
	if _finished: help = "Two minutes between emails. A last-seen time cannot identify the sender."
	_footer(bar,help,"Continue" if _finished else "Save gap",_finished or (_event>=0 and _minutes>0))
