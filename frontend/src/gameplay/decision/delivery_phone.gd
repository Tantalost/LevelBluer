extends "res://src/gameplay/decision/survey_phone.gd"
## SMS activity inside the existing phone shell. No URL or credential submission.
var _hold: Timer
var _hold_progress: ProgressBar
var _notice: bool = false
var _selected_link: bool = false
var _order_open: bool = false
var _feedback_text: String = ""
var _feedback_error: bool = false

class LinkChip extends Button:
	func _get_drag_data(_at: Vector2) -> Variant:
		if disabled: return null
		var preview: Label = Label.new()
		preview.text = "Saved delivery link"
		set_drag_preview(preview)
		return {"delivery_link":true}

class ExpandTarget extends Button:
	signal link_received
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return not disabled and data is Dictionary and data.get("delivery_link", false) == true
	func _drop_data(_at: Vector2, _data: Variant) -> void:
		link_received.emit()

func _init() -> void:
	Chapter = preload("res://src/gameplay/decision/delivery_chapter.gd")

func _ready() -> void:
	super._ready()
	_hold = Timer.new()
	_hold.one_shot = true
	_hold.wait_time = 0.7
	add_child(_hold)
	_hold.timeout.connect(_reveal)

func configure_chapter(next_mode: String, snapshot: Dictionary) -> void:
	_cancel_hold()
	_notice = next_mode == "read" and not snapshot.read.has("parcel")
	_selected_link = false
	_order_open = false
	_feedback_text = ""
	_feedback_error = false
	super.configure_chapter(next_mode, snapshot)
	(_content.get_parent() as ScrollContainer).scroll_vertical = 0
	if _notice:
		notify_phone({"id":"parcel", "app":"Messages", "sender":"Parcel Update", "preview":"You have a delivery message.", "duration":2.0})
	elif next_mode == "epilogue":
		notify_phone({"id":"wallet_code", "app":"Messages", "sender":"Wallet", "preview":"Security code received.", "duration":2.0})

func _process(delta: float) -> void:
	super._process(delta)
	if is_instance_valid(_hold_progress) and is_instance_valid(_hold):
		_hold_progress.value = 1.0 - _hold.time_left / _hold.wait_time if not _hold.is_stopped() else 0.0

## Cards stay in the shared phone's scroll area; the chapter controller owns evidence.
func _card(kicker: String, title: String, body: String, tone: String = "message") -> PanelContainer:
	var panel: PanelContainer = UI.panel(_content)
	panel.name = "Delivery" + tone.capitalize()
	var surface: Color = Color("e7eef1")
	var edge: Color = Color("b8cbd0")
	if tone == "receipt":
		surface = Color("f3ecd6")
		edge = Color("c8b78e")
	elif tone == "success":
		surface = Color("dcefe2")
		edge = Color("33d17a")
	elif tone == "feedback":
		surface = Color("f9e2df")
		edge = Color("ff5c5c")
	var style: StyleBoxFlat = UI.box(surface,edge,12)
	style.set_corner_radius_all(12)
	if tone == "message": style.corner_radius_top_left = 2
	panel.add_theme_stylebox_override("panel",style)
	var words: VBoxContainer = UI.column(panel,8)
	for part: Dictionary in [{"text":kicker,"pixels":13},{"text":title,"pixels":18},{"text":body,"pixels":16}]:
		if str(part.text).is_empty(): continue
		var label: Label = UI.label(str(part.text),24,INK)
		label.set_meta("delivery_pixels",int(part.pixels))
		words.add_child(label)
	return panel

func _sms() -> void:
	_card("PARCEL UPDATE · UNKNOWN SENDER",str(Chapter.MESSAGES[0].body),"Today · 12:15")

func _render() -> void:
	if not is_instance_valid(_content): return
	UI.clear(_content)
	_hold_progress = null
	var feedback: PanelContainer = null
	if mode == "epilogue":
		_card("NEW MESSAGE · WALLET","Security code received","I didn't request a code.")
	elif _notice:
		_card("NEW TEXT MESSAGE","Parcel Update","You have a delivery message.")
		_action("Open message", _open_notice)
	elif mode == "read":
		_sms()
		_card("LINK IN MESSAGE","Track delivery",Chapter.SHORT_URL,"link")
		_action("Keep message", _read_message)
	elif mode == "reveal":
		_sms()
		if not state.flags.is_empty():
			_card("INSPECTION SAVED","Link address",Chapter.SHORT_URL,"success")
		else:
			var link: Button = _action("Track delivery · Hold", func() -> void: pass)
			link.button_down.connect(_start_hold)
			link.button_up.connect(_cancel_hold)
			link.mouse_exited.connect(_cancel_hold)
			link.gui_input.connect(_hold_input)
			_hold_progress = ProgressBar.new()
			_hold_progress.max_value = 1.0
			_hold_progress.show_percentage = false
			_hold_progress.custom_minimum_size.y = 6
			_content.add_child(_hold_progress)
			_action("Inspect link", _reveal)
			_activity_text("Hold the link, or tap Inspect. The page stays closed.")
	elif mode == "expand":
		if not state.domains.is_empty():
			_card("DESTINATION SAVED","Payment page",Chapter.DESTINATION,"success")
			_activity_text("The address requests payment. Check the order separately.")
		else:
			_card("SAVED FROM THE TEXT","Shortened address",Chapter.SHORT_URL,"link")
			var chip: LinkChip = LinkChip.new()
			chip.name = "SavedDeliveryLink"
			chip.text = "Link selected" if _selected_link else "Select saved link"
			chip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_content.add_child(chip)
			chip.pressed.connect(_select_link)
			var target: ExpandTarget = ExpandTarget.new()
			target.name = "ExpandDestination"
			target.text = "Expand destination"
			target.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_content.add_child(target)
			target.pressed.connect(_expand_selected)
			target.link_received.connect(_expand_drop)
			_activity_text("Select, then expand. You can also drag the saved link onto Expand.")
	elif mode == "verify":
		if not state.captures.is_empty():
			_card("COMPARISON SAVED","No extra fee","My order: paid, out for delivery.\nText message: pay another ₱18.","success")
			_activity_text("The independently opened order does not support this request.")
		elif not _order_open:
			_sms()
			_action("Open my order", _open_order)
			_activity_text("Use the parcel app you already know.")
		else:
			_card("PARCEL APP · MY ORDER","Event materials","Paid\nOut for delivery\nExtra delivery fee: none\n" + Chapter.KNOWN_URL,"receipt")
			_card("COMPARE WITH THE TEXT","Pay ₱18 to reschedule today.","What should I do?")
			_action("Pay ₱18", _wrong_choice)
			_action("Don't pay", _confirm_order)
	if not _feedback_text.is_empty():
		feedback = _card("CHECK THE REQUEST","",_feedback_text,"feedback" if _feedback_error else "note")
	_refresh()
	_metrics()
	if feedback != null:
		_scroll_feedback.call_deferred(feedback)

func _scroll_feedback(panel: PanelContainer) -> void:
	if is_instance_valid(panel) and _content.is_ancestor_of(panel):
		(_content.get_parent() as ScrollContainer).ensure_control_visible(panel)

func _fit_shell() -> void:
	super._fit_shell()
	if not is_inside_tree() or not is_instance_valid(_shell): return
	var physical: float = maxf(.25,get_viewport().get_final_transform().get_scale().y)
	var frame: StyleBoxEmpty = _shell.get_theme_stylebox("panel") as StyleBoxEmpty
	frame.content_margin_left = 30 / physical
	frame.content_margin_right = 30 / physical

func _metrics() -> void:
	super._metrics()
	if not is_instance_valid(_content): return
	var physical: float = maxf(.25,get_viewport().get_final_transform().get_scale().y)
	for node: Node in _content.find_children("*","Label",true,false):
		(node as Label).add_theme_font_size_override("font_size",ceili(float(node.get_meta("delivery_pixels",16)) / physical))
	for node: Node in _content.find_children("*","Button",true,false):
		(node as Button).add_theme_font_size_override("font_size",ceili(16 / physical))
		(node as Button).custom_minimum_size.y = 48 / physical
	_title.add_theme_font_size_override("font_size",ceili(18 / physical))
	_status.add_theme_font_size_override("font_size",ceili(13 / physical))

func _hold_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag or (event is InputEventScreenTouch and not event.pressed): _cancel_hold()

func _refresh() -> void:
	super._refresh()
	_title.text = "My order" if mode == "verify" and _order_open else "Messages"
	_status.text = "12:15  •  LTE  ▰"
	_status.visible = true
	_nav.visible = phase_ready()
	_close.text = "Continue"
	_close.disabled = _locked or not phase_ready()
	if mode == "epilogue": _title.text = "Wallet alert"

func _notification_opened(data: Dictionary) -> void:
	if mode == "read" and str(data.get("id","")) == "parcel": _open_notice()

func _open_notice() -> void:
	if _locked: return
	_notice = false
	AudioManager.play_sfx("ui_click")
	_render()

func _read_message() -> void:
	if _locked: return
	_add("read", "parcel")
	_finish_phase()

func _start_hold() -> void:
	if not _locked and mode == "reveal": _hold.start()

func _cancel_hold() -> void:
	if is_instance_valid(_hold): _hold.stop()

func _reveal() -> void:
	_cancel_hold()
	if _locked or mode != "reveal" or not state.flags.is_empty() or not is_visible_in_tree(): return
	_add("flags", "parcel")
	_render()

func _select_link() -> void:
	if _locked: return
	_selected_link = true
	_render()

func _expand_selected() -> void:
	if _locked: return
	if not _selected_link:
		show_feedback("Tap the saved link first, then tap Expand.",true)
		return
	_expand_drop()

func _expand_drop() -> void:
	if _locked or mode != "expand" or not state.domains.is_empty(): return
	_add("domains", "parcel")
	_feedback_text = ""
	_render()

func _open_order() -> void:
	if _locked: return
	_order_open = true
	_render()

func _wrong_choice() -> void:
	if _locked or not _order_open or not state.captures.is_empty(): return
	state.mistakes = int(state.mistakes) + 1
	evidence_changed.emit(state.duplicate(true))
	show_feedback("The amount does not verify the recipient. Your paid order requests no extra fee. Compare the two requests before paying.",true)

func _confirm_order() -> void:
	if _locked or not _order_open or mode != "verify" or not state.captures.is_empty(): return
	_add("captures", "parcel")
	_feedback_text = ""
	_render()

func show_feedback(text: String, incorrect: bool = false) -> void:
	_feedback_text = text
	_feedback_error = incorrect
	_render()

func phase_ready() -> bool:
	if mode == "epilogue": return true
	var field: String = {"read":"read","reveal":"flags","expand":"domains","verify":"captures"}.get(mode, "")
	return not field.is_empty() and (state.get(field, []) as Array).has("parcel")

func _close_app() -> void:
	_finish_phase()

func set_locked(value: bool) -> void:
	if value: _cancel_hold()
	super.set_locked(value)

func stop() -> void:
	_cancel_hold()
	super.stop()
