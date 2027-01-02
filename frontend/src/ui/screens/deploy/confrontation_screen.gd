extends BaseScreen
## Mobile hearing controller. Widgets emit intent; only this owner mutates a run.
var Case: GDScript = preload("res://src/gameplay/decision/confrontation_chapter.gd")
const Perks: GDScript = preload("res://src/gameplay/decision/story_perks.gd")
const W: GDScript = preload("res://src/ui/screens/deploy/confrontation_widgets.gd")
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const VoicePlayer: GDScript = preload("res://src/gameplay/decision/story_voice_player.gd")
const PhoneViews: GDScript = preload("res://src/gameplay/decision/phone_app_views.gd")
@export_group("Evidence command animation")
## Order: anticipation, terminal entrance, typing, confirmation, return.
@export var command_durations: PackedFloat32Array = [.25,.40,.80,.45,.70]
## Godot ease() curve per state; entrance adds a small controlled overshoot.
@export var command_curves: PackedFloat32Array = [.25,.22,1.0,.3,.25]
@export var command_sounds: PackedStringArray = ["command_open","command_snap","command_type","command_ready","command_send"]
@export var command_sound_offsets: PackedFloat32Array = [0,0,0,0,0]
@export_range(.1,.8,.01) var command_fire_duration: float = .32
@export var command_fire_curve: float = 2.0
@export var command_fire_sound: String = "command_send"
var state: Dictionary = {}
var _case_context: Dictionary = {}
var _testing: bool = false
var _replay: bool = false
var _active: bool = false
var _backgrounded: bool = false
var _owner: String = ""
var _signed: bool = false
var _u: float = 1.0
var _safe: SafeAreaContainer
var _layout: VBoxContainer
var _body: Control
var _overlay: Control
var _shade: ColorRect
var _stage: Control
var _title: Label
var _credit: Label
var _bar: ProgressBar
var _elapsed: float = 0.0
var _voice: int = 0
var _held: bool = false
var _armed: String = ""
var _impact: bool = false
var _rebuild_pending: bool = false
var _response_portrait: Control
var _response_speaker: String = ""
var _response_panel: PanelContainer
var _response_scroll: ScrollContainer
var _admission_records: VBoxContainer
var _admission_transcript: RichTextLabel
var _dialogue_arrow: Button
var _dialogue: Label
var _letters: float = 0.0
var _dialogue_next: Callable
var _dialogue_text: String = ""
var _dialogue_lines: PackedStringArray = []
var _dialogue_line: int = 0
var _cinematic_art: TextureRect
var _rebuttal_fx: W.RebuttalImpact
var _chat_text: RichTextLabel
var _chat_status: Label
var _chat_match: Button
var _final_cards: HBoxContainer
var _final_record_buttons: Array[Button] = []
var _final_portrait: Control
var _final_link: Control
var _final_linking: float = -1.0
var _final_opening: W.TitleImpact
var _final_opening_time: float = 0.0
var _final_opening_done: bool = false
var _final_opening_cued: bool = false
var _result_audio: AudioStreamPlayer
var _suspect_selected: String = ""
var _round_intro: float = 0.0
var _recalling_claim: bool = false
var _impact_position: Vector2 = Vector2(.47,.48)
var _reflecting: bool = false
var _counter_sound: bool = false
var _connecting: bool = false
var _arrival_cue: int = -1
var _command_fx: W.CommandAnimation
var _pending_command: String = ""
var _pending_weak: String = ""
var _story_voice: VoicePlayer = VoicePlayer.new()
var _story_cue: String = ""
var _dialogue_voices: Dictionary = {}
var _dialogue_sources: PackedInt32Array = []
var _feedback_voice: bool = false
var _background: ColorRect
var _voice_page_times: PackedFloat32Array = []
var _voice_page_start: int = 0
var _voice_waiting_for_continue: bool = false
var _voiced_dialogue_page: int = -1
var _ending_caption: Label
var _memory_data: Dictionary = {}
var _memory_key: String = ""
var _memory_time: float = 0.0
var _memory_flash: ColorRect
var _memory_call: Control
const MEMORY_ENTRY_SECONDS: float = .65

func _ready() -> void:
	_background = ColorRect.new()
	_background.color = W.BG
	_background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_background)
	_safe = SafeAreaContainer.new()
	_safe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_safe)
	get_viewport().size_changed.connect(_queue_build)
	AssetManager.sync_finished.connect(_art_ready)
	AuthService.session_changed.connect(_session_changed)
	PlayerManager.progress_changed.connect(_refresh_reward_receipt)
	_result_audio = AudioStreamPlayer.new()
	_result_audio.bus = &"Master"
	_result_audio.stream = preload("res://assets/audio/bgm/chapter_complete.wav")
	add_child(_result_audio)
	_result_audio.finished.connect(func() -> void: AudioManager.set_story_duck(self,1.0))
	SettingsService.settings_changed.connect(_sync_result_audio)
	add_child(_story_voice)

func on_enter(args: Dictionary) -> void:
	var definition: GDScript = PlayerManager.story_definition(str(args.get("chapter_id","mod_01_ch_05")))
	if definition == null or definition.get("HEARING") != true:
		_active = false
		return
	Case = definition
	_stop_voice()
	_prefetch_ending()
	_case_context = Case.hearing_context(PlayerManager.chapter_progress) if Case.has_method("hearing_context") else {}
	_suspect_selected = ""
	_dialogue_text = ""
	_final_linking = -1.0
	_final_opening_time = 0.0
	_final_opening_done = false
	_final_opening_cued = false
	_elapsed = 0
	_round_intro = 0
	_recalling_claim = false
	_voice = 0
	_held = false
	_armed = ""
	_reflecting = false
	_connecting = false
	_testing = args.get("test",false) == true
	_replay = args.get("replay",false) == true
	_owner = AuthService.participant_code()
	_signed = AuthService.is_signed_in()
	_active = true
	state = PlayerManager.begin_story_attempt(Case.ID,_replay,not _testing)
	AudioManager.set_opening_morning(self,false)
	show()
	_build()

func _valid() -> bool:
	return _active and not state.is_empty() and _owner == AuthService.participant_code() and _signed == AuthService.is_signed_in()

func _interactive() -> bool:
	return _valid() and not _backgrounded and not is_instance_valid(_overlay)

func _save() -> void:
	if _valid(): PlayerManager.save_story_attempt(state,_replay,not _testing,Case.ID)

func on_exit() -> void:
	AudioManager.release_story_music(self)
	_save()
	_cancel_command()
	_active = false
	_stop_voice()
	# The current saved cutaway step replays on return; completed steps stay completed.
	if not state.is_empty() and state.phase == "lights" and _has_ending(): _elapsed = 0
	AudioManager.stop_dialogue_blips(self)
	AudioManager.release_opening_audio(self)
	_result_audio.stop()
	AudioManager.set_story_duck(self,1.0)
	hide()

func on_resume() -> void:
	if _owner != AuthService.participant_code() or _signed != AuthService.is_signed_in(): return
	_active = true
	show()
	AudioManager.set_opening_morning(self,false)
	if not state.is_empty() and state.phase == "prep" and not state.perk_run.is_empty():
		state.perk_run.loadout = PlayerManager.story_loadout(Case.ID, _replay)
		_save()
	_build()

func _session_changed(_value: bool) -> void:
	if _owner != AuthService.participant_code() or _signed != AuthService.is_signed_in():
		_cancel_command()
		_active = false
		_stop_voice()
		AudioManager.release_opening_audio(self)
		AudioManager.release_story_music(self)
		if is_instance_valid(_result_audio): _result_audio.stop()
		AudioManager.set_story_duck(self,1.0)
		hide()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_backgrounded = true
		_save()
		AudioManager.pause_opening_audio(self,true)
		AudioManager.pause_story_music(self,true)
		_suspend_voice()
	elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		_backgrounded = false
		AudioManager.pause_opening_audio(self,is_instance_valid(_overlay) or _held)
		AudioManager.pause_story_music(self,is_instance_valid(_overlay) or _held)
		_suspend_voice()
	if is_instance_valid(_result_audio): _sync_result_audio()

func _sync_result_audio() -> void:
	if not is_instance_valid(_result_audio): return
	_result_audio.stream_paused = _backgrounded or is_instance_valid(_overlay) or not _active
	_result_audio.volume_linear = SettingsService.music_volume/100.0*.65 if SettingsService.music_enabled else 0.0
	if not SettingsService.music_enabled:
		_result_audio.stop()
		AudioManager.set_story_duck(self,1.0)

func _art_ready(_success: bool) -> void:
	_queue_build()

func _queue_build() -> void:
	if _active and not _rebuild_pending:
		_rebuild_pending = true
		_build.call_deferred()

func _build() -> void:
	_rebuild_pending = false
	if not _active: return
	_u = W.unit(self)
	_safe.extra_margin = ceili(10*_u)
	_close_overlay()
	UI.clear(_safe)
	_dialogue = null
	_response_portrait = null
	_response_speaker = ""
	_response_panel = null
	_response_scroll = null
	_admission_records = null
	_admission_transcript = null
	_dialogue_arrow = null
	_cinematic_art = null
	_memory_flash = null
	_memory_call = null
	_rebuttal_fx = null
	_chat_text = null
	_final_cards = null
	_final_record_buttons.clear()
	_final_portrait = null
	_final_link = null
	_final_opening = null
	_stage = null
	_ending_caption = null
	_background.color = Color.BLACK if state.get("phase","") == "lights" and _has_ending() else W.BG
	_layout = UI.column(_safe,ceili(8*_u))
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation",ceili(10*_u))
	_layout.add_child(header)
	header.add_child(W.button("BACK",_menu,_u))
	_title = W.copy("CHAPTER 05 / "+str(Case.TITLE).to_upper(),_u,W.CYAN,16)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title)
	var credibility: VBoxContainer = UI.column(header,2)
	credibility.custom_minimum_size.x = 126*_u
	_credit = W.copy("",_u,W.CREAM,16)
	credibility.add_child(_credit)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 6*_u
	_bar.add_theme_stylebox_override("background",UI.box(W.CARD,W.CARD,0))
	_bar.add_theme_stylebox_override("fill",UI.box(W.GREEN,W.GREEN,0))
	credibility.add_child(_bar)
	if not state.is_empty() and state.phase in ["debate","final","comic"] and not state.perk_run.get("loadout",[]).is_empty():
		header.add_child(W.button("PERKS",_perk_menu,_u))
	header.add_child(W.button("MENU",_menu,_u))
	_body = Control.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_layout.add_child(_body)
	if state.is_empty():
		var locked: VBoxContainer = _column()
		locked.add_child(W.copy("Seal Chapters 1–4 to open this hearing.",_u))
		locked.add_child(W.button("CHAPTER SELECT",_leave,_u,true))
		return
	_credit.text = "CREDIBILITY / %d" % int(state.credibility)
	_bar.value = int(state.credibility)
	credibility.visible = state.phase != "lights" or not _has_ending()
	_sync_story_music()
	match str(state.phase):
		"prep": _prep()
		"suspect": _suspects()
		"intro": _intro()
		"debate": _debate()
		"rebuttal": _rebuttal()
		"final": _final_blow()
		"admission": _story(Case.ADMISSION[int(state.admission_step)],_next_admission,_text("resolution_art","story_bg_john_bed_night"),false,_case_voices("ADMISSION_VOICE",int(state.admission_step)))
		"comic": _comic()
		"animatic": _animatic()
		"aftermath": _story(Case.AFTERMATH[int(state.aftermath_step)],_next_aftermath,"opening_collector_meeting_v2" if state.aftermath_step >= int(Case.PRESENTATION.get("cutaway_step",999)) else _text("aftermath_art","opening_collector_meeting_v2"),false,_case_voices("AFTERMATH_VOICE",int(state.aftermath_step)))
		"lights": _lights()
		"done": _results()

func _column() -> VBoxContainer:
	var column: VBoxContainer = UI.column(_body,ceili(8*_u))
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return column

func _prep() -> void:
	if Case.ID == "mod_01_ch_05":
		_prep_case_briefing()
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.add_theme_constant_override("separation",ceili(16*_u))
	_body.add_child(row)
	var visual: VBoxContainer = UI.column(row,ceili(8*_u))
	visual.size_flags_horizontal = SIZE_EXPAND_FILL
	visual.add_child(W.copy("THE HEARING",_u,W.CREAM,28))
	var art: TextureRect = _hearing_art()
	art.size_flags_vertical = SIZE_EXPAND_FILL
	visual.add_child(art)
	var action_area: VBoxContainer = UI.column(row,ceili(8*_u))
	action_area.size_flags_horizontal = SIZE_EXPAND_FILL
	var actions: VBoxContainer = UI.scroll_column(action_area)
	actions.add_theme_constant_override("separation",ceili(8*_u))
	actions.add_child(_large_action("NEW EXHIBITS"+ (" / READ" if state.briefed else ""),_briefing))
	actions.add_child(_large_action("REVIEW CASE RECORD",_evidence.bind(true,false)))
	var loadout: Array = state.perk_run.get("loadout",[])
	actions.add_child(_large_action("SET PERKS / %d OF 2" % loadout.size(),_set_perks))
	var begin: Button = _large_action("FINISH PREPARATIONS",_begin,true)
	begin.disabled = not state.briefed
	if begin.disabled: begin.text = "READ EXHIBITS FIRST"
	action_area.add_child(begin)
	begin.tooltip_text = "Read the new exhibits before joining." if not state.briefed else "Enter the hearing"

func _prep_case_briefing() -> void:
	var briefing_unit: float = _u * clampf(size.y / _u / 440.0, 1.0, 1.5)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HearingPreparation"
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", ceili(16 * briefing_unit))
	_body.add_child(row)
	var cover: PanelContainer = UI.panel(row, W.PANEL)
	cover.size_flags_horizontal = SIZE_EXPAND_FILL
	cover.size_flags_stretch_ratio = 0.34
	cover.add_theme_stylebox_override("panel", UI.journal_box(W.PANEL, W.BORDER, ceili(12 * briefing_unit)))
	var visual: VBoxContainer = UI.column(cover, ceili(8 * briefing_unit))
	visual.add_child(W.copy("CASE FILE / MODULE 01", briefing_unit, W.CYAN, 14))
	visual.add_child(W.copy("THE HEARING", briefing_unit, W.CREAM, 26))
	var frame: PanelContainer = UI.panel(visual, W.BG)
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UI.box(W.BG, W.BORDER, ceili(3 * briefing_unit)))
	frame.add_child(_hearing_art())
	visual.add_child(W.copy("Challenge the claims.\nLet the evidence speak.", briefing_unit, W.CREAM, 18))
	var preparation: VBoxContainer = UI.column(row, ceili(8 * briefing_unit))
	preparation.size_flags_horizontal = SIZE_EXPAND_FILL
	preparation.size_flags_stretch_ratio = 0.66
	preparation.add_child(W.copy("PREPARE YOUR CASE", briefing_unit, W.CYAN, 24))
	var cards: VBoxContainer = UI.scroll_column(preparation)
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", ceili(8 * briefing_unit))
	var exhibits: Button = W.dossier_action("New exhibits", "Two new records from Sir Rham.", "ADDED TO CASE" if state.briefed else "REQUIRED / START HERE", IntelPixelIcon.Kind.ENVELOPE, _briefing, briefing_unit, true, state.briefed)
	exhibits.name = "PrepareExhibits"
	cards.add_child(exhibits)
	var support: HBoxContainer = HBoxContainer.new()
	support.add_theme_constant_override("separation", ceili(12 * briefing_unit))
	cards.add_child(support)
	var record: Button = W.dossier_action("Case record", "Revisit your evidence.", "REVIEW", IntelPixelIcon.Kind.FOLDER, _evidence.bind(true, false), briefing_unit)
	record.name = "PrepareCaseRecord"
	support.add_child(record)
	var loadout: Array = state.perk_run.get("loadout", [])
	var perks: Button = W.dossier_action("Perks", "%d / 2 equipped" % loadout.size(), "OPTIONAL", IntelPixelIcon.Kind.GEAR, _set_perks, briefing_unit)
	perks.name = "PreparePerks"
	support.add_child(perks)
	var footer: VBoxContainer = UI.column(preparation, ceili(6 * briefing_unit))
	footer.add_child(W.copy("Ready to enter. You can still review your case." if state.briefed else "Read New Exhibits to unlock the hearing.", briefing_unit, W.GREEN if state.briefed else W.ORANGE, 16))
	var begin: Button = W.button("BEGIN HEARING", _begin, briefing_unit, true)
	begin.name = "BeginHearing"
	begin.disabled = not state.briefed
	begin.accessibility_name = "Begin hearing" if state.briefed else "Begin hearing locked. Read New Exhibits first."
	footer.add_child(begin)

func _large_action(text: String, action: Callable, primary: bool = false) -> Button:
	var button: Button = W.button(text,action,_u,primary)
	button.custom_minimum_size.y = 64*_u
	button.add_theme_font_size_override("font_size",ceili(21*_u))
	return button

func _hearing_art() -> TextureRect:
	var default_art: String = "hearing_mystery_neutral_v2" if Case.ID == "mod_01_ch_05" else "hearing_mystery_v1"
	var art: TextureRect = W.art(_text("prep_art",default_art),40*_u)
	if Case.ID == "mod_01_ch_05": art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return art

func _set_perks() -> void:
	if _interactive() and state.phase == "prep" and not _testing:
		Router.push(&"upgrades",{"chapter_id":Case.ID,"replay":_replay})

func _briefing() -> void:
	if not _interactive(): return
	var content: VBoxContainer = _modal("SIR RHAM / NEW EXHIBITS")
	var scroll: VBoxContainer = UI.scroll_column(content)
	scroll.add_child(W.copy(str(_case_context.get("briefing",Case.BRIEFING)),_u))
	content.add_child(W.button("ADD EXHIBITS TO CASE RECORD",_ack_briefing,_u,true))

func _ack_briefing() -> void:
	if not _valid() or _backgrounded or state.phase != "prep": return
	state.briefed = true
	_save()
	_build()

func _begin() -> void:
	if not _interactive() or state.phase != "prep" or not state.briefed: return
	_change("suspect")

func _suspects() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.add_theme_constant_override("separation",ceili(18*_u))
	_body.add_child(row)
	var visual: VBoxContainer = UI.column(row,ceili(8*_u))
	visual.size_flags_horizontal = SIZE_EXPAND_FILL
	visual.size_flags_stretch_ratio = .32
	visual.add_child(W.copy(_text("theory_title","WHO IS BEHIND IT?"),_u,W.CREAM,26))
	var art: TextureRect = _hearing_art()
	art.size_flags_vertical = SIZE_EXPAND_FILL
	visual.add_child(art)
	visual.add_child(W.copy(_text("theory_caption","FOUR NAMES. ONE THEORY."),_u,W.CYAN,16))
	var column: VBoxContainer = UI.column(row,ceili(10*_u))
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = .68
	var scroll: VBoxContainer = UI.scroll_column(column)
	scroll.add_theme_constant_override("separation",ceili(6*_u))
	scroll.add_child(W.copy(_text("theory_prompt","CHOOSE WHO TO QUESTION"),_u,W.CYAN,23))
	scroll.add_child(W.copy(_text("theory_instruction","Trust your evidence. A theory is not a verdict."),_u,W.CREAM,17))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",ceili(12*_u))
	grid.add_theme_constant_override("v_separation",ceili(8*_u))
	scroll.add_child(grid)
	var labels: Dictionary = Case.PRESENTATION.get("theory_labels",{})
	for person: String in Case.SUSPECTS:
		var selected: bool = _suspect_selected == person
		var index: int = Case.SUSPECTS.find(person)+1
		var caption: String = "SELECTED" if selected else "TAP TO SELECT"
		if state.suspect_guesses.has(person): caption = "RECONSIDERED"
		var label: String = str(labels.get(person,person))
		var choice_text: String = "%02d / %s" % [index,label.to_upper()]
		if labels.is_empty() or selected or state.suspect_guesses.has(person): choice_text += "\n"+caption
		var choice: Button = W.button(choice_text,_select_suspect.bind(person),_u)
		choice.name = "Suspect_"+person
		choice.custom_minimum_size.y = 64*_u
		choice.add_theme_font_size_override("font_size",ceili((19 if labels.is_empty() else 17)*_u))
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.add_theme_stylebox_override("normal",UI.box(Color("153b37") if selected else W.CARD,W.CYAN if selected else W.BORDER,ceili(12*_u)))
		choice.size_flags_horizontal = SIZE_EXPAND_FILL
		choice.disabled = state.theory_done or state.suspect_guesses.has(person)
		grid.add_child(choice)
	if not state.suspect_guesses.is_empty(): scroll.add_child(W.copy(Case.NAME_HINTS[mini(2,state.suspect_guesses.size()-1)],_u,W.ORANGE))
	if state.theory_done:
		scroll.add_child(W.copy("THEORY BONUS / +15 CREDIBILITY" if state.theory_bonus else "JOINING / 20 CREDIBILITY",_u,W.GREEN if state.theory_bonus else W.CREAM))
		column.add_child(_large_action("JOIN HEARING",_join,true))
	else:
		var confirm_text: String = _text("theory_empty","SELECT A SUSPECT")
		if not _suspect_selected.is_empty(): confirm_text = "CHALLENGE SELECTED CLAIM" if not labels.is_empty() else _text("theory_action","QUESTION ")+_suspect_selected.to_upper()
		var confirm: Button = _large_action(confirm_text,_pick_suspect.bind(_suspect_selected),true)
		confirm.name = "ConfirmSuspect"
		confirm.disabled = _suspect_selected.is_empty()
		column.add_child(confirm)

func _select_suspect(person: String) -> void:
	if not _interactive() or state.phase != "suspect" or state.theory_done or state.suspect_guesses.has(person): return
	_suspect_selected = person
	AudioManager.play_sfx("ui_click")
	_build()

func _pick_suspect(person: String) -> void:
	if not _interactive() or state.phase != "suspect" or state.theory_done or person not in Case.SUSPECTS or state.suspect_guesses.has(person): return
	_suspect_selected = ""
	if person == Case.THEORY_CORRECT:
		state.theory_done = true
		state.theory_bonus = true
		state.credibility = 35
	else:
		state.suspect_guesses.append(person)
		_mark_hint()
		if state.suspect_guesses.size() == 3: state.theory_done = true
	state.round_start = state.credibility
	_save()
	_build()

func _join() -> void:
	if _interactive() and state.phase == "suspect" and state.theory_done:
		_elapsed = 0
		_impact = false
		_connecting = false
		_arrival_cue = -1
		_change("intro")
		AudioManager.play_sfx("ui_notification")

func _intro() -> void:
	var column: VBoxContainer = _column()
	var title: W.JoiningImpact = W.JoiningImpact.new()
	title.invitation = _text("invitation","")
	title.effect_style = _text("effect_style","")
	title.protagonist = _text("protagonist","John")
	title.participants = _cast()
	title.backdrop = _text("backdrop","hearing_debate_v1")
	title.size_flags_vertical = SIZE_EXPAND_FILL
	title.gentle = SettingsService.reduced_motion
	title.elapsed = _elapsed
	title.connecting = _connecting
	column.add_child(title)
	_stage = title
	if not _connecting:
		var join_link: Button = _large_action("OPEN ZOOM LINK",_connect_hearing,true)
		join_link.name = "OpenHearingLink"
		column.add_child(join_link)

func _connect_hearing() -> void:
	if not _interactive() or state.phase != "intro" or _connecting: return
	_connecting = true
	_elapsed = 0
	_impact = false
	_arrival_cue = -1
	AudioManager.play_opening_cue("meeting",self)
	_build()

func _start_round() -> void:
	if not _interactive() or state.phase not in ["intro","rebuttal"]: return
	if state.phase == "intro" and (not _connecting or _elapsed < W.JoiningImpact.FINISH_AT): return
	if state.phase == "rebuttal" and _elapsed < 2.2: return
	if state.solved.size() == 4:
		_change("final")
		return
	state.round = state.solved.size()
	state.round_start = maxi(20,int(state.credibility))
	_voice = 0
	_elapsed = 0
	_held = false
	_armed = ""
	_reflecting = false
	_round_intro = W.CastPanel.OPENING_SECONDS if _arena_round() else 2.4
	_recalling_claim = false
	_change("debate")
	AudioManager.play_sfx("debate_start")

func _arena_round() -> bool:
	return Case.ID == "mod_01_ch_05" and int(state.round) == 0

func _debate() -> void:
	var column: VBoxContainer = _column()
	var stage: W.DebateStage = W.DebateStage.new()
	stage.case_data = Case
	stage.round_index = int(state.round)
	stage.arena = _arena_round()
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(stage)
	stage.build(_u)
	if stage.arena:
		stage.portraits.participants = _cast()
		stage.evidence_picked.connect(_pick_evidence)
	stage.rebuttal_submitted.connect(_fire)
	stage.evidence_requested.connect(_evidence.bind(false,false))
	stage.hold_requested.connect(_toggle_hold)
	stage.reflection_finished.connect(_repeat_discussion)
	_stage = stage
	_update_statement()
	stage.animate(0,_round_intro)

func _pick_evidence(id: String) -> void:
	if not _interactive() or state.phase != "debate" or _round_intro > 0 or _reflecting or is_instance_valid(_command_fx): return
	if id == _armed or id not in Case.ROUNDS[int(state.round)].options: return
	_armed = id
	_stage.select_record(_armed)
	if not _held: AudioManager.play_sfx("command_snap")

func _live_claims() -> PackedStringArray:
	var claims: PackedStringArray = []
	if _voice == 3 or (_arena_round() and _voice == 0 and _recalling_claim):
		claims.append(str(Case.ROUNDS[int(state.round)].weak))
	if _arena_round() and Case.OTHER_CLAIMS.has(_voice):
		claims.append(str(Case.OTHER_CLAIMS[_voice]))
	return claims

func _update_statement() -> void:
	if not _stage is W.DebateStage: return
	_stage.reflecting = _reflecting
	if _reflecting:
		_stage.show_statement(_text("protagonist","John"),"Something doesn't fit. I should compare that claim with the evidence.","",_armed,_held)
		_statement_voice()
		return
	var round_data: Dictionary = Case.ROUNDS[int(state.round)]
	var speaker: String = str(round_data.get("speaker","Jobert")) if _voice == 3 else str(round_data.voices[_voice].who)
	var text: String = str(round_data.claim) if _voice == 3 else str(round_data.voices[_voice].text)
	var face: int = int(round_data.get("claim_face",-1)) if _voice == 3 else int(round_data.voices[_voice].get("face",-1))
	var claims: PackedStringArray = _live_claims()
	_stage.show_statement(speaker,text,claims[0] if not claims.is_empty() else "",_armed,_held,face,claims[1] if claims.size()>1 else "",_voice == 0 and _recalling_claim)
	_statement_voice()
	if not _story_voice.pending_or_playing(): AudioManager.play_dialogue_reaction(speaker,"neutral",self)

## Statements wait for the round title; a held or rebuilt statement keeps its cue.
func _statement_voice() -> void:
	if _reflecting or _round_intro > 0:
		_cue_voice("debate","")
		return
	var round_data: Dictionary = Case.ROUNDS[int(state.round)]
	_cue_voice(_statement_cue(),str(round_data.get("claim_voice","")) if _voice == 3 else str(round_data.voices[_voice].get("voice","")))

func _statement_cue() -> String:
	return "debate:%d:%d" % [int(state.round),_voice]

func _repeat_discussion() -> void:
	if not _interactive() or is_instance_valid(_command_fx) or state.phase != "debate" or not _reflecting or _held: return
	_recalling_claim = _arena_round()
	_reflecting = false
	_voice = 0
	_elapsed = 0
	_update_statement()

func _toggle_hold() -> void:
	if not _interactive() or is_instance_valid(_command_fx) or state.phase != "debate": return
	_held = not _held
	AudioManager.pause_opening_audio(self,_held)
	AudioManager.pause_story_music(self,_held)
	_suspend_voice()
	_update_statement()

func _fire(evidence: String, weak_point: String) -> void:
	if not _interactive() or is_instance_valid(_command_fx) or state.phase != "debate" or _held or _reflecting or _round_intro > 0: return
	var round_data: Dictionary = Case.ROUNDS[int(state.round)]
	if weak_point not in _live_claims(): return
	if evidence.is_empty():
		_evidence(false,false)
		return
	if evidence not in round_data.options or state.solved.has(int(state.round)): return
	_launch_command(evidence,true,weak_point)

func _resolve_fire(evidence: String, weak_point: String) -> void:
	if not _interactive() or state.phase != "debate": return
	var index: int = int(state.round)
	var round_data: Dictionary = Case.ROUNDS[index]
	if weak_point not in _live_claims(): return
	if evidence.is_empty():
		_evidence(false,false)
		return
	if evidence not in round_data.options or state.solved.has(index): return
	if evidence == round_data.correct and weak_point == round_data.weak:
		state.solved.append(index)
		state.credibility = mini(100,int(state.credibility)+15)
		_counter_sound = false
		AudioManager.play_sfx("debate_hit")
		AudioManager.set_story_duck(self,.2)
		_change("rebuttal")
		# The command already flew to the claim; continue directly into its breakup.
		_elapsed = .22
		if is_instance_valid(_rebuttal_fx): _rebuttal_fx.elapsed = _elapsed
	else:
		var protected: bool = "shield" in PlayerManager.owned_perks and Perks.activate(state.perk_run,"shield","story_chapter","debate",index,state.captures)
		if not protected: state.credibility = maxi(0,int(state.credibility)-10)
		state.mistakes += 1
		state.round_errors[index] += 1
		if not protected and Case.ID == "mod_01_ch_05": PlayerManager.StoryRewards.block(state, Case.ID, "evidence")
		if state.round_errors[index] >= 2 and not state.auto_hints.has(index):
			state.auto_hints.append(index)
			_mark_hint()
		_save()
		_build()
		AudioManager.play_sfx("debate_hit" if protected else "ui_error")
		var heading: String = "CREDIBILITY −10" if state.credibility > 0 else "REGROUP / ROUND RESTART"
		var content: VBoxContainer = _modal("SECOND CHANCE USED" if protected else heading)
		var scroll: VBoxContainer = UI.scroll_column(content)
		if protected:
			var shield: Control = preload("res://src/ui/screens/deploy/perk_screen.gd").PerkArt.new("shield", true)
			shield.custom_minimum_size.y = 76*_u
			scroll.add_child(shield)
			var feedback: String = "Credibility held at %d. This miss won't cost a star." if Case.ID == "mod_01_ch_05" else "Credibility held at %d. Try another counter."
			scroll.add_child(W.copy(feedback % int(state.credibility),_u,W.CYAN,20))
		if weak_point != round_data.weak:
			scroll.add_child(W.copy("Find a claim this record contradicts. A related detail alone is not enough.",_u,W.ORANGE,21))
		else:
			scroll.add_child(W.copy(str(round_data.get("speaker","Jobert"))+": "+str(round_data.smug),_u,W.ORANGE,21))
			_feedback_voice = true
			_cue_voice("smug:%d:%d" % [index,int(state.mistakes)],str(round_data.get("smug_voice","")))
		_suspend_voice()
		scroll.add_child(W.copy(str(_exhibit(evidence).detail),_u))
		if state.auto_hints.has(index): scroll.add_child(W.copy("HINT / "+str(round_data.hint)+" The matching record is highlighted.",_u,W.CYAN))
		var retry_label: String = "TRY AGAIN" if weak_point != round_data.weak else "TRY ANOTHER RECORD"
		content.add_child(W.button("RESTART THIS ROUND" if state.credibility == 0 else retry_label,_retry,_u,true))

func _retry() -> void:
	if not _valid() or _backgrounded or state.phase != "debate": return
	if state.credibility == 0:
		state.credibility = maxi(20,int(state.round_start))
		state.restarts += 1
	if not _arena_round(): _voice = 3
	_elapsed = 0
	_armed = ""
	_reflecting = false
	_round_intro = 0
	_save()
	_build()

func _rebuttal() -> void:
	var round_data: Dictionary = Case.ROUNDS[int(state.round)]
	# Story line 0 is the banner, so result line N is story line N+1; unmapped speakers stay text-only.
	var voices: Dictionary = {1:str(round_data.get("result_voice",""))}
	var later: Dictionary = round_data.get("result_voices",{})
	for line: int in later: voices[line+1] = str(later[line])
	var text: String = "CLAIM REFUTED / +15\n"+str(round_data.result)
	var memory: Dictionary = _round_memory()
	var flash_line: String = "FLASHBACK / " + str(round_data.flash)
	if not memory.is_empty():
		var beat: Dictionary = memory.beat
		voices[text.split("\n",false).size()] = str(beat.voice)
		flash_line = "FLASHBACK / CH%d / %s: %s" % [int(memory.chapter),str(beat.who),str(beat.line).replace("\n"," ")]
	_story(text+"\n"+flash_line,_start_round,str(round_data.art),true,voices)
	if _elapsed < 2.2:
		(_body.get_child(0) as Control).hide()
		_rebuttal_fx = W.RebuttalImpact.new()
		_rebuttal_fx.effect_style = _text("effect_style","")
		if _arena_round():
			_rebuttal_fx.effect_style = "hearing"
			_rebuttal_fx.hit_fraction = _impact_position
		_rebuttal_fx.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_rebuttal_fx.gentle = SettingsService.reduced_motion
		_rebuttal_fx.protagonist = _text("protagonist","John")
		_rebuttal_fx.counter_art_id = _text("counter_art","john_counter_lettered_v1")
		_rebuttal_fx.phrase = str(round_data.weak)
		_rebuttal_fx.evidence = str(Case.exhibit(str(round_data.correct)).title)
		_rebuttal_fx.elapsed = _elapsed
		_rebuttal_fx.clip_contents = true
		_rebuttal_fx.mouse_filter = MOUSE_FILTER_STOP
		_body.add_child(_rebuttal_fx)

func _final_blow() -> void:
	if Case.ID == "mod_01_ch_05":
		_final_connection()
		if not _final_opening_done: _show_final_opening()
		return
	var column: VBoxContainer = _column()
	column.add_child(W.copy(_text("final_title","MEETING CHAT / JOBERT"),_u,W.CYAN,22))
	var scroll: VBoxContainer = UI.scroll_column(column)
	_chat_status = W.copy(_text("final_typing","Jobert is typing..."),_u,W.CYAN,16)
	scroll.add_child(_chat_status)
	_chat_text = RichTextLabel.new()
	_chat_text.bbcode_enabled = true
	_chat_text.fit_content = true
	_chat_text.scroll_active = false
	_chat_text.add_theme_font_override("normal_font",UI.FONT)
	_chat_text.add_theme_font_size_override("normal_font_size",ceili(25*_u))
	_chat_text.text = _text("final_text","I didn't [color=#FFB648]recieve[/color] anything from those messages. You can't blame me for helping.")
	scroll.add_child(_chat_text)
	# Final-only records stay out of preparation and the evidence picker.
	if not _text("final_detail","").is_empty():
		scroll.add_child(W.copy(_text("final_detail",""),_u,W.CREAM,18))
	for id: String in Case.PRESENTATION.get("final_exhibits",["typo1","typo4"]):
		var item: Dictionary = _exhibit(id)
		scroll.add_child(W.copy(str(item.source)+"\n"+str(item.detail),_u,W.CYAN))
	_chat_match = W.button(_text("final_match","MATCH ‘RECIEVE’ / CH1 + CH4"),_match_typo,_u,true)
	column.add_child(_chat_match)
	_update_final_chat()

func _show_final_opening() -> void:
	_final_opening = W.TitleImpact.new()
	_final_opening.name = "FinalConnectionOpening"
	_final_opening.effect_style = "final_connection"
	_final_opening.mouse_filter = MOUSE_FILTER_STOP
	_final_opening.clip_contents = true
	_body.add_child(_final_opening)
	_final_opening.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var skip: Button = W.button("SKIP",_finish_final_opening,_u)
	skip.name = "SkipFinalOpening"
	_final_opening.add_child(skip)
	skip.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	skip.offset_left = -100*_u
	skip.offset_top = -60*_u
	skip.offset_right = -8*_u
	skip.offset_bottom = -12*_u
	_update_final_opening()

func _update_final_opening() -> void:
	if not is_instance_valid(_final_opening): return
	_final_opening.elapsed = _final_opening_time
	_final_opening.gentle = SettingsService.reduced_motion
	_final_opening.modulate.a = 1.0-smoothstep(3.65,4.0,_final_opening_time)
	_final_opening.queue_redraw()

func _finish_final_opening() -> void:
	if not _interactive() or state.phase != "final" or _final_opening_done: return
	_final_opening_done = true
	_final_opening_time = 4.0
	_elapsed = 0.0
	AudioManager.stop_dialogue_blips(self)
	if is_instance_valid(_final_opening):
		_final_opening.hide()
		_final_opening.queue_free()
	_final_opening = null
	_update_final_chat()

func _final_connection() -> void:
	var column: VBoxContainer = _column()
	var heading: HBoxContainer = HBoxContainer.new()
	column.add_child(heading)
	var title: Label = W.copy("FINAL CONNECTION",_u,W.CYAN,22)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(title)
	var markers: Control = Control.new()
	markers.custom_minimum_size = Vector2(72,22)*_u
	markers.mouse_filter = MOUSE_FILTER_IGNORE
	heading.add_child(markers)
	markers.draw.connect(func() -> void:
		for index: int in 4:
			var at: Vector2 = Vector2(8+index*18,11)*_u
			markers.draw_circle(at,6*_u,Color(W.GREEN,.18))
			markers.draw_polyline(PackedVector2Array([at+Vector2(-3,0)*_u,at+Vector2(-1,2)*_u,at+Vector2(4,-3)*_u]),W.GREEN,2*_u,true))
	var progress: Label = W.copy("4 / 4 CLAIMS CHALLENGED",_u,W.GREEN,14)
	progress.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.add_child(progress)
	var content: VBoxContainer = UI.scroll_column(column)
	content.size_flags_vertical = SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation",ceili(10*_u))
	var message: PanelContainer = UI.panel(content,W.CARD)
	message.size_flags_vertical = SIZE_SHRINK_CENTER
	message.add_theme_stylebox_override("panel",UI.pause_panel(_u))
	var message_style: StyleBoxFlat = message.get_theme_stylebox("panel") as StyleBoxFlat
	message_style.set_content_margin_all(ceili(8*_u))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation",ceili(16*_u))
	message.add_child(row)
	_final_portrait = Control.new()
	_final_portrait.name = "FinalJobertPortrait"
	var portrait_height: float = clampf(size.y*.19,76*_u,136*_u)
	_final_portrait.custom_minimum_size = Vector2(portrait_height*.95,portrait_height)
	_final_portrait.mouse_filter = MOUSE_FILTER_IGNORE
	_final_portrait.clip_contents = true
	row.add_child(_final_portrait)
	_final_portrait.draw.connect(func() -> void:
		var area: Rect2 = Rect2(Vector2.ZERO,_final_portrait.size)
		_final_portrait.draw_style_box(UI.box(W.PANEL,Color(W.CYAN,.4),0),area)
		W.draw_person(_final_portrait,"Jobert",area,2,Color.WHITE,true))
	_final_portrait.resized.connect(_final_portrait.queue_redraw)
	var speech: VBoxContainer = UI.column(row,ceili(6*_u))
	speech.size_flags_horizontal = SIZE_EXPAND_FILL
	speech.size_flags_vertical = SIZE_SHRINK_CENTER
	speech.add_child(W.copy("JOBERT / MEETING CHAT",_u,W.CYAN,14))
	_chat_text = _final_quote("I didn't [bgcolor=#FFB648][color=#101623]recieve[/color][/bgcolor] anything from those messages. You can't blame me for helping.",W.CREAM,20 if size.y/_u < 440 else 26)
	speech.add_child(_chat_text)
	_chat_status = W.copy("Jobert is typing…",_u,W.CYAN,16)
	speech.add_child(_chat_status)
	_final_cards = HBoxContainer.new()
	_final_cards.name = "FinalEvidenceComparison"
	_final_cards.add_theme_constant_override("separation",ceili(12*_u))
	_final_cards.size_flags_vertical = SIZE_SHRINK_CENTER
	content.add_child(_final_cards)
	_final_evidence_card("typo1","CH1 / THE SURVEY","To recieve your reward, send your full birth date and home address…")
	_final_evidence_card("typo4","CH4 / THE PRIZE","…confirm your account password to recieve your prize.")
	_chat_match = W.button("CONFRONT JOBERT",_match_typo,_u,true)
	column.add_child(_chat_match)
	if _final_linking >= 0.0: _show_final_link()
	_update_final_chat()

func _final_quote(text: String, ink: Color, pixels: int) -> RichTextLabel:
	var quote: RichTextLabel = RichTextLabel.new()
	quote.bbcode_enabled = true
	quote.fit_content = true
	quote.scroll_active = false
	quote.mouse_filter = MOUSE_FILTER_IGNORE
	quote.add_theme_font_override("normal_font",UI.FONT)
	quote.add_theme_font_size_override("normal_font_size",ceili(pixels*_u))
	quote.add_theme_color_override("default_color",ink)
	quote.text = text
	return quote

func _final_evidence_card(id: String, title: String, quote: String) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.name = "FinalRecord_"+id
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var paper_style: StyleBoxFlat = UI.box(W.CREAM,Color("AD9C78"),ceili(8*_u))
	paper_style.set_corner_radius_all(ceili(12*_u))
	paper_style.corner_detail = 1
	paper_style.shadow_size = 0
	card.add_theme_stylebox_override("panel",paper_style)
	_final_cards.add_child(card)
	var paper: VBoxContainer = UI.column(card,ceili(5*_u))
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	paper.add_child(W.copy(title,_u,Color("315B57"),14))
	paper.add_child(_final_quote(quote.replace("recieve","[bgcolor=#FFB648]recieve[/bgcolor]"),W.INK,18 if size.y/_u < 440 else 24))
	if size.y/_u >= 440: paper.add_child(W.copy("TAP TO INSPECT FULL RECORD",_u,Color("315B57"),14))
	var action: Button = W.button("",_open_final_record.bind(id),_u)
	action.accessibility_name = title+". "+quote+". Open full evidence."
	for mode: String in ["normal","hover","pressed","focus","disabled"]:
		var style: StyleBoxFlat = UI.box(Color.TRANSPARENT,W.CYAN if mode in ["pressed","focus"] else Color.TRANSPARENT,0)
		style.set_corner_radius_all(ceili(12*_u))
		style.corner_detail = 1
		style.shadow_size = 0
		action.add_theme_stylebox_override(mode,style)
	card.add_child(action)
	_final_record_buttons.append(action)

func _open_final_record(id: String) -> void:
	if not _interactive() or state.phase != "final" or _final_linking >= 0.0: return
	if Case.ID == "mod_01_ch_05" and not _final_opening_done: return
	var item: Dictionary = _exhibit(id)
	_message(str(item.source),str(item.detail))

func _show_final_link() -> void:
	_final_link = Control.new()
	_final_link.name = "FinalConnectionEffect"
	_final_link.mouse_filter = MOUSE_FILTER_STOP
	_body.add_child(_final_link)
	_final_link.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_final_link.draw.connect(func() -> void:
		var area: Vector2 = _final_link.size
		_final_link.draw_rect(Rect2(Vector2.ZERO,area),Color("050B18",.88))
		var progress: float = clampf(_final_linking/.75,0.0,1.0)
		var start: Vector2 = area*Vector2(.20,.46)
		var finish: Vector2 = area*Vector2(.80,.46)
		_final_link.draw_line(start,start.lerp(finish,progress),W.CYAN,3*_u,true)
		for index: int in 3:
			var point: Vector2 = start.lerp(finish,float(index)/2)
			_final_link.draw_circle(point,9*_u,W.CYAN if progress >= float(index)/2 else W.BORDER)
		_final_link.draw_string(UI.FONT,Vector2(0,area.y*.68),"BRING THE RECORDS TOGETHER",HORIZONTAL_ALIGNMENT_CENTER,area.x,ceili(22*_u),W.CREAM))

func _update_final_chat() -> void:
	if not is_instance_valid(_chat_text): return
	if Case.ID == "mod_01_ch_05" and not _final_opening_done:
		_chat_text.visible_characters = 0
		_final_cards.modulate.a = 0.0
		for button: Button in _final_record_buttons: button.disabled = true
		_chat_match.disabled = true
		return
	var letters: int = int(_elapsed*35)
	var finished: bool = SettingsService.text_speed == "instant" or letters >= _chat_text.get_total_character_count()
	_chat_text.visible_characters = -1 if finished else letters
	if Case.ID == "mod_01_ch_05":
		var revealed: bool = finished or letters >= 16
		var alpha: float = 1.0 if SettingsService.reduced_motion or finished else clampf((_elapsed-16.0/35.0)/.35,0.0,1.0)
		_final_cards.modulate.a = alpha if revealed else 0.0
		for button: Button in _final_record_buttons: button.disabled = not revealed or _final_linking >= 0.0
		_chat_status.text = "The same spelling. One more question." if revealed else "Jobert is typing…"
		_chat_match.text = "CONFRONT JOBERT" if finished else "REVEAL MESSAGE"
		_chat_match.disabled = _final_linking >= 0.0
		return
	_chat_status.text = _text("final_frozen","CONVERSATION FROZEN / That spelling appeared before.") if finished else _text("final_typing","Jobert is typing...")
	_chat_match.text = _text("final_match","MATCH ‘RECIEVE’ / CH1 + CH4") if finished else "REVEAL MESSAGE"

func _match_typo() -> void:
	if not _interactive() or state.phase != "final" or state.solved.size() != 4 or state.final_matched: return
	if Case.ID == "mod_01_ch_05" and not _final_opening_done: return
	if _final_linking >= 0.0: return
	if is_instance_valid(_chat_text) and _chat_text.visible_characters >= 0:
		_elapsed = float(_chat_text.get_total_character_count())/35.0+1.0
		_update_final_chat()
		return
	if Case.ID == "mod_01_ch_05" and not SettingsService.reduced_motion:
		_final_linking = 0.0
		_show_final_link()
		_update_final_chat()
		return
	_complete_final_match()

func _complete_final_match() -> void:
	if state.phase != "final" or state.final_matched: return
	state.final_matched = true
	state.credibility = mini(100,int(state.credibility)+20)
	AudioManager.play_sfx("ui_success")
	_change("admission")

func _story(text: String, next: Callable, artwork: String, gray: bool = false, voices: Dictionary = {}) -> void:
	var column: VBoxContainer = _column()
	var compact: bool = state.phase == "rebuttal" or _is_admission_hearing() or _is_closing_hearing()
	if state.phase == "aftermath" and artwork == "opening_collector_meeting_v2" and (not bool(Case.PRESENTATION.get("disconnect",true)) or _module_index() == 4):
		var lights: W.MeetingLights = _meeting_lights()
		# The final cutaway starts with three inactive connections. The lights
		# phase owns the fourth disconnect instead of replaying it on each line.
		if _module_index() == 4:
			lights.inactive_connections = 3
			lights.disconnect = false
		column.add_child(lights)
	else:
		_cinematic_art = W.art(artwork,32*_u)
		_cinematic_art.size_flags_vertical = SIZE_EXPAND_FILL
		column.add_child(_cinematic_art)
		if gray: W.grayscale(_cinematic_art)
		if compact:
			_response_portrait = Control.new()
			_response_portrait.name = "CounterSpeaker"
			_response_portrait.mouse_filter = MOUSE_FILTER_IGNORE
			_cinematic_art.add_child(_response_portrait)
			_response_portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			_response_portrait.draw.connect(_draw_rebuttal_portrait.bind(_response_portrait))
			_response_portrait.resized.connect(_response_portrait.queue_redraw)
			if _is_admission_hearing():
				_response_portrait.anchor_right = .44
				var records: PanelContainer = PanelContainer.new()
				records.name = "AdmissionRecords"
				var record_style: StyleBoxFlat = UI.pause_panel(_u)
				record_style.set_content_margin_all(ceili((10 if size.y/_u < 440 else 20)*_u))
				records.add_theme_stylebox_override("panel",record_style)
				_cinematic_art.add_child(records)
				records.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
				records.anchor_left = .45
				records.offset_top = 12*_u
				records.offset_right = -12*_u
				records.offset_bottom = -12*_u
				_admission_records = UI.scroll_column(records)
				_admission_records.add_theme_constant_override("separation",ceili((6 if size.y/_u < 440 else 12)*_u))
	var dialogue_parent: Control = column
	if compact:
		_response_panel = PanelContainer.new()
		_response_panel.name = "ResponseDialogue"
		_response_panel.add_theme_stylebox_override("panel",UI.box(W.PANEL,W.BORDER,ceili(12*_u)))
		column.add_child(_response_panel)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation",ceili(16*_u))
		_response_panel.add_child(row)
		dialogue_parent = row
	var scroll: VBoxContainer = UI.scroll_column(dialogue_parent)
	if compact:
		_response_scroll = scroll.get_parent() as ScrollContainer
		_response_scroll.size_flags_vertical = SIZE_SHRINK_CENTER
		_response_panel.resized.connect(_fit_response_dialogue)
	else:
		(scroll.get_parent() as Control).size_flags_stretch_ratio = .65
	_dialogue = W.copy("",_u,W.CREAM,21)
	scroll.add_child(_dialogue)
	_dialogue_next = next
	if _dialogue_text != text:
		_dialogue_text = text
		_dialogue_lines = _sentences(text)
		_dialogue_sources = _sentence_sources(text)
		# A recording without measured sentence cuts stays on one readable page.
		var timings: Variant = Case.get("VOICE_TIMINGS")
		var lines: PackedStringArray = text.split("\n",false)
		for source: int in range(lines.size()-1,-1,-1):
			var path: String = str(voices.get(source,""))
			if path.is_empty() or (timings is Dictionary and not timings.get(path.get_file(),[]).is_empty()): continue
			var first: int = _dialogue_sources.find(source)
			for index: int in range(_dialogue_sources.size()-1,first,-1):
				if _dialogue_sources[index] == source:
					_dialogue_sources.remove_at(index)
					_dialogue_lines.remove_at(index)
			_dialogue_lines[first] = lines[source]
		_dialogue_line = 0
		_letters = 0
	_dialogue_voices = voices
	_set_line()
	_dialogue_arrow = W.button("›",_advance_dialogue,_u)
	_dialogue_arrow.name = "DialogueContinue"
	_dialogue_arrow.size_flags_horizontal = SIZE_SHRINK_END
	_dialogue_arrow.custom_minimum_size = Vector2.ONE * 48 * _u
	_dialogue_arrow.add_theme_font_size_override("font_size", ceili(28 * _u))
	_dialogue_arrow.accessibility_name = "Reveal dialogue or continue"
	_dialogue_arrow.tooltip_text = "Reveal this sentence / next sentence"
	for state_name: String in ["normal", "hover", "pressed", "focus"]:
		var fill: Color = W.PANEL if state_name == "normal" else Color("2E6BFF") if state_name == "pressed" else Color("153B37")
		var style: StyleBoxFlat = UI.box(fill, W.CYAN, ceili(8 * _u))
		style.set_corner_radius_all(ceili(22 * _u))
		_dialogue_arrow.add_theme_stylebox_override(state_name, style)
	dialogue_parent.add_child(_dialogue_arrow)
	if compact:
		_dialogue_arrow.size_flags_vertical = SIZE_SHRINK_END
		_dialogue.resized.connect(_fit_response_dialogue)
		_fit_response_dialogue.call_deferred()

func _is_admission_hearing() -> bool:
	return Case.ID == "mod_01_ch_05" and state.phase == "admission"

func _is_closing_hearing() -> bool:
	return Case.ID == "mod_01_ch_05" and state.phase in ["animatic","aftermath"]

func _update_admission_records() -> void:
	if not is_instance_valid(_admission_records): return
	for child: Node in _admission_records.get_children():
		_admission_records.remove_child(child)
		child.queue_free()
	_admission_transcript = null
	var step: int = int(state.admission_step)
	if step <= 2:
		_admission_records.add_child(W.copy("JOBERT / MEETING CHAT",_u,W.CYAN,16))
		_admission_records.add_child(_final_quote("I didn't [bgcolor=#FFB648][color=#101623]recieve[/color][/bgcolor] anything from those messages. You can't blame me for helping.",W.CREAM,22))
		_admission_record("CH1 / SURVEY EMAIL","To recieve your reward, send your full birth date and home address in your reply.")
		_admission_record("CH4 / PRIZE EMAIL","Follow the link and confirm your account password to recieve your prize.")
		_admission_records.add_child(W.copy("Supporting context—not proof of who sent it.",_u,W.CYAN,16))
	elif step == 3:
		_admission_records.add_child(W.copy("HEARING / LIVE TRANSCRIPT",_u,W.CYAN,16))
		# Only this page is shown. Later admissions must not precede the recording.
		_admission_transcript = _final_quote(_dialogue.text,W.CREAM,24)
		_admission_transcript.visible_characters = _dialogue.visible_characters
		_admission_records.add_child(_admission_transcript)
	elif step == 4:
		_admission_records.add_child(W.copy("CAPTURED RECORD / THE CALL",_u,W.CYAN,16))
		_admission_record("18:41:12 / FAKE PAYOUT PAGE","First input transmitted.")
		_admission_record("18:41:12 / INCOMING CALL","Jobert calls John at the same time.")
		_admission_records.add_child(W.copy("Timing supports the account. It does not identify the operator alone.",_u,W.CYAN,16))
	else:
		_admission_records.add_child(W.copy("CASE RECORD / PRESERVE TOGETHER",_u,W.CYAN,16))
		_admission_record("JOBERT'S ADMISSION","The survey messages. The fake advisor. The payout link. The prize.")
		_admission_record("SUPPORTING RECORDS","Original emails, the captured page and the incoming-call time.")
	(_admission_records.get_parent() as ScrollContainer).scroll_vertical = 0

func _admission_record(title: String, text: String) -> void:
	var paper: PanelContainer = UI.panel(_admission_records,W.CREAM)
	var compact: bool = size.y/_u < 440
	var style: StyleBoxFlat = UI.box(W.CREAM,Color("AD9C78"),ceili((6 if compact else 10)*_u))
	style.set_corner_radius_all(ceili(8*_u))
	style.shadow_size = 0
	paper.add_theme_stylebox_override("panel",style)
	var content: VBoxContainer = UI.column(paper,ceili(5*_u))
	content.add_child(W.copy(title,_u,Color("315B57"),14))
	content.add_child(_final_quote(text.replace("recieve","[bgcolor=#FFB648]recieve[/bgcolor]"),W.INK,18 if compact else 20))

func _fit_response_dialogue() -> void:
	if not is_instance_valid(_response_scroll) or not is_instance_valid(_dialogue): return
	# Short responses stay compact; long recorded lines can scroll without shrinking text.
	var maximum: float = maxf(48*_u,_body.size.y*.30)
	_response_scroll.custom_minimum_size.y = clampf(_dialogue.get_minimum_size().y+4*_u,48*_u,maximum)

func _draw_rebuttal_portrait(portrait: Control) -> void:
	if _is_closing_hearing():
		var face: int = 4 if _response_speaker == "John" else 5 if _response_speaker == "Sir Rham" else 0
		W.draw_person(portrait,_response_speaker,Rect2(portrait.size*Vector2(.25,.03),portrait.size*Vector2(.5,.97)),face,Color.WHITE,false,true)
		return
	if _is_admission_hearing():
		var face: int = 4 if _response_speaker == "John" else 2 if _response_speaker == "Jobert" else 5 if _response_speaker == "Sir Rham" else 0
		W.draw_person(portrait,_response_speaker,Rect2(portrait.size*Vector2(.02,.04),portrait.size*Vector2(.96,.96)),face,Color.WHITE,false,true)
		return
	if not _memory_data.is_empty():
		var beat: Dictionary = _memory_data.beat
		# In bedroom illustrations John is already painted into the scene; the caller is remote.
		if str(beat.bg) in ["john_desk_night","john_bed_night"]: return
		var cast: Array = beat.get("cast",["john"] if str(beat.bg) == "intro_morning" else ["john","eric","jobert"])
		var width: float = portrait.size.x / (cast.size()+.4)
		for index: int in cast.size():
			var person: String = str(cast[index]).capitalize()
			var face: int = int(beat.face) if person == str(beat.who) else 0
			W.draw_person(portrait,person,Rect2(Vector2(width*(index+.2),portrait.size.y*.04),Vector2(width,portrait.size.y*.96)),face,Color.WHITE,false,true)
		return
	var bounds: Rect2 = Rect2(portrait.size * Vector2(0.25, 0.03), portrait.size * Vector2(0.5, 0.97))
	var pose: int = 5 if _response_speaker == "John" else 4 if _response_speaker == "Eric" else 2 if _response_speaker == "Mika" else 6 if _response_speaker == "Sir Rham" else 0
	W.draw_person(portrait, _response_speaker, bounds, pose)

func _round_memory() -> Dictionary:
	var memories: Variant = Case.get("FLASHBACKS")
	var index: int = int(state.get("round",0))
	return memories[index] if memories is Array and index >= 0 and index < memories.size() else {}

func _show_memory() -> void:
	var memory: Dictionary = _round_memory() if state.phase == "rebuttal" and _dialogue.text.begins_with("FLASHBACK / ") else {}
	_memory_data = memory
	_story_voice.memory_effect = not memory.is_empty()
	_story_voice.telephone = not memory.is_empty() and memory.beat.has("call")
	if memory.is_empty(): return
	var key: String = "%s:%d" % [Case.ID,int(state.round)]
	if key != _memory_key:
		_memory_key = key
		_memory_time = 0.0
	var beat: Dictionary = memory.beat
	var artwork: String = str(memory.get("art","story_bg_"+str(beat.bg)))
	_cinematic_art.texture = AssetManager.get_texture(artwork)
	_cinematic_art.set_meta("memory_art",artwork)
	_response_speaker = str(beat.who)
	_response_portrait.show()
	# Use the same desaturation on existing sprite draws, without affecting captions.
	_response_portrait.material = _cinematic_art.material
	_response_portrait.queue_redraw()
	if beat.has("call") and not is_instance_valid(_memory_call):
		_memory_call = MarginContainer.new()
		_memory_call.name = "MemoryPhoneCall"
		_cinematic_art.add_child(_memory_call)
		_memory_call.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		_memory_call.grow_horizontal = GROW_DIRECTION_BEGIN
		_memory_call.offset_right = -12*_u
		_memory_call.offset_top = 12*_u
		var call_column: VBoxContainer = UI.column(_memory_call,0)
		PhoneViews.call_view(call_column,"Jobert",null,false,Callable())
		_memory_call.mouse_filter = MOUSE_FILTER_IGNORE
	if not is_instance_valid(_memory_flash):
		_memory_flash = ColorRect.new()
		_memory_flash.name = "MemoryTransition"
		_memory_flash.mouse_filter = MOUSE_FILTER_IGNORE
		_body.add_child(_memory_flash)
		_memory_flash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_update_memory_transition()

func _update_memory_transition() -> void:
	if _memory_data.is_empty() or not is_instance_valid(_memory_flash): return
	var progress: float = clampf(_memory_time/MEMORY_ENTRY_SECONDS,0.0,1.0)
	var opacity: float = 1.0-smoothstep(0.0,1.0,progress)
	_memory_flash.color = Color(0.02,0.03,0.05,opacity) if SettingsService.reduced_motion else Color(1.0,.98,.93,opacity*.72)
	_memory_flash.visible = progress < 1.0

func _sentences(text: String) -> PackedStringArray:
	var result: PackedStringArray = []
	var boundary: RegEx = RegEx.new()
	boundary.compile("(?<=[.!?])\\s+(?=[A-Z])")
	for line: String in text.split("\n",false):
		var speaker: String = line.get_slice(": ",0)+": " if line.contains(": ") else ""
		var start: int = 0
		for found: RegExMatch in boundary.search_all(line):
			result.append((speaker if start > 0 else "")+line.substr(start,found.get_start()-start))
			start = found.get_end()
		result.append((speaker if start > 0 else "")+line.substr(start))
	return result

## The authored line each of _sentences(text) came from, so one recording spans its sentences.
func _sentence_sources(text: String) -> PackedInt32Array:
	var result: PackedInt32Array = []
	var boundary: RegEx = RegEx.new()
	boundary.compile("(?<=[.!?])\\s+(?=[A-Z])")
	var lines: PackedStringArray = text.split("\n",false)
	for index: int in lines.size():
		for _sentence: int in boundary.search_all(lines[index]).size()+1: result.append(index)
	return result

func _set_line() -> void:
	if not is_instance_valid(_dialogue): return
	_dialogue.text = _dialogue_lines[_dialogue_line]
	if is_instance_valid(_response_portrait):
		_response_speaker = _dialogue.text.get_slice(":",0).strip_edges() if _dialogue.text.contains(":") else ""
		_response_portrait.visible = _response_speaker in ["John","Eric","Jobert","Dan","Mika","Sir Rham","Amani","Stephanie"]
		_response_portrait.queue_redraw()
		_response_scroll.scroll_vertical = 0
		_fit_response_dialogue.call_deferred()
	_show_memory()
	_dialogue.visible_characters = -1 if SettingsService.text_speed == "instant" else int(_letters)
	_update_admission_records()
	var source: int = _dialogue_sources[_dialogue_line] if _dialogue_line < _dialogue_sources.size() else -1
	_suspend_voice()
	_cue_voice("%s:%d:%d" % [state.phase,_dialogue_text.hash(),source],str(_dialogue_voices.get(source,"")))
	_voice_page_start = _dialogue_sources.find(source)
	if _voiced_dialogue_page != _dialogue_line:
		_voiced_dialogue_page = _dialogue_line
		_voice_waiting_for_continue = false
		var page: int = _dialogue_line - _voice_page_start
		if page >= 0 and page < _voice_page_times.size(): _story_voice.seek_clip(_voice_page_times[page])
		_suspend_voice()

## Starts a recording once per authored line; an unvoiced line silences the previous speaker.
func _cue_voice(key: String, path: String) -> void:
	if key == _story_cue: return
	_story_cue = key
	_voice_waiting_for_continue = false
	_voiced_dialogue_page = -1
	_voice_page_times.clear()
	var timings: Variant = Case.get("VOICE_TIMINGS")
	if timings is Dictionary:
		for time: Variant in timings.get(path.get_file(),[]): _voice_page_times.append(float(time))
	if path.is_empty(): _story_voice.clear_clip()
	else: _story_voice.play_clip(path)
	_suspend_voice()

## Hold at the next measured sentence until Continue reveals that page.
func _sync_voice_page() -> void:
	if not _interactive() or not is_instance_valid(_dialogue) or _voice_page_times.is_empty() or not _story_voice.playing or _story_voice.stream_paused: return
	var next: int = _dialogue_line - _voice_page_start + 1
	if next > 0 and next < _voice_page_times.size() and _story_voice.get_playback_position() >= maxf(0.0,_voice_page_times[next]-.06):
		_voice_waiting_for_continue = true
		_story_voice.suspend_clip(true)
		_story_voice.seek_clip(_voice_page_times[next])

func _stop_voice() -> void:
	_memory_data = {}
	_memory_key = ""
	_memory_time = 0.0
	_story_voice.memory_effect = false
	_story_voice.telephone = false
	_feedback_voice = false
	_story_cue = ""
	_voice_waiting_for_continue = false
	_voiced_dialogue_page = -1
	_voice_page_times.clear()
	_story_voice.clear_clip()

func _suspend_voice() -> void:
	var freeze_debate: bool = is_instance_valid(_command_fx) and _arena_round()
	_story_voice.suspend_clip(freeze_debate or _voice_waiting_for_continue or _held or _backgrounded or (not _memory_data.is_empty() and _memory_time < MEMORY_ENTRY_SECONDS) or (is_instance_valid(_overlay) and not _feedback_voice))

## A step's entry is a path for its first line, or {line: path} when only one speaker in a mixed step is voiced.
func _case_voices(table: String, index: int) -> Dictionary:
	var voices: Variant = Case.get(table)
	var entry: Variant = voices.get(index,"") if voices is Dictionary else ""
	return (entry as Dictionary).duplicate() if entry is Dictionary else {0:str(entry)}

func _advance_dialogue() -> void:
	if not _interactive() or not is_instance_valid(_dialogue): return
	if not _memory_data.is_empty() and _memory_time < MEMORY_ENTRY_SECONDS: return
	if _dialogue.visible_characters >= 0 and _dialogue.visible_characters < _dialogue.text.length():
		_letters = _dialogue.text.length()
		_dialogue.visible_characters = -1
	elif _dialogue_line+1 < _dialogue_lines.size():
		_dialogue_line += 1
		_letters = 0
		_set_line()
	else:
		_dialogue_next.call()

func _next_admission() -> void:
	if not _interactive() or state.phase != "admission": return
	if state.admission_step < Case.ADMISSION.size()-1:
		state.admission_step += 1
		_save()
		_build()
	else:
		state.admitted = true
		_change("comic")

func _comic() -> void:
	var comic: W.ClosingArgument = W.ClosingArgument.new()
	comic.case_data = Case
	comic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_body.add_child(comic)
	comic.build(state.comic_order,_u)
	comic.frame_placed.connect(_place_frame)
	comic.check_requested.connect(_check_comic)
	_stage = comic

func _place_frame(id: String, slot: int) -> void:
	if not _interactive() or state.phase != "comic" or slot < 0 or slot >= 6 or Case.frame(id).is_empty(): return
	if _stage is W.ClosingArgument and not _stage.beats.is_empty():
		if _stage.result_shown or slot != _stage.beat_index or not _stage.beats[slot].options.has(id): return
		var correct: bool = id == str(Case.COMIC_ORDER[slot])
		if not correct:
			state.comic_errors += 1
			state.mistakes += 1
			_save()
			var reason: String = str(Case.frame(id).narration) if id in ["dan_prank","eric_alone"] else "That frame belongs to a different moment."
			_stage.show_result(false,reason+" "+str(_stage.beats[slot].hint))
			return
		var old_slot: int = state.comic_order.find(id)
		if old_slot >= 0 and old_slot != slot: state.comic_order[old_slot] = ""
		state.comic_order[slot] = id
		_save()
		_stage.order = state.comic_order.duplicate()
		_stage.show_result(true,str(_stage.beats[slot].confirmed))
		return
	var previous: int = state.comic_order.find(id)
	if previous >= 0: state.comic_order[previous] = state.comic_order[slot]
	state.comic_order[slot] = id
	_save()
	if _stage is W.ClosingArgument:
		_stage.order = state.comic_order.duplicate()
		_stage._draw_slots()

func _check_comic() -> void:
	if not _interactive() or state.phase != "comic": return
	if state.comic_order == Case.COMIC_ORDER:
		state.comic_checked = true
		_save()
		var content: VBoxContainer = _modal("RECONSTRUCTION COMPLETE")
		content.add_child(W.copy(_text("comic_success","Six moments. One account supported by the records and admission."),_u,W.GREEN,24))
		content.add_child(W.button("PLAY CLOSING ARGUMENT",_play_animatic,_u,true))
	else:
		state.comic_errors += 1
		state.mistakes += 1
		_save()
		_message("REVIEW THE SEQUENCE",_text("comic_hint","Begin with the survey, follow John's growing trust, then the prize, the hearing and the admission. A joke or a borrowing request is not proof."))

func _play_animatic() -> void:
	if not _valid() or _backgrounded or not state.comic_checked or state.phase != "comic": return
	_close_overlay()
	_change("animatic")

func _animatic() -> void:
	var frame: Dictionary = Case.frame(Case.COMIC_ORDER[int(state.animatic_step)])
	_story(str(frame.narration),_next_panel,_text("closing_art",str(frame.art)),not _is_closing_hearing() and int(state.animatic_step)<4,{0:str(frame.get("voice",""))})
	_title.text = "CLOSING ARGUMENT / %d OF 6" % (int(state.animatic_step)+1)

func _next_panel() -> void:
	if not _interactive() or state.phase != "animatic": return
	if state.animatic_step < 5:
		state.animatic_step += 1
		_elapsed = 0
		_save()
		_build()
	else:
		state.animatic_done = true
		_change("aftermath")

func _next_aftermath() -> void:
	if not _interactive() or state.phase != "aftermath": return
	if state.aftermath_step < Case.AFTERMATH.size()-1:
		state.aftermath_step += 1
		if state.aftermath_step == 2: AudioManager.play_sfx("ui_notification")
		_save()
		_build()
	else:
		state.aftermath_done = true
		_elapsed = 0
		_change("lights")
		AudioManager.play_opening_score("closing",self)

func _meeting_lights() -> W.MeetingLights:
	var image: W.MeetingLights = W.MeetingLights.new()
	image.gentle = SettingsService.reduced_motion
	image.inactive_connections = int(Case.PRESENTATION.get("lights",1))
	image.disconnect = bool(Case.PRESENTATION.get("disconnect",true))
	image.elapsed = _elapsed
	image.size_flags_vertical = SIZE_EXPAND_FILL
	return image

func _lights() -> void:
	if _has_ending():
		_cutaway()
		return
	var column: VBoxContainer = _column()
	var image: W.MeetingLights = _meeting_lights()
	column.add_child(image)
	_stage = image
	column.add_child(W.copy(_text("lights_caption","Four lights. One connection closes."),_u))
	var finish: Button = W.button(_text("finish_label","SEAL THE FINAL EXHIBIT"),_finish,_u,true)
	finish.name = "FinishHearing"
	finish.disabled = _elapsed < 3.0
	column.add_child(finish)

func _finish() -> void:
	if not _interactive() or state.phase != "lights" or _elapsed < 3.0: return
	if _has_ending() and (int(state.ending_step) != _ending_lines().size()+1 or _elapsed < float(Case.PRESENTATION.get("ending_seal_seconds",3.0))): return
	_stop_voice()
	state.lights_done = true
	state.completed = true
	state = Case.clean(state)
	_save()
	_elapsed = 0
	AudioManager.stop_dialogue_blips(self)
	AudioManager.play_sfx("ui_success")
	_build()
	if SettingsService.music_enabled and SettingsService.music_volume > 0:
		_sync_result_audio()
		AudioManager.set_story_duck(self,.22)
		_result_audio.play()

func _has_ending() -> bool:
	return Case.get("ENDING") is Array

func _ending_lines() -> Array:
	var lines: Variant = Case.get("ENDING")
	return lines if lines is Array else []

func _prefetch_ending() -> void:
	var memories: Variant = Case.get("FLASHBACKS")
	if memories is Array and _story_voice.audible():
		for memory: Dictionary in memories:
			var recording: String = str(memory.beat.voice)
			if VoicePlayer.cached_stream(recording) == null: VoicePlayer.download(recording)
	if not _has_ending() or not _story_voice.audible(): return
	var paths: Array[String] = [str(Case.get("ENDING_LAUGH"))]
	for line: Dictionary in _ending_lines(): paths.append(str(line.voice))
	for path: String in paths:
		if not path.is_empty() and VoicePlayer.cached_stream(path) == null: VoicePlayer.download(path)

## Reuses the existing lights phase and voice channel; only the step is persisted.
func _cutaway() -> void:
	_title.text = "ELSEWHERE"
	var column: VBoxContainer = _column()
	var step: int = int(state.ending_step)
	var lines: Array = _ending_lines()
	if step == 0:
		var image: W.MeetingLights = _meeting_lights()
		image.asset_id = _text("ending_art","opening_collector_meeting_v2")
		image.left_disconnect = true
		image.disconnect_at = float(Case.PRESENTATION.get("ending_disconnect_at",5.0))
		image.black_at = float(Case.PRESENTATION.get("ending_black_at",8.0))
		# Let the cinematic use the whole safe area behind the menu, not a small story card.
		image.mouse_filter = MOUSE_FILTER_IGNORE
		_safe.add_child(image)
		_safe.move_child(image,0)
		_stage = image
		var spacer: Control = Control.new()
		spacer.size_flags_vertical = SIZE_EXPAND_FILL
		column.add_child(spacer)
		_ending_caption = W.copy("Four figures laugh. Four lights remain.",_u,W.CREAM,19)
		_ending_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_ending_caption.visible = AssetManager.get_texture(image.asset_id) == null
		column.add_child(_ending_caption)
		_cue_voice("ending:laughter",str(Case.get("ENDING_LAUGH")))
	elif step <= lines.size():
		var line: Dictionary = lines[step-1]
		var portraits: Variant = Case.get("ENDING_ART")
		var shot_id: String = str(portraits.get(str(line.speaker),"")) if portraits is Dictionary else ""
		if not shot_id.is_empty():
			_cinematic_art = W.art(shot_id,32*_u)
			_cinematic_art.name = "MaskedSpeakerShot"
			_cinematic_art.set_meta("asset_id",shot_id)
			_cinematic_art.size_flags_vertical = SIZE_EXPAND_FILL
			_cinematic_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			column.add_child(_cinematic_art)
		var center: CenterContainer = CenterContainer.new()
		center.size_flags_vertical = SIZE_EXPAND_FILL if shot_id.is_empty() else SIZE_SHRINK_CENTER
		column.add_child(center)
		var margin: MarginContainer = MarginContainer.new()
		margin.size_flags_horizontal = SIZE_EXPAND_FILL
		center.add_child(margin)
		var words: VBoxContainer = UI.column(margin,ceili((20 if shot_id.is_empty() else 6)*_u))
		var tint: Color = [W.CYAN,W.ORANGE,W.CREAM][(step-1)%3]
		var speaker: Label = W.copy(str(line.speaker),_u,tint,17)
		speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(speaker)
		_ending_caption = W.copy(str(line.text),_u,W.CREAM,27 if shot_id.is_empty() else 21)
		_ending_caption.custom_minimum_size.x = maxf(240*_u,size.x*(.72 if shot_id.is_empty() else .90))
		_ending_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(_ending_caption)
		_cue_voice("ending:%d" % step,str(line.voice))
	else:
		_title.text = "CASE RECORD"
		_ending_caption = W.copy("EXHIBIT SEALED",_u,W.CYAN,40)
		_ending_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_ending_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_ending_caption.size_flags_vertical = SIZE_EXPAND_FILL
		column.add_child(_ending_caption)
		_cue_voice("ending:sealed","")
	var next: Button = W.button("VIEW RESULTS" if step > lines.size() else "CONTINUE",_finish if step > lines.size() else _next_cutaway,_u,true)
	next.name = "FinishHearing" if step > lines.size() else "ContinueCutaway"
	column.add_child(next)
	_update_cutaway(0.0)

func _next_cutaway() -> void:
	if not _interactive() or state.phase != "lights" or not _has_ending() or int(state.ending_step) > _ending_lines().size(): return
	if int(state.ending_step) == 0 and _elapsed < float(Case.PRESENTATION.get("ending_finish_at",9.0)): return
	if int(state.ending_step) > 0 and _elapsed < .35: return
	_stop_voice()
	state.ending_step += 1
	_elapsed = 0
	_letters = 0
	_save()
	_build()

func _update_cutaway(delta: float) -> void:
	# Network loading holds the current step, bounded by the voice player's request timeout.
	if _story_voice._request != null and _story_voice.audible(): _elapsed = maxf(0,_elapsed-delta)
	var step: int = int(state.ending_step)
	var lines: Array = _ending_lines()
	var next: Button = find_child("ContinueCutaway",true,false) as Button
	if step == 0:
		if _stage is W.MeetingLights:
			_stage.elapsed = _elapsed
			_stage.queue_redraw()
		if is_instance_valid(_ending_caption):
			_ending_caption.text = "The far-left light goes dark. Three remain." if _elapsed >= float(Case.PRESENTATION.get("ending_disconnect_at",5.0))+1.0 else "Four figures laugh. Four lights remain."
		var done: bool = _elapsed >= float(Case.PRESENTATION.get("ending_finish_at",9.0))
		if next != null:
			next.disabled = not done
			next.visible = done
		if done and not _story_voice.pending_or_playing(): _next_cutaway()
	elif step <= lines.size():
		if next != null: next.disabled = _elapsed < .35
		if is_instance_valid(_ending_caption):
			_ending_caption.visible_characters = -1 if SettingsService.reduced_motion or SettingsService.text_speed == "instant" else int(_elapsed*32)
		if _elapsed >= maxf(float(lines[step-1].duration)+.7, str(lines[step-1].text).length()/20.0) and not _story_voice.pending_or_playing(): _next_cutaway()
	else:
		if is_instance_valid(_ending_caption):
			_ending_caption.visible_characters = -1 if SettingsService.reduced_motion else int(maxf(0,_elapsed-.25)*9.0)
		var finish: Button = find_child("FinishHearing",true,false) as Button
		if finish != null: finish.disabled = _elapsed < float(Case.PRESENTATION.get("ending_seal_seconds",3.0))

func _refresh_reward_receipt() -> void:
	if not _valid() or state.get("phase", "") != "done": return
	var label: Label = find_child("StoryRewardSummary", true, false) as Label
	if is_instance_valid(label): label.text = PlayerManager.story_reward_summary(Case.ID)
	if _stage is W.RewardDisplay:
		_stage.balance = PlayerManager.credits
		_stage.queue_redraw()

func _results() -> void:
	_title.text = _text("result_title","CASE CLOSED")
	var column: VBoxContainer = _column()
	var scroll: VBoxContainer = UI.scroll_column(column)
	scroll.add_child(W.copy(_text("result_status","MODULE %02d / COMPLETE" % (_module_index()+1)),_u,W.GREEN,22))
	var heading: Label = W.copy(str(Case.TITLE).to_upper()+" COMPLETE",_u,W.CREAM,30)
	heading.name = "CompletionHeading"
	scroll.add_child(heading)
	if state.has("legacy_review") and not state.lights_done:
		heading.text = "EARLIER REVIEW COMPLETED"
		scroll.add_child(W.copy("Your earlier progress is retained. Choose Replay from chapter selection to play the full debate.",_u,W.CYAN,18))
	var reward: W.RewardDisplay = W.RewardDisplay.new()
	reward.u = _u
	reward.award = 0 if _replay else int(state.reward)
	reward.balance = PlayerManager.credits
	reward.gentle = SettingsService.reduced_motion
	reward.elapsed = _elapsed
	reward.custom_minimum_size.y = 100*_u
	scroll.add_child(reward)
	_stage = reward
	if Case.ID == "mod_01_ch_05":
		reward.award = 0
		var summary: Label = W.copy(PlayerManager.story_reward_summary(Case.ID), _u, W.CYAN)
		summary.name = "StoryRewardSummary"
		scroll.add_child(summary)
		for objective: String in Case.STAR_IDS:
			var row: HBoxContainer = HBoxContainer.new()
			row.name = "ResultObjective_" + objective
			row.custom_minimum_size.y = 48 * _u
			row.add_theme_constant_override("separation", ceili(12 * _u))
			scroll.add_child(row)
			var star: UI.ObjectiveStar = UI.ObjectiveStar.new()
			star.earned = objective in PlayerManager.story_stars(Case.ID)
			star.custom_minimum_size = Vector2(32, 32) * _u
			star.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(star)
			var objective_label: Label = W.copy(str(Case.STAR_GOALS[objective]).get_slice(" / ", 0), _u)
			objective_label.name = "ObjectiveLabel"
			objective_label.size_flags_horizontal = SIZE_EXPAND_FILL
			objective_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(objective_label)
	else:
		scroll.add_child(W.copy("Replay / original rewards retained" if _replay else "100 completion + %d clean-work bonus" % maxi(0,int(state.reward)-100),_u))
	scroll.add_child(W.copy("%s clear / Final exhibit saved" % Perks.status(state.perk_run,state.hint_used).capitalize(),_u,W.CYAN))
	var actions: HBoxContainer = HBoxContainer.new()
	actions.name = "ResultActions"
	actions.add_theme_constant_override("separation",ceili(10*_u))
	column.add_child(actions)
	var chapters: Button = W.button("CHAPTER SELECT",_leave,_u,true)
	chapters.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(chapters)
	var perks: Button = W.button(_text("practice_label","PERKS"),_result_practice,_u)
	perks.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(perks)
	if not _text("practice_module", "").is_empty():
		scroll.add_child(W.copy(_text("availability", ""),_u,W.CYAN,16))
		var review: Button = W.button("REVIEW EVIDENCE",func() -> void: Router.push(&"codex",{"chapter_id":Case.ID}),_u)
		review.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(review)

func _perk_menu() -> void:
	if not _interactive() or is_instance_valid(_command_fx): return
	var content: VBoxContainer = _modal("EQUIPPED PERKS")
	content.add_child(W.copy("Story assists keep your stars." if Case.ID == "mod_01_ch_05" else "Using a tool forfeits the clean-work bonus.",_u,W.CREAM,16))
	var row: VBoxContainer = UI.scroll_column(content)
	for id: String in state.perk_run.get("loadout",[]):
		var label: String = Perks.label_for(state.perk_run,id,state.phase,state.captures)
		var button: Button = W.button(str(Perks.DATA[id].name)+" / "+label,_choose_perk.bind(id),_u)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = id == "shield" or id not in PlayerManager.owned_perks or not Perks.allowed(state.perk_run,id,"story_chapter",state.phase,state.captures)
		row.add_child(button)
	content.add_child(W.button("CLOSE",_close_overlay,_u))

func _choose_perk(id: String) -> void:
	if not _valid() or _backgrounded: return
	_close_overlay()
	_use_perk(id)

func _use_perk(id: String) -> void:
	if id == "shield" or id not in PlayerManager.owned_perks or not _interactive() or not Perks.activate(state.perk_run,id,"story_chapter",state.phase,int(state.round),state.captures): return
	_save()
	if id == "reference":
		_evidence(true,true)
		return
	var content: VBoxContainer = _modal(str(Perks.DATA[id].name).to_upper()+" / ASSIST RECORDED")
	var scroll: VBoxContainer = UI.scroll_column(content)
	if id == "recap":
		scroll.add_child(W.copy(_text("recap","A survey offered money. A copied adviser asked for details. A wallet link hid its destination. A prize reused the coffee comment."),_u))
		for solved: int in state.solved:
			scroll.add_child(W.copy("ROUND %02d  /  REFUTED" % (solved+1),_u,W.CYAN,16))
			scroll.add_child(W.copy(str(Case.ROUNDS[solved].result).get_slice("\n",0),_u))
	else:
		var focus: String = "ORDER OF EVENTS"
		var prompt: String = "Match the statement to what happened first. Set aside guesses about who did it."
		if state.phase == "debate":
			var current: Dictionary = Case.ROUNDS[int(state.round)]
			focus = str(current.title)
			prompt = str(current.hint)
		elif state.phase == "final":
			focus = "REPEATED DETAILS"
			prompt = "Compare the message with the earlier records. What does the similarity actually establish?"
		var lens: Label = W.copy("  [  "+focus+"  ]",_u,W.ORANGE,25)
		scroll.add_child(lens)
		if not SettingsService.reduced_motion:
			lens.create_tween().tween_property(lens,"modulate",W.CYAN,.35)
		scroll.add_child(W.copy(prompt,_u))
	content.add_child(W.button("CONTINUE",_close_overlay,_u,true))

func _mark_hint() -> void:
	if Case.ID == "mod_01_ch_05": PlayerManager.StoryRewards.block(state, Case.ID, PlayerManager.StoryRewards.hint_objective(Case.ID, state.phase))
	state.hint_used = true
	if not state.perk_run.is_empty():
		state.perk_run.builtin_hints += 1
		Perks.record(state.perk_run,"builtin_hint",state.phase,int(state.round))

func _evidence(review: bool = false, comparison: bool = false) -> void:
	if not _interactive() or is_instance_valid(_command_fx): return
	var options: Array = []
	if review:
		for item: Dictionary in Case.EXHIBITS: options.append(item.id)
	else: options = Case.ROUNDS[int(state.round)].options
	var hint: String = str(Case.ROUNDS[int(state.round)].correct) if state.auto_hints.has(int(state.round)) and not review else ""
	_modal("")
	var drawer: W.EvidenceDrawer = W.EvidenceDrawer.new()
	drawer.case_data = Case
	drawer.exhibit_overrides = _case_context.get("exhibits",{})
	drawer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.add_child(drawer)
	if not review and _arena_round(): drawer.chosen = _armed
	drawer.build(options,_u,hint,review,comparison)
	drawer.closed.connect(_close_overlay)
	drawer.evidence_selected.connect(_arm)

func _arm(id: String) -> void:
	if not _valid() or _backgrounded or is_instance_valid(_command_fx) or state.phase != "debate" or id not in Case.ROUNDS[int(state.round)].options: return
	_close_overlay()
	_launch_command(id,false)

func _launch_command(id: String, firing: bool, weak_point: String = "") -> void:
	_pending_command = id
	_pending_weak = weak_point
	_command_fx = W.CommandAnimation.new()
	_command_fx.protagonist = _text("protagonist","John")
	_command_fx.effect_style = _text("effect_style","")
	_command_fx.size = _body.size
	_command_fx.position = _body.global_position-global_position
	_command_fx.evidence_title = str(Case.exhibit(id).title)
	_command_fx.firing = firing
	if firing and _arena_round():
		var round_data: Dictionary = Case.ROUNDS[int(state.round)]
		_command_fx.effect_style = "hearing"
		_command_fx.record_id = id
		_command_fx.missed = id != round_data.correct or weak_point != round_data.weak
	_command_fx.gentle = SettingsService.reduced_motion
	for index: int in 5:
		if index < command_durations.size(): _command_fx.durations[index] = command_durations[index]
		if index < command_curves.size(): _command_fx.curves[index] = command_curves[index]
		if index < command_sounds.size(): _command_fx.sounds[index] = command_sounds[index]
		if index < command_sound_offsets.size(): _command_fx.sound_offsets[index] = command_sound_offsets[index]
	_command_fx.fire_duration = command_fire_duration
	_command_fx.fire_curve = command_fire_curve
	_command_fx.fire_sound = command_fire_sound
	_command_fx.finished.connect(_command_finished)
	_command_fx.sound_requested.connect(_command_sound)
	# Sibling of the safe-area layout: resizing/rebuilding it cannot restart the effect.
	add_child(_command_fx)
	if _arena_round(): _suspend_voice()
	_position_command()
	AudioManager.set_story_duck(self,.55)
	_command_fx.advance(0)

func _position_command() -> void:
	if not is_instance_valid(_command_fx): return
	_command_fx.position = _body.global_position-global_position
	_command_fx.size = _body.size
	if _stage is W.DebateStage and _body.size.x > 0 and _body.size.y > 0:
		var start: Vector2 = _stage.launch_point(_pending_command) if _stage.arena and _command_fx.firing else _stage.load_button.get_global_rect().get_center()
		_command_fx.source_fraction = (start-_body.global_position)/_body.size
		var claim: Button = _stage.target
		if _stage.arena and not _pending_weak.is_empty() and _pending_weak == _stage.alternate_phrase:
			claim = _stage.alternate
		_command_fx.target_fraction = (claim.get_global_rect().get_center()-_body.global_position)/_body.size
	_command_fx.paint()

func _command_sound(id: String) -> void:
	if _interactive(): AudioManager.play_sfx(id)

func _command_finished() -> void:
	if not is_instance_valid(_command_fx): return
	var firing: bool = _command_fx.firing
	var evidence: String = _pending_command
	var weak_point: String = _pending_weak
	if firing and _arena_round(): _impact_position = _command_fx.target_fraction
	_cancel_command()
	if not _valid() or state.phase != "debate": return
	if firing: _resolve_fire(evidence,weak_point)
	else:
		_armed = evidence
		_update_statement()
		_suspend_voice()

func _cancel_command() -> void:
	if is_instance_valid(_command_fx):
		_command_fx.hide()
		_command_fx.queue_free()
		AudioManager.set_story_duck(self,1.0)
	_command_fx = null
	_pending_command = ""
	_pending_weak = ""

func _modal(title: String, compact: bool = false) -> VBoxContainer:
	_close_overlay()
	AudioManager.pause_opening_audio(self,true)
	AudioManager.pause_story_music(self,true)
	_shade = ColorRect.new()
	_shade.color = Color(0,0,0,.78)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_shade)
	_overlay = PanelContainer.new()
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.offset_left = 20*_u
	_overlay.offset_right = -20*_u
	_overlay.offset_top = 18*_u
	_overlay.offset_bottom = -18*_u
	# A freshly rebuilt layout has not been sized yet. Use stable safe-area insets.
	if is_instance_valid(_safe):
		_overlay.offset_left = maxf(_overlay.offset_left,_safe.get_theme_constant("margin_left"))
		_overlay.offset_right = -maxf(-_overlay.offset_right,_safe.get_theme_constant("margin_right"))
		_overlay.offset_top = maxf(_overlay.offset_top,_safe.get_theme_constant("margin_top"))
		_overlay.offset_bottom = -maxf(-_overlay.offset_bottom,_safe.get_theme_constant("margin_bottom"))
	if compact:
		_overlay.set_anchors_and_offsets_preset(PRESET_CENTER)
		var dimensions: Vector2 = Vector2(minf(440*_u,size.x-40*_u),minf(280*_u,size.y-36*_u))
		_overlay.offset_left = -dimensions.x*.5
		_overlay.offset_right = dimensions.x*.5
		_overlay.offset_top = -dimensions.y*.5
		_overlay.offset_bottom = dimensions.y*.5
	_overlay.add_theme_stylebox_override("panel",UI.box(W.PANEL,W.CYAN,ceili(14*_u)))
	add_child(_overlay)
	_sync_result_audio()
	_suspend_voice()
	var content: VBoxContainer = UI.column(_overlay,ceili(10*_u))
	if not title.is_empty(): content.add_child(W.copy(title,_u,W.CYAN,22))
	return content

func _close_overlay() -> void:
	if is_instance_valid(_overlay):
		remove_child(_overlay)
		_overlay.queue_free()
	_overlay = null
	if is_instance_valid(_shade):
		remove_child(_shade)
		_shade.queue_free()
	_shade = null
	if _feedback_voice:
		# Dismissing the retort is a skip; the claim behind it keeps its cue and is not replayed.
		_feedback_voice = false
		_story_voice.clear_clip()
		_story_cue = _statement_cue()
	if _active:
		AudioManager.pause_opening_audio(self,_held or _backgrounded)
		AudioManager.pause_story_music(self,_held or _backgrounded)
	_sync_result_audio()
	_suspend_voice()

func _message(title: String, text: String) -> void:
	var content: VBoxContainer = _modal(title)
	var scroll: VBoxContainer = UI.scroll_column(content)
	scroll.add_child(W.copy(text,_u))
	content.add_child(W.button("CONTINUE",_close_overlay,_u,true))

func _menu() -> void:
	if not _active or _backgrounded: return
	if is_instance_valid(_overlay):
		# Zero credibility cannot be bypassed by closing the feedback sheet.
		if not state.is_empty() and state.phase == "debate" and state.credibility == 0: _retry()
		else: _close_overlay()
		return
	var content: VBoxContainer = _modal("HEARING PAUSED",true)
	_shade.color = Color("050B18",.40)
	_overlay.add_theme_stylebox_override("panel",UI.pause_panel(_u))
	(content.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var resume: Button = W.button("RESUME",_close_overlay,_u,true)
	var settings: Button = W.button("SETTINGS",func() -> void: Router.push(&"settings"),_u)
	var leave: Button = W.button("SAVE & CHAPTER SELECT",_leave,_u)
	for button: Button in [resume,settings,leave]:
		UI.style_pause_button(button,button == resume,_u)
		content.add_child(button)

func consume_back() -> bool:
	_menu()
	return true

func _leave() -> void:
	if not _active or _backgrounded: return
	_save()
	if not _testing: Router.replace(&"stage_select", {"module_index": _module_index(), "chapters": true})

func _sync_story_music() -> void:
	var mood: String = "mystery"
	match str(state.get("phase","prep")):
		"intro","final","rebuttal","lights": mood = "suspense"
		"debate": mood = "debate"
		"admission": mood = "sadness"
		"animatic": mood = "mystery" if int(state.animatic_step) < 4 else "resolve"
		"aftermath": mood = "suspense" if int(state.aftermath_step) >= int(Case.PRESENTATION.get("cutaway_step",999)) else "resolve"
		"done": mood = "resolve"
	AudioManager.set_story_mood(self,mood)
	AudioManager.pause_story_music(self,_backgrounded or _held or is_instance_valid(_overlay))

func _change(phase: String) -> void:
	_final_linking = -1.0
	if phase == "final":
		_final_opening_time = 0.0
		_final_opening_done = false
		_final_opening_cued = false
	if phase != "debate": _cancel_command()
	_stop_voice()
	state.phase = phase
	_elapsed = 0
	_dialogue_text = ""
	_save()
	_build()

func _process(delta: float) -> void:
	if not _interactive(): return
	if _stage is W.ClosingArgument:
		_stage.advance_feedback(delta,SettingsService.reduced_motion)
	if state.phase == "final" and Case.ID == "mod_01_ch_05" and not _final_opening_done:
		_final_opening_time = minf(4.0,_final_opening_time+delta*(1.7 if SettingsService.reduced_motion else 1.0))
		if _final_opening_time >= 2.55 and not _final_opening_cued:
			_final_opening_cued = true
			AudioManager.play_opening_cue("thump",self)
		_update_final_opening()
		if _final_opening_time >= 4.0: _finish_final_opening()
		return
	if state.phase == "final" and _final_linking >= 0.0:
		_final_linking += delta
		if is_instance_valid(_final_link): _final_link.queue_redraw()
		if SettingsService.reduced_motion or _final_linking >= .85: _complete_final_match()
		return
	if not _memory_data.is_empty() and _memory_time < MEMORY_ENTRY_SECONDS:
		_memory_time = minf(MEMORY_ENTRY_SECONDS,_memory_time+delta)
		_update_memory_transition()
		_suspend_voice()
		return
	if not _memory_data.is_empty() and is_instance_valid(_memory_call):
		var status: Label = _memory_call.find_child("CallStatus",true,false) as Label
		if status != null:
			var seconds: int = int(_story_voice.get_playback_position()) if _story_voice.playing else 0
			status.text = "CONNECTED · %02d:%02d" % [seconds / 60,seconds % 60]
	if is_instance_valid(_command_fx):
		_position_command()
		_command_fx.advance(delta)
		return
	if state.phase == "debate" and _held: return
	_elapsed += delta
	if state.phase == "intro":
		if not _connecting:
			_elapsed = 0
			return
		if _stage is W.JoiningImpact:
			_stage.advance(_elapsed,true,SettingsService.reduced_motion)
		var arrival: int = mini(5,floori((_elapsed-1.8)/.45))
		if arrival >= 0 and arrival > _arrival_cue and _elapsed < 5.2:
			_arrival_cue = arrival
			AudioManager.play_sfx("ui_notification")
		if _elapsed >= W.JoiningImpact.REVEAL_AT and not _impact:
			_impact = true
			AudioManager.play_opening_cue("takeover",self)
		if _elapsed >= W.JoiningImpact.FINISH_AT: _start_round()
	elif state.phase == "debate":
		if _stage is W.DebateStage:
			_stage.animate(delta,maxf(0,_round_intro-delta) if _stage.arena else _round_intro)
		if _round_intro > 0:
			_round_intro = maxf(0,_round_intro-delta)
			_elapsed = 0
			if _round_intro == 0: _statement_voice()
			return
		# Listening must not require choosing evidence before hearing the claim.
		# Reflection remains an explicit replay gate; drawers and Hold pause above.
		if _reflecting:
			_elapsed = 0
			return
		if int(state.credibility) == 0:
			_retry()
			return
		# A loading or playing recording holds the statement; a failed request releases it.
		if _elapsed >= (8.0 if _voice == 3 else 4.0) and not _story_voice.pending_or_playing():
			_elapsed = 0
			if _voice == 3: _reflecting = true
			else: _voice += 1
			_update_statement()
	elif state.phase == "lights":
		if _has_ending():
			_update_cutaway(delta)
			return
		if _stage is W.MeetingLights:
			_stage.elapsed = _elapsed
			_stage.queue_redraw()
		var finish: Button = find_child("FinishHearing",true,false) as Button
		if finish != null: finish.disabled = _elapsed < 3
	elif state.phase == "final": _update_final_chat()
	elif state.phase == "rebuttal" and is_instance_valid(_rebuttal_fx):
		_rebuttal_fx.elapsed = _elapsed
		_rebuttal_fx.queue_redraw()
		if _elapsed >= .55 and not _counter_sound:
			_counter_sound = true
			AudioManager.play_sfx("debate_counter")
		if _elapsed >= 2.2:
			_rebuttal_fx.queue_free()
			_rebuttal_fx = null
			(_body.get_child(0) as Control).show()
			AudioManager.set_story_duck(self,1.0)
		else: return
	elif state.phase == "done":
		if _stage is W.RewardDisplay:
			_stage.elapsed = _elapsed
			_stage.queue_redraw()
		var heading: Label = find_child("CompletionHeading",true,false) as Label
		if heading != null: heading.modulate.a = 1.0 if SettingsService.reduced_motion else smoothstep(0,.7,_elapsed)
	_sync_voice_page()
	if is_instance_valid(_dialogue) and _dialogue.visible_characters >= 0:
		_letters += delta*32*SettingsService.text_speed_multiplier()
		_dialogue.visible_characters = int(_letters)
		if not _story_voice.pending_or_playing(): AudioManager.play_dialogue_blip(_dialogue.text.get_slice(":",0),"neutral",int(_letters),self)
		if _letters >= _dialogue.text.length():
			_dialogue.visible_characters = -1
			AudioManager.stop_dialogue_blips(self)
	if is_instance_valid(_admission_transcript):
		_admission_transcript.visible_characters = _dialogue.visible_characters
	if state.phase == "animatic" and is_instance_valid(_cinematic_art) and not SettingsService.reduced_motion:
		_cinematic_art.modulate.a = minf(1,.55+_elapsed*1.4)

func _text(key: String, fallback: String) -> String:
	return str(_case_context.get(key,Case.PRESENTATION.get(key,fallback)))

func _exhibit(id: String) -> Dictionary:
	return _case_context.get("exhibits",{}).get(id,Case.exhibit(id))

func _module_index() -> int:
	return int(Case.ID.get_slice("_",1))-1

func _cast() -> PackedStringArray:
	return PackedStringArray(Case.PRESENTATION.get("cast",["John","Sir Rham","Eric","Dan","Mika","Jobert"]))

func _result_practice() -> void:
	if not _interactive() or state.phase != "done": return
	var module_id: String = _text("practice_module","")
	if module_id.is_empty(): Router.push(&"upgrades",{})
	else: Router.push(&"lesson_player",{"practice":true,"practice_module":module_id})
