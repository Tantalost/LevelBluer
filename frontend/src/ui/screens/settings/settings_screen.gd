extends BaseScreen
## Preference edits live only on this screen. Account actions and offline
## downloads have their own confirmations and never write the settings draft.
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const VoicePack = preload("res://src/gameplay/decision/voice_pack.gd")
const VOICE_SCAN_BUDGET_USEC: int = 4000
const CATEGORIES: Array[String] = ["General","Audio","Accessibility","Account","Extras"]
const INK: Color = Color("050b18")
const CREAM: Color = Color("f3ecd6")
const TEAL: Color = Color("4fe0d4")
const MUTED: Color = Color("a8bdd6")
const RULE: Color = Color("28436b")

@onready var _layout: Control = $SafeAreaContainer/ScreenLayout
@onready var _frame: Panel = _layout.get_node("Frame")
@onready var _rail: VBoxContainer = _layout.get_node("Categories")
@onready var _scroll: ScrollContainer = _layout.get_node("ScrollContainer")
@onready var _content: VBoxContainer = _scroll.get_node("ContentVBox")
@onready var _footer: HBoxContainer = _layout.get_node("AccountFooter")
var _pages: Array[VBoxContainer] = []
var _draft: Dictionary = {}
var _fields: Dictionary[String, HBoxContainer] = {}
var _active: int = 0
var _voice_pack: VoicePack
var _voice_status: Label
var _voice_progress: Label
var _voice_download: Button
var _voice_cancel: Button
var _voice_result: String = ""
var _user: Label
var _feedback_button: Button
var _logout_button: Button

class Mark extends Control:
	var symbol: String
	var tint: Color = TEAL
	func _init(kind: String) -> void:
		symbol = kind
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var u: float = minf(size.x,size.y)/24.0
		draw_set_transform(size*0.5-Vector2(12,12)*u,0.0,Vector2.ONE*u)
		match symbol:
			"General":
				for i: int in 3:
					draw_rect(Rect2(2,5+i*6,20,2),tint)
					draw_rect(Rect2(5 if i!=1 else 14,3+i*6,5,6),tint)
			"Audio":
				for i: int in 5:
					var h: int = [6,13,20,10,16][i]
					draw_rect(Rect2(1+i*4.5,12-h*0.5,3,h),tint)
			"Accessibility":
				draw_circle(Vector2(12,4),3,tint)
				draw_line(Vector2(2,8),Vector2(22,8),tint,3)
				draw_rect(Rect2(10,9,4,6),tint)
				draw_polyline(PackedVector2Array([Vector2(6,22),Vector2(12,13),Vector2(18,22)]),tint,3)
			"Account":
				draw_circle(Vector2(12,7),5,tint)
				draw_rect(Rect2(6,14,12,7),tint)
				draw_rect(Rect2(3,17,18,4),tint)
			"Extras":
				for i: int in 4:
					draw_rect(Rect2(3+10*(i%2),3+10*floori(i/2.0),7,7),tint)
			"Cancel":
				draw_line(Vector2(5,5),Vector2(19,19),tint,3)
				draw_line(Vector2(19,5),Vector2(5,19),tint,3)
			"Confirm":
				draw_polyline(PackedVector2Array([Vector2(2,12),Vector2(9,19),Vector2(22,5)]),tint,3)
			_:
				var diamond: PackedVector2Array = PackedVector2Array([Vector2(12,2),Vector2(22,12),Vector2(12,22),Vector2(2,12),Vector2(12,2)])
				if symbol == "selected": draw_colored_polygon(diamond.slice(0,4),tint)
				else: draw_polyline(diamond,tint,2)

func _ready() -> void:
	AssetManager.bind_texture($Backdrop, "ui_dashboard_scenic")
	_frame.add_theme_stylebox_override("panel",_box(Color("081429"),Color("426599"),2,16))
	_frame.draw.connect(_trim)
	%TitleLabel.add_theme_font_override("font",UI.TITLE)
	%TitleLabel.add_theme_color_override("font_color",CREAM)
	%TitleLabel.add_theme_stylebox_override("normal",_box(Color("102040"),TEAL,2,10))
	_scroll.add_theme_constant_override("scrollbar_h_separation",12)
	_scroll.get_v_scroll_bar().add_theme_stylebox_override("scroll",UI.box(Color("102040"),Color("102040"),4))
	_scroll.get_v_scroll_bar().add_theme_stylebox_override("grabber",UI.box(TEAL,TEAL,4))
	var tabs: ButtonGroup = ButtonGroup.new()
	for i: int in CATEGORIES.size():
		var tab: Button = _button(CATEGORIES[i],_select.bind(i))
		tab.name = CATEGORIES[i]
		tab.toggle_mode = true
		tab.button_group = tabs
		tab.size_flags_vertical = SIZE_EXPAND_FILL
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_child(Mark.new(CATEGORIES[i]))
		_rail.add_child(tab)
		var page: VBoxContainer = UI.column(_content,0)
		page.name = CATEGORIES[i] + "Section"
		_pages.append(page)
	_build_options()
	_build_actions()
	%BackButton.pressed.connect(Router.request_back)
	%ConfirmButton.pressed.connect(_confirm)
	for button: Button in [%BackButton,%ConfirmButton]:
		button.add_child(Mark.new(button.text))
		_style(button,button == %ConfirmButton)
	_layout.resized.connect(_fit)
	get_viewport().size_changed.connect(_fit.call_deferred)
	_fit()
	_select(0)

func _box(fill: Color, border: Color, width: int = 1, corner: int = 4) -> StyleBoxFlat:
	var panel: StyleBoxFlat = UI.box(fill,border,0)
	panel.set_border_width_all(width)
	panel.set_corner_radius_all(corner)
	panel.corner_detail = 1
	panel.shadow_size = 0
	return panel

func _trim() -> void:
	var s: Vector2 = _frame.size
	for sign_x: float in [-1.0,1.0]:
		var x: float = s.x if sign_x > 0 else 0.0
		for y: float in [1.0,s.y-1]:
			_frame.draw_line(Vector2(x-18*sign_x,y),Vector2(x-94*sign_x,y),TEAL,3)
	var y_line: float = _footer.position.y-_frame.position.y-12
	_frame.draw_line(Vector2(24,y_line),Vector2(s.x-24,y_line),RULE,2)

func _style(button: Button, active: bool = false, danger: bool = false) -> void:
	var accent: Color = Color("ff8181") if danger else TEAL
	var ink: Color = INK if active else (accent if danger else CREAM)
	button.add_theme_font_override("font",UI.FONT)
	for state: String in ["normal","hover","pressed","hover_pressed","focus"]:
		var fill: Color = Color("102040") if state=="normal" else Color("173058")
		var border: Color = RULE if state=="normal" and not danger else accent
		button.add_theme_stylebox_override(state,_box(TEAL if active else fill,accent if active else border,2,7))
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",ink)
	button.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	button.add_theme_font_size_override("font_size",27)
	button.focus_mode = FOCUS_ALL

func _button(caption: String, callback: Callable) -> Button:
	var b: Button = Button.new()
	b.text = caption
	b.pressed.connect(callback)
	_style(b)
	return b

func _select(index: int) -> void:
	_active = index
	for i: int in _pages.size():
		var chosen: bool = i==index
		_pages[i].visible = chosen
		var button: Button = _rail.get_child(i) as Button
		button.set_pressed_no_signal(chosen)
		_style(button,chosen)
		var mark: Mark = button.get_child(0) as Mark
		mark.tint = INK if chosen else TEAL
		mark.queue_redraw()
	_scroll.scroll_vertical = 0
	_fit()

func _row(index: int, title: String, hint: String, control: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	_pages[index].add_child(row)
	var copy: VBoxContainer = UI.column(row,4)
	copy.size_flags_horizontal = SIZE_EXPAND_FILL
	copy.size_flags_vertical = SIZE_SHRINK_CENTER
	copy.add_child(UI.label(title,28,CREAM))
	if not hint.is_empty(): copy.add_child(UI.label(hint,22,MUTED))
	control.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(control)
	var rule: ColorRect = ColorRect.new()
	rule.color = RULE
	rule.custom_minimum_size.y = 1
	_pages[index].add_child(rule)

func _radio(key: String, options: Array[String], values: Array) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = key
	_fields[key] = row
	row.add_theme_constant_override("separation",4)
	var group: ButtonGroup = ButtonGroup.new()
	for i: int in options.size():
		var option: Button = Button.new()
		option.text = options[i]
		option.toggle_mode = true
		option.button_group = group
		option.size_flags_horizontal = SIZE_EXPAND_FILL
		option.add_theme_font_override("font",UI.FONT)
		option.add_theme_font_size_override("font_size",25)
		option.set_meta("value",values[i])
		option.pressed.connect(_choose.bind(key,values[i]))
		var dot: Mark = Mark.new("empty")
		option.add_child(dot)
		row.add_child(option)
		for state: String in ["normal","pressed","hover","hover_pressed","focus"]:
			var selected: bool = state.contains("pressed")
			var box: StyleBoxFlat = _box(Color("153b37") if selected else Color.TRANSPARENT, TEAL if selected else Color.TRANSPARENT,1,6)
			box.content_margin_left = 29
			option.add_theme_stylebox_override(state,box)
			option.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",TEAL if selected else CREAM)
		option.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		option.toggled.connect(_dot.bind(dot))
	return row

func _dot(selected: bool, dot: Mark) -> void:
	dot.symbol = "selected" if selected else "empty"
	dot.tint = TEAL if selected else MUTED
	dot.queue_redraw()

func _toggle(index: int, key: String, title: String, hint: String) -> void:
	_row(index,title,hint,_radio(key,["Off","On"],[false,true]))

func _volume(key: String, title: String, id: String) -> void:
	var strip: HBoxContainer = HBoxContainer.new()
	strip.name = key
	_fields[key] = strip
	var slider: HSlider = HSlider.new()
	slider.name = id
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_EXPAND_FILL
	slider.max_value = 100
	slider.step = 1
	slider.scrollable = false
	slider.add_theme_constant_override("center_grabber",1)
	slider.add_theme_constant_override("grabber_offset",0)
	slider.add_theme_stylebox_override("slider",UI.box(Color("173058"),RULE,5))
	for state: String in ["grabber_area","grabber_area_highlight"]:
		slider.add_theme_stylebox_override(state,UI.box(TEAL,TEAL,5))
	strip.add_child(slider)
	var value: Label = UI.label("",26,TEAL)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.custom_minimum_size.x = 90
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	strip.add_child(value)
	slider.value_changed.connect(func(level: float) -> void:
		value.text = "%d%%" % int(level)
		_choose(key,int(level))
	)
	_row(1,title,"",strip)

func _build_options() -> void:
	_toggle(0,"vibration_enabled",tr("SETT_VIBRATION"),tr("SETT_VIBRATION_DESC"))
	_toggle(0,"high_quality_graphics",tr("SETT_HQ_GRAPHICS"),tr("SETT_HQ_GRAPHICS_DESC"))
	_toggle(0,"show_fps_counter",tr("SETT_SHOW_FPS"),tr("SETT_SHOW_FPS_DESC"))
	_toggle(0,"push_notifications",tr("SETT_PUSH_NOTIF"),tr("SETT_PUSH_NOTIF_DESC"))
	_toggle(0,"mission_reminders",tr("SETT_REMINDERS"),tr("SETT_REMINDERS_DESC"))
	_volume("master_volume",tr("SETT_MASTER_VOL"),"MasterVolumeSlider")
	_toggle(1,"music_enabled",tr("SETT_BGM"),"")
	_volume("music_volume","Music volume","MusicVolumeSlider")
	_toggle(1,"sound_enabled",tr("SETT_SFX"),"")
	_volume("sfx_volume",tr("SETT_SFX_VOL"),"SfxVolumeSlider")
	_toggle(1,"dialogue_blips_enabled","Dialogue sounds","Short sounds as characters speak.")
	_build_voice_pack()
	_toggle(2,"reduced_motion","Reduce motion","Skip camera moves and reduce screen shake.")
	_row(2,"Decision timer","Allow more time for story choices.",_radio("timed_decision_assist",["Normal","Extended","Off"],["normal","extended","off"]))
	_row(2,"Text speed","Choose how fast dialogue appears.",_radio("text_speed",["Slow","Normal","Fast","Instant"],["slow","normal","fast","instant"]))

func _build_actions() -> void:
	_user = UI.label("",32,TEAL)
	_pages[3].add_child(_user)
	var handler: Button = _button("Choose",func() -> void:
		preload("res://src/ui/components/handler_picker.gd").open(self))
	handler.name = "HandlerAppearanceButton"
	_row(3,"Handler appearance","Choose your guide.",handler)
	_logout_button = _button(tr("SETT_LOGOUT"),_on_logout_pressed)
	_logout_button.name = "LogoutButton"
	_style(_logout_button,false,true)
	_row(3,"Sign out","Leave this account and return to login.",_logout_button)
	var intro: Button = _button("Replay intro",Router.replay_intro)
	intro.name = "ReplayIntroButton"
	_row(4,"Opening story","Watch the opening again.",intro)
	var tutorial: Button = _button("Replay tutorial",func() -> void: Router.start_tutorial(true))
	tutorial.name = "ReplayTutorialButton"
	_row(4,"Tutorial","Practice the controls again.",tutorial)
	_feedback_button = _button("Send feedback",func() -> void:
		preload("res://src/ui/screens/settings/student_feedback.gd").open(self))
	_feedback_button.name = "FeedbackButton"
	_row(4,"Feedback","Share your experience with the team.",_feedback_button)
	var leave: Button = _button("Exit game",Router.request_exit_game)
	leave.name = "ExitGameButton"
	_style(leave,false,true)
	_row(4,"Exit","Close LEVELBLUE.",leave)

func _choose(key: String, value: Variant) -> void:
	if value == SettingsService.get(key):
		_draft.erase(key)
	else:
		_draft[key] = value

func _confirm() -> void:
	if not _draft.is_empty():
		for key: String in _draft:
			SettingsService.set(key,_draft[key])
		SettingsService.save_settings()
		_draft.clear()
	Router.request_back()

func on_enter(_args: Dictionary) -> void:
	_draft.clear()
	_user.text = AuthService.display_name()
	for key: String in _fields:
		var strip: HBoxContainer = _fields[key]
		var value: Variant = SettingsService.get(key)
		if strip.get_child(0) is HSlider:
			(strip.get_child(0) as HSlider).set_value_no_signal(float(value))
			(strip.get_child(1) as Label).text = "%d%%" % int(value)
		else:
			for option: Button in strip.get_children():
				var selected: bool = option.get_meta("value") == value
				option.set_pressed_no_signal(selected)
				_dot(selected, option.get_child(0) as Mark)
	_select(0)
	_refresh_voice_pack()

func _icon(button: Button, x: float, side: float, centered: bool = false) -> void:
	var mark: Mark = button.get_child(0) as Mark
	mark.set_anchors_preset(PRESET_CENTER if centered else PRESET_CENTER_LEFT)
	mark.offset_left = x
	mark.offset_right = x + side
	mark.offset_top = -side / 2
	mark.offset_bottom = side / 2

func _fit() -> void:
	var area: Vector2 = _layout.size
	if area.x < 1 or area.y < 1:
		return
	var compact: bool = get_window().size.y < 520
	var touch: float = maxf(58,ceilf(44.0 * size.y / maxi(1,get_window().size.y)))
	var w: float = minf(area.x - (18 if compact else 90),1350)
	var top: float = 70 if compact else 94
	var h: float = area.y - top - (6 if compact else 28)
	var left: float = floorf((area.x-w)*0.5)
	%TitleLabel.position = Vector2(floorf(area.x*0.5)-170,4 if compact else 14)
	%TitleLabel.size = Vector2(340,58)
	%TitleLabel.add_theme_font_size_override("font_size",26)
	_frame.position = Vector2(left,top)
	_frame.size = Vector2(w,h)
	_footer.position = Vector2(left+24,top+h-touch-18)
	_footer.size = Vector2(w-48,touch)
	for b: Button in _footer.get_children():
		b.add_theme_font_size_override("font_size",32)
		_icon(b,-109,32,true)
	var field_height: float = maxf(58,ceilf(48.0 * size.y / maxi(1,get_window().size.y)))
	var rail_width: float = 278 if compact else 250
	_rail.position = Vector2(left+24,top+18)
	_rail.size = Vector2(rail_width,h-touch-60)
	_rail.add_theme_constant_override("separation",8)
	for tab: Button in _rail.get_children():
		for state: String in ["normal","hover","pressed","hover_pressed"]:
			tab.get_theme_stylebox(state).content_margin_left = 60
		tab.add_theme_font_size_override("font_size",31 if compact else 28)
		_icon(tab,16,30)
	_scroll.position = _rail.position + Vector2(rail_width+30,0)
	_scroll.size = Vector2(w-rail_width-78,_rail.size.y)
	for row: Node in _pages[_active].get_children():
		if not row is HBoxContainer:
			continue
		var strip: Control = row.get_child(1) as Control
		row.custom_minimum_size.y = floorf(_rail.size.y / 5)-1 if _active == 0 else maxf(field_height+12,72 if _active == 1 else 100)
		var copy: VBoxContainer = row.get_child(0) as VBoxContainer
		(copy.get_child(0) as Label).add_theme_font_size_override("font_size",33 if compact else 28)
		if copy.get_child_count()>1:
			(copy.get_child(1) as Label).add_theme_font_size_override("font_size",26 if compact else 22)
		if strip is Button:
			strip.custom_minimum_size = Vector2(290,touch)
		elif strip.get_child(0) is HSlider:
			strip.custom_minimum_size = Vector2(420,field_height)
			(strip.get_child(1) as Label).add_theme_font_size_override("font_size",32 if compact else 26)
		else:
			strip.custom_minimum_size.x = 502 if strip.get_child_count() == 3 else 140 * strip.get_child_count()
			for option: Button in strip.get_children():
				option.custom_minimum_size.y = minf(field_height,row.custom_minimum_size.y-4)
				option.add_theme_font_size_override("font_size",28 if compact else 25)
				_icon(option,8,23)
	_voice_download.custom_minimum_size.y = touch
	_voice_cancel.custom_minimum_size.y = touch
	_frame.queue_redraw()

func _build_voice_pack() -> void:
	var section: VBoxContainer = _pages[1]
	var panel: PanelContainer = UI.panel(section)
	panel.name = "OfflineVoicesPanel"
	var column: VBoxContainer = UI.column(panel, 12)
	column.add_child(UI.label("Offline voices", 28))
	var note: Label = UI.label("Download story voice-overs while online so they play without a connection. Nothing downloads until you tap. Wi-Fi recommended.", 24, UI.MUTED)
	note.name = "OfflineVoicesSub"
	column.add_child(note)
	_voice_status = UI.label("", 24, UI.MUTED)
	_voice_status.name = "VoiceReadinessSub"
	column.add_child(_voice_status)
	_voice_progress = UI.label("", 24)
	_voice_progress.name = "VoiceProgressLabel"
	column.add_child(_voice_progress)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	_voice_download = UI.button("DOWNLOAD VOICES", func() -> void: _voice_pack.start())
	_voice_download.name = "DownloadVoicesButton"
	_voice_download.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_voice_download)
	_voice_cancel = UI.button("CANCEL", func() -> void: _voice_pack.cancel())
	_voice_cancel.name = "CancelVoicesButton"
	row.add_child(_voice_cancel)
	set_process(false)
	_voice_pack = VoicePack.shared() as VoicePack
	_voice_pack.progress_changed.connect(_on_voice_progress)
	_voice_pack.finished.connect(_on_voice_finished)

func _on_voice_progress(_done: int, _total: int) -> void:
	_refresh_voice_pack()

func _on_voice_finished(failed: int, cancelled: bool) -> void:
	var progress: Vector2i = _voice_pack.progress()
	if cancelled:
		_voice_result = "Download paused at %d/%d. Saved clips stay on this device; tap download to continue." % [progress.x, progress.y]
	elif failed > 0:
		_voice_result = "%d clip%s could not download. Check your connection and retry; story audio still streams when online." % [failed, "" if failed == 1 else "s"]
	else:
		_voice_result = "All voices are ready for offline use."
	_refresh_voice_pack()

## Verifies previously saved clips a few milliseconds per frame so opening Settings never stalls.
func _process(_delta: float) -> void:
	if VoicePack.scan(VOICE_SCAN_BUDGET_USEC):
		set_process(false)
	_refresh_voice_pack()

## Readiness counts only clips whose cached file decodes; failed, missing or unchecked clips are not ready.
func _refresh_voice_pack() -> void:
	if not is_instance_valid(_voice_status):
		return
	var checking: int = VoicePack.unchecked().size()
	if checking > 0 and not is_processing():
		set_process(true)
	var report: Dictionary[String, Dictionary] = VoicePack.readiness()
	var lines: PackedStringArray = []
	for name: String in report:
		if name == "All":
			continue
		var entry: Dictionary = report[name]
		if int(entry.total) == 0:
			lines.append("%s: no voice-overs yet" % name)
			continue
		var line: String = "%s: %d/%d ready%s" % [name, entry.ready, entry.total, " · offline" if entry.ready == entry.total else ""]
		if name != VoicePack.OPENING_GROUP:
			line += " (%s)" % VoicePack.coverage_note(name)
		lines.append(line)
	var all: Dictionary = report["All"]
	lines.append("%d/%d unique clips on this device · %.1f MB" % [all.ready, all.total, float(all.bytes) / 1048576.0])
	_voice_status.text = "\n".join(lines)
	var complete: bool = int(all.ready) == int(all.total)
	_voice_download.visible = not _voice_pack.running
	_voice_download.disabled = complete or checking > 0
	_voice_download.text = "VOICES READY OFFLINE" if complete else ("RETRY FAILED DOWNLOADS" if not _voice_pack.failed.is_empty() else "DOWNLOAD VOICES")
	_voice_cancel.visible = _voice_pack.running
	if _voice_pack.running:
		_voice_progress.text = "Downloading %d/%d…" % [_voice_pack.progress().x, _voice_pack.progress().y]
	elif checking > 0:
		_voice_progress.text = "Checking saved voices… %d left" % checking
	elif not _voice_result.is_empty():
		_voice_progress.text = _voice_result
	else:
		_voice_progress.text = "" if complete else "%d clips still need a download." % (int(all.total) - int(all.ready))

func _exit_tree() -> void:
	if _voice_pack != null:
		if _voice_pack.progress_changed.is_connected(_on_voice_progress):
			_voice_pack.progress_changed.disconnect(_on_voice_progress)
		if _voice_pack.finished.is_connected(_on_voice_finished):
			_voice_pack.finished.disconnect(_on_voice_finished)


func _on_logout_pressed() -> void:
	SaveService.flush()
	AuthService.sign_out()
	Router.replace_all(&"login")


func on_exit() -> void:
	var handler_picker: Control = get_node_or_null("HandlerPicker") as Control
	if is_instance_valid(handler_picker):
		handler_picker.close()
	_draft.clear()


func consume_back() -> bool:
	var handler_picker: Control = get_node_or_null("HandlerPicker") as Control
	if not is_instance_valid(handler_picker):
		return false
	handler_picker.close()
	return true
