class_name CodexScreen
extends BaseScreen
## Read-only investigation archive and practical social-engineering reference.
const UI = preload("res://src/ui/screens/intel/study_ui.gd")
const Field = preload("res://src/ui/screens/intel/codex_field_data.gd")
## The card stays a real Button; only its artwork is softened off-selection.
class LibraryCover extends Button:
	var kind: StringName = &"characters"
	var accent: Color = Color("4FE0D4")
	var selected: bool = false
	var illumination: float = 0.0:
		set(value):
			illumination = value
			queue_redraw()
	func _ready() -> void:
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
	func _draw() -> void:
		var rect: Rect2 = Rect2(Vector2.ZERO,size)
		var frame: StyleBoxFlat = StyleBoxFlat.new()
		frame.bg_color = Color("071021").lerp(Color("102B58"), illumination)
		frame.border_color = Color("28528A").lerp(Color("C8E9FF"), illumination)
		frame.set_border_width_all(2 if selected else 1)
		frame.set_corner_radius_all(3)
		frame.shadow_color = Color(0.10,.35,.95,.28) if selected else Color(0,0,0,.65)
		frame.shadow_size = 15 if selected else 8
		frame.shadow_offset = Vector2(0,5)
		draw_style_box(frame,rect)
		var ink: Color = Color("3E78B4").lerp(Color("D9F1FF"), illumination)
		draw_rect(rect.grow(-8),Color(ink,.24),false,1)
		for y: float in [size.y*.15, size.y*.70, size.y*.95]:
			for x: int in range(18, int(size.x)-18, 6):
				draw_circle(Vector2(x,y),.7,Color(ink,.45))
		for y: int in range(12,int(size.y)-12,4):
			draw_line(Vector2(10,y),Vector2(size.x-10,y),Color(0,0,0,.09),1)
		for corner: Vector2 in [Vector2(14,14),Vector2(size.x-14,14),Vector2(14,size.y-14),size-Vector2(14,14)]:
			draw_circle(corner,1.5,ink)
		# Small file-registration marks echo the reference without adding fake copy.
		for index: int in 13:
			var x: float = size.x - 24 - index*3
			draw_line(Vector2(x,size.y*.10),Vector2(x,size.y*.10-5-index%3*2),Color(ink,.5),1)
		if has_focus(): draw_rect(rect.grow(-4),Color("D9F1FF"),false,1)

const CARD_ART_SHADER: String = """shader_type canvas_item;
uniform float softness = 0.0;
uniform float illumination = 0.0;
void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * softness;
	vec4 c = texture(TEXTURE, UV) * 0.25;
	c += texture(TEXTURE, clamp(UV+vec2(d.x,0.0),vec2(0.0),vec2(1.0))) * 0.125;
	c += texture(TEXTURE, clamp(UV-vec2(d.x,0.0),vec2(0.0),vec2(1.0))) * 0.125;
	c += texture(TEXTURE, clamp(UV+vec2(0.0,d.y),vec2(0.0),vec2(1.0))) * 0.125;
	c += texture(TEXTURE, clamp(UV-vec2(0.0,d.y),vec2(0.0),vec2(1.0))) * 0.125;
	c += texture(TEXTURE, clamp(UV+d,vec2(0.0),vec2(1.0))) * 0.0625;
	c += texture(TEXTURE, clamp(UV-d,vec2(0.0),vec2(1.0))) * 0.0625;
	c += texture(TEXTURE, clamp(UV+vec2(d.x,-d.y),vec2(0.0),vec2(1.0))) * 0.0625;
	c += texture(TEXTURE, clamp(UV+vec2(-d.x,d.y),vec2(0.0),vec2(1.0))) * 0.0625;
	vec3 ink = mix(vec3(0.005,0.015,0.035), vec3(0.88,0.96,1.0), illumination);
	float halo = 1.0-smoothstep(0.05,0.60,length((UV-vec2(0.5))*vec2(1.1,1.0)));
	vec3 blue = mix(vec3(0.07,0.22,0.43),vec3(0.12,0.35,0.65),illumination);
	vec3 color = mix(blue * halo, ink, c.a);
	float scan = 1.0 - step(0.65,fract(FRAGCOORD.y/3.0))*0.07;
	COLOR = vec4(color * scan, max(c.a,halo*0.85));
}"""

const FOG_SHADER: String = """shader_type canvas_item;
uniform float clock = 0.0;
float hash(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*0.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
	vec2 p=UV*vec2(4.0,2.5);
	vec2 drift=vec2(clock*0.025,-clock*0.012);
	float warp=noise(p+drift);
	float n=noise(p+drift+warp)*0.65+noise(p*2.1-drift*1.4)*0.35;
	float wisps=smoothstep(0.22,0.70,n);
	float base=pow(UV.y,1.3)*0.65+0.12;
	COLOR=vec4(vec3(0.12,0.30,0.52),wisps*base*0.55);
}"""

## Vector silhouettes share one mask shader; no network or raster art is needed.
func _cover_symbol(kind: StringName) -> Texture2D:
	var paths: String = ""
	match kind:
		&"phishing":
			paths = '<path fill-rule="evenodd" d="M26 57H230V201H26ZM42 73V185H214V73Z"/><path d="M38 69L128 143L218 69L228 81L128 164L28 81Z"/>'
		&"smishing":
			paths = '<path fill-rule="evenodd" d="M65 19H191V237H65ZM81 35V221H175V35Z"/><path d="M97 91H159V106H97ZM97 122H149V137H97Z"/><circle cx="128" cy="199" r="8"/>'
		&"vishing":
			paths = '<path d="M63 28L98 78L78 101Q97 149 151 176L176 155L225 189L211 223Q197 242 163 225C98 200 53 155 28 90Q13 58 32 43Z"/>'
		&"pretexting":
			paths = '<path fill-rule="evenodd" d="M32 43Q128 79 224 43V123Q216 192 128 230Q40 192 32 123ZM61 103L105 114L100 134L61 122ZM151 114L195 103V122L156 134Z"/>'
		&"baiting":
			paths = '<path d="M35 112H221V151H35ZM46 161H119V231H46ZM137 161H210V231H137Z"/><path fill-rule="evenodd" d="M128 96C32 103 43 12 89 31Q113 43 128 73Q143 43 167 31C213 12 224 103 128 96ZM114 80Q90 34 75 50Q63 75 114 80ZM142 80Q193 75 181 50Q166 34 142 80Z"/>'
		&"characters":
			paths = '<path d="M128 38 C94 38 79 61 81 88 L86 119 Q89 139 104 149 L104 164 Q70 169 50 189 L37 226 L219 226 L206 189 Q186 169 152 164 L152 149 Q167 139 170 119 L175 88 C177 61 162 38 128 38Z"/>'
		&"evidence":
			paths = '<path d="M59 43 H145 L185 83 V161 H163 V94 H134 V65 H81 V188 H123 V210 H59Z"/><path d="M145 43 V83 H185Z"/><path fill-rule="evenodd" d="M165 126 A44 44 0 1 0 165 214 A44 44 0 1 0 165 126 M165 143 A27 27 0 1 1 165 197 A27 27 0 1 1 165 143Z"/><path d="M192 195 L226 229 L213 242 L179 208Z"/><path d="M92 100 H145 V111 H92Z M92 124 H129 V135 H92Z"/>'
		_:
			paths = '<path d="M75 91 C75 22 187 21 187 91 C187 119 165 131 147 145 Q138 152 138 173 H111 C111 139 121 130 139 118 Q159 105 159 91 C159 58 103 58 103 91Z"/><circle cx="125" cy="208" r="17"/>'
	var source: String = '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256"><g fill="white">%s</g></svg>' % paths
	var image: Image = Image.new()
	image.load_svg_from_string(source)
	return ImageTexture.create_from_image(image)

func _soft_button(button: Button, selected: bool = false, tab: bool = false) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var lit: bool = selected or state in ["hover", "pressed", "focus"]
		var style: StyleBoxFlat = UI.box(Color("153B37") if lit else Color("0A1730"), Color("4FE0D4") if lit else Color("34566C"), 12)
		style.set_corner_radius_all(22)
		if tab:
			style.corner_radius_bottom_left = 3
			style.corner_radius_bottom_right = 3
		style.shadow_size = 0
		button.add_theme_stylebox_override(state,style)
	button.add_theme_color_override("font_color",Color("8FF0E6") if selected else Color("F3ECD6"))
	button.add_theme_color_override("font_hover_color",Color("F3ECD6"))
	button.add_theme_color_override("font_pressed_color",Color("F3ECD6"))

var _profile_tab: int = 0
var _moment_index: int = 0
var _connection: String = ""
var _record_part: int = 0
var _compare_ids: Array[String] = []
var _comparing: bool = false
var _guide_id: String = ""
var _guide_step: int = 0
var _guide_cue: int = -1
var _guide_grid: GridContainer
var _insight_overlay: ColorRect
var _banner: Label
var _resource_label: Label
var _entry_tween: Tween
var _back_button: Button
var _section: StringName = &"characters"
var _section_buttons: Dictionary[StringName, Button] = {}
var _archive_scroll: ScrollContainer
var _archive_body: VBoxContainer
var _evidence_grid: GridContainer
var _character_grid: GridContainer
var _character_buttons: Dictionary[String, Button] = {}
var _selected_character: String = ""
var _story_snapshot: Dictionary = {}
var _expanded: Dictionary[String, bool] = {}
var _chapter: int = 1
var _chapter_buttons: Array[Button] = []
var _module_row: BoxContainer
var _module_picker: OptionButton
var _library_home: bool = true
var _library_grid: Control
var _selected_collection: StringName = &"characters"
var _library_open: Button
var _card_selection_ms: int = 0
var _sections: HBoxContainer
var _archive_search: LineEdit
var _archive_query: String = ""
var _selected_record: String = ""
var _record_origin: String = ""
var _library_buttons: Dictionary[StringName, Button] = {}
var _record_buttons: Dictionary[String, Button] = {}
var _fog: ColorRect
var _fog_clock: float = 0.0
var _presentation_active: bool = true
var _window_focused: bool = true
var _library_word: Label
var _word_glitch: float = 0.0
const COLLECTION_WORDS: Dictionary[StringName, String] = {&"characters":"CHARACTERS", &"evidence":"EVIDENCE", &"combat":"FIELD GUIDE"}

func _ready() -> void:
	var shell: Dictionary = UI.shell(self, "CODEX", _on_back_pressed)
	_fog = ColorRect.new()
	_fog.name = "LibraryFog"
	_fog.mouse_filter = MOUSE_FILTER_IGNORE
	var fog_shader: Shader = Shader.new()
	fog_shader.code = FOG_SHADER
	var fog_material: ShaderMaterial = ShaderMaterial.new()
	fog_material.shader = fog_shader
	_fog.material = fog_material
	add_child(_fog)
	_fog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	move_child(_fog, 1) # Above the shell background, below every touch control.
	_library_word = UI.label("CHARACTERS", 100, Color("497EBA"), true)
	_library_word.name = "CollectionBackdrop"
	_library_word.mouse_filter = MOUSE_FILTER_IGNORE
	_library_word.autowrap_mode = TextServer.AUTOWRAP_OFF
	_library_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_library_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_library_word.clip_text = true
	_library_word.modulate.a = .30
	add_child(_library_word)
	_library_word.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	move_child(_library_word, 2)
	for row: int in [-1, 1]:
		var echo: Label = UI.label("CHARACTERS", 100, Color("497EBA"), true)
		echo.name = "UpperEcho" if row < 0 else "LowerEcho"
		echo.mouse_filter = MOUSE_FILTER_IGNORE
		echo.autowrap_mode = TextServer.AUTOWRAP_OFF
		echo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		echo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		echo.clip_text = true
		echo.modulate.a = .60
		_library_word.add_child(echo)
		echo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_back_button = shell.back
	var layout: VBoxContainer = shell.layout
	var school_button: Button = UI.button("School Content", func() -> void: Router.push(&"school_content"))
	school_button.custom_minimum_size.x = 200
	shell.title.get_parent().add_child(school_button)
	_soft_button(school_button, false, true)
	var strip: HBoxContainer = HBoxContainer.new()
	layout.add_child(strip)
	strip.hide()
	var intro: Label = UI.label("KNOW THE THREAT. BUILD THE COUNTER.", 20, UI.TEAL)
	intro.size_flags_horizontal = SIZE_EXPAND_FILL
	strip.add_child(intro)
	_resource_label = UI.label("", 20, UI.MUTED)
	_resource_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_resource_label.hide() # Currency is unrelated to browsing the field guide.
	_resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	strip.add_child(_resource_label)
	_banner = UI.label("", 22, UI.GOLD)
	_banner.hide()
	layout.add_child(_banner)
	_sections = HBoxContainer.new()
	_sections.add_theme_constant_override("separation", 8)
	layout.add_child(_sections)
	for section: StringName in [&"characters", &"evidence", &"combat"]:
		var section_button: Button = UI.button({&"characters":"Characters", &"evidence":"Evidence", &"combat":"Field Guide"}[section], _set_section.bind(section))
		section_button.size_flags_horizontal = SIZE_EXPAND_FILL
		_sections.add_child(section_button)
		_section_buttons[section] = section_button
	_archive_search = LineEdit.new()
	_archive_search.placeholder_text = "Search this collection..."
	_archive_search.clear_button_enabled = true
	_archive_search.add_theme_font_override("font", UI.FONT)
	_archive_search.add_theme_color_override("font_color", Color("F3ECD6"))
	_archive_search.add_theme_stylebox_override("normal", UI.box(Color("0A1730"), Color("173058"), 12))
	_archive_search.add_theme_stylebox_override("focus", UI.box(Color("0A1730"), Color("4FE0D4"), 12))
	_archive_search.text_changed.connect(_filter_archive)
	layout.add_child(_archive_search)
	_archive_body = UI.scroll_column(layout)
	_archive_body.size_flags_vertical = SIZE_EXPAND_FILL
	_archive_scroll = _archive_body.get_parent() as ScrollContainer
	_archive_body.add_theme_constant_override("separation", 10)
	resized.connect(_layout)
	_refresh_resources()
	_show_library()
	AuthService.progress_changed.connect(_refresh_archive)
	PlayerManager.progress_changed.connect(_refresh_archive)
	AuthService.session_changed.connect(_archive_session_changed)
	AssetManager.sync_finished.connect(_archive_art_ready)

func on_enter(args: Dictionary) -> void:
	_presentation_active = true
	_refresh_resources()
	var skill_id: String = str(args.get("skill_id", ""))
	if args.has("chapter_id"):
		for number: int in range(1, Field.CHAPTERS.size() + 1):
			if Field.chapter_definition(number).ID == str(args.chapter_id) and _chapter_available(number):
				_set_section(&"evidence")
				_select_chapter(number)
				return
	if skill_id.is_empty():
		_show_library()
	else: load_topic(skill_id)

func on_resume() -> void:
	_presentation_active = true
	_archive_body.modulate.a = 1.0
	_refresh_resources()
	_refresh_archive()

func _process(delta: float) -> void:
	if not is_instance_valid(_fog): return
	_fog.visible = _library_home
	_library_word.visible = _library_home
	if SettingsService.reduced_motion and _word_glitch > 0.0: _reset_library_word()
	if not _presentation_active or not _window_focused or not is_visible_in_tree() or get_tree().paused or SettingsService.reduced_motion or not _library_home: return
	_fog_clock += delta
	(_fog.material as ShaderMaterial).set_shader_parameter("clock", _fog_clock)
	if _word_glitch > 0.0:
		_word_glitch = maxf(0.0, _word_glitch-delta)
		var phase: int = int((.28-_word_glitch)*40.0)
		var word: String = COLLECTION_WORDS[_selected_collection]
		if _word_glitch > .06:
			for index: int in word.length():
				if (index+phase)%4 == 0 and word[index] != " ": word[index] = "#" if phase%2 == 0 else "/"
		_library_word.text = word
		for echo: Node in _library_word.get_children(): (echo as Label).text = word
		_library_word.offset_left = float((phase%3-1)*8) if _word_glitch > 0.0 else 0.0
		_library_word.offset_right = _library_word.offset_left
		_library_word.modulate.a = .42 if phase%2 == 0 and _word_glitch > 0.0 else .30

func _reset_library_word() -> void:
	_word_glitch = 0.0
	if not is_instance_valid(_library_word): return
	_library_word.text = COLLECTION_WORDS[_selected_collection]
	for echo: Node in _library_word.get_children(): (echo as Label).text = _library_word.text
	_library_word.offset_left = 0.0
	_library_word.offset_right = 0.0
	_library_word.modulate.a = .30

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_window_focused = false
		_reset_library_word()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_window_focused = true

func _set_section(section: StringName) -> void:
	_close_insight()
	if _entry_tween != null: _entry_tween.kill()
	_archive_body.modulate.a = 1.0
	if section not in [&"characters", &"evidence", &"combat"]: return
	_library_home = false
	_reset_library_word()
	_archive_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_selected_record = ""
	_record_origin = ""
	_archive_query = ""
	_archive_search.text = ""
	_archive_search.hide()
	_sections.show()
	_expanded.clear()
	_section = section
	_archive_scroll.show()
	_banner.hide()
	_selected_character = ""
	_guide_id = ""
	_compare_ids.clear()
	_comparing = false
	for key: StringName in _section_buttons:
		_soft_button(_section_buttons[key], key == section, true)
	_refresh_archive()
	_archive_scroll.scroll_vertical = 0
	_animate_archive()
	_layout()


func _archive_session_changed(_signed_in: bool) -> void:
	_selected_character = ""
	_chapter = 1
	_selected_collection = &"characters"
	_show_library()

func _show_library() -> void:
	_close_insight()
	if _entry_tween != null: _entry_tween.kill()
	_archive_body.modulate.a = 1.0
	_library_home = true
	_reset_library_word()
	_archive_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_guide_id = ""
	_compare_ids.clear()
	_comparing = false
	_selected_character = ""
	_selected_record = ""
	_record_origin = ""
	_archive_query = ""
	_archive_search.text = ""
	_expanded.clear()
	_sections.hide()
	_banner.hide()
	_archive_search.hide()
	_archive_scroll.show()
	_refresh_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _filter_archive(query: String) -> void:
	_archive_query = query.strip_edges().to_lower()
	_refresh_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _matches_archive(text: String) -> bool:
	return _archive_query.is_empty() or text.to_lower().contains(_archive_query)

func _build_library() -> void:
	_library_grid = Control.new()
	_library_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_library_grid.size_flags_vertical = SIZE_EXPAND_FILL
	_library_grid.resized.connect(_position_library_cards.bind(false))
	_archive_body.add_child(_library_grid)
	var found: int = 0
	var total: int = 0
	var people: Array[String] = []
	for number: int in range(1, Field.CHAPTERS.size() + 1):
		var chapter: GDScript = Field.chapter_definition(number)
		var snapshot: Dictionary = Field.story_snapshot(PlayerManager.story_checkpoint(chapter.ID, false), number)
		var progress: Dictionary = Field.discovery_progress(snapshot)
		found += int(progress.found)
		total += int(progress.total)
		if _chapter_available(number):
			for id: String in Field.character_ids(snapshot):
				if id not in people: people.append(id)
	var entries: Array[Dictionary] = [
		{"id":&"characters","title":"Characters","count":"%d people" % people.size(),"accent":Color("8CBFEF")},
		{"id":&"evidence","title":"Evidence","count":"%d / %d found" % [found,total],"accent":Color("8CBFEF")},
		{"id":&"combat","title":"Field Guide","count":"%d references" % (Field.GUIDE.size()),"accent":Color("8CBFEF")}
	]
	for entry: Dictionary in entries:
		var card: LibraryCover = LibraryCover.new()
		card.kind = entry.id
		card.accent = entry.accent
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.accessibility_name = "Open %s. %s" % [entry.title,entry.count]
		card.set_meta("collection_count",str(entry.count))
		card.pressed.connect(_select_library_card.bind(entry.id))
		_library_grid.add_child(card)
		_library_buttons[entry.id] = card
		var art: TextureRect = TextureRect.new()
		art.name = "CoverArt"
		art.mouse_filter = MOUSE_FILTER_IGNORE
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture = _cover_symbol(entry.id)
		var shader: Shader = Shader.new()
		shader.code = CARD_ART_SHADER
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = shader
		art.material = material
		card.add_child(art)
		art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		art.anchor_bottom = .67
		art.offset_left = 10
		art.offset_right = -10
		art.anchor_top = .17
		art.offset_top = 0
		art.offset_bottom = 0
		if art.texture == null:
			var fallback: Label = UI.label("FILE %02d" % (entries.find(entry)+1),24,entry.accent)
			fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			art.add_child(fallback)
			fallback.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		# Labels remain sharp and outside the artwork shader.
		var tag: Label = UI.label("FILE / %02d" % (entries.find(entry)+1),14,Color("8CBFEF"))
		tag.name = "CoverTag"
		card.add_child(tag)
		tag.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
		tag.offset_left = 18
		tag.offset_top = 18
		var heading: Label = UI.label(str(entry.title),28,Color("F3ECD6"))
		heading.name = "CoverTitle"
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(heading)
		heading.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		heading.anchor_top = .70
		heading.anchor_bottom = .84
		heading.offset_left = 10
		heading.offset_right = -10
		var count: Label = UI.label(str(entry.count),20,entry.accent)
		count.name = "CoverCount"
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(count)
		count.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		count.anchor_top = .87
		count.anchor_bottom = .97
		count.offset_left = 10
		count.offset_right = -10
	var action_row: CenterContainer = CenterContainer.new()
	_archive_body.add_child(action_row)
	_library_open = UI.button("",_open_selected_collection,true)
	_soft_button(_library_open,true)
	for state: String in ["normal","hover","pressed","focus"]:
		var lit: bool = state != "normal"
		var style: StyleBoxFlat = UI.box(Color("1C4075") if lit else Color("102B58"),Color("D9F1FF") if lit else Color("729FD4"),12)
		style.set_corner_radius_all(22)
		_library_open.add_theme_stylebox_override(state,style)
	_library_open.add_theme_color_override("font_color",Color("D9F1FF"))
	action_row.add_child(_library_open)
	_position_library_cards.call_deferred(false)

func _open_selected_collection() -> void:
	if _library_home: _set_section(_selected_collection)

func _select_library_card(id: StringName) -> void:
	if not _library_home or not _library_buttons.has(id): return
	if id == _selected_collection:
		if Time.get_ticks_msec() - _card_selection_ms >= 300: _open_selected_collection()
		return
	_selected_collection = id
	_reset_library_word()
	if not SettingsService.reduced_motion: _word_glitch = .28
	_card_selection_ms = Time.get_ticks_msec()
	_position_library_cards(true)

func _position_library_cards(animate: bool) -> void:
	if not _library_home or not is_instance_valid(_library_grid) or not is_instance_valid(_library_open): return
	if _library_grid.size.x <= 0 or _library_grid.size.y < 100: return
	if _entry_tween != null: _entry_tween.kill()
	var physical: float = maxf(.25,get_viewport().get_final_transform().get_scale().x)
	var height: float = _library_grid.size.y - 24 / physical
	var width: float = minf(height*.85, _library_grid.size.x*.43)
	var spacing: float = minf(width*.90, (_library_grid.size.x-width)/2.0-12/physical)
	var order: Array[StringName] = [&"characters",&"evidence",&"combat"]
	var selected_index: int = order.find(_selected_collection)
	var moving: bool = animate and not SettingsService.reduced_motion
	if moving: _entry_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for index: int in order.size():
		var card: LibraryCover = _library_buttons[order[index]]
		var selected: bool = index == selected_index
		var side: int = 0 if selected else (-1 if index == (selected_index+2)%3 else 1)
		card.selected = selected
		card.custom_minimum_size = Vector2.ZERO
		card.size = Vector2(width,height)
		card.pivot_offset = card.size*.5
		var target: Vector2 = Vector2((_library_grid.size.x-width)*.5+side*spacing,12/physical+(0 if selected else 9/physical))
		var target_scale: Vector2 = Vector2.ONE*(1.0 if selected else .87)
		card.z_index = 3 if selected else 1
		card.accessibility_name = ("Open " if selected else "Select ") + {&"characters":"Characters",&"evidence":"Evidence",&"combat":"Field Guide"}[order[index]] + ". " + str(card.get_meta("collection_count",""))
		var art: TextureRect = card.get_node("CoverArt")
		var material: ShaderMaterial = art.material as ShaderMaterial
		var blur: float = 0.0 if selected or SettingsService.reduced_motion else 5.0
		var illumination: float = 1.0 if selected else 0.0
		if moving:
			_entry_tween.tween_property(card,"position",target,.28)
			_entry_tween.tween_property(card,"scale",target_scale,.28)
			_entry_tween.tween_property(material,"shader_parameter/softness",blur,.28)
			_entry_tween.tween_property(material,"shader_parameter/illumination",illumination,.28)
			_entry_tween.tween_property(card,"illumination",illumination,.28)
		else:
			card.position = target
			card.scale = target_scale
			material.set_shader_parameter("softness",blur)
			material.set_shader_parameter("illumination",illumination)
			card.illumination = illumination
		var title: Label = card.get_node("CoverTitle")
		var count: Label = card.get_node("CoverCount")
		title.add_theme_color_override("font_color",Color("E1F4FF") if selected else Color("8CBFEF"))
		count.add_theme_color_override("font_color",Color("A5D4FF") if selected else Color("6995C2"))
		var narrow_side: bool = side != 0 and size.x * physical < 600
		title.add_theme_font_size_override("font_size",ceili((16 if narrow_side else 20)/physical))
		title.anchor_left = 0
		title.anchor_right = 1
		title.offset_left = 10
		title.offset_right = -10
		if narrow_side:
			var exposed: float = maxf(65/physical,(spacing-width*.065)/.87-16)
			if side < 0:
				title.anchor_right = 0
				title.offset_right = exposed
			else:
				title.anchor_left = 1
				title.offset_left = -exposed
		count.visible = not narrow_side
		(card.get_node("CoverCount") as Label).add_theme_font_size_override("font_size",ceili(15/physical))
		(card.get_node("CoverTag") as Label).add_theme_font_size_override("font_size",ceili(10/physical))
		card.queue_redraw()
	# Child order, not just drawing order, makes the front card own overlapping taps.
	_library_grid.move_child(_library_buttons[_selected_collection],_library_grid.get_child_count()-1)
	_library_open.text = "OPEN " + {&"characters":"CHARACTERS",&"evidence":"EVIDENCE",&"combat":"FIELD GUIDE"}[_selected_collection]
	_library_open.custom_minimum_size = Vector2(210,48)/physical

func _library_card(parent: Control, eyebrow: String, title: String, copy: String, footer: String, callback: Callable, symbol: StringName = &"") -> Button:
	var card: Button = UI.button("", callback)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var style: StyleBoxFlat = UI.journal_box(Color("0A1730"), Color("34566C"), 18)
	style.border_width_left = 4
	style.set_corner_radius_all(16)
	style.corner_radius_top_right = 36
	style.corner_detail = 5
	card.add_theme_stylebox_override("normal", style)
	card.add_theme_stylebox_override("hover", UI.journal_box(Color("153B37"), Color("4FE0D4"), 18))
	parent.add_child(card)
	var content: VBoxContainer = UI.column(card, 12)
	content.mouse_filter = MOUSE_FILTER_IGNORE
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(title_row)
	var tag: Label = UI.label(eyebrow, 18, Color("8FF0E6"))
	tag.size_flags_horizontal = SIZE_EXPAND_FILL
	title_row.add_child(tag)
	if not symbol.is_empty():
		var icon: TextureRect = TextureRect.new()
		icon.texture = _cover_symbol(symbol)
		icon.custom_minimum_size = Vector2(52, 52)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = Color("8CBFEF")
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		title_row.add_child(icon)
	var heading: Label = UI.label(title, 30, Color("F3ECD6"))
	heading.set_meta("library_heading", true)
	content.add_child(heading)
	content.add_child(UI.label(copy, 22, Color("F3ECD6")))
	content.add_child(UI.label(footer, 18, Color("8FF0E6")))
	# Button is not a Container: place its non-interactive contents and size it to fit.
	content.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	content.offset_left = 22
	content.offset_right = -22
	content.offset_top = 18
	var fit: Callable = func() -> void:
		if not is_instance_valid(card): return
		var height: float = content.get_combined_minimum_size().y
		content.offset_bottom = content.offset_top + height
		card.custom_minimum_size.y = height + 36
	content.resized.connect(fit)
	content.minimum_size_changed.connect(fit)
	return card

func _archive_art_ready(_success: bool) -> void:
	_refresh_archive()

func _refresh_archive() -> void:
	if not is_instance_valid(_archive_body): return
	_close_insight()
	if _entry_tween != null: _entry_tween.kill()
	_archive_body.modulate.a = 1.0
	var definition: GDScript = Field.chapter_definition(_chapter)
	_story_snapshot = Field.story_snapshot(PlayerManager.story_checkpoint(definition.ID, false), _chapter)
	var scroll_position: int = _archive_scroll.scroll_vertical
	# Search scrolls with the archive so it cannot crowd the records on small phones.
	if _archive_search.get_parent() != null:
		_archive_search.get_parent().remove_child(_archive_search)
	UI.clear(_archive_body)
	_archive_body.add_child(_archive_search)
	_character_buttons.clear()
	_chapter_buttons.clear()
	_library_buttons.clear()
	_record_buttons.clear()
	_module_row = null
	_module_picker = null
	_character_grid = null
	_evidence_grid = null
	_library_grid = null
	_guide_grid = null
	_library_open = null
	_archive_search.visible = not _library_home and _section != &"combat" and _selected_character.is_empty() and _selected_record.is_empty()
	if _library_home:
		_build_library()
		_layout()
		return
	if _section == &"combat":
		_build_guide()
		_layout()
		return
	if _comparing:
		_build_comparison()
		_layout()
		return
	if not _selected_record.is_empty():
		_build_record_page()
		_layout()
		return
	if not _selected_character.is_empty():
		_build_character_profile()
		_layout()
		_archive_scroll.set_deferred("scroll_vertical", scroll_position)
		return
	_module_row = BoxContainer.new()
	_module_row.add_theme_constant_override("separation",12)
	_archive_body.add_child(_module_row)
	_module_picker = OptionButton.new()
	_module_picker.add_theme_font_override("font",UI.FONT)
	_module_picker.add_theme_font_size_override("font_size",24)
	_module_picker.accessibility_name = "Choose story module"
	for first_chapter: int in range(1, Field.CHAPTERS.size() + 1, 5):
		var index: int = (first_chapter-1)/5
		_module_picker.add_item("Module %d" % (index+1),first_chapter)
		_module_picker.set_item_disabled(index,not _chapter_available(first_chapter))
	_module_picker.select((_chapter-1)/5)
	_module_picker.item_selected.connect(func(index: int) -> void: _select_chapter(_module_picker.get_item_id(index)))
	_soft_button(_module_picker)
	_module_row.add_child(_module_picker)
	var chapter_row: HBoxContainer = HBoxContainer.new()
	chapter_row.size_flags_horizontal = SIZE_EXPAND_FILL
	chapter_row.add_theme_constant_override("separation", 8)
	_module_row.add_child(chapter_row)
	for number: int in range(1, Field.CHAPTERS.size() + 1):
		if (number-1)/5 != (_chapter-1)/5: continue
		var chapter: GDScript = Field.chapter_definition(number)
		var button: Button = UI.button("CH %02d" % chapter.NUMBER, _select_chapter.bind(number), number == _chapter)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = not _chapter_available(number)
		button.accessibility_name = "%s: %s. %s" % [Field.chapter_label(number), chapter.TITLE, "Available" if not button.disabled else "Continue the story to unlock"]
		chapter_row.add_child(button)
		_chapter_buttons.append(button)
		_soft_button(button, number == _chapter)
	var discovery: Dictionary = Field.discovery_progress(_story_snapshot)
	var collection_heading: Label = UI.label("%s / %d of %d discovered" % [definition.TITLE, discovery.found, discovery.total], 22, Color("8FF0E6"))
	collection_heading.name = "CollectionSummary"
	_archive_body.add_child(collection_heading)
	if _section == &"characters" and _selected_character.is_empty():
		_character_grid = GridContainer.new()
		_character_grid.add_theme_constant_override("h_separation", 16)
		_character_grid.add_theme_constant_override("v_separation", 16)
		_archive_body.add_child(_character_grid)
		for id: String in Field.character_ids(_story_snapshot):
			var data: Dictionary = Field.character(id, _story_snapshot)
			if not _matches_archive(str(data.name) + " " + str(data.role)): continue
			var card: Button = UI.button("", _open_character.bind(id))
			card.accessibility_name = "Open " + str(data.name) + " character file"
			card.size_flags_horizontal = SIZE_EXPAND_FILL
			_soft_button(card, false, true)
			_character_grid.add_child(card)
			_character_buttons[id] = card
			var column: VBoxContainer = UI.column(card, 6)
			column.mouse_filter = MOUSE_FILTER_IGNORE
			column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			column.offset_left = 12
			column.offset_right = -12
			column.offset_top = 20
			column.offset_bottom = -12
			column.add_child(_character_portrait(id))
			var progress: Dictionary = Field.discovery_progress(_story_snapshot, id)
			for copy: String in [str(data.name), str(data.role), "%d / %d discovered" % [progress.found, progress.total]]:
				var label: Label = UI.label(copy, 24 if copy == data.name else 18, Color("F3ECD6") if copy == data.name else Color("8FF0E6"))
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				column.add_child(label)
		if _character_buttons.is_empty(): _empty_search()
	else:
		if not _compare_ids.is_empty():
			_archive_body.add_child(UI.label("ONE RECORD PINNED / Choose a second record below", 24, Color("8FF0E6")))
			_action(_archive_body, "Cancel comparison", _clear_comparison)
		_evidence_grid = GridContainer.new()
		_evidence_grid.add_theme_constant_override("h_separation",16)
		_evidence_grid.add_theme_constant_override("v_separation",16)
		_archive_body.add_child(_evidence_grid)
		var hidden: int = 0
		for observation: Dictionary in Field.observations(_story_snapshot):
			if observation.discovered:
				if _matches_archive(str(observation.title) + " " + str(observation.text) + " " + str(observation.source)):
					_observation_card(observation, _evidence_grid)
			else: hidden += 1
		if _record_buttons.is_empty() and not _archive_query.is_empty(): _empty_search()
		_undiscovered(_archive_body, hidden)
	_layout()
	_archive_scroll.set_deferred("scroll_vertical", scroll_position)

func _chapter_available(number: int) -> bool:
	var chapter: GDScript = Field.chapter_definition(number)
	return number == 1 or PlayerManager.story_unlocked(chapter.ID) or not PlayerManager.story_checkpoint(chapter.ID, false).is_empty()

func _select_chapter(number: int) -> void:
	if number < 1 or number > Field.CHAPTERS.size() or not _chapter_available(number): return
	_chapter = number
	_compare_ids.clear()
	_comparing = false
	_selected_character = ""
	_selected_record = ""
	_expanded.clear()
	_refresh_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _character_portrait(id: String) -> Control:
	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.box(Color("0E2A28"), Color("173058"), 8))
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.set_meta("character_portrait", true)
	var image: TextureRect = TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(image)
	if id == "rham":
		var rham: Texture2D = AssetManager.get_rham_portrait(0)
		if rham != null:
			image.texture = rham
			return frame
	var sheet: Texture2D = AssetManager.get_texture("story_" + id + "_poses" if id in ["amani","liza","mika","dan"] else "chapter1_" + id) if id in Field.CHARACTER_IDS or id in ["amani","liza","mika","dan"] else null
	if sheet != null:
		var portrait: AtlasTexture = AtlasTexture.new()
		portrait.atlas = sheet
		# Neutral first pose, using the same authored row split as Chapter 1.
		var split: float = float({"john":512, "eric":524, "jobert":546, "amani":512, "liza":512,"mika":512,"dan":512}[id])
		portrait.region = Rect2(100, 0, 312, split * 0.7)
		if id in ["liza","mika","dan"]: portrait.region = Rect2(Vector2.ZERO, sheet.get_size() / Vector2(3,2))
		portrait.filter_clip = true
		image.texture = portrait
	else:
		# No invented likeness for characters without an approved in-game portrait.
		var name: String = str(Field.CHARACTERS[id].name)
		var offline: Label = UI.label(name + ("\nPortrait unavailable offline" if id in Field.CHARACTER_IDS else "\nCharacter file"), 18, Color("8FF0E6"))
		offline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		offline.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		frame.add_child(offline)
	return frame

func _animate_archive() -> void:
	if _entry_tween != null: _entry_tween.kill()
	_archive_body.modulate.a = 1.0
	if not SettingsService.reduced_motion:
		_archive_body.modulate.a = .35
		_entry_tween = create_tween()
		_entry_tween.tween_property(_archive_body,"modulate:a",1.0,.18)

func _open_character(id: String) -> void:
	if id not in Field.character_ids(_story_snapshot): return
	_expanded.clear()
	_selected_character = id
	_profile_tab = 0
	_moment_index = 0
	_connection = ""
	_refresh_archive()
	_animate_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _build_character_profile() -> void:
	if _selected_character not in Field.character_ids(_story_snapshot):
		_selected_character = ""
		_refresh_archive.call_deferred()
		return
	var data: Dictionary = Field.character(_selected_character, _story_snapshot)
	var strip: ScrollContainer = ScrollContainer.new()
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_archive_body.add_child(strip)
	var cast: HBoxContainer = HBoxContainer.new()
	strip.add_child(cast)
	for id: String in Field.character_ids(_story_snapshot):
		_action(cast, str(Field.CHARACTERS[id].name), _open_character.bind(id), id == _selected_character)
	var spread: HBoxContainer = HBoxContainer.new()
	spread.add_theme_constant_override("separation", 24)
	_archive_body.add_child(spread)
	var identity: VBoxContainer = UI.column(spread, 10)
	identity.size_flags_horizontal = SIZE_EXPAND_FILL
	identity.size_flags_stretch_ratio = .28
	identity.add_child(_character_portrait(_selected_character))
	identity.add_child(UI.label(str(data.name).to_upper(), 34, Color("F3ECD6")))
	identity.add_child(UI.label(str(data.role), 24, Color("8FF0E6")))
	identity.add_child(UI.label(str(data.background).get_slice(". ", 0) + ("" if str(data.background).get_slice(". ",0).ends_with(".") else "."), 24))
	_discovery_meter(identity, _selected_character)
	var detail: VBoxContainer = UI.column(spread, 14)
	detail.size_flags_horizontal = SIZE_EXPAND_FILL
	detail.size_flags_stretch_ratio = .72
	_tabs(["Dossier", "Connections", "Moments"], _profile_tab, _change_profile_tab, detail)
	var page: VBoxContainer = _reading_panel(detail)
	var moments: Array = data.interactions
	match _profile_tab:
		0:
			page.add_child(UI.label("WHAT YOU HAVE SEEN", 18, Color("34566C")))
			page.add_child(UI.label(str(data.behavior), 28, Color("101623")))
			var more: VBoxContainer = _foldout(page, "Background", "background", Color("8FF0E6"))
			more.add_child(UI.label(str(data.background), 24, Color("101623")))
		1:
			page.add_child(UI.label("SEEN TOGETHER IN YOUR RECORDS", 18, Color("34566C")))
			var connections: Array[String] = []
			for moment: Dictionary in moments:
				for person: String in moment.people:
					if person != _selected_character and person not in connections: connections.append(person)
			if connections.is_empty(): page.add_child(UI.label("No shared observations yet. Keep investigating.", 26, Color("101623")))
			else:
				if _connection not in connections: _connection = connections[0]
				var chips: HFlowContainer = HFlowContainer.new()
				page.add_child(chips)
				for person: String in connections:
					_action(chips, str(Field.CHARACTERS[person].name), _select_connection.bind(person), person == _connection)
				for moment: Dictionary in moments:
					if _connection in moment.people:
						_action(page, str(moment.title), _open_record.bind(str(moment.id)))
				page.add_child(UI.label("A shared record describes an encounter, not trust or guilt.", 20, Color("34566C")))
		2:
			if moments.is_empty(): page.add_child(UI.label("Their story is still unfolding. New moments appear as you investigate.", 26, Color("101623")))
			else:
				_moment_index = clampi(_moment_index, 0, moments.size()-1)
				var moment: Dictionary = moments[_moment_index]
				page.add_child(UI.label("MOMENT %02d / %02d  ·  %s" % [_moment_index+1, moments.size(), Field.chapter_label(_chapter)], 18, Color("34566C")))
				page.add_child(UI.label(str(moment.title), 30, Color("101623")))
				page.add_child(UI.label(str(moment.text).get_slice(". ",0), 26, Color("101623")))
				_action(page, "Inspect this record", _open_record.bind(str(moment.id)))
				var turn: HBoxContainer = HBoxContainer.new()
				page.add_child(turn)
				_action(turn, "Previous", _turn_moment.bind(-1)).disabled = _moment_index == 0
				_action(turn, "Next moment", _turn_moment.bind(1)).disabled = _moment_index == moments.size()-1

func _change_profile_tab(index: int) -> void:
	_profile_tab = index
	_refresh_archive()

func _select_connection(id: String) -> void:
	_connection = id
	_refresh_archive()

func _turn_moment(direction: int) -> void:
	_moment_index += direction
	_refresh_archive()

## Shared touch controls; these actions only change the local reading state.
func _action(parent: Control, text: String, callback: Callable, selected: bool = false) -> Button:
	var button: Button = UI.button(text, callback)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(button)
	_soft_button(button, selected)
	return button

func _tabs(titles: Array[String], selected: int, callback: Callable, parent: Control = null) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	(parent if parent != null else _archive_body).add_child(row)
	for index: int in titles.size(): _action(row, titles[index], callback.bind(index), index == selected)

func _discovery_meter(parent: Control, person: String = "") -> void:
	var progress: Dictionary = Field.discovery_progress(_story_snapshot, person)
	var column: VBoxContainer = UI.column(parent, 4)
	column.add_child(UI.label("%d / %d observations discovered" % [progress.found, progress.total], 18, Color("8FF0E6")))
	var bar: ProgressBar = ProgressBar.new()
	bar.name = "DiscoveryProgress"
	bar.max_value = maxi(1, int(progress.total))
	bar.value = int(progress.found)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UI.box(Color("173058"), Color("173058"), 0))
	bar.add_theme_stylebox_override("fill", UI.box(Color("4FE0D4"), Color("4FE0D4"), 0))
	column.add_child(bar)

func _foldout(parent: Control, title: String, key: String, color: Color = Color("8FF0E6")) -> VBoxContainer:
	var column: VBoxContainer = UI.column(parent, 6)
	var toggle: Button = UI.button("", Callable())
	toggle.name = "Toggle_" + key
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.toggle_mode = true
	toggle.button_pressed = _expanded.get(key, false)
	toggle.text = ("− " if toggle.button_pressed else "+ ") + title
	toggle.accessibility_name = title + (", expanded" if toggle.button_pressed else ", collapsed")
	toggle.add_theme_color_override("font_color", color)
	column.add_child(toggle)
	_soft_button(toggle)
	var body: VBoxContainer = UI.column(column, 8)
	body.name = "Details_" + key
	body.visible = toggle.button_pressed
	toggle.toggled.connect(func(open: bool) -> void:
		_expanded[key] = open
		body.visible = open
		toggle.text = ("− " if open else "+ ") + title
		toggle.accessibility_name = title + (", expanded" if open else ", collapsed"))
	return body

func _undiscovered(parent: Control, count: int) -> void:
	if count <= 0: return
	var panel: PanelContainer = UI.panel(parent, Color("102040"))
	panel.add_child(UI.label("? UNKNOWN / %d undiscovered\nContinue %s to reveal these records." % [count, Field.chapter_label(_chapter)], 20, UI.MUTED))

func _observation_card(observation: Dictionary, parent: Control) -> void:
	if not observation.discovered: return
	var id: String = str(observation.id)
	var panel: PanelContainer = UI.panel(parent, Color("0A1730"))
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UI.journal_box(Color("102040"), Color("34566C"), 16))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	var icon: TextureRect = TextureRect.new()
	icon.texture = _cover_symbol(&"evidence" if observation.status == "Known" else &"combat")
	icon.custom_minimum_size = Vector2(56, 56)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = Color("8CBFEF")
	row.add_child(icon)
	var content: VBoxContainer = UI.column(row, 6)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_child(UI.label(str(observation.status).to_upper(), 18, Color("8FF0E6")))
	var card: Button = _action(content, str(observation.title), _open_record.bind(id))
	card.name = "Record_" + id
	card.accessibility_name = str(observation.title) + ". " + str(observation.status) + ". Inspect record."
	_record_buttons[id] = card
	if not _compare_ids.is_empty():
		_action(content, "Pinned for comparison" if id in _compare_ids else "Compare with pinned", _pin_comparison.bind(id)).disabled = id in _compare_ids

func _empty_search() -> void:
	_archive_body.add_child(UI.label("No matching entries", 26, Color("F3ECD6")))
	_archive_body.add_child(UI.label("Try a name or keyword from this chapter. Search includes only discovered records.", 22, UI.MUTED))

func _open_record(id: String) -> void:
	for observation: Dictionary in Field.observations(_story_snapshot):
		if str(observation.id) != id or not observation.discovered: continue
		_record_origin = _selected_character
		_selected_record = id
		_record_part = 0
		_refresh_archive()
		_animate_archive()
		_archive_scroll.set_deferred("scroll_vertical", 0)
		return

func _reading_panel(parent: Control = null) -> VBoxContainer:
	var panel: PanelContainer = UI.panel(parent if parent != null else _archive_body, Color("F3ECD6"))
	panel.name = "ReadingPage"
	var paper: StyleBoxFlat = UI.box(Color("F3ECD6"),Color("B7AE96"),24)
	paper.set_corner_radius_all(16)
	paper.corner_radius_top_right = 36
	panel.add_theme_stylebox_override("panel", paper)
	return UI.column(panel, 20)

func _available_record(id: String) -> Dictionary:
	for observation: Dictionary in Field.observations(_story_snapshot):
		if str(observation.id) == id and observation.discovered: return observation
	return {}

func _build_record_page() -> void:
	var record: Dictionary = _available_record(_selected_record)
	if record.is_empty():
		_archive_body.add_child(UI.label("This record is not available in the current progress.", 24, UI.MUTED))
		_action(_archive_body, "Back to collection", _close_record)
		return
	_archive_body.add_child(UI.label("INSPECTION DESK / " + Field.chapter_label(_chapter).to_upper(), 18, Color("8FF0E6")))
	_archive_body.add_child(UI.label(str(record.title), 34))
	_tabs(["Finding", "Status", "Full record"], _record_part, _change_record_part)
	var page: VBoxContainer = _reading_panel()
	match _record_part:
		0:
			page.add_child(UI.label("RECORDED FINDING", 18, Color("34566C")))
			var finding: String = str(record.text).get_slice(". ", 0)
			var cues: Array = Field.inspection_cues(finding)
			_highlighted_copy(page, finding, cues, func(index: int) -> void: _show_insight(str(cues[index][0]), str(cues[index][1])))
			_action(page, str(record.status) + "  /  What does this label mean?", _change_record_part.bind(1))
			if not cues.is_empty(): page.add_child(UI.label("Tap the underlined detail for a closer look.", 20, Color("34566C")))
			_action(page, "SOURCE  ·  " + str(record.source), _change_record_part.bind(2))
		1:
			page.add_child(UI.label(str(record.status).to_upper(), 22, Color("34566C")))
			page.add_child(UI.label(_status_meaning(str(record.status)), 28, Color("101623")))
			page.add_child(UI.label("Read the source before drawing a conclusion about a person.", 22, Color("34566C")))
		2:
			page.add_child(UI.label("SOURCE / " + str(record.source), 20, Color("34566C")))
			page.add_child(UI.label(str(record.text), 26, Color("101623")))
	_action(_archive_body, "Compare with another record", _pin_comparison.bind(_selected_record))
	_action(_archive_body, "Back to " + ("character" if not _record_origin.is_empty() else "evidence"), _close_record)

func _status_meaning(status: String) -> String:
	match status:
		"Known": return "An observation recorded in the story. It does not verify every claim made by the people involved."
		"Unverified": return "Someone made this claim, but your records do not independently confirm it."
		_: return "This question remains unresolved in the records you have discovered."

func _change_record_part(index: int) -> void:
	_record_part = index
	_refresh_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _pin_comparison(id: String) -> void:
	if _available_record(id).is_empty(): return
	if id not in _compare_ids: _compare_ids.append(id)
	_selected_character = ""
	_selected_record = ""
	_record_origin = ""
	_archive_query = ""
	_archive_search.text = ""
	_section = &"evidence"
	for key: StringName in _section_buttons: _soft_button(_section_buttons[key], key == _section, true)
	_comparing = _compare_ids.size() == 2
	_refresh_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _clear_comparison() -> void:
	_compare_ids.clear()
	_comparing = false
	_refresh_archive()

func _build_comparison() -> void:
	_archive_search.hide()
	_archive_body.add_child(UI.label("SIDE BY SIDE", 32))
	_archive_body.add_child(UI.label("What agrees? What differs? What still needs verification?", 24, Color("8FF0E6")))
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	_archive_body.add_child(columns)
	for id: String in _compare_ids:
		var record: Dictionary = _available_record(id)
		if record.is_empty():
			_clear_comparison.call_deferred()
			return
		var panel: PanelContainer = UI.panel(columns, Color("102040"))
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		var content: VBoxContainer = UI.column(panel, 16)
		content.add_child(UI.label(str(record.status).to_upper(), 18, Color("8FF0E6")))
		content.add_child(UI.label(str(record.title), 28))
		content.add_child(UI.label(str(record.text), 24))
		content.add_child(UI.label(str(record.source), 20, UI.MUTED))
	_archive_body.add_child(UI.label("Similar wording is supporting context, not proof of who sent a message.", 22, UI.MUTED))
	_action(_archive_body, "Finish comparison", _clear_comparison)

func _close_record() -> void:
	_selected_record = ""
	_selected_character = _record_origin
	_record_origin = ""
	_refresh_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _refresh_resources() -> void:
	_resource_label.text = "%d CR  /  %d THREAT" % [maxi(0, PlayerManager.credits), maxi(0, AuthService.threat_points())]

func load_topic(skill_id: String) -> void:
	_set_section(&"combat")
	for id: String in Field.GUIDE:
		if skill_id.to_lower().contains(id):
			_open_guide(id)
			return
	# Unknown legacy skill links open the reference index, never an unrelated entry.

func _open_guide(id: String) -> void:
	if not Field.GUIDE.has(id): return
	_guide_id = id
	_guide_step = 0
	_guide_cue = -1
	_refresh_archive()
	_animate_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _build_guide() -> void:
	if _guide_id.is_empty():
		_archive_body.add_child(UI.label("KNOW THE MOVE. CHOOSE YOUR RESPONSE.", 28, Color("F3ECD6")))
		_archive_body.add_child(UI.label("Five ways trust gets exploited. Tap a topic to look closer.", 22, Color("8FF0E6")))
		_guide_grid = GridContainer.new()
		_guide_grid.add_theme_constant_override("h_separation", 16)
		_guide_grid.add_theme_constant_override("v_separation", 16)
		_archive_body.add_child(_guide_grid)
		for id: String in Field.GUIDE:
			var topic: Dictionary = Field.GUIDE[id]
			_library_card(_guide_grid, str(topic.channel), str(topic.title), str(topic.summary), "Inspect example", _open_guide.bind(id), StringName(id))
		return
	var topic: Dictionary = Field.GUIDE[_guide_id]
	_archive_body.add_child(UI.label(str(topic.channel).to_upper() + " / FIELD GUIDE", 18, Color("8FF0E6")))
	_archive_body.add_child(UI.label(str(topic.title), 34))
	_tabs(["01 Spot", "02 Verify", "03 Respond"], _guide_step, _change_guide_step)
	var page: VBoxContainer = _reading_panel()
	if _guide_step == 0:
		page.add_child(UI.label("FICTIONAL EXAMPLE / TAP THE HIGHLIGHTED PHRASES", 18, Color("34566C")))
		_highlighted_copy(page, str(topic.example), topic.cues, _select_guide_cue)
		var cues: HFlowContainer = HFlowContainer.new()
		page.add_child(cues)
		for index: int in topic.cues.size():
			_action(cues, "Clue %02d" % (index+1), _select_guide_cue.bind(index), index == _guide_cue).accessibility_name = "Explain " + str(topic.cues[index][0])
	else:
		page.add_child(UI.label("VERIFY INDEPENDENTLY" if _guide_step == 1 else "TAKE THE SAFE NEXT STEP", 18, Color("34566C")))
		page.add_child(UI.label(str(topic.verify if _guide_step == 1 else topic.respond), 28, Color("101623")))
		page.add_child(UI.label(str(topic.remember), 22, Color("34566C")))
	if _guide_step < 2: _action(_archive_body, "Next: " + ("verify" if _guide_step == 0 else "respond"), _change_guide_step.bind(_guide_step+1))
	_action(_archive_body, "All five topics", _close_guide)

func _change_guide_step(index: int) -> void:
	_guide_step = index
	_refresh_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _select_guide_cue(index: int) -> void:
	if _guide_id.is_empty() or index < 0 or index >= Field.GUIDE[_guide_id].cues.size(): return
	_guide_cue = index
	var cue: Array = Field.GUIDE[_guide_id].cues[index]
	_show_insight(str(cue[0]), str(cue[1]))

func _highlighted_copy(parent: Control, copy: String, cues: Array, callback: Callable) -> void:
	var rich: RichTextLabel = RichTextLabel.new()
	rich.name = "InteractiveExcerpt"
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.size_flags_horizontal = SIZE_EXPAND_FILL
	rich.add_theme_font_override("normal_font", UI.FONT)
	var physical: float = maxf(.25, get_viewport().get_final_transform().get_scale().x)
	rich.add_theme_font_size_override("normal_font_size", maxi(28, ceili(18/physical)))
	rich.add_theme_color_override("default_color", Color("101623"))
	# Authored excerpts only. Escape brackets before inserting our own link markup.
	var marked: String = copy.replace("[", "[lb]")
	for index: int in cues.size():
		var phrase: String = str(cues[index][0]).replace("[", "[lb]")
		marked = marked.replace(phrase, "[url=%d][color=#174DA5][u]%s[/u][/color][/url]" % [index, phrase])
	rich.text = marked
	rich.meta_clicked.connect(func(meta: Variant) -> void: callback.call(str(meta).to_int()))
	parent.add_child(rich)

func _show_insight(title: String, copy: String) -> void:
	_close_insight()
	_insight_overlay = ColorRect.new()
	_insight_overlay.name = "InsightOverlay"
	_insight_overlay.color = Color("050B18", .88)
	add_child(_insight_overlay)
	_insight_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin: MarginContainer = MarginContainer.new()
	_insight_overlay.add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for edge: String in ["left","right"]: margin.add_theme_constant_override("margin_"+edge, int(size.x*.12))
	for edge: String in ["top","bottom"]: margin.add_theme_constant_override("margin_"+edge, int(size.y*.12))
	var panel: PanelContainer = UI.panel(margin, Color("102040"))
	panel.add_theme_stylebox_override("panel", UI.journal_box(Color("102040"), Color("4FE0D4"), 24))
	var content: VBoxContainer = UI.column(panel, 18)
	content.add_child(UI.label("CLOSER LOOK", 18, Color("8FF0E6")))
	content.add_child(UI.label(title, 32))
	var reading: VBoxContainer = UI.scroll_column(content)
	var explanation: Label = UI.label(copy, 28)
	explanation.name = "CueExplanation"
	reading.add_child(explanation)
	_action(content, "Got it", _close_insight).grab_focus()
	UI.fit_touch(_insight_overlay)

func _close_insight() -> void:
	if not is_instance_valid(_insight_overlay): return
	remove_child(_insight_overlay)
	_insight_overlay.queue_free()
	_insight_overlay = null

func _close_guide() -> void:
	_guide_id = ""
	_refresh_archive()
	_archive_scroll.set_deferred("scroll_vertical", 0)

func _layout() -> void:
	if not is_instance_valid(_archive_body): return
	var physical: float = maxf(0.25, get_viewport().get_final_transform().get_scale().x)
	var short_screen: bool = size.y * physical < 500.0
	UI.fit_touch(self)
	if is_instance_valid(_library_word):
		var word_width: float = UI.TITLE.get_string_size("FIELD GUIDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
		var word_size: int = int(minf(140.0, (size.x-48.0)*100.0/maxf(1.0,word_width)))
		_library_word.add_theme_font_size_override("font_size", word_size)
		for echo: Node in _library_word.get_children():
			var row: Label = echo as Label
			row.add_theme_font_size_override("font_size", word_size)
			row.offset_top = size.y * (-.36 if row.name == &"UpperEcho" else .36)
			row.offset_bottom = row.offset_top
	for heading: Node in _archive_body.find_children("*", "Label", true, false):
		if heading.has_meta("library_heading"):
			(heading as Label).add_theme_font_size_override("font_size", maxi(30, ceili(22 / physical)))
	if _library_home:
		if is_instance_valid(_library_grid):
			# The VBox gives the deck only the space left after its title and CTA.
			_library_grid.custom_minimum_size.y = 120.0/physical
			_position_library_cards(false)
	else:
		if is_instance_valid(_module_row):
			_module_row.vertical = size.x * physical < 600
			_module_picker.custom_minimum_size = Vector2(112,48)/physical
		if is_instance_valid(_evidence_grid): _evidence_grid.columns = 2 if size.x * physical >= 600 else 1
		if is_instance_valid(_character_grid):
			_character_grid.columns = 3 if size.x * physical >= 600 else 1
		for card: Button in _character_buttons.values():
			card.custom_minimum_size.y = (202 if short_screen else 266) / physical
		for node: Node in _archive_body.find_children("*", "PanelContainer", true, false):
			if node.has_meta("character_portrait") and not node.has_meta("cover_portrait"):
				(node as Control).custom_minimum_size = Vector2(120, 140 if short_screen else 260)/physical if not _selected_character.is_empty() else Vector2(128, 112 if short_screen else 140)/physical
	if is_instance_valid(_guide_grid): _guide_grid.columns = 2 if size.x * physical >= 600 else 1
	_archive_search.custom_minimum_size.y = maxf(48, 48 / physical)
	_archive_search.add_theme_font_size_override("font_size", maxi(22, ceili(16 / physical)))

func can_go_back() -> bool:
	if is_instance_valid(_insight_overlay):
		_close_insight()
		return false
	if _library_home: return true
	if _comparing or not _compare_ids.is_empty():
		_clear_comparison()
		return false
	if not _selected_record.is_empty():
		_close_record()
		return false
	if not _selected_character.is_empty():
		_selected_character = ""
		_refresh_archive()
		return false
	if not _guide_id.is_empty():
		_close_guide()
		return false
	_show_library()
	return false

func _on_back_pressed() -> void:
	if not can_go_back():
		return
	# Preserve existing remediation behavior.
	PlayerManager.locked_stages.clear()
	Router.request_back()

func on_exit() -> void:
	_close_insight()
	_presentation_active = false
	_reset_library_word()
	if _entry_tween != null:
		_entry_tween.kill()
	PlayerManager.locked_stages.clear()

func _exit_tree() -> void:
	if _entry_tween != null:
		_entry_tween.kill()
