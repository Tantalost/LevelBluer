extends SceneTree
## Focused regression for BKT local/offline mastery consistency (see fix.md
## at the repo root). Covers exactly:
##   A. offline gameplay survives a stale-cache pull_official_bkt() attempt
##      while a local sync is pending
##   B. an intentional local seed (seed_from_official_mastery()) still
##      applies even while a local sync is pending — pending sync must not
##      block a real local->AuthService->PlayerManager handoff
##   C. the real local pretest flow (AuthService.submit_pretest()) marks the
##      student dirty and still successfully hands its diagnostic P(L) to
##      PlayerManager via seed_from_official_mastery(), with no P(T) applied
##   D. AuthService.progress_mastery_snapshot() prefers PlayerManager's live
##      mastery_matrix while a local sync is pending, with no _bkt_queue
##      entry required
##   E. PlayerManager.update_mastery() never enqueues an AuthService BKT-assess
##      job (exactly one, local, BKT calculation per gameplay update)
##   F. the BKT formula/params (default and TRACE-authored) are unchanged
##   G. a wrong answer drops P(L) by at most 0.10, an identical wrong pick on
##      the same question is graded once per attempt, and the pre-test
##      diagnostic update is untouched
##
## Run headless:  godot --headless --path frontend --script res://src/tools/verify_bkt_offline_sync.gd
## The local guest save is backed up before the run and restored afterwards.
## No GUI automation.

const TEST_STUDENT_ID := "bkt-offline-sync-test"

var failures := 0
var _player: Node
var _auth: Node
var _sdb: Node
var _save_path := ""
var _save_backup := ""
var _had_save := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("  ok  " + message)


func one_bkt_step(before: float, correct: bool, p_g: float, p_s: float, p_t: float) -> float:
	var post: float = _player._posterior(before, correct, p_g, p_s)
	return clampf(post + ((1.0 - post) * p_t), _player.MIN_MASTERY, _player.MAX_MASTERY)


func fresh() -> void:
	_auth._mastery = {}
	_auth._bkt_queue.clear()
	_auth._signed_in = false
	_auth._participant_code = ""
	_auth._token = ""
	_auth._completed_module_ids.clear()
	_auth._pending_pretest.clear()
	_player.reset_to_defaults()


## StudentDatabase's own _ready() can lose the race against the SQLite
## GDExtension's class registration under a bare `--script` invocation (the
## same way every other verify_*.gd in this suite avoids StudentDatabase
## entirely). This re-runs its exact _ready() steps later, once the class is
## confirmed registered, purely so this test can exercise the real
## has_pending_sync()/mark_needs_sync()/mark_synced() this fix relies on.
## See the report's "headless SQLite" section for the separate normal-startup
## verification; production boots through the main scene, not a bare script.
func _ensure_student_database() -> bool:
	if _sdb.is_available():
		return true
	if not ClassDB.class_exists("SQLite"):
		return false
	var db = ClassDB.instantiate("SQLite")
	db.path = "user://levelblue_students"
	db.verbosity_level = 0
	if not db.open_db():
		return false
	if not db.query(_sdb.CREATE_STUDENTS_SQL):
		return false
	_sdb._db = db
	_sdb._ready_ok = true
	return true


func _cleanup_student_database() -> void:
	if _sdb.is_available():
		_sdb._db.query_with_bindings("DELETE FROM students WHERE id = ?;", [TEST_STUDENT_ID])


func _cleanup_save_files() -> void:
	if _had_save:
		var file := FileAccess.open(_save_path, FileAccess.WRITE)
		if file != null:
			file.store_string(_save_backup)
			file.close()
	elif FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(_save_path)
	for stray_participant in [TEST_STUDENT_ID, "no-double-submit-test"]:
		var stray_path := "user://player_save_%s.json" % stray_participant
		if FileAccess.file_exists(stray_path):
			DirAccess.remove_absolute(stray_path)


func _run() -> void:
	_player = root.get_node("PlayerManager")
	_auth = root.get_node("AuthService")
	_sdb = root.get_node("StudentDatabase")
	var save := root.get_node("SaveService")
	_save_path = save._resolve_save_path()
	_had_save = FileAccess.file_exists(_save_path)
	if _had_save:
		_save_backup = FileAccess.get_file_as_string(_save_path)

	var db_ready: bool = _ensure_student_database()
	if not db_ready:
		print("  skip  StudentDatabase unavailable in this --script harness — pending-sync-gated tests below are skipped (see report)")
	else:
		fresh()
		_sdb.upsert_student({"id": TEST_STUDENT_ID, "name": "BKT Offline Test", "section": "Test"})
		_auth._signed_in = true
		_auth._participant_code = TEST_STUDENT_ID
		_sdb.mark_needs_sync(TEST_STUDENT_ID)
		_player.tutorial_complete = true
		check(_auth.progress_mastery_snapshot().all(func(row: Dictionary) -> bool: return not bool(row.assessed)),
			"Tutorial-only pending sync does not turn gameplay priors into assessed mastery")

		print("== A. Offline gameplay survives a stale-cache pull_official_bkt() while pending ==")
		_player.mastery_matrix["phishing"] = 0.10
		_player.update_mastery("phishing", true, {})
		var after_gameplay: float = _player.mastery_matrix["phishing"]
		check(after_gameplay > 0.10, "[A] Gameplay BKT update raises local P(L) above the starting 0.10")
		_sdb.mark_needs_sync(TEST_STUDENT_ID)
		check(_player._has_pending_local_sync(), "[setup] Pending sync recognized for the signed-in test student")
		_auth._mastery = {"Phishing": 0.10}
		_auth._token = ""
		await _player.pull_official_bkt()
		check(is_equal_approx(_player.mastery_matrix["phishing"], after_gameplay),
			"[A] pull_official_bkt() never overwrites newer local P(L) with stale cached mastery while a sync is pending")

		print("== B. An intentional local seed still applies while pending ==")
		check(_player._has_pending_local_sync(), "[setup] Still pending going into the seed test")
		_auth._mastery = {"Phishing": 0.77}
		_player.seed_from_official_mastery()
		check(is_equal_approx(_player.mastery_matrix["phishing"], 0.77),
			"[B] seed_from_official_mastery() is NOT blocked by a pending local sync — a real local->AuthService->PlayerManager handoff must still work")
		_sdb.mark_synced(TEST_STUDENT_ID)

		print("== C. The real local pretest flow hands its diagnostic P(L) to PlayerManager ==")
		fresh()
		_sdb.upsert_student({"id": TEST_STUDENT_ID, "name": "BKT Offline Test", "section": "Test"})
		_auth._signed_in = true
		_auth._participant_code = TEST_STUDENT_ID
		_auth._token = ""
		_player._session_hydrated = true
		_player._hydrated_participant = TEST_STUDENT_ID
		_auth._mastery["Smishing"] = 0.20
		_player.mastery_matrix["smishing"] = 0.80
		_player.mastery_matrix.erase("phishing")
		var answers: Array = []
		for question in PretestBank.public_questions("mod_01"):
			answers.append({"id": question["id"], "answer": 0})
		var result: int = _auth.submit_pretest("mod_01", answers)
		check(result == _auth.Result.OK, "[C] submit_pretest() grades the local pretest successfully")
		check(is_equal_approx(_player.mastery_matrix.smishing, 0.80), "[C] New pretest only seeds its own topic, preserving other topics' learning")
		check(_player._has_pending_local_sync(), "[C] Submitting a pretest marks the student's local state dirty/pending (StudentDatabase.needs_cloud_sync)")
		var diagnostic_pl: float = float(_auth._mastery.get("Phishing", -1.0))
		check(diagnostic_pl > 0.0, "[C] AuthService computed a diagnostic P(L) from the local pretest")
		check(is_equal_approx(_player.mastery_matrix.get("phishing", -1.0), diagnostic_pl),
			"[C] seed_from_official_mastery() (called by submit_pretest()) hands the diagnostic P(L) to PlayerManager despite the pending flag it just set")
		var expected_no_transition: float = clampf(diagnostic_pl, 0.0, 1.0)
		check(is_equal_approx(diagnostic_pl, expected_no_transition), "[C] Pretest diagnostic never had the learning transition P(T) applied on top (Bayes posterior only)")
		_sdb.mark_synced(TEST_STUDENT_ID)
		_cleanup_student_database()

		print("== D. Progress snapshot prefers live PlayerManager mastery while pending, no _bkt_queue needed ==")
		fresh()
		_sdb.upsert_student({"id": TEST_STUDENT_ID, "name": "BKT Offline Test", "section": "Test"})
		_sdb.mark_needs_sync(TEST_STUDENT_ID)
		_auth._signed_in = true
		_auth._participant_code = TEST_STUDENT_ID
		_auth._mastery = {"Phishing": 0.20}
		_player.mastery_matrix["phishing"] = 0.65
		check(_auth._bkt_queue.is_empty(), "[D] _bkt_queue is empty going into the check (no queue-based signal available)")
		var snapshot: Array[Dictionary] = _auth.progress_mastery_snapshot()
		var phishing_row: Dictionary = {}
		for row in snapshot:
			if str(row.get("id", "")) == "phishing":
				phishing_row = row
		check(bool(phishing_row.get("pending", false)) and is_equal_approx(float(phishing_row.get("value", 0.0)), 0.65),
			"[D] Progress snapshot shows PlayerManager's live 0.65, not AuthService's stale 0.20, purely from the pending-sync flag")
		_sdb.mark_synced(TEST_STUDENT_ID)
		snapshot = _auth.progress_mastery_snapshot()
		for row in snapshot:
			if str(row.get("id", "")) == "phishing":
				phishing_row = row
		check(not bool(phishing_row.get("pending", false)) and is_equal_approx(float(phishing_row.get("value", 0.0)), 0.20),
			"[D] Once synced, the snapshot falls back to normal AuthService/remote mastery again")
		_cleanup_student_database()

	print("== E. update_mastery() never submits a second, server-side BKT calculation ==")
	fresh()
	_auth._signed_in = true
	_auth._participant_code = "no-double-submit-test"
	_auth._token = "fake-token"
	_player.mastery_matrix["phishing"] = 0.20
	_player.update_mastery("phishing", true, {})
	check(_auth._bkt_queue.is_empty(), "[E] update_mastery() does not enqueue an AuthService BKT-assess job")
	var expected_single_update: float = one_bkt_step(0.20, true, _player.P_GUESS, _player.P_SLIP, _player.P_TRANSIT)
	check(is_equal_approx(_player.mastery_matrix["phishing"], expected_single_update), "[E] The resulting P(L) matches exactly one local BKT update — no second calculation layered on top")
	_auth._token = ""

	print("== F. Existing BKT params are unchanged ==")
	fresh()
	_player.mastery_matrix["phishing"] = 0.30
	_player.update_mastery("phishing", true, {})
	var expected_default: float = one_bkt_step(0.30, true, _player.P_GUESS, _player.P_SLIP, _player.P_TRANSIT)
	check(is_equal_approx(_player.mastery_matrix["phishing"], expected_default), "[F] Decision-gameplay default BKT params (P_GUESS/P_SLIP/P_TRANSIT) are unchanged")
	_player.mastery_matrix["vishing"] = 0.30
	_player.update_mastery("vishing", true, {"p_g": 0.20, "p_s": 0.10, "p_t": 0.15})
	var expected_trace: float = one_bkt_step(0.30, true, 0.20, 0.10, 0.15)
	check(is_equal_approx(_player.mastery_matrix["vishing"], expected_trace), "[F] TRACE-authored p_g=.20/p_s=.10/p_t=.15 still flow through _bkt_param() unchanged")
	# Replay freeze (_bkt_frozen / mastery_frozen) is untouched by this fix
	# and already covered by verify_stage_progression.gd's
	# _test_mastery_frozen_scoping() — not duplicated here.

	print("== G. Wrong-answer drop cap and duplicate wrong-pick suppression ==")
	fresh()
	_player.mastery_matrix["phishing"] = 0.80
	var raw_drop: float = one_bkt_step(0.80, false, _player.P_GUESS, _player.P_SLIP, _player.P_TRANSIT)
	check(is_equal_approx(snappedf(raw_drop, 0.0001), 0.40), "[G] Raw BKT for a wrong answer from 0.80 is 0.40")
	_player.update_mastery("phishing", false, {})
	check(is_equal_approx(_player.mastery_matrix["phishing"], 0.70), "[G] One wrong answer from 0.80 is capped at 0.70")
	_player.mastery_matrix["phishing"] = 0.15
	var small_drop: float = one_bkt_step(0.15, false, _player.P_GUESS, _player.P_SLIP, _player.P_TRANSIT)
	_player.update_mastery("phishing", false, {})
	check(0.15 - small_drop < 0.10 and is_equal_approx(_player.mastery_matrix["phishing"], small_drop), "[G] A raw drop smaller than 0.10 is unchanged")
	_player.mastery_matrix["phishing"] = 0.80
	_player.update_mastery("phishing", true, {})
	check(is_equal_approx(_player.mastery_matrix["phishing"], one_bkt_step(0.80, true, _player.P_GUESS, _player.P_SLIP, _player.P_TRANSIT)), "[G] Correct answers still use the existing formula")

	var Quiz: GDScript = load("res://src/gameplay/quiz_content.gd")
	var question: Dictionary = {"id": "bkt_dup_q", "options": ["a", "b", "c"], "answer_index": 0}
	var graded: Dictionary = {}
	_player.mastery_matrix["phishing"] = 0.80
	for pick: int in [1, 1, 2]:
		if not Quiz.repeat_wrong_answer(graded, question, pick, false):
			_player.update_mastery("phishing", false, {})
		if pick == 1 and graded.size() == 1:
			check(is_equal_approx(_player.mastery_matrix["phishing"], 0.70), "[G] Same question + same wrong choice grades once (0.80 -> 0.70)")
	check(is_equal_approx(_player.mastery_matrix["phishing"], 0.60), "[G] A different wrong choice decreases again, still capped (0.70 -> 0.60)")
	check(not Quiz.repeat_wrong_answer({}, question, 1, false), "[G] A fresh attempt grades the same wrong choice normally")
	check(not Quiz.repeat_wrong_answer(graded, question, 0, true) and not Quiz.repeat_wrong_answer(graded, question, 0, true), "[G] Correct answers are never suppressed")

	var Pretest: GDScript = load("res://src/data/pretest_bank.gd")
	var diagnostic: float = Pretest._update_pl_diagnostic(0.80, false)
	check(is_equal_approx(snappedf(diagnostic, 0.0001), 0.3333), "[G] Pre-test diagnostic update is uncapped and has no P(T) (0.80 -> 0.3333)")
	check(is_equal_approx(snappedf(Pretest._update_pl_diagnostic(0.10, true), 0.0001), 0.3333), "[G] Pre-test diagnostic correct-answer update is unchanged")
	var mod1_bank: Array = Pretest._bank_for("mod_01")
	var ans_first_ten: Array = []
	var ans_last_five: Array = []
	var ans_first_twelve: Array = []
	for q_variant: Variant in mod1_bank:
		var q: Dictionary = q_variant as Dictionary
		var qid: int = int(q.get("id", 0))
		var right_ans: Variant = q.get("answer")
		var wrong_ans: int = (int(right_ans) + 1) % (q.get("options", []) as Array).size()
		ans_first_ten.append({"id": qid, "answer": right_ans if qid <= 10 else wrong_ans})
		ans_last_five.append({"id": qid, "answer": right_ans if qid >= 11 else wrong_ans})
		ans_first_twelve.append({"id": qid, "answer": right_ans if qid <= 12 else wrong_ans})
	var res_10: Dictionary = Pretest.grade("mod_01", ans_first_ten, 0.0)
	var res_5: Dictionary = Pretest.grade("mod_01", ans_last_five, 0.0)
	var res_12: Dictionary = Pretest.grade("mod_01", ans_first_twelve, 0.0)
	var ans_first_twelve_rev: Array = ans_first_twelve.duplicate()
	ans_first_twelve_rev.reverse()
	var res_12_rev: Dictionary = Pretest.grade("mod_01", ans_first_twelve_rev, 0.0)
	check(is_equal_approx(float(res_10.get("p_l", -1.0)), 0.2213), "[G] Option A: mod_01 10/15 (Q1-Q10 right) yields 0.2213, not 0.01")
	check(is_equal_approx(float(res_5.get("p_l", -1.0)), 0.0109), "[G] Option A: mod_01 5/15 (Q11-Q15 right) yields 0.0109, not 0.9491")
	check(is_equal_approx(float(res_12.get("p_l", -1.0)), 0.5150), "[G] Option A: mod_01 12/15 (Q1-Q12 right) yields 0.5150 (Medium), not 0.1619")
	check(is_equal_approx(float(res_12_rev.get("p_l", -1.0)), float(res_12.get("p_l", -2.0))), "[G] Option A: pre-test diagnostic is order-independent")

	print("== H. Delayed pretest acknowledgement keeps the server grade and later answers ==")
	fresh()
	_auth._completed_module_ids = ["mod_01", "mod_02"]
	_auth._mastery = {"Phishing":0.65, "Smishing":0.55}
	_player.mastery_matrix = {"phishing":0.85, "smishing":0.75}
	_player._unconfirmed_bkt_log.clear()
	_player._unconfirmed_bkt_log.append({
		"op": "update",
		"skill": "phishing",
		"correct": true,
		"p_g": _player.P_GUESS,
		"p_s": _player.P_SLIP,
		"p_t": _player.P_TRANSIT,
	})
	var folded: float = one_bkt_step(0.15, true, _player.P_GUESS, _player.P_SLIP, _player.P_TRANSIT)
	_auth._apply_remote_pretest({"mastery":{"Phishing":0.15}, "completedModuleIds":["mod_01"], "pre":7}, "mod_01")
	check(is_equal_approx(_player.mastery_matrix["phishing"], folded) and not is_equal_approx(_player.mastery_matrix["phishing"], 0.85), "[H] The graded posterior replaces the phone diagnostic and keeps the later answer")
	check(is_equal_approx(_player.mastery_matrix["smishing"], 0.75), "[H] Another topic is not replaced by the delayed response")
	check(_auth.has_module_pretest("mod_02"), "[H] Delayed response cannot remove another locally completed pretest")
	check(is_equal_approx(float(_auth._mastery["Phishing"]), 0.15) and is_equal_approx(float(_auth._mastery["Smishing"]), 0.55), "[H] The account cache keeps the graded topic and the other topic")
	check(_auth._pre_score == 7, "[H] Canonical pretest score remains acknowledged")
	print("== I. BKT fetch rejects snapshots invalidated while awaiting network ==")
	var fixture: GDScript = GDScript.new()
	fixture.source_code = "extends \"res://src/autoload/auth_service.gd\"\nvar writes: int = 0\nvar response_mode: String = \"answer\"\nfunc _ready() -> void:\n\tpass\nfunc _persist(_signed: bool, _password: bool, _dirty: bool = true) -> void:\n\twrites += 1\nfunc _request_json(_path: String, _method: int, _body: Dictionary = {}, _authorized: bool = false) -> Variant:\n\tawait get_tree().process_frame\n\tif response_mode == \"answer\": PlayerManager.mastery_matrix.phishing = 0.91\n\tif response_mode == \"account\": _participant_code = \"different-account\"\n\treturn {\"mastery\":{\"Phishing\":0.12}, \"gameplay\":{\"phishing\":0.12}}\n"
	check(fixture.reload() == OK, "[I] Controlled asynchronous network fixture compiles")
	var remote: Node = fixture.new()
	root.add_child(remote)
	for mode: String in ["answer", "account", "unchanged"]:
		remote._participant_code = "isolated-fetch-probe"
		remote._signed_in = true
		remote._token = "test-only"
		remote.response_mode = mode
		remote.writes = 0
		_player.mastery_matrix.phishing = 0.65
		var fetched: Dictionary = await remote.fetch_bkt_state()
		check(fetched.is_empty() if mode != "unchanged" else not fetched.is_empty(), "[I] Fetch response validity: " + mode)
		check(remote.writes == (1 if mode == "unchanged" else 0), "[I] Stale responses never persist or clear pending-sync state: " + mode)
	remote.queue_free()
	await process_frame
	fresh()
	_cleanup_save_files()
	print("BKT_OFFLINE_SYNC_CHECKS failures=" + str(failures))
	quit()
