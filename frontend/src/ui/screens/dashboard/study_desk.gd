extends TextureRect
## A single camera links the student's devices. All measurements are in desk
## space. The menus themselves stay native Controls at the end of each shot.
const PULLBACK := Vector3(0, 0.495, 1.24)
const MAIN := Vector3(0, 0.56, 0)
const PANEL := 0.90
const LAPTOP := 0.65
const SIDE := 0.76
const PHONE := 0.49
const CYAN := "55efe1"
const INK := "090f24"
const STEEL := "344976"
const BLUE := "316fff"

var _view: SubViewport
var _eye: Camera3D
var _set: Node3D
var _lid: Node3D
var _mobile: Node3D
var _alerts: MultiMeshInstance3D
var _student: Node3D
var _hands: Array[Node3D] = []
var _sleeves: Array[Node3D] = []
var _aspect: float
var _laptop: Vector3
var _phone: Vector3
var _archive: Vector3
var _boxes: Array[Transform3D] = []
var _colors: Array[Color] = []
var _paint: ShaderMaterial
var _sphere: SphereMesh
var _keys: MultiMeshInstance3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	texture_filter = TEXTURE_FILTER_LINEAR
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	texture = _view.get_texture()
	_eye = Camera3D.new()
	_eye.fov = 52.0
	_eye.near = 0.035
	_view.add_child(_eye)
	_eye.current = true
	_paint = ShaderMaterial.new()
	_paint.shader = Shader.new()
	_paint.shader.code = """
shader_type spatial;
render_mode unshaded;
uniform vec3 tint : source_color = vec3(1.);
void fragment(){
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.)).xyz);
	float light = 0.72 + 0.28*n.z + 0.24*n.y - 0.12*n.x;
	vec3 rim = vec3(0.12,0.065,0.075)*max(0.,-n.x) + vec3(0.04,0.09,0.17)*max(0.,n.x);
	ALBEDO = COLOR.rgb * tint * light + rim;
}
"""
	_sphere = SphereMesh.new()
	_sphere.radial_segments = 12
	_sphere.rings = 7
	resized.connect(_resize)
	_resize()

func _resize() -> void:
	if size.y < 1 or size.x < 1: return
	var pixels: Vector2 = size * get_viewport_transform().get_scale()
	_view.size = Vector2i((pixels * minf(1.0, 900.0 / pixels.y)).round())
	var ratio: float = size.x / size.y
	if not is_equal_approx(_aspect, ratio):
		_aspect = ratio
		_build()
	pose(&"", 0.0)

func _node(parent: Node, at: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	parent.add_child(n)
	n.position = at
	return n

# A batch for each rigid part, including all keys and all the campus windows.
func _box(at: Vector3, dims: Vector3, color: String, spin: float = 0.0) -> void:
	_boxes.append(Transform3D(Basis(Vector3.BACK, spin) * Basis.from_scale(dims), at))
	_colors.append(Color(color))

func _batch(parent: Node3D) -> MultiMeshInstance3D:
	var part: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = BoxMesh.new()
	batch.instance_count = _boxes.size()
	for i: int in _boxes.size():
		batch.set_instance_transform(i, _boxes[i])
		batch.set_instance_color(i, _colors[i])
	part.multimesh = batch
	part.material_override = _paint
	parent.add_child(part)
	_boxes.clear()
	_colors.clear()
	return part

func _oval(parent: Node3D, at: Vector3, dims: Vector3, color: String, spin: float = 0.0) -> MeshInstance3D:
	var obj: MeshInstance3D = MeshInstance3D.new()
	obj.mesh = _sphere
	obj.transform = Transform3D(Basis(Vector3.BACK, spin) * Basis.from_scale(dims), at)
	var mat: ShaderMaterial = _paint.duplicate() as ShaderMaterial
	mat.set_shader_parameter("tint", Color(color))
	obj.material_override = mat
	parent.add_child(obj)
	return obj

func _build() -> void:
	if _set:
		_set.queue_free()
		_set.hide()
	_hands.clear()
	_sleeves.clear()
	_set = _node(_view, Vector3.ZERO)
	_rng.seed = 247
	var edge: float = _aspect * PANEL * 0.5
	_laptop = Vector3(-edge - _aspect * LAPTOP * 0.5 - 0.035, 0.092, 0.28)
	_phone = Vector3(edge + 0.163, 0.30, 0.009)
	_archive = Vector3(edge + _aspect * SIDE * 0.5 + 0.19, 0.67, -0.15)
	_room()
	_devices()
	_player()

func _room() -> void:
	# Dusk through the windows. The nearby mullions slide faster than the skyline.
	var sky: Array[String] = ["ffb579","f78e73","bb7593","795a97","4c528d","303c72","132449"]
	for i: int in 60:
		var k: float = i / 10.0
		var tone: Color = Color(sky[int(k)]).lerp(Color(sky[int(k)+1]), fmod(k, 1.0))
		_box(Vector3(0, -1 + i * 0.15, -10), Vector3(40,0.152,0.02), tone.to_html(false))
	for i: int in 65:
		_box(Vector3(_rng.randf_range(-11,11), _rng.randf_range(1,6), -9), Vector3(0.025,0.025,0.01), "ffeac6")
	for i: int in range(-14,15):
		var x: float = i * 0.72
		var top: float = _rng.randf_range(0.18, 1.9)
		var z: float = _rng.randf_range(-6,-4)
		_box(Vector3(x,top-1.6,z),Vector3(0.74,3.2,0.45),"26335a" if i%2 else "39406b")
		for row: int in 8:
			for col: int in 3:
				if _rng.randf() < 0.57:
					_box(Vector3(x+(col-1)*0.177,top-0.15-row*0.21,z+0.23),Vector3(0.094,0.103,0.01),"ffc587" if col%2 else "778cc0")
	# The school clock tower
	_box(Vector3(-2.2,0.25,-3.35), Vector3(0.82,2.42,0.53),"22294a")
	_box(Vector3(-2.2,1.5,-3.35),Vector3(0.91,0.10,0.62),"171e37")
	_box(Vector3(-2.2,1.64,-3.35),Vector3(0.55,0.23,0.4),"363258")
	_box(Vector3(-2.2,1.9,-3.3),Vector3(0.035,0.33,0.035),INK)
	_oval(_set,Vector3(-2.2,1.05,-3.06),Vector3(0.48,0.48,0.04),"ffcb89")
	_box(Vector3(-2.2,1.11,-3.02),Vector3(0.024,0.15,0.02),INK)
	_box(Vector3(-2.15,1.02,-3.02),Vector3(0.13,0.025,0.02),INK,-0.5)
	for i: int in range(-4,5):
		_box(Vector3(i*1.52+0.33,1.0,-1.1),Vector3(0.065,4.5,0.1),"111930")
		_box(Vector3(i*1.52+0.29,1.0,-1.1),Vector3(0.012,4.5,0.1),"bd7681")
	_box(Vector3(0,0.24,-1.1),Vector3(18,0.1,0.14),"151c37")
	_box(Vector3(0,-0.048,0.28),Vector3(8,0.09,1.95),"584259")
	for i: int in 10:
		_box(Vector3(0,0,1.19-i*0.19),Vector3(8,0.006,0.006),"2b233a")
	_box(Vector3(0,0.007,0.68),Vector3(1.61,0.014,0.78),"334d77")
	_box(Vector3(0,0.014,0.68),Vector3(1.59,0.013,0.76),"111b36")
	_box(Vector3(0,-0.08,1.245),Vector3(8,0.016,0.016),"ffaf77")
	_box(Vector3(0,-1.0,0.0),Vector3(30,0.02,30),"0b1124")
	for side: float in [-1.0, 1.0]:
		var x: float = side * (_aspect * 1.23 + 0.32)
		for i: int in 6:
			var book: float = 0.36 + _rng.randf()*0.25
			_box(Vector3(x+0.09*i,book*0.5,-0.14),Vector3(0.086,book,0.34),["b05855","2a4773","dfad66","147979"][i%4])
			_box(Vector3(x+0.09*i,book-0.082,0.034),Vector3(0.065,0.026,0.008),"ffe3bb")
			_box(Vector3(x+0.09*i,0.077,0.034),Vector3(0.074,0.008,0.008),"dfad66")
	_box(Vector3(-_aspect * PANEL * 0.5 - 0.165,0.16,0.026),Vector3(0.24,0.32,0.22),"bb6649")
	_box(Vector3(-_aspect * PANEL * 0.5 - 0.165,0.31,0.026),Vector3(0.253,0.042,0.234),"ef9967")
	for i: int in 11:
		_oval(_set,Vector3(-_aspect * PANEL * 0.5 - 0.165+0.098*cos(i*2.2),0.418+i*0.016,0.021+0.045*sin(i)),Vector3(0.086,0.313,0.086),"47a58c" if i%2 else "207067",sin(i)*0.94)
	_batch(_set)

func _panel(p: Vector3, h: float, laptop: bool = false) -> void:
	var w: float = h * _aspect
	_box(p - Vector3(0,0,0.046), Vector3(w+0.086,h+0.088,0.056),STEEL)
	_box(p - Vector3(0,0,0.02), Vector3(w+0.077,h+0.079,0.032),INK)
	_box(p,Vector3(w,h,0.004),"0c1936")
	_box(p+Vector3(0,-h*0.5-0.02,0),Vector3(0.066,0.004,0.005),CYAN)
	_box(p+Vector3(0,h*0.5+0.018,0),Vector3(0.015,0.012,0.006),STEEL)
	if not laptop:
		_box(p+Vector3(0,-p.y*0.5,-0.1),Vector3(0.17,p.y,0.08),"1e2a4a")
		_box(p+Vector3(0,-p.y+0.019,-0.046),Vector3(w*0.39,0.038,0.28),INK)
	for i: int in 3:
		_box(p+Vector3((i-1)*0.059,0,0.006), Vector3(0.042,0.147,0.008),CYAN if i==1 else BLUE,-0.39)

func _keyboard(p: Vector3, w: float, laptop: bool) -> void:
	var step: float = w / 16.0
	_box(p, Vector3(w+0.025,0.04,step*5.6),INK)
	for row: int in 5:
		for col: int in 16:
			if row == 4 and col > 4 and col < 11: continue
			var span: int = 7 if row == 4 and col == 4 else 1
			var at: Vector3 = p + Vector3((col-8+span*0.5)*step,0.031,(row-2)*step)
			var cap: String = "31406a" if row != 0 else "233157"
			if col == 15 or (col == 0 and row == 0): cap = BLUE
			if not laptop: at.y += 0.038 - row * 0.012
			_box(at, Vector3(step*span-0.006,0.019,step-0.008),cap)
			if not laptop:
				_box(at + Vector3(0,0.004,step*0.5-0.003),Vector3(step*span-0.01,0.004,0.002),CYAN)

func _devices() -> void:
	_panel(MAIN,PANEL)
	_panel(_archive,SIDE)
	_keyboard(Vector3(-0.04,0.058,0.467),0.88,false)
	_oval(_set,Vector3(0.536,0.063,0.68),Vector3(0.155,0.096,0.211),STEEL)
	_box(Vector3(0.536,0.109,0.68),Vector3(0.01,0.01,0.055),CYAN)
	# A pair of horizontal speakers below the monitor, clear of its controls.
	for side: float in [-1.0,1.0]:
		var x: float = side * _aspect * 0.32
		_box(Vector3(x,0.056,0.084),Vector3(0.275,0.112,0.16),"141f39")
		for offset: float in [-0.072,0.072]:
			_oval(_set,Vector3(x + offset,0.056,0.167),Vector3(0.089,0.089,0.01),STEEL)
			_oval(_set,Vector3(x + offset,0.056,0.172),Vector3(0.056,0.056,0.009),INK)
		_box(Vector3(x,0.059,0.168),Vector3(0.027,0.004,0.004),CYAN)
	var w: float = LAPTOP * _aspect
	_box(_laptop+Vector3(0,-0.059,0.34),Vector3(w+0.08,0.056,0.71),STEEL)
	_box(_laptop+Vector3(0,-0.047,0.55),Vector3(w*0.33,0.036,0.19),"1a2542")
	_box(_laptop+Vector3(0,-0.059,0.696),Vector3(w*0.84,0.006,0.007),CYAN)
	_keyboard(_laptop+Vector3(0,-0.01,0.222),w*0.86,true)
	_box(_phone-Vector3(0,0.278,0),Vector3(0.35,0.041,0.25),INK)
	_box(_phone-Vector3(0,0.278,-0.126),Vector3(0.254,0.008,0.007),BLUE)
	_batch(_set)
	_lid = _node(_set, _laptop)
	_panel(Vector3(0,LAPTOP*0.5+0.032,0),LAPTOP,true)
	_batch(_lid)
	for row: int in 5:
		for col: int in 16:
			_box(_laptop+Vector3((col-7.5)*w*0.86/16.0,0.032,0.222+(row-2)*w*0.86/16.0),Vector3(w*0.023,0.003,0.009),CYAN)
	_keys = _batch(_set)
	_mobile = _node(_set, _phone)
	_box(Vector3.ZERO, Vector3(0.274,PHONE,0.035),INK)
	_box(Vector3(0,0,0.019),Vector3(0.248,0.456,0.006),"142757")
	_box(Vector3(0,0.21,0.025),Vector3(0.078,0.018,0.004),INK)
	_box(Vector3(0,-0.209,0.025),Vector3(0.088,0.004,0.005),CYAN)
	_batch(_mobile)
	for i: int in 3:
		_box(Vector3(0,0.079-i*0.085,0.025),Vector3(0.212,0.071,0.005),"2c4b89")
		_box(Vector3(-0.073,0.079-i*0.085,0.029),Vector3(0.034,0.034,0.005),CYAN if i==0 else BLUE)
		_box(Vector3(0.024,0.079-i*0.085,0.029),Vector3(0.106,0.009,0.005),"a7d6ff")
	_alerts = _batch(_mobile)

func _player() -> void:
	_student = _node(_set, Vector3(0,0,1.50))
	# Hood, collar, headphones and hair seen from behind.
	_oval(_student,Vector3(0,0.15,0),Vector3(0.77,1.05,0.53),"203469")
	_oval(_student,Vector3(0,0.43,0.085),Vector3(0.875,0.4,0.54),"2c57a2")
	_oval(_student,Vector3(0,0.5,0.086),Vector3(0.80,0.296,0.489),"467ed8")
	_oval(_student,Vector3(0,0.555,0.048),Vector3(0.69,0.21,0.475),"122456")
	_oval(_student,Vector3(0,0.65,-0.03),Vector3(0.25,0.34,0.258),"a85f46")
	_oval(_student,Vector3(0,0.822,-0.04),Vector3(0.426,0.489,0.45),"da8962")
	_oval(_student,Vector3(0,0.926,0.013),Vector3(0.485,0.47,0.478),"12132a")
	_oval(_student,Vector3(0,0.839,0.099),Vector3(0.429,0.414,0.312),"111328")
	for i: int in 15:
		var a: float = i * TAU / 15
		_oval(_student,Vector3(0.173*cos(a),0.97+0.038*cos(a*4),0.151*sin(a)),Vector3(0.16,0.318,0.159),"1c1c35" if i%2 else "12142a",cos(a)*0.53-0.34)
	for i: int in 13:
		var a: float = i*PI/12
		_box(Vector3(cos(a)*0.278,0.869+sin(a)*0.332,-0.023),Vector3(0.038,0.10,0.079),INK,a)
		_box(Vector3(cos(a)*0.299,0.869+sin(a)*0.353,-0.023),Vector3(0.009,0.10,0.045),STEEL,a)
	_batch(_student)
	for side: float in [-1.0,1.0]:
		_oval(_student, Vector3(0.248*side,0.836,-0.025),Vector3(0.123,0.227,0.219),INK)
		_oval(_student, Vector3(0.291*side,0.836,-0.025),Vector3(0.062,0.161,0.165),CYAN)
		_oval(_student, Vector3(0.305*side,0.836,-0.025),Vector3(0.053,0.137,0.141),"142347")
		_sleeves.append(_oval(_student,Vector3.ZERO,Vector3.ONE,"294786"))
		_sleeves.append(_oval(_student,Vector3.ZERO,Vector3.ONE,"335aa7"))
		var hand: Node3D = _node(_student,Vector3.ZERO)
		_hands.append(hand)
		_oval(hand,Vector3.ZERO,Vector3(0.147,0.086,0.17),"e99a6d")
		for f: int in 4:
			_oval(hand,Vector3((f-1.5)*0.032,0.005,-0.088),Vector3(0.032,0.042,0.125-absf(f-1.5)*0.022),"f1a878")
		_oval(hand,Vector3(-side*0.071,0,-0.035),Vector3(0.05,0.056,0.114),"e99a6d",side*0.5)

func _segment(sleeve: Node3D, a: Vector3, b: Vector3, width: float) -> void:
	sleeve.transform = Transform3D(Basis.looking_at(b-a) * Basis.from_scale(Vector3(width,width,a.distance_to(b)+0.13)),(a+b)*0.5)

func _reach(side: float, reach: float, goal: Vector3) -> void:
	_student.rotation.y = -side * reach * 0.43
	_student.position.x = side * reach * 0.24
	for i: int in 2:
		var sign_x: float = i * 2.0 - 1.0
		var amount: float = reach if sign_x == side else 0.0
		var shoulder: Vector3 = Vector3(sign_x*0.326,0.419,0)
		var elbow: Vector3 = Vector3(sign_x*(0.439+0.145*amount),0.13+0.166*amount,-0.276)
		var wrist: Vector3 = _student.to_local(Vector3(sign_x*0.39,0.151,0.75).lerp(goal,amount))
		_segment(_sleeves[2*i],shoulder,elbow,0.242)
		_segment(_sleeves[2*i+1],elbow,wrist,0.194)
		_hands[i].position = wrist
		_hands[i].rotation.y = -side * amount * 0.15
		_hands[i].rotation.x = 0.0

func _project(center: Vector3, height: float) -> Rect2:
	var distance: float = _eye.position.z - center.z
	var unit: float = size.y / (2.0 * tan(deg_to_rad(_eye.fov*0.5)) * distance)
	var extent: Vector2 = Vector2(_aspect,1.0)*height*unit
	var offset: Vector3 = center - _eye.position
	return Rect2((size-extent)*0.5 + Vector2(offset.x,-offset.y)*unit,extent)

func home_rect() -> Rect2:
	return _project(MAIN,PANEL)

func pose(route: StringName, time: float) -> Rect2:
	var laptop: bool = route == &"lessons"
	var phone: bool = route == &"stage_select"
	var side_view: bool = laptop or phone or route == &"codex"
	var side: float = -1.0 if laptop else 1.0
	var target: Vector3 = MAIN
	var height: float = PANEL
	if laptop:
		target = _laptop + Vector3(0,LAPTOP*0.5+0.032,0)
		height = LAPTOP
	elif phone:
		target = _phone + Vector3(-0.13,0.19,0.36)
		height = PHONE
	elif side_view:
		target = _archive
		height = SIDE
	var out: float = smoothstep(0.055,0.42,time) if side_view else 0.0
	var swing: float = smoothstep(0.26,0.69,time) if side_view else 0.0
	var close: float = smoothstep(0.64 if side_view else 0.44,1.0,time)
	# Match the main glass to the viewport before pulling back to the desk.
	var focal_length: float = 0.5 / tan(deg_to_rad(_eye.fov * 0.5))
	var focus: float = height * focal_length
	var home: Vector3 = MAIN + Vector3.BACK * PANEL * focal_length
	var eye: Vector3 = home.lerp(PULLBACK, smoothstep(0.0,0.14 if side_view else 0.44,time))
	eye = eye.lerp(Vector3(0,1.02,2.73),out)
	eye.x = side * (0.58 * smoothstep(0.095,0.22,time) + 0.24 * out) if side_view else 0.0
	eye = eye.lerp(target+Vector3(0,0,focus*1.75),swing)
	_eye.position = eye.lerp(target+Vector3(0,0,focus),close)
	var orbit: float = smoothstep(0.135,0.40,time)*(1.0-smoothstep(0.42,0.645,time)) if side_view else 0.0
	_eye.rotation = Vector3(-0.171,side*0.065,-side*0.023)*orbit
	var lift: float = smoothstep(0.37,0.63,time)
	_lid.rotation.x = lerpf(1.18,0.0,lift if laptop else 0.0)
	_keys.visible = laptop and lift > 0.52
	_mobile.position = _phone.lerp(target,lift) if phone else _phone
	_mobile.visible = not phone or time < 0.67
	_alerts.visible = not phone or lift < 0.60
	_student.visible = side_view and time > 0.135 and time < 0.86
	if _student.visible:
		_student.position.z = 1.50 + smoothstep(0.59,0.86,time) * 0.22
		var release: float = smoothstep(0.50,0.64,time)
		var goal: Vector3 = Vector3(0.54,0.137,0.68)
		if laptop:
			# Follow the edge in hinge-local space before settling on the keys.
			var edge: Vector3 = _lid.to_global(Vector3(LAPTOP*_aspect*0.40,LAPTOP+0.066,0.0))
			goal = (edge+Vector3(0.044,-0.047,0.085)).lerp(_laptop+Vector3(0.37,0.06,0.39),release)
		elif phone:
			goal = _mobile.position+Vector3(0.125,-0.19,0.07)
		goal = goal.lerp(Vector3(side*0.39,0.15,0.78),smoothstep(0.66,0.84,time))
		var reach: float = smoothstep(0.165,0.375,time)
		_reach(side,reach,goal)
		if phone:
			_hands[1].rotation.x = 0.99 * reach
			_hands[1].rotation.y = 0.70 * reach
		elif laptop:
			_hands[0].rotation.x = 0.47 * reach * (1.0-release)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	return _project(target,height)

