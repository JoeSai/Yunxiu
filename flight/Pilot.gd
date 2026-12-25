extends Node3D
## 飞行坐标原点是鞋底与鹤背的接触点，距离单位为米，角度为弧度。

const HOME := Vector3(-15.43, 24.16, -5.42)
const LIMIT := 112.0
const CRUISE_SPEED := 13.0
const BOOST_SPEED := 23.0
const REVERSE_SPEED := 6.0
const CLIMB_SPEED := 9.0
const BOOST_CLIMB := 15.0
const TURN_RATE := 1.52
const MAX_BANK := 0.52
const FOLLOW_DISTANCE := 9.0
const FRAME_RATE := 24.0
const PIXEL_SIZE := 1.93 / 112.0
const CLEARANCE := 1.45
const LOOK_AHEAD := 0.44
# 高度表已包含树冠、屋顶和翼展余量。每半米一个采样点，按 Z 行、X 列存储。
const GRID := Vector2i(512, 528)
const ORIGIN := Vector2(-128, -176)
const CELL_SIZE := 0.5
# 与 dawn_lake.gdshader 中的两个数组长度一致。
const TRAIL_SAMPLES := 9
const TRAIL_INTERVAL := 0.105

var heights := FileAccess.get_file_as_bytes("res://flight/clearance.bin").to_float32_array()
var active := false
var yaw: float
var heading: float
var bank: float
var speed: float
var rise: float
var distance: float
var pitch: float
var arm: float
var elevation: float
var camera_lift := 0.0
var shift := 1.0
var time := 0.0
var trail_time := 0.0
var points := PackedVector3Array()
var axes := PackedVector3Array()
var hero := Sprite3D.new()
var crane := Sprite3D.new()
var rider_frames: Array[ImageTexture] = []
var wing_frames: Array[ImageTexture] = []

@onready var world = get_parent()
@onready var cam: Camera3D = world.cam
@onready var water: ShaderMaterial = world.get_node("Lake").mesh.material


func _ready() -> void:
	rider_frames = frames("hero", hero)
	wing_frames = frames("crane", crane)
	if heights.size() != GRID.x * GRID.y or rider_frames.is_empty() or wing_frames.is_empty():
		push_error("飞行资源缺失或损坏。请检查 flight/*.bin 及导出过滤器。")
		set_physics_process(false)
		return
	hero.offset = Vector2(0, 56)
	crane.position.z = -0.024
	reset()


# 每帧由 4 字节小端长度和等长 PNG 数据组成，两组动画可有不同帧数。
func frames(id: String, sprite: Sprite3D) -> Array[ImageTexture]:
	var file := FileAccess.open("res://flight/" + id + ".bin", FileAccess.READ)
	var result: Array[ImageTexture] = []
	if not file:
		return result
	while file.get_position() < file.get_length():
		var size := file.get_32()
		if size <= 0 or size > file.get_length() - file.get_position():
			return []
		var image := Image.new()
		if image.load_png_from_buffer(file.get_buffer(size)) != OK:
			return []
		result.append(ImageTexture.create_from_image(image))
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://art/ink_actor.gdshader")
	ink.set_shader_parameter("foot_contact", sprite == crane)
	ink.set_shader_parameter("sunlight", 0.86)
	sprite.pixel_size = PIXEL_SIZE
	sprite.material_override = ink
	add_child(sprite)
	return result


func reset() -> void:
	position = HOME
	yaw = -0.33
	heading = yaw
	bank = 0.0
	camera_lift = 0.0
	speed = 0.0
	rise = 0.0
	distance = FOLLOW_DISTANCE
	pitch = 0.19
	arm = distance
	elevation = pitch
	trail_time = 0.0
	points.resize(TRAIL_SAMPLES)
	points.fill(position)
	axes.resize(TRAIL_SAMPLES)
	axes.fill(Vector3.RIGHT * 2.9)
	if is_physics_processing():
		pose(0.0)


func floor_at(p: Vector3) -> float:
	var cell := (Vector2(p.x, p.z) - ORIGIN) / CELL_SIZE
	var x := clampf(cell.x, 0.0, GRID.x - 1.01)
	var z := clampf(cell.y, 0.0, GRID.y - 1.01)
	var i := int(x) + GRID.x * int(z)
	var u := x - int(x)
	var row := lerpf(heights[i], heights[i + 1], u)
	var next_row := lerpf(heights[i + GRID.x], heights[i + GRID.x + 1], u)
	return lerpf(row, next_row, z - int(z))


func held(a: Key, b: Key) -> float:
	return float(Input.is_key_pressed(a) or Input.is_key_pressed(b))


func _physics_process(dt: float) -> void:
	if active:
		steer(dt)
		advance(dt)
	else:
		bank = lerpf(bank, 0.0, 1.0 - exp(-4.0 * dt))
	time += dt
	pose(dt)


func steer(dt: float) -> void:
	var turn := held(KEY_A, KEY_LEFT) - held(KEY_D, KEY_RIGHT)
	yaw += turn * dt * TURN_RATE
	var delta := angle_difference(heading, yaw)
	heading += clampf(delta * (1.0 - exp(-8.0 * dt)), -2.4 * dt, 2.4 * dt)
	bank = lerpf(bank, clampf(delta * 1.92, -MAX_BANK, MAX_BANK), 1.0 - exp(-5.0 * dt))
	var boost := Input.is_key_pressed(KEY_SHIFT)
	var forward := held(KEY_W, KEY_UP) - held(KEY_S, KEY_DOWN)
	var pace := BOOST_SPEED if boost else CRUISE_SPEED
	var target := forward * (pace if forward > 0.0 else REVERSE_SPEED)
	speed = move_toward(speed, target, dt * (25.0 if absf(target) < absf(speed) else 16.0))
	var vertical := held(KEY_SPACE, KEY_E) - held(KEY_Q, KEY_CTRL)
	rise = move_toward(rise, vertical * (BOOST_CLIMB if boost else CLIMB_SPEED), dt * 25.0)


func within_map(p: Vector3) -> Vector3:
	p.x = clampf(p.x, -114.0, 114.0)
	p.z = clampf(p.z, -163.0, 74.0)
	return p


func advance(dt: float) -> void:
	var velocity := -Basis(Vector3.UP, heading).z * speed
	var next := within_map(position + velocity * dt)
	# 边界外的山体不能把已停在边界上的角色继续抬高。
	var ahead := within_map(next + velocity * LOOK_AHEAD)
	var lift := floor_at(ahead) + CLEARANCE - next.y
	var climb := maxf(rise, 3.0 * lift) if lift > 0.0 else rise
	var ground := floor_at(next) + CLEARANCE + absf(sin(bank)) * 2.6
	next.y = clampf(next.y + climb * dt, ground, LIMIT)
	if next.y >= LIMIT or next.y <= ground:
		rise = 0.0
	position = next


func animate(sprite: Sprite3D, seq: Array[ImageTexture]) -> void:
	var frame := seq[int(time * FRAME_RATE) % seq.size()]
	if sprite.texture != frame:
		sprite.texture = frame
		sprite.material_override.set_shader_parameter("sprite", frame)


func pose(dt: float) -> void:
	basis = Basis(Vector3.UP, heading) * Basis(Vector3.BACK, bank)
	crane.rotation.z = bank * 0.11
	var bob := 0.095 * sin(time * 2.7)
	crane.position.y = bob
	hero.position.y = bob
	animate(hero, rider_frames)
	animate(crane, wing_frames)
	# 共用场景通过 walker 的位置更新风场和鸟群。
	world.walker.position = position
	update_camera(dt)
	update_wake(dt)


func update_camera(dt: float) -> void:
	var blend := 1.0 - exp(-5.0 * dt)
	arm = lerpf(arm, distance, blend)
	elevation = lerpf(elevation, pitch, blend)
	shift = lerpf(shift, 0.0 if active else 1.0, blend)
	var pivot := position + Vector3.UP * 0.25
	var view := Basis(Vector3.UP, heading - 0.25 * shift)
	var eye := view * Vector3(-2.8 * shift, arm * sin(elevation), arm * cos(elevation))
	# 探测飞鹤至相机的视线。遇山立即抬升，离开后平滑回落。
	var required := 0.0
	for i in range(2, 9):
		var weight := i / 8.0
		var obstacle := floor_at(pivot + eye * weight) + 0.7
		required = maxf(required, (obstacle - pivot.y) / weight - eye.y)
	camera_lift = maxf(required, lerpf(camera_lift, required, blend))
	eye.y += camera_lift
	cam.position = pivot + eye
	cam.look_at(pivot - view.x * 2.8 * shift)
	var target_fov := 52.0 + smoothstep(9.0, BOOST_SPEED, speed) * 7.0
	cam.fov = lerpf(cam.fov, target_fov, blend) if dt > 0.0 else 52.0


func update_wake(dt: float) -> void:
	trail_time += dt
	if trail_time >= TRAIL_INTERVAL:
		trail_time -= TRAIL_INTERVAL
		for i in range(TRAIL_SAMPLES - 1, 0, -1):
			points[i] = points[i - 1]
			axes[i] = axes[i - 1]
	points[0] = position
	axes[0] = crane.global_basis.x * 2.9
	water.set_shader_parameter("flow_track", points)
	water.set_shader_parameter("lift_axis", axes)
	water.set_shader_parameter("wing_mask", crane.texture)
	water.set_shader_parameter("flight_gain", smoothstep(0.1, 6.0, absf(speed)))
