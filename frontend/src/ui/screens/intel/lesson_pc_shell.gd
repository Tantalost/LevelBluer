extends "res://src/ui/components/terminal_workspace.gd"
## Lesson-specific shortcuts, evidence indicators and report wording.
var case_app: String = ""
var case_title: String = ""
var case_kind: IntelPixelIcon.Kind = IntelPixelIcon.Kind.ENVELOPE
var unread: bool = true
var _handler_talking: bool = false
var _handler_idle: String = "calm"
var _handler_warning: bool = false
## Hosted portraits resolve through the shared delivery catalog and device cache.
## Unavailable portraits retain the selected Handler instead of blocking the activity.
const HANDLER_CRT_ASSETS: Dictionary[String, String] = {
	"calm": "handler_crt_calm_v1",
	"talking": "handler_crt_talking_v1",
	"thinking": "handler_crt_thinking_v1",
	"concerned": "handler_crt_concerned_v1",
	"smiling": "handler_crt_smiling_v1",
}

func _ready() -> void:
	communication_mode = true
	session_title = "SYS://SCHOOL-01   /   LOCAL SESSION"
	checklist_title = "CASE BUFFER"
	checklist = PackedStringArray(["DETAILS", "VERIFIED", "REPORTED"])
	if case_app.is_empty():
		add_app("Inbox", "Mail", IntelPixelIcon.Kind.ENVELOPE)
		add_app("Browser", "Browser", IntelPixelIcon.Kind.TERMINAL)
		add_app("Directory", "Directory", IntelPixelIcon.Kind.BADGE)
		add_app("File Sandbox", "Files", IntelPixelIcon.Kind.FOLDER)
		add_app("Evidence", "Evidence", IntelPixelIcon.Kind.CODEX)
		add_app("Quarantine", "Quarantine", IntelPixelIcon.Kind.LOCK)
	else:
		add_app(case_app, case_app, case_kind)
	super._ready()
	communication_active_changed.connect(_set_handler_talking)
	PlayerManager.handler_appearance_changed.connect(_refresh_handler)
	AssetManager.sync_finished.connect(_handler_assets_ready)
	_refresh_handler()
	refresh_badges()
	log_action("mount /school/local\nOK   %02d application%s online" % [shortcuts.size(), "s" if shortcuts.size() > 1 else ""])
	log_action("Case: " + case_title + "\nOpen " + ("Mail" if case_app.is_empty() else case_app) + " to inspect the request.")
	set_case_state(false, false, false)

func _set_handler_talking(active: bool) -> void:
	_handler_talking = active
	_refresh_handler()

func _handler_assets_ready(_success: bool) -> void:
	_refresh_handler()

func _refresh_handler() -> void:
	var expression: String = "thinking" if _show_history else ("concerned" if _handler_warning else ("talking" if _handler_talking else _handler_idle))
	var portrait: Texture2D = AssetManager.get_texture(HANDLER_CRT_ASSETS[expression])
	if portrait == null:
		var fallback: Dictionary[String, String] = {"calm":"npc_calm", "talking":"npc_talk", "thinking":"npc_thoughtfulness", "concerned":"npc_doubt", "smiling":"npc_smile"}
		portrait = AssetManager.get_handler_texture(fallback[expression], PlayerManager.handler_appearance)
	set_speaker_portrait(portrait)
	# The generated portraits already contain their green phosphor treatment.
	_portrait.modulate = Color.WHITE

func log_action(message: String, current: bool = true) -> void:
	if current: _handler_warning = false
	super.log_action(message, current)

func refresh_badges() -> void:
	set_app_badge("Inbox" if case_app.is_empty() else case_app, "Unread request", unread)

func set_case_state(inspected: bool, verified: bool, reported: bool) -> void:
	_handler_idle = "smiling" if reported else ("thinking" if inspected or verified else "calm")
	_refresh_handler()
	set_indicators([inspected, verified, reported])
	var message: String = "1 UNREAD" if unread else "REQUEST OPENED"
	set_home_status("LOCAL   /   %02d APPS     •     %s" % [shortcuts.size(), "CASE CLOSED" if reported else message])

func result(message: String, warning: bool) -> void:
	show_result("WARNING  /  ACTION BLOCKED" if warning else "CASE CLOSED  /  REPORT SAVED", message, warning)
	_handler_warning = warning
	if not warning: _handler_idle = "smiling"
	_refresh_handler()
