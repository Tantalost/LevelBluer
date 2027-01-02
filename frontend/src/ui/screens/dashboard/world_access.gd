extends RefCounted
## Read-only guidance. Use the same chapter gates as Deploy.
static func snapshot() -> Dictionary:
	var modules: Array[Dictionary] = []
	var lessons: Array[Dictionary] = LessonCatalog.modules()
	var next: Dictionary = {}
	for i: int in lessons.size():
		var id: String = str(lessons[i].id)
		var chapters: Array[Dictionary] = []
		var accessible: bool = false
		for number: int in range(1, 6):
			var key: String = "%s_ch_%02d" % [id, number]
			var reason: String = PlayerManager.story_access_reason(key)
			var completed: bool = bool(PlayerManager.chapter_progress.get(key, {}).get("completed", false))
			accessible = accessible or reason.is_empty()
			var row: Dictionary = {"id": number, "title": "CHAPTER %02d" % number,
				"status": "CLEARED" if completed else ("AVAILABLE" if reason.is_empty() else "LOCKED"),
				"done": completed, "reason": reason}
			chapters.append(row)
			if next.is_empty() and not completed:
				next = {"module": i + 1, "chapter": number, "reason": reason}
		modules.append({"id": id, "name": str(lessons[i].title), "summary": str(lessons[i].get("desc", "")),
			"title": "MODULE %d / %s" % [i + 1, lessons[i].title], "status": "AVAILABLE" if accessible else "LOCKED",
			"reason": "Open Deploy to choose a chapter." if accessible else str(chapters[0].reason),
			"done": PlayerManager.deployment_lesson_count(id), "total": LessonCatalog.lesson_count(id), "chapters": chapters})
	var result: Dictionary = {"modules": modules, "badge": "!", "route": &"lessons", "action": "OPEN LESSONS", "locked": true}
	if PlayerManager.needs_tutorial():
		result.merge({"heading": "TUTORIAL REQUIRED", "short": "Use DEPLOY to\nfinish the tutorial",
			"hint": "Finish the guided tutorial in Deploy.", "explanation": "Finish the guided tutorial in Deploy to open World."})
	elif next.is_empty():
		result.merge({"heading": "STORY COMPLETE", "short": "All chapters\ncomplete", "badge": "OK", "route": &"progress",
			"action": "VIEW PROGRESS", "locked": false, "hint": "Review your progress.", "explanation": "You finished every story chapter."}, true)
	else:
		var location: String = "MODULE %d / CHAPTER %d" % [next.module, next.chapter]
		if str(next.reason).is_empty():
			result.merge({"heading": location, "short": "Chapter %d\nready" % next.chapter, "badge": "GO",
				"route": &"stage_select", "action": "OPEN DEPLOY", "locked": false,
				"hint": location + " is ready.", "explanation": "Open Deploy to continue the story."}, true)
		else:
			result.merge({"heading": location, "short": "Open Lessons\nfor requirements", "hint": next.reason,
				"explanation": location + "\n" + str(next.reason)})
	return result
