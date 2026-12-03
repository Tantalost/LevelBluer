extends "res://src/gameplay/decision/advisor_phone.gd"
## Reuses the cream phone shell and chat clock. All destinations are inert text.
var _hold_timer: Timer
var _link_revealed: bool = false
var _short_selected: bool = false
var _event_done: bool = false
var _event_clock: float = 0.0
var _ringing: bool = false
var _username: Label
var _selected_clue: String = ""
var _chat_contact: String = "Jobert"
const HostedVoice: GDScript = preload("res://src/gameplay/decision/story_voice_player.gd")
const RING: String = "v1795425777/levelblue/phone/phone_ring_v1.wav"
const CONNECT: String = "v1795425783/levelblue/phone/phone_connect_v1.wav"
var _call_audio: AudioStreamPlayer
var _call_status: Label
var _call_elapsed: float = 0.0
var _call_connected: bool = false
var _call_scope: String = ""
var _attachment: TextureRect
var _attachment_serial: int = 0
var _attachment_sending: bool = false
var _attachment_clock: float = 0.0

class ShortLink extends Button:
	func _get_drag_data(_at: Vector2) -> Variant:
		if disabled: return null
		var preview: Label = Label.new()
		preview.text = text
		set_drag_preview(preview)
		return {"payout_link":"payout"}

class Expander extends Button:
	signal link_dropped
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return not disabled and data is Dictionary and data.get("payout_link", "") == "payout"
	func _drop_data(_at: Vector2, data: Variant) -> void:
		if _can_drop_data(_at, data): link_dropped.emit()

func _init() -> void:
	Chapter = preload("res://src/gameplay/decision/payout_chapter.gd")

func _ready() -> void:
	super._ready()
	_call_audio = HostedVoice.new()
	_call_audio.duck_music = false
	_call_audio.volume_db = -9.0
	add_child(_call_audio)
	for path: String in [RING,CONNECT]:
		if HostedVoice.cached_stream(path) == null: HostedVoice.download(path)
	_call_audio.finished.connect(func() -> void:
		if _ringing and not _event_done and is_visible_in_tree(): _call_audio.play_clip(RING))
	_hold_timer = Timer.new()
	_hold_timer.one_shot = true
	_hold_timer.wait_time = 0.65
	add_child(_hold_timer)
	_hold_timer.timeout.connect(_reveal_destination)
	visibility_changed.connect(_cancel_hold)

func configure_chapter(next_mode: String, snapshot: Dictionary) -> void:
	_cancel_hold()
	_call_audio.clear_clip()
	_attachment_sending = false
	_attachment_serial += 1
	_call_status = null
	var call_beat: bool = snapshot.get("phase", "") == "day" and Chapter.STORY[int(snapshot.beat)].has("call")
	var scope: String = AuthService.participant_code() + ":" + str(snapshot.get("perk_run",{}).get("id",""))
	if scope != _call_scope:
		_call_elapsed = 0.0
		_previews.erase("payout")
		_call_scope = scope
	_call_connected = call_beat
	if not call_beat: _call_elapsed = 0.0
	_event_done = false
	_event_clock = 0.0
	_ringing = false
	_username = null
	_link_revealed = snapshot.get("revealed", []).has("payout")
	_short_selected = false
	_selected_clue = ""
	_chat_contact = "Jobert" if snapshot.get("phase", "") == "sleep" else str(Chapter.STORY[int(snapshot.beat)].get("contact", "Jobert"))
	super.configure_chapter(next_mode, snapshot)
	if next_mode == "chat": _begin_chat_turn()
	if next_mode == "read" and _event() == "notification":
		notify_phone({"id":"payout_arrival","app":"Mail","sender":"Survey Rewards","preview":str(Chapter.MESSAGES[0].subject)})

func _event() -> String:
	return str(Chapter.STORY[int(state.get("beat", 0))].get("event", ""))

func _process(delta: float) -> void:
	super._process(delta)
	if not _locked and is_visible_in_tree():
		if _call_connected:
			_call_elapsed += delta
			if is_instance_valid(_call_status): _call_status.text = "CONNECTED · %02d:%02d" % [int(_call_elapsed) / 60,int(_call_elapsed) % 60]
		if _attachment_sending:
			_attachment_clock += delta
			if is_instance_valid(_attachment):
				_attachment.modulate.a = 1.0 if _reduced_motion() else lerpf(0.55,1.0,minf(_attachment_clock / 0.4,1.0))
			if _attachment_clock >= (0.05 if _reduced_motion() else 0.45): _finish_attachment()
	if _locked or not is_visible_in_tree() or _app != "mail" or mode != "read" or _event() != "interrupt" or _event_done or _ringing: return
	_event_clock += delta
	if is_instance_valid(_username): _username.text = "Username: " + "john_demo".left(mini(9, int(_event_clock * 4))) + "\nPassword: [not entered]"
	if is_instance_valid(_hands): _hands.typing = first_person
	if _event_clock >= 1.8:
		_ringing = true
		_hands.typing = false
		_call_audio.play_clip(RING)
		_render()

func _render() -> void:
	if not is_instance_valid(_content): return
	_cancel_hold()
	if mode == "chat" or _app == "home":
		super._render()
		return
	UI.clear(_content)
	if is_instance_valid(_chat_footer):
		_chat_footer.get_parent().remove_child(_chat_footer)
		_chat_footer.queue_free()
	_chat_footer = null
	_chat_send = null
	match mode:
		"read": _payout_story()
		"call": _show_call(false)
		"reveal": _link_inspection()
		"expand": _link_expander()
		"flaws": _flaw_hunt()
	if not _notice_text.is_empty(): _ink(_notice_text)
	_refresh()
	_metrics()
	view_changed.emit()

func _payout_story() -> void:
	match _event():
		"notification":
			_ink("✉ MAIL · JUST NOW\nSurvey Rewards\nYour payout is ready.")
			_action("OPEN EMAIL", _complete_event)
		"email", "open_link":
			var entry: Dictionary = Chapter.MESSAGES[0]
			_ink(str(entry.subject))
			_ink("FROM / " + str(entry.sender))
			_ink(str(entry.body))
			_ink("Verify your e-wallet\n" + Chapter.DISPLAY_URL)
			_action("VERIFY YOUR E-WALLET" if _event() == "open_link" else "KEEP EMAIL / CONTINUE", _complete_event)
		"interrupt":
			if _ringing or _event_done:
				_show_call(not _event_done)
			else:
				_login_snapshot(_content)
				_ink("Practice · scripted entry")
		"screenshot":
			_show_attachment()
	if _event_done: _ink("✓ " + ("Screenshot sent to Jobert" if _event() == "screenshot" else "Continue the conversation"))

func _show_call(incoming: bool) -> void:
	var entry: Dictionary = {"portrait":"chapter1_jobert"}
	var portrait: Texture2D = _contact_display(entry).get("portrait") as Texture2D
	_call_status = AppViews.call_view(_content,"Jobert",portrait,incoming,_complete_event)
	if incoming and get_viewport_rect().size.y * get_viewport().get_final_transform().get_scale().y >= 500: _ink("Typing stopped. Nothing was submitted.")

func _show_attachment() -> void:
	var bubble: PanelContainer = UI.panel(_content,Color("153B37"))
	bubble.name = "AttachmentBubble"
	var body: VBoxContainer = UI.column(bubble,8)
	var heading: Label = _ink("John · Login page",body)
	heading.add_theme_color_override("font_color",Color("F3ECD6"))
	_attachment = AppViews.attachment(body,_previews.get("payout") as Texture2D)
	var receipt: Label = _ink("Sent · Just now" if _event_done else "Sending…" if _attachment_sending else "Attachment ready to send",body)
	receipt.add_theme_color_override("font_color",Color("8FF0E6"))
	if not _event_done:
		var send: Button = _action("SEND SCREENSHOT",_send_attachment)
		send.name = "SendAttachment"
		send.disabled = _locked or _attachment_sending or _attachment.texture == null
	if _attachment.texture == null: _prepare_attachment.call_deferred(_attachment_serial)

func _prepare_attachment(serial: int) -> void:
	if serial != _attachment_serial or not is_inside_tree(): return
	if is_instance_valid(_capture_view): return
	_capture_view = SubViewport.new()
	_capture_view.size = Vector2i(640,640)
	_capture_view.disable_3d = true
	_capture_view.gui_disable_input = true
	_capture_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_capture_view)
	var page_root: VBoxContainer = VBoxContainer.new()
	_capture_view.add_child(page_root)
	page_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_login_snapshot(page_root)
	for index: int in 2: await get_tree().process_frame
	if serial != _attachment_serial or not is_instance_valid(_capture_view): return
	_capture_view.size.y = ceili(page_root.get_child(0).get_combined_minimum_size().y)
	for index: int in 2: await get_tree().process_frame
	if serial != _attachment_serial or not is_instance_valid(_capture_view): return
	await RenderingServer.frame_post_draw
	if serial != _attachment_serial or not is_instance_valid(_capture_view): return
	var image: Image = _capture_view.get_texture().get_image()
	_previews["payout"] = ImageTexture.create_from_image(image)
	_capture_view.queue_free()
	_capture_view = null
	if mode == "read" and _event() == "screenshot": _render()

func _send_attachment() -> void:
	if _locked or _event_done or _attachment_sending or not _previews.has("payout"): return
	phone_gesture("send")
	_attachment_sending = true
	_attachment_clock = 0.0
	_render()

func _finish_attachment() -> void:
	_attachment_sending = false
	_add("captures","payout")
	_complete_event()

func _complete_event() -> void:
	if _locked or _event_done: return
	if _event() == "interrupt":
		_call_audio.clear_clip()
		_ringing = false
		_call_connected = true
		_call_audio.play_clip(CONNECT)
	_event_done = true
	_add("read", "payout")
	AudioManager.play_sfx("ui_confirm")
	_render()
	phase_finished.emit()

func _build_chat() -> void:
	super._build_chat()
	if _chat_stage == "done": _chat_status.text = "Private conversation · " + _chat_contact

func _begin_chat_turn() -> void:
	if _chat_index < chat_entries.size() and chat_entries[_chat_index].has("channel"):
		_chat_contact = str(chat_entries[_chat_index].channel)
		_chat_history.clear()
		AudioManager.play_sfx("ui_notification")
	super._begin_chat_turn()

func _success(text: String) -> void:
	var panel: PanelContainer = UI.panel(_content, PHONE_PAPER.lerp(Color("33D17A"), 0.16))
	panel.add_theme_stylebox_override("panel", UI.box(PHONE_PAPER.lerp(Color("33D17A"), 0.16), Color("33D17A"), 16))
	_ink("✓ " + text, panel)

func _link_inspection() -> void:
	_ink("Hold, hover or focus on the displayed link. No website will open.")
	var link: Button = _action(Chapter.DISPLAY_URL, func() -> void: pass)
	link.name = "InspectLink"
	link.button_down.connect(_start_hold)
	link.button_up.connect(_cancel_hold)
	link.mouse_entered.connect(_start_hold)
	link.mouse_exited.connect(_cancel_hold)
	link.focus_entered.connect(_start_hold)
	link.focus_exited.connect(_cancel_hold)
	if _link_revealed:
		if phase_ready():
			_success("MISMATCH SAVED\nDisplayed: " + Chapter.DISPLAY_URL + "\nActual: " + Chapter.SHORT_URL + "\nThe displayed text is not the destination.")
			_action("CONTINUE TO EXPAND LINK", _finish_phase)
		else:
			_ink("ACTUAL LINK\n" + Chapter.SHORT_URL)
			_action("MARK ADDRESS MISMATCH", _mark_mismatch)

func _start_hold() -> void:
	if _locked or mode != "reveal" or _link_revealed or _app != "mail" or not is_visible_in_tree(): return
	if is_instance_valid(_hold_timer) and _hold_timer.is_stopped(): _hold_timer.start()

func _cancel_hold() -> void:
	if is_instance_valid(_hold_timer): _hold_timer.stop()

func _reveal_destination() -> void:
	if _locked or mode != "reveal" or not is_visible_in_tree() or _app != "mail": return
	_link_revealed = true
	_render()

func _mark_mismatch() -> void:
	if _locked or not _link_revealed or mode != "reveal": return
	_add("revealed", "payout")
	AudioManager.play_sfx("ui_confirm")
	_render()

func _link_expander() -> void:
	_ink("Drag the shortened link into the box, or select it and tap the box.")
	var link: ShortLink = ShortLink.new()
	link.name = "ShortLink"
	link.text = ("SELECTED / " if _short_selected else "") + Chapter.SHORT_URL
	_style_header_button(link)
	_content.add_child(link)
	link.pressed.connect(func() -> void:
		if not _locked:
			_short_selected = true
			_render())
	var target: Expander = Expander.new()
	target.name = "ExpandTarget"
	target.text = "EXPAND LINK\nDrop here / Tap after selecting"
	_style_header_button(target)
	_content.add_child(target)
	target.link_dropped.connect(_expand_link)
	target.pressed.connect(func() -> void:
		if _short_selected: _expand_link())
	if phase_ready():
		_success("DESTINATION REVEALED\n" + Chapter.DESTINATION + "\nShort links hide the destination. Shortening alone does not prove a scam.")
		_action("INSPECT LOGIN SCREENSHOT", _finish_phase)

func _expand_link() -> void:
	if _locked or mode != "expand": return
	_add("expanded", "payout")
	AudioManager.play_sfx("ui_confirm")
	_render()

func _hotspot(text: String, id: String, parent: Control) -> Button:
	var found: bool = state.hotspots.has(id)
	var button: Button = _action(("✓ " if found else "") + text, _find_clue.bind(id))
	button.name = "Hotspot_" + id
	button.reparent(parent)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if id in ["security", "http"]: button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.add_theme_font_override("font", ThemeDB.fallback_font)
	for font_state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(font_state, INK)
	button.accessibility_name = text + (", discovered" if found else ", inspect")
	if id != "spelling":
		for style: String in ["normal","hover","pressed","focus"]:
			button.add_theme_stylebox_override(style, UI.box(Color.WHITE, Color("8aa9a3") if style != "normal" else Color.WHITE, 6))
	if found:
		for style: String in ["normal","hover","pressed","focus"]:
			button.add_theme_stylebox_override(style, UI.box(PHONE_PAPER.lerp(Color("33D17A"), 0.16), Color("33D17A"), 12))
	return button

func _login_snapshot(parent: Control) -> void:
	var page: PanelContainer = UI.panel(parent, Color.WHITE)
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	var snapshot: VBoxContainer = UI.column(page, 8)
	var bar: HBoxContainer = HBoxContainer.new()
	snapshot.add_child(bar)
	_hotspot("ⓘ", "security", bar).accessibility_name = "Connection information: no secure indicator. Inspect."
	_hotspot("http://", "http", bar)
	var domain: Button = _hotspot("pocket-wallet-verify.example/login", "domain", snapshot)
	domain.add_theme_font_size_override("font_size", 18)
	var logo: Button = _hotspot("PocketWallet", "logo", snapshot)
	logo.add_theme_color_override("font_shadow_color", Color(0.1, 0.2, 0.2, 0.5))
	logo.add_theme_constant_override("shadow_offset_x", 2)
	logo.add_theme_constant_override("shadow_offset_y", 1)
	_ink("Sign in to receive your payout", snapshot)
	var fields: PanelContainer = UI.panel(snapshot, Color("f2f4f3"))
	_username = _ink("Username: john_d…\nPassword: [not entered]", fields)
	_hotspot("LOGN IN", "spelling", snapshot)

func _flaw_hunt() -> void:
	_ink("Find 3 of 5 clues · Tap suspicious parts of this frozen page.")
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	_content.add_child(columns)
	_login_snapshot(columns)
	var notes: VBoxContainer = UI.column(columns, 14)
	notes.size_flags_horizontal = SIZE_EXPAND_FILL
	_ink("%d / 5 CLUES FOUND" % state.hotspots.size(), notes)
	_ink(Chapter.CLUES.get(_selected_clue, "Inspect the address bar, branding and button. Select a discovered clue again to reread its explanation."), notes)
	if state.hotspots.size() >= 3:
		_ink("KEY FINDINGS REVIEW\n" + Chapter.DESTINATION + "\n\nKnown wallet: pocketwallet.example\nThis page uses a different domain and HTTP. Do not enter login details. HTTPS alone would not prove it is genuine.\n\nHTTP and the missing secure indicator describe the same issue.", notes)
		if not state.reviewed:
			var save: Button = _action("REVIEWED / SAVE PAGE EVIDENCE", _review_findings)
			save.reparent(notes)
		else:
			_success("PAGE EVIDENCE SAVED\nOdd domain and insecure HTTP connection. No login was submitted.")
			_action("CONTINUE TO EXHIBIT", _finish_phase)

func _find_clue(id: String) -> void:
	if _locked or mode != "flaws" or not Chapter.CLUES.has(id): return
	if not state.has("hotspot_order"): state.hotspot_order = []
	if id not in state.hotspot_order: state.hotspot_order.append(id)
	_selected_clue = id
	_add("hotspots", id)
	AudioManager.play_sfx("ui_confirm")
	_render()

func _review_findings() -> void:
	if _locked or mode != "flaws" or state.hotspots.size() < 3: return
	state.reviewed = true
	_add("captures", "payout")
	evidence_changed.emit(state.duplicate(true))
	_render()

func _refresh() -> void:
	super._refresh()
	if state.is_empty(): return
	# Story chats finish through the shared footer; hiding it strands the beat.
	_nav.visible = mode == "chat" and phase_ready()
	if _nav.visible:
		_close.accessibility_name = "Continue the story"
		_close.tooltip_text = "Continue the story"
	_status.visible = mode in ["read","chat","call"]
	if mode not in Chapter.TASKS: _title.visible = true
	_title.text = _chat_contact + " / Private chat" if mode == "chat" else "✉ Mail / " + {"read":"Survey Rewards", "reveal":"Inspect Link", "expand":"Expand Link", "flaws":"Login Screenshot"}.get(mode, "Payout")
	_title.add_theme_color_override("font_color", INK)
	if mode == "call" or (mode == "read" and _event() == "interrupt" and (_ringing or _event_done)): _title.text = "Phone"
	if mode == "read" and _event() == "screenshot": _title.text = "Messages / Jobert"
	var send: Button = _content.find_child("SendAttachment",true,false) as Button
	if send != null: send.disabled = _locked or _attachment_sending or not _previews.has("payout")
	if first_person: _first_person_metrics()

func _fit_shell() -> void:
	super._fit_shell()
	if is_instance_valid(_shell) and mode in ["read", "chat", "call"] and _app == "mail":
		var ui_scale: float = maxf(0.25,get_viewport().get_final_transform().get_scale().y)
		var footer: float = _close.custom_minimum_size.y + 18 / ui_scale if _nav.visible else 10 / ui_scale
		_shell.size.y = maxf(100, size.y - footer)
		if is_instance_valid(_chat_footer): _chat_draft.custom_minimum_size.y = 64 / ui_scale
	# Keep the shared upright phone used by Chapters 1 and 2.
	# Scale the captured page inside the app without changing the handset.
	if mode == "read" and _event() == "screenshot" and is_instance_valid(_attachment):
		var physical: float = maxf(0.25,get_viewport().get_final_transform().get_scale().y)
		_attachment.custom_minimum_size.y = clampf(size.y * physical - 220,64,180) / physical

	if not is_instance_valid(_shell) or mode not in Chapter.TASKS or _app != "mail": return
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	var frame: StyleBoxEmpty = _shell.get_theme_stylebox("panel") as StyleBoxEmpty
	var padding: float = (40.0 if _title.visible else 28.0) / physical
	(_title.get_parent() as VBoxContainer).add_theme_constant_override("separation", ceili(18 / physical))
	for edge: String in ["left","right","top","bottom"]: frame.set("content_margin_" + edge, padding)
	var width: float = minf(size.x - 16, 1140 / physical)
	_shell.position = Vector2((size.x - width) * 0.5, 0)
	_shell.size = Vector2(width, minf(size.y - 8, _content.get_combined_minimum_size().y + (_title.get_combined_minimum_size().y + 16 / physical if _title.visible else 0.0) + padding * 2))
	(_content.get_parent() as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_shell.queue_redraw()

func _metrics() -> void:
	super._metrics()
	if first_person:
		_first_person_metrics()
		return
	if mode not in Chapter.TASKS: return
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	_title.visible = get_viewport_rect().size.y * physical >= 500
	for node: Node in _content.find_children("*", "Label", true, false):
		(node as Label).add_theme_font_size_override("font_size", ceili(18 / physical))
	for node: Node in _content.find_children("*", "Button", true, false):
		(node as Button).custom_minimum_size.y = 48 / physical
		(node as Button).add_theme_font_size_override("font_size", ceili(18 / physical))

func phase_ready() -> bool:
	match mode:
		"call": return true
		"read": return _event_done
		"chat": return _chat_stage == "done"
		"reveal": return state.get("revealed", []).has("payout")
		"expand": return state.get("expanded", []).has("payout")
		"flaws": return state.get("hotspots", []).size() >= 3 and state.get("reviewed", false)
	return false

func set_locked(value: bool) -> void:
	if value: _cancel_hold()
	if is_instance_valid(_call_audio): _call_audio.suspend_clip(value)
	super.set_locked(value)

func stop() -> void:
	_cancel_hold()
	_attachment_serial += 1
	_attachment_sending = false
	_ringing = false
	_call_connected = false
	if is_instance_valid(_call_audio): _call_audio.clear_clip()
	super.stop()
