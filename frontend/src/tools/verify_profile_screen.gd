extends SceneTree
## Only in-memory fixtures; no server calls, rewards, purchases or saves.
var failures := 0
var auth: Node
var player: Node
var screen: Control

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func settle() -> void:
	for i in 10:
		await process_frame

func capture(label: String) -> void:
	if "--render" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/profile_" + label + ".png")

func fresh() -> void:
	auth._token = ""
	auth._signed_in = false
	auth._display_name = "COMMANDER_X"
	auth._points = 0
	auth._mastery = {}
	auth._completed_module_ids = []
	auth._pre_test_completed = false
	auth._bkt_queue.clear()
	player.cleared_stages = {}
	player.chapter_progress = {}
	player.lesson_post_quiz_scores = {}
	player.practice_responses = {}
	player.pretest_baselines = {}
	player.learning_evidence = {}
	player.lesson_progress = {}
	player.completed_lessons.clear()
	player.lesson_completions.clear()
	player.locked_stages = {}
	player.mastery_matrix = {"phishing": 0.1}
	player.credits = 229

func fingerprint() -> String:
	return JSON.stringify([auth._mastery, auth._points, auth._completed_module_ids, player.cleared_stages,
		player.lesson_progress, player.completed_lessons, player.credits, player.mastery_matrix])

func _run() -> void:
	auth = root.get_node("AuthService")
	player = root.get_node("PlayerManager")
	fresh()
	screen = load("res://src/ui/screens/profile/profile_screen.tscn").instantiate()
	root.add_child(screen)
	screen.on_enter({})
	await settle()
	var before := fingerprint()
	await verify_avatars()
	await verify_card()
	screen._select_tab(1)
	await settle()
	check(screen.get_node("CRTOverlay").visible, "Permanent CRT shell")
	check(screen._dossier.next.route == &"lessons", "Fresh account points to lessons, not locked gameplay")
	check(screen._dossier.strongest.is_empty(), "Default BKT prior is not shown as assessed")
	check(screen._dossier.milestones.all(func(m: Dictionary) -> bool: return not m.earned), "Fresh milestones unearned")
	check(not screen._details_open, "Personal details collapsed by default")
	await capture("fresh")
	await tap(screen._customize)
	check(screen._details_open, "Personal details expandable")
	check(not screen.can_go_back() and not screen._details_open,"Back closes record")
	check(fingerprint() == before, "Inspecting profile is read only")
	auth._completed_module_ids = ["mod_01"]
	player.lesson_progress = {"mod_01": 2}
	screen._refresh()
	check(screen._dossier.next.title == "CONTINUE THE STORY", "First completed lesson unlocks the story recommendation")
	check(root.get_node("Router").SCREENS.has(screen._dossier.next.route), "Suggested lesson route exists")
	auth._points = 1250
	auth._mastery = {"Phishing": 0.85, "Smishing": 0.35, "Vishing": 0.6}
	auth._completed_module_ids = ["mod_01"]
	player.lesson_progress = {"mod_01": 6, "mod_02": 2}
	player.completed_lessons.assign(["mod_01"])
	player.cleared_stages = {"mod_01:1": true, "mod_01:3": true}
	player.chapter_progress = {"mod_01_ch_01":{"completed":true}, "mod_01_ch_03":{"completed":true}}
	player.max_stage_cleared_by_module = {"mod_01": 3}
	screen.on_resume()
	await settle()
	check(screen._dossier.next.route == &"stage_select", "Available stage gives Deploy shortcut")
	check(screen._dossier.strongest.name == "Phishing", "Highest assessed mastery")
	check(screen._dossier.practice.name == "Smishing", "Practice focus uses lowest assessed topic")
	check(root.get_node("Router").SCREENS.has(screen._dossier.next.route), "Suggested deployment route exists")
	check(screen._snapshot.chapter_done == 2 and screen._snapshot.lesson_done == 8, "Exact completion totals")
	check(screen._dossier.milestones[0].earned and screen._dossier.milestones[1].earned, "Recorded milestones earned")
	for dimensions: Vector2i in [Vector2i(1280,720), Vector2i(720,360), Vector2i(844,390)]:
		root.size = dimensions
		await settle()
		check(screen._badges.size() == 4,"All milestone buttons present")
		for i: int in 4:
			await tap(screen._badges[i])
			check(screen._milestone == i and screen._badge_description.text == screen._dossier.milestones[i].description,"Milestone detail")
		check(root.get_visible_rect().encloses(screen._badge_description.get_global_rect()),"Milestones fit without scrolling")
		for child: Label in screen._briefing.find_children("*","Label",true,false):
			check(child.get_line_count() == 1 or child.size.x > 100,"Stats fields have room for text")
		await capture("stats_%d" % dimensions.x)
	root.size = Vector2i(1280,720)
	await settle()
	await capture("overview")
	auth._signed_in = true
	auth._participant_code = "profile-fixture"
	auth._bkt_queue.assign([{"participant_code": "profile-fixture", "skill_id": "smishing"}])
	player.mastery_matrix["smishing"] = 0.42
	screen._refresh()
	check(screen._dossier.practice.pending and is_equal_approx(float(screen._dossier.practice.value), 0.42), "Pending owned assessment uses local estimate and sync label")
	auth._bkt_queue.clear()
	screen._select_tab(2)
	await verify_pvp_standing()
	screen._select_tab(1)
	await settle()
	await capture("stats")
	auth._signed_in = false
	screen._refresh()
	(screen._briefing.get_parent() as ScrollContainer).scroll_vertical = 10000
	await settle()
	await capture("milestones")
	(screen._briefing.get_parent() as ScrollContainer).scroll_vertical = 0
	for dimensions in [Vector2i(960, 600), Vector2i(844, 390)]:
		root.size = dimensions
		await settle()
		if dimensions.x == 844:
			for child in screen.get_children():
				if child is SafeAreaContainer:
					var units := 1.0 / root.get_final_transform().get_scale().x
					child.add_theme_constant_override("margin_left", 24 + ceili(32 * units))
					child.add_theme_constant_override("margin_right", 24 + ceili(24 * units))
					child.add_theme_constant_override("margin_bottom", 24 + ceili(12 * units))
			await settle()
		check(screen._body.get_global_rect().end.x <= root.get_visible_rect().end.x, "No horizontal viewport overflow")
		for action in screen._actions:
			check(action.size.y * root.get_final_transform().get_scale().y >= 47.9, "48px physical touch targets")
		await capture("%dx%d" % [dimensions.x, dimensions.y])
	auth._display_name = "COMMANDER WITH A VERY LONG DISPLAY NAME"
	auth._full_name = "A long full name for the personal account record"
	auth._email = "a.long.account.name@example.invalid"
	auth._section = "A very long section identifier for testing"
	screen._refresh()
	screen._toggle_details()
	await settle()
	await capture("long_identity")
	check(screen._body.get_global_rect().end.x <= root.get_visible_rect().end.x, "Long identity does not overflow horizontally")
	auth._points = 9000
	for module in screen._snapshot.modules:
		player.lesson_progress[module.id] = module.total
	for id in range(1, 11):
		player.cleared_stages[player.stage_progress_key("mod_01", id)] = true
	for id: int in range(1, 6):
		for module_num: int in range(1,6): player.chapter_progress["mod_%02d_ch_%02d" % [module_num,id]] = {"completed":true}
		player.lesson_post_quiz_scores["mod_%02d" % id] = 20
	screen._refresh()
	check(screen._snapshot.max_rank, "Commander max rank state")
	check(screen._dossier.milestones.all(func(m: Dictionary) -> bool: return m.earned), "All milestones earned on full completion")
	check(screen._dossier.next.route == &"codex", "Completed player with low mastery gets review suggestion")
	player.mastery_matrix = {"phishing":0.90,"smishing":0.80}
	auth._mastery = {"Phishing": 0.9, "Smishing": 0.8, "Vishing":0.85, "Pretexting":0.83, "Baiting":0.88}
	screen._refresh()
	check(screen._dossier.next.route == &"progress", "Full completion routes to Progress " + str(screen._dossier.next))
	fresh()
	screen._session_changed(false)
	await settle()
	check(not screen._details_open and screen._dossier.strongest.is_empty(), "Account change clears previous identity detail and mastery")
	for action in screen._actions:
		check(action.pressed.get_connections().size() > 0, "Visible shortcuts have handlers")
	before = fingerprint()
	screen.on_exit()
	check(not screen.visible, "Exit hides profile")
	screen.on_resume()
	check(screen.visible, "Resume shows profile")
	check(fingerprint() == before, "Resume does not change progression")
	screen.queue_free()
	await settle()
	print("PROFILE_CHECKS failures=" + str(failures))
	quit(0 if failures == 0 else 1)

func card_lines(card_name: String) -> PackedStringArray:
	var lines := PackedStringArray()
	var card: Node = screen._identity.find_child(card_name, true, false)
	if card == null:
		return lines
	for child: Node in card.get_children():
		if child is Label:
			lines.append((child as Label).text)
	return lines

func identity_text() -> String:
	var lines := PackedStringArray()
	for label: Node in screen._identity.find_children("*", "Label", true, false):
		lines.append((label as Label).text)
	return "\n".join(lines)

func pvp_bar() -> ProgressBar:
	return screen._identity.find_child("PvpProgress", true, false) as ProgressBar

func campaign_intact() -> bool:
	return screen._snapshot.rank == auth.rank_title() and screen._snapshot.points == auth.points() and not identity_text().contains("RANK POINTS")

func tally() -> Array[String]:
	var values: Array[String] = []
	for key: String in ["Wins","Losses","Draws"]:
		values.append(screen._briefing.find_child(key,true,false).text)
	return values

func verify_pvp_standing() -> void:
	var silver := {"points": 1048, "rank": "Silver", "current_threshold": 900, "next_rank": "Gold", "next_threshold": 1200, "points_to_next_rank": 152, "rated_matches": 10, "wins": 7, "losses": 3, "draws": 0}
	var campaign_rank: String = str(screen._snapshot.rank)
	auth._pvp_standing = {}
	auth._pvp_standing_account = ""
	screen._pvp_loading = true
	screen._refresh()
	check(card_lines("PvpStanding").has("LOADING..."), "Loading state before the first answer")
	screen._pvp_loading = false
	screen._refresh()
	check(card_lines("PvpStanding").has("STANDING UNAVAILABLE"), "No successful fetch shows unavailable, not a guess")
	check(pvp_bar() == null, "No progress bar without server data")
	check(campaign_intact(), "Campaign rank card unchanged while PvP is unavailable")
	check(tally() == ["--","--","--"],"Empty standings do not show losses")
	await settle()
	await capture("unavailable")
	auth._pvp_standing_account = "profile-fixture"
	auth._pvp_standing = {"rated_matches":2,"wins":1,"losses":1,"draws":0,"points":400,"rank":"hidden"}
	screen._refresh()
	await settle()
	check(screen._identity.find_child("PvpCalibration",true,false).count == 2 and not identity_text().contains("HIDDEN"), "Rank stays private during placement")
	await capture("placements")
	player.pvp_tokens = 9876
	auth._pvp_standing = silver
	auth._pvp_standing_account = "profile-fixture"
	screen._refresh()
	check(card_lines("PvpStanding") == PackedStringArray(["SILVER", "1,048 PVP POINTS", "152 POINTS TO GOLD"]) and tally() == ["7","3","0"], "Silver standing copy")
	check(pvp_bar() != null and is_equal_approx(pvp_bar().value, 148) and is_equal_approx(pvp_bar().max_value, 300), "Bar spans the server's current_threshold..next_threshold")
	check(str(screen._snapshot.rank) == campaign_rank and campaign_intact(), "Campaign RECRUIT rank and RANK POINTS stay unchanged next to PvP")
	check(not identity_text().contains("SILVER RANK POINTS") and identity_text().count("SILVER") == 1, "Silver never replaces the campaign rank")
	screen._pvp_loading = true
	screen._refresh()
	check(card_lines("PvpStanding")[0] == "SILVER", "A refresh in flight keeps showing this account's last standing")
	screen._pvp_loading = false
	await verify_pvp_layout()
	auth._pvp_standing = {"points": 2846, "rank": "Grandmaster", "current_threshold": 2700, "next_rank": null, "next_threshold": null, "points_to_next_rank": null, "rated_matches": 42, "wins": 30, "losses": 12, "draws": 0}
	screen._refresh()
	check(card_lines("PvpStanding") == PackedStringArray(["GRANDMASTER", "2,846 PVP POINTS", "MAX RANK"]) and tally() == ["30","12","0"], "Grandmaster standing copy")
	check(pvp_bar() == null, "Max rank has no progress bar")
	await capture("pvp_grandmaster")
	auth._pvp_standing = {"points": 5, "rank": "Diamond", "current_threshold": 2100, "next_rank": "Grandmaster", "next_threshold": 2700, "points_to_next_rank": 1234567, "rated_matches": 5, "wins": 2, "losses": 1, "draws": 2}
	screen._refresh()
	check(card_lines("PvpStanding") == PackedStringArray(["DIAMOND", "5 PVP POINTS", "1,234,567 POINTS TO GRANDMASTER"]) and tally() == ["2","1","2"], "Server values are shown verbatim, never recalculated locally")
	check(pvp_bar() != null and is_equal_approx(pvp_bar().value, 0), "Inconsistent payload only clamps the visual bar")
	var profile_source: String = FileAccess.get_file_as_string("res://src/ui/screens/profile/profile_screen.gd")
	for local_rule: String in ["Bronze", "Platinum", "\"Gold\"", "\"Silver\"", "900", "1200", "1600", "2100", "2700"]:
		check(not profile_source.contains(local_rule), "Profile has no local PvP rank rule: " + local_rule)
	auth._participant_code = "another-account"
	screen._session_changed(true)
	await settle()
	screen._select_tab(2)
	await settle()
	check(card_lines("PvpStanding").has("STANDING UNAVAILABLE"), "Another account never sees the previous standing")
	auth._participant_code = "profile-fixture"
	screen._session_changed(true)
	await settle()
	screen._select_tab(2)
	await settle()
	check(card_lines("PvpStanding")[0] == "SILVER" or card_lines("PvpStanding")[0] == "DIAMOND", "Standing is keyed to its own account")
	# sign_out() deletes the real session file, so its reset and the no-persistence rule are checked in source.
	var source: String = FileAccess.get_file_as_string("res://src/autoload/auth_service.gd")
	var sign_out_body: String = source.get_slice("func sign_out()", 1).get_slice("\nfunc ", 0)
	check(sign_out_body.contains("_pvp_standing = {}") and sign_out_body.contains("_pvp_standing_account = \"\""), "Sign out clears the in-memory standing")
	check(source.count("_pvp_standing") == source.get_slice("func _persist(", 0).count("_pvp_standing"), "PvP standing is never persisted")
	auth._pvp_standing = {}
	auth._pvp_standing_account = ""
	auth._participant_code = "profile-fixture"

func verify_pvp_layout() -> void:
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(720, 360)]:
		root.size = dimensions
		await settle()
		var scroll: Control = screen._identity
		var card := screen._identity.find_child("PvpStandingCard", true, false) as Control
		var tag: String = " at %dx%d" % [dimensions.x, dimensions.y]
		check(card != null and screen._tab == 2,"PVP has its own tab"+tag)
		if card == null: continue
		check(card.get_global_rect().position.x >= scroll.get_global_rect().position.x - 0.5 and card.get_global_rect().end.x <= scroll.get_global_rect().end.x + 0.5, "PvP card fits the column width" + tag)
		check(screen._body.get_global_rect().end.x <= root.get_visible_rect().end.x, "No horizontal viewport overflow" + tag)
		for label: Label in card.find_children("*", "Label", true, false):
			check(label.get_rect().end.x <= label.get_parent_control().size.x + 0.5 and label.get_minimum_size().y <= label.size.y + 0.5, "Label not clipped: %s%s" % [label.text, tag])
		var rank := card.find_child("PvpRank", true, false) as Label
		check(rank != null and rank.get_theme_font_size("font_size") > screen._font, "PvP rank is visually prominent" + tag)
		await settle()
		check(scroll.get_global_rect().encloses(card.get_global_rect()), "Rank fits the PvP card" + tag)
		for child: Label in screen._briefing.find_children("*","Label",true,false):
			check(child.get_line_count() == 1 and root.get_visible_rect().encloses(child.get_global_rect()),"PVP values fit "+child.text)
		await capture("pvp_%dx%d" % [dimensions.x, dimensions.y])
		check(root.get_visible_rect().encloses(screen._briefing.get_child(-1).get_global_rect()),"PVP actions fit")
	root.size = Vector2i(1280, 720)
	await settle()

func tap(control: Control) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	await settle()

func verify_avatars() -> void:
	var portraits: GDScript = load("res://src/ui/screens/profile/avatar_portrait.gd")
	var assets: Node = root.get_node("AssetManager")
	var versions: Dictionary = {"byte_bot": "1791177053", "cyber_cat": "1791177071", "commander": "1791177054", "operative": "1791177072", "neon_fox": "1791177084", "circuit_owl": "1791177053", "glitch_ghost": "1791177069", "pixel_bunny": "1791177053", "cyber_axolotl": "1791177067", "masked_raccoon": "1791177068"}
	var remote_count: int = 0
	for asset: Dictionary in assets._ui_catalog():
		var asset_id: String = str(asset.asset_id)
		if not asset_id.begins_with("ui_avatar_"):
			continue
		var avatar_file: String = asset_id.trim_prefix("ui_avatar_")
		remote_count += 1
		check(str(asset.cloudinary_url) == "https://res.cloudinary.com/nfd5bhkz/image/upload/v%s/%s_v1.png" % [str(versions.get(avatar_file, "")), avatar_file], "Exact supplied avatar URL: " + avatar_file)
	check(remote_count == 10, "All ten avatars registered for cached downloads")
	var probe_script: GDScript = GDScript.new()
	probe_script.source_code = "extends \"res://src/autoload/player_manager.gd\"\nvar writes: int = 0\nfunc _save_progress() -> void:\n\twrites += 1\n"
	check(probe_script.reload() == OK, "Avatar persistence probe compiles")
	var probe: Node = probe_script.new()
	var free_count: int = 0
	var paid_count: int = 0
	for avatar: Dictionary in portraits.ENTRIES:
		check(assets.is_essential_asset("ui_avatar_" + str(avatar.file)), "Avatar can load offline: " + str(avatar.id))
		if int(avatar.price) == 0:
			free_count += 1
			check(probe.can_use_avatar(str(avatar.id)), "Free avatar requires no purchase")
		else:
			paid_count += 1
			check(not probe.select_avatar(str(avatar.id)), "Unowned avatar cannot equip")
			check(int(probe.store_item(str(avatar.id)).price) == int(avatar.price), "Picker and store share price")
	check(free_count == 2 and paid_count == 8, "Exactly two free and eight paid portraits")
	check(not probe.select_avatar("not_real"), "Unknown IDs rejected")
	var original: Dictionary = probe.profile_card.duplicate()
	check(not probe.select_card_option("identity","untrusted"),"Unknown identity rejected")
	check(probe.select_card_option("border","orbit") and probe.select_card_option("identity","opening_v2_mika") and probe.select_card_option("phrase","code"),"Edit each slot")
	var sample: Dictionary = probe.get_save_data()
	probe.apply_save_data(JSON.parse_string(JSON.stringify(sample)))
	check(probe.profile_card.border=="orbit" and probe.profile_card.identity=="opening_v2_mika" and probe.profile_card.phrase=="code","Card survives reload")
	probe.apply_save_data({})
	check(probe.profile_card == original,"Legacy/default account")
	probe.writes=0
	probe.credits = 9000
	probe.pvp_tokens = 0
	check(not probe.purchase_store_item("p1"), "Solo credits cannot buy an avatar")
	check(probe.select_avatar("cyber_cat") and probe.writes == 1, "Free selection persists once")
	probe.pvp_tokens = 800
	check(probe.purchase_store_item("p1") and probe.pvp_tokens == 0, "PvP purchase unlocks legacy Commander ID")
	check(probe.current_avatar_id() == "cyber_cat", "Purchase does not auto-equip")
	check(probe.select_avatar("p1"), "Purchased avatar can equip")
	var saved: Dictionary = probe.get_save_data()
	probe.apply_save_data(saved)
	check(probe.current_avatar_id() == "p1", "Selection and ownership survive reload")
	saved["selected_avatar_id"] = "p8"
	probe.apply_save_data(saved)
	check(probe.current_avatar_id() == "byte_bot", "Unowned saved selection falls back to free avatar")
	saved.erase("selected_avatar_id")
	probe.apply_save_data(saved)
	check(probe.can_use_avatar("p1") and probe.current_avatar_id() == "byte_bot", "Legacy purchase survives avatar migration")
	probe.apply_save_data({})
	check(not probe.can_use_avatar("p1"), "Missing ownership cannot leak across account loads")
	probe.free()
	var original_id: String = player.selected_avatar_id
	var original_items: Array = player.purchased_items.duplicate()
	player.selected_avatar_id = "byte_bot"
	player.purchased_items.clear()
	player.avatar_changed.emit()
	var legacy: TextureRect = TextureRect.new()
	root.add_child(legacy)
	root.get_node("AssetManager").bind_texture(legacy, "ui_pfp")
	check(legacy.get("displayed_id") == "byte_bot", "Legacy header binding uses uniform avatar")
	var preview: TextureRect = portraits.new()
	preview.call("show_avatar", "byte_bot")
	root.add_child(preview)
	var original_texture: Texture2D = assets.get_texture("ui_avatar_byte_bot")
	assets._textures["ui_avatar_byte_bot"] = null
	assets.sync_finished.emit(false)
	check(legacy.texture == null and preview.texture == null and preview.material == null, "Empty cache uses native avatar placeholder without a missing resource")
	check(player.current_avatar_id() == "byte_bot", "Missing art preserves selected avatar")
	var fixture_image: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	fixture_image.fill(Color.CYAN)
	var downloaded_texture: ImageTexture = ImageTexture.create_from_image(fixture_image)
	assets._textures["ui_avatar_byte_bot"] = downloaded_texture
	assets.sync_finished.emit(false)
	check(legacy.texture == downloaded_texture and preview.texture == downloaded_texture, "Partial asset sync refreshes headers and picker/store-style previews")
	check(player.current_avatar_id() == "byte_bot", "Asset refresh never changes equipped ID")
	assets._textures["ui_avatar_byte_bot"] = original_texture
	assets.sync_finished.emit(true)
	preview.free()
	assets.sync_finished.emit(false)
	var picker: Control = screen._avatar_picker
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(844, 390)]:
		root.size = dimensions
		await settle()

		await settle()
		await tap(screen._avatar_button)
		check(picker.visible and picker._buttons.size() == 10, "Native profile-picture tap opens ten options")
		for button: Button in picker._buttons:
			check(root.get_visible_rect().encloses(button.get_global_rect()), "Landscape avatar cell fits")
		check(root.get_visible_rect().encloses(picker._action.get_global_rect()), "Landscape confirm fits")
		await capture("avatars_%dx%d" % [dimensions.x, dimensions.y])
		await tap(picker._buttons[1])
		check(picker.selected_id == "cyber_cat" and player.current_avatar_id() == "byte_bot", "Preview alone never equips")
		await tap(picker._cancel)
		check(not picker.visible and player.current_avatar_id() == "byte_bot", "Cancel preserves equipped avatar")
		await tap(screen._avatar_button)
		await tap(picker._buttons[2])
		check(picker._action.text == "VIEW IN STORE" and picker._state.text.contains("800 PVP TOKENS"), "Locked preview shows store price")
		await capture("avatars_locked_%dx%d" % [dimensions.x, dimensions.y])
		check(not screen.can_go_back() and not picker.visible, "Back dismisses chooser before leaving profile")
	# Existing selected avatar can be confirmed without a save; mutation is tested above on the off-tree probe.
	picker.present()
	await tap(picker._action)
	check(not picker.visible, "Confirm current selection closes modal")
	var store_requests: Array[String] = []
	picker.store_requested.disconnect(screen._avatar_store)
	var capture_store: Callable = func(id: String) -> void: store_requests.append(id)
	picker.store_requested.connect(capture_store)
	picker.present()
	await tap(picker._buttons[9])
	await tap(picker._action)
	check(store_requests == ["p8"] and player.current_avatar_id() == "byte_bot", "View in Store requests exact locked item without equipping")
	picker.dismiss()
	picker.store_requested.disconnect(capture_store)
	picker.store_requested.connect(screen._avatar_store)
	player.selected_avatar_id = "cyber_cat"
	player.avatar_changed.emit()
	check(legacy.get("displayed_id") == "cyber_cat", "Bound headers update immediately from selection signal")
	check(screen.find_child("AvatarImage", true, false).get("displayed_id") == "cyber_cat", "Profile portrait refreshes from same signal")
	picker.present()
	screen._session_changed(false)
	await settle()
	check(not picker.visible, "Account switch dismisses stale chooser")
	legacy.queue_free()
	await settle()
	player.selected_avatar_id = original_id
	player.purchased_items.assign(original_items)
	player.avatar_changed.emit()
	root.size = Vector2i(1280, 720)
	await settle()

func verify_card() -> void:
	var before: Dictionary = player.profile_card.duplicate()
	var picker: Control = screen._avatar_picker
	for dimensions: Vector2i in [Vector2i(1280,720),Vector2i(720,360),Vector2i(844,390)]:
		root.size = dimensions
		await settle()
		await capture("card_%d" % dimensions.x)
		check(screen._body.get_global_rect().end.y<=root.get_visible_rect().end.y+1,"Five banners fit")
		for slot: String in ["border","identity","phrase"]:
			var opener: Button = screen._customize if slot=="border" else (screen._art_button if slot=="identity" else screen._phrase_button)
			await tap(opener)
			check(picker.visible and picker.slot==slot,"Open "+slot)
			if not picker.visible: continue
			var key: String = picker._options.keys()[1]
			await tap(picker._options[key])
			check(picker.selected_id==key and player.profile_card==before,"Selection preview")
			await capture(slot+"_%d" % dimensions.x)
			check(root.get_visible_rect().encloses(picker._confirm.get_global_rect()),"Visible confirm")
			await tap(picker._confirm.get_parent().get_child(0))
			check(not picker.visible and player.profile_card==before,"Cancel leaves saved card untouched")
		await tap(screen._body.get_child(1).get_child(0).get_child(2))
		check(screen._module==1,"Next module")
		if dimensions.x == 720:
			for i: int in range(1,5):
				await settle()
				check(screen._module == i,"Each module index")
				check(root.get_visible_rect().encloses(screen._body.get_global_rect()),"No overflow "+str(i))
				await capture("module_%d" % (i+1))
				screen._switch_module(1)
		else:
			screen._switch_module(-1)
		await settle()
	root.size = Vector2i(1280,720)
	player.chapter_progress = {"mod_01_ch_01":{"completed":true},"mod_01_ch_02":{"completed":true}}
	player.lesson_completions = {"mod_01:0":true,"mod_01:2":true,"mod_01:4":true}
	screen._refresh()
	await settle()
	var rows: Array = screen.Briefing.chapter_rows(screen._snapshot,1)
	check(rows.size()==5 and rows[0].percent==100 and rows[1].percent==50 and rows[2].percent==50 and rows[3].percent==0 and rows[4].percent==0,"Complete, story-only, lesson-only, empty and incomplete dual lesson")
	await capture("mixed")
	await tap(screen._phrase_button)
	await tap(picker._confirm)
	check(not picker.visible and player.profile_card == before, "Confirm active selection")
	await tap(screen._art_button)
	picker._select_option("opening_v2_mika")
	check(not screen.can_go_back() and not picker.visible and player.profile_card == before, "Back cancels selection")
	player.lesson_completions["mod_01:5"] = true
	check(screen.Briefing.chapter_rows(screen._snapshot,1)[4].percent==50,"Lesson 5+6 together")
	fresh()
	screen._refresh()
	await settle()
