extends SceneTree
const Perks: GDScript = preload("res://src/gameplay/decision/story_perks.gd")
const Chapter: GDScript = preload("res://src/gameplay/decision/survey_chapter.gd")
## A GDScript runtime error aborts _run() without quitting; the watchdog turns that into a failure.
const TIMEOUT_MSEC: int = 180000
var failures: int = 0
var chapter_screen: Control
var _started_msec: int = 0

func _initialize() -> void:
	_started_msec = Time.get_ticks_msec()
	_run.call_deferred()

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_msec > TIMEOUT_MSEC:
		failures += 1
		push_error("Verifier did not finish (aborted by a script error or stalled)")
		print("STORY_PERKS_CHECKS failures=" + str(failures))
		quit(1)
		return true
	if is_instance_valid(chapter_screen) and chapter_screen.is_node_ready():
		chapter_screen._backgrounded = false
		chapter_screen._apply_pause()
	return false

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func settle() -> void:
	for index: int in 12: await process_frame

func capture(label: String) -> void:
	if "--render" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/perks_" + label + ".png")

func evidence(snapshot: Dictionary) -> Dictionary:
	for entry: Dictionary in Chapter.MESSAGES:
		snapshot.read.append(entry.id)
		snapshot.sorted.append(entry.id)
	for key: String in ["flags", "domains", "captures"]: snapshot[key] = Chapter.suspicious_ids()
	snapshot.sealed = true
	snapshot.completed = true
	return snapshot

func _run() -> void:
	root.size = Vector2i(1280,720)
	var player: Node = root.get_node("PlayerManager")
	var auth: Node = root.get_node("AuthService")
	var settings: Node = root.get_node("SettingsService")
	var original: Dictionary = player.get_save_data()
	auth._signed_in = false
	player.reset_to_defaults()
	player.credits = 400
	player.lesson_progress = {"mod_01":1}
	player.apply_save_data(player.get_save_data())
	var research: String = JSON.stringify([player.mastery_matrix, player.learning_evidence])
	check(player.owned_perks == ["recap"], "Case Recap is free, loadout optional")
	check(player.purchase_perk("perspective", false) and player.credits == 300, "Permanent perk purchase charges once")
	check(not player.purchase_perk("perspective", false) and player.credits == 300, "Duplicate purchase cannot charge")
	check(not player.purchase_perk("fake", false), "Unknown perk rejected")
	check(player.purchase_perk("reference", false), "Cross-Reference can be unlocked")
	check(player.equip_perk("recap", false) and player.equip_perk("perspective", false), "Two perks equip")
	check(not player.equip_perk("reference", false), "Third slot rejected")
	var first: Dictionary = player.begin_survey_attempt(false, false)
	var run: Dictionary = first.perk_run
	check(Perks.status(run) == "unassisted", "Equipped but unused is unassisted")
	for context: String in ["short_check", "checkpoint", "research_test", "assessment", "debate_test", "", "unknown"]:
		check(not Perks.activate(run, "recap", context, "day", 0, []), "Denied outside story: " + context)
	check(run.uses.is_empty(), "Denied contexts produce no perk effect or usage")
	for perk_id: String in Perks.IDS:
		var policy_loadout: Array[String] = [perk_id]
		var policy_run: Dictionary = Perks.new_run("policy-check", policy_loadout, false)
		for context: String in ["short_check", "checkpoint", "research_test", "assessment", ""]:
			check(not Perks.activate(policy_run, perk_id, context, "capture", 12, ["survey", "urgent"]), "Every perk denied in assessment contexts: " + perk_id)
		check(not Perks.allowed(policy_run, perk_id, "story_chapter", "unknown", []), "Unknown phases deny perks")
		policy_run.completed = true
		check(not Perks.allowed(policy_run, perk_id, "story_chapter", "capture", ["survey", "urgent"]), "Completed attempts deny perks")
	check(Perks.activate(run, "recap", "story_chapter", "day", 1, []), "Recap activates in story")
	check(not Perks.activate(run, "recap", "story_chapter", "day", 1, []), "Once-per-chapter use enforced")
	player.save_story_attempt(first, false, false)
	player.equip_perk("recap", false)
	player.equip_perk("reference", false)
	var saved: Dictionary = player.get_save_data()
	player.apply_save_data(saved)
	var resumed: Dictionary = player.begin_survey_attempt(false, false)
	check(resumed.perk_run.id == run.id and resumed.perk_run.loadout == ["recap", "perspective"], "Resume uses frozen loadout, not newly equipped perks")
	check(resumed.perk_run.uses.recap == 1, "Uses survive serialization")
	check(not Perks.allowed(resumed.perk_run, "reference", "story_chapter", "capture", ["survey", "urgent"]), "Unequipped reference denied")
	var completed: Dictionary = evidence(resumed)
	var before: int = player.credits
	player.save_story_attempt(completed, false, false)
	var full_clear: int = Chapter.BASE_REWARD + Chapter.STAR_IDS.size() * Chapter.STAR_CREDITS
	check(full_clear == 175 and player.story_stars(Chapter.ID).size() == 3 and player.credits == before + full_clear, "First clear pays 100 plus three 25-credit stars (175)")
	check(int(player.chapter_progress[Chapter.ID].reward) == Chapter.BASE_REWARD, "Assisted clear records base reward without clean bonus")
	player.save_story_attempt(completed, false, false)
	player.save_chapter(completed, Chapter.ID, false)
	player.apply_save_data(JSON.parse_string(JSON.stringify(player.get_save_data())) as Dictionary)
	player.save_story_attempt(completed, false, false)
	check(player.credits == before + full_clear and player.story_stars(Chapter.ID).size() == 3, "Repeated saves and reload never re-award clear or stars")
	check(player.perk_attempts.size() == 1 and player.perk_attempts[0].assist_status == "assisted", "Attempt ledger records assistance")
	var original_clear: String = JSON.stringify(player.chapter_progress)
	var replay_state: Dictionary = player.begin_survey_attempt(true, false)
	check(replay_state.perk_run.id != run.id and replay_state.perk_run.replay, "Replay gets a distinct attempt")
	check(not Perks.allowed(replay_state.perk_run, "reference", "story_chapter", "capture", ["survey"]), "Compare requires two collected messages")
	check(Perks.activate(replay_state.perk_run, "reference", "story_chapter", "capture", 12, ["survey", "urgent"]), "Reference applies only after collection")
	player.save_story_attempt(replay_state, true, false)
	check(player.begin_survey_attempt(true, false).perk_run.uses.reference == 1, "Replay reload cannot refund assistance")
	player.save_story_attempt(evidence(replay_state), true, false)
	check(JSON.stringify(player.chapter_progress) == original_clear and player.credits == before + full_clear, "Replay never overwrites clear or awards coins")
	check(player.perk_attempts.size() == 2, "Replay remains in attempt ledger")
	check(Perks.status(Chapter.clean({}).perk_run) == "unknown", "Historical missing tracking is unknown")
	check(JSON.stringify([player.mastery_matrix, player.learning_evidence]) == research, "Perks never modify mastery or assessment evidence")
	var snapshot: Dictionary = player.get_save_data()
	for key: String in ["tech_ranks", "unlocked_towers", "has_stateful_inspection", "tower_level"]:
		check(not snapshot.has(key), "Purchases do not recreate retired progress " + key)
	player.apply_save_data({"credits":20})
	check(player.perk_loadout.is_empty() and player.owned_perks == ["recap"] and player.perk_attempts.is_empty(), "Old saves and account reset cannot inherit perks or attempts")
	check(not player.purchase_perk("perspective", false) and player.credits == 20, "Insufficient coins do not charge")
	player.chapter_progress[Chapter.ID] = {"phase":"day", "hint_used":true}
	player.begin_survey_attempt(false, false)
	player.apply_save_data(player.get_save_data())
	check(player.perk_attempts[0].assist_status == "assisted", "Legacy hint evidence survives ledger reload")
	player.apply_save_data({})
	player.lesson_progress = {"mod_01":1}
	var unused_start: Dictionary = player.begin_survey_attempt(false, false)
	check(not unused_start.is_empty(), "Chapter 1 is unlocked after a fresh save with lesson 1 cleared")
	var unused_before: int = player.credits
	var unused: Dictionary = evidence(unused_start)
	player.save_story_attempt(unused, false, false)
	check(int(player.chapter_progress[Chapter.ID].reward) == Chapter.BASE_REWARD and player.credits == unused_before + full_clear, "Unassisted clear pays the same 175 maximum; stars replace the clean bonus")
	check(player.perk_attempts[0].assist_status == "unassisted" and int(player.perk_attempts[0].coins_awarded) == full_clear, "Unassisted tracking and ledger coins are recorded")
	player.apply_save_data({})
	player.credits = 400
	player.lesson_progress = {"mod_01":1}
	var screen: Control = load("res://src/ui/screens/deploy/perk_screen.tscn").instantiate()
	root.add_child(screen)
	screen.on_enter({"test":true,"deploy":true})
	screen._toggle_goals()
	for dimensions: Vector2i in [Vector2i(1280,720), Vector2i(720,360), Vector2i(844,390)]:
		root.size = dimensions
		screen._selected = ""
		screen._refresh()
		await settle()
		await capture("collection_%d" % dimensions.x)
		check(screen._launch.get_global_rect().end.y <= screen.size.y, "Deploy fits viewport")
		screen._inspect("perspective")
		await settle()
		await capture("network_%d" % dimensions.x)
		check(screen._network.get_global_rect().end.x <= screen.size.x, "Perk network fits viewport")
	screen._action()
	screen._action()
	check("perspective" in player.owned_perks and "perspective" in player.perk_loadout and player.credits == 300,"Buy & equip spends exactly once")
	player.equip_perk("recap", false)
	var locked_attempt: Dictionary = player.begin_survey_attempt(false, false)
	check(Perks.activate(locked_attempt.perk_run,"recap","story_chapter","day",0,[]),"Use a tool before returning")
	player.save_story_attempt(locked_attempt,false,false)
	screen._refresh()
	check(not screen._checkpoint().is_empty() and screen._launch.text == "CONTINUE", "Resume screen offers CONTINUE")
	screen._inspect("reference")
	screen._action()
	check(screen._choosing and player.credits == 300, "Full loadout waits to charge")
	screen._slot_pressed("recap")
	check(player.credits == 300, "Used slot refuses replacement")
	screen._action()
	screen._slot_pressed("perspective")
	var resumed_lock: Dictionary = player.begin_survey_attempt(false, false)
	check(resumed_lock.perk_run.id == locked_attempt.perk_run.id and resumed_lock.perk_run.loadout == ["reference","recap"] and player.credits == 150, "Replaces only unused slot")
	check(resumed_lock.perk_run.uses.recap == 1, "Spent charge remains locked")
	player.chapter_progress.erase(Chapter.ID)
	screen.on_exit()
	screen.queue_free()
	await settle()
	root.size = Vector2i(1280,720)
	settings.text_speed = "instant"
	settings.reduced_motion = true
	chapter_screen = load("res://src/ui/screens/deploy/survey_chapter_screen.tscn").instantiate()
	root.add_child(chapter_screen)
	chapter_screen.on_enter({"test":true})
	chapter_screen._advance()
	chapter_screen._open_perks()
	check(chapter_screen._paused and chapter_screen._perk_panel.visible, "Perk modal pauses story")
	chapter_screen._use_perk("recap")
	check(chapter_screen.state.perk_run.uses.recap == 1, "Chapter recap records activation")
	check(not chapter_screen._recap_text().contains("survey gig"), "Recap does not reveal future beats")
	check(chapter_screen._recap_text().contains("late again") and not chapter_screen._recap_text().contains("Five days before"), "Recap keeps John's spoken line without attributing the anonymous caption to him")
	await settle()
	await capture("recap")
	chapter_screen._close_perks()
	chapter_screen.state = evidence(chapter_screen.state)
	chapter_screen.state.completed = false
	chapter_screen.state.sealed = false
	chapter_screen.state.phase = "highlight"
	chapter_screen._render()
	chapter_screen._open_perks()
	chapter_screen._use_perk("perspective")
	check(chapter_screen.state.perk_run.uses.perspective == 1, "Contextual hint activates without auto-solving evidence")
	await settle()
	await capture("hint")
	chapter_screen._close_perks()
	var reference_loadout: Array[String] = ["reference"]
	chapter_screen.state.perk_run = Perks.new_run("reference-ui", reference_loadout, true)
	chapter_screen.replay = true
	chapter_screen.state.phase = "capture"
	chapter_screen.state.captures = ["survey", "urgent"]
	chapter_screen._render()
	chapter_screen._open_perks()
	chapter_screen._use_perk("reference")
	check(chapter_screen.state.perk_run.uses.reference == 1, "Reference UI records use")
	var pickers: Array[Node] = chapter_screen._perk_body.find_children("*", "OptionButton", true, false)
	check(pickers.size() == 2, "Reference displays two comparison selectors")
	for picker: OptionButton in pickers:
		check(picker.item_count == 2, "Reference selectors contain captured messages only")
	root.size = Vector2i(844,390)
	await settle()
	await capture("reference_844")
	check(chapter_screen._perk_panel.get_global_rect().end.x <= root.get_visible_rect().end.x + 2, "Reference modal fits mobile width")
	var uses_before: int = chapter_screen.state.perk_run.uses.reference
	chapter_screen._owner = "different-account"
	chapter_screen._use_perk("reference")
	check(chapter_screen.state.perk_run.uses.reference == uses_before, "Account changes prevent stale modal activation")
	chapter_screen._owner = auth.participant_code()
	chapter_screen._close_perks()
	chapter_screen.on_exit()
	chapter_screen.queue_free()
	await settle()
	await verify_all_modules(player)
	player.apply_save_data(original)
	print("STORY_PERKS_CHECKS failures=" + str(failures))
	quit(1 if failures else 0)

func verify_all_modules(player: Node) -> void:
	player.reset_to_defaults()
	player.credits = 500
	var before: String = JSON.stringify([player.mastery_matrix,player.learning_evidence,player.lesson_post_quiz_scores,player.pretest_baselines,player.learning_events])
	for id: String in ["shield","perspective","reference"]:
		check(player.purchase_perk(id,false),"Unlock "+id)
	for module: int in range(1,6):
		for number: int in range(1,5):
			var key: String = "mod_%02d_ch_%02d" % [module,number]
			var chapter: GDScript = player.story_definition(key)
			for phase: String in chapter.TASKS:
				var kit: Array[String] = ["perspective","recap"]
				var run: Dictionary = Perks.new_run(key,kit,false,true,key)
				check(Perks.activate(run,"perspective","story_chapter",phase,1,[]),"Focus in "+key+" "+phase)
				check(not Perks.activate(run,"perspective","story_chapter",phase,1,[]),"Once per attempt")
				check(Perks.focus_for(key,phase).size()==2,"Focus details exist")
			var scene: Control = load("res://src/ui/screens/deploy/survey_chapter_screen.tscn").instantiate()
			root.add_child(scene)
			var work: Dictionary = chapter.fresh()
			if module==1:
				for message: Dictionary in chapter.MESSAGES: work.read.append(message.id)
			else:
				var reads: Array = [["parcel","wallet","identity","recovery"],["call","public","call","callback"],["appointment","sources","exception","office"],["gift","desk","endorsement","connections"]]
				work.read = [reads[module-2][number-1]]
				if work.has("call_ended"):
					work.call_started = true
					work.call_ended = true
					if work.has("alert_read"): work.alert_read = true
			var kit: Array[String] = ["recap","perspective"]
			if key == "mod_01_ch_02":
				kit = ["reference","perspective"]
				work.read = ["real","fake"]
			work.phase = chapter.TASKS.keys()[0]
			work.beat = chapter.STORY.size()-1
			work.perk_run = Perks.new_run("story-"+key,kit,false,true,key)
			player.chapter_progress[key] = work
			scene.on_enter({"test":true,"chapter_id":key})
			scene._backgrounded = false
			scene._revealing = false
			if is_instance_valid(scene._phone.guide): scene._phone._close_guide()
			for tool: String in kit:
				scene._open_perks()
				scene._use_perk(tool)
				check(scene.state.perk_run.uses.get(tool)==1,"Actual use "+key+" "+tool)
				scene._close_perks()
			scene.on_exit()
			scene.queue_free()
			await process_frame
		var id: String = "mod_%02d_ch_05" % module
		var hearing: GDScript = player.story_definition(id)
		var draft: Dictionary = hearing.fresh()
		var combat: Array[String] = ["shield","reference"]
		draft.perk_run = Perks.new_run("shield-"+id,combat,false,true,id)
		draft.phase = "debate"
		draft.briefed = true
		draft.theory_done = true
		draft.credibility = 10
		player.chapter_progress[id] = draft
		var prior: Dictionary = player.get_save_data().duplicate(true)
		if module <= 2:
			var prep: Control = load("res://src/ui/screens/deploy/perk_screen.tscn").instantiate()
			root.add_child(prep)
			prep.on_enter({"test":true,"chapter_id":id})
			for width: int in [720,1280]:
				root.size = Vector2i(width,360 if width==720 else 720)
				await settle()
				await capture("shield_%d_%d" % [module,width])
				check(prep._slots.get_global_rect().end.y <= prep.size.y,"Slots fit")
			prep.on_exit()
			prep.queue_free()
			await process_frame
		var screen: Control = load("res://src/ui/screens/deploy/confrontation_screen.tscn").instantiate()
		root.add_child(screen)
		screen.on_enter({"test":true,"chapter_id":id})
		screen._backgrounded = false
		screen._voice = 3
		var round_data: Dictionary = hearing.ROUNDS[0]
		var wrong: String = str(round_data.options[0] if round_data.options[0] != round_data.correct else round_data.options[1])
		screen._resolve_fire(wrong,round_data.weak)
		check(screen.state.credibility == 10 and screen.state.mistakes == 1 and screen.state.round_errors[0]==1,"Shield blocks damage but preserves miss in "+id)
		check(screen.state.perk_run.uses.get("shield",0)==1 and not player.change_story_slot(id,false,"shield","",false),"Shield stays used in "+id)
		check(not player.StoryPerks.allowed(screen.state.perk_run,"shield","story_chapter","debate",[]),"No charge on retry")
		check(player.StoryPerks.allowed(screen.state.perk_run,"reference","story_chapter","debate",screen.state.captures),"Compare available in "+id)
		var offline: Dictionary = player.get_save_data().duplicate(true)
		player._merge_perk_progress(prior,offline)
		var reconciled: Dictionary = prior.chapter_progress[id]
		check(reconciled.round_errors[0] == 1 and reconciled.perk_run.uses.get("shield") == 1 and reconciled.credibility == 10,"Offline miss and shield survive reconnect "+id)
		check(reconciled.perk_run.events.size()==1,"No duplicate shield event")
		var safe: Dictionary = hearing.clean(JSON.parse_string(JSON.stringify(screen.state)))
		if module == 1:
			safe.solved = [0,1,2,3]
			safe.completed = true
			safe.sealed = true
			safe.comic_checked = true
			safe.aftermath_done = true
			check("evidence" in player.StoryRewards.earned(id,safe),"Shield keeps star through JSON reload")
			var proof: Dictionary = player.StoryRewards.proof(safe)
			check("evidence" in player.StoryRewards.earned(id,proof),"Proof still matches after projection")
			var file: FileAccess = FileAccess.open("res://.godot/perks_shield_sample.json", FileAccess.WRITE)
			file.store_string(JSON.stringify(proof))
			file.close()
			proof.perk_run.events[0].beat = "2"
			check("evidence" not in player.StoryRewards.earned(id,proof),"Mismatched event cannot earn star")
		screen._close_overlay()
		screen._voice = 3
		screen._resolve_fire(wrong,round_data.weak)
		check(screen.state.credibility == 0 and screen.state.mistakes == 2,"Second miss costs credibility in "+id)
		if module == 1: check("evidence" in screen.state.star_blocked,"Second miss blocks evidence star")
		screen.on_exit()
		screen.queue_free()
		await process_frame
	check(JSON.stringify([player.mastery_matrix,player.learning_evidence,player.lesson_post_quiz_scores,player.pretest_baselines,player.learning_events]) == before,"Story assists leave BKT, evidence, tests and queue unchanged")
