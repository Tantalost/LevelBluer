extends BaseScreen
## Story collection and pre-deployment loadout.
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const Perks: GDScript = preload("res://src/gameplay/decision/story_perks.gd")
var _objectives: Button
var _goals: bool = false
var _choosing: bool = false
var _unit: float = 1.0
var _layout_root: VBoxContainer
var _body: HBoxContainer
var _cards: HBoxContainer
var _network: HBoxContainer
var _slots: HBoxContainer
var _coins: Label
var _notice: Label
var _purchase_guard: int = 0
var _launch: Button
var _title: Label
var _selected: String = ""
var _deploy: bool = false
var _replay: bool = false
var _chapter_id: String = "mod_01_ch_01"
var _active: bool = false
var _testing: bool = false
var _owner: String = ""
var _signed: bool = false

class PerkArt extends Control:
	const PIXELS: Dictionary = {
		"shield":["....###....","..#######..","###########","##.......##","##.....#.##","##....##.##","##.#.##..##",".##.##..##.",".##.....##.","..##...##..","...##.##...","....###....",".....#....."],
		"perspective":["###......###","#..........#","#...####...#","...#....#...","..#..##..#..",".#..####..#.","..#..##..#..","...#....#...","#...####...#","#..........#","###......###"],
		"reference":["#####..#####","#...#..#...#","#.#.#..#.#.#","#...#..#...#","#.#.#..#.#.#","#...#..#...#","#####..#####","............","..#......#..",".##########.","..#......#.."],
		"recap":["..#######..",".##.....##.","##...#...##","#....#....#","#....#....#","#....###..#","#.........#",".#.......#.","..##...##..","...#####..."]
	}
	var kind: String
	var large: bool = false
	var elapsed: float = 0.0

	func _init(id: String, preview: bool = false) -> void:
		kind = id
		large = preview
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(large and not SettingsService.reduced_motion)

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= 1.1 or SettingsService.reduced_motion: set_process(false)
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(elapsed / 1.1, 0.0, 1.0) if is_processing() else 1.0
		var side: float = minf(size.x, size.y)
		var center: Vector2 = size * 0.5
		var tint: Color = Color(Perks.DATA[kind].color)
		if large:
			draw_rect(Rect2(Vector2.ZERO, size), Color("102857"))
			for i: int in range(0, int(size.x), 16):
				for j: int in range(0, int(size.y), 16):
					draw_rect(Rect2(i,j,3,3), Color("1e4174"))
			var skew: Vector2 = Vector2(side*0.22,0)
			draw_colored_polygon(PackedVector2Array([skew,Vector2(size.x,0),size-skew,Vector2(0,size.y)]), Color("143b65"))
			draw_circle(center, side*0.47, Color("0a2041"))
			draw_arc(center, side*0.46, t*3.0, t*3.0+4.6, 40, tint, 2.0)
			if kind == "shield":
				draw_arc(center,side*(0.34+0.15*t),0,TAU,32,Color(tint,1-t),4)
			if kind == "recap":
				for i: int in 3:
					if t*3 >= i: draw_rect(Rect2(center.x+side*(i*.2-.27), center.y+side*.34,side*.14,4),tint)
		var rows: Array = PIXELS[kind]
		var cell: float = maxf(1, floorf(side / 16))
		for y: int in rows.size():
			var row: String = rows[y]
			for x: int in row.length():
				if row[x] != "#": continue
				var pos: Vector2 = (center + (Vector2(x,y)-Vector2(row.length(),rows.size())*.5)*cell).round()
				if kind == "reference": pos.x += roundf((1-t)*side*(-.25 if x<6 else .25))
				if kind == "shield": pos.y -= roundf(pow(1-t,4)*side*.16)
				draw_rect(Rect2(pos, Vector2.ONE * cell),tint)
		if large and kind == "perspective" and t < 1:
			draw_line(Vector2(0,t*size.y),Vector2(size.x,t*size.y),Color("f3ecd6"),3)

func _ready() -> void:
	var shell: Dictionary = UI.shell(self, "PERK COLLECTION", _back)
	_layout_root = shell.layout
	_title = shell.title
	_coins = UI.label("", 28, UI.GOLD)
	_coins.autowrap_mode = TextServer.AUTOWRAP_OFF
	_coins.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_objectives = UI.button("OBJECTIVES", _toggle_goals)
	_title.get_parent().add_child(_objectives)
	_title.get_parent().add_child(_coins)
	_layout_root.add_theme_constant_override("separation", 10)
	_notice = UI.label("", 24, UI.MUTED)
	_layout_root.add_child(_notice)
	_body = HBoxContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_layout_root.add_child(_body)
	_cards = HBoxContainer.new()
	_cards.size_flags_horizontal = SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 18)
	_body.add_child(_cards)
	_network = HBoxContainer.new()
	_network.size_flags_horizontal = SIZE_EXPAND_FILL
	_network.add_theme_constant_override("separation", 20)
	_body.add_child(_network)
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", 14)
	_slots.size_flags_horizontal = SIZE_EXPAND_FILL
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	_layout_root.add_child(footer)
	footer.add_child(_slots)
	_launch = UI.button("", _deploy_chapter, true)
	footer.add_child(_launch)
	get_viewport().size_changed.connect(_refresh)
	AuthService.session_changed.connect(_account_changed)
	SaveService.cloud_fetch_completed.connect(_cloud_changed)

func on_enter(args: Dictionary) -> void:
	_deploy = bool(args.get("deploy", false))
	_replay = bool(args.get("replay", false))
	_chapter_id = str(args.get("chapter_id", Perks.CHAPTER if _deploy else ""))
	_selected = "shield" if _chapter_id.ends_with("_ch_05") else "recap"
	_goals = _deploy and _chapter_id in PlayerManager.StoryRewards.IDS
	_choosing = false
	_testing = bool(args.get("test", false))
	_owner = AuthService.participant_code()
	_signed = AuthService.is_signed_in()
	_active = true
	show()
	_refresh()

func _account_changed(_signed_in: bool) -> void:
	if _owner != AuthService.participant_code() or _signed != AuthService.is_signed_in():
		_active = false
		hide()

func _cloud_changed(_success: bool) -> void:
	_refresh()

func _checkpoint() -> Dictionary:
	if _chapter_id.is_empty(): return {}
	var snapshot: Dictionary = PlayerManager.story_checkpoint(_chapter_id, _replay)
	return snapshot if not snapshot.get("completed", false) else {}

func _toggle_goals() -> void:
	_goals = not _goals
	_choosing = false
	_refresh()

func _refresh() -> void:
	if not _active or not is_inside_tree(): return
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	_unit = clampf(get_viewport_rect().size.y * physical / 410.0, 1.0, 1.65) / physical
	var font: int = ceili(16 * _unit)
	var checkpoint: Dictionary = _checkpoint()
	var equipped: Array[String] = PlayerManager.story_loadout(_chapter_id, _replay)
	var used: Dictionary = checkpoint.get("perk_run", {}).get("uses", {})
	var locked: bool = not _chapter_id.is_empty() and not PlayerManager.story_unlocked(_chapter_id)
	if _selected.is_empty(): _selected = "recap"
	_coins.text = "%d CR" % PlayerManager.credits
	_title.text = "STORY PERKS"
	_title.add_theme_font_size_override("font_size",ceili(20*_unit))
	_coins.add_theme_font_size_override("font_size",ceili(18*_unit))
	_objectives.custom_minimum_size.x = 135*_unit
	_objectives.autowrap_mode = TextServer.AUTOWRAP_OFF
	_objectives.visible = _chapter_id in PlayerManager.StoryRewards.IDS
	_objectives.text = "PERKS" if _goals else "OBJECTIVES"
	_notice.add_theme_font_size_override("font_size",ceili(14*_unit))
	_notice.text = "DEFAULT SLOTS  /  Story only. Tests stay independent."
	if not _chapter_id.is_empty():
		_notice.text = "M%s  /  CH %s    %s" % [_chapter_id.get_slice("_",1),_chapter_id.right(2), "LOCKED" if locked else ("RESUME  /  Used slots stay locked" if not checkpoint.is_empty() else "Choose up to two tools")]
		if not locked and not _replay:
			_notice.text += "   /   Perks keep stars eligible" if _chapter_id in PlayerManager.StoryRewards.IDS else "   /   Using a perk skips the 25 CR bonus"
	UI.clear(_cards)
	UI.clear(_network)
	UI.clear(_slots)
	_cards.visible = _goals
	_network.visible = not _goals
	_slots.visible = not _goals
	_launch.visible = _deploy
	_launch.disabled = locked or _choosing
	_launch.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_launch.custom_minimum_size = Vector2(118,48)*_unit
	_launch.text = "CONTINUE" if not checkpoint.is_empty() else ("REPLAY" if _replay else "START")
	for btn: Button in [_launch,_objectives,_title.get_parent().get_child(0)]:
		btn.custom_minimum_size.y = 46*_unit
		btn.add_theme_font_size_override("font_size",font)
	if _goals:
		_build_star_objectives(not checkpoint.is_empty(),physical)
		return
	var rail: VBoxContainer = UI.column(_network,ceili(5*_unit))
	rail.size_flags_horizontal = SIZE_EXPAND_FILL
	rail.size_flags_stretch_ratio = 0.36
	for id: String in Perks.IDS:
		var item: Dictionary = Perks.DATA[id]
		var badge: String = "OWNED" if id in PlayerManager.owned_perks else "%d CR" % int(item.cost)
		if not Perks.restriction(id,_chapter_id).is_empty(): badge = "OTHER CHAPTERS"
		if id in equipped:
			badge = "EQUIPPED"
			if used.has(id): badge = "REUSABLE / LOCKED" if id == "reference" else "USED / LOCKED"
		var btn: Button = UI.button("",_inspect.bind(id))
		btn.custom_minimum_size.y = 46*_unit
		btn.size_flags_vertical = SIZE_EXPAND_FILL
		btn.accessibility_name = "%s / %s" % [item.name,badge]
		var style: StyleBoxFlat = UI.box(Color("1848a4") if id == _selected else Color("102040"),Color("4fe0d4") if id == _selected else Color("173058"),0)
		style.border_width_left = ceili(4*_unit)
		btn.add_theme_stylebox_override("normal",style)
		btn.add_theme_stylebox_override("hover",style)
		btn.add_theme_stylebox_override("pressed",UI.box(Color("173058"),UI.TEAL,0))
		rail.add_child(btn)
		var graphic: PerkArt = PerkArt.new(id)
		graphic.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
		graphic.size = Vector2.ONE*36*_unit
		graphic.position = Vector2(6,-18)*_unit
		btn.add_child(graphic)
		var title: Label = UI.label(str(item.name)+"\n"+badge,ceili(15*_unit),UI.TEAL if id == _selected else UI.TEXT)
		title.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		title.offset_left = 47*_unit
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.add_theme_constant_override("line_spacing",1)
		btn.add_child(title)
	_build_preview(equipped,used,checkpoint,locked)
	for i: int in 2:
		var id: String = equipped[i] if i < equipped.size() else ""
		var caption: String = "Empty" if id.is_empty() else str(Perks.DATA[id].name)
		var slot: Button = UI.button("%02d / %s%s" % [i+1,caption," / LOCKED" if used.has(id) else ""],_slot_pressed.bind(id))
		slot.disabled = locked or used.has(id) or id.is_empty()
		slot.size_flags_horizontal = SIZE_EXPAND_FILL
		slot.custom_minimum_size.y = 46*_unit
		slot.add_theme_font_size_override("font_size",ceili(14*_unit))
		if _choosing and not slot.disabled: UI.style_button(slot,true)
		_slots.add_child(slot)

func _build_preview(equipped: Array[String], used: Dictionary, checkpoint: Dictionary, locked: bool) -> void:
	var panel: PanelContainer = UI.panel(_network, Color("0a1730"))
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = .64
	panel.add_theme_stylebox_override("panel",UI.box(Color("0a1730"),Color("295087"),ceili(6*_unit)))
	var col: VBoxContainer = UI.column(panel,ceili(4*_unit))
	var data: Dictionary = Perks.DATA[_selected]
	var scene: HBoxContainer = HBoxContainer.new()
	scene.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(scene)
	var image: PerkArt = PerkArt.new(_selected,true)
	image.size_flags_horizontal = SIZE_EXPAND_FILL
	image.size_flags_stretch_ratio = .4
	scene.add_child(image)
	var demo: Dictionary = {"recap":"01    02    03", "perspective":"[ Who asked? ]", "reference":"Text  /  Source", "shield":"Miss   /   0 damage"}
	var display: VBoxContainer = UI.column(scene,ceili(3*_unit))
	display.size_flags_horizontal = SIZE_EXPAND_FILL
	display.size_flags_stretch_ratio = .6
	display.alignment = BoxContainer.ALIGNMENT_CENTER
	var title: Label = UI.label(str(data.name).to_upper(),ceili(18*_unit),UI.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	display.add_child(title)
	var example: Label = UI.label(demo[_selected],ceili(17*_unit),UI.TEAL)
	example.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	example.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	example.size_flags_horizontal = SIZE_EXPAND_FILL
	display.add_child(example)
	if not SettingsService.reduced_motion:
		example.create_tween().tween_property(example,"visible_ratio",1.0,.35).from(0.0)
	var reason: String = Perks.restriction(_selected,_chapter_id,str(checkpoint.get("phase","")))
	var has_slot: bool = _selected in equipped
	var owned: bool = _selected in PlayerManager.owned_perks
	var price: String = "" if owned else " / %d CR" % int(data.cost)
	var caption: String = "UNEQUIP" if has_slot else ("EQUIP" if owned else "BUY & EQUIP")
	if has_slot: reason = ""
	if not has_slot and equipped.size() == 2:
		caption = "REPLACE SLOT" if owned else "BUY & REPLACE"
		if used.has(equipped[0]) and used.has(equipped[1]): reason = "Both slots are locked for this attempt."
	if not owned and PlayerManager.credits < int(data.cost) and reason.is_empty(): reason = "Need %d more credits." % (int(data.cost)-PlayerManager.credits)
	if used.has(_selected): reason = "Slot locked. You can keep comparing records." if _selected == "reference" else "Already used. Locked until the next attempt."
	if locked: reason = "Unlock this chapter to change its tools."
	var note: String = str(data.limit) if reason.is_empty() else reason
	if _choosing: note = "Tap an unused slot below to replace it."
	col.add_child(UI.label(note,ceili(14*_unit),UI.TEAL if reason.is_empty() else UI.GOLD))
	var effect: String = str(data.effect)
	if _selected == "shield" and not _chapter_id.is_empty() and _chapter_id not in PlayerManager.StoryRewards.IDS:
		effect = "Keep your credibility on the first wrong counter. You still need to prove the claim."
	col.add_child(UI.label(effect,ceili(15*_unit)))
	var action: Button = UI.button("CANCEL" if _choosing else caption+price,_action,true)
	action.name = "PerkAction"
	action.disabled = not reason.is_empty() and not _choosing
	action.custom_minimum_size.y = 46*_unit
	action.add_theme_font_size_override("font_size",ceili(16*_unit))
	col.add_child(action)

func _build_star_objectives(frozen: bool, physical: float) -> void:
	var chapter: GDScript = PlayerManager.story_definition(_chapter_id)
	var earned: Array[String] = PlayerManager.story_stars(_chapter_id)
	# Scale with the available mobile viewport, while retaining readable minima.
	var unit: float = clampf(get_viewport_rect().size.y * physical / 390.0, 1.0, 1.65) / physical
	var font: int = ceili(20 * unit)
	_title.text = "OBJECTIVES"
	_title.add_theme_font_size_override("font_size",ceili(24 * unit))
	_notice.text = "MODULE 01 / CHAPTER %02d   ·   %d / 3 STARS" % [int(chapter.NUMBER), earned.size()]
	_notice.add_theme_font_size_override("font_size", ceili(16 * unit))
	_coins.add_theme_font_size_override("font_size",ceili(20 * unit))
	_cards.show()
	_network.hide()
	_slots.hide()
	var preview: VBoxContainer = UI.column(_cards, 10)
	preview.name = "ChapterPreview"
	preview.size_flags_horizontal = SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 0.30
	var artwork: TextureRect = TextureRect.new()
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	artwork.size_flags_vertical = SIZE_EXPAND_FILL
	artwork.custom_minimum_size.y = 90 / physical
	artwork.mouse_filter = MOUSE_FILTER_IGNORE
	preview.add_child(artwork)
	var covers: Array[String] = ["story_bg_john_desk_night", "story_chapter2_cover", "story_chapter3_cover", "story_chapter4_cover", "opening_collector_meeting_v2"]
	AssetManager.bind_texture(artwork, covers[int(chapter.NUMBER) - 1])
	preview.add_child(UI.label(str(chapter.TITLE).to_upper(), ceili(22 * unit), UI.TEXT))
	var stars: HBoxContainer = HBoxContainer.new()
	stars.add_theme_constant_override("separation", ceili(8 / physical))
	preview.add_child(stars)
	for id: String in chapter.STAR_IDS:
		var star: UI.ObjectiveStar = UI.ObjectiveStar.new()
		star.earned = id in earned
		star.custom_minimum_size = Vector2.ONE * 32 * unit
		star.accessibility_name = str(chapter.STAR_GOALS[id]).get_slice(" / ",0) + (". Earned." if star.earned else ". Not earned.")
		stars.add_child(star)
	var column: VBoxContainer = UI.scroll_column(_cards)
	column.get_parent().size_flags_stretch_ratio = 0.70
	column.add_theme_constant_override("separation", ceili(12 * unit))
	for id: String in chapter.STAR_IDS:
		var won: bool = id in earned
		var card: PanelContainer = UI.panel(column, Color("153B37") if won else UI.PANEL)
		card.add_theme_stylebox_override("panel", UI.box(Color("153B37") if won else UI.PANEL, UI.GOLD if won else Color("173058"), ceili(14 * unit)))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", ceili(14 * unit))
		card.add_child(row)
		var star: UI.ObjectiveStar = UI.ObjectiveStar.new()
		star.earned = won
		star.custom_minimum_size = Vector2.ONE * 32 * unit
		star.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(star)
		var body: VBoxContainer = UI.column(row, 6)
		body.size_flags_horizontal = SIZE_EXPAND_FILL
		var goal: String = str(chapter.STAR_GOALS[id])
		body.add_child(UI.label(goal.get_slice(" / ",0).to_upper(), ceili(24 * unit), UI.TEXT))
		body.add_child(UI.label(goal.get_slice(" / ",1), font, UI.MUTED))
		body.add_child(UI.label("STAR EARNED" if won else "UP TO %d CR · CHAPTER BONUS CAP 75" % int(chapter.STAR_CREDITS), ceili(16 * unit), UI.GOLD if won else UI.TEAL))
	column.add_child(UI.label("Finish the chapter to progress. Replay for missing stars.", font, UI.TEAL))
	column.add_child(UI.label("Unprotected mistakes and solution hints affect their objective. Earned stars stay yours.", ceili(16 * unit), UI.MUTED))
	_launch.show()
	_launch.text = "CONTINUE" if frozen else "REPLAY" if _replay else "START"
	_launch.disabled = not PlayerManager.story_unlocked(_chapter_id)
	_launch.size_flags_horizontal = SIZE_EXPAND_FILL
	_launch.custom_minimum_size.y = 52 * unit
	_launch.add_theme_font_size_override("font_size", ceili(24 * unit))
	for button: Node in find_children("*", "Button", true, false):
		(button as Button).custom_minimum_size.y = maxf(64, 52 * unit)
		(button as Button).add_theme_font_size_override("font_size",ceili(20 * unit))

func _inspect(id: String) -> void:
	if not _active or id not in Perks.IDS: return
	if id != _selected: _purchase_guard = 0
	_selected = id
	_goals = false
	_choosing = false
	_refresh()

func _action() -> void:
	if not _active or Time.get_ticks_msec() < _purchase_guard: return
	var equipped: Array[String] = PlayerManager.story_loadout(_chapter_id,_replay)
	if _choosing: _choosing = false
	elif _selected in equipped: PlayerManager.change_story_slot(_chapter_id,_replay,_selected,"",not _testing)
	elif equipped.size() == 2: _choosing = true
	else:
		var buying: bool = _selected not in PlayerManager.owned_perks
		if PlayerManager.change_story_slot(_chapter_id,_replay,"",_selected,not _testing) and buying:
			_purchase_guard = Time.get_ticks_msec() + 300
	_refresh()

func _slot_pressed(id: String) -> void:
	if not _active: return
	if _choosing:
		PlayerManager.change_story_slot(_chapter_id,_replay,id,_selected,not _testing)
		_choosing = false
		_refresh()
	else: _inspect(id)

func _deploy_chapter() -> void:
	if _active and _deploy and PlayerManager.story_unlocked(_chapter_id):
		Router.push(&"confrontation" if _chapter_id.ends_with("_ch_05") else &"survey_chapter", {"replay":_replay, "chapter_id":_chapter_id})

func _back() -> void:
	if _choosing or _goals:
		_choosing = false
		_goals = false
		_refresh()
	else: Router.request_back()

func on_exit() -> void:
	_active = false
	hide()

func on_resume() -> void:
	if _owner != AuthService.participant_code() or _signed != AuthService.is_signed_in(): return
	_active = true
	show()
	_refresh()
