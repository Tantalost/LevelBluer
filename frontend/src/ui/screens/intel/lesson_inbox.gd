extends HBoxContainer
## Practice only. The player owns the in-memory case and all graded transitions.
signal changed
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const Study: GDScript = preload("res://src/ui/screens/intel/lesson_study_content.gd")
const PC: GDScript = preload("res://src/ui/screens/intel/lesson_pc_shell.gd")
const Illustration: GDScript = preload("res://src/ui/screens/intel/lesson_illustration.gd")
const PAPER: Color = Color("F3ECD6")
const INK: Color = Color("101623")
const CYAN: Color = Color("4FE0D4")
const GOLD: Color = Color("FFB648")
const NAVY: Color = Color("0A1730")
var index: int
var progress: Dictionary
var case_data: Dictionary
var message: Dictionary
var _face: TextureRect
var _expression: String
var _motion: Tween
var _mail: VBoxContainer
var _coach: VBoxContainer
var _compact: bool
var _unit: float

class SignalMeter extends Control:
	var time: float = 0.0
	func _process(delta: float) -> void:
		if not is_visible_in_tree() or SettingsService.reduced_motion: return
		time += delta
		queue_redraw()
	func _draw() -> void:
		for i: int in 14:
			var amplitude: float = (0.18+0.72*absf(sin(i*0.6+time*5.0)*cos(i*0.47-time*2.5)))
			var x: float = size.x*(i+0.5)/14.0
			draw_line(Vector2(x,size.y*(0.5-amplitude*0.5)),Vector2(x,size.y*(0.5+amplitude*0.5)),CYAN,3)

func setup(lesson: int, session: Dictionary) -> void:
	index = lesson
	progress = session
	case_data = Study.INBOX[index]
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	AssetManager.sync_finished.connect(_assets_ready)
	PlayerManager.handler_appearance_changed.connect(_portrait)
	visibility_changed.connect(_animate_entry)
	refresh_layout()

func refresh_layout() -> void:
	var physical: float = maxf(0.5,get_viewport().get_final_transform().get_scale().y)
	var small: bool = get_window().size.y < 510
	if _unit == physical and small == _compact: return
	_unit = physical
	_compact = small
	_render()

func _assets_ready(_ok: bool) -> void:
	_portrait()

func _portrait() -> void:
	if not is_instance_valid(_face): return
	_face.texture = AssetManager.get_texture(PC.HANDLER_CRT_ASSETS[_expression])
	if _face.texture == null:
		_face.texture = AssetManager.get_handler_texture("npc_calm",PlayerManager.handler_appearance)
	_face.visible = _face.texture != null

func _panel(parent: Control, fill: Color, edge: Color, pad: int) -> PanelContainer:
	var panel: PanelContainer = UI.panel(parent,fill)
	var style: StyleBoxFlat = UI.box(fill,edge,pad)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel",style)
	return panel

func _pane(fill: Color, edge: Color, ratio: float) -> VBoxContainer:
	var panel: PanelContainer = _panel(self,fill,edge,10 if _compact else 22)
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	var col: VBoxContainer = UI.scroll_column(panel)
	col.size_flags_vertical = SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation",7 if _compact else 14)
	return col

func _label(parent: Control, text: String, pixels: int, color: Color) -> Label:
	var line: Label = UI.label(text,maxi(pixels,ceili(16/_unit)),color)
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(line)
	return line

func _action(parent: Control, text: String, call: Callable, bright: bool = false) -> Button:
	var button: Button = UI.button(text,call)
	var background: Color = Color("FFFDF4") if bright else Color("10284B")
	var ink: Color = INK if bright else PAPER
	button.custom_minimum_size = Vector2(0,ceilf(48/_unit))
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size",maxi(25,ceili(16/_unit)))
	button.add_theme_color_override("font_color",ink)
	var normal: StyleBoxFlat = UI.box(background,Color("477A88") if bright else Color("39738B"),9)
	normal.border_width_left = 6
	normal.set_corner_radius_all(7)
	button.add_theme_stylebox_override("normal",normal)
	parent.add_child(button)
	return button

func _render() -> void:
	if _motion != null: _motion.kill()
	UI.clear(self)
	var slot: int = progress.step
	# Visit both outcomes, starting with the version the learner picked.
	if index == 5 and progress.reverse and slot in [1,2]: slot = 3-slot
	message = case_data.mail[slot]
	var done: bool = progress.done
	var miss: bool = progress.miss >= 0
	var reveal: bool = message.has("inspect") and not progress.opened
	var transfer: bool = progress.step == case_data.mail.size()-1
	var in_mail: bool = not transfer and index < 4
	add_theme_constant_override("separation",12 if _compact else 22)
	_mail = _pane(PAPER,Color("D6CCA8"),1.15)
	_coach = _pane(NAVY,GOLD if miss else CYAN,1.0)
	_mail.name = "Message"
	_coach.name = "Handler"
	var bar: HBoxContainer = HBoxContainer.new()
	_mail.add_child(bar)
	var icon: IntelPixelIcon = IntelPixelIcon.new()
	icon.kind = IntelPixelIcon.Kind.ENVELOPE
	icon.ink_override = INK
	icon.custom_minimum_size = Vector2(36,32)
	bar.add_child(icon)
	var tag: String = "NEW CASE" if transfer else "FAIR INBOX"
	if index == 5 and progress.step == 2: tag = "OTHER OUTCOME"
	_label(bar,"  %s    /    %02d OF %02d" % [tag,progress.step+1,case_data.mail.size()],21,Color("245963"))
	for number: int in case_data.mail.size():
		var pip: ColorRect = ColorRect.new()
		pip.custom_minimum_size = Vector2(24,10)
		pip.size_flags_vertical = SIZE_SHRINK_CENTER
		pip.color = Color("167463") if number < progress.step or (number == progress.step and done) else (Color("2E6BFF") if number == progress.step else Color("C8C5B1"))
		bar.add_child(pip)
	var divider: ColorRect = ColorRect.new()
	divider.custom_minimum_size.y = 3
	divider.color = Color("B9B99F")
	_mail.add_child(divider)
	# Put the picture opposite the answers, keeping the full touch area for every choice.
	var art: Illustration = Illustration.new()
	art.setup(index,slot,progress,message)
	art.custom_minimum_size.y = (162 if done else 198) if _compact else (200 if done else 218)
	if in_mail:
		_coach.add_child(art)
	else:
		_mail.add_child(art)
	_label(_mail,message.subject,34,INK)
	_label(_mail,"From   "+str(message.from),22,Color("245963"))
	if message.has("body") and not (progress.opened and message.has("record")):
		_label(_mail,message.body,26,INK)
	if reveal:
		var inspect: Button = _action(_mail,message.inspect,_inspect,true)
		inspect.name = "Inspect"
	elif message.has("record"):
		var record: Label = _label(_mail,message.record,24,Color("09548A"))
		record.add_theme_font_override("font",ThemeDB.fallback_font)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	_coach.add_child(row)
	_face = TextureRect.new()
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.custom_minimum_size = Vector2(82,104) if _compact else Vector2(112,156)
	row.add_child(_face)
	_expression = "concerned" if miss else ("smiling" if done else ("thinking" if transfer else "talking"))
	_portrait()
	var words: VBoxContainer = UI.column(row,6)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	var heading: String = "HANDLER"
	if miss: heading = "CHECK AGAIN"
	elif done: heading = "EVIDENCE LOGGED"
	elif transfer: heading = "YOUR TURN"
	elif index == 4: heading = "INBOX TRIAGE"
	var channel: HBoxContainer = HBoxContainer.new()
	words.add_child(channel)
	_label(channel,heading,22,GOLD if miss else CYAN)
	if not _compact:
		var meter: SignalMeter = SignalMeter.new()
		meter.custom_minimum_size = Vector2(75,24)
		meter.mouse_filter = MOUSE_FILTER_IGNORE
		channel.add_child(meter)
	var prompt: String = message.prompt
	if progress.marked: prompt = message.follow
	if reveal: prompt = ["","Where would a reply go?","Where does the button lead?","Is this really a map?"][index]
	if miss:
		prompt = message.why[progress.miss]
		if progress.marked: prompt = "Which line sets a time limit on your decision?"
	elif done:
		prompt = message.lesson if message.has("lesson") else message.why[message.correct]
	_label(words,prompt,27,PAPER)
	if not reveal:
		var choices: Array = message.get("items",["Keep","Verify separately","Report"])
		if in_mail or not (miss or done):
			var holder: Control = _mail if in_mail else _coach
			if message.get("split",false):
				holder = HBoxContainer.new()
				_mail.add_child(holder)
			for i: int in choices.size():
				var pinned: bool = in_mail and (progress.marked and i == message.correct or done and i == message.get("second",message.correct))
				var button: Button = _action(holder,choices[i],_pick.bind(i),in_mail)
				button.name = "Evidence%d" % i
				if message.get("split",false):
					button.size_flags_stretch_ratio = maxf(5,str(choices[i]).length())
					button.alignment = HORIZONTAL_ALIGNMENT_CENTER
					button.add_theme_font_override("font",ThemeDB.fallback_font)
				button.disabled = miss or done or pinned
				if in_mail:
					if done or miss:
						button.custom_minimum_size.y = ceilf(34/_unit)
					button.add_theme_stylebox_override("disabled",UI.box(Color("153B37") if pinned else Color("E2DDC9"),Color("38797A"),9))
					button.add_theme_color_override("font_disabled_color",CYAN if pinned else INK)
	if miss:
		_action(_coach,"Try again",_retry).name = "Retry"
	elif done and transfer:
		var follow: PanelContainer = _panel(_coach,Color("102040"),Color("27506D"),12)
		_label(follow,case_data.next,23,CYAN)
	elif in_mail and not done and message.has("hint"):
		_label(_coach,message.hint if not progress.marked else message.why[message.correct],24,Color("A8C9DC"))
	_animate_entry()
	changed.emit()

func _animate_entry() -> void:
	if is_instance_valid(_mail) and not SettingsService.reduced_motion and is_visible_in_tree():
		var done: bool = progress.done
		var miss: bool = progress.miss >= 0
		if _motion != null: _motion.kill()
		var target: Control = _coach if done or miss or progress.marked else _mail
		_motion = target.create_tween().set_parallel()
		for i: int in target.get_child_count():
			var item: Control = target.get_child(i) as Control
			item.modulate.a = 0.0
			_motion.tween_property(item,"modulate:a",1.0,0.18).set_delay(0.045*i)
		if done or miss:
			_face.pivot_offset = _face.custom_minimum_size*0.5
			_motion.tween_property(_face,"scale",Vector2.ONE,0.27).from(Vector2.ONE*0.84).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _inspect() -> void:
	if progress.opened: return
	progress.opened = true
	AudioManager.play_sfx("command_open")
	_render()

func _retry() -> void:
	progress.miss = -1
	_render()

func _pick(choice: int) -> void:
	if progress.done or progress.miss >= 0: return
	if message.get("branch",false):
		progress.reverse = choice == 1
		_advance()
		return
	if choice != (message.second if progress.marked else message.correct):
		progress.miss = choice
		AudioManager.play_sfx("ui_error")
	elif message.has("second") and not progress.marked:
		progress.marked = true
		AudioManager.play_sfx("command_snap")
	else:
		progress.done = true
		AudioManager.play_sfx("ui_success")
	_render()

func _advance() -> void:
	progress.step += 1
	progress.opened = false
	progress.marked = false
	progress.done = false
	progress.miss = -1
	AudioManager.play_sfx("ui_notification")
	_render()

func next_message() -> bool:
	if not progress.done or progress.step+1 >= case_data.mail.size(): return false
	_advance()
	return true
