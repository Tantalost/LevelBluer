extends SceneTree
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func stack_ids(router: Node) -> Array:
	var ids := []
	for screen in router._stack:
		ids.append(screen.screen_id)
	return ids

func back(router: Node) -> void:
	router.request_back()
	while router._busy:
		await process_frame
	await process_frame

func _run() -> void:
	var player := root.get_node("PlayerManager")
	var auth := root.get_node("AuthService")
	var before := str([player.credits, player.cleared_stages, player.lesson_progress, player.locked_stages, auth._mastery])
	var router: Node = load("res://src/tools/intel_navigation_test_router.gd").new()
	root.add_child(router)
	var host := Control.new()
	root.add_child(host)
	router.register_host(host)
	check(not router.SCREENS.has(&"intel_hub"), "Retired Intel Hub has no registered route")
	await router.replace_all(&"dashboard")
	await router.push(&"progress")
	await router.open_lessons()
	check(stack_ids(router) == [&"dashboard", &"lessons"], "Progress -> Lessons has Dashboard as its only parent")
	await back(router)
	check(stack_ids(router) == [&"dashboard"], "Lessons Back returns directly to Dashboard")
	await router.push(&"stage_select")
	var phone: BaseScreen = router._stack.back()
	var row: Button = Button.new()
	phone.add_child(row)
	for route: StringName in [&"module_intro", &"survey_chapter", &"confrontation"]:
		await router.open_phone_message(route, {}, row)
		if route == &"survey_chapter":
			await router.push(&"upgrades")
			await router.push(&"confrontation")
		await router.replace(&"stage_select", {"module_index":0, "chapters":true})
		check(stack_ids(router) == [&"dashboard", &"stage_select"] and router._stack.back() == phone, "Story exit reuses the original phone")
	await back(router)
	await router.open_lessons()
	check(stack_ids(router) == [&"dashboard", &"lessons"], "Lessons shortcut has no hidden Intel parent")
	await router.push(&"lesson_player", {"module_id": "mod_01"})
	await back(router)
	check(router.current_screen_id() == &"lessons", "Lesson workspace still returns to lesson module selection")
	await back(router)
	check(router.current_screen_id() == &"dashboard", "Lesson selection then returns to Dashboard")
	await router.open_codex("phishing")
	check(stack_ids(router) == [&"dashboard", &"codex"], "Codex shortcut also omits retired hub")
	await back(router)
	check(router.current_screen_id() == &"dashboard", "Codex Back returns to Dashboard")
	await router.open_certificate_screen()
	check(stack_ids(router) == [&"dashboard", &"certificate"], "Certificate has no retired hub parent")
	await router.open_dashboard()
	check(stack_ids(router) == [&"dashboard"], "Certificate return/retreat destination is Dashboard")
	# Header Back and Android Back share request_back; exercise the notification path.
	await router.push(&"lessons")
	router._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	while router._busy:
		await process_frame
	check(router.current_screen_id() == &"dashboard", "Android Back returns from Lessons to Dashboard")
	check(before == str([player.credits, player.cleared_stages, player.lesson_progress, player.locked_stages, auth._mastery]), "Navigation does not change progress, rewards, locks or mastery")
	host.queue_free()
	router.queue_free()
	await process_frame
	print("INTEL_NAVIGATION_CHECKS failures=" + str(failures))
	quit(0 if failures == 0 else 1)
