extends BaseScreen
const UI = preload("res://src/ui/screens/intel/study_ui.gd")
const ACCENTS := [Color("8dc9bd"), Color("adcca6"), Color("a8bfd7"), Color("c8baa0"), Color("c3b6cf")]
const COMPLETED_INK := Color("a0dcae")
const COMPLETED_FILL := Color("193a2b")
const COMPLETED_SELECTED_FILL := Color("254c36")

var _modules: Array[Dictionary] = []
var _module_index := 0
var _selected := 0
var _active := false
var _queued := false
var _font := 28
var _touch := 64.0
var _poll := 0.0
var _seen := ""
var _rows: Array[Button] = []
var _back: Button
var _settings: Button
var _profile: Button
var _avatar: TextureRect
var _title: Label
var _wallet: Label
var _body: HBoxContainer
var _detail: VBoxContainer
var _stage_list: VBoxContainer
var _summary: Label
var _completion: ProgressBar
var _breach_button: Button
var _header: HBoxContainer
var _profile_name: Label
var _profile_rank: Label
var _briefing_tween: Tween
const MODULE_TWO_TITLES: PackedStringArray = ["The Missing Delivery", "A Code I Didn't Request", "The Familiar Name", "Last Chance", "Keep the Code"]
const MODULE_THREE_TITLES: PackedStringArray = ["The Helpful Caller", "They Know My Name", "Don't Hang Up", "Call Back, Safely", "The Voice Loses Control"]
const MODULE_FIVE_TITLES: PackedStringArray = ["A Gift for the Club","Just Open It","Everyone Already Has It","Four Connections","Close the Connection"]
const MODULE_FOUR_TITLES: PackedStringArray = ["Here to Help", "A Consistent Story", "The Exception", "Ask the Real Office", "The Mask Holds"]
var _chapter_preview: ChapterPreview
var _intro_button: Button
var _practice_button: Button

class ChapterPreview extends Control:
	var artwork: Texture2D
	var chapter: int = 1
	var module_two: bool = false
	var module_three: bool = false
	var module_five: bool = false
	var module_four: bool = false
	var authored: bool = true
	var chapter_title: String = ""
	var sealed: bool = false
	var started: bool = false
	var unlocked: bool = true

	func _text(value: String, point: Vector2, pixels: int, ink: Color) -> void:
		draw_string(UI.FONT, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, ink)

	func _draw() -> void:
		var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
		var u: float = 1.0 / physical
		var bounds: Rect2 = Rect2(Vector2.ZERO, size)
		var panel: StyleBoxFlat = UI.box(Color("13242d"), Color("8dc9bd"), 0)
		draw_style_box(panel, bounds)
		if artwork != null and chapter <= 5:
			var source: Vector2 = artwork.get_size()
			var ratio: float = maxf(size.x / source.x, size.y / source.y)
			var crop: Vector2 = size / ratio
			draw_texture_rect_region(artwork, bounds.grow(-2), Rect2((source - crop) * 0.5, crop))
		# Darken only enough to keep cream text readable, with a stronger lower fade.
		for band: int in 64:
			var p: float = float(band) / 63.0
			var opacity: float = lerpf(0.18, 0.98, smoothstep(0.12, 0.82, p))
			draw_rect(Rect2(2, 2 + band * (size.y - 4) / 64.0, size.x - 4, (size.y - 4) / 64.0), Color(UI.BG, opacity))
		var margin: float = 20 * u
		var small: int = ceili(16 * u)
		_text("MODULE 05   /   TEMPTING OFFERS" if module_five else "MODULE 04   /   FAKE STORIES" if module_four else "MODULE 03   /   PHONE TRICKS" if module_three else "MODULE 02   /   TEXT TRICKS" if module_two else "MODULE 01   /   EMAIL TRICKS", Vector2(margin, 30 * u), small, UI.TEAL)
		var title_y: float = maxf(95 * u, size.y - (70 if sealed else 102) * u)
		_text("CHAPTER %02d" % chapter, Vector2(margin, title_y - 34 * u), small, UI.TEAL)
		_text(chapter_title if module_two or module_three or module_four or module_five else "The Survey" if chapter == 1 else ("The Advisor Email" if chapter == 2 else ("The Payout" if chapter == 3 else ("The Prize" if chapter == 4 else "Confrontation"))), Vector2(margin, title_y), ceili(32 * u), UI.TEXT)
		_text(("A gift for the whole club." if chapter == 1 else "A poster with an installation prompt." if chapter == 2 else "Familiar words. Missing context." if chapter == 3 else "Two deliveries. A verified link." if chapter == 4 else "Chapter in development.") if module_five else ("A convincing story. An independent answer." if chapter == 5 else "An independent answer. A clear limit." if chapter == 4 else "An urgent request. An unverified exception." if chapter == 3 else "Three records. One unverified source." if chapter == 2 else "A convincing appointment. An unverified role.") if module_four else ("A convincing voice. A verifiable record." if chapter == 5 else "A second name. The same source." if chapter == 4 else "A reset code. A different promise." if chapter == 3 else "A name. A role. A public source." if chapter == 2 else "A professional voice. An unverified claim.") if module_three else ("The parcel arrives. The evidence stays." if chapter == 5 else "A deadline. A borrowed authority." if chapter == 4 else "A familiar face. An unfamiliar contact." if chapter == 3 else "A genuine code. A false instruction." if chapter == 2 else "A small fee. An unfamiliar request.") if module_two else "A friendly offer. Six messages." if chapter == 1 else ("A familiar name. An unfamiliar address." if chapter == 2 else ("The reward is ready. One more step." if chapter == 3 else ("The same morning. The same button." if chapter == 4 else "Four exhibits. One confrontation."))), Vector2(margin, title_y + 28 * u), ceili(16 * u), UI.TEXT)
		_text(("Who supplied the pack?" if chapter == 1 else "Inspect the file details." if chapter == 2 else "Find the original conversation." if chapter == 3 else "Who directed the switch?" if chapter == 4 else "") if module_five else "Check who confirms the story." if module_four else ("Choose your own route to Support." if chapter == 4 else "End the call. Keep control." if chapter == 3 else "Knowing is not permission." if chapter == 2 else "Choose where you verify.") if module_three else "Check the request. Keep the code." if module_two else "Something doesn't add up." if chapter == 1 else ("One character changes everything." if chapter == 2 else ("Read the destination. Not the promise." if chapter == 3 else ("Now you know what came before." if chapter == 4 else "Challenge the claim. Follow the evidence."))), Vector2(margin, title_y + 50 * u), ceili(16 * u), UI.TEXT)
		if sealed: return
		var status: String = ("COMPLETE CHAPTER %d" % (chapter - 1) if not unlocked else ("IN PROGRESS" if started else "READY TO BEGIN")) if chapter <= 5 else "COMING SOON"
		if module_two and chapter == 1 and not unlocked: status = "FINISH MODULE 1 + LESSON 1"
		if module_five and chapter == 1 and not unlocked: status = "FINISH MODULE 4 + LESSON 1"
		if module_four and chapter == 1 and not unlocked: status = "FINISH MODULE 3 + LESSON 1"
		if module_three and chapter == 1 and not unlocked: status = "FINISH MODULE 2 + LESSON 1"
		if not authored: status = "IN DEVELOPMENT"
		var badge: Rect2 = Rect2(margin, size.y - 31 * u, UI.FONT.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + 20 * u, 24 * u)
		var badge_style: StyleBoxFlat = UI.box(Color("203a40") if chapter == 1 else UI.PANEL, Color("48635f"), 0)
		draw_style_box(badge_style, badge)
		_text(status, badge.position + Vector2(10, 17) * u, small, UI.TEAL)

func _ready() -> void:
	_modules = LessonCatalog.modules()
	var shell := UI.shell(self, "MISSION\nSELECT", func() -> void: Router.request_back())
	_back = shell.back
	_title = shell.title
	_header = _title.get_parent()
	_header.add_theme_constant_override("separation", 14)
	_profile = UI.button("", func() -> void: Router.push(&"profile"))
	_profile.size_flags_horizontal = SIZE_EXPAND_FILL
	_profile.size_flags_stretch_ratio = 1.3
	for state in ["normal", "hover", "pressed"]:
		_profile.add_theme_stylebox_override(state, UI.box(Color("20373d") if state != "normal" else Color("13232c"), Color("48635f"), 10))
	_header.add_child(_profile)
	var band := HBoxContainer.new()
	band.add_theme_constant_override("separation", 12)
	band.mouse_filter = MOUSE_FILTER_IGNORE
	band.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	band.offset_left = 12
	band.offset_right = -12
	band.offset_top = 8
	band.offset_bottom = -8
	_profile.add_child(band)
	_avatar = TextureRect.new()
	_avatar.custom_minimum_size = Vector2(48, 48)
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar.mouse_filter = MOUSE_FILTER_IGNORE
	band.add_child(_avatar)
	var identity := UI.column(band, 3)
	identity.mouse_filter = MOUSE_FILTER_IGNORE
	identity.size_flags_horizontal = SIZE_EXPAND_FILL
	identity.size_flags_vertical = SIZE_SHRINK_CENTER
	_profile_name = UI.label("")
	_profile_rank = UI.label("", 24, UI.MUTED)
	for label in [_profile_name, _profile_rank]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		identity.add_child(label)
	_wallet = UI.label("", 24)
	_wallet.autowrap_mode = TextServer.AUTOWRAP_OFF
	_wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header.add_child(_wallet)
	_settings = UI.button("SETTINGS", func() -> void: Router.push(&"settings"))
	_header.add_child(_settings)
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 20)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	shell.layout.add_child(_body)
	var briefing := UI.column(_body, 12)
	briefing.size_flags_horizontal = SIZE_EXPAND_FILL
	briefing.size_flags_stretch_ratio = 0.55
	_detail = UI.scroll_column(briefing)
	_breach_button = UI.button("DEPLOY  >", _on_breach_pressed, true)
	briefing.add_child(_breach_button)
	_intro_button = UI.button("REPLAY INTRO", func() -> void: Router.push(&"module_intro", {"module_index":_module_index}))
	_intro_button.hide()
	var chapter_actions: HFlowContainer = HFlowContainer.new()
	chapter_actions.add_theme_constant_override("h_separation",12)
	chapter_actions.add_theme_constant_override("v_separation",8)
	chapter_actions.alignment = FlowContainer.ALIGNMENT_CENTER
	briefing.add_child(chapter_actions)
	chapter_actions.add_child(_intro_button)
	_practice_button = UI.button("PRACTICE",func() -> void: Router.push(&"lesson_player",{"practice":true}))
	chapter_actions.add_child(_practice_button)
	var missions := UI.column(_body, 12)
	missions.size_flags_horizontal = SIZE_EXPAND_FILL
	missions.size_flags_stretch_ratio = 0.45
	_summary = UI.label("")
	missions.add_child(_summary)
	_completion = ProgressBar.new()
	_completion.show_percentage = false
	_completion.custom_minimum_size.y = 8
	_completion.mouse_filter = MOUSE_FILTER_IGNORE
	_completion.add_theme_stylebox_override("background", UI.box(UI.PANEL, UI.PANEL, 0))
	_completion.add_theme_stylebox_override("fill", UI.box(UI.TEAL, UI.TEAL, 0))
	missions.add_child(_completion)
	_stage_list = UI.scroll_column(missions)
	_stage_list.add_theme_constant_override("separation", 10)
	get_viewport().size_changed.connect(_request_refresh)
	AuthService.progress_changed.connect(_request_refresh)
	AuthService.session_changed.connect(_session_changed)
	AssetManager.sync_finished.connect(_chapter_art_ready)
	(_detail.get_parent() as ScrollContainer).resized.connect(_fit_chapter_preview)
	set_process(false)

func on_enter(args: Dictionary) -> void:
	_modules = LessonCatalog.modules()
	_module_index = clampi(int(args.get("module_index", 0)), 0, maxi(0, _modules.size() - 1))
	# Old navigation arguments also return to the current school-story chapters.
	_selected = 0
	_active = true
	visible = true
	AssetManager.bind_texture(_avatar, "ui_pfp")
	_refresh_all()
	(_stage_list.get_parent() as ScrollContainer).set_deferred("scroll_vertical", 0)
	(_detail.get_parent() as ScrollContainer).set_deferred("scroll_vertical", 0)
	set_process(true)

func on_resume() -> void:
	_active = true
	visible = true
	_refresh_all()
	set_process(true)

func on_exit() -> void:
	if _briefing_tween != null:
		_briefing_tween.kill()
	_active = false
	visible = false
	set_process(false)

func _session_changed(_signed_in: bool) -> void:
	_selected = 0
	_request_refresh()

func _state_key() -> String:
	return str([PlayerManager.completed_lessons,
		PlayerManager.lesson_progress,
		PlayerManager.credits, PlayerManager.pvp_tokens, PlayerManager.chapter_progress])

func _process(delta: float) -> void:
	_poll += delta
	if _poll < 0.5:
		return
	_poll = 0
	if _state_key() != _seen:
		_request_refresh()

func _request_refresh() -> void:
	if not _active or _queued:
		return
	_queued = true
	_refresh_all.call_deferred()

func _refresh_all() -> void:
	_queued = false
	if not _active or not is_inside_tree():
		return
	_seen = _state_key()
	var scale_y := maxf(0.1, get_viewport().get_final_transform().get_scale().y)
	_font = maxi(28, ceili(16 / scale_y))
	_touch = maxf(64, ceilf(48 / scale_y))
	for button in [_back, _settings, _profile, _breach_button]:
		button.custom_minimum_size.y = _touch
		button.add_theme_font_size_override("font_size", _font)
	for button in [_back, _settings]:
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.custom_minimum_size.x = 120 if button == _back else 148
	_title.add_theme_font_size_override("font_size", maxi(20, ceili(12 / scale_y)))
	_profile.custom_minimum_size = Vector2(260, maxf(_touch, _font * 2 + 24))
	_profile_name.text = AuthService.display_name().to_upper()
	_profile_rank.hide()
	_profile.tooltip_text = "%s — Open profile" % AuthService.display_name()
	_profile_name.add_theme_font_size_override("font_size", _font)
	_profile_rank.add_theme_font_size_override("font_size", _font - 4)
	_wallet.text = "THREAT   %d\nCREDITS  %d" % [PlayerManager.pvp_tokens, maxi(0, PlayerManager.credits)]
	_wallet.add_theme_font_size_override("font_size", _font - 2)
	_title.text = "CHAPTER\nSELECT"
	_intro_button.visible = true
	_intro_button.disabled = _module_index == 4 and not PlayerManager.story_unlocked("mod_05_ch_01")
	_practice_button.visible = not LessonCatalog.practice_recommendation(PlayerManager).is_empty()
	_profile.size_flags_horizontal = SIZE_SHRINK_END
	_profile.custom_minimum_size = Vector2(210 / scale_y, _touch)
	_profile_name.add_theme_font_size_override("font_size", ceili(20 / scale_y))
	_profile_rank.add_theme_font_size_override("font_size", ceili(16 / scale_y))
	_wallet.text = "%d CREDITS" % maxi(0, PlayerManager.credits)
	_wallet.add_theme_color_override("font_color", UI.TEXT)
	for button: Button in [_back, _settings, _intro_button, _practice_button]: UI.style_button(button)
	UI.style_button(_breach_button, true)
	_intro_button.custom_minimum_size.y = _touch
	_practice_button.custom_minimum_size.y = _touch
	_practice_button.add_theme_font_size_override("font_size",ceili(16 / scale_y))
	_practice_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	_intro_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	_intro_button.add_theme_font_size_override("font_size", ceili(16 / scale_y))
	_intro_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_body.add_theme_constant_override("separation", ceili(24 / scale_y))
	_build_chapters()

func _on_breach_pressed() -> void:
	var chapter_id: String = _chapter_id(_selected + 1)
	if _active and _selected < 5 and PlayerManager.story_unlocked(chapter_id):
		Router.push(&"confrontation" if PlayerManager.story_definition(chapter_id).get("HEARING") == true else &"upgrades", {"deploy":true, "chapter_id":chapter_id, "replay": bool(PlayerManager.chapter_progress.get(chapter_id, {}).get("completed", false))})

func _build_chapters() -> void:
	if _briefing_tween != null: _briefing_tween.kill()
	_detail.modulate.a = 1.0
	var focused: int = -1
	for index: int in _rows.size():
		if _rows[index].has_focus(): focused = index
	var chapter_id: String = _chapter_id(_selected + 1)
	var progress: Dictionary = PlayerManager.chapter_progress.get(chapter_id, {})
	var complete: bool = bool(progress.get("completed", false))
	var sealed_count: int = 0
	for chapter_number: int in range(1, 6):
		var id: String = _chapter_id(chapter_number)
		if PlayerManager.chapter_progress.get(id, {}).get("completed", false): sealed_count += 1
	_summary.text = "CHAPTERS    /    %d OF 5 SEALED" % sealed_count
	_summary.add_theme_font_size_override("font_size", _font - 2)
	_completion.max_value = 5
	_completion.value = sealed_count
	_completion.add_theme_stylebox_override("fill", UI.box(COMPLETED_INK if complete else UI.TEAL, COMPLETED_INK if complete else UI.TEAL, 0))
	UI.clear(_stage_list)
	_rows.clear()
	for index: int in 5:
		var id: String = _chapter_id(index + 1)
		var completed: bool = PlayerManager.chapter_progress.get(id, {}).get("completed", false)
		var unlocked: bool = PlayerManager.story_unlocked(id)
		var selected: bool = index == _selected
		var caption: String = chapter_title(_module_index, index)
		var status: String = "AVAILABLE" if unlocked else PlayerManager.story_access_reason(id)
		var row: Button = UI.button("", _select_chapter.bind(index))
		row.accessibility_name = "Chapter %d. %s. %s" % [index + 1, caption, "Completed." if completed else status]
		var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
		row.custom_minimum_size.y = 84 / physical
		var fill: Color = (COMPLETED_SELECTED_FILL if selected else COMPLETED_FILL) if completed else (Color("203a40") if selected else Color("13232c"))
		var border: Color = COMPLETED_INK if completed else (ACCENTS[0] if selected else Color("364951"))
		row.add_theme_stylebox_override("normal", UI.box(fill, border, 14))
		row.add_theme_stylebox_override("hover", UI.box(Color("30543d") if completed else Color("29444a"), border, 14))
		row.add_theme_stylebox_override("pressed", UI.box(COMPLETED_SELECTED_FILL if completed else Color("304c50"), UI.GOLD, 14))
		_stage_list.add_child(row)
		_rows.append(row)
		var content: HBoxContainer = HBoxContainer.new()
		content.mouse_filter = MOUSE_FILTER_IGNORE
		content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		content.offset_left = 18 / physical
		content.offset_right = -18 / physical
		content.offset_top = 12 / physical
		content.offset_bottom = -12 / physical
		content.add_theme_constant_override("separation", ceili(16 / physical))
		row.add_child(content)
		var number: Label = UI.label("%02d" % (index + 1), maxi(_font + 10, ceili(24 / physical)), COMPLETED_INK if completed else (ACCENTS[0] if index == 0 else UI.MUTED))
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.custom_minimum_size.x = 48 / physical
		content.add_child(number)
		var copy: VBoxContainer = UI.column(content, 6)
		copy.mouse_filter = MOUSE_FILTER_IGNORE
		copy.size_flags_vertical = SIZE_SHRINK_CENTER
		copy.size_flags_horizontal = SIZE_EXPAND_FILL
		copy.add_child(UI.label(caption, maxi(_font, ceili(21 / physical)), UI.TEXT))
		if not completed:
			copy.add_child(UI.label(status, maxi(_font - 3, ceili(14 / physical)), ACCENTS[0] if index == 0 else UI.MUTED))
		var trailing: VBoxContainer = UI.column(content, ceili(5 / physical))
		trailing.mouse_filter = MOUSE_FILTER_IGNORE
		trailing.size_flags_vertical = SIZE_SHRINK_CENTER
		if id in PlayerManager.StoryRewards.IDS:
			var earned: Array[String] = PlayerManager.story_stars(id)
			var definition: GDScript = PlayerManager.story_definition(id)
			var stars: HBoxContainer = HBoxContainer.new()
			stars.name = "ChapterStars"
			stars.mouse_filter = MOUSE_FILTER_IGNORE
			stars.size_flags_horizontal = SIZE_SHRINK_END
			stars.add_theme_constant_override("separation", ceili(3 / physical))
			trailing.add_child(stars)
			row.accessibility_name += " %d of 3 stars earned." % earned.size()
			for objective: String in definition.STAR_IDS:
				var star: UI.ObjectiveStar = UI.ObjectiveStar.new()
				star.earned = objective in earned
				star.custom_minimum_size = Vector2(24,24) / physical
				star.mouse_filter = MOUSE_FILTER_IGNORE
				star.accessibility_name = str(definition.STAR_GOALS[objective]).get_slice(" / ",0) + (". Earned." if star.earned else ". Not earned.")
				stars.add_child(star)
		if completed:
			var badge: Label = UI.label("COMPLETED", ceili(14 / physical), COMPLETED_INK)
			badge.name = "CompletionBadge"
			badge.autowrap_mode = TextServer.AUTOWRAP_OFF
			badge.size_flags_vertical = SIZE_SHRINK_CENTER
			badge.size_flags_horizontal = SIZE_SHRINK_END
			badge.add_theme_stylebox_override("normal", UI.box(Color("0e271b"), Color("5b936a"), ceili((5 if id == "mod_01_ch_01" else 8) / physical)))
			trailing.add_child(badge)
		if not unlocked:
			var lock: IntelPixelIcon = IntelPixelIcon.new()
			lock.kind = IntelPixelIcon.Kind.LOCK
			lock.ink_override = UI.MUTED
			lock.custom_minimum_size = Vector2(20,20) / physical
			lock.size_flags_vertical = SIZE_SHRINK_CENTER
			lock.mouse_filter = MOUSE_FILTER_IGNORE
			lock.size_flags_horizontal = SIZE_SHRINK_END
			trailing.add_child(lock)
	UI.clear(_detail)
	_chapter_preview = ChapterPreview.new()
	_chapter_preview.chapter = _selected + 1
	_chapter_preview.module_two = _module_index == 1
	_chapter_preview.module_five = _module_index == 4
	_chapter_preview.module_four = _module_index == 3
	_chapter_preview.module_three = _module_index == 2
	_chapter_preview.authored = PlayerManager.story_definition(chapter_id) != null
	_chapter_preview.chapter_title = chapter_title(_module_index, _selected) if _module_index != 0 else ""
	_chapter_preview.sealed = complete
	_chapter_preview.started = not progress.is_empty()
	_chapter_preview.unlocked = PlayerManager.story_unlocked(chapter_id)
	_chapter_preview.artwork = _selected_chapter_art()
	_chapter_preview.mouse_filter = MOUSE_FILTER_IGNORE
	_chapter_preview.accessibility_name = "The Survey. A friendly offer. Six messages." if _selected == 0 else ("The Advisor Email. A familiar name. An unfamiliar address." if _selected == 1 else ("The Payout. Read the destination, not the promise." if _selected == 2 else ("The Prize. Return to the morning from the intro." if _selected == 3 else "Confrontation. Challenge the claim. Follow the evidence.")))
	if _module_index in [1,2,3,4]: _chapter_preview.accessibility_name = _chapter_preview.chapter_title
	_detail.add_child(_chapter_preview)
	_fit_chapter_preview()
	if _selected < 5:
		_breach_button.text = "REPLAY" if complete else ("CONTINUE" if not progress.is_empty() else "START")
		_breach_button.disabled = not PlayerManager.story_unlocked(chapter_id)
		if _breach_button.disabled: _breach_button.text = PlayerManager.story_access_reason(chapter_id)
	else:
		_breach_button.text = "COMING SOON"
		_breach_button.disabled = true
	if focused >= 0 and focused < _rows.size(): _rows[focused].grab_focus()

func _fit_chapter_preview() -> void:
	if not is_instance_valid(_chapter_preview): return
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	_chapter_preview.custom_minimum_size.y = maxf(190 / physical, (_detail.get_parent() as Control).size.y - 2)
	_chapter_preview.queue_redraw()

func _chapter_art_ready(_success: bool) -> void:
	if not is_instance_valid(_chapter_preview): return
	_chapter_preview.artwork = _selected_chapter_art()
	_chapter_preview.queue_redraw()

func _chapter_id(number: int) -> String:
	return "mod_%02d_ch_%02d" % [_module_index + 1, number]

func _selected_chapter_art() -> Texture2D:
	return chapter_art(_module_index, _selected)

static func chapter_title(module_index: int, index: int) -> String:
	match module_index:
		1: return MODULE_TWO_TITLES[index]
		2: return MODULE_THREE_TITLES[index]
		3: return MODULE_FOUR_TITLES[index]
		4: return MODULE_FIVE_TITLES[index]
		_: return ["The Survey", "The Advisor Email", "The Payout", "The Prize", "Confrontation"][index]

static func chapter_art(module_index: int, index: int) -> Texture2D:
	if module_index == 4:
		var definition: GDScript = PlayerManager.story_definition("mod_%02d_ch_%02d" % [module_index + 1, index + 1])
		if definition != null and definition.get("BACKGROUND_ASSET") is String:
			return AssetManager.get_texture(str(definition.get("BACKGROUND_ASSET")))
		return AssetManager.get_texture("module5_mystery_title_v1")
	if module_index == 3: return AssetManager.get_texture("story_bg_mod4_faculty_workroom_v1" if index == 0 else "story_bg_mod4_admin_reception_v1" if index == 1 else "story_bg_mod4_consultation_room_v1" if index == 2 else "story_bg_mod4_records_office_v1" if index == 3 else "story_bg_mod4_briefing_room_v1")
	if module_index == 2:
		var artwork: PackedStringArray = ["story_bg_mod3_briefing_classroom_v1", "story_bg_mod3_library_research_v1", "story_bg_mod3_rain_courtyard_v1", "story_bg_mod3_quiet_study_room_v1", "module3_mystery_title_v1"]
		return AssetManager.get_texture(artwork[clampi(index, 0, artwork.size() - 1)])
	if module_index == 1:
		var cover: Texture2D = AssetManager.get_texture("module2_chapter_%02d_cover_v1" % (index + 1))
		if cover != null: return cover
		return AssetManager.get_texture("story_bg_club_corridor_afternoon" if index == 2 else "story_bg_event_room_day")
	var covers: PackedStringArray = ["story_bg_john_desk_night", "story_chapter2_cover", "story_chapter3_cover", "story_chapter4_cover", "opening_collector_meeting_v2"]
	return AssetManager.get_texture(covers[clampi(index, 0, covers.size()-1)])

func _select_chapter(index: int) -> void:
	if _briefing_tween != null: _briefing_tween.kill()
	_selected = clampi(index, 0, 4)
	_build_chapters()
	_rows[_selected].grab_focus()
	_scroll_to_chapter.call_deferred()
	_detail.modulate.a = 1.0
	if not SettingsService.reduced_motion:
		_detail.modulate.a = 0.65
		_briefing_tween = create_tween()
		_briefing_tween.tween_property(_detail, "modulate:a", 1.0, 0.2)

func _scroll_to_chapter() -> void:
	# A resize or progress refresh can replace cards before the deferred layout.
	if _active and _selected < _rows.size():
		(_stage_list.get_parent() as ScrollContainer).ensure_control_visible(_rows[_selected])
