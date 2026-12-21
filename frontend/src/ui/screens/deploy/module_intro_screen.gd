extends BaseScreen
## Story-only prologue. Viewing this screen never awards chapter progress.
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const VoicePlayer = preload("res://src/gameplay/decision/story_voice_player.gd")
var _voice: VoicePlayer = VoicePlayer.new()
var _waiting_for_voice: bool = false
const BEATS: Array[Dictionary] = [
	{"visual": "email", "voice": "v1794044377/M01_INTRO_01_John.mp3.mp3", "line": "A million pesos. That was the promise."},
	{"visual": "email", "voice": "v1794044377/M01_INTRO_02_John.mp3.mp3", "line": "Now I keep going back to that morning. The message. The deadline. My finger over the button."},
	{"visual": "email", "voice": "v1794044377/M01_INTRO_03_John.mp3.mp3", "line": "But was that really where it started?"},
	{"visual": "caption", "voice": "v1794044376/M01_INTRO_04_John.mp3.mp3", "line": "Before the morning…"},
	{"visual": "caption", "voice": "v1794044376/M01_INTRO_05_John.mp3.mp3", "line": "A club conversation."},
	{"visual": "caption", "voice": "v1794044376/M01_INTRO_06_John.mp3.mp3", "line": "A survey invitation."},
	{"visual": "caption", "voice": "v1794044376/M01_INTRO_07_John.mp3.mp3", "line": "An unanswered question."},
	{"visual": "resolve", "voice": "v1794044376/M01_INTRO_08_John.mp3.mp3", "line": "I need to figure out what went wrong."},
	{"visual": "caption", "line": "5 days before the disaster", "hold": 2.6},
]
# John's decision opens an investigation, not a resolution. Carry the same
# mystery track through his final line, the time caption and the title reveal.
const INTRO_MOODS: Array[Dictionary] = [{0:"sadness",3:"mystery"},{0:"suspense",2:"mystery",3:"calm",4:"mystery"},{0:"suspense",2:"sadness",3:"mystery"},{0:"sadness",2:"mystery"},{0:"calm",2:"mystery",4:"calm"}]

const AMANI_BEATS: Array[Dictionary] = [
	{"visual":"sms", "face":2, "voice":"v1797855982/M02_INTRO_01_Amani.mp3", "line":"My name. My photo. But I didn't send those messages."},
	{"visual":"sms", "face":3, "voice":"v1797855982/M02_INTRO_02_Amani.mp3", "line":"My phone had no signal. Everyone else was hearing from someone who looked like me."},
	{"visual":"resolve", "face":4, "voice":"v1797855982/M02_INTRO_03_Amani.mp3", "line":"Before that, I was just waiting for a parcel."},
	{"visual":"caption", "voice":"v1797855982/M02_INTRO_04_Amani.mp3", "line":"Earlier that day…"},
	{"visual":"caption", "voice":"v1797855983/M02_INTRO_05_Amani.mp3", "line":"One delivery update."},
	{"visual":"caption", "voice":"v1797855983/M02_INTRO_06_Amani.mp3", "line":"One small fee."},
	{"visual":"resolve", "face":0, "voice":"v1797855983/M02_INTRO_07_Amani.mp3", "line":"I thought the only thing missing was the tape."},
]

const LIZA_BEATS: Array[Dictionary] = [
 {"visual":"call","line":"'Don't hang up.' The caller says this code will stop a payment."},
 {"visual":"call","line":"But my wallet alert says password reset. Those aren't the same thing."},
 {"visual":"resolve","line":"How did a helpful voice become a reason to ignore my own screen?"},
 {"visual":"caption","line":"Earlier that afternoon…"},
 {"visual":"caption","line":"An ordinary school expense call."},
 {"visual":"caption","line":"Then a stranger who already knew my name."},
 {"visual":"resolve","line":"I thought security was calling to help."},
]

const RHAM_BEATS: Array[Dictionary] = [
 {"visual":"email","line":"They said the list would keep my students safe."},
 {"visual":"email","line":"The logo was familiar. The appointment looked official."},
 {"visual":"resolve","face":3,"line":"But who had actually approved this?"},
 {"visual":"caption","line":"Earlier that morning…"},
 {"visual":"caption","line":"One appointment. One helpful stranger."},
 {"visual":"resolve","face":5,"line":"I was ready to help. I still needed to know who I was helping."},
]

const MIKA_BEATS: Array[Dictionary] = [
 {"visual":"caption","line":"Auditorium wings. Early evening, as Sir Rham's hearing ends."},
 {"visual":"resolve","face":1,"line":"John, turn the arrow the other way. Unless we're holding the event in the broom closet."},
 {"visual":"sms","face":3,"line":"That was my phone. Someone has event materials for us?"},
 {"visual":"sms","face":0,"line":"Posters, arrows, room signs. If this has table numbers too, I might cry."},
 {"visual":"resolve","face":1,"line":"One second. Let me help carry this sign first."}
]

class IntroArtwork extends Control:
	var text_message_style: bool = false
	var memory_caption: bool = false
	var gift_style: bool = false
	var credential_style: bool = false
	var room: Texture2D
	var title_art: Texture2D
	var portrait: Texture2D
	var ending: bool = false
	var reveal: float = 1.0:
		set(value):
			reveal = value
			queue_redraw()
	func _cover(texture: Texture2D, target: Rect2, tint: Color) -> void:
		if texture == null:
			return
		var source: Vector2 = texture.get_size()
		var factor: float = maxf(target.size.x / source.x, target.size.y / source.y)
		var crop: Vector2 = target.size / factor
		draw_texture_rect_region(texture, target, Rect2((source - crop) * 0.5, crop), tint)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("050B18"))
		if not ending:
			_cover(room, Rect2(Vector2.ZERO, size), Color.WHITE)
			if text_message_style:
				draw_rect(Rect2(Vector2.ZERO,size),Color("050B18",.62 if memory_caption else .16))
		else:
			_cover(title_art if title_art != null else room, Rect2(Vector2.ZERO, size), Color(1, 1, 1, reveal))
			if gift_style:
				var tab: Vector2 = size * Vector2(.80 + .07*reveal,.68)
				draw_colored_polygon(PackedVector2Array([tab,tab+size*Vector2(.05,-.015),tab+size*Vector2(.012,.044)]),Color("8FF0E6",.75))
			if credential_style:
				# Existing reveal tween aligns source layers; reduced motion starts aligned.
				for index: int in 3:
					var shift: float = (1.0-reveal)*float(index+1)*size.x*.035
					var origin: Vector2 = Vector2(size.x*.035+shift,size.y*.77-index*3)
					draw_line(origin,origin+Vector2(size.x*.18,0),Color("4FE0D4",.55-float(index)*.12),2)
		if portrait != null:
			var height: float = size.y * 0.80
			var width: float = height * portrait.get_width() / portrait.get_height()
			draw_texture_rect(portrait, Rect2(size.x * 0.72 - width * 0.5, size.y * 0.18, width, height), false, Color(1,1,1,reveal))

var _module_index: int = 0
var _index: int = 0
var _active: bool = false
var _leaving: bool = false
var _ending: bool = false
var _focus_lost: bool = false
var _app_paused: bool = false
var _seq: int = 0
var _typing: Tween
var _motion: Tween
var _last_advance: int = -1000
var _art: IntroArtwork
var _header: HBoxContainer
var _back_button: Button
var _skip_button: Button
var _replay_button: Button
var _counter: Label
var _dialogue: PanelContainer
var _speaker: Label
var _dialogue_text: Label
var _advance_button: Button
var _item: PanelContainer
var _item_copy: VBoxContainer
var _chapter_label: Label
var _ending_title: Label
var _subtitle: Label
var _start_button: Button
var _caption: Label
var _caption_advance: Button
var _dialogue_status: Label

func _ready() -> void:
	add_child(_voice)
	_build()
	resized.connect(_layout_page)
	AssetManager.sync_finished.connect(_on_assets_ready)
	SettingsService.settings_changed.connect(_settings_changed)

func _build() -> void:
	_art = IntroArtwork.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_item = UI.panel(self)
	_item.name = "IntroItem"
	var item_style: StyleBoxFlat = UI.box(Color("F3ECD6F5"), Color("173058"), 22)
	item_style.set_corner_radius_all(16)
	_item.add_theme_stylebox_override("panel", item_style)
	_item_copy = UI.column(_item, 16)
	_dialogue = UI.panel(self)
	_dialogue.name = "ModuleNarration"
	var dialogue_style: StyleBoxFlat = UI.box(Color("050B18BD"), Color.TRANSPARENT, 0)
	dialogue_style.set_border_width_all(0)
	dialogue_style.corner_radius_top_right = 58
	dialogue_style.corner_radius_bottom_right = 58
	dialogue_style.corner_detail = 12
	_dialogue.add_theme_stylebox_override("panel", dialogue_style)
	var dialogue_layout: VBoxContainer = UI.column(_dialogue, 0)
	var strip: PanelContainer = UI.panel(dialogue_layout)
	var strip_style: StyleBoxFlat = UI.box(Color("4FE0D4E8"), Color.TRANSPARENT, 8)
	strip_style.set_border_width_all(0)
	strip_style.content_margin_left = 22
	strip_style.content_margin_right = 30
	strip_style.corner_radius_top_right = 42
	strip_style.corner_detail = 12
	strip.add_theme_stylebox_override("panel", strip_style)
	var speaker_row: HBoxContainer = HBoxContainer.new()
	strip.add_child(speaker_row)
	_speaker = UI.label("John / Before the prize", 24, Color("050B18"))
	_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speaker_row.add_child(_speaker)
	_dialogue_status = UI.label("", 18, Color("050B18"))
	_dialogue_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_dialogue_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speaker_row.add_child(_dialogue_status)
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for edge: String in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 20)
	dialogue_layout.add_child(margin)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	margin.add_child(row)
	_dialogue_text = UI.label("", 28)
	_dialogue_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_dialogue_text)
	_advance_button = _button(">", _advance)
	_advance_button.name = "Advance"
	_advance_button.accessibility_name = "Reveal dialogue or advance to the next line"
	_advance_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_advance_button)
	_caption = UI.label("", 52, Color("F3ECD6"))
	_caption.name = "InnerThought"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_color_override("font_outline_color", Color("050B18"))
	_caption.add_theme_constant_override("outline_size", 10)
	_caption.add_theme_color_override("font_shadow_color", Color("050B18"))
	_caption.add_theme_constant_override("shadow_offset_y", 4)
	add_child(_caption)
	_caption_advance = _button(">", _advance)
	_caption_advance.accessibility_name = "Continue John's thought"
	add_child(_caption_advance)
	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 12)
	add_child(_header)
	_back_button = _button("BACK", _back)
	_header.add_child(_back_button)
	_counter = UI.label("", 20, Color("8FF0E6"))
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header.add_child(_counter)
	_replay_button = _button("REPLAY", _restart)
	_header.add_child(_replay_button)
	_skip_button = _button("SKIP", _skip)
	_header.add_child(_skip_button)
	_chapter_label = UI.label("MODULE 1", 54, Color("F3ECD6"), true)
	_chapter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chapter_label.add_theme_color_override("font_outline_color", Color("050B18"))
	_chapter_label.add_theme_constant_override("outline_size", 6)
	add_child(_chapter_label)
	_ending_title = UI.label("Email Tricks", 54, Color("FFB648"), true)
	_ending_title.add_theme_color_override("font_outline_color", Color("050B18"))
	_ending_title.add_theme_constant_override("outline_size", 6)
	add_child(_ending_title)
	_subtitle = UI.label("The Message That Knew", 28, Color("F3ECD6"))
	_subtitle.add_theme_color_override("font_outline_color", Color("050B18"))
	_subtitle.add_theme_constant_override("outline_size", 6)
	add_child(_subtitle)
	_start_button = _button("CONTINUE  >", _on_start_pressed)
	_start_button.name = "ContinueToDeployment"
	add_child(_start_button)

func _button(caption: String, action: Callable) -> Button:
	var button: Button = UI.button(caption, action)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style: StyleBoxFlat = UI.box(Color("0A1730F0") if state == "normal" else Color("173058"), Color("4FE0D4"), 12)
		style.set_corner_radius_all(18 if caption != ">" else 80)
		if caption == ">":
			style.bg_color = Color("0E2A28E0")
			style.corner_detail = 16
			style.set_border_width_all(2)
			style.shadow_color = Color(0.31, 0.88, 0.83, 0.28)
			style.shadow_size = 12
		if state == "focus":
			style.bg_color = Color.TRANSPARENT
			style.border_color = Color("F3ECD6")
		button.add_theme_stylebox_override(state, style)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, Color("F3ECD6"))
	return button

func on_enter(args: Dictionary) -> void:
	_module_index = clampi(int(args.get("module_index", 0)), 0, 4)
	_active = true
	_leaving = false
	visible = true
	_last_advance = -1000
	_index = 0
	_ending = false
	_load_art()
	_show_beat()

func _beats() -> Array[Dictionary]:
	return MIKA_BEATS if _module_index == 4 else RHAM_BEATS if _module_index == 3 else LIZA_BEATS if _module_index == 2 else AMANI_BEATS if _module_index == 1 else BEATS

func _show_beat(start_voice: bool = true) -> void:
	_stop_tweens()
	_seq += 1
	_ending = false
	_art.ending = false
	_art.reveal = 1.0
	_dialogue.show()
	_caption.hide()
	_caption_advance.hide()
	_skip_button.show()
	_replay_button.hide()
	_chapter_label.hide()
	_ending_title.hide()
	_subtitle.hide()
	_start_button.hide()
	var beat: Dictionary = _beats()[_index]
	_sync_story_music()
	_waiting_for_voice = false
	if start_voice:
		_voice.play_clip(str(beat.get("voice", "")))
	var visual: String = str(beat["visual"])
	_art.queue_redraw()
	_counter.text = "THE LAST GIFT" if _module_index == 4 else "THE PERFECT CREDENTIAL" if _module_index == 3 else "STAY ON THE LINE" if _module_index == 2 else "THE MESSAGE THAT KNEW" if _module_index == 1 else "BEFORE THE PRIZE"
	_speaker.text = "Mika / After the hearing" if _module_index == 4 else "Sir Rham / Before the request" if _module_index == 3 else "Stephanie  /  Before the code" if _module_index == 2 else "Amani  /  Before the message" if _module_index == 1 else "John  /  Before the prize"
	_caption_advance.accessibility_name = "Continue Mika's thought" if _module_index == 4 else "Continue Sir Rham's thought" if _module_index == 3 else "Continue Stephanie's thought" if _module_index == 2 else "Continue Amani's thought" if _module_index == 1 else "Continue John's thought"
	_load_art()
	_dialogue_text.text = str(beat["line"])
	_item.visible = visual in ["email","sms","call"]
	_item.scale = Vector2.ONE
	if visual == "caption":
		_show_caption(beat)
		return
	if visual in ["email","sms","call"]:
		_build_item()
	_dialogue_text.visible_characters = 0
	_advance_button.text = "..."
	_dialogue_status.text = "THINKING"
	_advance_button.tooltip_text = "Tap to reveal the line"
	if SettingsService.reduced_motion or SettingsService.text_speed == "instant":
		_finish_line()
	else:
		var rate: float = 48.0 if SettingsService.text_speed == "fast" else 32.0
		_typing = create_tween()
		_typing.tween_property(_dialogue_text, "visible_characters", _dialogue_text.text.length(), _dialogue_text.text.length() / rate)
		_typing.tween_callback(_finish_line)
	if _index == 0:
		AudioManager.play_sfx("ui_notification")
	if not SettingsService.reduced_motion:
		_item.modulate.a = 0.0
		_motion = create_tween()
		_motion.tween_property(_item, "modulate:a", 1.0, 0.3)
		if _module_index == 1 and visual == "sms":
			_item.scale = Vector2(.97,.97)
			_motion.parallel().tween_property(_item,"scale",Vector2.ONE,.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_item.modulate.a = 1.0
	_layout_page()
	_layout_page.call_deferred()
	_apply_pause()

func _show_caption(beat: Dictionary) -> void:
	_dialogue.hide()
	_item.hide()
	_caption.show()
	_caption_advance.show()
	_caption.text = str(beat["line"])
	_caption.modulate.a = 0.0
	_caption_advance.modulate.a = 0.0
	var fade: float = 0.2 if SettingsService.reduced_motion else 0.55
	_motion = create_tween()
	_motion.tween_property(_caption, "modulate:a", 1.0, fade)
	_motion.tween_property(_caption_advance, "modulate:a", 1.0, 0.15)
	_motion.tween_interval(float(beat.get("hold", 1.8)))
	_motion.tween_callback(_hold_caption_for_voice)
	_motion.tween_property(_caption_advance, "modulate:a", 0.0, 0.15)
	_motion.tween_property(_caption, "modulate:a", 0.0, fade)
	_motion.tween_callback(_next_beat)
	_layout_page()
	_apply_pause()

func _hold_caption_for_voice() -> void:
	_waiting_for_voice = _voice.pending_or_playing()
	if _waiting_for_voice:
		_motion.pause()

func _process(_delta: float) -> void:
	if _waiting_for_voice and not _voice.pending_or_playing():
		_waiting_for_voice = false
		_apply_pause()

func _build_item() -> void:
	UI.clear(_item_copy)
	var default_style: StyleBoxFlat = UI.box(Color("F3ECD6F5"),Color("173058"),22)
	default_style.set_corner_radius_all(16)
	_item.add_theme_stylebox_override("panel",default_style)
	_item_copy.add_theme_constant_override("separation",16)
	if _module_index == 4:
		_item_label("UNREAD OFFER",Color("153B37"))
		_item_label("Event Recovery Desk",Color("101623"),true)
		_item_label("Your event materials are ready.",Color("101623"))
		return
	if _module_index == 3:
		_item_label("LATER / FACULTY CONSULTATION ROOM", Color("153B37"))
		_item_label("Emergency clearance claimed", Color("101623"), true)
		_item_label("Send the club contact list here. Emergency clearance is already approved.", Color("101623"))
		return
	if _module_index == 2:
		_item_label("WALLET ALERT / LATER THAT AFTERNOON", Color("153B37"))
		_item_label("Password reset requested", Color("101623"), true)
		_item_label("Keep the reset code private.\nCaller: 'Stay on the line.'", Color("101623"))
		return
	if _module_index == 1:
		var handset: StyleBoxFlat = UI.box(Color("0A1730F5"),Color("4FE0D4"),12)
		handset.set_corner_radius_all(18)
		_item.add_theme_stylebox_override("panel",handset)
		_item_copy.add_theme_constant_override("separation",8)
		_item_label("LATER  /  NO SERVICE", Color("FFB648"))
		_item_label("Forwarded message", Color("F3ECD6"), true)
		var bubble: PanelContainer = UI.panel(_item_copy)
		bubble.name = "ImpersonatingMessage"
		var paper: StyleBoxFlat = UI.box(Color("F3ECD6"),Color("F3ECD6"),12)
		paper.set_corner_radius_all(12)
		paper.corner_radius_top_left = 2
		bubble.add_theme_stylebox_override("panel",paper)
		var message: Label = UI.label("It's Amani. New number for today. Club parcel is stuck.",24,Color("101623"))
		bubble.add_child(message)
		return
	_item_label("MAIL / PRIZE DESK", Color("153B37"))
	_item_label("You won ₱1,000,000", Color("101623"), true)
	_item_label("Claim within 10 minutes.\nConfirm your account password.", Color("101623"))

func _item_label(caption: String, ink: Color, heading: bool = false) -> void:
	var label: Label = UI.label(caption, 26 if heading else 24, ink)
	label.set_meta("item_heading", heading)
	_item_copy.add_child(label)

func _finish_line() -> void:
	_dialogue_text.visible_characters = -1
	_advance_button.text = ">"
	_advance_button.tooltip_text = "Continue"
	_dialogue_status.text = "CONTINUE"

func _advance() -> void:
	if not _can_interact() or _ending or Time.get_ticks_msec() - _last_advance < 160:
		return
	_last_advance = Time.get_ticks_msec()
	if _caption.visible:
		_next_beat()
		return
	if _dialogue_text.visible_characters >= 0:
		if _typing != null and _typing.is_valid():
			_typing.kill()
		_finish_line()
		return
	AudioManager.play_sfx("ui_confirm")
	_next_beat()

func _next_beat() -> void:
	if not _active or _leaving or _ending:
		return
	if _index + 1 < _beats().size():
		_index += 1
		_show_beat()
	else:
		_show_title()

func _show_title() -> void:
	AudioManager.set_story_mood(self,"mystery")
	_voice.clear_clip()
	_waiting_for_voice = false
	_stop_tweens()
	_seq += 1
	_ending = true
	_art.ending = true
	_art.reveal = 0.0 if not SettingsService.reduced_motion else 1.0
	_art.queue_redraw()
	_dialogue.hide()
	_item.hide()
	_caption.hide()
	_caption_advance.hide()
	_skip_button.hide()
	_counter.text = ""
	_replay_button.show()
	_chapter_label.show()
	_ending_title.show()
	_chapter_label.text = "MODULE %d" % (_module_index + 1)
	_ending_title.text = "Tempting Offers" if _module_index == 4 else "Fake Stories" if _module_index == 3 else "Phone Tricks" if _module_index == 2 else "Text Tricks" if _module_index == 1 else "Email Tricks"
	_subtitle.visible = _module_index in [1,2,3,4]
	_subtitle.text = "The Last Gift" if _module_index == 4 else "The Perfect Credential" if _module_index == 3 else "Stay on the Line" if _module_index == 2 else "The Message That Knew"
	_load_art()
	_start_button.show()
	_start_button.disabled = true
	_start_button.modulate.a = 0.0
	_motion = create_tween()
	if not SettingsService.reduced_motion:
		_motion.tween_property(_art, "reveal", 1.0, 0.65).set_trans(Tween.TRANS_SINE)
	_motion.tween_interval(0.3)
	_motion.tween_callback(func() -> void:
		_start_button.modulate.a = 1.0
		_start_button.disabled = false
	)
	AudioManager.play_sfx("ui_transition")
	_layout_page()
	_apply_pause()

func _skip() -> void:
	if _can_interact() and not _ending:
		_show_title()

func _restart() -> void:
	if not _can_interact():
		return
	_index = 0
	_last_advance = -1000
	_show_beat()

func _back() -> void:
	if _can_interact():
		Router.request_back()

func _on_start_pressed() -> void:
	if not _can_interact() or not _ending or _start_button.disabled:
		return
	_leave_to_stages()

func _leave_to_stages() -> void:
	if _leaving:
		return
	_leaving = true
	_stop_tweens()
	_start_button.disabled = true
	if _module_index in [0,1,2,3,4]:
		PlayerManager.mark_module_intro_seen("mod_%02d" % (_module_index + 1))
	await Router.replace(&"module_stages", {"module_index": _module_index, "chapters": _module_index in [0,1,2,3,4]})

func _can_interact() -> bool:
	return _active and not _leaving and not _focus_lost and not _app_paused

func _load_art() -> void:
	_art.portrait = null
	_art.text_message_style = _module_index == 1
	_art.memory_caption = not _ending and str(_beats()[_index].visual) == "caption"
	_art.gift_style = _module_index == 4
	_art.credential_style = _module_index == 3
	if _module_index in [1,2,3,4]:
		_art.room = AssetManager.get_texture("story_bg_club_corridor_afternoon" if _index < 3 else "story_bg_event_room_day")
		if _art.room == null:
			_art.room = AssetManager.get_texture("story_bg_hallway_day" if _index < 3 else "story_bg_event_room_day")
		if _module_index == 2: _art.room = AssetManager.get_texture("story_bg_mod3_rain_courtyard_v1" if _index < 3 else "story_bg_mod3_briefing_classroom_v1" if _index < 5 else "story_bg_mod3_covered_walkway_v1")
		if _module_index == 3: _art.room = AssetManager.get_texture("story_bg_mod4_consultation_room_v1" if _index < 3 else "story_bg_mod4_faculty_workroom_v1")
		if _module_index == 4: _art.room = AssetManager.get_texture("story_bg_mod5_auditorium_wings_v1")
		_art.title_art = AssetManager.get_texture("module5_mystery_title_v1" if _module_index == 4 else "module4_mystery_title_v1" if _module_index == 3 else "module3_mystery_title_v1" if _module_index == 2 else "module2_mystery_title_v1")
		var sheet: Texture2D = AssetManager.get_texture("story_mika_poses" if _module_index == 4 else "story_rham_poses" if _module_index == 3 else "story_liza_poses" if _module_index == 2 else "story_amani_poses")
		if sheet != null and not _ending and str(_beats()[_index].visual) != "caption":
			var portrait: AtlasTexture = AtlasTexture.new()
			portrait.atlas = sheet
			var cell: Vector2 = sheet.get_size() / Vector2(3,2)
			var face: int = int(_beats()[_index].get("face",2))
			portrait.region = Rect2(Vector2(face%3,int(face/3)) * cell, cell)
			_art.portrait = portrait
		if _module_index == 3 and not _ending and str(_beats()[_index].visual) != "caption":
			_art.portrait = AssetManager.get_rham_portrait(int(_beats()[_index].get("face", 2)))
	else:
		_art.room = AssetManager.get_texture("opening_john_room_wake_v1")
		_art.title_art = AssetManager.get_texture("module1_email_tricks_title_v1")
	_art.queue_redraw()

func _on_assets_ready(_success: bool) -> void:
	_load_art() # Refresh pixels only; never restart a beat or modify progression.

func _layout_page() -> void:
	if not is_instance_valid(_art):
		return
	var w: float = size.x
	var h: float = size.y
	if w < 1 or h < 1:
		return
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	var touch: float = maxf(52, 48.0 / physical)
	var inset: float = maxf(18, 12.0 / physical)
	_header.position = Vector2(inset, inset)
	_header.size = Vector2(w - inset * 2, touch)
	for button: Button in [_back_button, _skip_button, _replay_button]:
		button.custom_minimum_size = Vector2(maxf(108, 88.0 / physical), touch)
		button.add_theme_font_size_override("font_size", ceili(18 / physical))
	_counter.add_theme_font_size_override("font_size", ceili(16 / physical))
	_dialogue.position = Vector2(inset, h * 0.69)
	_dialogue.size = Vector2(w - inset * 2, h * 0.31 - inset)
	_dialogue_text.add_theme_font_size_override("font_size", ceili(22 / physical))
	_speaker.add_theme_font_size_override("font_size", ceili(18 / physical))
	_dialogue_status.add_theme_font_size_override("font_size", ceili(13 / physical))
	_advance_button.custom_minimum_size = Vector2.ONE * maxf(64, touch)
	_advance_button.add_theme_font_size_override("font_size", ceili(24 / physical))
	_item.position = Vector2(inset + w * 0.025, inset + touch + 22)
	for node: Node in _item_copy.find_children("*", "Label", true, false):
		var label: Label = node as Label
		label.add_theme_font_size_override("font_size", ceili((22.0 if bool(label.get_meta("item_heading", false)) else 17.0) / physical))
	_item.size = Vector2(w * 0.40, 0)
	if _module_index == 1:
		_item.position = Vector2(inset + w * .02,inset + touch + 12 / physical)
		_item.size = Vector2(w * .45,0)
		_item_copy.add_theme_constant_override("separation",ceili(6 / physical))
		for node: Node in _item_copy.find_children("*","Label",true,false):
			(node as Label).add_theme_font_size_override("font_size",ceili((18.0 if node.get_meta("item_heading",false) else 16.0) / physical))
	_caption.position = Vector2(w * 0.08, h * 0.30)
	_caption.size = Vector2(w * 0.84, h * 0.30)
	_caption.add_theme_font_size_override("font_size", ceili(clampf(w * physical * 0.044, 28, 54) / physical))
	_caption_advance.custom_minimum_size = Vector2.ONE * touch
	_caption_advance.size = Vector2.ONE * touch
	_caption_advance.position = Vector2((w - touch) * 0.5, h * 0.66)
	_caption_advance.add_theme_font_size_override("font_size", ceili(24 / physical))
	_chapter_label.position = Vector2(w * 0.43, h * 0.03)
	_chapter_label.size = Vector2(w * 0.54, h * 0.11)
	_chapter_label.add_theme_font_size_override("font_size", int(w * 0.041))
	_ending_title.position = Vector2(w * 0.035, h * 0.80)
	_ending_title.size = Vector2(w * 0.70, h * 0.13)
	_ending_title.add_theme_font_size_override("font_size", int(w * 0.043))
	_subtitle.position = Vector2(w * 0.035, h * 0.92)
	_subtitle.size = Vector2(w * 0.70, h * 0.07)
	_subtitle.add_theme_font_size_override("font_size", ceili(16 / physical))
	_start_button.position = Vector2(w * 0.76, h - touch - inset)
	_start_button.size = Vector2(w * 0.22, touch)
	_start_button.add_theme_font_size_override("font_size", ceili(18 / physical))
	if _ending:
		_header.position = Vector2(inset, inset)
		_header.size = Vector2(w * 0.32, touch)
		_counter.hide()
	else:
		_counter.show()
	_art.queue_redraw()

func _settings_changed() -> void:
	if not _active:
		return
	if not _ending and str(_beats()[_index]["visual"]) == "caption":
		_show_beat(false)
		return
	if SettingsService.reduced_motion or SettingsService.text_speed == "instant":
		if _typing != null and _typing.is_valid():
			_typing.kill()
		_finish_line()
	if SettingsService.reduced_motion:
		if _motion != null and _motion.is_valid():
			_motion.kill()
		_item.modulate.a = 1.0
		_item.scale = Vector2.ONE
		_art.reveal = 1.0
		if _ending:
			_start_button.disabled = false
			_start_button.modulate.a = 1.0

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT: _focus_lost = true
		NOTIFICATION_APPLICATION_FOCUS_IN: _focus_lost = false
		NOTIFICATION_APPLICATION_PAUSED: _app_paused = true
		NOTIFICATION_APPLICATION_RESUMED: _app_paused = false
		_: return
	if is_node_ready():
		_apply_pause()

func _sync_story_music() -> void:
	var cues: Dictionary = INTRO_MOODS[clampi(_module_index,0,4)]
	for index: int in range(_index,-1,-1):
		if cues.has(index):
			AudioManager.set_story_mood(self,str(cues[index]))
			return

func _apply_pause() -> void:
	AudioManager.pause_story_music(self,_focus_lost or _app_paused or not _active)
	_voice.suspend_clip(_focus_lost or _app_paused or not _active)
	for tween: Tween in [_typing, _motion]:
		if tween != null and tween.is_valid():
			if _focus_lost or _app_paused or not _active or (tween == _motion and _waiting_for_voice):
				tween.pause()
			else:
				tween.play()

func _stop_tweens() -> void:
	for tween: Tween in [_typing, _motion]:
		if tween != null and tween.is_valid():
			tween.kill()
	_typing = null
	_motion = null

func on_exit() -> void:
	AudioManager.release_story_music(self)
	_voice.clear_clip()
	_waiting_for_voice = false
	_active = false
	_seq += 1
	_stop_tweens()
	visible = false

func on_resume() -> void:
	_active = true
	visible = true
	if _ending: AudioManager.set_story_mood(self,"mystery")
	else: _sync_story_music()
	if not _ending:
		if str(_beats()[_index]["visual"]) == "caption":
			_show_beat()
		else:
			_finish_line()
	else:
		_art.reveal = 1.0
		_start_button.modulate.a = 1.0
		_start_button.disabled = false
	_apply_pause()

func _exit_tree() -> void:
	AudioManager.release_story_music(self)
	_stop_tweens()
