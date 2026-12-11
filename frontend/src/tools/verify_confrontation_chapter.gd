extends SceneTree
const Case: GDScript = preload("res://src/gameplay/decision/confrontation_chapter.gd")
const Survey: GDScript = preload("res://src/gameplay/decision/survey_chapter.gd")
const Advisor: GDScript = preload("res://src/gameplay/decision/advisor_chapter.gd")
const Payout: GDScript = preload("res://src/gameplay/decision/payout_chapter.gd")
const Prize: GDScript = preload("res://src/gameplay/decision/prize_chapter.gd")
const Perks: GDScript = preload("res://src/gameplay/decision/story_perks.gd")
var failures: int = 0
var screen: Control
var command_cues: PackedStringArray = []
var command_completions: int = 0

func verify_memory(index: int) -> void:
	var settings: Node = root.get_node("SettingsService")
	var original_motion: bool = settings.reduced_motion
	var was_processing: bool = screen.is_processing()
	screen.set_process(false)
	for page: int in screen._dialogue_lines.size():
		if str(screen._dialogue_lines[page]).begins_with("FLASHBACK"):
			screen._dialogue_line = page
			screen._set_line()
			break
	var expected_files: PackedStringArray = ["M01_CH01_15_Jobert.mp3","M01_CH02_10_Jobert.mp3","M01_CH03_20_Jobert.mp3","M01_CH04_06_John.mp3"]
	var beat: Dictionary = Case.FLASHBACKS[index].beat
	check(str(beat.voice).get_file() == expected_files[index],"Memory points to the intended original chapter recording")
	check(screen._dialogue.text.ends_with(str(beat.line).replace("\n"," ")),"Memory caption preserves the complete original voice line")
	check(screen._memory_data == Case.FLASHBACKS[index] and screen._story_voice.memory_effect,"Only a flashback enables the memory voice route")
	check(screen._story_voice.telephone == (index == 2),"Only Chapter 3 memory retains telephone filtering")
	var age: float = screen._memory_time
	screen._menu()
	screen._process(1.0)
	check(screen._memory_time == age,"Menu freezes memory transition")
	screen._close_overlay()
	screen._backgrounded = true
	screen._process(1.0)
	check(screen._memory_time == age,"App suspension freezes memory transition")
	screen._backgrounded = false
	screen._process(.7)
	check(not screen._memory_flash.visible,"Single entry flash settles completely")
	for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(720,360)]:
		root.size = dimensions
		await settle()
		check(screen._memory_time >= screen.MEMORY_ENTRY_SECONDS,"Resizing does not replay the flash")
		check(screen._cinematic_art.texture != null,"Original memory artwork resolves in Godot")
		check(root.get_visible_rect().encloses(screen._dialogue_arrow.get_global_rect()),"Memory Continue stays in the viewport")
		if index == 2:
			check(is_instance_valid(screen._memory_call),"Remote Jobert appears in connected call UI, not in John's room")
			check(screen._cinematic_art.get_global_rect().encloses(screen._memory_call.get_global_rect()),"Call status fits the memory image")
		await capture("memory_ch%d_%d" % [index+1,dimensions.x])
	settings.reduced_motion = true
	screen._memory_time = 0.0
	screen._update_memory_transition()
	check(screen._memory_flash.color.r < .1,"Reduced Motion uses a dark fade without a white flash")
	screen._process(.7)
	settings.reduced_motion = original_motion
	# Decode and play the real hosted original; never substitute a generated narration.
	var voice_script: GDScript = load("res://src/gameplay/decision/story_voice_player.gd")
	if voice_script.cached_stream(str(beat.voice)) == null:
		var download: HTTPRequest = voice_script.download(str(beat.voice))
		await download.request_completed
	var recording: AudioStream = voice_script.cached_stream(str(beat.voice))
	check(recording != null and recording.get_length() > 0,"Original Cloudinary recording decodes in Godot")
	var sound: bool = settings.sound_enabled
	var master: float = settings.master_volume
	var sfx: float = settings.sfx_volume
	settings.sound_enabled = true
	settings.master_volume = 70
	settings.sfx_volume = 70
	screen._story_voice.play_clip(str(beat.voice))
	screen._suspend_voice()
	await settle()
	var bus_name: StringName = screen._story_voice.bus
	check(String(bus_name).begins_with("MemoryVoice_") and screen._story_voice.playing,"Real flashback voice plays on its own effect bus")
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	check(bus_index >= 0 and AudioServer.get_bus_effect_count(bus_index) == 2,"Memory voice has subtle echo and reverb")
	screen._menu()
	check(AudioServer.get_bus_index(bus_name) == -1 and screen._story_voice.stream_paused,"Pause removes echo buffers and holds narration")
	screen._close_overlay()
	check(AudioServer.get_bus_index(bus_name) >= 0,"Resume restores the voice effect without restarting the clip")
	screen._story_voice.clear_clip()
	check(AudioServer.get_bus_index(bus_name) == -1,"Clearing narration removes the private effect bus")
	settings.sound_enabled = sound
	settings.master_volume = master
	settings.sfx_volume = sfx
	screen.set_process(was_processing)

func command_completed() -> void:
	command_completions += 1

func verify_final_opening() -> void:
	var settings: Node = root.get_node("SettingsService")
	var motion: bool = settings.reduced_motion
	var speed: String = settings.text_speed
	var processing: bool = screen.is_processing()
	var credibility: int = screen.state.credibility
	screen.set_process(false)
	settings.reduced_motion = false
	settings.text_speed = "normal"
	screen._final_opening_done = false
	screen._final_opening_cued = false
	screen._final_opening_time = 0.0
	screen._elapsed = 0.0
	screen._build()
	root.size = Vector2i(844,390)
	await settle()
	check(is_instance_valid(screen._final_opening) and screen._chat_text.visible_characters == 0,"Final opening precedes all message typing")
	screen._match_typo()
	screen._open_final_record("typo1")
	check(not screen.state.final_matched and not is_instance_valid(screen._overlay),"Opening prevents accidental evidence and confrontation actions")
	screen._process(.8)
	await capture("final_opening_claims_844")
	screen._menu()
	var age: float = screen._final_opening_time
	screen._process(2)
	screen._finish_final_opening()
	check(screen._final_opening_time == age and not screen._final_opening_done,"Menu pauses opening and blocks hidden Skip")
	screen._close_overlay()
	screen._backgrounded = true
	screen._process(2)
	check(screen._final_opening_time == age,"Backgrounding freezes opening")
	screen._backgrounded = false
	screen._process(.9)
	await capture("final_opening_detail_844")
	root.size = Vector2i(1280,720)
	await settle()
	check(is_equal_approx(screen._final_opening_time,1.7),"Resize preserves opening clock")
	screen._process(1.2)
	await capture("final_opening_title_1280")
	check(screen._final_opening_cued and screen._elapsed == 0.0,"One title cue fires while message clock remains frozen")
	screen._build()
	check(screen._final_opening_cued and is_equal_approx(screen._final_opening_time,2.9),"Rebuild preserves title cue and progress")
	screen._process(1.2)
	check(screen._final_opening_done and screen._elapsed == 0.0 and screen._chat_text.visible_characters == 0,"Opening completion starts the message from its first character")
	screen._process(.2)
	check(screen._chat_text.visible_characters > 0,"Message typing starts after opening")
	# Reduced Motion keeps static composition, and Skip can finish early at phone size.
	settings.reduced_motion = true
	screen._final_opening_done = false
	screen._final_opening_time = 0.0
	screen._final_opening_cued = false
	screen._elapsed = 0.0
	root.size = Vector2i(720,360)
	screen._build()
	screen._process(.5)
	await settle()
	await capture("final_opening_gentle_720")
	var skip: Button = screen.find_child("SkipFinalOpening",true,false) as Button
	check(screen._final_opening.gentle and root.get_visible_rect().encloses(skip.get_global_rect()),"Reduced Motion title has an accessible on-screen Skip")
	check(skip.size.y/root.get_final_transform().get_scale().y >= 48,"Skip retains a mobile touch target")
	skip.pressed.emit()
	screen._finish_final_opening()
	check(screen._final_opening_done and not screen._final_opening_cued and screen.state.credibility == credibility,"Early Skip is idempotent, silent and awards no credibility")
	check(Case.clean(screen.state).phase == "final","Opening leaves saved progression in existing final phase")
	settings.reduced_motion = motion
	settings.text_speed = speed
	screen._update_final_chat()
	screen.set_process(processing)

func verify_command_states() -> void:
	var widgets: GDScript = load("res://src/ui/screens/deploy/confrontation_widgets.gd")
	for gentle: bool in [false,true]:
		command_cues.clear()
		command_completions = 0
		var fx: Control = widgets.CommandAnimation.new()
		fx.size = Vector2(700,280)
		fx.gentle = gentle
		fx.durations = PackedFloat32Array([.1,.2,.3,.4,.5])
		fx.sound_offsets = PackedFloat32Array([.05,.05,.05,.05,.05])
		fx.evidence_title = "Reply-To + sender comparison"
		fx.sound_requested.connect(record_command_cue)
		fx.finished.connect(command_completed)
		root.add_child(fx)
		fx.advance(.02)
		check(command_cues.is_empty(),"Configured sound offset delays the opening cue")
		fx.advance(.04)
		check(command_cues == PackedStringArray(["command_open"]),"Cue fires at its configured offset")
		fx.advance(.4)
		check(fx.step == 2,"Custom durations route into typing")
		check(fx.command.visible_ratio == 1.0 if gentle else fx.command.visible_ratio < 1.0,"Reduced motion reveals text without typewriter motion")
		fx.advance(10)
		fx.advance(10)
		check(command_completions == 1 and not fx.running,"Large frames finish once without duplicate callbacks")
		check(command_cues == fx.sounds,"All configured state cues occur once in order")
		fx.queue_free()
	command_cues.clear()

func resolve_command(evidence: String, weak: String) -> void:
	screen._fire(evidence,weak)
	if is_instance_valid(screen._command_fx): screen._process(screen.command_fire_duration+.01)

func record_command_cue(id: String) -> void:
	command_cues.append(id)

func verify_unarmed_discussion() -> void:
	var settings: Node = root.get_node("SettingsService")
	var original_motion: bool = settings.reduced_motion
	var original_round: int = int(screen.state.round)
	var credibility: int = int(screen.state.credibility)
	screen.set_process(false)
	for gentle: bool in [false, true]:
		settings.reduced_motion = gentle
		for round_index: int in Case.ROUNDS.size():
			screen.state.round = round_index
			screen._voice = 0
			screen._armed = ""
			screen._elapsed = 0
			screen._round_intro = 0
			screen._reflecting = false
			screen._build()
			screen._toggle_hold()
			screen._process(10)
			check(screen._voice == 0 and screen._elapsed == 0,"Hold still pauses an unarmed discussion")
			screen._toggle_hold()
			screen._evidence(false,false)
			screen._process(10)
			check(screen._voice == 0 and screen._elapsed == 0,"Evidence inspection pauses an unarmed discussion")
			screen._close_overlay()
			screen._backgrounded = true
			screen._process(10)
			check(screen._voice == 0 and screen._elapsed == 0,"Backgrounding pauses an unarmed discussion")
			screen._backgrounded = false
			for expected: int in [1,2,3]:
				screen._process(4.1)
				check(screen._voice == expected and screen._armed.is_empty(),"Discussion advances without preselecting evidence: round %d voice %d" % [round_index,expected])
			screen._process(8.1)
			check(screen._reflecting,"An unanswered claim reaches reflection instead of freezing")
			check(screen._stage.thought_backdrop.visible and screen._stage.thought_portrait.visible,"Reflection shows grey backdrop and sharp thinking portrait")
			check(screen._stage.portraits.reflecting,"Reflection removes duplicate broadcast portraits")
			screen._stage._arrange()
			check(screen._stage.reflection_button.get_rect().get_center().distance_to(screen._stage.size*.5) < 1.0,"Replay is centered in the stage")
			screen._repeat_discussion()
			check(not screen._stage.thought_backdrop.visible and not screen._stage.thought_portrait.visible,"Replay restores normal presentation")
			screen._process(4.1)
			check(screen._voice == 1 and not screen._reflecting,"Unarmed replay advances normally")
			check(screen.state.credibility == credibility,"Listening and replay do not penalize credibility")
	# A narration clip or a pending request must still hold the current statement.
	screen._voice = 0
	screen._elapsed = 0
	screen._stop_voice()
	var sound: bool = settings.sound_enabled
	var master: float = settings.master_volume
	var sfx: float = settings.sfx_volume
	settings.sound_enabled = true
	settings.master_volume = 70
	settings.sfx_volume = 70
	var clip: AudioStreamWAV = AudioStreamWAV.new()
	clip.mix_rate = 8000
	clip.format = AudioStreamWAV.FORMAT_8_BITS
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(64000)
	samples.fill(128)
	clip.data = samples
	screen._story_voice._play_stream(clip)
	screen._process(4.1)
	check(screen._voice == 0,"Unarmed dialogue waits for playing narration")
	screen._story_voice.clear_clip()
	var pending: HTTPRequest = HTTPRequest.new()
	root.add_child(pending)
	screen._story_voice._request = pending
	screen._process(4.1)
	check(screen._voice == 0,"Unarmed dialogue waits for pending narration")
	screen._story_voice.clear_clip()
	pending.queue_free()
	settings.sound_enabled = false
	screen._process(.1)
	check(screen._voice == 1,"Finished or failed narration releases the unarmed statement")
	settings.sound_enabled = sound
	settings.master_volume = master
	settings.sfx_volume = sfx
	screen.state.round = original_round
	screen._voice = 3
	screen._elapsed = 0
	screen._reflecting = false
	settings.reduced_motion = original_motion
	screen._build()
	screen.set_process(true)

func _initialize() -> void:
	_run.call_deferred()

func _process(_delta: float) -> bool:
	if is_instance_valid(screen): screen._backgrounded = false
	return false

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func settle() -> void:
	for index: int in 12: await process_frame

func capture(label: String) -> void:
	if "--render" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/chapter5_"+label+".png")

func touch_geometry(node: Node) -> void:
	if node is Button and (node as Button).is_visible_in_tree():
		var button: Button = node as Button
		var scale_unit: float = screen._u
		check(button.size.y/scale_unit >= 47.5,"Touch target height: "+button.text)
		check(button.size.x/scale_unit >= 47.5,"Touch target width: "+button.text)
	for child: Node in node.get_children(): touch_geometry(child)

func feedback_geometry() -> void:
	var overlay: Control = screen._overlay
	check(overlay.size.x >= screen.size.x * 0.75,"Feedback uses a readable sheet width after rebuilding the debate")
	check(screen.get_global_rect().encloses(overlay.get_global_rect()),"Feedback stays inside the mobile viewport")
	var content: VBoxContainer = overlay.get_child(0) as VBoxContainer
	var action: Button = content.get_child(content.get_child_count()-1) as Button
	check(action != null and overlay.get_global_rect().encloses(action.get_global_rect()),"Feedback action stays visible outside the scrolling text")
	touch_geometry(overlay)
	var elapsed: float = screen._elapsed
	screen._process(20)
	check(screen._elapsed == elapsed,"Feedback pauses the debate while the player reads")

func seed_chapters(player: Node) -> void:
	player.lesson_progress = {"mod_01":6}
	player.lesson_post_quiz_scores = {"mod_01":20}
	var first: Dictionary = Survey.fresh()
	for message: Dictionary in Survey.MESSAGES:
		first.read.append(message.id)
		first.sorted.append(message.id)
	for key: String in ["flags","domains","captures"]: first[key] = Survey.suspicious_ids()
	first.sealed = true
	first.completed = true
	player.save_chapter(first,Survey.ID,false)
	var second: Dictionary = Advisor.fresh()
	second.flags = ["domain","wording","signature"]
	second.domains = ["fake"]
	second.headers = ["From","Reply-To","Subject"]
	second.sealed = true
	second.completed = true
	player.save_chapter(second,Advisor.ID,false)
	var third: Dictionary = Payout.fresh()
	third.revealed = ["payout"]
	third.expanded = ["payout"]
	third.hotspots = ["logo","spelling","security"]
	third.reviewed = true
	third.sealed = true
	third.completed = true
	player.save_chapter(third,Payout.ID,false)
	check(not player.story_unlocked(Case.ID),"Hearing remains locked before Chapter 4")
	var fourth: Dictionary = Prize.fresh()
	fourth.timeline_order = Prize.ORDER.duplicate()
	fourth.timeline_checked = ["prize"]
	fourth.connections = Prize.PAIRS.keys()
	fourth.minutes_draft = "2"
	fourth.event_draft = "survey reply"
	fourth.notes = ["prize"]
	fourth.sealed = true
	fourth.claimed = true
	fourth.completed = true
	player.save_chapter(fourth,Prize.ID,false)

func _run() -> void:
	root.size = Vector2i(844,390)
	verify_command_states()
	var assets: Node = root.get_node("AssetManager")
	if "--sync-masked-assets" in OS.get_cmdline_user_args():
		for entry: Dictionary in assets._ui_catalog():
			if str(entry.asset_id).begins_with("masked_") and str(entry.asset_id).ends_with("_speaker_v1"):
				check((await assets._sync_entry(entry)) not in ["missing","deferred","failed"],"Hosted masked portrait downloads: "+str(entry.asset_id))
				assets._textures.erase(str(entry.asset_id))
				check(assets.get_texture(str(entry.asset_id)) != null,"Hosted masked portrait decodes in Godot: "+str(entry.asset_id))
	var hearing_ids: PackedStringArray = ["hearing_debate_v1","hearing_mystery_v1","john_counter_lettered_v1"]
	if "--sync-hearing-assets" in OS.get_cmdline_user_args():
		for entry: Dictionary in assets._gameplay_catalog():
			if str(entry.asset_id) in hearing_ids:
				check((await assets._sync_entry(entry)) not in ["missing", "deferred", "failed"],"Cloudinary hearing asset downloads: "+str(entry.asset_id))
		for id: String in hearing_ids:
			assets._textures.erase(id)
			check(assets.get_texture(id) != null,"Hearing texture reloads from disk cache: "+id)
	var player: Node = root.get_node("PlayerManager")
	var original: Dictionary = player.get_save_data()
	player.story_performance = {}
	player.story_paid = {}
	player.story_reward_claims = {}
	var auth: Node = root.get_node("AuthService")
	var signed: bool = auth._signed_in
	auth._signed_in = false
	var settings: Node = root.get_node("SettingsService")
	var speed: String = settings.text_speed
	var gentle: bool = settings.reduced_motion
	var sound: bool = settings.sound_enabled
	settings.sound_enabled = false # Recordings have a separate hosted-playback check.
	settings.text_speed = "instant"
	settings.reduced_motion = true
	player.reset_to_defaults()
	check(player.begin_story_attempt(Case.ID,false,false).is_empty(),"Locked hearing cannot start")
	seed_chapters(player)
	check(player.story_unlocked(Case.ID),"Sealing Chapter 4 unlocks hearing")
	check(not Case.clean({"completed":true,"lights_done":true}).completed,"Forged completion without evidence is rejected")
	player.owned_perks = Perks.ids(["recap","perspective","reference"])
	player.perk_loadout = Perks.ids(["perspective","reference"],2)
	var scene: PackedScene = load("res://src/ui/screens/deploy/confrontation_screen.tscn") as PackedScene
	if scene == null:
		check(false,"Confrontation scene compiles")
		player.apply_save_data(original)
		quit(1)
		return
	screen = scene.instantiate() as Control
	root.add_child(screen)
	if screen.get_script() == null:
		check(false,"Confrontation script compiles")
		player.apply_save_data(original)
		quit(1)
		return
	screen.on_enter({"test":true})
	await settle()
	screen._begin()
	check(screen.state.phase == "prep","New exhibit briefing is required")
	await capture("prep_844")
	screen._briefing()
	await settle()
	await capture("briefing_844")
	screen._ack_briefing()
	screen._begin()
	for dimensions: Vector2i in [Vector2i(844,390),Vector2i(720,360)]:
		root.size = dimensions
		await settle()
		await capture("suspects_"+str(dimensions.x))
		touch_geometry(screen)
		var confirm: Button = screen.find_child("ConfirmSuspect",true,false) as Button
		check(confirm != null and confirm.disabled,"Suspect requires an explicit selection")
		check(screen.get_global_rect().encloses(confirm.get_global_rect()),"Suspect confirmation stays inside mobile viewport")
		for person: String in Case.SUSPECTS:
			var card: Button = screen.find_child("Suspect_"+person,true,false) as Button
			var scroller: ScrollContainer = card.get_parent().get_parent().get_parent() as ScrollContainer
			check(scroller.get_global_rect().encloses(card.get_global_rect()),"Every suspect is visible without scrolling: "+person)
	screen.find_child("Suspect_Eric",true,false).pressed.emit()
	await settle()
	check(screen.state.suspect_guesses.is_empty(),"Selecting a card does not spend a guess")
	await capture("suspect_selected_720")
	screen.find_child("ConfirmSuspect",true,false).pressed.emit()
	var audio: Node = root.get_node("AudioManager")
	check(audio._story_mood == "mystery","Decision phase selects its owner-scoped investigation mood")
	audio._on_screen_changed(&"confrontation")
	await settle()
	check(audio._story_mood == "mystery" and audio._desired_bgm != null,"Story decision mood remains routed to the BGM deck")
	screen._menu()
	check(audio.bgm_player.stream_paused,"Decision score pauses with the menu")
	screen._close_overlay()
	var music_enabled: bool = settings.music_enabled
	settings.music_enabled = false
	settings.settings_changed.emit()
	check(not audio.bgm_player.playing,"Decision score respects music mute")
	settings.music_enabled = music_enabled
	settings.settings_changed.emit()
	root.size = Vector2i(844,390)
	await settle()
	screen._pick_suspect("Eric")
	check(screen.state.suspect_guesses.size() == 1,"Repeated suspect taps do not consume guesses")
	screen._pick_suspect("Dan")
	screen._pick_suspect("Mika")
	check(screen.state.theory_done and not screen.state.theory_bonus and screen.state.credibility == 20,"Three wrong theories join without bonus")
	screen._join()
	check(not audio._hearing_decision,"Joining restores the hearing soundtrack")
	screen.set_process(false)
	screen._start_round()
	check(screen.state.phase == "intro","Cannot bypass the invitation")
	screen._process(20)
	check(screen._elapsed == 0,"Invitation waits for a deliberate tap")
	await settle()
	await capture("invitation_844")
	touch_geometry(screen)
	screen._connect_hearing()
	screen._process(.8)
	await settle()
	await capture("connecting_844")
	var connection_time: float = screen._elapsed
	screen._connect_hearing()
	check(screen._elapsed == connection_time,"Repeated join taps do not restart the cinematic")
	screen._menu()
	await settle()
	await capture("pause_844")
	check(screen._overlay.get_global_rect().get_center().distance_to(screen.size*.5) < 2,"Pause menu is centered")
	check(root.get_node("AudioManager")._opening_paused,"Menu pauses owned cinematic audio")
	var elapsed: float = screen._elapsed
	screen._process(10)
	check(screen.state.phase == "intro" and screen._elapsed == elapsed,"Menu pauses title animation")
	screen._close_overlay()
	check(not root.get_node("AudioManager")._opening_paused,"Closing menu restores owned cinematic audio")
	screen._process(3.9)
	await settle()
	await capture("participants_844")
	root.size = Vector2i(720,360)
	await settle()
	await capture("participants_720")
	screen._backgrounded = true
	var paused_connection: float = screen._elapsed
	screen._process(10)
	check(screen._elapsed == paused_connection,"App backgrounding pauses joining")
	screen._backgrounded = false
	screen._process(1.5)
	await settle()
	await capture("title_844")
	screen._start_round()
	check(screen.state.phase == "intro","Title reveal cannot be skipped by a stray tap")
	screen._process(4)
	check(screen.state.phase == "debate","Joining cinematic reaches the debate exactly once")
	screen.set_process(true)
	root.size = Vector2i(844,390)
	await settle()
	await capture("round_entrance_844")
	var before_entrance: int = screen.state.credibility
	screen._voice = 3
	screen._fire(Case.ROUNDS[0].correct,Case.ROUNDS[0].weak)
	check(screen.state.credibility == before_entrance,"Round entrance rejects early rebuttals")
	screen._process(2.5)
	verify_unarmed_discussion()
	for reflection_size: Vector2i in [Vector2i(844,390),Vector2i(720,360)]:
		root.size = reflection_size
		screen._reflecting = true
		screen._update_statement()
		await settle()
		await capture("thinking_"+str(reflection_size.x))
		check(not screen._stage.reflection_button.get_rect().intersects(screen._stage.claim_panel.get_rect()),"Centered replay does not cover the thought caption")
		touch_geometry(screen)
		screen._stage.reflection_button.pressed.emit()
		check(not screen._reflecting and screen._voice == 0,"Centered replay button restarts discussion")
	root.size = Vector2i(844,390)
	screen._voice = 3
	screen._update_statement()
	await settle()
	await capture("debate_844")
	screen._voice = 2
	screen._update_statement()
	await settle()
	check(screen._stage.portraits.speaker == "Mika" and screen._stage.portraits.pose_override == 2,"Mika questions the evidence with her authored thinking expression")
	await capture("mika_questioning_844")
	screen._voice = 3
	screen._update_statement()
	check(screen._stage.portraits.pose_override == -1,"Following statement restores its normal expression")
	touch_geometry(screen)
	var target: Button = screen.find_child("WeakPoint",true,false) as Button
	check(target.get_global_rect().end.y <= screen.size.y,"Weak point remains on-screen")
	screen._evidence(false,false)
	await settle()
	await capture("evidence_844")
	touch_geometry(screen)
	elapsed = screen._elapsed
	screen._process(40)
	check(screen._elapsed == elapsed,"Evidence drawer pauses statements")
	var drawer: Control = screen._overlay.get_child(1) as Control
	var tile: Button = drawer.find_child("Evidence_domain",true,false) as Button
	tile.pressed.emit()
	settings.reduced_motion = false
	drawer.select_button.pressed.emit()
	screen.set_process(false)
	check(screen._armed.is_empty() and is_instance_valid(screen._command_fx) and not is_instance_valid(screen._overlay),"Selecting evidence starts a load before arming")
	screen._command_fx.sound_requested.connect(record_command_cue)
	screen._process(.26)
	check(screen._command_fx.step == 1,"Load progresses from anticipation to terminal entrance")
	screen._menu()
	var load_age: float = screen._command_fx.age
	screen._process(10)
	check(screen._command_fx.age == load_age,"Menu freezes command animation")
	screen._close_overlay()
	screen._process(.55)
	await settle()
	await capture("command_load_844")
	check(screen._command_fx.step == 2,"Terminal types the selected record")
	screen._fire("domain",Case.ROUNDS[0].weak)
	check(screen.state.credibility == 20,"Load blocks premature firing")
	root.size = Vector2i(720,360)
	await settle()
	screen._position_command()
	await settle()
	await capture("command_load_720")
	check(screen._command_fx.step == 2,"Resize preserves the active load state")
	check(Rect2(Vector2.ZERO,screen._command_fx.size).encloses(screen._command_fx.command_bounds),"Terminal stays within the mobile safe area")
	screen._process(.7)
	check(screen._command_fx.step == 3,"Type completion enters confirmation")
	await capture("command_confirm_720")
	screen._process(2)
	check(screen._armed == "domain" and not is_instance_valid(screen._command_fx),"Complete load arms evidence once")
	check(screen._elapsed == elapsed,"Loading never consumes debate time")
	check(command_cues == PackedStringArray(["command_snap","command_type","command_ready","command_send"]),"Remaining load sounds trigger once despite pause and resize")
	root.size = Vector2i(844,390)
	await settle()
	screen.set_process(true)
	resolve_command("domain",Case.ROUNDS[0].weak)
	check(screen.state.credibility == 10 and screen.state.mistakes == 1,"Wrong record costs ten")
	await settle()
	feedback_geometry()
	await capture("wrong_record_844")
	screen._retry()
	resolve_command("borrow",Case.ROUNDS[0].weak)
	check(screen.state.credibility == 0 and screen.state.auto_hints.has(0),"Two mistakes mark and highlight assist")
	await settle()
	feedback_geometry()
	await capture("retry_844")
	screen._retry()
	check(screen.state.credibility == 20 and screen.state.restarts == 1,"Zero resets round to a recoverable checkpoint")
	screen._armed = "domain"
	screen._process(8.1)
	check(screen._reflecting and screen.state.credibility == 20,"Missed claim opens John's reflection without a penalty")
	await settle()
	await capture("reflection_844")
	screen._process(20)
	check(screen._reflecting,"Reflection waits for a deliberate tap")
	screen.find_child("ReplayDiscussion",true,false).pressed.emit()
	check(not screen._reflecting and screen._voice == 0 and screen._armed == "domain","Replay restarts discussion and preserves the selected command")
	screen._toggle_hold()
	elapsed = screen._elapsed
	screen._process(30)
	check(screen._elapsed == elapsed,"Hold freezes statement loop")
	screen._voice = 3
	screen._fire(Case.ROUNDS[0].correct,Case.ROUNDS[0].weak)
	check(screen.state.credibility == 20,"Held discussion rejects scoring input")
	screen._toggle_hold()
	for index: int in 4:
		check(screen.state.round == index,"Correct round index")
		screen._voice = 3
		screen._update_statement()
		screen._armed = Case.ROUNDS[index].correct
		screen._update_statement()
		await settle()
		screen.find_child("WeakPoint",true,false).pressed.emit()
		var credibility: int = screen.state.credibility
		screen._fire(Case.ROUNDS[index].correct,Case.ROUNDS[index].weak)
		check(screen.state.credibility == credibility,"Duplicate rebuttal cannot score")
		if index == 0:
			screen.set_process(false)
			screen._process(.16)
			await capture("command_fire_844")
			check(Rect2(Vector2.ZERO,screen._command_fx.size).encloses(screen._command_fx.command_bounds),"Flying command text stays in the mobile safe area")
			check(not screen._command_fx.terminal.visible,"Firing moves pixel text without a covering panel")
			check(screen._command_fx.target_fraction.y < screen._command_fx.source_fraction.y,"Command travels from the strip toward the actual claim")
			screen._process(.17)
			screen.set_process(true)
		else: screen._process(screen.command_fire_duration+.01)
		check(screen.state.solved.size() == index+1,"Correct evidence seals rebuttal")
		await settle()
		if index == 0:
			screen._process(.2)
			await capture("evidence_strike_844")
			screen._process(.5)
			await capture("counter_844")
			root.size = Vector2i(720,360)
			await settle()
			await capture("counter_720")
			root.size = Vector2i(844,390)
			await settle()
			screen._menu()
			var counter_elapsed: float = screen._elapsed
			screen._process(10)
			check(screen._elapsed == counter_elapsed,"Pause freezes the counter cut-in")
			screen._close_overlay()
			screen._start_round()
			check(screen.state.phase == "rebuttal","Counter cannot be skipped by a double tap")
		screen._process(2.3)
		if index == 0:
			await settle()
			check(is_instance_valid(screen._response_portrait), "Counter response has a portrait layer")
			check(not screen._response_portrait.visible, "Counter banner does not show a speaking portrait")
			screen._dialogue_arrow.pressed.emit()
			check(screen._dialogue.text.begins_with("John:") and screen._response_portrait.visible, "Arrow advances to John with his portrait")
			for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(844,390),Vector2i(720,360)]:
				root.size = dimensions
				await settle()
				check(screen._dialogue_arrow.text == "›", "Dialogue uses compact arrow")
				check(screen._dialogue_arrow.size.y * root.get_final_transform().get_scale().y >= 47.5, "Arrow retains mobile touch height")
				check(screen._dialogue_arrow.size.x * root.get_final_transform().get_scale().x < 80, "Arrow does not stretch across the screen")
				check(root.get_visible_rect().encloses(screen._dialogue_arrow.get_global_rect()), "Arrow fits mobile viewport")
				await capture("john_response_%d" % dimensions.x)
				for member: String in ["Eric","Sir Rham"]:
					for response_index: int in screen._dialogue_lines.size():
						if str(screen._dialogue_lines[response_index]).begins_with(member+":"):
							screen._dialogue_line = response_index
							screen._set_line()
							break
					await settle()
					check(screen._response_speaker == member and screen._response_portrait.visible,"Current refutation speaker has portrait: "+member)
					check(screen._response_panel.size.y < screen._body.size.y*.4,"Response box stays compact")
					check(screen._cinematic_art.size.y > screen._body.size.y*.55,"Portrait receives most of the scene height")
					check(root.get_visible_rect().encloses(screen._dialogue_arrow.get_global_rect()),"Response arrow remains visible")
					await capture(member.replace(" ","_").to_lower()+"_response_%d" % dimensions.x)
			root.size = Vector2i(844,390)
			await settle()
		await verify_memory(index)
		var restored: Dictionary = Case.clean(screen.state)
		check(restored.phase == "rebuttal" and restored.round == index,"Rebuttal save preserves current explanation")
		screen._start_round()
		check(screen._memory_data.is_empty() and not screen._story_voice.memory_effect and not screen._story_voice.telephone,"Returning to hearing clears all memory presentation and audio routing")
		screen._process(2.5)
	check(screen.state.phase == "final" and screen.state.credibility == 80,"Four clean rebuttals after restart reach eighty")
	await verify_final_opening()
	await settle()
	for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(844,390),Vector2i(720,360)]:
		root.size = dimensions
		await settle()
		check(root.get_visible_rect().encloses(screen._chat_match.get_global_rect()),"Final confront action stays visible on mobile")
		check(screen._final_portrait.size.x > 0,"Jobert has a visible portrait in the final chat")
		for card: Node in screen._final_cards.get_children():
			check((card as Control).size.y >= 48*screen._u,"Evidence card retains a touch-sized target")
			check((card as Control).get_global_rect().end.y <= screen._chat_match.global_position.y,"Evidence excerpt fits above the fixed action without clipping")
		await capture("final_"+str(dimensions.x))
	screen._open_final_record("typo1")
	check(is_instance_valid(screen._overlay),"Final evidence opens the full record and caution")
	screen._close_overlay()
	settings.reduced_motion = false
	screen._match_typo()
	screen._match_typo()
	check(screen._final_linking >= 0.0 and not screen.state.final_matched,"Double taps start only one connection sequence")
	screen.set_process(false)
	screen._process(.4)
	await capture("final_connecting_720")
	screen._menu()
	var link_age: float = screen._final_linking
	screen._process(2)
	check(screen._final_linking == link_age,"Pause freezes the final connection")
	screen._close_overlay()
	screen._backgrounded = true
	screen._process(2)
	check(screen._final_linking == link_age,"Backgrounding freezes the final connection")
	screen._backgrounded = false
	screen._process(1)
	screen.set_process(true)
	check(screen.state.credibility == 100 and screen.state.final_matched,"Final typo awards twenty once")
	screen._match_typo()
	check(screen.state.credibility == 100 and screen.state.phase == "admission","Repeated final actions cannot duplicate rewards or skip the admission")
	for index: int in Case.ADMISSION.size():
		for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(844,390),Vector2i(720,360)]:
			root.size = dimensions
			await settle()
			check(is_instance_valid(screen._admission_records),"Admission has a right-side record panel")
			check(screen._response_portrait.visible and screen._response_speaker == Case.ADMISSION[index].get_slice(":",0),"Admission shows its actual speaker")
			check(screen._cinematic_art.texture == root.get_node("AssetManager").get_texture("hearing_debate_v1"),"Admission stays in the hearing")
			check(screen._response_panel.size.y < screen._body.size.y*.4,"Admission dialogue remains compact")
			check(root.get_visible_rect().encloses(screen._dialogue_arrow.get_global_rect()),"Admission arrow fits the mobile viewport")
			check(screen._response_portrait.get_global_rect().end.x <= screen._admission_records.global_position.x,"Evidence does not overlap the speaker")
			if index in [0,3,4,5]: await capture("admission_%d_%d" % [index,dimensions.x])
		for page: int in screen._dialogue_lines.size():
			screen._dialogue_line = page
			screen._set_line()
			if index == 3:
				check(screen._admission_transcript.text == screen._dialogue.text,"Admission transcript cannot reveal future pages")
				check(screen._admission_transcript.visible_characters == screen._dialogue.visible_characters,"Transcript follows the current reveal")
		screen._next_admission()
	check(screen.state.admitted and screen.state.phase == "comic","Admission precedes reconstruction")
	check(screen._stage.beat_index == 0 and screen._stage.confirm.disabled,"Guided reconstruction begins at the first story statement")
	var before_errors: int = int(screen.state.comic_errors)
	screen._stage._select("eric_alone")
	check(screen.state.comic_order[0] == "","Tapping a frame does not grade it before confirmation")
	screen._stage._confirm_beat()
	screen._place_frame("eric_alone",0)
	check(screen.state.comic_errors == before_errors+1 and screen._stage.result_shown,"An incorrect confirmation counts once, despite repeated signals")
	check(screen.state.comic_order[0] == "" and not screen.state.comic_checked,"Wrong frames cannot advance the narrative")
	screen.set_process(false)
	settings.reduced_motion = false
	screen._process(.025)
	check(screen._stage.error_art.modulate.g < 1.0 and absf(screen._stage.error_art.position.x) > screen._u,"Incorrect frame receives a red tint and a restrained shake")
	await capture("guided_wrong_effect_720")
	var feedback_age: float = screen._stage.error_age
	screen._menu()
	screen._process(1.0)
	check(screen._stage.error_age == feedback_age,"Pause freezes incorrect-answer feedback")
	screen._close_overlay()
	screen._backgrounded = true
	screen._process(1.0)
	check(screen._stage.error_age == feedback_age,"Backgrounding freezes incorrect-answer feedback")
	screen._backgrounded = false
	settings.reduced_motion = true
	screen._process(.025)
	check(screen._stage.error_art.position.x == 0.0 and screen._stage.error_art.modulate.g < 1.0,"Reduced Motion retains red feedback without shaking")
	var tinted_art: TextureRect = screen._stage.error_art
	screen._process(.5)
	check(screen._stage.error_age < 0.0 and tinted_art.position.x == 0.0 and tinted_art.modulate == Color.WHITE,"Feedback fully restores the frame")
	settings.reduced_motion = false
	screen.set_process(true)
	await settle()
	await capture("guided_retry_720")
	screen._stage._confirm_beat()
	check(screen._stage.beat_index == 0 and screen._stage.confirm.disabled,"Retry retains the current narrative without a selected answer")
	for index: int in 6:
		for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(844,390),Vector2i(720,360)]:
			root.size = dimensions
			await settle()
			check(screen._stage.beat_index == index,"Resize preserves confirmed story progress")
			check(screen._stage.choices.size() == 3,"Each statement offers three frame choices")
			check(root.get_visible_rect().encloses(screen._stage.confirm.get_global_rect()),"Guided confirmation fits mobile safe area")
			for story_choice: Button in screen._stage.choices:
				check(story_choice.size.y >= 90*screen._u and root.get_visible_rect().encloses(story_choice.get_global_rect()),"Illustrated choice remains visible and touch sized")
			if index in [0,2,5]: await capture("guided_%d_%d" % [index,dimensions.x])
		screen._stage._select(Case.COMIC_ORDER[index])
		screen._menu()
		screen._place_frame(Case.COMIC_ORDER[index],index)
		check(screen.state.comic_order[index] != Case.COMIC_ORDER[index],"Pause blocks confirmation")
		screen._close_overlay()
		screen._stage._confirm_beat()
		check(screen._stage.result_correct and screen.state.comic_order[index] == Case.COMIC_ORDER[index],"Correct match is saved before Continue")
		check(Case.clean(player.story_checkpoint(Case.ID,false)).comic_order[index] == Case.COMIC_ORDER[index],"Confirmed moment survives save cleaning")
		await settle()
		check(root.get_visible_rect().encloses(screen._stage.confirm.get_global_rect()),"Feedback leaves Continue visible")
		if index in [0,2]: await capture("guided_confirmed_%d_720" % index)
		if index == 2:
			screen.on_exit()
			screen.queue_free()
			await settle()
			screen = scene.instantiate() as Control
			root.add_child(screen)
			screen.on_enter({"test":true})
			await settle()
			check(screen._stage.beat_index == 3,"Interrupted reconstruction resumes after the three confirmed memories")
		else:
			screen._stage._confirm_beat()
	check(screen._stage.beat_index == 6 and not screen.state.comic_checked,"All six matches reach recap before completion")
	var comic_snapshot: Dictionary = player.story_checkpoint(Case.ID,false).duplicate(true)
	check(Case.clean(comic_snapshot).comic_order == Case.COMIC_ORDER,"Comic placement survives save cleaning")
	screen.on_exit()
	screen.queue_free()
	audio._kill_bgm_tween()
	audio._stop_music()
	audio._stop_effects()
	# Let the audio thread retire stopped playbacks before the headless process exits.
	await create_timer(0.25).timeout
	await settle()
	screen = scene.instantiate() as Control
	root.add_child(screen)
	screen.on_enter({"test":true})
	check(screen.state.phase == "comic" and screen.state.comic_order == Case.COMIC_ORDER,"Reopening hearing restores comic placement")
	await settle()
	await capture("comic_844")
	screen._check_comic()
	check(screen.state.comic_checked,"Correct six-frame sequence accepted")
	screen._play_animatic()
	await settle()
	await capture("animatic_844")
	for index: int in 6:
		for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(844,390),Vector2i(720,360)]:
			root.size = dimensions
			await settle()
			check(screen._cinematic_art.texture == root.get_node("AssetManager").get_texture("hearing_debate_v1"),"Closing narration retains the hearing setting")
			check(screen._response_portrait.visible and screen._response_speaker == "John","Every closing narration page has John's portrait")
			check(screen._cinematic_art.material == null,"Present-day closing argument is not a grayscale empty room")
			check(screen._response_panel.size.y < screen._body.size.y*.4,"Closing dialogue stays compact")
			check(root.get_visible_rect().encloses(screen._dialogue_arrow.get_global_rect()),"Closing Continue fits mobile viewport")
			if index in [0,5]: await capture("closing_%d_%d" % [index,dimensions.x])
		var closing_frame: Dictionary = Case.frame(Case.COMIC_ORDER[index])
		check(str(screen._dialogue_voices.get(0,"")) == str(closing_frame.voice),"Closing retains the original recording")
		screen._next_panel()
	check(screen.state.animatic_done and screen.state.phase == "aftermath","All panels shown before aftermath")
	for index: int in Case.AFTERMATH.size():
		await settle()
		check(screen._response_portrait.visible and screen._response_speaker == Case.AFTERMATH[index].get_slice(":",0),"Final spoken lines show their current speaker")
		check(screen._cinematic_art.texture == root.get_node("AssetManager").get_texture("hearing_debate_v1"),"Final spoken lines remain in the hearing until the masked cutaway")
		if index == 0: await capture("closing_sir_rham_720")
		screen._next_aftermath()
	screen._finish()
	check(not screen.state.completed,"Lights finish gates completion")
	screen._process(6.3)
	await settle()
	await capture("lights_844")
	screen._process(3.1)
	check(screen.state.ending_step == 1,"Lights continue into masked dialogue")
	for line: int in Case.ENDING.size():
		check(screen._cinematic_art.get_meta("asset_id","") == Case.ENDING_ART[Case.ENDING[line].speaker],"Masked shot matches the speaking personality")
		check(screen._cinematic_art.texture != null,"Masked speaker's hosted shot is visible")
		check(screen._cinematic_art.get_meta("asset_id","") != "masked_cap_speaker_v1","Departed figure never returns during the three-voice conversation")
		if line < 3:
			screen.set_process(false)
			for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(844,390),Vector2i(720,360)]:
				root.size = dimensions
				await settle()
				check(root.get_visible_rect().encloses(screen._ending_caption.get_global_rect()),"Masked captions fit mobile screen")
				check(root.get_visible_rect().encloses(screen.find_child("ContinueCutaway",true,false).get_global_rect()),"Masked Continue remains reachable")
				await capture("masked_%d_%d" % [line+1,dimensions.x])
			screen.set_process(true)
		screen._process(float(Case.ENDING[line].duration)+1.0)
	check(screen.state.ending_step == 10,"All nine masked lines precede sealing")
	screen._process(3.1)
	var balance: int = player.credits
	screen._finish()
	check(screen.state.completed and player.credits == balance+100,"Assisted hearing awards base coins")
	screen._save()
	check(player.credits == balance+100,"Repeated completion save cannot duplicate coins")
	check(player.perk_attempts.back().assist_status == "assisted","Attempt ledger records assisted status")
	await settle()
	await capture("results_844")
	for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(844,390),Vector2i(720,360)]:
		root.size = dimensions
		await settle()
		for objective: String in Case.STAR_IDS:
			var result_row: HBoxContainer = screen.find_child("ResultObjective_"+objective,true,false) as HBoxContainer
			var objective_label: Label = result_row.get_node("ObjectiveLabel") as Label
			check(objective_label.size.x > result_row.size.x * .8,"Result objective uses the available row width")
			check(objective_label.get_line_count() <= 2,"Result objective wraps as words, not a vertical column of letters")
			check(result_row.size.y <= 64 * screen._u,"Result objective remains a compact star row")
		var result_actions: HBoxContainer = screen.find_child("ResultActions",true,false) as HBoxContainer
		check(root.get_visible_rect().encloses(result_actions.get_global_rect()),"Result navigation stays visible below the scrolling summary")
		await capture("results_fixed_%d" % dimensions.x)
	screen._menu()
	check(screen._result_audio.stream_paused,"Results menu pauses celebration music")
	screen._close_overlay()
	var clean: Dictionary = screen.state.duplicate(true)
	clean.hint_used = false
	clean.suspect_guesses = []
	clean.auto_hints = []
	clean.round_errors = [0,0,0,0]
	clean.mistakes = 0
	clean.comic_errors = 0
	clean.perk_run = Perks.new_run("clean-check",Perks.ids([]),false,true,Case.ID)
	check(Case.clean(clean).reward == 100,"Completion amount is separate from stars")
	var saved: Dictionary = player.get_save_data()
	player.reset_to_defaults()
	player.apply_save_data(saved)
	check(player.chapter_progress[Case.ID].completed,"Chapter 5 completion survives save reload")
	screen.on_exit()
	screen.queue_free()
	await settle()
	screen = scene.instantiate() as Control
	root.add_child(screen)
	screen.on_enter({"test":true,"replay":true})
	screen._ack_briefing()
	screen._begin()
	screen._pick_suspect("Jobert")
	check(screen.state.theory_bonus and screen.state.credibility == 35,"Correct theory grants thirty-five starting credibility")
	check(not Perks.allowed(screen.state.perk_run,"perspective","research_test","debate",[]),"Research tests cannot use story perks")
	check(not Perks.allowed(screen.state.perk_run,"reference","checkpoint","debate",[1,2]),"Checkpoints cannot use story perks")
	settings.reduced_motion = false
	screen._join()
	screen.set_process(false)
	screen._connect_hearing()
	screen._process(2.45)
	await settle()
	await capture("joining_motion_844")
	screen._process(7.55)
	screen.set_process(true)
	screen._process(2.5)
	screen._voice = 3
	screen._update_statement()
	screen._use_perk("perspective")
	check(Perks.status(screen.state.perk_run) == "assisted","Trial perk usage recorded")
	screen._close_overlay()
	for index: int in 4:
		screen._voice = 3
		resolve_command(Case.ROUNDS[index].correct,Case.ROUNDS[index].weak)
		screen._process(2.3)
		screen._start_round()
		screen._process(2.5)
	check(screen.state.credibility == 95,"Theory bonus plus four correct rebuttals reaches ninety-five")
	screen._finish_final_opening()
	settings.text_speed = "normal"
	screen._elapsed = 0
	screen._build()
	check(screen._final_cards.modulate.a == 0,"Evidence comparison waits for the repeated spelling")
	screen._process(.55)
	check(screen._final_cards.modulate.a > 0 and screen._chat_match.text == "REVEAL MESSAGE","Comparison appears as the repeated spelling is typed")
	screen._match_typo()
	check(not screen.state.final_matched,"First tap reveals a message that is still typing")
	settings.reduced_motion = true
	screen._match_typo()
	check(screen.state.phase == "admission","Reduced Motion reaches the admission without a moving connection effect")
	check(screen.state.credibility == 100,"Theory bonus never exceeds credibility cap")
	settings.reduced_motion = false
	settings.text_speed = "instant"
	var replay_balance: int = player.credits
	var replay_clear: Dictionary = clean.duplicate(true)
	replay_clear.perk_run = screen.state.perk_run.duplicate(true)
	player.save_story_attempt(replay_clear,true,false,Case.ID)
	check(player.credits == replay_balance + 25,"Replay earns only its newly completed reconstruction star")
	player.save_story_attempt(replay_clear,true,false,Case.ID)
	check(player.credits == replay_balance + 25,"Repeated replay claim pays no duplicate")
	# Return to a saved active round for responsive layout and retry checks.
	screen.state = Case.fresh()
	screen.state.briefed = true
	screen.state.theory_done = true
	screen.state.theory_bonus = true
	screen.state.solved = [0]
	screen.state.round = 1
	screen.state.phase = "debate"
	screen.state.credibility = 50
	screen.state.round_start = 50
	screen.state.perk_run = Perks.new_run("retry-check",Perks.ids(["perspective","reference"]),true,true,Case.ID)
	screen._build()
	for index: int in 5:
		screen._voice = 3
		resolve_command("short",Case.ROUNDS[1].weak)
		screen._retry()
	check(screen.state.solved == [0] and screen.state.credibility == 50,"Later zero retry preserves earlier rebuttals and checkpoint")
	screen._backgrounded = true
	var frozen: Dictionary = screen.state.duplicate(true)
	screen._fire("headers",Case.ROUNDS[1].weak)
	screen._process(40)
	check(screen.state == frozen,"Backgrounded hearing rejects input and timers")
	screen._backgrounded = false
	var old_owner: String = screen._owner
	screen._owner = "not-the-current-participant"
	screen._fire("headers",Case.ROUNDS[1].weak)
	check(screen.state == frozen,"A switched participant cannot alter this attempt")
	screen._owner = old_owner
	for dimensions: Vector2i in [Vector2i(720,360),Vector2i(932,430)]:
		root.size = dimensions
		screen._queue_build()
		await settle()
		await capture("debate_%d" % dimensions.x)
		touch_geometry(screen)
		for round_number: int in 4:
			var content_round: Dictionary = Case.ROUNDS[round_number]
			screen._stage.show_statement("Jobert",content_round.claim,content_round.weak,"coffee",false)
			await settle()
			var weak_button: Button = screen.find_child("WeakPoint",true,false) as Button
			check(weak_button.is_visible_in_tree() and screen.get_global_rect().encloses(weak_button.get_global_rect()),"Every inline weak phrase fits the phone")
			touch_geometry(screen)
		screen._update_statement()
		screen._evidence(false,false)
		await settle()
		await capture("evidence_%d" % dimensions.x)
		touch_geometry(screen)
		screen._close_overlay()
		screen._voice = 3
		resolve_command("short",Case.ROUNDS[1].weak)
		await settle()
		feedback_geometry()
		await capture("wrong_record_%d" % dimensions.x)
		var content: VBoxContainer = screen._overlay.get_child(0) as VBoxContainer
		(content.get_child(content.get_child_count()-1) as Button).pressed.emit()
		check(not is_instance_valid(screen._overlay) and screen.state.phase == "debate","Feedback action returns to the debate")
	settings.reduced_motion = false
	screen._build()
	screen._voice = 0
	screen._armed = "headers"
	screen._update_statement()
	screen._process(.2)
	await settle()
	await capture("speaker_transition_932")
	screen._menu()
	var transition_time: float = screen._stage.transition
	screen._process(10)
	check(screen._stage.transition == transition_time,"Menu freezes speaker motion")
	screen._close_overlay()
	screen._arm("headers")
	screen.set_process(false)
	screen._process(.8)
	var suspended_age: float = screen._command_fx.age
	screen._backgrounded = true
	screen._process(40)
	check(screen._command_fx.age == suspended_age,"App suspension freezes the command clock")
	screen._backgrounded = false
	screen.on_exit()
	check(not is_instance_valid(screen._command_fx) and screen._pending_command.is_empty(),"Leaving the hearing cancels pending commands")
	screen.queue_free()
	await settle()
	player.apply_save_data(original)
	auth._signed_in = signed
	settings.text_speed = speed
	settings.reduced_motion = gentle
	settings.sound_enabled = sound
	audio._kill_bgm_tween()
	audio._stop_music()
	audio._stop_effects()
	await create_timer(0.3).timeout
	await settle()
	print("CONFRONTATION_CHECKS failures="+str(failures))
	quit(1 if failures else 0)
