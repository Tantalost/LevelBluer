extends SceneTree
const Case: GDScript = preload("res://src/gameplay/decision/advisor_chapter.gd")
const Survey: GDScript = preload("res://src/gameplay/decision/survey_chapter.gd")
const Perks: GDScript = preload("res://src/gameplay/decision/story_perks.gd")
const TIMEOUT_SEC: float = 240.0
const LABEL: String = "ADVISOR_CHAPTER_CHECKS"
var failures: int = 0
var screen: Control
var finished: bool = false
var script_errors: ScriptErrors = ScriptErrors.new()

## Runtime script errors abort only the failing call, so they are counted as failures explicitly.
class ScriptErrors extends Logger:
	var count: int = 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT: count += 1

func _initialize() -> void:
	OS.add_logger(script_errors)
	create_timer(TIMEOUT_SEC).timeout.connect(func() -> void:
		if finished: return
		failures += 1
		push_error("Verifier did not finish within %d s" % int(TIMEOUT_SEC))
		_finish())
	_run.call_deferred()

func _finish() -> void:
	if finished: return
	finished = true
	OS.remove_logger(script_errors)
	check(script_errors.count == 0, "No script errors during the run (%d)" % script_errors.count)
	print(LABEL + " failures=" + str(failures))
	quit(1 if failures else 0)

func _process(_delta: float) -> bool:
	if is_instance_valid(screen) and screen.is_node_ready():
		screen._backgrounded = false
		screen._apply_pause()
	return false

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
	else:
		print("PASS: " + message)

func settle() -> void:
	for index: int in 12: await process_frame

func capture(label: String) -> void:
	if "--render" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/chapter2_" + label + ".png")

func finish_beat() -> void:
	var beat: int = screen.state.beat
	for index: int in 40:
		screen._advance()
		if screen.state.beat != beat or screen._revealing or screen._time_waiting: return
	check(false, "Story beat advances: %d" % beat)

func _run() -> void:
	root.size = Vector2i(1280,720)
	var player: Node = root.get_node("PlayerManager")
	var auth: Node = root.get_node("AuthService")
	var settings: Node = root.get_node("SettingsService")
	var original: Dictionary = player.get_save_data()
	player.story_performance = {}
	player.story_paid = {}
	player.story_reward_claims = {}
	auth._signed_in = false
	player.reset_to_defaults()
	player.lesson_progress = {"mod_01":1}
	settings.text_speed = "instant"
	settings.reduced_motion = true
	check(player.begin_story_attempt(Case.ID, false, false).is_empty(), "Chapter 2 cannot bypass Chapter 1")
	var first: Dictionary = Survey.fresh()
	for entry: Dictionary in Survey.MESSAGES:
		first.read.append(entry.id)
		first.sorted.append(entry.id)
	for field: String in ["flags","domains","captures"]: first[field] = Survey.suspicious_ids()
	first.sealed = true
	first.completed = true
	player.save_survey_chapter(first, false)
	var first_record: String = JSON.stringify(player.chapter_progress[Survey.ID])
	check(not player.story_unlocked(Case.ID), "Chapter 2 stays locked until Lesson 2 is cleared")
	player.lesson_progress = {"mod_01":2}
	check(player.story_unlocked(Case.ID), "Chapter 1 unlocks Chapter 2")
	check(not player.story_unlocked("mod_01_ch_03"), "Chapter 3 remains unavailable")
	player.owned_perks = Perks.ids(["recap","perspective","reference"])
	player.perk_loadout = Perks.ids(["perspective","reference"],2)
	var assets: Node = root.get_node("AssetManager")
	assets._ensure_assets_dir()
	for entry: Dictionary in assets._school_story_catalog():
		if entry.asset_id not in ["chapter2_john_exhausted","chapter2_empty_clubroom"]: continue
		check((await assets._sync_entry(entry)) in ["downloaded","cached","local"],"Hosted chapter artwork downloads " + str(entry.asset_id))
		check(assets.get_texture(entry.asset_id) != null,"Hosted chapter artwork decodes in Godot " + str(entry.asset_id))
	screen = load("res://src/ui/screens/deploy/survey_chapter_screen.tscn").instantiate()
	var voice_stub: GDScript = GDScript.new()
	voice_stub.source_code = """extends "res://src/gameplay/decision/story_voice_player.gd"
var block_finish: bool = false
func play_clip(_path: String) -> void:
	pass
func pending_or_playing() -> bool:
	return block_finish
"""
	check(voice_stub.reload() == OK,"Voice timing fixture compiles")
	screen._voice.free()
	screen._voice = voice_stub.new()
	root.add_child(screen)
	screen.on_enter({"test":true,"chapter_id":Case.ID})
	await settle()
	check(screen._caption.text.contains("Four days"), "Chapter 2 opening caption")
	await capture("opening")
	# Walk every authored beat through the same screen, including the actual chat clock.
	for beat_index: int in Case.STORY.size():
		check(screen.state.beat == beat_index, "Sequential story beat")
		var beat: Dictionary = Case.STORY[beat_index]
		if beat.has("caption"):
			check(not screen._phone.visible, "Phone stays hidden during anonymous caption")
			screen._advance()
		if beat_index == 0:
			check(screen._cast.john.texture is AtlasTexture and screen._cast.john.texture.atlas == assets.get_texture("chapter2_john_exhausted"),"Opening uses exhausted John")
			await settle()
			await capture("exhausted")
		if beat_index == 20:
			check(screen._bg.texture == assets.get_texture("chapter2_empty_clubroom") and not screen._cast_stage.visible,"Empty clubroom art has no duplicate John")
			await settle()
			await capture("empty_clubroom")
		if beat.get("mail", false):
			await settle()
			if beat_index == 1:
				check(screen._phone._lead_in == "notification", "Email arrives as a notification before opening")
				check(root.get_node("AudioManager")._sounds.has("ui_notification"), "Notification sound is available")
				check(not screen._phone.phase_ready(), "Notification cannot count as reading the email")
				await capture("notification")
				screen._phone.set_locked(true)
				screen._phone._open_notification()
				check(screen._phone._lead_in == "notification", "Paused notification cannot open")
				screen._phone.set_locked(false)
				screen._phone._content.find_child("OpenNotification", true, false).pressed.emit()
				check(screen._phone._lead_in.is_empty(), "Tapping notification opens email")
				await settle()
				await capture("advisor_email")
			screen._phone._add("read", str(beat.email))
		if beat.get("chat", false):
			screen._sentence = screen._sentences.size() - 1
			screen._show_sentence()
			screen._chat_started = true
			screen._open_chat(screen._seq)
			if beat.chat_id == "private":
				settings.reduced_motion = false
				check(screen._phone._lead_in == "contacts", "Private message begins in Contacts")
				screen._phone._tick_chat(20.0)
				check(screen._phone._chat_history.is_empty(), "No messages arrive while selecting a contact")
				screen._phone.set_locked(true)
				screen._phone._tick_lead_in(5.0)
				screen._phone._select_jobert()
				check(screen._phone._lead_elapsed == 0.0 and screen._phone._lead_in == "contacts", "Contacts pause with menu")
				screen._phone.set_locked(false)
				await settle()
				screen._phone._tick_lead_in(2.0)
				check((screen._phone._content.get_parent() as ScrollContainer).scroll_vertical == 0, "Contacts stay under the player's scroll control")
				await capture("contacts")
				screen._phone._contact_button.pressed.emit()
				check(screen._phone._selected_contact == "jobert" and screen._phone._lead_in == "contacts", "Contact opens details before starting a chat")
				screen._phone._contact_button.pressed.emit()
				check(screen._phone._lead_in == "contact_tap", "Jobert selection receives tap feedback")
				screen._phone._tick_lead_in(0.4)
				check(screen._phone._lead_in.is_empty(), "Jobert opens before composing first message")
				settings.reduced_motion = true
			for turn: int in screen._phone.chat_entries.size():
				if screen._phone._chat_stage == "draft":
					screen._phone._tick_chat(10.0)
					screen._phone._send_chat()
				else: screen._phone._tick_chat(2.0)
				screen._phone._tick_chat(3.0)
			check(screen._phone.phase_ready(), "Animated conversation finishes")
			check(screen._phone._chat_status.text.contains("Private") if beat.chat_id == "private" else screen._phone._chat_status.text == "Seen by everyone", "Read receipt matches chat privacy")
			check(not screen._cast.jobert.visible and not screen._cast.eric.visible, "Chat participants remain remote")
			await settle()
			await capture(str(beat.chat_id) + "_chat")
		if beat_index == 21:
			check(screen._poses.john == 6, "John uses the dedicated laughing pose")
			await capture("laugh")
			screen._sentence = 2
			screen._show_sentence()
			check(screen._poses.john == 0, "John becomes thoughtful for the final sentence")
		if beat.get("time", "") == "night":
			check(not screen._cast_stage.visible, "Night illustration does not duplicate John")
			check(screen._bg.texture == root.get_node("AssetManager").get_texture("story_bg_john_bed_night"), "Chapter 2 uses its bed background")
			if "--render" in OS.get_cmdline_user_args(): check(screen._bg.texture != null, "Night artwork is cached for visual verification")
			if beat_index == 24: await capture("bed_night")
		if beat.has("transition_after"): screen._voice.block_finish = true
		finish_beat()
		if beat.has("transition_after"):
			await create_timer(0.2).timeout
			check(screen.state.beat == beat_index and screen._time_waiting and not screen._time_transition,"Time card waits for the final spoken line")
			screen._voice.block_finish = false
			await create_timer(0.5).timeout
			check(screen._time_transition and screen._caption.text == "Later that night....","Night title appears between original beats")
			screen._toggle_menu()
			var paused_time: float = screen._motion.get_total_elapsed_time()
			await create_timer(0.3).timeout
			check(is_equal_approx(paused_time,screen._motion.get_total_elapsed_time()),"Time card pauses with menu")
			screen._toggle_menu()
			await capture("night_transition")
			await create_timer(2.7).timeout
			check(screen.state.beat == beat_index+1 and not screen._time_transition and not screen._sending,"Time card resumes exactly at night scene")
		await settle()
	check(screen._revealing, "Shared investigation reveal runs")
	screen._finish_investigation_reveal()
	check(screen.state.phase == "compare", "Chapter 2 begins with comparison, not sorting")
	for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(844,390)]:
		root.size = dimensions
		await settle()
		await capture("compare_%d" % dimensions.x)
		check(screen._phone.get_global_rect().end.x <= root.get_visible_rect().end.x + 2, "Comparison fits viewport")
		for field: String in ["domain", "format", "wording", "signature"]:
			screen._phone._comparison_field = field
			screen._phone._render()
			await settle()
			var cards: HBoxContainer = screen._phone._content.get_node("ComparisonCards") as HBoxContainer
			check(absf(cards.get_child(0).size.x - cards.get_child(1).size.x) < 2, "Comparison cards have equal width")
			check(cards.get_global_rect().end.x <= screen._phone._shell.get_global_rect().end.x, "Comparison cards do not overflow")
			var value_a: Label = cards.get_child(0).find_child("ComparisonValue", true, false) as Label
			var value_b: Label = cards.get_child(1).find_child("ComparisonValue", true, false) as Label
			check(value_a.get_theme_font_size("font_size") == value_b.get_theme_font_size("font_size"), "Comparison values use matching readable typography")
			var mark: Button = cards.find_child("MarkDifference", true, false) as Button
			check((mark.get_theme_stylebox("normal") as StyleBoxFlat).bg_color == screen._phone.PHONE_HEADER, "Comparison reuses the established phone accent")
			check(mark.get_theme_color("font_color") == screen._phone.INK, "Comparison retains ink-on-light phone controls")
			check(mark.size.y * root.get_final_transform().get_scale().y >= 47, "Comparison has a mobile-sized action target")
			await capture("compare_%s_%d" % [field, dimensions.x])
	var phone: Control = screen._phone
	screen._toggle_menu()
	phone._mark_difference("domain")
	check(screen.state.flags.is_empty(), "Paused activities cannot collect evidence")
	screen._toggle_menu()
	phone._mark_difference("format")
	check(screen.state.mistakes == 1 and screen.state.flags.is_empty(), "Shared format is not a mismatch")
	for field: String in ["domain","wording","signature"]: phone._mark_difference(field)
	check((phone._content.find_child("MarkDifference", true, false) as Button).disabled, "Collected evidence cannot be marked again")
	check(screen.state.captures == ["real","fake"], "Comparison preserves both messages as exhibits")
	phone._finish_phase()
	check(screen.state.phase == "report", "Comparison advances to report")
	for dimensions: Vector2i in [Vector2i(1480,720), Vector2i(844,390)]:
		root.size = dimensions
		await settle()
		var columns: HBoxContainer = phone._content.get_node("ReportColumns") as HBoxContainer
		var form: VBoxContainer = columns.get_node("ReportForm") as VBoxContainer
		var reference: PanelContainer = columns.get_node("ReportReference") as PanelContainer
		check(reference.get_global_rect().end.x < form.get_global_rect().position.x, "Report reference and form have a clear gutter")
		check(phone._content.get_parent().get_global_rect().position.y > phone._title.get_global_rect().end.y + 8, "Report content clears the Mail header")
		check(columns.get_global_rect().end.x < phone._shell.get_global_rect().end.x, "Report form retains right padding")
		check(phone._shell.size.x * root.get_final_transform().get_scale().x <= 1041, "Report uses a bounded reading width")
		await capture("report_empty_%d" % dimensions.x)
	phone._report_input.text = "sir.rham@schoo1.example"
	phone._draft_changed(phone._report_input.text)
	phone._submit_report()
	await settle()
	check(phone._content.find_child("ReportFeedback", true, false) != null, "Report guidance is grouped with its input")
	await capture("report_full_address_844")
	root.size = Vector2i(1480,720)
	await settle()
	await capture("report_full_address_1480")
	phone._report_input.text = "school.example"
	phone._submit_report()
	check(screen.state.domains.is_empty(), "Genuine domain is not accepted as transcription of fake domain")
	phone._report_input.text = "schoo1.example"
	phone._draft_changed("schoo1.example")
	phone._submit_report()
	check(screen.state.domains == ["fake"], "Exact fake domain accepted")
	check(phone._notice_text.is_empty(), "Successful report clears stale error guidance")
	await settle()
	check(phone._content.find_child("ReportSuccess", true, false) != null, "Correct report has persistent success feedback")
	var difference: RichTextLabel = phone._content.find_child("DomainDifference", true, false) as RichTextLabel
	check(difference != null and difference.text.contains("[b]1[/b]") and difference.text.contains("[b]l[/b]"), "Success highlights the exact lookalike characters")
	var success_style: StyleBoxFlat = phone._report_input.get_theme_stylebox("read_only") as StyleBoxFlat
	check(success_style.border_color == Color("33D17A"), "Correct domain receives the design-system success tint")
	phone.set_locked(true)
	phone.set_locked(false)
	check(not phone._report_input.editable, "Saved domain stays read-only after pausing and resuming")
	await capture("report_saved_1480")
	root.size = Vector2i(844,390)
	await settle()
	await capture("report_844")
	var saved: Dictionary = player.get_save_data()
	player.apply_save_data(saved)
	check(player.begin_story_attempt(Case.ID, false, false).domains == ["fake"], "Mid-investigation resume retains evidence")
	phone._finish_phase()
	check(screen.state.phase == "headers", "Report advances to raw header")
	phone._match_header("From","Reply-To")
	check(screen.state.headers.is_empty(), "Incorrect header does not progress")
	var first_target: Button = phone._content.get_node("Header_From") as Button
	check(first_target != null and first_target.has_signal("matched"), "Raw header exposes a drop target")
	check(first_target._can_drop_data(Vector2.ZERO, {"advisor_header":"From"}), "Header target accepts valid dragged labels")
	check(not first_target._can_drop_data(Vector2.ZERO, {"advisor_header":"Unknown"}), "Header target rejects unrelated drag payloads")
	first_target._drop_data(Vector2.ZERO, {"advisor_header":"From"})
	phone._picked_header = "Reply-To"
	# The same pressed signal used by touch completes the next field.
	var reply_target: Button = phone._content.get_node("Header_Reply_To") as Button
	reply_target.pressed.emit()
	phone._match_header("Subject", "Subject")
	check(phone.phase_ready(), "All header fields matched")
	phone.set_locked(true)
	phone.set_locked(false)
	for field: String in ["From","Reply_To","Subject"]:
		check((phone._content.get_node("Header_" + field) as Button).disabled,"Matched header stays disabled after pause: " + field)
	await settle()
	await capture("headers_844")
	screen._open_perks()
	screen._use_perk("perspective")
	check(screen.state.perk_run.uses.get("perspective", 0) == 1, "Chapter 2 contextual hint records use")
	screen._close_perks()
	screen._open_perks()
	screen._use_perk("reference")
	check(screen.state.perk_run.uses.get("reference", 0) == 1, "Cross-Reference works with collected comparison")
	screen._close_perks()
	for context: String in ["checkpoint","short_check","research_test"]:
		check(not Perks.allowed(screen.state.perk_run,"reference",context,"headers",screen.state.captures), "Chapter 2 perks denied in tests")
	phone._finish_phase()
	check(screen.state.phase == "seal" and Case.complete_evidence(screen.state), "Three complete evidence bundles required")
	screen._seal_exhibit()
	await create_timer(0.2).timeout
	check(screen.state.phase == "sleep", "Sealing leads to closing story")
	for index: int in 12:
		if screen.state.phase == "sleep": screen._advance()
	check(screen.state.phase == "closing" and screen._caption.visible, "Anonymous ending shown on black")
	await settle()
	await capture("closing")
	var credits: int = player.credits
	for index: int in 8:
		if screen.state.phase == "closing": screen._advance()
	check(screen.state.completed and player.credits == credits + 100, "Assisted clear awards base reward once")
	screen._save()
	check(player.credits == credits + 100, "Repeated save cannot duplicate coins")
	check(JSON.stringify(player.chapter_progress[Survey.ID]) == first_record, "Chapter 2 never changes Chapter 1 exhibit")
	check(not screen._result_actions.get_child(0).disabled, "Chapter 2 completion enables Chapter 3 CTA")
	await settle()
	await capture("complete")
	var replay: Dictionary = player.begin_story_attempt(Case.ID, true, false)
	check(replay.perk_run.id != screen.state.perk_run.id, "Replay creates separate attempt")
	player.save_story_attempt(replay, true, false, Case.ID)
	player.apply_save_data(player.get_save_data())
	check(player.story_checkpoint(Case.ID,true).perk_run.id == replay.perk_run.id, "Chapter-keyed replay survives reload")
	check(not Case.clean({"completed":true,"sealed":true,"phase":"done"}).completed, "Malformed completion cannot unlock next chapter")
	var clean_clear: Dictionary = screen.state.duplicate(true)
	clean_clear.mistakes = 0
	clean_clear.hint_used = false
	var empty_loadout: Array[String] = []
	clean_clear.perk_run = Perks.new_run("clean-case2", empty_loadout, false, true, Case.ID)
	check(Case.clean(clean_clear).reward == 100, "Completion amount is separate from objective stars")
	check(Survey.clean(clean_clear).perk_run.is_empty(), "Chapter 2 perk records cannot attach to Chapter 1")
	screen.on_exit()
	screen.queue_free()
	await settle()
	player.apply_save_data(original)
	_finish()
