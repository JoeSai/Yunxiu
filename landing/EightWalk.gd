extends Node3D
## Add directly to Walker (not its turning Visual). Local origin = sole contact.
## N, NE, E, SE, S, SW, W, NW run down the atlas. Frame indices start at zero.
const MANIFEST := "res://landing/walk/manifest.json"
const DIRECTIONS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const HEIGHT := 1.76
const STEP_ANGLE := TAU / 8.0
const TURN_MARGIN := 3.0 * PI / 180.0
const START_SPEED := 0.095
const STOP_SPEED := 0.045

var loaded := false
var direction := 0
var direction_name: String:
	get: return DIRECTIONS[direction]
var frame := 0
var foot := Vector2.ZERO
var foot_world: Vector3:
	get:
		if not loaded: return global_position
		return _body.to_global(Vector3(foot.x - _size.x * 0.5, _size.y * 0.5 - foot.y, 0.0) * pixel_size)
var pixel_size := 0.0
var moving := false
var speed := 0.0
var phase := 0.0
var first_person := false
var stride := 0.0
var frames := 0

var _size := Vector2.ZERO
var _idle := PackedInt32Array()
var _heading := Vector3.FORWARD
var _last_position := Vector3.ZERO
var _still_time := 0.0
var _settling := false
var _rest := 0
var _settle_until := 0.
var _body := MeshInstance3D.new()
var _shadow := MeshInstance3D.new()
var _ink := ShaderMaterial.new()
var _walker: CharacterBody3D
var _steps: Array[AudioStreamPlayer] = []
var _step_count := 0

func _ready() -> void:
	process_priority = 50
	process_physics_priority = 50
	_walker = get_parent() as CharacterBody3D
	_last_position = global_position
	loaded = _load_sheet()
	if not loaded:
		push_warning("EightWalk: missing or invalid walk atlas at " + MANIFEST)
		_body.free()
		_shadow.free()
		set_physics_process(false)
		set_process(false)
		visible = false
		return
	_build_shadow()
	if DisplayServer.get_name() != "headless":
		for i in 4:
			var s := AudioStreamPlayer.new()
			s.stream = load(("res://landing/soles/%d.wav" % i))
			s.volume_db = -3.0
			add_child(s)
			_steps.append(s)
	_show_pose()

func face_towards(point: Vector3) -> void:
	var direction_to_target := (point-global_position).slide(Vector3.UP)
	if direction_to_target.length_squared()>.001:
		_heading = direction_to_target.normalized()

# Keep a single lighting model and contact shadow for characters in the village.
func standing_sprite(parent:Node3D, image:Image, height:float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(image.get_size())*(height/image.get_height())
	var ink := ShaderMaterial.new()
	ink.shader = _ink.shader
	ink.set_shader_parameter("sheet",ImageTexture.create_from_image(image))
	ink.set_shader_parameter("cell_size",Vector2(image.get_size()))
	ink.set_shader_parameter("cell",Vector2.ZERO)
	var sprite := MeshInstance3D.new()
	sprite.mesh = quad
	sprite.material_override = ink
	sprite.position.y = height*.5
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(sprite)
	parent.add_child(_shadow.duplicate())
	return sprite

func reset_pose():
	_heading = Vector3.FORWARD
	_last_position = global_position
	_still_time = 0.
	speed = 0.
	moving = false
	phase = 0.
	_settling = false
	_rest = 0
	_show_pose()

func _load_sheet() -> bool:
	if not FileAccess.file_exists(MANIFEST): return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not data is Dictionary: return false
	if not data.has_all(["image", "size", "foot", "height", "frames", "stride", "idle"]): return false
	if not data["size"] is Array or data["size"].size() != 2: return false
	if not data.foot is Array or data.foot.size() != 2: return false
	if not data.idle is Array or data.idle.size() != 8: return false
	_size = Vector2(data["size"][0], data["size"][1])
	foot = Vector2(data.foot[0], data.foot[1])
	frames = int(data.frames)
	stride = float(data.stride)
	var height := float(data.height)
	if height <= 0.0 or height > _size.y or frames < 1 or stride <= 0.0: return false
	if foot.x < 0.0 or foot.x > _size.x or foot.y < 0.0 or foot.y > _size.y: return false
	for index in data.idle:
		if int(index) < 0 or int(index) >= frames: return false
		_idle.append(int(index))
	var path := MANIFEST.get_base_dir().path_join(data.image)
	var image := (load(path) as Texture2D).get_image()
	if Vector2(image.get_size()) != _size * Vector2(frames, 8): return false
	pixel_size = HEIGHT / height
	var quad := QuadMesh.new()
	quad.size = _size * pixel_size
	_body.mesh = quad
	_body.position = Vector3(_size.x * 0.5 - foot.x, foot.y - _size.y * 0.5, 0.0) * pixel_size
	_body.name = "WalkSprite"
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_ink.shader = Shader.new()
	_ink.shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform vec2 cell_size;
uniform vec2 cell;
void fragment() {
	vec2 p = clamp(UV * cell_size, vec2(0.5), cell_size - vec2(0.5));
	vec2 coord = (cell * cell_size + p) / vec2(textureSize(sheet, 0));
	vec4 ink = texture(sheet, coord);
	if (ink.a < 0.42) { discard; }
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 0.88, 0.47));
	// Match the village's reflected light and distance haze, including deep inks.
	vec3 loc = MODEL_MATRIX[3].xyz;
	float cloud = smoothstep(-.52,.43,sin(loc.z*.121+.8)+.44*sin(loc.x*.195)+.26*cos(loc.x*.13+loc.z*.06));
	vec3 shade = mix(vec3(.76,.81,.9),vec3(1.05,1.02,.976),cloud);
	float fog = 1.0-exp(-max(0.,distance(loc,CAMERA_POSITION_WORLD)-1.4)*.0126);
	float lum = dot(ink.rgb,vec3(.289,.60,.111));
	vec3 dye = mix(ink.rgb,vec3(lum),.12);
	float bounce = smoothstep(.74,.97,UV.y);
	ALBEDO = (dye * vec3(.72,.70,.66) + vec3(.010,.007,.005)) * shade * (1.-fog);
	EMISSION = dye * vec3(.145,.13,.107) * (1.-fog)
	    + mix(vec3(.012,.010,.010),vec3(.007,.006,.006),bounce)
	    + vec3(.19,.196,.183)*fog;
}
"""
	_ink.set_shader_parameter("sheet", ImageTexture.create_from_image(image))
	_ink.set_shader_parameter("cell_size", _size)
	_body.material_override = _ink
	add_child(_body)
	return true

func _build_shadow() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.90, 0.58)
	_shadow.mesh = plane
	_shadow.name = "ContactShadow"
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.position.y = 0.026
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = vec3(0.026, 0.019, 0.018);
	ALPHA = 0.66 * (1.0 - smoothstep(0.12, 1.0, length(p)));
}
"""
	_shadow.material_override = material
	add_child(_shadow)

# The child's physics callback continues when scripts disable Walker's input
# callback and call walk() themselves. Count only actual planar travel after
# move_and_slide(), so holding a key against a wall cannot advance a stride.
func _physics_process(delta: float) -> void:
	_sample_motion(delta)
	_show_pose()

func _process(delta: float) -> void:
	# Never integrate the same displacement twice or stop on an extra render tick.
	if global_position != _last_position:
		_sample_motion(delta)
	_show_pose()

func _sample_motion(delta: float) -> void:
	var travel := global_position - _last_position
	_last_position = global_position
	travel.y = 0.0
	var length := travel.length()
	if length > maxf(0.5, delta * 12.0): # spawn, reset or a cut
		speed = 0.0
		moving = false
		_still_time = 0.0
		return
	speed = length / maxf(delta, 0.00001)
	if speed < (STOP_SPEED if moving else START_SPEED):
		_still_time += delta
		if _still_time >= 0.05 or (_walker and _walker.velocity.slide(Vector3.UP).length() < STOP_SPEED):
			if moving:
				# Settle into the nearest narrow stance without jumping a half-cycle.
				var base := float(_idle[direction]) / frames
				var half := roundi((phase - base) * 2.)
				_rest = posmod(half, 2)
				_settle_until = base + half * .5
				_settling = true
			moving = false
			if _settling:
				phase = move_toward(phase, _settle_until, delta * 1.55)
				if is_equal_approx(phase, _settle_until):
					_settling = false
					phase = fposmod(phase, 1.)
		return
	_still_time = 0.0
	_settling = false
	moving = true
	_heading = travel / length
	var last_half := int(fposmod(phase, 1.) * 2.)
	phase = fposmod(phase + length / stride, 1.0)
	var half := int(phase * 2.)
	if not _steps.is_empty() and last_half != half and _walker.is_on_floor() and not _walker.swimming:
		var p: Vector3 = global_position - _walker.get_parent().BASE
		var timber := p.y > .15 and ((p.z < -10.5 and p.z > -19.7 and absf(p.x)>4.25) or (p.z > 9. and p.x < -6.))
		var step := _steps[half + (2 if timber else 0)]
		_step_count += 1
		var effort := smoothstep(1.0, 3.4, speed)
		step.pitch_scale = 0.95 + 0.06 * effort + 0.035 * sin(_step_count * 2.4)
		step.volume_db = -5.0 + 3.0 * effort - (2.0 if timber else 0.0)
		step.play()

func _show_pose() -> void:
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	right.y = 0.0
	right = right.normalized()
	var forward := Vector3(right.z, 0.0, -right.x)
	global_basis = Basis(right, Vector3.UP, -forward)
	# Retain world heading at rest, including when the camera orbits a paused actor.
	var angle := atan2(_heading.dot(right), _heading.dot(forward))
	if absf(angle_difference(direction * STEP_ANGLE, angle)) > STEP_ANGLE * 0.5 + TURN_MARGIN:
		direction = posmod(roundi(angle / STEP_ANGLE), 8)
	frame = posmod(floori(phase * frames), frames) if moving or _settling else (_idle[direction] + _rest * (frames >> 1)) % frames
	_ink.set_shader_parameter("cell", Vector2(frame, direction))
	first_person = _walker != null and "distance" in _walker and _walker.distance <= 0.001
	if cam and cam.global_position.distance_to(global_position + Vector3.UP * 1.54) < 0.42:
		first_person = true
	visible = not first_person
	_shadow.visible = not _walker or _walker.is_on_floor()
	if _walker and _walker.is_on_floor():
		var up := _walker.get_floor_normal()
		var back := right.cross(up).normalized()
		_shadow.global_basis = Basis(up.cross(back), up, back)
