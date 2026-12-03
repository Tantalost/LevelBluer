extends VBoxContainer
## An entirely local desktop drill. No shell, browser, real credentials or network.
signal passed
signal content_changed
const UI = preload("res://src/ui/screens/intel/study_ui.gd")
const Feedback = preload("res://src/ui/screens/intel/study_feedback.gd")
const PC = preload("res://src/ui/screens/intel/lesson_pc_shell.gd")
const Study: GDScript = preload("res://src/ui/screens/intel/lesson_study_content.gd")
var _data: Dictionary
var _opened: bool = false
var _inspected: bool = false
var _verified: bool = false
var _passed: bool = false
var _window: VBoxContainer
var _finding: String = ""
var _task: Label
var _answer_effect: Control
const SENDER: String = "admin@northbridge-edu.example"
const OFFICIAL_DOMAIN: String = "northbridge.edu.example"
const CYAN: Color = Color("#4FE0D4")
const SUCCESS: Color = Color("33D17A")
var _investigation: bool = false
var _directory_found: bool = false
var _mail_selected: bool = false
var _active_app: String = "Inbox"
var _query: String = ""
var _app_content: VBoxContainer
var _evidence: VBoxContainer
var _mail_card: Button
var _quarantine: Button
var _search: LineEdit
var _pc_mode: bool = false
var _pc: PanelContainer
var _message_open: bool = false
var _file_selected: bool = false
var _started: bool = false
var _briefing: PanelContainer
var _start_button: Button
enum BriefingPhase { TITLE, TRANSMISSION, READY }
@export var title_slide_seconds: float = 0.65
@export var title_hold_seconds: float = 0.7
@export var title_close_seconds: float = 0.45
@export var briefing_characters_per_second: float = 65.0
var _briefing_phase: BriefingPhase = BriefingPhase.TITLE
var _intro_elapsed: float = 0.0
var _intro: Control
var _intro_title: Label
var _intro_begin: Label
var _brief_lines: Array[Label] = []
var _brief_line: int = 0
var _brief_cursor: float = 0.0
var _activity_paused: bool = false
var _app_paused: bool = false

func setup(data: Dictionary) -> void:
	_data = data
	_investigation = str(data.get("simulation_id", "")) == "sender_cross_check"
	_pc_mode = str(data.get("module_id", "")) == "mod_01" or _investigation
	_show_briefing()

func _setup_case() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	_pc = PC.new()
	_pc.case_app = str(_data.domain.app)
	_pc.case_title = str(_data.title)
	_pc.case_kind = ({"Messages": IntelPixelIcon.Kind.CHAT, "Calls": IntelPixelIcon.Kind.PHONE, "Service Desk": IntelPixelIcon.Kind.BADGE, "Device Security": IntelPixelIcon.Kind.LOCK}.get(_pc.case_app, IntelPixelIcon.Kind.TERMINAL)) as IntelPixelIcon.Kind
	add_child(_pc)
	_task = _pc.status
	_window = _pc.body
	_pc.app_requested.connect(func(_app: String) -> void: _act("open"))
	_answer_effect = Feedback.mount(_pc)
	_readability_changed.call_deferred()

func _show_briefing() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	var brief: Dictionary = _data.get("simulation_briefing", {
		"title":str(_data.title), "hook":str(_data.scenario),
		"mission":"%s. %s. Then choose how to respond." % [_data.domain.inspect, _data.domain.verify],
		"why":str(_data.rule), "icon":IntelPixelIcon.Kind.TERMINAL,
	})
	_intro = Control.new()
	_intro.name = "SimulationIntro"
	_intro.custom_minimum_size.y = 240
	_intro.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_intro)
	_intro_title = UI.label("SIMULATION", 44, CYAN)
	_intro_begin = UI.label("BEGIN", 60, UI.TEXT)
	for label: Label in [_intro_title, _intro_begin]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_intro.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
	_intro_title.anchor_top = .18
	_intro_title.anchor_bottom = .5
	_intro_begin.anchor_top = .5
	_intro_begin.anchor_bottom = .85
	for label: Label in [_intro_title, _intro_begin]:
		label.offset_top = 0.0
		label.offset_bottom = 0.0
	_intro_begin.modulate.a = 0.0
	_intro.resized.connect(func() -> void:
		if _briefing_phase == BriefingPhase.TITLE: _update_intro(0.0)
	)
	_briefing = UI.panel(self, Color("#0A1730"))
	_briefing.name = "MissionBriefing"
	_briefing.size_flags_vertical = SIZE_EXPAND_FILL
	var layout: VBoxContainer = UI.column(_briefing, 16)
	var content: VBoxContainer = UI.scroll_column(layout)
	var heading: HBoxContainer = HBoxContainer.new()
	heading.add_theme_constant_override("separation", 18)
	content.add_child(heading)
	var icon: IntelPixelIcon = IntelPixelIcon.new()
	icon.kind = int(brief.icon)
	icon.ink_override = CYAN
	icon.custom_minimum_size = Vector2(56, 56)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	heading.add_child(icon)
	var titles: VBoxContainer = UI.column(heading, 6)
	titles.size_flags_horizontal = SIZE_EXPAND_FILL
	titles.add_child(UI.label("MISSION BRIEF / %02d" % (int(_data.lesson_index) + 1), 24, CYAN))
	_brief_text(titles, str(brief.title), 34)
	_brief_text(content, str(brief.hook), 28)
	var cards: VBoxContainer = VBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	content.add_child(cards)
	for section: String in ["mission", "why"]:
		var panel: PanelContainer = UI.panel(cards, Color("#102040") if section == "mission" else Color("#0E2A28"))
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		var column: VBoxContainer = UI.column(panel, 10)
		column.add_child(UI.label("YOUR MISSION" if section == "mission" else "WHY IT MATTERS", 26, CYAN))
		_brief_text(column, str(brief[section]), 28)
	_start_button = UI.button("LET'S INVESTIGATE", _start_simulation, true)
	_start_button.name = "StartSimulation"
	_start_button.custom_minimum_size.y = 64
	layout.add_child(_start_button) # Pinned below the scroll area on short landscape screens.
	_start_button.hide()
	_start_button.disabled = true
	_briefing.hide()
	_update_intro(0.0)
	_readability_changed.call_deferred()

func _brief_text(parent: Node, text: String, font_size: int) -> void:
	var label: Label = UI.label(text, font_size)
	label.visible_characters = 0
	parent.add_child(label)
	_brief_lines.append(label)

func set_activity_paused(paused: bool) -> void:
	_activity_paused = paused
	if is_instance_valid(_pc): _pc.set_communication_paused(_activity_paused or _app_paused)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]: _app_paused = true
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]: _app_paused = false
	if is_instance_valid(_pc): _pc.set_communication_paused(_activity_paused or _app_paused)

func _process(delta: float) -> void:
	if _started or _activity_paused or _app_paused or not is_visible_in_tree(): return
	_update_intro(delta)

func _update_intro(delta: float) -> void:
	if _briefing_phase == BriefingPhase.TITLE:
		_intro_elapsed += delta
		var slide: float = maxf(.05, title_slide_seconds)
		var close_at: float = slide * 2.0 + maxf(0.0, title_hold_seconds)
		var close_time: float = maxf(.05, title_close_seconds)
		var title_x: float = 0.0
		var begin_x: float = 0.0
		if SettingsService.reduced_motion:
			_intro_begin.modulate.a = 1.0
		else:
			title_x = -_intro.size.x * (1.0 - ease(clampf(_intro_elapsed / slide, 0.0, 1.0), .25))
			begin_x = _intro.size.x * (1.0 - ease(clampf((_intro_elapsed - slide) / slide, 0.0, 1.0), .25))
			_intro_begin.modulate.a = clampf((_intro_elapsed - slide) / slide, 0.0, 1.0)
			_intro.pivot_offset = _intro.size * .5
			_intro.scale.y = 1.0 - smoothstep(close_at, close_at + close_time, _intro_elapsed)
		_intro_title.offset_left = title_x
		_intro_title.offset_right = title_x
		_intro_begin.offset_left = begin_x
		_intro_begin.offset_right = begin_x
		if _intro_elapsed >= (.6 if SettingsService.reduced_motion else close_at + close_time):
			_intro.hide()
			_briefing.show()
			_briefing_phase = BriefingPhase.TRANSMISSION
			AudioManager.play_sfx("ui_notification")
			_readability_changed.call_deferred()
	if _briefing_phase != BriefingPhase.TRANSMISSION: return
	if SettingsService.reduced_motion or SettingsService.text_speed == "instant":
		for label: Label in _brief_lines: label.visible_characters = -1
		_brief_line = _brief_lines.size()
	elif _brief_line < _brief_lines.size():
		_brief_cursor += delta * maxf(1.0, briefing_characters_per_second) * SettingsService.text_speed_multiplier()
		var label: Label = _brief_lines[_brief_line]
		label.visible_characters = mini(int(_brief_cursor), label.text.length())
		if label.visible_characters >= label.text.length():
			_brief_line += 1
			_brief_cursor = 0.0
	if _brief_line >= _brief_lines.size():
		_briefing_phase = BriefingPhase.READY
		_start_button.disabled = false
		_start_button.show()
		_readability_changed.call_deferred()

func _start_simulation() -> void:
	if _started or _briefing_phase != BriefingPhase.READY or _activity_paused or _app_paused:
		return
	_started = true
	if is_instance_valid(_briefing):
		remove_child(_briefing)
		_briefing.queue_free() # The start button may still be emitting pressed.
	if is_instance_valid(_intro):
		remove_child(_intro)
		_intro.queue_free()
	if _pc_mode:
		_setup_pc()
		_pc.shortcuts[0].grab_focus.call_deferred()
	else:
		_setup_case()

func _show_window() -> void:
	UI.clear(_window)
	_window.add_child(PC.label(str(_data.scenario), 27))
	if _inspected:
		_window.add_child(PC.label(_finding, 25, PC.GREEN))
	if _verified:
		_window.add_child(PC.label("TRUSTED CHANNEL  /  The office did not authorize this request.", 25, PC.GREEN))
	var inspect := UI.button(str(_data.domain.inspect), _act.bind("inspect"))
	inspect.disabled = _passed
	_window.add_child(inspect)
	var verify := UI.button(str(_data.domain.verify), _act.bind("verify"))
	verify.disabled = not _inspected or _passed
	_window.add_child(verify)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	_window.add_child(actions)
	var unsafe := UI.button(str(_data.domain.unsafe), _act.bind("unsafe"))
	unsafe.size_flags_horizontal = SIZE_EXPAND_FILL
	unsafe.disabled = _passed
	actions.add_child(unsafe)
	var safe := UI.button(str(_data.domain.action), _act.bind("report"), true)
	safe.size_flags_horizontal = SIZE_EXPAND_FILL
	safe.disabled = _passed
	actions.add_child(safe)
	_readability_changed()

func _act(action: String) -> void:
	if _passed and action != "open" or not _started:
		return
	if _pc_mode and action == "open":
		_open_app("Inbox")
		return
	# Legacy shortcuts must never bypass the investigation's evidence gates.
	if _investigation:
		match action:
			"open": _open_app("Inbox")
			"inspect": _inspect_sender()
			_: _notice("Use the desktop to collect evidence before quarantining this email.", true)
		return
	match action:
		"open":
			_opened = true
			_pc.show_app(str(_data.domain.app))
			_pc.unread = false
			_pc.refresh_badges()
		"inspect":
			if not _opened:
				return
			_inspected = true
			if _active_app == "File Sandbox":
				_finding = "FINE_NOTICE.PDF.exe  /  Executable program. The final extension is .exe."
			else:
				var clues: Array[Dictionary] = Study.context_clues(str(_data.module_id), int(_data.lesson_index))
				_finding = str(clues[0].quote) + "\n" + str(clues[0].note) if not clues.is_empty() else str(_data.rule)
			_notice(_finding)
		"verify":
			if not _opened or not _inspected:
				return
			_verified = true
			_notice("Trusted channel replied: the request is unauthorized.")
		"unsafe":
			if _active_app == "File Sandbox":
				_notice("FINE_NOTICE.PDF.exe was blocked. Opening it would run a program, even though its name contains PDF. Verify the attachment with the school before opening it.", true)
			else:
				_notice("Blocked: %s. %s" % [str(_data.domain.unsafe), str(_data.rule)], true)
			return
		"report":
			if not _opened or not _inspected or not _verified:
				_notice("Inspect the request and verify with the trusted source before reporting.", true)
				return
			_passed = true
			_task.text = "SYS://SCHOOL-01   /   CASE CLOSED"
			_pc.result("Request verified and reported. The case is closed.", false)
			_answer_effect.show_result(true, not SettingsService.reduced_motion)
			passed.emit()
	if _pc_mode:
		_open_app(_active_app)
	else:
		_show_window()

func _setup_pc() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_vertical = SIZE_EXPAND_FILL
	_pc = PC.new()
	_pc.case_title = str(_data.title)
	add_child(_pc)
	_task = _pc.status
	_pc.app_requested.connect(_open_app)
	_pc.back_requested.connect(func() -> void:
		if _active_app == "File Sandbox":
			_file_selected = false
		else:
			_message_open = false
		_open_app(_active_app)
	)
	_app_content = _pc.body
	_evidence = VBoxContainer.new()
	add_child(_evidence)
	_evidence.hide()
	_mail_card = UI.button("Policy review\nDrag or select", _select_mail)
	_mail_card.name = "InvestigationEmail"
	_mail_card.size_flags_horizontal = SIZE_EXPAND_FILL
	_mail_card.set_drag_forwarding(_get_mail_drag_data, Callable(), Callable())
	_pc.actions.add_child(_mail_card)
	_quarantine = UI.button("QUARANTINE\nEvidence required", _tap_quarantine)
	_quarantine.name = "QuarantineBin"
	_quarantine.size_flags_horizontal = SIZE_EXPAND_FILL
	_quarantine.set_drag_forwarding(Callable(), _can_quarantine_drop, _drop_quarantine)
	_pc.actions.add_child(_quarantine)
	_pc.actions.hide()
	_answer_effect = Feedback.mount(_pc)
	if _investigation:
		_refresh_evidence()
	_readability_changed.call_deferred()

func _open_pc_app(app: String) -> void:
	_active_app = app
	_search = null
	if _evidence.get_parent() != self:
		_evidence.reparent(self)
	_evidence.hide()
	UI.clear(_app_content)
	(_app_content.get_parent() as ScrollContainer).scroll_vertical = 0
	_pc.show_app(app)
	_pc.back_button.visible = (app == "Inbox" and _message_open and not _passed) or (app == "File Sandbox" and _file_selected)
	_pc.actions.visible = _investigation and app == "Inbox" and _message_open and _verified and not _passed
	match app:
		"Inbox": _pc_mail()
		"Directory": _pc_directory()
		"Browser": _pc_browser()
		"File Sandbox": _pc_files()
		"Evidence":
			if _investigation:
				_refresh_evidence()
				_evidence.reparent(_app_content)
				_evidence.show()
			else:
				_pc_evidence()
		"Quarantine":
			_pc_card("QUARANTINE / ISOLATED MESSAGES", "1 message contained. This email can no longer be opened." if _passed else "No messages contained yet. Inspect the request and collect evidence before reporting it.")
			if not _passed:
				_app_content.add_child(UI.button("Move selected email" if _investigation else "Report investigated message", _tap_quarantine if _investigation else _act.bind("report"), true))
			_app_content.add_child(UI.button("Return to Mail", _open_app.bind("Inbox")))
	_readability_changed.call_deferred()

func _pc_card(title: String, body: String) -> VBoxContainer:
	var panel: PanelContainer = UI.panel(_app_content)
	panel.add_theme_stylebox_override("panel", PC.frame_style(PC.INK, PC.EDGE, 10))
	var content: VBoxContainer = UI.column(panel, 12)
	content.add_child(UI.label(title, 22, CYAN))
	content.add_child(PC.label(body, 26))
	return content

func _pc_mail() -> void:
	_opened = true
	if _passed:
		_pc_card("INBOX / ALL CLEAR", "The suspicious message is contained. Your collected evidence remains in the Evidence app.")
		return
	var subject: String = "New school policy" if _investigation else str(_data.title)
	if not _message_open:
		_pc_card("INBOX / 1 MESSAGE", "Select a message to read it. Opening this preview does not open its links or attachments.")
		var message: Button = UI.button(subject + "\nSchool account  /  08:57", _read_message)
		message.name = "OpenCaseMessage"
		message.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_app_content.add_child(message)
		return
	var message_body: String = "From: University IT\nSubject: New school policy\n\nHello student,\nPlease review our updated school policy using the document link below.\n- University IT" if _investigation else str(_data.scenario)
	_pc_card("MAIL / " + subject.to_upper(), message_body)
	var details: Button = UI.button("View Raw Details" if not _inspected else "Details recorded", _inspect_sender if _investigation else _act.bind("inspect"))
	details.disabled = _inspected
	_app_content.add_child(details)
	if _inspected:
		_pc_card("MESSAGE DETAILS", "Actual sender: " + SENDER + "\nDisplay name: University IT" if _investigation else _finding)
	_app_content.add_child(UI.button("Preview link destination", _open_app.bind("Browser")))
	if int(_data.get("lesson_index", 0)) == 3:
		_app_content.add_child(UI.button("Attachment / FINE_NOTICE.PDF.exe", _open_app.bind("File Sandbox")))
	_app_content.add_child(UI.button("Open trusted Directory", _open_app.bind("Directory")))
	_app_content.add_child(UI.button("Review collected evidence", _open_app.bind("Evidence")))
	if not _investigation:
		_app_content.add_child(UI.button(str(_data.domain.action), _act.bind("report"), true))

func _read_message() -> void:
	_message_open = true
	_pc.unread = false
	_pc.refresh_badges()
	_open_app("Inbox")

func _pc_directory() -> void:
	_pc_card("SCHOOL DIRECTORY", "Saved school contacts. This address book was not supplied by the email.")
	if not _investigation:
		_pc_card("VERIFIED CONTACT / SCHOOL HELP DESK", "Use the school's known support channel. A display name in an email does not verify its sender.")
		var verify: Button = UI.button("Check request with trusted contact", _act.bind("verify"))
		verify.disabled = not _opened or not _inspected or _passed
		_app_content.add_child(verify)
		if _verified:
			_pc_card("HELP DESK RESPONSE", "This request is not authorized. Do not send a password, open the file, or follow its login link.")
		else:
			_app_content.add_child(UI.label("Inspect the message details before checking the request.", 22, UI.MUTED))
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_app_content.add_child(row)
	_search = LineEdit.new()
	_search.name = "DirectorySearch"
	_search.placeholder_text = "Search department"
	_search.text = _query
	_search.size_flags_horizontal = SIZE_EXPAND_FILL
	_search.custom_minimum_size.y = 56
	_search.add_theme_font_override("font", UI.FONT)
	_search.add_theme_font_size_override("font_size", 26)
	_search.text_changed.connect(func(value: String) -> void: _query = value)
	_search.text_submitted.connect(_search_directory)
	row.add_child(_search)
	row.add_child(UI.button("Search", func() -> void: _search_directory(_query)))
	if _directory_found:
		_pc_card("UNIVERSITY IT / VERIFIED STAFF", "Official domain: @" + OFFICIAL_DOMAIN + "\nContact: helpdesk@" + OFFICIAL_DOMAIN)
		_app_content.add_child(UI.button("Compare in Evidence", _open_app.bind("Evidence"), true))
	else:
		_app_content.add_child(UI.label("Search for University IT, the department named in the email.", 22, UI.MUTED))

func _pc_browser() -> void:
	var destination: String = "No destination supplied in this case"
	var expression: RegEx = RegEx.new()
	expression.compile("(?:https?://[a-zA-Z0-9.-]+(?:/[a-zA-Z0-9_./-]*)?|[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}/[a-zA-Z0-9_./-]+)")
	var match_url: RegExMatch = expression.search(str(_data.scenario))
	if match_url != null:
		destination = match_url.get_string()
	if _investigation:
		destination = "northbridge-edu.example/policy"
	var address: LineEdit = LineEdit.new()
	address.text = destination
	address.editable = false
	address.custom_minimum_size.y = 54
	address.add_theme_font_override("font", UI.FONT)
	address.add_theme_font_size_override("font_size", 24)
	_app_content.add_child(address)
	_pc_card("LINK PREVIEW / NOT VISITED", "The address above is evidence only. No website is loaded and no login details are requested.")
	_app_content.add_child(UI.button("Attempt to open email link", _unsafe_link if _investigation else _act.bind("unsafe")))
	_app_content.add_child(UI.button("Use saved school contacts instead", _open_app.bind("Directory"), true))

func _pc_files() -> void:
	_app_content.add_child(UI.label("THIS PC  /  MAIL ATTACHMENTS", 24, CYAN))
	if int(_data.get("lesson_index", 0)) != 3:
		_pc_card("FOLDER EMPTY", "This case has no attachment. No files have been downloaded.")
		return
	if not _file_selected:
		var file: Button = UI.button("FINE_NOTICE.PDF.exe", func() -> void:
			_file_selected = true
			_pc.log_action("stat FINE_NOTICE.PDF.exe\nType: executable (.exe)")
			_open_app("File Sandbox")
		)
		file.name = "InspectAttachmentFile"
		file.accessibility_name = "Inspect the properties of FINE_NOTICE.PDF.exe"
		_app_content.add_child(file)
		return
	_pc_card("FINE_NOTICE.PDF.exe", "TYPE: Executable program (.exe)\nSOURCE: Email attachment\nSTATUS: Not executed\n\nThe final extension determines the file type, not the PDF text in its name.")
	var inspect: Button = UI.button("Record file properties", _act.bind("inspect"))
	inspect.disabled = not _opened or _passed
	_app_content.add_child(inspect)
	if not _opened:
		_app_content.add_child(UI.button("Read the related email first", _open_app.bind("Inbox")))
	_app_content.add_child(UI.button("Run attachment", _act.bind("unsafe")))
	_app_content.add_child(UI.button("Verify with school staff", _open_app.bind("Directory"), true))

func _pc_evidence() -> void:
	_pc_card("CASE FILE / " + str(_data.title).to_upper(), "Your findings are kept when you minimize or close an app.")
	for item: Array in [[_opened, "Read the request"], [_inspected, "Inspect its details"], [_verified, "Verify independently"], [_passed, "Report safely"]]:
		_app_content.add_child(UI.label(("[DONE] " if item[0] else "[ ] ") + str(item[1]), 24, SUCCESS if item[0] else UI.MUTED))
	if _inspected:
		_pc_card("RECORDED DETAILS", _finding)
	if _verified:
		_pc_card("TRUSTED RESPONSE", "The request was not authorized. It is ready to report.")
	_app_content.add_child(UI.button("Back to Mail", _open_app.bind("Inbox")))

func _open_app(app: String) -> void:
	if _pc_mode and _started:
		_open_pc_app(app)

func _readability_changed() -> void:
	if is_instance_valid(_pc):
		_pc.set_case_state(_inspected, _verified, _passed)
		for parent: Container in [_pc.body, _pc.actions]:
			for control: Node in parent.find_children("*", "Control", true, false):
				if control is Button:
					PC.style_button(control as Button)
				elif control is Label:
					(control as Label).add_theme_font_override("font", PC.FONT)
				elif control is LineEdit:
					var field: LineEdit = control as LineEdit
					field.add_theme_font_override("font", PC.FONT)
					field.add_theme_stylebox_override("normal", PC.frame_style(PC.INK, PC.EDGE, 8))
					field.add_theme_stylebox_override("read_only", PC.frame_style(PC.INK, PC.EDGE, 8))
					field.add_theme_color_override("font_color", PC.PAPER)
	content_changed.emit()

func _inspect_sender() -> void:
	if _passed or not _opened or _active_app != "Inbox":
		return
	_inspected = true
	_notice("Mail header: " + SENDER + ". Check University IT in Directory.")
	_open_app("Inbox")
	_refresh_evidence()

func _search_directory(query: String) -> void:
	if _passed or _active_app != "Directory":
		return
	_query = query.strip_edges()
	var normalized: String = " ".join(_query.to_lower().split(" ", false))
	if normalized != "university it":
		_notice("No matching department. Search for University IT, the sender's display name.", true)
		return
	_directory_found = true
	_notice("Directory: @" + OFFICIAL_DOMAIN + ". Compare both domains in Evidence.")
	_open_app("Directory")
	_refresh_evidence()

func _refresh_evidence() -> void:
	UI.clear(_evidence)
	_evidence.add_child(UI.label("CASE FILE / EVIDENCE", 24, CYAN))
	_evidence.add_child(UI.label(("[✓]" if _inspected else "[ ]") + " Raw sender\n" + (SENDER if _inspected else "Inspect the email's raw details."), 24))
	_evidence.add_child(UI.label(("[✓]" if _directory_found else "[ ]") + " Trusted directory\n" + ("@" + OFFICIAL_DOMAIN if _directory_found else "Search the school's directory."), 24))
	if _verified:
		_evidence.add_child(UI.label("[✓] Mismatch confirmed\nThe hyphenated domain is not the school's official domain.", 24, SUCCESS))
	elif _inspected and _directory_found:
		_evidence.add_child(UI.label("Compare the exact domains after @. Do they match?", 24, Color("FFB648")))
		_evidence.add_child(UI.button("Same domain", _compare_domains.bind(false)))
		_evidence.add_child(UI.button("Different domains", _compare_domains.bind(true)))
	else:
		_evidence.add_child(UI.label("[ ] Compare both sources\nQuarantine requires evidence, not a guess.", 24, UI.MUTED))
	if _passed:
		# The result action replaces transfer controls, leaving room on phones.
		(_mail_card.get_parent() as Control).hide()
		_quarantine.text = "[✓] QUARANTINED"
		_mail_card.text = "EMAIL CONTAINED"
		_mail_card.disabled = true
		_quarantine.disabled = true
	else:
		_quarantine.text = "QUARANTINE\nDrop email here" if _verified else "QUARANTINE\nEvidence required"
	_readability_changed.call_deferred()

func _compare_domains(mismatch: bool) -> void:
	if _passed or not _inspected or not _directory_found:
		return
	if not mismatch:
		_notice("These domains differ: '-' and '.' are not interchangeable. Compare the exact addresses in the case file.", true)
		return
	_verified = true
	_notice("Mismatch proven. Drag the email into Quarantine, or tap the email and then Quarantine.")
	_refresh_evidence()
	if _pc_mode:
		_open_app("Evidence")

func _select_mail() -> void:
	if _passed:
		return
	_mail_selected = true
	_mail_card.text = "[✓] EMAIL SELECTED\nTap Quarantine to move"
	_notice("Email selected. Quarantine will check your collected evidence before moving it.")

func _get_mail_drag_data(_at: Vector2) -> Variant:
	if _passed:
		return null
	var preview: Label = UI.label("Policy review / University IT", 24, CYAN)
	_mail_card.set_drag_preview(preview)
	return {"kind": "policy_email", "source": self}

func _can_quarantine_drop(_at: Vector2, payload: Variant) -> bool:
	return payload is Dictionary and payload.get("kind") == "policy_email" and payload.get("source") == self and _opened and _inspected and _directory_found and _verified and not _passed

func _drop_quarantine(at: Vector2, payload: Variant) -> void:
	if _can_quarantine_drop(at, payload):
		_complete_investigation()

func _tap_quarantine() -> void:
	if _passed:
		return
	if not _mail_selected:
		_notice("Select the email first, or drag it here after collecting the evidence.", true)
		return
	if not _can_quarantine_drop(Vector2.ZERO, {"kind": "policy_email", "source": self}):
		_notice("Evidence missing. Inspect the sender, search University IT, then compare the two domains.", true)
		return
	_complete_investigation()

func _complete_investigation() -> void:
	if _passed:
		return
	_passed = true
	_task.text = "SYS://SCHOOL-01   /   CASE CLOSED"
	_task.add_theme_color_override("font_color", SUCCESS)
	_pc.result("Message quarantined. The sender used a hyphen where the school domain has a dot. Your evidence is saved in this case.", false)
	_answer_effect.show_result(true, not SettingsService.reduced_motion)
	# Leave native drag handling's source/target alive until the drop has finished.
	_refresh_evidence.call_deferred()
	_open_app.call_deferred("Inbox")
	passed.emit()

func _unsafe_link() -> void:
	_notice("Link blocked by the training sandbox. Verify the sender independently before opening an unexpected policy link.", true)

func _notice(message: String, error: bool = false) -> void:
	if error:
		_pc.result(message, true)
		_answer_effect.show_result(false, not SettingsService.reduced_motion)
	else:
		_pc.log_action(message)
		_answer_effect.reset()
