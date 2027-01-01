class_name LessonPlayerScreen
extends BaseScreen
## Read > check understanding > safely perform the response. Saves only after both checks.
const UI = preload("res://src/ui/screens/intel/study_ui.gd")
const Study = preload("res://src/ui/screens/intel/lesson_study_content.gd")
const Inbox: GDScript = preload("res://src/ui/screens/intel/lesson_inbox.gd")
const Desktop = preload("res://src/ui/screens/intel/lesson_desktop_sim.gd")
const Feedback = preload("res://src/ui/screens/intel/study_feedback.gd")
const Web = preload("res://src/ui/screens/intel/lesson_web.gd")
const Opening: GDScript = preload("res://src/ui/screens/intel/lesson_opening.gd")
var _opening: SafeAreaContainer
const PostQuiz = preload("res://src/ui/screens/intel/lesson_post_quiz.gd")
const Remediation: GDScript = preload("res://src/gameplay/decision/stage_remediation.gd")
var _remediation_stage: int = 0
var _review_step: String = "read"
var _review_question: int = 0
var _review_choice: int = -1
var _review_feedback: bool = false
var account: Object
var _activity_owner: String = ""
var _activity_signed: bool = false
var _session_expired: bool = false
var _web: Control
var _post_quiz: Control
var _post_active: bool = false
const COMPLETE_FILL := Color("193a2b")
const COMPLETE_INK := Color("a3e6b0")

enum Phase { DEFINITION, QUIZ, SIMULATION, COMPLETE }
var _module_id := ""
var _lesson_index := 0
var _lessons: Array[Dictionary] = []
var _review_mode := false
var _busy := false
var _phase: Phase = Phase.DEFINITION
var _quiz_passed := false
var _quiz_items: Array[Dictionary] = []
var _quiz_index: int = 0
var _quiz_score: int = 0
var _quiz_resolved: bool = false
var _quiz_finished: bool = false
var _quiz_last_correct: bool = false
var _quiz_answers: Array[bool] = []
var _mini_session: Dictionary = {}
var _simulation_passed := false
var _picks: Array[int] = []
var _data: Dictionary = {}
var _content: VBoxContainer
var _phase_label: Label
var _progress_label: Label
var _status_label: Label
var _submit_button: Button
var _review_lesson_button: Button
var _reviewing_failed_quiz: bool = false
var _close_button: Button
var _quiz_buttons: Array[Button] = []
var _simulation: Control
var _tutorial_overlay: TutorialOverlay
var _panes: HBoxContainer
var _pending_entry: Dictionary = {}
var _answer_effect: Control
var _workspace: PanelContainer
var _start_button: Button
var _page_back: Button
var _reading_page := 0
var _inbox: HBoxContainer
var _case_progress: Dictionary = {}
var _notes_button: Button
var _notes_open: bool = false
var _quiz_notes: bool = false
var _teaching_slide: int = 0
var _read_passed := false
var _in_lesson := false
var _reading_progress: ProgressBar
var _header_title: Label
var _status_scroll: ScrollContainer
var _reading_blocks: Array[RichTextLabel] = []
var _context_popup: ColorRect
var _context_card: PanelContainer
var _reading_block: int = 0
var _reading_cursor: float = 0.0
var _reading_pause: float = 0.0
var _revealing: bool = false
var _reveal_button: Button
var _walkthrough: VideoStreamPlayer
const WALKTHROUGH_URL: String = "https://res.cloudinary.com/nfd5bhkz/raw/upload/v1794226798/M01_L01_Fake_School_Email.ogv"
const WALKTHROUGH_CACHE: String = "user://M01_L01_Fake_School_Email_v1794226798.ogv"
const WALKTHROUGH_SHA256: String = "a6f593e348a5465ab970f8418ef25bc8ed7801bbaad9804dbee9a09b579c1650"
var _video_autoplay_pending: bool = false
var _video_toggle: Button
var _video_replay: Button
var _video_caption: Label
var _video_badge: Label
var _badge_tween: Tween
var _seek: HSlider
var _clock: Label
var _scrubbing: bool = false
signal lesson_celebrated

func _ready() -> void:
	_activity_owner = AuthService.participant_code()
	_activity_signed = AuthService.is_signed_in()
	AuthService.session_changed.connect(_session_changed)
	if account == null:
		account = PlayerManager
	var shell := UI.shell(self, "LEARNING PATH", func() -> void: Router.request_back())
	_close_button = shell.back
	_header_title = shell.title
	var layout: VBoxContainer = shell.layout
	_progress_label = UI.label("", 24, UI.TEAL)
	layout.add_child(_progress_label)
	_panes = HBoxContainer.new()
	_panes.name = "StudyPanels"
	_panes.add_theme_constant_override("separation", 24)
	_panes.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(_panes)
	_web = Web.new()
	_web.name = "LessonWeb"
	_panes.add_child(_web)
	_web.step_selected.connect(_open_step)
	_web.checkpoint_requested.connect(_open_post_quiz)
	# Kept as an explicit keyboard/tutorial shortcut; the nodes are primary.
	_start_button = UI.button("START LESSON", _open_lesson, true)
	layout.add_child(_start_button)
	_workspace = UI.panel(layout, Color("101e28"))
	_workspace.name = "LessonWorkspace"
	_workspace.size_flags_vertical = SIZE_EXPAND_FILL
	_workspace.hide()
	var right_column := UI.column(_workspace, 12)
	_phase_label = UI.label("", 23, UI.TEAL)
	right_column.add_child(_phase_label)
	_reading_progress = ProgressBar.new()
	_reading_progress.custom_minimum_size.y = 6
	_reading_progress.show_percentage = false
	_reading_progress.max_value = 3
	_reading_progress.add_theme_stylebox_override("background", UI.box(Color("#173058"), Color("#44617A"), 0))
	_reading_progress.add_theme_stylebox_override("fill", UI.box(UI.TEAL, UI.TEAL, 0))
	right_column.add_child(_reading_progress)
	_content = UI.scroll_column(right_column)
	_status_scroll = ScrollContainer.new()
	_status_scroll.name = "AnswerExplanation"
	_status_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_status_scroll.custom_minimum_size.y = 88
	right_column.add_child(_status_scroll)
	_status_label = UI.label("", 22, UI.GOLD)
	_status_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_status_scroll.add_child(_status_label)
	_status_scroll.hide()
	_review_lesson_button = UI.button("REVIEW LESSON", _review_failed_lesson)
	_review_lesson_button.name = "ReviewFailedLesson"
	_review_lesson_button.hide()
	right_column.add_child(_review_lesson_button)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	right_column.add_child(actions)
	_page_back = UI.button("PREVIOUS", _previous_page)
	_page_back.custom_minimum_size.x = 190
	actions.add_child(_page_back)
	_notes_button = UI.button("NOTES",_toggle_notes)
	_notes_button.name = "LessonNotes"
	_notes_button.hide()
	_notes_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	_header_title.get_parent().add_child(_notes_button)
	_reveal_button = UI.button("SHOW ALL", _finish_reading_reveal)
	_reveal_button.tooltip_text = "Reveal the text immediately. Text speed can also be set to Instant in Settings."
	actions.add_child(_reveal_button)
	_reveal_button.hide()
	_video_toggle = UI.button("Play", _toggle_walkthrough)
	_video_toggle.autowrap_mode = TextServer.AUTOWRAP_OFF
	actions.add_child(_video_toggle)
	_video_toggle.hide()
	_video_replay = UI.button("Replay", _play_walkthrough)
	_video_replay.autowrap_mode = TextServer.AUTOWRAP_OFF
	actions.add_child(_video_replay)
	_video_replay.hide()
	_submit_button = UI.button("START MINI QUIZ  >", _on_continue, true)
	_submit_button.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(_submit_button)
	_answer_effect = Feedback.mount(_workspace)
	get_viewport().size_changed.connect(_fit_readability)

func _owner_valid() -> bool:
	return not _session_expired and AuthService.participant_code() == _activity_owner and AuthService.is_signed_in() == _activity_signed

func _session_changed(_signed_in: bool) -> void:
	if _owner_valid(): return
	_close_opening(false)
	_close_context_clue()
	_session_expired = true
	if is_instance_valid(_inbox): _inbox.hide()
	AudioManager.set_lesson_simulation(self,false)
	if is_instance_valid(_simulation): _simulation.set_activity_paused(true)
	_pause_walkthrough()
	_pending_entry.clear()
	_submit_button.disabled = true
	_start_button.disabled = true
	_status_label.text = "Account changed. Reopen this lesson to continue."

func on_enter(args: Dictionary) -> void:
	if not _owner_valid():
		Router.request_back()
		return
	_pending_entry = {}
	_remediation_stage = 0
	if bool(args.get("practice",false)):
		if Router.is_tutorial: return
		_post_active = true
		_in_lesson = true
		_panes.hide()
		_start_button.hide()
		_workspace.hide()
		_progress_label.hide()
		_header_title.text = "RECOMMENDED PRACTICE"
		_post_quiz = PostQuiz.new()
		_post_quiz.account = account
		(_workspace.get_parent() as Control).add_child(_post_quiz)
		_post_quiz.return_requested.connect(func() -> void: Router.request_back())
		_post_quiz.setup_practice(str(args.get("practice_module", "")))
		return
	var module_id := str(args.get("module_id", "mod_01"))
	if args.has("remediation_stage"):
		_enter_remediation(module_id, int(args.remediation_stage))
		return
	var tutorial := Router.is_tutorial and (Router.tutorial_beat == &"lesson" or bool(args.get("tutorial", false)))
	if tutorial:
		module_id = "mod_01"
	var completed: bool = account.get_lesson_progress(module_id) >= LessonCatalog.lesson_count(module_id)
	if not tutorial:
		var ids := LessonCatalog.module_ids()
		var module_index := ids.find(module_id)
		if module_index < 0:
			Router.request_back()
			return
		if not account.can_access_lesson_module(module_id):
			Router.request_back()
			return
		if not completed and not AuthService.has_module_pretest(module_id) and not AuthService.has_demo_access():
			_pending_entry = args.duplicate()
			_pending_entry["module_id"] = module_id
			Router.push(&"pretest", {"module_id": module_id})
			return
	_load_module(module_id, bool(args.get("review", false)) and completed, tutorial)
	if not tutorial and args.has("lesson_index") and account.can_access_lesson(module_id, int(args.lesson_index)):
		_select_topic(int(args.lesson_index))
	if tutorial:
		_begin_tutorial_coach()
	elif bool(args.get("post_quiz", false)):
		_open_post_quiz()
	elif (args.get("module_opening",false) and not args.get("review",false)
			and account.get_lesson_progress(module_id) == 0 and not account.module_academically_cleared(module_id)):
		_opening = SafeAreaContainer.new()
		_opening.name = "ModuleOpening"
		_opening.extra_margin = 16
		_opening.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(_opening)
		var intro: Opening = Opening.new()
		intro.module = LessonCatalog.module_by_id(module_id)
		intro.finished.connect(_close_opening,CONNECT_ONE_SHOT)
		_opening.add_child(intro)
	else:
		_web.reveal_web()

func _close_opening(reveal: bool = true) -> void:
	if not is_instance_valid(_opening): return
	_opening.hide()
	_opening.queue_free()
	_opening = null
	if reveal and _owner_valid(): _web.reveal_web()

func on_resume() -> void:
	if not _owner_valid():
		Router.request_back()
		return
	if is_instance_valid(_simulation): _simulation.set_activity_paused(false)
	_sync_lesson_music()
	if not _pending_entry.is_empty():
		var args := _pending_entry.duplicate()
		_pending_entry = {}
		if AuthService.has_module_pretest(str(args.get("module_id", "mod_01"))):
			on_enter(args)
		else:
			Router.request_back()

func _load_module(module_id: String, review: bool = false, tutorial: bool = false) -> void:
	_module_id = module_id
	_review_mode = review
	_lessons = LessonCatalog.lessons_for(module_id)
	if _lessons.is_empty():
		_status_label.text = "No lessons are available for this module."
		_submit_button.disabled = true
		return
	_lesson_index = 0 if review or tutorial else account.next_lesson_index(module_id)
	_close_button.visible = not tutorial
	_start_lesson()

func _start_lesson() -> void:
	_notes_open = false
	_quiz_notes = false
	_case_progress = {"step":0,"opened":false,"marked":false,"reverse":false,"miss":-1,"done":false}
	_reviewing_failed_quiz = false
	_busy = false
	_quiz_passed = false
	_simulation_passed = false
	_picks.clear()
	_read_passed = false
	_reading_page = 0
	_teaching_slide = 0
	_data = Study.build(_module_id, _lesson_index)
	_reset_mini_quiz()
	_refresh_topic_info()
	_set_phase(Phase.DEFINITION)
	_show_roadmap()
	_scroll_to_selected.call_deferred()

func _scroll_to_selected() -> void:
	_web.focus_current()

func _refresh_topic_info() -> void:
	var module: Dictionary = LessonCatalog.module_by_id(_module_id)
	_progress_label.text = "%s / LESSON %02d OF %02d" % [str(module.get("title", "")).to_upper(), _lesson_index + 1, _lessons.size()]

func _refresh_roadmap() -> void:
	var progress: int = account.get_lesson_progress(_module_id)
	var checks: Array[bool] = [_read_passed, _quiz_passed, _simulation_passed]
	_web.configure(_module_id, _lessons, progress, _lesson_index, checks, Router.is_tutorial, account.has_lesson_post_quiz(_module_id), account)
	_start_button.text = "CONTINUE LESSON" if _read_passed or _reading_page > 0 else ("REVIEW LESSON" if account.lesson_completed(_module_id, _lesson_index) else "START LESSON")
	_fit_readability.call_deferred()

func _show_roadmap() -> void:
	_notes_button.hide()
	_close_context_clue()
	AudioManager.set_lesson_simulation(self,false)
	_finish_reading_reveal()
	_post_active = false
	if is_instance_valid(_post_quiz):
		_post_quiz.get_parent().remove_child(_post_quiz)
		_post_quiz.queue_free()
		_post_quiz = null
	_start_button.visible = Router.is_tutorial
	_in_lesson = false
	_workspace.hide()
	_panes.show()
	_header_title.text = "THE SUSPICIOUS INBOX" if _module_id == "mod_01" else "LEARNING PATH"
	_close_button.text = "BACK"
	_answer_effect.reset()
	_refresh_roadmap()

func _open_lesson() -> void:
	_notes_button.visible = _module_id == "mod_01" and _phase == Phase.DEFINITION and _reading_page != 2
	_start_button.hide()
	_in_lesson = true
	_panes.hide()
	_workspace.show()
	_sync_lesson_music()
	_header_title.text = str(_data.title).to_upper()
	if _module_id == "mod_01":
		_header_title.text = "%02d  /  %s" % [_lesson_index+1,str(Study.INBOX[_lesson_index].title).to_upper()]
	_close_button.text = "BACK"
	if _phase == Phase.DEFINITION:
		_start_reading_reveal()
	_fit_readability.call_deferred()

func _open_step(index: int, step: int) -> void:
	if _remediation_stage > 0:
		return
	if index < 0 or index >= _lessons.size() or step < 0 or step > 2:
		return
	if (not Router.is_tutorial and not account.can_access_lesson(_module_id, index)) or (Router.is_tutorial and index != 0):
		return
	if index != _lesson_index:
		_select_topic(index)
	if index != _lesson_index:
		return
	var completed: bool = account.lesson_completed(_module_id, index)
	if completed:
		_read_passed = true
		_quiz_passed = step == 2
	if step == 1 and not _read_passed or step == 2 and not _quiz_passed:
		return
	_notes_open = false
	_quiz_notes = false
	if step == 0:
		_reading_page = 0
		_teaching_slide = 0
	_set_phase([Phase.DEFINITION, Phase.QUIZ, Phase.SIMULATION][step])
	_open_lesson()

func can_go_back() -> bool:
	if is_instance_valid(_opening):
		_close_opening()
		return false
	if is_instance_valid(_context_popup):
		_close_context_clue()
		return false
	if _in_lesson and _notes_open and _phase == Phase.DEFINITION:
		_toggle_notes()
		return false
	if is_instance_valid(_post_quiz) and _post_quiz.practice: return true
	if _remediation_stage > 0:
		return true
	if _post_active:
		_show_roadmap()
		_set_phase(_phase)
		return false
	if _in_lesson:
		_show_roadmap()
		return false
	return true

func _previous_page() -> void:
	if _module_id == "mod_01" and _reading_page == 2 and not _notes_open:
		_reading_page = 0
		_set_phase(Phase.DEFINITION)
		return
	if _is_teaching_slides() and _teaching_slide > 0:
		_teaching_slide -= 1
		_set_phase(Phase.DEFINITION)
		return
	if _phase == Phase.DEFINITION and _reading_page > 0:
		_reading_page -= 1
		if _is_teaching_slides():
			_teaching_slide = _teaching_slides().size() - 1
		_set_phase(Phase.DEFINITION)

func _fit_readability() -> void:
	if _post_active:
		UI.fit_touch(_close_button.get_parent())
		return
	# A desktop has independently scrolling windows and pinned transfer controls;
	# do not nest those windows inside the ordinary scrolling reading page.
	var desktop_active: bool = _in_lesson and _phase == Phase.SIMULATION
	var video_active: bool = _in_lesson and is_instance_valid(_walkthrough)
	var inbox_active: bool = is_instance_valid(_inbox)
	var fill_content: bool = desktop_active or video_active or inbox_active
	if inbox_active: _inbox.refresh_layout()
	var slides_active: bool = _is_teaching_slides()
	var intro_active: bool = slides_active and _teaching_slide == 0
	_progress_label.visible = _in_lesson and not fill_content and not slides_active and _phase != Phase.QUIZ
	_phase_label.visible = not fill_content
	_submit_button.visible = _case_progress.done if inbox_active else (not desktop_active or _simulation_passed)
	_content.size_flags_vertical = SIZE_EXPAND_FILL if fill_content or intro_active else SIZE_FILL
	_content.alignment = BoxContainer.ALIGNMENT_CENTER if intro_active else BoxContainer.ALIGNMENT_BEGIN
	(_content.get_parent() as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if fill_content or slides_active else ScrollContainer.SCROLL_MODE_AUTO
	if desktop_active and is_instance_valid(_simulation):
		_simulation.size_flags_vertical = SIZE_EXPAND_FILL
	# Godot stretches the logical canvas on phones. Keep text and taps usable
	# in physical pixels; overflowing content scrolls instead of shrinking.
	var physical_scale := minf(float(get_window().size.x) / get_viewport_rect().size.x, float(get_window().size.y) / get_viewport_rect().size.y)
	physical_scale = maxf(0.5, physical_scale)
	for control in find_children("*", "Control", true, false):
		if _web.is_ancestor_of(control) or (inbox_active and _inbox.is_ancestor_of(control)):
			continue
		if control is RichTextLabel:
			if not control.has_meta("lesson_font_size"):
				control.set_meta("lesson_font_size", control.get_theme_font_size("normal_font_size"))
			control.add_theme_font_size_override("normal_font_size", maxi(int(control.get_meta("lesson_font_size")), ceili(16.0 / physical_scale)))
		if control is Label or control is Button or control is LineEdit:
			if not control.has_meta("lesson_font_size"):
				control.set_meta("lesson_font_size", control.get_theme_font_size("font_size"))
			var base_size := int(control.get_meta("lesson_font_size"))
			control.add_theme_font_size_override("font_size", maxi(base_size, ceili(16.0 / physical_scale)))
		if control is Button:
			if not control.has_meta("lesson_minimum"):
				control.set_meta("lesson_minimum", control.custom_minimum_size)
			var minimum: Vector2 = control.get_meta("lesson_minimum")
			control.custom_minimum_size = Vector2(minimum.x, maxf(minimum.y, ceilf(48.0 / physical_scale)))
	# These short navigation labels should never split in the middle of a word.
	for button in [_close_button, _page_back]:
		button.custom_minimum_size.x = button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x + 28
	if is_instance_valid(_context_card):
		_context_card.size = Vector2(minf(760.0, size.x - 48.0), minf(300.0, size.y - 48.0))
		_context_card.position = (size - _context_card.size) * 0.5

func _select_topic(index: int) -> void:
	if index < 0 or index >= _lessons.size() or _busy:
		return
	if index == _lesson_index:
		return
	if not Router.is_tutorial and not account.can_access_lesson(_module_id, index):
		return
	if Router.is_tutorial and index != 0:
		return
	_lesson_index = index
	_start_lesson()

func _set_phase(phase: Phase) -> void:
	if phase == Phase.QUIZ and not _read_passed:
		return
	if phase == Phase.SIMULATION and not _quiz_passed:
		return
	if phase == Phase.COMPLETE and (not _quiz_passed or not _simulation_passed):
		return
	_phase = phase
	_close_context_clue()
	_sync_lesson_music()
	_finish_reading_reveal()
	_reading_blocks.clear()
	_answer_effect.reset()
	_clear_walkthrough()
	_inbox = null
	_notes_button.visible = _in_lesson and _module_id == "mod_01" and _phase == Phase.DEFINITION and _reading_page != 2 and _remediation_stage == 0
	_notes_button.text = ("QUIZ" if _quiz_notes else "INBOX") if _notes_open else "NOTES"
	UI.clear(_content)
	_quiz_buttons.clear()
	_simulation = null
	_status_label.text = ""
	_status_scroll.hide()
	_status_scroll.scroll_vertical = 0
	_status_label.add_theme_color_override("font_color", UI.GOLD)
	_submit_button.disabled = false
	_submit_button.show()
	_review_lesson_button.visible = _phase == Phase.QUIZ and _quiz_finished and not _quiz_passed
	(_content.get_parent() as ScrollContainer).scroll_vertical = 0
	_phase_label.text = ["LEARN / %d OF 3" % (_reading_page + 1), "CHECK YOUR UNDERSTANDING", "PUT IT INTO PRACTICE", "TOPIC COMPLETE"][_phase]
	_phase_label.visible = _phase != Phase.SIMULATION
	_page_back.visible = _phase == Phase.DEFINITION and (_reading_page > 0 or (_is_teaching_slides() and _teaching_slide > 0))
	_reading_progress.visible = _phase in [Phase.DEFINITION, Phase.QUIZ]
	_reading_progress.max_value = 3
	_reading_progress.value = _reading_page + 1
	_reading_progress.accessibility_name = "Lesson reading progress"
	match _phase:
		Phase.DEFINITION:
			_submit_button.text = ("RETURN TO QUIZ RESULT" if _reviewing_failed_quiz else "START MINI QUIZ  >") if _reading_page == 2 else "CONTINUE  >"
			if _module_id == "mod_01" and _remediation_stage == 0 and not _notes_open and _reading_page == 0:
				_reading_progress.hide()
				_inbox = Inbox.new()
				_inbox.name = "SchoolInbox"
				_content.add_child(_inbox)
				_inbox.changed.connect(_inbox_changed)
				_inbox.setup(_lesson_index,_case_progress)
			else:
				_build_reading_page()
			if _notes_open and _reading_page == 1:
				_phase_label.text = "NOTES   /   EXAMPLE"
				_submit_button.text = "CONTINUE  >" if _quiz_notes else "RETURN TO INBOX"
			elif _quiz_notes and _reading_page == 2:
				_submit_button.text = "RETURN TO QUIZ RESULT" if _reviewing_failed_quiz else "RETURN TO QUIZ"
			elif _is_teaching_slides():
				var slide_count: int = _teaching_slides().size()
				_phase_label.text = "NOTES   /   %d OF %d" % [_teaching_slide + 1, slide_count]
				_reading_progress.max_value = slide_count
				_reading_progress.value = _teaching_slide + 1
				_reading_progress.accessibility_name = "Teaching slide progress"
				_submit_button.text = "NEXT" if _teaching_slide < slide_count - 1 else "SEE IT IN CONTEXT"
		Phase.QUIZ:
			_build_mini_quiz()
		Phase.SIMULATION:
			_simulation = Desktop.new()
			_content.add_child(_simulation)
			_simulation.content_changed.connect(_fit_readability)
			_simulation.setup(_data)
			_simulation.passed.connect(_on_simulation_passed)
			_submit_button.text = "COMPLETE THE SIMULATION"
			_submit_button.disabled = true
			_submit_button.hide()
		Phase.COMPLETE:
			_content.add_child(UI.label("SAFE RESPONSE CONFIRMED", 23, UI.TEAL, true))
			_content.add_child(UI.label(str(_data.summary), 28))
			var handoff: String = Study.INBOX[_lesson_index].next if _module_id == "mod_01" else "You identified the threat and handled the request in a safe training environment."
			_content.add_child(UI.label(handoff, 26, UI.MUTED))
			_submit_button.text = "FINISH TOPIC  >"
	if _phase == Phase.QUIZ and not _quiz_finished:
		_content.add_child(UI.button("Review lesson", func() -> void:
			_reading_page = 0
			_teaching_slide = 0
			_notes_open = _module_id == "mod_01"
			_quiz_notes = _notes_open
			_set_phase(Phase.DEFINITION)
		))
	_fit_readability.call_deferred()
	if _phase == Phase.DEFINITION and _in_lesson:
		_start_reading_reveal()

func _sync_lesson_music() -> void:
	AudioManager.set_lesson_simulation(self,_owner_valid() and _in_lesson and not _post_active and _phase == Phase.SIMULATION)

func _review_failed_lesson() -> void:
	if not _owner_valid() or _busy or _phase != Phase.QUIZ or not _quiz_finished or _quiz_passed: return
	_reviewing_failed_quiz = true
	_notes_open = _module_id == "mod_01"
	_quiz_notes = _notes_open
	_reading_page = 0
	_teaching_slide = 0
	_set_phase(Phase.DEFINITION)

func _toggle_notes() -> void:
	if not _owner_valid() or _phase != Phase.DEFINITION or _module_id != "mod_01": return
	_notes_open = not _notes_open
	if _quiz_notes:
		_quiz_notes = false
		_reading_page = 0
		_reviewing_failed_quiz = false
		_set_phase(Phase.QUIZ)
		return
	_reading_page = 0
	_teaching_slide = 0
	_set_phase(Phase.DEFINITION)

func _inbox_changed() -> void:
	_submit_button.disabled = not _case_progress.done
	_submit_button.visible = _case_progress.done
	var last: int = Study.INBOX[_lesson_index].mail.size()-1
	if _case_progress.step < last:
		_submit_button.text = "TRY A NEW CASE  >" if _case_progress.step+1 == last else "NEXT MESSAGE  >"
	elif _lesson_index == 0:
		_submit_button.text = "VIEW WALKTHROUGH  >"
	else:
		_submit_button.text = "RETURN TO QUIZ RESULT" if _reviewing_failed_quiz else "START MINI QUIZ  >"

func _is_teaching_slides() -> bool:
	return _notes_open and _remediation_stage == 0 and _module_id == "mod_01" and _phase == Phase.DEFINITION and _reading_page == 0

func _teaching_slides() -> Array[Dictionary]:
	var slides: Array[Dictionary] = [
		{"title": "YOUR GOAL", "text": str(_data.get("objective", _data.term))},
		{"title": str(_data.term), "text": str(_data.definition)},
	]
	for point: Array in _data.get("teaching_points", []):
		slides.append({"title": str(point[0]), "text": str(point[1])})
	slides.append({"title": "KEEP THIS IN MIND", "text": str(_data.rule)})
	return slides

func _build_reading_page() -> void:
	if _is_teaching_slides():
		var slides: Array[Dictionary] = _teaching_slides()
		_teaching_slide = clampi(_teaching_slide, 0, slides.size() - 1)
		var slide: Dictionary = slides[_teaching_slide]
		var heading: Label = UI.label(str(slide.title), 30, UI.TEAL)
		_content.add_child(heading)
		if _teaching_slide == 0:
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_reading_text(_content, "[center]" + _escape_reading(str(slide.text)) + "[/center]", 34, true)
		else:
			_reading_text(_content, str(slide.text), 30)
		return
	match _reading_page:
		0:
			_content.add_child(UI.label("Meet the idea", 26, UI.TEAL))
			_content.add_child(UI.label(str(_data.term), 34))
			if _data.has("objective"):
				_reading_text(_content, "Learn to: " + str(_data.objective), 26)
			_reading_text(_content, str(_data.definition), 30)
			for point: Array in _data.get("teaching_points", []):
				_content.add_child(UI.label(str(point[0]), 26, UI.TEAL))
				_reading_text(_content, str(point[1]), 28)
			var card := UI.panel(_content, Color("18333a"))
			var body := UI.column(card, 12)
			body.add_child(UI.label("KEEP THIS IN MIND", 16, UI.GOLD, true))
			_reading_text(body, str(_data.rule), 28)
		1:
			_content.add_child(UI.label("See it in context", 30))
			# An accessible, code-native illustration of the actual authored case.
			# It scales with text and never opens a real message, URL or device.
			var example := UI.panel(_content, Color("1b343e"))
			example.name = "VisualExample"
			var body := UI.column(example, 16)
			var heading := HBoxContainer.new()
			heading.add_theme_constant_override("separation", 16)
			body.add_child(heading)
			var icon := IntelPixelIcon.new()
			icon.kind = {"Mail": IntelPixelIcon.Kind.ENVELOPE, "Messages": IntelPixelIcon.Kind.PHONE, "Calls": IntelPixelIcon.Kind.PHONE, "Service Desk": IntelPixelIcon.Kind.BADGE}.get(str(_data.domain.app), IntelPixelIcon.Kind.BOOKS)
			icon.ink_override = UI.TEAL
			icon.custom_minimum_size = Vector2(56, 56)
			icon.mouse_filter = MOUSE_FILTER_IGNORE
			heading.add_child(icon)
			var app := UI.label(str(_data.domain.app).to_upper() + " / TRAINING EXAMPLE", 24, UI.TEAL)
			app.size_flags_horizontal = SIZE_EXPAND_FILL
			heading.add_child(app)
			body.add_child(HSeparator.new())
			var clues: Array[Dictionary] = Study.context_clues(_module_id, _lesson_index)
			body.add_child(UI.label("Tap the underlined words to inspect a clue.", 24, UI.GOLD))
			var marked: String = _escape_reading(str(_data.scenario))
			for index: int in clues.size():
				var quote: String = _escape_reading(str(clues[index].quote))
				marked = marked.replace(quote, "[url=clue:%d][bgcolor=#234947][color=#8FF0E6][u]%s[/u][/color][/bgcolor][/url]" % [index, quote])
			_reading_text(body, marked, 28, true)
		2:
			if _module_id == "mod_01" and _lesson_index == 0:
				_build_walkthrough()
				return
			_content.add_child(UI.label("Connect the clues", 30))
			_reading_text(_content, str(_data.takeaway), 28)
			var card := UI.panel(_content, Color("18333a"))
			var body := UI.column(card)
			body.add_child(UI.label("YOUR SAFE RESPONSE", 16, UI.TEAL, true))
			_reading_text(body, str(_data.rule), 28)
			_content.add_child(UI.label("Ready for five quick checks? Finish all five and score at least 3/5 to unlock your simulation. Read each explanation before moving on.", 26, UI.MUTED))

func _build_walkthrough() -> void:
	var frame: AspectRatioContainer = AspectRatioContainer.new()
	frame.ratio = 960.0 / 448.0
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	_content.add_child(frame)
	_walkthrough = VideoStreamPlayer.new()
	_walkthrough.bus = &"SFX"
	_walkthrough.expand = true
	_walkthrough.accessibility_name = "Phishing email walkthrough. Compare the sender with the school directory, leave the sign-in link alone, and report the message through the school portal."
	frame.add_child(_walkthrough)
	_video_caption = UI.label("Inspect a school email  /  38 seconds", 32, UI.TEAL)
	_video_caption.add_theme_stylebox_override("normal", UI.box(UI.BG, UI.PANEL))
	_video_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_video_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_walkthrough.add_child(_video_caption)
	_video_caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	_walkthrough.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_video_badge = UI.label("", 28)
	_video_badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	_video_badge.add_theme_stylebox_override("normal", UI.journal_box(UI.PANEL, UI.TEAL, 12))
	center.add_child(_video_badge)
	_video_badge.hide()
	var timeline: HBoxContainer = HBoxContainer.new()
	timeline.add_theme_constant_override("separation", 16)
	timeline.size_flags_horizontal = SIZE_EXPAND_FILL
	timeline.size_flags_stretch_ratio = 2.5
	var actions: Node = _submit_button.get_parent()
	actions.add_child(timeline)
	actions.move_child(timeline, _submit_button.get_index())
	_seek = HSlider.new()
	_seek.accessibility_name = "Video playback position"
	_seek.size_flags_horizontal = SIZE_EXPAND_FILL
	_seek.custom_minimum_size.y = ceilf(44.0 / maxf(0.25, get_viewport().get_final_transform().get_scale().y))
	_seek.step = 0.1
	_seek.editable = false
	_seek.scrollable = false
	var rail: StyleBoxFlat = UI.box(Color("#173058"), Color("#44617A"), 3)
	rail.shadow_size = 0
	_seek.add_theme_stylebox_override("slider", rail)
	var fill: StyleBoxFlat = UI.box(UI.TEAL, UI.TEAL, 3)
	fill.shadow_size = 0
	_seek.add_theme_stylebox_override("grabber_area", fill)
	_seek.add_theme_stylebox_override("grabber_area_highlight", fill)
	var handle: GradientTexture2D = GradientTexture2D.new()
	handle.width = 20
	handle.height = 26
	handle.gradient = Gradient.new()
	handle.gradient.colors = PackedColorArray([UI.TEXT, UI.TEAL])
	_seek.add_theme_icon_override("grabber", handle)
	_seek.add_theme_icon_override("grabber_highlight", handle)
	timeline.add_child(_seek)
	_clock = UI.label("0:00 / –:––", 24, UI.TEXT)
	_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	timeline.add_child(_clock)
	_seek.drag_started.connect(func() -> void: _scrubbing = true)
	_seek.value_changed.connect(_update_video_clock)
	_seek.drag_ended.connect(_finish_seek)
	_walkthrough.finished.connect(_walkthrough_finished)
	_walkthrough.visibility_changed.connect(_walkthrough_visibility_changed)
	_reading_progress.hide()
	_video_toggle.text = "Play"
	_video_toggle.show()
	_video_replay.show()
	_video_autoplay_pending = _in_lesson and not SettingsService.reduced_motion
	_load_walkthrough()

func _load_walkthrough() -> void:
	if FileAccess.file_exists(WALKTHROUGH_CACHE) and FileAccess.get_sha256(WALKTHROUGH_CACHE) == WALKTHROUGH_SHA256:
		_walkthrough_ready()
		return
	_video_toggle.disabled = true
	_video_replay.disabled = true
	_video_caption.text = "Loading walkthrough…"
	var request: HTTPRequest = HTTPRequest.new()
	request.timeout = 30.0
	request.body_size_limit = 4 * 1024 * 1024
	_walkthrough.add_child(request)
	request.request_completed.connect(_walkthrough_received.bind(request), CONNECT_ONE_SHOT)
	if request.request(WALKTHROUGH_URL) != OK:
		request.queue_free()
		_walkthrough_unavailable()

func _walkthrough_received(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray, request: HTTPRequest) -> void:
	request.queue_free()
	if request.get_parent() != _walkthrough or not _owner_valid():
		return
	var cached: bool = false
	if result == HTTPRequest.RESULT_SUCCESS and status == 200:
		var temp_path: String = WALKTHROUGH_CACHE + ".%d.part" % request.get_instance_id()
		var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
		if file != null:
			file.store_buffer(body)
			file.close()
			if FileAccess.get_sha256(temp_path) == WALKTHROUGH_SHA256:
				cached = DirAccess.rename_absolute(temp_path, WALKTHROUGH_CACHE) == OK
			if FileAccess.file_exists(temp_path):
				DirAccess.remove_absolute(temp_path)
	if cached:
		_walkthrough_ready()
	else:
		_walkthrough_unavailable()

func _walkthrough_ready() -> void:
	var stream: VideoStreamTheora = VideoStreamTheora.new()
	stream.file = WALKTHROUGH_CACHE
	_walkthrough.stream = stream
	_seek.max_value = _walkthrough.get_stream_length()
	_seek.editable = _seek.max_value > 0.0
	_update_video_clock(0.0)
	_video_toggle.disabled = false
	_video_replay.disabled = false
	_video_toggle.text = "Play"
	_video_caption.text = "Inspect a school email  /  38 seconds"
	if _video_autoplay_pending and _walkthrough.is_visible_in_tree():
		_play_walkthrough()
	_video_autoplay_pending = false

func _walkthrough_unavailable() -> void:
	_video_caption.text = "Couldn’t load the walkthrough. Try again or start the quiz."
	_video_toggle.text = "Retry"
	_video_toggle.disabled = false
	_video_replay.disabled = true

func _play_walkthrough() -> void:
	if not is_instance_valid(_walkthrough) or not _owner_valid():
		return
	_walkthrough.stop()
	_walkthrough.paused = false
	_walkthrough.play()
	AudioManager.set_story_duck(_walkthrough, 0.25)
	_video_caption.hide()
	_show_video_badge("Playing", true)
	_video_toggle.text = "Pause"

func _toggle_walkthrough() -> void:
	if not is_instance_valid(_walkthrough) or not _owner_valid():
		return
	if _walkthrough.stream == null:
		_video_autoplay_pending = true
		_load_walkthrough()
	elif _walkthrough.paused:
		_walkthrough.paused = false
		AudioManager.set_story_duck(_walkthrough, 0.25)
		_video_toggle.text = "Pause"
		_show_video_badge("Resumed", true)
	elif _walkthrough.is_playing():
		_pause_walkthrough()
	else:
		_play_walkthrough()

func _pause_walkthrough() -> void:
	_video_autoplay_pending = false
	_scrubbing = false
	if is_instance_valid(_walkthrough) and _walkthrough.is_playing():
		_walkthrough.paused = true
		AudioManager.set_story_duck(_walkthrough, 1.0)
		_video_toggle.text = "Play"
		_show_video_badge("Paused", false)

func _show_video_badge(message: String, temporary: bool) -> void:
	if _badge_tween != null:
		_badge_tween.kill()
	_video_badge.text = message
	_video_badge.modulate.a = 1.0
	_video_badge.show()
	if temporary:
		_badge_tween = _video_badge.create_tween()
		_badge_tween.tween_interval(0.7)
		if not SettingsService.reduced_motion:
			_badge_tween.tween_property(_video_badge, "modulate:a", 0.0, 0.2)
		_badge_tween.tween_callback(_video_badge.hide)

func _update_video_clock(position: float) -> void:
	var elapsed: int = floori(position)
	var total: int = floori(_seek.max_value)
	_clock.text = "%d:%02d / %d:%02d" % [floori(elapsed / 60.0), elapsed % 60, floori(total / 60.0), total % 60]

func _finish_seek(_changed: bool) -> void:
	if not _scrubbing or not is_instance_valid(_walkthrough) or not _walkthrough.is_visible_in_tree():
		return
	_scrubbing = false
	var target: float = _seek.value
	if target >= _seek.max_value - 0.05:
		_walkthrough.stop()
		_walkthrough.paused = false
		_walkthrough_finished()
		return
	if not _walkthrough.is_playing():
		_walkthrough.play()
		_pause_walkthrough()
	_video_caption.hide()
	_walkthrough.stream_position = target
	_update_video_clock(target)

func _walkthrough_visibility_changed() -> void:
	if is_instance_valid(_walkthrough) and not _walkthrough.is_visible_in_tree():
		_pause_walkthrough()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause_walkthrough()

func _walkthrough_finished() -> void:
	_video_badge.hide()
	_seek.set_value_no_signal(_seek.max_value)
	_update_video_clock(_seek.max_value)
	AudioManager.set_story_duck(_walkthrough, 1.0)
	_video_toggle.text = "Play"
	_video_caption.text = "Walkthrough complete"
	_video_caption.show()

func _clear_walkthrough() -> void:
	_scrubbing = false
	if _badge_tween != null:
		_badge_tween.kill()
		_badge_tween = null
	if is_instance_valid(_walkthrough):
		var timeline: Node = _seek.get_parent()
		timeline.get_parent().remove_child(timeline)
		timeline.queue_free()
		AudioManager.set_story_duck(_walkthrough, 1.0)
		_walkthrough.stop()
		_walkthrough = null
		_video_caption = null
	_video_toggle.hide()
	_video_replay.hide()

func _reset_mini_quiz(retry: bool = false) -> void:
	var pool: Array[Dictionary] = Study.mini_pool(_module_id,_lesson_index)
	var key: String = "%s:%d" % [_module_id,_lesson_index]
	var saved: Dictionary = {} if Router.is_tutorial else (account.lesson_quiz_sessions.get(key,{}) as Dictionary).duplicate(true)
	_quiz_items = Study.restore_mini_items(pool,saved)
	if retry or saved.get("closed",false) or _quiz_items.size() != Study.MINI_COUNT:
		saved = Study.new_mini_session(pool,saved,account.preferred_difficulty(str(LessonCatalog.module_by_id(_module_id).domain)))
		_quiz_items = Study.restore_mini_items(pool,saved)
	_mini_session = saved
	_quiz_index = 0
	_quiz_score = 0
	_quiz_resolved = false
	_quiz_finished = false
	_quiz_passed = false
	_picks.clear()
	_quiz_answers.clear()
	var responses: Variant = saved.get("responses",[])
	if responses is Array and responses.size() <= Study.MINI_COUNT:
		for raw: Variant in responses:
			if not raw is Array or _quiz_answers.size() >= _quiz_items.size(): break
			var item: Dictionary = _quiz_items[_quiz_answers.size()]
			if raw.size() != 1: break
			var value: Variant = raw[0]
			if not (value is int or value is float) or not is_finite(float(value)) or float(value) != floorf(float(value)): break
			if int(value) < 0 or int(value) >= item.options.size(): break
			var ok: bool = raw.size() == item.correct.size()
			for choice: int in item.correct: ok = ok and choice in raw
			_quiz_answers.append(ok)
			if ok: _quiz_score += 1
	_mini_session["responses"] = (responses as Array).slice(0,_quiz_answers.size()) if responses is Array else []
	_read_passed = _read_passed or saved.get("read_passed",false) == true
	_quiz_finished = _quiz_answers.size() == Study.MINI_COUNT
	_quiz_passed = _quiz_finished and _quiz_score >= Study.MINI_PASS
	_quiz_resolved = not _quiz_answers.is_empty() and (saved.get("reviewing_answer",false) or _quiz_finished)
	_quiz_index = maxi(0,_quiz_answers.size() - 1) if _quiz_resolved else _quiz_answers.size()
	if _quiz_resolved:
		for value: Variant in _mini_session.responses[-1]: _picks.append(int(value))
		_quiz_last_correct = _quiz_answers[-1]
	_save_mini_session()

func _save_mini_session() -> void:
	if Router.is_tutorial or _remediation_stage > 0 or not _owner_valid() or _mini_session.is_empty(): return
	_mini_session["read_passed"] = _read_passed
	_mini_session["reviewing_answer"] = _quiz_resolved
	account.save_mini_session(_module_id,_lesson_index,_mini_session)

func _build_mini_quiz() -> void:
	_reading_progress.max_value = Study.MINI_COUNT
	_reading_progress.value = _quiz_answers.size()
	_reading_progress.accessibility_name = "%d of %d questions answered" % [_quiz_answers.size(), Study.MINI_COUNT]
	if _quiz_items.size() != Study.MINI_COUNT:
		_content.add_child(UI.label("This lesson's five-question quiz is unavailable. Return to the path and try again. No pass has been awarded.", 26, UI.GOLD))
		_submit_button.disabled = true
		_submit_button.text = "QUIZ UNAVAILABLE"
		return
	if _quiz_finished:
		_phase_label.text = "QUIZ COMPLETE / SCORE %d/5 / %s" % [_quiz_score, "PASSED" if _quiz_passed else "KEEP PRACTICING"]
		_content.add_child(UI.label("Simulation unlocked!" if _quiz_passed else "Almost there. Review and retry!", 30, UI.TEAL if _quiz_passed else UI.GOLD))
		if not _quiz_passed:
			_content.add_child(UI.label("Answer 3 of 5 correctly to unlock the simulation.", 24, UI.MUTED))
		for index: int in _quiz_answers.size():
			if _quiz_answers[index]:
				continue
			var missed: Dictionary = _quiz_items[index]
			var card: PanelContainer = UI.panel(_content, UI.PANEL)
			var body: VBoxContainer = UI.column(card, 8)
			body.add_child(UI.label("REVISIT QUESTION %d" % (index + 1), 22, UI.GOLD))
			body.add_child(UI.label(str(missed.question), 24))
			if not str(missed.quiz_scenario).is_empty():
				body.add_child(UI.label(str(missed.quiz_scenario), 24, UI.MUTED))
			var correct_labels: PackedStringArray = []
			for answer: int in missed.correct:
				correct_labels.append(str(missed.options[answer]))
			body.add_child(UI.label("Correct response: " + " / ".join(correct_labels) + "\n" + Study.quiz_feedback(missed, false), 24, UI.MUTED))
		_submit_button.disabled = false
		_submit_button.text = "START SIMULATION  >" if _quiz_passed else "RETRY MINI QUIZ"
		return
	var item: Dictionary = _quiz_items[_quiz_index]
	_phase_label.text = "Mini quiz   /   Question %d of %d" % [_quiz_index + 1, _quiz_items.size()]
	if not str(item.quiz_scenario).is_empty():
		var evidence: PanelContainer = UI.panel(_content)
		var paper: StyleBoxFlat = UI.box(Color("#F3ECD6"), UI.TEAL, 16)
		paper.border_width_left = 6
		evidence.add_theme_stylebox_override("panel", paper)
		evidence.add_child(UI.label(str(item.quiz_scenario), 25, Color("#101623")))
	_content.add_child(UI.label(str(item.question), 30))
	if bool(item.multi):
		_content.add_child(UI.label("Select all that apply.", 22, UI.GOLD))
	var choices: GridContainer = GridContainer.new()
	choices.columns = 2
	choices.add_theme_constant_override("h_separation", 14)
	choices.add_theme_constant_override("v_separation", 12)
	_content.add_child(choices)
	for index: int in item.options.size():
		var button: Button = UI.button(str(item.options[index]), _pick.bind(index))
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		_quiz_buttons.append(button)
		choices.add_child(button)
	_refresh_choices()
	_submit_button.text = "CHECK ANSWER"
	_submit_button.disabled = _picks.is_empty()
	if _quiz_resolved:
		_status_scroll.show()
		var answers: PackedStringArray = []
		for index: int in item.correct:
			answers.append(str(item.options[index]))
		_status_label.text = ("Correct. " if _quiz_last_correct else "Not quite. Correct response: %s. " % " / ".join(answers)) + Study.quiz_feedback(item, _quiz_last_correct)
		_status_label.add_theme_color_override("font_color", Feedback.SUCCESS if _quiz_last_correct else Feedback.ERROR)
		_submit_button.disabled = false
		_submit_button.text = "NEXT QUESTION  >"

func _pick(index: int) -> void:
	if _phase != Phase.QUIZ or _quiz_resolved or _quiz_items.size() != Study.MINI_COUNT:
		return
	var item: Dictionary = _quiz_items[_quiz_index]
	if index < 0 or index >= item.options.size():
		return
	if bool(item.multi):
		if index in _picks:
			_picks.erase(index)
		else:
			_picks.append(index)
	else:
		_picks.assign([index])
	_refresh_choices()

func _refresh_choices() -> void:
	if _quiz_items.is_empty():
		return
	var item: Dictionary = _quiz_items[_quiz_index]
	for i in _quiz_buttons.size():
		var button := _quiz_buttons[i]
		button.set_pressed_no_signal(i in _picks)
		var selected: StyleBoxFlat = UI.box(Color("#153B37"), Color("#4FE0D4"), 14)
		selected.border_width_left = 6
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.add_theme_color_override("font_pressed_color", UI.TEXT)
		button.add_theme_color_override("font_hover_pressed_color", UI.TEXT)
		button.disabled = _quiz_resolved
		if _quiz_resolved and i in item.correct:
			button.add_theme_stylebox_override("disabled", UI.box(Color("193a2a"), Feedback.SUCCESS, 10))
			button.add_theme_color_override("font_disabled_color", Feedback.SUCCESS)
		elif _quiz_resolved and i in _picks:
			button.add_theme_stylebox_override("disabled", UI.box(Color("#361E28"), Feedback.ERROR, 14))
			button.add_theme_color_override("font_disabled_color", UI.TEXT)
	_submit_button.disabled = not _quiz_resolved and _picks.is_empty()

func _check_quiz() -> void:
	if not _owner_valid() or _phase != Phase.QUIZ or _quiz_resolved or _picks.is_empty() or _quiz_items.size() != Study.MINI_COUNT:
		return
	var item: Dictionary = _quiz_items[_quiz_index]
	var correct: Array = item.correct
	var ok: bool = _picks.size() == correct.size()
	for index: int in correct:
		ok = ok and index in _picks
	_quiz_resolved = true # Lock before recording or emitting feedback.
	_quiz_last_correct = ok
	_quiz_answers.append(ok)
	_mini_session.responses.append(_picks.duplicate())
	_quiz_score += 1 if ok else 0
	_quiz_finished = _quiz_index == Study.MINI_COUNT - 1
	_quiz_passed = _quiz_finished and _quiz_score >= Study.MINI_PASS
	if not Router.is_tutorial and not _review_mode and not account.lesson_completed(_module_id, _lesson_index):
		account.record_lesson_quiz_answer(_module_id, _lesson_index, str(item.id), ok, item.bkt)
	_save_mini_session()
	AudioManager.play_sfx("ui_success" if ok else "ui_error")
	_set_phase(Phase.QUIZ)
	_answer_effect.show_result(_quiz_passed if _quiz_finished else ok)

func _on_simulation_passed() -> void:
	if not _owner_valid() or _phase != Phase.SIMULATION or not _quiz_passed:
		return
	_submit_button.show()
	AudioManager.play_sfx("ui_success")
	_simulation_passed = true
	_submit_button.disabled = false
	_submit_button.text = "VIEW RESULT  >"

func _on_continue() -> void:
	if not _owner_valid() or _busy or _submit_button.disabled:
		return
	if _remediation_stage > 0:
		_continue_remediation()
		return
	match _phase:
		Phase.DEFINITION:
			if _revealing:
				_finish_reading_reveal()
				return
			if is_instance_valid(_inbox):
				if not _case_progress.done or _inbox.next_message(): return
				if _lesson_index == 0:
					_reading_page = 2
					_set_phase(Phase.DEFINITION)
					return
			if _notes_open and _reading_page == (2 if _quiz_notes else 1):
				_toggle_notes()
				return
			if _is_teaching_slides() and _teaching_slide < _teaching_slides().size() - 1:
				_teaching_slide += 1
				_set_phase(Phase.DEFINITION)
				return
			if not is_instance_valid(_inbox) and _reading_page < 2:
				_reading_page += 1
				_set_phase(Phase.DEFINITION)
			else:
				_read_passed = true
				_save_mini_session()
				_reviewing_failed_quiz = false
				_set_phase(Phase.QUIZ)
		Phase.QUIZ:
			if _quiz_passed:
				_set_phase(Phase.SIMULATION)
			elif _quiz_finished:
				_reset_mini_quiz(true)
				_set_phase(Phase.QUIZ)
			elif _quiz_resolved:
				_quiz_index += 1
				_quiz_resolved = false
				_picks.clear()
				_save_mini_session()
				_set_phase(Phase.QUIZ)
			else:
				_check_quiz()
		Phase.SIMULATION:
			if _simulation_passed:
				_set_phase(Phase.COMPLETE)
		Phase.COMPLETE:
			_finish_lesson()

func _enter_remediation(module_id: String, stage: int) -> void:
	if not account.has_method("save_remediation") or not Remediation.pending(account, module_id, stage):
		Router.request_back()
		return
	var session: Dictionary = Remediation.start_review(account, module_id, stage)
	_module_id = module_id
	_remediation_stage = stage
	_phase = Phase.DEFINITION
	_busy = false
	_lesson_index = int(session.lesson_index)
	_data = Study.build(module_id, _lesson_index)
	_in_lesson = true
	_panes.hide()
	_start_button.hide()
	_workspace.show()
	_close_button.show()
	_close_button.text = "SAVE & EXIT"
	_header_title.text = "TARGETED REVIEW"
	_progress_label.text = "MODULE %s / STAGE %d / LESSON %d" % [module_id.trim_prefix("mod_"), stage, _lesson_index + 1]
	_review_step = "done" if session.status == "ready" else "read"
	_review_question = 0
	_review_choice = -1
	_review_feedback = false
	_render_remediation()

func _render_remediation() -> void:
	var session: Dictionary = Remediation.latest(account, _module_id, _remediation_stage)
	var topic: Dictionary = Remediation.TOPICS[session.topic]
	_clear_walkthrough()
	UI.clear(_content)
	_quiz_buttons.clear()
	_status_scroll.hide()
	_page_back.hide()
	_reading_progress.hide()
	_submit_button.disabled = false
	(_content.get_parent() as ScrollContainer).scroll_vertical = 0
	match _review_step:
		"read":
			_phase_label.text = "YOUR NEXT STEP / " + str(_data.title).to_upper()
			_content.add_child(UI.label(str(topic.title), 30, UI.TEAL))
			_content.add_child(UI.label(str(topic.why), 28, UI.GOLD))
			_content.add_child(UI.label(str(topic.rule), 28))
			var example: PanelContainer = UI.panel(_content, UI.PANEL)
			var column: VBoxContainer = UI.column(example, 10)
			column.add_child(UI.label("YOUR INVESTIGATION CHECK", 22, UI.TEAL))
			var example_text: String = "Saved portal: portal.campus.example\nMessage link: campus-check.example\nThose are different destinations. Use the saved portal to check the request."
			if session.topic == "sender":
				example_text = "Display name: Library Team\nSender: desk@library-help.example\nSaved contact: library@campus.example\nCheck with the saved contact. A familiar name is not proof."
			elif session.topic == "verify":
				example_text = "Your adviser confirms the poster deadline in person. Your saved class page agrees. No password or code is requested.\nIndependent evidence supports doing the ordinary class task."
			example_text = str(topic.get("example", example_text))
			column.add_child(UI.label(example_text, 24))
			if session.support == "guided":
				_content.add_child(UI.label("Let's take it step by step: who is asking, what do they want, and how can you check without using their link?", 24, UI.MUTED))
			else:
				_content.add_child(UI.label("A quick refresher for the decision that tripped you up. Put the check into action next.", 24, UI.MUTED))
			_content.add_child(UI.label("Reading is support, not a scored answer. Next: %d short practice questions." % int(session.question_count), 22, UI.TEAL))
			_submit_button.text = "TRY PRACTICE"
		"question":
			var question: Dictionary = Remediation.questions(str(session.topic))[_review_question]
			var prior: Dictionary = session.practice.get(question.id, {})
			_phase_label.text = "PRACTICE %d / %d" % [_review_question + 1, int(session.question_count)]
			_content.add_child(UI.label(str(question.question), 28))
			for index: int in question.options.size():
				var button: Button = UI.button(str(question.options[index]), _choose_review_answer.bind(index))
				button.disabled = _review_feedback
				_content.add_child(button)
				_quiz_buttons.append(button)
			if _review_feedback:
				_content.add_child(UI.label(("Correct. " if bool(prior.get("solved", false)) else "Let's check that together. ") + str(question.feedback), 25, UI.TEAL))
				_submit_button.text = "CONTINUE" if bool(prior.get("solved", false)) else "TRY WITH THIS CLUE"
			else:
				_content.add_child(UI.label("Use the clue and try again. This correction isn't graded again." if not prior.is_empty() else "Take your time. Only your first answer to a new question is scored.", 22, UI.MUTED))
				_submit_button.text = "CHECK ANSWER"
				_submit_button.disabled = _review_choice < 0
		"done":
			_phase_label.text = "REVIEW COMPLETE"
			var first_correct: int = 0
			for response: Dictionary in session.practice.values():
				if bool(response.correct): first_correct += 1
			_content.add_child(UI.label("Ready to try the stage again?", 30, UI.TEAL))
			_content.add_child(UI.label("%d / %d first responses correct. You also worked through any corrections." % [first_correct, int(session.question_count)], 26))
			_content.add_child(UI.label("Your BKT estimate uses new first responses, not lesson views or repeated corrections. Practice completion is not a guarantee of mastery.", 24, UI.MUTED))
			var retry_note: String = "Stage 10 restarts all 15 questions and 3 defense waves. Your recorded exam result is unchanged; review does not award a pass."
			if _remediation_stage != 10:
				retry_note = "Stage %d restarts at its opening with 3 story HP. Completed stages and lesson progress stay saved." % _remediation_stage
			_content.add_child(UI.label(retry_note, 26))
			_submit_button.text = "RETRY STAGE %d" % _remediation_stage
	_fit_readability.call_deferred()

func _choose_review_answer(index: int) -> void:
	if _review_step != "question" or _review_feedback:
		return
	_review_choice = index
	for item: int in _quiz_buttons.size():
		_quiz_buttons[item].add_theme_stylebox_override("normal", UI.box(UI.PANEL, UI.TEAL if item == index else Color("3b626a"), 10))
	_submit_button.disabled = false

func _continue_remediation() -> void:
	if not _owner_valid(): return
	var session: Dictionary = Remediation.latest(account, _module_id, _remediation_stage)
	if _review_step == "done":
		Router.retry_after_remediation(_module_id, _remediation_stage)
		return
	if _review_step == "read" or _review_feedback:
		_review_step = "question"
		_review_feedback = false
		_review_choice = -1
		var bank: Array[Dictionary] = Remediation.questions(str(session.topic))
		_review_question = 0
		while _review_question < int(session.question_count) and bool(session.practice.get(bank[_review_question].id, {}).get("solved", false)):
			_review_question += 1
		if _review_question >= int(session.question_count):
			_review_step = "done"
	else:
		var result: Dictionary = Remediation.answer(account, _module_id, _remediation_stage, _review_question, _review_choice)
		if result.is_empty():
			return
		_review_feedback = true
		AudioManager.play_sfx("ui_success" if bool(result.solved) else "ui_error")
	_render_remediation()

func _can_complete() -> bool:
	return _remediation_stage == 0 and not _busy and _phase == Phase.COMPLETE and _quiz_passed and _simulation_passed

func _finish_lesson() -> void:
	if not _owner_valid() or not _can_complete():
		return
	_busy = true
	if Router.is_tutorial and Router.tutorial_beat == &"lesson":
		if not Router.tutorial_replay:
			PlayerManager.grant_intel_bonus(_module_id)
		_show_tutorial_lesson_done()
		return
	_mini_session["closed"] = true
	_save_mini_session()
	var completed_index: int = _lesson_index
	var was_completed: bool = account.lesson_completed(_module_id, _lesson_index)
	var locked: Array[int] = []
	var checkpoint_locked: bool = false
	# Replaying a completed topic must not increment the next topic's progress.
	if not _review_mode and not was_completed:
		if _module_id == "mod_01":
			checkpoint_locked = not account.can_take_checkpoint(_module_id)
			for i: int in _lessons.size():
				if not account.can_access_lesson(_module_id, i): locked.append(i)
		account.complete_lesson_unit(_module_id, _lessons.size(), LessonCatalog.module_ids(), _lesson_index)
	_lesson_index = account.next_lesson_index(_module_id)
	_start_lesson()
	if not was_completed and not _review_mode and account.lesson_completed(_module_id, completed_index):
		var unlocked: int = _lesson_index if _lesson_index in locked and account.can_access_lesson(_module_id, _lesson_index) else -1
		_web.celebrate(completed_index, unlocked, checkpoint_locked and account.can_take_checkpoint(_module_id))
		AudioManager.play_sfx("ui_success")
		lesson_celebrated.emit()

func _begin_tutorial_coach() -> void:
	_tutorial_overlay = TutorialOverlay.mount_on(self)
	if _tutorial_overlay == null:
		return
	_tutorial_overlay.file_requested.connect(_on_tutorial_file_requested)
	_tutorial_overlay.dashboard_requested.connect(_on_tutorial_dashboard_requested)
	_tutorial_overlay.setup_lesson()

func _on_tutorial_file_requested() -> void:
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.hide()
		_tutorial_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	if Router.is_tutorial and Router.tutorial_beat == &"lesson":
		_open_step(0, 0)

func _on_tutorial_dashboard_requested() -> void:
	Router.open_tutorial_dashboard()

func _show_tutorial_lesson_done() -> void:
	if not is_instance_valid(_tutorial_overlay):
		_tutorial_overlay = TutorialOverlay.mount_on(self)
	if _tutorial_overlay == null:
		Router.open_tutorial_dashboard()
	else:
		_tutorial_overlay.show_lesson_done()

func on_exit() -> void:
	_close_opening(false)
	_close_context_clue()
	AudioManager.set_lesson_simulation(self,false)
	if is_instance_valid(_simulation): _simulation.set_activity_paused(true)
	_pause_walkthrough()
	_finish_reading_reveal()
	_answer_effect.reset()
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.hide()
func _open_post_quiz() -> void:
	if not _owner_valid(): return
	if _remediation_stage > 0 or Router.is_tutorial or _post_active or not account.can_take_checkpoint(_module_id):
		return
	_post_active = true
	AudioManager.set_lesson_simulation(self,false)
	_in_lesson = true
	_panes.hide()
	_start_button.hide()
	_workspace.hide()
	_progress_label.hide()
	_header_title.text = "MODULE CHECKPOINT"
	_close_button.text = "BACK"
	_post_quiz = PostQuiz.new()
	_post_quiz.account = account
	(_workspace.get_parent() as Control).add_child(_post_quiz)
	_post_quiz.return_requested.connect(_show_roadmap)
	_post_quiz.setup(_module_id)

func _escape_reading(text: String) -> String:
	return text.replace("[", "[lb]")

func _open_context_clue(meta: Variant) -> void:
	if not _owner_valid() or not _in_lesson or _phase != Phase.DEFINITION or _reading_page != 1:
		return
	var key: String = str(meta)
	if not key.begins_with("clue:") or not key.trim_prefix("clue:").is_valid_int():
		return
	var clues: Array[Dictionary] = Study.context_clues(_module_id, _lesson_index)
	var index: int = int(key.trim_prefix("clue:"))
	if index < 0 or index >= clues.size(): return
	_finish_reading_reveal()
	_close_context_clue()
	_context_popup = ColorRect.new()
	_context_popup.name = "ContextCluePopup"
	_context_popup.color = Color(0.02, 0.04, 0.09, 0.82)
	_context_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_context_popup)
	_context_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_context_popup.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_close_context_clue()
	)
	_context_card = UI.panel(_context_popup, UI.PANEL)
	_context_card.mouse_filter = Control.MOUSE_FILTER_STOP
	# Establish the wrapping width before labels calculate their minimum height.
	_context_card.size.x = minf(760.0, size.x - 48.0)
	var body: VBoxContainer = UI.column(_context_card, 14)
	body.add_child(UI.label("WHY THIS MATTERS", 28, UI.TEAL))
	var explanation: VBoxContainer = UI.scroll_column(body)
	explanation.add_child(UI.label(str(clues[index].note), 28))
	var close: Button = UI.button("GOT IT", _close_context_clue, true)
	body.add_child(close)
	_fit_readability()
	_fit_readability.call_deferred()
	close.grab_focus()

func _close_context_clue() -> void:
	if is_instance_valid(_context_popup):
		remove_child(_context_popup)
		_context_popup.queue_free()
	_context_popup = null
	_context_card = null

func _reading_text(parent: Node, text: String, font_size: int, formatted: bool = false) -> void:
	for paragraph: String in text.split("\n\n", false):
		var block: RichTextLabel = RichTextLabel.new()
		block.bbcode_enabled = true
		block.text = paragraph if formatted else _escape_reading(paragraph)
		block.fit_content = true
		block.scroll_active = false
		block.size_flags_horizontal = SIZE_EXPAND_FILL
		block.add_theme_font_override("normal_font", UI.FONT)
		block.add_theme_font_size_override("normal_font_size", font_size)
		block.add_theme_color_override("default_color", UI.TEXT)
		block.mouse_filter = Control.MOUSE_FILTER_PASS
		block.gui_input.connect(_reading_input)
		if formatted:
			block.meta_clicked.connect(_open_context_clue)
		parent.add_child(block)
		_reading_blocks.append(block)

func _reading_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_finish_reading_reveal()

func _start_reading_reveal() -> void:
	if SettingsService.text_speed == "instant" or SettingsService.reduced_motion or Router.is_tutorial:
		_finish_reading_reveal()
		return
	_reading_block = 0
	_reading_cursor = 0.0
	_reading_pause = 0.0
	_revealing = not _reading_blocks.is_empty()
	for block: RichTextLabel in _reading_blocks:
		block.visible_characters = 0
	_reveal_button.visible = _revealing

func _finish_reading_reveal() -> void:
	_revealing = false
	for block: RichTextLabel in _reading_blocks:
		if is_instance_valid(block):
			block.visible_characters = -1
	if is_instance_valid(_reveal_button):
		_reveal_button.hide()

func _process(delta: float) -> void:
	if is_instance_valid(_walkthrough) and _walkthrough.is_playing() and not _scrubbing and _walkthrough.is_visible_in_tree():
		var position: float = _walkthrough.stream_position
		_seek.set_value_no_signal(position)
		_update_video_clock(position)
	if not _revealing or not _in_lesson or not is_visible_in_tree():
		return
	if SettingsService.text_speed == "instant" or SettingsService.reduced_motion:
		_finish_reading_reveal()
		return
	_reading_pause = maxf(0.0, _reading_pause - delta)
	if _reading_pause > 0.0:
		return
	var block: RichTextLabel = _reading_blocks[_reading_block]
	_reading_cursor += delta * 42.0 * SettingsService.text_speed_multiplier()
	block.visible_characters = mini(int(_reading_cursor), block.get_total_character_count())
	if block.visible_characters >= block.get_total_character_count():
		_reading_block += 1
		_reading_cursor = 0.0
		_reading_pause = 0.45
		if _reading_block >= _reading_blocks.size():
			_finish_reading_reveal()
