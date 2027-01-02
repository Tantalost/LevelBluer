extends SceneTree
var failures: int = 0
var audio: Node
var settings: Node
var speech_requests: int = 0
var reaction_requests: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func wait(seconds: float = 0.1) -> void:
	await create_timer(seconds).timeout

func voices() -> int:
	var total: int = 0
	for player: AudioStreamPlayer in audio.sfx_pool.get_children():
		if player.playing: total += 1
	return total

func music_voices() -> int:
	var total: int = 0
	for player: AudioStreamPlayer in audio._decks:
		if player.playing: total += 1
	return total

func _run() -> void:
	audio = root.get_node("AudioManager")
	settings = root.get_node("SettingsService")
	# Use bundled fallback tracks on an offline device.
	for bank: Dictionary in [audio.LEARNING_TRACKS, audio.STORY_TRACKS]:
		for key: String in bank: audio._learning_retry_after[key] = Time.get_ticks_msec() + 60000
	var old: Array = [settings.music_enabled, settings.sound_enabled, settings.music_volume, settings.sfx_volume, settings.master_volume, settings.dialogue_blips_enabled, settings.text_speed]
	settings.music_enabled = true
	settings.sound_enabled = true
	settings.music_volume = 55
	settings.sfx_volume = 70
	settings.master_volume = 80
	audio._focus_lost = false
	audio._app_paused = false
	audio._apply_buses()
	var title_source: Control = Control.new()
	root.add_child(title_source)
	var music_bus: int = AudioServer.get_bus_index("BGM")
	audio.set_story_duck(title_source, 0.3)
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(music_bus)), 0.55 * 0.3), "Story title ducks music without changing preference")
	check(settings.music_volume == 55, "Music preference survives title duck")
	settings.music_enabled = false
	audio._apply_buses()
	check(AudioServer.is_bus_mute(music_bus), "Story duck respects music mute")
	settings.music_volume = 40
	audio._apply_buses()
	audio.set_story_duck(title_source, 1.0)
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(music_bus)), 0.4), "Duck release restores the latest volume, not a stale snapshot")
	audio.set_story_duck(title_source, 0.3)
	title_source.queue_free()
	await wait()
	check(is_equal_approx(audio._story_duck_gain, 1.0), "Freed title owner cannot leave music permanently ducked")
	settings.music_enabled = true
	settings.music_volume = 55
	audio._apply_buses()
	check(audio._tracks.size() == 7 and audio._tracks.has("hearing_debate") and audio._sounds.size() == 15 and audio._opening_cues.size() == 8, "Original audio, terminal commands, hearing scores, morning assets and cinematic mixes load")
	for key: String in audio._tracks:
		var stream: AudioStream = audio._tracks[key]
		var looping: bool = stream.loop_mode == AudioStreamWAV.LOOP_FORWARD if stream is AudioStreamWAV else (stream as AudioStreamOggVorbis).loop
		check(looping and stream.get_length() >= 17.0, "Music loops are long, nonempty and looping: " + key)
	for key: String in audio._sounds:
		var stream: AudioStreamWAV = audio._sounds[key]
		check(stream.get_length() > 0.05 and stream.get_length() < 1.0, "Short, nonempty cue: " + key)
	# Disclaimer is deliberately silent, including its Continue button.
	audio._on_screen_changed(&"intro")
	await wait()
	audio.play_sfx("ui_click")
	check(voices() == 0 and music_voices() == 0, "Disclaimer stays silent")
	audio._on_screen_changed(&"splash")
	await wait(0.8)
	check(audio.bgm_player.stream == audio._tracks.loading and music_voices() == 1, "Loading selects its own loop")
	audio.play_sfx("loading_ready")
	check(voices() == 1, "Ready sting plays independently of music")
	audio._stop_effects()
	# Intermediate routes coalesce and equal tracks do not restart.
	audio._on_screen_changed(&"dashboard")
	audio._on_screen_changed(&"lesson_player")
	await wait(1.7)
	check(audio.bgm_player.stream == audio._tracks.get("lesson_focus", audio._tracks.study) and music_voices() == 1, "Final route wins without stacked music")
	audio._on_screen_changed(&"codex")
	await wait(.8)
	check(audio.bgm_player.stream == audio._tracks.get("story_mystery", audio._tracks.hearing_decision), "Codex selects mystery music or its offline fallback")
	audio._on_screen_changed(&"module_intro")
	await wait(0.8)
	var position: float = audio.bgm_player.get_playback_position()
	audio._on_screen_changed(&"survey_chapter")
	await wait()
	check(audio.bgm_player.stream == audio._tracks.study and music_voices() == 1, "Module prologue uses restrained study music")
	check(audio.bgm_player.get_playback_position() >= position, "Shared study loop does not restart")
	check(is_equal_approx(audio.bgm_player.volume_linear, 0.50), "Prologue keeps music below narration")
	audio._on_screen_changed(&"dashboard")
	await wait(0.8)
	# Rapid target changes must cancel old fade callbacks and stop the unused deck.
	audio.play_bgm(audio._tracks.hub, 0.2)
	await wait(0.05)
	audio.play_bgm(audio._tracks.pvp, 0.2)
	await wait(0.3)
	check(audio.bgm_player.stream == audio._tracks.pvp and music_voices() == 1, "Interrupted crossfade settles on newest track")
	check(is_equal_approx(audio.bgm_player.volume_linear, audio.MUSIC_GAIN), "Crossfade ends at nominal gain")
	audio._on_screen_changed(&"dashboard")
	await wait()
	audio._on_dashboard_mode(&"PVP")
	await wait(0.8)
	check(audio.bgm_player.stream == audio._tracks.pvp, "PvP mode selects darker loop")
	# Muted navigation must remember the new destination, not resume the old song.
	settings.music_enabled = false
	audio._apply_buses()
	audio._on_screen_changed(&"lesson_player")
	await wait()
	check(music_voices() == 0, "Music toggle stops both decks")
	settings.music_enabled = true
	audio._apply_buses()
	await wait(0.8)
	check(audio.bgm_player.stream == audio._tracks.get("lesson_focus", audio._tracks.study) and music_voices() == 1, "Unmute uses latest screen's track")
	settings.music_volume = 25
	audio._apply_buses()
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("BGM"))), 0.25), "Independent music volume uses the BGM bus")
	# Pause/background handling never resumes stale effects.
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(audio.bgm_player.stream_paused, "Focus loss pauses music")
	audio._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(audio.bgm_player.stream_paused, "Focus alone does not override application suspension")
	audio.play_sfx("ui_notification")
	check(voices() == 0, "No effects while backgrounded")
	audio._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not audio.bgm_player.stream_paused, "Resume restores music")
	# A dynamically added button is connected once; disabled and hidden controls are silent.
	var button: Button = Button.new()
	root.add_child(button)
	audio._on_node_added(button)
	audio._last_sound.clear()
	button.pressed.emit()
	button.pressed.emit()
	check(voices() == 1, "Rapid/double button signals play one click")
	audio._stop_effects()
	audio._last_sound.clear()
	button.disabled = true
	button.pressed.emit()
	check(voices() == 0, "Disabled button is silent")
	button.disabled = false
	button.hide()
	button.pressed.emit()
	check(voices() == 0, "Hidden button is silent")
	button.show()
	settings.sound_enabled = false
	audio._apply_buses()
	button.pressed.emit()
	check(voices() == 0 and music_voices() == 1, "SFX toggle leaves music independent")
	settings.sound_enabled = true
	audio._apply_buses()
	paused = true
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.pressed.emit()
	check(voices() == 1, "Pause-menu UI can still make sound")
	paused = false
	button.queue_free()
	audio._stop_effects()
	for i: int in 25:
		audio._last_sound.clear()
		audio.play_sfx("ui_notification")
	check(voices() <= 8 and audio.sfx_pool.get_child_count() == 8, "Effect bursts never allocate unbounded players")
	audio._on_screen_changed(&"gameplay")
	await wait(0.8)
	check(music_voices() == 0, "UI music does not leak into battle")
	await _test_dialogue_blips()
	await _test_dialogue_reactions()
	_test_module_dialogue_coverage()
	await _test_opening_audio()
	# Validate persistence through the real service code, redirected to an ignored test file.
	var source: GDScript = load("res://src/autoload/settings_service.gd") as GDScript
	var isolated: GDScript = GDScript.new()
	isolated.source_code = source.source_code.replace("user://settings.cfg", "res://.godot/audio_settings_test.cfg")
	check(isolated.reload() == OK, "Isolated settings service compiles")
	var prefs: Node = isolated.new()
	root.add_child(prefs)
	prefs.music_volume = 37
	prefs.music_enabled = false
	prefs.sound_enabled = false
	prefs.dialogue_blips_enabled = false
	prefs.save_settings()
	prefs.music_volume = 99
	prefs.music_enabled = true
	prefs.sound_enabled = true
	prefs.dialogue_blips_enabled = true
	prefs.load_settings()
	check(prefs.music_volume == 37 and not prefs.music_enabled and not prefs.sound_enabled, "Music volume and mute preferences round-trip")
	check(not prefs.dialogue_blips_enabled, "Dialogue preference round-trips independently")
	prefs.queue_free()
	# Opening Settings reads preferences without firing save handlers.
	var scene: PackedScene = load("res://src/ui/screens/settings/settings_screen.tscn") as PackedScene
	var panel: Control = scene.instantiate()
	root.add_child(panel)
	panel.on_enter({})
	panel._select(1)
	var music_slider: HSlider = panel._fields.music_volume.get_child(0)
	var music_val: Label = panel._fields.music_volume.get_child(1)
	var dialogue_toggle: Button = panel._fields.dialogue_blips_enabled.get_child(1)
	check(music_slider.value == settings.music_volume, "Music slider reflects saved preferences")
	check(dialogue_toggle.button_pressed == settings.dialogue_blips_enabled, "Dialogue toggle reflects preferences without saving")
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = dimensions
		await wait()
		var scroll: ScrollContainer = panel.get_node("SafeAreaContainer/ScreenLayout/ScrollContainer") as ScrollContainer
		scroll.ensure_control_visible(music_slider)
		await wait()
		var physical_scale: float = root.get_final_transform().get_scale().y
		check(scroll.get_global_rect().grow(1).encloses(music_slider.get_global_rect()), "Music slider reachable in landscape: %s / %s / %s" % [dimensions, scroll.get_global_rect(), music_slider.get_global_rect()])
		check(music_slider.size.y * physical_scale >= 48.0, "Music slider retains a 48px touch target")
		check(music_val.get_theme_font_size("font_size") * physical_scale >= 16.0, "Music volume label remains readable")
		scroll.ensure_control_visible(dialogue_toggle)
		await wait()
		check(scroll.get_global_rect().grow(1).encloses(dialogue_toggle.get_global_rect()), "Dialogue toggle reachable: %s / %s" % [scroll.get_global_rect(), dialogue_toggle.get_global_rect()])
		check(dialogue_toggle.size.y * physical_scale >= 48.0, "Dialogue toggle retains touch size")
		if "--render" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/audio_settings_%dx%d.png" % [dimensions.x, dimensions.y])
	panel.queue_free()
	settings.music_enabled = old[0]
	settings.sound_enabled = old[1]
	settings.music_volume = old[2]
	settings.sfx_volume = old[3]
	settings.master_volume = old[4]
	settings.dialogue_blips_enabled = old[5]
	settings.text_speed = old[6]
	audio._on_screen_changed(&"intro")
	audio._apply_buses()
	await wait()
	print("[GAME AUDIO] failures=%d" % failures)
	quit(1 if failures else 0)

func _test_opening_audio() -> void:
	var owner: Control = Control.new()
	root.add_child(owner)
	audio.set_opening_morning(owner, true)
	audio._on_screen_changed(&"opening")
	await wait(0.8)
	check(audio.bgm_player.stream == audio._tracks.morning and music_voices() == 1, "Opening uses its distinct morning loop")
	for cue: String in ["alarm", "thump", "shuffle"]:
		var stream: AudioStreamWAV = audio._opening_cues[cue]
		check(stream.get_length() > 0.1 and stream.get_length() < 1.0, "Opening cue is short: " + cue)
		audio.play_opening_cue(cue, owner)
		check(audio.dialogue_player.playing and audio.dialogue_player.stream == stream, "Opening cue plays: " + cue)
	audio.pause_opening_audio(owner, true)
	check(not audio.dialogue_player.playing and audio.bgm_player.stream_paused, "Opening menu stops cues and pauses music")
	audio.play_opening_cue("alarm", owner)
	check(not audio.dialogue_player.playing, "Paused opening cannot start delayed cues")
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(audio.bgm_player.stream_paused, "Refocusing cannot override the opening menu")
	audio.pause_opening_audio(owner, false)
	check(not audio.bgm_player.stream_paused and not audio.dialogue_player.playing, "Resume restores music without replaying old cues")
	settings.sound_enabled = false
	audio._apply_buses()
	audio.play_opening_cue("thump", owner)
	check(not audio.dialogue_player.playing, "Opening cues respect SFX mute")
	settings.sound_enabled = true
	audio._apply_buses()
	audio.set_opening_morning(owner, false)
	await wait(0.8)
	check(music_voices() == 0, "Morning music fades out before the dark ending")
	for cue: String in ["takeover", "meeting", "montage", "closing", "rewind"]:
		var expected: float = {"takeover": 6.0, "meeting": 7.0, "montage": 9.0, "closing": 6.0, "rewind": 1.0}[cue]
		check(absf(audio._opening_cues[cue].get_length() - expected) < 0.01, "Cinematic score duration: " + cue)
		audio.play_opening_score(cue, owner)
		check(audio.dialogue_player.playing and audio._opening_score, "Scene mix uses the bounded source-owned player: " + cue)
		audio.pause_opening_audio(owner, true)
		check(audio.dialogue_player.stream_paused, "Menu pauses cinematic score without losing its place")
		audio.pause_opening_audio(owner, false)
		check(not audio.dialogue_player.stream_paused, "Resume continues cinematic score")
	audio.cut_opening_audio(owner)
	check(music_voices() == 0 and voices() == 0 and not audio.dialogue_player.playing, "Silence cut stops music, UI tails and scene audio")
	var takeover_pcm: AudioStreamWAV = AudioStreamWAV.load_from_file("res://assets/audio/sfx/opening_takeover.wav")
	var closing_pcm: AudioStreamWAV = AudioStreamWAV.load_from_file("res://assets/audio/sfx/opening_closing.wav")
	var silent_start: bool = true
	for sample: int in int(takeover_pcm.mix_rate * 0.6):
		if takeover_pcm.data.decode_s16(sample * 2) != 0:
			silent_start = false
			break
	check(silent_start, "Takeover PCM is completely silent for the first 0.6 seconds")
	var silent_tail: bool = true
	for sample: int in range(int(ceil(closing_pcm.mix_rate * 2.8)), closing_pcm.data.size() / 2):
		if closing_pcm.data.decode_s16(sample * 2) != 0:
			silent_tail = false
			break
	check(silent_tail, "Closing heartbeat has no tail after the final word")
	audio.release_opening_audio(owner)
	audio._on_screen_changed(&"dashboard")
	await wait(0.8)
	check(music_voices() == 1, "Leaving opening restores dashboard music")
	owner.queue_free()

func _test_dialogue_blips() -> void:
	settings.dialogue_blips_enabled = true
	settings.text_speed = "normal"
	check(audio._voice_streams.size() == 4 and audio.dialogue_player.bus == &"SFX", "Four original voices share SFX volume")
	var distinct: Dictionary = {}
	for speaker: String in audio._voice_streams:
		var stream: AudioStreamWAV = audio._voice_streams[speaker]
		check(stream.get_length() > 0.05 and stream.get_length() < 0.07 and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Short one-shot speech: " + speaker)
		check(stream.data.decode_s16(0) == 0 and stream.data.decode_s16(stream.data.size() - 2) == 0, "Sample fades to silence: " + speaker)
		distinct[hash(stream.data)] = true
	check(distinct.size() == 4, "Each speaker has a distinct waveform")
	if "--voice-preview" in OS.get_cmdline_user_args():
		_export_voice_preview()
	var owner: Control = Control.new()
	root.add_child(owner)
	for speaker: String in ["Alex", "Mia", "Ms. Reyes", "Leah"]:
		audio._last_blip_ms = -10000
		audio.play_dialogue_blip(speaker, "neutral", 3, owner)
		check(audio.dialogue_player.playing and audio.dialogue_player.stream == audio._voice_streams[speaker], "Speaker voice plays: " + speaker)
		var pitch: float = audio.dialogue_player.pitch_scale
		audio.play_dialogue_blip(speaker, "worried", 4, owner)
		check(audio.dialogue_player.pitch_scale == pitch, "Cooldown prevents per-frame restarts")
		audio._last_blip_ms = -10000
		audio.play_dialogue_blip(speaker, "worried", 3, owner)
		check(is_equal_approx(audio.dialogue_player.pitch_scale - pitch, 0.04), "Subtle expression pitch change")
		audio.stop_dialogue_blips(owner)
	for setting: String in ["dialogue_blips_enabled", "sound_enabled", "sfx_volume", "master_volume"]:
		var previous: Variant = settings.get(setting)
		settings.set(setting, false if previous is bool else 0)
		audio._apply_buses()
		audio._last_blip_ms = -10000
		audio.play_dialogue_blip("Alex", "neutral", 3, owner)
		check(not audio.dialogue_player.playing, "Blips respect " + setting)
		settings.set(setting, previous)
	audio._apply_buses()
	var workspace: Control = load("res://src/gameplay/decision/decision_workspace.gd").new()
	root.add_child(workspace)
	workspace.set_process(false)
	workspace.configure_speech_blips("mod_01", 1)
	workspace.speech_blip_requested.connect(func(_speaker: String, _emotion: String, _letter: int) -> void: speech_requests += 1)
	var lines: Array[Dictionary] = [{"speaker": "Alex", "text": "abc,   def ghi jkl mno pqr stu vwx yz"}]
	workspace.show_story(lines, "VOICE TEST")
	audio._last_blip_ms = -10000
	workspace._process(3.1 / 42.0)
	check(speech_requests == 1 and audio.dialogue_player.playing, "Typewriter signals blip after three revealed letters")
	workspace._process(4.0 / 42.0)
	check(speech_requests == 1, "Punctuation and spaces do not trigger blips")
	workspace._reveal_line()
	check(not audio.dialogue_player.playing and speech_requests == 1, "Skip stops immediately without sounding skipped text")
	workspace.show_story(lines, "VOICE TEST")
	audio._last_blip_ms = -10000
	workspace._process(3.1 / 42.0)
	workspace.set_interaction_locked(true)
	check(not audio.dialogue_player.playing, "Story pause/lock stops current sound")
	workspace.set_interaction_locked(false)
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Mia", "neutral", 3, workspace)
	workspace._review_open = true
	workspace._refresh_controls()
	check(not audio.dialogue_player.playing, "Opening logs silences speech")
	workspace._review_open = false
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Mia", "neutral", 3, workspace)
	workspace._mail_open = true
	workspace._refresh_controls()
	check(not audio.dialogue_player.playing, "Opening phone silences speech")
	workspace._mail_open = false
	for module_id: String in ["mod_03", "", "unknown"]:
		workspace.configure_speech_blips(module_id, 1)
		workspace.show_story(lines, "OUT OF SCOPE")
		var before: int = speech_requests
		workspace._process(0.1)
		check(speech_requests == before, "Unrequested modules remain silent")
	workspace.configure_speech_blips("mod_01", 1)
	settings.text_speed = "instant"
	workspace.show_story(lines, "INSTANT")
	var before: int = speech_requests
	workspace._process(1.0)
	check(speech_requests == before and not audio.dialogue_player.playing, "Instant text remains silent")
	settings.text_speed = "normal"
	workspace.show_story(lines, "STALL")
	workspace._process(10.0)
	check(speech_requests == before, "Frame stall cannot emit a backlog")
	for speaker: String in ["", "Narrator", "Unknown"]:
		audio._last_blip_ms = -10000
		audio.play_dialogue_blip(speaker, "neutral", 3, workspace)
		check(not audio.dialogue_player.playing, "Unknown/narrator stays silent")
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Alex", "neutral", 3, workspace)
	workspace.hide()
	check(not audio.dialogue_player.playing, "Hiding workspace stops its blip")
	workspace.show()
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Alex", "neutral", 3, workspace)
	paused = true
	audio._process(0.0)
	check(not audio.dialogue_player.playing, "Tree pause silences dialogue but not UI effects")
	paused = false
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Alex", "neutral", 3, workspace)
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not audio.dialogue_player.playing, "Backgrounding stops speech")
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Alex", "neutral", 3, workspace)
	workspace.free()
	check(not audio.dialogue_player.playing, "Removing workspace stops its sound")
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Alex", "neutral", 3, owner)
	audio._on_screen_changed(&"dashboard")
	check(not audio.dialogue_player.playing, "Navigation stops speech before transition")
	owner.queue_free()
	audio._on_screen_changed(&"gameplay")
	await wait()

func _test_module_dialogue_coverage() -> void:
	var workspace: Control = load("res://src/gameplay/decision/decision_workspace.gd").new()
	root.add_child(workspace)
	workspace.set_process(false)
	settings.text_speed = "normal"
	settings.dialogue_blips_enabled = true
	var stage_count: int = 0
	var line_count: int = 0
	for module_id: String in ["mod_01", "mod_02"]:
		for stage_id: int in range(1, 11):
			workspace.configure_speech_blips(module_id, stage_id)
			check(workspace._speech_blips_enabled, "%s/%d enables story audio" % [module_id, stage_id])
			var stage: Dictionary = DecisionScenarios.get_stage(module_id, stage_id)
			var lines: Array[Dictionary] = []
			_collect_spoken_lines(stage, lines)
			if module_id == "mod_01" and stage_id == 10:
				check(lines.is_empty(), "School final assessment has no typewriter dialogue; instructions stay silent")
				continue
			check(not lines.is_empty(), "%s/%d has authored dialogue to validate" % [module_id, stage_id])
			stage_count += 1
			for line: Dictionary in lines:
				line_count += 1
				var speaker: String = str(line.speaker)
				var emotion: String = DialogueEmotion.of(line)
				check(audio._voice_streams.has(speaker), "Authored speaker has a voice: " + speaker)
				if emotion != "neutral":
					check(audio._reaction_streams.has(speaker + "/" + audio._reaction_kind(emotion)), "Authored reaction has a sound: " + speaker + "/" + emotion)
			# Exercise real typewriter signals with an authored opening in every story stage.
			var opening: Array[Dictionary] = DecisionScenarios.dialogue_lines(stage, "opening")
			check(not opening.is_empty(), "Stage has an opening")
			if opening.is_empty():
				continue
			workspace.show_story(opening, "ROLLOUT CHECK")
			audio._last_reaction_ms = -10000
			workspace._process(0.001)
			var speaker: String = str(opening[0].speaker)
			var emotion: String = DialogueEmotion.of(opening[0])
			if emotion != "neutral":
				check(audio.dialogue_player.playing and audio.dialogue_player.stream == audio._reaction_streams[speaker + "/" + audio._reaction_kind(emotion)], "Opening reaction reaches audio: %s/%d" % [module_id, stage_id])
			audio.stop_dialogue_blips(workspace)
			audio._last_blip_ms = -10000
			workspace._pause_remaining = 0.0
			for frame: int in 30:
				workspace._process(1.0 / 60.0)
				if audio.dialogue_player.playing:
					break
			check(audio.dialogue_player.playing and audio.dialogue_player.stream == audio._voice_streams[speaker], "Opening speech reaches audio: %s/%d" % [module_id, stage_id])
			workspace._reveal_line()
			check(not audio.dialogue_player.playing, "Every stage can skip safely")
	for stage_id: int in [0, 11, -1]:
		workspace.configure_speech_blips("mod_02", stage_id)
		check(not workspace._speech_blips_enabled, "Invalid stage is not opted into audio")
	check(stage_count == 19, "All nineteen authored story stages covered, plus silent school exam")
	print("[DIALOGUE ROLLOUT] stages=%d authored_lines=%d" % [stage_count, line_count])
	workspace.free()

func _collect_spoken_lines(value: Variant, lines: Array[Dictionary]) -> void:
	if value is Dictionary:
		var row: Dictionary = value as Dictionary
		if row.has("speaker") and row.has("text") and not str(row.speaker).is_empty():
			lines.append(row)
		for child: Variant in row.values():
			_collect_spoken_lines(child, lines)
	elif value is Array:
		for child: Variant in value as Array:
			_collect_spoken_lines(child, lines)

func _export_voice_preview() -> void:
	# Optional audition only, in ignored .godot/. Order: Alex, Mia, Ms. Reyes.
	var rate: int = audio.BLIP_RATE
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(rate * 7 * 2)
	bytes.fill(0)
	var section: int = 0
	for speaker: String in ["Alex", "Mia", "Ms. Reyes"]:
		var stream: AudioStreamWAV = audio._voice_streams[speaker]
		for syllable: int in 12:
			var offset: int = int((0.25 + section * 2.25 + syllable * 0.12) * rate)
			for sample: int in stream.data.size() / 2:
				# Nominal player -6dB, default SFX 70%, master 80%.
				bytes.encode_s16((offset + sample) * 2, int(stream.data.decode_s16(sample * 2) * db_to_linear(-6.0) * 0.70 * 0.80))
		section += 1
	var preview: AudioStreamWAV = AudioStreamWAV.new()
	preview.format = AudioStreamWAV.FORMAT_16_BITS
	preview.mix_rate = rate
	preview.data = bytes
	check(preview.save_to_wav("res://.godot/dialogue-voices-preview.wav") == OK, "Original voice audition exported")

func _test_dialogue_reactions() -> void:
	check(audio._reaction_streams.size() == 24, "Six reactions retain each of four character timbres")
	var fingerprints: Dictionary = {}
	for key: String in audio._reaction_streams:
		var stream: AudioStreamWAV = audio._reaction_streams[key]
		check(stream.get_length() >= 0.17 and stream.get_length() <= 0.29, "Reaction is brief: " + key)
		check(stream.data.decode_s16(0) == 0 and stream.data.decode_s16(stream.data.size() - 2) == 0, "Reaction endpoints are silent")
		fingerprints[hash(stream.data)] = true
	check(fingerprints.size() == 24, "Reactions and speakers have distinct waveforms")
	var workspace: Control = load("res://src/gameplay/decision/decision_workspace.gd").new()
	root.add_child(workspace)
	workspace.set_process(false)
	workspace.configure_speech_blips("mod_01", 1)
	workspace.speech_reaction_requested.connect(func(_speaker: String, _emotion: String) -> void: reaction_requests += 1)
	var lines: Array[Dictionary] = [
		{"speaker": "Alex", "text": "Wait, what just happened?", "emotion": "shocked"},
		{"speaker": "Alex", "text": "That cannot be right.", "emotion": "shocked"},
		{"speaker": "Alex", "text": "Let's check together.", "emotion": "neutral"},
		{"speaker": "Mia", "text": "Oh! That surprised me.", "emotion": "shocked"},
	]
	workspace.show_story(lines, "REACTION TEST")
	check(reaction_requests == 0, "Preparing a line does not sound a hidden reaction")
	audio._last_reaction_ms = -10000
	workspace._process(0.01)
	check(reaction_requests == 1 and audio._reaction_active and audio.dialogue_player.playing, "Shock cues once at active line start")
	var reaction: AudioStream = audio.dialogue_player.stream
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Alex", "shocked", 3, workspace)
	check(audio.dialogue_player.stream == reaction, "Typing blips do not interrupt a reaction")
	audio.play_dialogue_reaction("Mia", "sad", workspace)
	check(audio.dialogue_player.stream == reaction, "Rapid emotion changes cannot stack cues")
	workspace._reveal_line()
	check(not audio.dialogue_player.playing and not audio._reaction_active, "Skip also stops reactions")
	workspace._continue()
	workspace._process(0.01)
	check(reaction_requests == 1, "Consecutive same-speaker/same-emotion lines stay restrained")
	workspace._reveal_line()
	workspace._continue()
	workspace._process(0.01)
	check(reaction_requests == 1, "Neutral line has no reaction")
	workspace._reveal_line()
	workspace._continue()
	audio._last_reaction_ms = -10000
	workspace._process(0.01)
	check(reaction_requests == 2 and audio.dialogue_player.stream == audio._reaction_streams["Mia/shocked"], "New emotional beat uses the active character's timbre")
	await wait(0.3)
	audio._last_blip_ms = -10000
	audio.play_dialogue_blip("Mia", "shocked", 3, workspace)
	check(not audio._reaction_active and audio.dialogue_player.stream == audio._voice_streams.Mia, "Regular speech resumes after reaction")
	workspace._reveal_line()
	workspace.show_story(lines, "SKIP BEFORE START")
	workspace._reveal_line()
	workspace._process(0.5)
	check(reaction_requests == 2, "Skipping before first frame cannot play a delayed reaction")
	workspace.show_story(lines, "OVERLAY")
	workspace._review_open = true
	workspace._process(0.1)
	check(reaction_requests == 2, "Log view never starts reaction")
	workspace._review_open = false
	workspace.configure_speech_blips("mod_03", 1)
	workspace._process(0.1)
	check(reaction_requests == 2, "Leaving supported modules clears pending reaction")
	for setting: String in ["dialogue_blips_enabled", "sound_enabled", "sfx_volume", "master_volume", "text_speed"]:
		var previous: Variant = settings.get(setting)
		settings.set(setting, "instant" if setting == "text_speed" else (false if previous is bool else 0))
		audio._last_reaction_ms = -10000
		audio.play_dialogue_reaction("Alex", "shocked", workspace)
		check(not audio.dialogue_player.playing, "Reaction respects " + setting)
		settings.set(setting, previous)
	audio._last_reaction_ms = -10000
	audio.play_dialogue_reaction("Ms. Reyes", "relieved", workspace)
	settings.dialogue_blips_enabled = false
	audio._apply_buses()
	check(not audio.dialogue_player.playing, "Muting stops an in-flight reaction")
	settings.dialogue_blips_enabled = true
	audio._apply_buses()
	audio._last_reaction_ms = -10000
	audio.play_dialogue_reaction("Ms. Reyes", "relieved", workspace)
	workspace.free()
	check(not audio.dialogue_player.playing, "Scene cleanup stops reaction")
	if "--voice-preview" in OS.get_cmdline_user_args():
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(audio.BLIP_RATE * 7 * 2)
		bytes.fill(0)
		var index: int = 0
		for emotion: String in ["shocked", "worried", "frustrated", "sad", "relieved", "determined"]:
			var stream: AudioStreamWAV = audio._reaction_streams["Alex/" + emotion]
			var start: int = int((0.25 + index) * audio.BLIP_RATE)
			for sample: int in stream.data.size() / 2:
				bytes.encode_s16((start + sample) * 2, int(stream.data.decode_s16(sample * 2) * db_to_linear(-6.0) * 0.70 * 0.80))
			index += 1
		var preview: AudioStreamWAV = AudioStreamWAV.new()
		preview.format = AudioStreamWAV.FORMAT_16_BITS
		preview.mix_rate = audio.BLIP_RATE
		preview.data = bytes
		check(preview.save_to_wav("res://.godot/dialogue-reactions-preview.wav") == OK, "Reaction audition exported")
