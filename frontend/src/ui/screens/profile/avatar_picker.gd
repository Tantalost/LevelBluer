extends Control
## Presentation-only chooser. Profile handles confirmation and store navigation.
signal confirmed(id: String)
signal store_requested(id: String)
signal dismissed
const UI: GDScript = preload("res://src/ui/screens/intel/study_ui.gd")
const Portrait: GDScript = preload("res://src/ui/screens/profile/avatar_portrait.gd")
var selected_id: String = "byte_bot"
var _panel: Panel
var _title: Label
var _preview: TextureRect
var _name: Label
var _state: Label
var _hint: Label
var _cancel: Button
var _action: Button
var _buttons: Array[Button] = []
var _rings: Array[Panel] = []
var _portraits: Array[TextureRect] = []
var _badges: Array[Label] = []
var _return_focus: Control

## The same illustration and cut corners are used on the card and in its gallery.
class CardArt extends Control:
	var artwork: String
	var trim: String
	var texture: Texture2D
	var miniature: bool
	var trim_preview: bool = false

	func _init(identity: String, border: String, small: bool = false) -> void:
		artwork = identity
		trim = border
		miniature = small
		mouse_filter = MOUSE_FILTER_IGNORE

	func _ready() -> void:
		AssetManager.sync_finished.connect(_reload)
		_reload(true)

	func _reload(_success: bool) -> void:
		texture = AssetManager.get_texture(artwork)
		queue_redraw()

	func _draw() -> void:
		if size.x < 4 or size.y < 4: return
		var ink: Color = Portrait.BORDER_COLORS[trim]
		var u: float = minf(size.y/300.0, size.x/480.0)
		var edge: float = maxf(2, roundf((12 if trim_preview else 5)*u))
		var cut: float = 17*u
		var w: float = size.x
		var h: float = size.y
		var frame: PackedVector2Array = PackedVector2Array([Vector2(cut,0), Vector2(w-cut,0),
			Vector2(w,cut),Vector2(w,h-cut),Vector2(w-cut,h),Vector2(cut,h),Vector2(0,h-cut),Vector2(0,cut),Vector2(cut,0)])
		draw_colored_polygon(frame, Color("0A1730"))
		var box: Rect2 = Rect2(Vector2.ONE*edge, size-Vector2.ONE*2*edge)
		if texture != null:
			var src: Vector2 = texture.get_size()
			var crop: Vector2 = box.size / maxf(box.size.x/src.x, box.size.y/src.y)
			draw_texture_rect_region(texture,box,Rect2((src-crop)*0.5,crop))
		else:
			for i: int in 8:
				draw_arc(size*.5, (30+i*16)*u, -1.2,4.45,44,Color(ink,.24),maxf(1,u))
			var font: Font = UI.TITLE
			draw_string(font,Vector2(0,h*.53),Portrait.CARD_OPTIONS.identity[artwork].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,w,maxi(9,int(18*u)),ink)
		if trim_preview:
			draw_rect(box,Color("050B18",.76))
			draw_set_transform(size*.5-Vector2(16,12)*u*5,0,Vector2.ONE*u*5)
			Portrait.draw_cosmetic(self,"frame",ink)
			draw_set_transform(Vector2.ZERO)
		var bands: int = 14 if miniature else 32
		for i: int in bands:
			var height: float = (h * .45) / bands
			var alpha: float = .92 * pow(1.0-float(i)/bands, 2)
			for y: float in [edge+height*i,h-edge-height*(i+1)]:
				draw_rect(Rect2(edge,y,w-2*edge,height+1),Color("050B18",alpha))
		draw_polyline(frame,ink.darkened(.45),edge)
		for corner: int in 2:
			draw_set_transform(Vector2.ZERO if corner==0 else size,PI*corner)
			draw_polyline(PackedVector2Array([Vector2(0,50*u),Vector2(0,cut),Vector2(cut,0),Vector2(w*.28,0)]),ink,edge*1.3)
			var start: Vector2 = Vector2(w*.29,0)
			match trim:
				"pulse":
					draw_polyline(PackedVector2Array([start,start+Vector2(18,0)*u,start+Vector2(23,11)*u,start+Vector2(31,-4)*u,start+Vector2(38,5)*u,start+Vector2(58,5)*u]),ink,edge*.75)
				"circuit":
					for j: int in 3:
						var point: Vector2 = start+Vector2(25*j+12,10)*u
						draw_line(point-Vector2(12,10)*u,point,ink,edge*.5)
						draw_circle(point,edge*.8,ink)
				"orbit":
					for j: int in 4:
						draw_arc(start+Vector2(j*19+9,3)*u,7*u,0,TAU,16,ink,edge*.55)
				_:
					for j: int in (8 if trim=="ember" else 5):
						var point: Vector2 = start+Vector2(13*j,0)*u
						var stroke: Vector2 = Vector2(6, 12 if trim=="prism" or (trim=="ember" and j%2==0) else 6)*u
						draw_line(point,point+stroke,ink.lerp(Color.WHITE,.15*j if trim=="prism" else 0),edge*1.25)
		draw_set_transform(Vector2.ZERO)

var slot: String = "avatar"
var _gallery: PanelContainer
var _options: Dictionary = {}
var _confirm: Button
var _scroll: ScrollContainer
var _grid: GridContainer
var _gallery_scale: float = 0.0

func present_gallery(category: String) -> void:
	if not Portrait.CARD_OPTIONS.has(category): return
	if not visible: _return_focus = get_viewport().gui_get_focus_owner()
	slot = category
	_panel.hide()
	if is_instance_valid(_gallery):
		remove_child(_gallery)
		_gallery.queue_free()
	_options.clear()
	show()
	var scale_unit: float = _unit()
	_gallery_scale = scale_unit
	_gallery = UI.panel(self, Color("050B18"))
	_gallery.name = "CardGallery"
	_gallery.mouse_filter = MOUSE_FILTER_STOP
	_gallery.add_theme_stylebox_override("panel",UI.journal_box(Color("0A1730"),Color("4FE0D4"),ceili(10*scale_unit)))
	var column: VBoxContainer = UI.column(_gallery,ceili(7*scale_unit))
	var heading: Label = UI.label({"identity":"IDENTITIES","border":"BORDER 1","phrase":"PHRASE"}[slot],ceili(15*scale_unit),UI.TEXT,true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	column.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 1 if slot == "phrase" else 3
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	for axis: String in ["h_separation","v_separation"]:
		_grid.add_theme_constant_override(axis,ceili(8*scale_unit))
	_scroll.add_child(_grid)
	var catalog: Dictionary = Portrait.CARD_OPTIONS[category]
	var equipped: String = PlayerManager.profile_card[category]
	for id: String in catalog:
		var option: Button = UI.button("",_select_option.bind(id))
		option.size_flags_horizontal = SIZE_EXPAND_FILL
		option.accessibility_name = str(catalog[id])
		_grid.add_child(option)
		_options[id] = option
		if slot != "phrase":
			var graphic: CardArt = CardArt.new(id if slot=="identity" else PlayerManager.profile_card.identity, id if slot=="border" else PlayerManager.profile_card.border,true)
			graphic.trim_preview = slot == "border"
			option.add_child(graphic)
			graphic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			graphic.offset_left = 6*scale_unit
			graphic.offset_top = 6*scale_unit
			graphic.offset_right = -6*scale_unit
			graphic.offset_bottom = -6*scale_unit
		var label: Label = UI.label(catalog[id],ceili((16 if slot=="phrase" else 14)*scale_unit),UI.TEXT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		option.add_child(label)
		if slot == "phrase":
			label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			label.offset_left = 65*scale_unit
			label.offset_right = -65*scale_unit
		else:
			label.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
			label.offset_top = -28*scale_unit
			label.offset_bottom = -6*scale_unit
			label.add_theme_stylebox_override("normal",UI.box(Color("050B18",.85),Color.TRANSPARENT,0))
		if equipped == id:
			var tag: Label = UI.label("IN USE",ceili(12*scale_unit),Color("050B18"))
			tag.autowrap_mode = TextServer.AUTOWRAP_OFF
			tag.add_theme_stylebox_override("normal",UI.box(Color("8FF0E6"),Color("4FE0D4"),ceili(3*scale_unit)))
			option.add_child(tag)
			tag.position = Vector2(7,7)*scale_unit
	var footer: HBoxContainer = HBoxContainer.new()
	column.add_child(footer)
	_confirm = UI.button("CONFIRM",_confirm_option,true)
	for btn: Button in [UI.button("CANCEL",dismiss),_confirm]:
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 48*scale_unit
		btn.add_theme_font_size_override("font_size",ceili(17*scale_unit))
		footer.add_child(btn)
	_select_option(equipped)
	_layout()
	_options[equipped].grab_focus()
	_scroll.ensure_control_visible.call_deferred(_options[equipped])

func _unit() -> float:
	var physical: float = maxf(0.25,get_viewport().get_final_transform().get_scale().y)
	return clampf(size.y*physical/430,1.0,1.65)/physical

func _select_option(id: String) -> void:
	if not _options.has(id): return
	selected_id = id
	for key: String in _options:
		var btn: Button = _options[key]
		var fill: Color = Color("164448") if key == id else Color("102040")
		var line: Color = Color("FFB648") if key == id else Color("27436B")
		var style: StyleBoxFlat = UI.box(fill,line,0)
		style.set_border_width_all(ceili(3*_unit()) if key == id else 1)
		for state: String in ["normal","hover","focus","pressed"]:
			btn.add_theme_stylebox_override(state,style)

func _confirm_option() -> void:
	if visible and _options.has(selected_id): confirmed.emit(selected_id)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.9)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			dismiss())
	_panel = Panel.new()
	_panel.mouse_filter = MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", UI.journal_box(Color("0A1730"), Color("4FE0D4"), 0))
	add_child(_panel)
	_title = UI.label("PROFILE PICTURE", 22, UI.TEXT, true)
	_panel.add_child(_title)
	_preview = Portrait.new()
	_panel.add_child(_preview)
	_name = UI.label("", 28, UI.TEXT)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_name)
	_state = UI.label("", 22, UI.TEAL)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_state)
	_hint = UI.label("2 FREE / 8 STORE UNLOCKS", 20, UI.MUTED)
	_panel.add_child(_hint)
	for avatar: Dictionary in Portrait.ENTRIES:
		var button: Button = UI.button("", choose.bind(str(avatar.id)))
		button.tooltip_text = str(avatar.name)
		button.accessibility_name = str(avatar.name)
		for state: String in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_panel.add_child(button)
		var ring: Panel = Panel.new()
		ring.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(ring)
		var portrait: TextureRect = Portrait.new()
		portrait.show_avatar(str(avatar.id))
		button.add_child(portrait)
		var badge: Label = UI.label("", 20, UI.MUTED)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.add_child(badge)
		_buttons.append(button)
		_rings.append(ring)
		_portraits.append(portrait)
		_badges.append(badge)
		button.focus_entered.connect(_refresh_focus)
		button.focus_exited.connect(_refresh_focus)
	_cancel = UI.button("CANCEL", dismiss)
	_action = UI.button("CONFIRM", _activate, true)
	_panel.add_child(_cancel)
	_panel.add_child(_action)
	resized.connect(_layout)
	hide()

func present() -> void:
	slot = "avatar"
	_panel.show()
	if is_instance_valid(_gallery): _gallery.hide()
	_return_focus = get_viewport().gui_get_focus_owner()
	show()
	choose(PlayerManager.current_avatar_id())
	_layout()
	_buttons[_index(selected_id)].grab_focus()

func _index(id: String) -> int:
	for index: int in Portrait.ENTRIES.size():
		if str(Portrait.ENTRIES[index].id) == id:
			return index
	return 0

func choose(id: String) -> void:
	var avatar: Dictionary = Portrait.entry(id)
	if avatar.is_empty():
		return
	selected_id = id
	_preview.show_avatar(id)
	_preview.show_cosmetics(PlayerManager.current_cosmetic_id("frame"), PlayerManager.current_cosmetic_id("badge"))
	_name.text = str(avatar.name)
	var available: bool = PlayerManager.can_use_avatar(id)
	_state.text = ("EQUIPPED" if id == PlayerManager.current_avatar_id() else ("FREE" if int(avatar.price) == 0 else "OWNED")) if available else "LOCKED / %d PVP TOKENS" % int(avatar.price)
	_action.text = "CONFIRM" if available else "VIEW IN STORE"
	for index: int in _buttons.size():
		var item: Dictionary = Portrait.ENTRIES[index]
		var owned: bool = PlayerManager.can_use_avatar(str(item.id))
		var equipped: bool = str(item.id) == PlayerManager.current_avatar_id()
		_badges[index].text = "EQUIPPED" if equipped else (("FREE" if int(item.price) == 0 else "OWNED") if owned else "%d PT / LOCK" % int(item.price))
		_buttons[index].accessibility_name = "%s, %s" % [item.name, _badges[index].text]
		_portraits[index].modulate = Color.WHITE if owned else Color(0.62, 0.67, 0.73)
		var style: StyleBoxFlat = UI.box(Color("102040"), UI.GOLD if str(item.id) == id else (UI.TEXT if _buttons[index].has_focus() else (Color("33D17A") if equipped else Color("173058"))), 0)
		style.set_corner_radius_all(1000)
		style.set_border_width_all(3 if str(item.id) == id else 2)
		_rings[index].add_theme_stylebox_override("panel", style)
	_layout()

func _activate() -> void:
	if PlayerManager.can_use_avatar(selected_id):
		confirmed.emit(selected_id)
	else:
		store_requested.emit(selected_id)

func _refresh_focus() -> void:
	if visible and slot == "avatar" and is_instance_valid(_action):
		choose(selected_id)

func dismiss() -> void:
	if not visible:
		return
	hide()
	if is_instance_valid(_gallery):
		remove_child(_gallery)
		_gallery.queue_free()
		_gallery = null
		_options.clear()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	_return_focus = null
	dismissed.emit()

func _layout() -> void:
	if slot != "avatar" and is_instance_valid(_gallery) and is_instance_valid(_grid):
		var u: float = _unit()
		if not is_equal_approx(u,_gallery_scale):
			var previous: String = selected_id
			present_gallery(slot)
			_select_option(previous)
			_options[previous].grab_focus()
			return
		var width: float = minf(size.x*.89,640*u)
		_gallery.position = Vector2((size.x-width)*.5,size.y*.05)
		_gallery.size = Vector2(width,size.y*.9)
		for button: Button in _options.values():
			button.custom_minimum_size = Vector2(0,52*u if slot == "phrase" else minf(width*.22, size.y*.30))
		return
	if not is_instance_valid(_action):
		return
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().x)
	var pad: float = 16.0 / physical
	_panel.position = Vector2(size.x * 0.04, size.y * 0.05)
	_panel.size = Vector2(size.x * 0.92, size.y * 0.9)
	var area: Vector2 = _panel.size
	var footer: float = 48.0 / physical
	var heading: float = 28.0 / physical
	_title.position = Vector2(pad, pad)
	_title.size = Vector2(area.x - pad * 2, heading)
	_title.add_theme_font_size_override("font_size", maxi(20, ceili(16.0 / physical)))
	var body_top: float = pad + heading + pad * 0.5
	var body_height: float = area.y - body_top - footer - pad * 2
	var left_width: float = area.x * 0.3
	var diameter: float = minf(left_width - pad * 2, body_height * 0.64)
	_preview.position = Vector2((left_width - diameter) / 2, body_top)
	_preview.size = Vector2.ONE * diameter
	_name.position = Vector2(pad, body_top + diameter + pad * 0.35)
	_name.size = Vector2(left_width - pad * 2, body_height * 0.2)
	_state.position = Vector2(pad, _name.position.y + body_height * 0.2)
	_state.size = Vector2(left_width - pad * 2, body_height * 0.17)
	for label: Label in [_name, _state, _hint]:
		label.add_theme_font_size_override("font_size", maxi(22, ceili(16.0 / physical)))
	_hint.position = Vector2(left_width + pad, pad)
	_hint.size = Vector2(area.x - left_width - pad * 2, heading)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var grid_width: float = area.x - left_width - pad * 2
	var cell: Vector2 = Vector2(grid_width / 5, body_height / 2)
	for index: int in _buttons.size():
		var button: Button = _buttons[index]
		button.custom_minimum_size = Vector2.ZERO
		button.position = Vector2(left_width + pad + (index % 5) * cell.x, body_top + floori(index / 5.0) * cell.y)
		button.size = cell
		var side: float = minf(cell.x - pad * 0.4, cell.y - 24.0 / physical)
		_rings[index].position = Vector2((cell.x - side) / 2, 0)
		_rings[index].size = Vector2.ONE * side
		_portraits[index].position = _rings[index].position + Vector2.ONE * 5
		_portraits[index].size = Vector2.ONE * (side - 10)
		_badges[index].position = Vector2(0, side)
		_badges[index].size = Vector2(cell.x, 22.0 / physical)
		_badges[index].add_theme_font_size_override("font_size", maxi(18, ceili(13.0 / physical)))
	_cancel.position = Vector2(pad, area.y - pad - footer)
	_action.position = Vector2(area.x * 0.5 + pad * 0.5, _cancel.position.y)
	for button: Button in [_cancel, _action]:
		button.custom_minimum_size = Vector2.ZERO
		button.size = Vector2(area.x * 0.5 - pad * 1.5, footer)
		button.add_theme_font_size_override("font_size", maxi(24, ceili(16.0 / physical)))
	var focus: Array[Button] = _buttons.duplicate()
	focus.append_array([_cancel, _action])
	for index: int in focus.size():
		var button: Button = focus[index]
		button.focus_next = button.get_path_to(focus[(index + 1) % focus.size()])
		button.focus_previous = button.get_path_to(focus[(index + focus.size() - 1) % focus.size()])
		button.focus_neighbor_left = button.focus_previous
		button.focus_neighbor_right = button.focus_next
		button.focus_neighbor_top = button.get_path_to(focus[(index + focus.size() - 5) % focus.size()])
		button.focus_neighbor_bottom = button.get_path_to(focus[(index + 5) % focus.size()])
