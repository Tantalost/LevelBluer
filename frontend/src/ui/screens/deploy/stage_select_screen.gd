extends BaseScreen
## The dashboard owns the entry route. Previewing a case never writes player progress.
const UI = preload("res://src/ui/screens/intel/study_ui.gd")
const Art = preload("res://src/ui/screens/deploy/module_signal_art.gd")
const BOOT_SECONDS: float = 1.32
const DOUBLE_TAP_MS: int = 400
var _last_tap_index: int = -1
var _last_tap_ms: int = 0
var _blur: ShaderMaterial
var _crt: ColorRect
var _dock: Vector2
var _extras: HBoxContainer
var _intro: Button
var _practice: Button
var _tray: Control
var _live_dashboard: bool
var _desk: bool
var _closing: bool
var _first_intro: bool
var _slide: Tween
var _slide_target: bool
var _chapter: int = 0

var _modules: Array[Dictionary] = []
var _selected: int = 0
var _cards: Array[Button] = []
var _faces: Array[Art.AppFace] = []
var _body: Art
var _phone: Art.Handset
var _header: HBoxContainer
var _profile: Button
var _wallet: Label
var _back: Button
var _title: Label
var _upgrades: Button
var _settings: Button
var _breach_button: Button
var _avatar: TextureRect
var _touch: float = 64.0
var _active: bool = true
var _queued: bool = false
var _blocker: Control
var _skip: Button
var _time: float = BOOT_SECONDS
var _sweep: Tween

func _ready() -> void:
	set_process(false)
	var shell: Dictionary = UI.shell(self, "STORY", func() -> void:
		if _active:
			Router.request_back()
	)
	var background: ColorRect = get_child(0)
	background.mouse_filter = MOUSE_FILTER_STOP
	_blur = ShaderMaterial.new()
	_blur.shader = Shader.new()
	_blur.shader.code = """
shader_type canvas_item;
uniform sampler2D dashboard : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float depth = 0.0;
void fragment() {
	vec3 room = textureLod(dashboard, SCREEN_UV, 3.1 * depth).rgb;
	COLOR = vec4(mix(room, vec3(0.014, 0.041, 0.094), 0.66 * depth), 1.0);
}
"""
	background.material = _blur
	_crt = shell.crt
	var layout: VBoxContainer = shell.layout
	(layout.get_parent() as SafeAreaContainer).extra_margin = 14
	layout.add_theme_constant_override("separation", 14)
	_back = shell.back
	_title = shell.title
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title.add_theme_color_override("font_color", Art.ICE)
	_header = _title.get_parent()
	_header.add_theme_constant_override("separation", 10)
	_profile = UI.button("", func() -> void: Router.push(&"profile"))
	_profile.size_flags_horizontal = SIZE_EXPAND_FILL
	_profile.clip_text = true
	_profile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_profile.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_header.add_child(_profile)
	_profile.resized.connect(_fit_profile)
	_avatar = TextureRect.new()
	_avatar.name = "AvatarImage"
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar.mouse_filter = MOUSE_FILTER_IGNORE
	_profile.add_child(_avatar)
	_wallet = UI.label("", 24, Art.CREAM)
	_wallet.autowrap_mode = TextServer.AUTOWRAP_OFF
	_wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header.add_child(_wallet)
	_upgrades = UI.button("PERKS", _open_perks)
	_settings = UI.button("SETTINGS", func() -> void: Router.push(&"settings"))
	_header.add_child(_upgrades)
	_header.add_child(_settings)

	_body = Art.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(_body)
	_extras = HBoxContainer.new()
	_extras.add_theme_constant_override("separation", 10)
	_intro = UI.button("REPLAY INTRO", _play_intro)
	_practice = UI.button("PRACTICE", func() -> void: Router.push(&"lesson_player", {"practice":true}))
	_extras.add_child(_intro)
	_extras.add_child(_practice)
	_body.add_child(_extras)
	_breach_button = UI.button("", _on_breach_pressed, true)
	_breach_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	for state: String in ["normal", "pressed", "hover", "disabled", "focus"]:
		var style: StyleBoxFlat = _breach_button.get_theme_stylebox(state) as StyleBoxFlat
		style.skew = Vector2(0.18, 0)
		style.shadow_size = 0
	_body.add_child(_breach_button)
	_phone = Art.Handset.new()
	_body.add_child(_phone)
	_tray = Control.new()
	_tray.clip_contents = true
	_phone.add_child(_tray)
	_modules = LessonCatalog.modules()
	for i: int in _modules.size():
		var card: Button = UI.button("", _select_module.bind(i))
		card.name = "Module%d" % (i + 1)
		card.custom_minimum_size = Vector2.ZERO
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		card.add_theme_stylebox_override("pressed", _row_style(Color("173058"), Art.ICE))
		_tray.add_child(card)
		var face: Art.AppFace = Art.AppFace.new(i)
		card.add_child(face)
		_cards.append(card)
		_faces.append(face)
	_blocker = Control.new()
	_blocker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_blocker.gui_input.connect(_skip_tap)
	_blocker.hide()
	add_child(_blocker)
	_skip = UI.button("SKIP", _skip_motion)
	_blocker.add_child(_skip)
	_body.resized.connect(_layout)
	get_viewport().size_changed.connect(_request_refresh)
	AuthService.progress_changed.connect(_request_refresh)
	AuthService.session_changed.connect(_session_changed)
	_refresh()

func on_enter(args: Dictionary) -> void:
	visible = true
	_active = true
	_selected = clampi(int(args.get("module_index", _first_unlocked())), 0, _modules.size() - 1)
	_body.inbox = bool(args.get("chapters", false)) and _can_open()
	if _body.inbox:
		_chapter = _next_playable()
	_desk = args.get("desk", false)
	_live_dashboard = _desk or bool(args.get("boot", false))
	AssetManager.bind_texture(_avatar, "ui_pfp")
	_refresh()
	if _live_dashboard and not _desk and not SettingsService.reduced_motion:
		_time = 0.0
		_blocker.show()
		_animate_boot()
		set_process(true)

func on_resume() -> void:
	visible = true
	_active = true
	if _first_intro and PlayerManager.has_seen_module_intro(str(_modules[_selected].id)):
		_body.inbox = true
		_chapter = _next_playable()
	_first_intro = false
	_refresh()

func on_exit() -> void:
	_last_tap_index = -1
	_active = false
	visible = false
	if _slide: _slide.kill()
	set_process(false)
	_blocker.hide()
	if _sweep: _sweep.kill()
	_body.sweep = 1.0

func consume_back() -> bool:
	if _blocker.visible:
		_skip_motion()
	elif _body.inbox:
		_turn_page(false)
	elif not _live_dashboard:
		Router.replace_all(&"dashboard")
	elif _desk or SettingsService.reduced_motion:
		Router.pop()
	else:
		_closing = true
		_blocker.show()
		set_process(true)
	return true

func _session_changed(_signed_in: bool) -> void:
	_last_tap_index = -1
	_selected = 0
	_first_intro = false
	_body.inbox = false
	_slide_target = false
	_request_refresh()

func _request_refresh() -> void:
	if not _active or _queued:
		return
	_queued = true
	_refresh.call_deferred()

func _refresh() -> void:
	_queued = false
	if not is_inside_tree() or not _active:
		return
	var scale_y: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	var font: int = maxi(25, ceili(15.0 / scale_y))
	_touch = maxf(58, ceilf(48 / scale_y))
	_title.add_theme_font_size_override("font_size", maxi(18, ceili(10.0 / scale_y)))
	_avatar.size = Vector2.ONE * (_touch * 0.70)
	_avatar.position = Vector2(8, (_touch - _avatar.size.y) * 0.5)
	for button: Button in [_back, _upgrades, _settings, _profile, _skip, _intro, _practice]:
		button.custom_minimum_size = Vector2(maxf(110, _touch), _touch)
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.add_theme_font_size_override("font_size", font - 4 if button in [_practice, _intro] else font)
		for state: String in ["normal", "pressed", "hover"]:
			var box: StyleBoxFlat = UI.box(Color("102040") if state == "normal" else Art.CYAN, Color("365584"), 10)
			box.shadow_size = 0
			if button == _profile:
				box.content_margin_left = _avatar.size.x + 16
				button.custom_minimum_size.x = maxf(_touch, _avatar.size.x + 26)
			button.add_theme_stylebox_override(state, box)
	_breach_button.add_theme_font_size_override("font_size", font + 9)
	_fit_profile()
	if not _can_open():
		_last_tap_index = -1
		_body.inbox = false
	_preview_module(_selected)
	_layout()

func _fit_profile() -> void:
	if not _avatar: return
	var display: String = AuthService.display_name().to_upper()
	var space: float = _profile.size.x - _avatar.size.x - 28
	var font: int = _back.get_theme_font_size("font_size")
	_profile.accessibility_name = "Profile, " + display
	if UI.FONT.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, font).x > space:
		display = "PROFILE"
		font = mini(font, floori(font * space / UI.FONT.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, font).x))
	_profile.text = display if font >= 19 else ""
	_profile.add_theme_font_size_override("font_size", maxi(19, font))

func _row_style(fill: Color, border: Color = Color("244884")) -> StyleBoxFlat:
	var style: StyleBoxFlat = UI.box(fill, border, 0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.corner_detail = 2
	style.shadow_size = 0
	return style

func _layout() -> void:
	var w: float = _body.size.x
	var h: float = _body.size.y
	if w <= 0 or h <= 0: return
	_body.margin_left = _body.global_position.x
	_body.margin_top = _body.global_position.y
	# On short displays the phone occupies the right end of the header too.
	# Reserve enough height for five full-size chapter targets in either view.
	var compact: bool = h * 0.72 < 5 * _touch
	var room: float = h + (_body.position.y if compact else 0.0)
	var height: float = minf(room * 0.974, maxf(w * 0.535, 5 * _touch / 0.73))
	var width: float = minf(height * 0.605, w * 0.30)
	_phone.size = Vector2(width, height).round()
	_phone.pivot_offset = _phone.size * 0.5
	_dock = Vector2(w * 0.818, h - room * 0.50)
	_header.size_flags_horizontal = SIZE_SHRINK_BEGIN if compact else SIZE_FILL
	_header.custom_minimum_size.x = roundf(_dock.x - width * 0.5 - 18.0) if compact else 0.0
	_title.text = "STORY" if compact else "STORY / DEPLOY"
	_title.visible = not compact or _header.custom_minimum_size.x > 9.4 * _touch
	_wallet.text = ("THREAT %d\nCREDITS %d" if compact else "THREAT %d   /   CREDITS %d") % [PlayerManager.pvp_tokens, maxi(0, PlayerManager.credits)]
	_wallet.add_theme_font_size_override("font_size", _back.get_theme_font_size("font_size") - (4 if compact else 1))
	_layout_cards()
	_breach_button.size = Vector2(w * 0.333, maxf(_touch, h * 0.128)).round()
	_body.action = Rect2(Vector2(w * 0.022, h * 0.975 - _breach_button.size.y).round(),_breach_button.size)
	_extras.reset_size()
	_skip.size = _back.get_combined_minimum_size()
	_skip.position = _header.get_parent_control().global_position - global_position
	_animate_boot()

func _layout_cards() -> void:
	var height: float = _phone.size.y
	var inset: float = roundf(_phone.size.x * 0.078)
	var rows: int = 5 if _phone.inbox else 3
	var bottom: float = roundf(height * 0.918)
	_phone.list_top = minf(roundf(height * 0.216), bottom - rows * _touch)
	_tray.position = Vector2(inset, _phone.list_top)
	_tray.size = Vector2(_phone.size.x - inset * 2, bottom - _phone.list_top)
	var gap: float = floorf(minf(_phone.size.x * 0.027, (_tray.size.y - rows * _touch) / (rows - 1)))
	var step: float = (_tray.size.y + gap) / rows
	var column: float = (_tray.size.x + gap) * 0.5
	for i: int in _cards.size():
		var card: Button = _cards[i]
		var full: bool = _phone.inbox or i == 4
		var row: int = i if _phone.inbox else floori(i * 0.5)
		card.position = Vector2(0 if full else (i % 2) * column, step * row).round()
		card.size = Vector2(_tray.size.x if full else column - gap, step - gap).round()
		card.pivot_offset = card.size * 0.5
		_faces[i].fit()
	_phone.queue_redraw()

func _lock_reason(index: int) -> String:
	if _is_unlocked(index): return ""
	if index > 0 and not PlayerManager.can_access_lesson_module(str(_modules[index].id)):
		return "Clear Module %d in Lessons,\nthen finish Module %d Lesson 1." % [index, index + 1]
	return "Finish Module %d Lesson 1,\nincluding its quiz and simulation." % (index + 1)

func _preview_module(index: int) -> void:
	if index < 0 or index >= _modules.size(): return
	var changed: bool = index != _body.module_index
	_phone.inbox = _body.inbox
	_phone.queue_redraw()
	_selected = index
	for i: int in _cards.size():
		var face: Art.AppFace = _faces[i]
		face.inbox = _body.inbox
		face.selected = i == (_chapter if _body.inbox else index)
		face.glyph.visible = not _body.inbox and i != 2
		var id: String = _chapter_id(i)
		face.lock.visible = not PlayerManager.story_unlocked(id) if _body.inbox else not _is_unlocked(i)
		if _body.inbox:
			var progress: Dictionary = PlayerManager.chapter_progress.get(id, {})
			face.caption = _wrap(Art.chapter_title(index, i), 21)
			face.status = "LOCKED" if face.lock.visible else "REPLAY" if progress.get("completed",false) else "NEW" if progress.is_empty() else "RESUME"
		face.queue_redraw()
		var card: Button = _cards[i]
		card.accessibility_name = "%s, %s" % [_modules[i].title, "locked" if face.lock.visible else "selected" if face.selected else "available"]
		if _body.inbox: card.accessibility_name = "Chapter %d. %s. %s" % [i + 1, face.caption, face.status]
		card.accessibility_description = "Tap for unlock details." if face.lock.visible else "Tap to preview. Double-tap or use the action button to open."
		var style: StyleBoxFlat = _row_style(Color("203A40"), Color("8dc9bd")) if face.selected else _row_style(Color("0A1730"))
		card.add_theme_stylebox_override("normal", style)
		card.add_theme_stylebox_override("hover", style)
	var module: Dictionary = _modules[index]
	_body.module_index = index
	_body.title = str(module.title).to_upper()
	_body.domain = str(module.domain).to_upper()
	_body.reason = _lock_reason(index)
	_body.chapters.clear()
	for number: int in range(1, 6):
		var id: String = "mod_%02d_ch_%02d" % [index + 1, number]
		_body.chapters.append(bool(PlayerManager.story_checkpoint(id, false).get("completed", false)))
	var total: int = LessonCatalog.lesson_count(module.id)
	_body.lessons = "LESSONS  %d/%d" % [clampi(PlayerManager.get_lesson_progress(module.id), 0, total), total]
	_breach_button.disabled = not _can_open()
	_breach_button.text = "LOCKED" if _breach_button.disabled else "START STORY" if _module_route(index).route == &"module_intro" else "CHAPTER SELECT"
	_extras.visible = _body.inbox
	_practice.visible = _body.inbox and not LessonCatalog.practice_recommendation(PlayerManager).is_empty()
	_intro.disabled = index == 4 and not PlayerManager.story_unlocked(_chapter_id(0))
	if _body.inbox:
		var id: String = _chapter_id(_chapter)
		var status: String = _faces[_chapter].status
		_body.chapter = _chapter
		_body.subject = Art.chapter_title(index, _chapter)
		_body.cover = Art.chapter_art(index, _chapter)
		_body.stars = PlayerManager.story_stars(id).size()
		_body.reason = _wrap(PlayerManager.story_access_reason(id), 23) if status == "LOCKED" else ""
		if _body.reason.begins_with("FINISH PREVIOUS"):
			_body.reason = "Finish Chapter %d first." % _chapter if _chapter > 0 else "Finish Case %02d first." % index
		_breach_button.disabled = status == "LOCKED"
		_breach_button.text = "%s  /  CH %02d" % ["START" if status == "NEW" else status, _chapter + 1]
	_breach_button.accessibility_description = _body.reason
	if changed or _body.portrait == null: _body.sync_portrait()
	_body.queue_redraw()
	if changed and not SettingsService.reduced_motion and _active and visible:
		if _sweep: _sweep.kill()
		_sweep = create_tween()
		_sweep.tween_property(_body, "sweep", 1.0, 0.24).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _wrap(copy: String, limit: int) -> String:
	if copy.length() <= limit: return copy
	var pivot: int = copy.rfind(" ", limit)
	if pivot < 0: return copy
	return copy.left(pivot) + "\n" + copy.substr(pivot + 1)

func _chapter_id(i: int) -> String:
	return "mod_%02d_ch_%02d" % [_selected + 1, i + 1]

func _next_playable() -> int:
	for i: int in 5:
		var id: String = _chapter_id(i)
		if not PlayerManager.chapter_progress.get(id, {}).get("completed",false): return i
	return 0

func _select_module(index: int) -> void:
	if not _active or _blocker.visible or Router.is_busy(): return
	# Cases and chapters reuse the same buttons. A default highlight isn't a tap.
	var now: int = Time.get_ticks_msec()
	if index == _last_tap_index and now - _last_tap_ms <= DOUBLE_TAP_MS:
		_on_breach_pressed()
		return
	if _body.inbox:
		_chapter = index
		_preview_module(_selected)
	else:
		_preview_module(index)
	_last_tap_index = -1 if _breach_button.disabled else index
	_last_tap_ms = now

func _open_perks() -> void:
	if not _active or _blocker.visible or Router.is_busy(): return
	_last_tap_index = -1
	var args: Dictionary = {}
	if _body.inbox:
		var id: String = _chapter_id(_chapter)
		args = {"chapter_id":id, "replay":PlayerManager.chapter_progress.get(id, {}).get("completed", false)}
	Router.push(&"upgrades", args)

func _open_chapter(index: int) -> void:
	if not _can_open(): return
	var id: String = _chapter_id(index)
	if not PlayerManager.story_unlocked(id):
		AudioManager.play_sfx("ui_error")
		return
	var definition: GDScript = PlayerManager.story_definition(id)
	if definition == null: return
	var route: StringName = &"confrontation" if definition.get("HEARING") == true else &"survey_chapter"
	var replay: bool = PlayerManager.chapter_progress.get(id, {}).get("completed",false)
	Router.open_phone_message(route, {"chapter_id":id, "replay":replay, "from_inbox":true}, _cards[index])

func _play_intro() -> void:
	if _active and _can_open() and not _intro.disabled:
		Router.open_phone_message(&"module_intro", {"module_index":_selected}, _cards[_chapter])

func _turn_page(inbox: bool) -> void:
	_last_tap_index = -1
	_slide_target = inbox
	if inbox: _chapter = _next_playable()
	if SettingsService.reduced_motion:
		_set_page()
		return
	_blocker.show()
	var direction: float = 1.0 if inbox else -1.0
	_slide = create_tween()
	_slide.tween_method(_offset_rows, 0.0, -direction, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slide.tween_callback(_set_page)
	_slide.tween_method(_offset_rows, direction, 0.0, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slide.tween_callback(_blocker.hide)

func _set_page() -> void:
	_body.inbox = _slide_target and _can_open()
	_preview_module(_selected)
	_layout_cards()
	_extras.reset_size()
	_animate_boot()

func _offset_rows(amount: float) -> void:
	for i: int in _cards.size():
		var card: Button = _cards[i]
		var x: float = _tray.size.x - card.size.x if not _phone.inbox and i % 2 == 1 else 0.0
		card.position.x = roundf(x + amount * _tray.size.x)

func _skip_tap(event: InputEvent) -> void:
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		_blocker.accept_event()
		if not event.is_pressed(): _skip_motion()

func _skip_motion() -> void:
	if not _blocker.visible: return
	if _slide and _slide.is_running():
		_slide.kill()
		_set_page()
		_blocker.hide()
	else:
		_finish_boot()

func _process(delta: float) -> void:
	var before: float = _time
	_time += -delta * 1.65 if _closing else delta
	if _time >= BOOT_SECONDS or _time <= 0 or SettingsService.reduced_motion:
		_finish_boot()
		return
	if before < 0.41 and _time >= 0.41: AudioManager.play_sfx("command_open")
	if before < 0.97 and _time >= 0.97: AudioManager.play_sfx("command_snap")
	_animate_boot()

func _finish_boot() -> void:
	set_process(false)
	_time = 0.0 if _closing else BOOT_SECONDS
	_blocker.hide()
	_animate_boot()
	if _closing: Router.pop()

# The camera arrives at the upright phone before the case list unfolds.
func frame_handset(travel: float, display: Rect2) -> void:
	var before: float = _time
	_time = BOOT_SECONDS * clampf((travel - 0.62) / 0.38, 0.0, 1.0)
	visible = travel >= 0.67
	if not visible: return
	if before < 0.41 and _time >= 0.41: AudioManager.play_sfx("command_open")
	if before < 0.97 and _time >= 0.97: AudioManager.play_sfx("command_snap")
	_animate_boot()
	var unfold: float = smoothstep(0.67, 1.0, travel)
	var origin: Vector2 = _body.get_global_transform().affine_inverse() * display.get_center()
	_phone.position = origin.lerp(_dock, unfold) - _phone.pivot_offset
	_phone.scale = Vector2.ONE * lerpf(display.size.y / maxf(1.0,_phone.size.y), 1.0, unfold)

func _animate_boot() -> void:
	var rise: float = smoothstep(0.0, 0.56, _time)
	var zoom: float = smoothstep(0.47, 1.19, _time)
	var unfold: float = smoothstep(0.68, BOOT_SECONDS, _time)
	var center: Vector2 = Vector2(_body.size.x * 0.5, (_body.size.y - _body.position.y) * 0.5)
	var start: Vector2 = Vector2(0, size.y)
	var raised: Vector2 = Vector2(start.x, size.y * 0.035)
	var raised_center: Vector2 = center + start.lerp(raised, rise) * (1.0 - zoom)
	_phone.position = (raised_center.lerp(_dock, unfold) - _phone.pivot_offset).round()
	_phone.scale = Vector2.ONE * lerpf(0.54, 1.0, zoom)
	_phone.pulse = smoothstep(0.34, 1.16, _time)
	_phone.wake = smoothstep(0.34, 0.65, _time)
	_phone.boot_text = "STORY ONLINE".left(clampi(int((_time - 0.37) * 42),0,12)) + "_" if _time < 0.75 else ""
	_phone.queue_redraw()
	_blur.set_shader_parameter("depth", smoothstep(0.1, 0.81, _time))
	_crt.modulate.a = 0.5 * unfold
	_body.unfold = unfold
	_body.queue_redraw()
	_header.position.y = -_body.position.y * (1.0 - unfold)
	_header.modulate.a = 1.0 if unfold > 0.0 else 0.0
	_breach_button.position = _body.action.position - Vector2(size.x * (1.0 - unfold), 0)
	var center_x: float = (_body.action.end.x + _dock.x - _phone.pivot_offset.x) * 0.5
	_extras.position = (Vector2(center_x, _body.action.get_center().y) - _extras.size * 0.5).round()
	for i: int in _cards.size():
		var light: float = smoothstep(0.75 + i * 0.046, 0.92 + i * 0.046, _time)
		_cards[i].visible = light > 0
		_cards[i].scale = Vector2.ONE * maxf(0.001, light)

func _first_unlocked() -> int:
	for i: int in _modules.size():
		if _is_unlocked(i):
			return i
	return 0

func _is_unlocked(index: int) -> bool:
	if index < 0 or index >= _modules.size():
		return false
	return PlayerManager.is_module_deploy_unlocked(str(_modules[index].id))

func _is_complete(index: int) -> bool:
	if index < 0 or index >= _modules.size():
		return false
	var module_id: String = str(_modules[index].id)
	return PlayerManager.get_lesson_progress(module_id) >= LessonCatalog.lesson_count(module_id)

func _can_open() -> bool:
	return not _modules.is_empty() and _is_unlocked(_selected)

func _on_breach_pressed() -> void:
	_last_tap_index = -1
	if _active and not _blocker.visible and not Router.is_busy() and not _breach_button.disabled and _can_open():
		if _body.inbox: _open_chapter(_chapter)
		else: _open_module(_selected)

func _module_route(index: int) -> Dictionary:
	var module_id: String = "mod_%02d" % (index + 1)
	var intro_available: bool = index != 4 or PlayerManager.story_unlocked(module_id + "_ch_01")
	var needs_intro: bool = intro_available and index in [0,1,2,3,4] and not PlayerManager.has_seen_module_intro(module_id) and PlayerManager.chapter_progress.get(module_id + "_ch_01", {}).is_empty()
	return {"route": &"module_intro" if needs_intro else &"stage_select", "args": {"module_index": index, "chapters": not needs_intro}}

func _open_module(index: int) -> void:
	if not _is_unlocked(index):
		return
	var destination: Dictionary = _module_route(index)
	if destination.route == &"module_intro":
		_first_intro = true
		Router.open_phone_message(destination.route, destination.args, _cards[index])
	else:
		_turn_page(true)
