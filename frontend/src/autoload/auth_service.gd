extends Node
## Autoload singleton, registered as "AuthService".
##
## Talks to the Python mobile backend for student login and password changes.
## Student accounts are provisioned by teachers via the web admin console.

signal session_changed(signed_in: bool)
signal progress_changed
signal official_pretests_settled
signal developer_unlocks_changed

enum Result {
	OK,
	INVALID_CREDENTIALS,
	NETWORK_ERROR,
	MUST_CHANGE_PASSWORD,
	UNKNOWN,
	TIMEOUT,
	SERVICE_UNAVAILABLE,
}

const DEFAULT_API_BASE := "http://127.0.0.1:8000"
const SESSION_PATH := "user://session.dat"
const REQUEST_TIMEOUT_SEC := 25.0
## A sleeping hosted service may need longer for the first login only.
const LOGIN_TIMEOUT_SEC: float = 90.0
## Provisioned demonstration student. This is an access exception, not earned progress.
## Match the authenticated immutable ID, never a changeable name/email or save flag.
const DEMO_STUDENT_ID: String = "2ba45e28-fdd8-4a3b-889e-e74c25b58a56"
const RANK_STEP := 500
const RANKS: PackedStringArray = ["RECRUIT I", "RECRUIT II", "OPERATIVE I", "OPERATIVE II", "SPECIALIST", "ELITE I", "ELITE II", "COMMANDER"]

var _participant_code: String = ""
var _token: String = ""
var _signed_in: bool = false
var _display_name: String = "COMMANDER_X"
var _materials: int = -1
var _threat_points: int = -1
var _current_stage: int = 1
var _mastery: Dictionary = {}
var _pre_test_completed: bool = false
var _completed_module_ids: Array = []
var _developer_unlocks: Dictionary = {}
var _pending_pretest: Dictionary = {}
var _flushing_pretest: bool = false
var _http: HTTPRequest
var _bkt_http: HTTPRequest
var _request_seq: int = 0
var _last_request_result: int = HTTPRequest.RESULT_SUCCESS
var _last_response_code: int = 0
var _bkt_queue: Array[Dictionary] = []
var _bkt_busy: bool = false
var _user: Dictionary = {}
var _points: int = 0
var _section: String = ""
var _email: String = ""
var _full_name: String = ""
var _status: String = "Needs Review"
var _last_active: String = ""
var _sessions: int = 0
var _pre_score: int = 0
var _post_score: int = 0
var _tower_level: int = 1
var _glade_level: int = 1
var _forge_level: int = 1
## Server-owned PvP standing, memory only and only for the account that fetched it.
var _pvp_standing: Dictionary = {}
var _pvp_standing_account: String = ""


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT_SEC
	_http.use_threads = true
	add_child(_http)
	_bkt_http = HTTPRequest.new()
	_bkt_http.timeout = REQUEST_TIMEOUT_SEC
	_bkt_http.use_threads = true
	add_child(_bkt_http)


func is_signed_in() -> bool:
	return _signed_in

func has_demo_access() -> bool:
	return _signed_in and not _token.is_empty() and _participant_code == DEMO_STUDENT_ID


func start_background_refresh() -> void:
	if StudentDatabase.has_pending_sync(_participant_code):
		SaveService.push_pending_sync()
		return
	_run_background_refresh()


func _run_background_refresh() -> void:
	await refresh_profile()


func auth_token() -> String:
	return _token


## The anonymised identifier that goes into every telemetry row. Never a name,
## never an email — see the ethics note in the study design doc.
func participant_code() -> String:
	return _participant_code


func display_name() -> String:
	return _display_name


func materials() -> int:
	return _materials


func threat_points() -> int:
	return _threat_points


func wallet_threat_points() -> int:
	return _threat_points if _threat_points >= 0 else 1000


func spend_threat_points(amount: int) -> bool:
	if amount < 0:
		return false
	var current := wallet_threat_points()
	if current < amount:
		return false
	_threat_points = current - amount
	if _signed_in:
		_persist(_signed_in, false)
	return true


func current_stage() -> int:
	return _current_stage


func points() -> int:
	return _points


func section() -> String:
	return _section


func email() -> String:
	return _email


func full_name() -> String:
	return _full_name if not _full_name.is_empty() else _display_name


func status_label() -> String:
	return _status


func last_active() -> String:
	return _last_active


func sessions() -> int:
	return _sessions


func pre_score() -> int:
	return _pre_score


func post_score() -> int:
	return _post_score


func tower_level() -> int:
	return _tower_level


func glade_level() -> int:
	return _glade_level


func forge_level() -> int:
	return _forge_level


func mastery() -> Dictionary:
	return _mastery.duplicate()


func progress_mastery_snapshot() -> Array[Dictionary]:
	# Read-only: never seeds the gameplay prior or starts network/persistence work.
	var result: Array[Dictionary] = []
	var normalized: Dictionary = {}
	for key in _mastery:
		normalized[str(key).strip_edges().to_lower()] = _mastery[key]
	# Display-only freshness: while this signed-in participant has an
	# unsynced local change (StudentDatabase.needs_cloud_sync), prefer
	# PlayerManager's live mastery_matrix over this possibly-stale cached
	# copy — no BKT calculation, no queueing, no network call, no mutation.
	var local_sync_pending: bool = _signed_in and StudentDatabase.has_pending_sync(_participant_code)
	var topics := ["Phishing", "Smishing", "Vishing", "Pretexting", "Baiting"]
	for i in topics.size():
		var topic: String = topics[i]
		var key := topic.to_lower()
		var raw: Variant = _mastery.get(topic, normalized.get(key))
		# A stored default prior is not evidence, even after a tutorial save/sync.
		var official_assessed: bool = (raw is float or raw is int) and is_finite(float(raw)) \
			and float(raw) > 0.0 and not is_equal_approx(float(raw), PlayerManager.DEFAULT_MASTERY)
		# Same evidence as the sync service: graded answers, pre-test baselines,
		# lesson quizzes, checkpoint scores, practice, and offline BKT steps.
		var local_assessed: bool = PlayerManager._skill_has_assessment(key)
		var pretested: bool = has_module_pretest("mod_%02d" % (i + 1))
		var pending := false
		var queued_response: bool = false
		for job in _bkt_queue:
			if _signed_in and str(job.get("participant_code", "")) == _participant_code and str(job.get("skill_id", "")).to_lower() == key:
				pending = true
				queued_response = true
				if PlayerManager.mastery_matrix.has(key):
					raw = PlayerManager.mastery_matrix[key]
		if (local_assessed or (local_sync_pending and (official_assessed or pretested))) and PlayerManager.mastery_matrix.has(key):
			pending = local_sync_pending
			raw = PlayerManager.mastery_matrix[key]
		# Zero is not a BKT posterior (the clamp floor is 0.01). A pre-test flag
		# or other evidence cannot turn a missing cache into assessed 0%.
		var numeric := (raw is float or raw is int) and is_finite(float(raw)) and float(raw) > 0.0
		var assessed: bool = numeric and (official_assessed or local_assessed or pretested or queued_response)
		result.append({"id": key, "name": topic, "assessed": assessed,
			"value": clampf(float(raw), 0.0, 1.0) if assessed else 0.0, "pending": pending and assessed})
	return result


func _rank_index() -> int:
	return clampi(int(_points / RANK_STEP), 0, RANKS.size() - 1)


func rank_title() -> String:
	return RANKS[_rank_index()]


func next_rank_points() -> int:
	var index := _rank_index()
	if index >= RANKS.size() - 1:
		return maxi(_points, RANK_STEP * (RANKS.size() - 1))
	return (index + 1) * RANK_STEP


func exp_into_rank() -> int:
	if _rank_index() >= RANKS.size() - 1:
		return RANK_STEP
	return _points % RANK_STEP


func exp_rank_span() -> int:
	return RANK_STEP


func has_pre_test_completed() -> bool:
	return _pre_test_completed or not _completed_module_ids.is_empty()


func has_module_pretest(module_id: String) -> bool:
	return _completed_module_ids.has(module_id)


func completed_module_pretest_ids() -> Array:
	return _completed_module_ids.duplicate()


func average_mastery() -> float:
	var total: float = 0.0
	var count: int = 0
	for row: Dictionary in progress_mastery_snapshot():
		if bool(row.assessed):
			total += float(row.value)
			count += 1
	return total / float(count) if count > 0 else -1.0


func weak_mastery_topics(threshold: float = 0.40) -> PackedStringArray:
	var topics: PackedStringArray = []
	for row: Dictionary in progress_mastery_snapshot():
		if bool(row.assessed) and float(row.value) < threshold:
			topics.append(str(row.name))
	return topics


func restore_session() -> bool:
	await get_tree().process_frame

	var sqlite_row: Dictionary = StudentDatabase.load_signed_in_student()
	if not sqlite_row.is_empty():
		_apply_student_row(sqlite_row)
		_signed_in = true
		_persist(true, false, int(sqlite_row.get("needs_cloud_sync", 0)) == 1)
		session_changed.emit(true)
		return true

	if not FileAccess.file_exists(SESSION_PATH):
		return false

	var file := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if file == null:
		return false

	var raw := file.get_as_text()
	file.close()

	var data: Variant = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		return false

	_token = str(data.get("token", ""))
	_participant_code = str(data.get("participant_code", ""))
	_signed_in = bool(data.get("signed_in", false))
	_display_name = str(data.get("display_name", "COMMANDER_X"))
	_materials = int(data.get("materials", -1))
	_threat_points = int(data.get("threat_points", -1))
	_current_stage = int(data.get("current_stage", 1))
	var mastery_data: Variant = data.get("mastery", {})
	_mastery = mastery_data if typeof(mastery_data) == TYPE_DICTIONARY else {}
	_pre_test_completed = bool(data.get("pre_test_completed", false))
	_set_completed_modules(data.get("completed_module_ids", data.get("completedModuleIds", [])))
	_set_pending_pretest(data.get("pending_pretest_submits", {}))
	var user_data: Variant = data.get("user", {})
	if typeof(user_data) == TYPE_DICTIONARY and not user_data.is_empty():
		_apply_user_profile(user_data, false)
	else:
		_points = int(data.get("points", 0))
		_section = str(data.get("section", ""))
		_email = str(data.get("email", ""))
		_full_name = str(data.get("full_name", _display_name))
		_status = StudentDatabase.account_status(data.get("status", ""), "Needs Review")
		_last_active = StudentDatabase.activity_timestamp(data.get("last_active", ""))
		_sessions = int(data.get("sessions", 0))
		_pre_score = int(data.get("pre", 0))
		_post_score = int(data.get("post", 0))
		_tower_level = int(data.get("tower_level", 1))
		_glade_level = int(data.get("glade_level", 1))
		_forge_level = int(data.get("forge_level", 1))

	if _signed_in and not _token.is_empty() and not _participant_code.is_empty():
		_persist(true, false, true)
		session_changed.emit(true)
		return true

	return false


func sign_in(email: String, password: String) -> Result:
	if email.is_empty() or password.is_empty():
		return Result.INVALID_CREDENTIALS

	_abort_http()
	await get_tree().process_frame
	var body := {"email": email.strip_edges().to_lower(), "password": password}
	var parsed: Variant = await _request_json("/api/auth/login", HTTPClient.METHOD_POST, body)
	if parsed == null:
		if _last_request_result == HTTPRequest.RESULT_TIMEOUT:
			return Result.TIMEOUT
		if _last_response_code >= 500:
			return Result.SERVICE_UNAVAILABLE
		return Result.NETWORK_ERROR

	if typeof(parsed) != TYPE_DICTIONARY:
		return Result.UNKNOWN

	if parsed.has("error") or parsed.has("detail"):
		return Result.INVALID_CREDENTIALS

	_token = str(parsed.get("token", ""))
	var user: Dictionary = parsed.get("user", {})
	_participant_code = str(user.get("_id", user.get("id", "")))
	_apply_user_profile(user)

	if _token.is_empty() or _participant_code.is_empty():
		push_warning("AuthService login response missing token or user id")
		return Result.UNKNOWN

	if bool(parsed.get("mustChangePassword", false)):
		_signed_in = false
		_persist(false, true, false)
		return Result.MUST_CHANGE_PASSWORD

	_signed_in = true
	_persist(true, false, false)
	session_changed.emit(true)
	return Result.OK


func change_password(new_password: String) -> Result:
	if _token.is_empty():
		return Result.UNKNOWN

	var body := {"newPassword": new_password}
	var parsed: Variant = await _request_json(
		"/api/auth/change-password",
		HTTPClient.METHOD_POST,
		body,
		true,
	)
	if parsed == null:
		return Result.NETWORK_ERROR

	if typeof(parsed) != TYPE_DICTIONARY:
		return Result.UNKNOWN

	if parsed.has("error") or parsed.has("detail"):
		return Result.UNKNOWN

	_signed_in = true
	_persist(true, false, false)
	session_changed.emit(true)
	return Result.OK


func sign_out() -> void:
	_abort_http()
	_signed_in = false
	_token = ""
	_participant_code = ""
	_display_name = "COMMANDER_X"
	_materials = -1
	_threat_points = -1
	_current_stage = 1
	_mastery = {}
	_pre_test_completed = false
	_completed_module_ids.clear()
	_developer_unlocks.clear()
	_pending_pretest.clear()
	_user = {}
	_points = 0
	_section = ""
	_email = ""
	_full_name = ""
	_status = "Needs Review"
	_last_active = ""
	_sessions = 0
	_pre_score = 0
	_post_score = 0
	_tower_level = 1
	_glade_level = 1
	_forge_level = 1
	_pvp_standing = {}
	_pvp_standing_account = ""
	StudentDatabase.clear_session()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))
	session_changed.emit(false)


func fetch_pretest_questions(module_id: String) -> Variant:
	if has_module_pretest(module_id):
		return {
			"alreadyCompleted": true,
			"questions": [],
			"moduleId": module_id,
			"completedModuleIds": _completed_module_ids.duplicate(),
		}
	var questions: Array = PretestBank.public_questions(module_id)
	if questions.is_empty():
		return null
	return {
		"alreadyCompleted": false,
		"questions": questions,
		"moduleId": module_id,
		"completedModuleIds": _completed_module_ids.duplicate(),
	}


func submit_pretest(module_id: String, answers: Array) -> Result:
	if module_id.is_empty() or answers.is_empty():
		return Result.UNKNOWN
	if has_module_pretest(module_id):
		return Result.OK
	if not _apply_local_pretest(module_id, answers):
		return Result.UNKNOWN
	PlayerManager.record_learning_event("pretest", module_id, {"answers":answers})
	_pending_pretest[module_id] = answers
	# Block progress sync before the local diagnostic is seeded or uploaded.
	SaveService.hold_progress_for_official_pretest()
	_persist(_signed_in, false, true)
	session_changed.emit(_signed_in)
	var skill: String = str(PlayerManager.LEARNING_MODULES.find_key(module_id))
	PlayerManager.seed_from_official_mastery(skill, true)
	PlayerManager.record_pretest_baseline(module_id, answers)
	PlayerManager.record_learning_event("mastery", module_id, {"mastery":PlayerManager.get_mastery(skill)})
	flush_pending_pretests()
	return Result.OK


func has_unresolved_official_pretest() -> bool:
	return not _pending_pretest.is_empty() or _flushing_pretest


func flush_pending_pretests() -> void:
	if _flushing_pretest or _pending_pretest.is_empty() or _token.is_empty():
		return
	_flushing_pretest = true
	var owner: String = _participant_code
	var module_ids: Array = _pending_pretest.keys()
	for i in module_ids.size():
		if owner != _participant_code or not _signed_in:
			break
		var module_id := str(module_ids[i])
		if not _pending_pretest.has(module_id):
			continue
		var answers: Array = _pending_pretest[module_id]
		var parsed: Variant = await _request_json(
			"/api/pretest/submit",
			HTTPClient.METHOD_POST,
			{"moduleId": module_id, "answers": answers},
			true,
		)
		if owner != _participant_code or not _signed_in:
			break
		if parsed == null or typeof(parsed) != TYPE_DICTIONARY:
			break
		var payload: Dictionary = parsed
		var graded: bool = true
		if payload.has("error") or payload.has("detail"):
			if not _is_already_completed_error(payload):
				break
			graded = await _adopt_authoritative_pretest(module_id, owner)
			if not graded:
				break
		else:
			graded = _apply_remote_pretest(payload, module_id)
			if not graded:
				break
		if owner != _participant_code or not _signed_in:
			break
		_pending_pretest.erase(module_id)
		SaveService.save_game(false)
		_persist(_signed_in, false, true)
	_flushing_pretest = false
	if owner == _participant_code and _signed_in and _pending_pretest.is_empty():
		official_pretests_settled.emit()


func refresh_profile() -> bool:
	if _token.is_empty():
		return _signed_in and not _participant_code.is_empty()
	var parsed: Variant = await _request_json("/api/auth/me", HTTPClient.METHOD_GET, {}, true)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _signed_in and not _participant_code.is_empty()
	if parsed.has("error") or parsed.has("detail"):
		return _signed_in and not _participant_code.is_empty()
	if str(parsed.get("_id", parsed.get("id", ""))).is_empty():
		return _signed_in and not _participant_code.is_empty()
	_apply_user_profile(parsed)
	_persist(_signed_in, false, false)
	return true


## Empty until the backend has answered for the signed-in account.
func pvp_standing() -> Dictionary:
	if _participant_code.is_empty() or _pvp_standing_account != _participant_code:
		return {}
	var standing: Dictionary = _pvp_standing.duplicate()
	if standing.is_empty():
		return standing
	# Also protect clients connected to a backend that has not yet been updated.
	var required: int = maxi(1, int(standing.get("calibration_required", 5)))
	var completed: int = clampi(int(standing.get("rated_matches", 0)), 0, required)
	standing["calibration_required"] = required
	standing["calibration_completed"] = completed
	if completed < required:
		standing["rank"] = "Uncalibrated"
		for key: String in ["current_threshold", "next_rank", "next_threshold", "points_to_next_rank"]:
			standing[key] = null
	return standing


func fetch_pvp_standing() -> bool:
	if _token.is_empty():
		return false
	var account: String = _participant_code
	var parsed: Variant = await _request_json("/api/pvp/me/rank", HTTPClient.METHOD_GET, {}, true)
	if account != _participant_code or typeof(parsed) != TYPE_DICTIONARY:
		return false
	var payload: Dictionary = parsed
	if payload.has("error") or payload.has("detail"):
		return false
	var points: Variant = payload.get("points")
	var rank: Variant = payload.get("rank")
	if not (typeof(points) == TYPE_INT or typeof(points) == TYPE_FLOAT) or typeof(rank) != TYPE_STRING:
		return false
	_pvp_standing = payload
	_pvp_standing_account = account
	return true


func enqueue_bkt_assess(skill_id: String, is_correct: bool, params: Dictionary = {}) -> void:
	if not _signed_in or _token.is_empty():
		return
	var job := {
		"participant_code": _participant_code,
		"skill_id": skill_id if not skill_id.is_empty() else "phishing",
		"is_correct": is_correct,
	}
	for key in ["p_g", "p_s", "p_t"]:
		if not params.has(key):
			continue
		var stored: Variant = params[key]
		if typeof(stored) == TYPE_INT or typeof(stored) == TYPE_FLOAT:
			job[key] = float(stored)
	_bkt_queue.append(job)
	progress_changed.emit()
	if not _bkt_busy:
		_pump_bkt_queue()


func fetch_bkt_state() -> Dictionary:
	if _token.is_empty():
		return {}
	var request_owner: String = _participant_code
	var before_fetch: Dictionary = PlayerManager.mastery_matrix.duplicate(true)
	var parsed: Variant = await _request_json("/api/bkt/state", HTTPClient.METHOD_GET, {}, true)
	# An answer or account switch during the request invalidates its snapshot.
	# In particular, _persist(..., false) must not clear a newer pending save.
	if not _signed_in or request_owner != _participant_code or StudentDatabase.has_pending_sync(request_owner) or PlayerManager.mastery_matrix != before_fetch:
		return {}
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var payload: Dictionary = parsed as Dictionary
	if payload.has("error") or payload.has("detail"):
		return {}
	var mastery_data: Variant = payload.get("mastery", {})
	if typeof(mastery_data) == TYPE_DICTIONARY:
		var incoming: Dictionary = mastery_data as Dictionary
		var keys: Array = incoming.keys()
		for i in keys.size():
			_mastery[str(keys[i])] = float(incoming[keys[i]])
		_persist(_signed_in, false, false)
	var gameplay_data: Variant = payload.get("gameplay", {})
	if typeof(gameplay_data) != TYPE_DICTIONARY:
		return {}
	return gameplay_data as Dictionary


func apply_topic_mastery(topic: String, probability_known: float) -> void:
	var key: String = topic if not topic.is_empty() else "Phishing"
	_mastery[key] = clampf(probability_known, 0.01, 0.99)
	if _user.has("mastery") and typeof(_user["mastery"]) == TYPE_DICTIONARY:
		var user_mastery: Dictionary = _user["mastery"]
		user_mastery[key] = _mastery[key]
		_user["mastery"] = user_mastery
	_persist(_signed_in, false, false)


func _pump_bkt_queue() -> void:
	if _bkt_busy:
		return
	_bkt_busy = true
	while not _bkt_queue.is_empty():
		var job: Dictionary = _bkt_queue[0]
		var ok: bool = await _post_bkt_assess(job)
		if not ok:
			break
		_bkt_queue.pop_front()
		progress_changed.emit()
	_bkt_busy = false


func _post_bkt_assess(job: Dictionary) -> bool:
	if _bkt_http == null or _token.is_empty():
		return false
	var body := {
		"skill_id": str(job.get("skill_id", "phishing")),
		"is_correct": bool(job.get("is_correct", false)),
	}
	for key in ["p_g", "p_s", "p_t"]:
		if job.has(key):
			body[key] = float(job[key])
	var url := "%s/api/bkt/assess" % _api_base().trim_suffix("/")
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
		"Authorization: Bearer %s" % _token,
	])
	if _bkt_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_bkt_http.cancel_request()
		await get_tree().process_frame
	var err := _bkt_http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		push_warning("[BKT] assess request failed to start: %s" % err)
		return false
	var completed: Array = await _bkt_http.request_completed
	var result_code: int = int(completed[0])
	var response_code: int = int(completed[1])
	var response_body: PackedByteArray = completed[3]
	if result_code != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		push_warning("[BKT] assess failed. result=%s http=%s" % [result_code, response_code])
		return false
	var parsed: Variant = JSON.parse_string(response_body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return true
	var payload: Dictionary = parsed as Dictionary
	var topic: String = str(payload.get("topic", "Phishing"))
	var pl: float = float(payload.get("probability_known", 0.0))
	if pl > 0.0:
		apply_topic_mastery(topic, pl)
		print("[BKT] official %s P(L)=%.3f" % [topic, pl])
	return true


func _api_base() -> String:
	return str(ProjectSettings.get_setting("levelblue/api_base_url", DEFAULT_API_BASE))


func _abort_http() -> void:
	_request_seq += 1
	if _http == null:
		return
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()


func _request_json(
	path: String,
	method: int,
	body: Dictionary = {},
	authorized: bool = false,
) -> Variant:
	_request_seq += 1
	var seq := _request_seq
	_last_request_result = HTTPRequest.RESULT_SUCCESS
	_last_response_code = 0
	var url := "%s%s" % [_api_base().trim_suffix("/"), path]
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
	])
	if authorized and not _token.is_empty():
		headers.append("Authorization: Bearer %s" % _token)

	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()
		await get_tree().process_frame
		if seq != _request_seq:
			return null

	var json_body := JSON.stringify(body) if method != HTTPClient.METHOD_GET else ""
	_http.timeout = LOGIN_TIMEOUT_SEC if path == "/api/auth/login" else REQUEST_TIMEOUT_SEC
	var err := _http.request(url, headers, method, json_body)
	if err == ERR_BUSY:
		_http.cancel_request()
		await get_tree().process_frame
		if seq != _request_seq:
			return null
		err = _http.request(url, headers, method, json_body)
	if err != OK:
		push_warning("AuthService request failed to start: %s" % err)
		return null

	var completed: Array = await _http.request_completed
	if seq != _request_seq:
		return null
	var result_code: int = completed[0]
	var response_code: int = completed[1]
	var response_body: PackedByteArray = completed[3]
	_last_request_result = result_code
	_last_response_code = response_code

	if result_code != HTTPRequest.RESULT_SUCCESS:
		push_warning("AuthService network error: HTTPRequest result %s" % result_code)
		return null

	var text := response_body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else {}

	if response_code == 401:
		return parsed if typeof(parsed) == TYPE_DICTIONARY else {"error": "Unauthorized"}

	if response_code < 200 or response_code >= 300:
		if not _is_expected_http_reply(response_code, parsed):
			push_warning("AuthService HTTP %s: %s" % [response_code, text])
		if response_code >= 500:
			return null
		return parsed if typeof(parsed) == TYPE_DICTIONARY else {"error": "Request failed"}

	return parsed


func _apply_user_profile(user: Dictionary, overwrite_name: bool = true) -> void:
	_user = user.duplicate(true)
	if overwrite_name or _display_name.is_empty() or _display_name == "COMMANDER_X":
		_display_name = _format_profile_name(str(user.get("name", _display_name)))
	_full_name = str(user.get("name", _full_name))
	_email = str(user.get("email", _email))
	_section = str(user.get("section", _section))
	_status = StudentDatabase.account_status(user.get("status", ""), _status if not _status.is_empty() else "Needs Review")
	_last_active = StudentDatabase.activity_timestamp(user.get("lastActive", user.get("last_active", _last_active)))
	_points = int(user.get("points", _points))
	_sessions = int(user.get("sessions", _sessions))
	_pre_score = int(user.get("pre", _pre_score))
	_post_score = int(user.get("post", _post_score))
	_materials = int(user.get("materials", _materials))
	_threat_points = int(user.get("threatPoints", user.get("threat_points", _threat_points)))
	_current_stage = int(user.get("highestUnlockedStage", user.get("highest_unlocked_stage", _current_stage)))

	var buildings: Variant = user.get("buildingLevels", user.get("building_levels", {}))
	if typeof(buildings) == TYPE_DICTIONARY:
		_tower_level = int(buildings.get("tower", _tower_level))
		_glade_level = int(buildings.get("glade", _glade_level))
		_forge_level = int(buildings.get("forge", _forge_level))
	else:
		_tower_level = int(user.get("tower_level", _tower_level))
		_glade_level = int(user.get("glade_level", _glade_level))
		_forge_level = int(user.get("forge_level", _forge_level))

	var mastery_data: Variant = user.get("mastery", {})
	if typeof(mastery_data) == TYPE_DICTIONARY:
		_mastery = mastery_data
	_set_completed_modules(user.get("completedModuleIds", user.get("completed_module_ids", _completed_module_ids)))
	_pre_test_completed = bool(user.get("preTestCompleted", not _completed_module_ids.is_empty()))
	set_developer_unlocks(user.get("developerUnlocks", user.get("developer_unlocks", _developer_unlocks)))


func _apply_student_row(row: Dictionary) -> void:
	_participant_code = str(row.get("id", ""))
	_token = str(row.get("auth_token", ""))
	_display_name = str(row.get("display_name", ""))
	_full_name = str(row.get("name", _full_name))
	if _display_name.is_empty():
		_display_name = _format_profile_name(_full_name)
	_email = str(row.get("email", ""))
	_section = str(row.get("section", ""))
	_status = StudentDatabase.account_status(row.get("status", ""), "Needs Review")
	_last_active = StudentDatabase.activity_timestamp(row.get("last_active", ""))
	_points = int(row.get("points", 0))
	_sessions = int(row.get("sessions", 0))
	_pre_score = int(row.get("pre", 0))
	_post_score = int(row.get("post", 0))
	_materials = int(row.get("upgrade_materials", 0))
	_threat_points = int(row.get("threat_points", 0))
	_current_stage = int(row.get("highest_unlocked_stage", 1))
	_tower_level = int(row.get("tower_level", 1))
	_glade_level = int(row.get("glade_level", 1))
	_forge_level = int(row.get("forge_level", 1))
	_pre_test_completed = int(row.get("pre_test_completed", 0)) == 1
	_set_completed_modules(row.get("module_pretests", row.get("completed_module_ids", [])))
	_set_pending_pretest(row.get("pending_pretest_submits", {}))
	if not _completed_module_ids.is_empty():
		_pre_test_completed = true
	_mastery = {
		"Phishing": float(row.get("mastery_phishing", 0.0)),
		"Smishing": float(row.get("mastery_smishing", 0.0)),
		"Vishing": float(row.get("mastery_vishing", 0.0)),
		"Pretexting": float(row.get("mastery_pretexting", 0.0)),
		"Baiting": float(row.get("mastery_baiting", 0.0)),
	}
	_user = {
		"id": _participant_code,
		"name": _full_name,
		"email": _email,
		"firstName": str(row.get("first_name", "")),
		"lastName": str(row.get("last_name", "")),
		"section": _section,
		"status": _status,
		"lastActive": _last_active,
		"technical": int(row.get("technical", 0)) == 1,
		"pre": _pre_score,
		"post": _post_score,
		"sessions": _sessions,
		"points": _points,
		"threatPoints": _threat_points,
		"materials": _materials,
		"highestUnlockedStage": _current_stage,
		"buildingLevels": {
			"tower": _tower_level,
			"glade": _glade_level,
			"forge": _forge_level,
		},
		"interventionStatus": str(row.get("intervention_status", "NORMAL")),
		"mastery": _mastery.duplicate(),
		"preTestCompleted": _pre_test_completed,
		"completedModuleIds": _completed_module_ids.duplicate(),
	}


static func _format_profile_name(name: String) -> String:
	var trimmed := name.strip_edges()
	if trimmed.is_empty():
		return "COMMANDER_X"

	var parts := trimmed.split(" ", false)
	if parts.is_empty():
		return "COMMANDER_X"
	if parts.size() == 1:
		return parts[0].replace(" ", "_").to_upper()

	return parts[parts.size() - 1].replace(" ", "_").to_upper()


func cloud_sync_payload() -> Dictionary:
	return {
		"threat_points": maxi(_threat_points, 0),
		"upgrade_materials": maxi(_materials, 0),
		"points": _points,
		"sessions": _sessions,
		"tower_level": _tower_level,
		"glade_level": _glade_level,
		"forge_level": _forge_level,
		"highest_unlocked_stage": _current_stage,
		"pre": _pre_score,
		"post": _post_score,
		"mastery_phishing": float(_mastery.get("Phishing", 0.0)),
		"mastery_smishing": float(_mastery.get("Smishing", 0.0)),
		"mastery_vishing": float(_mastery.get("Vishing", 0.0)),
		"mastery_pretexting": float(_mastery.get("Pretexting", 0.0)),
		"mastery_baiting": float(_mastery.get("Baiting", 0.0)),
	}


func _persist(signed_in: bool, pending_password_change: bool, mark_dirty: bool = true) -> void:
	progress_changed.emit()
	var payload := {
		"token": _token,
		"participant_code": _participant_code,
		"signed_in": signed_in,
		"pending_password_change": pending_password_change,
		"display_name": _display_name,
		"materials": _materials,
		"threat_points": _threat_points,
		"current_stage": _current_stage,
		"mastery": _mastery,
		"pre_test_completed": _pre_test_completed,
		"completed_module_ids": _completed_module_ids.duplicate(),
		"pending_pretest_submits": _pending_pretest.duplicate(true),
		"user": _user,
		"points": _points,
		"section": _section,
		"email": _email,
		"full_name": _full_name,
		"status": _status,
		"last_active": _last_active,
		"sessions": _sessions,
		"pre": _pre_score,
		"post": _post_score,
		"tower_level": _tower_level,
		"glade_level": _glade_level,
		"forge_level": _forge_level,
	}
	var file := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not persist session file.")
	else:
		file.store_string(JSON.stringify(payload))
		file.close()
	if _participant_code.is_empty():
		return
	var sqlite_row := {
		"id": _participant_code,
		"name": _full_name if not _full_name.is_empty() else _display_name,
		"section": _section,
		"pre": _pre_score,
		"post": _post_score,
		"sessions": _sessions,
		"points": _points,
		"last_active": StudentDatabase.activity_timestamp(_last_active),
		"technical": bool(_user.get("technical", false)),
		"status": _status,
		"mastery_phishing": float(_mastery.get("Phishing", 0.0)),
		"mastery_smishing": float(_mastery.get("Smishing", 0.0)),
		"mastery_vishing": float(_mastery.get("Vishing", 0.0)),
		"mastery_pretexting": float(_mastery.get("Pretexting", 0.0)),
		"mastery_baiting": float(_mastery.get("Baiting", 0.0)),
		"threat_points": maxi(_threat_points, 0),
		"upgrade_materials": maxi(_materials, 0),
		"highest_unlocked_stage": _current_stage,
		"tower_level": _tower_level,
		"glade_level": _glade_level,
		"forge_level": _forge_level,
		"intervention_status": str(_user.get("interventionStatus", _user.get("intervention_status", "NORMAL"))),
		"requires_password_change": pending_password_change,
		"email": _email,
		"first_name": str(_user.get("firstName", _user.get("first_name", ""))),
		"last_name": str(_user.get("lastName", _user.get("last_name", ""))),
		"middle_initial": str(_user.get("middleInitial", _user.get("middle_initial", ""))),
		"auth_token": _token,
		"signed_in": signed_in,
		"pre_test_completed": _pre_test_completed,
		"module_pretests": JSON.stringify(_completed_module_ids),
		"pending_pretest_submits": JSON.stringify(_pending_pretest),
		"pending_password_change": pending_password_change,
		"display_name": _display_name,
		"needs_cloud_sync": mark_dirty,
	}
	StudentDatabase.upsert_student(sqlite_row)
	if signed_in and mark_dirty:
		SaveService.push_pending_sync()


func _apply_local_pretest(module_id: String, answers: Array) -> bool:
	var current_pl: float = float(_mastery.get(_topic_for_module(module_id), 0.0))
	var graded: Dictionary = PretestBank.grade(module_id, answers, current_pl)
	if not bool(graded.get("ok", false)):
		return false
	var topic := str(graded.get("topic", ""))
	if not topic.is_empty():
		_mastery[topic] = float(graded.get("p_l", current_pl))
		if _user.has("mastery") and typeof(_user["mastery"]) == TYPE_DICTIONARY:
			var user_mastery: Dictionary = _user["mastery"]
			user_mastery[topic] = _mastery[topic]
			_user["mastery"] = user_mastery
	if module_id == PretestBank.MODULE_1_ID:
		_pre_score = int(graded.get("pre_score", _pre_score))
	if not has_module_pretest(module_id):
		_completed_module_ids.append(module_id)
	_pre_test_completed = not _completed_module_ids.is_empty()
	if _user.has("completedModuleIds"):
		_user["completedModuleIds"] = _completed_module_ids.duplicate()
	_user["preTestCompleted"] = _pre_test_completed
	return true


func _apply_remote_pretest(parsed: Dictionary, module_id: String) -> bool:
	# The graded posterior replaces the phone's diagnostic. Later local answers
	# stay in the BKT log and are replayed onto that server value.
	var local_completed: Array = _completed_module_ids.duplicate()
	_set_completed_modules(parsed.get("completedModuleIds", _completed_module_ids))
	for completed: String in local_completed:
		if completed not in _completed_module_ids:
			_completed_module_ids.append(completed)
	if not has_module_pretest(module_id):
		_completed_module_ids.append(module_id)
	_pre_test_completed = not _completed_module_ids.is_empty()
	if parsed.has("pre"):
		_pre_score = int(parsed.get("pre", _pre_score))
	return _adopt_reported_mastery(module_id, parsed.get("mastery", {}))


func _adopt_authoritative_pretest(module_id: String, owner: String) -> bool:
	var parsed: Variant = await _request_json("/api/bkt/state", HTTPClient.METHOD_GET, {}, true)
	if owner != _participant_code or not _signed_in or typeof(parsed) != TYPE_DICTIONARY:
		return false
	var payload: Dictionary = parsed
	if payload.has("error") or payload.has("detail"):
		return false
	if not has_module_pretest(module_id):
		_completed_module_ids.append(module_id)
	_pre_test_completed = true
	return _adopt_reported_mastery(module_id, payload.get("gameplay", {}))


func _adopt_reported_mastery(module_id: String, reported: Variant) -> bool:
	if typeof(reported) != TYPE_DICTIONARY:
		return false
	var skill: String = str(PlayerManager.LEARNING_MODULES.find_key(module_id))
	var raw: Variant = (reported as Dictionary).get(skill, (reported as Dictionary).get(_topic_for_module(module_id)))
	if skill.is_empty() or not (raw is int or raw is float) or not is_finite(float(raw)):
		return false
	var official: float = float(raw)
	var topic: String = _topic_for_module(module_id)
	_mastery[topic] = official
	if _user.has("mastery") and typeof(_user["mastery"]) == TYPE_DICTIONARY:
		var user_mastery: Dictionary = _user["mastery"]
		user_mastery[topic] = official
		_user["mastery"] = user_mastery
	PlayerManager.adopt_official_pretest_mastery(skill, official)
	return true


func _topic_for_module(module_id: String) -> String:
	match module_id:
		"mod_02":
			return "Smishing"
		"mod_03":
			return "Vishing"
		"mod_04":
			return "Pretexting"
		"mod_05":
			return "Baiting"
		_:
			return "Phishing"


static func _is_already_completed_error(payload: Dictionary) -> bool:
	# A validation failure also uses HTTP 400. Only the completion sentence
	# means this module was graded and must not be submitted again.
	# The game API sends it as "error"; "detail" is FastAPI's default shape.
	for key: String in ["error", "detail"]:
		if str(payload.get(key, "")).strip_edges().to_lower() == "pre-test already completed":
			return true
	return false


## The completion reply to a queued pretest is resolved by the retry, so it is not logged as a fault.
static func _is_expected_http_reply(response_code: int, parsed: Variant) -> bool:
	return response_code == 400 and typeof(parsed) == TYPE_DICTIONARY and _is_already_completed_error(parsed)


func _set_pending_pretest(value: Variant) -> void:
	var parsed: Variant = value
	if typeof(value) == TYPE_STRING:
		var text := str(value).strip_edges()
		if text.is_empty():
			_pending_pretest = {}
			return
		parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_pending_pretest = {}
		return
	_pending_pretest = (parsed as Dictionary).duplicate(true)


func _set_completed_modules(value: Variant) -> void:
	var next: Array = []
	var parsed: Variant = value
	if typeof(value) == TYPE_STRING:
		var text := str(value).strip_edges()
		if text.is_empty():
			_completed_module_ids = []
			return
		parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_ARRAY:
		for item in parsed:
			var module_id := str(item)
			if not module_id.is_empty() and not next.has(module_id):
				next.append(module_id)
	elif typeof(parsed) == TYPE_DICTIONARY:
		for key in parsed.keys():
			if bool(parsed[key]):
				var module_id := str(key)
				if not module_id.is_empty() and not next.has(module_id):
					next.append(module_id)
	_completed_module_ids = next


func set_developer_unlocks(raw: Variant) -> void:
	var next: Dictionary = {}
	if typeof(raw) == TYPE_DICTIONARY:
		var source: Dictionary = raw as Dictionary
		for module_key in source.keys():
			var module_id := str(module_key)
			if module_id not in ["mod_01", "mod_02", "mod_03", "mod_04", "mod_05"]:
				continue
			var entry: Variant = source[module_key]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var entry_dict: Dictionary = entry as Dictionary
			var stages: Array[String] = []
			var raw_stages: Variant = entry_dict.get("stages", [])
			if typeof(raw_stages) == TYPE_ARRAY:
				for stage_item in raw_stages:
					var stage_id := str(stage_item)
					if not stage_id.is_empty() and stage_id not in stages:
						stages.append(stage_id)
			next[module_id] = {
				"pretest": bool(entry_dict.get("pretest", false)),
				"test": bool(entry_dict.get("test", false)),
				"stages": stages,
			}
	_developer_unlocks = next
	if not _user.is_empty():
		_user["developerUnlocks"] = _developer_unlocks.duplicate(true)
	developer_unlocks_changed.emit()


func developer_unlocks() -> Dictionary:
	return _developer_unlocks.duplicate(true)


func has_developer_pretest_unlock(module_id: String) -> bool:
	var entry: Dictionary = _developer_unlocks.get(module_id, {})
	return bool(entry.get("pretest", false))


func has_developer_test_unlock(module_id: String) -> bool:
	var entry: Dictionary = _developer_unlocks.get(module_id, {})
	return bool(entry.get("test", false))


func has_developer_stage_unlock(chapter_id: String) -> bool:
	if chapter_id.length() < 6:
		return false
	var module_id: String = chapter_id.left(6)
	var entry: Dictionary = _developer_unlocks.get(module_id, {})
	var stages: Variant = entry.get("stages", [])
	return typeof(stages) == TYPE_ARRAY and (stages as Array).has(chapter_id)
