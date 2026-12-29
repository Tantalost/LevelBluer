extends RefCounted
const Rewards: GDScript = preload("res://src/gameplay/decision/story_rewards.gd")
## Authored Chapter 1 content and validation. No scene, account or network access.
const ID: String = "mod_01_ch_01"
const NUMBER: int = 1
const TITLE: String = "The Survey"
const NIGHT_BACKGROUND: String = "john_desk_night"
const FIRST_PHASE: String = "sort"
const REPLIED: String = "I replied with the requested details. At the time, it felt like another step toward getting paid."
const EXPECTED: String = "This matches something I already arranged. No unexpected action is being demanded."
const DOMAIN_SAVED: String = "A free mailbox doesn't prove a scam. But who is the client? And why do they need so much information?"
const CAPTURE_SAVED: String = "Capture saved to the exhibit: sender, subject and request together."
const FEEDBACK_VOICES: Dictionary[String, String] = {
	REPLIED: "v1794044491/M01_CH01_18A_John.mp3",
	EXPECTED: "v1794044489/M01_CH01_18B_John.mp3",
	DOMAIN_SAVED: "v1794044475/M01_CH01_24_John.mp3",
	CAPTURE_SAVED: "v1794044472/M01_CH01_26_John.mp3",
}
## Each spoken page waits for Continue before its next recorded sentence.
const VOICE_TIMINGS: Dictionary = {
  "M01_CH01_02_John.mp3": [
    0.0,
    3.82,
    6.08
  ],
  "M01_CH01_03_Eric.mp3": [
    0.0,
    1.42,
    4.18
  ],
  "M01_CH01_04_John.mp3": [
    0.0,
    2.94,
    5.38
  ],
  "M01_CH01_05_Eric.mp3": [
    0.0,
    2.6,
    3.7
  ],
  "M01_CH01_06_John.mp3": [
    0.0,
    3.22,
    6.06
  ],
  "M01_CH01_11_Eric.mp3": [
    0.0,
    1.28,
    2.98,
    4.54
  ],
  "M01_CH01_12_John.mp3": [
    0.0,
    1.38
  ],
  "M01_CH01_13_Eric.mp3": [
    0.0,
    0.92,
    2.88
  ],
  "M01_CH01_14_John.mp3": [
    0.0,
    2.26,
    4.84
  ],
  "M01_CH01_15_Jobert.mp3": [
    0.0,
    2.68,
    4.24
  ],
  "M01_CH01_16_John.mp3": [
    0.0,
    1.22,
    3.08,
    4.64
  ],
  "M01_CH01_17_John.mp3": [
    0.0,
    2.56,
    4.22,
    6.48
  ],
  "M01_CH01_19_John.mp3": [
    0.0,
    5.22,
    8.86
  ],
  "M01_CH01_22A_John.mp3": [
    0.0,
    4.56
  ],
  "M01_CH01_22B_John.mp3": [
    0.0,
    4.92
  ],
  "M01_CH01_22C_John.mp3": [
    0.0,
    2.54,
    5.38
  ],
  "M01_CH01_20_John.mp3": [
    0.0,
    2.4
  ],
  "M01_CH01_21_John.mp3": [
    0.0
  ],
  "M01_CH01_23_John.mp3": [
    0.0,
    3.14
  ],
  "M01_CH01_25_John.mp3": [
    0.0,
    2.4
  ],
  "M01_CH01_18A_John.mp3": [
    0.0,
    3.44
  ],
  "M01_CH01_18B_John.mp3": [
    0.0,
    3.52
  ],
  "M01_CH01_24_John.mp3": [
    0.0,
    3.14,
    5.32
  ],
  "M01_CH01_26_John.mp3": [
    0.0
  ],
  "M01_CH01_27_John.mp3": [
    0.0,
    3.24
  ],
  "M01_CH01_28_John.mp3": [
    0.0,
    2.64,
    5.32,
    8.5
  ]
}
const TASKS: Dictionary = {
	"sort":{"title":"01 / Sort the inbox", "voice":"v1794044485/M01_CH01_20_John.mp3", "tip":"Open a message, then drag or tap to sort.", "line":"Six messages. Which ones deserve another look?", "field":"sorted", "total":6, "next":"highlight"},
	"highlight":{"title":"02 / Read between the lines", "voice":"v1794044484/M01_CH01_21_John.mp3", "tip":"Link the reward to the hidden pay, the deadline to the ban on checking, and the two personal details.", "line":"Something about these requests feels off.", "field":"flags", "total":3, "next":"notes"},
	"notes":{"title":"03 / Trace the senders", "voice":"v1794044477/M01_CH01_23_John.mp3", "tip":"Check Mail → record the domain in Notepad.", "line":"Alright, what else feels wrong? Who actually sent these?", "field":"domains", "total":3, "next":"capture"},
	"capture":{"title":"04 / Keep the context", "voice":"v1794044473/M01_CH01_25_John.mp3", "tip":"Frame the sender, subject and request.", "line":"I'd better keep a copy. The sender, the subject, the whole request.", "field":"captures", "total":3, "next":"seal"}
}
const EVIDENCE: String = "3 evidence bundles\n\n01 · Three message captures\n02 · Sender-domain notes\n03 · Payment, pressure and personal-data clues\n\nA typo or free mailbox alone is not proof. Keep each clue connected to its request."
const SEAL_LINE: String = "I still don't know who the client is. But now I have something more useful than a feeling."
const SLEEP_LINE: String = "I put my phone down. Eric said he knew the client. Tomorrow, I'll ask him again.\n\nFor now, I need some sleep."
const SEAL_VOICE: String = "v1794044471/M01_CH01_27_John.mp3"
const SLEEP_VOICE: String = "v1794044470/M01_CH01_28_John.mp3"
const END_CAPTION: String = ""
const BASE_REWARD: int = 100
const CLEAN_BONUS: int = 25
const STAR_CREDITS: int = 25
const STAR_IDS: Array[String] = ["sort", "highlight", "capture"]
const STAR_GOALS: Dictionary = {
	"sort":"Accurate sorting / Sort all six messages without an incorrect submission.",
	"highlight":"Spot the manipulation / Mark all three requests without an incorrect selection.",
	"capture":"Preserve the evidence / Capture each exhibit correctly on its first submission."
}

static func block_star(state: Dictionary, objective: String) -> void:
	if state.has("star_blocked") and objective in STAR_IDS and objective not in state.get("star_blocked", []):
		state["star_blocked"].append(objective)

static func earned_stars(state: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if not state.get("star_tracking", false) or not state.get("completed", false): return result
	for id: String in STAR_IDS:
		if id not in state.get("star_blocked", []): result.append(id)
	return result
const Perks: GDScript = preload("res://src/gameplay/decision/story_perks.gd")
const ReportRules: GDScript = preload("res://src/gameplay/decision/investigation_report_rules.gd")

static func report_definition(state: Dictionary) -> Dictionary:
	var items: Dictionary = {}
	var sections: Array[Dictionary] = []
	var titles: Array[String] = ["Unclear payment offer", "Pressure against verification", "Unnecessary personal details"]
	var statements: Array[String] = [
		"What was I promised before I started the work?",
		"Which deadline kept me from checking with the school?",
		"What did they want to know about me, and why?",
	]
	var choices: Array = [
		["The client agreed to a fixed fee.","The offer left the payment amount open.","The mailbox proves the job was fake."],
		["The school set the deadline.","The time limit confirmed my slot.","The message pushed me to skip verification."],
		["They never justified collecting my birth date and address.","The typo tells me who wrote the email.","The reward required proof of my address."]
	]
	var explanations: Array[String] = ["The payment amount and client are unclear. A free mailbox alone does not prove fraud.", "The deadline and instruction not to ask the school discourage independent verification.", "A full birth date and home address are requested without a justified purpose. A typo alone does not prove fraud."]
	for index: int in suspicious_ids().size():
		var id: String = suspicious_ids()[index]
		var source: Dictionary = message(id)
		var slots: Array[Dictionary] = []
		for type: String in ["capture", "sender", "excerpt"]:
			var key: String = id + "_" + type
			var prerequisite: String = {"capture":"captures", "sender":"domains", "excerpt":"flags"}[type]
			var text: String = str(source.phrase)
			if type == "sender": text = str(source.address) + "\nDomain: " + str(source.address).get_slice("@", 1)
			if type == "capture": text = str(source.address) + "\n" + str(source.subject) + "\n\n" + str(source.body) + "\n" + str(source.phrase)
			items[key] = {"title":str(source.subject), "source":str(source.sender), "type":type, "text":text, "available":id in state.get(prerequisite, []), "capture_id":id if type == "capture" else ""}
			slots.append({"id":key, "label":{"capture":"Message capture", "sender":"Sender note", "excerpt":"Warning-sign excerpt"}[type], "answer":key, "prompt":{"capture":"The message showing this", "sender":"Who sent that message", "excerpt":"The wording that supports it"}[type]})
		sections.append({"id":id,"title":titles[index],"statement":statements[index],"choices":choices[index],"supported":[1,2,0][index],"explanation":explanations[index],"slots":slots})
	for id: String in ["club", "library", "receipt"]:
		var source: Dictionary = message(id)
		items[id + "_context"] = {"title":str(source.subject), "source":str(source.sender), "type":"excerpt", "text":str(source.body), "available":id in state.get("read", [])}
	for section: Dictionary in sections:
		for slot: Dictionary in section.slots:
			var kind: String = items[slot.answer].type
			var options: Array[String] = []
			for item: String in items:
				if items[item].type == kind and items[item].available: options.append(item)
			if kind == "excerpt":
				options = ["survey_excerpt","urgent_excerpt","profile_excerpt"]
				var context: String = {"survey":"receipt","urgent":"library","profile":"club"}[section.id] + "_context"
				if items[context].available: options[options.find({"survey":"urgent","urgent":"profile","profile":"survey"}[section.id]+"_excerpt")] = context
			if kind == "sender" and options.size() > 1: options.push_back(options.pop_front())
			if kind == "capture": options.reverse()
			slot.options = options
			slot.prompt = {"capture":"Which email belongs here?", "sender":"Which address sent it?", "excerpt":"Which words back this up?"}[kind]
	return {"id":"survey_report_v1", "title":"The Survey", "items":items, "sections":sections}
const MESSAGES: Array[Dictionary] = [
	{"id":"club", "sender":"Jobert", "address":"jobert@club.school.example", "subject":"Tomorrow's club meeting", "body":"Meeting at 3 PM in our usual clubroom. The same details are on the club noticeboard. Bring your project notes.", "suspicious":false},
	{"id":"survey", "sender":"Survey Rewards Team", "address":"survey.rewards@gmail.com", "subject":"Your first survey job", "body":"Thanks for joining!", "suspicious":true, "flag":"pay", "phrase":"Earn big rewards. We will tell you the payment amount after you finish.", "voice":"v1794044482/M01_CH01_22A_John.mp3", "thought":"They want my time, but won't tell me what the job pays. Who is actually hiring me?"},
	{"id":"library", "sender":"School Library", "address":"library@school.example", "subject":"Book renewal confirmed", "body":"Your requested renewal is complete. Return your book by Friday. You can check the date at the library desk; no reply is needed.", "suspicious":false},
	{"id":"urgent", "sender":"Survey Coordinator", "address":"survey.coordinator@yahoo.com", "subject":"Keep your survey slot", "body":"Your application is nearly ready.", "suspicious":true, "flag":"pressure", "phrase":"Reply with your contact number now. Do not ask the school; this offer expires in ten minutes.", "voice":"v1794044480/M01_CH01_22B_John.mp3", "thought":"A deadline AND a reason not to check with anyone. Why would verification cost me the job?"},
	{"id":"receipt", "sender":"Campus Print Desk", "address":"receipts@print.school.example", "subject":"Receipt for your print order", "body":"Your paid print order is ready for collection. This matches the order you made at the desk. No new payment or personal details are requested.", "suspicious":false},
	{"id":"profile", "sender":"Survey Profile Desk", "address":"survey.profile@gmail.com", "subject":"Complete your reward profile", "body":"Welcome to the rewards list.", "suspicious":true, "flag":"spelling", "phrase":"To recieve your reward, send your full birth date and home address in your reply.", "voice":"v1794044478/M01_CH01_22C_John.mp3", "thought":"'Recieve' could just be bad grammar. But my birth date AND my home address? They haven't even explained why they need them."}
]
static func pressure_clues(entry: Dictionary) -> Dictionary:
	var phrase: String = entry.phrase
	var body: String = entry.body
	var clues: Dictionary = {"subject":entry.subject,"number":MESSAGES.find(entry)+1}
	match entry.id:
		"survey":
			clues.question = "Which promise leaves the pay unclear?"
			clues.parts = [body,phrase.get_slice(". ",0) + ".",phrase.get_slice(". ",1),entry.subject]
			clues.pair = [1,2]
			clues.retry = "Find the promise and the sentence that puts off naming a price."
		"urgent":
			clues.question = "How do they stop me from checking?"
			clues.parts = [phrase.get_slice(". ",1).get_slice("; ",0),body,phrase.get_slice(". ",0)+".",phrase.get_slice("; ",1)]
			clues.pair = [0,3]
			clues.retry = "Look for isolation and a deadline. Both make it harder to check."
		"profile":
			clues.question = "Which two personal details do they want?"
			clues.parts = [phrase.get_slice(" and ",1).get_slice(" in ",0),phrase.get_slice(", ",0),body,phrase.get_slice("send your ",1).get_slice(" and ",0)]
			clues.pair = [0,3]
			clues.retry = "The spelling is a weak clue. Look for two private facts."
	return clues

const STORY: Array[Dictionary] = [
	{"mood":"momentum", "thought":true, "who":"John", "face":2, "voice":"v1794044509/M01_CH01_02_John.mp3", "bg":"school_gate_morning", "approach_art":"chapter1_john_rushing", "approach_sfx":"res://assets/audio/sfx/john_running_pavement.wav", "caption":"Five days before everything went wrong.", "line":"And here I was, late again. Come on, John. Just get through the gate before the bell."},
	{"who":"Eric", "face":1, "voice":"v1794044508/M01_CH01_03_Eric.mp3", "bg":"hallway_day", "line":"John! You look like you ran the whole way. No coffee today?"},
	{"who":"John", "face":2, "voice":"v1794044507/M01_CH01_04_John.mp3", "bg":"hallway_day", "line":"No coffee. No spare money either. Please tell me the meeting hasn't started."},
	{"mood":"calm", "who":"Eric", "face":1, "voice":"v1794044505/M01_CH01_05_Eric.mp3", "bg":"clubroom", "line":"Relax, you're fine. Come on. I'll save you a seat."},
	{"mood":"mystery", "thought":true, "who":"John", "face":0, "voice":"v1794044504/M01_CH01_06_John.mp3", "bg":"clubroom", "chat":true, "line":"Eric and Jobert have stepped outside. Maybe someone in the club knows a side gig. Can't hurt to ask, right?"},
	{"mood":"mystery", "who":"Eric", "face":1, "voice":"v1794044502/M01_CH01_11_Eric.mp3", "bg":"clubroom", "line":"We're back. That survey gig I mentioned? Easy work. I know the client personally."},
	{"who":"John", "face":4, "voice":"v1794044500/M01_CH01_12_John.mp3", "bg":"clubroom", "line":"Really? What's their name?"},
	{"who":"Eric", "face":2, "voice":"v1794044499/M01_CH01_13_Eric.mp3", "bg":"clubroom", "line":"Uh… I'll send you the contact. They handle everything by email."},
	{"thought":true, "who":"John", "face":0, "voice":"v1794044497/M01_CH01_14_John.mp3", "bg":"clubroom", "line":"Why did he look away? Maybe I'm overthinking it. I could really use that money."},
	{"mood":"calm", "who":"Jobert", "face":2, "voice":"v1794044496/M01_CH01_15_Jobert.mp3", "bg":"clubroom", "line":"Careful with random surveys, John. Ask me if you're unsure. We can check who's behind it."},
	{"who":"John", "face":1, "voice":"v1794044495/M01_CH01_16_John.mp3", "bg":"clubroom", "line":"Thanks. I'll take a look first. It's just a survey… right?"},
	{"mood":"mystery", "thought":true, "who":"John", "face":0, "voice":"v1794044492/M01_CH01_17_John.mp3", "bg":"classroom_sunset", "mail":true, "line":"Six new messages already? Some from school. Some about the survey. I'd better answer before I lose the job."},
	{"thought":true, "who":"John", "face":2, "voice":"v1794044487/M01_CH01_19_John.mp3", "bg":"john_desk_night", "time":"night", "line":"That night, I open my inbox again. Three messages keep bothering me. Maybe I should have looked closer."}
]
const CHAT_MESSAGES: Array[Dictionary] = [
	{"who":"John", "face":0, "text":"I miss coffee. I need a side gig before my wallet gives up."},
	{"who":"Eric", "face":1, "text":"I have a survey job. Interested?"},
	{"who":"Jobert", "face":2, "text":"Careful with random surveys. Ask me if you're unsure."},
	{"who":"John", "face":1, "text":"Send it over. I'll have a look."},
]

static func fresh() -> Dictionary:
	return {"performance_version":1,"hotspot_order":[],"version":1, "beat":0, "phase":"day", "read":[], "sorted":[], "flags":[], "domains":[], "captures":[], "mistakes":0, "hint_used":false, "sealed":false, "completed":false, "next_chapter_unlocked":false, "reward":0, "star_tracking":true, "star_blocked":[], "star_bonus_awarded":0}

static func suspicious_ids() -> Array[String]:
	return ["survey", "urgent", "profile"]

static func message(id: String) -> Dictionary:
	for entry: Dictionary in MESSAGES:
		if entry["id"] == id:
			return entry
	return {}

static func complete_evidence(state: Dictionary) -> bool:
	for id: String in suspicious_ids():
		for field: String in ["flags", "domains", "captures"]:
			if not (state.get(field, []) as Array).has(id):
				return false
	return (state.get("sorted", []) as Array).size() == MESSAGES.size() and (state.get("read", []) as Array).size() == MESSAGES.size()

static func clean(raw: Dictionary) -> Dictionary:
	var state: Dictionary = fresh()
	# An older partial/completed save cannot prove first-submission accuracy.
	state.star_tracking = raw.is_empty() or raw.get("star_tracking", false) == true
	var blocked: Variant = raw.get("star_blocked", [])
	if blocked is Array:
		for id: String in STAR_IDS:
			if id in blocked: state.star_blocked.append(id)
	var paid: Variant = raw.get("star_bonus_awarded", 0)
	if (paid is int or paid is float) and is_finite(float(paid)):
		state.star_bonus_awarded = clampi(int(paid), 0, STAR_CREDITS * 3)
	for field: String in ["read", "sorted", "flags", "domains", "captures"]:
		var values: Variant = raw.get(field, [])
		if values is Array:
			for value: Variant in values:
				var id: String = str(value)
				if not message(id).is_empty() and (field in ["read", "sorted"] or id in suspicious_ids()) and not state[field].has(id):
					state[field].append(id)
	for field: String in ["beat", "mistakes"]:
		var value: Variant = raw.get(field, 0)
		if (value is int or value is float) and is_finite(float(value)):
			state[field] = clampi(int(value), 0, STORY.size() - 1 if field == "beat" else 9999)
	state["hint_used"] = raw.get("hint_used", false) == true
	state["report"] = ReportRules.clean(report_definition(state), raw.get("report", {}) if raw.get("report") is Dictionary else {})
	state["perk_run"] = Perks.clean_run(raw.get("perk_run", {}))
	if state.perk_run.get("chapter", ID) != ID: state.perk_run = {}
	var phase: String = str(raw.get("phase", "day"))
	if phase in ["day", "sort", "highlight", "notes", "capture", "seal", "sleep", "done"]:
		state["phase"] = phase
	# Repair incomplete prerequisites rather than trusting a saved phase.
	if state["phase"] != "day" and state["read"].size() < 6:
		state["phase"] = "day"
		state["beat"] = mini(int(state["beat"]), 11)
	if state["phase"] not in ["day", "sort"] and state["sorted"].size() < 6:
		state["phase"] = "sort"
	if state["phase"] in ["notes", "capture", "seal", "sleep", "done"] and state["flags"].size() < 3:
		state["phase"] = "highlight"
	if state["phase"] in ["capture", "seal", "sleep", "done"] and state["domains"].size() < 3:
		state["phase"] = "notes"
	if state["phase"] in ["seal", "sleep", "done"] and state["captures"].size() < 3:
		state["phase"] = "capture"
	state["sealed"] = raw.get("sealed", false) == true and complete_evidence(state)
	state["completed"] = raw.get("completed", false) == true and state["sealed"]
	if state["completed"]:
		state["next_chapter_unlocked"] = true
		state["phase"] = "done"
		state["reward"] = BASE_REWARD if state.star_tracking else BASE_REWARD + (CLEAN_BONUS if Perks.status(state["perk_run"], state["hint_used"]) != "assisted" and int(state["mistakes"]) == 0 else 0)
	elif state["phase"] == "done":
		state["phase"] = "seal"
	Rewards.track(state, raw, ID)
	if state.completed and state.performance_version == 1:
		state.reward = Rewards.base(ID, state)
	return state

static func domain_matches(answer: String, id: String) -> bool:
	# Tolerate formatting, never a different/lookalike domain.
	var domain: String = str(message(id).get("address", "")).get_slice("@", 1)
	return not domain.is_empty() and answer.strip_edges().to_lower().trim_suffix(".") == domain

static func merge_attempt(cloud: Dictionary, local: Dictionary) -> Dictionary:
	if cloud.is_empty(): return clean(local) if not local.is_empty() else {}
	if local.is_empty(): return clean(cloud)
	var first: Dictionary = clean(cloud)
	var second: Dictionary = clean(local)
	var first_id: String = str(first.perk_run.get("id", ""))
	var second_id: String = str(second.perk_run.get("id", ""))
	if first_id.is_empty() or first_id != second_id:
		return second if float(second.perk_run.get("started_at", 0)) > float(first.perk_run.get("started_at", 0)) else first
	var result: Dictionary = second.duplicate(true)
	result.report = ReportRules.merge(report_definition(second), first.report, second.report)
	for field: String in ["read", "sorted", "flags", "domains", "captures", "star_blocked"]:
		for value: Variant in first[field]:
			if value not in result[field]: result[field].append(value)
	result.mistakes = maxi(int(first.mistakes), int(second.mistakes))
	result.star_tracking = first.star_tracking and second.star_tracking
	result.hint_used = first.hint_used or second.hint_used
	result.sealed = first.sealed or second.sealed
	result.completed = first.completed or second.completed
	result.star_bonus_awarded = maxi(int(first.star_bonus_awarded), int(second.star_bonus_awarded))
	result.beat = maxi(int(first.beat),int(second.beat))
	var phases: Array[String] = ["day","sort","highlight","notes","capture","seal","sleep","done"]
	result.phase = phases[maxi(phases.find(first.phase), phases.find(second.phase))]
	return clean(result)
