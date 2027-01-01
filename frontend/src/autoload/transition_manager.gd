extends CanvasLayer
## Autoload overlay for screen swaps and the story and lesson navigation.
## Lives on layer 100 so it composites above ScreenHost and gameplay.

const SWAP_COVER := 0.2
const SWAP_REVEAL := 0.26

@onready var _veil: ColorRect = $ColorRect

var _tween: Tween = null
var _cover_amount: float = 0.0


func _ready() -> void:
	layer = 100
	_veil.gui_input.connect(_skip_travel)
	_veil.material = null
	_veil.color = Color(Palette.BG_DEEP, 0.0)
	_veil.visible = false
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_offsets()


func cover(_backwards: bool = false) -> void:
	await fade_to_black(SWAP_COVER)


func reveal(_backwards: bool = false) -> void:
	await fade_to_clear(SWAP_REVEAL)


func is_covered() -> bool:
	return _veil.visible and _cover_amount >= 0.999


func fade_to_black(duration: float = 0.55) -> void:
	_veil.visible = true
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_reset_offsets()
	if is_covered():
		return
	_kill_tween()
	_set_cover(_cover_amount)
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_method(_set_cover, _cover_amount, 1.0, duration)
	await _tween.finished


func fade_to_clear(duration: float = 0.55) -> void:
	_veil.visible = true
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_reset_offsets()
	_kill_tween()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_cover, _cover_amount, 0.0, duration)
	await _tween.finished
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.visible = false


func _set_cover(value: float) -> void:
	_cover_amount = clampf(value, 0.0, 1.0)
	_veil.color = Color(Palette.BG_DEEP, _cover_amount)


func _reset_offsets() -> void:
	_veil.offset_left = 0.0
	_veil.offset_top = 0.0
	_veil.offset_right = 0.0
	_veil.offset_bottom = 0.0


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


# Both controls stay live. The transparent veil catches taps while the scene
# expands from its inbox row, so a skip cannot also advance the first line.
var _travel: Tween
var _skip_armed: bool = false
var _skipped: bool = false

func _skip_travel(event: InputEvent) -> void:
	if not _travel or not _travel.is_running(): return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		_veil.accept_event()
		# Deploy and Lessons start on press. Ignore the release of that first tap.
		if event.is_pressed():
			_skip_armed = true
		elif _skip_armed:
			_skipped = true
			_travel.custom_step(1.0)

func _begin_travel() -> void:
	_skip_armed = false
	_skipped = false
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil.color.a = 0.0
	_veil.show()
	_travel = create_tween()

func _end_travel() -> void:
	_travel = null
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.hide()

func lesson_passage(art: Control, swap: Callable, reverse: bool) -> bool:
	_begin_travel()
	_veil.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var duration: float = 0.28 if reverse else 0.36
	_travel.tween_property(art, "progress", 0.5, duration).from(1.0 if reverse else 0.0)
	_travel.tween_callback(swap)
	_travel.tween_property(art, "progress", 0.0 if reverse else 1.0, duration)
	await _travel.finished
	art.hide()
	art.queue_free()
	_end_travel()
	return _skipped

func zoom_message(selector: Control, row: Control, scene: Control, reverse: bool) -> void:
	if SettingsService.reduced_motion: return
	_begin_travel()
	var point: Vector2 = selector.get_global_transform().affine_inverse() * row.get_global_rect().get_center()
	selector.pivot_offset = point
	var frame: Callable = func(t: float) -> void:
		var progress: float = 1.0 - t if reverse else t
		var zoom: float = smoothstep(0.0, 0.88, progress)
		var reveal: float = maxf(0.001, smoothstep(0.12, 1.0, progress))
		selector.scale = Vector2.ONE * (1.0 + zoom * 1.25)
		selector.position = (selector.size * 0.5 - point) * zoom
		scene.scale = Vector2.ONE * reveal
		scene.position = (point + selector.position) * (1.0 - reveal)
	frame.call(0.0)
	_travel.tween_method(frame, 0.0, 1.0, 0.32 if reverse else 0.42)
	await _travel.finished
	selector.pivot_offset = Vector2.ZERO
	for item: Control in [scene, selector]:
		item.scale = Vector2.ONE
		item.position = Vector2.ZERO
	_end_travel()
