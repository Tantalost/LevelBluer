extends BaseScreen
## Profile card, learning record and competitive standing share one safe-area shell.
const Portrait: GDScript = preload("res://src/ui/screens/profile/avatar_portrait.gd")
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const Data: GDScript = preload("res://src/ui/screens/progress/progress_data.gd")
const Briefing: GDScript = preload("res://src/ui/screens/profile/profile_briefing.gd")
const AvatarPicker: GDScript = preload("res://src/ui/screens/profile/avatar_picker.gd")
const Crest: GDScript = preload("res://src/ui/screens/progress/rank_badge.gd")
const ICE: Color = Color("8FF0E6")
const CYAN: Color = Color("4FE0D4")
const CREAM: Color = Color("F3ECD6")
const NAVY: Color = Color("0A1730")
const SLATE: Color = Color("A9BEDB")
const GOLD: Color = Color("FFCB71")

# A small pencil marks each separately editable part of the card.
class EditMark extends Control:
	var ink: Color
	func _init(parent: Control, accent: Color, unit: float, center: bool) -> void:
		ink = accent
		mouse_filter = MOUSE_FILTER_IGNORE
		parent.add_child(self)
		set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT if center else PRESET_BOTTOM_RIGHT)
		offset_right = (-6 if center else -16)*unit
		offset_left = offset_right - 24*unit
		offset_bottom = (12 if center else -64)*unit
		offset_top = offset_bottom - 24*unit

	func _draw() -> void:
		var u: float = size.x / 24
		draw_circle(size*.5, size.x*.5, Color("050B18",.78))
		draw_line(Vector2(7,16)*u,Vector2(15,8)*u,ink,4*u)
		draw_line(Vector2(16,7)*u,Vector2(18,5)*u,ink,4*u)
		draw_colored_polygon(PackedVector2Array([Vector2(5,16)*u,Vector2(8,19)*u,Vector2(4,20)*u]),ink)

var _avatar_picker: AvatarPicker
var _avatar_button: Button
var _body: HBoxContainer
var _identity: Control
var _briefing: VBoxContainer
var _back: Button
var _art_button: Button
var _phrase_button: Button
var _header: HBoxContainer
var _tabs: Array[Button] = []
var _customize: Button
var _tab: int = 0
var _animate_tab: bool = false
var _module: int = 0
var _module_title: Label
var _banners: VBoxContainer
var _u: float = 1.0
var _snapshot: Dictionary = {}
var _dossier: Dictionary = {}
var _details_open: bool = false
var _milestone: int = -1
var _badges: Array[Button] = []
var _badge_title: Label
var _badge_description: Label
var _actions: Array[Button] = []
var _font: int = 28
var _touch: float = 64.0
var _active: bool = true
var _queued: bool = false
var _server_busy: bool = false
var _pvp_loading: bool = false
var _sync_copy: String = "CACHED PROFILE"

func _ready() -> void:
	var shell: Dictionary = UI.shell(self, "", func() -> void: Router.request_back())
	_back = shell.back
	_header = _back.get_parent()
	for title: String in ["PROFILE","STATS","PVP"]:
		var tab: Button = UI.button(title,_select_tab.bind(_tabs.size()))
		_tabs.append(tab)
		_header.add_child(tab)
	_header.move_child(shell.title,-1)
	_customize = UI.button("CUSTOMIZE", _header_action)
	_header.add_child(_customize)
	shell.layout.add_theme_constant_override("separation",12)
	_body = HBoxContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	shell.layout.add_child(_body)
	AuthService.progress_changed.connect(_request_refresh)
	AuthService.session_changed.connect(_session_changed)
	get_viewport().size_changed.connect(_request_refresh)
	_refresh()
	_avatar_picker = AvatarPicker.new()
	add_child(_avatar_picker)
	_avatar_picker.confirmed.connect(_confirm_avatar)
	_avatar_picker.store_requested.connect(_avatar_store)

func on_enter(_args: Dictionary) -> void:
	_active = true
	visible = true
	_tab = 0
	_module = 0
	_milestone = -1
	_details_open = false
	_refresh()
	_refresh_from_server()

func on_resume() -> void:
	_active = true
	visible = true
	_refresh()
	_refresh_from_server()

func on_exit() -> void:
	_avatar_picker.dismiss()
	_details_open = false
	_active = false
	visible = false

func _session_changed(_signed_in: bool) -> void:
	if is_instance_valid(_avatar_picker):
		_avatar_picker.dismiss()
	_details_open = false
	_tab = 0
	_module = 0
	_milestone = -1
	_sync_copy = "CACHED PROFILE"
	_pvp_loading = false
	_request_refresh()

func _request_refresh() -> void:
	if _queued or not _active:
		return
	_queued = true
	_refresh.call_deferred()

func _refresh_from_server() -> void:
	if _server_busy or not AuthService.is_signed_in() or AuthService.auth_token().is_empty():
		return
	_server_busy = true
	var account: String = AuthService.participant_code()
	var success: bool = await AuthService.refresh_profile()
	# Sequential: AuthService shares one HTTPRequest and cancels overlapping calls.
	if is_inside_tree() and account == AuthService.participant_code():
		_pvp_loading = true
		_request_refresh()
		await AuthService.fetch_pvp_standing()
		_pvp_loading = false
	_server_busy = false
	if not is_inside_tree() or not _active or account != AuthService.participant_code():
		return
	_sync_copy = "PROFILE REFRESHED" if success else "CACHED PROFILE"
	_request_refresh()

func _refresh() -> void:
	_queued = false
	if not _active or not is_inside_tree(): return
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().y)
	_u = clampf(get_viewport_rect().size.y * physical / 430.0,1.0,1.65) / physical
	_font = ceili(17*_u)
	_touch = 48*_u
	_snapshot = Data.snapshot()
	_dossier = Briefing.build(_snapshot)
	_actions.clear()
	_badges.clear()
	_customize.text = ["CUSTOMIZE", "CLOSE RECORD" if _details_open else "MY RECORD", "STORE"][_tab]
	for button: Button in [_back, _tabs[0], _tabs[1], _tabs[2], _customize]:
		var selected: bool = button == _tabs[_tab]
		button.custom_minimum_size = Vector2((126 if button==_customize else (78 if button==_back else 95))*_u,_touch)
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.add_theme_font_size_override("font_size", _font)
		UI.style_button(button,selected)
		var box: StyleBoxFlat = UI.journal_box(Color("4FE0D4") if selected else Color("102040"),Color("8FF0E6") if selected else Color("27436B"),ceili(5*_u))
		button.add_theme_stylebox_override("normal",box)
		button.add_theme_color_override("font_color", Color("050B18") if selected else Color("F3ECD6"))
	_header.add_theme_constant_override("separation",ceili(6*_u))
	_body.add_theme_constant_override("separation",ceili(10*_u))
	UI.clear(_body)
	if _tab == 1 and _details_open:
		_build_record()
		return
	_build_card()
	if _tab == 0:
		_build_chapters()
		return
	# Keep the artwork fixed. Only the actions need to scroll on short screens.
	_briefing = UI.scroll_column(_body)
	_briefing.get_parent().size_flags_stretch_ratio = .40
	_briefing.size_flags_vertical = SIZE_EXPAND_FILL
	_briefing.add_theme_constant_override("separation", ceili(7*_u))
	if _tab == 1:
		_build_stats()
		_build_briefing()
	else:
		var standing: Dictionary = AuthService.pvp_standing()
		_build_pvp_standing(standing)
		_build_pvp_actions(standing)

func _header_action() -> void:
	match _tab:
		0: _open_gallery("border")
		1: _toggle_details()
		2: _navigate(&"store")

func _select_tab(index: int) -> void:
	if index == _tab: return
	_tab = index
	_details_open = false
	_animate_tab = not SettingsService.reduced_motion
	_refresh()
	_animate_tab = false
	_arrive(_body)

func _arrive(control: Control) -> void:
	if not SettingsService.reduced_motion:
		control.create_tween().tween_property(control,"modulate",Color.WHITE,.17).from(Color("7697C6"))

func _build_card() -> void:
	var choices: Dictionary = PlayerManager.profile_card
	var ink: Color = Portrait.BORDER_COLORS[choices.border]
	var card: Control = Control.new()
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = .60
	_body.add_child(card)
	_identity = card
	var surface: Control = card
	if _tab == 0:
		_art_button = UI.button("",_open_gallery.bind("identity"))
		_art_button.accessibility_name = "Change identity illustration"
		for state: String in ["normal","hover","pressed","focus"]:
			_art_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		card.add_child(_art_button)
		_art_button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		surface = _art_button
	var art: Control = AvatarPicker.CardArt.new(choices.identity,choices.border)
	surface.add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var band: HBoxContainer = HBoxContainer.new()
	card.add_child(band)
	band.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	band.offset_left = 12*_u
	band.offset_right = -14*_u
	band.offset_top = 9*_u
	band.offset_bottom = band.offset_top+_touch
	band.add_theme_constant_override("separation",ceili(8*_u))
	_avatar_button = _button("",_open_avatar_picker)
	_avatar_button.custom_minimum_size = Vector2.ONE*_touch
	_avatar_button.accessibility_name = "Change profile picture"
	_avatar_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	band.add_child(_avatar_button)
	var avatar: TextureRect = TextureRect.new()
	avatar.name = "AvatarImage"
	_avatar_button.add_child(avatar)
	avatar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	AssetManager.bind_texture(avatar,"ui_pfp")
	var who: Label = UI.label(AuthService.display_name().to_upper(),ceili(22*_u),Color("F3ECD6"))
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.autowrap_mode = TextServer.AUTOWRAP_OFF
	who.clip_text = true
	who.add_theme_color_override("font_outline_color",Color("050B18"))
	who.add_theme_constant_override("outline_size",ceili(3*_u))
	band.add_child(who)
	var tag: Label = UI.label(["LEVELBLUE","FIELD RECORD","RANKED PVP"][_tab],ceili(10*_u),ink,true)
	tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	tag.add_theme_color_override("font_outline_color",Color("050B18"))
	tag.add_theme_constant_override("outline_size",ceili(3*_u))
	band.add_child(tag)
	if _tab != 0: return
	_phrase_button = _button(Portrait.CARD_OPTIONS.phrase[choices.phrase],_open_gallery.bind("phrase"))
	_phrase_button.accessibility_name = "Change phrase. "+_phrase_button.text
	_phrase_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal","hover","pressed"]:
		var style: StyleBoxFlat = UI.box(Color("050B18",.83),ink,ceili(9*_u))
		style.set_border_width_all(0)
		style.border_width_left = ceili(4*_u)
		style.content_margin_right = 32*_u
		_phrase_button.add_theme_stylebox_override(state,style)
		_phrase_button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("F3ECD6"))
	card.add_child(_phrase_button)
	_phrase_button.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_phrase_button.offset_left = 12*_u
	_phrase_button.offset_right = -12*_u
	_phrase_button.offset_bottom = -10*_u
	_phrase_button.offset_top = -10*_u-_touch
	_phrase_button.grow_vertical = GROW_DIRECTION_BEGIN
	EditMark.new(_phrase_button,ink,_u,true)
	EditMark.new(_art_button,ink,_u,false)

func _switch_module(step: int) -> void:
	_module = wrapi(_module+step,0,_snapshot.modules.size())
	_update_chapters()
	_arrive(_banners)

func _update_chapters() -> void:
	_module_title.text = "%02d / %s" % [_module+1,str(_snapshot.modules[_module].name).to_upper()]
	UI.clear(_banners)
	for row: Dictionary in Briefing.chapter_rows(_snapshot,_module+1):
		_chapter_banner(_banners,row)

func _build_chapters() -> void:
	var column: VBoxContainer = UI.column(_body,ceili(4*_u))
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = .40
	var selector: HBoxContainer = HBoxContainer.new()
	column.add_child(selector)
	for direction: int in [-1,1]:
		var button: Button = _button("<" if direction<0 else ">",_switch_module.bind(direction))
		button.custom_minimum_size.x = _touch
		button.accessibility_name = "Previous module" if direction<0 else "Next module"
		selector.add_child(button)
		if direction == -1:
			_module_title = UI.label("",ceili(16*_u),Color("8FF0E6"))
			_module_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_module_title.size_flags_horizontal = SIZE_EXPAND_FILL
			selector.add_child(_module_title)
	_banners = UI.column(column,ceili(4*_u))
	_banners.size_flags_vertical = SIZE_EXPAND_FILL
	_update_chapters()

# A lit diamond on each track stays legible independently of the row tint.
class TrackMark extends Control:
	var done: bool
	var ink: Color
	func _init(complete: bool, color: Color, unit: float) -> void:
		done = complete
		ink = color
		mouse_filter = MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2.ONE * 12 * unit

	func _draw() -> void:
		var p: Vector2 = size * .5
		var r: float = minf(p.x,p.y) * .85
		var diamond: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			diamond.append(p+point*r)
		if done:
			draw_colored_polygon(diamond,ink)
			draw_polyline(PackedVector2Array([p+Vector2(-.44,-.06)*r,p+Vector2(-.1,.3)*r,p+Vector2(.47,-.34)*r]),Color("050B18"),maxf(1,r*.24))
		else:
			draw_polyline(diamond,Color("8193B0"),maxf(1,r*.14))

class ChapterBand extends Control:
	var ink: Color
	var coverage: float = -1.0
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var cut: float = w*.15
		if coverage >= 0:
			draw_colored_polygon(PackedVector2Array([Vector2(0,4),Vector2(cut,4),Vector2(cut*.64,h-4),Vector2(0,h-4)]),Color(ink,.12))
		for i: int in 5:
			var x: float = w * (.72+i*.016)
			draw_line(Vector2(x,h-4),Vector2(x+w*.055,4),Color(ink,.035*(5-i)),w*.009)
		if coverage < 0: return
		var start: Vector2 = Vector2(w*.14,h*.94)
		draw_line(start,start+Vector2(w*.8,0),Color("050B18",.55),maxf(1,h*.03))
		if coverage > 0:
			draw_line(start,start+Vector2(w*.8*coverage,0),ink,maxf(1,h*.03))

func _chapter_banner(parent: Control, data: Dictionary) -> void:
	var full: bool = data.percent == 100
	var half: bool = data.percent == 50
	var ink: Color = Color("8FF0E6") if full else (Color("E0E4EA") if half else Color("859AB8"))
	var fill: Color = Color("0F4848") if full else (Color("333C4C") if half else Color("0A1730"))
	var edge: Color = Color("4FE0D4") if full else (Color("8793A5") if half else Color("173058"))
	var panel: PanelContainer = UI.panel(parent,fill)
	panel.name = "Chapter%d" % data.number
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	var style: StyleBoxFlat = UI.box(fill,edge,0)
	style.set_corner_radius_all(ceili(6*_u))
	style.corner_detail = 1
	style.border_width_left = ceili(4*_u)
	style.shadow_size = ceili(4*_u) if full else 0
	style.shadow_color = Color("4FE0D4",.3)
	panel.add_theme_stylebox_override("panel",style)
	var band: ChapterBand = ChapterBand.new()
	band.ink = ink
	band.coverage = float(data.percent)/100
	band.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(band)
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation",ceili(5*_u))
	panel.add_child(line)
	var number: Label = UI.label("%02d"%data.number,ceili(19*_u),ink)
	number.autowrap_mode = TextServer.AUTOWRAP_OFF
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.custom_minimum_size.x = 34*_u
	line.add_child(number)
	var info: VBoxContainer = UI.column(line,0)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	var title: Label = UI.label(data.title,ceili(15*_u),Color("F3ECD6") if full or half else Color("B6C7E2"))
	info.add_child(title)
	var marks: HBoxContainer = HBoxContainer.new()
	marks.add_theme_constant_override("separation",ceili(10*_u))
	info.add_child(marks)
	for track: String in ["story","lessons"]:
		var complete: bool = data[track]
		var caption: String = "Story" if track=="story" else ("Lessons 5+6" if data.number==5 else "Lesson")
		var pair: HBoxContainer = HBoxContainer.new()
		pair.add_theme_constant_override("separation",ceili(2*_u))
		marks.add_child(pair)
		pair.add_child(TrackMark.new(complete,ink,_u))
		var mark: Label = UI.label(caption,ceili(13*_u),ink if complete else Color("91A4BD"))
		mark.accessibility_name = caption + (" complete" if complete else " incomplete")
		mark.autowrap_mode = TextServer.AUTOWRAP_OFF
		pair.add_child(mark)
	var score: Label = UI.label("%d%%" % data.percent,ceili(17*_u),ink)
	score.custom_minimum_size.x = 52*_u
	score.autowrap_mode = TextServer.AUTOWRAP_OFF
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(score)

# One lit segment per recorded item, including individual placement matches.
class Track extends Control:
	var count: int
	var fraction: float = 1.0
	var total: int
	var ink: Color

	func _init(done: int, maximum: int, color: Color, height: float) -> void:
		count = done
		total = maxi(1,maximum)
		ink = color
		mouse_filter = MOUSE_FILTER_IGNORE
		custom_minimum_size.y = height
		size_flags_horizontal = SIZE_EXPAND_FILL
		resized.connect(queue_redraw)

	func reveal(value: float) -> void:
		fraction = value
		queue_redraw()

	func _draw() -> void:
		var steps: int = mini(total, maxi(1, floori(size.x/4)))
		var slant: float = minf(size.y*.28,size.x/steps*.25)
		var step: float = (size.x-slant)/steps
		var width: float = step - minf(step*.2, size.y*.25)
		for i: int in steps:
			var x: float = i*step
			var on: bool = i*total < count*steps*fraction
			draw_colored_polygon(PackedVector2Array([Vector2(x+slant,0),Vector2(x+slant+width,0),Vector2(x+width,size.y),Vector2(x,size.y)]),ink if on else Color("314968"))

func _button(text: String, callback: Callable, primary: bool = false) -> Button:
	var button: Button = UI.button(text, callback, primary)
	button.custom_minimum_size.y = _touch
	button.add_theme_font_size_override("font_size", _font)
	_actions.append(button)
	return button

func _line(parent: Control, copy: String, pixels: int, ink: Color = CREAM) -> Label:
	var label: Label = UI.label(copy,ceili(pixels*_u),ink)
	parent.add_child(label)
	return label

func _pair(parent: Control, title: String, value: String, ink: Color) -> void:
	var row: HBoxContainer = _row(parent)
	_line(row,title,15,ink).size_flags_horizontal = SIZE_EXPAND_FILL
	var amount: Label = _line(row,value,17,CREAM)
	amount.autowrap_mode = TextServer.AUTOWRAP_OFF

func _row(parent: Control, gap: int = 6) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation",ceili(gap*_u))
	parent.add_child(row)
	return row

func _panel(parent: Control, ink: Color, padding: int = 10) -> VBoxContainer:
	var panel: PanelContainer = UI.panel(parent,NAVY)
	var box: StyleBoxFlat = UI.journal_box(NAVY,Color("27436B"),ceili(padding*_u))
	box.border_width_left = ceili(3*_u)
	box.border_color = ink.darkened(.48)
	box.shadow_size = 0
	panel.add_theme_stylebox_override("panel",box)
	var pattern: ChapterBand = ChapterBand.new()
	pattern.ink = ink
	pattern.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(pattern)
	return UI.column(panel,ceili(5*_u))

func _overlay() -> VBoxContainer:
	var panel: PanelContainer = UI.panel(_identity)
	panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	panel.offset_left = 12*_u
	panel.offset_right = -12*_u
	panel.offset_bottom = -11*_u
	panel.offset_top = panel.offset_bottom
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	var style: StyleBoxFlat = UI.box(Color("050B18",.91),Portrait.BORDER_COLORS[PlayerManager.profile_card.border],ceili(11*_u))
	style.set_border_width_all(0)
	style.border_width_left = ceili(3*_u)
	panel.add_theme_stylebox_override("panel",style)
	return UI.column(panel,ceili(5*_u))

func _build_stats() -> void:
	var tracks: VBoxContainer = _overlay()
	var colors: Array[Color] = [CYAN,Color("78A9FF"),GOLD]
	for i: int in 3:
		var key: String = ["chapter","lesson","checkpoint"][i]
		var count: int = _snapshot[key+"_done"]
		var total: int = _snapshot[key+"_total"]
		var row: HBoxContainer = _row(tracks,8)
		var caption: Label = _line(row,key.to_upper()+"S",15)
		caption.custom_minimum_size.x = 106*_u
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		var track: Track = Track.new(count,total,colors[i],11*_u)
		track.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(track)
		if _animate_tab and count > 0:
			track.reveal(0.0)
			track.create_tween().tween_method(track.reveal,0.0,1.0,.35).set_delay(i*.055)
		var value: Label = _line(row,"%d / %d" % [count,total],16,colors[i])
		value.custom_minimum_size.x = 58*_u
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.autowrap_mode = TextServer.AUTOWRAP_OFF

func _build_briefing() -> void:
	var next: Dictionary = _dossier.next
	var task: VBoxContainer = _panel(_briefing,CYAN,8)
	task.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	task.alignment = BoxContainer.ALIGNMENT_CENTER
	var lead: HBoxContainer = _row(task,9)
	lead.size_flags_vertical = SIZE_EXPAND_FILL
	var task_icon: IntelPixelIcon = IntelPixelIcon.new()
	task_icon.kind = IntelPixelIcon.Kind.FOLDER if next.route == &"stage_select" else IntelPixelIcon.Kind.BOOKS
	task_icon.ink_override = ICE
	task_icon.custom_minimum_size = Vector2.ONE*39*_u
	task_icon.size_flags_vertical = SIZE_SHRINK_CENTER
	lead.add_child(task_icon)
	var summary: VBoxContainer = UI.column(lead,0)
	summary.size_flags_horizontal = SIZE_EXPAND_FILL
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	_line(summary,"NEXT UP  /  " + str(next.get("activity","REVIEW")),13,ICE)
	_line(summary,str(next.get("target",next.title)),18)
	var go: Button = _button(next.action,_open_next,true)
	go.accessibility_description = next.body
	task.add_child(go)
	var earned: int = 0
	for item: Dictionary in _dossier.milestones:
		if item.earned: earned += 1
	var shelf: VBoxContainer = UI.column(_briefing,ceili(6*_u))
	shelf.size_flags_vertical = SIZE_EXPAND_FILL
	shelf.size_flags_stretch_ratio = 1.16
	_pair(shelf,"MILESTONES","%d / %d" % [earned,_dossier.milestones.size()],ICE)
	var row: HBoxContainer = _row(shelf)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var kinds: Array[IntelPixelIcon.Kind] = [IntelPixelIcon.Kind.BOOKS,IntelPixelIcon.Kind.FOLDER,IntelPixelIcon.Kind.ENVELOPE,IntelPixelIcon.Kind.BADGE]
	for i: int in _dossier.milestones.size():
		var milestone: Dictionary = _dossier.milestones[i]
		var badge: Button = _button("",_show_milestone.bind(i))
		badge.custom_minimum_size.x = _touch
		badge.size_flags_horizontal = SIZE_EXPAND_FILL
		badge.accessibility_name = milestone.title + (" earned" if milestone.earned else " in progress")
		row.add_child(badge)
		_badges.append(badge)
		var icon: IntelPixelIcon = IntelPixelIcon.new()
		icon.kind = kinds[i]
		icon.ink_override = GOLD if milestone.earned else SLATE
		badge.add_child(icon)
		icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		icon.offset_top = 5*_u
		icon.offset_bottom = -5*_u
		icon.offset_left = 7*_u
		icon.offset_right = -7*_u
		var mark: TrackMark = TrackMark.new(milestone.earned,GOLD,_u)
		badge.add_child(mark)
		mark.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		mark.offset_left = -16*_u
		mark.offset_right = -4*_u
		mark.offset_top = 4*_u
		mark.offset_bottom = 16*_u
	_badge_title = _line(shelf,"",15)
	_badge_description = _line(shelf,"",14,SLATE)
	_show_milestone(maxi(0,earned-1) if _milestone < 0 else _milestone)

func _show_milestone(index: int) -> void:
	_milestone = index
	var item: Dictionary = _dossier.milestones[index]
	for i: int in _badges.size():
		var button: Button = _badges[i]
		var selected: bool = i == index
		var box: StyleBoxFlat = UI.journal_box(Color("153B37") if selected else NAVY,CYAN if selected else Color("27436B"),0)
		for state: String in ["normal","hover","pressed"]:
			button.add_theme_stylebox_override(state,box)
	_badge_title.text = item.title + ("  /  EARNED" if item.earned else "")
	_badge_title.add_theme_color_override("font_color",GOLD if item.earned else CREAM)
	_badge_description.text = item.description
	_arrive(_badge_description)

func _open_next() -> void:
	var next: Dictionary = _dossier.next
	Router.push(next.route,{"module_index":next.module_index} if next.has("module_index") else {})

func _toggle_details() -> void:
	_details_open = not _details_open
	_refresh()
	_arrive(_body)

func _build_record() -> void:
	var record: VBoxContainer = UI.scroll_column(_body)
	var account: VBoxContainer = _panel(record,CYAN)
	_line(account,_sync_copy if AuthService.is_signed_in() else "LOCAL PROFILE",15,ICE)
	for field: Array in [["Name",AuthService.full_name()],["Section",AuthService.section()],["Email",AuthService.email()],["Status",AuthService.status_label()]]:
		_line(account,field[0].to_upper(),13,SLATE)
		_line(account,field[1] if not str(field[1]).is_empty() else "Not provided",16)
	_line(account,"Sessions recorded  /  %d" % AuthService.sessions(),15,SLATE)
	var assessments: VBoxContainer = _panel(record,GOLD)
	_line(assessments,"ASSESSMENT RESULTS",15,GOLD)
	_line(assessments,"Pre-test  /  %d%%" % AuthService.pre_score() if AuthService.has_pre_test_completed() else "Pre-test  /  Not assessed",16)
	_line(assessments,"Post-test  /  %d%%" % AuthService.post_score() if AuthService.post_score() > 0 else "Post-test  /  No confirmed result",16)
	var links: VBoxContainer = UI.scroll_column(_body)
	var study: VBoxContainer = _panel(links,CYAN)
	_line(study,"MASTERY ESTIMATES",15,ICE)
	if _dossier.strongest.is_empty():
		_line(study,"Take a module pre-test to see your first estimate.",16)
	else:
		for key: String in ["strongest","practice"]:
			var row: Dictionary = _dossier[key]
			if key == "practice" and row.name == _dossier.strongest.name: continue
			var title: String = "Highest estimate" if key == "strongest" else ("Practice focus" if row.value < PlayerManager.PROFICIENT_MASTERY else "Keep sharp")
			_line(study,"%s  /  %s" % [title,row.name],15,SLATE)
			_line(study,"%d%%%s" % [roundi(row.value*100), "  /  Awaiting sync" if row.pending else ""],18)
	study.add_child(_button("LEARNING PROGRESS",_navigate.bind(&"progress"),true))
	links.add_child(_button("PERKS  /  %d CR" % PlayerManager.credits,_navigate.bind(&"upgrades")))
	for route: StringName in [&"lessons",&"codex",&"settings"]:
		links.add_child(_button(str(route).to_upper(),_navigate.bind(route)))

func _build_pvp_standing(standing: Dictionary) -> void:
	var card: VBoxContainer = _overlay()
	card.get_parent().name = "PvpStandingCard"
	card.name = "PvpStanding"
	var crest: Control = Crest.new()
	_identity.add_child(crest)
	crest.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	crest.offset_left = 17*_u
	crest.anchor_top = .40
	crest.anchor_bottom = .40
	crest.offset_top = -37*_u
	crest.offset_bottom = 37*_u
	crest.offset_right = 126*_u
	crest.modulate = Color.WHITE if not standing.is_empty() else SLATE
	if _animate_tab:
		crest.pivot_offset = crest.size * .5
		crest.create_tween().tween_property(crest,"scale",Vector2.ONE,.32).from(Vector2.ONE*.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if standing.is_empty():
		_line(card,"LOADING..." if _pvp_loading else "STANDING UNAVAILABLE",20,ICE)
		_line(card,"Checking your rank." if _pvp_loading else "Your ranked record needs a connection." if AuthService.is_signed_in() else "Sign in to see your ranked record.",15,SLATE)
		return
	var required: int = standing.calibration_required
	var completed: int = standing.calibration_completed
	var rank: Label = _line(card,str(standing.rank).to_upper(),29)
	rank.name = "PvpRank"
	if completed < required:
		_line(card,"%d / %d RANKED MATCHES" % [completed, required],16,ICE)
		var marks: Track = Track.new(completed,required,CYAN,10*_u)
		marks.name = "PvpCalibration"
		card.add_child(marks)
		_line(card,"Bot practice and private rooms don't count.",14,SLATE)
		return
	var points: int = _whole(standing.get("points"))
	_line(card,"%s PVP POINTS" % _grouped(points),16,ICE)
	var next_rank: Variant = standing.get("next_rank")
	var remaining: Variant = standing.get("points_to_next_rank")
	if next_rank == null or remaining == null:
		_line(card,"MAX RANK",16,GOLD)
		return
	var floor_points: Variant = standing.get("current_threshold")
	var ceiling: Variant = standing.get("next_threshold")
	if _is_number(floor_points) and _is_number(ceiling) and _whole(ceiling) > _whole(floor_points):
		var span: int = _whole(ceiling) - _whole(floor_points)
		var progress: ProgressBar = ProgressBar.new()
		progress.name = "PvpProgress"
		progress.max_value = span
		progress.value = clampi(points - _whole(floor_points),0,span)
		progress.show_percentage = false
		progress.custom_minimum_size.y = 9*_u
		progress.mouse_filter = MOUSE_FILTER_IGNORE
		progress.add_theme_stylebox_override("background", UI.box(Color("314968"),Color("314968"),0))
		progress.add_theme_stylebox_override("fill", UI.box(CYAN,CYAN,0))
		card.add_child(progress)
	_line(card,"%s POINTS TO %s" % [_grouped(_whole(remaining)),str(next_rank).to_upper()],14,SLATE)

func _build_pvp_actions(standing: Dictionary) -> void:
	var matches: VBoxContainer = _panel(_briefing,CYAN)
	matches.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	matches.alignment = BoxContainer.ALIGNMENT_CENTER
	var total: int = _whole(standing.get("rated_matches"))
	_pair(matches,"RATED MATCHES",_grouped(total) if not standing.is_empty() else "--",ICE)
	var tally: HBoxContainer = _row(matches)
	tally.size_flags_vertical = SIZE_EXPAND_FILL
	var strip: HBoxContainer = _row(matches,1)
	strip.custom_minimum_size.y = 7*_u
	var colors: Array[Color] = [CYAN,Color("FF8383"),SLATE]
	for i: int in 3:
		var key: String = ["wins","losses","draws"][i]
		var amount: int = _whole(standing.get(key))
		var cell: VBoxContainer = UI.column(tally,0)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var number: Label = _line(cell,_grouped(amount) if standing.has(key) else "--",30 if amount < 100 else (22 if amount < 1000 else 15),colors[i])
		number.name = key.capitalize()
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_line(cell,key.to_upper(),13,SLATE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if amount > 0:
			var segment: ColorRect = ColorRect.new()
			segment.color = colors[i]
			segment.size_flags_horizontal = SIZE_EXPAND_FILL
			segment.size_flags_stretch_ratio = float(amount)
			strip.add_child(segment)
	if strip.get_child_count() == 0:
		var empty: ColorRect = ColorRect.new()
		empty.color = Color("314968")
		empty.size_flags_horizontal = SIZE_EXPAND_FILL
		strip.add_child(empty)
	var wallet: VBoxContainer = _panel(_briefing,GOLD,10)
	_pair(wallet,"THREAT",_grouped(PlayerManager.pvp_tokens),GOLD)
	var find: Button = _button("FIND OPPONENT",_find_opponent,true)
	find.name = "FindOpponent"
	if not AuthService.is_signed_in():
		find.text = "SIGN IN TO PLAY ONLINE"
		find.disabled = true
	_briefing.add_child(find)
	_briefing.add_child(_button("PRACTICE VS BOT",_navigate.bind(&"pvp_battle")))

func _find_opponent() -> void:
	Router.push(&"pvp_online",{"action":"find"})

static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT

static func _whole(value: Variant) -> int:
	return int(value) if _is_number(value) else 0

static func _grouped(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out

func _navigate(route: StringName) -> void:
	Router.push(route)

func _open_avatar_picker() -> void:
	_avatar_picker.present()

func _open_gallery(slot: String) -> void:
	if _active and _tab == 0: _avatar_picker.present_gallery(slot)

func _confirm_avatar(id: String) -> void:
	if not _active or not _avatar_picker.visible: return
	var slot: String = _avatar_picker.slot
	if slot == "avatar":
		if PlayerManager.select_avatar(id): _avatar_picker.dismiss()
	elif PlayerManager.select_card_option(slot,id):
		_avatar_picker.dismiss()
		_refresh()
		_arrive(_body.get_child(0))

func _avatar_store(id: String) -> void:
	_avatar_picker.dismiss()
	Router.push(&"store", {"item_id": id})

func can_go_back() -> bool:
	if _details_open:
		_toggle_details()
		return false
	if is_instance_valid(_avatar_picker) and _avatar_picker.visible:
		_avatar_picker.dismiss()
		return false
	return true
