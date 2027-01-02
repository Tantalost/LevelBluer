extends Node
signal avatar_changed
signal handler_appearance_changed
signal progress_changed
const Avatars = preload("res://src/ui/screens/profile/avatar_portrait.gd")
const Remediation: GDScript = preload("res://src/gameplay/decision/stage_remediation.gd")
var remediation_state: Dictionary = {"sessions": []}
var profile_card: Dictionary = Avatars.card_choices({})
var selected_avatar_id: String = "byte_bot"
var selected_frame_id: String = ""
var selected_badge_id: String = ""
var appearance_updated_at_ms: int = 0
## Companion appearance, never the student's gender or a learning record.
var handler_appearance: String = "original"
var handler_appearance_updated_at_ms: int = 0
var handler_choice_pending: bool = false
## Autoload singleton, registered as "PlayerManager".
## Lesson progress is persisted per signed-in participant.

const P_GUESS: float = 0.2
const P_SLIP: float = 0.1
const P_TRANSIT: float = 0.1
const DEFAULT_MASTERY: float = 0.10
const MIN_MASTERY: float = 0.01
const MAX_MASTERY: float = 0.99
const MAX_WRONG_DROP: float = 0.10
const AT_RISK_MASTERY: float = 0.40
const PROFICIENT_MASTERY: float = 0.70
const LESSON_CHECKPOINT_QUESTIONS: int = 25
const LESSON_CHECKPOINT_PASS: int = 20
const ALL_MODULES_LESSON := "mod1_all"
const _OFFICIAL_SKILLS: PackedStringArray = [
	"phishing",
	"smishing",
	"vishing",
	"pretexting",
	"baiting",
]

var mastery_matrix: Dictionary = {
	"phishing": DEFAULT_MASTERY,
}
var unlocked_skills: Array[String] = []
## Both keyed by the canonical "module_id:stage_id" string (see
## stage_progress_key()) — e.g. "mod_01:1" and "mod_02:1" never collide.
## Never key either of these by raw stage number alone.
var locked_stages: Dictionary = {}
var cleared_stages: Dictionary = {}
var completed_lessons: Array[String] = []
var lesson_progress: Dictionary = {}
## Explicit completed lesson keys; legacy lesson_progress retains its contiguous prefix.
var lesson_completions: Dictionary = {}
var lesson_post_quiz_scores: Dictionary = {}
var lesson_quiz_responses: Dictionary = {}
## One resumable mini attempt and bounded rotation history per lesson.
var lesson_quiz_sessions: Dictionary = {}
## One first-response audit per practice-bank item; bounded by the authored bank.
var practice_responses: Dictionary = {}
var mission_progress: Dictionary = {}
var pretest_baselines: Dictionary = {}
var purchased_items: Array[String] = []
## Per-module progression ceiling: max_stage_cleared_by_module["mod_01"] is
## the highest stage cleared in Module 1, independent of every other module.
## Absent means "no clears recorded yet" — see max_stage_cleared().
var max_stage_cleared_by_module: Dictionary = {}
var credits: int = 0
## Separate cosmetic wallet. No Solo reward or OS-switch path may credit it.
## PvP settlement is not implemented yet; do not grant local participation rewards.
var pvp_tokens: int = 0

const STORE_ITEMS: Array[Dictionary] = [
	{"id": "t1", "name": "Assault Frame", "price": 500, "category": "FEATURED", "slot": "frame", "art": "frame", "color": "4FE0D4", "description": "An angular cyan frame around your profile picture."},
	{"id": "t2", "name": "Recon Drone", "price": 350, "category": "FEATURED", "slot": "badge", "art": "drone", "color": "4F8CFF", "description": "A recon drone badge worn on your profile picture."},
	{"id": "t3", "name": "Ghost Cloak", "price": 1200, "category": "FEATURED", "slot": "badge", "art": "cloak", "color": "B09AFF", "description": "A hooded operative badge worn on your profile picture."},
	{"id": "b1", "name": "Gold Frame", "price": 300, "category": "BORDERS", "slot": "frame", "art": "frame", "color": "FFB648", "description": "A gold profile frame with pixel-cut corners."},
	{"id": "b2", "name": "Shadow Border", "price": 600, "category": "BORDERS", "slot": "frame", "art": "frame", "color": "B09AFF", "description": "A dark profile frame edged with violet light."},
]
var module_1_complete: bool = false
var seen_module_intros: Array[String] = []
var tutorial_complete: bool = false
var tutorial_skipped: bool = false
## Presentation-only, per-account onboarding snapshot. Never learning evidence.
var onboarding_state: Dictionary = {}
## Story chapters are separate from legacy stages, onboarding and graded BKT.
var chapter_progress: Dictionary = {}
const SurveyChapter: GDScript = preload("res://src/gameplay/decision/survey_chapter.gd")
const AdvisorChapter: GDScript = preload("res://src/gameplay/decision/advisor_chapter.gd")
const PayoutChapter: GDScript = preload("res://src/gameplay/decision/payout_chapter.gd")
const PrizeChapter: GDScript = preload("res://src/gameplay/decision/prize_chapter.gd")
const ConfrontationChapter: GDScript = preload("res://src/gameplay/decision/confrontation_chapter.gd")
const DeliveryChapter: GDScript = preload("res://src/gameplay/decision/delivery_chapter.gd")
const WalletCodeChapter: GDScript = preload("res://src/gameplay/decision/wallet_code_chapter.gd")
const FamiliarNameChapter: GDScript = preload("res://src/gameplay/decision/familiar_name_chapter.gd")
const RecoveryPressureChapter: GDScript = preload("res://src/gameplay/decision/recovery_pressure_chapter.gd")
const KeepCodeChapter: GDScript = preload("res://src/gameplay/decision/keep_code_chapter.gd")
const HelpfulCallerChapter: GDScript = preload("res://src/gameplay/decision/helpful_caller_chapter.gd")
const KnownDetailsChapter: GDScript = preload("res://src/gameplay/decision/known_details_chapter.gd")
const DontHangUpChapter: GDScript = preload("res://src/gameplay/decision/dont_hang_up_chapter.gd")
const SafeCallbackChapter: GDScript = preload("res://src/gameplay/decision/safe_callback_chapter.gd")
const VoiceControlChapter: GDScript = preload("res://src/gameplay/decision/voice_control_chapter.gd")
const HereToHelpChapter: GDScript = preload("res://src/gameplay/decision/here_to_help_chapter.gd")
const ConsistentStoryChapter: GDScript = preload("res://src/gameplay/decision/consistent_story_chapter.gd")
const ExceptionChapter: GDScript = preload("res://src/gameplay/decision/exception_chapter.gd")
const RealOfficeChapter: GDScript = preload("res://src/gameplay/decision/real_office_chapter.gd")
const MaskHoldsChapter: GDScript = preload("res://src/gameplay/decision/mask_holds_chapter.gd")
const GiftChapter: GDScript = preload("res://src/gameplay/decision/gift_for_club_chapter.gd")
const PreviewHelper: GDScript = preload("res://src/gameplay/decision/just_open_it_chapter.gd")
const EveryoneHasIt: GDScript = preload("res://src/gameplay/decision/everyone_has_it_chapter.gd")
const FourConnections: GDScript = preload("res://src/gameplay/decision/four_connections_chapter.gd")
const CloseConnection: GDScript = preload("res://src/gameplay/decision/close_connection_chapter.gd")
var chapter_replays: Dictionary = {}

func story_definition(id: String) -> GDScript:
	if id == CloseConnection.ID: return CloseConnection
	if id == FourConnections.ID: return FourConnections
	if id == EveryoneHasIt.ID: return EveryoneHasIt
	if id == PreviewHelper.ID: return PreviewHelper
	if id == GiftChapter.ID: return GiftChapter
	if id == MaskHoldsChapter.ID: return MaskHoldsChapter
	if id == RealOfficeChapter.ID: return RealOfficeChapter
	if id == ExceptionChapter.ID: return ExceptionChapter
	if id == ConsistentStoryChapter.ID: return ConsistentStoryChapter
	if id == HereToHelpChapter.ID: return HereToHelpChapter
	if id == VoiceControlChapter.ID: return VoiceControlChapter
	if id == SafeCallbackChapter.ID: return SafeCallbackChapter
	if id == DontHangUpChapter.ID: return DontHangUpChapter
	if id == KnownDetailsChapter.ID: return KnownDetailsChapter
	if id == HelpfulCallerChapter.ID: return HelpfulCallerChapter
	if id == DeliveryChapter.ID: return DeliveryChapter
	if id == WalletCodeChapter.ID: return WalletCodeChapter
	if id == FamiliarNameChapter.ID: return FamiliarNameChapter
	if id == RecoveryPressureChapter.ID: return RecoveryPressureChapter
	if id == KeepCodeChapter.ID: return KeepCodeChapter
	return {"mod_01_ch_01":SurveyChapter, "mod_01_ch_02":AdvisorChapter, "mod_01_ch_03":PayoutChapter, "mod_01_ch_04":PrizeChapter, "mod_01_ch_05":ConfrontationChapter}.get(id)

func authored_story_ids() -> PackedStringArray:
	return [SurveyChapter.ID, AdvisorChapter.ID, PayoutChapter.ID, PrizeChapter.ID, ConfrontationChapter.ID, DeliveryChapter.ID, WalletCodeChapter.ID, FamiliarNameChapter.ID, RecoveryPressureChapter.ID, KeepCodeChapter.ID, HelpfulCallerChapter.ID, KnownDetailsChapter.ID, DontHangUpChapter.ID, SafeCallbackChapter.ID, VoiceControlChapter.ID, HereToHelpChapter.ID, ConsistentStoryChapter.ID, ExceptionChapter.ID, RealOfficeChapter.ID, MaskHoldsChapter.ID, GiftChapter.ID, PreviewHelper.ID, EveryoneHasIt.ID, FourConnections.ID, CloseConnection.ID]

func story_unlocked(id: String) -> bool:
	if id not in authored_story_ids(): return false
	# Existing started chapters remain resumable after the prerequisite update.
	if not (chapter_progress.get(id, {}) as Dictionary).is_empty(): return true
	if not story_access_reason(id).is_empty(): return false
	return true

func story_access_reason(id: String) -> String:
	var ids: PackedStringArray = authored_story_ids()
	var position: int = ids.find(id)
	if position < 0: return "IN DEVELOPMENT"
	if AuthService.has_demo_access(): return ""
	if not (chapter_progress.get(id, {}) as Dictionary).is_empty(): return ""
	var module_id: String = "mod_%02d" % (position / 5 + 1)
	if AuthService.has_developer_stage_unlock(id) and AuthService.has_module_pretest(module_id):
		return ""
	if position > 0 and not bool(chapter_progress.get(ids[position - 1], {}).get("completed", false)):
		return "FINISH PREVIOUS STORY CHAPTER"
	var chapter: int = position % 5
	if not can_access_lesson_module(module_id): return "CLEAR PREVIOUS LEARNING MODULE"
	if chapter < 4:
		return "" if lesson_cleared(module_id, chapter) else "COMPLETE LESSON %d" % (chapter + 1)
	if not lesson_cleared(module_id, 4) or not lesson_cleared(module_id, 5): return "COMPLETE LESSONS 5 AND 6"
	return "" if module_academically_cleared(module_id) else "PASS MODULE CHECKPOINT"

func story_checkpoint(id: String, is_replay: bool) -> Dictionary:
	return (chapter_replay_progress if id == SurveyChapter.ID else chapter_replays.get(id, {})) if is_replay else chapter_progress.get(id, {})
const StoryPerks: GDScript = preload("res://src/gameplay/decision/story_perks.gd")
var owned_perks: Array[String] = ["recap"]
var perk_loadout: Array[String] = []
var perk_attempts: Array[Dictionary] = []
var chapter_replay_progress: Dictionary = {}
## Fixed, one-time story awards. Objective claims also represent earned stars.
const StoryRewards: GDScript = preload("res://src/gameplay/decision/story_rewards.gd")
var story_performance: Dictionary = {}
var story_paid: Dictionary = {}
var _story_paid_basis: Dictionary = {}
var _story_other_cloud_basis: Variant = null
var story_economy_version: int = 2
var story_reward_claims: Dictionary = {}
var _story_reward_basis: Dictionary = {}
var _story_reward_cloud_receipt: String = ""

func story_stars(chapter_id: String) -> Array[String]:
	var result: Array[String] = []
	var entry: Dictionary = story_performance.get(chapter_id, {})
	for id: String in StoryRewards.ids(chapter_id):
		if entry.get("objectives", {}).has(id) or story_reward_claims.has(chapter_id + ":" + id): result.append(id)
	return result

func _settle_story_rewards(chapter_id: String, valid: Dictionary) -> void:
	if chapter_id not in StoryRewards.IDS or not valid.get("completed", false): return
	var entry: Dictionary = story_performance.get(chapter_id, {"completion":{}, "objectives":{}})
	var candidate: Dictionary = StoryRewards.proof(valid)
	if entry.completion.is_empty() or StoryRewards.base(chapter_id, valid) > StoryRewards.base(chapter_id, entry.completion): entry.completion = candidate
	for id: String in StoryRewards.earned(chapter_id, valid):
		if not entry.objectives.has(id): entry.objectives[id] = candidate
	story_performance[chapter_id] = entry
	if not AuthService.is_signed_in():
		var before: int = StoryRewards.total(story_paid)
		story_paid = StoryRewards.join_paid(story_paid, story_entitlements())
		credits += StoryRewards.total(story_paid) - before

func story_entitlements() -> Dictionary:
	var result: Dictionary = story_paid.duplicate(true)
	for chapter: String in story_performance:
		if chapter not in StoryRewards.IDS: continue
		var entry: Dictionary = story_performance[chapter]
		var paid: Dictionary = result.get(chapter, {"base":0, "stars":0, "unknown":false})
		if paid.unknown: continue
		paid.base = maxi(paid.base, StoryRewards.base(chapter, entry.get("completion", {})))
		paid.stars = maxi(paid.stars, mini(75, story_stars(chapter).size() * 25))
		result[chapter] = paid
	return result

func story_reward_summary(chapter: String) -> String:
	var due: Dictionary = story_entitlements().get(chapter, {"base":0, "stars":0})
	var paid: Dictionary = story_paid.get(chapter, {"base":0, "stars":0})
	var pending: int = maxi(0, due.base + due.stars - paid.base - paid.stars)
	return "Completion / report: %d CR · Objectives: %d CR\nConfirmed: %d CR · Pending sync: %d CR" % [due.base, due.stars, paid.base + paid.stars, pending]

func accept_story_receipt(receipt: Dictionary, uploaded_other: Variant = null) -> void:
	var before: int = StoryRewards.total(story_paid)
	story_paid = StoryRewards.join_paid(story_paid, receipt)
	var gain: int = StoryRewards.total(story_paid) - before
	credits += gain
	if _wallet_basis_known:
		_wallet_basis_credits += gain
		_story_paid_basis = StoryRewards.join_paid(_story_paid_basis, receipt)
	# Remember the acknowledged request, not the current wallet: the player
	# may have spent or earned more while that request was in flight.
	if (uploaded_other is int or uploaded_other is float) and is_finite(float(uploaded_other)):
		_story_other_cloud_basis = int(uploaded_other)
	progress_changed.emit()

func _migrate_story_rewards(data: Dictionary) -> void:
	story_paid = StoryRewards.clean_paid(data.get("story_paid", {}))
	_story_paid_basis = StoryRewards.clean_paid(data.get("story_paid_basis", data.get("story_paid", {})))
	var residual: Variant = data.get("story_other_cloud_basis")
	_story_other_cloud_basis = int(residual) if (residual is int or residual is float) and is_finite(float(residual)) else null
	story_performance = {}
	var claims: Variant = data.get("story_performance", {})
	if claims is Dictionary:
		for chapter: String in StoryRewards.IDS:
			if not claims.get(chapter) is Dictionary: continue
			var entry: Dictionary = claims[chapter]
			var cleaned: Dictionary = {"completion":{}, "objectives":{}}
			if entry.get("completion") is Dictionary: cleaned.completion = StoryRewards.proof(entry.completion)
			if entry.get("objectives") is Dictionary:
				for id: String in StoryRewards.ids(chapter):
					if entry.objectives.get(id) is Dictionary: cleaned.objectives[id] = StoryRewards.proof(entry.objectives[id])
			story_performance[chapter] = cleaned
	if data.get("story_economy_version", 0) == 2: return
	var chapters: Dictionary = data.get("chapter_progress", {}) if data.get("chapter_progress") is Dictionary else {}
	for chapter: String in StoryRewards.IDS:
		var state: Dictionary = chapters.get(chapter, {})
		if not state.get("completed", false): continue
		var old_reward: int = StoryRewards.number(state.get("reward", 0), 125)
		var bonus: int = StoryRewards.number(state.get("star_bonus_awarded", 0), 75)
		if chapter == StoryRewards.IDS[0]: bonus = maxi(bonus, story_stars(chapter).size() * 25)
		story_paid[chapter] = {"base":100, "stars":maxi(bonus, maxi(0, old_reward - 100)), "unknown":old_reward not in [100,125]}
	story_economy_version = 2

func _clean_story_claims(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if raw is Dictionary:
		for id: String in ["clear", "sort", "highlight", "capture"]:
			var key: String = SurveyChapter.ID + ":" + id
			if raw.get(key, false) == true: result[key] = true
	return result

func _story_claim_value(claims: Dictionary) -> int:
	var total: int = 0
	for key: String in claims:
		total += SurveyChapter.BASE_REWARD if key.ends_with(":clear") else SurveyChapter.STAR_CREDITS
	return total


func purchase_perk(id: String, persist: bool = true) -> bool:
	if id not in StoryPerks.IDS or id in owned_perks: return false
	var price: int = int(StoryPerks.DATA[id].cost)
	if credits < price: return false
	credits -= price
	owned_perks.append(id)
	if persist: SaveService.save_game()
	return true

func equip_perk(id: String, persist: bool = true) -> bool:
	if id not in owned_perks: return false
	if id in perk_loadout: perk_loadout.erase(id)
	elif perk_loadout.size() < 2: perk_loadout.append(id)
	else: return false
	if persist: SaveService.save_game()
	return true

func story_loadout(chapter: String, replay: bool) -> Array[String]:
	var saved: Dictionary = story_checkpoint(chapter, replay)
	if not saved.is_empty() and not saved.get("completed", false):
		return StoryPerks.ids(saved.get("perk_run", {}).get("loadout", []), 2)
	var result: Array[String] = []
	for id: String in perk_loadout:
		if StoryPerks.restriction(id, chapter).is_empty(): result.append(id)
	return result

## Validate both sides of a swap before spending credits. Persist it in one save.
func change_story_slot(chapter: String, replay: bool, current: String, replacement: String, persist: bool = true) -> bool:
	if not chapter.is_empty() and not story_unlocked(chapter): return false
	var saved: Dictionary = story_checkpoint(chapter, replay)
	var resume: bool = not saved.is_empty() and not saved.get("completed", false)
	var run: Dictionary = saved.get("perk_run", {}) if resume else {}
	var equipped: Array[String] = story_loadout(chapter, replay)
	if current.is_empty():
		if equipped.size() >= 2 or replacement.is_empty(): return false
	elif current not in equipped or run.get("uses", {}).has(current): return false
	if not replacement.is_empty():
		if replacement not in StoryPerks.IDS or replacement in equipped or run.get("uses", {}).has(replacement): return false
		if not StoryPerks.restriction(replacement, chapter, str(saved.get("phase", "")) if resume else "").is_empty(): return false
		if replacement not in owned_perks and not purchase_perk(replacement, false): return false
	if replacement.is_empty(): equipped.erase(current)
	elif current.is_empty(): equipped.append(replacement)
	else: equipped[equipped.find(current)] = replacement
	if resume:
		if run.is_empty():
			run = StoryPerks.new_run(learning_id(), equipped, replay, false, chapter)
			saved["perk_run"] = run
		run.loadout = equipped
		for attempt: Dictionary in perk_attempts:
			if attempt.id == run.id: attempt.loadout = equipped.duplicate()
	else:
		perk_loadout = equipped
	if persist: SaveService.save_game()
	return true

func begin_survey_attempt(is_replay: bool, persist: bool = true) -> Dictionary:
	return begin_story_attempt(SurveyChapter.ID, is_replay, persist)

func begin_story_attempt(chapter_id: String, is_replay: bool, persist: bool = true) -> Dictionary:
	var definition: GDScript = story_definition(chapter_id)
	if definition == null or not story_unlocked(chapter_id): return {}
	var raw: Dictionary = story_checkpoint(chapter_id, is_replay)
	if is_replay and raw.get("completed", false): raw = {}
	var snapshot: Dictionary = definition.clean(raw)
	if (snapshot.get("perk_run", {}) as Dictionary).is_empty() and not snapshot.get("completed", false):
		var starting_loadout: Array[String] = []
		if raw.is_empty(): starting_loadout = story_loadout(chapter_id, is_replay)
		snapshot["perk_run"] = StoryPerks.new_run(learning_id(), starting_loadout, is_replay, raw.is_empty(), chapter_id)
	save_story_attempt(snapshot, is_replay, persist, chapter_id)
	return snapshot

func save_story_attempt(snapshot: Dictionary, is_replay: bool, persist: bool = true, chapter_id: String = "mod_01_ch_01") -> void:
	var definition: GDScript = story_definition(chapter_id)
	if definition == null or not story_unlocked(chapter_id): return
	var credits_before: int = credits
	var valid: Dictionary = definition.clean(snapshot)
	var prior_attempt: Dictionary = story_checkpoint(chapter_id, is_replay)
	if chapter_id in StoryRewards.IDS and prior_attempt.get("perk_run", {}).get("id", "") == valid.get("perk_run", {}).get("id", ""):
		for objective: String in prior_attempt.get("star_blocked", []): StoryRewards.block(valid, chapter_id, objective)
	_settle_story_rewards(chapter_id, valid)
	if chapter_id == SurveyChapter.ID:
		var previous: Dictionary = story_checkpoint(chapter_id, is_replay)
		# A resumed attempt cannot clear its own failed objectives.
		if previous.get("perk_run", {}).get("id", "") == valid.get("perk_run", {}).get("id", ""):
			for id: String in previous.get("star_blocked", []): SurveyChapter.block_star(valid, id)
		if not is_replay:
			save_chapter(valid, chapter_id, false)
			valid = (chapter_progress.get(chapter_id, valid) as Dictionary).duplicate(true)
	var run: Dictionary = valid.get("perk_run", {})
	if not run.is_empty():
		# Preserve pre-perk hint evidence across migration and ledger reloads.
		if valid.hint_used: run["builtin_hints"] = maxi(1, int(run.get("builtin_hints", 0)))
		run["completed"] = bool(valid.completed)
		if run.completed and float(run.finished_at) == 0.0: run.finished_at = Time.get_unix_time_from_system()
		run["assist_status"] = StoryPerks.status(run, valid.hint_used)
		run["mistakes"] = valid.mistakes
		run["coins_awarded"] = maxi(0, credits - credits_before) if chapter_id in StoryRewards.IDS else (int(valid.reward) if valid.completed and not is_replay else 0)
		if chapter_id in StoryRewards.IDS:
			run["reward_entitlement"] = story_entitlements().get(chapter_id, {}).duplicate(true)
			run["reward_pending"] = AuthService.is_signed_in()
		var found: bool = false
		for index: int in perk_attempts.size():
			if perk_attempts[index].id == run.id:
				if not perk_attempts[index].get("completed", false): perk_attempts[index] = run.duplicate(true)
				found = true
				break
		if not found: perk_attempts.append(run.duplicate(true))
	if is_replay:
		if chapter_id == SurveyChapter.ID: chapter_replay_progress = valid
		else: chapter_replays[chapter_id] = valid
		if persist: SaveService.save_game()
	elif chapter_id == SurveyChapter.ID:
		if persist: SaveService.save_game(true, not bool(valid.completed))
	else: save_chapter(valid, chapter_id, persist)

func save_survey_chapter(snapshot: Dictionary, persist: bool = true) -> void:
	save_chapter(snapshot, SurveyChapter.ID, persist)

func save_chapter(snapshot: Dictionary, chapter_id: String, persist: bool = true) -> void:
	var definition: GDScript = story_definition(chapter_id)
	if definition == null or not story_unlocked(chapter_id): return
	var previous: Dictionary = chapter_progress.get(chapter_id, {})
	if bool(previous.get("completed", false)):
		return # Replays never replace the original exhibit or award twice.
	var valid: Dictionary = definition.clean(snapshot)
	_settle_story_rewards(chapter_id, valid)
	chapter_progress[chapter_id] = valid
	if bool(valid["completed"]):
		# Module 1 uses the confirmed entitlement ledger above.
		if chapter_id not in StoryRewards.IDS:
			credits += int(valid["reward"])
		_record_chapter_completion(chapter_id, valid)
	if persist:
		SaveService.save_game(true, not bool(valid["completed"]))

## Promotion evidence: one event per first completion. Legacy completions are never backfilled.
func _record_chapter_completion(chapter_id: String, state: Dictionary) -> void:
	if RegEx.create_from_string("^mod_0[1-5]_ch_0[1-5]$").search(chapter_id) == null: return
	var run: Dictionary = state.get("perk_run", {})
	var fields: Dictionary = {"chapter":int(chapter_id.substr(10)), "chapter_id":chapter_id, "assist_status":StoryPerks.status(run, bool(state.get("hint_used", false)))}
	var attempt: String = str(run.get("id", ""))
	# The server rejects the whole batch on a malformed id, so only well-formed run ids are linked.
	if RegEx.create_from_string("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$").search(attempt) != null:
		fields["attempt_id"] = attempt
	record_learning_event("chapter", chapter_id.left(6), fields, false)
var has_intel_bonus: bool = false
var intel_bonus_module: String = ""
var _session_hydrated: bool = false
var _hydrated_participant: String = ""
## An existing local file, or a save made after hydration, may be uploaded.
## Guest data, reset defaults, and a cloud download that only fills a missing
## file are not local progress.
var _local_upload_ready: bool = false
## "" legacy local file, "unconfirmed" after a failed read, "empty" when the
## server confirmed there is no row, "known" after a real cloud snapshot.
var _cloud_baseline: String = ""
## Answers played while the cloud snapshot was unknown. Replayed onto the
## cloud prior after a later successful read so neither history is replaced.
var _unconfirmed_bkt_log: Array[Dictionary] = []
var _bkt_step_seq: int = 0
## Folded official pretest posterior that a stale cloud snapshot must not replace.
## Cleared once a fetched snapshot already shows that same value.
var _official_mastery_hold: Dictionary = {}
## Bumped when an official pretest result replaces the local diagnostic.
var _pretest_sync_generation: int = 0
## True when this file recorded an explicit upload decision. A downloaded
## snapshot stays false until the player changes it.
var _cloud_upload_pinned: bool = false
## Local edits that must be merged with a verified cloud read before POST.
var _pending_cloud_merge: bool = false
## Set only for the save that stores a merge or a confirmed-empty upload.
var _verified_upload: bool = false
## Wallet at the last verified cloud snapshot. Unknown for a legacy file,
## so reconciliation cannot add that balance on top of itself.
var _wallet_basis_known: bool = false
var _wallet_basis_credits: int = 0
var _wallet_basis_tokens: int = 0
## Evidence counts at the last verified cloud snapshot. Unknown for a legacy
## file, so reconciliation cannot add that history on top of itself.
var _evidence_basis_known: bool = false
var _evidence_basis_responses: int = 0
var _evidence_basis_sessions: int = 0
var _evidence_basis_topics: Dictionary = {}
## Durable evidence summary, separate from the acknowledged outbound event queue.
var learning_evidence: Dictionary = {}
const SUPPORT_GRACE_SECONDS: int = 72 * 60 * 60
const LEARNING_SESSION_IDLE_SECONDS: int = 30 * 60
# Same learning-time rule as the backend: 2020-01-01 UTC or later, at most 10 minutes ahead.
const EARLIEST_LEARNING_TIME: int = 1577836800
const LEARNING_TIME_FUTURE_SKEW: int = 10 * 60
const TRACE_MODULE_IDS: PackedStringArray = ["mod_01", "mod_02", "mod_03", "mod_04", "mod_05"]
var trace_seen_by_module: Dictionary = {}
var trace_missed_by_module: Dictionary = {}
## Resume checkpoints for decision-based stages, keyed "mod_01:1".
## Only in-progress stages are stored; a cleared stage erases its entry.
var decision_stage_state: Dictionary = {}
## Lightweight, permanent story memory for reactive dialogue (see
## DecisionScenarios.condition_met / choice_memory) — a flat, free-form
## key -> scalar (bool/String/int/float) dictionary, authored explicitly per
## choice, never auto-derived from SAFE/RISKY/CRITICAL. Deliberately separate
## from mastery_matrix/decision_stage_state/cleared_stages/credits: this is
## narrative continuity only, never BKT, mastery, stage progression, or the
## Case Board. Keys are free-form authored strings (e.g.
## "mod03_s1_bank_verification"), not scoped by code to any one module or
## stage, so a later module/stage can read an earlier one's memory with no
## special wiring — see get_story_memory_snapshot().
var story_memory: Dictionary = {}


func has_skill(skill_id: String) -> bool:
	return unlocked_skills.has(skill_id)


func unlock_skill(skill_id: String) -> void:
	if skill_id.is_empty() or unlocked_skills.has(skill_id):
		return
	unlocked_skills.append(skill_id)
	SaveService.save_game()


func _ready() -> void:
	reset_to_defaults()
	AuthService.session_changed.connect(_on_session_changed)
	if AuthService.is_signed_in():
		_hydrate_signed_in_session()


func _on_session_changed(signed_in: bool) -> void:
	if not signed_in:
		_session_hydrated = false
		_hydrated_participant = ""
		_local_upload_ready = false
		reset_to_defaults()
		return
	if _session_hydrated and _hydrated_participant == AuthService.participant_code():
		return
	await _hydrate_signed_in_session()


func _hydrate_signed_in_session() -> void:
	_session_hydrated = false
	_local_upload_ready = false
	reset_to_defaults()
	_hydrated_participant = AuthService.participant_code()
	if not SaveService.load_game():
		_cloud_baseline = "unconfirmed"
		_local_upload_ready = false
	_session_hydrated = true
	SaveService.fetch_cloud_save()


func has_hydrated_account() -> bool:
	return AuthService.is_signed_in() and _session_hydrated and _hydrated_participant == AuthService.participant_code()


func can_upload_progress() -> bool:
	return has_hydrated_account() and _local_upload_ready


func cloud_baseline() -> String:
	return _cloud_baseline


func cloud_baseline_unconfirmed() -> bool:
	return _cloud_baseline == "unconfirmed"


## Offline play that must be merged with a later cloud snapshot. A mastery
## mirror from the official BKT pull is not local progress.
func needs_cloud_reconcile() -> bool:
	return has_unconfirmed_local_writes() or _pending_cloud_merge or not _official_mastery_hold.is_empty()


func has_unconfirmed_local_writes() -> bool:
	if _cloud_baseline != "unconfirmed":
		return false
	if handler_appearance_updated_at_ms > 0 or handler_choice_pending:
		return true
	if not _unconfirmed_bkt_log.is_empty() or credits != 0 or pvp_tokens != 0 or appearance_updated_at_ms > 0 or not purchased_items.is_empty():
		return true
	if not lesson_progress.is_empty() or not lesson_completions.is_empty() or not completed_lessons.is_empty() or not learning_events.is_empty():
		return true
	if not pretest_baselines.is_empty() or not practice_responses.is_empty() or not lesson_quiz_responses.is_empty() or not lesson_quiz_sessions.is_empty():
		return true
	if not lesson_post_quiz_scores.is_empty() or not cleared_stages.is_empty() or not mission_progress.is_empty():
		return true
	return false


func note_cloud_fetch_failed() -> void:
	if not has_hydrated_account():
		return
	# A failed read applies to legacy files too. Keep the local snapshot,
	# but do not POST it over cloud progress this device has not seen.
	_local_upload_ready = false
	_verified_upload = false
	_cloud_baseline = "unconfirmed"
	_cloud_upload_pinned = true


func confirm_cloud_empty(upload_local: bool) -> void:
	_cloud_baseline = "empty"
	_unconfirmed_bkt_log.clear()
	_pending_cloud_merge = false
	_cloud_upload_pinned = false
	_verified_upload = false
	_local_upload_ready = upload_local and has_hydrated_account()
	_note_evidence_basis()


func note_downloaded_cloud_baseline() -> void:
	_cloud_baseline = "known"
	_unconfirmed_bkt_log.clear()
	_local_upload_ready = false
	_verified_upload = false
	_pending_cloud_merge = false
	_wallet_basis_known = true
	_wallet_basis_credits = credits
	_wallet_basis_tokens = pvp_tokens
	_story_reward_basis = story_reward_claims.duplicate()
	_story_paid_basis = story_paid.duplicate(true)
	_story_other_cloud_basis = credits - StoryRewards.total(story_paid)
	_note_evidence_basis()
	_cloud_upload_pinned = true


func note_existing_local_save() -> void:
	if not AuthService.is_signed_in() or _hydrated_participant != AuthService.participant_code():
		return
	# No local file is uploadable until a cloud read in this session verifies it.
	_local_upload_ready = false
	if _cloud_baseline == "":
		_cloud_baseline = "unconfirmed"


func accept_local_progress_write() -> void:
	if not _session_hydrated or _hydrated_participant != AuthService.participant_code():
		return
	if _verified_upload:
		_verified_upload = false
		_local_upload_ready = true
		_pending_cloud_merge = false
		_cloud_baseline = "known"
		_cloud_upload_pinned = false
		return
	_local_upload_ready = false
	_pending_cloud_merge = true
	_cloud_upload_pinned = true
	if _cloud_baseline == "known" or _cloud_baseline == "empty":
		_cloud_baseline = "unconfirmed"


func record_pretest_baseline(module_id: String, answers: Array) -> void:
	if Router.is_tutorial or pretest_baselines.has(module_id):
		return
	var grade: Dictionary = PretestBank.grade(module_id, answers, 0.0)
	if not bool(grade.get("ok", false)):
		return
	pretest_baselines[module_id] = PretestBank.route_baseline(module_id, {"correct": int(grade.correct_count), "total": int(grade.total), "missed_ids":grade.missed_ids, "route_version":PretestBank.ROUTE_VERSION})
	_save_progress()


func pretest_baseline(module_id: String) -> Dictionary:
	return (pretest_baselines.get(module_id, {}) as Dictionary).duplicate(true)


func get_lesson_progress(module_id: String) -> int:
	var count: int = 0
	for index: int in LessonCatalog.lesson_count(module_id):
		if lesson_completed(module_id, index): count += 1
	return count

func lesson_completed(module_id: String, index: int) -> bool:
	return index >= 0 and index < LessonCatalog.lesson_count(module_id) and (module_id in completed_lessons or index < int(lesson_progress.get(module_id, 0)) or lesson_completions.get("%s:%d" % [module_id,index], false) == true)

func diagnostic_route(module_id: String) -> Dictionary:
	return PretestBank.route_baseline(module_id, pretest_baseline(module_id))

func module_academically_cleared(module_id: String) -> bool:
	return diagnostic_route(module_id).route == "cleared" or has_lesson_post_quiz(module_id)

func lesson_cleared(module_id: String, index: int) -> bool:
	return lesson_completed(module_id, index) or (index >= 0 and index < LessonCatalog.lesson_count(module_id) and index not in diagnostic_route(module_id).required_lessons)

func lesson_status(module_id: String, index: int) -> String:
	if lesson_completed(module_id, index): return "Completed"
	if AuthService.has_demo_access(): return "Available (demo)"
	if diagnostic_route(module_id).route == "cleared": return "Cleared by pretest"
	return "Required" if index in diagnostic_route(module_id).required_lessons else "Optional"

func next_lesson_index(module_id: String) -> int:
	for index: int in diagnostic_route(module_id).required_lessons:
		if not lesson_completed(module_id, index): return index
	for index: int in LessonCatalog.lesson_count(module_id):
		if not lesson_completed(module_id, index): return index
	return 0

func can_access_lesson(module_id: String, index: int) -> bool:
	if index < 0 or index >= LessonCatalog.lesson_count(module_id) or not can_access_lesson_module(module_id): return false
	if AuthService.has_demo_access(): return true
	if lesson_completed(module_id, index) or diagnostic_route(module_id).route != "full": return true
	# Preserve the next available lesson for ordinary sequential learning.
	return index <= next_lesson_index(module_id)

func can_take_checkpoint(module_id: String) -> bool:
	if not can_access_lesson_module(module_id): return false
	if AuthService.has_demo_access() or AuthService.has_developer_test_unlock(module_id): return true
	for index: int in diagnostic_route(module_id).required_lessons:
		if not lesson_completed(module_id, index): return false
	return true

func learning_route_summary(module_id: String) -> String:
	if AuthService.has_demo_access(): return "Demo access: all lessons are available. Access does not count as completion or mastery."
	var route: Dictionary = diagnostic_route(module_id)
	if route.route == "cleared": return "Cleared by pretest. All lessons are optional." + (" The next learning module is available." if module_id != "mod_05" else " You have reached the final learning module.")
	if route.route == "targeted":
		var numbers: PackedStringArray = []
		for index: int in route.required_lessons: numbers.append(str(index + 1))
		return "Your required lessons: %s. Complete their quizzes and simulations, then pass the checkpoint." % ", ".join(numbers)
	return "Complete all six lessons, their quizzes and simulations, then pass the checkpoint."


func has_lesson_post_quiz(module_id: String) -> bool:
	return int(lesson_post_quiz_scores.get(module_id, 0)) >= LESSON_CHECKPOINT_PASS


func record_lesson_quiz_answer(module_id: String, lesson_index: int, question_id: String, correct: bool, params: Dictionary = {}) -> bool:
	if Router.is_tutorial or module_id not in LessonCatalog.module_ids() or question_id.is_empty():
		return false
	if not can_access_lesson(module_id, lesson_index) or lesson_completed(module_id, lesson_index):
		return false
	var responses: Dictionary = lesson_quiz_responses.get(module_id, {})
	if responses.has(question_id) or practice_responses.has(question_id):
		return false
	responses[question_id] = correct
	lesson_quiz_responses[module_id] = responses
	var skill: String = str(LessonCatalog.module_by_id(module_id).domain)
	# Persist the first-response marker and its one local BKT update together.
	# No official-BKT submission: that would grade the same response twice.
	update_mastery(skill, correct, params, false)
	_save_progress()
	return true


func can_access_lesson_module(module_id: String) -> bool:
	var ids: Array[String] = LessonCatalog.module_ids()
	var index: int = ids.find(module_id)
	if AuthService.has_demo_access(): return index >= 0
	if index >= 0 and (AuthService.has_developer_pretest_unlock(module_id) or AuthService.has_developer_test_unlock(module_id)):
		return true
	# Keep previously-started archives accessible without inventing quiz passes.
	return index >= 0 and (index == 0 or get_lesson_progress(module_id) > 0 or pretest_baselines.has(module_id) or module_academically_cleared(ids[index - 1]))

func save_mini_session(module_id: String, index: int, session: Dictionary) -> void:
	if Router.is_tutorial or not can_access_lesson(module_id,index): return
	var key: String = "%s:%d" % [module_id,index]
	var copy: Dictionary = session.duplicate(true)
	copy["updated_at"] = int(Time.get_unix_time_from_system() * 1000)
	lesson_quiz_sessions[key] = copy
	_save_progress()

func _merge_mini_sessions(cloud_raw: Variant, local_raw: Variant) -> Dictionary:
	var merged: Dictionary = {}
	for source: Variant in [cloud_raw,local_raw]:
		if not source is Dictionary: continue
		for key: String in source:
			if not source[key] is Dictionary: continue
			var incoming: Dictionary = source[key]
			var existing: Dictionary = merged.get(key,{})
			var newer: bool = _variant_int(incoming.get("updated_at",0)) > _variant_int(existing.get("updated_at",0))
			if not existing.is_empty() and not str(incoming.get("attempt_id", "")).is_empty() and incoming.get("attempt_id") == existing.get("attempt_id"):
				var incoming_answers: Variant = incoming.get("responses",[])
				var existing_answers: Variant = existing.get("responses",[])
				var incoming_count: int = incoming_answers.size() if incoming_answers is Array else 0
				var existing_count: int = existing_answers.size() if existing_answers is Array else 0
				# A later sync of an older draft must not erase submitted answers.
				if incoming_count != existing_count:
					newer = incoming_count > existing_count
				elif incoming.get("closed",false) != existing.get("closed",false):
					newer = incoming.get("closed",false) == true
			if existing.is_empty() or newer:
				merged[key] = incoming.duplicate(true)
	return merged

func record_practice_answer(question: Dictionary, correct: bool, selection: Dictionary) -> bool:
	var id: String = str(question.get("id", ""))
	var module_id: String = str(question.get("module_id", ""))
	if Router.is_tutorial or id.is_empty() or practice_responses.has(id) or (lesson_quiz_responses.get(module_id, {}) as Dictionary).has(id) or not can_access_lesson_module(module_id): return false
	var authored: bool = false
	for item: Dictionary in ContentDB.get_module_questions(module_id):
		if str(item.get("id", "")) == id:
			question = item
			authored = true
			break
	if not authored: return false
	var skill: String = str(LessonCatalog.module_by_id(module_id).get("domain", ""))
	if skill.is_empty(): return false
	var before: float = get_mastery(skill)
	update_mastery(skill,correct,bkt_params_from(question),false)
	practice_responses[id] = {"module_id":module_id, "skill":skill, "correct":correct,
		"mastery_before":before, "mastery_after":get_mastery(skill),
		"reason":str(selection.get("reason", "")), "policy":"bkt-practice-v1",
		"eligible_mastery":(selection.get("eligible_mastery",{}) as Dictionary).duplicate(true),
		"bkt_params":bkt_params_from(question).duplicate(true), "model":"bkt-capped-drop-v1",
		"preferred_difficulty":preferred_difficulty_for_probability(before),
		"difficulty":str(question.get("difficulty", "")), "assisted":false,
		"occurred_at":int(Time.get_unix_time_from_system())}
	_save_progress()
	return true


func record_lesson_post_quiz(module_id: String, score: int, answered: int, responses: Array[Dictionary] = []) -> bool:
	if module_id not in LessonCatalog.module_ids() or answered != LESSON_CHECKPOINT_QUESTIONS or score < 0 or score > answered:
		return false
	if not can_take_checkpoint(module_id):
		return false
	# completed is applied by the server when the full attempt is accepted.
	# passed is the 20-of-25 checkpoint rule and is separate from submission.
	var evidence: Dictionary = {
		"attempt_id": learning_id(),
		"instrument": "lesson-checkpoint-v1",
		"correct": score,
		"answered": answered,
		"total": LESSON_CHECKPOINT_QUESTIONS,
		"assessment_role": "formative",
		"passed": score >= LESSON_CHECKPOINT_PASS,
	}
	if not responses.is_empty():
		evidence["responses"] = responses.duplicate(true)
	# Keep the existing transport kind; the instrument identifies this as an
	# adaptive lesson checkpoint, never an independent research post-assessment.
	record_learning_event("posttest", module_id, evidence)
	if score > int(lesson_post_quiz_scores.get(module_id, 0)):
		lesson_post_quiz_scores[module_id] = score
		_save_progress()
	return has_lesson_post_quiz(module_id)


func complete_lesson_unit(module_id: String, total: int, all_module_ids: Array[String], lesson_index: int = -1) -> void:
	if module_id.is_empty():
		return
	var clamped_total: int = maxi(1, total)
	var index: int = next_lesson_index(module_id) if lesson_index < 0 else lesson_index
	if not can_access_lesson(module_id, index) or lesson_completed(module_id, index):
		return
	lesson_completions["%s:%d" % [module_id,index]] = true
	var prefix: int = 0
	while prefix < clamped_total and lesson_completed(module_id, prefix): prefix += 1
	lesson_progress[module_id] = prefix
	var done: int = get_lesson_progress(module_id)
	grant_intel_bonus(module_id)
	if done >= clamped_total:
		complete_lesson(module_id)
		if _all_modules_complete(all_module_ids):
			complete_lesson(ALL_MODULES_LESSON)
	_save_progress()


func complete_module(module_id: String, total: int, all_module_ids: Array[String]) -> void:
	if module_id.is_empty():
		return
	var clamped_total: int = maxi(1, total)
	lesson_progress[module_id] = clamped_total
	complete_lesson(module_id)
	if _all_modules_complete(all_module_ids):
		complete_lesson(ALL_MODULES_LESSON)
	_save_progress()


func _all_modules_complete(all_module_ids: Array[String]) -> bool:
	if all_module_ids.is_empty():
		return false
	for i in all_module_ids.size():
		if not has_completed_lesson(all_module_ids[i]):
			return false
	return true


func reset_to_defaults(notify_handler: bool = true) -> void:
	mission_progress.clear()
	pretest_baselines.clear()
	remediation_state = {"sessions": []}
	learning_events.clear()
	learning_evidence.clear()
	max_stage_cleared_by_module.clear()
	credits = 0
	pvp_tokens = 0
	profile_card = Avatars.card_choices({})
	selected_avatar_id = Avatars.DEFAULT_ID
	selected_frame_id = ""
	selected_badge_id = ""
	appearance_updated_at_ms = 0
	avatar_changed.emit()
	handler_appearance = "original"
	handler_appearance_updated_at_ms = 0
	handler_choice_pending = false
	if notify_handler:
		handler_appearance_changed.emit()
	locked_stages.clear()
	cleared_stages.clear()
	completed_lessons.clear()
	lesson_progress.clear()
	lesson_completions.clear()
	lesson_post_quiz_scores.clear()
	lesson_quiz_responses.clear()
	lesson_quiz_sessions.clear()
	practice_responses.clear()
	purchased_items.clear()
	unlocked_skills.clear()
	module_1_complete = false
	seen_module_intros.clear()
	tutorial_complete = false
	tutorial_skipped = false
	onboarding_state = {}
	chapter_progress = {}
	owned_perks = ["recap"]
	perk_loadout = []
	perk_attempts = []
	chapter_replay_progress = {}
	story_reward_claims.clear()
	story_performance.clear()
	story_paid.clear()
	_story_paid_basis.clear()
	_story_other_cloud_basis = null
	story_economy_version = 2
	_story_reward_basis.clear()
	_story_reward_cloud_receipt = ""
	chapter_replays = {}
	has_intel_bonus = false
	intel_bonus_module = ""
	trace_seen_by_module = _empty_trace_history()
	trace_missed_by_module = _empty_trace_history()
	decision_stage_state = {}
	story_memory = {}
	mastery_matrix = {
		"phishing": DEFAULT_MASTERY,
	}
	_cloud_baseline = ""
	_unconfirmed_bkt_log.clear()
	_official_mastery_hold.clear()
	_pretest_sync_generation = 0
	_cloud_upload_pinned = false
	_local_upload_ready = false
	_pending_cloud_merge = false
	_verified_upload = false
	_wallet_basis_known = true
	_wallet_basis_credits = 0
	_wallet_basis_tokens = 0
	_evidence_basis_known = true
	_evidence_basis_responses = 0
	_evidence_basis_sessions = 0
	_evidence_basis_topics = {}
	progress_changed.emit()


func get_decision_stage_state(stage_key: String) -> Dictionary:
	var key: String = stage_key.strip_edges()
	if key.is_empty() or not decision_stage_state.has(key):
		return {}
	var stored: Variant = decision_stage_state[key]
	if typeof(stored) != TYPE_DICTIONARY:
		return {}
	return (stored as Dictionary).duplicate(true)


func set_decision_stage_state(stage_key: String, state: Dictionary) -> void:
	var key: String = stage_key.strip_edges()
	if key.is_empty():
		return
	decision_stage_state[key] = state.duplicate(true)
	SaveService.save_game()


func clear_decision_stage_state(stage_key: String) -> void:
	var key: String = stage_key.strip_edges()
	if key.is_empty() or not decision_stage_state.has(key):
		return
	decision_stage_state.erase(key)
	SaveService.save_game()


## Read-only snapshot for reactive dialogue's condition checks (see
## DecisionScenarios.condition_met/dialogue_lines) — a duplicate, so callers
## can never mutate story memory by editing what this returns.
func get_story_memory_snapshot() -> Dictionary:
	return story_memory.duplicate(true)


func get_story_memory(key: String) -> Variant:
	return story_memory.get(key.strip_edges(), null)


## Commits one choice's whole authored "memory" block (see
## DecisionScenarios.choice_memory) in a single save, never one write per
## key — this is the one and only place story memory is ever persisted, so
## all resolved decisions use the same write.
func set_story_memories(entries: Dictionary) -> void:
	if entries.is_empty():
		return
	for key in entries.keys():
		var trimmed: String = str(key).strip_edges()
		if trimmed.is_empty():
			continue
		story_memory[trimmed] = entries[key]
	SaveService.save_game()


func _normalize_decision_state(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	var stored: Dictionary = raw as Dictionary
	for key in stored.keys():
		var entry: Variant = stored[key]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = entry as Dictionary
		var retry_cp: Dictionary = {}
		if typeof(row.get("retry_checkpoint")) == TYPE_DICTIONARY:
			retry_cp = (row["retry_checkpoint"] as Dictionary).duplicate(true)
		result[str(key)] = {
			"threat_index": int(row.get("threat_index", 0)),
			"resolved_threats": int(row.get("resolved_threats", 0)),
			"flow_state": str(row.get("flow_state", "")),
			"in_breach": bool(row.get("in_breach", false)),
			"security_state": str(row.get("security_state", "NOMINAL")),
			"safe_count": int(row.get("safe_count", 0)),
			"retry_checkpoint": retry_cp,
		}
		# Optional live Stage 1 review marker; older checkpoints remain unchanged.
		var reviewed_index := int(row.get("reviewed_breach_index", -1))
		if reviewed_index >= 0 and reviewed_index == int(row.get("threat_index", 0)):
			result[str(key)]["reviewed_breach_index"] = reviewed_index
		if row.has("story_hp"):
			result[str(key)]["story_hp"] = clampi(int(row["story_hp"]), -1, 3)
		if row.has("timer_seconds_left") and str(row.get("flow_state", "")) == "THREAT":
			var seconds: float = float(row["timer_seconds_left"])
			if is_finite(seconds):
				result[str(key)]["timer_seconds_left"] = maxf(0.0, seconds)
	return result


## Older saves have no "story_memory" key at all; they simply start with no
## memory, exactly the same as a fresh account. Only scalar values
## (bool/String/int/float) are trusted from a save file — anything else
## (an array, a nested dictionary) is dropped rather than risking a
## condition_met() comparison against an unexpected type.
func _normalize_story_memory(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	var stored: Dictionary = raw as Dictionary
	for key in stored.keys():
		var trimmed: String = str(key).strip_edges()
		if trimmed.is_empty():
			continue
		var value: Variant = stored[key]
		var value_type: int = typeof(value)
		if value_type == TYPE_BOOL or value_type == TYPE_STRING or value_type == TYPE_STRING_NAME or value_type == TYPE_INT or value_type == TYPE_FLOAT:
			result[trimmed] = value
	return result


func add_credits(amount: int) -> void:
	if amount <= 0:
		return
	credits += amount
	SaveService.save_game()


func grant_intel_bonus(module_id: String) -> void:
	if module_id.is_empty():
		return
	has_intel_bonus = true
	intel_bonus_module = module_id
	SaveService.save_game()


func consume_intel_bonus_gold(base_gold: int, module_id: String) -> int:
	var gold: int = maxi(0, base_gold)
	if not has_intel_bonus:
		return gold
	if not intel_bonus_module.is_empty() and intel_bonus_module != module_id:
		return gold
	has_intel_bonus = false
	intel_bonus_module = ""
	SaveService.save_game()
	var boosted: int = int(ceil(float(gold) * 1.15))
	print("[Intel] Threat Intel Bonus +15%% gold. %d -> %d" % [gold, boosted])
	return boosted


func intel_module_for_stage(stage_id: int) -> String:
	var active: String = str(Router.active_module_id).strip_edges()
	if not active.is_empty():
		return active
	if stage_id >= 1 and stage_id <= 10:
		return "mod_01"
	return ""


func spend_credits(amount: int) -> bool:
	if amount <= 0 or credits < amount:
		return false
	credits -= amount
	SaveService.save_game()
	return true


func _save_progress() -> void:
	SaveService.save_game()
	progress_changed.emit()


## Canonical identity for stage-progression state (cleared/locked/ceiling).
## Use this everywhere instead of rebuilding the string manually, and never
## represent a stage's completion/lock state by raw stage number alone —
## mod_01:1 and mod_02:1 must never collide.
static func stage_progress_key(module_id: String, stage_id: int) -> String:
	return "%s:%d" % [module_id.strip_edges(), stage_id]


## Highest stage cleared within module_id, independent of every other
## module. Defaults to 1 (no clears yet) — the same baseline every module
## has always started from, now scoped per module instead of shared.
func max_stage_cleared(module_id: String) -> int:
	var mid: String = module_id.strip_edges()
	if mid.is_empty() or not max_stage_cleared_by_module.has(mid):
		return 1
	return int(max_stage_cleared_by_module[mid])


func lock_stage(module_id: String, stage_id: int) -> void:
	if stage_id <= 0 or module_id.strip_edges().is_empty():
		return
	locked_stages[stage_progress_key(module_id, stage_id)] = true
	SaveService.save_game()


func unlock_stage(module_id: String, stage_id: int) -> void:
	locked_stages.erase(stage_progress_key(module_id, stage_id))
	SaveService.save_game()


func is_stage_locked(module_id: String, stage_id: int) -> bool:
	return locked_stages.has(stage_progress_key(module_id, stage_id))


func owns_store_item(item_id: String) -> bool:
	return not item_id.is_empty() and purchased_items.has(item_id)


func store_item(item_id: String) -> Dictionary:
	for item: Dictionary in store_items():
		if str(item.id) == item_id:
			return item.duplicate(true)
	return {}


func store_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = STORE_ITEMS.duplicate(true)
	for avatar: Dictionary in Avatars.ENTRIES:
		if int(avatar.price) == 0:
			continue
		items.append({"id": avatar.id, "name": avatar.name, "price": avatar.price,
			"category": "PROFILES", "slot": "avatar", "art": "avatar", "color": "4FE0D4",
			"description": "Wear this avatar on your profile and dashboard."})
	return items


func can_use_avatar(id: String) -> bool:
	var avatar: Dictionary = Avatars.entry(id)
	return not avatar.is_empty() and (int(avatar.price) == 0 or owns_store_item(id))


func current_avatar_id() -> String:
	return selected_avatar_id if can_use_avatar(selected_avatar_id) else Avatars.DEFAULT_ID


func select_card_option(slot: String, id: String) -> bool:
	if not Avatars.CARD_OPTIONS.has(slot) or not Avatars.CARD_OPTIONS[slot].has(id): return false
	if profile_card.get(slot) == id: return true
	profile_card[slot] = id
	_note_appearance_change()
	_save_progress()
	return true


func select_avatar(id: String) -> bool:
	if not can_use_avatar(id):
		return false
	if selected_avatar_id == id:
		return true
	selected_avatar_id = id
	_note_appearance_change()
	_save_progress()
	avatar_changed.emit()
	return true


## The avatar, frame and badge are independent cosmetic slots.
func current_cosmetic_id(slot: String) -> String:
	if slot == "avatar":
		return current_avatar_id()
	var id: String = ""
	match slot:
		"frame":
			id = selected_frame_id
		"badge":
			id = selected_badge_id
		_:
			return ""
	var item: Dictionary = store_item(id)
	return id if owns_store_item(id) and str(item.get("slot", "")) == slot else ""


func is_store_item_equipped(id: String) -> bool:
	var item: Dictionary = store_item(id)
	return not item.is_empty() and current_cosmetic_id(str(item.slot)) == id


func equip_store_item(id: String) -> bool:
	var item: Dictionary = store_item(id)
	if item.is_empty() or not owns_store_item(id):
		return false
	var slot: String = str(item.slot)
	if slot == "avatar":
		return select_avatar(id)
	if is_store_item_equipped(id):
		return true
	match slot:
		"frame":
			selected_frame_id = id
		"badge":
			selected_badge_id = id
		_:
			return false
	_note_appearance_change()
	_save_progress()
	avatar_changed.emit()
	return true


func remove_store_item(id: String) -> bool:
	if not is_store_item_equipped(id):
		return false
	var slot: String = str(store_item(id).slot)
	match slot:
		"frame":
			selected_frame_id = ""
		"badge":
			selected_badge_id = ""
		_:
			return false
	_note_appearance_change()
	_save_progress()
	avatar_changed.emit()
	return true


func _appearance_time(data: Dictionary) -> int:
	var raw: Variant = data.get("appearance_updated_at_ms", 0)
	if (raw is int or raw is float) and is_finite(float(raw)) and float(raw) >= 0 and float(raw) < 9007199254740991.0:
		return int(raw)
	return 0


func _note_appearance_change() -> void:
	appearance_updated_at_ms = maxi(appearance_updated_at_ms + 1, int(Time.get_unix_time_from_system() * 1000.0))


func purchase_store_item(item_id: String, price: int = -1) -> bool:
	if item_id.is_empty() or owns_store_item(item_id):
		return false
	var item: Dictionary = store_item(item_id)
	if item.is_empty():
		return false
	var cost: int = int(item.price)
	# Never trust a price supplied by a UI caller; retain the optional argument
	# for compatibility and reject stale or forged quotes.
	if (price != -1 and price != cost) or cost <= 0 or pvp_tokens < cost:
		return false
	pvp_tokens -= cost
	purchased_items.append(item_id)
	# Ownership and wallet are persisted together, not in two separate writes.
	_save_progress()
	return true


func complete_lesson(lesson_id: String) -> void:
	if lesson_id.is_empty() or completed_lessons.has(lesson_id):
		return
	completed_lessons.append(lesson_id)
	if lesson_id != ALL_MODULES_LESSON:
		_try_grant_module_unlock()
	SaveService.save_game()


func _try_grant_module_unlock() -> void:
	for i in ContentDB.CORE_LESSON_IDS.size():
		var core_id: String = String(ContentDB.CORE_LESSON_IDS[i])
		if not has_completed_lesson(core_id):
			return
	if has_completed_lesson(ALL_MODULES_LESSON):
		return
	completed_lessons.append(ALL_MODULES_LESSON)


func has_completed_lesson(lesson_id: String) -> bool:
	return completed_lessons.has(lesson_id)


func is_module_deploy_unlocked(module_id: String) -> bool:
	if AuthService.has_demo_access(): return module_id in LessonCatalog.module_ids()
	return lesson_cleared(module_id, 0) and can_access_lesson_module(module_id)


func deployment_lesson_count(module_id: String) -> int:
	if module_id not in LessonCatalog.module_ids():
		return 0
	var total: int = LessonCatalog.lesson_count(module_id)
	# Older complete-module saves may have no per-lesson counter.
	if has_completed_lesson(module_id):
		return total
	return clampi(get_lesson_progress(module_id), 0, total)


func has_seen_module_intro(module_id: String) -> bool:
	return not module_id.is_empty() and seen_module_intros.has(module_id)


func mark_module_intro_seen(module_id: String) -> void:
	if module_id.is_empty() or seen_module_intros.has(module_id):
		return
	seen_module_intros.append(module_id)
	SaveService.save_game()


func needs_tutorial() -> bool:
	if AuthService.has_demo_access(): return false
	return not tutorial_complete and not tutorial_skipped


func set_handler_appearance(value: String) -> bool:
	if value not in ["original", "male", "female"]:
		return false
	handler_appearance = value
	handler_choice_pending = false
	handler_appearance_updated_at_ms = maxi(handler_appearance_updated_at_ms + 1, int(Time.get_unix_time_from_system() * 1000.0))
	_save_progress()
	handler_appearance_changed.emit()
	return true


func _offer_handler_after_tutorial() -> void:
	if needs_tutorial() and handler_appearance_updated_at_ms == 0:
		handler_choice_pending = true


func needs_opening() -> bool:
	# Existing accounts retain their onboarding choice; no forced migration.
	return needs_tutorial() and str(onboarding_state.get("tutorial_status", "")) not in ["completed", "skipped"]


func save_onboarding(state: Dictionary, outcome: String = "") -> void:
	onboarding_state = state.duplicate(true)
	if outcome in ["completed", "skipped"]:
		_offer_handler_after_tutorial()
	if outcome == "completed":
		tutorial_complete = true
		tutorial_skipped = false
	elif outcome == "skipped":
		tutorial_skipped = true
	# Same local-first snapshot/retry mechanism as existing presentation progress.
	_save_progress()


func skip_tutorial() -> void:
	if tutorial_complete or tutorial_skipped:
		return
	_offer_handler_after_tutorial()
	tutorial_skipped = true
	_save_progress()


func mark_tutorial_complete() -> void:
	if tutorial_complete:
		return
	_offer_handler_after_tutorial()
	tutorial_complete = true
	tutorial_skipped = false
	_save_progress()


func mark_stage_cleared(module_id: String, stage_id: int) -> void:
	var mid: String = module_id.strip_edges()
	if stage_id <= 0 or mid.is_empty():
		return
	max_stage_cleared_by_module[mid] = maxi(max_stage_cleared(mid), stage_id)
	cleared_stages[stage_progress_key(mid, stage_id)] = true
	SaveService.save_game()
	progress_changed.emit()


func has_cleared_stage(module_id: String, stage_id: int) -> bool:
	if stage_id <= 0:
		return false
	return cleared_stages.has(stage_progress_key(module_id, stage_id))


func get_weakest_skill() -> String:
	if mastery_matrix.is_empty():
		return "phishing"
	var weakest_skill: String = ""
	var lowest_score: float = 1.0
	var skill_ids: Array = mastery_matrix.keys()
	for i in skill_ids.size():
		var skill_id: String = str(skill_ids[i])
		var stored: Variant = mastery_matrix[skill_id]
		var score: float = float(stored)
		if score < lowest_score:
			lowest_score = score
			weakest_skill = skill_id
	if weakest_skill.is_empty():
		return "phishing"
	return weakest_skill


func get_mastery(skill_id: String = "phishing") -> float:
	var key: String = skill_id if not skill_id.is_empty() else "phishing"
	return clampf(_mastery_of(key), 0.0, 1.0)


func preferred_difficulty(skill_id: String = "phishing") -> String:
	return preferred_difficulty_for_probability(get_mastery(skill_id))

func preferred_difficulty_for_probability(p_learned: float) -> String:
	if p_learned < AT_RISK_MASTERY:
		return "easy"
	if p_learned < PROFICIENT_MASTERY:
		return "medium"
	return "hard"


func get_trace_seen(module_id: String) -> Array[String]:
	return _trace_id_list(trace_seen_by_module, module_id)


func get_trace_missed(module_id: String) -> Array[String]:
	return _trace_id_list(trace_missed_by_module, module_id)


func record_trace_result(module_id: String, question_id: String, is_correct: bool) -> void:
	var mid: String = module_id.strip_edges()
	var qid: String = question_id.strip_edges()
	if mid.is_empty() or qid.is_empty():
		return
	_ensure_trace_history()
	var seen: Array[String] = get_trace_seen(mid)
	if not seen.has(qid):
		seen.append(qid)
	trace_seen_by_module[mid] = seen
	var missed: Array[String] = get_trace_missed(mid)
	if is_correct:
		var missed_index: int = missed.find(qid)
		if missed_index >= 0:
			missed.remove_at(missed_index)
	elif not missed.has(qid):
		missed.append(qid)
	trace_missed_by_module[mid] = missed
	SaveService.save_game()


func _empty_trace_history() -> Dictionary:
	var history: Dictionary = {}
	for i in TRACE_MODULE_IDS.size():
		history[str(TRACE_MODULE_IDS[i])] = []
	return history


func _ensure_trace_history() -> void:
	if trace_seen_by_module.is_empty():
		trace_seen_by_module = _empty_trace_history()
	if trace_missed_by_module.is_empty():
		trace_missed_by_module = _empty_trace_history()
	for i in TRACE_MODULE_IDS.size():
		var module_id: String = str(TRACE_MODULE_IDS[i])
		if not trace_seen_by_module.has(module_id) or typeof(trace_seen_by_module[module_id]) != TYPE_ARRAY:
			trace_seen_by_module[module_id] = []
		if not trace_missed_by_module.has(module_id) or typeof(trace_missed_by_module[module_id]) != TYPE_ARRAY:
			trace_missed_by_module[module_id] = []


func _trace_id_list(store: Dictionary, module_id: String) -> Array[String]:
	_ensure_trace_history()
	var result: Array[String] = []
	var mid: String = module_id.strip_edges()
	if mid.is_empty() or not store.has(mid):
		return result
	var stored: Variant = store[mid]
	if typeof(stored) != TYPE_ARRAY:
		return result
	var rows: Array = stored as Array
	for i in rows.size():
		var qid: String = str(rows[i]).strip_edges()
		if qid.is_empty() or result.has(qid):
			continue
		result.append(qid)
	return result


func _normalize_trace_history(raw: Variant) -> Dictionary:
	var history: Dictionary = _empty_trace_history()
	if typeof(raw) != TYPE_DICTIONARY:
		return history
	var saved: Dictionary = raw as Dictionary
	for i in TRACE_MODULE_IDS.size():
		var module_id: String = str(TRACE_MODULE_IDS[i])
		if not saved.has(module_id) or typeof(saved[module_id]) != TYPE_ARRAY:
			continue
		var ids: Array[String] = []
		var rows: Array = saved[module_id] as Array
		for j in rows.size():
			var qid: String = str(rows[j]).strip_edges()
			if qid.is_empty() or ids.has(qid):
				continue
			ids.append(qid)
		history[module_id] = ids
	return history


func quiz_gold_reward(is_correct: bool, skill_id: String = "phishing") -> int:
	var base_gold: int = 5 if is_correct else 2
	var p_learned: float = get_mastery(skill_id)
	var mult: float = 1.0
	if p_learned >= PROFICIENT_MASTERY:
		mult = 1.5
	elif p_learned >= AT_RISK_MASTERY:
		mult = 1.25
	return maxi(1, int(ceil(float(base_gold) * mult)))


func bkt_params_from(question: Dictionary) -> Dictionary:
	var stored: Variant = question.get("bkt", {})
	if typeof(stored) != TYPE_DICTIONARY:
		return {}
	return stored as Dictionary


func _apply_mastery_step(skill_id: String, is_correct: bool, p_guess: float, p_slip: float, p_transit: float) -> float:
	var p_learned: float = _mastery_of(skill_id)
	var p_post: float = _posterior(p_learned, is_correct, p_guess, p_slip)
	var new_mastery: float = clampf(p_post + ((1.0 - p_post) * p_transit), MIN_MASTERY, MAX_MASTERY)
	if not is_correct:
		new_mastery = clampf(maxf(new_mastery, p_learned - MAX_WRONG_DROP), MIN_MASTERY, MAX_MASTERY)
	mastery_matrix[skill_id] = new_mastery
	return p_learned


func update_mastery(skill_id: String, is_correct: bool, params: Dictionary = {}, persist: bool = true) -> void:
	# Practice in the onboarding sandbox is never a graded learning response.
	if Router.is_tutorial:
		return
	var key: String = skill_id if not skill_id.is_empty() else "phishing"
	var p_guess: float = _bkt_param(params, ["p_g", "p_guess"], P_GUESS)
	var p_slip: float = _bkt_param(params, ["p_s", "p_slip"], P_SLIP)
	var p_transit: float = _bkt_param(params, ["p_t", "p_transit"], P_TRANSIT)
	var p_learned: float = _apply_mastery_step(key, is_correct, p_guess, p_slip, p_transit)
	# A verified upload already contains its replay. Every other answer must be
	# logged: the baseline is still "known" until the save marks it pending,
	# and without the log reconciliation keeps the older cloud mastery.
	if not _verified_upload:
		_unconfirmed_bkt_log.append({
			"op": "update",
			"id": _next_bkt_step_id(key),
			"skill": key,
			"correct": is_correct,
			"p_g": p_guess,
			"p_s": p_slip,
			"p_t": p_transit,
			"prior": p_learned,
			"posterior": float(mastery_matrix[key]),
		})
	var new_mastery: float = float(mastery_matrix[key])
	# The official-pretest hold is the posterior a later download must match.
	# A practice or quiz answer after that grade moves the hold with it.
	if _official_mastery_hold.has(key):
		_official_mastery_hold[key] = new_mastery
	_record_graded_response(key, int(Time.get_unix_time_from_system()))
	record_learning_event("mastery", str(LEARNING_MODULES.get(key, "")), {"mastery":new_mastery}, false)
	print(
		"[BKT] local %s %s  P(L) %.3f -> %.3f  (G=%.2f S=%.2f T=%.2f)"
		% [key, "hit" if is_correct else "miss", p_learned, new_mastery, p_guess, p_slip, p_transit]
	)
	# Exactly one BKT calculation path: this local update, persisted here and
	# uploaded as-is by the existing cloud progress sync. Never also submit
	# this same answer to AuthService's official-BKT queue/endpoint — that
	# would be a second, server-side BKT calculation for one gameplay event.
	if persist:
		SaveService.save_game()


func save_remediation(state: Dictionary) -> void:
	remediation_state = Remediation.restore(state)
	# Save evidence and its mastery update together, never re-submit to official BKT.
	_save_progress()


## True only when this account has local changes SaveService hasn't
## confirmed as synced yet (StudentDatabase.needs_cloud_sync — the same
## signal SaveService.fetch_cloud_save() already checks before it will
## overwrite anything). While true, local mastery_matrix is authoritative:
## no cached or remote BKT value may replace it, network-unavailable or not.
func _has_pending_local_sync() -> bool:
	return AuthService.is_signed_in() and StudentDatabase.has_pending_sync(AuthService.participant_code())


func apply_official_mastery(skill_id: String, probability_known: float) -> void:
	var key: String = skill_id if not skill_id.is_empty() else "phishing"
	mastery_matrix[key] = clampf(probability_known, MIN_MASTERY, MAX_MASTERY)


## Seeds mastery_matrix from AuthService's cached/official values. Callable
## even while a local sync is pending — an intentional local seed (e.g. a
## just-computed pretest diagnostic handed to AuthService, then read back
## here) is not "stale cached data clobbering newer gameplay"; only
## pull_official_bkt()'s unsolicited remote/cached refresh needs to defer to
## pending local state (see its own guard).
func seed_from_official_mastery(only_skill: String = "", record_unconfirmed: bool = false) -> void:
	var official: Dictionary = AuthService.mastery()
	var changed := false
	for i in _OFFICIAL_SKILLS.size():
		var skill_id: String = _OFFICIAL_SKILLS[i]
		if not only_skill.is_empty() and skill_id != only_skill:
			continue
		var titled: String = skill_id.capitalize()
		var value: float = float(official.get(titled, official.get(skill_id, 0.0)))
		if value <= 0.0:
			continue
		apply_official_mastery(skill_id, value)
		# The pending official pretest must be able to tell this diagnostic
		# from later answers whether or not a cloud snapshot is already known.
		if record_unconfirmed:
			var seeded: float = float(mastery_matrix[skill_id])
			_unconfirmed_bkt_log.append({
				"op": "seed",
				"id": _next_bkt_step_id(skill_id),
				"skill": skill_id,
				"value": seeded,
				"posterior": seeded,
			})
		changed = true
		print("[BKT] seeded %s from official P(L)=%.3f" % [skill_id, value])
	if changed:
		SaveService.save_game()


func pretest_sync_generation() -> int:
	return _pretest_sync_generation


func has_official_mastery_hold() -> bool:
	return not _official_mastery_hold.is_empty()


## The server graded this module. Its posterior replaces the local diagnostic.
## Unconfirmed answers still in the log, except that diagnostic seed, are
## replayed on top of the server value.
func adopt_official_pretest_mastery(skill_id: String, official_mastery: float) -> void:
	var skill: String = skill_id.strip_edges().to_lower()
	if skill.is_empty() or skill not in _OFFICIAL_SKILLS or not is_finite(official_mastery):
		return
	_pretest_sync_generation += 1
	var replay: Array[Dictionary] = []
	var kept: Array[Dictionary] = []
	for step: Dictionary in _unconfirmed_bkt_log:
		var step_skill: String = str(step.get("skill", "")).strip_edges().to_lower()
		if step_skill != skill or str(step.get("op", "")) == "seed":
			if step_skill != skill:
				kept.append(step)
			continue
		replay.append(step)
	_unconfirmed_bkt_log = kept
	apply_official_mastery(skill, official_mastery)
	for step: Dictionary in replay:
		var prior: float = _apply_mastery_step(
			skill,
			bool(step.get("correct", false)),
			float(step.get("p_g", P_GUESS)),
			float(step.get("p_s", P_SLIP)),
			float(step.get("p_t", P_TRANSIT)),
		)
		step["prior"] = prior
		step["posterior"] = float(mastery_matrix[skill])
		_unconfirmed_bkt_log.append(step)
	_official_mastery_hold[skill] = float(mastery_matrix[skill])


func absorb_reflected_pretest_hold(cloud_mastery: Variant) -> void:
	if _official_mastery_hold.is_empty():
		return
	var cloud: Dictionary = cloud_mastery if cloud_mastery is Dictionary else {}
	var still: Dictionary = {}
	for skill_id: Variant in _official_mastery_hold.keys():
		var skill: String = str(skill_id)
		var current: float = float(mastery_matrix[skill]) if mastery_matrix.has(skill) else float(_official_mastery_hold[skill_id])
		# A snapshot of the original pretest posterior does not cover a later answer.
		if cloud.has(skill) and is_equal_approx(float(cloud[skill]), current) and _held_steps_match(skill, current):
			_drop_bkt_steps_for(skill)
			continue
		still[skill] = current
	_official_mastery_hold = still


func _held_steps_match(skill: String, current: float) -> bool:
	var last: float = current
	var found: bool = false
	for step: Dictionary in _unconfirmed_bkt_log:
		if str(step.get("skill", "")).strip_edges().to_lower() != skill:
			continue
		if str(step.get("op", "")) == "seed":
			continue
		found = true
		last = float(step.get("posterior", step.get("value", current)))
	return not found or is_equal_approx(last, current)


func _drop_bkt_steps_for(skill: String) -> void:
	var kept: Array[Dictionary] = []
	for step: Dictionary in _unconfirmed_bkt_log:
		if str(step.get("skill", "")).strip_edges().to_lower() == skill:
			continue
		kept.append(step)
	_unconfirmed_bkt_log = kept


func pull_official_bkt() -> void:
	if _has_pending_local_sync():
		print("[BKT] pending local sync — keeping local mastery_matrix, skipping official BKT pull")
		return
	if not AuthService.is_signed_in():
		seed_from_official_mastery()
		return
	var request_owner: String = AuthService.participant_code()
	var before_fetch: Dictionary = mastery_matrix.duplicate(true)
	var gameplay: Dictionary = await AuthService.fetch_bkt_state()
	if not AuthService.is_signed_in() or request_owner != AuthService.participant_code() or _has_pending_local_sync() or mastery_matrix != before_fetch:
		return
	if gameplay.is_empty():
		seed_from_official_mastery()
		return
	var keys: Array = gameplay.keys()
	for i in keys.size():
		var skill_id: String = str(keys[i]).strip_edges().to_lower()
		if skill_id.is_empty():
			continue
		apply_official_mastery(skill_id, float(gameplay[keys[i]]))
	print("[BKT] pulled official gameplay matrix ", gameplay)
	SaveService.save_game()


func _mastery_of(skill_id: String) -> float:
	if not mastery_matrix.has(skill_id):
		return DEFAULT_MASTERY
	return float(mastery_matrix[skill_id])


func _bkt_param(params: Dictionary, keys: Array, fallback: float) -> float:
	for i in keys.size():
		var key: String = str(keys[i])
		if not params.has(key):
			continue
		var stored: Variant = params[key]
		if typeof(stored) == TYPE_INT or typeof(stored) == TYPE_FLOAT:
			return clampf(float(stored), 0.01, 0.5)
	return fallback


func _posterior(p_learned: float, is_correct: bool, p_guess: float = P_GUESS, p_slip: float = P_SLIP) -> float:
	if is_correct:
		var numer: float = p_learned * (1.0 - p_slip)
		var denom: float = numer + ((1.0 - p_learned) * p_guess)
		if denom <= 0.0:
			return p_learned
		return numer / denom
	var numer_wrong: float = p_learned * p_slip
	var denom_wrong: float = numer_wrong + ((1.0 - p_learned) * (1.0 - p_guess))
	if denom_wrong <= 0.0:
		return p_learned
	return numer_wrong / denom_wrong


func get_save_data() -> Dictionary:
	return {
		"mission_progress": mission_progress.duplicate(true),
		"pretest_baselines": pretest_baselines.duplicate(true),
		"learning_evidence": learning_evidence.duplicate(true),
		"learning_events": learning_events.duplicate(true),
		"max_stage_cleared_by_module": max_stage_cleared_by_module.duplicate(true),
		# Legacy field kept for older clients/detection only (see
		# SaveService._looks_like_save()); it mirrors Module 1's own ceiling,
		# since Module 1 was the sole module with real stage content when
		# this field was the single source of truth.
		"mock_max_stage_cleared": max_stage_cleared("mod_01"),
		"mastery_matrix": _export_mastery_matrix(),
		"locked_stages": locked_stages.duplicate(true),
		"cleared_stages": cleared_stages.keys(),
		"completed_lessons": completed_lessons.duplicate(),
		"credits": credits,
		"pvp_tokens": pvp_tokens,
		"profile_card": profile_card.duplicate(),
		"selected_avatar_id": current_avatar_id(),
		"selected_frame_id": current_cosmetic_id("frame"),
		"selected_badge_id": current_cosmetic_id("badge"),
		"appearance_updated_at_ms": appearance_updated_at_ms,
		"handler_appearance": handler_appearance,
		"handler_appearance_updated_at_ms": handler_appearance_updated_at_ms,
		"handler_choice_pending": handler_choice_pending,
		"unlocked_skills": unlocked_skills.duplicate(),
		"lesson_progress": lesson_progress.duplicate(true),
		"lesson_completions": lesson_completions.duplicate(true),
		"lesson_post_quiz_scores": lesson_post_quiz_scores.duplicate(true),
		"lesson_quiz_responses": lesson_quiz_responses.duplicate(true),
		"lesson_quiz_sessions": lesson_quiz_sessions.duplicate(true),
		"practice_responses": practice_responses.duplicate(true),
		"purchased_items": purchased_items.duplicate(),
		"module_1_complete": module_1_complete,
		"seen_module_intros": seen_module_intros.duplicate(),
		"tutorial_complete": tutorial_complete,
		"tutorial_skipped": tutorial_skipped,
		"onboarding_state": onboarding_state.duplicate(true),
		"chapter_progress": chapter_progress.duplicate(true),
		"story_economy_version": 2,
		"story_performance": story_performance.duplicate(true),
		"story_paid": story_paid.duplicate(true),
		"story_paid_basis": _story_paid_basis.duplicate(true),
		"story_other_cloud_basis": _story_other_cloud_basis,
		"story_reward_claims": story_reward_claims.duplicate(),
		"story_reward_basis": _story_reward_basis.duplicate(),
		"story_reward_cloud_receipt": _story_reward_cloud_receipt,
		"owned_perks": owned_perks.duplicate(),
		"perk_loadout": perk_loadout.duplicate(),
		"perk_attempts": perk_attempts.duplicate(true),
		"chapter_replay_progress": chapter_replay_progress.duplicate(true),
		"chapter_replays": chapter_replays.duplicate(true),
		"has_intel_bonus": has_intel_bonus,
		"intel_bonus_module": intel_bonus_module,
		"cloud_baseline": _cloud_baseline,
		"cloud_upload_ready": _pending_cloud_merge or _local_upload_ready,
		"wallet_basis_known": _wallet_basis_known,
		"wallet_basis_credits": _wallet_basis_credits,
		"wallet_basis_tokens": _wallet_basis_tokens,
		"evidence_basis_known": _evidence_basis_known,
		"evidence_basis_responses": _evidence_basis_responses,
		"evidence_basis_sessions": _evidence_basis_sessions,
		"evidence_basis_topics": _evidence_basis_topics.duplicate(true),
		"unconfirmed_bkt_log": _copy_bkt_log(),
		"official_mastery_hold": _official_mastery_hold.duplicate(true),
		"trace_seen_by_module": trace_seen_by_module.duplicate(true),
		"trace_missed_by_module": trace_missed_by_module.duplicate(true),
		"decision_stage_state": decision_stage_state.duplicate(true),
		"story_memory": story_memory.duplicate(true),
		"remediation_state": remediation_state.duplicate(true),
	}


func apply_save_data(data: Dictionary) -> void:
	# A snapshot replaces account state; absent legacy keys must not retain it.
	reset_to_defaults(false)
	story_reward_claims = _clean_story_claims(data.get("story_reward_claims", {}))
	_migrate_story_rewards(data)
	_story_reward_basis = _clean_story_claims(data.get("story_reward_basis", {}))
	_story_reward_cloud_receipt = str(data.get("story_reward_cloud_receipt", "")).left(64)
	var saved_missions: Variant = data.get("mission_progress", {})
	if saved_missions is Dictionary:
		mission_progress = saved_missions.duplicate(true)
	var baselines: Variant = data.get("pretest_baselines", {})
	if baselines is Dictionary:
		for module_id: String in LessonCatalog.module_ids():
			var baseline: Variant = baselines.get(module_id, {})
			if not baseline is Dictionary:
				continue
			var correct: Variant = baseline.get("correct")
			var total: Variant = baseline.get("total")
			if (correct is int or correct is float) and (total is int or total is float):
				if is_finite(float(correct)) and is_finite(float(total)) and float(total) > 0 and float(total) <= 100 and float(correct) >= 0 and float(correct) <= float(total) and float(correct) == floorf(float(correct)) and float(total) == floorf(float(total)):
					var restored: Dictionary = {"correct":int(correct), "total":int(total)}
					if baseline.get("route_version", 0) == PretestBank.ROUTE_VERSION and baseline.get("missed_ids") is Array:
						restored.merge({"route_version":PretestBank.ROUTE_VERSION, "missed_ids":baseline.missed_ids.duplicate()})
					pretest_baselines[module_id] = PretestBank.route_baseline(module_id, restored)
	_restore_learning_evidence(data.get("learning_evidence", {}))
	var completed_units: Variant = data.get("lesson_completions", {})
	if completed_units is Dictionary:
		for module_id: String in LessonCatalog.module_ids():
			for index: int in LessonCatalog.lesson_count(module_id):
				var key: String = "%s:%d" % [module_id,index]
				if completed_units.get(key, false) == true: lesson_completions[key] = true
	var practice: Variant = data.get("practice_responses", {})
	if practice is Dictionary:
		for module_id: String in LessonCatalog.module_ids():
			for question: Dictionary in ContentDB.get_module_questions(module_id):
				var id: String = str(question.get("id", ""))
				var record: Variant = practice.get(id)
				if record is Dictionary and record.get("module_id", "") == module_id and record.get("correct") is bool:
					practice_responses[id] = record.duplicate(true)
	remediation_state = Remediation.restore(data.get("remediation_state", {}))
	learning_events.clear()
	var events: Variant = data.get("learning_events", [])
	if events is Array:
		for event: Variant in events:
			if event is Dictionary:
				learning_events.append(event.duplicate(true))
	# Missing/malformed legacy wallet always means zero, never Solo conversion.
	pvp_tokens = 0
	var tokens_raw: Variant = data.get("pvp_tokens", 0)
	if typeof(tokens_raw) == TYPE_INT or typeof(tokens_raw) == TYPE_FLOAT:
		var tokens_number: float = float(tokens_raw)
		if is_finite(tokens_number) and tokens_number >= 0.0:
			pvp_tokens = int(minf(tokens_number, 2147483647.0))
	lesson_post_quiz_scores.clear()
	var checkpoints: Variant = data.get("lesson_post_quiz_scores", {})
	if checkpoints is Dictionary:
		for module_id: String in LessonCatalog.module_ids():
			var score: Variant = checkpoints.get(module_id, 0)
			if score is int or score is float:
				lesson_post_quiz_scores[module_id] = clampi(int(score), 0, 25)
	var mini_sessions: Variant = data.get("lesson_quiz_sessions", {})
	if mini_sessions is Dictionary:
		for module_id: String in LessonCatalog.module_ids():
			for index: int in LessonCatalog.lesson_count(module_id):
				var key: String = "%s:%d" % [module_id,index]
				var session: Variant = mini_sessions.get(key)
				if session is Dictionary: lesson_quiz_sessions[key] = session.duplicate(true)
	var mini_responses: Variant = data.get("lesson_quiz_responses", {})
	if mini_responses is Dictionary:
		for module_id: String in LessonCatalog.module_ids():
			var responses: Variant = mini_responses.get(module_id, {})
			if responses is Dictionary:
				var valid: Dictionary = {}
				for question_id: Variant in responses:
					if question_id is String and not question_id.is_empty() and responses[question_id] is bool:
						valid[question_id] = responses[question_id]
				if not valid.is_empty():
					lesson_quiz_responses[module_id] = valid
	max_stage_cleared_by_module.clear()
	if data.has("max_stage_cleared_by_module") and typeof(data["max_stage_cleared_by_module"]) == TYPE_DICTIONARY:
		var saved_ceilings: Dictionary = data["max_stage_cleared_by_module"] as Dictionary
		var ceiling_keys: Array = saved_ceilings.keys()
		for i in ceiling_keys.size():
			var mid: String = str(ceiling_keys[i]).strip_edges()
			if not mid.is_empty():
				max_stage_cleared_by_module[mid] = maxi(1, int(saved_ceilings[ceiling_keys[i]]))
	elif data.has("mock_max_stage_cleared"):
		# Legacy global counter only ever tracked Module 1 — the sole module
		# with real stage content before Module 2 existed — so it migrates
		# there rather than being guessed at for any other module.
		max_stage_cleared_by_module["mod_01"] = maxi(1, int(data["mock_max_stage_cleared"]))

	if data.has("mastery_matrix") and typeof(data["mastery_matrix"]) == TYPE_DICTIONARY:
		var saved_matrix: Dictionary = data["mastery_matrix"] as Dictionary
		var matrix_keys: Array = saved_matrix.keys()
		for i in matrix_keys.size():
			var skill_id: String = str(matrix_keys[i])
			if skill_id.is_empty():
				continue
			mastery_matrix[skill_id] = float(saved_matrix[matrix_keys[i]])

	locked_stages.clear()
	if data.has("locked_stages"):
		_ingest_stage_progress_set(data["locked_stages"], locked_stages)

	cleared_stages.clear()
	if data.has("cleared_stages"):
		_ingest_stage_progress_set(data["cleared_stages"], cleared_stages)
	elif max_stage_cleared("mod_01") > 1:
		for stage_n in range(1, max_stage_cleared("mod_01") + 1):
			cleared_stages[stage_progress_key("mod_01", stage_n)] = true

	if data.has("completed_lessons") and typeof(data["completed_lessons"]) == TYPE_ARRAY:
		var saved_lessons: Array = data["completed_lessons"] as Array
		completed_lessons.clear()
		for i in saved_lessons.size():
			var lesson_id: String = str(saved_lessons[i])
			if not lesson_id.is_empty() and not completed_lessons.has(lesson_id):
				completed_lessons.append(lesson_id)

	if data.has("lesson_progress") and typeof(data["lesson_progress"]) == TYPE_DICTIONARY:
		var saved_progress: Dictionary = data["lesson_progress"] as Dictionary
		lesson_progress.clear()
		var progress_keys: Array = saved_progress.keys()
		for i in progress_keys.size():
			var module_id: String = str(progress_keys[i])
			if module_id.is_empty():
				continue
			lesson_progress[module_id] = int(saved_progress[progress_keys[i]])

	if data.has("credits"):
		var credits_raw: Variant = data["credits"]
		var credits_type: int = typeof(credits_raw)
		if credits_type == TYPE_INT or credits_type == TYPE_FLOAT:
			credits = maxi(0, int(credits_raw))

	purchased_items.clear()
	if data.has("purchased_items") and typeof(data["purchased_items"]) == TYPE_ARRAY:
		var saved_items: Array = data["purchased_items"] as Array
		for i in saved_items.size():
			var item_id: String = str(saved_items[i])
			if not item_id.is_empty() and not purchased_items.has(item_id):
				purchased_items.append(item_id)

	profile_card = Avatars.card_choices(data.get("profile_card"))
	var avatar_raw: Variant = data.get("selected_avatar_id", Avatars.DEFAULT_ID)
	selected_avatar_id = str(avatar_raw) if typeof(avatar_raw) == TYPE_STRING else Avatars.DEFAULT_ID
	selected_avatar_id = current_avatar_id()
	var frame_raw: Variant = data.get("selected_frame_id", "")
	var badge_raw: Variant = data.get("selected_badge_id", "")
	selected_frame_id = frame_raw if frame_raw is String else ""
	selected_badge_id = badge_raw if badge_raw is String else ""
	selected_frame_id = current_cosmetic_id("frame")
	selected_badge_id = current_cosmetic_id("badge")
	appearance_updated_at_ms = _appearance_time(data)
	avatar_changed.emit()
	var handler_raw: String = str(data.get("handler_appearance", "original"))
	handler_appearance = handler_raw if handler_raw in ["original", "male", "female"] else "original"
	handler_appearance_updated_at_ms = maxi(0, _variant_int(data.get("handler_appearance_updated_at_ms", 0)))
	handler_choice_pending = data.get("handler_choice_pending", false) == true and handler_appearance_updated_at_ms == 0

	if data.has("unlocked_skills") and typeof(data["unlocked_skills"]) == TYPE_ARRAY:
		var saved_skills: Array = data["unlocked_skills"] as Array
		unlocked_skills.clear()
		for i in saved_skills.size():
			var skill_id: String = str(saved_skills[i])
			if not skill_id.is_empty() and not unlocked_skills.has(skill_id):
				unlocked_skills.append(skill_id)

	if data.has("module_1_complete"):
		var complete_raw: Variant = data["module_1_complete"]
		var complete_type: int = typeof(complete_raw)
		if complete_type == TYPE_BOOL:
			module_1_complete = complete_raw
		elif complete_type == TYPE_INT or complete_type == TYPE_FLOAT:
			module_1_complete = int(complete_raw) != 0

	if data.has("seen_module_intros") and typeof(data["seen_module_intros"]) == TYPE_ARRAY:
		var saved_intros: Array = data["seen_module_intros"] as Array
		seen_module_intros.clear()
		for i in saved_intros.size():
			var intro_id: String = str(saved_intros[i])
			if not intro_id.is_empty() and not seen_module_intros.has(intro_id):
				seen_module_intros.append(intro_id)

	tutorial_skipped = data.get("tutorial_skipped", false) == true
	var saved_onboarding: Variant = data.get("onboarding_state", {})
	onboarding_state = (saved_onboarding as Dictionary).duplicate(true) if saved_onboarding is Dictionary else {}
	var saved_chapters: Variant = data.get("chapter_progress", {})
	owned_perks = StoryPerks.ids(data.get("owned_perks", []))
	if "recap" not in owned_perks: owned_perks.append("recap")
	for id: String in StoryPerks.ids(data.get("perk_loadout", []), 2):
		if id in owned_perks: perk_loadout.append(id)
	var attempts: Variant = data.get("perk_attempts", [])
	if attempts is Array:
		var seen_attempts: Array[String] = []
		for raw: Variant in attempts:
			var run: Dictionary = StoryPerks.clean_run(raw)
			if run.is_empty() or run.id in seen_attempts: continue
			seen_attempts.append(run.id)
			run["assist_status"] = StoryPerks.status(run)
			for field: String in ["mistakes", "coins_awarded"]:
				var value: Variant = raw.get(field, 0)
				if (value is int or value is float) and is_finite(float(value)): run[field] = maxi(0, int(value))
			perk_attempts.append(run)
	var replay_data: Variant = data.get("chapter_replay_progress", {})
	if replay_data is Dictionary and not replay_data.is_empty(): chapter_replay_progress = SurveyChapter.clean(replay_data)
	if saved_chapters is Dictionary and saved_chapters.get(SurveyChapter.ID) is Dictionary:
		chapter_progress[SurveyChapter.ID] = SurveyChapter.clean(saved_chapters[SurveyChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(AdvisorChapter.ID) is Dictionary:
		chapter_progress[AdvisorChapter.ID] = AdvisorChapter.clean(saved_chapters[AdvisorChapter.ID])
	var replays: Variant = data.get("chapter_replays", {})
	if replays is Dictionary and replays.get(AdvisorChapter.ID) is Dictionary:
		chapter_replays[AdvisorChapter.ID] = AdvisorChapter.clean(replays[AdvisorChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(PayoutChapter.ID) is Dictionary:
		chapter_progress[PayoutChapter.ID] = PayoutChapter.clean(saved_chapters[PayoutChapter.ID])
	if replays is Dictionary and replays.get(PayoutChapter.ID) is Dictionary:
		chapter_replays[PayoutChapter.ID] = PayoutChapter.clean(replays[PayoutChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(PrizeChapter.ID) is Dictionary:
		chapter_progress[PrizeChapter.ID] = PrizeChapter.clean(saved_chapters[PrizeChapter.ID])
	if replays is Dictionary and replays.get(PrizeChapter.ID) is Dictionary:
		chapter_replays[PrizeChapter.ID] = PrizeChapter.clean(replays[PrizeChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(ConfrontationChapter.ID) is Dictionary:
		chapter_progress[ConfrontationChapter.ID] = ConfrontationChapter.clean(saved_chapters[ConfrontationChapter.ID])
	if replays is Dictionary and replays.get(ConfrontationChapter.ID) is Dictionary:
		chapter_replays[ConfrontationChapter.ID] = ConfrontationChapter.clean(replays[ConfrontationChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(DeliveryChapter.ID) is Dictionary:
		chapter_progress[DeliveryChapter.ID] = DeliveryChapter.clean(saved_chapters[DeliveryChapter.ID])
	if replays is Dictionary and replays.get(DeliveryChapter.ID) is Dictionary:
		chapter_replays[DeliveryChapter.ID] = DeliveryChapter.clean(replays[DeliveryChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(WalletCodeChapter.ID) is Dictionary:
		chapter_progress[WalletCodeChapter.ID] = WalletCodeChapter.clean(saved_chapters[WalletCodeChapter.ID])
	if replays is Dictionary and replays.get(WalletCodeChapter.ID) is Dictionary:
		chapter_replays[WalletCodeChapter.ID] = WalletCodeChapter.clean(replays[WalletCodeChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(FamiliarNameChapter.ID) is Dictionary:
		chapter_progress[FamiliarNameChapter.ID] = FamiliarNameChapter.clean(saved_chapters[FamiliarNameChapter.ID])
	if replays is Dictionary and replays.get(FamiliarNameChapter.ID) is Dictionary:
		chapter_replays[FamiliarNameChapter.ID] = FamiliarNameChapter.clean(replays[FamiliarNameChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(RecoveryPressureChapter.ID) is Dictionary:
		chapter_progress[RecoveryPressureChapter.ID] = RecoveryPressureChapter.clean(saved_chapters[RecoveryPressureChapter.ID])
	if replays is Dictionary and replays.get(RecoveryPressureChapter.ID) is Dictionary:
		chapter_replays[RecoveryPressureChapter.ID] = RecoveryPressureChapter.clean(replays[RecoveryPressureChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(SafeCallbackChapter.ID) is Dictionary:
		chapter_progress[SafeCallbackChapter.ID] = SafeCallbackChapter.clean(saved_chapters[SafeCallbackChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(VoiceControlChapter.ID) is Dictionary:
		chapter_progress[VoiceControlChapter.ID] = VoiceControlChapter.clean(saved_chapters[VoiceControlChapter.ID])
	if replays is Dictionary and replays.get(VoiceControlChapter.ID) is Dictionary:
		chapter_replays[VoiceControlChapter.ID] = VoiceControlChapter.clean(replays[VoiceControlChapter.ID])
	if replays is Dictionary and replays.get(SafeCallbackChapter.ID) is Dictionary:
		chapter_replays[SafeCallbackChapter.ID] = SafeCallbackChapter.clean(replays[SafeCallbackChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(DontHangUpChapter.ID) is Dictionary:
		chapter_progress[DontHangUpChapter.ID] = DontHangUpChapter.clean(saved_chapters[DontHangUpChapter.ID])
	if replays is Dictionary and replays.get(DontHangUpChapter.ID) is Dictionary:
		chapter_replays[DontHangUpChapter.ID] = DontHangUpChapter.clean(replays[DontHangUpChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(KnownDetailsChapter.ID) is Dictionary:
		chapter_progress[KnownDetailsChapter.ID] = KnownDetailsChapter.clean(saved_chapters[KnownDetailsChapter.ID])
	if replays is Dictionary and replays.get(KnownDetailsChapter.ID) is Dictionary:
		chapter_replays[KnownDetailsChapter.ID] = KnownDetailsChapter.clean(replays[KnownDetailsChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(HelpfulCallerChapter.ID) is Dictionary:
		chapter_progress[HelpfulCallerChapter.ID] = HelpfulCallerChapter.clean(saved_chapters[HelpfulCallerChapter.ID])
	if replays is Dictionary and replays.get(HelpfulCallerChapter.ID) is Dictionary:
		chapter_replays[HelpfulCallerChapter.ID] = HelpfulCallerChapter.clean(replays[HelpfulCallerChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(KeepCodeChapter.ID) is Dictionary:
		chapter_progress[KeepCodeChapter.ID] = KeepCodeChapter.clean(saved_chapters[KeepCodeChapter.ID])
	if replays is Dictionary and replays.get(KeepCodeChapter.ID) is Dictionary:
		chapter_replays[KeepCodeChapter.ID] = KeepCodeChapter.clean(replays[KeepCodeChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(HereToHelpChapter.ID) is Dictionary:
		chapter_progress[HereToHelpChapter.ID] = HereToHelpChapter.clean(saved_chapters[HereToHelpChapter.ID])
	if replays is Dictionary and replays.get(HereToHelpChapter.ID) is Dictionary:
		chapter_replays[HereToHelpChapter.ID] = HereToHelpChapter.clean(replays[HereToHelpChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(ConsistentStoryChapter.ID) is Dictionary:
		chapter_progress[ConsistentStoryChapter.ID] = ConsistentStoryChapter.clean(saved_chapters[ConsistentStoryChapter.ID])
	if replays is Dictionary and replays.get(ConsistentStoryChapter.ID) is Dictionary:
		chapter_replays[ConsistentStoryChapter.ID] = ConsistentStoryChapter.clean(replays[ConsistentStoryChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(ExceptionChapter.ID) is Dictionary:
		chapter_progress[ExceptionChapter.ID] = ExceptionChapter.clean(saved_chapters[ExceptionChapter.ID])
	if replays is Dictionary and replays.get(ExceptionChapter.ID) is Dictionary:
		chapter_replays[ExceptionChapter.ID] = ExceptionChapter.clean(replays[ExceptionChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(RealOfficeChapter.ID) is Dictionary:
		chapter_progress[RealOfficeChapter.ID] = RealOfficeChapter.clean(saved_chapters[RealOfficeChapter.ID])
	if replays is Dictionary and replays.get(RealOfficeChapter.ID) is Dictionary:
		chapter_replays[RealOfficeChapter.ID] = RealOfficeChapter.clean(replays[RealOfficeChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(MaskHoldsChapter.ID) is Dictionary:
		chapter_progress[MaskHoldsChapter.ID] = MaskHoldsChapter.clean(saved_chapters[MaskHoldsChapter.ID])
	if replays is Dictionary and replays.get(MaskHoldsChapter.ID) is Dictionary:
		chapter_replays[MaskHoldsChapter.ID] = MaskHoldsChapter.clean(replays[MaskHoldsChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(GiftChapter.ID) is Dictionary:
		chapter_progress[GiftChapter.ID] = GiftChapter.clean(saved_chapters[GiftChapter.ID])
	if replays is Dictionary and replays.get(GiftChapter.ID) is Dictionary:
		chapter_replays[GiftChapter.ID] = GiftChapter.clean(replays[GiftChapter.ID])
	if saved_chapters is Dictionary and saved_chapters.get(PreviewHelper.ID) is Dictionary:
		chapter_progress[PreviewHelper.ID] = PreviewHelper.clean(saved_chapters[PreviewHelper.ID])
	if replays is Dictionary and replays.get(PreviewHelper.ID) is Dictionary:
		chapter_replays[PreviewHelper.ID] = PreviewHelper.clean(replays[PreviewHelper.ID])
	if saved_chapters is Dictionary and saved_chapters.get(EveryoneHasIt.ID) is Dictionary:
		chapter_progress[EveryoneHasIt.ID] = EveryoneHasIt.clean(saved_chapters[EveryoneHasIt.ID])
	if replays is Dictionary and replays.get(EveryoneHasIt.ID) is Dictionary:
		chapter_replays[EveryoneHasIt.ID] = EveryoneHasIt.clean(replays[EveryoneHasIt.ID])
	if saved_chapters is Dictionary and saved_chapters.get(FourConnections.ID) is Dictionary:
		chapter_progress[FourConnections.ID] = FourConnections.clean(saved_chapters[FourConnections.ID])
	if replays is Dictionary and replays.get(FourConnections.ID) is Dictionary:
		chapter_replays[FourConnections.ID] = FourConnections.clean(replays[FourConnections.ID])
	if saved_chapters is Dictionary and saved_chapters.get(CloseConnection.ID) is Dictionary:
		chapter_progress[CloseConnection.ID] = CloseConnection.clean(saved_chapters[CloseConnection.ID])
	if replays is Dictionary and replays.get(CloseConnection.ID) is Dictionary:
		chapter_replays[CloseConnection.ID] = CloseConnection.clean(replays[CloseConnection.ID])
	if data.has("tutorial_complete"):
		var tutorial_raw: Variant = data["tutorial_complete"]
		var tutorial_type: int = typeof(tutorial_raw)
		if tutorial_type == TYPE_BOOL:
			tutorial_complete = tutorial_raw
		elif tutorial_type == TYPE_INT or tutorial_type == TYPE_FLOAT:
			tutorial_complete = int(tutorial_raw) != 0

	if data.has("has_intel_bonus"):
		var bonus_raw: Variant = data["has_intel_bonus"]
		var bonus_type: int = typeof(bonus_raw)
		if bonus_type == TYPE_BOOL:
			has_intel_bonus = bonus_raw
		elif bonus_type == TYPE_INT or bonus_type == TYPE_FLOAT:
			has_intel_bonus = int(bonus_raw) != 0
	if data.has("intel_bonus_module"):
		intel_bonus_module = str(data["intel_bonus_module"])

	if data.has("trace_seen_by_module"):
		trace_seen_by_module = _normalize_trace_history(data["trace_seen_by_module"])
	else:
		trace_seen_by_module = _empty_trace_history()
	if data.has("trace_missed_by_module"):
		trace_missed_by_module = _normalize_trace_history(data["trace_missed_by_module"])
	else:
		trace_missed_by_module = _empty_trace_history()
	# Older saves have no decision checkpoints; they simply start Stage 1 fresh.
	decision_stage_state = _normalize_decision_state(data.get("decision_stage_state", {}))
	story_memory = _normalize_story_memory(data.get("story_memory", {}))

	if module_1_complete:
		cleared_stages[stage_progress_key("mod_01", 10)] = true
	_restore_cloud_reconcile_state(data)
	_normalize_mastery_keys()
	# Portrait listeners must see the restored tutorial flags as well.
	handler_appearance_changed.emit()
	progress_changed.emit()


func _restore_cloud_reconcile_state(data: Dictionary) -> void:
	_cloud_baseline = ""
	_unconfirmed_bkt_log.clear()
	_official_mastery_hold = {}
	_cloud_upload_pinned = false
	_local_upload_ready = false
	_verified_upload = false
	_pending_cloud_merge = false
	_wallet_basis_known = false
	_wallet_basis_credits = 0
	_wallet_basis_tokens = 0
	_evidence_basis_known = false
	_evidence_basis_responses = 0
	_evidence_basis_sessions = 0
	_evidence_basis_topics = {}
	var baseline_raw: Variant = data.get("cloud_baseline", "")
	var baseline: String = str(baseline_raw) if baseline_raw is String else ""
	if baseline == "unconfirmed" or baseline == "empty" or baseline == "known":
		_cloud_baseline = baseline
	var log_raw: Variant = data.get("unconfirmed_bkt_log", [])
	if log_raw is Array:
		for step: Variant in log_raw:
			if step is Dictionary:
				_unconfirmed_bkt_log.append((step as Dictionary).duplicate(true))
	var hold_raw: Variant = data.get("official_mastery_hold", {})
	if hold_raw is Dictionary:
		for hold_id: Variant in (hold_raw as Dictionary).keys():
			var hold_skill: String = str(hold_id).strip_edges().to_lower()
			var hold_value: Variant = (hold_raw as Dictionary)[hold_id]
			if hold_skill in _OFFICIAL_SKILLS and (hold_value is int or hold_value is float) and is_finite(float(hold_value)):
				_official_mastery_hold[hold_skill] = float(hold_value)
	if data.has("cloud_upload_ready"):
		_cloud_upload_pinned = true
		_pending_cloud_merge = bool(data["cloud_upload_ready"])
	if data.has("wallet_basis_known"):
		_wallet_basis_known = bool(data["wallet_basis_known"])
		_wallet_basis_credits = _variant_int(data.get("wallet_basis_credits", 0))
		_wallet_basis_tokens = _variant_int(data.get("wallet_basis_tokens", 0))
	if data.has("evidence_basis_known"):
		_evidence_basis_known = bool(data["evidence_basis_known"])
		_evidence_basis_responses = _variant_int(data.get("evidence_basis_responses", 0))
		_evidence_basis_sessions = _variant_int(data.get("evidence_basis_sessions", 0))
		_evidence_basis_topics = {}
		var basis_topics: Variant = data.get("evidence_basis_topics", {})
		if basis_topics is Dictionary:
			for topic_id: Variant in basis_topics.keys():
				_evidence_basis_topics[str(topic_id)] = _variant_int(basis_topics[topic_id])


func _copy_bkt_log() -> Array:
	var copy: Array = []
	for step: Dictionary in _unconfirmed_bkt_log:
		copy.append(step.duplicate(true))
	return copy


## Cloud history stays in place. Offline answers are applied on top of it,
## and every other field keeps both sides when they touched different data.
func reconcile_cloud_snapshot(cloud: Dictionary) -> void:
	absorb_reflected_pretest_hold(cloud.get("mastery_matrix", {}))
	var held_mastery: Dictionary = _official_mastery_hold.duplicate(true)
	var local: Dictionary = get_save_data()
	var log: Array[Dictionary] = []
	for step: Dictionary in _unconfirmed_bkt_log:
		log.append(step.duplicate(true))
	var basis_known: bool = _wallet_basis_known
	var basis_credits: int = _wallet_basis_credits
	var basis_tokens: int = _wallet_basis_tokens
	var evidence_basis_known: bool = _evidence_basis_known
	var evidence_basis_responses: int = _evidence_basis_responses
	var evidence_basis_sessions: int = _evidence_basis_sessions
	var evidence_basis_topics: Dictionary = _evidence_basis_topics.duplicate(true)
	var merged: Dictionary = _merge_unconfirmed_progress(cloud, local, basis_known, basis_credits, basis_tokens, evidence_basis_known, evidence_basis_responses, evidence_basis_sessions, evidence_basis_topics)
	# Keep the log through a failed POST and through a stale GET. Replay starts
	# from the cloud prior, and steps already visible in that snapshot are skipped.
	var persisted_log: Array = []
	for step: Dictionary in log:
		persisted_log.append(step.duplicate(true))
	merged["unconfirmed_bkt_log"] = persisted_log
	apply_save_data(merged)
	_official_mastery_hold = held_mastery
	_replay_bkt_log(log, cloud.get("pretest_baselines", {}))
	_cloud_baseline = "known"
	_pending_cloud_merge = false
	_wallet_basis_known = true
	_wallet_basis_credits = credits
	_wallet_basis_tokens = pvp_tokens
	_note_evidence_basis()
	_verified_upload = true
	_local_upload_ready = true
	_cloud_upload_pinned = false
	progress_changed.emit()


func _merge_unconfirmed_progress(cloud: Dictionary, local: Dictionary, basis_known: bool, basis_credits: int, basis_tokens: int, evidence_basis_known: bool, evidence_basis_responses: int, evidence_basis_sessions: int, evidence_basis_topics: Dictionary) -> Dictionary:
	var merged: Dictionary = cloud.duplicate(true)
	merged["lesson_progress"] = _max_int_dict(cloud.get("lesson_progress", {}), local.get("lesson_progress", {}))
	merged["lesson_completions"] = _union_dict_keys(cloud.get("lesson_completions", {}), local.get("lesson_completions", {}))
	merged["lesson_post_quiz_scores"] = _max_int_dict(cloud.get("lesson_post_quiz_scores", {}), local.get("lesson_post_quiz_scores", {}))
	merged["max_stage_cleared_by_module"] = _max_int_dict(cloud.get("max_stage_cleared_by_module", {}), local.get("max_stage_cleared_by_module", {}))
	merged["mock_max_stage_cleared"] = maxi(_variant_int(cloud.get("mock_max_stage_cleared", 0)), _variant_int(local.get("mock_max_stage_cleared", 0)))
	var merged_credits: int = _combine_wallet(_variant_int(cloud.get("credits", 0)), _variant_int(local.get("credits", 0)), basis_known, basis_credits)
	var cloud_claims: Dictionary = _clean_story_claims(cloud.get("story_reward_claims", {}))
	var local_claims: Dictionary = _clean_story_claims(local.get("story_reward_claims", {}))
	var claims: Dictionary = _union_dict_keys(cloud_claims, local_claims)
	var cloud_receipt: String = JSON.stringify([_variant_int(cloud.get("credits", 0)),cloud_claims]).sha256_text()
	if not claims.is_empty():
		# Reconcile the rest of the wallet separately, then add each fixed award
		# once. Signed residuals preserve credits already spent on other items.
		var cloud_other: int = _variant_int(cloud.get("credits", 0)) - _story_claim_value(cloud_claims)
		var local_other: int = _variant_int(local.get("credits", 0)) - _story_claim_value(local_claims)
		var basis_other: int = basis_credits - _story_claim_value(_clean_story_claims(local.get("story_reward_basis", {})))
		var merged_other: int = local_other + maxi(0, cloud_other - basis_other) if basis_known else maxi(cloud_other, local_other)
		merged_credits = maxi(0, merged_other + _story_claim_value(claims))
		if str(local.get("story_reward_cloud_receipt", "")) == cloud_receipt:
			merged_credits = _variant_int(local.get("credits", 0))
	merged["story_reward_claims"] = claims
	merged["story_reward_basis"] = claims.duplicate()
	merged["story_reward_cloud_receipt"] = cloud_receipt
	var merged_tokens: int = _combine_wallet(_variant_int(cloud.get("pvp_tokens", 0)), _variant_int(local.get("pvp_tokens", 0)), basis_known, basis_tokens)
	if cloud.get("story_economy_version", 0) == 2 or local.get("story_economy_version", 0) == 2:
		var local_paid: Dictionary = StoryRewards.clean_paid(local.get("story_paid", {}))
		var cloud_paid: Dictionary = StoryRewards.clean_paid(cloud.get("story_paid", {}))
		var paid: Dictionary = StoryRewards.join_paid(local_paid, cloud_paid)
		# Apply the existing non-story wallet policy to signed residuals, then
		# add the confirmed story entitlement once, never as two offline deltas.
		var local_other: int = _variant_int(local.get("credits", 0)) - StoryRewards.total(local_paid)
		var cloud_other: int = _variant_int(cloud.get("credits", 0)) - StoryRewards.total(cloud_paid)
		var basis_other: int = basis_credits - StoryRewards.total(StoryRewards.clean_paid(local.get("story_paid_basis", local_paid)))
		if local.get("story_other_cloud_basis") is int or local.get("story_other_cloud_basis") is float: basis_other = _variant_int(local.story_other_cloud_basis)
		var merged_other: int = local_other + maxi(0, cloud_other - basis_other) if basis_known else maxi(local_other, cloud_other)
		merged_credits = maxi(0, merged_other + StoryRewards.total(paid))
		merged["story_paid"] = paid
		merged["story_paid_basis"] = paid.duplicate(true)
		merged["story_other_cloud_basis"] = cloud_other
		merged["story_economy_version"] = 2
		var performance: Dictionary = (local.get("story_performance", {}) as Dictionary).duplicate(true)
		for chapter: String in (cloud.get("story_performance", {}) as Dictionary):
			var entry: Dictionary = cloud.story_performance[chapter]
			if not performance.has(chapter): performance[chapter] = entry.duplicate(true)
			else:
				if StoryRewards.base(chapter, entry.get("completion", {})) > StoryRewards.base(chapter, performance[chapter].get("completion", {})): performance[chapter].completion = entry.completion
				for objective: String in entry.get("objectives", {}):
					if not performance[chapter].objectives.has(objective): performance[chapter].objectives[objective] = entry.objectives[objective]
		merged["story_performance"] = performance
	merged["credits"] = merged_credits
	merged["pvp_tokens"] = merged_tokens
	merged["wallet_basis_known"] = true
	merged["wallet_basis_credits"] = merged_credits
	merged["wallet_basis_tokens"] = merged_tokens
	merged["completed_lessons"] = _union_strings(cloud.get("completed_lessons", []), local.get("completed_lessons", []))
	merged["cleared_stages"] = _union_strings(cloud.get("cleared_stages", []), local.get("cleared_stages", []))
	merged["unlocked_skills"] = _union_strings(cloud.get("unlocked_skills", []), local.get("unlocked_skills", []))
	merged["purchased_items"] = _union_strings(cloud.get("purchased_items", []), local.get("purchased_items", []))
	# A removal is a real appearance choice too. The newest full look wins.
	var handler_source: Dictionary = local if _variant_int(local.get("handler_appearance_updated_at_ms",0)) > _variant_int(cloud.get("handler_appearance_updated_at_ms",0)) else cloud
	merged["handler_appearance"] = handler_source.get("handler_appearance", "original")
	merged["handler_appearance_updated_at_ms"] = _variant_int(handler_source.get("handler_appearance_updated_at_ms",0))
	merged["handler_choice_pending"] = int(merged.handler_appearance_updated_at_ms) == 0 and (local.get("handler_choice_pending", false) == true or cloud.get("handler_choice_pending", false) == true)
	if _appearance_time(local) > _appearance_time(cloud):
		for key: String in ["selected_avatar_id", "selected_frame_id", "selected_badge_id", "profile_card", "appearance_updated_at_ms"]:
			if local.has(key):
				merged[key] = local[key]
	merged["owned_perks"] = _union_strings(cloud.get("owned_perks", []), local.get("owned_perks", []), ["recap"])
	merged["seen_module_intros"] = _union_strings(cloud.get("seen_module_intros", []), local.get("seen_module_intros", []))
	merged["locked_stages"] = _union_dict_keys(cloud.get("locked_stages", {}), local.get("locked_stages", {}))
	merged["pretest_baselines"] = PretestBank.merge_baselines(cloud.get("pretest_baselines", {}), local.get("pretest_baselines", {}))
	merged["practice_responses"] = _union_missing_keys(cloud.get("practice_responses", {}), local.get("practice_responses", {}))
	merged["lesson_quiz_responses"] = _union_quiz_responses(cloud.get("lesson_quiz_responses", {}), local.get("lesson_quiz_responses", {}))
	merged["lesson_quiz_sessions"] = _merge_mini_sessions(cloud.get("lesson_quiz_sessions", {}), local.get("lesson_quiz_sessions", {}))
	merged["mission_progress"] = _union_missing_keys(cloud.get("mission_progress", {}), local.get("mission_progress", {}))
	merged["chapter_progress"] = _union_missing_keys(cloud.get("chapter_progress", {}), local.get("chapter_progress", {}))
	var cloud_survey: Dictionary = (cloud.get("chapter_progress", {}) as Dictionary).get(SurveyChapter.ID, {})
	var local_survey: Dictionary = (local.get("chapter_progress", {}) as Dictionary).get(SurveyChapter.ID, {})
	if not cloud_survey.is_empty() or not local_survey.is_empty():
		# Preserve the original completed exhibit; active attempts merge errors.
		merged.chapter_progress[SurveyChapter.ID] = SurveyChapter.clean(cloud_survey) if cloud_survey.get("completed", false) else SurveyChapter.merge_attempt(cloud_survey, local_survey)
	merged["chapter_replay_progress"] = SurveyChapter.merge_attempt(cloud.get("chapter_replay_progress", {}), local.get("chapter_replay_progress", {}))
	_merge_investigation_reports(merged,local)
	_merge_perk_progress(merged, local)
	merged["learning_events"] = _union_events(cloud.get("learning_events", []), local.get("learning_events", []))
	var merged_evidence: Dictionary = _merge_evidence(cloud.get("learning_evidence", {}), local.get("learning_evidence", {}), evidence_basis_known, evidence_basis_responses, evidence_basis_sessions, evidence_basis_topics)
	merged["learning_evidence"] = merged_evidence
	merged["evidence_basis_known"] = true
	merged["evidence_basis_responses"] = _variant_int(merged_evidence.get("responses", 0))
	merged["evidence_basis_sessions"] = _variant_int(merged_evidence.get("sessions", 0))
	var merged_topics: Dictionary = {}
	var merged_topic_raw: Variant = merged_evidence.get("topics", {})
	if merged_topic_raw is Dictionary:
		for topic_id: Variant in merged_topic_raw.keys():
			merged_topics[str(topic_id)] = _variant_int(merged_topic_raw[topic_id])
	merged["evidence_basis_topics"] = merged_topics
	merged["mastery_matrix"] = _merge_mastery(cloud.get("mastery_matrix", {}), local.get("mastery_matrix", {}), cloud.get("lesson_progress", {}), local.get("lesson_progress", {}))
	merged["tutorial_complete"] = bool(cloud.get("tutorial_complete", false)) or bool(local.get("tutorial_complete", false))
	merged["tutorial_skipped"] = bool(cloud.get("tutorial_skipped", false)) or bool(local.get("tutorial_skipped", false))
	merged["module_1_complete"] = bool(cloud.get("module_1_complete", false)) or bool(local.get("module_1_complete", false))
	merged["has_intel_bonus"] = bool(cloud.get("has_intel_bonus", false)) or bool(local.get("has_intel_bonus", false))
	merged["cloud_baseline"] = "known"
	merged["cloud_upload_ready"] = true
	return merged


func _note_evidence_basis() -> void:
	_evidence_basis_known = true
	_evidence_basis_responses = _variant_int(learning_evidence.get("responses", 0))
	_evidence_basis_sessions = _variant_int(learning_evidence.get("sessions", 0))
	_evidence_basis_topics = {}
	var topics: Variant = learning_evidence.get("topics", {})
	if topics is Dictionary:
		for topic_id: Variant in topics.keys():
			_evidence_basis_topics[str(topic_id)] = _variant_int(topics[topic_id])


func _combine_wallet(cloud_value: int, local_value: int, basis_known: bool, basis: int) -> int:
	if not basis_known:
		return maxi(cloud_value, local_value)
	# Earnings on each side since the verified balance are applied once.
	# A lower cloud value is an older snapshot, not a second copy of the balance.
	var cloud_gain: int = maxi(0, cloud_value - basis)
	return maxi(0, local_value + cloud_gain)


func _merge_mastery(cloud_raw: Variant, local_raw: Variant, cloud_lessons_raw: Variant, local_lessons_raw: Variant) -> Dictionary:
	var merged: Dictionary = {}
	if cloud_raw is Dictionary:
		merged = (cloud_raw as Dictionary).duplicate(true)
	if not local_raw is Dictionary:
		return merged
	var logged: Dictionary = {}
	for step: Dictionary in _unconfirmed_bkt_log:
		var logged_skill: String = str(step.get("skill", "")).strip_edges()
		if not logged_skill.is_empty():
			logged[logged_skill] = true
	var cloud_lessons: Dictionary = cloud_lessons_raw if cloud_lessons_raw is Dictionary else {}
	var local_lessons: Dictionary = local_lessons_raw if local_lessons_raw is Dictionary else {}
	var local: Dictionary = local_raw
	for key: Variant in local.keys():
		var skill: String = str(key)
		if _official_mastery_hold.has(skill):
			continue
		if logged.has(skill):
			continue
		var local_value: float = float(local[key])
		# A stored 0.10 with no answer, pretest, or checkpoint is the prior.
		# Copying it would wipe a cloud skill the player has not assessed.
		if _is_unassessed_prior(skill, local_value):
			continue
		var module_id: String = str(LEARNING_MODULES.get(skill, ""))
		var cloud_lesson: int = _variant_int(cloud_lessons.get(module_id, 0))
		var local_lesson: int = _variant_int(local_lessons.get(module_id, 0))
		if not merged.has(skill) or local_lesson > cloud_lesson:
			merged[skill] = local_value
	for held_id: Variant in _official_mastery_hold.keys():
		var held_skill: String = str(held_id)
		if mastery_matrix.has(held_skill):
			merged[held_skill] = float(mastery_matrix[held_skill])
	return merged


func _next_bkt_step_id(skill_id: String) -> String:
	_bkt_step_seq += 1
	return "%s-%d-%d" % [skill_id, _bkt_step_seq, Time.get_ticks_usec()]


func _replay_bkt_log(log: Array[Dictionary], cloud_baselines: Variant) -> void:
	var baselines: Dictionary = cloud_baselines if cloud_baselines is Dictionary else {}
	var skip_counts: Dictionary = _reflected_bkt_prefix(log)
	_drop_reflected_bkt_steps(skip_counts)
	# Kept steps must describe the mastery this replay uploads. A posterior left
	# on the pre-rebase prior never matches the stored snapshot, so a later
	# reconcile would apply the same answer again.
	var kept_updates: Dictionary = {}
	for kept: Dictionary in _unconfirmed_bkt_log:
		var kept_skill: String = str(kept.get("skill", "")).strip_edges()
		if str(kept.get("op", "")) == "seed" or kept_skill.is_empty():
			continue
		if not kept_updates.has(kept_skill):
			kept_updates[kept_skill] = []
		(kept_updates[kept_skill] as Array).append(kept)
	var seen_updates: Dictionary = {}
	for step: Dictionary in log:
		var skill: String = str(step.get("skill", "")).strip_edges()
		if skill.is_empty() or _official_mastery_hold.has(skill):
			continue
		if str(step.get("op", "")) == "seed":
			if int(skip_counts.get(skill, 0)) > 0:
				continue
			var module_id: String = str(LEARNING_MODULES.get(skill, ""))
			if not module_id.is_empty() and baselines.has(module_id):
				continue
			apply_official_mastery(skill, float(step.get("value", DEFAULT_MASTERY)))
			continue
		var seen: int = int(seen_updates.get(skill, 0))
		seen_updates[skill] = seen + 1
		if seen < int(skip_counts.get(skill, 0)):
			continue
		var prior: float = _apply_mastery_step(
			skill,
			bool(step.get("correct", false)),
			float(step.get("p_g", P_GUESS)),
			float(step.get("p_s", P_SLIP)),
			float(step.get("p_t", P_TRANSIT)),
		)
		var kept_steps: Array = kept_updates.get(skill, [])
		var kept_index: int = seen - int(skip_counts.get(skill, 0))
		if kept_index < kept_steps.size():
			var kept_step: Dictionary = kept_steps[kept_index]
			kept_step["prior"] = prior
			kept_step["posterior"] = float(mastery_matrix[skill])


func _drop_reflected_bkt_steps(skip_counts: Dictionary) -> void:
	var seen_updates: Dictionary = {}
	var remaining: Array[Dictionary] = []
	for step: Dictionary in _unconfirmed_bkt_log:
		var skill: String = str(step.get("skill", "")).strip_edges()
		var reflected: int = int(skip_counts.get(skill, 0))
		if str(step.get("op", "")) == "seed":
			if reflected > 0:
				continue
			remaining.append(step)
			continue
		var seen: int = int(seen_updates.get(skill, 0))
		seen_updates[skill] = seen + 1
		if seen < reflected:
			continue
		remaining.append(step)
	_unconfirmed_bkt_log = remaining


## How many leading answers for each skill are already present in the cloud
## mastery this replay is about to update. A later retry then applies only the tail.
func _reflected_bkt_prefix(log: Array[Dictionary]) -> Dictionary:
	var grouped: Dictionary = {}
	for step: Dictionary in log:
		if str(step.get("op", "")) == "seed":
			continue
		var skill: String = str(step.get("skill", "")).strip_edges()
		if skill.is_empty():
			continue
		if not grouped.has(skill):
			grouped[skill] = []
		var bucket: Array = grouped[skill]
		bucket.append(step)
		grouped[skill] = bucket
	var skip_counts: Dictionary = {}
	for skill_id: Variant in grouped.keys():
		var skill: String = str(skill_id)
		# A held topic still has the local posterior, not the cloud snapshot.
		# Matching that posterior is not proof the cloud has received the step.
		if _official_mastery_hold.has(skill):
			skip_counts[skill] = 0
			continue
		var steps: Array = grouped[skill]
		var current: float = _mastery_of(skill)
		var skip: int = 0
		var previous_posterior: float = 0.0
		var have_previous: bool = false
		for index: int in steps.size():
			var raw_step: Variant = steps[index]
			if not raw_step is Dictionary:
				break
			var step: Dictionary = raw_step
			if not step.has("posterior"):
				break
			var posterior: float = float(step["posterior"])
			if have_previous:
				if not step.has("prior") or not is_equal_approx(float(step["prior"]), previous_posterior):
					break
			if is_equal_approx(current, posterior):
				skip = index + 1
			previous_posterior = posterior
			have_previous = true
		skip_counts[skill] = skip
	return skip_counts


func _variant_int(raw: Variant) -> int:
	if raw is int or raw is float:
		return int(raw)
	return 0


func _max_int_dict(cloud_raw: Variant, local_raw: Variant) -> Dictionary:
	var merged: Dictionary = {}
	if cloud_raw is Dictionary:
		var cloud: Dictionary = cloud_raw
		for key: Variant in cloud.keys():
			merged[str(key)] = _variant_int(cloud[key])
	if local_raw is Dictionary:
		var local: Dictionary = local_raw
		for key: Variant in local.keys():
			var id: String = str(key)
			merged[id] = maxi(_variant_int(merged.get(id, 0)), _variant_int(local[key]))
	return merged


func _union_strings(cloud_raw: Variant, local_raw: Variant, defaults: Array = []) -> Array:
	var merged: Array = []
	var seen: Dictionary = {}
	var sources: Array = [cloud_raw, local_raw]
	for source: Variant in sources:
		if not source is Array:
			continue
		for entry: Variant in source:
			var text: String = str(entry).strip_edges()
			if text.is_empty() or seen.has(text) or defaults.has(text):
				continue
			seen[text] = true
			merged.append(text)
	return merged


func _union_dict_keys(cloud_raw: Variant, local_raw: Variant) -> Dictionary:
	var merged: Dictionary = {}
	var sources: Array = [cloud_raw, local_raw]
	for source: Variant in sources:
		if not source is Dictionary:
			continue
		var data: Dictionary = source
		for key: Variant in data.keys():
			merged[str(key)] = true
	return merged


## Keep offline charges and the attempt that spent them together on reconnect.
func _merge_perk_progress(merged: Dictionary, local: Dictionary) -> void:
	if local.has("perk_loadout"): merged["perk_loadout"] = StoryPerks.ids(local.perk_loadout, 2)
	var ledger: Dictionary = {}
	for data: Dictionary in [merged, local]:
		if not data.get("perk_attempts") is Array: continue
		for raw: Variant in data.perk_attempts:
			if not raw is Dictionary or not raw.has("id"): continue
			var prior: Dictionary = ledger.get(raw.id, {})
			if prior.get("completed", false): continue
			var attempt: Dictionary = raw.duplicate(true)
			if not prior.is_empty() and not attempt.get("completed", false):
				StoryPerks.merge_uses(attempt, prior)
			ledger[raw.id] = attempt
	merged["perk_attempts"] = ledger.values()
	merged["chapter_replays"] = _union_missing_keys(merged.get("chapter_replays", {}), local.get("chapter_replays", {}))
	for field: String in ["chapter_progress", "chapter_replays"]:
		if not local.get(field) is Dictionary: continue
		for key: Variant in local[field]:
			if not key is String or not key.ends_with("_ch_05"): continue
			if not merged[field].get(key) is Dictionary or not local[field][key] is Dictionary: continue
			_merge_hearing_charges(key, merged[field], local[field][key])
	var checkpoints: Array = merged.chapter_progress.values() + merged.chapter_replays.values() + [merged.chapter_replay_progress]
	for snapshot: Variant in checkpoints:
		if not snapshot is Dictionary or snapshot.get("completed", false) or not snapshot.get("perk_run") is Dictionary: continue
		var run: Dictionary = snapshot.perk_run
		var attempt: Dictionary = ledger.get(run.get("id", ""), {})
		if attempt.is_empty() or attempt.get("chapter") != run.get("chapter"): continue
		StoryPerks.merge_uses(attempt, run)
		snapshot.perk_run = StoryPerks.clean_run(attempt)

## A shield and its missed counter must survive sync as a pair. Never combine replays.
func _merge_hearing_charges(id: String, chapters: Dictionary, incoming: Dictionary) -> void:
	var definition: GDScript = story_definition(id)
	if definition == null: return
	var remote: Dictionary = definition.clean(chapters[id])
	var offline: Dictionary = definition.clean(incoming)
	var attempt_id: String = remote.perk_run.get("id", "")
	if remote.completed or attempt_id.is_empty() or offline.perk_run.get("id") != attempt_id: return
	if remote.perk_run.uses.is_empty() and offline.perk_run.uses.is_empty(): return
	if offline.completed:
		chapters[id] = offline
		return
	var newer: bool = offline.solved.size() > remote.solved.size()
	if offline.solved.size() == remote.solved.size() and offline.phase == "debate" and remote.phase == "debate":
		newer = offline.mistakes > remote.mistakes
	var result: Dictionary = offline if newer else remote
	var other: Dictionary = remote if newer else offline
	StoryPerks.merge_uses(result.perk_run, other.perk_run)
	for index: int in 4:
		result.round_errors[index] = maxi(result.round_errors[index], other.round_errors[index])
	for field: String in ["mistakes", "restarts", "comic_errors"]:
		result[field] = maxi(result[field], other[field])
	result.hint_used = remote.hint_used or offline.hint_used
	for objective: String in other.get("star_blocked", []):
		StoryRewards.block(result, id, objective)
	chapters[id] = result

## Reconcile a saved case file only within the same investigation attempt.
func _merge_investigation_reports(merged: Dictionary, local: Dictionary) -> void:
	for field: String in ["chapter_progress","chapter_replays"]:
		if not local.get(field) is Dictionary: continue
		if not merged.get(field) is Dictionary: merged[field] = {}
		for chapter: GDScript in [AdvisorChapter,PayoutChapter,PrizeChapter]:
			var id: String = chapter.ID
			if not local[field].get(id) is Dictionary: continue
			var incoming: Dictionary = local[field][id]
			if not incoming.get("report") is Dictionary: continue
			if not merged[field].get(id,{}) is Dictionary: continue
			var remote: Dictionary = merged[field].get(id,{})
			if remote.is_empty():
				merged[field][id] = chapter.clean(incoming)
				continue
			var saved: Dictionary = chapter.clean(remote)
			var draft: Dictionary = chapter.clean(incoming)
			var run: String = str(saved.perk_run.get("id",""))
			if saved.sealed or run.is_empty() or draft.perk_run.get("id") != run: continue
			if draft.phase != "seal" and not draft.sealed: continue
			if saved.phase != "seal" or draft.sealed:
				draft.mistakes = maxi(saved.mistakes,draft.mistakes)
				draft.hint_used = saved.hint_used or draft.hint_used
				for blocked: String in saved.star_blocked:
					if not draft.star_blocked.has(blocked): draft.star_blocked.append(blocked)
				merged[field][id] = draft
			else:
				remote.report = chapter.ReportRules.merge(chapter.report_definition(saved),saved.get("report",{}),draft.report)

func _union_missing_keys(cloud_raw: Variant, local_raw: Variant) -> Dictionary:
	var merged: Dictionary = {}
	if cloud_raw is Dictionary:
		merged = (cloud_raw as Dictionary).duplicate(true)
	if local_raw is Dictionary:
		var local: Dictionary = local_raw
		for key: Variant in local.keys():
			if not merged.has(key):
				merged[key] = local[key]
	return merged


func _union_quiz_responses(cloud_raw: Variant, local_raw: Variant) -> Dictionary:
	var merged: Dictionary = {}
	if cloud_raw is Dictionary:
		merged = (cloud_raw as Dictionary).duplicate(true)
	if not local_raw is Dictionary:
		return merged
	var local: Dictionary = local_raw
	for module_id: Variant in local.keys():
		if typeof(local[module_id]) != TYPE_DICTIONARY:
			continue
		var local_module: Dictionary = local[module_id]
		var combined: Dictionary = {}
		if merged.get(module_id) is Dictionary:
			combined = (merged[module_id] as Dictionary).duplicate(true)
		for question_id: Variant in local_module.keys():
			if not combined.has(question_id):
				combined[question_id] = local_module[question_id]
		merged[module_id] = combined
	return merged


func _union_events(cloud_raw: Variant, local_raw: Variant) -> Array:
	var merged: Array = []
	var seen: Dictionary = {}
	var sources: Array = [cloud_raw, local_raw]
	for source: Variant in sources:
		if not source is Array:
			continue
		for entry: Variant in source:
			if not entry is Dictionary:
				continue
			var event: Dictionary = entry
			var event_id: String = str(event.get("event_id", "")).strip_edges()
			if event_id.is_empty() or seen.has(event_id):
				continue
			seen[event_id] = true
			merged.append(event.duplicate(true))
	return merged


func _merge_evidence(cloud_raw: Variant, local_raw: Variant, basis_known: bool, basis_responses: int, basis_sessions: int, basis_topics: Dictionary) -> Dictionary:
	var cloud: Dictionary = cloud_raw if cloud_raw is Dictionary else {}
	var local: Dictionary = local_raw if local_raw is Dictionary else {}
	var topics: Dictionary = {}
	var cloud_topics: Dictionary = cloud.get("topics", {}) if cloud.get("topics", {}) is Dictionary else {}
	var local_topics: Dictionary = local.get("topics", {}) if local.get("topics", {}) is Dictionary else {}
	var topic_ids: Dictionary = {}
	for source: Dictionary in [cloud_topics, local_topics, basis_topics]:
		for key: Variant in source.keys():
			topic_ids[str(key)] = true
	for key: Variant in topic_ids.keys():
		var id: String = str(key)
		topics[id] = _combine_wallet(_variant_int(cloud_topics.get(id, 0)), _variant_int(local_topics.get(id, 0)), basis_known, _variant_int(basis_topics.get(id, 0)))
	var responses: int = _combine_wallet(_variant_int(cloud.get("responses", 0)), _variant_int(local.get("responses", 0)), basis_known, basis_responses)
	if responses <= 0:
		return {}
	var sessions: int = _combine_wallet(_variant_int(cloud.get("sessions", 0)), _variant_int(local.get("sessions", 0)), basis_known, basis_sessions)
	var cloud_first: int = _variant_int(cloud.get("first_at", 0))
	var local_first: int = _variant_int(local.get("first_at", 0))
	var first_at: int = 0
	if cloud_first > 0 and local_first > 0:
		first_at = mini(cloud_first, local_first)
	elif cloud_first > 0:
		first_at = cloud_first
	else:
		first_at = local_first
	return {
		"topics": topics,
		"responses": responses,
		"sessions": maxi(1, sessions),
		"first_at": first_at,
		"last_at": maxi(_variant_int(cloud.get("last_at", 0)), _variant_int(local.get("last_at", 0))),
	}


## Normalizes either representation of a stage-progress set (cleared_stages
## or locked_stages) into module-scoped keys. Accepts already-canonical
## "module_id:stage_id" strings unchanged (idempotent — re-ingesting a
## normalized save reproduces the identical set, no duplicates) and migrates
## legacy raw stage numbers (int, float, or a bare numeric string) into
## Module 1, the only module with real stage content before Module 2 existed.
func _ingest_stage_progress_set(raw: Variant, target: Dictionary) -> void:
	var entries: Array = []
	if typeof(raw) == TYPE_ARRAY:
		entries = raw as Array
	elif typeof(raw) == TYPE_DICTIONARY:
		entries = (raw as Dictionary).keys()
	else:
		return
	for i in entries.size():
		var key: String = _normalize_stage_progress_key(entries[i])
		if not key.is_empty():
			target[key] = true


func _normalize_stage_progress_key(entry: Variant) -> String:
	if typeof(entry) == TYPE_INT or typeof(entry) == TYPE_FLOAT:
		var stage_id: int = int(entry)
		return stage_progress_key("mod_01", stage_id) if stage_id > 0 else ""
	if typeof(entry) != TYPE_STRING and typeof(entry) != TYPE_STRING_NAME:
		return ""
	var text: String = str(entry).strip_edges()
	if text.is_empty():
		return ""
	var colon: int = text.find(":")
	if colon > 0:
		var module_part: String = text.substr(0, colon).strip_edges()
		var stage_part: String = text.substr(colon + 1).strip_edges()
		if not module_part.is_empty() and stage_part.is_valid_int() and int(stage_part) > 0:
			return stage_progress_key(module_part, int(stage_part))
		return ""
	if text.is_valid_int():
		var legacy_id: int = int(text)
		return stage_progress_key("mod_01", legacy_id) if legacy_id > 0 else ""
	return ""


## Memory keeps the 0.10 prior so recommendations and the threat matrix
## stay unchanged. Saves and uploads omit that prior unless an assessment
## actually produced it.
func _is_unassessed_prior(skill_id: String, value: float) -> bool:
	return is_equal_approx(value, DEFAULT_MASTERY) and not _skill_has_assessment(skill_id)


func _skill_has_assessment(skill_id: String) -> bool:
	var skill: String = skill_id.strip_edges().to_lower()
	if skill.is_empty():
		return false
	if has_graded_evidence(skill):
		return true
	var module_id: String = str(LEARNING_MODULES.get(skill, ""))
	if not module_id.is_empty() and pretest_baselines.has(module_id):
		return true
	if not module_id.is_empty() and int(lesson_post_quiz_scores.get(module_id, 0)) > 0:
		return true
	if not module_id.is_empty():
		var quizzes: Variant = lesson_quiz_responses.get(module_id, {})
		if quizzes is Dictionary and not (quizzes as Dictionary).is_empty():
			return true
	for question_id: Variant in practice_responses.keys():
		var record: Variant = practice_responses[question_id]
		if not record is Dictionary:
			continue
		if str(record.get("skill", "")) == skill:
			return true
		if not module_id.is_empty() and str(record.get("module_id", "")) == module_id:
			return true
	for step: Dictionary in _unconfirmed_bkt_log:
		if str(step.get("skill", "")).strip_edges().to_lower() == skill:
			return true
	return false


func _export_mastery_matrix() -> Dictionary:
	var exported: Dictionary = {}
	var keys: Array = mastery_matrix.keys()
	for i in keys.size():
		var skill_id: String = str(keys[i])
		var value: float = float(mastery_matrix[keys[i]])
		if _is_unassessed_prior(skill_id, value):
			continue
		exported[skill_id] = value
	return exported


func _normalize_mastery_keys() -> void:
	var next: Dictionary = {}
	for i in _OFFICIAL_SKILLS.size():
		var skill_id: String = _OFFICIAL_SKILLS[i]
		var value: float = DEFAULT_MASTERY
		if mastery_matrix.has(skill_id):
			value = float(mastery_matrix[skill_id])
		next[skill_id] = value
	mastery_matrix = next


func has_graded_evidence(skill_id: String) -> bool:
	var topics: Dictionary = learning_evidence.get("topics", {})
	return int(topics.get(skill_id.to_lower(), 0)) > 0


func has_assessment_evidence(skill_id: String) -> bool:
	return _skill_has_assessment(skill_id)


func _plausible_learning_time(value: int) -> bool:
	return value >= EARLIEST_LEARNING_TIME \
		and value <= int(Time.get_unix_time_from_system()) + LEARNING_TIME_FUTURE_SKEW


func _record_graded_response(skill_id: String, now: int) -> void:
	if not AuthService.is_signed_in() or Router.is_tutorial or skill_id not in _OFFICIAL_SKILLS:
		return
	var previous: int = int(learning_evidence.get("last_at", 0))
	if int(learning_evidence.get("first_at", 0)) <= 0:
		learning_evidence["first_at"] = now
	if previous <= 0 or now - previous >= LEARNING_SESSION_IDLE_SECONDS:
		learning_evidence["sessions"] = int(learning_evidence.get("sessions", 0)) + 1
	learning_evidence["last_at"] = maxi(now, previous)
	learning_evidence["responses"] = int(learning_evidence.get("responses", 0)) + 1
	var topics: Dictionary = learning_evidence.get("topics", {})
	topics[skill_id] = int(topics.get(skill_id, 0)) + 1
	learning_evidence["topics"] = topics


func learning_support_eligible(now: int = -1) -> bool:
	if not AuthService.is_signed_in() or needs_tutorial() or Router.is_tutorial:
		return false
	var first: int = int(learning_evidence.get("first_at", 0))
	var clock: int = int(Time.get_unix_time_from_system()) if now < 0 else now
	return _plausible_learning_time(first) and clock - first >= SUPPORT_GRACE_SECONDS \
		and int(learning_evidence.get("responses", 0)) >= 10 \
		and int(learning_evidence.get("sessions", 0)) >= 2


func _restore_learning_evidence(raw: Variant) -> void:
	learning_evidence = {}
	if not raw is Dictionary:
		return
	var topics: Variant = raw.get("topics", {})
	if not topics is Dictionary:
		return
	var clean_topics: Dictionary = {}
	var responses: int = 0
	for skill: String in _OFFICIAL_SKILLS:
		var count: Variant = topics.get(skill, 0)
		if (count is int or count is float) and is_finite(float(count)):
			var safe_count: int = clampi(int(count), 0, 1000000)
			if safe_count > 0:
				clean_topics[skill] = safe_count
				responses += safe_count
	var sessions: Variant = raw.get("sessions", 0)
	if not (sessions is int or sessions is float) or not is_finite(float(sessions)):
		return
	if responses <= 0:
		return
	learning_evidence = {"topics": clean_topics, "responses": responses,
		"sessions": clampi(int(sessions), 1, responses)}
	# An implausible time is dropped, never repaired; the topic counts stay valid evidence.
	var first: int = _restored_learning_time(raw.get("first_at", 0))
	var last: int = _restored_learning_time(raw.get("last_at", 0))
	if first > 0:
		learning_evidence["first_at"] = first
		learning_evidence["last_at"] = maxi(first, last)
	elif last > 0:
		learning_evidence["last_at"] = last


func _restored_learning_time(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)):
		return 0
	return int(value) if _plausible_learning_time(int(value)) else 0


# Learning evidence is account-scoped and travels with the existing offline save.
var learning_events: Array[Dictionary] = []
const LEARNING_MODULES: Dictionary = {"phishing":"mod_01", "smishing":"mod_02", "vishing":"mod_03", "pretexting":"mod_04", "baiting":"mod_05"}

func learning_id() -> String:
	var value: String = Crypto.new().generate_random_bytes(16).hex_encode()
	return "%s-%s-4%s-a%s-%s" % [value.substr(0,8), value.substr(8,4), value.substr(13,3), value.substr(17,3), value.substr(20,12)]

func record_learning_event(kind: String, module_id: String, fields: Dictionary, persist: bool = true) -> void:
	if not AuthService.is_signed_in() or module_id not in LEARNING_MODULES.values():
		return
	var event: Dictionary = fields.duplicate(true)
	var now: float = Time.get_unix_time_from_system()
	var stamp: String = Time.get_datetime_string_from_unix_time(int(now)) + ".%06dZ" % int(fmod(now, 1.0) * 1000000.0)
	event.merge({"event_id":learning_id(), "kind":kind, "module_id":module_id, "occurred_at":stamp}, true)
	learning_events.append(event)
	if persist:
		_save_progress()

func begin_learning_attempt(module_id: String, stage_id: int) -> String:
	if not AuthService.is_signed_in():
		return ""
	var attempt: String = learning_id()
	record_learning_event("stage", module_id, {"attempt_id":attempt, "stage":stage_id, "outcome":"started"})
	return attempt

func finish_learning_attempt(attempt: String, module_id: String, stage_id: int, outcome: String, details: Dictionary = {}) -> void:
	if not attempt.is_empty():
		var fields: Dictionary = {"attempt_id":attempt, "stage":stage_id, "outcome":outcome}
		if not details.is_empty():
			fields["details"] = details.duplicate(true)
		record_learning_event("stage", module_id, fields)

func acknowledge_learning_events(ids: Array) -> void:
	var remaining: Array[Dictionary] = []
	for event: Dictionary in learning_events:
		if event.get("event_id", "") not in ids:
			remaining.append(event)
	learning_events = remaining
