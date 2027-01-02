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

var is_tutorial: bool = false
var tutorial_replay: bool = false
var tutorial_beat: StringName = &""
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
	&"missions":     "res://src/ui/screens/deploy/missions_screen.tscn",
	&"stage_select": "res://src/ui/screens/deploy/stage_select_screen.tscn",
	&"module_intro": "res://src/ui/screens/deploy/module_intro_screen.tscn",
	&"survey_chapter": "res://src/ui/screens/deploy/survey_chapter_screen.tscn",
	&"confrontation": "res://src/ui/screens/deploy/confrontation_screen.tscn",
	&"password_change": "res://src/ui/screens/login/password_change_screen.tscn",
	&"settings":     "res://src/ui/screens/settings/settings_screen.tscn",
	&"profile":      "res://src/ui/screens/profile/profile_screen.tscn",
	&"pretest":      "res://src/ui/screens/pretest/pretest_screen.tscn",
	&"pvp_battle":   "res://src/ui/screens/pvp/pvp_battle_screen.tscn",
	&"pvp_online":   "res://src/ui/screens/pvp/pvp_online_screen.tscn",
	&"certificate":  "res://src/ui/screens/intel/certificate_screen.tscn",
}

## Emitted when the player tries to back out of the root screen. The main
## scene listens for this and shows a "Quit Level Blue?" confirmation, rather
## than dropping a student out of the app mid-session.
signal quit_requested

var _host: Control = null
var _stack: Array[BaseScreen] = []
var _busy: bool = false


## Called once by the main scene, passing the Control that screens live inside.
func register_host(host: Control) -> void:
	_host = host


func start_tutorial(replay: bool = false) -> void:
	if _busy or _host == null:
		return
	await replace_all(&"opening", {"part": "tutorial", "replay": replay})


func replay_intro() -> void:
	if _busy or _host == null:
		return
	await replace_all(&"opening", {"part": "intro", "replay": true})


func open_dashboard() -> void:
	if _host == null:
		push_error("Router: cannot open Dashboard (host not registered)")
		return
	await _navigate(true, func() -> void:
		_replace_all_now(&"dashboard")
	)


func open_settings() -> void:
	if _host == null:
		push_error("Router: cannot open Settings (host not registered)")
		return
	await _navigate(true, func() -> void:
		_replace_all_now(&"dashboard")
		_push_now(&"settings")
	)


func open_lessons() -> void:
	if _host == null:
		push_error("Router: cannot open Lessons (host not registered)")
		return
	await _navigate(true, func() -> void:
		_replace_all_now(&"dashboard")
		# Lessons returns directly to Dashboard, including after a failed stage.
		_push_now(&"lessons")
	)


func open_tutorial_lesson() -> void:
	if _host == null:
		push_error("Router: cannot open tutorial lesson (host not registered)")
		return
	is_tutorial = true
	tutorial_beat = &"lesson"
	await _navigate(true, func() -> void:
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
		PlayerManager.skip_tutorial()
		is_tutorial = false
		tutorial_replay = false
		tutorial_beat = &""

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
		_replace_all_now(&"dashboard")
		_push_now(&"codex", {"skill_id": topic})
	)


func open_splash_screen() -> void:
	if _host == null:
		push_error("Router: cannot open Splash (host not registered)")
		return
	await _navigate(true, func() -> void:
		_replace_all_now(&"splash")
	)


func open_login_screen() -> void:
	if _host == null:
		push_error("Router: cannot open Login (host not registered)")
		return
	await _navigate(true, func() -> void:
		_replace_all_now(&"login")
	)


func open_certificate_screen(module_id: String = "mod_01") -> void:
	if _host == null:
		push_error("Router: cannot open Certificate (host not registered)")
		return
	await _navigate(true, func() -> void:
		_replace_all_now(&"dashboard")
		_push_now(&"certificate", {"module_id": module_id})
	)


func open_missions_screen() -> void:
	if _host == null:
		push_error("Router: cannot open Missions (host not registered)")
		return
	_push_now(&"missions")


func open_module_select_screen() -> void:
	if _host == null:
		push_error("Router: cannot open Module Select (host not registered)")
		return
	if current_screen_id() == &"dashboard":
		await push(&"stage_select", {"boot": true})
		return
	await _navigate(true, func() -> void:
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


const DESK_APPS: Array[StringName] = [&"lessons", &"stage_select", &"codex", &"store", &"progress", &"settings", &"profile"]


func push(screen_id: StringName, args: Dictionary = {}) -> void:
	if current_screen_id() == &"dashboard" and screen_id in DESK_APPS and _stack.back().has_method("frame_device"):
		await _travel_desk(screen_id, false, args)
		return
	# Start Lessons already has a module-specific opening in the player.
	var direct: bool = current_screen_id() == &"lessons" and (screen_id == &"pretest" or (screen_id == &"lesson_player" and args.get("module_opening", false)))
	await _navigate(not direct and not _is_overlay(screen_id), func() -> void: _push_now(screen_id, args))


func _travel_desk(route: StringName, reverse: bool, args: Dictionary = {}) -> void:
	if _busy or _host == null: return
	_busy = true
	var dashboard: BaseScreen = _stack[-2] if reverse else _stack.back()
	if not reverse:
		_push_now(route, args.merged({"desk": true}))
		if current_screen_id() != route:
			_busy = false
			return
		_stack.back().set_meta(&"from_desk", true)
	if not SettingsService.reduced_motion:
		var frame: Callable = Callable(dashboard, &"frame_device").bind(_stack.back())
		var duration: float = 1.64 if route in [&"lessons", &"codex", &"stage_select"] else 0.42
		await TransitionManager.travel_desk(frame, reverse, duration)
	if reverse:
		_pop_now()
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
	if current_screen_id() == &"pretest" and screen_id == &"lesson_player" and _stack.size() > 1 and _stack[-2] is LessonsScreen:
		# A cleared module can lead to another required check-in. Resolve that
		# before swapping, since pushes from on_enter cannot run while busy.
		var journey: LessonsScreen = _stack[-2] as LessonsScreen
		var target: StringName = journey.module_entry(str(args.get("module_id", "")))
		await _navigate(false, func() -> void: _replace_now(target, args))
		return
	# Next Chapter can stack more story scenes and perk screens above the phone.
	# Unwind those without resuming old chapters or creating a second selector.
	if screen_id == &"stage_select" and not _busy:
		for index: int in range(_stack.size() - 1, 0, -1):
			if _stack[index].screen_id not in [&"module_intro", &"survey_chapter", &"confrontation", &"upgrades"]:
				break
			if _stack[index - 1].screen_id == &"stage_select" and _stack[index].has_meta(&"phone_row"):
				# Keep the current scene visible for the reverse zoom. Screens
				# beneath it already received on_exit when covered.
				_stack.back().set_meta(&"phone_row", _stack[index].get_meta(&"phone_row"))
				while _stack.size() > index + 1:
					var covered: BaseScreen = _stack.pop_at(index)
					_host.remove_child(covered)
					covered.queue_free()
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
	if _stack.back().has_meta(&"from_desk") and _stack[-2].screen_id == &"dashboard":
		await _travel_desk(current_screen_id(), true)
		return
	if _stack[-2] is LessonsScreen and current_screen_id() in [&"pretest", &"lesson_player"]:
		await _navigate(false, _pop_now)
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
