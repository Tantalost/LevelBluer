extends Node
## Autoload singleton, registered as "SaveService".
## Local JSON is the session source of truth while offline.
## Offline mutations are queued and pushed to the cloud when a request succeeds.

signal cloud_fetch_completed(success: bool)
signal cloud_sync_completed(success: bool)

const DEFAULT_API_BASE := "http://127.0.0.1:8000"
const SYNC_PATH := "/api/progress/sync"
const SYNC_TIMEOUT_SEC := 10.0
const RETRY_SEC := 20.0

var _http_request: HTTPRequest
var _http_fetch: HTTPRequest
var _sync_in_flight: bool = false
var _resync_queued: bool = false
var _sync_generation: int = 0
var _sync_deferred_for_pretest: bool = false
var _fetch_in_flight: bool = false
var _last_fetch_ok: bool = false
var _retry_left: float = 0.0
var _learning_session: String = ""
var _sync_callback: Callable
var _fetch_callback: Callable


func _ready() -> void:
	_http_request = HTTPRequest.new()
	_http_request.timeout = SYNC_TIMEOUT_SEC
	_http_request.use_threads = true
	add_child(_http_request)

	_http_fetch = HTTPRequest.new()
	_http_fetch.timeout = SYNC_TIMEOUT_SEC
	_http_fetch.use_threads = true
	add_child(_http_fetch)
	_learning_session = AuthService.participant_code()
	AuthService.session_changed.connect(_learning_session_changed)
	AuthService.official_pretests_settled.connect(_on_official_pretests_settled)
	set_process(true)


func _process(delta: float) -> void:
	if not AuthService.is_signed_in():
		return
	if not StudentDatabase.has_pending_sync(AuthService.participant_code()) and PlayerManager.learning_events.is_empty():
		return
	_retry_left -= delta
	if _retry_left > 0.0:
		return
	_retry_left = RETRY_SEC
	push_pending_sync()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		push_pending_sync()


func load_local() -> void:
	load_game()
	await get_tree().process_frame


func flush() -> void:
	save_game()
	await get_tree().process_frame


func save_game(sync_cloud: bool = true, defer_cloud: bool = false) -> void:
	var data: Dictionary = PlayerManager.get_save_data()
	var json_string: String = JSON.stringify(data)
	var path: String = _resolve_save_path()
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("[SaveService] Failed to open save file for writing: " + path)
		return
	file.store_string(json_string)
	file.close()
	if not sync_cloud:
		return
	if not defer_cloud:
		print("[SaveService] Game saved successfully. path=", path)
	if AuthService.is_signed_in():
		StudentDatabase.mark_needs_sync(AuthService.participant_code())
		PlayerManager.accept_local_progress_write()
		# Frequent mission counters may wait for the retry timer, but a previous
		# upload must not acknowledge a newer local snapshot as already synced.
		if defer_cloud and _sync_in_flight:
			_resync_queued = true
	if defer_cloud:
		return
	_sync_to_cloud()


# Only remove known obsolete fields. Preserve unknown fields from newer clients.
func _strip_retired_fields(data: Dictionary) -> bool:
	var changed: bool = false
	for key: String in ["unlocked_towers", "tech_ranks", "has_stateful_inspection", "tower_level"]:
		if data.erase(key):
			changed = true
	if data.get("student") is Dictionary and (data.student as Dictionary).erase("tower_level"):
		changed = true
	return changed


func _migrate_snapshot(path: String, data: Dictionary) -> void:
	var target: String = ProjectSettings.globalize_path(path)
	var temporary: String = target + ".migrating"
	var file: FileAccess = FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_warning("[SaveService] Migration deferred. Could not create temporary file.")
		return
	file.store_string(JSON.stringify(data, "", true, true))
	file.flush()
	var result: Error = file.get_error()
	file.close()
	if result != OK or DirAccess.rename_absolute(temporary, target) != OK:
		DirAccess.remove_absolute(temporary)
		push_warning("[SaveService] Could not migrate save. Retrying on next load.")


func load_game(mark_upload_ready: bool = true) -> bool:
	var path: String = _resolve_save_path()
	if not FileAccess.file_exists(path):
		print("[SaveService] No save file found. Starting fresh. path=", path)
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("[SaveService] Failed to open save file for reading: " + path)
		return false
	var json_string: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	var error: Error = json.parse(json_string)
	if error != OK:
		push_error("[SaveService] JSON Parse Error in save file: " + path)
		return false
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		push_error("[SaveService] Save root is not a Dictionary: " + path)
		return false
	var parsed: Dictionary = data as Dictionary
	if not _looks_like_save(parsed):
		push_error("[SaveService] Save file is not a player snapshot: " + path)
		return false
	if _strip_retired_fields(parsed):
		_migrate_snapshot(path, parsed)
	PlayerManager.apply_save_data(parsed)
	if mark_upload_ready:
		PlayerManager.note_existing_local_save()
	print("[SaveService] Save loaded successfully. path=", path)
	return true


func fetch_cloud_save() -> void:
	if not AuthService.is_signed_in():
		_finish_fetch(false)
		return
	# Guest memory and a fresh reset are not an account snapshot. Fetch only
	# after this participant is hydrated, and POST only when that snapshot
	# came from their own file or a later local change.
	if not PlayerManager.has_hydrated_account():
		_finish_fetch(false)
		return
	# A verified snapshot may upload. Anything else, including a legacy file,
	# has to read cloud before a POST.
	if PlayerManager.can_upload_progress() and not PlayerManager.needs_cloud_reconcile():
		if StudentDatabase.has_pending_sync(AuthService.participant_code()) or not PlayerManager.learning_events.is_empty():
			push_pending_sync()
		_finish_fetch(false)
		return
	_begin_cloud_fetch()


func _begin_cloud_fetch() -> void:
	if _fetch_in_flight:
		return
	var token: String = AuthService.auth_token()
	if token.is_empty() or _http_fetch == null:
		PlayerManager.note_cloud_fetch_failed()
		_finish_fetch(false)
		return

	var url: String = _api_base() + SYNC_PATH
	var headers: PackedStringArray = [
		"Authorization: Bearer " + token,
	]
	_fetch_in_flight = true
	_fetch_callback = _on_fetch_completed.bind(AuthService.participant_code())
	_http_fetch.request_completed.connect(_fetch_callback, CONNECT_ONE_SHOT)
	var error: Error = _http_fetch.request(url, headers, HTTPClient.METHOD_GET)
	if error != OK:
		_http_fetch.request_completed.disconnect(_fetch_callback)
		push_warning("[SaveService] Failed to initiate cloud fetch. error=" + str(error))
		PlayerManager.note_cloud_fetch_failed()
		_finish_fetch(false)


func wait_for_cloud_fetch() -> bool:
	if _fetch_in_flight:
		return await cloud_fetch_completed
	return _last_fetch_ok


func _on_fetch_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	request_owner: String,
) -> void:
	if not AuthService.is_signed_in() or request_owner != AuthService.participant_code():
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		push_warning("[SaveService] Cloud fetch failed or offline. response_code=" + str(response_code))
		PlayerManager.note_cloud_fetch_failed()
		_finish_fetch(false)
		return

	var json_string: String = body.get_string_from_utf8()
	if json_string.strip_edges().is_empty() or json_string.strip_edges() == "null":
		print("[SaveService] Server confirmed that no cloud save exists.")
		load_game()
		var upload_local: bool = PlayerManager.has_unconfirmed_local_writes() or PlayerManager.can_upload_progress()
		PlayerManager.confirm_cloud_empty(upload_local)
		if upload_local:
			save_game(false)
			push_pending_sync()
		_finish_fetch(true)
		return

	var save_dict: Dictionary = _extract_save_dict(json_string)
	if save_dict.is_empty():
		push_warning("[SaveService] Cloud response was not a player snapshot.")
		PlayerManager.note_cloud_fetch_failed()
		_finish_fetch(false)
		return
	if save_dict.get("developer_unlocks") is Dictionary:
		AuthService.set_developer_unlocks(save_dict.get("developer_unlocks", {}))
		save_dict.erase("developer_unlocks")
	if PlayerManager.needs_cloud_reconcile():
		PlayerManager.reconcile_cloud_snapshot(save_dict)
		save_game()
		_finish_fetch(true)
		return
	# An older server may return only the score. Retain this account's matching
	# missed-item evidence rather than turning a targeted route into six lessons.
	save_dict["pretest_baselines"] = PretestBank.merge_baselines(save_dict.get("pretest_baselines", {}), PlayerManager.pretest_baselines)
	PlayerManager.apply_save_data(save_dict)
	PlayerManager.note_downloaded_cloud_baseline()
	save_game(false)
	print("[SaveService] Cloud save downloaded and stored without upload.")
	_finish_fetch(true)


func _extract_save_dict(json_string: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(json_string) != OK:
		return {}
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var parsed: Dictionary = data as Dictionary
	var payload: Variant = parsed.get("payload", parsed)
	if typeof(payload) != TYPE_DICTIONARY:
		return {}
	var save_dict: Dictionary = payload as Dictionary
	if not _looks_like_save(save_dict):
		return {}
	_strip_retired_fields(save_dict)
	return save_dict


func _looks_like_save(data: Dictionary) -> bool:
	return data.has("mastery_matrix") or data.has("mock_max_stage_cleared")


func _finish_fetch(success: bool) -> void:
	_fetch_in_flight = false
	_last_fetch_ok = success
	cloud_fetch_completed.emit(success)


func hold_progress_for_official_pretest() -> void:
	_defer_progress_for_official_pretest()


func _defer_progress_for_official_pretest() -> void:
	_sync_deferred_for_pretest = true
	_resync_queued = false
	if not _sync_in_flight or _http_request == null:
		return
	# A snapshot already on the wire can still be rejected by the server once
	# the graded pretest commits. Cancelling stops the ones that have not left.
	_http_request.cancel_request()


func _on_official_pretests_settled() -> void:
	_sync_deferred_for_pretest = false
	push_pending_sync()


func push_pending_sync() -> void:
	if AuthService.has_unresolved_official_pretest():
		_defer_progress_for_official_pretest()
		AuthService.flush_pending_pretests()
		return
	# A failed read must be retried before any POST. Uploading now would
	# replace cloud progress this device has not seen.
	if PlayerManager.cloud_baseline_unconfirmed() or PlayerManager.needs_cloud_reconcile():
		if PlayerManager.has_hydrated_account():
			_begin_cloud_fetch()
		return
	_sync_to_cloud()


func _sync_to_cloud() -> void:
	if not AuthService.is_signed_in():
		return
	if AuthService.has_unresolved_official_pretest():
		_defer_progress_for_official_pretest()
		return
	if not PlayerManager.can_upload_progress():
		if PlayerManager.has_hydrated_account() and (PlayerManager.cloud_baseline_unconfirmed() or PlayerManager.needs_cloud_reconcile()):
			_begin_cloud_fetch()
		return
	var token: String = AuthService.auth_token()
	if token.is_empty():
		return
	if _http_request == null:
		return
	if _sync_in_flight:
		_resync_queued = true
		return

	var data: Dictionary = PlayerManager.get_save_data()
	# This hold is local protection against a stale download. The server copy
	# must not make another device keep an old posterior.
	data.erase("official_mastery_hold")
	data["learning_events"] = PlayerManager.learning_events.slice(0, 100)
	data["student"] = AuthService.cloud_sync_payload()
	data["module_pretests"] = AuthService.completed_module_pretest_ids()
	# A 200 does not prove the next GET returns this write. The local file keeps
	# the answer log until a fetched snapshot already shows those posteriors.
	# The stored blob itself has no replayable log.
	data["unconfirmed_bkt_log"] = []
	var json_string: String = JSON.stringify(data)
	var url: String = _api_base() + SYNC_PATH
	var headers: PackedStringArray = [
		"Content-Type: application/json",
		"Authorization: Bearer " + token,
	]

	_sync_in_flight = true
	_sync_generation = PlayerManager.pretest_sync_generation()
	var uploaded_other: int = int(data.get("credits", 0)) - PlayerManager.StoryRewards.total(data.get("story_paid", {}))
	_sync_callback = _on_sync_completed.bind(AuthService.participant_code(), uploaded_other)
	_http_request.request_completed.connect(_sync_callback, CONNECT_ONE_SHOT)
	var error: Error = _http_request.request(url, headers, HTTPClient.METHOD_POST, json_string)
	if error != OK:
		_http_request.request_completed.disconnect(_sync_callback)
		_sync_in_flight = false
		_retry_left = RETRY_SEC
		StudentDatabase.mark_needs_sync(AuthService.participant_code())
		push_warning("[SaveService] Failed to initiate cloud sync. error=" + str(error))


func _on_sync_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	request_owner: String,
	uploaded_other: Variant = null,
) -> void:
	if not AuthService.is_signed_in() or request_owner != AuthService.participant_code():
		return
	_sync_in_flight = false
	var accepted_generation: bool = _sync_generation == PlayerManager.pretest_sync_generation()
	var ok: bool = result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300
	if result != HTTPRequest.RESULT_SUCCESS:
		push_warning("[SaveService] Cloud sync skipped (offline or network error). result=" + str(result))
		StudentDatabase.mark_needs_sync(AuthService.participant_code())
		_retry_left = RETRY_SEC
	elif ok:
		var response: Variant = JSON.parse_string(body.get_string_from_utf8())
		if response is Dictionary and response.get("developer_unlocks") is Dictionary:
			AuthService.set_developer_unlocks(response.get("developer_unlocks", {}))
		if response is Dictionary and response.get("story_paid") is Dictionary:
			PlayerManager.accept_story_receipt(response.story_paid, uploaded_other)
		if accepted_generation and response is Dictionary and response.get("acknowledged_events", []) is Array:
			PlayerManager.acknowledge_learning_events(response.get("acknowledged_events", []))
		save_game(false)
		# A response that started before official grading does not prove the
		# graded posterior was uploaded. The local queue and hold stay pending.
		if not accepted_generation or not PlayerManager.learning_events.is_empty() or PlayerManager.has_official_mastery_hold():
			StudentDatabase.mark_needs_sync(AuthService.participant_code())
			ok = false
		print("[SaveService] Cloud sync successful.")
		if not _resync_queued and ok:
			StudentDatabase.mark_synced(AuthService.participant_code())
		_retry_left = RETRY_SEC
	else:
		push_warning("[SaveService] Cloud sync failed. Code: " + str(response_code))
		if response_code == 409:
			PlayerManager.note_cloud_fetch_failed()
			_begin_cloud_fetch.call_deferred()
		StudentDatabase.mark_needs_sync(AuthService.participant_code())
		_retry_left = RETRY_SEC
	cloud_sync_completed.emit(ok)

	if _resync_queued:
		_resync_queued = false
		# Fetch first when the graded posterior still has to win over a stale snapshot.
		if not AuthService.has_unresolved_official_pretest():
			push_pending_sync.call_deferred()


func _api_base() -> String:
	return str(ProjectSettings.get_setting("levelblue/api_base_url", DEFAULT_API_BASE)).trim_suffix("/")


func _resolve_save_path() -> String:
	var user_id: String = "guest"
	if AuthService.is_signed_in():
		var raw_id: String = AuthService.participant_code().strip_edges()
		var safe_id: String = raw_id.validate_filename()
		if not safe_id.is_empty():
			user_id = safe_id
	return "user://player_save_" + user_id + ".json"


func _learning_session_changed(_signed_in: bool) -> void:
	var current: String = AuthService.participant_code() if AuthService.is_signed_in() else ""
	if current == _learning_session:
		return
	_learning_session = current
	_http_request.cancel_request()
	_http_fetch.cancel_request()
	if _sync_callback.is_valid() and _http_request.request_completed.is_connected(_sync_callback):
		_http_request.request_completed.disconnect(_sync_callback)
	if _fetch_callback.is_valid() and _http_fetch.request_completed.is_connected(_fetch_callback):
		_http_fetch.request_completed.disconnect(_fetch_callback)
	_sync_in_flight = false
	_resync_queued = false
	_retry_left = RETRY_SEC
	_finish_fetch(false)
