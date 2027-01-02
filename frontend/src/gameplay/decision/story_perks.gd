extends RefCounted
## Explicit story-only capability policy. Never imported by assessment gameplay.
const CHAPTER: String = "mod_01_ch_01"
const VERSION: int = 1
const IDS: Array[String] = ["recap", "perspective", "reference", "shield"]
const DATA: Dictionary = {
	"recap": {"name":"Case Recap", "cost":0, "glyph":"capacity", "color":"8FF0E6", "effect":"Pin recent facts in order. Review what happened before you make your next move.", "limit":"Once per chapter"},
	"perspective": {"name":"Fresh Perspective", "cost":100, "glyph":"skill", "color":"4FE0D4", "effect":"Spotlight a detail worth checking. You still choose the evidence.", "limit":"Once per investigation or hearing"},
	"reference": {"name":"Cross-Reference", "cost":150, "glyph":"sandbox", "color":"97BEFF", "effect":"Compare two records. Spot changed addresses and repeated words.", "limit":"Reusable with two records"},
	"shield": {"name":"Second Chance", "cost":150, "glyph":"shield", "color":"4FE0D4", "effect":"Your first wrong counter costs no credibility or star. Try again to prove the claim.", "limit":"Automatic / Once per hearing"}
}

static func restriction(id: String, chapter: String, phase: String = "") -> String:
	if chapter.is_empty(): return ""
	var hearing: bool = chapter.ends_with("_ch_05")
	if hearing and phase in ["animatic", "aftermath", "lights", "done"]: return "The hearing has ended."
	if id == "shield":
		if not hearing: return "Available in Chapter 5 hearings only."
		if phase in ["final", "admission", "comic"]: return "The debate has ended."
	if id == "reference" and not hearing and chapter not in [CHAPTER, "mod_01_ch_02"]:
		return "This chapter has no pair of mail records. Try a hearing."
	if id == "perspective" and phase in ["seal", "sleep", "closing"]: return "Investigation complete."
	return ""

static func label_for(run: Dictionary, id: String, phase: String, records: Array) -> String:
	var count: int = int(run.get("uses", {}).get(id, 0))
	if count > 0 and id != "reference": return "USED"
	if id == "shield": return "AUTO / ARMED" if phase == "debate" else "DEBATE ONLY"
	if id == "reference" and records.size() < 2: return "NEED TWO RECORDS"
	if allowed(run, id, "story_chapter", phase, records): return "USE"
	return "WAIT FOR INVESTIGATION" if phase == "day" else "UNAVAILABLE HERE"

# Questions point to evidence without supplying a grading key or selecting a target.
static func focus_for(chapter: String, phase: String) -> Array:
	var prompts: Dictionary = {
		"sort":["REQUEST","What does each sender expect you to do next?"],
		"highlight":["TRADE-OFF","Read the promised benefit beside the condition attached to it."],
		"notes":["AFTER THE @","Compare the mailbox domains, even when the display names sound official."],
		"capture":["CONTEXT","Could a reviewer see who sent this, what they promised and what they asked for?"],
		"compare":["SIDE BY SIDE","Which details can be copied? Which ones come from a separate source?"],
		"report":["SOURCE","What can the original record support without any extra assumptions?"],
		"headers":["MAIL ROUTE","Follow the path a reply would take. Does it lead back to the person you expected?"],
		"reveal":["LINK PREVIEW","Compare the label and the address beneath it before deciding what to trust."],
		"expand":["DESTINATION","Trace past the shortcut. Which service actually owns the final address?"],
		"flaws":["BROWSER FRAME","What can you check outside the part of the page the sender designed?"],
		"timeline":["TIMESTAMPS","Which events share a minute? Zoom in on the seconds before ordering them."],
		"board":["AUDIENCE","How many people could see the same detail?"],
		"case_note":["ELAPSED TIME","Compare timestamps. What can a short gap tell you about identity?"],
		"verify":["INDEPENDENT RECORD","Which record could you reach without following instructions from the sender?"],
		"purpose":["ACTION VERB","What would the service actually do if you shared this code?"],
		"contradiction":["TWO INSTRUCTIONS","Read the service warning beside the other person's request."],
		"sources":["ORIGIN","Trace each detail back to where someone could have learned it."],
		"contact":["CONTACT HISTORY","Which contact had a history with you before this message?"],
		"sequence":["CHANGE OF REQUEST","Find the moment the conversation switches services or asks for a new action."],
		"route":["FIRST CONTACT","Who supplied the route you would use to verify the request?"],
		"claims":["OBSERVATION","Separate what you observed yourself from what you were told."],
		"identity":["CALLER LABEL","What would still prove identity if you hid the name on the screen?"],
		"permission":["AUTHORITY","Does knowing a detail give someone the right to act on it?"],
		"preserve":["ORIGINAL CONTEXT","Which record keeps both the source and request visible?"],
		"refusal":["CONTROL","Which choice lets you verify without someone directing your next move?"],
		"request":["SCOPE","What would you disclose if you followed the request exactly?"],
		"approval":["EXCEPTION","Who can approve a change to the normal procedure?"],
		"match":["LIMITS","What does each record prove on its own?"],
		"offer":["HIDDEN COST","Which step would you need to take to receive the offer?"],
		"inspect":["FILE TYPE","Look beyond the icon. What type of file would actually open?"],
		"meaning":["ENDORSEMENT","Read what the person actually tried before trusting their recommendation."],
		"warn":["SAFE WARNING","How could you warn someone without spreading the original risk?"],
		"note":["ATTRIBUTION","Which links connect the events without identifying a person?"]
	}
	if chapter == "mod_01_ch_02" and phase == "compare": return ["LETTER SHAPES","Scan the addresses side by side. Then compare how each message opens and closes."]
	if chapter == "mod_02_ch_01" and phase == "verify": return ["PAYMENT STATUS","Compare the delivery fee in the text with the payment line on your saved order."]
	return prompts.get(phase, ["EVIDENCE","Which detail can you confirm independently?"])

static func common_words(left: String, right: String) -> String:
	var words: PackedStringArray = []
	var other: PackedStringArray = right.to_lower().split(" ", false)
	for word: String in left.to_lower().split(" ", false):
		var key: String = word.lstrip("('“").rstrip(".,!?')”")
		if key.length() < 5 or key in ["their","about","there","would","could","which","these","those"] or key in words: continue
		for token: String in other:
			if token.lstrip("('“").rstrip(".,!?')”") == key:
				words.append(key)
				break
		if words.size() >= 4: break
	return "  /  ".join(words)

static func ids(raw: Variant, limit: int = 4) -> Array[String]:
	var result: Array[String] = []
	if raw is Array:
		for value: Variant in raw:
			if value is String and value in IDS and not result.has(value) and result.size() < limit: result.append(value)
	return result

static func new_run(id: String, loadout: Array[String], replay: bool, known: bool = true, chapter_id: String = CHAPTER) -> Dictionary:
	return {"id":id, "chapter":chapter_id, "content_version":1, "perk_version":VERSION, "loadout":loadout.duplicate(), "replay":replay, "known":known, "uses":{}, "events":[], "builtin_hints":0, "completed":false, "started_at":Time.get_unix_time_from_system(), "finished_at":0.0}

static func clean_run(raw: Variant) -> Dictionary:
	if not raw is Dictionary or str(raw.get("id", "")).is_empty() or raw.get("chapter") not in [CHAPTER, "mod_01_ch_02", "mod_01_ch_03", "mod_01_ch_04", "mod_01_ch_05", "mod_02_ch_01", "mod_02_ch_02", "mod_02_ch_03", "mod_02_ch_04", "mod_02_ch_05", "mod_03_ch_01", "mod_03_ch_02", "mod_03_ch_03", "mod_03_ch_04", "mod_03_ch_05", "mod_04_ch_01", "mod_04_ch_02", "mod_04_ch_03", "mod_04_ch_04", "mod_04_ch_05", "mod_05_ch_01", "mod_05_ch_02", "mod_05_ch_03", "mod_05_ch_04", "mod_05_ch_05"]: return {}
	var run: Dictionary = new_run(str(raw.id).left(80), ids(raw.get("loadout", []), 2), raw.get("replay", false) == true, raw.get("known", false) == true, str(raw.chapter))
	for key: String in ["content_version", "perk_version", "builtin_hints"]:
		var value: Variant = raw.get(key, run[key])
		if (value is int or value is float) and is_finite(float(value)): run[key] = maxi(0, int(value))
	for key: String in ["started_at", "finished_at"]:
		var value: Variant = raw.get(key, 0.0)
		if (value is int or value is float) and is_finite(float(value)): run[key] = maxf(0, float(value))
	run["completed"] = raw.get("completed", false) == true
	var uses: Variant = raw.get("uses", {})
	if uses is Dictionary:
		for id: String in IDS:
			var count: Variant = uses.get(id, 0)
			if (count is int or count is float) and is_finite(float(count)) and int(count) > 0: run.uses[id] = int(count)
	var events: Variant = raw.get("events", [])
	if events is Array:
		for event: Variant in events:
			if event is Dictionary and str(event.get("perk", "")) in IDS + ["builtin_hint"]:
				run.events.append({"perk":str(event.perk), "phase":str(event.get("phase", "")).left(24), "beat":str(event.get("beat", "")).left(8), "at":str(event.get("at", "")).left(32)})
	return run

static func merge_uses(target: Dictionary, prior: Dictionary) -> void:
	var old: Dictionary = clean_run(prior)
	if old.is_empty() or old.id != target.get("id") or old.chapter != target.get("chapter"): return
	var current: Dictionary = clean_run(target)
	var uses: Dictionary = current.uses
	var events: Array = current.events
	var slots: Array[String] = ids(target.get("loadout", []), 2)
	if old.builtin_hints > current.builtin_hints:
		for event: Dictionary in old.events:
			if event.perk == "builtin_hint" and event not in events: events.append(event)
	for id: String in old.uses:
		if int(old.uses[id]) <= int(uses.get(id, 0)): continue
		uses[id] = old.uses[id]
		if id not in slots:
			for item: String in slots.duplicate():
				if slots.size() == 2 and not uses.has(item): slots.erase(item)
			if slots.size() < 2: slots.append(id)
		for event: Dictionary in old.events:
			if event.perk == id and event not in events: events.append(event)
	target["loadout"] = slots
	target["uses"] = uses
	target["events"] = events
	target["builtin_hints"] = maxi(current.builtin_hints, old.builtin_hints)
	target["assist_status"] = status(target)

static func status(run: Dictionary, hint_used: bool = false) -> String:
	if hint_used or not (run.get("uses", {}) as Dictionary).is_empty() or int(run.get("builtin_hints", 0)) > 0: return "assisted"
	return "unassisted" if run.get("known", false) == true else "unknown"

static func allowed(run: Dictionary, id: String, context: String, phase: String, captures: Array) -> bool:
	# Deny by default: no test/checkpoint/assessment context can activate a perk.
	if context != "story_chapter" or run.get("chapter") not in [CHAPTER, "mod_01_ch_02", "mod_01_ch_03", "mod_01_ch_04", "mod_01_ch_05", "mod_02_ch_01", "mod_02_ch_02", "mod_02_ch_03", "mod_02_ch_04", "mod_02_ch_05", "mod_03_ch_01", "mod_03_ch_02", "mod_03_ch_03", "mod_03_ch_04", "mod_03_ch_05", "mod_04_ch_01", "mod_04_ch_02", "mod_04_ch_03", "mod_04_ch_04", "mod_04_ch_05", "mod_05_ch_01", "mod_05_ch_02", "mod_05_ch_03", "mod_05_ch_04", "mod_05_ch_05"] or run.get("completed", false): return false
	if not restriction(id, str(run.chapter), phase).is_empty(): return false
	if int(run.get("perk_version", 0)) != VERSION or id not in run.get("loadout", []): return false
	var phases: Array = ["day", "sort", "highlight", "notes", "capture", "seal", "sleep"] if run.chapter == CHAPTER else ["day", "compare", "report", "headers", "seal", "sleep"]
	if run.chapter == "mod_01_ch_03": phases = ["day", "reveal", "expand", "flaws", "seal", "sleep"]
	if run.chapter == "mod_01_ch_04": phases = ["day","timeline","board","case_note","seal","sleep"]
	if run.chapter == "mod_02_ch_01": phases = ["day","reveal","expand","verify","seal","sleep"]
	if run.chapter == "mod_02_ch_02": phases = ["day","purpose","contradiction","verify","seal","sleep"]
	if run.chapter == "mod_02_ch_03": phases = ["day","sources","contact","verify","seal","sleep"]
	if run.chapter == "mod_02_ch_04": phases = ["day","sequence","route","verify","seal","sleep"]
	if run.chapter == "mod_03_ch_04": phases = ["day","route","compare","report","seal","sleep"]
	if run.chapter == "mod_03_ch_03": phases = ["day","purpose","contradiction","refusal","seal","sleep"]
	if run.chapter == "mod_03_ch_02": phases = ["day","sources","permission","preserve","seal","sleep"]
	if run.chapter == "mod_04_ch_04": phases = ["day","route","match","report","seal","sleep"]
	if run.chapter == "mod_04_ch_03": phases = ["day","compare","approval","route","seal","sleep"]
	if run.chapter == "mod_04_ch_02": phases = ["day","sources","request","preserve","seal","sleep"]
	if run.chapter == "mod_05_ch_04": phases = ["day","route","match","note","seal","sleep"]
	if run.chapter == "mod_05_ch_03": phases = ["day","compare","meaning","warn","seal","sleep"]
	if run.chapter == "mod_05_ch_02": phases = ["day","sources","inspect","preserve","seal","sleep"]
	if run.chapter == "mod_05_ch_01": phases = ["day","offer","sources","route","seal","sleep"]
	if run.chapter == "mod_04_ch_01": phases = ["day","claims","compare","verify","seal","sleep"]
	if run.chapter == "mod_03_ch_01": phases = ["day","claims","identity","verify","seal","sleep"]
	if run.chapter in ["mod_01_ch_05","mod_02_ch_05","mod_03_ch_05","mod_04_ch_05","mod_05_ch_05"]: phases = ["debate","final","comic"]
	if phase not in phases: return false
	if id != "reference" and int(run.get("uses", {}).get(id, 0)) > 0: return false
	match id:
		"recap": return true
		"shield": return phase == "debate"
		"perspective": return phase in ["note","meaning","warn","inspect","offer","match", "approval", "request", "refusal", "permission", "preserve", "claims", "identity", "fee", "code", "public", "reconstruct", "sequence", "route", "sources", "contact", "purpose", "contradiction", "sort", "highlight", "notes", "capture", "compare", "report", "headers", "reveal", "expand", "verify", "flaws", "timeline", "board", "case_note", "debate", "final", "comic"]
		"reference": return phase in ["sort", "highlight", "notes", "capture", "compare", "report", "headers", "seal", "sleep", "debate", "final", "comic"] and captures.size() >= 2
	return false

static func activate(run: Dictionary, id: String, context: String, phase: String, beat: int, captures: Array) -> bool:
	if not allowed(run, id, context, phase, captures): return false
	run.uses[id] = int(run.uses.get(id, 0)) + 1
	record(run, id, phase, beat)
	return true

static func record(run: Dictionary, id: String, phase: String, beat: int) -> void:
	run.events.append({"perk":id, "phase":phase, "beat":str(beat), "at":str(Time.get_unix_time_from_system())})
