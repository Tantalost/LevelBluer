extends Node
## Autoload singleton, registered as "Router".
##
## Owns every screen transition in Level Blue. Screens never call
## change_scene_to_file() and never add each other as children — they call
## Router.push() / Router.pop(). Keeping navigation in one place is what makes
## the header back arrows and Android's system back gesture behave identically
## without duplicated logic in nine different screens.
##
## REQUIRED project setting:
##   Application > Config > Quit On Go Back = OFF
## Without it Godot quits the app on the Android back gesture before this
## script ever sees the notification.

signal screen_changed(screen_id: StringName)
signal tutorial_state_changed
signal tutorial_leave_requested
signal navigation_cancel_requested
var navigation_confirmation_open: bool = false
const Remediation: GDScript = preload("res://src/gameplay/decision/stage_remediation.gd")

var is_tutorial: bool = false
var tutorial_replay: bool = false
var tutorial_beat: StringName = &""
var active_stage_index: int = 0
var active_module_id: String = "mod_01"

const SCREENS: Dictionary = {
	&"splash":       "res://src/ui/screens/intro/splash_screen.tscn",
	&"asset_loading": "res://src/ui/screens/intro/splash_screen.tscn",
	&"intro":        "res://src/ui/screens/intro/intro_screen.tscn",
	&"login":        "res://src/ui/screens/login/login_screen.tscn",
	&"opening":      "res://src/ui/screens/intro/student_opening.tscn",
	&"dashboard":    "res://src/ui/screens/dashboard/dashboard_screen.tscn",
	&"store":        "res://src/ui/screens/store/store_screen.tscn",
	&"lessons":      "res://src/ui/screens/intel/lessons_screen.tscn",
	&"school_content": "res://src/ui/screens/intel/school_content_screen.tscn",
	&"lesson_player": "res://src/ui/screens/intel/lesson_player_screen.tscn",
	&"codex":        "res://src/ui/screens/intel/codex_screen.tscn",
	&"progress":     "res://src/ui/screens/progress/progress_screen.tscn",
	&"upgrades":     "res://src/ui/screens/deploy/perk_screen.tscn",
	&"legacy_upgrades": "res://src/ui/screens/deploy/upgrade_screen.tscn",
	&"missions":     "res://src/ui/screens/deploy/missions_screen.tscn",
	&"stage_select": "res://src/ui/screens/deploy/stage_select_screen.tscn",
	&"module_intro": "res://src/ui/screens/deploy/module_intro_screen.tscn",
	&"survey_chapter": "res://src/ui/screens/deploy/survey_chapter_screen.tscn",
	&"confrontation": "res://src/ui/screens/deploy/confrontation_screen.tscn",
	&"module_stages": "res://src/ui/screens/deploy/module_stage_screen.tscn",
	&"password_change": "res://src/ui/screens/login/password_change_screen.tscn",
	&"settings":     "res://src/ui/screens/settings/settings_screen.tscn",
	&"profile":      "res://src/ui/screens/profile/profile_screen.tscn",
	&"pretest":      "res://src/ui/screens/pretest/pretest_screen.tscn",
	&"pvp_battle":   "res://src/ui/screens/pvp/pvp_battle_screen.tscn",
	&"pvp_online":   "res://src/ui/screens/pvp/pvp_online_screen.tscn",
	&"victory":      "res://src/ui/screens/victory/victory_screen.tscn",
	&"certificate":  "res://src/ui/screens/intel/certificate_screen.tscn",
}

## Emitted when the player tries to back out of the root screen. The main
## scene listens for this and shows a "Quit Level Blue?" confirmation, rather
## than dropping a student out of the app mid-session.
signal quit_requested

const LEVEL_SCENE := "res://src/gameplay/level_base.tscn"
const PREVIEW_SCENE := "res://src/gameplay/preview/stage_one_preview.tscn"
const TUTORIAL_SCENE: String = "res://src/gameplay/tutorial/tutorial_match.tscn"
const STAGE_ONE_LIVE_SCENE := "res://src/gameplay/decision/stage_one_live.tscn"
const ASSESSMENT_LIVE_SCENE: String = "res://src/gameplay/assessment_live.tscn"
var active_match_context: MatchContext = MatchContext.new()

var _host: Control = null
var _stack: Array[BaseScreen] = []
var _busy: bool = false
var _gameplay: Node = null


## Called once by the main scene, passing the Control that screens live inside.
func register_host(host: Control) -> void:
	_host = host


## Hands off to the TD scene without change_scene_to_file(). Swapping the tree
## root would destroy Main.tscn (ScreenHost, quit dialog, the UI stack).
func start_level(stage_index: int, module_id: String = "") -> void:
	if _busy or _host == null:
		push_error("Router: cannot start level (host not registered or busy)")
		return
	if _gameplay != null and is_instance_valid(_gameplay):
		push_warning("Router: a level is already running")
		return
	if not ResourceLoader.exists(LEVEL_SCENE):
		push_error("Router: level scene missing at %s" % LEVEL_SCENE)
		return
	if not module_id.strip_edges().is_empty():
		active_module_id = module_id.strip_edges()
	elif active_module_id.strip_edges().is_empty():
		active_module_id = "mod_01"
	await _navigate(true, func() -> void: _begin_gameplay(stage_index))


func start_gameplay_preview() -> void:
	if _busy or _host == null or is_tutorial or is_instance_valid(_gameplay):
		return
	if not StageManager.access_reason(1, "mod_01").is_empty():
		return
	await _navigate(true, func() -> void: _begin_gameplay(0, MatchContext.stage_one_preview()))


func start_tutorial(replay: bool = false) -> void:
	if _busy or _host == null or is_instance_valid(_gameplay):
		return
	await replace_all(&"opening", {"part": "tutorial", "replay": replay})


func replay_intro() -> void:
	if _busy or _host == null or is_instance_valid(_gameplay):
		return
	await replace_all(&"opening", {"part": "intro", "replay": true})


## Retained defense drill; not the automatic student opening.
func start_defense_training(replay: bool = false) -> void:
	if _busy or _host == null or is_instance_valid(_gameplay):
		return
	if not replay and not PlayerManager.needs_tutorial():
		open_module_select_screen()
		return
	tutorial_replay = replay
	is_tutorial = true
	tutorial_beat = &"match"
	tutorial_state_changed.emit()
	active_module_id = "mod_01"
	await start_level(0)
	if _gameplay == null or not is_instance_valid(_gameplay):
		is_tutorial = false
		tutorial_replay = false
		tutorial_beat = &""
		tutorial_state_changed.emit()


func enter_gameplay(stage_index: int) -> void:
	if _host == null:
		push_error("Router: cannot enter gameplay (host not registered)")
		return
	var tree: SceneTree = get_tree()
	while _busy:
		if tree == null:
			return
		await tree.process_frame
	if not _context_for_stage(stage_index).geometric and not AssetManager.has_required_gameplay_assets():
		push_error("Router: required gameplay assets are not available locally")
		return
	if _gameplay != null and is_instance_valid(_gameplay):
		push_warning("Router: a level is already running")
		return
	await _navigate(true, func() -> void:
		if current_screen_id() == &"asset_loading":
			_pop_now()
		_begin_gameplay(stage_index)
	)


func return_to_stage_select() -> void:
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		if _host == null:
			return
		_set_ui_stack_active(true)
		if not _stack.is_empty():
			_stack.back().on_resume()
		screen_changed.emit(current_screen_id())
	, true)


func restart_level() -> void:
	var stage: int = active_stage_index
	var context: MatchContext = active_match_context
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_begin_gameplay(stage, context)
	)


func advance_level() -> void:
	# Stage indices are zero-based; index 9 is the final stage.
	if active_stage_index >= 9:
		return
	var next_stage: int = active_stage_index + 1
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_begin_gameplay(next_stage)
	)


func open_defeat_upgrades() -> void:
	if _host == null:
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		_push_now(&"legacy_upgrades")
	)


func open_dashboard() -> void:
	if _host == null:
		push_error("Router: cannot open Dashboard (host not registered)")
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
	)


func open_settings() -> void:
	if _host == null:
		push_error("Router: cannot open Settings (host not registered)")
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		_push_now(&"settings")
	)


func open_stage_remediation(module_id: String, stage_id: int) -> void:
	if _host == null or _busy or not Remediation.pending(PlayerManager, module_id, stage_id):
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_push_now(&"lesson_player", {"module_id": module_id, "remediation_stage": stage_id})
	)


func retry_after_remediation(module_id: String, stage_id: int) -> void:
	if _host == null or _busy or not Remediation.enabled(module_id, stage_id):
		return
	var review: Dictionary = Remediation.latest(PlayerManager, module_id, stage_id)
	if review.get("status", "") != "ready" or not StageManager.access_reason(stage_id, module_id).is_empty():
		return
	await _navigate(true, func() -> void:
		if not Remediation.consume_review(PlayerManager, module_id, stage_id):
			return
		_teardown_gameplay()
		if current_screen_id() == &"lesson_player":
			if _stack.size() > 1:
				_pop_now()
			else:
				_replace_all_now(&"stage_select")
		active_module_id = module_id
		_begin_gameplay(stage_id - 1)
	)


func open_lessons() -> void:
	if _host == null:
		push_error("Router: cannot open Lessons (host not registered)")
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		# Lessons returns directly to Dashboard, including after a failed stage.
		_push_now(&"lessons")
	)


func open_tutorial_upgrades() -> void:
	if _host == null:
		push_error("Router: cannot open tutorial upgrades (host not registered)")
		return
	is_tutorial = true
	tutorial_beat = &"upgrade"
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		_push_now(&"legacy_upgrades")
	)


func open_tutorial_lesson() -> void:
	if _host == null:
		push_error("Router: cannot open tutorial lesson (host not registered)")
		return
	is_tutorial = true
	tutorial_beat = &"lesson"
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		_push_now(&"lesson_player", {"module_id": "mod_01", "tutorial": true})
	)


func open_tutorial_dashboard() -> void:
	if _host == null:
		push_error("Router: cannot open tutorial dashboard (host not registered)")
		return
	is_tutorial = true
	tutorial_beat = &"dash"
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
	)


func finish_tutorial() -> void:
	PlayerManager.mark_tutorial_complete()
	is_tutorial = false
	tutorial_replay = false
	tutorial_beat = &""
	tutorial_state_changed.emit()


## Dismiss onboarding, not the learning gates. Nothing is graded or unlocked.
func leave_tutorial() -> void:
	if _busy or _host == null:
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		PlayerManager.skip_tutorial()
		is_tutorial = false
		tutorial_replay = false
		tutorial_beat = &""
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		tutorial_state_changed.emit()
	, true)


func request_exit_game() -> void:
	if not _busy:
		quit_requested.emit()


func open_codex(skill_id: String) -> void:
	if _host == null:
		push_error("Router: cannot open Codex (host not registered)")
		return
	var topic: String = skill_id if not skill_id.is_empty() else "phishing"
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		_push_now(&"codex", {"skill_id": topic})
	)


func open_splash_screen() -> void:
	if _host == null:
		push_error("Router: cannot open Splash (host not registered)")
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"splash")
	)


func open_login_screen() -> void:
	if _host == null:
		push_error("Router: cannot open Login (host not registered)")
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"login")
	)


func open_certificate_screen(module_id: String = "mod_01") -> void:
	if _host == null:
		push_error("Router: cannot open Certificate (host not registered)")
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		_push_now(&"certificate", {"module_id": module_id})
	)


func open_missions_screen() -> void:
	if _host == null:
		push_error("Router: cannot open Missions (host not registered)")
		return
	if _gameplay != null and is_instance_valid(_gameplay):
		await _navigate(true, func() -> void:
			_teardown_gameplay()
			_set_ui_stack_active(true)
			_replace_all_now(&"dashboard")
			_push_now(&"missions")
		)
		return
	_push_now(&"missions")


func open_module_select_screen() -> void:
	if _host == null:
		push_error("Router: cannot open Module Select (host not registered)")
		return
	var from_dashboard: bool = current_screen_id() == &"dashboard"
	await _navigate(not from_dashboard, func() -> void:
		_dismiss_missions_if_open()
		_push_now(&"stage_select", {"boot": current_screen_id() == &"dashboard"})
	)


func open_stage_select_screen() -> void:
	open_module_select_screen()


func _dismiss_missions_if_open() -> void:
	if current_screen_id() != &"missions":
		return
	if _stack.size() <= 1:
		return
	_pop_now()


func open_victory(accuracy: float, gold: int) -> void:
	var payout: int = maxi(0, gold)
	open_results({
		"won": true,
		"credits": payout,
		"materials": payout,
		"accuracy": accuracy,
	})


func open_defeat(tip: String, weak_skill: String, credits: int = 0) -> void:
	var payout: int = maxi(0, credits)
	open_results({
		"won": false,
		"credits": payout,
		"materials": payout,
		"tip": tip,
		"weak_skill": weak_skill,
	})


func open_results(args: Dictionary) -> void:
	if _host == null:
		push_error("Router: cannot open results (host not registered)")
		return
	await _navigate(true, func() -> void:
		_teardown_gameplay()
		_set_ui_stack_active(true)
		_replace_all_now(&"dashboard")
		_push_now(&"victory", args)
	)


func retry_level() -> void:
	if not _stack.is_empty() and _stack.back().screen_id == &"victory":
		_pop_now()
	start_level(active_stage_index)


func _teardown_gameplay() -> void:
	if _gameplay == null:
		return
	if is_instance_valid(_gameplay):
		var parent: Node = _gameplay.get_parent()
		if parent != null:
			parent.remove_child(_gameplay)
		_gameplay.queue_free()
	_gameplay = null
	active_match_context = MatchContext.new()
	Engine.time_scale = 1.0
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false


func push(screen_id: StringName, args: Dictionary = {}) -> void:
	await _navigate(not _is_overlay(screen_id), func() -> void: _push_now(screen_id, args))


## Only the Dashboard entry and the selected lesson use the journey artwork.
## The source stays on the stack so Back can return to the same button.
func push_lesson_page(screen_id: StringName, args: Dictionary, source: Control) -> void:
	var swap: Callable = func() -> void:
		_push_now(screen_id, args)
		if current_screen_id() == screen_id:
			_stack.back().set_meta(&"lesson_source", source)
	await _travel_lesson(source, swap)


func _travel_lesson(source: Control, swap: Callable, backwards: bool = false) -> void:
	if _busy or _host == null: return
	if SettingsService.reduced_motion or not is_instance_valid(source):
		await _navigate(false, swap)
		return
	_busy = true
	var art: Control = LessonsScreen.Passage.new(source)
	var skipped: bool = await TransitionManager.lesson_passage(art, swap, backwards)
	if skipped and current_screen_id() == &"lessons":
		(_stack.back() as LessonsScreen).settle_entry()
	_busy = false


## Clears the whole stack and starts fresh. Use this for login -> dashboard,
## where backing up into the login form would be wrong.
func replace_all(screen_id: StringName, args: Dictionary = {}) -> void:
	if screen_id == &"dashboard" and current_screen_id() in [&"login", &"password_change", &"intro", &"splash", &"asset_loading"]:
		screen_id = student_home_screen()
	await _navigate(not _is_overlay(screen_id), func() -> void: _replace_all_now(screen_id, args))


func student_home_screen() -> StringName:
	return &"opening" if PlayerManager.needs_opening() else &"dashboard"


## Drops the current screen and opens `screen_id` in its place. Back then
## returns to whatever was under the current screen, not to this one.
func replace(screen_id: StringName, args: Dictionary = {}) -> void:
	# Keep the same return target when the completed pretest yields to the map.
	if current_screen_id() == &"pretest" and screen_id == &"lesson_player" and _stack.back().has_meta(&"lesson_source"):
		var source: Control = _stack.back().get_meta(&"lesson_source")
		# A cleared module can lead to another required check-in. Resolve that
		# before swapping, since pushes from on_enter cannot run while busy.
		var journey: LessonsScreen = _stack[-2] as LessonsScreen
		var target: StringName = journey.module_entry(str(args.get("module_id", "")))
		await _travel_lesson(source, func() -> void:
			_replace_now(target, args)
			if current_screen_id() == target:
				_stack.back().set_meta(&"lesson_source", source)
		)
		return
	# Older chapter and intro exits request a new selector. Unwind the existing
	# phone instead, preserving its scroll-free inbox, selection and Dashboard.
	if screen_id in [&"stage_select", &"module_stages"] and _from_phone():
		await pop()
		return
	await _navigate(not _is_overlay(screen_id), func() -> void: _replace_now(screen_id, args))


func open_phone_message(screen_id: StringName, args: Dictionary, row: Button) -> void:
	if _busy or current_screen_id() != &"stage_select": return
	if screen_id not in [&"survey_chapter", &"confrontation", &"module_intro"]: return
	_busy = true
	var selector: BaseScreen = _stack.back()
	_push_now(screen_id, args)
	if current_screen_id() == screen_id:
		var scene: BaseScreen = _stack.back()
		scene.set_meta(&"phone_row", row)
		selector.show()
		await TransitionManager.zoom_message(selector, row, scene, false)
		selector.hide()
	_busy = false


func _from_phone() -> bool:
	return _stack.size() > 1 and _stack[-2].screen_id == &"stage_select" and _stack.back().has_meta(&"phone_row")


func pop() -> void:
	if _busy or _stack.size() <= 1:
		return
	if _stack.back().has_meta(&"lesson_source"):
		var source: Control = _stack.back().get_meta(&"lesson_source")
		await _travel_lesson(source, _pop_now, true)
		return
	if _from_phone():
		_busy = true
		var scene: BaseScreen = _stack.back()
		var row: Button = scene.get_meta(&"phone_row")
		var selector: BaseScreen = _stack[-2]
		selector.on_resume()
		await TransitionManager.zoom_message(selector, row, scene, true)
		_pop_now(false)
		_busy = false
		return
	if current_screen_id() == &"stage_select" and _stack[-2].screen_id == &"dashboard":
		await _navigate(false, _pop_now)
		return
	await _navigate(not _is_overlay(current_screen_id()), func() -> void: _pop_now(), true)


## Single entry point for "the player wants to go back" — wire your header
## back arrows to this, not to pop(), so screens that must not be dismissed
## (the forced password change) can refuse in one place.
func request_back() -> void:
	if navigation_confirmation_open:
		navigation_cancel_requested.emit()
		return
	var feedback: Node = get_tree().get_first_node_in_group("student_feedback_modal")
	if feedback != null:
		feedback.call("_dismiss")
		return
	if is_tutorial or (current_screen_id() == &"dashboard" and PlayerManager.needs_tutorial()):
		tutorial_leave_requested.emit()
		return
	if _gameplay != null and is_instance_valid(_gameplay):
		if active_match_context.geometric and _gameplay.has_method("toggle_pause"):
			_gameplay.toggle_pause()
			return
		var manager: Node = _gameplay.get_node_or_null("LevelManager")
		if manager is LevelManager:
			(manager as LevelManager).toggle_pause()
		return
	if _busy or _stack.is_empty():
		return

	var current: BaseScreen = _stack.back()
	if current.consume_back():
		return
	if not current.can_go_back():
		return

	if _stack.size() == 1:
		quit_requested.emit()
		return

	pop()


func current_screen_id() -> StringName:
	return _stack.back().screen_id if not _stack.is_empty() else &""


## True while a transition is running; push()/pop() calls made now are dropped.
func is_busy() -> bool:
	return _busy


func is_top(screen: BaseScreen) -> bool:
	return _host != null and _stack.size() > 1 and not _stack.is_empty() and _stack.back() == screen


func _navigate(use_fx: bool, action: Callable, backwards: bool = false) -> void:
	if _busy or _host == null:
		return
	_busy = true
	var play_fx: bool = use_fx and not _stack.is_empty()
	if play_fx:
		await TransitionManager.cover(backwards)
	action.call()
	if play_fx:
		var tree: SceneTree = get_tree()
		if tree != null:
			await tree.process_frame
		await TransitionManager.reveal(backwards)
	_busy = false


func _is_overlay(screen_id: StringName) -> bool:
	return screen_id == &"missions"


func _push_now(screen_id: StringName, args: Dictionary = {}) -> void:
	var screen: BaseScreen = _instantiate(screen_id)
	if screen == null:
		return
	if not _stack.is_empty():
		_stack.back().on_exit()
	_host.add_child(screen)
	_stack.push_back(screen)
	screen.on_enter(args)
	screen_changed.emit(screen_id)


func _replace_now(screen_id: StringName, args: Dictionary = {}) -> void:
	var screen: BaseScreen = _instantiate(screen_id)
	if screen == null:
		return
	if not _stack.is_empty():
		var leaving: BaseScreen = _stack.pop_back()
		leaving.on_exit()
		if leaving.get_parent() == _host:
			_host.remove_child(leaving)
		leaving.queue_free()
	_host.add_child(screen)
	_stack.push_back(screen)
	screen.on_enter(args)
	screen_changed.emit(screen_id)


func _replace_all_now(screen_id: StringName, args: Dictionary = {}) -> void:
	var screen: BaseScreen = _instantiate(screen_id)
	if screen == null:
		return
	for existing in _stack:
		existing.on_exit()
		existing.queue_free()
	_stack.clear()
	_host.add_child(screen)
	_stack.push_back(screen)
	screen.on_enter(args)
	screen_changed.emit(screen_id)


func _pop_now(resume: bool = true) -> void:
	if _stack.size() <= 1:
		return
	var leaving: BaseScreen = _stack.pop_back()
	leaving.on_exit()
	if leaving.get_parent() == _host:
		_host.remove_child(leaving)
	leaving.queue_free()
	if _stack.is_empty():
		return
	var arriving: BaseScreen = _stack.back()
	if resume: arriving.on_resume()
	screen_changed.emit(arriving.screen_id)


func _context_for_stage(stage_index: int) -> MatchContext:
	if is_tutorial:
		return MatchContext.guided_training()
	# Authored school/college assessments share geometric combat with story stages.
	var stage_id: int = stage_index + 1
	var decision_stage: bool = not is_tutorial and DecisionScenarios.is_decision_stage(active_module_id, stage_id)
	var assessment_stage: bool = not is_tutorial and active_module_id in ["mod_01", "mod_02"] and stage_id == 10
	var context: MatchContext = MatchContext.stage_one_live() if decision_stage or assessment_stage else MatchContext.new()
	context.stage_id = stage_id
	context.module_id = active_module_id
	return context

func _scene_for_context(context: MatchContext) -> String:
	if context.tutorial:
		return TUTORIAL_SCENE
	if context.preview:
		return PREVIEW_SCENE
	if context.geometric and context.module_id in ["mod_01", "mod_02"] and context.stage_id == 10:
		return ASSESSMENT_LIVE_SCENE
	return STAGE_ONE_LIVE_SCENE if context.geometric else LEVEL_SCENE

func _begin_gameplay(stage_index: int, context: MatchContext = null) -> void:
	if context == null:
		context = _context_for_stage(stage_index)
	context.stage_id = stage_index + 1
	if context.persistent and not context.tutorial and not context.preview and not StageManager.access_reason(context.stage_id, context.module_id).is_empty():
		push_warning("Router: complete the displayed lesson and stage requirements before deploying.")
		_set_ui_stack_active(true)
		if not _stack.is_empty():
			_stack.back().on_resume()
		return
	if context.geometric and context.persistent:
		var supported: bool = DecisionScenarios.is_decision_stage(context.module_id, context.stage_id) or (context.module_id in ["mod_01", "mod_02"] and context.stage_id == 10)
		if not supported or is_tutorial or not StageManager.access_reason(context.stage_id, context.module_id).is_empty():
			push_warning("Router: this stage is not available for this session.")
			_set_ui_stack_active(true)
			return
		# One gate for deployment, retry, and asset-loading entry points. Called
		# inside the router transition, so push directly instead of nesting navigation.
		if Remediation.pending(PlayerManager, context.module_id, context.stage_id):
			_set_ui_stack_active(true)
			_push_now(&"lesson_player", {"module_id": context.module_id, "remediation_stage": context.stage_id})
			return
	if not context.geometric and not AssetManager.has_required_gameplay_assets():
		push_error("Router: required gameplay assets are not available locally")
		_set_ui_stack_active(true)
		return
	active_stage_index = stage_index
	if _gameplay != null and is_instance_valid(_gameplay):
		push_warning("Router: a level is already running")
		return
	var scene_path: String = _scene_for_context(context)
	if not ResourceLoader.exists(scene_path):
		push_error("Router: level scene missing at %s" % scene_path)
		return
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_error("Router: failed to load %s" % scene_path)
		return
	var instance: Node = packed.instantiate()
	if instance == null:
		push_error("Router: failed to instantiate level")
		return
	# Configure before entering the tree; no preview side effects can run first.
	active_match_context = context
	if context.geometric:
		instance.set("match_context", context)
	if not _stack.is_empty():
		_stack.back().on_exit()
	_set_ui_stack_active(false)
	_gameplay = instance
	var parent: Node = _host.get_parent()
	if parent == null:
		_gameplay = null
		instance.queue_free()
		_set_ui_stack_active(true)
		push_error("Router: ScreenHost has no parent")
		return
	parent.add_child(_gameplay)
	screen_changed.emit(&"gameplay")


func _set_ui_stack_active(active: bool) -> void:
	if _host == null:
		return
	_host.visible = active
	_host.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	_set_canvas_layers_visible(_host, active)


func _set_canvas_layers_visible(node: Node, active: bool) -> void:
	# CanvasLayer is not a CanvasItem. Hiding a parent Control does not stop it
	# from compositing, which is why BREACH left Tiny Forest under the quiz.
	var kids: Array = node.get_children()
	for i in kids.size():
		var child: Node = kids[i] as Node
		if child == null:
			continue
		var layer: CanvasLayer = child as CanvasLayer
		if layer != null:
			layer.visible = active
		_set_canvas_layers_visible(child, active)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		request_back()


func _instantiate(screen_id: StringName) -> BaseScreen:
	if _host == null:
		return null
	if not SCREENS.has(screen_id):
		push_error("Router: unknown screen id '%s'" % screen_id)
		return null

	var path: String = SCREENS[screen_id]
	if not ResourceLoader.exists(path):
		push_error("Router: scene missing for '%s' at %s" % [screen_id, path])
		return null
	var packed: PackedScene = load(path)
	if packed == null:
		push_error("Router: failed to load '%s' at %s" % [screen_id, path])
		return null

	var instance: Node = packed.instantiate()
	if instance == null or not (instance is BaseScreen):
		push_error("Router: invalid scene for '%s' at %s" % [screen_id, path])
		if instance != null:
			instance.queue_free()
		return null

	var screen: BaseScreen = instance
	screen.screen_id = screen_id
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	return screen
